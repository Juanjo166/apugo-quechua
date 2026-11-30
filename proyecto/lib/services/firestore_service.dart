import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../data/lesson_data.dart';
import '../models/user_progress.dart';
import '../models/achievement.dart';

/// Resultado de registrar una práctica: lo que se pidió frente a lo concedido
/// tras aplicar el tope diario.
class PracticeXpResult {
  final int requestedXp;
  final int grantedXp;
  final int remainingToday;

  const PracticeXpResult({
    required this.requestedXp,
    required this.grantedXp,
    required this.remainingToday,
  });

  /// True si el tope diario recortó la recompensa.
  bool get wasCapped => grantedXp < requestedXp;
}

/// Servicio para manejar todas las operaciones con Firestore
class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Fracción de XP que se otorga al repetir contenido ya completado.
  /// Evita que repetir la lección 1 en bucle sea la vía óptima al ranking,
  /// pero sin dejar la repetición sin recompensa (modelo Duolingo).
  static const double repeatXpMultiplier = 0.33;

  /// Aplica la reducción por repetición. Si se ganó algo de XP, nunca baja
  /// de 1: redondear a 0 haría que repetir pareciese un error de la app.
  static int applyRepeatPenalty(int xp) {
    if (xp <= 0) return 0;
    final reduced = (xp * repeatXpMultiplier).round();
    return reduced < 1 ? 1 : reduced;
  }

  /// Tope de XP por día procedente de prácticas (modos 98/99/100).
  ///
  /// Las prácticas no tienen "primera vez" —son sesiones aleatorias— así que la
  /// reducción por repetición no las cubre. Sin tope, una sesión de repaso
  /// (hasta 225 XP) rinde más que una lección nueva (160) y es infinita.
  /// El límite se fija en el orden de una lección: practicar sigue mereciendo
  /// la pena, pero no sustituye a avanzar en el curso.
  static const int dailyPracticeXpCap = 200;

  /// Cuánto XP de una práctica cabe todavía en el tope de hoy.
  static int grantablePracticeXp({
    required int requested,
    required int alreadyEarnedToday,
  }) {
    if (requested <= 0) return 0;
    final remaining = dailyPracticeXpCap - alreadyEarnedToday;
    if (remaining <= 0) return 0;
    return requested > remaining ? remaining : requested;
  }

  /// Avanza el inicio del ciclo solo por los periodos ya concedidos.
  /// Asi una lectura posterior no vuelve a otorgar los mismos corazones.
  static ({int hearts, DateTime recoveryStart}) calculateHeartRecovery({
    required int hearts,
    required DateTime recoveryStart,
    required DateTime now,
  }) {
    final currentHearts = hearts.clamp(0, 5);
    if (currentHearts == 5 || !now.isAfter(recoveryStart)) {
      return (hearts: currentHearts, recoveryStart: recoveryStart);
    }

    final periods = now.difference(recoveryStart).inMinutes ~/ 30;
    if (periods == 0) {
      return (hearts: currentHearts, recoveryStart: recoveryStart);
    }

    return (
      hearts: (currentHearts + periods).clamp(0, 5),
      recoveryStart: recoveryStart.add(Duration(minutes: periods * 30)),
    );
  }

  /// Referencia a la colección de usuarios (privada: solo su dueño la lee)
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _db.collection('users');

  /// Proyección pública para el ranking.
  ///
  /// Existe porque Firestore no permite limitar campos en una lectura: si el
  /// ranking leyera `users`, cada usuario podría ver el email, las preguntas
  /// falladas y el progreso completo de todos los demás. Aquí solo va lo que
  /// el ranking muestra. Ver firestore.rules.
  CollectionReference<Map<String, dynamic>> get _leaderboardCollection =>
      _db.collection('leaderboard');

  /// Nombre visible derivado del email. Se guarda ya derivado para que el
  /// email no viaje a una colección que todo el mundo puede leer.
  static String displayNameFromEmail(String email) {
    final username = email.split('@').first.trim();
    if (username.isEmpty) return 'Usuario';
    final capped = username.length > 40 ? username.substring(0, 40) : username;
    return capped[0].toUpperCase() + capped.substring(1);
  }

  /// Obtiene el UID del usuario actual
  String? get currentUserId => _auth.currentUser?.uid;

  /// Clave de la semana (fecha del lunes) a la que pertenece [date].
  ///
  /// La replica en JS de tools/migrations/plan-leaderboard.js debe devolver
  /// exactamente lo mismo; ambas estan cubiertas por los mismos casos de test.
  static String weekKeyFor(DateTime date) {
    final startOfWeek = DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - 1));

    final month = startOfWeek.month.toString().padLeft(2, '0');
    final day = startOfWeek.day.toString().padLeft(2, '0');
    return '${startOfWeek.year}-$month-$day';
  }

  String get _currentWeekKey => weekKeyFor(DateTime.now());

  int _getWeeklyXpFromData(Map<String, dynamic> data, [DateTime? now]) {
    if (data['weeklyXpWeek'] != weekKeyFor(now ?? DateTime.now())) {
      return 0;
    }

    return data['weeklyXp'] ?? 0;
  }

  String _dayKeyFor(DateTime now) {
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  /// XP de práctica acumulado hoy. Igual que `weeklyXp`, el contador se
  /// reinicia de forma perezosa comparando la clave del día guardada.
  int _getPracticeXpTodayFromData(Map<String, dynamic> data, [DateTime? now]) {
    if (data['practiceXpDay'] != _dayKeyFor(now ?? DateTime.now())) {
      return 0;
    }

    return data['practiceXpToday'] ?? 0;
  }

  Map<String, dynamic> _buildXpUpdate(
    Map<String, dynamic> data,
    int xpEarned,
    DateTime now,
  ) {
    final weekKey = weekKeyFor(now);
    return {
      'totalXp': FieldValue.increment(xpEarned),
      'weeklyXp': _getWeeklyXpFromData(data, now) + xpEarned,
      'weeklyXpWeek': weekKey,
    };
  }

  int _streakForActivity(Map<String, dynamic> data, DateTime now) {
    final currentStreak = data['streak'] ?? 0;
    final lastActivity = (data['lastActivityAt'] as Timestamp?)?.toDate();
    if (currentStreak == 0 || lastActivity == null) return 1;

    final lastDate =
        DateTime(lastActivity.year, lastActivity.month, lastActivity.day);
    final today = DateTime(now.year, now.month, now.day);
    final daysDifference = today.difference(lastDate).inDays;
    if (daysDifference == 0) return currentStreak;
    return daysDifference == 1 ? currentStreak + 1 : 1;
  }

  // ==================== USUARIO ====================

  /// Crea o actualiza el perfil del usuario en Firestore
  Future<void> createUserProfile(User user, {bool requireServer = false}) async {
    final docRef = _usersCollection.doc(user.uid);
    final doc = requireServer
        ? await docRef
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 5))
        : await docRef.get();
    if (currentUserId != user.uid) return;

    if (!doc.exists) {
      // Usuario nuevo - crear documento
      final userProgress = UserProgress(
        uid: user.uid,
        email: user.email ?? '',
      );
      await docRef.set({
        ...userProgress.toFirestore(),
        'weeklyXp': 0,
        'weeklyXpWeek': _currentWeekKey,
      });
    } else {
      // Usuario existente - verificar si se rompió la racha (con el documento
      // ya leído: evita una segunda lectura al iniciar sesión).
      await _checkIfStreakBroken(user.uid, existing: doc);
    }

    // Da de alta (o repara) la entrada publica del ranking. No bloquea el
    // inicio de sesión: es una copia de apoyo y ya maneja sus errores.
    unawaited(syncLeaderboardEntry(expectedUid: user.uid));
  }

  Stream<UserProgress> confirmedProgressStream(String uid) => _usersCollection
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .where((doc) => doc.exists && !doc.metadata.isFromCache &&
          !doc.metadata.hasPendingWrites && currentUserId == uid)
      .map((doc) => UserProgress.fromFirestore(doc.data()!, uid));

  /// Verifica si la racha se rompió (pasó más de 1 día sin actividad)
  /// Si se rompió, la pone en 0
  Future<void> _checkIfStreakBroken(String uid,
      {DocumentSnapshot<Map<String, dynamic>>? existing}) async {
    if (currentUserId != uid) return;

    final docRef = _usersCollection.doc(uid);
    final doc = existing ?? await docRef.get();

    if (!doc.exists) return;

    final data = doc.data()!;
    final lastActivity = (data['lastActivityAt'] as Timestamp?)?.toDate();
    final currentStreak = data['streak'] ?? 0;

    // Si no hay actividad previa o racha ya es 0, no hacer nada
    if (lastActivity == null || currentStreak == 0) return;

    final now = DateTime.now();
    final lastDate =
        DateTime(lastActivity.year, lastActivity.month, lastActivity.day);
    final today = DateTime(now.year, now.month, now.day);
    final daysDifference = today.difference(lastDate).inDays;

    // Si pasó más de 1 día sin actividad, la racha se rompió
    if (daysDifference > 1) {
      await docRef.update({'streak': 0});
    }
  }

  /// Actualiza la racha al completar una lección
  /// - Si racha es 0 → pasa a 1
  /// - Si es mismo día → mantiene
  /// - Si es día consecutivo → incrementa
  Future<int> checkAndUpdateStreak() async {
    if (currentUserId == null) return 0;

    final docRef = _usersCollection.doc(currentUserId);
    final doc = await docRef.get();

    if (!doc.exists) return 0;

    final data = doc.data()!;
    final lastActivity = (data['lastActivityAt'] as Timestamp?)?.toDate();
    final currentStreak = data['streak'] ?? 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int newStreak = currentStreak;

    // Si racha es 0 o no hay actividad previa, empezar en 1
    if (currentStreak == 0 || lastActivity == null) {
      newStreak = 1;
    } else {
      // Calcular diferencia en días
      final lastDate =
          DateTime(lastActivity.year, lastActivity.month, lastActivity.day);
      final daysDifference = today.difference(lastDate).inDays;

      if (daysDifference == 0) {
        // Mismo día - mantener racha actual
        return currentStreak;
      } else if (daysDifference == 1) {
        // Día consecutivo - incrementar racha
        newStreak = currentStreak + 1;
      } else {
        // Más de 1 día - empezar nueva racha
        newStreak = 1;
      }
    }

    // Actualizar en Firestore
    await docRef.update({
      'streak': newStreak,
      'lastActivityAt': FieldValue.serverTimestamp(),
    });

    return newStreak;
  }

  /// Obtiene el progreso del usuario actual
  Future<UserProgress?> getUserProgress() async {
    if (currentUserId == null) return null;

    final doc = await _usersCollection.doc(currentUserId).get();
    if (!doc.exists) return null;

    return UserProgress.fromFirestore(doc.data()!, currentUserId!);
  }

  /// Stream del progreso del usuario para actualizaciones en tiempo real
  Stream<UserProgress?> userProgressStream() {
    if (currentUserId == null) {
      return Stream.value(null);
    }

    return _usersCollection.doc(currentUserId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserProgress.fromFirestore(doc.data()!, currentUserId!);
    });
  }

  // ==================== LECCIONES ====================

  /// Guarda el progreso de una lección completada
  Future<int> completeLession({
    required int lessonNumber,
    required int score,
    required int totalQuestions,
    bool isPerfect = false,
  }) async {
    if (!LessonData.isCourseLessonNumber(lessonNumber)) {
      throw ArgumentError(
        'completeLession solo acepta lecciones reales del curso: $lessonNumber',
      );
    }

    final uid = currentUserId;
    if (uid == null) {
      throw Exception('Usuario no autenticado');
    }

    final docRef = _usersCollection.doc(uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      // Si el documento no existe, crearlo primero
      final user = _auth.currentUser;
      if (user != null) {
        await createUserProfile(user);
      } else {
        throw Exception('No se pudo crear el perfil del usuario');
      }
    }

    final xpGained = await _db.runTransaction<int>((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw Exception('Documento de usuario no encontrado');
      }

      final data = snapshot.data()!;
      final currentProgress = UserProgress.fromFirestore(data, uid);
      final currentLessonProgress =
          currentProgress.lessonsProgress[lessonNumber];
      final isFirstCompletion =
          currentLessonProgress == null || !currentLessonProgress.isCompleted;
      final earned = isFirstCompletion ? score : applyRepeatPenalty(score);
      final wasAlreadyPerfect = currentLessonProgress?.isPerfect ?? false;
      final now = DateTime.now();

      final newLessonProgress = LessonProgress(
        isCompleted: true,
        bestScore: currentLessonProgress != null
            ? (score > currentLessonProgress.bestScore
                ? score
                : currentLessonProgress.bestScore)
            : score,
        timesCompleted: (currentLessonProgress?.timesCompleted ?? 0) + 1,
        progressPercent: 1.0,
        lastCompletedAt: now,
        isPerfect: wasAlreadyPerfect || isPerfect,
      );

      transaction.update(docRef, {
        'lessonsProgress.$lessonNumber': newLessonProgress.toMap(),
        ..._buildXpUpdate(data, earned, now),
        'crowns': currentProgress.crowns + (isFirstCompletion ? 1 : 0),
        'streak': _streakForActivity(data, now),
        'lastActivityAt': FieldValue.serverTimestamp(),
        if (isPerfect && !wasAlreadyPerfect)
          'perfectLessons': FieldValue.increment(1),
      });

      return earned;
    });

    await syncLeaderboardEntry();
    return xpGained;
  }

  /// Registra un diálogo terminado. XP completo la primera vez y reducido en
  /// las siguientes: antes cada repetición otorgaba la recompensa íntegra.
  Future<int> completeDialogue({
    required int dialogueId,
    required int xpEarned,
  }) async {
    final uid = currentUserId;
    if (uid == null) return 0;

    final docRef = _usersCollection.doc(uid);
    final xpGained = await _db.runTransaction<int>((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return 0;

      final data = snapshot.data()!;
      final completed = data['completedDialogues'] as Map<String, dynamic>?;
      final isFirstCompletion = completed?['$dialogueId'] == null;
      final earned =
          isFirstCompletion ? xpEarned : applyRepeatPenalty(xpEarned);

      transaction.update(docRef, {
        ..._buildXpUpdate(data, earned, DateTime.now()),
        if (isFirstCompletion)
          'completedDialogues.$dialogueId': FieldValue.serverTimestamp(),
        'lastActivityAt': FieldValue.serverTimestamp(),
      });
      return earned;
    });

    await syncLeaderboardEntry();
    return xpGained;
  }

  /// Guarda una sesiÃ³n de prÃ¡ctica sin tocar el progreso del curso.
  /// Acepta parÃ¡metros legacy para migrar llamadas viejas sin romperlas.
  ///
  /// El XP queda limitado por [dailyPracticeXpCap]. Devuelve cuánto se concedió
  /// realmente para que la pantalla no anuncie una cifra que no se ha sumado.
  Future<PracticeXpResult> completePracticeSession({
    int? xpEarned,
    int? score,
    int? lessonNumber,
    int? totalQuestions,
  }) async {
    final uid = currentUserId;
    if (uid == null) {
      throw Exception('Usuario no autenticado');
    }

    final earnedXp = xpEarned ?? score ?? 0;

    final docRef = _usersCollection.doc(uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      final user = _auth.currentUser;
      if (user != null) {
        await createUserProfile(user);
      } else {
        throw Exception('No se pudo crear el perfil del usuario');
      }
    }

    final result = await _db.runTransaction<PracticeXpResult>(
      (transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw Exception('Documento de usuario no encontrado');
        }

        final data = snapshot.data()!;
        final now = DateTime.now();
        final alreadyEarnedToday = _getPracticeXpTodayFromData(data, now);
        final grantedXp = grantablePracticeXp(
          requested: earnedXp,
          alreadyEarnedToday: alreadyEarnedToday,
        );

        transaction.update(docRef, {
          ..._buildXpUpdate(data, grantedXp, now),
          'practiceXpToday': alreadyEarnedToday + grantedXp,
          'practiceXpDay': _dayKeyFor(now),
          // La racha cuenta incluso si el tope deja el XP en cero.
          'streak': _streakForActivity(data, now),
          'lastActivityAt': FieldValue.serverTimestamp(),
        });

        return PracticeXpResult(
          requestedXp: earnedXp,
          grantedXp: grantedXp,
          remainingToday: dailyPracticeXpCap - (alreadyEarnedToday + grantedXp),
        );
      },
    );

    await syncLeaderboardEntry();
    return result;
  }

  /// XP de práctica que el usuario puede ganar todavía hoy.
  Future<int> getRemainingPracticeXpToday() async {
    if (currentUserId == null) return dailyPracticeXpCap;

    final doc = await _usersCollection.doc(currentUserId).get();
    if (!doc.exists) return dailyPracticeXpCap;

    return dailyPracticeXpCap - _getPracticeXpTodayFromData(doc.data()!);
  }

  /// Actualiza el progreso parcial de una lección (durante la lección)
  Future<void> updateLessonProgress({
    required int lessonNumber,
    required double progressPercent,
  }) async {
    if (currentUserId == null) return;

    await _usersCollection.doc(currentUserId).update({
      'lessonsProgress.$lessonNumber.progressPercent': progressPercent,
    });
  }

  // ==================== CORAZONES ====================

  /// Reduce un corazón cuando el usuario falla
  Future<bool> useHeart() async {
    if (currentUserId == null) return false;

    final doc = await _usersCollection.doc(currentUserId).get();
    if (!doc.exists) return false;

    final data = doc.data()!;
    final currentHearts = data['hearts'] ?? 5;
    if (currentHearts <= 0) return false;

    await _usersCollection.doc(currentUserId).update({
      'hearts': FieldValue.increment(-1),
      // El primer corazon perdido inicia el ciclo; otro fallo no lo reinicia.
      if (currentHearts >= 5 || data['lastHeartLostAt'] == null)
        'lastHeartLostAt': FieldValue.serverTimestamp(),
    });

    return true;
  }

  /// Regenera corazones basado en el tiempo transcurrido
  /// Cada corazón se regenera después de 30 minutos
  Future<int> checkAndRegenerateHearts() async {
    if (currentUserId == null) return 5;

    final doc = await _usersCollection.doc(currentUserId).get();
    if (!doc.exists) return 5;

    final data = doc.data()!;
    int currentHearts = data['hearts'] ?? 5;

    if (currentHearts >= 5) return 5; // Ya tiene todos los corazones

    final lastHeartLost = data['lastHeartLostAt']?.toDate();
    if (lastHeartLost == null) return currentHearts;

    final recovery = calculateHeartRecovery(
      hearts: currentHearts,
      recoveryStart: lastHeartLost,
      now: DateTime.now(),
    );

    if (recovery.hearts > currentHearts) {
      await _usersCollection.doc(currentUserId).update({
        'hearts': recovery.hearts,
        // Se conserva el nombre del campo para los perfiles ya guardados.
        'lastHeartLostAt': Timestamp.fromDate(recovery.recoveryStart),
      });
      return recovery.hearts;
    }

    return currentHearts;
  }

  /// Obtiene el tiempo restante para el próximo corazón (en minutos)
  Future<int> getTimeToNextHeart() async {
    if (currentUserId == null) return 0;

    final doc = await _usersCollection.doc(currentUserId).get();
    if (!doc.exists) return 0;

    final data = doc.data()!;
    final currentHearts = data['hearts'] ?? 5;

    if (currentHearts >= 5) return 0; // Ya tiene todos

    final lastHeartLost = data['lastHeartLostAt']?.toDate();
    if (lastHeartLost == null) return 30;

    final minutesPassed = DateTime.now().difference(lastHeartLost).inMinutes;
    if (minutesPassed >= 30) return 0;
    final minutesInCurrentCycle = minutesPassed % 30;

    return 30 - minutesInCurrentCycle;
  }

  /// Regenera todos los corazones (premium o recompensa)
  Future<void> refillHearts() async {
    if (currentUserId == null) return;

    await _usersCollection.doc(currentUserId).update({
      'hearts': 5,
    });
  }

  // ==================== RANKING ====================

  /// Sincroniza la entrada pública del usuario con su perfil privado.
  ///
  /// Se llama tras cada operación que cambia XP, racha o coronas. Un fallo aquí
  /// no debe tumbar la lección que acaba de terminar el usuario: el ranking se
  /// pondrá al día en la siguiente sincronización.
  Future<void> syncLeaderboardEntry({String? expectedUid}) async {
    final uid = expectedUid ?? currentUserId;
    if (uid == null || currentUserId != uid) return;

    try {
      await _db.runTransaction((transaction) async {
        final doc = await transaction.get(_usersCollection.doc(uid));
        if (!doc.exists) return;

        final data = doc.data()!;
        final now = DateTime.now();
        transaction.set(_leaderboardCollection.doc(uid), {
          'displayName': displayNameFromEmail(data['email'] ?? ''),
          'totalXp': data['totalXp'] ?? 0,
          'weeklyXp': _getWeeklyXpFromData(data, now),
          'weeklyXpWeek': weekKeyFor(now),
          'streak': data['streak'] ?? 0,
          'crowns': data['crowns'] ?? 0,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      debugPrint('No se pudo sincronizar el ranking: $e');
    }
  }

  Map<String, dynamic> _leaderboardEntryFrom(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return {
      'uid': doc.id,
      'displayName': data['displayName'] ?? 'Usuario',
      'totalXp': data['totalXp'] ?? 0,
      'weeklyXp': data['weeklyXp'] ?? 0,
      'streak': data['streak'] ?? 0,
      'crowns': data['crowns'] ?? 0,
    };
  }

  /// Construye la consulta del ranking.
  ///
  /// Ordena y limita en el servidor. Antes se descargaba la coleccion entera y
  /// se ordenaba en cliente, con un coste de lecturas proporcional al numero
  /// total de usuarios en cada consulta.
  Query<Map<String, dynamic>> _leaderboardQuery({
    required int limit,
    required bool weekly,
  }) {
    if (weekly) {
      // Filtrar por semana evita arrastrar el XP semanal caducado de quien no
      // ha jugado. Requiere el indice compuesto de firestore.indexes.json.
      return _leaderboardCollection
          .where('weeklyXpWeek', isEqualTo: _currentWeekKey)
          .orderBy('weeklyXp', descending: true)
          .limit(limit);
    }

    return _leaderboardCollection
        .orderBy('totalXp', descending: true)
        .limit(limit);
  }

  /// Obtiene el ranking de usuarios ordenado por XP total o semanal
  Future<List<Map<String, dynamic>>> getLeaderboard({
    int limit = 20,
    bool weekly = false,
  }) async {
    try {
      final snapshot =
          await _leaderboardQuery(limit: limit, weekly: weekly).get();

      final entries = snapshot.docs.map(_leaderboardEntryFrom).toList();

      // En el ranking semanal no tiene sentido mostrar a quien aun no ha
      // sumado nada esta semana.
      return weekly
          ? entries.where((e) => (e['weeklyXp'] as int) > 0).toList()
          : entries;
    } catch (e) {
      debugPrint('Error en getLeaderboard: $e');
      rethrow;
    }
  }

  /// Stream del ranking para actualizaciones en tiempo real
  Stream<List<Map<String, dynamic>>> leaderboardStream({
    int limit = 20,
    bool weekly = false,
  }) {
    return _leaderboardQuery(limit: limit, weekly: weekly).snapshots().map(
      (snapshot) {
        final entries = snapshot.docs.map(_leaderboardEntryFrom).toList();
        return weekly
            ? entries.where((e) => (e['weeklyXp'] as int) > 0).toList()
            : entries;
      },
    );
  }

  // ==================== ERRORES / REPASAR ====================

  /// ID estable de una pregunta fallada, usado como clave dentro de
  /// `missedQuestions`.
  ///
  /// No usa `String.hashCode`: Dart no garantiza que sea igual entre
  /// plataformas, y la VM y dart2js devuelven valores distintos. Como la web y
  /// el móvil escriben el MISMO documento, la misma pregunta se guardaba bajo
  /// dos claves: el contador salía inflado y la práctica de errores repetía la
  /// pregunta.
  ///
  /// FNV-1a de 32 bits sobre los code units, en hexadecimal. La réplica en JS
  /// de tools/migrations/plan-missed-questions.js debe devolver exactamente lo
  /// mismo; ambas están cubiertas por los mismos casos de test.
  static String stableQuestionId(int lessonNumber, String questionText) {
    var hash = 0x811c9dc5;

    for (final unit in questionText.codeUnits) {
      hash ^= unit;
      // Multiplicación por 0x01000193 partida en dos mitades: el producto
      // directo pasa de 2^53 y en dart2js, donde los int son double, perdería
      // precisión y daría un hash distinto al de la VM.
      hash = (((hash & 0xFFFF) * 0x01000193) +
              ((((hash >> 16) * 0x01000193) & 0xFFFF) << 16)) &
          0xFFFFFFFF;
    }

    return '${lessonNumber}_${hash.toRadixString(16).padLeft(8, '0')}';
  }

  /// Guarda una pregunta fallada para repaso
  Future<void> saveMissedQuestion({
    required int lessonNumber,
    required Map<String, dynamic> question,
  }) async {
    if (currentUserId == null) return;

    final questionId =
        stableQuestionId(lessonNumber, question['question']?.toString() ?? '');
    final sentenceWords = question['words'] != null
        ? List<String>.from(question['words'])
        : (question['type'] == 'sentence' && question['options'] != null
            ? List<String>.from(question['options'])
            : null);

    await _usersCollection.doc(currentUserId).set({
      'missedQuestions': {
        questionId: {
          'lessonNumber': lessonNumber,
          'question': question['question'],
          'options': question['options'],
          'correct': question['correct'],
          'type': question['type'] ?? 'choice',
          'words': sentenceWords,
          'missedAt': FieldValue.serverTimestamp(),
          'timesWrong': FieldValue.increment(1),
        }
      }
    }, SetOptions(merge: true));
  }

  /// Elimina una pregunta del repaso (cuando la responde bien)
  Future<void> removeMissedQuestion(String questionId) async {
    if (currentUserId == null) return;

    await _usersCollection.doc(currentUserId).update({
      'missedQuestions.$questionId': FieldValue.delete(),
    });
  }

  /// Obtiene todas las preguntas falladas del usuario
  Future<List<Map<String, dynamic>>> getMissedQuestions() async {
    if (currentUserId == null) return [];

    final doc = await _usersCollection.doc(currentUserId).get();
    if (!doc.exists) return [];

    final data = doc.data()!;
    final missedQuestions = data['missedQuestions'] as Map<String, dynamic>?;

    if (missedQuestions == null || missedQuestions.isEmpty) return [];

    return missedQuestions.entries.map((entry) {
      final q = entry.value as Map<String, dynamic>;
      return {
        'id': entry.key,
        'lessonNumber': q['lessonNumber'],
        'question': q['question'],
        'options':
            q['options'] != null ? List<String>.from(q['options']) : null,
        'correct': q['correct'],
        'type': q['type'] ?? 'choice',
        'words': q['words'] != null ? List<String>.from(q['words']) : null,
        'timesWrong': q['timesWrong'] ?? 1,
      };
    }).toList();
  }

  /// Obtiene el número de preguntas falladas
  Future<int> getMissedQuestionsCount() async {
    if (currentUserId == null) return 0;

    final doc = await _usersCollection.doc(currentUserId).get();
    if (!doc.exists) return 0;

    final data = doc.data()!;
    final missedQuestions = data['missedQuestions'] as Map<String, dynamic>?;

    return missedQuestions?.length ?? 0;
  }

  /// Stream del número de preguntas falladas
  Stream<int> missedQuestionsCountStream() {
    if (currentUserId == null) return Stream.value(0);

    return _usersCollection.doc(currentUserId).snapshots().map((doc) {
      if (!doc.exists) return 0;
      final data = doc.data()!;
      final missedQuestions = data['missedQuestions'] as Map<String, dynamic>?;
      return missedQuestions?.length ?? 0;
    });
  }

  // ==================== LOGROS ====================

  /// Verifica y desbloquea logros basados en el progreso del usuario
  /// Retorna lista de logros recién desbloqueados
  Future<List<Achievement>> checkAndUnlockAchievements() async {
    final uid = currentUserId;
    if (uid == null) return [];

    final docRef = _usersCollection.doc(uid);
    final newlyUnlocked = await _db.runTransaction<List<Achievement>>(
      (transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) return [];

        final data = snapshot.data()!;
        final progress = UserProgress.fromFirestore(data, uid);
        final now = DateTime.now();
        final unlocked = <Achievement>[];
        final achievementsToSave = <String, dynamic>{};
        var bonusXp = 0;

        for (final achievement in AchievementsList.all) {
          if (progress.isAchievementUnlocked(achievement.id)) continue;

          bool shouldUnlock = false;
          switch (achievement.type) {
            case AchievementType.firstLesson:
            case AchievementType.lessons:
              shouldUnlock =
                  progress.completedLessonsCount >= achievement.targetValue;
              break;
            case AchievementType.streak:
              shouldUnlock = progress.streak >= achievement.targetValue;
              break;
            case AchievementType.xp:
              shouldUnlock = progress.totalXp >= achievement.targetValue;
              break;
            case AchievementType.perfectScore:
              shouldUnlock = progress.perfectLessons >= achievement.targetValue;
              break;
            case AchievementType.practice:
              shouldUnlock =
                  progress.practiceCompleted >= achievement.targetValue;
              break;
            case AchievementType.firstWeek:
              final daysSinceJoin = now.difference(progress.joinedAt).inDays;
              shouldUnlock = daysSinceJoin >= 7 && progress.streak >= 1;
              break;
          }

          if (shouldUnlock) {
            unlocked.add(achievement);
            achievementsToSave['unlockedAchievements.${achievement.id}'] =
                FieldValue.serverTimestamp();
            bonusXp += achievement.rewardXp;
          }
        }

        if (achievementsToSave.isNotEmpty) {
          transaction.update(docRef, {
            ...achievementsToSave,
            ..._buildXpUpdate(data, bonusXp, now),
          });
        }

        return unlocked;
      },
    );

    if (newlyUnlocked.isNotEmpty) await syncLeaderboardEntry();
    return newlyUnlocked;
  }

  /// Incrementa el contador de prácticas completadas
  Future<void> incrementPracticeCompleted() async {
    if (currentUserId == null) return;

    await _usersCollection.doc(currentUserId).update({
      'practiceCompleted': FieldValue.increment(1),
    });
  }

  /// Actualiza XP del usuario (para diálogos y otras actividades)
  Future<void> updateXP(int xpToAdd) async {
    final uid = currentUserId;
    if (uid == null) return;

    final docRef = _usersCollection.doc(uid);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      transaction.update(
        docRef,
        _buildXpUpdate(snapshot.data()!, xpToAdd, DateTime.now()),
      );
    });
    await syncLeaderboardEntry();
  }

  /// Obtiene todos los logros con su estado de desbloqueo
  Future<List<Achievement>> getAllAchievements() async {
    final progress = await getUserProgress();
    if (progress == null) return AchievementsList.all;

    return AchievementsList.all.map((achievement) {
      final unlockedAt = progress.unlockedAchievements[achievement.id];
      return achievement.copyWith(
        isUnlocked: unlockedAt != null,
        unlockedAt: unlockedAt,
      );
    }).toList();
  }

  /// Stream de logros con su estado
  Stream<List<Achievement>> achievementsStream() {
    if (currentUserId == null) {
      return Stream.value(AchievementsList.all);
    }

    return _usersCollection.doc(currentUserId).snapshots().map((doc) {
      if (!doc.exists) return AchievementsList.all;

      final progress = UserProgress.fromFirestore(doc.data()!, currentUserId!);

      return AchievementsList.all.map((achievement) {
        final unlockedAt = progress.unlockedAchievements[achievement.id];
        return achievement.copyWith(
          isUnlocked: unlockedAt != null,
          unlockedAt: unlockedAt,
        );
      }).toList();
    });
  }

  /// Obtiene el número de logros desbloqueados
  Future<int> getUnlockedAchievementsCount() async {
    final progress = await getUserProgress();
    return progress?.unlockedAchievements.length ?? 0;
  }
}

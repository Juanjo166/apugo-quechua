import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../data/lesson_data.dart';
import '../models/user_progress.dart';
import '../models/achievement.dart';

/// Servicio para manejar todas las operaciones con Firestore
class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Referencia a la colección de usuarios
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _db.collection('users');

  /// Obtiene el UID del usuario actual
  String? get currentUserId => _auth.currentUser?.uid;

  String get _currentWeekKey {
    final now = DateTime.now();
    final startOfWeek = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));

    final month = startOfWeek.month.toString().padLeft(2, '0');
    final day = startOfWeek.day.toString().padLeft(2, '0');
    return '${startOfWeek.year}-$month-$day';
  }

  int _getWeeklyXpFromData(Map<String, dynamic> data) {
    if (data['weeklyXpWeek'] != _currentWeekKey) {
      return 0;
    }

    return data['weeklyXp'] ?? 0;
  }

  Map<String, dynamic> _buildXpUpdate(
    Map<String, dynamic> data,
    int xpEarned,
  ) {
    return {
      'totalXp': FieldValue.increment(xpEarned),
      'weeklyXp': _getWeeklyXpFromData(data) + xpEarned,
      'weeklyXpWeek': _currentWeekKey,
    };
  }

  // ==================== USUARIO ====================

  /// Crea o actualiza el perfil del usuario en Firestore
  Future<void> createUserProfile(User user) async {
    final docRef = _usersCollection.doc(user.uid);
    final doc = await docRef.get();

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
      // Usuario existente - verificar si se rompió la racha
      await _checkIfStreakBroken();
    }
  }

  /// Verifica si la racha se rompió (pasó más de 1 día sin actividad)
  /// Si se rompió, la pone en 0
  Future<void> _checkIfStreakBroken() async {
    if (currentUserId == null) return;

    final docRef = _usersCollection.doc(currentUserId);
    final doc = await docRef.get();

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
  Future<void> completeLession({
    required int lessonNumber,
    required int score,
    required int totalQuestions,
  }) async {
    if (!LessonData.isCourseLessonNumber(lessonNumber)) {
      throw ArgumentError(
        'completeLession solo acepta lecciones reales del curso: $lessonNumber',
      );
    }

    if (currentUserId == null) {
      throw Exception('Usuario no autenticado');
    }

    final docRef = _usersCollection.doc(currentUserId);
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

    // Volver a obtener el documento después de crearlo si fue necesario
    final updatedDoc = await docRef.get();
    if (!updatedDoc.exists) {
      throw Exception('Documento de usuario no encontrado');
    }

    final currentProgress =
        UserProgress.fromFirestore(updatedDoc.data()!, currentUserId!);

    // Calcular XP ganado (ej: 10 XP por respuesta correcta)
    final xpGained = score;

    // Obtener progreso actual de la lección
    final currentLessonProgress = currentProgress.lessonsProgress[lessonNumber];
    final isFirstCompletion =
        currentLessonProgress == null || !currentLessonProgress.isCompleted;

    // Crear nuevo progreso de lección
    final newLessonProgress = LessonProgress(
      isCompleted: true,
      bestScore: currentLessonProgress != null
          ? (score > currentLessonProgress.bestScore
              ? score
              : currentLessonProgress.bestScore)
          : score,
      timesCompleted: (currentLessonProgress?.timesCompleted ?? 0) + 1,
      progressPercent: 1.0,
      lastCompletedAt: DateTime.now(),
    );

    // Actualizar el mapa de lecciones
    Map<String, dynamic> lessonsUpdate = {};
    lessonsUpdate['lessonsProgress.$lessonNumber'] = newLessonProgress.toMap();

    // Calcular nuevas coronas (1 corona por lección completada por primera vez)
    final newCrowns =
        isFirstCompletion ? currentProgress.crowns + 1 : currentProgress.crowns;

    // Verificar y actualizar streak
    final newStreak = await checkAndUpdateStreak();

    // Actualizar documento
    await docRef.update({
      ...lessonsUpdate,
      ..._buildXpUpdate(updatedDoc.data()!, xpGained),
      'crowns': newCrowns,
      'streak': newStreak,
      'lastActivityAt': FieldValue.serverTimestamp(),
    });
  }

  /// Guarda una sesiÃ³n de prÃ¡ctica sin tocar el progreso del curso.
  /// Acepta parÃ¡metros legacy para migrar llamadas viejas sin romperlas.
  Future<void> completePracticeSession({
    int? xpEarned,
    int? score,
    int? lessonNumber,
    int? totalQuestions,
  }) async {
    if (currentUserId == null) {
      throw Exception('Usuario no autenticado');
    }

    final earnedXp = xpEarned ?? score ?? 0;

    final docRef = _usersCollection.doc(currentUserId);
    final doc = await docRef.get();

    if (!doc.exists) {
      final user = _auth.currentUser;
      if (user != null) {
        await createUserProfile(user);
      } else {
        throw Exception('No se pudo crear el perfil del usuario');
      }
    }

    final updatedDoc = await docRef.get();
    if (!updatedDoc.exists) {
      throw Exception('Documento de usuario no encontrado');
    }

    final newStreak = await checkAndUpdateStreak();

    await docRef.update({
      ..._buildXpUpdate(updatedDoc.data()!, earnedXp),
      'streak': newStreak,
      'lastActivityAt': FieldValue.serverTimestamp(),
    });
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

    final currentHearts = doc.data()?['hearts'] ?? 5;
    if (currentHearts <= 0) return false;

    await _usersCollection.doc(currentUserId).update({
      'hearts': FieldValue.increment(-1),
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

    // Calcular cuántos corazones regenerar (1 cada 30 minutos)
    final minutesPassed = DateTime.now().difference(lastHeartLost).inMinutes;
    final heartsToRegenerate = minutesPassed ~/ 30;

    if (heartsToRegenerate > 0) {
      final newHearts = (currentHearts + heartsToRegenerate).clamp(0, 5);

      if (newHearts > currentHearts) {
        await _usersCollection.doc(currentUserId).update({
          'hearts': newHearts,
        });
        return newHearts;
      }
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

  /// Obtiene el ranking de usuarios ordenado por XP total o semanal
  Future<List<Map<String, dynamic>>> getLeaderboard({
    int limit = 20,
    bool weekly = false,
  }) async {
    try {
      final snapshot = await _usersCollection.get();

      final users = snapshot.docs.map((doc) {
        final data = doc.data();
        final weeklyXp = _getWeeklyXpFromData(data);
        return {
          'uid': doc.id,
          'email': data['email'] ?? '',
          'totalXp': data['totalXp'] ?? 0,
          'weeklyXp': weeklyXp,
          'streak': data['streak'] ?? 0,
          'crowns': data['crowns'] ?? 0,
          'league': data['league'] ?? 'Bronce',
        };
      }).toList();

      final filteredUsers = weekly
          ? users.where((user) => (user['weeklyXp'] as int) > 0).toList()
          : users;

      // Ordenar localmente
      filteredUsers.sort(
        (a, b) => weekly
            ? (b['weeklyXp'] as int).compareTo(a['weeklyXp'] as int)
            : (b['totalXp'] as int).compareTo(a['totalXp'] as int),
      );

      // Limitar resultados
      return filteredUsers.take(limit).toList();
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
    // Usar query simple sin orderBy para evitar problemas de índice
    return _usersCollection.snapshots().map((snapshot) {
      final users = snapshot.docs.map((doc) {
        final data = doc.data();
        debugPrint(
            'Usuario encontrado: ${data['email']} - XP: ${data['totalXp']}');
        final weeklyXp = _getWeeklyXpFromData(data);
        return {
          'uid': doc.id,
          'email': data['email'] ?? '',
          'totalXp': data['totalXp'] ?? 0,
          'weeklyXp': weeklyXp,
          'streak': data['streak'] ?? 0,
          'crowns': data['crowns'] ?? 0,
        };
      }).toList();

      final filteredUsers = weekly
          ? users.where((user) => (user['weeklyXp'] as int) > 0).toList()
          : users;

      // Ordenar localmente por XP
      filteredUsers.sort(
        (a, b) => weekly
            ? (b['weeklyXp'] as int).compareTo(a['weeklyXp'] as int)
            : (b['totalXp'] as int).compareTo(a['totalXp'] as int),
      );

      return filteredUsers.take(limit).toList();
    });
  }

  // ==================== ERRORES / REPASAR ====================

  /// Guarda una pregunta fallada para repaso
  Future<void> saveMissedQuestion({
    required int lessonNumber,
    required Map<String, dynamic> question,
  }) async {
    if (currentUserId == null) return;

    // Crear un ID único para la pregunta basado en el contenido
    final questionId = '${lessonNumber}_${question['question'].hashCode}';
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
    if (currentUserId == null) return [];

    final progress = await getUserProgress();
    if (progress == null) return [];

    List<Achievement> newlyUnlocked = [];
    Map<String, dynamic> achievementsToSave = {};
    int bonusXp = 0;

    for (final achievement in AchievementsList.all) {
      // Saltar si ya está desbloqueado
      if (progress.isAchievementUnlocked(achievement.id)) continue;

      bool shouldUnlock = false;

      switch (achievement.type) {
        case AchievementType.firstLesson:
          shouldUnlock =
              progress.completedLessonsCount >= achievement.targetValue;
          break;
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
          shouldUnlock = progress.practiceCompleted >= achievement.targetValue;
          break;
        case AchievementType.firstWeek:
          final daysSinceJoin =
              DateTime.now().difference(progress.joinedAt).inDays;
          shouldUnlock = daysSinceJoin >= 7 && progress.streak >= 1;
          break;
      }

      if (shouldUnlock) {
        newlyUnlocked.add(achievement);
        achievementsToSave['unlockedAchievements.${achievement.id}'] =
            FieldValue.serverTimestamp();
        bonusXp += achievement.rewardXp;
      }
    }

    // Guardar logros desbloqueados y sumar XP de recompensa
    if (achievementsToSave.isNotEmpty) {
      final doc = await _usersCollection.doc(currentUserId).get();
      if (!doc.exists) return newlyUnlocked;

      await _usersCollection.doc(currentUserId).update({
        ...achievementsToSave,
        ..._buildXpUpdate(doc.data()!, bonusXp),
      });
    }

    return newlyUnlocked;
  }

  /// Incrementa el contador de lecciones perfectas
  Future<void> incrementPerfectLessons() async {
    if (currentUserId == null) return;

    await _usersCollection.doc(currentUserId).update({
      'perfectLessons': FieldValue.increment(1),
    });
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
    if (currentUserId == null) return;

    final docRef = _usersCollection.doc(currentUserId);
    final doc = await docRef.get();
    if (!doc.exists) return;

    await docRef.update(_buildXpUpdate(doc.data()!, xpToAdd));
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

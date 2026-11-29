import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'backend/backend_config.dart';
import 'backend/course_progress_api.dart';
import 'backend/firebase_session_token_provider.dart';
import 'firestore_service.dart';

/// Registro de lecciones y ranking en el backend desplegado (SDD-009).
///
/// Solo actúa cuando la app se compiló con `API_BASE_URL`. Firestore sigue
/// guardando corazones, racha visible y logros; PostgreSQL guarda el XP de
/// lecciones y es la fuente del ranking.
class CourseProgressSync {
  static CourseProgressSync? _instance;
  factory CourseProgressSync() => _instance ??= CourseProgressSync._create();

  final CourseProgressApi? _api;
  String? _profileUid;

  CourseProgressSync._(this._api);

  /// Constructor para pruebas o para inyectar un cliente propio.
  @visibleForTesting
  CourseProgressSync.withApi(CourseProgressApi? api) : _api = api;

  static CourseProgressSync _create() {
    try {
      final config = BackendConfig.fromEnvironment();
      if (!config.isEnabled) return CourseProgressSync._(null);
      return CourseProgressSync._(CourseProgressApi(
          config: config,
          tokens: FirebaseSessionTokenProvider(FirebaseAuth.instance)));
    } catch (_) {
      // Configuración inválida: la app sigue funcionando solo con Firestore.
      return CourseProgressSync._(null);
    }
  }

  bool get isEnabled => _api != null;

  /// Abre el intento al empezar la lección. Devuelve null si no hay backend o
  /// si falla: la lección nunca se bloquea por el servidor.
  Future<String?> startLesson(int lessonId) async {
    final api = _api;
    if (api == null || lessonId < 1 || lessonId > 30) return null;
    try {
      return await api.startLesson(lessonId);
    } catch (e) {
      debugPrint('No se abrió el intento en el servidor: $e');
      return null;
    }
  }

  /// Registra el resultado. Lanza si el servidor no confirma, para que la
  /// pantalla pueda avisar; reintentar con el mismo intento es seguro.
  Future<CourseLessonReceipt?> completeLesson(
      Future<String?>? attempt, int lessonId, int correctFirstTry) async {
    final api = _api;
    if (api == null || lessonId < 1 || lessonId > 30) return null;
    await _ensureProfile(api);
    final attemptId = await attempt ?? await api.startLesson(lessonId);
    return api.completeLesson(attemptId, correctFirstTry);
  }

  Future<List<Map<String, dynamic>>> ranking(
      {required bool weekly, int limit = 20}) async {
    final api = _api;
    if (api == null) throw StateError('Backend desactivado');
    await _ensureProfile(api);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final rows = await api.ranking(weekly: weekly, limit: limit);
    // Mismo formato que FirestoreService.getLeaderboard para reutilizar la UI.
    return [
      for (final row in rows)
        {
          'uid': row.isMe ? uid : row.rankingId,
          'displayName': row.displayName,
          'totalXp': row.xp,
          'weeklyXp': row.xp,
          'streak': row.streak,
          'crowns': 0,
        }
    ];
  }

  /// Publica el alias del usuario (si no se hizo en esta sesión). Lo usa
  /// el reporte del profesor para mostrar nombres en vez de IDs (SDD-011).
  Future<void> ensureRankingProfile() async {
    final api = _api;
    if (api == null) return;
    try {
      await _ensureProfile(api);
    } catch (e) {
      debugPrint('No se publicó el alias: $e');
    }
  }

  Future<void> _ensureProfile(CourseProgressApi api) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _profileUid == user.uid) return;
    // Mismo alias que el ranking de Firestore: derivado del email, que nunca
    // se envía completo.
    await api.saveRankingProfile(
        FirestoreService.displayNameFromEmail(user.email ?? ''));
    _profileUid = user.uid;
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'backend_config.dart';
import 'backend_failure.dart';
import 'session_token_provider.dart';

/// Recibo del servidor al registrar una lección (SDD-009).
class CourseLessonReceipt {
  final String attemptId;
  final int score;
  final int xpEarned;
  final bool firstCompletion;

  const CourseLessonReceipt({
    required this.attemptId,
    required this.score,
    required this.xpEarned,
    required this.firstCompletion,
  });
}

/// Fila del ranking servido por PostgreSQL. Nunca trae UID ni correo: [isMe]
/// lo calcula el servidor con el token de quien consulta.
class CourseRankingEntry {
  final int position;
  final String rankingId;
  final String displayName;
  final int xp;
  final int streak;
  final bool isMe;

  const CourseRankingEntry({
    required this.position,
    required this.rankingId,
    required this.displayName,
    required this.xp,
    required this.streak,
    required this.isMe,
  });
}

/// Cliente del registro de lecciones y del ranking publicados en el backend.
///
/// La app sigue calificando cada pregunta; el servidor recibe solo los
/// aciertos a la primera y aplica la política de XP, idempotencia y ranking.
class CourseProgressApi {
  final BackendConfig config;
  final SessionTokenProvider tokens;
  final http.Client Function() _clientFactory;
  final Duration timeout;

  CourseProgressApi({
    required this.config,
    required this.tokens,
    http.Client Function()? clientFactory,
    this.timeout = const Duration(seconds: 12),
  }) : _clientFactory = clientFactory ?? http.Client.new;

  bool get isEnabled => config.isEnabled;

  /// Abre un intento para una lección del curso (1 a 30).
  Future<String> startLesson(int lessonId) async {
    if (lessonId < 1 || lessonId > 30) {
      throw const BackendFailure(BackendFailureKind.requestRejected);
    }
    final data = await _request('POST', '/lessons/$lessonId/attempts', 201);
    final id = data['attemptId'];
    if (id is! String || id.isEmpty) {
      throw const BackendFailure(BackendFailureKind.invalidResponse);
    }
    return id;
  }

  /// Confirma el intento. Reenviar el mismo resultado devuelve el mismo recibo.
  Future<CourseLessonReceipt> completeLesson(
      String attemptId, int correctFirstTry) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(attemptId) ||
        correctFirstTry < 0 ||
        correctFirstTry > 128) {
      throw const BackendFailure(BackendFailureKind.requestRejected);
    }
    final data = await _request(
        'POST', '/lesson-attempts/$attemptId/complete', 200,
        body: {
          'result': {'correctFirstTry': correctFirstTry}
        });
    final score = data['score'];
    final xp = data['xpEarned'];
    final first = data['firstCompletion'];
    if (data['attemptId'] != attemptId ||
        score is! int ||
        xp is! int ||
        first is! bool) {
      throw const BackendFailure(BackendFailureKind.invalidResponse);
    }
    return CourseLessonReceipt(
        attemptId: attemptId,
        score: score,
        xpEarned: xp,
        firstCompletion: first);
  }

  /// Crea o actualiza el alias público del ranking.
  Future<void> saveRankingProfile(String displayName) async {
    final name = displayName.trim().replaceAll(RegExp(r'\s+'), ' ');
    final safe =
        name.isEmpty ? 'Estudiante' : String.fromCharCodes(name.runes.take(40));
    await _request('POST', '/leaderboard/profile', 200,
        body: {'displayName': safe});
  }

  Future<List<CourseRankingEntry>> ranking(
      {required bool weekly, int limit = 20}) async {
    final data = await _request('GET',
        '/leaderboard?period=${weekly ? 'weekly' : 'all'}&limit=$limit', 200);
    final entries = data['entries'];
    if (entries is! List) {
      throw const BackendFailure(BackendFailureKind.invalidResponse);
    }
    return [
      for (final raw in entries)
        if (raw is Map<String, dynamic>) _entry(raw) else _invalid(),
    ];
  }

  CourseRankingEntry _entry(Map<String, dynamic> raw) {
    final xp = int.tryParse('${raw['xp']}');
    final position = raw['position'];
    final rankingId = raw['rankingId'];
    final name = raw['displayName'];
    final streak = raw['streak'];
    final isMe = raw['isMe'];
    if (xp == null ||
        position is! int ||
        rankingId is! String ||
        name is! String ||
        streak is! int ||
        isMe is! bool) {
      _invalid();
    }
    return CourseRankingEntry(
        position: position,
        rankingId: rankingId,
        displayName: name,
        xp: xp,
        streak: streak,
        isMe: isMe);
  }

  Never _invalid() =>
      throw const BackendFailure(BackendFailureKind.invalidResponse);

  Future<Map<String, dynamic>> _request(
      String method, String path, int expected,
      {Map<String, dynamic>? body}) async {
    final base = config.baseUrl;
    if (base == null) throw const BackendFailure(BackendFailureKind.disabled);
    final session = tokens.captureSession();
    if (session == null) {
      throw const BackendFailure(BackendFailureKind.sessionExpired);
    }
    final client = _clientFactory();
    Future<Map<String, dynamic>> send() async {
      for (var pass = 0; pass < 2; pass++) {
        if (!tokens.isCurrent(session)) {
          throw const BackendFailure(BackendFailureKind.sessionChanged);
        }
        final token = await tokens.getIdToken(session, forceRefresh: pass == 1);
        if (token == null || token.isEmpty || RegExp(r'\s').hasMatch(token)) {
          throw const BackendFailure(BackendFailureKind.sessionExpired);
        }
        final request = http.Request(method, base.resolve('/api/v1$path'))
          ..followRedirects = false
          ..headers.addAll(
              {'Authorization': 'Bearer $token', 'Accept': 'application/json'});
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        final response =
            await http.Response.fromStream(await client.send(request));
        if (response.statusCode == 401 && pass == 0) continue;
        if (response.statusCode == expected) {
          try {
            final decoded = jsonDecode(response.body);
            if (decoded is Map<String, dynamic> &&
                decoded['data'] is Map<String, dynamic>) {
              return decoded['data'] as Map<String, dynamic>;
            }
          } catch (_) {
            // No se propaga contenido remoto.
          }
          throw const BackendFailure(BackendFailureKind.invalidResponse);
        }
        throw BackendFailure(switch (response.statusCode) {
          401 => BackendFailureKind.sessionExpired,
          403 => BackendFailureKind.accountInactive,
          >= 500 => BackendFailureKind.unavailable,
          _ => BackendFailureKind.requestRejected,
        });
      }
      throw const BackendFailure(BackendFailureKind.sessionExpired);
    }

    try {
      return await send().timeout(timeout);
    } on TimeoutException {
      throw const BackendFailure(BackendFailureKind.timeout);
    } on BackendFailure {
      rethrow;
    } catch (_) {
      throw const BackendFailure(BackendFailureKind.network);
    } finally {
      client.close();
    }
  }
}

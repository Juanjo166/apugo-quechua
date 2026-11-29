import 'dart:convert';

import 'package:duolingo_clone/data/lesson_data.dart';
import 'package:duolingo_clone/services/backend/backend_config.dart';
import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/course_progress_api.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Tokens implements SessionTokenProvider {
  final refreshes = <bool>[];
  @override
  BackendSession? captureSession() => const BackendSession('synthetic', 0);
  @override
  bool isCurrent(BackendSession value) => value.uid == 'synthetic';
  @override
  Future<String?> getIdToken(BackendSession value,
      {required bool forceRefresh}) async {
    refreshes.add(forceRefresh);
    return forceRefresh ? 'renewed' : 'original';
  }
}

const attemptId = '12345678-1234-4234-8234-123456789abc';

CourseProgressApi _api(MockClientHandler handler, [_Tokens? tokens]) =>
    CourseProgressApi(
      config: BackendConfig.parse('https://api.apugo.example'),
      tokens: tokens ?? _Tokens(),
      clientFactory: () => MockClient(handler),
    );

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json'});

Matcher _fails(BackendFailureKind kind) =>
    isA<BackendFailure>().having((e) => e.kind, 'kind', kind);

void main() {
  test('las 30 lecciones tienen 8 preguntas, como publica el backend', () {
    // Contrato con course-lesson-results.ts (apugo-lessons-v1). Si cambia la
    // cantidad, hay que publicar una nueva version en el servidor.
    for (var id = 1; id <= 30; id++) {
      expect(LessonData.getQuestions(id), hasLength(8), reason: 'leccion $id');
    }
  });

  test('abre el intento y envia solo los aciertos a la primera', () async {
    final requests = <http.Request>[];
    final api = _api((request) async {
      requests.add(request);
      if (request.url.path == '/api/v1/lessons/3/attempts') {
        return _json(201, {
          'data': {'attemptId': attemptId, 'lessonId': 3, 'exercises': []}
        });
      }
      return _json(200, {
        'data': {
          'attemptId': attemptId,
          'score': 140,
          'xpEarned': 140,
          'firstCompletion': true,
        }
      });
    });
    expect(await api.startLesson(3), attemptId);
    final receipt = await api.completeLesson(attemptId, 6);
    expect(receipt.xpEarned, 140);
    expect(
        requests.last.url.path, '/api/v1/lesson-attempts/$attemptId/complete');
    expect(jsonDecode(requests.last.body), {
      'result': {'correctFirstTry': 6}
    });
    for (final request in requests) {
      expect(request.headers['Authorization'], 'Bearer original');
      expect(request.url.scheme, 'https');
    }
  });

  test('rechaza lecciones de practica y valores fuera de rango sin red',
      () async {
    var calls = 0;
    final api = _api((_) async {
      calls++;
      return _json(500, {});
    });
    for (final id in [0, 31, 98, 99, 100]) {
      await expectLater(api.startLesson(id),
          throwsA(_fails(BackendFailureKind.requestRejected)));
    }
    await expectLater(api.completeLesson(attemptId, -1),
        throwsA(_fails(BackendFailureKind.requestRejected)));
    await expectLater(api.completeLesson('no-uuid', 3),
        throwsA(_fails(BackendFailureKind.requestRejected)));
    expect(calls, 0);
  });

  test('renueva el token una vez ante 401 y traduce errores', () async {
    final tokens = _Tokens();
    var calls = 0;
    final api = _api((request) async {
      calls++;
      return calls == 1
          ? _json(401, {})
          : _json(201, {
              'data': {'attemptId': attemptId}
            });
    }, tokens);
    expect(await api.startLesson(1), attemptId);
    expect(tokens.refreshes, [false, true]);
    await expectLater(_api((_) async => _json(503, {})).startLesson(1),
        throwsA(_fails(BackendFailureKind.unavailable)));
    await expectLater(_api((_) async => _json(403, {})).startLesson(1),
        throwsA(_fails(BackendFailureKind.accountInactive)));
    await expectLater(
        _api((_) async => _json(200, {
              'data': {
                'attemptId': 'otro',
                'score': 1,
                'xpEarned': 1,
                'firstCompletion': true
              }
            })).completeLesson(attemptId, 8),
        throwsA(_fails(BackendFailureKind.invalidResponse)));
  });

  test('el ranking se lee sin UID y el alias se acota a 40 caracteres',
      () async {
    late http.Request profile;
    final api = _api((request) async {
      if (request.method == 'POST') {
        profile = request;
        return _json(200, {
          'data': {'rankingId': attemptId, 'displayName': 'Ana'}
        });
      }
      expect(request.url.queryParameters, {'period': 'all', 'limit': '50'});
      return _json(200, {
        'data': {
          'period': 'all',
          'weekStart': null,
          'entries': [
            {
              'position': 1,
              'rankingId': attemptId,
              'displayName': 'Ana',
              'xp': '203',
              'streak': 2,
              'isMe': true,
            }
          ]
        }
      });
    });
    await api.saveRankingProfile('  ${'a' * 60}  ');
    expect((jsonDecode(profile.body) as Map)['displayName'], 'a' * 40);
    final rows = await api.ranking(weekly: false, limit: 50);
    expect(rows.single.xp, 203);
    expect(rows.single.isMe, true);
  });
}

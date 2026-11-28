import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'backend_failure.dart';
import 'session_token_provider.dart';

typedef PilotJson = Map<String, dynamic>;
const teachingProject = 'demo-apugo-teaching';

abstract interface class TeachingAccess {
  Stream<BackendSession?> get sessions;
  Future<String> role(BackendSession session);
  Future<PilotJson> request(BackendSession session, String path,
      {String method, PilotJson? body, String? cursor});
  Future<void> signIn(String account, String password);
  Future<void> signOut();
  Future<void> dispose();
}

bool resolveTeachingPilot({
  required String flag,
  required bool debug,
  required bool web,
  required bool android,
  required String api,
  required String? origin,
  required bool rewards,
}) {
  if (flag == 'false') return false;
  if (flag != 'true' ||
      !debug ||
      web == android ||
      rewards ||
      api != (web ? 'http://127.0.0.1:3002' : 'http://10.0.2.2:3002') ||
      (web && origin != 'http://127.0.0.1:8081')) {
    throw StateError('Configuracion invalida del piloto docente.');
  }
  return true;
}

class PilotHttpError implements Exception {
  final int status;
  const PilotHttpError(this.status);
}

class TeachingPilotApi {
  final Uri _origin;
  final SessionTokenProvider tokens;
  final http.Client Function() _clientFactory;

  TeachingPilotApi(String origin, this.tokens,
      {http.Client Function()? clientFactory})
      : _origin = Uri.parse(origin),
        _clientFactory = clientFactory ?? (() => http.Client()) {
    if (!{'http://127.0.0.1:3002', 'http://10.0.2.2:3002'}.contains(origin)) {
      throw const BackendFailure(BackendFailureKind.configuration);
    }
  }

  Future<String> role(BackendSession session) async {
    final response = await request(session, '/me');
    final role = (response['data'] as PilotJson)['role'];
    if (role == 'admin' || role == 'teacher' || role == 'student') {
      return role as String;
    }
    throw const BackendFailure(BackendFailureKind.invalidResponse);
  }

  Future<PilotJson> request(BackendSession session, String path,
      {String method = 'GET', PilotJson? body, String? cursor}) async {
    final segments = path.split('/').skip(1).toList();
    if (!path.startsWith('/') ||
        segments.isEmpty ||
        segments.any((s) => !RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(s))) {
      throw const BackendFailure(BackendFailureKind.configuration);
    }
    final uri = _origin.replace(
      pathSegments: [
        '',
        'api',
        'v1',
        if (path != '/me') 'teaching-pilot',
        ...segments
      ],
      queryParameters: cursor == null ? null : {'cursor': cursor},
    );
    final client = _clientFactory();
    var expired = false;
    void check() {
      if (expired) throw const BackendFailure(BackendFailureKind.timeout);
      if (!tokens.isCurrent(session)) {
        throw const BackendFailure(BackendFailureKind.sessionChanged);
      }
    }

    Future<PilotJson> send() async {
      for (var pass = 0; pass < 2; pass++) {
        check();
        final token = await tokens.getIdToken(session, forceRefresh: pass == 1);
        check();
        if (token == null ||
            token.isEmpty ||
            RegExp(r'[\s,]').hasMatch(token)) {
          throw const BackendFailure(BackendFailureKind.sessionExpired);
        }
        final req = http.Request(method, uri)
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $token';
        if (body != null) {
          req.headers['Content-Type'] = 'application/json';
          req.body = jsonEncode(body);
        }
        final response = await http.Response.fromStream(await client.send(req));
        check();
        if (response.statusCode == 401 && pass == 0) continue;
        if (response.statusCode !=
            (method == 'POST' && !path.endsWith('/state') ? 201 : 200)) {
          throw PilotHttpError(response.statusCode);
        }
        try {
          return jsonDecode(utf8.decode(response.bodyBytes)) as PilotJson;
        } catch (_) {
          throw const BackendFailure(BackendFailureKind.invalidResponse);
        }
      }
      throw const BackendFailure(BackendFailureKind.sessionExpired);
    }

    try {
      return await send().timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const BackendFailure(BackendFailureKind.timeout);
    } on PilotHttpError {
      rethrow;
    } on BackendFailure {
      rethrow;
    } catch (_) {
      throw const BackendFailure(BackendFailureKind.network);
    } finally {
      expired = true;
      client.close();
    }
  }
}

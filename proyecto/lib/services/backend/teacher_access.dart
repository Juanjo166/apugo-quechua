import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'backend_config.dart';
import 'backend_failure.dart';
import 'session_token_provider.dart';
import 'teaching_pilot_api.dart';

/// Acceso real al modulo docente/administracion dentro de la app normal de
/// ApuGO: usa la sesion de Firebase ya autenticada (sin cuentas sinteticas)
/// contra el backend real, con el mismo [BackendConfig] que el resto de la app.
class RealTeachingAccess implements TeachingAccess {
  final FirebaseAuth _auth;
  final SessionTokenProvider _tokens;
  final BackendConfig _config;
  final http.Client Function() _clientFactory;
  final Duration timeout;

  RealTeachingAccess(this._auth, this._tokens, this._config,
      {http.Client Function()? clientFactory,
      this.timeout = const Duration(seconds: 10)})
      : _clientFactory = clientFactory ?? http.Client.new;

  @override
  Stream<BackendSession?> get sessions =>
      _auth.authStateChanges().map((_) => _tokens.captureSession());

  @override
  Future<String> role(BackendSession session) async {
    final role = (await whoAmI(session));
    if (role == null) {
      throw const BackendFailure(BackendFailureKind.accountInactive);
    }
    return role;
  }

  /// A diferencia de [role], no lanza si la cuenta no esta inscrita: se usa
  /// para decidir si mostrar el punto de entrada, no dentro del panel.
  Future<String?> whoAmI(BackendSession session) async {
    final response = await request(session, '/me');
    final role = (response['data'] as PilotJson)['role'];
    return switch (role) {
      'admin' || 'teacher' || 'student' => role as String,
      null => null,
      _ => throw const BackendFailure(BackendFailureKind.invalidResponse),
    };
  }

  @override
  Future<PilotJson> request(BackendSession session, String path,
      {String method = 'GET', PilotJson? body, String? cursor}) async {
    final base = _config.baseUrl;
    if (base == null) throw const BackendFailure(BackendFailureKind.disabled);
    final segments = path.split('/').skip(1).toList();
    if (!path.startsWith('/') ||
        segments.isEmpty ||
        segments.any((s) => !RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(s))) {
      throw const BackendFailure(BackendFailureKind.configuration);
    }
    final uri = base.replace(
      pathSegments: ['api', 'v1', 'teaching-pilot', ...segments],
      queryParameters: cursor == null ? null : {'cursor': cursor},
    );
    final client = _clientFactory();
    var expired = false;
    void check() {
      if (expired) throw const BackendFailure(BackendFailureKind.timeout);
      if (!_tokens.isCurrent(session)) {
        throw const BackendFailure(BackendFailureKind.sessionChanged);
      }
    }

    Future<PilotJson> send() async {
      for (var pass = 0; pass < 2; pass++) {
        check();
        final token =
            await _tokens.getIdToken(session, forceRefresh: pass == 1);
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
        // Cualquier 2xx es éxito: algunas rutas POST (elegir rol, unirse a
        // una clase) responden 200 porque son idempotentes.
        if (response.statusCode < 200 || response.statusCode >= 300) {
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

    // Lecturas y entregas (PUT) son idempotentes: ante un fallo transitorio
    // del servidor o de red se reintentan una vez antes de mostrar el error.
    final idempotent = method == 'GET' || method == 'PUT';
    Future<PilotJson> attempt() async {
      try {
        return await send().timeout(timeout);
      } on PilotHttpError catch (error) {
        if (!idempotent || error.status < 500) rethrow;
      } on TimeoutException {
        if (!idempotent) rethrow;
      } on BackendFailure {
        rethrow;
      } catch (_) {
        if (!idempotent) rethrow;
      }
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return send().timeout(timeout);
    }

    try {
      return await attempt();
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

  @override
  Future<void> signIn(String account, String password) =>
      throw UnsupportedError(
          'El modulo docente integrado usa la sesion real de ApuGO.');

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> dispose() async {}
}

/// Resuelve y recuerda si la cuenta real tiene rol docente/administrador,
/// para decidir si mostrar el punto de entrada en Perfil. Mismo patron de
/// singleton que [FirestoreService]: siempre se obtiene la misma instancia.
class TeacherAccess {
  static final TeacherAccess _instance = TeacherAccess._internal();
  factory TeacherAccess() => _instance;
  TeacherAccess._internal();

  String? role;

  Future<void> refresh(
      RealTeachingAccess access, BackendSession session) async {
    try {
      role = await access.whoAmI(session);
    } catch (_) {
      // Sin modulo docente (404), sin red o sin permiso: solo se oculta el
      // panel; nunca debe bloquear el inicio de sesion del alumno.
      role = null;
    }
  }

  void clear() => role = null;
}

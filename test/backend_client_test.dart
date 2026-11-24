import 'dart:async';
import 'dart:convert';

import 'package:duolingo_clone/services/backend/backend_account.dart';
import 'package:duolingo_clone/services/backend/backend_account_repository.dart';
import 'package:duolingo_clone/services/backend/backend_api_client.dart';
import 'package:duolingo_clone/services/backend/backend_config.dart';
import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class TestTokens implements SessionTokenProvider {
  BackendSession? session = const BackendSession('synthetic-user', 0);
  final refreshes = <bool>[];
  Future<String?> Function(bool)? read;

  @override
  BackendSession? captureSession() => session;
  @override
  bool isCurrent(BackendSession value) =>
      value.uid == session?.uid && value.generation == session?.generation;
  @override
  Future<String?> getIdToken(BackendSession value,
      {required bool forceRefresh}) async {
    refreshes.add(forceRefresh);
    return read == null
        ? (forceRefresh ? 'renewed-token' : 'original-token')
        : read!(forceRefresh);
  }
}

const profile = {
  'id': '12345678-1234-1234-1234-123456789abc',
  'role': 'student',
  'status': 'active',
  'createdAt': '2026-11-09T12:00:00.000Z',
};

Matcher fails(BackendFailureKind kind) =>
    isA<BackendFailure>().having((error) => error.kind, 'kind', kind);

void main() {
  test(
      'sin URL se selecciona modo legado; configuracion invalida nunca lo activa',
      () {
    expect(BackendConfig.parse('').isEnabled, false);
    for (final url in [
      ' ',
      '/api',
      'ftp://api.example',
      'https://user:secret@api.example',
      'https://api.example/path',
      'https://api.example?token=secret',
      'https://api.example#x',
      'http://api.example',
      'https://api.example:99999'
    ]) {
      expect(() => BackendConfig.parse(url),
          throwsA(fails(BackendFailureKind.configuration)));
    }
    expect(BackendConfig.parse('https://api.example/').baseUrl.toString(),
        'https://api.example');
    for (final host in ['localhost', '127.0.0.1', '10.0.2.2']) {
      expect(
          BackendConfig.parse('http://$host:3000', allowLocalHttp: true)
              .isEnabled,
          true);
      expect(() => BackendConfig.parse('http://$host:3000'),
          throwsA(fails(BackendFailureKind.configuration)));
    }
    expect(
        () => BackendConfig.parse('http://localhost.evil.test',
            allowLocalHttp: true),
        throwsA(fails(BackendFailureKind.configuration)));
  });

  test('modo desactivado no pide token ni hace solicitudes', () async {
    final tokens = TestTokens();
    final api = BackendApiClient(
        config: BackendConfig.parse(''),
        tokens: tokens,
        clientFactory: () => throw StateError('No HTTP'));
    await expectLater(api.requestAccount(AccountEndpoint.me),
        throwsA(fails(BackendFailureKind.disabled)));
    expect(tokens.refreshes, isEmpty);
  });

  test(
      'bootstrap/me usan rutas fijas, Bearer y perfil tipado sin body ni redireccion',
      () async {
    final tokens = TestTokens();
    final requests = <http.Request>[];
    final api = BackendApiClient(
        config: BackendConfig.parse('https://api.example'),
        tokens: tokens,
        clientFactory: () => MockClient((request) async {
              requests.add(request);
              expect(request.headers['Authorization'], 'Bearer original-token');
              expect(request.url.host, 'api.example');
              expect(request.url.query, isEmpty);
              expect(request.body, isEmpty);
              expect(request.followRedirects, false);
              return http.Response(jsonEncode({'data': profile}), 200);
            }));
    final accounts = BackendAccountRepository(api);
    expect((await accounts.bootstrap()).role, BackendRole.student);
    expect((await accounts.me()).id, profile['id']);
    expect(requests.map((r) => '${r.method} ${r.url.path}'),
        ['POST /api/v1/auth/bootstrap', 'GET /api/v1/me']);
  });

  for (final secondStatus in [200, 401]) {
    test(
        '401 fuerza un solo refresco y reintento; segundo resultado $secondStatus',
        () async {
      final tokens = TestTokens();
      var calls = 0;
      final api = BackendApiClient(
          config: BackendConfig.parse('https://api.example'),
          tokens: tokens,
          clientFactory: () => MockClient((request) async {
                calls++;
                expect(
                    request.headers['Authorization'],
                    calls == 1
                        ? 'Bearer original-token'
                        : 'Bearer renewed-token');
                return http.Response(jsonEncode({'data': profile}),
                    calls == 1 ? 401 : secondStatus);
              }));
      if (secondStatus == 200) {
        await api.requestAccount(AccountEndpoint.bootstrap);
      } else {
        await expectLater(api.requestAccount(AccountEndpoint.bootstrap),
            throwsA(fails(BackendFailureKind.sessionExpired)));
      }
      expect(calls, 2);
      expect(tokens.refreshes, [false, true]);
    });
  }

  for (final status in [403, 503, 500, 302, 404]) {
    test(
        '$status no refresca sesion ni reintenta y no muestra mensajes remotos',
        () async {
      final tokens = TestTokens();
      var calls = 0;
      final kind = status == 403
          ? BackendFailureKind.accountInactive
          : (status == 500 || status == 503)
              ? BackendFailureKind.unavailable
              : BackendFailureKind.requestRejected;
      final api = BackendApiClient(
          config: BackendConfig.parse('https://api.example'),
          tokens: tokens,
          clientFactory: () => MockClient((_) async {
                calls++;
                return http.Response('private-provider-details', status);
              }));
      await expectLater(
          api.requestAccount(AccountEndpoint.me), throwsA(fails(kind)));
      expect(calls, 1);
      expect(tokens.refreshes, [false]);
      expect(BackendFailure(kind).toString(), isNot(contains('private')));
      expect(tokens.session, isNotNull);
    });
  }

  test(
      'timeout termina espera y una respuesta tardia 401 no renueva ni reintenta',
      () async {
    final tokens = TestTokens();
    final pending = Completer<http.Response>();
    var calls = 0;
    final api = BackendApiClient(
        config: BackendConfig.parse('https://api.example'),
        tokens: tokens,
        timeout: const Duration(milliseconds: 30),
        clientFactory: () => MockClient((_) {
              calls++;
              return pending.future;
            }));
    await expectLater(api.requestAccount(AccountEndpoint.me),
        throwsA(fails(BackendFailureKind.timeout)));
    pending.complete(http.Response('', 401));
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1);
    expect(tokens.refreshes, [false]);
  });

  test('cambio de cuenta durante HTTP descarta la respuesta sin renovar token',
      () async {
    final tokens = TestTokens();
    final api = BackendApiClient(
        config: BackendConfig.parse('https://api.example'),
        tokens: tokens,
        clientFactory: () => MockClient((_) async {
              tokens.session = const BackendSession('other-user', 1);
              return http.Response('', 401);
            }));
    await expectLater(api.requestAccount(AccountEndpoint.me),
        throwsA(fails(BackendFailureKind.sessionChanged)));
    expect(tokens.refreshes, [false]);
  });

  test('cambio de sesion del mismo UID durante token impide enviar HTTP',
      () async {
    final tokens = TestTokens();
    tokens.read = (_) async {
      tokens.session = const BackendSession('synthetic-user', 2);
      return 'old-session-token';
    };
    var calls = 0;
    final api = BackendApiClient(
        config: BackendConfig.parse('https://api.example'),
        tokens: tokens,
        clientFactory: () => MockClient((_) async {
              calls++;
              return http.Response('', 200);
            }));
    await expectLater(api.requestAccount(AccountEndpoint.me),
        throwsA(fails(BackendFailureKind.sessionChanged)));
    expect(calls, 0);
  });

  test('sesion ausente o token vacio impiden el envio', () async {
    final tokens = TestTokens()..session = null;
    final api = BackendApiClient(
        config: BackendConfig.parse('https://api.example'),
        tokens: tokens,
        clientFactory: () =>
            MockClient((_) => throw StateError('No debe enviarse')));
    await expectLater(api.requestAccount(AccountEndpoint.me),
        throwsA(fails(BackendFailureKind.sessionExpired)));
    tokens.session = const BackendSession('synthetic-user', 1);
    tokens.read = (_) async => null;
    await expectLater(api.requestAccount(AccountEndpoint.me),
        throwsA(fails(BackendFailureKind.sessionExpired)));
  });

  test('respuesta incorrecta o error de red se informa sin datos del proveedor',
      () async {
    for (final body in ['not-json', '[]', '{"data":null}']) {
      final api = BackendApiClient(
          config: BackendConfig.parse('https://api.example'),
          tokens: TestTokens(),
          clientFactory: () =>
              MockClient((_) async => http.Response(body, 200)));
      await expectLater(api.requestAccount(AccountEndpoint.me),
          throwsA(fails(BackendFailureKind.invalidResponse)));
    }
    final api = BackendApiClient(
        config: BackendConfig.parse('https://api.example'),
        tokens: TestTokens(),
        clientFactory: () =>
            MockClient((_) => throw http.ClientException('secret-token')));
    await expectLater(api.requestAccount(AccountEndpoint.me),
        throwsA(fails(BackendFailureKind.network)));
  });

  test('modelo rechaza rol, estado, fecha o ID invalidos', () {
    for (final change in [
      {'role': 'superuser'},
      {'status': 'inactive'},
      {'id': 'not-uuid'},
      {'createdAt': '2026-11-09'},
      {'createdAt': null},
    ]) {
      expect(() => BackendAccount.fromJson({...profile, ...change}),
          throwsA(fails(BackendFailureKind.invalidResponse)));
    }
  });
}

import 'package:duolingo_clone/services/backend/backend_config.dart';
import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:duolingo_clone/services/backend/teacher_access.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const owner = BackendSession('owner', 1);

class _Tokens implements SessionTokenProvider {
  BackendSession current = owner;
  @override
  BackendSession captureSession() => current;
  @override
  bool isCurrent(BackendSession session) => identical(session, current);
  @override
  Future<String> getIdToken(BackendSession session,
          {required bool forceRefresh}) async =>
      'demo';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RealTeachingAccess.whoAmI/role', () {
    test('sin rol inscrito: whoAmI devuelve null y role lanza inactiva',
        () async {
      final config =
          BackendConfig.parse('http://127.0.0.1:3000', allowLocalHttp: true);
      final access = _buildAccess(config, (request) async {
        expect(request.url.path, '/api/v1/teaching-pilot/me');
        return http.Response('{"data":{"role":null}}', 200);
      });
      expect(await access.whoAmI(owner), isNull);
      await expectLater(
          access.role(owner),
          throwsA(isA<BackendFailure>().having(
              (e) => e.kind, 'kind', BackendFailureKind.accountInactive)));
    });

    test('rol valido se resuelve igual en whoAmI y role', () async {
      final config =
          BackendConfig.parse('http://127.0.0.1:3000', allowLocalHttp: true);
      final access = _buildAccess(config,
          (request) async => http.Response('{"data":{"role":"teacher"}}', 200));
      expect(await access.whoAmI(owner), 'teacher');
      expect(await access.role(owner), 'teacher');
    });

    test('un rol inesperado del servidor se informa sin datos del proveedor',
        () async {
      final config =
          BackendConfig.parse('http://127.0.0.1:3000', allowLocalHttp: true);
      final access = _buildAccess(config,
          (request) async => http.Response('{"data":{"role":"owner"}}', 200));
      await expectLater(
          access.whoAmI(owner),
          throwsA(isA<BackendFailure>().having(
              (e) => e.kind, 'kind', BackendFailureKind.invalidResponse)));
    });
  });

  test('TeacherAccess.refresh no falla si el backend no tiene modulo docente',
      () async {
    final config =
        BackendConfig.parse('http://127.0.0.1:3000', allowLocalHttp: true);
    final access =
        _buildAccess(config, (request) async => http.Response('', 404));
    final teacher = TeacherAccess()..role = 'admin';
    await teacher.refresh(access, owner);
    expect(teacher.role, isNull);
  });

  test('sin backend configurado, request lanza disabled sin llamar a nadie',
      () async {
    final access = _buildAccess(
        BackendConfig.parse(''), (request) async => fail('no debe llamar'));
    await expectLater(
        access.request(owner, '/me'),
        throwsA(isA<BackendFailure>()
            .having((e) => e.kind, 'kind', BackendFailureKind.disabled)));
  });
}

RealTeachingAccess _buildAccess(BackendConfig config,
        Future<http.Response> Function(http.Request request) handler) =>
    RealTeachingAccess(_FakeAuth(), _Tokens(), config,
        clientFactory: () => MockClient((request) async {
              expect(request.headers['authorization'], 'Bearer demo');
              return handler(request);
            }));

class _FakeAuth extends Fake implements FirebaseAuth {}

import 'dart:async';

import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/firebase_session_token_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class TestUser extends Fake implements User {
  @override
  final String uid;
  final Future<String?> Function(bool) read;
  TestUser(this.uid, this.read);
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) => read(forceRefresh);
}

class TestAuth extends Fake implements FirebaseAuth {
  @override
  User? currentUser;
  final changes = StreamController<User?>.broadcast(sync: true);
  @override
  Stream<User?> authStateChanges() => changes.stream;
  void emit(User? user) {
    currentUser = user;
    changes.add(user);
  }
}

void main() {
  test(
      'adaptador Firebase envia forceRefresh y detecta salida/entrada del mismo UID',
      () async {
    final auth = TestAuth();
    final refreshes = <bool>[];
    final user = TestUser('synthetic-user', (force) async {
      refreshes.add(force);
      return 'synthetic-token';
    });
    auth.currentUser = user;
    final provider = FirebaseSessionTokenProvider(auth);
    try {
      final session = provider.captureSession()!;
      expect(await provider.getIdToken(session, forceRefresh: true),
          'synthetic-token');
      expect(refreshes, [true]);
      auth.emit(null);
      auth.emit(user);
      expect(provider.isCurrent(session), false);
      expect(provider.captureSession()!.generation,
          greaterThan(session.generation));
    } finally {
      await provider.dispose();
      await auth.changes.close();
    }
    expect(provider.captureSession(), isNull);
  });

  test('respuesta de token tardia de otra cuenta se descarta', () async {
    final auth = TestAuth();
    final pending = Completer<String?>();
    auth.currentUser = TestUser('first-user', (_) => pending.future);
    final provider = FirebaseSessionTokenProvider(auth);
    try {
      final result =
          provider.getIdToken(provider.captureSession()!, forceRefresh: false);
      auth.emit(TestUser('second-user', (_) async => 'new-token'));
      final assertion = expectLater(
          result,
          throwsA(isA<BackendFailure>().having(
              (e) => e.kind, 'kind', BackendFailureKind.sessionChanged)));
      pending.complete('old-token');
      await assertion;
    } finally {
      await provider.dispose();
      await auth.changes.close();
    }
  });

  test('fallo de Firebase diferencia sesion caducada de indisponibilidad',
      () async {
    for (final code in ['user-token-expired', 'network-request-failed']) {
      final auth = TestAuth()
        ..currentUser = TestUser(
            'synthetic-user',
            (_) async => throw FirebaseAuthException(
                code: code, message: 'private-detail'));
      final provider = FirebaseSessionTokenProvider(auth);
      try {
        await expectLater(
            provider.getIdToken(provider.captureSession()!,
                forceRefresh: false),
            throwsA(
              isA<BackendFailure>().having(
                  (e) => e.kind,
                  'kind',
                  code == 'user-token-expired'
                      ? BackendFailureKind.sessionExpired
                      : BackendFailureKind.unavailable),
            ));
      } finally {
        await provider.dispose();
        await auth.changes.close();
      }
    }
  });
}

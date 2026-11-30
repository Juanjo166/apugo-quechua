import 'dart:async';

import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/prepare_account_access.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:duolingo_clone/widgets/profile_access_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class Tokens implements SessionTokenProvider {
  BackendSession current = const BackendSession('a', 1);
  @override
  BackendSession? captureSession() => current;
  @override
  bool isCurrent(BackendSession session) =>
      session.uid == current.uid && session.generation == current.generation;
  @override
  Future<String?> getIdToken(BackendSession session,
          {required bool forceRefresh}) async =>
      'unused';
}

void main() {
  test('API precede a Firestore; legado solo prepara Firestore', () async {
    final tokens = Tokens();
    final calls = <String>[];
    for (final enabled in [true, false]) {
      await prepareAccountAccess(
          session: tokens.current,
          tokens: tokens,
          bootstrap: enabled
              ? () async {
                  calls.add('api');
                  return null;
                }
              : null,
          prepareProfile: () async {
            calls.add('profile');
          });
    }
    expect(calls, ['api', 'profile', 'profile']);
  });

  test('API caida no prepara Firestore ni vuelve al legado', () async {
    final tokens = Tokens();
    var profiles = 0;
    await expectLater(
        prepareAccountAccess(
            session: tokens.current,
            tokens: tokens,
            bootstrap: () async =>
                throw const BackendFailure(BackendFailureKind.unavailable),
            prepareProfile: () async {
              profiles++;
            }),
        throwsA(isA<BackendFailure>()));
    expect(profiles, 0);
  });

  test('Cambio de sesion durante API impide preparar perfil', () async {
    final tokens = Tokens();
    final pending = Completer<Object?>();
    var profiles = 0;
    final future = prepareAccountAccess(
        session: tokens.current,
        tokens: tokens,
        bootstrap: () => pending.future,
        prepareProfile: () async {
          profiles++;
        });
    final assertion = expectLater(
        future,
        throwsA(isA<BackendFailure>()
            .having((e) => e.kind, 'kind', BackendFailureKind.sessionChanged)));
    tokens.current = const BackendSession('a', 2);
    pending.complete(null);
    await assertion;
    expect(profiles, 0);
  });

  test('Cambio durante Firestore no habilita acceso', () async {
    final tokens = Tokens();
    final pending = Completer<void>();
    final future = prepareAccountAccess(
        session: tokens.current,
        tokens: tokens,
        bootstrap: null,
        prepareProfile: () => pending.future);
    final assertion = expectLater(future, throwsA(isA<BackendFailure>()));
    tokens.current = const BackendSession('b', 2);
    pending.complete();
    await assertion;
  });

  Widget app(
          {required Future<void> Function() prepare,
          Future<void> Function()? signOut,
          Key? accountKey}) =>
      MaterialApp(
          home: ProfileAccessGate(
              key: accountKey,
              prepare: prepare,
              onSignOut: signOut ?? () async {},
              homeBuilder: (_) =>
                  const Scaffold(body: Text('Inicio de prueba'))));

  Widget knownApp(Future<void> Function() prepare, List<String> calls) =>
      MaterialApp(
          home: ProfileAccessGate(
              prepare: prepare,
              onSignOut: () async {},
              isKnownAccount: () async => true,
              rememberAccount: () async => calls.add('remember'),
              forgetAccount: () async => calls.add('forget'),
              homeBuilder: (_) =>
                  const Scaffold(body: Text('Inicio de prueba'))));

  testWidgets('Cuenta conocida abre Inicio sin esperar la preparacion',
      (tester) async {
    final pending = Completer<void>();
    final calls = <String>[];
    await tester.pumpWidget(knownApp(() => pending.future, calls));
    await tester.pump();
    expect(find.text('Inicio de prueba'), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Inicio de prueba'), findsOneWidget);
    expect(calls, ['remember']);
  });

  testWidgets('Cuenta conocida rechazada por el servidor retira Inicio',
      (tester) async {
    final pending = Completer<void>();
    final calls = <String>[];
    await tester.pumpWidget(knownApp(() => pending.future, calls));
    await tester.pump();
    expect(find.text('Inicio de prueba'), findsOneWidget);
    pending.completeError(
        const BackendFailure(BackendFailureKind.accountInactive));
    await tester.pumpAndSettle();
    expect(find.text('Inicio de prueba'), findsNothing);
    expect(find.text('Reintentar'), findsNothing);
    expect(calls, ['forget']);
  });

  testWidgets('Cuenta conocida con fallo transitorio conserva Inicio',
      (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(knownApp(
        () async =>
            throw const BackendFailure(BackendFailureKind.unavailable),
        calls));
    await tester.pumpAndSettle();
    expect(find.text('Inicio de prueba'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('Carga bloquea Inicio; exito lo habilita', (tester) async {
    final pending = Completer<void>();
    await tester.pumpWidget(app(prepare: () => pending.future));
    expect(find.text('Preparando tu cuenta...'), findsOneWidget);
    expect(find.text('Inicio de prueba'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Inicio de prueba'), findsOneWidget);
  });

  for (final kind in [
    BackendFailureKind.unavailable,
    BackendFailureKind.timeout
  ]) {
    testWidgets('$kind conserva sesion y permite reintento manual',
        (tester) async {
      var calls = 0;
      var signOuts = 0;
      await tester.pumpWidget(app(prepare: () async {
        if (++calls == 1) throw BackendFailure(kind);
      }, signOut: () async {
        signOuts++;
      }));
      await tester.pumpAndSettle();
      expect(find.text(BackendFailure(kind).message), findsOneWidget);
      expect(find.text('Inicio de prueba'), findsNothing);
      expect(calls, 1);
      expect(signOuts, 0);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Inicio de prueba'), findsOneWidget);
      expect(calls, 2);
      expect(signOuts, 0);
    });
  }

  for (final kind in [
    BackendFailureKind.sessionExpired,
    BackendFailureKind.accountInactive,
    BackendFailureKind.configuration
  ]) {
    testWidgets('$kind bloquea Inicio sin bucle de reintentos', (tester) async {
      var signOuts = 0;
      await tester.pumpWidget(app(
          prepare: () async => throw BackendFailure(kind),
          signOut: () async {
            signOuts++;
          }));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsNothing);
      expect(find.text('Inicio de prueba'), findsNothing);
      await tester.tap(find.text(kind == BackendFailureKind.sessionExpired
          ? 'Volver a iniciar sesion'
          : 'Cerrar sesion'));
      await tester.pumpAndSettle();
      expect(signOuts, 1);
    });
  }

  testWidgets('Resultado tardio de cuenta anterior no abre Inicio',
      (tester) async {
    final first = Completer<void>();
    final second = Completer<void>();
    await tester.pumpWidget(
        app(accountKey: const ValueKey('a-1'), prepare: () => first.future));
    await tester.pumpWidget(
        app(accountKey: const ValueKey('a-2'), prepare: () => second.future));
    first.complete();
    await tester.pump();
    expect(find.text('Inicio de prueba'), findsNothing);
    second.complete();
    await tester.pumpAndSettle();
    expect(find.text('Inicio de prueba'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Error de perfil y de cierre no filtran excepciones',
      (tester) async {
    await tester.pumpWidget(app(
        prepare: () async => throw Exception('secret'),
        signOut: () async => throw Exception('secret')));
    await tester.pumpAndSettle();
    expect(find.textContaining('secret'), findsNothing);
    await tester.tap(find.text('Cerrar sesion'));
    await tester.pumpAndSettle();
    expect(
        find.text('No pudimos cerrar la sesion. Reintenta.'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
  });
}

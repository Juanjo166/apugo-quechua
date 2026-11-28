import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:duolingo_clone/screens/rewards_trial/rewards_trial_app.dart';
import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_access.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_config.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

RewardsTrialConfig? resolve(
        {String flag = 'true',
        bool debug = true,
        bool web = true,
        bool android = false,
        String project = 'demo-apugo',
        String api = 'http://127.0.0.1:3002',
        String origin = rewardsTrialWebOrigin}) =>
    RewardsTrialConfig.resolve(
        flag: flag,
        debug: debug,
        web: web,
        android: android,
        projectId: project,
        apiBaseUrl: api,
        webOrigin: origin);

class FakeTrialAccess implements RewardsTrialAccess {
  final events = StreamController<BackendSession?>();
  final calls = <String>[];
  Future<void> Function(BackendSession)? onPrepare;
  @override
  Stream<BackendSession?> get sessions => events.stream;
  @override
  Future<void> signIn(String email, String password) async {
    calls.add('auth:$email');
    events.add(BackendSession(rewardsTrialIdentities.keys.first, 1));
  }

  @override
  Future<void> prepare(BackendSession session) async {
    calls.add('bootstrap:${session.generation}');
    await onPrepare?.call(session);
  }

  @override
  Future<void> signOut() async => events.add(null);
  @override
  Future<void> dispose() => events.close();
}

void main() {
  test(
      'flag ausente conserva el modo previo y el laboratorio solo admite destinos locales exactos',
      () {
    expect(
        resolve(
            flag: 'false', project: 'otro', origin: 'https://example.invalid'),
        isNull);
    expect(resolve()!.backend.baseUrl!.host, '127.0.0.1');
    expect(
        resolve(web: false, android: true, api: 'http://10.0.2.2:3002')!
            .backend
            .baseUrl!
            .host,
        '10.0.2.2');
    for (final configuration in [
      () => resolve(flag: '1'),
      () => resolve(debug: false),
      () => resolve(web: false),
      () => resolve(android: true),
      () => resolve(project: 'apugo-pruebas'),
      () => resolve(origin: 'http://localhost:8081'),
      () => resolve(api: 'http://127.0.0.1:3003'),
      () => resolve(web: false, android: true)
    ]) {
      expect(configuration, throwsStateError);
    }
  });

  test(
      'las identidades permitidas coinciden con las cuentas sinteticas del backend',
      () {
    final fixture = jsonDecode(
        File('backend/test/fixtures/flutter-rewards-trial-accounts.v1.json')
            .readAsStringSync()) as List;
    expect(rewardsTrialIdentities,
        {for (final entry in fixture) entry['uid']: entry['email']});
  });

  testWidgets(
      'el laboratorio solo usa Auth y bootstrap; ante error mantiene el acceso bloqueado',
      (tester) async {
    final access = FakeTrialAccess();
    access.onPrepare =
        (_) async => throw const BackendFailure(BackendFailureKind.unavailable);
    await tester.pumpWidget(RewardsTrialApp(access: access));
    access.events.add(null);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'synthetic-password');
    await tester.tap(find.text('Entrar al laboratorio'));
    await tester.pumpAndSettle();
    expect(access.calls, ['auth:trial-owner@apugo.invalid', 'bootstrap:1']);
    expect(find.text('Cuenta SQL preparada'), findsNothing);
    access.onPrepare = (_) async {};
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(access.calls,
        ['auth:trial-owner@apugo.invalid', 'bootstrap:1', 'bootstrap:1']);
    expect(find.text('Cuenta SQL preparada'), findsOneWidget);
    await tester.tap(find.text('Cerrar sesion'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar al laboratorio'), findsOneWidget);
  });

  testWidgets('un bootstrap tardio no desbloquea otra sesion', (tester) async {
    final access = FakeTrialAccess();
    final first = Completer<void>();
    final second = Completer<void>();
    access.onPrepare =
        (session) => session.generation == 1 ? first.future : second.future;
    await tester.pumpWidget(RewardsTrialApp(access: access));
    access.events.add(BackendSession(rewardsTrialIdentities.keys.first, 1));
    await tester.pump();
    access.events.add(BackendSession(rewardsTrialIdentities.keys.last, 2));
    await tester.pump();
    first.complete();
    await tester.pump();
    expect(find.text('Cuenta SQL preparada'), findsNothing);
    second.complete();
    await tester.pumpAndSettle();
    expect(access.calls, ['bootstrap:1', 'bootstrap:2']);
    expect(find.text('Cuenta SQL preparada'), findsOneWidget);
  });
}

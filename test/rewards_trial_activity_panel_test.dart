import 'dart:convert';

import 'package:duolingo_clone/screens/rewards_trial/rewards_trial_activity_panel.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_api.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_workflow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'rewards_trial_workflow_test.dart' as fixture;

Future<void> mount(WidgetTester tester, RewardsTrialWorkflow workflow,
    {DateTime Function()? clock}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: RewardsTrialActivityPanel(
            workflow: workflow,
            session: fixture.owner,
            clock: clock ?? DateTime.now),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('recupera el mismo envio y muestra XP solo con recibo',
      (tester) async {
    final store = fixture.MemoryStorage();
    final requests = <(String, String)>[];
    var credits = 0;
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () => MockClient((request) async {
              if (request.url.path.endsWith('/attempts')) {
                return fixture.opened();
              }
              final submission = (request.url.path, request.body);
              if (!requests.contains(submission)) credits++;
              requests.add(submission);
              // Simulate a committed award whose first response was lost.
              return requests.length == 1
                  ? http.Response('', 503)
                  : fixture.completed();
            }));
    await mount(tester, RewardsTrialWorkflow(api, store));
    await tap(tester, 'Lección');
    await tap(tester, 'A');
    await tap(tester, 'Confirmar actividad');
    expect(find.textContaining('Pendiente de confirmar'), findsOneWidget);
    expect(find.text('20 XP confirmados'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, RewardsTrialWorkflow(api, store));
    await tap(tester, 'Reenviar el mismo envío');
    expect(requests, [requests.first, requests.first]);
    expect(requests.first.$1, contains(fixture.attemptId));
    expect(credits, 1);
    expect(find.text('20 XP confirmados'), findsOneWidget);
    await tap(tester, 'Cerrar recibo');
    expect(find.text('Lección'), findsOneWidget);
    expect(requests, hasLength(2));
  });

  testWidgets('contrarreloj espera el acuse y finaliza sin enviar respuestas',
      (tester) async {
    var now = DateTime.parse(fixture.at);
    final end = now.add(const Duration(seconds: 10));
    final opened = jsonDecode(fixture.opened(timed: true).body) as Map;
    opened['data']['playEndsAt'] = end.toIso8601String();
    opened['data']['expiresAt'] =
        end.add(const Duration(minutes: 1)).toIso8601String();
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () => MockClient((request) async {
              if (request.url.path == '/api/v1/practice-attempts') {
                expect(jsonDecode(request.body), {'mode': 'timed'});
                return http.Response(jsonEncode(opened), 201);
              }
              if (request.url.path.endsWith('/answers')) {
                expect(jsonDecode(request.body),
                    {'sequence': 1, 'exerciseId': 'item-1', 'optionId': 'a'});
                return fixture.jsonResponse(200, {
                  'data': {'sequence': 1, 'acceptedAt': fixture.at}
                });
              }
              expect(request.url.path,
                  '/api/v1/practice-attempts/${fixture.attemptId}/complete');
              expect(request.body, isEmpty);
              return fixture.jsonResponse(200, {
                'data': {
                  'attemptId': fixture.attemptId,
                  'confirmedAt': end.toIso8601String(),
                  'score': 10,
                  'xpEarned': 10,
                  'remainingToday': 190,
                }
              });
            }));
    await mount(tester, RewardsTrialWorkflow(api, fixture.MemoryStorage()),
        clock: () => now);
    await tap(tester, 'Contrarreloj');
    expect(find.text('Tiempo orientativo: 10 s'), findsOneWidget);
    await tap(tester, 'A');
    await tap(tester, 'Enviar respuesta');
    expect(find.text('Respuesta 1 registrada por NestJS.'), findsOneWidget);
    expect(find.textContaining('XP confirmados'), findsNothing);
    await tap(tester, 'Continuar contrarreloj');
    expect(find.textContaining('Todas las respuestas'), findsOneWidget);
    now = end;
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, 'Confirmar contrarreloj');
    expect(find.text('10 XP confirmados'), findsOneWidget);
    expect(find.text('Cupo restante al confirmar: 190 XP'), findsOneWidget);
  });

  testWidgets('un intento vencido no se reenvia ni abre uno nuevo',
      (tester) async {
    var requests = 0;
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () => MockClient((request) async {
              requests++;
              return request.url.path.endsWith('/attempts')
                  ? fixture.opened()
                  : http.Response('', 410);
            }));
    await mount(tester, RewardsTrialWorkflow(api, fixture.MemoryStorage()));
    await tap(tester, 'Lección');
    await tap(tester, 'A');
    await tap(tester, 'Confirmar actividad');
    expect(find.text('El intento venció sin confirmarse.'), findsOneWidget);
    expect(find.text('Reenviar el mismo envío'), findsNothing);
    expect(find.text('Contrarreloj'), findsNothing);
    await tap(tester, 'Descartar registro local');
    await tap(tester, 'Cancelar');
    expect(find.text('Contrarreloj'), findsNothing);
    await tap(tester, 'Descartar registro local');
    await tap(tester, 'Descartar');
    expect(find.text('Contrarreloj'), findsOneWidget);
    expect(requests, 2);
  });
}

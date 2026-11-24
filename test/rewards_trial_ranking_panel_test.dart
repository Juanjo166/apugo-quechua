import 'dart:async';
import 'dart:convert';

import 'package:duolingo_clone/screens/rewards_trial/rewards_trial_ranking_panel.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_api.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'rewards_trial_workflow_test.dart' as fixture;

http.Response _rankingResponse({
  required String period,
  String? weekStart,
  List<Map<String, Object?>> entries = const [],
}) =>
    http.Response(
        jsonEncode({
          'data': {
            'period': period,
            'weekStart': weekStart,
            'entries': entries,
          }
        }),
        200);

Future<void> _mount(WidgetTester tester, RewardsTrialApi api,
    {Listenable? refreshSignal,
    BackendSession session = fixture.owner}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: RewardsTrialRankingPanel(
          api: api, session: session, refreshSignal: refreshSignal),
    ),
  ));
}

void main() {
  testWidgets('muestra XP exacto, marca la fila propia y el vacio',
      (tester) async {
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () => MockClient((request) async {
              expect(request.url.path, '/api/v1/leaderboard');
              expect(request.url.queryParameters['period'], 'all');
              return _rankingResponse(period: 'all', entries: [
                {
                  'position': 1,
                  'rankingId': fixture.attemptId,
                  'displayName': 'Peer sintetico',
                  'xp': '1234567890123456789',
                  'streak': 3,
                  'isMe': false,
                },
                {
                  'position': 2,
                  'rankingId': fixture.attemptId,
                  'displayName': 'Owner sintetico',
                  'xp': '40',
                  'streak': 1,
                  'isMe': true,
                },
              ]);
            }));
    await _mount(tester, api);
    await tester.pumpAndSettle();
    expect(find.text('1234567890123456789 XP'), findsOneWidget);
    expect(find.text('40 XP'), findsOneWidget);
    expect(
        find.text('No apareces en este top. No inventamos una posicion fuera de la lista.'),
        findsNothing);
  });

  testWidgets('estado vacio no inventa un puesto', (tester) async {
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () =>
            MockClient((request) async => _rankingResponse(period: 'all')));
    await _mount(tester, api);
    await tester.pumpAndSettle();
    expect(find.text('Todavia no hay datos de ranking para este periodo.'),
        findsOneWidget);
  });

  testWidgets('un error de red muestra reintento sin mutar nada',
      (tester) async {
    var calls = 0;
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () => MockClient((request) async {
              calls++;
              if (calls == 1) return http.Response('', 503);
              return _rankingResponse(period: 'all', entries: [
                {
                  'position': 1,
                  'rankingId': fixture.attemptId,
                  'displayName': 'Owner sintetico',
                  'xp': '5',
                  'streak': 0,
                  'isMe': true,
                }
              ]);
            }));
    await _mount(tester, api);
    await tester.pumpAndSettle();
    expect(find.text('No pudimos consultar el ranking. Reintenta.'),
        findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('5 XP'), findsOneWidget);
    expect(calls, 2);
    // Solo se emitieron solicitudes GET; nunca un metodo de escritura.
  });

  testWidgets(
      'una respuesta tardia del periodo anterior no sobrescribe el actual',
      (tester) async {
    final pendingAll = Completer<http.Response>();
    final pendingWeekly = Completer<http.Response>();
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () => MockClient((request) async {
              final period = request.url.queryParameters['period'];
              return period == 'weekly'
                  ? pendingWeekly.future
                  : pendingAll.future;
            }));
    await _mount(tester, api);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.text('Semanal'));
    await tester.pump();

    pendingWeekly.complete(_rankingResponse(
        period: 'weekly',
        weekStart: '2026-11-09',
        entries: [
          {
            'position': 1,
            'rankingId': fixture.attemptId,
            'displayName': 'Semanal sintetico',
            'xp': '77',
            'streak': 2,
            'isMe': true,
          }
        ]));
    await tester.pumpAndSettle();
    expect(find.text('Semana desde 2026-11-09'), findsOneWidget);
    expect(find.text('77 XP'), findsOneWidget);

    pendingAll.complete(_rankingResponse(period: 'all', entries: [
      {
        'position': 1,
        'rankingId': fixture.attemptId,
        'displayName': 'General sintetico',
        'xp': '9999',
        'streak': 9,
        'isMe': true,
      }
    ]));
    await tester.pumpAndSettle();
    // La respuesta general llego tarde y no debe reemplazar lo semanal visible.
    expect(find.text('77 XP'), findsOneWidget);
    expect(find.text('9999 XP'), findsNothing);
  });

  testWidgets('el refreshSignal recarga al confirmar una actividad',
      (tester) async {
    var calls = 0;
    final api = RewardsTrialApi(fixture.config, fixture.Tokens(),
        clientFactory: () => MockClient((request) async {
              calls++;
              return _rankingResponse(period: 'all', entries: [
                {
                  'position': 1,
                  'rankingId': fixture.attemptId,
                  'displayName': 'Owner sintetico',
                  'xp': '${calls * 10}',
                  'streak': 0,
                  'isMe': true,
                }
              ]);
            }));
    final signal = ValueNotifier<int>(0);
    await _mount(tester, api, refreshSignal: signal);
    await tester.pumpAndSettle();
    expect(find.text('10 XP'), findsOneWidget);
    signal.value++;
    await tester.pumpAndSettle();
    expect(find.text('20 XP'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('cambiar de sesion descarta una respuesta tardia anterior',
      (tester) async {
    final pendingOwner = Completer<http.Response>();
    var calls = 0;
    final tokens = fixture.Tokens();
    final api = RewardsTrialApi(fixture.config, tokens,
        clientFactory: () => MockClient((request) async {
              calls++;
              return calls == 1
                  ? pendingOwner.future
                  : _rankingResponse(period: 'all', entries: [
                      {
                        'position': 1,
                        'rankingId': fixture.attemptId,
                        'displayName': 'Peer sintetico',
                        'xp': '1',
                        'streak': 0,
                        'isMe': true,
                      }
                    ]);
            }));
    await _mount(tester, api, session: fixture.owner);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    tokens.current = fixture.peer;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RewardsTrialRankingPanel(api: api, session: fixture.peer),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1 XP'), findsOneWidget);

    pendingOwner.complete(_rankingResponse(period: 'all', entries: [
      {
        'position': 1,
        'rankingId': fixture.attemptId,
        'displayName': 'Owner sintetico',
        'xp': '999',
        'streak': 0,
        'isMe': true,
      }
    ]));
    await tester.pumpAndSettle();
    expect(find.text('1 XP'), findsOneWidget);
    expect(find.text('999 XP'), findsNothing);
  });
}

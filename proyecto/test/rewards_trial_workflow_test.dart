import 'dart:async';
import 'dart:convert';

import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_api.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_config.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_models.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_storage.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_storage_port.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_workflow.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const attemptId = '50000000-0000-4000-8000-000000000001';
const owner = BackendSession('synthetic-flutter-owner', 1);
const peer = BackendSession('synthetic-flutter-peer', 2);
const at = '2026-11-12T12:00:00.000Z';
final config = RewardsTrialConfig.resolve(
    flag: 'true',
    debug: true,
    web: true,
    android: false,
    projectId: rewardsTrialProject,
    apiBaseUrl: 'http://127.0.0.1:3002',
    webOrigin: rewardsTrialWebOrigin)!;

http.Response jsonResponse(int status, TrialJson value) =>
    http.Response(jsonEncode(value), status);
http.Response opened({bool timed = false}) => jsonResponse(201, {
      'data': {
        'attemptId': attemptId,
        'exerciseVersion': 'synthetic-lesson-1-v1',
        'contentVersion': 'synthetic-timed-v1',
        'expiresAt': at,
        'playEndsAt': timed ? at : null,
        'exercises': [
          {
            'id': 'item-1',
            'prompt': 'Demo',
            'options': [
              {'id': 'a', 'label': 'A'}
            ]
          },
        ],
      }
    });
http.Response completed() => jsonResponse(200, {
      'data': {
        'attemptId': attemptId,
        'confirmedAt': at,
        'score': 20,
        'xpEarned': 20,
        'firstCompletion': true,
        'isPerfect': true
      }
    });

class Tokens implements SessionTokenProvider {
  BackendSession current = owner;
  final refresh = <bool>[];
  @override
  BackendSession captureSession() => current;
  @override
  bool isCurrent(BackendSession session) =>
      current.uid == session.uid && current.generation == session.generation;
  @override
  Future<String> getIdToken(BackendSession session,
      {required bool forceRefresh}) async {
    refresh.add(forceRefresh);
    return forceRefresh ? 'demo-new-token' : 'demo-token';
  }
}

class MemoryStorage implements TrialJournalStorage {
  final data = <String, String>{};
  @override
  Future<String?> read(String scope) async => data[scope];
  @override
  Future<bool> compareAndSet(
      String scope, String? expected, String? replacement) async {
    if (data[scope] != expected) return false;
    if (replacement == null) {
      data.remove(scope);
    } else {
      data[scope] = replacement;
    }
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('un inicio ambiguo reserva sin reintentar ni inventar un ID', () async {
    final store = MemoryStorage();
    var requests = 0;
    final api = RewardsTrialApi(config, Tokens(),
        clientFactory: () => MockClient((req) async {
              requests++;
              expect(req.followRedirects, false);
              expect(req.url.toString(),
                  'http://127.0.0.1:3002/api/v1/lessons/1/attempts');
              expect(store.data.values.single, contains('starting'));
              return http.Response('', 503);
            }));
    final workflow = RewardsTrialWorkflow(api, store);
    await expectLater(workflow.start(owner, TrialActivity.lesson),
        throwsA(isA<BackendFailure>()));
    await expectLater(
        RewardsTrialWorkflow(api, store).start(owner, TrialActivity.lesson),
        throwsA(isA<TrialJournalConflict>()));
    expect(requests, 1);
    final pending = (await workflow.load(owner))!;
    expect(pending.attempt, isNull);
    await workflow.discard(owner, pending);
    expect(await workflow.load(owner), isNull);
  });

  test(
      'timeout conserva el envio antes de HTTP; otra sesion no lo ve y reinicio lo reenvia identico',
      () async {
    final storage = MemoryStorage();
    final tokens = Tokens();
    final lost = Completer<http.Response>();
    final transmitted = <String>[];
    final api = RewardsTrialApi(config, tokens,
        timeout: const Duration(milliseconds: 50),
        clientFactory: () => MockClient((req) async {
              if (req.url.path.endsWith('/attempts')) return opened();
              expect(storage.data.values.single, contains('pending'));
              expect(storage.data.values.single, isNot(contains('demo-token')));
              transmitted.add('${req.url.path}:${req.body}');
              return transmitted.length == 1 ? lost.future : completed();
            }));
    final first = RewardsTrialWorkflow(api, storage);
    await first.start(owner, TrialActivity.lesson);
    await expectLater(
        first.submit(owner, TrialComplete([TrialAnswer('item-1', 'a')])),
        throwsA(isA<BackendFailure>()
            .having((e) => e.kind, 'kind', BackendFailureKind.timeout)));
    tokens.current = peer;
    final restarted = RewardsTrialWorkflow(api, storage);
    expect(await restarted.load(peer), isNull);
    await expectLater(restarted.resume(owner), throwsA(isA<BackendFailure>()));
    tokens.current = const BackendSession('synthetic-flutter-owner', 3);
    final receipt = await restarted.resume(tokens.current);
    expect(receipt.phase, TrialPhase.confirmed);
    expect((receipt.outcome as TrialReceipt).xpEarned, 20);
    expect(transmitted, hasLength(2));
    expect(transmitted[0], transmitted[1]);
    lost.complete(completed());
    final reopened = RewardsTrialWorkflow(api, storage);
    final visible = (await reopened.load(tokens.current))!;
    expect(visible.phase, TrialPhase.confirmed);
    await reopened.acknowledge(tokens.current, visible);
    expect(await reopened.load(tokens.current), isNull);
  });

  test(
      'contrarreloj conserva acuse antes de avanzar y distingue un cierre del juego',
      () async {
    final storage = MemoryStorage();
    final tokens = Tokens();
    final api = RewardsTrialApi(config, tokens,
        clientFactory: () => MockClient((req) async {
              if (req.url.path == '/api/v1/practice-attempts') {
                return opened(timed: true);
              }
              final body = jsonDecode(req.body) as Map;
              if (body['sequence'] == 1) {
                return jsonResponse(200, {
                  'data': {'sequence': 1, 'acceptedAt': at}
                });
              }
              return jsonResponse(409, {
                'error': {'code': 'timed_window_closed'}
              });
            }));
    final workflow = RewardsTrialWorkflow(api, storage);
    await workflow.start(owner, TrialActivity.timed);
    final ack = await workflow.submit(
        owner, TrialTimedAnswer(1, TrialAnswer('item-1', 'a')));
    expect(ack.phase, TrialPhase.acknowledged);
    final reopened = RewardsTrialWorkflow(api, storage);
    expect((await reopened.load(owner))!.nextSequence, 1);
    await reopened.acknowledge(owner, (await reopened.load(owner))!);
    expect((await reopened.load(owner))!.nextSequence, 2);
    final closed = await reopened.submit(
        owner, TrialTimedAnswer(2, TrialAnswer('item-2', 'a')));
    expect(closed.failure, TrialFailureKind.windowClosed);
    await reopened.acknowledge(owner, (await reopened.load(owner))!);
    expect((await reopened.load(owner))!.nextSequence, 2);
  });

  test(
      'ranking conserva XP exacto, refresca 401 una vez y descarta una respuesta tardia',
      () async {
    final tokens = Tokens();
    final requestArrived = Completer<void>();
    final lateResponse = Completer<http.Response>();
    var requests = 0;
    final body = {
      'data': {
        'period': 'all',
        'weekStart': null,
        'entries': [
          {
            'position': 1,
            'rankingId': attemptId,
            'displayName': 'Demo',
            'xp': '9007199254740993',
            'streak': 0,
            'isMe': true
          },
        ]
      }
    };
    final api = RewardsTrialApi(config, tokens,
        clientFactory: () => MockClient((req) async {
              expect(req.method, 'GET');
              expect(req.url.queryParameters, {'period': 'all', 'limit': '20'});
              requests++;
              if (requests == 1) return http.Response('', 401);
              if (requests == 2) return jsonResponse(200, body);
              requestArrived.complete();
              return lateResponse.future;
            }));
    expect((await api.ranking(owner, TrialPeriod.all)).entries.single.xp,
        '9007199254740993');
    expect(tokens.refresh, [false, true]);
    final ranking = api.ranking(owner, TrialPeriod.all);
    final assertion = expectLater(
        ranking,
        throwsA(isA<BackendFailure>()
            .having((e) => e.kind, 'kind', BackendFailureKind.sessionChanged)));
    await requestArrived.future;
    tokens.current = peer;
    lateResponse.complete(jsonResponse(200, body));
    await assertion;
  });

  test(
      'Chrome: dos conexiones IndexedDB no pisan la reserva y una nueva conserva el valor',
      () async {
    final scope = 'browser-test-${DateTime.now().microsecondsSinceEpoch}';
    final first = createTrialJournalStorage();
    final second = createTrialJournalStorage();
    final changes = await Future.wait([
      first.compareAndSet(scope, null, 'first'),
      second.compareAndSet(scope, null, 'second')
    ]);
    expect(changes.where((value) => value), hasLength(1));
    final reopened = createTrialJournalStorage();
    final value = changes[0] ? 'first' : 'second';
    expect(await reopened.read(scope), value);
    expect(await reopened.compareAndSet(scope, 'stale', 'lost'), false);
    expect(await reopened.compareAndSet(scope, value, null), true);
  }, skip: !kIsWeb);

  test(
      'Android: el puerto entrega CAS al canal nativo y conserva el scope al recrearse',
      () async {
    const channel = MethodChannel('apugo/rewards_trial');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final store = MemoryStorage();
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args =
          trialObject(Map<String, dynamic>.from(call.arguments as Map));
      final scope = args['scope'] as String;
      if (call.method == 'journalRead') return store.read(scope);
      expect(call.method, 'journalCompareAndSet');
      return store.compareAndSet(
          scope, args['expected'] as String?, args['replacement'] as String?);
    });
    try {
      expect(
          await createTrialJournalStorage()
              .compareAndSet('owner', null, 'pending'),
          true);
      expect(await createTrialJournalStorage().read('owner'), 'pending');
      expect(await createTrialJournalStorage().read('peer'), isNull);
      expect(
          await createTrialJournalStorage()
              .compareAndSet('owner', null, 'other'),
          false);
    } finally {
      messenger.setMockMethodCallHandler(channel, null);
    }
  }, skip: kIsWeb);
}

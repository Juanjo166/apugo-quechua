import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'backend_failure.dart';
import 'rewards_trial_config.dart';
import 'rewards_trial_models.dart';
import 'session_token_provider.dart';

enum TrialFailureKind {
  conflict,
  inProgress,
  windowClosed,
  expired,
  rateLimited,
  rejected
}

class TrialFailure implements Exception {
  final TrialFailureKind kind;
  const TrialFailure(this.kind);
  @override
  String toString() => 'TrialFailure(${kind.name})';
}

class RewardsTrialApi {
  final RewardsTrialConfig config;
  final SessionTokenProvider tokens;
  final http.Client Function() _clientFactory;
  final Duration timeout;

  RewardsTrialApi(this.config, this.tokens,
      {http.Client Function()? clientFactory,
      this.timeout = const Duration(seconds: 10)})
      : _clientFactory = clientFactory ?? http.Client.new;

  Future<TrialAttempt> start(BackendSession session, TrialActivity activity,
      {int contentId = 1}) {
    trialInt(contentId, min: 1);
    final path = switch (activity) {
      TrialActivity.lesson => '/lessons/$contentId/attempts',
      TrialActivity.dialogue => '/dialogues/$contentId/attempts',
      _ => '/practice-attempts',
    };
    return _request(session, path, 'POST', 201,
        (data) => TrialAttempt.fromJson(activity, data),
        body: path == '/practice-attempts' ? {'mode': activity.name} : null);
  }

  Future<TrialAck> answerTimed(BackendSession session, TrialAttempt attempt,
      int sequence, TrialAnswer answer) {
    if (attempt.activity != TrialActivity.timed) {
      throw ArgumentError('Intento no cronometrado.');
    }
    trialInt(sequence, min: 1, max: 128);
    return _request(
        session, '/practice-attempts/${attempt.id}/answers', 'POST', 200,
        (data) {
      final ack = TrialAck.fromJson(data);
      if (ack.sequence != sequence) {
        throw const FormatException('Secuencia inesperada.');
      }
      return ack;
    }, body: {'sequence': sequence, ...answer.toJson()});
  }

  Future<TrialReceipt> complete(BackendSession session, TrialAttempt attempt,
      List<TrialAnswer>? answers) {
    final timed = attempt.activity == TrialActivity.timed;
    if (timed != (answers == null) || (answers?.length ?? 0) > 128) {
      throw ArgumentError('Confirmacion invalida.');
    }
    final group = switch (attempt.activity) {
      TrialActivity.lesson => 'lesson',
      TrialActivity.dialogue => 'dialogue',
      _ => 'practice',
    };
    return _request(
        session, '/$group-attempts/${attempt.id}/complete', 'POST', 200,
        (data) {
      final receipt = TrialReceipt.fromJson(attempt.activity, data);
      if (receipt.attemptId != attempt.id) {
        throw const FormatException('Recibo de otro intento.');
      }
      return receipt;
    },
        body: timed
            ? null
            : {
                'answers': [for (final answer in answers!) answer.toJson()]
              });
  }

  Future<TrialRanking> ranking(BackendSession session, TrialPeriod period,
      {int limit = 20}) {
    trialInt(limit, min: 1, max: 50);
    return _request(
        session, '/leaderboard?period=${period.name}&limit=$limit', 'GET', 200,
        (data) {
      final ranking = TrialRanking.fromJson(data);
      if (ranking.period != period || ranking.entries.length > limit) {
        throw const FormatException('Ranking inesperado.');
      }
      return ranking;
    });
  }

  Future<T> _request<T>(BackendSession session, String path, String method,
      int expected, T Function(TrialJson) parse,
      {TrialJson? body}) async {
    final client = _clientFactory();
    var done = false;
    void check() {
      if (done) throw const BackendFailure(BackendFailureKind.timeout);
      if (!tokens.isCurrent(session)) {
        throw const BackendFailure(BackendFailureKind.sessionChanged);
      }
    }

    Future<T> send() async {
      for (var pass = 0; pass < 2; pass++) {
        check();
        final token = await tokens.getIdToken(session, forceRefresh: pass == 1);
        check();
        if (token == null ||
            token.isEmpty ||
            RegExp(r'[\s,]').hasMatch(token)) {
          throw const BackendFailure(BackendFailureKind.sessionExpired);
        }
        final request = http.Request(
            method, config.backend.baseUrl!.resolve('/api/v1$path'))
          ..followRedirects = false
          ..headers.addAll(
              {'Authorization': 'Bearer $token', 'Accept': 'application/json'});
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        final response =
            await http.Response.fromStream(await client.send(request));
        check();
        if (response.statusCode == expected) {
          try {
            return parse(
                trialObject(trialObject(jsonDecode(response.body))['data']));
          } catch (_) {
            throw const BackendFailure(BackendFailureKind.invalidResponse);
          }
        }
        if (response.statusCode == 401 && pass == 0) continue;
        throw _failure(response);
      }
      throw const BackendFailure(BackendFailureKind.sessionExpired);
    }

    try {
      return await send().timeout(timeout);
    } on TimeoutException {
      throw const BackendFailure(BackendFailureKind.timeout);
    } on BackendFailure {
      rethrow;
    } on TrialFailure {
      rethrow;
    } catch (_) {
      throw const BackendFailure(BackendFailureKind.network);
    } finally {
      done = true;
      client.close();
    }
  }

  Exception _failure(http.Response response) {
    switch (response.statusCode) {
      case 401:
        return const BackendFailure(BackendFailureKind.sessionExpired);
      case 403:
        return const BackendFailure(BackendFailureKind.accountInactive);
      case 410:
        return const TrialFailure(TrialFailureKind.expired);
      case 429:
        return const TrialFailure(TrialFailureKind.rateLimited);
      case >= 500:
        return const BackendFailure(BackendFailureKind.unavailable);
      case 409:
        Object? code;
        try {
          code = trialObject(
              trialObject(jsonDecode(response.body))['error'])['code'];
        } catch (_) {
          // No propagar texto ni detalles del servidor.
        }
        return TrialFailure(switch (code) {
          'attempt_conflict' => TrialFailureKind.conflict,
          'attempt_in_progress' => TrialFailureKind.inProgress,
          'timed_window_closed' => TrialFailureKind.windowClosed,
          _ => TrialFailureKind.rejected,
        });
      case 400 || 404 || 413:
        return const TrialFailure(TrialFailureKind.rejected);
      default:
        return const BackendFailure(BackendFailureKind.invalidResponse);
    }
  }
}

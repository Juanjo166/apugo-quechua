import 'dart:convert';
import 'dart:math';

import 'backend_failure.dart';
import 'rewards_trial_api.dart';
import 'rewards_trial_config.dart';
import 'rewards_trial_models.dart';
import 'rewards_trial_storage_port.dart';
import 'session_token_provider.dart';

enum TrialPhase { starting, active, pending, acknowledged, confirmed, terminal }

sealed class TrialCommand {
  TrialJson toJson();
  static TrialCommand fromJson(TrialJson json) => switch (json['type']) {
        'answer' => TrialTimedAnswer(
            trialInt(json['sequence'], min: 1, max: 128),
            TrialAnswer.fromJson(trialObject(json['answer']))),
        'complete' => TrialComplete(json['answers'] == null
            ? null
            : (json['answers'] as List)
                .map((value) => TrialAnswer.fromJson(trialObject(value)))),
        _ => throw const FormatException('Comando invalido.'),
      };
}

class TrialTimedAnswer extends TrialCommand {
  final int sequence;
  final TrialAnswer answer;
  TrialTimedAnswer(int sequence, this.answer)
      : sequence = trialInt(sequence, min: 1, max: 128);
  @override
  TrialJson toJson() =>
      {'type': 'answer', 'sequence': sequence, 'answer': answer.toJson()};
}

class TrialComplete extends TrialCommand {
  final List<TrialAnswer>? answers;
  TrialComplete(Iterable<TrialAnswer>? answers)
      : answers = answers == null ? null : List.unmodifiable(answers) {
    if ((this.answers?.length ?? 0) > 128) {
      throw ArgumentError('Demasiadas respuestas.');
    }
  }
  @override
  TrialJson toJson() => {
        'type': 'complete',
        'answers': answers?.map((answer) => answer.toJson()).toList()
      };
}

class TrialJournalEntry {
  final String _nonce;
  final TrialActivity activity;
  final TrialPhase phase;
  final TrialAttempt? attempt;
  final int nextSequence;
  final TrialCommand? command;
  final TrialOutcome? outcome;
  final TrialFailureKind? failure;

  const TrialJournalEntry._(this._nonce, this.activity, this.phase,
      {this.attempt,
      this.nextSequence = 1,
      this.command,
      this.outcome,
      this.failure});

  factory TrialJournalEntry._decode(String raw) {
    final json = trialObject(jsonDecode(raw));
    if (json['version'] != 1) {
      throw const FormatException('Version de diario invalida.');
    }
    final activity = TrialActivity.values.byName(trialText(json['activity']));
    final phase = TrialPhase.values.byName(trialText(json['phase']));
    final attempt = json['attempt'] == null
        ? null
        : TrialAttempt.fromJson(activity, trialObject(json['attempt']));
    final command = json['command'] == null
        ? null
        : TrialCommand.fromJson(trialObject(json['command']));
    final outcome = switch (phase) {
      TrialPhase.acknowledged =>
        TrialAck.fromJson(trialObject(json['outcome'])),
      TrialPhase.confirmed =>
        TrialReceipt.fromJson(activity, trialObject(json['outcome'])),
      _ => null,
    };
    final failure = phase == TrialPhase.terminal
        ? TrialFailureKind.values.byName(trialText(json['failure']))
        : null;
    final next = trialInt(json['nextSequence'], min: 1, max: 129);
    if ((attempt == null) != (phase == TrialPhase.starting) ||
        (command != null) !=
            (phase == TrialPhase.pending || phase == TrialPhase.terminal) ||
        (outcome is TrialAck &&
            (activity != TrialActivity.timed || outcome.sequence != next)) ||
        (outcome is TrialReceipt && outcome.attemptId != attempt?.id)) {
      throw const FormatException('Estado de diario invalido.');
    }
    return TrialJournalEntry._(trialText(json['nonce']), activity, phase,
        attempt: attempt,
        nextSequence: next,
        command: command,
        outcome: outcome,
        failure: failure);
  }

  String _encode() => jsonEncode({
        'version': 1,
        'nonce': _nonce,
        'activity': activity.name,
        'phase': phase.name,
        'attempt': attempt?.toJson(),
        'nextSequence': nextSequence,
        'command': command?.toJson(),
        'outcome': outcome?.toJson(),
        'failure': failure?.name
      });

  TrialJournalEntry _transition(TrialPhase next,
          {TrialAttempt? opened,
          int? sequence,
          TrialCommand? command,
          TrialOutcome? outcome,
          TrialFailureKind? failure}) =>
      TrialJournalEntry._(_nonce, activity, next,
          attempt: opened ?? attempt,
          nextSequence: sequence ?? nextSequence,
          command: command,
          outcome: outcome,
          failure: failure);
}

class TrialJournalConflict implements Exception {
  const TrialJournalConflict();
}

class RewardsTrialWorkflow {
  final RewardsTrialApi api;
  final TrialJournalStorage storage;
  final Random _random = Random.secure();
  RewardsTrialWorkflow(this.api, this.storage);

  void _check(BackendSession session) {
    if (!api.tokens.isCurrent(session) ||
        !rewardsTrialIdentities.containsKey(session.uid)) {
      throw const BackendFailure(BackendFailureKind.sessionChanged);
    }
  }

  String _scope(BackendSession session) => jsonEncode(
      [rewardsTrialProject, api.config.backend.baseUrl!.origin, session.uid]);

  Future<({String raw, TrialJournalEntry entry})?> _read(
      BackendSession session) async {
    _check(session);
    final raw = await storage.read(_scope(session));
    _check(session);
    return raw == null
        ? null
        : (raw: raw, entry: TrialJournalEntry._decode(raw));
  }

  Future<String?> _save(
      BackendSession session, String? prior, TrialJournalEntry? entry) async {
    _check(session);
    final raw = entry?._encode();
    if (!await storage.compareAndSet(_scope(session), prior, raw)) {
      throw const TrialJournalConflict();
    }
    _check(session);
    return raw;
  }

  Future<TrialJournalEntry?> load(BackendSession session) async =>
      (await _read(session))?.entry;

  Future<TrialJournalEntry> start(
      BackendSession session, TrialActivity activity,
      {int contentId = 1}) async {
    final nonce = List.generate(
            16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    final reservation =
        TrialJournalEntry._(nonce, activity, TrialPhase.starting);
    final reserved = await _save(session, null, reservation);
    // Si se pierde el inicio no se inventa un ID ni se crea otro automaticamente.
    final attempt = await api.start(session, activity, contentId: contentId);
    final active = reservation._transition(TrialPhase.active, opened: attempt);
    await _save(session, reserved, active);
    return active;
  }

  Future<TrialJournalEntry> submit(
      BackendSession session, TrialCommand command) async {
    final prior = await _read(session);
    if (prior == null || prior.entry.phase != TrialPhase.active) {
      throw const TrialJournalConflict();
    }
    final entry = prior.entry;
    final timed = entry.activity == TrialActivity.timed;
    if ((command is TrialTimedAnswer &&
            (!timed || command.sequence != entry.nextSequence)) ||
        (command is TrialComplete && timed != (command.answers == null))) {
      throw ArgumentError('Comando incompatible.');
    }
    final pending = entry._transition(TrialPhase.pending, command: command);
    final raw = (await _save(session, prior.raw, pending))!;
    return _send(session, pending, raw);
  }

  Future<TrialJournalEntry> resume(BackendSession session) async {
    final prior = await _read(session);
    if (prior == null || prior.entry.phase != TrialPhase.pending) {
      throw const TrialJournalConflict();
    }
    return _send(session, prior.entry, prior.raw);
  }

  Future<TrialJournalEntry> _send(
      BackendSession session, TrialJournalEntry pending, String raw) async {
    final attempt = pending.attempt!;
    final command = pending.command!;
    try {
      final request = switch (command) {
        TrialTimedAnswer() =>
          api.answerTimed(session, attempt, command.sequence, command.answer),
        TrialComplete() => api.complete(session, attempt, command.answers),
      };
      final outcome = await request;
      final entry = pending._transition(
          outcome is TrialAck ? TrialPhase.acknowledged : TrialPhase.confirmed,
          outcome: outcome);
      await _save(session, raw, entry);
      return entry;
    } on TrialFailure catch (error) {
      if (!{
        TrialFailureKind.expired,
        TrialFailureKind.conflict,
        TrialFailureKind.windowClosed,
        TrialFailureKind.rejected,
      }.contains(error.kind)) {
        rethrow;
      }
      final entry = pending._transition(TrialPhase.terminal,
          failure: error.kind, command: command);
      await _save(session, raw, entry);
      return entry;
    }
  }

  Future<void> acknowledge(
      BackendSession session, TrialJournalEntry seen) async {
    if (seen.phase == TrialPhase.acknowledged) {
      await _save(session, seen._encode(),
          seen._transition(TrialPhase.active, sequence: seen.nextSequence + 1));
    } else if (seen.phase == TrialPhase.confirmed) {
      await _save(session, seen._encode(), null);
    } else if (seen.failure == TrialFailureKind.windowClosed &&
        seen.command is TrialTimedAnswer) {
      await _save(session, seen._encode(), seen._transition(TrialPhase.active));
    } else {
      throw const TrialJournalConflict();
    }
  }

  Future<void> discard(BackendSession session, TrialJournalEntry seen) async {
    if (seen.phase != TrialPhase.starting &&
        seen.phase != TrialPhase.terminal) {
      throw const TrialJournalConflict();
    }
    await _save(session, seen._encode(), null);
  }
}

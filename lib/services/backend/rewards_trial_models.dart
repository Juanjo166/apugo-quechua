typedef TrialJson = Map<String, dynamic>;

enum TrialActivity { lesson, mistakes, review, timed, dialogue }

enum TrialPeriod { weekly, all }

TrialJson trialObject(Object? value) => value is TrialJson
    ? value
    : throw const FormatException('Objeto de laboratorio invalido.');

String trialText(Object? value) => value is String && value.isNotEmpty
    ? value
    : throw const FormatException('Texto de laboratorio invalido.');

int trialInt(Object? value, {int min = 0, int max = 2147483647}) =>
    value is int && value >= min && value <= max
        ? value
        : throw const FormatException('Numero de laboratorio invalido.');

bool trialBool(Object? value) => value is bool
    ? value
    : throw const FormatException('Valor de laboratorio invalido.');

String trialAttemptId(Object? value) {
  final id = trialText(value);
  if (!RegExp(r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$')
      .hasMatch(id)) {
    throw const FormatException('Intento invalido.');
  }
  return id;
}

String _utc(Object? value) {
  final date = trialText(value);
  if (!date.endsWith('Z') || DateTime.tryParse(date) == null) {
    throw const FormatException('Fecha de laboratorio invalida.');
  }
  return date;
}

List<T> _list<T>(Object? value, T Function(Object?) parse, {int max = 128}) {
  if (value is! List || value.length > max) {
    throw const FormatException('Lista invalida.');
  }
  return List.unmodifiable(value.map(parse));
}

class TrialAnswer {
  final String exerciseId;
  final String optionId;
  TrialAnswer(String exerciseId, String optionId)
      : exerciseId = _identifier(exerciseId),
        optionId = _identifier(optionId);
  factory TrialAnswer.fromJson(TrialJson json) =>
      TrialAnswer(trialText(json['exerciseId']), trialText(json['optionId']));
  TrialJson toJson() => {'exerciseId': exerciseId, 'optionId': optionId};
}

String _identifier(Object? value) {
  final text = trialText(value);
  if (!RegExp(r'^[a-z0-9][a-z0-9-]{0,63}$').hasMatch(text)) {
    throw const FormatException('Identificador invalido.');
  }
  return text;
}

typedef TrialOption = ({String id, String label});

class TrialExercise {
  final String id;
  final String prompt;
  final List<TrialOption> options;
  TrialExercise.fromJson(TrialJson json)
      : id = _identifier(json['id']),
        prompt = trialText(json['prompt']),
        options = _list(json['options'], (value) {
          final option = trialObject(value);
          return (
            id: _identifier(option['id']),
            label: trialText(option['label'])
          );
        });
  TrialJson toJson() => {
        'id': id,
        'prompt': prompt,
        'options': [
          for (final option in options) {'id': option.id, 'label': option.label}
        ]
      };
}

class TrialAttempt {
  final TrialActivity activity;
  final String id;
  final String version;
  final String expiresAt;
  final String? playEndsAt;
  final List<TrialExercise> exercises;
  TrialAttempt.fromJson(this.activity, TrialJson json)
      : id = trialAttemptId(json['attemptId']),
        version = _identifier(json[activity == TrialActivity.lesson
            ? 'exerciseVersion'
            : 'contentVersion']),
        expiresAt = _utc(json['expiresAt']),
        playEndsAt =
            activity == TrialActivity.timed ? _utc(json['playEndsAt']) : null,
        exercises = _list(json['exercises'],
            (value) => TrialExercise.fromJson(trialObject(value)));
  TrialJson toJson() => {
        'attemptId': id,
        (activity == TrialActivity.lesson
            ? 'exerciseVersion'
            : 'contentVersion'): version,
        'expiresAt': expiresAt,
        'playEndsAt': playEndsAt,
        'exercises': [for (final exercise in exercises) exercise.toJson()]
      };
}

sealed class TrialOutcome {
  const TrialOutcome();
  TrialJson toJson();
}

class TrialAck extends TrialOutcome {
  final int sequence;
  final String acceptedAt;
  TrialAck.fromJson(TrialJson json)
      : sequence = trialInt(json['sequence'], min: 1, max: 128),
        acceptedAt = _utc(json['acceptedAt']);
  @override
  TrialJson toJson() => {'sequence': sequence, 'acceptedAt': acceptedAt};
}

class TrialReceipt extends TrialOutcome {
  final String attemptId;
  final String confirmedAt;
  final int score;
  final int xpEarned;
  final int? remainingToday;
  final bool? firstCompletion;
  final String? firstCompletedAt;
  final bool? isPerfect;
  TrialReceipt.fromJson(TrialActivity activity, TrialJson json)
      : attemptId = trialAttemptId(json['attemptId']),
        confirmedAt = _utc(json['confirmedAt']),
        score = trialInt(json['score']),
        xpEarned = trialInt(json['xpEarned'], max: trialInt(json['score'])),
        remainingToday = activity == TrialActivity.lesson ||
                activity == TrialActivity.dialogue
            ? null
            : trialInt(json['remainingToday'], max: 200),
        firstCompletion = activity == TrialActivity.lesson ||
                activity == TrialActivity.dialogue
            ? trialBool(json['firstCompletion'])
            : null,
        firstCompletedAt = activity == TrialActivity.dialogue
            ? _utc(json['firstCompletedAt'])
            : null,
        isPerfect = activity == TrialActivity.lesson
            ? trialBool(json['isPerfect'])
            : null;
  @override
  TrialJson toJson() => {
        'attemptId': attemptId,
        'confirmedAt': confirmedAt,
        'score': score,
        'xpEarned': xpEarned,
        if (remainingToday != null) 'remainingToday': remainingToday,
        if (firstCompletion != null) 'firstCompletion': firstCompletion,
        if (firstCompletedAt != null) 'firstCompletedAt': firstCompletedAt,
        if (isPerfect != null) 'isPerfect': isPerfect
      };
}

typedef TrialRankingRow = ({
  int position,
  String rankingId,
  String displayName,
  String xp,
  int streak,
  bool isMe
});

class TrialRanking {
  final TrialPeriod period;
  final String? weekStart;
  final List<TrialRankingRow> entries;
  TrialRanking.fromJson(TrialJson json)
      : period = TrialPeriod.values.byName(trialText(json['period'])),
        weekStart = json['weekStart'] as String?,
        entries = _list(json['entries'], (value) {
          final row = trialObject(value);
          final xp = trialText(row['xp']);
          if (!RegExp(r'^(0|[1-9][0-9]{0,18})$').hasMatch(xp)) {
            throw const FormatException('XP invalido.');
          }
          return (
            position: trialInt(row['position'], min: 1, max: 50),
            rankingId: trialAttemptId(row['rankingId']),
            displayName: trialText(row['displayName']),
            xp: xp,
            streak: trialInt(row['streak']),
            isMe: trialBool(row['isMe'])
          );
        }, max: 50) {
    if ((period == TrialPeriod.weekly &&
            !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(weekStart ?? '')) ||
        (period == TrialPeriod.all && weekStart != null)) {
      throw const FormatException('Semana invalida.');
    }
  }
}

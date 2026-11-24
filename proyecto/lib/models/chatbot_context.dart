import '../data/lesson_data.dart';
import 'user_progress.dart';

/// Contexto que se envía al tutor en cada mensaje.
///
/// Es deliberadamente **puro**: no toca red, Firebase ni Flutter, así que se
/// puede testear entero. La construcción del system prompt ocurre en el
/// servidor (`api/_prompt.js`) a partir de estos datos; aquí solo se reúnen.
///
/// No incluye email ni uid: solo cifras agregadas y contenido del curso, que
/// es público.
class ChatbotContext {
  final int lessonNumber;
  final String lessonTitle;
  final String lessonSubtitle;
  final int unit;
  final List<VocabularyEntry> vocabulary;
  final int level;
  final int totalXp;
  final int completedLessons;
  final int streak;

  const ChatbotContext({
    required this.lessonNumber,
    required this.lessonTitle,
    required this.lessonSubtitle,
    required this.unit,
    required this.vocabulary,
    required this.level,
    required this.totalXp,
    required this.completedLessons,
    required this.streak,
  });

  /// Contexto para un usuario del que aún no se conoce el progreso.
  factory ChatbotContext.empty() => const ChatbotContext(
        lessonNumber: 0,
        lessonTitle: '',
        lessonSubtitle: '',
        unit: 0,
        vocabulary: [],
        level: 1,
        totalXp: 0,
        completedLessons: 0,
        streak: 0,
      );

  /// Construye el contexto a partir del progreso del usuario.
  ///
  /// [lessonNumber] permite fijar la lección de interés; si se omite se usa la
  /// siguiente lección desbloqueada, que es sobre la que el usuario pregunta
  /// desde el mapa del curso.
  factory ChatbotContext.fromProgress(
    UserProgress? progress, {
    int? lessonNumber,
  }) {
    if (progress == null) return ChatbotContext.empty();

    final target = lessonNumber ?? nextLessonFor(progress);
    final metadata = _metadataFor(target);

    return ChatbotContext(
      lessonNumber: target,
      lessonTitle: (metadata?['title'] as String?) ?? '',
      lessonSubtitle: (metadata?['subtitle'] as String?) ?? '',
      unit: (metadata?['unit'] as int?) ?? 0,
      vocabulary: vocabularyFor(target),
      level: progress.level,
      totalXp: progress.totalXp,
      completedLessons: progress.completedLessonsCount,
      streak: progress.streak,
    );
  }

  /// Primera lección desbloqueada y sin completar. Si el curso está terminado
  /// devuelve la última, que sigue siendo el contexto más relevante.
  static int nextLessonFor(UserProgress progress) {
    for (final lesson in LessonData.lessons) {
      final number = lesson['id'] as int;
      if (progress.isLessonUnlocked(number) &&
          !progress.isLessonCompleted(number)) {
        return number;
      }
    }

    return LessonData.lessons.isEmpty
        ? 0
        : LessonData.lessons.last['id'] as int;
  }

  /// Extrae los pares de equivalencia de una lección.
  ///
  /// Los enunciados llevan el término entre comillas ("¿Cómo se dice
  /// \"Hola\"?") y `correct` guarda su equivalente, así que ambos forman el par
  /// con independencia de la dirección de la traducción. Las preguntas sin
  /// comillas se omiten: no aportan un par limpio.
  static List<VocabularyEntry> vocabularyFor(int lessonNumber) {
    if (!LessonData.isCourseLessonNumber(lessonNumber)) return const [];

    final seen = <String, VocabularyEntry>{};

    for (final question in LessonData.getQuestions(lessonNumber)) {
      final correct = (question['correct'] as String?)?.trim() ?? '';
      if (correct.isEmpty) continue;

      final term = _quotedTerm(question['question'] as String? ?? '');
      if (term == null || term.isEmpty || term == correct) continue;

      seen.putIfAbsent(
        '$term|$correct',
        () => VocabularyEntry(termino: term, equivale: correct),
      );
    }

    return seen.values.toList();
  }

  static Map<String, dynamic>? _metadataFor(int lessonNumber) {
    for (final lesson in LessonData.lessons) {
      if (lesson['id'] == lessonNumber) return lesson;
    }
    return null;
  }

  /// Primer fragmento entre comillas dobles del enunciado.
  static String? _quotedTerm(String question) {
    final match = RegExp(r'"([^"]+)"').firstMatch(question);
    return match?.group(1)?.trim();
  }

  Map<String, dynamic> toJson() => {
        'lessonNumber': lessonNumber,
        'lessonTitle': lessonTitle,
        'lessonSubtitle': lessonSubtitle,
        'unit': unit,
        'vocabulary': vocabulary.map((v) => v.toJson()).toList(),
        'level': level,
        'totalXp': totalXp,
        'completedLessons': completedLessons,
        'streak': streak,
      };
}

/// Par de equivalencia entre quechua y español.
class VocabularyEntry {
  final String termino;
  final String equivale;

  const VocabularyEntry({required this.termino, required this.equivale});

  Map<String, String> toJson() => {'termino': termino, 'equivale': equivale};
}

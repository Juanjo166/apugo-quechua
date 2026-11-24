import 'package:duolingo_clone/data/lesson_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('getSentenceWords usa options como fallback cuando faltan words', () {
    final question = {
      'type': 'sentence',
      'question': 'Ordena la oracion',
      'options': ['rimay', 'allin'],
    };

    expect(
      LessonData.getSentenceWords(question),
      equals(['rimay', 'allin']),
    );
  });

  test('todas las preguntas sentence exponen palabras ordenables', () {
    for (final lesson in LessonData.lessons) {
      final lessonId = lesson['id'] as int;
      final questions = LessonData.getQuestions(lessonId);

      for (final question in questions) {
        if (question['type'] != 'sentence') {
          continue;
        }

        expect(
          LessonData.getSentenceWords(question),
          isNotEmpty,
          reason:
              'La leccion $lessonId tiene una pregunta sentence sin words/options utilizables.',
        );
      }
    }
  });
}

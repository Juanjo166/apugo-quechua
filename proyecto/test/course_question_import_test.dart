import 'package:duolingo_clone/data/lesson_data.dart';
import 'package:duolingo_clone/screens/teaching_pilot/teaching_pilot_app.dart';
import 'package:flutter_test/flutter_test.dart';

final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

void main() {
  test('SDD-011: cada leccion aporta preguntas validas para evaluaciones', () {
    var total = 0;
    for (var lesson = 1; lesson <= 30; lesson++) {
      final converted = [
        for (final q in LessonData.getQuestions(lesson))
          if (courseQuestionElement(q) case final element?) (q, element)
      ];
      expect(converted, isNotEmpty, reason: 'leccion $lesson');
      for (final (question, element) in converted) {
        total++;
        final options = (element['options'] as List).cast<Map>();
        expect(element['kind'], 'question');
        expect(element['id'], matches(_uuid));
        expect(element['prompt'], question['question']);
        expect(options.length, inInclusiveRange(2, 6));
        expect(options.map((o) => o['id']).toSet().length, options.length);
        final correct =
            options.singleWhere((o) => o['id'] == element['correctOptionId']);
        expect(correct['text'], (question['correct'] as String).trim());
      }
    }
    expect(total, greaterThan(150));
  });

  test('las preguntas de ordenar la frase no se convierten', () {
    expect(
        courseQuestionElement({
          'type': 'sentence',
          'question': 'Ordena',
          'options': ['a', 'b'],
          'correct': 'a b',
        }),
        isNull);
    expect(
        courseQuestionElement({
          'type': 'multiple',
          'question': 'Sin respuesta valida',
          'options': ['a', 'b'],
          'correct': 'c',
        }),
        isNull);
  });
}

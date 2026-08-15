// Imprime {lessonId: numeroDePreguntas} en JSON.
// Uso: dart run tools/dump_question_counts.dart > tools/migrations/question_counts.json
//
// Script de linea de comandos: escribir en stdout es su proposito.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'package:duolingo_clone/data/lesson_data.dart';

void main() {
  final counts = <String, int>{};
  for (final lesson in LessonData.lessons) {
    final id = lesson['id'] as int;
    counts['$id'] = LessonData.getQuestions(id).length;
  }
  print(const JsonEncoder.withIndent('  ').convert(counts));
}

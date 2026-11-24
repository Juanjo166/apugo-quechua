import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:duolingo_clone/data/lesson_data.dart';
import 'package:duolingo_clone/models/user_progress.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _readFixture(String filename) =>
    jsonDecode(File('backend/test/fixtures/$filename').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('Flutter y la proyeccion SQL conservan el mismo progreso del curso', () {
    final fixture = _readFixture('lesson-progress.v1.json');
    final expected = _readFixture('lesson-progress.expected.json')['data']
        as Map<String, dynamic>;
    final input = fixture['lessonsProgress'] as Map<String, dynamic>;
    final documentLessons = input.map((key, value) {
      final fields = Map<String, dynamic>.of(value as Map<String, dynamic>);
      final date = fields['lastCompletedAt'] as String?;
      if (date != null) {
        fields['lastCompletedAt'] = Timestamp.fromDate(DateTime.parse(date));
      }
      return MapEntry(key, fields);
    });
    final progress = UserProgress.fromFirestore({
      'lessonsProgress': documentLessons,
      'totalXp': 900,
    }, fixture['firebaseUid'] as String);

    final courseIds = progress.lessonsProgress.keys
        .where(LessonData.isCourseLessonNumber)
        .toList()
      ..sort();
    final lessons = [
      for (final id in courseIds)
        {
          'lessonId': id,
          'isCompleted': progress.isLessonCompleted(id),
          'bestScore': progress.lessonsProgress[id]!.bestScore,
          'timesCompleted': progress.lessonsProgress[id]!.timesCompleted,
          'progressPercent': progress.getLessonProgressValue(id),
          'lastCompletedAt':
              progress.lessonsProgress[id]!.lastCompletedAt?.toUtc(),
          'isPerfect': progress.isLessonPerfect(id),
        },
    ];
    final expectedLessons = (expected['lessons'] as List).map((value) {
      final fields = Map<String, dynamic>.of(value as Map<String, dynamic>);
      final date = fields['lastCompletedAt'] as String?;
      return {
        ...fields,
        'lastCompletedAt': date == null ? null : DateTime.parse(date)
      };
    }).toList();

    expect(lessons, expectedLessons);
    expect(progress.completedLessonsCount, 1);
    expect(progress.isLessonCompleted(98), isTrue);
    expect(progress.totalXp, 900);
  });
}

import 'package:duolingo_clone/models/user_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('completedLessonsCount solo cuenta lecciones reales del curso', () {
    final progress = UserProgress(
      uid: 'user-1',
      email: 'test@example.com',
      lessonsProgress: {
        1: LessonProgress(isCompleted: true),
        2: LessonProgress(isCompleted: false),
        99: LessonProgress(isCompleted: true),
        100: LessonProgress(isCompleted: true),
      },
    );

    expect(progress.completedLessonsCount, 1);
  });

  test('isLessonUnlocked depende de la leccion anterior completada', () {
    final progress = UserProgress(
      uid: 'user-1',
      email: 'test@example.com',
      lessonsProgress: {
        1: LessonProgress(isCompleted: true),
        2: LessonProgress(isCompleted: false),
      },
    );

    expect(progress.isLessonUnlocked(1), isTrue);
    expect(progress.isLessonUnlocked(2), isTrue);
    expect(progress.isLessonUnlocked(3), isFalse);
  });
}

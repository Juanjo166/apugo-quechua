import 'package:duolingo_clone/data/lesson_data.dart';
import 'package:duolingo_clone/models/chatbot_context.dart';
import 'package:duolingo_clone/models/user_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('vocabularyFor', () {
    test('extrae pares de equivalencia de una leccion real', () {
      final vocabulary = ChatbotContext.vocabularyFor(1);

      expect(vocabulary, isNotEmpty);
      for (final entry in vocabulary) {
        expect(entry.termino, isNotEmpty);
        expect(entry.equivale, isNotEmpty);
        expect(entry.termino, isNot(entry.equivale));
      }
    });

    test('todas las lecciones del curso aportan vocabulario', () {
      for (final lesson in LessonData.lessons) {
        final id = lesson['id'] as int;
        expect(
          ChatbotContext.vocabularyFor(id),
          isNotEmpty,
          reason: 'la leccion $id no produjo ningun par',
        );
      }
    });

    test('los numeros de practica no son lecciones y no aportan nada', () {
      expect(ChatbotContext.vocabularyFor(98), isEmpty);
      expect(ChatbotContext.vocabularyFor(99), isEmpty);
      expect(ChatbotContext.vocabularyFor(100), isEmpty);
      expect(ChatbotContext.vocabularyFor(0), isEmpty);
    });

    test('no repite pares duplicados', () {
      final vocabulary = ChatbotContext.vocabularyFor(3);
      final claves =
          vocabulary.map((v) => '${v.termino}|${v.equivale}').toList();

      expect(claves.toSet().length, claves.length);
    });
  });

  group('nextLessonFor', () {
    test('sin progreso apunta a la primera leccion', () {
      final progress = UserProgress(uid: 'u', email: 'a@b.com');
      expect(ChatbotContext.nextLessonFor(progress), 1);
    });

    test('apunta a la primera desbloqueada sin completar', () {
      final progress = UserProgress(
        uid: 'u',
        email: 'a@b.com',
        lessonsProgress: {
          1: LessonProgress(isCompleted: true),
          2: LessonProgress(isCompleted: true),
        },
      );

      expect(ChatbotContext.nextLessonFor(progress), 3);
    });

    test('con el curso terminado se queda en la ultima', () {
      final all = <int, LessonProgress>{
        for (final lesson in LessonData.lessons)
          lesson['id'] as int: LessonProgress(isCompleted: true),
      };
      final progress =
          UserProgress(uid: 'u', email: 'a@b.com', lessonsProgress: all);

      expect(
        ChatbotContext.nextLessonFor(progress),
        LessonData.lessons.last['id'],
      );
    });
  });

  group('fromProgress', () {
    test('rellena metadatos y progreso', () {
      final progress = UserProgress(
        uid: 'u',
        email: 'ana@example.com',
        totalXp: 320,
        streak: 5,
        lessonsProgress: {
          1: LessonProgress(isCompleted: true),
          2: LessonProgress(isCompleted: true),
        },
      );

      final context = ChatbotContext.fromProgress(progress);

      expect(context.lessonNumber, 3);
      expect(context.lessonTitle, 'Números');
      expect(context.lessonSubtitle, 'Yupay');
      expect(context.unit, 1);
      expect(context.completedLessons, 2);
      expect(context.totalXp, 320);
      expect(context.streak, 5);
      expect(context.level, UserProgress.levelForXp(320));
      expect(context.vocabulary, isNotEmpty);
    });

    test('respeta la leccion indicada explicitamente', () {
      final progress = UserProgress(uid: 'u', email: 'a@b.com');
      final context = ChatbotContext.fromProgress(progress, lessonNumber: 7);

      expect(context.lessonNumber, 7);
      expect(context.lessonTitle, 'Naturaleza');
    });

    test('sin progreso devuelve un contexto vacio utilizable', () {
      final context = ChatbotContext.fromProgress(null);

      expect(context.lessonNumber, 0);
      expect(context.vocabulary, isEmpty);
      expect(context.level, 1);
    });
  });

  group('toJson', () {
    test('nunca incluye datos personales', () {
      final progress = UserProgress(
        uid: 'uid-secreto',
        email: 'secreto@example.com',
        totalXp: 100,
      );

      final json = ChatbotContext.fromProgress(progress).toJson().toString();

      expect(json.contains('secreto@example.com'), isFalse);
      expect(json.contains('uid-secreto'), isFalse);
    });

    test('expone exactamente las claves que espera el servidor', () {
      final json = ChatbotContext.empty().toJson();

      expect(
        json.keys.toSet(),
        {
          'lessonNumber',
          'lessonTitle',
          'lessonSubtitle',
          'unit',
          'vocabulary',
          'level',
          'totalXp',
          'completedLessons',
          'streak',
        },
      );
    });
  });

  group('levelForXp', () {
    test('sube por tramos y nunca baja al ganar XP', () {
      expect(UserProgress.levelForXp(0), 1);
      expect(UserProgress.levelForXp(99), 1);
      expect(UserProgress.levelForXp(100), 2);
      expect(UserProgress.levelForXp(4500), 10);
      expect(UserProgress.levelForXp(5500), 11);

      var previous = 0;
      for (var xp = 0; xp <= 10000; xp += 50) {
        final level = UserProgress.levelForXp(xp);
        expect(level, greaterThanOrEqualTo(previous));
        previous = level;
      }
    });
  });
}

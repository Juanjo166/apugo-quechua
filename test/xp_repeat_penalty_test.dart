import 'package:duolingo_clone/models/user_progress.dart';
import 'package:duolingo_clone/services/firestore_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('applyRepeatPenalty', () {
    test('reduce el XP de las repeticiones segun el multiplicador', () {
      expect(FirestoreService.applyRepeatPenalty(160), 53); // 160 * 0.33
      expect(FirestoreService.applyRepeatPenalty(100), 33);
      expect(FirestoreService.applyRepeatPenalty(30), 10);
    });

    test('sin XP ganado no otorga nada', () {
      expect(FirestoreService.applyRepeatPenalty(0), 0);
      expect(FirestoreService.applyRepeatPenalty(-5), 0);
    });

    test('nunca redondea a 0 cuando se gano algo de XP', () {
      expect(FirestoreService.applyRepeatPenalty(1), 1);
      expect(FirestoreService.applyRepeatPenalty(2), 1);
    });

    test('la repeticion siempre vale menos que la primera vez', () {
      for (var xp = 1; xp <= 200; xp++) {
        expect(
          FirestoreService.applyRepeatPenalty(xp),
          lessThanOrEqualTo(xp),
          reason: 'repetir nunca puede pagar mas que completar por primera vez',
        );
      }
    });
  });

  group('grantablePracticeXp (tope diario)', () {
    const cap = FirestoreService.dailyPracticeXpCap;

    test('concede el XP completo si cabe en el tope', () {
      expect(
        FirestoreService.grantablePracticeXp(
            requested: 80, alreadyEarnedToday: 0),
        80,
      );
      expect(
        FirestoreService.grantablePracticeXp(
            requested: 50, alreadyEarnedToday: 100),
        50,
      );
    });

    test('recorta al llegar al tope', () {
      expect(
        FirestoreService.grantablePracticeXp(
            requested: 225, alreadyEarnedToday: 0),
        cap,
      );
      expect(
        FirestoreService.grantablePracticeXp(
            requested: 100, alreadyEarnedToday: cap - 30),
        30,
      );
    });

    test('no concede nada con el tope ya agotado', () {
      expect(
        FirestoreService.grantablePracticeXp(
            requested: 200, alreadyEarnedToday: cap),
        0,
      );
      // Por encima del tope (datos de antes de la migracion) tampoco suma.
      expect(
        FirestoreService.grantablePracticeXp(
            requested: 200, alreadyEarnedToday: cap + 500),
        0,
      );
    });

    test('una sesion sin aciertos no consume tope', () {
      expect(
        FirestoreService.grantablePracticeXp(
            requested: 0, alreadyEarnedToday: 0),
        0,
      );
    });

    test('varias sesiones nunca superan el tope en total', () {
      var earnedToday = 0;
      for (var session = 0; session < 20; session++) {
        earnedToday += FirestoreService.grantablePracticeXp(
          requested: 225,
          alreadyEarnedToday: earnedToday,
        );
      }

      expect(earnedToday, cap);
    });

    test('nunca concede mas de lo pedido', () {
      for (var requested = 0; requested <= 300; requested += 7) {
        for (var earned = 0; earned <= cap; earned += 25) {
          final granted = FirestoreService.grantablePracticeXp(
            requested: requested,
            alreadyEarnedToday: earned,
          );
          expect(granted, lessThanOrEqualTo(requested));
          expect(granted, greaterThanOrEqualTo(0));
          expect(earned + granted, lessThanOrEqualTo(cap));
        }
      }
    });
  });

  group('PracticeXpResult', () {
    test('wasCapped solo es true cuando se recorto', () {
      const full = PracticeXpResult(
          requestedXp: 80, grantedXp: 80, remainingToday: 120);
      const capped = PracticeXpResult(
          requestedXp: 225, grantedXp: 200, remainingToday: 0);

      expect(full.wasCapped, isFalse);
      expect(capped.wasCapped, isTrue);
    });
  });

  group('LessonProgress.isPerfect', () {
    test('sobrevive al round-trip con Firestore', () {
      final progress = LessonProgress(
        isCompleted: true,
        bestScore: 160,
        timesCompleted: 2,
        progressPercent: 1.0,
        isPerfect: true,
      );

      final restored = LessonProgress.fromMap(progress.toMap());

      expect(restored.isPerfect, isTrue);
      expect(restored.bestScore, 160);
    });

    test('los documentos antiguos sin el campo se leen como no perfectas', () {
      final restored = LessonProgress.fromMap({
        'isCompleted': true,
        'bestScore': 160,
        'timesCompleted': 1,
        'progressPercent': 1.0,
      });

      expect(restored.isPerfect, isFalse);
    });
  });

  group('UserProgress', () {
    test('isLessonPerfect solo es true para lecciones marcadas', () {
      final progress = UserProgress(
        uid: 'user-1',
        email: 'test@example.com',
        lessonsProgress: {
          1: LessonProgress(isCompleted: true, isPerfect: true),
          2: LessonProgress(isCompleted: true),
        },
      );

      expect(progress.isLessonPerfect(1), isTrue);
      expect(progress.isLessonPerfect(2), isFalse);
      expect(progress.isLessonPerfect(99), isFalse);
    });

    test('isDialogueCompleted distingue los dialogos ya hechos', () {
      final progress = UserProgress(
        uid: 'user-1',
        email: 'test@example.com',
        completedDialogues: {'3': DateTime(2026, 1, 1)},
      );

      expect(progress.isDialogueCompleted(3), isTrue);
      expect(progress.isDialogueCompleted(4), isFalse);
    });
  });
}

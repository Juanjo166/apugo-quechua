import 'package:duolingo_clone/services/firestore_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 9, 21, 12);

  test('un mismo periodo no concede corazones dos veces', () {
    final now = start.add(const Duration(minutes: 35));
    final first = FirestoreService.calculateHeartRecovery(
      hearts: 2,
      recoveryStart: start,
      now: now,
    );
    final second = FirestoreService.calculateHeartRecovery(
      hearts: first.hearts,
      recoveryStart: first.recoveryStart,
      now: now,
    );

    expect(first.hearts, 3);
    expect(first.recoveryStart, start.add(const Duration(minutes: 30)));
    expect(second, first);
  });

  test('conserva los minutos sobrantes para el siguiente corazon', () {
    final recovery = FirestoreService.calculateHeartRecovery(
      hearts: 1,
      recoveryStart: start,
      now: start.add(const Duration(minutes: 65)),
    );

    expect(recovery.hearts, 3);
    expect(recovery.recoveryStart, start.add(const Duration(minutes: 60)));
  });

  test('nunca supera el maximo de cinco corazones', () {
    final recovery = FirestoreService.calculateHeartRecovery(
      hearts: 4,
      recoveryStart: start,
      now: start.add(const Duration(hours: 3)),
    );

    expect(recovery.hearts, 5);
  });
}

import 'package:duolingo_clone/services/firestore_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Casos compartidos con tools/migrations/plan-leaderboard.test.js.
/// Si cambias uno, cambia el otro: el backfill debe producir las mismas claves
/// de semana que la app o el ranking semanal saldria vacio.
const sharedWeekKeyCases = <String, String>{
  '2026-08-10': '2026-08-10', // lunes -> el mismo dia
  '2026-08-11': '2026-08-10', // martes
  '2026-08-15': '2026-08-10', // sabado
  '2026-08-16': '2026-08-10', // domingo -> lunes anterior, no el siguiente
  '2026-08-17': '2026-08-17', // lunes siguiente
  '2026-01-01': '2025-12-29', // cruza el fin de ano
  '2026-03-02': '2026-03-02', // cruza el cambio de mes
  '2024-02-29': '2024-02-26', // ano bisiesto
};

void main() {
  group('weekKeyFor', () {
    test('devuelve el lunes de la semana en los casos compartidos', () {
      sharedWeekKeyCases.forEach((input, expected) {
        final parts = input.split('-').map(int.parse).toList();
        final date = DateTime(parts[0], parts[1], parts[2]);

        expect(
          FirestoreService.weekKeyFor(date),
          expected,
          reason: 'para $input',
        );
      });
    });

    test('es estable en todos los dias de una misma semana', () {
      final keys = <String>{};
      for (var day = 10; day <= 16; day++) {
        keys.add(FirestoreService.weekKeyFor(DateTime(2026, 8, day)));
      }

      expect(keys, hasLength(1));
      expect(keys.first, '2026-08-10');
    });

    test('la hora del dia no altera la clave', () {
      expect(
        FirestoreService.weekKeyFor(DateTime(2026, 8, 15, 23, 59, 59)),
        FirestoreService.weekKeyFor(DateTime(2026, 8, 15, 0, 0, 1)),
      );
    });
  });

  group('displayNameFromEmail', () {
    test('usa la parte local capitalizada', () {
      expect(FirestoreService.displayNameFromEmail('juan@example.com'), 'Juan');
      expect(FirestoreService.displayNameFromEmail('MARIA@x.io'), 'MARIA');
    });

    test('no deja escapar el dominio', () {
      final name = FirestoreService.displayNameFromEmail('alguien@gmail.com');
      expect(name.contains('@'), isFalse);
      expect(name.contains('gmail'), isFalse);
    });

    test('cae a un valor por defecto con entradas vacias o raras', () {
      expect(FirestoreService.displayNameFromEmail(''), 'Usuario');
      expect(FirestoreService.displayNameFromEmail('@sindominio.com'), 'Usuario');
    });

    test('respeta el limite de 40 caracteres de las reglas', () {
      final long = '${'a' * 80}@example.com';
      expect(FirestoreService.displayNameFromEmail(long).length, 40);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:duolingo_clone/services/firestore_service.dart';

/// Los MISMOS casos que tools/migrations/plan-missed-questions.test.js.
///
/// Si divergen, la migración reescribe las preguntas falladas bajo claves que
/// la app no vuelve a generar, y cada fallo se guardaría por duplicado.
const sharedCases = <String, String>{
  '1|': '1_811c9dc5',
  '1|¿Cómo se dice "hola" en quechua?': '1_880f17a7',
  '1|Traduce: Allillanchu': '1_826bd588',
  '12|Traduce: Allillanchu': '12_826bd588',
  '98|Une las palabras con su significado': '98_04828405',
  '3|ñawi': '3_c49a973b',
  '30|A': '30_c40bf6cc',
  '30|B': '30_c70bfb85',
};

void main() {
  group('stableQuestionId', () {
    test('coincide con la implementación JS en los casos compartidos', () {
      sharedCases.forEach((input, expected) {
        final separator = input.indexOf('|');
        final lesson = int.parse(input.substring(0, separator));
        final text = input.substring(separator + 1);

        expect(
          FirestoreService.stableQuestionId(lesson, text),
          expected,
          reason: 'entrada: $input',
        );
      });
    });

    test('es determinista: la misma entrada siempre da la misma clave', () {
      // Es lo que String.hashCode no garantizaba entre la VM y dart2js.
      const text = 'Traduce: Allillanchu';
      final first = FirestoreService.stableQuestionId(1, text);

      for (var i = 0; i < 100; i++) {
        expect(FirestoreService.stableQuestionId(1, text), first);
      }
    });

    test('la lección forma parte de la clave', () {
      const text = 'Traduce: Allillanchu';

      expect(
        FirestoreService.stableQuestionId(1, text),
        isNot(FirestoreService.stableQuestionId(2, text)),
      );
    });

    test('preguntas distintas dan claves distintas', () {
      final ids = <String>{};

      for (final text in [
        '¿Cómo se dice "hola" en quechua?',
        '¿Cómo se dice "adiós" en quechua?',
        'Traduce: Allillanchu',
        'Traduce: Allinmi',
        'ñawi',
        'ñawpa',
        '',
      ]) {
        ids.add(FirestoreService.stableQuestionId(7, text));
      }

      expect(ids.length, 7);
    });

    test('acentos, ñ y signos de apertura no rompen la clave', () {
      // El texto de las preguntas está en español y quechua; una clave con
      // caracteres crudos no serviría como segmento de field path.
      for (final text in ['ñawi', '¿Qué significa?', 'áéíóú', 'Chaymanta…']) {
        final id = FirestoreService.stableQuestionId(5, text);
        expect(id, matches(RegExp(r'^\d+_[0-9a-f]{8}$')), reason: text);
      }
    });

    test('el hash siempre ocupa 8 dígitos hexadecimales', () {
      // Sin padding, un hash con ceros a la izquierda produciría una clave más
      // corta y la migración no la reconocería como ya migrada.
      for (var i = 0; i < 500; i++) {
        final id = FirestoreService.stableQuestionId(1, 'pregunta $i');
        expect(id.split('_').last.length, 8, reason: id);
      }
    });
  });
}

'use strict';

// Ejecutar con: node --test tools/migrations/plan-missed-questions.test.js
// Usa el runner incorporado de Node, sin dependencias.

const test = require('node:test');
const assert = require('node:assert');
const {
  planForUser,
  stableQuestionId,
  looksMigrated,
  lessonNumberFor,
  missedAtMillis,
  timesWrongOf,
} = require('./plan-missed-questions');

const DELETE = Symbol('delete');
const opts = { deleteSentinel: DELETE };

/**
 * Los MISMOS casos que test/missed_question_id_test.dart.
 *
 * Si divergen, la migracion reescribe las preguntas falladas bajo claves que la
 * app no vuelve a generar: cada fallo se guardaria por duplicado otra vez y la
 * practica de errores repetiria preguntas ya resueltas. Al cambiar uno hay que
 * cambiar los dos ficheros.
 *
 * Clave: '<leccion>|<texto>'. Valor: el id esperado.
 */
const sharedCases = {
  '1|': '1_811c9dc5',
  '1|¿Cómo se dice "hola" en quechua?': '1_880f17a7',
  '1|Traduce: Allillanchu': '1_826bd588',
  '12|Traduce: Allillanchu': '12_826bd588',
  '98|Une las palabras con su significado': '98_04828405',
  '3|ñawi': '3_c49a973b',
  '30|A': '30_c40bf6cc',
  '30|B': '30_c70bfb85',
};

test('stableQuestionId coincide con los casos compartidos con Dart', () => {
  for (const [input, expected] of Object.entries(sharedCases)) {
    const separator = input.indexOf('|');
    const lessonNumber = Number(input.slice(0, separator));
    const text = input.slice(separator + 1);

    assert.strictEqual(
      stableQuestionId(lessonNumber, text),
      expected,
      `caso "${input}"`
    );
  }
});

test('stableQuestionId es determinista', () => {
  const first = stableQuestionId(7, 'Traduce: wasi');
  for (let i = 0; i < 100; i++) {
    assert.strictEqual(stableQuestionId(7, 'Traduce: wasi'), first);
  }
});

test('el hash siempre trae 8 digitos hexadecimales', () => {
  for (let i = 0; i < 500; i++) {
    const id = stableQuestionId(1, `pregunta numero ${i}`);
    assert.match(id, /^1_[0-9a-f]{8}$/, `fallo con i=${i}`);
  }
});

test('null y undefined se tratan como texto vacio', () => {
  assert.strictEqual(stableQuestionId(1, null), '1_811c9dc5');
  assert.strictEqual(stableQuestionId(1, undefined), '1_811c9dc5');
});

test('looksMigrated distingue las claves nuevas de las viejas', () => {
  assert.strictEqual(looksMigrated('1_811c9dc5'), true);
  assert.strictEqual(looksMigrated('98_04828405'), true);
  // hashCode de Dart: decimal, con signo y de longitud variable.
  assert.strictEqual(looksMigrated('1_849302194'), false);
  assert.strictEqual(looksMigrated('1_-52831'), false);
  assert.strictEqual(looksMigrated('1_ABCDEF12'), false);
  assert.strictEqual(looksMigrated('sin_guion_bajo_numerico'), false);
});

test('lessonNumberFor prefiere el campo y cae al prefijo de la clave', () => {
  assert.strictEqual(lessonNumberFor({ lessonNumber: 5 }, '9_123'), 5);
  assert.strictEqual(lessonNumberFor({}, '9_123'), 9);
  assert.strictEqual(lessonNumberFor({}, 'raro'), null);
});

test('missedAtMillis entiende Timestamp, Date y numero', () => {
  assert.strictEqual(missedAtMillis({ toMillis: () => 1234 }), 1234);
  assert.strictEqual(missedAtMillis(new Date(5000)), 5000);
  assert.strictEqual(missedAtMillis(7000), 7000);
  assert.strictEqual(missedAtMillis({ seconds: 3 }), 3000);
  assert.strictEqual(missedAtMillis(null), 0);
});

test('timesWrongOf normaliza valores ausentes o invalidos a 1', () => {
  assert.strictEqual(timesWrongOf({ timesWrong: 4 }), 4);
  assert.strictEqual(timesWrongOf({}), 1);
  assert.strictEqual(timesWrongOf({ timesWrong: 0 }), 1);
  assert.strictEqual(timesWrongOf({ timesWrong: 'x' }), 1);
});

// --- planForUser -----------------------------------------------------------

const missed = (question, lessonNumber, extra = {}) => ({
  question,
  lessonNumber,
  timesWrong: 1,
  missedAt: new Date(1000),
  ...extra,
});

test('una clave vieja se reescribe bajo el id estable', () => {
  const entry = missed('Traduce: Allillanchu', 1);
  const result = planForUser(
    { missedQuestions: { '1_849302194': entry } },
    opts
  );

  assert.strictEqual(result.rekeyed, 1);
  assert.strictEqual(result.merged, 0);
  assert.strictEqual(result.skipped, 0);
  assert.deepStrictEqual(result.update['missedQuestions.1_826bd588'], {
    ...entry,
    timesWrong: 1,
  });
  assert.strictEqual(result.update['missedQuestions.1_849302194'], DELETE);
});

test('el caso del bug: la misma pregunta desde web y movil se fusiona', () => {
  const web = missed('Traduce: Allillanchu', 1, {
    timesWrong: 2,
    missedAt: new Date(1000),
  });
  const movil = missed('Traduce: Allillanchu', 1, {
    timesWrong: 3,
    missedAt: new Date(9000),
  });

  const result = planForUser(
    { missedQuestions: { '1_849302194': web, '1_-1152341': movil } },
    opts
  );

  assert.strictEqual(result.merged, 1);
  assert.strictEqual(result.rekeyed, 0);

  const fused = result.update['missedQuestions.1_826bd588'];
  assert.strictEqual(fused.timesWrong, 5, 'suma los fallos de ambas');
  assert.deepStrictEqual(
    fused.missedAt,
    new Date(9000),
    'conserva el mas reciente'
  );

  // Las dos claves viejas desaparecen.
  assert.strictEqual(result.update['missedQuestions.1_849302194'], DELETE);
  assert.strictEqual(result.update['missedQuestions.1_-1152341'], DELETE);
});

test('la misma pregunta en lecciones distintas NO se fusiona', () => {
  const result = planForUser(
    {
      missedQuestions: {
        '1_849302194': missed('Traduce: Allillanchu', 1),
        '12_849302194': missed('Traduce: Allillanchu', 12),
      },
    },
    opts
  );

  assert.strictEqual(result.merged, 0);
  assert.strictEqual(result.rekeyed, 2);
  assert.ok('missedQuestions.1_826bd588' in result.update);
  assert.ok('missedQuestions.12_826bd588' in result.update);
});

test('un usuario ya migrado no genera escrituras', () => {
  const result = planForUser(
    {
      missedQuestions: {
        '1_826bd588': missed('Traduce: Allillanchu', 1),
        '3_c49a973b': missed('ñawi', 3),
      },
    },
    opts
  );

  assert.deepStrictEqual(result.update, {});
  assert.deepStrictEqual(result.notes, []);
  assert.strictEqual(result.rekeyed, 0);
  assert.strictEqual(result.merged, 0);
});

test('una entrada sin texto se deja intacta en vez de borrarla', () => {
  const result = planForUser(
    { missedQuestions: { '1_849302194': { lessonNumber: 1, timesWrong: 2 } } },
    opts
  );

  assert.strictEqual(result.skipped, 1);
  assert.deepStrictEqual(result.update, {}, 'no se pierde un fallo real');
  assert.strictEqual(result.notes.length, 1);
});

test('sin numero de leccion recuperable tambien se deja intacta', () => {
  const result = planForUser(
    { missedQuestions: { raro: { question: 'Traduce: wasi' } } },
    opts
  );

  assert.strictEqual(result.skipped, 1);
  assert.deepStrictEqual(result.update, {});
});

test('el numero de leccion se recupera del prefijo si falta el campo', () => {
  const result = planForUser(
    { missedQuestions: { '3_849302194': { question: 'ñawi' } } },
    opts
  );

  assert.strictEqual(result.rekeyed, 1);
  assert.ok('missedQuestions.3_c49a973b' in result.update);
});

test('un duplicado ya bajo la clave buena suma sobre ella', () => {
  const result = planForUser(
    {
      missedQuestions: {
        '1_826bd588': missed('Traduce: Allillanchu', 1, { timesWrong: 1 }),
        '1_849302194': missed('Traduce: Allillanchu', 1, { timesWrong: 4 }),
      },
    },
    opts
  );

  assert.strictEqual(result.merged, 1);
  assert.strictEqual(result.update['missedQuestions.1_826bd588'].timesWrong, 5);
  assert.strictEqual(result.update['missedQuestions.1_849302194'], DELETE);
});

test('un usuario nuevo sin missedQuestions no rompe', () => {
  assert.deepStrictEqual(planForUser({}, opts).update, {});
  assert.deepStrictEqual(planForUser({ missedQuestions: {} }, opts).update, {});
});

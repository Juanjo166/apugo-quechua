'use strict';

// Ejecutar con: node --test plan-leaderboard.test.js

const test = require('node:test');
const assert = require('node:assert');
const {
  buildLeaderboardEntry,
  displayNameFromEmail,
  weekKey,
  safeInt,
} = require('./plan-leaderboard');

// Los MISMOS casos que test/leaderboard_projection_test.dart.
// Si divergen, el backfill escribe claves de semana que la app no consulta y
// el ranking semanal sale vacio.
const SHARED_WEEK_KEY_CASES = {
  '2026-08-10': '2026-08-10', // lunes -> el mismo dia
  '2026-08-11': '2026-08-10', // martes
  '2026-08-15': '2026-08-10', // sabado
  '2026-08-16': '2026-08-10', // domingo -> lunes anterior, no el siguiente
  '2026-08-17': '2026-08-17', // lunes siguiente
  '2026-01-01': '2025-12-29', // cruza el fin de ano
  '2026-03-02': '2026-03-02', // cruza el cambio de mes
  '2024-02-29': '2024-02-26', // ano bisiesto
};

test('weekKey coincide con la implementacion Dart en los casos compartidos', () => {
  for (const [input, expected] of Object.entries(SHARED_WEEK_KEY_CASES)) {
    const [y, m, d] = input.split('-').map(Number);
    assert.strictEqual(weekKey(new Date(y, m - 1, d)), expected, `para ${input}`);
  }
});

test('weekKey es estable dentro de la misma semana', () => {
  const keys = new Set();
  for (let day = 10; day <= 16; day++) {
    keys.add(weekKey(new Date(2026, 7, day)));
  }
  assert.strictEqual(keys.size, 1);
  assert.strictEqual([...keys][0], '2026-08-10');
});

test('displayNameFromEmail no deja escapar el dominio', () => {
  assert.strictEqual(displayNameFromEmail('juan@example.com'), 'Juan');
  assert.strictEqual(displayNameFromEmail(''), 'Usuario');
  assert.strictEqual(displayNameFromEmail('@sindominio.com'), 'Usuario');
  assert.strictEqual(displayNameFromEmail('a'.repeat(80) + '@x.io').length, 40);
});

test('safeInt sanea valores corruptos', () => {
  assert.strictEqual(safeInt(undefined), 0);
  assert.strictEqual(safeInt(-10), 0);
  assert.strictEqual(safeInt(12.7), 12);
  assert.strictEqual(safeInt('abc'), 0);
  assert.strictEqual(safeInt('42'), 42);
});

test('la entrada descarta el XP semanal caducado', () => {
  const entry = buildLeaderboardEntry(
    {
      email: 'ana@example.com',
      totalXp: 500,
      weeklyXp: 300,
      weeklyXpWeek: '2026-08-03', // semana anterior
      streak: 4,
      crowns: 9,
    },
    { currentWeekKey: '2026-08-10' }
  );

  assert.strictEqual(entry.weeklyXp, 0);
  assert.strictEqual(entry.weeklyXpWeek, '2026-08-10');
  assert.strictEqual(entry.totalXp, 500);
});

test('la entrada conserva el XP de la semana en curso', () => {
  const entry = buildLeaderboardEntry(
    { email: 'ana@example.com', weeklyXp: 120, weeklyXpWeek: '2026-08-10' },
    { currentWeekKey: '2026-08-10' }
  );

  assert.strictEqual(entry.weeklyXp, 120);
});

test('la entrada nunca incluye el email ni campos extra', () => {
  const entry = buildLeaderboardEntry(
    {
      email: 'secreto@example.com',
      totalXp: 10,
      hearts: 3,
      missedQuestions: { a: 1 },
      lessonsProgress: { 1: {} },
    },
    { currentWeekKey: '2026-08-10' }
  );

  // Debe casar con el hasOnly/hasAll de firestore.rules (updatedAt lo anade
  // el llamante).
  assert.deepStrictEqual(Object.keys(entry).sort(), [
    'crowns',
    'displayName',
    'streak',
    'totalXp',
    'weeklyXp',
    'weeklyXpWeek',
  ]);
  assert.ok(!JSON.stringify(entry).includes('secreto@example.com'));
  assert.ok(!JSON.stringify(entry).includes('missedQuestions'));
});

test('un usuario nuevo sin datos produce una entrada valida', () => {
  const entry = buildLeaderboardEntry({}, { currentWeekKey: '2026-08-10' });

  // Las reglas exigen displayName no vacio y enteros >= 0.
  assert.ok(entry.displayName.length > 0);
  assert.strictEqual(entry.totalXp, 0);
  assert.strictEqual(entry.streak, 0);
  assert.strictEqual(entry.crowns, 0);
});

'use strict';

// Ejecutar con: node --test tools/migrations/
// Usa el runner incorporado de Node, sin dependencias.

const test = require('node:test');
const assert = require('node:assert');
const {
  planForUser,
  PERFECT_ACHIEVEMENT_REWARD_XP,
} = require('./plan-perfect-lessons');

const DELETE = Symbol('delete');
// Todas las lecciones del curso tienen 8 preguntas => perfecto = 160.
const questionCounts = Object.fromEntries(
  Array.from({ length: 30 }, (_, i) => [String(i + 1), 8])
);
const opts = { questionCounts, deleteSentinel: DELETE };

const lesson = (bestScore, extra = {}) => ({
  isCompleted: true,
  bestScore,
  timesCompleted: 1,
  progressPercent: 1.0,
  ...extra,
});

test('el caso del bug: todo completado marcado como perfecto', () => {
  const result = planForUser(
    {
      totalXp: 900,
      perfectLessons: 5, // inflado por el bug
      lessonsProgress: {
        1: lesson(150), // fallo alguna
        2: lesson(140),
        3: lesson(150),
        4: lesson(130),
        5: lesson(150),
      },
      unlockedAchievements: { perfect_3: new Date(), lessons_5: new Date() },
    },
    opts
  );

  assert.strictEqual(result.realPerfect, 0);
  assert.strictEqual(result.update.perfectLessons, 0);
  assert.strictEqual(result.revokedAchievement, true);
  assert.strictEqual(result.update['unlockedAchievements.perfect_3'], DELETE);
  assert.strictEqual(result.update.totalXp, 900 - PERFECT_ACHIEVEMENT_REWARD_XP);
  // No debe tocar otros logros.
  assert.ok(!('unlockedAchievements.lessons_5' in result.update));
});

test('las lecciones realmente perfectas se conservan y se marcan', () => {
  const result = planForUser(
    {
      totalXp: 500,
      perfectLessons: 7, // inflado, pero 3 eran legitimas
      lessonsProgress: {
        1: lesson(160),
        2: lesson(160),
        3: lesson(160),
        4: lesson(150),
      },
      unlockedAchievements: { perfect_3: new Date() },
    },
    opts
  );

  assert.strictEqual(result.realPerfect, 3);
  assert.strictEqual(result.update.perfectLessons, 3);
  // Se gano de verdad: no se revoca ni se resta XP.
  assert.strictEqual(result.revokedAchievement, false);
  assert.ok(!('totalXp' in result.update));
  // Backfill del campo nuevo solo en las perfectas.
  assert.strictEqual(result.update['lessonsProgress.1.isPerfect'], true);
  assert.strictEqual(result.update['lessonsProgress.3.isPerfect'], true);
  assert.ok(!('lessonsProgress.4.isPerfect' in result.update));
});

test('un usuario ya correcto no genera escrituras', () => {
  const result = planForUser(
    {
      totalXp: 300,
      perfectLessons: 1,
      lessonsProgress: { 1: lesson(160, { isPerfect: true }), 2: lesson(150) },
      unlockedAchievements: {},
    },
    opts
  );

  assert.deepStrictEqual(result.update, {});
  assert.strictEqual(result.notes.length, 0);
});

test('las lecciones sin completar no cuentan', () => {
  const result = planForUser(
    {
      perfectLessons: 0,
      lessonsProgress: {
        1: { isCompleted: false, bestScore: 160, progressPercent: 0.5 },
      },
    },
    opts
  );

  assert.strictEqual(result.realPerfect, 0);
  assert.deepStrictEqual(result.update, {});
});

test('los ids de practica (98/99/100) se ignoran', () => {
  const result = planForUser(
    {
      perfectLessons: 0,
      lessonsProgress: {
        98: lesson(999),
        99: lesson(999),
        100: lesson(999),
      },
    },
    opts
  );

  assert.strictEqual(result.realPerfect, 0);
  assert.deepStrictEqual(result.update, {});
});

test('totalXp nunca queda negativo', () => {
  const result = planForUser(
    {
      totalXp: 20, // menos que los 75 de bonus
      perfectLessons: 4,
      lessonsProgress: { 1: lesson(150) },
      unlockedAchievements: { perfect_3: new Date() },
    },
    opts
  );

  assert.strictEqual(result.update.totalXp, 0);
});

test('un usuario nuevo sin datos no rompe', () => {
  const result = planForUser({}, opts);

  assert.strictEqual(result.realPerfect, 0);
  assert.deepStrictEqual(result.update, {});
});

test('sin el logro desbloqueado no se resta XP aunque falten perfectas', () => {
  const result = planForUser(
    {
      totalXp: 400,
      perfectLessons: 6,
      lessonsProgress: { 1: lesson(150) },
      unlockedAchievements: {},
    },
    opts
  );

  assert.strictEqual(result.update.perfectLessons, 0);
  assert.strictEqual(result.revokedAchievement, false);
  assert.ok(!('totalXp' in result.update));
});

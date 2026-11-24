import assert from 'node:assert/strict';
import { test } from 'node:test';
import { InvalidLessonAnswers } from '../src/modules/lesson-completion/domain/lesson-scoring.js';
import { activityPhase, activityWindow, dialogueReward, practiceReward, practiceScore } from '../src/modules/rewards/domain/activity-reward-policy.js';
import { syntheticDialogueActivity, syntheticPracticeActivities } from '../src/modules/rewards/infrastructure/synthetic-reward-activities.js';

const answers = [{ exerciseId: 'choice-1', optionId: 'a' }, { exerciseId: 'choice-2', optionId: 'a' }];

test('cada practica puntua en el servidor y solo contrarreloj admite un prefijo', () => {
  const fixtures = syntheticPracticeActivities;
  assert.equal(new Set(Object.values(fixtures).map(fixture => fixture.version)).size, 3);
  assert.equal(practiceScore('mistakes', fixtures.mistakes.exercises, answers), 20);
  assert.equal(practiceScore('review', fixtures.review.exercises, answers), 15);
  assert.equal(practiceScore('timed', fixtures.timed.exercises, answers.slice(0, 1)), 10);
  assert.equal(practiceScore('timed', fixtures.timed.exercises, []), 0);
  assert.throws(() => practiceScore('review', fixtures.review.exercises, []), InvalidLessonAnswers);
  assert.throws(() => practiceScore('timed', fixtures.timed.exercises, answers.slice(1)), InvalidLessonAnswers);
  assert.throws(() => practiceScore('review', fixtures.review.exercises, [answers[0], { ...answers[1], xp: 500 }]), InvalidLessonAnswers);
});

test('el tope es comun a las tres practicas y distingue cero por tope de cero por puntaje', () => {
  assert.deepEqual(practiceReward(30, 190), { xpEarned: 10, remainingToday: 0, countsAsActivity: true });
  assert.deepEqual(practiceReward(10, 200), { xpEarned: 0, remainingToday: 0, countsAsActivity: true });
  assert.deepEqual(practiceReward(0, 190), { xpEarned: 0, remainingToday: 10, countsAsActivity: false });
  assert.throws(() => practiceReward(20, 201), /invalido/);
});

test('contrarreloj separa fin del juego y expiracion, con limites exclusivos', () => {
  const at = (ms: number) => new Date(Date.UTC(2026, 10, 12) + ms);
  const window = activityWindow('timed', at(0));
  for (const [ms, phase] of [[-1, 'not_started'], [0, 'playing'], [59_999, 'playing'], [60_000, 'ready'],
    [1_799_999, 'ready'], [1_800_000, 'expired']] as const) assert.equal(activityPhase(window, at(ms)), phase);
  assert.equal(activityPhase(activityWindow('dialogue', at(0)), at(0)), 'ready');
});

test('dialogo redondea puntaje y aplica repeticion sin inventar XP por cero elecciones', () => {
  const { exercises, baseXp } = syntheticDialogueActivity;
  assert.deepEqual(dialogueReward(exercises, answers, baseXp, true), { score: 13, xpEarned: 13 });
  assert.deepEqual(dialogueReward(exercises, answers, baseXp, false), { score: 13, xpEarned: 4 });
  assert.deepEqual(dialogueReward([], [], baseXp, true), { score: 0, xpEarned: 0 });
  assert.throws(() => dialogueReward(exercises, answers.slice(0, 1), baseXp, true), InvalidLessonAnswers);
});

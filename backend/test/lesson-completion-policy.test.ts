import assert from 'node:assert/strict';
import { test } from 'node:test';
import { lessonActivityCalendar } from '../src/modules/lesson-completion/domain/lesson-activity-calendar.js';
import {
  gradeLessonAttempt, InvalidLessonAnswers, lessonRewardDelta, MAX_LESSON_ANSWERS, parseLessonAnswers,
} from '../src/modules/lesson-completion/domain/lesson-scoring.js';
import { syntheticLessonExercises as lesson } from '../src/modules/lesson-completion/infrastructure/synthetic-lesson-exercises.js';

const answer = (exerciseId: string, optionId: string) => ({ exerciseId, optionId });
const correct = [answer('item-1', 'a'), answer('item-2', 'b'), answer('item-3', 'c')];

test('contenido sintetico fija leccion, version, politica e IDs unicos', () => {
  assert.equal(lesson.lessonId, 1);
  assert.equal(lesson.version, 'synthetic-lesson-1-v1');
  assert.equal(lesson.policyVersion, 'v1');
  assert.deepEqual(lesson.exercises.map(exercise => exercise.id), ['item-1', 'item-2', 'item-3']);
  for (const exercise of lesson.exercises) {
    assert.equal(new Set(exercise.options.map(option => option.id)).size, exercise.options.length);
    assert.ok(exercise.options.some(option => option.id === exercise.correctOptionId));
  }
});

test('solo puntua respuestas correctas y reencola los fallos en orden', () => {
  assert.deepEqual(gradeLessonAttempt(lesson, correct), { score: 60, isPerfect: true });
  const retried = [answer('item-1', 'b'), answer('item-2', 'a'), correct[2],
    answer('item-1', 'b'), correct[1], correct[0]];
  assert.deepEqual(gradeLessonAttempt(lesson, retried), { score: 40, isPerfect: false });
  assert.throws(() => gradeLessonAttempt(lesson, [...retried.slice(0, 4), correct[0], correct[1]]), InvalidLessonAnswers);
});

test('normaliza campos permitidos sin alterar el orden y rechaza datos del cliente', () => {
  const normalized = parseLessonAnswers(correct.map(({ optionId, exerciseId }) => ({ optionId, exerciseId })));
  assert.equal(JSON.stringify(normalized), JSON.stringify(correct));
  for (const value of [null, [], Array(3), { answers: correct }, [null], [{ ...correct[0], score: 60 }],
    [{ ...correct[0], isPerfect: true }], [answer('item-1\n', 'a')], [{ exerciseId: 'item-1', optionId: 1 }]]) {
    assert.throws(() => parseLessonAnswers(value), InvalidLessonAnswers);
  }
});

test('rechaza secuencias incompletas, sobrantes, saltos y opciones ajenas', () => {
  for (const value of [correct.slice(0, 2), [...correct, correct[0]], [correct[1], correct[0], correct[2]],
    [answer('item-1', 'c'), ...correct.slice(1)], [answer('item-1', 'b'), ...correct.slice(1)]]) {
    assert.throws(() => gradeLessonAttempt(lesson, value), InvalidLessonAnswers);
  }
});

test('limita el total de eventos incluidos los reintentos', () => {
  const retries = Array.from({ length: MAX_LESSON_ANSWERS - correct.length }, () => answer('item-3', 'd'));
  const atLimit = [...correct.slice(0, 2), ...retries, correct[2]];
  assert.deepEqual(gradeLessonAttempt(lesson, atLimit), { score: 50, isPerfect: false });
  assert.throws(() => gradeLessonAttempt(lesson, [...atLimit, correct[2]]), InvalidLessonAnswers);
});

test('concede XP y corona en la primera finalizacion; reduce XP y no duplica hitos', () => {
  const prior = { isCompleted: false, isPerfect: false };
  assert.deepEqual(lessonRewardDelta(60, true, prior), {
    firstCompletion: true, xpEarned: 60, crownsEarned: 1, perfectLessonsEarned: 1,
  });
  assert.deepEqual(lessonRewardDelta(50, false, { isCompleted: true, isPerfect: true }), {
    firstCompletion: false, xpEarned: 17, crownsEarned: 0, perfectLessonsEarned: 0,
  });
  const completed = { isCompleted: true, isPerfect: false };
  assert.equal(lessonRewardDelta(60, true, completed).perfectLessonsEarned, 1);
  assert.equal(lessonRewardDelta(1, false, completed).xpEarned, 1);
  assert.equal(lessonRewardDelta(0, false, completed).xpEarned, 0);
  for (const score of [-1, 1.5, Infinity, MAX_LESSON_ANSWERS * 20 + 1]) {
    assert.throws(() => lessonRewardDelta(score, false, completed), /Puntaje/);
  }
});

test('calendario de Lima cambia dia y semana el lunes a medianoche local', () => {
  const before = new Date('2026-11-09T04:59:59.999Z');
  const after = new Date('2026-11-09T05:00:00.000Z');
  assert.deepEqual(lessonActivityCalendar(before, new Date('2026-11-08T13:00:00Z'), 4), {
    dayKey: '2026-11-08', weekKey: '2026-11-02', streak: 4,
  });
  assert.deepEqual(lessonActivityCalendar(after, before, 4), {
    dayKey: '2026-11-09', weekKey: '2026-11-09', streak: 5,
  });
  assert.equal(lessonActivityCalendar(new Date('2027-01-01T08:00:00Z'), null, 0).weekKey, '2026-12-28');
});

test('racha inicia o reinicia tras un salto; rechaza actividad futura y datos invalidos', () => {
  const now = new Date('2026-11-11T06:00:00Z');
  assert.equal(lessonActivityCalendar(now, null, 0).streak, 1);
  assert.equal(lessonActivityCalendar(now, new Date('2026-11-11T05:30:00Z'), 0).streak, 1);
  assert.equal(lessonActivityCalendar(now, new Date('2026-11-10T04:59:59Z'), 5).streak, 1);
  assert.throws(() => lessonActivityCalendar(now, new Date('2026-11-11T07:00:00Z'), 5), /invalido/);
  assert.throws(() => lessonActivityCalendar(now, new Date(NaN), 5), /invalido/);
  assert.throws(() => lessonActivityCalendar(now, null, -1), /invalido/);
});

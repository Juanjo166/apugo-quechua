import { expect, test } from '@jest/globals';
import { activityPhase, activityWindow, dialogueReward, practiceReward, practiceScore } from '../../dist/modules/rewards/domain/activity-reward-policy.js';
import { gradeLessonAttempt, lessonRewardDelta } from '../../dist/modules/lesson-completion/domain/lesson-scoring.js';

const exercise = { id: 'q1', options: [{ id: 'a' }, { id: 'b' }], correctOptionId: 'a' };
const answers = [{ exerciseId: 'q1', optionId: 'a' }];

test('la leccion reencola fallos y no vuelve a otorgar la corona', () => {
  const lesson = { exercises: [exercise] };
  expect(gradeLessonAttempt(lesson, answers)).toEqual({ score: 20, isPerfect: true });
  const wrong = { exerciseId: 'q1', optionId: 'b' };
  expect(() => gradeLessonAttempt(lesson, [wrong])).toThrow();
  expect(gradeLessonAttempt(lesson, [wrong, ...answers])).toEqual({ score: 10, isPerfect: false });
  expect(lessonRewardDelta(20, true, { isCompleted: true, isPerfect: true })).toEqual({
    firstCompletion: false, xpEarned: 7, crownsEarned: 0, perfectLessonsEarned: 0,
  });
});

test('el tope de XP recorta premios sin confundir un acierto con cero puntos', () => {
  expect(practiceReward(30, 190)).toEqual({ xpEarned: 10, remainingToday: 0, countsAsActivity: true });
  expect(practiceReward(10, 200)).toEqual({ xpEarned: 0, remainingToday: 0, countsAsActivity: true });
  expect(practiceReward(0, 190)).toEqual({ xpEarned: 0, remainingToday: 10, countsAsActivity: false });
  expect(() => practiceReward(30, 201)).toThrow();
});

test('el servidor puntua practicas y aplica descuento al repetir dialogos', () => {
  expect(practiceScore('review', [exercise], answers)).toBe(15);
  expect(practiceScore('timed', [exercise], [])).toBe(0);
  expect(() => practiceScore('review', [exercise], [])).toThrow();
  expect(() => practiceScore('review', [exercise], [{ ...answers[0], optionId: 'x' }])).toThrow();
  expect(dialogueReward([exercise], answers, 30, true)).toEqual({ score: 30, xpEarned: 30 });
  expect(dialogueReward([exercise], answers, 30, false)).toEqual({ score: 30, xpEarned: 10 });
});

test('el contrarreloj distingue los limites de juego y confirmacion', () => {
  const time = ms => new Date(Date.UTC(2026, 10, 19) + ms);
  const window = activityWindow('timed', time(0));
  expect(activityPhase(window, time(-1))).toBe('not_started');
  expect(activityPhase(window, time(59_999))).toBe('playing');
  expect(activityPhase(window, time(60_000))).toBe('ready');
  expect(activityPhase(window, time(1_800_000))).toBe('expired');
});

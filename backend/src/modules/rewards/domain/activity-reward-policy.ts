import { InvalidLessonAnswers, MAX_LESSON_ANSWERS, parseLessonAnswers } from '../../lesson-completion/domain/lesson-scoring.js';
import type { LessonExercise } from '../../lesson-completion/domain/lesson-scoring.js';

const practicePoints = { mistakes: 20, review: 15, timed: 10 } as const;
export type PracticeMode = keyof typeof practicePoints;
export const DAILY_PRACTICE_XP_CAP = 200;

export interface ActivityWindow {
  readonly startedAt: Date;
  readonly playEndsAt: Date | null;
  readonly expiresAt: Date;
}

export function activityWindow(mode: PracticeMode | 'dialogue', startedAt: Date): ActivityWindow {
  const start = startedAt.getTime();
  if (!Number.isFinite(start)) throw new Error('Inicio invalido.');
  return { startedAt: new Date(start), playEndsAt: mode === 'timed' ? new Date(start + 60_000) : null,
    expiresAt: new Date(start + 30 * 60_000) };
}

// Solo para eventos nuevos; un reenvio se comprueba antes con el acuse o recibo guardado.
export function activityPhase(window: ActivityWindow, now: Date): 'not_started' | 'playing' | 'ready' | 'expired' {
  if (!Number.isFinite(now.getTime())) throw new Error('Reloj invalido.');
  if (now < window.startedAt) return 'not_started';
  if (now >= window.expiresAt) return 'expired';
  if (window.playEndsAt && now < window.playEndsAt) return 'playing';
  return 'ready';
}

function countCorrect(exercises: readonly LessonExercise[], input: unknown, allowPrefix: boolean): number {
  if (exercises.length > MAX_LESSON_ANSWERS) throw new Error('Contenido fuera del limite del ensayo.');
  const answers = Array.isArray(input) && input.length === 0 ? [] : parseLessonAnswers(input);
  if (answers.length > exercises.length || (!allowPrefix && answers.length !== exercises.length)) throw new InvalidLessonAnswers();
  return answers.reduce((correct, answer, index) => {
    const exercise = exercises[index];
    if (answer.exerciseId !== exercise.id || !exercise.options.some(option => option.id === answer.optionId)) {
      throw new InvalidLessonAnswers();
    }
    return correct + Number(answer.optionId === exercise.correctOptionId);
  }, 0);
}

export function practiceScore(mode: PracticeMode, exercises: readonly LessonExercise[], input: unknown): number {
  if (!exercises.length) throw new Error('Una practica requiere ejercicios.');
  return countCorrect(exercises, input, mode === 'timed') * practicePoints[mode];
}

export function practiceReward(score: number, usedToday: number) {
  if (!Number.isSafeInteger(score) || score < 0 || !Number.isInteger(usedToday) || usedToday < 0 || usedToday > DAILY_PRACTICE_XP_CAP) {
    throw new Error('Estado de practica invalido.');
  }
  const xpEarned = Math.min(score, DAILY_PRACTICE_XP_CAP - usedToday);
  return { xpEarned, remainingToday: DAILY_PRACTICE_XP_CAP - usedToday - xpEarned, countsAsActivity: score > 0 };
}

export function dialogueReward(exercises: readonly LessonExercise[], input: unknown, baseXp: number, firstCompletion: boolean) {
  if (!Number.isInteger(baseXp) || baseXp < 0 || baseXp > 2_147_483_647) throw new Error('XP base invalido.');
  const correct = countCorrect(exercises, input, false);
  const score = exercises.length === 0 ? 0 : Math.round(correct * baseXp / exercises.length);
  return { score, xpEarned: firstCompletion || score === 0 ? score : Math.max(1, Math.round(score * 33 / 100)) };
}

export interface LessonExercise {
  readonly id: string;
  readonly prompt: string;
  readonly options: readonly { readonly id: string; readonly label: string }[];
  readonly correctOptionId: string;
}

export interface LessonExerciseVersion {
  readonly lessonId: number;
  readonly version: string;
  readonly policyVersion: 'v1';
  readonly exercises: readonly LessonExercise[];
}

export interface LessonAnswer {
  readonly exerciseId: string;
  readonly optionId: string;
}

export const MAX_LESSON_ANSWERS = 128;
const FIRST_TRY_POINTS = 20;
const RETRY_POINTS = 10;
const identifier = /^[a-z0-9][a-z0-9-]{0,63}$/;

export class InvalidLessonAnswers extends Error {
  constructor() { super('Secuencia de respuestas no valida.'); }
}

function isIdentifier(value: unknown): value is string {
  return typeof value === 'string' && identifier.exec(value)?.[0] === value;
}

export function parseLessonAnswers(input: unknown): LessonAnswer[] {
  if (!Array.isArray(input) || input.length === 0 || input.length > MAX_LESSON_ANSWERS) {
    throw new InvalidLessonAnswers();
  }
  return Array.from(input, (answer: unknown) => {
    if (!answer || typeof answer !== 'object' || Object.getPrototypeOf(answer) !== Object.prototype) {
      throw new InvalidLessonAnswers();
    }
    const fields = answer as Record<string, unknown>;
    const keys = Object.keys(fields);
    const { exerciseId, optionId } = fields;
    if (keys.length !== 2 || !keys.includes('exerciseId') || !keys.includes('optionId') ||
      !isIdentifier(exerciseId) || !isIdentifier(optionId)) throw new InvalidLessonAnswers();
    return { exerciseId, optionId };
  });
}

export function gradeLessonAttempt(definition: LessonExerciseVersion, input: unknown) {
  const answers = parseLessonAnswers(input);
  if (definition.exercises.length === 0 || definition.exercises.length > MAX_LESSON_ANSWERS) {
    throw new Error('Cantidad de ejercicios incompatible con la politica de puntuacion.');
  }
  const queue = definition.exercises.map(exercise => ({ exercise, retry: false }));
  let score = 0;
  let isPerfect = true;
  for (const [index, answer] of answers.entries()) {
    const next = queue[index];
    if (!next || answer.exerciseId !== next.exercise.id || !next.exercise.options.some(option => option.id === answer.optionId)) {
      throw new InvalidLessonAnswers();
    }
    if (answer.optionId === next.exercise.correctOptionId) {
      score += next.retry ? RETRY_POINTS : FIRST_TRY_POINTS;
    } else {
      isPerfect = false;
      queue.push({ exercise: next.exercise, retry: true });
    }
  }
  if (answers.length !== queue.length) throw new InvalidLessonAnswers();
  return { score, isPerfect };
}

export function lessonRewardDelta(score: number, isPerfect: boolean, previous: { isCompleted: boolean; isPerfect: boolean }) {
  if (!Number.isInteger(score) || score < 0 || score > MAX_LESSON_ANSWERS * FIRST_TRY_POINTS) {
    throw new Error('Puntaje fuera del rango de la politica.');
  }
  const firstCompletion = !previous.isCompleted;
  return {
    firstCompletion,
    xpEarned: firstCompletion ? score : score === 0 ? 0 : Math.max(1, Math.round(score * 33 / 100)),
    crownsEarned: firstCompletion ? 1 : 0,
    perfectLessonsEarned: isPerfect && !previous.isPerfect ? 1 : 0,
  };
}

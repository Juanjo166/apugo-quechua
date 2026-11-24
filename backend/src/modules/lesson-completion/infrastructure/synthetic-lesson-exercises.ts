import type { LessonExerciseVersion } from '../domain/lesson-scoring.js';
import type { LessonExerciseCatalog } from '../application/lesson-attempts.js';

// Fixture del servidor para ensayos aislados; no es el contenido publicado.
export const syntheticLessonExercises = {
  lessonId: 1,
  version: 'synthetic-lesson-1-v1',
  policyVersion: 'v1',
  exercises: [
    { id: 'item-1', prompt: 'Cuanto es 1 + 1?', options: [{ id: 'a', label: '2' }, { id: 'b', label: '3' }], correctOptionId: 'a' },
    { id: 'item-2', prompt: 'Cuanto es 2 + 2?', options: [{ id: 'a', label: '5' }, { id: 'b', label: '4' }], correctOptionId: 'b' },
    { id: 'item-3', prompt: 'Cuanto es 3 + 3?', options: [{ id: 'c', label: '6' }, { id: 'd', label: '7' }], correctOptionId: 'c' },
  ],
} as const satisfies LessonExerciseVersion;

export const syntheticLessonCatalog: LessonExerciseCatalog = {
  current: lessonId => lessonId === syntheticLessonExercises.lessonId ? syntheticLessonExercises : null,
  findVersion: (lessonId, version) => lessonId === syntheticLessonExercises.lessonId &&
    version === syntheticLessonExercises.version ? syntheticLessonExercises : null,
};

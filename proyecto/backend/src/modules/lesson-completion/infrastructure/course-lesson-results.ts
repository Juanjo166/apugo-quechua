import type { ReportedLessonCatalog, ReportedLessonDefinition } from '../application/lesson-attempts.js';

// Contenido publicado en Flutter (lib/data/lesson_data.dart): 30 lecciones de
// 8 preguntas. La prueba Flutter `lesson_result_contract_test.dart` falla si la
// app cambia esa cantidad sin publicar una nueva version aqui.
export const COURSE_RESULTS_VERSION = 'apugo-lessons-v1';
export const COURSE_LESSON_COUNT = 30;
export const COURSE_QUESTIONS_PER_LESSON = 8;

function definition(lessonId: number): ReportedLessonDefinition | null {
  return Number.isSafeInteger(lessonId) && lessonId >= 1 && lessonId <= COURSE_LESSON_COUNT
    ? { lessonId, version: COURSE_RESULTS_VERSION, policyVersion: 'v1', questionCount: COURSE_QUESTIONS_PER_LESSON }
    : null;
}

export const courseLessonResults: ReportedLessonCatalog = {
  current: definition,
  findVersion: (lessonId, version) => version === COURSE_RESULTS_VERSION ? definition(lessonId) : null,
};

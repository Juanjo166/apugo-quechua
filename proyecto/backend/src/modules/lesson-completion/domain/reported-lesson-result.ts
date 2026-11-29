import { InvalidLessonAnswers } from './lesson-scoring.js';

// Resultado informado por el cliente Flutter (SDD-009). La app califica cada
// pregunta como hasta ahora; el servidor solo acepta un resumen acotado por el
// numero de preguntas publicado y aplica la misma politica de puntos:
// 20 por acierto a la primera y 10 por acierto en reintento.
export interface ReportedLessonResult {
  readonly correctFirstTry: number;
}


const FIRST_TRY_POINTS = 20;
const RETRY_POINTS = 10;

export function parseReportedResult(input: unknown, questionCount: number): ReportedLessonResult {
  if (!input || typeof input !== 'object' || Object.getPrototypeOf(input) !== Object.prototype) {
    throw new InvalidLessonAnswers();
  }
  const fields = input as Record<string, unknown>;
  const keys = Object.keys(fields);
  const { correctFirstTry } = fields;
  if (keys.length !== 1 || keys[0] !== 'correctFirstTry' || typeof correctFirstTry !== 'number' ||
    !Number.isSafeInteger(correctFirstTry) || correctFirstTry < 0 || correctFirstTry > questionCount) {
    throw new InvalidLessonAnswers();
  }
  return { correctFirstTry };
}

// Al completar una leccion todas las preguntas quedaron acertadas: las que no
// se acertaron a la primera se acertaron en un reintento.
export function scoreReportedResult(result: ReportedLessonResult, questionCount: number) {
  if (!Number.isSafeInteger(questionCount) || questionCount < 1) {
    throw new Error('Cantidad de preguntas incompatible con la politica de puntuacion.');
  }
  const retries = questionCount - result.correctFirstTry;
  return {
    score: result.correctFirstTry * FIRST_TRY_POINTS + retries * RETRY_POINTS,
    isPerfect: retries === 0,
  };
}

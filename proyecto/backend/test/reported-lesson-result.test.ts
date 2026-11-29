import assert from 'node:assert/strict';
import { test } from 'node:test';
import { ReportedResultGrader } from '../src/modules/lesson-completion/application/lesson-attempts.js';
import { InvalidLessonAnswers } from '../src/modules/lesson-completion/domain/lesson-scoring.js';
import { parseReportedResult, scoreReportedResult } from '../src/modules/lesson-completion/domain/reported-lesson-result.js';
import {
  COURSE_RESULTS_VERSION, courseLessonResults,
} from '../src/modules/lesson-completion/infrastructure/course-lesson-results.js';
import { InvalidDisplayName, normalizeDisplayName } from '../src/modules/leaderboard/application/ranking-profile.js';

test('el resultado informado usa la politica de 20 y 10 puntos', () => {
  assert.deepEqual(scoreReportedResult({ correctFirstTry: 8 }, 8), { score: 160, isPerfect: true });
  assert.deepEqual(scoreReportedResult({ correctFirstTry: 5 }, 8), { score: 130, isPerfect: false });
  assert.deepEqual(scoreReportedResult({ correctFirstTry: 0 }, 8), { score: 80, isPerfect: false });
});

test('rechaza resultados fuera de rango o con campos extra', () => {
  for (const input of [null, [], {}, { correctFirstTry: -1 }, { correctFirstTry: 9 }, { correctFirstTry: 1.5 },
    { correctFirstTry: '8' }, { correctFirstTry: 8, xp: 500 }, { score: 160 }]) {
    assert.throws(() => parseReportedResult(input, 8), InvalidLessonAnswers);
  }
});

test('el catalogo publicado cubre las 30 lecciones con 8 preguntas', () => {
  for (let id = 1; id <= 30; id++) {
    assert.deepEqual(courseLessonResults.current(id),
      { lessonId: id, version: COURSE_RESULTS_VERSION, policyVersion: 'v1', questionCount: 8 });
  }
  for (const id of [0, 31, 98, 99, 100, 1.5]) assert.equal(courseLessonResults.current(id), null);
  assert.equal(courseLessonResults.findVersion(1, 'synthetic-lesson-1-v1'), null);
});

test('la estrategia informada no expone ejercicios y acota al catalogo', () => {
  const grader = new ReportedResultGrader(courseLessonResults);
  const lesson = courseLessonResults.current(3)!;
  assert.equal(grader.submissionField, 'result');
  assert.deepEqual(grader.exercises(), []);
  assert.deepEqual(grader.grade(lesson, grader.normalize({ correctFirstTry: 6 })), { score: 140, isPerfect: false });
  // Estructuralmente valido (<= 128) pero mayor que las 8 preguntas publicadas.
  assert.throws(() => grader.grade(lesson, grader.normalize({ correctFirstTry: 20 })), InvalidLessonAnswers);
});

test('el alias del ranking se normaliza y no admite controles ni textos largos', () => {
  assert.equal(normalizeDisplayName('  Ana   Quispe '), 'Ana Quispe');
  for (const input of [undefined, 3, '', '   ', 'a'.repeat(41), 'Ana\u0000', 'Ana\u0085']) {
    assert.throws(() => normalizeDisplayName(input), InvalidDisplayName);
  }
});

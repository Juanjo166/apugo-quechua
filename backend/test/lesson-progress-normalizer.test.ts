import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import {
  InvalidLessonProgressSnapshot, normalizeLessonProgressSnapshot as normalize,
} from '../src/modules/progress/application/normalize-lesson-progress.js';

const envelope = { version: 1, firebaseUid: 'synthetic-progress-student', sourceUpdatedAt: '2026-11-11T12:00:00Z' };

function assertInvalid(input: unknown, field: string): void {
  assert.throws(() => normalize(input), error => error instanceof InvalidLessonProgressSnapshot && error.field === field);
}

test('progreso: preserva los seis campos, orden, huecos y microsegundos del fixture', async () => {
  const fixture = JSON.parse(await readFile(new URL('../../test/fixtures/lesson-progress.v1.json', import.meta.url), 'utf8'));
  assert.deepEqual(normalize(fixture), {
    firebaseUid: envelope.firebaseUid, sourceUpdatedAt: '2026-11-11T12:00:00.123456Z', omittedPracticeCount: 3,
    lessons: [
      { lessonId: 1, isCompleted: true, bestScore: 120, timesCompleted: 2, progressPercent: 1,
        lastCompletedAt: '2026-11-10T12:00:00.654321Z', isPerfect: true },
      { lessonId: 3, isCompleted: false, bestScore: 0, timesCompleted: 0, progressPercent: 0.35,
        lastCompletedAt: null, isPerfect: false },
      { lessonId: 30, isCompleted: false, bestScore: 0, timesCompleted: 0, progressPercent: 0,
        lastCompletedAt: null, isPerfect: false },
    ],
  });
});

test('progreso: permite mapa explicito vacio y cuenta practicas sin interpretar su contenido', () => {
  assert.deepEqual(normalize({ ...envelope, lessonsProgress: {} }), {
    firebaseUid: envelope.firebaseUid, sourceUpdatedAt: '2026-11-11T12:00:00.000000Z', lessons: [], omittedPracticeCount: 0,
  });
  assert.deepEqual(normalize({ ...envelope, lessonsProgress: { 98: null, 99: [], 100: 'legacy' } }).lessons, []);
  assert.equal(normalize({ ...envelope, lessonsProgress: { 98: null, 99: [], 100: 'legacy' } }).omittedPracticeCount, 3);
  assertInvalid(envelope, 'lessonsProgress');
  for (const lessonsProgress of [null, [], 'mapa', new Date()]) {
    assertInvalid({ ...envelope, lessonsProgress }, 'lessonsProgress');
  }
});

test('progreso: rechaza versiones, identificadores y envolturas invalidas sin eco de datos', () => {
  for (const version of [undefined, '1', 2]) assertInvalid({ ...envelope, version }, 'version');
  for (const firebaseUid of [undefined, null, 4, '', '   ', 'x'.repeat(129), 'abc\0def', '\uD800']) {
    assertInvalid({ ...envelope, firebaseUid }, 'firebaseUid');
  }
  const uid = '\u{1F600}'.repeat(128);
  assert.equal(normalize({ ...envelope, firebaseUid: uid, lessonsProgress: {} }).firebaseUid, uid);
  assertInvalid(null, 'snapshot');
  assertInvalid({ ...envelope, lessonsProgress: {}, email: 'synthetic@example.invalid' }, 'snapshot');
});

test('progreso: rechaza IDs ajenos y no canonicos, incluso junto a lecciones validas', () => {
  for (const id of ['0', '-1', '31', '101', '01', '1.0', '1e0', ' 1', '098', '__proto__']) {
    assertInvalid({ ...envelope, lessonsProgress: { 2: {}, [id]: {} } }, 'lessonsProgress.lessonId');
  }
});

test('progreso: no aplica defaults a entradas o campos incompatibles', () => {
  for (const input of [null, [], 'fila', undefined]) {
    assertInvalid({ ...envelope, lessonsProgress: { 1: {}, 2: input } }, 'lessonsProgress.2');
  }
  const invalidValues = {
    isCompleted: ['true', 1, null, undefined], isPerfect: ['false', 0, null],
    bestScore: [-1, 1.5, 2_147_483_648, '120', null], timesCompleted: [-1, 2.5, 2_147_483_648, null],
    progressPercent: [-0.01, 1.01, NaN, Infinity, -Infinity, '0.5', null], lastCompletedAt: [undefined, false, 0],
  };
  for (const [field, values] of Object.entries(invalidValues)) {
    for (const value of values) {
      assertInvalid({ ...envelope, lessonsProgress: { 1: {}, 2: { [field]: value } } }, `lessonsProgress.2.${field}`);
    }
  }
  const { lessons: [lesson] } = normalize({ ...envelope, lessonsProgress: { 1: {
    bestScore: 2_147_483_647, timesCompleted: 0, isPerfect: true, progressPercent: -0, otherField: 99,
  } } });
  assert.deepEqual(lesson, { lessonId: 1, isCompleted: false, bestScore: 2_147_483_647, timesCompleted: 0,
    progressPercent: 0, lastCompletedAt: null, isPerfect: true });
});

test('progreso: canoniza fechas UTC validas sin colapsar revisiones y rechaza fechas ambiguas', () => {
  const input = (sourceUpdatedAt: unknown) => ({ ...envelope, sourceUpdatedAt, lessonsProgress: {} });
  for (const value of [undefined, null, '0000-01-01T00:00:00Z', '2025-02-29T12:00:00Z',
    '2024-04-31T12:00:00Z', '2024-02-29T24:00:00Z', '2024-02-29T12:00:60Z', '2024-02-29',
    '2024-02-29T12:00:00+00:00', '2024-02-29T12:00:00.1234567Z', '2024-02-29T12:00:00Z\n']) {
    assertInvalid(input(value), 'sourceUpdatedAt');
    if (value !== null) {
      assertInvalid({ ...envelope, lessonsProgress: { 1: { lastCompletedAt: value } } }, 'lessonsProgress.1.lastCompletedAt');
    }
  }
  const base = '2024-02-29T12:00:00';
  assert.equal(normalize(input(`${base}.1Z`)).sourceUpdatedAt, `${base}.100000Z`);
  assert.notEqual(normalize(input(`${base}.100001Z`)).sourceUpdatedAt, normalize(input(`${base}.100002Z`)).sourceUpdatedAt);
});

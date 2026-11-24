import { COURSE_LESSON_COUNT } from '../../catalog/domain/lesson.js';
import type { LessonProgressEntry, NormalizedLessonProgressSnapshot } from '../domain/lesson-progress.js';

const practiceIds = new Set(['98', '99', '100']);
const snapshotFields = new Set(['version', 'firebaseUid', 'sourceUpdatedAt', 'lessonsProgress']);
const utcTimestamp = /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(?:\.(\d{1,6}))?Z$/;

export class InvalidLessonProgressSnapshot extends Error {
  constructor(readonly field: string) {
    super(`Snapshot de progreso invalido: ${field}.`);
  }
}

function record(value: unknown, field: string): Record<string, unknown> {
  if (value === null || typeof value !== 'object' ||
      (Object.getPrototypeOf(value) !== Object.prototype && Object.getPrototypeOf(value) !== null)) {
    throw new InvalidLessonProgressSnapshot(field);
  }
  return value as Record<string, unknown>;
}

function ownValue(data: Record<string, unknown>, key: string, fallback?: unknown): unknown {
  return Object.hasOwn(data, key) ? data[key] : fallback;
}

function normalizeTimestamp(value: unknown, field: string): string {
  const match = typeof value === 'string' ? utcTimestamp.exec(value) : null;
  if (!match || match[0] !== value || match[1].startsWith('0000-')) {
    throw new InvalidLessonProgressSnapshot(field);
  }
  const [, seconds, fraction = ''] = match;
  // Date valida el calendario, pero la fraccion original conserva los microsegundos.
  const date = new Date(`${seconds}Z`);
  if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0, 19) !== seconds) {
    throw new InvalidLessonProgressSnapshot(field);
  }
  return `${seconds}.${fraction.padEnd(6, '0')}Z`;
}

function normalizeLesson(lessonId: number, input: unknown): LessonProgressEntry {
  const path = `lessonsProgress.${lessonId}`;
  const data = record(input, path);
  const isCompleted = ownValue(data, 'isCompleted', false);
  const isPerfect = ownValue(data, 'isPerfect', false);
  if (typeof isCompleted !== 'boolean') throw new InvalidLessonProgressSnapshot(`${path}.isCompleted`);
  if (typeof isPerfect !== 'boolean') throw new InvalidLessonProgressSnapshot(`${path}.isPerfect`);

  const integer = (key: string): number => {
    const value = ownValue(data, key, 0);
    if (typeof value !== 'number' || !Number.isInteger(value) || value < 0 || value > 2_147_483_647) {
      throw new InvalidLessonProgressSnapshot(`${path}.${key}`);
    }
    return value === 0 ? 0 : value;
  };
  const progress = ownValue(data, 'progressPercent', 0);
  if (typeof progress !== 'number' || !Number.isFinite(progress) || progress < 0 || progress > 1) {
    throw new InvalidLessonProgressSnapshot(`${path}.progressPercent`);
  }
  const date = ownValue(data, 'lastCompletedAt', null);
  return {
    lessonId, isCompleted, bestScore: integer('bestScore'), timesCompleted: integer('timesCompleted'),
    progressPercent: progress === 0 ? 0 : progress,
    lastCompletedAt: date === null ? null : normalizeTimestamp(date, `${path}.lastCompletedAt`), isPerfect,
  };
}

export function normalizeLessonProgressSnapshot(input: unknown): NormalizedLessonProgressSnapshot {
  const data = record(input, 'snapshot');
  if (Object.keys(data).some(key => !snapshotFields.has(key))) throw new InvalidLessonProgressSnapshot('snapshot');
  if (ownValue(data, 'version') !== 1) throw new InvalidLessonProgressSnapshot('version');
  const firebaseUid = ownValue(data, 'firebaseUid');
  if (typeof firebaseUid !== 'string' || firebaseUid.trim().length === 0 ||
      [...firebaseUid].length > 128 || firebaseUid.includes('\0') || /[\uD800-\uDFFF]/u.test(firebaseUid)) {
    throw new InvalidLessonProgressSnapshot('firebaseUid');
  }
  const sourceUpdatedAt = normalizeTimestamp(ownValue(data, 'sourceUpdatedAt'), 'sourceUpdatedAt');
  const entries = record(ownValue(data, 'lessonsProgress'), 'lessonsProgress');
  const lessons: LessonProgressEntry[] = [];
  let omittedPracticeCount = 0;
  for (const [id, value] of Object.entries(entries)) {
    if (practiceIds.has(id)) {
      omittedPracticeCount++;
      continue;
    }
    const lessonId = Number(id);
    if (!Number.isInteger(lessonId) || lessonId < 1 || lessonId > COURSE_LESSON_COUNT || String(lessonId) !== id) {
      throw new InvalidLessonProgressSnapshot('lessonsProgress.lessonId');
    }
    lessons.push(normalizeLesson(lessonId, value));
  }
  lessons.sort((a, b) => a.lessonId - b.lessonId);
  return { firebaseUid, sourceUpdatedAt, lessons, omittedPracticeCount };
}

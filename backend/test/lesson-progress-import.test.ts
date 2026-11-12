import assert from 'node:assert/strict';
import { test } from 'node:test';
import { ImportLessonProgress } from '../src/modules/progress/application/import-lesson-progress.js';
import { InvalidLessonProgressSnapshot } from '../src/modules/progress/application/normalize-lesson-progress.js';

test('importador de progreso solo entrega snapshots sinteticos y validados a persistencia', async () => {
  let writes = 0;
  const importer = new ImportLessonProgress({ replaceSnapshot: async snapshot => {
    writes++;
    assert.equal(snapshot.sourceUpdatedAt, '2026-11-11T12:00:00.000000Z');
    assert.deepEqual(snapshot.lessons, []);
    return 'applied';
  } });
  const input = { version: 1, sourceUpdatedAt: '2026-11-11T12:00:00Z', firebaseUid: 'synthetic-progress', lessonsProgress: { 98: {} } };
  for (const firebaseUid of ['not-synthetic', 'synthetic-progress\n', 'synthetic-progress\r', 'synthetic-progress ']) {
    await assert.rejects(importer.execute({ ...input, firebaseUid }), InvalidLessonProgressSnapshot);
  }
  await assert.rejects(importer.execute({ ...input, lessonsProgress: { 1: {}, 31: {} } }), InvalidLessonProgressSnapshot);
  assert.equal(writes, 0);
  assert.deepEqual(await importer.execute(input), { outcome: 'applied', omittedPracticeCount: 1 });
  assert.equal(writes, 1);
});

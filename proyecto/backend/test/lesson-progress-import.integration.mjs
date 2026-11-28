import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { Pool } from 'pg';
import { migrate } from '../dist/infrastructure/migrations.js';
import { ImportLessonProgress } from '../dist/modules/progress/application/import-lesson-progress.js';
import { PostgresLessonProgressImportStore } from '../dist/modules/progress/infrastructure/postgres-lesson-progress-import.store.js';
import { createApp } from '../dist/app.js';

const fixture = JSON.parse(await readFile(new URL('./fixtures/lesson-progress.v1.json', import.meta.url), 'utf8'));
const expected = JSON.parse(await readFile(new URL('./fixtures/lesson-progress.expected.json', import.meta.url), 'utf8'));
const otherUid = 'synthetic-progress-other';
const revision = fraction => `2026-11-11T12:00:00.${fraction}Z`;

async function state(pool, uid) {
  const { rows: [snapshot] } = await pool.query(`SELECT s.source_updated_at::text AS revision, s.imported_at::text AS imported,
    (SELECT coalesce(jsonb_agg(to_jsonb(e) - 'user_id' ORDER BY e.lesson_id), '[]'::jsonb)
      FROM lesson_progress_entries e WHERE e.user_id = s.user_id) AS entries
    FROM lesson_progress_snapshots s JOIN app_users u ON s.user_id = u.id WHERE u.firebase_uid = $1`, [uid]);
  return snapshot;
}

test('importador transaccional contra PostgreSQL en esquema aislado', async t => {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString, options: `-c search_path=${schema} -c timezone=UTC`, max: 5, connectionTimeoutMillis: 3000 });
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    const importer = new ImportLessonProgress(new PostgresLessonProgressImportStore(pool));
    await pool.query(`INSERT INTO app_users (id, firebase_uid, status)
      VALUES ($1,$2,'active'), ($3,$4,'active'), ($5,$6,'inactive'), ($7,$8,'active')`,
    [randomUUID(), fixture.firebaseUid, randomUUID(), otherUid, randomUUID(), 'synthetic-inactive', randomUUID(), 'synthetic-no-progress']);
    const accounts = (await pool.query('SELECT * FROM app_users ORDER BY id')).rows;

    await t.test('rechaza datos invalidos y cuentas no aprovisionadas o inactivas sin escribir', async () => {
      await assert.rejects(importer.execute({ ...fixture, firebaseUid: 'synthetic-missing' }), { code: 'account_missing' });
      await assert.rejects(importer.execute({ ...fixture, firebaseUid: 'synthetic-inactive' }), { code: 'account_inactive' });
      await assert.rejects(importer.execute({ ...fixture, lessonsProgress: { 1: {}, 2: { bestScore: -1 } } }),
        { field: 'lessonsProgress.2.bestScore' });
      assert.equal((await pool.query('SELECT count(*)::int AS total FROM lesson_progress_snapshots')).rows[0].total, 0);
    });

    await t.test('importacion inicial concurrente, equivalencia y conflicto sin modificar lo guardado', async () => {
      const results = await Promise.all(Array.from({ length: 8 }, () => importer.execute(fixture)));
      assert.equal(results.filter(result => result.outcome === 'applied').length, 1);
      assert.equal(results.filter(result => result.outcome === 'unchanged').length, 7);
      assert.ok(results.every(result => result.omittedPracticeCount === 3));
      const before = await state(pool, fixture.firebaseUid);
      assert.deepEqual(before.entries.map(entry => entry.lesson_id), [1, 3, 30]);
      assert.equal(before.entries[0].last_completed_at, '2026-11-10T12:00:00.654321+00:00');
      assert.equal(before.entries[0].best_score, 120);
      assert.equal(before.entries[0].times_completed, 2);
      const { 98: omitted, ...lessonsProgress } = fixture.lessonsProgress;
      assert.deepEqual(await importer.execute({ ...fixture, lessonsProgress }), { outcome: 'unchanged', omittedPracticeCount: 2 });
      await assert.rejects(importer.execute({ ...fixture, lessonsProgress: {
        ...fixture.lessonsProgress, 1: { ...fixture.lessonsProgress[1], lastCompletedAt: '2026-11-10T12:00:00.654322Z' },
      } }), { code: 'revision_conflict' });
      assert.deepEqual(await state(pool, fixture.firebaseUid), before);
    });

    await t.test('reemplazos concurrentes respetan microsegundos y no afectan a otra cuenta', async () => {
      await importer.execute({ ...fixture, firebaseUid: otherUid });
      const otherBefore = await state(pool, otherUid);
      const newer = { ...fixture, sourceUpdatedAt: revision('123458'), lessonsProgress: { 2: { progressPercent: 0.5 } } };
      const intermediate = { ...fixture, sourceUpdatedAt: revision('123457'), lessonsProgress: { 4: {} } };
      const [result] = await Promise.all([importer.execute(newer), importer.execute(intermediate)]);
      assert.equal(result.outcome, 'applied');
      const saved = await state(pool, fixture.firebaseUid);
      assert.match(saved.revision, /\.123458\+00$/);
      assert.deepEqual(saved.entries.map(entry => entry.lesson_id), [2]);
      assert.equal((await importer.execute(intermediate)).outcome, 'stale');
      assert.deepEqual(await state(pool, fixture.firebaseUid), saved);
      assert.deepEqual(await state(pool, otherUid), otherBefore);
    });

    await t.test('un fallo SQL revierte cabecera y filas; una revision vacia puede reintentarse', async () => {
      const before = await state(pool, fixture.firebaseUid);
      // Quitar una leccion sin progreso fuerza el fallo de FK durante la escritura.
      await pool.query('DELETE FROM course_lessons WHERE id = 5');
      const newest = { ...fixture, sourceUpdatedAt: revision('123459'), lessonsProgress: { 4: {}, 5: {} } };
      await assert.rejects(importer.execute(newest), { code: '23503' });
      assert.deepEqual(await state(pool, fixture.firebaseUid), before);
      const empty = { ...newest, lessonsProgress: {} };
      assert.equal((await importer.execute(empty)).outcome, 'applied');
      const saved = await state(pool, fixture.firebaseUid);
      assert.match(saved.revision, /\.123459\+00$/);
      assert.deepEqual(saved.entries, []);
      assert.equal((await importer.execute(empty)).outcome, 'unchanged');
      assert.deepEqual(await state(pool, fixture.firebaseUid), saved);
    });

    await t.test('GET privado lee exclusivamente la copia propia y distingue ausencia de copia vacia', async () => {
      const url = new URL(connectionString);
      url.searchParams.set('options', `-c search_path=${schema}`);
      const app = await createApp({ port: 3000, databaseUrl: url.href, firebaseProjectId: 'apugo-test', allowedOrigins: [] },
        undefined, { verifier: { verify: async token => ({ uid: `synthetic-${token}` }) } });
      try {
        await app.listen(0, '127.0.0.1');
        const base = `http://127.0.0.1:${app.getHttpServer().address().port}/api/v1/progress/lessons`;
        async function read(token, status, query = '') {
          const response = await fetch(base + query, { headers: token ? { Authorization: `Bearer ${token}` } : {} });
          assert.equal(response.status, status);
          assert.equal(response.headers.get('cache-control'), 'no-store');
          return response.json();
        }
        assert.deepEqual(await read('progress-other', 200), expected);
        assert.deepEqual(await read('progress-student', 200), {
          data: { source: 'firestore_snapshot', sourceUpdatedAt: revision('123459'), lessons: [] },
        });
        assert.equal((await read('no-progress', 404)).error.code, 'progress_not_initialized');
        assert.equal((await read('missing', 404)).error.code, 'profile_not_initialized');
        assert.equal((await read('inactive', 403)).error.code, 'account_inactive');
        assert.equal((await read('', 401)).error.code, 'missing_token');
        assert.equal((await read('progress-student', 400, '?uid=synthetic-progress-other')).error.code, 'bad_request');
      } finally {
        await app.close();
      }
    });
    assert.deepEqual((await pool.query('SELECT * FROM app_users ORDER BY id')).rows, accounts);
  } finally {
    try {
      await pool.end();
      await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    } finally {
      await admin.end();
    }
  }
});

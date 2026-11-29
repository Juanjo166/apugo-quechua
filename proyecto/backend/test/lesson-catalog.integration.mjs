import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { Pool } from 'pg';
import { migrate } from '../dist/infrastructure/migrations.js';
import { createApp } from '../dist/app.js';

const catalog = JSON.parse(await readFile(new URL('./fixtures/lesson-catalog.json', import.meta.url), 'utf8'));
const migrations = ['001_create_app_users.sql', '002_create_course_lessons.sql', '003_create_lesson_progress.sql',
  '004_create_lesson_completion_trial.sql', '005_create_activity_rewards.sql', '006_index_trial_leaderboard.sql',
  '007_create_teaching_pilot_administration.sql', '008_create_teaching_pilot_content.sql',
  '009_create_teaching_pilot_evaluations.sql', '010_enable_row_level_security.sql', '011_teaching_classes.sql'];

async function withTestSchema(run) {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  let pool;
  let created = false;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    created = true;
    pool = new Pool({ connectionString, options: `-c search_path=${schema}`,
      max: 2, connectionTimeoutMillis: 3000 });
    await run(pool, schema);
  } finally {
    try {
      await pool?.end();
      if (created) await admin.query(`DROP SCHEMA "${schema}" CASCADE`);
    } finally {
      await admin.end();
    }
  }
}

async function assertCatalog(pool) {
  const { rows } = await pool.query('SELECT id, unit, title, subtitle FROM course_lessons ORDER BY id');
  assert.equal(rows.length, 30);
  assert.deepEqual(rows, catalog);
}

test('catalogo desde cero: paridad de los 30 metadatos, reejecucion y restricciones', async () => {
  await withTestSchema(async pool => {
    assert.deepEqual(await migrate(pool), migrations);
    await assertCatalog(pool);
    assert.equal((await pool.query('SELECT count(*)::int AS total FROM lesson_progress_snapshots')).rows[0].total, 0);
    assert.equal((await pool.query('SELECT count(*)::int AS total FROM lesson_progress_entries')).rows[0].total, 0);
    assert.deepEqual(await migrate(pool), []);
    await assertCatalog(pool);
    const insert = 'INSERT INTO course_lessons (id, unit, title, subtitle) VALUES ($1,$2,$3,$4)';
    await assert.rejects(pool.query(insert, [1, 1, 'Duplicada', 'Prueba']), { code: '23505' });
    await assert.rejects(pool.query(insert, [31, 4, 'Fuera del curso', 'Prueba']), { code: '23514' });
    await assert.rejects(pool.query('UPDATE course_lessons SET unit=2 WHERE id=1'), { code: '23514' });
    await assert.rejects(pool.query('UPDATE course_lessons SET title=$1 WHERE id=1', [' \t']), { code: '23514' });
    await assert.rejects(pool.query('UPDATE course_lessons SET subtitle=$1 WHERE id=1', ['']), { code: '23514' });
    await assert.rejects(pool.query('UPDATE course_lessons SET subtitle=NULL WHERE id=1'), { code: '23502' });
    assert.equal((await pool.query('SELECT count(*)::int AS total FROM app_users')).rows[0].total, 0);
    await assertCatalog(pool);
  });
});

async function seedMigrationHistory(pool, names) {
  await pool.query(`CREATE TABLE schema_migrations (
    name TEXT PRIMARY KEY, checksum TEXT NOT NULL, applied_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
  )`);
  for (const name of names) {
    const sql = await readFile(new URL(`../migrations/${name}`, import.meta.url), 'utf8');
    await pool.query(sql);
    const checksum = createHash('sha256').update(sql.replace(/\r\n/g, '\n')).digest('hex');
    await pool.query('INSERT INTO schema_migrations (name, checksum) VALUES ($1,$2)', [name, checksum]);
  }
}

test('catalogo sobre historial 001 conserva la cuenta existente sin cambios', async () => {
  await withTestSchema(async pool => {
    await seedMigrationHistory(pool, migrations.slice(0, 1));
    await pool.query("INSERT INTO app_users (id, firebase_uid, role, status) VALUES ($1,$2,'teacher','inactive')",
      [randomUUID(), 'catalog-synthetic']);
    const before = (await pool.query('SELECT * FROM app_users')).rows;
    assert.deepEqual(await migrate(pool), migrations.slice(1));
    await assertCatalog(pool);
    assert.deepEqual((await pool.query('SELECT * FROM app_users')).rows, before);
    assert.deepEqual(await migrate(pool), []);
  });
});

test('progreso sobre historial 001/002 conserva datos y aplica restricciones', async () => {
  await withTestSchema(async pool => {
    await seedMigrationHistory(pool, migrations.slice(0, 2));
    const user = randomUUID();
    const other = randomUUID();
    await pool.query('INSERT INTO app_users (id, firebase_uid) VALUES ($1,$2), ($3,$4)',
      [user, 'progress-synthetic', other, 'progress-other']);
    const accounts = (await pool.query('SELECT * FROM app_users ORDER BY id')).rows;
    assert.deepEqual(await migrate(pool), migrations.slice(2));
    assert.deepEqual(await migrate(pool), []);
    await assertCatalog(pool);
    assert.deepEqual((await pool.query('SELECT * FROM app_users ORDER BY id')).rows, accounts);

    const snapshot = 'INSERT INTO lesson_progress_snapshots (user_id, source_updated_at) VALUES ($1,$2)';
    const revision = '2026-01-01T00:00:00.123456Z';
    await assert.rejects(pool.query(snapshot, [randomUUID(), revision]), { code: '23503' });
    await assert.rejects(pool.query(snapshot, [user, 'infinity']), { code: '23514' });
    await pool.query(snapshot, [user, revision]);
    await assert.rejects(pool.query(snapshot, [user, revision]), { code: '23505' });
    const { rows: [header] } = await pool.query(`SELECT source_updated_at = $1::timestamptz AS exact,
      imported_at IS NOT NULL AS imported FROM lesson_progress_snapshots WHERE user_id=$2`, [revision, user]);
    assert.deepEqual(header, { exact: true, imported: true });

    const entry = `INSERT INTO lesson_progress_entries
      (user_id, lesson_id, is_completed, best_score, times_completed, progress_percent, last_completed_at, is_perfect)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`;
    await assert.rejects(pool.query(entry, [other, 1, false, 0, 0, 0, null, false]), { code: '23503' });
    await assert.rejects(pool.query(entry, [user, 98, false, 0, 0, 0, null, false]), { code: '23503' });
    for (const progress of [-0.01, 1.01, 'NaN', 'Infinity', '-Infinity']) {
      await assert.rejects(pool.query(entry, [user, 1, false, 0, 0, progress, null, false]), { code: '23514' });
    }
    await assert.rejects(pool.query(entry, [user, 1, false, -1, 0, 0, null, false]), { code: '23514' });
    await assert.rejects(pool.query(entry, [user, 1, false, 0, -1, 0, null, false]), { code: '23514' });
    await assert.rejects(pool.query(entry, [user, 1, false, 0, 0, 0, 'infinity', false]), { code: '23514' });
    await pool.query(entry, [user, 1, false, 0, 0, 0, null, false]);
    await pool.query(entry, [user, 2, true, 100, 1, 1, revision, true]);
    await assert.rejects(pool.query(entry, [user, 1, true, 100, 1, 1, revision, true]), { code: '23505' });
    assert.deepEqual((await pool.query(`SELECT lesson_id, progress_percent, last_completed_at IS NULL AS pending
      FROM lesson_progress_entries WHERE user_id=$1 ORDER BY lesson_id`, [user])).rows, [
      { lesson_id: 1, progress_percent: 0, pending: true },
      { lesson_id: 2, progress_percent: 1, pending: false },
    ]);
  });
});

const catalogPath = '/api/v1/catalog/lessons';
const allowedOrigin = 'http://localhost:8080';
const appConfig = databaseUrl => ({
  port: 3000, databaseUrl, firebaseProjectId: 'apugo-test', allowedOrigins: [allowedOrigin],
});

async function withApi(config, run, overrides) {
  const app = await createApp(config, undefined, overrides);
  try {
    await app.listen(0, '127.0.0.1');
    await run(`http://127.0.0.1:${app.getHttpServer().address().port}`);
  } finally {
    await app.close();
  }
}

async function assertError(response, status, code) {
  assert.equal(response.status, status);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  const body = await response.json();
  assert.equal(body.error.code, code);
  assert.match(body.error.requestId, /^[0-9a-f-]{36}$/);
  assert.equal(response.headers.get('x-request-id'), body.error.requestId);
  assert.deepEqual(Object.keys(body.error).sort(), ['code', 'message', 'requestId']);
}

test('catalogo HTTP publico con PostgreSQL real, paridad, CORS y rechazo de un catalogo parcial', async () => {
  await withTestSchema(async (pool, schema) => {
    const url = new URL(process.env.TEST_DATABASE_URL);
    url.searchParams.set('options', `-c search_path=${schema}`);
    let clock = 0;
    await withApi(appConfig(url.href), async base => {
      const endpoint = base + catalogPath;
      await assertError(await fetch(endpoint), 503, 'catalog_unavailable');
      await migrate(pool);
      const response = await fetch(endpoint, { headers: { Origin: allowedOrigin } });
      assert.equal(response.status, 200);
      assert.equal(response.headers.get('cache-control'), 'no-store');
      assert.equal(response.headers.get('x-catalog-cache'), 'MISS');
      assert.equal(response.headers.get('access-control-allow-origin'), allowedOrigin);
      assert.deepEqual(await response.json(), { data: catalog });
      const denied = await fetch(endpoint, { headers: { Origin: 'https://other.example' } });
      assert.equal(denied.headers.get('access-control-allow-origin'), null);
      await denied.body.cancel();
      const preflight = await fetch(endpoint, { method: 'OPTIONS', headers: {
        Origin: allowedOrigin, 'Access-Control-Request-Method': 'GET',
      } });
      assert.equal(preflight.status, 204);
      assert.equal(preflight.headers.get('access-control-allow-origin'), allowedOrigin);
      await assertError(await fetch(endpoint + '?unit=1'), 400, 'bad_request');
      await assertError(await fetch(base + '/api/v1/me'), 401, 'missing_token');
      await pool.query('DELETE FROM course_lessons WHERE id=30');
      const cached = await fetch(endpoint);
      assert.equal(cached.status, 200);
      assert.equal(cached.headers.get('x-catalog-cache'), 'HIT');
      assert.deepEqual(await cached.json(), { data: catalog });
      clock += 60_000;
      await assertError(await fetch(endpoint), 503, 'catalog_unavailable');
      assert.equal((await pool.query('SELECT count(*)::int AS total FROM app_users')).rows[0].total, 0);
    }, { catalogCacheClock: () => clock });
  });
});

test('catalogo HTTP diferencia PostgreSQL caido de catalogo parcial', async () => {
  await withApi(appConfig('postgresql://synthetic:synthetic@127.0.0.1:1/unavailable'), async base => {
    await assertError(await fetch(base + catalogPath), 503, 'database_unavailable');
    const live = await fetch(base + '/health/live');
    assert.equal(live.status, 200);
    await live.body.cancel();
  });
});

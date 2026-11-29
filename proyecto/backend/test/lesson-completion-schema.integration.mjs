import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { Pool } from 'pg';
import { migrate } from '../dist/infrastructure/migrations.js';
import { syntheticLessonExercises } from '../dist/modules/lesson-completion/infrastructure/synthetic-lesson-exercises.js';
import { ImportLessonProgress } from '../dist/modules/progress/application/import-lesson-progress.js';
import { PostgresLessonProgressImportStore } from '../dist/modules/progress/infrastructure/postgres-lesson-progress-import.store.js';

const baseline = JSON.parse(await readFile(new URL('./fixtures/lesson-completion-baseline.v1.json', import.meta.url), 'utf8'));
const history = JSON.parse(await readFile(new URL('./fixtures/lesson-progress.v1.json', import.meta.url), 'utf8'));
const previous = ['001_create_app_users.sql', '002_create_course_lessons.sql', '003_create_lesson_progress.sql'];
const migration = '004_create_lesson_completion_trial.sql';

async function seedTrial(pool, fixture) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
    const { rows: [account] } = await client.query(`INSERT INTO lesson_completion_accounts
      (user_id, source_updated_at, total_xp, weekly_xp, weekly_xp_week, crowns, streak, perfect_lessons, last_activity_at)
      SELECT u.id, s.source_updated_at, $3, $4, $5, $6, $7, $8, $9
      FROM app_users u JOIN lesson_progress_snapshots s ON s.user_id = u.id
      WHERE u.firebase_uid = $1 AND u.status = 'active' AND s.source_updated_at = $2
      RETURNING user_id`, [fixture.firebaseUid, fixture.sourceUpdatedAt, fixture.totalXp, fixture.weeklyXp,
      fixture.weeklyXpWeek, fixture.crowns, fixture.streak, fixture.perfectLessons, fixture.lastActivityAt]);
    assert.ok(account, 'El saldo y el historial deben compartir la revision de origen.');
    await client.query(`INSERT INTO lesson_completion_progress
      (user_id, lesson_id, is_completed, best_score, times_completed, progress_percent, last_completed_at, is_perfect)
      SELECT user_id, lesson_id, is_completed, best_score, times_completed, progress_percent, last_completed_at, is_perfect
      FROM lesson_progress_entries WHERE user_id = $1`, [account.user_id]);
    await client.query('COMMIT');
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

test('esquema de finalizacion de lecciones en PostgreSQL aislado', async t => {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString, options: `-c search_path=${schema}`, max: 2, connectionTimeoutMillis: 3000 });
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await pool.query(`CREATE TABLE schema_migrations (
      name TEXT PRIMARY KEY, checksum TEXT NOT NULL, applied_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
    )`);
    for (const name of previous) {
      const sql = await readFile(new URL(`../migrations/${name}`, import.meta.url), 'utf8');
      await pool.query(sql);
      const checksum = createHash('sha256').update(sql.replace(/\r\n/g, '\n')).digest('hex');
      await pool.query('INSERT INTO schema_migrations (name, checksum) VALUES ($1,$2)', [name, checksum]);
    }
    const owner = randomUUID();
    const other = randomUUID();
    await pool.query('INSERT INTO app_users (id, firebase_uid) VALUES ($1,$2), ($3,$4)',
      [owner, history.firebaseUid, other, 'synthetic-not-enrolled']);
    const importer = new ImportLessonProgress(new PostgresLessonProgressImportStore(pool));
    assert.equal((await importer.execute(history)).outcome, 'applied');
    const oldState = async () => (await pool.query(`SELECT
      (SELECT jsonb_agg(u ORDER BY id) FROM app_users u) AS accounts,
      (SELECT jsonb_agg(c ORDER BY id) FROM course_lessons c) AS catalog,
      (SELECT jsonb_agg(s ORDER BY user_id) FROM lesson_progress_snapshots s) AS snapshots,
      (SELECT jsonb_agg(p ORDER BY user_id, lesson_id) FROM lesson_progress_entries p) AS entries`)).rows[0];
    const original = await oldState();

    await t.test('actualiza desde 003 y no inscribe usuarios ni altera el historial', async () => {
      assert.deepEqual(await migrate(pool), [migration, '005_create_activity_rewards.sql', '006_index_trial_leaderboard.sql',
        '007_create_teaching_pilot_administration.sql', '008_create_teaching_pilot_content.sql',
        '009_create_teaching_pilot_evaluations.sql', '010_enable_row_level_security.sql', '011_teaching_classes.sql']);
      assert.deepEqual(await migrate(pool), []);
      assert.deepEqual(await oldState(), original);
      assert.equal((await pool.query('SELECT count(*)::int AS total FROM lesson_completion_accounts')).rows[0].total, 0);
    });

    await t.test('reconcilia saldos e historial sinteticos sin volver a sembrar la cuenta', async () => {
      await assert.rejects(seedTrial(pool, { ...baseline, sourceUpdatedAt: '2026-11-11T12:00:00.123457Z' }), /revision de origen/);
      await assert.rejects(seedTrial(pool, { ...baseline, weeklyXp: '4000' }), { code: '23514' });
      await assert.rejects(seedTrial(pool, { ...baseline, weeklyXpWeek: '2026-11-10' }), { code: '23514' });
      await seedTrial(pool, baseline);
      await assert.rejects(seedTrial(pool, { ...baseline, totalXp: '5000' }), { code: '23505' });
      const { rows } = await pool.query(`SELECT user_id, source_updated_at = $2::timestamptz AS same_revision,
        total_xp, weekly_xp, weekly_xp_week::text, crowns, streak, perfect_lessons,
        last_activity_at = $3::timestamptz AS same_activity FROM lesson_completion_accounts WHERE user_id = $1`,
      [owner, baseline.sourceUpdatedAt, baseline.lastActivityAt]);
      assert.deepEqual(rows, [{ user_id: owner, same_revision: true, total_xp: baseline.totalXp,
        weekly_xp: baseline.weeklyXp, weekly_xp_week: baseline.weeklyXpWeek, crowns: baseline.crowns,
        streak: baseline.streak, perfect_lessons: baseline.perfectLessons, same_activity: true }]);
      const { rows: [saved] } = await pool.query(`SELECT jsonb_agg(p ORDER BY user_id, lesson_id) AS entries
        FROM lesson_completion_progress p`);
      assert.deepEqual(saved.entries, original.entries);
    });

    await t.test('exige cuenta inscrita, leccion valida y un solo recibo por intento', async () => {
      const attempt = `INSERT INTO lesson_completion_attempts (id, user_id, lesson_id, exercise_version, policy_version, started_at, expires_at)
        VALUES ($1,$2,$3,$4,$5,$6,$7)`;
      const id = randomUUID();
      const started = '2026-11-11T13:00:00Z';
      const expires = '2026-11-11T13:30:00Z';
      const versions = [syntheticLessonExercises.version, syntheticLessonExercises.policyVersion];
      await assert.rejects(pool.query(attempt, [id, other, 1, ...versions, started, expires]), { code: '23503' });
      await assert.rejects(pool.query(attempt, [id, owner, 98, ...versions, started, expires]), { code: '23503' });
      await assert.rejects(pool.query(attempt, [id, owner, 1, ...versions, started, started]), { code: '23514' });
      await pool.query(attempt, [id, owner, 1, ...versions, started, expires]);
      const receipt = `INSERT INTO lesson_completion_receipts
        (attempt_id, answers_hash, confirmed_at, score, xp_earned, first_completion, attempt_is_perfect,
          best_score, times_completed, progress_is_perfect) VALUES ($1,$2,$3,60,$4,false,true,120,3,true)`;
      const hash = createHash('sha256').update('synthetic-receipt').digest();
      await assert.rejects(pool.query(receipt, [randomUUID(), hash, started, 20]), { code: '23503' });
      await assert.rejects(pool.query(receipt, [id, Buffer.alloc(31), started, 20]), { code: '23514' });
      await assert.rejects(pool.query(receipt, [id, hash, started, 61]), { code: '23514' });
      await pool.query(receipt, [id, hash, started, 20]);
      await assert.rejects(pool.query(receipt, [id, hash, started, 20]), { code: '23505' });
      assert.deepEqual(await oldState(), original);
    });
  } finally {
    try {
      await pool.end();
      await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    } finally {
      await admin.end();
    }
  }
});

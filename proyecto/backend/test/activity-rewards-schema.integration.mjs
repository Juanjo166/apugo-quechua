import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { Pool } from 'pg';
import { migrate } from '../dist/infrastructure/migrations.js';

const baseline = JSON.parse(await readFile(new URL('./fixtures/activity-reward-baseline.v1.json', import.meta.url), 'utf8'));
const previous = ['001_create_app_users.sql', '002_create_course_lessons.sql', '003_create_lesson_progress.sql',
  '004_create_lesson_completion_trial.sql'];

test('migracion 005 conserva recibos anteriores y reconcilia el estado sintetico', async () => {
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
    const user = randomUUID();
    const oldAttempt = randomUUID();
    const hash = createHash('sha256').update('synthetic-receipt').digest();
    await pool.query("INSERT INTO app_users (id, firebase_uid) VALUES ($1,'synthetic-shared-xp')", [user]);
    await pool.query(`INSERT INTO lesson_completion_accounts VALUES ($1,$2,400,230,'2026-11-09',1,2,0,'2026-11-11T11:00:00Z')`,
      [user, baseline.sourceUpdatedAt]);
    await pool.query(`INSERT INTO lesson_completion_attempts VALUES
      ($1,$2,1,'synthetic-lesson-1-v1','v1','2026-11-11T10:59:00Z','2026-11-11T11:29:00Z')`, [oldAttempt, user]);
    await pool.query(`INSERT INTO lesson_completion_receipts VALUES ($1,$2,'2026-11-11T11:00:00Z',40,40,true,false,40,1,false)`,
      [oldAttempt, hash]);
    const oldState = async () => (await pool.query(`SELECT (SELECT to_jsonb(a) FROM lesson_completion_accounts a WHERE user_id=$1) AS balance,
      (SELECT to_jsonb(r) FROM lesson_completion_receipts r WHERE attempt_id=$2) AS receipt`, [user, oldAttempt])).rows[0];
    const before = await oldState();
    assert.deepEqual(await migrate(pool), ['005_create_activity_rewards.sql', '006_index_trial_leaderboard.sql',
      '007_create_teaching_pilot_administration.sql', '008_create_teaching_pilot_content.sql',
      '009_create_teaching_pilot_evaluations.sql', '010_enable_row_level_security.sql', '011_teaching_classes.sql']);
    assert.deepEqual(await migrate(pool), []);

    const seed = revision => pool.query(`WITH seeded AS (
      INSERT INTO practice_reward_state (user_id, practice_day, xp_used, sessions_completed)
      SELECT user_id, $3, $4, $5 FROM lesson_completion_accounts WHERE user_id=$1 AND source_updated_at=$2
      RETURNING user_id
    ) INSERT INTO dialogue_first_completions (user_id, dialogue_id, first_completed_at)
      SELECT user_id, $6, $7 FROM seeded`, [user, revision, baseline.practiceDay, baseline.practiceXpUsed,
      baseline.practiceSessions, baseline.dialogueId, baseline.dialogueFirstCompletedAt]);
    assert.equal((await seed('2026-11-11T12:00:00.123457Z')).rowCount, 0);
    assert.equal((await seed(baseline.sourceUpdatedAt)).rowCount, 1);
    await assert.rejects(seed(baseline.sourceUpdatedAt), { code: '23505' });
    await assert.rejects(pool.query('UPDATE practice_reward_state SET xp_used=201 WHERE user_id=$1', [user]), { code: '23514' });
    assert.deepEqual((await pool.query(`SELECT practice_day::text, xp_used, sessions_completed,
      first_completed_at=$2::timestamptz AS same_date FROM practice_reward_state JOIN dialogue_first_completions USING (user_id)
      WHERE user_id=$1`, [user, baseline.dialogueFirstCompletedAt])).rows, [{ practice_day: baseline.practiceDay,
      xp_used: baseline.practiceXpUsed, sessions_completed: baseline.practiceSessions, same_date: true }]);
    assert.equal((await pool.query('SELECT count(*)::int AS total FROM activity_reward_receipts')).rows[0].total, 0);

    const attempt = `INSERT INTO activity_reward_attempts
      (id,user_id,kind,practice_mode,content_version,policy_version,started_at,play_ends_at,expires_at)
      VALUES ($1,$2,'practice',$3,'synthetic-timed-v1','v1','2026-11-11T13:00:00Z',$4,'2026-11-11T13:30:00Z')`;
    const timed = randomUUID();
    const review = randomUUID();
    await assert.rejects(pool.query(attempt, [timed, user, 'timed', '2026-11-11T13:00:59Z']), { code: '23514' });
    await pool.query(attempt, [timed, user, 'timed', '2026-11-11T13:01:00Z']);
    await pool.query(attempt, [review, user, 'review', null]);
    const event = `INSERT INTO timed_practice_answers (attempt_id,sequence,exercise_id,option_id,accepted_at)
      VALUES ($1,$2,'choice-1','a','2026-11-11T13:00:30Z')`;
    await assert.rejects(pool.query(event, [review, 1]), { code: '23503' });
    await assert.rejects(pool.query(event, [timed, 129]), { code: '23514' });
    await pool.query(event, [timed, 1]);
    await assert.rejects(pool.query(event, [timed, 1]), { code: '23505' });
    const receipt = `INSERT INTO activity_reward_receipts (attempt_id,kind,answers_hash,confirmed_at,score,xp_earned,remaining_today)
      VALUES ($1,$2,$3,'2026-11-11T13:01:00Z',10,10,$4)`;
    await assert.rejects(pool.query(receipt, [timed, 'practice', hash, null]), { code: '23514' });
    await pool.query(receipt, [timed, 'practice', hash, 0]);
    await assert.rejects(pool.query(receipt, [timed, 'practice', hash, 0]), { code: '23505' });
    assert.deepEqual(await oldState(), before);
  } finally {
    try {
      await pool.end();
      await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    } finally {
      await admin.end();
    }
  }
});

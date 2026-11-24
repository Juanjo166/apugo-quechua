import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';

const practices = '/api/v1/practice-attempts';
const dialogues = '/api/v1/dialogues/1/attempts';
const finish = (attempt, kind = 'practice') => `/api/v1/${kind}-attempts/${attempt.attemptId}/complete`;
const answers = [{ exerciseId: 'choice-1', optionId: 'a' }, { exerciseId: 'choice-2', optionId: 'b' }];
const lessonAnswers = [{ exerciseId: 'item-1', optionId: 'a' }, { exerciseId: 'item-2', optionId: 'b' }, { exerciseId: 'item-3', optionId: 'c' }];

test('API de recompensas en PostgreSQL aislado: tope, reenvios, contrarreloj y rollback', async t => {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString, options: `-c search_path=${schema}`, max: 3 });
  let app;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    const owner = randomUUID();
    const other = randomUUID();
    await pool.query("INSERT INTO app_users (id,firebase_uid) VALUES ($1,'synthetic-owner'),($2,'synthetic-other')", [owner, other]);
    await pool.query(`INSERT INTO lesson_completion_accounts (user_id,source_updated_at,total_xp,weekly_xp,weekly_xp_week,crowns,streak,perfect_lessons)
      VALUES ($1,'2026-11-11T10:00:00Z',400,230,'2026-11-09',0,0,0),($2,'2026-11-11T10:00:00Z',0,0,'2026-11-09',0,0,0)`, [owner, other]);
    await pool.query("INSERT INTO practice_reward_state VALUES ($1,'2026-11-11',190,4)", [owner]);
    const url = new URL(connectionString);
    url.searchParams.set('options', `-c search_path=${schema}`);
    let now = new Date('2026-11-11T12:00:00Z');
    const config = { port: 3000, databaseUrl: url.href, firebaseProjectId: 'demo-apugo', allowedOrigins: [] };
    const overrides = { verifier: { verify: async token => ({ uid: `synthetic-${token}` }) }, lessonTrialClock: () => now };
    const listen = async enabled => {
      app = await createApp({ ...config, lessonCompletionTrial: enabled }, undefined, overrides);
      await app.listen(0, '127.0.0.1');
      return `http://127.0.0.1:${app.getHttpServer().address().port}`;
    };
    let base = await listen(false);
    async function post(path, status, body, token = 'owner', code) {
      const res = await fetch(base + path, { method: 'POST', headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...(body === undefined ? {} : { 'Content-Type': 'application/json' }) }, body: body === undefined ? undefined : JSON.stringify(body) });
      assert.equal(res.status, status, path);
      assert.equal(res.headers.get('cache-control'), 'no-store');
      const value = await res.json();
      if (code) assert.equal(value.error.code, code);
      return value.data;
    }
    const state = async () => (await pool.query(`SELECT total_xp,weekly_xp,crowns,streak,last_activity_at,practice_day::text,xp_used,sessions_completed,
      (SELECT count(*)::int FROM activity_reward_receipts r JOIN activity_reward_attempts a ON a.id=r.attempt_id WHERE a.user_id=$1) AS receipts
      FROM lesson_completion_accounts JOIN practice_reward_state USING (user_id) WHERE user_id=$1`, [owner])).rows[0];

    await t.test('desactivada por defecto y sin puntajes ni selectores enviados por el cliente', async () => {
      await post(practices, 404, { mode: 'review' }, 'owner', 'not_found');
      await app.close();
      app = undefined;
      base = await listen(true);
      await post(practices, 401, { mode: 'review' }, '', 'missing_token');
      await post(practices, 400, { mode: 'review', xp: 100 }, 'owner', 'bad_request');
      await post(`${practices}?uid=other`, 400, { mode: 'review' }, 'owner', 'bad_request');
      await post('/api/v1/dialogues/2/attempts', 404, undefined, 'owner', 'dialogue_not_found');
    });

    await t.test('la carrera por el tope y actividades mixtas conserva todos los abonos', async () => {
      const [review, mistakes, dialogue, lesson] = await Promise.all([post(practices, 201, { mode: 'review' }),
        post(practices, 201, { mode: 'mistakes' }), post(dialogues, 201), post('/api/v1/lessons/1/attempts', 201)]);
      assert.ok(review.exercises.every(exercise => !Object.hasOwn(exercise, 'correctOptionId')));
      await post(finish(review), 404, { answers }, 'other', 'attempt_not_found');
      await post(finish(dialogue), 404, { answers }, 'owner', 'attempt_not_found');
      const [a, b, d, l] = await Promise.all([post(finish(review), 200, { answers }), post(finish(mistakes), 200, { answers }),
        post(finish(dialogue, 'dialogue'), 200, { answers }), post(`/api/v1/lesson-attempts/${lesson.attemptId}/complete`, 200, { answers: lessonAnswers })]);
      assert.equal(a.xpEarned + b.xpEarned, 10);
      assert.equal(d.xpEarned, 25);
      assert.equal(l.xpEarned, 60);
      const saved = await state();
      assert.deepEqual([saved.total_xp, saved.weekly_xp, saved.crowns, saved.xp_used, saved.sessions_completed, saved.receipts],
        ['495', '325', 1, 200, 6, 3]);
      const replays = await Promise.all(Array.from({ length: 6 }, () => post(finish(review), 200, { answers })));
      for (const replay of replays) assert.deepEqual(replay, a);
      await post(finish(review), 409, { answers: [{ ...answers[0], optionId: 'b' }, answers[1]] }, 'owner', 'attempt_conflict');
      assert.deepEqual(await state(), saved);
      const repeated = await post(dialogues, 201);
      const repeat = await post(finish(repeated, 'dialogue'), 200, { answers });
      assert.deepEqual([repeat.xpEarned, repeat.firstCompletion, repeat.firstCompletedAt], [8, false, d.firstCompletedAt]);
    });

    await t.test('contrarreloj guarda acuses, cierra en el segundo 60 y no acepta lotes', async () => {
      const timed = await post(practices, 201, { mode: 'timed' });
      const events = `${practices}/${timed.attemptId}/answers`;
      await post(events, 400, { ...answers[1], sequence: 2 }, 'owner', 'bad_request');
      const ack = await post(events, 200, { ...answers[0], sequence: 1 });
      await post(events, 409, { ...answers[0], optionId: 'b', sequence: 1 }, 'owner', 'attempt_conflict');
      await post(finish(timed), 409, undefined, 'owner', 'attempt_in_progress');
      now = new Date(timed.playEndsAt);
      await post(events, 409, { ...answers[1], sequence: 2 }, 'owner', 'timed_window_closed');
      await post(finish(timed), 400, { answers }, 'owner', 'bad_request');
      const receipt = await post(finish(timed), 200);
      assert.deepEqual([receipt.score, receipt.xpEarned, receipt.remainingToday], [10, 0, 0]);
      assert.equal((await state()).sessions_completed, 7);
      now = new Date(timed.expiresAt);
      assert.deepEqual(await post(events, 200, { ...answers[0], sequence: 1 }), ack);
      assert.deepEqual(await post(finish(timed), 200), receipt);
      await post(events, 410, { ...answers[1], sequence: 2 }, 'owner', 'attempt_expired');
    });

    await t.test('reinicia el cupo en Lima, no cuenta puntaje cero y revierte un fallo de recibo', async () => {
      now = new Date('2026-11-12T05:00:00Z');
      const zero = await post(practices, 201, { mode: 'review' });
      const beforeZero = await state();
      const noXp = await post(finish(zero), 200, { answers: [{ ...answers[0], optionId: 'b' }, { ...answers[1], optionId: 'a' }] });
      assert.deepEqual([noXp.score, noXp.remainingToday], [0, 200]);
      const before = await state();
      assert.deepEqual(before, { ...beforeZero, receipts: beforeZero.receipts + 1 });
      const fresh = await post(practices, 201, { mode: 'review' });
      await pool.query(`CREATE FUNCTION fail_activity_receipt() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN RAISE EXCEPTION 'synthetic receipt failure'; END $$;
        CREATE TRIGGER fail_activity_receipt BEFORE INSERT ON activity_reward_receipts FOR EACH ROW EXECUTE FUNCTION fail_activity_receipt()`);
      await post(finish(fresh), 500, { answers }, 'owner', 'internal_error');
      assert.deepEqual(await state(), before);
      await pool.query('DROP TRIGGER fail_activity_receipt ON activity_reward_receipts');
      assert.equal((await post(finish(fresh), 200, { answers })).xpEarned, 30);
      const saved = await state();
      assert.deepEqual([saved.total_xp, saved.practice_day, saved.xp_used, saved.sessions_completed], ['533', '2026-11-12', 30, 8]);
      assert.equal((await pool.query('SELECT count(*)::int AS total FROM lesson_completion_progress')).rows[0].total, 1);
      assert.equal((await pool.query('SELECT total_xp FROM lesson_completion_accounts WHERE user_id=$1', [other])).rows[0].total_xp, '0');
    });
  } finally {
    try {
      await app?.close();
      await pool.end();
      await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    } finally {
      await admin.end();
    }
  }
});

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';

const week = '2026-11-09';
const nextWeek = '2026-11-16';
const options = [{ exerciseId: 'choice-1', optionId: 'a' }, { exerciseId: 'choice-2', optionId: 'b' }];
const lessonOptions = [{ exerciseId: 'item-1', optionId: 'a' }, { exerciseId: 'item-2', optionId: 'b' }, { exerciseId: 'item-3', optionId: 'c' }];
const initial = {
  owner: { total: 400n, weekly: 230n, rankingId: '50000000-0000-4000-8000-000000000001' },
  peer: { total: 500n, weekly: 10n, rankingId: '50000000-0000-4000-8000-000000000002' },
};

test('ensayo mixto: saldo inicial mas recibos coincide con PostgreSQL y con ambos rankings', async () => {
  assert.ok(process.env.TEST_DATABASE_URL, 'Configura TEST_DATABASE_URL local.');
  const databaseUrl = new URL(process.env.TEST_DATABASE_URL);
  assert.equal(databaseUrl.hostname, '127.0.0.1');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString: databaseUrl.href, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString: databaseUrl.href, options: `-c search_path=${schema}`, max: 2 });
  let app;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    const ids = {};
    for (const [token, profile] of Object.entries(initial)) {
      const id = randomUUID();
      ids[token] = id;
      await pool.query('INSERT INTO app_users (id,firebase_uid) VALUES ($1,$2)', [id, `synthetic-rehearsal-${token}`]);
      await pool.query(`INSERT INTO lesson_completion_accounts
        (user_id,source_updated_at,total_xp,weekly_xp,weekly_xp_week,crowns,streak,perfect_lessons)
        VALUES ($1,'2026-11-15T18:00:00Z',$2,$3,$4,0,0,0)`, [id, profile.total, profile.weekly, week]);
      await pool.query('INSERT INTO trial_ranking_profiles VALUES ($1,$2,$3)', [id, profile.rankingId, `Alias ${token}`]);
    }
    await pool.query("INSERT INTO practice_reward_state VALUES ($1,'2026-11-15',190,4)", [ids.owner]);

    databaseUrl.searchParams.set('options', `-c search_path=${schema}`);
    let now = new Date('2026-11-16T04:56:00Z');
    app = await createApp({ port: 3000, databaseUrl: databaseUrl.href, firebaseProjectId: 'demo-apugo',
      allowedOrigins: [], lessonCompletionTrial: true }, undefined, {
      verifier: { verify: async token => ({ uid: `synthetic-rehearsal-${token}` }) }, lessonTrialClock: () => now,
    });
    await app.listen(0, '127.0.0.1');
    const base = `http://127.0.0.1:${app.getHttpServer().address().port}/api/v1`;
    async function call(token, path, status, body, method = 'POST') {
      const res = await fetch(base + path, { method, redirect: 'error', signal: AbortSignal.timeout(5000),
        headers: { Authorization: `Bearer ${token}`, ...(body ? { 'Content-Type': 'application/json' } : {}) },
        body: body ? JSON.stringify(body) : undefined });
      assert.equal(res.status, status, path);
      assert.equal(res.headers.get('cache-control'), 'no-store');
      return (await res.json()).data;
    }
    const startPractice = (token, mode) => call(token, '/practice-attempts', 201, { mode });
    const finish = (token, group, attempt, body) => call(token, `/${group}-attempts/${attempt.attemptId}/complete`, 200, body);
    const rank = period => call('owner', `/leaderboard?period=${period}`, 200, undefined, 'GET');
    const xpFor = (ranking, id) => ranking.entries.find(row => row.rankingId === id)?.xp;
    const received = [];
    function remember(token, kind, receipt, period) {
      received.push({ user_id: ids[token], kind, attempt_id: receipt.attemptId, xp_earned: receipt.xpEarned, week_start: period });
    }

    const [lesson, review, mistakes, dialogue, timed] = await Promise.all([
      call('owner', '/lessons/1/attempts', 201), startPractice('owner', 'review'), startPractice('owner', 'mistakes'),
      call('owner', '/dialogues/1/attempts', 201), startPractice('peer', 'timed'),
    ]);
    await call('peer', `/practice-attempts/${timed.attemptId}/answers`, 200, { ...options[0], sequence: 1 });
    const [l, a, b, d] = await Promise.all([finish('owner', 'lesson', lesson, { answers: lessonOptions }),
      finish('owner', 'practice', review, { answers: options }), finish('owner', 'practice', mistakes, { answers: options }),
      finish('owner', 'dialogue', dialogue, { answers: options })]);
    assert.deepEqual([l.xpEarned, a.xpEarned + b.xpEarned, d.xpEarned], [60, 10, 25]);
    for (const [kind, receipt] of [['lesson', l], ['practice', a], ['practice', b], ['dialogue', d]]) remember('owner', kind, receipt, week);
    now = new Date(timed.playEndsAt);
    const timeReceipt = await finish('peer', 'practice', timed);
    assert.equal(timeReceipt.xpEarned, 10);
    remember('peer', 'practice', timeReceipt, week);

    const beforeRollover = await rank('weekly');
    assert.equal(beforeRollover.weekStart, week);
    assert.deepEqual(beforeRollover.entries.map(row => [row.rankingId, row.xp]), [[initial.owner.rankingId, '325'], [initial.peer.rankingId, '20']]);
    now = new Date('2026-11-16T05:00:00Z');
    assert.deepEqual(await rank('weekly'), { period: 'weekly', weekStart: nextWeek, entries: [] });
    const [nextReview, nextDialogue] = await Promise.all([startPractice('owner', 'review'), call('owner', '/dialogues/1/attempts', 201)]);
    const [r, repeat] = await Promise.all([finish('owner', 'practice', nextReview, { answers: options }),
      finish('owner', 'dialogue', nextDialogue, { answers: options })]);
    assert.deepEqual([r.xpEarned, repeat.xpEarned, repeat.firstCompletedAt], [30, 8, d.firstCompletedAt]);
    remember('owner', 'practice', r, nextWeek);
    remember('owner', 'dialogue', repeat, nextWeek);
    assert.deepEqual(await finish('owner', 'practice', review, { answers: options }), a);
    assert.deepEqual(await finish('owner', 'lesson', lesson, { answers: lessonOptions }), l);
    assert.deepEqual(await finish('peer', 'practice', timed), timeReceipt);

    const { rows: persisted } = await pool.query(`WITH receipts AS (
      SELECT a.user_id, 'lesson'::text AS kind, r.attempt_id, r.xp_earned, r.confirmed_at
      FROM lesson_completion_receipts r JOIN lesson_completion_attempts a ON a.id=r.attempt_id
      UNION ALL
      SELECT a.user_id, r.kind, r.attempt_id, r.xp_earned, r.confirmed_at
      FROM activity_reward_receipts r JOIN activity_reward_attempts a ON a.id=r.attempt_id
    ) SELECT user_id, kind, attempt_id, xp_earned,
      (date_trunc('week', confirmed_at AT TIME ZONE 'America/Lima')::date)::text AS week_start FROM receipts`);
    const sort = rows => rows.sort((left, right) => left.attempt_id.localeCompare(right.attempt_id));
    assert.deepEqual(sort(persisted), sort(received));
    const [general, weekly] = await Promise.all([rank('all'), rank('weekly')]);
    for (const [token, profile] of Object.entries(initial)) {
      const own = persisted.filter(row => row.user_id === ids[token]);
      const delta = rows => rows.reduce((sum, row) => sum + BigInt(row.xp_earned), 0n);
      const latest = own.some(row => row.week_start === nextWeek) ? nextWeek : week;
      const expectedTotal = String(profile.total + delta(own));
      const expectedWeekly = String((latest === week ? profile.weekly : 0n) + delta(own.filter(row => row.week_start === latest)));
      const { rows: [stored] } = await pool.query(`SELECT total_xp,weekly_xp,weekly_xp_week::text
        FROM lesson_completion_accounts WHERE user_id=$1`, [ids[token]]);
      assert.deepEqual(stored, { total_xp: expectedTotal, weekly_xp: expectedWeekly, weekly_xp_week: latest });
      assert.equal(xpFor(general, profile.rankingId), expectedTotal);
      assert.equal(xpFor(weekly, profile.rankingId), latest === nextWeek ? expectedWeekly : undefined);
    }
    assert.equal(persisted.length, 7);
    assert.deepEqual(general.entries.map(row => row.xp), ['533', '510']);
    assert.deepEqual(weekly.entries.map(row => row.xp), ['38']);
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

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import Ajv from 'ajv';
import addFormats from 'ajv-formats';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';
import { leaderboardQueries } from '../dist/modules/leaderboard/infrastructure/postgres-leaderboard.repository.js';

const endpoint = '/api/v1/leaderboard';
const rankingId = n => `10000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const contract = JSON.parse(await readFile(new URL('../openapi.json', import.meta.url), 'utf8'));
const validLeaderboard = addFormats(new Ajv()).compile(contract.components.schemas.TrialLeaderboardData);

test('ranking privado en PostgreSQL: saldos confirmados, calendario y plan de consulta', async t => {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString, options: `-c search_path=${schema}`, max: 3 });
  let app;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    const fixtures = [
      ['viewer', 'active', '9007199254740993', 120, '2026-11-09', 2],
      ['peer', 'active', '9007199254740993', 120, '2026-11-09', 1],
      ['stale', 'active', '9007199254740994', 900, '2026-11-02', 3],
      ['zero', 'active', '99', 0, '2026-11-09', 4],
      ['inactive', 'inactive', '9007199254741993', 901, '2026-11-09', 5],
      ['hidden', 'active', '9007199254741993', 901, '2026-11-09', null],
    ];
    const ids = new Map();
    for (const [name, status, xp, weekly, week, rank] of fixtures) {
      const id = randomUUID();
      ids.set(name, id);
      await pool.query('INSERT INTO app_users (id,firebase_uid,status) VALUES ($1,$2,$3)', [id, `private-${name}`, status]);
      await pool.query(`INSERT INTO lesson_completion_accounts
        (user_id,source_updated_at,total_xp,weekly_xp,weekly_xp_week,crowns,streak,perfect_lessons)
        VALUES ($1,'2026-11-10T12:00:00Z',$2,$3,$4,0,2,0)`, [id, xp, weekly, week]);
      if (rank !== null) await pool.query('INSERT INTO trial_ranking_profiles VALUES ($1,$2,$3)', [id, rankingId(rank), `Alias ${rank}`]);
    }
    const viewer = ids.get('viewer');
    await assert.rejects(pool.query('INSERT INTO trial_ranking_profiles VALUES ($1,$1,$2)', [ids.get('hidden'), 'Alias privado']), { code: '23514' });
    const url = new URL(connectionString);
    url.searchParams.set('options', `-c search_path=${schema}`);
    const config = { port: 3000, databaseUrl: url.href, firebaseProjectId: 'demo-apugo', allowedOrigins: [] };
    let now = new Date('2026-11-16T04:59:59.999Z');
    const overrides = { verifier: { verify: async token => ({ uid: `private-${token}` }) }, lessonTrialClock: () => now };
    const listen = async enabled => {
      app = await createApp({ ...config, lessonCompletionTrial: enabled }, undefined, overrides);
      await app.listen(0, '127.0.0.1');
      return `http://127.0.0.1:${app.getHttpServer().address().port}`;
    };
    let base = await listen(false);
    async function get(query = '', status = 200, token = 'viewer', code) {
      const response = await fetch(base + endpoint + query, { headers: token ? { Authorization: `Bearer ${token}` } : {} });
      assert.equal(response.status, status);
      assert.equal(response.headers.get('cache-control'), 'no-store');
      const body = await response.json();
      if (code) assert.equal(body.error.code, code);
      if (status === 200) assert.ok(validLeaderboard(body.data), JSON.stringify(validLeaderboard.errors));
      return body.data;
    }

    await t.test('es de solo lectura, autentica y valida parametros; no existe por defecto', async () => {
      await get('', 404, 'viewer', 'not_found');
      await app.close();
      app = undefined;
      base = await listen(true);
      await get('', 401, '', 'missing_token');
      await get('', 403, 'inactive', 'account_inactive');
      await get('', 404, 'missing', 'profile_not_initialized');
      for (const query of ['?period=day', '?period=all&period=weekly', '?limit=0', '?limit=51', '?limit=1&limit=2', '?limit=1.0', '?uid=peer']) {
        await get(query, 400, 'viewer', 'bad_request');
      }
      const noWrite = await fetch(base + endpoint, { method: 'POST', headers: { Authorization: 'Bearer viewer' } });
      assert.equal(noWrite.status, 404);
      await noWrite.body.cancel();
    });

    await t.test('desempata de forma estable, omite perfiles privados y conserva BIGINT exacto', async () => {
      assert.deepEqual(await get(), { period: 'weekly', weekStart: '2026-11-09', entries: [
        { position: 1, rankingId: rankingId(1), displayName: 'Alias 1', xp: '120', streak: 2, isMe: false },
        { position: 2, rankingId: rankingId(2), displayName: 'Alias 2', xp: '120', streak: 2, isMe: true },
      ] });
      const top = await get('?limit=1');
      assert.deepEqual(top.entries.map(entry => entry.isMe), [false]);
      const all = await get('?period=all', 200, 'hidden');
      assert.equal(all.weekStart, null);
      assert.deepEqual(all.entries.map(entry => [entry.rankingId, entry.xp, entry.isMe]), [
        [rankingId(3), '9007199254740994', false], [rankingId(1), '9007199254740993', false],
        [rankingId(2), '9007199254740993', false], [rankingId(4), '99', false],
      ]);
      assert.ok(!JSON.stringify(all).includes('private-'));
      for (const id of ids.values()) assert.ok(!JSON.stringify(all).includes(id));
    });

    await t.test('no muestra cambios sin commit ni abortados; refleja una leccion confirmada', async () => {
      const before = await get();
      const writer = await pool.connect();
      try {
        await writer.query('BEGIN');
        await writer.query('UPDATE lesson_completion_accounts SET weekly_xp=1000 WHERE user_id=$1', [viewer]);
        assert.deepEqual(await get(), before);
      } finally {
        await writer.query('ROLLBACK');
        writer.release();
      }
      assert.deepEqual(await get(), before);
      const start = await fetch(base + '/api/v1/lessons/1/attempts', { method: 'POST', headers: { Authorization: 'Bearer viewer' } });
      assert.equal(start.status, 201);
      const { data: attempt } = await start.json();
      const completion = await fetch(base + `/api/v1/lesson-attempts/${attempt.attemptId}/complete`, {
        method: 'POST', headers: { Authorization: 'Bearer viewer', 'Content-Type': 'application/json' }, body: JSON.stringify({ answers: [
          { exerciseId: 'item-1', optionId: 'a' }, { exerciseId: 'item-2', optionId: 'b' }, { exerciseId: 'item-3', optionId: 'c' },
        ] }),
      });
      assert.equal(completion.status, 200);
      assert.equal((await completion.json()).data.xpEarned, 60);
      assert.deepEqual((await get()).entries.map(entry => [entry.rankingId, entry.xp]), [[rankingId(2), '180'], [rankingId(1), '120']]);
      now = new Date('2026-11-16T05:00:00.000Z');
      assert.deepEqual(await get(), { period: 'weekly', weekStart: '2026-11-16', entries: [] });
      assert.equal((await get('?period=all')).entries[0].xp, '9007199254741053');
    });

    await t.test('EXPLAIN usa los indices para general y semanal en datos sinteticos', async () => {
      await pool.query(`WITH users AS (
        INSERT INTO app_users (id,firebase_uid) SELECT gen_random_uuid(), 'synthetic-rank-' || n FROM generate_series(1,3000) n
        RETURNING id,firebase_uid
      ), balances AS (
        INSERT INTO lesson_completion_accounts (user_id,source_updated_at,total_xp,weekly_xp,weekly_xp_week,crowns,streak,perfect_lessons)
        SELECT id,'2026-11-10T12:00:00Z', n*3, n, CASE WHEN n%3=0 THEN DATE '2026-11-02' ELSE DATE '2026-11-09' END,0,1,0
        FROM (SELECT id, substring(firebase_uid FROM '[0-9]+$')::int AS n FROM users) f RETURNING user_id
      ) INSERT INTO trial_ranking_profiles SELECT user_id,gen_random_uuid(),'Alias sintetico' FROM balances`);
      await pool.query('ANALYZE app_users; ANALYZE lesson_completion_accounts; ANALYZE trial_ranking_profiles');
      for (const [query, values, index] of [
        [leaderboardQueries.all, [viewer, 20], 'lesson_completion_accounts_total_xp_idx'],
        [leaderboardQueries.weekly, [viewer, '2026-11-09', 20], 'lesson_completion_accounts_weekly_xp_idx'],
      ]) {
        const { rows } = await pool.query(`EXPLAIN (FORMAT JSON) ${query}`, values);
        assert.match(JSON.stringify(rows), new RegExp(index));
      }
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

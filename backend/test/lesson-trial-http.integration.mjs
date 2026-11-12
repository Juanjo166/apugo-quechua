import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdtemp, readFile, rmdir, unlink } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import Ajv from 'ajv';
import addFormats from 'ajv-formats';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';
import { InvalidIdentityToken } from '../dist/modules/identity/application/ports/identity-verifier.js';
import { createLessonTrialClient } from './lesson-trial-client.manual.mjs';

const run = promisify(execFile);
const cli = fileURLToPath(new URL('./lesson-trial-client.manual.mjs', import.meta.url));
const answers = [{ exerciseId: 'item-1', optionId: 'a' }, { exerciseId: 'item-2', optionId: 'b' }, { exerciseId: 'item-3', optionId: 'c' }];
const startPath = '/api/v1/lessons/1/attempts';
const completePath = id => `/api/v1/lesson-attempts/${id}/complete`;

test('ensayo HTTP local: autentica, aisla cuentas y recupera el recibo desde otro proceso', async t => {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString, options: `-c search_path=${schema}`, max: 4, connectionTimeoutMillis: 3000 });
  const folder = await mkdtemp(join(tmpdir(), 'apugo-trial-'));
  const journalPath = join(folder, 'pending.json');
  const uid = 'synthetic-trial-owner';
  const token = 'owner';
  let app;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    const owner = randomUUID();
    const other = randomUUID();
    await pool.query(`INSERT INTO app_users (id, firebase_uid, status)
      VALUES ($1,$2,'active'), ($3,'synthetic-trial-other','active'),
      ($4,'synthetic-trial-disabled','active'), ($5,'synthetic-trial-inactive','inactive')`, [owner, uid, other, randomUUID(), randomUUID()]);
    await pool.query(`INSERT INTO lesson_completion_accounts
      (user_id, source_updated_at, total_xp, weekly_xp, weekly_xp_week, crowns, streak, perfect_lessons)
      VALUES ($1,'2026-11-08T12:00:00Z',0,0,'2026-11-02',0,0,0), ($2,'2026-11-08T12:00:00Z',0,0,'2026-11-02',0,0,0)`,
    [owner, other]);
    const databaseUrl = new URL(connectionString);
    databaseUrl.searchParams.set('options', `-c search_path=${schema}`);
    const config = { port: 3000, databaseUrl: databaseUrl.href, firebaseProjectId: 'demo-apugo', allowedOrigins: [] };
    let now = '2026-11-09T04:50:00.000Z';
    const overrides = { verifier: { verify: async value => {
      if (value === 'invalid') throw new InvalidIdentityToken();
      return { uid: `synthetic-trial-${value}` };
    } }, lessonTrialClock: () => new Date(now) };
    const listen = async enabled => {
      app = await createApp({ ...config, lessonCompletionTrial: enabled }, undefined, overrides);
      await app.listen(0, '127.0.0.1');
      return `http://127.0.0.1:${app.getHttpServer().address().port}`;
    };
    let baseUrl = await listen(false);
    async function request(path, status, { bearer = token, body, code } = {}) {
      const response = await fetch(baseUrl + path, { method: 'POST', headers: {
        ...(bearer ? { Authorization: `Bearer ${bearer}` } : {}), ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
      }, ...(body !== undefined ? { body: JSON.stringify(body) } : {}) });
      assert.equal(response.status, status);
      assert.equal(response.headers.get('cache-control'), 'no-store');
      const value = await response.json();
      if (code) {
        assert.equal(value.error.code, code);
        assert.equal(response.headers.get('x-request-id'), value.error.requestId);
      }
      return value.data;
    }
    const contract = JSON.parse(await readFile(new URL('../openapi.json', import.meta.url), 'utf8'));
    const ajv = addFormats(new Ajv());
    const isAttempt = ajv.compile(contract.components.schemas.TrialAttemptData);
    const isReceipt = ajv.compile(contract.components.schemas.TrialReceiptData);

    await t.test('las rutas no se registran por defecto; rechazan entrada e identidad invalidas', async () => {
      await request(startPath, 404, { code: 'not_found' });
      await request(completePath(randomUUID()), 404, { code: 'not_found', body: { answers } });
      await app.close();
      app = undefined;
      baseUrl = await listen(true);
      await request(startPath, 401, { bearer: '', code: 'missing_token' });
      await request(startPath, 401, { bearer: 'invalid', code: 'invalid_token' });
      await request(startPath, 403, { bearer: 'disabled', code: 'trial_disabled' });
      await request(startPath, 403, { bearer: 'inactive', code: 'account_inactive' });
      await request(startPath, 404, { bearer: 'missing', code: 'profile_not_initialized' });
      await request('/api/v1/lessons/2/attempts', 404, { code: 'lesson_not_found' });
      await request(startPath + '?uid=other', 400, { code: 'bad_request' });
      await request(startPath, 400, { body: { uid }, code: 'bad_request' });
      await request(startPath, 413, { body: { padding: 'x'.repeat(110_000) }, code: 'payload_too_large' });
    });

    await t.test('respuesta perdida: conserva pendiente, no lo cambia de cuenta y reanuda tras vencer', async () => {
      const clientConfig = { baseUrl, uid, token, journalPath };
      let committed;
      const client = createLessonTrialClient({ ...clientConfig, send: async (url, options) => {
        const response = await fetch(url, options);
        if (!url.pathname.endsWith('/complete')) return response;
        committed = (await response.json()).data;
        throw new Error('synthetic response lost');
      } });
      const attempt = await client.start(1);
      assert.ok(isAttempt(attempt), JSON.stringify(isAttempt.errors));
      await request(completePath(attempt.attemptId), 400, { body: { answers, xp: 500 }, code: 'bad_request' });
      await request(completePath(attempt.attemptId), 404, { bearer: 'other', body: { answers }, code: 'attempt_not_found' });
      await request(completePath(randomUUID()), 404, { bearer: 'other', body: { answers }, code: 'attempt_not_found' });
      await client.remember(attempt.attemptId, answers);
      await assert.rejects(client.remember(randomUUID(), answers), { code: 'EEXIST' });
      const journal = JSON.parse(await readFile(journalPath, 'utf8'));
      assert.deepEqual(journal, { version: 1, server: baseUrl, uid, attemptId: attempt.attemptId, answers });
      const wrongAccount = createLessonTrialClient({ ...clientConfig, uid: 'synthetic-trial-other', token: 'other',
        send: () => assert.fail('No se debe enviar el pendiente de otra cuenta.') });
      await assert.rejects(wrongAccount.resume(), /no corresponde/);
      await assert.rejects(client.resume(), /synthetic response lost/);
      assert.ok(isReceipt(committed), JSON.stringify(isReceipt.errors));
      assert.equal(committed.xpEarned, 60);

      now = attempt.expiresAt;
      const result = await run(process.execPath, [cli, 'resume'], { timeout: 10_000, env: { ...process.env,
        CONFIRM_LESSON_TRIAL_CLIENT: 'local-synthetic', LESSON_TRIAL_URL: baseUrl, LESSON_TRIAL_UID: uid,
        LESSON_TRIAL_ID_TOKEN: token, LESSON_TRIAL_JOURNAL: journalPath,
      } });
      assert.deepEqual(JSON.parse(result.stdout), committed);
      await request(completePath(attempt.attemptId), 409,
        { body: { answers: [{ ...answers[0], optionId: 'b' }, ...answers.slice(1)] }, code: 'attempt_conflict' });
      const pending = await request(startPath, 201);
      now = pending.expiresAt;
      await request(completePath(pending.attemptId), 410, { body: { answers }, code: 'attempt_expired' });
      assert.deepEqual((await pool.query(`SELECT total_xp, (SELECT count(*)::int FROM lesson_completion_receipts) AS receipts,
        (SELECT count(*)::int FROM lesson_progress_snapshots) AS snapshots FROM lesson_completion_accounts WHERE user_id=$1`,
      [owner])).rows, [{ total_xp: '60', receipts: 1, snapshots: 0 }]);
    });

    await t.test('limita nuevos intentos por cuenta sin bloquear a otra', async () => {
      await pool.query(`INSERT INTO lesson_completion_attempts
        (id,user_id,lesson_id,exercise_version,policy_version,started_at,expires_at)
        SELECT gen_random_uuid(),$1,1,'synthetic-lesson-1-v1','v1',$2::timestamptz,$2::timestamptz + INTERVAL '30 minutes'
        FROM generate_series(1,20)`, [owner, now]);
      await request(startPath, 429, { code: 'trial_rate_limited' });
      await request(startPath, 201, { bearer: 'other' });
    });
  } finally {
    try {
      await app?.close();
      await pool.end();
      await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    } finally {
      await admin.end();
      await unlink(journalPath).catch(error => { if (error.code !== 'ENOENT') throw error; });
      await rmdir(folder);
    }
  }
});

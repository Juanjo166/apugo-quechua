import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';
import { PostgresAccountRepository } from '../dist/modules/identity/infrastructure/postgres-account.repository.js';
import { IdentityUnavailable, InvalidIdentityToken } from '../dist/modules/identity/application/ports/identity-verifier.js';

test('API de cuentas: HTTP y PostgreSQL reales; identidad simulada explicitamente', async (t) => {
  assert.ok(process.env.TEST_DATABASE_URL, 'Configura TEST_DATABASE_URL de pruebas.');
  const admin = new Pool({ connectionString: process.env.TEST_DATABASE_URL, max: 1 });
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  let pool;
  let app;
  let unavailableApp;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL, options: `-c search_path=${schema}`, max: 10 });
    await migrate(pool);
    const accounts = new PostgresAccountRepository(pool);
    const config = { port: 3000, databaseUrl: process.env.TEST_DATABASE_URL, firebaseProjectId: 'apugo-test', allowedOrigins: ['http://localhost:8080'] };
    const verifier = { verify: async token => {
      if (token === 'invalid') throw new InvalidIdentityToken();
      if (token === 'offline') throw new IdentityUnavailable();
      if (token === 'unexpected') throw new Error('private-provider-detail');
      return { uid: `synthetic-${token}` };
    } };
    app = await createApp(config, { isReady: async () => true }, { accounts, verifier });
    await app.listen(0, '127.0.0.1');
    const base = `http://127.0.0.1:${app.getHttpServer().address().port}`;
    const send = (path, token = 'student', options = {}) => fetch(base + path, {
      ...options, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...options.headers },
    });
    const count = async () => (await pool.query('SELECT count(*)::int AS count FROM app_users')).rows[0].count;
    const errorResult = async (response, status, code) => {
      assert.equal(response.status, status);
      assert.equal(response.headers.get('cache-control'), 'no-store');
      const body = await response.json();
      assert.equal(body.error.code, code);
      assert.match(body.error.requestId, /^[0-9a-f-]{36}$/);
      assert.equal(response.headers.get('x-request-id'), body.error.requestId);
      assert.equal(JSON.stringify(body).includes('private-'), false);
    };
    let initial;
    await t.test('401/503 de identidad no crean usuarios', async () => {
      for (const route of ['/api/v1/me', '/api/v1/auth/bootstrap']) {
        const options = route.endsWith('bootstrap') ? { method: 'POST' } : {};
        for (const [token, status, code] of [
          ['', 401, 'missing_token'], ['invalid', 401, 'invalid_token'],
          ['offline', 503, 'identity_unavailable'], ['unexpected', 503, 'identity_unavailable'],
        ]) await errorResult(await send(route, token, options), status, code);
      }
      assert.equal(await count(), 0);
    });
    await t.test('me antes de bootstrap devuelve 404 sin crear cuenta', async () => {
      await errorResult(await send('/api/v1/me'), 404, 'profile_not_initialized');
      assert.equal(await count(), 0);
    });
    await t.test('body o selectores no autorizados son 400 sin escritura', async () => {
      for (const body of [{ role: 'admin' }, { uid: 'other' }, ['admin'], null, 'value']) {
        await errorResult(await send('/api/v1/auth/bootstrap', 'student', {
          method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
        }), 400, 'bad_request');
      }
      for (const [contentType, body] of [['text/plain', 'admin'], ['application/json', '{'], ['application/x-www-form-urlencoded', 'role=admin']]) {
        await errorResult(await send('/api/v1/auth/bootstrap', 'student', {
          method: 'POST', headers: { 'Content-Type': contentType }, body,
        }), 400, 'bad_request');
      }
      await errorResult(await send('/api/v1/auth/bootstrap?uid=other', 'student', { method: 'POST' }), 400, 'bad_request');
      assert.equal(await count(), 0);
    });
    await t.test('bootstrap/me devuelven mismo perfil privado y reintentos idempotentes', async () => {
      const created = await send('/api/v1/auth/bootstrap', 'student', { method: 'POST' });
      assert.equal(created.status, 200);
      assert.equal(created.headers.get('cache-control'), 'no-store');
      initial = (await created.json()).data;
      assert.deepEqual(Object.keys(initial).sort(), ['createdAt', 'id', 'role', 'status']);
      assert.equal(initial.role, 'student');
      assert.equal(initial.status, 'active');
      assert.match(initial.id, /^[0-9a-f-]{36}$/);
      assert.equal(new Date(initial.createdAt).toISOString(), initial.createdAt);
      for (const response of [
        await send('/api/v1/me'),
        await send('/api/v1/auth/bootstrap', 'student', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}' }),
      ]) {
        assert.equal(response.status, 200);
        assert.equal(response.headers.get('cache-control'), 'no-store');
        assert.deepEqual((await response.json()).data, initial);
      }
      assert.equal(await count(), 1);
    });
    await t.test('peticiones HTTP simultaneas crean una sola cuenta', async () => {
      const responses = await Promise.all(Array.from({ length: 12 }, () => send('/api/v1/auth/bootstrap', 'concurrent', { method: 'POST' })));
      assert.ok(responses.every(response => response.status === 200));
      const profiles = await Promise.all(responses.map(response => response.json()));
      assert.equal(new Set(profiles.map(profile => profile.data.id)).size, 1);
      assert.equal(await count(), 2);
    });
    await t.test('roles SQL conservados, usuario propio e inactividad respetada', async () => {
      for (const role of ['teacher', 'admin']) {
        await pool.query('UPDATE app_users SET role=$1 WHERE firebase_uid=$2', [role, 'synthetic-student']);
        const response = await send('/api/v1/auth/bootstrap', 'student', { method: 'POST' });
        assert.equal(response.status, 200);
        assert.equal((await response.json()).data.role, role);
      }
      const other = await send('/api/v1/me', 'concurrent');
      assert.notEqual((await other.json()).data.id, initial.id);
      await errorResult(await send('/api/v1/me?uid=synthetic-student', 'concurrent'), 400, 'bad_request');
      await pool.query('UPDATE app_users SET status=$1 WHERE firebase_uid=$2', ['inactive', 'synthetic-student']);
      await errorResult(await send('/api/v1/me'), 403, 'account_inactive');
      await errorResult(await send('/api/v1/auth/bootstrap', 'student', { method: 'POST' }), 403, 'account_inactive');
      assert.equal((await accounts.findByFirebaseUid('synthetic-student')).status, 'inactive');
    });
    await t.test('preflight permitido, origen prohibido sin permiso CORS, salud publica', async () => {
      const preflight = await fetch(base + '/api/v1/auth/bootstrap', { method: 'OPTIONS', headers: {
        Origin: 'http://localhost:8080', 'Access-Control-Request-Method': 'POST', 'Access-Control-Request-Headers': 'authorization',
      } });
      assert.equal(preflight.status, 204);
      assert.equal(preflight.headers.get('access-control-allow-origin'), 'http://localhost:8080');
      const denied = await send('/api/v1/me', 'concurrent', { headers: { Origin: 'https://other.example' } });
      assert.equal(denied.headers.get('access-control-allow-origin'), null);
      assert.equal((await fetch(base + '/health/live')).status, 200);
      assert.equal((await fetch(base + '/probe')).status, 404);
    });
    await t.test('conexion SQL realmente rechazada devuelve 503 sin datos privados', async () => {
      unavailableApp = await createApp({ ...config, databaseUrl: 'postgresql://synthetic:private-password@127.0.0.1:1/unavailable' }, undefined, { verifier });
      await unavailableApp.listen(0, '127.0.0.1');
      const url = `http://127.0.0.1:${unavailableApp.getHttpServer().address().port}`;
      for (const [path, method] of [['/api/v1/me', 'GET'], ['/api/v1/auth/bootstrap', 'POST']]) {
        await errorResult(await fetch(url + path, { method, headers: { Authorization: 'Bearer student' } }), 503, 'database_unavailable');
      }
      assert.equal((await fetch(url + '/health/live')).status, 200);
    });
  } finally {
    await unavailableApp?.close();
    await app?.close();
    await pool?.end();
    await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    await admin.end();
  }
});

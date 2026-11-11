import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import SwaggerParser from '@apidevtools/swagger-parser';
import Ajv from 'ajv';
import addFormats from 'ajv-formats';
import { createApp } from '../dist-test/src/app.js';
import { InvalidIdentityToken } from '../dist-test/src/modules/identity/application/ports/identity-verifier.js';
import { AccountStorageUnavailable } from '../dist-test/src/modules/identity/application/ports/account-storage-error.js';
import { AccountsController } from '../dist-test/src/modules/identity/presentation/accounts.controller.js';
import { HealthController } from '../dist-test/src/modules/health/health.controller.js';
import { OpenApiController } from '../dist-test/src/modules/openapi.controller.js';
import { LessonCatalogController } from '../dist-test/src/modules/catalog/presentation/lesson-catalog.controller.js';
import { CatalogStorageUnavailable } from '../dist-test/src/modules/catalog/application/lesson-catalog.js';

const source = JSON.parse(await readFile(new URL('../openapi.json', import.meta.url), 'utf8'));
const catalogFixture = JSON.parse(await readFile(new URL('./fixtures/lesson-catalog.json', import.meta.url), 'utf8'));
const document = await SwaggerParser.validate(structuredClone(source), { resolve: { external: false } });
const ajv = new Ajv({ strict: true, allErrors: true });
addFormats(ajv);
const schemaFor = (path, method, status) => document.paths[path][method].responses[status].content['application/json'].schema;

test('OpenAPI valido; ejemplos y referencias locales consistentes', () => {
  assert.equal(document.openapi, '3.0.3');
  const ids = new Set();
  for (const [path, methods] of Object.entries(document.paths)) {
    for (const [method, operation] of Object.entries(methods)) {
      assert.ok(!ids.has(operation.operationId));
      ids.add(operation.operationId);
      assert.deepEqual(operation.security ?? document.security,
        ['/api/v1/me', '/api/v1/auth/bootstrap'].includes(path) ? [{ FirebaseBearer: [] }] : []);
      for (const [status, response] of Object.entries(operation.responses)) {
        assert.deepEqual(response.headers['Cache-Control'].schema.enum, ['no-store']);
        const media = response.content['application/json'];
        const validate = ajv.compile(schemaFor(path, method, status));
        const examples = media.examples ? Object.values(media.examples).map(example => example.value) :
          media.example ? [media.example] : [];
        for (const example of examples) assert.ok(validate(example), JSON.stringify(validate.errors));
      }
    }
  }
  const body = document.paths['/api/v1/auth/bootstrap'].post.requestBody;
  assert.equal(body.required, false);
  const empty = ajv.compile(body.content['application/json'].schema);
  assert.ok(empty({}));
  for (const value of [{ uid: 'other' }, { role: 'admin' }, [], null, 'admin']) assert.equal(empty(value), false);
});

test('Inventario OpenAPI coincide con rutas y metodos NestJS', () => {
  const implemented = [];
  for (const controller of [AccountsController, HealthController, OpenApiController, LessonCatalogController]) {
    const prefix = Reflect.getMetadata('path', controller);
    for (const name of Object.getOwnPropertyNames(controller.prototype)) {
      const handler = controller.prototype[name];
      const method = Reflect.getMetadata('method', handler);
      if (method === undefined) continue;
      const path = '/' + [prefix, Reflect.getMetadata('path', handler)]
        .flatMap(part => part.split('/')).filter(Boolean).join('/');
      implemented.push(`${{ 0: 'get', 1: 'post' }[method]} ${path}`);
    }
  }
  const documented = Object.entries(document.paths).flatMap(([path, methods]) =>
    Object.keys(methods).map(method => `${method} ${path}`));
  assert.deepEqual(implemented.sort(), documented.sort());
});

test('Esquemas rechazan rol, fecha, UUID y campos privados inesperados', () => {
  const validate = ajv.compile(schemaFor('/api/v1/me', 'get', '200'));
  const example = source.components.responses.Account.content['application/json'].example;
  for (const changes of [{ role: 'root' }, { status: 'inactive' }, { id: 'bad' },
    { createdAt: 'yesterday' }, { email: 'private@example.invalid' }, { firebaseUid: 'private' }]) {
    assert.equal(validate({ data: { ...example.data, ...changes } }), false);
  }
  assert.equal(validate({ data: { ...example.data, createdAt: '2026-11-09T12:00:00+01:00' } }), false);
});

test('Respuestas HTTP reales cumplen OpenAPI; identidad y persistencia simuladas', async () => {
  let available = true;
  let mode = 'active';
  let catalogMode = 'complete';
  const account = { id: '11111111-1111-4111-8111-111111111111', role: 'student', status: 'active', createdAt: new Date('2026-11-09T12:00:00.000Z') };
  const getAccount = async () => {
    if (mode === 'database') throw new AccountStorageUnavailable();
    if (mode === 'unexpected') throw new Error('private-detail');
    return mode === 'missing' ? null : { ...account, status: mode === 'inactive' ? 'inactive' : 'active' };
  };
  const app = await createApp({ port: 3000, databaseUrl: 'postgresql://unused/unused',
    firebaseProjectId: 'apugo-test', allowedOrigins: [] },
  { isReady: async () => available }, {
    verifier: { verify: async token => {
      if (token === 'invalid') throw new InvalidIdentityToken();
      if (token === 'offline') throw new Error('private-identity-detail');
      return { uid: 'synthetic' };
    } },
    accounts: { findByFirebaseUid: getAccount, provision: getAccount },
    catalog: { list: async () => {
      if (catalogMode === 'database') throw new CatalogStorageUnavailable();
      if (catalogMode === 'unexpected') throw new Error('private-catalog-detail');
      return catalogMode === 'complete'
        ? catalogFixture.map(lesson => ({ ...lesson, privateMetadata: 'not exposed' }))
        : catalogFixture.slice(0, -1);
    } },
  });
  try {
    await app.listen(0, '127.0.0.1');
    const base = `http://127.0.0.1:${app.getHttpServer().address().port}`;
    async function check(path, method, status, code, token = 'valid', extra = {}) {
      const response = await fetch(base + path, { method: method.toUpperCase(),
        ...extra, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...extra.headers } });
      assert.equal(response.status, status);
      assert.equal(response.headers.get('cache-control'), 'no-store');
      const body = await response.json();
      const validate = ajv.compile(schemaFor(path.split('?')[0], method, String(status)));
      assert.ok(validate(body), JSON.stringify(validate.errors));
      if (code) {
        assert.equal(body.error.code, code);
        const expected = document.paths[path.split('?')[0]][method].responses[String(status)]
          .content['application/json'].examples[code].value.error.message;
        assert.equal(body.error.message, expected);
        assert.equal(response.headers.get('x-request-id'), body.error.requestId);
        assert.ok(!JSON.stringify(body).includes('private-'));
      }
      return body;
    }
    assert.deepEqual(await check('/openapi.json', 'get', 200, null, ''), source);
    const catalogPath = '/api/v1/catalog/lessons';
    assert.deepEqual(await check(catalogPath, 'get', 200, null, ''), { data: catalogFixture });
    await check(`${catalogPath}?unit=1`, 'get', 400, 'bad_request', '');
    catalogMode = 'incomplete';
    await check(catalogPath, 'get', 503, 'catalog_unavailable', '');
    catalogMode = 'database';
    await check(catalogPath, 'get', 503, 'database_unavailable', '');
    catalogMode = 'unexpected';
    await check(catalogPath, 'get', 500, 'internal_error', '');
    await check('/health/live', 'get', 200, null, '');
    await check('/health/ready', 'get', 200, null, '');
    available = false;
    await check('/health/ready', 'get', 503, 'database_unavailable', '');
    for (const [path, method] of [['/api/v1/auth/bootstrap', 'post'], ['/api/v1/me', 'get']]) {
      mode = 'active';
      await check(path, method, 200);
      await check(path, method, 401, 'missing_token', '');
      await check(path, method, 401, 'invalid_token', 'invalid');
      await check(path, method, 503, 'identity_unavailable', 'offline');
      await check(`${path}?uid=other`, method, 400, 'bad_request');
      if (method === 'post') {
        await check(path, method, 200, null, 'valid', { headers: { 'Content-Type': 'application/json' }, body: '{}' });
        await check(path, method, 400, 'bad_request', 'valid', { headers: { 'Content-Type': 'application/json' }, body: '{' });
        await check(path, method, 400, 'bad_request', 'valid', { headers: { 'Content-Type': 'application/json' }, body: '{"role":"admin"}' });
      }
      mode = 'inactive';
      await check(path, method, 403, 'account_inactive');
      mode = 'database';
      await check(path, method, 503, 'database_unavailable');
      mode = 'unexpected';
      await check(path, method, 500, 'internal_error');
    }
    mode = 'missing';
    await check('/api/v1/me', 'get', 404, 'profile_not_initialized');
  } finally {
    await app.close();
  }
});

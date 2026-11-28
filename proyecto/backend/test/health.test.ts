import { strict as assert } from 'node:assert';
import { AddressInfo } from 'node:net';
import { test } from 'node:test';
import { createApp } from '../src/app.js';

test('HTTP: salud distingue SQL caido, se recupera y aplica CORS', async () => {
  let available = true;
  let checks = 0;
  const app = await createApp({
    port: 3000,
    firebaseProjectId: 'apugo-test',
    databaseUrl: 'postgresql://unused/unused',
    allowedOrigins: ['http://localhost:8080'],
  }, { isReady: async () => { checks++; return available; } });
  try {
    await app.listen(0, '127.0.0.1');
    const address = app.getHttpServer().address() as AddressInfo;
    const base = `http://127.0.0.1:${address.port}`;
    const live = await fetch(`${base}/health/live`);
    assert.equal(live.status, 200);
    assert.deepEqual(await live.json(), { status: 'ok' });
    assert.equal(checks, 0);
    const ready = await fetch(`${base}/health/ready`);
    assert.equal(ready.status, 200);
    assert.equal(ready.headers.get('cache-control'), 'no-store');
    available = false;
    assert.equal((await fetch(`${base}/health/ready`)).status, 503);
    assert.equal((await fetch(`${base}/health/live`)).status, 200);
    available = true;
    assert.equal((await fetch(`${base}/health/ready`)).status, 200);
    const preflight = await fetch(`${base}/health/live`, {
      method: 'OPTIONS', headers: {
        Origin: 'http://localhost:8080',
        'Access-Control-Request-Method': 'GET',
        'Access-Control-Request-Headers': 'authorization',
      },
    });
    assert.equal(preflight.status, 204);
    assert.equal(preflight.headers.get('access-control-allow-origin'), 'http://localhost:8080');
    const rejected = await fetch(`${base}/health/live`, { headers: { Origin: 'https://other.example' } });
    assert.equal(rejected.headers.get('access-control-allow-origin'), null);
  } finally {
    await app.close();
  }
});

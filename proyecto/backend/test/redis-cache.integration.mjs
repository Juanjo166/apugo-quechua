import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { setTimeout as sleep } from 'node:timers/promises';
import { test } from 'node:test';
import { RedisSharedCache } from '../dist/infrastructure/shared-cache.js';

// Cache compartida contra un Redis real (servicio de CI o docker local).
async function ready(cache) {
  for (let i = 0; i < 50; i++) {
    await cache.set('apugo:test:ping', '1', 1000);
    if (await cache.get('apugo:test:ping') === '1') return;
    await sleep(100);
  }
  throw new Error('Redis no respondio.');
}

test('RedisSharedCache: valores, hash con TTL, invalidacion y fail-open', async t => {
  const url = process.env.TEST_REDIS_URL;
  assert.ok(url, 'Configura TEST_REDIS_URL (por ejemplo redis://127.0.0.1:6379).');
  const cache = new RedisSharedCache(url);
  cache.start();
  const prefix = `apugo:test:${randomUUID()}`;
  try {
    await ready(cache);

    await t.test('guarda y vence valores simples', async () => {
      await cache.set(`${prefix}:v`, 'hola', 150);
      assert.equal(await cache.get(`${prefix}:v`), 'hola');
      await sleep(300);
      assert.equal(await cache.get(`${prefix}:v`), null);
    });

    await t.test('el hash vence desde la primera escritura y se borra completo', async () => {
      await cache.hashSet(`${prefix}:h`, 'all:20', 'a', 300);
      await sleep(150);
      await cache.hashSet(`${prefix}:h`, 'all:50', 'b', 300);
      assert.equal(await cache.hashGet(`${prefix}:h`, 'all:20'), 'a');
      assert.equal(await cache.hashGet(`${prefix}:h`, 'all:50'), 'b');
      await sleep(250);
      // El segundo campo no extendio el TTL del hash.
      assert.equal(await cache.hashGet(`${prefix}:h`, 'all:50'), null);
      await cache.hashSet(`${prefix}:h`, 'x', 'c', 10_000);
      await cache.expireWithin(`${prefix}:h`, 100);
      await cache.expireWithin(`${prefix}:h`, 60_000); // Nunca alarga la vida.
      assert.equal(await cache.hashGet(`${prefix}:h`, 'x'), 'c');
      await sleep(250);
      assert.equal(await cache.hashGet(`${prefix}:h`, 'x'), null);
      await cache.hashSet(`${prefix}:h`, 'x', 'c', 10_000);
      await cache.delete(`${prefix}:h`);
      assert.equal(await cache.hashGet(`${prefix}:h`, 'x'), null);
    });
  } finally {
    await cache.stop();
  }

  await t.test('sin Redis no falla: lecturas nulas y escrituras ignoradas', async () => {
    const down = new RedisSharedCache('redis://127.0.0.1:1', 100);
    down.start();
    try {
      const started = Date.now();
      await down.set('k', 'v', 1000);
      assert.equal(await down.get('k'), null);
      assert.equal(await down.hashGet('h', 'f'), null);
      await down.delete('h');
      assert.ok(Date.now() - started < 1000, 'las operaciones no esperan a Redis');
    } finally {
      await down.stop();
    }
  });
});

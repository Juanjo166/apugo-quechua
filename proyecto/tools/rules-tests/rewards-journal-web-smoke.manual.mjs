import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdtemp, readFile, realpath, rm } from 'node:fs/promises';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { setTimeout as wait } from 'node:timers/promises';
import { launchChrome } from '../e2e/chrome.mjs';

const chrome = process.env.CHROME_EXECUTABLE;
assert.ok(chrome, 'Indica CHROME_EXECUTABLE.');
const script = await readFile(new URL('../../build/rewards-trial-journal-smoke.js', import.meta.url));
const temp = await realpath(tmpdir());
const profile = await realpath(await mkdtemp(join(temp, 'apugo-journal-web-')));
assert.equal(dirname(profile), temp);
const test = Promise.withResolvers();
const seen = new Set();
const server = createServer((req, res) => {
  const path = req.url.split('?')[0];
  seen.add(req.url);
  res.setHeader('Cache-Control', 'no-store');
  if (path === '/') {
    res.writeHead(200, { 'Content-Type': 'text/html' }).end('<!doctype html><script defer src="/smoke.js"></script>');
  } else if (path === '/smoke.js') {
    res.writeHead(200, { 'Content-Type': 'text/javascript' }).end(script);
  } else if (path === '/ok' || path === '/fail') {
    res.writeHead(204).end();
    test.resolve(path === '/ok');
  } else {
    res.writeHead(404).end();
  }
});
let browser;
const timeout = new AbortController();
try {
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const url = `http://127.0.0.1:${server.address().port}/`;
  browser = await launchChrome(chrome, profile, url);
  const result = await Promise.race([test.promise, wait(60_000, null, { signal: timeout.signal })]);
  assert.equal(result, true, `Chrome no confirmo IndexedDB; rutas vistas: ${[...seen].join(', ') || 'ninguna'}.`);
  console.info('Chrome: reserva atomica entre conexiones y recuperacion tras recargar verificadas.');
} finally {
  timeout.abort();
  browser?.close();
  server.closeAllConnections();
  server.close();
  await rm(profile, { recursive: true, force: true, maxRetries: 4, retryDelay: 250 }).catch(() => undefined);
}

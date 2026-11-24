import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtemp, readFile, realpath, rm } from 'node:fs/promises';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';

const chrome = process.env.CHROME_EXECUTABLE;
assert.ok(chrome, 'Indica CHROME_EXECUTABLE.');
const script = await readFile(new URL('../../build/rewards-trial-journal-smoke.js', import.meta.url));
const temp = await realpath(tmpdir());
const profile = await realpath(await mkdtemp(join(temp, 'apugo-journal-web-')));
assert.equal(dirname(profile), temp);
const test = Promise.withResolvers();
const server = createServer((req, res) => {
  const path = req.url.split('?')[0];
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
let timer;
try {
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}/`;
  browser = spawn(chrome, ['--headless', '--disable-gpu', '--no-first-run', '--no-default-browser-check',
    `--user-data-dir=${profile}`, url], { stdio: 'ignore', windowsHide: true });
  browser.on('error', test.reject);
  browser.on('exit', () => test.resolve(false));
  timer = setTimeout(() => test.resolve(false), 20_000);
  assert.equal(await test.promise, true, 'Chrome no confirmo el ensayo IndexedDB.');
  console.info('Chrome: reserva atomica entre conexiones y recuperacion tras recargar verificadas.');
} finally {
  clearTimeout(timer);
  browser?.kill();
  server.closeAllConnections();
  server.close();
  await rm(profile, { recursive: true, force: true, maxRetries: 4, retryDelay: 250 }).catch(() => undefined);
}

import { once } from 'node:events';
import { fork } from 'node:child_process';
import { createServer, request } from 'node:http';
import { fileURLToPath } from 'node:url';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';
import { InvalidIdentityToken } from '../dist/modules/identity/application/ports/identity-verifier.js';

const host = '127.0.0.1';
const front = 3180;
const ports = [3181, 3182];
const routes = new Set(['/api/v1/catalog/lessons', '/api/v1/progress/lessons']);
const database = new URL(process.env.APUGO_MIXED_DATABASE_URL ?? 'about:blank');
if (process.env.APUGO_CONFIRM_LOCAL_LOAD !== 'local-mixed' ||
  !['postgresql:', 'postgres:'].includes(database.protocol) || database.hostname !== host ||
  !database.port || database.pathname !== '/apugo_sprint2_mixed_test' || database.search || database.hash) {
  throw new Error('Usa APUGO_CONFIRM_LOCAL_LOAD=local-mixed y una base local dedicada apugo_sprint2_mixed_test.');
}

function databaseUrl(applicationName) {
  const url = new URL(database);
  url.searchParams.set('application_name', applicationName);
  return url.href;
}

async function worker(port) {
  if (!process.send || !ports.includes(port)) throw new Error('Replica de laboratorio invalida.');
  const app = await createApp({ port, databaseUrl: databaseUrl(`apugo-eq03-${port}`),
    allowedOrigins: [`http://${host}:${front}`], firebaseProjectId: 'demo-apugo-eq03' }, undefined, {
    verifier: { async verify(token) {
      const match = /^apugo-eq03-user-(\d{1,3})$/.exec(token);
      if (!match || Number(match[1]) < 1 || Number(match[1]) > 300) throw new InvalidIdentityToken();
      return { uid: token };
    } },
  });
  process.once('disconnect', () => void app.close());
  await app.listen(port, host);
  process.send('ready');
}

async function seed(pool) {
  await migrate(pool);
  await pool.query(`
    INSERT INTO app_users (id, firebase_uid)
    SELECT md5('apugo-eq03-user-' || n)::uuid, 'apugo-eq03-user-' || n FROM generate_series(1, 300) n
    ON CONFLICT DO NOTHING;
    INSERT INTO lesson_progress_snapshots (user_id, source_updated_at)
    SELECT md5('apugo-eq03-user-' || n)::uuid, '2026-01-01T00:00:00Z' FROM generate_series(1, 300) n
    ON CONFLICT DO NOTHING;
    INSERT INTO lesson_progress_entries (user_id, lesson_id, is_completed, best_score, times_completed,
      progress_percent, last_completed_at, is_perfect)
    SELECT md5('apugo-eq03-user-' || n)::uuid, (n - 1) % 30 + 1, true, 20, 1, 1, '2026-01-01T00:00:00Z', true
    FROM generate_series(1, 300) n ON CONFLICT DO NOTHING;
  `);
}

async function lab(count) {
  if (![1, 2].includes(count)) throw new Error('Indica 1 o 2 replicas.');
  const pool = new Pool({ connectionString: databaseUrl('apugo-eq03-monitor'), max: 1,
    connectionTimeoutMillis: 3000, query_timeout: 3000 });
  const children = [];
  const targets = ports.slice(0, count);
  let server, timer, samplePending = false;
  const nextByRoute = new Map();
  let samples = 0;
  const maxima = Object.fromEntries(targets.map(port => [port, 0]));
  let totalMax = 0;
  try {
    await seed(pool);
    for (const port of targets) {
      const child = fork(fileURLToPath(import.meta.url), ['worker', String(port)]);
      children.push(child);
      await new Promise((resolve, reject) => {
        child.once('message', resolve);
        child.once('error', reject);
        child.once('exit', () => reject(new Error(`Replica ${port} no disponible.`)));
      });
    }
    server = createServer((req, res) => {
      if (req.method !== 'GET' || !routes.has(req.url)) {
        res.writeHead(404).end();
        return;
      }
      const next = nextByRoute.get(req.url) ?? 0;
      nextByRoute.set(req.url, (next + 1) % count);
      const port = targets[next];
      const headers = req.headers.authorization ? { authorization: req.headers.authorization } : {};
      const upstream = request({ hostname: host, port, path: req.url, headers, timeout: 5000 }, response => {
        res.writeHead(response.statusCode, { 'content-type': 'application/json',
          'x-apugo-eq03-replica': String(port), 'x-apugo-eq03-replicas': String(count) });
        response.pipe(res);
      });
      upstream.on('timeout', () => upstream.destroy());
      upstream.on('error', () => {
        if (res.headersSent) res.destroy();
        else res.writeHead(502).end();
      });
      res.on('close', () => upstream.destroy());
      upstream.end();
    });
    server.listen(front, host);
    await once(server, 'listening');
    timer = setInterval(async () => {
      if (samplePending) return;
      samplePending = true;
      try {
        const { rows } = await pool.query(`SELECT application_name, count(*)::int AS n
          FROM pg_stat_activity WHERE datname = current_database()
          AND application_name = ANY($1) GROUP BY application_name`, [targets.map(p => `apugo-eq03-${p}`)]);
        samples++;
        for (const row of rows) {
          const port = row.application_name.split('-').at(-1);
          maxima[port] = Math.max(maxima[port], row.n);
        }
        totalMax = Math.max(totalMax, rows.reduce((sum, row) => sum + row.n, 0));
        console.log(JSON.stringify({ sample: samples, connections: rows, maxima, totalMax }));
      } catch {
        console.error('Muestra PostgreSQL no disponible.');
      } finally {
        samplePending = false;
      }
    }, 5000);
    console.log(`Laboratorio EQ-03 listo en http://${host}:${front}; replicas: ${targets.join(', ')}.`);
    await new Promise(resolve => {
      process.once('SIGINT', resolve);
      process.once('SIGTERM', resolve);
    });
  } finally {
    clearInterval(timer);
    server?.close();
    for (const child of children) if (child.connected) child.disconnect();
    await pool.end();
  }
}

try {
  if (process.argv[2] === 'worker') await worker(Number(process.argv[3]));
  else await lab(Number(process.argv[2]));
} catch {
  console.error('No se pudo iniciar el laboratorio EQ-03; revisa la base local, el build y los puertos 3180-3182.');
  process.exitCode = 1;
}

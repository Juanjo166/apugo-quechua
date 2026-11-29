import { once } from 'node:events';
import { fork } from 'node:child_process';
import { createServer, request } from 'node:http';
import { fileURLToPath } from 'node:url';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';
import { InvalidIdentityToken } from '../dist/modules/identity/application/ports/identity-verifier.js';

/*
 * Sprint 3 · escalabilidad de escritura (criterios 8 y 9).
 *
 * Levanta N replicas de la API en modo de produccion (LESSON_COMPLETION=reported,
 * Redis compartido opcional) detras de un balanceador round-robin y una base
 * PostgreSQL local dedicada. k6 (tools/load/write-scale.k6.js) completa
 * lecciones y consulta el ranking con 2000 cuentas sinteticas.
 *
 *   node test/write-scale-lab.manual.mjs <1|2|3>   inicia el laboratorio
 *   node test/write-scale-lab.manual.mjs report    integridad y totales (JSON)
 *
 * Solo acepta una base local llamada apugo_write_scale_test: nunca Supabase.
 */
const USERS = 2000;
const loopback = '127.0.0.1';
const bind = process.env.APUGO_WRITE_BIND ?? loopback; // 0.0.0.0 si k6 corre en Docker.
const front = 3190;
const ports = [3191, 3192, 3193];
const database = new URL(process.env.APUGO_WRITE_DATABASE_URL ?? 'about:blank');
const redisUrl = process.env.APUGO_WRITE_REDIS_URL || undefined;
if (process.env.APUGO_CONFIRM_LOCAL_LOAD !== 'write-scale' ||
  !['postgresql:', 'postgres:'].includes(database.protocol) || database.hostname !== loopback ||
  !database.port || database.pathname !== '/apugo_write_scale_test' || database.search || database.hash ||
  (redisUrl && new URL(redisUrl).hostname !== loopback) || ![loopback, '0.0.0.0'].includes(bind)) {
  throw new Error('Usa APUGO_CONFIRM_LOCAL_LOAD=write-scale, una base local apugo_write_scale_test y Redis local.');
}

function databaseUrl(applicationName) {
  const url = new URL(database);
  url.searchParams.set('application_name', applicationName);
  return url.href;
}

async function worker(port) {
  if (!process.send || !ports.includes(port)) throw new Error('Replica de laboratorio invalida.');
  const app = await createApp({ port, databaseUrl: databaseUrl(`apugo-write-${port}`),
    allowedOrigins: [`http://${loopback}:${front}`], firebaseProjectId: 'demo-apugo-write',
    lessonCompletionReported: true, ...(redisUrl ? { redisUrl } : {}) }, undefined, {
    verifier: { async verify(token) {
      const match = /^apugo-s3-user-(\d{1,4})$/.exec(token);
      if (!match || Number(match[1]) < 1 || Number(match[1]) > USERS) throw new InvalidIdentityToken();
      return { uid: token };
    } },
  });
  process.once('disconnect', () => void app.close());
  await app.listen(port, loopback);
  process.send('ready');
}

async function seed(pool) {
  await migrate(pool);
  await pool.query(`TRUNCATE lesson_completion_receipts, lesson_completion_attempts, lesson_completion_progress,
    trial_ranking_profiles, lesson_completion_accounts CASCADE`);
  await pool.query(`INSERT INTO app_users (id, firebase_uid, status)
    SELECT md5('apugo-s3-user-' || n)::uuid, 'apugo-s3-user-' || n, 'active' FROM generate_series(1, $1::int) n
    ON CONFLICT DO NOTHING`, [USERS]);
}

async function report() {
  const pool = new Pool({ connectionString: databaseUrl('apugo-write-report'), max: 1 });
  try {
    const { rows: [totals] } = await pool.query(`SELECT
      (SELECT count(*)::int FROM lesson_completion_accounts) AS accounts,
      (SELECT count(*)::int FROM trial_ranking_profiles) AS profiles,
      (SELECT count(*)::int FROM lesson_completion_attempts) AS attempts,
      (SELECT count(*)::int FROM lesson_completion_receipts) AS receipts,
      (SELECT coalesce(sum(total_xp), 0)::text FROM lesson_completion_accounts) AS "totalXp",
      (SELECT coalesce(sum(xp_earned), 0)::text FROM lesson_completion_receipts) AS "receiptXp"`);
    // Integridad: el saldo de cada cuenta es exactamente la suma de sus recibos.
    const { rows: [{ mismatched }] } = await pool.query(`SELECT count(*)::int AS mismatched
      FROM lesson_completion_accounts a
      LEFT JOIN (SELECT t.user_id, sum(r.xp_earned) AS xp FROM lesson_completion_receipts r
        JOIN lesson_completion_attempts t ON t.id = r.attempt_id GROUP BY t.user_id) s ON s.user_id = a.user_id
      WHERE a.total_xp <> coalesce(s.xp, 0)`);
    const { rows: [{ duplicated }] } = await pool.query(`SELECT count(*)::int AS duplicated FROM (
      SELECT attempt_id FROM lesson_completion_receipts GROUP BY attempt_id HAVING count(*) > 1) d`);
    const { rows: indexes } = await pool.query(`SELECT relname AS "table", idx_scan::int AS "indexScans",
      seq_scan::int AS "seqScans" FROM pg_stat_user_tables
      WHERE relname IN ('lesson_completion_accounts', 'lesson_completion_attempts', 'lesson_completion_receipts',
        'trial_ranking_profiles', 'app_users') ORDER BY relname`);
    console.log(JSON.stringify({ ...totals, mismatchedAccounts: mismatched, duplicatedReceipts: duplicated,
      consistent: mismatched === 0 && duplicated === 0 && totals.totalXp === totals.receiptXp, indexes }, null, 2));
  } finally {
    await pool.end();
  }
}

async function lab(count) {
  if (![1, 2, 3].includes(count)) throw new Error('Indica 1, 2 o 3 replicas.');
  const pool = new Pool({ connectionString: databaseUrl('apugo-write-monitor'), max: 1,
    connectionTimeoutMillis: 3000, query_timeout: 3000 });
  const children = [];
  const targets = ports.slice(0, count);
  const served = Object.fromEntries(targets.map(port => [port, 0]));
  let server, timer, next = 0, samplePending = false, maxConnections = 0;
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
    const stop = new Promise(resolve => {
      server = createServer((req, res) => {
        if (req.url === '/__lab/stop' && req.method === 'POST' && req.socket.remoteAddress?.endsWith(loopback)) {
          res.writeHead(204).end();
          resolve();
          return;
        }
        if (!req.url?.startsWith('/api/v1/')) {
          res.writeHead(404).end();
          return;
        }
        const port = targets[next];
        next = (next + 1) % count;
        served[port]++;
        const headers = { ...req.headers, host: `${loopback}:${port}` };
        const upstream = request({ hostname: loopback, port, path: req.url, method: req.method, headers, timeout: 10_000 },
          response => {
            res.writeHead(response.statusCode, { ...response.headers, 'x-apugo-replica': String(port) });
            response.pipe(res);
          });
        upstream.on('timeout', () => upstream.destroy());
        upstream.on('error', () => {
          if (res.headersSent) res.destroy();
          else res.writeHead(502).end();
        });
        res.on('close', () => upstream.destroy());
        req.pipe(upstream);
      });
    });
    server.keepAliveTimeout = 65_000;
    server.listen(front, bind);
    await once(server, 'listening');
    timer = setInterval(async () => {
      if (samplePending) return;
      samplePending = true;
      try {
        const { rows: [{ n }] } = await pool.query(`SELECT count(*)::int AS n FROM pg_stat_activity
          WHERE datname = current_database() AND application_name LIKE 'apugo-write-319%'`);
        maxConnections = Math.max(maxConnections, n);
        console.log(JSON.stringify({ time: new Date().toISOString(), connections: n, maxConnections, served }));
      } catch {
        console.error('Muestra PostgreSQL no disponible.');
      } finally {
        samplePending = false;
      }
    }, 5000);
    console.log(`Laboratorio de escritura listo en http://${bind}:${front}; replicas: ${targets.join(', ')}; ` +
      `Redis: ${redisUrl ? 'si' : 'no'}.`);
    await stop;
    console.log(JSON.stringify({ final: true, replicas: count, redis: Boolean(redisUrl), served, maxConnections }));
  } finally {
    clearInterval(timer);
    server?.close();
    for (const child of children) if (child.connected) child.disconnect();
    await pool.end();
  }
}

try {
  if (process.argv[2] === 'worker') await worker(Number(process.argv[3]));
  else if (process.argv[2] === 'report') await report();
  else await lab(Number(process.argv[2]));
} catch (error) {
  console.error('No se pudo ejecutar el laboratorio de escritura:', error?.message ?? 'error desconocido');
  process.exitCode = 1;
}

import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';
import { postgresSsl } from '../dist/infrastructure/postgres-ssl.js';
import { InvalidIdentityToken } from '../dist/modules/identity/application/ports/identity-verifier.js';

/*
 * Laboratorio de escritura en AWS (infra/aws/lab): la misma API, RDS y cache de
 * la cuenta, con 2000 cuentas sinteticas y sin exponerse a internet.
 *
 *   serve | seed | report | drop
 *
 * Aislamiento: el nombre de la base esta fijo aqui y la cache usa el indice 1,
 * asi que nunca toca los datos ni el ranking reales.
 */
const USERS = 2000;
const LAB = 'apugo_write_scale_test';
const mode = process.argv[2];
if (process.env.APUGO_CONFIRM_LAB !== 'write-scale-aws') throw new Error('Falta APUGO_CONFIRM_LAB.');

const admin = process.env.DATABASE_URL;
const labUrl = new URL(admin);
labUrl.pathname = `/${LAB}`;
const ca = Buffer.from(process.env.DATABASE_SSL_CA_BASE64, 'base64').toString('utf8');
const pool = url => new Pool({ connectionString: url, ...postgresSsl(ca), max: 1 });

async function using(url, work) {
  const db = pool(url);
  try {
    return await work(db);
  } finally {
    await db.end();
  }
}

async function serve() {
  const redis = new URL(process.env.REDIS_URL);
  redis.pathname = '/1';
  const app = await createApp({
    port: 3000, databaseUrl: labUrl.href, databaseSslCa: ca, redisUrl: redis.href,
    allowedOrigins: ['https://lab.invalid'], firebaseProjectId: 'demo-apugo-write',
    lessonCompletionReported: true, production: true,
  }, undefined, {
    verifier: { async verify(token) {
      const match = /^apugo-s3-user-(\d{1,4})$/.exec(token);
      if (!match || Number(match[1]) < 1 || Number(match[1]) > USERS) throw new InvalidIdentityToken();
      return { uid: token };
    } },
  });
  await app.listen(3000, '0.0.0.0');
  console.log('Laboratorio listo.');
}

async function seed() {
  await using(admin, async db => {
    const { rowCount } = await db.query('SELECT 1 FROM pg_database WHERE datname = $1', [LAB]);
    if (!rowCount) await db.query(`CREATE DATABASE ${LAB}`);
  });
  await using(labUrl.href, async db => {
    await migrate(db);
    await db.query(`TRUNCATE lesson_completion_receipts, lesson_completion_attempts, lesson_completion_progress,
      trial_ranking_profiles, lesson_completion_accounts CASCADE`);
    await db.query(`INSERT INTO app_users (id, firebase_uid, status)
      SELECT md5('apugo-s3-user-' || n)::uuid, 'apugo-s3-user-' || n, 'active' FROM generate_series(1, $1::int) n
      ON CONFLICT DO NOTHING`, [USERS]);
    await db.query('ANALYZE');
  });
  console.log('Base de laboratorio lista.');
}

async function report() {
  await using(labUrl.href, async db => {
    const { rows: [totals] } = await db.query(`SELECT
      (SELECT count(*)::int FROM lesson_completion_accounts) AS accounts,
      (SELECT count(*)::int FROM lesson_completion_receipts) AS receipts,
      (SELECT coalesce(sum(total_xp), 0)::text FROM lesson_completion_accounts) AS "totalXp",
      (SELECT coalesce(sum(xp_earned), 0)::text FROM lesson_completion_receipts) AS "receiptXp"`);
    const { rows: [{ mismatched }] } = await db.query(`SELECT count(*)::int AS mismatched
      FROM lesson_completion_accounts a
      LEFT JOIN (SELECT t.user_id, sum(r.xp_earned) AS xp FROM lesson_completion_receipts r
        JOIN lesson_completion_attempts t ON t.id = r.attempt_id GROUP BY t.user_id) s ON s.user_id = a.user_id
      WHERE a.total_xp <> coalesce(s.xp, 0)`);
    console.log(JSON.stringify({ ...totals, mismatchedAccounts: mismatched,
      consistent: mismatched === 0 && totals.totalXp === totals.receiptXp }));
  });
}

async function drop() {
  await using(admin, db => db.query(`DROP DATABASE IF EXISTS ${LAB} WITH (FORCE)`));
  console.log('Base de laboratorio eliminada.');
}

const run = { serve, seed, report, drop }[mode];
if (!run) throw new Error('Uso: serve | seed | report | drop');
try {
  await run();
} catch (error) {
  console.error(`Fallo ${mode}:`, error?.code ?? '', error?.message ?? '');
  process.exit(1);
}

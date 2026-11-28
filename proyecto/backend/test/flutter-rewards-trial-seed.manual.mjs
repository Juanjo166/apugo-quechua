import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { Pool } from 'pg';
import { loadRewardsTrialSeedConfig } from '../dist/infrastructure/rewards-trial-seed-config.js';
import { lessonActivityCalendar } from '../dist/modules/lesson-completion/domain/lesson-activity-calendar.js';

async function ensureUser(auth, fixture, password) {
  let user;
  try {
    user = await auth.getUser(fixture.uid);
  } catch (error) {
    if (error?.code !== 'auth/user-not-found') throw error;
    user = await auth.createUser({ uid: fixture.uid, email: fixture.email, password });
  }
  if (user.email !== fixture.email || user.disabled) throw new Error('Cuenta sintetica incompatible.');
}

async function main() {
  const config = loadRewardsTrialSeedConfig(process.env);
  const fixtures = JSON.parse(await readFile(new URL('./fixtures/flutter-rewards-trial-accounts.v1.json', import.meta.url), 'utf8'));
  const app = initializeApp({ projectId: config.firebaseProjectId, credential: {
    // El emulador acepta este marcador local; no se usa ADC.
    getAccessToken: async () => ({ access_token: 'owner', expires_in: 3600 }),
  } });
  const pool = new Pool({ connectionString: config.databaseUrl, options: '-c search_path=public', max: 1,
    connectionTimeoutMillis: 3000, statement_timeout: 5000 });
  try {
    const auth = getAuth(app);
    for (const fixture of fixtures) await ensureUser(auth, fixture, config.password);
    const sql = await pool.connect();
    try {
      await sql.query('BEGIN');
      const now = new Date();
      const { dayKey, weekKey } = lessonActivityCalendar(now, null, 0);
      for (const fixture of fixtures) {
        await sql.query('INSERT INTO app_users (id,firebase_uid) VALUES ($1,$2) ON CONFLICT (firebase_uid) DO NOTHING',
          [randomUUID(), fixture.uid]);
        const { rows: [account] } = await sql.query('SELECT id,status,role FROM app_users WHERE firebase_uid=$1 FOR UPDATE', [fixture.uid]);
        if (account.status !== 'active' || account.role !== 'student') throw new Error('Cuenta SQL incompatible.');
        const result = await sql.query(`INSERT INTO lesson_completion_accounts
          (user_id,source_updated_at,total_xp,weekly_xp,weekly_xp_week,crowns,streak,perfect_lessons)
          VALUES ($1,$2,$3,$4,$5,0,0,0) ON CONFLICT (user_id) DO NOTHING`,
        [account.id, now, fixture.totalXp, fixture.weeklyXp, weekKey]);
        if (result.rowCount === 1) {
          await sql.query('INSERT INTO practice_reward_state VALUES ($1,$2,$3,0)', [account.id, dayKey, fixture.practiceXp]);
          await sql.query('INSERT INTO trial_ranking_profiles VALUES ($1,$2,$3)', [account.id, randomUUID(), fixture.alias]);
        } else {
          const existing = await sql.query(`SELECT 1 FROM practice_reward_state JOIN trial_ranking_profiles USING (user_id)
            WHERE user_id=$1`, [account.id]);
          if (existing.rowCount !== 1) throw new Error('Inscripcion previa incompleta.');
        }
      }
      await sql.query('COMMIT');
    } catch (error) {
      await sql.query('ROLLBACK');
      throw error;
    } finally {
      sql.release();
    }
    console.info('Dos cuentas sinteticas listas. Los saldos y claves existentes se conservaron.');
  } finally {
    await Promise.all([pool.end(), deleteApp(app)]);
  }
}

main().catch(() => {
  console.error('No se pudo preparar el laboratorio. Revisa la configuracion local, Auth Emulator y las migraciones.');
  process.exitCode = 1;
});

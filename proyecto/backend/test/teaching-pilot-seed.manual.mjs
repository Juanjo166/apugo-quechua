import { readFile } from 'node:fs/promises';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { Pool } from 'pg';
import { loadConfig } from '../dist/infrastructure/config.js';
import { teachingWriteLock } from '../dist/modules/teaching-pilot/application/administration.js';

async function main() {
  const config = loadConfig(process.env);
  const password = process.env.TEACHING_PILOT_PASSWORD;
  if (!config.teachingPilot || process.env.CONFIRM_TEACHING_PILOT !== config.firebaseProjectId ||
      !password || password.length < 8 || password.length > 64) throw new Error('Configuracion no valida.');
  const fixture = JSON.parse(await readFile(new URL('../../specs/007-teacher-administration/fixtures.json', import.meta.url)));
  if (fixture.projectId !== config.firebaseProjectId) throw new Error('Proyecto del fixture incorrecto.');
  const firebase = initializeApp({ projectId: config.firebaseProjectId, credential: {
    getAccessToken: async () => ({ access_token: 'owner', expires_in: 300 }),
  } });
  const pool = new Pool({ connectionString: config.databaseUrl, max: 1, connectionTimeoutMillis: 3000,
    statement_timeout: 5000, options: '-c search_path=public' });
  try {
    const auth = getAuth(firebase);
    const sql = await pool.connect();
    try {
      await sql.query('BEGIN');
      await sql.query('SELECT pg_advisory_xact_lock($1::bigint)', [teachingWriteLock]);
      const seen = await sql.query('SELECT user_id FROM teaching_pilot_accounts');
      if (seen.rowCount && (seen.rowCount !== fixture.accounts.length ||
          seen.rows.some(row => !fixture.accounts.some(a => a.id === row.user_id)))) throw new Error('Inscripcion incompatible.');
      for (const a of fixture.accounts) {
        const uid = 'synthetic-' + a.key;
        const email = a.key.toLowerCase() + '@teaching.apugo.invalid';
        const { rows } = await sql.query('SELECT id, firebase_uid FROM app_users WHERE id=$1 OR firebase_uid=$2', [a.id, uid]);
        if (seen.rowCount ? rows.length !== 1 || rows[0].id !== a.id || rows[0].firebase_uid !== uid : rows.length !== 0) {
          throw new Error('Colision SQL.');
        }
        let user;
        try { user = await auth.getUser(uid); } catch (error) {
          if (error?.code !== 'auth/user-not-found') throw error;
          user = await auth.createUser({ uid, email, password });
        }
        if (user.email !== email || user.disabled) throw new Error('Colision Auth.');
        if (!seen.rowCount) {
          await sql.query('INSERT INTO app_users(id,firebase_uid,role,status) VALUES ($1,$2,$3,$4)', [a.id, uid, a.role, a.status]);
          await sql.query('INSERT INTO teaching_pilot_accounts(user_id) VALUES ($1)', [a.id]);
        }
      }
      if (!seen.rowCount) {
        const ids = new Map(fixture.accounts.map(a => [a.key, a.id]));
        for (const g of fixture.groups) {
          await sql.query('INSERT INTO teaching_pilot_groups (id,teacher_id,name,active) VALUES ($1,$2,$3,$4)',
            [g.id, ids.get(g.teacher), g.key, g.active]);
          for (const member of g.members) {
            await sql.query('INSERT INTO teaching_pilot_members VALUES ($1,$2)', [g.id, ids.get(member)]);
          }
        }
        for (const p of fixture.progress) {
          const userId = ids.get(p.student);
          await sql.query(`INSERT INTO lesson_progress_snapshots (user_id,source_updated_at)
            VALUES ($1,$2) ON CONFLICT (user_id) DO NOTHING`, [userId, p.sourceUpdatedAt]);
          await sql.query(`INSERT INTO lesson_progress_entries
            (user_id,lesson_id,is_completed,best_score,times_completed,progress_percent,is_perfect)
            VALUES ($1,$2,false,0,0,$3,false)`, [userId, p.lessonId, p.progressPercent]);
        }
      }
      await sql.query('COMMIT');
    } catch (error) {
      await sql.query('ROLLBACK');
      throw error;
    } finally {
      sql.release();
    }
    console.info('Piloto sintetico listo; no se restablecieron claves ni permisos existentes.');
  } finally {
    await Promise.all([pool.end(), deleteApp(firebase)]);
  }
}
main().catch(() => {
  console.error('No se pudo preparar el piloto local. Revisa configuracion, esquema, Auth Emulator y colisiones.');
  process.exitCode = 1;
});

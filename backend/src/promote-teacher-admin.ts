import { randomUUID } from 'node:crypto';
import { applicationDefault, deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { Pool } from 'pg';

/**
 * Operacion puntual, no automatizada: da un rol e inscripcion en el modulo
 * docente (Postgres) a una cuenta real de Firebase (apugo-a6a3e) para poder
 * probar el modulo integrado con identidades reales, sin cuentas sinteticas
 * ni Auth Emulator. No crea la cuenta en Firebase ni la modifica: solo busca
 * su UID por correo.
 */
async function main(): Promise<void> {
  const [email, role] = process.argv.slice(2);
  if (process.env.CONFIRM_TEACHER_PROMOTION !== 'apugo-a6a3e' || process.env.NODE_ENV === 'production' ||
      !email || (role !== 'admin' && role !== 'teacher' && role !== 'student') || process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    console.error('Uso: CONFIRM_TEACHER_PROMOTION=apugo-a6a3e DATABASE_URL=... node dist/promote-teacher-admin.js <correo> <admin|teacher|student>');
    process.exitCode = 1;
    return;
  }
  const databaseUrl = process.env.DATABASE_URL;
  if (!databaseUrl) {
    console.error('DATABASE_URL es obligatorio (la base de desarrollo local, no una de prueba descartable).');
    process.exitCode = 1;
    return;
  }
  const app = initializeApp({ projectId: 'apugo-a6a3e', credential: applicationDefault() }, `promote-${randomUUID()}`);
  const pool = new Pool({ connectionString: databaseUrl, max: 1, connectionTimeoutMillis: 5000 });
  try {
    const user = await getAuth(app).getUserByEmail(email);
    const sql = await pool.connect();
    try {
      await sql.query('BEGIN');
      await sql.query(
        `INSERT INTO app_users (id, firebase_uid, role, status) VALUES ($1, $2, $3, 'active')
         ON CONFLICT (firebase_uid) DO UPDATE SET role = EXCLUDED.role, status = 'active'`,
        [randomUUID(), user.uid, role],
      );
      const { rows: [account] } = await sql.query<{ id: string }>(
        'SELECT id FROM app_users WHERE firebase_uid = $1', [user.uid],
      );
      await sql.query(
        'INSERT INTO teaching_pilot_accounts (user_id) VALUES ($1) ON CONFLICT (user_id) DO NOTHING',
        [account.id],
      );
      await sql.query('COMMIT');
      console.info(`Cuenta ${user.uid} (${email}) ahora tiene rol '${role}' en el modulo docente local.`);
    } catch (error) {
      await sql.query('ROLLBACK');
      throw error;
    } finally {
      sql.release();
    }
  } finally {
    await pool.end();
    await deleteApp(app);
  }
}

main().catch(error => {
  console.error('No se pudo promover la cuenta:', error instanceof Error ? error.message : error);
  process.exitCode = 1;
});

import { PoolClient } from 'pg';
import { DatabaseService } from '../../../infrastructure/database.service.js';
import { Role } from '../../identity/domain/account.js';
import { PilotError, teachingWriteLock } from '../application/administration.js';

export class TeachingTransactions {
  constructor(private readonly sql: Pick<DatabaseService, 'connect'>) {}

  /** Las lecturas se reintentan una vez si la conexion falla (el pooler de
   * Supabase puede cerrar conexiones inactivas); las escrituras no. */
  protected async run<T>(uid: string, role: Role, write: boolean, action: (db: PoolClient, actor: string) => Promise<T>) {
    try {
      return await this.runOnce(uid, role, write, action);
    } catch (error) {
      if (write || !(error instanceof PilotError) || error.code !== 'database_unavailable') throw error;
      return this.runOnce(uid, role, write, action);
    }
  }

  private async runOnce<T>(uid: string, role: Role, write: boolean, action: (db: PoolClient, actor: string) => Promise<T>) {
    let db: PoolClient | undefined;
    let broken = false;
    try {
      db = await this.sql.connect();
      await db.query(write ? 'BEGIN ISOLATION LEVEL READ COMMITTED' : 'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
      if (write) await db.query('SELECT pg_advisory_xact_lock($1::bigint)', [teachingWriteLock]);
      const result = await db.query<{ id: string }>(`SELECT a.id FROM app_users a
        JOIN teaching_pilot_accounts p ON p.user_id=a.id WHERE a.firebase_uid=$1 AND a.role=$2 AND a.status='active'`, [uid, role]);
      const actor = result.rows[0]?.id;
      if (!actor) throw new PilotError('forbidden');
      const output = await action(db, actor);
      await db.query('COMMIT');
      return output;
    } catch (error) {
      if (db) {
        try { await db.query('ROLLBACK'); } catch { broken = true; }
      }
      if (error instanceof PilotError) throw error;
      throw new PilotError('database_unavailable');
    } finally {
      db?.release(broken);
    }
  }

  /** Escritura de la propia cuenta sin exigir inscripcion previa (SDD-011): la
   * usa quien elige ser profesor o estudiante. Requiere cuenta activa. */
  protected async runSelf<T>(uid: string, action: (db: PoolClient, self: { id: string; role: Role }) => Promise<T>) {
    let db: PoolClient | undefined;
    let broken = false;
    try {
      db = await this.sql.connect();
      await db.query('BEGIN ISOLATION LEVEL READ COMMITTED');
      await db.query('SELECT pg_advisory_xact_lock($1::bigint)', [teachingWriteLock]);
      const { rows: [self] } = await db.query<{ id: string; role: Role }>(
        `SELECT id, role FROM app_users WHERE firebase_uid=$1 AND status='active' FOR UPDATE`, [uid]);
      if (!self) throw new PilotError('forbidden');
      const output = await action(db, self);
      await db.query('COMMIT');
      return output;
    } catch (error) {
      if (db) {
        try { await db.query('ROLLBACK'); } catch { broken = true; }
      }
      if (error instanceof PilotError) throw error;
      throw new PilotError('database_unavailable');
    } finally {
      db?.release(broken);
    }
  }

  /** A diferencia de run(), no exige un rol concreto: cualquier cuenta autenticada
   * puede preguntar su propio rol, y no tener ninguno no es un error. */
  protected async identify(uid: string): Promise<Role | null> {
    let db: PoolClient | undefined;
    let broken = false;
    try {
      db = await this.sql.connect();
      await db.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
      const { rows: [row] } = await db.query<{ role: Role }>(`SELECT a.role FROM app_users a
        JOIN teaching_pilot_accounts p ON p.user_id=a.id WHERE a.firebase_uid=$1 AND a.status='active'`, [uid]);
      await db.query('COMMIT');
      return row?.role ?? null;
    } catch {
      if (db) {
        try { await db.query('ROLLBACK'); } catch { broken = true; }
      }
      throw new PilotError('database_unavailable');
    } finally {
      db?.release(broken);
    }
  }
}

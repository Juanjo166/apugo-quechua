import { PoolClient } from 'pg';
import { DatabaseService } from '../../../infrastructure/database.service.js';
import { Role } from '../../identity/domain/account.js';
import { PilotError, teachingWriteLock } from '../application/administration.js';

export class TeachingTransactions {
  constructor(private readonly sql: Pick<DatabaseService, 'connect'>) {}

  protected async run<T>(uid: string, role: Role, write: boolean, action: (db: PoolClient, actor: string) => Promise<T>) {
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
}

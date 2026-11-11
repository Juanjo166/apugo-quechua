import { randomUUID } from 'node:crypto';
import { QueryResult, QueryResultRow } from 'pg';
import { AccountRepository } from '../application/ports/account.repository.js';
import { Account, Role, AccountStatus } from '../domain/account.js';
import { AccountStorageUnavailable } from '../application/ports/account-storage-error.js';

export interface SqlExecutor {
  query<T extends QueryResultRow>(text: string, values?: unknown[]): Promise<QueryResult<T>>;
}

interface AccountRow extends QueryResultRow {
  id: string;
  role: Role;
  status: AccountStatus;
  created_at: Date;
}

function toAccount(row: AccountRow): Account {
  return { id: row.id, role: row.role, status: row.status, createdAt: row.created_at };
}

export class PostgresAccountRepository implements AccountRepository {
  constructor(private readonly sql: SqlExecutor) {}

  async findByFirebaseUid(uid: string): Promise<Account | null> {
    const result = await this.query<AccountRow>(
      'SELECT id, role, status, created_at FROM app_users WHERE firebase_uid = $1', [uid],
    );
    return result.rows[0] ? toAccount(result.rows[0]) : null;
  }

  async provision(uid: string): Promise<Account> {
    await this.query(
      `INSERT INTO app_users (id, firebase_uid) VALUES ($1, $2)
       ON CONFLICT (firebase_uid) DO NOTHING`, [randomUUID(), uid],
    );
    // Una segunda sentencia obtiene un snapshot nuevo tras esperar al INSERT
    // concurrente; una CTE unica puede no ver la fila que causo el conflicto.
    const account = await this.findByFirebaseUid(uid);
    if (!account) throw new Error('No se pudo recuperar la cuenta aprovisionada.');
    return account;
  }

  private async query<T extends QueryResultRow>(text: string, values: unknown[]): Promise<QueryResult<T>> {
    try {
      return await this.sql.query<T>(text, values);
    } catch (error) {
      const code = error !== null && typeof error === 'object' && 'code' in error ? error.code : undefined;
      const message = error instanceof Error ? error.message : '';
      // Restricciones o SQL incorrecto son errores internos, no una caida de DB.
      if ((typeof code === 'string' && (
        code.startsWith('08') || ['53300', '53400', '57P01', '57P02', '57P03', '57014',
          'ECONNREFUSED', 'ECONNRESET', 'ETIMEDOUT', 'EPIPE', 'ENOTFOUND', 'EHOSTUNREACH'].includes(code)
      )) || /^(Connection terminated|Connection terminated unexpectedly|Connection terminated due to connection timeout|timeout exceeded when trying to connect|Query read timeout|Cannot use a pool after calling end)/.test(message)) {
        throw new AccountStorageUnavailable();
      }
      throw error;
    }
  }
}

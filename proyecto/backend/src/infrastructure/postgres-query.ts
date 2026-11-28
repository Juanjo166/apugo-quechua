import type { QueryResult, QueryResultRow } from 'pg';

export interface SqlExecutor {
  query<T extends QueryResultRow>(text: string, values?: unknown[]): Promise<QueryResult<T>>;
}

export function postgresErrorCode(error: unknown): string | undefined {
  if (error !== null && typeof error === 'object' && 'code' in error && typeof error.code === 'string') {
    return error.code;
  }
}

export function isPostgresUnavailable(error: unknown): boolean {
  const code = postgresErrorCode(error);
  const message = error instanceof Error ? error.message : '';
  // Errores de SQL o restricciones no equivalen a una caida de DB.
  return (code !== undefined && (
    code.startsWith('08') || ['53300', '53400', '57P01', '57P02', '57P03', '57014',
      'ECONNREFUSED', 'ECONNRESET', 'ETIMEDOUT', 'EPIPE', 'ENOTFOUND', 'EHOSTUNREACH'].includes(code)
  )) || /^(Connection terminated|timeout exceeded when trying to connect|Query read timeout|Cannot use a pool after calling end)/.test(message);
}

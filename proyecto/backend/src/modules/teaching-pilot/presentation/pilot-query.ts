import { PilotError } from '../application/administration.js';

export function cursor(query: Record<string, unknown>, allowed = true): string | undefined {
  const keys = Object.keys(query);
  if (!keys.length) return;
  if (!allowed || keys.length !== 1 || typeof query.cursor !== 'string' || !query.cursor || query.cursor.length > 512) {
    throw new PilotError('bad_request');
  }
  return query.cursor;
}

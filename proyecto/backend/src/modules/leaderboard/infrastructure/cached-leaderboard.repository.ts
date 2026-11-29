import type { SharedCache } from '../../../infrastructure/shared-cache.js';
import type { LeaderboardEntry, LeaderboardRepository } from '../application/leaderboard.js';
import type { LeaderboardRow } from './postgres-leaderboard.repository.js';

/** Todas las vistas del ranking viven en un hash; borrarlo invalida todo. */
export const LEADERBOARD_CACHE_KEY = 'apugo:leaderboard:v1';
export const LEADERBOARD_CACHE_TTL_MS = 15_000;

export interface LeaderboardRowSource {
  rows(weekStart: string | null, limit: number): Promise<readonly LeaderboardRow[]>;
}

/**
 * Cache-aside del ranking en Redis. Guarda filas independientes de quien
 * consulta (con el ID interno, que no sale de la infraestructura) y calcula
 * `isMe` por solicitud. Las escrituras de XP o alias llaman a `invalidate`.
 */
export class CachedLeaderboardRepository implements LeaderboardRepository {
  constructor(private readonly source: LeaderboardRowSource, private readonly cache: SharedCache,
    private readonly ttlMs = LEADERBOARD_CACHE_TTL_MS) {}

  async top(viewerId: string, weekStart: string | null, limit: number): Promise<LeaderboardEntry[]> {
    const field = `${weekStart ?? 'all'}:${limit}`;
    let rows = parseRows(await this.cache.hashGet(LEADERBOARD_CACHE_KEY, field));
    if (!rows) {
      rows = [...await this.source.rows(weekStart, limit)];
      await this.cache.hashSet(LEADERBOARD_CACHE_KEY, field, JSON.stringify(rows), this.ttlMs);
    }
    return rows.map(({ userId, ...entry }) => ({ ...entry, isMe: userId === viewerId }));
  }

  invalidate(): Promise<void> {
    return this.cache.delete(LEADERBOARD_CACHE_KEY);
  }
}

function parseRows(raw: string | null): LeaderboardRow[] | null {
  if (!raw) return null;
  try {
    const rows: unknown = JSON.parse(raw);
    const valid = Array.isArray(rows) && rows.every(row => row && typeof row === 'object' &&
      typeof row.userId === 'string' && typeof row.rankingId === 'string' && typeof row.displayName === 'string' &&
      typeof row.xp === 'string' && Number.isInteger(row.streak));
    return valid ? rows as LeaderboardRow[] : null;
  } catch {
    return null;
  }
}

import type { SharedCache } from '../../../infrastructure/shared-cache.js';
import type { LeaderboardEntry, LeaderboardRepository } from '../application/leaderboard.js';
import type { LeaderboardRow } from './postgres-leaderboard.repository.js';

/** Todas las vistas del ranking viven en un hash; su vencimiento invalida todo. */
export const LEADERBOARD_CACHE_KEY = 'apugo:leaderboard:v1';
export const LEADERBOARD_CACHE_TTL_MS = 15_000;
/** Retraso maximo con el que una escritura de XP o alias aparece en el ranking. */
export const LEADERBOARD_REFRESH_MS = 1000;

export interface LeaderboardRowSource {
  rows(weekStart: string | null, limit: number): Promise<readonly LeaderboardRow[]>;
}

/**
 * Cache-aside del ranking en Redis. Guarda filas independientes de quien
 * consulta (con el ID interno, que no sale de la infraestructura) y calcula
 * `isMe` por solicitud. Las escrituras de XP o alias llaman a `invalidate`,
 * que no borra la vista: la hace vencer en un segundo. Borrarla en cada leccion
 * anulaba la cache con carga, porque casi toda lectura volvia a PostgreSQL.
 */
export class CachedLeaderboardRepository implements LeaderboardRepository {
  /** Consultas en curso: varias lecturas simultaneas comparten una sola. */
  private readonly loading = new Map<string, Promise<LeaderboardRow[]>>();

  constructor(private readonly source: LeaderboardRowSource, private readonly cache: SharedCache,
    private readonly ttlMs = LEADERBOARD_CACHE_TTL_MS) {}

  async top(viewerId: string, weekStart: string | null, limit: number): Promise<LeaderboardEntry[]> {
    const field = `${weekStart ?? 'all'}:${limit}`;
    const rows = parseRows(await this.cache.hashGet(LEADERBOARD_CACHE_KEY, field)) ??
      await this.load(field, weekStart, limit);
    return rows.map(({ userId, ...entry }) => ({ ...entry, isMe: userId === viewerId }));
  }

  invalidate(): Promise<void> {
    return this.cache.expireWithin(LEADERBOARD_CACHE_KEY, LEADERBOARD_REFRESH_MS);
  }

  private load(field: string, weekStart: string | null, limit: number): Promise<LeaderboardRow[]> {
    const current = this.loading.get(field);
    if (current) return current;
    const query = (async () => {
      const rows = [...await this.source.rows(weekStart, limit)];
      await this.cache.hashSet(LEADERBOARD_CACHE_KEY, field, JSON.stringify(rows), this.ttlMs);
      return rows;
    })().finally(() => this.loading.delete(field));
    this.loading.set(field, query);
    return query;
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

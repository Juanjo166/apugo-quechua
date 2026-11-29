import { isPostgresUnavailable, postgresErrorCode } from '../../../infrastructure/postgres-query.js';
import type { SqlExecutor } from '../../../infrastructure/postgres-query.js';
import { LeaderboardStorageUnavailable } from '../application/leaderboard.js';
import type { LeaderboardEntry, LeaderboardRepository } from '../application/leaderboard.js';

const activeProfiles = `FROM lesson_completion_accounts a
  JOIN app_users u ON u.id = a.user_id AND u.status = 'active'
  JOIN trial_ranking_profiles p ON p.user_id = a.user_id`;
const publicFields = `p.ranking_id AS "rankingId", btrim(p.display_name) AS "displayName", a.streak, a.user_id = $1 AS "isMe"`;

export const leaderboardQueries = {
  all: `SELECT ${publicFields}, a.total_xp::text AS xp ${activeProfiles}
    ORDER BY a.total_xp DESC, p.ranking_id LIMIT $2`,
  weekly: `SELECT ${publicFields}, a.weekly_xp::text AS xp ${activeProfiles}
    WHERE a.weekly_xp_week = $2 AND a.weekly_xp > 0
    ORDER BY a.weekly_xp DESC, p.ranking_id LIMIT $3`,
};

/** Filas sin `isMe`, con el ID interno, para la cache compartida (nunca se envian al cliente). */
export interface LeaderboardRow extends Omit<LeaderboardEntry, 'isMe'> {
  readonly userId: string;
}
const rowFields = `p.ranking_id AS "rankingId", btrim(p.display_name) AS "displayName", a.streak, a.user_id AS "userId"`;
export const leaderboardRowQueries = {
  all: `SELECT ${rowFields}, a.total_xp::text AS xp ${activeProfiles}
    ORDER BY a.total_xp DESC, p.ranking_id LIMIT $1`,
  weekly: `SELECT ${rowFields}, a.weekly_xp::text AS xp ${activeProfiles}
    WHERE a.weekly_xp_week = $1 AND a.weekly_xp > 0
    ORDER BY a.weekly_xp DESC, p.ranking_id LIMIT $2`,
};

export class PostgresLeaderboardRepository implements LeaderboardRepository {
  constructor(private readonly sql: SqlExecutor) {}

  async top(viewerId: string, weekStart: string | null, limit: number) {
    try {
      const { rows } = weekStart === null
        ? await this.sql.query<LeaderboardEntry>(leaderboardQueries.all, [viewerId, limit])
        : await this.sql.query<LeaderboardEntry>(leaderboardQueries.weekly, [viewerId, weekStart, limit]);
      return rows;
    } catch (error) {
      if (isPostgresUnavailable(error) || postgresErrorCode(error) === '42P01') throw new LeaderboardStorageUnavailable();
      throw error;
    }
  }

  /** Mismo orden y filtros que `top`, independiente de quien consulta. */
  async rows(weekStart: string | null, limit: number): Promise<LeaderboardRow[]> {
    try {
      const { rows } = weekStart === null
        ? await this.sql.query<LeaderboardRow>(leaderboardRowQueries.all, [limit])
        : await this.sql.query<LeaderboardRow>(leaderboardRowQueries.weekly, [weekStart, limit]);
      return rows;
    } catch (error) {
      if (isPostgresUnavailable(error) || postgresErrorCode(error) === '42P01') throw new LeaderboardStorageUnavailable();
      throw error;
    }
  }
}

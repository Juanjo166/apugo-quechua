import { randomUUID } from 'node:crypto';
import type { Pool, PoolClient } from 'pg';
import { isPostgresUnavailable, postgresErrorCode } from '../../../infrastructure/postgres-query.js';
import { PostgresTrialXpBalance } from '../../rewards/infrastructure/postgres-trial-xp-balance.js';
import { LeaderboardStorageUnavailable } from '../application/leaderboard.js';
import type { RankingProfile, RankingProfileRejection, RankingProfileRepository } from '../application/ranking-profile.js';

export class PostgresRankingProfileRepository implements RankingProfileRepository {
  constructor(private readonly pool: Pick<Pool, 'connect'>) {}

  async save(verifiedUid: string, displayName: string): Promise<RankingProfile | RankingProfileRejection> {
    let client: PoolClient | undefined;
    let discard = false;
    try {
      client = await this.pool.connect();
      await client.query('BEGIN ISOLATION LEVEL READ COMMITTED');
      const lock = await PostgresTrialXpBalance.lock(client, verifiedUid, { enroll: true });
      if (lock.kind !== 'locked') {
        await client.query('ROLLBACK');
        return lock.kind === 'trial_disabled' ? 'profile_not_initialized' : lock.kind;
      }
      const { rows: [profile] } = await client.query<RankingProfile>(`INSERT INTO trial_ranking_profiles
        (user_id, ranking_id, display_name) VALUES ($1, $2, $3)
        ON CONFLICT (user_id) DO UPDATE SET display_name = EXCLUDED.display_name
        RETURNING ranking_id AS "rankingId", display_name AS "displayName"`,
      [lock.balance.userId, randomUUID(), displayName]);
      await client.query('COMMIT');
      return profile;
    } catch (error) {
      await client?.query('ROLLBACK').catch(() => { discard = true; });
      if (isPostgresUnavailable(error) || postgresErrorCode(error) === '42P01') throw new LeaderboardStorageUnavailable();
      throw error;
    } finally {
      client?.release(discard);
    }
  }
}

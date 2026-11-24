import type { Pool, PoolClient } from 'pg';
import { isPostgresUnavailable, postgresErrorCode } from '../../../infrastructure/postgres-query.js';
import { ActivityRewardRejected, ActivityRewardUnavailable } from '../application/activity-rewards.js';
import type { ActivityAttempt, ActivityKind, ActivityReceipt, ActivityStore, ActivityTransaction, TimedAnswer } from '../application/activity-rewards.js';
import { PostgresTrialXpBalance } from './postgres-trial-xp-balance.js';
import type { TrialXpCredit } from './postgres-trial-xp-balance.js';

class PostgresActivityTransaction implements ActivityTransaction {
  constructor(private readonly sql: PoolClient, private readonly balance: PostgresTrialXpBalance) {}
  get streak() { return this.balance.streak; }
  get lastActivityAt() { return this.balance.lastActivityAt; }
  credit(write: TrialXpCredit) { return this.balance.credit(write); }

  async insertAttempt(attempt: ActivityAttempt) {
    const { rows: [recent] } = await this.sql.query<{ total: number }>(`SELECT count(*)::int AS total FROM (
      SELECT 1 FROM activity_reward_attempts WHERE user_id=$1 AND started_at > $2::timestamptz - INTERVAL '1 minute' LIMIT 20
    ) AS recent`, [this.balance.userId, attempt.startedAt]);
    if (recent.total === 20) throw new ActivityRewardRejected('trial_rate_limited');
    await this.sql.query(`INSERT INTO activity_reward_attempts
      (id,user_id,kind,practice_mode,dialogue_id,content_version,policy_version,started_at,play_ends_at,expires_at)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`, [attempt.id, this.balance.userId, attempt.kind,
      attempt.kind === 'practice' ? attempt.mode : null, attempt.kind === 'dialogue' ? attempt.dialogueId : null,
      attempt.version, attempt.policyVersion, attempt.startedAt, attempt.playEndsAt, attempt.expiresAt]);
  }

  async lockAttempt(kind: ActivityKind, attemptId: string) {
    const { rows: [attempt] } = await this.sql.query<ActivityAttempt>(`SELECT id, kind, practice_mode AS mode, dialogue_id AS "dialogueId",
      content_version AS version, policy_version AS "policyVersion", started_at AS "startedAt", play_ends_at AS "playEndsAt",
      expires_at AS "expiresAt" FROM activity_reward_attempts WHERE id=$1 AND user_id=$2 AND kind=$3 FOR UPDATE`,
    [attemptId, this.balance.userId, kind]);
    return attempt ?? null;
  }

  async readReceipt(attempt: ActivityAttempt) {
    const { rows: [receipt] } = await this.sql.query<ActivityReceipt>(`SELECT kind, answers_hash AS "answersHash", confirmed_at AS "confirmedAt",
      score, xp_earned AS "xpEarned", remaining_today AS "remainingToday", first_completion AS "firstCompletion",
      to_char(first_completed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS "firstCompletedAt"
      FROM activity_reward_receipts WHERE attempt_id=$1`, [attempt.id]);
    return receipt ?? null;
  }

  async insertReceipt(attempt: ActivityAttempt, receipt: ActivityReceipt) {
    await this.sql.query(`INSERT INTO activity_reward_receipts
      (attempt_id,kind,answers_hash,confirmed_at,score,xp_earned,remaining_today,first_completion,first_completed_at)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`, [attempt.id, receipt.kind, receipt.answersHash, receipt.confirmedAt, receipt.score,
      receipt.xpEarned, receipt.kind === 'practice' ? receipt.remainingToday : null,
      receipt.kind === 'dialogue' ? receipt.firstCompletion : null, receipt.kind === 'dialogue' ? receipt.firstCompletedAt : null]);
  }

  async timedAnswers(attempt: ActivityAttempt) {
    return (await this.sql.query<TimedAnswer>(`SELECT sequence, exercise_id AS "exerciseId", option_id AS "optionId",
      accepted_at AS "acceptedAt" FROM timed_practice_answers WHERE attempt_id=$1 ORDER BY sequence`, [attempt.id])).rows;
  }

  async insertTimedAnswer(attempt: ActivityAttempt, answer: TimedAnswer) {
    await this.sql.query(`INSERT INTO timed_practice_answers (attempt_id,sequence,exercise_id,option_id,accepted_at)
      VALUES ($1,$2,$3,$4,$5)`, [attempt.id, answer.sequence, answer.exerciseId, answer.optionId, answer.acceptedAt]);
  }

  async practiceUsed(dayKey: string) {
    const { rows: [state] } = await this.sql.query<{ xp_used: number }>(
      'SELECT xp_used FROM practice_reward_state WHERE user_id=$1 AND practice_day=$2', [this.balance.userId, dayKey]);
    return state?.xp_used ?? 0;
  }

  async recordPractice(dayKey: string, xpEarned: number) {
    await this.sql.query(`INSERT INTO practice_reward_state (user_id,practice_day,xp_used,sessions_completed) VALUES ($1,$2,$3,1)
      ON CONFLICT (user_id) DO UPDATE SET practice_day=EXCLUDED.practice_day,
        xp_used=(CASE WHEN practice_reward_state.practice_day=EXCLUDED.practice_day THEN practice_reward_state.xp_used ELSE 0 END)+EXCLUDED.xp_used,
        sessions_completed=practice_reward_state.sessions_completed+1`, [this.balance.userId, dayKey, xpEarned]);
  }

  async dialogueFirstCompletedAt(dialogueId: number) {
    const { rows: [row] } = await this.sql.query<{ completed: string }>(`SELECT
      to_char(first_completed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS completed
      FROM dialogue_first_completions WHERE user_id=$1 AND dialogue_id=$2`, [this.balance.userId, dialogueId]);
    return row?.completed ?? null;
  }

  async recordDialogue(dialogueId: number, confirmedAt: Date) {
    await this.sql.query(`INSERT INTO dialogue_first_completions (user_id,dialogue_id,first_completed_at) VALUES ($1,$2,$3)`,
      [this.balance.userId, dialogueId, confirmedAt]);
  }
}

export class PostgresActivityStore implements ActivityStore {
  constructor(private readonly pool: Pick<Pool, 'connect'>) {}
  async forAccount<T>(uid: string, work: (tx: ActivityTransaction) => Promise<T>): Promise<T> {
    let client: PoolClient | undefined;
    let discard = false;
    try {
      client = await this.pool.connect();
      await client.query('BEGIN ISOLATION LEVEL READ COMMITTED');
      const lock = await PostgresTrialXpBalance.lock(client, uid);
      if (lock.kind !== 'locked') throw new ActivityRewardRejected(lock.kind);
      const result = await work(new PostgresActivityTransaction(client, lock.balance));
      await client.query('COMMIT');
      return result;
    } catch (error) {
      await client?.query('ROLLBACK').catch(() => { discard = true; });
      if (isPostgresUnavailable(error) || postgresErrorCode(error) === '42P01') throw new ActivityRewardUnavailable();
      throw error;
    } finally {
      client?.release(discard);
    }
  }
}

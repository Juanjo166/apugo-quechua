import type { Pool, PoolClient } from 'pg';
import { isPostgresUnavailable, postgresErrorCode } from '../../../infrastructure/postgres-query.js';
import { LessonAttemptRejected, LessonCompletionUnavailable } from '../application/lesson-attempts.js';
import type {
  CompletionWrite, LessonAttempt, LessonCompletionStore, LessonCompletionTransaction, StoredLessonReceipt,
} from '../application/lesson-attempts.js';

interface TrialAccount {
  streak: number;
  lastActivityAt: Date | null;
}

class PostgresCompletionTransaction implements LessonCompletionTransaction {
  constructor(private readonly sql: PoolClient, private readonly userId: string, private readonly account: TrialAccount) {}

  get streak() { return this.account.streak; }
  get lastActivityAt() { return this.account.lastActivityAt; }

  async insertAttempt(attempt: LessonAttempt): Promise<void> {
    const { rows: [recent] } = await this.sql.query<{ total: number }>(`SELECT count(*)::int AS total FROM (
      SELECT 1 FROM lesson_completion_attempts WHERE user_id = $1 AND started_at > $2::timestamptz - INTERVAL '1 minute' LIMIT 20
    ) AS recent`, [this.userId, attempt.startedAt]);
    if (recent.total === 20) throw new LessonAttemptRejected('trial_rate_limited');
    await this.sql.query(`INSERT INTO lesson_completion_attempts
      (id, user_id, lesson_id, exercise_version, policy_version, started_at, expires_at) VALUES ($1,$2,$3,$4,$5,$6,$7)`,
    [attempt.id, this.userId, attempt.lessonId, attempt.exerciseVersion, attempt.policyVersion, attempt.startedAt, attempt.expiresAt]);
  }

  async lockAttempt(attemptId: string): Promise<LessonAttempt | null> {
    const { rows: [row] } = await this.sql.query<LessonAttempt>(`SELECT id, lesson_id AS "lessonId",
      exercise_version AS "exerciseVersion", policy_version AS "policyVersion", started_at AS "startedAt", expires_at AS "expiresAt"
      FROM lesson_completion_attempts WHERE id = $1 AND user_id = $2 FOR UPDATE`, [attemptId, this.userId]);
    return row ?? null;
  }

  async findReceipt(attemptId: string): Promise<StoredLessonReceipt | null> {
    const { rows: [row] } = await this.sql.query<StoredLessonReceipt>(`SELECT r.answers_hash AS "answersHash",
      r.confirmed_at AS "confirmedAt", r.score, r.xp_earned AS "xpEarned", r.first_completion AS "firstCompletion",
      r.attempt_is_perfect AS "attemptIsPerfect", r.best_score AS "bestScore", r.times_completed AS "timesCompleted",
      r.progress_is_perfect AS "progressIsPerfect" FROM lesson_completion_receipts r
      JOIN lesson_completion_attempts a ON a.id = r.attempt_id WHERE r.attempt_id = $1 AND a.user_id = $2`,
    [attemptId, this.userId]);
    return row ?? null;
  }

  async findProgress(lessonId: number) {
    const { rows: [row] } = await this.sql.query<{ isCompleted: boolean; isPerfect: boolean; bestScore: number; timesCompleted: number }>(`
      SELECT is_completed AS "isCompleted", is_perfect AS "isPerfect", best_score AS "bestScore", times_completed AS "timesCompleted"
      FROM lesson_completion_progress WHERE user_id = $1 AND lesson_id = $2`, [this.userId, lessonId]);
    return row ?? null;
  }

  async saveCompletion(attempt: LessonAttempt, write: CompletionWrite): Promise<void> {
    await this.sql.query(`INSERT INTO lesson_completion_progress
      (user_id, lesson_id, is_completed, best_score, times_completed, progress_percent, last_completed_at, is_perfect)
      VALUES ($1,$2,true,$3,$4,1,$5,$6) ON CONFLICT (user_id, lesson_id) DO UPDATE SET
        is_completed = true, best_score = EXCLUDED.best_score, times_completed = EXCLUDED.times_completed,
        progress_percent = 1, last_completed_at = EXCLUDED.last_completed_at, is_perfect = EXCLUDED.is_perfect`,
    [this.userId, attempt.lessonId, write.bestScore, write.timesCompleted, write.confirmedAt, write.progressIsPerfect]);
    await this.sql.query(`UPDATE lesson_completion_accounts SET total_xp = total_xp + $2,
      weekly_xp = (CASE WHEN weekly_xp_week = $3 THEN weekly_xp ELSE 0 END) + $2, weekly_xp_week = $3,
      crowns = crowns + $4, streak = $5, perfect_lessons = perfect_lessons + $6, last_activity_at = $7 WHERE user_id = $1`,
    [this.userId, write.xpEarned, write.weekKey, write.crownsEarned, write.streak, write.perfectLessonsEarned, write.confirmedAt]);
    await this.sql.query(`INSERT INTO lesson_completion_receipts
      (attempt_id, answers_hash, confirmed_at, score, xp_earned, first_completion, attempt_is_perfect,
        best_score, times_completed, progress_is_perfect) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
    [attempt.id, write.answersHash, write.confirmedAt, write.score, write.xpEarned, write.firstCompletion,
      write.attemptIsPerfect, write.bestScore, write.timesCompleted, write.progressIsPerfect]);
  }
}

export class PostgresLessonCompletionStore implements LessonCompletionStore {
  constructor(private readonly pool: Pick<Pool, 'connect'>) {}

  async forAccount<T>(verifiedUid: string, work: (transaction: LessonCompletionTransaction) => Promise<T>): Promise<T> {
    let client: PoolClient | undefined;
    let discard = false;
    try {
      client = await this.pool.connect();
      await client.query('BEGIN ISOLATION LEVEL READ COMMITTED');
      // El bloqueo de cuenta precede a cualquier intento, incluso en la primera finalizacion.
      const { rows: [user] } = await client.query<{ id: string; status: string }>(
        'SELECT id, status FROM app_users WHERE firebase_uid = $1 FOR UPDATE', [verifiedUid],
      );
      if (!user) throw new LessonAttemptRejected('profile_not_initialized');
      if (user.status !== 'active') throw new LessonAttemptRejected('account_inactive');
      const { rows: [account] } = await client.query<TrialAccount>(`SELECT streak, last_activity_at AS "lastActivityAt"
        FROM lesson_completion_accounts WHERE user_id = $1 FOR UPDATE`, [user.id]);
      if (!account) throw new LessonAttemptRejected('trial_disabled');
      const result = await work(new PostgresCompletionTransaction(client, user.id, account));
      await client.query('COMMIT');
      return result;
    } catch (error) {
      await client?.query('ROLLBACK').catch(() => { discard = true; });
      if (isPostgresUnavailable(error) || postgresErrorCode(error) === '42P01') throw new LessonCompletionUnavailable();
      throw error;
    } finally {
      client?.release(discard);
    }
  }
}

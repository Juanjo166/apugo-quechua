import type { Pool, PoolClient } from 'pg';
import { isPostgresUnavailable, postgresErrorCode } from '../../../infrastructure/postgres-query.js';
import { PostgresTrialXpBalance } from '../../rewards/infrastructure/postgres-trial-xp-balance.js';
import { LessonAttemptRejected, LessonCompletionUnavailable } from '../application/lesson-attempts.js';
import type {
  CompletionWrite, LessonAttempt, LessonCompletionStore, LessonCompletionTransaction, LockedLessonAttempt,
} from '../application/lesson-attempts.js';

interface LockedRow extends LessonAttempt {
  // Nulos cuando el intento aun no tiene recibo.
  readonly answersHash: Buffer | null;
  readonly confirmedAt: Date;
  readonly score: number;
  readonly xpEarned: number;
  readonly firstCompletion: boolean;
  readonly attemptIsPerfect: boolean;
  readonly receiptBestScore: number;
  readonly receiptTimesCompleted: number;
  readonly progressIsPerfect: boolean;
  // Nulos cuando la leccion aun no tiene progreso.
  readonly isCompleted: boolean | null;
  readonly isPerfect: boolean;
  readonly bestScore: number;
  readonly timesCompleted: number;
}

class PostgresCompletionTransaction implements LessonCompletionTransaction {
  constructor(private readonly sql: PoolClient, private readonly balance: PostgresTrialXpBalance) {}

  private get userId() { return this.balance.userId; }
  get streak() { return this.balance.streak; }
  get lastActivityAt() { return this.balance.lastActivityAt; }

  async insertAttempt(attempt: LessonAttempt): Promise<void> {
    const { rowCount } = await this.sql.query({ name: 'lesson-attempt-insert', text: `INSERT INTO lesson_completion_attempts
      (id, user_id, lesson_id, exercise_version, policy_version, started_at, expires_at)
      SELECT $1::uuid, $2::uuid, $3::int, $4::text, $5::text, $6::timestamptz, $7::timestamptz
      WHERE (SELECT count(*) FROM (SELECT 1 FROM lesson_completion_attempts
        WHERE user_id = $2 AND started_at > $6::timestamptz - INTERVAL '1 minute' LIMIT 20) AS recent) < 20`,
    values: [attempt.id, this.userId, attempt.lessonId, attempt.exerciseVersion, attempt.policyVersion,
      attempt.startedAt, attempt.expiresAt] });
    if (rowCount !== 1) throw new LessonAttemptRejected('trial_rate_limited');
  }

  // La cuenta ya esta bloqueada, asi que recibo y progreso no cambian bajo esta lectura.
  async lockAttempt(attemptId: string): Promise<LockedLessonAttempt | null> {
    const { rows: [row] } = await this.sql.query<LockedRow>({ name: 'lesson-attempt-lock', text: `SELECT
      a.id, a.lesson_id AS "lessonId", a.exercise_version AS "exerciseVersion", a.policy_version AS "policyVersion",
      a.started_at AS "startedAt", a.expires_at AS "expiresAt",
      r.answers_hash AS "answersHash", r.confirmed_at AS "confirmedAt", r.score, r.xp_earned AS "xpEarned",
      r.first_completion AS "firstCompletion", r.attempt_is_perfect AS "attemptIsPerfect",
      r.best_score AS "receiptBestScore", r.times_completed AS "receiptTimesCompleted",
      r.progress_is_perfect AS "progressIsPerfect",
      p.is_completed AS "isCompleted", p.is_perfect AS "isPerfect", p.best_score AS "bestScore",
      p.times_completed AS "timesCompleted"
      FROM lesson_completion_attempts a
      LEFT JOIN lesson_completion_receipts r ON r.attempt_id = a.id
      LEFT JOIN lesson_completion_progress p ON p.user_id = a.user_id AND p.lesson_id = a.lesson_id
      WHERE a.id = $1 AND a.user_id = $2 FOR UPDATE OF a`, values: [attemptId, this.userId] });
    if (!row) return null;
    return {
      attempt: { id: row.id, lessonId: row.lessonId, exerciseVersion: row.exerciseVersion,
        policyVersion: row.policyVersion, startedAt: row.startedAt, expiresAt: row.expiresAt },
      receipt: row.answersHash === null ? null : { answersHash: row.answersHash, confirmedAt: row.confirmedAt,
        score: row.score, xpEarned: row.xpEarned, firstCompletion: row.firstCompletion,
        attemptIsPerfect: row.attemptIsPerfect, bestScore: row.receiptBestScore,
        timesCompleted: row.receiptTimesCompleted, progressIsPerfect: row.progressIsPerfect },
      progress: row.isCompleted === null ? null : { isCompleted: row.isCompleted, isPerfect: row.isPerfect,
        bestScore: row.bestScore, timesCompleted: row.timesCompleted },
    };
  }

  // Progreso, recibo y saldo en una sola sentencia: todo o nada, en un solo viaje.
  async saveCompletion(attempt: LessonAttempt, write: CompletionWrite): Promise<void> {
    await this.balance.credit(write, { name: 'lesson-completion-save', sql: `WITH progress AS (
      INSERT INTO lesson_completion_progress
      (user_id, lesson_id, is_completed, best_score, times_completed, progress_percent, last_completed_at, is_perfect)
      VALUES ($1,$8,true,$9,$10,1,$7,$11) ON CONFLICT (user_id, lesson_id) DO UPDATE SET
        is_completed = true, best_score = EXCLUDED.best_score, times_completed = EXCLUDED.times_completed,
        progress_percent = 1, last_completed_at = EXCLUDED.last_completed_at, is_perfect = EXCLUDED.is_perfect
    ), receipt AS (
      INSERT INTO lesson_completion_receipts
      (attempt_id, answers_hash, confirmed_at, score, xp_earned, first_completion, attempt_is_perfect,
        best_score, times_completed, progress_is_perfect) VALUES ($12,$13,$7,$14,$15,$16,$17,$9,$10,$11)
    )`, values: [attempt.lessonId, write.bestScore, write.timesCompleted, write.progressIsPerfect, attempt.id,
      write.answersHash, write.score, write.xpEarned, write.firstCompletion, write.attemptIsPerfect] });
  }
}

export class PostgresLessonCompletionStore implements LessonCompletionStore {
  constructor(private readonly pool: Pick<Pool, 'connect'>, private readonly options: { enroll?: boolean } = {}) {}

  async forAccount<T>(verifiedUid: string, work: (transaction: LessonCompletionTransaction) => Promise<T>): Promise<T> {
    let client: PoolClient | undefined;
    let discard = false;
    try {
      client = await this.pool.connect();
      await client.query('BEGIN ISOLATION LEVEL READ COMMITTED');
      const lock = await PostgresTrialXpBalance.lock(client, verifiedUid, this.options);
      if (lock.kind !== 'locked') throw new LessonAttemptRejected(lock.kind);
      const result = await work(new PostgresCompletionTransaction(client, lock.balance));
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

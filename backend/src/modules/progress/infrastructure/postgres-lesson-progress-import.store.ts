import { isDeepStrictEqual } from 'node:util';
import type { Pool, PoolClient } from 'pg';
import { LessonProgressImportRejected } from '../application/import-lesson-progress.js';
import type { LessonProgressImportOutcome, LessonProgressImportStore } from '../application/import-lesson-progress.js';
import type { LessonProgressEntry, NormalizedLessonProgressSnapshot } from '../domain/lesson-progress.js';

export class PostgresLessonProgressImportStore implements LessonProgressImportStore {
  constructor(private readonly pool: Pool) {}

  async replaceSnapshot(snapshot: NormalizedLessonProgressSnapshot): Promise<LessonProgressImportOutcome> {
    const client = await this.pool.connect();
    let discard = false;
    try {
      await client.query('BEGIN ISOLATION LEVEL READ COMMITTED');
      const outcome = await this.replaceInTransaction(client, snapshot);
      await client.query('COMMIT');
      return outcome;
    } catch (error) {
      await client.query('ROLLBACK').catch(() => { discard = true; });
      throw error;
    } finally {
      client.release(discard);
    }
  }

  private async replaceInTransaction(client: PoolClient, snapshot: NormalizedLessonProgressSnapshot): Promise<LessonProgressImportOutcome> {
    // El bloqueo existe incluso en la primera importacion, cuando aun no hay cabecera.
    const { rows: [account] } = await client.query<{ id: string; status: string }>(
      'SELECT id, status FROM app_users WHERE firebase_uid = $1 FOR UPDATE', [snapshot.firebaseUid],
    );
    if (!account) throw new LessonProgressImportRejected('account_missing');
    if (account.status !== 'active') throw new LessonProgressImportRejected('account_inactive');

    const key = [account.id, snapshot.sourceUpdatedAt];
    const { rows: [current] } = await client.query<{ stale: boolean; same: boolean }>(`
      SELECT source_updated_at > $2::timestamptz AS stale, source_updated_at = $2::timestamptz AS same
      FROM lesson_progress_snapshots WHERE user_id = $1`, key);
    if (current?.stale) return 'stale';
    if (current?.same) {
      const { rows } = await client.query<LessonProgressEntry>(`
        SELECT lesson_id AS "lessonId", is_completed AS "isCompleted", best_score AS "bestScore",
          times_completed AS "timesCompleted", progress_percent AS "progressPercent",
          to_char(last_completed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS "lastCompletedAt",
          is_perfect AS "isPerfect"
        FROM lesson_progress_entries WHERE user_id = $1 ORDER BY lesson_id`, [account.id]);
      if (!isDeepStrictEqual(rows, snapshot.lessons)) throw new LessonProgressImportRejected('revision_conflict');
      return 'unchanged';
    }

    await client.query(`INSERT INTO lesson_progress_snapshots (user_id, source_updated_at, imported_at)
      VALUES ($1, $2, clock_timestamp()) ON CONFLICT (user_id) DO UPDATE
      SET source_updated_at = EXCLUDED.source_updated_at, imported_at = EXCLUDED.imported_at`, key);
    await client.query('DELETE FROM lesson_progress_entries WHERE user_id = $1', [account.id]);
    await client.query(`INSERT INTO lesson_progress_entries
      (user_id, lesson_id, is_completed, best_score, times_completed, progress_percent, last_completed_at, is_perfect)
      SELECT $1, "lessonId", "isCompleted", "bestScore", "timesCompleted", "progressPercent", "lastCompletedAt", "isPerfect"
      FROM jsonb_to_recordset($2::jsonb) AS entry("lessonId" integer, "isCompleted" boolean, "bestScore" integer,
        "timesCompleted" integer, "progressPercent" double precision, "lastCompletedAt" timestamptz, "isPerfect" boolean)`,
    [account.id, JSON.stringify(snapshot.lessons)]);
    return 'applied';
  }
}

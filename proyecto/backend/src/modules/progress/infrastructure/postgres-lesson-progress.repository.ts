import { isPostgresUnavailable, postgresErrorCode } from '../../../infrastructure/postgres-query.js';
import type { SqlExecutor } from '../../../infrastructure/postgres-query.js';
import { ProgressStorageUnavailable } from '../application/get-lesson-progress.js';
import type { LessonProgressProjection, LessonProgressRepository } from '../application/get-lesson-progress.js';

export class PostgresLessonProgressRepository implements LessonProgressRepository {
  constructor(private readonly sql: SqlExecutor) {}

  async findByUserId(userId: string): Promise<LessonProgressProjection | null> {
    try {
      const { rows: [snapshot] } = await this.sql.query<LessonProgressProjection>(`
        SELECT to_char(s.source_updated_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS "sourceUpdatedAt",
          COALESCE((SELECT jsonb_agg(jsonb_build_object(
            'lessonId', e.lesson_id, 'isCompleted', e.is_completed, 'bestScore', e.best_score,
            'timesCompleted', e.times_completed, 'progressPercent', e.progress_percent,
            'lastCompletedAt', to_char(e.last_completed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
            'isPerfect', e.is_perfect
          ) ORDER BY e.lesson_id) FROM lesson_progress_entries e WHERE e.user_id = s.user_id), '[]'::jsonb) AS lessons
        FROM lesson_progress_snapshots s WHERE s.user_id = $1`, [userId]);
      return snapshot ?? null;
    } catch (error) {
      if (isPostgresUnavailable(error) || postgresErrorCode(error) === '42P01') throw new ProgressStorageUnavailable();
      throw error;
    }
  }
}

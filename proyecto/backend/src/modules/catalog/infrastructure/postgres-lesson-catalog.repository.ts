import { isPostgresUnavailable, postgresErrorCode, SqlExecutor } from '../../../infrastructure/postgres-query.js';
import { CatalogStorageUnavailable, CatalogUnavailable, LessonCatalogRepository } from '../application/lesson-catalog.js';
import { CatalogLesson } from '../domain/lesson.js';

export class PostgresLessonCatalogRepository implements LessonCatalogRepository {
  constructor(private readonly sql: SqlExecutor) {}

  async list(): Promise<readonly CatalogLesson[]> {
    try {
      const { rows } = await this.sql.query<CatalogLesson>(
        'SELECT id, unit, title, subtitle FROM course_lessons ORDER BY id',
      );
      return rows;
    } catch (error) {
      if (isPostgresUnavailable(error)) throw new CatalogStorageUnavailable();
      if (postgresErrorCode(error) === '42P01') throw new CatalogUnavailable();
      throw error;
    }
  }
}

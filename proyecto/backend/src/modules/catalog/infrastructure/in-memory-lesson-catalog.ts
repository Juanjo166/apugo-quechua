import { GetLessonCatalog } from '../application/lesson-catalog.js';
import { CatalogLesson } from '../domain/lesson.js';

export const LESSON_CATALOG_TTL_MS = 60_000;

export class InMemoryLessonCatalog {
  private entry?: { lessons: readonly CatalogLesson[]; expiresAt: number };
  private loading?: Promise<readonly CatalogLesson[]>;

  constructor(
    private readonly catalog: Pick<GetLessonCatalog, 'execute'>,
    private readonly now: () => number = () => performance.now(),
  ) {}

  async read(): Promise<{ lessons: readonly CatalogLesson[]; status: 'HIT' | 'MISS' }> {
    if (this.entry && this.now() < this.entry.expiresAt) {
      return { lessons: this.entry.lessons, status: 'HIT' };
    }

    // Share one refresh across requests, but never retain failures.
    this.loading ??= this.refresh().finally(() => { this.loading = undefined; });
    return { lessons: await this.loading, status: 'MISS' };
  }

  private async refresh(): Promise<readonly CatalogLesson[]> {
    const validated = await this.catalog.execute();
    const lessons = Object.freeze(validated.map(lesson => Object.freeze({ ...lesson })));
    this.entry = { lessons, expiresAt: this.now() + LESSON_CATALOG_TTL_MS };
    return lessons;
  }
}

import { GetLessonCatalog } from '../application/lesson-catalog.js';
import { CatalogLesson } from '../domain/lesson.js';
import type { SharedCache } from '../../../infrastructure/shared-cache.js';

export const LESSON_CATALOG_TTL_MS = 60_000;
/** Nivel 2: Redis compartido entre instancias. */
export const LESSON_CATALOG_SHARED_KEY = 'apugo:catalog:lessons:v1';
export const LESSON_CATALOG_SHARED_TTL_MS = 10 * 60_000;

/** HIT: memoria de la instancia; REDIS: cache compartida; MISS: PostgreSQL. */
export type CatalogCacheStatus = 'HIT' | 'REDIS' | 'MISS';

export class InMemoryLessonCatalog {
  private entry?: { lessons: readonly CatalogLesson[]; expiresAt: number };
  private loading?: Promise<{ lessons: readonly CatalogLesson[]; status: CatalogCacheStatus }>;

  constructor(
    private readonly catalog: Pick<GetLessonCatalog, 'execute'>,
    private readonly now: () => number = () => performance.now(),
    private readonly shared?: SharedCache,
  ) {}

  async read(): Promise<{ lessons: readonly CatalogLesson[]; status: CatalogCacheStatus }> {
    if (this.entry && this.now() < this.entry.expiresAt) {
      return { lessons: this.entry.lessons, status: 'HIT' };
    }

    // Share one refresh across requests, but never retain failures.
    this.loading ??= this.refresh().finally(() => { this.loading = undefined; });
    return this.loading;
  }

  private async refresh(): Promise<{ lessons: readonly CatalogLesson[]; status: CatalogCacheStatus }> {
    let status: CatalogCacheStatus = 'MISS';
    // Sin Redis no se espera nada: la carga desde PostgreSQL empieza en el mismo tick.
    let validated = this.shared ? await this.fromShared() : null;
    if (validated) {
      status = 'REDIS';
    } else {
      validated = await this.catalog.execute();
      await this.shared?.set(LESSON_CATALOG_SHARED_KEY, JSON.stringify(validated), LESSON_CATALOG_SHARED_TTL_MS);
    }
    const lessons = Object.freeze(validated.map(lesson => Object.freeze({ ...lesson })));
    this.entry = { lessons, expiresAt: this.now() + LESSON_CATALOG_TTL_MS };
    return { lessons, status };
  }

  /** Lee Redis y revalida con las mismas reglas que PostgreSQL; si algo falla, es un MISS. */
  private async fromShared(): Promise<CatalogLesson[] | null> {
    const raw = await this.shared?.get(LESSON_CATALOG_SHARED_KEY);
    if (!raw) return null;
    try {
      const rows: unknown = JSON.parse(raw);
      if (!Array.isArray(rows)) return null;
      return await new GetLessonCatalog({ list: async () => rows as CatalogLesson[] }).execute();
    } catch {
      return null;
    }
  }
}

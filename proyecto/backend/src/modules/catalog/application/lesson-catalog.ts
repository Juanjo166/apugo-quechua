import { CatalogLesson, COURSE_LESSON_COUNT, expectedUnit } from '../domain/lesson.js';

export const LESSON_CATALOG_REPOSITORY = Symbol('LESSON_CATALOG_REPOSITORY');

export interface LessonCatalogRepository {
  list(): Promise<readonly CatalogLesson[]>;
}

export class CatalogUnavailable extends Error {}
export class CatalogStorageUnavailable extends Error {}

function nonBlank(value: unknown): value is string {
  return typeof value === 'string' && value.trim().length > 0;
}

export class GetLessonCatalog {
  constructor(private readonly repository: LessonCatalogRepository) {}

  async execute(): Promise<CatalogLesson[]> {
    const lessons = await this.repository.list();
    if (lessons.length !== COURSE_LESSON_COUNT) throw new CatalogUnavailable();
    return Array.from(lessons, (lesson, index) => {
      const id = index + 1;
      if (!lesson || lesson.id !== id || lesson.unit !== expectedUnit(id) ||
        !nonBlank(lesson.title) || !nonBlank(lesson.subtitle)) {
        throw new CatalogUnavailable();
      }
      return { id, unit: lesson.unit, title: lesson.title, subtitle: lesson.subtitle };
    });
  }
}

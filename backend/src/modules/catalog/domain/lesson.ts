export interface CatalogLesson {
  readonly id: number;
  readonly unit: number;
  readonly title: string;
  readonly subtitle: string;
}

export const COURSE_LESSON_COUNT = 30;

export function expectedUnit(id: number): number {
  if (id <= 12) return 1;
  if (id <= 20) return 2;
  if (id <= 28) return 3;
  return 4;
}

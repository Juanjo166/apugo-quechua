import type { NormalizedLessonProgressSnapshot } from '../domain/lesson-progress.js';
import { InvalidLessonProgressSnapshot, normalizeLessonProgressSnapshot } from './normalize-lesson-progress.js';

export type LessonProgressImportOutcome = 'applied' | 'unchanged' | 'stale';
export type LessonProgressImportRejection = 'account_missing' | 'account_inactive' | 'revision_conflict';

export class LessonProgressImportRejected extends Error {
  constructor(readonly code: LessonProgressImportRejection) {
    super(`Importacion de progreso rechazada: ${code}.`);
  }
}

export interface LessonProgressImportStore {
  replaceSnapshot(snapshot: NormalizedLessonProgressSnapshot): Promise<LessonProgressImportOutcome>;
}

export class ImportLessonProgress {
  constructor(private readonly store: LessonProgressImportStore) {}

  async execute(input: unknown) {
    const snapshot = normalizeLessonProgressSnapshot(input);
    if (/^synthetic-[a-z0-9-]+$/.exec(snapshot.firebaseUid)?.[0] !== snapshot.firebaseUid) {
      throw new InvalidLessonProgressSnapshot('firebaseUid');
    }
    const outcome = await this.store.replaceSnapshot(snapshot);
    return { outcome, omittedPracticeCount: snapshot.omittedPracticeCount };
  }
}

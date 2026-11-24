import type { GetCurrentAccount } from '../../identity/application/accounts.js';
import type { LessonProgressEntry } from '../domain/lesson-progress.js';

export const LESSON_PROGRESS_REPOSITORY = Symbol('LESSON_PROGRESS_REPOSITORY');

export interface LessonProgressProjection {
  readonly sourceUpdatedAt: string;
  readonly lessons: readonly LessonProgressEntry[];
}

export interface LessonProgressRepository {
  findByUserId(userId: string): Promise<LessonProgressProjection | null>;
}

export class ProgressNotInitializedError extends Error {}
export class ProgressStorageUnavailable extends Error {}

export class GetLessonProgress {
  constructor(private readonly account: GetCurrentAccount, private readonly repository: LessonProgressRepository) {}

  async execute(verifiedUid: string) {
    const account = await this.account.execute(verifiedUid);
    const snapshot = await this.repository.findByUserId(account.id);
    if (!snapshot) throw new ProgressNotInitializedError();
    return {
      source: 'firestore_snapshot' as const,
      sourceUpdatedAt: snapshot.sourceUpdatedAt,
      lessons: snapshot.lessons.map(({ lessonId, isCompleted, bestScore, timesCompleted, progressPercent, lastCompletedAt, isPerfect }) => ({
        lessonId, isCompleted, bestScore, timesCompleted, progressPercent, lastCompletedAt, isPerfect,
      })),
    };
  }
}

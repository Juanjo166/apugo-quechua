import { createHash, randomUUID } from 'node:crypto';
import { lessonActivityCalendar } from '../domain/lesson-activity-calendar.js';
import { gradeLessonAttempt, lessonRewardDelta, parseLessonAnswers } from '../domain/lesson-scoring.js';
import type { LessonExerciseVersion } from '../domain/lesson-scoring.js';

const attemptLifetimeMs = 30 * 60 * 1000;
const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i;

export type LessonAttemptRejection = 'profile_not_initialized' | 'account_inactive' | 'trial_disabled' |
  'lesson_not_found' | 'attempt_not_found' | 'attempt_expired' | 'attempt_conflict' | 'trial_rate_limited';

export class LessonAttemptRejected extends Error {
  constructor(readonly code: LessonAttemptRejection) { super(code); }
}
export class LessonCompletionUnavailable extends Error {}

export interface LessonAttempt {
  readonly id: string;
  readonly lessonId: number;
  readonly exerciseVersion: string;
  readonly policyVersion: string;
  readonly startedAt: Date;
  readonly expiresAt: Date;
}

interface ProgressBeforeCompletion {
  readonly isCompleted: boolean;
  readonly isPerfect: boolean;
  readonly bestScore: number;
  readonly timesCompleted: number;
}

export interface LessonReceipt {
  readonly confirmedAt: Date;
  readonly score: number;
  readonly xpEarned: number;
  readonly firstCompletion: boolean;
  readonly attemptIsPerfect: boolean;
  readonly bestScore: number;
  readonly timesCompleted: number;
  readonly progressIsPerfect: boolean;
}

export interface StoredLessonReceipt extends LessonReceipt {
  readonly answersHash: Buffer;
}

export interface CompletionWrite extends StoredLessonReceipt {
  readonly weekKey: string;
  readonly streak: number;
  readonly crownsEarned: number;
  readonly perfectLessonsEarned: number;
}

export interface LessonCompletionTransaction {
  readonly streak: number;
  readonly lastActivityAt: Date | null;
  insertAttempt(attempt: LessonAttempt): Promise<void>;
  lockAttempt(attemptId: string): Promise<LessonAttempt | null>;
  findReceipt(attemptId: string): Promise<StoredLessonReceipt | null>;
  findProgress(lessonId: number): Promise<ProgressBeforeCompletion | null>;
  saveCompletion(attempt: LessonAttempt, completion: CompletionWrite): Promise<void>;
}

export interface LessonCompletionStore {
  forAccount<T>(verifiedUid: string, work: (transaction: LessonCompletionTransaction) => Promise<T>): Promise<T>;
}

export interface LessonExerciseCatalog {
  current(lessonId: number): LessonExerciseVersion | null;
  findVersion(lessonId: number, version: string): LessonExerciseVersion | null;
}

function receiptResponse(attempt: LessonAttempt, receipt: LessonReceipt) {
  const confirmedAt = receipt.confirmedAt.toISOString();
  return {
    attemptId: attempt.id, lessonId: attempt.lessonId, confirmedAt, score: receipt.score, xpEarned: receipt.xpEarned,
    firstCompletion: receipt.firstCompletion, isPerfect: receipt.attemptIsPerfect,
    progress: { isCompleted: true, bestScore: receipt.bestScore, timesCompleted: receipt.timesCompleted,
      progressPercent: 1, lastCompletedAt: confirmedAt, isPerfect: receipt.progressIsPerfect },
  };
}

export class LessonAttempts {
  constructor(private readonly store: LessonCompletionStore, private readonly catalog: LessonExerciseCatalog,
    private readonly clock: () => Date = () => new Date()) {}

  start(verifiedUid: string, lessonId: number) {
    return this.store.forAccount(verifiedUid, async tx => {
      const definition = this.catalog.current(lessonId);
      if (!definition) throw new LessonAttemptRejected('lesson_not_found');
      const startedAt = this.clock();
      const expiresAt = new Date(startedAt.getTime() + attemptLifetimeMs);
      const attempt = { id: randomUUID(), lessonId, exerciseVersion: definition.version,
        policyVersion: definition.policyVersion, startedAt, expiresAt };
      await tx.insertAttempt(attempt);
      return { attemptId: attempt.id, lessonId, exerciseVersion: definition.version, expiresAt: expiresAt.toISOString(),
        exercises: definition.exercises.map(({ id, prompt, options }) => ({ id, prompt,
          options: options.map(({ id, label }) => ({ id, label })) })) };
    });
  }

  async complete(verifiedUid: string, attemptId: string, input: unknown) {
    const answers = parseLessonAnswers(input);
    const answersHash = createHash('sha256').update(JSON.stringify(answers)).digest();
    return this.store.forAccount(verifiedUid, async tx => {
      if (uuid.exec(attemptId)?.[0] !== attemptId) throw new LessonAttemptRejected('attempt_not_found');
      const attempt = await tx.lockAttempt(attemptId);
      if (!attempt) throw new LessonAttemptRejected('attempt_not_found');
      const receipt = await tx.findReceipt(attempt.id);
      if (receipt) {
        if (!receipt.answersHash.equals(answersHash)) throw new LessonAttemptRejected('attempt_conflict');
        return receiptResponse(attempt, receipt);
      }
      const confirmedAt = this.clock();
      if (confirmedAt >= attempt.expiresAt) throw new LessonAttemptRejected('attempt_expired');
      if (confirmedAt < attempt.startedAt) throw new LessonCompletionUnavailable();
      const definition = this.catalog.findVersion(attempt.lessonId, attempt.exerciseVersion);
      if (!definition || definition.policyVersion !== attempt.policyVersion) throw new LessonCompletionUnavailable();
      const { score, isPerfect } = gradeLessonAttempt(definition, answers);
      const prior = await tx.findProgress(attempt.lessonId) ??
        { isCompleted: false, isPerfect: false, bestScore: 0, timesCompleted: 0 };
      const rewards = lessonRewardDelta(score, isPerfect, prior);
      const { weekKey, streak } = lessonActivityCalendar(confirmedAt, tx.lastActivityAt, tx.streak);
      const write = { ...rewards, answersHash, confirmedAt, score, attemptIsPerfect: isPerfect,
        bestScore: Math.max(score, prior.bestScore), timesCompleted: prior.timesCompleted + 1,
        progressIsPerfect: prior.isPerfect || isPerfect, weekKey, streak };
      await tx.saveCompletion(attempt, write);
      return receiptResponse(attempt, write);
    });
  }
}

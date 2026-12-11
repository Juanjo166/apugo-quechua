import { createHash, randomUUID } from 'node:crypto';
import { lessonActivityCalendar } from '../domain/lesson-activity-calendar.js';
import { gradeLessonAttempt, lessonRewardDelta, parseLessonAnswers } from '../domain/lesson-scoring.js';
import type { LessonExerciseVersion } from '../domain/lesson-scoring.js';
import { parseReportedResult, scoreReportedResult } from '../domain/reported-lesson-result.js';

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

/** Intento bloqueado junto con todo lo que hace falta para confirmarlo. */
export interface LockedLessonAttempt {
  readonly attempt: LessonAttempt;
  readonly receipt: StoredLessonReceipt | null;
  readonly progress: ProgressBeforeCompletion | null;
}

export interface LessonCompletionTransaction {
  readonly streak: number;
  readonly lastActivityAt: Date | null;
  insertAttempt(attempt: LessonAttempt): Promise<void>;
  lockAttempt(attemptId: string): Promise<LockedLessonAttempt | null>;
  saveCompletion(attempt: LessonAttempt, completion: CompletionWrite): Promise<void>;
}

export interface LessonCompletionStore {
  forAccount<T>(verifiedUid: string, work: (transaction: LessonCompletionTransaction) => Promise<T>): Promise<T>;
}

export interface LessonExerciseCatalog {
  current(lessonId: number): LessonExerciseVersion | null;
  findVersion(lessonId: number, version: string): LessonExerciseVersion | null;
}

export interface LessonAttemptDefinition {
  readonly lessonId: number;
  readonly version: string;
  readonly policyVersion: 'v1';
}

export interface PublicExercise {
  readonly id: string;
  readonly prompt: string;
  readonly options: readonly { readonly id: string; readonly label: string }[];
}

// Estrategia de calificacion (SDD-009). El caso de uso no sabe si califica el
// servidor con la clave de respuestas o si recibe el resultado del cliente.
export interface LessonGrader<D extends LessonAttemptDefinition = LessonAttemptDefinition> {
  readonly submissionField: 'answers' | 'result';
  current(lessonId: number): D | null;
  findVersion(lessonId: number, version: string): D | null;
  exercises(definition: D): readonly PublicExercise[];
  normalize(input: unknown): unknown;
  grade(definition: D, normalized: unknown): { score: number; isPerfect: boolean };
}

// El servidor califica cada respuesta contra su clave (ensayos SDD-004).
export class AnswerKeyGrader implements LessonGrader<LessonExerciseVersion> {
  readonly submissionField = 'answers';
  constructor(private readonly exerciseCatalog: LessonExerciseCatalog) {}
  current(lessonId: number) { return this.exerciseCatalog.current(lessonId); }
  findVersion(lessonId: number, version: string) { return this.exerciseCatalog.findVersion(lessonId, version); }
  exercises(definition: LessonExerciseVersion) {
    return definition.exercises.map(({ id, prompt, options }) => ({ id, prompt,
      options: options.map(({ id, label }) => ({ id, label })) }));
  }
  normalize(input: unknown) { return parseLessonAnswers(input); }
  grade(definition: LessonExerciseVersion, normalized: unknown) {
    return gradeLessonAttempt(definition, normalized);
  }
}

export interface ReportedLessonDefinition extends LessonAttemptDefinition {
  readonly questionCount: number;
}

export interface ReportedLessonCatalog {
  current(lessonId: number): ReportedLessonDefinition | null;
  findVersion(lessonId: number, version: string): ReportedLessonDefinition | null;
}

// La app califica y el servidor acota el resultado al numero de preguntas
// publicado (decision de despliegue del Sprint 3, documentada en SDD-009).
export class ReportedResultGrader implements LessonGrader<ReportedLessonDefinition> {
  readonly submissionField = 'result';
  constructor(private readonly lessons: ReportedLessonCatalog) {}
  current(lessonId: number) { return this.lessons.current(lessonId); }
  findVersion(lessonId: number, version: string) { return this.lessons.findVersion(lessonId, version); }
  exercises() { return []; }
  normalize(input: unknown) { return parseReportedResult(input, 128); }
  grade(definition: ReportedLessonDefinition, normalized: unknown) {
    const result = parseReportedResult(normalized, definition.questionCount);
    return scoreReportedResult(result, definition.questionCount);
  }
}

function asGrader(source: LessonGrader | LessonExerciseCatalog): LessonGrader {
  return 'grade' in source ? source : new AnswerKeyGrader(source) as unknown as LessonGrader;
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
  private readonly grader: LessonGrader;

  constructor(private readonly store: LessonCompletionStore, catalog: LessonGrader | LessonExerciseCatalog,
    private readonly clock: () => Date = () => new Date()) {
    this.grader = asGrader(catalog);
  }

  get submissionField() { return this.grader.submissionField; }

  start(verifiedUid: string, lessonId: number) {
    return this.store.forAccount(verifiedUid, async tx => {
      const definition = this.grader.current(lessonId);
      if (!definition) throw new LessonAttemptRejected('lesson_not_found');
      const startedAt = this.clock();
      const expiresAt = new Date(startedAt.getTime() + attemptLifetimeMs);
      const attempt = { id: randomUUID(), lessonId, exerciseVersion: definition.version,
        policyVersion: definition.policyVersion, startedAt, expiresAt };
      await tx.insertAttempt(attempt);
      return { attemptId: attempt.id, lessonId, exerciseVersion: definition.version, expiresAt: expiresAt.toISOString(),
        exercises: this.grader.exercises(definition) };
    });
  }

  async complete(verifiedUid: string, attemptId: string, input: unknown) {
    const submission = this.grader.normalize(input);
    const answersHash = createHash('sha256').update(JSON.stringify(submission)).digest();
    return this.store.forAccount(verifiedUid, async tx => {
      if (uuid.exec(attemptId)?.[0] !== attemptId) throw new LessonAttemptRejected('attempt_not_found');
      const locked = await tx.lockAttempt(attemptId);
      if (!locked) throw new LessonAttemptRejected('attempt_not_found');
      const { attempt, receipt, progress } = locked;
      if (receipt) {
        if (!receipt.answersHash.equals(answersHash)) throw new LessonAttemptRejected('attempt_conflict');
        return receiptResponse(attempt, receipt);
      }
      const confirmedAt = this.clock();
      if (confirmedAt >= attempt.expiresAt) throw new LessonAttemptRejected('attempt_expired');
      if (confirmedAt < attempt.startedAt) throw new LessonCompletionUnavailable();
      const definition = this.grader.findVersion(attempt.lessonId, attempt.exerciseVersion);
      if (!definition || definition.policyVersion !== attempt.policyVersion) throw new LessonCompletionUnavailable();
      const { score, isPerfect } = this.grader.grade(definition, submission);
      const prior = progress ??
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

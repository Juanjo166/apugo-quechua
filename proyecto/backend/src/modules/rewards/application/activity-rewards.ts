import { createHash, randomUUID } from 'node:crypto';
import { lessonActivityCalendar } from '../../lesson-completion/domain/lesson-activity-calendar.js';
import { InvalidLessonAnswers, MAX_LESSON_ANSWERS, parseLessonAnswers } from '../../lesson-completion/domain/lesson-scoring.js';
import type { LessonAnswer, LessonExercise } from '../../lesson-completion/domain/lesson-scoring.js';
import { activityPhase, activityWindow, dialogueReward, practiceReward, practiceScore } from '../domain/activity-reward-policy.js';
import type { ActivityWindow, PracticeMode } from '../domain/activity-reward-policy.js';

type Selection = { kind: 'practice'; mode: PracticeMode } | { kind: 'dialogue'; dialogueId: number };
export type ActivityAttempt = Selection & ActivityWindow & { id: string; version: string; policyVersion: string };
export type ActivityKind = Selection['kind'];
export type ActivityRejection = 'profile_not_initialized' | 'account_inactive' | 'trial_disabled' | 'trial_rate_limited' |
  'attempt_not_found' | 'attempt_conflict' | 'attempt_expired' | 'dialogue_not_found' | 'timed_window_closed' | 'attempt_in_progress';
export class ActivityRewardRejected extends Error {
  constructor(readonly code: ActivityRejection) { super(code); }
}
export class ActivityRewardUnavailable extends Error {}

export type ActivityReceipt = { answersHash: Buffer; confirmedAt: Date; score: number; xpEarned: number } &
  ({ kind: 'practice'; remainingToday: number } | { kind: 'dialogue'; firstCompletion: boolean; firstCompletedAt: string });
export type TimedAnswer = LessonAnswer & { sequence: number; acceptedAt: Date };
export interface ActivityTransaction {
  readonly lastActivityAt: Date | null;
  readonly streak: number;
  insertAttempt(attempt: ActivityAttempt): Promise<void>;
  lockAttempt(kind: ActivityKind, attemptId: string): Promise<ActivityAttempt | null>;
  readReceipt(attempt: ActivityAttempt): Promise<ActivityReceipt | null>;
  insertReceipt(attempt: ActivityAttempt, receipt: ActivityReceipt): Promise<void>;
  timedAnswers(attempt: ActivityAttempt): Promise<TimedAnswer[]>;
  insertTimedAnswer(attempt: ActivityAttempt, answer: TimedAnswer): Promise<void>;
  practiceUsed(dayKey: string): Promise<number>;
  recordPractice(dayKey: string, xpEarned: number): Promise<void>;
  dialogueFirstCompletedAt(dialogueId: number): Promise<string | null>;
  recordDialogue(dialogueId: number, confirmedAt: Date): Promise<void>;
  credit(write: { xpEarned: number; weekKey: string; confirmedAt: Date; streak?: number }): Promise<void>;
}
export interface ActivityStore {
  forAccount<T>(uid: string, work: (tx: ActivityTransaction) => Promise<T>): Promise<T>;
}
export interface ActivityContent {
  readonly version: string;
  readonly policyVersion: string;
  readonly exercises: readonly LessonExercise[];
  readonly baseXp?: number;
}
export type ActivityCatalog = (selection: Selection, version?: string) => ActivityContent | null;

const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i;
const digest = (answers: readonly LessonAnswer[]) => createHash('sha256').update(JSON.stringify(answers)).digest();
const canonicalAnswers = (input: unknown) => Array.isArray(input) && input.length === 0 ? [] : parseLessonAnswers(input);

function response(attempt: ActivityAttempt, receipt: ActivityReceipt) {
  const common = { attemptId: attempt.id, confirmedAt: receipt.confirmedAt.toISOString(), score: receipt.score, xpEarned: receipt.xpEarned };
  return receipt.kind === 'practice' ? { ...common, remainingToday: receipt.remainingToday } :
    { ...common, firstCompletion: receipt.firstCompletion, firstCompletedAt: receipt.firstCompletedAt };
}

export class ActivityRewards {
  constructor(private readonly store: ActivityStore, private readonly catalog: ActivityCatalog,
    private readonly clock: () => Date = () => new Date()) {}

  start(uid: string, selection: Selection) {
    return this.store.forAccount(uid, async tx => {
      const content = this.catalog(selection);
      if (!content) throw new ActivityRewardRejected('dialogue_not_found');
      const window = activityWindow(selection.kind === 'practice' ? selection.mode : 'dialogue', this.clock());
      const attempt: ActivityAttempt = { ...selection, ...window, id: randomUUID(), version: content.version, policyVersion: content.policyVersion };
      await tx.insertAttempt(attempt);
      return { attemptId: attempt.id, contentVersion: content.version, playEndsAt: window.playEndsAt?.toISOString() ?? null,
        expiresAt: window.expiresAt.toISOString(), exercises: content.exercises.map(({ id, prompt, options }) => ({ id, prompt,
          options: options.map(({ id, label }) => ({ id, label })) })) };
    });
  }

  async answerTimed(uid: string, attemptId: string, sequence: number, input: unknown) {
    if (!Number.isInteger(sequence) || sequence < 1 || sequence > MAX_LESSON_ANSWERS) throw new InvalidLessonAnswers();
    const [answer] = parseLessonAnswers([input]);
    return this.store.forAccount(uid, async tx => {
      const attempt = await this.getAttempt(tx, 'practice', attemptId);
      if (attempt.kind !== 'practice' || attempt.mode !== 'timed') throw new ActivityRewardRejected('attempt_not_found');
      const accepted = await tx.timedAnswers(attempt);
      const prior = accepted.find(event => event.sequence === sequence);
      if (prior) {
        if (prior.exerciseId !== answer.exerciseId || prior.optionId !== answer.optionId) throw new ActivityRewardRejected('attempt_conflict');
        return { sequence, acceptedAt: prior.acceptedAt.toISOString() };
      }
      const acceptedAt = this.clock();
      const phase = this.phase(attempt, acceptedAt);
      if (phase !== 'playing' || await tx.readReceipt(attempt)) throw new ActivityRewardRejected('timed_window_closed');
      const exercise = this.content(attempt).exercises[sequence - 1];
      if (sequence !== accepted.length + 1 || !exercise || exercise.id !== answer.exerciseId ||
        !exercise.options.some(option => option.id === answer.optionId)) throw new InvalidLessonAnswers();
      await tx.insertTimedAnswer(attempt, { ...answer, sequence, acceptedAt });
      return { sequence, acceptedAt: acceptedAt.toISOString() };
    });
  }

  complete(uid: string, kind: ActivityKind, attemptId: string, input: unknown) {
    return this.store.forAccount(uid, async tx => {
      const attempt = await this.getAttempt(tx, kind, attemptId);
      const timed = attempt.kind === 'practice' && attempt.mode === 'timed';
      if (timed && input !== undefined) throw new InvalidLessonAnswers();
      const answers = timed ? (await tx.timedAnswers(attempt)).map(({ exerciseId, optionId }) => ({ exerciseId, optionId })) :
        canonicalAnswers(input);
      const answersHash = digest(answers);
      const stored = await tx.readReceipt(attempt);
      if (stored) {
        if (!stored.answersHash.equals(answersHash)) throw new ActivityRewardRejected('attempt_conflict');
        return response(attempt, stored);
      }
      const confirmedAt = this.clock();
      if (this.phase(attempt, confirmedAt) === 'playing') throw new ActivityRewardRejected('attempt_in_progress');
      const { dayKey, weekKey, streak } = lessonActivityCalendar(confirmedAt, tx.lastActivityAt, tx.streak);
      const content = this.content(attempt);
      let receipt: ActivityReceipt;
      if (attempt.kind === 'practice') {
        const score = practiceScore(attempt.mode, content.exercises, answers);
        const reward = practiceReward(score, await tx.practiceUsed(dayKey));
        if (reward.countsAsActivity) {
          await tx.recordPractice(dayKey, reward.xpEarned);
          await tx.credit({ xpEarned: reward.xpEarned, weekKey, confirmedAt, streak });
        }
        receipt = { kind: 'practice', answersHash, confirmedAt, score, xpEarned: reward.xpEarned,
          remainingToday: reward.remainingToday };
      } else {
        const first = await tx.dialogueFirstCompletedAt(attempt.dialogueId);
        const firstCompletion = first === null;
        if (content.baseXp === undefined) throw new ActivityRewardUnavailable();
        const reward = dialogueReward(content.exercises, answers, content.baseXp, firstCompletion);
        if (firstCompletion) await tx.recordDialogue(attempt.dialogueId, confirmedAt);
        await tx.credit({ xpEarned: reward.xpEarned, weekKey, confirmedAt });
        receipt = { kind: 'dialogue', answersHash, confirmedAt, ...reward, firstCompletion,
          firstCompletedAt: first ?? confirmedAt.toISOString().replace('Z', '000Z') };
      }
      await tx.insertReceipt(attempt, receipt);
      return response(attempt, receipt);
    });
  }

  private async getAttempt(tx: ActivityTransaction, kind: ActivityKind, id: string) {
    const attempt = uuid.exec(id)?.[0] === id ? await tx.lockAttempt(kind, id) : null;
    if (!attempt) throw new ActivityRewardRejected('attempt_not_found');
    return attempt;
  }

  private phase(attempt: ActivityAttempt, now: Date) {
    const phase = activityPhase(attempt, now);
    if (phase === 'expired') throw new ActivityRewardRejected('attempt_expired');
    if (phase === 'not_started') throw new ActivityRewardUnavailable();
    return phase;
  }

  private content(attempt: ActivityAttempt) {
    const content = this.catalog(attempt, attempt.version);
    if (!content || content.policyVersion !== attempt.policyVersion) throw new ActivityRewardUnavailable();
    return content;
  }
}

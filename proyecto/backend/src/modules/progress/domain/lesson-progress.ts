export interface LessonProgressEntry {
  readonly lessonId: number;
  readonly isCompleted: boolean;
  readonly bestScore: number;
  readonly timesCompleted: number;
  readonly progressPercent: number;
  readonly lastCompletedAt: string | null;
  readonly isPerfect: boolean;
}

export interface NormalizedLessonProgressSnapshot {
  readonly firebaseUid: string;
  readonly sourceUpdatedAt: string;
  readonly lessons: readonly LessonProgressEntry[];
  readonly omittedPracticeCount: number;
}

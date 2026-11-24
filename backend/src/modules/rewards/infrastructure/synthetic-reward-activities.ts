import type { LessonExercise } from '../../lesson-completion/domain/lesson-scoring.js';
import type { PracticeMode } from '../domain/activity-reward-policy.js';
import type { ActivityCatalog } from '../application/activity-rewards.js';

const exercises = [
  { id: 'choice-1', prompt: 'Que numero viene despues de 2?', options: [{ id: 'a', label: '3' }, { id: 'b', label: '5' }], correctOptionId: 'a' },
  { id: 'choice-2', prompt: 'Que numero viene despues de 5?', options: [{ id: 'a', label: '3' }, { id: 'b', label: '6' }], correctOptionId: 'b' },
] as const satisfies readonly LessonExercise[];

export const syntheticPracticeActivities = {
  mistakes: { version: 'synthetic-mistakes-v1', policyVersion: 'v1', exercises },
  review: { version: 'synthetic-review-v1', policyVersion: 'v1', exercises },
  timed: { version: 'synthetic-timed-v1', policyVersion: 'v1', exercises },
} as const satisfies Record<PracticeMode, { version: string; policyVersion: 'v1'; exercises: readonly LessonExercise[] }>;

export const syntheticDialogueActivity = {
  dialogueId: 1, version: 'synthetic-dialogue-1-v1', policyVersion: 'v1', baseXp: 25, exercises,
} as const;

export const syntheticRewardCatalog: ActivityCatalog = (selection, version) => {
  const content = selection.kind === 'practice' ? syntheticPracticeActivities[selection.mode] :
    selection.dialogueId === syntheticDialogueActivity.dialogueId ? syntheticDialogueActivity : null;
  return content && (version === undefined || content.version === version) ? content : null;
};

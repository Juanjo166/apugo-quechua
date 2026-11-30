import { PilotError } from './administration.js';
import { contentId } from './content.js';

export interface Answer { questionId: string; optionId: string }
export interface Question {
  kind: 'question';
  id: string;
  prompt: string;
  options: { id: string; text: string }[];
  correctOptionId: string;
  image?: string;
}

function fields(body: unknown, keys: string[]): Record<string, unknown> {
  if (!body || typeof body !== 'object' || Array.isArray(body) ||
      Object.keys(body).length !== keys.length || keys.some(key => !Object.hasOwn(body, key))) {
    throw new PilotError('bad_request');
  }
  return body as Record<string, unknown>;
}

export function readAssignment(body: unknown) {
  const { groupId, revisionId } = fields(body, ['groupId', 'revisionId']);
  return { groupId: contentId(groupId), revisionId: contentId(revisionId) };
}

export function readAnswers(body: unknown): Answer[] {
  const { answers } = fields(body, ['answers']);
  if (!Array.isArray(answers) || answers.length < 1 || answers.length > 30) throw new PilotError('bad_request');
  const parsed = answers.map(raw => {
    const { questionId, optionId } = fields(raw, ['questionId', 'optionId']);
    return { questionId: contentId(questionId), optionId: contentId(optionId) };
  });
  if (new Set(parsed.map(answer => answer.questionId)).size !== parsed.length) throw new PilotError('bad_request');
  return parsed.sort((a, b) => a.questionId.localeCompare(b.questionId));
}

export function score(questions: Question[], answers: Answer[]) {
  const choices = new Map(answers.map(answer => [answer.questionId, answer.optionId]));
  if (choices.size !== questions.length) throw new PilotError('bad_request');
  let correct = 0;
  for (const question of questions) {
    const choice = choices.get(question.id);
    if (!question.options.some(option => option.id === choice)) throw new PilotError('bad_request');
    if (choice === question.correctOptionId) correct++;
  }
  return correct;
}

import { describe, expect, test } from '@jest/globals';
import { readContentAction, readDraft } from '../../dist/modules/teaching-pilot/application/content.js';
import { readAnswers, readAssignment, score } from '../../dist/modules/teaching-pilot/application/evaluations.js';

const id = n => `70000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const questions = [1, 2].map(n => ({
  kind: 'question', id: id(n), prompt: 'Demo',
  options: [{ id: id(n * 10), text: 'A' }, { id: id(n * 10 + 1), text: 'B' }],
  correctOptionId: id(n * 10),
}));
const answers = questions.map(q => ({ questionId: q.id, optionId: q.correctOptionId }));
const draft = { version: 0, kind: 'evaluation', title: ' Evaluacion ', position: 0, elements: questions };

describe('Evaluaciones del piloto docente', () => {
  test('normaliza el comando de asignacion y ordena respuestas para el reenvio', () => {
    expect(readAssignment({ groupId: id(3), revisionId: id(4) })).toEqual({ groupId: id(3), revisionId: id(4) });
    expect(readAnswers({ answers: answers.toReversed() })).toEqual(answers);
    expect(score(questions, answers)).toBe(2);
    expect(score(questions, [answers[0], { ...answers[1], optionId: id(21) }])).toBe(1);
  });

  test.each([
    null, { answers: [] }, { answers: [answers[0], answers[0]] },
    { answers, xp: 500 }, { answers: [{ ...answers[0], correct: true }] },
    { answers: [{ ...answers[0], optionId: 'bad-id' }] },
  ])('rechaza entrada invalida: %j', value => {
    expect(() => readAnswers(value)).toThrow('bad_request');
  });

  test('rechaza preguntas faltantes y opciones que no pertenecen a la pregunta', () => {
    expect(() => score(questions, answers.slice(0, 1))).toThrow('bad_request');
    expect(() => score(questions, [answers[0], { ...answers[1], optionId: id(10) }])).toThrow('bad_request');
  });

  test('valida borradores y acciones versionadas', () => {
    expect(readDraft(draft, true)).toEqual({ ...draft, title: 'Evaluacion' });
    expect(readDraft({ ...draft, version: 2 }, false).version).toBe(2);
    expect(readContentAction({ version: 2, action: 'publish' })).toEqual({ version: 2, action: 'publish' });
    expect(readContentAction({ version: 3, action: 'archive' }).action).toBe('archive');
  });

  test.each([
    { ...draft, version: 1 }, { ...draft, title: '   ' }, { ...draft, position: -1 },
    { ...draft, elements: [questions[0], questions[0]] },
    { ...draft, elements: [{ ...questions[0], correctOptionId: id(99) }] },
    { ...draft, elements: [{ kind: 'text', value: 'No corresponde' }] },
    { ...draft, kind: 'lesson', elements: [{ kind: 'link', value: 'http://example.invalid' }] },
  ])('rechaza borrador invalido: %j', value => {
    expect(() => readDraft(value, true)).toThrow('bad_request');
  });
});

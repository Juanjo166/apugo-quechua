import { isUuid, PilotError } from './administration.js';

type Resource = { kind: 'text' | 'link'; value: string };
type Option = { id: string; text: string };
type Question = { kind: 'question'; id: string; prompt: string; options: Option[]; correctOptionId: string; image?: string };
export type Element = Resource | Question;
export type Draft = { version: number; kind: 'lesson' | 'evaluation'; title: string; position: number; elements: Element[] };

function record(value: unknown, keys: string[]): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || Array.isArray(value) ||
      Object.keys(value).length !== keys.length || keys.some(key => !Object.hasOwn(value, key))) {
    throw new PilotError('bad_request');
  }
  return value as Record<string, unknown>;
}

function integer(value: unknown, min: number, max: number): number {
  if (typeof value !== 'number' || !Number.isInteger(value) || value < min || value > max) throw new PilotError('bad_request');
  return value;
}

function text(value: unknown, max: number): string {
  if (typeof value !== 'string' || !value.trim() || [...value].length > max ||
      /[\u0000\uD800-\uDFFF]/u.test(value)) throw new PilotError('bad_request');
  return value.trim();
}

export function contentId(value: unknown): string {
  if (!isUuid(value)) throw new PilotError('bad_request');
  return value.toLowerCase();
}

function element(raw: unknown): Element {
  const kind = raw && typeof raw === 'object' && 'kind' in raw ? raw.kind : undefined;
  if (kind === 'text' || kind === 'link') {
    const value = text(record(raw, ['kind', 'value']).value, 2000);
    if (kind === 'link') {
      let url: URL;
      try { url = new URL(value); } catch { throw new PilotError('bad_request'); }
      if (url.protocol !== 'https:' || url.username || url.password) throw new PilotError('bad_request');
    }
    return { kind, value };
  }
  if (kind !== 'question') throw new PilotError('bad_request');
  // SDD-012: imagen opcional (emoji de la pregunta del curso o del profesor).
  const withImage = raw && typeof raw === 'object' && Object.hasOwn(raw, 'image');
  const fields = record(raw, ['kind', 'id', 'prompt', 'options', 'correctOptionId', ...(withImage ? ['image'] : [])]);
  const { id, prompt, options, correctOptionId } = fields;
  const image = withImage ? text(fields.image, 8) : undefined;
  if (!Array.isArray(options) || options.length < 2 || options.length > 6) throw new PilotError('bad_request');
  const parsed = options.map(value => {
    const option = record(value, ['id', 'text']);
    return { id: contentId(option.id), text: text(option.text, 200) };
  });
  const ids = new Set(parsed.map(option => option.id));
  const correct = contentId(correctOptionId);
  if (ids.size !== parsed.length || !ids.has(correct)) throw new PilotError('bad_request');
  return { kind, id: contentId(id), prompt: text(prompt, 500), options: parsed, correctOptionId: correct,
    ...(image !== undefined ? { image } : {}) };
}

export function readDraft(raw: unknown, creating: boolean): Draft {
  const value = record(raw, ['version', 'kind', 'title', 'position', 'elements']);
  const { kind, elements } = value;
  if ((kind !== 'lesson' && kind !== 'evaluation') || !Array.isArray(elements) || elements.length > 30) {
    throw new PilotError('bad_request');
  }
  const parsed = elements.map(element);
  const questions = parsed.filter(item => item.kind === 'question');
  if ((kind === 'evaluation' && questions.length !== parsed.length) ||
      new Set(questions.map(item => item.id)).size !== questions.length) throw new PilotError('bad_request');
  return { kind, version: integer(value.version, creating ? 0 : 1, creating ? 0 : 2147483647),
    title: text(value.title, 120), position: integer(value.position, 0, 10000), elements: parsed };
}

export function readContentAction(raw: unknown) {
  const { version, action } = record(raw, ['version', 'action']);
  if (action !== 'publish' && action !== 'archive') throw new PilotError('bad_request');
  return { version: integer(version, 1, 2147483647), action } as const;
}

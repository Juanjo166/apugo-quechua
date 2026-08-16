'use strict';

// Ejecutar con: node --test api/_prompt.test.js

const test = require('node:test');
const assert = require('node:assert');
const { buildSystemPrompt, formatVocabulary, clean, toPositiveInt } = require('./_prompt');

const fullContext = {
  lessonNumber: 5,
  lessonTitle: 'Animales',
  lessonSubtitle: 'Uywakuna',
  unit: 1,
  vocabulary: [
    { termino: 'Uywa', equivale: 'animal' },
    { termino: 'Allqu', equivale: 'perro' },
  ],
  level: 3,
  totalXp: 320,
  completedLessons: 4,
  streak: 5,
};

test('incluye las reglas de idioma y de alcance', () => {
  const prompt = buildSystemPrompt(fullContext);

  assert.match(prompt, /SIEMPRE en espanol/);
  assert.match(prompt, /Solo hablas de quechua/);
  assert.match(prompt, /No inventes vocabulario/);
});

test('prohibe resolver los ejercicios pero permite explicar palabras', () => {
  const prompt = buildSystemPrompt(fullContext);

  assert.match(prompt, /NO RESUELVAS LOS EJERCICIOS/);
  assert.match(prompt, /no la des/);
  assert.match(prompt, /ejemplo DISTINTO/);
  // La distincion importa: negarse a todo lo haria inutil como tutor.
  assert.match(prompt, /que significa una palabra concreta, si puedes explicarla/);
});

test('inyecta leccion, unidad y progreso', () => {
  const prompt = buildSystemPrompt(fullContext);

  assert.match(prompt, /Unidad 1, leccion 5: "Animales" \(Uywakuna\)/);
  assert.match(prompt, /4 lecciones completadas, 320 XP \(nivel 3\)/);
  assert.match(prompt, /racha de 5 dias/);
});

test('inyecta el vocabulario como pares legibles', () => {
  const prompt = buildSystemPrompt(fullContext);

  assert.match(prompt, /Uywa = animal/);
  assert.match(prompt, /Allqu = perro/);
});

test('funciona con contexto vacio, nulo o incompleto', () => {
  for (const ctx of [undefined, null, {}, { lessonNumber: 0 }]) {
    const prompt = buildSystemPrompt(ctx);
    assert.ok(prompt.length > 0);
    assert.match(prompt, /tutor de quechua de ApuGO/);
    // Sin leccion no debe aparecer una referencia rota.
    assert.doesNotMatch(prompt, /leccion 0/);
  }
});

test('omite la seccion de vocabulario cuando no lo hay', () => {
  const prompt = buildSystemPrompt({ ...fullContext, vocabulary: [] });
  assert.doesNotMatch(prompt, /VOCABULARIO DE SU LECCION ACTUAL/);
});

test('descarta entradas de vocabulario incompletas', () => {
  const formatted = formatVocabulary([
    { termino: 'Uywa', equivale: 'animal' },
    { termino: '', equivale: 'vacio' },
    { termino: 'SinEquivalente', equivale: '' },
    null,
    'texto suelto',
  ]);

  assert.strictEqual(formatted, 'Uywa = animal');
});

test('acota el vocabulario para no inflar el prompt', () => {
  const many = Array.from({ length: 100 }, (_, i) => ({
    termino: `t${i}`,
    equivale: `e${i}`,
  }));

  assert.strictEqual(formatVocabulary(many).split('; ').length, 40);
});

test('clean recorta, normaliza espacios y trunca', () => {
  assert.strictEqual(clean('  hola   mundo  ', 50), 'hola mundo');
  assert.strictEqual(clean('a'.repeat(80), 10), 'a'.repeat(10));
  assert.strictEqual(clean(undefined, 10), '');
  assert.strictEqual(clean(42, 10), '');
});

test('toPositiveInt sanea valores corruptos', () => {
  assert.strictEqual(toPositiveInt(undefined), 0);
  assert.strictEqual(toPositiveInt(-5), 0);
  assert.strictEqual(toPositiveInt('12'), 12);
  assert.strictEqual(toPositiveInt(3.9), 3);
  assert.strictEqual(toPositiveInt('abc'), 0);
});

test('un contexto malicioso no puede inyectar instrucciones sin control', () => {
  // El cliente solo envia datos; aun asi se recortan para que no puedan
  // empujar fuera el resto del prompt.
  const prompt = buildSystemPrompt({
    ...fullContext,
    lessonTitle: 'X'.repeat(500),
  });

  assert.ok(!prompt.includes('X'.repeat(61)));
  assert.match(prompt, /NO RESUELVAS LOS EJERCICIOS/);
});

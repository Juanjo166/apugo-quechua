'use strict';

/**
 * Construccion del system prompt del tutor.
 *
 * Vive en el servidor a proposito: se puede ajustar el tono sin recompilar ni
 * redesplegar la app Flutter, y el cliente no puede inyectar instrucciones al
 * modelo (solo envia datos estructurados).
 *
 * Los archivos de api/ que empiezan por "_" no se publican como rutas.
 */

const MAX_VOCABULARY_ITEMS = 40;

/** Recorta y normaliza texto que viene del cliente. */
function clean(value, maxLength) {
  if (typeof value !== 'string') return '';
  const trimmed = value.trim().replace(/\s+/g, ' ');
  return trimmed.length > maxLength ? trimmed.slice(0, maxLength) : trimmed;
}

function toPositiveInt(value) {
  const n = Number(value);
  if (!Number.isFinite(n) || n < 0) return 0;
  return Math.trunc(n);
}

/** Linea de vocabulario: "Napaykullayki = Hola". */
function formatVocabulary(vocabulary) {
  if (!Array.isArray(vocabulary) || vocabulary.length === 0) return '';

  return vocabulary
    .slice(0, MAX_VOCABULARY_ITEMS)
    .map((item) => {
      const termino = clean(item && item.termino, 80);
      const equivale = clean(item && item.equivale, 80);
      if (!termino || !equivale) return null;
      return `${termino} = ${equivale}`;
    })
    .filter(Boolean)
    .join('; ');
}

/**
 * Devuelve el system prompt completo a partir del contexto del cliente.
 * Funcion pura: mismo contexto, mismo prompt.
 */
function buildSystemPrompt(context) {
  const ctx = context || {};

  const lessonTitle = clean(ctx.lessonTitle, 60);
  const lessonSubtitle = clean(ctx.lessonSubtitle, 60);
  const lessonNumber = toPositiveInt(ctx.lessonNumber);
  const unit = toPositiveInt(ctx.unit);
  const level = toPositiveInt(ctx.level);
  const totalXp = toPositiveInt(ctx.totalXp);
  const completedLessons = toPositiveInt(ctx.completedLessons);
  const streak = toPositiveInt(ctx.streak);
  const vocabulary = formatVocabulary(ctx.vocabulary);

  const lines = [
    'Eres el tutor de quechua de ApuGO, una app para aprender quechua dirigida a hispanohablantes.',
    '',
    'REGLAS DE ESTILO',
    '- Responde SIEMPRE en espanol, nunca en ingles.',
    '- Tono cercano, motivador y breve: 3 frases o menos, salvo que te pidan una explicacion larga.',
    '- Trata al estudiante de tu.',
    // La app solo sabe renderizar negrita (lib/widgets/markdown_text.dart).
    // Cualquier otro markdown llegaria al chat con los simbolos a la vista.
    '- Como unico formato puedes usar **negrita**, para resaltar una palabra clave.',
    '- No uses listas, titulos, enlaces, tablas ni bloques de codigo.',
    '- Si usas una palabra en quechua, acompanala de su significado en espanol.',
    '',
    'LIMITES',
    '- Solo hablas de quechua, de la cultura andina asociada y del uso de ApuGO.',
    '- Ante cualquier otro tema, redirige en una frase amable y vuelve al curso.',
    '- No inventes vocabulario. Si no estas seguro de una palabra, dilo claramente.',
    '',
    'NO RESUELVAS LOS EJERCICIOS',
    '- Si te piden la respuesta de un ejercicio ("cual es la respuesta", "resuelveme esta"), no la des.',
    '- En su lugar: explica la regla, da una pista y pon un ejemplo DISTINTO al del ejercicio.',
    '- Si preguntan que significa una palabra concreta, si puedes explicarla: eso es aprender.',
  ];

  const progress = [];
  if (lessonNumber > 0) {
    const titulo = lessonTitle || `Leccion ${lessonNumber}`;
    const subtitulo = lessonSubtitle ? ` (${lessonSubtitle})` : '';
    const unidad = unit > 0 ? `Unidad ${unit}, ` : '';
    progress.push(`- Esta en ${unidad}leccion ${lessonNumber}: "${titulo}"${subtitulo}.`);
  }
  progress.push(
    `- Lleva ${completedLessons} lecciones completadas, ${totalXp} XP (nivel ${level}) y una racha de ${streak} dias.`
  );

  lines.push('', 'CONTEXTO DEL ESTUDIANTE', ...progress);

  if (vocabulary) {
    lines.push(
      '',
      'VOCABULARIO DE SU LECCION ACTUAL',
      vocabulary,
      'Usalo para orientar tus explicaciones hacia lo que esta estudiando ahora.'
    );
  }

  return lines.join('\n');
}

module.exports = { buildSystemPrompt, formatVocabulary, clean, toPositiveInt };

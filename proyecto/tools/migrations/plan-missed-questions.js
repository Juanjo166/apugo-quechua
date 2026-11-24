'use strict';

/**
 * Logica de la reindexacion de `missedQuestions`, aislada de firebase-admin.
 *
 * CONTEXTO
 * La clave de cada pregunta fallada se construia con
 *     '${lessonNumber}_${question['question'].hashCode}'
 * y Dart no garantiza que String.hashCode sea igual entre plataformas: la VM y
 * dart2js devuelven valores distintos. Como la web y el movil escriben el MISMO
 * documento de usuario, la misma pregunta acababa bajo dos claves.
 *
 * stableQuestionId() debe devolver exactamente lo mismo que
 * FirestoreService.stableQuestionId() en Dart; ambas comparten casos de test.
 */

/** FNV-1a de 32 bits sobre los code units. Espejo del helper en Dart. */
function stableQuestionId(lessonNumber, questionText) {
  const text = String(questionText == null ? '' : questionText);
  let hash = 0x811c9dc5;

  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    // Math.imul da la multiplicacion de 32 bits exacta; `hash * prime` a secas
    // pasa de 2^53 y perderia precision.
    hash = Math.imul(hash, 0x01000193) >>> 0;
  }

  return `${lessonNumber}_${hash.toString(16).padStart(8, '0')}`;
}

/** Las claves ya migradas tienen la forma `<leccion>_<8 hex>`. */
function looksMigrated(key) {
  return /^\d+_[0-9a-f]{8}$/.test(String(key));
}

/** Numero de leccion: primero el campo, luego el prefijo de la clave vieja. */
function lessonNumberFor(entry, oldKey) {
  const fromField = Number(entry && entry.lessonNumber);
  if (Number.isInteger(fromField)) return fromField;

  const fromKey = Number(String(oldKey).split('_')[0]);
  return Number.isInteger(fromKey) ? fromKey : null;
}

/**
 * Milisegundos de `missedAt`, sea Timestamp de Firestore, Date o numero.
 * Se usa solo para decidir cual de dos entradas fusionadas es la mas reciente.
 */
function missedAtMillis(value) {
  if (!value) return 0;
  if (typeof value.toMillis === 'function') return value.toMillis();
  if (value instanceof Date) return value.getTime();
  if (typeof value === 'number') return value;
  if (typeof value.seconds === 'number') return value.seconds * 1000;
  return 0;
}

function timesWrongOf(entry) {
  const n = Number(entry && entry.timesWrong);
  return Number.isFinite(n) && n > 0 ? Math.floor(n) : 1;
}

/**
 * Plan de reescritura de un usuario.
 *
 * @param {object} data           documento de users/{uid}
 * @param {object} opts
 * @param {*} opts.deleteSentinel FieldValue.delete() del Admin SDK
 * @returns {{update: object, notes: string[], rekeyed: number, merged: number, skipped: number}}
 */
function planForUser(data, opts) {
  const missed = (data && data.missedQuestions) || {};
  const deleteSentinel = opts && opts.deleteSentinel;
  const update = {};
  const notes = [];

  // newId -> { entry, sources: [claves viejas], timesWrong, missedAt }
  const groups = new Map();
  let skipped = 0;

  for (const [oldKey, rawEntry] of Object.entries(missed)) {
    const entry = rawEntry && typeof rawEntry === 'object' ? rawEntry : null;
    const lessonNumber = lessonNumberFor(entry, oldKey);
    const questionText = entry && entry.question;

    // Sin texto o sin leccion la clave no es reconstruible. Se deja intacta:
    // borrarla perderia un fallo real del usuario.
    if (!entry || lessonNumber === null || typeof questionText !== 'string') {
      skipped++;
      notes.push(`${oldKey}: sin texto o sin leccion, se deja como esta`);
      continue;
    }

    const newId = stableQuestionId(lessonNumber, questionText);
    const existing = groups.get(newId);

    if (!existing) {
      groups.set(newId, {
        entry,
        sources: [oldKey],
        timesWrong: timesWrongOf(entry),
        missedAt: entry.missedAt,
      });
      continue;
    }

    // Duplicado: la misma pregunta guardada desde dos plataformas.
    existing.sources.push(oldKey);
    existing.timesWrong += timesWrongOf(entry);

    // Se conserva el fallo mas reciente: es el que ordena la practica de errores.
    if (missedAtMillis(entry.missedAt) > missedAtMillis(existing.missedAt)) {
      existing.entry = entry;
      existing.missedAt = entry.missedAt;
    }
  }

  let rekeyed = 0;
  let merged = 0;

  for (const [newId, group] of groups) {
    const alreadyCorrect =
      group.sources.length === 1 && group.sources[0] === newId;

    // Una sola fuente que ya vive bajo la clave buena: nada que hacer.
    if (alreadyCorrect && timesWrongOf(group.entry) === group.timesWrong) {
      continue;
    }

    if (group.sources.length > 1) {
      merged++;
      notes.push(
        `${newId}: fusiona ${group.sources.length} duplicados ` +
          `(${group.sources.join(', ')}), timesWrong ${group.timesWrong}`
      );
    } else {
      rekeyed++;
      notes.push(`${group.sources[0]} -> ${newId}`);
    }

    update[`missedQuestions.${newId}`] = {
      ...group.entry,
      timesWrong: group.timesWrong,
    };

    for (const source of group.sources) {
      if (source !== newId) {
        update[`missedQuestions.${source}`] = deleteSentinel;
      }
    }
  }

  return { update, notes, rekeyed, merged, skipped };
}

module.exports = {
  planForUser,
  stableQuestionId,
  looksMigrated,
  lessonNumberFor,
  missedAtMillis,
  timesWrongOf,
};

'use strict';

/**
 * Logica de decision de la migracion `fix-perfect-lessons`, aislada de
 * firebase-admin para poder ejercitarla con datos sinteticos.
 * Ver fix-perfect-lessons.js para el contexto del bug.
 */

// Puntos por acierto a la primera (lesson_screen.dart: `_isRetryQuestion ? 10 : 20`).
const POINTS_PER_FIRST_TRY_CORRECT = 20;

// Unico logro de tipo perfectScore (models/achievement.dart).
const PERFECT_ACHIEVEMENT_ID = 'perfect_3';
const PERFECT_ACHIEVEMENT_TARGET = 3;
const PERFECT_ACHIEVEMENT_REWARD_XP = 75;

/**
 * Calcula los cambios de un usuario. Funcion pura: no escribe nada.
 *
 * @param {object} data documento del usuario
 * @param {object} opts
 * @param {Record<string, number>} opts.questionCounts  leccion -> nº de preguntas
 * @param {*} opts.deleteSentinel  valor que marca "borrar campo"
 *   (admin.firestore.FieldValue.delete() en produccion)
 * @returns {{update: object, notes: string[], realPerfect: number,
 *            storedPerfect: number, revokedAchievement: boolean}}
 */
function planForUser(data, { questionCounts, deleteSentinel }) {
  const doc = data || {};
  const lessons = doc.lessonsProgress || {};

  const perfectScoreFor = (lessonNumber) => {
    const count = questionCounts[String(lessonNumber)];
    if (!count) return null; // no es leccion del curso (98/99/100 o contenido retirado)
    return count * POINTS_PER_FIRST_TRY_CORRECT;
  };

  const perfectLessonNumbers = [];
  for (const [key, lesson] of Object.entries(lessons)) {
    if (!lesson || !lesson.isCompleted) continue;
    const target = perfectScoreFor(key);
    if (target === null) continue;
    if ((lesson.bestScore || 0) >= target) {
      perfectLessonNumbers.push(key);
    }
  }

  const realPerfect = perfectLessonNumbers.length;
  const storedPerfect = doc.perfectLessons || 0;

  const update = {};
  const notes = [];

  if (storedPerfect !== realPerfect) {
    update.perfectLessons = realPerfect;
    notes.push(`perfectLessons ${storedPerfect} -> ${realPerfect}`);
  }

  // Backfill del campo nuevo, solo donde falte.
  for (const lessonNumber of perfectLessonNumbers) {
    if (lessons[lessonNumber].isPerfect !== true) {
      update[`lessonsProgress.${lessonNumber}.isPerfect`] = true;
      notes.push(`leccion ${lessonNumber} marcada isPerfect`);
    }
  }

  // Revocar el logro si ya no se sostiene.
  const unlocked = doc.unlockedAchievements || {};
  const hadAchievement = Object.prototype.hasOwnProperty.call(
    unlocked,
    PERFECT_ACHIEVEMENT_ID
  );
  let revokedAchievement = false;

  if (hadAchievement && realPerfect < PERFECT_ACHIEVEMENT_TARGET) {
    revokedAchievement = true;
    update[`unlockedAchievements.${PERFECT_ACHIEVEMENT_ID}`] = deleteSentinel;

    const currentXp = doc.totalXp || 0;
    const newXp = Math.max(0, currentXp - PERFECT_ACHIEVEMENT_REWARD_XP);
    update.totalXp = newXp;

    notes.push(
      `logro ${PERFECT_ACHIEVEMENT_ID} revocado ` +
        `(${realPerfect}/${PERFECT_ACHIEVEMENT_TARGET}), ` +
        `totalXp ${currentXp} -> ${newXp}`
    );
  }

  return { update, notes, realPerfect, storedPerfect, revokedAchievement };
}

module.exports = {
  planForUser,
  POINTS_PER_FIRST_TRY_CORRECT,
  PERFECT_ACHIEVEMENT_ID,
  PERFECT_ACHIEVEMENT_TARGET,
  PERFECT_ACHIEVEMENT_REWARD_XP,
};

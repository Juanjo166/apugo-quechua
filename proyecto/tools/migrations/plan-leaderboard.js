'use strict';

/**
 * Logica de la proyeccion publica del ranking, aislada de firebase-admin.
 *
 * Debe producir exactamente los mismos campos que
 * FirestoreService.syncLeaderboardEntry() en Dart, y pasar la validacion
 * isValidLeaderboardEntry() de firestore.rules. Si cambia uno, cambian los tres.
 */

/** Clave de semana (lunes) usada por weeklyXpWeek. Igual que _currentWeekKey. */
function weekKey(date) {
  const d = new Date(date.getFullYear(), date.getMonth(), date.getDate());
  // getDay(): domingo = 0. weekday de Dart: lunes = 1 ... domingo = 7.
  const weekday = d.getDay() === 0 ? 7 : d.getDay();
  d.setDate(d.getDate() - (weekday - 1));

  const month = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${d.getFullYear()}-${month}-${day}`;
}

/** Igual que FirestoreService.displayNameFromEmail. */
function displayNameFromEmail(email) {
  const username = String(email || '').split('@')[0].trim();
  if (!username) return 'Usuario';
  const capped = username.length > 40 ? username.slice(0, 40) : username;
  return capped[0].toUpperCase() + capped.slice(1);
}

/** Solo cuenta el XP semanal si pertenece a la semana en curso. */
function weeklyXpFor(data, currentWeekKey) {
  if (data.weeklyXpWeek !== currentWeekKey) return 0;
  return data.weeklyXp || 0;
}

/** Fuerza enteros no negativos: las reglas rechazan otra cosa. */
function safeInt(value) {
  const n = Number(value);
  if (!Number.isFinite(n)) return 0;
  return Math.max(0, Math.trunc(n));
}

/**
 * Construye la entrada publica de un usuario. Funcion pura.
 * `updatedAt` lo pone el llamante (serverTimestamp en produccion).
 */
function buildLeaderboardEntry(data, { currentWeekKey }) {
  const doc = data || {};
  return {
    displayName: displayNameFromEmail(doc.email),
    totalXp: safeInt(doc.totalXp),
    weeklyXp: safeInt(weeklyXpFor(doc, currentWeekKey)),
    weeklyXpWeek: currentWeekKey,
    streak: safeInt(doc.streak),
    crowns: safeInt(doc.crowns),
  };
}

module.exports = {
  buildLeaderboardEntry,
  displayNameFromEmail,
  weekKey,
  weeklyXpFor,
  safeInt,
};

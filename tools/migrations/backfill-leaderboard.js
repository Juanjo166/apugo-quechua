#!/usr/bin/env node
/**
 * Migracion: puebla la coleccion `leaderboard` desde `users`.
 *
 * CONTEXTO
 * El ranking leia la coleccion `users` entera. Eso obliga a que las reglas
 * permitan a cualquiera leer el documento completo de los demas (email,
 * preguntas falladas, progreso), porque Firestore no sabe restringir campos en
 * una lectura. La app pasa a leer de `leaderboard/{uid}`, una proyeccion
 * publica con solo lo que el ranking muestra.
 *
 * Sin este backfill el ranking sale vacio hasta que cada usuario vuelva a
 * jugar, porque la entrada solo se crea al sincronizar.
 *
 * ORDEN DE DESPLIEGUE
 *   1. Ejecutar este script (Admin SDK: ignora las reglas, se puede correr con
 *      las reglas antiguas todavia activas).
 *   2. Publicar las reglas: firebase deploy --only firestore:rules,firestore:indexes
 *   3. Publicar la app nueva.
 *
 * Las reglas van ANTES que la app: las anteriores solo contemplaban
 * /users/{userId} y Firestore deniega por defecto lo no permitido, asi que con
 * ellas activas la app nueva no podria leer ni escribir `leaderboard`.
 * Entre 2 y 3 la app antigua pierde el ranking; hazlos seguidos.
 *
 * USO
 *   npm install
 *   export GOOGLE_APPLICATION_CREDENTIALS=/ruta/serviceAccountKey.json
 *   node backfill-leaderboard.js            # dry-run
 *   node backfill-leaderboard.js --apply    # escribe
 */

'use strict';

const admin = require('firebase-admin');
const { buildLeaderboardEntry, weekKey } = require('./plan-leaderboard');

// Firestore limita a 500 operaciones por batch.
const BATCH_LIMIT = 400;

const apply = process.argv.includes('--apply');

async function main() {
  admin.initializeApp({ credential: admin.credential.applicationDefault() });
  const db = admin.firestore();

  const currentWeekKey = weekKey(new Date());

  console.log(
    apply
      ? '=== MODO APPLY: se van a escribir cambios ==='
      : '=== DRY-RUN: no se escribe nada. Usa --apply para ejecutar ==='
  );
  console.log(`Semana en curso: ${currentWeekKey}\n`);

  const snapshot = await db.collection('users').get();
  console.log(`Usuarios encontrados: ${snapshot.size}\n`);

  let written = 0;
  let batch = db.batch();
  let batchCount = 0;

  for (const doc of snapshot.docs) {
    const entry = buildLeaderboardEntry(doc.data(), { currentWeekKey });

    console.log(
      `${doc.id}  ${entry.displayName}  ` +
        `totalXp=${entry.totalXp} weeklyXp=${entry.weeklyXp} ` +
        `racha=${entry.streak} coronas=${entry.crowns}`
    );
    written++;

    if (apply) {
      batch.set(db.collection('leaderboard').doc(doc.id), {
        ...entry,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      batchCount++;
      if (batchCount >= BATCH_LIMIT) {
        await batch.commit();
        batch = db.batch();
        batchCount = 0;
      }
    }
  }

  if (apply && batchCount > 0) {
    await batch.commit();
  }

  console.log('\n--- Resumen ---');
  console.log(`Entradas de ranking: ${written}`);
  console.log(apply ? '\nCambios aplicados.' : '\nDry-run: no se escribio nada.');
}

main().catch((err) => {
  console.error('La migracion fallo:', err);
  process.exit(1);
});

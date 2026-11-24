#!/usr/bin/env node
/**
 * Migracion: repara `perfectLessons` y el logro `perfect_3`.
 *
 * CONTEXTO
 * En lesson_screen.dart, `isPerfect` se calculaba como
 *     _correctAnswersCount == _originalQuestionsCount
 * Como una respuesta fallada se reencola al final de la lista, la leccion solo
 * puede terminar tras un acierto, asi que esa igualdad se cumplia SIEMPRE.
 * Resultado: toda leccion completada incrementaba `perfectLessons`, y ademas lo
 * hacia otra vez en cada repeticion.
 *
 * RECONSTRUCCION
 * La puntuacion es 20 por acierto a la primera y 10 por acierto en reintento,
 * asi que el maximo (20 * numeroDePreguntas) solo se alcanza sin ningun fallo.
 * `bestScore` guarda el maximo historico => es un detector exacto de "esta
 * leccion se supero alguna vez sin errores".
 *
 * QUE HACE
 *   1. Recalcula perfectLessons = nº de lecciones con bestScore >= 20 * N.
 *   2. Backfill de lessonsProgress.<n>.isPerfect (campo nuevo).
 *   3. Si `perfect_3` estaba desbloqueado sin merecerlo, lo revoca y resta sus
 *      75 XP de bonus, para que al volver a ganarlo no se pague dos veces.
 *
 * QUE NO HACE
 *   No revierte el XP farmeado repitiendo lecciones o dialogos: no se guardo la
 *   puntuacion de cada repeticion, solo `timesCompleted`, asi que ese importe no
 *   es reconstruible. Solo se corrige de aqui en adelante.
 *
 * USO
 *   npm install
 *   export GOOGLE_APPLICATION_CREDENTIALS=/ruta/serviceAccountKey.json
 *   node fix-perfect-lessons.js            # dry-run, no escribe nada
 *   node fix-perfect-lessons.js --apply    # escribe
 *
 * La logica de decision vive en plan-perfect-lessons.js y esta cubierta por
 * plan-perfect-lessons.test.js (node --test).
 */

'use strict';

const fs = require('fs');
const path = require('path');
const admin = require('firebase-admin');

const {
  planForUser,
  PERFECT_ACHIEVEMENT_REWARD_XP,
} = require('./plan-perfect-lessons');

// Generado con: dart run tools/dump_question_counts.dart > question_counts.json
const questionCounts = JSON.parse(
  fs.readFileSync(path.join(__dirname, 'question_counts.json'), 'utf8')
);

// Firestore limita a 500 operaciones por batch.
const BATCH_LIMIT = 400;

const apply = process.argv.includes('--apply');

async function main() {
  admin.initializeApp({ credential: admin.credential.applicationDefault() });
  const db = admin.firestore();

  const opts = {
    questionCounts,
    deleteSentinel: admin.firestore.FieldValue.delete(),
  };

  console.log(
    apply
      ? '=== MODO APPLY: se van a escribir cambios ==='
      : '=== DRY-RUN: no se escribe nada. Usa --apply para ejecutar ==='
  );
  console.log('');

  const snapshot = await db.collection('users').get();
  console.log(`Usuarios encontrados: ${snapshot.size}\n`);

  let touched = 0;
  let achievementsRevoked = 0;
  let batch = db.batch();
  let batchCount = 0;

  for (const doc of snapshot.docs) {
    const data = doc.data() || {};
    const { update, notes, realPerfect, storedPerfect, revokedAchievement } =
      planForUser(data, opts);

    if (Object.keys(update).length === 0) continue;

    touched++;
    if (revokedAchievement) achievementsRevoked++;

    console.log(`${doc.id}  ${data.email || '(sin email)'}`);
    console.log(`   perfectas reales: ${realPerfect} (guardado: ${storedPerfect})`);
    for (const note of notes) console.log(`   - ${note}`);
    console.log('');

    if (apply) {
      batch.update(doc.ref, update);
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

  console.log('--- Resumen ---');
  console.log(`Usuarios a corregir : ${touched} de ${snapshot.size}`);
  console.log(`Logros revocados    : ${achievementsRevoked}`);
  console.log(
    `XP de bonus retirado: ${achievementsRevoked * PERFECT_ACHIEVEMENT_REWARD_XP} (maximo teorico)`
  );
  console.log(apply ? '\nCambios aplicados.' : '\nDry-run: no se escribio nada.');
}

main().catch((err) => {
  console.error('La migracion fallo:', err);
  process.exit(1);
});

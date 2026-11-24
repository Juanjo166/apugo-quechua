#!/usr/bin/env node
/**
 * Migracion: reindexa `missedQuestions` con una clave estable.
 *
 * CONTEXTO
 * En firestore_service.dart la clave de cada pregunta fallada se construia asi:
 *     '${lessonNumber}_${question['question'].hashCode}'
 * Dart NO garantiza que String.hashCode sea igual entre plataformas: la VM
 * (movil/escritorio) y dart2js (web) devuelven valores distintos para el mismo
 * texto. Como ambas escriben el MISMO documento users/{uid}, la misma pregunta
 * quedaba guardada bajo dos claves:
 *   - el contador de errores salia inflado,
 *   - la practica de errores (leccion 98) repetia la misma pregunta,
 *   - acertarla en una plataforma no la borraba en la otra.
 *
 * QUE HACE
 *   1. Recalcula el id de cada entrada con stableQuestionId (FNV-1a de 32 bits,
 *      el mismo algoritmo que FirestoreService.stableQuestionId en Dart).
 *   2. Reescribe la entrada bajo el id nuevo y borra la clave vieja.
 *   3. Si dos claves viejas colapsan en el mismo id nuevo (el duplicado
 *      web/movil), las fusiona: suma `timesWrong` y conserva el `missedAt` mas
 *      reciente, que es el que ordena la practica de errores.
 *
 * QUE NO HACE
 *   No borra nada que no pueda reconstruir. Una entrada sin texto de pregunta o
 *   sin numero de leccion se deja exactamente como esta: es un fallo real del
 *   usuario y perderlo seria peor que dejar la clave vieja, que la app trata
 *   igual de bien (getMissedQuestions devuelve la clave tal cual).
 *
 * USO
 *   npm install
 *   export GOOGLE_APPLICATION_CREDENTIALS=/ruta/serviceAccountKey.json
 *   node fix-missed-questions.js            # dry-run, no escribe nada
 *   node fix-missed-questions.js --apply    # escribe
 *
 * La logica de decision vive en plan-missed-questions.js y esta cubierta por
 * plan-missed-questions.test.js (node --test), que comparte tabla de casos con
 * test/missed_question_id_test.dart para que Dart y JS no puedan divergir.
 */

'use strict';

const admin = require('firebase-admin');

const { planForUser } = require('./plan-missed-questions');

// Firestore limita a 500 operaciones por batch.
const BATCH_LIMIT = 400;

const apply = process.argv.includes('--apply');

async function main() {
  admin.initializeApp({ credential: admin.credential.applicationDefault() });
  const db = admin.firestore();

  const opts = { deleteSentinel: admin.firestore.FieldValue.delete() };

  console.log(
    apply
      ? '=== MODO APPLY: se van a escribir cambios ==='
      : '=== DRY-RUN: no se escribe nada. Usa --apply para ejecutar ==='
  );
  console.log('');

  const snapshot = await db.collection('users').get();
  console.log(`Usuarios encontrados: ${snapshot.size}\n`);

  let touched = 0;
  let totalRekeyed = 0;
  let totalMerged = 0;
  let totalSkipped = 0;
  let batch = db.batch();
  let batchCount = 0;

  for (const doc of snapshot.docs) {
    const data = doc.data() || {};
    const { update, notes, rekeyed, merged, skipped } = planForUser(data, opts);

    totalSkipped += skipped;

    if (Object.keys(update).length === 0) continue;

    touched++;
    totalRekeyed += rekeyed;
    totalMerged += merged;

    console.log(`${doc.id}  ${data.email || '(sin email)'}`);
    console.log(`   reindexadas: ${rekeyed}, fusionadas: ${merged}`);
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
  console.log(`Usuarios a corregir  : ${touched} de ${snapshot.size}`);
  console.log(`Preguntas reindexadas: ${totalRekeyed}`);
  console.log(`Duplicados fusionados: ${totalMerged}`);
  console.log(`Entradas intactas    : ${totalSkipped} (sin texto o sin leccion)`);
  console.log(
    apply ? '\nCambios aplicados.' : '\nDry-run: no se escribio nada.'
  );
}

main().catch((err) => {
  console.error('La migracion fallo:', err);
  process.exit(1);
});

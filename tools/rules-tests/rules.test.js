'use strict';

/**
 * Tests de firestore.rules contra el emulador.
 *
 * Ejecutar con:  npm test
 * (arranca el emulador, corre los tests y lo apaga)
 */

const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, collection, getDocs } = require('firebase/firestore');

const ALICE = 'alice-uid';
const BOB = 'bob-uid';

let testEnv;

/** Entrada de ranking valida segun isValidLeaderboardEntry(). */
function validEntry(overrides = {}) {
  return {
    displayName: 'Alice',
    totalXp: 500,
    weeklyXp: 120,
    weeklyXpWeek: '2026-08-10',
    streak: 4,
    crowns: 9,
    ...overrides,
  };
}

test.before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'apugo-test',
    firestore: {
      rules: fs.readFileSync(
        path.join(__dirname, '..', '..', 'firestore.rules'),
        'utf8'
      ),
      host: '127.0.0.1',
      // Debe coincidir con emulators.firestore.port de firebase.json.
      port: 8577,
    },
  });

  // Sembrar datos saltandose las reglas.
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users', ALICE), {
      email: 'alice@example.com',
      totalXp: 500,
      missedQuestions: { '1_123': { question: 'privado' } },
    });
    await setDoc(doc(db, 'users', BOB), {
      email: 'bob@example.com',
      totalXp: 900,
    });
    await setDoc(doc(db, 'leaderboard', BOB), validEntry({ displayName: 'Bob' }));
  });
});

test.after(async () => {
  await testEnv.cleanup();
});

test('users: el dueno lee su propio perfil', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertSucceeds(getDoc(doc(db, 'users', ALICE)));
});

test('users: NADIE puede leer el perfil de otro', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  // Este era el agujero: el ranking leia la coleccion entera, asi que las
  // reglas tenian que permitir esto.
  await assertFails(getDoc(doc(db, 'users', BOB)));
});

test('users: no se puede listar la coleccion entera', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(getDocs(collection(db, 'users')));
});

test('users: sin autenticar no se lee nada', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(db, 'users', ALICE)));
});

test('users: no se puede escribir en el perfil de otro', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(setDoc(doc(db, 'users', BOB), { totalXp: 999999 }));
});

test('users: el borrado esta prohibido incluso para el dueno', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  const { deleteDoc } = require('firebase/firestore');
  await assertFails(deleteDoc(doc(db, 'users', ALICE)));
});

test('leaderboard: cualquier autenticado puede leer el ranking', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertSucceeds(getDocs(collection(db, 'leaderboard')));
  await assertSucceeds(getDoc(doc(db, 'leaderboard', BOB)));
});

test('leaderboard: sin autenticar no se lee', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  await assertFails(getDocs(collection(db, 'leaderboard')));
});

test('leaderboard: el dueno escribe su propia entrada', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertSucceeds(setDoc(doc(db, 'leaderboard', ALICE), validEntry()));
});

test('leaderboard: no se puede escribir la entrada de otro', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(setDoc(doc(db, 'leaderboard', BOB), validEntry()));
});

test('leaderboard: se rechazan campos no previstos (p. ej. email)', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(
    setDoc(doc(db, 'leaderboard', ALICE), validEntry({ email: 'a@b.com' }))
  );
});

test('leaderboard: se rechazan valores negativos', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(
    setDoc(doc(db, 'leaderboard', ALICE), validEntry({ totalXp: -1 }))
  );
});

test('leaderboard: se rechazan tipos incorrectos', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(
    setDoc(doc(db, 'leaderboard', ALICE), validEntry({ totalXp: 'mucho' }))
  );
});

test('leaderboard: se rechaza un displayName vacio o gigante', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(
    setDoc(doc(db, 'leaderboard', ALICE), validEntry({ displayName: '' }))
  );
  await assertFails(
    setDoc(doc(db, 'leaderboard', ALICE), validEntry({ displayName: 'x'.repeat(41) }))
  );
});

test('leaderboard: se rechaza una entrada incompleta', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  const incomplete = validEntry();
  delete incomplete.crowns;
  await assertFails(setDoc(doc(db, 'leaderboard', ALICE), incomplete));
});

test('colecciones no contempladas quedan cerradas', async () => {
  const db = testEnv.authenticatedContext(ALICE).firestore();
  await assertFails(getDoc(doc(db, 'loQueSea', 'x')));
  await assertFails(setDoc(doc(db, 'loQueSea', 'x'), { a: 1 }));
});

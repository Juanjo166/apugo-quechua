import assert from 'node:assert/strict';
import { test } from 'node:test';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FirebaseIdentityVerifier } from '../src/modules/identity/infrastructure/firebase-identity-verifier.js';
import { IdentityUnavailable, InvalidIdentityToken } from '../src/modules/identity/application/ports/identity-verifier.js';

test('verificador exige checkRevoked y devuelve solo UID', async () => {
  const verifier = new FirebaseIdentityVerifier({
    verifyIdToken: async (token, revoked) => {
      assert.equal(token, 'synthetic-token');
      assert.equal(revoked, true);
      return { uid: 'verified-user', email: 'private@example.test', role: 'admin' };
    },
  });
  assert.deepEqual(await verifier.verify('synthetic-token'), { uid: 'verified-user' });
});

test('fallos de token y fallos operativos no se confunden', async () => {
  for (const code of ['auth/id-token-expired', 'auth/id-token-revoked', 'auth/user-disabled', 'auth/user-not-found', 'auth/invalid-id-token']) {
    const verifier = new FirebaseIdentityVerifier({ verifyIdToken: async () => { throw { code }; } });
    await assert.rejects(verifier.verify('synthetic'), InvalidIdentityToken);
  }
  for (const error of [
    { code: 'auth/insufficient-permission', message: 'secret' },
    { code: 'app/invalid-credential' }, { code: 'app/network-error' },
    { code: 'auth/internal-error' }, new Error('secret'),
    { code: 'auth/argument-error', message: 'Error fetching public keys for Google certs: unavailable' },
    { code: 'auth/argument-error', message: 'Error while making request: network unavailable' },
  ]) {
    const verifier = new FirebaseIdentityVerifier({ verifyIdToken: async () => { throw error; } });
    await assert.rejects(verifier.verify('synthetic'), IdentityUnavailable);
  }
});

test('timeout no libera cupo hasta terminar SDK; no acumula trabajo ilimitado', async () => {
  let finish!: (value: { uid: string }) => void;
  let calls = 0;
  const verifier = new FirebaseIdentityVerifier({ verifyIdToken: () => {
    calls++;
    return new Promise(resolve => { finish = resolve; });
  } }, 20, 1);
  await assert.rejects(verifier.verify('synthetic'), IdentityUnavailable);
  await assert.rejects(verifier.verify('synthetic'), IdentityUnavailable);
  assert.equal(calls, 1);
  finish({ uid: 'verified-user' });
  await new Promise(resolve => setImmediate(resolve));
  const retry = verifier.verify('synthetic');
  await new Promise(resolve => setImmediate(resolve));
  finish({ uid: 'verified-user' });
  assert.deepEqual(await retry, { uid: 'verified-user' });
  assert.equal(calls, 2);
});

test('rechaza token demasiado grande sin llamar al SDK y UID vacio', async () => {
  let calls = 0;
  const verifier = new FirebaseIdentityVerifier({ verifyIdToken: async () => { calls++; return { uid: '' }; } });
  await assert.rejects(verifier.verify('x'.repeat(16385)), InvalidIdentityToken);
  assert.equal(calls, 0);
  await assert.rejects(verifier.verify('synthetic'), InvalidIdentityToken);
});

test('SDK Admin real rechaza formato, algoritmo, audiencia y emisor sin credenciales reales', async () => {
  assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, undefined, 'Ejecutar sin emulador para validar el contrato real de tokens.');
  const app = initializeApp({ projectId: 'apugo-test', credential: {
    getAccessToken: async () => { throw new Error('Esta prueba no debe solicitar credenciales.'); },
  } }, 'offline-sdk-negative');
  try {
    const verifier = new FirebaseIdentityVerifier(getAuth(app));
    const jwt = (header: object, payload: object) => [header, payload].map(value => Buffer.from(JSON.stringify(value)).toString('base64url')).join('.') + '.synthetic';
    const header = { alg: 'RS256', kid: 'synthetic-key' };
    const payload = { aud: 'apugo-test', iss: 'https://securetoken.google.com/apugo-test', sub: 'synthetic-user', exp: Math.floor(Date.now() / 1000) + 3600 };
    for (const token of [
      'not-a-jwt',
      jwt({ alg: 'none' }, payload),
      jwt(header, { ...payload, aud: 'other-project' }),
      jwt(header, { ...payload, iss: 'https://untrusted.example' }),
    ]) await assert.rejects(verifier.verify(token), InvalidIdentityToken);
  } finally {
    await deleteApp(app);
  }
});

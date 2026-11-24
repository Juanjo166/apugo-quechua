'use strict';

const assert = require('node:assert/strict');

const api = 'http://127.0.0.1:3002/api/v1';
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-api-key';
const origin = 'http://127.0.0.1:8081';
let stage = 'configuracion';

async function login(email, password) {
  const response = await fetch(auth, {
    method: 'POST', redirect: 'error', signal: AbortSignal.timeout(5000),
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
  });
  assert.equal(response.status, 200);
  const { idToken } = await response.json();
  assert.ok(idToken);
  return idToken;
}

async function call(token, path, method = 'GET', body, status = 200) {
  const response = await fetch(api + path, {
    method, body, redirect: 'error', signal: AbortSignal.timeout(5000),
    headers: { Authorization: `Bearer ${token}`, Origin: origin,
      ...(body && { 'Content-Type': 'application/json' }) },
  });
  assert.equal(response.status, status);
  assert.equal(response.headers.get('access-control-allow-origin'), origin);
  return response;
}

async function ownXp(token, period) {
  const response = await call(token, '/leaderboard?period=' + period);
  const own = (await response.json()).data.entries.filter(row => row.isMe);
  assert.equal(own.length, 1);
  return BigInt(own[0].xp);
}

async function main() {
  assert.equal(process.env.CONFIRM_FLUTTER_REWARDS_TRIAL, 'demo-apugo');
  const password = process.env.REWARDS_TRIAL_PASSWORD;
  assert.ok(password && password.length >= 8 && password.length <= 64);
  stage = 'sesiones sinteticas y bootstrap';
  const owner = await login('trial-owner@apugo.invalid', password);
  const peer = await login('trial-peer@apugo.invalid', password);
  for (const token of [owner, peer]) {
    await (await call(token, '/auth/bootstrap', 'POST')).body.cancel();
  }
  stage = 'ranking inicial';
  const before = await ownXp(owner, 'all');
  const weeklyBefore = await ownXp(owner, 'weekly');
  const peerBefore = await ownXp(peer, 'all');
  stage = 'inicio de intento y aislamiento';
  const started = await call(owner, '/lessons/1/attempts', 'POST', undefined, 201);
  const { attemptId } = (await started.json()).data;
  assert.match(attemptId, /^[0-9a-f-]{36}$/i);
  const path = `/lesson-attempts/${attemptId}/complete`;
  const body = JSON.stringify({ answers: [
    { exerciseId: 'item-1', optionId: 'a' },
    { exerciseId: 'item-2', optionId: 'b' },
    { exerciseId: 'item-3', optionId: 'c' },
  ] });
  await (await call(peer, path, 'POST', body, 404)).body.cancel();
  stage = 'confirmacion sin leer el recibo y reenvio';
  // Simulate a client that never consumes the first committed receipt.
  await (await call(owner, path, 'POST', body)).body.cancel();
  const committed = await ownXp(owner, 'all');
  const replay = (await (await call(owner, path, 'POST', body)).json()).data;
  assert.equal(replay.attemptId, attemptId);
  assert.ok(replay.xpEarned > 0);
  assert.equal(committed - before, BigInt(replay.xpEarned));
  stage = 'conciliacion de ambos rankings';
  assert.equal(await ownXp(owner, 'all'), committed);
  assert.equal(await ownXp(owner, 'weekly') - weeklyBefore, BigInt(replay.xpEarned));
  assert.equal(await ownXp(peer, 'all'), peerBefore);
  console.info('Reenvio con XP unico, aislamiento y ranking general/semanal verificados.');
}

main().catch(() => {
  console.error(`Fallo el ensayo local en: ${stage}. No se imprimen tokens ni credenciales.`);
  process.exitCode = 1;
});

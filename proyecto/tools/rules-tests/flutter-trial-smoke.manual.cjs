'use strict';

const assert = require('node:assert/strict');
const { execFile } = require('node:child_process');
const { createRequire } = require('node:module');
const { resolve } = require('node:path');
const { promisify } = require('node:util');
const { deleteApp, initializeApp } = require('firebase/app');
const { connectAuthEmulator, getAuth, signInWithEmailAndPassword, signOut } = require('firebase/auth');
const { Pool } = createRequire(require.resolve('../../backend/package.json'))('pg');
let stage = 'configuracion';

async function main() {
  if (process.env.FIREBASE_CONFIG) {
    assert.equal(JSON.parse(process.env.FIREBASE_CONFIG).projectId, 'demo-apugo');
    // emulators:exec inyecta esta configuracion; la semilla usa opciones explicitas.
    delete process.env.FIREBASE_CONFIG;
  }
  const { loadRewardsTrialSeedConfig } = await import('../../backend/dist/infrastructure/rewards-trial-seed-config.js');
  const config = loadRewardsTrialSeedConfig(process.env);
  const seed = () => promisify(execFile)(process.execPath, ['test/flutter-rewards-trial-seed.manual.mjs'], {
    cwd: resolve(__dirname, '../../backend'), timeout: 20_000,
  });
  stage = 'semilla';
  await seed();
  process.chdir(resolve(__dirname, '../../backend'));
  const { loadConfig } = await import('../../backend/dist/infrastructure/config.js');
  const { createApp } = await import('../../backend/dist/app.js');
  const sql = new Pool({ connectionString: config.databaseUrl, max: 1 });
  const client = initializeApp({ apiKey: 'demo-api-key', projectId: 'demo-apugo' });
  const auth = getAuth(client);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  let api;
  try {
    stage = 'arranque NestJS';
    api = await createApp(loadConfig(process.env));
    await api.listen(3002, '127.0.0.1');
    for (const [uid, email] of Object.entries({ 'synthetic-flutter-owner': 'trial-owner@apugo.invalid',
      'synthetic-flutter-peer': 'trial-peer@apugo.invalid' })) {
      stage = 'autenticacion demo';
      const { user } = await signInWithEmailAndPassword(auth, email, config.password);
      assert.equal(user.uid, uid);
      const token = await user.getIdToken();
      const call = async (path, method) => {
        const res = await fetch(`http://127.0.0.1:3002/api/v1${path}`, { method, redirect: 'error',
          signal: AbortSignal.timeout(5000), headers: { Authorization: `Bearer ${token}`, Origin: 'http://127.0.0.1:8081' } });
        assert.equal(res.status, 200);
        assert.equal(res.headers.get('access-control-allow-origin'), 'http://127.0.0.1:8081');
        return (await res.json()).data;
      };
      stage = 'bootstrap y ranking';
      await call('/auth/bootstrap', 'POST');
      const ranking = await call('/leaderboard?period=all', 'GET');
      assert.equal(ranking.entries.filter(row => row.isMe).length, 1);
      await signOut(auth);
    }
    // Se modifica unicamente el estado sintetico para probar que resembrar no lo resetea.
    stage = 'reejecucion de semilla';
    await sql.query(`UPDATE lesson_completion_accounts SET total_xp=total_xp+7
      WHERE user_id=(SELECT id FROM app_users WHERE firebase_uid='synthetic-flutter-owner')`);
    const read = () => sql.query(`SELECT user_id,total_xp,weekly_xp,source_updated_at
      FROM lesson_completion_accounts ORDER BY user_id`).then(result => result.rows);
    const before = await read();
    await seed();
    assert.deepEqual(await read(), before);
    console.info('Auth Emulator, bootstrap, CORS, ranking y reejecucion verificados; sin Firestore.');
  } finally {
    await api?.close();
    await Promise.all([deleteApp(client), sql.end()]);
  }
}

main().catch(() => {
  console.error(`Fallo el smoke local en ${stage}. No se imprimen tokens ni credenciales.`);
  process.exitCode = 1;
});

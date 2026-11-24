import { randomBytes, randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { setTimeout as wait } from 'node:timers/promises';
import { cert, deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';
import { PostgresAccountRepository } from '../dist/modules/identity/infrastructure/postgres-account.repository.js';

class SafeFailure extends Error {}

function requireCondition(condition, message) {
  if (!condition) throw new SafeFailure(message);
}

function isTestProject(id) {
  return /^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(id ?? '') && id !== 'apugo-a6a3e';
}

async function signIn({ auth, uid, projectId, apiKey, email, password }) {
  const url = new URL('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword');
  url.searchParams.set('key', apiKey);
  const login = await fetch(url, { method: 'POST', redirect: 'error',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
    signal: AbortSignal.timeout(15000) });
  requireCondition(login.ok, 'No se pudo autenticar el usuario sintetico; revisa Email/Password y la API key.');
  const { idToken } = await login.json();
  const verified = await auth.verifyIdToken(idToken, true);
  requireCondition(verified.uid === uid && verified.aud === projectId,
    'El token emitido no corresponde al usuario/proyecto esperado.');
  return { idToken, authTime: verified.auth_time, expiresAt: verified.exp };
}

async function run() {
  const args = process.argv.slice(2);
  const expirationOnly = args.length === 1 && args[0] === '--expiration';
  const foreignOnly = args.length === 1 && args[0] === '--foreign-project';
  requireCondition(args.length === 0 || expirationOnly || foreignOnly,
    'Opcion no valida. Usa --expiration o --foreign-project.');
  const env = process.env;
  const projectId = env.FIREBASE_TEST_PROJECT_ID;
  requireCondition(isTestProject(projectId) && env.FIREBASE_PROJECT_ID === projectId &&
    env.CONFIRM_FIREBASE_TEST_PROJECT === projectId && !env.FIREBASE_AUTH_EMULATOR_HOST,
  'Indica y confirma un proyecto Firebase exclusivo de pruebas, sin emulador.');
  requireCondition(env.GOOGLE_APPLICATION_CREDENTIALS && env.FIREBASE_TEST_WEB_API_KEY &&
    env.TEST_DATABASE_URL, 'Faltan credencial Admin, API key de pruebas o URL SQL local.');
  const foreignProjectId = env.FIREBASE_FOREIGN_TEST_PROJECT_ID;
  let foreignCredential;
  if (foreignOnly) {
    requireCondition(isTestProject(foreignProjectId) && foreignProjectId !== projectId &&
      env.CONFIRM_FIREBASE_FOREIGN_TEST_PROJECT === foreignProjectId,
    'Indica y confirma un segundo proyecto Firebase de pruebas, distinto del primero y de produccion.');
    requireCondition(env.FIREBASE_FOREIGN_TEST_ADMIN_FILE && env.FIREBASE_FOREIGN_TEST_WEB_API_KEY,
      'Faltan el JSON Admin y la API key Web del segundo proyecto de pruebas.');
    foreignCredential = JSON.parse(await readFile(env.FIREBASE_FOREIGN_TEST_ADMIN_FILE, 'utf8'));
    requireCondition(foreignCredential?.type === 'service_account' && foreignCredential.project_id === foreignProjectId,
      'El JSON Admin secundario no pertenece al segundo proyecto de pruebas.');
  }
  const credential = JSON.parse(await readFile(env.GOOGLE_APPLICATION_CREDENTIALS, 'utf8'));
  requireCondition(credential.type === 'service_account' && credential.project_id === projectId,
    'La cuenta de servicio debe pertenecer al proyecto Firebase de pruebas.');
  const databaseUrl = new URL(env.TEST_DATABASE_URL);
  requireCondition(['postgresql:', 'postgres:'].includes(databaseUrl.protocol) &&
    ['localhost', '127.0.0.1'].includes(databaseUrl.hostname) && !databaseUrl.search,
  'Usa una base PostgreSQL desechable en loopback, sin opciones en la URL.');

  const suffix = randomUUID().replaceAll('-', '');
  const schema = `apugo_v04_${suffix}`;
  const admin = new Pool({ connectionString: databaseUrl.href, max: 1, connectionTimeoutMillis: 3000 });
  let pool, app, firebase, auth, user, schemaCreated;
  let foreignFirebase, foreignAuth, foreignUser;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    schemaCreated = true;
    pool = new Pool({ connectionString: databaseUrl.href, options: `-c search_path=${schema}`, max: 3 });
    await migrate(pool);
    app = await createApp({ port: 3000, databaseUrl: databaseUrl.href, firebaseProjectId: projectId,
      allowedOrigins: [] }, { isReady: async () => true }, { accounts: new PostgresAccountRepository(pool) });
    await app.listen(0, '127.0.0.1');
    const base = `http://127.0.0.1:${app.getHttpServer().address().port}`;
    firebase = initializeApp({ projectId, credential: cert(credential) }, 'firebase-v04-setup');
    auth = getAuth(firebase);
    const email = `v04-${suffix}@example.com`;
    const password = randomBytes(24).toString('base64url');
    user = await auth.createUser({ email, password });
    const signInPrimary = () => signIn({
      auth, uid: user.uid, projectId, apiKey: env.FIREBASE_TEST_WEB_API_KEY, email, password,
    });
    const { idToken, expiresAt } = await signInPrimary();
    async function call(label, path, method, token, status) {
      const response = await fetch(base + path, { method, redirect: 'error',
        headers: token ? { Authorization: `Bearer ${token}` } : {},
        signal: AbortSignal.timeout(10000) });
      requireCondition(response.status === status, `${label}: esperado ${status}, recibido ${response.status}.`);
      const body = await response.json();
      requireCondition(response.headers.get('cache-control') === 'no-store', `${label}: falta no-store.`);
      if (status === 401) {
        requireCondition(body.error?.code === (token ? 'invalid_token' : 'missing_token') &&
          body.error.requestId && body.error.requestId === response.headers.get('x-request-id'),
        `${label}: error o correlacion inesperados.`);
      }
      console.log(`${label}: ${status}`);
      return body;
    }
    if (foreignOnly) {
      await call('Bootstrap del proyecto autorizado', '/api/v1/auth/bootstrap', 'POST', idToken, 200);
      await call('Perfil del proyecto autorizado', '/api/v1/me', 'GET', idToken, 200);
      foreignFirebase = initializeApp({ projectId: foreignProjectId, credential: cert(foreignCredential) }, 'firebase-v04-foreign');
      foreignAuth = getAuth(foreignFirebase);
      const foreignEmail = `v04-foreign-${suffix}@example.com`;
      const foreignPassword = randomBytes(24).toString('base64url');
      foreignUser = await foreignAuth.createUser({ email: foreignEmail, password: foreignPassword });
      const { idToken: foreignToken } = await signIn({
        auth: foreignAuth, uid: foreignUser.uid, projectId: foreignProjectId,
        apiKey: env.FIREBASE_FOREIGN_TEST_WEB_API_KEY, email: foreignEmail, password: foreignPassword,
      });
      console.log('Firebase Admin confirma que el token es valido en el segundo proyecto.');
      await call('Token de otro proyecto en bootstrap', '/api/v1/auth/bootstrap', 'POST', foreignToken, 401);
      await call('Token de otro proyecto en me', '/api/v1/me', 'GET', foreignToken, 401);
      const { rows: [result] } = await pool.query('SELECT count(*)::int AS total FROM app_users');
      requireCondition(result?.total === 1, 'La solicitud rechazada altero la cantidad de cuentas SQL.');
      console.log('PostgreSQL conserva solo la cuenta autorizada.');
      return;
    }
    if (expirationOnly) {
      await call('Bootstrap antes de caducar', '/api/v1/auth/bootstrap', 'POST', idToken, 200);
      await call('Token vigente', '/api/v1/me', 'GET', idToken, 200);
      // Esperar al exp firmado por Firebase, sin alterar el token ni el reloj.
      const deadline = expiresAt * 1000 + 2000;
      const remaining = deadline - Date.now();
      requireCondition(Number.isInteger(expiresAt) && remaining > 0 && remaining <= 65 * 60000,
        'Caducidad inesperada. Comprueba la hora de Windows y repite.');
      console.log(`Esperando la caducidad real: aproximadamente ${Math.ceil(remaining / 60000)} min.`);
      const cancel = new AbortController();
      const stop = () => cancel.abort();
      process.once('SIGINT', stop);
      try {
        while (Date.now() < deadline) {
          await wait(Math.min(30000, deadline - Date.now()), undefined, { signal: cancel.signal });
        }
      } catch (error) {
        if (cancel.signal.aborted) throw new SafeFailure('Prueba de caducidad cancelada.');
        throw error;
      } finally {
        process.off('SIGINT', stop);
      }
      let expired = false;
      try {
        await auth.verifyIdToken(idToken);
      } catch (error) {
        expired = error?.code === 'auth/id-token-expired';
      }
      requireCondition(expired, 'Firebase Admin no confirmo la caducidad del token.');
      console.log('Firebase Admin confirma la caducidad.');
      await call('Token expirado', '/api/v1/me', 'GET', idToken, 401);
      return;
    }
    await call('Ausente', '/api/v1/me', 'GET', null, 401);
    const [header, payload, signature] = idToken.split('.');
    const altered = `${header}.${payload}.${signature[0] === 'A' ? 'B' : 'A'}${signature.slice(1)}`;
    await call('Firma alterada', '/api/v1/auth/bootstrap', 'POST', altered, 401);
    const first = await call('Bootstrap real', '/api/v1/auth/bootstrap', 'POST', idToken, 200);
    const me = await call('Perfil propio', '/api/v1/me', 'GET', idToken, 200);
    requireCondition(first.data?.id && me.data?.id === first.data.id && me.data.role === 'student',
      'El perfil SQL no coincide.');
    await auth.updateUser(user.uid, { disabled: true });
    await call('Cuenta deshabilitada', '/api/v1/me', 'GET', idToken, 401);
    await auth.updateUser(user.uid, { disabled: false });
    const { idToken: freshToken, authTime } = await signInPrimary();
    await call('Sesion nueva antes de revocar', '/api/v1/me', 'GET', freshToken, 200);
    // Firebase Admin compara auth_time < tokensValidAfterTime en segundos UTC.
    const untilNextSecond = (authTime + 1) * 1000 - Date.now();
    requireCondition(Number.isInteger(authTime) && untilNextSecond <= 15000,
      'El reloj local no coincide con Firebase. Sincroniza la hora de Windows y repite.');
    if (untilNextSecond >= 0) await wait(untilNextSecond + 100);
    await auth.revokeRefreshTokens(user.uid);
    const deadline = performance.now() + 10000;
    let revocationVisible = false;
    do {
      const account = await auth.getUser(user.uid);
      revocationVisible = Date.parse(account.tokensValidAfterTime ?? '') > authTime * 1000;
      if (!revocationVisible) await wait(500);
    } while (!revocationVisible && performance.now() < deadline);
    requireCondition(revocationVisible,
      'Firebase no confirmo una marca de revocacion posterior al inicio de sesion.');
    let sdkRejected = false;
    try {
      await auth.verifyIdToken(freshToken, true);
    } catch (error) {
      sdkRejected = error?.code === 'auth/id-token-revoked';
    }
    requireCondition(sdkRejected, 'Firebase Admin no confirmo el rechazo por revocacion.');
    console.log('Firebase Admin confirma la revocacion.');
    await call('Token revocado', '/api/v1/me', 'GET', freshToken, 401);
  } finally {
    const cleanup = [
      () => app?.close(),
      () => foreignUser && foreignAuth.deleteUser(foreignUser.uid),
      () => user && auth.deleteUser(user.uid),
      () => pool?.end(),
      () => schemaCreated && admin.query(`DROP SCHEMA "${schema}" CASCADE`),
      () => admin.end(),
      () => firebase && deleteApp(firebase),
      () => foreignFirebase && deleteApp(foreignFirebase),
    ];
    let failed = false;
    for (const operation of cleanup) {
      try { await operation(); } catch { failed = true; }
    }
    requireCondition(!failed, 'Limpieza incompleta: revisa usuarios y esquemas sinteticos de V04.');
  }
}

// Nunca imprimir excepciones de SDK/HTTP ni valores de configuracion.
run().catch(error => {
  console.error(error instanceof SafeFailure ? error.message :
    'V04 fallo. Revisa credenciales, conectividad y permisos sin compartir datos privados.');
  process.exitCode = 1;
});

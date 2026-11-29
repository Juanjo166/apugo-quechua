import { strict as assert } from 'node:assert';
import { test } from 'node:test';
import { loadConfig } from '../src/infrastructure/config.js';

const valid = {
  FIREBASE_PROJECT_ID: 'apugo-test',
  DATABASE_URL: 'postgresql://user:example@localhost:5432/apugo',
  CORS_ALLOWED_ORIGINS: 'http://localhost:8080',
};

test('configuracion valida y origenes explicitos', () => {
  assert.equal(loadConfig(valid).port, 3000);
  assert.deepEqual(loadConfig(valid).allowedOrigins, ['http://localhost:8080']);
});

test('Swagger UI es opt-in y solo arranca en desarrollo o pruebas', () => {
  assert.equal(loadConfig(valid).swaggerUi, undefined);
  assert.equal(loadConfig({ ...valid, APUGO_SWAGGER_UI: '0' }).swaggerUi, undefined);
  assert.equal(loadConfig({ ...valid, NODE_ENV: 'development', APUGO_SWAGGER_UI: '1' }).swaggerUi, true);
  assert.equal(loadConfig({ ...valid, NODE_ENV: 'test', APUGO_SWAGGER_UI: '1' }).swaggerUi, true);
  assert.throws(() => loadConfig({ ...valid, APUGO_SWAGGER_UI: '1' }), /APUGO_SWAGGER_UI/);
  assert.throws(() => loadConfig({ ...valid, CORS_ALLOWED_ORIGINS: 'https://app.example',
    NODE_ENV: 'production', APUGO_SWAGGER_UI: '1' }), /APUGO_SWAGGER_UI/);
});

test('rechaza puertos, URL SQL y origenes invalidos sin filtrar secretos', () => {
  for (const PORT of ['0', '65536', '3000x', '1.5']) {
    assert.throws(() => loadConfig({ ...valid, PORT }), /PORT/);
  }
  for (const DATABASE_URL of [undefined, 'https://secret.example/db', 'postgresql://localhost/']) {
    assert.throws(() => loadConfig({ ...valid, DATABASE_URL }), /DATABASE_URL/);
  }
  for (const CORS_ALLOWED_ORIGINS of ['', '*', 'http://localhost:8080/path']) {
    assert.throws(() => loadConfig({ ...valid, CORS_ALLOWED_ORIGINS }), /CORS_ALLOWED_ORIGINS/);
  }
});

test('produccion exige origen HTTPS y rechaza emulador Firebase', () => {
  assert.throws(() => loadConfig({ ...valid, NODE_ENV: 'production' }));
  assert.throws(() => loadConfig({
    ...valid, CORS_ALLOWED_ORIGINS: 'https://app.example',
    NODE_ENV: 'production', FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099',
  }));
});

test('proyecto Firebase es obligatorio y el emulador exige entorno local explicito', () => {
  for (const FIREBASE_PROJECT_ID of [undefined, '', 'https://firebase.example', '*']) {
    assert.throws(() => loadConfig({ ...valid, FIREBASE_PROJECT_ID }), /FIREBASE_PROJECT_ID/);
  }
  assert.throws(() => loadConfig({ ...valid, FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' }));
  assert.equal(loadConfig({ ...valid, NODE_ENV: 'test', FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' }).firebaseProjectId, 'apugo-test');
});

test('el ensayo de lecciones esta desactivado por defecto y exige un laboratorio local', () => {
  assert.equal(loadConfig(valid).lessonCompletionTrial, false);
  const trial = { ...valid, NODE_ENV: 'test', LESSON_COMPLETION_TRIAL: 'local-synthetic', FIREBASE_PROJECT_ID: 'demo-apugo',
    FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099', DATABASE_URL: 'postgresql://user:example@127.0.0.1:5432/apugo_lesson_trial_test' };
  assert.equal(loadConfig(trial).lessonCompletionTrial, true);
  for (const overrides of [{ NODE_ENV: 'production' }, { LESSON_COMPLETION_TRIAL: 'true' }, { FIREBASE_PROJECT_ID: 'apugo-test' },
    { FIREBASE_AUTH_EMULATOR_HOST: undefined }, { FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:65536' },
    { FIREBASE_AUTH_EMULATOR_HOST: 'example.com:9099' }, { DATABASE_URL: valid.DATABASE_URL },
    { DATABASE_URL: trial.DATABASE_URL.replace('127.0.0.1', 'example.com') }, { DATABASE_URL: trial.DATABASE_URL + '?host=example.com' }]) {
    assert.throws(() => loadConfig({ ...trial, ...overrides }));
  }
});

test('el despliegue habilita el registro informado, el modulo docente y TLS', () => {
  const production = { ...valid, NODE_ENV: 'production', CORS_ALLOWED_ORIGINS: 'https://apugo.example' };
  const config = loadConfig({ ...production, LESSON_COMPLETION: 'reported', TEACHING_PILOT: 'production' });
  assert.equal(config.production, true);
  assert.equal(config.lessonCompletionReported, true);
  assert.equal(config.teachingPilot, true);
  assert.equal(config.teachingPilotSynthetic, false);
  assert.throws(() => loadConfig({ ...valid, LESSON_COMPLETION: 'reported' }), /LESSON_COMPLETION/);
  // El E2E Web corre con NODE_ENV=test y el mismo modo que produccion.
  assert.equal(loadConfig({ ...valid, NODE_ENV: 'test', LESSON_COMPLETION: 'reported' }).lessonCompletionReported, true);
  assert.throws(() => loadConfig({ ...production, LESSON_COMPLETION: 'trusted' }), /LESSON_COMPLETION/);
  assert.throws(() => loadConfig({ ...valid, NODE_ENV: 'development', TEACHING_PILOT: 'production' }), /TEACHING_PILOT/);
  const ca = '-----BEGIN CERTIFICATE-----\nMIIB\n-----END CERTIFICATE-----\n';
  assert.equal(loadConfig({ ...production, DATABASE_SSL_CA_BASE64: Buffer.from(ca).toString('base64') }).databaseSslCa, ca);
  assert.throws(() => loadConfig({ ...production, DATABASE_SSL_CA_BASE64: Buffer.from('nada').toString('base64') }),
    /DATABASE_SSL_CA_BASE64/);
});

test('la cuenta de servicio debe pertenecer al proyecto autorizado', () => {
  const account = (projectId: string) => Buffer.from(JSON.stringify({ project_id: projectId,
    client_email: 'verifier@apugo-test.iam.gserviceaccount.com',
    private_key: '-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----\n' })).toString('base64');
  const config = loadConfig({ ...valid, FIREBASE_SERVICE_ACCOUNT_BASE64: account('apugo-test') });
  assert.equal(config.firebaseServiceAccount?.clientEmail, 'verifier@apugo-test.iam.gserviceaccount.com');
  assert.throws(() => loadConfig({ ...valid, FIREBASE_SERVICE_ACCOUNT_BASE64: account('otro-proyecto') }),
    /FIREBASE_SERVICE_ACCOUNT_BASE64/);
  assert.throws(() => loadConfig({ ...valid, FIREBASE_SERVICE_ACCOUNT_BASE64: Buffer.from('{').toString('base64') }),
    /FIREBASE_SERVICE_ACCOUNT_BASE64/);
});

test('REDIS_URL es opcional y solo admite redis:// o rediss://', () => {
  assert.equal(loadConfig(valid).redisUrl, undefined);
  assert.equal(loadConfig({ ...valid, REDIS_URL: '' }).redisUrl, undefined);
  assert.equal(loadConfig({ ...valid, REDIS_URL: 'redis://default:x@redis.railway.internal:6379' }).redisUrl,
    'redis://default:x@redis.railway.internal:6379');
  assert.equal(loadConfig({ ...valid, REDIS_URL: 'rediss://cache.example:6380' }).redisUrl, 'rediss://cache.example:6380');
  for (const REDIS_URL of ['http://cache.example', 'redis://', 'no-es-url']) {
    assert.throws(() => loadConfig({ ...valid, REDIS_URL }), /REDIS_URL/);
  }
});

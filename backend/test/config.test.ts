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

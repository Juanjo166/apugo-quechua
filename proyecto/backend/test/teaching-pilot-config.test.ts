import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadConfig } from '../src/infrastructure/config.js';

test('piloto docente exige configuracion sintetica y separada', () => {
  const env = {
    NODE_ENV: 'test', TEACHING_PILOT: 'local-synthetic', PORT: '3002',
    FIREBASE_PROJECT_ID: 'demo-apugo-teaching', FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099',
    DATABASE_URL: 'postgresql://apugo:local-only@127.0.0.1:55446/apugo_teaching_pilot_test',
    CORS_ALLOWED_ORIGINS: 'http://127.0.0.1:8081',
  };
  assert.equal(loadConfig(env).teachingPilot, true);
  assert.equal(loadConfig({ ...env, TEACHING_PILOT: undefined }).teachingPilot, undefined);
  for (const change of [{ NODE_ENV: 'production' }, { TEACHING_PILOT: 'true' }, { PORT: '3000' },
    { FIREBASE_PROJECT_ID: 'apugo-pruebas' }, { FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' },
    { DATABASE_URL: env.DATABASE_URL + '?options=invalid' }, { DATABASE_URL: env.DATABASE_URL.replace('127.0.0.1', 'example.invalid') },
    { DATABASE_URL: env.DATABASE_URL.replace('apugo_teaching_pilot_test', 'other') },
    { GOOGLE_APPLICATION_CREDENTIALS: 'admin.json' }, { FIREBASE_CONFIG: '{}' },
    { CORS_ALLOWED_ORIGINS: env.CORS_ALLOWED_ORIGINS + ',http://localhost:8081' }]) {
    assert.throws(() => loadConfig({ ...env, ...change }));
  }
});

test('TEACHING_PILOT=local-integrated convive con el resto del backend local', () => {
  const env = {
    NODE_ENV: 'development', TEACHING_PILOT: 'local-integrated', PORT: '3000',
    FIREBASE_PROJECT_ID: 'apugo-a6a3e',
    DATABASE_URL: 'postgresql://apugo:apugo-local-only@127.0.0.1:5433/apugo',
    CORS_ALLOWED_ORIGINS: 'http://localhost:8080',
  };
  const config = loadConfig(env);
  assert.equal(config.teachingPilot, true);
  assert.equal(config.teachingPilotSynthetic, false);
  for (const change of [{ FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099' },
    { LESSON_COMPLETION_TRIAL: 'local-synthetic' }, { NODE_ENV: 'production' }]) {
    assert.throws(() => loadConfig({ ...env, ...change }));
  }
});

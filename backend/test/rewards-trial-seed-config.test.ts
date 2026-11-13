import assert from 'node:assert/strict';
import { test } from 'node:test';
import { loadRewardsTrialSeedConfig } from '../src/infrastructure/rewards-trial-seed-config.js';

test('semilla Flutter exige confirmacion, emulador fijo y base descartable sin credenciales externas', () => {
  const valid = { NODE_ENV: 'test', LESSON_COMPLETION_TRIAL: 'local-synthetic', PORT: '3002',
    CONFIRM_FLUTTER_REWARDS_TRIAL: 'demo-apugo', FIREBASE_PROJECT_ID: 'demo-apugo', FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099',
    CORS_ALLOWED_ORIGINS: 'http://127.0.0.1:8081', DATABASE_URL: 'postgresql://test:test@127.0.0.1:55446/apugo_lesson_trial_test',
    REWARDS_TRIAL_PASSWORD: 'synthetic-password' };
  assert.equal(loadRewardsTrialSeedConfig(valid).firebaseProjectId, 'demo-apugo');
  for (const overrides of [{ CONFIRM_FLUTTER_REWARDS_TRIAL: undefined }, { PORT: '3003' }, { NODE_ENV: 'production' },
    { FIREBASE_PROJECT_ID: 'apugo-pruebas' }, { DATABASE_URL: valid.DATABASE_URL.replace('127.0.0.1', 'example.invalid') },
    { FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9199' }, { CORS_ALLOWED_ORIGINS: 'http://localhost:8081' },
    { GOOGLE_APPLICATION_CREDENTIALS: 'service.json' }, { FIREBASE_CONFIG: '{}' }, { REWARDS_TRIAL_PASSWORD: '' }]) {
    assert.throws(() => loadRewardsTrialSeedConfig({ ...valid, ...overrides }));
  }
});

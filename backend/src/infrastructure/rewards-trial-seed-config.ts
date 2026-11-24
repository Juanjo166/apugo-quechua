import { loadConfig } from './config.js';

export function loadRewardsTrialSeedConfig(env: NodeJS.ProcessEnv) {
  const config = loadConfig(env);
  const password = env.REWARDS_TRIAL_PASSWORD;
  if (env.CONFIRM_FLUTTER_REWARDS_TRIAL !== 'demo-apugo' || !config.lessonCompletionTrial ||
    config.port !== 3002 || env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099' ||
    config.allowedOrigins.length !== 1 || config.allowedOrigins[0] !== 'http://127.0.0.1:8081' ||
    env.GOOGLE_APPLICATION_CREDENTIALS || env.FIREBASE_CONFIG ||
    !password || password.length < 8 || password.length > 64) {
    throw new Error('Configuracion no valida para sembrar el laboratorio local.');
  }
  return { databaseUrl: config.databaseUrl, firebaseProjectId: config.firebaseProjectId, password };
}

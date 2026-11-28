export interface AppConfig {
  port: number;
  databaseUrl: string;
  allowedOrigins: string[];
  firebaseProjectId: string;
  lessonCompletionTrial?: boolean;
  teachingPilot?: boolean;
  swaggerUi?: boolean;
  teachingPilotSynthetic?: boolean;
}

export const APP_CONFIG = Symbol('APP_CONFIG');

export function loadConfig(env: NodeJS.ProcessEnv): AppConfig {
  const rawPort = env.PORT ?? '3000';
  if (!/^\d+$/.test(rawPort) || Number(rawPort) < 1 || Number(rawPort) > 65535) {
    throw new Error('PORT debe ser un entero entre 1 y 65535.');
  }
  const databaseUrl = env.DATABASE_URL;
  try {
    const url = new URL(databaseUrl ?? '');
    if (!['postgres:', 'postgresql:'].includes(url.protocol) || !url.hostname || !url.pathname.slice(1)) {
      throw new Error();
    }
  } catch {
    throw new Error('DATABASE_URL debe identificar una base PostgreSQL.');
  }
  const allowedOrigins = (env.CORS_ALLOWED_ORIGINS ?? '').split(',').map(s => s.trim()).filter(Boolean);
  if (allowedOrigins.length === 0) {
    throw new Error('CORS_ALLOWED_ORIGINS debe contener origenes explicitos.');
  }
  for (const origin of allowedOrigins) {
    try {
      const url = new URL(origin);
      if (!['http:', 'https:'].includes(url.protocol) || url.origin !== origin || url.username || url.password) {
        throw new Error();
      }
      if (env.NODE_ENV === 'production' && url.protocol !== 'https:') throw new Error();
    } catch {
      throw new Error('CORS_ALLOWED_ORIGINS contiene un origen invalido.');
    }
  }
  if (!['development', 'test'].includes(env.NODE_ENV ?? '') && env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('No se permite el emulador Firebase en produccion.');
  }
  const firebaseProjectId = env.FIREBASE_PROJECT_ID;
  if (!firebaseProjectId || !/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(firebaseProjectId)) {
    throw new Error('FIREBASE_PROJECT_ID debe identificar el proyecto autorizado.');
  }
  const trial = env.LESSON_COMPLETION_TRIAL;
  if (trial !== undefined) {
    const url = new URL(databaseUrl!);
    const emulator = /^127\.0\.0\.1:(\d{1,5})$/.exec(env.FIREBASE_AUTH_EMULATOR_HOST ?? '');
    if (trial !== 'local-synthetic' || !['test', 'development'].includes(env.NODE_ENV ?? '') ||
      firebaseProjectId !== 'demo-apugo' || emulator?.[0] !== env.FIREBASE_AUTH_EMULATOR_HOST || !emulator ||
      Number(emulator[1]) < 1 || Number(emulator[1]) > 65535 || url.hostname !== '127.0.0.1' || !url.port ||
      url.pathname !== '/apugo_lesson_trial_test' || url.search || url.hash) {
      throw new Error('LESSON_COMPLETION_TRIAL requiere Firebase emulado y PostgreSQL dedicado en loopback.');
    }
  }
  const teaching = env.TEACHING_PILOT;
  if (teaching === 'local-synthetic') {
    const url = new URL(databaseUrl!);
    if (env.NODE_ENV !== 'test' || trial !== undefined ||
        firebaseProjectId !== 'demo-apugo-teaching' || Number(rawPort) !== 3002 ||
        env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099' ||
        env.GOOGLE_APPLICATION_CREDENTIALS || env.FIREBASE_CONFIG ||
        allowedOrigins.length !== 1 || allowedOrigins[0] !== 'http://127.0.0.1:8081' ||
        url.hostname !== '127.0.0.1' || !url.port || url.pathname !== '/apugo_teaching_pilot_test' ||
        url.search || url.hash) {
      throw new Error('TEACHING_PILOT=local-synthetic requiere Auth Emulator y PostgreSQL dedicado en loopback.');
    }
  } else if (teaching === 'local-integrated') {
    // Modulo docente conviviendo con el resto del backend local, verificando
    // tokens reales (ManagedFirebaseIdentityVerifier con teachingPilot=false).
    if (!['development', 'test'].includes(env.NODE_ENV ?? '') || trial !== undefined ||
        env.FIREBASE_AUTH_EMULATOR_HOST) {
      throw new Error('TEACHING_PILOT=local-integrated no admite el Auth Emulator ni combinarse con LESSON_COMPLETION_TRIAL.');
    }
  } else if (teaching !== undefined) {
    throw new Error('TEACHING_PILOT debe ser "local-synthetic" o "local-integrated".');
  }
  const swaggerUi = env.APUGO_SWAGGER_UI;
  if (swaggerUi !== undefined && swaggerUi !== '0' &&
      (swaggerUi !== '1' || !['development', 'test'].includes(env.NODE_ENV ?? ''))) {
    throw new Error('APUGO_SWAGGER_UI=1 solo esta disponible en development o test.');
  }
  return { port: Number(rawPort), databaseUrl: databaseUrl!, allowedOrigins, firebaseProjectId,
    lessonCompletionTrial: trial !== undefined,
    ...(teaching !== undefined ? { teachingPilot: true, teachingPilotSynthetic: teaching === 'local-synthetic' } : {}),
    ...(swaggerUi === '1' ? { swaggerUi: true } : {}) };
}

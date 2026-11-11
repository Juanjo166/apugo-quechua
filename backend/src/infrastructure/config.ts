export interface AppConfig {
  port: number;
  databaseUrl: string;
  allowedOrigins: string[];
  firebaseProjectId: string;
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
  return { port: Number(rawPort), databaseUrl: databaseUrl!, allowedOrigins, firebaseProjectId };
}

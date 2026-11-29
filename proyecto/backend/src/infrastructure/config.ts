export interface AppConfig {
  port: number;
  databaseUrl: string;
  allowedOrigins: string[];
  firebaseProjectId: string;
  lessonCompletionTrial?: boolean;
  teachingPilot?: boolean;
  swaggerUi?: boolean;
  teachingPilotSynthetic?: boolean;
  /** SDD-009: la app califica y el servidor registra XP, progreso y ranking. */
  lessonCompletionReported?: boolean;
  /** Despliegue publico: escucha en todas las interfaces. */
  production?: boolean;
  databaseSslCa?: string;
  firebaseServiceAccount?: FirebaseServiceAccount;
  /** Cache compartida opcional (Redis). Sin ella, la API usa solo PostgreSQL. */
  redisUrl?: string;
}

export interface FirebaseServiceAccount {
  readonly projectId: string;
  readonly clientEmail: string;
  readonly privateKey: string;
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
  } else if (teaching === 'production') {
    // Modulo docente publicado (Sprint 3): tokens reales y credencial explicita.
    if (env.NODE_ENV !== 'production' || trial !== undefined || env.FIREBASE_AUTH_EMULATOR_HOST) {
      throw new Error('TEACHING_PILOT=production requiere NODE_ENV=production sin emuladores ni ensayos.');
    }
  } else if (teaching === 'local-integrated') {
    // Modulo docente conviviendo con el resto del backend local, verificando
    // tokens reales (ManagedFirebaseIdentityVerifier con teachingPilot=false).
    if (!['development', 'test'].includes(env.NODE_ENV ?? '') || trial !== undefined ||
        env.FIREBASE_AUTH_EMULATOR_HOST) {
      throw new Error('TEACHING_PILOT=local-integrated no admite el Auth Emulator ni combinarse con LESSON_COMPLETION_TRIAL.');
    }
  } else if (teaching !== undefined) {
    throw new Error('TEACHING_PILOT debe ser "local-synthetic", "local-integrated" o "production".');
  }
  const production = env.NODE_ENV === 'production';
  const completion = env.LESSON_COMPLETION;
  if (completion !== undefined && (completion !== 'reported' || trial !== undefined ||
      !['production', 'development', 'test'].includes(env.NODE_ENV ?? ''))) {
    throw new Error('LESSON_COMPLETION solo admite "reported" en production, development o test, sin LESSON_COMPLETION_TRIAL.');
  }
  const databaseSslCa = decodeBase64Setting(env.DATABASE_SSL_CA_BASE64, 'DATABASE_SSL_CA_BASE64');
  if (databaseSslCa !== undefined && !databaseSslCa.includes('-----BEGIN CERTIFICATE-----')) {
    throw new Error('DATABASE_SSL_CA_BASE64 debe contener un certificado PEM.');
  }
  const firebaseServiceAccount = parseServiceAccount(env.FIREBASE_SERVICE_ACCOUNT_BASE64, firebaseProjectId);
  const redisUrl = env.REDIS_URL || undefined;
  if (redisUrl !== undefined) {
    try {
      const url = new URL(redisUrl);
      if (!['redis:', 'rediss:'].includes(url.protocol) || !url.hostname) throw new Error();
    } catch {
      throw new Error('REDIS_URL debe ser una URL redis:// o rediss://.');
    }
  }
  const swaggerUi = env.APUGO_SWAGGER_UI;
  if (swaggerUi !== undefined && swaggerUi !== '0' &&
      (swaggerUi !== '1' || !['development', 'test'].includes(env.NODE_ENV ?? ''))) {
    throw new Error('APUGO_SWAGGER_UI=1 solo esta disponible en development o test.');
  }
  return { port: Number(rawPort), databaseUrl: databaseUrl!, allowedOrigins, firebaseProjectId,
    lessonCompletionTrial: trial !== undefined,
    ...(teaching !== undefined ? { teachingPilot: true, teachingPilotSynthetic: teaching === 'local-synthetic' } : {}),
    ...(swaggerUi === '1' ? { swaggerUi: true } : {}),
    ...(completion !== undefined ? { lessonCompletionReported: true } : {}),
    ...(production ? { production: true } : {}),
    ...(databaseSslCa !== undefined ? { databaseSslCa } : {}),
    ...(firebaseServiceAccount ? { firebaseServiceAccount } : {}),
    ...(redisUrl !== undefined ? { redisUrl } : {}) };
}

function decodeBase64Setting(value: string | undefined, name: string): string | undefined {
  if (value === undefined || value === '') return undefined;
  if (!/^[A-Za-z0-9+/=\s]+$/.test(value)) throw new Error(`${name} debe estar codificada en base64.`);
  return Buffer.from(value, 'base64').toString('utf8');
}

// La cuenta de servicio solo se usa para verificar tokens (incluida su
// revocacion). Se recibe en base64 para no depender de archivos en el contenedor.
function parseServiceAccount(value: string | undefined, projectId: string): FirebaseServiceAccount | undefined {
  const json = decodeBase64Setting(value, 'FIREBASE_SERVICE_ACCOUNT_BASE64');
  if (json === undefined) return undefined;
  let parsed: unknown;
  try { parsed = JSON.parse(json); } catch { parsed = null; }
  const fields = parsed !== null && typeof parsed === 'object' ? parsed as Record<string, unknown> : {};
  const { project_id: id, client_email: clientEmail, private_key: privateKey } = fields;
  if (id !== projectId || typeof clientEmail !== 'string' || typeof privateKey !== 'string' ||
      !privateKey.includes('PRIVATE KEY')) {
    throw new Error('FIREBASE_SERVICE_ACCOUNT_BASE64 no corresponde al proyecto autorizado.');
  }
  return { projectId: id, clientEmail, privateKey };
}

import { readFile, stat } from 'node:fs/promises';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';

const projectId = 'apugo-pruebas';
const databaseUrl = 'postgresql://apugo:apugo-v04-local-only@127.0.0.1:5435/apugo';
const port = 3003;

class SetupError extends Error {}

async function start() {
  const { GOOGLE_APPLICATION_CREDENTIALS: path, FIREBASE_AUTH_EMULATOR_HOST: emulator } = process.env;
  if (!path || emulator) {
    throw new SetupError('Configura el JSON Admin de apugo-pruebas y desactiva el emulador Auth.');
  }
  const file = await stat(path).catch(() => null);
  if (!file?.isFile()) {
    throw new SetupError('GOOGLE_APPLICATION_CREDENTIALS debe apuntar al archivo JSON Admin, no a la carpeta.');
  }
  let credential;
  try {
    credential = JSON.parse(await readFile(path, 'utf8'));
  } catch {
    throw new SetupError('No se pudo leer el JSON Admin. Revisa el archivo y sus permisos.');
  }
  if (credential?.type !== 'service_account' || credential.project_id !== projectId) {
    throw new SetupError('El JSON Admin debe pertenecer exclusivamente a apugo-pruebas.');
  }

  const pool = new Pool({ connectionString: databaseUrl, connectionTimeoutMillis: 3000 });
  try {
    await migrate(pool);
  } finally {
    await pool.end();
  }

  const app = await createApp({
    port,
    databaseUrl,
    firebaseProjectId: projectId,
    allowedOrigins: ['http://127.0.0.1:8083'],
  });
  try {
    await app.listen(port, '127.0.0.1');
    console.info('NestJS listo para apugo-pruebas en http://127.0.0.1:3003.');
  } catch (error) {
    await app.close();
    throw error;
  }
}

start().catch(error => {
  console.error(error instanceof SetupError ? error.message :
    'No se pudo iniciar NestJS de pruebas. Revisa el JSON Admin, PostgreSQL 5435 y el puerto 3003.');
  process.exitCode = 1;
});

import { Pool } from 'pg';
import { migrate } from './infrastructure/migrations.js';
import { postgresSsl } from './infrastructure/postgres-ssl.js';

async function main(): Promise<void> {
  if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL requerida.');
  const pool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ...postgresSsl(process.env.DATABASE_SSL_CA_BASE64
      ? Buffer.from(process.env.DATABASE_SSL_CA_BASE64, 'base64').toString('utf8') : undefined),
    max: 1,
    connectionTimeoutMillis: 3000,
    statement_timeout: 30000,
  });
  try {
    const completed = await migrate(pool);
    console.info(`Migraciones aplicadas: ${completed.length}.`);
  } finally {
    await pool.end();
  }
}

main().catch(() => {
  console.error('No se pudieron aplicar las migraciones. Revisa conexion, permisos e integridad del historial.');
  process.exitCode = 1;
});

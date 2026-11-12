import { readFile } from 'node:fs/promises';
import { Pool } from 'pg';
import { ImportLessonProgress, LessonProgressImportRejected } from './modules/progress/application/import-lesson-progress.js';
import { InvalidLessonProgressSnapshot } from './modules/progress/application/normalize-lesson-progress.js';
import { PostgresLessonProgressImportStore } from './modules/progress/infrastructure/postgres-lesson-progress-import.store.js';

function localDatabaseUrl(): string | undefined {
  if (process.env.NODE_ENV === 'production' || process.env.CONFIRM_PROGRESS_IMPORT !== 'local-synthetic') return;
  const url = URL.parse(process.env.TEST_DATABASE_URL ?? '');
  if (url?.protocol === 'postgresql:' && ['127.0.0.1', '[::1]'].includes(url.hostname) &&
      url.port && url.pathname === '/apugo_progress_test' && !url.search && !url.hash) return url.href;
}

async function main(): Promise<void> {
  const databaseUrl = localDatabaseUrl();
  if (!databaseUrl || process.argv.length !== 3) {
    console.error('Usa un fixture JSON y confirma el destino local apugo_progress_test con CONFIRM_PROGRESS_IMPORT=local-synthetic.');
    process.exitCode = 1;
    return;
  }

  const input: unknown = JSON.parse(await readFile(process.argv[2], 'utf8'));
  const pool = new Pool({ connectionString: databaseUrl, options: '-c search_path=public',
    max: 1, connectionTimeoutMillis: 3000, statement_timeout: 10000 });
  try {
    const result = await new ImportLessonProgress(new PostgresLessonProgressImportStore(pool)).execute(input);
    console.info(JSON.stringify(result));
  } finally {
    await pool.end();
  }
}

main().catch((error: unknown) => {
  if (error instanceof InvalidLessonProgressSnapshot || error instanceof LessonProgressImportRejected) {
    console.error(error.message);
  } else {
    console.error('No se pudo importar. Revisa el fixture JSON, la base de pruebas y la migracion 003.');
  }
  process.exitCode = 1;
});

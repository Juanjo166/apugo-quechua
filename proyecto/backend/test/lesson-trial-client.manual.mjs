import { randomUUID } from 'node:crypto';
import { link, readFile, unlink, writeFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';
import { parseLessonAnswers } from '../dist/modules/lesson-completion/domain/lesson-scoring.js';

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

class TrialHttpError extends Error {
  constructor(status) {
    super(`HTTP ${status}`);
  }
}

export function createLessonTrialClient({ baseUrl, uid, token, journalPath, send = fetch }) {
  const url = URL.parse(baseUrl ?? '');
  if (url?.protocol !== 'http:' || url.hostname !== '127.0.0.1' || !url.port || url.pathname !== '/' ||
    url.username || url.password || url.search || url.hash || typeof uid !== 'string' || !uid.trim() ||
    typeof token !== 'string' || !token || !journalPath) throw new Error('Configuracion de cliente local invalida.');

  async function post(path, expectedStatus, body) {
    const response = await send(new URL(path, url), {
      method: 'POST', redirect: 'error', signal: AbortSignal.timeout(5000),
      headers: { Authorization: `Bearer ${token}`, ...(body ? { 'Content-Type': 'application/json' } : {}) },
      ...(body ? { body: JSON.stringify(body) } : {}),
    });
    if (response.status !== expectedStatus) {
      await response.body?.cancel();
      throw new TrialHttpError(response.status);
    }
    return (await response.json()).data;
  }

  return {
    start(lessonId) {
      if (!Number.isSafeInteger(lessonId) || lessonId < 1) throw new Error('Leccion invalida.');
      return post(`/api/v1/lessons/${lessonId}/attempts`, 201);
    },
    async remember(attemptId, answers) {
      if (typeof attemptId !== 'string' || uuid.exec(attemptId)?.[0] !== attemptId) throw new Error('Intento invalido.');
      const record = { version: 1, server: url.origin, uid, attemptId, answers: parseLessonAnswers(answers) };
      const temporary = `${journalPath}.${randomUUID()}.tmp`;
      try {
        await writeFile(temporary, JSON.stringify(record), { flag: 'wx', mode: 0o600, flush: true });
        // Publica el archivo completo sin sobrescribir un pendiente existente.
        await link(temporary, journalPath);
      } finally {
        await unlink(temporary).catch(error => { if (error.code !== 'ENOENT') throw error; });
      }
    },
    async resume() {
      const record = JSON.parse(await readFile(journalPath, 'utf8'));
      if (!record || record.version !== 1 || record.uid !== uid || record.server !== url.origin ||
        typeof record.attemptId !== 'string' || uuid.exec(record.attemptId)?.[0] !== record.attemptId) {
        throw new Error('El pendiente no corresponde a esta cuenta o servidor.');
      }
      return post(`/api/v1/lesson-attempts/${record.attemptId}/complete`, 200, { answers: parseLessonAnswers(record.answers) });
    },
  };
}

async function main() {
  if (process.env.CONFIRM_LESSON_TRIAL_CLIENT !== 'local-synthetic') throw new Error();
  const client = createLessonTrialClient({ baseUrl: process.env.LESSON_TRIAL_URL, uid: process.env.LESSON_TRIAL_UID,
    token: process.env.LESSON_TRIAL_ID_TOKEN, journalPath: process.env.LESSON_TRIAL_JOURNAL });
  const [command, id, answersPath] = process.argv.slice(2);
  if (command === 'start' && id && process.argv.length === 4) console.info(JSON.stringify(await client.start(Number(id))));
  else if (command === 'remember' && id && answersPath && process.argv.length === 5) {
    await client.remember(id, JSON.parse(await readFile(answersPath, 'utf8')));
    console.info('Intento pendiente guardado.');
  } else if (command === 'resume' && process.argv.length === 3) console.info(JSON.stringify(await client.resume()));
  else throw new Error();
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch(error => {
    console.error(error instanceof TrialHttpError ? error.message : 'No se pudo ejecutar el cliente del ensayo local.');
    process.exitCode = 1;
  });
}

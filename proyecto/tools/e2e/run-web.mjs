import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { once } from 'node:events';
import { mkdir, mkdtemp, readFile, rm } from 'node:fs/promises';
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { extname, join, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { launchChrome, until } from './chrome.mjs';

const mode = process.argv[2];
assert.ok(mode === 'learner' || mode === 'teaching', 'Indica learner o teaching.');
const teaching = mode === 'teaching';
const project = teaching ? 'demo-apugo-teaching' : 'demo-apugo';
const database = teaching ? 'apugo_teaching_pilot_test' : 'apugo_learner_e2e_test';
const port = teaching ? 8081 : 8082;
const origin = `http://127.0.0.1:${port}/`;
const backend = fileURLToPath(new URL('../../backend/', import.meta.url));
const build = resolve(process.env.APUGO_WEB_BUILD ?? fileURLToPath(new URL('../../build/web/', import.meta.url)));
const report = resolve(process.env.APUGO_E2E_ARTIFACTS ?? 'build/e2e-artifacts');
const chrome = process.env.CHROME_EXECUTABLE;
const db = new URL(process.env.DATABASE_URL ?? '');
assert.ok(['postgres:', 'postgresql:'].includes(db.protocol) && db.hostname === '127.0.0.1' &&
  db.port && db.pathname === `/${database}` && !db.search && !db.hash, 'Se requiere una base de pruebas dedicada en loopback.');
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, '127.0.0.1:9099');
if (!teaching) assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8577');
assert.ok(chrome, 'Configura CHROME_EXECUTABLE.');
const runId = randomBytes(6).toString('hex');
const password = `ApuGo-E2E-${runId}`;
const email = `learner-${runId}@example.invalid`;
const title = `Evaluacion E2E ${runId}`;
const env = { ...process.env, NODE_ENV: 'test', PORT: '3002', FIREBASE_PROJECT_ID: project,
  CORS_ALLOWED_ORIGINS: origin.slice(0, -1) };
for (const key of ['GOOGLE_APPLICATION_CREDENTIALS', 'FIREBASE_CONFIG', 'APUGO_SWAGGER_UI', 'LESSON_COMPLETION_TRIAL', 'LESSON_COMPLETION', 'TEACHING_PILOT']) delete env[key];
// El estudiante usa el mismo registro de lecciones y ranking que produccion (SDD-009).
if (!teaching) env.LESSON_COMPLETION = 'reported';
if (teaching) Object.assign(env, { TEACHING_PILOT: 'local-synthetic', CONFIRM_TEACHING_PILOT: project,
  TEACHING_PILOT_PASSWORD: password, TEACHING_E2E_NAME: `API E2E ${runId}` });

function node(file) {
  return spawn(process.execPath, [file], { cwd: backend, env, stdio: 'inherit', windowsHide: true });
}
async function run(file) {
  const [code] = await once(node(file), 'exit');
  assert.equal(code, 0, `${file} no termino correctamente`);
}

const types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json',
  '.wasm': 'application/wasm', '.png': 'image/png', '.woff2': 'font/woff2', '.css': 'text/css' };
const server = createServer(async (req, res) => {
  try {
    const path = new URL(req.url, origin).pathname;
    const file = resolve(build, '.' + decodeURIComponent(path === '/' ? '/index.html' : path));
    if (!file.startsWith(build + sep)) throw new Error('invalid path');
    const body = await readFile(file);
    res.writeHead(200, { 'Content-Type': types[extname(file)] ?? 'application/octet-stream', 'Cache-Control': 'no-store' });
    res.end(body);
  } catch { res.writeHead(404).end(); }
});

async function verifyLearnerStorage() {
  const login = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-api-key', {
    method: 'POST', redirect: 'error', signal: AbortSignal.timeout(5000), headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
  });
  assert.equal(login.status, 200);
  const { localId } = await login.json();
  const response = await fetch(`http://127.0.0.1:8577/v1/projects/${project}/databases/(default)/documents/users/${encodeURIComponent(localId)}`, {
    headers: { Authorization: 'Bearer owner' }, signal: AbortSignal.timeout(5000), redirect: 'error',
  });
  assert.equal(response.status, 200);
  const { fields } = await response.json();
  const lesson = fields.lessonsProgress.mapValue.fields['1'].mapValue.fields;
  assert.equal(fields.totalXp.integerValue, '210');
  assert.equal(lesson.bestScore.integerValue, '160');
  assert.equal(lesson.isCompleted.booleanValue, true);
  assert.equal(lesson.isPerfect.booleanValue, true);
}

async function learner(ui) {
  const { click, expect, type } = ui;
  const credentials = async button => {
    await click(/^Correo electronico/u); await type(email);
    await click(/^Contrasena/u); await type(password);
    await click(button);
  };
  await click(/^Crear cuenta$/u);
  await credentials(/^crear mi cuenta$/iu);
  await expect(/Curso de Quechua/u);
  await click(/Siguiente leccion Saludos/u);
  for (const words of [[/^Napaykullayki$/u], [/Est.s bien/u], [/^Allin$/u, /^punchaw$/u], [/^Sulpayki$/u],
    [/^Hasta luego$/u], [/^Allin$/u, /^tuta$/u], [/^Allichu$/u], [/^sukha$/u]]) {
    for (const word of words) await click(word);
    await click(/^comprobar$/iu);
    await expect(/Excelente/u);
    await click(/^continuar$/iu);
  }
  for (const achievement of [/Primeros Pasos/u, /Principiante/u]) {
    await expect(achievement);
    await click(/GENIAL/u);
  }
  await expect(/Saludos.*\+160.*8\/8.*100%/u);
  await ui.screenshot(join(report, 'learner-result.png'));
  await click(/^continuar$/iu);
  await expect(/1 de 30 lecciones completadas/u);
  await expect(/Siguiente leccion Familia/u);
  await click(/^ranking$/iu);
  await click(/^Todos$/u);
  // El ranking viene de PostgreSQL: solo XP de lecciones (160), sin el bono de logros de Firestore.
  await expect(/\(Tu\).*160 XP/u);
  await click(/^perfil$/iu);
  await expect(/210 XP/u);
  for (let i = 0; i < 3; i++) await ui.scrollDown();
  await click(/^Cerrar sesi.n Salir/u);
  await click(/^Cerrar sesi.n$/u);
  await expect(/^entrar y continuar$/iu);
  await credentials(/^entrar y continuar$/iu);
  await expect(/1 de 30 lecciones completadas/u);
  await expect(/Siguiente leccion Familia/u);
  await verifyLearnerStorage();
  console.info('Estudiante E2E: registro, Saludos 8/8, perfil, ranking con 160 XP en PostgreSQL, cierre y reingreso con 210 XP en Firestore.');
}

async function teacher(ui) {
  const { click, expect, type } = ui;
  const enter = async account => {
    if (account) {
      await click(/^Cuenta de prueba/u);
      await click(account);
    }
    await click(/^Clave demo$/u); await type(password); await click(/^Entrar$/u);
  };
  const signOut = () => click(/^Cerrar sesi.n$/u);
  const evaluation = new RegExp(`^${title}`, 'u');
  await enter();
  await click(/^Grupos$/u); await expect(/^groupA/u);
  await click(/^Auditor.a$/u); await expect(/group.created/u);
  await signOut(); await enter(/^Profesor A$/u);
  await click(/^Nuevo contenido$/u);
  await click(/^Tipo Lecci.n$/u); await click(/^Evaluaci.n$/u);
  await click(/^T.tulo$/u); await type(title);
  await click(/^Agregar pregunta$/u);
  await click(/^Enunciado$/u); await type('Selecciona A en E2E');
  await click(/^Opci.n 1$/u); await type('A');
  await click(/^Opci.n 2$/u); await type('B');
  await click(/^Aplicar$/u); await click(/^Guardar borrador$/u); await click(evaluation);
  await click(/^Publicar$/u); await click(/^Confirmar$/u); await click(evaluation);
  await click(/^Asignar revisi.n$/u); await click(/Selecciona un grupo/u);
  await click(/^groupA$/u); await click(/^Asignar evaluaci.n$/u); await expect(evaluation);
  await signOut(); await enter(/^Estudiante A$/u);
  await click(evaluation); await click(/Selecciona una respuesta/u); await click(/^A$/u);
  await click(/^Entregar evaluaci.n$/u); await expect(/Resultado: 1\/1.*no otorga XP/u);
  await click(/^Volver a la lista$/u); await click(evaluation); await expect(/Resultado: 1\/1/u);
  await ui.screenshot(join(report, 'teaching-receipt.png'));
  await signOut(); await enter(/^Estudiante sin grupo$/u);
  await expect(/Sin registros/u); await ui.absent(evaluation);
  await signOut(); await enter(/^Profesor A$/u);
  await click(/^Mis grupos$/u); await click(/^groupA$/u);
  await click(/^Estudiante 70000000-0000-4000-8000-000000000005/u);
  const require = createRequire(new URL('../../backend/package.json', import.meta.url));
  const connection = new (require('pg').Client)({ connectionString: db.href, statement_timeout: 5000 });
  await connection.connect();
  try {
    const { rows } = await connection.query(`SELECT a.id, s.correct, s.total FROM teaching_pilot_submissions s
      JOIN teaching_pilot_assignments a ON a.id = s.assignment_id
      JOIN teaching_pilot_revisions r ON r.id = a.revision_id
      WHERE r.title = $1`, [title]);
    assert.equal(rows.length, 1);
    assert.equal(rows[0].correct, 1);
    assert.equal(rows[0].total, 1);
    await expect(new RegExp(`${rows[0].id}.*1/1`, 'u'));
  } finally { await connection.end(); }
  await signOut(); await expect(/^Entrar al piloto$/u);
  console.info('Piloto E2E: administracion, creacion y publicacion, asignacion, entrega 1/1, aislamiento y reporte.');
}

await mkdir(report, { recursive: true });
const profile = await mkdtemp(join(tmpdir(), 'apugo-e2e-chrome-'));
let api, ui;
try {
  await readFile(join(build, 'index.html'));
  await run('dist/migrate.js');
  if (teaching) await run('test/teaching-pilot-seed.manual.mjs');
  api = node('dist/main.js');
  await until('NestJS y PostgreSQL', async () => {
    if (api.exitCode !== null) throw new Error('NestJS no arranco');
    try {
      const response = await fetch('http://127.0.0.1:3002/health/ready', { signal: AbortSignal.timeout(1000) });
      await response.body?.cancel();
      return response.ok;
    } catch { return false; }
  });
  if (teaching) await run('test/teaching-pilot-e2e.manual.mjs');
  server.listen(port, '127.0.0.1');
  await once(server, 'listening');
  ui = await launchChrome(chrome, profile, origin);
  await ui.click(/^Enable accessibility$/u);
  if (teaching) await teacher(ui);
  else await learner(ui);
} catch (error) {
  await ui?.screenshot(join(report, `${mode}-failure.png`)).catch(() => undefined);
  throw error;
} finally {
  ui?.close();
  api?.kill();
  server.closeAllConnections();
  server.close();
  // This path is created by mkdtemp for just this Chrome instance.
  await rm(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 }).catch(() => undefined);
}

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';

const api = 'http://127.0.0.1:3002/api/v1/teaching-pilot';
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-api-key';
const origin = 'http://127.0.0.1:8081';
const name = process.env.TEACHING_E2E_NAME ?? 'Ensayo docente T06';
const prepareOnly = process.argv.includes('--prepare-only');
let stage = 'configuracion';

async function login(account, password) {
  const response = await fetch(auth, {
    method: 'POST', redirect: 'error', signal: AbortSignal.timeout(5000),
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: `${account}@teaching.apugo.invalid`, password, returnSecureToken: true }),
  });
  assert.equal(response.status, 200);
  const { idToken } = await response.json();
  assert.ok(idToken);
  return idToken;
}

async function call(token, path, { method = 'GET', input, status = 200 } = {}) {
  const response = await fetch(api + path, {
    method, redirect: 'error', signal: AbortSignal.timeout(5000),
    headers: { Authorization: `Bearer ${token}`, Origin: origin,
      ...(input && { 'Content-Type': 'application/json' }) },
    body: input && JSON.stringify(input),
  });
  assert.equal(response.status, status, path);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  assert.equal(response.headers.get('access-control-allow-origin'), origin);
  return (await response.json()).data;
}

async function main() {
  assert.equal(process.env.CONFIRM_TEACHING_PILOT, 'demo-apugo-teaching');
  const password = process.env.TEACHING_PILOT_PASSWORD;
  assert.ok(password?.length >= 8 && password.length <= 64);
  stage = 'identidades del emulador';
  const [admin, teacher, student, outsider] = await Promise.all(
    ['admina', 'teachera', 'studenta', 'studentoutside'].map(account => login(account, password)));
  stage = 'alta de grupo y permisos';
  const teacherId = '70000000-0000-4000-8000-000000000003';
  const studentId = '70000000-0000-4000-8000-000000000005';
  const group = await call(admin, '/admin/groups', { method: 'POST', status: 201,
    input: { version: 0, name, teacherId, studentIds: [studentId], active: true } });
  await call(teacher, '/admin/audit', { status: 403 });
  assert.ok((await call(admin, '/admin/audit')).some(event => event.resourceId === group.id));
  stage = 'publicacion y asignacion';
  const questionId = randomUUID();
  const optionId = randomUUID();
  const draft = await call(teacher, '/teacher/content', { method: 'POST', status: 201, input: {
    version: 0, kind: 'evaluation', title: name, position: 0, elements: [{
      kind: 'question', id: questionId, prompt: 'Selecciona A', correctOptionId: optionId,
      options: [{ id: optionId, text: 'A' }, { id: randomUUID(), text: 'B' }],
    }],
  } });
  const published = await call(teacher, '/teacher/content/' + draft.id + '/state',
    { method: 'POST', input: { version: draft.version, action: 'publish' } });
  const assignment = await call(teacher, '/teacher/assignments', { method: 'POST', status: 201,
    input: { groupId: group.id, revisionId: published.publishedRevisionId } });
  const path = '/student/assignments/' + assignment.id;
  stage = 'entrega idempotente y reporte';
  assert.equal((await call(student, path)).questions[0].correctOptionId, undefined);
  await call(outsider, path, { status: 404 });
  if (prepareOnly) {
    console.info('Evaluacion sintetica lista para entregar desde Flutter.');
    return;
  }
  const input = { answers: [{ questionId, optionId }] };
  const result = await call(student, path + '/submission', { method: 'PUT', input });
  assert.equal(result.correct, 1);
  assert.deepEqual(await call(student, path + '/submission', { method: 'PUT', input }), result);
  const report = await call(teacher, '/teacher/groups/' + group.id + '/report');
  assert.equal(report.length, 1);
  assert.deepEqual(report[0].evaluations.map(row => row.assignmentId), [assignment.id]);
  console.info('Auth Emulator + NestJS + PostgreSQL: grupo, auditoria, revision, entrega idempotente, reporte y acceso ajeno comprobados.');
}

main().catch(() => {
  console.error(`Fallo el ensayo docente en: ${stage}. No se imprimen tokens ni claves.`);
  process.exitCode = 1;
});

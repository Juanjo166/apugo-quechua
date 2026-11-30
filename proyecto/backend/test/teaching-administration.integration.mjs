import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { Pool } from 'pg';
import { createApp } from '../dist/app.js';
import { migrate } from '../dist/infrastructure/migrations.js';

test('T02: administracion docente con HTTP y PostgreSQL', async t => {
  const url = new URL(process.env.TEST_DATABASE_URL);
  const root = new Pool({ connectionString: url.href, max: 1 });
  const schema = 'teaching_test_' + randomUUID().replaceAll('-', '');
  url.searchParams.set('options', '-c search_path=' + schema);
  const sql = new Pool({ connectionString: url.href });
  const fixture = JSON.parse(await readFile(new URL('../../specs/007-teacher-administration/fixtures.json', import.meta.url)));
  const id = key => fixture.accounts.find(row => row.key === key).id;
  let app;
  let base;
  async function start(teachingPilot) {
    app = await createApp({ port: 3002, databaseUrl: url.href, firebaseProjectId: 'demo-apugo-teaching',
      allowedOrigins: ['http://127.0.0.1:8081'], teachingPilot }, undefined,
    { verifier: { verify: async token => ({ uid: 'synthetic-' + token }) } });
    await app.listen(0, '127.0.0.1');
    base = `http://127.0.0.1:${app.getHttpServer().address().port}/api/v1/teaching-pilot`;
  }
  async function request(path, token, method = 'GET', data) {
    const response = await fetch(base + path, {
      method, signal: AbortSignal.timeout(5000),
      headers: { ...(token && { Authorization: 'Bearer ' + token }), ...(data && { 'Content-Type': 'application/json' }) },
      body: data && JSON.stringify(data),
    });
    assert.equal(response.headers.get('cache-control'), 'no-store');
    return { status: response.status, body: await response.json() };
  }
  async function expect(path, token, status, method, data) {
    const result = await request(path, token, method, data);
    assert.equal(result.status, status, JSON.stringify(result.body));
    return result.body;
  }
  try {
    await root.query(`CREATE SCHEMA ${schema}`);
    await migrate(sql);
    for (const a of fixture.accounts) {
      await sql.query('INSERT INTO app_users(id,firebase_uid,role,status) VALUES ($1,$2,$3,$4)',
        [a.id, 'synthetic-' + a.key, a.role, a.status]);
      await sql.query('INSERT INTO teaching_pilot_accounts(user_id) VALUES ($1)', [a.id]);
    }
    const outside = randomUUID();
    await sql.query("INSERT INTO app_users(id,firebase_uid,role) VALUES ($1,'synthetic-unenrolled','admin')", [outside]);
    await start(false);
    await expect('/admin/accounts', 'adminA', 404);
    await expect('/openapi.json', 'adminA', 404);
    await expect('/teacher/content', 'teacherA', 404);
    await expect('/student/assignments', 'studentA', 404);
    await app.close();
    app = undefined;
    await start(true);
    const baseGroup = { version: 0, name: 'Demo', teacherId: id('teacherA'), studentIds: [id('studentA')], active: true };
    let group;
    await t.test('rutas, contrato, inscripcion, roles y datos privados', async () => {
      await expect('/admin/accounts', '', 401);
      await expect('/admin/accounts', 'unenrolled', 403);
      await expect('/admin/accounts', 'teacherA', 403);
      await expect('/teacher/groups', 'adminA', 403);
      const accounts = (await expect('/admin/accounts', 'adminA', 200)).data;
      assert.equal(accounts.length, fixture.accounts.length);
      assert.deepEqual(Object.keys(accounts[0]).sort(), ['id', 'role', 'status', 'version']);
      assert.deepEqual((await expect('/me', 'adminA', 200)).data, { role: 'admin' });
      assert.deepEqual((await expect('/me', 'unenrolled', 200)).data, { role: null });
      const contract = await expect('/openapi.json', 'adminA', 200);
      assert.deepEqual(Object.keys(contract.paths), ['/me', '/admin/accounts', '/admin/accounts/{id}', '/admin/groups',
        '/admin/groups/{id}', '/admin/audit', '/teacher/groups', '/teacher/content',
        '/teacher/content/{id}', '/teacher/content/{id}/state', '/teacher/assignments', '/teacher/groups/{id}/report',
        '/student/assignments', '/student/assignments/{id}', '/student/assignments/{id}/submission',
        '/me/role', '/student/groups', '/student/groups/join']);
      const preflight = await fetch(base + '/admin/accounts/' + id('studentA'), { method: 'OPTIONS', headers: {
        Origin: 'http://127.0.0.1:8081', 'Access-Control-Request-Method': 'PATCH',
      } });
      assert.equal(preflight.headers.get('access-control-allow-origin'), 'http://127.0.0.1:8081');
      assert.match(preflight.headers.get('access-control-allow-methods'), /PATCH/);
      await expect('/admin/groups', 'adminA', 413, 'POST', { name: 'x'.repeat(65536) });
      await expect('/admin/accounts?uid=private', 'adminA', 400);
      await expect('/admin/groups', 'studentA', 403, 'POST', baseGroup);
      await expect('/admin/groups', 'adminA', 400, 'POST', { ...baseGroup, actorId: id('adminB') });
      await expect('/admin/groups', 'adminA', 409, 'POST', { ...baseGroup, studentIds: [id('studentInactive')] });
      await expect('/admin/accounts/' + outside, 'adminA', 404, 'PATCH', { version: 1, role: 'student', status: 'active' });
      assert.equal((await sql.query('SELECT count(*)::int AS n FROM teaching_pilot_audit')).rows[0].n, 0);
    });
    await t.test('alta, alcance, baja de miembro y auditoria sin duplicados', async () => {
      group = (await expect('/admin/groups', 'adminA', 201, 'POST', baseGroup)).data;
      assert.equal(group.version, 1);
      assert.deepEqual((await expect('/teacher/groups', 'teacherA', 200)).data, [group]);
      assert.deepEqual((await expect('/teacher/groups', 'teacherB', 200)).data, []);
      const path = '/admin/groups/' + group.id;
      await expect(path, 'adminA', 200, 'PUT', { ...baseGroup, version: 1 });
      await expect(path, 'adminA', 200, 'PUT', { ...baseGroup, version: 1, studentIds: [] });
      await expect(path, 'adminA', 409, 'PUT', { ...baseGroup, version: 1 });
      assert.deepEqual((await expect('/teacher/groups', 'teacherA', 200)).data[0].studentIds, []);
      const { data } = await expect('/admin/audit', 'adminA', 200);
      assert.equal(data.length, 2);
      assert.equal(data[0].action, 'group.updated');
      assert.deepEqual(data[0].changes, [{ field: 'removedStudentIds', before: JSON.stringify([id('studentA')]), after: null }]);
    });
    await t.test('fallo de auditoria revierte grupo, cuenta y version', async () => {
      await sql.query(`ALTER TABLE teaching_pilot_audit ADD CONSTRAINT fail_write
        CHECK (action = 'unreachable') NOT VALID`);
      try {
        await expect('/admin/groups/' + group.id, 'adminA', 503, 'PUT', { ...baseGroup, version: 2, name: 'No persiste' });
        await expect('/admin/accounts/' + id('studentA'), 'adminA', 503, 'PATCH', { version: 1, role: 'student', status: 'inactive' });
      } finally {
        await sql.query('ALTER TABLE teaching_pilot_audit DROP CONSTRAINT fail_write');
      }
      const stored = (await expect('/admin/groups', 'adminA', 200)).data[0];
      assert.equal(stored.name, 'Demo');
      assert.equal(stored.version, 2);
      assert.deepEqual(stored.studentIds, []);
      const user = (await expect('/admin/accounts', 'adminA', 200)).data.find(a => a.id === id('studentA'));
      assert.equal(user.status, 'active');
      assert.equal(user.version, 1);
    });
    await t.test('T03: aislamiento, orden, revisiones inmutables y archivo', async () => {
      const route = '/teacher/content';
      const question = { kind: 'question', id: randomUUID(), prompt: 'Pregunta demo',
        options: [{ id: randomUUID(), text: 'A' }, { id: randomUUID(), text: 'B' }] };
      question.correctOptionId = question.options[0].id;
      const input = { version: 0, kind: 'lesson', title: 'Primera', position: 9,
        elements: [{ kind: 'text', value: 'Lectura' }, { kind: 'link', value: 'https://example.invalid/recurso' }, question] };
      await expect(route, '', 401);
      await expect(route, 'adminA', 403, 'POST', input);
      await expect(route, 'studentA', 403, 'POST', input);
      for (const elements of [[{ kind: 'link', value: 'http://example.invalid' }],
        [{ kind: 'link', value: 'https://user:pass@example.invalid' }], [question, question],
        [{ ...question, correctOptionId: randomUUID() }], [{ ...question, options: [question.options[0], question.options[0]] }]]) {
        await expect(route, 'teacherA', 400, 'POST', { ...input, elements });
      }
      await expect(route, 'teacherA', 400, 'POST', { ...input, kind: 'evaluation' });
      await expect(route, 'teacherA', 400, 'POST', { ...input, teacherId: id('teacherB') });
      const first = (await expect(route, 'teacherA', 201, 'POST', input)).data;
      const own = route + '/' + first.id;
      const other = (await expect(route, 'teacherA', 201, 'POST', { ...input, title: 'Vacia', position: 2, elements: [] })).data;
      assert.deepEqual((await expect(route, 'teacherA', 200)).data.map(row => row.id), [other.id, first.id]);
      assert.deepEqual((await expect(route, 'teacherB', 200)).data, []);
      await expect(own, 'teacherB', 404);
      await expect(own, 'teacherB', 404, 'PUT', { ...input, version: 1 });
      await expect(own + '/state', 'teacherB', 404, 'POST', { version: 1, action: 'publish' });
      await expect(route + '/' + other.id + '/state', 'teacherA', 409, 'POST', { version: 1, action: 'publish' });
      await expect(own, 'teacherA', 409, 'PUT', { ...input, kind: 'evaluation', elements: [question], version: 1 });
      const published = (await expect(own + '/state', 'teacherA', 200, 'POST', { version: 1, action: 'publish' })).data;
      const outcomes = await Promise.all(['Nueva A', 'Nueva B'].map(title =>
        request(own, 'teacherA', 'PUT', { ...input, version: 2, title, position: 0, elements: [question, input.elements[0]] })));
      assert.deepEqual(outcomes.map(outcome => outcome.status).sort(), [200, 409]);
      const changed = (await expect(own, 'teacherA', 200)).data;
      assert.equal(changed.publishedRevisionId, published.publishedRevisionId);
      assert.equal((await expect(route, 'teacherA', 200)).data[0].id, first.id);
      const latest = (await expect(own + '/state', 'teacherA', 200, 'POST', { version: 3, action: 'publish' })).data;
      assert.notEqual(latest.publishedRevisionId, published.publishedRevisionId);
      const { rows } = await sql.query('SELECT title,elements FROM teaching_pilot_revisions WHERE content_id=$1 ORDER BY version', [first.id]);
      assert.deepEqual(rows, [{ title: input.title, elements: input.elements }, { title: changed.title, elements: changed.elements }]);
      await assert.rejects(sql.query("UPDATE teaching_pilot_revisions SET title='mutada' WHERE id=$1", [published.publishedRevisionId]), { code: '23514' });
      await assert.rejects(sql.query('DELETE FROM teaching_pilot_revisions WHERE id=$1', [published.publishedRevisionId]), { code: '23514' });
      const archived = (await expect(own + '/state', 'teacherA', 200, 'POST', { version: 4, action: 'archive' })).data;
      assert.equal(archived.archived, true);
      assert.equal(archived.publishedRevisionId, latest.publishedRevisionId);
      await expect(own, 'teacherA', 409, 'PUT', { ...input, version: 5 });
      await expect(own + '/state', 'teacherA', 409, 'POST', { version: 5, action: 'publish' });
      for (let i = 0; i < 24; i++) {
        await expect(route, 'teacherA', 201, 'POST', { ...input, position: 2, elements: [] });
      }
      const page = await expect(route, 'teacherA', 200);
      assert.equal(page.data.length, 25);
      assert.ok(page.nextCursor);
      const rest = await expect(route + '?cursor=' + page.nextCursor, 'teacherA', 200);
      assert.equal(rest.data.length, 1);
      assert.equal(rest.nextCursor, null);
      assert.equal(new Set([...page.data, ...rest.data].map(row => row.id)).size, 26);
      await expect(route + '?cursor=' + page.nextCursor, 'teacherB', 400);
    });
    await t.test('T04: evaluaciones fijadas a su revision, recibo unico y reporte aislado', async () => {
      const content = '/teacher/content';
      const route = '/student/assignments';
      const assign = '/teacher/assignments';
      const groupPath = '/admin/groups/' + group.id;
      const report = '/teacher/groups/' + group.id + '/report';
      const members = [id('studentA'), id('studentNoData')];
      await expect(groupPath, 'adminA', 200, 'PUT', { ...baseGroup, version: 2, studentIds: members });
      await sql.query('INSERT INTO lesson_progress_snapshots(user_id,source_updated_at) VALUES ($1,$2)', [id('studentA'), fixture.progress[0].sourceUpdatedAt]);
      await sql.query(`INSERT INTO lesson_progress_entries
        (user_id,lesson_id,is_completed,best_score,times_completed,progress_percent,is_perfect)
        VALUES ($1,1,false,0,0,0,false)`, [id('studentA')]);
      await sql.query(`INSERT INTO lesson_completion_accounts
        (user_id,source_updated_at,total_xp,weekly_xp,weekly_xp_week,crowns,streak,perfect_lessons)
        VALUES ($1,'2026-11-13T12:00:00Z',100,25,'2026-11-09',0,1,0)`, [id('studentA')]);
      const captureRewards = async () => (await sql.query(`SELECT
        (SELECT jsonb_agg(to_jsonb(a)) FROM lesson_completion_accounts a) AS balances,
        (SELECT jsonb_agg(to_jsonb(p)) FROM lesson_progress_snapshots p) AS snapshots,
        (SELECT jsonb_agg(to_jsonb(l)) FROM lesson_progress_entries l) AS progress`)).rows[0];
      const rewardsBefore = await captureRewards();
      const question = () => {
        const options = [{ id: randomUUID(), text: 'A' }, { id: randomUUID(), text: 'B' }];
        return { kind: 'question', id: randomUUID(), prompt: 'Pregunta demo', options, correctOptionId: options[0].id };
      };
      const questions = [question(), question()];
      const draft = { version: 0, kind: 'evaluation', title: 'Primera', position: 10, elements: questions };
      const first = (await expect(content, 'teacherA', 201, 'POST', draft)).data;
      const path = content + '/' + first.id;
      await expect(assign, 'teacherA', 404, 'POST', { groupId: group.id, revisionId: first.id });
      const revision = (await expect(path + '/state', 'teacherA', 200, 'POST', { version: 1, action: 'publish' })).data;
      const input = { groupId: group.id, revisionId: revision.publishedRevisionId };
      await expect(assign, 'teacherB', 404, 'POST', input);
      const groupB = (await expect('/admin/groups', 'adminA', 201, 'POST',
        { ...baseGroup, teacherId: id('teacherB'), studentIds: [id('studentB')] })).data;
      await expect(assign, 'teacherB', 404, 'POST', { ...input, groupId: groupB.id });
      const assigned = (await expect(assign, 'teacherA', 201, 'POST', input)).data;
      await expect(assign, 'teacherA', 409, 'POST', input);
      const own = route + '/' + assigned.id;
      await expect(own, 'studentOutside', 404);
      await expect(own, 'studentInactive', 403);
      assert.deepEqual((await expect(route, 'studentB', 200)).data, []);
      assert.deepEqual((await expect(route, 'studentA', 200)).data, [assigned]);
      const { data: student } = await expect(own, 'studentA', 200);
      assert.deepEqual(student, assigned);
      assert.ok(student.questions.every(q => !Object.hasOwn(q, 'correctOptionId')));
      assert.ok(!JSON.stringify(student).includes('correctOptionId'));
      await expect(own + '/submission', 'studentA', 404);
      const revised = questions.map(q => ({ ...q, correctOptionId: q.options[1].id }));
      await expect(path, 'teacherA', 200, 'PUT', { ...draft, version: 2, title: 'Segunda', elements: revised });
      await expect(path + '/state', 'teacherA', 200, 'POST', { version: 3, action: 'publish' });
      await expect(path + '/state', 'teacherA', 200, 'POST', { version: 4, action: 'archive' });
      const otherGroup = (await expect('/admin/groups', 'adminA', 201, 'POST', { ...baseGroup, studentIds: members })).data;
      await expect(assign, 'teacherA', 409, 'POST', { ...input, groupId: otherGroup.id });
      assert.equal((await expect(own, 'studentA', 200)).data.title, 'Primera');
      const answers = questions.map(q => ({ questionId: q.id, optionId: q.correctOptionId }));
      await expect(own + '/submission', 'studentOutside', 404, 'PUT', { answers });
      await expect(own + '/submission', 'studentA', 400, 'PUT', { answers: [answers[0]] });
      await expect(own + '/submission', 'studentA', 400, 'PUT', { answers: [answers[0], answers[0]] });
      await expect(own + '/submission', 'studentA', 400, 'PUT', { answers: [{ ...answers[0], optionId: randomUUID() }, answers[1]] });
      const replays = await Promise.all([answers, answers.slice().reverse()].map(body =>
        expect(own + '/submission', 'studentA', 200, 'PUT', { answers: body })));
      assert.deepEqual(replays[0], replays[1]);
      const result = replays[0].data;
      assert.equal(result.correct, 2);
      assert.deepEqual(Object.keys(result).sort(), ['assignmentId', 'correct', 'submittedAt', 'total']);
      await expect(own + '/submission', 'studentA', 409, 'PUT',
        { answers: [{ ...answers[0], optionId: questions[0].options[1].id }, answers[1]] });
      assert.deepEqual((await expect(own + '/submission', 'studentA', 200)).data, result);
      assert.equal((await sql.query('SELECT count(*)::int AS n FROM teaching_pilot_submissions')).rows[0].n, 1);
      await expect(report, 'teacherB', 404);
      await expect(report, 'adminA', 403);
      const rows = (await expect(report, 'teacherA', 200)).data;
      assert.equal(rows.length, 2);
      assert.equal(rows[0].studentId, id('studentA'));
      assert.equal(rows[0].sourceUpdatedAt, '2026-11-13T12:00:00.000Z');
      assert.deepEqual(rows[0].lessons, [{ lessonId: 1, completed: false, progressPercent: 0 }]);
      assert.equal(rows[0].evaluations[0].correct, 2);
      assert.deepEqual(rows[1], { studentId: id('studentNoData'), sourceUpdatedAt: null, displayName: null, lessons: [], evaluations: [] });
      const otherReport = (await expect('/teacher/groups/' + otherGroup.id + '/report', 'teacherA', 200)).data;
      assert.deepEqual(otherReport[0].evaluations, []);
      await expect(groupPath, 'adminA', 200, 'PUT', { ...baseGroup, version: 3, studentIds: [id('studentNoData')] });
      await expect(own, 'studentA', 404);
      await expect(own + '/submission', 'studentA', 404);
      await expect(own + '/submission', 'studentA', 404, 'PUT', { answers });
      assert.deepEqual((await expect(report, 'teacherA', 200)).data.map(row => row.studentId), [id('studentNoData')]);
      await expect(groupPath, 'adminA', 200, 'PUT', { ...baseGroup, version: 4, teacherId: id('teacherB'), studentIds: [id('studentNoData')] });
      await expect(report, 'teacherA', 404);
      await expect(report, 'teacherB', 200);
      assert.deepEqual(await captureRewards(), rewardsBefore);
    });
    await t.test('cursor privado, eventos paginados y retiro de permisos concurrente', async () => {
      const priorEvents = (await sql.query('SELECT count(*)::int AS n FROM teaching_pilot_audit')).rows[0].n;
      for (let i = 0; i < 25; i++) await expect('/admin/groups', 'adminA', 201, 'POST', baseGroup);
      const first = await expect('/admin/audit', 'adminA', 200);
      assert.equal(first.data.length, 25);
      assert.ok(first.nextCursor);
      const query = '?cursor=' + first.nextCursor;
      const second = await expect('/admin/audit' + query, 'adminA', 200);
      assert.equal(second.data.length, priorEvents);
      assert.equal(second.nextCursor, null);
      assert.equal(new Set([...first.data, ...second.data].map(event => event.id)).size, 25 + priorEvents);
      await expect('/admin/audit' + query, 'adminB', 400);
      await expect('/admin/accounts' + query, 'adminA', 400);
      await expect('/admin/audit?cursor=tampered', 'adminA', 400);
      const update = { version: 1, role: 'admin', status: 'inactive' };
      await expect('/admin/accounts/' + id('adminA'), 'adminA', 403, 'PATCH', update);
      const outcomes = await Promise.all([
        request('/admin/accounts/' + id('adminB'), 'adminA', 'PATCH', update),
        request('/admin/accounts/' + id('adminA'), 'adminB', 'PATCH', update),
      ]);
      assert.deepEqual(outcomes.map(item => item.status).sort(), [200, 403]);
      const revoked = outcomes[0].status === 200 ? 'adminB' : 'adminA';
      const survivor = revoked === 'adminB' ? 'adminA' : 'adminB';
      await expect('/admin/audit', revoked, 403);
      await expect('/admin/accounts/' + id('teacherA'), survivor, 200, 'PATCH', { version: 1, role: 'student', status: 'active' });
      await expect('/teacher/groups', 'teacherA', 403);
      await expect('/teacher/content', 'teacherA', 403);
    });
    await t.test('SDD-011: rol propio, clase con codigo y union del estudiante', async () => {
      await sql.query(`INSERT INTO app_users(id,firebase_uid) VALUES ($1,'synthetic-newteacher'),($2,'synthetic-newstudent')`,
        [randomUUID(), randomUUID()]);
      assert.deepEqual((await expect('/me', 'newteacher', 200)).data, { role: null });
      await expect('/me/role', 'newteacher', 400, 'POST', { role: 'admin' });
      await expect('/me/role', 'newteacher', 400, 'POST', { role: 'teacher', extra: true });
      await expect('/me/role', 'unenrolled', 403, 'POST', { role: 'teacher' });
      await expect('/me/role', 'nobody', 403, 'POST', { role: 'student' });
      assert.deepEqual((await expect('/me/role', 'newteacher', 200, 'POST', { role: 'teacher' })).data, { role: 'teacher' });
      assert.deepEqual((await expect('/me', 'newteacher', 200)).data, { role: 'teacher' });
      assert.deepEqual((await expect('/me/role', 'newstudent', 200, 'POST', { role: 'student' })).data, { role: 'student' });

      await expect('/teacher/groups', 'newstudent', 403, 'POST', { name: 'Quechua 1' });
      await expect('/teacher/groups', 'newteacher', 400, 'POST', { name: '   ' });
      const created = (await expect('/teacher/groups', 'newteacher', 201, 'POST', { name: '  Quechua 1  ' })).data;
      assert.equal(created.name, 'Quechua 1');
      assert.match(created.joinCode, /^[A-HJ-NP-Z2-9]{6}$/);
      assert.deepEqual(created.studentIds, []);

      await expect('/student/groups/join', 'newstudent', 400, 'POST', { code: '0OI1' });
      const unknown = created.joinCode === 'ZZZZZZ' ? 'YYYYYY' : 'ZZZZZZ';
      await expect('/student/groups/join', 'newstudent', 404, 'POST', { code: unknown });
      await expect('/student/groups/join', 'newteacher', 403, 'POST', { code: created.joinCode });
      const joined = (await expect('/student/groups/join', 'newstudent', 200, 'POST',
        { code: created.joinCode.toLowerCase() })).data;
      assert.deepEqual(joined, { id: created.id, name: 'Quechua 1', joinCode: created.joinCode });
      await expect('/student/groups/join', 'newstudent', 200, 'POST', { code: created.joinCode });
      assert.deepEqual((await expect('/student/groups', 'newstudent', 200)).data, [joined]);

      const owned = (await expect('/teacher/groups', 'newteacher', 200)).data;
      assert.equal(owned.length, 1);
      assert.equal(owned[0].joinCode, created.joinCode);
      assert.equal(owned[0].studentIds.length, 1);
      const report = (await expect('/teacher/groups/' + created.id + '/report', 'newteacher', 200)).data;
      assert.equal(report.length, 1);
      assert.equal(report[0].displayName, null);
      const joins = (await sql.query(`SELECT count(*)::int AS n FROM teaching_pilot_audit
        WHERE resource_id=$1 AND action='group.updated'`, [created.id])).rows[0].n;
      assert.equal(joins, 1, 'repetir la union no duplica la auditoria');

      // SDD-012: la imagen opcional de la pregunta llega al estudiante.
      const opts = [{ id: randomUUID(), text: 'Napaykullayki' }, { id: randomUUID(), text: 'Sulpayki' }];
      const imaged = { kind: 'question', id: randomUUID(), prompt: 'Como se dice Hola?', image: '👋',
        options: opts, correctOptionId: opts[0].id };
      await expect('/teacher/content', 'newteacher', 400, 'POST', { version: 0, kind: 'evaluation', title: 'X',
        position: 0, elements: [{ ...imaged, image: 'x'.repeat(9) }] });
      const evalDraft = (await expect('/teacher/content', 'newteacher', 201, 'POST',
        { version: 0, kind: 'evaluation', title: 'Saludos', position: 0, elements: [imaged] })).data;
      assert.equal(evalDraft.elements[0].image, '👋');
      const pub = (await expect('/teacher/content/' + evalDraft.id + '/state', 'newteacher', 200, 'POST',
        { version: 1, action: 'publish' })).data;
      const given = (await expect('/teacher/assignments', 'newteacher', 201, 'POST',
        { groupId: created.id, revisionId: pub.publishedRevisionId })).data;
      const seen = (await expect('/student/assignments/' + given.id, 'newstudent', 200)).data;
      assert.equal(seen.questions[0].image, '👋');
      assert.ok(!Object.hasOwn(seen.questions[0], 'correctOptionId'));

      // Cambiar de rol conserva las clases: el profesor las recupera al volver.
      await expect('/me/role', 'newteacher', 200, 'POST', { role: 'student' });
      await expect('/teacher/groups', 'newteacher', 403);
      await expect('/me/role', 'newteacher', 200, 'POST', { role: 'teacher' });
      assert.equal((await expect('/teacher/groups', 'newteacher', 200)).data.length, 1);
    });
  } finally {
    await app?.close();
    await sql.end();
    await root.query(`DROP SCHEMA IF EXISTS ${schema} CASCADE`);
    await root.end();
  }
});

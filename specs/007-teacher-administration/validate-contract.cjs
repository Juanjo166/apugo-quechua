'use strict';

const assert = require('node:assert/strict');
const { createRequire } = require('node:module');
const { join } = require('node:path');
const requireBackend = createRequire(require.resolve('../../backend/package.json'));
const parser = requireBackend('@apidevtools/swagger-parser');
const fixture = require('./fixtures.json');

async function main() {
  const contract = await parser.validate(join(__dirname, 'openapi.yaml'));
  const methods = ['get', 'post', 'put', 'patch', 'delete'];
  const operations = Object.values(contract.paths)
    .flatMap(path => methods.filter(method => path[method]).map(method => path[method]));
  assert.ok(operations.length > 0);
  assert.ok(operations.every(op => op.operationId && op.security === undefined));
  assert.equal(new Set(operations.map(op => op.operationId)).size, operations.length);
  assert.deepEqual(contract.security, [{ FirebaseBearer: [] }]);
  assert.equal(contract.components.schemas.Question.additionalProperties, false);
  assert.ok(!Object.hasOwn(contract.components.schemas.Question.properties, 'correctOptionId'));
  assert.ok(contract.components.schemas.QuestionDraft.required.includes('correctOptionId'));

  const accounts = new Map(fixture.accounts.map(row => [row.key, row]));
  assert.equal(fixture.projectId, 'demo-apugo-teaching');
  assert.equal(accounts.size, fixture.accounts.length);
  assert.equal(fixture.accounts.filter(row => row.role === 'admin' && row.status === 'active').length, 2);
  assert.equal(new Set(fixture.groups.map(group => group.key)).size, fixture.groups.length);
  const ids = [...fixture.accounts, ...fixture.groups].map(row => row.id);
  assert.equal(new Set(ids).size, ids.length);
  assert.ok(ids.every(id => /^70000000-0000-4000-8000-[0-9]{12}$/.test(id)));
  for (const group of fixture.groups) {
    const teacher = accounts.get(group.teacher);
    assert.equal(teacher?.role, 'teacher');
    assert.equal(teacher.status, 'active');
    assert.equal(new Set(group.members).size, group.members.length);
    for (const member of group.members) {
      assert.equal(accounts.get(member)?.role, 'student');
      assert.equal(accounts.get(member).status, 'active');
    }
  }
  assert.ok(fixture.groups.every(group => !group.members.includes('studentOutside')));
  assert.ok(fixture.progress.some(row => row.student === 'studentA' && row.progressPercent === 0));
  assert.ok(fixture.progress.every(row => row.student !== 'studentNoData'));
  console.info(`OpenAPI valido: ${Object.keys(contract.paths).length} rutas; fixture sintetico consistente.`);
}

main().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});

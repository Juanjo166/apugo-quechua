import assert from 'node:assert/strict';
import { mkdtemp, readFile, rm, rmdir, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import ts from 'typescript';

const sources = new URL('../src/modules/', import.meta.url);
const scoring = await readFile(new URL('lesson-completion/domain/lesson-scoring.ts', sources), 'utf8');
const rewards = await readFile(new URL('rewards/domain/activity-reward-policy.ts', sources), 'utf8');
const originalRule = /\breview:\s*15\b/;
assert.match(rewards, originalRule);

const temp = await mkdtemp(join(tmpdir(), 'apugo-eq05-'));
const compile = source => ts.transpileModule(source, {
  compilerOptions: { target: ts.ScriptTarget.ES2023, module: ts.ModuleKind.ESNext },
}).outputText;

try {
  await writeFile(join(temp, 'lesson-scoring.mjs'), compile(scoring));
  const variants = { before: rewards, after: rewards.replace(originalRule, 'review: 18') };
  for (const [name, source] of Object.entries(variants)) {
    await writeFile(join(temp, `${name}.mjs`), compile(source)
      .replaceAll('../../lesson-completion/domain/lesson-scoring.js', './lesson-scoring.mjs'));
  }

  const load = name => import(pathToFileURL(join(temp, `${name}.mjs`)).href);
  const before = await load('before');
  const after = await load('after');
  const exercises = [{ id: 'q1', options: [{ id: 'a' }], correctOptionId: 'a' }];
  const answers = [{ exerciseId: 'q1', optionId: 'a' }];
  const score = (policy, mode) => policy.practiceScore(mode, exercises, answers);
  const originalExpectation = policy => assert.equal(score(policy, 'review'), 15);
  originalExpectation(before);
  assert.throws(() => originalExpectation(after), { code: 'ERR_ASSERTION' });
  assert.equal(score(after, 'review'), 18);
  for (const mode of ['mistakes', 'timed']) {
    assert.equal(score(after, mode), score(before, mode));
  }
  assert.deepEqual(after.practiceReward(30, 190), before.practiceReward(30, 190));
  console.log('EQ-05: repaso 15 -> 18; la expectativa anterior falla con el cambio.');
  console.log('Sin cambios: puntajes de errores/contrarreloj y tope diario comprobado.');
} finally {
  for (const file of ['lesson-scoring.mjs', 'before.mjs', 'after.mjs']) {
    await rm(join(temp, file), { force: true });
  }
  await rmdir(temp);
}

import { expect, test } from '@jest/globals';
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import ts from 'typescript';

const modules = fileURLToPath(new URL('../../src/modules/', import.meta.url));

function isDomainFile(path) {
  const [module, layer, ...file] = relative(modules, path).split(sep);
  return module !== '..' && layer === 'domain' && file.length > 0;
}

function forbiddenImports(path, source) {
  return ts.preProcessFile(source, true, true).importedFiles
    .map(entry => entry.fileName)
    .filter(name => !/^\.{1,2}\//.test(name) ||
      !isDomainFile(resolve(dirname(path), name)));
}

test('el dominio solo importa otros archivos del dominio', () => {
  const domainFiles = readdirSync(modules, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile() && entry.name.endsWith('.ts'))
    .map(entry => join(entry.parentPath, entry.name))
    .filter(isDomainFile);

  expect(domainFiles.length).toBeGreaterThan(0);
  expect(domainFiles.flatMap(path => forbiddenImports(path, readFileSync(path, 'utf8'))
    .map(name => `${relative(modules, path)} -> ${name}`))).toEqual([]);
});

test('la barrera detecta imports externos y hacia capas exteriores', () => {
  const rewards = join(modules, 'rewards', 'domain', 'policy.ts');
  expect(forbiddenImports(rewards, `
    import type { Exercise } from '../../lesson-completion/domain/exercises.js';
    import 'pg';
    export { Adapter } from '../infrastructure/adapter.js';
    const controller = import('../presentation/controller.js');
    import type { Port } from '../application/port.js';
  `)).toEqual(['pg', '../infrastructure/adapter.js', '../presentation/controller.js', '../application/port.js']);
});

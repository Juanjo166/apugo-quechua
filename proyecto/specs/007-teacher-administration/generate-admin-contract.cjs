'use strict';

const { createRequire } = require('node:module');
const { join } = require('node:path');
const { writeFileSync, readFileSync } = require('node:fs');
const parser = createRequire(require.resolve('../../backend/package.json'))('@apidevtools/swagger-parser');

async function main() {
  const document = await parser.parse(join(__dirname, 'openapi.yaml'));
  document.info.title = 'ApuGO: piloto docente';
  const components = document.components;
  document.components = {};
  function includeReferences(value) {
    if (value === null || typeof value !== 'object') return;
    if (value.$ref) {
      const [, , section, name] = value.$ref.split('/');
      document.components[section] ??= {};
      if (!Object.hasOwn(document.components[section], name)) {
        const component = components[section][name];
        document.components[section][name] = component;
        includeReferences(component);
      }
    }
    for (const child of Object.values(value)) includeReferences(child);
  }
  document.components.securitySchemes = components.securitySchemes;
  includeReferences(document.paths);
  await parser.validate(structuredClone(document));
  const target = join(__dirname, '../../backend/teaching-pilot.openapi.json');
  const data = JSON.stringify(document, null, 2) + '\n';
  if (process.argv.includes('--check')) {
    if (readFileSync(target, 'utf8').replaceAll('\r\n', '\n') !== data) throw new Error('Regenera el contrato servido.');
  } else {
    writeFileSync(target, data);
  }
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });

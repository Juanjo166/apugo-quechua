'use strict';

// Ejecutar con: node --test api/_cors.test.js

const test = require('node:test');
const assert = require('node:assert');
const { isAllowedOrigin, resolveAllowOrigin } = require('./_cors');

const PROD_HOST = 'apugo-quechua.vercel.app';
const PREVIEW_HOST = 'apugo-quechua-kvk1ui0oe-juan-josues-projects-acf2a0d4.vercel.app';

test('REGRESION: un preview de Vercel no puede devolver 403', () => {
  // La primera version comparaba solo contra PUBLIC_ORIGIN, asi que cada
  // deployment de preview -con host propio- quedaba bloqueado.
  const allowed = isAllowedOrigin(`https://${PREVIEW_HOST}`, {
    host: PREVIEW_HOST,
    publicOrigin: `https://${PROD_HOST}`,
  });

  assert.strictEqual(allowed, true);
});

test('acepta el mismo origen sea cual sea el host', () => {
  for (const host of [PROD_HOST, PREVIEW_HOST, 'apugo.com', 'www.apugo.pe']) {
    assert.strictEqual(
      isAllowedOrigin(`https://${host}`, { host }),
      true,
      `deberia aceptar ${host}`
    );
  }
});

test('acepta PUBLIC_ORIGIN aunque el host sea otro', () => {
  assert.strictEqual(
    isAllowedOrigin(`https://${PROD_HOST}`, {
      host: PREVIEW_HOST,
      publicOrigin: `https://${PROD_HOST}`,
    }),
    true
  );
});

test('acepta VERCEL_URL y VERCEL_BRANCH_URL', () => {
  assert.strictEqual(
    isAllowedOrigin(`https://${PREVIEW_HOST}`, { vercelUrl: PREVIEW_HOST }),
    true
  );
  assert.strictEqual(
    isAllowedOrigin('https://apugo-git-main.vercel.app', {
      branchUrl: 'apugo-git-main.vercel.app',
    }),
    true
  );
});

test('acepta localhost en cualquier puerto', () => {
  // flutter run -d chrome elige un puerto distinto en cada arranque.
  for (const origin of [
    'http://localhost:1234',
    'http://localhost:57391',
    'http://127.0.0.1:8080',
    'https://localhost',
  ]) {
    assert.strictEqual(isAllowedOrigin(origin, {}), true, origin);
  }
});

test('rechaza origenes ajenos', () => {
  const env = { host: PROD_HOST, publicOrigin: `https://${PROD_HOST}` };

  for (const origin of [
    'https://sitio-malicioso.com',
    'https://apugo-quechua.vercel.app.evil.com',
    'http://localhost.evil.com',
    'https://otro-proyecto.vercel.app',
  ]) {
    assert.strictEqual(isAllowedOrigin(origin, env), false, origin);
  }
});

test('sin Origin no se permite por esta via', () => {
  // Los clientes que no son navegador (movil, escritorio) no envian Origin;
  // el handler los deja pasar aparte, no por esta comprobacion.
  assert.strictEqual(isAllowedOrigin(undefined, { host: PROD_HOST }), false);
  assert.strictEqual(isAllowedOrigin('', { host: PROD_HOST }), false);
});

test('no revienta sin entorno', () => {
  assert.strictEqual(isAllowedOrigin('https://x.com', undefined), false);
  assert.strictEqual(isAllowedOrigin(undefined, undefined), false);
});

test('resolveAllowOrigin devuelve el origen cuando esta permitido', () => {
  const origin = `https://${PREVIEW_HOST}`;
  assert.strictEqual(
    resolveAllowOrigin(origin, { host: PREVIEW_HOST }),
    origin
  );
});

test('resolveAllowOrigin cae a PUBLIC_ORIGIN o al host propio', () => {
  assert.strictEqual(
    resolveAllowOrigin('https://malicioso.com', {
      host: PREVIEW_HOST,
      publicOrigin: `https://${PROD_HOST}`,
    }),
    `https://${PROD_HOST}`
  );

  assert.strictEqual(
    resolveAllowOrigin('https://malicioso.com', { host: PROD_HOST }),
    `https://${PROD_HOST}`
  );

  assert.strictEqual(resolveAllowOrigin('https://malicioso.com', {}), '');
});

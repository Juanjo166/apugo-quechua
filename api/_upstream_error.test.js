'use strict';

// Ejecutar con: node --test api/_upstream_error.test.js

const test = require('node:test');
const assert = require('node:assert');
const {
  classifyUpstreamError,
  parseUpstreamBody,
  shorten,
} = require('./_upstream_error');

const groqError = (code, message) =>
  JSON.stringify({ error: { code, message, type: 'invalid_request_error' } });

test('REGRESION: un 403 no puede acusar a la clave', () => {
  // El mapeo anterior metia 401 y 403 en el mismo saco y respondia "la clave
  // no es valida" despues de tres respuestas correctas, mandando a rotar una
  // clave que funcionaba.
  const result = classifyUpstreamError(403, '');

  assert.strictEqual(result.code, 'forbidden_upstream');
  assert.doesNotMatch(result.error, /clave del tutor no es valida/);
  assert.match(result.error, /console\.groq\.com/);
});

test('la cuota agotada se detecta aunque llegue como 401 o 403', () => {
  for (const status of [401, 403, 429]) {
    const result = classifyUpstreamError(
      status,
      groqError('rate_limit_exceeded', 'Rate limit reached for model')
    );
    assert.strictEqual(result.code, 'rate_limited', `status ${status}`);
  }
});

test('clave invalida de verdad si Groq lo dice', () => {
  const result = classifyUpstreamError(
    401,
    groqError('invalid_api_key', 'Invalid API Key')
  );

  assert.strictEqual(result.code, 'auth_error');
  assert.match(result.error, /GROQ_API_KEY/);
});

test('modelo retirado por code, por texto o por 404', () => {
  const byCode = classifyUpstreamError(
    400,
    groqError('model_decommissioned', 'The model has been decommissioned')
  );
  const byStatus = classifyUpstreamError(404, '');

  assert.strictEqual(byCode.code, 'model_error');
  assert.strictEqual(byStatus.code, 'model_error');
  assert.match(byCode.error, /GROQ_MODEL/);
});

test('el detalle de Groq se propaga para poder diagnosticar', () => {
  const result = classifyUpstreamError(
    401,
    groqError('invalid_api_key', 'Invalid API Key provided')
  );

  assert.match(result.error, /Groq: Invalid API Key provided/);
});

test('el detalle se recorta y no reenvia payloads largos', () => {
  const result = classifyUpstreamError(500, groqError('boom', 'x'.repeat(1000)));

  assert.ok(result.error.length < 300);
  assert.match(result.error, /\.\.\./);
});

test('un fallo desconocido cae en upstream_error', () => {
  const result = classifyUpstreamError(500, groqError('weird', 'Something odd'));
  assert.strictEqual(result.code, 'upstream_error');
});

test('aguanta cuerpos vacios, nulos o que no son JSON', () => {
  for (const body of ['', null, undefined, '<html>502</html>', '{roto']) {
    const result = classifyUpstreamError(500, body);
    assert.strictEqual(result.code, 'upstream_error');
    assert.ok(result.error.length > 0);
  }
});

test('parseUpstreamBody extrae code y message', () => {
  assert.deepStrictEqual(
    parseUpstreamBody(groqError('invalid_api_key', 'Invalid API Key')),
    { code: 'invalid_api_key', message: 'Invalid API Key' }
  );
  assert.deepStrictEqual(parseUpstreamBody(''), { code: '', message: '' });
  assert.deepStrictEqual(parseUpstreamBody('texto plano'), {
    code: '',
    message: 'texto plano',
  });
});

test('shorten normaliza espacios y trunca', () => {
  assert.strictEqual(shorten('  hola   mundo '), 'hola mundo');
  assert.strictEqual(shorten(''), '');
  assert.strictEqual(shorten(null), '');
  assert.ok(shorten('a'.repeat(500)).endsWith('...'));
});

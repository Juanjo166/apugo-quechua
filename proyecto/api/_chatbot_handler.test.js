'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { performance } = require('node:perf_hooks');
const handler = require('./chatbot');

const email = 'persona.qa@example.invalid';
const phone = '+51 900 000 001';
const dni = '00000001';
const syntheticKey = 'synthetic-tutor-key';

async function callTutor(body) {
  const res = {
    setHeader() {},
    status(code) { this.statusCode = code; return this; },
    json(data) { this.body = data; },
  };
  const start = performance.now();
  await handler({ method: 'POST', headers: { host: 'localhost' }, body }, res);
  return { ...res, elapsedMs: performance.now() - start };
}

test.before(() => { process.env.GROQ_API_KEY = syntheticKey; });
test.after(() => { delete process.env.GROQ_API_KEY; });

test('el proxy filtra el mensaje, historial, contexto y respuesta del modelo', async (t) => {
  const upstream = t.mock.method(globalThis, 'fetch', async () => Response.json({
    choices: [{ message: { content: `Practica saludos. ${email}` } }],
  }));
  const res = await callTutor({
    message: `Como se dice hola? ${email}`,
    history: [{ role: 'user', content: `Telefono ${phone}, DNI: ${dni}` }],
    context: { lessonTitle: `Saludos ${phone}`, lessonNumber: 1, email, uid: 'synthetic-uid' },
  });
  assert.equal(res.statusCode, 200);
  assert.equal(res.body.reply, 'Practica saludos. [correo oculto]');
  assert.equal(upstream.mock.callCount(), 1);
  const { messages } = JSON.parse(upstream.mock.calls[0].arguments[1].body);
  for (const value of [email, phone, dni, 'synthetic-uid']) {
    assert.ok(!JSON.stringify(messages).includes(value));
  }
  assert.match(messages[0].content, /Saludos \[telefono oculto\]/);
  assert.equal(messages[1].content, 'Telefono [telefono oculto], DNI [numero oculto]');
  assert.equal(messages[2].content, 'Como se dice hola? [correo oculto]');
});

for (const [providerStatus, expectedStatus, expectedCode] of [
  [429, 429, 'rate_limited'],
  [503, 502, 'upstream_error'],
]) {
  test(`Groq ${providerStatus}: respuesta controlada sin datos crudos`, async (t) => {
    const logs = t.mock.method(console, 'error', () => {});
    t.mock.method(globalThis, 'fetch', async () => Response.json({
      error: { message: `Detalle privado ${email} ${syntheticKey}` },
    }, { status: providerStatus }));
    const res = await callTutor({ message: 'Como se dice hola?' });
    assert.equal(res.statusCode, expectedStatus);
    assert.equal(res.body.code, expectedCode);
    assert.ok(!JSON.stringify(res.body).includes(email));
    assert.ok(!JSON.stringify(res.body).includes(syntheticKey));
    assert.deepEqual(logs.mock.calls.map(({ arguments: args }) => args), [
      ['Groq respondio', providerStatus, expectedCode],
    ]);
    assert.ok(res.elapsedMs <= 25_000);
    t.diagnostic(`Respuesta del handler: ${res.elapsedMs.toFixed(1)} ms`);
  });
}

test('el timeout real del proxy interrumpe al proveedor simulado', { timeout: 27_000 }, async (t) => {
  const logs = t.mock.method(console, 'error', () => {});
  t.mock.method(globalThis, 'fetch', (_, { signal }) => new Promise((_, reject) => {
    signal.addEventListener('abort', () => reject(new DOMException(email, 'TimeoutError')), { once: true });
  }));
  const res = await callTutor({ message: 'Como se dice hola?' });
  assert.equal(res.statusCode, 504);
  assert.equal(res.body.code, 'timeout');
  assert.ok(!JSON.stringify(res.body).includes(email));
  assert.deepEqual(logs.mock.calls.map(({ arguments: args }) => args), [
    ['Fallo llamando a Groq:', 'timeout'],
  ]);
  assert.ok(res.elapsedMs >= 19_000 && res.elapsedMs <= 25_000);
  t.diagnostic(`Respuesta del handler: ${res.elapsedMs.toFixed(1)} ms`);
});

'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { createHandler } = require('./adapter');
const chatbot = require('../../../api/chatbot');

const event = (method, body, extra = {}) => ({
  requestContext: { http: { method } },
  headers: { origin: 'https://aws.apugo.lat', host: 'x.execute-api.us-east-2.amazonaws.com' },
  body,
  ...extra,
});

test.before(() => {
  process.env.PUBLIC_ORIGIN = 'https://aws.apugo.lat';
  process.env.GROQ_API_KEY = 'synthetic-tutor-key';
});
test.after(() => {
  delete process.env.PUBLIC_ORIGIN;
  delete process.env.GROQ_API_KEY;
});

test('responde al mensaje, tambien en base64', async (t) => {
  t.mock.method(globalThis, 'fetch', async () => Response.json({
    choices: [{ message: { content: 'Allinllachu' } }],
  }));
  const body = JSON.stringify({ message: 'hola' });
  const base64 = Buffer.from(body).toString('base64');
  for (const e of [event('POST', body), event('POST', base64, { isBase64Encoded: true })]) {
    const r = await createHandler(chatbot)(e);
    assert.equal(r.statusCode, 200);
    assert.deepEqual(JSON.parse(r.body), { reply: 'Allinllachu' });
    assert.equal(r.headers['Access-Control-Allow-Origin'], 'https://aws.apugo.lat');
  }
});

test('conserva preflight, metodo invalido y origen ajeno', async () => {
  const run = createHandler(chatbot);
  assert.equal((await run(event('OPTIONS'))).statusCode, 204);
  assert.equal((await run(event('GET'))).statusCode, 405);
  const foreign = event('POST', '{}');
  foreign.headers.origin = 'https://otro.example';
  assert.equal((await run(foreign)).statusCode, 403);
});

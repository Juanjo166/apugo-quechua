'use strict';

/**
 * Traduce un evento de API Gateway (HTTP API v2) al contrato (req, res) de
 * Vercel, para que AWS y Vercel compartan api/chatbot.js sin duplicarlo.
 */
function createHandler(handler, prepare = async () => {}) {
  return async (event) => {
    await prepare();
    const body = event.isBase64Encoded
      ? Buffer.from(event.body || '', 'base64').toString('utf8')
      : event.body;
    const result = { statusCode: 200, headers: {}, body: '' };
    const res = {
      setHeader(name, value) { result.headers[name] = value; },
      status(code) { result.statusCode = code; return res; },
      json(data) {
        result.headers['Content-Type'] = 'application/json; charset=utf-8';
        result.body = JSON.stringify(data);
      },
      end() {},
    };
    await handler(
      { method: event.requestContext.http.method, headers: event.headers || {}, body }, res);
    return result;
  };
}

module.exports = { createHandler };

'use strict';

/**
 * Proxy serverless entre la app Flutter y la API de Groq.
 *
 * Existe para que la GROQ_API_KEY no viaje nunca al cliente. Sin dependencias
 * npm: el installCommand de vercel.json es 100% de Flutter y no ejecuta
 * `npm install`, asi que aqui solo se usa `fetch`, global desde Node 18.
 *
 * Variables de entorno (Vercel -> Project Settings -> Environment Variables):
 *   GROQ_API_KEY   obligatoria
 *   PUBLIC_ORIGIN  dominio de produccion, para CORS (ej. https://apugo.vercel.app)
 *   GROQ_MODEL     opcional; Groq depreca identificadores cada cierto tiempo
 *
 * Contrato:
 *   POST { message: string, history: [{role, content}], context: {...} }
 *   200  { reply: string }
 *   err  { error: string, code: string }
 */

const { buildSystemPrompt } = require('./_prompt');
const { isAllowedOrigin, resolveAllowOrigin } = require('./_cors');

const GROQ_URL = 'https://api.groq.com/openai/v1/chat/completions';

// Groq retira modelos con regularidad: llama-3.3-70b-versatile quedo fuera de
// servicio el 2026-08-16 y tumbo el tutor sin que cambiara nada del codigo.
// Por eso el modelo se puede sustituir desde GROQ_MODEL, sin desplegar.
const DEFAULT_MODEL = 'openai/gpt-oss-120b';

const MAX_MESSAGE_CHARS = 500;
const MAX_HISTORY_MESSAGES = 10;
const MAX_TOKENS = 500;
const UPSTREAM_TIMEOUT_MS = 20000;

// Limitador por IP, best effort: las funciones serverless no comparten memoria
// entre instancias, asi que esto solo frena rafagas dentro de una instancia
// caliente. No es una defensa real, solo evita el spam trivial.
const RATE_LIMIT_WINDOW_MS = 60000;
const RATE_LIMIT_MAX_REQUESTS = 20;
const recentRequests = new Map();

function isRateLimited(ip) {
  const now = Date.now();
  const hits = (recentRequests.get(ip) || []).filter(
    (t) => now - t < RATE_LIMIT_WINDOW_MS
  );
  hits.push(now);
  recentRequests.set(ip, hits);

  // Poda para que el Map no crezca sin limite en una instancia de larga vida.
  if (recentRequests.size > 500) {
    for (const [key, times] of recentRequests) {
      if (times.every((t) => now - t >= RATE_LIMIT_WINDOW_MS)) {
        recentRequests.delete(key);
      }
    }
  }

  return hits.length > RATE_LIMIT_MAX_REQUESTS;
}

/** Entorno que necesita la decision de CORS (ver _cors.js). */
function corsEnv(req) {
  return {
    host: req.headers.host,
    publicOrigin: process.env.PUBLIC_ORIGIN,
    vercelUrl: process.env.VERCEL_URL,
    branchUrl: process.env.VERCEL_BRANCH_URL,
  };
}

function applyCors(req, res) {
  const origin = req.headers.origin;
  const env = corsEnv(req);

  res.setHeader('Access-Control-Allow-Origin', resolveAllowOrigin(origin, env));
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  res.setHeader('Access-Control-Max-Age', '86400');

  return isAllowedOrigin(origin, env);
}

function fail(res, status, code, error) {
  res.status(status).json({ code, error });
}

/** Normaliza el historial: solo roles validos, textos recortados, tope de turnos. */
function sanitizeHistory(history) {
  if (!Array.isArray(history)) return [];

  return history
    .filter(
      (m) =>
        m &&
        (m.role === 'user' || m.role === 'assistant') &&
        typeof m.content === 'string' &&
        m.content.trim().length > 0
    )
    .slice(-MAX_HISTORY_MESSAGES)
    .map((m) => ({
      role: m.role,
      content: m.content.trim().slice(0, MAX_MESSAGE_CHARS),
    }));
}

module.exports = async function handler(req, res) {
  const originAllowed = applyCors(req, res);

  if (req.method === 'OPTIONS') {
    res.status(204).end();
    return;
  }

  if (req.method !== 'POST') {
    fail(res, 405, 'method_not_allowed', 'Metodo no permitido.');
    return;
  }

  // No es seguridad real (un cliente fuera del navegador puede falsificar el
  // header), pero corta el uso desde otras webs y bots simples.
  if (!originAllowed && req.headers.origin) {
    fail(res, 403, 'forbidden_origin', 'Origen no permitido.');
    return;
  }

  const ip =
    (req.headers['x-forwarded-for'] || '').split(',')[0].trim() || 'desconocida';
  if (isRateLimited(ip)) {
    fail(
      res,
      429,
      'rate_limited',
      'Has enviado muchos mensajes seguidos. Espera un momento.'
    );
    return;
  }

  if (!process.env.GROQ_API_KEY) {
    fail(res, 500, 'config_error', 'El tutor no esta configurado todavia.');
    return;
  }

  const body = typeof req.body === 'string' ? safeParse(req.body) : req.body;
  const message =
    body && typeof body.message === 'string' ? body.message.trim() : '';

  if (!message) {
    fail(res, 400, 'bad_request', 'No pude entender tu mensaje.');
    return;
  }
  if (message.length > MAX_MESSAGE_CHARS) {
    fail(
      res,
      400,
      'message_too_long',
      `Tu mensaje es muy largo (maximo ${MAX_MESSAGE_CHARS} caracteres).`
    );
    return;
  }

  const messages = [
    { role: 'system', content: buildSystemPrompt(body.context) },
    ...sanitizeHistory(body.history),
    { role: 'user', content: message },
  ];

  try {
    const upstream = await fetch(GROQ_URL, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${process.env.GROQ_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model: process.env.GROQ_MODEL || DEFAULT_MODEL,
        messages,
        max_tokens: MAX_TOKENS,
        temperature: 0.6,
      }),
      signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
    });

    if (upstream.status === 429) {
      fail(
        res,
        429,
        'rate_limited',
        'Hay muchas consultas ahora mismo. Espera un momento e intentalo de nuevo.'
      );
      return;
    }

    if (!upstream.ok) {
      const detail = await upstream.text().catch(() => '');
      console.error('Groq respondio', upstream.status, detail.slice(0, 500));

      // Distinguir la causa evita tener que leer los logs de Vercel para
      // saber si hay que rotar la clave o cambiar de modelo.
      if (upstream.status === 401 || upstream.status === 403) {
        fail(
          res,
          502,
          'auth_error',
          'La clave del tutor no es valida. Revisa GROQ_API_KEY en Vercel.'
        );
        return;
      }

      if (upstream.status === 404 || /decommissioned|deprecated/i.test(detail)) {
        fail(
          res,
          502,
          'model_error',
          'El modelo del tutor ya no esta disponible. Actualiza GROQ_MODEL en Vercel.'
        );
        return;
      }

      fail(
        res,
        502,
        'upstream_error',
        'El tutor no esta disponible. Intentalo en unos minutos.'
      );
      return;
    }

    const data = await upstream.json();
    const reply =
      data &&
      data.choices &&
      data.choices[0] &&
      data.choices[0].message &&
      typeof data.choices[0].message.content === 'string'
        ? data.choices[0].message.content.trim()
        : '';

    if (!reply) {
      fail(res, 502, 'empty_reply', 'El tutor no supo que responder. Reformula tu pregunta.');
      return;
    }

    res.status(200).json({ reply });
  } catch (err) {
    const timedOut = err && (err.name === 'TimeoutError' || err.name === 'AbortError');
    console.error('Fallo llamando a Groq:', err && err.message);

    if (timedOut) {
      fail(res, 504, 'timeout', 'El tutor tardo demasiado en responder.');
      return;
    }

    fail(res, 502, 'upstream_error', 'No pude contactar con el tutor. Revisa tu conexion.');
  }
};

function safeParse(raw) {
  try {
    return JSON.parse(raw);
  } catch (_) {
    return null;
  }
}

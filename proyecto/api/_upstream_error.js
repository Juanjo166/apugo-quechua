'use strict';

/**
 * Traduce un fallo de Groq a un codigo propio y a un mensaje en espanol.
 *
 * Se apoya en el `code` que Groq envia en el cuerpo, no en el status HTTP:
 * clasificar por status agrupaba 401 y 403 bajo "clave invalida", y 403 tambien
 * aparece por cuota agotada, permisos o terminos del modelo sin aceptar. El
 * mensaje resultante acusaba a la clave cuando la clave era correcta.
 *
 * El detalle de Groq se propaga porque describe un problema de configuracion
 * del despliegue ("Invalid API Key", "model decommissioned") y no contiene
 * secretos. Se recorta para no reenviar payloads largos.
 *
 * Los archivos de api/ que empiezan por "_" no se publican como rutas.
 */

const MAX_DETAIL_CHARS = 160;

/** Extrae `error.code` y `error.message` del cuerpo, sea JSON o texto. */
function parseUpstreamBody(body) {
  if (typeof body !== 'string' || body.trim() === '') {
    return { code: '', message: '' };
  }

  try {
    const parsed = JSON.parse(body);
    const error = parsed && parsed.error;
    if (error && typeof error === 'object') {
      return {
        code: typeof error.code === 'string' ? error.code : '',
        message: typeof error.message === 'string' ? error.message : '',
      };
    }
  } catch (_) {
    // Groq puede devolver texto plano ante fallos de infraestructura.
  }

  return { code: '', message: body };
}

function shorten(text) {
  const clean = String(text || '').replace(/\s+/g, ' ').trim();
  if (!clean) return '';
  return clean.length > MAX_DETAIL_CHARS
    ? `${clean.slice(0, MAX_DETAIL_CHARS)}...`
    : clean;
}

/**
 * @param {number} status  status HTTP de Groq
 * @param {string} body    cuerpo crudo de la respuesta
 * @returns {{code: string, error: string}}
 */
function classifyUpstreamError(status, body) {
  const { code, message } = parseUpstreamBody(body);
  const haystack = `${code} ${message}`.toLowerCase();
  const detail = shorten(message);
  const suffix = detail ? ` (Groq: ${detail})` : '';

  // La cuota se comprueba antes que la autenticacion: agotarla puede devolver
  // 401 o 403, y culpar a la clave manda a rotar una clave que esta bien.
  if (
    /rate_limit|too many requests|quota|tokens per|tpm|rpm/.test(haystack) ||
    status === 429
  ) {
    return {
      code: 'rate_limited',
      error:
        'Se alcanzo el limite de uso del tutor. Espera unos minutos e intentalo de nuevo.' +
        suffix,
    };
  }

  if (/decommission|deprecat|model_not_found|does not exist|no such model/.test(haystack) ||
      status === 404) {
    return {
      code: 'model_error',
      error:
        'El modelo del tutor ya no esta disponible. Actualiza GROQ_MODEL en Vercel.' +
        suffix,
    };
  }

  if (/invalid_api_key|invalid api key|authentication|unauthorized/.test(haystack) ||
      status === 401) {
    return {
      code: 'auth_error',
      error: 'La clave del tutor no es valida. Revisa GROQ_API_KEY en Vercel.' + suffix,
    };
  }

  // 403 sin mas pistas: permisos, region o terminos del modelo sin aceptar.
  // No se afirma que la clave sea invalida.
  if (status === 403) {
    return {
      code: 'forbidden_upstream',
      error:
        'Groq rechazo la peticion. Revisa en console.groq.com si la cuenta tiene ' +
        'acceso al modelo o si hay que aceptar sus terminos.' + suffix,
    };
  }

  return {
    code: 'upstream_error',
    error: 'El tutor no esta disponible. Intentalo en unos minutos.' + suffix,
  };
}

module.exports = { classifyUpstreamError, parseUpstreamBody, shorten };

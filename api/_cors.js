'use strict';

/**
 * Decision de origen permitido para /api/chatbot.
 *
 * Aislada y pura para poder testearla: es la comprobacion que, mal hecha,
 * bloquea entornos enteros. La primera version solo aceptaba PUBLIC_ORIGIN y
 * devolvia 403 en todos los previews de Vercel, porque cada deployment recibe
 * un host distinto que nunca coincide con el dominio de produccion.
 *
 * Los archivos de api/ que empiezan por "_" no se publican como rutas.
 */

/** Cualquier puerto: `flutter run -d chrome` elige uno aleatorio cada vez. */
const LOCALHOST = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/;

/**
 * @param {string|undefined} origin  cabecera Origin de la peticion
 * @param {object} env
 * @param {string} [env.host]          cabecera Host (el propio deployment)
 * @param {string} [env.publicOrigin]  PUBLIC_ORIGIN
 * @param {string} [env.vercelUrl]     VERCEL_URL, inyectada por Vercel
 * @param {string} [env.branchUrl]     VERCEL_BRANCH_URL, solo en previews
 */
function isAllowedOrigin(origin, env) {
  if (!origin) return false;

  const { host, publicOrigin, vercelUrl, branchUrl } = env || {};

  // Mismo origen: la app y la funcion se sirven del mismo deployment. Cubre
  // produccion, cualquier preview y dominios propios sin configurar nada.
  if (host && origin === `https://${host}`) return true;
  if (host && origin === `http://${host}`) return true;

  if (publicOrigin && origin === publicOrigin) return true;
  if (vercelUrl && origin === `https://${vercelUrl}`) return true;
  if (branchUrl && origin === `https://${branchUrl}`) return true;

  return LOCALHOST.test(origin);
}

/** Origen que se devuelve en Access-Control-Allow-Origin. */
function resolveAllowOrigin(origin, env) {
  if (isAllowedOrigin(origin, env)) return origin;

  const { host, publicOrigin } = env || {};
  if (publicOrigin) return publicOrigin;
  return host ? `https://${host}` : '';
}

module.exports = { isAllowedOrigin, resolveAllowOrigin };

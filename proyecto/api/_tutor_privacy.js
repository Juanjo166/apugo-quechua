'use strict';

function redactPersonalData(text) {
  return text
    .replace(/[\p{L}\p{N}._%+-]+@[\p{L}\p{N}.-]+\.[\p{L}]{2,}/gu, '[correo oculto]')
    .replace(/\b(DNI)\s*(?::|#|-)?\s*\d{8}\b/gi, '$1 [numero oculto]')
    .replace(/(?<![\p{L}\d])(?:\+51[ -]?)?9\d{2}[ -]?\d{3}[ -]?\d{3}(?![\p{L}\d])/gu, '[telefono oculto]');
}

module.exports = { redactPersonalData };

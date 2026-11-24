# Evidencia T02 / V02: API del catalogo

Fecha: 2026-11-11. Base Git 66c35e4 mas cambios locales. Entorno:
Node 24, NestJS y PostgreSQL 17 del Compose aislado apugo-sdd002.

GET /api/v1/catalog/lessons lee course_lessons con proyeccion explicita,
orden por ID y verificacion de las 30 entradas. No requiere Firebase, no
consulta usuarios y no admite query. El contrato se publica en OpenAPI.

| Comprobacion | Resultado |
|---|---|
| npm run lint y npm run build | Correctos |
| npm test | 21 aprobadas; OpenAPI validado y respuestas HTTP 200/400/500/503 verificadas con repositorio simulado |
| npm run test:integration | 21 aprobadas segun node:test (incluidos grupos padre) contra PostgreSQL aislado |
| Lectura SQL real sin Bearer | 200, 30 filas iguales al fixture, solo id/unit/title/subtitle y no-store |
| CORS y proteccion de cuenta | Origen permitido y preflight correctos; origen ajeno sin permiso; me sin Bearer sigue en 401 |
| Query inesperada | 400 bad_request |
| Tabla ausente o sin una de las 30 filas | 503 catalog_unavailable, sin devolver datos parciales |
| Conexion SQL rechazada | 503 database_unavailable; liveness sigue en 200 |
| Errores | Envelope comun, no-store y requestId correlacionado; fallo inesperado simulado se sanitiza |

Las integraciones crean y retiran esquemas de prueba, sin tocar datos
existentes. AC-02 y AC-03 verificados. No se desplego ni se modifico Flutter.
El cliente Flutter optativo corresponde a T03.

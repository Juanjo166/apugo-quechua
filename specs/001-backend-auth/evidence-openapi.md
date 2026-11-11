# Evidencia T09: contrato OpenAPI

Fecha: 2026-11-09. Base Git: 977d6ff mas cambios locales sin commit.
Entorno: Windows/PowerShell, Node 24.19.0, npm 11.17.0, NestJS 12.4.0, Docker Desktop Linux,
PostgreSQL 17. El contrato sigue OpenAPI 3.0.3.

## Implementacion

- backend/openapi.json: salud, bootstrap, me y el propio contrato publico.
- GET /openapi.json publica exactamente el archivo versionado y lleva no-store.
- La imagen Docker empaqueta el contrato; no se genera desde variables secretas.
- Seguridad Bearer Firebase, rutas publicas explicitas, UUID, roles, fecha UTC,
  body opcional vacio, ausencia de selectores query, errores y correlacion.
- Ejemplos sinteticos sin credenciales, tokens, emails ni UID personales.
- Swagger Parser 13.1.0, Ajv 8.20.0 y ajv-formats 3.0.1 fijados en desarrollo
  y lockfile. No se agregan al runtime de produccion.

## Verificacion ejecutada

| Comando / comprobacion | Resultado |
|---|---|
| npm test | 20 aprobadas: 16 anteriores y 4 nuevas de contrato |
| npm run lint | Sin incidencias, incluidos los tests de contrato |
| npm run build | Correcto |
| docker compose up -d --build --wait | API y PostgreSQL saludables |
| docker compose exec -T -e TEST_DATABASE_URL=postgresql://apugo:apugo-local-only@postgres:5432/apugo backend npm run test:integration | 17 aprobadas, incluidos grupos padre |
| GET /openapi.json dentro del contenedor, sin Bearer | 200, no-store, 5 operaciones; JSON identico al artefacto |
| npm install con versiones fijadas | Auditoria de 273 paquetes sin vulnerabilidades reportadas |

La URL local de pruebas es la de compose.yaml; las integraciones crean y
eliminan exclusivamente esquemas sinteticos aislados. No requieren credenciales
Firebase ni modifican cuentas o progreso reales.

Las cuatro pruebas nuevas comprueban estructura OpenAPI y referencias locales,
ejemplos, coincidencia de rutas/metodos NestJS, rechazo de roles/UUID/fechas y
campos privados, y respuestas HTTP reales ante 200/400/401/403/404/500/503.
Verifican tambien mensajes de error contra ejemplos, no-store y requestId.
Esos escenarios HTTP usan identidad y persistencia simuladas explicitamente;
la regresion SQL se ejecuta aparte contra PostgreSQL real.

## Limites y estado

No se incorporo Swagger UI, ni despliegue remoto, ni autenticacion Firebase
real. La comprobacion de estructura no reemplaza los escenarios V04/V06.
No se ejecutaron pruebas Flutter en T09 porque no se modifico codigo Flutter;
la evidencia de T08 registra 96 pruebas y analisis limpio.

T01-T09 implementadas. SDD-001 pasa a en verificacion, no completada.
Pendientes: V04, V06, consolidacion V07, CI V08 y criterios de cierre.
La capacidad de 500 usuarios, Redis, CDN y produccion siguen fuera de alcance.

# Evidencia parcial: backend y PostgreSQL local

Fecha: 2026-11-09. Base Git: 977d6ff mas cambios locales sin commit.
Entorno: Windows, Docker Desktop con contenedores Linux; Node 24.19.0,
npm 11.17.0; NestJS 12.4.0 y TypeScript 5.9.3.
PostgreSQL: imagen postgres:17-bookworm. La resolucion de la imagen puede
variar al reconstruir; package-lock.json fija las dependencias npm.

## Resultados ejecutados

| Comando / comprobacion | Resultado |
|---|---|
| npm run build (backend) | Correcto en host y build Docker |
| npm run lint (backend) | Sin incidencias |
| npm test (backend) | 4/4: configuracion, entradas invalidas, produccion y HTTP/CORS con doble SQL |
| npm install / auditoria del lockfile actualizado | 0 vulnerabilidades informadas |
| docker compose config --quiet | Configuracion valida |
| docker compose up -d --build --wait | Backend y PostgreSQL saludables |
| npm run test:integration en contenedor con TEST_DATABASE_URL local | 1/1 contra SQL real; rollback y reutilizacion de conexiones |
| GET /health/live y /health/ready con SQL disponible | 200 y cuerpo status=ok |
| Detener PostgreSQL y consultar salud | live=200, ready=503 sin informacion interna |
| Restaurar PostgreSQL y repetir readiness | 200; ambos contenedores saludables |

La prueba HTTP del host requirio ejecucion fuera del aislamiento porque este
rechazaba conexiones localhost con EACCES. Paso al permitir conexiones locales.
Docker tambien requirio acceso al motor local.

Las herramientas de lint requerian minimatch afectado por GHSA-g3hv-75wg-m249.
Se fijo minimatch 11.0.1 mediante override; lint, pruebas, npm ci de Docker y
auditoria terminaron correctamente con ese parche.

## Reproduccion

Comandos y configuracion local: [backend/README.md](../../../backend/README.md).
La prueba SQL usa el comando de integracion de ese README. El ensayo de caida
detuvo solo postgres y lo restauro; no elimino volumenes. Flutter y Firebase
no se modificaron durante esta entrega.

## Limites

Esto acredita T01, T02 y parte de T06. No verifica AC-01/02 ni usuarios SQL:
todavia no existe app_users ni los endpoints bootstrap/me. Tampoco comprueba
Firebase Admin, CI/CD, persistencia de usuarios tras reinicio, Flutter conectado,
despliegue cloud o 500 usuarios. No se ejecutaron pruebas Flutter en esta etapa
porque no hubo cambios en su codigo ni dependencias.

SDD-001 sigue en implementacion. La siguiente tarea es T03: migracion app_users
y repositorio con aprovisionamiento idempotente y prueba concurrente.

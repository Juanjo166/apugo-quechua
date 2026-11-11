# Evidencia V08: integracion continua

Fecha: 2026-11-10. Base Git: 977d6ff mas cambios locales sin commit.
Workflow: [ApuGO CI](../../.github/workflows/ci.yml).

## Alcance

Se ejecuta en push, pull request y ejecucion manual. Dos jobs independientes:

- Flutter 3.41.4 / Dart 3.11.1: SDK verificado por revision, dependencias
  bloqueadas, analisis y pruebas.
- NestJS: Node fijado en backend/.nvmrc, npm ci, lint, compilacion, pruebas
  unitarias y OpenAPI, e integracion sobre PostgreSQL 17 desechable.

Se usan acciones oficiales fijadas por SHA, permisos de solo lectura y
checkout sin persistir credenciales. PostgreSQL tiene credenciales ficticias
y puerto asignado al job. No se usan secretos de Firebase o produccion.
El workflow no despliega ni acredita ejecucion de Flutter por plataforma.

## Validacion local

| Comprobacion | Resultado |
|---|---|
| actionlint 1.7.7 sobre ci.yml | Sin incidencias |
| flutter pub get --enforce-lockfile | Correcto |
| flutter analyze --no-pub | Sin incidencias |
| flutter test --no-pub | 96 aprobadas |
| npm test | 20 aprobadas |
| npm run test:integration en Compose local | 17 aprobadas, incluidos grupos padre |

Lint y compilacion de backend constan en [T09](evidence-openapi.md).
La validacion local no ejecuta los jobs de GitHub Actions. La primera
[ejecucion remota](https://github.com/Juanjo166/apugo-quechua/actions/runs/42929012288)
del commit a293c15 aprobo Flutter analysis and tests y NestJS and PostgreSQL
tests. Firebase real sigue pendiente en V04 y V06 real.

Para publicar SDD-001 por separado se conserva el codigo base de Flutter.
CI informa lints de nivel info sin bloquear por ellos; advertencias y errores
siguen siendo fatales. assets/audio/.gitkeep conserva el directorio declarado
en pubspec.yaml en un checkout limpio.

Validacion de la copia exacta preparada para publicar: 92 pruebas Flutter
aprobadas y analisis sin advertencias ni errores (71 avisos informativos
heredados). No incluye las pruebas locales de chatbot y corazones.

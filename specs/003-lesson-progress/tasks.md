# SDD-003: Tareas y evidencias

Estado: T01 a T05 verificadas. No se importo progreso real.

## Implementacion

- [x] T01: Crear migracion 003 con cabecera y filas, FK y restricciones.
  Verificar desde cero y sobre 001/002 en PostgreSQL aislado (PROG-01, AC-01).
- [x] T02: Definir fixtures sinteticos y normalizador, incluyendo practicas
  historicas, valores ausentes y errores (PROG-02/03, AC-02/03).
- [x] T03: Implementar importador local transaccional, revision, no-op,
  conflicto y concurrencia, sin tocar Firebase ni XP (PROG-04/06, AC-03/04).
- [x] T04: Implementar GET privado y OpenAPI, con cuenta activa y aislamiento
  por usuario (PROG-05, AC-05).
- [x] T05: Comparar la proyeccion con un fixture Flutter, verificar regresion
  y CI y documentar limites para el corte futuro (AC-06).

## Cierre

- [x] V01: Migraciones validas y paridad de fixtures con base aislada.
- [x] V02: Idempotencia, revisiones fuera de orden, conflicto y rollback probados.
- [x] V03: Contrato HTTP y lectura propia verificados sin acceso a produccion.
- [x] V04: Evidencia CI y confirmacion de que Flutter y Firestore mantienen
  el flujo activo; no se acredita migracion real ni duplicacion de escrituras.

T01: `npm run build` y `npm run test:integration` contra PostgreSQL 17 en
Docker Compose, con esquemas de prueba independientes: 22 pruebas aprobadas.
Se verificaron instalacion limpia, actualizacion desde 001/002 sin cambios en
cuentas y catalogo, reejecucion, referencias y restricciones.

T02: `npm run lint`, `npm run build` y `npm test`: 27 pruebas aprobadas,
incluidas seis del normalizador. Sin conexiones a Firebase o PostgreSQL.

T03: `npm run lint`, `npm run build`, `npm test` (28 aprobadas) y
`npm run test:integration` (27 aprobadas en PostgreSQL 17 aislado). La CLI
rechazo la ejecucion sin confirmacion y devolvio `applied` y luego `unchanged`
con el mismo fixture. No se uso Firebase.

T04: `npm run lint`, `npm run build`, `npm test` (28 aprobadas) y
`npm run test:integration` (28 aprobadas en PostgreSQL 17 aislado). Verificada
la lectura HTTP de dos cuentas distintas, rechazo de selectores, `200` con
copia vacia, `404` sin copia y respuestas conformes a OpenAPI. Identidad simulada.

T05 local: Flutter con dependencias bloqueadas, analisis sin errores ni
advertencias y 114 pruebas aprobadas; NestJS con lint, build, 28 pruebas
unitarias y de contrato, y 28 de integracion en PostgreSQL 17 aislado.
Flutter y el GET de NestJS se comprobaron contra el mismo resultado esperado.
No se conecto a Firebase ni se modifico el flujo activo de Flutter.

T05 remoto: [GitHub Actions 43127159104](https://github.com/Juanjo166/apugo-quechua/actions/runs/43127159104)
aprobo Flutter y NestJS/PostgreSQL en `d2a2208` de
`codex/sdd-003-lesson-progress`. La rama no se fusiono a `main`.

Siguiente: especificar el corte de escritura y sus recompensas idempotentes.
No activar la copia SQL en Flutter como parte de SDD-003.

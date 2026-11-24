# SDD-005: Tareas y evidencias

Estado: T01 a T05 verificadas; cerrada como ensayo, sin corte real.

- [x] T01: Extraer el escritor comun de saldo y conservar el comportamiento,
  recibos y compatibilidad SQL de lecciones de SDD-004. Probar regresion,
  cambios de semana y rollback (XP-01/05).
- [x] T02: Definir fixtures versionados y persistencia aditiva para practica y
  dialogo; fijar ventanas de contrarreloj, tope combinado y conciliacion inicial
  con pruebas de dominio e integracion (XP-02/03/04/05/07).
- [x] T03: Implementar confirmaciones, recibos y API privada de practica y
  dialogo. Probar reenvios, carrera por tope, intento ajeno y concurrencia con
  lecciones bajo el mismo saldo (XP-01 a XP-05).
- [x] T04: Implementar la consulta de ranking y su contrato OpenAPI; probar
  visibilidad despues del commit, rollback, cambio de semana, empates, privacidad
  y planes de consulta (XP-06).
- [x] T05: Ejecutar ensayo mixto con cliente sintetico, comparar saldo inicial
  mas recibos contra ranking y saldos finales, registrar CI y barreras para
  produccion. No cambiar la fuente activa (XP-07).

T01: `npm run lint`, `npm run build`, `npm test` (37 aprobadas) y
`npm run test:integration` (42 aprobadas) en PostgreSQL 17 aislado. Se
verificaron saldos `BIGINT` exactos, reenvio, cambio de semana, aislamiento
por cuenta y rollback. El ensayo SDD-004 paso con Firestore Emulator
en loopback en un puerto alternativo; no se cambiaron reglas publicadas.

T02: `npm run lint`, `npm run build`, `npm test` (41 aprobadas) y
`npm run test:integration` (43 aprobadas) en PostgreSQL 17 aislado.
Se verificaron puntuacion por modo, tope compartido, ventanas de juego y
confirmacion, upgrade desde 004, paridad de saldos y recibos, y rechazo de
revision incompatible, reinscripcion y registros duplicados. No se uso Firebase.

T03: `npm run lint`, `npm run build`, `npm test` (41 aprobadas) y
`npm run test:integration` (48 aprobadas) en PostgreSQL 17 aislado. El ensayo
HTTP con identidad simulada comprobo tope de 200 en concurrencia con leccion
y dialogo, recibos idempotentes, aislamiento, acuses de contrarreloj,
reinicio diario de Lima y rollback tras un fallo al insertar el recibo.

T04: `npm run lint`, `npm run build`, `npm test` (41 aprobadas) y
`npm run test:integration` (53 aprobadas) en PostgreSQL 17 aislado. La API
mostro solo saldos confirmados, preservo `BIGINT` exactos, filtro la semana
en Lima y no expuso UID ni ID interno. `EXPLAIN` uso los indices de ambos
periodos con perfiles sinteticos. Sin Firebase, despliegue ni prueba de carga.

T05 local: [escenario, conciliacion y barreras](rehearsal.md).
`npm run lint`, `npm run build`, `npm test` (41 aprobadas) y
`npm run test:integration` (54 aprobadas) en PostgreSQL 17 aislado. Los siete
recibos HTTP coinciden con los SQL; el saldo inicial mas los recibos coincide
con el saldo final y ambos rankings. Sin migracion de datos reales ni cambios
a Flutter, Firestore o reglas publicadas.

[GitHub Actions 43289501942](https://github.com/Juanjo166/apugo-quechua/actions/runs/43289501942)
aprobo Flutter, NestJS/PostgreSQL y el ensayo Firestore en `aff935f` de
`codex/sdd-005-shared-xp-ranking`. La rama no se fusiono a `main`.

# SDD-004: Tareas y evidencias

Estado: T01 a T05 verificadas; cerrada como ensayo, sin corte real.

- [x] T01: Fijar ejercicios sinteticos con IDs y version, la politica de
  puntuacion y las pruebas unitarias de secuencia, perfeccion, XP y calendario
  (CMP-01/02/05).
- [x] T02: Disenar y aplicar la migracion aditiva de intentos, progreso,
  recompensas y recibos. Sembrar y reconciliar saldos e historial sinteticos
  sin modificar SDD-003 (CMP-01/03/06).
- [x] T03: Implementar los casos de uso transaccionales; probar concurrencia,
  respuesta perdida, reenvio tras vencimiento, conflicto y rollback con
  PostgreSQL aislado (CMP-03/04/05).
- [x] T04: Agregar API privada, OpenAPI y cliente de prueba. Verificar aislamiento
  por cuenta, expiracion y recuperacion tras reinicio sin fallback (CMP-01/04).
- [x] T05: Ensayar barrera de escritores y recuperacion en entorno aislado;
  registrar inventario de escritores y consumidores, resultados de regresion
  y CI, y bloqueos pendientes para produccion (CMP-06/07).

T01: `npm run lint`, `npm run build` y `npm test` aprobados (36 pruebas,
ocho nuevas). Se verificaron secuencias validas e invalidas, perfeccion,
XP de repeticion y cambios de dia y semana en Lima. Sin Firebase ni SQL real.

T02: `npm run build` y `npm run test:integration` aprobados (32 pruebas)
en PostgreSQL 17 local aislado. Se verificaron instalacion limpia, upgrade
desde 003, reejecucion, paridad con el historial y saldo sinteticos,
rechazo de reinscripcion y unicidad del recibo. No se uso Firebase.

T03: `npm run lint`, `npm run build`, `npm test` (36 aprobadas) y
`npm run test:integration` (37 aprobadas en PostgreSQL 17 aislado). Diez
reenvios concurrentes devolvieron el mismo recibo y un solo premio. Se
verificaron intentos distintos, cambio de semana, recibo recuperado tras
vencer, conflicto y rollback por fallo al insertar el recibo. Sin Firebase.

T04: `npm run lint`, `npm run build`, `npm test` (37 aprobadas) y
`npm run test:integration` (41 aprobadas en PostgreSQL 17 aislado).
NestJS y HTTP reales con verificador simulado: rutas ausentes por defecto,
validacion, aislamiento por cuenta, limites y vencimiento. Tras perder la
respuesta, un proceso nuevo recupero el recibo desde el pendiente local,
sin otro premio ni fallback. No se uso Firebase real ni su emulador en T04.

T05 local: [ensayo e inventario](cutover-rehearsal.md). Firestore emulado
rechazo un lote encolado antes del bloqueo. PostgreSQL copio el saldo e
historial congelados, recupero el recibo tras la pausa y no duplico XP.
Se confirmo que un escritor privilegiado no queda bloqueado por las reglas.
Sin despliegue, datos de usuarios ni cambios en el flujo activo.

Regresion local: `npm run lint`, `npm run build`, `npm test` (37 aprobadas),
`npm run test:integration` (41 aprobadas) y `npm run test:cutover` desde
`tools/rules-tests` (1 aprobada). [GitHub Actions 43162012342](https://github.com/Juanjo166/apugo-quechua/actions/runs/43162012342)
aprobo Flutter y NestJS/PostgreSQL, incluido el ensayo, en `736166f` de
`codex/sdd-004-lesson-completion`. La rama no se fusiono a `main`.

Siguiente paso recomendado: especificar un unico escritor de XP para
practicas y dialogos y una proyeccion autorizada para el ranking. No habilitar
el ensayo en produccion.

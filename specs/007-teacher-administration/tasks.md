# SDD-007: Tareas y evidencias

Estado: T01 a T05 completadas. T06 con ensayo local aprobado; CI remoto pendiente.
El despliegue queda fuera del alcance.

- [x] T01: Cerrar contratos OpenAPI, esquema SQL aditivo, reglas de
  concurrencia, activacion local y fixtures. Trazar DOC-01 a DOC-04,
  ADM-01 a ADM-03 y QA-01 antes de implementar rutas.
- [x] T02: Implementar permisos, grupos, cuentas y auditoria.
  Probar limites de alcance, retiro de permisos y rollback (ADM-01 a ADM-03).
- [x] T03: Implementar autoria, orden, revisiones y publicacion de
  lecciones/recursos/actividades del piloto (DOC-01).
- [x] T04: Implementar evaluaciones y reportes sobre datos SQL.
  Probar versionado, aislamiento, reenvio y ausencia de cambios de XP
  (DOC-02 a DOC-04).
- [x] T05: Integrar pantallas Flutter para profesor, administrador y
  estudiante; probar estados y cambio de cuenta (DOC-01 a DOC-04, ADM-01 a ADM-03).
- [ ] T06: Ensayar recorridos completos en Chrome y Android Emulator
  y registrar CI y limites para produccion (QA-01).

## Evidencia de T01

- `node specs/007-teacher-administration/validate-contract.cjs` desde la
  raiz, con dependencias del backend: 14 rutas OpenAPI y fixture verificados.
- PostgreSQL local: migracion 001 mas el borrador crearon 9 tablas en un
  esquema aislado dentro de una transaccion revertida al final. No se aplico
  ninguna migracion permanente ni se ejecutaron pruebas HTTP del modulo.

## Evidencia de T02

- Migracion aditiva 007, contrato separado de las rutas T02 y
  [guia del piloto local](local-pilot.md).
- Lint, compilacion, 43 pruebas unitarias/contrato y 59 de integracion
  aprobadas. HTTP y PostgreSQL comprobaron rutas desactivadas por defecto,
  CORS, alcance por grupo, inscripcion, concurrencia de dos administradores,
  auditoria paginada, rechazo de cursor ajeno y rollback si falla auditoria.
- En el stack local con Auth Emulator, la semilla se ejecuto dos veces y
  la misma cuenta admin obtuvo 200; el profesor obtuvo 403. No se uso
  Firestore ni se probaron pantallas Flutter o CI remoto de esta entrega.

## Evidencia de T03

- Migracion 008 y rutas privadas de contenido. Publicar conserva una
  revision inmutable; archivar bloquea nuevas ediciones y publicaciones.
- Lint, compilacion, 43 pruebas unitarias/contrato y 60 de integracion
  aprobadas. HTTP/SQL cubren aislamiento entre docentes, entradas invalidas,
  orden, paginacion, ediciones concurrentes y rechazo de UPDATE/DELETE
  sobre revisiones publicadas. La identidad de esta prueba es sintetica
  simulada; no se desplego ni se activo el catalogo del piloto.

## Evidencia de T04

- Migracion 009: asignaciones a revisiones publicadas y un resultado por
  estudiante y asignacion. El contrato servido incluye las 14 rutas funcionales.
- Lint, compilacion, 43 pruebas unitarias/contrato y 61 de integracion
  aprobadas. HTTP/SQL verifican que no se exponen claves de respuesta,
  reenvio concurrente sin duplicados, rechazo de otro contenido, revision
  fijada, aislamiento de grupos y retiro de acceso. El reporte distingue
  cero de ausencia de datos. Saldos XP y proyeccion permanecen intactos.
- Pruebas con identidades simuladas; sin Flutter, CI remoto ni despliegue.

## Evidencia de T05

- Flutter habilita un arranque explicito para el piloto. El rol se consulta
  en NestJS. El administrador gestiona cuentas y grupos y lee auditoria;
  el profesor edita y publica contenido, asigna revisiones y ve reportes;
  el estudiante entrega y consulta su resultado sin XP.
- Analisis dirigido limpio y 143 pruebas Flutter aprobadas (una exclusiva
  de Chrome omitida en VM), incluidas siete nuevas con transporte
  simulado: barreras de configuracion, refresco de token, respuestas
  tardias, cambio de cuenta con dialogo abierto, cuenta y auditoria,
  autoria/publicacion y reintento de una entrega.
- El recorrido con el stack real en Chrome y Android Emulator y el CI
  remoto corresponden a T06. No se publico ni se desplego el piloto.

T06: [ensayo integrado local en Chrome y Android](evidence-t06.md)
aprobado. Falta ejecutar CI sobre la revision de SDD-007.

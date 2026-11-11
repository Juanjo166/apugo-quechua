# SDD-001: Tareas y evidencias

Estado: en verificacion. Base local NestJS y PostgreSQL verificada el
2026-11-09. Rutas privadas e integracion Flutter implementadas; Firebase real y
demostracion integrada por plataforma pendientes.
Evidencia parcial: [base local](evidence-local-backend.md).

## Implementacion en orden

- [x] T01: Crear backend NestJS/TypeScript, version LTS de Node fijada, lockfile,
  lint y build. Revisar dependencias por capa (AUTH-01/03).
- [x] T02: Preparar PostgreSQL local con Compose, volumen, configuracion
  validada y ejemplos sin secretos. Agregar exclusiones de archivos secretos
  y salidas de build en Git (AC-13/14).
- [x] T03: Crear migracion de app_users, restricciones y repositorio inyectable;
  bootstrap atomico bajo concurrencia (AUTH-04/05, AC-01/02/04).
- [x] T04: Implementar IdentityVerifier de Firebase Admin, guard y mapeo de
  errores. Comprobar firma, proyecto, expiracion, revocacion y cuenta
  deshabilitada; acotar esperas (AUTH-02/07, AC-03/07).
- [x] T05: Implementar bootstrap y me, rechazo de body inesperado, estado
  inactivo, errores comunes, requestId y no-store (AC-05/06/14).
- [x] T06: Agregar liveness/readiness, CORS configurado, preflight y cierre
  ordenado del pool. Probar con SQL disponible e indisponible (AC-07/08).
- [x] T07: Crear token provider y cliente HTTP Flutter con timeout, refresco
  unico y seleccion explicita de modo legado/API (AUTH-10/11).
- [x] T08: Integrar preparacion API + perfil Firestore con estados visibles,
  reintento y descarte de resultados de otra cuenta (AC-09/10/11/12).
- [x] T09: Publicar contrato OpenAPI consistente con spec.md; validar tipos,
  ejemplos, codigos y respuestas sin secretos.

## Verificacion necesaria

- [x] V01: Unitarias de casos de uso, roles, estado y mapeo de errores con dobles
  inyectados. Etiquetar estos resultados como simulados.
- [x] V02: Integracion contra PostgreSQL real: migracion desde base vacia,
  bootstrap concurrente, persistencia tras reinicio y preservacion de roles.
- [x] V03: E2E HTTP: token ausente/invalido, bootstrap, me, body prohibido,
  cuenta inactiva, CORS y fallos de dependencias.
- [ ] V04: Proyecto Firebase de prueba: token real aceptado; token alterado,
  expirado, de otro proyecto y revocado rechazados; cuenta deshabilitada
  rechazada. Registrar metodo, ejecucion y resultado sin tokens.
- [x] V05: Flutter: timeout/503, refresco 401 exactamente una vez, cambio de
  cuenta pendiente, reintento y modo legado/API con pruebas automatizadas.
- [ ] V06: Demostracion integrada Flutter -> NestJS -> PostgreSQL en Web,
  Android y Windows. Documentar endpoints de desarrollo y resultados por plataforma.
- [ ] V07: Ejecutar analisis/tests Flutter y lint/build/tests backend; registrar
  versiones y comandos exactos. Conservar pruebas existentes en verde.
- [x] V08: Incorporar CI para verificaciones de backend y Flutter con base SQL
  desechable. Secretos de Firebase de prueba solo en entorno protegido;
  ninguna credencial necesaria para pruebas unitarias o revisiones externas.
  Workflow implementado; primera ejecucion en GitHub pendiente de publicacion.

## Evidencia y cierre

Por cada V registrar: fecha, revision Git, entorno/versiones, comando o pasos,
resultado esperado/obtenido, informe sin datos personales y AC cubiertos.

| Verificacion | Estado | Evidencia |
|---|---|---|
| Base de T01/T02 y salud de T06 | Verificada | evidence-local-backend.md; 4 pruebas y 1 integracion SQL |
| T03 y V02 | Verificadas | evidence-accounts.md; repositorio, concurrencia y reinicio real |
| T04 | Implementada y probada localmente | evidence-firebase-verifier.md; V04 real sigue pendiente |
| T05/T06 y V01/V03 | Verificadas localmente | evidence-private-endpoints.md; identidad simulada, HTTP/SQL reales |
| T07 y parte de V05/V07 | Verificadas con dobles | evidence-flutter-client.md; 84 pruebas en esa etapa; UI agregada en T08 |
| T08 y V05 | Verificadas con dobles y widgets | evidence-flutter-access.md; API/Firestore ordenados, reintento y sesion |
| T09 | Verificada localmente | evidence-openapi.md; contrato validado, HTTP, Docker y regresion SQL |
| V08 | Implementada; validacion local | [Evidencia CI](evidence-ci.md); primera ejecucion remota pendiente |
| V01-V08 completos | Pendiente | Las pruebas de esta etapa no verifican identidad |

- [ ] C01: Todos los AC-01 a AC-14 tienen evidencia; limitaciones explicitadas.
- [ ] C02: Actualizar OPENSPEC.md con comportamiento realmente implementado.
- [ ] C03: Registrar ADR de Firebase Auth en la documentacion academica cuando
  se trabaje en ese repositorio; no afirmar que ya se modifico remotamente.
- [ ] C04: Revisar diff para evitar cambios de datos o secretos y marcar SDD-001
  completada solo cuando las verificaciones obligatorias esten resueltas.

Rubrica: esta entrega aporta a 1-7, 12 y 14. No acredita DNS/CDN, Redis,
escalabilidad a 500 usuarios, informe final ni presentacion.

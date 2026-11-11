# SDD-001: Tareas y evidencias

Estado: cierre tecnico del alcance acordado. Base local NestJS y PostgreSQL verificada el
2026-11-09. Rutas privadas e integracion Flutter implementadas. Web y Android
verificados con emuladores y con Firebase real de pruebas. V04 ejecutada con
una excepcion de alcance documentada.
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
- [x] V04 (alcance acordado): token real aceptado; token alterado, expirado y
  revocado rechazados; cuenta deshabilitada rechazada. Se omite la ejecucion
  con un token real emitido por otro proyecto, sin marcar ese caso aprobado.
- [x] V05: Flutter: timeout/503, refresco 401 exactamente una vez, cambio de
  cuenta pendiente, reintento y modo legado/API con pruebas automatizadas.
- [x] V06 local: Demostracion integrada Flutter -> NestJS -> PostgreSQL en Web
  y Android, con Auth y Firestore emulados. Windows nativo fuera de alcance.
- [x] V06 real: Repetir el recorrido en Web y Android con un proyecto Firebase
  aislado de pruebas, sin reutilizar cuentas ni datos publicados.
- [x] V07: Ejecutar analisis/tests Flutter y lint/build/tests backend; registrar
  versiones y comandos exactos. Conservar pruebas existentes en verde.
- [x] V08: Incorporar CI para verificaciones de backend y Flutter con base SQL
  desechable. Secretos de Firebase de prueba solo en entorno protegido;
  ninguna credencial necesaria para pruebas unitarias o revisiones externas.
  Workflow implementado; primera ejecucion en GitHub aprobada.

## Evidencia y cierre

Por cada V registrar: fecha, revision Git, entorno/versiones, comando o pasos,
resultado esperado/obtenido, informe sin datos personales y AC cubiertos.

| Verificacion | Estado | Evidencia |
|---|---|---|
| Base de T01/T02 y salud de T06 | Verificada | evidence-local-backend.md; 4 pruebas y 1 integracion SQL |
| T03 y V02 | Verificadas | evidence-accounts.md; repositorio, concurrencia y reinicio real |
| T04 | Implementada y probada localmente | evidence-firebase-verifier.md; verificacion remota en V04 |
| V04 | Verificada con una excepcion | [Evidencia en apugo-pruebas](evidence-firebase-real.md); token real de otro proyecto omitido |
| V06 Web local | HTTP/SQL y recorrido Flutter verificados | [Prueba con emuladores](evidence-web-emulator.md) |
| V06 Web real | Recorrido confirmado en Chrome, incluido cierre y reingreso | [Evidencia en apugo-pruebas](evidence-web-firebase-test.md) |
| V06 Android real | Recorrido confirmado en Pixel 4, incluido cierre y reingreso | [Evidencia Android](evidence-android-firebase-test.md) |
| V06 Android local | APK demo, conectividad y recorrido Flutter verificados | [Prueba en Pixel 4](evidence-android-emulator.md) |
| T05/T06 y V01/V03 | Verificadas localmente | evidence-private-endpoints.md; identidad simulada, HTTP/SQL reales |
| T07 y parte de V05/V07 | Verificadas con dobles | evidence-flutter-client.md; 84 pruebas en esa etapa; UI agregada en T08 |
| T08 y V05 | Verificadas con dobles y widgets | evidence-flutter-access.md; API/Firestore ordenados, reintento y sesion |
| T09 | Verificada localmente | evidence-openapi.md; contrato validado, HTTP, Docker y regresion SQL |
| V07/V08 | Verificadas | [Evidencia CI](evidence-ci.md); Flutter, NestJS y PostgreSQL en GitHub |
| V01-V08 | Verificadas en el alcance acordado | [Matriz de cierre](closure.md), con excepcion V04 |

- [x] C01: AC-01 a AC-14 trazados a evidencia; excepcion de AC-03 explicita.
- [x] C02: OPENSPEC.md actualizado con comportamiento y limites reales.
- [x] C03: ADR de Firebase Auth documentado en design.md de este repositorio.
  Su incorporacion al repositorio academico queda como seguimiento separado.
- [x] C04: Alcance tecnico verificado y publicacion selectiva sin datos privados
  ni cambios ajenos a SDD-001.

Rubrica: esta entrega aporta a 1-7, 12 y 14. No acredita DNS/CDN, Redis,
escalabilidad a 500 usuarios, informe final ni presentacion.

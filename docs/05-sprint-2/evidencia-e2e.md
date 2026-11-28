# Ensayo E2E local de ApuGO

Fecha: 2026-11-27 (Lima). Copia local de ApuGO, Flutter Web debug en Chrome,
NestJS en loopback, Firebase emulado y PostgreSQL en Docker. Se usaron
cuentas de prueba, sin tocar datos ni credenciales de produccion.

## Piloto docente

| Paso | Resultado observado |
|---|---|
| Administracion | Inicio de sesion con Administracion A, consulta de `groupA` y visualizacion del evento `group.created` en auditoria. |
| Docente | Profesor A creo la evaluacion y la pregunta en Flutter, guardo el borrador, publico la revision y la asigno a `groupA`. |
| Alumno asignado | Estudiante A respondio y recibio `1/1`; al reabrir la evaluacion volvio a ver el recibo. La evaluacion no otorga XP. |
| Alumno externo al grupo | El listado no mostro la evaluacion. El ensayo por HTTP verifico tambien que el acceso directo responde `404`. |
| Reporte | Profesor A volvio al grupo, vio `1/1`, cerro sesion y regreso al formulario. PostgreSQL confirmo un unico recibo para la entrega. |

La corrida HTTP con `backend/test/teaching-pilot-e2e.manual.mjs` comprobo
el alta de un grupo, la auditoria, la prohibicion de acceso de un docente a
auditoria administrativa (`403`) y la entrega idempotente. La evaluacion
usada en Chrome se creo desde Flutter, no se preparo por HTTP.

La primera corrida visual detecto una pantalla roja por claves duplicadas
al abrir **Agregar pregunta**. Se separaron las claves de la opcion y del
selector de respuesta correcta. `flutter test --no-pub
test/teaching_pilot_test.dart` paso las ocho pruebas, incluida la regresion.
Se repitio la creacion y entrega en Chrome con la compilacion corregida.

## Aprendizaje del estudiante

| Paso | Resultado observado |
|---|---|
| Registro | Una cuenta nueva se registro desde Flutter. Auth Emulator y NestJS prepararon el acceso y Firestore el progreso inicial. |
| Leccion | Se resolvieron los ocho ejercicios de **Saludos**. Tras corregir el conteo, la pantalla mostro `8/8`, `100%` y `+160 XP` de la leccion. |
| Regreso al curso | **Continuar** volvio a Aprender, mostro `1 de 30` y dejo **Familia** como siguiente leccion. |
| Persistencia | Firestore confirmo la leccion completada y perfecta, con puntaje 160 y 210 XP totales: 160 de la leccion y 50 de dos logros. |
| Perfil, ranking y sesion | Se vio el total de 210 XP en el perfil y el ranking. Se cerro sesion y, al entrar de nuevo, reaparecieron la leccion completada y Familia como siguiente paso. |
| Practicar | Se abrio el menu con Contrarreloj y Repaso General. No se completaron ambos modos en esta corrida. |

La primera corrida mostro erroneamente `6/8` con ocho respuestas
correctas. Los ejercicios de ordenar palabras sumaban XP pero no aciertos.
Se unifico la evaluacion de respuestas y se repitio **Saludos** desde una
cuenta nueva, con `8/8` y confirmacion en Firestore.

## Limites de esta corrida

Se verificaron los recorridos principales en Chrome y el piloto por HTTP.
No se repitieron aqui los recorridos en Android ni se probo Groq real.
El [ensayo Android offline](../../proyecto/specs/008-offline-study.md) es
evidencia previa y separada. Esta corrida local no se ejecuto en GitHub
Actions ni en produccion.

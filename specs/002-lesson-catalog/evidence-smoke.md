# Evidencia T05: recorrido integrado del catalogo

Fecha: 2026-11-11. Base Git 66c35e4 mas los cambios SDD-002. Entorno:
Flutter 3.41.4 en copia aislada con dependencias de la rama publicada,
Chrome y Pixel 4 API 33, NestJS y PostgreSQL 17 del Compose apugo-sdd002.
Firebase Auth y Firestore emulados en demo-apugo. Sin cuentas ni datos reales.

## Recorrido ejecutado

Se ejecuto la misma prueba de integracion Flutter en ambos dispositivos,
con el punto de entrada demo y CATALOG_SOURCE=api. Se autentico una cuenta
sintetica y se fijo una leccion completada en su Firestore emulado. NestJS
uso el repositorio PostgreSQL real para leer el catalogo.

| Comprobacion | Chrome | Android |
|---|---|---|
| Aprender carga desde NestJS y muestra 1 de 30, siguiente Familia | Aprobada | Aprobada |
| Continuar abre LessonScreen con ID 2 y volver conserva el estado | Aprobada | Aprobada |
| Catalogo incompleto en el servidor de prueba da 503; Reintentar vuelve a consultar | Aprobada | Aprobada |
| Usar catalogo local muestra aviso y conserva 1 de 30, Familia y la sesion | Aprobada | Aprobada |

El fallo se inyecto solo en la instancia local de NestJS: el repositorio
real leyo 30 filas y un doble de prueba omitio la ultima de la respuesta.
La API devolvio catalog_unavailable, sin borrar filas ni cambiar el servidor
de produccion. Al finalizar, se restauro la lectura completa.
Se verifico luego por HTTP que el catalogo volvio a 30, me respondio 200 y
el perfil Firestore emulado conservaba solo la primera leccion completada.

## Reproduccion y limites

Usar los emuladores del [recorrido SDD-001](../001-backend-auth/evidence-web-emulator.md)
y el [PostgreSQL aislado de SDD-002](evidence-seed.md). Apuntar DATABASE_URL a
ese PostgreSQL y aplicar 001/002 con npm run migrate. Usar CATALOG_SOURCE=api
con API_BASE_URL=http://127.0.0.1:3002 en Web y http://10.0.2.2:3002 en Android.
En Android usar la variante debug apugoLocalEmulator. Con una cuenta ficticia,
completar la primera leccion, comprobar Familia, abrirla y regresar. Los
casos automatizados de 503 y respaldo tambien se ejecutan en la suite Flutter
normal y en las pruebas de integracion SQL del backend.

La prueba de dispositivos uso un ejecutor integration_test y un controlador de
fallos en build/sdd002-smoke y build/sdd002-catalog-smoke-api.mjs, temporales y
no incluidos en la aplicacion. No se modificaron las dependencias de trabajo.
Se prueba el recorrido con Firebase emulado; no se desplego ni se midio carga.
El workflow existente ejecuta las nuevas pruebas de repositorio, widgets,
contrato y PostgreSQL. La [ejecucion remota de 9e2a897](https://github.com/Juanjo166/apugo-quechua/actions/runs/43121328449)
aprobo ambos jobs en la rama codex/sdd-002-lesson-catalog. AC-08 y V04 verificados.

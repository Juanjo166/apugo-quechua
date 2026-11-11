# Evidencia T03: migraciones y cuentas PostgreSQL

Fecha: 2026-11-09. Base Git 977d6ff mas cambios locales sin commit.
Entorno: Docker Desktop Linux, Node 24.19.0, PostgreSQL 17, NestJS 12.4.0.

## Ejecuciones

| Verificacion | Resultado |
|---|---|
| npm run build | Correcto |
| npm run lint | Sin incidencias |
| npm test | 8 pruebas aprobadas; incluye 4 de casos de uso con dobles |
| docker compose up -d --build --wait | Backend y PostgreSQL saludables |
| npm run test:integration dentro de Docker | 8 pruebas aprobadas segun node:test, incluyendo el grupo padre |
| Migrar esquema SQL vacio y dos migradores simultaneos | Una migracion aplicada, repeticion sin cambios |
| 50 aprovisionamientos concurrentes del mismo UID sintetico | Un UUID y una sola fila |
| Repetir con teacher, admin e inactive | Identidad, fecha, rol y estado preservados; caso de uso rechaza inactive |
| Restricciones SQL | UID unico, roles y estados validos, UID no vacio |
| UID con texto SQL | Se conserva como dato; tabla intacta |
| Checksum de historial alterado | Migracion abortada; al restaurarlo puede ejecutarse sin cambios |
| Migracion en la base local de la app | Primera ejecucion aplica 1; segunda aplica 0 |
| Reinicio real de PostgreSQL | Cuenta sintetica conserva el mismo UUID; retirada despues de verificar |

Las pruebas SQL utilizan un esquema apugo_test con sufijo aleatorio generado
internamente y lo eliminan al terminar. El ensayo de persistencia utilizo un
registro sintetico exclusivo, retirado despues del reinicio; no se eliminaron
volumenes ni se tocaron cuentas Firebase. Comandos de reproduccion en
[backend/README.md](../../../backend/README.md).

## Cobertura y limites

T03 y V02 completadas. AUTH-04/05 y las propiedades de AC-01/02/04/06 estan
verificadas a nivel repositorio/caso de uso. No acredita todavia los codigos
HTTP de esos escenarios: bootstrap/me, Firebase Admin y guards no existen aun.
Identidad de entrada simulada en estas pruebas; no hay verificacion real de tokens.
Los casos de uso dependen solo de su contrato y dominio; NestJS configura la
inyeccion en app.module y PostgreSQL queda en infraestructura.

El ensayo de 50 operaciones comprueba unicidad bajo concurrencia; no equivale
a la prueba k6 de 500 usuarios ni a un resultado de rendimiento productivo.
SDD-001 sigue en implementacion. Proxima tarea: T04, verificador Firebase.

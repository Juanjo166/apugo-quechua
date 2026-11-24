# SDD-003: Diseno de la proyeccion

## Autoridad y limites

Firestore sigue leyendo y guardando el progreso en Flutter. La copia SQL es
una fotografia verificable, no sincronizacion ni doble escritura. No se
instala un listener, no se lee Firebase publicado y no se habilita un flag
para sustituir Firestore. El modo de prueba recibe archivos sinteticos,
sin tokens ni datos de usuarios reales.

## Modelo SQL propuesto

- Migracion 003, sin modificar 001/002. lesson_progress_snapshots guarda
  user_id (PK y FK a app_users), revision de origen y fecha de importacion.
  Existe fila de cabecera aun cuando el documento no tiene lecciones.
- lesson_progress_entries tiene PK (user_id, lesson_id), FK a cabecera
  y FK a course_lessons. Guarda los seis campos historicos tipados. Puntaje
  y repeticiones enteros no negativos; progreso finito de 0 a 1; fecha UTC
  nullable. La PK sirve para consultar por usuario en orden de leccion.
- El importador acepta UID Firebase sintetico para resolver el ID interno.
  No lo guarda otra vez en las tablas de progreso ni lo devuelve en la API.
  Versionar el fixture y separar lectura/normalizacion, caso de uso y SQL.

## Importacion y concurrencia

Cada entrada es un snapshot completo de lessonsProgress para una cuenta
sintetica con sourceUpdatedAt UTC. Normalizar la revision a UTC con precision
de microsegundos y compararla en SQL (no convertirla a Date de JavaScript
para ordenarla). El parser usa los defaults historicos para campos ausentes
(false, 0, 0.0, null segun el campo); rechaza campos presentes incompatibles,
fechas mal formadas y valores no finitos. No aplica defaults a una entrada
corrupta. No exigir relaciones nuevas entre perfeccion, puntaje y repeticiones
que no estan garantizadas por los datos historicos.

El [fixture JSON v1](../../backend/test/fixtures/lesson-progress.v1.json) tiene
solo `version`, `firebaseUid`, `sourceUpdatedAt` y `lessonsProgress`. El mapa
es obligatorio y puede estar vacio. Las claves de curso son cadenas decimales
canonicas de `1` a `30`; `98`, `99` y `100` se cuentan y se omiten sin leer
su contenido. De cada leccion se conservan solo los seis campos definidos.
Las fechas se expresan en UTC con `Z` y hasta seis decimales de segundo;
el normalizador devuelve seis decimales. Los enteros respetan el rango SQL.

En una sola transaccion, resolver y bloquear la fila de app_users, comprobar
estado activo y comparar revision con la cabecera. Serializar importaciones
de la misma cuenta; primera y revision nueva reemplazan solo su snapshot de
progreso en SQL. Las lecciones omitidas de un snapshot completo no se heredan
de una revision anterior. Una revision vieja es no-op; misma revision y
contenido normalizado identico es no-op; misma revision y contenido distinto
es conflicto. El reemplazo y la cabecera se confirman juntos; rollback ante
fallo. No actualizar el perfil ni llamar a un caso de uso de recompensa.

## API y operacion

Modulo progress con dominio tipado, puerto de consulta y adaptador SQL;
reutiliza guard y resolucion de cuenta activa de SDD-001. Consultar cabecera
y filas en un solo snapshot de lectura para no mezclar dos revisiones;
proyectar solo los campos del contrato. Indexar por ID interno, sin roles
enviados por el cliente. Probar respuestas y actualizacion de OpenAPI.

Solo PostgreSQL desechable y fixtures en esta entrega. La herramienta manual
debe exigir seleccion explicita de entorno de pruebas y no inicializar
Firebase Admin para importar. Desde `backend`, compilar con `npm run build`
y ejecutar `npm run progress:import:local -- test/fixtures/lesson-progress.v1.json`.
Requiere `CONFIRM_PROGRESS_IMPORT=local-synthetic` y `TEST_DATABASE_URL`
apuntando a `apugo_progress_test` en loopback, con puerto explicito y sin
parametros. La base desechable debe tener la migracion 003 y una cuenta activa
ya creada con el UID sintetico del fixture. El comando no crea cuentas ni
ejecuta migraciones; devuelve `applied`, `unchanged` o `stale`, junto con el
numero de practicas omitidas. Los rechazos devuelven codigo de salida 1.

La [prueba Flutter](../../test/lesson_progress_parity_test.dart) usa el
modelo `UserProgress` y fechas `Timestamp` sinteticas. La prueba HTTP de
NestJS importa el mismo documento a PostgreSQL; ambas comparan contra el
[resultado esperado](../../backend/test/fixtures/lesson-progress.expected.json).
No es un ensayo de migracion de produccion ni activa lecturas nuevas.

## Antes de un corte real

El rollback de esta entrega consiste en no utilizar la copia; no se restaura
ni sobrescribe Firestore. Antes de cambiar la fuente activa, una nueva
especificacion debe exigir:

- Un unico escritor por usuario, con estrategia para versiones antiguas de
  Flutter y sin doble escritura de progreso o recompensas.
- Un ID por intento y una politica explicita de idempotencia y recompensas:
  reintentar no puede duplicar XP, racha, coronas ni efectos de ranking.
- Ensayo aislado de migracion, paridad y reconciliacion de discrepancias,
  con criterios de activacion y un rollback que preserve intentos confirmados.

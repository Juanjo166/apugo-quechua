# Backend ApuGO: base local SDD-001

Implementa arranque NestJS, configuracion, PostgreSQL, salud, migraciones de
usuarios y repositorio inyectado con casos de uso puros. Incluye adaptador
Firebase Admin, guard Bearer y rutas privadas probados; Flutter integra el
bootstrap opcional antes de Firestore. La verificacion con cuentas Firebase reales esta
pendiente de credenciales de un proyecto de pruebas.
No usar esta base como backend productivo ni sustituir aun el acceso a Firestore.

## Inicio con Docker

Desde la raiz del repositorio, con Docker Desktop en modo Linux:

```powershell
docker compose up -d --build --wait
docker compose exec -T backend npm run migrate
Invoke-RestMethod http://localhost:3000/health/live
Invoke-RestMethod http://localhost:3000/health/ready
docker compose ps
```

Compose usa credenciales de ejemplo exclusivamente locales y publica puertos
solo en 127.0.0.1: API 3000, PostgreSQL 5433. No hace falta una cuenta cloud,
Firebase Admin ni pagos. Opcionales: API_PORT, POSTGRES_PORT, POSTGRES_PASSWORD
y CORS_ALLOWED_ORIGINS mediante entorno o .env raiz (no versionado).
Si la clave contiene caracteres reservados de URL, adaptar DATABASE_URL con
codificacion porcentual antes de cambiar la configuracion.

La primera descarga de imagenes y dependencias requiere Internet. El volumen
`apugo-local_postgres_data` conserva datos al detener los contenedores.

```powershell
docker compose stop
docker compose start
docker compose logs --tail 50 backend
```

No usar `down -v`: elimina los datos del volumen. Cambiar POSTGRES_PASSWORD en
el entorno no cambia la clave de una base ya inicializada.

## Desarrollo fuera de Docker

Requiere Node 24.19.0 (rama LTS 24), npm y PostgreSQL de Compose.

```powershell
docker compose up -d postgres --wait
cd backend
npm ci
Copy-Item .env.example .env
npm run build
node --env-file=.env dist/main.js
```

Para compilar de nuevo tras editar: `npm run build`. `start:dev` observa los
archivos JS compilados, no transpila cambios TypeScript automaticamente.

## Verificacion

En backend:

```powershell
npm run lint
npm run build
npm test
```

Integracion con PostgreSQL real (desde la raiz, usando la imagen construida):

```powershell
docker compose run --rm --no-deps -e TEST_DATABASE_URL=postgresql://apugo:apugo-local-only@postgres:5432/apugo backend npm run test:integration
```

Adaptar la URL si se cambio la clave. La prueba de usuarios crea y elimina un
esquema aislado con datos sinteticos; no modifica las cuentas de la aplicacion.
Requiere permisos CREATE SCHEMA en la base de pruebas. El grupo SQL adicional
usa una tabla temporal y rollback.

## Migraciones y cuentas

`npm run migrate` usa DATABASE_URL del entorno. Desde el host puede ejecutarse
`node --env-file=.env dist/migrate.js` despues de compilar. En Docker se utiliza
el comando del inicio rapido; las migraciones no se ejecutan en cada arranque
de la API. Ejecutarlas una vez por entrega, antes de usar las rutas nuevas.

El historial schema_migrations registra nombre, checksum y fecha. Un bloqueo
transaccional evita aplicaciones concurrentes; todo el lote se revierte si
falla. No editar SQL ya aplicado: agregar una migracion nueva. Se normalizan
finales CRLF/LF antes de calcular el checksum.

app_users conserva UUID interno, UID Firebase unico, rol, estado y fecha UTC.
No contiene contrasenas, tokens ni progreso. El aprovisionamiento usa INSERT
ON CONFLICT DO NOTHING y una lectura posterior con snapshot nuevo. Repetirlo
no cambia roles o reactiva cuentas inactivas. Las pruebas incluyen 50 llamadas
simultaneas: esta es una comprobacion de consistencia, no la carga de 500 usuarios.

Liveness devuelve 200 sin SQL. Readiness consulta SQL y devuelve 503 generico
si falla; se recupera al volver PostgreSQL. La configuracion incorrecta impide
arrancar. El pool tiene hasta 10 conexiones y cierra al detener la API.

CORS permite origenes exactos configurados y Authorization en preflight;
no es una medida de autenticacion. Origenes no permitidos no reciben cabeceras
de autorizacion CORS. Los endpoints de salud son publicos y no revelan secretos.

## Verificador Firebase (T04)

FIREBASE_PROJECT_ID es obligatorio. Compose usa el proyecto actual como valor
local por defecto; las pruebas de cuentas reales deben usar otro proyecto de
pruebas explicito. El adaptador inicializa Admin de forma diferida: salud no
requiere credenciales. Sin credenciales validas no puede autorizar usuarios;
los fallos operativos se convierten en identity_unavailable (503).

Para preparar credenciales locales con Docker, guardar el JSON Admin de un
proyecto de pruebas fuera del repositorio y configurar en el entorno:

```powershell
$env:FIREBASE_PROJECT_ID='id-del-proyecto-de-pruebas'
$env:FIREBASE_ADMIN_CREDENTIALS_FILE='C:/ruta-privada/firebase-admin.json'
docker compose -f compose.yaml -f compose.firebase.yaml up -d --build --wait
```

El overlay monta el archivo en modo lectura; no lo incorpora a la imagen.
Sin Docker, GOOGLE_APPLICATION_CREDENTIALS apunta al archivo externo, o se
usan Application Default Credentials del entorno. No compartir claves por
chat ni versionarlas. Agregar la configuracion no crea ni modifica cuentas.

El guard extrae exclusivamente Authorization: Bearer, rechaza cabeceras
duplicadas y no acepta identidad desde query/body. Admin verifica el token
contra el proyecto configurado con checkRevoked=true (incluye user-disabled).
El dominio recibe solo UID verificado; el rol sigue viniendo de PostgreSQL.
Las rutas de salud siguen publicas; bootstrap y me requieren el guard Firebase.

Cada comprobacion espera hasta 5 segundos y admite como maximo 32 verificaciones
pendientes por instancia. Admin no expone cancelacion por AbortSignal: un cupo
solo se libera cuando acaba realmente la llamada, aunque la respuesta ya haya
vencido. Saturacion devuelve 503; no hay reintentos internos de la aplicacion.
Este limite inicial debera medirse en la futura prueba k6 de 500 usuarios.

Errores HTTP usan codigo estable, mensaje generico y requestId, con no-store.
Los logs solo registran codigo y requestId, nunca tokens ni excepciones crudas.
En desarrollo/test se puede configurar el emulador Firebase; cualquier otro
entorno lo rechaza. Un emulador no acredita firma o revocacion en Firebase real.

Las dependencias opcionales de Firestore y Storage de Admin no se instalan
(.npmrc y Dockerfile). Esta entrega utiliza solamente Firebase Auth. npm audit
se interpreta sobre los paquetes instalados con omit=optional.

## Rutas privadas (T05)

| Metodo y ruta | Resultado |
|---|---|
| POST /api/v1/auth/bootstrap | 200 con perfil propio creado o existente |
| GET /api/v1/me | 200 con perfil propio; 404 si no se preparo |

Ambas requieren Authorization: Bearer con ID token Firebase. Bootstrap no acepta
campos; un objeto JSON vacio se admite como equivalente a cuerpo ausente.
Se rechazan selectores query, cuerpos con UID/rol, arrays, valores primitivos y
contenido no interpretado. No hay endpoint para asignar roles. Me no crea cuentas.

Respuesta: data con id UUID, role, status y createdAt UTC. No expone UID Firebase,
email ni progreso. Exito y errores llevan Cache-Control: no-store. Las cuentas
inactivas reciben 403 account_inactive en ambas rutas; no se reactivan al reintentar.
Fallo de conexion SQL: 503 database_unavailable; error de codigo/SQL inesperado:
500 internal_error, sin detalles internos. El contrato completo esta en spec.md.

Comprobacion sin token (no modifica datos):

```powershell
curl.exe -i http://localhost:3000/api/v1/me
curl.exe -i -X POST http://localhost:3000/api/v1/auth/bootstrap
```

Resultado esperado: 401 missing_token. Las solicitudes autenticadas necesitan
credenciales Admin y un ID token del proyecto autorizado; no hay modo de bypass
por configuracion ni tokens sinteticos aceptados por la API normal. Las pruebas
HTTP/SQL inyectan su verificador simulado solo en el proceso de prueba y no
publican rutas alternativas. Verificacion Firebase real y demostracion integrada
por plataforma pendientes; el flujo Flutter ya esta conectado en T08.

Trazabilidad: [SDD-001](../specs/001-backend-auth/spec.md).

## Contrato OpenAPI (T09)

Contrato versionado: [openapi.json](openapi.json). Con API local arrancada,
consultar [GET /openapi.json](http://127.0.0.1:3000/openapi.json). No requiere
Bearer, no consulta dependencias y se distribuye dentro de la imagen Docker.

### Swagger UI local para la exposicion

Desde `proyecto/backend`, con las variables locales de PostgreSQL y Firebase
ya configuradas, habilita el visor al arrancar NestJS:

```powershell
npm ci --ignore-scripts
$env:NODE_ENV = 'development'
$env:APUGO_SWAGGER_UI = '1'
npm run start:dev
```

Abre [Swagger UI](http://127.0.0.1:3000/api/docs) (ajusta el puerto si usas
`PORT`). En **Catalogo**, abre `GET /api/v1/catalog/lessons`, selecciona
**Try it out** y luego **Execute**. La respuesta muestra las 30 lecciones y
la cabecera `X-Catalog-Cache`. Repite para ver `HIT` con la cache vigente.
Las escrituras aparecen documentadas, pero no son ejecutables desde el visor.
Los recursos se sirven localmente, no hay validador externo y no se guardan
tokens en Swagger UI. La opcion no se permite en produccion y, cuando se
habilita, NestJS escucha solo en `127.0.0.1`. El contrato JSON no cambia.

### Alcance del contrato

El documento usa [OpenAPI 3.0.3](https://spec.openapis.org/oas/v3.0.3.html).
Describe salud, bootstrap, perfil propio y el contrato publicado; incluye
Bearer Firebase, errores, no-store, correlacion y ejemplos sinteticos.
No admite UID/rol enviados por el cliente ni anuncia capacidades futuras.

Desde el directorio backend:

```powershell
npm run test:contract
npm test
```

`test:contract` comprueba estructura OpenAPI mediante Swagger Parser, ejemplos
y respuestas mediante Ajv/ajv-formats, rutas NestJS, seguridad declarada y
rechazo de propiedades privadas. Abre un servidor HTTP efimero local con
identidad y repositorio simulados: no sustituye integracion PostgreSQL ni
verificacion Firebase real. Las pruebas de contrato tambien forman parte de
`npm test`. No requieren credenciales ni servicios externos.

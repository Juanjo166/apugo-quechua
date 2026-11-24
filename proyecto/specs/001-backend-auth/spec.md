# SDD-001: Backend inicial y autenticacion con Firebase

Estado: [cierre tecnico](closure.md) en el alcance acordado, con la excepcion
de AC-03 documentada. Implementacion T01-T09 terminada.
Fecha: 2026-11-09.

## Problema y objetivo

Flutter autentica mediante Firebase Auth y prepara el perfil en Firestore desde
`lib/screens/auth_wrapper.dart`. No existe el backend NestJS ni una identidad en
PostgreSQL. Necesitamos una API que reconozca las cuentas existentes antes de
migrar actividades y progreso.

Como usuario con una cuenta Firebase, quiero que la API reconozca mi identidad
y mi rol sin crear otra contrasena ni perder mi progreso actual.

## Alcance

Incluye backend NestJS/TypeScript, PostgreSQL local, migracion de usuarios,
verificacion de Firebase ID tokens, aprovisionamiento idempotente del usuario,
consulta del usuario autenticado, estados de salud, cliente HTTP Flutter y
pruebas. Referencias academicas: HU01, RF01, parte de ADR-001/002/003/005 y RC02/03.

No incluye importar progreso/XP de Firestore, administrar roles, contenido,
Redis, tutor Groq, recuperacion de contrasena, despliegue productivo ni validar
500 usuarios. Firestore continua siendo la fuente del aprendizaje en esta fase.

Plataformas de entrega y aceptacion: Web y Android. Windows nativo queda
fuera de alcance; ejecutar Web en Chrome sobre Windows cuenta como Web.

## Requisitos

| ID | Comportamiento obligatorio |
|---|---|
| AUTH-01 | Conservar Firebase Auth como proveedor de identidad. NestJS no recibe ni almacena contrasenas. |
| AUTH-02 | Verificar Bearer ID token: firma, emisor, audiencia, expiracion y proyecto configurado. Rechazar tokens revocados y cuentas deshabilitadas mediante verificacion Firebase Admin con comprobacion de revocacion. |
| AUTH-03 | Obtener el UID exclusivamente del token verificado. No aceptar identidad o rol enviados por el cliente como autoridad. |
| AUTH-04 | Crear usuario PostgreSQL con rol `student` al aprovisionar por primera vez. UID unico, incluso ante solicitudes concurrentes. |
| AUTH-05 | Reaprovisionar devuelve el mismo ID y rol, sin duplicar filas ni degradar roles existentes. |
| AUTH-06 | Consultar solo el perfil propio. Roles efectivos provienen de PostgreSQL. No existen endpoints publicos de asignacion de roles. |
| AUTH-07 | Cuenta local inactiva recibe 403; tokens ausentes o invalidos reciben 401. Fallos de infraestructura reciben 503, no se presentan como credenciales invalidas. |
| AUTH-08 | Excluir tokens, contrasenas, credenciales Firebase y cadenas de conexion de logs y respuestas. Perfil propio y errores llevan `Cache-Control: no-store`. |
| AUTH-09 | Permitir origenes web configurados y preflight para Authorization. Android sin Origin sigue autenticandose por token; CORS no sustituye autenticacion. |
| AUTH-10 | Flutter obtiene el token de su usuario actual, lo envia solo al backend configurado y permite un unico refresco forzado y reintento ante 401. |
| AUTH-11 | Backend opcional durante la transicion: sin API_BASE_URL se conserva el flujo actual; con API configurada se exige aprovisionamiento, sin retorno silencioso a modo legado ante fallos. |
| AUTH-12 | Cambio de cuenta o cierre de sesion invalida el estado local del perfil API. Un resultado tardio de otra cuenta no habilita acceso. |

## Contrato HTTP v1

Todas las fechas son UTC ISO 8601. No se aceptan tokens en URL, body o logs.
Endpoints privados usan `Authorization: Bearer <Firebase ID token>`.

| Metodo y ruta | Acceso | Respuesta |
|---|---|---|
| GET /health/live | Publico | 200 `{ "status": "ok" }` si el proceso atiende |
| GET /health/ready | Publico | 200 si PostgreSQL responde; 503 si no. Sin detalles internos |
| GET /openapi.json | Publico | 200 contrato OpenAPI versionado, sin secretos; no consulta SQL ni Firebase |
| POST /api/v1/auth/bootstrap | Autenticado; sin body | 200 con usuario creado o existente |
| GET /api/v1/me | Autenticado | 200 perfil propio; 404 `profile_not_initialized` antes del bootstrap |

Salud no crea usuarios ni consulta Firebase. Readiness no garantiza la
disponibilidad de Firebase o Groq. Bootstrap persiste antes de devolver 200.

Respuesta de bootstrap y me:

```json
{
  "data": {
    "id": "uuid-interno",
    "role": "student",
    "status": "active",
    "createdAt": "2026-11-09T12:00:00.000Z"
  }
}
```

`role`: student, teacher o admin. `status` exitoso: active. No se devuelven email,
UID ni datos del progreso en este contrato. Las rutas privadas desconocen usuarios
ajenos; no hay parametro UID. Body no vacio en bootstrap: 400. Un objeto JSON
vacio se admite como cuerpo ausente; arrays/primitivos/contenido no interpretado
se rechazan. Ambas rutas rechazan selectores query para evitar identidad ambigua.

Formato comun de error:

```json
{
  "error": {
    "code": "invalid_token",
    "message": "Tu sesion no es valida. Vuelve a iniciar sesion.",
    "requestId": "identificador-de-correlacion"
  }
}
```

| HTTP | Codigos |
|---|---|
| 400 | bad_request |
| 401 | missing_token, invalid_token |
| 403 | account_inactive |
| 404 | profile_not_initialized |
| 503 | identity_unavailable, database_unavailable |
| 500 | internal_error |

Error inesperado: mensaje generico sin stack ni detalles del proveedor.
No se interpreta un 403 o 503 como un motivo para refrescar tokens.

## Escenarios de aceptacion

| ID | Dado / cuando | Resultado y evidencia requerida |
|---|---|---|
| AC-01 | Cuenta Firebase valida nueva; bootstrap y luego me | 200; mismo ID; rol student; una fila SQL |
| AC-02 | Dos bootstrap concurrentes con el mismo UID | Ambos 200, mismo ID y una fila; prueba con PostgreSQL real |
| AC-03 | Token ausente, alterado, expirado, de otro proyecto o revocado; cuenta Firebase deshabilitada | 401 y cero escrituras; casos diferenciados en pruebas |
| AC-04 | Usuario teacher existente repite bootstrap | Conserva ID y rol; no se sobrescriben con student |
| AC-05 | Cliente envia rol admin o UID ajeno en body | 400 y ninguna elevacion ni usuario ajeno creado |
| AC-06 | Cuenta local inactiva usa token valido | 403 en ambas rutas privadas; no se reactiva con bootstrap |
| AC-07 | PostgreSQL caido o verificador Firebase indisponible | 503 correspondiente; sin exponer detalles ni permitir acceso |
| AC-08 | Origen permitido/prohibido y cliente nativo | Preflight valido para permitido; sin permiso CORS para prohibido; cliente nativo necesita token valido |
| AC-09 | Flutter recibe 401 | Refresca token una vez; si persiste, ofrece volver a iniciar sesion, sin bucle |
| AC-10 | Flutter recibe 503 o timeout | Mensaje y reintento manual; conserva sesion Firebase y progreso Firestore |
| AC-11 | Cambio de usuario mientras bootstrap esta pendiente | Solo el resultado de la cuenta activa puede habilitar Home |
| AC-12 | API_BASE_URL sin configurar / configurada | Flujo legado / bootstrap API y preparacion Firestore requeridos; sin perdida de progreso |
| AC-13 | Reinicio de PostgreSQL local | Usuario persiste en volumen; migraciones desde base vacia son reproducibles |
| AC-14 | Inspeccion de logs y respuestas | Sin secretos ni tokens; requestId correlacionable y no-store en perfil/error |

La baja local y la deshabilitacion Firebase tienen semanticas distintas (403 y
401 respectivamente). Los fixtures que simulan Firebase son pruebas de contrato,
no evidencia de verificacion criptografica real.

## Cierre de la entrega

Los criterios anteriores deben tener evidencia en `tasks.md`, junto con revision
de dependencias, compilacion, pruebas unitarias/integracion y E2E autenticado.
Las ejecuciones con proyecto Firebase de prueba se registran por separado de los
dobles. No usar cuentas productivas ni copiar progreso real para las pruebas.
Mientras falte una comprobacion obligatoria, la entrega no esta completada.

Excepcion acordada (2026-11-11): no se exige la ejecucion remota con un token
real de un segundo proyecto para este cierre. AC-03 conserva el requisito de
rechazar otros proyectos; la evidencia de ese caso se limita a pruebas
locales con tokens sinteticos y SDK Admin, no a Firebase real.

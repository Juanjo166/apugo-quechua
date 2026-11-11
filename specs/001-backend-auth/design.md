# SDD-001: Diseno y decisiones

Estado: implementado en el alcance del [cierre tecnico](closure.md).
Fecha inicial: 2026-11-09.

Avance T01/T02: backend NestJS 12.4.0 en ESM, Node 24.19.0 LTS y PostgreSQL
17 local mediante Docker. FIREBASE_PROJECT_ID y credenciales Admin seran
obligatorias al implementar T04; los endpoints de salud actuales no las usan.
Evidencias y limites: [base local](evidence-local-backend.md).

Avance T04: Firebase Admin 14.5.0, adaptador y guard Bearer implementados;
V04 verificada con Firebase real salvo la excepcion documentada. Proyecto obligatorio;
credencial ADC diferida para mantener salud accesible sin acceso a Firebase.
Credenciales ausentes o no autorizadas nunca habilitan acceso: devuelven 503.
La aplicacion espera 5 segundos, con maximo 32 verificaciones SDK pendientes
por instancia; un timeout no libera cupo hasta terminar la llamada subyacente.
Esto acota el trabajo porque Admin no ofrece AbortSignal. No afirma capacidad
para 500 usuarios ni cancelacion fisica de solicitudes del SDK.

## ADR-SDD-001: Conservar Firebase Auth

Decision acordada: Firebase Auth conserva credenciales y cuentas. NestJS verifica
ID tokens con Firebase Admin; PostgreSQL almacena la identidad interna y el rol.
No se importan hashes ni se implementa otro login en el backend.

Motivo: incorporar la API sin obligar a cambiar contrasenas ni migrar de golpe
el progreso. Alternativa pospuesta: autenticacion propia o Supabase Auth.

Consecuencias: dependencia operativa de Firebase para validacion y revocacion;
la caida del verificador devuelve 503. Firebase Admin queda en infraestructura.
Los roles no proceden de un body ni de claims editables por el cliente: se leen
de PostgreSQL. La administracion de roles tendra otra especificacion.

Esta decision adapta el diseno academico que preveia hashes en el backend.
Su incorporacion al repositorio academico queda como seguimiento separado.
Este ADR es el registro de la decision en el repositorio de la aplicacion.

## Flujo y limites

```mermaid
sequenceDiagram
    participant F as Flutter
    participant A as Firebase Auth
    participant N as API NestJS
    participant P as PostgreSQL
    participant S as Firestore (MVP)
    F->>A: Login existente y obtencion de ID token
    F->>N: POST /api/v1/auth/bootstrap (Bearer)
    N->>A: Verificar token y revocacion mediante Admin
    N->>P: Crear si falta por UID unico; leer rol y estado
    N-->>F: Perfil propio o error controlado
    F->>S: Preparar perfil legado (solo tras exito API)
    F->>F: Abrir Home si ambas preparaciones terminan
```

No existe transaccion distribuida entre PostgreSQL y Firestore. Si la segunda
preparacion falla, Flutter permite reintentar: ambas deben ser idempotentes.
El bootstrap no concede XP ni copia o reinicia estadisticas.

## Estructura prevista

```text
backend/
  src/
    main.ts                   # API, CORS y configuracion
    app.module.ts             # raiz de composicion
    modules/
      identity/
        domain/               # Account, Role, AccountStatus
        application/          # BootstrapAccount, GetCurrentAccount
          ports/              # IdentityVerifier, AccountRepository
        infrastructure/       # Firebase verifier y repositorio PostgreSQL
        presentation/         # Guard, controladores y DTO
      health/                 # liveness y readiness
    infrastructure/           # conexiones y configuracion compartida
  migrations/                 # esquema SQL versionado
  test/                       # integracion y E2E
  Dockerfile
compose.yaml                  # backend + PostgreSQL local
lib/
  services/backend/           # cliente HTTP, token provider y repositorio propio
```

Dominio y aplicacion no importan NestJS, Firebase, drivers SQL ni Flutter.
Un guard verifica el token; el caso de uso recibe la identidad ya verificada.
Los adaptadores implementan contratos inyectados y se sustituyen en pruebas.
Usar node-postgres (`pg`), SQL parametrizado y migraciones SQL versionadas en
esta entrega; un ORM requeriria documentar un cambio de decision.

## Modelo PostgreSQL inicial

| Columna de app_users | Restriccion |
|---|---|
| id | UUID, PK; generado por backend |
| firebase_uid | Texto, NOT NULL, UNIQUE; identidad interna privada |
| role | Texto restringido a student, teacher, admin; default student |
| status | Texto restringido a active, inactive; default active |
| created_at | TIMESTAMPTZ, NOT NULL; generado en servidor |

No guardar email, contrasenas, tokens ni progreso en esta tabla. El UID es dato
personal interno: no se registra en logs. La restriccion UNIQUE respalda la
idempotencia bajo concurrencia.

Bootstrap: insertar con conflicto sin modificar la fila existente y recuperar
la fila por UID; conservar rol/estado. Resolver cualquier conflicto de forma
que dos solicitudes validas obtengan la misma fila confirmada. El repositorio
debe demostrarlo contra PostgreSQL real, no solamente con mocks.

Cuenta inactiva: no se reactiva automaticamente. No incluir datos de usuario
en caches compartidas; una futura cache de roles requerira politica de invalidacion.

## Flutter y transicion

Estado T07: cliente HTTP, proveedor de token y repositorio implementados en
`lib/services/backend/`. Configuracion y transporte probados con dobles.
T08 conecta AuthWrapper con prepareAccountAccess y ProfileAccessGate: API antes
de Firestore, carga/error/reintento y Home condicionado a la sesion vigente.
Sin API_BASE_URL se conserva el flujo legado. El stream de autenticacion es
estable y la clave del gate incluye UID y generacion, incluso si logout/login
del mismo UID llegan antes del siguiente frame. Firestore sigue siendo la
fuente del progreso; preparacion de racha/ranking fija el UID original.

- Mantener FirebaseAuth como fuente de sesion y proveedor de ID token.
- Configurar `API_BASE_URL` por entorno. HTTPS obligatorio fuera de desarrollo
  local; en Android emulator localhost corresponde a la maquina del emulador,
  por lo que se documentara la URL accesible desde cada dispositivo.
- Configuracion ausente: modo legado. Configuracion invalida: error de
  configuracion, no modo legado silencioso.
- Configuracion presente: bootstrap API antes de preparar perfil Firestore.
- Cliente con timeout de 10 segundos; un solo refresco y reintento ante 401.
  Otros errores usan reintento manual; no se descarta sesion ante un 503.
- Mostrar estados preparando, error recuperable y sesion invalida con acciones
  en espanol; conservar el tema y los tamanos de Android y Web.
- Obtener token para la cuenta activa y descartar respuestas de otra generacion
  de sesion. No persistir el token manualmente ni enviarlo al proxy Groq legado.
- Volver al modo legado requiere otra compilacion sin API_BASE_URL; no borra
  usuarios SQL ni documentos Firestore. El progreso sigue teniendo una sola
  autoridad: Firestore hasta una futura migracion de aprendizaje.

## Configuracion y operacion

T09 publica `backend/openapi.json` mediante GET /openapi.json sin autenticacion
y con no-store. El archivo es parte del artefacto Docker, no se genera a partir
del entorno ni incluye credenciales. Las pruebas validan OpenAPI, ejemplos,
inventario NestJS y respuestas HTTP con identidad/persistencia simuladas.
Los validadores son dependencias de desarrollo y no entran en la imagen runtime.

Backend: PORT, DATABASE_URL, FIREBASE_PROJECT_ID, CORS_ALLOWED_ORIGINS y
credenciales Admin por entorno seguro o archivo externo. Ejemplos sin secretos.
Usar una version LTS de Node soportada por NestJS al implementar y fijarla en
Docker/CI. Congelar dependencias mediante lockfile.

Configuracion incompleta impide arrancar; conexion SQL temporalmente caida
mantiene liveness pero falla readiness y operaciones dependientes con 503.
Consultas de salud SQL: timeout de 2 segundos. Pool inicial: maximo 10 conexiones
por instancia, adquisicion/conexion de 3 segundos y statement timeout de 5
segundos. Verificacion externa: presupuesto de 5 segundos sin reintentos en
cascada. Comprobar soporte real de cancelacion/timeout del SDK al implementar;
un timeout de respuesta no debe generar trabajo ilimitado en segundo plano.

Compose usa volumen para PostgreSQL y healthchecks. DB no se publica en red
publica; si se necesita acceso local de desarrollo, enlazar solo a 127.0.0.1.
Readiness y logs no exponen hosts, consultas, UID ni credenciales.
Credenciales de emulador Firebase solo se admiten en entorno local/test; el
backend rechaza configuracion de emulador en produccion. La comprobacion real
de firma, audiencia, revocacion y cuenta deshabilitada requiere proyecto de prueba.

La imagen del backend debe servir igual localmente y en Railway. Produccion,
DNS, Redis y pruebas de 500 usuarios corresponden a entregas posteriores.

## Riesgos y comprobaciones

| Riesgo | Comprobacion |
|---|---|
| Duplicar cuentas al reintentar | UNIQUE y bootstrap concurrente |
| Elevar permisos desde Flutter | Sin entrada de rol; rol SQL preservado |
| Resultado de sesion vieja | Cambio de cuenta durante llamada pendiente |
| Confundir infraestructura caida con token invalido | 503 diferenciado de 401 |
| Depender solo de mocks | Integracion SQL y E2E con Firebase de prueba |
| Afirmar capacidad sin medir | 500 usuarios explicitamente pendiente |

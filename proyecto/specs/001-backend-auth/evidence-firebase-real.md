# V04: validacion con Firebase real

Estado: verificacion real parcial en apugo-pruebas. No usar el
proyecto Firebase de la app publicada ni cuentas reales de estudiantes.

Validacion local: lint y build correctos. El verificador sale con codigo 1
sin proyecto configurado y al indicar el ID del proyecto publicado, antes de
leer credenciales o conectarse. Estos controles no acreditan V04.

Prueba de humo manual en Chrome, confirmada por el usuario: inicio de sesion,
carga del perfil y cierre de sesion normales con el Firebase actual. Se ejecuto
sin API_BASE_URL (modo legado). Este resultado no valida NestJS ni cierra V04/V06.

## Preparacion

1. En un proyecto Firebase separado, habilitar Email/Password en Authentication.
   Obtener la API key de ese proyecto y una cuenta de servicio de pruebas con
   permisos para gestionar usuarios de Authentication.
2. Mantener el JSON Admin fuera del repositorio. No enviarlo por chat, no
   agregarlo a Git y no reutilizarlo en CI. El script comprueba que el proyecto
   del JSON coincide con el proyecto confirmado y rechaza el ID de produccion.
3. Arrancar solo PostgreSQL con un volumen separado. Desde la raiz, en
   PowerShell:

```powershell
$env:POSTGRES_PORT = '5435'
$env:POSTGRES_PASSWORD = 'apugo-v04-local-only'
docker compose -p apugo-v04 up -d --wait postgres
```

Desde el directorio backend, en la misma terminal, ajustar los valores:

```powershell
$env:FIREBASE_TEST_PROJECT_ID = '<id-del-proyecto-de-pruebas>'
$env:FIREBASE_PROJECT_ID = $env:FIREBASE_TEST_PROJECT_ID
$env:CONFIRM_FIREBASE_TEST_PROJECT = $env:FIREBASE_TEST_PROJECT_ID
$env:GOOGLE_APPLICATION_CREDENTIALS = 'C:\ruta-privada\firebase-test-admin.json'
$env:FIREBASE_TEST_WEB_API_KEY = '<api-key-del-proyecto-de-pruebas>'
$env:TEST_DATABASE_URL = 'postgresql://apugo:apugo-v04-local-only@127.0.0.1:5435/apugo'
npm run test:firebase-real
```

El script arranca NestJS efimero en loopback con el verificador Admin real
y repositorio SQL real. Crea un usuario sintetico y un esquema exclusivo.
Comprueba 401 sin token y con firma alterada; 200 en bootstrap y me con el
mismo UUID; 401 con cuenta deshabilitada; 200 en una sesion nueva antes de
revocar; 401 despues de revocar. Intenta limpiar ambos recursos al terminar.
No registra tokens, contrasenas, UID ni datos de la credencial. Si se
interrumpe, revisar los usuarios con prefijo v04- y esquemas apugo_v04_ en
el entorno desechable antes de repetir. Cerrar la terminal al terminar.

Primera ejecucion real en apugo-pruebas: 200 para bootstrap, perfil y sesion
nueva; 401 para token ausente, firma alterada y cuenta deshabilitada. El token
que se intento revocar aun obtuvo 200, por lo que V04 sigue abierta. El script
ahora comprueba la marca de revocacion posterior a auth_time y el rechazo
por Admin antes de exigir 401 para ese mismo token en NestJS.

Segunda ejecucion real, confirmada por el usuario: compilacion correcta;
bootstrap, perfil y sesion nueva con 200; token ausente, firma alterada y
cuenta deshabilitada con 401. Firebase Admin confirmo la revocacion y NestJS
devolvio 401 con invalid_token para ese mismo token. La advertencia fromJSON
no bloqueo la ejecucion.

## Caducidad verificada

- Token expirado: con las mismas variables y PostgreSQL de V04, ejecutar
  `npm run test:firebase-real -- --expiration` desde backend. El verificador
  crea una cuenta sintetica nueva, obtiene 200 antes de la caducidad y conserva
  el token en memoria hasta su exp real. Dejar la terminal y PostgreSQL activos
  y evitar la suspension del equipo durante aproximadamente una hora. Debe
  informar `Firebase Admin confirma la caducidad.` y `Token expirado: 401`.
  No modifica el reloj, no refresca el token ni usa el usuario de Web/Android.

2026-11-11: el usuario reporto `Token vigente: 200` y, tras la espera,
`Token expirado: 401` al ejecutar el modo de caducidad en apugo-pruebas.

## Otro proyecto: prueba preparada, ejecucion omitida

2026-11-11: por decision de alcance del usuario se omite este caso con un
segundo Firebase real. No cuenta como aprobado. El SDK Admin rechaza audiencia
y emisor incorrectos en pruebas locales con tokens sinteticos, pero eso no
sustituye la ejecucion remota. Se conserva el procedimiento opcional.

Crear un segundo proyecto Firebase de pruebas distinto de apugo-pruebas y de
produccion. Habilitar Email/Password, registrar una app Web para obtener su
apiKey y guardar un JSON Admin del segundo proyecto fuera del repositorio.
No se necesita Firestore, Android ni crear usuarios manualmente.

En la misma terminal de V04, desde backend, conservar las variables de
apugo-pruebas y PostgreSQL 5435. Agregar las del segundo proyecto:

```powershell
$env:FIREBASE_FOREIGN_TEST_PROJECT_ID = '<id-del-segundo-proyecto>'
$env:CONFIRM_FIREBASE_FOREIGN_TEST_PROJECT = $env:FIREBASE_FOREIGN_TEST_PROJECT_ID
$env:FIREBASE_FOREIGN_TEST_ADMIN_FILE = (Read-Host 'Ruta completa al JSON Admin del segundo proyecto').Trim().Trim('"')
$key = Read-Host 'API key Web del segundo proyecto' -AsSecureString
$env:FIREBASE_FOREIGN_TEST_WEB_API_KEY = [System.Net.NetworkCredential]::new('', $key).Password
npm run test:firebase-real -- --foreign-project
```

El verificador crea cuentas sinteticas en ambos proyectos. Espera 200 para el
proyecto autorizado, verifica el token secundario con su propio Firebase
Admin y exige 401 invalid_token en bootstrap y me para ese mismo token.
Comprueba que solo existe la cuenta autorizada en el esquema SQL aislado
e intenta limpiar usuarios y esquema al finalizar.

Validacion local: lint y build correctos. Los controles de entrada rechazan
produccion, reutilizar el mismo proyecto y la falta de credenciales del
segundo proyecto antes de conectar. La ejecucion con ambos Firebase reales
no forma parte del alcance acordado para este cierre.

Registrar fecha, revision, escenario, resultado y limpieza. No adjuntar
tokens, credenciales, identificadores de usuarios ni logs de proveedores.

Referencias: [inicio de sesion REST](https://firebase.google.com/docs/reference/rest/auth#section-sign-in-email-password)
y [revocacion y sesiones](https://firebase.google.com/docs/auth/admin/manage-sessions).

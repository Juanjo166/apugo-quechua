# V06 real: Flutter Web con apugo-pruebas

Estado: recorrido manual confirmado en Chrome con apugo-pruebas. La
persistencia se observo desde la interfaz, sin inspeccion directa de datos.
No modificar lib/firebase_options.dart ni usar usuarios de produccion.

## Firestore de pruebas

En Firebase Console, comprobar que el proyecto seleccionado es apugo-pruebas.
En Firestore Database, crear la base (default) en modo produccion, no en modo
de prueba abierto. Si ya existe, no recrearla. Desde la raiz del repositorio
publicar las reglas y el indice del proyecto:

```powershell
firebase deploy --project apugo-pruebas --only 'firestore:rules,firestore:indexes'
```

Usar Firebase CLI con una cuenta autorizada. No omitir --project ni cambiar el
alias del proyecto publicado. Comprobar que el despliegue termine correctamente
y que el indice este disponible si se prueba Ranking.

Despliegue confirmado por el usuario: reglas compiladas y publicadas, e indices
desplegados para (default) en apugo-pruebas. No se verifico si el indice ya esta
listo para consultas ni se ejecuto el recorrido Flutter en esta comprobacion.

## NestJS de pruebas

En la terminal de V04, desde la raiz, iniciar el mismo PostgreSQL aislado:

```powershell
$env:POSTGRES_PORT = '5435'
$env:POSTGRES_PASSWORD = 'apugo-v04-local-only'
docker compose -p apugo-v04 up -d --wait postgres
```

Desde backend, con GOOGLE_APPLICATION_CREDENTIALS apuntando al JSON Admin de
apugo-pruebas fuera del repositorio:

```powershell
npm run build
node test/firebase-web.manual.mjs
```

El lanzador valida el proyecto del JSON, aplica migraciones en el PostgreSQL
local y escucha solo en 127.0.0.1:3003. Esperar el mensaje de API lista y dejar
esa terminal abierta. No usar credenciales Admin en Flutter.

## Flutter Web

En otra terminal, desde la raiz, usar apiKey y appId de la misma app Web
registrada en apugo-pruebas. No compartir valores ni copiarlos a Git:

```powershell
$key = Read-Host 'apiKey de la app Web de apugo-pruebas' -AsSecureString
$webKey = [System.Net.NetworkCredential]::new('', $key).Password
$webAppId = Read-Host 'appId de la app Web de apugo-pruebas (sin comillas)'
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8083 -t lib/main_firebase_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:3003 "--dart-define=FIREBASE_TEST_WEB_API_KEY=$webKey" "--dart-define=FIREBASE_TEST_WEB_APP_ID=$webAppId"
```

Abrir http://127.0.0.1:8083. Crear una cuenta sintetica solo para esta prueba
(el verificador V04 elimina la suya), abrir Aprender y Perfil y cerrar sesion.
Comprobar el documento users en Firestore y la fila app_users en PostgreSQL
sin registrar credenciales ni identificadores. No probar el tutor con datos
de la prueba: esta verificacion solo abarca autenticacion y perfil.

## Evidencia

Validacion local: 3 pruebas de configuracion Flutter aprobadas, lint y build
del backend correctos, y arranque sin JSON rechazado. La compilacion Web debug
con valores ficticios termino correctamente; el chequeo opcional de Wasm
informo avisos preexistentes en flutter_tts. En esa compilacion no se inicio
sesion en Firebase real.

Prueba manual real confirmada por el usuario: NestJS arranco en 127.0.0.1:3003
para apugo-pruebas. Flutter abrio en Chrome, se registro una cuenta de prueba
y se pudo navegar normalmente. El acceso a Inicio requiere bootstrap de NestJS
y preparacion del perfil en Firestore. El usuario confirmo que pudo cerrar
sesion, volver a la pantalla de acceso y reingresar con la misma cuenta sin
problemas. No se inspeccionaron filas SQL ni documentos Firestore por separado.

Registrar revision, proyecto, plataforma, resultado de acceso y limpieza.
Android real sigue pendiente y no se usa el punto de entrada Web para Android.

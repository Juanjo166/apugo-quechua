# V06 parcial: integracion Web con emuladores

Entorno local: proyecto ficticio demo-apugo, Auth 9099, Firestore 8577,
NestJS 3002, PostgreSQL 5434 y Flutter Web 8082, todos en loopback.
El arranque normal y las opciones Firebase publicadas quedan intactos.

## Reproduccion

Desde la raiz, iniciar PostgreSQL en un proyecto Compose separado:

```powershell
$env:POSTGRES_PORT = '5434'
$env:POSTGRES_PASSWORD = 'apugo-emulator-only'
docker compose -p apugo-v06 up -d --wait postgres
```

En otra terminal, desde la raiz:

```powershell
firebase emulators:start --config firebase.emulator.json --project demo-apugo --only 'auth,firestore'
```

Desde backend, en otra terminal:

```powershell
$env:NODE_ENV = 'development'
$env:PORT = '3002'
$env:DATABASE_URL = 'postgresql://apugo:apugo-emulator-only@127.0.0.1:5434/apugo'
$env:CORS_ALLOWED_ORIGINS = 'http://127.0.0.1:8082'
$env:FIREBASE_PROJECT_ID = 'demo-apugo'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
Remove-Item Env:GOOGLE_APPLICATION_CREDENTIALS,Env:FIREBASE_CONFIG -ErrorAction SilentlyContinue
npm run build
npm run migrate
node --input-type=module -e "import {createApp} from './dist/app.js'; import {loadConfig} from './dist/infrastructure/config.js'; const config=loadConfig(process.env); const app=await createApp(config); await app.listen(config.port,'127.0.0.1');"
```

Desde la raiz, abrir Flutter Web:

```powershell
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8082 -t lib/main_emulator.dart --dart-define=API_BASE_URL=http://127.0.0.1:3002
```

En Web, el punto de entrada solo admite debug y la API de loopback indicada.
Crear un usuario ficticio desde el formulario de registro o iniciar sesion con
uno del emulador. Comprobar acceso a Aprender, carga de Perfil y cierre de sesion.
No usar cuentas ni contrasenas reales. No exponer la API demo a la red.

## Resultado

Verificado por HTTP: Auth emulado emite el token; readiness PostgreSQL 200;
preflight 204 con origen Web permitido; me 404 antes de bootstrap; bootstrap
y me 200 con el mismo perfil y rol student. Migracion SQL aplicada.

Prueba manual confirmada por el usuario en Chrome: inicio de sesion con
la cuenta ficticia del emulador, acceso a Aprender, carga de Perfil y cierre
de sesion correctos. La compilacion usaba API_BASE_URL local, por lo que
Inicio requirio completar bootstrap en NestJS y el perfil en Firestore emulado.

Este resultado aporta evidencia Web local a V06. No acredita Firebase real
(V04), ejecucion en Android/Windows ni despliegue.

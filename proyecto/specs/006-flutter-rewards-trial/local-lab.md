# Arranque del laboratorio local

Usa un emulador Android o Chrome en debug. No uses `apugo-pruebas`, credenciales
reales, un dispositivo fisico, ni una base con datos que quieras conservar.
El laboratorio prepara la cuenta SQL y permite probar lecciones, practicas y
dialogos sinteticos, y consultar el ranking general y semanal.

## Servicios locales

Desde la raiz, en una terminal, iniciar solo Auth (no Firestore):

```powershell
firebase emulators:start --only auth --project demo-apugo --config firebase.emulator.json
```

En otra terminal limpia, tambien desde la raiz, preparar PostgreSQL dedicado.
Usa el comando `CREATE DATABASE` solo la primera vez para este entorno.

```powershell
$env:POSTGRES_PORT = '55446'
$env:POSTGRES_PASSWORD = 'apugo-rewards-lab-local-only'
docker compose -p apugo-rewards-lab up -d --wait postgres
docker compose -p apugo-rewards-lab exec -T postgres psql -v ON_ERROR_STOP=1 -U apugo -d apugo -c 'CREATE DATABASE apugo_lesson_trial_test;'
Set-Location backend
$env:NODE_ENV = 'test'
$env:PORT = '3002'
$env:FIREBASE_PROJECT_ID = 'demo-apugo'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:CORS_ALLOWED_ORIGINS = 'http://127.0.0.1:8081'
$env:LESSON_COMPLETION_TRIAL = 'local-synthetic'
$env:CONFIRM_FLUTTER_REWARDS_TRIAL = 'demo-apugo'
$env:DATABASE_URL = 'postgresql://apugo:apugo-rewards-lab-local-only@127.0.0.1:55446/apugo_lesson_trial_test'
$demo = Read-Host 'Clave nueva solo para las cuentas demo (8 a 64 caracteres)' -AsSecureString
$env:REWARDS_TRIAL_PASSWORD = [System.Net.NetworkCredential]::new('', $demo).Password
npm run build
npm run migrate
npm run rewards:seed:flutter
Remove-Item Env:REWARDS_TRIAL_PASSWORD
npm start
```

La semilla rechaza `GOOGLE_APPLICATION_CREDENTIALS` y `FIREBASE_CONFIG`
externos. Crea dos usuarios demo, inscribe su saldo inicial y no reinicia
claves, saldos o recibos en reejecuciones. Si vuelves a crear las cuentas en
un Auth Emulator vacio, conserva la clave demo elegida o usa otra solo para
el emulador nuevo. No uses los valores de PostgreSQL local en produccion.

## Flutter

Desde la raiz, abrir una plataforma. En Android, reemplazar `emulator-5554`
si `flutter devices` muestra otro identificador.

```powershell
flutter run -d chrome -t lib/main_emulator.dart --web-hostname 127.0.0.1 --web-port 8081 --dart-define=API_BASE_URL=http://127.0.0.1:3002 --dart-define=APUGO_REWARDS_TRIAL=true
flutter run -d emulator-5554 -t lib/main_emulator.dart --android-project-arg=apugoLocalEmulator=true --dart-define=API_BASE_URL=http://10.0.2.2:3002 --dart-define=APUGO_REWARDS_TRIAL=true
```

Elegir una de las dos cuentas y escribir la clave demo. Cuando aparezca
`Cuenta SQL preparada`, elegir una actividad y responder. Solo un recibo
confirmado por NestJS muestra el XP. En contrarreloj, cada respuesta espera
su acuse; al terminar la ventana se confirma sin reenviar las respuestas.

Si hay un envio pendiente, recargar y entrar con la misma cuenta para
reenviarlo desde la pantalla. No cambiar a un intento nuevo para recuperar
un recibo. Las opciones elegidas que aun no se enviaron no se conservan.
Con NestJS apagado, el acceso inicial queda bloqueado, sin volver a Inicio
ni a Firestore. El modo anterior no cambia al omitir el flag.

Al finalizar, detener las terminales locales y ejecutar
`docker compose -p apugo-rewards-lab down` desde la raiz, sin borrar volumenes.

## Diario Web

El smoke de T02 abre Chrome headless en un origen local temporal, sin
Firebase ni NestJS. Comprueba exclusividad de la reserva y lectura tras
recargar. Desde la raiz, con `CHROME_EXECUTABLE` apuntando a Chrome:

```powershell
dart compile js -O1 tools/rules-tests/rewards-journal-web-smoke.dart -o build/rewards-trial-journal-smoke.js
node tools/rules-tests/rewards-journal-web-smoke.manual.mjs
```

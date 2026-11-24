# Piloto docente local

Usa solo datos sinteticos. Si esta corriendo el laboratorio de SDD-006,
deten sus procesos de Auth y NestJS antes de reutilizar los puertos
`9099` y `3002`. No reutilices su base ni credenciales administrativas.

Desde la raiz, en una terminal:

```powershell
firebase emulators:start --only auth --project demo-apugo-teaching --config firebase.emulator.json
```

En PostgreSQL local, crea una base dedicada llamada
`apugo_teaching_pilot_test` una sola vez. En otra terminal, dentro de
`backend`, configura `DATABASE_URL` con las credenciales de esa base
local y ejecuta:

```powershell
$env:NODE_ENV = 'test'
$env:PORT = '3002'
$env:TEACHING_PILOT = 'local-synthetic'
$env:FIREBASE_PROJECT_ID = 'demo-apugo-teaching'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:CORS_ALLOWED_ORIGINS = 'http://127.0.0.1:8081'
$env:CONFIRM_TEACHING_PILOT = 'demo-apugo-teaching'
Remove-Item Env:GOOGLE_APPLICATION_CREDENTIALS,Env:FIREBASE_CONFIG -ErrorAction SilentlyContinue
npm run build
npm run migrate
$demo = Read-Host 'Clave sintetica (8 a 64 caracteres)' -AsSecureString
$env:TEACHING_PILOT_PASSWORD = [System.Net.NetworkCredential]::new('', $demo).Password
try {
  npm run teaching:seed
} finally {
  Remove-Item Env:TEACHING_PILOT_PASSWORD
}
npm start
```

Si un comando falla, no continues con el siguiente. La semilla conserva
roles, grupos y claves en reejecuciones; no cambia claves de identidades
existentes. Identidades de ejemplo: `admina@teaching.apugo.invalid` y
`teachera@teaching.apugo.invalid`. El [fixture](fixtures.json) identifica
las demas cuentas. Una primera siembra incluye una fila de progreso cero
para que el reporte pueda contrastarla con un estudiante sin datos.

Las rutas del piloto requieren Bearer del Auth Emulator. La base de la API es
`http://127.0.0.1:3002/api/v1/teaching-pilot` y el contrato servido se
consulta en `/openapi.json` bajo ese prefijo. Sin flag no hay rutas del
piloto. Los cursores firmados son privados por actor y ruta; al reiniciar
NestJS, volver a pedir la primera pagina.

El profesor puede probar `GET/POST /teacher/content`, `GET/PUT
/teacher/content/{id}` y `POST /teacher/content/{id}/state`. El alta
usa version 0; para editar, publicar o archivar usa la version del
ultimo resultado. Publicar no cambia el catalogo activo.

Para probar evaluaciones, publica contenido de tipo `evaluation` y
asigna su `publishedRevisionId` a un grupo propio con `POST
/teacher/assignments`. Un estudiante activo del grupo puede consultar
`GET /student/assignments`, entregar con `PUT
/student/assignments/{id}/submission` y consultar su recibo con `GET`
en esa misma ruta. El profesor consulta `GET /teacher/groups/{id}/report`.
Reenviar las mismas respuestas conserva el recibo y no concede XP.

## Flutter

Con Auth Emulator y NestJS activos, desde la raiz del proyecto:

```powershell
flutter run -d chrome -t lib/main_emulator.dart --web-hostname 127.0.0.1 --web-port 8081 --dart-define=API_BASE_URL=http://127.0.0.1:3002 --dart-define=APUGO_TEACHING_PILOT=true
flutter run -d emulator-5554 -t lib/main_emulator.dart --android-project-arg=apugoLocalEmulator=true --dart-define=API_BASE_URL=http://10.0.2.2:3002 --dart-define=APUGO_TEACHING_PILOT=true
```

Abre una plataforma por vez si vas a compartir las mismas cuentas demo.
El flag solo funciona en debug y no se combina con `APUGO_REWARDS_TRIAL`.
El selector de login usa las cuentas del fixture y la clave de la semilla.
El rol se consulta en NestJS; cambiar de cuenta cierra vistas y formularios
anteriores. La app normal no cambia.

Para verificar el JSON servido contra su fuente, desde la raiz:

```powershell
node specs/007-teacher-administration/generate-admin-contract.cjs --check
```

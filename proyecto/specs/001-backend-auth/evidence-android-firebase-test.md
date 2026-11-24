# V06 real: Flutter Android con apugo-pruebas

Estado: recorrido autenticado confirmado por el usuario en Pixel 4 emulado.
Reutiliza NestJS y PostgreSQL del [recorrido Web](evidence-web-firebase-test.md)
y el Firebase real de apugo-pruebas, no demo-apugo ni produccion.

Validacion local: cinco pruebas de configuracion aprobadas y APK debug
compilada con valores ficticios. Manifiesto verificado: paquete .firebasetest,
politica HTTP local y sin FirebaseInitProvider. La APK ficticia no se instalo.

## App Android de pruebas

En Firebase Console, dentro de apugo-pruebas, registrar una app Android con
el paquete exacto com.example.duolingo_clone.firebasetest. Descargar su
google-services.json a una carpeta local fuera del repositorio. Es la
configuracion cliente, no la clave privada del SDK Admin. No reemplazar
android/app/google-services.json ni lib/firebase_options.dart.

El flag apugoFirebaseTest activa el sufijo .firebasetest solo en debug,
omite el procesamiento de Google Services publicado y desactiva
FirebaseInitProvider en esa variante. Flutter inicializa apugo-pruebas
explicitamente, con opciones Android; solo NestJS local usa HTTP a 10.0.2.2.
Auth y Firestore usan Firebase real del proyecto de pruebas.

## Ejecucion

Con NestJS en 127.0.0.1:3003 y Pixel 4 arrancado, usar un checkout con las
dependencias Flutter de la rama publicada y los archivos de esta prueba.
En la maquina actual se preparo la copia aislada
build/v06-android-be8589e5 para no cambiar el pubspec.lock de trabajo.

Desde la raiz de esa copia, en PowerShell:

```powershell
$env:ANDROID_HOME = 'D:\Android\Sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$path = (Read-Host 'Ruta completa del google-services.json Android de pruebas').Trim().Trim('"')
$config = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
$client = $config.client | Where-Object { $_.client_info.android_client_info.package_name -eq 'com.example.duolingo_clone.firebasetest' } | Select-Object -First 1
if ($config.project_info.project_id -ne 'apugo-pruebas' -or !$client) {
  throw 'El archivo no corresponde a la app Android de apugo-pruebas.'
}
$key = $client.api_key[0].current_key
$appId = $client.client_info.mobilesdk_app_id
flutter run -d emulator-5554 --no-pub --android-project-arg=apugoFirebaseTest=true -t lib/main_firebase_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3003 "--dart-define=FIREBASE_TEST_ANDROID_API_KEY=$key" "--dart-define=FIREBASE_TEST_ANDROID_APP_ID=$appId"
```

Iniciar sesion con la cuenta de prueba creada en Web. Abrir Aprender y Perfil,
cerrar sesion y volver a entrar. Registrar resultados sin credenciales ni
identificadores de usuario.

## Resultado

2026-11-11: el usuario confirmo el recorrido manual con la APK .firebasetest:
inicio de sesion con la cuenta de Web, acceso a Aprender y Perfil, cierre de
sesion y reingreso. Flutter uso Auth y Firestore reales de apugo-pruebas;
NestJS y PostgreSQL fueron locales. No se inspeccionaron directamente las filas
ni los documentos y no se uso Firebase de produccion.

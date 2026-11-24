# V06 parcial: integracion Android con emuladores

Usa el mismo [entorno local](evidence-web-emulator.md) de Auth, Firestore,
NestJS y PostgreSQL. Android Emulator llega al loopback de Windows mediante
10.0.2.2. No usar en dispositivo fisico ni con cuentas reales.

## Arranque

Con el Pixel 4 y los servicios de pruebas en marcha, desde la raiz:

```powershell
flutter run -d emulator-5554 --android-project-arg=apugoLocalEmulator=true -t lib/main_emulator.dart --dart-define=API_BASE_URL=http://10.0.2.2:3002
```

El flag solo modifica debug: usa applicationId separado con sufijo .emulator,
omite Google Services del proyecto publicado y quita FirebaseInitProvider.
Flutter inicializa demo-apugo explicitamente y conecta ambos emuladores
antes de mostrar el acceso. El manifiesto optativo autoriza HTTP solo a
10.0.2.2. Release y debug normal no toman esa configuracion.

## Comprobacion

Iniciar sesion con una cuenta sintetica creada en Auth emulado, abrir Aprender
y Perfil, cerrar sesion. Se espera que el primer acceso cree la fila SQL y el
perfil Firestore emulado. No usar credenciales publicadas.

Precondicion verificada: Pixel 4 detectado, Auth local emite un token para
una cuenta sintetica y la API reconoce esa identidad (me devuelve 404 antes
del primer bootstrap). PostgreSQL responde a readiness.

La copia de trabajo con Firebase Auth 6.7.0 no compila con el Kotlin actual:
firebase-auth nativo 24.2.0 contiene metadatos 2.3.0 y el compilador espera
2.1.0. Se prueba aparte con las dependencias fijadas en la rama publicada
(firebase_auth 5.7.0), sin reemplazar pubspec.yaml ni pubspec.lock locales.

Resultado en la copia limpia: APK debug compilada e instalada en Pixel 4.
Manifiesto empaquetado verificado: com.example.duolingo_clone.emulator,
politica HTTP local y sin FirebaseInitProvider. El emulador recibe HTTP 200
de readiness en 10.0.2.2:3002 y muestra el formulario de acceso.

Prueba manual confirmada por el usuario: inicio de sesion con la cuenta
ficticia, acceso a Aprender, carga de Perfil y cierre de sesion correctos.
Este resultado aporta evidencia Android local a V06. No acredita Firebase
real (V04), ejecucion en Windows ni despliegue.

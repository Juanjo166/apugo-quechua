# Cliente de cuentas del backend (T07/T08)

Transporte conectado a AuthWrapper. Sin API_BASE_URL se prepara solo el perfil
Firestore; con URL configurada se exige primero bootstrap de NestJS. Inicio
solo se construye cuando ambos pasos terminan para la misma sesion.

## Composicion prevista

```dart
final config = BackendConfig.fromEnvironment();
final tokens = FirebaseSessionTokenProvider(FirebaseAuth.instance);
final repository = BackendAccountRepository(
  BackendApiClient(config: config, tokens: tokens),
);
// El coordinador de acceso decide si usar API o el flujo legado.
if (config.isEnabled) {
  final account = await repository.bootstrap();
}
// Al destruir el propietario del proveedor:
await tokens.dispose();
```

AuthWrapper usa prepareAccountAccess para preparar despues el perfil Firestore
y comprobar la misma sesion antes de habilitar Inicio. No hay cache de cuentas
ni almacenamiento manual de tokens en estos componentes.

## Configuracion

API_BASE_URL se recibe mediante --dart-define en compilacion. Sin valor,
config.isEnabled es false (modo legado); un valor invalido produce error, no
una vuelta silenciosa al modo legado. El transporte deshabilitado rechaza
llamadas sin consultar Firebase ni abrir HTTP.

Origenes de desarrollo previstos:

- Windows: http://127.0.0.1:3000.
- Chrome: http://127.0.0.1:3000; usar puerto web fijo 8080 y comprobar CORS.
- Emulador Android: http://10.0.2.2:3000. La politica de cleartext de Android
  requiere configuracion debug especifica o un endpoint HTTPS; T07 no la modifica.

En release solo HTTPS. En debug/profile HTTP se admite exclusivamente para
localhost, 127.0.0.1, ::1 y 10.0.2.2. La URL debe ser un origen sin credenciales,
ruta adicional, query ni fragmento. La configuracion no contiene secretos.

## Comportamiento

- POST /api/v1/auth/bootstrap y GET /api/v1/me, sin body ni selectores de cuenta.
- Bearer del usuario actual, sin seguir redirecciones ni registrar tokens.
- Presupuesto total de 10 segundos; cierre del cliente HTTP al terminar.
- Un solo refresco forzado y reintento ante 401; otros errores no se reintentan.
- Un 503 no cierra la sesion. Los errores se traducen a mensajes seguros.
- Cambio de cuenta o generacion de sesion invalida resultados pendientes,
  incluso al salir y volver a entrar con el mismo UID.

ProfileAccessGate muestra carga, error seguro y reintento manual. Un segundo
401 ofrece volver al login; 403 bloquea acceso; 503/timeout conservan la sesion.
Firestore tiene un limite de espera de 15 segundos. Este limite no cancela
escrituras ya enviadas al SDK; una finalizacion tardia nunca habilita Inicio.

Las pruebas usan HTTP y Firebase simulados y widgets reales. Aun faltan las
credenciales Firebase de prueba y la demostracion integrada por plataforma.

## Prueba manual en Windows

Con backend configurado con credenciales Admin externas y PostgreSQL saludable:

```powershell
flutter run -d windows --dart-define=API_BASE_URL=http://127.0.0.1:3000
```

Iniciar sesion, comprobar preparacion y acceso; detener API y reiniciar la app
para comprobar error/reintento sin cerrar sesion. Restablecer API y reintentar.
Sin --dart-define se mantiene el acceso legado. Requiere reinicio completo,
no hot reload, al cambiar variables de compilacion. No publicar credenciales.

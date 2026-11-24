# SDD-006: Diseno de integracion local

## Arranque y aislamiento

- Reutilizar `lib/main_emulator.dart` con activacion explicita
  `APUGO_REWARDS_TRIAL=true`. Si esta activa, arrancar un contenedor de UI
  separado tras configurar Auth emulado para `demo-apugo`; no inicializar el
  flujo de perfil Firestore de `AuthWrapper` ni abrir `HomeScreen`.
- Web debug: origen de laboratorio `http://127.0.0.1:8081` y API
  `http://127.0.0.1:3002`. Android Emulator debug: API `http://10.0.2.2:3002`
  y el mecanismo aislado `apugoLocalEmulator` existente. Mantener las
  restricciones de cleartext y de compilacion release. El canal nativo
  responde solo en la variante debug `.emulator`; si no detecta el hardware
  del emulador, no se inicia Firebase. Web usa CORS con el
  origen exacto; Auth Emulator usa el puerto `9099` en ambas plataformas.
- NestJS escucha en loopback con `LESSON_COMPLETION_TRIAL=local-synthetic`;
  usar base `apugo_lesson_trial_test` con migraciones 001 a 006. T01 prepara
  altas e inscripcion de cuentas sinteticas desde el entorno de pruebas,
  con bloqueo de destinos reales. Flutter solo llama a bootstrap: no
  autoinscribe, no carga saldos ni incluye credenciales administrativas.
- La [guia local](local-lab.md) documenta los comandos y las dos cuentas
  demo. La semilla no restablece contrasenas, saldos ni recibos existentes.
- El arranque normal, `main_firebase_test.dart` y `main_emulator.dart` sin
  el flag conservan sus rutas actuales. No reutilizar datos o cuentas reales
  de `apugo-pruebas` en este laboratorio. No hay fallback a Firestore.

## Transporte y sesion

Reutilizar `SessionTokenProvider` y el control de generacion de sesion.
Introducir adaptadores tipados para intentos, respuestas, recibos y ranking;
mantener las pruebas y el contrato de bootstrap existentes. Enviar Bearer
solo al origen validado, sin redirecciones y con timeout. Un `401` admite
como maximo un refresco; no repetir automaticamente un inicio ambiguo.
Una respuesta de otra generacion de sesion no modifica estado visible.

El contenido del backend es la unica fuente del laboratorio. Contrarreloj:
mostrar la hora limite del servidor como indicacion, guardar cada evento
antes de enviarlo y no avanzar la secuencia hasta recibir el acuse. Tras
recargar, repetir el evento pendiente antes de continuar o confirmar. Nunca
enviar una transcripcion tardia como sustituto. Si se perdio la respuesta del
inicio, no se ha abonado XP; no inferir ni recuperar un ID desconocido.

## Diario local y recuperacion

El diario usa IndexedDB en Web y SQLite privado mediante el canal de la
variante Android debug `.emulator`. La comparacion y escritura ocurren en
una misma transaccion; Web espera `complete` y Android termina la transaccion
antes de responder. No se agregaron dependencias al proyecto. Se verificaron
dos conexiones y una recarga real de Chrome. El canal Android se probo con
mensajero simulado; la persistencia en un emulador real queda para T05.

- Clave: proyecto demo, origen API y UID. Una actividad pendiente por clave;
  reservar o actualizar por comparacion atomica para no sobrescribirla.
- Guardar ID, tipo, version y ultimo envio pendiente (respuestas en orden
  o secuencia y opcion). Persistir el acuse o recibo antes de limpiar la cola;
  conservarlo hasta que la interfaz reconozca el resultado. Sin ID tokens.
- Tras timeout o error temporal se conserva el diario. Al recuperar, enviar
  exactamente el mismo comando. Mostrar conflicto o vencimiento sin reemplazar
  el intento; solo el usuario puede descartar explicitamente un caso terminal.
  Si cierra la ventana sin aceptar una respuesta, reconocer ese rechazo no
  avanza la secuencia y permite confirmar los eventos ya aceptados.
- Ranking: refrescar al abrir, al cambiar periodo y despues de confirmar.
  El XP decimal se muestra como texto exacto; usar `isMe` y nunca un UID
  recibido del ranking. Un error de ranking no repite el guardado.

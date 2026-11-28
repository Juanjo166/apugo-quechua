# SDD-008: estudio sin conexion en Android

## Alcance

Android ofrece estudio local si Firebase conserva la sesion de una cuenta
que ya tiene un resumen de progreso confirmado y la preparacion en linea
falla por red, timeout o indisponibilidad. No ofrece ese acceso ante una
denegacion de permisos, sesion invalida ni cambio de cuenta. Web, Windows y
los pilotos que no usan `AuthWrapper` conservan su flujo actual.

El resumen local contiene solo XP total y cantidad de lecciones completadas.
Se separa por proyecto Firebase y cuenta; no guarda correo ni tokens. Solo
se actualiza con eventos confirmados de Firestore, no con lecturas de cache
ni escrituras pendientes. Al cerrar sesion se solicita eliminar el resumen.

El modo muestra las 30 lecciones empaquetadas y permite resolver ejercicios
con opciones de seleccion. El resultado existe solo durante esa sesion:
no modifica progreso, XP, vidas, ranking ni desbloqueos, y no entra en una
cola de sincronizacion. El tutor y el audio remoto quedan fuera de este modo.

## Criterios de aceptacion

1. Tras entrar con conexion y recibir progreso confirmado, cerrar la app
   sin cerrar sesion. Activar modo avion, abrirla y pulsar **Estudiar sin
   conexion** tras el intento de preparar la cuenta.
2. Abrir Saludos, completar la practica y volver. El resumen de XP y
   lecciones completadas debe permanecer igual.
3. Volver a habilitar la red y pulsar **Reintentar conexion**. Debe volver
   al inicio normal sin aplicar las respuestas offline.
4. Una cuenta sin resumen o con acceso denegado no puede usar el resumen
   de otra cuenta ni entrar por ese respaldo.

## Tareas y verificacion

- [x] Resumen local por cuenta y puerta de acceso ante fallos transitorios.
- [x] Catalogo y practica local sin escrituras ni recompensas.
- [x] Pruebas automatizadas de cache, acceso denegado, practica y reintento:
  `flutter test test/offline_study_test.dart test/profile_access_test.dart`.
- [x] Confirmar el recorrido con modo avion en un emulador Android.

## Evidencia Android (2026-11-26)

Pixel 4, Android 13 (API 33), APK debug con `main_emulator.dart`, cuenta
sintetica y servicios locales (Firebase Auth, Firestore, NestJS y PostgreSQL).
El primer intento de preparar el perfil requirio pulsar **Reintentar**.

- Con conexion: se abrio el curso y se confirmo el resumen local de 0 XP
  y 0 lecciones completadas.
- Con la app cerrada y sin cerrar sesion: se activo el modo avion y se
  verifico que Android no tenia red predeterminada. Al volver a abrir la app,
  **Estudiar sin conexion** mostro el catalogo y el resumen anterior.
- La practica de **Saludos** termino con 4/4. Al volver al catalogo el
  resumen siguio en 0 XP y 0 lecciones completadas.
- Al restaurar la red, **Reintentar conexion** volvio al curso normal
  con 0 de 30 lecciones completadas. No se uso produccion ni un telefono fisico.

# T05: Evidencia del ensayo integrado

Estado: verificaciones locales y GitHub Actions aprobadas.

## Comprobado localmente

| Verificacion | Resultado |
|---|---|
| Flutter, suite completa en VM | 136 aprobadas; una exclusiva de navegador omitida. |
| NestJS | Lint y build aprobados; 42 unitarias/contrato y 54 integraciones aprobadas con PostgreSQL aislado. |
| Chrome real, smoke aislado | Reserva atomica entre dos conexiones IndexedDB, persistencia tras recarga y limpieza exclusiva de la marca de Auth. |
| Flutter Web en Chrome con stack local | Inicio con ambas cuentas, ranking general/semanal, recuperacion del recibo desde la UI tras recargar y aislamiento del pendiente al cambiar de cuenta. |
| Flutter en Android Emulator | Inicio con ambas cuentas, ranking general/semanal, recuperacion de un recibo de 20 XP tras reiniciar y recuperacion de un envio pendiente tras reiniciar con la red restaurada. |
| Auth Emulator, NestJS y PostgreSQL | Dos cuentas sinteticas, bootstrap, CORS, rechazo de intento ajeno, recibo no consumido y reenvio exacto, XP unico y ranking general/semanal. Se cotejo el saldo con PostgreSQL en la comprobacion local. |

El ensayo de servicios usa HTTP desde Node, no Flutter: descarta el cuerpo
de una respuesta confirmada y repite la solicitud. Esto no demuestra por
si solo la recuperacion del diario desde la interfaz.

## Repetir el ensayo HTTP

Inicia los servicios de la [guia local](local-lab.md) y usa una terminal
nueva desde la raiz. La prueba concede XP solo a la cuenta demo del
laboratorio; no restablece sus saldos. Ejecutala sin otras actividades
concurrentes de esas cuentas para que las diferencias sean comparables.

```powershell
$env:CONFIRM_FLUTTER_REWARDS_TRIAL = 'demo-apugo'
$demo = Read-Host 'Clave de las cuentas demo locales' -AsSecureString
$env:REWARDS_TRIAL_PASSWORD = [System.Net.NetworkCredential]::new('', $demo).Password
try {
  node tools/rules-tests/rewards-trial-replay.manual.cjs
} finally {
  Remove-Item Env:REWARDS_TRIAL_PASSWORD
}
```

## Para cerrar T05

- [x] Chrome y Android: cambiar de cuenta con un envio todavia pendiente y
  verificar que la segunda cuenta no lo ve ni tiene la opcion de reenviarlo.
- [x] Android Emulator: desconectar la red al confirmar una practica de
  repaso, comprobar el pendiente, detener la app y restaurar la red.
  Al reabrir, el pendiente seguia visible para la primera cuenta. Tras
  pasar por la segunda cuenta y volver a la primera, el reenvio mostro
  un recibo de 30 XP.
- [x] [GitHub Actions 43371990266](https://github.com/Juanjo166/apugo-quechua/actions/runs/43371990266)
  aprobo Flutter, el smoke de Chrome, NestJS, PostgreSQL y el ensayo
  con Firestore emulado para el commit `1a1df52`. Sin fusion a `main`.

En Chrome se descarto una respuesta HTTP 200 de la confirmacion despues
del guardado. La segunda cuenta no vio el pendiente; la primera lo reenvio
y obtuvo el recibo. En Android se simulo falta de conectividad al enviar,
no se intercepto un 200 posterior al guardado. La ausencia de duplicados
se comprobo en el ensayo HTTP con PostgreSQL.

El AVD `Pixel_4` arranco. La primera compilacion fallo porque Firebase Auth
24.2.0 contiene metadatos Kotlin 2.3 y el proyecto usaba Kotlin 2.1. Se
ajustaron Kotlin a 2.3.21, AGP a 8.13.2 y Gradle a 8.13 segun las tablas de
[Android](https://developer.android.com/build/releases/agp-8-13-0-release-notes)
y [Kotlin](https://kotlinlang.org/docs/gradle-configure-project.html). Tras
el ajuste, la APK debug se compilo, se instalo y abrio en el AVD. La pantalla
mostro acceso denegado para la sesion que el AVD ya tenia guardada. Al
cerrarla y entrar con una cuenta demo, se completo el recorrido anterior.

En Chrome, FlutterFire conservaba una marca de emulador en `sessionStorage`
que solo restaura automaticamente en `localhost`. Al recargar en
`127.0.0.1`, la marca hacia que el SDK omitiera la conexion al emulador.
El arranque del laboratorio borra esa clave antes de inicializar Firebase,
sin borrar el diario ni modificar el arranque normal. Tras el ajuste,
el inicio de sesion se verifico en loopback y la UI recupero el recibo.

No se cambiaron la fuente activa ni las reglas publicadas. No se desplego
ni se usaron cuentas de produccion. SDD-007 se inicia tras completar T05.

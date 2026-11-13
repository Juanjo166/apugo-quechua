# SDD-006: Tareas y evidencias

Estado: T01 a T04 implementadas; T05 con ensayo local completo y CI remoto pendiente.

- [x] T01: Preparar configuracion y arranque seguro del laboratorio, fixtures
  de cuentas y guia del stack local. Probar flag ausente, plataforma/origen
  invalidos y ausencia de escrituras a Firestore (FLT-01/02).
- [x] T02: Implementar adaptadores HTTP tipados y diario por plataforma.
  Probar timeout, cambio de sesion, recarga, reinicio y colision de pendientes
  sin guardar tokens (FLT-03/04/05).
- [x] T03: Implementar UI debug de actividades, contrarreloj y recibos; probar
  reenvio identico, expiracion y perdida de respuesta con commit simulado
  (FLT-03/04/05). La verificacion con el stack completo queda en T05.
- [x] T04: Integrar ranking general/semanal con estados y refresco; probar
  XP exacto, fila propia y ausencia de mutaciones (FLT-06).
- [ ] T05: Ensayo integrado en Chrome y Android Emulator, regresion y CI.
  Registrar evidencia con cuentas sinteticas y limites pendientes para
  produccion (FLT-07).

T01: 35 pruebas Flutter de configuracion, widgets y regresion de acceso;
`npm run lint`, `npm run build` y `npm test` (42 aprobadas). Las migraciones
001 a 006 se aplicaron en PostgreSQL aislado. El smoke
`tools/rules-tests/flutter-trial-smoke.manual.cjs` con Auth Emulator real
del proyecto demo comprobo ambas cuentas, bootstrap, CORS, lectura de
ranking y reejecucion de la semilla sin reset de XP. Firestore no se inicio.
El smoke de servicios usa un cliente Node; Chrome y Android quedan para T05.

T02: analisis dirigido sin avisos y 25 pruebas Flutter aprobadas (una prueba
Web omitida en VM). Se verificaron timeout, reenvio identico, cambio de cuenta,
acuses y XP exacto. El [smoke de Chrome](local-lab.md#diario-web) confirmo
IndexedDB tras recargar y colision entre conexiones. El canal SQLite se
verifico desde Dart con mensajero simulado; no habia dispositivo Android
conectado para ensayar el reinicio nativo.

T03: analisis dirigido sin hallazgos y 28 pruebas Flutter aprobadas (una
prueba exclusiva de Chrome omitida en VM). Las pruebas de interfaz usan
HTTP simulado: recuperacion del mismo ID y cuerpo al reconstruir la pantalla,
XP visible solo tras el recibo, acuse de contrarreloj y manejo de expiracion
sin abrir otro intento automaticamente.

T04: `flutter analyze` sin hallazgos nuevos (los avisos existentes son de
`build/` y `tools/`, ajenos a este cambio) y 136 pruebas Flutter aprobadas en
el modulo (una exclusiva de Chrome omitida en VM), incluidas 6 nuevas en
`test/rewards_trial_ranking_panel_test.dart`. Se agrego
`RewardsTrialRankingPanel` (`lib/screens/rewards_trial/rewards_trial_ranking_panel.dart`)
usando el `RewardsTrialApi.ranking` y los modelos ya existentes, montado en
`_TrialHome` dentro de `rewards_trial_app.dart` junto al panel de actividades
(laboratorio aislado; el ranking legado de `leaderboard_screen.dart` no se
toco). Pruebas cubiertas: XP decimal mostrado como texto exacto sin redondeo
(incluye un valor de 19 digitos), fila propia marcada con `isMe` resaltada,
estado vacio sin inventar un puesto cuando la cuenta no aparece en el top,
error `503` con reintento manual sin mutar nada (el mock solo atiende
solicitudes `GET` a `/leaderboard`), una respuesta tardia del periodo
`all` llegando despues de cambiar a `weekly` que no sobrescribe lo mostrado
(se descarta por un contador de solicitud), refresco automatico al disparar
la señal que `RewardsTrialActivityPanel.onConfirmed` emite tras un recibo
confirmado, y una respuesta tardia de la cuenta anterior descartada al
cambiar de sesion. No se probo el refresco al abrir el laboratorio por
primera vez con el stack NestJS real en Chrome/Android; eso se cubre con el
ensayo integrado de T05.

T05: [ensayo local completado; CI remoto pendiente](evidence-t05.md). Al cerrar T05, iniciar
[SDD-007](../007-teacher-administration/roadmap.md) sin esperar el
despliegue. SDD-006 no despliega, migra datos reales ni cambia la fuente activa.

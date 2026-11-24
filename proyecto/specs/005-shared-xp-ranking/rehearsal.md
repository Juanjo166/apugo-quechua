# SDD-005: Ensayo mixto y conciliacion

## Escenario reproducible

El [ensayo automatizado](../../backend/test/shared-xp-rehearsal.integration.mjs)
usa NestJS por HTTP, PostgreSQL 17 en un esquema descartable, dos cuentas
sinteticas y un verificador de identidad simulado. Las operaciones son del
cliente HTTP de prueba; el reloj fijo solo existe en el arnes.

1. La primera cuenta inicia con 400 XP y 190 de su cupo diario ya consumidos.
   Confirma una leccion, dos practicas y un dialogo simultaneamente. La
   segunda cuenta inicia con 500 XP y confirma un contrarreloj con una
   respuesta registrada antes del cierre de la ventana.
2. Al llegar el lunes a medianoche en Lima, el ranking semanal queda vacio.
   La primera cuenta confirma un repaso con el cupo nuevo y repite el dialogo.
   Reenviar recibos de la semana anterior devuelve sus valores historicos.
3. Conciliar los siete recibos HTTP con los siete recibos SQL, sus semanas y
   las sumas por cuenta. Comparar saldo inicial mas recibos con el saldo SQL
   y el ranking HTTP, sin leer ni escribir datos reales de Firestore.

| Cuenta | XP inicial | Recibos semana anterior | Recibos semana nueva | XP final general | XP ranking semanal nuevo |
|---|---:|---:|---:|---:|---:|
| Primera | 400 | 95 | 38 | 533 | 38 |
| Segunda | 500 | 10 | 0 | 510 | No figura |

Antes del cambio de semana, las entradas semanales esperadas son 325 y 20
XP: incluyen el saldo semanal inicial (230 y 10). Al cambiar de semana, no
se reescribe la fila de quien no vuelve a jugar; el ranking filtra la semana
vigente. La primera cuenta recibe `10 XP` en total por las dos practicas
concurrentes y `30 XP` por la practica de la semana siguiente.

Para reproducir desde `backend`, compilar con `npm run build`, configurar
`TEST_DATABASE_URL` de PostgreSQL de pruebas en `127.0.0.1` y ejecutar
`node --test test/shared-xp-rehearsal.integration.mjs`. La suite de integracion
de CI ejecuta la misma prueba.

## Bloqueos antes de produccion

- Sustituir o bloquear escritores antiguos y scripts privilegiados; probar
  politicas por campo y adaptar lectores de Flutter, vidas, errores y logros.
- Conciliar un snapshot real con su revision y una barrera de escritura
  comprobada. No reabonar los recibos existentes ni reproducir intentos
  legacy sin identidad estable de intento.
- Definir provision, cambios y privacidad de los alias del ranking, ademas
  de observabilidad y recuperacion por cohorte, sin reabrir una fuente atrasada.
- Probar con el contenido y las sesiones definitivas. Medir capacidad y
  latencias por separado con k6; este ensayo no prueba 500 usuarios simultaneos.

Siguen vigentes las [barreras de SDD-004](../004-lesson-completion/cutover-rehearsal.md).
El ranking nuevo no alimenta el ranking publicado y Firestore sigue siendo la
fuente activa de la app. No se activa el flag de ensayo en produccion.

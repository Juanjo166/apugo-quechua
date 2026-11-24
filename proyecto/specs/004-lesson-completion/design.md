# SDD-004: Diseno del guardado y del corte

## Autoridad y almacenamiento

La [migracion 004](../../backend/migrations/004_create_lesson_completion_trial.sql)
separa la inscripcion y los saldos, el progreso mutable de ensayo, los
intentos y los recibos. No modifica las tablas historicas de SDD-003. La
inscripcion enlaza la cuenta SQL; los intentos fijan leccion, version de
ejercicios y politica. La version identifica el conjunto ordenado y no se
redefine mientras exista un intento que la use.

La clave primaria del recibo garantiza uno por intento. El caso de uso lo guarda
solo por insercion junto con su huella SHA-256 y el resultado de progreso de
esa confirmacion; `isCompleted = true`, `progressPercent = 1` y la fecha de
completado se derivan del hecho de estar confirmado. No se eliminan recibos
de forma que el mismo ID pueda volver a conceder XP. Verificar la ventana
de confirmacion y bloquear cuentas inactivas corresponde al caso de uso.

Inicializar el ensayo solo con fixtures: copiar historia por leccion y saldos
por separado, con revision de origen y comprobacion de paridad. Los puntos
de una leccion no son el saldo de XP. No volver a sembrar cuentas habilitadas.
La migracion no inscribe cuentas. La prueba de T02 carga un fixture de
saldos separado con la misma revision del historial, en una transaccion de
lectura repetible. PostgreSQL guarda los saldos como `BIGINT` y la prueba
los compara como cadenas decimales para no redondearlos en JavaScript.

## Intento, puntuacion y transaccion

1. Inicio: verificar identidad, disponibilidad de la leccion y elegibilidad.
   Fijar la version y el conjunto ordenado de preguntas con IDs estables y
   una fecha de vencimiento del servidor (30 minutos en el ensayo). No confiar en preguntas ni
   respuestas correctas enviadas por Flutter. Mantener versiones mientras
   existan intentos pendientes; limitar tamano y frecuencia de solicitudes.
2. Finalizacion: validar estructura, propiedad y contenido. El servidor
   reproduce la cola de ejercicios: un fallo reencola ese ejercicio; solo se
   acepta una secuencia que resuelva la cola sin eventos sobrantes. Puntuar
   `20` por acierto inicial y `10` por acierto en reintento; perfecta significa
   sin fallos. Versionar esa politica con los ejercicios del ensayo.
3. En una transaccion, bloquear la cuenta y luego el intento, siempre en el
   mismo orden. Comparar la huella de las respuestas normalizadas en su orden
   original. Si ya hay recibo, devolverlo o rechazar el conflicto antes de
   evaluar el vencimiento. Para un intento nuevo, verificar elegibilidad y
   aplicar todo en la misma confirmacion SQL. No hacer llamadas remotas en
   esa transaccion.

La primera finalizacion concede el puntaje entero como XP y una corona.
Una repeticion distinta concede `max(1, redondear(puntaje * 0.33))` para un
puntaje positivo y `0` para cero. Incrementar repeticiones una vez, conservar
el maximo historico y acumular perfeccion sin retroceder. Fijar dia y semana
con el reloj del servidor en `America/Lima` (lunes como inicio de semana),
no con la hora del cliente. Actividad en el mismo dia no sube la racha; el
dia consecutivo suma uno y un salto reinicia a uno. La zona es una decision
del ensayo y su diferencia frente al cliente debe reconciliarse antes del corte.

T01 fija `synthetic-lesson-1-v1` con tres ejercicios de opciones y politica
`v1`. Cada evento tiene solo `exerciseId` y `optionId`; se conservan el orden
y los IDs exactos. El limite es 128 eventos, incluidos los reintentos. El
calendario rechaza una ultima actividad posterior al instante de confirmacion.
T01 implementa las reglas puras; T03 las usa dentro de una transaccion SQL.
El reloj se consulta bajo el bloqueo para una confirmacion nueva. Al guardar,
PostgreSQL incrementa los saldos `BIGINT` directamente y reinicia el acumulado
semanal al cambiar la clave de semana. El reenvio no toca saldos ni progreso.

El cliente de prueba conserva el ID y las respuestas pendientes vinculados a
la cuenta antes de enviar. Ante timeout, reinicio o `503`, repite el mismo
envio y solo celebra tras el `200`. No reenvia pendientes con otra cuenta,
no inicia otro intento como recuperacion y nunca cae a escritura en Firestore.

## Activacion y cliente local

El proceso NestJS registra las rutas solo con `LESSON_COMPLETION_TRIAL=local-synthetic`,
`NODE_ENV=test` o `development`, `FIREBASE_PROJECT_ID=demo-apugo`, y
`FIREBASE_AUTH_EMULATOR_HOST` en `127.0.0.1` con puerto. `DATABASE_URL` debe
apuntar a `apugo_lesson_trial_test` en `127.0.0.1`, con puerto y sin parametros.
El servidor del ensayo escucha en loopback y no inscribe cuentas automaticamente.
Para probar manualmente, preparar la migracion 004 y una inscripcion sintetica
para el UID del emulador. Hay un limite de 20 inicios por cuenta por minuto.

Desde `backend` tras `npm run build`, el
[cliente de prueba](../../backend/test/lesson-trial-client.manual.mjs) acepta
`start 1`, `remember <attemptId> <respuestas.json>` y `resume` con
`node test/lesson-trial-client.manual.mjs`. Requiere `CONFIRM_LESSON_TRIAL_CLIENT=local-synthetic`,
`LESSON_TRIAL_URL`, `LESSON_TRIAL_UID`, `LESSON_TRIAL_ID_TOKEN` del emulador y
`LESSON_TRIAL_JOURNAL` (archivo local exclusivo para ese intento). El archivo
de respuestas contiene el arreglo de eventos, no el objeto HTTP envolvente.
El pendiente se guarda antes de `resume`, sin token, y se conserva como
evidencia incluso si se confirma. No reutilizarlo para otro intento o cuenta.

## Barreras para un corte futuro

En el sistema actual, practicas, dialogos, ajustes de racha, creacion de
perfil, logros y sincronizacion de ranking pueden leer o escribir estado
relacionado. Inventariar por campo y probar en un emulador que cada escritor
antiguo queda migrado, adaptado al unico escritor o bloqueado antes de dar
autoridad a PostgreSQL. No basta un flag de UI. Verificar reglas de Firestore
para clientes antiguos, escrituras en cola y el ranking; verificar por
separado los procesos privilegiados que no pasan por esas reglas.

El ensayo de corte debe cerrar admision antigua, bloquear escrituras, drenar
o clasificar las pendientes, tomar el estado final y reconciliar saldos e
historial antes de habilitar al escritor nuevo por cuenta. Los intentos
antiguos sin ID y con confirmacion incierta no se reproducen automaticamente.
Medir rechazos, conflictos y diferencias de saldos antes de habilitar cohortes.

Si hay fallo, pausar nuevas escrituras y preservar recibos e intentos
confirmados. No volver a habilitar Firestore con datos atrasados: exigir
conciliacion verificable y replay idempotente hacia el escritor elegido, o
reparar hacia adelante. No autorizar produccion sin probar este procedimiento
y resolver el cambio para los consumidores de perfil y ranking.

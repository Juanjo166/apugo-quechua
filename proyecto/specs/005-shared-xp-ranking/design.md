# SDD-005: Diseno del escritor y del ranking

## Un saldo y una transaccion

Reutilizar `lesson_completion_accounts` como saldo compartido del ensayo; no
crear otro saldo ni reescribir la migracion 004. Una migracion aditiva incorpora
el estado de practica (dia, XP consumido, sesiones), primeras finalizaciones de
dialogo, intentos y recibos por modalidad y el perfil publico sintetico de
ranking. Conservar los recibos de SDD-004 sin regenerarlos ni abonarlos de nuevo.

Extraer un unico componente de persistencia para las mutaciones de saldo.
Cada caso de uso abre una transaccion, bloquea primero `app_users` y la cuenta
del ensayo, luego el intento. Valida propiedad y recupera el recibo previo
antes de comprobar vencimiento. Si no hay recibo, calcula el cambio usando el
estado bloqueado y escribe el progreso propio de la modalidad, la recompensa
y su recibo juntos. No hay `addXp` publico ni llamadas remotas en la transaccion.
La conciliacion usa el saldo inicial mas los recibos posteriores, sin escribir
otro registro del mismo abono. `remainingToday` en un recibo es historico, no
una consulta de saldo actual.

T01 extrae `PostgresTrialXpBalance`: resuelve y bloquea la cuenta existente
y actualiza el saldo en la conexion de la transaccion del llamador. Los
acumulados `BIGINT` se suman en PostgreSQL. Si una modalidad no calcula
racha, puede conservar la existente y actualizar actividad; lecciones
siguen pasando los mismos cambios y guardando su recibo en la misma transaccion.

## Contenido, tiempo y reintentos

- Repaso y errores: fixtures con ejercicios ordenados, IDs estables y clave de
  correccion privada. No se leen errores personales reales. Validar una respuesta
  por pregunta, sin eventos extra. Versionar contenido y formula de puntuacion.
- Contrarreloj: `60 s` desde el inicio del servidor, no desde el reloj de Flutter.
  `POST /api/v1/practice-attempts/{attemptId}/answers` recibe un numero de
  secuencia; la primera aceptacion se registra dentro de la ventana, un reenvio
  identico recupera su acuse y una colision se rechaza. La confirmacion se abre
  al cerrar la ventana y solo usa eventos ya aceptados por el servidor; no
  acepta un lote tardio ni timestamps del cliente. El vencimiento de guardado
  es a los `30 min` del inicio, distinto del fin del juego. La ventana de
  respuestas incluye el inicio y excluye el segundo `60`; la de confirmacion
  incluye ese segundo y excluye el vencimiento. Confirmar antes del fin o
  enviar una respuesta nueva despues del fin y antes de vencer da `409`;
  un evento nuevo al vencer da `410`. Reenvios se comparan primero y no se
  recalifican. La secuencia comienza en `1`, es contigua y admite hasta `128`
  eventos, sin superar los ejercicios fijados. T03 valida la hora de cada
  evento y la secuencia bajo el bloqueo del intento; el esquema impide que
  un modo no cronometrado tenga eventos y que se duplique una secuencia.
- T03 limita los inicios de practica y dialogo en conjunto a 20 por cuenta
  por minuto. Una vez aceptada una respuesta, el acuse conserva la hora del
  servidor y no expone si fue correcta. El recibo de contrarreloj resume la
  secuencia guardada, no datos proporcionados en la confirmacion.
- Dialogos: fijar los pasos de eleccion y el XP base por version. Validar la
  secuencia de elecciones y redondear `aciertos * XP base / total de elecciones`;
  con cero elecciones, el puntaje es cero. El premio de repeticion se calcula
  por separado. Conservar la fecha de primera finalizacion sin inferirla de XP.
- El cliente de ensayo conserva el intento y reenvia solo para la misma cuenta.
  Una respuesta perdida no habilita otro intento como recuperacion. Un cliente
  legacy sin ID y con resultado incierto no puede reproducirse automaticamente.

## Ranking como consulta

Proyectar el ranking con una consulta sobre los saldos y los perfiles de ranking
en PostgreSQL, no con una tabla de saldos duplicada ni con un proceso de copia.
La primera lectura que empieza despues del commit puede ver el nuevo saldo;
una transaccion abortada nunca aparece. Consultar solo cuentas activas inscritas
con un alias sintetico explicito, independiente del correo, y un `rankingId`
opaco propio del ranking. Usarlo como desempate estable ascendente; los puestos
son ordinales consecutivos dentro del resultado. Filtrar el periodo antes de
limitar y devolver vacio si no hay actividad semanal. La
[migracion 006](../../backend/migrations/006_index_trial_leaderboard.sql)
agrega indices para orden general y filtro/orden semanal, y evita usar el
ID propio de cuenta como ID de ranking. `EXPLAIN` verifico ambos indices con
3.000 perfiles sinteticos adicionales; no es una medicion de carga.
No prometer capacidad para 500 usuarios ni rendimiento de produccion en esta entrega.

## Conciliacion y salida del ensayo

Sembrar saldo, semana, dia de practica, primeras fechas y progreso desde la
misma revision sintetica. Rechazar revisiones incompatibles o reinscripcion.
La [migracion 005](../../backend/migrations/005_create_activity_rewards.sql)
agrega las tablas del ensayo sin poblarlas. La prueba carga tope, contador y
primera fecha con la misma revision del saldo, sin modificar XP ni fabricar
recibos. La carga de prueba no es una herramienta de importacion real.
El ensayo no modifica Firestore ni alimenta el ranking publicado. Antes de un
corte real siguen vigentes las [barreras de SDD-004](../004-lesson-completion/cutover-rehearsal.md):
bloquear escritores legacy y privilegiados, adaptar consumidores, conciliar
datos reales, probar recuperacion y evitar dos fuentes con permiso de escritura.

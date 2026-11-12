# SDD-005: XP compartido y ranking autorizado

Estado: T01 a T04 verificadas; API y ranking solo en ensayo, sin activacion.
Depende de [SDD-004](../004-lesson-completion/tasks.md).

## Objetivo y alcance

Lecciones, practicas y dialogos comparten XP, pero hoy los clientes calculan
recompensas y escriben en Firestore. Antes de un corte real, comprobar que las
tres actividades pueden acreditar XP una sola vez en PostgreSQL y que el
ranking solo muestra saldos confirmados por el servidor.

La entrega es un ensayo con contenido y cuentas sinteticas. Flutter, Firebase
Auth y el guardado publicado no cambian; Firestore sigue siendo la fuente
activa real. No hay doble escritura, cambios de reglas, migracion de usuarios,
Redis ni despliegue. Vidas, errores personales, logros y cambios de interfaz
quedan fuera. Probar el ensayo no autoriza el corte de produccion.

## Requisitos y aceptacion

| ID | Requisito y resultado verificable |
|---|---|
| XP-01 | Un unico escritor SQL acredita el saldo total y semanal para las tres actividades. Concurrencia entre modalidades no pierde actualizaciones; saldo, progreso especifico y recibo se confirman juntos o ninguno se confirma. |
| XP-02 | El servidor asigna el ID, fija cuenta, contenido y politica y calcula XP desde respuestas verificadas. Reenvio identico recupera el recibo sin incrementar nada; contenido distinto tras confirmar da `409`; intentos ajenos no se revelan. El cliente no envia XP, tiempo ni saldo. |
| XP-03 | Errores, repaso y contrarreloj conservan `20`, `15` y `10` puntos por acierto respectivamente, con tope combinado de `200 XP` al dia. Con `190 XP` consumidos, dos sesiones concurrentes no conceden mas de `10 XP` en total. Una sesion con puntaje positivo cuenta como completada y actualiza racha incluso si el tope concede `0 XP`; una de puntaje cero no modifica contadores ni actividad. No crea progreso de leccion. |
| XP-04 | Dialogo: puntaje base por proporcion de aciertos, redondeado; primera finalizacion concede ese puntaje y repeticiones aplican `33%` redondeado, minimo `1` si fue positivo. Conserva la fecha de primera finalizacion, incluso si el primer puntaje fue cero. Actualiza actividad sin sumar racha directamente, coronas ni perfectas. |
| XP-05 | Dia y semana se calculan con el reloj del servidor en `America/Lima`, con semana desde el lunes. No se mueve una recompensa al periodo nuevo al reenviar un recibo anterior. Lecciones conservan la politica de SDD-004. |
| XP-06 | Ranking autenticado, de solo lectura y derivado del saldo SQL confirmado. General ordena por XP total y semanal solo muestra XP positivo de la semana actual. Empates se resuelven de forma estable. No expone email, UID Firebase, ID interno, respuestas ni perfiles privados. |
| XP-07 | Datos historicos sinteticos se reconcilian antes de habilitar el ensayo: saldos, tope diario, practicas y primeras fechas de dialogo se importan una sola vez con su revision. No se reconstruye XP desde puntajes ni se crean recibos ficticios. Pruebas y CI muestran aislamiento, paridad y limites pendientes para produccion. |

## Contratos HTTP

- `POST /api/v1/practice-attempts` inicia por `mode` (`mistakes`, `review`,
  `timed`); `POST /api/v1/practice-attempts/{attemptId}/complete` confirma y
  devuelve `score`, `xpEarned` y `remainingToday` al confirmar. Contrarreloj
  registra `sequence`, `exerciseId` y `optionId` en
  `POST /api/v1/practice-attempts/{attemptId}/answers` mientras su ventana este
  abierta y confirma sin cuerpo o con `{}`. Los otros modos envian `{answers}`.
- `POST /api/v1/dialogues/{dialogueId}/attempts` inicia;
  `POST /api/v1/dialogue-attempts/{attemptId}/complete` devuelve el recibo con
  `score`, `xpEarned`, `firstCompletion` y la fecha de primera finalizacion.
- `GET /api/v1/leaderboard?period=weekly&limit=20` devuelve `period`,
  `weekStart` (fecha Lima para semanal, `null` para general) y `entries` con
  `position`, `rankingId`, `displayName`, `xp`, `streak` e `isMe`. `xp` es una
  cadena decimal exacta. `period` admite `weekly` o `all`, por defecto `weekly`;
  `limit` por defecto `20`, rango `1..50`. No calcula el puesto propio fuera del top.

Todas las rutas requieren identidad Firebase y cuenta SQL activa; las de
escritura requieren ademas inscripcion en el ensayo. No se admiten selectores
de identidad. Sin cache compartida, fallback de escritura ni rutas de ajuste
manual. Conservar el contrato de lecciones de SDD-004.
Las rutas de actividades y ranking estan en [OpenAPI](../../backend/openapi.json) y se
registran solo con la configuracion local sintetica de SDD-004.

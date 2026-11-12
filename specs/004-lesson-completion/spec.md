# SDD-004: Guardado idempotente de lecciones

Estado: cerrada como ensayo; sin cambio de fuente activa ni corte de produccion.
Depende de [SDD-003](../003-lesson-progress/spec.md).

## Problema y objetivo

Hoy Flutter guarda la leccion y sus recompensas en Firestore. Si la escritura
se confirma pero se pierde la respuesta, reintentar puede sumar otra
repeticion y otro XP. Practicas y dialogos tambien actualizan contadores
compartidos. Un cambio solo en la pantalla no evita dos escritores activos.

Como estudiante, quiero recuperar el mismo resultado al reintentar un
guardado y recibir una nueva recompensa solo por un intento nuevo y valido.

## Alcance

Construir y ensayar el guardado transaccional en NestJS/PostgreSQL con un
catalogo de ejercicios versionado y sintetico, cuentas de prueba y un cliente
de prueba. Flutter publicado no se conecta a la escritura nueva. Firestore
conserva toda la operacion real. La copia SDD-003 sigue siendo historica.

Practicas, dialogos, vidas, errores, logros y ranking activo no se migran aqui.
Definir sus dependencias y un plan de corte no autoriza un despliegue, un
cambio de reglas ni la importacion de usuarios reales.

## Requisitos y aceptacion

| ID | Requisito y resultado verificable |
|---|---|
| CMP-01 | Solo una cuenta activa y habilitada por el servidor para el ensayo puede iniciar y completar sus intentos. El servidor asigna ID y fija leccion, version de ejercicios y vencimiento. Un intento ajeno y uno inexistente producen el mismo `404`. |
| CMP-02 | El servidor verifica que la secuencia resuelve los ejercicios requeridos y calcula puntaje y perfeccion. No acepta del cliente XP, puntaje, racha, UID, hora ni `isPerfect`. Secuencias invalidas no cambian datos. |
| CMP-03 | La primera finalizacion valida de un intento actualiza de forma atomica historial, XP total y semanal, coronas, racha, contador de perfectas y recibo. Un fallo a mitad no deja ningun efecto confirmado. |
| CMP-04 | Reenviar el mismo intento y respuestas devuelve el mismo recibo, incluso si se perdio la respuesta, paso el vencimiento o ya hubo otro intento. Mismo ID con contenido distinto tras confirmar da `409`. Concurrencia no duplica premios ni pierde actualizaciones. |
| CMP-05 | Una repeticion intencional usa un ID nuevo. No baja el mejor puntaje ni borra perfeccion; aplica el XP reducido y no concede otra corona. Probar limites de dia y semana con reloj del servidor. |
| CMP-06 | El ensayo inicia con un saldo e historial sinteticos reconciliados. No calcula XP historico desde `bestScore`. No escribe en Firestore ni actualiza ranking, logros o Flutter publicados. |
| CMP-07 | Documentar y ensayar el aislamiento entre escritores, el drenaje de intentos y la recuperacion. Prohibir el corte real si existen escritores antiguos sobre contadores compartidos o falta paridad y un rollback comprobado. |

## Contrato HTTP del ensayo

Ambas rutas requieren Firebase Bearer; sin selectores de usuario y sin cache.
Se registran solo en el laboratorio local; fuera de el devuelven `404`.
El [OpenAPI versionado](../../backend/openapi.json) describe ambas rutas.
`POST /api/v1/lessons/{lessonId}/attempts` inicia un intento y devuelve `201`
con ID, version, vencimiento y ejercicios sin clave de correccion.
`POST /api/v1/lesson-attempts/{attemptId}/complete` recibe solo la secuencia
ordenada de respuestas. Devuelve `200` con un recibo inmutable del intento:
ID, leccion, hora de confirmacion, puntaje, XP concedido, primera finalizacion
y resultado del progreso. El recibo refleja ese intento, no el perfil actual.

Errores: `400` cuerpo o respuestas invalidos; `401` sesion invalida;
`403` cuenta inactiva o no habilitada para el ensayo; `404` perfil, leccion
o intento no disponible; `409` contenido distinto para un intento confirmado;
`410` intento propio vencido sin confirmar; `413` solicitud demasiado grande;
`429` limite de inicios por cuenta; `503` dependencia temporalmente
indisponible. Un timeout no demuestra que el guardado haya fallado.

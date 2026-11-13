# SDD-006: Laboratorio de recompensas en Flutter Web y Android

Estado: T01 a T04 implementadas; ensayo integrado (T05) pendiente. Sin
activacion publicada.
Depende de [SDD-005](../005-shared-xp-ranking/tasks.md).

## Objetivo y alcance

Verificar desde Flutter Web y Android que una cuenta sintetica pueda iniciar
y confirmar una actividad, recuperar su recibo tras un fallo y consultar el
ranking SQL. Los ensayos HTTP anteriores no verifican persistencia del cliente,
cambios de sesion ni la experiencia de recuperacion en ambas plataformas.

El laboratorio es una pantalla separada y optativa, solo en debug con Firebase
Auth emulado, NestJS local y PostgreSQL descartable. Usa el catalogo sintetico
del backend para leccion, practicas y dialogo. No es el Inicio publicado ni
reemplaza contenido real. No migra usuarios, activa un corte, cambia reglas
de Firestore, despliega ni acredita la prueba de 500 usuarios. Windows de
escritorio y dispositivos fisicos quedan fuera de la aceptacion.

## Requisitos y aceptacion

| ID | Requisito y resultado verificable |
|---|---|
| FLT-01 | Activacion explicita y solo debug Web/Android emulado. Una combinacion de proyecto, plataforma u origen incorrecta falla antes de abrir el laboratorio. El arranque habitual y la prueba `apugo-pruebas` no se modifican. |
| FLT-02 | Firebase Auth emulado identifica; NestJS prepara la cuenta SQL y aplica su inscripcion del ensayo. El laboratorio no prepara perfil ni escribe en Firestore. Una cuenta no inscrita no puede iniciar actividades ni se cambia al flujo antiguo. |
| FLT-03 | Usar las rutas versionadas de SDD-004/005. Flutter no decide XP, fecha ni aciertos; muestra el XP del recibo confirmado. Contrarreloj envia respuestas en orden y confirma sin lote, con la ventana decidida por el servidor. |
| FLT-04 | Guardar el intento y el envio pendiente antes de transmitirlo. Tras timeout, `503`, reinicio o recarga, recuperar con el mismo ID y contenido; un `409` o `410` terminal se muestra sin crear otro intento automaticamente. Probar perdida de respuesta tras commit y que el XP no se duplica. |
| FLT-05 | Un pendiente solo se recupera para la misma cuenta y entorno. Cambiar sesion invalida respuestas en vuelo; otra cuenta no ve ni envia el pendiente. No se guardan tokens ni se incluyen respuestas, credenciales o UIDs en logs. |
| FLT-06 | Mostrar ranking general y semanal desde NestJS, con carga, vacio, error y reintento. Mostrar XP exacto sin redondear y marcar la propia fila con `isMe`; no inventar un puesto fuera del top. |
| FLT-07 | Verificar Web en Chrome y Android en emulador con el stack local. Registrar evidencia de inicio, confirmacion, reenvio, cambio de cuenta y ranking; incluir regresion del flujo legado y de las barreras de configuracion. |

## Estados visibles

Mostrar laboratorio y cuenta sintetica de forma clara. Separar `en curso`,
`guardando`, `pendiente de confirmar` y `confirmado`; una respuesta perdida
no equivale a guardado fallido. No celebrar ni mostrar XP calculado localmente.
Un segundo `401` pide iniciar sesion; `403` mantiene el laboratorio bloqueado;
`409` distingue conflicto de contrarreloj en curso; `410` marca un intento
vencido. `429`, timeout y `503` conservan el pendiente y permiten reintentar
cuando proceda. El ranking no se actualiza de forma optimista.

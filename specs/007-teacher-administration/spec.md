# SDD-007: Modulo docente y administracion

Estado: T06 con ensayo local aprobado; CI remoto pendiente. Sigue al
[cierre de SDD-006](../006-flutter-rewards-trial/evidence-t05.md) y no
requiere desplegar. Alcance de referencia: [RF09 a RF13](roadmap.md).

## Objetivo

Permitir que un profesor prepare contenido y evaluaciones y consulte el
progreso de sus estudiantes. Permitir que un administrador gestione las
cuentas y sus asignaciones con un historial verificable. El piloto usa
cuentas y datos sinteticos en Flutter Web y Android Emulator.

## Permisos

| Accion | Estudiante | Profesor | Administrador |
|---|---|---|---|
| Crear, editar, ordenar, publicar y archivar lecciones y recursos (RF09) | No | Solo contenido propio | No por defecto |
| Gestionar actividades y evaluaciones (RF10) | Ver y responder solo evaluaciones publicadas para su grupo; ver su propio resultado | Solo contenido propio; asignarlo a sus grupos | No por defecto |
| Ver reportes (RF11) | No tiene acceso al reporte docente | Solo estudiantes activos de sus grupos activos | No por defecto |
| Gestionar cuentas, roles y grupos (RF12) | No | No | Listar cuentas SQL, activar/desactivar, cambiar roles y asignar grupos |
| Consultar auditoria (RF13) | No | No | Lectura paginada; sin edicion ni borrado |

NestJS comprueba el rol y estado actuales en PostgreSQL y el alcance de
cada recurso. El cliente nunca elige el actor ni concede permisos. Un grupo
tiene un profesor responsable y puede incluir varios estudiantes. Un
estudiante puede pertenecer a varios grupos. Solo el administrador asigna
y retira miembros o responsables. El acceso se corta al retirar la
asignacion, desactivar la cuenta o cambiar su rol, aunque siga vigente su
sesion Firebase. Un cambio de responsable conserva el historial del grupo
pero no transfiere el derecho a editar contenido creado por otro profesor.

## Comportamiento

- **Contenido.** Una leccion propia admite recursos de texto o enlaces
  HTTPS, y actividades de opcion multiple. El profesor puede ordenar sus
  lecciones y los elementos de cada leccion. Los borradores no son visibles
  a estudiantes. Publicar crea una revision inmutable; editar prepara una
  revision nueva. Archivar impide nuevos usos, sin borrar historiales.
  Publicar aqui significa publicar en el piloto, no sustituir el catalogo
  empaquetado o activo. No se suben archivos ni se obtienen URLs en el servidor.
- **Evaluaciones.** El profesor prepara preguntas de seleccion simple y
  asigna una revision publicada a uno de sus grupos. Cada estudiante activo
  puede entregar una vez por asignacion. NestJS valida opciones y calcula
  aciertos; no entrega claves de respuesta antes de confirmar. Un reenvio
  identico devuelve el resultado existente, y uno distinto tras confirmar
  se rechaza. El resultado no cambia XP, ranking ni progreso legado.
- **Reportes.** Para un grupo propio, mostrar avance por leccion desde la
  proyeccion SQL disponible y resultados de evaluaciones de ese grupo.
  Mostrar la fecha del corte y distinguir sin datos de un resultado de cero.
  No consultar Firestore en tiempo real ni inventar progreso.
- **Administracion.** Gestionar cuentas SQL existentes, sin crear o eliminar
  identidades Firebase ni cambiar claves. Prohibir cambiar el propio rol o
  estado y dejar el sistema sin un administrador activo. Registrar cambios
  de rol, estado, responsable y miembros en la misma transaccion que el cambio.
  El historial incluye actor, accion, recurso, fecha y valores acotados;
  nunca tokens, UID Firebase ni contenido de respuestas.
- **Errores.** `401` sin identidad valida; `403` para rol o cuenta sin permiso;
  `404` si un recurso privado no existe o esta fuera del alcance del actor;
  `400` para datos invalidos; `409` para conflictos de version o estado.
  Flutter muestra carga, vacio, denegacion y error sin retener datos de la
  sesion anterior. Un error no se presenta como guardado exitoso.

## Criterios de aceptacion

| ID | Escenario verificable |
|---|---|
| DOC-01 | Con dos profesores y grupos distintos, uno crea, ordena, edita, publica y archiva contenido propio; no lee borradores ajenos ni modifica contenido de otro, aunque conozca el ID. |
| DOC-02 | Un alumno asignado entrega una evaluacion publicada y recibe aciertos calculados en servidor. Una revision nueva no altera resultados previos. Reenvio identico conserva un solo resultado; otro contenido recibe 409. |
| DOC-03 | Un alumno externo o retirado no abre ni entrega la evaluacion; no se devuelven claves antes de confirmar ni se modifican saldos XP. |
| DOC-04 | El profesor consulta solo su grupo, ve fecha del corte y distingue sin datos de cero. Tras retirar un alumno, deja de aparecer sin volver a autenticar al docente. |
| ADM-01 | Un administrador cambia el rol/estado y gestiona grupos; los roles no autorizados se rechazan y no se escribe nada. Ni el actor ni un UUID externo en el body amplian permisos. |
| ADM-02 | Cambios simultaneos no dejan cero administradores activos. Desactivar o cambiar rol invalida las operaciones posteriores sin esperar a que expire el token. |
| ADM-03 | Cada mutacion administrativa efectiva genera un evento; un fallo al escribirlo revierte el cambio. La consulta no permite modificar eventos ni expone datos sensibles. |
| QA-01 | Pruebas unitarias, HTTP/SQL y recorridos Flutter Web/Android con cuentas sinteticas. Regresion del flujo activo, sin despliegue ni migracion real. |

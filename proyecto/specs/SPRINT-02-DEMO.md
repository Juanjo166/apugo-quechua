# ApuGO: demo del Sprint 2 en cinco minutos

## Antes de presentar

- Usar la [version de entrega del Sprint 2](SPRINT-02.md) (`main` en
  `1b8b119`), no una copia con otros cambios. Arrancar
  [el piloto local](007-teacher-administration/local-pilot.md) desde esa
  revision (carpeta `proyecto/`). Tener Chrome abierto en `http://127.0.0.1:8081`.
- En esta version ya se puede agregar una pregunta a una evaluacion nueva
  desde Flutter; el respaldo sigue siendo recomendable por tiempo.
- Confirmar el acceso con Administracion A, Profesor A y Estudiante A.
  Usar solo la clave sintetica y no mostrarla al compartir pantalla.
- Preparar una evaluacion de respaldo sin responder con `--prepare-only`
  segun [la evidencia de T06](007-teacher-administration/evidence-t06.md).
  Darle un nombre distinto de la evaluacion principal. No entregar el
  respaldo durante el ensayo.

## Guion

| Tiempo | Que mostrar | Que explicar |
|---|---|---|
| 0:00–0:30 | Abrir el piloto y mostrar la version de entrega. | Sprint 2 es codigo verificado en entorno local, no despliegue. |
| 0:30–1:20 | Como Administracion A, revisar `groupA` y confirmar que Profesor A y Estudiante A esten asignados. Si ya estan, no hacer un cambio ficticio; mostrar un evento existente en Auditoria. | NestJS aplica los permisos y registra los cambios efectivos. |
| 1:20–2:40 | Como Profesor A, abrir un borrador preparado de tipo Evaluacion, publicarlo y asignar la revision a `groupA`. | La entrega queda ligada a esa revision. Publicar en el piloto no modifica el catalogo normal. |
| 2:40–3:40 | Como Estudiante A, abrir la evaluacion, responder y mostrar el recibo. | El servidor calcula el resultado. La evaluacion no concede XP. |
| 3:40–4:35 | Como Profesor A, abrir Mis grupos, seleccionar `groupA` y desplegar el estudiante para mostrar el resultado. | El reporte solo muestra estudiantes del grupo y distingue cero de ausencia de datos. |
| 4:35–5:00 | Mostrar el enlace de GitHub Actions de la ficha de version. | Chrome y Android tienen evidencia local; Redis y despliegue quedan fuera de este sprint. |

## Si falla un paso

- Si publicar o asignar tarda, usar la evaluacion de respaldo. Indicar que
  se preparo antes de la demo, no que acaba de publicarse.
- Si el entorno local no responde, abrir el enlace de CI y la evidencia de
  T06. Explicar que es evidencia previa y no una demostracion en vivo.
- Antes del dia de entrega, cronometrar el guion una vez en Chrome. El
  ensayo T06 ya verifico entregas y consultas desde Flutter, pero preparo
  las evaluaciones por HTTP; no sustituye el ensayo de este guion completo.

## Registro del ensayo final

Ensayo hecho sobre la version fija anterior `a1468c6`; no se repitio
cronometrado sobre `main`.

Estado: recorrido funcional aprobado en Chrome (Windows), con Auth
Emulator, NestJS y PostgreSQL locales. La compilacion web de depuracion
se genero desde `a1468c6`; no hubo cambios en archivos versionados de esa
copia. Se accionaron los controles de Flutter desde el arbol de
accesibilidad de Chrome, no mediante peticiones HTTP para los pasos del
guion. El borrador principal y el respaldo si se prepararon antes por API.

| Comprobacion | Resultado observado |
|---|---|
| Revision, fecha y tiempo | `a1468c6`, 2026-11-23. Del inicio de sesion de Administracion A al resultado del reporte: 1 min 51 s (13:35:22 a 13:37:13, Lima). No incluye arranque ni exposicion oral. |
| Administracion: grupo y auditoria visibles | `groupA` mostro dos estudiantes. Auditoria mostro el evento real `group.created`, generado al preparar el grupo de respaldo. |
| Profesor: publicacion y asignacion desde Flutter | Profesor A publico `Evaluacion demo Sprint 2`, reabrio el contenido y asigno la revision a `groupA`. Flutter mostro la confirmacion del servidor. |
| Estudiante: envio y recibo visibles | Estudiante A eligio A y entrego. El recibo mostro `1/1` e indico que la evaluacion no otorga XP. |
| Profesor: resultado visible en Mis grupos | `groupA` mostro el `1/1` de la entrega, el `0 %` de la leccion de Estudiante A y otro estudiante con `Sin datos de progreso`. |
| Respaldo e incidencias | El respaldo estuvo visible y no se entrego. Se uso una compilacion debug servida en loopback porque el servidor de depuracion de Flutter no arranco. Se ajusto un selector del ensayo automatizado; no fue necesario saltar la entrega. |

El ensayo no comprueba la exposicion oral ni el acceso al enlace de CI y
su artefacto con la cuenta de la docente.

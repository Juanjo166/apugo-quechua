# SDD-011: Clases con código, rol propio y preguntas del curso

Estado: implementada. Depende de [SDD-007](../007-teacher-administration/spec.md)
(módulo docente) y [SDD-009](../009-deployed-integration/spec.md) (despliegue).

## Objetivo

Que cualquier persona registrada use el módulo docente sin que un administrador
la inscriba: elige ser **profesor** (crea clases y evaluaciones) o **estudiante**
(se une a una clase con un código). El profesor arma evaluaciones con sus propias
preguntas o con preguntas de las 30 lecciones del curso.

## Requisitos y aceptación

| ID | Requisito y resultado verificable |
|---|---|
| CL-01 | `POST /api/v1/teaching-pilot/me/role {role: teacher|student}` inscribe la propia cuenta activa y fija su rol. Repetirlo es idempotente; cambiar de rol queda en la auditoría (`account.updated`). Las cuentas `admin` no cambian por esta vía (403). |
| CL-02 | `POST /teacher/groups {name}` crea una clase activa del profesor con un código único de 6 caracteres (alfabeto sin 0/O/1/I). `GET /teacher/groups` muestra el código y los estudiantes. |
| CL-03 | `POST /student/groups/join {code}` une al estudiante (sin distinguir mayúsculas). Código inválido: 400; inexistente o clase inactiva: 404; repetir no duplica membresía ni auditoría. `GET /student/groups` lista sus clases. |
| CL-04 | Cambiar de rol conserva las clases: un profesor que pasa a estudiante y vuelve recupera sus clases. |
| CL-05 | El reporte de la clase muestra el alias del ranking del estudiante (`displayName`) y, si no hay progreso importado, las lecciones registradas en el despliegue (SDD-009). |
| CL-06 | En el editor, "Agregar del curso" copia preguntas de cualquiera de las 30 lecciones como preguntas de evaluación (opción múltiple, emparejar y completar). Las de ordenar la frase no se ofrecen porque las evaluaciones son de opciones. |
| CL-07 | Perfil → Acciones muestra la entrada a Clases en toda cuenta cuando la app tiene API; quien no tiene rol ve el selector "Soy profesor / Soy estudiante". |

## Diseño

- Migración `011_teaching_classes.sql`: columna `join_code` (nula para grupos del
  administrador) con índice único parcial.
- Las transacciones de escritura reutilizan el bloqueo consultivo del módulo; la
  elección de rol usa `runSelf` (cuenta activa, sin inscripción previa).
- Contrato: `specs/007-teacher-administration/openapi.yaml` (18 rutas),
  regenerado en `backend/teaching-pilot.openapi.json`.

## Pruebas

- Integración `teaching-administration.integration.mjs` (subprueba SDD-011):
  rol propio, validaciones, clase con código, unión idempotente, lista del
  estudiante, reporte y conservación de clases al cambiar de rol.
- Flutter `course_question_import_test.dart`: las 30 lecciones aportan preguntas
  válidas (2 a 6 opciones, respuesta correcta presente, IDs UUID).

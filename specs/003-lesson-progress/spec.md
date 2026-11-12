# SDD-003: Proyeccion de progreso por leccion

Estado: esquema, normalizador, importador local y API verificados; cierre pendiente.
Fecha: 2026-11-11.
Depende de [SDD-001](../001-backend-auth/closure.md) y
[SDD-002](../002-lesson-catalog/spec.md).

## Problema y objetivo

Firestore guarda el progreso por numero de leccion en lessonsProgress.
Completar una leccion tambien afecta recompensas y otros datos del perfil;
mover esa escritura de forma aislada podria duplicar XP o dejar el ranking
desfasado. Antes de cambiar el guardado, necesitamos comprobar que el
historial por leccion se puede representar y consultar en PostgreSQL.

Como estudiante, quiero que mi historial conserve las mismas lecciones,
mejores puntajes y repeticiones cuando se prepare el cambio de almacenamiento.

## Alcance

Proyeccion de verificacion en PostgreSQL con importacion manual de snapshots
sinteticos y lectura privada desde NestJS. Se comprueba paridad y reejecucion.
Firestore sigue siendo la unica fuente activa: Flutter no lee ni escribe
esta proyeccion. No se importan usuarios reales ni se alteran datos existentes.

No se incluyen eventos de completado, XP acumulado o semanal, vidas, coronas,
rachas, logros, practicas, ranking, sincronizacion continua, cambio de fuente
en Flutter, Redis o produccion. bestScore es un puntaje historico, no un
credito de XP. Una entrega posterior definira el corte de escrituras y la
idempotencia de recompensas antes de activarlos.

## Requisitos

| ID | Comportamiento |
|---|---|
| PROG-01 | Asociar el snapshot a una cuenta SQL activa ya aprovisionada por UID Firebase. No crear cuentas ni aceptar email como identidad. Vincular lecciones por los IDs de SDD-002. |
| PROG-02 | Conservar por leccion isCompleted, bestScore, timesCompleted, progressPercent, lastCompletedAt e isPerfect. No inferir recompensas, completar huecos ni recalcular puntajes. |
| PROG-03 | Validar el snapshot completo antes de escribir. Omitir y contabilizar 98/99/100 como practicas historicas; rechazar otros IDs ajenos y entradas de curso invalidas. |
| PROG-04 | Repetir un snapshot no duplica ni incrementa nada; una revision anterior no sobrescribe la nueva. Misma revision con contenido diferente es conflicto sin cambios. |
| PROG-05 | El endpoint devuelve solo la proyeccion del usuario autenticado activo. Distingue sin snapshot de snapshot importado sin lecciones. No presenta datos desfasados como progreso actual. |
| PROG-06 | Importacion operativa local, sin endpoint de escritura ni acceso al Firebase publicado. No toca Firestore, app_users, XP ni el flujo de Flutter. |

## Contrato HTTP

`GET /api/v1/progress/lessons` exige Firebase Bearer. Resuelve la identidad
por el guard y la cuenta SQL; no acepta UID, rol ni otros selectores en query.

```json
{
  "data": {
    "source": "firestore_snapshot",
    "sourceUpdatedAt": "2026-11-11T12:00:00.123456Z",
    "lessons": [
      {
        "lessonId": 1,
        "isCompleted": true,
        "bestScore": 120,
        "timesCompleted": 2,
        "progressPercent": 1,
        "lastCompletedAt": "2026-11-10T12:00:00.654321Z",
        "isPerfect": false
      }
    ]
  }
}
```

Orden ascendente por lessonId; solo entradas importadas, hasta 30. Una
importacion vacia devuelve 200 con lessons vacio. Sin snapshot devuelve
404 progress_not_initialized; sin cuenta SQL conserva profile_not_initialized.
401 para token invalido/ausente, 403 para cuenta inactiva, 400 para query,
503 para dependencias caidas y 500 para error inesperado. Envelope y requestId
de SDD-001, Cache-Control: no-store. Sin identificadores personales, XP ni ranking.

## Criterios de aceptacion

| ID | Resultado verificable |
|---|---|
| AC-01 | Migracion desde cero y desde 001/002; restricciones de usuario, leccion y unicidad; cuentas y catalogo existentes quedan intactos. |
| AC-02 | Fixture con progreso parcial, repeticiones, puntaje, perfeccion y fecha conserva los valores esperados; 98/99/100 no crean filas de curso. |
| AC-03 | Usuario no aprovisionado, datos invalidos o IDs desconocidos no escriben una proyeccion parcial. |
| AC-04 | Importar la misma revision dos veces conserva el resultado; una vieja no pisa la nueva; conflicto y error hacen rollback, incluso con ejecuciones concurrentes. |
| AC-05 | API devuelve solo el progreso propio. Rechaza token ausente, cuenta inactiva y selector ajeno. Distingue 404 de 200 vacio. |
| AC-06 | Contrato OpenAPI y pruebas SQL/HTTP/CI pasan; comparar un fixture con la vista de progreso de Flutter sin cambiar el flujo publicado ni sumar XP. |

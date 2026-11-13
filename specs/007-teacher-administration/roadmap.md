# SDD-007: Modulo docente y administracion

Estado: programada para despues de cerrar SDD-006 T05. No requiere desplegar
SDD-006. Este documento registra el alcance acordado; no es una especificacion
aprobada ni evidencia de implementacion.

## Alcance de referencia

Los [requisitos funcionales de la arquitectura](https://github.com/Juanjo166/ArquitSoft-APUGO-Juan-Huaman/blob/main/docs/01-analisis-de-sistema/03-requisitos-funcionales.md#L15-L19)
distinguen dos responsabilidades:

| Rol | Requisitos |
|---|---|
| Profesor | Crear, actualizar y organizar lecciones y recursos (RF09), gestionar actividades y evaluaciones (RF10), y consultar reportes de progreso de sus estudiantes (RF11). |
| Administrador | Gestionar usuarios y asignar roles (RF12), y auditar operaciones administrativas (RF13). |

## Primer paso despues de T05

Redactar la especificacion y los criterios de aceptacion antes de programar:
definir la matriz de permisos, como se vinculan profesores y estudiantes,
que datos muestran los reportes y que operaciones se auditan. Firebase Auth
identifica la cuenta; NestJS verifica los permisos sobre los recursos y
PostgreSQL conserva las relaciones y datos de negocio. Ocultar una opcion en
Flutter no sustituye la autorizacion del backend.

El plan de implementacion incluira API, pantallas Flutter y pruebas con
cuentas sinteticas. La verificacion debe demostrar tanto el acceso permitido
como el rechazo a operaciones fuera del rol o de la asignacion.

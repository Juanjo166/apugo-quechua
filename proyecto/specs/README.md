# Desarrollo guiado por especificaciones (SDD)

Este directorio describe cambios futuros de ApuGO. `OPENSPEC.md` describe el MVP
existente; una especificacion no constituye evidencia de implementacion.

## Flujo de trabajo

1. Especificar alcance, comportamiento, errores y criterios de aceptacion.
2. Registrar decisiones, contratos y plan de implementacion.
3. Implementar tareas trazadas a los requisitos.
4. Ejecutar pruebas y adjuntar resultados reproducibles.
5. Actualizar el estado real y la documentacion del sistema.

Estados: especificada -> en implementacion -> en verificacion -> completada.
Un cambio de contrato actualiza primero su especificacion y sus criterios.
Las decisiones de infraestructura pendientes se resuelven antes de desplegar.

## Registro

| ID | Especificacion | Estado |
|---|---|---|
| SDD-001 | [Backend inicial y autenticacion](001-backend-auth/spec.md) | [Cierre tecnico](001-backend-auth/closure.md) en el alcance acordado; excepcion V04 documentada |
| SDD-002 | [Catalogo de lecciones de solo lectura](002-lesson-catalog/spec.md) | Completada; [Chrome, Android y CI aprobados](002-lesson-catalog/evidence-smoke.md) |
| SDD-003 | [Proyeccion de progreso por leccion](003-lesson-progress/spec.md) | [Cerrada](003-lesson-progress/tasks.md), con paridad y CI; sin corte de produccion |
| SDD-004 | [Guardado idempotente de lecciones](004-lesson-completion/spec.md) | [Cerrada](004-lesson-completion/tasks.md) con ensayo y CI; sin corte de produccion |
| SDD-005 | [XP compartido y ranking autorizado](005-shared-xp-ranking/spec.md) | [Cerrada](005-shared-xp-ranking/tasks.md) con ensayo y CI; sin corte de produccion |
| SDD-006 | [Laboratorio Flutter Web y Android](006-flutter-rewards-trial/spec.md) | [Cerrada](006-flutter-rewards-trial/evidence-t05.md) con ensayo local y CI; sin corte de produccion |
| SDD-007 | [Modulo docente y administracion](007-teacher-administration/spec.md) | [Cerrada](007-teacher-administration/evidence-t06.md) con ensayo local y CI; sin despliegue |
| SDD-009 | [Integracion desplegada de lecciones y ranking](009-deployed-integration/spec.md) | [Completada y desplegada](009-deployed-integration/tasks.md) en Railway, Supabase y Vercel (Sprint 3) |
| SDD-010 | [Cache compartida con Redis](010-redis-cache/spec.md) | Implementada; [evidencia](../../docs/06-sprint-3/cache-redis.md) |
| SDD-011 | [Clases con código, rol propio y preguntas del curso](011-clases-por-codigo/spec.md) | Implementada |

Cada entrega especificada incluye `spec.md` (comportamiento), `design.md` (decisiones y
estructura) y `tasks.md` (ejecucion y evidencias).

## Arquitectura objetivo acordada

- Flutter: entrega Web y Android. Windows de escritorio queda fuera del
  alcance de distribucion y aceptacion.
- Firebase Auth: registro e inicio de sesion; conserva las cuentas existentes.
- NestJS y TypeScript: monolito modular con Clean Architecture.
- PostgreSQL: datos de negocio; migracion gradual desde Firestore.
- Redis: cache compartida de catalogo y ranking (SDD-010), en Railway.
- Groq: tutor IA mediante el backend; traslado del proxy en otra entrega.
- Despliegue (Sprint 3): Vercel para Flutter Web, Railway para NestJS y
  Supabase para PostgreSQL. Ver [docs/06-sprint-3](../../docs/06-sprint-3/README.md).

Referencia academica: [arquitectura objetivo](https://github.com/Juanjo166/ArquitSoft-APUGO-Juan-Huaman).
Conservar Firebase Auth es una adaptacion de esa propuesta: PostgreSQL no guarda
contrasenas. El ADR local de SDD-001 registra esta decision.

## Seguimiento de la rubrica

Consultar el [paquete de entrega del Sprint 2](SPRINT-02-ENTREGA.md)
para la trazabilidad especifica con el PDF de esa entrega.

| Criterios | Evidencia prevista |
|---|---|
| 1-2: problema, requisitos, analisis y diseno | Especificaciones, escenarios y decisiones vinculados |
| 3: arquitectura de alto y bajo nivel | C4, contratos, modelo y secuencias por entrega |
| 4: SDD | Historial de especificaciones, tareas y verificaciones |
| 5-6: unitarias, integracion y E2E | Casos y resultados ejecutados por entrega |
| 7: UI/UX | Flujos, estados y validacion en Flutter |
| 8-9: escalabilidad de cliente, backend y base de datos | Mediciones, indices, pools y comparacion de recursos |
| 10: dominio, DNS y CDN | Configuracion y comprobaciones del despliegue |
| 11: cache | Redis, expiracion, invalidacion y pruebas de fallo |
| 12: CI/CD | Pipelines y ejecuciones verificables |
| 13: k6 | Escenario representativo de 500 usuarios y resultados |
| 14: codigo y base de datos en GitHub | Codigo, migraciones y datos sinteticos; sin secretos |
| 15-16: informe y presentacion | Evidencias y demostracion con limitaciones documentadas |

SDD-001 inicia esta trazabilidad; no completa por si sola la rubrica. La prueba
de 500 usuarios requiere su propia especificacion de carga, no solo un conteo
de conexiones ni una suscripcion de pago.

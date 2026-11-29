# SDD-009: Tareas y evidencia

| Tarea | Estado | Evidencia |
|---|---|---|
| T01 Strategy `ReportedResultGrader` y contrato de 8 preguntas | Hecha | `test/reported-lesson-result.test.ts`, `test/course_progress_api_test.dart` |
| T02 Inscripcion automatica y alias del ranking | Hecha | `test/reported-lessons.integration.mjs` |
| T03 Configuracion de produccion (cuenta de servicio, CA, CORS) | Hecha | `test/config.test.ts` |
| T04 RLS en Supabase (migracion 010) | Hecha | Logs de Railway: `Migraciones aplicadas: 10.` |
| T05 Cliente Flutter y pantallas de leccion y ranking | Hecha | `flutter analyze`, `flutter test` |
| T06 Despliegue Railway + Supabase + Vercel | Hecha | [Procedimiento](../../../docs/06-sprint-3/despliegue.md) |
| T07 Carga de 2000 VU contra la API publicada | Hecha | [Evidencia](../../../docs/06-sprint-3/evidencia.md) |

Verificacion local antes del despliegue: backend 53/53 unitarias y de
contrato, 66/66 de integracion contra PostgreSQL 17, Jest 24/24 (95.31 %),
lint limpio; Flutter analyze limpio y pruebas en verde.

# SDD-009: Diseno

## Estrategia de calificacion

`LessonAttempts` recibe un `LessonGrader` (patron Strategy):

| Estrategia | Uso | Cuerpo de `complete` |
|---|---|---|
| `AnswerKeyGrader` | Ensayo sintetico SDD-004 | `{ "answers": [...] }` |
| `ReportedResultGrader` | Produccion (`LESSON_COMPLETION=reported`) | `{ "result": { "correctFirstTry": n } }` |

El controlador exige exactamente el campo de la estrategia activa
(`submissionField`). `course-lesson-results.ts` publica la version
`apugo-lessons-v1`: 30 lecciones x 8 preguntas. La prueba Flutter
`course_progress_api_test.dart` falla si la app cambia esa cantidad.

## Persistencia

- `PostgresLessonCompletionStore(pool, { enroll: true })` y
  `PostgresRankingProfileRepository` bloquean el saldo con
  `PostgresTrialXpBalance.lock(..., { enroll: true })`, que crea la fila de
  `lesson_completion_accounts` con saldo cero si falta.
- Migracion `010_enable_row_level_security.sql`: activa RLS en todas las
  tablas porque Supabase expone el esquema `public` por su API REST. El backend
  se conecta como propietario y no se ve afectado.

## Configuracion

`config.ts` valida al arrancar:

- `LESSON_COMPLETION=reported` solo en `production` o `development` y nunca junto
  al ensayo sintetico.
- `FIREBASE_SERVICE_ACCOUNT_BASE64`: JSON de cuenta de servicio; su
  `project_id` debe ser `apugo-a6a3e`.
- `DATABASE_SSL_CA_BASE64`: CA de Supabase; el pool usa
  `ssl: { ca, rejectUnauthorized: true }`.

## Flutter

- `CourseProgressApi` (HTTP, token Firebase, un reintento ante `401`, sin
  seguir redirecciones).
- `CourseProgressSync` (singleton): solo activo si la app se compilo con
  `API_BASE_URL`. `lesson_screen.dart` abre el intento al iniciar y lo confirma
  despues de guardar en Firestore. `leaderboard_screen.dart` lee el ranking del
  servidor.

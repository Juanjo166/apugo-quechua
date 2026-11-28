# SDD-007: Tareas y evidencias

Estado: T01 a T07 completadas con ensayo manual en cuenta real. El despliegue
queda fuera del alcance.

- [x] T01: Cerrar contratos OpenAPI, esquema SQL aditivo, reglas de
  concurrencia, activacion local y fixtures. Trazar DOC-01 a DOC-04,
  ADM-01 a ADM-03 y QA-01 antes de implementar rutas.
- [x] T02: Implementar permisos, grupos, cuentas y auditoria.
  Probar limites de alcance, retiro de permisos y rollback (ADM-01 a ADM-03).
- [x] T03: Implementar autoria, orden, revisiones y publicacion de
  lecciones/recursos/actividades del piloto (DOC-01).
- [x] T04: Implementar evaluaciones y reportes sobre datos SQL.
  Probar versionado, aislamiento, reenvio y ausencia de cambios de XP
  (DOC-02 a DOC-04).
- [x] T05: Integrar pantallas Flutter para profesor, administrador y
  estudiante; probar estados y cambio de cuenta (DOC-01 a DOC-04, ADM-01 a ADM-03).
- [x] T06: Ensayar recorridos completos en Chrome y Android Emulator
  y registrar CI y limites para produccion (QA-01).
- [x] T07: Integrar el modulo en `lib/main.dart` (no solo
  `main_emulator.dart`), con cuentas reales de Firebase en vez de
  sinteticas, y rediseñar la UI con el theming de ApuGO.

## Evidencia de T01

- `node specs/007-teacher-administration/validate-contract.cjs` desde la
  raiz, con dependencias del backend: 14 rutas OpenAPI y fixture verificados.
- PostgreSQL local: migracion 001 mas el borrador crearon 9 tablas en un
  esquema aislado dentro de una transaccion revertida al final. No se aplico
  ninguna migracion permanente ni se ejecutaron pruebas HTTP del modulo.

## Evidencia de T02

- Migracion aditiva 007, contrato separado de las rutas T02 y
  [guia del piloto local](local-pilot.md).
- Lint, compilacion, 43 pruebas unitarias/contrato y 59 de integracion
  aprobadas. HTTP y PostgreSQL comprobaron rutas desactivadas por defecto,
  CORS, alcance por grupo, inscripcion, concurrencia de dos administradores,
  auditoria paginada, rechazo de cursor ajeno y rollback si falla auditoria.
- En el stack local con Auth Emulator, la semilla se ejecuto dos veces y
  la misma cuenta admin obtuvo 200; el profesor obtuvo 403. No se uso
  Firestore ni se probaron pantallas Flutter o CI remoto de esta entrega.

## Evidencia de T03

- Migracion 008 y rutas privadas de contenido. Publicar conserva una
  revision inmutable; archivar bloquea nuevas ediciones y publicaciones.
- Lint, compilacion, 43 pruebas unitarias/contrato y 60 de integracion
  aprobadas. HTTP/SQL cubren aislamiento entre docentes, entradas invalidas,
  orden, paginacion, ediciones concurrentes y rechazo de UPDATE/DELETE
  sobre revisiones publicadas. La identidad de esta prueba es sintetica
  simulada; no se desplego ni se activo el catalogo del piloto.

## Evidencia de T04

- Migracion 009: asignaciones a revisiones publicadas y un resultado por
  estudiante y asignacion. El contrato servido incluye las 14 rutas funcionales.
- Lint, compilacion, 43 pruebas unitarias/contrato y 61 de integracion
  aprobadas. HTTP/SQL verifican que no se exponen claves de respuesta,
  reenvio concurrente sin duplicados, rechazo de otro contenido, revision
  fijada, aislamiento de grupos y retiro de acceso. El reporte distingue
  cero de ausencia de datos. Saldos XP y proyeccion permanecen intactos.
- Pruebas con identidades simuladas; sin Flutter, CI remoto ni despliegue.

## Evidencia de T05

- Flutter habilita un arranque explicito para el piloto. El rol se consulta
  en NestJS. El administrador gestiona cuentas y grupos y lee auditoria;
  el profesor edita y publica contenido, asigna revisiones y ve reportes;
  el estudiante entrega y consulta su resultado sin XP.
- Analisis dirigido limpio y 143 pruebas Flutter aprobadas (una exclusiva
  de Chrome omitida en VM), incluidas siete nuevas con transporte
  simulado: barreras de configuracion, refresco de token, respuestas
  tardias, cambio de cuenta con dialogo abierto, cuenta y auditoria,
  autoria/publicacion y reintento de una entrega.
- El recorrido con el stack real en Chrome y Android Emulator y el CI
  remoto corresponden a T06. No se publico ni se desplego el piloto.

T06: [ensayo integrado local en Chrome y Android y CI remoto](evidence-t06.md)
aprobados. La rama no se fusiono a `main`.

## T07: integracion en la app real (en curso)

Motivada por la necesidad de demostrar los 9 modulos de ApuGO desde una sola
app el dia de la entrega, no solo desde el binario de depuracion.

- **Bug corregido**: `teaching_pilot_editors.dart` lanzaba `Duplicate keys
  found` al abrir "Agregar pregunta" en una evaluacion nueva (el selector de
  "Respuesta correcta" usaba `ValueKey(_correct)`, igual a la clave de la
  primera opcion). Ahora usa una clave estable ajena al valor. Prueba nueva
  en `test/teaching_pilot_test.dart` reproduce el click y confirma que no
  revienta.
- **Backend**: nueva variante `TEACHING_PILOT=local-integrated` en
  `config.ts` que registra las rutas del piloto sin forzar Auth Emulator ni
  `NODE_ENV=test`, verificando tokens reales con
  `ManagedFirebaseIdentityVerifier` (igual que SDD-002..006). Nuevo endpoint
  `GET /api/v1/teaching-pilot/me` que devuelve el rol propio (o `null` si la
  cuenta no esta inscrita, sin lanzar 403) — documentado en el contrato
  OpenAPI y cubierto por 2 pruebas de configuracion nuevas.
- **Flutter**: `lib/services/backend/teacher_access.dart` (nuevo) resuelve el
  rol contra el backend real usando la sesion de Firebase ya autenticada —
  sin cuentas sinteticas, sin pantalla de login propia. `ProfileScreen`
  muestra un boton "Panel docente"/"Panel de administracion" solo si el rol
  resuelto no es nulo, y abre `TeacherEntryScreen`, que reutiliza
  `TeachingWorkspace` (el mismo que usa el laboratorio de SDD-006/007).
  Rediseño visual de `teaching_pilot_views.dart`/`editors.dart`: colores y
  tipografia de `AppColors`/`ThemeColors`, y `LoadingMascot`/`ErrorState`/
  `EmptyState` de `lib/widgets/loading_states.dart` en vez de indicadores
  genericos. `main_emulator.dart` y el laboratorio sintetico no se tocaron.
- Pruebas: `flutter analyze` sin hallazgos; 148 pruebas Flutter aprobadas
  (incluye 4 nuevas en `test/teacher_access_test.dart` y la del bug). Backend:
  `npm run build`, `npm run lint` y `npm test` (44 pruebas) aprobados.
- **Ensayo manual con cuenta real**: el usuario se registro con su correo
  real (cuenta real del administrador) en la app normal, obtuvo un service
  account de Firebase Admin para `apugo-a6a3e` y lo uso con
  `npm run teacher:promote <correo> admin` para obtener rol `admin` en la
  base de desarrollo principal (`apugo`, migraciones 001-009 aplicadas ahi
  mismo). Con el backend en `TEACHING_PILOT=local-integrated` (puerto 3000,
  `FIREBASE_PROJECT_ID=apugo-a6a3e`, credenciales reales, sin Auth Emulator)
  y Flutter corriendo con `--web-hostname 127.0.0.1 --dart-define=API_BASE_URL=http://127.0.0.1:3000`,
  inicio sesion real, vio el boton "Panel de administracion" en Perfil y
  entro al panel: titulo "ApuGO · Docente", subtitulo "Tu cuenta real de
  ApuGO", y su cuenta real (`admin · active`) listada con su UID real de
  Firebase. Bloqueo encontrado y resuelto: `flutter run` abrio inicialmente
  en `localhost`, pero el backend solo acepta el origen exacto
  `http://127.0.0.1:8082` (CORS) — se soluciono relanzando con
  `--web-hostname 127.0.0.1` en vez de cambiar la URL a mano (eso rompia la
  conexion de depuracion de Flutter).

- **Ensayo de los 9 modulos**: auditoria de codigo confirmo que los 9
  modulos (Curso, Motor de leccion, Economia, Practica, Dialogos,
  Progreso/logros/ranking, Tutor IA, Autenticacion/Perfil, Docente/
  Administracion) siguen presentes, importados y alcanzables desde la
  navegacion real (4 tabs de `HomeScreen` + boton condicional de
  `ProfileScreen` para el modulo 9); `flutter analyze lib/` sin hallazgos.

- **Ensayo de profesor y alumno con cuentas reales**: `promote-teacher-
  admin.ts` ahora tambien acepta rol `student` (antes solo admin/teacher).
  Se inscribieron dos cuentas reales mas: una de profesor
  y otra de estudiante. Como admin se creo el grupo
  "Apunianos" con ambas cuentas. Como profesor se creo una evaluacion nueva
  ("Examen_1") con una pregunta agregada desde cero —sin el bug de claves
  duplicadas—, se publico y se asigno al grupo (el primer intento de
  "Asignar evaluacion" no persistio en `teaching_pilot_assignments`; un
  segundo intento si funciono, verificado contra la base). Como alumno se
  vio y respondio la evaluacion asignada, mostrando el recibo. Como
  profesor, el reporte del grupo mostro el resultado del alumno. Flujo
  completo admin → profesor → alumno → reporte verificado end-to-end con
  tres cuentas reales de Firebase, sin cuentas sinteticas ni Auth Emulator.

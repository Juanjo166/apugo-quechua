# Traspaso de ApuGO

## Punto de reanudacion

**SDD-007 cerrada, incluido T07: modulo docente/admin integrado en la app
real (`lib/main.dart`), con cuentas reales de Firebase y rediseño visual.**
Ver [tasks.md#T07](007-teacher-administration/tasks.md) para la evidencia
completa, incluido el ensayo manual con la cuenta real
del administrador. Pendiente para otra sesion: probar los roles
profesor/estudiante con una segunda cuenta real (solo se probo admin). El
[ensayo local y CI de T01-T06](007-teacher-administration/evidence-t06.md)
pasaron en la revision `4ae981d`, publicada desde `build/sdd007-ci-review` sin
fusion a `main`. No desplegar ni activar el piloto en produccion.
SDD-006 T05 se cerro con ensayo local en Chrome y Android y
[GitHub Actions aprobado](https://github.com/Juanjo166/apugo-quechua/actions/runs/43371990266)
en `1a1df52`, publicado en `codex/sdd-006-flutter-rewards-trial` desde
`build/sdd006-ci-review`. No se fusiono a `main`.
El usuario aprobo ese orden y pidio dejar el despliegue para mas adelante.

Trabajar sobre la misma copia local: `D:\Documents\Coding\ApuGO\duolingo_clone`.
Al preparar este traspaso, `git branch --show-current` devolvio
`codex/sdd-002-lesson-catalog`, pero el arbol local tiene cambios de varias
entregas, incluidos archivos sin seguimiento. Revisar `git status --short`
antes de tocar nada. No asumir que clonar GitHub o abrir otro worktree trae
este avance; no cambiar de rama, limpiar, revertir ni publicar en bloque.
Si se necesita trasladar el trabajo, acordar primero como conservar los
cambios locales y separar los que no correspondan a la entrega.

## Que ya esta hecho

| Entrega | Resultado documentado |
|---|---|
| [SDD-001](001-backend-auth/closure.md) | NestJS/PostgreSQL, bootstrap y perfil con Firebase Auth; acceso Web/Android probado. Se omitio la prueba real de token de otro proyecto por decision del usuario; emisor y audiencia incorrectos tienen cobertura sintetica. |
| [SDD-002](002-lesson-catalog/tasks.md) | Catalogo de lecciones de solo lectura; evidencia de Chrome, Android y CI. |
| [SDD-003](003-lesson-progress/tasks.md) | Proyeccion del progreso con paridad y CI; sin migracion productiva. |
| [SDD-004](004-lesson-completion/tasks.md) | Confirmacion idempotente de lecciones, recibos y ensayo de corte; sin activar el corte. |
| [SDD-005](005-shared-xp-ranking/tasks.md) | XP compartido, practicas/dialogos y ranking SQL con contrato y ensayo; sin activar el corte. |
| [SDD-006 T01-T04](006-flutter-rewards-trial/tasks.md) | Laboratorio debug aislado, cliente HTTP tipado, diario por plataforma, UI de actividades, recibos, reenvio y ranking. |

Ultima verificacion de T03: analisis dirigido sin hallazgos y 28 pruebas
Flutter aprobadas, una exclusiva de Chrome omitida en VM. Las pruebas de
interfaz simularon perdida de respuesta tras el guardado, reenvio con el mismo
ID y cuerpo, acuse de contrarreloj y vencimiento sin iniciar otro intento.
T02 ya comprobo IndexedDB tras recarga en Chrome; SQLite se probo con
mensajero simulado, no con reinicio de la app en Android Emulator. No
confundir estas pruebas con T05 ni con la prueba academica de carga.

## Siguiente trabajo

1. **T04, ranking (hecha).** Consultar [requisitos](006-flutter-rewards-trial/spec.md),
   [diseno](006-flutter-rewards-trial/design.md) y [tareas](006-flutter-rewards-trial/tasks.md).
   Se integro `RewardsTrialApi.ranking` en el laboratorio, no en el ranking
   legado. El adaptador y los modelos ya existen en
   [rewards_trial_api.dart](../lib/services/backend/rewards_trial_api.dart) y
   [rewards_trial_models.dart](../lib/services/backend/rewards_trial_models.dart).
   La entrada de la UI es [rewards_trial_app.dart](../lib/screens/rewards_trial/rewards_trial_app.dart);
   el panel que recibe confirmaciones esta en
   [rewards_trial_activity_panel.dart](../lib/screens/rewards_trial/rewards_trial_activity_panel.dart).
   Mostrar ambos periodos, carga, vacio, error y reintento. Refrescar al abrir,
   cambiar de periodo y confirmar una actividad. Mostrar XP decimal como texto
   exacto, marcar la fila propia con `isMe` y no inventar puesto si queda
   fuera del top. No mutar saldos ni reenviar una actividad por fallo del
   ranking. Probar respuestas tardias al cambiar de periodo o sesion.
2. **T05, ensayo integrado.** Seguir la [guia local](006-flutter-rewards-trial/local-lab.md)
   con Auth Emulator `demo-apugo`, NestJS local y PostgreSQL descartable.
   Validar Chrome y Android Emulator con dos cuentas sinteticas: acceso,
   actividad/recibo, fallo de respuesta tras commit y reenvio con XP unico,
   persistencia tras recarga/reinicio, cambio de cuenta y ranking. Ejecutar
   regresiones y CI; guardar evidencia y declarar lo no probado. No marcar
   Android aprobado si no hay emulador disponible.
3. **SDD-007, docentes y administracion.** Al cerrar T05, partir de la
   [hoja de ruta](007-teacher-administration/roadmap.md). Especificar antes
   de programar: permisos, asignacion docente-alumno, reportes y auditoria.
   Implementar profesor (lecciones y recursos, actividades y evaluaciones,
   reportes de sus alumnos) y administrador (usuarios, roles y auditoria).
   Verificar permisos en NestJS y probar acceso permitido y denegado. Los
   roles existentes no equivalen a un modulo de gestion implementado.

## Backlog posterior y limites

- La [rubrica y arquitectura objetivo](README.md) son la referencia para el
  plan global. Quedan por planificar Redis (cache, invalidacion y fallos),
  migracion del proxy de Groq a NestJS, y el corte gradual de datos de
  Firestore a PostgreSQL. Preparar especificaciones separadas; el corte
  real requiere aprobacion y verificacion de paridad y reversibilidad.
- Falta una especificacion de carga k6 para **500 usuarios simultaneos**:
  definir mezcla de operaciones, duracion, umbrales de latencia/error y
  metricas de backend y BD. Medir en un entorno autorizado con datos
  sinteticos; ni un plan de pago ni las pruebas funcionales acreditan la carga.
- Despliegue, dominio/DNS/CDN y CD quedan aplazados. El registro menciona
  Cloudflare Pages/DNS/CDN, Railway y Supabase como propuesta, no como
  infraestructura contratada o validada. Consolidar CI, diagramas de alto
  y bajo nivel, evidencias de escalabilidad, informe final y presentacion.
- Alcance: Flutter **Web y Android**, no Windows nativo. Firebase Auth
  conserva la identidad; NestJS/TypeScript aplica reglas y PostgreSQL
  guarda datos de negocio. Para SDD-006 no usar `apugo-pruebas`, cuentas
  reales, JSON Admin, Firestore ni servicios productivos. No guardar
  secretos, tokens ni datos reales en Git.

## Mensaje para el siguiente agente

> Lee este traspaso. SDD-007 ya esta cerrada; revisar el backlog y
> acordar la siguiente especificacion.
> No despliegues ni migres datos reales.

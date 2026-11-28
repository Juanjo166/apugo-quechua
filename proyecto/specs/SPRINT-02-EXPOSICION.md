# ApuGO: guion de exposición del Sprint 2

**Arquitectura de Software (IS-488), UNSCH.** Guion de 10 minutos, incluida la demo. Mostrar un ejemplo de cómo una decisión del Sprint 1 pasó a código y cómo se comprobó. La [versión de entrega](SPRINT-02.md) es `main` en `1b8b119` (CI aprobado). El ensayo docente cronometrado se hizo en `a1468c6`, antes de reorganizar las carpetas; los ensayos de carga y tutor se adjuntan como evidencia local, no como resultados del CI de `main`.

## Orden y discurso

| Tiempo | Tema y qué abrir | Qué decir |
|---|---|---|
| 0:00 a 0:40 | Portada y [README general](../../Apugo/README.md) | «ApuGO apoya el aprendizaje del quechua con lecciones, práctica y un tutor. En el Sprint 1 diseñamos la arquitectura. En el Sprint 2 llevamos una parte a código y medimos cómo responde». |
| 0:40 a 2:00 | [Diagrama de contenedores](../../Apugo/img/nivel2-contenedores-apu-go.png) y [módulo docente](../../Apugo/proyecto/backend/src/modules/teaching-pilot/) | «Flutter Web y Android consumen la API REST. NestJS concentra los módulos de negocio y PostgreSQL guarda sus datos. Firebase Auth identifica al usuario; NestJS decide qué puede hacer. La migración desde Firestore es gradual. Groq sigue detrás del proxy del tutor; no está migrado por completo a NestJS». |
| 2:00 a 3:15 | [SDD-007](../../Apugo/proyecto/specs/007-teacher-administration/spec.md), [tareas](../../Apugo/proyecto/specs/007-teacher-administration/tasks.md) y [OpenAPI docente](../../Apugo/proyecto/specs/007-teacher-administration/openapi.yaml) | «Partimos del criterio de que el profesor solo ve sus grupos. Lo traducimos en un caso de uso y una prueba. El controlador recibe HTTP, la aplicación aplica las reglas y el adaptador PostgreSQL persiste. Así podemos probar la puntuación sin cargar el framework ni consultar la base». |
| 3:15 a 4:00 | [PostgreSQL y caché](SPRINT-02-DATOS.md) | «`EXPLAIN ANALYZE` devolvió 30 filas en 0,048 ms de ejecución en una muestra con buffers calientes. El catálogo cumplió el umbral sin Redis. Si medir después muestra que hace falta, evaluaríamos cache-aside solo para catálogo público, con TTL e invalidación». |
| 4:00 a 4:50 | [CI validado](https://github.com/Juanjo166/apugo-quechua/actions/runs/45299334729) y [cobertura HTML local](../build/sprint2-entrega-20261123/cobertura/index.html) | «Pasaron 139 pruebas de Flutter, 43 de NestJS y 20 de Jest en la versión reorganizada. El 94,77 % de cobertura de líneas corresponde a cuatro archivos de reglas, no a todo el sistema». |
| 4:50 a 6:30 | [Matriz de calidad](SPRINT-02-CALIDAD.md) y tabla de abajo | «Separamos la carga del catálogo con 2 000 VU de la comparación con 300 VU de catálogo más progreso. En el segundo ensayo, una réplica ya cumplió el objetivo y dos redujeron el p95 observado a costa de duplicar las conexiones a PostgreSQL». |
| 6:30 a 9:15 | [Piloto docente local](../../Apugo/proyecto/specs/007-teacher-administration/local-pilot.md) | Administrador revisa `groupA` y auditoría. Profesor publica un borrador y lo asigna. Estudiante responde y muestra `1/1`. Profesor vuelve a **Mis grupos** y comprueba el resultado. |
| 9:15 a 10:00 | Cierre y [paquete de entrega](../build/ApuGO-Sprint-2.zip) | «Entregamos el código, una versión funcional, los contratos de API, pruebas con cobertura y evidencias de calidad. La disponibilidad mensual de producción y la validación del entorno desplegado quedan para el Sprint 3». |

## Cifras para la exposición

| Escenario local | Solicitudes de la meseta | p95 | Fallos |
|---|---:|---:|---:|
| Catálogo a 200 VU (EQ-01) | 23 936 | 3,01 ms | 0 |
| Catálogo a 2 000 VU, tramo de 60 s | 118 893 | 46,30 ms | 0 |
| Catálogo y progreso a 300 VU, 15 min, 1 réplica (EQ-03) | 269 928 | 5,52 ms | 0 |
| Catálogo y progreso a 300 VU, 15 min, 2 réplicas (EQ-03) | 269 924 | 4,49 ms | 0 |

**VU** significa usuarios virtuales de k6. **p95** significa que el 95 % de las solicitudes se atendió en ese tiempo o menos. Los 2 000 VU probaron una lectura del catálogo, no 2 000 personas en toda la app. La carga mixta usó identidad simulada y observó hasta 10 conexiones de API con una réplica y 20 con dos. No ejercitó login, escrituras, audio ni Groq.

## Preguntas de defensa

- **¿Dónde se ven Clean Architecture y SOLID?** En el [módulo docente](../../Apugo/proyecto/backend/src/modules/teaching-pilot/): responsabilidades separadas en presentación, aplicación e infraestructura. Para un ejemplo de inversión de dependencias, mostrar [el puerto del repositorio de cuentas](../../Apugo/proyecto/backend/src/modules/identity/application/ports/account.repository.ts) y su [adaptador PostgreSQL](../../Apugo/proyecto/backend/src/modules/identity/infrastructure/postgres-account.repository.ts). El caso de uso recibe el contrato, no depende del adaptador concreto.
- **¿Qué demuestra el ensayo de mantenibilidad?** Cambiamos temporalmente un acierto de repaso de 15 a 18 y la expectativa original falló sin cambiar otras modalidades ni el caso probado del tope de XP. La regla publicada no se modificó. Es evidencia de laboratorio.
- **¿Qué pasa si falla el tutor?** Con proveedor simulado, el proxy devolvió errores controlados para cuota, 5xx y timeout; el timeout se midió en 20,01 s. En Chrome verificamos que se puede volver al curso sin perder el avance visible. No es una prueba de persistencia en Firestore ni de disponibilidad real de Groq.
- **¿Cómo protegieron los datos?** Probamos permisos por rol y por grupo en el piloto. El contexto del tutor no incluye UID ni correo; el filtro local posterior al commit fijo cubre formatos concretos. No afirmar anonimización total ni equiparar la sugerencia «Siguiente lección» con todo el motor de recomendaciones RF07.
- **¿Qué falta de disponibilidad?** La API tiene evidencia local de salud y de fallo de PostgreSQL. El 99,5 % mensual requiere medir las operaciones críticas de un entorno publicado durante un mes; no lo damos por demostrado.

## Lista de preparación

1. Abrir en pestañas el [README](../../Apugo/README.md), el [OpenAPI general](../../Apugo/proyecto/backend/openapi.json), la tabla de k6 y la cobertura HTML. Si GitHub pide acceso, usar el ZIP local; no depender de descargar el artefacto en pleno aula.
2. Arrancar Auth Emulator y NestJS con la base sintética siguiendo la [guía del piloto](../../Apugo/proyecto/specs/007-teacher-administration/local-pilot.md). Entrar con las tres cuentas de prueba antes de proyectar. No mostrar la clave ni `.env`.
3. Preparar **un borrador nuevo** y una evaluación de respaldo sin responder. El ensayo anterior marcó `1/1`: no reutilizar esa entrega como si fuera nueva. Si algo falla, explicar qué parte se alcanzó y abrir el [registro del ensayo](SPRINT-02-DEMO.md#registro-del-ensayo-final), que duró 1 min 51 s sin arranque ni narración.
4. Si sobra tiempo, mostrar una pregunta en la web pública. Presentarla como una comprobación del tutor, no como prueba de carga ni como el piloto docente desplegado.

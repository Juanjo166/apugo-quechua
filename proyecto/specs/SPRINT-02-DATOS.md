# Sprint 2: PostgreSQL y estrategia de cache

## Comportamiento observado

NestJS consulta PostgreSQL en cada lectura de `GET /api/v1/catalog/lessons`.
Lee `id, unit, title, subtitle` ordenados por ID, y valida que el catalogo
este completo antes de devolverlo. La API responde `Cache-Control: no-store`;
no hay cache de respuestas del catalogo ni Redis en la prueba.

En PostgreSQL 17.11, sobre la base local descartable
`apugo_sprint2_load_test`, se ejecuto:

```sql
BEGIN READ ONLY;
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, unit, title, subtitle FROM course_lessons ORDER BY id;
ROLLBACK;
```

| Medida | Resultado |
|---|---|
| Plan observado | Seq Scan y orden quicksort de 26 kB |
| Filas devueltas | 30 |
| Buffers de ejecucion | 4 hits compartidos en el nodo raiz; no reporto lecturas de disco |
| Tiempo | 0.252 ms de planificacion, 0.048 ms de ejecucion |

Un escaneo completo es razonable para un listado tan pequeno que pide
todas las filas. El resultado es una muestra con buffers calientes,
no un benchmark SQL ni una medida de extremo a extremo. Por separado,
las [pruebas de ranking](005-shared-xp-ranking/tasks.md) comprobaron sus
indices general y semanal con datos sinteticos; no era el mismo trafico.

El pool del backend permite hasta 10 conexiones por instancia. En 29
muestras del [ensayo k6](SPRINT-02-CALIDAD.md) se observaron hasta 10
conexiones y 38.83 % de CPU de PostgreSQL reportada por Docker. El p95
del listado subio de 8.31 ms a 46.30 ms entre 1 500 y 2 000 VU. Eso
justifica investigar, pero las muestras no identifican si el tiempo
adicional viene de PostgreSQL, NestJS, k6 o recursos compartidos.

## Decision del Sprint 2

Mantener lectura directa desde PostgreSQL. El listado paso EQ-01 sin
cache y no hay medicion que justifique incorporar Redis contra el
plazo de entrega. Los buffers internos de PostgreSQL no equivalen a
una cache administrada por la aplicacion. No se hicieron cambios al
pool, indices, produccion ni datos reales.

## Estrategia propuesta para el Sprint 3

- Candidato inicial: catalogo publico de solo lectura en NestJS, con
  cache-aside. PostgreSQL sigue siendo la fuente de verdad. No cachear
  permisos, sesiones, entregas, progreso privado ni respuestas de error.
- Guardar solo respuestas completas y validadas con clave por version
  de catalogo y TTL inicial propuesto de 60 s. Si se habilita edicion
  del catalogo activo, invalidar o cambiar la version tras el commit.
  El TTL limita lo obsoleto si falla la invalidacion.
- Si Redis falla, leer PostgreSQL con presupuestos de tiempo acotados.
  Medir la caida del cache y la expiracion concurrente para evitar
  sobrecargar la base; no elevar el pool sin revisar el presupuesto
  total de conexiones de todas las replicas.
- Comparar con y sin cache bajo la misma carga, midiendo p95/p99,
  errores, consultas a PostgreSQL y tasa de aciertos. Comprobar tambien
  expiracion, invalidacion y degradacion. No afirmar mejoras de Redis
  hasta observarlas.

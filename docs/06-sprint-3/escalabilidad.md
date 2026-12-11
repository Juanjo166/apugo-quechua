# Escalabilidad del frontend, backend y base de datos

Criterios 8 (frontend y backend) y 9 (base de datos) de la rubrica final.
Fecha de las mediciones: 29 de noviembre de 2026.

## Resumen

| Capa | Como escala | Evidencia |
|---|---|---|
| Frontend | Archivos estaticos en la CDN de Vercel; no hay servidor de aplicacion que saturar | `X-Vercel-Cache: HIT` desde `gru1`, recursos comprimidos con Brotli |
| Backend | API sin estado (token Firebase por solicitud, cache compartida en Redis): se agregan replicas detras de un balanceador | 1 → 2 → 3 replicas con 2000 usuarios: fallos 7.66 % → 1.52 % → 0 % |
| Base de datos | Pool de conexiones acotado por replica, indices en todas las consultas calientes, transacciones con bloqueo por cuenta y lecturas descargadas en Redis | 88 720 lecciones escritas sin un solo saldo inconsistente; consultas < 1 ms |
| Lectura publica | Cache L1 + Redis | 2000 usuarios contra produccion, 0 % errores ([evidencia](evidencia.md), [Redis](cache-redis.md)) |

Mediciones posteriores en AWS: [pruebas k6](../07-aws/pruebas-k6.md).

## 1. Frontend (criterio 8)

Flutter Web se compila a archivos estaticos y Vercel los sirve desde su red de
borde. La carga crece en la CDN, no en ApuGO.

```text
GET https://apugo.lat/                     X-Vercel-Cache: HIT  X-Vercel-Id: gru1::...
GET https://apugo.lat/main.dart.js         X-Vercel-Cache: HIT  (~1.0 MB con Brotli)
GET https://apugo.lat/canvaskit/canvaskit.wasm  X-Vercel-Cache: HIT  (~2.9 MB con Brotli)
```

- Cada despliegue (CD de `deploy-web.yml`) invalida la cache: primera solicitud
  `MISS`, siguientes `HIT`.
- `Cache-Control: public, max-age=0, must-revalidate`: el navegador revalida y la
  CDN responde; nunca se queda una version vieja tras desplegar.
- Android consume la misma API y estudia sin conexion con su cache local (SDD-008).

## 2. Backend: escalado horizontal (criterio 8)

La API NestJS no guarda estado en memoria que no pueda perderse:

- La identidad viaja en cada solicitud (token de Firebase), sin sesiones.
- El XP y el ranking viven en PostgreSQL; la cache compartida esta en Redis.
- La cache L1 del catalogo es por instancia y solo es una copia de lectura.

Por eso Railway (o cualquier balanceador) puede ejecutar varias replicas del
mismo contenedor. En el despliegue actual corre una replica, suficiente para la
carga medida en produccion; aumentar replicas es un ajuste de Railway
(Settings → Deploy → Replicas), sin cambiar codigo.

### Laboratorio de escritura

Reproduce la ruta de escritura completa de produccion (`LESSON_COMPLETION=reported`,
Redis compartido) con 2000 cuentas sinteticas:

- `proyecto/backend/test/write-scale-lab.manual.mjs`: N replicas de la API detras
  de un balanceador round-robin, PostgreSQL 17 local dedicado
  (`apugo_write_scale_test`) y Redis 8.2. Nunca apunta a Supabase.
- `proyecto/tools/load/write-scale.k6.js`: cada usuario virtual guarda su alias,
  inicia una leccion, la confirma (credito de XP en una transaccion) y consulta el
  ranking. Ritmo: una leccion cada ~3 s por usuario (~15 por minuto), muy por
  encima del uso real y por debajo del limite anti-abuso de 20 intentos/minuto.
- Mesetas de 60 s con 250, 500, 1000 y 2000 usuarios. Meta: p95 <= 2 s y < 1 %
  de flujos fallidos por meseta.

Todo corrio en una sola PC (12 nucleos): k6, las replicas, PostgreSQL y Redis
compiten por la misma CPU, asi que los valores absolutos son conservadores.

### Resultados

| Usuarios | 1 replica: p95 · fallos | 2 replicas: p95 · fallos | 3 replicas: p95 · fallos |
|---|---|---|---|
| 250 | 13 ms · 0 % | 18 ms · 0 % | 21 ms · 0 % |
| 500 | 607 ms · 0 % | **35 ms** · 0 % | 75 ms · 0 % |
| 1000 | 1 071 ms · 0 % | 879 ms · 0 % | 1 231 ms · 0 % |
| 2000 | 4 102 ms · **7.66 %** | 3 802 ms · **1.52 %** | 2 828 ms · **0 %** |
| Solicitudes totales | 240 353 | 259 155 | 268 160 |
| Conexiones PostgreSQL (max) | 10 | 20 | 30 |

Lectura:

- **Hasta 1000 usuarios escribiendo** las tres configuraciones cumplen la meta.
- **Con 2000 usuarios** agregar replicas elimina los fallos (7.66 % → 0 %) y
  aumenta el rendimiento (+11.6 % de solicitudes). El p95 de 2.8 s supera la meta
  porque, en una sola PC, la CPU que se le da a una replica se le quita a k6 y a
  PostgreSQL; en Railway cada replica tiene recursos propios.
- El limite por replica observado es el pool de PostgreSQL (10 conexiones, siempre
  lleno a 2000 usuarios): es la palanca a ajustar junto con el numero de replicas.

## 3. Base de datos (criterio 9)

### Integridad bajo concurrencia

Al terminar cada prueba, `write-scale-lab.manual.mjs report` verifica que el saldo
de cada cuenta sea exactamente la suma de sus recibos:

| Replicas | Cuentas | Lecciones confirmadas | XP total = XP de recibos | Saldos inconsistentes | Recibos duplicados |
|---|---|---|---|---|---|
| 1 | 2000 | 78 757 | 5 950 320 | 0 | 0 |
| 2 | 2000 | 85 553 | 6 301 011 | 0 | 0 |
| 3 | 2000 | 88 720 | 6 568 650 | 0 | 0 |

Las escrituras de XP bloquean solo las filas de esa cuenta (`app_users` y
`lesson_completion_accounts` con `SELECT ... FOR UPDATE` en `PostgresTrialXpBalance`), asi que usuarios distintos escriben en paralelo y
nunca se pierde una actualizacion. Las confirmaciones repetidas devuelven el
mismo recibo (clave primaria `attempt_id`).

### Indices

Despues de la prueba con 3 replicas (`pg_stat_user_tables`):

| Tabla | Busquedas por indice | Lecturas secuenciales |
|---|---|---|
| `app_users` | 3 477 931 | 2 |
| `trial_ranking_profiles` | 2 694 994 | 16 |
| `lesson_completion_accounts` | 2 522 172 | 24 471 |
| `lesson_completion_attempts` | 757 074 | 5 070 |
| `lesson_completion_receipts` | 253 296 | 499 |

Planes (`EXPLAIN ANALYZE`, base con 2000 cuentas y 88 720 intentos, 44 MB):

| Consulta | Plan | Tiempo |
|---|---|---|
| Cuenta por UID de Firebase | `Index Scan using app_users_firebase_uid_key` | 0.06 ms |
| Limite anti-abuso (intentos del ultimo minuto) | `Bitmap Index Scan on lesson_completion_attempts_user_idx` | 0.65 ms |
| Ranking semanal (top 10) | `Index Scan using lesson_completion_accounts_weekly_xp_idx` + `Incremental Sort` | 0.44 ms |

### Conexiones y crecimiento en Supabase

- Cada replica usa un pool de 10 conexiones (`DatabaseService`, con
  `statement_timeout` 5 s y `query_timeout` 2 s): N replicas = 10·N conexiones.
- Produccion entra por el **Session pooler** de Supabase (Supavisor), que
  multiplexa conexiones de clientes hacia PostgreSQL. Antes de subir replicas, se
  verifica el maximo de conexiones del plan en Supabase → Database → Settings.
- Redis absorbe las lecturas repetidas: catalogo (memoria + Redis) y ranking (15 s
  o hasta un segundo despues de una escritura). PostgreSQL solo recibe escrituras y lecturas no
  cacheadas.
- Siguientes pasos si la carga real lo pide, en orden: mas replicas de la API,
  `max` del pool segun el plan, plan de computo mayor en Supabase y, para lecturas,
  replicas de lectura de Supabase.

## Como reproducir

```powershell
# Base dedicada y Redis local (Docker)
docker exec apugo-local-postgres-1 psql -U apugo -d apugo -c "CREATE DATABASE apugo_write_scale_test"
docker run -d --rm --name apugo-redis-test -p 127.0.0.1:6380:6379 redis:8.2-alpine

# Laboratorio (en proyecto/backend, despues de npm run build)
$env:APUGO_CONFIRM_LOCAL_LOAD = 'write-scale'
$env:APUGO_WRITE_DATABASE_URL = 'postgresql://apugo:apugo-local-only@127.0.0.1:5433/apugo_write_scale_test'
$env:APUGO_WRITE_REDIS_URL = 'redis://127.0.0.1:6380'
$env:APUGO_WRITE_BIND = '0.0.0.0'
node test/write-scale-lab.manual.mjs 3

# k6 (en proyecto/, otra terminal)
docker run --rm -e APUGO_CONFIRM_LOCAL_LOAD=write-scale -e APUGO_WRITE_TARGET=http://host.docker.internal:3190 -v "${PWD}/tools/load:/scripts:ro" grafana/k6 run /scripts/write-scale.k6.js

# Detener y verificar integridad
Invoke-RestMethod -Method Post http://127.0.0.1:3190/__lab/stop
node test/write-scale-lab.manual.mjs report
```

Resultados crudos: [`k6-escritura/`](k6-escritura/).

# Cache con Redis

Especificacion: [SDD-010](../../proyecto/specs/010-redis-cache/spec.md).

## Niveles de cache de ApuGO

| Nivel | Donde | Que guarda | TTL / invalidacion |
|---|---|---|---|
| CDN | Vercel Edge (`apugo.lat`) | Bundle Flutter Web, assets | Por despliegue (`X-Vercel-Cache`) |
| Borde API | Cloudflare (`api.apugo.lat`) | Nada: respuestas dinamicas (`cf-cache-status: DYNAMIC`) | — |
| L1 | Memoria de cada instancia NestJS | Catalogo de lecciones validado | 60 s |
| **L2** | **Redis (Railway, red privada)** | **Catalogo y ranking** | **Catalogo 10 min; ranking 15 s o al escribir XP/alias** |
| Cliente | Android (estudio offline, SDD-008) | Catalogo y lecciones | Hasta reconectar |

## Diseno

```mermaid
flowchart LR
  req[GET /catalog/lessons] --> l1{L1 memoria}
  l1 -->|HIT| r1[respuesta]
  l1 -->|vencido| l2{Redis}
  l2 -->|REDIS: revalidar| r1
  l2 -->|MISS| pg[(PostgreSQL)]
  pg --> w[escribe Redis + L1] --> r1

  rk[GET /leaderboard] --> h{Redis hash<br/>apugo:leaderboard:v1}
  h -->|hit| me[calcula isMe] --> r2[respuesta]
  h -->|miss| pg2[(PostgreSQL)] --> hs[HSET + PEXPIRE NX] --> me
  wr[complete / alias] --> commit[(COMMIT)] --> del[DEL hash]
```

- **Patron cache-aside** detras de los puertos existentes (`InMemoryLessonCatalog`,
  `LeaderboardRepository`): el dominio y los casos de uso no conocen Redis
  (Clean Architecture). `CachedLeaderboardRepository` es un decorador del
  repositorio PostgreSQL.
- **Fail-open**: `RedisSharedCache` sin cola offline, comandos con limite de
  250 ms y reconexion con backoff. Si Redis falla, la API sigue con PostgreSQL.
- **Seguridad**: Redis solo en la red privada de Railway; el ID interno guardado en
  el ranking nunca sale de la infraestructura.
- **Configuracion**: `REDIS_URL=${{Redis.REDIS_URL}}` en el servicio de la API.

## Evidencia en produccion (29-11-2026)

Redis 8 en Railway (red privada), `REDIS_URL=${{Redis.REDIS_URL}}` en la API.
Despliegue del merge `7499210` en linea ~45 s despues del merge.

```text
18:10:48  GET https://api.apugo.lat/api/v1/catalog/lessons  X-Catalog-Cache: MISS   (PostgreSQL -> Redis)
18:10:49  GET ...                                           X-Catalog-Cache: HIT    (memoria L1)
          (pasan 60 s: vence L1)
18:12:04  GET ...                                           X-Catalog-Cache: REDIS  (Redis, sin consultar Supabase)
18:12:04  GET ...                                           X-Catalog-Cache: HIT
          CF-RAY: a6239415ad8da787-EZE  x-railway-edge: gru1
```

k6 smoke (20 VU, 2 min) a traves de Cloudflare (`api.apugo.lat`): 1 527 solicitudes,
0 % errores, p95 237 ms; origen de las respuestas: 1 525 `HIT`, 2 `REDIS`, 0 `MISS`.

### k6 completo con Redis: 6 mesetas hasta 2000 VU

Mismo script y mismo destino (origen de Railway) que la medicion previa a Redis
([evidencia.md](evidencia.md)), para poder compararlas. Archivos crudos en
[`k6-redis/`](k6-redis/).

| Meseta (VU) | p95 sin Redis | p95 con Redis | Invalidas con Redis |
|---|---|---|---|
| 200 | 223 ms | 217 ms | 0 % |
| 300 | 227 ms | 210 ms | 0 % |
| 500 | 226 ms | 213 ms | 0 % |
| 1000 | 246 ms | 214 ms | 0 % |
| 1500 | 238 ms | 214 ms | 0 % |
| **2000** | **231 ms** | **223 ms** | **0 %** |
| Total | p95 244 ms · p99 465 ms | p95 217 ms · p99 311 ms | 0 de 499 899 |

Origen de las 499 899 respuestas: 499 483 `HIT` (memoria), 30 `REDIS`, 386 `MISS`.
Estos contadores cuentan respuestas, no consultas: cuando vence la memoria, las
solicitudes simultaneas esperan una sola carga compartida y todas reciben su
estado. Como la clave de Redis dura 10 min y la prueba dura unos 13 min,
PostgreSQL solo se consulta cuando vence tambien Redis; el resto de recargas
salen de Redis.

Lectura honesta: la mejora de latencia (p99 de 465 a 311 ms) esta dentro de la
variacion de red entre Peru y Railway y no se atribuye solo a Redis, porque con
una instancia la memoria L1 atiende casi todo. El aporte de Redis es que
**instancias nuevas o reiniciadas** no consultan Supabase (demostrado en local y
en produccion con `X-Catalog-Cache: REDIS`) y que el **ranking**, que no tenia
cache, se sirve desde Redis durante 15 s o hasta la siguiente escritura.

## Evidencia local

```text
instancia 1: X-Catalog-Cache: MISS   (carga PostgreSQL y escribe Redis)
instancia 1: X-Catalog-Cache: HIT    (memoria)
instancia 2: X-Catalog-Cache: REDIS  (recien iniciada: no consulta PostgreSQL)
instancia 2: X-Catalog-Cache: HIT
redis-cli TTL apugo:catalog:lessons:v1 -> 594
```

Pruebas: Jest 28/28 (cobertura 95.7 %), integracion 70/70 con PostgreSQL 17 y
Redis 8.2 reales, unitarias 53/53, lint limpio.

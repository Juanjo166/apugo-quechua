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

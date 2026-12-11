# SDD-010: Cache compartida con Redis

Estado: implementada; despliegue en Railway con evidencia en
[docs/06-sprint-3/cache-redis.md](../../../docs/06-sprint-3/cache-redis.md).
Cierra la condicion de la ADR-004 ("incorporar Redis cuando las mediciones lo justifiquen").

## Objetivo

Reducir lecturas repetidas a PostgreSQL (Supabase) y compartir la cache entre
instancias de la API, para que escalar horizontalmente en Railway no multiplique
las consultas.

## Requisitos y aceptacion

| ID | Requisito y resultado verificable |
|---|---|
| CA-01 | Catalogo en dos niveles: memoria de la instancia (60 s) y Redis (10 min, clave `apugo:catalog:lessons:v1`). La cabecera `X-Catalog-Cache` informa `HIT`, `REDIS` o `MISS`. |
| CA-02 | Lo leido de Redis se revalida con las mismas reglas que PostgreSQL (30 lecciones, unidades, textos). Contenido corrupto o incompleto se descarta y cuenta como `MISS`. |
| CA-03 | Ranking cache-aside en el hash `apugo:leaderboard:v1` (campo `periodo:limite`, TTL 15 s desde la primera escritura). Las filas guardan el ID interno solo dentro de Redis; `isMe` se calcula por solicitud y la respuesta nunca incluye UID ni ID interno. |
| CA-04 | Completar o iniciar una leccion y guardar el alias hacen vencer el ranking como maximo un segundo despues de confirmar en PostgreSQL. No se borra de inmediato: con carga de escritura, eso anulaba la cache ([medicion](../../../docs/07-aws/pruebas-k6.md)). Las lecturas simultaneas de una instancia comparten una consulta. |
| CA-05 | Fail-open: sin `REDIS_URL`, con Redis caido o lento (> 250 ms por comando) la API responde desde PostgreSQL; `/health/ready` no depende de Redis. Los logs no incluyen la URL (contiene la contrasena). |
| CA-06 | Pruebas: Jest con cache en memoria (niveles, invalidacion, corrupcion, fallo) e integracion contra Redis real en CI (TTL, hash, borrado, fail-open). |

## Fuera de alcance

Cache de progreso por estudiante, sesiones en Redis, colas y Redis con replicas.

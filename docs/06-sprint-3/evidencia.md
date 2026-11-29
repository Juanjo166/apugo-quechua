# Evidencia de verificacion del despliegue

Fecha: 28-29 de noviembre de 2026. Commit desplegado: `fc41445`.

## Comprobaciones funcionales

| Verificacion | Resultado |
|---|---|
| `GET /health/live` y `/health/ready` | `200 {"status":"ok"}` (ready consulta PostgreSQL) |
| `GET /api/v1/catalog/lessons` | `200`, 30 lecciones servidas desde Supabase |
| `GET /api/v1/leaderboard` sin token | `401 missing_token` (ruta protegida activa) |
| Preflight CORS desde `https://apugo-quechua.vercel.app` | `204`, origen permitido; otros origenes no |
| Logs del pre-deploy en Railway | `Migraciones aplicadas: 10.` |
| Bundle `main.dart.js` en Vercel | Contiene `apugo-quechua-production.up.railway.app` |
| Edge de Railway | `gru1` (Sao Paulo) |

## Carga con k6 contra la API publicada

Script: [`proyecto/tools/load/deployed-catalog.k6.js`](../../proyecto/tools/load/deployed-catalog.k6.js)
(GET del catalogo publico, 1 s de pausa por iteracion, valida que lleguen 30 lecciones
en orden). Ejecutado con la imagen fijada `grafana/k6@sha256:70949fac...` desde Docker.
El workflow [`deployed-load.yml`](../../.github/workflows/deployed-load.yml) repite la
misma prueba desde GitHub Actions una vez integrado en `main`.

### Smoke (20 VU)

1520 solicitudes, 0 % errores, p95 227 ms.

### Completa: 6 mesetas hasta 2000 VU (60 s de subida + 60 s de meseta)

| Meseta (VU) | Solicitudes en meseta | Invalidas | p95 | p99 |
|---|---|---|---|---|
| 200 | 9 881 | 0 % | 223 ms | 398 ms |
| 300 | 14 682 | 0 % | 227 ms | 401 ms |
| 500 | 24 935 | 0 % | 226 ms | 430 ms |
| 1000 | 48 921 | 0 % | 246 ms | 389 ms |
| 1500 | 74 469 | 0 % | 238 ms | 456 ms |
| **2000** | **98 163** | **0 %** | **231 ms** | **404 ms** |
| Total | 495 181 | 0 % | 244 ms | 465 ms |

Todos los umbrales pasaron (p95 <= 2 s y < 1 % invalidas por meseta; 2000 VU
alcanzados). En la meseta de 2000 VU la API atendio ~1 600 solicitudes/s.
Archivos crudos: [`k6/summary-full.json`](k6/summary-full.json),
[`k6/summary-smoke.json`](k6/summary-smoke.json), [`k6/full.log`](k6/full.log).

La latencia (~220 ms) es casi toda red entre el generador (Peru) y Railway; el
catalogo se sirve desde la cache en memoria de 60 s, por lo que la prueba mide
la capa HTTP y la instancia, no escrituras en PostgreSQL. No se requirio el plan
B (Cloud Run).

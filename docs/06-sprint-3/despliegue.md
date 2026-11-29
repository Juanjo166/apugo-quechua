# Plataformas, configuracion y procedimiento de despliegue

## URLs publicas

| Componente | URL |
|---|---|
| App web | https://apugo.lat (y https://apugo-quechua.vercel.app) |
| API | https://api.apugo.lat (origen Railway: https://apugo-quechua-production.up.railway.app) |
| Salud | https://apugo-quechua-production.up.railway.app/health/ready |
| Catalogo publico | https://apugo-quechua-production.up.railway.app/api/v1/catalog/lessons |
| OpenAPI | https://apugo-quechua-production.up.railway.app/openapi.json |

## Plataformas elegidas

| Plataforma | Uso | Motivo |
|---|---|---|
| Vercel | Flutter Web + funcion del tutor | Ya alojaba la app; CDN global, HTTPS automatico |
| Railway | API NestJS en Docker | Despliegue desde GitHub sin tarjeta de garantia; Cloud Run pedia S/ 100 de deposito |
| Supabase | PostgreSQL 17 gestionado | Cuenta existente, region Sao Paulo cerca de Peru, pooler incluido |
| Firebase | Auth y Firestore | Se conservan las cuentas existentes |

Plan B documentado: Google Cloud Run si Railway no soportaba 2000 VU. No fue
necesario (ver [evidencia](evidencia.md)).

## Variables de entorno de la API (Railway)

Plantilla: [`proyecto/backend/production.env.example`](../../proyecto/backend/production.env.example).
Los valores secretos se cargan solo en Railway, nunca en el repositorio.

| Variable | Valor / origen |
|---|---|
| `NODE_ENV` | `production` |
| `DATABASE_URL` | Session pooler de Supabase (puerto 5432), sin `sslmode` |
| `DATABASE_SSL_CA_BASE64` | Certificado `prod-ca-2021.crt` de Supabase en base64 |
| `FIREBASE_PROJECT_ID` | `apugo-a6a3e` |
| `FIREBASE_SERVICE_ACCOUNT_BASE64` | JSON de cuenta de servicio de Firebase en base64 |
| `CORS_ALLOWED_ORIGINS` | `https://apugo.lat,https://www.apugo.lat,https://apugo-quechua.vercel.app` |
| `LESSON_COMPLETION` | `reported` |
| `TEACHING_PILOT` | `production` |

Vercel: `API_BASE_URL` (Production) = `https://api.apugo.lat`; `GROQ_API_KEY` ya existente.

## Procedimiento

1. **Supabase**: crear proyecto en South America (Sao Paulo); desactivar Data
   API; copiar la cadena del Session pooler; descargar la CA SSL.
2. **Firebase**: Configuracion del proyecto -> Cuentas de servicio -> generar
   clave privada; convertir a base64.
3. **Railway**: New Project -> Deploy from GitHub repo; Root Directory
   `proyecto/backend`; cargar variables; Pre-deploy Command
   `node dist/migrate.js`; Generate Domain. Verificar en logs
   `Migraciones aplicadas: 10.` y `GET /health/ready` = `{"status":"ok"}`.
4. **Vercel**: `vercel env add API_BASE_URL production`. Desde entonces el
   workflow `deploy-web.yml` ejecuta `vercel deploy --prod` tras cada CI verde en `main`. `vercel.json` compila con
   `--dart-define=API_BASE_URL=${API_BASE_URL}`.
5. **Verificacion**: el bundle `main.dart.js` contiene la URL de Railway;
   preflight CORS desde el origen de Vercel responde `204`; k6 smoke y full.

## Despliegue continuo (CD)

| Componente | Disparador | Mecanismo |
|---|---|---|
| API (Railway) | Push a `main` | Railway construye el Dockerfile, ejecuta `node dist/migrate.js` (pre-deploy) y publica si `/health/ready` responde |
| Web (Vercel) | `ApuGO CI` termina en verde para un push a `main` | Workflow [`deploy-web.yml`](../../.github/workflows/deploy-web.yml): verifica la API, ejecuta `vercel deploy --prod` y hace smoke test de `apugo.lat` |

El workflow usa el secreto `VERCEL_TOKEN` de GitHub Actions y el entorno
`production`. `proyecto/.vercelignore` limita la subida a Flutter Web y la funcion
del tutor. Tambien se puede lanzar a mano con **Run workflow**.

```mermaid
flowchart LR
  pr[PR a main] --> ci{ApuGO CI<br/>Flutter, NestJS, E2E, k6}
  ci -->|verde| m[main]
  m --> rw[Railway: build, migraciones, healthcheck]
  ci -->|workflow_run success| dw[deploy-web.yml]
  dw --> vc[vercel deploy --prod]
  vc --> sm[Smoke test apugo.lat]
```

## Incidencia durante el despliegue

El primer despliegue respondia `503 catalog_unavailable`: Railway no leyo
`railway.json` y no ejecuto las migraciones. Se configuro el Pre-deploy Command
en la interfaz y el siguiente despliegue aplico las 10 migraciones. Las
migraciones no se ejecutan en el arranque de la API (decision del README del
backend); usan un bloqueo consultivo y son idempotentes.

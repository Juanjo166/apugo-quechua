# C4: arquitectura implementada y despliegue (Sprint 3)

## Contenedores implementados

```mermaid
flowchart LR
  est([Estudiante / Docente])
  subgraph vercel[Vercel - CDN global]
    web[App Flutter Web<br/>apugo.lat]
    fn[Funcion serverless<br/>api/chatbot.js]
  end
  subgraph railway[Railway]
    api[API NestJS<br/>monolito modular<br/>Docker node 24]
  end
  subgraph supabase[Supabase - Sao Paulo]
    pg[(PostgreSQL 17<br/>Session pooler :5432)]
  end
  subgraph firebase[Firebase apugo-a6a3e]
    auth[Firebase Auth]
    fs[(Cloud Firestore)]
  end
  groq[Groq API]

  est -->|HTTPS · DNS Cloudflare| web
  web -->|ID token| auth
  web -->|corazones, racha, logros| fs
  web -->|HTTPS api.apugo.lat via Cloudflare| api
  web -->|/api/chatbot| fn
  fn -->|HTTPS| groq
  api -->|verifyIdToken| auth
  api -->|TLS con CA verificada| pg
```

| Contenedor | Plataforma | Responsabilidad en produccion |
|---|---|---|
| App Flutter Web | Vercel (build con Flutter stable) | UI, calificacion por pregunta, Firestore para vidas/racha/logros |
| Funcion `api/chatbot.js` | Vercel Functions | Proxy del tutor IA; la clave de Groq vive en Vercel |
| API NestJS | Railway (Dockerfile, migraciones en pre-deploy) | Catalogo, cuentas, intentos de leccion, XP y ranking |
| PostgreSQL | Supabase (Sao Paulo) | Fuente de verdad de XP de lecciones y ranking; RLS activo |
| Firebase Auth | Google | Registro e inicio de sesion; el backend valida tokens con cuenta de servicio |

## Flujo integrado: completar una leccion

```mermaid
sequenceDiagram
  participant U as Estudiante
  participant W as Flutter Web (Vercel)
  participant F as Firebase Auth / Firestore
  participant A as API NestJS (Railway)
  participant P as PostgreSQL (Supabase)
  U->>W: Abre la leccion n
  W->>A: POST /api/v1/lessons/n/attempts (Bearer)
  A->>F: verifyIdToken
  A->>P: inscribe cuenta (saldo 0) y crea intento
  A-->>W: 201 attemptId
  U->>W: Responde 8 preguntas (la app califica)
  W->>F: completeLession (corazones, racha, logros)
  W->>A: POST /lesson-attempts/{id}/complete {result:{correctFirstTry}}
  A->>P: bloquea saldo, acredita XP total y semanal, guarda recibo
  A-->>W: 200 score, xpEarned
  W->>A: GET /api/v1/leaderboard?period=weekly
  A-->>W: entries (alias, XP) sin UID
```

## Nodos de despliegue

```mermaid
flowchart TB
  dev[GitHub Juanjo166/apugo-quechua] -->|push a la rama configurada| rw[Railway build Docker]
  rw -->|pre-deploy: node dist/migrate.js| sb[(Supabase)]
  rw -->|healthcheck /health/ready| live[API en *.up.railway.app]
  dev -->|vercel deploy --prod| vc[Vercel build Flutter<br/>--dart-define=API_BASE_URL]
  vc --> cdn[apugo-quechua.vercel.app]
```

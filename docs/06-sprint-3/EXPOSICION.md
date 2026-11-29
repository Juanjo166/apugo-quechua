# Guion de exposicion (5 minutos)

| Tiempo | Que mostrar | Que decir |
|---|---|---|
| 0:00-0:40 | Diagrama de [C4 de despliegue](c4-despliegue.md) | "Flutter Web en Vercel, API NestJS en Railway, PostgreSQL en Supabase Sao Paulo, Firebase para autenticacion." |
| 0:40-2:10 | https://apugo-quechua.vercel.app: iniciar sesion, hacer una leccion | "La app califica cada pregunta; al terminar envia al servidor cuantas acerto a la primera." |
| 2:10-2:50 | Pestana Ranking | "El ranking ya no viene de Firestore: lo calcula PostgreSQL y nunca expone UID ni correo." |
| 2:50-3:30 | DevTools -> Network: `POST .../complete` con respuesta `xpEarned` | "Este es el flujo de integracion: Vercel -> Railway -> Supabase, con token de Firebase." |
| 3:30-4:10 | Railway (logs: `Migraciones aplicadas: 10.`) y `/health/ready` | "Las migraciones corren antes de cada despliegue; el healthcheck valida la base." |
| 4:10-4:40 | [Evidencia k6](evidencia.md) | "2000 usuarios virtuales contra la API publicada, p95 y errores por meseta." |
| 4:40-5:00 | GitHub: rama, commits, PR y CI | "Todo esta versionado; la documentacion esta en docs/06-sprint-3." |

## Comprobaciones antes de exponer

1. Abrir `/health/ready`: debe responder `{"status":"ok"}`. Si Railway estuvo
   inactivo, la primera respuesta puede tardar unos segundos.
2. Tener una sesion iniciada en la app y la pestana Network lista.
3. Verificar saldo del trial de Railway en el dashboard.

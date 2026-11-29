# Sprint 3: integracion y despliegue

ApuGO esta desplegado y operativo:

- App: https://apugo.lat (tambien https://apugo-quechua.vercel.app)
- API: https://api.apugo.lat (origen: https://apugo-quechua-production.up.railway.app)

| Entregable de la rubrica | Donde revisarlo |
|---|---|
| Proyecto integrado en URL publica | URLs de arriba; [verificacion](evidencia.md) |
| Plataforma de despliegue documentada | [Plataformas y procedimiento](despliegue.md) |
| Arquitectura implementada y diagramas C4 | [C4 de despliegue y flujo integrado](c4-despliegue.md); niveles 1-4 en [modelo C4](../04-modelo-c4/) |
| Dominio, DNS y CDN | [apugo.lat con Cloudflare y Vercel](dominio-dns-cdn.md) |
| Escalabilidad (frontend, backend y base de datos) | [Replicas, integridad e indices](escalabilidad.md) |
| Cache (Redis) | [Niveles de cache y SDD-010](cache-redis.md) |
| Configuracion | [Variables de entorno](despliegue.md#variables-de-entorno-de-la-api-railway) |
| Procedimiento de integracion y despliegue | [Procedimiento](despliegue.md#procedimiento) |
| Especificacion SDD | [SDD-009](../../proyecto/specs/009-deployed-integration/spec.md) |
| Pruebas de carga (2000 usuarios) | [Evidencia k6](evidencia.md) |
| Repositorio actualizado | Rama `codex/sprint-3-deploy` / PR a `main` |
| Exposicion de 5 minutos | [Guion](EXPOSICION.md) |

## Que cambio respecto al Sprint 2

En el Sprint 2 el backend solo corria en local y con datos sinteticos. Ahora:

1. El backend corre en Railway contra PostgreSQL de Supabase.
2. Las lecciones del curso registran XP en PostgreSQL (SDD-009).
3. El ranking de la app se lee desde PostgreSQL.
4. Firestore conserva corazones, racha visible y logros.

Limitaciones conocidas: el servidor confia en los aciertos informados por la
app (acotados a 8 por leccion); el XP de practicas y dialogos sigue solo en
Firestore; los datos reales de Firestore no se migraron.

# Dominio, DNS y CDN

Fecha de configuracion: 29 de noviembre de 2026.

## Nombres publicados

| Nombre | Destino | Servicio que responde | CDN / borde |
|---|---|---|---|
| `https://apugo.lat` | `A 76.76.21.21` | Flutter Web en Vercel | Vercel Edge Network |
| `https://www.apugo.lat` | `A 76.76.21.21` | Flutter Web en Vercel | Vercel Edge Network |
| `https://api.apugo.lat` | `CNAME 5hrgk09t.up.railway.app` (proxied) | API NestJS en Railway | Cloudflare (proxy) |
| `https://apugo-quechua.vercel.app` | Dominio de Vercel | Misma app (se mantiene) | Vercel Edge Network |

La app compila con `API_BASE_URL=https://api.apugo.lat`.

## Arquitectura

```mermaid
flowchart LR
  u([Navegador]) -->|DNS| cf{{Cloudflare DNS<br/>apugo.lat}}
  cf -->|apugo.lat / www: DNS only| vc[Vercel Edge CDN<br/>Flutter Web]
  cf -->|api: proxied| cfe[Cloudflare Edge<br/>TLS + WAF]
  cfe -->|HTTPS Full strict| rw[Railway<br/>API NestJS]
  rw -->|TLS + CA| sb[(Supabase PostgreSQL)]
  vc -.->|fetch con token| cfe
```

## Decisiones

- **Registrador:** Namecheap (`apugo.lat`). **DNS autoritativo:** Cloudflare, plan
  gratuito (`dahlia.ns.cloudflare.com`, `roan.ns.cloudflare.com`).
- **Frontend sin proxy de Cloudflare** (nube gris): Vercel ya es una CDN global y
  recomienda no anteponer otro proxy, que romperia su emision de certificados y su cache.
- **API con proxy de Cloudflare** (nube naranja): agrega borde global, ocultamiento
  del origen y proteccion DDoS/WAF. Las respuestas de la API no se cachean
  (`cf-cache-status: DYNAMIC`); la cache de datos es responsabilidad del backend.
- **SSL/TLS Full (strict):** Cloudflare valida el certificado de Railway hacia el origen.
- **Correo:** `TXT @ "v=spf1 -all"` declara que el dominio no envia correo.
- **CORS:** `CORS_ALLOWED_ORIGINS=https://apugo.lat,https://www.apugo.lat,https://apugo-quechua.vercel.app`.
- **Firebase Auth:** `apugo.lat` y `www.apugo.lat` en dominios autorizados.

## Registros DNS (Cloudflare)

| Tipo | Nombre | Contenido | Proxy |
|---|---|---|---|
| A | `@` | `76.76.21.21` | DNS only |
| A | `www` | `76.76.21.21` | DNS only |
| CNAME | `api` | `5hrgk09t.up.railway.app` | Proxied |
| TXT | `_railway-verify.api` | Verificacion de Railway | — |
| TXT | `@` | `v=spf1 -all` | — |

## Evidencia

```text
$ nslookup apugo.lat 1.1.1.1          -> 76.76.21.21
$ nslookup api.apugo.lat 1.1.1.1      -> 104.21.61.29, 172.67.205.105 (Cloudflare)
$ nslookup -type=NS apugo.lat         -> dahlia / roan.ns.cloudflare.com

$ curl -I https://apugo.lat
HTTP/1.1 200 OK
Server: Vercel
X-Vercel-Cache: HIT
Strict-Transport-Security: max-age=63072000

$ curl -I https://api.apugo.lat/health/ready
HTTP/1.1 200 OK
Server: cloudflare
cf-cache-status: DYNAMIC
CF-RAY: a61f06940f551ea2-EZE
x-railway-edge: gru1
{"status":"ok"}

Preflight CORS desde https://apugo.lat -> 204, access-control-allow-origin: https://apugo.lat
Certificados: Let's Encrypt, CN=apugo.lat, vigentes hasta febrero de 2027.
main.dart.js publicado en apugo.lat contiene https://api.apugo.lat.
```

`X-Vercel-Cache: HIT` muestra que el borde de Vercel sirvio la app desde cache;
`CF-RAY ... EZE` indica que la solicitud paso por el nodo de Cloudflare en Buenos Aires.

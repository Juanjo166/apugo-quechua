# Sprint 2: implementacion y validacion

La reorganizacion conserva la version funcional verificada en `a1468c6`
y el historial de desarrollo. No se copian credenciales locales, respaldos de
usuarios ni artefactos de compilacion al repositorio.

| Entregable | Donde revisarlo |
|---|---|
| Codigo, migraciones y arranque | [Aplicacion](../../proyecto/README.md) y [backend](../../proyecto/backend/README.md). |
| SDD y aceptacion | [Registro de especificaciones](../../proyecto/specs/README.md) y [ensayo integrado docente](../../proyecto/specs/007-teacher-administration/evidence-t06.md). |
| API documentada | [Swagger UI local](../../proyecto/backend/README.md#swagger-ui-local-para-la-exposicion), [OpenAPI general](../../proyecto/backend/openapi.json) y [contrato del piloto docente](../../proyecto/specs/007-teacher-administration/openapi.yaml). |
| Pruebas y cobertura | [CI de la revision original](https://github.com/Juanjo166/apugo-quechua/actions/runs/44569141849) y [artefacto Jest](https://github.com/Juanjo166/apugo-quechua/actions/runs/44569141849/artifacts/14553281640). |
| Recorridos de extremo a extremo | [Evidencia E2E local de estudiante y piloto docente](evidencia-e2e.md). |

En **GitHub → Actions → ApuGO CI**, los jobs **Web E2E (learner)** y
**Web E2E (teaching)** prueban Flutter en Chrome con servicios sinteticos.
Los artefactos guardan la captura del resultado o del fallo.
Las pruebas del tutor simulan el proveedor, sin credenciales de Groq.
El job **k6 catalog load** prueba 50 usuarios virtuales por defecto; en
**Run workflow** se puede elegir `2000` para probar las seis mesetas.
El perfil solo llama al catalogo local del runner, no a produccion.

La corrida de GitHub y su resultado se deben comprobar en Actions. Android
en dispositivo, Groq real y el monitoreo de disponibilidad mensual quedan
fuera de esta automatizacion.

Los resultados de carga y las verificaciones locales posteriores se
entregan como anexos del Sprint 2. No pertenecen al commit `a1468c6` ni
implican que la aplicacion este desplegada o toda su capacidad validada.

## Demo: cache del catalogo

NestJS guarda en memoria el catalogo publico validado por 60 segundos.
PostgreSQL sigue siendo la fuente de verdad; los errores no se guardan.
Es una cache por instancia, sin Redis, y se pierde al reiniciar el backend.
No es la misma cache que permite estudiar offline en Android.

Con [NestJS y PostgreSQL levantados](../../proyecto/backend/README.md), deja
pasar al menos 60 segundos sin consultar el catalogo, o reinicia NestJS.
Ejecuta ambos GET en otra ventana de PowerShell:

```powershell
$url = 'http://127.0.0.1:3000/api/v1/catalog/lessons'
1..2 | ForEach-Object {
  $r = Invoke-WebRequest -Uri $url -UseBasicParsing -ErrorAction Stop
  [pscustomobject]@{ Cache = $r.Headers['X-Catalog-Cache']; Lecciones = ($r.Content | ConvertFrom-Json).data.Count }
}
```

Resultado esperado: `MISS` y luego `HIT`, ambos con 30 lecciones. Si esperas
60 segundos desde la carga inicial, el siguiente GET vuelve a ser `MISS`.
`Cache-Control: no-store` impide que el navegador o un proxy guarden la
respuesta; no impide reutilizar los datos dentro de NestJS.

Para la exposicion, muestra `MISS` y `HIT` primero. Mientras vence la cache,
explica que el TTL limita cuanto tiempo puede verse un catalogo anterior si
cambia PostgreSQL. Luego repite el comando: deberia aparecer `MISS` y `HIT`
otra vez. Si usas Flutter en paralelo, evita abrir el catalogo antes de la
primera llamada, porque podria llenar la cache antes de la demo.

### Evidencia local (2026-11-26)

NestJS en una sola instancia local, PostgreSQL en Docker y TTL real de 60
segundos. Las cuatro respuestas devolvieron el mismo contenido:

| Consulta | HTTP | X-Catalog-Cache | Lecciones |
|---|---:|---|---:|
| Primera tras arrancar NestJS | 200 | `MISS` | 30 |
| Segunda inmediata | 200 | `HIT` | 30 |
| Tras esperar 61 segundos | 200 | `MISS` | 30 |
| Segunda despues de renovar | 200 | `HIT` | 30 |

Esta prueba demuestra reutilizacion y vencimiento. No mide capacidad ni
reemplaza el ensayo de carga con k6.

### Ensayo de carga del catalogo con cache

Con el backend local escuchando en `127.0.0.1:3002` y PostgreSQL con las
migraciones aplicadas, ejecuta desde `proyecto` en otra ventana de PowerShell:

```powershell
$env:APUGO_CONFIRM_LOCAL_LOAD = 'local-catalog-cache'
$env:K6_NO_USAGE_REPORT = 'true'
k6 run .\tools\load\catalog-cache.k6.js
```

El script solo llama al endpoint local. Sube a 10, 25 y 50 usuarios virtuales
y verifica HTTP 200, las 30 lecciones y la cabecera `X-Catalog-Cache`. Exige
menos de 1% de errores, p95 de hasta 2 s y al menos 95% de `HIT`. Cierra otras
sesiones que consulten el catalogo y reinicia NestJS antes de repetirlo.

**Resultado local (2026-11-26, k6 2.4.0):**

| Indicador | Resultado |
|---|---:|
| Usuarios virtuales maximos | 50 |
| Solicitudes con catalogo valido | 2819 de 2819 |
| Respuestas `HIT` / `MISS` | 2807 / 12 |
| Porcentaje de `HIT` | 99.57% |
| Latencia HTTP p95 / p99 | 1.07 ms / 1.40 ms |
| Lecturas del catalogo en PostgreSQL | 2 |

El contador en el repositorio PostgreSQL registro la carga inicial y una
renovacion al vencer el TTL. Varias solicitudes `MISS` compartieron esas
cargas. Todos los umbrales pasaron. Es una medicion por loopback de un
endpoint publico, no una comparacion sin cache ni una prueba de capacidad
de toda la aplicacion a 2000 usuarios virtuales.

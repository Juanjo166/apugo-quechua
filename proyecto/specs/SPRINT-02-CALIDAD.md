# Sprint 2: validacion de atributos de calidad

Fuente: Sprint 1, `docs/01-analisis-de-sistema/08-escenarios-atributos-calidad.md`.
Las metas originales se conservan como propuestas por validar. Una prueba
funcional o un smoke no sustituye una medicion de rendimiento.

| Escenario | Evidencia actual | Que falta |
|---|---|---|
| EQ-01 Rendimiento | Listado REST aprobado localmente a 200 VU: p95 3.01 ms, 0 fallos en 23 936 peticiones de la meseta. | La evidencia cubre solo el listado; no hay endpoint de detalle ni multimedia en este ensayo. |
| EQ-02 Disponibilidad | Pruebas de salud y respuesta controlada ante fallo SQL. | Monitoreo en un entorno publicado durante un mes para contrastar 99.5 %. |
| EQ-03 Escalabilidad | [Comparacion local a 300 VU durante 15 min](#eq-03-catalogo-y-progreso-con-replicas): ambas topologias cumplieron los umbrales medidos, con 0 fallos. | La identidad fue simulada y las replicas compartieron equipo y base; no acredita Firebase Auth real ni capacidad de produccion. |
| EQ-04 Seguridad | [Matriz de casos del piloto](#eq-04-casos-del-piloto) y [ensayo integrado](007-teacher-administration/evidence-t06.md). | La evidencia corresponde a los roles, rutas y datos sinteticos evaluados, no a una auditoria de toda la aplicacion. |
| EQ-05 Mantenibilidad | [Cambio aislado de regla y barrera de dependencias](#eq-05-cambio-de-regla-y-dependencias): ensayo local aprobado. | Publicar la revision de entrega actualizada y verificar el CI de esa revision. |
| EQ-06 Privacidad | [Ensayo local con proveedor simulado](#eq-06-y-eq-07-ensayo-local-del-tutor): contexto, mensaje, historial, respuesta y sugerencia local verificada en Chrome. | La redaccion cubre formatos concretos, no cualquier dato personal. |
| EQ-07 Fallo del tutor | [Ensayo local con proveedor simulado](#eq-06-y-eq-07-ensayo-local-del-tutor): respuestas 429, 502 y 504 en menos de 25 s, registros sin detalle crudo, recuperacion del cliente y continuidad visible en Chrome. | El caso de interfaz sustituye la respuesta HTTP y no verifica persistencia en Firestore. |

## EQ-03: catalogo y progreso con replicas

El [laboratorio](../backend/test/mixed-load-lab.manual.mjs) siembra 300
cuentas y snapshots sinteticos en `apugo_sprint2_mixed_test`. Levanta
uno o dos procesos independientes de NestJS con la misma base real, pero
sustituye el verificador Firebase por identidades de prueba en loopback.
Un proxy local reparte cada ruta por turnos y marca la replica que atiende.
El [script k6](../tools/load/sprint2-mixed.k6.js) solo lee catalogo (75 %)
y progreso (25 %), valida el contenido esperado y no sigue redirecciones.
Cada VU intenta una solicitud por segundo si la respuesta llega a tiempo.
El monitor toma muestras de conexiones de la API cada 5 s; no son picos
continuos. No se usa Redis ni se ejercitan login, escrituras o produccion.

**Smoke aprobado:** k6 2.4.0, Windows, PostgreSQL local en Docker,
4 VU con meseta de 8 s por topologia. Resultados de la meseta:

| Replicas | Catalogo / progreso | Fallos | p95 global | p95 catalogo / progreso | Max. de conexiones observado |
|---:|---:|---:|---:|---:|---:|
| 1 | 24 / 8 | 0 | 11.41 ms | 13.35 / 8.51 ms | 2 |
| 2 | 24 / 8 | 0 | 16.47 ms | 8.69 / 18.74 ms | 4 (2 por replica) |

En la segunda corrida cada replica atendio 12 lecturas de catalogo y
4 de progreso en la meseta. Los archivos `build/eq03-smoke-{1,2}.json` y
`build/eq03-smoke-{1,2}-lab.jsonl` son evidencia local. La muestra corta
solo valida el montaje; no permite concluir que las replicas mejoren o
empeoren el rendimiento a 300 VU.

### Corrida completa del 2026-11-23

**Ambas topologias cumplieron los umbrales locales.** Se ejecutaron por
separado, con 30 s de rampa y 15 min a 300 VU por topologia. Resultados
exclusivos de la meseta:

| Replicas | Solicitudes catalogo / progreso | Fallos | p95 global | p99 global | p95 catalogo / progreso | Conexiones max. observadas |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 202 442 / 67 486 | 0 | 5.52 ms | 10.26 ms | 4.74 / 7.10 ms | 10 |
| 2 | 202 435 / 67 489 | 0 | 4.49 ms | 7.34 ms | 3.78 / 5.55 ms | 20 (10 por replica) |

Los umbrales fueron p95 <= 3 s y fallos < 1 %, tambien por ruta. La
segunda topologia redujo el p95 global observado aproximadamente un 19 %
y duplico el maximo simultaneo de conexiones de la API en 187 muestras
por topologia. Ambas replicas atendieron trafico de las dos rutas. Una
sola repeticion por topologia no prueba una mejora reproducible ni una
necesidad de agregar replicas, dado que una ya cumplio el objetivo local.

La evidencia esta en `build/eq03-full-20261123-124424/`: resumenes JSON,
salida de k6, muestras SQL y registro de ejecucion. Los dos resumenes y
la consola de k6 registran todos los umbrales como cumplidos. La corrida
termino a las 13:15:51 (Lima); el ejecutor no conservo el codigo de salida
de k6, por lo que se registra como no disponible y no se supone `0`.
No se atribuye el resultado a `a1468c6`, al CI ni a un despliegue real.

**Repetir:** crear una base PostgreSQL dedicada con el nombre anterior
en el contenedor local de ApuGO. No usar una base existente de usuarios.
En `backend/`, compilar y luego iniciar el laboratorio con `1` replica:

```powershell
npm run build
$env:APUGO_CONFIRM_LOCAL_LOAD = 'local-mixed'
# Ejemplo con los valores por defecto de Docker Compose local.
$env:APUGO_MIXED_DATABASE_URL = 'postgresql://apugo:apugo-local-only@127.0.0.1:5433/apugo_sprint2_mixed_test'
node test/mixed-load-lab.manual.mjs 1
```

En otra terminal desde la raiz, esperar el aviso de laboratorio listo:

```powershell
k6 run -e APUGO_CONFIRM_LOCAL_LOAD=local-mixed -e APUGO_LOAD_PROFILE=eq03 -e APUGO_LOAD_REPLICAS=1 --summary-export=build/eq03-1.json tools/load/sprint2-mixed.k6.js
```

Registrar la salida del monitor. Detener el laboratorio y repetir con `2`
en ambos comandos y `build/eq03-2.json`. Usar primero el perfil `smoke`
tras cambios de entorno. Para EQ-03, cada corrida sostiene 300 VU durante
15 min despues de 30 s de rampa. Comparar p95, fallos y conexiones con el
mismo equipo, base y mezcla.

En Windows, el [ejecutor secuencial](../tools/load/run-sprint2-mixed.ps1)
puede iniciar ambas topologias sin solaparlas, desde la raiz y con las dos
variables del laboratorio configuradas:

```powershell
./tools/load/run-sprint2-mixed.ps1 -K6 k6.exe
```

Si k6 no esta en `PATH`, pasar la ruta completa al ejecutable. El
directorio `build/eq03-full-<fecha>-<hora>/` guarda el estado de cada
topologia en `status.jsonl`, los resumenes k6 y las muestras PostgreSQL.
`running` no acredita ningun resultado; revisar el codigo de salida, el
resumen de cada meseta y los registros de ambas topologias.

El [lector de resultados](../tools/load/summarize-sprint2-mixed.mjs)
resume la meseta global y por ruta, las solicitudes validas por replica y
el maximo simultaneo observado de conexiones. `complete` indica que el
ejecutor termino, no que las pruebas pasaron: revisar `verdict` en cada
topologia. No califica como aprobada una corrida corta o sin muestras SQL.
`passed-metrics-exit-unrecorded` indica que se comprobaron los umbrales
en el resumen de k6, pero no se registro su codigo de salida.

```powershell
node tools/load/summarize-sprint2-mixed.mjs build/eq03-full-<fecha>-<hora>
```

## EQ-04: casos del piloto

La [suite de integracion](../backend/test/teaching-administration.integration.mjs)
define estos casos. El [cierre T06](007-teacher-administration/evidence-t06.md)
documenta el CI y el ensayo previo; esta tabla no representa una nueva corrida.

| Caso | Resultado comprobado por la suite |
|---|---|
| Listado de cuentas del piloto | Respuesta limitada a identificador, rol, estado y version. |
| Alcance por docente | El otro docente no ve el grupo ni el contenido ajeno. |
| Evaluacion por grupo | El alumno asignado ve la evaluacion; el alumno ajeno no la lista. |
| Baja del grupo | El reporte del profesor deja de mostrar al estudiante retirado. |
| Fallo de auditoria | La transaccion revierte los cambios de grupo, cuenta y version. |
| Reenvio de una entrega | Se conserva un unico recibo y no se altera el XP. |

## EQ-05: cambio de regla y dependencias

El [ensayo reproducible](../backend/test/reward-rule-rehearsal.manual.mjs)
cambia el valor de un acierto de repaso de 15 a 18 solo al compilar una
copia temporal de la politica. La expectativa de 15 falla con la variante;
la de 18 pasa. Los puntajes de errores y contrarreloj, y el caso probado
del tope diario, se mantienen. No se cambia el puntaje de la aplicacion.

La [barrera Jest](../backend/test/jest/domain-boundary.test.mjs) revisa las
referencias de importacion literales en `src/modules/*/domain`. Solo admite
rutas relativas a otro archivo del dominio. Un caso sintetico comprueba que
rechaza referencias externas y hacia aplicacion, presentacion e
infraestructura. No es una auditoria de dependencias dinamicas no literales.

Resultado local: 22 pruebas Jest aprobadas, 94.77 % de cobertura de lineas
en los mismos cuatro archivos. El paso Jest del CI incluye las pruebas al
publicar esta copia; no se atribuyen al commit fijo `a1468c6`.

```powershell
# Desde backend/
npm run test:coverage
node test/reward-rule-rehearsal.manual.mjs
```

## EQ-06 y EQ-07: ensayo local del tutor

Prueba con datos sinteticos y `fetch` simulado; no llama a Groq ni usa
credenciales reales. El [test del proxy](../api/_chatbot_handler.test.js)
inspecciona el JSON que se enviaria al proveedor y la respuesta al cliente.
El filtro cubre correos, moviles peruanos y DNI de ocho digitos etiquetados;
no anonimiza nombres, direcciones ni formatos arbitrarios. Los errores del
proveedor se clasifican, pero su detalle no llega al cliente ni al log.

| Fallo simulado | Respuesta del proxy | Tiempo local |
|---|---|---:|
| Cuota del proveedor (429) | 429 `rate_limited` | 0.9 ms |
| Proveedor no disponible (503) | 502 `upstream_error` | 0.6 ms |
| Proveedor no responde | 504 `timeout` | 20 012 ms |

Resultado: 33 pruebas Node y 17 pruebas Flutter aprobadas. El cliente
Flutter mostro el mensaje de error en el modelo del chat y pudo recibir
otra respuesta sin reenviar ese error en el historial. Se midio el tiempo
del handler, no la latencia desde un dispositivo ni Vercel. Los resultados
son de la copia local y no se atribuyen al commit fijo `a1468c6`.

```powershell
node --test api/_chatbot_handler.test.js api/_cors.test.js api/_prompt.test.js api/_upstream_error.test.js
flutter test --no-pub test/chatbot_context_test.dart test/chatbot_service_test.dart
```

### Continuidad del curso

La [prueba de widgets](../test/chatbot_course_continuity_test.dart) abre el
tutor desde Aprender y sustituye `/api/chatbot` por una respuesta `504`.
Comprueba el mensaje visible, el cierre del tutor, las mismas 320 XP y
una leccion completada, y que Continuar vuelva a seleccionar la leccion 2.
La recomendacion de Aprender se calcula en Flutter con el catalogo y el
progreso. Mostrarla y abrir el tutor no genera solicitudes al tutor; al
pulsar una pregunta sugerida se envia una solicitud con la leccion 2 y
las 320 XP, pero sin UID ni correo. Volver y continuar no genera otra
solicitud al tutor.
Usa datos sinteticos en memoria y el catalogo empaquetado. No valida
persistencia, sincronizacion ni recorrido con una cuenta real.

**Chrome aprobado el 2026-11-23**, con Flutter 3.41.4. El ejecutor
original en Windows devolvio 404 para CanvasKit. Se ejecuto la misma
prueba con una copia temporal de `flutter_tools` en `build/`: en
`_localCanvasKitHandler`, se uso `request.url.path` en lugar de convertir
la URL a una ruta Windows. No se modifico el SDK instalado ni se uso
Groq. El resultado corresponde a la copia local del proyecto, no al CI
ni a la demo docente de la version fija.

## Ensayo k6 del catalogo

Usar una base PostgreSQL local de pruebas con migraciones aplicadas y
NestJS disponible en `127.0.0.1:3002` (ver la
[guia local](007-teacher-administration/local-pilot.md)). No usa cuentas,
no escribe datos, no usa Redis y no sigue redirecciones. El destino es
fijo: no usar contra la app publicada.

Desde la raiz, con k6 instalado:

```powershell
$env:APUGO_CONFIRM_LOCAL_LOAD = 'local-catalog'
$env:APUGO_LOAD_PROFILE = 'smoke'
New-Item -ItemType Directory -Force build | Out-Null
k6 run --summary-export=build/k6-sprint2-smoke.json tools/load/sprint2-catalog.k6.js
```

Con el smoke aprobado, repetir cambiando el perfil a `eq01` y el nombre
del JSON. El perfil tiene una meseta de 200 VU; las rampas no cuentan
para sus umbrales. Solo despues, en un equipo dedicado y monitorizado,
considerar `extended`: mesetas de 200, 300, 500, 1000, 1500 y 2000 VU.
En ese perfil solo la primera meseta aplica el criterio EQ-01. Exportar
una serie comprimida y analizar por tramo para
informar el maximo alcanzado, p95 y errores, sin confundir el agregado
con una medicion a 2000 VU. No equivale a EQ-03 ni valida la app completa.
La etiqueta `stage` del JSON identifica los tramos de un minuto del perfil
extendido, empezando en 0; las mesetas son 1, 3, 5, 7, 9 y 11. Ver
[umbrales y submetricas de k6](https://grafana.com/docs/k6/latest/using-k6/thresholds/).

```powershell
$env:APUGO_CONFIRM_LOCAL_LOAD = 'local-catalog'
$env:APUGO_LOAD_PROFILE = 'extended'
k6 run --summary-export=build/k6-sprint2-extended.json --out json=build/k6-sprint2-extended-series.json.gz tools/load/sprint2-catalog.k6.js
node tools/load/summarize-sprint2-catalog.mjs build/k6-sprint2-extended-series.json.gz
```

El lector espera la serie del perfil `extended` ya cerrada y no mezcla
la rampa con las mesetas. Una meseta sin muestras se devuelve con
latencia y porcentaje de errores nulos, no como una prueba aprobada.

Registrar commit, version de k6, CPU/RAM del generador y del backend, base
de datos, VU, solicitudes, p95/p99, errores y uso de recursos. Si no se
alcanza un objetivo, entregar el resultado real y su limite.

## Resultado inicial: smoke del 2026-11-19

- k6 2.4.0 en Windows, NestJS en el mismo equipo, PostgreSQL en Docker
  con base exclusiva `apugo_sprint2_load_test` y migraciones 001 a 009.
  Se uso la copia local, no una revision aislada publicada.
- Maximo observado: **1 VU**. En la meseta: **8 peticiones**, **0 errores**,
  **p95 3.96 ms** y **p99 4.23 ms**. El total fue 14 peticiones incluyendo
  la comprobacion previa. Resumen local: `build/k6-sprint2-smoke.json`.
- El plan extendido fue aceptado por `k6 inspect`, no ejecutado. Recursos
  del equipo no medidos en este smoke.

## EQ-01: resultado del 2026-11-19

**Aprobado para el listado local.** k6 termino con codigo 0. En la
meseta se completaron **23 936 peticiones** (aprox. 199.5/s), con **0
fallos**, **p95 3.01 ms**, **p99 3.76 ms** y maximo de **12.18 ms**.
Objetivos: p95 <= 2 s y fallos < 1 %. El maximo observado fue 200 VU.
Resumen: `build/k6-sprint2-eq01.json`. Serie por solicitud:
`build/k6-sprint2-eq01-series.json`. Son salidas locales no versionadas.

- Generador k6 2.4.0 y NestJS en el mismo Windows: Intel Core i5-11400H,
  12 hilos logicos, 15.7 GiB de RAM fisica. PostgreSQL en Docker Desktop,
  base exclusiva `apugo_sprint2_load_test`, 30 lecciones, sin Redis.
- Una instancia de NestJS en loopback, desde la copia de trabajo local
  (no se atribuye el resultado a un commit publicado). Una solicitud al
  catalogo por iteracion y una pausa de 1 s por VU.
- Perfil `eq01`: rampa de 60 s, meseta de 120 s a 200 VU y bajada de 5 s.
  No se midieron Flutter, multimedia, escrituras ni el tutor.
- Muestra puntual en la meseta: NestJS 195.1 MiB, k6 115.1 MiB;
  PostgreSQL 4.02 % de CPU del contenedor, 78.57 MiB de memoria y 10
  conexiones ociosas en la base de prueba. No son picos ni promedios.

La medicion EQ-01 no acredita EQ-03 ni capacidad de produccion.

## Perfil extendido: resultado del 2026-11-19

Mismo laboratorio local y endpoint que EQ-01. La corrida alcanzo
**2 000 VU**, termino con codigo 0 y registro **603 004 solicitudes
HTTP sin errores**, incluyendo la comprobacion inicial, rampas y mesetas.
Cada meseta tuvo aproximadamente 60 segundos de muestras.

| VU | Solicitudes | Respuestas invalidas | p95 (ms) | p99 (ms) |
|---:|---:|---:|---:|---:|
| 200 | 11 978 | 0 | 2.70 | 3.24 |
| 300 | 17 957 | 0 | 3.33 | 4.84 |
| 500 | 29 929 | 0 | 3.59 | 6.03 |
| 1 000 | 59 818 | 0 | 3.79 | 8.97 |
| 1 500 | 89 729 | 0 | 8.31 | 34.63 |
| 2 000 | 118 893 | 0 | 46.30 | 88.44 |

Los percentiles por meseta son calculados sobre la serie. Los umbrales
de EQ-01 se aplicaron solo al tramo de 200 VU; el resto es evidencia
exploratoria. A 2 000 VU el p95 aumento respecto a 1 500 VU aunque no
hubo errores. No se probaron replicas, progreso, login ni escrituras.

En 29 muestras, los maximos observados fueron 234.1 MiB de NestJS,
947.5 MiB de k6, 38.83 % de CPU reportada por Docker para PostgreSQL
y 10 conexiones del backend. No son picos continuos.

Archivos locales: `build/k6-sprint2-extended.json` (resumen global),
`build/k6-sprint2-extended-plateaus.json` (tabla por meseta),
`build/k6-sprint2-extended-series.json.gz` (serie) y
`build/k6-sprint2-extended-resources.jsonl` (muestras).

# Pruebas de carga k6 en AWS

Fecha: 11 de diciembre de 2026. Region `us-east-2`. Metas por meseta:
p95 <= 2 s y menos de 1 % de fallos.

| Prueba | Resultado |
|---|---|
| Lectura del catalogo, 2000 usuarios | **Superada** |
| Escritura de lecciones, 1000 usuarios (6 copias) | **Superada** |
| Escritura de lecciones, 2000 usuarios | **No superada**: cerca de 3 % de fallos |

## Lectura

`deployed-catalog.k6.js` contra `https://api-aws.apugo.lat`, desde una PC en
Peru, con las 2 copias habituales (0.25 vCPU).

| | Railway, sin Redis | Railway + Redis | AWS |
|---|---|---|---|
| Solicitudes | 495 181 | 499 899 | **533 236** |
| Fallidas | 0 | 0 | 1 |
| p95 general | 244 ms | 217 ms | **139 ms** |
| p95 con 2000 usuarios | 231 ms | 223 ms | **144 ms** |

La CPU promedio termino en 63 %, apenas sobre el objetivo de 60 %, y se
mantuvieron 2 copias: esta prueba **no demuestra el autoescalado**.

## Escritura

Laboratorio temporal dentro de AWS (`proyecto/infra/aws/lab`), con k6 en Fargate,
balanceador interno, una base aparte y 2000 cuentas sinteticas en la misma
instancia RDS `db.t4g.micro`. Cada usuario inicia y completa una leccion y
consulta el ranking cada pocos segundos.

p95 · flujos fallidos:

| Usuarios | 2 copias, original | 6 copias, original | + ranking | + guardado optimizado | + copias de 0.5 vCPU |
|---|---|---|---|---|---|
| 250 | 83 ms · 0 % | 289 ms · 0.02 % | 23 ms · 0 % | 11 ms · 0 % | 13 ms · 0 % |
| 500 | 488 ms · 0.01 % | 130 ms · 0.03 % | 602 ms · 0.04 % | 81 ms · 0 % | 12 ms · 0 % |
| 1000 | **4.57 s** · 0.73 % | 393 ms · 0 % | 542 ms · 0 % | 174 ms · 0 % | 198 ms · 0 % |
| 2000 | no llego (k6 aborto) | **3.22 s · 10.56 %** | **3.02 s · 5.86 %** | **2.22 s · 2.97 %** | 1.46 s · **3.27 %** |
| Lecciones guardadas | 45 225 | 91 705 | 95 093 | 111 343 | 110 014 |
| CPU maxima de RDS | 44 % | 94 % | 91 % | 72 % | 78 % |

Los picos de CPU son promedios o maximos por minuto de CloudWatch.

### Que se cambio

1. **Ranking.** Cada leccion borraba la cache del ranking y casi toda lectura
   volvia a PostgreSQL. Ahora vence como maximo un segundo despues de escribir.
2. **Guardado.** Una leccion pasa de 18 a 9 viajes a la base: bloqueo de usuario
   y saldo en una consulta, lectura conjunta de intento, recibo y progreso, y
   escritura de progreso, recibo y saldo en una sola sentencia preparada. Se
   conservan la transaccion, los bloqueos y las reglas de XP.

### Lectura de los resultados

- **Agregar copias ayuda:** con 2 copias se satura la API; con 6, el limite pasa
  a la base y a sus 60 conexiones (10 por copia), todas ocupadas.
- Los fallos son `database_unavailable`: coincide con esperas de mas de 3 s por
  una conexion libre.
- Duplicar la CPU de la API baja el p95, pero no los fallos. No se adopto por su
  costo. Siguientes opciones: ajustar el pool o una instancia RDS con mas CPU.
- **Integridad:** en todas las corridas el XP de cada cuenta es igual a la suma
  de sus recibos.

### Limitaciones

- Una corrida por configuracion: las diferencias pequenas pueden ser variacion.
- El laboratorio sustituye la verificacion de Firebase por cuentas sinteticas.
  La API real consulta a Firebase en cada solicitud y admite 32 verificaciones
  simultaneas por copia; ese limite **no se midio**.
- El numero de copias fue fijo; no se midio el autoescalado.

## Reproducir

El laboratorio se elimino al terminar. Para repetirlo: publicar en ECR las
imagenes `apugo-api:writelab` (la API con `test/write-scale-aws.manual.mjs`) y
`apugo-api:k6lab` (k6 con `tools/load/write-scale.k6.js`), aplicar
`proyecto/infra/aws/lab`, ejecutar las tareas `seed`, `apugo-k6` y `report`, y al
final `drop` y `terraform destroy`.

Resultados crudos: [`k6/`](k6/). El umbral que k6 exporta como `true` es el que
**no** se cumplio.

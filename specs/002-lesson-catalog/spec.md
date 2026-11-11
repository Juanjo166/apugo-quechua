# SDD-002: Catalogo de lecciones de solo lectura

Estado: completada en el alcance acordado; [Web, Android y CI verificados](evidence-smoke.md).
Fecha: 2026-11-11.
Depende del [cierre de SDD-001](../001-backend-auth/closure.md).

## Problema y alcance

Aprender construye la ruta con nodos fijos y consulta LessonData.lessons para
calcular el total y la siguiente leccion. Firestore vincula el progreso al
numero de leccion; los ejercicios todavia se resuelven en Flutter. Mover
primero el catalogo permite probar una lectura de negocio en NestJS y
PostgreSQL sin cambiar el significado de los datos de los estudiantes.

Como estudiante, quiero ver el mismo recorrido y continuar en la misma
leccion cuando el catalogo provenga de la API, sin perder mi progreso.

Incluye los metadatos de las 30 lecciones actuales en cuatro unidades, una
ruta de lectura y su consumo optativo en Aprender para Web y Android.
No incluye preguntas/respuestas, dialogos, practicas, edicion de contenido,
redistribucion del curso, migracion de progreso/XP/rachas/vidas/logros/ranking,
Redis, despliegue ni carga de 500 usuarios. El progreso sigue en Firestore.

## Requisitos

| ID | Comportamiento |
|---|---|
| CAT-01 | Sembrar exactamente los IDs 1 a 30 con titulos, subtitulos y unidades del catalogo Flutter de la rama base acordada. Conservar orden y asignacion a unidades. |
| CAT-02 | Exponer solo metadatos comunes. No incluir preguntas, respuestas, progreso, identificadores de usuario ni configuracion interna. |
| CAT-03 | Aprender consume un solo catalogo efectivo para nodos, total y siguiente leccion. El estado de cada leccion y su desbloqueo se calculan con el mismo progreso Firestore. |
| CAT-04 | Fuente empaquetada por defecto. API solo al elegirla explicitamente con configuracion valida. No usar un catalogo remoto parcial o incompatible con las preguntas empaquetadas. |
| CAT-05 | Mostrar carga y, ante un fallo remoto, ofrecer Reintentar o Usar catalogo local. El cambio a la copia local no es silencioso y no modifica progreso ni sesion. |
| CAT-06 | Mantener navegacion, identificadores de guardado y estilo visual de Aprender en Web y Android. Abrir una leccion sigue usando sus ejercicios empaquetados. |

## Contrato HTTP

`GET /api/v1/catalog/lessons`: lectura publica de metadatos, sin Bearer ni
selectores query. No cambia la autenticacion de Flutter ni de las rutas
privadas. Un origen Web no permitido no obtiene permiso CORS.

200: objeto `data` con una lista de 30 elementos ordenados por id ascendente.
Cada elemento tiene solo `id` y `unit` enteros, y `title` y `subtitle`
cadenas no vacias. Ejemplo de un elemento (no es la respuesta completa):

```json
{ "id": 1, "unit": 1, "title": "Saludos", "subtitle": "Napaykuna" }
```

400 `bad_request` para selectores query; 503 `database_unavailable` cuando SQL
no responde o `catalog_unavailable` si falta la tabla o el catalogo no esta
completo o es incoherente; 500 ante un fallo inesperado. Errores con el envelope comun,
requestId y mensajes seguros. En esta entrega todas las respuestas son
no-store; Redis y cache HTTP se evaluan en otra especificacion.

## Criterios de aceptacion

| ID | Resultado verificable |
|---|---|
| AC-01 | Desde base vacia, migracion y semilla producen 30 filas equivalentes al catalogo empaquetado. Segunda ejecucion no duplica filas; no cambia app_users. |
| AC-02 | GET sin token responde 200, entrega solo los cuatro campos en orden y coincide con OpenAPI. |
| AC-03 | SQL caido o catalogo incompleto da 503 seguro; query inesperada da 400; CORS conserva su configuracion. |
| AC-04 | En modo empaquetado no hay llamada al catalogo. En modo API se utiliza la respuesta valida para dibujar Aprender. |
| AC-05 | Una respuesta con IDs faltantes, duplicados o ajenos, unidades incorrectas o tipos invalidos no se acepta. |
| AC-06 | Ante timeout, 503 o respuesta invalida, se muestra error; Reintentar vuelve a consultar y Usar catalogo local activa el respaldo visible. |
| AC-07 | Con el mismo progreso sintetico, ambos modos muestran igual total, siguiente leccion, nodos y acceso a preguntas. No escriben progreso al cargar el catalogo. |
| AC-08 | En Web y Android, abrir Aprender, entrar a una leccion y volver conserva el estado; smoke de respaldo y CI pasan sin credenciales productivas. |

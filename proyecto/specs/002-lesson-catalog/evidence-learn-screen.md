# Evidencia T04 / V03: catalogo en Aprender

Fecha: 2026-11-11. Base Git 66c35e4 mas cambios locales.
Flutter 3.41.4 / Dart 3.11.1 en Windows.

Aprender consume un solo catalogo tipado para el total, el encabezado de la
siguiente leccion y la ruta por unidades. Conserva iconos, colores y posiciones
por ID. Los candados y el estado provienen del stream de progreso Firestore;
los IDs y el flujo de apertura hacia LessonScreen no cambian. Cargar metadatos
no escribe progreso.

Sin CATALOG_SOURCE, Aprender usa el catalogo empaquetado. Con
`--dart-define=CATALOG_SOURCE=api` y API_BASE_URL valida, usa el GET de NestJS.
Si falla, muestra Reintentar y Usar catalogo local. El respaldo se anuncia y
dura la instancia de la pantalla; no cambia el modo de autenticacion. Un
resultado tardio no sustituye el reintento vigente ni actua tras desmontar
la pantalla. No se vuelve a consultar con cada evento de progreso.

| Comprobacion | Resultado |
|---|---|
| flutter test --no-pub test/learn_catalog_test.dart | 7 aprobadas |
| flutter test --no-pub | 117 aprobadas |
| flutter analyze --no-pub lib test | Sin incidencias |
| Metadatos remotos diferentes en doble | Se muestran titulo en encabezado y subtitulo en nodo |
| 503 / error de datos | Reintento remoto y respaldo local explicito verificados |
| Ambos modos con progreso sintetico | 1 de 30; siguiente ID 2; leccion 3 bloqueada; Continuar y nodo usan el mismo ID |
| Eventos de progreso y resultados tardios | Una lectura inicial; solo el ultimo intento puede actualizar la pantalla |

AC-04, AC-06 y AC-07 cubiertos por pruebas de widgets y de repositorio,
con progreso y apertura inyectados. La ejecucion real del recorrido con
NestJS, Chrome y Android y la verificacion remota de CI corresponden a T05.

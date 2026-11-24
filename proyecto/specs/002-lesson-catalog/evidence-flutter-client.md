# Evidencia T03: fuentes Flutter del catalogo

Fecha: 2026-11-11. Base Git 66c35e4 mas cambios locales.
Flutter 3.41.4 / Dart 3.11.1 en Windows.

LessonCatalogRepository expone una fuente empaquetada y otra HTTP dedicada
al GET publico. El modelo devuelve una lista inmutable de 30 lecciones y
verifica IDs en orden, unidades esperadas, campos exactos y textos no vacios.
No importa Firebase, no cambia los datos de LessonData ni modifica progreso.

La seleccion desde compilacion usa CATALOG_SOURCE=bundled por defecto. Con
CATALOG_SOURCE=api se exige API_BASE_URL valida; un valor desconocido falla
sin hacer HTTP. El GET fijo no envia Bearer ni sigue redirecciones. Lee UTF-8,
acota cuerpo a 64 KiB y espera a 10 segundos incluyendo la lectura del cuerpo.
Devuelve errores seguros, no reintenta ni activa respaldo por su cuenta.

| Comprobacion | Resultado |
|---|---|
| flutter test --no-pub | 110 aprobadas, incluidas 8 nuevas de repositorio |
| flutter analyze --no-pub lib test | Sin incidencias en el codigo activo; el analisis desde la raiz tambien alcanza una copia Android local en build con avisos informativos heredados |
| Modo empaquetado con URL configurada | Usa los metadatos locales sin crear cliente HTTP |
| Modo API con doble HTTP | GET fijo sin token, 30 IDs en orden y texto UTF-8 |
| Respuesta parcial, duplicada, desordenada o de tipos/unidades incompatibles | Rechazada |
| JSON/UTF-8 invalido, cuerpo excesivo, 503, 401, red y timeout | Error seguro; no hay respaldo ni reintento automatico; se cierra el cliente |

Las pruebas HTTP usan un doble. La ruta SQL real se verifico por separado
en T02. AC-05 verificado en el cliente; AC-04 y V03 quedan parciales hasta
conectar Aprender y probar el comportamiento visible. No se cambia el flujo
de acceso: CATALOG_SOURCE no surte efecto en la UI hasta T04.

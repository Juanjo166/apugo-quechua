# Cierre tecnico de SDD-001

Fecha: 2026-11-11. Alcance: Flutter Web y Android, NestJS y PostgreSQL,
Firebase Auth como identidad y Firestore como fuente del progreso. Las pruebas
reales usaron apugo-pruebas, no la aplicacion publicada.

## Criterios de aceptacion

| Criterio | Resultado y evidencia |
|---|---|
| AC-01 | [Firebase real](evidence-firebase-real.md): bootstrap/me 200 con mismo perfil; [SQL](evidence-accounts.md) acredita unicidad. |
| AC-02 | [HTTP/SQL](evidence-private-endpoints.md): bootstrap simultaneo para una identidad sintetica crea una sola cuenta. |
| AC-03 | [Firebase real](evidence-firebase-real.md): ausente, alterado, expirado, revocado y cuenta deshabilitada rechazados. [HTTP/SQL](evidence-private-endpoints.md) acredita ausencia de escrituras con identidad invalida simulada. El token real de otro proyecto se omitio; [pruebas locales](evidence-firebase-verifier.md) cubren audiencia y emisor incorrectos con el SDK Admin y tokens sinteticos. |
| AC-04 | [HTTP/SQL](evidence-private-endpoints.md): bootstrap conserva ID y roles teacher/admin. |
| AC-05 | [HTTP/SQL](evidence-private-endpoints.md): rol o UID en body rechazados con 400 y sin escrituras. |
| AC-06 | [HTTP/SQL](evidence-private-endpoints.md): cuenta inactiva recibe 403 en ambas rutas y no se reactiva. |
| AC-07 | [HTTP/SQL](evidence-private-endpoints.md): SQL caido y verificador indisponible simulado producen 503 sin detalles privados. |
| AC-08 | [HTTP/SQL](evidence-private-endpoints.md): CORS permitido/prohibido; [Android real](evidence-android-firebase-test.md): acceso con token sin depender de CORS. |
| AC-09 | [Cliente Flutter](evidence-flutter-client.md): refresco unico ante 401; [acceso Flutter](evidence-flutter-access.md): segundo 401 ofrece volver al login. |
| AC-10 | [Acceso Flutter](evidence-flutter-access.md): 503 y timeout permiten reintentar sin cerrar sesion. |
| AC-11 | [Acceso Flutter](evidence-flutter-access.md): una respuesta tardia de otra sesion no abre Inicio. |
| AC-12 | [Flutter](evidence-flutter-access.md): modos legado/API; recorridos reales confirmados en [Web](evidence-web-firebase-test.md) y [Android](evidence-android-firebase-test.md). No se migro progreso. |
| AC-13 | [SQL](evidence-accounts.md): migracion desde cero y persistencia tras reinicio de PostgreSQL. |
| AC-14 | [HTTP/SQL](evidence-private-endpoints.md) y [OpenAPI](evidence-openapi.md): errores sanitizados, requestId correlacionado y no-store. |

## Verificacion de la copia de cierre

Sobre una copia limpia del indice, con las dependencias de la rama publicada:
Flutter resolvio el lockfile, paso 97 pruebas y el analisis no encontro errores
ni advertencias (solo avisos informativos). NestJS paso npm ci, lint, build y
20 pruebas. Se verificaron enlaces locales y se revisaron los archivos a
publicar sin detectar patrones de credenciales. No se repitieron las pruebas
manuales con Firebase real en este cierre.

## Limites y seguimiento

- La excepcion de AC-03 es una omision de ejecucion, no una prueba aprobada ni
  una relajacion del requisito de seguridad.
- El [ADR de Firebase Auth](design.md#adr-sdd-001-conservar-firebase-auth) esta
  documentado aqui. Su incorporacion al repositorio academico es seguimiento
  documental separado; ese repositorio no se modifica en este cierre.
- La APK de pruebas uso las dependencias de la rama publicada. La actualizacion
  local de FlutterFire que requiere un Kotlin mas nuevo queda fuera del commit.
- No acredita despliegue productivo, Redis, migracion de progreso ni 500 usuarios.

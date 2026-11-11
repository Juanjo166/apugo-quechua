# Evidencia T05/T06: endpoints privados

Fecha: 2026-11-09. Base Git: 977d6ff mas cambios locales sin commit.
Entorno: Node 24.19.0, NestJS 12.4.0, Docker Desktop Linux, PostgreSQL 17.

## Implementacion

- POST /api/v1/auth/bootstrap y GET /api/v1/me con guard Firebase.
- Identidad de entrada exclusiva del guard; respuesta proyectada a perfil propio.
- Bootstrap idempotente, sin sobrescribir rol/estado; me no crea cuentas.
- Body con campos, tipos inesperados y selectores query rechazados con 400.
- Cuenta inactiva: 403. Perfil ausente: 404. Conexion SQL fallida: 503.
- Mapeo de fallos SQL por infraestructura sin introducir drivers en aplicacion.
- Errores sanitizados con correlacion; respuestas privadas no-store.
- Overrides tipados solo desde la raiz de composicion para pruebas; main no
  recibe ningun bypass por variable de entorno, header o parametro HTTP.

## Verificacion ejecutada

| Comando / escenario | Resultado |
|---|---|
| npm run build | Correcto |
| npm run lint | Sin incidencias |
| npm test | 16 aprobadas, incluyendo clasificacion de fallos SQL |
| docker compose up -d --build --wait | Backend y PostgreSQL saludables |
| npm run test:integration via Compose | 17 aprobadas segun node:test, incluidos grupos padre |
| Identidad ausente/invalida/indisponible | 401/503 sin crear usuarios SQL |
| Me antes de preparar cuenta | 404, sin escrituras |
| Body con rol/UID, tipos no admitidos, JSON malformado y query selector | 400, sin escrituras |
| Bootstrap -> me -> bootstrap con JSON vacio | 200, mismo UUID, fecha y rol; solo cuatro campos de perfil |
| 12 bootstrap HTTP simultaneos | Una sola cuenta para la identidad sintetica |
| Roles teacher/admin existentes | Preservados al reintentar |
| Cuenta local inactiva | 403 en ambas rutas; sin reactivacion |
| Dos usuarios | Me devuelve la cuenta correspondiente; selector ajeno rechazado |
| CORS y salud | Preflight permitido, origen ajeno sin cabecera autorizante, salud publica |
| Conexion SQL a puerto local sin servidor | 503 en ambas rutas; liveness continua 200 |

La suite HTTP usa controladores, guard, casos de uso, repositorio y PostgreSQL
reales. Solo IdentityVerifier es un doble con identidades sinteticas. Un esquema
SQL temporal por ejecucion se elimina al finalizar. No se consultaron cuentas
Firebase ni se modificaron datos productivos. Las pruebas previas de migraciones,
50 aprovisionamientos y rollback tambien pasaron dentro de las 17 comprobaciones.

Los permisos localhost del entorno aislado requirieron ejecucion autorizada
de pruebas y Docker fuera del aislamiento. La API desplegada localmente conserva
el adaptador real Firebase; no usa el verificador de pruebas.

## Trazabilidad y limites

T05 y T06 completadas; V01 y V03 verificadas con dobles de identidad.
AC-01/02/04/05/06/07/08/14 cubiertos para el tramo HTTP/SQL correspondiente.
La prueba completa de AC-03 y V04 con token real firmado, revocacion real y
cuenta Firebase deshabilitada sigue pendiente del proyecto de pruebas.
No es validacion de 500 usuarios ni integracion Flutter. T07/T08/T09 y cierre
global de SDD-001 siguen pendientes. No hubo cambios de codigo Flutter.

Reproduccion: [backend/README.md](../../../backend/README.md).

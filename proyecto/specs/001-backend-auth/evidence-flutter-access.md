# Evidencia T08: acceso Flutter

Fecha: 2026-11-09. Base Git: 977d6ff mas cambios locales sin commit.
Entorno: Windows, Flutter del SDK local C:/flutter y dependencias del lockfile.

## Implementacion

AuthWrapper mantiene un stream estable y libera el proveedor de tokens al
destruirse. Sin URL prepara Firestore; con API_BASE_URL valida configuracion,
ejecuta bootstrap y despues prepara el perfil. No hay fallback tras error API.
Home solo se construye al terminar ambos pasos para la misma sesion.

ProfileAccessGate muestra carga, error seguro, reintento manual y cierre de
sesion explicito. Segundo 401 ofrece volver al login; 403/configuracion no
permiten reintento automatico ni acceso. 503/timeout no cierran la sesion.
Fallo Firestore permite reintentar sin mostrar detalles del proveedor.

UID y generacion identifican el gate. Se comprueba la sesion antes y despues
de cada paso. Los resultados de un gate destruido se descartan. La preparacion
de racha/ranking en Firestore usa el UID original, no el de otra cuenta activa.

## Verificacion

- flutter test --no-pub test/profile_access_test.dart: 12 aprobadas.
- flutter test --no-pub: 96 aprobadas, incluidas las 84 anteriores.
- flutter analyze --no-pub: sin incidencias.
- Casos nuevos: orden API/Firestore, modo legado, fallo API sin fallback,
  cambio durante API y durante perfil, carga/exito, 503 y timeout con reintento,
  sesion expirada/cuenta inactiva/configuracion invalida, resultado tardio de
  otro gate y errores sanitizados al preparar o cerrar sesion.
- T07 aporta pruebas de transporte para refresco 401 exactamente una vez.

AC-09/10/11/12 verificados mediante pruebas automatizadas con dobles y widgets.
No se ejecutaron login Firebase real, llamadas autenticadas Flutter/NestJS,
SDK Firestore real ni demostracion visual en plataformas. V04/V06 pendientes.
El limite de 15 segundos del perfil acota espera, no cancela escrituras del
SDK ya iniciadas. No se importan ni borran progreso, XP o cuentas existentes.

Siguiente tarea de implementacion: T09, contrato OpenAPI. La especificacion
SDD-001 no se considera completada mientras falten verificaciones obligatorias.

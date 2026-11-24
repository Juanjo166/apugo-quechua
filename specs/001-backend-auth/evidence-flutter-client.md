# Evidencia T07: cliente Flutter

Fecha: 2026-11-09. Base Git: 977d6ff mas cambios locales sin commit.
Entorno: Windows, SDK Flutter local C:/flutter, dependencias del lockfile actual.

## Alcance

Implementados BackendConfig, SessionTokenProvider, adaptador Firebase,
BackendApiClient, modelo tipado de cuenta, errores seguros y repositorio
inyectable. Sin cambios en pantallas ni nuevas dependencias.

AUTH-10/11 cubiertos en transporte/configuracion. AC-09/10/11/12 requieren
todavia la orquestacion visible de T08; no se declaran completos.

## Verificacion ejecutada

| Comando | Resultado |
|---|---|
| dart format lib/services/backend test/backend_client_test.dart test/firebase_session_token_provider_test.dart | Correcto |
| flutter test --no-pub test/backend_client_test.dart test/firebase_session_token_provider_test.dart | 19 aprobadas |
| flutter test --no-pub | 84 aprobadas |
| flutter analyze --no-pub | Sin incidencias tras corregir seis avisos de llaves |

Casos verificados: configuracion ausente/invalida, HTTPS y HTTP local,
metodos/rutas/cabeceras fijos, sin redirecciones, respuestas tipadas, 401 con
un solo refresco, segundo 401, 403/500/503, timeout y respuesta tardia sin
reintento, error de red, payload malformado y descarte al cambiar de sesion.
El adaptador Firebase se prueba tambien con salida/reentrada del mismo UID,
token pendiente de una cuenta anterior y errores del proveedor.

## Limites y siguiente paso

HTTP y FirebaseAuth/User se sustituyen por dobles. Estas pruebas no acreditan
tokens reales, conexion Flutter con SQL, despliegue, ejecucion visual en
Android/Web/Windows ni carga de 500 usuarios.

T07 queda completo. V05 y V07 tienen evidencia parcial; T08 conectara bootstrap
con el perfil Firestore, estados de carga/error y reintento manual. V04 y V06
siguen pendientes. Firestore conserva el progreso y Firebase Auth las sesiones.

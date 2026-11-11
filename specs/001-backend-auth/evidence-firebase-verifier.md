# Evidencia T04: verificador Firebase y guard

Fecha: 2026-11-09. Base Git 977d6ff mas cambios locales sin commit.
Node 24.19.0, NestJS 12.4.0, Firebase Admin 14.5.0.

## Alcance comprobado

- Contrato IdentityVerifier independiente de SDK/NestJS.
- Adaptador Admin invoca verifyIdToken(token, true), proyecta solo UID y no roles.
- Guard HTTP exige una sola cabecera Bearer. Tokens ausentes, esquema incorrecto,
  formato incorrecto y cabeceras duplicadas se rechazan antes de autorizar.
- Expiracion, revocacion y cuenta deshabilitada simuladas devuelven fallo de
  token; red, permisos Admin, errores inesperados y timeout se tratan como 503.
- SDK Admin real rechaza fixtures sin firma valida por formato, algoritmo,
  audiencia y emisor antes de hacer llamadas externas. No se simula su parser.
- Admin 14 tambien envuelve fallos al obtener certificados como argument-error;
  se clasifican conservadoramente como indisponibilidad. Solo mensajes conocidos
  de validacion convierten argument-error en token invalido.
- Timeout y cupos pendientes se probaron con promesas controladas. Las llamadas
  vencidas conservan su cupo hasta que el SDK termina; otras se rechazan al saturar.
- Error HTTP con no-store y requestId; sin mensajes privados de excepciones.

El controlador /probe de la prueba HTTP solo pertenece a test/auth-guard.test.ts;
no esta registrado ni publicado por la aplicacion real.

## Evidencia automatizada

`npm run build` y `npm run lint`: correctos.
`npm test`: 15 pruebas aprobadas (casos de uso, configuracion, guard HTTP,
verificador y salud). La prueba HTTP requirio permisos localhost fuera del
aislamiento. No utilizo cuentas ni datos productivos.

Instalacion omite dependencias opcionales de Firestore y Storage de Admin:
99 paquetes opcionales excluidos. npm informo 0 vulnerabilidades en los paquetes
instalados. Una auditoria incluyendo opcionales no utilizados puede seguir
informando avisos de glob/rimraf de esa rama. No se uso audit fix --force.

## Pendiente V04

No hay evidencia de token valido firmado por Firebase ni de revocacion real o
deshabilitacion de cuentas reales. Esas pruebas requieren proyecto de prueba y
credenciales Admin externas; no se buscaron archivos privados ni se modifico
el proyecto productivo. Los fixtures del adaptador son pruebas de contrato,
no evidencia criptografica completa.

T04 queda implementada; V04 y SDD-001 completa siguen pendientes. Las rutas
bootstrap/me pertenecen a T05. No hubo cambios Flutter en esta etapa.

Preparacion de credenciales y overlay Docker: [backend/README.md](../../../backend/README.md).

Verificacion Docker posterior: imagen construida, API y PostgreSQL saludables;
suite SQL de 8 pruebas aprobada nuevamente con Firebase Admin instalado.
El overlay de credenciales se proporciona como configuracion; no se monto
ningun archivo Admin real ni se ejecutaron solicitudes autenticadas productivas.

Referencias del contrato Admin:
[verificar ID tokens](https://firebase.google.com/docs/auth/admin/verify-id-tokens)
y [verifyIdToken con checkRevoked](https://firebase.google.com/docs/reference/admin/node/firebase-admin.auth.baseauth.md).

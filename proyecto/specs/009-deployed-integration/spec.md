# SDD-009: Integracion desplegada de lecciones y ranking

Estado: completada y desplegada (Sprint 3).
Depende de [SDD-004](../004-lesson-completion/spec.md) y
[SDD-005](../005-shared-xp-ranking/spec.md).

## Objetivo y alcance

Publicar ApuGO en una URL publica con la app Flutter Web conectada al backend
NestJS y a PostgreSQL gestionado. Las lecciones del curso registran su XP en
PostgreSQL y el ranking se lee desde el servidor.

El responsable autorizo guardar XP de lecciones y ranking en PostgreSQL. No se
migran datos reales de Firestore: PostgreSQL empieza en cero. Corazones, racha
visible, logros, XP de practicas y dialogos siguen en Firestore.

## Requisitos y aceptacion

| ID | Requisito y resultado verificable |
|---|---|
| DEP-01 | La app califica cada pregunta y envia al servidor solo `correctFirstTry`. El servidor lo acota a las 8 preguntas publicadas de la leccion (`apugo-lessons-v1`) y calcula `20` puntos por acierto a la primera y `10` por los demas. Valores fuera de rango dan `400`. |
| DEP-02 | Conserva idempotencia de SDD-004: reenvio identico devuelve el mismo recibo; otro resultado tras confirmar da `409`; intento ajeno da `404`. Repetir una leccion aplica XP reducido sin otra corona. |
| DEP-03 | La primera leccion o el alias del ranking inscriben la cuenta con saldo cero en la semana actual de Lima. Cuentas inactivas reciben `403`. |
| DEP-04 | `POST /api/v1/leaderboard/profile` guarda un alias normalizado (1..40 caracteres) derivado del correo en la app. El ranking nunca expone UID, correo ni ID interno. |
| DEP-05 | Si el servidor falla, la leccion se guarda igual en Firestore y la app avisa que el ranking no se actualizo. Nunca se bloquea el estudio. |
| DEP-06 | En produccion: credenciales Firebase por cuenta de servicio, TLS verificado con la CA de Supabase, CORS solo para `apugo-quechua.vercel.app`, RLS activo en todas las tablas (migracion 010). |
| DEP-07 | La API publicada sostiene 2000 usuarios virtuales en el catalogo con p95 <= 2 s y menos de 1 % de respuestas invalidas por meseta. |

## Riesgo aceptado

El servidor confia en el numero de aciertos que informa la app (acotado a 8 por
leccion). Un cliente modificado podria informar 8 aciertos y obtener 160 XP por
leccion, igual que un estudiante perfecto. Se acepta para esta entrega porque el
contenido de las preguntas vive en Flutter; mover la calificacion al servidor
requiere publicar las respuestas en PostgreSQL (SDD-004 ya tiene `AnswerKeyGrader`).

## Fuera de alcance

Migracion de usuarios Firestore, XP de practicas y dialogos en PostgreSQL,
Redis, dominio propio, Android publicado en tienda.

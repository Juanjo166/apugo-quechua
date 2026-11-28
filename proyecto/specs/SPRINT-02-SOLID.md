# Sprint 2: principios SOLID y patrones de diseno

Rubrica, actividad 6. Cada principio se ilustra con codigo real del backend
NestJS (`backend/src`). Se citan tambien los puntos donde el principio no se
aplica del todo: es una lectura del estado actual, no una certificacion.

## Estructura que soporta los principios

Cada modulo de negocio separa cuatro capas (Clean Architecture):

```
modules/<modulo>/
  domain/          reglas puras, sin NestJS, SQL ni HTTP
  application/     casos de uso y puertos (interfaces)
  infrastructure/  adaptadores: PostgreSQL, Firebase Admin
  presentation/    controladores HTTP y guards
```

La prueba Jest `test/jest/domain-boundary.test.mjs` falla si un archivo de
`domain/` importa algo fuera del dominio, asi la regla de dependencias no
depende solo de la disciplina del equipo. **Alcance:** esta prueba y el
ensayo `reward-rule-rehearsal.manual.mjs` existen en la copia local
(evidencia EQ-05), no en la version fija `a1468c6`; no atribuirlos a su CI.

## Principios

| Principio | Donde se ve | Explicacion |
|---|---|---|
| **S** — Responsabilidad unica | `identity/application/accounts.ts` (`BootstrapAccount`, `GetCurrentAccount`); `identity/infrastructure/postgres-account.repository.ts`; `identity/presentation/accounts.controller.ts` | El caso de uso decide si la cuenta esta activa; el repositorio solo sabe SQL; el controlador solo traduce HTTP y no contiene reglas. Cambiar el SQL no toca la regla y viceversa. |
| **O** — Abierto/cerrado | `rewards/domain/activity-reward-policy.ts` (`practicePoints`, `practiceScore`, `practiceReward`) | Los puntajes por modo de practica son una tabla de datos. El ensayo EQ-05 (`test/reward-rule-rehearsal.manual.mjs`) cambio el valor de un acierto de 15 a 18 sin tocar controladores ni persistencia. |
| **L** — Sustitucion de Liskov | `identity/application/ports/identity-verifier.ts` con dos implementaciones: `FirebaseIdentityVerifier` y `ManagedFirebaseIdentityVerifier` (`identity/infrastructure/firebase-identity-verifier.ts`) | `FirebaseAuthGuard` funciona igual con cualquiera. Las pruebas sustituyen el verificador por identidades simuladas (`AppOverrides.verifier` en `app.module.ts`) sin cambiar el guard. |
| **I** — Segregacion de interfaces | `AccountRepository` (2 metodos), `IdentityVerifier` (1 metodo), `LessonCatalogRepository` (`catalog/application/lesson-catalog.ts`) | Interfaces pequenas por necesidad. El guard depende solo de `verify(token)`; el caso de uso de cuentas no ve nada de catalogo ni de Firebase. |
| **D** — Inversion de dependencias | `app.module.ts`: tokens `ACCOUNT_REPOSITORY`, `IDENTITY_VERIFIER`, `LESSON_CATALOG_REPOSITORY`, `LESSON_PROGRESS_REPOSITORY` | Los casos de uso reciben interfaces por constructor y NestJS inyecta la implementacion concreta. `FirebaseAuthGuard` usa `@Inject(IDENTITY_VERIFIER)`, no una clase de Firebase. |

## Patrones de diseno usados

| Patron | Donde | Para que |
|---|---|---|
| **Repository** | `PostgresAccountRepository`, `PostgresLessonCatalogRepository`, `PostgresLessonProgressRepository` | Aislar SQL detras de una interfaz del dominio. |
| **Ports & Adapters (hexagonal)** | `application/ports/` + `infrastructure/` en `identity` | Firebase y PostgreSQL son adaptadores reemplazables. |
| **Dependency Injection** | Proveedores con `useFactory` en `app.module.ts` | Componer el sistema en un solo lugar; permite sustituir piezas en pruebas. |
| **Use Case / Command** | `BootstrapAccount.execute`, `GetCurrentAccount.execute`, `GetLessonCatalog` | Una operacion de negocio por clase, con una sola entrada. |
| **Guard (cadena de responsabilidad de NestJS)** | `FirebaseAuthGuard` | Autenticar antes de llegar al controlador. |
| **Exception Filter** | `infrastructure/api-error.filter.ts` | Traducir errores de dominio a codigos HTTP sin filtrar detalles internos. |
| **Unit of Work / transaccion** | `teaching-pilot/infrastructure/teaching-transactions.ts` (`run`) | Verificar rol y ejecutar la operacion en una sola transaccion con rollback. |

En Flutter: **Singleton** en servicios (`FirestoreService()`, `AudioService()`)
y **Adapter** en `lib/services/backend/` (`SessionTokenProvider` abstrae
Firebase Auth para el cliente HTTP).

## Donde no se cumple del todo (y por que)

- **OCP en `ApiErrorFilter`**: es una cadena de `instanceof`. Agregar un
  modulo con errores propios obliga a editar este archivo. Alternativa
  futura: que cada error de dominio declare su codigo HTTP.
- **DIP en el modulo docente** (`teaching-pilot`): los controladores
  dependen de clases concretas (`PostgresAdministration`,
  `PostgresContent`, `PostgresEvaluations`) sin interfaz de puerto. Las
  reglas puras si estan aisladas en `application/` y se prueban con Jest
  (`test/jest/teaching.test.mjs`), pero la persistencia no es sustituible
  sin PostgreSQL. Se priorizo entregar el piloto; extraer puertos es
  trabajo del Sprint 3.
- **Flutter**: no hay capa de dominio separada; el estado vive en
  `setState` y servicios singleton. La arquitectura limpia aplica al
  backend, no al cliente.

## Como mostrarlo en la exposicion (2 min)

1. Abrir `identity/` y senalar las cuatro carpetas.
2. Mostrar `accounts.ts` (caso de uso) y `account.repository.ts` (puerto):
   la regla no importa PostgreSQL.
3. Mostrar en `app.module.ts` donde se inyecta la implementacion.
4. Abrir el artefacto de cobertura del CI (version fija). Si se muestra
   `domain-boundary.test.mjs`, aclarar que es evidencia local posterior.
5. Mencionar las dos excepciones de arriba antes de que las pregunten.

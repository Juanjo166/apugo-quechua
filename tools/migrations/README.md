# Migraciones de Firestore

Scripts administrativos que se ejecutan **fuera de la app**, contra el proyecto
`apugo-a6a3e`. No forman parte del bundle de Flutter.

## Requisitos

```bash
cd tools/migrations
npm install
```

Necesitas una clave de cuenta de servicio con permiso de escritura en Firestore
(Consola de Firebase → Configuración del proyecto → Cuentas de servicio →
Generar nueva clave privada).

```bash
export GOOGLE_APPLICATION_CREDENTIALS=/ruta/a/serviceAccountKey.json
```

> La clave da acceso total al proyecto y **no debe subirse al repositorio**.
> `.gitignore` ya ignora `serviceAccountKey.json` y `*-firebase-adminsdk-*.json`.

## `fix-perfect-lessons.js`

Repara el daño del bug de "lección perfecta", que marcaba como perfecta
**toda** lección completada.

```bash
node fix-perfect-lessons.js          # dry-run: solo informa
node fix-perfect-lessons.js --apply  # escribe los cambios
```

Siempre conviene ejecutar primero el dry-run y revisar el listado.

La lógica de decisión está aislada en `plan-perfect-lessons.js` (función pura, sin
firebase-admin) y cubierta por tests que no necesitan credenciales ni `npm install`:

```bash
node --test plan-perfect-lessons.test.js
```

### Cómo reconstruye el dato

La puntuación es 20 por acierto a la primera y 10 por acierto en reintento, así
que el máximo (`20 × nº de preguntas`) solo se alcanza sin ningún fallo. Como
`bestScore` guarda el máximo histórico de cada lección, sirve de detector exacto
de "esta lección se superó alguna vez sin errores".

Acciones:

1. `perfectLessons` = nº de lecciones con `bestScore >= 20 × N`.
2. Backfill de `lessonsProgress.<n>.isPerfect` (campo introducido con el fix).
3. Si `perfect_3` estaba desbloqueado sin merecerlo, lo revoca y resta sus 75 XP
   de bonus, para que al volver a ganarlo no se pague dos veces.

### Limitación

**No revierte el XP obtenido repitiendo lecciones o diálogos.** No se guardó la
puntuación de cada repetición (solo `timesCompleted`), así que ese importe no es
reconstruible. El farmeo queda cortado de aquí en adelante por
`FirestoreService.repeatXpMultiplier`, pero el XP ya acumulado se conserva.

## `fix-missed-questions.js`

Reindexa `missedQuestions` con una clave estable. Las claves antiguas se
construían con `String.hashCode`, y Dart no garantiza que ese valor sea igual
entre plataformas: la VM y dart2js devuelven números distintos para el mismo
texto. Como web y móvil escriben el **mismo** documento `users/{uid}`, la misma
pregunta acababa guardada dos veces.

```bash
node fix-missed-questions.js          # dry-run: solo informa
node fix-missed-questions.js --apply  # escribe los cambios
```

### Qué corrige

- El contador de preguntas falladas salía inflado.
- La práctica de errores (lección 98) repetía la misma pregunta.
- Acertarla en una plataforma no la borraba en la otra.

Cada entrada se reescribe bajo `<lección>_<FNV-1a en 8 hex>`. Si dos claves
viejas colapsan en el mismo id nuevo —el duplicado web/móvil— se fusionan:
`timesWrong` se suma y se conserva el `missedAt` más reciente, que es el que
ordena la práctica de errores.

### Qué deja intacto

Una entrada sin texto de pregunta o sin número de lección no es reconstruible, y
se deja exactamente como está: es un fallo real del usuario y perderlo sería peor
que conservar la clave vieja, que la app maneja igual de bien
(`getMissedQuestions` devuelve la clave tal cual). El script las cuenta aparte en
el resumen.

### Dart y JS no pueden divergir

`stableQuestionId()` está implementada dos veces —en
`FirestoreService.stableQuestionId()` y en `plan-missed-questions.js`— y ambas
comparten la misma tabla de casos esperados. Si divergen, la migración deja las
preguntas bajo claves que la app no vuelve a generar y el duplicado reaparece:

```bash
node --test plan-missed-questions.test.js                     # aquí
cd ../.. && flutter test test/missed_question_id_test.dart    # en Dart
```

Corre la migración **después** de publicar la app nueva. Un usuario que siga con
la versión antigua volvería a escribir claves inestables sobre lo ya reindexado.

## `backfill-leaderboard.js`

Puebla la colección `leaderboard` a partir de `users`. Es obligatorio al
introducir las reglas de seguridad: el ranking pasa a leer de esa colección, y
sin backfill sale vacío hasta que cada usuario vuelva a jugar.

```bash
node backfill-leaderboard.js          # dry-run
node backfill-leaderboard.js --apply  # escribe
```

La proyección (`plan-leaderboard.js`) debe producir exactamente los mismos
campos que `FirestoreService.syncLeaderboardEntry()` en Dart y pasar la
validación `isValidLeaderboardEntry()` de `firestore.rules`. Los tests de ambos
lados comparten la misma tabla de casos de clave de semana:

```bash
node --test plan-leaderboard.test.js          # aquí
cd ../.. && flutter test test/leaderboard_projection_test.dart   # en Dart
```

### Orden de despliegue

El orden importa. Las tres cosas van juntas:

1. **Ejecutar `backfill-leaderboard.js --apply`.** Usa el Admin SDK, que ignora
   las reglas, así que puede correrse con las reglas antiguas todavía activas y
   sin que la app en producción se entere.
2. **Publicar las reglas** — `firebase deploy --only firestore:rules,firestore:indexes`.
3. **Publicar la app nueva.**

Las reglas van **antes** que la app. Las reglas anteriores solo contemplaban
`/users/{userId}`, y Firestore deniega por defecto lo que no se permite de
forma explícita: con ellas activas, la app nueva no podría ni leer ni escribir
`leaderboard/`, así que el ranking saldría vacío y `syncLeaderboardEntry()`
fallaría en silencio.

El precio es una ventana entre los pasos 2 y 3 en la que la app antigua pierde
el ranking, porque lee `users` en bloque. El resto de la app no se ve afectado:
cada usuario sigue leyendo su propio documento. Haz los dos pasos seguidos.

Guarda una copia de las reglas activas antes del paso 2: `firebase deploy` las
sobrescribe y volver atrás requiere pegarlas de nuevo en la consola.

### `question_counts.json`

Mapa `lección → nº de preguntas`, leído por el script. Se regenera desde la
fuente de verdad en Dart para que no se desincronice con el contenido:

```bash
cd ../..
dart run tools/dump_question_counts.dart > tools/migrations/question_counts.json
```

Regenéralo si añades o quitas preguntas de alguna lección, **antes** de correr la
migración.

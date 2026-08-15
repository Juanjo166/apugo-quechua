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

1. **Publicar la app nueva** — escribe y lee `leaderboard`.
2. **Ejecutar `backfill-leaderboard.js --apply`.**
3. **Publicar las reglas** — `firebase deploy --only firestore:rules,firestore:indexes`.

Invertir 2 y 3 deja el ranking vacío. Adelantar el 3 rompe el ranking de las
versiones de la app todavía instaladas, que siguen leyendo `users`.

### `question_counts.json`

Mapa `lección → nº de preguntas`, leído por el script. Se regenera desde la
fuente de verdad en Dart para que no se desincronice con el contenido:

```bash
cd ../..
dart run tools/dump_question_counts.dart > tools/migrations/question_counts.json
```

Regenéralo si añades o quitas preguntas de alguna lección, **antes** de correr la
migración.

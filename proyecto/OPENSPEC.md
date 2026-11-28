# OPENSPEC — ApuGO

> Fuente de verdad del proyecto. Describe **qué es** el sistema, **cómo se
> comporta** y **bajo qué reglas** se modifica. Ante una discrepancia entre este
> documento y el código, gana el código: corrige el documento en el mismo PR.
>
> Documentos relacionados: `CLAUDE.md` (guía operativa para asistentes de IA),
> `tools/migrations/README.md` (migraciones de datos y orden de despliegue).
>
> Última revisión: 2026-08-15

---

## 1. Visión

**ApuGO** es una aplicación de aprendizaje de **quechua** para hispanohablantes,
con la mecánica de gamificación de Duolingo: lecciones cortas, rachas diarias,
corazones, XP, logros y ranking social.

**Para quién:** hispanohablantes de Perú, Bolivia y Ecuador —y de la diáspora—
que quieren aprender quechua sin material formal. La interfaz está íntegramente
en español y enseña quechua; nunca al revés.

**Qué la diferencia:** el quechua carece de soporte en los motores de voz
comerciales. ApuGO lo resuelve con un sistema de **respelling fonético**: el
texto quechua se transforma a una aproximación escrita en español y se
sintetiza con una voz española (preferentemente `es-PE`).

**Principios de producto**

| Principio | Implicación práctica |
|---|---|
| Progresar enseña; repetir refuerza | Repetir contenido da XP, pero siempre menos que avanzar |
| El error es parte del método | Fallar re-encola la pregunta hasta acertarla; nada bloquea terminar |
| La racha no se castiga | Toda sesión jugada mantiene la racha, aunque no otorgue XP |
| Los datos del usuario son privados | El ranking solo expone nombre y cifras agregadas |

**Estado:** en producción, desplegado como web app en Vercel. Los targets
Android/iOS/desktop compilan pero no se distribuyen.

---

## 2. Funcionalidades actuales

### 2.1 Curso

- **30 lecciones**, cada una con **8 preguntas**, agrupadas en 4 unidades:

  | Unidad | Lecciones | Nivel |
  |---|---|---|
  | 1 | 1–12 | Básico |
  | 2 | 13–20 | Intermedio |
  | 3 | 21–28 | Avanzado |
  | 4 | 29–30 | Conversacional |

- **Desbloqueo lineal:** la lección 1 siempre está abierta; la lección *n*
  requiere la *n−1* completada (`UserProgress.isLessonUnlocked`).
- **Cuatro tipos de pregunta**, discriminados por la clave `type`:

  | `type` | Mecánica | Claves relevantes |
  |---|---|---|
  | `multiple` | Elegir entre opciones | `options`, `correct` |
  | `match` | Traducir quechua → español | `options`, `correct` |
  | `sentence` | Ordenar palabras | `words` (o `options` como fallback), `correct` |
  | `fill` | Completar hueco | `options`, `correct`, `hint` |

- Las opciones se **barajan en cada llamada** a `getQuestions`; el orden no es
  estable entre invocaciones.

### 2.2 Motor de lección

- **Puntuación:** 20 por acierto a la primera, 10 por acierto en reintento.
- **Reintentos:** un fallo pierde un corazón, guarda la pregunta en
  `missedQuestions` y **re-encola la pregunta al final**. En consecuencia, la
  lección solo puede terminar tras un acierto.
- **Lección perfecta:** `isPerfect = !hasMistake`, un flag que se marca al
  primer fallo y no se limpia.

  > **Invariante crítico.** No deducir la perfección comparando aciertos contra
  > el total: por el re-encolado, esa igualdad se cumple *siempre* al terminar.
  > Este fue un bug real que marcaba como perfecta toda lección completada.

- **Precisión mostrada:** aciertos a la primera / total (`_firstTryCorrectCount`).
- Quedarse sin corazones **no interrumpe** la lección en curso; el bloqueo se
  aplica al intentar abrir una lección nueva (`LearnScreen._openLesson`).

### 2.3 Economía

| Recurso | Regla |
|---|---|
| **Corazones** | Máximo 5. Se pierde 1 por fallo. Regenera 1 cada 30 min; `lastHeartLostAt` guarda el inicio del ciclo pendiente y avanza al conceder corazones |
| **XP primera vez** | Íntegro |
| **XP repetición** | `repeatXpMultiplier = 0.33`, mínimo 1 si se ganó algo |
| **XP de práctica** | Tope de `dailyPracticeXpCap = 200` por día natural |
| **Coronas** | +1 por lección superada **por primera vez** |
| **Lecciones perfectas** | +1 la primera vez que una lección concreta se supera sin fallos |
| **Racha** | Mismo día mantiene; día consecutivo +1; hueco mayor reinicia a 1 |

El tope de práctica existe porque los modos de práctica no tienen "primera vez"
—son sesiones aleatorias— y una sesión de repaso puede rendir hasta 225 XP,
más que una lección nueva (160 máx.).

Las operaciones que suman XP se ejecutan en transacciones de Firestore. El XP
semanal, el tope diario de práctica y los logros se recalculan con el documento
más reciente si hay escrituras simultáneas. Las pantallas de finalización
muestran el XP que devuelve la transacción, no el puntaje bruto de la sesión.

### 2.4 Modos de práctica

Usan **números de lección reservados**, que no son lecciones reales:

| ID | Modo | Puntuación | Fuente de preguntas |
|---|---|---|---|
| 98 | Repaso de errores | 20/acierto | `missedQuestions` del usuario |
| 99 | Repaso general | 15/acierto | 15 preguntas aleatorias de todo el curso |
| 100 | Contrarreloj (60 s) | 10/acierto | Aleatorias de todo el curso |

`LessonData.getQuestions(n)` devuelve 15 preguntas aleatorias para cualquier
`n >= 99`. Las prácticas **no consumen corazones** ni alteran el progreso del
curso.

### 2.5 Diálogos

8 conversaciones ramificadas con pasos de tipo `narration`, `npc_speaks` y
`user_choice`. El XP se otorga proporcional a los aciertos sobre el `xpReward`
del diálogo, y se reduce al repetir uno ya completado
(`UserProgress.completedDialogues`).

### 2.6 Progreso, logros y ranking

- **14 logros** en `AchievementsList.all`, de siete tipos: `firstLesson`,
  `lessons`, `streak`, `xp`, `perfectScore`, `practice`, `firstWeek`. Cada uno
  otorga XP de bonus al desbloquearse. Se reevalúan al terminar lecciones,
  prácticas y al abrir el perfil.
- **Ranking** en dos pestañas: semanal (top 10) y global (top 50). Ordena y
  limita **en servidor**.
- **Perfil:** nivel calculado por tramos de XP, estadísticas, rejilla de logros
  y ajustes (sonido, tema).

### 2.7 Tutor IA

Chatbot que resuelve dudas sobre el curso, accesible desde un botón flotante en
`HomeScreen` y abierto a pantalla completa por encima de ella.

**Motor:** Groq (`llama-3.3-70b-versatile`, formato compatible con OpenAI) a
través de un **proxy serverless en Vercel** (`api/chatbot.js`), que existe para
que la clave de API nunca llegue al cliente.

**Contrato de la API**

```
POST /api/chatbot
  { message: string, history: [{role, content}], context: {...} }
→ 200 { reply: string }
→ err { error: string, code: string }     error ya redactado en español
```

| `code` | HTTP | Cuándo |
|---|---|---|
| `bad_request` / `message_too_long` | 400 | Mensaje vacío o > 500 caracteres |
| `forbidden_origin` | 403 | `Origin` presente y no permitido |
| `rate_limited` | 429 | Límite por IP, o Groq devuelve 429 |
| `config_error` | 500 | Falta `GROQ_API_KEY` |
| `auth_error` | 502 | Groq rechaza la clave (401/403) |
| `model_error` | 502 | El modelo ya no existe (404 o retirado) |
| `upstream_error` / `empty_reply` | 502 | Groq falla o responde vacío |
| `timeout` | 504 | Groq tarda más de 20 s |

> **Groq retira modelos con regularidad.** `llama-3.3-70b-versatile` quedó fuera
> de servicio el 2026-08-16 y tumbó el tutor sin que cambiara nada del código.
> Por eso el modelo se sustituye desde la variable `GROQ_MODEL` en Vercel, sin
> desplegar. Si el chat responde "El modelo del tutor ya no está disponible",
> consulta https://console.groq.com/docs/deprecations y actualiza esa variable.

**Comportamiento del tutor:** responde solo en español, sobre quechua, cultura
andina y uso de ApuGO. Ante otros temas, redirige. **No resuelve ejercicios**:
si le piden la respuesta, explica la regla y da un ejemplo distinto; sí explica
el significado de una palabra concreta, porque eso es aprender.

**Contexto enviado:** lección actual, unidad, vocabulario de esa lección, nivel,
XP, lecciones completadas y racha. **Nunca email ni uid.** La lección de
referencia es la siguiente desbloqueada (`ChatbotContext.nextLessonFor`), ya que
el FAB vive en `HomeScreen` y no es visible durante una lección.

**Historial:** en memoria de `ChatbotService`, muere con la sesión. No se
persiste en Firestore.

**Reparto testeable**

| Parte | Dónde | Test |
|---|---|---|
| Vocabulario, lección objetivo, contexto | `ChatbotContext` (Dart puro) | `test/chatbot_context_test.dart` |
| System prompt | `api/_prompt.js` | `api/_prompt.test.js` |
| Origen permitido (CORS) | `api/_cors.js` | `api/_cors.test.js` |
| Llamada HTTP | `ChatbotService` | Sin test, como el resto de servicios |

**Orígenes permitidos:** se acepta el **mismo origen** comparando contra la
cabecera `Host`, más `PUBLIC_ORIGIN`, `VERCEL_URL`, `VERCEL_BRANCH_URL` y
localhost en cualquier puerto. Comparar solo contra `PUBLIC_ORIGIN` devuelve
403 en **todos los previews de Vercel**, porque cada deployment recibe un host
propio; hay un test de regresión para esto.

**Configuración del endpoint:** en producción web se usa la ruta relativa
`/api/chatbot`. En móvil y escritorio se usa por defecto
`https://apugo-quechua.vercel.app/api/chatbot`. La variable de compilación
`CHATBOT_API_BASE` reemplaza ese dominio cuando se necesita otro entorno;
para `flutter run -d chrome` local se debe pasar
`--dart-define=CHATBOT_API_BASE=https://tu-dominio.vercel.app`, porque el
servidor local de Flutter no ejecuta la función de Vercel.

**Variables de entorno en Vercel:** `GROQ_API_KEY` (obligatoria),
`PUBLIC_ORIGIN` (CORS), `GROQ_MODEL` (opcional; Groq deprecia identificadores
cada cierto tiempo).

---

## 3. Arquitectura

### Evolucion mediante SDD (2026-11-09)

La arquitectura de esta seccion describe el MVP. La migracion acordada hacia
Flutter + Firebase Auth + NestJS + PostgreSQL + Redis se especifica en
[`specs/README.md`](specs/README.md). Su primera entrega es
[`SDD-001: backend inicial y autenticacion`](specs/001-backend-auth/spec.md),
con [cierre tecnico en el alcance acordado](specs/001-backend-auth/closure.md):
backend NestJS y PostgreSQL locales con salud verificada;
tabla app_users, migraciones y repositorio de cuentas verificados;
adaptador Firebase Admin y guard Bearer implementados y probados localmente;
rutas privadas bootstrap/me implementadas y verificadas con HTTP/SQL reales e
identidad simulada; cliente Flutter y proveedor de token implementados y probados
con dobles. AuthWrapper conecta bootstrap y perfil Firestore con carga,
reintento y descarte de resultados de otra sesion. El recorrido integrado ya
paso en Web y Android con Firebase emulado y con el proyecto real de pruebas
apugo-pruebas. La prueba de token expirado paso. Por alcance se omitio la
ejecucion con un token real de otro proyecto (V04); no se modifico la validacion.
Windows nativo queda fuera de la entrega. Contrato OpenAPI
versionado y publicado localmente en GET /openapi.json, con pruebas automatizadas.
Los contratos futuros de `specs/` definen el comportamiento a construir;
la base local no sustituye Firestore. Firebase Auth conserva las cuentas existentes.
La base ejecutable y sus comandos estan en [`backend/README.md`](backend/README.md).

### Catalogo de lecciones (SDD-002)

[SDD-002](specs/002-lesson-catalog/spec.md) agrega una lectura publica en
GET /api/v1/catalog/lessons, con 30 metadatos de PostgreSQL y sin datos de
usuarios. Aprender usa su copia empaquetada por defecto. Con CATALOG_SOURCE=api
y API_BASE_URL valida consume NestJS; si falla, permite reintentar o elegir
visiblemente el catalogo local. IDs, preguntas y guardado de progreso no cambian.
El recorrido y el respaldo se verificaron en Chrome y Android con Firebase
emulado. No se ha desplegado ni medido la carga.

### 3.1 Estructura

```
api/                        FUNCIONES SERVERLESS (Vercel, sin dependencias npm)
  chatbot.js                proxy hacia Groq; guarda la API key
  _prompt.js                system prompt del tutor (los "_" no se publican)
  _cors.js                  decision de origen permitido
  _prompt.test.js           node --test
  _cors.test.js             node --test
lib/
  main.dart                 arranque: Firebase, servicios de audio, tema
  firebase_options.dart     generado por FlutterFire — no editar a mano
  core/
    theme/app_theme.dart    AppColors + extensión ThemeColors sobre BuildContext
    utils/responsive_utils.dart  breakpoints, WebLayout, sidebar, panel derecho
  data/                     CONTENIDO ESTÁTICO EN CÓDIGO
    lesson_data.dart        30 lecciones (switch de ~2000 líneas)
    dialogue_data.dart      8 diálogos
    pronunciation_data.dart respelling fonético quechua → español
  models/
    user_progress.dart      UserProgress + LessonProgress (serialización Firestore)
    achievement.dart        Achievement, AchievementType, AchievementsList
    chat_message.dart       mensaje del tutor
    chatbot_context.dart    PURO: arma el contexto del tutor
  services/                 SINGLETONES
    firestore_service.dart  toda la persistencia y las reglas de negocio
    audio_service.dart      efectos de sonido
    pronunciation_service.dart  TTS
    theme_service.dart      ChangeNotifier del ThemeMode
    chatbot_service.dart    HTTP contra /api/chatbot + historial en memoria
  screens/                  auth, home, learn, lesson, practice, dialogue,
                            leaderboard, profile, chatbot
  widgets/                  botones 3D, animaciones, estados de carga, avisos
tools/
  dump_question_counts.dart genera question_counts.json desde LessonData
  migrations/               scripts Node de migración de datos + sus tests
  rules-tests/              tests de firestore.rules contra el emulador
firestore.rules             reglas de seguridad
firestore.indexes.json      índice compuesto del ranking semanal
```

### 3.2 Gestión de estado

**No hay librería de estado.** El patrón es:

- `setState` para estado local de pantalla.
- `StreamBuilder` sobre streams de Firestore para datos remotos.
- Singletones alcanzados por construcción directa: `FirestoreService()` devuelve
  siempre la misma instancia.
- Un único global: `themeService` en `main.dart`, envuelto en `ListenableBuilder`.

> **Regla:** los streams y futures se crean **una sola vez en `initState`**,
> nunca dentro de `build()`. Construirlos en `build` abre un listener nuevo por
> cada reconstrucción.

### 3.3 Flujo de arranque

```
main() → Firebase.initializeApp
       → AudioService.init + PronunciationService.init  (en try/catch: web puede fallar)
       → ApuGoApp → AuthWrapper
                     ├─ sin sesión  → LoginScreen
                     └─ con sesión  → createUserProfile → HomeScreen
```

`HomeScreen` es un `PageView` de 4 pestañas (Aprender / Practicar / Ranking /
Perfil). Por debajo de 768 px usa barra inferior; por encima, `WebLayout` con
sidebar y panel derecho.

### 3.4 Modelo de datos en Firestore

**`users/{uid}` — privado, solo su dueño.**

| Campo | Tipo | Notas |
|---|---|---|
| `email` | string | |
| `totalXp` | int | `FieldValue.increment` |
| `weeklyXp`, `weeklyXpWeek` | int, string | reinicio perezoso comparando la clave de semana |
| `practiceXpToday`, `practiceXpDay` | int, string | mismo patrón, por día |
| `streak`, `lastActivityAt` | int, timestamp | |
| `hearts`, `lastHeartLostAt` | int, timestamp | |
| `crowns`, `perfectLessons`, `practiceCompleted` | int | |
| `league` | string | **presente pero sin usar**: siempre `'Bronce'` |
| `lessonsProgress.<n>` | mapa | `isCompleted`, `bestScore`, `timesCompleted`, `progressPercent`, `lastCompletedAt`, `isPerfect` |
| `unlockedAchievements.<id>` | timestamp | |
| `completedDialogues.<id>` | timestamp | |
| `missedQuestions.<key>` | mapa | clave `<lección>_<FNV-1a de 8 hex>`, vía `FirestoreService.stableQuestionId()` |

**`leaderboard/{uid}` — proyección pública.**

`displayName`, `totalXp`, `weeklyXp`, `weeklyXpWeek`, `streak`, `crowns`,
`updatedAt`. Nada más: las reglas rechazan cualquier clave adicional.

> **Por qué existe:** Firestore no sabe restringir campos en una lectura. Si el
> ranking leyera `users`, cualquier usuario autenticado vería el email, el
> progreso y las preguntas falladas de todos. La proyección la mantiene
> `FirestoreService.syncLeaderboardEntry()`, invocada tras cada cambio de XP,
> racha o coronas.

Todas las escrituras anidadas usan **rutas con punto**
(`lessonsProgress.3.isPerfect`) para no pisar claves hermanas.

> **Invariante:** la clave de `missedQuestions` debe ser idéntica en todas las
> plataformas. Web y móvil escriben el mismo documento, así que un id que
> dependa de la plataforma guarda la misma pregunta dos veces: infla el
> contador, repite la pregunta en la práctica de errores y hace que acertarla en
> una plataforma no la borre en la otra. Por eso `stableQuestionId()` no usa
> `String.hashCode` —Dart no lo garantiza estable entre la VM y dart2js— sino
> FNV-1a de 32 bits, con la multiplicación partida en mitades porque en dart2js
> los `int` son `double`. `tools/migrations/plan-missed-questions.js` replica el
> algoritmo para la migración y ambos comparten tabla de casos de test.

### 3.5 Servicios

| Servicio | Responsabilidad | Notas |
|---|---|---|
| `FirestoreService` | Persistencia y reglas de negocio | Singleton. Concentra toda la lógica de XP, rachas, corazones y logros |
| `AudioService` | Efectos de sonido | Reproduce desde **URLs remotas de Mixkit**. Preferencia persistida en SharedPreferences |
| `PronunciationService` | Texto a voz | `flutter_tts` con voz española (prefiere `es-PE`), habla el respelling fonético, no el quechua crudo |
| `ThemeService` | Modo claro/oscuro | `ChangeNotifier` + SharedPreferences |

---

## 4. Restricciones técnicas

Estas restricciones son **estructurales**: condicionan cómo se escribe cualquier
funcionalidad nueva.

### 4.1 Firestore no se puede mockear

No hay ninguna abstracción sobre `FirebaseFirestore`, y los widgets construyen
`FirestoreService()` directamente. **Nada que toque Firestore es testeable.**

Consecuencia práctica: **toda lógica de negocio nueva debe extraerse a funciones
puras y estáticas** que reciban datos y devuelvan datos. Ejemplos ya existentes:

```dart
FirestoreService.applyRepeatPenalty(int xp)
FirestoreService.grantablePracticeXp({required int requested, required int alreadyEarnedToday})
FirestoreService.weekKeyFor(DateTime date)
FirestoreService.displayNameFromEmail(String email)
```

Si una regla merece un test, tiene que poder llamarse sin Firebase inicializado.

### 4.2 El audio es remoto y opcional

`AudioService` carga los efectos desde URLs de Mixkit: **sin conexión no suena
nada**, y depende de un tercero. `assets/audio/` está declarado en `pubspec.yaml`
pero vacío. Los servicios de audio se inicializan dentro de un `try/catch`
porque en web pueden no estar disponibles. **Ninguna funcionalidad puede
depender de que el audio funcione.**

### 4.3 Disciplina de theming

Existen tema claro y oscuro. **Usa siempre `AppColors` y la extensión
`ThemeColors`** (`context.textPrimary`, `context.cardColor`, `context.scaffoldBg`,
`context.borderColor`…). No escribas colores literales ni leas campos de
`Theme.of(context)` directamente.

El bloque marcado `// Legacy` al final de `AppColors` es solo modo claro: no lo
uses en código nuevo. Las regresiones de contraste en modo oscuro han sido un
fallo recurrente.

### 4.4 El contenido vive en el código

Las lecciones son un `switch` de ~2000 líneas y las preguntas son
`Map<String, dynamic>` sin tipar. Cambiar contenido exige recompilar y
redesplegar. Accede siempre a las palabras de las frases con
`LessonData.getSentenceWords(question)`: unas entradas traen `words` y otras solo
`options`.

### 4.5 Escrituras no atómicas

`useHeart`, `checkAndUpdateStreak` y `_buildXpUpdate` hacen leer-luego-escribir
sin transacción, y `totalXp` usa `increment` mientras `weeklyXp` se calcula en
cliente. Con escrituras concurrentes pueden desincronizarse. **No añadas más
contadores siguiendo este patrón**; si necesitas uno, usa una transacción.

### 4.6 El cliente puede falsear su ranking

`leaderboard/{uid}` la escribe el propio cliente. Un usuario puede inflar su XP
público. No es una regresión —ya podía hacerlo sobre `users/{uid}`—, pero
cerrarlo requiere mover la escritura a una Cloud Function, y eso exige plan
Blaze.

### 4.7 Lógica duplicada entre Dart y JavaScript

La clave de semana está implementada dos veces: `FirestoreService.weekKeyFor` y
`tools/migrations/plan-leaderboard.js`. **Ambas comparten la misma tabla de casos
de test.** Si tocas una, toca la otra y sus tests.

### 4.8 El endpoint del tutor es público — riesgo asumido

`/api/chatbot` no verifica identidad. El límite de 3 s entre mensajes en el
cliente frena al usuario normal; la comprobación de `Origin` y el contador por
IP del servidor frenan bots y uso desde otras webs. **Ninguno frena a alguien
con `curl`**, que puede falsificar el header y consumir la cuota gratuita de
Groq.

Decisión consciente a cambio de simplicidad. Si aparecen picos de consumo, la
mitigación es verificar el ID token de Firebase contra los certificados
públicos de Google dentro de `api/chatbot.js` (~60 líneas, sin dependencias).

El contador por IP es además **best effort**: las funciones serverless no
comparten memoria entre instancias, así que solo corta ráfagas dentro de una
instancia caliente.

### 4.9 Deuda técnica conocida

| # | Deuda | Impacto |
|---|---|---|
| D1 | Las 4 pantallas de quiz duplican el motor (~3000 líneas) | Todo arreglo hay que aplicarlo 4 veces |
| D2 | `LearnScreen.build` codifica los 30 nodos a mano | Duplica título/icono/color ya presentes en `LessonData` |
| D3 | `RightStatsPanel` con datos codificados | Escritorio muestra racha 5 / 120 XP / liga Plata falsos |
| D4 | Ajustes falsos en Perfil | "Notificaciones", "Idioma", "Acerca de" solo cierran el modal |
| D5 | `_showNoHeartsDialog` sin referenciar | Código muerto |
| D6 | `profile_screen.dart` con 1500 líneas | Difícil de navegar |
| D7 | ~55 usos de `withOpacity` deprecado | Ruido en el analizador |

---

## 5. Funcionalidades planificadas

Ordenadas por valor frente a coste. El detalle de implementación está en la
sección 7.

| # | Funcionalidad | Motivo |
|---|---|---|
| F1 | **Ligas reales** | El campo `league` existe y nunca se actualiza: una feature a medio construir |
| F2 | **Perfil editable (`displayName`)** | Hoy el nombre se deriva del email; el usuario no lo controla |
| F3 | **Recuperar contraseña y eliminar cuenta** | Ausentes; requisito de App Store y Play Store |
| F4 | **Motor de quiz extraído** | Elimina D1, y es la única vía para testear la lógica de lección |
| F5 | **Contenido como datos** | Permite corregir lecciones sin recompilar; elimina D2 |

---

## 6. Guía de desarrollo

### 6.1 Comandos

```bash
flutter pub get
flutter run -d chrome                  # ejecutar en web
flutter test                           # tests Dart
flutter test test/lesson_data_test.dart          # un archivo
flutter test --plain-name "nombre del test"      # un test
flutter analyze                        # 72 avisos preexistentes: no añadas más
flutter build web --release            # lo que compila Vercel

node --test api/_prompt.test.js api/_cors.test.js   # tutor: prompt y CORS
cd tools/migrations  && npm test       # lógica de migraciones
cd tools/rules-tests && npm test       # reglas contra el emulador Firestore
```

Para probar el tutor en local con `flutter run -d chrome` hace falta apuntar al
Vercel desplegado, porque la función serverless no corre en el dev server:

```bash
flutter run -d chrome --dart-define=CHATBOT_API_BASE=https://tu-dominio.vercel.app
```

### 6.2 Convenciones

- **Idioma:** cadenas de interfaz, comentarios y documentación en **español**.
  Mensajes de commit en **inglés**, siguiendo el historial del repositorio.
- **Comentarios:** explican *por qué*, no *qué*. Los invariantes no evidentes se
  documentan en el punto donde se pueden romper.
- **Estilo:** sigue el archivo que estás editando. Sin reformateos masivos.
- **Analizador:** `flutter analyze` debe seguir dando 72 avisos. Si sube,
  introdujiste uno.

### 6.3 Cómo añadir una lección

1. Añade la entrada de metadatos a `LessonData.lessons` (`id`, `title`,
   `subtitle`, `icon`, `unit`).
2. Añade el `case <id>:` correspondiente en `LessonData.getQuestions`, con 8
   preguntas. **Sin este paso la lección cae en el `default` y muestra una
   pregunta de error.**
3. Añade el nodo en `LearnScreen.build` (`_buildPathNode`) con su icono, color y
   desplazamiento horizontal.
4. Si la unidad cambia, actualiza `LearnScreen._getUnitLabel`.
5. Añade las palabras nuevas a `PronunciationData` para que el TTS las pronuncie.
6. Regenera el mapa de conteos:
   `dart run tools/dump_question_counts.dart > tools/migrations/question_counts.json`
7. Ejecuta `flutter test`: `lesson_data_test.dart` verifica que toda pregunta
   `sentence` expone palabras ordenables.

### 6.4 Cómo añadir un diálogo

1. Añade la entrada a `DialogueData.dialogues`.
2. Añade el `case <id>:` en `getDialogueSteps` **con al menos un paso
   `user_choice`**. Un diálogo sin elecciones provoca una división por cero en
   el resumen (hoy protegida, pero el diálogo no otorgaría XP).

### 6.5 Cómo añadir una regla de negocio

1. Escríbela como **función estática pura** en `FirestoreService` (ver 4.1).
2. Cúbrela con tests en `test/`.
3. Invócala desde el método asíncrono que toca Firestore.
4. Si cambia la proyección pública, actualiza **a la vez**:
   `syncLeaderboardEntry`, `firestore.rules`,
   `tools/migrations/plan-leaderboard.js` y los tests de los tres.

### 6.6 Tocar Firestore

- Cambios en `firestore.rules` → añade el caso en
  `tools/rules-tests/rules.test.js` y ejecútalo.
- Consultas nuevas con filtro + orden → declara el índice en
  `firestore.indexes.json`.
- Cambios de forma de los datos → script de migración en `tools/migrations/`,
  con **dry-run por defecto** y lógica de decisión en un módulo puro con tests.

### 6.7 Orden de despliegue

Cuando un cambio toca app, datos y reglas a la vez:

1. **Migración de datos** (Admin SDK: ignora las reglas, seguro con las antiguas activas).
2. **Reglas e índices** — `firebase deploy --only firestore:rules,firestore:indexes`.
3. **App** — merge a `main`; Vercel despliega solo.

Las reglas van antes que la app: Firestore deniega por defecto lo que no permite
explícitamente, así que una app nueva que use colecciones nuevas fallaría con las
reglas viejas. Guarda copia de las reglas activas antes de sobrescribirlas.

### 6.8 Definición de "terminado"

- [ ] `flutter analyze` sigue en 72 avisos
- [ ] `flutter test` en verde
- [ ] Tests de migraciones y de reglas en verde, si tocaste esas áreas
- [ ] `flutter build web --release` compila
- [ ] Probado en claro **y** oscuro
- [ ] Probado en móvil (<768 px) **y** escritorio
- [ ] Documentación actualizada en el mismo PR

---

## 7. Anexo: contratos de las funcionalidades planificadas

Detalle de F1–F5 para implementación. Cada una indica ficheros, lógica y
pruebas.

### F1 — Ligas reales

**Ficheros:** `lib/models/league.dart` (nuevo), `firestore_service.dart`,
`leaderboard_screen.dart`, `firestore.rules`, `tools/migrations/`.

**Lógica:** cinco ligas (Bronce, Plata, Oro, Zafiro, Diamante) por umbrales de
`totalXp`. Función pura `League leagueForXp(int totalXp)`. `league` pasa a
derivarse en `syncLeaderboardEntry` y se añade a la proyección pública; el
ranking se filtra por liga.

**Pruebas:** umbrales y fronteras exactas; monotonía (más XP nunca baja de
liga); caso de XP 0. Actualizar `rules.test.js` para el campo nuevo y la tabla
compartida de `plan-leaderboard.js`.

### F2 — Perfil editable

**Ficheros:** `user_progress.dart`, `firestore_service.dart`,
`profile_screen.dart`, `firestore.rules`.

**Lógica:** campo `displayName` en `users/{uid}`; `syncLeaderboardEntry` lo usa
si existe y cae a `displayNameFromEmail` si no. Validación pura
`String? validateDisplayName(String)`: 3–40 caracteres, sin espacios en los
extremos, sin caracteres de control.

**Pruebas:** validación (vacío, solo espacios, 41 caracteres, emoji); fallback
cuando no hay `displayName`; regla que rechaza nombres fuera de rango.

### F3 — Recuperar contraseña y eliminar cuenta

**Ficheros:** `login_screen.dart`, `profile_screen.dart`,
`firestore_service.dart`, `firestore.rules`.

**Lógica:** `sendPasswordResetEmail` en login. Borrado de cuenta con
reautenticación, que elimina `users/{uid}` y `leaderboard/{uid}` antes de
`user.delete()`. Requiere permitir `delete` en las reglas para el dueño —hoy
está prohibido a propósito—. Añadir además un mapeo
`String authErrorMessage(String code)` de códigos de Firebase a español, porque
hoy se muestra el mensaje en inglés tal cual.

**Pruebas:** mapeo de códigos, incluido el desconocido; reglas de borrado
propio permitido y ajeno denegado.

### F4 — Motor de quiz extraído

**Ficheros:** `lib/models/quiz_session.dart` (nuevo), las 4 pantallas de quiz.

**Lógica:** clase pura sin Flutter ni Firebase que encapsule preguntas, índice
actual, puntuación, `hasMistake`, `firstTryCorrect` y la cola de reintentos.
Las pantallas pasan a delegar. Resuelve D1 y hace testeable el invariante de la
sección 2.2.

**Pruebas:** que una lección solo termine tras un acierto; que `hasMistake`
sobreviva a acertar el reintento; puntuación 20/10; que los aciertos totales
igualen siempre el número de preguntas al terminar (el invariante que causó el
bug original).

### F5 — Contenido como datos

**Ficheros:** `assets/lessons/*.json` (nuevo), `lesson_data.dart`,
`pubspec.yaml`, `tools/`.

**Lógica:** mover las preguntas a JSON en assets con un modelo `Question`
tipado. `LessonData` pasa a cargar y cachear. Un validador en `tools/` verifica
que cada lección tenga 8 preguntas, que `correct` esté entre las `options` y que
las `sentence` traigan palabras. Habilita corregir contenido sin recompilar y
elimina D2.

**Pruebas:** el validador sobre todo el contenido, ejecutado en CI; parseo de
JSON malformado; que el curso cargado coincida con el actual (test de
regresión antes de migrar).

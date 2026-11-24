# SDD-004: Ensayo de corte y recuperacion

## Inventario del repositorio

| Escritor o consumidor | Campos o dependencia | Condicion antes de produccion |
|---|---|---|
| `FirestoreService.completeLession`, `updateLessonProgress` | Historial por leccion, XP total/semanal, coronas, racha, actividad y perfectas | Reemplazar escrituras directas en clientes compatibles; bloquear antiguos y clasificar sus pendientes. |
| `completePracticeSession`, `completeDialogue`, `updateXP`, `incrementPracticeCompleted` | XP, actividad, racha, progreso de dialogo y contadores/tope de practica | Migrar o adaptar cada escritor antes de mover los agregados compartidos. Incluir llamadas legacy aunque hoy no tengan consumidores. |
| `createUserProfile`, `_checkIfStreakBroken`, `checkAndUpdateStreak` | Inicializacion, reinicio y cambio de racha/actividad | Evitar que un cliente antiguo inicialice o ajuste agregados ya migrados. |
| Vidas, errores y `checkAndUnlockAchievements` | Perfil privado; logros leen saldos y escriben desbloqueos | Definir rutas o permisos compatibles. La barrera del ensayo bloquea todo el documento y no sirve directamente para produccion. |
| `syncLeaderboardEntry`, `leaderboardStream`, `getLeaderboard` | Replica de XP, racha y coronas; ranking semanal y general | Mover escritura a proceso autorizado y validar frescura de la proyeccion; bloquear actualizaciones directas antiguas. |
| Aprender, Practicar, Perfil y tutor | Lecturas del progreso y campos derivados | Cambiar consumidores y revisar estados offline, version antigua, permisos y paridad. |
| `tools/migrations`: `backfill-leaderboard`, `fix-perfect-lessons`, `fix-missed-questions` | Firebase Admin escribe ranking o perfil si se ejecuta `--apply` | Revisar operadores, credenciales y tareas externas; detener o adaptar cada proceso. Las reglas no los bloquean. |
| NestJS | API nueva de laboratorio y proyeccion historica SDD-003 | No activar produccion con el flag local; el snapshot historico no es una fuente de progreso actual. |

## Ensayo reproducible

1. Antes de la barrera, Firestore acepta un lote legacy y PostgreSQL no
   admite intentos de esa cuenta. Se encola otro lote con la red desactivada.
2. El marcador de prueba, no escribible ni legible por clientes, congela
   perfil y ranking de la cuenta. Al reconectar se rechaza el lote completo,
   sin aplicar el XP que el cliente mostraba de forma optimista. Otra cuenta
   sigue operativa hasta que se congela; el acceso privilegiado puede saltar
   las reglas y se comprueba en esa cuenta de control.
3. Se lee el perfil sintetico congelado y se siembran saldos e historial en
   una transaccion. Se comprueba paridad antes de iniciar el primer intento.
   La hora de referencia es del fixture, no una revision exportada de Firebase.
4. Tras confirmar un intento, se pausa la cuenta SQL sintetica y ambas rutas
   de escritura quedan cerradas. Al reanudar PostgreSQL se recupera el recibo
   original tras vencer; ni el XP ni el historial se incrementan otra vez.
   Firestore queda congelado y no se ejecuta rollback hacia datos antiguos.

La configuracion vive en `tools/rules-tests/cutover.firebase.json` y usa
`demo-apugo-cutover`, Firestore `127.0.0.1:8587` y autenticacion de prueba
inyectada por el emulador. Nunca desplegar `cutover.rules`. El comando
`npm --prefix tools/rules-tests run test:cutover` requiere Node, Firebase CLI,
Java, dependencias instaladas, `npm --prefix backend run build` y una
`TEST_DATABASE_URL` de PostgreSQL local desechable. El CI corre la misma prueba.

## Bloqueos pendientes

No se acredita una migracion real ni un retorno de SQL a Firestore. El ensayo
usa una pausa SQL manual y conserva recibos para recuperar hacia adelante.
Antes de produccion faltan: resolver todos los escritores privilegiados y
clientes antiguos, preparar reconciliacion reproducible por revision real,
adaptar consumidores y definir operacion de cohortes y monitorizacion. Si se
exige volver a Firestore, primero probar un replay idempotente con paridad y
un cambio de autoridad que no permita escrituras simultaneas. Nunca retirar
la barrera para volver a datos atrasados.

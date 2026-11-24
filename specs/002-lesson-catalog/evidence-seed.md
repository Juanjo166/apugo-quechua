# Evidencia T01 / V01: semilla del catalogo

Fecha: 2026-11-11. Base Git: 66c35e4 mas cambios locales. Entorno:
Flutter 3.41.4, Node 24 y PostgreSQL 17 en Compose apugo-sdd002, puerto 5436.
Sin cambios en datos de la app publicada, Firebase ni la migracion 001.

Se compararon id, unit, title y subtitle de LessonData.lessons en el commit
66c35e4 y en el arbol de trabajo: 30 equivalentes en orden, con 12/8/8/2 por
unidad. No se extrajeron preguntas ni se incluyeron ediciones de contenido
locales. El fixture backend/test/fixtures/lesson-catalog.json conecta la
prueba Flutter con la verificacion de las filas SQL.

| Comprobacion | Resultado |
|---|---|
| flutter test --no-pub test/lesson_catalog_parity_test.dart | 1 aprobada; los 30 metadatos empaquetados coinciden con el fixture |
| npm run build en backend | Correcto |
| npm run test:integration con TEST_DATABASE_URL del Compose aislado | 19 aprobadas segun node:test (incluidos grupos padre); 2 escenarios nuevos del catalogo |
| Base vacia y reejecucion | Migraciones 001/002; 30 filas exactas y ninguna cuenta creada; reejecucion sin cambios |
| Actualizacion desde historial 001 | Aplica solo 002, conserva ID, UID sintetico, rol, estado y fecha de la cuenta existente |
| Restricciones | Rechazan ID duplicado, ID fuera de rango, unidad incompatible y textos nulos o vacios |

Reproduccion desde la raiz:

```powershell
$env:POSTGRES_PORT = '5436'
$env:POSTGRES_PASSWORD = 'apugo-sdd002-local'
docker compose -p apugo-sdd002 up -d --wait postgres
Set-Location backend
$env:TEST_DATABASE_URL = 'postgresql://apugo:apugo-sdd002-local@127.0.0.1:5436/apugo'
npm run build
npm run test:integration
```

La suite crea y retira esquemas aleatorios de prueba. La migracion no se
aplico a una base usada por la app. AC-01 verificado; GET y OpenAPI
corresponden a T02. Flutter todavia usa su catalogo empaquetado.

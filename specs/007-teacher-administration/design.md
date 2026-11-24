# SDD-007: Diseno inicial

T01 define el [contrato OpenAPI](openapi.yaml), el [esquema SQL de
referencia](schema-draft.sql) y los [datos sinteticos](fixtures.json).
Ninguno activa rutas ni migraciones por si solo. T02 incorpora solo
cuentas, grupos, membresias y auditoria en la migracion 007 y sirve un
subconjunto del contrato bajo el prefijo privado del piloto.
T03 agrega borradores y revisiones en la migracion 008. PostgreSQL
rechaza editar o borrar revisiones publicadas; solo el borrador cambia.
T04 agrega asignaciones y entregas en la migracion 009 y expone reportes
por grupo. El contrato servido incluye las 14 rutas funcionales del piloto.

## Separacion de responsabilidades

```text
Flutter Web / Android -> API privada NestJS -> PostgreSQL
          |                       |
          +---- Firebase Auth ----+ verificacion de identidad
```

- Reutilizar `FirebaseAuthGuard` y `app_users` para identidad y estado.
  En el backend separar casos de uso de administracion, docencia y
  evaluaciones de sus controladores y adaptadores PostgreSQL.
- Proponer tablas aditivas para grupos/membresias, contenido y revisiones,
  asignaciones de evaluacion y entregas, y auditoria. Reusar UUID de
  cuenta como FK; no almacenar claves ni copiar UID Firebase a estas tablas.
- Aplicar alcance en las consultas SQL y volver a comprobar actor y
  asignacion dentro de la transaccion de escritura. Definir restricciones
  de unicidad para membresias y entrega por estudiante y asignacion.
  Serializar los cambios de rol/estado administrativos para impedir que
  dos operaciones concurrentes dejen cero administradores activos.
- Guardar la auditoria de administracion en la misma transaccion que la
  mutacion. No exponer ruta de escritura directa. Indexar lecturas por
  fecha e ID y paginar con orden estable.
- Referenciar revisiones publicadas desde evaluaciones y entregas.
  Conservar version esperada al editar para evitar sobrescrituras
  simultaneas. Acotar campos, payload y paginacion en OpenAPI.
- Construir reportes sobre la proyeccion SQL y las entregas del modulo,
  filtradas por grupo. La proyeccion puede ser antigua: exponer su fecha
  sin prometer sincronizacion en vivo.
- Mantener el flujo normal intacto. Aprovisionar administradores solo
  con la semilla local; no autoelevar cuentas desde registro o bootstrap.

## Activacion local y limites

Solo habilitar rutas mediante `TEACHING_PILOT=local-synthetic`, con
`NODE_ENV=test`, proyecto `demo-apugo-teaching`, Auth Emulator loopback
y base dedicada `apugo_teaching_pilot_test` en loopback. Configuraciones
incompletas fallan al iniciar; sin flag no registrar rutas. Rechazar
credenciales Admin externas en el piloto. Usar el mismo origen Web
debug fijo de SDD-006 y `10.0.2.2` para Android Emulator; no habilitar
esta variante en release. Las nuevas rutas son privadas, `no-store` y
validan CORS explicitamente con GET/POST/PUT/PATCH/OPTIONS para el piloto.

La semilla sera un comando local separado con confirmacion del proyecto y
clave ingresada fuera del repositorio. Aprovisiona solo los UUID definidos
en el fixture y sus identidades demo; conserva los datos ya modificados y
rechaza colisiones. La tabla `teaching_pilot_accounts` es una lista de
inscripcion, no un nuevo rol: se lee el rol real de `app_users`, y
ninguna ruta modifica cuentas no inscritas. Cada cambio efectivo de rol
o estado incrementa la version de la cuenta en esa tabla.

## Transacciones y reglas del contrato

- T02 usa un unico bloqueo transaccional de PostgreSQL para cambios de
  cuentas y grupos; tras adquirirlo vuelve a leer el actor y comprueba
  version, roles, estado y el ultimo admin activo. Los cambios y auditoria
  confirman juntos. Los no-op no generan eventos ni versiones nuevas.
- T03/T04 usan el mismo bloqueo para escrituras del piloto para ordenar
  retiros de permisos frente a confirmaciones; priorizamos una regla
  simple para el piloto, no una garantia de escalabilidad productiva.
  Lecturas privadas usan filtros de alcance y estado en su consulta.
- Conservar membresias historicas indirectamente en la auditoria y
  entregas previas; remover una membresia corta el acceso, no borra
  entregas. Un grupo inactivo o sin responsable activo no admite entregas.
  Archivar contenido bloquea nuevas asignaciones, no cancela las ya
  creadas. El profesor responsable actual puede leer resultados del grupo.
- Publicar copia el borrador en una revision nueva y avanza la version;
  ordenar lecciones por `(position,id)`, elementos por orden del arreglo.
  El tipo de contenido no cambia al editar. Una evaluacion publicada solo
  admite preguntas y al menos una; el servidor valida IDs unicos y que la
  opcion correcta pertenezca a su pregunta.
- Canonizar respuestas por ID de pregunta antes de comparar; rechazar
  faltantes, duplicadas u opciones ajenas. Comprobar alcance antes de
  devolver un recibo existente. No escribir progreso, XP ni ranking.
- Paginas de 25 elementos, cursor opaco ligado a actor, filtros y ruta;
  rechazar cursor invalido. Orden por ID salvo contenido y auditoria.
  Limitar JSON de entrada a 64 KiB. En auditoria representar los valores
  como texto acotado y las listas de IDs como arreglos JSON serializados.
  Reportes usan `null` en fecha sin snapshot y arreglo vacio sin filas;
  cero con fecha es progreso observado. Acotar resultados por alumno a
  las ultimas 25 entregas del grupo, ordenadas por fecha e ID.

## Trazabilidad

| Criterio | Contrato / evidencia prevista |
|---|---|
| DOC-01 | Contenido y estado; dos profesores y revisiones inmutables. |
| DOC-02 y DOC-03 | Asignaciones y entrega; reenvio, revision fijada, alumno ajeno y no mutacion de XP. |
| DOC-04 | Reporte por grupo; retiro, cero con corte y ausencia de snapshot. |
| ADM-01 y ADM-02 | Cuentas y grupos; version esperada, roles, retiro y ultimo admin. |
| ADM-03 | Auditoria paginada; no-op, rollback y campos acotados. |
| QA-01 | Fixture y configuracion local; pruebas SQL/HTTP, Flutter y CI en T06. |

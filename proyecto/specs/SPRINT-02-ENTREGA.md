# ApuGO: paquete de entrega del Sprint 2

Fuente: `ENTREGABLE-SPRINT-2.pdf`, Arquitectura de Software (IS-488), p. 1.
Este indice distingue la version publicada de las evidencias locales.
No corresponde a la entrega de despliegue del Sprint 3.

## Que entregar

| Entregable del PDF | Evidencia | Alcance |
|---|---|---|
| Codigo organizado segun la arquitectura | [Version de entrega y CI](SPRINT-02.md), [diseno del piloto](007-teacher-administration/design.md), [SOLID y patrones](SPRINT-02-SOLID.md) | Monolito modular en NestJS. En el modulo docente se distinguen aplicacion, infraestructura PostgreSQL y controladores REST. Las migraciones SQL `001` a `009` estan en `main`; no se entrega una copia de datos reales. |
| Primera version funcional | [Piloto local](007-teacher-administration/local-pilot.md), [ensayo T06](007-teacher-administration/evidence-t06.md), [T07 con cuentas reales](007-teacher-administration/tasks.md) y [demo](SPRINT-02-DEMO.md) | Flutter Web y Android. El modulo docente funciona dentro de la app (Perfil -> Panel docente) con cuentas reales de Firebase; el piloto aislado con Auth emulado sigue disponible para ensayos. |
| Documentacion REST | [Contrato general OpenAPI](../backend/openapi.json) y [contrato del piloto](007-teacher-administration/openapi.yaml) | Colecciones separadas. El contrato JSON del piloto se sirve en `/api/v1/teaching-pilot/openapi.json` con el piloto activo. Visor Swagger UI local: `node tools/swagger/serve.mjs` y abrir `http://127.0.0.1:8090` (requiere internet para cargar Swagger UI; solo lectura). |
| Jest y cobertura | [Comando, cobertura y artefacto de CI](SPRINT-02.md#pruebas-jest-y-cobertura) | 20 pruebas; 254/268 lineas (94.77 %) y 107/133 ramas (80.45 %) de cuatro archivos, no de todo el sistema. |
| Validacion de atributos de calidad | [Matriz y resultados k6](SPRINT-02-CALIDAD.md), [PostgreSQL y estrategia de cache](SPRINT-02-DATOS.md) | k6 progresivo hasta 2 000 VU, solo lectura del catalogo en laboratorio local. Sin Redis. No hay evidencia equivalente para toda la app. |

## Como defender la implementacion

- **SDD:** partimos de criterios de aceptacion, diseno y tareas. Mostrar
  [el registro de SDD](README.md#registro) y recorrer un ejemplo de principio
  a fin: [especificacion docente](007-teacher-administration/spec.md),
  [tareas](007-teacher-administration/tasks.md) y ensayo T06.
- **Arquitectura y SOLID:** ver [principios y patrones con ejemplos](SPRINT-02-SOLID.md).
  Mostrar el flujo Flutter -> controlador HTTP
  -> logica de aplicacion -> persistencia SQL. El controlador traduce HTTP,
  las reglas de evaluacion se prueban sin una base de datos y el adaptador
  PostgreSQL concentra consultas y transacciones. Es un ejemplo de
  separacion de responsabilidades, no una certificacion de todos los
  principios SOLID ni de todos los modulos.
- **Rendimiento:** mostrar el ensayo de 200 VU y la fila de 2 000 VU por
  separado. En esta ultima meseta hubo 118 893 solicitudes sin fallos y
  p95 de 46.30 ms. No atribuir esta medicion local al commit fijo ni al CI.
- **Brechas:** conservar el detalle de EQ-01 a EQ-07 en la matriz. La
  carga mixta se midio en laboratorio a 300 VU. La disponibilidad en
  produccion y las pruebas del tutor se evaluan por separado.

## Lista de salida

- [x] Fijar una revision para mostrar codigo y CI.
- [x] Indizar contratos, migraciones, pruebas, cobertura y evidencias locales.
- [x] Documentar el alcance de k6 y la decision de no incorporar Redis ahora.
- [x] Simular fallos del proveedor y comprobar la redaccion de formatos
  concretos en el tutor y la recuperacion del cliente (EQ-06/07 parcial).
- [x] Verificar en Chrome que se puede volver a Aprender y continuar la
  misma leccion tras un 504, con datos sinteticos (EQ-07).
- [x] Verificar que la sugerencia de leccion se calcula localmente y que
  el contexto enviado al tutor no incluye UID ni correo (EQ-06).
- [x] Ensayar un cambio de regla y verificar los limites de dependencias
  del dominio con Jest (EQ-05, evidencia local).
- [x] Comparar carga mixta de catalogo y progreso con una y dos replicas
  a 300 VU durante 15 min por topologia (EQ-03, evidencia local).
- [ ] Para EQ-02, presentar las pruebas locales de salud y fallo SQL y
  dejar por escrito que validar 99.5 % requiere un mes en un entorno
  publicado. Confirmar con la docente si acepta esa evidencia parcial para
  el Sprint 2; no marcar el objetivo de disponibilidad como cumplido.
- [x] Ensayar el recorrido funcional en Chrome desde la version fija
  anterior (`a1468c6`) y registrar duracion, resultado por rol y uso del
  respaldo. El recorrido con cuentas reales en `main` esta en T07.
- [x] Comprobar los enlaces: el repositorio es publico desde el
  2026-11-27. Sin sesion, el repositorio, las revisiones y el CI responden
  200. Los artefactos de CI requieren iniciar sesion en GitHub para
  descargarse.
- [x] Preparar un respaldo local con el codigo versionado, el reporte
  HTML de cobertura y los resumenes de evidencia. No incluye datos reales.
- [x] Dar acceso a la docente: repositorio publico.
- [ ] Compartir este indice y sus anexos con la entrega. Los reportes k6
  originales estan bajo `build/` y no forman parte del repositorio. Si se
  solicitan, adjuntar los resumenes JSON antes que las series brutas.

# SDD-002: Tareas y evidencias

Estado: recorrido local verificado en Chrome y Android; CI remota en seguimiento.

## Implementacion

- [x] T01: Confirmar paridad de los 30 metadatos en la base Git. Crear migracion,
  semilla, restricciones y prueba de equivalencia con Flutter (CAT-01, AC-01).
- [x] T02: Implementar modulo catalog y GET publico con errores seguros;
  actualizar OpenAPI y pruebas HTTP/SQL (CAT-02, AC-02/03).
- [x] T03: Implementar fuentes Flutter, modelo tipado, configuracion optativa
  y validacion de compatibilidad (CAT-04, AC-04/05).
- [x] T04: Integrar Aprender con el catalogo efectivo, carga, error, reintento
  y respaldo visible, manteniendo el progreso Firestore (CAT-03/05/06, AC-06/07).
- [x] T05: Validar Chrome y Android en entorno aislado, incorporar las pruebas
  automatizadas al flujo de CI existente y actualizar OPENSPEC (AC-08).

## Cierre

- [x] V01: Migracion desde base vacia y reejecucion, paridad de contenido y
  ninguna escritura en app_users durante la prueba de semilla.
- [x] V02: Contrato HTTP/OpenAPI y fallos reproducidos con SQL de pruebas.
- [x] V03: Pruebas Flutter de ambos modos, respuesta invalida y error/reintento.
- [ ] V04: Mismo progreso y siguiente leccion en Web y Android; regresion de
  autenticacion SDD-001 y CI en verde.

[Evidencia de semilla (T01/V01)](evidence-seed.md) y
[evidencia de API (T02/V02)](evidence-api.md).
[Evidencia de cliente Flutter (T03, V03 parcial)](evidence-flutter-client.md).
[Evidencia de Aprender (T04/V03)](evidence-learn-screen.md).
[Evidencia integrada de Chrome y Android (T05)](evidence-smoke.md).

Adjuntar fecha, revision, entorno, comandos y resultado por criterio. No
publicar datos de usuarios. No marcar la entrega completada hasta contar
con evidencia. Falta registrar el resultado de CI remota para cerrar V04.

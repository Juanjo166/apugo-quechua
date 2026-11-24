# SDD-002: Diseno del catalogo

## Corte de migracion

La fuente para metadatos de Aprender sera PostgreSQL cuando se active la API;
la copia en LessonData solo se usa en modo empaquetado o respaldo explicito.
Los IDs son los numeros ya usados como claves en lessonsProgress. No se
reasignan ni se agregan IDs en esta entrega. La unidad 1 conserva 1-12, la
unidad 2 conserva 13-20, la 3 conserva 21-28 y la 4 conserva 29-30.

Antes de extraer datos, comparar las 30 entradas de LessonData.lessons con
la base Git acordada. No arrastrar cambios locales de preguntas o contenidos.
Importar una semilla versionada y comprobar paridad de id/unit/title/subtitle
contra Flutter en CI. Durante el corte solo cambia el origen de la lectura;
los ejercicios, la numeracion y el contenido inicial conservan paridad.

## Backend

- Modulo catalog con entidad tipada, puerto de lectura, caso de uso, adaptador
  PostgreSQL y controlador. Reutilizar configuracion, pool y filtro de errores
  de SDD-001; no importar Firebase al modulo de catalogo.
- Nueva migracion posterior a 001, sin editar migraciones aplicadas. Tabla
  course_lessons: id entero PK, unit entero restringido a 1-4, title y subtitle
  no nulos y no vacios. Semilla y restricciones en la migracion transaccional.
- Consulta de una sola tabla con proyeccion explicita y ORDER BY id. El caso
  de uso valida el conjunto completo antes de responder; una tabla parcial o
  incoherente no se presenta como curso completo.
- Registrar la ruta en OpenAPI con seguridad publica explicita. Sin endpoints
  de escritura, credenciales ni datos privados. Sin Redis en esta etapa.

## Flutter

T03 prepara las fuentes y valida el contrato con dobles HTTP. T04 integra
el repositorio en Aprender y verifica los estados con pruebas de widgets.
La demostracion integrada por plataforma queda para T05.

- Repositorio tipado de catalogo con fuente empaquetada y fuente HTTP dedicada.
  No ampliar el cliente privado de cuentas ni pedir, enviar o refrescar tokens
  al cargar el catalogo publico. Usar API_BASE_URL validada y timeout acotado
  de 10 segundos.
- CATALOG_SOURCE acepta bundled (valor por defecto) o api. Valor desconocido
  o api sin URL valida es error visible de configuracion, sin llamada remota.
- LearnScreen carga una vez por instancia, no por cada evento Firestore ni
  rebuild. Al reintentar, no aplicar resultados de una solicitud anterior o
  de una pantalla destruida. Validar IDs, unidades, tipos y textos; nunca
  mezclar una parte remota con una parte local.
- Generar nodos a partir del catalogo efectivo. Mantener iconos Material,
  colores y posiciones de ruta como presentacion local por ID. El mismo
  catalogo alimenta el encabezado y la siguiente leccion. Firestore conserva
  los candados y LessonScreen sigue abriendo preguntas con el ID existente.
- Respaldo seleccionado por el usuario dura la instancia de Aprender y se
  indica en pantalla. El rollback general es recompilar con bundled, sin
  reescribir ni borrar datos. No se promete funcionamiento offline de Firebase
  o del inicio de sesion solo por usar el catalogo empaquetado.

## Prueba y operacion

Comparar ambos modos con un progreso sintetico identico. Probar identidad
sin Bearer para la ruta publica y proteger la regresion de rutas privadas.
Ejecutar integracion contra PostgreSQL aislado y probar Chrome y Pixel 4
sin cambiar la app publicada. Medir consultas y carga se especificara aparte.

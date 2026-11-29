# ApuGO: aprendizaje gamificado del quechua

Proyecto de Juan Josue Huaman Soto para Arquitectura de Software (IS-488).
Este repositorio es el punto de referencia para la documentacion academica
y el desarrollo del proyecto.

| Carpeta | Contenido |
|---|---|
| [`docs/`](docs/) | Sprint 1: analisis, requisitos, arquitectura, diseno y modelo C4. Incluye el [indice de Sprint 2](docs/05-sprint-2/README.md). |
| [`img/`](img/) | Diagramas y sus fuentes editables. |
| [`tecnologia/`](tecnologia/README.md) | Referencias a ejemplos de la arquitectura dentro de la aplicacion real. |
| [`proyecto/`](proyecto/) | Flutter Web/Android, NestJS, PostgreSQL, integracion del tutor, especificaciones SDD y pruebas. |
| [`.github/workflows/`](.github/workflows/) | CI del repositorio unificado. |

**Sprint 1.** Empezar por los [requisitos](docs/01-analisis-de-sistema/03-requisitos-funcionales.md),
los [escenarios de calidad](docs/01-analisis-de-sistema/08-escenarios-atributos-calidad.md)
y la [arquitectura inicial](docs/02-arquitectura-software/arquitectura-inicial.md).
La [integracion con Groq](docs/02-arquitectura-software/integracion-groq.md)
es un requisito de la arquitectura objetivo; Redis queda condicionado a las mediciones.
Las fuentes se importaron desde el [Sprint 1, revision `088d94f`](https://github.com/Juanjo166/ArquitSoft-APUGO-Juan-Huaman/tree/088d94fab2c828dc0cce833a3b8f16ff87ade8a4).

**Sprint 2.** Ver la [guia de la aplicacion](proyecto/README.md),
las [especificaciones SDD](proyecto/specs/README.md) y la
[guia del backend](proyecto/backend/README.md). Ejecutar Flutter y Docker
Compose desde `proyecto/`; ejecutar NestJS desde `proyecto/backend/`.

**Sprint 3: desplegado.** App en https://apugo-quechua.vercel.app (Vercel) y
API en https://apugo-quechua-production.up.railway.app (Railway + Supabase).
Ver el [indice del Sprint 3](docs/06-sprint-3/README.md): plataformas,
configuracion, procedimiento, C4 de despliegue y evidencia de carga.
Vercel se publica con `vercel deploy --prod` desde una copia de `proyecto/`;
el `vercel.json` de la raiz impide despliegues automaticos desde la raiz.

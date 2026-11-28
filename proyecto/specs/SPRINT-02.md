# ApuGO: version de entrega del Sprint 2

Entrar por el [indice de entrega y lista de salida](SPRINT-02-ENTREGA.md).

**Version fija:** [a1468c6](https://github.com/Juanjo166/apugo-quechua/tree/a1468c64ed7d956c48d5f9daacf9707bb8e4ff8e)
en la rama `codex/sprint-2-jest-coverage`. Usar el enlace al
commit, no el extremo de la rama ni los cambios sin publicar de otra copia.

**Verificacion:** [GitHub Actions 44569141849](https://github.com/Juanjo166/apugo-quechua/actions/runs/44569141849)
aprobo Flutter, NestJS, PostgreSQL, Jest y el ensayo con Firestore emulado.
La revision agrega pruebas y CI a `3bb7145`, no cambios funcionales. El
[ensayo local](007-teacher-administration/evidence-t06.md) cubre Chrome
y Android Emulator con datos sinteticos.

**Alcance:** codigo del piloto docente y administrativo. No se fusiona a
`main` ni se activa en produccion. El analisis de cache forma parte
del Sprint 2; implementar Redis y desplegar quedan para despues.

Para preparar la demostracion, seguir la
[guia de arranque del piloto](007-teacher-administration/local-pilot.md).
Consultar tambien el [guion de cinco minutos](SPRINT-02-DEMO.md).
Ver la [matriz de atributos y resultados de carga](SPRINT-02-CALIDAD.md)
y el [analisis de PostgreSQL y cache](SPRINT-02-DATOS.md).

## Evidencia de carga

EQ-01 paso localmente a 200 VU: 23 936 solicitudes, cero fallos y p95
de 3.01 ms. En el perfil extendido, el tramo de 2 000 VU duro 60 s:
118 893 solicitudes, cero fallos y p95 de 46.30 ms. Se midio el listado
del catalogo sin Redis. Las pruebas se hicieron desde una copia local
con cambios adicionales y no se atribuyen al commit fijo ni al CI.
Esas dos corridas de catalogo no acreditan EQ-03. El
[ensayo mixto separado](SPRINT-02-CALIDAD.md#eq-03-catalogo-y-progreso-con-replicas)
si cubrio ambos endpoints a 300 VU durante 15 min con una y dos replicas
locales. Tampoco mide toda la aplicacion ni capacidad de produccion.

## Pruebas Jest y cobertura

La revision no incorpora los cambios locales de T07. El
[artefacto de cobertura](https://github.com/Juanjo166/apugo-quechua/actions/runs/44569141849/artifacts/14553281640)
fue generado por el CI de la version fija.

Desde `backend/`, con la version Node de `.nvmrc`:

```powershell
npm ci
npm run test:coverage
```

Resultado local: 20 pruebas Jest aprobadas; 94.77 % de lineas, 80.45 %
de ramas y 100 % de funciones. El alcance son cuatro archivos TypeScript:
puntuacion de lecciones, recompensas de practica y dialogo, validacion de
contenido docente y evaluaciones. No representa la cobertura de todo el
backend, Flutter, PostgreSQL ni Firebase.

El comando genera `backend/coverage/index.html`, `lcov.info` y
`coverage-summary.json`. El workflow prepara el artefacto
`sprint-2-jest-coverage`. La suite previa de Node conserva sus pruebas
unitarias y de contrato: 43 aprobadas en la revision aislada publicada
(44 en la copia de trabajo que incluye T07). Las integraciones siguen
en su paso separado.

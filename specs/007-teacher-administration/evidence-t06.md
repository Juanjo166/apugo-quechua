# SDD-007 T06: evidencia del piloto integrado

Estado: ensayo local y GitHub Actions aprobados para SDD-007.
No se desplego ni se uso un proyecto Firebase real.

| Entorno | Resultado observado |
|---|---|
| Auth Emulator, NestJS y PostgreSQL | Con tokens del emulador: alta de grupo con auditoria, publicacion, asignacion, rechazo de alumno ajeno, entrega repetida con el mismo recibo y reporte docente. |
| Flutter en Chrome | Login y cambio entre administrador, profesor, estudiante y estudiante sin grupo; consulta de grupos, evento de auditoria y reporte; una entrega nueva desde la interfaz recibio 1/1. |
| Flutter en Android Emulator Pixel_4 | APK debug compilada e instalada; cambio entre los mismos perfiles, auditoria, reporte, consulta de recibo y una entrega nueva desde la interfaz con resultado 1/1. |

La preparacion de las evaluaciones de ambos dispositivos y las escrituras
administrativas del ensayo se realizaron por HTTP. La entrega nueva y las
consultas indicadas se verificaron desde la interfaz; las pruebas de
widgets de T05 cubren la edicion y publicacion desde Flutter.

## Repetir el ensayo

Con los servicios de la [guia local](local-pilot.md) activos, desde la raiz:

```powershell
$env:CONFIRM_TEACHING_PILOT = 'demo-apugo-teaching'
$demo = Read-Host 'Clave de la semilla local' -AsSecureString
$env:TEACHING_PILOT_PASSWORD = [System.Net.NetworkCredential]::new('', $demo).Password
try {
  node backend/test/teaching-pilot-e2e.manual.mjs
} finally {
  Remove-Item Env:TEACHING_PILOT_PASSWORD
}
```

Cada ejecucion crea datos sinteticos nuevos. Para preparar una evaluacion
sin responder, ejecutar el script con `--prepare-only` y opcionalmente
definir `TEACHING_E2E_NAME` para identificarla en Flutter. Ingresar con
Estudiante A, elegir A y comprobar el resultado 1/1. Cambiar a Estudiante
sin grupo y comprobar que no aparezca la evaluacion.

## Cierre

- [x] Revision `4ae981d` publicada en
  `codex/sdd-007-teacher-administration`, sin fusionar a `main`.
- [x] [GitHub Actions 43475963711](https://github.com/Juanjo166/apugo-quechua/actions/runs/43475963711)
  aprobo Flutter, Chrome IndexedDB, contrato y fixtures del piloto,
  NestJS, PostgreSQL y ensayo con Firestore emulado. El ensayo de
  dispositivos se acredita por separado.

Quedan fuera del alcance el despliegue, la activacion del catalogo normal,
la migracion de datos reales y las pruebas de carga.

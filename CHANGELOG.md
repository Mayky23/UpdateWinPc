# Changelog

El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).

## [1.3] - 2026-12-25

### Cambiado
- La papelera y la cola de impresión ya no se vacían sin preguntar. Usa `-VaciarPapelera` y `-VaciarColaImpresion`.
- Solo se borran los temporales de más de un día, sin seguir enlaces a otras carpetas.
- DISM se ejecuta antes que SFC, porque repara el almacén del que SFC saca los archivos.
- Sin Internet se omiten las actualizaciones, en lugar de cancelar todo.

### Corregido
- Los errores estaban silenciados y el script siempre decía que todo había ido bien. Ahora cada paso se comprueba y hay un resumen final.
- La comprobación de Internet usaba un ping a Google y fallaba en redes que lo bloquean.
- La caché de Windows Update y el almacén de componentes se limpiaban aunque hubiera un reinicio pendiente.
- `wsreset -i` no actualiza la Store: ahora se le pide que busque actualizaciones.
- PSWindowsUpdate no se instalaba en PowerShell 5.1 si faltaba TLS 1.2.
- Se borraba `CBS.log`, el informe de SFC, justo después de ejecutarlo.

### Añadido
- Opciones para omitir la reparación, la limpieza o la optimización.
- Registro de cada ejecución en `C:\ProgramData\UpdateWinPc`.
- Aviso de si hace falta reiniciar.
- Pruebas en `tests/`.

### Eliminado
- Borrado de Prefetch: Windows lo usa para arrancar más rápido y lo gestiona solo.
- `cleanmgr /verylowdisk`: abría ventanas y repetía la limpieza que ya hace el script.

## Versiones anteriores

| Versión | Fecha |
| --- | --- |
| 1.2 | 2026-04-13 |
| 1.1 | 2026-04-12 |
| 1.0 | 2025-12-28 |

[1.3]: https://github.com/Mayky23/UpdateWinPc/releases/tag/v1.3.0

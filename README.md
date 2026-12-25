# 🪟 UpdateWinPc

![License](https://img.shields.io/badge/license-MIT-green)
![PowerShell](https://img.shields.io/badge/PowerShell-5391FE?logo=powershell&logoColor=white)
![Platform](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)
![Version](https://img.shields.io/badge/version-1.3-blue)

Script en **PowerShell** diseñado para realizar una **actualización, optimización y mantenimiento completo de Windows** de forma automatizada.  
Pensado para administradores de sistemas, técnicos y usuarios avanzados que quieran mantener su equipo en perfecto estado con un solo comando.

---

## ✨ Funcionalidades

| Bloque | Qué hace |
| --- | --- |
| 📦 **Aplicaciones** | Actualiza con **winget** y pide a **Microsoft Store** que busque actualizaciones |
| 🪟 **Windows Update** | Instala las actualizaciones pendientes con el módulo **PSWindowsUpdate** (lo instala si falta) y busca cambios de hardware |
| 🛠️ **Reparación** | **DISM** repara la imagen de Windows y después **SFC** comprueba los archivos del sistema |
| 🧹 **Limpieza** | Temporales, caché de Windows Update, almacén de componentes, registros antiguos y caché DNS |
| 💽 **Discos** | TRIM en los SSD y desfragmentación en los HDD: Windows elige lo adecuado |
| 📊 **Resumen** | Muestra qué ha ido bien, qué ha fallado y si hace falta reiniciar. Guarda un registro completo |

Si un paso falla, el script sigue con los demás y lo indica al final.

### Qué no borra

- Los temporales de las últimas 24 horas, porque pueden estar en uso.
- La **papelera** y la **cola de impresión**, salvo que lo pidas con su opción.
- La caché de Windows Update si hay un reinicio pendiente.

---

## 🧰 Requisitos

- Windows 10 (2004 o posterior) / 11
- PowerShell 5.1 o superior
- Permisos de **Administrador**
- Conexión a Internet. Sin ella se omiten las actualizaciones y se hace el resto
- winget (incluido en las versiones modernas de Windows)

---

## 🚀 Uso

Abre PowerShell como administrador y ejecuta:

```powershell
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process
.\UpdateWinPc.ps1
```

| Opción | Efecto |
| --- | --- |
| `-SinReparacion` | Omite DISM y SFC, que es lo que más tarda |
| `-SinLimpieza` | Omite la limpieza |
| `-SinOptimizacion` | Omite la optimización de los discos |
| `-VaciarPapelera` | Vacía la papelera de reciclaje. **No se puede deshacer** |
| `-VaciarColaImpresion` | Borra los trabajos de impresión pendientes |

Por ejemplo, un mantenimiento rápido:

```powershell
.\UpdateWinPc.ps1 -SinReparacion -SinOptimizacion
```

El registro de cada ejecución se guarda en `C:\ProgramData\UpdateWinPc`.

---

## 🔄 Reinicio

El script no reinicia el equipo. Al terminar te dice si hace falta hacerlo.

---

## 🧪 Pruebas

```powershell
Install-Module Pester -MinimumVersion 5.0 -Force -SkipPublisherCheck
Invoke-Pester .\tests
```

No actualizan ni limpian el equipo: trabajan en una carpeta temporal.

---

## Licencia

Distribuido bajo licencia [MIT](LICENSE). © 2026 Miguel Ángel Roldán de Haro ([Mayky23](https://github.com/Mayky23)).

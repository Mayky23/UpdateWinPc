# 🪟 UpdateWinPc

![License](https://img.shields.io/badge/license-MIT-green)
![PowerShell](https://img.shields.io/badge/PowerShell-5391FE?logo=powershell&logoColor=white)
![Platform](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)
![Version](https://img.shields.io/badge/version-1.0.0-blue)

Script en **PowerShell** diseñado para realizar una **actualización, optimización y mantenimiento completo de Windows** de forma automatizada.  
Pensado para administradores de sistemas, técnicos y usuarios avanzados que quieran mantener su equipo en perfecto estado con un solo comando.

---

## ✨ Funcionalidades

El script realiza de forma automática las siguientes tareas:

### 🔐 Comprobaciones iniciales
- Verificación de ejecución como **Administrador**
- Comprobación de **conectividad a Internet**
- Validación del entorno antes de continuar

### 📦 Gestión de aplicaciones
- Actualización de aplicaciones instaladas mediante **Winget**
- Actualización de aplicaciones de **Microsoft Store**

### 🪟 Actualización del sistema
- Instalación automática del módulo **PSWindowsUpdate**
- Búsqueda, descarga e instalación de actualizaciones de Windows
- Aplicación de parches críticos y acumulativos

### 🧩 Controladores (Drivers)
- Escaneo del sistema en busca de controladores desactualizados
- Actualización automática (cuando es posible)

### 🧹 Limpieza y optimización
- Limpieza de archivos temporales
- Liberación de espacio en disco
- Optimización de unidades (HDD/SSD)
- Eliminación de residuos del sistema

### 📊 Estado final
- Mensajes claros del progreso
- Resumen del proceso
- Recomendación de reinicio del sistema

---

## 🧰 Requisitos

Antes de ejecutar el script, asegúrate de cumplir con:

- Windows 10 / 11
- PowerShell 5.1 o superior
- Permisos de **Administrador**
- Conexión a Internet activa
- Winget instalado (incluido en versiones modernas de Windows)

---

## 🚀 Uso

Ejecuta PowerShell como administrador y lanza:

```powershell
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process
.\UpdateWinPc.ps1
```

---

## 🔄 Reinicio

Al finalizar el proceso:

- Es posible que se requiera un **reinicio manual**
- Se recomienda reiniciar para aplicar correctamente todas las actualizaciones

---

---

## Licencia

Distribuido bajo licencia [MIT](LICENSE). © 2026 Miguel Ángel Roldán de Haro ([Mayky23](https://github.com/Mayky23)).

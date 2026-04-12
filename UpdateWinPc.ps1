# ==========================================
# ACTUALIZADOR Y MANTENIMIENTO AVANZADO WINDOWS
# ==========================================

$ErrorActionPreference = "SilentlyContinue"

# 1. COMPROBAR ADMINISTRADOR
# ==========================================
if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole] "Administrator"))
{
    Write-Host ""
    Write-Host "[ERROR] Este script debe ejecutarse como ADMINISTRADOR." -ForegroundColor Red
    Write-Host "Clic derecho > Ejecutar con PowerShell como administrador." -ForegroundColor Red
    Pause
    exit
}

Write-Host ""
Write-Host "===== UpdateWinPc By: Mayky =====" -ForegroundColor Green
Write-Host ""

Write-Host ""
Write-Host "===== PREPARANDO SCRIPT =====" -ForegroundColor Green
Write-Host ""

# 2. COMPROBAR CONEXIÓN A INTERNET
# ==========================================
try {
    Write-Host "Comprobando conexión a Internet..." -ForegroundColor Yellow
    if (-not (Test-Connection -Count 1 google.com -Quiet)) {
        throw "No hay conexión a Internet."
    }
    Write-Host "Conexión OK." -ForegroundColor Green
    Write-Host ""
}
catch {
    Write-Host ""
    Write-Host "========== ERROR ==========" -ForegroundColor Red
    Write-Host $_ -ForegroundColor Red
    Write-Host "===========================" -ForegroundColor Red
    Write-Host ""
    Pause
    exit
}

# 3. ACTUALIZAR WINGET
# ==========================================
if (Get-Command winget -ErrorAction SilentlyContinue) {
    Write-Host "Actualizando apps con Winget..." -ForegroundColor Cyan
    winget source update | Out-Null
    winget upgrade --all --accept-source-agreements --accept-package-agreements
}
else {
    Write-Warning "Winget no está instalado."
}

# 4. ACTUALIZAR MICROSOFT STORE
# ==========================================
Write-Host ""
Write-Host "Actualizando Microsoft Store..." -ForegroundColor Cyan
try {
    wsreset -i | Out-Null
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        winget upgrade --source msstore --all --accept-source-agreements --accept-package-agreements
    }
}
catch {
    Write-Warning "Error al actualizar Microsoft Store."
}

# 5. VERIFICAR PSWINDOWSUPDATE
# ==========================================
Write-Host ""
Write-Host "Verificando módulo PSWindowsUpdate..." -ForegroundColor Cyan

if (-not (Get-Module -ListAvailable -Name PSWindowsUpdate)) {
    Install-PackageProvider -Name NuGet -Force
    Install-Module PSWindowsUpdate -Force -Confirm:$false
}

Import-Module PSWindowsUpdate -ErrorAction Stop

# 6. WINDOWS UPDATE
# ==========================================
Write-Host ""
Write-Host "Buscando actualizaciones de Windows..." -ForegroundColor Cyan
$u = Get-WindowsUpdate

if ($u) {
    Install-WindowsUpdate -AcceptAll -AutoReboot:$false
}
else {
    Write-Host "No hay actualizaciones disponibles." -ForegroundColor Green
}

# 7. ESCANEO DE CONTROLADORES
# ==========================================
Write-Host ""
Write-Host "Escaneando controladores..." -ForegroundColor Cyan
pnputil /scan-devices | Out-Null

# 8. REPARACIÓN DEL SISTEMA
# ==========================================
Write-Host ""
Write-Host "===== REPARACIÓN DE ARCHIVOS DEL SISTEMA =====" -ForegroundColor Yellow

Write-Host ""
Write-Host "[1/4] Ejecutando: sfc /scannow" -ForegroundColor Cyan
sfc /scannow

Write-Host ""
Write-Host "[2/4] Ejecutando: DISM /Online /Cleanup-Image /CheckHealth" -ForegroundColor Cyan
DISM /Online /Cleanup-Image /CheckHealth

Write-Host ""
Write-Host "[3/4] Ejecutando: DISM /Online /Cleanup-Image /ScanHealth" -ForegroundColor Cyan
DISM /Online /Cleanup-Image /ScanHealth

Write-Host ""
Write-Host "[4/4] Ejecutando: DISM /Online /Cleanup-Image /RestoreHealth" -ForegroundColor Cyan
DISM /Online /Cleanup-Image /RestoreHealth

# 9. LIMPIEZA AVANZADA DEL SISTEMA
# ==========================================
Write-Host ""
Write-Host "===== LIMPIEZA AVANZADA DEL SISTEMA =====" -ForegroundColor Yellow

try {
    # Vaciar temporales del usuario
    Write-Host "Limpiando archivos temporales del usuario..." -ForegroundColor Cyan
    if (Test-Path $env:TEMP) {
        Get-ChildItem $env:TEMP -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }

    # Vaciar temporales de Windows
    Write-Host "Limpiando carpeta Temp de Windows..." -ForegroundColor Cyan
    if (Test-Path "C:\Windows\Temp") {
        Get-ChildItem "C:\Windows\Temp" -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }

    # Limpiar Prefetch
    Write-Host "Limpiando Prefetch..." -ForegroundColor Cyan
    if (Test-Path "C:\Windows\Prefetch") {
        Get-ChildItem "C:\Windows\Prefetch" -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }

    # Limpiar caché de Windows Update
    Write-Host "Limpiando caché de Windows Update..." -ForegroundColor Cyan
    Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
    Stop-Service bits -Force -ErrorAction SilentlyContinue

    if (Test-Path "C:\Windows\SoftwareDistribution\Download") {
        Get-ChildItem "C:\Windows\SoftwareDistribution\Download" -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }

    Start-Service wuauserv -ErrorAction SilentlyContinue
    Start-Service bits -ErrorAction SilentlyContinue

    # Limpiar cola de impresión
    Write-Host "Limpiando cola de impresión..." -ForegroundColor Cyan
    Stop-Service spooler -Force -ErrorAction SilentlyContinue

    if (Test-Path "C:\Windows\System32\spool\PRINTERS") {
        Get-ChildItem "C:\Windows\System32\spool\PRINTERS" -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }

    Start-Service spooler -ErrorAction SilentlyContinue

    # Vaciar papelera de reciclaje
    Write-Host "Vaciando papelera de reciclaje..." -ForegroundColor Cyan
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue

    # Limpieza del almacén de componentes WinSxS
    Write-Host "Limpiando almacén de componentes de Windows..." -ForegroundColor Cyan
    DISM /Online /Cleanup-Image /StartComponentCleanup

    # Limpieza clásica de disco
    Write-Host "Ejecutando Liberador de espacio..." -ForegroundColor Cyan
    cleanmgr /verylowdisk

    # Limpiar caché DNS
    Write-Host "Vaciando caché DNS..." -ForegroundColor Cyan
    ipconfig /flushdns | Out-Null

    # Eliminar logs antiguos de CBS
    Write-Host "Eliminando logs temporales antiguos..." -ForegroundColor Cyan
    if (Test-Path "C:\Windows\Logs\CBS") {
        Get-ChildItem "C:\Windows\Logs\CBS\*.log" -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    }

    Write-Host ""
    Write-Host "Limpieza del sistema finalizada correctamente." -ForegroundColor Green
}
catch {
    Write-Warning "No se pudieron limpiar algunos elementos del sistema."
}

# 10. OPTIMIZACIÓN DE UNIDADES
# ==========================================
Write-Host ""
Write-Host "===== OPTIMIZACIÓN DE DISCOS =====" -ForegroundColor Yellow

try {
    $drives = Get-Volume | Where-Object {
        $_.DriveLetter -and $_.DriveType -eq "Fixed"
    }

    foreach ($drive in $drives) {
        $letter = $drive.DriveLetter
        Write-Host ("Optimizando unidad {0}: ..." -f $letter) -ForegroundColor Cyan
        Optimize-Volume -DriveLetter $letter -Verbose
    }
}
catch {
    Write-Warning "No se pudieron optimizar algunas unidades."
}

Write-Host ""
Write-Host "===== PROCESO COMPLETADO =====" -ForegroundColor Green
Write-Host "Se recomienda reiniciar el equipo para aplicar todos los cambios." -ForegroundColor Yellow
Pause
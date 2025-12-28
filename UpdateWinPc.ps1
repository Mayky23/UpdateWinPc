# ================================
# ACTUALIZADOR AVANZADO DE WINDOWS
# ================================

# 1. COMPROBAR ADMINISTRADOR
# ================================
if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(`
    [Security.Principal.WindowsBuiltInRole] "Administrator"))
{
    Write-Host "`n[ERROR] Este script debe ejecutarse como ADMINISTRADOR." -ForegroundColor Red
    Write-Host "Clic derecho + Ejecutar con PowerShell como administrador.`n"
    exit
}

Write-Host "`n===== PREPARANDO SCRIPT =====`n"

# 2. COMPROBAR CONEXIÓN A INTERNET
# ================================
try {
    Write-Host "Comprobando conexion a Internet..." -ForegroundColor Yellow
    if (-not (Test-Connection -Count 1 google.com -Quiet)) {
        throw "No hay conexion a Internet."
    }
}
catch {
    Write-Host "`n========== ERROR ==========" -ForegroundColor Red
    Write-Host $_ -ForegroundColor Red
    Write-Host "============================`n" -ForegroundColor Red
    Pause
    exit
}

# 3. ACTUALIZAR WINGET
# ================================
if (Get-Command winget -ErrorAction SilentlyContinue) {
    Write-Host "`nActualizando apps con Winget..." -ForegroundColor Cyan
    winget source update | Out-Null
    winget upgrade --all --accept-source-agreements --accept-package-agreements
}
else {
    Write-Warning "Winget no instalado."
}

# 4. ACTUALIZAR MICROSOFT STORE
# ================================
Write-Host "`nActualizando Microsoft Store..." -ForegroundColor Cyan
try {
    wsreset -i | Out-Null
    winget upgrade --source msstore --all --accept-source-agreements --accept-package-agreements
}
catch {
    Write-Warning "Error actualizando Store."
}

# 5. PSWINDOWSUPDATE
# ================================
Write-Host "`nVerificando PSWindowsUpdate..." -ForegroundColor Cyan

if (!(Get-Module -ListAvailable -Name PSWindowsUpdate)) {
    Install-PackageProvider -Name NuGet -Force -ErrorAction SilentlyContinue
    Install-Module PSWindowsUpdate -Force -Confirm:$false -ErrorAction SilentlyContinue
}
Import-Module PSWindowsUpdate -ErrorAction Stop

# 6. WINDOWS UPDATE
# ================================
Write-Host "`nBuscando actualizaciones de Windows..." -ForegroundColor Cyan
$u = Get-WindowsUpdate -ErrorAction SilentlyContinue
if ($u) {
    Install-WindowsUpdate -AcceptAll -AutoReboot:$false -ErrorAction SilentlyContinue
}
else {
    Write-Host "No hay actualizaciones." -ForegroundColor Green
}

# 7. ESCANEO DE CONTROLADORES
# ================================
Write-Host "`nEscaneando controladores..." -ForegroundColor Cyan
pnputil /scan-devices | Out-Null

# 8. LIMPIEZA DEL SISTEMA
# ================================
Write-Host "`nLimpieza del sistema..." -ForegroundColor Cyan

try {
    Cleanmgr /verylowdisk
    Remove-Item "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "C:\Windows\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
}
catch {
    Write-Warning "No se pudieron limpiar algunas carpetas."
}

Write-Host "`n===== PROCESO COMPLETADO =====" -ForegroundColor Green
Pause

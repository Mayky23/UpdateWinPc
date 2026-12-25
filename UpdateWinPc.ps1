<#
.SYNOPSIS
    Actualiza, repara, limpia y optimiza Windows 10/11.

.DESCRIPTION
    Ejecuta los pasos uno a uno. Si uno falla, continúa con el siguiente y lo
    indica en el resumen final. Guarda un registro de todo lo que ha hecho.

    No borra la papelera ni la cola de impresión si no se pide expresamente.

.PARAMETER SinReparacion
    Omite la reparación de archivos del sistema (DISM y SFC), que es lo que más tarda.

.PARAMETER SinLimpieza
    Omite la limpieza de temporales y cachés.

.PARAMETER SinOptimizacion
    Omite la optimización de los discos.

.PARAMETER VaciarPapelera
    Vacía la papelera de reciclaje. No se puede deshacer.

.PARAMETER VaciarColaImpresion
    Borra los trabajos de impresión pendientes.

.EXAMPLE
    .\UpdateWinPc.ps1

.EXAMPLE
    .\UpdateWinPc.ps1 -SinReparacion -VaciarPapelera
#>
[CmdletBinding()]
param(
    [switch]$SinReparacion,
    [switch]$SinLimpieza,
    [switch]$SinOptimizacion,
    [switch]$VaciarPapelera,
    [switch]$VaciarColaImpresion
)

$Version = '1.3'
$DiasTemporales = 1    # No se tocan los temporales más recientes: pueden estar en uso.
$DiasRegistros = 30
$CodigoSalida = 0
$Resultados = New-Object System.Collections.Generic.List[object]

# winget devuelve este código cuando no hay nada que actualizar.
$WingetSinActualizaciones = -1978335189
# DISM y pnputil: correcto, pero hace falta reiniciar.
$ExitoConReinicio = 3010


# ==========================================
# FUNCIONES DE APOYO
# ==========================================
function Write-Seccion([string]$Texto) {
    Write-Host ''
    Write-Host "===== $Texto =====" -ForegroundColor Yellow
}

function Invoke-Paso {
    <# Ejecuta un paso, muestra si ha fallado y lo apunta para el resumen. #>
    param([string]$Nombre, [scriptblock]$Accion)

    Write-Host ''
    Write-Host "$Nombre..." -ForegroundColor Cyan
    $estado = 'OK'
    $detalle = ''
    try {
        # Sin tuberías: así winget y sfc muestran su progreso directamente en la consola.
        & $Accion
    }
    catch {
        $estado = 'ERROR'
        $detalle = $_.Exception.Message
        Write-Warning "$Nombre`: $detalle"
    }
    $Resultados.Add([pscustomobject]@{ Paso = $Nombre; Estado = $estado; Detalle = $detalle })
}

function Add-Omitido([string]$Nombre, [string]$Motivo) {
    Write-Host ''
    Write-Host "$Nombre`: omitido. $Motivo" -ForegroundColor DarkGray
    $Resultados.Add([pscustomobject]@{ Paso = $Nombre; Estado = 'OMITIDO'; Detalle = $Motivo })
}

function Invoke-Programa {
    <# Ejecuta un programa externo y lanza un error si no termina bien. #>
    param([string]$Programa, [string[]]$Argumentos, [int[]]$CodigosCorrectos = @(0))

    & $Programa @Argumentos
    if ($CodigosCorrectos -notcontains $LASTEXITCODE) {
        throw "$Programa ha terminado con el código $LASTEXITCODE."
    }
}

function Test-Administrador {
    $identidad = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal $identidad
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-Internet {
    # Es la misma comprobación que usa Windows. Un ping falla en redes que bloquean ICMP.
    try {
        $respuesta = Invoke-WebRequest 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 15
        return $respuesta.StatusCode -eq 200
    }
    catch {
        return $false
    }
}

function Test-ReinicioPendiente {
    $claves = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    )
    foreach ($clave in $claves) {
        if (Test-Path $clave) { return $true }
    }
    return $false
}

function Remove-Antiguo {
    <#
        Borra lo que hay dentro de una carpeta y lleva más de $Dias sin modificarse.
        No entra en enlaces ni junctions, así que nunca sale de la carpeta indicada.
        Lo que está en uso se deja. Devuelve los bytes liberados.
    #>
    param([string]$Ruta, [double]$Dias = 0, [string]$Filtro = '*')

    if (-not $Ruta -or -not (Test-Path -LiteralPath $Ruta)) { return [long]0 }
    $limite = (Get-Date).AddDays(-$Dias)
    [long]$liberado = 0

    foreach ($elemento in @(Get-ChildItem -LiteralPath $Ruta -Force -ErrorAction SilentlyContinue)) {
        $esEnlace = $elemento.Attributes -band [IO.FileAttributes]::ReparsePoint
        if ($elemento.PSIsContainer) {
            if ($esEnlace) { continue }
            $modificada = $elemento.LastWriteTime    # Se lee antes: borrar dentro la cambia.
            $liberado += Remove-Antiguo -Ruta $elemento.FullName -Dias $Dias -Filtro $Filtro
            $vacia = -not (Get-ChildItem -LiteralPath $elemento.FullName -Force -ErrorAction SilentlyContinue)
            if ($Filtro -eq '*' -and $vacia -and $modificada -le $limite) {
                Remove-Item -LiteralPath $elemento.FullName -Force -ErrorAction SilentlyContinue
            }
        }
        elseif ($elemento.Name -like $Filtro -and $elemento.LastWriteTime -le $limite) {
            $bytes = if ($esEnlace) { 0 } else { $elemento.Length }
            Remove-Item -LiteralPath $elemento.FullName -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath $elemento.FullName)) { $liberado += $bytes }
        }
    }
    return $liberado
}

function Format-Tamano([long]$Bytes) {
    if ($Bytes -ge 1GB) { return '{0:N1} GB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N1} MB' -f ($Bytes / 1MB) }
    return '{0:N0} KB' -f ($Bytes / 1KB)
}

function Invoke-SinServicio {
    <# Para los servicios, ejecuta la acción y vuelve a arrancar los que estaban en marcha. #>
    param([string[]]$Servicios, [scriptblock]$Accion)

    $activos = @(Get-Service -Name $Servicios -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' })
    try {
        foreach ($servicio in $activos) { Stop-Service -Name $servicio.Name -Force -ErrorAction Stop }
        & $Accion
    }
    finally {
        foreach ($servicio in $activos) { Start-Service -Name $servicio.Name -ErrorAction SilentlyContinue }
    }
}


# ==========================================
# PASOS
# ==========================================
function Update-Aplicacion {
    Write-Seccion 'APLICACIONES'

    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Invoke-Paso 'Actualizar aplicaciones con winget' {
            Invoke-Programa winget @('source', 'update')
            Invoke-Programa winget @(
                'upgrade', '--all', '--silent', '--accept-source-agreements', '--accept-package-agreements'
            ) -CodigosCorrectos 0, $WingetSinActualizaciones
        }
    }
    else {
        Add-Omitido 'Actualizar aplicaciones con winget' 'winget no está instalado.'
    }

    Invoke-Paso 'Buscar actualizaciones de Microsoft Store' {
        $espacio = 'root\cimv2\mdm\dmmap'
        $clase = 'MDM_EnterpriseModernAppManagement_AppManagement01'
        Get-CimInstance -Namespace $espacio -ClassName $clase -ErrorAction Stop |
            Invoke-CimMethod -MethodName UpdateScanMethod -ErrorAction Stop | Out-Null
        Write-Host 'La Store las descarga e instala en segundo plano.'
    }
}

function Update-Sistema {
    Write-Seccion 'WINDOWS UPDATE'

    Invoke-Paso 'Instalar actualizaciones de Windows' {
        if (-not (Get-Module -ListAvailable -Name PSWindowsUpdate)) {
            Write-Host 'Instalando el módulo PSWindowsUpdate...'
            if ($PSVersionTable.PSVersion.Major -lt 6) {
                # PowerShell 5.1 no usa TLS 1.2 por defecto, y PowerShell Gallery lo exige.
                [Net.ServicePointManager]::SecurityProtocol =
                    [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
                Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -ErrorAction Stop | Out-Null
            }
            Install-Module PSWindowsUpdate -Force -Confirm:$false -ErrorAction Stop
        }
        Import-Module PSWindowsUpdate -ErrorAction Stop

        $pendientes = @(Get-WindowsUpdate -ErrorAction Stop)
        if ($pendientes.Count -eq 0) {
            Write-Host 'No hay actualizaciones pendientes.' -ForegroundColor Green
            return
        }
        Install-WindowsUpdate -AcceptAll -IgnoreReboot -ErrorAction Stop
    }

    Invoke-Paso 'Buscar cambios de hardware y controladores' {
        Invoke-Programa pnputil @('/scan-devices') -CodigosCorrectos 0, $ExitoConReinicio
    }
}

function Repair-Sistema {
    Write-Seccion 'REPARACIÓN DEL SISTEMA'

    # Primero DISM: repara el almacén del que SFC saca los archivos buenos.
    Invoke-Paso 'Reparar la imagen de Windows (DISM)' {
        Invoke-Programa dism @('/Online', '/Cleanup-Image', '/RestoreHealth') -CodigosCorrectos 0, $ExitoConReinicio
    }
    Invoke-Paso 'Comprobar los archivos del sistema (SFC)' {
        sfc /scannow
    }
}

function Clear-Sistema {
    Write-Seccion 'LIMPIEZA'

    $reinicioPendiente = Test-ReinicioPendiente
    $motivoReinicio = 'Hay un reinicio pendiente. Vuelve a ejecutarlo después de reiniciar.'

    Invoke-Paso 'Limpiar archivos temporales' {
        $bytes = Remove-Antiguo -Ruta $env:TEMP -Dias $DiasTemporales
        $bytes += Remove-Antiguo -Ruta (Join-Path $env:SystemRoot 'Temp') -Dias $DiasTemporales
        Write-Host "Liberado: $(Format-Tamano $bytes)"
    }

    Invoke-Paso 'Limpiar registros antiguos de mantenimiento' {
        # CBS.log es el informe de SFC: solo se borran los que Windows ya ha archivado.
        $bytes = Remove-Antiguo -Ruta (Join-Path $env:SystemRoot 'Logs\CBS') -Dias $DiasRegistros -Filtro 'CbsPersist_*'
        Write-Host "Liberado: $(Format-Tamano $bytes)"
    }

    if ($reinicioPendiente) {
        Add-Omitido 'Limpiar la caché de Windows Update' $motivoReinicio
        Add-Omitido 'Limpiar el almacén de componentes' $motivoReinicio
    }
    else {
        Invoke-Paso 'Limpiar la caché de Windows Update' {
            Invoke-SinServicio -Servicios wuauserv, bits -Accion {
                $bytes = Remove-Antiguo -Ruta (Join-Path $env:SystemRoot 'SoftwareDistribution\Download')
                Write-Host "Liberado: $(Format-Tamano $bytes)"
            }
        }
        Invoke-Paso 'Limpiar el almacén de componentes' {
            Invoke-Programa dism @('/Online', '/Cleanup-Image', '/StartComponentCleanup') `
                -CodigosCorrectos 0, $ExitoConReinicio
        }
    }

    Invoke-Paso 'Vaciar la caché DNS' { Clear-DnsClientCache -ErrorAction Stop }

    if ($VaciarPapelera) {
        Invoke-Paso 'Vaciar la papelera' { Clear-RecycleBin -Force -ErrorAction Stop }
    }
    if ($VaciarColaImpresion) {
        Invoke-Paso 'Vaciar la cola de impresión' {
            Invoke-SinServicio -Servicios Spooler -Accion {
                Remove-Antiguo -Ruta (Join-Path $env:SystemRoot 'System32\spool\PRINTERS') | Out-Null
            }
        }
    }
}

function Optimize-Disco {
    Write-Seccion 'OPTIMIZACIÓN DE DISCOS'

    $unidades = @(Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' })
    foreach ($unidad in $unidades) {
        # Windows elige solo: TRIM en los SSD, desfragmentar en los HDD.
        Invoke-Paso "Optimizar la unidad $($unidad.DriveLetter):" {
            Optimize-Volume -DriveLetter $unidad.DriveLetter -ErrorAction Stop
        }
    }
}

function Show-Resumen {
    Write-Seccion 'RESUMEN'
    $colores = @{ OK = 'Green'; ERROR = 'Red'; OMITIDO = 'DarkGray' }
    foreach ($resultado in $Resultados) {
        $linea = '{0,-8} {1}' -f $resultado.Estado, $resultado.Paso
        if ($resultado.Detalle) { $linea += " - $($resultado.Detalle)" }
        Write-Host $linea -ForegroundColor $colores[$resultado.Estado]
    }
}


# ==========================================
# PROGRAMA PRINCIPAL
# ==========================================
function Invoke-Principal {
    Write-Host ''
    Write-Host "===== UpdateWinPc v$Version By: Mayky =====" -ForegroundColor Green

    if (-not (Test-Administrador)) {
        Write-Host ''
        Write-Host '[ERROR] Este script debe ejecutarse como ADMINISTRADOR.' -ForegroundColor Red
        Write-Host 'Clic derecho en PowerShell > Ejecutar como administrador.' -ForegroundColor Red
        $script:CodigoSalida = 1
        return
    }

    $carpeta = Join-Path $env:ProgramData 'UpdateWinPc'
    $registro = Join-Path $carpeta ('{0:yyyyMMdd-HHmmss}.log' -f (Get-Date))
    New-Item -ItemType Directory -Path $carpeta -Force | Out-Null
    try { Start-Transcript -Path $registro | Out-Null } catch { $registro = $null }

    try {
        if (Test-Internet) {
            Update-Aplicacion
            Update-Sistema
        }
        else {
            Write-Warning 'No hay conexión a Internet: se omiten las actualizaciones.'
            Add-Omitido 'Actualizaciones' 'No hay conexión a Internet.'
        }
        if (-not $SinReparacion) { Repair-Sistema }
        if (-not $SinLimpieza) { Clear-Sistema }
        if (-not $SinOptimizacion) { Optimize-Disco }

        Show-Resumen
        Write-Host ''
        if (Test-ReinicioPendiente) {
            Write-Host 'Reinicia el equipo para terminar de aplicar los cambios.' -ForegroundColor Yellow
        }
        else {
            Write-Host 'Proceso completado. No hace falta reiniciar.' -ForegroundColor Green
        }
        if ($registro) { Write-Host "Registro: $registro" }
    }
    finally {
        if ($registro) { Stop-Transcript | Out-Null }
    }

    if ($Resultados.Estado -contains 'ERROR') { $script:CodigoSalida = 1 }
}

# Al cargarlo con '. .\UpdateWinPc.ps1' (lo hacen las pruebas) solo se definen las funciones.
if ($MyInvocation.InvocationName -ne '.') {
    Invoke-Principal
    if ([Environment]::UserInteractive) { Read-Host 'Pulsa Intro para salir' | Out-Null }
    exit $CodigoSalida
}

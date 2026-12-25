<#
    Pruebas de UpdateWinPc. Necesitan Pester 5:

        Install-Module Pester -MinimumVersion 5.0 -Force -SkipPublisherCheck
        Invoke-Pester .\tests

    No actualizan ni limpian el equipo: los comandos de Windows se sustituyen
    por versiones falsas y los borrados se hacen en una carpeta temporal.
#>
BeforeAll {
    # Comandos que solo existen en Windows, para poder ejecutar las pruebas en cualquier sistema.
    function winget { }
    function dism { }
    function sfc { }
    function pnputil { }
    function Get-Service { param($Name) }
    function Stop-Service { param($Name, [switch]$Force) }
    function Start-Service { param($Name) }
    function Clear-RecycleBin { param([switch]$Force) }
    function Clear-DnsClientCache { }
    function Get-CimInstance { param($Namespace, $ClassName) }
    function Get-Volume { }
    function Optimize-Volume { param($DriveLetter) }

    . (Join-Path $PSScriptRoot '../UpdateWinPc.ps1')
    Mock Write-Host { }
    Mock Write-Warning { }

    function New-Archivo([string]$Ruta, [int]$Dias, [int]$Bytes = 100) {
        New-Item -ItemType Directory -Path (Split-Path $Ruta) -Force | Out-Null
        [IO.File]::WriteAllBytes($Ruta, (New-Object byte[] $Bytes))
        (Get-Item -LiteralPath $Ruta -Force).LastWriteTime = (Get-Date).AddDays(-$Dias)
    }
}

Describe 'Remove-Antiguo' {
    BeforeEach {
        $raiz = Join-Path $TestDrive ([guid]::NewGuid())
        New-Item -ItemType Directory $raiz | Out-Null
    }

    It 'borra lo antiguo, conserva lo reciente y cuenta lo liberado' {
        New-Archivo "$raiz/viejo.tmp" 5 300
        New-Archivo "$raiz/sub/viejo.tmp" 5 200
        New-Archivo "$raiz/sub/nuevo.tmp" 0
        Remove-Antiguo -Ruta $raiz -Dias 1 | Should -Be 500
        Test-Path "$raiz/viejo.tmp" | Should -BeFalse
        Test-Path "$raiz/sub/nuevo.tmp" | Should -BeTrue
    }

    It 'quita las carpetas antiguas que se quedan vacías' {
        New-Archivo "$raiz/a/viejo.tmp" 5
        (Get-Item "$raiz/a").LastWriteTime = (Get-Date).AddDays(-5)
        Remove-Antiguo -Ruta $raiz -Dias 1 | Out-Null
        Test-Path "$raiz/a" | Should -BeFalse
        Test-Path $raiz | Should -BeTrue
    }

    It 'no sale de la carpeta a través de un enlace' {
        $fuera = Join-Path $TestDrive 'documentos'
        New-Archivo "$fuera/importante.txt" 50
        New-Item -ItemType SymbolicLink -Path "$raiz/enlace" -Target $fuera | Out-Null
        Remove-Antiguo -Ruta $raiz | Out-Null
        Test-Path "$fuera/importante.txt" | Should -BeTrue
    }

    It 'con filtro solo borra lo que coincide' {
        New-Archivo "$raiz/CBS.log" 90
        New-Archivo "$raiz/CbsPersist_2025.cab" 90
        Remove-Antiguo -Ruta $raiz -Dias 30 -Filtro 'CbsPersist_*' | Out-Null
        Test-Path "$raiz/CBS.log" | Should -BeTrue
        Test-Path "$raiz/CbsPersist_2025.cab" | Should -BeFalse
    }

    It 'no falla si la carpeta no existe o la ruta está vacía' {
        Remove-Antiguo -Ruta "$raiz/nada" | Should -Be 0
        Remove-Antiguo -Ruta '' | Should -Be 0
    }
}

Describe 'Invoke-Paso' {
    BeforeEach { $Resultados.Clear() }

    It 'apunta el error y deja seguir' {
        Invoke-Paso 'Falla' { throw 'sin permiso' }
        Invoke-Paso 'Funciona' { }
        $Resultados.Estado | Should -Be @('ERROR', 'OK')
        $Resultados[0].Detalle | Should -Be 'sin permiso'
    }
}

Describe 'Invoke-Programa' {
    It 'distingue los códigos de salida correctos' {
        $pwsh = (Get-Process -Id $PID).Path
        { Invoke-Programa $pwsh '-NoProfile', '-Command', 'exit 0' } | Should -Not -Throw
        { Invoke-Programa $pwsh '-NoProfile', '-Command', 'exit 10' } | Should -Throw '*código 10*'
        { Invoke-Programa $pwsh '-NoProfile', '-Command', 'exit 10' -CodigosCorrectos 0, 10 } | Should -Not -Throw
    }
}

Describe 'Invoke-SinServicio' {
    BeforeEach {
        Mock Get-Service { [pscustomobject]@{ Name = 'wuauserv'; Status = 'Running' }, [pscustomobject]@{ Name = 'bits'; Status = 'Stopped' } }
        Mock Stop-Service { }
        Mock Start-Service { }
    }

    It 'vuelve a arrancar solo lo que estaba en marcha, aunque falle la acción' {
        { Invoke-SinServicio -Servicios wuauserv, bits -Accion { throw 'fallo' } } | Should -Throw 'fallo'
        Should -Invoke Start-Service -Times 1 -Exactly -ParameterFilter { $Name -eq 'wuauserv' }
        Should -Invoke Start-Service -Times 0 -Exactly -ParameterFilter { $Name -eq 'bits' }
    }
}

Describe 'Clear-Sistema' {
    BeforeEach {
        $Resultados.Clear()
        $env:SystemRoot = Join-Path $TestDrive 'Windows'
        $env:TEMP = Join-Path $TestDrive 'Temp'
        Mock Invoke-Programa { }
        Mock Clear-RecycleBin { }
        Mock Clear-DnsClientCache { }
        Mock Get-Service { }
    }

    It 'no toca la papelera ni la cola de impresión si no se pide' {
        Mock Test-ReinicioPendiente { $false }
        New-Archivo "$env:SystemRoot/System32/spool/PRINTERS/trabajo.spl" 9
        Clear-Sistema
        Should -Invoke Clear-RecycleBin -Times 0 -Exactly
        Test-Path "$env:SystemRoot/System32/spool/PRINTERS/trabajo.spl" | Should -BeTrue
        $Resultados.Estado | Should -Not -Contain 'ERROR'
    }

    It 'vacía la papelera cuando se pide' {
        Mock Test-ReinicioPendiente { $false }
        $VaciarPapelera = $true
        Clear-Sistema
        Should -Invoke Clear-RecycleBin -Times 1 -Exactly
    }

    It 'con un reinicio pendiente deja en paz Windows Update y DISM' {
        Mock Test-ReinicioPendiente { $true }
        New-Archivo "$env:SystemRoot/SoftwareDistribution/Download/kb.cab" 9
        Clear-Sistema
        Should -Invoke Invoke-Programa -Times 0 -Exactly
        Test-Path "$env:SystemRoot/SoftwareDistribution/Download/kb.cab" | Should -BeTrue
        @($Resultados.Estado -eq 'OMITIDO').Count | Should -Be 2
    }
}

Describe 'Invoke-Principal' {
    BeforeEach {
        $Resultados.Clear()
        $CodigoSalida = 0
        $env:ProgramData = Join-Path $TestDrive 'ProgramData'
        Mock Start-Transcript { }
        Mock Stop-Transcript { }
        Mock Test-Administrador { $true }
        Mock Test-ReinicioPendiente { $false }
        foreach ($paso in 'Update-Aplicacion', 'Update-Sistema', 'Repair-Sistema', 'Clear-Sistema', 'Optimize-Disco') {
            Mock $paso { }
        }
    }

    It 'sin conexión omite las actualizaciones pero hace el resto' {
        Mock Test-Internet { $false }
        Invoke-Principal
        Should -Invoke Update-Sistema -Times 0 -Exactly
        Should -Invoke Clear-Sistema -Times 1 -Exactly
    }

    It 'sin permisos de administrador no hace nada' {
        Mock Test-Administrador { $false }
        Mock Test-Internet { $true }
        Invoke-Principal
        foreach ($paso in 'Update-Aplicacion', 'Repair-Sistema', 'Clear-Sistema') {
            Should -Invoke $paso -Times 0 -Exactly
        }
    }
}

# =================================================================
#  Modulo-Software
#
#  CONTENIDO   : Show-SoftwareMenu
#  PROPOSITO   : Recomendar UniGetUI o instalarlo mediante Winget.
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                 : registro de eventos de la suite.
#    - Invoke-AegisNativeProcess : ejecucion controlada de procesos nativos.
#    - Write-AegisMenuHeading    : encabezado visual de los menus.
#    - Show-AegisConsoleMenu    : selector de opciones de consola.
#
#  CARGA       : . "$PSScriptRoot\Modulo-Software.ps1"
#
#  NO modificar la firma Show-SoftwareMenu; el nucleo la invoca por nombre.
# =================================================================
# Copyright (C) 2026 SOFTMAXTER
#
# DUAL LICENSING NOTICE:
# This software is dual-licensed. By default, Aegis Phoenix Suite is
# distributed under the GNU General Public License v3.0 (GPLv3).
#
# 1. OPEN SOURCE (GPLv3):
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details: <https://www.gnu.org/licenses/>.
#
# 2. COMMERCIAL LICENSE:
# If you wish to integrate this software into a proprietary/commercial product,
# distribute it without revealing your source code, or require commercial
# support, you must obtain a commercial license from the original author.
#
# Please contact softmaxter@hotmail.com for commercial licensing inquiries.
# =================================================================

$script:AegisUniGetUIUrl = 'https://devolutions.net/unigetui/'
$script:AegisUniGetUIPackageId = 'Devolutions.UniGetUI'

function Get-AegisWingetExecutable {
    [CmdletBinding()]
    param()

    $command = Get-Command -Name 'winget.exe' -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($command -and -not [string]::IsNullOrWhiteSpace([string]$command.Source)) {
        return [string]$command.Source
    }

    # Respaldo para instalaciones donde el alias de ejecucion se expone como winget.
    $command = Get-Command -Name 'winget' -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($command -and -not [string]::IsNullOrWhiteSpace([string]$command.Source)) {
        return [string]$command.Source
    }

    return $null
}

function Open-AegisUniGetUIWebsite {
    [CmdletBinding()]
    param()

    try {
        Start-Process -FilePath $script:AegisUniGetUIUrl -ErrorAction Stop | Out-Null
        Write-Log -LogLevel ACTION -Message "SOFTWARE: Se abrio el sitio oficial de UniGetUI: $script:AegisUniGetUIUrl"
        Write-Host "`n  Se abrio la pagina oficial de UniGetUI en tu navegador." -ForegroundColor Green
    }
    catch {
        Write-Log -LogLevel ERROR -Message "SOFTWARE: No se pudo abrir el sitio oficial de UniGetUI. $($_.Exception.Message)"
        Write-Host "`n  No fue posible abrir el navegador: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "  Puedes copiar esta direccion y abrirla manualmente:" -ForegroundColor Gray
        Write-Host "  $script:AegisUniGetUIUrl" -ForegroundColor Cyan
    }

    Read-Host "`nPresiona Enter para continuar..." | Out-Null
}

function Install-AegisUniGetUIWithWinget {
    [CmdletBinding()]
    param()

    $wingetPath = Get-AegisWingetExecutable
    if ([string]::IsNullOrWhiteSpace($wingetPath)) {
        Write-Log -LogLevel WARN -Message 'SOFTWARE: No se pudo instalar UniGetUI porque winget.exe no esta disponible.'
        Write-Host "`n  Windows Package Manager (winget) no esta disponible en este equipo." -ForegroundColor Yellow
        Write-Host "  Actualiza o instala 'Instalador de aplicacion' (App Installer) desde Microsoft Store." -ForegroundColor Gray
        Write-Host "  Tambien puedes usar la opcion 'Descargar UniGetUI' para visitar el sitio oficial." -ForegroundColor Gray
        Read-Host "`nPresiona Enter para continuar..." | Out-Null
        return
    }

    Write-Host "`n  Se ejecutara el siguiente comando:" -ForegroundColor Gray
    Write-Host '  winget install --exact --id Devolutions.UniGetUI --source winget' -ForegroundColor Cyan
    Write-Host "`n  Winget puede solicitar aceptar los acuerdos de origen y del instalador." -ForegroundColor Yellow

    Write-Log -LogLevel ACTION -Message 'SOFTWARE: Iniciando instalacion de UniGetUI con el comando exacto: winget install --exact --id Devolutions.UniGetUI --source winget'
    Write-Host "`n  Iniciando instalacion de UniGetUI..." -ForegroundColor Cyan
    Write-Host "  Sigue las indicaciones de Winget si solicita aceptar acuerdos." -ForegroundColor Gray

    try {
        $result = Invoke-AegisNativeProcess -FilePath $wingetPath -ArgumentList @(
            'install', '--exact', '--id', $script:AegisUniGetUIPackageId, '--source', 'winget'
        ) -TimeoutSeconds 3600 -ValidExitCodes @(0, 1641, 3010) -StreamOutput -NoThrow

        if ($result.TimedOut) {
            Write-Log -LogLevel ERROR -Message 'SOFTWARE: La instalacion de UniGetUI excedio el tiempo maximo de espera y el proceso fue detenido.'
            Write-Host "`n  La instalacion excedio el limite de tiempo y se detuvo." -ForegroundColor Red
        }
        elseif ($result.Succeeded) {
            if ($result.ExitCode -in @(1641, 3010)) {
                Write-Log -LogLevel INFO -Message "SOFTWARE: UniGetUI se instalo; el instalador solicito reiniciar el equipo (codigo $($result.ExitCode))."
                Write-Host "`n  UniGetUI se instalo correctamente. Es necesario reiniciar Windows para completar el proceso." -ForegroundColor Green
            }
            else {
                Write-Log -LogLevel INFO -Message 'SOFTWARE: UniGetUI se instalo correctamente mediante Winget.'
                Write-Host "`n  UniGetUI se instalo correctamente." -ForegroundColor Green
            }
        }
        else {
            Write-Log -LogLevel ERROR -Message "SOFTWARE: Winget no pudo instalar UniGetUI. Codigo de salida: $($result.ExitCode)."
            Write-Host "`n  Winget no pudo completar la instalacion. Codigo de salida: $($result.ExitCode)." -ForegroundColor Red
            Write-Host "  Revisa el mensaje de Winget anterior y vuelve a intentarlo." -ForegroundColor Gray
        }
    }
    catch {
        Write-Log -LogLevel ERROR -Message "SOFTWARE: Error al instalar UniGetUI con Winget. $($_.Exception.Message)"
        Write-Host "`n  Ocurrio un error al ejecutar Winget: $($_.Exception.Message)" -ForegroundColor Red
    }

    Read-Host "`nPresiona Enter para continuar..." | Out-Null
}

function Show-SoftwareMenu {
    [CmdletBinding()]
    param()

    Write-Log -LogLevel INFO -Message 'Usuario entro al menu de UniGetUI.'
    $items = @(
        @{
            Value = 'DOWNLOAD'
            Label = 'Descargar UniGetUI'
            Hint = 'Abrir la pagina oficial de Devolutions'
        }
        @{
            Value = 'INSTALL'
            Label = 'Instalar UniGetUI automaticamente'
            Hint = 'Instalar mediante Windows Package Manager (Winget)'
        }
    )
    $lastIndex = 0

    while ($true) {
        Clear-Host
        Write-AegisMenuHeading -Title 'UniGetUI: gestor de software' -Parent @('Aplicaciones y servicios', 'Instalar y actualizar software') -Context 'UniGetUI: gestor grafico para descubrir, instalar y actualizar aplicaciones.'
        Write-Host ''

        $choice = [string](Show-AegisConsoleMenu -Items $items -Panel -AllowBack -BackValue 'BACK' -DefaultIndex $lastIndex)
        switch ($choice) {
            'DOWNLOAD' {
                $lastIndex = 0
                Open-AegisUniGetUIWebsite
            }
            'INSTALL' {
                $lastIndex = 1
                Install-AegisUniGetUIWithWinget
            }
            'BACK' { return }
        }
    }
}

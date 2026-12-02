<#
.SYNOPSIS
    Suite de optimizacion, gestion, seguridad y diagnostico para Windows 11 y 10.
.DESCRIPTION
    Aegis Phoenix Suite v5 by SOFTMAXTER es la herramienta PowerShell. Con una estructura de submenus y una
    logica de verificacion inteligente, permite maximizar el rendimiento, reforzar la seguridad, gestionar
    software y drivers, y personalizar la experiencia de usuario.
    Requiere ejecucion como Administrador.
.AUTHOR
    SOFTMAXTER
.VERSION
    4.9.7

# ==============================================================================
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
# ==============================================================================

#>

$script:Version = "4.9.7"
$script:AegisScriptRoot = $PSScriptRoot
$script:logDir = $null
$script:logFile = $null
$Script:SingleInstanceMutex = $null
$Script:SingleInstanceMutexOwned = $false

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
try { [System.Windows.Forms.Application]::EnableVisualStyles() } catch {}
try {
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]::Tls12
} catch {}

function Write-Log {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateSet('INFO', 'ACTION', 'WARN', 'ERROR')]
        [string]$LogLevel,

        [Parameter(Mandatory=$true)]
        [string]$Message
    )

    # Si fallo la inicializacion del log y la variable es nula, salimos silenciosamente
    if ([string]::IsNullOrWhiteSpace($script:logFile)) { return }

    try {
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
        "[$timestamp] [$LogLevel] - $Message" | Out-File -LiteralPath $script:logFile -Append -Encoding utf8
    }
    catch {
        Write-Warning "No se pudo escribir en el archivo de log: $_"
    }
}

function Initialize-AegisLogSession {
    [CmdletBinding()]
    param(
        [string]$LogDir,
        [ValidateRange(1, 1024)][int]$MaxLogSizeMB = 5
    )

    try {
        if ([string]::IsNullOrWhiteSpace($LogDir)) {
            $baseScriptRoot = if (-not [string]::IsNullOrWhiteSpace($script:AegisScriptRoot)) {
                $script:AegisScriptRoot
            } elseif (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
                $PSScriptRoot
            } else {
                $PWD.Path
            }
            $parentDir = Split-Path -Parent $baseScriptRoot
            $LogDir = Join-Path -Path $parentDir -ChildPath "Logs"
        }

        $script:logDir = $LogDir
        if (-not (Test-Path -LiteralPath $script:logDir -PathType Container)) {
            New-Item -Path $script:logDir -ItemType Directory -Force -ErrorAction Stop | Out-Null
        }

        $script:logFile = Join-Path -Path $script:logDir -ChildPath "Registro.log"

        # --- LOGICA DE ROTACION (Se ejecuta SOLO al abrir Aegis Phoenix Suite) ---
        if (Test-Path -LiteralPath $script:logFile -PathType Leaf) {
            $logItem = Get-Item -LiteralPath $script:logFile -ErrorAction Stop

            # Si supera el limite, rotamos el archivo antes de iniciar la sesion
            if ($logItem.Length -gt ($MaxLogSizeMB * 1MB)) {
                Write-Host "Realizando mantenimiento del archivo de Log..." -ForegroundColor Gray
                $oldLogFile = Join-Path -Path $script:logDir -ChildPath "Registro_old.log"

                # Sobrescribe el backup viejo con el log grande actual y empieza uno nuevo
                Move-Item -LiteralPath $script:logFile -Destination $oldLogFile -Force -ErrorAction Stop
            }
        }
        return $true
    }
    catch {
        Write-Warning "No se pudo crear o rotar el directorio de Logs. El registro de eventos se desactivara. Error: $($_.Exception.Message)"
        $script:logFile = $null
        return $false
    }
}

function Release-SingleInstanceMutex {
    $mutex = $Script:SingleInstanceMutex
    try {
        if ($null -ne $mutex -and $Script:SingleInstanceMutexOwned) {
            $mutex.ReleaseMutex()
        }
    } catch {
        Write-Warning "No se pudo liberar el mutex de instancia unica: $($_.Exception.Message)"
    } finally {
        try {
            if ($null -ne $mutex) { $mutex.Dispose() }
        } catch {
            Write-Warning "No se pudo cerrar el mutex de instancia unica: $($_.Exception.Message)"
        } finally {
            $Script:SingleInstanceMutex = $null
            $Script:SingleInstanceMutexOwned = $false
        }
    }
}

function Write-AegisJsonAtomic {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]$InputObject,
        [Parameter(Mandatory=$true)][string]$Path,
        [ValidateRange(2, 100)][int]$Depth = 12
    )

    $directory = Split-Path -Parent $Path
    if ([string]::IsNullOrWhiteSpace($directory)) { throw "La ruta JSON no contiene un directorio valido." }
    if (-not (Test-Path -LiteralPath $directory)) {
        New-Item -Path $directory -ItemType Directory -Force -ErrorAction Stop | Out-Null
    }

    $tempPath = Join-Path $directory ((Split-Path -Leaf $Path) + '.' + [guid]::NewGuid().ToString('N') + '.tmp')
    try {
        $InputObject | ConvertTo-Json -Depth $Depth | Set-Content -LiteralPath $tempPath -Encoding UTF8 -ErrorAction Stop
        if (Test-Path -LiteralPath $Path) {
            $backupPath = "$Path.previous"
            [System.IO.File]::Replace($tempPath, $Path, $backupPath, $true)
        } else {
            [System.IO.File]::Move($tempPath, $Path)
        }
    } finally {
        if (Test-Path -LiteralPath $tempPath) {
            Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        }
    }
}

function ConvertTo-AegisNativeArgument {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Argument)

    if ($null -eq $Argument -or $Argument.Length -eq 0) { return '""' }
    if ($Argument -notmatch '[\s"]') { return $Argument }

    $builder = New-Object System.Text.StringBuilder
    [void]$builder.Append('"')
    $slashes = 0
    foreach ($character in $Argument.ToCharArray()) {
        if ($character -eq '\') {
            $slashes++
            continue
        }
        if ($character -eq '"') {
            [void]$builder.Append(('\' * (($slashes * 2) + 1)))
            [void]$builder.Append('"')
            $slashes = 0
            continue
        }
        if ($slashes -gt 0) {
            [void]$builder.Append(('\' * $slashes))
            $slashes = 0
        }
        [void]$builder.Append($character)
    }
    if ($slashes -gt 0) { [void]$builder.Append(('\' * ($slashes * 2))) }
    [void]$builder.Append('"')
    return $builder.ToString()
}

function Invoke-AegisNativeProcess {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)][string]$FilePath,
        [string[]]$ArgumentList = @(),
        [ValidateRange(0, 86400)][int]$TimeoutSeconds = 0,
        [int[]]$ValidExitCodes = @(0),
        [string]$WorkingDirectory,
        [switch]$StreamOutput,
        [switch]$NoThrow
    )

    $resolvedCommand = Get-Command -Name $FilePath -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $resolvedCommand -and -not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        throw "No se encontro el ejecutable requerido: $FilePath"
    }
    $resolvedPath = if ($resolvedCommand) { $resolvedCommand.Source } else { $FilePath }
    if ([string]::IsNullOrWhiteSpace($resolvedPath)) { $resolvedPath = $FilePath }

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $resolvedPath
    $startInfo.Arguments = (($ArgumentList | ForEach-Object { ConvertTo-AegisNativeArgument -Argument ([string]$_) }) -join ' ')
    $startInfo.UseShellExecute = $false
    # Para transmisión directa, el proceso debe permanecer unido a la consola
    # de Aegis; en modo capturado se mantiene completamente oculto.
    $startInfo.CreateNoWindow = -not $StreamOutput
    # Con StreamOutput el proceso hereda la consola actual. Esto conserva en
    # tiempo real barras de progreso y mensajes interactivos de herramientas
    # como DISM y SFC. Sin el modificador, la salida se captura como antes.
    $startInfo.RedirectStandardOutput = -not $StreamOutput
    $startInfo.RedirectStandardError = -not $StreamOutput
    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) { $startInfo.WorkingDirectory = $WorkingDirectory }

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $startInfo
    $startedAt = Get-Date
    $timedOut = $false
    $stdout = ''
    $stderr = ''
    try {
        if (-not $process.Start()) { throw "No fue posible iniciar '$FilePath'." }
        if (-not $StreamOutput) {
            $stdoutTask = $process.StandardOutput.ReadToEndAsync()
            $stderrTask = $process.StandardError.ReadToEndAsync()
        }
        if ($TimeoutSeconds -gt 0) {
            if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
                $timedOut = $true
                try { $process.Kill() } catch {}
                [void]$process.WaitForExit(5000)
            }
        } else {
            $process.WaitForExit()
        }
        if (-not $StreamOutput) {
            $streamWaitMs = if ($timedOut) { 2000 } else { 15000 }
            if ($stdoutTask.Wait($streamWaitMs)) { $stdout = $stdoutTask.Result }
            if ($stderrTask.Wait($streamWaitMs)) { $stderr = $stderrTask.Result }
        }
        $exitCode = if ($timedOut) { -1 } else { $process.ExitCode }
    } finally {
        $process.Dispose()
    }

    $result = [PSCustomObject]@{
        FilePath   = $resolvedPath
        Arguments  = @($ArgumentList)
        ExitCode   = $exitCode
        TimedOut   = $timedOut
        Succeeded  = (-not $timedOut -and $exitCode -in $ValidExitCodes)
        StdOut     = [string]$stdout
        StdErr     = [string]$stderr
        OutputWasStreamed = [bool]$StreamOutput
        DurationMs = [math]::Round(((Get-Date) - $startedAt).TotalMilliseconds)
    }
    if (-not $result.Succeeded -and -not $NoThrow) {
        $reason = if ($timedOut) { "Tiempo de espera agotado ($TimeoutSeconds s)." } else { "Codigo de salida $exitCode." }
        $detail = @($stderr, $stdout) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1
        throw "$FilePath fallo. $reason $detail"
    }
    return $result
}

function Test-AegisCapability {
    [CmdletBinding()]
    param(
        [string]$Command,
        [int]$MinimumBuild = 0
    )
    if ($Command -and -not (Get-Command $Command -ErrorAction SilentlyContinue)) { return $false }
    if ($MinimumBuild -gt 0) {
        try {
            $build = [int](Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).BuildNumber
            if ($build -lt $MinimumBuild) { return $false }
        } catch { return $false }
    }
    return $true
}

function ConvertTo-AegisHtmlSafe {
    [CmdletBinding()]
    param([AllowNull()][object]$Value)
    if ($null -eq $Value) { return '' }
    return [System.Net.WebUtility]::HtmlEncode([string]$Value)
}

function Read-AegisSafeXml {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)][string]$Path,
        [ValidateRange(1024, 104857600)][long]$MaxCharacters = 5242880
    )
    $item = Get-Item -LiteralPath $Path -ErrorAction Stop
    if ($item.Length -gt $MaxCharacters) { throw "El XML excede el limite permitido de $MaxCharacters bytes." }
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $settings.MaxCharactersInDocument = $MaxCharacters
    $reader = [System.Xml.XmlReader]::Create($item.FullName, $settings)
    try {
        $document = New-Object System.Xml.XmlDocument
        $document.XmlResolver = $null
        $document.Load($reader)
        return $document
    } finally {
        $reader.Dispose()
    }
}

function New-AegisOperationJournal {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)][string]$Module,
        [Parameter(Mandatory=$true)][string]$Action,
        [object[]]$Targets = @(),
        [hashtable]$Metadata = @{}
    )
    $root = Join-Path (Split-Path -Parent $PSScriptRoot) 'Backup\Operations'
    if (-not (Test-Path -LiteralPath $root)) { New-Item -Path $root -ItemType Directory -Force -ErrorAction Stop | Out-Null }
    $id = '{0}_{1}_{2}' -f (Get-Date -Format 'yyyyMMdd_HHmmss'), ($Module -replace '[^a-zA-Z0-9_-]', '_'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
    $path = Join-Path $root "$id.json"
    $data = [ordered]@{
        SchemaVersion = 1
        Id = $id
        Module = $Module
        Action = $Action
        StartedAt = (Get-Date).ToString('o')
        CompletedAt = $null
        Status = 'Started'
        Targets = @($Targets)
        Metadata = $Metadata
        Results = @()
    }
    Write-AegisJsonAtomic -InputObject $data -Path $path
    return [PSCustomObject]@{ Path = $path; Data = $data }
}

function Complete-AegisOperationJournal {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]$Journal,
        [ValidateSet('Completed','Partial','Failed','Cancelled')][string]$Status,
        [object[]]$Results = @()
    )
    $Journal.Data.Status = $Status
    $Journal.Data.CompletedAt = (Get-Date).ToString('o')
    $Journal.Data.Results = @($Results)
    Write-AegisJsonAtomic -InputObject $Journal.Data -Path $Journal.Path
    return $Journal.Path
}

# --- HELPERS COMPARTIDOS DEL NUCLEO (eliminan acoplamiento entre modulos) ---
function Select-PathDialog {
    param(
        [Parameter(Mandatory=$true)]
        [ValidateSet('Folder', 'File')]
        [string]$DialogType,

        [string]$Title,

        [string]$Filter = "Todos los archivos (*.*)|*.*",

        [switch]$SingleFile
    )

    $dialog = $null
    try {
        Add-Type -AssemblyName System.Windows.Forms
        if ($DialogType -eq 'Folder') {
            $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
            $dialog.Description = $Title
            if ($dialog.ShowDialog() -eq 'OK') {
                return $dialog.SelectedPath
            }
        } elseif ($DialogType -eq 'File') {
            $dialog = New-Object System.Windows.Forms.OpenFileDialog
            $dialog.Title = $Title
            $dialog.Filter = $Filter
            $dialog.CheckFileExists = $true
            $dialog.CheckPathExists = $true
            $dialog.Multiselect = -not $SingleFile
            if ($dialog.ShowDialog() -eq 'OK') {
                return $dialog.FileNames
            }
        }
    } catch {
        Write-Error "No se pudo mostrar el dialogo. Error: $($_.Exception.Message)"
    } finally {
        if ($dialog) { $dialog.Dispose() }
    }

    return $null
}

function Invoke-ExplorerRestart {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Host "`n[+] Reiniciando el Explorador de Windows para aplicar los cambios visuales..." -ForegroundColor Yellow
    Write-Log -LogLevel ACTION -Message "Reiniciando el Explorador de Windows a peticion del usuario."

    if ($PSCmdlet.ShouldProcess("explorer.exe", "Reiniciar")) {
        try {
            $explorerProcesses = @(Get-Process -Name explorer -ErrorAction SilentlyContinue)
            if ($explorerProcesses.Count -gt 0) {
                $explorerProcesses | Stop-Process -Force -ErrorAction Stop
                Write-Host "   - Proceso(s) detenido(s)." -ForegroundColor Gray
                foreach ($proc in $explorerProcesses) {
                    try { [void]$proc.WaitForExit(5000) } catch {}
                }
            }

            Start-Sleep -Milliseconds 600
            if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
                Start-Process "explorer.exe"
                Write-Host "   - Proceso iniciado." -ForegroundColor Gray
            } else {
                Write-Host "   - El shell del Explorador se reinicio automaticamente." -ForegroundColor Gray
            }
            Write-Host "[OK] El Explorador de Windows se ha reiniciado." -ForegroundColor Green
        }
        catch {
            Write-Error "No se pudo reiniciar el Explorador de Windows. Es posible que deba reiniciar la sesion manualmente. Error: $($_.Exception.Message)"
            Write-Log -LogLevel ERROR -Message "Fallo el reinicio del Explorador de Windows. Motivo: $($_.Exception.Message)"
            if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
                Start-Process "explorer.exe" -ErrorAction SilentlyContinue
            }
        }
    }
}

function ConvertTo-AegisServiceStartupType {
    param([Parameter(Mandatory=$true)][string]$StartMode)
    switch ($StartMode.Trim()) {
        { $_ -in 'Auto', 'Automatic' } { return 'Automatic' }
        { $_ -in 'Demand', 'Manual' } { return 'Manual' }
        'Disabled' { return 'Disabled' }
        default { throw "Tipo de inicio de servicio no compatible: '$StartMode'." }
    }
}

function Get-AegisServiceExecutablePath {
    param([AllowNull()][string]$PathName)
    if ([string]::IsNullOrWhiteSpace($PathName)) { return $null }
    $expanded = [Environment]::ExpandEnvironmentVariables($PathName.Trim())
    $candidate = $null
    if ($expanded.StartsWith('"')) {
        $closingQuote = $expanded.IndexOf('"', 1)
        if ($closingQuote -gt 1) { $candidate = $expanded.Substring(1, $closingQuote - 1) }
    }
    if (-not $candidate) {
        $match = [regex]::Match($expanded, '^(.*?\.exe)(?:\s|$)', 'IgnoreCase')
        if ($match.Success) { $candidate = $match.Groups[1].Value.Trim('"') }
        else { $candidate = $expanded.Split(' ')[0].Trim('"') }
    }
    if ([string]::IsNullOrWhiteSpace($candidate)) { return $null }
    if ($candidate -match '^\\\?\?\\(.+)$') { $candidate = $matches[1] }
    if ($candidate -match '^\\SystemRoot\\(.+)$') {
        $candidate = Join-Path $env:SystemRoot $matches[1]
    } elseif ($candidate -match '^(?i)(System32|SysWOW64)\\') {
        $candidate = Join-Path $env:SystemRoot $candidate
    }
    return $candidate
}

function Get-AegisServiceSnapshot {
    param([Parameter(Mandatory=$true)][string]$Name)
    $escapedName = $Name.Replace("'", "''")
    $service = Get-CimInstance Win32_Service -Filter "Name='$escapedName'" -ErrorAction Stop
    if (-not $service) { throw "El servicio '$Name' no existe en este equipo." }
    $serviceRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    $delayed = try { [int](Get-ItemProperty -LiteralPath $serviceRegPath -Name DelayedAutoStart -ErrorAction Stop).DelayedAutoStart } catch { 0 }
    $serviceController = Get-Service -Name $Name -ErrorAction Stop
    return [PSCustomObject]@{
        Name=$Name; StartupType=(ConvertTo-AegisServiceStartupType $service.StartMode)
        DelayedAutoStart=$delayed; WasRunning=($service.State -eq 'Running')
        StartName=$service.StartName; PathName=$service.PathName
        Dependencies=@($serviceController.ServicesDependedOn.Name)
        Dependents=@($serviceController.DependentServices.Name)
        CapturedAt=(Get-Date).ToString('o')
    }
}

function Restore-AegisServiceSnapshot {
    param([Parameter(Mandatory=$true)]$Snapshot)
    Set-Service -Name $Snapshot.Name -StartupType (ConvertTo-AegisServiceStartupType $Snapshot.StartupType) -ErrorAction Stop
    $serviceRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($Snapshot.Name)"
    if ($Snapshot.StartupType -eq 'Automatic') {
        Set-ItemProperty -LiteralPath $serviceRegPath -Name DelayedAutoStart -Value ([int]$Snapshot.DelayedAutoStart) -Type DWord -Force -ErrorAction Stop
    }
    if ([bool]$Snapshot.WasRunning) {
        Start-Service -Name $Snapshot.Name -ErrorAction Stop
    } else {
        $current = Get-Service -Name $Snapshot.Name -ErrorAction Stop
        if ($current.Status -eq 'Running') { Stop-Service -Name $Snapshot.Name -Force -ErrorAction Stop }
    }
}

function Get-AegisServiceDisableImpact {
    param([Parameter(Mandatory=$true)][string]$Name)
    $criticalNames = @(
        'RpcSs','DcomLaunch','EventLog','PlugPlay','Power','SamSs','Winmgmt','BFE','MpsSvc','LSM','ProfSvc','Schedule',
        'WinDefend','MDCoreSvc','WdNisSvc','Sense','SecurityHealthService','CryptSvc','Dhcp','Dnscache','NlaSvc',
        'gpsvc','UserManager','BrokerInfrastructure','SystemEventsBroker','StateRepository','CoreMessagingRegistrar',
        'Appinfo','TrustedInstaller','wuauserv','nsi','LanmanWorkstation','LanmanServer','Netman','EventSystem','SENS',
        'VaultSvc','WinHttpAutoProxySvc','TimeBrokerSvc','RpcEptMapper'
    )
    $controller = Get-Service -Name $Name -ErrorAction Stop
    $activeDependentNames = [System.Collections.Generic.List[string]]::new()
    foreach ($dep in @($controller.DependentServices | Where-Object { $_.Status -eq 'Running' -or $_.StartType -eq 'Automatic' })) {
        $activeDependentNames.Add([string]$dep.Name)
    }

    # Dependencias en tiempo de ejecucion no declaradas en SCM (ej. HNS/Hyper-V/WSL2/Sandbox usan SharedAccess e iphlpsvc)
    if ($Name -ieq 'SharedAccess') {
        foreach ($virtSvcName in @('hns','vmms','LxssManager','WSLService')) {
            $virtSvc = Get-Service -Name $virtSvcName -ErrorAction SilentlyContinue
            if ($virtSvc -and ($virtSvc.Status -eq 'Running' -or $virtSvc.StartType -eq 'Automatic')) {
                $activeDependentNames.Add("$virtSvcName (Hyper-V/WSL2/Sandbox)")
            }
        }
    } elseif ($Name -ieq 'iphlpsvc') {
        foreach ($virtSvcName in @('hns','LxssManager','WSLService')) {
            $virtSvc = Get-Service -Name $virtSvcName -ErrorAction SilentlyContinue
            if ($virtSvc -and ($virtSvc.Status -eq 'Running' -or $virtSvc.StartType -eq 'Automatic')) {
                $activeDependentNames.Add("$virtSvcName (WSL2/Hyper-V)")
            }
        }
    }

    $uniqueDeps = @($activeDependentNames | Sort-Object -Unique)
    return [PSCustomObject]@{
        IsCritical=($Name -in $criticalNames)
        ActiveDependents=$uniqueDeps
        CanStop=[bool]$controller.CanStop
        Risk=$(if ($Name -in $criticalNames) { 'Blocked' } elseif ($uniqueDeps.Count -gt 0) { 'High' } else { 'Normal' })
    }
}

# --- FUNCIONES AUXILIARES DE AJUSTE DE TEXTO EN CONSOLA (WORD WRAP) ---
function Get-AegisConsoleWrapWidth {
    [CmdletBinding()]
    param(
        [int]$MaxWidth = 0,
        [int]$Margin = 2,
        [int]$Minimum = 40,
        [int]$Default = 78
    )

    if ($MaxWidth -gt 0) {
        return [Math]::Max(10, $MaxWidth)
    }

    $rawWidth = 0
    try {
        $cw = [Console]::WindowWidth
        if ($cw -gt 10) { $rawWidth = $cw }
    } catch {}
    if ($rawWidth -le 10) {
        try {
            $rw = $Host.UI.RawUI.WindowSize.Width
            if ($rw -gt 10) { $rawWidth = $rw }
        } catch {}
    }

    if ($rawWidth -le 10) {
        return $Default
    }
    $target = $rawWidth - $Margin
    if ($target -lt $Minimum) {
        return [Math]::Max(10, $rawWidth - 1)
    }
    return $target
}

function Format-WrappedText {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [AllowEmptyString()]
        [string]$Text,

        [Parameter(Mandatory=$false)]
        [int]$Indent = 0,

        [Parameter(Mandatory=$false)]
        [int]$MaxWidth = 0,

        [Parameter(Mandatory=$false)]
        [string]$FirstPrefix = '',

        [Parameter(Mandatory=$false)]
        [string]$NextPrefix = '',

        [Parameter(Mandatory=$false)]
        [switch]$AutoHangingIndent
    )

    if ($Indent -lt 0) { $Indent = 0 }
    $effectiveMaxWidth = Get-AegisConsoleWrapWidth -MaxWidth $MaxWidth
    $hasExplicitFirst  = $PSBoundParameters.ContainsKey('FirstPrefix')
    $hasExplicitNext   = $PSBoundParameters.ContainsKey('NextPrefix')
    $hasExplicitIndent = $PSBoundParameters.ContainsKey('Indent') -and ($Indent -gt 0)

    # Dividir una palabra mas larga que el ancho disponible, prefiriendo separadores naturales
    $splitLongWord = {
        param([string]$Word, [int]$Limit)
        $chunks = New-Object System.Collections.Generic.List[string]
        $remaining = $Word
        $safeLimit = [Math]::Max(1, $Limit)
        while ($remaining.Length -gt $safeLimit) {
            $cut = $safeLimit
            $minBreak = [Math]::Max(1, [int][Math]::Floor($safeLimit * 0.4))
            for ($idx = $safeLimit - 1; $idx -ge $minBreak; $idx--) {
                $ch = $remaining[$idx]
                if ($ch -eq '\' -or $ch -eq '/' -or $ch -eq '-' -or $ch -eq ',' -or $ch -eq ';') {
                    $cut = $idx + 1
                    break
                }
            }
            $chunks.Add($remaining.Substring(0, $cut))
            $remaining = $remaining.Substring($cut)
        }
        if ($remaining.Length -gt 0) {
            $chunks.Add($remaining)
        }
        return [string[]]$chunks.ToArray()
    }

    $indentation = if ($Indent -gt 0) { " " * $Indent } else { "" }

    if ($Text.Length -eq 0) {
        if ($hasExplicitFirst) { return [string[]]@($FirstPrefix) }
        return [string[]]@($indentation)
    }

    $paragraphs = @($Text -split "\r\n|\n|\r")
    $result = New-Object System.Collections.Generic.List[string]
    $isFirstParagraph = $true

    foreach ($para in $paragraphs) {
        if ([string]::IsNullOrWhiteSpace($para)) {
            if ($paragraphs.Count -eq 1) {
                if ($hasExplicitFirst) { $result.Add($FirstPrefix) }
                else { $result.Add($indentation) }
            } else {
                $result.Add("")
            }
            continue
        }

        $pFirst = ""
        $pNext  = ""
        $body   = $para

        if ($hasExplicitFirst -or $hasExplicitNext) {
            if ($isFirstParagraph) {
                $pFirst = if ($hasExplicitFirst) { $FirstPrefix } else { $indentation }
            } else {
                $pFirst = if ($hasExplicitNext) { $NextPrefix } elseif ($hasExplicitFirst) { " " * $FirstPrefix.Length } else { $indentation }
            }
            $pNext = if ($hasExplicitNext) { $NextPrefix } elseif ($hasExplicitFirst) { " " * $FirstPrefix.Length } else { $indentation }
            $body = $para.Trim()
        }
        elseif ($AutoHangingIndent -and -not $hasExplicitIndent) {
            $leadSpaces = ""
            if ($para -match '^([ ]+)') {
                $leadSpaces = $Matches[1]
            }
            $trimmed = $para.Substring($leadSpaces.Length).TrimEnd()
            $minAvail = 22
            $pFirst = $leadSpaces
            $pNext  = $leadSpaces
            $body   = $trimmed

            # 1) Filas clave-valor alineadas con espacio antes de ":" (incluye viñeta "-" opcional)
            if ($trimmed -match '^((?:-\s+)?[^\[:\r\n][^:\r\n]{1,36}\s+:\s+)(.+)$') {
                $lbl  = $Matches[1]
                $rest = $Matches[2]
                if (($leadSpaces.Length + $lbl.Length) -le ($effectiveMaxWidth - $minAvail)) {
                    $pFirst = $leadSpaces + $lbl
                    $pNext  = " " * $pFirst.Length
                    $body   = $rest
                }
            }
            # 2) Viñetas/marcadores iniciales: "- ", "* ", "> ", "-> "
            elseif ($trimmed -match '^((?:-|->|\*|>|\u2022)\s+)(.+)$') {
                $marker = $Matches[1]
                $rest   = $Matches[2]
                if (($leadSpaces.Length + $marker.Length) -le ($effectiveMaxWidth - $minAvail)) {
                    $pFirst = $leadSpaces + $marker
                    $pNext  = " " * $pFirst.Length
                    $body   = $rest
                }
            }
            # 3) Etiquetas entre corchetes al inicio (ej. "[OK] ", "[AVISO] ", "[!] ")
            elseif ($trimmed -match '^(\[[^\]\r\n]{1,28}\]\s+)(.+)$') {
                $tag  = $Matches[1]
                $rest = $Matches[2]
                $tagFullLen = $leadSpaces.Length + $tag.Length
                if ($tagFullLen -le 20 -and $tagFullLen -le ($effectiveMaxWidth - $minAvail)) {
                    $pFirst = $leadSpaces + $tag
                    $pNext  = " " * $pFirst.Length
                    $body   = $rest
                } elseif (($leadSpaces.Length + 2) -le ($effectiveMaxWidth - $minAvail)) {
                    $pFirst = $leadSpaces
                    $pNext  = $leadSpaces + "  "
                    $body   = $trimmed
                }
            }

            if ($pNext.Length -gt ($effectiveMaxWidth - 16)) {
                $pNext = " " * [Math]::Max(0, [Math]::Min($leadSpaces.Length, $effectiveMaxWidth - 20))
            }
        }
        else {
            $pFirst = $indentation
            $pNext  = $indentation
            $body   = $para.Trim()
        }

        $availFirst = [Math]::Max(1, $effectiveMaxWidth - $pFirst.Length)
        $availNext  = [Math]::Max(1, $effectiveMaxWidth - $pNext.Length)

        $words = @($body -split '\s+' | Where-Object { $_ -ne '' })
        $paraLines = New-Object System.Collections.Generic.List[string]
        $currentLine = ""
        $currentAvail = $availFirst

        foreach ($word in $words) {
            if ($currentLine.Length -eq 0) {
                if ($word.Length -le $currentAvail) {
                    $currentLine = $word
                } else {
                    $chunks = @(& $splitLongWord $word $currentAvail)
                    for ($ci = 0; $ci -lt ($chunks.Count - 1); $ci++) {
                        $paraLines.Add($chunks[$ci])
                        $currentAvail = $availNext
                    }
                    $currentLine = $chunks[$chunks.Count - 1]
                }
            }
            elseif (($currentLine.Length + 1 + $word.Length) -le $currentAvail) {
                $currentLine += " " + $word
            }
            else {
                $paraLines.Add($currentLine)
                $currentLine = ""
                $currentAvail = $availNext
                if ($word.Length -le $currentAvail) {
                    $currentLine = $word
                } else {
                    $chunks = @(& $splitLongWord $word $currentAvail)
                    for ($ci = 0; $ci -lt ($chunks.Count - 1); $ci++) {
                        $paraLines.Add($chunks[$ci])
                    }
                    $currentLine = $chunks[$chunks.Count - 1]
                }
            }
        }
        if ($currentLine.Length -gt 0) {
            $paraLines.Add($currentLine)
        }

        for ($li = 0; $li -lt $paraLines.Count; $li++) {
            $pfx = if ($li -eq 0) { $pFirst } else { $pNext }
            $result.Add("$pfx$($paraLines[$li])")
        }
        $isFirstParagraph = $false
    }

    return [string[]]$result.ToArray()
}

function Write-AegisWrappedHost {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [AllowEmptyString()]
        [AllowNull()]
        [string[]]$Text,

        [Parameter(Mandatory = $false)]
        [Alias('Color')]
        [string]$ForegroundColor = '',

        [Parameter(Mandatory = $false)]
        [string]$BackgroundColor = '',

        [Parameter(Mandatory = $false)]
        [int]$Indent = 0,

        [Parameter(Mandatory = $false)]
        [string]$FirstPrefix = '',

        [Parameter(Mandatory = $false)]
        [string]$NextPrefix = '',

        [Parameter(Mandatory = $false)]
        [int]$MaxWidth = 0,

        [Parameter(Mandatory = $false)]
        [switch]$NoAutoHang
    )

    if ($null -eq $Text -or $Text.Count -eq 0) { return }
    $combined = $Text -join "`n"

    $fmtParams = @{
        Text     = $combined
        MaxWidth = $MaxWidth
    }
    if ($PSBoundParameters.ContainsKey('Indent'))      { $fmtParams['Indent'] = $Indent }
    if ($PSBoundParameters.ContainsKey('FirstPrefix')) { $fmtParams['FirstPrefix'] = $FirstPrefix }
    if ($PSBoundParameters.ContainsKey('NextPrefix'))  { $fmtParams['NextPrefix'] = $NextPrefix }
    if (-not $NoAutoHang -and -not $PSBoundParameters.ContainsKey('FirstPrefix') -and -not $PSBoundParameters.ContainsKey('NextPrefix') -and (-not $PSBoundParameters.ContainsKey('Indent') -or $Indent -eq 0)) {
        $fmtParams['AutoHangingIndent'] = $true
    }

    $lines = @(Format-WrappedText @fmtParams)
    $whParams = @{}
    if (-not [string]::IsNullOrWhiteSpace($ForegroundColor)) { $whParams['ForegroundColor'] = $ForegroundColor }
    if (-not [string]::IsNullOrWhiteSpace($BackgroundColor)) { $whParams['BackgroundColor'] = $BackgroundColor }

    foreach ($line in $lines) {
        Write-Host $line @whParams
    }
}

# --- INICIO DEL MODULO DE AUTO-ACTUALIZACION ---
function Invoke-FullRepoUpdater {
    $repoUser = "SOFTMAXTER"
    $repoName = "Aegis-Phoenix-Suite"
    $repoBranch = "main"
    $versionUrl = "https://raw.githubusercontent.com/$repoUser/$repoName/$repoBranch/version.txt"
    $zipUrl = "https://github.com/$repoUser/$repoName/archive/refs/heads/$repoBranch.zip"

    $updateAvailable = $false
    $remoteVersionStr = ""
    $changelog = @()

    try {
        $response = Invoke-WebRequest -Uri $versionUrl -UseBasicParsing -Headers @{"Cache-Control"="no-cache"} -TimeoutSec 5 -ErrorAction Stop

        # Separar el contenido del archivo por saltos de linea (eliminando BOM UTF-8 si existe)
        $cleanContent = ([string]$response.Content).TrimStart([char]0xFEFF)
        $lines = $cleanContent -split "`r?`n" | ForEach-Object { $_.Trim() }

        if ($lines.Count -gt 0) {
            # La primera linea es la version; se elimina BOM residual o 'v' inicial si existe.
            $remoteVersionStr = ($lines[0].TrimStart([char]0xFEFF) -replace '(?i)^v', '').Trim()

            # Extraer las novedades entre separadores.
            $inChangelog = $false
            for ($i = 1; $i -lt $lines.Count; $i++) {
                if ($lines[$i] -match "^====+") {
                    if (-not $inChangelog) {
                        $inChangelog = $true
                        continue
                    }
                    break
                }

                if ($inChangelog -and -not [string]::IsNullOrWhiteSpace($lines[$i])) {
                    $changelog += $lines[$i]
                }
            }
        }

        if ([string]::IsNullOrWhiteSpace($remoteVersionStr) -or $remoteVersionStr -notmatch '^\d+(?:\.\d+){1,3}$') {
            throw "El servidor devolvio una cadena de version no valida: '$remoteVersionStr'."
        }

        if ([System.Version]$remoteVersionStr -gt [System.Version]$script:Version) {
            $updateAvailable = $true
        }
    }
    catch {
        $errorLine = $_.InvocationInfo.ScriptLineNumber
        Write-Log -LogLevel ERROR -Message "UPDATER: Fallo la comprobacion de actualizaciones. Error: $($_.Exception.Message). Linea: $errorLine."
        return
    }

    # Si no existe una version superior, el updater permanece silencioso en el log.
    if (-not $updateAvailable) { return }

    Write-Log -LogLevel INFO -Message "UPDATER: Version remota detectada: v$remoteVersionStr. Version local: v$($script:Version)."
    Write-Log -LogLevel INFO -Message "UPDATER: Nueva version disponible: v$remoteVersionStr."

    Write-Host ""
    Write-Host "  =======================================================" -ForegroundColor Cyan
    Write-Host "           NUEVA VERSION DISPONIBLE DETECTADA!          " -ForegroundColor Green
    Write-Host "  =======================================================" -ForegroundColor Cyan
    Write-Host "     Version Local  : v$($script:Version)" -ForegroundColor Gray
    Write-Host "     Version Remota : v$remoteVersionStr" -ForegroundColor Yellow

    if ($changelog.Count -gt 0) {
        Write-Host "  -------------------------------------------------------" -ForegroundColor Cyan
        Write-Host "     NOVEDADES Y CAMBIOS: " -ForegroundColor Magenta

        # 1. Obtener el ancho dinamico de la ventana para adaptar el texto
        $consoleWidth = Get-AegisConsoleWrapWidth -Margin 4

        foreach ($line in $changelog) {
            # 2. Envolver por palabras completas con sangria francesa para viñetas (-)
            $nextPfx = if ($line -match '^((?:-|->|\*|\u2022)\s+)') { "      " + (" " * $Matches[1].Length) } elseif ($line.StartsWith("-")) { "        " } else { "      " }
            Write-AegisWrappedHost -Text $line -FirstPrefix "      " -NextPrefix $nextPfx -MaxWidth $consoleWidth -ForegroundColor White
        }
    }
    Write-Host "  =======================================================" -ForegroundColor Cyan

    $rawChoice = Read-Host "`n  [?] Deseas descargar e instalar la actualizacion ahora? (S/N)"
    $updateChoice = if ($null -ne $rawChoice) { $rawChoice.Trim() } else { '' }
    if ($updateChoice.ToUpperInvariant() -notin @('S', 'SI', 'SÍ', 'Y', 'YES')) {
        Write-Host "`n  [i] Actualizacion pospuesta por el usuario." -ForegroundColor Gray
        Write-Log -LogLevel INFO -Message "UPDATER: Actualizacion a v$remoteVersionStr pospuesta por el usuario. Respuesta: '$updateChoice'."
        Start-Sleep -Seconds 1
        return
    }

    Write-Log -LogLevel ACTION -Message "UPDATER: El usuario acepto instalar la version v$remoteVersionStr."
    Write-Host "`n  [!] Preparando la actualizacion de forma segura..." -ForegroundColor Magenta

    $installPath = $null
    $tempZip = $null
    $tempExtract = $null
    $batPath = $null

    try {
        # Determinar de forma segura la carpeta raiz de instalacion.
        # AegisPhoenixSuite.ps1 vive en \Script, por eso usamos su carpeta padre.
        $updaterScriptRoot = if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
            $PSScriptRoot
        } elseif (-not [string]::IsNullOrWhiteSpace($PSCommandPath)) {
            Split-Path -Path $PSCommandPath -Parent
        } else {
            $PWD.Path
        }

        $installPath = Split-Path -Path $updaterScriptRoot -Parent
        if ([string]::IsNullOrWhiteSpace($installPath) -or -not (Test-Path -LiteralPath $installPath -PathType Container)) {
            throw "No se pudo determinar una ruta de instalacion valida. ScriptRoot: '$updaterScriptRoot'"
        }

        Write-Log -LogLevel INFO -Message "UPDATER: Ruta de instalacion resuelta: '$installPath'."

        $tempZip = Join-Path -Path $installPath -ChildPath "update.zip"
        $tempExtract = Join-Path -Path $installPath -ChildPath "update_extracted"
        $batPath = Join-Path -Path $installPath -ChildPath "ApplyUpdate.cmd"

        if (Test-Path -LiteralPath $tempExtract) {
            Write-Log -LogLevel ACTION -Message "UPDATER: Eliminando carpeta temporal anterior '$tempExtract'."
            Remove-Item -LiteralPath $tempExtract -Recurse -Force -ErrorAction Stop
        }

        if (Test-Path -LiteralPath $tempZip) {
            Write-Log -LogLevel ACTION -Message "UPDATER: Eliminando paquete temporal anterior '$tempZip'."
            Remove-Item -LiteralPath $tempZip -Force -ErrorAction Stop
        }

        if (Test-Path -LiteralPath $batPath) {
            Write-Log -LogLevel ACTION -Message "UPDATER: Eliminando instalador temporal anterior '$batPath'."
            Remove-Item -LiteralPath $batPath -Force -ErrorAction Stop
        }

        Write-Host "   > Descargando paquete (v$remoteVersionStr)..." -ForegroundColor Cyan
        Write-Log -LogLevel ACTION -Message "UPDATER: Descargando paquete v$remoteVersionStr desde '$zipUrl'."
        Invoke-WebRequest -Uri $zipUrl -OutFile $tempZip -UseBasicParsing -TimeoutSec 120 -ErrorAction Stop

        if (-not (Test-Path -LiteralPath $tempZip -PathType Leaf)) {
            throw "La descarga finalizo sin crear el archivo '$tempZip'."
        }

        $downloadSize = (Get-Item -LiteralPath $tempZip -ErrorAction Stop).Length
        if ($downloadSize -le 0) {
            throw "El paquete descargado esta vacio."
        }
        Write-Log -LogLevel INFO -Message "UPDATER: Descarga completada. Archivo: '$tempZip'. Tamano: $downloadSize bytes."

        Write-Host "   > Extrayendo archivos..." -ForegroundColor Cyan
        Write-Log -LogLevel ACTION -Message "UPDATER: Extrayendo paquete en '$tempExtract'."
        Expand-Archive -LiteralPath $tempZip -DestinationPath $tempExtract -Force -ErrorAction Stop

        $repoExtractedPath = Join-Path -Path $tempExtract -ChildPath "Aegis-Phoenix-Suite-main"
        if (-not (Test-Path -LiteralPath $repoExtractedPath -PathType Container)) {
            throw "La estructura esperada del paquete no existe: '$repoExtractedPath'."
        }
        $extractedCore = Join-Path -Path $repoExtractedPath -ChildPath "Script\AegisPhoenixSuite.ps1"
        $extractedVersion = Join-Path -Path $repoExtractedPath -ChildPath "version.txt"
        if (-not (Test-Path -LiteralPath $extractedCore -PathType Leaf) -or -not (Test-Path -LiteralPath $extractedVersion -PathType Leaf)) {
            throw "El paquete descargado esta incompleto (faltan archivos principales de Aegis Phoenix Suite)."
        }
        Write-Log -LogLevel INFO -Message "UPDATER: Extraccion y validacion estructural completadas correctamente."

        Write-Host "   > Generando motor de inyeccion..." -ForegroundColor Cyan
        Write-Log -LogLevel ACTION -Message "UPDATER: Generando instalador diferido '$batPath'."

        # ApplyUpdate.cmd continuara despues de que PowerShell termine. Se le pasa
        # el PID actual para esperar solo el tiempo necesario hasta liberar archivos.
        # Todas las rutas usan %~dp0 y UTF-8 sin BOM (chcp 65001) sin EnableDelayedExpansion
        # para soportar caracteres Unicode, espacios, parentesis y signos '!' sin corrupcion.
        $updaterParentPid = [int]$PID

        $batContent = @"
@echo off
setlocal EnableExtensions
chcp 65001 >NUL
title Instalando Actualizacion...
color 0B

set "LOGDIR=%~dp0Logs"
set "LOGFILE=%LOGDIR%\Registro.log"
set "TARGET_EXE=%~dp0AegisPhoenixSuite.exe"
if not exist "%LOGDIR%" mkdir "%LOGDIR%" >NUL 2>&1

echo [%date% %time:~0,8%] [ACTION] - UPDATER CMD: Proceso de instalacion iniciado. Version destino: v$remoteVersionStr.>>"%LOGFILE%"

echo.
echo =========================================================
echo    APLICANDO ACTUALIZACION A LA VERSION $remoteVersionStr
echo =========================================================
echo.
echo Esperando a que el sistema libere los archivos...
echo [%date% %time:~0,8%] [ACTION] - UPDATER CMD: Esperando cierre del proceso origen PID $updaterParentPid.>>"%LOGFILE%"

set /a "WAIT_COUNT=0"
:WAIT_PARENT_PROCESS
tasklist /FI "PID eq $updaterParentPid" /NH 2>NUL | findstr /R /C:"[ ]$updaterParentPid[ ]" >NUL
if errorlevel 1 goto PARENT_RELEASED

set /a "WAIT_COUNT+=1"
if %WAIT_COUNT% GEQ 30 (
    echo [%date% %time:~0,8%] [WARN] - UPDATER CMD: El proceso PID $updaterParentPid sigue activo tras 30 segundos. Se continuara con la actualizacion.>>"%LOGFILE%"
    goto PARENT_RELEASED
)

ping 127.0.0.1 -n 2 >NUL
goto WAIT_PARENT_PROCESS

:PARENT_RELEASED
echo [%date% %time:~0,8%] [INFO] - UPDATER CMD: Archivos liberados tras %WAIT_COUNT% segundo(s) de espera.>>"%LOGFILE%"

echo Instalando nuevos archivos...
echo [%date% %time:~0,8%] [ACTION] - UPDATER CMD: Copiando archivos nuevos sobre la instalacion.>>"%LOGFILE%"
xcopy /Y /E /H /I "%~dp0update_extracted\Aegis-Phoenix-Suite-main\*" "%~dp0" >NUL 2>&1
set "XCOPY_EXIT=%ERRORLEVEL%"

if not "%XCOPY_EXIT%"=="0" (
    echo [%date% %time:~0,8%] [ERROR] - UPDATER CMD: XCOPY fallo. Codigo de salida: %XCOPY_EXIT%. Los temporales se conservaran para diagnostico.>>"%LOGFILE%"
    echo.
    echo [ERROR] No se pudo aplicar la actualizacion. Codigo XCOPY: %XCOPY_EXIT%
    echo Revisa Logs\Registro.log para mas detalles.
    timeout /t 8 /nobreak >NUL
    exit /b %XCOPY_EXIT%
)

echo [%date% %time:~0,8%] [INFO] - UPDATER CMD: Archivos de la nueva version copiados correctamente.>>"%LOGFILE%"

echo Limpiando temporales...
echo [%date% %time:~0,8%] [ACTION] - UPDATER CMD: Eliminando archivos temporales de actualizacion.>>"%LOGFILE%"
rmdir /S /Q "%~dp0update_extracted" 2>NUL
if errorlevel 1 echo [%date% %time:~0,8%] [WARN] - UPDATER CMD: No se pudo eliminar completamente update_extracted.>>"%LOGFILE%"

del /F /Q "%~dp0update.zip" 2>NUL
if errorlevel 1 echo [%date% %time:~0,8%] [WARN] - UPDATER CMD: No se pudo eliminar update.zip.>>"%LOGFILE%"

echo Reiniciando aplicacion...
if not exist "%TARGET_EXE%" (
    echo [%date% %time:~0,8%] [ERROR] - UPDATER CMD: No se encontro "%TARGET_EXE%" despues de aplicar la actualizacion.>>"%LOGFILE%"
    echo [ERROR] No se encontro AegisPhoenixSuite.exe.
    timeout /t 8 /nobreak >NUL
    exit /b 10
)

echo [%date% %time:~0,8%] [ACTION] - UPDATER CMD: Reiniciando AegisPhoenixSuite.exe.>>"%LOGFILE%"
start "" "%TARGET_EXE%"
set "START_EXIT=%ERRORLEVEL%"
if not "%START_EXIT%"=="0" (
    echo [%date% %time:~0,8%] [ERROR] - UPDATER CMD: No se pudo reiniciar la aplicacion. Codigo: %START_EXIT%.>>"%LOGFILE%"
    exit /b %START_EXIT%
)

echo [%date% %time:~0,8%] [INFO] - UPDATER CMD: Actualizacion a v$remoteVersionStr aplicada correctamente.>>"%LOGFILE%"
(goto) 2>nul & del /F /Q "%~f0"
"@

        [System.IO.File]::WriteAllText($batPath, $batContent, (New-Object System.Text.UTF8Encoding($false)))
        if (-not (Test-Path -LiteralPath $batPath -PathType Leaf)) {
            throw "No se pudo generar '$batPath'."
        }
        Write-Log -LogLevel INFO -Message "UPDATER: Instalador diferido generado correctamente."

        Write-Host "`n  [!] El sistema se cerrara para aplicar los cambios." -ForegroundColor Red
        Write-Log -LogLevel ACTION -Message "UPDATER: Lanzando ApplyUpdate.cmd y cerrando la sesion actual para liberar archivos."
        Start-Sleep -Seconds 2

        Start-Process -FilePath "cmd.exe" -ArgumentList "/c `"`"$batPath`"`"" -ErrorAction Stop | Out-Null
        Write-Log -LogLevel INFO -Message "UPDATER: ApplyUpdate.cmd iniciado correctamente. El registro continuara desde el proceso CMD."
        Release-SingleInstanceMutex
        exit
    }
    catch {
        $errorMessage = $_.Exception.Message
        $errorType = $_.Exception.GetType().FullName
        $errorLine = $_.InvocationInfo.ScriptLineNumber

        Write-Host "`n  [ERROR] Fallo la actualizacion: $errorMessage" -ForegroundColor Red
        Write-Log -LogLevel ERROR -Message "UPDATER: Fallo durante la preparacion de la actualizacion. Error: $errorMessage. Tipo: $errorType. Linea: $errorLine."

        if ($batPath -and (Test-Path -LiteralPath $batPath)) {
            try {
                Remove-Item -LiteralPath $batPath -Force -ErrorAction Stop
                Write-Log -LogLevel ACTION -Message "UPDATER: Instalador temporal eliminado tras el error: '$batPath'."
            }
            catch {
                Write-Log -LogLevel WARN -Message "UPDATER: No se pudo eliminar '$batPath' despues del error. Motivo: $($_.Exception.Message)"
            }
        }

        if ($tempZip -and (Test-Path -LiteralPath $tempZip)) {
            try {
                Remove-Item -LiteralPath $tempZip -Force -ErrorAction Stop
                Write-Log -LogLevel ACTION -Message "UPDATER: Paquete temporal eliminado tras el error: '$tempZip'."
            }
            catch {
                Write-Log -LogLevel WARN -Message "UPDATER: No se pudo eliminar '$tempZip' despues del error. Motivo: $($_.Exception.Message)"
            }
        }

        if ($tempExtract -and (Test-Path -LiteralPath $tempExtract)) {
            try {
                Remove-Item -LiteralPath $tempExtract -Recurse -Force -ErrorAction Stop
                Write-Log -LogLevel ACTION -Message "UPDATER: Carpeta temporal eliminada tras el error: '$tempExtract'."
            }
            catch {
                Write-Log -LogLevel WARN -Message "UPDATER: No se pudo eliminar '$tempExtract' despues del error. Motivo: $($_.Exception.Message)"
            }
        }

        Start-Sleep -Seconds 3
    }
}

# --- FUNCIONES DE ACCION (Las herramientas que hacen el trabajo) ---
function Show-AdminMenu {
    Write-Log -LogLevel INFO -Message "Usuario entro al Modulo de Administracion de Sistema."
    $adminItems = @(
        @{ Value='TASKS'; Label='Tareas programadas de terceros'; Hint='Revisa las tareas que otros programas han registrado en Windows.' }
        @{ Value='PROFILE'; Label='Reubicar carpetas de usuario'; Hint='Mueve carpetas como Documentos o Escritorio a otra ubicación.' }
        @{ Value='WIFI'; Label='Perfiles Wi-Fi guardados'; Hint='Consulta y administra las redes inalámbricas guardadas en el equipo.' }
        @{ Type='Blank' }
        @{ Value='EVENTS'; Label='Respaldar y borrar registros de eventos'; Hint='Exporta cada registro antes de borrar sus eventos.'; Color='Yellow' }
    )
    $lastIdx = 0
    while ($true) {
        Clear-Host
        Write-AegisMenuHeading -Title 'Administración del sistema' -Parent 'Configuración del equipo'
        Write-Host ""

        $adminChoice = [string](Show-AegisConsoleMenu -Items $adminItems -Panel -AllowBack -BackValue 'BACK' -DefaultIndex $lastIdx)

        switch ($adminChoice) {
            'EVENTS' {
                $lastIdx = 3
                $confirmRaw = Read-Host "`nADVERTENCIA: Esto eliminara permanentemente los registros de eventos. Estas seguro? (S/N)"
                if ($null -ne $confirmRaw -and $confirmRaw.Trim().ToUpperInvariant() -in @('S', 'SI', 'SÍ', 'Y', 'YES')) {
                    $targetLogs = @("Application", "Security", "System", "Setup")
                    $eventBackupRoot = Join-Path (Split-Path -Parent $PSScriptRoot) ("Backup\EventLogs\{0}" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
                    $journal = $null
                    try {
                        New-Item -Path $eventBackupRoot -ItemType Directory -Force -ErrorAction Stop | Out-Null
                        $journal = New-AegisOperationJournal -Module 'Administracion' -Action 'Limpiar registros de eventos' -Targets $targetLogs -Metadata @{ BackupPath = $eventBackupRoot }
                        $operationResults = New-Object System.Collections.Generic.List[object]
                        Write-Host ""

                        foreach ($logName in $targetLogs) {
                            $logExists = Get-WinEvent -ListLog $logName -ErrorAction SilentlyContinue

                            if ($logExists) {
                                Write-Host "[+] Intentando limpiar el registro '$logName'..." -ForegroundColor Gray
                                try {
                                    $backupPath = Join-Path $eventBackupRoot "$logName.evtx"
                                    Invoke-AegisNativeProcess -FilePath 'wevtutil.exe' -ArgumentList @('export-log',$logName,$backupPath,'/ow:true') -TimeoutSeconds 300 -ValidExitCodes @(0) | Out-Null
                                    Invoke-AegisNativeProcess -FilePath 'wevtutil.exe' -ArgumentList @('clear-log',$logName) -TimeoutSeconds 300 -ValidExitCodes @(0) | Out-Null
                                    Write-Host "[OK] Registro '$logName' respaldado y limpiado exitosamente." -ForegroundColor Green
                                    Write-Log -LogLevel ACTION -Message "Registro de eventos '$logName' respaldado en '$backupPath' y limpiado por el usuario."
                                    $operationResults.Add([PSCustomObject]@{ Log=$logName; Status='Completed'; Backup=$backupPath })
                                }
                                catch {
                                    Write-Warning "No se pudo limpiar el registro '$logName'. Error: $($_.Exception.Message)"
                                    Write-Log -LogLevel WARN -Message "Fallo al limpiar el registro '$logName'. Motivo: $($_.Exception.Message)"
                                    $operationResults.Add([PSCustomObject]@{ Log=$logName; Status='Failed'; Error=$_.Exception.Message })
                                }
                            }
                            else {
                                Write-Host "[INFO] Registro '$logName' no encontrado en este sistema. Omitido." -ForegroundColor Yellow
                                $operationResults.Add([PSCustomObject]@{ Log=$logName; Status='NotFound' })
                            }
                        }
                        $failedCount = @($operationResults | Where-Object { $_.Status -eq 'Failed' }).Count
                        $journalStatus = if ($failedCount -eq 0) { 'Completed' } elseif ($failedCount -lt $targetLogs.Count) { 'Partial' } else { 'Failed' }
                        Complete-AegisOperationJournal -Journal $journal -Status $journalStatus -Results $operationResults.ToArray() | Out-Null
                    } catch {
                        if ($journal) { Complete-AegisOperationJournal -Journal $journal -Status 'Failed' -Results @($_.Exception.Message) | Out-Null }
                        Write-Error "No se pudo completar la limpieza de registros de eventos: $($_.Exception.Message)"
                        Write-Log -LogLevel ERROR -Message "ADMIN: Fallo al limpiar registros de eventos: $($_.Exception.Message)"
                    }
                    Read-Host "`nPresiona Enter para continuar..." | Out-Null
                }
            }
            'TASKS'   { $lastIdx = 0; Show-ScheduledTasks }
            'PROFILE' { $lastIdx = 1; Show-UserProfileRelocationDialog }
            'WIFI'    { $lastIdx = 2; Show-WifiManager }
            'BACK'    { return }
        }
    }
}

# El orden del catálogo define tanto la pantalla de inicio como sus destinos.
function Get-AegisNavigationSections {
    @(
        @{ Value='DIAG'; Label='Diagnóstico e informes'; Hint='Inventario, eventos, energía y red'; LastIndex=0; Items=@(
            @{ Value='Show-InventoryMenu'; Label='Inventario del equipo'; Hint='Hardware, VRAM, antivirus y software' }
            @{ Value='Show-EventLogAnalyzerMenu'; Label='Analizar eventos de Windows'; Hint='Errores, alertas y reportes' }
            @{ Value='Generate-SystemReport'; Label='Informes de energía y batería'; Hint='Genera informes de batería, consumo de energía y suspensión.' }
            @{ Value='Show-NetworkDiagnosticsMenu'; Label='Diagnosticar y reparar la red'; Hint='Prueba la conexión y revisa las opciones para reparar la red.' }
        ) }
        @{ Value='MAINT'; Label='Mantenimiento y limpieza'; Hint='Reparación, discos y cachés'; LastIndex=0; Items=@(
            @{ Type='Header'; Text='  Reparación'; Color='Cyan' }
            @{ Value='Repair-SystemFiles'; Label='Reparar archivos de Windows'; Hint='DISM, SFC y CHKDSK' }
            @{ Value='Optimize-Drives'; Label='Analizar y optimizar unidades'; Hint='Discos HDD y SSD' }
            @{ Value='Rebuild-SearchIndex'; Label='Reconstruir el índice de búsqueda'; Hint='Vuelve a indexar los archivos para actualizar los resultados de búsqueda.' }
            @{ Type='Blank' }
            @{ Type='Header'; Text='  Limpieza'; Color='Cyan' }
            @{ Value='Show-CleaningMenu'; Label='Liberar espacio en disco'; Hint='Temporales y archivos residuales' }
            @{ Value='Clear-SystemCaches'; Label='Limpiar cachés de Windows'; Hint='Elige qué cachés limpiar: DNS, ARP, iconos, Tienda, fuentes o SSL.' }
            @{ Value='Clean-BrowserCaches'; Label='Limpiar cachés de navegadores'; Hint='Cierra los navegadores y borra sus archivos de caché tras tu confirmación.' }
            @{ Value='Clear-RAMCache'; Label='Purgar RAM en espera (experimental)'; Hint='Solicita a Windows que libere las páginas de memoria en espera.' }
        ) }
        @{ Value='APPS'; Label='Aplicaciones y servicios'; Hint='Instalación, inicio y servicios'; LastIndex=0; Items=@(
            @{ Value='Show-SoftwareMenu'; Label='Instalar y actualizar software'; Hint='Descargar UniGetUI o instalarla con Winget' }
            @{ Value='Manage-StartupApps'; Label='Programas de inicio'; Hint='Revisa qué aplicaciones se ejecutan al iniciar sesión.' }
            @{ Value='Show-BloatwareMenu'; Label='Revisar aplicaciones preinstaladas'; Hint='Selecciona las aplicaciones preinstaladas que quieres quitar.' }
            @{ Type='Blank' }
            @{ Type='Header'; Text='  Servicios'; Color='Cyan' }
            @{ Value='Manage-SystemServices'; Label='Servicios de Windows'; Hint='Revisa los servicios del sistema y sus opciones de inicio.' }
            @{ Value='Manage-ThirdPartyServices'; Label='Servicios de aplicaciones'; Hint='Revisa los servicios instalados por programas de terceros.' }
        ) }
        @{ Value='CONFIG'; Label='Configuración del equipo'; Hint='Ajustes, controladores y administración'; LastIndex=0; Items=@(
            @{ Value='Show-TweakManagerMenu'; Label='Ajustes de Windows'; Hint='Interfaz, privacidad y rendimiento' }
            @{ Value='Show-DriverMenu'; Label='Administrar controladores'; Hint='Consulta, exporta o restaura los controladores del equipo.' }
            @{ Value='Show-AdminMenu'; Label='Administración del sistema'; Hint='Tareas, perfiles y registros' }
        ) }
        @{ Value='BACKUPS'; Label='Respaldos y recuperación'; Hint='Archivos y puntos de restauración'; LastIndex=0; Items=@(
            @{ Value='Show-UserDataBackupMenu'; Label='Respaldar archivos de usuario'; Hint='Copia y verificación' }
            @{ Value='Create-RestorePoint'; Label='Crear punto de restauración'; Hint='Configuración de Windows' }
        ) }
    )
}

function Show-AegisSectionMenu {
    param([Parameter(Mandatory=$true)][hashtable]$Section)
    $tools = @($Section.Items | Where-Object { $_.Value })
    $items = $Section.Items
    $notice = ''
    while ($true) {
        Clear-Host
        Write-AegisMenuHeading -Title $Section.Label
        if ($notice) {
            Write-AegisWrappedHost $notice -ForegroundColor Yellow -Indent 2
            $notice = ''
        }
        $choice = Show-AegisConsoleMenu -Items $items -AllowBack -DefaultIndex $Section.LastIndex -Panel
        $tool = $tools | Where-Object { $_.Value -eq $choice } | Select-Object -First 1
        if (-not $tool) { return }
        $Section.LastIndex = [array]::IndexOf($tools, $tool)
        Write-Log -LogLevel INFO -Message "MENU: $($Section.Label) > $($tool.Label)"
        $handler = Get-Item -LiteralPath "Function:\$($tool.Value)" -ErrorAction SilentlyContinue
        if (-not $handler) {
            $notice = "La herramienta «$($tool.Label)» no se cargó. Comprueba la carpeta Script y revisa Logs\Registro.log."
            Write-Log -LogLevel WARN -Message "MENU: Función no disponible '$($tool.Value)'."
            continue
        }
        & $handler
    }
}

# ===================================================================
# --- BUCLE PRINCIPAL (MOTOR DE INTERFAZ DE USUARIO) ---
# ===================================================================
function Invoke-MainMenuLoop {
    # Variable de estado para mensajes de retroalimentacion (Feedback Loop)
    $statusMessage = ""
    $statusColor = "Gray"

    # --- PRE-CALCULO DE INFORMACION ---
    $cachedSystemInfo = try {
        $reg = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -ErrorAction Stop

        # 1. Determinar Nombre Comercial (El registro miente en Win11 por compatibilidad)
        $build = [int]$reg.CurrentBuild
        $osName = if ($build -ge 22000) { "Windows 11" } else { "Windows 10" }

        # 2. Limpiar Edicion
        $edition = $reg.EditionID `
            -replace "Professional", "Pro" `
            -replace "Core", "Home" `
            -replace "Enterprise", "Ent" `
            -replace "Education", "Edu" `
            -replace "Server", "Srv" `
            -replace "Workstation", "Wrk" `
            -replace "SingleLanguage", "SL" `
            -replace "CountrySpecific", "CS" `
            -replace "Essentials", "Ess" `
            -replace "Ultimate", "Ult" `
            -replace "Starter", "Strt" `
            -replace "Cloud", "SE" `
            -replace "IoT", "IoT"

        # 3. Version de Visualizacion (23H2, 22H2, etc.)
        $displayVer = if ($reg.DisplayVersion) { $reg.DisplayVersion } else { $reg.ReleaseId }

        # 4. Arquitectura (Desde variable de entorno = 0ms)
        $arch = $env:PROCESSOR_ARCHITECTURE -replace "AMD64", "x64" -replace "x86", "x32"

        # String Final
        "$osName $edition $displayVer ($arch) - Build $build.$($reg.UBR)"
    } catch {
        "Versión de Windows no disponible"
    }

    $sections = @(Get-AegisNavigationSections)
    $utilities = @(
        @{ Value='LOGS'; Label='Registro de actividad'; Hint='Abre el archivo de registro de las operaciones de Aegis.'; Color='Gray' }
        @{ Value='ABOUT'; Label='Acerca de Aegis'; Hint='Consulta la versión de la suite y los datos del desarrollador.'; Color='Gray' }
        @{ Value='EXIT'; Label='Salir'; Hint='Cierra Aegis Phoenix Suite.'; Color='Gray' }
    )
    $mainItems = @(@{ Type='Header'; Text='  Herramientas'; Color='Cyan' }) + $sections +
        @(@{ Type='Blank' }, @{ Type='Header'; Text='  Suite'; Color='Cyan' }) + $utilities
    $options = $sections + $utilities
    $lastIdx = 0

    while ($true) {
        Clear-Host
        $account = @($env:COMPUTERNAME, $env:USERNAME, 'Administrador') | Where-Object { $_ }
        Write-AegisMenuHeading -Title 'Inicio' -Context @(($account -join '  ·  '), $cachedSystemInfo)
        if ($statusMessage) {
            Write-AegisWrappedHost $statusMessage -ForegroundColor $statusColor -Indent 2
            $statusMessage = ''
        }
        $selection = Show-AegisConsoleMenu -Items $mainItems -DefaultIndex $lastIdx -Panel -AllowBack -BackValue 'EXIT' -FooterText '  ↑ ↓  Mover   ·   Enter  Abrir   ·   Esc  Salir'
        $option = $options | Where-Object { $_.Value -eq $selection } | Select-Object -First 1
        if (-not $option -or $selection -eq 'EXIT') { return }
        $lastIdx = [array]::IndexOf($options, $option)
        Write-Log -LogLevel INFO -Message "MAIN_MENU: $($option.Label)"
        switch ($selection) {
            'LOGS' {
                $logPathToOpen = if ($script:logFile) { $script:logFile } else {
                    Join-Path (Split-Path -Parent $PSScriptRoot) 'Logs\Registro.log'
                }
                if (Test-Path -LiteralPath $logPathToOpen -PathType Leaf) {
                    Start-Process notepad.exe -ArgumentList "`"$logPathToOpen`""
                    $statusMessage = 'Registro de actividad abierto.'
                    $statusColor = 'Green'
                } else {
                    $statusMessage = 'Todavía no hay un registro de actividad.'
                    $statusColor = 'Yellow'
                }
            }
            'ABOUT' {
                $msg = "Aegis Phoenix Suite v$($script:Version)`n" +
                       "Desarrollado por SOFTMAXTER`n`n" +
                       "Email: softmaxter@hotmail.com`n" +
                       "Blog: softmaxter.blogspot.com`n`n" +
                       "Herramientas de diagnóstico y mantenimiento de Windows."
                [System.Windows.Forms.MessageBox]::Show($msg, 'Acerca de Aegis', 0, 64) | Out-Null
            }
            default { Show-AegisSectionMenu -Section $option }
        }
    }
}

# =================================================================
#  Verificacion de Privilegios de Administrador
# =================================================================
if (-NOT ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "Este script necesita ser ejecutado como Administrador."
    Write-Host "Por favor, cierra esta ventana, usa AegisPhoenixSuite.exe o selecciona 'Ejecutar como Administrador'."
    Read-Host "Presiona Enter para salir."
    exit
}

# =================================================================
#  Control de Instancia Unica (Mutex Global)
# =================================================================
$Script:SingleInstanceMutexName  = "Global\SOFTMAXTER_AegisPhoenixSuite_SingleInstance"
$Script:SingleInstanceMutex      = $null
$Script:SingleInstanceMutexOwned = $false

try {
    $Script:SingleInstanceMutex = New-Object -TypeName System.Threading.Mutex -ArgumentList @($false, $Script:SingleInstanceMutexName) -ErrorAction Stop
    try {
        $Script:SingleInstanceMutexOwned = $Script:SingleInstanceMutex.WaitOne(0, $false)
    }
    catch [System.Threading.AbandonedMutexException] {
        # Si la sesion previa se cerro forzosamente, el sistema nos transfiere el bloqueo
        $Script:SingleInstanceMutexOwned = $true
    }
}
catch {
    $mutexError = $_.Exception.Message
    Release-SingleInstanceMutex
    # No cambiar a Local ni continuar sin bloqueo: seria una instancia sin
    # coordinacion con las que ya adquirieron el mutex global.
    Write-AegisWrappedHost "`n[ERROR] No se pudo adquirir el bloqueo global de instancia unica." -ForegroundColor Red
    Write-AegisWrappedHost "El programa no continuara para evitar conflictos en el Registro, servicios y respaldos del sistema." -ForegroundColor Yellow
    Write-AegisWrappedHost "Detalle: $mutexError" -ForegroundColor Gray
    Read-Host "Presiona Enter para salir."
    exit 1
}

if (-not $Script:SingleInstanceMutexOwned) {
    # Esta copia no es propietaria; cerrar su handle antes de mostrar el aviso.
    Release-SingleInstanceMutex
    try { [System.Console]::Beep(400, 250) } catch {}
    Write-Host ""
    Write-Host "  =======================================================" -ForegroundColor Red
    Write-Host "           !INSTANCIA EN EJECUCION DETECTADA!            " -ForegroundColor Yellow
    Write-Host "  =======================================================" -ForegroundColor Red
    Write-Host "  Aegis Phoenix Suite ya se encuentra abierto en otra ventana." -ForegroundColor White
    Write-Host "  Para evitar conflictos en el Registro, servicios y respaldos" -ForegroundColor Gray
    Write-Host "  del sistema, no se permiten instancias simultaneas." -ForegroundColor Gray
    Write-Host ""

    for ($sec = 3; $sec -ge 1; $sec--) {
        Write-Host "`r  [!] Esta ventana se cerrara automaticamente en $sec segundo(s)... " -NoNewline -ForegroundColor Cyan
        Start-Sleep -Seconds 1
    }
    Write-Host ""

    # Restaurar y traer al frente la ventana activa de Aegis Phoenix Suite al cerrar esta copia
    try {
        $winFocusDef = @'
using System;
using System.Runtime.InteropServices;
public static class WinFocusHelper {
    [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
}
'@
        if (-not ([System.Management.Automation.PSTypeName]'WinFocusHelper').Type) {
            Add-Type -TypeDefinition $winFocusDef -ErrorAction SilentlyContinue | Out-Null
        }
        $existingProc = Get-Process -Name "powershell", "pwsh", "WindowsTerminal", "AegisPhoenixSuite" -ErrorAction SilentlyContinue |
            Where-Object { $_.Id -ne $PID -and $_.MainWindowHandle -ne [IntPtr]::Zero -and $_.MainWindowTitle -like "*Aegis Phoenix Suite*" } |
            Select-Object -First 1
        if (-not $existingProc) {
            # Fallback: si la instancia activa tiene abierto un dialogo modal WinForms, su MainWindowTitle cambia al del modulo
            $cimMatch = Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe' OR Name = 'AegisPhoenixSuite.exe'" -ErrorAction SilentlyContinue |
                Where-Object { $_.ProcessId -ne $PID -and ($_.CommandLine -like "*AegisPhoenixSuite.ps1*" -or $_.Name -ieq 'AegisPhoenixSuite.exe') } |
                Select-Object -First 1
            if ($cimMatch) {
                $existingProc = Get-Process -Id $cimMatch.ProcessId -ErrorAction SilentlyContinue |
                    Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero }
            }
        }
        if ($existingProc) {
            if ([WinFocusHelper]::IsIconic($existingProc.MainWindowHandle)) {
                [WinFocusHelper]::ShowWindowAsync($existingProc.MainWindowHandle, 9) | Out-Null
            }
            [WinFocusHelper]::SetForegroundWindow($existingProc.MainWindowHandle) | Out-Null
        }
    } catch {}

    exit 1
}

# --- PUNTO DE ENTRADA (ENTRY POINT) BLINDADO ---
# Cubre tambien las salidas y errores de inicializacion anteriores al menu.
# El bloque try no crea otro scope: las funciones siguen viendo $Script:.
try {
    try { $Host.UI.RawUI.WindowTitle = "Aegis Phoenix Suite v$($script:Version) by SOFTMAXTER" } catch {}

    # =================================================================
    #  Registro Inicial y Rotacion de Logs
    # =================================================================
    [void](Initialize-AegisLogSession -MaxLogSizeMB 5)

    Write-Log -LogLevel INFO -Message "================================================="
    Write-Log -LogLevel INFO -Message "Aegis Phoenix Suite v$($script:Version) iniciado en modo Administrador."

    # --- CARGA DE CATALOGOS EXTERNOS ---
    Write-Host "Cargando catalogos..."
    try {
        . "$PSScriptRoot\Catalogos\Ajustes.ps1"
        . "$PSScriptRoot\Catalogos\Servicios.ps1"
        . "$PSScriptRoot\Catalogos\Bloatware.ps1"
        . "$PSScriptRoot\Catalogos\EventSolutions.ps1"
    }
    catch {
        Write-Error "Error critico: No se pudieron cargar los archivos de catalogo."
        Write-Error "Asegurate de que 'Ajustes.ps1', 'Servicios.ps1', 'Bloatware.ps1' y 'EventSolutions.ps1' existen en la subcarpeta 'Catalogos'."
        Write-Log -LogLevel ERROR -Message "Error critico al cargar catalogos: $($_.Exception.Message)"
        Read-Host "Presiona Enter para salir."
        Release-SingleInstanceMutex
        exit 1
    }

    # --- CARGA DE MODULOS FUNCIONALES (MISMO DIRECTORIO) ---
    $script:ModulosFallidos = New-Object System.Collections.Generic.List[string]
    $modulosDisponibles = @(Get-ChildItem -Path $PSScriptRoot -Filter "Modulo-*.ps1" -File -ErrorAction SilentlyContinue | Sort-Object Name)

    if ($modulosDisponibles.Count -eq 0) {
        Write-Log -LogLevel WARN -Message "No se encontraron archivos Modulo-*.ps1 en '$PSScriptRoot'."
    }

    # --- Deteccion de posibles duplicados ---
    $nombresBase = @($modulosDisponibles | ForEach-Object { $_.BaseName })
    $modulosOmitidos = New-Object System.Collections.Generic.List[string]
    $modulosACargar = New-Object System.Collections.Generic.List[System.IO.FileInfo]

    foreach ($modulo in $modulosDisponibles) {
        $esDuplicadoConParentesis = $modulo.BaseName -match '^(?<base>Modulo-.+?)\s*\(\d+\)$'
        $esDuplicadoConSufijo = $false
        if (-not $esDuplicadoConParentesis -and $modulo.BaseName -match '^(?<base>Modulo-.+?)[_\-\s]*(?<num>\d+)$') {
            $baseSinSufijo = $matches['base']
            if ($baseSinSufijo -in $nombresBase) { $esDuplicadoConSufijo = $true }
        }

        if ($esDuplicadoConParentesis -or $esDuplicadoConSufijo) {
            Write-Log -LogLevel WARN -Message "Posible duplicado omitido: '$($modulo.Name)' (coincide con otro modulo base)."
            [void]$modulosOmitidos.Add($modulo.Name)
            continue
        }
        [void]$modulosACargar.Add($modulo)
    }

    $modulosCargados = 0

    foreach ($modulo in $modulosACargar) {
        try {
            . $modulo.FullName
            $modulosCargados++
        }
        catch {
            Write-Log -LogLevel ERROR -Message "Fallo al cargar '$($modulo.Name)': $($_.Exception.Message) (Linea $($_.InvocationInfo.ScriptLineNumber))"
            [void]$script:ModulosFallidos.Add($modulo.Name)
        }
    }

    Write-Log -LogLevel INFO -Message "Modulos funcionales: $modulosCargados cargados | $($script:ModulosFallidos.Count) fallidos | $($modulosOmitidos.Count) omitidos."

    if ($modulosOmitidos.Count -gt 0) {
        Write-Host "`n[ADVERTENCIA] Se omitieron $($modulosOmitidos.Count) archivo(s) por parecer copias duplicadas:" -ForegroundColor Yellow
        foreach ($nombreOmitido in $modulosOmitidos) { Write-Host "  - $nombreOmitido" -ForegroundColor Yellow }
        Write-Host "Revisa cual es la version correcta y elimina las demas manualmente.`n" -ForegroundColor Yellow
        Start-Sleep -Seconds 2
    }

    if ($script:ModulosFallidos.Count -gt 0) {
        Write-Host "`n[ADVERTENCIA] $($script:ModulosFallidos.Count) modulo(s) no se cargaron correctamente:" -ForegroundColor Yellow
        foreach ($nombreModulo in $script:ModulosFallidos) { Write-Host "  - $nombreModulo" -ForegroundColor Yellow }
        Write-Host "Revisa Registro.log para mas detalles. Las opciones de esos modulos no estaran disponibles.`n" -ForegroundColor Yellow
        Start-Sleep -Seconds 2
    }

    # Consultar actualizaciones solo despues de validar archivos locales,
    # privilegios, instancia unica y rotacion de logs.
    Invoke-FullRepoUpdater

    try {
        # Iniciar el bucle principal
        Invoke-MainMenuLoop

        Write-Log -LogLevel INFO -Message "Sesion finalizada correctamente."
    }
    catch {
        Write-Log -LogLevel ERROR -Message "CRASH FATAL EN MENU PRINCIPAL: $_"
        Write-Error "Ocurrio un error inesperado en el nucleo del script."
        Write-Error $_
        Read-Host "Presiona Enter para salir..."
    }
}
finally {
    # Se ejecuta incluso si falla la carga de catalogos, el updater o el menu principal.
    # La liberacion es idempotente para las rutas que ya cerraron su handle.
    Release-SingleInstanceMutex
}

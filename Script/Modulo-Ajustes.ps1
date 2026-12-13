# =================================================================
#  Modulo-Ajustes
#
#  CONTENIDO   : Show-TweakManagerMenu
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                      : registro de eventos en el log de la suite
#    - Write-AegisJsonAtomic          : escritura atomica de archivos JSON (snapshots/config)
#    - New-AegisOperationJournal      : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal : cierra y guarda la bitacora de una operacion
#
#  CARGA       : . "$PSScriptRoot\Modulo-Ajustes.ps1"
#
#  NO modificar las firmas de funcion; el nucleo las invoca por nombre.
#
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

function Get-AegisTweakStableId {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][PSCustomObject]$Tweak)

    $text = "$($Tweak.Category)|$($Tweak.Name)"
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        return (([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))) -replace '-', '').Substring(0, 16))
    } finally { $sha.Dispose() }
}

function Get-AegisTweakText {
    param(
        [Parameter(Mandatory=$true)][string]$Key,
        [Parameter(Mandatory=$true)][string]$Fallback,
        [object[]]$FormatArgs = @()
    )

    if (Get-Command -Name Get-AegisString -ErrorAction SilentlyContinue) {
        $resolved = if ($FormatArgs -and $FormatArgs.Count -gt 0) {
            Get-AegisString $Key @FormatArgs
        } else {
            Get-AegisString $Key
        }
        if (-not [string]::IsNullOrWhiteSpace($resolved) -and $resolved -ne $Key) {
            return $resolved
        }
    }
    if ($FormatArgs -and $FormatArgs.Count -gt 0) {
        try { return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, $Fallback, [object[]]$FormatArgs) } catch {}
    }
    return $Fallback
}

function Get-AegisTweakCategoryKey {
    param([Parameter(Mandatory=$true)][string]$Category)

    switch ($Category) {
        'Comportamiento del Sistema y UI' { return 'catalog.tweak_categories.comportamiento_sistema_ui' }
        'Extras'                          { return 'catalog.tweak_categories.extras' }
        'Privacidad y Telemetria'         { return 'catalog.tweak_categories.privacidad_telemetria' }
        'Rendimiento de Red'              { return 'catalog.tweak_categories.rendimiento_red' }
        'Rendimiento del Sistema'         { return 'catalog.tweak_categories.rendimiento_sistema' }
        'Rendimiento UI'                  { return 'catalog.tweak_categories.rendimiento_ui' }
        'Seguridad'                       { return 'catalog.tweak_categories.seguridad' }
        'Windows 11 UI'                   { return 'catalog.tweak_categories.windows11_ui' }
        default                           { return $null }
    }
}

function Get-AegisTweakDisplayName {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][PSCustomObject]$Tweak)

    $stableId = Get-AegisTweakStableId -Tweak $Tweak
    return (Get-AegisTweakText -Key "catalog.tweaks.$stableId.n" -Fallback ([string]$Tweak.Name))
}

function Get-AegisTweakDisplayDescription {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][PSCustomObject]$Tweak)

    $stableId = Get-AegisTweakStableId -Tweak $Tweak
    return (Get-AegisTweakText -Key "catalog.tweaks.$stableId.d" -Fallback ([string]$Tweak.Description))
}

function Get-AegisTweakDisplayCategory {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][string]$Category)

    $key = Get-AegisTweakCategoryKey -Category $Category
    if ($key) {
        return (Get-AegisTweakText -Key $key -Fallback $Category)
    }
    return $Category
}

function Get-AegisRegistryValuesSnapshot {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][object[]]$Values)

    return @($Values | ForEach-Object {
        $registryPath = [string]$_.Path
        $registryName = [string]$_.Name
        $pathExisted = Test-Path -LiteralPath $registryPath
        $valueExisted = $false
        $value = $null
        $valueKind = $null
        if ($pathExisted) {
            $registryKey = Get-Item -LiteralPath $registryPath -ErrorAction Stop
            $valueExisted = $registryKey.GetValueNames() -contains $registryName
            if ($valueExisted) {
                $value = $registryKey.GetValue($registryName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                $valueKind = [string]$registryKey.GetValueKind($registryName)
            }
        }
        [ordered]@{ Path=$registryPath; Name=$registryName; PathExisted=$pathExisted; ValueExisted=$valueExisted; Value=$value; ValueKind=$valueKind }
    })
}

function ConvertTo-AegisRegistryDWord {
    param($Value)
    if ($Value -is [int]) { return $Value }
    $str = [string]$Value
    [uint32]$u = 0
    if ([uint32]::TryParse($str, [ref]$u)) {
        return [BitConverter]::ToInt32([BitConverter]::GetBytes($u), 0)
    }
    return [int]$Value
}

function Test-AegisRegistryValueEqual {
    param($CurrentValue, $ExpectedValue, [string]$RegistryType)
    if ($null -eq $CurrentValue) { return $false }
    if ($RegistryType -eq 'DWord') {
        try {
            $curInt = ConvertTo-AegisRegistryDWord $CurrentValue
            $expInt = ConvertTo-AegisRegistryDWord $ExpectedValue
            return ($curInt -eq $expInt)
        } catch {}
    }
    return ([string]$CurrentValue -eq [string]$ExpectedValue)
}

function Restore-AegisRegistryValuesSnapshot {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][object[]]$Values)

    foreach ($snapshot in @($Values)) {
        $path = [string]$snapshot.Path
        $name = [string]$snapshot.Name
        if ([bool]$snapshot.ValueExisted) {
            if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force -ErrorAction Stop | Out-Null }
            $value = $snapshot.Value
            switch ([string]$snapshot.ValueKind) {
                'DWord'       { $value = ConvertTo-AegisRegistryDWord $value }
                'QWord'       { $value = [long]$value }
                'Binary'      { $value = [byte[]]@($value) }
                'MultiString' { $value = [string[]]@($value) }
                default       { $value = [string]$value }
            }
            Set-ItemProperty -LiteralPath $path -Name $name -Value $value -Type ([string]$snapshot.ValueKind) -Force -ErrorAction Stop
        } elseif (Test-Path -LiteralPath $path) {
            Remove-ItemProperty -LiteralPath $path -Name $name -Force -ErrorAction SilentlyContinue
        }
    }
}

function New-AegisTweakBaseline {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][PSCustomObject]$Tweak)

    $backupDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'Backup\Tweaks'
    if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -Path $backupDir -ItemType Directory -Force -ErrorAction Stop | Out-Null }
    $stableId = Get-AegisTweakStableId -Tweak $Tweak
    $path = Join-Path $backupDir ("${stableId}_" + (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '.json')
    $snapshot = [ordered]@{
        SchemaVersion = 1
        StableId = $stableId
        Name = [string]$Tweak.Name
        Category = [string]$Tweak.Category
        Method = [string]$Tweak.Method
        CreatedAt = (Get-Date).ToString('o')
        CompletedAt = $null
        Status = 'Available'
        State = Get-TweakState -Tweak $Tweak
        Registry = $null
        CommandData = $null
    }
    if ($Tweak.Method -eq 'Registry') {
        $pathExisted = Test-Path -LiteralPath $Tweak.RegistryPath
        $valueExisted = $false
        $value = $null
        $valueKind = $null
        if ($pathExisted) {
            $registryKey = Get-Item -LiteralPath $Tweak.RegistryPath -ErrorAction Stop
            $valueExisted = $registryKey.GetValueNames() -contains [string]$Tweak.RegistryKey
            if ($valueExisted) {
                $value = $registryKey.GetValue([string]$Tweak.RegistryKey, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                $valueKind = [string]$registryKey.GetValueKind([string]$Tweak.RegistryKey)
            }
        }
        $snapshot.Registry = [ordered]@{
            Path = [string]$Tweak.RegistryPath
            Key = [string]$Tweak.RegistryKey
            PathExisted = $pathExisted
            ValueExisted = $valueExisted
            Value = $value
            ValueKind = $valueKind
        }
    } elseif ($Tweak.Method -eq 'Command' -and $Tweak.PSObject.Properties['SnapshotCommand'] -and $Tweak.SnapshotCommand -is [scriptblock]) {
        $snapshotCommand = $Tweak.SnapshotCommand
        $snapshot.CommandData = & $snapshotCommand
    }
    Write-AegisJsonAtomic -InputObject $snapshot -Path $path
    return [PSCustomObject]@{ Path=$path; Data=$snapshot }
}

function Get-AegisTweakBaseline {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][PSCustomObject]$Tweak)

    $backupDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'Backup\Tweaks'
    if (-not (Test-Path -LiteralPath $backupDir)) { return $null }
    $stableId = Get-AegisTweakStableId -Tweak $Tweak
    foreach ($file in @(Get-ChildItem -LiteralPath $backupDir -Filter "${stableId}_*.json" -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)) {
        try {
            $data = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            if ([int]$data.SchemaVersion -eq 1 -and $data.StableId -eq $stableId -and $data.Status -in @('Available','Failed')) {
                return [PSCustomObject]@{ Path=$file.FullName; Data=$data }
            }
        } catch { Write-Log -LogLevel WARN -Message "AJUSTES: Respaldo ilegible '$($file.FullName)': $($_.Exception.Message)" }
    }
    return $null
}

function Restore-AegisRegistryBaseline {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)]$Baseline)

    $snapshot = $Baseline.Data.Registry
    if (-not $snapshot) { throw (Get-AegisTweakText -Key 'tweaks.err_backup_no_registry' -Fallback 'El respaldo no contiene estado de registro.') }
    if ([bool]$snapshot.ValueExisted) {
        if (-not (Test-Path -LiteralPath ([string]$snapshot.Path))) {
            New-Item -Path ([string]$snapshot.Path) -Force -ErrorAction Stop | Out-Null
        }
        $value = $snapshot.Value
        switch ([string]$snapshot.ValueKind) {
            'DWord'       { $value = ConvertTo-AegisRegistryDWord $value }
            'QWord'       { $value = [long]$value }
            'Binary'      { $value = [byte[]]@($value) }
            'MultiString' { $value = [string[]]@($value) }
            default       { $value = [string]$value }
        }
        Set-ItemProperty -LiteralPath ([string]$snapshot.Path) -Name ([string]$snapshot.Key) -Value $value -Type ([string]$snapshot.ValueKind) -Force -ErrorAction Stop
    } elseif (Test-Path -LiteralPath ([string]$snapshot.Path)) {
        Remove-ItemProperty -LiteralPath ([string]$snapshot.Path) -Name ([string]$snapshot.Key) -Force -ErrorAction SilentlyContinue
    }
}

function Complete-AegisTweakBaseline {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)]$Baseline, [ValidateSet('Restored','Failed')][string]$Status)

    $completedAt = (Get-Date).ToString('o')
    if ($Baseline.Data -is [System.Collections.IDictionary]) {
        $Baseline.Data['Status'] = $Status
        $Baseline.Data['CompletedAt'] = $completedAt
    } else {
        $Baseline.Data | Add-Member -NotePropertyName 'Status' -NotePropertyValue $Status -Force
        $Baseline.Data | Add-Member -NotePropertyName 'CompletedAt' -NotePropertyValue $completedAt -Force
    }
    Write-AegisJsonAtomic -InputObject $Baseline.Data -Path $Baseline.Path
}

function Get-AegisReservedStorageState {
    [CmdletBinding()]
    param()

    $cmdletError = $null
    try {
        $getCommand = Get-Command -Name 'Get-WindowsReservedStorageState' -ErrorAction SilentlyContinue
        if (-not $getCommand) {
            Import-Module Dism -ErrorAction Stop
            $getCommand = Get-Command -Name 'Get-WindowsReservedStorageState' -ErrorAction SilentlyContinue
        }

        if ($getCommand) {
            $result = & $getCommand -ErrorAction Stop
            if ($null -eq $result) { throw (Get-AegisTweakText -Key 'tweaks.err_dism_no_result' -Fallback 'El cmdlet DISM no devolvio ningun resultado.') }

            # El objeto de DISM expone ReservedStorageState en versiones actuales;
            # algunas implementaciones/versiones pueden exponer State.
            $stateValue = $null
            foreach ($propertyName in @('ReservedStorageState', 'State')) {
                $stateProperty = $result.PSObject.Properties[$propertyName]
                if ($stateProperty -and $null -ne $stateProperty.Value) {
                    $stateValue = [string]$stateProperty.Value
                    break
                }
            }
            if ($null -eq $stateValue -and $result -is [string]) {
                $stateValue = [string]$result
            }

            $stateValue = ([string]$stateValue).Trim()
            if ($stateValue -match '^(?i:Enabled|Disabled)$') {
                return (Get-Culture).TextInfo.ToTitleCase($stateValue.ToLowerInvariant())
            }
            throw (Get-AegisTweakText -Key 'tweaks.err_dism_unknown_state' -Fallback "El cmdlet DISM devolvio un estado no reconocido: '{0}'." -FormatArgs @($stateValue))
        }
    } catch {
        $cmdletError = $_.Exception.Message
    }

    # Respaldo oficial: consultar DISM.exe. No se usa ShippedWithReserves como
    # fuente de estado porque ese valor no representa de forma fiable el estado
    # actual de la reserva en Windows moderno.
    $dismPath = Join-Path $env:SystemRoot 'System32\dism.exe'
    $dismError = $null
    if (Test-Path -LiteralPath $dismPath -PathType Leaf) {
        try {
            $dismOutput = & $dismPath /Online /Get-ReservedStorageState 2>&1
            $dismExitCode = $LASTEXITCODE
            $dismText = ($dismOutput | Out-String)
            if ($dismExitCode -ne 0) {
                throw (Get-AegisTweakText -Key 'tweaks.err_dism_exit_code' -Fallback 'DISM termino con codigo {0}. {1}' -FormatArgs @($dismExitCode, $dismText))
            }

            $stateMatch = [regex]::Match(
                $dismText,
                '(?im)(?:reserved\s+storage|almacenamiento\s+reservado)[^\r\n]*\b(deshabilitado|desactivado|disabled|habilitado|activado|enabled)\b'
            )
            if ($stateMatch.Success) {
                $stateWord = $stateMatch.Groups[1].Value.ToLowerInvariant()
                if ($stateWord -in @('enabled', 'habilitado', 'activado')) { return 'Enabled' }
                return 'Disabled'
            }
            throw (Get-AegisTweakText -Key 'tweaks.err_dism_unrecognized_output' -Fallback 'DISM no devolvio una linea reconocible con el estado de almacenamiento reservado. Salida: {0}' -FormatArgs @($dismText))
        } catch {
            $dismError = $_.Exception.Message
        }
    } else {
        $dismError = Get-AegisTweakText -Key 'tweaks.err_dism_not_found' -Fallback "No se encontro DISM.exe en '{0}'." -FormatArgs @($dismPath)
    }

    $details = @()
    if ($cmdletError) { $details += (Get-AegisTweakText -Key 'tweaks.err_dism_cmdlet_detail' -Fallback 'Cmdlet DISM: {0}' -FormatArgs @($cmdletError)) }
    if ($dismError) { $details += (Get-AegisTweakText -Key 'tweaks.err_dism_exe_detail' -Fallback 'DISM.exe: {0}' -FormatArgs @($dismError)) }
    throw ((Get-AegisTweakText -Key 'tweaks.err_reserved_storage_query' -Fallback 'No se pudo consultar de forma fiable el estado del Almacenamiento Reservado. ') + ($details -join ' | '))
}

function Set-AegisReservedStorageState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateSet('Enabled', 'Disabled')]
        [string]$State
    )

    $setCommand = Get-Command -Name 'Set-WindowsReservedStorageState' -ErrorAction SilentlyContinue
    if (-not $setCommand) {
        try {
            Import-Module Dism -ErrorAction Stop
            $setCommand = Get-Command -Name 'Set-WindowsReservedStorageState' -ErrorAction SilentlyContinue
        } catch {}
    }

    if ($setCommand) {
        & $setCommand -State $State -ErrorAction Stop | Out-Null
        return
    }

    $dismPath = Join-Path $env:SystemRoot 'System32\dism.exe'
    if (-not (Test-Path -LiteralPath $dismPath -PathType Leaf)) {
        throw (Get-AegisTweakText -Key 'tweaks.err_set_reserved_missing' -Fallback "No se encontro Set-WindowsReservedStorageState ni DISM.exe en '{0}'." -FormatArgs @($dismPath))
    }
    Invoke-AegisNativeProcess -FilePath $dismPath -ArgumentList @('/Online', '/Set-ReservedStorageState', "/State:$State") -TimeoutSeconds 180 -ValidExitCodes @(0) | Out-Null
}

function Get-TweakState {
    param(
        [Parameter(Mandatory=$true)]
        [PSCustomObject]$Tweak
    )

    try {
        if ($Tweak.PSObject.Properties['MinimumBuild']) {
            $currentBuild = [Environment]::OSVersion.Version.Build
            if ($currentBuild -lt [int]$Tweak.MinimumBuild) { return 'NotApplicable' }
        }
        # --- Logica para ajustes basados en el Registro de Windows ---
        if ($Tweak.Method -eq 'Registry') {
            # Si la ruta base del registro no existe, el ajuste no puede estar habilitado.
            if (-not (Test-Path -LiteralPath $Tweak.RegistryPath)) {
                return 'Disabled'
            }
            $currentValue = (Get-ItemProperty -LiteralPath $Tweak.RegistryPath -Name $Tweak.RegistryKey -ErrorAction SilentlyContinue).($Tweak.RegistryKey)
            $registryType = if ($Tweak.PSObject.Properties['RegistryType']) { [string]$Tweak.RegistryType } else { 'DWord' }

            if (Test-AegisRegistryValueEqual -CurrentValue $currentValue -ExpectedValue $Tweak.EnabledValue -RegistryType $registryType) {
                return 'Enabled'
            } else {
                return 'Disabled'
            }
        }
        # --- Logica para ajustes basados en Comandos ---
        elseif ($Tweak.Method -eq 'Command') {
            # Si un ajuste de comando no tiene un CheckCommand, no podemos saber su estado.
            if (-not $Tweak.CheckCommand) {
                $displayName = Get-AegisTweakDisplayName -Tweak $Tweak
                Write-Warning (Get-AegisTweakText -Key 'tweaks.warn_missing_checkcommand' -Fallback "El ajuste '{0}' es de tipo Comando pero no tiene un 'CheckCommand'." -FormatArgs @($displayName))
                return 'Unknown'
            }

            # Ejecuta el bloque de script de verificacion.
            $checkResult = & $Tweak.CheckCommand

            # Maneja el caso especial donde la verificacion no es aplicable en el sistema actual.
            if ($checkResult -is [string] -and $checkResult -eq 'NotApplicable') {
                return 'NotApplicable'
            }

            # La sintaxis anterior era el punto de fallo.
            if ($checkResult) {
                return 'Enabled'
            } else {
                return 'Disabled'
            }
        }
    } catch {
        # Captura cualquier error inesperado durante la verificacion.
        $displayName = Get-AegisTweakDisplayName -Tweak $Tweak
        Write-Warning (Get-AegisTweakText -Key 'tweaks.warn_check_error' -Fallback "Error al verificar el estado de '{0}': {1}" -FormatArgs @($displayName, $_))
        return 'Unknown'
    }

    return 'Unknown'
}

# --- FUNCIoN 2: El Ejecutor ---

function Set-TweakState {
    param(
        [Parameter(Mandatory=$true)]
        [PSCustomObject]$Tweak,

        [Parameter(Mandatory=$true)]
        [ValidateSet('Enable', 'Disable')]
        [string]$Action
    )

    $displayName = Get-AegisTweakDisplayName -Tweak $Tweak
    $actionVerb = if ($Action -eq 'Enable') {
        Get-AegisTweakText -Key 'tweaks.action_enable_verb' -Fallback 'activar'
    } else {
        Get-AegisTweakText -Key 'tweaks.action_disable_verb' -Fallback 'restaurar'
    }
    Write-Host (Get-AegisTweakText -Key 'tweaks.console_applying' -Fallback " -> Aplicando '{0}' al ajuste '{1}'..." -FormatArgs @($actionVerb, $displayName)) -ForegroundColor Yellow
    Write-Log -LogLevel INFO -Message "Intentando aplicar '$Action' al ajuste '$($Tweak.Name)' en la categoria '$($Tweak.Category)'."
    $baseline = $null
    try {
        if ($Action -eq 'Enable') {
            $currentState = Get-TweakState -Tweak $Tweak
            if ($currentState -eq 'NotApplicable') { throw (Get-AegisTweakText -Key 'tweaks.err_not_applicable' -Fallback 'El ajuste no es aplicable en este equipo.') }
            if ($currentState -eq 'Unknown') { throw (Get-AegisTweakText -Key 'tweaks.err_unknown_initial_state' -Fallback 'No se pudo determinar el estado inicial; no se aplicaran cambios a ciegas.') }
            if ($currentState -eq 'Enabled') {
                Write-Host (Get-AegisTweakText -Key 'tweaks.console_already_enabled' -Fallback '    [INFO] El ajuste ya estaba activado.') -ForegroundColor Gray
                return $true
            }
            $baseline = New-AegisTweakBaseline -Tweak $Tweak
            if ($Tweak.Method -eq 'Registry') {
                if (-not (Test-Path -LiteralPath $Tweak.RegistryPath)) { New-Item -Path $Tweak.RegistryPath -Force | Out-Null }
                $registryType = if ($Tweak.PSObject.Properties['RegistryType']) { [string]$Tweak.RegistryType } else { 'DWord' }
                $writeValue = if ($registryType -eq 'DWord') { ConvertTo-AegisRegistryDWord $Tweak.EnabledValue } else { $Tweak.EnabledValue }
                Set-ItemProperty -LiteralPath $Tweak.RegistryPath -Name $Tweak.RegistryKey -Value $writeValue -Type $registryType -Force -ErrorAction Stop
            }
            elseif ($Tweak.Method -eq 'Command') {
                if ($Tweak.EnableCommand -isnot [scriptblock]) { throw (Get-AegisTweakText -Key 'tweaks.err_no_enable_cmd' -Fallback 'No hay EnableCommand valido.') }
                $global:LASTEXITCODE = 0
                & $Tweak.EnableCommand
                if ($LASTEXITCODE -ne 0) { throw (Get-AegisTweakText -Key 'tweaks.err_native_exit_code' -Fallback 'El comando nativo termino con codigo {0}.' -FormatArgs @($LASTEXITCODE)) }
            } else {
                throw (Get-AegisTweakText -Key 'tweaks.err_unsupported_method' -Fallback "Metodo de ajuste no compatible: '{0}'." -FormatArgs @($Tweak.Method))
            }
        }
        else { # $Action -eq 'Disable'
            $baseline = Get-AegisTweakBaseline -Tweak $Tweak
            if ($Tweak.Method -eq 'Registry') {
                if ($baseline -and $baseline.Data.Registry) {
                    Restore-AegisRegistryBaseline -Baseline $baseline
                    Write-Host (Get-AegisTweakText -Key 'tweaks.console_restored_backup' -Fallback '    - Restaurado al valor real respaldado.') -ForegroundColor Gray
                }
                elseif (Test-Path -LiteralPath $Tweak.RegistryPath) {
                    Write-Warning (Get-AegisTweakText -Key 'tweaks.warn_no_backup_fallback' -Fallback 'No existe respaldo previo; se usara el valor de compatibilidad del catalogo.')
                    if ($null -ne $Tweak.PSObject.Properties['DefaultValue']) {
                        $registryType = if ($Tweak.PSObject.Properties['RegistryType']) { [string]$Tweak.RegistryType } else { 'DWord' }
                        $defaultVal = if ($registryType -eq 'DWord') { ConvertTo-AegisRegistryDWord $Tweak.DefaultValue } else { $Tweak.DefaultValue }
                        Set-ItemProperty -LiteralPath $Tweak.RegistryPath -Name $Tweak.RegistryKey -Value $defaultVal -Type $registryType -Force -ErrorAction Stop
                        Write-Host (Get-AegisTweakText -Key 'tweaks.console_restored_default' -Fallback '    - Restaurado al valor por defecto.') -ForegroundColor Gray
                    }
                    else {
                        Remove-ItemProperty -LiteralPath $Tweak.RegistryPath -Name $Tweak.RegistryKey -Force -ErrorAction SilentlyContinue
                        Write-Host (Get-AegisTweakText -Key 'tweaks.console_removed_reg_prop' -Fallback '    - Propiedad de registro eliminada para restaurar el comportamiento por defecto.') -ForegroundColor Gray
                    }
                }
            }
            elseif ($Tweak.Method -eq 'Command') {
                $global:LASTEXITCODE = 0
                if ($baseline -and $null -ne $baseline.Data.CommandData -and
                    $Tweak.PSObject.Properties['RestoreCommand'] -and $Tweak.RestoreCommand -is [scriptblock]) {
                    $restoreCommand = $Tweak.RestoreCommand
                    & $restoreCommand $baseline.Data.CommandData
                } else {
                    if ($Tweak.DisableCommand -isnot [scriptblock]) { throw (Get-AegisTweakText -Key 'tweaks.err_no_disable_cmd' -Fallback 'No hay DisableCommand valido.') }
                    & $Tweak.DisableCommand
                }
                if ($LASTEXITCODE -ne 0) { throw (Get-AegisTweakText -Key 'tweaks.err_native_exit_code' -Fallback 'El comando nativo termino con codigo {0}.' -FormatArgs @($LASTEXITCODE)) }
            } else {
                throw (Get-AegisTweakText -Key 'tweaks.err_unsupported_method' -Fallback "Metodo de ajuste no compatible: '{0}'." -FormatArgs @($Tweak.Method))
            }
        }

        $verifiedState = Get-TweakState -Tweak $Tweak
        if ($Action -eq 'Enable' -and $verifiedState -ne 'Enabled') {
            throw (Get-AegisTweakText -Key 'tweaks.err_post_check_state' -Fallback "La verificacion posterior devolvio '{0}'." -FormatArgs @($verifiedState))
        }
        $baselineExpectedEnabled = $baseline -and [string]$baseline.Data.State -eq 'Enabled'
        if ($Action -eq 'Disable' -and $Tweak.Method -eq 'Command' -and $verifiedState -eq 'Enabled' -and -not $baselineExpectedEnabled) {
            throw (Get-AegisTweakText -Key 'tweaks.err_still_enabled' -Fallback 'La verificacion posterior indica que el ajuste continua activado.')
        }
        if ($Action -eq 'Disable' -and $baseline) { Complete-AegisTweakBaseline -Baseline $baseline -Status 'Restored' }
        Write-Host (Get-AegisTweakText -Key 'tweaks.console_action_ok' -Fallback '    [OK] Accion completada.') -ForegroundColor Green
        Write-Log -LogLevel ACTION -Message "El ajuste '$($Tweak.Name)' se establecio a '$Action' exitosamente."
        return $true
    } catch {
        if ($_.Exception.Message -eq 'AEGIS_CANCELLED') {
            if ($Action -eq 'Enable' -and $baseline -and (Test-Path -LiteralPath $baseline.Path)) {
                Remove-Item -LiteralPath $baseline.Path -Force -ErrorAction SilentlyContinue
            }
            Write-Host (Get-AegisTweakText -Key 'tweaks.console_skipped_cancelled' -Fallback '    [OMITIDO] Ajuste cancelado por el usuario o por proteccion de hardware.') -ForegroundColor Yellow
            Write-Log -LogLevel INFO -Message "AJUSTES: '$($Tweak.Name)' cancelado sin aplicar cambios."
            return 'Cancelled'
        }
        if ($Action -eq 'Enable' -and $baseline -and (Test-Path -LiteralPath $baseline.Path)) {
            $postFailState = Get-TweakState -Tweak $Tweak
            if ($postFailState -eq $baseline.Data.State) {
                Remove-Item -LiteralPath $baseline.Path -Force -ErrorAction SilentlyContinue
            }
        }
        if ($Action -eq 'Disable' -and $baseline) {
            try { Complete-AegisTweakBaseline -Baseline $baseline -Status 'Failed' } catch {}
        }
        Write-Error (Get-AegisTweakText -Key 'tweaks.err_modify_failed' -Fallback "No se pudo modificar el ajuste '{0}'. Error: {1}" -FormatArgs @($displayName, $_.Exception.Message))
        Write-Log -LogLevel ERROR -Message "Fallo al modificar '$($Tweak.Name)'. Motivo: $($_.Exception.Message)"
        return $false
    }
}

function Show-TweakManagerMenu {
    # Validar Catalogo
    if ($null -eq $script:SystemTweaks) {
        try { . "$PSScriptRoot\Catalogos\Ajustes.ps1" } catch { 
            [System.Windows.Forms.MessageBox]::Show(
                (Get-AegisTweakText -Key 'tweaks.err_load_catalog' -Fallback 'Error cargando catalogo.'),
                (Get-AegisTweakText -Key 'common.error' -Fallback 'Error'),
                0, 16
            ) | Out-Null
            return
        }
    }

    if (-not (Get-Command -Name 'Get-AegisAvailablePresets' -ErrorAction SilentlyContinue)) {
        $presetsModPath = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'Modulo-Presets.ps1'
        if (Test-Path -LiteralPath $presetsModPath -PathType Leaf) {
            try { . $presetsModPath } catch {}
        }
    }

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    # --- 1. FORMULARIO ---
    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisTweakText -Key 'tweaks.window_title' -Fallback 'Aegis Phoenix - Gestor de Ajustes'
    $form.Size = New-Object System.Drawing.Size(980, 756)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $form.ForeColor = [System.Drawing.Color]::White

    # --- 2. PANEL DE FILTROS ---
    $lblCat = New-Object System.Windows.Forms.Label
    $lblCat.Text = Get-AegisTweakText -Key 'tweaks.lbl_category' -Fallback 'Categoria:'
    $lblCat.Location = New-Object System.Drawing.Point(20, 23)
    $lblCat.AutoSize = $true
    $lblCat.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($lblCat)

    $cmbCategory = New-Object System.Windows.Forms.ComboBox
    $cmbCategory.Location = New-Object System.Drawing.Point(100, 20)
    $cmbCategory.Width = 250
    $cmbCategory.DropDownStyle = "DropDownList"
    $cmbCategory.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $cmbCategory.ForeColor = [System.Drawing.Color]::White
    $cmbCategory.FlatStyle = "Flat"
    $categoryByIndex = [System.Collections.Generic.List[string]]::new()
    $cmbCategory.Items.Add((Get-AegisTweakText -Key 'tweaks.cat_all' -Fallback '--- TODAS LAS CATEGORIAS ---')) | Out-Null
    [void]$categoryByIndex.Add('__ALL__')
    
    # Las entradas ocultas se conservan para compatibilidad, pero no se ofrecen
    # porque no tienen un beneficio universal o una restauracion segura.
    $visibleTweaks = @($script:SystemTweaks | Where-Object { -not ($_.PSObject.Properties['Hidden'] -and $_.Hidden) })
    $categoryEntries = @($visibleTweaks | Select-Object -ExpandProperty Category -Unique | ForEach-Object {
        [PSCustomObject]@{
            Canonical = [string]$_
            Display   = Get-AegisTweakDisplayCategory -Category ([string]$_)
        }
    } | Sort-Object Display)
    foreach ($entry in $categoryEntries) {
        $cmbCategory.Items.Add($entry.Display) | Out-Null
        [void]$categoryByIndex.Add($entry.Canonical)
    }
    $cmbCategory.SelectedIndex = 0
    $form.Controls.Add($cmbCategory)

    # -- OPTIMIZACIoN: CAJA DE BuSQUEDA --
    $lblSearch = New-Object System.Windows.Forms.Label
    $lblSearch.Text = Get-AegisTweakText -Key 'tweaks.lbl_search' -Fallback 'Buscar:'
    $lblSearch.Location = New-Object System.Drawing.Point(370, 23)
    $lblSearch.AutoSize = $true
    $lblSearch.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($lblSearch)

    $txtSearch = New-Object System.Windows.Forms.TextBox
    $txtSearch.Location = New-Object System.Drawing.Point(430, 20)
    $txtSearch.Width = 250
    $txtSearch.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $txtSearch.ForeColor = [System.Drawing.Color]::Yellow
    $txtSearch.BorderStyle = "FixedSingle"
    $form.Controls.Add($txtSearch)

    $btnRefresh = New-Object System.Windows.Forms.Button
    $btnRefresh.Text = Get-AegisTweakText -Key 'tweaks.btn_refresh' -Fallback 'Refrescar'
    $btnRefresh.Location = New-Object System.Drawing.Point(700, 18)
    $btnRefresh.Size = New-Object System.Drawing.Size(100, 26)
    $btnRefresh.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnRefresh.ForeColor = [System.Drawing.Color]::White
    $btnRefresh.FlatStyle = "Flat"
    $form.Controls.Add($btnRefresh)

    # -- BARRA DE PRESETS --
    $lblPreset = New-Object System.Windows.Forms.Label
    $lblPreset.Text = Get-AegisTweakText -Key 'presets.lbl_preset' -Fallback 'Preset:'
    $lblPreset.Location = New-Object System.Drawing.Point(20, 60)
    $lblPreset.AutoSize = $true
    $lblPreset.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($lblPreset)

    $cmbPreset = New-Object System.Windows.Forms.ComboBox
    $cmbPreset.Location = New-Object System.Drawing.Point(100, 57)
    $cmbPreset.Width = 250
    $cmbPreset.DropDownStyle = "DropDownList"
    $cmbPreset.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $cmbPreset.ForeColor = [System.Drawing.Color]::Cyan
    $cmbPreset.FlatStyle = "Flat"
    $form.Controls.Add($cmbPreset)

    $btnApplyPreset = New-Object System.Windows.Forms.Button
    $btnApplyPreset.Text = Get-AegisTweakText -Key 'presets.btn_mark_preset' -Fallback 'Marcar Preset'
    $btnApplyPreset.Location = New-Object System.Drawing.Point(365, 55)
    $btnApplyPreset.Size = New-Object System.Drawing.Size(125, 26)
    $btnApplyPreset.BackColor = [System.Drawing.Color]::FromArgb(0, 102, 164)
    $btnApplyPreset.ForeColor = [System.Drawing.Color]::White
    $btnApplyPreset.FlatStyle = "Flat"
    $form.Controls.Add($btnApplyPreset)

    $btnSavePreset = New-Object System.Windows.Forms.Button
    $btnSavePreset.Text = Get-AegisTweakText -Key 'presets.btn_save_preset' -Fallback 'Guardar Preset...'
    $btnSavePreset.Location = New-Object System.Drawing.Point(500, 55)
    $btnSavePreset.Size = New-Object System.Drawing.Size(140, 26)
    $btnSavePreset.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnSavePreset.ForeColor = [System.Drawing.Color]::White
    $btnSavePreset.FlatStyle = "Flat"
    $form.Controls.Add($btnSavePreset)

    $btnLoadPreset = New-Object System.Windows.Forms.Button
    $btnLoadPreset.Text = Get-AegisTweakText -Key 'presets.btn_load_json' -Fallback 'Cargar JSON...'
    $btnLoadPreset.Location = New-Object System.Drawing.Point(650, 55)
    $btnLoadPreset.Size = New-Object System.Drawing.Size(140, 26)
    $btnLoadPreset.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnLoadPreset.ForeColor = [System.Drawing.Color]::White
    $btnLoadPreset.FlatStyle = "Flat"
    $form.Controls.Add($btnLoadPreset)

    $btnClearChecks = New-Object System.Windows.Forms.Button
    $btnClearChecks.Text = Get-AegisTweakText -Key 'presets.btn_clear_checks' -Fallback 'Desmarcar'
    $btnClearChecks.Location = New-Object System.Drawing.Point(800, 55)
    $btnClearChecks.Size = New-Object System.Drawing.Size(140, 26)
    $btnClearChecks.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnClearChecks.ForeColor = [System.Drawing.Color]::White
    $btnClearChecks.FlatStyle = "Flat"
    $form.Controls.Add($btnClearChecks)

    $presetByIndex = [System.Collections.Generic.List[object]]::new()
    $RefreshPresetsCombo = {
        $cmbPreset.Items.Clear()
        $presetByIndex.Clear()
        $cmbPreset.Items.Add((Get-AegisTweakText -Key 'presets.cmb_placeholder' -Fallback '--- Seleccionar preset ---')) | Out-Null
        [void]$presetByIndex.Add($null)
        if (Get-Command -Name 'Get-AegisAvailablePresets' -ErrorAction SilentlyContinue) {
            foreach ($pr in @(Get-AegisAvailablePresets -Scope 'Tweaks')) {
                $prefix = if ($pr.IsBuiltIn) { '' } else { '[Custom] ' }
                $cmbPreset.Items.Add("$prefix$($pr.DisplayName) ($($pr.TweakIds.Count))") | Out-Null
                [void]$presetByIndex.Add($pr)
            }
        }
        $cmbPreset.SelectedIndex = 0
    }
    & $RefreshPresetsCombo

    # --- 3. DATAGRIDVIEW OPTIMIZADO ---
    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Location = New-Object System.Drawing.Point(20, 96)
    $grid.Size = New-Object System.Drawing.Size(920, 420)
    $grid.BackgroundColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $grid.BorderStyle = "None"
    $grid.GridColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $grid.RowHeadersVisible = $false
    $grid.AllowUserToAddRows = $false
    $grid.SelectionMode = "FullRowSelect"
    $grid.MultiSelect = $false
    $grid.AutoSizeColumnsMode = "Fill"
    
    # -- OPTIMIZACIoN: DOBLE BuFER PARA EVITAR PARPADEO --
    $type = $grid.GetType()
    $prop = $type.GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]::Instance -bor [System.Reflection.BindingFlags]::NonPublic)
    $prop.SetValue($grid, $true, $null)

    # Estilos
    $defaultStyle = New-Object System.Windows.Forms.DataGridViewCellStyle
    $defaultStyle.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $defaultStyle.ForeColor = [System.Drawing.Color]::White
    $defaultStyle.SelectionBackColor = [System.Drawing.Color]::FromArgb(80, 80, 80)
    $defaultStyle.SelectionForeColor = [System.Drawing.Color]::White
    $grid.DefaultCellStyle = $defaultStyle
    $grid.ColumnHeadersDefaultCellStyle = $defaultStyle
    $grid.EnableHeadersVisualStyles = $false

    # Columnas
    $colCheck = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
    $colCheck.HeaderText = Get-AegisTweakText -Key 'tweaks.col_check' -Fallback 'X'
    $colCheck.Width = 30
    $colCheck.Name = "Check"
    $grid.Columns.Add($colCheck) | Out-Null

    $colName = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colName.HeaderText = Get-AegisTweakText -Key 'tweaks.col_name' -Fallback 'Ajuste'
    $colName.Name = "Name"
    $colName.ReadOnly = $true
    $colName.Width = 350
    $grid.Columns.Add($colName) | Out-Null

    $colStatus = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colStatus.HeaderText = Get-AegisTweakText -Key 'tweaks.col_status' -Fallback 'Estado'
    $colStatus.Name = "Status"
    $colStatus.ReadOnly = $true
    $colStatus.Width = 100
    $grid.Columns.Add($colStatus) | Out-Null

    $colReboot = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colReboot.HeaderText = Get-AegisTweakText -Key 'tweaks.col_reboot' -Fallback 'Requiere'
    $colReboot.Name = "Reboot"
    $colReboot.ReadOnly = $true
    $colReboot.Width = 120
    $grid.Columns.Add($colReboot) | Out-Null

    $colCat = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colCat.HeaderText = Get-AegisTweakText -Key 'tweaks.col_category' -Fallback 'Categoria'
    $colCat.Name = "Category"
    $colCat.ReadOnly = $true
    $colCat.Width = 150
    $grid.Columns.Add($colCat) | Out-Null

    $form.Controls.Add($grid)

    # --- 4. PANEL DESCRIPCION ---
    $grpDesc = New-Object System.Windows.Forms.GroupBox
    $grpDesc.Text = Get-AegisTweakText -Key 'tweaks.grp_details' -Fallback 'Detalles'
    $grpDesc.ForeColor = [System.Drawing.Color]::LightGray
    $grpDesc.Location = New-Object System.Drawing.Point(20, 526)
    $grpDesc.Size = New-Object System.Drawing.Size(920, 80)
    $form.Controls.Add($grpDesc)

    $lblDesc = New-Object System.Windows.Forms.Label
    $lblDesc.Text = Get-AegisTweakText -Key 'tweaks.lbl_select_tweak' -Fallback 'Selecciona un ajuste...'
    $lblDesc.Location = New-Object System.Drawing.Point(10, 20)
    $lblDesc.Size = New-Object System.Drawing.Size(900, 50)
    $lblDesc.ForeColor = [System.Drawing.Color]::White
    $grpDesc.Controls.Add($lblDesc)

    # --- 5. BARRA DE PROGRESO Y BOTONES ---
    $progressBar = New-Object System.Windows.Forms.ProgressBar
    $progressBar.Location = New-Object System.Drawing.Point(20, 611)
    $progressBar.Size = New-Object System.Drawing.Size(920, 12)
    $progressBar.Style = "Continuous"
    $progressBar.Visible = $false
    $form.Controls.Add($progressBar)

    $btnEnable = New-Object System.Windows.Forms.Button
    $btnEnable.Text = Get-AegisTweakText -Key 'tweaks.btn_enable' -Fallback 'ACTIVAR / OPTIMIZAR'
    $btnEnable.Location = New-Object System.Drawing.Point(680, 630)
    $btnEnable.Size = New-Object System.Drawing.Size(260, 40)
    $btnEnable.BackColor = [System.Drawing.Color]::SeaGreen
    $btnEnable.ForeColor = [System.Drawing.Color]::White
    $btnEnable.FlatStyle = "Flat"
    $btnEnable.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnEnable)

    $btnRestore = New-Object System.Windows.Forms.Button
    $btnRestore.Text = Get-AegisTweakText -Key 'tweaks.btn_restore' -Fallback 'RESTAURAR RESPALDO'
    $btnRestore.Location = New-Object System.Drawing.Point(400, 630)
    $btnRestore.Size = New-Object System.Drawing.Size(260, 40)
    $btnRestore.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnRestore.ForeColor = [System.Drawing.Color]::White
    $btnRestore.FlatStyle = "Flat"
    $form.Controls.Add($btnRestore)

    $btnSelectAll = New-Object System.Windows.Forms.Button
    $btnSelectAll.Text = Get-AegisTweakText -Key 'tweaks.btn_select_all' -Fallback 'Marcar Todo'
    $btnSelectAll.Location = New-Object System.Drawing.Point(20, 635)
    $btnSelectAll.Size = New-Object System.Drawing.Size(120, 30)
    $btnSelectAll.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnSelectAll.FlatStyle = "Flat"
    $form.Controls.Add($btnSelectAll)

    $lblInfo = New-Object System.Windows.Forms.Label
    $lblInfo.Location = New-Object System.Drawing.Point(20, 678)
    $lblInfo.AutoSize = $true
    $lblInfo.ForeColor = [System.Drawing.Color]::Orange
    $form.Controls.Add($lblInfo)

    # --- VARIABLES Y CACHE ---
    $tweakCache = @{}
    $stateCache = @{}
    $boldGridFont = New-Object System.Drawing.Font($grid.Font, [System.Drawing.FontStyle]::Bold)

    # --- LOGICA DE RENDERIZADO EN MEMORIA (RAPIDA - FILTRADO) ---
    $RenderGrid = {
        $grid.SuspendLayout()
        $grid.Rows.Clear()

        $catIdx = $cmbCategory.SelectedIndex
        $selectedCanonical = if ($catIdx -ge 0 -and $catIdx -lt $categoryByIndex.Count) { $categoryByIndex[$catIdx] } else { '__ALL__' }
        $items = if ($selectedCanonical -eq '__ALL__') { $visibleTweaks }
                 else { @($visibleTweaks | Where-Object { $_.Category -eq $selectedCanonical }) }

        $searchText = $txtSearch.Text.Trim()
        if (-not [string]::IsNullOrWhiteSpace($searchText)) {
            $items = @($items | Where-Object {
                $dispName = Get-AegisTweakDisplayName -Tweak $_
                $dispDesc = Get-AegisTweakDisplayDescription -Tweak $_
                $dispName.IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                $dispDesc.IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                ([string]$_.Name).IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                ([string]$_.Description).IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
            })
        }

        $txtRebootPc       = Get-AegisTweakText -Key 'tweaks.reboot_pc' -Fallback 'Reiniciar PC'
        $txtRebootExplorer = Get-AegisTweakText -Key 'tweaks.reboot_explorer' -Fallback 'Reiniciar Explorer'
        $txtRebootSession  = Get-AegisTweakText -Key 'tweaks.reboot_session' -Fallback 'Cerrar Sesion'
        $txtRebootNone     = Get-AegisTweakText -Key 'tweaks.reboot_none' -Fallback '-'
        $txtStateEnabled   = Get-AegisTweakText -Key 'tweaks.state_enabled' -Fallback 'Activado'
        $txtStateDisabled  = Get-AegisTweakText -Key 'tweaks.state_disabled' -Fallback 'Desactivado'
        $txtStateNa        = Get-AegisTweakText -Key 'tweaks.state_na' -Fallback 'N/A'
        $txtStateUnknown   = Get-AegisTweakText -Key 'tweaks.state_unknown' -Fallback 'Desconocido'

        foreach ($tweak in $items) {
            $stableId = Get-AegisTweakStableId -Tweak $tweak
            $tweakCache[$stableId] = $tweak

            $rowId = $grid.Rows.Add()
            $row = $grid.Rows[$rowId]
            $row.Tag = $stableId

            $row.Cells["Name"].Value = Get-AegisTweakDisplayName -Tweak $tweak
            $row.Cells["Category"].Value = Get-AegisTweakDisplayCategory -Category ([string]$tweak.Category)

            $rebootTxt = switch ($tweak.RestartNeeded) {
                "Reboot"   { $txtRebootPc }
                "Explorer" { $txtRebootExplorer }
                "Session"  { $txtRebootSession }
                default    { $txtRebootNone }
            }
            $row.Cells["Reboot"].Value = $rebootTxt

            $state = if ($stateCache.ContainsKey($stableId)) { $stateCache[$stableId] } else { 'Unknown' }

            if ($state -eq 'Enabled') {
                $row.Cells["Status"].Value = $txtStateEnabled
                $row.Cells["Status"].Style.ForeColor = [System.Drawing.Color]::LightGreen
                $row.Cells["Name"].Style.Font = $boldGridFont
            }
            elseif ($state -eq 'Disabled') {
                $row.Cells["Status"].Value = $txtStateDisabled
                $row.Cells["Status"].Style.ForeColor = [System.Drawing.Color]::Salmon
            }
            else {
                $row.Cells["Status"].Value = if ($state -eq 'NotApplicable') { $txtStateNa } else { $txtStateUnknown }
                $row.Cells["Check"].ReadOnly = $true
                $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::Silver
            }
        }

        $grid.ResumeLayout()
        $grid.ClearSelection()
    }

    $SetBusy = {
        param([bool]$Busy)
        $enabled = -not $Busy
        $btnEnable.Enabled      = $enabled
        $btnRestore.Enabled     = $enabled
        $btnSelectAll.Enabled   = $enabled
        $btnRefresh.Enabled     = $enabled
        $cmbCategory.Enabled    = $enabled
        $txtSearch.Enabled      = $enabled
        $cmbPreset.Enabled      = $enabled
        $btnApplyPreset.Enabled = $enabled
        $btnSavePreset.Enabled  = $enabled
        $btnLoadPreset.Enabled  = $enabled
        $btnClearChecks.Enabled = $enabled
        $form.Cursor = if ($Busy) { [System.Windows.Forms.Cursors]::WaitCursor } else { [System.Windows.Forms.Cursors]::Default }
    }

    # --- LOGICA DE CARGA REAL DE ESTADOS (SOLO AL ABRIR / REFRESCAR / APLICAR) ---
    $LoadGrid = {
        & $SetBusy -Busy $true
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = [Math]::Max(1, $visibleTweaks.Count)
        $progressBar.Visible = $true
        $lblInfo.Text = Get-AegisTweakText -Key 'tweaks.info_checking_states' -Fallback 'Consultando estado actual de ajustes ({0}/{1})...' -FormatArgs @(0, $visibleTweaks.Count)
        $form.Refresh()
        [System.Windows.Forms.Application]::DoEvents()

        $swUi = [Diagnostics.Stopwatch]::StartNew()
        $lastUiMs = -1000L
        $loadedCount = 0
        try {
            $stateCache.Clear()
            $tweakCache.Clear()
            foreach ($tweak in $visibleTweaks) {
                $stableId = Get-AegisTweakStableId -Tweak $tweak
                $tweakCache[$stableId] = $tweak
                $stateCache[$stableId] = Get-TweakState -Tweak $tweak
                $loadedCount++
                $progressBar.Value = [Math]::Min($loadedCount, $progressBar.Maximum)
                if (($swUi.ElapsedMilliseconds - $lastUiMs) -ge 100 -or $loadedCount -eq $visibleTweaks.Count) {
                    $lastUiMs = $swUi.ElapsedMilliseconds
                    $lblInfo.Text = Get-AegisTweakText -Key 'tweaks.info_checking_states' -Fallback 'Consultando estado actual de ajustes ({0}/{1})...' -FormatArgs @($loadedCount, $visibleTweaks.Count)
                    $form.Refresh()
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
        } finally {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            $lblInfo.Text = ""
            & $SetBusy -Busy $false
        }
        & $RenderGrid
    }

    # --- EVENTOS ---
    $form.Add_Shown({ & $LoadGrid })
    $btnRefresh.Add_Click({ & $LoadGrid })
    $cmbCategory.Add_SelectedIndexChanged({ & $RenderGrid })

    # Busqueda en memoria sin re-consultar powercfg/bcdedit/DISM en cada tecla
    $txtSearch.Add_KeyUp({ & $RenderGrid })

    $grid.Add_SelectionChanged({
        if ($grid.SelectedRows.Count -gt 0) {
            $stableId = [string]$grid.SelectedRows[0].Tag
            if (-not [string]::IsNullOrEmpty($stableId) -and $tweakCache.ContainsKey($stableId)) {
                $selectedTweak = $tweakCache[$stableId]
                $desc = Get-AegisTweakDisplayDescription -Tweak $selectedTweak
                $riskRaw = if ($selectedTweak.PSObject.Properties['RiskLevel']) { [string]$selectedTweak.RiskLevel } else { 'Normal' }
                $riskLabel = if ($riskRaw -eq 'High') {
                    Get-AegisTweakText -Key 'tweaks.risk_high' -Fallback 'Alto'
                } else {
                    Get-AegisTweakText -Key 'tweaks.risk_normal' -Fallback 'Normal'
                }
                if (-not [string]::IsNullOrWhiteSpace($desc)) {
                    $lblDesc.Text = Get-AegisTweakText -Key 'tweaks.details_risk_desc' -Fallback 'Riesgo: {0} | {1}' -FormatArgs @($riskLabel, $desc)
                } else {
                    $lblDesc.Text = Get-AegisTweakText -Key 'tweaks.details_no_desc' -Fallback 'Sin descripcion disponible para este ajuste.'
                }
            }
        }
    })

    $btnSelectAll.Add_Click({
        $grid.SuspendLayout()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly) { $row.Cells["Check"].Value = $true }
        }
        $grid.ResumeLayout()
    })

    $ApplyTweakPresetSelection = {
        param([object]$PresetObj)
        if ($null -eq $PresetObj -or @($PresetObj.TweakIds).Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisTweakText -Key 'presets.msg_no_tweaks_in_preset' -Fallback 'Este preset no incluye ajustes para marcar.'), (Get-AegisTweakText -Key 'common.notice' -Fallback 'Aviso'), 0, 48) | Out-Null
            return
        }
        if ($cmbCategory.SelectedIndex -ne 0 -or -not [string]::IsNullOrEmpty($txtSearch.Text)) {
            $txtSearch.Text = ''
            $cmbCategory.SelectedIndex = 0
            & $RenderGrid
        }
        $targetSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($tid in @($PresetObj.TweakIds)) { [void]$targetSet.Add(([string]$tid).Trim()) }

        $marked = 0
        $skipped = 0
        $grid.SuspendLayout()
        foreach ($row in $grid.Rows) {
            $id = [string]$row.Tag
            if ($targetSet.Contains($id)) {
                if (-not $row.Cells["Check"].ReadOnly) {
                    $row.Cells["Check"].Value = $true
                    $marked++
                } else {
                    $skipped++
                }
            } else {
                if (-not $row.Cells["Check"].ReadOnly) { $row.Cells["Check"].Value = $false }
            }
        }
        $grid.ResumeLayout()
        $lblInfo.ForeColor = [System.Drawing.Color]::Cyan
        $lblInfo.Text = Get-AegisTweakText -Key 'presets.status_marked_tweaks' -Fallback "Preset '{0}': {1} ajuste(s) marcado(s) ({2} N/A omitidos)." -FormatArgs @($PresetObj.DisplayName, $marked, $skipped)
    }

    $btnApplyPreset.Add_Click({
        $idx = $cmbPreset.SelectedIndex
        if ($idx -le 0 -or $idx -ge $presetByIndex.Count) {
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisTweakText -Key 'presets.msg_select_preset' -Fallback 'Selecciona primero un preset de la lista.'), (Get-AegisTweakText -Key 'common.notice' -Fallback 'Aviso'), 0, 48) | Out-Null
            return
        }
        & $ApplyTweakPresetSelection -PresetObj $presetByIndex[$idx]
    })

    $btnSavePreset.Add_Click({
        $grid.EndEdit()
        $selectedIds = [System.Collections.Generic.List[string]]::new()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly -and $row.Cells["Check"].Value -eq $true) {
                [void]$selectedIds.Add([string]$row.Tag)
            }
        }
        if ($selectedIds.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisTweakText -Key 'presets.msg_check_items_to_save' -Fallback 'Marca al menos un ajuste antes de guardar un preset.'), (Get-AegisTweakText -Key 'common.notice' -Fallback 'Aviso'), 0, 48) | Out-Null
            return
        }
        $meta = Show-AegisSavePresetDialog -OwnerForm $form
        if ($null -eq $meta) { return }
        try {
            $savedPath = Save-AegisCustomPreset -Name $meta.Name -Description $meta.Description -TweakIds @($selectedIds)
            & $RefreshPresetsCombo
            $lblInfo.ForeColor = [System.Drawing.Color]::LightGreen
            $lblInfo.Text = Get-AegisTweakText -Key 'presets.status_saved_gui' -Fallback "Preset guardado: '{0}'" -FormatArgs @($savedPath)
        } catch {
            [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, (Get-AegisTweakText -Key 'common.error' -Fallback 'Error'), 0, 16) | Out-Null
        }
    })

    $btnLoadPreset.Add_Click({
        $ofd = New-Object System.Windows.Forms.OpenFileDialog
        $ofd.Filter = Get-AegisTweakText -Key 'presets.dlg_filter' -Fallback 'Presets JSON (*.json)|*.json'
        $pDir = if (Get-Command -Name 'Get-AegisPresetsDirectory' -ErrorAction SilentlyContinue) { Get-AegisPresetsDirectory } else { $null }
        if ($pDir -and (Test-Path -LiteralPath $pDir -PathType Container)) { $ofd.InitialDirectory = $pDir }
        if ($ofd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
            try {
                $loaded = Read-AegisPresetFile -Path $ofd.FileName
                & $ApplyTweakPresetSelection -PresetObj $loaded
            } catch {
                [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, (Get-AegisTweakText -Key 'common.error' -Fallback 'Error'), 0, 16) | Out-Null
            }
        }
    })

    $btnClearChecks.Add_Click({
        $grid.SuspendLayout()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly) { $row.Cells["Check"].Value = $false }
        }
        $grid.ResumeLayout()
        $lblInfo.Text = ''
    })

    # Logica de Aplicacion
    $Apply = {
        param($Mode) # 'Enable' o 'Disable'

        $grid.EndEdit()
        $targets = @()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly -and $row.Cells["Check"].Value -eq $true) {
                $targets += $tweakCache[[string]$row.Tag]
            }
        }

        if ($targets.Count -eq 0) { return }

        $actionTxt = if ($Mode -eq 'Enable') {
            Get-AegisTweakText -Key 'tweaks.action_enable' -Fallback 'ACTIVAR'
        } else {
            Get-AegisTweakText -Key 'tweaks.action_restore' -Fallback 'RESTAURAR'
        }
        $confirmMsg = Get-AegisTweakText -Key 'tweaks.confirm_apply_msg' -Fallback '{0} {1} ajustes?' -FormatArgs @($actionTxt, $targets.Count)
        $confirmTitle = Get-AegisTweakText -Key 'common.confirm' -Fallback 'Confirmar'
        if ([System.Windows.Forms.MessageBox]::Show($confirmMsg, $confirmTitle, 4, 32) -ne 'Yes') { return }

        $highRiskTargets = @($targets | Where-Object { $_.PSObject.Properties['RiskLevel'] -and $_.RiskLevel -eq 'High' })
        if ($highRiskTargets.Count -gt 0) {
            Add-Type -AssemblyName Microsoft.VisualBasic
            $names = ($highRiskTargets | ForEach-Object { Get-AegisTweakDisplayName -Tweak $_ }) -join "`n - "
            $confirmToken = Get-AegisTweakText -Key 'tweaks.confirm_token' -Fallback 'APLICAR'
            $highRiskPrompt = Get-AegisTweakText -Key 'tweaks.high_risk_prompt' -Fallback "Los siguientes ajustes tienen riesgo alto:`n - {0}`n`nEscribe {1} para continuar." -FormatArgs @($names, $confirmToken)
            $highRiskTitle = Get-AegisTweakText -Key 'tweaks.high_risk_title' -Fallback 'Confirmacion reforzada'
            $typed = [Microsoft.VisualBasic.Interaction]::InputBox($highRiskPrompt, $highRiskTitle, '')
            if ($typed -cne $confirmToken) { return }
        }

        & $SetBusy -Busy $true
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = [Math]::Max(1, $targets.Count)
        $progressBar.Visible = $true
        $needRestart = $false
        $needExplorer = $false
        $successCount = 0
        $cancelledCount = 0
        $errorCount = 0
        $doneCount = 0
        $swUi = [Diagnostics.Stopwatch]::StartNew()
        $lastUiMs = -1000L
        $journal = New-AegisOperationJournal -Module 'Ajustes' -Action $Mode -Targets @($targets | ForEach-Object {
            $risk = if ($_.PSObject.Properties['RiskLevel']) { $_.RiskLevel } else { 'Normal' }
            [ordered]@{ Name=$_.Name; Category=$_.Category; InitialState=(Get-TweakState -Tweak $_); Risk=$risk }
        })
        $journalResults = [System.Collections.Generic.List[object]]::new()

        try {
            foreach ($t in $targets) {
                if (($swUi.ElapsedMilliseconds - $lastUiMs) -ge 100 -or $doneCount -eq 0) {
                    $tDisplayName = Get-AegisTweakDisplayName -Tweak $t
                    $lblInfo.Text = Get-AegisTweakText -Key 'tweaks.info_applying' -Fallback '{0} ({1}/{2}): {3}...' -FormatArgs @($actionTxt, ($doneCount + 1), $targets.Count, $tDisplayName)
                    $form.Refresh()
                    [System.Windows.Forms.Application]::DoEvents()
                    $lastUiMs = $swUi.ElapsedMilliseconds
                }
                try {
                    $tweakResult = Set-TweakState -Tweak $t -Action $Mode
                    if ($tweakResult -eq $true) {
                        $successCount++
                        $journalResults.Add([ordered]@{ Name=$t.Name; Status='Completed'; FinalState=(Get-TweakState -Tweak $t) })
                        if ($t.RestartNeeded -eq 'Reboot') { $needRestart = $true }
                        if ($t.RestartNeeded -eq 'Explorer') { $needExplorer = $true }
                    } elseif ($tweakResult -eq 'Cancelled') {
                        $cancelledCount++
                        $journalResults.Add([ordered]@{ Name=$t.Name; Status='Cancelled'; FinalState=(Get-TweakState -Tweak $t) })
                    } else {
                        $errorCount++
                        $journalResults.Add([ordered]@{ Name=$t.Name; Status='Failed'; FinalState=(Get-TweakState -Tweak $t) })
                    }
                } finally {
                    $doneCount++
                    $progressBar.Value = [Math]::Min($doneCount, $progressBar.Maximum)
                    if (($swUi.ElapsedMilliseconds - $lastUiMs) -ge 100 -or $doneCount -eq $targets.Count) {
                        $lastUiMs = $swUi.ElapsedMilliseconds
                        $form.Refresh()
                        [System.Windows.Forms.Application]::DoEvents()
                    }
                }
            }
        } finally {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            $lblInfo.Text = ""
            & $SetBusy -Busy $false
        }

        $journalStatus = if ($errorCount -eq 0 -and $cancelledCount -eq 0) { 'Completed' } elseif ($errorCount -eq 0 -and $successCount -eq 0) { 'Cancelled' } elseif ($successCount -gt 0) { 'Partial' } else { 'Failed' }
        [void](Complete-AegisOperationJournal -Journal $journal -Status $journalStatus -Results @($journalResults))

        & $LoadGrid
        $summaryText = Get-AegisTweakText -Key 'tweaks.summary_result' -Fallback 'Resultado: {0} correctos, {1} errores.' -FormatArgs @($successCount, $errorCount)
        if ($cancelledCount -gt 0) {
            $summaryText += ' ' + (Get-AegisTweakText -Key 'tweaks.summary_cancelled_suffix' -Fallback 'Omitidos/cancelados: {0}.' -FormatArgs @($cancelledCount))
        }
        [System.Windows.Forms.MessageBox]::Show($summaryText, (Get-AegisTweakText -Key 'tweaks.summary_title' -Fallback 'Ajustes'), 0, $(if ($errorCount -eq 0) { 64 } else { 48 })) | Out-Null

        if ($needExplorer -and -not $needRestart) {
            if ([System.Windows.Forms.MessageBox]::Show(
                (Get-AegisTweakText -Key 'tweaks.prompt_restart_explorer' -Fallback 'Se requiere reiniciar el Explorador. Hacerlo ahora?'),
                (Get-AegisTweakText -Key 'common.notice' -Fallback 'Aviso'),
                4, 32
            ) -eq 'Yes') {

                $grid.ShowCellToolTips = $false
                [System.Windows.Forms.Application]::DoEvents() 

                try {
                    Invoke-ExplorerRestart
                } finally {
                    $grid.ShowCellToolTips = $true
                }
            }
        }
        if ($needRestart) {
            [System.Windows.Forms.MessageBox]::Show(
                (Get-AegisTweakText -Key 'tweaks.msg_reboot_required' -Fallback 'Algunos cambios requieren reiniciar el PC para surtir efecto.'),
                (Get-AegisTweakText -Key 'tweaks.title_reboot_required' -Fallback 'Reinicio Requerido'),
                0, 48
            ) | Out-Null
        }
    }

    # --- EVENTO: BARRA ESPACIADORA PARA MARCAR/DESMARCAR ---
    $grid.Add_KeyDown({
        param($sender, $e)
        if ($e.KeyCode -eq 'Space') {
            $e.SuppressKeyPress = $true
            foreach ($row in $sender.SelectedRows) {
                if (-not $row.Cells["Check"].ReadOnly) {
                    $row.Cells["Check"].Value = -not ($row.Cells["Check"].Value)
                }
            }
        }
    })

    $btnEnable.Add_Click({ & $Apply -Mode 'Enable' })
    $btnRestore.Add_Click({ & $Apply -Mode 'Disable' })

    try {
        Set-AegisWindowTheme -Form $form
        $form.ShowDialog() | Out-Null
    } finally {
        if ($boldGridFont) { $boldGridFont.Dispose() }
        $form.Dispose()
    }
}
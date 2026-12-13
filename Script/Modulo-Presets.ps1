# =================================================================
#  Modulo-Presets
#
#  CONTENIDO   : Get-AegisPresetsDirectory, Read-AegisPresetFile,
#                Get-AegisAvailablePresets, Save-AegisCustomPreset,
#                Remove-AegisCustomPreset, Show-AegisSavePresetDialog,
#                Invoke-AegisApplyPreset, Show-AegisPresetsMenu
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log, Write-AegisJsonAtomic, New-AegisOperationJournal,
#      Complete-AegisOperationJournal, Invoke-ExplorerRestart,
#      ConvertTo-AegisServiceStartupType, Get-AegisServiceSnapshot,
#      Get-AegisServiceDisableImpact
#    - Write-AegisMenuHeading, Show-AegisConsoleMenu, Set-AegisWindowTheme
#    - Get-AegisString, Test-AegisYesResponse
#
#  CARGA       : . "$PSScriptRoot\Modulo-Presets.ps1"
#
# ==============================================================================
# Copyright (C) 2026 SOFTMAXTER
#
# DUAL LICENSING NOTICE:
# This software is dual-licensed. By default, Aegis Phoenix Suite is
# distributed under the GNU General Public License v3.0 (GPLv3).
#
# Please contact softmaxter@hotmail.com for commercial licensing inquiries.
# ==============================================================================

function Get-AegisPresetsDirectory {
    [CmdletBinding()]
    param()

    $baseDir = if (-not [string]::IsNullOrWhiteSpace([string]$script:AegisScriptRoot)) {
        Split-Path -Parent $script:AegisScriptRoot
    } elseif ($PSScriptRoot) {
        Split-Path -Parent $PSScriptRoot
    } else {
        Split-Path -Parent $PWD.Path
    }
    return (Join-Path (Join-Path $baseDir 'Config') 'Presets')
}

function Get-AegisPresetText {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Key,
        [string]$Fallback = '',
        [object[]]$FormatArgs = @()
    )

    if (Get-Command -Name 'Get-AegisString' -ErrorAction SilentlyContinue) {
        $resolved = if ($FormatArgs -and $FormatArgs.Count -gt 0) {
            Get-AegisString -Key $Key -FormatArgs $FormatArgs
        } else {
            Get-AegisString -Key $Key
        }
        if (-not [string]::IsNullOrWhiteSpace($resolved) -and $resolved -ne $Key) {
            return $resolved
        }
    }
    if (-not [string]::IsNullOrEmpty($Fallback) -and $FormatArgs -and $FormatArgs.Count -gt 0) {
        try { return ($Fallback -f $FormatArgs) } catch {}
    }
    if (-not [string]::IsNullOrEmpty($Fallback)) { return $Fallback }
    return $Key
}

function Read-AegisPresetFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw (Get-AegisPresetText -Key 'presets.err_file_missing' -Fallback "No existe el archivo de preset: '{0}'." -FormatArgs @($Path))
    }

    $info = Get-Item -LiteralPath $Path -ErrorAction Stop
    if ($info.Length -gt 524288) {
        throw (Get-AegisPresetText -Key 'presets.err_file_too_large' -Fallback "El archivo de preset excede el límite de 512 KB: '{0}'." -FormatArgs @($Path))
    }

    $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop
    if ([string]::IsNullOrWhiteSpace($raw)) {
        throw (Get-AegisPresetText -Key 'presets.err_invalid_json' -Fallback "El archivo de preset está vacío o no es JSON válido.")
    }

    try {
        $doc = $raw | ConvertFrom-Json -ErrorAction Stop
    } catch {
        throw (Get-AegisPresetText -Key 'presets.err_invalid_json' -Fallback "El archivo de preset está vacío o no es JSON válido.")
    }

    if ($null -eq $doc -or [int]$doc.SchemaVersion -ne 1 -or [string]::IsNullOrWhiteSpace([string]$doc.Name)) {
        throw (Get-AegisPresetText -Key 'presets.err_invalid_schema' -Fallback "El preset '{0}' no tiene un esquema válido (SchemaVersion = 1 y Name requerido)." -FormatArgs @($info.Name))
    }

    $tweakIds = [System.Collections.Generic.List[string]]::new()
    $seenTweaks = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($tid in @($doc.TweakIds)) {
        $clean = ([string]$tid).Trim().ToUpperInvariant()
        if (-not [string]::IsNullOrWhiteSpace($clean) -and $seenTweaks.Add($clean)) {
            [void]$tweakIds.Add($clean)
        }
    }

    $serviceNames = [System.Collections.Generic.List[string]]::new()
    $seenServices = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($svc in @($doc.ServiceNames)) {
        $cleanSvc = ([string]$svc).Trim()
        if (-not [string]::IsNullOrWhiteSpace($cleanSvc) -and $seenServices.Add($cleanSvc)) {
            [void]$serviceNames.Add($cleanSvc)
        }
    }

    $desc = if ($doc.PSObject.Properties['Description'] -and $null -ne $doc.Description) { [string]$doc.Description } else { '' }
    return [PSCustomObject]@{
        Id           = $info.BaseName
        DisplayName  = ([string]$doc.Name).Trim()
        Description  = $desc.Trim()
        IsBuiltIn    = $false
        FilePath     = $info.FullName
        TweakIds     = @($tweakIds)
        ServiceNames = @($serviceNames)
    }
}

function Get-AegisAvailablePresets {
    [CmdletBinding()]
    param(
        [ValidateSet('All', 'Tweaks', 'Services', 'Global')]
        [string]$Scope = 'All'
    )

    if ($null -eq $script:AegisBuiltInPresets) {
        $catPath = Join-Path (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'Catalogos') 'Presets.ps1'
        if (Test-Path -LiteralPath $catPath -PathType Leaf) {
            try { . $catPath } catch {}
        }
    }

    $results = [System.Collections.Generic.List[object]]::new()

    foreach ($bp in @($script:AegisBuiltInPresets)) {
        if ($null -eq $bp) { continue }
        $tIds = @($bp.TweakIds | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
        $sNames = @($bp.ServiceNames | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
        if ($Scope -eq 'Tweaks' -and $tIds.Count -eq 0) { continue }
        if ($Scope -eq 'Services' -and $sNames.Count -eq 0) { continue }

        $dName = Get-AegisPresetText -Key ([string]$bp.NameKey) -Fallback ([string]$bp.DefaultName)
        $dDesc = Get-AegisPresetText -Key ([string]$bp.DescKey) -Fallback ([string]$bp.DefaultDesc)
        [void]$results.Add([PSCustomObject]@{
            Id           = [string]$bp.Id
            DisplayName  = $dName
            Description  = $dDesc
            IsBuiltIn    = $true
            FilePath     = $null
            TweakIds     = $tIds
            ServiceNames = $sNames
        })
    }

    $presetsDir = Get-AegisPresetsDirectory
    if (Test-Path -LiteralPath $presetsDir -PathType Container) {
        $customFiles = @(Get-ChildItem -LiteralPath $presetsDir -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name)
        foreach ($cf in $customFiles) {
            try {
                $parsed = Read-AegisPresetFile -Path $cf.FullName
                if ($Scope -eq 'Tweaks' -and $parsed.TweakIds.Count -eq 0) { continue }
                if ($Scope -eq 'Services' -and $parsed.ServiceNames.Count -eq 0) { continue }
                [void]$results.Add($parsed)
            } catch {
                if (Get-Command -Name 'Write-Log' -ErrorAction SilentlyContinue) {
                    Write-Log -LogLevel WARN -Message "PRESETS: Archivo personalizado omitido '$($cf.Name)': $($_.Exception.Message)"
                }
            }
        }
    }

    return @($results)
}

function Save-AegisCustomPreset {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [string]$Description = '',
        [string[]]$TweakIds = @(),
        [string[]]$ServiceNames = @(),
        [string]$Path = ''
    )

    $cleanName = $Name.Trim()
    if ([string]::IsNullOrWhiteSpace($cleanName)) {
        throw (Get-AegisPresetText -Key 'presets.err_name_required' -Fallback 'El nombre del preset no puede estar vacío.')
    }

    $targetPath = $Path
    if ([string]::IsNullOrWhiteSpace($targetPath)) {
        $presetsDir = Get-AegisPresetsDirectory
        if (-not (Test-Path -LiteralPath $presetsDir -PathType Container)) {
            New-Item -Path $presetsDir -ItemType Directory -Force | Out-Null
        }
        $safeBase = ($cleanName -replace '[^A-Za-z0-9._-]', '_').Trim('_')
        if ([string]::IsNullOrWhiteSpace($safeBase)) { $safeBase = 'preset_' + (Get-Date -Format 'yyyyMMdd_HHmmss') }
        $targetPath = Join-Path $presetsDir "$safeBase.json"
    } else {
        $parentDir = Split-Path -Parent $targetPath
        if (-not [string]::IsNullOrWhiteSpace($parentDir) -and -not (Test-Path -LiteralPath $parentDir -PathType Container)) {
            New-Item -Path $parentDir -ItemType Directory -Force | Out-Null
        }
    }

    $normTweaks = [System.Collections.Generic.List[string]]::new()
    $seenTweaks = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($t in @($TweakIds)) {
        $ct = ([string]$t).Trim().ToUpperInvariant()
        if (-not [string]::IsNullOrWhiteSpace($ct) -and $seenTweaks.Add($ct)) { [void]$normTweaks.Add($ct) }
    }

    $normServices = [System.Collections.Generic.List[string]]::new()
    $seenServices = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($s in @($ServiceNames)) {
        $cs = ([string]$s).Trim()
        if (-not [string]::IsNullOrWhiteSpace($cs) -and $seenServices.Add($cs)) { [void]$normServices.Add($cs) }
    }

    $payload = [ordered]@{
        SchemaVersion = 1
        Name          = $cleanName
        Description   = if ($null -eq $Description) { '' } else { ([string]$Description).Trim() }
        UpdatedAt     = (Get-Date).ToString('o')
        TweakIds      = [string[]]$normTweaks.ToArray()
        ServiceNames  = [string[]]$normServices.ToArray()
    }

    if (Get-Command -Name 'Write-AegisJsonAtomic' -ErrorAction SilentlyContinue) {
        Write-AegisJsonAtomic -InputObject $payload -Path $targetPath -Depth 6 | Out-Null
    } else {
        $json = $payload | ConvertTo-Json -Depth 6
        Set-Content -LiteralPath $targetPath -Value $json -Encoding UTF8 -Force
    }

    if (Get-Command -Name 'Write-Log' -ErrorAction SilentlyContinue) {
        Write-Log -LogLevel ACTION -Message "PRESETS: Guardado preset '$cleanName' ($($normTweaks.Count) ajustes, $($normServices.Count) servicios) en '$targetPath'."
    }

    return $targetPath
}

function Remove-AegisCustomPreset {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }

    $presetsRoot = [System.IO.Path]::GetFullPath((Get-AegisPresetsDirectory))
    if (-not $presetsRoot.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $presetsRoot += [System.IO.Path]::DirectorySeparatorChar
    }
    $resolvedTarget = [System.IO.Path]::GetFullPath($Path)
    if (-not $resolvedTarget.StartsWith($presetsRoot, [System.StringComparison]::OrdinalIgnoreCase) -or
        [System.IO.Path]::GetExtension($resolvedTarget) -ine '.json') {
        throw (Get-AegisPresetText -Key 'presets.err_unsafe_delete_path' -Fallback 'Solo se permite eliminar presets personalizados (.json) dentro de Config\Presets.')
    }

    Remove-Item -LiteralPath $resolvedTarget -Force -ErrorAction Stop
    if (Get-Command -Name 'Write-Log' -ErrorAction SilentlyContinue) {
        Write-Log -LogLevel ACTION -Message "PRESETS: Eliminado preset personalizado '$resolvedTarget'."
    }
    return $true
}

function Show-AegisSavePresetDialog {
    [CmdletBinding()]
    param(
        [string]$DefaultName = '',
        [string]$DefaultDescription = '',
        [System.Windows.Forms.IWin32Window]$OwnerForm = $null
    )

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = Get-AegisPresetText -Key 'presets.dlg_save_title' -Fallback 'Guardar preset personalizado'
    $dlg.Size = New-Object System.Drawing.Size(460, 250)
    $dlg.StartPosition = if ($OwnerForm) { 'CenterParent' } else { 'CenterScreen' }
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $dlg.ForeColor = [System.Drawing.Color]::White

    $lblName = New-Object System.Windows.Forms.Label
    $lblName.Text = Get-AegisPresetText -Key 'presets.dlg_lbl_name' -Fallback 'Nombre del preset:'
    $lblName.Location = New-Object System.Drawing.Point(18, 16)
    $lblName.AutoSize = $true
    $dlg.Controls.Add($lblName)

    $txtName = New-Object System.Windows.Forms.TextBox
    $txtName.Location = New-Object System.Drawing.Point(18, 38)
    $txtName.Size = New-Object System.Drawing.Size(408, 24)
    $txtName.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $txtName.ForeColor = [System.Drawing.Color]::White
    $txtName.BorderStyle = 'FixedSingle'
    $txtName.Text = $DefaultName
    $dlg.Controls.Add($txtName)

    $lblDesc = New-Object System.Windows.Forms.Label
    $lblDesc.Text = Get-AegisPresetText -Key 'presets.dlg_lbl_desc' -Fallback 'Descripción (opcional):'
    $lblDesc.Location = New-Object System.Drawing.Point(18, 76)
    $lblDesc.AutoSize = $true
    $dlg.Controls.Add($lblDesc)

    $txtDesc = New-Object System.Windows.Forms.TextBox
    $txtDesc.Location = New-Object System.Drawing.Point(18, 98)
    $txtDesc.Size = New-Object System.Drawing.Size(408, 48)
    $txtDesc.Multiline = $true
    $txtDesc.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $txtDesc.ForeColor = [System.Drawing.Color]::White
    $txtDesc.BorderStyle = 'FixedSingle'
    $txtDesc.Text = $DefaultDescription
    $dlg.Controls.Add($txtDesc)

    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Text = Get-AegisPresetText -Key 'common.ok' -Fallback 'Aceptar'
    $btnOk.Location = New-Object System.Drawing.Point(236, 162)
    $btnOk.Size = New-Object System.Drawing.Size(90, 30)
    $btnOk.BackColor = [System.Drawing.Color]::SeaGreen
    $btnOk.ForeColor = [System.Drawing.Color]::White
    $btnOk.FlatStyle = 'Flat'
    $dlg.Controls.Add($btnOk)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = Get-AegisPresetText -Key 'common.cancel' -Fallback 'Cancelar'
    $btnCancel.Location = New-Object System.Drawing.Point(336, 162)
    $btnCancel.Size = New-Object System.Drawing.Size(90, 30)
    $btnCancel.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnCancel.ForeColor = [System.Drawing.Color]::White
    $btnCancel.FlatStyle = 'Flat'
    $dlg.Controls.Add($btnCancel)

    $dlg.AcceptButton = $btnOk
    $dlg.CancelButton = $btnCancel

    $btnOk.Add_Click({
        if ([string]::IsNullOrWhiteSpace($txtName.Text)) {
            [System.Windows.Forms.MessageBox]::Show(
                $dlg,
                (Get-AegisPresetText -Key 'presets.err_name_required' -Fallback 'El nombre del preset no puede estar vacío.'),
                (Get-AegisPresetText -Key 'common.notice' -Fallback 'Aviso'),
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Warning
            ) | Out-Null
            $txtName.Focus()
            return
        }
        $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dlg.Close()
    })

    $btnCancel.Add_Click({
        $dlg.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dlg.Close()
    })

    if (Get-Command -Name 'Set-AegisWindowTheme' -ErrorAction SilentlyContinue) {
        Set-AegisWindowTheme -Form $dlg
    }

    try {
        $dr = if ($OwnerForm) { $dlg.ShowDialog($OwnerForm) } else { $dlg.ShowDialog() }
        if ($dr -eq [System.Windows.Forms.DialogResult]::OK) {
            return [PSCustomObject]@{
                Name        = $txtName.Text.Trim()
                Description = $txtDesc.Text.Trim()
            }
        }
        return $null
    } finally {
        $dlg.Dispose()
    }
}

function Resolve-AegisPresetItems {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][object]$Preset)

    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    if ($null -eq $script:SystemTweaks) {
        $twCat = Join-Path (Join-Path $scriptDir 'Catalogos') 'Ajustes.ps1'
        if (Test-Path -LiteralPath $twCat -PathType Leaf) { . $twCat }
    }
    if ($null -eq $script:ServiceCatalog) {
        $svCat = Join-Path (Join-Path $scriptDir 'Catalogos') 'Servicios.ps1'
        if (Test-Path -LiteralPath $svCat -PathType Leaf) { . $svCat }
    }
    if (-not (Get-Command -Name 'Get-AegisTweakStableId' -ErrorAction SilentlyContinue)) {
        $twMod = Join-Path $scriptDir 'Modulo-Ajustes.ps1'
        if (Test-Path -LiteralPath $twMod -PathType Leaf) { . $twMod }
    }

    $tweakById = @{}
    foreach ($t in @($script:SystemTweaks)) {
        if ($t.PSObject.Properties['Hidden'] -and $t.Hidden) { continue }
        $tweakById[(Get-AegisTweakStableId -Tweak $t)] = $t
    }

    $resolvedTweaks = [System.Collections.Generic.List[object]]::new()
    $missingTweaks = [System.Collections.Generic.List[string]]::new()
    foreach ($tid in @($Preset.TweakIds)) {
        $key = ([string]$tid).Trim().ToUpperInvariant()
        if ($tweakById.ContainsKey($key)) {
            [void]$resolvedTweaks.Add($tweakById[$key])
        } else {
            [void]$missingTweaks.Add($key)
        }
    }

    $svcByName = @{}
    foreach ($s in @($script:ServiceCatalog)) {
        $svcByName[$s.Name.ToLowerInvariant()] = $s
    }

    $resolvedServices = [System.Collections.Generic.List[object]]::new()
    $missingServices = [System.Collections.Generic.List[string]]::new()
    foreach ($sn in @($Preset.ServiceNames)) {
        $lk = ([string]$sn).Trim().ToLowerInvariant()
        if ($svcByName.ContainsKey($lk)) {
            [void]$resolvedServices.Add($svcByName[$lk])
        } else {
            [void]$missingServices.Add([string]$sn)
        }
    }

    return [PSCustomObject]@{
        Tweaks          = @($resolvedTweaks)
        MissingTweaks   = @($missingTweaks)
        Services        = @($resolvedServices)
        MissingServices = @($missingServices)
    }
}

function Invoke-AegisApplyPreset {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][object]$Preset,
        [switch]$ApplyTweaks,
        [switch]$ApplyServices,
        [switch]$Revert
    )

    $resolved = Resolve-AegisPresetItems -Preset $Preset
    $tweakTargets = if ($ApplyTweaks) { @($resolved.Tweaks) } else { @() }
    $serviceTargets = if ($ApplyServices) { @($resolved.Services) } else { @() }

    if ($tweakTargets.Count -eq 0 -and $serviceTargets.Count -eq 0) {
        Write-Host (Get-AegisPresetText -Key 'presets.exec_nothing' -Fallback '[INFO] El preset no contiene ajustes ni servicios aplicables.') -ForegroundColor Yellow
        return
    }

    # Confirmacion de riesgo alto si aplica ajustes con RiskLevel = High
    if (-not $Revert -and $tweakTargets.Count -gt 0) {
        $highRisk = @($tweakTargets | Where-Object { $_.PSObject.Properties['RiskLevel'] -and $_.RiskLevel -eq 'High' })
        if ($highRisk.Count -gt 0) {
            $names = ($highRisk | ForEach-Object {
                if (Get-Command -Name 'Get-AegisTweakDisplayName' -ErrorAction SilentlyContinue) { Get-AegisTweakDisplayName -Tweak $_ } else { $_.Name }
            }) -join ', '
            $confirmToken = Get-AegisPresetText -Key 'tweaks.confirm_token' -Fallback 'APLICAR'
            Write-Host ""
            Write-Warning (Get-AegisPresetText -Key 'presets.high_risk_warn' -Fallback "Este preset incluye ajustes de riesgo alto: {0}" -FormatArgs @($names))
            $typed = Read-Host (Get-AegisPresetText -Key 'presets.high_risk_prompt_console' -Fallback "Escribe {0} para confirmar los ajustes de riesgo alto (Enter para cancelar)" -FormatArgs @($confirmToken))
            if ($typed -cne $confirmToken) {
                Write-Host (Get-AegisPresetText -Key 'presets.cancelled_by_user' -Fallback '[INFO] Operación cancelada por el usuario.') -ForegroundColor Yellow
                return
            }
        }
    }

    # Punto de restauracion opcional antes de aplicar cambios
    if (-not $Revert -and (Get-Command -Name 'Create-RestorePoint' -ErrorAction SilentlyContinue)) {
        $rpChoice = Read-Host ("`n" + (Get-AegisPresetText -Key 'presets.prompt_restore_point' -Fallback '¿Crear un punto de restauración antes de aplicar los cambios? (S/N)'))
        $yes = if (Get-Command -Name 'Test-AegisYesResponse' -ErrorAction SilentlyContinue) { Test-AegisYesResponse -InputText $rpChoice } else { $rpChoice -match '^(?i)s|y|si|yes$' }
        if ($yes) {
            Create-RestorePoint
        }
    }

    $needRestart = $false
    $needExplorer = $false
    $tOk = 0; $tSkip = 0; $tErr = 0
    $sOk = 0; $sPending = 0; $sErr = 0

    # --- 1. AJUSTES ---
    if ($tweakTargets.Count -gt 0) {
        $modeName = if ($Revert) { 'Disable' } else { 'Enable' }
        Write-Host ("`n" + (Get-AegisPresetText -Key 'presets.exec_tweaks_header' -Fallback '[+] Aplicando ajustes ({0})...' -FormatArgs @($tweakTargets.Count))) -ForegroundColor Cyan

        $journal = if (Get-Command -Name 'New-AegisOperationJournal' -ErrorAction SilentlyContinue) {
            New-AegisOperationJournal -Module 'Presets' -Action $modeName -Targets @($tweakTargets | ForEach-Object { [ordered]@{ Name=$_.Name; Category=$_.Category; Preset=$Preset.DisplayName } })
        } else { $null }
        $jResults = [System.Collections.Generic.List[object]]::new()

        foreach ($t in $tweakTargets) {
            $tName = if (Get-Command -Name 'Get-AegisTweakDisplayName' -ErrorAction SilentlyContinue) { Get-AegisTweakDisplayName -Tweak $t } else { $t.Name }
            try {
                $curState = Get-TweakState -Tweak $t
                if ($curState -eq 'NotApplicable') {
                    $tSkip++
                    [void]$jResults.Add([ordered]@{ Name=$t.Name; Status='Skipped'; FinalState=$curState })
                    continue
                }
                $res = Set-TweakState -Tweak $t -Action $modeName
                if ($res -eq $true) {
                    $tOk++
                    [void]$jResults.Add([ordered]@{ Name=$t.Name; Status='Completed'; FinalState=(Get-TweakState -Tweak $t) })
                    if ($t.RestartNeeded -eq 'Reboot') { $needRestart = $true }
                    if ($t.RestartNeeded -eq 'Explorer') { $needExplorer = $true }
                } elseif ($res -eq 'Cancelled') {
                    $tSkip++
                    [void]$jResults.Add([ordered]@{ Name=$t.Name; Status='Cancelled'; FinalState=(Get-TweakState -Tweak $t) })
                } else {
                    $tErr++
                    [void]$jResults.Add([ordered]@{ Name=$t.Name; Status='Failed'; FinalState=(Get-TweakState -Tweak $t) })
                }
            } catch {
                $tErr++
                [void]$jResults.Add([ordered]@{ Name=$t.Name; Status='Failed'; Error=$_.Exception.Message })
                Write-Warning "[$tName] $($_.Exception.Message)"
            }
        }
        if ($journal -and (Get-Command -Name 'Complete-AegisOperationJournal' -ErrorAction SilentlyContinue)) {
            $jStatus = if ($tErr -eq 0 -and $tOk -gt 0) { 'Completed' } elseif ($tOk -eq 0 -and $tErr -eq 0) { 'Cancelled' } elseif ($tOk -gt 0) { 'Partial' } else { 'Failed' }
            [void](Complete-AegisOperationJournal -Journal $journal -Status $jStatus -Results @($jResults))
        }
        Write-Host ("   " + (Get-AegisPresetText -Key 'presets.exec_tweaks_summary' -Fallback 'Ajustes -> Correctos: {0} | Omitidos: {1} | Errores: {2}' -FormatArgs @($tOk, $tSkip, $tErr))) -ForegroundColor $(if ($tErr -eq 0) { 'Green' } else { 'Yellow' })
    }

    # --- 2. SERVICIOS ---
    if ($serviceTargets.Count -gt 0) {
        Write-Host ("`n" + (Get-AegisPresetText -Key 'presets.exec_services_header' -Fallback '[+] Aplicando configuración de servicios ({0})...' -FormatArgs @($serviceTargets.Count))) -ForegroundColor Cyan

        $liveMap = @{}
        Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue | ForEach-Object { $liveMap[$_.Name.ToLowerInvariant()] = $_ }
        $installedTargets = @($serviceTargets | Where-Object { $liveMap.ContainsKey($_.Name.ToLowerInvariant()) })
        $notInstalledCount = $serviceTargets.Count - $installedTargets.Count

        if ($installedTargets.Count -gt 0) {
            $proceedSvc = $true
            $svcNamesOnly = @($installedTargets | ForEach-Object { $_.Name })
            if (-not $Revert -and (Get-Command -Name 'Get-AegisServiceDisableImpact' -ErrorAction SilentlyContinue)) {
                $impacts = @($svcNamesOnly | ForEach-Object { Get-AegisServiceDisableImpact -Name $_ })
                if (@($impacts | Where-Object IsCritical).Count -gt 0) {
                    Write-Warning (Get-AegisPresetText -Key 'services.msg_protected_cancel' -Fallback 'La selección contiene un servicio esencial protegido. Operación omitida.')
                    $proceedSvc = $false
                } else {
                    $deps = @($impacts | ForEach-Object ActiveDependents | Sort-Object -Unique)
                    if ($deps.Count -gt 0) {
                        Write-Warning (Get-AegisPresetText -Key 'services.msg_dep_warning' -Fallback "Los siguientes servicios dependen de la selección y pueden dejar de funcionar:`n`n{0}" -FormatArgs @($deps -join ', '))
                        $depAns = Read-Host (Get-AegisPresetText -Key 'presets.prompt_continue_deps' -Fallback '¿Continuar con los servicios a pesar de las dependencias? (S/N)')
                        $proceedSvc = if (Get-Command -Name 'Test-AegisYesResponse' -ErrorAction SilentlyContinue) { Test-AegisYesResponse -InputText $depAns } else { $depAns -match '^(?i)s|y|si|yes$' }
                    }
                }
            }

            if ($proceedSvc) {
                $snapshots = @{}
                foreach ($sn in $svcNamesOnly) {
                    if (Get-Command -Name 'Get-AegisServiceSnapshot' -ErrorAction SilentlyContinue) {
                        $snapshots[$sn] = Get-AegisServiceSnapshot -Name $sn
                    }
                }
                $svcActionName = if ($Revert) { 'RestoreServices' } else { 'DisableServices' }
                $svcJournal = if (Get-Command -Name 'New-AegisOperationJournal' -ErrorAction SilentlyContinue) {
                    New-AegisOperationJournal -Module 'Presets' -Action $svcActionName -Targets $svcNamesOnly -Metadata @{ Preset=$Preset.DisplayName; Snapshots=@($snapshots.Values) }
                } else { $null }

                $changed = [System.Collections.Generic.List[string]]::new()
                $pending = [System.Collections.Generic.List[string]]::new()
                $failed = [System.Collections.Generic.List[string]]::new()

                foreach ($svcItem in $installedTargets) {
                    $sn = $svcItem.Name
                    try {
                        if (-not $Revert) {
                            Set-Service -Name $sn -StartupType Disabled -ErrorAction Stop
                            $s = Get-Service -Name $sn -ErrorAction Stop
                            if ($s.Status -eq 'Running') {
                                if (-not $s.CanStop) {
                                    $sPending++
                                    [void]$pending.Add($sn)
                                } else {
                                    try { Stop-Service -Name $sn -Force -ErrorAction Stop } catch { $sPending++; [void]$pending.Add($sn) }
                                }
                            }
                        } else {
                            $targetType = ConvertTo-AegisServiceStartupType $svcItem.DefaultStartupType
                            Set-Service -Name $sn -StartupType $targetType -ErrorAction Stop
                            if ($targetType -eq 'Automatic') {
                                try { Start-Service -Name $sn -ErrorAction Stop } catch { $sPending++; [void]$pending.Add($sn) }
                            }
                        }
                        $sOk++
                        [void]$changed.Add($sn)
                    } catch {
                        $sErr++
                        [void]$failed.Add($sn)
                        Write-Warning "[$sn] $($_.Exception.Message)"
                    }
                }
                if ($svcJournal -and (Get-Command -Name 'Complete-AegisOperationJournal' -ErrorAction SilentlyContinue)) {
                    $sjStatus = if ($sErr -eq 0) { 'Completed' } elseif ($sOk -gt 0) { 'Partial' } else { 'Failed' }
                    [void](Complete-AegisOperationJournal -Journal $svcJournal -Status $sjStatus -Results @([PSCustomObject]@{ Changed=@($changed); PendingReboot=@($pending); Failed=@($failed) }))
                }
            }
        }
        Write-Host ("   " + (Get-AegisPresetText -Key 'presets.exec_services_summary' -Fallback 'Servicios -> Modificados: {0} | Pendientes reinicio: {1} | No instalados: {2} | Errores: {3}' -FormatArgs @($sOk, $sPending, $notInstalledCount, $sErr))) -ForegroundColor $(if ($sErr -eq 0) { 'Green' } else { 'Yellow' })
    }

    if ($needExplorer -and -not $needRestart -and (Get-Command -Name 'Invoke-ExplorerRestart' -ErrorAction SilentlyContinue)) {
        $expAns = Read-Host ("`n" + (Get-AegisPresetText -Key 'tweaks.prompt_restart_explorer' -Fallback 'Se requiere reiniciar el Explorador. ¿Hacerlo ahora?'))
        $yesExp = if (Get-Command -Name 'Test-AegisYesResponse' -ErrorAction SilentlyContinue) { Test-AegisYesResponse -InputText $expAns } else { $expAns -match '^(?i)s|y|si|yes$' }
        if ($yesExp) {
            Invoke-ExplorerRestart
        }
    }
    if ($needRestart -or $sPending -gt 0) {
        Write-Host ("`n[i] " + (Get-AegisPresetText -Key 'tweaks.msg_reboot_required' -Fallback 'Algunos cambios requieren reiniciar el PC para surtir efecto.')) -ForegroundColor Yellow
    }
}

function Show-AegisPresetDetailMenu {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][object]$Preset)

    while ($true) {
        $resolved = Resolve-AegisPresetItems -Preset $Preset
        $liveMap = @{}
        Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue | ForEach-Object { $liveMap[$_.Name.ToLowerInvariant()] = $_ }

        $enabledCount = 0
        $disabledOrPendingCount = 0
        $naCount = 0
        foreach ($tw in $resolved.Tweaks) {
            $st = if (Get-Command -Name 'Get-TweakState' -ErrorAction SilentlyContinue) { Get-TweakState -Tweak $tw } else { 'Unknown' }
            if ($st -eq 'Enabled') { $enabledCount++ }
            elseif ($st -eq 'NotApplicable') { $naCount++ }
            else { $disabledOrPendingCount++ }
        }

        $svcInstalled = @($resolved.Services | Where-Object { $liveMap.ContainsKey($_.Name.ToLowerInvariant()) })
        $svcDisabled = @($svcInstalled | Where-Object { $liveMap[$_.Name.ToLowerInvariant()].StartMode -eq 'Disabled' }).Count

        Clear-Host
        $p1 = Get-AegisPresetText -Key 'menu.sections.config_label' -Fallback 'Configuración del equipo'
        $p2 = Get-AegisPresetText -Key 'menu.sections.config_presets_label' -Fallback 'Perfiles y presets'
        Write-AegisMenuHeading -Title $Preset.DisplayName -Parent @($p1, $p2)
        if (-not [string]::IsNullOrWhiteSpace($Preset.Description)) {
            Write-Host "  $($Preset.Description)" -ForegroundColor Gray
            Write-Host ""
        }
        $originTxt = if ($Preset.IsBuiltIn) { Get-AegisPresetText -Key 'presets.origin_builtin' -Fallback 'Integrado' } else { Get-AegisPresetText -Key 'presets.origin_custom' -Fallback 'Personalizado' }
        Write-Host ("  " + (Get-AegisPresetText -Key 'presets.detail_origin' -Fallback 'Origen: {0}' -FormatArgs @($originTxt))) -ForegroundColor DarkGray
        Write-Host ("  " + (Get-AegisPresetText -Key 'presets.detail_tweaks_line' -Fallback 'Ajustes incluidos: {0} (Activos: {1} | Pendientes: {2} | N/A: {3})' -FormatArgs @($resolved.Tweaks.Count, $enabledCount, $disabledOrPendingCount, $naCount))) -ForegroundColor Cyan
        Write-Host ("  " + (Get-AegisPresetText -Key 'presets.detail_services_line' -Fallback 'Servicios incluidos: {0} (Instalados: {1} | Ya deshabilitados: {2})' -FormatArgs @($resolved.Services.Count, $svcInstalled.Count, $svcDisabled))) -ForegroundColor Cyan
        Write-Host ""

        $actions = [System.Collections.Generic.List[hashtable]]::new()
        if ($resolved.Tweaks.Count -gt 0 -and $resolved.Services.Count -gt 0) {
            [void]$actions.Add(@{ Value='ALL'; Label=(Get-AegisPresetText -Key 'presets.act_apply_all' -Fallback 'Aplicar perfil completo (Ajustes + Servicios)'); Hint=(Get-AegisPresetText -Key 'presets.act_apply_all_hint' -Fallback 'Opcionalmente crea punto de restauración y aplica todo el perfil.'); Color='Green' })
        }
        if ($resolved.Tweaks.Count -gt 0) {
            [void]$actions.Add(@{ Value='TWEAKS'; Label=(Get-AegisPresetText -Key 'presets.act_apply_tweaks' -Fallback 'Aplicar solo los Ajustes'); Hint=(Get-AegisPresetText -Key 'presets.act_apply_tweaks_hint' -Fallback 'Activa únicamente los ajustes de este perfil.'); Color='White' })
        }
        if ($resolved.Services.Count -gt 0) {
            [void]$actions.Add(@{ Value='SERVICES'; Label=(Get-AegisPresetText -Key 'presets.act_apply_services' -Fallback 'Deshabilitar solo los Servicios'); Hint=(Get-AegisPresetText -Key 'presets.act_apply_services_hint' -Fallback 'Deshabilita únicamente los servicios no esenciales del perfil.'); Color='White' })
        }
        [void]$actions.Add(@{ Value='REVERT'; Label=(Get-AegisPresetText -Key 'presets.act_revert' -Fallback 'Revertir / Restaurar este perfil'); Hint=(Get-AegisPresetText -Key 'presets.act_revert_hint' -Fallback 'Restaura los ajustes respaldados y devuelve los servicios a su inicio recomendado.'); Color='Yellow' })
        [void]$actions.Add(@{ Value='EXPORT'; Label=(Get-AegisPresetText -Key 'presets.act_export' -Fallback 'Exportar preset a archivo JSON...'); Hint=(Get-AegisPresetText -Key 'presets.act_export_hint' -Fallback 'Guarda una copia portátil del preset para compartir o usar en otro equipo.'); Color='Gray' })
        if (-not $Preset.IsBuiltIn -and -not [string]::IsNullOrWhiteSpace($Preset.FilePath)) {
            [void]$actions.Add(@{ Value='DELETE'; Label=(Get-AegisPresetText -Key 'presets.act_delete' -Fallback 'Eliminar preset personalizado'); Hint=(Get-AegisPresetText -Key 'presets.act_delete_hint' -Fallback 'Elimina este archivo de Config\Presets.'); Color='Red' })
        }

        $choice = [string](Show-AegisConsoleMenu -Items $actions.ToArray() -AllowBack -BackValue 'BACK' -Panel)
        switch ($choice) {
            'ALL' {
                $ans = Read-Host ("`n" + (Get-AegisPresetText -Key 'presets.confirm_apply_all' -Fallback "¿Aplicar ajustes y deshabilitar servicios de '{0}'? (S/N)" -FormatArgs @($Preset.DisplayName)))
                if (Test-AegisYesResponse -InputText $ans) {
                    Invoke-AegisApplyPreset -Preset $Preset -ApplyTweaks -ApplyServices
                    Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                }
            }
            'TWEAKS' {
                $ans = Read-Host ("`n" + (Get-AegisPresetText -Key 'presets.confirm_apply_tweaks' -Fallback "¿Aplicar {0} ajuste(s) de '{1}'? (S/N)" -FormatArgs @($resolved.Tweaks.Count, $Preset.DisplayName)))
                if (Test-AegisYesResponse -InputText $ans) {
                    Invoke-AegisApplyPreset -Preset $Preset -ApplyTweaks
                    Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                }
            }
            'SERVICES' {
                $ans = Read-Host ("`n" + (Get-AegisPresetText -Key 'presets.confirm_apply_services' -Fallback "¿Deshabilitar {0} servicio(s) de '{1}'? (S/N)" -FormatArgs @($resolved.Services.Count, $Preset.DisplayName)))
                if (Test-AegisYesResponse -InputText $ans) {
                    Invoke-AegisApplyPreset -Preset $Preset -ApplyServices
                    Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                }
            }
            'REVERT' {
                $ans = Read-Host ("`n" + (Get-AegisPresetText -Key 'presets.confirm_revert' -Fallback "¿Revertir ajustes y restaurar servicios de '{0}'? (S/N)" -FormatArgs @($Preset.DisplayName)))
                if (Test-AegisYesResponse -InputText $ans) {
                    Invoke-AegisApplyPreset -Preset $Preset -ApplyTweaks -ApplyServices -Revert
                    Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                }
            }
            'EXPORT' {
                Add-Type -AssemblyName System.Windows.Forms
                $sfd = New-Object System.Windows.Forms.SaveFileDialog
                $sfd.Filter = Get-AegisPresetText -Key 'presets.dlg_filter' -Fallback 'Presets JSON (*.json)|*.json'
                $sfd.FileName = (($Preset.DisplayName -replace '[^A-Za-z0-9._-]', '_') + '.json')
                if ($sfd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                    try {
                        $saved = Save-AegisCustomPreset -Name $Preset.DisplayName -Description $Preset.Description -TweakIds $Preset.TweakIds -ServiceNames $Preset.ServiceNames -Path $sfd.FileName
                        Write-Host ("`n[OK] " + (Get-AegisPresetText -Key 'presets.exported_ok' -Fallback "Preset exportado a: '{0}'" -FormatArgs @($saved))) -ForegroundColor Green
                    } catch {
                        Write-Error $_.Exception.Message
                    }
                    Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                }
            }
            'DELETE' {
                $ans = Read-Host ("`n" + (Get-AegisPresetText -Key 'presets.confirm_delete' -Fallback "¿Eliminar el preset personalizado '{0}'? (S/N)" -FormatArgs @($Preset.DisplayName)))
                if (Test-AegisYesResponse -InputText $ans) {
                    try {
                        [void](Remove-AegisCustomPreset -Path $Preset.FilePath)
                        Write-Host ("`n[OK] " + (Get-AegisPresetText -Key 'presets.deleted_ok' -Fallback 'Preset eliminado.')) -ForegroundColor Green
                        Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                        return
                    } catch {
                        Write-Error $_.Exception.Message
                        Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                    }
                }
            }
            'BACK' { return }
        }
    }
}

function Show-AegisPresetsMenu {
    [CmdletBinding()]
    param()

    if (Get-Command -Name 'Write-Log' -ErrorAction SilentlyContinue) {
        Write-Log -LogLevel INFO -Message 'PRESETS: Usuario entro al menu de Perfiles y Presets.'
    }

    while ($true) {
        $allPresets = @(Get-AegisAvailablePresets -Scope 'Global')
        Clear-Host
        $parentTitle = Get-AegisPresetText -Key 'menu.sections.config_label' -Fallback 'Configuración del equipo'
        $menuTitle = Get-AegisPresetText -Key 'menu.sections.config_presets_label' -Fallback 'Perfiles y presets'
        Write-AegisMenuHeading -Title $menuTitle -Parent $parentTitle
        Write-Host ""

        $menuItems = [System.Collections.Generic.List[hashtable]]::new()
        $presetByKey = @{}

        $builtIns = @($allPresets | Where-Object { $_.IsBuiltIn })
        $customs = @($allPresets | Where-Object { -not $_.IsBuiltIn })

        if ($builtIns.Count -gt 0) {
            [void]$menuItems.Add(@{ Type = 'Header'; Text = (Get-AegisPresetText -Key 'presets.hdr_builtin' -Fallback '  Perfiles integrados'); Color = 'Cyan' })
            for ($i = 0; $i -lt $builtIns.Count; $i++) {
                $p = $builtIns[$i]
                $k = "P_BI_$i"
                $presetByKey[$k] = $p
                $summaryHint = "$($p.Description) [$($p.TweakIds.Count)T / $($p.ServiceNames.Count)S]"
                [void]$menuItems.Add(@{ Value = $k; Label = $p.DisplayName; Hint = $summaryHint; Color = 'White' })
            }
        }

        if ($customs.Count -gt 0) {
            [void]$menuItems.Add(@{ Type = 'Blank' })
            [void]$menuItems.Add(@{ Type = 'Header'; Text = (Get-AegisPresetText -Key 'presets.hdr_custom' -Fallback '  Perfiles personalizados'); Color = 'Cyan' })
            for ($i = 0; $i -lt $customs.Count; $i++) {
                $p = $customs[$i]
                $k = "P_CU_$i"
                $presetByKey[$k] = $p
                $summaryHint = if ([string]::IsNullOrWhiteSpace($p.Description)) { "[$($p.TweakIds.Count)T / $($p.ServiceNames.Count)S]" } else { "$($p.Description) [$($p.TweakIds.Count)T / $($p.ServiceNames.Count)S]" }
                [void]$menuItems.Add(@{ Value = $k; Label = $p.DisplayName; Hint = $summaryHint; Color = 'Yellow' })
            }
        }

        [void]$menuItems.Add(@{ Type = 'Blank' })
        [void]$menuItems.Add(@{ Type = 'Header'; Text = (Get-AegisPresetText -Key 'presets.hdr_tools' -Fallback '  Administración de presets'); Color = 'Cyan' })
        [void]$menuItems.Add(@{ Value = 'CAPTURE'; Label = (Get-AegisPresetText -Key 'presets.menu_capture' -Fallback 'Capturar estado actual como preset'); Hint = (Get-AegisPresetText -Key 'presets.menu_capture_hint' -Fallback 'Guarda los ajustes activos y servicios deshabilitados actuales en un archivo JSON.'); Color = 'Green' })
        [void]$menuItems.Add(@{ Value = 'IMPORT';  Label = (Get-AegisPresetText -Key 'presets.menu_import' -Fallback 'Importar preset desde JSON...'); Hint = (Get-AegisPresetText -Key 'presets.menu_import_hint' -Fallback 'Copia un archivo .json válido a Config\Presets para usarlo cuando quieras.'); Color = 'White' })
        [void]$menuItems.Add(@{ Value = 'FOLDER';  Label = (Get-AegisPresetText -Key 'presets.menu_folder' -Fallback 'Abrir carpeta de presets'); Hint = (Get-AegisPresetText -Key 'presets.menu_folder_hint' -Fallback 'Abre Config\Presets en el Explorador de archivos.'); Color = 'Gray' })

        $choice = [string](Show-AegisConsoleMenu -Items $menuItems.ToArray() -AllowBack -BackValue 'BACK' -Panel)
        if ($choice -eq 'BACK' -or [string]::IsNullOrWhiteSpace($choice)) { return }

        if ($presetByKey.ContainsKey($choice)) {
            Show-AegisPresetDetailMenu -Preset $presetByKey[$choice]
            continue
        }

        switch ($choice) {
            'CAPTURE' {
                Clear-Host
                Write-AegisMenuHeading -Title (Get-AegisPresetText -Key 'presets.menu_capture' -Fallback 'Capturar estado actual como preset') -Parent @($parentTitle, $menuTitle)
                $pName = Read-Host (Get-AegisPresetText -Key 'presets.capture_prompt_name' -Fallback 'Nombre para el nuevo preset')
                if ([string]::IsNullOrWhiteSpace($pName)) { continue }
                $pDesc = Read-Host (Get-AegisPresetText -Key 'presets.capture_prompt_desc' -Fallback 'Descripción (opcional)')
                Write-Host (Get-AegisPresetText -Key 'presets.capture_scanning' -Fallback 'Escaneando estado actual de ajustes y servicios...') -ForegroundColor Cyan

                $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
                if ($null -eq $script:SystemTweaks) { . (Join-Path (Join-Path $scriptDir 'Catalogos') 'Ajustes.ps1') }
                if ($null -eq $script:ServiceCatalog) { . (Join-Path (Join-Path $scriptDir 'Catalogos') 'Servicios.ps1') }
                if (-not (Get-Command -Name 'Get-AegisTweakStableId' -ErrorAction SilentlyContinue)) { . (Join-Path $scriptDir 'Modulo-Ajustes.ps1') }

                $enabledIds = [System.Collections.Generic.List[string]]::new()
                foreach ($tw in @($script:SystemTweaks)) {
                    if ($tw.PSObject.Properties['Hidden'] -and $tw.Hidden) { continue }
                    if ((Get-TweakState -Tweak $tw) -eq 'Enabled') {
                        [void]$enabledIds.Add((Get-AegisTweakStableId -Tweak $tw))
                    }
                }

                $disabledSvcs = [System.Collections.Generic.List[string]]::new()
                $live = @{}
                Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue | ForEach-Object { $live[$_.Name.ToLowerInvariant()] = $_ }
                foreach ($sc in @($script:ServiceCatalog)) {
                    $lk = $sc.Name.ToLowerInvariant()
                    if ($live.ContainsKey($lk) -and $live[$lk].StartMode -eq 'Disabled') {
                        [void]$disabledSvcs.Add($sc.Name)
                    }
                }

                try {
                    $savedPath = Save-AegisCustomPreset -Name $pName -Description $pDesc -TweakIds @($enabledIds) -ServiceNames @($disabledSvcs)
                    Write-Host ("`n[OK] " + (Get-AegisPresetText -Key 'presets.capture_saved' -Fallback "Preset guardado ({0} ajustes, {1} servicios): '{2}'" -FormatArgs @($enabledIds.Count, $disabledSvcs.Count, $savedPath))) -ForegroundColor Green
                } catch {
                    Write-Error $_.Exception.Message
                }
                Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
            }
            'IMPORT' {
                Add-Type -AssemblyName System.Windows.Forms
                $ofd = New-Object System.Windows.Forms.OpenFileDialog
                $ofd.Filter = Get-AegisPresetText -Key 'presets.dlg_filter' -Fallback 'Presets JSON (*.json)|*.json'
                if ($ofd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                    try {
                        $imported = Read-AegisPresetFile -Path $ofd.FileName
                        $dest = Save-AegisCustomPreset -Name $imported.DisplayName -Description $imported.Description -TweakIds $imported.TweakIds -ServiceNames $imported.ServiceNames
                        Write-Host ("`n[OK] " + (Get-AegisPresetText -Key 'presets.imported_ok' -Fallback "Preset '{0}' importado en: '{1}'" -FormatArgs @($imported.DisplayName, $dest))) -ForegroundColor Green
                    } catch {
                        Write-Error $_.Exception.Message
                    }
                    Read-Host (Get-AegisPresetText -Key 'common.press_enter_continue' -Fallback "`nPresiona Enter para continuar...") | Out-Null
                }
            }
            'FOLDER' {
                $dir = Get-AegisPresetsDirectory
                if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
                    New-Item -Path $dir -ItemType Directory -Force | Out-Null
                }
                Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$dir`""
            }
        }
    }
}

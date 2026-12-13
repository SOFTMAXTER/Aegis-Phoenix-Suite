# =================================================================
#  Modulo-Sistema
#
#  CONTENIDO   : Create-RestorePoint, Repair-SystemFiles, Clear-RAMCache, Clear-SystemCaches, Optimize-Drives, Generate-SystemReport, Rebuild-SearchIndex
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                      : registro de eventos en el log de la suite
#    - Invoke-AegisNativeProcess      : ejecucion controlada de procesos nativos (wevtutil, dism, robocopy, etc.)
#    - Invoke-ExplorerRestart         : reinicio seguro del Explorador de Windows
#    - New-AegisOperationJournal      : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal : cierra y guarda la bitacora de una operacion
#    - $script:Version                : version actual de la suite
#
#  CARGA       : . "$PSScriptRoot\Modulo-Sistema.ps1"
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

function Create-RestorePoint {
    # 1. Verificamos y aseguramos que la Proteccion del Sistema este habilitada en la unidad del sistema
    $sysDrive = if ([string]::IsNullOrWhiteSpace($env:SystemDrive)) { 'C:' } else { $env:SystemDrive }
    try {
        Write-Host (Get-AegisString 'system.restore.checking_protection' $sysDrive) -ForegroundColor Gray
        Enable-ComputerRestore -Drive "$sysDrive\" -ErrorAction Stop
    } catch {
        Write-Error (Get-AegisString 'system.restore.err_enable_protection' $sysDrive)
        Write-Error (Get-AegisString 'system.restore.err_enable_hint' $_.Exception.Message)
        Read-Host (Get-AegisString 'system.restore.err_press_enter')
        return
    }

    # 2. Gestionamos el servicio VSS
    $vssService = Get-Service -Name VSS -ErrorAction SilentlyContinue
    if (-not $vssService) {
        Write-Error (Get-AegisString 'system.restore.err_vss_missing')
        Read-Host (Get-AegisString 'common.press_enter_continue')
        return
    }

    $originalStartupType = $vssService.StartType
    $originalStatus = $vssService.Status
    
    # Validacion de seguridad por si acaso
    if ($null -eq $originalStartupType) { $originalStartupType = "Manual" }

    $serviceNeedsChange = $false

    try {
        if ($originalStartupType -eq 'Disabled') {
            $serviceNeedsChange = $true
            Write-Host (Get-AegisString 'system.restore.vss_enabling') -ForegroundColor Gray
            Set-Service -Name VSS -StartupType Manual -ErrorAction Stop
        }
        
        if ((Get-Service -Name VSS -ErrorAction Stop).Status -eq 'Stopped') {
            $serviceNeedsChange = $true
            Write-Host (Get-AegisString 'system.restore.vss_starting') -ForegroundColor Gray
            Start-Service -Name VSS -ErrorAction Stop
        }

        # 3. Creamos el punto de restauracion (capturando advertencias como el limite de 24h de Windows)
        Write-Host (Get-AegisString 'system.restore.creating') -ForegroundColor Yellow
        $restoreWarnings = $null
        Checkpoint-Computer -Description "Aegis Phoenix Suite v$($script:Version)" -RestorePointType "MODIFY_SETTINGS" -WarningVariable restoreWarnings -ErrorAction Stop
        
        if (@($restoreWarnings).Count -gt 0) {
            $warnText = (@($restoreWarnings) | ForEach-Object { [string]$_ }) -join ' | '
            Write-Warning (Get-AegisString 'system.restore.warn_throttled' $warnText)
            Write-Log -LogLevel WARN -Message "SISTEMA: Checkpoint-Computer emitio advertencia: $warnText"
        } else {
            Write-Host (Get-AegisString 'system.restore.ok_created') -ForegroundColor Green
            Write-Log -LogLevel ACTION -Message "SISTEMA: Se creo un punto de restauracion."
        }

    } catch {
        Write-Error (Get-AegisString 'system.restore.err_failed' $_.Exception.Message)
        Write-Log -LogLevel ERROR -Message "SISTEMA: Fallo la creacion del punto de restauracion. Error: $($_.Exception.Message)"
    } finally {
        # 4. Restauramos el estado original del servicio
        if ($serviceNeedsChange) {
            Write-Host (Get-AegisString 'system.restore.vss_restoring') -ForegroundColor Gray
            
            try {
                if ($null -ne $originalStartupType) {
                    Set-Service -Name VSS -StartupType $originalStartupType -ErrorAction SilentlyContinue
                }
                
                $vssCurrent = Get-Service -Name VSS -ErrorAction SilentlyContinue
                if ($originalStatus -eq 'Stopped' -and $vssCurrent -and $vssCurrent.Status -eq 'Running') {
                    Stop-Service -Name VSS -ErrorAction SilentlyContinue
                }
                Write-Host (Get-AegisString 'system.restore.vss_restored') -ForegroundColor Green
            } catch {
                Write-Warning (Get-AegisString 'system.restore.warn_vss_restore' $originalStartupType)
            }
        }
    }

    Read-Host (Get-AegisString 'system.restore.done_prompt')
}

# =========================================================================================
# MODULO DE REPARACION DE IMAGEN Y ARCHIVOS DEL SISTEMA
# =========================================================================================

function Get-AegisOnlineImageHealth {
    [CmdletBinding()]
    param()

    if (-not (Get-Command 'Repair-WindowsImage' -ErrorAction SilentlyContinue)) {
        return [PSCustomObject]@{
            State='Unknown'; RestartNeeded=$false
            Error='Repair-WindowsImage no esta disponible.'
        }
    }

    try {
        $image = Repair-WindowsImage -Online -CheckHealth -NoRestart -ErrorAction Stop
        $rawState = [string]$image.ImageHealthState
        $state = switch ($rawState) {
            'Healthy'       { 'Healthy' }
            'Repairable'    { 'Repairable' }
            'NonRepairable' { 'NonRepairable' }
            default         { 'Unknown' }
        }
        $restartNeeded = $false
        if ($image.PSObject.Properties['RestartNeeded']) {
            $restartNeeded = [bool]$image.RestartNeeded
        }
        return [PSCustomObject]@{
            State=$state; RestartNeeded=$restartNeeded; Error=$null
        }
    } catch {
        return [PSCustomObject]@{
            State='Unknown'; RestartNeeded=$false; Error=$_.Exception.Message
        }
    }
}

function Get-AegisFileContentSinceOffset {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)][string]$Path,
        [ValidateRange(0, [long]::MaxValue)][long]$Offset
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return '' }
    $stream = $null
    $reader = $null
    try {
        $share = [System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, $share)
        if ($Offset -gt $stream.Length) { $Offset = 0 }
        [void]$stream.Seek($Offset, [System.IO.SeekOrigin]::Begin)
        $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8, $true, 4096)
        return $reader.ReadToEnd()
    } catch {
        Write-Log -LogLevel WARN -Message "REPAIR: No se pudo leer el nuevo contenido de '$Path': $($_.Exception.Message)"
        return ''
    } finally {
        if ($reader) { $reader.Dispose() } elseif ($stream) { $stream.Dispose() }
    }
}

function Get-AegisSfcOutcome {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]$ProcessResult,
        [AllowEmptyString()][string]$CbsDelta = ''
    )

    if ($ProcessResult.TimedOut) { return 'TimedOut' }
    if ($CbsDelta -match '(?im)\[SR\].*(Cannot repair|Could not reproject|Repair failed|Cannot verify component)') {
        return 'Unrepaired'
    }
    # No se usa el texto generico "Repair complete": CBS puede escribirlo al
    # cerrar una transaccion aunque no hubiera archivos dañados.
    if ($CbsDelta -match '(?im)\[SR\].*(Repairing corrupted file|Repaired file)') {
        return 'Repaired'
    }
    if (-not $ProcessResult.Succeeded) { return 'Failed' }
    if ($CbsDelta -match '(?im)\[SR\]') { return 'Healthy' }
    return 'Unknown'
}

function Repair-SystemFiles {
    Clear-Host
    Write-AegisMenuHeading -Title (Get-AegisString 'system.repair.heading_title') -Parent (Get-AegisString 'system.heading_parent_maint')
    Write-Host ""
    Write-Host (Get-AegisString 'system.repair.intro') -ForegroundColor Yellow
    Write-Host (Get-AegisString 'system.repair.step1_desc')
    Write-Host (Get-AegisString 'system.repair.step2_desc')
    Write-Host (Get-AegisString 'system.repair.step3_desc')
    Write-Host (Get-AegisString 'system.repair.step4_desc')
    Write-Host ""
    Write-Host (Get-AegisString 'system.repair.est_time') -ForegroundColor Gray
    Write-Host (Get-AegisString 'system.repair.slow_warn') -ForegroundColor Red
    Write-Host ""

    $repairItems = @(
        @{ Value = 'CONTINUE'; Label = (Get-AegisString 'system.repair.opt_continue'); Color = 'Green' }
    )
    $choice = [string](Show-AegisConsoleMenu -Items $repairItems -AllowBack -BackValue 'BACK')

    # --- 1. Salida Rapida ---
    if ($choice -ne 'CONTINUE') {
        return
    }

    # --- Inicio del proceso real ---
    Write-Log -LogLevel INFO -Message "Usuario confirmo inicio de la secuencia de reparacion (SFC/DISM/CHKDSK)."
    Write-Host (Get-AegisString 'system.repair.starting') -ForegroundColor Cyan
    
    $repairsMade = $false
    $chkdskScheduled = $false
    $restartRecommended = $false
    $issuesRemain = $false
    $dismScanSucceeded = $false
    $dismHealthBefore = [PSCustomObject]@{ State='Unknown'; RestartNeeded=$false; Error=$null }

    # --- PASO 1: Reparar la Imagen de Windows con DISM ---
    Write-Host (Get-AegisString 'system.repair.p1_title') -ForegroundColor Yellow
    Write-Host (Get-AegisString 'system.repair.p1_stream') -ForegroundColor DarkCyan
    
    try {
        $dismScan = Invoke-AegisNativeProcess -FilePath 'DISM.exe' -ArgumentList @('/Online','/Cleanup-Image','/ScanHealth') -TimeoutSeconds 7200 -StreamOutput
        $dismScanSucceeded = $true
        Write-Host (Get-AegisString 'system.repair.p1_done' $dismScan.ExitCode) -ForegroundColor Green
        Write-Log -LogLevel INFO -Message "REPAIR/DISM ScanHealth: Finalizo con codigo $($dismScan.ExitCode); salida mostrada en tiempo real."
    } catch {
        Write-Log -LogLevel WARN -Message "DISM: ScanHealth fallo: $($_.Exception.Message)"
        Write-Warning (Get-AegisString 'system.repair.p1_warn_fail')
    }

    $dismHealthBefore = Get-AegisOnlineImageHealth
    if ($dismHealthBefore.RestartNeeded) { $restartRecommended = $true }
    if ($dismHealthBefore.Error) {
        Write-Log -LogLevel WARN -Message "REPAIR/DISM: No se pudo consultar ImageHealthState: $($dismHealthBefore.Error)"
    }

    $runRestoreHealth = $false
    switch ($dismHealthBefore.State) {
        'Healthy' {
            Write-Host (Get-AegisString 'system.repair.dism_healthy') -ForegroundColor Green
        }
        'Repairable' {
            Write-Warning (Get-AegisString 'system.repair.dism_repairable')
            $runRestoreHealth = $true
        }
        'NonRepairable' {
            Write-Error (Get-AegisString 'system.repair.dism_nonrepairable')
            Write-Log -LogLevel ERROR -Message "REPAIR/DISM: ImageHealthState=NonRepairable."
            $issuesRemain = $true
        }
        default {
            $reason = if ($dismScanSucceeded) {
                Get-AegisString 'system.repair.dism_unknown_after_scan'
            } else {
                Get-AegisString 'system.repair.dism_unknown_both_failed'
            }
            Write-Warning $reason
            $runRestoreHealth = Test-AegisYesResponse (Read-Host (Get-AegisString 'system.repair.prompt_restore_health'))
            if (-not $runRestoreHealth) { $issuesRemain = $true }
        }
    }

    # RestoreHealth solo se ejecuta ante corrupcion reparable o confirmacion
    # explicita cuando el estado estructurado no esta disponible.
    Write-Host (Get-AegisString 'system.repair.p2_title') -ForegroundColor Yellow
    if ($runRestoreHealth) {
        Write-Host (Get-AegisString 'system.repair.p2_stream') -ForegroundColor DarkCyan
        try {
            $dismRestore = Invoke-AegisNativeProcess -FilePath 'DISM.exe' -ArgumentList @('/Online','/Cleanup-Image','/RestoreHealth') -TimeoutSeconds 10800 -StreamOutput
            Write-Host (Get-AegisString 'system.repair.p2_done' $dismRestore.ExitCode) -ForegroundColor Green
            Write-Log -LogLevel INFO -Message "REPAIR/DISM RestoreHealth: Finalizo con codigo $($dismRestore.ExitCode); salida mostrada en tiempo real."

            $dismHealthAfter = Get-AegisOnlineImageHealth
            if ($dismHealthAfter.RestartNeeded) { $restartRecommended = $true }
            if ($dismHealthBefore.State -eq 'Repairable' -and $dismHealthAfter.State -eq 'Healthy') {
                $repairsMade = $true
                Write-Host (Get-AegisString 'system.repair.p2_repaired') -ForegroundColor Green
            } elseif ($dismHealthAfter.State -eq 'Healthy') {
                Write-Host (Get-AegisString 'system.repair.p2_healthy_unknown') -ForegroundColor Green
            } elseif ($dismHealthAfter.State -in @('Repairable','NonRepairable')) {
                $issuesRemain = $true
                Write-Warning (Get-AegisString 'system.repair.p2_still_bad' $dismHealthAfter.State)
            } elseif ($dismHealthAfter.State -eq 'Unknown') {
                $issuesRemain = $true
                Write-Warning (Get-AegisString 'system.repair.p2_unknown_after')
                Write-Log -LogLevel WARN -Message "REPAIR/DISM: RestoreHealth codigo 0; estado posterior desconocido. $($dismHealthAfter.Error)"
            }
        } catch {
            $issuesRemain = $true
            Write-Log -LogLevel WARN -Message "DISM: RestoreHealth fallo: $($_.Exception.Message)"
            Write-Warning (Get-AegisString 'system.repair.p2_warn_fail')
        }
    } else {
        $skipReason = if ($dismHealthBefore.State -eq 'Healthy') { Get-AegisString 'system.repair.skip_already_healthy' } else { Get-AegisString 'system.repair.skip_not_authorized' }
        Write-Host (Get-AegisString 'system.repair.p2_skipped' $skipReason) -ForegroundColor Gray
    }

    # --- PASO 3: Reparar Archivos del Sistema con SFC ---
    Write-Host (Get-AegisString 'system.repair.p3_title') -ForegroundColor Yellow
    Write-Host (Get-AegisString 'system.repair.p3_stream') -ForegroundColor DarkCyan
    $cbsPath = Join-Path $env:SystemRoot 'Logs\CBS\CBS.log'
    [long]$cbsOffset = 0
    if (Test-Path -LiteralPath $cbsPath -PathType Leaf) {
        $cbsOffset = (Get-Item -LiteralPath $cbsPath -ErrorAction SilentlyContinue).Length
    }

    try {
        $sfcResult = Invoke-AegisNativeProcess -FilePath 'sfc.exe' -ArgumentList @('/scannow') -TimeoutSeconds 10800 -StreamOutput -NoThrow
        $cbsDelta = Get-AegisFileContentSinceOffset -Path $cbsPath -Offset $cbsOffset
        $sfcOutcome = Get-AegisSfcOutcome -ProcessResult $sfcResult -CbsDelta $cbsDelta

        switch ($sfcOutcome) {
            'Healthy' {
                Write-Host (Get-AegisString 'system.repair.sfc_healthy') -ForegroundColor Green
                Write-Log -LogLevel INFO -Message "REPAIR/SFC: Estado=Healthy; codigo $($sfcResult.ExitCode)."
            }
            'Repaired' {
                $repairsMade = $true
                $restartRecommended = $true
                Write-Host (Get-AegisString 'system.repair.sfc_repaired') -ForegroundColor Green
                Write-Log -LogLevel ACTION -Message "REPAIR/SFC: Estado=Repaired; codigo $($sfcResult.ExitCode)."
            }
            'Unrepaired' {
                $issuesRemain = $true
                Write-Warning (Get-AegisString 'system.repair.sfc_unrepaired')
                Write-Log -LogLevel ERROR -Message "REPAIR/SFC: Estado=Unrepaired; codigo $($sfcResult.ExitCode)."
            }
            'TimedOut' {
                $issuesRemain = $true
                Write-Warning (Get-AegisString 'system.repair.sfc_timeout')
                Write-Log -LogLevel ERROR -Message "REPAIR/SFC: Estado=TimedOut."
            }
            'Failed' {
                $issuesRemain = $true
                Write-Warning (Get-AegisString 'system.repair.sfc_failed' $sfcResult.ExitCode)
                Write-Log -LogLevel ERROR -Message "REPAIR/SFC: Estado=Failed; codigo $($sfcResult.ExitCode)."
            }
            default {
                $issuesRemain = $true
                Write-Warning (Get-AegisString 'system.repair.sfc_unknown')
                Write-Log -LogLevel WARN -Message "REPAIR/SFC: Estado=Unknown; codigo $($sfcResult.ExitCode)."
            }
        }
    } catch {
        $issuesRemain = $true
        Write-Warning (Get-AegisString 'system.repair.sfc_error' $_.Exception.Message)
        Write-Log -LogLevel ERROR -Message "REPAIR/SFC: Fallo no controlado: $($_.Exception.Message)"
    }

    # --- PASO 4 (UNIVERSAL): CHKDSK PROFUNDO ---
    Write-Host (Get-AegisString 'system.repair.p4_title') -ForegroundColor Cyan
    Write-Host (Get-AegisString 'system.repair.p4_desc') -ForegroundColor Gray
    
    $chkdskChoice = Read-Host (Get-AegisString 'system.repair.prompt_chkdsk')
    
    if (Test-AegisYesResponse $chkdskChoice) {
        try {
            $driveLetter = $env:SystemDrive.TrimEnd(':')
            $volume = Get-Volume -DriveLetter $driveLetter -ErrorAction Stop
            if ($volume.FileSystem -ne 'NTFS') { throw (Get-AegisString 'system.repair.err_not_ntfs' $volume.FileSystem) }
            Write-Host (Get-AegisString 'system.repair.p4_stream' $env:SystemDrive) -ForegroundColor DarkCyan
            $scanResult = Invoke-AegisNativeProcess -FilePath 'chkdsk.exe' -ArgumentList @($env:SystemDrive, '/scan') -TimeoutSeconds 7200 -ValidExitCodes @(0,1,2) -StreamOutput -NoThrow

            $offerOfflineRepair = $false
            switch ([int]$scanResult.ExitCode) {
                0 {
                    Write-Host (Get-AegisString 'system.repair.chkdsk_ok') -ForegroundColor Green
                    Write-Log -LogLevel INFO -Message "REPAIR/CHKDSK: Codigo 0; sin errores."
                }
                1 {
                    $repairsMade = $true
                    Write-Host (Get-AegisString 'system.repair.chkdsk_repaired') -ForegroundColor Green
                    Write-Log -LogLevel ACTION -Message "REPAIR/CHKDSK: Codigo 1; errores encontrados y corregidos."
                }
                2 {
                    $issuesRemain = $true
                    $offerOfflineRepair = $true
                    Write-Warning (Get-AegisString 'system.repair.chkdsk_code2')
                    Write-Log -LogLevel WARN -Message "REPAIR/CHKDSK: Codigo 2; se ofrecera reparacion al reiniciar."
                }
                3 {
                    $issuesRemain = $true
                    $offerOfflineRepair = $true
                    Write-Warning (Get-AegisString 'system.repair.chkdsk_code3')
                    Write-Log -LogLevel ERROR -Message "REPAIR/CHKDSK: Codigo 3; errores no corregidos."
                }
                default {
                    $issuesRemain = $true
                    $offerOfflineRepair = $true
                    $failureReason = if ($scanResult.TimedOut) { Get-AegisString 'system.repair.chkdsk_timeout_reason' } else { Get-AegisString 'system.repair.chkdsk_code_reason' $scanResult.ExitCode }
                    Write-Warning (Get-AegisString 'system.repair.chkdsk_failed' $failureReason)
                    Write-Log -LogLevel ERROR -Message "REPAIR/CHKDSK: Fallo con $failureReason."
                }
            }

            if ($offerOfflineRepair) {
                $scheduleChoice = Read-Host (Get-AegisString 'system.repair.prompt_schedule_chkdsk')
                if (Test-AegisYesResponse $scheduleChoice) {
                    # Marcar el volumen como sucio y habilitar su comprobacion al arranque para que autochk realmente se ejecute
                    Invoke-AegisNativeProcess -FilePath 'fsutil.exe' -ArgumentList @('dirty', 'set', $env:SystemDrive) -TimeoutSeconds 60 | Out-Null
                    Invoke-AegisNativeProcess -FilePath 'chkntfs.exe' -ArgumentList @('/C', $env:SystemDrive) -TimeoutSeconds 60 | Out-Null
                    Write-Host (Get-AegisString 'system.repair.chkdsk_scheduled') -ForegroundColor Green
                    Write-Log -LogLevel ACTION -Message "REPAIR: Se programo comprobacion de $env:SystemDrive con fsutil dirty set y chkntfs /C."
                    $chkdskScheduled = $true
                } else {
                    Write-Warning (Get-AegisString 'system.repair.chkdsk_not_scheduled')
                }
            }
        } catch {
            $issuesRemain = $true
            Write-Error (Get-AegisString 'system.repair.chkdsk_err' $_.Exception.Message)
            Write-Log -LogLevel ERROR -Message "REPAIR/CHKDSK: $($_.Exception.Message)"
        }
    } else {
        Write-Host (Get-AegisString 'system.repair.chkdsk_skipped') -ForegroundColor Gray
    }

    # --- Conclusion ---
    Write-Host (Get-AegisString 'system.repair.completed') -ForegroundColor Green

    if ($issuesRemain) {
        Write-Warning (Get-AegisString 'system.repair.issues_remain')
    }

    if ($chkdskScheduled -or $restartRecommended) {
        $msg = if ($chkdskScheduled) {
            Get-AegisString 'system.repair.rec_chkdsk'
        } else {
            Get-AegisString 'system.repair.rec_reboot'
        }
        Write-Host (Get-AegisString 'system.repair.rec_prefix' $msg) -ForegroundColor Cyan
        $choice = Read-Host (Get-AegisString 'system.repair.prompt_reboot')
        if (Test-AegisYesResponse $choice) {
            Write-Host (Get-AegisString 'system.repair.rebooting') -ForegroundColor Yellow
            Invoke-AegisNativeProcess -FilePath 'shutdown.exe' -ArgumentList @('/r','/t','60','/c',(Get-AegisString 'system.repair.shutdown_comment')) -TimeoutSeconds 30 | Out-Null
            Write-Host (Get-AegisString 'system.repair.reboot_cancel_hint') -ForegroundColor Cyan
        }
    } elseif ($repairsMade) {
        Write-Host (Get-AegisString 'system.repair.done_repaired_no_reboot') -ForegroundColor Green
    } elseif (-not $issuesRemain) {
        Write-Host (Get-AegisString 'system.repair.done_healthy') -ForegroundColor Green
    } else {
        Write-Host (Get-AegisString 'system.repair.done_no_reboot') -ForegroundColor Gray
    }

    Write-Host ""
    Read-Host (Get-AegisString 'common.press_enter_back')
}

# ===================================================================
# MODULO DE Purgado de cache de RAM (Nativo C#)
# ===================================================================

function Clear-RAMCache {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()
    
    Write-Log -LogLevel INFO -Message "SISTEMA: Usuario abrio la funcion experimental de purgado de memoria Standby."
    
    Write-Host (Get-AegisString 'system.ram.title') -ForegroundColor Yellow
    Write-Warning (Get-AegisString 'system.ram.warn1')
    Write-Warning (Get-AegisString 'system.ram.warn2')
    if ((Read-Host (Get-AegisString 'system.ram.prompt_confirm')).ToUpperInvariant() -ne 'EXPERIMENTAL') { return }

    # --- 1. MOTOR C# NATIVO PARA GESTION DE MEMORIA ---
    $csharpMemoryPurger = @"
    using System;
    using System.Runtime.InteropServices;

    public class AegisMemoryPurger
    {
        [DllImport("advapi32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool OpenProcessToken(IntPtr ProcessHandle, UInt32 DesiredAccess, out IntPtr TokenHandle);

        [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Auto)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool LookupPrivilegeValue(string lpSystemName, string lpName, out LUID lpLuid);

        [DllImport("advapi32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool AdjustTokenPrivileges(IntPtr TokenHandle, [MarshalAs(UnmanagedType.Bool)] bool DisableAllPrivileges, ref TOKEN_PRIVILEGES NewState, UInt32 Zero, IntPtr Null1, IntPtr Null2);

        [DllImport("ntdll.dll")]
        static extern UInt32 NtSetSystemInformation(int InfoClass, IntPtr Info, int Length);

        [DllImport("kernel32.dll")]
        static extern IntPtr GetCurrentProcess();

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool CloseHandle(IntPtr hObject);

        [StructLayout(LayoutKind.Sequential)]
        struct LUID {
            public uint LowPart;
            public int HighPart;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct TOKEN_PRIVILEGES {
            public uint PrivilegeCount;
            public LUID Luid;
            public uint Attributes;
        }

        const uint TOKEN_QUERY = 0x0008;
        const uint TOKEN_ADJUST_PRIVILEGES = 0x0020;
        const string SE_PROFILE_SINGLE_PROCESS_NAME = "SeProfileSingleProcessPrivilege";
        const uint SE_PRIVILEGE_ENABLED = 0x00000002;

        public static bool ExecutePurge()
        {
            IntPtr tokenHandle = IntPtr.Zero;
            IntPtr pCommand = IntPtr.Zero;
            try {
                // 1. Obtener el token del proceso actual
                if (!OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, out tokenHandle)) return false;

                // 2. Buscar el LUID del privilegio necesario para tocar la memoria Standby
                LUID luid;
                if (!LookupPrivilegeValue(null, SE_PROFILE_SINGLE_PROCESS_NAME, out luid)) return false;

                // 3. Ajustar privilegios
                TOKEN_PRIVILEGES tp = new TOKEN_PRIVILEGES();
                tp.PrivilegeCount = 1;
                tp.Luid = luid;
                tp.Attributes = SE_PRIVILEGE_ENABLED;
                if (!AdjustTokenPrivileges(tokenHandle, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero)) return false;
                if (Marshal.GetLastWin32Error() == 1300) return false; // ERROR_NOT_ALL_ASSIGNED

                // 4. Llamada API a NtSetSystemInformation
                // SystemMemoryListInformation (Clase 80), Comando 4 (EmptyStandbyList)
                int infoClass = 80; 
                int command = 4;    
                
                pCommand = Marshal.AllocHGlobal(Marshal.SizeOf(command));
                Marshal.WriteInt32(pCommand, command);
                
                uint status = NtSetSystemInformation(infoClass, pCommand, Marshal.SizeOf(command));

                // Si status es 0 (STATUS_SUCCESS), la operacion fue un exito
                return (status == 0);
            } catch {
                return false;
            } finally {
                if (pCommand != IntPtr.Zero) Marshal.FreeHGlobal(pCommand);
                if (tokenHandle != IntPtr.Zero) CloseHandle(tokenHandle);
            }
        }
    }
"@

    # Compilar el código solo si no existe ya en la sesión actual
    if (-not ([System.Management.Automation.PSTypeName]'AegisMemoryPurger').Type) {
        try {
            Add-Type -TypeDefinition $csharpMemoryPurger -Language CSharp
        } catch {
            Write-Error (Get-AegisString 'system.ram.err_compile' $_.Exception.Message)
            Write-Log -LogLevel ERROR -Message "RAM CLEAN: Error compilando AegisMemoryPurger."
            return
        }
    }

    # --- 2. MEDICION PREVIA (Snapshot) ---
    $ramBefore = (Get-CimInstance -ClassName Win32_OperatingSystem).FreePhysicalMemory
    Write-Host (Get-AegisString 'system.ram.initial_ram' ([math]::Round($ramBefore / 1KB, 0))) -ForegroundColor Gray

    # --- 3. EJECUCION DE PURGADO ---
    if ($PSCmdlet.ShouldProcess((Get-AegisString 'system.ram.should_target'), (Get-AegisString 'system.ram.should_action'))) {
        Write-Host (Get-AegisString 'system.ram.purging') -ForegroundColor DarkGray
        
        $success = [AegisMemoryPurger]::ExecutePurge()
        
        if ($success) {
            # Pequeña pausa para que el SO actualice los contadores en WMI
            Start-Sleep -Seconds 1 

            # --- 4. MEDICION POSTERIOR ---
            $ramAfter = (Get-CimInstance -ClassName Win32_OperatingSystem).FreePhysicalMemory
            $freedKB = $ramAfter - $ramBefore
            
            # Normalizar si sale negativo por fluctuaciones naturales de uso del sistema
            if ($freedKB -lt 0) { $freedKB = 0 }
            
            $freedMB = [math]::Round($freedKB / 1KB, 0)
            
            Write-Host (Get-AegisString 'system.ram.success') -ForegroundColor Green
            Write-Host (Get-AegisString 'system.ram.recovered_label') -NoNewline
            Write-Host "$freedMB MB" -ForegroundColor Yellow
            
            Write-Log -LogLevel ACTION -Message "RAM CLEAN: Se purgo la memoria Standby con API nativa. Recuperados aprox: $freedMB MB."
        } else {
            Write-Error (Get-AegisString 'system.ram.err_kernel')
            Write-Log -LogLevel ERROR -Message "RAM CLEAN: NtSetSystemInformation devolvio un error."
        }
    }
    
    Write-Host ""
    Read-Host (Get-AegisString 'common.press_enter_back')
}

# ===================================================================
# MODULO DE limpieza de caches del sistema
# ===================================================================

function Clear-SystemCaches {
    Write-Log -LogLevel INFO -Message "CACHES: Usuario entro al menu de caches del sistema."

    $lastIdx = 0

    while ($true) {
        $cacheItems = @(
            @{ Value = 'DNS';   Label = (Get-AegisString 'system.caches.opt_dns_label');   Color = 'White'; Details = @((Get-AegisString 'system.caches.opt_dns_detail'));   SpaceAfter = $true }
            @{ Value = 'ARP';   Label = (Get-AegisString 'system.caches.opt_arp_label');   Color = 'White'; Details = @((Get-AegisString 'system.caches.opt_arp_detail'));   SpaceAfter = $true }
            @{ Value = 'ICONS'; Label = (Get-AegisString 'system.caches.opt_icons_label'); Color = 'White'; Details = @((Get-AegisString 'system.caches.opt_icons_detail')); SpaceAfter = $true }
            @{ Value = 'STORE'; Label = (Get-AegisString 'system.caches.opt_store_label'); Color = 'White'; Details = @((Get-AegisString 'system.caches.opt_store_detail')); SpaceAfter = $true }
            @{ Value = 'FONTS'; Label = (Get-AegisString 'system.caches.opt_fonts_label'); Color = 'White'; Details = @((Get-AegisString 'system.caches.opt_fonts_detail')); SpaceAfter = $true }
            @{ Value = 'SSL';   Label = (Get-AegisString 'system.caches.opt_ssl_label');   Color = 'White'; Details = @((Get-AegisString 'system.caches.opt_ssl_detail'));   SpaceAfter = $true }
            @{ Type = 'Separator'; Text = '-------------------------------------------------------'; Color = 'DarkGray' }
            @{ Value = 'ALL';   Label = (Get-AegisString 'system.caches.opt_all_label');   Color = 'Yellow' }
        )
        Clear-Host
        Write-AegisMenuHeading -Title (Get-AegisString 'system.caches.heading_title') -Parent (Get-AegisString 'system.heading_parent_maint')
        Write-Host ""

        $choice = [string](Show-AegisConsoleMenu -Items $cacheItems -AllowBack -BackValue 'BACK' -DefaultIndex $lastIdx)

        if ($choice -eq 'BACK') { return }

        # --- LOGICA DE SELECCION ---
        $tasks = @()
        switch ($choice) {
            'DNS'   { $lastIdx = 0; $tasks += "DNS" }
            'ARP'   { $lastIdx = 1; $tasks += "ARP" }
            'ICONS' { $lastIdx = 2; $tasks += "ICONS" }
            'STORE' { $lastIdx = 3; $tasks += "STORE" }
            'FONTS' { $lastIdx = 4; $tasks += "FONTS" }
            'SSL'   { $lastIdx = 5; $tasks += "SSL" }
            'ALL'   { $lastIdx = 6; $tasks = @("DNS", "ARP", "SSL", "FONTS", "ICONS", "STORE") }
            default { continue }
        }

        # --- EJECUCION DE TAREAS CON COMPROBACIONES ---
        if ($tasks.Count -gt 0) {
            Write-Host (Get-AegisString 'system.caches.starting') -ForegroundColor Yellow
            
            foreach ($task in $tasks) {
                Write-Host (Get-AegisString 'system.caches.processing_task' $task) -ForegroundColor DarkGray
                try {
                    switch ($task) {
                        "DNS" {
                            Write-Host (Get-AegisString 'system.caches.dns_cleaning') -NoNewline
                            $dnsSuccess = $false
                            
                            # Intento 1: Cmdlet Moderno
                            try {
                                Clear-DnsClientCache -ErrorAction Stop
                                $dnsSuccess = $true
                            } catch {
                                # Intento 2: Legacy
                                $dnsResult = Invoke-AegisNativeProcess -FilePath 'ipconfig.exe' -ArgumentList @('/flushdns') -TimeoutSeconds 30 -NoThrow
                                if ($dnsResult.Succeeded) { $dnsSuccess = $true }
                            }

                            if ($dnsSuccess) {
                                Write-Host (Get-AegisString 'system.caches.tag_ok') -ForegroundColor Green
                                Write-Log -LogLevel ACTION -Message "CACHES: DNS limpiado exitosamente."
                            } else {
                                Write-Host (Get-AegisString 'system.caches.tag_failed') -ForegroundColor Red
                                Write-Log -LogLevel ERROR -Message "CACHES: Fallo al limpiar DNS."
                            }
                        }

                        "ARP" {
                            Write-Host (Get-AegisString 'system.caches.arp_cleaning') -NoNewline
                            # Ejecucion y captura de error
                            $proc = Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('interface','ip','delete','arpcache') -TimeoutSeconds 30 -NoThrow
                            
                            if ($proc.ExitCode -eq 0) {
                                Write-Host (Get-AegisString 'system.caches.tag_ok') -ForegroundColor Green
                            } elseif ($proc.ExitCode -eq 1) {
                                Write-Host (Get-AegisString 'system.caches.tag_elevate') -ForegroundColor Red
                            } else {
                                Write-Host (Get-AegisString 'system.caches.tag_error_code' $proc.ExitCode) -ForegroundColor Red
                            }
                        }

                        "SSL" {
                            Write-Host (Get-AegisString 'system.caches.ssl_cleaning') -NoNewline
                            $proc = Invoke-AegisNativeProcess -FilePath 'certutil.exe' -ArgumentList @('-urlcache','*','delete') -TimeoutSeconds 120 -NoThrow
                            
                            if ($proc.ExitCode -eq 0) {
                                Write-Host (Get-AegisString 'system.caches.tag_ok') -ForegroundColor Green
                            } else {
                                Write-Host (Get-AegisString 'system.caches.tag_warning') -ForegroundColor Yellow
                                Write-Host (Get-AegisString 'system.caches.ssl_maybe_empty') -ForegroundColor Gray
                            }
                        }

                        "FONTS" {
                            Write-Host (Get-AegisString 'system.caches.fonts_cleaning') -ForegroundColor Cyan
                            
                            $svcName = "FontCache"
                            $svc = Get-Service $svcName -ErrorAction SilentlyContinue
                            $wasRunning = ($null -ne $svc -and $svc.Status -eq 'Running')

                            # 1. Detener Servicio
                            if ($wasRunning) {
                                Write-Host (Get-AegisString 'system.caches.fonts_stopping') -ForegroundColor Gray
                                Stop-Service $svcName -Force -ErrorAction SilentlyContinue
                                Start-Sleep -Milliseconds 500
                            }
                            
                            # 2. Eliminar Archivos
                            $fontCachePath = "$env:SystemRoot\ServiceProfiles\LocalService\AppData\Local\FontCache"
                            if (Test-Path -LiteralPath $fontCachePath) {
                                $files = @(Get-ChildItem -LiteralPath $fontCachePath -Filter "*.dat" -File -ErrorAction SilentlyContinue)
                                if ($files.Count -gt 0) {
                                    foreach ($f in $files) {
                                        Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
                                    }
                                    $remaining = @(Get-ChildItem -LiteralPath $fontCachePath -Filter "*.dat" -File -ErrorAction SilentlyContinue)
                                    if ($remaining.Count -eq 0) {
                                        Write-Host (Get-AegisString 'system.caches.fonts_deleted') -ForegroundColor Green
                                    } else {
                                        Write-Host (Get-AegisString 'system.caches.fonts_locked' $remaining.Count) -ForegroundColor Yellow
                                    }
                                } else {
                                    Write-Host (Get-AegisString 'system.caches.fonts_none') -ForegroundColor Gray
                                }
                            }
                            
                            # 3. Reiniciar Servicio (solo si estaba corriendo)
                            if ($wasRunning) {
                                Start-Service $svcName -ErrorAction SilentlyContinue
                                Write-Host (Get-AegisString 'system.caches.fonts_restarted') -ForegroundColor Green
                            }
                        }

                        "ICONS" {
                            Write-Host (Get-AegisString 'system.caches.icons_cleaning') -ForegroundColor Cyan
                            Write-Host (Get-AegisString 'system.caches.icons_restarting_explorer') -ForegroundColor Yellow
                            
                            # Comprobación de seguridad antes de matar Explorer
                            try {
                                Stop-Process -Name "explorer" -Force -ErrorAction Stop
                                Start-Sleep -Milliseconds 500
                                
                                $iconPath = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
                                $deletedCount = 0
                                
                                # Borrado selectivo (envuelto en @() para evitar error op_Addition con 1 solo archivo)
                                $items = @(Get-ChildItem -LiteralPath $iconPath -Filter "iconcache_*.db" -File -ErrorAction SilentlyContinue)
                                $items += @(Get-ChildItem -LiteralPath $iconPath -Filter "thumbcache_*.db" -File -ErrorAction SilentlyContinue)
                                
                                foreach ($item in $items) {
                                    try {
                                        Remove-Item -LiteralPath $item.FullName -Force -ErrorAction Stop
                                        $deletedCount++
                                    } catch {
                                        Write-Log -LogLevel WARN -Message "CACHES: No se pudo eliminar '$($item.FullName)': $($_.Exception.Message)"
                                    }
                                }
                                Write-Host (Get-AegisString 'system.caches.icons_purged' $deletedCount) -ForegroundColor Gray
                            } catch {
                                Write-Warning (Get-AegisString 'system.caches.icons_warn_fail')
                            } finally {
                                # Dar breve margen a AutoRestartShell para evitar duplicar explorer.exe
                                Start-Sleep -Milliseconds 500
                                if (-not (Get-Process -Name "explorer" -ErrorAction SilentlyContinue)) {
                                    Start-Process "explorer.exe"
                                    Write-Host (Get-AegisString 'system.caches.icons_explorer_restarted') -ForegroundColor Green
                                } else {
                                    Write-Host (Get-AegisString 'system.caches.icons_explorer_auto') -ForegroundColor Green
                                }
                            }
                        }

                        "STORE" {
                            Write-Host (Get-AegisString 'system.caches.store_resetting') -ForegroundColor Cyan
                            Write-Host (Get-AegisString 'system.caches.store_hint') -ForegroundColor Gray
                            
                            try {
                                # Usamos Start-Process para monitorear
                                $p = Start-Process "wsreset.exe" -PassThru
                                
                                # Esperamos maximo 10 segundos para no congelar el script si wsreset se cuelga
                                $timeout = 0
                                while (-not $p.HasExited -and $timeout -lt 10) {
                                    Start-Sleep -Seconds 1
                                    $timeout++
                                }
                                
                                if ($p.HasExited) {
                                    Write-Host (Get-AegisString 'system.caches.store_done') -ForegroundColor Green
                                } else {
                                    Write-Host (Get-AegisString 'system.caches.store_bg') -ForegroundColor Yellow
                                }
                            } catch {
                                Write-Error (Get-AegisString 'system.caches.store_err')
                            }
                        }
                    }
                } catch {
                    Write-Error (Get-AegisString 'system.caches.err_fatal' $task $_.Exception.Message)
                }
            }

            Write-Host (Get-AegisString 'system.caches.all_done') -ForegroundColor Green
            Read-Host (Get-AegisString 'common.press_enter_continue')
        }
    }
}

# ===================================================================
# MODULO DE Optimizacion de unidades
# ===================================================================

function Optimize-Drives {
    Write-Log -LogLevel INFO -Message "DISCOS: Usuario entro al menu de optimizacion avanzada."
    
    # --- CONFIGURACION DE LOGGING ---
    $parentDir = Split-Path -Parent $PSScriptRoot
    $logDir = Join-Path -Path $parentDir -ChildPath "Logs"
    if (-not (Test-Path $logDir)) { New-Item -Path $logDir -ItemType Directory | Out-Null }
    
    $logFileName = "Optimizacion_Detallada_$(Get-Date -Format 'yyyy-MM-dd_HH-mm').log"
    $logFile = Join-Path -Path $logDir -ChildPath $logFileName

    # --- HELPER 1: Escribir en Log (Limpieza Null Bytes) ---
    function Write-LogFile {
        param([string]$Text, [bool]$IsHeader = $false)
        $cleanText = $Text -replace '\0', '' # Elimina bytes nulos que rompen logs
        if ($IsHeader) {
            $separator = "=" * 60
            "$separator`r`n$cleanText`r`n$separator" | Out-File -LiteralPath $logFile -Append -Encoding UTF8
        } else {
            $cleanText | Out-File -LiteralPath $logFile -Append -Encoding UTF8
        }
    }

    # --- HELPER 2: Salida Dual ---
    function Write-Dual {
        param(
            [Parameter(Mandatory=$true)][string]$Message,
            [string]$Color = "White",
            [switch]$NoNewLine
        )
        if ($NoNewLine) { Write-Host $Message -NoNewline -ForegroundColor $Color }
        else { Write-Host $Message -ForegroundColor $Color }

        $timestamp = Get-Date -Format "HH:mm:ss"
        Write-LogFile "[$timestamp] $Message"
    }

    # Header del Log
    $headerInfo = Get-AegisString 'system.drives.log_header' (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $env:COMPUTERNAME $env:USERNAME ((Get-CimInstance Win32_OperatingSystem).Caption)
    Write-LogFile $headerInfo -IsHeader $true

    # --- FUNCIONES INTERNAS ---
    function Test-VolumeDirtyInternal {
        param($Letter)
        try {
            $v = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$($Letter):'" -ErrorAction Stop
            return $v.VolumeDirty
        } catch { return $false }
    }

    function Get-MediaTypeInternal {
        param($Letter)
        try {
            $part = Get-Partition -DriveLetter $Letter -ErrorAction Stop
            $disk = Get-Disk -Number $part.DiskNumber -ErrorAction Stop
            if ($disk.Model -match "Virtual|Storage Space" -or $disk.BusType -eq "FileBackedVirtual") { return "Virtual" }
            $pDisk = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq $disk.Number } | Select-Object -First 1
            if ($pDisk) { return $pDisk.MediaType }
        } catch {
            Write-Log -LogLevel WARN -Message "UNIDADES: No se pudo detectar el tipo de '$Letter`:': $($_.Exception.Message)"
        }
        return "Unknown"
    }

    # Estado Global TRIM (NTFS). Priorizar la linea NTFS para no confundirse con ReFS en Windows 10/11.
    $trimResult = Invoke-AegisNativeProcess -FilePath 'fsutil.exe' -ArgumentList @('behavior','query','DisableDeleteNotify') -TimeoutSeconds 30 -NoThrow
    $trimMatch = $null
    if ($trimResult.Succeeded -and $trimResult.StdOut) {
        $trimMatch = [regex]::Match($trimResult.StdOut, '(?im)NTFS\s+DisableDeleteNotify\s*=\s*([01])')
        if (-not $trimMatch.Success) {
            $trimMatch = [regex]::Match($trimResult.StdOut, '(?im)DisableDeleteNotify\s*=\s*([01])')
        }
    }
    $trimKnown = ($null -ne $trimMatch -and $trimMatch.Success)
    $isTrimEnabledGlobal = ($trimKnown -and $trimMatch.Groups[1].Value -eq '0')
    $trimLabelGlobal = if (-not $trimKnown) { Get-AegisString 'system.drives.trim_unknown' } elseif ($isTrimEnabledGlobal) { Get-AegisString 'system.drives.trim_on' } else { Get-AegisString 'system.drives.trim_off' }
    $trimColorGlobal = if (-not $trimKnown) { "Yellow" } elseif ($isTrimEnabledGlobal) { "Green" } else { "Red" }

    # --- BUCLE PRINCIPAL ---
    while ($true) {
        $volumes = @(Get-Volume | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter } | Sort-Object DriveLetter)

        if ($volumes.Count -eq 0) {
            Write-Warning (Get-AegisString 'system.drives.warn_no_fixed')
            return
        }

        # CONSTRUCCION DE INVENTARIO
        $driveList = @()
        foreach ($vol in $volumes) {
            $letter = $vol.DriveLetter
            $type = Get-MediaTypeInternal -Letter $letter
            $isDirty = Test-VolumeDirtyInternal -Letter $letter
            $integrityStr = if ($isDirty) { Get-AegisString 'system.drives.integrity_corrupt' } else { Get-AegisString 'system.drives.integrity_healthy' }
            
            $totalGB = [math]::Round($vol.Size / 1GB, 2)
            $freeGB  = [math]::Round($vol.SizeRemaining / 1GB, 2)

            $trimStatus = "N/A"
            if ($type -eq 'SSD' -or $type -eq 'Virtual' -or $type -eq 'Tiered') {
                if ($isTrimEnabledGlobal) { $trimStatus = Get-AegisString 'system.drives.trim_active' } else { $trimStatus = Get-AegisString 'system.drives.trim_inactive' }
            } else { $trimStatus = "-" }

            $blStatus = Get-AegisString 'system.drives.bl_unlocked'
            $isLocked = $false
            $bl = $null
            try {
                $bl = Get-BitLockerVolume -MountPoint "$($letter):" -ErrorAction SilentlyContinue
                if ($bl) {
                    if ($bl.ProtectionStatus -eq 'On' -and $bl.LockStatus -eq 'Locked') { $blStatus = Get-AegisString 'system.drives.bl_locked'; $isLocked = $true }
                    elseif ($bl.ProtectionStatus -eq 'On') { $blStatus = Get-AegisString 'system.drives.bl_encrypted' }
                }
            } catch {
                Write-Log -LogLevel WARN -Message "UNIDADES: BitLocker no disponible para '$letter`:': $($_.Exception.Message)"
            }

            $driveList += [PSCustomObject]@{
                Letter    = $letter
                Label     = if ($vol.FileSystemLabel) { $vol.FileSystemLabel } else { Get-AegisString 'system.drives.no_label' }
                Total     = $totalGB
                Free      = $freeGB
                Type      = $type
                Integrity = $integrityStr
                BLStatus  = $blStatus
                IsDirty   = $isDirty
                IsLocked  = $isLocked
                Trim      = $trimStatus
            }
        }

        Clear-Host
        Write-AegisMenuHeading -Title (Get-AegisString 'system.drives.heading_title') -Parent (Get-AegisString 'system.heading_parent_maint')
        Write-Host (Get-AegisString 'system.drives.global_trim' $trimLabelGlobal) -ForegroundColor $trimColorGlobal
        Write-Host (Get-AegisString 'system.drives.log_file' $logFileName) -ForegroundColor Gray
        Write-Host ""

        $fmt = "{0,-3} | {1,-12} | {2,-8} | {3,-10} | {4,-10} | {5,-10} | {6,-8} | {7}"
        Write-Host ("   " + ($fmt -f (Get-AegisString 'system.drives.col_ltr'), (Get-AegisString 'system.drives.col_label'), (Get-AegisString 'system.drives.col_type'), (Get-AegisString 'system.drives.col_total'), (Get-AegisString 'system.drives.col_free'), (Get-AegisString 'system.drives.col_integrity'), (Get-AegisString 'system.drives.col_trim'), (Get-AegisString 'system.drives.col_bitlocker'))) -ForegroundColor DarkGray
        Write-Host ("-" * 105) -ForegroundColor DarkGray

        $driveMenuItems = [System.Collections.Generic.List[hashtable]]::new()
        for ($i = 0; $i -lt $driveList.Count; $i++) {
            $d = $driveList[$i]
            $rowColor = "White"
            if ($d.IsDirty) { $rowColor = "Red" }
            elseif ($d.IsLocked) { $rowColor = "Magenta" }
            elseif ($d.Type -eq 'SSD') { $rowColor = "Cyan" }
            elseif ($d.Type -eq 'Virtual') { $rowColor = "Green" }
            elseif ($d.Type -eq 'Tiered') { $rowColor = "Yellow" }

            $rowText = $fmt -f $d.Letter, $d.Label.Substring(0, [math]::Min($d.Label.Length, 12)), $d.Type, $d.Total, $d.Free, $d.Integrity, $d.Trim, $d.BLStatus
            $driveMenuItems.Add(@{ Value = "DRV:$i"; Label = $rowText; Color = $rowColor })
        }
        $driveMenuItems.Add(@{ Type = 'Blank' })
        $driveMenuItems.Add(@{ Value = 'ALL_OPT'; Label = (Get-AegisString 'system.drives.opt_all_optimize'); Color = 'Green' })
        $driveMenuItems.Add(@{ Value = 'ALL_ANA'; Label = (Get-AegisString 'system.drives.opt_all_analyze'); Color = 'Yellow' })

        $choice = [string](Show-AegisConsoleMenu -Items $driveMenuItems.ToArray() -AllowBack -BackValue 'BACK')

        $targets = @()
        $analyzeOnly = $false

        if ($choice -eq 'BACK') { return }
        elseif ($choice -eq 'ALL_OPT') { $targets = $driveList }
        elseif ($choice -eq 'ALL_ANA') { $analyzeOnly = $true; $targets = $driveList }
        elseif ($choice -match '^DRV:(\d+)$') {
            $index = [int]$Matches[1]
            if ($index -ge 0 -and $index -lt $driveList.Count) {
                $found = $driveList[$index]
                $targets = @($found)
                Write-Host ""
                Write-Host (Get-AegisString 'system.drives.selected_drive' $found.Letter) -ForegroundColor Cyan
                Write-Host ""
                $subItems = @(
                    @{ Value = 'OPT';  Label = (Get-AegisString 'system.drives.sub_optimize'); Color = 'Green' }
                    @{ Value = 'ANA';  Label = (Get-AegisString 'system.drives.sub_analyze'); Color = 'Yellow' }
                )
                $subChoice = [string](Show-AegisConsoleMenu -Items $subItems -AllowBack -BackValue 'BACK')
                if ($subChoice -eq 'ANA') { $analyzeOnly = $true }
                elseif ($subChoice -ne 'OPT') { continue }
            } else { continue }
        } else { continue }

        # --- EJECUCION ---
        foreach ($item in $targets) {
            Write-Dual (Get-AegisString 'system.drives.processing_drive' $item.Letter $item.Type) -Color Yellow
            Write-LogFile (Get-AegisString 'system.drives.log_op_start' $item.Letter $item.Type)
            
            if ($item.IsLocked) { Write-Dual (Get-AegisString 'system.drives.skip_bitlocker') -Color Magenta; continue }
            if ($item.IsDirty) { Write-Dual (Get-AegisString 'system.drives.skip_dirty') -Color Red; continue }

            try {
                $params = @{ DriveLetter = $item.Letter; ErrorAction = "Stop"; Verbose = $true }
                $cmdOutputRaw = $null

                if ($analyzeOnly) {
                    Write-Dual (Get-AegisString 'system.drives.analyzing') -Color Cyan
                    $params.Add("Analyze", $true)
                    
                    # Captura Salida
                    $cmdOutputRaw = Optimize-Volume @params 4>&1 | Out-String
                    Write-Dual "   ------------------------------------------------" -Color DarkGray
                    Write-Dual (Get-AegisString 'system.drives.analyze_done') -Color Green
                    Write-Dual (Get-AegisString 'system.drives.analyze_detail') -Color Gray
                    Write-Dual "   ------------------------------------------------" -Color DarkGray
                    Write-Dual (Get-AegisString 'system.drives.analyze_ok') -Color Green

                } else {
                    # Logica de Optimizacion
                    if ($item.Type -eq 'SSD') {
                        if (-not $isTrimEnabledGlobal) {
                            Write-Dual (Get-AegisString 'system.drives.warn_trim_disabled') -Color Yellow
                        }
                        Write-Dual (Get-AegisString 'system.drives.run_retrim') -Color Cyan
                        $params.Add("ReTrim", $true)
                    } elseif ($item.Type -eq 'HDD') {
                        Write-Dual (Get-AegisString 'system.drives.run_defrag') -Color Cyan
                        $params.Add("Defrag", $true)
                    } elseif ($item.Type -eq 'Virtual') {
                        Write-Dual (Get-AegisString 'system.drives.run_slab') -Color Cyan
                        $params.Add("SlabConsolidate", $true)
                    } elseif ($item.Type -eq 'Tiered') {
                        Write-Dual (Get-AegisString 'system.drives.run_tier') -Color Cyan
                        $params.Add("TierOptimize", $true)
                    } else {
                        Write-Dual (Get-AegisString 'system.drives.run_normal') -Color Gray
                        $params.Add("Normal", $true)
                    }
                    
                    # EJECUCION Y CAPTURA
                    $cmdOutputRaw = Optimize-Volume @params 4>&1 | Out-String
                    
                    if ($item.Type -eq 'SSD') {
                        # SSDs no suelen dar reporte de fragmentacion tras retrim
                        Write-Dual (Get-AegisString 'system.drives.report_trim_ok') -Color Green
                    } else {
                        Write-Dual (Get-AegisString 'system.drives.report_opt_ok') -Color Green
                    }

                    Write-Dual (Get-AegisString 'system.drives.op_done') -Color Green
                }

                if (-not [string]::IsNullOrWhiteSpace($cmdOutputRaw)) {
                    Write-LogFile (Get-AegisString 'system.drives.log_tech_details')
                    Write-LogFile "-----------------------------"
                    Write-LogFile $cmdOutputRaw
                    Write-LogFile "-----------------------------"
                }

            } catch {
                $errMsg = $_.Exception.Message
                if ($errMsg -match "not supported|no.*compatible|no.*admit|no.*soportad") {
                    Write-Dual (Get-AegisString 'system.drives.warn_unsupported') -Color Yellow
                } else {
                    Write-Dual "   [ERROR] $errMsg" -Color Red
                }
            }
        }
        
        Read-Host (Get-AegisString 'common.press_enter_continue')
    }
}

# ===================================================================
# MODULO DE DIAGNOSTICO DE ENERGIA
# ===================================================================

function Generate-SystemReport {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    # --- 1. CONFIGURACION DEL FORMULARIO ---
    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisString 'system.power.form_title'
    $form.Size = New-Object System.Drawing.Size(800, 550)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $form.ForeColor = [System.Drawing.Color]::White

    # --- 2. ENCABEZADO ---
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = Get-AegisString 'system.power.header_title'
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Location = New-Object System.Drawing.Point(20, 20)
    $lblTitle.AutoSize = $true
    $lblTitle.ForeColor = [System.Drawing.Color]::Cyan
    $form.Controls.Add($lblTitle)

    $lblSub = New-Object System.Windows.Forms.Label
    $lblSub.Text = Get-AegisString 'system.power.header_sub'
    $lblSub.Location = New-Object System.Drawing.Point(25, 55)
    $lblSub.AutoSize = $true
    $lblSub.ForeColor = [System.Drawing.Color]::Silver
    $form.Controls.Add($lblSub)

    # --- 3. CONTENEDOR DE OPCIONES ---
    $grpOptions = New-Object System.Windows.Forms.GroupBox
    $grpOptions.Text = Get-AegisString 'system.power.grp_title'
    $grpOptions.Location = New-Object System.Drawing.Point(20, 90)
    $grpOptions.Size = New-Object System.Drawing.Size(740, 280)
    $grpOptions.ForeColor = [System.Drawing.Color]::LightGray
    $form.Controls.Add($grpOptions)

    # -- OPCION A: ENERGY REPORT --
    $btnEnergy = New-Object System.Windows.Forms.Button
    $btnEnergy.Text = Get-AegisString 'system.power.btn_energy'
    $btnEnergy.Location = New-Object System.Drawing.Point(30, 40)
    $btnEnergy.Size = New-Object System.Drawing.Size(250, 50)
    $btnEnergy.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnEnergy.ForeColor = [System.Drawing.Color]::White
    $btnEnergy.FlatStyle = "Flat"
    $btnEnergy.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $grpOptions.Controls.Add($btnEnergy)

    $lblEnergy = New-Object System.Windows.Forms.Label
    $lblEnergy.Text = Get-AegisString 'system.power.lbl_energy'
    $lblEnergy.Location = New-Object System.Drawing.Point(300, 45)
    $lblEnergy.Size = New-Object System.Drawing.Size(400, 40)
    $grpOptions.Controls.Add($lblEnergy)

    # Selector de Duracion
    $lblDur = New-Object System.Windows.Forms.Label
    $lblDur.Text = Get-AegisString 'system.power.lbl_duration'
    $lblDur.Location = New-Object System.Drawing.Point(30, 100)
    $lblDur.AutoSize = $true
    $grpOptions.Controls.Add($lblDur)

    $numDuration = New-Object System.Windows.Forms.NumericUpDown
    $numDuration.Location = New-Object System.Drawing.Point(120, 98)
    $numDuration.Width = 60
    $numDuration.Minimum = 5
    $numDuration.Maximum = 300
    $numDuration.Value = 60
    $numDuration.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $numDuration.ForeColor = [System.Drawing.Color]::White
    $grpOptions.Controls.Add($numDuration)

    # -- OPCION B: BATTERY REPORT --
    $btnBattery = New-Object System.Windows.Forms.Button
    $btnBattery.Text = Get-AegisString 'system.power.btn_battery'
    $btnBattery.Location = New-Object System.Drawing.Point(30, 150)
    $btnBattery.Size = New-Object System.Drawing.Size(250, 50)
    $btnBattery.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnBattery.ForeColor = [System.Drawing.Color]::LightGreen
    $btnBattery.FlatStyle = "Flat"
    $btnBattery.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $grpOptions.Controls.Add($btnBattery)

    $lblBattery = New-Object System.Windows.Forms.Label
    $lblBattery.Text = Get-AegisString 'system.power.lbl_battery'
    $lblBattery.Location = New-Object System.Drawing.Point(300, 155)
    $lblBattery.Size = New-Object System.Drawing.Size(400, 40)
    $grpOptions.Controls.Add($lblBattery)

    # -- OPCION C: SLEEP STUDY --
    $btnSleep = New-Object System.Windows.Forms.Button
    $btnSleep.Text = Get-AegisString 'system.power.btn_sleep'
    $btnSleep.Location = New-Object System.Drawing.Point(30, 210)
    $btnSleep.Size = New-Object System.Drawing.Size(250, 50)
    $btnSleep.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnSleep.ForeColor = [System.Drawing.Color]::White
    $btnSleep.FlatStyle = "Flat"
    $btnSleep.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $grpOptions.Controls.Add($btnSleep)

    $lblSleep = New-Object System.Windows.Forms.Label
    $lblSleep.Text = Get-AegisString 'system.power.lbl_sleep'
    $lblSleep.Location = New-Object System.Drawing.Point(300, 215)
    $lblSleep.Size = New-Object System.Drawing.Size(400, 40)
    $grpOptions.Controls.Add($lblSleep)

    # --- 4. BARRA DE ESTADO ---
    $progressBar = New-Object System.Windows.Forms.ProgressBar
    $progressBar.Location = New-Object System.Drawing.Point(20, 390)
    $progressBar.Size = New-Object System.Drawing.Size(740, 14)
    $progressBar.Style = "Continuous"
    $progressBar.Visible = $false
    $form.Controls.Add($progressBar)

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = Get-AegisString 'system.power.status_ready'
    $lblStatus.Location = New-Object System.Drawing.Point(20, 420)
    $lblStatus.AutoSize = $true
    $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
    $form.Controls.Add($lblStatus)

    $btnOpenFolder = New-Object System.Windows.Forms.Button
    $btnOpenFolder.Text = Get-AegisString 'system.power.btn_open_folder'
    $btnOpenFolder.Location = New-Object System.Drawing.Point(560, 450)
    $btnOpenFolder.Size = New-Object System.Drawing.Size(200, 40)
    $btnOpenFolder.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 50)
    $btnOpenFolder.ForeColor = [System.Drawing.Color]::White
    $btnOpenFolder.FlatStyle = "Flat"
    $form.Controls.Add($btnOpenFolder)

    $btnCancelAnalysis = New-Object System.Windows.Forms.Button
    $btnCancelAnalysis.Text = Get-AegisString 'system.power.btn_cancel'
    $btnCancelAnalysis.Location = New-Object System.Drawing.Point(340, 450)
    $btnCancelAnalysis.Size = New-Object System.Drawing.Size(200, 40)
    $btnCancelAnalysis.BackColor = [System.Drawing.Color]::Maroon
    $btnCancelAnalysis.ForeColor = [System.Drawing.Color]::White
    $btnCancelAnalysis.FlatStyle = 'Flat'
    $btnCancelAnalysis.Enabled = $false
    $form.Controls.Add($btnCancelAnalysis)

    # --- VARIABLES DE ESTADO Y SINCRONIZACION ---
    $powerState = [PSCustomObject]@{
        ActiveProcess = $null
        ActiveReportPath = ""
        StartTime = $null
        TargetDuration = 0
    }

    # --- 5. EL MONITOR ASINCRONO (TIMER DE CUENTA REGRESIVA) ---
    $monitorTimer = New-Object System.Windows.Forms.Timer
    $monitorTimer.Interval = 1000 # Actualizar cada segundo

    $monitorTimer.Add_Tick({
        if ($null -eq $powerState.ActiveProcess) {
            $monitorTimer.Stop()
            return
        }

        # Calcular tiempo
        if ($powerState.StartTime) {
            $elapsed = (Get-Date) - $powerState.StartTime
            $secondsElapsed = [int]$elapsed.TotalSeconds
            
            # Calculo inverso: Cuantos segundos faltan
            $secondsRemaining = $powerState.TargetDuration - $secondsElapsed
            if ($secondsRemaining -lt 0) { $secondsRemaining = 0 }

            # Actualizar Barra (Se llena hacia arriba con limite seguro)
            $progressBar.Value = [Math]::Min($secondsElapsed, $progressBar.Maximum)

            # Actualizar Texto (Cuenta Regresiva)
            $lblStatus.Text = Get-AegisString 'system.power.status_remaining' $secondsRemaining
        }

        # Verificar si el proceso sigue vivo
        $powerState.ActiveProcess.Refresh()
        if (-not $powerState.ActiveProcess.HasExited) {
            return
        }

        # --- EL PROCESO TERMINO ---
        $monitorTimer.Stop()
        $progressBar.Value = $progressBar.Maximum # Llenar barra al 100%
        $form.Refresh()
        $form.Cursor = [System.Windows.Forms.Cursors]::Default
        
        # Reactivar botones
        $btnEnergy.Enabled = $true; $btnBattery.Enabled = $true; $btnSleep.Enabled = $true
        $btnCancelAnalysis.Enabled = $false

        $exitCode = $powerState.ActiveProcess.ExitCode
        try { $powerState.ActiveProcess.Dispose() } catch { }
        $powerState.ActiveProcess = $null

        # Analizar resultados
        if ($exitCode -eq 0 -and (Test-Path -LiteralPath $powerState.ActiveReportPath)) {
            $lblStatus.Text = Get-AegisString 'system.power.status_success'
            $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
            
            if ([System.Windows.Forms.MessageBox]::Show((Get-AegisString 'system.power.msg_open_report'), (Get-AegisString 'common.completed'), 'YesNo', 'Information') -eq 'Yes') {
                Start-Process -FilePath $powerState.ActiveReportPath
            }
        } else {
            $lblStatus.Text = Get-AegisString 'system.power.status_failed'
            $lblStatus.ForeColor = [System.Drawing.Color]::Salmon
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'system.power.msg_cmd_failed' $exitCode), (Get-AegisString 'common.error'), 0, 16) | Out-Null
        }
        $progressBar.Visible = $false
        $progressBar.Value = 0
    })

    # --- LOGICA DE INICIO ---
    $StartAnalysis = {
        param($Type)
        
        # Preparar Directorios
        $parentDir = Split-Path -Parent $PSScriptRoot
        $diagDir = Join-Path -Path $parentDir -ChildPath "Diagnosticos"
        if (-not (Test-Path $diagDir)) { New-Item -Path $diagDir -ItemType Directory | Out-Null }
        
        $date = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
        $cmdArgs = ""
        $duration = 0
        
        switch ($Type) {
            'Energy' {
                $duration = [int]$numDuration.Value
                $lblStatus.Text = Get-AegisString 'system.power.status_start_energy' $duration
                $powerState.ActiveReportPath = Join-Path $diagDir "Energy_Report_$date.html"
                $cmdArgs = "/energy /output `"$($powerState.ActiveReportPath)`" /duration $duration"
            }
            'Battery' {
                $duration = 5 # Estimado visual
                $lblStatus.Text = Get-AegisString 'system.power.status_start_battery'
                $powerState.ActiveReportPath = Join-Path $diagDir "Battery_Report_$date.html"
                $cmdArgs = "/batteryreport /output `"$($powerState.ActiveReportPath)`""
            }
            'Sleep' {
                $duration = 5 # Estimado visual
                $lblStatus.Text = Get-AegisString 'system.power.status_start_sleep'
                $powerState.ActiveReportPath = Join-Path $diagDir "Sleep_Study_$date.html"
                $cmdArgs = "/sleepstudy /output `"$($powerState.ActiveReportPath)`""
            }
        }

        # Configurar UI
        $btnEnergy.Enabled = $false; $btnBattery.Enabled = $false; $btnSleep.Enabled = $false
        $btnCancelAnalysis.Enabled = $true
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
        
        # Configurar Barra
        $progressBar.Style = "Continuous"
        $progressBar.Minimum = 0
        $progressBar.Maximum = [Math]::Max(1, $duration)
        $progressBar.Value = 0
        $progressBar.Visible = $true
        
        # Guardar duración objetivo para la cuenta regresiva
        $powerState.TargetDuration = $duration
        
        # Iniciar
        try {
            $powerState.StartTime = Get-Date
            $powerState.ActiveProcess = Start-Process "powercfg.exe" -ArgumentList $cmdArgs -WindowStyle Hidden -PassThru
            # Forzar lectura del Handle nativo para asegurar que ExitCode sea accesible en PowerShell 5.1
            [void]$powerState.ActiveProcess.Handle
            $monitorTimer.Start()
        } catch {
            $lblStatus.Text = Get-AegisString 'system.power.status_start_err' $_
            $lblStatus.ForeColor = [System.Drawing.Color]::Red
            $progressBar.Visible = $false
            $progressBar.Value = 0
            $form.Cursor = [System.Windows.Forms.Cursors]::Default
            $btnEnergy.Enabled = $true; $btnBattery.Enabled = $true; $btnSleep.Enabled = $true
            $btnCancelAnalysis.Enabled = $false
        }
    }

    # --- EVENTOS ---
    $btnEnergy.Add_Click({ & $StartAnalysis -Type 'Energy' })
    $btnBattery.Add_Click({ & $StartAnalysis -Type 'Battery' })
    $btnSleep.Add_Click({ & $StartAnalysis -Type 'Sleep' })
    $btnCancelAnalysis.Add_Click({
        $monitorTimer.Stop()
        if ($powerState.ActiveProcess -and -not $powerState.ActiveProcess.HasExited) {
            try {
                Stop-Process -Id $powerState.ActiveProcess.Id -Force -ErrorAction Stop
                $lblStatus.Text = Get-AegisString 'system.power.status_cancelled'
                $lblStatus.ForeColor = [System.Drawing.Color]::Orange
            } catch {
                $lblStatus.Text = Get-AegisString 'system.power.status_cancel_err' $_.Exception.Message
            } finally {
                try { $powerState.ActiveProcess.Dispose() } catch { }
                $powerState.ActiveProcess = $null
                $progressBar.Visible = $false
                $progressBar.Value = 0
                $form.Cursor = [System.Windows.Forms.Cursors]::Default
                $btnEnergy.Enabled = $true; $btnBattery.Enabled = $true; $btnSleep.Enabled = $true
                $btnCancelAnalysis.Enabled = $false
            }
        } else {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            $form.Cursor = [System.Windows.Forms.Cursors]::Default
            $btnEnergy.Enabled = $true; $btnBattery.Enabled = $true; $btnSleep.Enabled = $true
            $btnCancelAnalysis.Enabled = $false
        }
    })
    
    $btnOpenFolder.Add_Click({
        $parentDir = Split-Path -Parent $PSScriptRoot
        $diagDir = Join-Path -Path $parentDir -ChildPath "Diagnosticos"
        if (-not (Test-Path -LiteralPath $diagDir)) {
            try { New-Item -Path $diagDir -ItemType Directory -Force -ErrorAction Stop | Out-Null } catch { }
        }
        if (Test-Path -LiteralPath $diagDir) {
            Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$diagDir`""
        }
    })

    # Limpieza al cerrar
    $form.Add_FormClosing({
        $monitorTimer.Stop()
        if ($null -ne $powerState.ActiveProcess -and -not $powerState.ActiveProcess.HasExited) {
            try { Stop-Process -Id $powerState.ActiveProcess.Id -Force -ErrorAction Stop }
            catch { Write-Log -LogLevel WARN -Message "POWERCFG: No se pudo detener el proceso al cerrar: $($_.Exception.Message)" }
        }
        if ($null -ne $powerState.ActiveProcess) {
            try { $powerState.ActiveProcess.Dispose() } catch { }
            $powerState.ActiveProcess = $null
        }
    })

    try {
        Set-AegisWindowTheme -Form $form
        $form.ShowDialog() | Out-Null
    } finally {
        if ($monitorTimer) { $monitorTimer.Dispose() }
        if ($form) { $form.Dispose() }
    }
}

# ===================================================================
# MODULO DE RECONSTRUCCION DEL INDICE DE BUSQUEDA
# ===================================================================

function Rebuild-SearchIndex {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log -LogLevel INFO -Message "MANTENIMIENTO: Usuario inicio la reconstruccion del indice de busqueda."
    Write-Host (Get-AegisString 'system.search.starting') -ForegroundColor Cyan
    Write-Warning (Get-AegisString 'system.search.warn1')
    Write-Warning (Get-AegisString 'system.search.warn2')

    if (-not ($PSCmdlet.ShouldProcess((Get-AegisString 'system.search.should_target1'), (Get-AegisString 'system.search.should_action1')))) { 
        return 
    }

    $service = $null
    $originalStartType = $null
    $originalWasRunning = $false
    $setupFlagOriginal = $null
    $completed = $false
    $searchDbPath = $null
    $indexBackupPath = $null
    $journal = $null

    try {
        # 1. Detener el servicio Windows Search
        Write-Host (Get-AegisString 'system.search.stopping') -ForegroundColor Gray
        $service = Get-Service -Name "WSearch" -ErrorAction Stop
        $originalStartType = [string]$service.StartType
        $originalWasRunning = ($service.Status -eq 'Running')
        
        if ($originalWasRunning) {
            Stop-Service -Name "WSearch" -Force -ErrorAction Stop
        }

        # 2. Localizar la ruta real de la base de datos (No asumir ProgramData)
        Write-Host (Get-AegisString 'system.search.locating') -ForegroundColor Gray
        $regPath = "HKLM:\SOFTWARE\Microsoft\Windows Search"
        $regValues = Get-ItemProperty -Path $regPath -ErrorAction Stop
        $dataDir = $regValues.DataDirectory
        $setupFlagOriginal = $regValues.SetupCompletedSuccessfully

        if ([string]::IsNullOrWhiteSpace($dataDir)) {
            # Fallback seguro si el registro falla
            $dataDir = "$env:ProgramData\Microsoft\Search\Data"
        }

        $dataDir = [Environment]::ExpandEnvironmentVariables([string]$dataDir)
        $dataDirFull = [System.IO.Path]::GetFullPath($dataDir).TrimEnd('\')
        $dataRoot = [System.IO.Path]::GetPathRoot($dataDirFull).TrimEnd('\')
        if ([string]::IsNullOrWhiteSpace($dataDirFull) -or $dataDirFull.Equals($dataRoot, [StringComparison]::OrdinalIgnoreCase)) {
            throw (Get-AegisString 'system.search.err_unsafe_datadir' $dataDirFull)
        }

        $searchDbPath = [System.IO.Path]::GetFullPath((Join-Path $dataDirFull "Applications\Windows")).TrimEnd('\')
        if (-not $searchDbPath.StartsWith($dataDirFull + '\', [StringComparison]::OrdinalIgnoreCase) -or
            -not $searchDbPath.EndsWith('\Applications\Windows', [StringComparison]::OrdinalIgnoreCase)) {
            throw (Get-AegisString 'system.search.err_invalid_dbpath' $searchDbPath)
        }
        if (-not $PSCmdlet.ShouldProcess($searchDbPath, (Get-AegisString 'system.search.should_action2'))) { return }
        $indexBackupRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'Backup\SearchIndex'
        if (-not (Test-Path -LiteralPath $indexBackupRoot)) { New-Item -Path $indexBackupRoot -ItemType Directory -Force -ErrorAction Stop | Out-Null }
        $indexBackupPath = Join-Path $indexBackupRoot ("Windows_" + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'))
        $journal = New-AegisOperationJournal -Module 'Sistema' -Action 'RebuildSearchIndex' -Targets @($searchDbPath) -Metadata @{ BackupPath=$indexBackupPath }

        # Helper para mover directorios incluso entre volumenes distintos
        $MoveDirSafe = {
            param([string]$Src, [string]$Dst)
            $srcRoot = [System.IO.Path]::GetPathRoot($Src)
            $dstRoot = [System.IO.Path]::GetPathRoot($Dst)
            if ($srcRoot -and $dstRoot -and $srcRoot.Equals($dstRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
                Move-Item -LiteralPath $Src -Destination $Dst -Force -ErrorAction Stop
            } else {
                Copy-Item -LiteralPath $Src -Destination $Dst -Recurse -Force -ErrorAction Stop
                if (-not (Test-Path -LiteralPath $Dst -PathType Container)) {
                    throw (Get-AegisString 'system.search.err_cross_vol_copy' $Dst)
                }
                Remove-Item -LiteralPath $Src -Recurse -Force -ErrorAction Stop
            }
        }

        # 3. Mover la base anterior a un respaldo recuperable (con soporte entre volumenes).
        if (Test-Path -LiteralPath $searchDbPath -PathType Container) {
            Write-Host (Get-AegisString 'system.search.backing_up' $indexBackupPath) -ForegroundColor Yellow
            try {
                & $MoveDirSafe -Src $searchDbPath -Dst $indexBackupPath
            } catch {
                Write-Host (Get-AegisString 'system.search.retrying') -ForegroundColor DarkGray
                Start-Sleep -Seconds 2
                & $MoveDirSafe -Src $searchDbPath -Dst $indexBackupPath
            }
            Write-Log -LogLevel ACTION -Message "MANTENIMIENTO: Base de busqueda respaldada antes de reconstruir."
        } else {
            Write-Host (Get-AegisString 'system.search.no_prev_db') -ForegroundColor Gray
        }

        # 4. Truco Pro: Resetear bandera de configuracion
        # Esto obliga a Windows a verificar las ubicaciones de indexado al arrancar
        Set-ItemProperty -Path $regPath -Name "SetupCompletedSuccessfully" -Value 0 -Type DWord -Force -ErrorAction Stop

        # 5. Reiniciar el servicio (CON VALIDACION DE ESTADO)
        Write-Host (Get-AegisString 'system.search.restarting') -ForegroundColor Gray
        
        if ($originalStartType -eq 'Disabled') {
            Write-Warning (Get-AegisString 'system.search.warn_reenable')
            Set-Service -Name "WSearch" -StartupType Manual -ErrorAction Stop
            Write-Log -LogLevel WARN -Message "MANTENIMIENTO: Se reactivo WSearch (estaba Disabled -> Manual) para reconstruccion."
        }
        
        Start-Service -Name "WSearch" -ErrorAction Stop
        $completed = $true
        Complete-AegisOperationJournal -Journal $journal -Status Completed -Results @("Backup anterior: $indexBackupPath") | Out-Null

        Write-Host (Get-AegisString 'system.search.ok_rebuilt') -ForegroundColor Green
        Write-Host (Get-AegisString 'system.search.ok_hint') -ForegroundColor Cyan

    } catch {
        if ($journal) { Complete-AegisOperationJournal -Journal $journal -Status Failed -Results @($_.Exception.Message) | Out-Null }
        Write-Error (Get-AegisString 'system.search.err_critical' $_.Exception.Message)
        Write-Log -LogLevel ERROR -Message "MANTENIMIENTO: Fallo reconstruccion de indice. Error: $($_.Exception.Message)"
        
    } finally {
        # En caso de fallo, restaurar primero bandera y base de datos mientras WSearch sigue detenido
        if (-not $completed) {
            try {
                $curSvc = Get-Service -Name "WSearch" -ErrorAction SilentlyContinue
                if ($curSvc -and $curSvc.Status -eq 'Running') {
                    Stop-Service -Name "WSearch" -Force -ErrorAction SilentlyContinue
                    Start-Sleep -Milliseconds 500
                }
            } catch { }

            if ($null -ne $setupFlagOriginal) {
                Set-ItemProperty -Path $regPath -Name "SetupCompletedSuccessfully" -Value $setupFlagOriginal -Type DWord -Force -ErrorAction SilentlyContinue
            }
            if ($indexBackupPath -and (Test-Path -LiteralPath $indexBackupPath -PathType Container)) {
                try {
                    if ($searchDbPath -and (Test-Path -LiteralPath $searchDbPath)) {
                        Remove-Item -LiteralPath $searchDbPath -Recurse -Force -ErrorAction Stop
                    }
                    $srcRoot = [System.IO.Path]::GetPathRoot($indexBackupPath)
                    $dstRoot = [System.IO.Path]::GetPathRoot($searchDbPath)
                    if ($srcRoot -and $dstRoot -and $srcRoot.Equals($dstRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
                        Move-Item -LiteralPath $indexBackupPath -Destination $searchDbPath -Force -ErrorAction Stop
                    } else {
                        Copy-Item -LiteralPath $indexBackupPath -Destination $searchDbPath -Recurse -Force -ErrorAction Stop
                        Remove-Item -LiteralPath $indexBackupPath -Recurse -Force -ErrorAction SilentlyContinue
                    }
                    Write-Log -LogLevel ACTION -Message 'WSEARCH: La base anterior fue restaurada tras el fallo.'
                } catch {
                    Write-Log -LogLevel ERROR -Message "WSEARCH: No se pudo restaurar la base anterior: $($_.Exception.Message)"
                }
            }

            if ($service) {
                try {
                    $restoreType = switch ($originalStartType) {
                        'Automatic' { 'Automatic' }
                        'Manual' { 'Manual' }
                        'Disabled' { 'Disabled' }
                        default { 'Manual' }
                    }
                    Set-Service -Name "WSearch" -StartupType $restoreType -ErrorAction Stop
                    if ($originalWasRunning) { Start-Service -Name "WSearch" -ErrorAction Stop }
                } catch {
                    Write-Warning (Get-AegisString 'system.search.warn_restore_svc' $_.Exception.Message)
                    Write-Log -LogLevel ERROR -Message "WSEARCH: Fallo restaurando estado original: $($_.Exception.Message)"
                }
            }
        }
    }
    
    Read-Host (Get-AegisString 'common.press_enter_continue')
}
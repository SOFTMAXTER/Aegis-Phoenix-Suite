# =================================================================
#  Modulo-Respaldos
#
#  CONTENIDO   : Show-UserDataBackupMenu
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                      : registro de eventos en el log de la suite
#    - Invoke-AegisNativeProcess      : ejecucion controlada de procesos nativos (robocopy, etc.)
#    - Select-PathDialog              : selector grafico de carpetas/archivos
#    - New-AegisOperationJournal      : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal : cierra y guarda la bitacora de una operacion
#
#  CARGA       : . "$PSScriptRoot\Modulo-Respaldos.ps1"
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

function Get-AegisBackupFilesSafe {
    param(
        [Parameter(Mandatory=$true)][string]$RootPath,
        [string[]]$ExcludedDirNames = @(),
        [string[]]$ExcludedFullPaths = @()
    )

    $results = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    $queue = [System.Collections.Generic.Queue[string]]::new()
    $queue.Enqueue($RootPath)
    $excludedNamesLower = @($ExcludedDirNames | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object { $_.ToLowerInvariant() })
    $excludedPathsNorm = @($ExcludedFullPaths | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object { $_.TrimEnd('\').ToLowerInvariant() })

    while ($queue.Count -gt 0) {
        $currentDir = $queue.Dequeue()
        try {
            $entries = @(Get-ChildItem -LiteralPath $currentDir -Force -ErrorAction Stop)
        } catch {
            Write-Log -LogLevel WARN -Message "BACKUP: No se pudo enumerar '$currentDir': $($_.Exception.Message)"
            continue
        }
        foreach ($entry in $entries) {
            if ($entry.PSIsContainer) {
                if (($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                if ($excludedNamesLower -contains $entry.Name.ToLowerInvariant()) { continue }
                $fullNorm = $entry.FullName.TrimEnd('\').ToLowerInvariant()
                if ($excludedPathsNorm -contains $fullNorm) { continue }
                if ($entry.FullName -match '(?i)\\AppData\\Local\\Temp($|\\)' -and ($excludedNamesLower -contains 'appdata\local\temp')) { continue }
                $queue.Enqueue($entry.FullName)
            } else {
                $results.Add($entry)
            }
        }
    }
    return $results.ToArray()
}

function Format-AegisRobocopyPath {
    param([Parameter(Mandatory=$true)][string]$Path)
    if ($Path -match '^[A-Za-z]:\\$') { return $Path }
    return $Path.TrimEnd('\')
}


function Test-AegisRobocopyVerificationExitCode {
    param(
        [Parameter(Mandatory=$true)][int]$ExitCode,
        [Parameter(Mandatory=$true)][ValidateSet('Copy','Mirror','Move')][string]$Mode
    )
    # Robocopy usa un bitmask: 1=copias pendientes, 2=extras, 4=diferencias,
    # 8=errores de copia y 16=error fatal. En copia incremental los extras del
    # destino son validos; en espejo cualquier diferencia invalida la revision.
    if (($ExitCode -band 24) -ne 0) { return $false }
    if (($ExitCode -band 5) -ne 0) { return $false }
    if ($Mode -eq 'Mirror' -and ($ExitCode -band 2) -ne 0) { return $false }
    return $true
}


function Get-AegisBackupDestinationFile {
    param($SourceFile, [string[]]$SourcePaths, [string]$DestinationPath, [string]$BackupType)
    if ($BackupType -eq 'Files') { return (Join-Path $DestinationPath $SourceFile.Name) }

    $baseSourceFolder = $SourcePaths | Where-Object {
        $candidate = (Get-Item -LiteralPath $_ -ErrorAction Stop).FullName.TrimEnd('\')
        $SourceFile.FullName.Equals($candidate, [StringComparison]::OrdinalIgnoreCase) -or
        $SourceFile.FullName.StartsWith($candidate + '\', [StringComparison]::OrdinalIgnoreCase)
    } | Sort-Object Length -Descending | Select-Object -First 1
    if (-not $baseSourceFolder) { throw (Get-AegisString 'backups.err_resolve_source' $SourceFile.FullName) }
    $baseSourceFolder = (Get-Item -LiteralPath $baseSourceFolder -ErrorAction Stop).FullName.TrimEnd('\')
    $relativePath = $SourceFile.FullName.Substring($baseSourceFolder.Length).TrimStart('\')
    return (Join-Path (Join-Path $DestinationPath (Split-Path $baseSourceFolder -Leaf)) $relativePath)
}


function Remove-AegisVerifiedMoveSources {
    [CmdletBinding(SupportsShouldProcess=$true, ConfirmImpact='High')]
    param(
        [Parameter(Mandatory=$true)][string[]]$SourcePaths,
        [Parameter(Mandatory=$true)][string]$DestinationPath,
        [Parameter(Mandatory=$true)][ValidateSet('Files','Folders')][string]$BackupType,
        [Parameter(Mandatory=$true)][ValidateSet('Fast','Deep')][string]$VerificationType
    )

    $sourceFiles = if ($BackupType -eq 'Files') {
        @($SourcePaths | ForEach-Object { Get-Item -LiteralPath $_ -ErrorAction Stop })
    } else {
        @($SourcePaths | ForEach-Object { Get-AegisBackupFilesSafe -RootPath $_ })
    }
    $validated = [System.Collections.Generic.List[object]]::new()
    foreach ($sourceFile in $sourceFiles) {
        $destinationFile = Get-AegisBackupDestinationFile -SourceFile $sourceFile -SourcePaths $SourcePaths -DestinationPath $DestinationPath -BackupType $BackupType
        $destinationItem = Get-Item -LiteralPath $destinationFile -ErrorAction Stop
        if ($destinationItem.Length -ne $sourceFile.Length) {
            throw (Get-AegisString 'backups.err_size_mismatch' $sourceFile.FullName)
        }
        if ($VerificationType -eq 'Deep') {
            $sourceHash = (Get-FileHash -LiteralPath $sourceFile.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
            $destinationHash = (Get-FileHash -LiteralPath $destinationFile -Algorithm SHA256 -ErrorAction Stop).Hash
            if ($sourceHash -ne $destinationHash) { throw (Get-AegisString 'backups.err_hash_mismatch' $sourceFile.FullName) }
        } elseif ([math]::Abs(($sourceFile.LastWriteTimeUtc - $destinationItem.LastWriteTimeUtc).TotalSeconds) -gt 2) {
            throw (Get-AegisString 'backups.err_mtime_mismatch' $sourceFile.FullName)
        }
        $validated.Add([PSCustomObject]@{ Source=$sourceFile.FullName; Destination=$destinationFile })
    }

    foreach ($entry in $validated) {
        if ($PSCmdlet.ShouldProcess($entry.Source, (Get-AegisString 'backups.should_remove_verified'))) {
            Remove-Item -LiteralPath $entry.Source -Force -ErrorAction Stop
        }
    }
    if ($BackupType -eq 'Folders') {
        foreach ($sourceFolder in $SourcePaths) {
            $directories = @(Get-ChildItem -LiteralPath $sourceFolder -Directory -Force -Recurse -ErrorAction SilentlyContinue |
                Where-Object { ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0 } |
                Sort-Object { $_.FullName.Length } -Descending)
            foreach ($directory in $directories) {
                if (-not (Get-ChildItem -LiteralPath $directory.FullName -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                    Remove-Item -LiteralPath $directory.FullName -Force -ErrorAction SilentlyContinue
                }
            }
            if (-not (Get-ChildItem -LiteralPath $sourceFolder -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                Remove-Item -LiteralPath $sourceFolder -Force -ErrorAction Stop
            }
        }
    }
    return @($validated)
}


function Invoke-BackupRobocopyVerification {
    [CmdletBinding()]
    param($logFile, $baseRoboCopyArgs, $backupType, $sourcePaths, $destinationPath, $Mode, [string[]]$ExcludeDirs = @())

    Write-Host (Get-AegisString 'backups.verify_fast_start') -ForegroundColor Yellow
    $verifyBaseArgs = @($baseRoboCopyArgs) + @('/L')
    $logArg = "/LOG+:$logFile"
    $destClean = Format-AegisRobocopyPath -Path $destinationPath

    $verificationFailed = $false
    if ($backupType -eq 'Files') {
        $filesByDirectory = @($sourcePaths | ForEach-Object { Get-Item -LiteralPath $_ -ErrorAction Stop }) | Group-Object -Property DirectoryName
        foreach ($group in $filesByDirectory) {
            $sourceDir = Format-AegisRobocopyPath -Path $group.Name
            $fileNames = @($group.Group | ForEach-Object { $_.Name })
            Write-Host (Get-AegisString 'backups.verify_batch' $sourceDir) -ForegroundColor Gray
            $currentArgs = @($sourceDir, $destClean) + $fileNames + $verifyBaseArgs + @($logArg)
            $proc = Invoke-AegisNativeProcess -FilePath 'robocopy.exe' -ArgumentList $currentArgs -TimeoutSeconds 43200 -ValidExitCodes @(0,1,2,3,4,5,6,7) -StreamOutput -NoThrow
            if (-not (Test-AegisRobocopyVerificationExitCode -ExitCode $proc.ExitCode -Mode $Mode)) {
                $verificationFailed = $true
                Write-Warning (Get-AegisString 'backups.verify_diff_dir' $sourceDir $proc.ExitCode)
            }
        }
    } else {
        $folderArgs = @($verifyBaseArgs) + $(if ($Mode -eq 'Mirror') { @('/MIR') } else { @('/E') })
        if ($ExcludeDirs.Count -gt 0 -and $Mode -ne 'Move') { $folderArgs += $ExcludeDirs }
        foreach ($sourceFolder in $sourcePaths) {
            $folderName = Split-Path $sourceFolder -Leaf
            $destinationFolder = Format-AegisRobocopyPath -Path (Join-Path $destinationPath $folderName)
            $sourceClean = Format-AegisRobocopyPath -Path $sourceFolder
            Write-Host (Get-AegisString 'backups.verify_folder' $folderName) -ForegroundColor Gray
            $currentArgs = @($sourceClean, $destinationFolder) + $folderArgs + @($logArg)
            $proc = Invoke-AegisNativeProcess -FilePath 'robocopy.exe' -ArgumentList $currentArgs -TimeoutSeconds 43200 -ValidExitCodes @(0,1,2,3,4,5,6,7) -StreamOutput -NoThrow
            if (-not (Test-AegisRobocopyVerificationExitCode -ExitCode $proc.ExitCode -Mode $Mode)) {
                $verificationFailed = $true
                Write-Warning (Get-AegisString 'backups.verify_diff_folder' $folderName $proc.ExitCode)
            }
        }
    }
    if ($verificationFailed) {
        throw "ROBOCOPY_VERIFICATION_FAILURE"
    }
    Write-Host (Get-AegisString 'backups.verify_fast_ok') -ForegroundColor Green
    return $true
}


function Invoke-BackupHashVerification {
    [CmdletBinding()]
    param($sourcePaths, $destinationPath, $backupType, $logFile, [string[]]$ExcludedDirNames = @())
    
    Write-Host (Get-AegisString 'backups.verify_hash_start') -ForegroundColor Yellow
    
    $sourceFiles = @()
    if ($backupType -eq 'Files') {
        $sourceFiles = @($sourcePaths | ForEach-Object { Get-Item -LiteralPath $_ -ErrorAction Stop })
    } else {
        $sourceFiles = @($sourcePaths | ForEach-Object {
            Get-AegisBackupFilesSafe -RootPath $_ -ExcludedDirNames $ExcludedDirNames -ExcludedFullPaths @($destinationPath)
        })
    }

    if ($sourceFiles.Count -eq 0) { Write-Warning (Get-AegisString 'backups.verify_no_files'); return }

    $totalFiles = $sourceFiles.Count
    $checkedFiles = 0; $mismatchedFiles = 0; $missingFiles = 0; $readErrors = 0
    $details = [System.Collections.Generic.List[string]]::new()

    foreach ($sourceFile in $sourceFiles) {
        $checkedFiles++
        if ($checkedFiles % 5 -eq 0) {
            Write-Progress -Activity (Get-AegisString 'backups.hash_progress_activity') -Status (Get-AegisString 'backups.hash_progress_status' $checkedFiles $totalFiles) -PercentComplete (($checkedFiles / $totalFiles) * 100)
        }
        
        $destinationFile = Get-AegisBackupDestinationFile -SourceFile $sourceFile -SourcePaths $sourcePaths -DestinationPath $destinationPath -BackupType $backupType
        
        if (Test-Path -LiteralPath $destinationFile -PathType Leaf) {
            try {
                $h1 = (Get-FileHash -LiteralPath $sourceFile.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
                $h2 = (Get-FileHash -LiteralPath $destinationFile -Algorithm SHA256 -ErrorAction Stop).Hash
                
                if ($h1 -ne $h2) {
                    $mismatchedFiles++
                    Write-Host (Get-AegisString 'backups.hash_mismatch_file' $sourceFile.Name) -ForegroundColor Red
                    $details.Add("DIFF: $($sourceFile.FullName)")
                }
            } catch {
                if ($sourceFile.Name -ne "desktop.ini") {
                    $readErrors++
                    $details.Add("ERROR LEER: $($sourceFile.Name)")
                }
            }
        } else {
            $missingFiles++
            Write-Host (Get-AegisString 'backups.hash_missing_file' $sourceFile.Name) -ForegroundColor Red
            $details.Add("FALTANTE: $destinationFile")
        }
    }
    Write-Progress -Activity (Get-AegisString 'backups.hash_progress_activity') -Completed
    
    $logTxt = "`r`n--- RESUMEN HASH ---`r`nTotal: $totalFiles | Diferentes: $mismatchedFiles | Faltan: $missingFiles | Errores de lectura: $readErrors`r`n"
    if ($details.Count -gt 0) { $logTxt += ($details | Out-String) }
    $logTxt | Out-File -FilePath $logFile -Append -Encoding UTF8
    
    if ($mismatchedFiles -eq 0 -and $missingFiles -eq 0 -and $readErrors -eq 0) { 
        Write-Host (Get-AegisString 'backups.verify_hash_ok') -ForegroundColor Green 
        return $true
    } else { 
        # Lanzamos una excepcion controlada para que el modulo principal sepa que fallo
        throw "HASH_FAILURE" 
    }
}


function Get-AegisKnownUserBackupFolders {
    [CmdletBinding()]
    param()

    $registryPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'

    function Resolve-KnownFolderPath {
        param(
            [Parameter(Mandatory=$true)][string]$RegistryName,
            [Parameter(Mandatory=$true)][string]$SpecialFolder,
            [string]$FallbackName
        )

        try {
            $property = Get-ItemProperty -Path $registryPath -Name $RegistryName -ErrorAction Stop
            $rawPath = [string]$property.$RegistryName
            if (-not [string]::IsNullOrWhiteSpace($rawPath)) {
                return [Environment]::ExpandEnvironmentVariables($rawPath)
            }
        } catch {
            Write-Verbose "No se pudo resolver '$RegistryName' desde el Registro: $($_.Exception.Message)"
        }

        $resolvedPath = [Environment]::GetFolderPath($SpecialFolder)
        if ([string]::IsNullOrWhiteSpace($resolvedPath) -and -not [string]::IsNullOrWhiteSpace($FallbackName)) {
            $resolvedPath = Join-Path ([Environment]::GetFolderPath('UserProfile')) $FallbackName
        }
        return $resolvedPath
    }

    $downloadsPath = Resolve-KnownFolderPath -RegistryName '{374DE290-123F-4565-9164-39C4925E467B}' -SpecialFolder 'UserProfile' -FallbackName 'Downloads'
    if ($downloadsPath -eq [Environment]::GetFolderPath('UserProfile')) {
        $downloadsPath = Join-Path $downloadsPath 'Downloads'
    }

    $folders = @(
        [PSCustomObject]@{ Name=(Get-AegisString 'backups.folder_desktop'); Path=(Resolve-KnownFolderPath -RegistryName 'Desktop' -SpecialFolder 'Desktop'); Exists=$false }
        [PSCustomObject]@{ Name=(Get-AegisString 'backups.folder_documents'); Path=(Resolve-KnownFolderPath -RegistryName 'Personal' -SpecialFolder 'MyDocuments'); Exists=$false }
        [PSCustomObject]@{ Name=(Get-AegisString 'backups.folder_pictures'); Path=(Resolve-KnownFolderPath -RegistryName 'My Pictures' -SpecialFolder 'MyPictures'); Exists=$false }
        [PSCustomObject]@{ Name=(Get-AegisString 'backups.folder_music'); Path=(Resolve-KnownFolderPath -RegistryName 'My Music' -SpecialFolder 'MyMusic'); Exists=$false }
        [PSCustomObject]@{ Name=(Get-AegisString 'backups.folder_videos'); Path=(Resolve-KnownFolderPath -RegistryName 'My Video' -SpecialFolder 'MyVideos'); Exists=$false }
        [PSCustomObject]@{ Name=(Get-AegisString 'backups.folder_downloads'); Path=$downloadsPath; Exists=$false }
    )
    foreach ($folder in $folders) {
        $folder.Exists = -not [string]::IsNullOrWhiteSpace($folder.Path) -and (Test-Path -LiteralPath $folder.Path -PathType Container)
    }
    return $folders
}


function Invoke-UserDataBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateSet('Copy', 'Mirror', 'Move')]
        [string]$Mode,

        [string[]]$CustomSourcePath,

        [string]$DestinationPath,

        [ValidateSet('Prompt', 'None', 'Fast', 'Deep')]
        [string]$VerificationType = 'Prompt',

        [switch]$SkipSameVolumePrompt,

        [switch]$AllowUnknownDestinationSpace,

        [switch]$NoPause
    )

    # 1. Determinamos el origen
    $backupType = 'Folders'
    $sourcePaths = @()
    
    if ($CustomSourcePath) {
        $sourceItems = @($CustomSourcePath | ForEach-Object { Get-Item -LiteralPath $_ -ErrorAction Stop })
        $folderItems = @($sourceItems | Where-Object { $_.PSIsContainer })
        $fileItems = @($sourceItems | Where-Object { -not $_.PSIsContainer })
        if ($folderItems.Count -gt 0 -and $fileItems.Count -gt 0) {
            throw (Get-AegisString 'backups.err_mixed_types')
        }
        if ($folderItems.Count -eq $sourceItems.Count) {
            $backupType = 'Folders'
            $sourcePaths = @($folderItems | Select-Object -ExpandProperty FullName -Unique)
        } else {
            $backupType = 'Files'
            $sourcePaths = @($fileItems | Select-Object -ExpandProperty FullName -Unique)
        }
    } else {
        $backupType = 'Folders'
        $sourcePaths = @(Get-AegisKnownUserBackupFolders | Where-Object Exists | Select-Object -ExpandProperty Path -Unique)
    }

    if ($sourcePaths.Count -eq 0) {
        throw (Get-AegisString 'backups.err_no_valid_sources')
    }
    if ($backupType -eq 'Files' -and $Mode -eq 'Mirror') {
        throw (Get-AegisString 'backups.err_mirror_files')
    }
    
    # 2. Solicitamos destino
    if ([string]::IsNullOrWhiteSpace($DestinationPath)) {
        Write-Host (Get-AegisString 'backups.select_dest_prompt') -ForegroundColor Yellow
        $DestinationPath = Select-PathDialog -DialogType 'Folder' -Title (Get-AegisString 'backups.select_dest_dialog_title')
    }
    
    if ([string]::IsNullOrWhiteSpace($DestinationPath)) {
        Write-Warning (Get-AegisString 'backups.no_dest_cancelled')
        return $null
    }

    $destinationPath = (Get-Item -LiteralPath $DestinationPath -ErrorAction Stop).FullName

    # --- VALIDACIONES ---
    # A) Validar Bucle Infinito
    $destFull = (Get-Item -LiteralPath $destinationPath -ErrorAction Stop).FullName.TrimEnd('\')
    if ($backupType -eq 'Folders') {
        $duplicateFolderNames = @($sourcePaths | ForEach-Object {
            [PSCustomObject]@{ Path=$_; DestinationName=(Split-Path $_ -Leaf) }
        } | Group-Object DestinationName | Where-Object Count -gt 1)
        if ($duplicateFolderNames.Count -gt 0) {
            throw (Get-AegisString 'backups.err_duplicate_folder_names' ($duplicateFolderNames.Name -join ', '))
        }
    }
    foreach ($src in $sourcePaths) {
        if ($backupType -eq 'Folders') {
            $srcFull = (Get-Item -LiteralPath $src -ErrorAction Stop).FullName.TrimEnd('\')
            $destInsideSource = $destFull.Equals($srcFull, [System.StringComparison]::OrdinalIgnoreCase) -or
                $destFull.StartsWith($srcFull + '\', [System.StringComparison]::OrdinalIgnoreCase)
            $sourceInsideDestination = $srcFull.Equals($destFull, [System.StringComparison]::OrdinalIgnoreCase) -or
                $srcFull.StartsWith($destFull + '\', [System.StringComparison]::OrdinalIgnoreCase)
            if ($destInsideSource -or $sourceInsideDestination) {
                throw (Get-AegisString 'backups.err_nested_paths' $srcFull)
            }
        }
    }

    if ($backupType -eq 'Files') {
        $sourceFileItems = @($sourcePaths | ForEach-Object { Get-Item -LiteralPath $_ -ErrorAction Stop })
        $duplicateNames = $sourceFileItems | Group-Object Name | Where-Object Count -gt 1
        if ($duplicateNames) {
            throw (Get-AegisString 'backups.err_duplicate_file_names' ($duplicateNames.Name -join ', '))
        }
        foreach ($sourceFileItem in $sourceFileItems) {
            $targetFileFull = [System.IO.Path]::GetFullPath((Join-Path $destFull $sourceFileItem.Name))
            if ($targetFileFull.Equals($sourceFileItem.FullName, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw (Get-AegisString 'backups.err_same_file_dest' $sourceFileItem.FullName)
            }
        }
    }

    # B) Advertir si ambas rutas estan en el mismo volumen.
    try {
        $destDrive = Split-Path $destinationPath -Qualifier -ErrorAction SilentlyContinue
        $sourceDrives = @($sourcePaths | ForEach-Object { Split-Path $_ -Qualifier -ErrorAction SilentlyContinue } | Where-Object { $_ } | Select-Object -Unique)
        $sameVolumeDrives = @($sourceDrives | Where-Object { $destDrive -and $_ -eq $destDrive })

        if ($sameVolumeDrives.Count -gt 0) {
            Write-Warning (Get-AegisString 'backups.warn_same_volume' ($sameVolumeDrives -join ', '))
            if (-not $SkipSameVolumePrompt) {
                if ($NoPause) { throw (Get-AegisString 'backups.err_same_volume_noninteractive') }
                if (-not (Test-AegisYesResponse (Read-Host (Get-AegisString 'backups.prompt_continue_yn')))) { return $null }
            }
        }
    } catch {
        Write-Warning (Get-AegisString 'backups.warn_compare_volume' $_.Exception.Message)
    }
    
    # 3. Calculo de espacio
    Clear-Host
    Write-Host (Get-AegisString 'backups.calculating_space') -ForegroundColor Yellow
    [long]$sourceTotalSize = 0
    try {
        if ($backupType -eq 'Files') {
            $sourceTotalSize = [long](($sourcePaths | ForEach-Object { Get-Item -LiteralPath $_ -ErrorAction SilentlyContinue } | Measure-Object -Property Length -Sum).Sum)
        } else {
            foreach ($folder in $sourcePaths) {
                $filesInFolder = Get-AegisBackupFilesSafe -RootPath $folder
                $sourceTotalSize += [long](($filesInFolder | Measure-Object -Property Length -Sum).Sum)
            }
        }
    } catch { Write-Warning (Get-AegisString 'backups.warn_approx_size') }
    
    $destDriveLetter = Split-Path $destinationPath -Qualifier -ErrorAction SilentlyContinue
    $driveInfo = if ($destDriveLetter) { Get-Volume | Where-Object { ($_.DriveLetter + ":") -eq $destDriveLetter } | Select-Object -First 1 } else { $null }
    $destinationFreeSpace = if ($driveInfo) { $driveInfo.SizeRemaining } else { $null }
    $destSupportsAcl = ($null -ne $driveInfo -and $driveInfo.FileSystem -in @('NTFS','ReFS'))

    if ($null -eq $destinationFreeSpace) {
        Write-Warning (Get-AegisString 'backups.warn_unknown_free_space')
        if (-not $AllowUnknownDestinationSpace) {
            if ($NoPause) { throw (Get-AegisString 'backups.err_unknown_space_noninteractive') }
            if (-not (Test-AegisYesResponse (Read-Host (Get-AegisString 'backups.prompt_continue_no_space_yn')))) { return $null }
        }
    }

    if ($null -ne $destinationFreeSpace -and $sourceTotalSize -gt $destinationFreeSpace) {
        $neededGB = [math]::Round($sourceTotalSize / 1GB, 2)
        $freeGB = [math]::Round($destinationFreeSpace / 1GB, 2)
        throw (Get-AegisString 'backups.err_insufficient_space' $neededGB $freeGB)
    }

    # 4. Configurar Robocopy (usa DATS+/B solo en NTFS/ReFS; en FAT32/exFAT/SMB usa DAT+/FFT)
    $logDir = Join-Path (Split-Path -Parent $PSScriptRoot) "Logs"
    if (-not (Test-Path -LiteralPath $logDir)) { New-Item -Path $logDir -ItemType Directory | Out-Null }
    $logFile = Join-Path $logDir "Respaldo_Robocopy_$(Get-Date -Format 'yyyy-MM-dd_HH-mm').log"

    $baseRoboCopyArgs = if ($destSupportsAcl) {
        @("/COPY:DATS", "/DCOPY:DAT", "/R:2", "/W:3", "/XJ", "/NP", "/TEE", "/B", "/MT:8")
    } else {
        @("/COPY:DAT", "/DCOPY:DAT", "/FFT", "/R:2", "/W:3", "/XJ", "/NP", "/TEE", "/MT:8")
    }
    $excludedDirNames = @("System Volume Information", "`$RECYCLE.BIN", "AppData\Local\Temp")
    $excludeDirs = @("/XD", (Format-AegisRobocopyPath -Path $destinationPath)) + $excludedDirNames

    # --- ACTUALIZACIoN DE DESCRIPCIoN DE MODO ---
    $modeDescription = switch ($Mode) {
        'Mirror' { Get-AegisString 'backups.mode_desc_mirror' }
        'Move'   { Get-AegisString 'backups.mode_desc_move' }
        default  { Get-AegisString 'backups.mode_desc_copy' }
    }
    
    Write-Host (Get-AegisString 'backups.summary_header') -ForegroundColor Cyan
    Write-Host (Get-AegisString 'backups.summary_mode' $modeDescription)
    Write-Host (Get-AegisString 'backups.summary_dest' $destinationPath)
    Write-Host (Get-AegisString 'backups.summary_sources')
    $sourcePaths | ForEach-Object { Write-Host " - $_" }

	if ($Mode -eq 'Move') {
        Write-Host (Get-AegisString 'backups.warn_move_extreme') -ForegroundColor Red
        Write-Host (Get-AegisString 'backups.warn_move_detail1')
        Write-Host (Get-AegisString 'backups.warn_move_detail2')
    }

    $verificationType = $VerificationType
    if ($verificationType -eq 'Prompt') {
        Write-Host ""
        $startLabel = if ($Mode -eq 'Move') { Get-AegisString 'backups.menu_start_move_required' } else { Get-AegisString 'backups.menu_start_op' }
        $startVal   = if ($Mode -eq 'Move') { 'Fast' } else { 'None' }
        $confirmChoice = [string](Show-AegisConsoleMenu -Items @(
            @{ Value = $startVal; Label = $startLabel; Color = 'Green' }
            @{ Value = 'Fast';    Label = (Get-AegisString 'backups.menu_start_fast'); Color = 'Cyan' }
            @{ Value = 'Deep';    Label = (Get-AegisString 'backups.menu_start_deep'); Color = 'Yellow' }
            @{ Value = 'BACK';    Label = (Get-AegisString 'common.cancel'); Color = 'Red' }
        ) -AllowBack -BackValue 'BACK')

        if ($confirmChoice -notin @('None', 'Fast', 'Deep')) { return $null }
        $verificationType = $confirmChoice
    }
    if ($Mode -eq 'Move' -and $verificationType -eq 'None') {
        $verificationType = 'Fast'
    }

    # 6. Ejecucion
    $logArg = "/LOG+:$logFile"
    $destClean = Format-AegisRobocopyPath -Path $destinationPath
    Write-Log -LogLevel ACTION -Message "BACKUP: Iniciando ($Mode) en $destinationPath"

    $operationSucceeded = $true
    # En modo Move siempre se copia primero. El origen solo se elimina cuando
    # Robocopy termina correctamente y, si se pidio, la verificacion tambien.
    $safeMove = ($Mode -eq 'Move')
    $journal = New-AegisOperationJournal -Module 'Respaldos' -Action $Mode -Targets $sourcePaths -Metadata @{
        Destination = $destinationPath
        Verification = $verificationType
        BackupType = $backupType
    }

    if ($backupType -eq 'Files') {
        $filesByDirectory = @($sourcePaths | ForEach-Object { Get-Item -LiteralPath $_ -ErrorAction Stop }) | Group-Object -Property DirectoryName
        $currentFileArgs = @($baseRoboCopyArgs)

        foreach ($group in $filesByDirectory) {
            $sourceDir = Format-AegisRobocopyPath -Path $group.Name
            $fileNames = @($group.Group | ForEach-Object { $_.Name })
            $currentArgs = @($sourceDir, $destClean) + $fileNames + $currentFileArgs + @($logArg)
            Write-Host (Get-AegisString 'backups.processing_files_from' $sourceDir) -ForegroundColor Gray
            $proc = Invoke-AegisNativeProcess -FilePath 'robocopy.exe' -ArgumentList $currentArgs -TimeoutSeconds 43200 -ValidExitCodes @(0,1,2,3,4,5,6,7) -StreamOutput -NoThrow
            if (-not $proc.Succeeded) {
                $operationSucceeded = $false
                Write-Error (Get-AegisString 'backups.err_robocopy_files' $proc.ExitCode $sourceDir)
            }
        }
    } else {
        $folderArgs = @($baseRoboCopyArgs)
        if ($Mode -eq 'Mirror') {
            $folderArgs += "/MIR"
        } else {
            $folderArgs += "/E"
        }
        # En Move no se excluye ningun elemento: excluir durante la copia y
        # borrar despues el origen completo podria causar perdida de datos.
        if ($Mode -ne 'Move') { $folderArgs += $excludeDirs }

        foreach ($sourceFolder in $sourcePaths) {
            $folderName = Split-Path $sourceFolder -Leaf
            $destinationFolder = Format-AegisRobocopyPath -Path (Join-Path $destinationPath $folderName)
            $sourceClean = Format-AegisRobocopyPath -Path $sourceFolder
            
            Write-Host (Get-AegisString 'backups.processing_folder' $folderName) -ForegroundColor Cyan
            $currentArgs = @($sourceClean, $destinationFolder) + $folderArgs + @($logArg)
            
            $proc = Invoke-AegisNativeProcess -FilePath 'robocopy.exe' -ArgumentList $currentArgs -TimeoutSeconds 43200 -ValidExitCodes @(0,1,2,3,4,5,6,7) -StreamOutput -NoThrow
            
            if (-not $proc.Succeeded) {
                $operationSucceeded = $false
                Write-Host (Get-AegisString 'backups.folder_errors' $proc.ExitCode) -ForegroundColor Red
            } else {
                Write-Host (Get-AegisString 'backups.folder_completed') -ForegroundColor Green
            }
        }
    }

    if (-not $operationSucceeded) {
        Complete-AegisOperationJournal -Journal $journal -Status Failed -Results @('Robocopy reporto codigo >= 8') | Out-Null
        Write-Log -LogLevel ERROR -Message "BACKUP: Robocopy reporto errores; se cancela la verificacion y cualquier borrado de origen."
        Write-Error (Get-AegisString 'backups.err_op_ended_errors')
        Write-Host (Get-AegisString 'backups.log_label' $logFile)
        if (-not $NoPause) { Read-Host (Get-AegisString 'common.press_enter_back') | Out-Null }
        return [PSCustomObject]@{ Status='Failed'; Message=(Get-AegisString 'backups.res_robocopy_failed'); LogFile=$logFile; Destination=$destinationPath }
    }
    
    # 7. Verificaciones
    try {
        switch ($verificationType) {
            'Fast' {
                $verificationModeForCopy = if ($safeMove) { 'Copy' } else { $Mode }
                $verifyExcludes = if ($safeMove) { @() } else { $excludeDirs }
                Invoke-BackupRobocopyVerification -logFile $logFile -baseRoboCopyArgs $baseRoboCopyArgs -backupType $backupType -sourcePaths $sourcePaths -destinationPath $destinationPath -Mode $verificationModeForCopy -ExcludeDirs $verifyExcludes | Out-Null
            }
            'Deep' {
                $hashExcludes = if ($safeMove) { @() } else { $excludedDirNames }
                Invoke-BackupHashVerification -sourcePaths $sourcePaths -destinationPath $destinationPath -backupType $backupType -logFile $logFile -ExcludedDirNames $hashExcludes | Out-Null
            }
        }
    } catch {
        Complete-AegisOperationJournal -Journal $journal -Status Failed -Results @($_.Exception.Message) | Out-Null
        Write-Log -LogLevel ERROR -Message "BACKUP: Verificacion fallida. $($_.Exception.Message)"
        Write-Error (Get-AegisString 'backups.err_verify_failed')
        Write-Host (Get-AegisString 'backups.log_label' $logFile)
        if (-not $NoPause) { Read-Host (Get-AegisString 'common.press_enter_back') | Out-Null }
        return [PSCustomObject]@{ Status='Failed'; Message=(Get-AegisString 'backups.res_verify_failed' $_.Exception.Message); LogFile=$logFile; Destination=$destinationPath }
    }

    if ($safeMove) {
        Write-Host (Get-AegisString 'backups.move_cleanup_start') -ForegroundColor Yellow
        try {
            $deletedEntries = Remove-AegisVerifiedMoveSources -SourcePaths $sourcePaths -DestinationPath $destinationPath -BackupType $backupType -VerificationType $verificationType -Confirm:$false
        } catch {
            Complete-AegisOperationJournal -Journal $journal -Status Partial -Results @($_.Exception.Message) | Out-Null
            Write-Log -LogLevel ERROR -Message "BACKUP: Copia verificada, pero no se pudo eliminar todo el origen: $($_.Exception.Message)"
            Write-Warning (Get-AegisString 'backups.warn_move_partial')
            if (-not $NoPause) { Read-Host (Get-AegisString 'common.press_enter_back') | Out-Null }
            return [PSCustomObject]@{ Status='Partial'; Message=(Get-AegisString 'backups.res_move_partial' $_.Exception.Message); LogFile=$logFile; Destination=$destinationPath }
        }
    }

    Complete-AegisOperationJournal -Journal $journal -Status Completed -Results @(
        [PSCustomObject]@{ Destination=$destinationPath; Verification=$verificationType; Mode=$Mode }
    ) | Out-Null

    Write-Host (Get-AegisString 'backups.op_completed') -ForegroundColor Green
    Write-Host (Get-AegisString 'backups.log_label' $logFile)
    if (-not $NoPause) { Read-Host (Get-AegisString 'common.press_enter_back') | Out-Null }
    return [PSCustomObject]@{
        Status = 'Completed'
        Message = Get-AegisString 'backups.res_completed'
        LogFile = $logFile
        Destination = $destinationPath
        Mode = $Mode
        Verification = $verificationType
        SourceCount = $sourcePaths.Count
    }
}

# --- FUNCION: INTERFAZ DE USUARIO DEL MODULO DE RESPALDO ---


function Show-UserDataBackupMenu {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $colorWindow = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $colorPanel = [System.Drawing.Color]::FromArgb(42, 42, 45)
    $colorControl = [System.Drawing.Color]::FromArgb(55, 55, 58)
    $colorAccent = [System.Drawing.Color]::FromArgb(0, 122, 204)
    $colorText = [System.Drawing.Color]::White

    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisString 'backups.form_title'
    $form.Size = New-Object System.Drawing.Size(1040, 760)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $true
    $form.BackColor = $colorWindow
    $form.ForeColor = $colorText
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = Get-AegisString 'backups.lbl_title'
    $lblTitle.Location = New-Object System.Drawing.Point(20, 15)
    $lblTitle.AutoSize = $true
    $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 17, [System.Drawing.FontStyle]::Bold)
    $lblTitle.ForeColor = [System.Drawing.Color]::Cyan
    $form.Controls.Add($lblTitle)

    $lblSubtitle = New-Object System.Windows.Forms.Label
    $lblSubtitle.Text = Get-AegisString 'backups.lbl_subtitle'
    $lblSubtitle.Location = New-Object System.Drawing.Point(23, 50)
    $lblSubtitle.AutoSize = $true
    $lblSubtitle.ForeColor = [System.Drawing.Color]::Silver
    $form.Controls.Add($lblSubtitle)

    $grpSources = New-Object System.Windows.Forms.GroupBox
    $grpSources.Text = Get-AegisString 'backups.grp_sources'
    $grpSources.Location = New-Object System.Drawing.Point(20, 82)
    $grpSources.Size = New-Object System.Drawing.Size(650, 360)
    $grpSources.ForeColor = [System.Drawing.Color]::LightGray
    $grpSources.BackColor = $colorPanel
    $form.Controls.Add($grpSources)

    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Location = New-Object System.Drawing.Point(15, 28)
    $grid.Size = New-Object System.Drawing.Size(620, 265)
    $grid.BackgroundColor = [System.Drawing.Color]::FromArgb(35, 35, 38)
    $grid.BorderStyle = 'None'
    $grid.GridColor = [System.Drawing.Color]::FromArgb(70, 70, 72)
    $grid.RowHeadersVisible = $false
    $grid.AllowUserToAddRows = $false
    $grid.AllowUserToDeleteRows = $false
    $grid.AllowUserToResizeRows = $false
    $grid.SelectionMode = 'FullRowSelect'
    $grid.MultiSelect = $true
    $grid.EditMode = 'EditOnEnter'
    $grid.AutoSizeColumnsMode = 'None'

    $gridStyle = New-Object System.Windows.Forms.DataGridViewCellStyle
    $gridStyle.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $gridStyle.ForeColor = $colorText
    $gridStyle.SelectionBackColor = [System.Drawing.Color]::FromArgb(65, 85, 100)
    $gridStyle.SelectionForeColor = $colorText
    $grid.DefaultCellStyle = $gridStyle
    $grid.ColumnHeadersDefaultCellStyle = $gridStyle
    $grid.EnableHeadersVisualStyles = $false

    $colSelected = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
    $colSelected.Name = 'Selected'
    $colSelected.HeaderText = Get-AegisString 'backups.col_selected'
    $colSelected.Width = 35
    $grid.Columns.Add($colSelected) | Out-Null

    $colName = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colName.Name = 'Name'
    $colName.HeaderText = Get-AegisString 'backups.col_name'
    $colName.Width = 130
    $colName.ReadOnly = $true
    $grid.Columns.Add($colName) | Out-Null

    $colType = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colType.Name = 'Type'
    $colType.HeaderText = Get-AegisString 'backups.col_type'
    $colType.Width = 105
    $colType.ReadOnly = $true
    $grid.Columns.Add($colType) | Out-Null

    $colPath = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colPath.Name = 'Path'
    $colPath.HeaderText = Get-AegisString 'backups.col_path'
    $colPath.Width = 325
    $colPath.ReadOnly = $true
    $grid.Columns.Add($colPath) | Out-Null
    $grpSources.Controls.Add($grid)

    try {
        $bindingFlags = [System.Reflection.BindingFlags]::Instance -bor [System.Reflection.BindingFlags]::NonPublic
        $doubleBufferProperty = $grid.GetType().GetProperty('DoubleBuffered', $bindingFlags)
        if ($doubleBufferProperty) { $doubleBufferProperty.SetValue($grid, $true, $null) }
    } catch { }

    $styleButton = {
        param($Button, $BackColor)
        $Button.BackColor = $BackColor
        $Button.ForeColor = $colorText
        $Button.FlatStyle = 'Flat'
        $Button.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(85, 85, 88)
    }

    $btnProfile = New-Object System.Windows.Forms.Button
    $btnProfile.Text = Get-AegisString 'backups.btn_profile'
    $btnProfile.Location = New-Object System.Drawing.Point(15, 307)
    $btnProfile.Size = New-Object System.Drawing.Size(145, 34)
    & $styleButton $btnProfile $colorAccent
    $grpSources.Controls.Add($btnProfile)

    $btnAddFolder = New-Object System.Windows.Forms.Button
    $btnAddFolder.Text = Get-AegisString 'backups.btn_add_folder'
    $btnAddFolder.Location = New-Object System.Drawing.Point(170, 307)
    $btnAddFolder.Size = New-Object System.Drawing.Size(135, 34)
    & $styleButton $btnAddFolder $colorControl
    $grpSources.Controls.Add($btnAddFolder)

    $btnAddFiles = New-Object System.Windows.Forms.Button
    $btnAddFiles.Text = Get-AegisString 'backups.btn_add_files'
    $btnAddFiles.Location = New-Object System.Drawing.Point(315, 307)
    $btnAddFiles.Size = New-Object System.Drawing.Size(135, 34)
    & $styleButton $btnAddFiles $colorControl
    $grpSources.Controls.Add($btnAddFiles)

    $btnRemove = New-Object System.Windows.Forms.Button
    $btnRemove.Text = Get-AegisString 'backups.btn_remove'
    $btnRemove.Location = New-Object System.Drawing.Point(460, 307)
    $btnRemove.Size = New-Object System.Drawing.Size(160, 34)
    & $styleButton $btnRemove ([System.Drawing.Color]::FromArgb(90, 50, 50))
    $grpSources.Controls.Add($btnRemove)

    $grpMode = New-Object System.Windows.Forms.GroupBox
    $grpMode.Text = Get-AegisString 'backups.grp_mode'
    $grpMode.Location = New-Object System.Drawing.Point(685, 82)
    $grpMode.Size = New-Object System.Drawing.Size(320, 205)
    $grpMode.ForeColor = [System.Drawing.Color]::LightGray
    $grpMode.BackColor = $colorPanel
    $form.Controls.Add($grpMode)

    $rbCopy = New-Object System.Windows.Forms.RadioButton
    $rbCopy.Text = Get-AegisString 'backups.rb_copy'
    $rbCopy.Location = New-Object System.Drawing.Point(18, 30)
    $rbCopy.AutoSize = $true
    $rbCopy.Checked = $true
    $rbCopy.ForeColor = [System.Drawing.Color]::LightGreen
    $grpMode.Controls.Add($rbCopy)

    $rbMirror = New-Object System.Windows.Forms.RadioButton
    $rbMirror.Text = Get-AegisString 'backups.rb_mirror'
    $rbMirror.Location = New-Object System.Drawing.Point(18, 64)
    $rbMirror.AutoSize = $true
    $rbMirror.ForeColor = [System.Drawing.Color]::Orange
    $grpMode.Controls.Add($rbMirror)

    $rbMove = New-Object System.Windows.Forms.RadioButton
    $rbMove.Text = Get-AegisString 'backups.rb_move'
    $rbMove.Location = New-Object System.Drawing.Point(18, 98)
    $rbMove.AutoSize = $true
    $rbMove.ForeColor = [System.Drawing.Color]::Salmon
    $grpMode.Controls.Add($rbMove)

    $lblModeInfo = New-Object System.Windows.Forms.Label
    $lblModeInfo.Text = Get-AegisString 'backups.mode_info_copy'
    $lblModeInfo.Location = New-Object System.Drawing.Point(18, 136)
    $lblModeInfo.Size = New-Object System.Drawing.Size(285, 52)
    $lblModeInfo.ForeColor = [System.Drawing.Color]::Silver
    $grpMode.Controls.Add($lblModeInfo)

    $grpVerify = New-Object System.Windows.Forms.GroupBox
    $grpVerify.Text = Get-AegisString 'backups.grp_verify'
    $grpVerify.Location = New-Object System.Drawing.Point(685, 299)
    $grpVerify.Size = New-Object System.Drawing.Size(320, 143)
    $grpVerify.ForeColor = [System.Drawing.Color]::LightGray
    $grpVerify.BackColor = $colorPanel
    $form.Controls.Add($grpVerify)

    $rbVerifyNone = New-Object System.Windows.Forms.RadioButton
    $rbVerifyNone.Text = Get-AegisString 'backups.rb_verify_none'
    $rbVerifyNone.Location = New-Object System.Drawing.Point(18, 27)
    $rbVerifyNone.AutoSize = $true
    $grpVerify.Controls.Add($rbVerifyNone)

    $rbVerifyFast = New-Object System.Windows.Forms.RadioButton
    $rbVerifyFast.Text = Get-AegisString 'backups.rb_verify_fast'
    $rbVerifyFast.Location = New-Object System.Drawing.Point(18, 57)
    $rbVerifyFast.AutoSize = $true
    $rbVerifyFast.Checked = $true
    $rbVerifyFast.ForeColor = [System.Drawing.Color]::LightGreen
    $grpVerify.Controls.Add($rbVerifyFast)

    $rbVerifyDeep = New-Object System.Windows.Forms.RadioButton
    $rbVerifyDeep.Text = Get-AegisString 'backups.rb_verify_deep'
    $rbVerifyDeep.Location = New-Object System.Drawing.Point(18, 87)
    $rbVerifyDeep.AutoSize = $true
    $rbVerifyDeep.ForeColor = [System.Drawing.Color]::Khaki
    $grpVerify.Controls.Add($rbVerifyDeep)

    $lblVerifyInfo = New-Object System.Windows.Forms.Label
    $lblVerifyInfo.Text = Get-AegisString 'backups.lbl_verify_info'
    $lblVerifyInfo.Location = New-Object System.Drawing.Point(18, 113)
    $lblVerifyInfo.AutoSize = $true
    $lblVerifyInfo.ForeColor = [System.Drawing.Color]::Gray
    $grpVerify.Controls.Add($lblVerifyInfo)

    $grpDestination = New-Object System.Windows.Forms.GroupBox
    $grpDestination.Text = Get-AegisString 'backups.grp_destination'
    $grpDestination.Location = New-Object System.Drawing.Point(20, 455)
    $grpDestination.Size = New-Object System.Drawing.Size(985, 82)
    $grpDestination.ForeColor = [System.Drawing.Color]::LightGray
    $grpDestination.BackColor = $colorPanel
    $form.Controls.Add($grpDestination)

    $txtDestination = New-Object System.Windows.Forms.TextBox
    $txtDestination.Location = New-Object System.Drawing.Point(15, 31)
    $txtDestination.Size = New-Object System.Drawing.Size(790, 25)
    $txtDestination.BackColor = [System.Drawing.Color]::FromArgb(35, 35, 38)
    $txtDestination.ForeColor = $colorText
    $txtDestination.BorderStyle = 'FixedSingle'
    $grpDestination.Controls.Add($txtDestination)

    $btnDestination = New-Object System.Windows.Forms.Button
    $btnDestination.Text = Get-AegisString 'backups.btn_browse'
    $btnDestination.Location = New-Object System.Drawing.Point(820, 27)
    $btnDestination.Size = New-Object System.Drawing.Size(145, 32)
    & $styleButton $btnDestination $colorControl
    $grpDestination.Controls.Add($btnDestination)

    $txtSummary = New-Object System.Windows.Forms.TextBox
    $txtSummary.Location = New-Object System.Drawing.Point(20, 550)
    $txtSummary.Size = New-Object System.Drawing.Size(985, 82)
    $txtSummary.Multiline = $true
    $txtSummary.ReadOnly = $true
    $txtSummary.BackColor = [System.Drawing.Color]::FromArgb(18, 18, 21)
    $txtSummary.ForeColor = [System.Drawing.Color]::LightGray
    $txtSummary.BorderStyle = 'FixedSingle'
    $form.Controls.Add($txtSummary)

    $btnLogs = New-Object System.Windows.Forms.Button
    $btnLogs.Text = Get-AegisString 'backups.btn_logs'
    $btnLogs.Location = New-Object System.Drawing.Point(20, 650)
    $btnLogs.Size = New-Object System.Drawing.Size(130, 38)
    & $styleButton $btnLogs $colorControl
    $form.Controls.Add($btnLogs)

    $btnRelocate = New-Object System.Windows.Forms.Button
    $btnRelocate.Text = Get-AegisString 'backups.btn_relocate'
    $btnRelocate.Location = New-Object System.Drawing.Point(165, 650)
    $btnRelocate.Size = New-Object System.Drawing.Size(175, 38)
    & $styleButton $btnRelocate ([System.Drawing.Color]::FromArgb(80, 65, 35))
    $form.Controls.Add($btnRelocate)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = Get-AegisString 'backups.btn_cancel'
    $btnCancel.Location = New-Object System.Drawing.Point(715, 650)
    $btnCancel.Size = New-Object System.Drawing.Size(130, 38)
    & $styleButton $btnCancel ([System.Drawing.Color]::FromArgb(75, 55, 55))
    $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $form.Controls.Add($btnCancel)

    $btnStart = New-Object System.Windows.Forms.Button
    $btnStart.Text = Get-AegisString 'backups.btn_start'
    $btnStart.Location = New-Object System.Drawing.Point(855, 650)
    $btnStart.Size = New-Object System.Drawing.Size(150, 38)
    & $styleButton $btnStart ([System.Drawing.Color]::FromArgb(0, 125, 90))
    $btnStart.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnStart)
    $form.AcceptButton = $btnStart
    $form.CancelButton = $btnCancel

    $toolTip = New-Object System.Windows.Forms.ToolTip
    $toolTip.SetToolTip($rbMirror, (Get-AegisString 'backups.tip_mirror'))
    $toolTip.SetToolTip($rbMove, (Get-AegisString 'backups.tip_move'))
    $toolTip.SetToolTip($rbVerifyDeep, (Get-AegisString 'backups.tip_verify_deep'))

    $getSelectedPaths = {
        $paths = [System.Collections.Generic.List[string]]::new()
        foreach ($row in $grid.Rows) {
            $isSelected = $false
            try { $isSelected = [Convert]::ToBoolean($row.Cells['Selected'].Value) } catch { }
            if ($isSelected) { $paths.Add([string]$row.Cells['Path'].Value) }
        }
        return $paths.ToArray()
    }

    $updateSummary = {
        $selectedCount = @(& $getSelectedPaths).Count
        $containsFiles = @($grid.Rows | Where-Object { $_.Tag -eq 'Files' }).Count -gt 0
        $rbMirror.Enabled = -not $containsFiles
        if ($containsFiles -and $rbMirror.Checked) { $rbCopy.Checked = $true }

        if ($rbMove.Checked) {
            $rbVerifyNone.Enabled = $false
            if ($rbVerifyNone.Checked) { $rbVerifyFast.Checked = $true }
            $lblModeInfo.Text = Get-AegisString 'backups.mode_info_move'
            $lblModeInfo.ForeColor = [System.Drawing.Color]::Salmon
        } elseif ($rbMirror.Checked) {
            $rbVerifyNone.Enabled = $true
            $lblModeInfo.Text = Get-AegisString 'backups.mode_info_mirror'
            $lblModeInfo.ForeColor = [System.Drawing.Color]::Orange
        } else {
            $rbVerifyNone.Enabled = $true
            $lblModeInfo.Text = Get-AegisString 'backups.mode_info_copy'
            $lblModeInfo.ForeColor = [System.Drawing.Color]::Silver
        }

        $modeText = if ($rbMove.Checked) { Get-AegisString 'backups.mode_short_move' } elseif ($rbMirror.Checked) { Get-AegisString 'backups.mode_short_mirror' } else { Get-AegisString 'backups.mode_short_copy' }
        $verifyText = if ($rbVerifyDeep.Checked) { Get-AegisString 'backups.verify_short_deep' } elseif ($rbVerifyFast.Checked) { Get-AegisString 'backups.verify_short_fast' } else { Get-AegisString 'backups.verify_short_none' }
        $destinationText = if ([string]::IsNullOrWhiteSpace($txtDestination.Text)) { Get-AegisString 'backups.dest_unselected' } else { $txtDestination.Text }
        $sourceKindText = if ($containsFiles) { Get-AegisString 'backups.kind_files' } else { Get-AegisString 'backups.kind_folders' }
        $txtSummary.Text = Get-AegisString 'backups.gui_summary' $selectedCount $sourceKindText $modeText $verifyText $destinationText
    }

    $loadProfile = {
        $grid.Rows.Clear()
        foreach ($folder in @(Get-AegisKnownUserBackupFolders)) {
            $rowIndex = $grid.Rows.Add($folder.Exists, $folder.Name, (Get-AegisString 'backups.type_profile'), $folder.Path)
            $row = $grid.Rows[$rowIndex]
            $row.Tag = 'Folders'
            if (-not $folder.Exists) {
                $row.Cells['Selected'].ReadOnly = $true
                $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::Gray
                $row.Cells['Type'].Value = Get-AegisString 'backups.type_unavailable'
            }
        }
        & $updateSummary
    }

    $btnProfile.Add_Click({ & $loadProfile })

    $btnAddFolder.Add_Click({
        $containsFiles = @($grid.Rows | Where-Object { $_.Tag -eq 'Files' }).Count -gt 0
        if ($containsFiles) {
            $answer = [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_replace_with_folders'), (Get-AegisString 'backups.title_change_source_type'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question)
            if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
            $grid.Rows.Clear()
        }
        $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
        $selectedPath = $null
        try {
            $dialog.Description = Get-AegisString 'backups.dlg_pick_folder'
            if ($dialog.ShowDialog($form) -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $selectedPath = $dialog.SelectedPath
        } finally { $dialog.Dispose() }
        $fullPath = (Get-Item -LiteralPath $selectedPath -ErrorAction Stop).FullName
        $duplicate = @($grid.Rows | Where-Object { ([string]$_.Cells['Path'].Value).Equals($fullPath, [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
        if (-not $duplicate) {
            $displayName = Split-Path $fullPath -Leaf
            if ([string]::IsNullOrWhiteSpace($displayName)) { $displayName = $fullPath }
            $rowIndex = $grid.Rows.Add($true, $displayName, (Get-AegisString 'backups.type_folder'), $fullPath)
            $grid.Rows[$rowIndex].Tag = 'Folders'
        }
        & $updateSummary
    })

    $btnAddFiles.Add_Click({
        $containsFolders = @($grid.Rows | Where-Object { $_.Tag -eq 'Folders' }).Count -gt 0
        if ($containsFolders) {
            $answer = [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_replace_with_files'), (Get-AegisString 'backups.title_change_source_type'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question)
            if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
            $grid.Rows.Clear()
        }
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $pickedFiles = @()
        try {
            $dialog.Title = Get-AegisString 'backups.dlg_pick_files'
            $dialog.Filter = Get-AegisString 'common.all_files_filter'
            $dialog.Multiselect = $true
            $dialog.CheckFileExists = $true
            if ($dialog.ShowDialog($form) -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $pickedFiles = @($dialog.FileNames)
        } finally { $dialog.Dispose() }
        foreach ($filePath in $pickedFiles) {
            $fullPath = (Get-Item -LiteralPath $filePath -ErrorAction Stop).FullName
            $duplicate = @($grid.Rows | Where-Object { ([string]$_.Cells['Path'].Value).Equals($fullPath, [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
            if (-not $duplicate) {
                $rowIndex = $grid.Rows.Add($true, (Split-Path $fullPath -Leaf), (Get-AegisString 'backups.type_file'), $fullPath)
                $grid.Rows[$rowIndex].Tag = 'Files'
            }
        }
        & $updateSummary
    })

    $btnRemove.Add_Click({
        foreach ($row in @($grid.SelectedRows | Sort-Object Index -Descending)) {
            if (-not $row.IsNewRow) { $grid.Rows.RemoveAt($row.Index) }
        }
        & $updateSummary
    })

    $btnDestination.Add_Click({
        $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
        try {
            $dialog.Description = Get-AegisString 'backups.dlg_pick_dest'
            if ($dialog.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
                $txtDestination.Text = $dialog.SelectedPath
                & $updateSummary
            }
        } finally { $dialog.Dispose() }
    })

    $btnLogs.Add_Click({
        $logDirectory = Join-Path (Split-Path -Parent $PSScriptRoot) 'Logs'
        if (-not (Test-Path -LiteralPath $logDirectory)) { New-Item -Path $logDirectory -ItemType Directory -Force | Out-Null }
        Start-Process explorer.exe -ArgumentList "`"$logDirectory`""
    })

    $btnRelocate.Add_Click({
        Show-UserProfileRelocationDialog
        & $loadProfile
    })

    $grid.Add_CurrentCellDirtyStateChanged({
        if ($grid.IsCurrentCellDirty) { $grid.CommitEdit([System.Windows.Forms.DataGridViewDataErrorContexts]::Commit) }
    })
    $grid.Add_CellValueChanged({ & $updateSummary })
    $txtDestination.Add_TextChanged({ & $updateSummary })
    foreach ($radio in @($rbCopy, $rbMirror, $rbMove, $rbVerifyNone, $rbVerifyFast, $rbVerifyDeep)) {
        $radio.Add_CheckedChanged({ & $updateSummary })
    }

    $btnStart.Add_Click({
        $grid.EndEdit()
        $selectedPaths = @(& $getSelectedPaths)
        if ($selectedPaths.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_source_required'), (Get-AegisString 'backups.title_source_required'), 0, 48) | Out-Null
            return
        }
        if ([string]::IsNullOrWhiteSpace($txtDestination.Text) -or -not (Test-Path -LiteralPath $txtDestination.Text -PathType Container)) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_dest_required'), (Get-AegisString 'backups.title_dest_required'), 0, 48) | Out-Null
            return
        }

        $mode = if ($rbMove.Checked) { 'Move' } elseif ($rbMirror.Checked) { 'Mirror' } else { 'Copy' }
        $verification = if ($rbVerifyDeep.Checked) { 'Deep' } elseif ($rbVerifyFast.Checked) { 'Fast' } else { 'None' }

        if ($mode -eq 'Mirror') {
            $answer = [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_confirm_mirror'), (Get-AegisString 'backups.title_confirm_mirror'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
            if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
        }
        if ($mode -eq 'Move') {
            $answer = [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_confirm_move'), (Get-AegisString 'backups.title_confirm_move'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
            if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
        }

        $destinationFull = (Get-Item -LiteralPath $txtDestination.Text -ErrorAction Stop).FullName
        $destinationDrive = Split-Path $destinationFull -Qualifier -ErrorAction SilentlyContinue
        $sourceDrives = @($selectedPaths | ForEach-Object { Split-Path $_ -Qualifier -ErrorAction SilentlyContinue } | Where-Object { $_ } | Select-Object -Unique)
        if ($destinationDrive -and @($sourceDrives | Where-Object { $_ -eq $destinationDrive }).Count -gt 0) {
            $answer = [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_same_volume' $destinationDrive), (Get-AegisString 'backups.title_same_volume'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
            if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
        }

        $allowUnknownSpace = $false
        try {
            $volume = Get-Volume -ErrorAction Stop | Where-Object { ($_.DriveLetter + ':') -eq $destinationDrive } | Select-Object -First 1
            if (-not $volume -or $null -eq $volume.SizeRemaining) { throw 'Espacio no disponible.' }
        } catch {
            $answer = [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_unknown_space'), (Get-AegisString 'backups.title_unknown_space'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
            if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
            $allowUnknownSpace = $true
        }

        $form.Tag = [PSCustomObject]@{
            SourcePaths = $selectedPaths
            Destination = $destinationFull
            Mode = $mode
            Verification = $verification
            AllowUnknownSpace = $allowUnknownSpace
        }
        $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $form.Close()
    })

    & $loadProfile
    & $updateSummary

    Set-AegisWindowTheme -Form $form
    $dialogResult = $form.ShowDialog()
    $configuration = $form.Tag
    $toolTip.Dispose()
    $form.Dispose()
    if ($dialogResult -ne [System.Windows.Forms.DialogResult]::OK -or -not $configuration) { return }

    Write-Log -LogLevel INFO -Message "BACKUP GUI: $($configuration.SourcePaths.Count) origen(es), modo $($configuration.Mode), verificacion $($configuration.Verification)."
    Clear-Host
    Write-Host (Get-AegisString 'backups.gui_validated') -ForegroundColor Cyan

    try {
        $result = Invoke-UserDataBackup -Mode $configuration.Mode -CustomSourcePath $configuration.SourcePaths `
            -DestinationPath $configuration.Destination -VerificationType $configuration.Verification `
            -SkipSameVolumePrompt -AllowUnknownDestinationSpace:$configuration.AllowUnknownSpace -NoPause

        if (-not $result) { return }
        $message = Get-AegisString 'backups.gui_result_msg' $result.Message $result.Destination
        if ($result.LogFile) { $message += (Get-AegisString 'backups.gui_result_log' $result.LogFile) }
        switch ($result.Status) {
            'Completed' { [System.Windows.Forms.MessageBox]::Show($message, (Get-AegisString 'backups.title_completed'), 0, 64) | Out-Null }
            'Partial' { [System.Windows.Forms.MessageBox]::Show($message, (Get-AegisString 'backups.title_partial'), 0, 48) | Out-Null }
            default { [System.Windows.Forms.MessageBox]::Show($message, (Get-AegisString 'backups.title_error'), 0, 16) | Out-Null }
        }
    } catch {
        Write-Log -LogLevel ERROR -Message "BACKUP GUI: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'backups.msg_gui_error' $_.Exception.Message), (Get-AegisString 'backups.title_error'), 0, 16) | Out-Null
    }
}
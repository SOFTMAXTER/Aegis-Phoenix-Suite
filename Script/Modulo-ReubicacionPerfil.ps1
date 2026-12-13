# =================================================================
#  Modulo-ReubicacionPerfil
#
#  CONTENIDO   : Show-UserProfileRelocationDialog
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                      : registro de eventos en el log de la suite
#    - Invoke-AegisNativeProcess      : ejecucion controlada de procesos nativos (wevtutil, dism, robocopy, etc.)
#    - New-AegisOperationJournal      : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal : cierra y guarda la bitacora de una operacion
#
#  CARGA       : . "$PSScriptRoot\Modulo-ReubicacionPerfil.ps1"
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

function Get-AegisRelocationFilesSafe {
    param([Parameter(Mandatory=$true)][string]$RootPath)
    $files = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    $queue = [System.Collections.Generic.Queue[string]]::new()
    $queue.Enqueue($RootPath)
    while ($queue.Count -gt 0) {
        $dir = $queue.Dequeue()
        $entries = @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop)
        foreach ($entry in $entries) {
            if ($entry.PSIsContainer) {
                if (($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                $queue.Enqueue($entry.FullName)
            } else {
                $files.Add($entry)
            }
        }
    }
    return $files.ToArray()
}

function Remove-AegisVerifiedRelocationSources {
    [CmdletBinding(SupportsShouldProcess=$true, ConfirmImpact='High')]
    param(
        [Parameter(Mandatory=$true)][string]$SourcePath,
        [Parameter(Mandatory=$true)][string]$DestinationPath,
        [ValidateSet('Fast','Deep')][string]$VerificationType = 'Fast'
    )

    $sourceRoot = (Get-Item -LiteralPath $SourcePath -ErrorAction Stop).FullName.TrimEnd('\')
    $destinationRoot = (Get-Item -LiteralPath $DestinationPath -ErrorAction Stop).FullName.TrimEnd('\')
    $validated = [System.Collections.Generic.List[object]]::new()
    foreach ($sourceFile in @(Get-AegisRelocationFilesSafe -RootPath $sourceRoot)) {
        $relativePath = $sourceFile.FullName.Substring($sourceRoot.Length).TrimStart('\')
        $targetPath = Join-Path $destinationRoot $relativePath
        $targetFile = Get-Item -LiteralPath $targetPath -ErrorAction Stop
        if ($targetFile.Length -ne $sourceFile.Length) { throw (Get-AegisString 'profile.err_size_mismatch' $relativePath) }
        if ($VerificationType -eq 'Deep') {
            $sourceHash = (Get-FileHash -LiteralPath $sourceFile.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
            $targetHash = (Get-FileHash -LiteralPath $targetFile.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
            if ($sourceHash -ne $targetHash) { throw (Get-AegisString 'profile.err_hash_mismatch' $relativePath) }
        } elseif ([math]::Abs(($sourceFile.LastWriteTimeUtc - $targetFile.LastWriteTimeUtc).TotalSeconds) -gt 2) {
            throw (Get-AegisString 'profile.err_mtime_mismatch' $relativePath)
        }
        $validated.Add([PSCustomObject]@{ Source=$sourceFile.FullName; Destination=$targetFile.FullName })
    }

    foreach ($entry in $validated) {
        if ($PSCmdlet.ShouldProcess($entry.Source, (Get-AegisString 'profile.should_remove_verified'))) {
            Remove-Item -LiteralPath $entry.Source -Force -ErrorAction Stop
        }
    }
    foreach ($directory in @(Get-ChildItem -LiteralPath $sourceRoot -Directory -Force -Recurse -ErrorAction SilentlyContinue |
        Where-Object { ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0 } |
        Sort-Object { $_.FullName.Length } -Descending)) {
        if (-not (Get-ChildItem -LiteralPath $directory.FullName -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
            Remove-Item -LiteralPath $directory.FullName -Force -ErrorAction SilentlyContinue
        }
    }
    return $validated.ToArray()
}

# ===================================================================
# --- MoDULO DE REUBICACIoN DE CARPETAS DE USUARIO ---
# ===================================================================

function Get-AegisUserFolderRelocationInfo {
    [CmdletBinding()]
    param()

    $registryPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $definitions = @(
        [PSCustomObject]@{ Name='Escritorio'; DisplayName=(Get-AegisString 'profile.folder_desktop'); RegValue='Desktop'; DefaultName='Desktop' }
        [PSCustomObject]@{ Name='Documentos'; DisplayName=(Get-AegisString 'profile.folder_documents'); RegValue='Personal'; DefaultName='Documents' }
        [PSCustomObject]@{ Name='Descargas'; DisplayName=(Get-AegisString 'profile.folder_downloads'); RegValue='{374DE290-123F-4565-9164-39C4925E467B}'; DefaultName='Downloads' }
        [PSCustomObject]@{ Name='Imagenes'; DisplayName=(Get-AegisString 'profile.folder_pictures'); RegValue='My Pictures'; DefaultName='Pictures' }
        [PSCustomObject]@{ Name='Musica'; DisplayName=(Get-AegisString 'profile.folder_music'); RegValue='My Music'; DefaultName='Music' }
        [PSCustomObject]@{ Name='Videos'; DisplayName=(Get-AegisString 'profile.folder_videos'); RegValue='My Video'; DefaultName='Videos' }
    )

    foreach ($definition in $definitions) {
        $currentPath = $null
        try {
            $property = Get-ItemProperty -Path $registryPath -Name $definition.RegValue -ErrorAction Stop
            $rawPath = [string]$property.($definition.RegValue)
            if (-not [string]::IsNullOrWhiteSpace($rawPath)) {
                $currentPath = [Environment]::ExpandEnvironmentVariables($rawPath)
            }
        } catch {
            Write-Verbose "No se pudo leer la carpeta conocida '$($definition.Name)': $($_.Exception.Message)"
        }

        [PSCustomObject]@{
            Name = $definition.Name
            DisplayName = $definition.DisplayName
            RegValue = $definition.RegValue
            DefaultName = $definition.DefaultName
            CurrentPath = $currentPath
            Exists = -not [string]::IsNullOrWhiteSpace($currentPath) -and (Test-Path -LiteralPath $currentPath -PathType Container)
            IsLocked = -not [string]::IsNullOrWhiteSpace($currentPath) -and $currentPath -match '\\OneDrive(?:\s*-\s*[^\\]+)?(?:\\|$)'
        }
    }
}

function Show-UserProfileRelocationDialog {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $colorWindow = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $colorPanel = [System.Drawing.Color]::FromArgb(42, 42, 45)
    $colorControl = [System.Drawing.Color]::FromArgb(55, 55, 58)
    $colorText = [System.Drawing.Color]::White

    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisString 'profile.form_title'
    $form.Size = New-Object System.Drawing.Size(1000, 720)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.BackColor = $colorWindow
    $form.ForeColor = $colorText
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = Get-AegisString 'profile.lbl_title'
    $lblTitle.Location = New-Object System.Drawing.Point(20, 14)
    $lblTitle.AutoSize = $true
    $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
    $lblTitle.ForeColor = [System.Drawing.Color]::Cyan
    $form.Controls.Add($lblTitle)

    $lblWarning = New-Object System.Windows.Forms.Label
    $lblWarning.Text = Get-AegisString 'profile.lbl_warning'
    $lblWarning.Location = New-Object System.Drawing.Point(23, 49)
    $lblWarning.Size = New-Object System.Drawing.Size(940, 38)
    $lblWarning.ForeColor = [System.Drawing.Color]::Khaki
    $form.Controls.Add($lblWarning)

    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Location = New-Object System.Drawing.Point(20, 92)
    $grid.Size = New-Object System.Drawing.Size(940, 250)
    $grid.BackgroundColor = [System.Drawing.Color]::FromArgb(35, 35, 38)
    $grid.BorderStyle = 'None'
    $grid.GridColor = [System.Drawing.Color]::FromArgb(70, 70, 72)
    $grid.RowHeadersVisible = $false
    $grid.AllowUserToAddRows = $false
    $grid.AllowUserToDeleteRows = $false
    $grid.AllowUserToResizeRows = $false
    $grid.SelectionMode = 'FullRowSelect'
    $grid.EditMode = 'EditOnEnter'
    $grid.AutoSizeColumnsMode = 'Fill'

    try {
        $dbProp = $grid.GetType().GetProperty('DoubleBuffered', [System.Reflection.BindingFlags]::Instance -bor [System.Reflection.BindingFlags]::NonPublic)
        if ($dbProp) { $dbProp.SetValue($grid, $true, $null) }
    } catch {}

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
    $colSelected.HeaderText = Get-AegisString 'profile.col_selected'
    $colSelected.Width = 35
    $grid.Columns.Add($colSelected) | Out-Null

    $colName = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colName.Name = 'Name'
    $colName.HeaderText = Get-AegisString 'profile.col_name'
    $colName.Width = 110
    $colName.ReadOnly = $true
    $grid.Columns.Add($colName) | Out-Null

    $colCurrent = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colCurrent.Name = 'CurrentPath'
    $colCurrent.HeaderText = Get-AegisString 'profile.col_current'
    $colCurrent.Width = 330
    $colCurrent.ReadOnly = $true
    $grid.Columns.Add($colCurrent) | Out-Null

    $colTarget = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colTarget.Name = 'TargetPath'
    $colTarget.HeaderText = Get-AegisString 'profile.col_target'
    $colTarget.Width = 330
    $colTarget.ReadOnly = $true
    $grid.Columns.Add($colTarget) | Out-Null

    $colStatus = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colStatus.Name = 'Status'
    $colStatus.HeaderText = Get-AegisString 'profile.col_status'
    $colStatus.Width = 130
    $colStatus.ReadOnly = $true
    $grid.Columns.Add($colStatus) | Out-Null
    $form.Controls.Add($grid)

    $btnSelectAll = New-Object System.Windows.Forms.Button
    $btnSelectAll.Text = Get-AegisString 'profile.btn_select_all'
    $btnSelectAll.Location = New-Object System.Drawing.Point(20, 352)
    $btnSelectAll.Size = New-Object System.Drawing.Size(145, 32)
    $btnSelectAll.BackColor = $colorControl
    $btnSelectAll.ForeColor = $colorText
    $btnSelectAll.FlatStyle = 'Flat'
    $form.Controls.Add($btnSelectAll)

    $btnSelectNone = New-Object System.Windows.Forms.Button
    $btnSelectNone.Text = Get-AegisString 'profile.btn_select_none'
    $btnSelectNone.Location = New-Object System.Drawing.Point(175, 352)
    $btnSelectNone.Size = New-Object System.Drawing.Size(140, 32)
    $btnSelectNone.BackColor = $colorControl
    $btnSelectNone.ForeColor = $colorText
    $btnSelectNone.FlatStyle = 'Flat'
    $form.Controls.Add($btnSelectNone)

    $grpAction = New-Object System.Windows.Forms.GroupBox
    $grpAction.Text = Get-AegisString 'profile.grp_action'
    $grpAction.Location = New-Object System.Drawing.Point(330, 348)
    $grpAction.Size = New-Object System.Drawing.Size(300, 105)
    $grpAction.ForeColor = [System.Drawing.Color]::LightGray
    $grpAction.BackColor = $colorPanel
    $form.Controls.Add($grpAction)

    $rbMoveAndRegister = New-Object System.Windows.Forms.RadioButton
    $rbMoveAndRegister.Text = Get-AegisString 'profile.rb_move_register'
    $rbMoveAndRegister.Location = New-Object System.Drawing.Point(15, 27)
    $rbMoveAndRegister.AutoSize = $true
    $rbMoveAndRegister.Checked = $true
    $rbMoveAndRegister.ForeColor = [System.Drawing.Color]::LightGreen
    $grpAction.Controls.Add($rbMoveAndRegister)

    $rbRegisterOnly = New-Object System.Windows.Forms.RadioButton
    $rbRegisterOnly.Text = Get-AegisString 'profile.rb_register_only'
    $rbRegisterOnly.Location = New-Object System.Drawing.Point(15, 61)
    $rbRegisterOnly.AutoSize = $true
    $rbRegisterOnly.ForeColor = [System.Drawing.Color]::Khaki
    $grpAction.Controls.Add($rbRegisterOnly)

    $grpVerify = New-Object System.Windows.Forms.GroupBox
    $grpVerify.Text = Get-AegisString 'profile.grp_verify'
    $grpVerify.Location = New-Object System.Drawing.Point(645, 348)
    $grpVerify.Size = New-Object System.Drawing.Size(335, 105)
    $grpVerify.ForeColor = [System.Drawing.Color]::LightGray
    $grpVerify.BackColor = $colorPanel
    $form.Controls.Add($grpVerify)

    $rbSimulation = New-Object System.Windows.Forms.RadioButton
    $rbSimulation.Text = Get-AegisString 'profile.rb_simulation'
    $rbSimulation.Location = New-Object System.Drawing.Point(15, 27)
    $rbSimulation.AutoSize = $true
    $grpVerify.Controls.Add($rbSimulation)

    $rbFast = New-Object System.Windows.Forms.RadioButton
    $rbFast.Text = Get-AegisString 'profile.rb_fast'
    $rbFast.Location = New-Object System.Drawing.Point(130, 27)
    $rbFast.AutoSize = $true
    $rbFast.Checked = $true
    $grpVerify.Controls.Add($rbFast)

    $rbDeep = New-Object System.Windows.Forms.RadioButton
    $rbDeep.Text = Get-AegisString 'profile.rb_deep'
    $rbDeep.Location = New-Object System.Drawing.Point(200, 27)
    $rbDeep.AutoSize = $true
    $rbDeep.ForeColor = [System.Drawing.Color]::Khaki
    $grpVerify.Controls.Add($rbDeep)

    $lblVerify = New-Object System.Windows.Forms.Label
    $lblVerify.Text = Get-AegisString 'profile.lbl_verify'
    $lblVerify.Location = New-Object System.Drawing.Point(15, 61)
    $lblVerify.Size = New-Object System.Drawing.Size(305, 34)
    $lblVerify.ForeColor = [System.Drawing.Color]::Silver
    $grpVerify.Controls.Add($lblVerify)

    $grpDestination = New-Object System.Windows.Forms.GroupBox
    $grpDestination.Text = Get-AegisString 'profile.grp_destination'
    $grpDestination.Location = New-Object System.Drawing.Point(20, 466)
    $grpDestination.Size = New-Object System.Drawing.Size(940, 82)
    $grpDestination.ForeColor = [System.Drawing.Color]::LightGray
    $grpDestination.BackColor = $colorPanel
    $form.Controls.Add($grpDestination)

    $txtDestination = New-Object System.Windows.Forms.TextBox
    $txtDestination.Location = New-Object System.Drawing.Point(15, 31)
    $txtDestination.Size = New-Object System.Drawing.Size(760, 25)
    $txtDestination.BackColor = [System.Drawing.Color]::FromArgb(35, 35, 38)
    $txtDestination.ForeColor = $colorText
    $txtDestination.BorderStyle = 'FixedSingle'
    $grpDestination.Controls.Add($txtDestination)

    $btnBrowse = New-Object System.Windows.Forms.Button
    $btnBrowse.Text = Get-AegisString 'profile.btn_browse'
    $btnBrowse.Location = New-Object System.Drawing.Point(790, 27)
    $btnBrowse.Size = New-Object System.Drawing.Size(130, 32)
    $btnBrowse.BackColor = $colorControl
    $btnBrowse.ForeColor = $colorText
    $btnBrowse.FlatStyle = 'Flat'
    $grpDestination.Controls.Add($btnBrowse)

    $lblSummary = New-Object System.Windows.Forms.Label
    $lblSummary.Location = New-Object System.Drawing.Point(20, 562)
    $lblSummary.Size = New-Object System.Drawing.Size(670, 72)
    $lblSummary.ForeColor = [System.Drawing.Color]::DarkGray 
    $form.Controls.Add($lblSummary)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = Get-AegisString 'profile.btn_cancel'
    $btnCancel.Location = New-Object System.Drawing.Point(700, 596)
    $btnCancel.Size = New-Object System.Drawing.Size(120, 38)
    $btnCancel.BackColor = [System.Drawing.Color]::FromArgb(75, 55, 55)
    $btnCancel.ForeColor = $colorText
    $btnCancel.FlatStyle = 'Flat'
    $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $form.Controls.Add($btnCancel)

    $btnStart = New-Object System.Windows.Forms.Button
    $btnStart.Text = Get-AegisString 'profile.btn_start'
    $btnStart.Location = New-Object System.Drawing.Point(830, 596)
    $btnStart.Size = New-Object System.Drawing.Size(130, 38)
    $btnStart.BackColor = [System.Drawing.Color]::FromArgb(0, 125, 90)
    $btnStart.ForeColor = $colorText
    $btnStart.FlatStyle = 'Flat'
    $btnStart.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnStart)
    $form.AcceptButton = $btnStart
    $form.CancelButton = $btnCancel

    $folderInfo = @(Get-AegisUserFolderRelocationInfo)
    foreach ($folder in $folderInfo) {
        $status = if ($folder.IsLocked) { Get-AegisString 'profile.status_onedrive' } elseif ($folder.Exists) { Get-AegisString 'profile.status_available' } else { Get-AegisString 'profile.status_missing' }
        $rowIndex = $grid.Rows.Add($false, $folder.DisplayName, $folder.CurrentPath, '', $status)
        $row = $grid.Rows[$rowIndex]
        $row.Tag = $folder
        if ($folder.IsLocked) {
            $row.Cells['Selected'].ReadOnly = $true
            $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::Salmon
        } elseif (-not $folder.Exists) {
            $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::Khaki
        }
    }

    $getSelectedRows = {
        $selected = [System.Collections.Generic.List[object]]::new()
        foreach ($row in $grid.Rows) {
            $isSelected = $false
            try { $isSelected = [Convert]::ToBoolean($row.Cells['Selected'].Value) } catch { }
            if ($isSelected) { $selected.Add($row) }
        }
        return $selected.ToArray()
    }

    $updateTargets = {
        $basePath = $txtDestination.Text.Trim()
        foreach ($row in $grid.Rows) {
            $folder = $row.Tag
            $row.Cells['TargetPath'].Value = if ([string]::IsNullOrWhiteSpace($basePath)) { '' } else { Join-Path $basePath $folder.DefaultName }
            $row.Cells['Selected'].ReadOnly = $folder.IsLocked -or (-not $folder.Exists -and $rbMoveAndRegister.Checked)
            if ($row.Cells['Selected'].ReadOnly -and -not $rbRegisterOnly.Checked) {
                $row.Cells['Selected'].Value = $false
            }
        }

        $verificationEnabled = $rbMoveAndRegister.Checked
        foreach ($control in @($rbFast, $rbSimulation, $rbDeep)) { $control.Enabled = $verificationEnabled }
        $lblVerify.ForeColor = if ($verificationEnabled) { [System.Drawing.Color]::Silver } else { [System.Drawing.Color]::Gray }

        $selectedCount = @(& $getSelectedRows).Count
        $actionText = if ($rbRegisterOnly.Checked) { Get-AegisString 'profile.action_short_register' } else { Get-AegisString 'profile.action_short_move' }
        $verificationText = if (-not $verificationEnabled) { Get-AegisString 'profile.verify_short_na' } elseif ($rbDeep.Checked) { Get-AegisString 'profile.verify_short_deep' } elseif ($rbSimulation.Checked) { Get-AegisString 'profile.verify_short_sim' } else { Get-AegisString 'profile.verify_short_fast' }
        
        $lblSummary.Text = Get-AegisString 'profile.gui_summary' $selectedCount $actionText $verificationText
    }

    $btnSelectAll.Add_Click({
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells['Selected'].ReadOnly) { $row.Cells['Selected'].Value = $true }
        }
        & $updateTargets
    })
    $btnSelectNone.Add_Click({
        foreach ($row in $grid.Rows) { $row.Cells['Selected'].Value = $false }
        & $updateTargets
    })
    $btnBrowse.Add_Click({
        $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
        try {
            $dialog.Description = Get-AegisString 'profile.dlg_pick_base'
            if ($dialog.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) { $txtDestination.Text = $dialog.SelectedPath }
        } finally { $dialog.Dispose() }
    })
    $grid.Add_KeyDown({
        param($sender, $e)
        if ($e.KeyCode -eq 'Space') {
            $e.SuppressKeyPress = $true
            foreach ($row in $sender.SelectedRows) {
                if (-not $row.Cells['Selected'].ReadOnly) {
                    $curr = $false
                    try { $curr = [Convert]::ToBoolean($row.Cells['Selected'].Value) } catch {}
                    $row.Cells['Selected'].Value = -not $curr
                }
            }
            & $updateTargets
        }
    })
    $txtDestination.Add_TextChanged({ & $updateTargets })
    $rbMoveAndRegister.Add_CheckedChanged({ & $updateTargets })
    $rbRegisterOnly.Add_CheckedChanged({ & $updateTargets })
    foreach ($radio in @($rbFast, $rbSimulation, $rbDeep)) { $radio.Add_CheckedChanged({ & $updateTargets }) }
    $grid.Add_CurrentCellDirtyStateChanged({
        if ($grid.IsCurrentCellDirty) { $grid.CommitEdit([System.Windows.Forms.DataGridViewDataErrorContexts]::Commit) }
    })
    $grid.Add_CellValueChanged({ & $updateTargets })

    $btnStart.Add_Click({
        $grid.EndEdit()
        $selectedRows = @(& $getSelectedRows)
        if ($selectedRows.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_select_one'), (Get-AegisString 'profile.title_select_one'), 0, 48) | Out-Null
            return
        }
        if ([string]::IsNullOrWhiteSpace($txtDestination.Text) -or -not (Test-Path -LiteralPath $txtDestination.Text -PathType Container)) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_dest_required'), (Get-AegisString 'profile.title_dest_required'), 0, 48) | Out-Null
            return
        }

        $destinationFull = (Get-Item -LiteralPath $txtDestination.Text -ErrorAction Stop).FullName.TrimEnd('\')
        $profileFull = (Get-Item -LiteralPath $env:USERPROFILE -ErrorAction Stop).FullName.TrimEnd('\')
        if ($destinationFull.Equals($profileFull, [StringComparison]::OrdinalIgnoreCase) -or $destinationFull.StartsWith($profileFull + '\', [StringComparison]::OrdinalIgnoreCase)) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_dest_inside_profile'), (Get-AegisString 'profile.title_dest_invalid'), 0, 16) | Out-Null
            return
        }

        $actionType = if ($rbRegisterOnly.Checked) { 'RegisterOnly' } else { 'MoveAndRegister' }
        $verificationMode = if ($rbDeep.Checked) { 'Deep' } elseif ($rbSimulation.Checked) { 'Simulation' } else { 'Fast' }
        $selectedNames = @($selectedRows | ForEach-Object { $_.Tag.Name })

        foreach ($row in $selectedRows) {
            $folder = $row.Tag
            $targetPath = Join-Path $destinationFull $folder.DefaultName
            if ($actionType -eq 'MoveAndRegister' -and -not $folder.Exists) {
                [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_source_missing' $folder.DisplayName), (Get-AegisString 'profile.title_source_unavailable'), 0, 16) | Out-Null
                return
            }
            if ($actionType -eq 'RegisterOnly' -and -not (Test-Path -LiteralPath $targetPath -PathType Container)) {
                [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_register_target_missing' $targetPath), (Get-AegisString 'profile.title_dest_incomplete'), 0, 16) | Out-Null
                return
            }
            if ($actionType -eq 'MoveAndRegister' -and (Test-Path -LiteralPath $targetPath -PathType Container)) {
                $existingItem = Get-ChildItem -LiteralPath $targetPath -Force -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($existingItem) {
                    [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_dest_not_empty' $folder.DisplayName $targetPath), (Get-AegisString 'profile.title_dest_not_empty'), 0, 16) | Out-Null
                    return
                }
            }
        }

        $confirmationText = if ($actionType -eq 'RegisterOnly') {
            Get-AegisString 'profile.msg_confirm_register' $selectedNames.Count
        } else {
            Get-AegisString 'profile.msg_confirm_move' $selectedNames.Count
        }
        $confirmation = [System.Windows.Forms.MessageBox]::Show($confirmationText, (Get-AegisString 'profile.title_confirm'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
        if ($confirmation -ne [System.Windows.Forms.DialogResult]::Yes) { return }

        $form.Tag = [PSCustomObject]@{
            Destination = $destinationFull
            SelectedNames = $selectedNames
            ActionType = $actionType
            VerificationMode = $verificationMode
        }
        $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $form.Close()
    })

    & $updateTargets
    Set-AegisWindowTheme -Form $form
    $dialogResult = $form.ShowDialog()
    $configuration = $form.Tag
    $form.Dispose()
    if ($dialogResult -ne [System.Windows.Forms.DialogResult]::OK -or -not $configuration) { return }

    Clear-Host
    Write-Host (Get-AegisString 'profile.gui_validated') -ForegroundColor Cyan
    try {
        $result = Move-UserProfileFolders -NewBasePath $configuration.Destination -SelectedFolderNames $configuration.SelectedNames `
            -ActionType $configuration.ActionType -VerificationMode $configuration.VerificationMode `
            -SkipConfirmation -NoPause -Confirm:$false
        if (-not $result) { return }

        $message = Get-AegisString 'profile.gui_result_msg' $result.Message $result.Destination $result.CompletedCount $result.SelectedCount
        switch ($result.Status) {
            'Completed' { [System.Windows.Forms.MessageBox]::Show($message, (Get-AegisString 'profile.title_completed'), 0, 64) | Out-Null }
            'Simulated' { [System.Windows.Forms.MessageBox]::Show($result.Message, (Get-AegisString 'profile.title_simulated'), 0, 64) | Out-Null }
            'Partial' { [System.Windows.Forms.MessageBox]::Show($message, (Get-AegisString 'profile.title_partial'), 0, 48) | Out-Null }
            default { [System.Windows.Forms.MessageBox]::Show($message, (Get-AegisString 'profile.title_error'), 0, 16) | Out-Null }
        }
    } catch {
        Write-Log -LogLevel ERROR -Message "REUBICACION GUI: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_gui_error' $_.Exception.Message), (Get-AegisString 'profile.title_error'), 0, 16) | Out-Null
    }
}

function Move-UserProfileFolders {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param(
        [string]$NewBasePath,

        [string[]]$SelectedFolderNames,

        [ValidateSet('Prompt', 'MoveAndRegister', 'RegisterOnly')]
        [string]$ActionType = 'Prompt',

        [ValidateSet('Prompt', 'Fast', 'Simulation', 'Deep')]
        [string]$VerificationMode = 'Prompt',

        [switch]$SkipConfirmation,

        [switch]$NoPause
    )

    Write-Log -LogLevel INFO -Message "Usuario entro al Modulo de Reubicacion de Carpetas de Usuario."

    # --- UTILIDAD PARA MANTENER LA CONSOLA VISIBLE ---
    if (-not ([System.Management.Automation.PSTypeName]'Win32ConsoleUtils').Type) {
        try {
            Add-Type -TypeDefinition @"
            using System;
            using System.Runtime.InteropServices;
            public class Win32ConsoleUtils {
                [DllImport("kernel32.dll")]
                public static extern IntPtr GetConsoleWindow();
                
                [DllImport("user32.dll")]
                public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
                
                [DllImport("user32.dll")]
                public static extern bool SetForegroundWindow(IntPtr hWnd);

                [DllImport("user32.dll", SetLastError = true)]
                public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

                public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
                public static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);
                public const uint SWP_NOSIZE = 0x0001;
                public const uint SWP_NOMOVE = 0x0002;
                public const uint SWP_SHOWWINDOW = 0x0040;
                public const int SW_RESTORE = 9;
            }
"@ -ErrorAction Stop
        } catch {
            Write-Log -LogLevel WARN -Message "REUBICACION: No se pudo compilar Win32ConsoleUtils: $($_.Exception.Message)"
        }
    }

    if (-not ([System.Management.Automation.PSTypeName]'AegisKnownFolderApi').Type) {
        try {
            Add-Type -TypeDefinition @"
            using System;
            using System.Runtime.InteropServices;
            public class AegisKnownFolderApi {
                [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
                public static extern int SHSetKnownFolderPath(ref Guid rfid, uint dwFlags, IntPtr hToken, string pszPath);
            }
"@ -ErrorAction Stop
        } catch {
            Write-Log -LogLevel WARN -Message "REUBICACION: No se pudo compilar AegisKnownFolderApi: $($_.Exception.Message)"
        }
    }

    $folderMappings = @{
        'Escritorio' = @{ DisplayName = (Get-AegisString 'profile.folder_desktop'); RegValue = 'Desktop'; LocalGuidValue = '{754AC886-DF64-4CBA-86B5-F7FBF4FBCEF5}'; KnownFolderId = 'B4BFCC3A-DB2C-424C-B029-7FE99A87C641'; DefaultName = 'Desktop' }
        'Documentos' = @{ DisplayName = (Get-AegisString 'profile.folder_documents'); RegValue = 'Personal'; LocalGuidValue = '{F42EE2D3-909F-4907-8871-4C22FC0BF756}'; KnownFolderId = 'FDD39AD0-238F-46AF-ADB4-6C85480369C7'; DefaultName = 'Documents' }
        'Descargas'  = @{ DisplayName = (Get-AegisString 'profile.folder_downloads'); RegValue = '{374DE290-123F-4565-9164-39C4925E467B}'; LocalGuidValue = '{7D83EE9B-2244-4E70-B1F5-5393042AF1E4}'; KnownFolderId = '374DE290-123F-4565-9164-39C4925E467B'; DefaultName = 'Downloads' }
        'Musica'     = @{ DisplayName = (Get-AegisString 'profile.folder_music'); RegValue = 'My Music'; LocalGuidValue = '{A0C69A99-21C8-4671-8703-7934162FCF1D}'; KnownFolderId = '4BD8D571-6D19-48D3-BE97-422220080E43'; DefaultName = 'Music' }
        'Imagenes'   = @{ DisplayName = (Get-AegisString 'profile.folder_pictures'); RegValue = 'My Pictures'; LocalGuidValue = '{0DDD015D-B06C-45D5-8C4C-F59713854639}'; KnownFolderId = '33E28130-4E1E-4676-835A-98395C3BC3BB'; DefaultName = 'Pictures' }
        'Videos'     = @{ DisplayName = (Get-AegisString 'profile.folder_videos'); RegValue = 'My Video'; LocalGuidValue = '{35286A68-3C57-41A1-BBB1-0EAE73D76C95}'; KnownFolderId = '18989B1D-99B5-455B-841C-AB7C74E4DDFC'; DefaultName = 'Videos' }
    }
    $registryPath = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
    $legacyShellFoldersPath = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders"

    if ([string]::IsNullOrWhiteSpace($NewBasePath)) {
        Write-Host (Get-AegisString 'profile.console_step1') -ForegroundColor Yellow
        Write-Host (Get-AegisString 'profile.console_step1_example') -ForegroundColor Gray
        $NewBasePath = Select-PathDialog -DialogType Folder -Title (Get-AegisString 'profile.dlg_pick_base_console')
    }
    
    if ([string]::IsNullOrWhiteSpace($NewBasePath)) {
        Write-Warning (Get-AegisString 'profile.warn_cancelled_no_dest')
        if (-not $NoPause) { Start-Sleep -Seconds 2 }
        return $null
    }

    $newBasePath = (Get-Item -LiteralPath $NewBasePath -ErrorAction Stop).FullName
    
    $currentUserProfilePath = (Get-Item -LiteralPath $env:USERPROFILE -ErrorAction Stop).FullName.TrimEnd('\')
    $newBaseFullPath = (Get-Item -LiteralPath $newBasePath -ErrorAction Stop).FullName.TrimEnd('\')
    if ($newBaseFullPath.Equals($currentUserProfilePath, [System.StringComparison]::OrdinalIgnoreCase) -or
        $newBaseFullPath.StartsWith($currentUserProfilePath + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
         throw (Get-AegisString 'profile.err_dest_inside_profile' $currentUserProfilePath)
    }

    # --- NUEVO: ANALISIS INTELIGENTE DE RUTAS Y ONEDRIVE ---
    $selectableFolders = $folderMappings.Keys | Sort-Object
    $folderItems = @()
    $hasOneDriveLocks = $false

    foreach ($folderName in $selectableFolders) {
        $regName = $folderMappings[$folderName].RegValue
        $currentPathRaw = (Get-ItemProperty -Path $registryPath -Name $regName -ErrorAction SilentlyContinue).($regName)
        $currentPathExpanded = try { [Environment]::ExpandEnvironmentVariables($currentPathRaw) } catch { $currentPathRaw }
        
        # Deteccion de seguridad: Comprobar si OneDrive controla la carpeta
        $isOneDriveLocked = [bool]($currentPathExpanded -match '\\OneDrive(?:\s*-\s*[^\\]+)?(?:\\|$)')
        if ($isOneDriveLocked) { $hasOneDriveLocks = $true }

        $folderItems += [PSCustomObject]@{
            Name        = $folderName
            DisplayName = $folderMappings[$folderName].DisplayName
            Selected    = [bool]($SelectedFolderNames -and $folderName -in $SelectedFolderNames)
            Path        = $currentPathExpanded
            IsLocked    = $isOneDriveLocked
        }
    }

    # --- MENU DE SELECCION (respaldo para invocaciones sin GUI) ---
    if (-not $SelectedFolderNames) {
        $choice = ''
        $lastFolderIdx = 0
        while ($choice -ne 'CONTINUE' -and $choice -ne 'BACK') {
            Clear-Host
            Write-AegisMenuHeading -Title (Get-AegisString 'profile.menu_heading_title') -Parent @((Get-AegisString 'profile.menu_parent_1'), (Get-AegisString 'profile.menu_parent_2'))
            Write-Host (Get-AegisString 'profile.console_new_base' $newBasePath) -ForegroundColor Yellow

            $selectedCount = @($folderItems | Where-Object { $_.Selected }).Count
            if ($selectedCount -gt 0) {
                Write-Host (Get-AegisString 'profile.console_selected_count' $selectedCount) -ForegroundColor Cyan
            }
            if ($hasOneDriveLocks) {
                Write-Host (Get-AegisString 'profile.onedrive_warn_hdr') -ForegroundColor DarkYellow
                Write-Host (Get-AegisString 'profile.onedrive_warn_1') -ForegroundColor Gray
                Write-Host (Get-AegisString 'profile.onedrive_warn_2') -ForegroundColor Gray
                Write-Host (Get-AegisString 'profile.onedrive_warn_3') -ForegroundColor Gray
                Write-Host (Get-AegisString 'profile.onedrive_warn_4') -ForegroundColor Gray
                Write-Host (Get-AegisString 'profile.onedrive_warn_5') -ForegroundColor Gray
            }
            Write-Host ""

            $folderMenuItems = [System.Collections.Generic.List[hashtable]]::new()
            $enabledMap = @{}
            $enabledCursor = 0
            for ($i = 0; $i -lt $folderItems.Count; $i++) {
                $item = $folderItems[$i]
                if ($item.IsLocked) {
                    $folderMenuItems.Add(@{
                        Value    = "LOCKED:$i"
                        Label    = (Get-AegisString 'profile.menu_item_locked' ("{0,-12}" -f $item.DisplayName))
                        Color    = 'Red'
                        Disabled = $true
                    })
                } else {
                    $status = if ($item.Selected) { "[X]" } else { "[ ]" }
                    $folderMenuItems.Add(@{
                        Value = "TOGGLE:$i"
                        Label = (Get-AegisString 'profile.menu_item_folder' $status ("{0,-12}" -f $item.DisplayName) $item.Path)
                        Color = if ($item.Selected) { 'Green' } else { 'White' }
                    })
                    $enabledMap[$i] = $enabledCursor
                    $enabledCursor++
                }
            }
            $folderMenuItems.Add(@{ Type = 'Blank' })
            $folderMenuItems.Add(@{ Type = 'Header'; Text = (Get-AegisString 'profile.menu_actions_hdr'); Color = 'Yellow' })
            $folderMenuItems.Add(@{ Value = 'CONTINUE'; Label = (Get-AegisString 'profile.menu_continue' $selectedCount); Color = 'Green' })
            $folderMenuItems.Add(@{ Value = 'ALL';      Label = (Get-AegisString 'profile.menu_mark_all'); Color = 'Cyan' })
            $folderMenuItems.Add(@{ Value = 'NONE';     Label = (Get-AegisString 'profile.menu_unmark_all'); Color = 'Gray' })

            $choice = [string](Show-AegisConsoleMenu -Items $folderMenuItems.ToArray() -AllowBack -BackValue 'BACK' -DefaultIndex $lastFolderIdx)

            if ($choice -match '^TOGGLE:(\d+)$') {
                $index = [int]$Matches[1]
                $folderItems[$index].Selected = -not $folderItems[$index].Selected
                if ($enabledMap.ContainsKey($index)) { $lastFolderIdx = $enabledMap[$index] }
            }
            elseif ($choice -eq 'ALL') {
                $folderItems | Where-Object { -not $_.IsLocked } | ForEach-Object { $_.Selected = $true }
                $lastFolderIdx = $enabledCursor + 1
            }
            elseif ($choice -eq 'NONE') {
                $folderItems.ForEach({$_.Selected = $false})
                $lastFolderIdx = $enabledCursor + 2
            }
        }

        if ($choice -eq 'BACK') {
            Write-Host (Get-AegisString 'profile.console_cancelled_user') -ForegroundColor Yellow
            if (-not $NoPause) { Start-Sleep -Seconds 2 }
            return $null
        }
    } else {
        $unknownFolders = @($SelectedFolderNames | Where-Object { $_ -notin $folderMappings.Keys })
        if ($unknownFolders.Count -gt 0) {
            throw (Get-AegisString 'profile.err_unknown_folders' ($unknownFolders -join ', '))
        }
        $lockedSelections = @($folderItems | Where-Object { $_.Selected -and $_.IsLocked })
        if ($lockedSelections.Count -gt 0) {
            throw (Get-AegisString 'profile.err_onedrive_locked' (($lockedSelections | ForEach-Object { $_.DisplayName }) -join ', '))
        }
    }

    $foldersToProcess = @($folderItems | Where-Object { $_.Selected })
    if ($foldersToProcess.Count -eq 0) {
        throw (Get-AegisString 'profile.err_no_folders_selected')
    }

    # Resolver la accion antes de validar rutas: Solo Registro no requiere que el origen siga presente.
    $actionType = $ActionType
    if ($actionType -eq 'Prompt') {
        Write-Host (Get-AegisString 'profile.console_action_hdr') -ForegroundColor Cyan
        $actionChoice = [string](Show-AegisConsoleMenu -Items @(
            @{ Value = 'MoveAndRegister'; Label = (Get-AegisString 'profile.menu_action_move_register'); Color = 'Green' }
            @{ Value = 'RegisterOnly';    Label = (Get-AegisString 'profile.menu_action_register_only'); Color = 'Yellow' }
        ) -AllowBack -BackValue 'BACK')
        if ($actionChoice -notin @('MoveAndRegister', 'RegisterOnly')) { return $null }
        $actionType = $actionChoice
    }

    foreach ($folder in $foldersToProcess) {
        if ([string]::IsNullOrWhiteSpace([string]$folder.Path)) {
            if ($actionType -eq 'MoveAndRegister') { throw (Get-AegisString 'profile.err_resolve_source' $folder.DisplayName) }
            continue
        }
        $sourceFull = [System.IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables([string]$folder.Path)).TrimEnd('\')
        $targetFull = [System.IO.Path]::GetFullPath((Join-Path $newBaseFullPath $folderMappings[$folder.Name].DefaultName)).TrimEnd('\')
        $pathsOverlap = $sourceFull.Equals($targetFull, [StringComparison]::OrdinalIgnoreCase) -or
            $sourceFull.StartsWith($targetFull + '\', [StringComparison]::OrdinalIgnoreCase) -or
            $targetFull.StartsWith($sourceFull + '\', [StringComparison]::OrdinalIgnoreCase)
        if ($pathsOverlap) {
            throw (Get-AegisString 'profile.err_paths_overlap' $folder.DisplayName)
        }
    }

    # Preflight global antes de cerrar Explorer o modificar alguna ruta.
    foreach ($folder in $foldersToProcess) {
        $targetPath = Join-Path $newBaseFullPath $folderMappings[$folder.Name].DefaultName
        if ($actionType -eq 'MoveAndRegister') {
            if (-not (Test-Path -LiteralPath $folder.Path -PathType Container)) {
                throw (Get-AegisString 'profile.err_source_missing' $folder.DisplayName $folder.Path)
            }
            if (Test-Path -LiteralPath $targetPath -PathType Container) {
                $existingTargetItem = Get-ChildItem -LiteralPath $targetPath -Force -ErrorAction Stop | Select-Object -First 1
                if ($existingTargetItem) { throw (Get-AegisString 'profile.err_target_not_empty' $folder.DisplayName $targetPath) }
            }
        } elseif (-not (Test-Path -LiteralPath $targetPath -PathType Container)) {
            throw (Get-AegisString 'profile.err_register_target_missing' $folder.DisplayName $targetPath)
        }
    }

    # --- CALCULO DE ESPACIO AUTOMATICO ---
    if ($actionType -eq 'MoveAndRegister') {
        Clear-Host
        Write-Host (Get-AegisString 'profile.console_calculating_space') -ForegroundColor Yellow
        $totalRequiredBytes = 0
        foreach ($folder in $foldersToProcess) {
            try {
                $size = (Get-AegisRelocationFilesSafe -RootPath $folder.Path | Measure-Object -Property Length -Sum).Sum
                $totalRequiredBytes += [long]$size
            } catch {
                Write-Warning (Get-AegisString 'profile.warn_calc_partial' $folder.Path $_.Exception.Message)
            }
        }

        try {
            $destDrive = Split-Path $newBasePath -Qualifier
            $volumeInfo = Get-Volume | Where-Object { ($_.DriveLetter + ":") -eq $destDrive }
            if (-not $volumeInfo -or $null -eq $volumeInfo.SizeRemaining) { throw (Get-AegisString 'profile.err_free_space_unavail') }
            $freeSpaceBytes = [long]$volumeInfo.SizeRemaining
        } catch {
            throw (Get-AegisString 'profile.err_check_free_space' $_.Exception.Message)
        }

        $reqGB = [math]::Round($totalRequiredBytes / 1GB, 2)
        $freeGB = [math]::Round($freeSpaceBytes / 1GB, 2)

        if ($totalRequiredBytes -gt $freeSpaceBytes) {
            throw (Get-AegisString 'profile.err_insufficient_space' $reqGB $freeGB)
        } else {
            Write-Host (Get-AegisString 'profile.console_space_ok') -ForegroundColor Green
            Write-Host (Get-AegisString 'profile.console_space_detail' $reqGB $freeGB) -ForegroundColor Gray
        }
    } else {
        Write-Host (Get-AegisString 'profile.console_register_only_space') -ForegroundColor Cyan
    }

    $verificationMode = $VerificationMode
    if ($actionType -eq 'MoveAndRegister' -and $verificationMode -eq 'Prompt') {
        Write-Host (Get-AegisString 'profile.console_verify_hdr') -ForegroundColor Yellow
        $verifyChoice = [string](Show-AegisConsoleMenu -Items @(
            @{ Value = 'Fast';       Label = (Get-AegisString 'profile.menu_verify_fast'); Color = 'Green' }
            @{ Value = 'Simulation'; Label = (Get-AegisString 'profile.menu_verify_sim'); Color = 'Cyan' }
            @{ Value = 'Deep';       Label = (Get-AegisString 'profile.menu_verify_deep'); Color = 'Yellow' }
        ))
        $verificationMode = if ($verifyChoice -in @('Fast', 'Simulation', 'Deep')) { $verifyChoice } else { 'Fast' }
    } elseif ($actionType -eq 'RegisterOnly') {
        $verificationMode = 'Fast'
    } elseif ($verificationMode -eq 'Prompt') {
        $verificationMode = 'Fast'
    }

    if ($verificationMode -eq 'Simulation') {
        Write-Host (Get-AegisString 'profile.console_sim_start') -ForegroundColor Cyan
        foreach ($folder in $foldersToProcess) {
            $dest = Join-Path $newBasePath $folderMappings[$folder.Name].DefaultName
            $previewResult = Invoke-AegisNativeProcess -FilePath 'robocopy.exe' `
                -ArgumentList @($folder.Path, $dest, '/L', '/E', '/XJ', '/NP', '/NJH', '/NJS') `
                -TimeoutSeconds 43200 -ValidExitCodes @(0,1,2,3,4,5,6,7) -StreamOutput -NoThrow
            if (-not $previewResult.Succeeded) {
                throw (Get-AegisString 'profile.err_sim_failed' $folder.DisplayName $previewResult.ExitCode)
            }
        }
        Write-Host (Get-AegisString 'profile.console_sim_done') -ForegroundColor Yellow
        if ($NoPause) {
            $simulationChoice = [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'profile.msg_sim_proceed'), (Get-AegisString 'profile.title_simulated'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question)
            if ($simulationChoice -ne [System.Windows.Forms.DialogResult]::Yes) {
                return [PSCustomObject]@{ Status='Simulated'; Message=(Get-AegisString 'profile.res_sim_no_changes'); Destination=$newBasePath; SelectedCount=$foldersToProcess.Count }
            }
        } elseif (-not (Test-AegisYesResponse (Read-Host (Get-AegisString 'profile.prompt_sim_proceed_yn')))) {
            return $null
        }
        $verificationMode = 'Fast'
    }

    if (-not $SkipConfirmation) {
        Write-Host ""
        Write-Warning (Get-AegisString 'profile.warn_closing_explorer')
        $confirmation = Read-Host (Get-AegisString 'profile.prompt_confirm_start')
        if (-not (Test-AegisYesResponse $confirmation)) { return $null }
    }

    if (-not $PSCmdlet.ShouldProcess(($foldersToProcess.Name -join ', '), (Get-AegisString 'profile.should_relocate' $newBasePath))) {
        return
    }

    $relocationJournal = New-AegisOperationJournal -Module 'ReubicacionPerfil' -Action 'RelocateKnownFolders' -Targets @($foldersToProcess | ForEach-Object {
        [ordered]@{ Name=$_.Name; Source=$_.Path; Destination=(Join-Path $newBasePath $folderMappings[$_.Name].DefaultName) }
    }) -Metadata @{ ActionType=$actionType; Verification=$verificationMode }
    $relocationResults = [System.Collections.Generic.List[object]]::new()

    # --- [SEGURIDAD] CERRAR EXPLORER Y FORZAR VISIBILIDAD ---
    Write-Host (Get-AegisString 'profile.console_closing_explorer') -ForegroundColor Yellow
    Stop-Process -Name "explorer" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    
    try {
        $hWnd = [Win32ConsoleUtils]::GetConsoleWindow()
        if ($hWnd -ne [IntPtr]::Zero) {
            [void][Win32ConsoleUtils]::ShowWindow($hWnd, [Win32ConsoleUtils]::SW_RESTORE)
            [Win32ConsoleUtils]::SetWindowPos($hWnd, [Win32ConsoleUtils]::HWND_TOPMOST, 0, 0, 0, 0, ([Win32ConsoleUtils]::SWP_NOMOVE -bor [Win32ConsoleUtils]::SWP_NOSIZE -bor [Win32ConsoleUtils]::SWP_SHOWWINDOW)) | Out-Null
            [Win32ConsoleUtils]::SetForegroundWindow($hWnd) | Out-Null
        }
    } catch {
        Write-Log -LogLevel WARN -Message "REUBICACION: No se pudo traer la consola al frente: $($_.Exception.Message)"
    }

    $globalSuccess = $true

    try {
    foreach ($op in $foldersToProcess) {
        $regName = $folderMappings[$op.Name].RegValue
        $srcPath = $op.Path
        
        if ($actionType -eq 'MoveAndRegister' -and -not (Test-Path -LiteralPath $srcPath -PathType Container)) {
            Write-Warning (Get-AegisString 'profile.warn_source_missing_disk' $srcPath)
            $globalSuccess = $false
            $relocationResults.Add([ordered]@{ Name=$op.Name; Status='SourceMissing'; Source=$srcPath })
            continue
        }

        $destPath = Join-Path $newBasePath $folderMappings[$op.Name].DefaultName

        Write-Host (Get-AegisString 'profile.console_processing' $op.DisplayName) -ForegroundColor Cyan

        if ($actionType -eq 'RegisterOnly' -and -not (Test-Path -LiteralPath $destPath -PathType Container)) {
            Write-Error (Get-AegisString 'profile.err_dest_missing_runtime' $destPath)
            $globalSuccess = $false
            continue
        }
        if ($actionType -eq 'MoveAndRegister' -and (Test-Path -LiteralPath $destPath -PathType Container)) {
            $existingDestinationItems = @(Get-ChildItem -LiteralPath $destPath -Force -ErrorAction Stop | Select-Object -First 1)
            if ($existingDestinationItems.Count -gt 0) {
                Write-Error (Get-AegisString 'profile.err_dest_not_empty_runtime' $destPath)
                $globalSuccess = $false
                continue
            }
        }
        if (-not (Test-Path -LiteralPath $destPath)) { New-Item -Path $destPath -ItemType Directory -Force | Out-Null }

        $filesMoved = $true
        if ($actionType -eq 'MoveAndRegister') {
            $logDir = Join-Path (Split-Path -Parent $PSScriptRoot) "Logs"
            if (-not (Test-Path $logDir)) { New-Item -Path $logDir -ItemType Directory -Force | Out-Null }
            $logFile = Join-Path $logDir "Move_$($op.Name).log"

            Write-Host (Get-AegisString 'profile.console_safe_move_copy') -ForegroundColor Gray
            $args = @($srcPath, $destPath, '/E', '/XJ', '/COPY:DAT', '/DCOPY:T', '/MT:8', '/R:2', '/W:2', '/NP', "/LOG:$logFile")
            $copyResult = Invoke-AegisNativeProcess -FilePath 'robocopy.exe' -ArgumentList $args -TimeoutSeconds 43200 -ValidExitCodes @(0,1,2,3,4,5,6,7) -NoThrow
            if (-not $copyResult.Succeeded) {
                Write-Error (Get-AegisString 'profile.err_robocopy_copy' $copyResult.ExitCode)
                $filesMoved = $false
                $globalSuccess = $false
                $relocationResults.Add([ordered]@{ Name=$op.Name; Status='CopyFailed'; ExitCode=$copyResult.ExitCode })
                continue
            }

            try {
                $verificationType = if ($verificationMode -eq 'Deep') { 'Deep' } else { 'Fast' }
                Write-Host (Get-AegisString 'profile.console_verifying' $verificationType.ToUpper()) -ForegroundColor Yellow
                $removed = Remove-AegisVerifiedRelocationSources -SourcePath $srcPath -DestinationPath $destPath -VerificationType $verificationType -Confirm:$false
                Write-Host (Get-AegisString 'profile.console_verified_removed' $removed.Count) -ForegroundColor Green
            } catch {
                Write-Warning (Get-AegisString 'profile.warn_verify_remove_failed' $_.Exception.Message)
                $filesMoved = $false
                $globalSuccess = $false
                $relocationResults.Add([ordered]@{ Name=$op.Name; Status='VerificationFailed'; Error=$_.Exception.Message })
            }
        } else {
            if (-not [string]::IsNullOrWhiteSpace([string]$srcPath)) {
                $ini = Join-Path $srcPath "desktop.ini"
                if (Test-Path -LiteralPath $ini) { Copy-Item -LiteralPath $ini -Destination (Join-Path $destPath "desktop.ini") -Force -ErrorAction SilentlyContinue }
            }
        }

        # 3. Actualizar Registro y API SHSetKnownFolderPath (clasico + GUIDs locales Win10/11 + Shell Folders)
        if ($filesMoved) {
            $localGuidName = $folderMappings[$op.Name].LocalGuidValue
            $knownFolderIdStr = $folderMappings[$op.Name].KnownFolderId
            $regBackups = @()
            try {
                $usfKey = Get-Item -LiteralPath $registryPath -ErrorAction Stop
                foreach ($valKey in @($regName, $localGuidName)) {
                    if ([string]::IsNullOrWhiteSpace($valKey)) { continue }
                    $existed = $usfKey.GetValueNames() -contains $valKey
                    $rawVal = if ($existed) { $usfKey.GetValue($valKey, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) } else { $null }
                    $regBackups += [PSCustomObject]@{ Path=$registryPath; Name=$valKey; Existed=$existed; Value=$rawVal; Type='ExpandString' }
                }
                if (Test-Path -LiteralPath $legacyShellFoldersPath) {
                    $sfKey = Get-Item -LiteralPath $legacyShellFoldersPath -ErrorAction Stop
                    $sfExisted = $sfKey.GetValueNames() -contains $regName
                    $sfRawVal = if ($sfExisted) { $sfKey.GetValue($regName, $null) } else { $null }
                    $regBackups += [PSCustomObject]@{ Path=$legacyShellFoldersPath; Name=$regName; Existed=$sfExisted; Value=$sfRawVal; Type='String' }
                }

                # Intentar API oficial SHSetKnownFolderPath primero
                $apiApplied = $false
                if (([System.Management.Automation.PSTypeName]'AegisKnownFolderApi').Type -and $knownFolderIdStr) {
                    try {
                        $kfGuid = [Guid]$knownFolderIdStr
                        $hr = [AegisKnownFolderApi]::SHSetKnownFolderPath([ref]$kfGuid, 0, [IntPtr]::Zero, $destPath)
                        if ($hr -eq 0) { $apiApplied = $true }
                    } catch {
                        Write-Log -LogLevel WARN -Message "REUBICACION: SHSetKnownFolderPath fallo para '$($op.Name)', usando Registro directo: $($_.Exception.Message)"
                    }
                }

                Set-ItemProperty -LiteralPath $registryPath -Name $regName -Value $destPath -Type ExpandString -Force -ErrorAction Stop
                if (-not [string]::IsNullOrWhiteSpace($localGuidName)) {
                    $hasLocalGuid = $usfKey.GetValueNames() -contains $localGuidName
                    if ($hasLocalGuid -or -not $apiApplied) {
                        Set-ItemProperty -LiteralPath $registryPath -Name $localGuidName -Value $destPath -Type ExpandString -Force -ErrorAction Stop
                    }
                }
                if (Test-Path -LiteralPath $legacyShellFoldersPath) {
                    Set-ItemProperty -LiteralPath $legacyShellFoldersPath -Name $regName -Value $destPath -Type String -Force -ErrorAction SilentlyContinue
                }
                Write-Host (Get-AegisString 'profile.console_reg_updated') -ForegroundColor Green
                
                $srcIni = if ([string]::IsNullOrWhiteSpace([string]$srcPath)) { $null } else { Join-Path $srcPath "desktop.ini" }
                $destIni = Join-Path $destPath "desktop.ini"
                if ($srcIni -and (Test-Path -LiteralPath $srcIni) -and (-not (Test-Path -LiteralPath $destIni))) {
                    Copy-Item -LiteralPath $srcIni -Destination $destIni -Force -ErrorAction SilentlyContinue
                }
                
                if (Test-Path -LiteralPath $destIni) {
                    $iniItem = Get-Item -LiteralPath $destIni -Force
                    $iniItem.Attributes = $iniItem.Attributes -bor [System.IO.FileAttributes]::Hidden -bor [System.IO.FileAttributes]::System
                }
                $destDirItem = Get-Item -LiteralPath $destPath -Force
                $destDirItem.Attributes = $destDirItem.Attributes -bor [System.IO.FileAttributes]::ReadOnly
                
                Write-Log -LogLevel ACTION -Message "Registro actualizado para $($op.Name) -> $destPath (API=$apiApplied)"
                $relocationResults.Add([ordered]@{ Name=$op.Name; Status='Completed'; Destination=$destPath })
            } catch {
                Write-Error (Get-AegisString 'profile.err_reg_update' $_)
                $globalSuccess = $false
                if ($actionType -eq 'MoveAndRegister' -and (Test-Path -LiteralPath $destPath)) {
                    Write-Warning (Get-AegisString 'profile.warn_rollback_start')
                    if (-not (Test-Path -LiteralPath $srcPath)) { New-Item -Path $srcPath -ItemType Directory -Force | Out-Null }
                    $rollbackArgs = @($destPath, $srcPath, '/MOVE', '/E', '/XJ', '/COPY:DAT', '/DCOPY:T', '/R:2', '/W:2', '/NP')
                    $rollbackProc = Invoke-AegisNativeProcess -FilePath 'robocopy.exe' -ArgumentList $rollbackArgs -TimeoutSeconds 43200 -ValidExitCodes @(0,1,2,3,4,5,6,7) -NoThrow
                    if (-not $rollbackProc.Succeeded) {
                        Write-Error (Get-AegisString 'profile.err_rollback_failed' $rollbackProc.ExitCode)
                    }
                }
                foreach ($rb in $regBackups) {
                    if ($rb.Existed) {
                        Set-ItemProperty -LiteralPath $rb.Path -Name $rb.Name -Value $rb.Value -Type $rb.Type -Force -ErrorAction SilentlyContinue
                    } else {
                        Remove-ItemProperty -LiteralPath $rb.Path -Name $rb.Name -Force -ErrorAction SilentlyContinue
                    }
                }
                $relocationResults.Add([ordered]@{ Name=$op.Name; Status='RegistryFailed'; Error=$_.Exception.Message })
            }
        }
    }
    } catch {
        $globalSuccess = $false
        $relocationResults.Add([ordered]@{ Status='UnhandledFailure'; Error=$_.Exception.Message })
        Write-Log -LogLevel ERROR -Message "REUBICACION: Fallo no controlado: $($_.Exception.Message)"
    } finally {
        try {
            $hWnd = [Win32ConsoleUtils]::GetConsoleWindow()
            if ($hWnd -ne [IntPtr]::Zero) {
                [Win32ConsoleUtils]::SetWindowPos($hWnd, [Win32ConsoleUtils]::HWND_NOTOPMOST, 0, 0, 0, 0, ([Win32ConsoleUtils]::SWP_NOMOVE -bor [Win32ConsoleUtils]::SWP_NOSIZE -bor [Win32ConsoleUtils]::SWP_SHOWWINDOW)) | Out-Null
            }
        } catch {}
        Write-Host (Get-AegisString 'profile.console_restoring_desktop') -ForegroundColor Yellow
        Start-Sleep -Seconds 1
        Invoke-ExplorerRestart -Confirm:$false
    }

    $completedRelocations = @($relocationResults | Where-Object { $_.Status -eq 'Completed' }).Count
    $relocationStatus = if ($globalSuccess) { 'Completed' } elseif ($completedRelocations -gt 0) { 'Partial' } else { 'Failed' }
    [void](Complete-AegisOperationJournal -Journal $relocationJournal -Status $relocationStatus -Results @($relocationResults))

    if (-not $globalSuccess) {
        Write-Warning (Get-AegisString 'profile.warn_ended_errors')
    } else {
        Write-Host (Get-AegisString 'profile.console_completed') -ForegroundColor Green
    }

    if (-not $NoPause) {
        Write-Host ""
        Read-Host (Get-AegisString 'common.press_enter_back') | Out-Null
    }
    return [PSCustomObject]@{
        Status = $relocationStatus
        Message = if ($globalSuccess) { Get-AegisString 'profile.res_completed' } else { Get-AegisString 'profile.res_partial' }
        Destination = $newBasePath
        SelectedCount = $foldersToProcess.Count
        CompletedCount = $completedRelocations
        Results = @($relocationResults)
    }
}
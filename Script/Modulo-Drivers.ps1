# =================================================================
#  Modulo-Drivers
#
#  CONTENIDO   : Show-DriverMenu
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                      : registro de eventos en el log de la suite
#    - Invoke-AegisNativeProcess      : ejecucion controlada de procesos nativos (wevtutil, dism, robocopy, etc.)
#    - New-AegisOperationJournal      : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal : cierra y guarda la bitacora de una operacion
#
#  CARGA       : . "$PSScriptRoot\Modulo-Drivers.ps1"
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

function Show-DriverMenu {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    # --- 1. CONFIGURACION DEL FORMULARIO ---
    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisString 'drivers.form_title'
    $form.Size = New-Object System.Drawing.Size(1050, 750)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $form.ForeColor = [System.Drawing.Color]::White

    # --- 2. PANEL SUPERIOR (FILTROS) ---
    $lblInfo = New-Object System.Windows.Forms.Label
    $lblInfo.Text = Get-AegisString 'drivers.lbl_store'
    $lblInfo.Location = New-Object System.Drawing.Point(20, 15)
    $lblInfo.AutoSize = $true
    $lblInfo.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($lblInfo)

    $lblSearch = New-Object System.Windows.Forms.Label
    $lblSearch.Text = Get-AegisString 'drivers.lbl_filter'
    $lblSearch.Location = New-Object System.Drawing.Point(350, 23)
    $lblSearch.AutoSize = $true
    $lblSearch.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($lblSearch)

    $txtSearch = New-Object System.Windows.Forms.TextBox
    $txtSearch.Location = New-Object System.Drawing.Point(410, 20)
    $txtSearch.Width = 300
    $txtSearch.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $txtSearch.ForeColor = [System.Drawing.Color]::Yellow
    $txtSearch.BorderStyle = "FixedSingle"
    $form.Controls.Add($txtSearch)

    $chkShowMS = New-Object System.Windows.Forms.CheckBox
    $chkShowMS.Text = Get-AegisString 'drivers.chk_show_ms'
    $chkShowMS.Location = New-Object System.Drawing.Point(730, 20)
    $chkShowMS.AutoSize = $true
    $chkShowMS.ForeColor = [System.Drawing.Color]::Silver
    $form.Controls.Add($chkShowMS)

    $btnRefresh = New-Object System.Windows.Forms.Button
    $btnRefresh.Text = Get-AegisString 'drivers.btn_refresh'
    $btnRefresh.Location = New-Object System.Drawing.Point(880, 15)
    $btnRefresh.Size = New-Object System.Drawing.Size(130, 30)
    $btnRefresh.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnRefresh.ForeColor = [System.Drawing.Color]::White
    $btnRefresh.FlatStyle = "Flat"
    $form.Controls.Add($btnRefresh)

    # --- 3. DATAGRIDVIEW ---
    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Location = New-Object System.Drawing.Point(20, 60)
    $grid.Size = New-Object System.Drawing.Size(990, 420)
    $grid.BackgroundColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $grid.BorderStyle = "None"
    $grid.GridColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $grid.RowHeadersVisible = $false
    $grid.AllowUserToAddRows = $false
    $grid.SelectionMode = "FullRowSelect"
    $grid.MultiSelect = $true
    $grid.AutoSizeColumnsMode = "Fill"
    
    # Optimizacion grafica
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
    $colCheck.HeaderText = "X"
    $colCheck.Width = 30
    $colCheck.Name = "Check"
    $grid.Columns.Add($colCheck) | Out-Null

    $colInf = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colInf.HeaderText = Get-AegisString 'drivers.col_inf'
    $colInf.Name = "InfName"
    $colInf.Width = 100
    $colInf.ReadOnly = $true
    $grid.Columns.Add($colInf) | Out-Null

    $colProv = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colProv.HeaderText = Get-AegisString 'drivers.col_provider'
    $colProv.Name = "Provider"
    $colProv.Width = 200
    $colProv.ReadOnly = $true
    $grid.Columns.Add($colProv) | Out-Null

    $colClass = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colClass.HeaderText = Get-AegisString 'drivers.col_class'
    $colClass.Name = "Class"
    $colClass.Width = 150
    $colClass.ReadOnly = $true
    $grid.Columns.Add($colClass) | Out-Null

    $colVer = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colVer.HeaderText = Get-AegisString 'drivers.col_version'
    $colVer.Name = "Version"
    $colVer.Width = 100
    $colVer.ReadOnly = $true
    $grid.Columns.Add($colVer) | Out-Null

    $colDate = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colDate.HeaderText = Get-AegisString 'drivers.col_date'
    $colDate.Name = "Date"
    $colDate.Width = 100
    $colDate.ReadOnly = $true
    $grid.Columns.Add($colDate) | Out-Null

    $form.Controls.Add($grid)

    # --- 4. PANEL DE DETALLES ---
    $grpDet = New-Object System.Windows.Forms.GroupBox
    $grpDet.Text = Get-AegisString 'drivers.grp_details'
    $grpDet.ForeColor = [System.Drawing.Color]::Silver
    $grpDet.Location = New-Object System.Drawing.Point(20, 490)
    $grpDet.Size = New-Object System.Drawing.Size(990, 70)
    $form.Controls.Add($grpDet)

    $lblDetailPath = New-Object System.Windows.Forms.Label
    $lblDetailPath.Text = Get-AegisString 'drivers.lbl_detail_prompt'
    $lblDetailPath.Location = New-Object System.Drawing.Point(15, 25)
    $lblDetailPath.AutoSize = $true
    $lblDetailPath.ForeColor = [System.Drawing.Color]::Cyan
    $grpDet.Controls.Add($lblDetailPath)

    # --- 5. BARRA DE ESTADO ---
    $progressBar = New-Object System.Windows.Forms.ProgressBar
    $progressBar.Location = New-Object System.Drawing.Point(20, 570)
    $progressBar.Size = New-Object System.Drawing.Size(990, 12)
    $progressBar.Style = "Continuous"
    $progressBar.Visible = $false
    $form.Controls.Add($progressBar)

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = Get-AegisString 'drivers.status_ready'
    $lblStatus.Location = New-Object System.Drawing.Point(20, 590)
    $lblStatus.AutoSize = $true
    $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
    $form.Controls.Add($lblStatus)

    # --- 6. BOTONES DE ACCION ---
    $btnSelectAll = New-Object System.Windows.Forms.Button
    $btnSelectAll.Text = Get-AegisString 'drivers.btn_select_all'
    $btnSelectAll.Location = New-Object System.Drawing.Point(20, 620)
    $btnSelectAll.Size = New-Object System.Drawing.Size(60, 40)
    $btnSelectAll.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnSelectAll.FlatStyle = "Flat"
    $form.Controls.Add($btnSelectAll)

    $btnBackup = New-Object System.Windows.Forms.Button
    $btnBackup.Text = Get-AegisString 'drivers.btn_export'
    $btnBackup.Location = New-Object System.Drawing.Point(90, 620)
    $btnBackup.Size = New-Object System.Drawing.Size(250, 40)
    $btnBackup.BackColor = [System.Drawing.Color]::SeaGreen
    $btnBackup.ForeColor = [System.Drawing.Color]::White
    $btnBackup.FlatStyle = "Flat"
    $btnBackup.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnBackup)

    $btnRestore = New-Object System.Windows.Forms.Button
    $btnRestore.Text = Get-AegisString 'drivers.btn_restore'
    $btnRestore.Location = New-Object System.Drawing.Point(350, 620)
    $btnRestore.Size = New-Object System.Drawing.Size(250, 40)
    $btnRestore.BackColor = [System.Drawing.Color]::FromArgb(70, 70, 70)
    $btnRestore.ForeColor = [System.Drawing.Color]::White
    $btnRestore.FlatStyle = "Flat"
    $btnRestore.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnRestore)

    $btnDelete = New-Object System.Windows.Forms.Button
    $btnDelete.Text = Get-AegisString 'drivers.btn_delete'
    $btnDelete.Location = New-Object System.Drawing.Point(610, 620)
    $btnDelete.Size = New-Object System.Drawing.Size(200, 40)
    $btnDelete.BackColor = [System.Drawing.Color]::Maroon
    $btnDelete.ForeColor = [System.Drawing.Color]::White
    $btnDelete.FlatStyle = "Flat"
    $btnDelete.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnDelete)

    # Checkbox para Forzar Instalacion
    $chkForce = New-Object System.Windows.Forms.CheckBox
    $chkForce.Text = Get-AegisString 'drivers.chk_force'
    $chkForce.Location = New-Object System.Drawing.Point(830, 620)
    $chkForce.Width = 150
    $chkForce.ForeColor = [System.Drawing.Color]::Salmon
    $form.Controls.Add($chkForce)

    # --- VARIABLES Y CACHE ---
    $driverState = [PSCustomObject]@{ Cache = @() }

    # --- LOGICA: RENDERIZAR GRID (Rapido) ---
    $RenderGrid = {
        $grid.SuspendLayout()
        $grid.Rows.Clear()
        
        $searchTerm = $txtSearch.Text.Trim()
        
        $filtered = $driverState.Cache
        
        # Filtro de Busqueda
        if (-not [string]::IsNullOrWhiteSpace($searchTerm)) {
            $filtered = $filtered | Where-Object {
                ([string]$_.ProviderName).IndexOf($searchTerm, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                ([string]$_.ClassName).IndexOf($searchTerm, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                ([string]$_.Driver).IndexOf($searchTerm, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
            }
        }

        # Filtro de Microsoft
        if (-not $chkShowMS.Checked) {
            $filtered = $filtered | Where-Object { $_.ProviderName -notmatch "^Microsoft" }
        }

        foreach ($d in $filtered) {
            $rowId = $grid.Rows.Add()
            $row = $grid.Rows[$rowId]
            
            $row.Cells["InfName"].Value = $d.Driver
            $row.Cells["Provider"].Value = $d.ProviderName
            $row.Cells["Class"].Value = $d.ClassName
            $row.Cells["Version"].Value = $d.Version
            $row.Cells["Date"].Value = try { $d.Date.ToString("yyyy-MM-dd") } catch { $d.Date }
            
            # Guardamos el objeto real en una columna oculta o en el Tag para uso posterior
            $row.Tag = $d 

            # Colorear Microsoft en gris si se muestran
            if ($d.ProviderName -match "^Microsoft") {
                $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::Gray
            }
        }
        $grid.ResumeLayout()
        $grid.ClearSelection()
    }

    # --- HELPER DE BLOQUEO DE CONTROLES ---
    $SetBusy = {
        param([bool]$Busy)
        $enabled = -not $Busy
        $btnRefresh.Enabled   = $enabled
        $btnSelectAll.Enabled = $enabled
        $btnBackup.Enabled    = $enabled
        $btnRestore.Enabled   = $enabled
        $btnDelete.Enabled    = $enabled
        $chkForce.Enabled     = $enabled
        $txtSearch.Enabled    = $enabled
        $chkShowMS.Enabled    = $enabled
        $form.Cursor = if ($Busy) { [System.Windows.Forms.Cursors]::WaitCursor } else { [System.Windows.Forms.Cursors]::Default }
    }

    # --- LOGICA: ESCANEAR SISTEMA (Lento) ---
    $ScanDrivers = {
        $lblStatus.Text = Get-AegisString 'drivers.status_scanning'
        $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
        & $SetBusy -Busy $true
        $progressBar.Style = "Marquee"
        $progressBar.MarqueeAnimationSpeed = 30
        $progressBar.Visible = $true
        $form.Refresh()
        [System.Windows.Forms.Application]::DoEvents()

        try {
            $driverState.Cache = @(Get-WindowsDriver -Online -ErrorAction Stop)
            $lblStatus.Text = Get-AegisString 'drivers.status_loaded' $driverState.Cache.Count
            $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
        } catch {
            $lblStatus.Text = Get-AegisString 'drivers.status_read_error' $_
            $lblStatus.ForeColor = [System.Drawing.Color]::Salmon
            $driverState.Cache = @()
        } finally {
            $progressBar.Visible = $false
            $progressBar.Style = "Continuous"
            $progressBar.Value = 0
            & $SetBusy -Busy $false
        }

        & $RenderGrid
    }

    # --- EVENTOS ---
    $form.Add_Shown({ & $ScanDrivers })
    $btnRefresh.Add_Click({ & $ScanDrivers })
    $txtSearch.Add_KeyUp({ & $RenderGrid })
    $chkShowMS.Add_CheckedChanged({ & $RenderGrid })

    $grid.Add_SelectionChanged({
        if ($grid.SelectedRows.Count -gt 0 -and $null -ne $grid.SelectedRows[0].Tag) {
            $d = $grid.SelectedRows[0].Tag
            $lblDetailPath.Text = Get-AegisString 'drivers.detail_origin_signer' $d.OriginalFileName $d.SignerName
        }
    })

    # Evento de checkbox en celda y Barra Espaciadora
    $grid.Add_CellClick({ param($s,$e) if($e.RowIndex -ge 0 -and $e.ColumnIndex -ne 0){ $r=$grid.Rows[$e.RowIndex]; $r.Cells[0].Value = -not $r.Cells[0].Value } })
    $grid.Add_KeyDown({ param($s,$e) if($e.KeyCode -eq 'Space'){ $e.SuppressKeyPress=$true; foreach($r in $s.SelectedRows){ $r.Cells[0].Value = -not $r.Cells[0].Value } } })
    $btnSelectAll.Add_Click({ foreach($r in $grid.Rows){ $r.Cells[0].Value = $true } })

    # --- ACCION: BACKUP ---
    $btnBackup.Add_Click({
        $grid.EndEdit() | Out-Null
        $targets = @($grid.Rows | Where-Object { $_.Cells[0].Value } | ForEach-Object { $_.Cells["InfName"].Value })
        if ($targets.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_select_drivers'), (Get-AegisString 'common.notice'), 0, 48) | Out-Null; return }

        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = Get-AegisString 'drivers.dlg_dest_folder'
        $selectedBackupPath = $null
        try {
            if ($dlg.ShowDialog() -ne 'OK') { return }
            $selectedBackupPath = $dlg.SelectedPath
        } finally {
            $dlg.Dispose()
        }
        
        & $SetBusy -Busy $true
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = [Math]::Max(1, $targets.Count)
        $progressBar.Visible = $true
        $cnt = 0; $errs = 0

        try {
            foreach ($inf in $targets) {
                $lblStatus.Text = Get-AegisString 'drivers.status_exporting' ($cnt + 1) $targets.Count $inf
                $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()
                try {
                    $nativeResult = Invoke-AegisNativeProcess -FilePath 'pnputil.exe' -ArgumentList @('/export-driver', $inf, $selectedBackupPath) -TimeoutSeconds 300
                    Write-Log -LogLevel INFO -Message "DRIVERS: pnputil export '$inf': $($nativeResult.StdOut.Trim())"
                } catch {
                    $errs++
                    Write-Log -LogLevel ERROR -Message "DRIVERS: Error exportando '$inf': $($_.Exception.Message)"
                } finally {
                    $cnt++
                    $progressBar.Value = [Math]::Min($cnt, $progressBar.Maximum)
                    $form.Refresh()
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
        } finally {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            & $SetBusy -Busy $false
        }
        
        $lblStatus.Text = Get-AegisString 'drivers.status_backup_done'
        $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
        [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_export_result' ($targets.Count - $errs) $errs), (Get-AegisString 'common.result'), 0, $(if ($errs -eq 0) { 64 } else { 48 })) | Out-Null
    })

    # --- ACCION: DELETE (NUEVO) ---
    $btnDelete.Add_Click({
        $grid.EndEdit() | Out-Null
        $targets = @($grid.Rows | Where-Object { $_.Cells[0].Value } | ForEach-Object { $_.Tag })
        if ($targets.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_select_delete'), (Get-AegisString 'common.notice'), 0, 48) | Out-Null; return }

        $activeInfNames = @{}
        try {
            Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object InfName | ForEach-Object {
                $activeInfNames[([string]$_.InfName).ToLowerInvariant()] = $true
            }
        } catch {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_active_check_failed' $_.Exception.Message), (Get-AegisString 'drivers.title_incomplete_check'), 0, 16) | Out-Null
            return
        }

        $criticalClasses = @('System','HDC','SCSIAdapter','Storage','DiskDrive','Volume','Computer','Processor','Firmware','Display','Net','USB','Keyboard','Mouse','HIDClass')
        $blocked = @($targets | Where-Object {
            $_.BootCritical -eq $true -or $_.Inbox -eq $true -or $_.ClassName -in $criticalClasses
        })
        if ($blocked.Count -gt 0) {
            $blockedNames = ($blocked | ForEach-Object { "$($_.Driver) [$($_.ClassName)]" }) -join "`n"
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_protected_drivers' $blockedNames), (Get-AegisString 'drivers.title_protected_drivers'), 0, 16) | Out-Null
            return
        }

        $activeTargets = @($targets | Where-Object { $activeInfNames.ContainsKey(([string]$_.Driver).ToLowerInvariant()) })
        if ($activeTargets.Count -gt 0 -and -not $chkForce.Checked) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_in_use_drivers' $activeTargets.Count), (Get-AegisString 'drivers.title_in_use_drivers'), 0, 48) | Out-Null
            return
        }

        if ([System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.confirm_delete' $targets.Count), (Get-AegisString 'drivers.title_confirm_delete'), 4, 48) -ne 'Yes') { return }

        if ($chkForce.Checked) {
             if ([System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.confirm_force_delete'), (Get-AegisString 'drivers.title_extreme_danger'), 4, 16) -ne 'Yes') { return }
        }

        & $SetBusy -Busy $true
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = [Math]::Max(1, ($targets.Count * 2))
        $progressBar.Visible = $true
        $cnt = 0; $errs = 0; $rebootNeeded = $false
        $backupRoot = Join-Path (Split-Path -Parent $PSScriptRoot) ("Backup\Drivers\BeforeDelete_" + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'))
        $journal = $null
        $results = [System.Collections.Generic.List[object]]::new()

        try {
            New-Item -Path $backupRoot -ItemType Directory -Force -ErrorAction Stop | Out-Null
            $journal = New-AegisOperationJournal -Module 'Drivers' -Action 'Delete' -Targets @($targets.Driver) -Metadata @{
                BackupPath=$backupRoot; Force=[bool]$chkForce.Checked
            }

            # Respaldo obligatorio y aislado por paquete antes de tocar Driver Store.
            $bIdx = 0
            foreach ($driver in $targets) {
                $bIdx++
                $inf = [string]$driver.Driver
                $lblStatus.Text = Get-AegisString 'drivers.status_backing_up' $bIdx $targets.Count $inf
                $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()

                $driverBackup = Join-Path $backupRoot ($inf -replace '[^a-zA-Z0-9._-]', '_')
                New-Item -Path $driverBackup -ItemType Directory -Force -ErrorAction Stop | Out-Null
                $exportResult = Invoke-AegisNativeProcess -FilePath 'pnputil.exe' -ArgumentList @('/export-driver', $inf, $driverBackup) -TimeoutSeconds 300
                if (-not (Get-ChildItem -LiteralPath $driverBackup -Filter '*.inf' -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                    throw (Get-AegisString 'drivers.err_no_verifiable_inf' $inf)
                }
                $results.Add([PSCustomObject]@{ Driver=$inf; Step='Backup'; Success=$true; Output=$exportResult.StdOut.Trim() })
                $cnt++
                $progressBar.Value = [Math]::Min($cnt, $progressBar.Maximum)
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()
            }

            $dIdx = 0
            foreach ($driver in $targets) {
                $dIdx++
                $inf = [string]$driver.Driver
                $lblStatus.Text = Get-AegisString 'drivers.status_deleting' $dIdx $targets.Count $inf
                $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()
                try {
                    $deleteArgs = @('/delete-driver', $inf)
                    if ($chkForce.Checked) { $deleteArgs += '/force' }
                    $nativeResult = Invoke-AegisNativeProcess -FilePath 'pnputil.exe' -ArgumentList $deleteArgs -TimeoutSeconds 300 -ValidExitCodes @(0, 3010)
                    if ($nativeResult.ExitCode -eq 3010) { $rebootNeeded = $true }
                    $results.Add([PSCustomObject]@{ Driver=$inf; Step='Delete'; Success=$true; ExitCode=$nativeResult.ExitCode; Output=$nativeResult.StdOut.Trim() })
                } catch {
                    $errs++
                    $results.Add([PSCustomObject]@{ Driver=$inf; Step='Delete'; Success=$false; Error=$_.Exception.Message })
                    Write-Log -LogLevel ERROR -Message "DRIVERS: Error eliminando '$inf': $($_.Exception.Message)"
                } finally {
                    $cnt++
                    $progressBar.Value = [Math]::Min($cnt, $progressBar.Maximum)
                    $form.Refresh()
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
            Complete-AegisOperationJournal -Journal $journal -Status $(if ($errs -eq 0) { 'Completed' } else { 'Partial' }) -Results @($results) | Out-Null
        } catch {
            $errs = $targets.Count
            $results.Add([PSCustomObject]@{ Step='PreflightBackup'; Success=$false; Error=$_.Exception.Message })
            if ($journal) { Complete-AegisOperationJournal -Journal $journal -Status Failed -Results @($results) | Out-Null }
            Write-Log -LogLevel ERROR -Message "DRIVERS: Eliminacion cancelada durante respaldo previo: $($_.Exception.Message)"
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_delete_aborted' $_.Exception.Message), (Get-AegisString 'drivers.title_op_cancelled'), 0, 16) | Out-Null
            return
        } finally {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            & $SetBusy -Busy $false
        }
        
        $rebootNote = if ($rebootNeeded) { Get-AegisString 'drivers.reboot_note_delete' } else { "" }
        [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_delete_result' ($targets.Count - $errs) $errs $rebootNote), (Get-AegisString 'common.result'), 0, $(if ($errs -eq 0) { 64 } else { 48 })) | Out-Null
        & $ScanDrivers # Recargar lista
    })

    # --- ACCION: RESTORE ---
    $btnRestore.Add_Click({
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = Get-AegisString 'drivers.dlg_select_inf'; $dlg.Filter = Get-AegisString 'drivers.dlg_filter_inf'; $dlg.Multiselect = $true
        $selectedFiles = @()
        try {
            if ($dlg.ShowDialog() -ne 'OK') { return }
            $selectedFiles = @($dlg.FileNames)
        } finally {
            $dlg.Dispose()
        }
        if ($selectedFiles.Count -eq 0) { return }
        
        & $SetBusy -Busy $true
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = [Math]::Max(1, $selectedFiles.Count)
        $progressBar.Visible = $true
        $cnt = 0; $errs = 0; $rebootNeeded = $false

        try {
            foreach ($file in $selectedFiles) {
                $fname = [System.IO.Path]::GetFileName($file)
                $lblStatus.Text = Get-AegisString 'drivers.status_installing' ($cnt + 1) $selectedFiles.Count $fname
                $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()
                try {
                    # 0 = exito, 259 = agregado al almacen sin dispositivo coincidente, 3010 = exito con reinicio pendiente
                    $nativeResult = Invoke-AegisNativeProcess -FilePath 'pnputil.exe' -ArgumentList @('/add-driver', $file, '/install') -TimeoutSeconds 300 -ValidExitCodes @(0, 259, 3010)
                    if ($nativeResult.ExitCode -eq 3010) { $rebootNeeded = $true }
                    Write-Log -LogLevel INFO -Message "DRIVERS: pnputil add '$fname' (codigo $($nativeResult.ExitCode)): $($nativeResult.StdOut.Trim())"
                } catch {
                    $errs++
                    Write-Log -LogLevel ERROR -Message "DRIVERS: Error instalando '$fname': $($_.Exception.Message)"
                } finally {
                    $cnt++
                    $progressBar.Value = [Math]::Min($cnt, $progressBar.Maximum)
                    $form.Refresh()
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
        } finally {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            & $SetBusy -Busy $false
        }
        
        $rebootNote = if ($rebootNeeded) { Get-AegisString 'drivers.reboot_note_install' } else { "" }
        [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'drivers.msg_install_result' ($selectedFiles.Count - $errs) $errs $rebootNote), (Get-AegisString 'common.result'), 0, $(if ($errs -eq 0) { 64 } else { 48 })) | Out-Null
        & $ScanDrivers
    })

    Set-AegisWindowTheme -Form $form
    $form.ShowDialog() | Out-Null
    $form.Dispose()
}
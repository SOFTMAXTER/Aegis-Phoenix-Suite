# =================================================================
#  Modulo-Servicios
#
#  CONTENIDO   : Manage-SystemServices
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                         : registro de eventos en el log de la suite
#    - New-AegisOperationJournal         : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal    : cierra y guarda la bitacora de una operacion
#    - ConvertTo-AegisServiceStartupType : normaliza tipo de inicio de servicio
#    - Get-AegisServiceSnapshot          : captura estado actual de servicio
#    - Restore-AegisServiceSnapshot      : revierte estado de servicio tras fallo
#    - Get-AegisServiceDisableImpact     : evalua impacto de deshabilitar servicio
#
#  CARGA       : . "$PSScriptRoot\Modulo-Servicios.ps1"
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

function Manage-SystemServices {
    # Verificar que el catalogo este cargado
    if ($null -eq $script:ServiceCatalog) {
        try { . "$PSScriptRoot\Catalogos\Servicios.ps1" } catch { 
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'services.err_catalog_load'), (Get-AegisString 'common.error'), 0, 16) | Out-Null; return 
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

    $categorySlugMap = @{
        'Avanzado'              = 'catalog.service_categories.avanzado'
        'Estandar'              = 'catalog.service_categories.estandar'
        'IA y Telemetria'       = 'catalog.service_categories.ia_telemetria'
        'Legacy/Obsoleto'       = 'catalog.service_categories.legacy_obsoleto'
        'Opcional'              = 'catalog.service_categories.opcional'
        'Realidad Mixta'        = 'catalog.service_categories.realidad_mixta'
        'Red y Conectividad'    = 'catalog.service_categories.red_conectividad'
        'Seguridad Corporativa' = 'catalog.service_categories.seguridad_corporativa'
    }

    $GetServiceDisplayDescription = {
        param($ServiceItem)
        $descKey = "catalog.services.$($ServiceItem.Name)"
        $resolved = Get-AegisString $descKey
        if (-not [string]::IsNullOrWhiteSpace($resolved) -and $resolved -ne $descKey) {
            return $resolved
        }
        return [string]$ServiceItem.Description
    }

    # --- 1. CONFIGURACION DEL FORMULARIO (ESTILO OSCURO) ---
    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisString 'services.form_title'
    $form.Size = New-Object System.Drawing.Size(950, 736) # Espacio para barra de presets y busqueda
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $form.ForeColor = [System.Drawing.Color]::White

    # --- 2. PANEL SUPERIOR (FILTROS Y BuSQUEDA) ---
    $lblCat = New-Object System.Windows.Forms.Label
    $lblCat.Text = Get-AegisString 'services.lbl_category'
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
    
    # Poblar categorias dinamicamente + "Todas" manteniendo nombre canonico detras de cada item
    $categoryFilterValues = [System.Collections.Generic.List[string]]::new()
    $cmbCategory.Items.Add((Get-AegisString 'services.cat_all')) | Out-Null
    [void]$categoryFilterValues.Add('__ALL__')
    $catEntries = foreach ($cat in ($script:ServiceCatalog | Select-Object -ExpandProperty Category -Unique)) {
        $catKey = $categorySlugMap[$cat]
        $displayCat = if ($catKey) { Get-AegisString $catKey } else { $cat }
        [PSCustomObject]@{ Canonical = $cat; Display = $displayCat }
    }
    foreach ($entry in ($catEntries | Sort-Object Display)) {
        $cmbCategory.Items.Add($entry.Display) | Out-Null
        [void]$categoryFilterValues.Add($entry.Canonical)
    }
    $cmbCategory.SelectedIndex = 0
    $form.Controls.Add($cmbCategory)

    # -- NUEVO: CAJA DE BuSQUEDA --
    $lblSearch = New-Object System.Windows.Forms.Label
    $lblSearch.Text = Get-AegisString 'services.lbl_search'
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
    $btnRefresh.Text = Get-AegisString 'services.btn_refresh'
    $btnRefresh.Location = New-Object System.Drawing.Point(700, 18)
    $btnRefresh.Size = New-Object System.Drawing.Size(100, 26)
    $btnRefresh.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnRefresh.ForeColor = [System.Drawing.Color]::White
    $btnRefresh.FlatStyle = "Flat"
    $form.Controls.Add($btnRefresh)

    # -- BARRA DE PRESETS --
    $lblPreset = New-Object System.Windows.Forms.Label
    $lblPreset.Text = Get-AegisString 'presets.lbl_preset'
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
    $btnApplyPreset.Text = Get-AegisString 'presets.btn_mark_preset'
    $btnApplyPreset.Location = New-Object System.Drawing.Point(365, 55)
    $btnApplyPreset.Size = New-Object System.Drawing.Size(120, 26)
    $btnApplyPreset.BackColor = [System.Drawing.Color]::FromArgb(0, 102, 164)
    $btnApplyPreset.ForeColor = [System.Drawing.Color]::White
    $btnApplyPreset.FlatStyle = "Flat"
    $form.Controls.Add($btnApplyPreset)

    $btnSavePreset = New-Object System.Windows.Forms.Button
    $btnSavePreset.Text = Get-AegisString 'presets.btn_save_preset'
    $btnSavePreset.Location = New-Object System.Drawing.Point(495, 55)
    $btnSavePreset.Size = New-Object System.Drawing.Size(135, 26)
    $btnSavePreset.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnSavePreset.ForeColor = [System.Drawing.Color]::White
    $btnSavePreset.FlatStyle = "Flat"
    $form.Controls.Add($btnSavePreset)

    $btnLoadPreset = New-Object System.Windows.Forms.Button
    $btnLoadPreset.Text = Get-AegisString 'presets.btn_load_json'
    $btnLoadPreset.Location = New-Object System.Drawing.Point(640, 55)
    $btnLoadPreset.Size = New-Object System.Drawing.Size(135, 26)
    $btnLoadPreset.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnLoadPreset.ForeColor = [System.Drawing.Color]::White
    $btnLoadPreset.FlatStyle = "Flat"
    $form.Controls.Add($btnLoadPreset)

    $btnClearChecks = New-Object System.Windows.Forms.Button
    $btnClearChecks.Text = Get-AegisString 'presets.btn_clear_checks'
    $btnClearChecks.Location = New-Object System.Drawing.Point(785, 55)
    $btnClearChecks.Size = New-Object System.Drawing.Size(125, 26)
    $btnClearChecks.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnClearChecks.ForeColor = [System.Drawing.Color]::White
    $btnClearChecks.FlatStyle = "Flat"
    $form.Controls.Add($btnClearChecks)

    $presetByIndex = [System.Collections.Generic.List[object]]::new()
    $RefreshPresetsCombo = {
        $cmbPreset.Items.Clear()
        $presetByIndex.Clear()
        $cmbPreset.Items.Add((Get-AegisString 'presets.cmb_placeholder')) | Out-Null
        [void]$presetByIndex.Add($null)
        if (Get-Command -Name 'Get-AegisAvailablePresets' -ErrorAction SilentlyContinue) {
            foreach ($pr in @(Get-AegisAvailablePresets -Scope 'Services')) {
                $prefix = if ($pr.IsBuiltIn) { '' } else { '[Custom] ' }
                $cmbPreset.Items.Add("$prefix$($pr.DisplayName) ($($pr.ServiceNames.Count))") | Out-Null
                [void]$presetByIndex.Add($pr)
            }
        }
        $cmbPreset.SelectedIndex = 0
    }
    & $RefreshPresetsCombo

    # --- 3. DATAGRIDVIEW (TABLA CENTRAL) ---
    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Location = New-Object System.Drawing.Point(20, 96)
    $grid.Size = New-Object System.Drawing.Size(890, 400)
    $grid.BackgroundColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $grid.BorderStyle = "None"
    $grid.GridColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $grid.RowHeadersVisible = $false
    $grid.AllowUserToAddRows = $false
    $grid.SelectionMode = "FullRowSelect"
    $grid.MultiSelect = $false
    $grid.AutoSizeColumnsMode = "Fill"
    
    # Optimizacion de Doble Bufer (Evita parpadeo)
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
    $colCheck.HeaderText = Get-AegisString 'services.col_check'
    $colCheck.Width = 30
    $colCheck.Name = "Check"
    $grid.Columns.Add($colCheck) | Out-Null

    $colName = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colName.HeaderText = Get-AegisString 'services.col_name'
    $colName.Name = "Name"
    $colName.ReadOnly = $true
    $colName.Width = 200
    $grid.Columns.Add($colName) | Out-Null

    $colStatus = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colStatus.HeaderText = Get-AegisString 'services.col_status'
    $colStatus.Name = "Status"
    $colStatus.ReadOnly = $true
    $colStatus.Width = 120
    $grid.Columns.Add($colStatus) | Out-Null
    
    $colStartup = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colStartup.HeaderText = Get-AegisString 'services.col_startup'
    $colStartup.Name = "Startup"
    $colStartup.ReadOnly = $true
    $colStartup.Width = 100
    $grid.Columns.Add($colStartup) | Out-Null

    $colDefault = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colDefault.HeaderText = Get-AegisString 'services.col_default'
    $colDefault.Name = "Default"
    $colDefault.ReadOnly = $true
    $colDefault.Width = 120
    $grid.Columns.Add($colDefault) | Out-Null
    
    # Columna oculta para guardar el objeto completo
    $colCat = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colCat.Name = "Category"
    $colCat.Visible = $false
    $grid.Columns.Add($colCat) | Out-Null

    $form.Controls.Add($grid)

    # --- 4. PANEL DE DESCRIPCION ---
    $grpDesc = New-Object System.Windows.Forms.GroupBox
    $grpDesc.Text = Get-AegisString 'services.grp_desc'
    $grpDesc.ForeColor = [System.Drawing.Color]::Silver
    $grpDesc.Location = New-Object System.Drawing.Point(20, 506)
    $grpDesc.Size = New-Object System.Drawing.Size(890, 80)
    $form.Controls.Add($grpDesc)

    $lblDesc = New-Object System.Windows.Forms.Label
    $lblDesc.Text = Get-AegisString 'services.lbl_desc_placeholder'
    $lblDesc.Location = New-Object System.Drawing.Point(10, 20)
    $lblDesc.Size = New-Object System.Drawing.Size(870, 50)
    $lblDesc.ForeColor = [System.Drawing.Color]::White
    $grpDesc.Controls.Add($lblDesc)

    # --- 5. BOTONES DE ACCION ---
    $btnDisable = New-Object System.Windows.Forms.Button
    $btnDisable.Text = Get-AegisString 'services.btn_disable'
    $btnDisable.Location = New-Object System.Drawing.Point(650, 596)
    $btnDisable.Size = New-Object System.Drawing.Size(260, 40)
    $btnDisable.BackColor = [System.Drawing.Color]::Crimson
    $btnDisable.ForeColor = [System.Drawing.Color]::White
    $btnDisable.FlatStyle = "Flat"
    $btnDisable.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnDisable)

    $btnRestore = New-Object System.Windows.Forms.Button
    $btnRestore.Text = Get-AegisString 'services.btn_restore'
    $btnRestore.Location = New-Object System.Drawing.Point(380, 596)
    $btnRestore.Size = New-Object System.Drawing.Size(260, 40)
    $btnRestore.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnRestore.ForeColor = [System.Drawing.Color]::LightGreen
    $btnRestore.FlatStyle = "Flat"
    $form.Controls.Add($btnRestore)

    $btnSelectAll = New-Object System.Windows.Forms.Button
    $btnSelectAll.Text = Get-AegisString 'services.btn_select_all'
    $btnSelectAll.Location = New-Object System.Drawing.Point(20, 601)
    $btnSelectAll.Size = New-Object System.Drawing.Size(120, 30)
    $btnSelectAll.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnSelectAll.FlatStyle = "Flat"
    $form.Controls.Add($btnSelectAll)

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = Get-AegisString 'services.status_ready'
    $lblStatus.Location = New-Object System.Drawing.Point(20, 644)
    $lblStatus.AutoSize = $true
    $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
    $form.Controls.Add($lblStatus)

    $progressBar = New-Object System.Windows.Forms.ProgressBar
    $progressBar.Location = New-Object System.Drawing.Point(20, 666)
    $progressBar.Size = New-Object System.Drawing.Size(890, 12)
    $progressBar.Style = "Continuous"
    $progressBar.Visible = $false
    $form.Controls.Add($progressBar)

    # --- VARIABLES GLOBALES PARA LA GUI ---
    $serviceCache = @{}
    $liveServices = @{}
    $boldGridFont = New-Object System.Drawing.Font($grid.Font, [System.Drawing.FontStyle]::Bold)

    # --- FUNCION DE RENDERIZADO EN MEMORIA (RAPIDA) ---
    $RenderGrid = {
        $grid.SuspendLayout()
        $grid.Rows.Clear()
        $serviceCache.Clear()

        # 1. Filtrar por categoria canonica
        $selectedIdx = $cmbCategory.SelectedIndex
        $filterCat = if ($selectedIdx -ge 0 -and $selectedIdx -lt $categoryFilterValues.Count) { $categoryFilterValues[$selectedIdx] } else { '__ALL__' }
        $itemsToShow = if ($filterCat -eq '__ALL__') {
            @($script:ServiceCatalog)
        } else {
            @($script:ServiceCatalog | Where-Object { $_.Category -eq $filterCat })
        }

        # 2. Filtrar por Texto de Busqueda
        $searchText = $txtSearch.Text.Trim()
        if (-not [string]::IsNullOrWhiteSpace($searchText)) {
            $itemsToShow = @($itemsToShow | Where-Object {
                $displayDesc = & $GetServiceDisplayDescription $_
                $_.Name.IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                ([string]$displayDesc).IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
            })
        }

        # 3. Poblar Grid
        foreach ($item in $itemsToShow) {
            $svc = $liveServices[$item.Name]

            $rowId = $grid.Rows.Add()
            $row = $grid.Rows[$rowId]

            $row.Cells["Name"].Value = $item.Name
            $catKey = $categorySlugMap[$item.Category]
            $row.Cells["Category"].Value = if ($catKey) { Get-AegisString $catKey } else { $item.Category }
            $row.Cells["Default"].Value = $item.DefaultStartupType

            $serviceCache[$item.Name] = $item

            if ($svc) {
                if ($svc.StartMode -eq 'Disabled') {
                    $row.Cells["Startup"].Value = Get-AegisString 'services.startup_disabled'
                    $row.Cells["Status"].Value = Get-AegisString 'services.state_inactive'
                    $row.Cells["Status"].Style.ForeColor = [System.Drawing.Color]::Salmon
                    $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::White
                } else {
                    $row.Cells["Startup"].Value = $svc.StartMode
                    if ($svc.State -eq 'Running') {
                        $row.Cells["Status"].Value = Get-AegisString 'services.state_running'
                        $row.Cells["Status"].Style.ForeColor = [System.Drawing.Color]::LightGreen
                        $row.Cells["Name"].Style.Font = $boldGridFont
                    } else {
                        $row.Cells["Status"].Value = Get-AegisString 'services.state_stopped'
                        $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::White
                    }
                }
            } else {
                $row.Cells["Status"].Value = Get-AegisString 'services.state_not_installed'
                $row.Cells["Startup"].Value = "-"
                $row.Cells["Check"].ReadOnly = $true
                $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::DarkGray
            }
        }

        $grid.ResumeLayout()
        $grid.ClearSelection()
    }

    $SetBusy = {
        param([bool]$Busy)
        $enabled = -not $Busy
        $btnDisable.Enabled     = $enabled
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

    # --- FUNCION DE CARGA REAL (WMI SOLO AL INICIAR / REFRESCAR / APLICAR) ---
    $LoadGrid = {
        & $SetBusy -Busy $true
        $lblStatus.Text = Get-AegisString 'services.status_querying'
        $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
        $progressBar.Style = "Marquee"
        $progressBar.MarqueeAnimationSpeed = 30
        $progressBar.Visible = $true
        $form.Refresh()
        [System.Windows.Forms.Application]::DoEvents()
        $liveServices.Clear()
        try {
            Get-CimInstance -ClassName Win32_Service -ErrorAction Stop | ForEach-Object { $liveServices[$_.Name] = $_ }
        } catch {
            Write-Warning (Get-AegisString 'services.warn_wmi' $_.Exception.Message)
        } finally {
            $progressBar.Visible = $false
            $progressBar.Style = "Continuous"
            $progressBar.Value = 0
            & $SetBusy -Busy $false
        }
        & $RenderGrid
        $lblStatus.Text = Get-AegisString 'services.status_listed' $grid.Rows.Count
        $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
    }

    # --- EVENTOS ---
    $form.Add_Shown({ & $LoadGrid })
    $btnRefresh.Add_Click({ & $LoadGrid })
    $cmbCategory.Add_SelectedIndexChanged({ & $RenderGrid })
    $txtSearch.Add_KeyUp({ & $RenderGrid })

    # Mostrar descripcion al seleccionar fila
    $grid.Add_SelectionChanged({
        if ($grid.SelectedRows.Count -gt 0) {
            $val = $grid.SelectedRows[0].Cells["Name"].Value
            $name = if ($val) { $val.ToString() } else { "" }

            if (-not [string]::IsNullOrEmpty($name) -and $serviceCache.ContainsKey($name)) {
                $lblDesc.Text = & $GetServiceDisplayDescription $serviceCache[$name]
            } else {
                $lblDesc.Text = ""
            }
        }
    })

    # Boton Seleccionar Todo (omite servicios No Instalados)
    $btnSelectAll.Add_Click({
        $grid.SuspendLayout()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly) { $row.Cells["Check"].Value = $true }
        }
        $grid.ResumeLayout()
    })

    $ApplyServicePresetSelection = {
        param([object]$PresetObj)
        if ($null -eq $PresetObj -or @($PresetObj.ServiceNames).Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisString 'presets.msg_no_services_in_preset'), (Get-AegisString 'common.notice'), 0, 48) | Out-Null
            return
        }
        if ($cmbCategory.SelectedIndex -ne 0 -or -not [string]::IsNullOrEmpty($txtSearch.Text)) {
            $txtSearch.Text = ''
            $cmbCategory.SelectedIndex = 0
            & $RenderGrid
        }
        $targetSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($sn in @($PresetObj.ServiceNames)) { [void]$targetSet.Add(([string]$sn).Trim()) }

        $marked = 0
        $skipped = 0
        $grid.SuspendLayout()
        foreach ($row in $grid.Rows) {
            $svcKey = [string]$row.Cells["Name"].Value
            if ($targetSet.Contains($svcKey)) {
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
        $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
        $lblStatus.Text = Get-AegisString 'presets.status_marked_services' $PresetObj.DisplayName $marked $skipped
    }

    $btnApplyPreset.Add_Click({
        $idx = $cmbPreset.SelectedIndex
        if ($idx -le 0 -or $idx -ge $presetByIndex.Count) {
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisString 'presets.msg_select_preset'), (Get-AegisString 'common.notice'), 0, 48) | Out-Null
            return
        }
        & $ApplyServicePresetSelection -PresetObj $presetByIndex[$idx]
    })

    $btnSavePreset.Add_Click({
        $grid.EndEdit()
        $selectedSvcs = [System.Collections.Generic.List[string]]::new()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly -and $row.Cells["Check"].Value -eq $true) {
                [void]$selectedSvcs.Add([string]$row.Cells["Name"].Value)
            }
        }
        if ($selectedSvcs.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisString 'presets.msg_check_services_to_save'), (Get-AegisString 'common.notice'), 0, 48) | Out-Null
            return
        }
        $meta = Show-AegisSavePresetDialog -OwnerForm $form
        if ($null -eq $meta) { return }
        try {
            $savedPath = Save-AegisCustomPreset -Name $meta.Name -Description $meta.Description -ServiceNames @($selectedSvcs)
            & $RefreshPresetsCombo
            $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
            $lblStatus.Text = Get-AegisString 'presets.status_saved_gui' $savedPath
        } catch {
            [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, (Get-AegisString 'common.error'), 0, 16) | Out-Null
        }
    })

    $btnLoadPreset.Add_Click({
        $ofd = New-Object System.Windows.Forms.OpenFileDialog
        $ofd.Filter = Get-AegisString 'presets.dlg_filter'
        $pDir = if (Get-Command -Name 'Get-AegisPresetsDirectory' -ErrorAction SilentlyContinue) { Get-AegisPresetsDirectory } else { $null }
        if ($pDir -and (Test-Path -LiteralPath $pDir -PathType Container)) { $ofd.InitialDirectory = $pDir }
        if ($ofd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
            try {
                $loaded = Read-AegisPresetFile -Path $ofd.FileName
                & $ApplyServicePresetSelection -PresetObj $loaded
            } catch {
                [System.Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, (Get-AegisString 'common.error'), 0, 16) | Out-Null
            }
        }
    })

    $btnClearChecks.Add_Click({
        $grid.SuspendLayout()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly) { $row.Cells["Check"].Value = $false }
        }
        $grid.ResumeLayout()
        $lblStatus.Text = Get-AegisString 'services.status_listed' $grid.Rows.Count
        $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
    })

    # Funcion helper para aplicar cambios
    $ApplyAction = {
        param($Mode) # 'Disable' o 'Restore'

        $grid.EndEdit()
        $targets = @()
        foreach ($row in $grid.Rows) {
            if (-not $row.Cells["Check"].ReadOnly -and $row.Cells["Check"].Value -eq $true) {
                $svcKey = [string]$row.Cells["Name"].Value
                if ($liveServices.ContainsKey($svcKey)) { $targets += $svcKey }
            }
        }

        if ($targets.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'services.msg_none_selected'), (Get-AegisString 'common.notice'), 0, 48) | Out-Null
            return
        }

        try {
            $impacts = @($targets | ForEach-Object { Get-AegisServiceDisableImpact -Name $_ })
        } catch {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'services.msg_impact_error' $_.Exception.Message), (Get-AegisString 'common.error'), 0, 16) | Out-Null
            return
        }
        if ($Mode -eq 'Disable' -and @($impacts | Where-Object IsCritical).Count -gt 0) {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'services.msg_protected_cancel'), (Get-AegisString 'services.msg_protected_title'), 0, 16) | Out-Null
            return
        }
        $dependentNames = @($impacts | ForEach-Object ActiveDependents | Sort-Object -Unique)
        if ($Mode -eq 'Disable' -and $dependentNames.Count -gt 0) {
            $dependencyWarning = Get-AegisString 'services.msg_dep_warning' ($dependentNames -join ', ')
            if ([System.Windows.Forms.MessageBox]::Show($dependencyWarning, (Get-AegisString 'services.msg_dep_title'), 4, 48) -ne 'Yes') { return }
        }

        $confirmMsg = if ($Mode -eq 'Disable') {
            Get-AegisString 'services.confirm_disable' $targets.Count
        } else {
            Get-AegisString 'services.confirm_restore' $targets.Count
        }

        if ([System.Windows.Forms.MessageBox]::Show($confirmMsg, (Get-AegisString 'common.confirm'), 4, 32) -ne 'Yes') { return }

        & $SetBusy -Busy $true
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = [Math]::Max(1, $targets.Count)
        $progressBar.Visible = $true
        $doneCount = 0
        $successCount = 0
        $errorCount = 0
        $snapshots = @{}
        $journal = $null
        $changed = [System.Collections.Generic.List[string]]::new()
        $pendingReboot = [System.Collections.Generic.List[string]]::new()
        $failedServices = [System.Collections.Generic.List[string]]::new()

        try {
            foreach ($svcName in $targets) { $snapshots[$svcName] = Get-AegisServiceSnapshot -Name $svcName }
            $journal = New-AegisOperationJournal -Module 'ServiciosSistema' -Action $Mode -Targets $targets -Metadata @{ Snapshots=@($snapshots.Values) }

            foreach ($svcName in $targets) {
                $lblStatus.Text = Get-AegisString 'services.status_processing' ($doneCount + 1) $targets.Count $svcName
                $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()
                try {
                    $config = $serviceCache[$svcName]
                    if ($Mode -eq 'Disable') {
                        Write-Log -LogLevel ACTION -Message "SERVICIOS GUI: Deshabilitando $svcName"
                        # Aplicar primero StartupType=Disabled; si Windows impide detenerlo en vivo (p. ej. bloqueado por HNS/kernel o CanStop=False), queda efectivo al reiniciar sin revertir los demas servicios.
                        Set-Service -Name $svcName -StartupType Disabled -ErrorAction Stop
                        $s = Get-Service -Name $svcName -ErrorAction Stop
                        if ($s.Status -eq 'Running') {
                            if (-not $s.CanStop) {
                                $pendingReboot.Add($svcName)
                                Write-Log -LogLevel WARN -Message "SERVICIOS GUI: '$svcName' configurado como Disabled, pero no admite detencion en vivo (CanStop=False). Aplicara al reiniciar."
                            } else {
                                try {
                                    Stop-Service -Name $svcName -Force -ErrorAction Stop
                                } catch {
                                    $pendingReboot.Add($svcName)
                                    Write-Log -LogLevel WARN -Message "SERVICIOS GUI: '$svcName' configurado como Disabled, pero no pudo detenerse en esta sesion ($($_.Exception.Message)). Aplicara al reiniciar."
                                }
                            }
                        }
                    } else {
                        $targetType = ConvertTo-AegisServiceStartupType $config.DefaultStartupType
                        Write-Log -LogLevel ACTION -Message "SERVICIOS GUI: Restaurando $svcName a $targetType"
                        Set-Service -Name $svcName -StartupType $targetType -ErrorAction Stop
                        if ($targetType -eq 'Automatic') {
                            try {
                                Start-Service -Name $svcName -ErrorAction Stop
                            } catch {
                                $pendingReboot.Add($svcName)
                                Write-Log -LogLevel WARN -Message "SERVICIOS GUI: '$svcName' restaurado a Automatic, pero no inicio inmediatamente ($($_.Exception.Message))."
                            }
                        }
                    }
                    $successCount++
                    $changed.Add($svcName)
                } catch {
                    $errorCount++
                    $failedServices.Add($svcName)
                    Write-Log -LogLevel ERROR -Message "Fallo con servicio $svcName : $($_.Exception.Message)"
                } finally {
                    $doneCount++
                    $progressBar.Value = [Math]::Min($doneCount, $progressBar.Maximum)
                    $form.Refresh()
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
            $journalStatus = if ($errorCount -eq 0) { 'Completed' } elseif ($successCount -gt 0) { 'Partial' } else { 'Failed' }
            Complete-AegisOperationJournal -Journal $journal -Status $journalStatus -Results @(
                [PSCustomObject]@{ Changed=@($changed); PendingReboot=@($pendingReboot); Failed=@($failedServices) }
            ) | Out-Null
        } catch {
            $errorCount++
            if ($journal) { Complete-AegisOperationJournal -Journal $journal -Status 'Failed' -Results @($_.Exception.Message) | Out-Null }
            Write-Log -LogLevel ERROR -Message "SERVICIOS GUI: Error preparando snapshots: $($_.Exception.Message)"
        } finally {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            & $SetBusy -Busy $false
        }

        & $LoadGrid
        $resultLines = [System.Collections.Generic.List[string]]::new()
        $resultLines.Add((Get-AegisString 'services.res_modified' $successCount))
        if ($pendingReboot.Count -gt 0) {
            $resultLines.Add((Get-AegisString 'services.res_pending_reboot' ($pendingReboot -join ', ')))
        }
        if ($failedServices.Count -gt 0) {
            $resultLines.Add((Get-AegisString 'services.res_failed' $failedServices.Count ($failedServices -join ', ')))
            $resultLines.Add((Get-AegisString 'services.res_check_log'))
        } elseif ($errorCount -gt 0) {
            $resultLines.Add((Get-AegisString 'services.res_errors_generic' $errorCount))
        }
        $resultIcon = if ($errorCount -eq 0 -and $pendingReboot.Count -eq 0) { 64 } else { 48 }
        [System.Windows.Forms.MessageBox]::Show(($resultLines -join "`n`n"), (Get-AegisString 'services.msg_title'), 0, $resultIcon) | Out-Null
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

    $btnDisable.Add_Click({ & $ApplyAction -Mode 'Disable' })
    $btnRestore.Add_Click({ & $ApplyAction -Mode 'Restore' })

    try {
        Set-AegisWindowTheme -Form $form
        $form.ShowDialog() | Out-Null
    } finally {
        if ($boldGridFont) { $boldGridFont.Dispose() }
        $form.Dispose()
    }
}
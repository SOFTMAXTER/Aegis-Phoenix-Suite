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
            [System.Windows.Forms.MessageBox]::Show("No se pudo cargar el catalogo de servicios.", "Error", 0, 16); return 
        }
    }

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    # --- 1. CONFIGURACION DEL FORMULARIO (ESTILO OSCURO) ---
    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Aegis Phoenix - Gestor de Servicios"
    $form.Size = New-Object System.Drawing.Size(950, 700) # Ligeramente mas ancho para acomodar la busqueda
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $form.ForeColor = [System.Drawing.Color]::White

    # --- 2. PANEL SUPERIOR (FILTROS Y BuSQUEDA) ---
    $lblCat = New-Object System.Windows.Forms.Label
    $lblCat.Text = "Categoria:"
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
    
    # Poblar categorias dinamicamente + "Todas"
    $cmbCategory.Items.Add("--- TODAS LAS CATEGORIAS ---") | Out-Null
    $categories = $script:ServiceCatalog | Select-Object -ExpandProperty Category -Unique | Sort-Object
    foreach ($cat in $categories) { $cmbCategory.Items.Add($cat) | Out-Null }
    $cmbCategory.SelectedIndex = 0
    $form.Controls.Add($cmbCategory)

    # -- NUEVO: CAJA DE BuSQUEDA --
    $lblSearch = New-Object System.Windows.Forms.Label
    $lblSearch.Text = "Buscar:"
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
    $btnRefresh.Text = "Refrescar"
    $btnRefresh.Location = New-Object System.Drawing.Point(700, 18)
    $btnRefresh.Size = New-Object System.Drawing.Size(100, 26)
    $btnRefresh.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnRefresh.ForeColor = [System.Drawing.Color]::White
    $btnRefresh.FlatStyle = "Flat"
    $form.Controls.Add($btnRefresh)

    # --- 3. DATAGRIDVIEW (TABLA CENTRAL) ---
    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Location = New-Object System.Drawing.Point(20, 60)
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
    $colCheck.HeaderText = "X"
    $colCheck.Width = 30
    $colCheck.Name = "Check"
    $grid.Columns.Add($colCheck) | Out-Null

    $colName = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colName.HeaderText = "Servicio"
    $colName.Name = "Name"
    $colName.ReadOnly = $true
    $colName.Width = 200
    $grid.Columns.Add($colName) | Out-Null

    $colStatus = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colStatus.HeaderText = "Estado Actual"
    $colStatus.Name = "Status"
    $colStatus.ReadOnly = $true
    $colStatus.Width = 120
    $grid.Columns.Add($colStatus) | Out-Null
    
    $colStartup = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colStartup.HeaderText = "Inicio"
    $colStartup.Name = "Startup"
    $colStartup.ReadOnly = $true
    $colStartup.Width = 100
    $grid.Columns.Add($colStartup) | Out-Null

    $colDefault = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colDefault.HeaderText = "Recomendado"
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
    $grpDesc.Text = "Descripcion del Servicio"
    $grpDesc.ForeColor = [System.Drawing.Color]::Silver
    $grpDesc.Location = New-Object System.Drawing.Point(20, 470)
    $grpDesc.Size = New-Object System.Drawing.Size(890, 80)
    $form.Controls.Add($grpDesc)

    $lblDesc = New-Object System.Windows.Forms.Label
    $lblDesc.Text = "Selecciona un servicio para ver su descripcion..."
    $lblDesc.Location = New-Object System.Drawing.Point(10, 20)
    $lblDesc.Size = New-Object System.Drawing.Size(870, 50)
    $lblDesc.ForeColor = [System.Drawing.Color]::White
    $grpDesc.Controls.Add($lblDesc)

    # --- 5. BOTONES DE ACCION ---
    $btnDisable = New-Object System.Windows.Forms.Button
    $btnDisable.Text = "DESHABILITAR SELECCIONADOS"
    $btnDisable.Location = New-Object System.Drawing.Point(650, 560)
    $btnDisable.Size = New-Object System.Drawing.Size(260, 40)
    $btnDisable.BackColor = [System.Drawing.Color]::Crimson
    $btnDisable.ForeColor = [System.Drawing.Color]::White
    $btnDisable.FlatStyle = "Flat"
    $btnDisable.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnDisable)

    $btnRestore = New-Object System.Windows.Forms.Button
    $btnRestore.Text = "Restaurar / Habilitar (Default)"
    $btnRestore.Location = New-Object System.Drawing.Point(380, 560)
    $btnRestore.Size = New-Object System.Drawing.Size(260, 40)
    $btnRestore.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnRestore.ForeColor = [System.Drawing.Color]::LightGreen
    $btnRestore.FlatStyle = "Flat"
    $form.Controls.Add($btnRestore)

    $btnSelectAll = New-Object System.Windows.Forms.Button
    $btnSelectAll.Text = "Marcar Todo"
    $btnSelectAll.Location = New-Object System.Drawing.Point(20, 565)
    $btnSelectAll.Size = New-Object System.Drawing.Size(120, 30)
    $btnSelectAll.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnSelectAll.FlatStyle = "Flat"
    $form.Controls.Add($btnSelectAll)

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = "Listo."
    $lblStatus.Location = New-Object System.Drawing.Point(20, 608)
    $lblStatus.AutoSize = $true
    $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
    $form.Controls.Add($lblStatus)

    $progressBar = New-Object System.Windows.Forms.ProgressBar
    $progressBar.Location = New-Object System.Drawing.Point(20, 630)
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

        # 1. Filtrar por categoria
        $filterCat = $cmbCategory.SelectedItem
        $itemsToShow = if ($filterCat -eq "--- TODAS LAS CATEGORIAS ---") {
            @($script:ServiceCatalog)
        } else {
            @($script:ServiceCatalog | Where-Object { $_.Category -eq $filterCat })
        }

        # 2. Filtrar por Texto de Busqueda
        $searchText = $txtSearch.Text.Trim()
        if (-not [string]::IsNullOrWhiteSpace($searchText)) {
            $itemsToShow = @($itemsToShow | Where-Object {
                $_.Name.IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                ([string]$_.Description).IndexOf($searchText, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
            })
        }

        # 3. Poblar Grid
        foreach ($item in $itemsToShow) {
            $svc = $liveServices[$item.Name]

            $rowId = $grid.Rows.Add()
            $row = $grid.Rows[$rowId]

            $row.Cells["Name"].Value = $item.Name
            $row.Cells["Category"].Value = $item.Category
            $row.Cells["Default"].Value = $item.DefaultStartupType

            $serviceCache[$item.Name] = $item

            if ($svc) {
                if ($svc.StartMode -eq 'Disabled') {
                    $row.Cells["Startup"].Value = "Deshabilitado"
                    $row.Cells["Status"].Value = "Desactivado"
                    $row.Cells["Status"].Style.ForeColor = [System.Drawing.Color]::Salmon
                    $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::White
                } else {
                    $row.Cells["Startup"].Value = $svc.StartMode
                    if ($svc.State -eq 'Running') {
                        $row.Cells["Status"].Value = "Ejecutando"
                        $row.Cells["Status"].Style.ForeColor = [System.Drawing.Color]::LightGreen
                        $row.Cells["Name"].Style.Font = $boldGridFont
                    } else {
                        $row.Cells["Status"].Value = "Detenido"
                        $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::White
                    }
                }
            } else {
                $row.Cells["Status"].Value = "No Instalado"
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
        $btnDisable.Enabled   = $enabled
        $btnRestore.Enabled   = $enabled
        $btnSelectAll.Enabled = $enabled
        $btnRefresh.Enabled   = $enabled
        $cmbCategory.Enabled  = $enabled
        $txtSearch.Enabled    = $enabled
        $form.Cursor = if ($Busy) { [System.Windows.Forms.Cursors]::WaitCursor } else { [System.Windows.Forms.Cursors]::Default }
    }

    # --- FUNCION DE CARGA REAL (WMI SOLO AL INICIAR / REFRESCAR / APLICAR) ---
    $LoadGrid = {
        & $SetBusy -Busy $true
        $lblStatus.Text = "Consultando servicios de Windows..."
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
            Write-Warning "Error leyendo servicios WMI: $($_.Exception.Message)"
        } finally {
            $progressBar.Visible = $false
            $progressBar.Style = "Continuous"
            $progressBar.Value = 0
            & $SetBusy -Busy $false
        }
        & $RenderGrid
        $lblStatus.Text = "Servicios listados: $($grid.Rows.Count)"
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
                $lblDesc.Text = $serviceCache[$name].Description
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
            [System.Windows.Forms.MessageBox]::Show("No has seleccionado ningun servicio instalado.", "Aviso", 0, 48) | Out-Null
            return
        }

        try {
            $impacts = @($targets | ForEach-Object { Get-AegisServiceDisableImpact -Name $_ })
        } catch {
            [System.Windows.Forms.MessageBox]::Show("No se pudo evaluar el impacto de los servicios seleccionados:`n$($_.Exception.Message)", "Error", 0, 16) | Out-Null
            return
        }
        if ($Mode -eq 'Disable' -and @($impacts | Where-Object IsCritical).Count -gt 0) {
            [System.Windows.Forms.MessageBox]::Show('La seleccion contiene un servicio esencial protegido. La operacion fue cancelada.', 'Servicios protegidos', 0, 16) | Out-Null
            return
        }
        $dependentNames = @($impacts | ForEach-Object ActiveDependents | Sort-Object -Unique)
        if ($Mode -eq 'Disable' -and $dependentNames.Count -gt 0) {
            $dependencyWarning = "Los siguientes servicios dependen de la seleccion y pueden dejar de funcionar:`n`n$($dependentNames -join ', ')`n`nContinuar?"
            if ([System.Windows.Forms.MessageBox]::Show($dependencyWarning, 'Impacto de dependencias', 4, 48) -ne 'Yes') { return }
        }

        $confirmMsg = if ($Mode -eq 'Disable') {
            "Deshabilitar $($targets.Count) servicios? Esto detendra su ejecucion."
        } else {
            "Restaurar $($targets.Count) servicios a su estado recomendado?"
        }

        if ([System.Windows.Forms.MessageBox]::Show($confirmMsg, "Confirmar", 4, 32) -ne 'Yes') { return }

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
                $lblStatus.Text = "Procesando ($($doneCount + 1)/$($targets.Count)): $svcName..."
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
        $resultLines.Add("Servicios modificados correctamente: $successCount")
        if ($pendingReboot.Count -gt 0) {
            $resultLines.Add("Pendientes de reinicio (en uso o no detenibles en vivo): $($pendingReboot -join ', ')")
        }
        if ($failedServices.Count -gt 0) {
            $resultLines.Add("Con error ($($failedServices.Count)): $($failedServices -join ', ')")
            $resultLines.Add("Revisa Logs\Registro.log para mas detalles.")
        } elseif ($errorCount -gt 0) {
            $resultLines.Add("Ocurrieron $errorCount error(es). Revisa Logs\Registro.log.")
        }
        $resultIcon = if ($errorCount -eq 0 -and $pendingReboot.Count -eq 0) { 64 } else { 48 }
        [System.Windows.Forms.MessageBox]::Show(($resultLines -join "`n`n"), "Servicios", 0, $resultIcon) | Out-Null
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
# =================================================================
#  Modulo-Red
#
#  CONTENIDO   : Show-NetworkDiagnosticsMenu
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-AegisJsonAtomic          : escritura atomica de archivos JSON (snapshots/config)
#    - Invoke-AegisNativeProcess      : ejecucion controlada de procesos nativos (wevtutil, dism, robocopy, etc.)
#    - New-AegisOperationJournal      : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal : cierra y guarda la bitacora de una operacion
#
#  CARGA       : . "$PSScriptRoot\Modulo-Red.ps1"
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

function Show-NetworkDiagnosticsMenu {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    # --- 1. CONFIGURACION DEL FORMULARIO ---
    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisString 'network.form_title'
    $form.Size = New-Object System.Drawing.Size(1000, 720)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $form.ForeColor = [System.Drawing.Color]::White

    # --- 2. PANELES ---
    $pnlLeft = New-Object System.Windows.Forms.Panel
    $pnlLeft.Location = New-Object System.Drawing.Point(10, 10)
    $pnlLeft.Size = New-Object System.Drawing.Size(290, 660)
    $pnlLeft.BackColor = [System.Drawing.Color]::FromArgb(40, 40, 40)
    $form.Controls.Add($pnlLeft)

    # --- SECCION 1: ESTADO EN VIVO ---
    $grpStatus = New-Object System.Windows.Forms.GroupBox
    $grpStatus.Text = Get-AegisString 'network.grp_status'
    $grpStatus.ForeColor = [System.Drawing.Color]::LightGray
    $grpStatus.Location = New-Object System.Drawing.Point(10, 10)
    $grpStatus.Size = New-Object System.Drawing.Size(270, 80)
    $pnlLeft.Controls.Add($grpStatus)

    $lblConnStatus = New-Object System.Windows.Forms.Label
    $lblConnStatus.Text = Get-AegisString 'network.status_analyzing'
    $lblConnStatus.Location = New-Object System.Drawing.Point(15, 25)
    $lblConnStatus.AutoSize = $true
    $lblConnStatus.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
    $grpStatus.Controls.Add($lblConnStatus)

    $lblPublicIP = New-Object System.Windows.Forms.Label
    $lblPublicIP.Text = "IP Pub: ..."
    $lblPublicIP.Location = New-Object System.Drawing.Point(15, 50)
    $lblPublicIP.AutoSize = $true
    $lblPublicIP.ForeColor = [System.Drawing.Color]::Cyan
    $grpStatus.Controls.Add($lblPublicIP)

    # --- SECCION 2: DIAGNOSTICO INTELIGENTE ---
    $grpDiag = New-Object System.Windows.Forms.GroupBox
    $grpDiag.Text = Get-AegisString 'network.grp_diag'
    $grpDiag.ForeColor = [System.Drawing.Color]::Cyan
    $grpDiag.Location = New-Object System.Drawing.Point(10, 100)
    $grpDiag.Size = New-Object System.Drawing.Size(270, 240)
    $pnlLeft.Controls.Add($grpDiag)

    $btnSmartDiag = New-Object System.Windows.Forms.Button
    $btnSmartDiag.Text = Get-AegisString 'network.btn_smart_diag'
    $btnSmartDiag.Location = New-Object System.Drawing.Point(15, 25)
    $btnSmartDiag.Size = New-Object System.Drawing.Size(240, 40)
    $btnSmartDiag.BackColor = [System.Drawing.Color]::Teal
    $btnSmartDiag.ForeColor = [System.Drawing.Color]::White
    $btnSmartDiag.FlatStyle = "Flat"
    $btnSmartDiag.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $grpDiag.Controls.Add($btnSmartDiag)

    $btnIpConfig = New-Object System.Windows.Forms.Button
    $btnIpConfig.Text = Get-AegisString 'network.btn_ipconfig'
    $btnIpConfig.Location = New-Object System.Drawing.Point(15, 75)
    $btnIpConfig.Size = New-Object System.Drawing.Size(240, 30)
    $btnIpConfig.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnIpConfig.ForeColor = [System.Drawing.Color]::White
    $btnIpConfig.FlatStyle = "Flat"
    $grpDiag.Controls.Add($btnIpConfig)

    $btnTrace = New-Object System.Windows.Forms.Button
    $btnTrace.Text = Get-AegisString 'network.btn_tracert'
    $btnTrace.Location = New-Object System.Drawing.Point(15, 115)
    $btnTrace.Size = New-Object System.Drawing.Size(240, 30)
    $btnTrace.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnTrace.ForeColor = [System.Drawing.Color]::White
    $btnTrace.FlatStyle = "Flat"
    $grpDiag.Controls.Add($btnTrace)

    $btnNslookup = New-Object System.Windows.Forms.Button
    $btnNslookup.Text = Get-AegisString 'network.btn_nslookup'
    $btnNslookup.Location = New-Object System.Drawing.Point(15, 155)
    $btnNslookup.Size = New-Object System.Drawing.Size(240, 30)
    $btnNslookup.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnNslookup.ForeColor = [System.Drawing.Color]::White
    $btnNslookup.FlatStyle = "Flat"
    $grpDiag.Controls.Add($btnNslookup)
    
    $btnArp = New-Object System.Windows.Forms.Button
    $btnArp.Text = Get-AegisString 'network.btn_arp'
    $btnArp.Location = New-Object System.Drawing.Point(15, 195)
    $btnArp.Size = New-Object System.Drawing.Size(240, 30)
    $btnArp.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnArp.ForeColor = [System.Drawing.Color]::White
    $btnArp.FlatStyle = "Flat"
    $grpDiag.Controls.Add($btnArp)

    # --- SECCION 3: REPARACION ---
    $grpRepair = New-Object System.Windows.Forms.GroupBox
    $grpRepair.Text = Get-AegisString 'network.grp_repair'
    $grpRepair.ForeColor = [System.Drawing.Color]::Orange
    $grpRepair.Location = New-Object System.Drawing.Point(10, 350)
    $grpRepair.Size = New-Object System.Drawing.Size(270, 200)
    $pnlLeft.Controls.Add($grpRepair)

    $btnFlush = New-Object System.Windows.Forms.Button
    $btnFlush.Text = Get-AegisString 'network.btn_flush_dns'
    $btnFlush.Location = New-Object System.Drawing.Point(15, 30)
    $btnFlush.Size = New-Object System.Drawing.Size(240, 35)
    $btnFlush.BackColor = [System.Drawing.Color]::FromArgb(70, 50, 50)
    $btnFlush.ForeColor = [System.Drawing.Color]::White
    $btnFlush.FlatStyle = "Flat"
    $grpRepair.Controls.Add($btnFlush)

    $btnRenew = New-Object System.Windows.Forms.Button
    $btnRenew.Text = Get-AegisString 'network.btn_renew_ip'
    $btnRenew.Location = New-Object System.Drawing.Point(15, 75)
    $btnRenew.Size = New-Object System.Drawing.Size(240, 35)
    $btnRenew.BackColor = [System.Drawing.Color]::FromArgb(70, 50, 50)
    $btnRenew.ForeColor = [System.Drawing.Color]::White
    $btnRenew.FlatStyle = "Flat"
    $grpRepair.Controls.Add($btnRenew)

    $btnReset = New-Object System.Windows.Forms.Button
    $btnReset.Text = Get-AegisString 'network.btn_reset_net'
    $btnReset.Location = New-Object System.Drawing.Point(15, 120)
    $btnReset.Size = New-Object System.Drawing.Size(240, 35)
    $btnReset.BackColor = [System.Drawing.Color]::Maroon
    $btnReset.ForeColor = [System.Drawing.Color]::White
    $btnReset.FlatStyle = "Flat"
    $btnReset.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $grpRepair.Controls.Add($btnReset)
    
    $lblResetWarn = New-Object System.Windows.Forms.Label
    $lblResetWarn.Text = Get-AegisString 'network.lbl_reset_warn'
    $lblResetWarn.Location = New-Object System.Drawing.Point(15, 165)
    $lblResetWarn.AutoSize = $true
    $lblResetWarn.ForeColor = [System.Drawing.Color]::Gray
    $lblResetWarn.Font = New-Object System.Drawing.Font("Segoe UI", 8)
    $grpRepair.Controls.Add($lblResetWarn)

    # --- BOTONES INFERIORES ---
    $btnExport = New-Object System.Windows.Forms.Button
    $btnExport.Text = Get-AegisString 'network.btn_export_log'
    $btnExport.Location = New-Object System.Drawing.Point(10, 570)
    $btnExport.Size = New-Object System.Drawing.Size(130, 30)
    $btnExport.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 50)
    $btnExport.FlatStyle = "Flat"
    $btnExport.ForeColor = [System.Drawing.Color]::White
    $pnlLeft.Controls.Add($btnExport)

    $btnClearLog = New-Object System.Windows.Forms.Button
    $btnClearLog.Text = Get-AegisString 'network.btn_clear_log'
    $btnClearLog.Location = New-Object System.Drawing.Point(150, 570)
    $btnClearLog.Size = New-Object System.Drawing.Size(130, 30)
    $btnClearLog.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 50)
    $btnClearLog.FlatStyle = "Flat"
    $btnClearLog.ForeColor = [System.Drawing.Color]::White
    $pnlLeft.Controls.Add($btnClearLog)

    $lblNetStatus = New-Object System.Windows.Forms.Label
    $lblNetStatus.Text = Get-AegisString 'network.status_ready'
    $lblNetStatus.Location = New-Object System.Drawing.Point(10, 610)
    $lblNetStatus.Size = New-Object System.Drawing.Size(270, 18)
    $lblNetStatus.ForeColor = [System.Drawing.Color]::Yellow
    $pnlLeft.Controls.Add($lblNetStatus)

    $progressBar = New-Object System.Windows.Forms.ProgressBar
    $progressBar.Location = New-Object System.Drawing.Point(10, 632)
    $progressBar.Size = New-Object System.Drawing.Size(270, 14)
    $progressBar.Style = "Continuous"
    $progressBar.Visible = $false
    $pnlLeft.Controls.Add($progressBar)

    # --- 3. CONSOLA VIRTUAL (OUTPUT) ---
    $fontConsoleRegular = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Regular)
    $fontConsoleBold = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)

    $consoleBox = New-Object System.Windows.Forms.RichTextBox
    $consoleBox.Location = New-Object System.Drawing.Point(310, 10)
    $consoleBox.Size = New-Object System.Drawing.Size(660, 660)
    $consoleBox.BackColor = [System.Drawing.Color]::FromArgb(10, 10, 15)
    $consoleBox.ForeColor = [System.Drawing.Color]::LightGreen
    $consoleBox.Font = $fontConsoleRegular
    $consoleBox.ReadOnly = $true
    $consoleBox.ScrollBars = "Vertical"
    $form.Controls.Add($consoleBox)

    # --- TOOLTIPS ---
    $tt = New-Object System.Windows.Forms.ToolTip
    $tt.SetToolTip($btnSmartDiag, (Get-AegisString 'network.tt_smart_diag'))
    $tt.SetToolTip($btnReset, (Get-AegisString 'network.tt_reset_net'))

    # --- HELPER TCP RAPIDO CON TIMEOUT ACOTADO ---
    $TestTcpFast = {
        param([string]$HostName, [int]$Port = 443, [int]$TimeoutMs = 2000)
        $client = $null
        try {
            $client = New-Object System.Net.Sockets.TcpClient
            $iar = $client.BeginConnect($HostName, $Port, $null, $null)
            if (-not $iar.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
                return $false
            }
            $client.EndConnect($iar)
            return $client.Connected
        } catch {
            return $false
        } finally {
            if ($client) { try { $client.Close() } catch { }; try { $client.Dispose() } catch { } }
        }
    }

    # --- FUNCIONES DE LOGGING ---
    $LogToBox = {
        param($Msg, $Color = "LightGreen", $IsHeader = $false, $IsBold = $false)
        
        $consoleBox.SelectionStart = $consoleBox.TextLength
        $consoleBox.SelectionLength = 0
        $consoleBox.SelectionColor = [System.Drawing.Color]::FromName($Color)
        $consoleBox.SelectionFont = if ($IsBold) { $fontConsoleBold } else { $fontConsoleRegular }
        
        $timestamp = Get-Date -Format "HH:mm:ss"
        
        if ($IsHeader) {
            $consoleBox.AppendText("`r`n" + ("=" * 60) + "`r`n")
            $consoleBox.AppendText(" [$timestamp]  $Msg`r`n")
            $consoleBox.AppendText(("=" * 60) + "`r`n")
        } else {
            if ($Msg -match "^\s*$") { $consoleBox.AppendText("$Msg`r`n") }
            else { $consoleBox.AppendText(" [$timestamp] $Msg`r`n") }
        }
        $consoleBox.ScrollToCaret()
    }

    # --- FUNCION: EJECUCION NATIVA CONTROLADA ---
    $RunAsyncProcess = {
        param($Exe, [string[]]$ArgumentList, $Title, $ClearConsole = $true, [int]$TimeoutSeconds = 120)
        
        if ($ClearConsole) { $consoleBox.Clear() }
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $pnlLeft.Enabled = $false
        $lblNetStatus.Text = Get-AegisString 'network.status_running' $Title
        $lblNetStatus.ForeColor = [System.Drawing.Color]::Cyan
        $progressBar.Style = "Marquee"
        $progressBar.MarqueeAnimationSpeed = 30
        $progressBar.Visible = $true
        & $LogToBox -Msg (Get-AegisString 'network.log_running' $Title) -IsHeader $true -Color "Cyan"
        $form.Refresh()
        [System.Windows.Forms.Application]::DoEvents()
        $succeeded = $false
        try {
            $nativeResult = Invoke-AegisNativeProcess -FilePath $Exe -ArgumentList $ArgumentList -TimeoutSeconds $TimeoutSeconds -NoThrow
            $stdout = $nativeResult.StdOut
            $err = $nativeResult.StdErr
            $succeeded = [bool]$nativeResult.Succeeded

            foreach ($line in @($stdout -split "`r?`n")) {
                if ([string]::IsNullOrWhiteSpace($line)) { continue }
                $c = "White"
                if ($line -match "error|fallo|failed|unreachable|agotado|timed out") { $c = "Salmon" }
                elseif ($line -match "reply|respuesta|ms") { $c = "LightGreen" }
                elseif ($line -match "tracing|trazando|haciendo ping") { $c = "Yellow" }
                if ($line -match "IPv4") { $c = "Cyan" }
                $consoleBox.SelectionStart = $consoleBox.TextLength
                $consoleBox.SelectionLength = 0
                $consoleBox.SelectionFont = $fontConsoleRegular
                $consoleBox.SelectionColor = [System.Drawing.Color]::FromName($c)
                $consoleBox.AppendText("$line`r`n")
            }
            
            # --- NUEVO BLOQUE DE MANEJO DE STDERR ---
            if (-not [string]::IsNullOrWhiteSpace($err)) {
                # Procesar STDERR línea por línea para mayor precisión
                foreach ($errLine in @($err -split "`r?`n")) {
                    if ([string]::IsNullOrWhiteSpace($errLine)) { continue }
                    
                    # Ignorar la advertencia común de nslookup en múltiples idiomas
                    if ($errLine -notmatch "Non-authoritative|autoritativa") { 
                        & $LogToBox -Msg $errLine.Trim() -Color "Salmon"
                    }
                }
            }
            if (-not $nativeResult.Succeeded) {
                $detail = if ($nativeResult.TimedOut) { Get-AegisString 'network.detail_timeout' } else { Get-AegisString 'network.detail_exit_code' $nativeResult.ExitCode }
                & $LogToBox -Msg (Get-AegisString 'network.log_proc_failed' $detail) -Color "Salmon"
            }
        } catch {
            $succeeded = $false
            & $LogToBox -Msg (Get-AegisString 'network.log_proc_crit_err' $_) -Color "Red"
        } finally {
            $progressBar.Visible = $false
            $progressBar.Style = "Continuous"
            $progressBar.Value = 0
            $pnlLeft.Enabled = $true
            $lblNetStatus.Text = if ($succeeded) { Get-AegisString 'network.status_completed' } else { Get-AegisString 'network.status_completed_errors' }
            $lblNetStatus.ForeColor = if ($succeeded) { [System.Drawing.Color]::LightGreen } else { [System.Drawing.Color]::Orange }
            $form.Cursor = [System.Windows.Forms.Cursors]::Default
        }
        & $LogToBox -Msg (Get-AegisString 'network.log_proc_end') -Color "Gray"
        return $succeeded
    }

    # --- FUNCION: DIAGNOSTICO POR CAPAS ---
    $RunSmartDiag = {
        $consoleBox.Clear()
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $pnlLeft.Enabled = $false
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = 5
        $progressBar.Visible = $true
        try {
            $lblNetStatus.Text = Get-AegisString 'network.diag_step1_status'
            $lblNetStatus.ForeColor = [System.Drawing.Color]::Cyan
            & $LogToBox -Msg (Get-AegisString 'network.diag_header') -IsHeader $true -Color "Cyan"
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()
            
            $success = $true
            $activeAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up')
            & $LogToBox -Msg (Get-AegisString 'network.diag_step1_log') -Color "Yellow" -IsBold $true
            if ($activeAdapters.Count -eq 0) {
                & $LogToBox -Msg (Get-AegisString 'network.diag_step1_fail') -Color "Red"
                $success = $false
            } else {
                & $LogToBox -Msg (Get-AegisString 'network.diag_step1_ok' ($activeAdapters.Name -join ', ')) -Color "LightGreen"
            }
            $progressBar.Value = 1
            $lblNetStatus.Text = Get-AegisString 'network.diag_step2_status'
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()

            # 2. Ruta y gateway. ICMP es informativo, no decide por si solo.
            & $LogToBox -Msg (Get-AegisString 'network.diag_step2_log') -Color "Yellow" -IsBold $true
            $gateway = Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue |
                Where-Object { $_.NextHop -and $_.NextHop -ne '0.0.0.0' } |
                Sort-Object RouteMetric, InterfaceMetric |
                Select-Object -First 1 -ExpandProperty NextHop
            if ($gateway) {
                $pingSender = $null
                try {
                    $pingSender = New-Object System.Net.NetworkInformation.Ping
                    $reply = $pingSender.Send($gateway, 1000)
                    if ($reply.Status -eq 'Success') {
                        & $LogToBox -Msg (Get-AegisString 'network.diag_step2_ok' $gateway $reply.RoundtripTime) -Color "LightGreen"
                    } else {
                        & $LogToBox -Msg (Get-AegisString 'network.diag_step2_warn_icmp' $gateway) -Color "Orange"
                    }
                } catch {
                    & $LogToBox -Msg (Get-AegisString 'network.diag_step2_warn_err') -Color "Orange"
                } finally {
                    if ($pingSender) { $pingSender.Dispose() }
                }
            } else {
                & $LogToBox -Msg (Get-AegisString 'network.diag_step2_fail') -Color "Red"
                $success = $false
            }
            $progressBar.Value = 2
            $lblNetStatus.Text = Get-AegisString 'network.diag_step3_status'
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()

            # 3. DNS
            & $LogToBox -Msg (Get-AegisString 'network.diag_step3_log') -Color "Yellow" -IsBold $true
            try {
                $dns = [System.Net.Dns]::GetHostAddresses('www.microsoft.com')
                if (-not $dns) { throw 'Sin respuestas DNS.' }
                & $LogToBox -Msg (Get-AegisString 'network.diag_step3_ok' $dns[0].IPAddressToString) -Color "LightGreen"
            } catch {
                & $LogToBox -Msg (Get-AegisString 'network.diag_step3_fail') -Color "Red"
                $success = $false
            }
            $progressBar.Value = 3
            $lblNetStatus.Text = Get-AegisString 'network.diag_step4_status'
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()

            # 4. TCP 443 confirma salida aunque ICMP este bloqueado.
            & $LogToBox -Msg (Get-AegisString 'network.diag_step4_log') -Color "Yellow" -IsBold $true
            if (& $TestTcpFast -HostName 'www.microsoft.com' -Port 443 -TimeoutMs 3000) {
                & $LogToBox -Msg (Get-AegisString 'network.diag_step4_ok') -Color "LightGreen"
            } else {
                & $LogToBox -Msg (Get-AegisString 'network.diag_step4_fail') -Color "Red"
                $success = $false
            }
            $progressBar.Value = 4
            $lblNetStatus.Text = Get-AegisString 'network.diag_step5_status'
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()

            $ipv6Default = Get-NetRoute -AddressFamily IPv6 -DestinationPrefix '::/0' -ErrorAction SilentlyContinue | Select-Object -First 1
            $vpnAdapters = @($activeAdapters | Where-Object { $_.InterfaceDescription -match 'VPN|TAP|TUN|WireGuard|Virtual' })
            $proxy = try { (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop).ProxyEnable } catch { 0 }
            $ipv6Text = if ($ipv6Default) { Get-AegisString 'network.ctx_available' } else { Get-AegisString 'network.ctx_no_route' }
            $proxyText = if ($proxy) { Get-AegisString 'network.ctx_active' } else { Get-AegisString 'network.ctx_inactive' }
            & $LogToBox -Msg (Get-AegisString 'network.diag_context' $ipv6Text $vpnAdapters.Count $proxyText) -Color "Gray"
            $progressBar.Value = 5

            if ($success) {
                & $LogToBox -Msg (Get-AegisString 'network.diag_conclusion_ok') -Color "Cyan" -IsBold $true
            } else {
                & $LogToBox -Msg (Get-AegisString 'network.diag_conclusion_fail') -Color "Salmon" -IsBold $true
            }
        } finally {
            $progressBar.Visible = $false
            $progressBar.Value = 0
            $pnlLeft.Enabled = $true
            $lblNetStatus.Text = Get-AegisString 'network.diag_status_done'
            $lblNetStatus.ForeColor = [System.Drawing.Color]::LightGreen
            $form.Cursor = [System.Windows.Forms.Cursors]::Default
        }
    }

    # --- EVENTOS ---
    $btnSmartDiag.Add_Click({ & $RunSmartDiag })
    $btnIpConfig.Add_Click({ & $RunAsyncProcess -Exe "ipconfig.exe" -ArgumentList @('/all') -Title (Get-AegisString 'network.title_ipconfig') | Out-Null })
    $btnTrace.Add_Click({ & $RunAsyncProcess -Exe "tracert.exe" -ArgumentList @('-d','1.1.1.1') -Title (Get-AegisString 'network.title_tracert') | Out-Null })
    $btnNslookup.Add_Click({ & $RunAsyncProcess -Exe "nslookup.exe" -ArgumentList @('www.microsoft.com') -Title (Get-AegisString 'network.title_nslookup') | Out-Null })
    $btnArp.Add_Click({ & $RunAsyncProcess -Exe "arp.exe" -ArgumentList @('-a') -Title (Get-AegisString 'network.title_arp') | Out-Null })

    $btnFlush.Add_Click({ & $RunAsyncProcess -Exe "ipconfig.exe" -ArgumentList @('/flushdns') -Title (Get-AegisString 'network.title_flushdns') | Out-Null })
    $btnRenew.Add_Click({ 
        if ([System.Windows.Forms.MessageBox]::Show((Get-AegisString 'network.confirm_renew'), (Get-AegisString 'common.confirm'), 'YesNo') -eq 'Yes') {
            & $RunAsyncProcess -Exe "ipconfig.exe" -ArgumentList @('/release') -Title (Get-AegisString 'network.title_ip_release') | Out-Null
            & $RunAsyncProcess -Exe "ipconfig.exe" -ArgumentList @('/renew') -Title (Get-AegisString 'network.title_ip_renew') -ClearConsole $false | Out-Null
        }
    })

    $btnReset.Add_Click({
        if ([System.Windows.Forms.MessageBox]::Show((Get-AegisString 'network.confirm_reset'), (Get-AegisString 'network.title_confirm_reset'), 'YesNo', 'Warning') -eq 'Yes') {
            $journal = $null
            try {
                $networkSnapshot = [ordered]@{
                    CreatedAt=(Get-Date).ToString('o')
                    IPConfiguration=@(Get-NetIPConfiguration -Detailed -ErrorAction SilentlyContinue)
                    Dns=@(Get-DnsClientServerAddress -ErrorAction SilentlyContinue)
                    Adapters=@(Get-NetAdapter -ErrorAction SilentlyContinue | Select-Object Name,InterfaceDescription,Status,MacAddress,LinkSpeed)
                    WinHttpProxy=(Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('winhttp','show','proxy') -TimeoutSeconds 30 -NoThrow).StdOut
                }
                $snapshotPath = Join-Path (Split-Path -Parent $PSScriptRoot) ("Backup\Network\NetworkBeforeReset_" + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.json')
                Write-AegisJsonAtomic -InputObject $networkSnapshot -Path $snapshotPath -Depth 20
                $journal = New-AegisOperationJournal -Module 'Red' -Action 'ResetNetwork' -Targets @('Winsock','TCP/IP') -Metadata @{ Snapshot=$snapshotPath }

                $winsockOk = & $RunAsyncProcess -Exe "netsh.exe" -ArgumentList @('winsock','reset') -Title (Get-AegisString 'network.title_winsock_reset')
                $ipOk = & $RunAsyncProcess -Exe "netsh.exe" -ArgumentList @('int','ip','reset') -Title (Get-AegisString 'network.title_tcpip_reset') -ClearConsole $false

                $status = if ($winsockOk -and $ipOk) { 'Completed' } elseif ($winsockOk -or $ipOk) { 'Partial' } else { 'Failed' }
                $results = @(
                    "Snapshot: $snapshotPath",
                    "WinsockReset: $(if($winsockOk){'OK'}else{'Failed'})",
                    "TcpIpReset: $(if($ipOk){'OK'}else{'Failed'})"
                )
                Complete-AegisOperationJournal -Journal $journal -Status $status -Results $results | Out-Null

                if ($status -eq 'Completed') {
                    [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'network.msg_reset_ok'), (Get-AegisString 'network.title_info'), 0, 64) | Out-Null
                } else {
                    [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'network.msg_reset_warn' $status), (Get-AegisString 'common.warning'), 0, 48) | Out-Null
                }
            } catch {
                if ($journal) { Complete-AegisOperationJournal -Journal $journal -Status Failed -Results @($_.Exception.Message) | Out-Null }
                [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'network.msg_reset_err' $_.Exception.Message), (Get-AegisString 'common.error'), 0, 16) | Out-Null
            }
        }
    })

    $btnClearLog.Add_Click({ $consoleBox.Clear() })

    $btnExport.Add_Click({
        $sfd = New-Object System.Windows.Forms.SaveFileDialog
        $sfd.Filter = Get-AegisString 'network.dlg_filter_txt'
        $sfd.FileName = Get-AegisString 'network.export_filename' (Get-Date -Format 'yyyyMMdd_HHmm')
        try {
            if ($sfd.ShowDialog() -eq 'OK') {
                $consoleBox.Text | Out-File -LiteralPath $sfd.FileName -Encoding UTF8 -ErrorAction Stop
                [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'network.msg_log_saved'), (Get-AegisString 'network.title_success'), 0, 64) | Out-Null
            }
        } catch {
            [System.Windows.Forms.MessageBox]::Show((Get-AegisString 'network.msg_log_err' $_.Exception.Message), (Get-AegisString 'common.error'), 0, 16) | Out-Null
        } finally {
            $sfd.Dispose()
        }
    })

    $lblPublicIP.Text = Get-AegisString 'network.public_ip_prompt'
    $lblPublicIP.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblPublicIP.Add_Click({
        try {
            $lblPublicIP.Text = Get-AegisString 'network.public_ip_querying'
            [System.Windows.Forms.Application]::DoEvents()
            $web = Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 5 -ErrorAction Stop
            $lblPublicIP.Text = Get-AegisString 'network.public_ip_value' $web.ip
        } catch { $lblPublicIP.Text = Get-AegisString 'network.public_ip_unavailable' }
    })

    # Estado inicial local rapido; la IP publica solo se consulta por decision del usuario.
    $form.Add_Shown({
        & $LogToBox -Msg (Get-AegisString 'network.log_welcome') -Color "Gray"
        [System.Windows.Forms.Application]::DoEvents()

        try {
            $upAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up')
            if ($upAdapters.Count -eq 0) {
                $lblConnStatus.Text = Get-AegisString 'network.conn_no_network'
                $lblConnStatus.ForeColor = [System.Drawing.Color]::Salmon
            } elseif (& $TestTcpFast -HostName 'www.microsoft.com' -Port 443 -TimeoutMs 2000) {
                $lblConnStatus.Text = Get-AegisString 'network.conn_connected'
                $lblConnStatus.ForeColor = [System.Drawing.Color]::LightGreen
            } else {
                $lblConnStatus.Text = Get-AegisString 'network.conn_no_internet'
                $lblConnStatus.ForeColor = [System.Drawing.Color]::Salmon
            }
        } catch {
            $lblConnStatus.Text = Get-AegisString 'network.conn_error'
            $lblConnStatus.ForeColor = [System.Drawing.Color]::Red
        }
    })

    try {
        Set-AegisWindowTheme -Form $form
        $form.ShowDialog() | Out-Null
    } finally {
        if ($tt) { $tt.Dispose() }
        if ($fontConsoleRegular) { $fontConsoleRegular.Dispose() }
        if ($fontConsoleBold) { $fontConsoleBold.Dispose() }
        if ($form) { $form.Dispose() }
    }
}
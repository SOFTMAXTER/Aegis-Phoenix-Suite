# =================================================================
#  Modulo-Eventos
#
#  CONTENIDO   : Show-EventLogAnalyzerMenu
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log             : registro de eventos en el log de la suite
#    - Write-AegisJsonAtomic : escritura atomica de archivos JSON (snapshots/config)
#    - $script:Version       : version actual de la suite
#
#  CARGA       : . "$PSScriptRoot\Modulo-Eventos.ps1"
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

function Get-AegisEventIssueType {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [object]$Event
    )

    $provider = ([string]$Event.ProviderName).ToLowerInvariant()
    $eventId = [int64]$Event.Id

    # La pareja proveedor/ID es estable entre idiomas. El texto se usa solo
    # como complemento cuando Windows o un proveedor de terceros no expone
    # una pareja conocida.
    if ($provider -match '(^|[-_.])(disk|ntfs|storahci|stornvme|volmgr|partmgr)([-_.]|$)' -and
        $eventId -in @(7, 9, 11, 15, 51, 55, 57, 129, 140, 153, 157)) { return 'Disk Errors' }
    if ($provider -match 'kernel-pnp|driverframeworks-usermode|display|nvlddmkm|atikmdag|amdkmdag' -and
        $eventId -in @(14, 219, 4101, 10110, 10111)) { return 'Driver Issues' }
    if ($provider -match 'whea-logger|memorydiagnostics-results' -and
        $eventId -in @(17, 18, 19, 20, 46, 1101, 1201)) { return 'Memory Problems' }
    if ($provider -match 'dns-client|dhcp|tcpip|wlan-autoconfig' -and
        $eventId -in @(1001, 1002, 1014, 4199, 4227, 4231, 8001, 8002, 8003)) { return 'Network Failures' }
    if ($provider -match 'service control manager|grouppolicy|appxdeployment' -and
        ($eventId -in @(1129, 5973) -or ($eventId -ge 7000 -and $eventId -le 7045))) { return 'Startup Failures' }
    if ($provider -match 'application error|application hang|windows error reporting' -and
        $eventId -in @(1000, 1001, 1002)) { return 'Application Crashes' }
    if (($provider -match 'kernel-power' -and $eventId -eq 41) -or
        ($provider -match 'eventlog' -and $eventId -eq 6008) -or
        ($provider -match 'bugcheck' -and $eventId -eq 1001)) { return 'System Freezes' }
    if ($provider -match 'security-auditing' -and $eventId -in @(4625, 4771, 4776)) {
        if ($eventId -eq 4776) {
            # El ID 4776 se registra tanto en exito como en fallo de autenticacion NTLM; solo clasificar fallos
            $isAuditFailure = ($null -ne $Event.Keywords -and (([int64]$Event.Keywords -band [int64]0x10000000000000) -ne 0)) -or
                (@($Event.KeywordsDisplayNames) -match 'Audit Failure|Error de auditor')
            if (-not $isAuditFailure) { return $null }
        }
        return 'Security Failures'
    }

    $message = ([string]$Event.Message).ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($message)) { return $null }
    $supplementalPatterns = [ordered]@{
        'Disk Errors' = 'bad block|bloque defectuoso|disk reset|reinicio del disco|controller error|error del controlador'
        'Driver Issues' = 'driver_irql_not_less_or_equal|driver_power_state_failure|controlador dejo de responder|driver stopped responding'
        'Memory Problems' = 'memory_management|gestion de memoria|page fault|bad_pool_header|whea_uncorrectable_error'
        'Network Failures' = 'dns.*(fail|error)|dhcp.*(fail|error)|puerta de enlace.*no disponible|gateway.*unavailable'
        'Startup Failures' = 'service.*failed to start|servicio.*no pudo iniciar|group policy.*fail|directiva de grupo.*error'
        'Application Crashes' = 'faulting module|modulo con errores|stopped working|dejo de funcionar|application hang'
        'System Freezes' = 'dpc watchdog violation|critical process died|proceso critico murio|system thread exception'
    }
    foreach ($entry in $supplementalPatterns.GetEnumerator()) {
        if ($message -match $entry.Value) { return $entry.Key }
    }
    return $null
}

function Get-AegisEventIssueTypeLabel {
    [CmdletBinding()]
    param([string]$IssueType)

    switch ($IssueType) {
        'Disk Errors'         { return (Get-AegisString 'events.issue_type.disk_errors') }
        'Driver Issues'       { return (Get-AegisString 'events.issue_type.driver_issues') }
        'Memory Problems'     { return (Get-AegisString 'events.issue_type.memory_problems') }
        'Network Failures'    { return (Get-AegisString 'events.issue_type.network_failures') }
        'Startup Failures'    { return (Get-AegisString 'events.issue_type.startup_failures') }
        'Application Crashes' { return (Get-AegisString 'events.issue_type.application_crashes') }
        'System Freezes'      { return (Get-AegisString 'events.issue_type.system_freezes') }
        'Security Failures'   { return (Get-AegisString 'events.issue_type.security_failures') }
        default               { return $IssueType }
    }
}

function Get-AegisEventLevelLabel {
    [CmdletBinding()]
    param(
        [object]$Level,
        [bool]$IsSecurityFailure = $false
    )

    if ($IsSecurityFailure) {
        return (Get-AegisString 'events.level.audit_failure')
    }

    switch ([int]$Level) {
        1 { return (Get-AegisString 'events.level.critical') }
        2 { return (Get-AegisString 'events.level.error') }
        3 { return (Get-AegisString 'events.level.warning') }
        4 { return (Get-AegisString 'events.level.info') }
        default { return (Get-AegisString 'events.level.other') }
    }
}

function Get-AegisEventCatalogText {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Key,
        [string]$Fallback = ''
    )

    if (Get-Command -Name 'Get-AegisString' -ErrorAction SilentlyContinue) {
        $resolved = Get-AegisString -Key $Key
        if (-not [string]::IsNullOrWhiteSpace($resolved) -and $resolved -ne $Key) {
            return $resolved
        }
    }
    return $Fallback
}

function Show-EventLogAnalyzerMenu {
    [CmdletBinding()]
    param()
    Write-Log -LogLevel INFO -Message "EVENTLOG: Usuario entro al Analizador Inteligente de Registros de Eventos."

    $lastIdx = 0

    while ($true) {
        $eventItems = @(
            @{ Value='QUICK'; Label=(Get-AegisString 'events.menu.quick_label'); Hint=(Get-AegisString 'events.menu.quick_hint') }
            @{ Value='DEEP'; Label=(Get-AegisString 'events.menu.deep_label'); Hint=(Get-AegisString 'events.menu.deep_hint') }
            @{ Value='HTML'; Label=(Get-AegisString 'events.menu.html_label'); Hint=(Get-AegisString 'events.menu.html_hint') }
            @{ Value='SOLVE'; Label=(Get-AegisString 'events.menu.solve_label'); Hint=(Get-AegisString 'events.menu.solve_hint') }
            @{ Value='REALTIME'; Label=(Get-AegisString 'events.menu.realtime_label'); Hint=(Get-AegisString 'events.menu.realtime_hint') }
        )

        Clear-Host
        Write-AegisMenuHeading -Title (Get-AegisString 'events.menu.title') -Parent (Get-AegisString 'events.menu.parent')
        Write-Host ""

        $logChoice = [string](Show-AegisConsoleMenu -Items $eventItems -Panel -AllowBack -BackValue 'BACK' -DefaultIndex $lastIdx)
        switch ($logChoice) {
            'QUICK'    { $lastIdx = 0; Invoke-QuickEventScan }
            'DEEP'     { $lastIdx = 1; Invoke-AdvancedEventAnalysis }
            'HTML'     { $lastIdx = 2; Generate-ComprehensiveHtmlReport }
            'SOLVE'    { $lastIdx = 3; Search-EventSolutions }
            'REALTIME' { $lastIdx = 4; Start-RealTimeMonitoring }
            'BACK'     { return }
        }
    }
}

# --- FUNCIoN 1: Escaneo Rapido de Eventos Criticos ---

function Invoke-QuickEventScan {
    Clear-Host
    Write-Host ("`n" + (Get-AegisString 'events.quick.running')) -ForegroundColor Yellow
    
    $startTime = (Get-Date).AddDays(-1)
    $detectedIssues = @()
    
    # Definir que logs y niveles de severidad analizar
    $eventFilters = @(
        @{LogName="System"; Level=@(1,2); Hours=24},
        @{LogName="Application"; Level=@(1,2); Hours=24},
        @{LogName="Security"; ProviderName="Microsoft-Windows-Security-Auditing"; Id=@(4625,4771,4776); Keywords=[int64]0x10000000000000}
    )
    
    foreach ($eventFilter in $eventFilters) {
        try {
            $filterHashtable = @{
                LogName = $eventFilter.LogName
                StartTime = $startTime
            }
            
            if ($eventFilter.Level) {
                $filterHashtable.Add("Level", $eventFilter.Level)
            }
            if ($eventFilter.ProviderName) {
                $filterHashtable.Add("ProviderName", $eventFilter.ProviderName)
            }
            if ($eventFilter.Id) { $filterHashtable.Add("Id", $eventFilter.Id) }
            if ($eventFilter.Keywords) { $filterHashtable.Add("Keywords", $eventFilter.Keywords) }
            
            $events = @(Get-WinEvent -FilterHashtable $filterHashtable -MaxEvents 500 -ErrorAction Stop)
            
            if ($events.Count -gt 0) {
                foreach ($event in $events) {
                    $eventMessage = [string]$event.Message
                    if ([string]::IsNullOrWhiteSpace($eventMessage)) { $eventMessage = Get-AegisString 'events.common.message_unavailable' }
                    $eventTime = $event.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
                    $eventId = $event.Id
                    $eventSource = $event.ProviderName
                    $issueType = Get-AegisEventIssueType -Event $event
                    if ($issueType) {
                        $detectedIssues += [PSCustomObject]@{
                            Time = $eventTime
                            Type = $issueType
                            Source = $eventSource
                            Id = $eventId
                            Message = ($eventMessage -split "`r?`n")[0]
                            Details = $eventMessage
                            Log = $eventFilter.LogName
                            EventObject = $event
                        }
                    }
                }
            }
        }
        catch {
            if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') {
                continue
            }
            Write-Warning (Get-AegisString 'events.quick.read_warn' @($eventFilter.LogName, $_.Exception.Message))
        }
    }
    
    # Mostrar resultados
    Clear-Host
    if ($detectedIssues.Count -gt 0) {
        Write-Host ("`n" + (Get-AegisString 'events.quick.issues_header')) -ForegroundColor Red
        Write-Host ("    " + (Get-AegisString 'events.quick.issues_count' @($detectedIssues.Count))) -ForegroundColor Yellow
        Write-Host ("    " + (Get-AegisString 'events.quick.limit_applied')) -ForegroundColor DarkGray
        
        $issuesByType = $detectedIssues | Group-Object Type | Sort-Object Count -Descending
        foreach ($issueGroup in $issuesByType) {
            $color = if ($issueGroup.Count -gt 5) { "Red" } elseif ($issueGroup.Count -gt 2) { "Yellow" } else { "Cyan" }
            $issueLabel = Get-AegisEventIssueTypeLabel -IssueType ([string]$issueGroup.Name)
            Write-Host ("`n" + (Get-AegisString 'events.quick.group_header' @($issueLabel, $issueGroup.Count))) -ForegroundColor $color
            
            $relevantEvents = $issueGroup.Group | Select-Object -First 3
            foreach ($event in $relevantEvents) {
                Write-Host "   [$($event.Time)] $($event.Source) (ID: $($event.Id))" -ForegroundColor Gray
                Write-Host "   $($event.Message)" -ForegroundColor White
            }
            
            if ($issueGroup.Count -gt 3) {
                Write-Host ("   " + (Get-AegisString 'events.quick.more_of_type' @($issueGroup.Count - 3))) -ForegroundColor DarkGray
            }
        }
        
        Write-Host ("`n" + (Get-AegisString 'events.quick.recommendation_header')) -ForegroundColor Yellow
        $topIssue = $issuesByType[0].Name
        switch ($topIssue) {
            "Disk Errors"         { Write-Host ("   " + (Get-AegisString 'events.quick.rec_disk')) -ForegroundColor Cyan }
            "Driver Issues"       { Write-Host ("   " + (Get-AegisString 'events.quick.rec_driver')) -ForegroundColor Cyan }
            "Memory Problems"     { Write-Host ("   " + (Get-AegisString 'events.quick.rec_memory')) -ForegroundColor Cyan }
            "Network Failures"    { Write-Host ("   " + (Get-AegisString 'events.quick.rec_network')) -ForegroundColor Cyan }
            "Startup Failures"    { Write-Host ("   " + (Get-AegisString 'events.quick.rec_startup')) -ForegroundColor Cyan }
            "Application Crashes" { Write-Host ("   " + (Get-AegisString 'events.quick.rec_apps')) -ForegroundColor Cyan }
            "System Freezes"      { Write-Host ("   " + (Get-AegisString 'events.quick.rec_freeze')) -ForegroundColor Cyan }
            "Security Failures"   { Write-Host ("   " + (Get-AegisString 'events.quick.rec_security')) -ForegroundColor Cyan }
            default               { Write-Host ("   " + (Get-AegisString 'events.quick.rec_default')) -ForegroundColor Cyan }
        }
    }
    else {
        Write-Host ("`n" + (Get-AegisString 'events.quick.no_issues')) -ForegroundColor Green
        Write-Host ("    " + (Get-AegisString 'events.quick.system_ok')) -ForegroundColor Gray
    }
    
    # Opcion para generar un reporte detallado
    if ($detectedIssues.Count -gt 0) {
        $exportChoice = Read-Host ("`n" + (Get-AegisString 'events.quick.export_prompt'))
        if (Test-AegisYesResponse -InputText $exportChoice) {
            Export-DetailedEventReport -Events $detectedIssues
        }
    }
    
    Read-Host (Get-AegisString 'common.press_enter_continue')
}

# --- FUNCIoN 2: Analisis Profundo Personalizado ---

function Invoke-AdvancedEventAnalysis {
    Clear-Host
    Write-AegisMenuHeading -Title (Get-AegisString 'events.advanced.title') -Parent @((Get-AegisString 'events.menu.parent'), (Get-AegisString 'events.menu.title'))
    
    # Parametros de analisis
    $params = @{
        LogName = "System"  # Valor por defecto
        Level = @(1,2,3)    # Critico, Error, Advertencia
        Hours = 24
        Keywords = "*"
        ProviderName = "*"
        MaxEvents = 2000
    }
    
    # Seleccionar log
    Write-Host ("`n" + (Get-AegisString 'events.advanced.step1_title')) -ForegroundColor Yellow
    $logChoice = [string](Show-AegisConsoleMenu -Items @(
        @{ Value = 'System';          Label = (Get-AegisString 'events.advanced.log_system'); Color = 'White' }
        @{ Value = 'Application';     Label = (Get-AegisString 'events.advanced.log_application'); Color = 'White' }
        @{ Value = 'Security';        Label = (Get-AegisString 'events.advanced.log_security'); Color = 'White' }
        @{ Value = 'Setup';           Label = (Get-AegisString 'events.advanced.log_setup'); Color = 'White' }
        @{ Value = 'ForwardedEvents'; Label = (Get-AegisString 'events.advanced.log_forwarded'); Color = 'White' }
    ) -AllowBack -BackValue 'BACK')
    if ($logChoice -eq 'BACK') { return }
    $params.LogName = $logChoice

    # Seleccionar nivel de severidad
    Write-Host ("`n" + (Get-AegisString 'events.advanced.step2_title')) -ForegroundColor Yellow
    $levelChoice = [string](Show-AegisConsoleMenu -Items @(
        @{ Value = '1'; Label = (Get-AegisString 'events.advanced.sev_critical_only'); Color = 'Red' }
        @{ Value = '2'; Label = (Get-AegisString 'events.advanced.sev_critical_error'); Color = 'Yellow' }
        @{ Value = '3'; Label = (Get-AegisString 'events.advanced.sev_critical_error_warn'); Color = 'White' }
        @{ Value = '4'; Label = (Get-AegisString 'events.advanced.sev_all'); Color = 'Gray' }
    ) -AllowBack -BackValue 'BACK' -DefaultIndex 1)
    if ($levelChoice -eq 'BACK') { return }

    switch ($levelChoice) {
        "1" { $params.Level = @(1) }
        "3" { $params.Level = @(1,2,3) }
        "4" { $params.Level = $null } # Todos los niveles
        default { $params.Level = @(1,2) }
    }

    # Seleccionar periodo de tiempo
    Write-Host ("`n" + (Get-AegisString 'events.advanced.step3_title')) -ForegroundColor Yellow
    $timeChoice = [string](Show-AegisConsoleMenu -Items @(
        @{ Value = '1'; Label = (Get-AegisString 'events.advanced.time_1h'); Color = 'White' }
        @{ Value = '2'; Label = (Get-AegisString 'events.advanced.time_24h'); Color = 'Cyan' }
        @{ Value = '3'; Label = (Get-AegisString 'events.advanced.time_7d'); Color = 'White' }
        @{ Value = '4'; Label = (Get-AegisString 'events.advanced.time_custom'); Color = 'Yellow' }
    ) -AllowBack -BackValue 'BACK' -DefaultIndex 1)
    if ($timeChoice -eq 'BACK') { return }

    switch ($timeChoice) {
        "1" { $params.Hours = 1 }
        "3" { $params.Hours = 168 } # 7 dias
        "4" {
            $customHours = Read-Host (Get-AegisString 'events.advanced.time_custom_prompt')
            $params.Hours = if ($customHours -match '^\d+$' -and [int]$customHours -gt 0) { [int]$customHours } else { 24 }
        }
        default { $params.Hours = 24 }
    }
    
    # Filtro por origen
    Write-Host ("`n" + (Get-AegisString 'events.advanced.step4_title'))
    Write-Host ("   " + (Get-AegisString 'events.advanced.step4_examples'))
    $providerFilter = Read-Host (Get-AegisString 'events.advanced.step4_prompt')
    if (-not [string]::IsNullOrWhiteSpace($providerFilter)) {
        $params.ProviderName = $providerFilter
    }
    
    # Filtro por palabras clave
    Write-Host ("`n" + (Get-AegisString 'events.advanced.step5_title'))
    Write-Host ("   " + (Get-AegisString 'events.advanced.step5_examples'))
    $keywordFilter = Read-Host (Get-AegisString 'events.advanced.step5_prompt')

    Write-Host ("`n" + (Get-AegisString 'events.advanced.step6_title'))
    $maxEventsInput = Read-Host (Get-AegisString 'events.advanced.step6_prompt')
    if ($maxEventsInput -match '^\d+$') {
        $params.MaxEvents = [math]::Min(10000, [math]::Max(100, [int]$maxEventsInput))
    }
    
    # Ejecutar analisis
    $startTime = (Get-Date).AddHours(-$params.Hours)
    Write-Host ("`n" + (Get-AegisString 'events.advanced.searching' @($startTime))) -ForegroundColor Yellow
    
    $filterHashtable = @{
        LogName = $params.LogName
        StartTime = $startTime
    }
    
    if ($params.Level) {
        if ($params.LogName -eq 'Security') {
            # El registro Security utiliza eventos de auditoria (Level=0); mapear filtro de severidad a Audit Failure
            Write-Host ("   " + (Get-AegisString 'events.advanced.security_audit_info')) -ForegroundColor Cyan
            $filterHashtable.Add("Keywords", [int64]0x10000000000000)
        } else {
            $filterHashtable.Add("Level", $params.Level)
        }
    }
    if ($params.ProviderName -ne "*") { $filterHashtable.Add("ProviderName", $params.ProviderName) }
    
    try {
        Write-Host ("   " + (Get-AegisString 'events.advanced.fetching_log')) -ForegroundColor Gray
        $events = @()
        try {
            $events = @(Get-WinEvent -FilterHashtable $filterHashtable -MaxEvents $params.MaxEvents -ErrorAction Stop)
        } catch {
            if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') {
                $events = @()
            } else {
                throw
            }
        }
        
        if ($keywordFilter -and $events.Count -gt 0) {
            Write-Host ("   " + (Get-AegisString 'events.advanced.applying_keyword_filter' @($keywordFilter))) -ForegroundColor Gray
            $events = @($events | Where-Object {
                $message = [string]$_.Message
                -not [string]::IsNullOrWhiteSpace($message) -and $message -like "*$keywordFilter*"
            })
        }
        
        $events = @($events | Sort-Object TimeCreated -Descending)
        $totalEventsFound = $events.Count
        
        if ($totalEventsFound -eq 0) {
            Write-Host ("`n" + (Get-AegisString 'events.advanced.none_found')) -ForegroundColor Green
            Read-Host (Get-AegisString 'common.press_enter_continue')
        }
        else {
            Write-Host ("`n" + (Get-AegisString 'events.advanced.found_count' @($totalEventsFound, $params.MaxEvents))) -ForegroundColor Green
            
            # Mostrar resultados paginados
            $pageSize = 10
            $currentPage = 0
            $totalPages = [math]::Ceiling($totalEventsFound / $pageSize)
            $selectedIndices = [System.Collections.Generic.HashSet[int]]::new()
            $selectedEvents = @()
            
            do {
                Clear-Host
                Write-Host ("`n" + (Get-AegisString 'events.advanced.results_header' @($totalEventsFound))) -ForegroundColor Cyan
                Write-Host ("    " + (Get-AegisString 'events.advanced.page_indicator' @(($currentPage + 1), $totalPages))) -ForegroundColor Gray
                
                $startIndex = $currentPage * $pageSize
                $endIndex = [math]::Min($startIndex + $pageSize - 1, $totalEventsFound - 1)
                
                for ($i = $startIndex; $i -le $endIndex; $i++) {
                    $event = $events[$i]
                    $severityColor = switch ($event.Level) {
                        1 { "Red" }     # Critico
                        2 { "Red" }     # Error
                        3 { "Yellow" }  # Advertencia
                        4 { "Gray" }    # Informacion
                        default { "White" }
                    }
                    
                    $time = $event.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
                    $source = $event.ProviderName
                    $id = $event.Id
                    $message = if ([string]::IsNullOrWhiteSpace($event.Message)) { Get-AegisString 'events.common.message_unavailable' } else { ([string]$event.Message -split "`r?`n")[0] }
                    
                    Write-Host "`n[$($i+1)] [$time] [$source] (ID: $id)" -ForegroundColor $severityColor
                    Write-Host "    $message" -ForegroundColor White
                }
                
                $navItems = @(
                    if ($totalPages -gt 1) {
                        @{ Value='S'; Label=(Get-AegisString 'events.advanced.nav_next'); Disabled=($currentPage -ge $totalPages - 1) }
                        @{ Value='A'; Label=(Get-AegisString 'events.advanced.nav_prev'); Disabled=($currentPage -le 0) }
                    }
                    @{ Value='M'; Label=(Get-AegisString 'events.advanced.nav_mark') }
                    if ($totalPages -gt 1) { @{ Value='T'; Label=(Get-AegisString 'events.advanced.nav_all_pages') } }
                )
                $navChoice = [string](Show-AegisConsoleMenu -Items $navItems -AllowBack -BackValue 'V')

                switch ($navChoice.ToUpper()) {
                    "S" { if ($currentPage -lt $totalPages - 1) { $currentPage++ } }
                    "A" { if ($currentPage -gt 0) { $currentPage-- } }
                    "T" { $currentPage = 0; $pageSize = $totalEventsFound; $totalPages = 1 } # Mostrar todos desde el inicio
                    "M" {
                        $selection = Read-Host (Get-AegisString 'events.advanced.mark_prompt')
                        $indices = $selection -split ',' | ForEach-Object { $_.Trim() }
                        $addedCount = 0
                        foreach ($index in $indices) {
                            if ($index -match '^\d+$' -and [int]$index -ge 1 -and [int]$index -le $totalEventsFound) {
                                $actualIndex = [int]$index - 1
                                if ($selectedIndices.Add($actualIndex)) {
                                    $selectedEvents += $events[$actualIndex]
                                    $addedCount++
                                }
                            }
                        }
                        
                        if ($selectedEvents.Count -gt 0) {
                            Write-Host ("`n" + (Get-AegisString 'events.advanced.mark_added' @($addedCount, $selectedEvents.Count))) -ForegroundColor Green
                            Start-Sleep -Seconds 1
                        }
                    }
                    "V" { break }
                }
            } while ($navChoice.ToUpper() -ne 'V')
            
            # Opcion para exportar resultados
            if ($totalEventsFound -gt 0) {
                Write-Host ""
                $exportOptions = @()
                if ($selectedEvents.Count -gt 0) {
                    $exportOptions += "   " + (Get-AegisString 'events.advanced.export_opt_selected' @($selectedEvents.Count))
                }
                $exportOptions += "   " + (Get-AegisString 'events.advanced.export_opt_all' @($totalEventsFound))
                $exportOptions += "   " + (Get-AegisString 'events.advanced.export_opt_none')
                
                Write-Host ($exportOptions -join "`n") -ForegroundColor Gray
                $exportChoice = Read-Host ("`n" + (Get-AegisString 'events.advanced.export_prompt'))
                $exportChoiceUpper = if ($exportChoice) { $exportChoice.Trim().ToUpperInvariant() } else { '' }
                
                if (($exportChoiceUpper -in @('S', 'M')) -and $selectedEvents.Count -gt 0) {
                    Export-EventResults -Events $selectedEvents -FileNamePrefix "Eventos_Seleccionados"
                }
                elseif ($exportChoiceUpper -in @('T', 'A')) {
                    Export-EventResults -Events $events -FileNamePrefix "Eventos_Completos"
                }
            }
        }
    }
    catch {
        Write-Error (Get-AegisString 'events.advanced.retrieve_error' @($_.Exception.Message))
        Write-Log -LogLevel ERROR -Message "Error al obtener eventos: $($_.Exception.Message)"
        Read-Host (Get-AegisString 'common.press_enter_continue')
    }
}

# --- FUNCIoN 3: Generar Reporte HTML Completo ---

function Generate-ComprehensiveHtmlReport {
    Clear-Host
    Write-Host ("`n" + (Get-AegisString 'events.html.generating')) -ForegroundColor Cyan
    
    $startTime = (Get-Date).AddDays(-30)
    $getReportEvents = {
        param([hashtable]$Filter)
        try {
            return @(Get-WinEvent -FilterHashtable $Filter -MaxEvents 50 -ErrorAction Stop)
        } catch {
            if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') {
                return @()
            }
            Write-Warning (Get-AegisString 'events.html.read_warn' @($Filter.LogName, $_.Exception.Message))
            return @()
        }
    }
    $reportData = @{
        SystemCritical = @(& $getReportEvents @{LogName='System'; Level=1; StartTime=$startTime})
        SystemErrors = @(& $getReportEvents @{LogName='System'; Level=2; StartTime=$startTime})
        ApplicationErrors = @(& $getReportEvents @{LogName='Application'; Level=2; StartTime=$startTime})
        SecurityFailures = @(& $getReportEvents @{LogName='Security'; ProviderName='Microsoft-Windows-Security-Auditing'; Id=@(4625,4771,4776); Keywords=[int64]0x10000000000000; StartTime=$startTime})
    }
    
    # Calcular estadisticas
    $totalEvents = 0
    $eventCounts = @{}
    foreach ($key in $reportData.Keys) {
        $count = if ($reportData[$key]) { $reportData[$key].Count } else { 0 }
        $eventCounts[$key] = $count
        $totalEvents += $count
    }
    
    # Generar HTML
    $parentDir = Split-Path -Parent $PSScriptRoot
    $reportDir = Join-Path -Path $parentDir -ChildPath "Diagnosticos"
    if (-not (Test-Path $reportDir)) {
        New-Item -Path $reportDir -ItemType Directory | Out-Null
    }
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $reportPath = Join-Path -Path $reportDir -ChildPath "Reporte_Eventos_Completo_$timestamp.html"
    
    # CSS y JavaScript para el reporte interactivo (Unificado con Inventario)
    $css = @"
    <style>
        :root { 
            --bg-color: #f4f7f9;
            --main-text-color: #2c3e50;
            --primary-color: #2980b9;
            --secondary-color: #34495e;
            --card-bg-color: #ffffff;
            --header-text-color: #ecf0f1;
            --border-color: #dfe6e9;
            --danger-color: #c0392b;
            --warning-color: #f39c12;
            --shadow: 0 5px 15px rgba(0,0,0,0.08);
        }
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; color: var(--main-text-color); background-color: var(--bg-color); max-width: 1400px; margin: auto; padding: 20px; }
        .header { background: linear-gradient(135deg, var(--secondary-color) 0%, var(--primary-color) 100%); color: var(--header-text-color); padding: 30px; border-radius: 8px; margin-bottom: 30px; box-shadow: var(--shadow); }
        h1, h2 { margin: 0; font-weight: 600; }
        h1 { font-size: 2.8em; display: flex; align-items: center; } h1 i { margin-right: 15px; }
        h2 { color: var(--secondary-color); border-bottom: 2px solid var(--border-color); padding-bottom: 10px; margin: 0 0 20px 0; font-size: 1.8em; display: flex; align-items: center; } h2 i { margin-right: 10px; color: var(--primary-color); }
        .timestamp { font-size: 1em; opacity: 0.9; margin-top: 5px; }
        .section { background-color: var(--card-bg-color); border-radius: 8px; padding: 25px; margin-bottom: 25px; box-shadow: var(--shadow); }
        
        .summary {
            background-color: #e3f2fd;
            border-left: 4px solid var(--primary-color);
            padding: 15px;
            margin-bottom: 25px;
            border-radius: 0 8px 8px 0;
        }
        .category {
            background: var(--card-bg-color);
            border-radius: 8px;
            box-shadow: var(--shadow);
            margin-bottom: 25px;
            overflow: hidden;
        }
        .category-header {
            background: var(--primary-color);
            color: white;
            padding: 12px 20px;
            font-weight: bold;
            cursor: pointer;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }
        
        .category-header.critical { background: var(--danger-color); }
        .category-header.error { background: var(--warning-color); color: var(--main-text-color); }
        .category-header.security { background: #9b59b6; }
        .event-list { padding: 0 15px; }

        .event {
            border-bottom: 1px solid var(--border-color);
            padding: 12px 0;
            transition: background-color 0.2s;
        }
        .event:hover {
            background-color: #f1f5f8;
        }
        .event-time {
            color: #7f8c8d;
            font-size: 14px;
            margin-bottom: 4px;
        }
        .event-source {
            font-weight: bold;
            color: var(--main-text-color);
        }
        .event-id {
            color: #7f8c8d;
            margin-left: 10px;
        }
        .event-message {
            margin-top: 5px;
            line-height: 1.4;
            color: var(--main-text-color);
        }
        .search-box {
            margin: 20px 0;
            text-align: right;
        }
        .search-box input {
            padding: 10px 15px;
            width: 98%;
            border: 1px solid var(--border-color);
            border-radius: 5px;
            font-size: 1em;
        }
        .footer {
            text-align: center;
            margin-top: 40px;
            color: #7f8c8d;
            font-size: 0.8em;
        }
        .stats-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
            gap: 15px;
            margin: 20px 0;
        }
        .stat-card {
            background: var(--card-bg-color);
            border-radius: 8px;
            padding: 15px;
            text-align: center;
            box-shadow: 0 2px 8px rgba(0,0,0,0.1);
        }
        .stat-number {
            font-size: 28px;
            font-weight: bold;
            margin: 5px 0;
        }
        .stat-critical { color: var(--danger-color); }
        .stat-error { color: var(--warning-color); }
        .stat-security { color: #9b59b6; }
        .stat-total { color: var(--main-text-color); }

        /* --- INICIO: CSS de Barra de Navegacion --- */
        .navbar {
            background-color: var(--secondary-color);
            overflow: visible;
            position: sticky;
            top: 0;
            width: 100%;
            z-index: 1000;
            border-radius: 0 0 8px 8px;
            box-shadow: 0 2px 5px rgba(0,0,0,0.2);
            display: flex;
            justify-content: center;
            flex-wrap: wrap;
            padding: 8px 5px;
        }
        .navbar a {
            color: var(--header-text-color);
            background-color: var(--primary-color);
            text-align: center;
            padding: 10px 15px;
            text-decoration: none;
            font-size: 0.9em;
            font-weight: 600;
            border-radius: 5px;
            margin: 4px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.2);
            transition: all 0.2s ease-out;
        }
        .navbar a:hover {
            background-color: #1f6391;
            color: #ffffff;
        }
        /* --- FIN: CSS de Barra de Navegacion --- */

    </style>
    <script>
        function toggleCategory(categoryId) {
            const content = document.getElementById(categoryId);
            if (!content) return;
            const isHidden = window.getComputedStyle(content).display === 'none';
            content.style.display = isHidden ? 'block' : 'none';
        }
        
        function searchEvents() {
            const filter = document.getElementById('searchInput').value.toLowerCase();
            const events = document.querySelectorAll('.event');
            
            events.forEach(event => {
                const text = event.textContent.toLowerCase();
                event.style.display = text.includes(filter) ? '' : 'none';
            });
        }
    </script>
"@
    
    $safeHost = [System.Net.WebUtility]::HtmlEncode([string]$env:COMPUTERNAME)
    $htmlLang = if (-not [string]::IsNullOrWhiteSpace([string]$Script:AegisI18nActiveLanguage)) { ([string]$Script:AegisI18nActiveLanguage).Trim() } else { 'es' }
    $htmlTitle = Get-AegisString 'events.html.doc_title'
    $navSummary = Get-AegisString 'events.html.nav_summary'
    $navCritical = Get-AegisString 'events.html.nav_critical'
    $navSysErr = Get-AegisString 'events.html.nav_system_errors'
    $navAppErr = Get-AegisString 'events.html.nav_app_errors'
    $navSec = Get-AegisString 'events.html.nav_security'
    $htmlH1 = Get-AegisString 'events.html.h1'
    $htmlGenerated = Get-AegisString 'events.html.generated_for' @((Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $safeHost)
    $htmlExecTitle = Get-AegisString 'events.html.exec_summary'
    $htmlCardTotal = Get-AegisString 'events.html.card_total'
    $htmlCardCritical = Get-AegisString 'events.html.card_critical'
    $htmlCardSysErr = Get-AegisString 'events.html.card_system_errors'
    $htmlCardSec = Get-AegisString 'events.html.card_security'
    $htmlSummaryDesc = Get-AegisString 'events.html.summary_desc'
    $htmlSearchPlaceholder = Get-AegisString 'events.html.search_placeholder'
    $htmlToggleText = Get-AegisString 'events.html.toggle_text'
    $htmlEmptyCat = Get-AegisString 'events.html.empty_category'
    $htmlFooter = Get-AegisString 'events.html.footer' @($script:Version)

    $htmlContent = @"
<!DOCTYPE html>
<html lang="$htmlLang">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>$htmlTitle</title>
    $css
</head>
<body>
    <div class="navbar">
        <a href="#summary">$navSummary</a>
        <a href="#category-systemcritical">$navCritical</a>
        <a href="#category-systemerrors">$navSysErr</a>
        <a href="#category-applicationerrors">$navAppErr</a>
        <a href="#category-securityfailures">$navSec</a>
    </div>
    <div class="header">
        <h1>$htmlH1</h1>
        <p class="timestamp">$htmlGenerated</p>
    </div>
    
    <div class="summary section" id="summary">
        <h2>$htmlExecTitle</h2>
        <div class="stats-grid">
            <div class="stat-card">
                <div>$htmlCardTotal</div>
                <div class="stat-number stat-total">$totalEvents</div>
            </div>
            <div class="stat-card">
                <div>$htmlCardCritical</div>
                <div class="stat-number stat-critical">$($eventCounts['SystemCritical'])</div>
            </div>
            <div class="stat-card">
                <div>$htmlCardSysErr</div>
                <div class="stat-number stat-error">$($eventCounts['SystemErrors'])</div>
            </div>
            <div class="stat-card">
                <div>$htmlCardSec</div>
                <div class="stat-number stat-security">$($eventCounts['SecurityFailures'])</div>
            </div>
        </div>
        <p>$htmlSummaryDesc</p>
    </div>
    
    <div class="search-box">
        <input type="text" id="searchInput" onkeyup="searchEvents()" placeholder="$htmlSearchPlaceholder">
    </div>
"@
    
    # Generar secciones para cada categoria de eventos
    $categories = @(
        @{ Name = (Get-AegisString 'events.html.cat_system_critical'); Key = "SystemCritical"; Class = "critical"; Icon = "exclamation-circle" },
        @{ Name = (Get-AegisString 'events.html.cat_system_errors'); Key = "SystemErrors"; Class = "error"; Icon = "times-circle" },
        @{ Name = (Get-AegisString 'events.html.cat_app_errors'); Key = "ApplicationErrors"; Class = "error"; Icon = "window-close" },
        @{ Name = (Get-AegisString 'events.html.cat_security_failures'); Key = "SecurityFailures"; Class = "security"; Icon = "user-secret" }
    )
    
    foreach ($category in $categories) {
        $events = $reportData[$category.Key]
        $eventId = "category-" + $category.Key.ToLower()
        
        $htmlContent += @"
    
    <div class="category">
        <div class="category-header $($category.Class)" onclick="toggleCategory('$eventId')">
            <span>$($category.Name) ($($events.Count))</span>
            <span>$htmlToggleText</span>
        </div>
        <div id="$eventId" class="event-list">
"@
        
        if ($events.Count -eq 0) {
            $htmlContent += "            <div class='event'><p>$htmlEmptyCat</p></div>"
        }
        else {
            foreach ($event in $events) {
                $time = $event.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
                $source = [System.Net.WebUtility]::HtmlEncode([string]$event.ProviderName)
                $id = $event.Id
                $safeMessage = ""

                if (-not [string]::IsNullOrWhiteSpace($event.Message)) {
                    $safeLines = @([string]$event.Message -split "`r?`n" | Select-Object -First 3 | ForEach-Object {
                        [System.Net.WebUtility]::HtmlEncode($_)
                    })
                    $safeMessage = $safeLines -join "<br>"
                } else {
                    $safeMessage = Get-AegisString 'events.common.message_unavailable_html'
                }
                
                $htmlContent += @"
            <div class="event">
                <div class="event-time">[$time]</div>
                <div class="event-source">$source <span class="event-id">(ID: $id)</span></div>
                <div class="event-message">$safeMessage</div>
            </div>
"@
            }
        }
        
        $htmlContent += @"
        </div>
    </div>
"@
    }
    
    $htmlContent += @"
    
    <div class="footer">
        <p>$htmlFooter</p>
    </div>
</body>
</html>
"@
    
    # Guardar el reporte
    try {
        Set-Content -LiteralPath $reportPath -Value $htmlContent -Encoding UTF8 -Force
        Write-Host ("`n" + (Get-AegisString 'events.html.generated_ok' @($reportPath))) -ForegroundColor Green
        
        $openChoice = Read-Host ("`n" + (Get-AegisString 'events.html.open_prompt'))
        if (Test-AegisYesResponse -InputText $openChoice) {
            Start-Process -FilePath $reportPath
        }
    }
    catch {
        Write-Error (Get-AegisString 'events.html.generate_error' @($_.Exception.Message))
        Write-Log -LogLevel ERROR -Message "Error al generar reporte HTML: $($_.Exception.Message)"
    }
    
    Read-Host (Get-AegisString 'common.press_enter_continue')
}

# --- FUNCIoN 4: Buscar Soluciones para Errores Comunes ---

function Search-EventSolutions {
    Clear-Host
    Write-AegisMenuHeading -Title (Get-AegisString 'events.solutions.title') -Parent @((Get-AegisString 'events.menu.parent'), (Get-AegisString 'events.menu.title'))
    
    $solutionsDb = $script:EventSolutionsCatalog
    if (-not $solutionsDb) {
        Write-Error (Get-AegisString 'events.solutions.catalog_missing')
        Read-Host (Get-AegisString 'common.press_enter_continue')
        return
    }
    
    # Buscar eventos criticos recientes para mostrar soluciones relevantes
    Write-Host ("   " + (Get-AegisString 'events.solutions.analyzing')) -ForegroundColor Gray
    try {
        $recentEvents = @(Get-WinEvent -FilterHashtable @{LogName='System'; Level=@(1,2); StartTime=(Get-Date).AddDays(-7)} -MaxEvents 100 -ErrorAction Stop)
    } catch {
        if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') {
            Write-Warning (Get-AegisString 'events.solutions.read_warn' @($_.Exception.Message))
        }
        $recentEvents = @()
    }
    
    $matchesFound = @()
    foreach ($event in $recentEvents) {
        $eventId = $event.Id.ToString()
        $eventSource = ([string]$event.ProviderName).ToLowerInvariant()
        
        if ($solutionsDb.ContainsKey($eventId)) {
            $solution = $solutionsDb[$eventId]
            $sourceMatch = $false
            
            foreach ($pattern in $solution.SourcePatterns) {
                if ($eventSource -like $pattern) {
                    $sourceMatch = $true
                    break
                }
            }
            
            if ($sourceMatch) {
                $matchesFound += [PSCustomObject]@{
                    Event = $event
                    Solution = $solution
                }
            }
        }
    }
    
    Clear-Host
    if ($matchesFound.Count -gt 0) {
        Write-Host ("`n" + (Get-AegisString 'events.solutions.found_count' @($matchesFound.Count))) -ForegroundColor Green
        
        $index = 1
        foreach ($match in $matchesFound) {
            $event = $match.Event
            $solution = $match.Solution
            $evId = $event.Id.ToString()
            $solTitle = Get-AegisEventCatalogText -Key "catalog.events.$evId.title" -Fallback $solution.Title
            $solSymptoms = Get-AegisEventCatalogText -Key "catalog.events.$evId.symptoms" -Fallback $solution.Symptoms
            $resolvedSolutions = @()
            for ($i = 0; $i -lt $solution.Solutions.Count; $i++) {
                $solNum = $i + 1
                $resolvedSolutions += Get-AegisEventCatalogText -Key "catalog.events.$evId.sol$solNum" -Fallback $solution.Solutions[$i]
            }
            
            Write-Host ("`n" + (Get-AegisString 'events.solutions.error_header' @($index))) -ForegroundColor Cyan
            Write-Host (Get-AegisString 'events.solutions.field_date' @($event.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss')))
            Write-Host (Get-AegisString 'events.solutions.field_source_id' @($event.ProviderName, $event.Id))
            Write-Host (Get-AegisString 'events.solutions.field_message_prefix') -NoNewline
            $firstLine = if ([string]::IsNullOrWhiteSpace($event.Message)) { Get-AegisString 'events.common.message_unavailable' } else { ([string]$event.Message -split "`r?`n")[0] }
            Write-Host "$firstLine" -ForegroundColor White
            
            Write-Host "`n[+] $solTitle" -ForegroundColor Yellow
            Write-Host (Get-AegisString 'events.solutions.field_symptoms' @($solSymptoms)) -ForegroundColor Gray
            
            Write-Host ("`n" + (Get-AegisString 'events.solutions.field_solutions')) -ForegroundColor Cyan
            for ($i = 0; $i -lt $resolvedSolutions.Count; $i++) {
                Write-Host "   [$(($i+1))] $($resolvedSolutions[$i])" -ForegroundColor White
            }
            
            if ($solution.Resources.Count -gt 0) {
                Write-Host ("`n" + (Get-AegisString 'events.solutions.field_resources')) -ForegroundColor Yellow
                for ($i = 0; $i -lt $solution.Resources.Count; $i++) {
                    Write-Host "   - $($solution.Resources[$i])" -ForegroundColor Gray
                }
            }
            
            $index++
            Write-Host ""
        }
        
        # Ofrecer exportar las soluciones
        $exportChoice = Read-Host ("`n" + (Get-AegisString 'events.solutions.export_prompt'))
        if (Test-AegisYesResponse -InputText $exportChoice) {
            $parentDir = Split-Path -Parent $PSScriptRoot
            $reportDir = Join-Path -Path $parentDir -ChildPath "Diagnosticos"
            if (-not (Test-Path $reportDir)) {
                New-Item -Path $reportDir -ItemType Directory | Out-Null
            }
            
            $timestamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
            $solutionPath = Join-Path -Path $reportDir -ChildPath "Soluciones_Eventos_$timestamp.txt"
            
            $exportHeaderTitle = Get-AegisString 'events.solutions.txt_header'
            $exportGenerated = Get-AegisString 'events.solutions.txt_generated' @((Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
            $exportSystem = Get-AegisString 'events.solutions.txt_system' @($env:COMPUTERNAME)
            $exportContent = @"
$exportHeaderTitle
$exportGenerated
$exportSystem

"@
            
            $index = 1
            foreach ($match in $matchesFound) {
                $event = $match.Event
                $solution = $match.Solution
                $evId = $event.Id.ToString()
                $solTitle = Get-AegisEventCatalogText -Key "catalog.events.$evId.title" -Fallback $solution.Title
                $solSymptoms = Get-AegisEventCatalogText -Key "catalog.events.$evId.symptoms" -Fallback $solution.Symptoms
                $exportFirstLine = if ([string]::IsNullOrWhiteSpace($event.Message)) { Get-AegisString 'events.common.message_unavailable' } else { ([string]$event.Message -split "`r?`n")[0] }
                
                $txtErrHeader = Get-AegisString 'events.solutions.error_header' @($index)
                $txtDate = Get-AegisString 'events.solutions.field_date' @($event.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss'))
                $txtSourceId = Get-AegisString 'events.solutions.field_source_id' @($event.ProviderName, $event.Id)
                $txtMsg = Get-AegisString 'events.solutions.txt_message_line' @($exportFirstLine)
                $txtSymp = Get-AegisString 'events.solutions.field_symptoms' @($solSymptoms)
                $txtSols = Get-AegisString 'events.solutions.field_solutions'

                $exportContent += @"
$txtErrHeader
$txtDate
$txtSourceId
$txtMsg

+ $solTitle
$txtSymp

$txtSols
"@
                
                for ($i = 0; $i -lt $solution.Solutions.Count; $i++) {
                    $solNum = $i + 1
                    $solItem = Get-AegisEventCatalogText -Key "catalog.events.$evId.sol$solNum" -Fallback $solution.Solutions[$i]
                    $exportContent += "   [$solNum] $solItem`n"
                }
                
                if ($solution.Resources.Count -gt 0) {
                    $exportContent += "`n" + (Get-AegisString 'events.solutions.field_resources') + "`n"
                    for ($i = 0; $i -lt $solution.Resources.Count; $i++) {
                        $exportContent += "   - $($solution.Resources[$i])`n"
                    }
                }
                
                $exportContent += "`n" + ("=" * 50) + "`n`n"
                $index++
            }
            
            $exportFooter = Get-AegisString 'events.export.txt_footer' @($script:Version)
            $exportContent += $exportFooter
            
            Set-Content -LiteralPath $solutionPath -Value $exportContent -Encoding UTF8
            Write-Host ("`n" + (Get-AegisString 'events.solutions.exported_ok' @($solutionPath))) -ForegroundColor Green
        }
    }
    else {
        Write-Host ("`n" + (Get-AegisString 'events.solutions.none_found')) -ForegroundColor Yellow
        Write-Host (Get-AegisString 'events.solutions.try_header') -ForegroundColor Gray
        Write-Host ("   " + (Get-AegisString 'events.solutions.try_1'))
        Write-Host ("   " + (Get-AegisString 'events.solutions.try_2'))
        Write-Host ("   " + (Get-AegisString 'events.solutions.try_3'))
    }
    
    Read-Host (Get-AegisString 'common.press_enter_continue')
}

# --- FUNCIoN 5: Monitoreo en Tiempo Real (Experimental) ---

function Start-RealTimeMonitoring {
    Clear-Host
    Write-AegisMenuHeading -Title (Get-AegisString 'events.monitor.title') -Parent @((Get-AegisString 'events.menu.parent'), (Get-AegisString 'events.menu.title'))
    Write-Host ("   " + (Get-AegisString 'events.monitor.intro_1'))
    Write-Host ("   " + (Get-AegisString 'events.monitor.intro_2'))
    Write-Warning (Get-AegisString 'events.monitor.volume_warn')
    
    $confirm = Read-Host ("`n" + (Get-AegisString 'events.monitor.confirm_prompt'))
    if (-not (Test-AegisYesResponse -InputText $confirm)) {
        Write-Host ("`n" + (Get-AegisString 'events.monitor.cancelled_by_user')) -ForegroundColor Yellow
        Read-Host (Get-AegisString 'common.press_enter_continue')
        return
    }
    
    # Configurar filtros para el monitoreo
    Write-Host ("`n" + (Get-AegisString 'events.monitor.step1_title')) -ForegroundColor Yellow
    $levelChoice = [string](Show-AegisConsoleMenu -Items @(
        @{ Value = '1'; Label = (Get-AegisString 'events.monitor.level_crit_err'); Color = 'Yellow' }
        @{ Value = '2'; Label = (Get-AegisString 'events.monitor.level_crit_err_warn'); Color = 'White' }
        @{ Value = '3'; Label = (Get-AegisString 'events.monitor.level_all'); Color = 'Gray' }
    ) -AllowBack -BackValue 'BACK')
    if ($levelChoice -eq 'BACK') { return }

    $levelFilter = @(1, 2)  # Por defecto: criticos y errores
    switch ($levelChoice) {
        "2" { $levelFilter = @(1, 2, 3) }
        "3" { $levelFilter = $null }  # Todos los niveles
    }

    # Seleccionar logs a monitorear
    Write-Host ("`n" + (Get-AegisString 'events.monitor.step2_title')) -ForegroundColor Yellow
    $logChoice = [string](Show-AegisConsoleMenu -Items @(
        @{ Value = '1'; Label = (Get-AegisString 'events.monitor.logs_sys'); Color = 'Cyan' }
        @{ Value = '2'; Label = (Get-AegisString 'events.monitor.logs_sys_app'); Color = 'White' }
        @{ Value = '3'; Label = (Get-AegisString 'events.monitor.logs_sys_app_sec'); Color = 'White' }
    ) -AllowBack -BackValue 'BACK')
    if ($logChoice -eq 'BACK') { return }

    $logNames = @("System")
    switch ($logChoice) {
        "2" { $logNames += "Application" }
        "3" { $logNames += "Application", "Security" }
    }

    # Duracion del monitoreo
    Write-Host ("`n" + (Get-AegisString 'events.monitor.step3_title')) -ForegroundColor Yellow
    $durationChoice = [string](Show-AegisConsoleMenu -Items @(
        @{ Value = '1'; Label = (Get-AegisString 'events.monitor.dur_5m'); Color = 'Cyan' }
        @{ Value = '2'; Label = (Get-AegisString 'events.monitor.dur_15m'); Color = 'White' }
        @{ Value = '3'; Label = (Get-AegisString 'events.monitor.dur_30m'); Color = 'White' }
        @{ Value = '4'; Label = (Get-AegisString 'events.monitor.dur_60m'); Color = 'White' }
        @{ Value = 'M'; Label = (Get-AegisString 'events.monitor.dur_manual'); Color = 'Yellow' }
    ) -AllowBack -BackValue 'BACK')
    if ($durationChoice -eq 'BACK') { return }

    $durationMinutes = 5  # Por defecto
    switch ($durationChoice) {
        "2" { $durationMinutes = 15 }
        "3" { $durationMinutes = 30 }
        "4" { $durationMinutes = 60 }
        "M" {
            $customDuration = Read-Host (Get-AegisString 'events.monitor.dur_prompt')
            $durationMinutes = if ($customDuration -match '^\d+$' -and [int]$customDuration -gt 0) { [int]$customDuration } else { 5 }
        }
    }

    Write-Host ("`n" + (Get-AegisString 'events.monitor.step4_title'))
    $pollInput = Read-Host (Get-AegisString 'events.monitor.step4_prompt')
    $pollSeconds = 2
    if ($pollInput -match '^\d+$') {
        $pollSeconds = [math]::Min(30, [math]::Max(1, [int]$pollInput))
    }

    $parentDir = Split-Path -Parent $PSScriptRoot
    $logDir = Join-Path -Path $parentDir -ChildPath 'Logs'
    if (-not (Test-Path -LiteralPath $logDir)) {
        New-Item -Path $logDir -ItemType Directory -Force | Out-Null
    }
    $bookmarkPath = Join-Path $logDir 'EventMonitorBookmarks.json'
    $resumeChoice = ''
    if (Test-Path -LiteralPath $bookmarkPath) {
        $resumeChoice = Read-Host (Get-AegisString 'events.monitor.resume_prompt')
    }
    
    $endTime = (Get-Date).AddMinutes($durationMinutes)
    $elapsedMinutes = 0
    $levelsSummary = if ($levelFilter) { $levelFilter -join ', ' } else { Get-AegisString 'events.monitor.levels_all_text' }
    
    # Preparar para el monitoreo
    Clear-Host
    Write-AegisMenuHeading -Title (Get-AegisString 'events.monitor.active_heading' @($durationMinutes)) -Parent @((Get-AegisString 'events.menu.parent'), (Get-AegisString 'events.menu.title'))
    Write-Host (Get-AegisString 'events.monitor.started_at' @((Get-Date -Format 'HH:mm:ss')))
    Write-Host (Get-AegisString 'events.monitor.ends_at' @($endTime.ToString('HH:mm:ss')))
    Write-Host (Get-AegisString 'events.monitor.logs_line' @($logNames -join ', '))
    Write-Host (Get-AegisString 'events.monitor.levels_line' @($levelsSummary))
    Write-Host ""
    Write-Host (Get-AegisString 'events.monitor.interval_line' @($pollSeconds))
    Write-Host (Get-AegisString 'events.monitor.stop_hint')
    Write-Host ""
    
    $eventCount = 0
    $criticalCount = 0
    $errorCount = 0
    $monitorEvents = [System.Collections.Generic.List[object]]::new()
    $unavailableLogs = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $lastRecordByLog = @{}
    $lastTimeByLog = @{}

    if (Test-AegisYesResponse -InputText $resumeChoice) {
        try {
            $savedBookmarks = Get-Content -LiteralPath $bookmarkPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            foreach ($bookmark in @($savedBookmarks.Logs)) {
                if ($bookmark.LogName -in $logNames) {
                    $lastRecordByLog[[string]$bookmark.LogName] = [int64]$bookmark.RecordId
                    $lastTimeByLog[[string]$bookmark.LogName] = [datetime]$bookmark.TimeCreated
                }
            }
        } catch {
            Write-Warning (Get-AegisString 'events.monitor.bookmarks_read_warn' @($_.Exception.Message))
        }
    }

    foreach ($logName in $logNames) {
        try {
            $newest = Get-WinEvent -LogName $logName -MaxEvents 1 -ErrorAction Stop
            if (-not $lastRecordByLog.ContainsKey($logName) -or [int64]$lastRecordByLog[$logName] -gt [int64]$newest.RecordId) {
                $lastRecordByLog[$logName] = [int64]$newest.RecordId
                $lastTimeByLog[$logName] = [datetime]$newest.TimeCreated
            }
        } catch {
            $lastRecordByLog[$logName] = 0L
            $lastTimeByLog[$logName] = Get-Date
            [void]$unavailableLogs.Add($logName)
            Write-Warning (Get-AegisString 'events.monitor.bookmark_init_warn' @($logName, $_.Exception.Message))
        }
    }
    
    $startTime = Get-Date
    try {
        # Sondeo incremental por canal: evita callbacks en otro runspace y
        # consultas EventLogWatcher incompatibles con varios registros.
        $startTime = Get-Date
        Write-Host (Get-AegisString 'events.monitor.started_ok') -ForegroundColor Green
        Write-Host ""
        
        while ((Get-Date) -lt $endTime) {
            try {
                if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq [ConsoleKey]::Q) {
                    Write-Host ("`n" + (Get-AegisString 'events.monitor.cancel_requested')) -ForegroundColor Yellow
                    break
                }
            } catch { }

            foreach ($logName in $logNames) {
                $lastRecord = [int64]$lastRecordByLog[$logName]
                $levelClause = ''
                if ($levelFilter) {
                    if ($logName -eq 'Security') {
                        # Security usa Level=0 y palabras clave de auditoria; filtrar por Audit Failure (0x10000000000000)
                        $levelClause = ' and (band(Keywords,4503599627370496))'
                    } else {
                        $levelClause = ' and (' + (($levelFilter | ForEach-Object { "Level=$_" }) -join ' or ') + ')'
                    }
                }
                $filterXPath = "*[System[(EventRecordID > $lastRecord)$levelClause]]"

                try {
                    # Usar ErrorAction Stop para distinguir NoMatchingEventsFound (normal) de errores reales de lectura.
                    $polledEvents = @()
                    try {
                        $polledEvents = @(Get-WinEvent -LogName $logName -FilterXPath $filterXPath -Oldest -MaxEvents 5000 -ErrorAction Stop)
                    } catch {
                        if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') {
                            $polledEvents = @()
                        } else {
                            throw
                        }
                    }

                    foreach ($event in $polledEvents) {
                        $eventCount++
                        $isSecurityFailure = ($logName -eq 'Security' -and $event.Level -eq 0 -and $null -ne $event.Keywords -and (([int64]$event.Keywords -band [int64]0x10000000000000) -ne 0))
                        if ($event.Level -eq 1) { $criticalCount++ }
                        elseif ($event.Level -eq 2 -or $isSecurityFailure) { $errorCount++ }

                        $level = Get-AegisEventLevelLabel -Level $event.Level -IsSecurityFailure $isSecurityFailure
                        $levelColor = if ($isSecurityFailure) {
                            "Magenta"
                        } else {
                            switch ($event.Level) {
                                1 { "Red" }
                                2 { "Red" }
                                3 { "Yellow" }
                                4 { "Gray" }
                                default { "White" }
                            }
                        }
                        $message = [string]$event.Message
                        if ([string]::IsNullOrWhiteSpace($message)) { $message = Get-AegisString 'events.common.message_unavailable' }
                        $firstLine = ($message -split "`r?`n")[0]

                        $monitorEvents.Add([PSCustomObject]@{
                            Time = $event.TimeCreated
                            Level = $level
                            Log = $logName
                            Source = $event.ProviderName
                            Id = $event.Id
                            RecordId = $event.RecordId
                            Message = $message
                        })
                        $lastRecordByLog[$logName] = [int64]$event.RecordId
                        $lastTimeByLog[$logName] = [datetime]$event.TimeCreated
                        Write-Host "[$($event.TimeCreated.ToString('HH:mm:ss'))] [$level] [$($event.ProviderName)] (ID: $($event.Id))" -ForegroundColor $levelColor
                        Write-Host "   $firstLine" -ForegroundColor White
                    }
                } catch {
                    if ($unavailableLogs.Add($logName)) {
                        Write-Warning (Get-AegisString 'events.monitor.log_read_warn' @($logName, $_.Exception.Message))
                    }
                }
            }
            $currentElapsed = [math]::Floor(((Get-Date) - $startTime).TotalMinutes)
            if ($currentElapsed -gt $elapsedMinutes) {
                $elapsedMinutes = $currentElapsed
                $remainingMinutes = $durationMinutes - $elapsedMinutes
                
                if ($remainingMinutes -gt 0) {
                    Write-Host ("   " + (Get-AegisString 'events.monitor.progress_line' @($elapsedMinutes, $durationMinutes, $eventCount, $criticalCount, $errorCount))) -ForegroundColor Cyan
                }
            }
            $sleepUntil = (Get-Date).AddSeconds($pollSeconds)
            while ((Get-Date) -lt $sleepUntil) {
                try {
                    if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq [ConsoleKey]::Q) {
                        $endTime = Get-Date
                        break
                    }
                } catch { }
                Start-Sleep -Milliseconds 100
            }
        }
    }
    catch {
        Write-Error (Get-AegisString 'events.monitor.runtime_error' @($_.Exception.Message))
        Write-Log -LogLevel ERROR -Message "Error en monitoreo en tiempo real: $($_.Exception.Message)"
    }
    finally {
        try {
            $bookmarkData = [ordered]@{
                SchemaVersion = 1
                UpdatedAt = (Get-Date).ToString('o')
                Logs = @($logNames | ForEach-Object {
                    [ordered]@{
                        LogName = $_
                        RecordId = [int64]$lastRecordByLog[$_]
                        TimeCreated = ([datetime]$lastTimeByLog[$_]).ToString('o')
                    }
                })
            }
            Write-AegisJsonAtomic -InputObject $bookmarkData -Path $bookmarkPath
        } catch {
            Write-Warning (Get-AegisString 'events.monitor.bookmarks_save_warn' @($_.Exception.Message))
        }

        $actualEndTime = Get-Date
        $actualSpan = $actualEndTime - $startTime
        $actualDurationText = Get-AegisString 'events.monitor.duration_actual' @($actualSpan.ToString('hh\:mm\:ss'), $durationMinutes)

        # Mostrar resumen final
        Clear-Host
        Write-AegisMenuHeading -Title (Get-AegisString 'events.monitor.summary_heading') -Parent @((Get-AegisString 'events.menu.parent'), (Get-AegisString 'events.menu.title'))
        Write-Host (Get-AegisString 'events.monitor.summary_duration' @($actualDurationText))
        Write-Host (Get-AegisString 'events.monitor.summary_detected' @($eventCount))
        Write-Host ("   " + (Get-AegisString 'events.monitor.summary_critical' @($criticalCount))) -ForegroundColor Red
        Write-Host ("   " + (Get-AegisString 'events.monitor.summary_errors' @($errorCount))) -ForegroundColor Red
        Write-Host ("   " + (Get-AegisString 'events.monitor.summary_other' @($eventCount - $criticalCount - $errorCount))) -ForegroundColor Gray
        Write-Host ""
        
        if ($eventCount -gt 0) {
            $exportChoice = Read-Host (Get-AegisString 'events.monitor.export_prompt')
            if (Test-AegisYesResponse -InputText $exportChoice) {
                $parentDir = Split-Path -Parent $PSScriptRoot
                $logDir = Join-Path -Path $parentDir -ChildPath "Logs"
                if (-not (Test-Path -LiteralPath $logDir)) {
                    New-Item -Path $logDir -ItemType Directory | Out-Null
                }
                
                $timestamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
                $logPath = Join-Path -Path $logDir -ChildPath "Monitoreo_En_Tiempo_Real_$timestamp.log"
                
                $logHdr = Get-AegisString 'events.monitor.log_header'
                $logStart = Get-AegisString 'events.monitor.log_start' @($startTime.ToString('yyyy-MM-dd HH:mm:ss'))
                $logEnd = Get-AegisString 'events.monitor.log_end' @($actualEndTime.ToString('yyyy-MM-dd HH:mm:ss'))
                $logDur = Get-AegisString 'events.monitor.summary_duration' @($actualDurationText)
                $logLogs = Get-AegisString 'events.monitor.log_monitored_logs' @($logNames -join ', ')
                $logLvls = Get-AegisString 'events.monitor.log_monitored_levels' @($levelsSummary)
                $logTot = Get-AegisString 'events.monitor.log_total_events' @($eventCount)
                $logCrit = Get-AegisString 'events.monitor.summary_critical' @($criticalCount)
                $logErr = Get-AegisString 'events.monitor.summary_errors' @($errorCount)
                $logOth = Get-AegisString 'events.monitor.summary_other' @($eventCount - $criticalCount - $errorCount)
                $logCaptured = Get-AegisString 'events.monitor.log_captured_section'

                $logContent = @"
$logHdr
$logStart
$logEnd
$logDur
$logLogs
$logLvls
------------------------------------------------
$logTot
   $logCrit
   $logErr
   $logOth

$logCaptured
------------------------------------------------
$($monitorEvents | Format-List Time,Level,Log,Source,Id,RecordId,Message | Out-String -Width 240)
"@
                
                Set-Content -LiteralPath $logPath -Value $logContent -Encoding UTF8
                Write-Host ("`n" + (Get-AegisString 'events.monitor.exported_ok' @($logPath))) -ForegroundColor Green
            }
        }
        
        Read-Host (Get-AegisString 'common.press_enter_continue')
    }
}

# --- FUNCIONES AUXILIARES ---

function Export-DetailedEventReport {
    param(
        [Parameter(Mandatory=$true)]
        [array]$Events
    )
    
    $parentDir = Split-Path -Parent $PSScriptRoot
    $diagDir = Join-Path -Path $parentDir -ChildPath "Diagnosticos"
    if (-not (Test-Path $diagDir)) {
        New-Item -Path $diagDir -ItemType Directory | Out-Null
    }
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $reportPath = Join-Path -Path $diagDir -ChildPath "Reporte_Eventos_Detallado_$timestamp.html"
    
    # CSS mejorado y unificado
    $css = @"
    <style>
        :root { 
            --bg-color: #f4f7f9;
            --main-text-color: #2c3e50;
            --primary-color: #2980b9;
            --secondary-color: #34495e;
            --card-bg-color: #ffffff;
            --header-text-color: #ecf0f1;
            --border-color: #dfe6e9;
            --danger-color: #c0392b;
            --warning-color: #f39c12;
            --shadow: 0 5px 15px rgba(0,0,0,0.08);
        }
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; color: var(--main-text-color); background-color: var(--bg-color); max-width: 1400px; margin: auto; padding: 20px; }
        .header { background: linear-gradient(135deg, var(--secondary-color) 0%, var(--primary-color) 100%); color: var(--header-text-color); padding: 30px; border-radius: 8px; margin-bottom: 30px; box-shadow: var(--shadow); }
        h1, h2 { margin: 0; font-weight: 600; }
        h1 { font-size: 2.8em; display: flex; align-items: center; } h1 i { margin-right: 15px; }
        h2 { color: var(--secondary-color); border-bottom: 2px solid var(--border-color); padding-bottom: 10px; margin: 0 0 20px 0; font-size: 1.8em; display: flex; align-items: center; } h2 i { margin-right: 10px; color: var(--primary-color); }
        .timestamp { font-size: 1em; opacity: 0.9; margin-top: 5px; }
        
        .summary, .recommendations {
            background-color: var(--card-bg-color);
            border-radius: 8px;
            padding: 25px;
            margin-bottom: 25px;
            box-shadow: var(--shadow);
        }
        
        .issue-section {
            background-color: var(--card-bg-color);
            border-radius: 8px;
            box-shadow: var(--shadow);
            margin-bottom: 25px;
            overflow: hidden;
        }
        .issue-header {
            padding: 12px 20px;
            font-weight: bold;
            color: white;
            display: flex;
            justify-content: space-between;
            align-items: center;
            cursor: pointer;
        }
        
        .issue-header.critical { background: var(--danger-color); }
        .issue-header.warning { background: var(--warning-color); color: var(--main-text-color); }
        .issue-header.info { background: var(--primary-color); }
        .summary li.critical { color: var(--danger-color); font-weight: bold; }
        .summary li.warning { color: var(--warning-color); font-weight: bold; }
        .summary li.info { color: var(--main-text-color); }
        /* --- Fin de la adicion --- */

        .event { 
            padding: 12px 15px; 
            border-bottom: 1px solid var(--border-color); 
            transition: background-color 0.2s;
        }
        .event:hover { background-color: #f1f5f8; }
        .event:last-child { border-bottom: none; }
        .event-time { color: #7f8c8d; font-size: 14px; }
        .event-source { font-weight: bold; color: var(--main-text-color); }
        .event-message { margin-top: 5px; color: #212529; }
        
        .footer { text-align: center; margin-top: 40px; color: #7f8c8d; font-size: 0.8em; }
        .search-box { margin: 20px 0; text-align: right; }
        .search-box input { padding: 10px 15px; width: 98%; border: 1px solid var(--border-color); border-radius: 5px; font-size: 1em; }

        .navbar {
            background-color: var(--secondary-color);
            overflow: visible;
            position: sticky;
            top: 0;
            width: 100%;
            z-index: 1000;
            border-radius: 0 0 8px 8px;
            box-shadow: 0 2px 5px rgba(0,0,0,0.2);
            display: flex;
            justify-content: center;
            flex-wrap: wrap;
            padding: 8px 5px;
        }
        .navbar a {
            color: var(--header-text-color);
            background-color: var(--primary-color);
            text-align: center;
            padding: 10px 15px;
            text-decoration: none;
            font-size: 0.9em;
            font-weight: 600;
            border-radius: 5px;
            margin: 4px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.2);
            transition: all 0.2s ease-out;
        }
        .navbar a:hover {
            background-color: #1f6391;
            color: #ffffff;
        }
        /* --- FIN: CSS de Barra de Navegacion --- */

    </style>
    <script>
        function searchEvents() {
            const filter = document.getElementById('searchInput').value.toLowerCase();
            const events = document.getElementsByClassName('event');
            
            for (let i = 0; i < events.length; i++) {
                const event = events[i];
                const text = event.textContent.toLowerCase();
                event.style.display = text.includes(filter) ? '' : 'none';
            }
        }
        
        function toggleSection(sectionId) {
            const section = document.getElementById(sectionId);
            if (!section) return;
            const isHidden = window.getComputedStyle(section).display === 'none';
            section.style.display = isHidden ? 'block' : 'none';
        }
    </script>
"@
    
    # Generar contenido HTML
    $safeHostDetailed = [System.Net.WebUtility]::HtmlEncode([string]$env:COMPUTERNAME)
    $htmlLangDetailed = if (-not [string]::IsNullOrWhiteSpace([string]$Script:AegisI18nActiveLanguage)) { ([string]$Script:AegisI18nActiveLanguage).Trim() } else { 'es' }
    $detTitle = Get-AegisString 'events.detailed.doc_title'
    $detNavSummary = Get-AegisString 'events.detailed.nav_summary'
    $detNavEvents = Get-AegisString 'events.detailed.nav_events'
    $detNavRecs = Get-AegisString 'events.detailed.nav_recs'
    $detH1 = Get-AegisString 'events.detailed.h1'
    $detGenFor = Get-AegisString 'events.html.generated_for' @((Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $safeHostDetailed)
    $detExecTitle = Get-AegisString 'events.detailed.exec_summary'
    $detSummaryCount = Get-AegisString 'events.detailed.summary_count' @($Events.Count)
    $detPatternsHeading = Get-AegisString 'events.detailed.patterns_heading'
    $detSearchPlaceholder = Get-AegisString 'events.detailed.search_placeholder'
    $detEventsHeading = Get-AegisString 'events.detailed.events_heading'
    $detToggleText = Get-AegisString 'events.html.toggle_text'
    $detRecsHeading = Get-AegisString 'events.detailed.recs_heading'
    $detFooter = Get-AegisString 'events.html.footer' @($script:Version)

    $htmlContent = @"
<!DOCTYPE html>
<html lang="$htmlLangDetailed">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>$detTitle</title>
    $css
</head>
<body>
    <div class="navbar">
        <a href="#summary">$detNavSummary</a>
        <a href="#detailed-events">$detNavEvents</a>
        <a href="#recommendations">$detNavRecs</a>
    </div>
    <div class="header">
        <h1>$detH1</h1>
        <p class="timestamp">$detGenFor</p>
    </div>
    
    <div class="summary" id="summary">
        <h2>$detExecTitle</h2>
        <p>$detSummaryCount</p>
        
        <h3>$detPatternsHeading</h3>
        <ul>
"@
    
    $issuesByType = $Events | Group-Object Type | Sort-Object Count -Descending
    foreach ($issueGroup in $issuesByType) {
        $severityClass = if ($issueGroup.Count -gt 5) { "critical" } elseif ($issueGroup.Count -gt 2) { "warning" } else { "info" }
        $safeGroupName = [System.Net.WebUtility]::HtmlEncode((Get-AegisEventIssueTypeLabel -IssueType ([string]$issueGroup.Name)))
        $htmlContent += "            " + (Get-AegisString 'events.detailed.pattern_item' @($severityClass, $safeGroupName, $issueGroup.Count)) + "`n"
    }
    
    $htmlContent += @"
        </ul>
    </div>
    
    <div class="search-box">
        <input type="text" id="searchInput" onkeyup="searchEvents()" placeholder="$detSearchPlaceholder">
    </div>
    
    <h2 id="detailed-events">$detEventsHeading</h2>
"@
    
    # Agrupar eventos por tipo
    $currentSection = 1
    foreach ($issueGroup in $issuesByType) {
        $sectionId = "section-$currentSection"
        $severityClass = if ($issueGroup.Count -gt 5) { "critical" } elseif ($issueGroup.Count -gt 2) { "warning" } else { "info" }
        $safeGroupName = [System.Net.WebUtility]::HtmlEncode((Get-AegisEventIssueTypeLabel -IssueType ([string]$issueGroup.Name)))
        $sectionHdrText = Get-AegisString 'events.detailed.section_header' @($safeGroupName, $issueGroup.Count)
        
        $htmlContent += @"
    
    <div class="issue-section">
        <div class="issue-header $severityClass" onclick="toggleSection('$sectionId')">
            <span>$sectionHdrText</span>
            <span>$detToggleText</span>
        </div>
        <div id="$sectionId">
"@
        
        foreach ($event in $issueGroup.Group) {
            
            $safeMessage = ""
            if (-not [string]::IsNullOrWhiteSpace($event.Message)) {
                $safeMessage = @([string]$event.Message -split "`r?`n" | Select-Object -First 3 | ForEach-Object {
                    [System.Net.WebUtility]::HtmlEncode($_)
                }) -join "<br>"
            } else {
                $safeMessage = Get-AegisString 'events.common.message_unavailable_html'
            }
            $safeTime = [System.Net.WebUtility]::HtmlEncode([string]$event.Time)
            $safeSource = [System.Net.WebUtility]::HtmlEncode([string]$event.Source)
            $safeLog = [System.Net.WebUtility]::HtmlEncode([string]$event.Log)
            $srcLineText = Get-AegisString 'events.detailed.event_source_line' @($safeSource, $event.Id, $safeLog)
            
            $htmlContent += @"
            <div class="event">
                <div class="event-time">[$safeTime]</div>
                <div class="event-source">$srcLineText</div>
                <div class="event-message">$safeMessage</div>
            </div>
"@
        }
        
        $htmlContent += @"
        </div>
    </div>
"@
        
        $currentSection++
    }
    
    # Recomendaciones
    $htmlContent += @"
    
    <div class="recommendations" id="recommendations">
        <h2>$detRecsHeading</h2>
"@
    
    foreach ($issueGroup in $issuesByType) {
        $safeRecGroupName = [System.Net.WebUtility]::HtmlEncode((Get-AegisEventIssueTypeLabel -IssueType ([string]$issueGroup.Name)))
        $htmlContent += @"
        <h3>$safeRecGroupName</h3>
        <ul>
"@
        switch ($issueGroup.Name) {
            "Disk Errors" { 
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_disk_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_disk_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_disk_3')</li>
"@
            }
            "Driver Issues" { 
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_driver_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_driver_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_driver_3')</li>
"@
            }
            "Memory Problems" { 
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_memory_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_memory_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_memory_3')</li>
"@
            }
            "Network Failures" { 
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_network_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_network_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_network_3')</li>
"@
            }
            "Startup Failures" { 
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_startup_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_startup_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_startup_3')</li>
"@
            }
            "Application Crashes" { 
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_apps_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_apps_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_apps_3')</li>
"@
            }
            "System Freezes" { 
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_freeze_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_freeze_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_freeze_3')</li>
"@
            }
            "Security Failures" {
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_security_1')</li>
            <li>$(Get-AegisString 'events.detailed.rec_security_2')</li>
            <li>$(Get-AegisString 'events.detailed.rec_security_3')</li>
"@
            }
            default { 
                $safeFirstId = [System.Net.WebUtility]::HtmlEncode([string]$issueGroup.Group[0].Id)
                $safeFirstSource = [System.Net.WebUtility]::HtmlEncode([string]$issueGroup.Group[0].Source)
                $htmlContent += @"
            <li>$(Get-AegisString 'events.detailed.rec_default_1' @($safeFirstId, $safeFirstSource))</li>
            <li>$(Get-AegisString 'events.detailed.rec_default_2')</li>
"@
            }
        }
        $htmlContent += @"
        </ul>
"@
    }
    
    $htmlContent += @"
    </div>
    
    <div class="footer">
        <p>$detFooter</p>
    </div>
</body>
</html>
"@
    
    # Guardar el reporte
    Set-Content -LiteralPath $reportPath -Value $htmlContent -Encoding UTF8
    
    Write-Host ("`n" + (Get-AegisString 'events.detailed.generated_ok' @($reportPath))) -ForegroundColor Green
    $openChoice = Read-Host (Get-AegisString 'events.html.open_prompt')
    if (Test-AegisYesResponse -InputText $openChoice) {
        Start-Process -FilePath $reportPath
    }
}

function Export-EventResults {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [array]$Events,
        [string]$FileNamePrefix = "Resultados_Eventos"
    )
    
    $parentDir = Split-Path -Parent $PSScriptRoot
    $diagDir = Join-Path -Path $parentDir -ChildPath "Diagnosticos"
    if (-not (Test-Path -LiteralPath $diagDir)) {
        New-Item -Path $diagDir -ItemType Directory | Out-Null
    }
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $txtPath = Join-Path -Path $diagDir -ChildPath "${FileNamePrefix}_${timestamp}.txt"
    $csvPath = Join-Path -Path $diagDir -ChildPath "${FileNamePrefix}_${timestamp}.csv"
    
    # Exportar a TXT (formato legible)
    $txtHeader = Get-AegisString 'events.export.txt_header'
    $txtGenerated = Get-AegisString 'events.export.txt_generated' @((Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
    $txtSystem = Get-AegisString 'events.solutions.txt_system' @($env:COMPUTERNAME)
    $txtTotal = Get-AegisString 'events.export.txt_total' @($Events.Count)
    $txtContent = @"
$txtHeader
$txtGenerated
$txtSystem
$txtTotal
============================================================

"@
    
    $index = 1
    foreach ($event in $Events) {
        $time = $event.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss")
        $source = $event.ProviderName
        $id = $event.Id
        $level = Get-AegisEventLevelLabel -Level $event.Level
        
        $txtContent += @"
[$index] $time | $level | $source (ID: $id)
------------------------------------------------------------
$($event.Message)
============================================================

"@
        $index++
    }
    
    $txtContent += (Get-AegisString 'events.export.txt_footer' @($script:Version))
    
    Set-Content -LiteralPath $txtPath -Value $txtContent -Encoding UTF8
    
    # Exportar a CSV (para analisis de datos)
    $colDateTime = Get-AegisString 'events.export.csv_col_datetime'
    $colLevel = Get-AegisString 'events.export.csv_col_level'
    $colSource = Get-AegisString 'events.export.csv_col_source'
    $colId = Get-AegisString 'events.export.csv_col_id'
    $colMessage = Get-AegisString 'events.export.csv_col_message'
    $colLog = Get-AegisString 'events.export.csv_col_log'
    $msgUnavailable = Get-AegisString 'events.common.message_unavailable'

    $eventsForCsv = $Events | Select-Object @{
        Name = $colDateTime
        Expression = { $_.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss") }
    }, @{
        Name = $colLevel
        Expression = { Get-AegisEventLevelLabel -Level $_.Level }
    }, @{
        Name = $colSource
        Expression = { $_.ProviderName }
    }, @{
        Name = $colId
        Expression = { $_.Id }
    }, @{
        Name = $colMessage
        Expression = { if ([string]::IsNullOrWhiteSpace($_.Message)) { $msgUnavailable } else { ([string]$_.Message -split "`r?`n")[0] } }
    }, @{
        Name = $colLog
        Expression = { $_.LogName }
    }
    
    $eventsForCsv | Export-Csv -LiteralPath $csvPath -Encoding UTF8 -NoTypeInformation
    
    Write-Host ("`n" + (Get-AegisString 'events.export.success_header')) -ForegroundColor Green
    Write-Host ("   " + (Get-AegisString 'events.export.txt_line' @($txtPath)))
    Write-Host ("   " + (Get-AegisString 'events.export.csv_line' @($csvPath)))
    
    $openChoice = Read-Host ("`n" + (Get-AegisString 'events.export.open_folder_prompt'))
    if (Test-AegisYesResponse -InputText $openChoice) {
        Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$diagDir`""
    }
}
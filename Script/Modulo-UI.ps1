# =================================================================
# Motor de navegacion interactiva en consola para Aegis Phoenix Suite.
# Extension de Aegis Phoenix Suite. Copyright (C) 2026 SOFTMAXTER.
# Distribuido bajo la licencia del proyecto (ver LICENSE).
# El nucleo carga este archivo junto con los demas Modulo-*.ps1.
# =================================================================

function Enable-AegisConsoleVT {
    if ($null -ne $Script:AegisConsoleVTEnabled) { return [bool]$Script:AegisConsoleVTEnabled }
    $enabled = $false
    try {
        if (-not ('AegisConsoleVTNative' -as [type])) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class AegisConsoleVTNative {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr GetStdHandle(int nStdHandle);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);
}
"@ -ErrorAction Stop
        }
        $handle = [AegisConsoleVTNative]::GetStdHandle(-11)
        if ($handle -ne [IntPtr]::Zero -and $handle -ne ([IntPtr](-1))) {
            [uint32]$mode = 0
            if ([AegisConsoleVTNative]::GetConsoleMode($handle, [ref]$mode)) {
                if (($mode -band 0x0004) -ne 0) {
                    $enabled = $true
                } else {
                    $enabled = [bool][AegisConsoleVTNative]::SetConsoleMode($handle, ($mode -bor 0x0004))
                }
            }
        }
    } catch {
        $enabled = $false
    }
    $Script:AegisConsoleVTEnabled = $enabled
    return $enabled
}

function ConvertTo-AegisMenuItemHashtable {
    param([AllowNull()]$Item)
    if ($null -eq $Item) { return @{} }
    if ($Item -is [hashtable]) { return $Item }
    $map = @{}
    if ($Item -is [System.Collections.IDictionary]) {
        foreach ($key in $Item.Keys) { $map[[string]$key] = $Item[$key] }
        return $map
    }
    foreach ($prop in $Item.PSObject.Properties) {
        if ($prop -and -not [string]::IsNullOrWhiteSpace($prop.Name)) {
            $map[$prop.Name] = $prop.Value
        }
    }
    return $map
}

function Measure-AegisConsoleWrappedRows {
    param(
        [AllowNull()][string]$Text,
        [int]$WindowWidth = 0
    )
    if ($WindowWidth -lt 1) {
        $WindowWidth = 80
        try {
            $bw = [Console]::BufferWidth
            if ($bw -gt 0) {
                $WindowWidth = $bw
            } else {
                $ww = [Console]::WindowWidth
                if ($ww -gt 0) { $WindowWidth = $ww }
            }
        } catch { }
    }
    if ([string]::IsNullOrEmpty($Text)) { return 1 }
    $isLegacyConhost = ($PSVersionTable.PSVersion.Major -lt 6 -and [string]::IsNullOrEmpty($env:WT_SESSION))
    $lines = $Text -split '\r?\n'
    $rows = 0
    foreach ($line in $lines) {
        if ([string]::IsNullOrEmpty($line)) {
            $rows += 1
        } else {
            $wrapped = [Math]::Max(1, [int][Math]::Ceiling([double]$line.Length / [double]$WindowWidth))
            if ($isLegacyConhost -and ($line.Length % $WindowWidth) -eq 0) {
                $wrapped += 1
            }
            $rows += $wrapped
        }
    }
    return [Math]::Max(1, $rows)
}

function Format-AegisMenuWrappedLines {
    param(
        [AllowEmptyString()]
        [AllowNull()]
        [string]$Text,
        [int]$MaxWidth = 79,
        [string]$FirstPrefix = '',
        [string]$NextPrefix = '',
        [switch]$AutoHangingIndent
    )
    $safeWidth = [Math]::Max(20, $MaxWidth)
    $rawText = if ($null -eq $Text) { '' } else { [string]$Text }

    if (Get-Command -Name Format-WrappedText -ErrorAction SilentlyContinue) {
        $fmtParams = @{
            Text     = $rawText
            MaxWidth = $safeWidth
        }
        if ($PSBoundParameters.ContainsKey('FirstPrefix')) { $fmtParams['FirstPrefix'] = $FirstPrefix }
        if ($PSBoundParameters.ContainsKey('NextPrefix'))  { $fmtParams['NextPrefix']  = $NextPrefix }
        if ($AutoHangingIndent)                            { $fmtParams['AutoHangingIndent'] = $true }
        return [string[]]@(Format-WrappedText @fmtParams)
    }

    # Respaldo autocontenido si Modulo-UI.ps1 se carga de forma aislada en pruebas.
    $hasExplicitFirst = $PSBoundParameters.ContainsKey('FirstPrefix')
    $hasExplicitNext  = $PSBoundParameters.ContainsKey('NextPrefix')
    if ($rawText.Length -eq 0) {
        if ($hasExplicitFirst) { return [string[]]@($FirstPrefix) }
        return [string[]]@('')
    }

    $paragraphs = @($rawText -split '\r\n|\n|\r')
    $out = New-Object System.Collections.Generic.List[string]
    $isFirstPara = $true
    foreach ($para in $paragraphs) {
        if ([string]::IsNullOrWhiteSpace($para)) {
            if ($paragraphs.Count -eq 1 -and $hasExplicitFirst) { $out.Add($FirstPrefix) } else { $out.Add('') }
            continue
        }
        $pFirst = ''
        $pNext  = ''
        $body   = $para.Trim()
        if ($hasExplicitFirst -or $hasExplicitNext) {
            $pFirst = if ($isFirstPara -and $hasExplicitFirst) { $FirstPrefix } elseif ($hasExplicitNext) { $NextPrefix } else { ' ' * $FirstPrefix.Length }
            $pNext  = if ($hasExplicitNext) { $NextPrefix } elseif ($hasExplicitFirst) { ' ' * $FirstPrefix.Length } else { '' }
        } elseif ($AutoHangingIndent) {
            $lead = ''
            if ($para -match '^([ ]+)') { $lead = $Matches[1] }
            $pFirst = $lead
            $pNext  = if ($lead.Length -le ($safeWidth - 16)) { $lead } else { ' ' * [Math]::Max(0, $safeWidth - 20) }
            $body   = $para.Substring($lead.Length).TrimEnd()
        }
        $availFirst = [Math]::Max(1, $safeWidth - $pFirst.Length)
        $availNext  = [Math]::Max(1, $safeWidth - $pNext.Length)
        $cur = ''
        $avail = $availFirst
        $paraLines = New-Object System.Collections.Generic.List[string]
        foreach ($word in @($body -split '\s+' | Where-Object { $_ -ne '' })) {
            if ($cur.Length -eq 0) {
                while ($word.Length -gt $avail) {
                    $paraLines.Add($word.Substring(0, $avail))
                    $word = $word.Substring($avail)
                    $avail = $availNext
                }
                $cur = $word
            } elseif (($cur.Length + 1 + $word.Length) -le $avail) {
                $cur += ' ' + $word
            } else {
                $paraLines.Add($cur)
                $cur = ''
                $avail = $availNext
                while ($word.Length -gt $avail) {
                    $paraLines.Add($word.Substring(0, $avail))
                    $word = $word.Substring($avail)
                }
                $cur = $word
            }
        }
        if ($cur.Length -gt 0) { $paraLines.Add($cur) }
        for ($li = 0; $li -lt $paraLines.Count; $li++) {
            $pfx = if ($li -eq 0) { $pFirst } else { $pNext }
            $out.Add("$pfx$($paraLines[$li])")
        }
        $isFirstPara = $false
    }
    return [string[]]$out.ToArray()
}

function Set-AegisWindowTheme {
    param([Parameter(Mandatory=$true)]$Form)
    if ([System.Windows.Forms.SystemInformation]::HighContrast) { return }

    $canvas = [System.Drawing.Color]::FromArgb(20, 29, 43)
    $surface = [System.Drawing.Color]::FromArgb(33, 46, 63)
    $button = [System.Drawing.Color]::FromArgb(46, 62, 80)
    $border = [System.Drawing.Color]::FromArgb(74, 96, 116)
    $selection = [System.Drawing.Color]::FromArgb(34, 76, 111)
    $accent = [System.Drawing.Color]::FromArgb(117, 218, 225)
    $Form.BackColor = $canvas
    $pending = New-Object System.Collections.Stack
    $pending.Push($Form)
    while ($pending.Count) {
        $parentControl = $pending.Pop()
        foreach ($control in $parentControl.Controls) {
            if ($control -is [System.Windows.Forms.DataGridView]) {
                $control.BackgroundColor = $surface
                $control.GridColor = $border
                $control.EnableHeadersVisualStyles = $false
                $control.ColumnHeadersDefaultCellStyle.BackColor = $button
                $control.ColumnHeadersDefaultCellStyle.ForeColor = [System.Drawing.Color]::White
                $control.DefaultCellStyle.SelectionBackColor = $selection
                $control.DefaultCellStyle.SelectionForeColor = [System.Drawing.Color]::White
                continue
            }
            if ($control -is [System.Windows.Forms.GroupBox] -or $control -is [System.Windows.Forms.Panel]) {
                $control.BackColor = $surface
            } elseif ($control -is [System.Windows.Forms.Button]) {
                # Los colores de acciones y advertencias los define cada herramienta.
                $bg = $control.BackColor
                if ($bg.R -lt 110 -and [math]::Abs([int]$bg.R - $bg.G) -lt 6 -and [math]::Abs([int]$bg.G - $bg.B) -lt 6) {
                    $control.BackColor = $button
                    $control.ForeColor = [System.Drawing.Color]::White
                    $control.FlatAppearance.BorderColor = $border
                    $control.FlatAppearance.MouseOverBackColor = $selection
                }
            } elseif ($control -is [System.Windows.Forms.Label] -and $control.ForeColor.ToArgb() -eq [System.Drawing.Color]::Cyan.ToArgb()) {
                $control.ForeColor = $accent
            }
            if ($control.HasChildren) { $pending.Push($control) }
        }
    }
}

function Write-AegisConsoleFrameRow {
    param(
        [AllowEmptyString()][string]$Text = '',
        [Parameter(Mandatory=$true)][int]$ContentWidth,
        [System.ConsoleColor]$ForegroundColor = [System.ConsoleColor]::White,
        [switch]$Bold
    )

    $value = if ($null -eq $Text) { '' } else { [string]$Text }
    if ($value.Length -gt $ContentWidth) {
        $value = $value.Substring(0, [Math]::Max(0, $ContentWidth - 1)) + '…'
    }
    $padding = ' ' * [Math]::Max(0, ($ContentWidth - $value.Length))
    $vt = Enable-AegisConsoleVT
    $boldOn = if ($vt -and $Bold) { "$([char]27)[1m" } else { '' }
    $boldOff = if ($vt -and $Bold) { "$([char]27)[22m" } else { '' }

    Write-Host '  │ ' -ForegroundColor DarkCyan -NoNewline
    if ($boldOn) { Write-Host $boldOn -NoNewline }
    Write-Host $value -ForegroundColor $ForegroundColor -NoNewline
    if ($boldOff) { Write-Host $boldOff -NoNewline }
    if ($padding) { Write-Host $padding -NoNewline }
    Write-Host ' │' -ForegroundColor DarkCyan
}

function Get-AegisUIText {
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
        try { return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, $Fallback, $FormatArgs) } catch {}
    }
    return $Fallback
}

function Write-AegisMenuHeading {
    param(
        [Parameter(Mandatory=$true)][string]$Title,
        [string[]]$Parent,
        [string[]]$Context
    )

    $frameWidth = [Math]::Min(78, (Get-AegisConsoleWrapWidth -Margin 4 -Minimum 34 -Default 74))
    $frameWidth = [Math]::Max(24, $frameWidth)
    $contentWidth = [Math]::Max(18, ($frameWidth - 6))
    $rule = '─' * [Math]::Max(1, ($frameWidth - 4))
    $edition = if ($script:Version) { "SOFTMAXTER  ·  v$($script:Version)" } else { 'SOFTMAXTER' }
    $brand = '◈  AEGIS PHOENIX SUITE'
    $brandLine = $brand
    if (($brand.Length + $edition.Length + 2) -le $contentWidth) {
        $brandLine = $brand.PadRight($contentWidth - $edition.Length) + $edition
    }

    $homeTitle = Get-AegisUIText -Key 'menu.main.heading_title' -Fallback 'Inicio'
    $isHome = ($Title -eq 'Inicio' -or $Title -eq $homeTitle)

    $path = Get-AegisUIText -Key 'ui.panel_principal' -Fallback 'PANEL PRINCIPAL'
    if (-not $isHome) {
        $homeUpper = Get-AegisUIText -Key 'ui.inicio_upper' -Fallback 'INICIO'
        $parts = @($homeUpper) + @($Parent | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
        if ($parts.Count -gt 1) {
            $path = ($parts -join '  / ').ToUpperInvariant()
        }
    }

    $displayTitle = if ($isHome) { Get-AegisUIText -Key 'ui.centro_control' -Fallback 'CENTRO DE CONTROL' } else { $Title.ToUpperInvariant() }

    Write-Host ('  ╭' + $rule + '╮') -ForegroundColor DarkCyan
    Write-AegisConsoleFrameRow -Text $brandLine -ContentWidth $contentWidth -ForegroundColor Cyan -Bold
    Write-Host ('  ├' + $rule + '┤') -ForegroundColor DarkCyan

    foreach ($line in (Format-AegisMenuWrappedLines -Text $path -MaxWidth $contentWidth)) {
        Write-AegisConsoleFrameRow -Text $line -ContentWidth $contentWidth -ForegroundColor DarkGray
    }
    Write-AegisConsoleFrameRow -Text '' -ContentWidth $contentWidth
    foreach ($line in (Format-AegisMenuWrappedLines -Text $displayTitle -MaxWidth $contentWidth)) {
        Write-AegisConsoleFrameRow -Text $line -ContentWidth $contentWidth -ForegroundColor White -Bold
    }

    $contextLines = New-Object System.Collections.Generic.List[string]
    foreach ($contextItem in @($Context)) {
        if ($null -eq $contextItem -or [string]::IsNullOrWhiteSpace([string]$contextItem)) { continue }
        foreach ($line in (Format-AegisMenuWrappedLines -Text ([string]$contextItem) -MaxWidth $contentWidth)) {
            $contextLines.Add($line)
        }
    }
    if ($contextLines.Count -gt 0) {
        Write-AegisConsoleFrameRow -Text '' -ContentWidth $contentWidth
        foreach ($line in $contextLines) {
            Write-AegisConsoleFrameRow -Text $line -ContentWidth $contentWidth -ForegroundColor Gray
        }
    }
    Write-Host ('  ╰' + $rule + '╯') -ForegroundColor DarkCyan
    Write-Host ''
}

function Show-AegisConsoleMenu {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$Items,
        [switch]$AllowBack,
        [string]$BackValue = 'BACK',
        [int]$DefaultIndex = 0,
        [string]$FooterText = '',
        [string]$SeparatorText = '-------------------------------------------------------',
        [switch]$NoSeparator,
        [int]$Columns = 1,
        [switch]$Panel
    )

    $winWidth = 80
    $bufWidth = 80
    try { if ([Console]::WindowWidth -gt 20) { $winWidth = [Console]::WindowWidth } } catch { }
    try { if ([Console]::BufferWidth -gt 20) { $bufWidth = [Console]::BufferWidth } } catch { $bufWidth = $winWidth }
    $height = 0
    try { $height = [Console]::WindowHeight } catch { }

    $menuWidth = [Math]::Max(18, [Math]::Min(76, [Math]::Min(($winWidth - 4), ($bufWidth - 2))))
    $compact = ($Panel -and (($height -gt 0 -and $height -lt 20) -or $menuWidth -lt 38))

    $entries = New-Object System.Collections.ArrayList
    $enabledIndices = New-Object System.Collections.ArrayList

    for ($i = 0; $i -lt $Items.Count; $i++) {
        $item = ConvertTo-AegisMenuItemHashtable -Item $Items[$i]
        $type = 'Option'
        if ($item.ContainsKey('Type') -and $item['Type']) { $type = [string]$item['Type'] }
        if ($compact -and ($type -eq 'Blank' -or $type -eq 'Header')) { continue }

        $entry = @{
            Type = $type
            Value = $null
            Label = ''
            Color = [System.ConsoleColor]::White
            Hint = ''
            HintLines = @()
            Suffix = ''
            SuffixColor = [System.ConsoleColor]::Gray
            Details = @()
            Disabled = $false
            SpaceAfter = $false
            LineOffset = -1
            ColX = 0
        }

        if ($type -eq 'Option') {
            $entry.Value = $item['Value']
            $entry.Label = if ($item.ContainsKey('Label') -and $null -ne $item['Label']) { ([string]$item['Label']).TrimStart() } else { '' }
            if ($item.ContainsKey('Color') -and $null -ne $item['Color']) { $entry.Color = [System.ConsoleColor]$item['Color'] }
            if ($item.ContainsKey('Hint') -and $null -ne $item['Hint']) { $entry.Hint = [string]$item['Hint'] }
            if ($item.ContainsKey('Suffix') -and $null -ne $item['Suffix']) { $entry.Suffix = [string]$item['Suffix'] }
            if ($item.ContainsKey('SuffixColor') -and $null -ne $item['SuffixColor']) { $entry.SuffixColor = [System.ConsoleColor]$item['SuffixColor'] }
            if ($item.ContainsKey('Details') -and $null -ne $item['Details']) { $entry.Details = @($item['Details']) }
            if ($item.ContainsKey('Disabled')) { $entry.Disabled = [bool]$item['Disabled'] }
            if ($item.ContainsKey('SpaceAfter')) { $entry.SpaceAfter = [bool]$item['SpaceAfter'] }
            if (-not $entry.Disabled) {
                [void]$enabledIndices.Add($entries.Count)
            }
        } else {
            if ($item.ContainsKey('Text') -and $null -ne $item['Text']) { $entry.Label = [string]$item['Text'] }
            if ($item.ContainsKey('Color') -and $null -ne $item['Color']) { $entry.Color = [System.ConsoleColor]$item['Color'] }
        }
        [void]$entries.Add($entry)
    }

    if ($enabledIndices.Count -eq 0) {
        if ($AllowBack) { return $BackValue }
        return $null
    }

    $selectedPos = if ($DefaultIndex -ge 0 -and $DefaultIndex -lt $enabledIndices.Count) { $DefaultIndex } else { 0 }
    $selectedEntryIdx = [int]$enabledIndices[$selectedPos]

    $allSimpleOptions = ($entries.Count -eq $enabledIndices.Count)
    if ($allSimpleOptions) {
        foreach ($ent in $entries) {
            if ($ent.Details.Count -gt 0 -or $ent.SpaceAfter -or $ent.Hint) { $allSimpleOptions = $false; break }
        }
    }
    $useGrid = ($Columns -gt 1 -and $allSimpleOptions -and $enabledIndices.Count -gt 1 -and $winWidth -ge 64 -and -not $Panel)
    $colCount = if ($useGrid) { [Math]::Min($Columns, $enabledIndices.Count) } else { 1 }
    $gridRowCount = if ($useGrid) { [int][Math]::Ceiling([double]$enabledIndices.Count / [double]$colCount) } else { $entries.Count }
    $colGap = 3
    if ($useGrid) {
        $longestText = 0
        foreach ($ent in $entries) { $longestText = [Math]::Max($longestText, ($ent.Label.Length + 10)) }
        $availPerCol = [int][Math]::Floor(($menuWidth - 2 - ($colGap * ($colCount - 1))) / $colCount)
        $maxOptionWidth = [Math]::Max(18, [Math]::Min($availPerCol, $longestText))
        $colStride = $maxOptionWidth + $colGap
    } else {
        $maxOptionWidth = $menuWidth
        $colStride = $menuWidth
    }

    $showAllHints = ($Panel -and -not $compact -and $height -ge 24 -and $enabledIndices.Count -le 4 -and $menuWidth -ge 38)
    $hasHints = $false
    foreach ($idx in $enabledIndices) {
        $entry = $entries[[int]$idx]
        if (-not [string]::IsNullOrWhiteSpace($entry.Hint)) {
            $hasHints = $true
            $hintWidth = if ($showAllHints) { [Math]::Max(18, $menuWidth - 9) } else { [Math]::Max(18, $menuWidth - 8) }
            $firstPrefix = if ($showAllHints) { '       └ ' } else { '' }
            $nextPrefix = if ($showAllHints) { '         ' } else { '' }
            $entry.HintLines = @(Format-AegisMenuWrappedLines -Text $entry.Hint -MaxWidth $hintWidth -FirstPrefix $firstPrefix -NextPrefix $nextPrefix)
        }
    }
    $showHintPanel = ($Panel -and -not $showAllHints -and $hasHints)
    $maxHintLines = 0
    if ($showHintPanel) {
        foreach ($idx in $enabledIndices) {
            $maxHintLines = [Math]::Max($maxHintLines, $entries[[int]$idx].HintLines.Count)
        }
        $maxHintLines = [Math]::Max(1, $maxHintLines)
    }

    $writeHintPanel = {
        param($Entry)
        $innerWidth = [Math]::Max(18, $menuWidth - 6)
        if ($compact) {
            for ($j = 0; $j -lt $maxHintLines; $j++) {
                $line = [string]($Entry.HintLines[$j])
                Write-Host ('  ' + $line.PadRight($innerWidth)) -ForegroundColor Gray
            }
            return
        }
        $ruleWidth = [Math]::Max(1, $menuWidth - 4)
        Write-Host ('  ┌' + ('─' * $ruleWidth) + '┐') -ForegroundColor DarkCyan
        $caption = Get-AegisUIText -Key 'ui.detalle_opcion' -Fallback 'DETALLE DE LA OPCIÓN'
        if ($caption.Length -gt $innerWidth) { $caption = $caption.Substring(0, $innerWidth) }
        Write-Host ('  │ ' + $caption.PadRight($innerWidth) + ' │') -ForegroundColor Cyan
        for ($j = 0; $j -lt $maxHintLines; $j++) {
            $line = if ($j -lt $Entry.HintLines.Count) { [string]$Entry.HintLines[$j] } else { '' }
            if ($line.Length -gt $innerWidth) { $line = $line.Substring(0, $innerWidth) }
            Write-Host ('  │ ' + $line.PadRight($innerWidth) + ' │') -ForegroundColor Gray
        }
        Write-Host ('  └' + ('─' * $ruleWidth) + '┘') -ForegroundColor DarkCyan
    }

    $originalBackground = [System.ConsoleColor]::Black
    try { $originalBackground = [Console]::BackgroundColor } catch { }

    $writeOption = {
        param($Entry, [bool]$IsSelected)
        # Las opciones ya no muestran numeración; la selección se identifica con una flecha.
        $indent = '  '
        $arrow = if ($IsSelected) { '» ' } else { '  ' }
        $optionPrefix = $indent + $arrow
        $available = [Math]::Max(1, ($maxOptionWidth - $optionPrefix.Length))
        $label = [string]$Entry.Label
        $suffix = [string]$Entry.Suffix
        $suffixGap = if ($suffix) { 2 } else { 0 }
        if (($label.Length + $suffix.Length + $suffixGap) -gt $available) {
            if ($label.Length -ge $available) {
                $label = $label.Substring(0, [Math]::Max(0, $available - 1)) + '…'
                $suffix = ''
            } else {
                $suffixSpace = [Math]::Max(0, ($available - $label.Length - 3))
                if ($suffix.Length -gt $suffixSpace) { $suffix = $suffix.Substring(0, [Math]::Max(0, $suffixSpace - 1)) + '…' }
            }
        }
        if ($Entry.Disabled) {
            $linePrefix = '  --  '
            Write-Host ($linePrefix + $label) -ForegroundColor DarkGray -NoNewline
        } elseif ($IsSelected) {
            $linePrefix = $optionPrefix
            Write-Host ($linePrefix + $label) -ForegroundColor Black -BackgroundColor Cyan -NoNewline
        } else {
            $linePrefix = $optionPrefix
            Write-Host $indent -NoNewline
            Write-Host $arrow -ForegroundColor DarkCyan -NoNewline
            Write-Host $label -ForegroundColor $Entry.Color -NoNewline
        }
        $usedLength = $linePrefix.Length + $label.Length
        if ($suffix) {
            $suffixText = '  ' + $suffix
            Write-Host $suffixText -ForegroundColor $Entry.SuffixColor -BackgroundColor $originalBackground -NoNewline
            $usedLength += $suffixText.Length
        }
        $remaining = [Math]::Max(0, ($maxOptionWidth - $usedLength))
        if ($remaining -gt 0) { Write-Host (' ' * $remaining) -BackgroundColor $originalBackground -NoNewline }
    }

    if ([string]::IsNullOrWhiteSpace($FooterText)) {
        $keys = if ($useGrid) { '↑ ↓ ← →' } else { '↑ ↓' }
        $FooterText = Get-AegisUIText -Key 'ui.footer_nav' -Fallback "  {0}  Navegar   ·   Enter  Abrir" -FormatArgs @($keys)
        if ($AllowBack) { $FooterText += (Get-AegisUIText -Key 'ui.footer_back' -Fallback '   ·   Esc  Regresar') }
    }

    $menuWrapWidth = $menuWidth
    $measureWrappedRows = {
        param([string]$Text)
        # El salto físico depende del ancho del búfer, aunque el menú sea más estrecho.
        return (Measure-AegisConsoleWrappedRows -Text $Text -WindowWidth $bufWidth)
    }

    $interactiveOk = $true
    try {
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { $interactiveOk = $false }
        [void][Console]::KeyAvailable
        [void][Console]::CursorTop
    } catch { $interactiveOk = $false }

    if (-not $interactiveOk) {
        Write-Host (Get-AegisUIText -Key 'ui.selecciona_accion' -Fallback '  SELECCIONA UNA ACCIÓN') -ForegroundColor Cyan
        Write-Host ('  ' + ('─' * [Math]::Max(12, $menuWidth - 2))) -ForegroundColor DarkGray
        $number = 0
        foreach ($entry in $entries) {
            switch ($entry.Type) {
                'Blank' { Write-Host '' }
                'Header' { Write-Host ("  ◆ " + $entry.Label.Trim().ToUpperInvariant()) -ForegroundColor Cyan }
                'Separator' { Write-Host ('  ' + ('─' * [Math]::Max(12, $menuWidth - 2))) -ForegroundColor DarkGray }
                'Text' { Write-Host ("  · " + $entry.Label) -ForegroundColor Gray }
                'Option' {
                    if ($entry.Disabled) { Write-Host ("     --  $($entry.Label)") -ForegroundColor DarkGray }
                    else {
                        $number++
                        Write-Host ('  ›  ' + $entry.Label) -ForegroundColor $entry.Color
                        if ($Panel -and $entry.Hint) { Write-Host ('       ' + $entry.Hint) -ForegroundColor Gray }
                    }
                    foreach ($detail in $entry.Details) {
                        if ($detail -is [string]) { Write-Host ("       $detail") -ForegroundColor Gray }
                        else {
                            $detailMap = ConvertTo-AegisMenuItemHashtable -Item $detail
                            $detailText = if ($detailMap.ContainsKey('Text')) { [string]$detailMap['Text'] } else { '' }
                            Write-Host ("       $detailText") -ForegroundColor Gray
                        }
                    }
                }
            }
        }
        if ([Console]::IsInputRedirected -and $Host.Name -eq 'ConsoleHost') {
            if ($AllowBack) { return $BackValue }
            return
        }
        $prompt = Get-AegisUIText -Key 'ui.prompt_pos' -Fallback "Selecciona la posición de la opción mostrada (1–{0})" -FormatArgs @($number)
        if ($AllowBack) {
            $backLabel = if ($BackValue -eq 'EXIT') { Get-AegisUIText -Key 'ui.prompt_exit' -Fallback 'salir' } else { Get-AegisUIText -Key 'ui.prompt_return' -Fallback 'regresar' }
            $prompt += Get-AegisUIText -Key 'ui.prompt_back_suffix' -Fallback " o 0 para {0}" -FormatArgs @($backLabel)
        }
        while ($true) {
            $answer = Read-Host $prompt
            if ($null -eq $answer) { if ($AllowBack) { return $BackValue }; return }
            $index = 0
            if ([int]::TryParse($answer, [ref]$index)) {
                if ($AllowBack -and $index -eq 0) { return $BackValue }
                if ($index -ge 1 -and $index -le $number) { return $entries[[int]$enabledIndices[$index - 1]].Value }
            }
        }
    }

    $prevCursorVisible = $true
    try { $prevCursorVisible = [Console]::CursorVisible } catch { }
    try {
        try { [Console]::CursorVisible = $false } catch { }

        Write-Host (Get-AegisUIText -Key 'ui.selecciona_accion' -Fallback '  SELECCIONA UNA ACCIÓN') -ForegroundColor Cyan
        Write-Host ('  ' + ('─' * [Math]::Max(12, $menuWidth - 2))) -ForegroundColor DarkGray
        $totalRows = 2

        if ($useGrid) {
            for ($r = 0; $r -lt $gridRowCount; $r++) {
                for ($c = 0; $c -lt $colCount; $c++) {
                    $idx = ($c * $gridRowCount) + $r
                    if ($idx -lt $entries.Count) {
                        $entry = $entries[$idx]
                        $entry.LineOffset = $totalRows
                        $entry.ColX = $c * $colStride
                        & $writeOption $entry ($idx -eq $selectedEntryIdx)
                        if ($c -lt ($colCount - 1)) { Write-Host (' ' * $colGap) -NoNewline }
                    }
                }
                Write-Host ''
                $totalRows++
            }
            Write-Host ''
            $totalRows++
        } else {
            for ($i = 0; $i -lt $entries.Count; $i++) {
                $entry = $entries[$i]
                switch ($entry.Type) {
                    'Blank' {
                        Write-Host ''
                        $totalRows++
                    }
                    'Header' {
                        $header = '  ◆ ' + $entry.Label.Trim().ToUpperInvariant()
                        foreach ($line in (Format-AegisMenuWrappedLines -Text $header -MaxWidth $menuWrapWidth)) {
                            Write-Host $line -ForegroundColor Cyan
                            $totalRows += (& $measureWrappedRows $line)
                        }
                    }
                    'Separator' {
                        $sepLine = '  ' + ('─' * [Math]::Max(12, $menuWidth - 2))
                        Write-Host $sepLine -ForegroundColor DarkGray
                        $totalRows += (& $measureWrappedRows $sepLine)
                    }
                    'Text' {
                        foreach ($line in (Format-AegisMenuWrappedLines -Text ('  · ' + $entry.Label) -MaxWidth $menuWrapWidth)) {
                            Write-Host $line -ForegroundColor Gray
                            $totalRows += (& $measureWrappedRows $line)
                        }
                    }
                    'Option' {
                        $entry.LineOffset = $totalRows
                        $entry.ColX = 0
                        & $writeOption $entry ($i -eq $selectedEntryIdx)
                        Write-Host ''
                        $totalRows++

                        if ($showAllHints -and $entry.HintLines.Count -gt 0) {
                            foreach ($hintLine in $entry.HintLines) {
                                Write-Host $hintLine -ForegroundColor Gray
                                $totalRows += (& $measureWrappedRows $hintLine)
                            }
                        }

                        foreach ($detail in $entry.Details) {
                            $detailMap = if ($detail -is [string]) { $null } else { ConvertTo-AegisMenuItemHashtable -Item $detail }
                            if ($null -ne $detailMap -and $detailMap.ContainsKey('Prefix') -and $detailMap['Prefix']) {
                                $prefix = [string]$detailMap['Prefix']
                                $prefixColor = if ($detailMap.ContainsKey('PrefixColor') -and $null -ne $detailMap['PrefixColor']) { [System.ConsoleColor]$detailMap['PrefixColor'] } else { [System.ConsoleColor]::White }
                                $detailText = if ($detailMap.ContainsKey('Text') -and $null -ne $detailMap['Text']) { [string]$detailMap['Text'] } else { '' }
                                $textColor = if ($detailMap.ContainsKey('Color') -and $null -ne $detailMap['Color']) { [System.ConsoleColor]$detailMap['Color'] } else { [System.ConsoleColor]::Gray }
                                $continuation = ' ' * [Math]::Min($prefix.Length, 8)
                                $wrappedDetail = @(Format-AegisMenuWrappedLines -Text $detailText -MaxWidth $menuWrapWidth -FirstPrefix $prefix -NextPrefix $continuation)
                                for ($wi = 0; $wi -lt $wrappedDetail.Count; $wi++) {
                                    $line = [string]$wrappedDetail[$wi]
                                    if ($wi -eq 0 -and $line.StartsWith($prefix)) {
                                        Write-Host $prefix -ForegroundColor $prefixColor -NoNewline
                                        Write-Host $line.Substring($prefix.Length) -ForegroundColor $textColor
                                    } else { Write-Host $line -ForegroundColor $textColor }
                                    $totalRows += (& $measureWrappedRows $line)
                                }
                            } else {
                                $detailText = if ($null -ne $detailMap -and $detailMap.ContainsKey('Text')) { [string]$detailMap['Text'] } else { [string]$detail }
                                foreach ($line in (Format-AegisMenuWrappedLines -Text ('      ' + $detailText) -MaxWidth $menuWrapWidth)) {
                                    Write-Host $line -ForegroundColor Gray
                                    $totalRows += (& $measureWrappedRows $line)
                                }
                            }
                        }
                        if ($entry.SpaceAfter) { Write-Host ''; $totalRows++ }
                    }
                }
            }
        }

        if (-not $NoSeparator) {
            $separatorLine = '  ' + ('─' * [Math]::Max(12, $menuWidth - 2))
            Write-Host $separatorLine -ForegroundColor DarkGray
            $totalRows += (& $measureWrappedRows $separatorLine)
        }

        $hintOffset = $totalRows
        $hintPanelHeight = 0
        if ($showHintPanel) {
            & $writeHintPanel $entries[$selectedEntryIdx]
            $hintPanelHeight = if ($compact) { $maxHintLines } else { $maxHintLines + 3 }
            $totalRows += $hintPanelHeight
        }

        $wrappedFooter = @(Format-AegisMenuWrappedLines -Text $FooterText -MaxWidth $menuWrapWidth)
        foreach ($line in $wrappedFooter) {
            foreach ($part in ($line -csplit '(Enter|Esc|↑ ↓(?: ← →)?)')) {
                $color = if ($part -in @('Enter', 'Esc', '↑ ↓', '↑ ↓ ← →')) { 'Yellow' } else { 'Gray' }
                Write-Host $part -ForegroundColor $color -NoNewline
            }
            Write-Host ''
            $totalRows += (& $measureWrappedRows $line)
        }
        Write-Host ''
        $totalRows++

        $afterTop = 0
        try { $afterTop = [Console]::CursorTop } catch { }
        $baseTop = $afterTop - $totalRows

        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }

        while ($true) {
            $keyInfo = [Console]::ReadKey($true)
            $oldPos = $selectedPos
            switch ($keyInfo.Key) {
                'UpArrow' { $selectedPos = if ($selectedPos -le 0) { $enabledIndices.Count - 1 } else { $selectedPos - 1 } }
                'DownArrow' { $selectedPos = if ($selectedPos -ge ($enabledIndices.Count - 1)) { 0 } else { $selectedPos + 1 } }
                'LeftArrow' {
                    if ($useGrid -and $selectedPos -ge $gridRowCount) { $selectedPos -= $gridRowCount }
                }
                'RightArrow' {
                    if ($useGrid -and $selectedPos -lt (($colCount - 1) * $gridRowCount)) {
                        $nextPos = $selectedPos + $gridRowCount
                        $selectedPos = if ($nextPos -lt $enabledIndices.Count) { $nextPos } else { $enabledIndices.Count - 1 }
                    }
                }
                'Home' { $selectedPos = 0 }
                'End' { $selectedPos = $enabledIndices.Count - 1 }
                'Enter' {
                    try { [Console]::SetCursorPosition(0, $afterTop) } catch { }
                    return $entries[$selectedEntryIdx].Value
                }
                'Backspace' {
                    if ($AllowBack) {
                        try { [Console]::SetCursorPosition(0, $afterTop) } catch { }
                        return $BackValue
                    }
                }
                'Escape' {
                    if ($AllowBack) {
                        try { [Console]::SetCursorPosition(0, $afterTop) } catch { }
                        return $BackValue
                    }
                }
                default { }
            }

            if ($selectedPos -ne $oldPos) {
                $oldEntryIdx = $selectedEntryIdx
                $selectedEntryIdx = [int]$enabledIndices[$selectedPos]
                $oldY = $baseTop + $entries[$oldEntryIdx].LineOffset
                $newY = $baseTop + $entries[$selectedEntryIdx].LineOffset
                $currentBufferHeight = 0
                $currentBufferWidth = 0
                try { $currentBufferHeight = [Console]::BufferHeight; $currentBufferWidth = [Console]::BufferWidth } catch { }

                if ($oldY -ge 0 -and $oldY -lt $currentBufferHeight -and $entries[$oldEntryIdx].ColX -ge 0 -and $entries[$oldEntryIdx].ColX -lt $currentBufferWidth) {
                    try { [Console]::SetCursorPosition($entries[$oldEntryIdx].ColX, $oldY) } catch { continue }
                    & $writeOption $entries[$oldEntryIdx] $false
                }
                if ($newY -ge 0 -and $newY -lt $currentBufferHeight -and $entries[$selectedEntryIdx].ColX -ge 0 -and $entries[$selectedEntryIdx].ColX -lt $currentBufferWidth) {
                    try { [Console]::SetCursorPosition($entries[$selectedEntryIdx].ColX, $newY) } catch { continue }
                    & $writeOption $entries[$selectedEntryIdx] $true
                }
                if ($showHintPanel) {
                    try { [Console]::SetCursorPosition(0, $baseTop + $hintOffset) } catch { continue }
                    & $writeHintPanel $entries[$selectedEntryIdx]
                }
            }
        }
    } finally {
        try { [Console]::CursorVisible = $prevCursorVisible } catch { }
    }
}

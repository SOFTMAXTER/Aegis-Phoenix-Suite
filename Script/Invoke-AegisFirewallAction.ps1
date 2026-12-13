[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Block','Unblock')]
    [string]$Action,

    [Parameter(Mandatory=$true)]
    [string]$Program
)

$ErrorActionPreference = 'Stop'

$script:AegisFirewallI18nPath = Join-Path $PSScriptRoot 'I18n.ps1'
if (Test-Path -LiteralPath $script:AegisFirewallI18nPath -PathType Leaf) {
    try {
        . $script:AegisFirewallI18nPath
        $savedLang = Get-AegisSavedLanguagePreference
        [void](Initialize-AegisI18n -PreferredLanguage $savedLang)
    } catch {}
}

function Get-FirewallText {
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

function ConvertTo-SafeElevationArgument {
    param([AllowEmptyString()][string]$Value)
    if ($null -eq $Value -or $Value.Length -eq 0) { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('"')
    $slashes = 0
    foreach ($ch in $Value.ToCharArray()) {
        if ($ch -eq '\') { $slashes++; continue }
        if ($ch -eq '"') {
            [void]$sb.Append(('\' * (($slashes * 2) + 1)))
            [void]$sb.Append('"')
            $slashes = 0
            continue
        }
        if ($slashes -gt 0) { [void]$sb.Append(('\' * $slashes)); $slashes = 0 }
        [void]$sb.Append($ch)
    }
    if ($slashes -gt 0) { [void]$sb.Append(('\' * ($slashes * 2))) }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function Show-FirewallError {
    param([string]$Message)
    $title = Get-FirewallText -Key 'firewall.dialog_title' -Fallback 'Aegis Phoenix - Firewall'
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        [System.Windows.Forms.MessageBox]::Show($Message, $title, 0, 16) | Out-Null
    } catch {
        Write-Error $Message
    }
}

try {
    $expandedProgram = [Environment]::ExpandEnvironmentVariables($Program.Trim())
    $fullPath = [IO.Path]::GetFullPath($expandedProgram)
    if ([IO.Path]::GetExtension($fullPath) -ine '.exe') {
        throw (Get-FirewallText -Key 'firewall.err_only_exe' -Fallback 'Solo se admiten archivos .exe.')
    }
    if ($Action -eq 'Block' -and -not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
        throw (Get-FirewallText -Key 'firewall.err_not_found' -Fallback 'El ejecutable no existe: {0}' -FormatArgs @($fullPath))
    }

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        $argString = @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden',
            '-File', (ConvertTo-SafeElevationArgument $PSCommandPath),
            '-Action', $Action,
            '-Program', (ConvertTo-SafeElevationArgument $fullPath)
        ) -join ' '
        try {
            Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -ArgumentList $argString -ErrorAction Stop | Out-Null
        } catch {
            # El usuario cancelo el prompt de UAC u otro error al elevar; salir sin ruido.
        }
        return
    }

    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $hash = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($fullPath.ToLowerInvariant()))) -replace '-', '').Substring(0, 20)
    } finally { $sha.Dispose() }

    $legacyRuleName = "AegisPhoenixBlock_$hash"
    $outRuleName = "AegisPhoenixBlock_Out_$hash"
    $inRuleName = "AegisPhoenixBlock_In_$hash"
    $fileName = [IO.Path]::GetFileName($fullPath)

    if ($Action -eq 'Block') {
        foreach ($existingName in @($legacyRuleName, $outRuleName, $inRuleName)) {
            Get-NetFirewallRule -Name $existingName -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction Stop
        }
        $outDisplay = Get-FirewallText -Key 'firewall.rule_outbound' -Fallback "Aegis Phoenix - Bloqueo Salida - {0}" -FormatArgs @($fileName)
        $inDisplay  = Get-FirewallText -Key 'firewall.rule_inbound'  -Fallback "Aegis Phoenix - Bloqueo Entrada - {0}" -FormatArgs @($fileName)
        New-NetFirewallRule -Name $outRuleName -DisplayName $outDisplay -Direction Outbound -Program $fullPath -Action Block -Enabled True -Profile Any -ErrorAction Stop | Out-Null
        New-NetFirewallRule -Name $inRuleName -DisplayName $inDisplay -Direction Inbound -Program $fullPath -Action Block -Enabled True -Profile Any -ErrorAction Stop | Out-Null
    } else {
        foreach ($existingName in @($legacyRuleName, $outRuleName, $inRuleName)) {
            Get-NetFirewallRule -Name $existingName -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction Stop
        }
    }
} catch {
    Show-FirewallError -Message (Get-FirewallText -Key 'firewall.err_action_failed' -Fallback 'No se pudo completar la accion de Firewall ({0}): {1}' -FormatArgs @($Action, $_.Exception.Message))
}

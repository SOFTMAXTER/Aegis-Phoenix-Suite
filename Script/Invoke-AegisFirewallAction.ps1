[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Block','Unblock')]
    [string]$Action,

    [Parameter(Mandatory=$true)]
    [string]$Program
)

$ErrorActionPreference = 'Stop'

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
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        [System.Windows.Forms.MessageBox]::Show($Message, 'Aegis Phoenix - Firewall', 0, 16) | Out-Null
    } catch {
        Write-Error $Message
    }
}

try {
    $expandedProgram = [Environment]::ExpandEnvironmentVariables($Program.Trim())
    $fullPath = [IO.Path]::GetFullPath($expandedProgram)
    if ([IO.Path]::GetExtension($fullPath) -ine '.exe') {
        throw 'Solo se admiten archivos .exe.'
    }
    if ($Action -eq 'Block' -and -not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
        throw "El ejecutable no existe: $fullPath"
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
        New-NetFirewallRule -Name $outRuleName -DisplayName "Aegis Phoenix - Bloqueo Salida - $fileName" -Direction Outbound -Program $fullPath -Action Block -Enabled True -Profile Any -ErrorAction Stop | Out-Null
        New-NetFirewallRule -Name $inRuleName -DisplayName "Aegis Phoenix - Bloqueo Entrada - $fileName" -Direction Inbound -Program $fullPath -Action Block -Enabled True -Profile Any -ErrorAction Stop | Out-Null
    } else {
        foreach ($existingName in @($legacyRuleName, $outRuleName, $inRuleName)) {
            Get-NetFirewallRule -Name $existingName -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction Stop
        }
    }
} catch {
    Show-FirewallError -Message "No se pudo completar la accion de Firewall ($Action): $($_.Exception.Message)"
}

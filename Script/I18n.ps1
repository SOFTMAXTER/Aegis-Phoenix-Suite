# =================================================================
# Motor de internacionalizacion (i18n) de Aegis Phoenix Suite.
# Copyright (C) 2026 SOFTMAXTER.
# Distribuido bajo la licencia del proyecto (ver LICENSE).
# Carga paquetes JSON desde \Lang\ y detecta el idioma del sistema.
# =================================================================

$Script:AegisI18nBaseLanguage = 'es'
$Script:AegisI18nLangDir = $null
$Script:AegisI18nRequestedLanguage = 'auto'
$Script:AegisI18nActiveLanguage = 'es'
$Script:AegisI18nActiveMeta = $null
$Script:AegisI18nHostCulture = 'es'
$Script:AegisI18nFallbackStrings = @{}
$Script:AegisI18nStrings = @{}
$Script:AegisI18nInitialized = $false
$Script:AegisI18nUseBaseOnly = $false
$Script:UI_LANGUAGE = 'auto'

function Get-AegisI18nInstallRoot {
    if (-not [string]::IsNullOrWhiteSpace($script:AegisScriptRoot)) {
        return (Split-Path -Parent $script:AegisScriptRoot)
    }
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        return (Split-Path -Parent $PSScriptRoot)
    }
    return $PWD.Path
}

function Get-AegisSettingsPath {
    return (Join-Path (Get-AegisI18nInstallRoot) 'Config\settings.json')
}

function Get-AegisSavedLanguagePreference {
    $settingsPath = Get-AegisSettingsPath
    if (Test-Path -LiteralPath $settingsPath -PathType Leaf) {
        try {
            $raw = [System.IO.File]::ReadAllText($settingsPath, [System.Text.Encoding]::UTF8)
            if (-not [string]::IsNullOrWhiteSpace($raw)) {
                $cfg = $raw | ConvertFrom-Json -ErrorAction Stop
                if ($null -ne $cfg -and $cfg.PSObject.Properties['Language'] -and -not [string]::IsNullOrWhiteSpace([string]$cfg.Language)) {
                    return ([string]$cfg.Language).Trim()
                }
            }
        } catch {}
    }
    return 'auto'
}

function Save-AegisLanguagePreference {
    param(
        [string]$LanguageCode = 'auto'
    )

    $langValue = if ([string]::IsNullOrWhiteSpace($LanguageCode)) { 'auto' } else { $LanguageCode.Trim() }
    $settingsPath = Get-AegisSettingsPath
    $payload = [ordered]@{
        SchemaVersion = 1
        Language      = $langValue
        UpdatedAt     = (Get-Date).ToString('o')
    }

    try {
        if (Get-Command -Name Write-AegisJsonAtomic -ErrorAction SilentlyContinue) {
            Write-AegisJsonAtomic -InputObject $payload -Path $settingsPath
        } else {
            $dir = Split-Path -Parent $settingsPath
            if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
                New-Item -Path $dir -ItemType Directory -Force -ErrorAction Stop | Out-Null
            }
            $json = $payload | ConvertTo-Json -Depth 4
            [System.IO.File]::WriteAllText($settingsPath, $json, (New-Object System.Text.UTF8Encoding($false)))
        }
        return $true
    } catch {
        if (Get-Command -Name Write-Log -ErrorAction SilentlyContinue) {
            Write-Log -LogLevel WARN -Message "I18N: No se pudo guardar la preferencia de idioma en '$settingsPath': $($_.Exception.Message)"
        }
        return $false
    }
}

function Get-AegisHostUICultureName {
    try {
        $culture = [System.Globalization.CultureInfo]::CurrentUICulture
        if ($null -ne $culture -and -not [string]::IsNullOrWhiteSpace($culture.Name)) {
            return $culture.Name
        }
    } catch {}

    try {
        $uiCulture = Get-UICulture -ErrorAction SilentlyContinue
        if ($null -ne $uiCulture -and -not [string]::IsNullOrWhiteSpace($uiCulture.Name)) {
            return $uiCulture.Name
        }
    } catch {}

    try {
        $current = [System.Globalization.CultureInfo]::CurrentCulture
        if ($null -ne $current -and -not [string]::IsNullOrWhiteSpace($current.Name)) {
            return $current.Name
        }
    } catch {}

    return $Script:AegisI18nBaseLanguage
}

function ConvertTo-AegisFlatStringTable {
    param(
        [Parameter(Mandatory = $false)]
        $InputObject,
        [string]$Prefix = '',
        [hashtable]$Target = $null
    )

    if ($null -eq $Target) {
        $Target = New-Object System.Collections.Hashtable ([System.StringComparer]::OrdinalIgnoreCase)
    }
    if ($null -eq $InputObject) { return $Target }

    foreach ($prop in $InputObject.PSObject.Properties) {
        $name = [string]$prop.Name
        if ([string]::IsNullOrWhiteSpace($name)) { continue }
        if ($Prefix -eq '' -and $name -eq '_meta') { continue }

        $fullKey = if ([string]::IsNullOrWhiteSpace($Prefix)) { $name } else { "$Prefix.$name" }
        $val = $prop.Value

        if ($null -eq $val) {
            $Target[$fullKey] = ''
        } elseif ($val -is [System.Management.Automation.PSCustomObject]) {
            [void](ConvertTo-AegisFlatStringTable -InputObject $val -Prefix $fullKey -Target $Target)
        } else {
            $Target[$fullKey] = [string]$val
        }
    }

    return $Target
}

function Read-AegisLanguageJsonFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath
    )

    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        return $null
    }

    try {
        $rawJson = [System.IO.File]::ReadAllText($FilePath, [System.Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($rawJson)) { return $null }
        $parsed = $rawJson | ConvertFrom-Json -ErrorAction Stop
        $meta = $null
        if ($null -ne $parsed.PSObject.Properties['_meta']) {
            $meta = $parsed._meta
        }
        $code = [System.IO.Path]::GetFileNameWithoutExtension($FilePath)
        if ($null -ne $meta -and $meta.PSObject.Properties['code'] -and -not [string]::IsNullOrWhiteSpace([string]$meta.code)) {
            $code = ([string]$meta.code).Trim()
        }
        $table = ConvertTo-AegisFlatStringTable -InputObject $parsed
        return [pscustomobject]@{
            Path    = $FilePath
            Code    = $code
            Meta    = $meta
            Strings = $table
        }
    } catch {
        if (Get-Command -Name Write-Log -ErrorAction SilentlyContinue) {
            Write-Log -LogLevel WARN -Message "I18N: Error leyendo paquete de idioma '$FilePath': $($_.Exception.Message)"
        }
        return $null
    }
}

function Resolve-AegisLanguageFilePath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LangDir,
        [Parameter(Mandatory = $true)]
        [string]$CultureCode
    )

    if (-not (Test-Path -LiteralPath $LangDir -PathType Container)) {
        return $null
    }

    $normalized = $CultureCode.Trim().Replace('_', '-')
    if ([string]::IsNullOrWhiteSpace($normalized)) {
        $normalized = $Script:AegisI18nBaseLanguage
    }

    $candidates = New-Object System.Collections.Generic.List[string]
    [void]$candidates.Add($normalized)

    if ($normalized -match '^([A-Za-z]{2,3})-') {
        $neutral = $matches[1]
        if (-not $candidates.Contains($neutral)) {
            [void]$candidates.Add($neutral)
        }
    }

    if (-not $candidates.Contains($Script:AegisI18nBaseLanguage)) {
        [void]$candidates.Add($Script:AegisI18nBaseLanguage)
    }

    $availableFiles = @(Get-ChildItem -LiteralPath $LangDir -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name)
    $metaCodes = $null
    foreach ($candidate in $candidates) {
        $match = $availableFiles | Where-Object {
            [string]::Equals($_.BaseName.Replace('_', '-'), $candidate, [System.StringComparison]::OrdinalIgnoreCase)
        } | Select-Object -First 1
        if ($null -ne $match) {
            return $match.FullName
        }

        if ($null -eq $metaCodes) {
            $metaCodes = @()
            foreach ($file in $availableFiles) {
                $pack = Read-AegisLanguageJsonFile -FilePath $file.FullName
                if ($null -ne $pack -and $null -ne $pack.Meta -and $pack.Meta.PSObject.Properties['code'] -and -not [string]::IsNullOrWhiteSpace([string]$pack.Meta.code)) {
                    $metaCodes += [pscustomobject]@{
                        Code     = ([string]$pack.Meta.code).Trim().Replace('_', '-')
                        FullName = $file.FullName
                    }
                }
            }
        }
        $metaMatch = $metaCodes | Where-Object {
            [string]::Equals($_.Code, $candidate, [System.StringComparison]::OrdinalIgnoreCase)
        } | Select-Object -First 1
        if ($null -ne $metaMatch) {
            return $metaMatch.FullName
        }
    }

    return $null
}

function Get-AegisAvailableLanguages {
    param(
        [string]$LangDir = $Script:AegisI18nLangDir
    )

    $results = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrWhiteSpace($LangDir)) {
        $LangDir = Join-Path (Get-AegisI18nInstallRoot) 'Lang'
    }
    if (-not (Test-Path -LiteralPath $LangDir -PathType Container)) {
        return @()
    }

    $files = @(Get-ChildItem -LiteralPath $LangDir -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name)
    foreach ($file in $files) {
        $pack = Read-AegisLanguageJsonFile -FilePath $file.FullName
        if ($null -eq $pack) { continue }

        $code = $file.BaseName
        $name = $code
        $nativeName = $code
        $author = ''

        if ($null -ne $pack.Meta) {
            if ($pack.Meta.PSObject.Properties['code'] -and -not [string]::IsNullOrWhiteSpace([string]$pack.Meta.code)) {
                $code = [string]$pack.Meta.code
            }
            if ($pack.Meta.PSObject.Properties['name'] -and -not [string]::IsNullOrWhiteSpace([string]$pack.Meta.name)) {
                $name = [string]$pack.Meta.name
            }
            if ($pack.Meta.PSObject.Properties['nativeName'] -and -not [string]::IsNullOrWhiteSpace([string]$pack.Meta.nativeName)) {
                $nativeName = [string]$pack.Meta.nativeName
            }
            if ($pack.Meta.PSObject.Properties['author'] -and -not [string]::IsNullOrWhiteSpace([string]$pack.Meta.author)) {
                $author = [string]$pack.Meta.author
            }
        }

        [void]$results.Add([pscustomobject]@{
            Code       = $code
            Name       = $name
            NativeName = $nativeName
            Author     = $author
            FilePath   = $file.FullName
            KeyCount   = $pack.Strings.Count
        })
    }

    return $results.ToArray()
}

function Initialize-AegisI18n {
    [CmdletBinding()]
    param(
        [string]$LangDir = '',
        [string]$PreferredLanguage = 'auto'
    )

    if ([string]::IsNullOrWhiteSpace($LangDir)) {
        if (-not [string]::IsNullOrWhiteSpace($Script:AegisI18nLangDir)) {
            $LangDir = $Script:AegisI18nLangDir
        } else {
            $LangDir = Join-Path (Get-AegisI18nInstallRoot) 'Lang'
        }
    }

    $Script:AegisI18nLangDir = $LangDir
    $Script:AegisI18nHostCulture = Get-AegisHostUICultureName

    $requested = if ([string]::IsNullOrWhiteSpace($PreferredLanguage)) { 'auto' } else { $PreferredLanguage.Trim() }
    $Script:AegisI18nRequestedLanguage = $requested
    $Script:UI_LANGUAGE = $requested

    $effectiveCulture = if ([string]::Equals($requested, 'auto', [System.StringComparison]::OrdinalIgnoreCase)) {
        $Script:AegisI18nHostCulture
    } else {
        $requested
    }

    # Cargar siempre el paquete base (es) como respaldo para claves faltantes.
    $basePath = Resolve-AegisLanguageFilePath -LangDir $LangDir -CultureCode $Script:AegisI18nBaseLanguage
    $basePack = if ($null -ne $basePath) { Read-AegisLanguageJsonFile -FilePath $basePath } else { $null }
    if ($null -ne $basePack) {
        $Script:AegisI18nFallbackStrings = $basePack.Strings
    } else {
        $Script:AegisI18nFallbackStrings = New-Object System.Collections.Hashtable ([System.StringComparer]::OrdinalIgnoreCase)
    }

    # Resolver y cargar el paquete activo segun el idioma del sistema o preferencia.
    $activePath = Resolve-AegisLanguageFilePath -LangDir $LangDir -CultureCode $effectiveCulture
    $activePack = if ($null -ne $activePath) { Read-AegisLanguageJsonFile -FilePath $activePath } else { $null }

    if ($null -ne $activePack) {
        $Script:AegisI18nStrings = $activePack.Strings
        $Script:AegisI18nActiveLanguage = $activePack.Code
        $Script:AegisI18nActiveMeta = $activePack.Meta
    } elseif ($null -ne $basePack) {
        $Script:AegisI18nStrings = $basePack.Strings
        $Script:AegisI18nActiveLanguage = $basePack.Code
        $Script:AegisI18nActiveMeta = $basePack.Meta
    } else {
        $Script:AegisI18nStrings = New-Object System.Collections.Hashtable ([System.StringComparer]::OrdinalIgnoreCase)
        $Script:AegisI18nActiveLanguage = $Script:AegisI18nBaseLanguage
        $Script:AegisI18nActiveMeta = $null
    }

    $Script:AegisI18nInitialized = $true

    if (Get-Command -Name Write-Log -ErrorAction SilentlyContinue) {
        Write-Log -LogLevel INFO -Message "I18N: Idioma activo '$($Script:AegisI18nActiveLanguage)' (Preferencia: '$($Script:AegisI18nRequestedLanguage)' | Sistema: '$($Script:AegisI18nHostCulture)' | Claves: $($Script:AegisI18nStrings.Count))."
    }

    return $Script:AegisI18nActiveLanguage
}

function Get-AegisString {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [string]$Key,

        [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
        [object[]]$FormatArgs
    )

    $template = $null
    if ($Script:AegisI18nUseBaseOnly -and $null -ne $Script:AegisI18nFallbackStrings -and $Script:AegisI18nFallbackStrings.ContainsKey($Key)) {
        $template = $Script:AegisI18nFallbackStrings[$Key]
    } elseif ($null -ne $Script:AegisI18nStrings -and $Script:AegisI18nStrings.ContainsKey($Key)) {
        $template = $Script:AegisI18nStrings[$Key]
    } elseif ($null -ne $Script:AegisI18nFallbackStrings -and $Script:AegisI18nFallbackStrings.ContainsKey($Key)) {
        $template = $Script:AegisI18nFallbackStrings[$Key]
    } else {
        $template = $Key
    }

    if ($null -ne $FormatArgs -and $FormatArgs.Count -gt 0) {
        $effectiveArgs = [object[]]$FormatArgs
        if ($effectiveArgs.Count -eq 1 -and $effectiveArgs[0] -is [System.Array]) {
            $effectiveArgs = [object[]]$effectiveArgs[0]
        }
        if ($effectiveArgs.Count -gt 0) {
            try {
                return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, [string]$template, $effectiveArgs)
            } catch {
                return [string]$template
            }
        }
    }

    return [string]$template
}

Set-Alias -Name T -Value Get-AegisString -Scope Script -Force

function Invoke-AegisWithBaseLanguage {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][scriptblock]$ScriptBlock)

    $previous = $Script:AegisI18nUseBaseOnly
    $Script:AegisI18nUseBaseOnly = $true
    try {
        return (& $ScriptBlock)
    } finally {
        $Script:AegisI18nUseBaseOnly = $previous
    }
}

function Test-AegisYesResponse {
    param(
        [AllowNull()]
        [string]$InputText
    )

    if ([string]::IsNullOrWhiteSpace($InputText)) { return $false }
    $clean = $InputText.Trim().ToUpperInvariant()

    $rawTokens = Get-AegisString 'common.yes_tokens'
    if ([string]::IsNullOrWhiteSpace($rawTokens) -or $rawTokens -eq 'common.yes_tokens') {
        $rawTokens = 'S,SI,SÍ,Y,YES'
    }

    $tokens = @($rawTokens -split ',' | ForEach-Object { $_.Trim().ToUpperInvariant() } | Where-Object { $_ -ne '' })
    return ($tokens -contains $clean)
}

function Test-AegisNoResponse {
    param(
        [AllowNull()]
        [string]$InputText
    )

    if ([string]::IsNullOrWhiteSpace($InputText)) { return $false }
    $clean = $InputText.Trim().ToUpperInvariant()

    $rawTokens = Get-AegisString 'common.no_tokens'
    if ([string]::IsNullOrWhiteSpace($rawTokens) -or $rawTokens -eq 'common.no_tokens') {
        $rawTokens = 'N,NO'
    }

    $tokens = @($rawTokens -split ',' | ForEach-Object { $_.Trim().ToUpperInvariant() } | Where-Object { $_ -ne '' })
    return ($tokens -contains $clean)
}

function Get-AegisLanguageDisplaySummary {
    $native = $Script:AegisI18nActiveLanguage
    if ($null -ne $Script:AegisI18nActiveMeta -and $Script:AegisI18nActiveMeta.PSObject.Properties['nativeName']) {
        $native = [string]$Script:AegisI18nActiveMeta.nativeName
    }

    if ([string]::Equals($Script:AegisI18nRequestedLanguage, 'auto', [System.StringComparison]::OrdinalIgnoreCase)) {
        return (Get-AegisString 'config.lang_auto_summary' $native $Script:AegisI18nHostCulture)
    }

    return "$native ($($Script:AegisI18nActiveLanguage))"
}

function Show-AegisLanguageSelector {
    $available = @(Get-AegisAvailableLanguages)

    Clear-Host
    if (Get-Command -Name Write-AegisMenuHeading -ErrorAction SilentlyContinue) {
        Write-AegisMenuHeading -Title (Get-AegisString 'config.lang_heading') -Parent (Get-AegisString 'config.lang_parent')
    } else {
        Write-Host "=======================================================" -ForegroundColor Cyan
        Write-Host (Get-AegisString 'config.lang_menu_title') -ForegroundColor Cyan
        Write-Host "=======================================================" -ForegroundColor Cyan
    }

    $langMenuDesc = Get-AegisString 'config.lang_menu_desc'
    $langCurrent  = Get-AegisString 'config.lang_current' (Get-AegisLanguageDisplaySummary)
    if (Get-Command -Name Write-AegisWrappedHost -ErrorAction SilentlyContinue) {
        Write-AegisWrappedHost -Text $langMenuDesc -Indent 2
        Write-Host ""
        Write-AegisWrappedHost -Text $langCurrent -ForegroundColor Yellow -Indent 2
    } else {
        Write-Host $langMenuDesc
        Write-Host ""
        Write-Host $langCurrent -ForegroundColor Yellow
    }
    Write-Host ""

    $langItems = @(
        @{ Value = 'auto'; Label = (Get-AegisString 'config.lang_opt_auto' $Script:AegisI18nHostCulture); Color = 'Cyan' }
    )
    for ($i = 0; $i -lt $available.Count; $i++) {
        $lang = $available[$i]
        $langItems += @{
            Value = $lang.Code
            Label = ("{0} ({1})" -f $lang.NativeName, $lang.Code)
            Color = 'White'
        }
    }
    $langItems += @{ Type = 'Blank' }

    if (Get-Command -Name Show-AegisConsoleMenu -ErrorAction SilentlyContinue) {
        $choice = [string](Show-AegisConsoleMenu -Items $langItems -AllowBack -BackValue 'V' -Panel)
    } else {
        for ($j = 0; $j -lt $langItems.Count; $j++) {
            if ($langItems[$j].Value) { Write-Host "  $($j + 1). $($langItems[$j].Label)" }
        }
        $rawPick = Read-Host (Get-AegisString 'config.lang_selector_prompt')
        $choice = if ($null -ne $rawPick) { $rawPick.Trim() } else { 'V' }
    }

    if ([string]::IsNullOrWhiteSpace($choice) -or $choice -eq 'V' -or $choice -eq 'B') {
        return $false
    }

    if ($choice -eq 'auto') {
        $Script:UI_LANGUAGE = 'auto'
        [void](Initialize-AegisI18n -PreferredLanguage 'auto')
        [void](Save-AegisLanguagePreference -LanguageCode 'auto')
        if (Get-Command -Name Write-Log -ErrorAction SilentlyContinue) {
            Write-Log -LogLevel ACTION -Message "CONFIG: UI_LANGUAGE cambiado a 'auto' (activo: '$($Script:AegisI18nActiveLanguage)')."
        }
        return $true
    }

    $selected = $available | Where-Object { [string]::Equals($_.Code, $choice, [System.StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
    if ($null -ne $selected) {
        $Script:UI_LANGUAGE = $selected.Code
        [void](Initialize-AegisI18n -PreferredLanguage $selected.Code)
        [void](Save-AegisLanguagePreference -LanguageCode $selected.Code)
        if (Get-Command -Name Write-Log -ErrorAction SilentlyContinue) {
            Write-Log -LogLevel ACTION -Message "CONFIG: UI_LANGUAGE cambiado a '$($selected.Code)'."
        }
        return $true
    }

    return $false
}

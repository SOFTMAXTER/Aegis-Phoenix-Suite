# =================================================================
#  Modulo-Inventario
#
#  CONTENIDO   : Show-InventoryMenu
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                 : registro de eventos en el log de la suite
#    - Invoke-AegisNativeProcess : ejecucion controlada de procesos nativos (wevtutil, dism, robocopy, etc.)
#    - Test-AegisCapability      : verifica disponibilidad de un comando/capacidad del sistema
#    - ConvertTo-AegisHtmlSafe   : escapa texto para insertarlo de forma segura en HTML
#    - Read-AegisSafeXml         : carga y valida contenido XML de forma segura
#
#  CARGA       : . "$PSScriptRoot\Modulo-Inventario.ps1"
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

function Get-DetailedWindowsVersion {
    try {
        # Intentamos obtener los datos del registro. Si falla, no detiene el script (SilentlyContinue)
        $winVerInfo = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -ErrorAction SilentlyContinue

        # Definimos valores por defecto por si el registro falla
        $baseProductName = "Windows (Desconocido)"
        $friendlyEdition = "Edicion Desconocida"
        $fullBuildString = "Build Desconocida"
        $osArch = "Arquitectura Desconocida"

        # Intentamos obtener arquitectura de forma rapida sin duplicar Get-ComputerInfo
        try {
            $osArch = (Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).OSArchitecture
        } catch {
            $osArch = if ([Environment]::Is64BitOperatingSystem) { '64-bit' } else { $env:PROCESSOR_ARCHITECTURE }
        }

        # Validacion de datos del registro
        if ($winVerInfo) {
            $buildNumber = 0
            if ($winVerInfo.CurrentBuildNumber) { 
                $buildNumber = [int]$winVerInfo.CurrentBuildNumber 
            }
            
            $ubrNumber = if ($winVerInfo.UBR) { $winVerInfo.UBR } else { "0" }
            $fullBuildString = "$buildNumber.$ubrNumber"
            
            # Logica de nombre base
            $baseProductName = "Windows 10"
            if ($buildNumber -ge 22000) { $baseProductName = "Windows 11" }

            # Logica de Edicion
            $editionId = if ($winVerInfo.EditionID) { $winVerInfo.EditionID } else { "Unknown" }
            
            $friendlyEdition = switch ($editionId) {
                "Core"                        { "Home" }
                "CoreSingleLanguage"          { "Home Single Language" }
                "Professional"                { "Pro" }
                "ProfessionalCountrySpecific" { "Pro Country Specific" }
                "ProfessionalSingleLanguage"  { "Pro Single Language" }
                "ProfessionalWorkstation"     { "Pro for Workstations" }
                "ProfessionalEducation"       { "Pro Education" }
                "Enterprise"                  { "Enterprise" }
                "EnterpriseS"                 { "Enterprise LTSC" }
                "IoTEnterprise"               { "IoT Enterprise" }
                "IoTEnterpriseS"              { "IoT Enterprise LTSC" }
                "IoTEnterpriseK"              { "IoT Enterprise K" }
                "Education"                   { "Education" }
                "ServerRdsh"                  { "Enterprise Multi-Session" }
                "CloudEdition"                { "Cloud" }
                default                       { $editionId }
            }
        }
        
        return "$baseProductName $friendlyEdition $osArch (Build: $fullBuildString)"
    }
    catch {
        # Fallback de emergencia en caso de error critico
        Write-Warning "No se pudo detectar la version detallada de Windows. Usando informacion basica."
        return "Windows Detectado (Error al leer version detallada)"
    }
}

# Un valor nulo significa que el controlador no proporcionó una medida.
function Format-AegisVideoMemory {
    param($Bytes)
    if ($null -eq $Bytes) { return 'No disponible' }
    if ($Bytes -eq 0) { return '0 MiB' }
    if ($Bytes -lt 1GB) { return ('{0:0.##} MiB' -f ($Bytes / 1MB)) }
    return ('{0:0.##} GiB' -f ($Bytes / 1GB))
}

function ConvertFrom-AegisDxDiagMemory {
    param([string]$Text)
    if ($Text -notmatch '^\s*(?<n>\d+(?:[.,\s]\d+)*)\s*(?<unit>Mi?B|Gi?B)\s*$') { return }
    $number = $Matches.n
    $unit = $Matches.unit
    # DxDiag normalmente escribe MiB enteros. Aceptar separadores de miles y
    # decimales locales sin convertir un texto vacío o ilegible en cero.
    if ($unit -like 'M*' -and $number -match '^\d{1,3}([.,\s])\d{3}(?:\1\d{3})*$') {
        $number = $number -replace '[.,\s]', ''
    } elseif ($number -match '^\d+([.,]\d+)?$') {
        $number = $number.Replace(',', '.')
    } else { return }
    $factor = if ($unit -like 'G*') { 1GB } else { 1MB }
    try { return [uint64]([decimal]::Parse($number, [cultureinfo]::InvariantCulture) * $factor) } catch { return }
}

function Get-AegisDxDiagMemory {
    $dxdiag = 'dxdiag.exe'
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
        $dxdiag = Join-Path $env:windir 'Sysnative\dxdiag.exe'
    }
    if (-not (Test-AegisCapability -Command $dxdiag)) { return }
    $path = Join-Path ([IO.Path]::GetTempPath()) ("AegisDxDiag_" + [guid]::NewGuid().ToString('N') + '.xml')
    try {
        $result = Invoke-AegisNativeProcess -FilePath $dxdiag -ArgumentList @('/whql:off','/x',$path) -TimeoutSeconds 90 -NoThrow
        if (-not $result.Succeeded -or -not (Test-Path -LiteralPath $path)) { return }
        $xml = Read-AegisSafeXml -Path $path -MaxCharacters 10485760
        # Incluye adaptadores de renderizado de portátiles sin monitor conectado.
        foreach ($device in $xml.SelectNodes('/DxDiag/*/*[CardName]')) {
            $bytes = ConvertFrom-AegisDxDiagMemory $device.DedicatedMemory
            $source = 'DxDiag (memoria dedicada)'
            if ($null -eq $bytes) {
                $display = ConvertFrom-AegisDxDiagMemory $device.DisplayMemory
                $shared = ConvertFrom-AegisDxDiagMemory $device.SharedMemory
                if ($null -eq $display -or $null -eq $shared -or $display -lt $shared) { continue }
                $bytes = $display - $shared
                $source = 'DxDiag (total menos compartida)'
            }
            [PSCustomObject]@{
                Name = ([string]$device.CardName).Trim()
                DeviceKey = ([string]$device.DeviceKey -replace '^Enum\\','').Trim()
                Bytes = $bytes
                Source = $source
            }
        }
    } catch {
        Write-Log -LogLevel WARN -Message "INVENTORY: DxDiag: $($_.Exception.Message)"
    } finally {
        Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    }
}

function Get-AegisNvidiaMemory {
    try {
        $tool = Get-Command nvidia-smi.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        $path = if ($tool) { $tool.Source } else { Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe' }
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return }
        $result = Invoke-AegisNativeProcess -FilePath $path -ArgumentList @('--query-gpu=name,memory.total','--format=csv,noheader,nounits') -TimeoutSeconds 30 -NoThrow
        if (-not $result.Succeeded) { return }
        foreach ($line in ($result.StdOut -split '\r?\n')) {
            if ($line -match '^(.+),\s*(\d+)\s*$') {
                $bytes = [uint64]$Matches[2] * 1MB
                if ($bytes -gt 0) { [PSCustomObject]@{ Name=$Matches[1].Trim(); Bytes=$bytes; Source='NVIDIA-SMI' } }
            }
        }
    } catch { Write-Log -LogLevel WARN -Message "INVENTORY: NVIDIA-SMI: $($_.Exception.Message)" }
}

function Get-AegisDriverVideoMemory {
    param([string]$InstanceId)
    if (-not $InstanceId) { return }
    try {
        # Enum apunta a la clave del controlador de esta instancia física.
        $driver = (Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Enum\$InstanceId" -Name Driver -ErrorAction Stop).Driver
        if ($driver -notmatch '^\{4d36e968-e325-11ce-bfc1-08002be10318\}\\\d{4}$') { return }
        $key = Get-Item -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$driver" -ErrorAction Stop
        $name = 'HardwareInformation.qwMemorySize'
        $value = $key.GetValue($name)
        if ($value -is [byte[]] -and $value.Length -eq 8) {
            $value = [BitConverter]::ToUInt64($value, 0)
        } elseif ($key.GetValueKind($name) -ne [Microsoft.Win32.RegistryValueKind]::QWord) { return }
        if ($value -gt 0 -and $value -ne [uint32]::MaxValue -and $value -lt [int64]::MaxValue) {
            [PSCustomObject]@{ Bytes=[uint64]$value; Source='Registro del adaptador (64 bits)' }
        }
    } catch { return }
}

function Get-AegisVideoInventory {
    try { $controllers = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop) }
    catch { $controllers = @(); Write-Log -LogLevel WARN -Message "INVENTORY: GPU: $($_.Exception.Message)" }

    $seen = @{}
    $adapters = @(foreach ($controller in $controllers) {
        $id = [string]$controller.PNPDeviceID
        $key = if ($id) { $id } else { $controller.DeviceID }
        if ($key -and $seen.ContainsKey($key)) { continue }
        if ($key) { $seen[$key] = $true }
        $controller
    })
    $nvidia = @()
    if ($adapters.Name -match 'NVIDIA') { $nvidia = @(Get-AegisNvidiaMemory) }
    $dxdiag = $null
    $rows = @(foreach ($adapter in $adapters) {
        $name = ([string]$adapter.Name).Trim()
        $id = [string]$adapter.PNPDeviceID
        $physical = $id -notmatch '^(ROOT|SWD|RDP|UMB)\\' -and $name -notmatch 'remote|virtual|mirror|indirect display'
        $reading = $null
        $uniqueName = $name -and @($adapters | Where-Object { ([string]$_.Name).Trim() -eq $name }).Count -eq 1
        if ($uniqueName) {
            $candidates = @($nvidia | Where-Object { $_.Name -eq $name })
            if ($candidates.Count -eq 1) { $reading = $candidates[0] }
        }
        if ($null -eq $reading) { $reading = Get-AegisDriverVideoMemory $id }
        if ($null -eq $reading) {
            if ($null -eq $dxdiag) { $dxdiag = @(Get-AegisDxDiagMemory) }
            $candidates = @($dxdiag | Where-Object { $id -and $_.DeviceKey -eq $id })
            if (-not $candidates.Count -and $uniqueName) {
                $candidates = @($dxdiag | Where-Object {
                    $_.Name -eq $name -and (-not $_.DeviceKey -or -not $id -or
                        $id.StartsWith(($_.DeviceKey + '\'), [StringComparison]::OrdinalIgnoreCase))
                })
            }
            # Un adaptador puede figurar varias veces (una por cada pantalla).
            if ($candidates.Count -and @($candidates.Bytes | Sort-Object -Unique).Count -eq 1) { $reading = $candidates[0] }
        }
        $bytes = $reading.Bytes
        $source = if ($reading) { $reading.Source } else { 'Sin lectura fiable' }
        $vramGB = $null
        if ($null -ne $bytes) { $vramGB = [math]::Round($bytes / 1GB, 2) }
        $vramDisplay = Format-AegisVideoMemory $bytes
        [PSCustomObject]@{
            Name              = $name
            DriverVersion     = $adapter.DriverVersion
            PNPDeviceID       = $id
            IsPhysicalAdapter = $physical
            VRAM_Bytes        = $bytes
            VRAM_GB           = $vramGB
            VRAM_Display      = $vramDisplay
            VRAM_Source       = $source
            VRAM_Reliable     = ($null -ne $bytes)
        }
    })
    $physicalRows = @($rows | Where-Object IsPhysicalAdapter)
    $known = @($physicalRows | Where-Object VRAM_Reliable)
    [uint64]$subtotal = 0
    foreach ($row in $known) { $subtotal += $row.VRAM_Bytes }
    $total = $null
    $display = 'No disponible'
    if ($known.Count -gt 0) {
        $display = Format-AegisVideoMemory $subtotal
        if ($known.Count -eq $physicalRows.Count) { $total = $subtotal }
        else { $display += " confirmados ($($known.Count) de $($physicalRows.Count) GPU físicas con lectura)" }
    }
    [PSCustomObject]@{ GPU=$rows; VRAMTotalBytes=$total; VRAMTotalDisplay=$display }
}

# IWSCProductList e IWscProduct exponen el estado y las firmas por separado
# (iwscapi.h). Los números de estas enumeraciones no son el productState de CIM.
function Get-AegisWscAntivirus {
    if (-not ('Aegis.Inventory.Wsc' -as [type])) {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace Aegis.Inventory {
    [ComImport, Guid("722A338C-6E8E-4E72-AC27-1417FB0C81C2"),
     InterfaceType(ComInterfaceType.InterfaceIsDual)]
    internal interface IProductList {
        void Initialize(uint provider);
        int GetCount();
        [return: MarshalAs(UnmanagedType.Interface)] IProduct GetItem(uint index);
    }
    [ComImport, Guid("8C38232E-3A45-4A27-92B0-1A16A975F669"),
     InterfaceType(ComInterfaceType.InterfaceIsDual)]
    internal interface IProduct {
        [return: MarshalAs(UnmanagedType.BStr)] string GetName();
        int GetState();
        int GetSignatures();
    }
    public class WscEntry {
        public string Name;
        public int State = -1;
        public int Signatures = -1;
    }
    public static class Wsc {
        public static List<WscEntry> Read() {
            var clsid = new Guid("17072F7B-9ABE-4A74-A261-1EB76B55107A");
            var list = (IProductList)Activator.CreateInstance(Type.GetTypeFromCLSID(clsid, true));
            try {
                list.Initialize(4); // WSC_SECURITY_PROVIDER_ANTIVIRUS
                var rows = new List<WscEntry>();
                int count = list.GetCount();
                for (uint i = 0; i < count; i++) {
                    var product = list.GetItem(i);
                    try {
                        var row = new WscEntry { Name = product.GetName() };
                        try { row.State = product.GetState(); } catch (COMException) { }
                        try { row.Signatures = product.GetSignatures(); } catch (COMException) { }
                        rows.Add(row);
                    } finally { Marshal.ReleaseComObject(product); }
                }
                return rows;
            } finally { Marshal.ReleaseComObject(list); }
        }
    }
}
'@
    }
    [Aegis.Inventory.Wsc]::Read()
}

function Get-AegisAntivirusInventory {
    $products = @()
    $notice = ''
    try {
        $products = @(foreach ($av in (Get-AegisWscAntivirus)) {
            $state = switch ($av.State) { 0 {'Activo'} 1 {'Desactivado'} 2 {'En pausa'} 3 {'Caducado'} default {'Sin verificar'} }
            $signatures = switch ($av.Signatures) { 0 {'Desactualizadas'} 1 {'Al día'} default {'Sin dato'} }
            [PSCustomObject]@{ DisplayName=$av.Name; Estado=$state; TiempoReal='Sin dato'; Firmas=$signatures; Fuente='Centro de seguridad de Windows' }
        })
    } catch {
        try {
            $registered = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop)
            $products = @(foreach ($av in $registered) {
                [PSCustomObject]@{ DisplayName=$av.displayName; Estado='Sin verificar'; TiempoReal='Sin dato'; Firmas='Sin dato'; Fuente='SecurityCenter2 (registro)' }
            })
        } catch {
            $notice = 'No se pudo consultar la lista de antivirus registrados en Windows.'
        }
    }
    if (-not $notice -and -not $products.Count) { $notice = 'El Centro de seguridad de Windows no informa antivirus registrados.' }

    # Defender también puede estar presente en modo pasivo junto a otro producto.
    $mp = try { Get-MpComputerStatus -ErrorAction Stop } catch { $null }
    if ($null -ne $mp) {
        $defenderNames = '^(?:(?:Windows|Microsoft) Defender(?: Antivirus)?|Antivirus (?:de )?(?:Windows|Microsoft) Defender)$'
        $defenderRows = @($products | Where-Object { $_.DisplayName -match $defenderNames })
        $defender = $defenderRows | Select-Object -First 1
        if ($defenderRows.Count -gt 1) {
            $products = @($products | Where-Object { $_.DisplayName -notmatch $defenderNames }) + @($defender)
        }
        if (-not $defender) {
            $defender = [PSCustomObject]@{ DisplayName='Microsoft Defender Antivirus'; Estado='Sin verificar'; TiempoReal='Sin dato'; Firmas='Sin dato'; Fuente='' }
            $products += $defender
        }
        if ($defender.Fuente) { $defender.Fuente += ' / ' }
        $defender.Fuente += 'Microsoft Defender'
        $mode = ([string]$mp.AMRunningMode).Trim()
        if ($mode -match 'passive|pasivo') { $defender.Estado = 'Modo pasivo' }
        elseif ($mode -match 'EDR') { $defender.Estado = $mode }
        elseif ($mp.AntivirusEnabled -eq $false) { $defender.Estado = 'Desactivado' }
        elseif ($mode -eq 'Normal' -or (-not $mode -and $mp.AntivirusEnabled -eq $true)) { $defender.Estado = 'Activo' }
        elseif ($mode) { $defender.Estado = $mode }
        if ($null -ne $mp.RealTimeProtectionEnabled) {
            $defender.TiempoReal = if ($mp.RealTimeProtectionEnabled) { 'Activada' } else { 'Desactivada' }
        }
        if ($null -ne $mp.DefenderSignaturesOutOfDate) {
            $defender.Firmas = if ($mp.DefenderSignaturesOutOfDate) { 'Desactualizadas' } else { 'Al día' }
        }
    }
    [PSCustomObject]@{ Products=@($products | Sort-Object DisplayName, Estado, TiempoReal, Firmas -Unique); Notice=$notice }
}

# --- FUNCIoN AUXILIAR 1: Recopilador de Datos Exhaustivo ---

function Get-AegisServiceDetails {
    param($ComputerInfo)
    $make = $ComputerInfo.CsManufacturer
    $model = $ComputerInfo.CsModel
    if (-not $make -or -not $model) {
        try {
            $system = Get-CimInstance Win32_ComputerSystem -Property Manufacturer,Model -ErrorAction Stop
            if (-not $make) { $make = $system.Manufacturer }
            if (-not $model) { $model = $system.Model }
        } catch { }
    }
    $serial = try { (Get-CimInstance Win32_BIOS -ErrorAction Stop).SerialNumber } catch { $null }
    $deviceNote = ''
    $issues = @()
    try {
        $devices = @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop)
        $versions = @{}
        if ($devices.Count) {
            try {
                foreach ($driver in (Get-CimInstance Win32_PnPSignedDriver -Property DeviceID,DriverVersion -ErrorAction Stop)) {
                    if ($driver.DeviceID) { $versions[$driver.DeviceID] = $driver.DriverVersion }
                }
            } catch { }
        }
        $issues = @(foreach ($dev in $devices) {
            if ($null -ne $dev.ConfigManagerErrorCode -and $dev.ConfigManagerErrorCode -ne 0) {
                $version = if ($dev.DeviceID) { $versions[$dev.DeviceID] }
                [pscustomobject]@{ Nombre=$dev.Name; Codigo=$dev.ConfigManagerErrorCode; Controlador=$version; Instancia=$dev.DeviceID }
            }
        })
        if (-not $issues.Count) { $deviceNote = 'Windows no informó dispositivos con error.' }
    } catch { $deviceNote = 'No se pudo consultar el estado de los dispositivos.' }

    $batteries = @()
    $batteryNote = ''
    try {
        $designs = @(Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -ErrorAction Stop)
        $capacities = @{}
        try {
            foreach ($bat in (Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop)) {
                if ($bat.InstanceName) { $capacities[$bat.InstanceName] = $bat.FullChargedCapacity }
            }
        } catch { }
        $batteries = @(foreach ($bat in $designs) {
            $full = if ($bat.InstanceName) { $capacities[$bat.InstanceName] }
            $design = $bat.DesignedCapacity
            if ($design -le 0 -or $design -eq [uint32]::MaxValue) { $design = $null }
            if ($full -le 0 -or $full -eq [uint32]::MaxValue) { $full = $null }
            $health = if ($design -and $full) { [math]::Round(100.0 * $full / $design, 1) }
            [pscustomobject]@{ Bateria=$bat.DeviceName; Diseno_mWh=$design; CargaCompleta_mWh=$full; Salud_pct=$health }
        })
        if (-not $batteries.Count) { $batteryNote = 'Windows no informó baterías.' }
    } catch { $batteryNote = 'Información de batería no disponible.' }
    [pscustomobject]@{
        Fabricante=$make; Modelo=$model; Serie=$serial
        Problemas=$issues; NotaDispositivos=$deviceNote; Baterias=$batteries; NotaBateria=$batteryNote
    }
}

# Las filas compartidas mantienen las mismas lecturas en los tres formatos.
function Get-AegisServiceRows {
    param($Data, [switch]$HideSerial)
    $detail = $Data.Service
    foreach ($field in @('Fabricante','Modelo','Serie')) {
        if ($HideSerial -and $field -eq 'Serie') { continue }
        $value = $detail.$field
        if (-not $value) { $value = 'Sin dato' }
        [pscustomobject]@{Grupo='Equipo'; Concepto=$field; Detalle=$value}
    }
    foreach ($issue in $detail.Problemas) {
        $version = if ($issue.Controlador) { $issue.Controlador } else { 'Sin dato' }
        [pscustomobject]@{Grupo='Dispositivos'; Concepto=$issue.Nombre; Detalle="Código $($issue.Codigo) · Controlador: $version"}
    }
    if ($detail.NotaDispositivos) { [pscustomobject]@{Grupo='Dispositivos';Concepto='Consulta';Detalle=$detail.NotaDispositivos} }
    foreach ($bat in $detail.Baterias) {
        $parts = foreach ($item in @(@('Diseño','Diseno_mWh','mWh'),@('Carga completa','CargaCompleta_mWh','mWh'),@('Salud estimada','Salud_pct','%'))) {
            $n = $bat.($item[1])
            if ($null -ne $n) { "$($item[0]): $n $($item[2])" } else { "$($item[0]): sin dato" }
        }
        [pscustomobject]@{Grupo='Batería';Concepto=$bat.Bateria;Detalle=($parts -join ' · ')}
    }
    if ($detail.NotaBateria) { [pscustomobject]@{Grupo='Batería';Concepto='Consulta';Detalle=$detail.NotaBateria} }
}

function ConvertTo-AegisServiceTable {
    param($Rows)
    $lines = foreach ($row in $Rows) {
        $cells = foreach ($cell in @($row.Grupo,$row.Concepto,$row.Detalle)) { '<td>' + (ConvertTo-AegisHtmlSafe $cell) + '</td>' }
        '<tr>' + ($cells -join '') + '</tr>'
    }
    '<table><thead><tr><th>Sección</th><th>Concepto</th><th>Resultado</th></tr></thead><tbody>' + ($lines -join '') + '</tbody></table>'
}

function New-AegisServicePage {
    param([string]$Title,[string]$Subtitle,$Rows)
    $safeTitle = ConvertTo-AegisHtmlSafe $Title
    $safeSubtitle = ConvertTo-AegisHtmlSafe $Subtitle
    $table = ConvertTo-AegisServiceTable $Rows
    @"
<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>$safeTitle</title><style>body{font:16px/1.5 system-ui,sans-serif;color:#193047;max-width:960px;margin:4vh auto;padding:0 1rem}header{border-bottom:4px solid #148093}h1{margin-bottom:0}table{width:100%;border-collapse:collapse;margin:1.5rem 0}th,td{text-align:left;vertical-align:top;padding:.6rem;border-bottom:1px solid #bdcdd5;overflow-wrap:anywhere}th{background:#e4f2f4}tr{break-inside:avoid}</style></head>
<body><header><p>Aegis Phoenix Suite</p><h1>$safeTitle</h1><p>$safeSubtitle</p></header>$table</body></html>
"@
}

function New-AegisClientPage {
    param($Data,$Reveal)
    $rows = @(
        Get-AegisServiceRows $Data -HideSerial:('Serie' -notin $Reveal)
        foreach ($key in @('WindowsVersion','Procesador','MemoriaTotalGB')) {
            $label = @{WindowsVersion='Windows';Procesador='Procesador';MemoriaTotalGB='RAM instalada (GiB)'}[$key]
            [pscustomobject]@{Grupo='Sistema';Concepto=$label;Detalle=$Data.System.$key}
        }
        foreach ($gpu in $Data.Hardware.GPU) { [pscustomobject]@{Grupo='Gráficos';Concepto=$gpu.Name;Detalle=$gpu.VRAM_Display} }
        foreach ($disk in $Data.PhysicalDisks) { [pscustomobject]@{Grupo='Almacenamiento';Concepto=$disk.FriendlyName;Detalle=$disk.HealthStatus} }
        foreach ($av in $Data.Security.Antivirus) { [pscustomobject]@{Grupo='Antivirus';Concepto=$av.DisplayName;Detalle=$av.Estado} }
        if ($Data.Security.AntivirusNotice) { [pscustomobject]@{Grupo='Antivirus';Concepto='Consulta';Detalle=$Data.Security.AntivirusNotice} }
        if ('Usuarios' -in $Reveal) { foreach ($u in $Data.LocalUsers) { [pscustomobject]@{Grupo='Usuarios';Concepto='Cuenta local';Detalle=$u.Name} } }
        if ('MAC' -in $Reveal) { foreach ($net in $Data.Network) { [pscustomobject]@{Grupo='Red';Concepto=$net.Name;Detalle=$net.MacAddress} } }
    )
    New-AegisServicePage 'Resumen del equipo para el cliente' $Data.ReportDate $rows
}

function New-AegisServiceSnapshot {
    param($Data)
    $machine = try { [string](Get-CimInstance Win32_ComputerSystemProduct -ErrorAction Stop).UUID } catch { '' }
    if ($machine -notmatch '^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$' -or $machine -match '^(?:[0-]+|[f-]+)$') {
        $machine = [string]$Data.System.Hostname
    }
    if (-not $machine) { throw 'No se pudo identificar el equipo para la comparación.' }
    $groups = [ordered]@{
        RAM=@("Total: $($Data.System.MemoriaTotalGB) GiB")
        Discos=@(); Controladores=@(); Aplicaciones=@(); Antivirus=@(); Dispositivos=@()
    }
    $unknown = @()
    if (-not ($Data.System.MemoriaTotalGB -as [double])) { $unknown += 'RAM' }
    foreach ($r in $Data.RAMDetails) { $groups.RAM += "$($r.DeviceLocator): $($r.Capacity / 1GB) GiB · $($r.PartNumber) · $($r.Speed) MHz" }
    $groups.Discos = @(foreach ($d in $Data.PhysicalDisks) {
        $capacity = if ($d.SizeBytes -gt 0) { "$([math]::Round($d.SizeBytes / 1GB, 1)) GiB" } else { 'Capacidad sin dato' }
        "$($d.FriendlyName) · $capacity · $($d.SerialNumber) · $($d.HealthStatus)"
    })
    if (-not $groups.Discos.Count) { $unknown += 'Discos' }
    try {
        $groups.Controladores = @(foreach ($d in (Get-CimInstance Win32_PnPSignedDriver -Property DeviceName,DeviceID,DriverVersion -ErrorAction Stop)) {
            "$($d.DeviceName) · $($d.DeviceID) · $($d.DriverVersion)"
        })
        if (-not $groups.Controladores.Count) { $unknown += 'Controladores' }
    } catch { $unknown += 'Controladores' }
    $groups.Aplicaciones = @(foreach ($app in $Data.Software) { "$($app.DisplayName) · $($app.Publisher) · $($app.DisplayVersion)" })
    if (-not $groups.Aplicaciones.Count) { $unknown += 'Aplicaciones' }
    $groups.Antivirus = @(foreach ($av in $Data.Security.Antivirus) { "$($av.DisplayName) · $($av.Estado) · Tiempo real: $($av.TiempoReal) · Firmas: $($av.Firmas)" })
    if ($Data.Security.AntivirusNotice -match 'No se pudo') { $unknown += 'Antivirus' }
    $groups.Dispositivos = @(foreach ($dev in $Data.Service.Problemas) { "$($dev.Nombre) · $($dev.Instancia) · Código $($dev.Codigo)" })
    if ($Data.Service.NotaDispositivos -match 'No se pudo') { $unknown += 'Dispositivos' }
    [pscustomobject]@{Version=1;Equipo=$machine;Fecha=$Data.ReportDate;Grupos=[pscustomobject]$groups;Incompletos=$unknown}
}

function Compare-AegisServiceSnapshot {
    param($Before,$After)
    if ($Before.Version -ne 1 -or -not $Before.Fecha -or $Before.Equipo -ne $After.Equipo) { throw 'La captura es incompatible o pertenece a otro equipo.' }
    foreach ($field in $After.Grupos.PSObject.Properties.Name) {
        if (-not $Before.Grupos.PSObject.Properties[$field]) { throw "La captura carece de la sección $field." }
        if ($field -in $Before.Incompletos -or $field -in $After.Incompletos) {
            [pscustomobject]@{Grupo=$field;Concepto='Sin comparación';Detalle='Faltan datos en alguna de las capturas.'}
            continue
        }
        $old = [string[]]@($Before.Grupos.$field)
        $new = [string[]]@($After.Grupos.$field)
        $diff = @(Compare-Object -ReferenceObject $old -DifferenceObject $new)
        if (-not $diff.Count) {
            [pscustomobject]@{Grupo=$field;Concepto='Sin cambios';Detalle='Coinciden las dos capturas.'}
        }
        foreach ($change in $diff) {
            $label = if ($change.SideIndicator -eq '<=') { 'Antes' } else { 'Después' }
            [pscustomobject]@{Grupo=$field;Concepto=$label;Detalle=$change.InputObject}
        }
    }
}

function Get-SystemInventoryData {
    Write-Host "`n[+] Recopilando informacion exhaustiva del sistema. Esto puede tardar un momento..." -ForegroundColor Yellow
    
    # -- Sistema y Rendimiento --
    $osInfo = try { Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop } catch {
        Write-Warning "No se pudo leer Win32_OperatingSystem: $($_.Exception.Message)"
        [PSCustomObject]@{ LastBootUpTime = Get-Date; TotalVisibleMemorySize = 0; FreePhysicalMemory = 0 }
    }
    $csInfo = try { Get-ComputerInfo -ErrorAction Stop } catch {
        Write-Warning "No se pudo leer Get-ComputerInfo: $($_.Exception.Message)"
        [PSCustomObject]@{
            CsName = $env:COMPUTERNAME
            CsProcessors = @([PSCustomObject]@{ Name = $env:PROCESSOR_IDENTIFIER })
            CsNumberOfLogicalProcessors = [int]$env:NUMBER_OF_PROCESSORS
        }
    }
    $uptime = (Get-Date) - $osInfo.LastBootUpTime
    $physicalCores = try { (Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Measure-Object -Property NumberOfCores -Sum).Sum } catch { "No disponible" }
    
    # --- NUEVO: Calculo de RAM Maxima Soportada ---
    $maxRamInfo = try { Get-CimInstance -ClassName Win32_PhysicalMemoryArray -ErrorAction Stop | Measure-Object -Property MaxCapacity -Sum } catch { $null }
    $maxRamGB = if ($maxRamInfo.Sum -gt 0) { 
        [math]::Round($maxRamInfo.Sum / 1024 / 1024, 0) # Convertir KB a GB
    } else { "Desconocido" }
    # ---------------------------------------------

    # Windows PowerShell 5.1 no acepta un bloque try/catch directamente como
    # valor de una clave dentro de un literal hash. Calculamos primero cada
    # valor tolerante a errores y despues construimos la tabla.
    $memoriaTotalGB = try {
        [math]::Round((Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB, 2)
    } catch {
        "No disponible"
    }

    $memoriaEnUsoPorc = if ($osInfo.TotalVisibleMemorySize -gt 0) {
        [math]::Round((($osInfo.TotalVisibleMemorySize - $osInfo.FreePhysicalMemory) / $osInfo.TotalVisibleMemorySize) * 100, 2)
    } else { "No disponible" }
    $systemData = @{
        WindowsVersion = Get-DetailedWindowsVersion
        Hostname = $csInfo.CsName
        Procesador = ($csInfo.CsProcessors | Select-Object -First 1).Name
        Nucleos = "$physicalCores fisicos. $($csInfo.CsNumberOfLogicalProcessors) logicos."
        MemoriaTotalGB = $memoriaTotalGB
        MemoriaMaxGB   = $maxRamGB  # <--- Agregado aqui
        MemoriaEnUsoPorc = $memoriaEnUsoPorc
        Uptime = "$($uptime.Days) dias, $($uptime.Hours) horas, $($uptime.Minutes) minutos"
    }

    $video = Get-AegisVideoInventory

    $placaBase = try {
        @(Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction Stop |
            Select-Object Manufacturer, Product, SerialNumber)
    } catch {
        @()
    }
    $biosInfo = try {
        $biosVersion = (Get-CimInstance -ClassName Win32_BIOS -ErrorAction Stop).SMBIOSBIOSVersion
        $firmwareType = 'Desconocido'
        if (-not [string]::IsNullOrWhiteSpace($env:firmware_type)) {
            $firmwareType = $env:firmware_type
        } else {
            $bcdRes = Invoke-AegisNativeProcess -FilePath 'bcdedit.exe' -ArgumentList @('/enum', '{current}') -TimeoutSeconds 15 -NoThrow
            if ($bcdRes.Succeeded -and $bcdRes.StdOut -match 'winload\.efi') {
                $firmwareType = 'UEFI'
            } elseif ($bcdRes.Succeeded -and $bcdRes.StdOut -match 'winload\.exe') {
                $firmwareType = 'Legacy'
            } elseif (Test-Path -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State') {
                $firmwareType = 'UEFI'
            } else {
                $firmwareType = 'Legacy'
            }
        }
        "Ver. $biosVersion Tipo de Arranque ($firmwareType)"
    } catch {
        "No disponible"
    }

    # -- Asignacion final al objeto de Hardware --
    $hardwareData = @{
        PlacaBase = $placaBase
        BIOS      = $biosInfo
        GPU       = $video.GPU
        VRAMTotalBytes   = $video.VRAMTotalBytes
        VRAMTotalDisplay = $video.VRAMTotalDisplay
    }

    # -- Estado de Seguridad --
    $avInventory = Get-AegisAntivirusInventory
    $firewallInfo = try {
        @(Get-NetFirewallProfile -ErrorAction Stop)
    } catch {
        @()
    }
    $bitLockerInfo = try {
        $sysDrive = if ([string]::IsNullOrWhiteSpace($env:SystemDrive)) { 'C:' } else { $env:SystemDrive }
        $vol = Get-BitLockerVolume -MountPoint $sysDrive -ErrorAction Stop
        if ($vol.ProtectionStatus -eq 'On') {
            "Activado (Proteccion: $($vol.ProtectionStatus))"
        } else {
            "Inactivo (Proteccion: $($vol.ProtectionStatus))"
        }
    } catch {
        "No Disponible"
    }

    $securityData = @{
        Antivirus = $avInventory.Products
        AntivirusNotice = $avInventory.Notice
        Firewall  = $firewallInfo
        BitLocker = $bitLockerInfo
    }    
    
    # -- Discos y Red --
    $diskData = try { @(Get-CimInstance -ClassName Win32_LogicalDisk -ErrorAction Stop | Where-Object { $_.DriveType -eq 3 } | ForEach-Object {
        $usoPorc = if ($_.Size -gt 0) { [math]::Round((($_.Size - $_.FreeSpace) / $_.Size) * 100, 2) } else { 0 }
        [PSCustomObject]@{
            Dispositivo = $_.DeviceID; Nombre = $_.VolumeName; Tipo = $_.FileSystem
            TamanoTotalGB = [math]::Round($_.Size / 1GB, 2); EspacioLibreGB = [math]::Round($_.FreeSpace / 1GB, 2)
            UsoPorc = $usoPorc
        }
    }) } catch { Write-Warning "No se pudieron leer discos logicos: $($_.Exception.Message)"; @() }
    $networkData = try { @(Get-NetAdapter -ErrorAction Stop | Select-Object Name, ifIndex, InterfaceDescription, Status, MacAddress, LinkSpeed) } catch { @() }

    # -- OS Config y Procesos --
    $hotfixes = try {
        @(Get-HotFix -ErrorAction Stop | Sort-Object -Property InstalledOn -Descending | Select-Object -First 15)
    } catch {
        @()
    }
    $topCPU = try {
        @(Get-Process -ErrorAction Stop | Sort-Object -Property CPU -Descending | Select-Object -First 5 Name, Id, CPU)
    } catch {
        @()
    }
    $topMemory = try {
        @(Get-Process -ErrorAction Stop |
            Sort-Object -Property WorkingSet -Descending |
            Select-Object -First 5 Name, Id, @{Name="Memoria_MB"; Expression={[math]::Round($_.WorkingSet / 1MB, 2)}})
    } catch {
        @()
    }

    $osConfigData = @{
        Hotfixes  = $hotfixes
        TopCPU    = $topCPU
        TopMemory = $topMemory
    }

    # -- Software --
    $uninstallPaths = @(
        'HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $classicSoftware = Get-ItemProperty $uninstallPaths -ErrorAction SilentlyContinue |
        Select-Object DisplayName, DisplayVersion, Publisher, @{
            Name = 'InstallDate'
            Expression = {
                if ($_.InstallDate -and $_.InstallDate -match '^\d{8}$') {
                    try { [datetime]::ParseExact($_.InstallDate, 'yyyyMMdd', $null).ToString('yyyy-MM-dd') }
                    catch { $_.InstallDate }
                } else { $_.InstallDate }
            }
        }, @{N='Source';E={'Registry'}} | Where-Object { $_.DisplayName }
    $appxSoftware = try {
        @(Get-AppxPackage -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{ DisplayName=$_.Name; DisplayVersion=$_.Version; Publisher=$_.Publisher; InstallDate=$null; Source='AppX' }
        })
    } catch { @() }
    $softwareData = @($classicSoftware) + @($appxSoftware) |
        Group-Object { "$($_.DisplayName)|$($_.DisplayVersion)|$($_.Publisher)" } |
        ForEach-Object { $_.Group | Select-Object -First 1 } | Sort-Object DisplayName

    # -- Salud Discos Fisicos --
    $physicalDiskData = try { @(Get-PhysicalDisk -ErrorAction Stop | ForEach-Object {
        $physicalDisk = $_
        $healthText = switch ($physicalDisk.HealthStatus) {
            'Healthy'   { 'Saludable' }
            'Warning'   { 'Advertencia' }
            'Unhealthy' { 'No saludable' }
            default     { [string]$physicalDisk.HealthStatus }
        }
        $reliability = try { Get-StorageReliabilityCounter -PhysicalDisk $physicalDisk -ErrorAction Stop } catch { $null }
        [PSCustomObject]@{
            FriendlyName=$physicalDisk.FriendlyName; MediaType=$physicalDisk.MediaType; SerialNumber=$physicalDisk.SerialNumber; SizeBytes=$physicalDisk.Size
            HealthStatus=$healthText; OperationalStatus=($physicalDisk.OperationalStatus -join ', ')
            Temperature=$(if ($reliability) { $reliability.Temperature } else { $null })
            Wear=$(if ($reliability) { $reliability.Wear } else { $null })
            PowerOnHours=$(if ($reliability) { $reliability.PowerOnHours } else { $null })
            ReadErrorsTotal=$(if ($reliability) { $reliability.ReadErrorsTotal } else { $null })
            WriteErrorsTotal=$(if ($reliability) { $reliability.WriteErrorsTotal } else { $null })
            HealthSource=$(if ($reliability) { 'Storage Reliability Counter' } else { 'Storage HealthStatus' })
        }
    }) } catch { Write-Warning "No se pudo leer la salud de discos fisicos: $($_.Exception.Message)"; @() }

    # -- Detalles RAM, Usuarios, Puertos --
    $ramDetails = try { @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop | Select-Object DeviceLocator, Manufacturer, PartNumber, SerialNumber, Capacity, Speed) } catch { @() }
    $localUsers = try { @(Get-LocalUser -ErrorAction Stop | Select-Object Name, Enabled, LastLogon) } catch { @() }
    $adminUsers = try {
        $adminGroup = Get-LocalGroup -SID ([System.Security.Principal.SecurityIdentifier]'S-1-5-32-544') -ErrorAction Stop
        @(Get-LocalGroupMember -Group $adminGroup.Name -ErrorAction Stop | Select-Object Name, PrincipalSource)
    } catch {
        Write-Warning "No se pudieron consultar los administradores locales: $($_.Exception.Message)"
        @()
    }
    $listeningPorts = try {
        $processesById = @{}
        Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | ForEach-Object { $processesById[[int]$_.ProcessId] = $_ }
        @(Get-NetTCPConnection -State Listen -ErrorAction Stop | ForEach-Object {
            $process = $processesById[[int]$_.OwningProcess]
            [PSCustomObject]@{
                LocalAddress=$_.LocalAddress; LocalPort=$_.LocalPort; OwningProcess=$_.OwningProcess
                ProcessName=$(if ($process) { $process.Name } else { 'No disponible' })
                ProcessPath=$(if ($process) { $process.ExecutablePath } else { $null })
                Scope=$(if ($_.LocalAddress -in @('127.0.0.1','::1')) { 'Solo equipo local' } else { 'Red' })
            }
        } | Sort-Object LocalPort)
    } catch { @() }
    $powerPlanResult = Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/getactivescheme') -TimeoutSeconds 30 -NoThrow
    $powerPlan = if ($powerPlanResult.Succeeded -and ($powerPlanResult.StdOut -match '\((.*?)\)')) {
        $matches[1]
    } elseif ($powerPlanResult.Succeeded) {
        $powerPlanResult.StdOut.Trim()
    } else {
        "No disponible"
    }

    $serviceDetails = Get-AegisServiceDetails $csInfo
    # -- Objeto final --
    return [PSCustomObject]@{
        Service = $serviceDetails
        System = $systemData; Hardware = $hardwareData; Security = $securityData; Disks = $diskData
        Network = $networkData; OSConfig = $osConfigData; Software = $softwareData
        PhysicalDisks = $physicalDiskData
        RAMDetails = $ramDetails
        LocalUsers = $localUsers
        AdminUsers = $adminUsers
        ListeningPorts = $listeningPorts
        PowerPlan = $powerPlan
        ReportDate = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    }
}

# --- FUNCIoN AUXILIAR 2: Constructor del HTML Profesional ---

function Build-FullInventoryHtmlReport {
    param ([Parameter(Mandatory=$true)] $InventoryData)

    $E = { param($Value) ConvertTo-AegisHtmlSafe -Value $Value }

    # --- Paleta de colores y CSS rediseñados ---
    $head = @"
<head>
    <meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Reporte de Inventario - Aegis Phoenix Suite</title>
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
            --success-color: #1e8449;
            --shadow: 0 5px 15px rgba(0,0,0,0.08);
        }
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; color: var(--main-text-color); background-color: var(--bg-color); max-width: 1400px; margin: auto; padding: 20px; }
        .header { background: linear-gradient(135deg, var(--secondary-color) 0%, var(--primary-color) 100%); color: var(--header-text-color); padding: 30px; border-radius: 8px; margin-bottom: 30px; box-shadow: var(--shadow); }
        h1, h2 { margin: 0; font-weight: 600; }
        h1 { font-size: 2.8em; display: flex; align-items: center; } h1 i { margin-right: 15px; } /* Titulo mas grande */
        h2 { color: var(--secondary-color); border-bottom: 2px solid var(--border-color); padding-bottom: 10px; margin: 0 0 20px 0; font-size: 1.8em; display: flex; align-items: center; } h2 i { margin-right: 10px; color: var(--primary-color); }
        .timestamp { font-size: 1em; opacity: 0.9; margin-top: 5px; }
        .section { background-color: var(--card-bg-color); border-radius: 8px; padding: 25px; margin-bottom: 25px; box-shadow: var(--shadow); }
        .grid-container { display: grid; grid-template-columns: repeat(auto-fit, minmax(350px, 1fr)); gap: 20px; }
        .info-label { font-weight: 600; color: var(--primary-color); }
        table { width: 100%; border-collapse: collapse; font-size: 0.9em; margin-top: 15px; }
        th { background-color: var(--secondary-color); color: var(--header-text-color); text-align: left; padding: 12px 15px; font-weight: 600; }
        td { padding: 10px 15px; border-bottom: 1px solid var(--border-color); }
        tr:nth-child(even) { background-color: #fdfdfd; } tr:hover { background-color: #f1f5f8; }
        .progress-container { width: 100px; height: 10px; background-color: var(--border-color); border-radius: 5px; overflow: hidden; display: inline-block; margin-left: 10px; }
        .progress-bar { height: 100%; }
        .search-box input { width: 98%; padding: 10px 15px; border: 1px solid var(--border-color); border-radius: 5px; margin-bottom: 15px; font-size: 1em; }
        .footer { text-align: center; margin-top: 40px; color: #6c757d; font-size: 0.8em; }
		/* --- Estilos para la Barra de Navegacion --- */
        .navbar {
            background-color: var(--secondary-color);
            overflow: visible; /* Permitimos que las sombras se vean */
            position: sticky;
            top: 0;
            width: 100%;
            z-index: 1000;
            border-radius: 0 0 8px 8px;
            box-shadow: 0 2px 5px rgba(0,0,0,0.2);
            display: flex;
            justify-content: center;
            flex-wrap: wrap;
            padding: 8px 5px; /* <-- Añadimos padding para espaciar los botones de la barra */
        }
        .navbar a {
            color: var(--header-text-color);
            background-color: var(--primary-color); /* <-- Color de fondo del boton (azul) */
            text-align: center;
            padding: 10px 15px; /* <-- Hacemos el padding un poco mas compacto */
            text-decoration: none;
            font-size: 0.9em;
            font-weight: 600; /* <-- Hacemos el texto mas grueso */
            border-radius: 5px; /* <-- ¡Esquinas redondeadas! */
            margin: 4px; /* <-- Espacio entre cada boton */
            box-shadow: 0 2px 4px rgba(0,0,0,0.2); /* <-- Sombra para dar profundidad */
            transition: all 0.2s ease-out; /* <-- Transicion suave para todo */
        }
        .navbar a:hover {
            background-color: #1f6391;
            color: #ffffff;
        }
    </style>
</head>
"@
  
    $body = "<body>"
	$body += @"
    <div class="navbar">
        <a href="#sistema">Sistema</a>
        <a href="#hardware">Hardware</a>
        <a href="#ram">RAM</a>
        <a href="#usuarios">Usuarios</a>
        <a href="#energia">Energia</a>
        <a href="#puertos">Puertos</a>
        <a href="#seguridad">Seguridad</a>
        <a href="#discos">Discos</a>
        <a href="#salud-discos">Salud Discos</a>
        <a href="#procesos">Procesos</a>
        <a href="#updates">Updates</a>
        <a href="#software">Software</a>
    </div>
"@
    $body += "<div class='header'><h1>Aegis Phoenix Suite - Reporte de Inventario</h1>"
    $body += "<p class='timestamp'>Generado el: $(& $E $InventoryData.ReportDate) para el equipo $(& $E $InventoryData.System.Hostname)</p></div>"

    # Funcion interna para generar barras de progreso de forma segura ante valores no numericos
    function Get-ProgressBarHtml($value) {
        [double]$num = 0
        if ($null -eq $value -or -not [double]::TryParse(([string]$value).Replace(',', '.'), [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$num)) {
            return ""
        }
        $clamped = [math]::Min(100, [math]::Max(0, $num))
        $color = if ($clamped -gt 90) { 'var(--danger-color)' } elseif ($clamped -gt 75) { 'var(--warning-color)' } else { 'var(--primary-color)' }
        $widthText = $clamped.ToString('0.##', [System.Globalization.CultureInfo]::InvariantCulture)
        return "<div class='progress-container'><div class='progress-bar' style='width: $($widthText)%; background-color: $($color);'></div></div>"
    }

    # -- Secciones --
    $serviceTable = ConvertTo-AegisServiceTable @(Get-AegisServiceRows $InventoryData)
    $body += "<section class='section'><h2>Ficha del equipo y diagnóstico</h2>$serviceTable</section>"

    $body += "<div class='section' id='sistema'><h2>Sistema Operativo y CPU</h2><div class='grid-container'>"
    $body += "<div><span class='info-label'>Sistema:</span> $(& $E $InventoryData.System.WindowsVersion)</div>"
    $body += "<div><span class='info-label'>Procesador:</span> $(& $E $InventoryData.System.Procesador)</div>"
    $body += "<div><span class='info-label'>Nucleos:</span> $(& $E $InventoryData.System.Nucleos)</div>"
    $body += "<div><span class='info-label'>Tiempo de Actividad:</span> $(& $E $InventoryData.System.Uptime)</div>"
    $ramUsageText = if ($InventoryData.System.MemoriaEnUsoPorc -is [ValueType]) { "$($InventoryData.System.MemoriaEnUsoPorc)% Usado" } else { "$($InventoryData.System.MemoriaEnUsoPorc)" }
    $body += "<div><span class='info-label'>Memoria RAM Instalada:</span> $(& $E $InventoryData.System.MemoriaTotalGB) GB ($(& $E $ramUsageText))" + (Get-ProgressBarHtml($InventoryData.System.MemoriaEnUsoPorc)) + "</div>"
	$body += "<div><span class='info-label'>Capacidad Maxima Soportada (segun BIOS):</span> <strong>$(& $E $InventoryData.System.MemoriaMaxGB) GB</strong></div>"
    $body += "</div></div>"

    $firstBoard = @($InventoryData.Hardware.PlacaBase) | Select-Object -First 1
    $boardText = if ($firstBoard) { ("$($firstBoard.Manufacturer) $($firstBoard.Product)").Trim() } else { "No disponible" }
    $body += "<div class='section' id='hardware'><h2>Hardware Detallado</h2><div class='grid-container'>"
    $body += "<div><span class='info-label'>Placa Base:</span> $(& $E $boardText)</div>"
    $body += "<div><span class='info-label'>BIOS:</span> $(& $E $InventoryData.Hardware.BIOS)</div>"
    $body += "<div><span class='info-label'>VRAM dedicada (suma de GPU físicas):</span> <strong>$(& $E $InventoryData.Hardware.VRAMTotalDisplay)</strong></div>"
    foreach ($gpu in $InventoryData.Hardware.GPU) {
        $gpuLabel = if ($gpu.IsPhysicalAdapter) { 'GPU' } else { 'GPU virtual (excluida de la suma)' }
        $body += "<div><span class='info-label'>${gpuLabel}:</span> $(& $E $gpu.Name) — VRAM dedicada: $(& $E $gpu.VRAM_Display) · $(& $E $gpu.VRAM_Source)</div>"
        $body += "<div><span class='info-label'>Driver de Video:</span> $(& $E $gpu.DriverVersion)</div>"
    }
    $body += "</div></div>"

    # --- MODULOS DE RAM ---
    $body += "<div class='section' id='ram'><h2>Modulos de Memoria RAM</h2><table id='ramTable'><thead><tr><th>Ranura (Slot)</th><th>Fabricante</th><th>No. de Parte</th><th>No. de Serie</th><th>Capacidad (GB)</th><th>Velocidad (MHz)</th></tr></thead><tbody>"
        foreach ($ram in $InventoryData.RAMDetails) {
    $body += "<tr><td>$(& $E $ram.DeviceLocator)</td><td>$(& $E $ram.Manufacturer)</td><td>$(& $E $ram.PartNumber)</td><td>$(& $E $ram.SerialNumber)</td><td>$([math]::Round($ram.Capacity / 1GB, 2))</td><td>$(& $E $ram.Speed)</td></tr>"
    }
    $body += "</tbody></table></div>"

    # --- CUENTAS DE USUARIO Y ADMINS ---
    $body += "<div class='section' id='usuarios'><h2>Cuentas de Usuario y Administradores</h2><div class='grid-container'>"
    $body += "<div><h3>Cuentas Locales</h3><div class='search-box'><input type='text' id='userSearch' onkeyup=`"searchTable('userSearch', 'userTable')`" placeholder='Buscar usuario...'></div><table id='userTable'><thead><tr><th>Nombre</th><th>Habilitado</th><th>Ultimo Inicio de Sesion</th></tr></thead><tbody>"
        foreach($user in $InventoryData.LocalUsers){ $body += "<tr><td>$(& $E $user.Name)</td><td>$(& $E $user.Enabled)</td><td>$(& $E $user.LastLogon)</td></tr>" }
    $body += "</tbody></table></div>"
    $body += "<div><h3>Miembros del Grupo de Administradores</h3><div class='search-box'><input type='text' id='adminSearch' onkeyup=`"searchTable('adminSearch', 'adminTable')`" placeholder='Buscar administrador...'></div><table id='adminTable'><thead><tr><th>Nombre</th><th>Origen</th></tr></thead><tbody>"
        foreach($admin in $InventoryData.AdminUsers){ $body += "<tr><td>$(& $E $admin.Name)</td><td>$(& $E $admin.PrincipalSource)</td></tr>" }
    $body += "</tbody></table></div></div></div>"

    # --- PLAN DE ENERGIA ---
    $body += "<div class='section' id='energia'><h2>Plan de Energia Activo</h2><p>$(& $E $InventoryData.PowerPlan)</p></div>"

    # --- PUERTOS ABIERTOS ---
    $body += "<div class='section' id='puertos'><h2>Puertos de Red Abiertos (Escuchando)</h2><div class='search-box'><input type='text' id='portSearch' onkeyup=`"searchTable('portSearch', 'portTable')`" placeholder='Buscar por puerto o proceso...'></div><table id='portTable'><thead><tr><th>Direccion Local</th><th>Puerto</th><th>Proceso</th><th>PID</th><th>Alcance</th></tr></thead><tbody>"
        foreach ($port in $InventoryData.ListeningPorts) {
    $body += "<tr><td>$(& $E $port.LocalAddress)</td><td>$(& $E $port.LocalPort)</td><td title='$(& $E $port.ProcessPath)'>$(& $E $port.ProcessName)</td><td>$(& $E $port.OwningProcess)</td><td>$(& $E $port.Scope)</td></tr>"
    }
    $body += "</tbody></table></div>"

    $body += "<div class='section' id='seguridad'><h2>Estado de Seguridad</h2>"
    $body += "<div><h3>Antivirus</h3>"
    if ($InventoryData.Security.AntivirusNotice) { $body += "<p>$(& $E $InventoryData.Security.AntivirusNotice)</p>" }
    if ($InventoryData.Security.Antivirus.Count) {
        $body += "<table><thead><tr><th>Producto</th><th>Estado</th><th>Protección en tiempo real</th><th>Firmas</th><th>Fuente</th></tr></thead><tbody>"
        foreach ($av in $InventoryData.Security.Antivirus) {
            $body += "<tr><td>$(& $E $av.DisplayName)</td><td>$(& $E $av.Estado)</td><td>$(& $E $av.TiempoReal)</td><td>$(& $E $av.Firmas)</td><td>$(& $E $av.Fuente)</td></tr>"
        }
        $body += "</tbody></table>"
    }
    $body += "</div><div class='grid-container'>"
    $firewallStatus = ($InventoryData.Security.Firewall | ForEach-Object { "$($_.Name): $(if($_.Enabled){'Activado'}else{'Desactivado'})" }) -join ' | '
    $body += "<div><span class='info-label'>Firewall:</span> $(& $E $firewallStatus)</div>"
    $body += "<div><span class='info-label'>Cifrado de Disco (BitLocker):</span> $(& $E $InventoryData.Security.BitLocker)</div>"
    $body += "</div></div>"

    $body += "<div class='section' id='discos'><h2>Discos</h2><div class='search-box'><input type='text' id='disksSearch' onkeyup=`"searchTable('disksSearch', 'disksTable')`" placeholder='Buscar en discos...'></div><table id='disksTable'><thead><tr><th>Dispositivo</th><th>Tipo</th><th>Tamano (GB)</th><th>Libre (GB)</th><th>Uso</th></tr></thead><tbody>"
        foreach ($disk in $InventoryData.Disks) { $body += "<tr><td>$(& $E $disk.Dispositivo) ($(& $E $disk.Nombre))</td><td>$(& $E $disk.Tipo)</td><td>$($disk.TamanoTotalGB)</td><td>$($disk.EspacioLibreGB)</td><td>$($disk.UsoPorc)%" + (Get-ProgressBarHtml($disk.UsoPorc)) + "</td></tr>" }
    $body += "</tbody></table></div>"
	
	# ---salud de discos fisicos ---
    $body += "<div class='section' id='salud-discos'><h2>Salud de almacenamiento</h2><div class='search-box'><input type='text' id='smartSearch' onkeyup=`"searchTable('smartSearch', 'smartTable')`" placeholder='Buscar por nombre o estado...'></div><table id='smartTable'><thead><tr><th>Nombre</th><th>Tipo</th><th>No. de Serie</th><th>Estado</th><th>Temperatura</th><th>Desgaste</th><th>Horas</th><th>Fuente</th></tr></thead><tbody>"
    foreach ($pdisk in $InventoryData.PhysicalDisks) {
        $healthColor = switch ($pdisk.HealthStatus) {
            'Saludable'   { 'var(--success-color)' }
            'Advertencia' { 'var(--warning-color)' }
            'No saludable' { 'var(--danger-color)' }
            default       { 'var(--main-text-color)' }
        }
        $temperature = if ($null -ne $pdisk.Temperature) { "$($pdisk.Temperature) C" } else { 'N/D' }
        $wear = if ($null -ne $pdisk.Wear) { "$($pdisk.Wear)%" } else { 'N/D' }
        $hours = if ($null -ne $pdisk.PowerOnHours) { $pdisk.PowerOnHours } else { 'N/D' }
        $body += "<tr><td>$(& $E $pdisk.FriendlyName)</td><td>$(& $E $pdisk.MediaType)</td><td>$(& $E $pdisk.SerialNumber)</td><td style='color: $healthColor;'><strong>$(& $E $pdisk.HealthStatus)</strong></td><td>$(& $E $temperature)</td><td>$(& $E $wear)</td><td>$(& $E $hours)</td><td>$(& $E $pdisk.HealthSource)</td></tr>"
    }
    $body += "</tbody></table></div>"
    
    $body += "<div class='section' id='procesos'><h2>Procesos de Mayor Consumo</h2><div class='grid-container'>"
    $body += "<div><h3>Top 5 por CPU</h3><table><thead><tr><th>Nombre</th><th>CPU</th></tr></thead><tbody>"
    foreach($p in $InventoryData.OSConfig.TopCPU){ $body += "<tr><td>$(& $E $p.Name)</td><td>$(& $E $p.CPU)</td></tr>" }
    $body += "</tbody></table></div>"
    $body += "<div><h3>Top 5 por Memoria</h3><table><thead><tr><th>Nombre</th><th>Memoria (MB)</th></tr></thead><tbody>"
    foreach($p in $InventoryData.OSConfig.TopMemory){ $body += "<tr><td>$(& $E $p.Name)</td><td>$(& $E $p.Memoria_MB)</td></tr>" }
    $body += "</tbody></table></div></div></div>"
    
    $body += "<div class='section' id='updates'><h2>Ultimas Actualizaciones Instaladas</h2><table><thead><tr><th>ID</th><th>Descripcion</th><th>Fecha</th></tr></thead><tbody>"
    foreach ($hotfix in $InventoryData.OSConfig.Hotfixes) {
        $installedOn = if ($hotfix.InstalledOn) { try { $hotfix.InstalledOn.ToString('yyyy-MM-dd') } catch { [string]$hotfix.InstalledOn } } else { 'No disponible' }
        $body += "<tr><td>$(& $E $hotfix.HotFixID)</td><td>$(& $E $hotfix.Description)</td><td>$(& $E $installedOn)</td></tr>"
    }
    $body += "</tbody></table></div>"

    # --- Instalacion al HTML ---
    $body += "<div class='section' id='software'><h2>Software Instalado ($($InventoryData.Software.Count))</h2>"
    $body += "<div class='search-box'><input type='text' id='softwareSearch' onkeyup='searchSoftware()' placeholder='Buscar software por nombre, version o editor...'></div>"
    $body += "<table id='softwareTable'><thead><tr><th>Nombre</th><th>Version</th><th>Editor</th><th>Fecha de Instalacion</th></tr></thead><tbody>"
    foreach ($app in $InventoryData.Software) {
        $body += "<tr><td>$(& $E $app.DisplayName)</td><td>$(& $E $app.DisplayVersion)</td><td>$(& $E $app.Publisher)</td><td>$(& $E $app.InstallDate)</td></tr>"
    }
    $body += "</tbody></table></div>"
    
    $body += @"
        <script>
            function searchTable(inputId, tableId) {
                const input = document.getElementById(inputId);
                const table = document.getElementById(tableId);
                if (!input || !table) return;
                const filter = input.value.toUpperCase();
                const tbody = table.getElementsByTagName('tbody')[0];
                if (!tbody) return;
                const rows = tbody.rows;
                for (let i = 0; i < rows.length; i++) {
                    const text = rows[i].textContent.toUpperCase();
                    rows[i].style.display = text.indexOf(filter) > -1 ? "" : "none";
                }
            }
            function searchSoftware() {
                searchTable('softwareSearch', 'softwareTable');
            }
        </script>
        <div class="footer"><p>Aegis Phoenix Suite by SOFTMAXTER</p></div>
    </body>
"@
    return "<!DOCTYPE html><html lang='es'>$($head)$($body)</html>"
}

# --- FUNCIoN PRINCIPAL DEL MENu ---

function Show-InventoryMenu {
    Clear-Host
    Write-AegisMenuHeading -Title 'Inventario del equipo' -Parent 'Diagnóstico e informes'
    $invItems = @(
        @{ Type='Header'; Text='  Formato del reporte'; Color='Cyan' }
        @{ Value='2'; Label='Página web (HTML)'; Hint='Reporte con tablas y búsqueda' }
        @{ Value='1'; Label='Texto (TXT)'; Hint='Informe detallado para leer o imprimir' }
        @{ Value='3'; Label='Hojas de cálculo (CSV)'; Hint='Tablas separadas para analizar los datos' }
        @{ Type='Header'; Text='  Servicio técnico'; Color='Cyan' }
        @{ Value='CLIENT'; Label='Resumen para el cliente (HTML)'; Hint='Crea un resumen imprimible y permite elegir los datos que se comparten.' }
        @{ Value='BEFORE'; Label='Guardar captura antes del servicio'; Hint='Guarda el inventario actual para compararlo al terminar el servicio.' }
        @{ Value='AFTER'; Label='Comparar después del servicio'; Hint='Compara el inventario actual con una captura guardada.' }
    )
    $formatChoice = [string](Show-AegisConsoleMenu -Items $invItems -AllowBack -Panel)

    if ($formatChoice -eq 'BACK' -or $formatChoice -notin @('1','2','3','CLIENT','BEFORE','AFTER')) {
        return
    }

    Write-Log -LogLevel INFO -Message "INVENTORY: Usuario selecciono generar reporte en formato '$formatChoice'."
    
    $parentDir = Split-Path -Parent $PSScriptRoot
    $reportDir = Join-Path -Path $parentDir -ChildPath "Reportes"
    if (-not (Test-Path $reportDir)) { New-Item -Path $reportDir -ItemType Directory -Force | Out-Null }
    
    $reveal = @()
    if ($formatChoice -eq 'CLIENT') {
        Clear-Host
        Write-AegisMenuHeading -Title 'Privacidad del resumen para el cliente' -Parent @('Diagnóstico e informes', 'Inventario del equipo')
        $policy = Show-AegisConsoleMenu -Items @(
            @{ Value='PRIVATE'; Label='Ocultar usuarios, MAC y números de serie'; Hint='Excluye los tres tipos de identificadores del resumen para el cliente.' }
            @{ Value='CUSTOM'; Label='Elegir qué datos incluir'; Hint='Decide por separado qué identificadores aparecerán en el resumen.' }
        ) -AllowBack -Panel
        if ($policy -eq 'BACK') { return }
        if ($policy -eq 'CUSTOM') {
            foreach ($field in @('Usuarios','MAC','Serie')) {
                Clear-Host
                Write-AegisMenuHeading -Title 'Datos del resumen para el cliente' -Parent @('Diagnóstico e informes', 'Inventario del equipo')
                $answer = Show-AegisConsoleMenu -Items @(
                    @{ Value='HIDE'; Label="Ocultar: $field"; Hint="Omite este dato del informe para el cliente." }
                    @{ Value='SHOW'; Label="Incluir: $field"; Hint="Muestra este dato en el informe para el cliente." }
                ) -AllowBack -Panel
                if ($answer -eq 'BACK') { return }
                if ($answer -eq 'SHOW') { $reveal += $field }
            }
        }
    }
    $snapshotDir = Join-Path $reportDir 'Capturas'
    if ($formatChoice -eq 'AFTER') {
        $files = @(Get-ChildItem -LiteralPath $snapshotDir -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
        if (-not $files.Count) {
            Write-Warning 'Primero guarda una captura antes del servicio.'
            Read-Host 'Presiona Enter para continuar' | Out-Null
            return
        }
        $options = @(foreach ($file in $files) { @{Value=$file.FullName;Label=$file.BaseName; Hint=('Última modificación: {0:dd/MM/yyyy HH:mm}' -f $file.LastWriteTime)} })
        Clear-Host
        Write-AegisMenuHeading -Title 'Elegir la captura inicial' -Parent @('Diagnóstico e informes', 'Inventario del equipo')
        $selected = Show-AegisConsoleMenu -Items $options -Panel -AllowBack
        if ($selected -eq 'BACK') { return }
    }

    $inventoryData = Get-SystemInventoryData
    
    $title = "Reporte de Inventario - Aegis Phoenix Suite - $($inventoryData.ReportDate)"
    $reportBaseName = "Reporte_Inventario_$($inventoryData.System.Hostname)_$(Get-Date -Format 'yyyy-MM-dd_HH-mm-ss-fff')"

    switch ($formatChoice) {
        'CLIENT' {
            $reportPath = Join-Path $reportDir ("Resumen_cliente_" + (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '.html')
            New-AegisClientPage $inventoryData $reveal | Set-Content -LiteralPath $reportPath -Encoding UTF8
        }
        'BEFORE' {
            try {
                $snapshot = New-AegisServiceSnapshot $inventoryData
                $path = Join-Path $snapshotDir "$reportBaseName.json"
                Write-AegisJsonAtomic -InputObject $snapshot -Path $path
                Write-Host "Captura inicial guardada en $path" -ForegroundColor Green
            } catch { Write-Warning $_.Exception.Message }
            Read-Host 'Presiona Enter para continuar' | Out-Null
            return
        }
        'AFTER' {
            try {
                $before = Get-Content -LiteralPath $selected -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
                $after = New-AegisServiceSnapshot $inventoryData
                $rows = @(Compare-AegisServiceSnapshot $before $after)
                $reportPath = Join-Path $reportDir "${reportBaseName}_Comparacion.html"
                New-AegisServicePage 'Comparación del servicio' "Antes: $($before.Fecha) · Después: $($after.Fecha)" $rows |
                    Set-Content -LiteralPath $reportPath -Encoding UTF8 -ErrorAction Stop
            } catch {
                Write-Warning $_.Exception.Message
                Read-Host 'Presiona Enter para continuar' | Out-Null
                return
            }
        }
       '1' { # TXT
            $reportPath = Join-Path -Path $reportDir -ChildPath "$($reportBaseName).txt"
            $reportContent = @()
            
            $reportContent += "Reporte de Inventario - Aegis Phoenix Suite - $($inventoryData.ReportDate)"
            $reportContent += "================================================="
            
            $reportContent += "=== FICHA DEL EQUIPO Y DIAGNÓSTICO ==="
            foreach ($row in (Get-AegisServiceRows $inventoryData)) { $reportContent += "$($row.Grupo) | $($row.Concepto): $($row.Detalle)" }

            # --- SECCION: SISTEMA Y CPU ---
            $reportContent += ""
            $reportContent += "=== SISTEMA OPERATIVO Y CPU ==="
            $reportContent += ""
            $reportContent += "WindowsVersion   : $($inventoryData.System.WindowsVersion)"
            $reportContent += "Hostname         : $($inventoryData.System.Hostname)"
            $reportContent += "Procesador       : $($inventoryData.System.Procesador)"
            $reportContent += "Nucleos          : $($inventoryData.System.Nucleos)"
            $reportContent += "MemoriaTotalGB   : $($inventoryData.System.MemoriaTotalGB)"
            $reportContent += "MemoriaMaxGB     : $($inventoryData.System.MemoriaMaxGB)"
            $reportContent += "MemoriaEnUsoPorc : $($inventoryData.System.MemoriaEnUsoPorc)"
            $reportContent += "Uptime           : $($inventoryData.System.Uptime)"
            
            # --- SECCION: HARDWARE ---
            $reportContent += ""
            $reportContent += "=== HARDWARE DETALLADO ==="
            $reportContent += ""
            $firstBoardTxt = @($inventoryData.Hardware.PlacaBase) | Select-Object -First 1
            $boardTxt = if ($firstBoardTxt) { ("$($firstBoardTxt.Manufacturer) $($firstBoardTxt.Product)").Trim() } else { "No disponible" }
            $reportContent += "Placa Base       : $boardTxt"
            $reportContent += "BIOS             : $($inventoryData.Hardware.BIOS)"
            $reportContent += "VRAM dedicada (suma de GPU físicas): $($inventoryData.Hardware.VRAMTotalDisplay)"
            foreach ($gpu in $inventoryData.Hardware.GPU) {
                $gpuLabel = if ($gpu.IsPhysicalAdapter) { 'GPU' } else { 'GPU virtual (excluida de la suma)' }
                $reportContent += "${gpuLabel}: $($gpu.Name) — VRAM dedicada: $($gpu.VRAM_Display) · $($gpu.VRAM_Source)"
                $reportContent += "Driver de Video  : $($gpu.DriverVersion)"
            }

            $reportContent += ""
            $reportContent += "=== MODULOS DE MEMORIA RAM ==="
            $ramTable = $inventoryData.RAMDetails | ForEach-Object {
            [PSCustomObject]@{
                Ranura = $_.DeviceLocator
                Fabricante = $_.Manufacturer
                'No. de Parte' = $_.PartNumber
                'No. de Serie' = $_.SerialNumber
                'Capacidad (GB)' = [math]::Round($_.Capacity / 1GB, 2)
                'Velocidad (MHz)' = $_.Speed
                }
            }
            $reportContent += ($ramTable | Format-Table -Wrap | Out-String).TrimEnd()

            $reportContent += ""
            $reportContent += "=== CUENTAS DE USUARIO LOCALES ==="
            $reportContent += ($inventoryData.LocalUsers | Format-Table -Wrap | Out-String).TrimEnd()

            $reportContent += ""
            $reportContent += "=== MIEMBROS DEL GRUPO DE ADMINISTRADORES ==="
            $reportContent += ($inventoryData.AdminUsers | Format-Table -Wrap | Out-String).TrimEnd()

            $reportContent += ""
            $reportContent += "=== PLAN DE ENERGIA ACTIVO ==="
            $reportContent += ""
            $reportContent += $inventoryData.PowerPlan

            $reportContent += ""
            $reportContent += "=== PUERTOS DE RED ABIERTOS (ESCUCHANDO) ==="
            $reportContent += ($inventoryData.ListeningPorts | Format-Table -Wrap | Out-String).TrimEnd()

            # --- SECCION: SEGURIDAD
            $reportContent += ""
            $reportContent += "=== ESTADO DE SEGURIDAD ==="
            $reportContent += ""
            $reportContent += "Antivirus"
            if ($inventoryData.Security.AntivirusNotice) { $reportContent += $inventoryData.Security.AntivirusNotice }
            foreach ($av in $inventoryData.Security.Antivirus) {
                $reportContent += "  $($av.DisplayName) — $($av.Estado)"
                $reportContent += "    Protección en tiempo real: $($av.TiempoReal) | Firmas: $($av.Firmas) | Fuente: $($av.Fuente)"
            }
            $reportContent += "Firewall  : $(($inventoryData.Security.Firewall | ForEach-Object { "$($_.Name): $(if($_.Enabled){'Activado'}else{'Desactivado'})" }) -join ' | ')"
            $reportContent += "BitLocker : $($inventoryData.Security.BitLocker)"

            # --- SECCION: DISCOS
            $reportContent += ""
            $reportContent += "=== DISCOS ==="
            $reportContent += ($inventoryData.Disks | Format-Table | Out-String).TrimEnd()
            
            # --- SECCION: SALUD DISCOS
            $reportContent += ""
            $reportContent += "=== DIAGNOSTICO DE SALUD DE DISCOS (S.M.A.R.T.) ==="
            $reportContent += ($inventoryData.PhysicalDisks | Format-Table | Out-String).TrimEnd()

            # --- SECCION: RED
            $reportContent += ""
            $reportContent += "=== RED ==="
            $reportContent += ($inventoryData.Network | Format-Table -Wrap | Out-String).TrimEnd()

            # --- SECCIONES: PROCESOS
            $reportContent += ""
            $reportContent += "=== PROCESOS DE MAYOR CONSUMO (CPU) ==="
            $reportContent += ($inventoryData.OSConfig.TopCPU | Format-Table | Out-String).TrimEnd()
            $reportContent += ""
            $reportContent += "=== PROCESOS DE MAYOR CONSUMO (MEMORIA) ==="
            $reportContent += ($inventoryData.OSConfig.TopMemory | Format-Table | Out-String).TrimEnd()

            # --- SECCION: ACTUALIZACIONES
            $reportContent += ""
            $reportContent += "=== ULTIMAS ACTUALIZACIONES INSTALADAS ==="
            $reportContent += ($inventoryData.OSConfig.Hotfixes | Format-Table -Wrap | Out-String).TrimEnd()

            # --- SECCION: SOFTWARE
            $reportContent += ""
            $reportContent += "=== SOFTWARE INSTALADO ($($inventoryData.Software.Count)) ==="
            foreach ($app in $inventoryData.Software) {
                $reportContent += "-------------------------------------------------"
                $reportContent += "Nombre    : $($app.DisplayName)"
                $reportContent += "Version   : $($app.DisplayVersion)"
                $reportContent += "Editor    : $($app.Publisher)"
                $reportContent += "Instalado : $($app.InstallDate)"
            }
            $reportContent | Out-File -LiteralPath $reportPath -Encoding UTF8            
        }
        '2' { # HTML
            $reportPath = Join-Path -Path $reportDir -ChildPath "$($reportBaseName).html"
            $htmlContent = Build-FullInventoryHtmlReport -InventoryData $inventoryData
            Set-Content -LiteralPath $reportPath -Value $htmlContent -Encoding UTF8
        }
        '3' { # CSV
            Write-Host "Generando multiples archivos CSV..." -ForegroundColor Yellow
            $utf8Bom = [byte[]](0xEF, 0xBB, 0xBF)

            $csvEncoding = New-Object System.Text.UTF8Encoding($true)
            $serviceCsv = @((Get-AegisServiceRows $inventoryData) | ConvertTo-Csv -NoTypeInformation)
            [IO.File]::WriteAllLines((Join-Path $reportDir "${reportBaseName}_Ficha.csv"), [string[]]$serviceCsv, $csvEncoding)
            $gpuCsv = @(foreach ($gpu in $inventoryData.Hardware.GPU) {
                [PSCustomObject]@{ GPU=$gpu.Name; Instancia=$gpu.PNPDeviceID; GPUFisica=$gpu.IsPhysicalAdapter
                    VRAMDedicadaBytes=$gpu.VRAM_Bytes; VRAMDedicada=$gpu.VRAM_Display; Fuente=$gpu.VRAM_Source
                    SumaGPUFisicas=$inventoryData.Hardware.VRAMTotalDisplay }
            })
            if (-not $gpuCsv.Count) {
                $serviceCsv = @((Get-AegisServiceRows $inventoryData) | ConvertTo-Csv -NoTypeInformation)
            [IO.File]::WriteAllLines((Join-Path $reportDir "${reportBaseName}_Ficha.csv"), [string[]]$serviceCsv, $csvEncoding)
            $gpuCsv = @([PSCustomObject]@{ GPU='Sin datos'; Instancia=''; GPUFisica=$null; VRAMDedicadaBytes=$null
                    VRAMDedicada='No disponible'; Fuente=''; SumaGPUFisicas=$inventoryData.Hardware.VRAMTotalDisplay })
            }
            $avCsv = @($inventoryData.Security.Antivirus)
            if (-not $avCsv.Count) {
                $avCsv = @([PSCustomObject]@{ DisplayName=''; Estado='Sin verificar'; TiempoReal=''; Firmas=''; Fuente='' })
            }
            $gpuLines = @($gpuCsv | ConvertTo-Csv -NoTypeInformation)
            $avLines = @($avCsv | Select-Object @{N='Producto';E={$_.DisplayName}}, Estado, TiempoReal, Firmas, Fuente, @{
                N='Observación';E={$inventoryData.Security.AntivirusNotice}
            } | ConvertTo-Csv -NoTypeInformation)
            [IO.File]::WriteAllLines((Join-Path $reportDir "${reportBaseName}_GPU.csv"), [string[]]$gpuLines, $csvEncoding)
            [IO.File]::WriteAllLines((Join-Path $reportDir "${reportBaseName}_Antivirus.csv"), [string[]]$avLines, $csvEncoding)

            # Exportar Software
            $csvContent = $inventoryData.Software |
                Select-Object DisplayName, DisplayVersion, Publisher, InstallDate |
                ConvertTo-Csv -NoTypeInformation | Out-String
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($csvContent)
            $allBytes = $utf8Bom + $bytes
            [System.IO.File]::WriteAllBytes((Join-Path $reportDir "$($reportBaseName)_Software.csv"), $allBytes)

            # Exportar Red
            $csvContent = $inventoryData.Network |
                Select-Object Name, InterfaceDescription, Status, MacAddress, LinkSpeed |
                ConvertTo-Csv -NoTypeInformation | Out-String
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($csvContent)
            $allBytes = $utf8Bom + $bytes
            [System.IO.File]::WriteAllBytes((Join-Path $reportDir "$($reportBaseName)_Red.csv"), $allBytes)

            # Exportar Discos
            $csvContent = $inventoryData.Disks |
                ConvertTo-Csv -NoTypeInformation | Out-String
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($csvContent)
            $allBytes = $utf8Bom + $bytes
            [System.IO.File]::WriteAllBytes((Join-Path $reportDir "$($reportBaseName)_Discos.csv"), $allBytes)

            # Exportar Hotfixes (tolerante a InstalledOn nulo o texto)
            $csvContent = $inventoryData.OSConfig.Hotfixes |
                Select-Object Description, HotFixID, InstalledBy, @{
                    N='InstalledOn'
                    E={
                        if ($_.InstalledOn) {
                            try { $_.InstalledOn.ToString('yyyy-MM-dd') } catch { [string]$_.InstalledOn }
                        } else { '' }
                    }
                } |
                ConvertTo-Csv -NoTypeInformation | Out-String
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($csvContent)
            $allBytes = $utf8Bom + $bytes
            [System.IO.File]::WriteAllBytes((Join-Path $reportDir "$($reportBaseName)_Hotfixes.csv"), $allBytes)
            $reportPath = $reportDir
        }
    }

    Write-Host "`n[OK] Reporte(s) generado(s) exitosamente en: '$reportPath'" -ForegroundColor Green
    if ($formatChoice -ne '3') { 
        Start-Process -FilePath $reportPath
    } else {
        Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$reportDir`""
    }
    Read-Host "`nPresiona Enter para volver..."
}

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
        $baseProductName = Get-AegisString 'inventory.win_unknown'
        $friendlyEdition = Get-AegisString 'inventory.edition_unknown'
        $fullBuildString = Get-AegisString 'inventory.build_unknown'
        $osArch = Get-AegisString 'inventory.arch_unknown'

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
        
        return (Get-AegisString 'inventory.win_version_fmt' $baseProductName $friendlyEdition $osArch $fullBuildString)
    }
    catch {
        # Fallback de emergencia en caso de error critico
        Write-Warning (Get-AegisString 'inventory.warn_win_version')
        return (Get-AegisString 'inventory.win_version_fallback')
    }
}

# Un valor nulo significa que el controlador no proporcionó una medida.
function Format-AegisVideoMemory {
    param($Bytes)
    if ($null -eq $Bytes) { return (Get-AegisString 'inventory.not_available') }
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
            $source = Get-AegisString 'inventory.vram_src_dxdiag_ded'
            if ($null -eq $bytes) {
                $display = ConvertFrom-AegisDxDiagMemory $device.DisplayMemory
                $shared = ConvertFrom-AegisDxDiagMemory $device.SharedMemory
                if ($null -eq $display -or $null -eq $shared -or $display -lt $shared) { continue }
                $bytes = $display - $shared
                $source = Get-AegisString 'inventory.vram_src_dxdiag_calc'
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
            [PSCustomObject]@{ Bytes=[uint64]$value; Source=(Get-AegisString 'inventory.vram_src_registry') }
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
        $source = if ($reading) { $reading.Source } else { Get-AegisString 'inventory.vram_src_unreliable' }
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
    $display = Get-AegisString 'inventory.not_available'
    if ($known.Count -gt 0) {
        $display = Format-AegisVideoMemory $subtotal
        if ($known.Count -eq $physicalRows.Count) { $total = $subtotal }
        else { $display += (Get-AegisString 'inventory.vram_partial_suffix' $known.Count $physicalRows.Count) }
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
    $queryFailed = $false
    $noDataTxt = Get-AegisString 'inventory.no_data'
    $unverifiedTxt = Get-AegisString 'inventory.av_state_unverified'
    try {
        $products = @(foreach ($av in (Get-AegisWscAntivirus)) {
            $state = switch ($av.State) {
                0 { Get-AegisString 'inventory.av_state_active' }
                1 { Get-AegisString 'inventory.av_state_disabled' }
                2 { Get-AegisString 'inventory.av_state_paused' }
                3 { Get-AegisString 'inventory.av_state_expired' }
                default { $unverifiedTxt }
            }
            $signatures = switch ($av.Signatures) {
                0 { Get-AegisString 'inventory.av_sig_outdated' }
                1 { Get-AegisString 'inventory.av_sig_uptodate' }
                default { $noDataTxt }
            }
            [PSCustomObject]@{ DisplayName=$av.Name; Estado=$state; TiempoReal=$noDataTxt; Firmas=$signatures; Fuente=(Get-AegisString 'inventory.av_src_wsc') }
        })
    } catch {
        try {
            $registered = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop)
            $products = @(foreach ($av in $registered) {
                [PSCustomObject]@{ DisplayName=$av.displayName; Estado=$unverifiedTxt; TiempoReal=$noDataTxt; Firmas=$noDataTxt; Fuente=(Get-AegisString 'inventory.av_src_sc2') }
            })
        } catch {
            $queryFailed = $true
            $notice = Get-AegisString 'inventory.av_notice_query_err'
        }
    }
    if (-not $notice -and -not $products.Count) { $notice = Get-AegisString 'inventory.av_notice_none' }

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
            $defender = [PSCustomObject]@{ DisplayName='Microsoft Defender Antivirus'; Estado=$unverifiedTxt; TiempoReal=$noDataTxt; Firmas=$noDataTxt; Fuente='' }
            $products += $defender
        }
        if ($defender.Fuente) { $defender.Fuente += ' / ' }
        $defender.Fuente += 'Microsoft Defender'
        $mode = ([string]$mp.AMRunningMode).Trim()
        if ($mode -match 'passive|pasivo') { $defender.Estado = Get-AegisString 'inventory.av_state_passive' }
        elseif ($mode -match 'EDR') { $defender.Estado = $mode }
        elseif ($mp.AntivirusEnabled -eq $false) { $defender.Estado = Get-AegisString 'inventory.av_state_disabled' }
        elseif ($mode -eq 'Normal' -or (-not $mode -and $mp.AntivirusEnabled -eq $true)) { $defender.Estado = Get-AegisString 'inventory.av_state_active' }
        elseif ($mode) { $defender.Estado = $mode }
        if ($null -ne $mp.RealTimeProtectionEnabled) {
            $defender.TiempoReal = if ($mp.RealTimeProtectionEnabled) { Get-AegisString 'inventory.av_rt_enabled' } else { Get-AegisString 'inventory.av_rt_disabled' }
        }
        if ($null -ne $mp.DefenderSignaturesOutOfDate) {
            $defender.Firmas = if ($mp.DefenderSignaturesOutOfDate) { Get-AegisString 'inventory.av_sig_outdated' } else { Get-AegisString 'inventory.av_sig_uptodate' }
        }
    }
    [PSCustomObject]@{ Products=@($products | Sort-Object DisplayName, Estado, TiempoReal, Firmas -Unique); Notice=$notice; QueryFailed=$queryFailed }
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
    $devicesQueryFailed = $false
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
        if (-not $issues.Count) { $deviceNote = Get-AegisString 'inventory.dev_note_none' }
    } catch { $devicesQueryFailed = $true; $deviceNote = Get-AegisString 'inventory.dev_note_error' }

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
        if (-not $batteries.Count) { $batteryNote = Get-AegisString 'inventory.bat_note_none' }
    } catch { $batteryNote = Get-AegisString 'inventory.bat_note_unavail' }
    [pscustomobject]@{
        Fabricante=$make; Modelo=$model; Serie=$serial
        Problemas=$issues; NotaDispositivos=$deviceNote; DevicesQueryFailed=$devicesQueryFailed; Baterias=$batteries; NotaBateria=$batteryNote
    }
}

# Las filas compartidas mantienen las mismas lecturas en los tres formatos.
function Get-AegisServiceRows {
    param($Data, [switch]$HideSerial)
    $detail = $Data.Service
    $noData = Get-AegisString 'inventory.no_data'
    $grpComputer = Get-AegisString 'inventory.grp_computer'
    $grpDevices = Get-AegisString 'inventory.grp_devices'
    $grpBattery = Get-AegisString 'inventory.grp_battery'
    $conceptQuery = Get-AegisString 'inventory.concept_query'
    $fieldLabels = @{
        Fabricante = Get-AegisString 'inventory.row_label_manufacturer'
        Modelo     = Get-AegisString 'inventory.row_label_model'
        Serie      = Get-AegisString 'inventory.row_label_serial'
    }
    foreach ($field in @('Fabricante','Modelo','Serie')) {
        if ($HideSerial -and $field -eq 'Serie') { continue }
        $value = $detail.$field
        if (-not $value) { $value = $noData }
        [pscustomobject]@{Grupo=$grpComputer; Concepto=$fieldLabels[$field]; Detalle=$value}
    }
    foreach ($issue in $detail.Problemas) {
        $version = if ($issue.Controlador) { $issue.Controlador } else { $noData }
        [pscustomobject]@{Grupo=$grpDevices; Concepto=$issue.Nombre; Detalle=(Get-AegisString 'inventory.dev_issue_detail' $issue.Codigo $version)}
    }
    if ($detail.NotaDispositivos) { [pscustomobject]@{Grupo=$grpDevices;Concepto=$conceptQuery;Detalle=$detail.NotaDispositivos} }
    foreach ($bat in $detail.Baterias) {
        $parts = foreach ($item in @(
            @((Get-AegisString 'inventory.bat_design'),'Diseno_mWh','mWh'),
            @((Get-AegisString 'inventory.bat_full_charge'),'CargaCompleta_mWh','mWh'),
            @((Get-AegisString 'inventory.bat_health'),'Salud_pct','%')
        )) {
            $n = $bat.($item[1])
            if ($null -ne $n) { Get-AegisString 'inventory.bat_metric_val' $item[0] $n $item[2] } else { Get-AegisString 'inventory.bat_metric_nodata' $item[0] }
        }
        [pscustomobject]@{Grupo=$grpBattery;Concepto=$bat.Bateria;Detalle=($parts -join ' · ')}
    }
    if ($detail.NotaBateria) { [pscustomobject]@{Grupo=$grpBattery;Concepto=$conceptQuery;Detalle=$detail.NotaBateria} }
}

function ConvertTo-AegisServiceTable {
    param($Rows)
    $lines = foreach ($row in $Rows) {
        $cells = foreach ($cell in @($row.Grupo,$row.Concepto,$row.Detalle)) { '<td>' + (ConvertTo-AegisHtmlSafe $cell) + '</td>' }
        '<tr>' + ($cells -join '') + '</tr>'
    }
    $hSec = ConvertTo-AegisHtmlSafe (Get-AegisString 'inventory.tbl_col_section')
    $hItem = ConvertTo-AegisHtmlSafe (Get-AegisString 'inventory.tbl_col_item')
    $hRes = ConvertTo-AegisHtmlSafe (Get-AegisString 'inventory.tbl_col_result')
    "<table><thead><tr><th>$hSec</th><th>$hItem</th><th>$hRes</th></tr></thead><tbody>" + ($lines -join '') + '</tbody></table>'
}

function New-AegisServicePage {
    param([string]$Title,[string]$Subtitle,$Rows)
    $safeTitle = ConvertTo-AegisHtmlSafe $Title
    $safeSubtitle = ConvertTo-AegisHtmlSafe $Subtitle
    $table = ConvertTo-AegisServiceTable $Rows
    $htmlLang = ConvertTo-AegisHtmlSafe (Get-AegisString 'inventory.html_lang')
    @"
<!DOCTYPE html><html lang="$htmlLang"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>$safeTitle</title><style>body{font:16px/1.5 system-ui,sans-serif;color:#193047;max-width:960px;margin:4vh auto;padding:0 1rem}header{border-bottom:4px solid #148093}h1{margin-bottom:0}table{width:100%;border-collapse:collapse;margin:1.5rem 0}th,td{text-align:left;vertical-align:top;padding:.6rem;border-bottom:1px solid #bdcdd5;overflow-wrap:anywhere}th{background:#e4f2f4}tr{break-inside:avoid}</style></head>
<body><header><p>Aegis Phoenix Suite</p><h1>$safeTitle</h1><p>$safeSubtitle</p></header>$table</body></html>
"@
}

function New-AegisClientPage {
    param($Data,$Reveal)
    $grpSystem = Get-AegisString 'inventory.grp_system'
    $grpGraphics = Get-AegisString 'inventory.grp_graphics'
    $grpStorage = Get-AegisString 'inventory.grp_storage'
    $grpAntivirus = Get-AegisString 'inventory.grp_antivirus'
    $grpUsers = Get-AegisString 'inventory.grp_users'
    $grpNetwork = Get-AegisString 'inventory.grp_network'
    $conceptQuery = Get-AegisString 'inventory.concept_query'
    $conceptLocal = Get-AegisString 'inventory.concept_local_account'
    $rows = @(
        Get-AegisServiceRows $Data -HideSerial:('Serie' -notin $Reveal)
        foreach ($key in @('WindowsVersion','Procesador','MemoriaTotalGB')) {
            $label = @{
                WindowsVersion = 'Windows'
                Procesador     = Get-AegisString 'inventory.label_processor'
                MemoriaTotalGB = Get-AegisString 'inventory.label_ram_installed_gib'
            }[$key]
            [pscustomobject]@{Grupo=$grpSystem;Concepto=$label;Detalle=$Data.System.$key}
        }
        foreach ($gpu in $Data.Hardware.GPU) { [pscustomobject]@{Grupo=$grpGraphics;Concepto=$gpu.Name;Detalle=$gpu.VRAM_Display} }
        foreach ($disk in $Data.PhysicalDisks) { [pscustomobject]@{Grupo=$grpStorage;Concepto=$disk.FriendlyName;Detalle=$disk.HealthStatus} }
        foreach ($av in $Data.Security.Antivirus) { [pscustomobject]@{Grupo=$grpAntivirus;Concepto=$av.DisplayName;Detalle=$av.Estado} }
        if ($Data.Security.AntivirusNotice) { [pscustomobject]@{Grupo=$grpAntivirus;Concepto=$conceptQuery;Detalle=$Data.Security.AntivirusNotice} }
        if ('Usuarios' -in $Reveal) { foreach ($u in $Data.LocalUsers) { [pscustomobject]@{Grupo=$grpUsers;Concepto=$conceptLocal;Detalle=$u.Name} } }
        if ('MAC' -in $Reveal) { foreach ($net in $Data.Network) { [pscustomobject]@{Grupo=$grpNetwork;Concepto=$net.Name;Detalle=$net.MacAddress} } }
    )
    New-AegisServicePage (Get-AegisString 'inventory.client_page_title') $Data.ReportDate $rows
}

function New-AegisServiceSnapshot {
    param($Data)
    $machine = try { [string](Get-CimInstance Win32_ComputerSystemProduct -ErrorAction Stop).UUID } catch { '' }
    if ($machine -notmatch '^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$' -or $machine -match '^(?:[0-]+|[f-]+)$') {
        $machine = [string]$Data.System.Hostname
    }
    if (-not $machine) { throw (Get-AegisString 'inventory.err_machine_id') }
    $groups = [ordered]@{
        RAM=@("Total: $($Data.System.MemoriaTotalGB) GiB")
        Discos=@(); Controladores=@(); Aplicaciones=@(); Antivirus=@(); Dispositivos=@()
    }
    $unknown = @()
    if (-not ($Data.System.MemoriaTotalGB -as [double])) { $unknown += 'RAM' }
    foreach ($r in $Data.RAMDetails) { $groups.RAM += "$($r.DeviceLocator): $($r.Capacity / 1GB) GiB · $($r.PartNumber) · $($r.Speed) MHz" }
    $groups.Discos = @(foreach ($d in $Data.PhysicalDisks) {
        $capacity = if ($d.SizeBytes -gt 0) { "$([math]::Round($d.SizeBytes / 1GB, 1)) GiB" } else { Get-AegisString 'inventory.capacity_no_data' }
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
    $groups.Antivirus = @(foreach ($av in $Data.Security.Antivirus) { Get-AegisString 'inventory.snap_av_fmt' $av.DisplayName $av.Estado $av.TiempoReal $av.Firmas })
    if ($Data.Security.AntivirusQueryFailed -or ($Data.Security.AntivirusNotice -match 'No se pudo|Could not')) { $unknown += 'Antivirus' }
    $groups.Dispositivos = @(foreach ($dev in $Data.Service.Problemas) { Get-AegisString 'inventory.snap_dev_fmt' $dev.Nombre $dev.Instancia $dev.Codigo })
    if ($Data.Service.DevicesQueryFailed -or ($Data.Service.NotaDispositivos -match 'No se pudo|Could not')) { $unknown += 'Dispositivos' }
    [pscustomobject]@{Version=1;Equipo=$machine;Fecha=$Data.ReportDate;Grupos=[pscustomobject]$groups;Incompletos=$unknown}
}

function Compare-AegisServiceSnapshot {
    param($Before,$After)
    if ($Before.Version -ne 1 -or -not $Before.Fecha -or $Before.Equipo -ne $After.Equipo) { throw (Get-AegisString 'inventory.err_snapshot_incompatible') }
    $groupLabels = @{
        RAM           = Get-AegisString 'inventory.grp_ram'
        Discos        = Get-AegisString 'inventory.grp_disks'
        Controladores = Get-AegisString 'inventory.grp_drivers'
        Aplicaciones  = Get-AegisString 'inventory.grp_apps'
        Antivirus     = Get-AegisString 'inventory.grp_antivirus'
        Dispositivos  = Get-AegisString 'inventory.grp_devices'
    }
    foreach ($field in $After.Grupos.PSObject.Properties.Name) {
        if (-not $Before.Grupos.PSObject.Properties[$field]) { throw (Get-AegisString 'inventory.err_snapshot_missing_section' $field) }
        $displayGroup = if ($groupLabels.ContainsKey($field)) { $groupLabels[$field] } else { $field }
        if ($field -in $Before.Incompletos -or $field -in $After.Incompletos) {
            [pscustomobject]@{Grupo=$displayGroup;Concepto=(Get-AegisString 'inventory.cmp_no_compare');Detalle=(Get-AegisString 'inventory.cmp_missing_data')}
            continue
        }
        $old = [string[]]@($Before.Grupos.$field)
        $new = [string[]]@($After.Grupos.$field)
        $diff = @(Compare-Object -ReferenceObject $old -DifferenceObject $new)
        if (-not $diff.Count) {
            [pscustomobject]@{Grupo=$displayGroup;Concepto=(Get-AegisString 'inventory.cmp_no_changes');Detalle=(Get-AegisString 'inventory.cmp_match')}
        }
        foreach ($change in $diff) {
            $label = if ($change.SideIndicator -eq '<=') { Get-AegisString 'inventory.cmp_before' } else { Get-AegisString 'inventory.cmp_after' }
            [pscustomobject]@{Grupo=$displayGroup;Concepto=$label;Detalle=$change.InputObject}
        }
    }
}

function Get-SystemInventoryData {
    Write-Host (Get-AegisString 'inventory.collecting_data') -ForegroundColor Yellow
    
    # -- Sistema y Rendimiento --
    $osInfo = try { Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop } catch {
        Write-Warning (Get-AegisString 'inventory.warn_read_os' $_.Exception.Message)
        [PSCustomObject]@{ LastBootUpTime = Get-Date; TotalVisibleMemorySize = 0; FreePhysicalMemory = 0 }
    }
    $csInfo = try { Get-ComputerInfo -ErrorAction Stop } catch {
        Write-Warning (Get-AegisString 'inventory.warn_read_compinfo' $_.Exception.Message)
        [PSCustomObject]@{
            CsName = $env:COMPUTERNAME
            CsProcessors = @([PSCustomObject]@{ Name = $env:PROCESSOR_IDENTIFIER })
            CsNumberOfLogicalProcessors = [int]$env:NUMBER_OF_PROCESSORS
        }
    }
    $uptime = (Get-Date) - $osInfo.LastBootUpTime
    $notAvailableTxt = Get-AegisString 'inventory.not_available'
    $unknownTxt = Get-AegisString 'inventory.unknown'
    $physicalCores = try { (Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Measure-Object -Property NumberOfCores -Sum).Sum } catch { $notAvailableTxt }
    
    # --- NUEVO: Calculo de RAM Maxima Soportada ---
    $maxRamInfo = try { Get-CimInstance -ClassName Win32_PhysicalMemoryArray -ErrorAction Stop | Measure-Object -Property MaxCapacity -Sum } catch { $null }
    $maxRamGB = if ($maxRamInfo.Sum -gt 0) { 
        [math]::Round($maxRamInfo.Sum / 1024 / 1024, 0) # Convertir KB a GB
    } else { $unknownTxt }
    # ---------------------------------------------

    # Windows PowerShell 5.1 no acepta un bloque try/catch directamente como
    # valor de una clave dentro de un literal hash. Calculamos primero cada
    # valor tolerante a errores y despues construimos la tabla.
    $memoriaTotalGB = try {
        [math]::Round((Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB, 2)
    } catch {
        $notAvailableTxt
    }

    $memoriaEnUsoPorc = if ($osInfo.TotalVisibleMemorySize -gt 0) {
        [math]::Round((($osInfo.TotalVisibleMemorySize - $osInfo.FreePhysicalMemory) / $osInfo.TotalVisibleMemorySize) * 100, 2)
    } else { $notAvailableTxt }
    $systemData = @{
        WindowsVersion = Get-DetailedWindowsVersion
        Hostname = $csInfo.CsName
        Procesador = ($csInfo.CsProcessors | Select-Object -First 1).Name
        Nucleos = Get-AegisString 'inventory.cores_fmt' $physicalCores $csInfo.CsNumberOfLogicalProcessors
        MemoriaTotalGB = $memoriaTotalGB
        MemoriaMaxGB   = $maxRamGB  # <--- Agregado aqui
        MemoriaEnUsoPorc = $memoriaEnUsoPorc
        Uptime = Get-AegisString 'inventory.uptime_fmt' $uptime.Days $uptime.Hours $uptime.Minutes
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
        $firmwareType = $unknownTxt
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
        Get-AegisString 'inventory.bios_fmt' $biosVersion $firmwareType
    } catch {
        $notAvailableTxt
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
            Get-AegisString 'inventory.bitlocker_on' $vol.ProtectionStatus
        } else {
            Get-AegisString 'inventory.bitlocker_off' $vol.ProtectionStatus
        }
    } catch {
        $notAvailableTxt
    }

    $securityData = @{
        Antivirus = $avInventory.Products
        AntivirusNotice = $avInventory.Notice
        AntivirusQueryFailed = $avInventory.QueryFailed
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
    }) } catch { Write-Warning (Get-AegisString 'inventory.warn_read_disks' $_.Exception.Message); @() }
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
            'Healthy'   { Get-AegisString 'inventory.disk_health_healthy' }
            'Warning'   { Get-AegisString 'inventory.disk_health_warning' }
            'Unhealthy' { Get-AegisString 'inventory.disk_health_unhealthy' }
            default     { [string]$physicalDisk.HealthStatus }
        }
        $reliability = try { Get-StorageReliabilityCounter -PhysicalDisk $physicalDisk -ErrorAction Stop } catch { $null }
        [PSCustomObject]@{
            FriendlyName=$physicalDisk.FriendlyName; MediaType=$physicalDisk.MediaType; SerialNumber=$physicalDisk.SerialNumber; SizeBytes=$physicalDisk.Size
            HealthStatus=$healthText; HealthRaw=[string]$physicalDisk.HealthStatus; OperationalStatus=($physicalDisk.OperationalStatus -join ', ')
            Temperature=$(if ($reliability) { $reliability.Temperature } else { $null })
            Wear=$(if ($reliability) { $reliability.Wear } else { $null })
            PowerOnHours=$(if ($reliability) { $reliability.PowerOnHours } else { $null })
            ReadErrorsTotal=$(if ($reliability) { $reliability.ReadErrorsTotal } else { $null })
            WriteErrorsTotal=$(if ($reliability) { $reliability.WriteErrorsTotal } else { $null })
            HealthSource=$(if ($reliability) { 'Storage Reliability Counter' } else { 'Storage HealthStatus' })
        }
    }) } catch { Write-Warning (Get-AegisString 'inventory.warn_read_phys_disks' $_.Exception.Message); @() }

    # -- Detalles RAM, Usuarios, Puertos --
    $ramDetails = try { @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop | Select-Object DeviceLocator, Manufacturer, PartNumber, SerialNumber, Capacity, Speed) } catch { @() }
    $localUsers = try { @(Get-LocalUser -ErrorAction Stop | Select-Object Name, Enabled, LastLogon) } catch { @() }
    $adminUsers = try {
        $adminGroup = Get-LocalGroup -SID ([System.Security.Principal.SecurityIdentifier]'S-1-5-32-544') -ErrorAction Stop
        @(Get-LocalGroupMember -Group $adminGroup.Name -ErrorAction Stop | Select-Object Name, PrincipalSource)
    } catch {
        Write-Warning (Get-AegisString 'inventory.warn_read_admins' $_.Exception.Message)
        @()
    }
    $listeningPorts = try {
        $processesById = @{}
        Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | ForEach-Object { $processesById[[int]$_.ProcessId] = $_ }
        @(Get-NetTCPConnection -State Listen -ErrorAction Stop | ForEach-Object {
            $process = $processesById[[int]$_.OwningProcess]
            [PSCustomObject]@{
                LocalAddress=$_.LocalAddress; LocalPort=$_.LocalPort; OwningProcess=$_.OwningProcess
                ProcessName=$(if ($process) { $process.Name } else { $notAvailableTxt })
                ProcessPath=$(if ($process) { $process.ExecutablePath } else { $null })
                Scope=$(if ($_.LocalAddress -in @('127.0.0.1','::1')) { Get-AegisString 'inventory.port_scope_local' } else { Get-AegisString 'inventory.port_scope_network' })
            }
        } | Sort-Object LocalPort)
    } catch { @() }
    $powerPlanResult = Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/getactivescheme') -TimeoutSeconds 30 -NoThrow
    $powerPlan = if ($powerPlanResult.Succeeded -and ($powerPlanResult.StdOut -match '\((.*?)\)')) {
        $matches[1]
    } elseif ($powerPlanResult.Succeeded) {
        $powerPlanResult.StdOut.Trim()
    } else {
        $notAvailableTxt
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
    $htmlTitle = & $E (Get-AegisString 'inventory.html_title')
    $htmlLang  = & $E (Get-AegisString 'inventory.html_lang')
    $notAvail  = Get-AegisString 'inventory.not_available'
    $ndTxt     = Get-AegisString 'inventory.nd'

    # --- Paleta de colores y CSS rediseñados ---
    $head = @"
<head>
    <meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>$htmlTitle</title>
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
        <a href="#sistema">$(& $E (Get-AegisString 'inventory.nav_system'))</a>
        <a href="#hardware">$(& $E (Get-AegisString 'inventory.nav_hardware'))</a>
        <a href="#ram">$(& $E (Get-AegisString 'inventory.nav_ram'))</a>
        <a href="#usuarios">$(& $E (Get-AegisString 'inventory.nav_users'))</a>
        <a href="#energia">$(& $E (Get-AegisString 'inventory.nav_power'))</a>
        <a href="#puertos">$(& $E (Get-AegisString 'inventory.nav_ports'))</a>
        <a href="#seguridad">$(& $E (Get-AegisString 'inventory.nav_security'))</a>
        <a href="#discos">$(& $E (Get-AegisString 'inventory.nav_disks'))</a>
        <a href="#salud-discos">$(& $E (Get-AegisString 'inventory.nav_disk_health'))</a>
        <a href="#procesos">$(& $E (Get-AegisString 'inventory.nav_processes'))</a>
        <a href="#updates">$(& $E (Get-AegisString 'inventory.nav_updates'))</a>
        <a href="#software">$(& $E (Get-AegisString 'inventory.nav_software'))</a>
    </div>
"@
    $body += "<div class='header'><h1>$(& $E (Get-AegisString 'inventory.html_h1'))</h1>"
    $body += "<p class='timestamp'>$(& $E (Get-AegisString 'inventory.html_generated' $InventoryData.ReportDate $InventoryData.System.Hostname))</p></div>"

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
    $body += "<section class='section'><h2>$(& $E (Get-AegisString 'inventory.sec_summary'))</h2>$serviceTable</section>"

    $body += "<div class='section' id='sistema'><h2>$(& $E (Get-AegisString 'inventory.sec_os_cpu'))</h2><div class='grid-container'>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_system'))</span> $(& $E $InventoryData.System.WindowsVersion)</div>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_processor'))</span> $(& $E $InventoryData.System.Procesador)</div>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_cores'))</span> $(& $E $InventoryData.System.Nucleos)</div>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_uptime'))</span> $(& $E $InventoryData.System.Uptime)</div>"
    $ramUsageText = if ($InventoryData.System.MemoriaEnUsoPorc -is [ValueType]) { Get-AegisString 'inventory.ram_used_pct' $InventoryData.System.MemoriaEnUsoPorc } else { "$($InventoryData.System.MemoriaEnUsoPorc)" }
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_ram_installed'))</span> $(& $E $InventoryData.System.MemoriaTotalGB) GB ($(& $E $ramUsageText))" + (Get-ProgressBarHtml($InventoryData.System.MemoriaEnUsoPorc)) + "</div>"
	$body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_ram_max'))</span> <strong>$(& $E $InventoryData.System.MemoriaMaxGB) GB</strong></div>"
    $body += "</div></div>"

    $firstBoard = @($InventoryData.Hardware.PlacaBase) | Select-Object -First 1
    $boardText = if ($firstBoard) { ("$($firstBoard.Manufacturer) $($firstBoard.Product)").Trim() } else { $notAvail }
    $body += "<div class='section' id='hardware'><h2>$(& $E (Get-AegisString 'inventory.sec_hardware'))</h2><div class='grid-container'>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_motherboard'))</span> $(& $E $boardText)</div>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_bios'))</span> $(& $E $InventoryData.Hardware.BIOS)</div>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_vram_total'))</span> <strong>$(& $E $InventoryData.Hardware.VRAMTotalDisplay)</strong></div>"
    $vramDedInline = & $E (Get-AegisString 'inventory.lbl_vram_dedicated_inline')
    foreach ($gpu in $InventoryData.Hardware.GPU) {
        $gpuLabel = if ($gpu.IsPhysicalAdapter) { Get-AegisString 'inventory.gpu_physical' } else { Get-AegisString 'inventory.gpu_virtual' }
        $body += "<div><span class='info-label'>$(& $E $gpuLabel):</span> $(& $E $gpu.Name) — $vramDedInline $(& $E $gpu.VRAM_Display) · $(& $E $gpu.VRAM_Source)</div>"
        $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_video_driver'))</span> $(& $E $gpu.DriverVersion)</div>"
    }
    $body += "</div></div>"

    # --- MODULOS DE RAM ---
    $body += "<div class='section' id='ram'><h2>$(& $E (Get-AegisString 'inventory.sec_ram'))</h2><table id='ramTable'><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_slot'))</th><th>$(& $E (Get-AegisString 'inventory.col_manufacturer'))</th><th>$(& $E (Get-AegisString 'inventory.col_part_no'))</th><th>$(& $E (Get-AegisString 'inventory.col_serial_no'))</th><th>$(& $E (Get-AegisString 'inventory.col_capacity_gb'))</th><th>$(& $E (Get-AegisString 'inventory.col_speed_mhz'))</th></tr></thead><tbody>"
        foreach ($ram in $InventoryData.RAMDetails) {
    $body += "<tr><td>$(& $E $ram.DeviceLocator)</td><td>$(& $E $ram.Manufacturer)</td><td>$(& $E $ram.PartNumber)</td><td>$(& $E $ram.SerialNumber)</td><td>$([math]::Round($ram.Capacity / 1GB, 2))</td><td>$(& $E $ram.Speed)</td></tr>"
    }
    $body += "</tbody></table></div>"

    # --- CUENTAS DE USUARIO Y ADMINS ---
    $body += "<div class='section' id='usuarios'><h2>$(& $E (Get-AegisString 'inventory.sec_users'))</h2><div class='grid-container'>"
    $body += "<div><h3>$(& $E (Get-AegisString 'inventory.sub_local_users'))</h3><div class='search-box'><input type='text' id='userSearch' onkeyup=`"searchTable('userSearch', 'userTable')`" placeholder='$(& $E (Get-AegisString 'inventory.ph_search_user'))'></div><table id='userTable'><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_name'))</th><th>$(& $E (Get-AegisString 'inventory.col_enabled'))</th><th>$(& $E (Get-AegisString 'inventory.col_last_logon'))</th></tr></thead><tbody>"
        foreach($user in $InventoryData.LocalUsers){ $body += "<tr><td>$(& $E $user.Name)</td><td>$(& $E $user.Enabled)</td><td>$(& $E $user.LastLogon)</td></tr>" }
    $body += "</tbody></table></div>"
    $body += "<div><h3>$(& $E (Get-AegisString 'inventory.sub_admins'))</h3><div class='search-box'><input type='text' id='adminSearch' onkeyup=`"searchTable('adminSearch', 'adminTable')`" placeholder='$(& $E (Get-AegisString 'inventory.ph_search_admin'))'></div><table id='adminTable'><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_name'))</th><th>$(& $E (Get-AegisString 'inventory.col_source'))</th></tr></thead><tbody>"
        foreach($admin in $InventoryData.AdminUsers){ $body += "<tr><td>$(& $E $admin.Name)</td><td>$(& $E $admin.PrincipalSource)</td></tr>" }
    $body += "</tbody></table></div></div></div>"

    # --- PLAN DE ENERGIA ---
    $body += "<div class='section' id='energia'><h2>$(& $E (Get-AegisString 'inventory.sec_power'))</h2><p>$(& $E $InventoryData.PowerPlan)</p></div>"

    # --- PUERTOS ABIERTOS ---
    $body += "<div class='section' id='puertos'><h2>$(& $E (Get-AegisString 'inventory.sec_ports'))</h2><div class='search-box'><input type='text' id='portSearch' onkeyup=`"searchTable('portSearch', 'portTable')`" placeholder='$(& $E (Get-AegisString 'inventory.ph_search_port'))'></div><table id='portTable'><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_local_addr'))</th><th>$(& $E (Get-AegisString 'inventory.col_port'))</th><th>$(& $E (Get-AegisString 'inventory.col_process'))</th><th>$(& $E (Get-AegisString 'inventory.col_pid'))</th><th>$(& $E (Get-AegisString 'inventory.col_scope'))</th></tr></thead><tbody>"
        foreach ($port in $InventoryData.ListeningPorts) {
    $body += "<tr><td>$(& $E $port.LocalAddress)</td><td>$(& $E $port.LocalPort)</td><td title='$(& $E $port.ProcessPath)'>$(& $E $port.ProcessName)</td><td>$(& $E $port.OwningProcess)</td><td>$(& $E $port.Scope)</td></tr>"
    }
    $body += "</tbody></table></div>"

    $body += "<div class='section' id='seguridad'><h2>$(& $E (Get-AegisString 'inventory.sec_security'))</h2>"
    $body += "<div><h3>$(& $E (Get-AegisString 'inventory.sub_antivirus'))</h3>"
    if ($InventoryData.Security.AntivirusNotice) { $body += "<p>$(& $E $InventoryData.Security.AntivirusNotice)</p>" }
    if ($InventoryData.Security.Antivirus.Count) {
        $body += "<table><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_product'))</th><th>$(& $E (Get-AegisString 'inventory.col_state'))</th><th>$(& $E (Get-AegisString 'inventory.col_realtime'))</th><th>$(& $E (Get-AegisString 'inventory.col_signatures'))</th><th>$(& $E (Get-AegisString 'inventory.col_av_source'))</th></tr></thead><tbody>"
        foreach ($av in $InventoryData.Security.Antivirus) {
            $body += "<tr><td>$(& $E $av.DisplayName)</td><td>$(& $E $av.Estado)</td><td>$(& $E $av.TiempoReal)</td><td>$(& $E $av.Firmas)</td><td>$(& $E $av.Fuente)</td></tr>"
        }
        $body += "</tbody></table>"
    }
    $fwOn = Get-AegisString 'inventory.fw_enabled'
    $fwOff = Get-AegisString 'inventory.fw_disabled'
    $body += "</div><div class='grid-container'>"
    $firewallStatus = ($InventoryData.Security.Firewall | ForEach-Object { "$($_.Name): $(if($_.Enabled){$fwOn}else{$fwOff})" }) -join ' | '
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_firewall'))</span> $(& $E $firewallStatus)</div>"
    $body += "<div><span class='info-label'>$(& $E (Get-AegisString 'inventory.lbl_bitlocker'))</span> $(& $E $InventoryData.Security.BitLocker)</div>"
    $body += "</div></div>"

    $body += "<div class='section' id='discos'><h2>$(& $E (Get-AegisString 'inventory.sec_disks'))</h2><div class='search-box'><input type='text' id='disksSearch' onkeyup=`"searchTable('disksSearch', 'disksTable')`" placeholder='$(& $E (Get-AegisString 'inventory.ph_search_disks'))'></div><table id='disksTable'><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_device'))</th><th>$(& $E (Get-AegisString 'inventory.col_type'))</th><th>$(& $E (Get-AegisString 'inventory.col_size_gb'))</th><th>$(& $E (Get-AegisString 'inventory.col_free_gb'))</th><th>$(& $E (Get-AegisString 'inventory.col_usage'))</th></tr></thead><tbody>"
        foreach ($disk in $InventoryData.Disks) { $body += "<tr><td>$(& $E $disk.Dispositivo) ($(& $E $disk.Nombre))</td><td>$(& $E $disk.Tipo)</td><td>$($disk.TamanoTotalGB)</td><td>$($disk.EspacioLibreGB)</td><td>$($disk.UsoPorc)%" + (Get-ProgressBarHtml($disk.UsoPorc)) + "</td></tr>" }
    $body += "</tbody></table></div>"
	
	# ---salud de discos fisicos ---
    $body += "<div class='section' id='salud-discos'><h2>$(& $E (Get-AegisString 'inventory.sec_disk_health'))</h2><div class='search-box'><input type='text' id='smartSearch' onkeyup=`"searchTable('smartSearch', 'smartTable')`" placeholder='$(& $E (Get-AegisString 'inventory.ph_search_smart'))'></div><table id='smartTable'><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_name'))</th><th>$(& $E (Get-AegisString 'inventory.col_type'))</th><th>$(& $E (Get-AegisString 'inventory.col_serial_no'))</th><th>$(& $E (Get-AegisString 'inventory.col_state'))</th><th>$(& $E (Get-AegisString 'inventory.col_temp'))</th><th>$(& $E (Get-AegisString 'inventory.col_wear'))</th><th>$(& $E (Get-AegisString 'inventory.col_hours'))</th><th>$(& $E (Get-AegisString 'inventory.col_av_source'))</th></tr></thead><tbody>"
    foreach ($pdisk in $InventoryData.PhysicalDisks) {
        $healthColor = switch ($pdisk.HealthRaw) {
            'Healthy'   { 'var(--success-color)' }
            'Warning'   { 'var(--warning-color)' }
            'Unhealthy' { 'var(--danger-color)' }
            default     { 'var(--main-text-color)' }
        }
        $temperature = if ($null -ne $pdisk.Temperature) { "$($pdisk.Temperature) C" } else { $ndTxt }
        $wear = if ($null -ne $pdisk.Wear) { "$($pdisk.Wear)%" } else { $ndTxt }
        $hours = if ($null -ne $pdisk.PowerOnHours) { $pdisk.PowerOnHours } else { $ndTxt }
        $body += "<tr><td>$(& $E $pdisk.FriendlyName)</td><td>$(& $E $pdisk.MediaType)</td><td>$(& $E $pdisk.SerialNumber)</td><td style='color: $healthColor;'><strong>$(& $E $pdisk.HealthStatus)</strong></td><td>$(& $E $temperature)</td><td>$(& $E $wear)</td><td>$(& $E $hours)</td><td>$(& $E $pdisk.HealthSource)</td></tr>"
    }
    $body += "</tbody></table></div>"
    
    $body += "<div class='section' id='procesos'><h2>$(& $E (Get-AegisString 'inventory.sec_processes'))</h2><div class='grid-container'>"
    $body += "<div><h3>$(& $E (Get-AegisString 'inventory.sub_top_cpu'))</h3><table><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_name'))</th><th>$(& $E (Get-AegisString 'inventory.col_cpu'))</th></tr></thead><tbody>"
    foreach($p in $InventoryData.OSConfig.TopCPU){ $body += "<tr><td>$(& $E $p.Name)</td><td>$(& $E $p.CPU)</td></tr>" }
    $body += "</tbody></table></div>"
    $body += "<div><h3>$(& $E (Get-AegisString 'inventory.sub_top_mem'))</h3><table><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_name'))</th><th>$(& $E (Get-AegisString 'inventory.col_mem_mb'))</th></tr></thead><tbody>"
    foreach($p in $InventoryData.OSConfig.TopMemory){ $body += "<tr><td>$(& $E $p.Name)</td><td>$(& $E $p.Memoria_MB)</td></tr>" }
    $body += "</tbody></table></div></div></div>"
    
    $body += "<div class='section' id='updates'><h2>$(& $E (Get-AegisString 'inventory.sec_updates'))</h2><table><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_id'))</th><th>$(& $E (Get-AegisString 'inventory.col_description'))</th><th>$(& $E (Get-AegisString 'inventory.col_date'))</th></tr></thead><tbody>"
    foreach ($hotfix in $InventoryData.OSConfig.Hotfixes) {
        $installedOn = if ($hotfix.InstalledOn) { try { $hotfix.InstalledOn.ToString('yyyy-MM-dd') } catch { [string]$hotfix.InstalledOn } } else { $notAvail }
        $body += "<tr><td>$(& $E $hotfix.HotFixID)</td><td>$(& $E $hotfix.Description)</td><td>$(& $E $installedOn)</td></tr>"
    }
    $body += "</tbody></table></div>"

    # --- Instalacion al HTML ---
    $body += "<div class='section' id='software'><h2>$(& $E (Get-AegisString 'inventory.sec_software' $InventoryData.Software.Count))</h2>"
    $body += "<div class='search-box'><input type='text' id='softwareSearch' onkeyup='searchSoftware()' placeholder='$(& $E (Get-AegisString 'inventory.ph_search_software'))'></div>"
    $body += "<table id='softwareTable'><thead><tr><th>$(& $E (Get-AegisString 'inventory.col_name'))</th><th>$(& $E (Get-AegisString 'inventory.col_version'))</th><th>$(& $E (Get-AegisString 'inventory.col_publisher'))</th><th>$(& $E (Get-AegisString 'inventory.col_install_date'))</th></tr></thead><tbody>"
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
    return "<!DOCTYPE html><html lang='$htmlLang'>$($head)$($body)</html>"
}

# --- FUNCIoN PRINCIPAL DEL MENu ---

function Show-InventoryMenu {
    Clear-Host
    Write-AegisMenuHeading -Title (Get-AegisString 'inventory.menu_title') -Parent (Get-AegisString 'inventory.menu_parent')
    $invItems = @(
        @{ Type='Header'; Text=(Get-AegisString 'inventory.hdr_format'); Color='Cyan' }
        @{ Value='2'; Label=(Get-AegisString 'inventory.opt_html_label'); Hint=(Get-AegisString 'inventory.opt_html_hint') }
        @{ Value='1'; Label=(Get-AegisString 'inventory.opt_txt_label'); Hint=(Get-AegisString 'inventory.opt_txt_hint') }
        @{ Value='3'; Label=(Get-AegisString 'inventory.opt_csv_label'); Hint=(Get-AegisString 'inventory.opt_csv_hint') }
        @{ Type='Header'; Text=(Get-AegisString 'inventory.hdr_service'); Color='Cyan' }
        @{ Value='CLIENT'; Label=(Get-AegisString 'inventory.opt_client_label'); Hint=(Get-AegisString 'inventory.opt_client_hint') }
        @{ Value='BEFORE'; Label=(Get-AegisString 'inventory.opt_before_label'); Hint=(Get-AegisString 'inventory.opt_before_hint') }
        @{ Value='AFTER';  Label=(Get-AegisString 'inventory.opt_after_label');  Hint=(Get-AegisString 'inventory.opt_after_hint') }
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
        Write-AegisMenuHeading -Title (Get-AegisString 'inventory.client_privacy_title') -Parent @((Get-AegisString 'inventory.menu_parent'), (Get-AegisString 'inventory.menu_title'))
        $policy = Show-AegisConsoleMenu -Items @(
            @{ Value='PRIVATE'; Label=(Get-AegisString 'inventory.opt_private_label'); Hint=(Get-AegisString 'inventory.opt_private_hint') }
            @{ Value='CUSTOM';  Label=(Get-AegisString 'inventory.opt_custom_label');  Hint=(Get-AegisString 'inventory.opt_custom_hint') }
        ) -AllowBack -Panel
        if ($policy -eq 'BACK') { return }
        if ($policy -eq 'CUSTOM') {
            $fieldDisplayMap = @{
                Usuarios = Get-AegisString 'inventory.field_users'
                MAC      = Get-AegisString 'inventory.field_mac'
                Serie    = Get-AegisString 'inventory.field_serial'
            }
            foreach ($field in @('Usuarios','MAC','Serie')) {
                $fieldLabel = $fieldDisplayMap[$field]
                Clear-Host
                Write-AegisMenuHeading -Title (Get-AegisString 'inventory.client_fields_title') -Parent @((Get-AegisString 'inventory.menu_parent'), (Get-AegisString 'inventory.menu_title'))
                $answer = Show-AegisConsoleMenu -Items @(
                    @{ Value='HIDE'; Label=(Get-AegisString 'inventory.opt_hide_field' $fieldLabel); Hint=(Get-AegisString 'inventory.opt_hide_hint') }
                    @{ Value='SHOW'; Label=(Get-AegisString 'inventory.opt_show_field' $fieldLabel); Hint=(Get-AegisString 'inventory.opt_show_hint') }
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
            Write-Warning (Get-AegisString 'inventory.warn_no_before_snapshot')
            Read-Host (Get-AegisString 'common.press_enter_continue') | Out-Null
            return
        }
        $options = @(foreach ($file in $files) { @{Value=$file.FullName;Label=$file.BaseName; Hint=(Get-AegisString 'inventory.snapshot_hint' ($file.LastWriteTime.ToString('dd/MM/yyyy HH:mm')))} })
        Clear-Host
        Write-AegisMenuHeading -Title (Get-AegisString 'inventory.choose_snapshot_title') -Parent @((Get-AegisString 'inventory.menu_parent'), (Get-AegisString 'inventory.menu_title'))
        $selected = Show-AegisConsoleMenu -Items $options -Panel -AllowBack
        if ($selected -eq 'BACK') { return }
    }

    $inventoryData = Get-SystemInventoryData
    
    $title = Get-AegisString 'inventory.txt_title' $inventoryData.ReportDate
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
                Write-Host (Get-AegisString 'inventory.snapshot_saved' $path) -ForegroundColor Green
            } catch { Write-Warning $_.Exception.Message }
            Read-Host (Get-AegisString 'common.press_enter_continue') | Out-Null
            return
        }
        'AFTER' {
            try {
                $before = Get-Content -LiteralPath $selected -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
                $after = New-AegisServiceSnapshot $inventoryData
                $rows = @(Compare-AegisServiceSnapshot $before $after)
                $reportPath = Join-Path $reportDir "${reportBaseName}_Comparacion.html"
                New-AegisServicePage (Get-AegisString 'inventory.compare_title') (Get-AegisString 'inventory.compare_subtitle' $before.Fecha $after.Fecha) $rows |
                    Set-Content -LiteralPath $reportPath -Encoding UTF8 -ErrorAction Stop
            } catch {
                Write-Warning $_.Exception.Message
                Read-Host (Get-AegisString 'common.press_enter_continue') | Out-Null
                return
            }
        }
       '1' { # TXT
            $reportPath = Join-Path -Path $reportDir -ChildPath "$($reportBaseName).txt"
            $reportContent = @()
            
            $reportContent += $title
            $reportContent += "================================================="
            
            $reportContent += (Get-AegisString 'inventory.txt_sec_summary')
            foreach ($row in (Get-AegisServiceRows $inventoryData)) { $reportContent += "$($row.Grupo) | $($row.Concepto): $($row.Detalle)" }

            # --- SECCION: SISTEMA Y CPU ---
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_os_cpu')
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_lbl_win_ver' $inventoryData.System.WindowsVersion)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_hostname' $inventoryData.System.Hostname)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_processor' $inventoryData.System.Procesador)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_cores' $inventoryData.System.Nucleos)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_ram_total' $inventoryData.System.MemoriaTotalGB)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_ram_max' $inventoryData.System.MemoriaMaxGB)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_ram_used' $inventoryData.System.MemoriaEnUsoPorc)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_uptime' $inventoryData.System.Uptime)
            
            # --- SECCION: HARDWARE ---
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_hardware')
            $reportContent += ""
            $firstBoardTxt = @($inventoryData.Hardware.PlacaBase) | Select-Object -First 1
            $boardTxt = if ($firstBoardTxt) { ("$($firstBoardTxt.Manufacturer) $($firstBoardTxt.Product)").Trim() } else { Get-AegisString 'inventory.not_available' }
            $reportContent += (Get-AegisString 'inventory.txt_lbl_motherboard' $boardTxt)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_bios' $inventoryData.Hardware.BIOS)
            $reportContent += (Get-AegisString 'inventory.txt_lbl_vram_total' $inventoryData.Hardware.VRAMTotalDisplay)
            $vramDedInlineTxt = Get-AegisString 'inventory.lbl_vram_dedicated_inline'
            foreach ($gpu in $inventoryData.Hardware.GPU) {
                $gpuLabel = if ($gpu.IsPhysicalAdapter) { Get-AegisString 'inventory.gpu_physical' } else { Get-AegisString 'inventory.gpu_virtual' }
                $reportContent += "${gpuLabel}: $($gpu.Name) — $vramDedInlineTxt $($gpu.VRAM_Display) · $($gpu.VRAM_Source)"
                $reportContent += (Get-AegisString 'inventory.txt_lbl_video_driver' $gpu.DriverVersion)
            }

            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_ram')
            $colRamSlot   = Get-AegisString 'inventory.txt_ram_col_slot'
            $colRamMfr    = Get-AegisString 'inventory.txt_ram_col_mfr'
            $colRamPart   = Get-AegisString 'inventory.txt_ram_col_part'
            $colRamSerial = Get-AegisString 'inventory.txt_ram_col_serial'
            $colRamCap    = Get-AegisString 'inventory.txt_ram_col_cap'
            $colRamSpeed  = Get-AegisString 'inventory.txt_ram_col_speed'
            $ramTable = $inventoryData.RAMDetails | ForEach-Object {
                [PSCustomObject]@{
                    $colRamSlot   = $_.DeviceLocator
                    $colRamMfr    = $_.Manufacturer
                    $colRamPart   = $_.PartNumber
                    $colRamSerial = $_.SerialNumber
                    $colRamCap    = [math]::Round($_.Capacity / 1GB, 2)
                    $colRamSpeed  = $_.Speed
                }
            }
            $reportContent += ($ramTable | Format-Table -Wrap | Out-String).TrimEnd()

            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_users')
            $reportContent += ($inventoryData.LocalUsers | Format-Table -Wrap | Out-String).TrimEnd()

            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_admins')
            $reportContent += ($inventoryData.AdminUsers | Format-Table -Wrap | Out-String).TrimEnd()

            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_power')
            $reportContent += ""
            $reportContent += $inventoryData.PowerPlan

            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_ports')
            $reportContent += ($inventoryData.ListeningPorts | Format-Table -Wrap | Out-String).TrimEnd()

            # --- SECCION: SEGURIDAD
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_security')
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.sub_antivirus')
            if ($inventoryData.Security.AntivirusNotice) { $reportContent += $inventoryData.Security.AntivirusNotice }
            foreach ($av in $inventoryData.Security.Antivirus) {
                $reportContent += (Get-AegisString 'inventory.txt_av_line' $av.DisplayName $av.Estado)
                $reportContent += (Get-AegisString 'inventory.txt_av_detail' $av.TiempoReal $av.Firmas $av.Fuente)
            }
            $fwOn = Get-AegisString 'inventory.fw_enabled'
            $fwOff = Get-AegisString 'inventory.fw_disabled'
            $reportContent += "Firewall  : $(($inventoryData.Security.Firewall | ForEach-Object { "$($_.Name): $(if($_.Enabled){$fwOn}else{$fwOff})" }) -join ' | ')"
            $reportContent += "BitLocker : $($inventoryData.Security.BitLocker)"

            # --- SECCION: DISCOS
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_disks')
            $reportContent += ($inventoryData.Disks | Format-Table | Out-String).TrimEnd()
            
            # --- SECCION: SALUD DISCOS
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_disk_health')
            $reportContent += ($inventoryData.PhysicalDisks | Format-Table | Out-String).TrimEnd()

            # --- SECCION: RED
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_network')
            $reportContent += ($inventoryData.Network | Format-Table -Wrap | Out-String).TrimEnd()

            # --- SECCIONES: PROCESOS
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_top_cpu')
            $reportContent += ($inventoryData.OSConfig.TopCPU | Format-Table | Out-String).TrimEnd()
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_top_mem')
            $reportContent += ($inventoryData.OSConfig.TopMemory | Format-Table | Out-String).TrimEnd()

            # --- SECCION: ACTUALIZACIONES
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_updates')
            $reportContent += ($inventoryData.OSConfig.Hotfixes | Format-Table -Wrap | Out-String).TrimEnd()

            # --- SECCION: SOFTWARE
            $reportContent += ""
            $reportContent += (Get-AegisString 'inventory.txt_sec_software' $inventoryData.Software.Count)
            foreach ($app in $InventoryData.Software) {
                $reportContent += "-------------------------------------------------"
                $reportContent += (Get-AegisString 'inventory.txt_sw_name' $app.DisplayName)
                $reportContent += (Get-AegisString 'inventory.txt_sw_version' $app.DisplayVersion)
                $reportContent += (Get-AegisString 'inventory.txt_sw_publisher' $app.Publisher)
                $reportContent += (Get-AegisString 'inventory.txt_sw_installed' $app.InstallDate)
            }
            $reportContent | Out-File -LiteralPath $reportPath -Encoding UTF8            
        }
        '2' { # HTML
            $reportPath = Join-Path -Path $reportDir -ChildPath "$($reportBaseName).html"
            $htmlContent = Build-FullInventoryHtmlReport -InventoryData $inventoryData
            Set-Content -LiteralPath $reportPath -Value $htmlContent -Encoding UTF8
        }
        '3' { # CSV
            Write-Host (Get-AegisString 'inventory.generating_csv') -ForegroundColor Yellow
            $utf8Bom = [byte[]](0xEF, 0xBB, 0xBF)

            $csvColGroup  = Get-AegisString 'inventory.csv_col_group'
            $csvColItem   = Get-AegisString 'inventory.csv_col_item'
            $csvColDetail = Get-AegisString 'inventory.csv_col_detail'
            $csvColGpu    = Get-AegisString 'inventory.csv_col_gpu'
            $csvColInst   = Get-AegisString 'inventory.csv_col_instance'
            $csvColPhys   = Get-AegisString 'inventory.csv_col_phys_gpu'
            $csvColVramB  = Get-AegisString 'inventory.csv_col_vram_bytes'
            $csvColVram   = Get-AegisString 'inventory.csv_col_vram'
            $csvColSrc    = Get-AegisString 'inventory.csv_col_source'
            $csvColSum    = Get-AegisString 'inventory.csv_col_vram_sum'
            $csvColProd   = Get-AegisString 'inventory.csv_col_product'
            $csvColState  = Get-AegisString 'inventory.csv_col_state'
            $csvColRt     = Get-AegisString 'inventory.csv_col_realtime'
            $csvColSig    = Get-AegisString 'inventory.csv_col_signatures'
            $csvColNotice = Get-AegisString 'inventory.csv_col_notice'

            $csvEncoding = New-Object System.Text.UTF8Encoding($true)
            $serviceCsv = @((Get-AegisServiceRows $inventoryData) | Select-Object @{N=$csvColGroup;E={$_.Grupo}}, @{N=$csvColItem;E={$_.Concepto}}, @{N=$csvColDetail;E={$_.Detalle}} | ConvertTo-Csv -NoTypeInformation)
            [IO.File]::WriteAllLines((Join-Path $reportDir "${reportBaseName}_Ficha.csv"), [string[]]$serviceCsv, $csvEncoding)
            $gpuCsv = @(foreach ($gpu in $inventoryData.Hardware.GPU) {
                [PSCustomObject]@{
                    $csvColGpu   = $gpu.Name
                    $csvColInst  = $gpu.PNPDeviceID
                    $csvColPhys  = $gpu.IsPhysicalAdapter
                    $csvColVramB = $gpu.VRAM_Bytes
                    $csvColVram  = $gpu.VRAM_Display
                    $csvColSrc   = $gpu.VRAM_Source
                    $csvColSum   = $inventoryData.Hardware.VRAMTotalDisplay
                }
            })
            if (-not $gpuCsv.Count) {
                $gpuCsv = @([PSCustomObject]@{
                    $csvColGpu   = (Get-AegisString 'inventory.no_data_plural')
                    $csvColInst  = ''
                    $csvColPhys  = $null
                    $csvColVramB = $null
                    $csvColVram  = (Get-AegisString 'inventory.not_available')
                    $csvColSrc   = ''
                    $csvColSum   = $inventoryData.Hardware.VRAMTotalDisplay
                })
            }
            $avCsv = @($inventoryData.Security.Antivirus)
            if (-not $avCsv.Count) {
                $avCsv = @([PSCustomObject]@{ DisplayName=''; Estado=(Get-AegisString 'inventory.av_state_unverified'); TiempoReal=''; Firmas=''; Fuente='' })
            }
            $gpuLines = @($gpuCsv | ConvertTo-Csv -NoTypeInformation)
            $avLines = @($avCsv | Select-Object @{N=$csvColProd;E={$_.DisplayName}}, @{N=$csvColState;E={$_.Estado}}, @{N=$csvColRt;E={$_.TiempoReal}}, @{N=$csvColSig;E={$_.Firmas}}, @{N=$csvColSrc;E={$_.Fuente}}, @{
                N=$csvColNotice;E={$inventoryData.Security.AntivirusNotice}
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

    Write-Host (Get-AegisString 'inventory.report_generated' $reportPath) -ForegroundColor Green
    if ($formatChoice -ne '3') { 
        Start-Process -FilePath $reportPath
    } else {
        Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$reportDir`""
    }
    Read-Host ("`n" + (Get-AegisString 'common.press_enter_back'))
}

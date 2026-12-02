# --- CATALOGO CENTRAL DE AJUSTES DEL SISTMA ---
# Esta es la "fuente de la verdad" para todos los tweaks, ajustes de seguridad, privacidad y UI.
# Cada objeto define un ajuste, permitiendo que los menus y las acciones se generen dinamicamente.
$script:SystemTweaks = @(
    # --- Categoria: Rendimiento UI ---
    [PSCustomObject]@{
        Name           = "Eliminar Retraso Visual de Menus"
        Category       = "Rendimiento UI"
        Description    = "Hace que los menus del clic derecho aparezcan instantaneamente, eliminando la animacion de desvanecimiento para una sensacion de mayor rapidez."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Control Panel\Desktop"
        RegistryKey    = "MenuShowDelay"
        EnabledValue   = "0"
        DefaultValue   = "400"
        RegistryType   = "String"
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Retraso de Apps de Inicio"
        Category       = "Rendimiento UI"
        Description    = "Elimina una demora artificial que Windows aplica a los programas que inician con el sistema."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize"
        RegistryKey    = "StartupDelayInMSec"
        EnabledValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Session"
	},
    [PSCustomObject]@{
        Name           = "Desactivar Efectos de Transparencia (Mica y Acrylic)"
        Category       = "Rendimiento UI"
        Description    = "Desactiva las transparencias de la barra de tareas, menu Inicio y ventanas. Reduce carga real de GPU/DWM en graficas integradas, portatiles y escritorio remoto."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
        RegistryKey    = "EnableTransparency"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Activar Modo de Maximo Rendimiento Visual"
        Category       = "Rendimiento UI"
        Description    = "Desactiva animaciones, sombras y transparencias para priorizar la fluidez y velocidad del sistema sobre los efectos visuales. Ideal para equipos de bajos recursos o para minimizar distracciones."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = {
            # --- VALORES VERIFICADOS POR EL USUARIO APLICADOS A HKLM ---
            $basePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
            Set-ItemProperty -Path "$basePath\ControlAnimations" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\AnimateMinMax" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\TaskbarAnimations" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DWMAeroPeekEnabled" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\MenuAnimation" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\TooltipAnimation" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\SelectionFade" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DWMSaveThumbnailEnabled" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\CursorShadow" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ListviewShadow" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ThumbnailsOrIcon" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ListviewAlphaSelect" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DragFullWindows" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ComboBoxAnimation" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\FontSmoothing" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ListBoxSmoothScrolling" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DropShadow" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
        }
        DisableCommand = {
            # Restaura los valores por defecto de Windows para estas claves
            $basePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
            Set-ItemProperty -Path "$basePath\ControlAnimations" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\AnimateMinMax" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\TaskbarAnimations" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DWMAeroPeekEnabled" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\MenuAnimation" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\TooltipAnimation" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\SelectionFade" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DWMSaveThumbnailEnabled" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\CursorShadow" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ListviewShadow" -Name 'DefaultValue' -Value 0 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ThumbnailsOrIcon" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ListviewAlphaSelect" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DragFullWindows" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ComboBoxAnimation" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\FontSmoothing" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\ListBoxSmoothScrolling" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
            Set-ItemProperty -Path "$basePath\DropShadow" -Name 'DefaultValue' -Value 1 -Type 'DWord' -Force;
        }
        CheckCommand = {
            $basePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
    
            # Definimos los valores criticos esperados para considerar que esta "Activado"
            # Basado en tu EnableCommand
            $expectedValues = @{
                "ControlAnimations"       = 0
                "AnimateMinMax"           = 0
                "TaskbarAnimations"       = 0
                "DWMAeroPeekEnabled"      = 1
                "MenuAnimation"           = 0
                "TooltipAnimation"        = 0
                "SelectionFade"           = 0
                "DWMSaveThumbnailEnabled" = 0
                "CursorShadow"            = 1
                "ListviewShadow"          = 1
                "ThumbnailsOrIcon"        = 1
                "ListviewAlphaSelect"     = 1
                "DragFullWindows"         = 1
                "ComboBoxAnimation"       = 0
                "FontSmoothing"           = 1
                "ListBoxSmoothScrolling"  = 0
                "DropShadow"              = 0
            }

            $allMatch = $true
    
            foreach ($key in $expectedValues.Keys) {
                $current = (Get-ItemProperty -Path "$basePath\$key" -Name 'DefaultValue' -ErrorAction SilentlyContinue).DefaultValue
                if ($null -eq $current -or [int]$current -ne [int]$expectedValues[$key]) {
                        $allMatch = $false
                        break # Si uno falla, ya no es necesario seguir
                }
            }
    
            return $allMatch
        }
        RestartNeeded  = "Session"
    },

    # --- Categoria: Rendimiento del Sistema ---
    [PSCustomObject]@{
        Name           = "Priorizar Aplicacion en Primer Plano (CPU Boost)"
        Category       = "Rendimiento del Sistema"
        Description    = "Modifica el planificador de Windows para que la aplicacion que estas usando reciba mas potencia de la CPU (0x26 = 38), mejorando su capacidad de respuesta."
        Method         = "Registry"
        Hidden         = $true
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\PriorityControl"
        RegistryKey    = "Win32PrioritySeparation"
        EnabledValue   = 38
        DefaultValue   = 2
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Aceleracion del Raton"
        Category       = "Rendimiento del Sistema"
        Description    = "Configura el raton para una precision 1:1, eliminando la aceleracion de Windows."
        Method         = "Command"
        SnapshotCommand = {
            $mousePath = 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse'
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path=$mousePath; Name='MouseSpeed'},
                @{Path=$mousePath; Name='MouseThreshold1'},
                @{Path=$mousePath; Name='MouseThreshold2'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            # Desactivar aceleracion (Plano)
            # IMPORTANTE: Se fuerza el tipo 'String' para respetar el formato del registro
            Set-ItemProperty -Path 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse' -Name 'MouseSpeed' -Value "0" -Type String -Force
            Set-ItemProperty -Path 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse' -Name 'MouseThreshold1' -Value "0" -Type String -Force
            Set-ItemProperty -Path 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse' -Name 'MouseThreshold2' -Value "0" -Type String -Force
        }
        DisableCommand = {
            # Restaurar valores por defecto de Windows (Aceleracion Estandar)
            Set-ItemProperty -Path 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse' -Name 'MouseSpeed' -Value "1" -Type String -Force
            Set-ItemProperty -Path 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse' -Name 'MouseThreshold1' -Value "6" -Type String -Force
            Set-ItemProperty -Path 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse' -Name 'MouseThreshold2' -Value "10" -Type String -Force
        }
        CheckCommand   = {
            $props = Get-ItemProperty -Path 'Registry::HKEY_CURRENT_USER\Control Panel\Mouse' -ErrorAction SilentlyContinue
            if ($null -eq $props) { return $false }
        
            # Convertimos a entero para asegurar comparacion numerica segura
            $speed = [int]$props.MouseSpeed
            $thresh1 = [int]$props.MouseThreshold1
            $thresh2 = [int]$props.MouseThreshold2
        
            return ($speed -eq 0 -and $thresh1 -eq 0 -and $thresh2 -eq 0)
        }
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Desactivar VBS para Maximo Rendimiento en Juegos"
        Category       = "Rendimiento del Sistema"
        Description    = "Desactiva la seguridad basada en virtualizacion para ganar FPS. (Protegido: Detecta si usas WSL2/Docker/Sandbox y te advierte que dejaran de funcionar)."
        Method         = "Command"
        RiskLevel      = "High"
        Hidden         = $true
        EnableCommand  = {
            # 1. Deteccion de Conflictos (WSL2 / Virtual Machine Platform)
            $hasConflict = $false
            $conflictList = @()
            
            # Verificacion ligera de caracteristicas (evitamos cargar todo DISM si es posible)
            # Buscamos servicios clave de WSL/Hyper-V
            if (Get-Service "LxssManager" -ErrorAction SilentlyContinue) { 
                $conflictList += "Subsistema Linux (WSL2)"
                $hasConflict = $true
            }
            if ((Get-WindowsOptionalFeature -Online -FeatureName "Containers" -ErrorAction SilentlyContinue).State -eq 'Enabled') {
                $conflictList += "Docker / Contenedores"
                $hasConflict = $true
            }

            # 2. Advertencia si se detectan conflictos
            if ($hasConflict) {
                Add-Type -AssemblyName System.Windows.Forms
                $msg = "ADVERTENCIA: Se han detectado componentes activos de virtualizacion:`n`n - " + ($conflictList -join "`n - ") + "`n`nSi desactivas VBS, estas herramientas DEJARAN DE FUNCIONAR.`n¿Deseas continuar de todos modos para priorizar el rendimiento en juegos?"
                $warn = [System.Windows.Forms.MessageBox]::Show($msg, "Conflicto de Virtualizacion", [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
                
                if ($warn -ne 'Yes') {
                    Write-Warning "Operacion cancelada para proteger WSL/Docker."
                    throw 'AEGIS_CANCELLED'
                }
            }

            # 3. Ejecucion
            Invoke-AegisNativeProcess -FilePath 'bcdedit.exe' -ArgumentList @('/set','hypervisorlaunchtype','off') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
            Write-Host "VBS desactivado. Reinicia para ganar rendimiento." -ForegroundColor Green
        }
        DisableCommand = { 
            Invoke-AegisNativeProcess -FilePath 'bcdedit.exe' -ArgumentList @('/set','hypervisorlaunchtype','Auto') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
            Write-Host "VBS/Hipervisor reactivado (Auto). Reinicia para recuperar WSL/Docker." -ForegroundColor Green
        }
        CheckCommand   = {
			$result = Invoke-AegisNativeProcess -FilePath 'bcdedit.exe' -ArgumentList @('/enum','{current}') -TimeoutSeconds 60 -ValidExitCodes @(0)
		    return ($result.StdOut -match '(?im)^hypervisorlaunchtype\s+Off\s*$')
		}
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Deshabilitar Barra de Juegos y DVR (Completo)"
        Category       = "Rendimiento del Sistema"
        Description    = "Desactiva globalmente la Xbox Game Bar y la grabacion en segundo plano (DVR) aplicando ajustes de usuario y directivas de sistema. Libera recursos, mejora los FPS y evita que se reactive."
        Method         = "Command"
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_CURRENT_USER\System\GameConfigStore'; Name='GameDVR_Enabled'},
                @{Path='Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name='AppCaptureEnabled'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name='AllowGameDVR'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            # 1. Ajustes de Usuario (HKCU)
            $gameConfigPath = "Registry::HKEY_CURRENT_USER\System\GameConfigStore"
            $gameDvrPath = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\GameDVR"
            if (-not (Test-Path $gameConfigPath)) { New-Item -Path $gameConfigPath -Force | Out-Null }
            if (-not (Test-Path $gameDvrPath)) { New-Item -Path $gameDvrPath -Force | Out-Null }
            Set-ItemProperty -Path $gameConfigPath -Name "GameDVR_Enabled" -Value 0 -Type DWord -Force -ErrorAction Stop
            Set-ItemProperty -Path $gameDvrPath -Name "AppCaptureEnabled" -Value 0 -Type DWord -Force -ErrorAction Stop
            
            # 2. Directiva de Maquina (HKLM) - GPO
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\GameDVR"
            if (-not (Test-Path $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
            Set-ItemProperty -Path $policyPath -Name "AllowGameDVR" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            # 1. Restaurar Ajustes de Usuario
            Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\System\GameConfigStore" -Name "GameDVR_Enabled" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\GameDVR" -Name "AppCaptureEnabled" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
            
            # 2. Eliminar Directiva de Maquina
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\GameDVR"
            if (Test-Path $policyPath) {
                Remove-ItemProperty -Path $policyPath -Name "AllowGameDVR" -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            # Verifica que tanto la configuracion de usuario como la directiva esten aplicadas
            $userVal = (Get-ItemProperty -Path "Registry::HKEY_CURRENT_USER\System\GameConfigStore" -Name "GameDVR_Enabled" -ErrorAction SilentlyContinue).GameDVR_Enabled
            $policyVal = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\GameDVR" -Name "AllowGameDVR" -ErrorAction SilentlyContinue).AllowGameDVR
            
            # Si ambos son 0 (o la politica existe y es 0), consideramos que esta activado el tweak
            return ($userVal -eq 0 -and $policyVal -eq 0)
        }
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Activar Plan de Energia de Maximo Rendimiento Definitivo"
        Category       = "Rendimiento del Sistema"
        Description    = "Activa el plan 'Ultimate Performance'. ADVERTENCIA: En portatiles puede causar alto consumo de bateria y calor excesivo."
        Method         = "Command"
        RiskLevel      = "High"
        SnapshotCommand = {
            $result = Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/getactivescheme') -TimeoutSeconds 30 -ValidExitCodes @(0)
            if ($result.StdOut -notmatch '(?i)\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b') { throw 'No se pudo identificar el plan de energia activo.' }
            [ordered]@{ ActiveScheme=$matches[0] }
        }
        RestoreCommand = {
            param($snapshot)
            $scheme = [string]$snapshot.ActiveScheme
            if ($scheme -notmatch '^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$') { throw 'GUID de energia no valido en el respaldo.' }
            Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/setactive',$scheme) -TimeoutSeconds 30 -ValidExitCodes @(0) | Out-Null
        }
        EnableCommand  = {
            # --- PROTECCIoN PARA PORTaTILES ---
            $isPortable = $false
            try {
                # Metodo 1: Bateria
                if (Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue) { $isPortable = $true }
                
                # Metodo 2: Chasis (Tipos 8, 9, 10, 14, etc. son portatiles)
                $chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
                if ($chassis.ChassisTypes -match '^(8|9|10|11|12|14|30|31|32)$') { $isPortable = $true }
            } catch {}

            if ($isPortable) {
                # Requiere cargar WinForms si no esta cargado (normalmente ya lo esta por el menu padre)
                Add-Type -AssemblyName System.Windows.Forms
                $msg = "Se ha detectado que este equipo es un PORTaTIL.`n`nActivar el modo 'Maximo Rendimiento' impedira que el procesador reduzca su velocidad, lo que causara:`n- Drenaje rapido de bateria.`n- Mayor temperatura (riesgo en mochilas).`n`n¿Estas seguro de querer activarlo?"
                $warn = [System.Windows.Forms.MessageBox]::Show($msg, "Advertencia de Energia", [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
                
                if ($warn -ne 'Yes') { 
                    Write-Warning "Activacion cancelada por el usuario (Proteccion de Portatil)."
                    throw 'AEGIS_CANCELLED'
                }
            }

            # Localizar un plan de Maximo Rendimiento existente o duplicar la plantilla
            $ultimateTemplateGuid = "e9a42b02-d5df-448d-aa00-03f14749eb61"
            $listResult = Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/list') -TimeoutSeconds 30 -ValidExitCodes @(0)
            $targetGuid = $null
            foreach ($schemeLine in @($listResult.StdOut -split "`r?`n")) {
                if ($schemeLine -match '(?i)([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\s+\(([^)]+)\)') {
                    $guidCandidate = $matches[1]
                    $schemeName = $matches[2]
                    if ($guidCandidate -ieq $ultimateTemplateGuid -or $schemeName -match '(?i)Ultimate Performance|M[aá]ximo rendimiento|Rendimiento definitivo') {
                        $targetGuid = $guidCandidate
                        break
                    }
                }
            }
            if (-not $targetGuid) {
                $dupResult = Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/duplicatescheme', $ultimateTemplateGuid) -TimeoutSeconds 30 -ValidExitCodes @(0)
                if ($dupResult.StdOut -match '(?i)\b([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\b') {
                    $targetGuid = $matches[1]
                } else {
                    throw "No se pudo obtener el GUID del nuevo plan de Maximo Rendimiento."
                }
            }
            Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/setactive', $targetGuid) -TimeoutSeconds 30 -ValidExitCodes @(0) | Out-Null
            Write-Host "Plan de Maximo Rendimiento Activado ($targetGuid)."
        }
        DisableCommand = {
            # Volver a Equilibrado (Balanced)
            $balancedPlanGuid = "381b4222-f694-41f0-9685-ff5bb260df2e"
            Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/setactive',$balancedPlanGuid) -TimeoutSeconds 30 -ValidExitCodes @(0) | Out-Null
            Write-Host "Restaurado a Plan Equilibrado."
        }
        CheckCommand   = {
            $ultimateTemplateGuid = "e9a42b02-d5df-448d-aa00-03f14749eb61"
            $activeScheme = Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/getactivescheme') -TimeoutSeconds 30 -ValidExitCodes @(0)
            return ($activeScheme.StdOut -match [regex]::Escape($ultimateTemplateGuid) -or
                    $activeScheme.StdOut -match '(?i)\((Ultimate Performance|M[aá]ximo rendimiento|Rendimiento definitivo)\)')
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Optimizar Uso de Memoria del Sistema de Archivos (NtfsMemoryUsage)"
        Category       = "Rendimiento del Sistema"
        Description    = "Aumenta la memoria cache para operaciones de archivos (NTFS), acelerando la lectura/escritura en disco. (Protegido: Solo se activa si detecta 8 GB de RAM o mas)."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = {
            # 1. Obtener Memoria Total en GB (Redondeado)
            $totalRamBytes = (Get-CimInstance -ClassName Win32_ComputerSystem).TotalPhysicalMemory
            $totalRamGB = [math]::Round($totalRamBytes / 1GB)

            # 2. Condicion de Seguridad: Minimo 8 GB requeridos
            if ($totalRamGB -lt 8) {
                Write-Warning "Este ajuste requiere al menos 8 GB de RAM para ser seguro."
                Write-Warning "Tu sistema tiene ${totalRamGB} GB. Activar esto podria ralentizar tu PC al agotar la memoria."
                Write-Warning "No se aplicaron cambios."
                throw 'AEGIS_CANCELLED'
            }

            # 3. Aplicar el ajuste si cumple la condicion
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\FileSystem" -Name "NtfsMemoryUsage" -Value 2 -Type DWord -Force
            Write-Host "Optimizacion de memoria NTFS activada (Sistema con ${totalRamGB} GB de RAM)." -ForegroundColor Green
        }
        DisableCommand = {
            # Restaurar valor por defecto (1)
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\FileSystem" -Name "NtfsMemoryUsage" -Value 1 -Type DWord -Force
            Write-Host "Restaurado a la configuracion estandar de Windows (Valor: 1)." -ForegroundColor Gray
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\FileSystem" -Name "NtfsMemoryUsage" -ErrorAction SilentlyContinue).NtfsMemoryUsage
            return ($val -eq 2)
        }
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Optimizar Administracion de Memoria (Kernel en RAM)"
        Category       = "Rendimiento del Sistema"
        Description    = "Obliga a Windows a mantener el nucleo del sistema y los drivers en la memoria RAM (mas rapida) en lugar de moverlos al disco duro. Reduce micro-cortes (stuttering). (Protegido: Requiere 8 GB+ RAM)."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = {
            # 1. Protección de Hardware (Mínimo 8 GB de RAM física)
            $ramInfo = Get-CimInstance -ClassName Win32_ComputerSystem
            $totalRamGB = [math]::Round($ramInfo.TotalPhysicalMemory / 1GB)

            if ($totalRamGB -lt 8) {
                Write-Warning "Tu sistema tiene $totalRamGB GB de RAM. Se requieren 8 GB+ para forzar el Kernel en RAM."
                Write-Warning "Ajuste omitido para evitar inestabilidad."
                throw 'AEGIS_CANCELLED'
            }

            $memPath = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"
            if (-not (Test-Path $memPath)) { New-Item -Path $memPath -Force | Out-Null }

            # 2. DisablePagingExecutive = 1 (Kernel en RAM)
            Set-ItemProperty -Path $memPath -Name "DisablePagingExecutive" -Value 1 -Type DWord -Force
            
            # 3. LargeSystemCache = 0 (Optimizar para Programas/Juegos, NO para Servidor)
            # Esto asegura que la RAM se use para tus apps y no se desperdicie en caché de archivos excesiva.
            Set-ItemProperty -Path $memPath -Name "LargeSystemCache" -Value 0 -Type DWord -Force

            Write-Host "Gestion de memoria optimizada (Kernel en RAM activo)." -ForegroundColor Green
        }
        DisableCommand = {
            $memPath = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"
            
            # Restaurar valores por defecto de Windows
            # DisablePagingExecutive = 0 (Permitir paginación si falta RAM)
            Set-ItemProperty -Path $memPath -Name "DisablePagingExecutive" -Value 0 -Type DWord -Force
            # LargeSystemCache = 0 (Valor estándar para Desktop)
            Set-ItemProperty -Path $memPath -Name "LargeSystemCache" -Value 0 -Type DWord -Force
        }
        CheckCommand   = {
            $memPath = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"
            $paging = (Get-ItemProperty -Path $memPath -Name "DisablePagingExecutive" -ErrorAction SilentlyContinue).DisablePagingExecutive
            
            # Consideramos activado solo si el Kernel está forzado en RAM (1)
            return ($paging -eq 1)
        }
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Reducir Tiempo de Espera del Menu de Arranque"
        Category       = "Rendimiento del Sistema"
        Description    = "Reduce el tiempo de espera del menu de arranque (si aparece) de 30 a 10 segundos, acelerando el inicio."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = { Invoke-AegisNativeProcess -FilePath 'bcdedit.exe' -ArgumentList @('/timeout','10') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null }
        DisableCommand = { Invoke-AegisNativeProcess -FilePath 'bcdedit.exe' -ArgumentList @('/timeout','30') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null }
        CheckCommand   = {
            $result = Invoke-AegisNativeProcess -FilePath 'bcdedit.exe' -ArgumentList @('/enum','{bootmgr}') -TimeoutSeconds 60 -ValidExitCodes @(0)
            $match = [regex]::Match($result.StdOut, '(?im)^\s*timeout\s+(\d+)\s*$')
            return ($match.Success -and $match.Groups[1].Value -eq '10')
        }
        RestartNeeded  = "Reboot" 
    },
    [PSCustomObject]@{
        Name           = "Limitar Uso de CPU de Windows Defender al 25% (Directiva)"
        Category       = "Rendimiento del Sistema"
        Description    = "Establece un limite maximo del 25% de uso de CPU para los analisis de Windows Defender, reduciendo el impacto en el rendimiento."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows Defender\Scan"
        RegistryKey    = "AvgCPULoadFactor"
        EnabledValue   = 25
        DefaultValue   = 50
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Mostrar Informacion Detallada en Pantalla Azul (BSOD)"
        Category       = "Rendimiento del Sistema"
        Description    = "Configura las pantallas azules de error (BSOD) para que muestren informacion tecnica detallada en lugar de la cara triste."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\System\CurrentControlSet\Control\CrashControl"
        RegistryKey    = "DisplayParameters"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Deshabilitar Hibernacion (Elimina hiberfil.sys)"
        Category       = "Rendimiento del Sistema"
        Description    = "Desactiva la hibernacion y elimina el archivo hiberfil.sys para liberar espacio (~tamaño de RAM). (Protegido: Advierte si detecta que es un portatil)."
        Method         = "Command"
        EnableCommand  = {
            # 1. Deteccion de Portatil (Bateria o Chasis)
            $isPortable = $false
            try {
                if (Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue) { $isPortable = $true }
                $chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
                # Tipos de chasis moviles: 8=Portable, 9=Laptop, 10=Notebook, etc.
                if ($chassis.ChassisTypes -match '^(8|9|10|11|12|14|30|31|32)$') { $isPortable = $true }
            } catch {}

            # 2. Valla de Seguridad para Portatiles
            if ($isPortable) {
                Add-Type -AssemblyName System.Windows.Forms
                $msg = "Se ha detectado que este equipo es un PORTATIL.`n`nDesactivar la hibernacion eliminara la funcion de 'Hibernar en Bateria Critica'.`nSi la bateria se agota durante la suspension, perderas los datos no guardados.`n`n¿Estas seguro de querer desactivarla para liberar espacio?"
                $warn = [System.Windows.Forms.MessageBox]::Show($msg, "Advertencia de Seguridad", [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
                
                if ($warn -ne 'Yes') { 
                    Write-Warning "Operacion cancelada por el usuario (Proteccion de Portatil)."
                    throw 'AEGIS_CANCELLED'
                }
            }

            # 3. Ejecucion (Si es escritorio o el usuario acepto el riesgo)
            Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/hibernate','off') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
            Write-Host "Hibernacion desactivada y hiberfil.sys eliminado." -ForegroundColor Green
        }
        DisableCommand = { 
            Invoke-AegisNativeProcess -FilePath 'powercfg.exe' -ArgumentList @('/hibernate','on') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
            Write-Host "Hibernacion reactivada." -ForegroundColor Green
        }
        CheckCommand   = {
            $status = Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power" -Name "HibernateEnabled" -ErrorAction SilentlyContinue
            return ($null -ne $status -and $status.HibernateEnabled -eq 0)
        }
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Reducir Latencia del Sistema (Gaming/Audio)"
        Category       = "Rendimiento del Sistema"
        Description    = "Ajusta el programador de tareas para que los procesos en segundo plano no interfieran con las aplicaciones en tiempo real, reduciendo el lag en juegos y audio."
        Method         = "Registry"
        Hidden         = $true
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile"
        RegistryKey    = "SystemResponsiveness"
        EnabledValue   = 10
        DefaultValue   = 20
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Desactivar Inicio Rapido (Fast Startup)"
        Category       = "Rendimiento del Sistema"
        Description    = "Realiza un apagado completo en lugar de una hibernacion hibrida. Soluciona problemas de drivers, actualizaciones fallidas y acceso a BIOS, a costa de unos segundos mas al arrancar."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Power"
        RegistryKey    = "HiberbootEnabled"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Acelerar Apagado del Sistema (Kill Services)"
        Category       = "Rendimiento del Sistema"
        Description    = "Reduce el tiempo que Windows espera a que los servicios se detengan antes de forzar el apagado (de 5000ms a 2000ms)."
        Method         = "Registry"
        Hidden         = $true
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control"
        RegistryKey    = "WaitToKillServiceTimeout"
        EnabledValue   = "2000"
        DefaultValue   = "5000"
        RegistryType   = "String"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Aumentar Cache de Iconos (Carga mas rapida)"
        Category       = "Rendimiento del Sistema"
        Description    = "Aumenta el tamaño de la cache de iconos a 4MB. Evita que el Explorador tenga que reconstruir iconos frecuentemente, acelerando la navegacion por carpetas."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer"
        RegistryKey    = "MaxCachedIcons"
        EnabledValue   = "4096"
        DefaultValue   = "500" # Valor tipico por defecto
        RegistryType   = "String"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Habilitar Programacion de GPU Acelerada por Hardware (HAGS)"
        Category       = "Rendimiento del Sistema"
        Description    = "Permite que la tarjeta grafica gestione su propia memoria, reduciendo latencia. (Protegido: Requiere Windows 10 v2004+ y drivers compatibles)."
        Method         = "Registry"
        MinimumBuild   = 19041
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\GraphicsDrivers"
        RegistryKey    = "HwSchMode"
        EnabledValue   = 2
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Deshabilitar Creacion de Nombres Cortos (8.3)"
        Category       = "Rendimiento del Sistema"
        Description    = "Mejora el rendimiento de escritura en NTFS al dejar de crear nombres compatibles con MS-DOS (ej. ARCHIV~1.TXT). Recomendado si no usas software de 16-bits."
        Method         = "Command"
        RiskLevel      = "High"
        Hidden         = $true
        EnableCommand  = { fsutil behavior set disable8dot3 1 }
        DisableCommand = { fsutil behavior set disable8dot3 0 }
        CheckCommand   = { 
            # Verificacion directa en el registro en lugar de leer texto de consola
            $regVal = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" -Name "NtfsDisable8dot3NameCreation" -ErrorAction SilentlyContinue).NtfsDisable8dot3NameCreation
            # 1 significa deshabilitado
            return ($regVal -eq 1)
        }
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Acelerar Indexacion de Busqueda (Desactivar Backoff)"
        Category       = "Rendimiento del Sistema"
        Description    = "Obliga al indexador de Windows a trabajar a maxima velocidad (sin pausas) incluso si estas usando el PC. Garantiza que los archivos nuevos aparezcan en la busqueda al instante. (Puede aumentar el uso de CPU durante la indexacion)."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
        RegistryKey    = "DisableBackoff"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Forzar Modo de Busqueda Clasico (Maximo Rendimiento)"
        Category       = "Rendimiento del Sistema"
        Description    = "Desactiva el indexado 'Mejorado' (que escanea todo el disco y ralentiza la busqueda). Fuerza el modo 'Clasico' que solo indexa bibliotecas y escritorio, resultando en una base de datos mas ligera y busquedas instantaneas."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows Search"
        RegistryKey    = "EnableEnhancedSearchMode"
        EnabledValue   = 0  # 0 = Clasico (Rapido), 1 = Mejorado (Lento)
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Activar Modo de Juego de Windows (Game Mode)"
        Category       = "Rendimiento del Sistema"
        Description    = "Habilita el Modo de Juego oficial de Windows para estabilizar tiempos de fotograma (1% lows) y pausar actualizaciones/notificaciones durante sesiones de juego."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\GameBar"
        RegistryKey    = "AutoGameModeEnabled"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Habilitar Optimizaciones para Juegos en Ventana (Baja Latencia)"
        Category       = "Rendimiento del Sistema"
        Description    = "Activa el modelo Flip para juegos DX10/DX11 en modo ventana sin bordes, reduciendo la latencia de entrada y habilitando VRR/Auto HDR (Windows 11 22H2-26H2)."
        Method         = "Command"
        MinimumBuild   = 22621
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_CURRENT_USER\Software\Microsoft\DirectX\UserGpuPreferences'; Name='DirectXUserGlobalSettings'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $dxPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\DirectX\UserGpuPreferences'
            if (-not (Test-Path -LiteralPath $dxPath)) { New-Item -Path $dxPath -Force | Out-Null }
            $current = [string](Get-ItemProperty -LiteralPath $dxPath -Name 'DirectXUserGlobalSettings' -ErrorAction SilentlyContinue).DirectXUserGlobalSettings
            $parts = @($current -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and $_ -notmatch '(?i)^SwapEffectUpgradeEnable=' })
            $parts += 'SwapEffectUpgradeEnable=1'
            $newVal = ($parts -join ';') + ';'
            Set-ItemProperty -LiteralPath $dxPath -Name 'DirectXUserGlobalSettings' -Value $newVal -Type String -Force
        }
        DisableCommand = {
            $dxPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\DirectX\UserGpuPreferences'
            if (Test-Path -LiteralPath $dxPath) {
                $current = [string](Get-ItemProperty -LiteralPath $dxPath -Name 'DirectXUserGlobalSettings' -ErrorAction SilentlyContinue).DirectXUserGlobalSettings
                $parts = @($current -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and $_ -notmatch '(?i)^SwapEffectUpgradeEnable=' })
                $parts += 'SwapEffectUpgradeEnable=0'
                $newVal = ($parts -join ';') + ';'
                Set-ItemProperty -LiteralPath $dxPath -Name 'DirectXUserGlobalSettings' -Value $newVal -Type String -Force
            }
        }
        CheckCommand   = {
            $current = [string](Get-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Microsoft\DirectX\UserGpuPreferences' -Name 'DirectXUserGlobalSettings' -ErrorAction SilentlyContinue).DirectXUserGlobalSettings
            return ($current -match '(?i)(^|;)SwapEffectUpgradeEnable=1(;|$)')
        }
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Limitacion de Energia (Power Throttling)"
        Category       = "Rendimiento del Sistema"
        Description    = "Desactiva el estrangulamiento energetico de hilos en segundo plano y CPUs hibridas para reducir micro-cortes en escritorio/gaming. (Protegido: Advierte en portatiles)."
        Method         = "Command"
        RiskLevel      = "High"
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name='PowerThrottlingOff'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $isPortable = $false
            try {
                if (Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue) { $isPortable = $true }
                $chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
                if ($chassis.ChassisTypes -match '^(8|9|10|11|12|14|30|31|32)$') { $isPortable = $true }
            } catch {}
            if ($isPortable) {
                Add-Type -AssemblyName System.Windows.Forms
                $msg = "Se ha detectado que este equipo es un PORTATIL.`n`nDesactivar Power Throttling aumentara el consumo de bateria y temperatura.`n¿Deseas continuar de todos modos?"
                if ([System.Windows.Forms.MessageBox]::Show($msg, "Advertencia de Energia", [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning) -ne 'Yes') {
                    throw 'AEGIS_CANCELLED'
                }
            }
            $ptPath = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'
            if (-not (Test-Path -LiteralPath $ptPath)) { New-Item -Path $ptPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $ptPath -Name 'PowerThrottlingOff' -Value 1 -Type DWord -Force
        }
        DisableCommand = {
            $ptPath = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'
            if (Test-Path -LiteralPath $ptPath) {
                Set-ItemProperty -LiteralPath $ptPath -Name 'PowerThrottlingOff' -Value 0 -Type DWord -Force
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' -Name 'PowerThrottlingOff' -ErrorAction SilentlyContinue).PowerThrottlingOff
            return ($val -eq 1)
        }
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Actualizacion de Ultimo Acceso en NTFS (Ahorro SSD)"
        Category       = "Rendimiento del Sistema"
        Description    = "Impide que NTFS escriba la fecha de 'Ultimo acceso' cada vez que se lee un archivo. Reduce escrituras innecesarias en SSD y mejora la velocidad en carpetas grandes."
        Method         = "Command"
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsDisableLastAccessUpdate'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            Invoke-AegisNativeProcess -FilePath 'fsutil.exe' -ArgumentList @('behavior','set','disablelastaccess','1') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
        }
        DisableCommand = {
            # 2 = Administrado por el sistema (comportamiento estandar de Windows 10/11)
            Invoke-AegisNativeProcess -FilePath 'fsutil.exe' -ArgumentList @('behavior','set','disablelastaccess','2') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'NtfsDisableLastAccessUpdate' -ErrorAction SilentlyContinue).NtfsDisableLastAccessUpdate
            if ($null -eq $val) { return $false }
            return (([int64]$val -band 3) -eq 1)
        }
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Almacenamiento Reservado de Windows (Recupera espacio variable)"
        Category       = "Rendimiento del Sistema"
        Description    = "Desactiva la reserva de espacio que Windows utiliza para facilitar las actualizaciones. El espacio recuperable varia segun el equipo y no necesariamente se libera de inmediato. ADVERTENCIA: las actualizaciones pueden requerir mas espacio libre; conserva margen suficiente y vuelve a activar la reserva si el equipo empieza a quedarse sin espacio."
        Method         = "Command"
        MinimumBuild   = 19041
        RiskLevel      = "High"
        SnapshotCommand = {
            $currentReservedState = Get-AegisReservedStorageState
            [ordered]@{ State = $currentReservedState }
        }
        RestoreCommand = {
            param($snapshot)
            if (-not $snapshot -or [string]$snapshot.State -notin @('Enabled', 'Disabled')) {
                throw 'El respaldo no contiene un estado valido de Almacenamiento Reservado; se cancela la restauracion para evitar cambios a ciegas.'
            }
            Set-AegisReservedStorageState -State ([string]$snapshot.State)
        }
        EnableCommand  = {
            # Enable en Aegis significa aplicar el ajuste: desactivar la reserva.
            Set-AegisReservedStorageState -State 'Disabled'
        }
        DisableCommand = {
            # Deshacer el ajuste vuelve a habilitar el almacenamiento reservado.
            Set-AegisReservedStorageState -State 'Enabled'
        }
        CheckCommand   = {
            $currentReservedState = Get-AegisReservedStorageState
            return ($currentReservedState -eq 'Disabled')
        }
        RestartNeeded  = "Reboot"
    },

	# --- Categoria: Windows 11 UI y Nuevas Funciones ---
    [PSCustomObject]@{
        Name           = "Deshabilitar integracion de Windows Copilot"
        Category       = "Windows 11 UI"
        Description    = "Desactiva y bloquea la integracion de Windows Copilot mediante directivas oficiales (compatible con Windows 11 22H2 hasta 26H2), de forma completamente reversible."
        Method         = "Command"
        MinimumBuild   = 22000
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='RemoveMicrosoftCopilotApp'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='RemoveMicrosoftCopilotApp'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $paths = @(
                'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsCopilot',
                'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot',
                'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
            )
            foreach ($p in $paths) { if (-not (Test-Path -LiteralPath $p)) { New-Item -Path $p -Force | Out-Null } }
            Set-ItemProperty -LiteralPath $paths[0] -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $paths[1] -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $paths[1] -Name 'RemoveMicrosoftCopilotApp' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $paths[2] -Name 'RemoveMicrosoftCopilotApp' -Value 1 -Type DWord -Force
        }
        DisableCommand = {
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' -Name 'RemoveMicrosoftCopilotApp' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'RemoveMicrosoftCopilotApp' -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $v1 = (Get-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -ErrorAction SilentlyContinue).TurnOffWindowsCopilot
            $v2 = (Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' -Name 'RemoveMicrosoftCopilotApp' -ErrorAction SilentlyContinue).RemoveMicrosoftCopilotApp
            return ($v1 -eq 1 -and $v2 -eq 1)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Alineacion Clasica de Barra de Tareas (Izquierda)"
        Category       = "Windows 11 UI"
        Description    = "Mueve el boton de Inicio y los iconos a la izquierda, restaurando el flujo de trabajo clasico. (Solo aplica en Windows 11)."
        Method         = "Command"
        MinimumBuild   = 22000
        EnableCommand  = {
            $currentBuild = [Environment]::OSVersion.Version.Build
            if ($currentBuild -lt 22000) {
                Write-Warning "Este ajuste es exclusivo para Windows 11."
                throw 'AEGIS_CANCELLED'
            }
            Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarAl" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            if ([Environment]::OSVersion.Version.Build -ge 22000) {
                Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarAl" -Value 1 -Type DWord -Force
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarAl" -ErrorAction SilentlyContinue).TaskbarAl
            return ($val -eq 0)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Ocultar Icono de Chat/Teams en Barra de Tareas"
        Category       = "Windows 11 UI"
        Description    = "Elimina el icono de Chat (Teams personal) de la barra de tareas usando la directiva de sistema moderna (compatible con 23H2 hasta 26H2)."
        Method         = "Command"
        MinimumBuild   = 22000
        EnableCommand  = {
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Chat"
            if (-not (Test-Path $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
            
            # ChatIcon = 3 (Deshabilitado por política)
            Set-ItemProperty -Path $policyPath -Name "ChatIcon" -Value 3 -Type DWord -Force
        }
        DisableCommand = {
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Chat"
            if (Test-Path $policyPath) {
                Remove-ItemProperty -Path $policyPath -Name "ChatIcon" -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Chat" -Name "ChatIcon" -ErrorAction SilentlyContinue).ChatIcon
            return ($val -eq 3)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Publicidad en Menu Inicio (Iris)"
        Category       = "Windows 11 UI"
        Description    = "Evita que aparezcan recomendaciones promocionadas, consejos y accesos directos no solicitados en el menu de Inicio."
        Method         = "Registry"
        MinimumBuild   = 22000
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "Start_IrisRecommendations"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Search Highlights (Dibujos en Busqueda)"
        Category       = "Windows 11 UI"
        Description    = "Elimina los iconos animados, doodles de Bing y contenido sugerido del cuadro de busqueda en la barra de tareas y el menu inicio. Limpia la interfaz y evita conexiones innecesarias."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
        RegistryKey    = "EnableSearchHighlights"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
	[PSCustomObject]@{
        Name           = "Desactivar Boton Copilot y Barra Lateral en Edge (Definitivo)"
        Category       = "Windows 11 UI"
        Description    = "Desactiva la IA de Copilot en Edge, oculta el botón de Bing/Copilot y bloquea la barra lateral contenedora."
        Method         = "Command"
        EnableCommand  = {
            $edgePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            if (-not (Test-Path $edgePath)) { New-Item -Path $edgePath -Force | Out-Null }

            # Apagar funciones de IA y Barra Lateral
            Set-ItemProperty -Path $edgePath -Name "EdgeCopilotEnabled" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $edgePath -Name "HubsSidebarEnabled" -Value 0 -Type DWord -Force
            
            # Ocultar botones específicos (Crítico para versiones v139+)
            Set-ItemProperty -Path $edgePath -Name "ShowCopilotButton" -Value 0 -Type DWord -Force 
            Set-ItemProperty -Path $edgePath -Name "Microsoft365CopilotChatIconEnabled" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $edgePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            if (Test-Path $edgePath) {
                Remove-ItemProperty -Path $edgePath -Name "EdgeCopilotEnabled" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $edgePath -Name "HubsSidebarEnabled" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $edgePath -Name "ShowCopilotButton" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $edgePath -Name "Microsoft365CopilotChatIconEnabled" -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge" -Name "EdgeCopilotEnabled" -ErrorAction SilentlyContinue).EdgeCopilotEnabled
            return ($val -eq 0)
        }
        RestartNeeded  = "None"
    },
	[PSCustomObject]@{
        Name           = "Eliminar Seccion 'Recomendado' del Menu Inicio"
        Category       = "Windows 11 UI"
        Description    = "Elimina la lista de archivos recientes y aplicaciones nuevas del Menu Inicio, dejandolo mas limpio. (Efectivo en W11 SE/Pro/Enterprise)."
        Method         = "Command"
        MinimumBuild   = 22000
        EnableCommand  = {
            $path = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer"
            if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
            Set-ItemProperty -Path $path -Name "HideRecommendedSection" -Value 1 -Type DWord -Force
        }
        DisableCommand = {
            $path = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer"
            if (Test-Path $path) { Remove-ItemProperty -Path $path -Name "HideRecommendedSection" -Force -ErrorAction SilentlyContinue }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer" -Name "HideRecommendedSection" -ErrorAction SilentlyContinue).HideRecommendedSection
            return ($val -eq 1)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Activar Vista Compacta en el Explorador de Archivos"
        Category       = "Windows 11 UI"
        Description    = "Reduce el espaciado inflado entre filas y elementos del Explorador de Windows 11, mostrando mas archivos en pantalla."
        Method         = "Registry"
        MinimumBuild   = 22000
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "UseCompactMode"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Ocultar 'Galeria' del Panel de Navegacion del Explorador"
        Category       = "Windows 11 UI"
        Description    = "Quita el acceso 'Galeria' de la barra lateral del Explorador de Windows 11 (23H2 hasta 26H2) sin afectar tus archivos de imagenes."
        Method         = "Command"
        MinimumBuild   = 22621
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_CURRENT_USER\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name='System.IsPinnedToNameSpaceTree'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $galPath = 'Registry::HKEY_CURRENT_USER\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'
            if (-not (Test-Path -LiteralPath $galPath)) { New-Item -Path $galPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $galPath -Name 'System.IsPinnedToNameSpaceTree' -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $galPath = 'Registry::HKEY_CURRENT_USER\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'
            if (Test-Path -LiteralPath $galPath) {
                Set-ItemProperty -LiteralPath $galPath -Name 'System.IsPinnedToNameSpaceTree' -Value 1 -Type DWord -Force
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}' -Name 'System.IsPinnedToNameSpaceTree' -ErrorAction SilentlyContinue).'System.IsPinnedToNameSpaceTree'
            return ($val -eq 0)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Ocultar Notificaciones de Cuenta Microsoft en Menu Inicio"
        Category       = "Windows 11 UI"
        Description    = "Elimina los avisos promocionales, recordatorios de OneDrive/respaldo e insignias en el perfil de usuario del Menu Inicio (Windows 11 23H2-26H2)."
        Method         = "Registry"
        MinimumBuild   = 22621
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "Start_AccountNotifications"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Ocultar Panel de Enlace Movil (Phone Link) en Menu Inicio"
        Category       = "Windows 11 UI"
        Description    = "Oculta el panel lateral de dispositivos moviles incrustado en el Menu Inicio de Windows 11 (24H2-26H2)."
        Method         = "Registry"
        MinimumBuild   = 22621
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start"
        RegistryKey    = "RightCompanionToggledOpen"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar 'Click to Do' (IA en Pantalla - 24H2 a 26H2)"
        Category       = "Windows 11 UI"
        Description    = "Desactiva la funcion de analisis de texto/imagenes en pantalla 'Click to Do' mediante directivas oficiales de Windows AI (Windows 11 24H2-26H2)."
        Method         = "Command"
        MinimumBuild   = 26100
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'},
                @{Path='Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $lmPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
            $cuPath = 'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsAI'
            if (-not (Test-Path -LiteralPath $lmPath)) { New-Item -Path $lmPath -Force | Out-Null }
            if (-not (Test-Path -LiteralPath $cuPath)) { New-Item -Path $cuPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $lmPath -Name 'DisableClickToDo' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $cuPath -Name 'DisableClickToDo' -Value 1 -Type DWord -Force
        }
        DisableCommand = {
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableClickToDo' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableClickToDo' -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $vLm = (Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableClickToDo' -ErrorAction SilentlyContinue).DisableClickToDo
            $vCu = (Get-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableClickToDo' -ErrorAction SilentlyContinue).DisableClickToDo
            return ($vLm -eq 1 -and $vCu -eq 1)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Funciones de IA en Paint y Bloc de Notas (24H2-26H2)"
        Category       = "Windows 11 UI"
        Description    = "Desactiva Cocreator, Image Creator y Relleno Generativo en Paint, asi como las funciones de IA en el Bloc de Notas mediante directivas oficiales."
        Method         = "Command"
        MinimumBuild   = 22621
        SnapshotCommand = {
            $paintPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'
            $notepadPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\WindowsNotepad'
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path=$paintPath; Name='DisableCocreator'},
                @{Path=$paintPath; Name='DisableImageCreator'},
                @{Path=$paintPath; Name='DisableGenerativeFill'},
                @{Path=$notepadPath; Name='DisableAIFeatures'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $paintPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'
            $notepadPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\WindowsNotepad'
            if (-not (Test-Path -LiteralPath $paintPath)) { New-Item -Path $paintPath -Force | Out-Null }
            if (-not (Test-Path -LiteralPath $notepadPath)) { New-Item -Path $notepadPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $paintPath -Name 'DisableCocreator' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $paintPath -Name 'DisableImageCreator' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $paintPath -Name 'DisableGenerativeFill' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $notepadPath -Name 'DisableAIFeatures' -Value 1 -Type DWord -Force
        }
        DisableCommand = {
            $paintPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'
            $notepadPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\WindowsNotepad'
            Remove-ItemProperty -LiteralPath $paintPath -Name 'DisableCocreator' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath $paintPath -Name 'DisableImageCreator' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath $paintPath -Name 'DisableGenerativeFill' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath $notepadPath -Name 'DisableAIFeatures' -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $paintPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'
            $notepadPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\WindowsNotepad'
            $v1 = (Get-ItemProperty -LiteralPath $paintPath -Name 'DisableCocreator' -ErrorAction SilentlyContinue).DisableCocreator
            $v2 = (Get-ItemProperty -LiteralPath $paintPath -Name 'DisableGenerativeFill' -ErrorAction SilentlyContinue).DisableGenerativeFill
            $v3 = (Get-ItemProperty -LiteralPath $notepadPath -Name 'DisableAIFeatures' -ErrorAction SilentlyContinue).DisableAIFeatures
            return ($v1 -eq 1 -and $v2 -eq 1 -and $v3 -eq 1)
        }
        RestartNeeded  = "None"
    },

	# --- Categoria: Red y Latencia (TCP/IP Avanzado) ---
    [PSCustomObject]@{
        Name           = "Establecer Algoritmo de Congestion TCP a CUBIC"
        Category       = "Rendimiento de Red"
        Description    = "Cambia el algoritmo de control de congestion a CUBIC (estandar en Linux/Android). Mejora la estabilidad del ping y la velocidad en conexiones de fibra optica modernas."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = { 
            # Activa CUBIC explicitamente
            Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('int','tcp','set','supplemental','template=internet','congestionprovider=cubic') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
        }
        DisableCommand = {
            Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('int','tcp','set','supplemental','template=internet','congestionprovider=ctcp') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
        }
        CheckCommand   = {
            try {
                $tcp = Get-NetTCPSetting -SettingName Internet -ErrorAction Stop
                return ($tcp.CongestionProvider -eq 'CUBIC')
            } catch {
                return $false
            }
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Heuristica de Escalado de Ventana"
        Category       = "Rendimiento de Red"
        Description    = "Evita que Windows intente adivinar y limitar dinamicamente el tamano de la ventana TCP, lo que a menudo reduce la velocidad de descarga innecesariamente. (Nota: En Windows 10/11, si el Auto-Tuning es 'Normal', el sistema fuerza este ajuste a 'Desactivado' permanentemente)."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = { 
            # Intentamos desactivar (Optimizar)
            Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('int','tcp','set','heuristics','disabled') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
            Set-NetTCPSetting -SettingName Internet -ScalingHeuristics Disabled -ErrorAction SilentlyContinue
        }
        DisableCommand = { 
            # Intentamos restaurar (Windows podria bloquear esto, lo cual es normal)
            Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('int','tcp','set','heuristics','enabled') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
            Set-NetTCPSetting -SettingName Internet -ScalingHeuristics Enabled -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            # Verificacion robusta en Español e Ingles
            $res = Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('int','tcp','show','heuristics') -TimeoutSeconds 60 -ValidExitCodes @(0)
            return ($res.StdOut -match "disabled" -or $res.StdOut -match "deshabilitado")
        }
        RestartNeeded  = "None"
    },
	[PSCustomObject]@{
        Name           = "Liberar 100% del Ancho de Banda de Red"
        Category       = "Rendimiento de Red"
        Description    = "Desactiva la reserva de ancho de banda que Windows hace para streaming, permitiendo que todas las aplicaciones (juegos, descargas) usen la totalidad de tu conexion."
        Method         = "Registry"
        Hidden         = $true
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile"
        RegistryKey    = "NetworkThrottlingIndex"
        EnabledValue   = 4294967295
        DefaultValue   = 10
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Deshabilitar Servicio NDU"
        Category       = "Rendimiento de Red"
        Description    = "Desactiva el servicio de monitorizacion de uso de datos de red (NDU), util en casos especificos de fuga de memoria en adaptadores compatibles."
        Method         = "Registry"
        Hidden         = $true
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\Ndu"
        RegistryKey    = "Start"
        EnabledValue   = 4
        DefaultValue   = 2
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },	
	[PSCustomObject]@{
        Name           = "Habilitar Descarga de Checksum (TCP/UDP)"
        Category       = "Rendimiento de Red"
        Description    = "Fuerza a la tarjeta de red a calcular los checksums de paquetes TCP/UDP, reduciendo la carga de la CPU. (Generalmente activado por defecto)."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            # Metodo universal (driver): 3 = Rx & Tx Enabled
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*IPChecksumOffload' -RegistryValue '3' -ErrorAction SilentlyContinue
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*TCPChecksumOffloadIPv4' -RegistryValue '3' -ErrorAction SilentlyContinue
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*UDPChecksumOffloadIPv4' -RegistryValue '3' -ErrorAction SilentlyContinue
        }
        DisableCommand = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            # Metodo universal (driver)
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*IPChecksumOffload' -RegistryValue '0' -ErrorAction SilentlyContinue
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*TCPChecksumOffloadIPv4' -RegistryValue '0' -ErrorAction SilentlyContinue
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*UDPChecksumOffloadIPv4' -RegistryValue '0' -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            $prop = Get-NetAdapter -Physical | Get-NetAdapterAdvancedProperty -RegistryKeyword '*TCPChecksumOffloadIPv4' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($null -eq $prop) { return 'NotApplicable' }
            return ($prop.RegistryValue -in @('1','2','3'))
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Habilitar Descarga de Envio Grande (LSO)"
        Category       = "Rendimiento de Red"
        Description    = "Permite al sistema enviar paquetes grandes a la NIC, y que sea la tarjeta de red (y no la CPU) quien los segmente. Mejora el rendimiento de envio."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            # Metodo universal (driver)
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*LSOv2IPv4' -RegistryValue '1' -ErrorAction SilentlyContinue
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*LSOv2IPv6' -RegistryValue '1' -ErrorAction SilentlyContinue
        }
        DisableCommand = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            # Metodo universal (driver)
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*LSOv2IPv4' -RegistryValue '0' -ErrorAction SilentlyContinue
            Get-NetAdapter -Physical | Set-NetAdapterAdvancedProperty -RegistryKeyword '*LSOv2IPv6' -RegistryValue '0' -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            $prop = Get-NetAdapter -Physical | Get-NetAdapterAdvancedProperty -RegistryKeyword '*LSOv2IPv4' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($null -eq $prop) { return 'NotApplicable' }
            return ($prop.RegistryValue -eq '1')
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Habilitar Escalado de Recepcion (RSS)"
        Category       = "Rendimiento de Red"
        Description    = "Distribuye el procesamiento de los paquetes de red recibidos entre multiples nucleos de la CPU."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            # Intento 1: Metodo estandar de PowerShell
            Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | Enable-NetAdapterRss -ErrorAction SilentlyContinue
            # Intento 2: Metodo global (netsh) para casos con Hyper-V
            Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('int','tcp','set','global','rss=enabled') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
        }
        DisableCommand = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | Disable-NetAdapterRss -ErrorAction SilentlyContinue
            Invoke-AegisNativeProcess -FilePath 'netsh.exe' -ArgumentList @('int','tcp','set','global','rss=disabled') -TimeoutSeconds 60 -ValidExitCodes @(0) | Out-Null
        }
        CheckCommand   = {
            try {
                # Metodo agnostico al idioma: Obtenemos el objeto y verificamos su propiedad booleana
                $rssStatus = Get-NetAdapterRss -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq $true }
                # Si devuelve algo, es que al menos un adaptador tiene RSS activado
                return ($null -ne $rssStatus)
            } catch {
                return 'NotApplicable'
            }
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Habilitar Coalescencia de Segmentos (RSC)"
        Category       = "Rendimiento de Red"
        Description    = "Agrupa paquetes recibidos para reducir uso de CPU."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            # CAMBIO: Quitamos '-Physical' y apuntamos a cualquier adaptador activo (incluyendo vEthernet)
            Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | Enable-NetAdapterRsc -IPv4 -IPv6 -ErrorAction SilentlyContinue
        }
        DisableCommand = { 
            Import-Module NetAdapter -ErrorAction SilentlyContinue
            # CAMBIO: Quitamos '-Physical' para evitar el error en adaptadores puenteados
            Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | Disable-NetAdapterRsc -IPv4 -IPv6 -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            try {
                Import-Module NetAdapter -ErrorAction Stop
                # Buscamos si algun adaptador ACTIVO tiene RSC activado
                $rscStatus = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | Get-NetAdapterRsc -ErrorAction SilentlyContinue
                
                # Si encontramos configuracion, verificamos si esta activo para IPv4 o IPv6
                if ($rscStatus) {
                    return (@($rscStatus | Where-Object { $_.IPv4Enabled -eq $true -or $_.IPv6Enabled -eq $true }).Count -gt 0)
                }
                return $false
            } catch {
                return 'NotApplicable'
            }
        }
        RestartNeeded  = "None"
    },

    # --- Categoria: Seguridad ---
    [PSCustomObject]@{
        Name           = "Habilitar Escudo Anti-Ransomware (Carpetas Protegidas)"
        Category       = "Seguridad"
        Description    = "Activa la proteccion de Acceso Controlado a Carpetas de Windows Defender, impidiendo que aplicaciones no autorizadas modifiquen tus archivos personales."
        Method         = "Command"
        EnableCommand  = {
			if ((Get-Service -Name "WinDefend" -ErrorAction SilentlyContinue).Status -ne 'Running')
			{ Write-Warning "Windows Defender no esta activo.";
			return };
			Set-MpPreference -EnableControlledFolderAccess Enabled }
        DisableCommand = { if ((Get-Service -Name "WinDefend" -ErrorAction SilentlyContinue).Status -ne 'Running')
		{ Write-Warning "Windows Defender no esta activo.";
		return };
		Set-MpPreference -EnableControlledFolderAccess Disabled }
        CheckCommand   = {
			try {
				if ((Get-Service -Name "WinDefend" -ErrorAction Stop).Status -ne 'Running') { return 'NotApplicable' };
				return (Get-MpPreference -ErrorAction Stop).EnableControlledFolderAccess -eq 1 } catch { return 'NotApplicable' }
				}
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Protocolo Inseguro SMBv1"
        Category       = "Seguridad"
        Description    = "Desactiva el protocolo de red obsoleto SMBv1 (vector de ataque de WannaCry). Verifica primero si esta activo para evitar procesos innecesarios."
        Method         = "Command"
        RiskLevel      = "High"
        EnableCommand  = {
            $featName = "SMB1Protocol"
            $feat = Get-WindowsOptionalFeature -Online -FeatureName $featName -ErrorAction SilentlyContinue
            
            if ($feat -and $feat.State -eq 'Enabled') {
                Write-Host "   - Desactivando SMBv1..." -ForegroundColor Yellow
                Disable-WindowsOptionalFeature -Online -FeatureName $featName -NoRestart -ErrorAction Stop | Out-Null
                Write-Host "   - SMBv1 Desactivado." -ForegroundColor Green
            } else {
                Write-Host "   - SMBv1 ya estaba desactivado o no existe." -ForegroundColor Gray
            }
        }
        DisableCommand = { 
            # Solo intentamos activarlo si el usuario lo pide explicitamente
            try {
                Enable-WindowsOptionalFeature -Online -FeatureName "SMB1Protocol" -NoRestart -ErrorAction Stop | Out-Null
            } catch {
                Write-Warning "No se pudo reactivar SMBv1. Puede que Windows ya no soporte esta caracteristica."
            }
        }
        CheckCommand   = {
			try {
				$feature = Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -ErrorAction Stop;
                # Esta "Activado" el TWEAK (es decir, seguro) si el protocolo esta Disabled o no existe
				return ($null -eq $feature -or $feature.State -eq 'Disabled')
			} catch {
				return 'NotApplicable' 
            }
		}
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar PowerShell v2.0"
        Category       = "Seguridad"
        Description    = "Desactiva el antiguo motor de PowerShell v2.0 (obsoleto e inseguro) para reducir la superficie de ataque. Verifica primero si esta instalado."
        Method         = "Command"
        RiskLevel      = "High"
        EnableCommand  = {
            $features = @("MicrosoftWindowsPowerShellV2", "MicrosoftWindowsPowerShellV2Root")
            
            foreach ($name in $features) {
                # Verificamos estado sin lanzar errores
                $feat = Get-WindowsOptionalFeature -Online -FeatureName $name -ErrorAction SilentlyContinue
                
                if ($feat -and $feat.State -eq 'Enabled') {
                    Write-Host "   - Deshabilitando $name..." -ForegroundColor Yellow
                    Disable-WindowsOptionalFeature -Online -FeatureName $name -NoRestart -ErrorAction SilentlyContinue | Out-Null
                }
            }
        }
        DisableCommand = {
            # Reactivacion (Solo si el usuario realmente lo necesita)
            try {
                Enable-WindowsOptionalFeature -Online -FeatureName "MicrosoftWindowsPowerShellV2Root" -NoRestart -ErrorAction Stop | Out-Null
                Enable-WindowsOptionalFeature -Online -FeatureName "MicrosoftWindowsPowerShellV2" -NoRestart -ErrorAction Stop | Out-Null
            } catch {
                Write-Warning "No se pudo reactivar PowerShell 2.0. Es posible que los archivos fuente ya no existan en esta version de Windows."
            }
        }
        CheckCommand   = {
            try {
                # Consideramos que el ajuste esta "Activado" (Seguro) si no existe o esta Disabled
                $feat = Get-WindowsOptionalFeature -Online -FeatureName "MicrosoftWindowsPowerShellV2" -ErrorAction Stop
                return ($null -eq $feat -or $feat.State -eq 'Disabled')
            } catch {
                return 'NotApplicable'
            }
        }
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Biometria (Inhabilita Windows Hello)"
        Category       = "Seguridad"
        Description    = "ADVERTENCIA: Desactiva por directiva el uso de datos biometricos (huella, rostro). Esto rompera el inicio de sesion con Windows Hello."
        Method         = "Registry"
        RiskLevel      = "High"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Biometrics"
        RegistryKey    = "Enabled"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Desactivar Escritorio Seguro en Avisos UAC"
        Category       = "Seguridad"
        Description    = "Los avisos de administrador (UAC) apareceran sobre tu escritorio actual sin atenuar la pantalla. Acelera el proceso pero reduce el aislamiento de seguridad del aviso."
        Method         = "Registry"
        RiskLevel      = "High"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
        RegistryKey    = "PromptOnSecureDesktop"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Controlar Windows Update (sin drivers, diferir funciones)"
        Category       = "Seguridad"
        Description    = "Notifica antes de descargar, excluye controladores de las actualizaciones de calidad, evita reinicios con una sesion activa y difiere actualizaciones de caracteristicas 180 dias. Las actualizaciones acumulativas incluyen seguridad y calidad; Windows no ofrece un modo fiable de 'solo seguridad'."
        Method         = "Command"
        RiskLevel      = "High"
        SnapshotCommand = {
            $wuPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
            $auPath = "$wuPath\AU"
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path=$auPath; Name='AUOptions'},
                @{Path=$auPath; Name='NoAutoRebootWithLoggedOnUsers'},
                @{Path=$wuPath; Name='ExcludeWUDriversInQualityUpdate'},
                @{Path=$wuPath; Name='DeferFeatureUpdates'},
                @{Path=$wuPath; Name='DeferFeatureUpdatesPeriodInDays'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $windowsUpdatePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
            $auPath = "$windowsUpdatePath\AU"
            if (-not (Test-Path $windowsUpdatePath)) { New-Item -Path $windowsUpdatePath -Force | Out-Null }
            if (-not (Test-Path $auPath)) { New-Item -Path $auPath -Force | Out-Null }
            Set-ItemProperty -Path $auPath -Name "AUOptions" -Value 2 -Type DWord -Force
            Set-ItemProperty -Path $auPath -Name "NoAutoRebootWithLoggedOnUsers" -Value 1 -Type DWord -Force
            Set-ItemProperty -Path $windowsUpdatePath -Name "ExcludeWUDriversInQualityUpdate" -Value 1 -Type DWord -Force
            Set-ItemProperty -Path $windowsUpdatePath -Name "DeferFeatureUpdates" -Value 1 -Type DWord -Force
            Set-ItemProperty -Path $windowsUpdatePath -Name "DeferFeatureUpdatesPeriodInDays" -Value 180 -Type DWord -Force
        }
        DisableCommand = {
            $windowsUpdatePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
            $auPath = "$windowsUpdatePath\AU"
            Remove-ItemProperty -Path $auPath -Name "AUOptions" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $auPath -Name "NoAutoRebootWithLoggedOnUsers" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $windowsUpdatePath -Name "ExcludeWUDriversInQualityUpdate" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $windowsUpdatePath -Name "DeferFeatureUpdates" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $windowsUpdatePath -Name "DeferFeatureUpdatesPeriodInDays" -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $windowsUpdatePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
            $auPath = "$windowsUpdatePath\AU"
            $auOptions = (Get-ItemProperty -Path $auPath -Name "AUOptions" -ErrorAction SilentlyContinue).AUOptions
            $drivers = (Get-ItemProperty -Path $windowsUpdatePath -Name "ExcludeWUDriversInQualityUpdate" -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate
            $featureDays = (Get-ItemProperty -Path $windowsUpdatePath -Name "DeferFeatureUpdatesPeriodInDays" -ErrorAction SilentlyContinue).DeferFeatureUpdatesPeriodInDays
            return ($auOptions -eq 2 -and $drivers -eq 1 -and $featureDays -eq 180)
        }
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Activar Proteccion contra Apps No Deseadas (PUA) en Defender"
        Category       = "Seguridad"
        Description    = "Activa el bloqueo de aplicaciones potencialmente no deseadas (adware, instaladores con bloatware empaquetado y mineros ocultos) en Microsoft Defender."
        Method         = "Command"
        EnableCommand  = {
            if ((Get-Service -Name "WinDefend" -ErrorAction SilentlyContinue).Status -ne 'Running') {
                Write-Warning "Windows Defender no esta activo."
                return
            }
            Set-MpPreference -PUAProtection Enabled -ErrorAction Stop
        }
        DisableCommand = {
            if ((Get-Service -Name "WinDefend" -ErrorAction SilentlyContinue).Status -ne 'Running') {
                Write-Warning "Windows Defender no esta activo."
                return
            }
            Set-MpPreference -PUAProtection Disabled -ErrorAction Stop
        }
        CheckCommand   = {
            try {
                if ((Get-Service -Name "WinDefend" -ErrorAction Stop).Status -ne 'Running') { return 'NotApplicable' }
                return ((Get-MpPreference -ErrorAction Stop).PUAProtection -eq 1)
            } catch {
                return 'NotApplicable'
            }
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Protocolo LLMNR (Proteccion Anti-Spoofing LAN/Wi-Fi)"
        Category       = "Seguridad"
        Description    = "Desactiva la resolucion de nombres multicast LLMNR (recomendacion oficial de Microsoft) para mitigar ataques de suplantacion y captura de hashes NTLM en redes locales/publicas."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient"
        RegistryKey    = "EnableMulticast"
        EnabledValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar AutoRun en Unidades Extraibles (Seguridad USB)"
        Category       = "Seguridad"
        Description    = "Bloquea la ejecucion automatica (AutoRun) en todos los tipos de unidades extraibles y de red para prevenir propagacion de malware por USB."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer"
        RegistryKey    = "NoDriveTypeAutoRun"
        EnabledValue   = 255
        RegistryType   = "DWord"
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Asistencia Remota de Windows"
        Category       = "Seguridad"
        Description    = "Impide conexiones entrantes de Asistencia Remota de Windows, reduciendo la superficie de ataque en equipos domesticos."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Remote Assistance"
        RegistryKey    = "fAllowToGetHelp"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },

    # --- Categoria: Privacidad y Telemetria ---
    [PSCustomObject]@{
        Name           = "Desactivar ID de Publicidad para Apps"
        Category       = "Privacidad y Telemetria"
        Description    = "Evita que las aplicaciones usen tu ID de publicidad para mostrar anuncios personalizados."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo"
        RegistryKey    = "Enabled"
        EnabledValue   = 0
        DefaultValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Seguimiento de Ubicacion (Directiva)"
        Category       = "Privacidad y Telemetria"
        Description    = "Deshabilita el servicio de localizacion a nivel de sistema."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors"
        RegistryKey    = "DisableLocation"
        EnabledValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Windows Recall (Snapshots de IA)"
        Category       = "Privacidad y Telemetria"
        Description    = "Bloquea por completo Windows Recall y el guardado de capturas de IA mediante las directivas oficiales de Windows 11 24H2-26H2 (DisableAIDataAnalysis + AllowRecallEnablement)."
        Method         = "Command"
        MinimumBuild   = 22000
        SnapshotCommand = {
            $aiPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path=$aiPath; Name='DisableAIDataAnalysis'},
                @{Path=$aiPath; Name='AllowRecallEnablement'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $aiPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
            if (-not (Test-Path -LiteralPath $aiPath)) { New-Item -Path $aiPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $aiPath -Name 'DisableAIDataAnalysis' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $aiPath -Name 'AllowRecallEnablement' -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $aiPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
            if (Test-Path -LiteralPath $aiPath) {
                Remove-ItemProperty -LiteralPath $aiPath -Name 'DisableAIDataAnalysis' -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -LiteralPath $aiPath -Name 'AllowRecallEnablement' -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $aiPath = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
            $v1 = (Get-ItemProperty -LiteralPath $aiPath -Name 'DisableAIDataAnalysis' -ErrorAction SilentlyContinue).DisableAIDataAnalysis
            $v2 = (Get-ItemProperty -LiteralPath $aiPath -Name 'AllowRecallEnablement' -ErrorAction SilentlyContinue).AllowRecallEnablement
            return ($v1 -eq 1 -and $v2 -eq 0)
        }
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Personalizacion de Entrada (Directiva)"
        Category       = "Privacidad y Telemetria"
        Description    = "Impide que Windows use el historial de escritura para personalizar la experiencia, mejorando la privacidad. (Directiva Oficial)"
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI"
        RegistryKey    = "AllowInputPersonalization"
        EnabledValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Cortana por Completo (Directiva)"
        Category       = "Privacidad y Telemetria"
        Description    = "Desactiva Cortana a nivel de sistema para que no se pueda ejecutar ni consuma recursos."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
        RegistryKey    = "AllowCortana"
        EnabledValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Deshabilitar Telemetria de Microsoft Edge (Directiva)"
        Category       = "Privacidad y Telemetria"
        Description    = "Impide que Microsoft Edge envie datos de diagnostico y uso a Microsoft. Requiere reiniciar Edge."
        Method         = "Command"
        EnableCommand  = {
            $edgePolicyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            if (-not (Test-Path $edgePolicyPath)) { New-Item -Path $edgePolicyPath -Force | Out-Null }
            # 0 = Desactiva el envio de datos de diagnostico obligatorios y opcionales
            Set-ItemProperty -Path $edgePolicyPath -Name "DiagnosticData" -Value 0 -Type DWord -Force
            # 0 = Desactiva el envio de metricas de uso
            Set-ItemProperty -Path $edgePolicyPath -Name "MetricsReportingEnabled" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $edgePolicyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            if (Test-Path $edgePolicyPath) {
                Remove-ItemProperty -Path $edgePolicyPath -Name "DiagnosticData" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $edgePolicyPath -Name "MetricsReportingEnabled" -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $diagValue = Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge" -Name "DiagnosticData" -ErrorAction SilentlyContinue
            $metricsValue = Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge" -Name "MetricsReportingEnabled" -ErrorAction SilentlyContinue
            return ($null -ne $diagValue -and $diagValue.DiagnosticData -eq 0 -and $null -ne $metricsValue -and $metricsValue.MetricsReportingEnabled -eq 0)
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Sincronizacion en la Nube (Directiva)"
        Category       = "Privacidad y Telemetria"
        Description    = "Impide que la configuracion de Windows (temas, contraseñas, preferencias) se sincronice con la cuenta de Microsoft."
        Method         = "Command"
        EnableCommand  = {
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\SettingSync"
            if (-not (Test-Path $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
            Set-ItemProperty -Path $policyPath -Name "DisableSettingSync" -Value 2 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "DisableSettingSyncUserOverride" -Value 1 -Type DWord -Force
        }
        DisableCommand = {
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\SettingSync"
            if (Test-Path $policyPath) {
                Remove-ItemProperty -Path $policyPath -Name "DisableSettingSync" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "DisableSettingSyncUserOverride" -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\SettingSync" -Name "DisableSettingSync" -ErrorAction SilentlyContinue).DisableSettingSync
            return $val -eq 2
        }
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Historial de Actividad"
        Category       = "Privacidad y Telemetria"
        Description    = "Impide que Windows recopile tu historial de uso de aplicaciones y archivos (Timeline) tanto localmente como en la nube."
        Method         = "Command"
        EnableCommand  = {
            # 1. Directiva de Sistema (Feed)
            $polPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\System"
            if (-not (Test-Path $polPath)) { New-Item -Path $polPath -Force | Out-Null }
            Set-ItemProperty -Path $polPath -Name "EnableActivityFeed" -Value 0 -Type DWord -Force
        
            # 2. Directiva de Usuario (Recolección Local y Subida)
            $polUser = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\System"
            Set-ItemProperty -Path $polUser -Name "PublishUserActivities" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $polUser -Name "UploadUserActivities" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $polPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\System"
            Remove-ItemProperty -Path $polPath -Name "EnableActivityFeed" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $polPath -Name "PublishUserActivities" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $polPath -Name "UploadUserActivities" -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\System" -Name "EnableActivityFeed" -ErrorAction SilentlyContinue).EnableActivityFeed
            return ($val -eq 0)
        }
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Recopilacion de Datos de Microsoft"
        Category       = "Privacidad y Telemetria"
        Description    = "Deshabilita servicios de rastreo (DiagTrack, DmWapPush) y tareas del programa de experiencia del cliente."
        Method         = "Command"
        Hidden         = $true
        EnableCommand  = {
            # Tareas
            Get-ScheduledTask -TaskPath "\Microsoft\Windows\Customer Experience Improvement Program\" -ErrorAction SilentlyContinue | Disable-ScheduledTask
            
            # Registro
            $dcPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\DataCollection"
            if (-not (Test-Path $dcPath)) { New-Item -Path $dcPath -Force | Out-Null }
            Set-ItemProperty -Path $dcPath -Name "AllowTelemetry" -Value 0 -Type DWord -Force
            
            # Servicio 1: DiagTrack
            Set-Service -Name "DiagTrack" -StartupType Disabled -ErrorAction SilentlyContinue
            if ((Get-Service "DiagTrack" -ErrorAction SilentlyContinue).Status -eq 'Running') { Stop-Service "DiagTrack" -Force }

            # Servicio 2: dmwappushservice (Nuevo)
            Set-Service -Name "dmwappushservice" -StartupType Disabled -ErrorAction SilentlyContinue
            if ((Get-Service "dmwappushservice" -ErrorAction SilentlyContinue).Status -eq 'Running') { Stop-Service "dmwappushservice" -Force }
        }
        DisableCommand = {
            Get-ScheduledTask -TaskPath "\Microsoft\Windows\Customer Experience Improvement Program\" -ErrorAction SilentlyContinue | Enable-ScheduledTask
            Remove-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -Name "AllowTelemetry" -Force -ErrorAction SilentlyContinue
            
            Set-Service -Name "DiagTrack" -StartupType "Automatic" -ErrorAction SilentlyContinue
            Set-Service -Name "dmwappushservice" -StartupType "Manual" -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $telemetryValue = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -Name "AllowTelemetry" -ErrorAction SilentlyContinue).AllowTelemetry
            $svc = Get-Service "dmwappushservice" -ErrorAction SilentlyContinue
            return ($telemetryValue -eq 0 -and $svc.StartType -eq 'Disabled')
        }
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Denegar Permisos Globales a Apps (Camara, Microfono, etc.)"
        Category       = "Privacidad y Telemetria"
        Description    = "Establece el permiso por defecto a 'Denegar' para el acceso a hardware y datos sensibles (camara, microfono, documentos)."
        Method         = "Command"
        RiskLevel      = "High"
        SnapshotCommand = {
            $consentRoot = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore"
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path="$consentRoot\webcam"; Name='Value'},
                @{Path="$consentRoot\microphone"; Name='Value'},
                @{Path="$consentRoot\documentsLibrary"; Name='Value'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam" -Name "Value" -Value "Deny" -Type String -Force
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone" -Name "Value" -Value "Deny" -Type String -Force
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary" -Name "Value" -Value "Deny" -Type String -Force
        }
        DisableCommand = {
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam" -Name "Value" -Value "Allow" -Type String -Force
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone" -Name "Value" -Value "Allow" -Type String -Force
            Set-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\documentsLibrary" -Name "Value" -Value "Allow" -Type String -Force
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam" -Name "Value" -ErrorAction SilentlyContinue).Value
            return $val -eq "Deny"
        }
        RestartNeeded  = "None"
    },
	[PSCustomObject]@{
        Name           = "Aplicar Politicas Restrictivas a Microsoft Edge (Debloat)"
        Category       = "Privacidad y Telemetria"
        Description    = "Aplica un conjunto de politicas para reducir la telemetria, bloquear procesos en segundo plano al cerrar Edge (BackgroundMode + StartupBoost) y ocultar funciones no deseadas (Colecciones, Shopping, Recompensas)."
        Method         = "Command"
        SnapshotCommand = {
            $edgePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path=$edgePath; Name='ShowRecommendationsEnabled'},
                @{Path=$edgePath; Name='HideFirstRunExperience'},
                @{Path=$edgePath; Name='EdgeCollectionsEnabled'},
                @{Path=$edgePath; Name='EdgeShoppingAssistantEnabled'},
                @{Path=$edgePath; Name='ShowMicrosoftRewards'},
                @{Path=$edgePath; Name='StartupBoostEnabled'},
                @{Path=$edgePath; Name='BackgroundModeEnabled'},
                @{Path=$edgePath; Name='SendSiteInfoToImproveServices'},
                @{Path=$edgePath; Name='CryptoWalletEnabled'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            if (-not (Test-Path $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
            Set-ItemProperty -Path $policyPath -Name "ShowRecommendationsEnabled" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "HideFirstRunExperience" -Value 1 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "EdgeCollectionsEnabled" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "EdgeShoppingAssistantEnabled" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "ShowMicrosoftRewards" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "StartupBoostEnabled" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "BackgroundModeEnabled" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "SendSiteInfoToImproveServices" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $policyPath -Name "CryptoWalletEnabled" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            if (Test-Path $policyPath) {
                Remove-ItemProperty -Path $policyPath -Name "ShowRecommendationsEnabled" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "HideFirstRunExperience" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "EdgeCollectionsEnabled" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "EdgeShoppingAssistantEnabled" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "ShowMicrosoftRewards" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "StartupBoostEnabled" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "BackgroundModeEnabled" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "SendSiteInfoToImproveServices" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $policyPath -Name "CryptoWalletEnabled" -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $edgePath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge"
            $v1 = (Get-ItemProperty -Path $edgePath -Name "StartupBoostEnabled" -ErrorAction SilentlyContinue).StartupBoostEnabled
            $v2 = (Get-ItemProperty -Path $edgePath -Name "BackgroundModeEnabled" -ErrorAction SilentlyContinue).BackgroundModeEnabled
            return ($v1 -eq 0 -and $v2 -eq 0)
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Bloquear Ejecucion de Apps en Segundo Plano"
        Category       = "Privacidad y Telemetria"
        Description    = "Aplica una directiva de sistema que impide que las aplicaciones de la Tienda se ejecuten en segundo plano, ahorrando bateria y recursos. (Mas efectivo en W10)."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy"
        RegistryKey    = "LetAppsRunInBackground"
        EnabledValue   = 2
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Session"
    },
	[PSCustomObject]@{
        Name           = "Desactivar Optimizacion de Entrega (P2P Updates)"
        Category       = "Privacidad y Telemetria"
        Description    = "Configura Optimizacion de entrega en modo HTTP, sin intercambio P2P con otros equipos."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization"
        RegistryKey    = "DODownloadMode"
        EnabledValue   = 0
        DefaultValue   = 1  # 1 = LAN P2P
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Desactivar envio de Informes de Errores de Windows"
        Category       = "Privacidad y Telemetria"
        Description    = "Desactiva el envio de informes mediante directiva sin cambiar el tipo de inicio del servicio WerSvc."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting"
        RegistryKey    = "Disabled"
        EnabledValue   = 1
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
	[PSCustomObject]@{
        Name           = "Desactivar Telemetria de Busqueda (Bing/Cortana)"
        Category       = "Privacidad y Telemetria"
        Description    = "Bloquea totalmente la conexion a internet del menu inicio. Evita que Windows envie lo que escribes a Microsoft y elimina el retraso (lag) de red al buscar archivos locales."
        Method         = "Command"
        EnableCommand  = {
            # Desactiva Bing Search en HKLM (Maquina)
            $pathLM = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
            if (-not (Test-Path $pathLM)) { New-Item -Path $pathLM -Force | Out-Null }
            Set-ItemProperty -Path $pathLM -Name "DisableWebSearch" -Value 1 -Type DWord -Force
            Set-ItemProperty -Path $pathLM -Name "ConnectedSearchUseWeb" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $pathLM -Name "AllowCortana" -Value 0 -Type DWord -Force
            
            # Desactiva Bing Search en HKCU (Usuario)
            $pathCU = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search"
            if (-not (Test-Path $pathCU)) { New-Item -Path $pathCU -Force | Out-Null }
            Set-ItemProperty -Path $pathCU -Name "BingSearchEnabled" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path $pathCU -Name "CortanaConsent" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            # Revierte cambios HKLM
            $pathLM = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
            Remove-ItemProperty -Path $pathLM -Name "DisableWebSearch" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $pathLM -Name "ConnectedSearchUseWeb" -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $pathLM -Name "AllowCortana" -ErrorAction SilentlyContinue
            
            # Revierte cambios HKCU
            $pathCU = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search"
            if (Test-Path $pathCU) {
                Set-ItemProperty -Path $pathCU -Name "BingSearchEnabled" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $pathCU -Name "CortanaConsent" -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name "DisableWebSearch" -ErrorAction SilentlyContinue).DisableWebSearch
            return ($val -eq 1)
        }
        RestartNeeded  = "Explorer"
    },
	[PSCustomObject]@{
        Name           = "Bloquear Instalación Automática de Apps Patrocinadas"
        Category       = "Privacidad y Telemetria"
        Description    = "Impide que Windows descargue e instale silenciosamente aplicaciones de terceros (Candy Crush, TikTok, Disney+, etc.) en el Menú Inicio."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\CloudContent"
        RegistryKey    = "DisableWindowsConsumerFeatures"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Consejos, Anuncios en Configuracion y Pantalla Post-Update"
        Category       = "Privacidad y Telemetria"
        Description    = "Desactiva anuncios/consejos en Configuracion, banners de OneDrive en el Explorador, sugerencias de contenido y la pantalla 'Finalicemos la configuracion' (Windows 10 y 11 hasta 26H2)."
        Method         = "Command"
        SnapshotCommand = {
            $cdm = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
            $adv = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
            $eng = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path=$cdm; Name='SubscribedContent-310093Enabled'},
                @{Path=$cdm; Name='SubscribedContent-338388Enabled'},
                @{Path=$cdm; Name='SubscribedContent-338389Enabled'},
                @{Path=$cdm; Name='SubscribedContent-338393Enabled'},
                @{Path=$cdm; Name='SubscribedContent-353694Enabled'},
                @{Path=$cdm; Name='SubscribedContent-353696Enabled'},
                @{Path=$cdm; Name='SubscribedContent-353698Enabled'},
                @{Path=$cdm; Name='SoftLandingEnabled'},
                @{Path=$cdm; Name='SilentInstalledAppsEnabled'},
                @{Path=$cdm; Name='SystemPaneSuggestionsEnabled'},
                @{Path=$adv; Name='ShowSyncProviderNotifications'},
                @{Path=$eng; Name='ScoobeSystemSettingEnabled'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $cdm = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
            $adv = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
            $eng = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'
            foreach ($p in @($cdm, $adv, $eng)) { if (-not (Test-Path -LiteralPath $p)) { New-Item -Path $p -Force | Out-Null } }
            foreach ($k in @(
                'SubscribedContent-310093Enabled','SubscribedContent-338388Enabled','SubscribedContent-338389Enabled',
                'SubscribedContent-338393Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled',
                'SubscribedContent-353698Enabled','SoftLandingEnabled','SilentInstalledAppsEnabled','SystemPaneSuggestionsEnabled'
            )) {
                Set-ItemProperty -LiteralPath $cdm -Name $k -Value 0 -Type DWord -Force
            }
            Set-ItemProperty -LiteralPath $adv -Name 'ShowSyncProviderNotifications' -Value 0 -Type DWord -Force
            Set-ItemProperty -LiteralPath $eng -Name 'ScoobeSystemSettingEnabled' -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $cdm = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
            $adv = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
            $eng = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'
            if (Test-Path -LiteralPath $cdm) {
                foreach ($k in @(
                    'SubscribedContent-310093Enabled','SubscribedContent-338388Enabled','SubscribedContent-338389Enabled',
                    'SubscribedContent-338393Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled',
                    'SubscribedContent-353698Enabled','SoftLandingEnabled','SilentInstalledAppsEnabled','SystemPaneSuggestionsEnabled'
                )) {
                    Set-ItemProperty -LiteralPath $cdm -Name $k -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
                }
            }
            if (Test-Path -LiteralPath $adv) { Set-ItemProperty -LiteralPath $adv -Name 'ShowSyncProviderNotifications' -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue }
            if (Test-Path -LiteralPath $eng) { Set-ItemProperty -LiteralPath $eng -Name 'ScoobeSystemSettingEnabled' -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue }
        }
        CheckCommand   = {
            $cdm = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
            $adv = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
            $eng = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'
            $v1 = (Get-ItemProperty -LiteralPath $cdm -Name 'SubscribedContent-338393Enabled' -ErrorAction SilentlyContinue).'SubscribedContent-338393Enabled'
            $v2 = (Get-ItemProperty -LiteralPath $adv -Name 'ShowSyncProviderNotifications' -ErrorAction SilentlyContinue).ShowSyncProviderNotifications
            $v3 = (Get-ItemProperty -LiteralPath $eng -Name 'ScoobeSystemSettingEnabled' -ErrorAction SilentlyContinue).ScoobeSystemSettingEnabled
            return ($v1 -eq 0 -and $v2 -eq 0 -and $v3 -eq 0)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Desactivar Experiencias Personalizadas con Datos de Diagnostico"
        Category       = "Privacidad y Telemetria"
        Description    = "Impide que Microsoft utilice tus datos de diagnostico para mostrar anuncios, sugerencias y recomendaciones personalizadas."
        Method         = "Command"
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name='TailoredExperiencesWithDiagnosticDataEnabled'},
                @{Path='Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\CloudContent'; Name='DisableTailoredExperiencesWithDiagnosticData'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name='DisableTailoredExperiencesWithDiagnosticData'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $priv = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Privacy'
            $ccCu = 'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\CloudContent'
            $ccLm = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\CloudContent'
            foreach ($p in @($priv, $ccCu, $ccLm)) { if (-not (Test-Path -LiteralPath $p)) { New-Item -Path $p -Force | Out-Null } }
            Set-ItemProperty -LiteralPath $priv -Name 'TailoredExperiencesWithDiagnosticDataEnabled' -Value 0 -Type DWord -Force
            Set-ItemProperty -LiteralPath $ccCu -Name 'DisableTailoredExperiencesWithDiagnosticData' -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $ccLm -Name 'DisableTailoredExperiencesWithDiagnosticData' -Value 1 -Type DWord -Force
        }
        DisableCommand = {
            Set-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Privacy' -Name 'TailoredExperiencesWithDiagnosticDataEnabled' -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\CloudContent' -Name 'DisableTailoredExperiencesWithDiagnosticData' -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableTailoredExperiencesWithDiagnosticData' -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $v1 = (Get-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Privacy' -Name 'TailoredExperiencesWithDiagnosticDataEnabled' -ErrorAction SilentlyContinue).TailoredExperiencesWithDiagnosticDataEnabled
            $v2 = (Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableTailoredExperiencesWithDiagnosticData' -ErrorAction SilentlyContinue).DisableTailoredExperiencesWithDiagnosticData
            return ($v1 -eq 0 -and $v2 -eq 1)
        }
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Ocultar Archivos y Carpetas Recientes en Acceso Rapido"
        Category       = "Privacidad y Telemetria"
        Description    = "Evita que el Explorador muestre automaticamente tu historial de archivos recientes y carpetas frecuentes en Acceso Rapido / Inicio."
        Method         = "Command"
        SnapshotCommand = {
            $expPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer'
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path=$expPath; Name='ShowRecent'},
                @{Path=$expPath; Name='ShowFrequent'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            $expPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer'
            if (-not (Test-Path -LiteralPath $expPath)) { New-Item -Path $expPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $expPath -Name 'ShowRecent' -Value 0 -Type DWord -Force
            Set-ItemProperty -LiteralPath $expPath -Name 'ShowFrequent' -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $expPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer'
            if (Test-Path -LiteralPath $expPath) {
                Set-ItemProperty -LiteralPath $expPath -Name 'ShowRecent' -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
                Set-ItemProperty -LiteralPath $expPath -Name 'ShowFrequent' -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $expPath = 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer'
            $v1 = (Get-ItemProperty -LiteralPath $expPath -Name 'ShowRecent' -ErrorAction SilentlyContinue).ShowRecent
            $v2 = (Get-ItemProperty -LiteralPath $expPath -Name 'ShowFrequent' -ErrorAction SilentlyContinue).ShowFrequent
            return ($v1 -eq 0 -and $v2 -eq 0)
        }
        RestartNeeded  = "Explorer"
    },

    # --- Categoria: Comportamiento del Sistema y UI ---
    [PSCustomObject]@{
        Name           = "Deshabilitar la Pantalla de Bloqueo (Directiva)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Elimina la pantalla de bloqueo (la imagen antes del login) para entrar mas rapido. (Protegido: Advierte en portatiles por riesgo de pulsaciones accidentales o privacidad)."
        Method         = "Command"
        EnableCommand  = {
            # 1. Deteccion de Portatil
            $isPortable = $false
            try {
                if (Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue) { $isPortable = $true }
                $chassis = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
                if ($chassis.ChassisTypes -match '^(8|9|10|11|12|14|30|31|32)$') { $isPortable = $true }
            } catch {}

            # 2. Valla de Seguridad
            if ($isPortable) {
                Add-Type -AssemblyName System.Windows.Forms
                $msg = "Se ha detectado que este equipo es un PORTATIL.`n`nDesactivar la pantalla de bloqueo aumenta el riesgo de:`n- Pulsaciones accidentales si el equipo se despierta en una mochila.`n- Menor privacidad al abrir la tapa en lugares publicos.`n`n¿Estas seguro de continuar?"
                $warn = [System.Windows.Forms.MessageBox]::Show($msg, "Advertencia de Privacidad", [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
                
                if ($warn -ne 'Yes') { 
                    Write-Warning "Operacion cancelada por el usuario (Proteccion de Portatil)."
                    throw 'AEGIS_CANCELLED'
                }
            }

            # 3. Aplicacion
            $path = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Personalization"
            if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
            Set-ItemProperty -Path $path -Name "NoLockScreen" -Value 1 -Type DWord -Force
            Write-Host "Pantalla de bloqueo deshabilitada." -ForegroundColor Green
        }
        DisableCommand = {
            $path = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Personalization"
            if (Test-Path $path) {
                Remove-ItemProperty -Path $path -Name "NoLockScreen" -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Personalization" -Name "NoLockScreen" -ErrorAction SilentlyContinue).NoLockScreen
            return ($val -eq 1)
        }
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Restaurar Menu Contextual Completo (Anti 'Mostrar mas')"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "En Windows 11 (21H2 hasta 26H2), recupera el menu de clic derecho clasico eliminando la opcion 'Mostrar mas opciones'."
        Method         = "Command"
        MinimumBuild   = 22000
        EnableCommand  = {
            # 1. Verificacion de Version: Windows 11 comienza en la Build 22000
            $currentBuild = [Environment]::OSVersion.Version.Build
            if ($currentBuild -lt 22000) {
                Write-Warning "Este ajuste es exclusivo para Windows 11."
                Write-Warning "Tu version actual (Build $currentBuild) ya utiliza el menu clasico nativamente."
                return
            }

            # 2. Aplicacion del Parche
            $regPath = 'Registry::HKEY_CURRENT_USER\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
            if (-not (Test-Path $regPath)) { New-Item -Path $regPath -Force | Out-Null }
            
            # El truco consiste en que la clave (Default) debe estar vacia (String vacio), no nula.
            Set-ItemProperty -Path $regPath -Name '(Default)' -Value '' -Force
            Write-Host "Menu clasico de Windows 11 activado." -ForegroundColor Green
        }
        DisableCommand = {
            # Borrar la clave restaura el menu moderno de Windows 11
            Remove-Item -Path 'Registry::HKEY_CURRENT_USER\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}' -Recurse -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            # Solo esta "Activado" si existe la clave especifica y es Windows 11
            $path = 'Registry::HKEY_CURRENT_USER\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
            return (Test-Path $path)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Anadir 'Bloquear en Firewall' al Menu Contextual"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Anade una opcion para bloquear una aplicacion (entrada y salida) en el Firewall. NOTA: Las reglas creadas no se borran al desactivar."
        Method         = "Command"
        EnableCommand  = {
            $keyPath = "Registry::HKEY_CLASSES_ROOT\exefile\shell\blockinfirewall"
            New-Item -Path $keyPath -Force | Out-Null
            Set-ItemProperty -Path $keyPath -Name "(Default)" -Value "Bloquear en Firewall"
            Set-ItemProperty -Path $keyPath -Name "Icon" -Value "firewall.cpl"
            Set-ItemProperty -Path $keyPath -Name "HasLUAShield" -Value ""
            $commandPath = "$keyPath\command"
            New-Item -Path $commandPath -Force | Out-Null
            $helperPath = Join-Path $script:AegisScriptRoot 'Invoke-AegisFirewallAction.ps1'
            if (-not (Test-Path -LiteralPath $helperPath)) { throw 'No se encontro el auxiliar seguro de Firewall.' }
            $command = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$helperPath`" -Action Block -Program `"%1`""
            Set-ItemProperty -Path $commandPath -Name "(Default)" -Value $command
        }
        DisableCommand = {
            Remove-Item -Path "Registry::HKEY_CLASSES_ROOT\exefile\shell\blockinfirewall" -Recurse -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            Test-Path "Registry::HKEY_CLASSES_ROOT\exefile\shell\blockinfirewall"
        }
        RestartNeeded  = "Explorer"
    },
	[PSCustomObject]@{
        Name           = "Anadir 'Desbloquear de Firewall' al Menu Contextual"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Agrega una opcion al clic derecho para eliminar las reglas de bloqueo (entrada y salida) creadas anteriormente para una aplicacion, restaurando su acceso a Internet."
        Method         = "Command"
        EnableCommand  = {
            $keyPath = "Registry::HKEY_CLASSES_ROOT\exefile\shell\removefromfirewall"
            New-Item -Path $keyPath -Force | Out-Null
            Set-ItemProperty -Path $keyPath -Name "(Default)" -Value "Restaurar acceso a Internet (Desbloquear)"
            Set-ItemProperty -Path $keyPath -Name "Icon" -Value "firewall.cpl"
            Set-ItemProperty -Path $keyPath -Name "HasLUAShield" -Value ""
            
            $commandPath = "$keyPath\command"
            New-Item -Path $commandPath -Force | Out-Null
            
            $helperPath = Join-Path $script:AegisScriptRoot 'Invoke-AegisFirewallAction.ps1'
            if (-not (Test-Path -LiteralPath $helperPath)) { throw 'No se encontro el auxiliar seguro de Firewall.' }
            $command = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$helperPath`" -Action Unblock -Program `"%1`""
            Set-ItemProperty -Path $commandPath -Name "(Default)" -Value $command
        }
        DisableCommand = {
            Remove-Item -Path "Registry::HKEY_CLASSES_ROOT\exefile\shell\removefromfirewall" -Recurse -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            Test-Path "Registry::HKEY_CLASSES_ROOT\exefile\shell\removefromfirewall"
        }
        RestartNeeded  = "Explorer"
    },
	[PSCustomObject]@{
        Name           = "Ocultar Icono 'Mas Informacion' de Spotlight"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Elimina el icono superpuesto 'Mas informacion sobre esta imagen' en el escritorio cuando se usa Windows Spotlight como fondo."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel"
        RegistryKey    = "{2cc5ca98-6485-489a-920e-b3e88a6ccce3}"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Anadir 'Copiar Ruta' al Menu Contextual"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Anade una opcion util al menu contextual para copiar la ruta completa de cualquier archivo o carpeta al portapapeles de forma segura."
        Method         = "Command"
        EnableCommand  = {
            $keyPath = "Registry::HKEY_CLASSES_ROOT\AllFilesystemObjects\shell\CopyPath"
            if (-not (Test-Path $keyPath)) { New-Item -Path $keyPath -Force | Out-Null }
            Set-ItemProperty -Path $keyPath -Name "(Default)" -Value "Copiar Ruta de Acceso"
            Set-ItemProperty -Path $keyPath -Name "Icon" -Value "imageres.dll,-5302"
            $commandPath = Join-Path -Path $keyPath -ChildPath "command"
            if (-not (Test-Path $commandPath)) { New-Item -Path $commandPath -Force | Out-Null }
            $command = 'powershell.exe -NoProfile -WindowStyle Hidden -Command "Set-Clipboard -Value ([Environment]::GetCommandLineArgs()[-1]) #" "%1"'
            Set-ItemProperty -Path $commandPath -Name "(Default)" -Value $command
        }
        DisableCommand = {
            $keyPath = "Registry::HKEY_CLASSES_ROOT\AllFilesystemObjects\shell\CopyPath"
            if (Test-Path $keyPath) {
                Remove-Item -Path $keyPath -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        CheckCommand   = { Test-Path "Registry::HKEY_CLASSES_ROOT\AllFilesystemObjects\shell\CopyPath\command" }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Deshabilitar Notificaciones y Centro de Accion"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Oculta el Centro de Accion y deshabilita las notificaciones emergentes (toasts)."
        Method         = "Command"
        EnableCommand  = {
            $expPol = "Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer"
            $pushPath = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\PushNotifications"
            if (-not (Test-Path $expPol)) { New-Item -Path $expPol -Force | Out-Null }
            if (-not (Test-Path $pushPath)) { New-Item -Path $pushPath -Force | Out-Null }
            Set-ItemProperty -Path $expPol -Name "DisableNotificationCenter" -Value 1 -Type DWord -Force
            Set-ItemProperty -Path $pushPath -Name "ToastEnabled" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            $expPol = "Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer"
            $pushPath = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\PushNotifications"
            if (Test-Path $expPol) { Set-ItemProperty -Path $expPol -Name "DisableNotificationCenter" -Value 0 -Type DWord -Force }
            if (Test-Path $pushPath) { Set-ItemProperty -Path $pushPath -Name "ToastEnabled" -Value 1 -Type DWord -Force }
        }
        CheckCommand   = {
            $val1 = (Get-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer" -Name "DisableNotificationCenter" -ErrorAction SilentlyContinue).DisableNotificationCenter
            $val2 = (Get-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\PushNotifications" -Name "ToastEnabled" -ErrorAction SilentlyContinue).ToastEnabled
            return ($val1 -eq 1 -and $val2 -eq 0)
        }
        RestartNeeded  = "Session"
    },
    [PSCustomObject]@{
        Name           = "Activar Modo Oscuro para Sistema y Apps"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Establece el tema oscuro como predeterminado para las aplicaciones y la interfaz del sistema."
        Method         = "Command"
        EnableCommand  = {
            Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "AppsUseLightTheme" -Value 0 -Type DWord -Force
            Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "SystemUsesLightTheme" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "AppsUseLightTheme" -Value 1 -Type DWord -Force
            Set-ItemProperty -Path "Registry::HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "SystemUsesLightTheme" -Value 1 -Type DWord -Force
        }
        CheckCommand   = {
            $val = (Get-ItemProperty -Path "Registry::HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name "AppsUseLightTheme" -ErrorAction SilentlyContinue).AppsUseLightTheme
            return $val -eq 0
        }
        RestartNeeded  = "None"
    },
	[PSCustomObject]@{
        Name           = "Deshabilitar Widgets y Noticias en la Barra de Tareas (Directiva)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Desactiva completamente la funcionalidad de Widgets/Noticias e Intereses en la barra de tareas."
        Method         = "Command"
        EnableCommand  = {
            # 1. Ajuste de Usuario (HKCU) - Con manejo de errores para evitar mensajes rojos
            $userPath = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
            try {
                if (-not (Test-Path $userPath)) { New-Item -Path $userPath -Force | Out-Null }
                Set-ItemProperty -Path $userPath -Name "TaskbarDa" -Value 0 -Type DWord -Force -ErrorAction Stop
            } catch {
                # Si falla (Permisos), no hacemos nada y dejamos que la Directiva HKLM se encargue
                Write-Log -LogLevel WARN -Message "No se pudo escribir TaskbarDa en HKCU (Permisos denegados). Se intentara via Directiva."
            }
            
            # 2. Directiva de Maquina (HKLM) - Esta es la que realmente manda
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Dsh"
            if (-not (Test-Path $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
            Set-ItemProperty -Path $policyPath -Name "AllowNewsAndInterests" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            # Intentamos eliminar ambas. Si alguna falla, continuamos silenciosamente.
            try { Remove-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarDa" -Force -ErrorAction SilentlyContinue } catch {}
            try { Remove-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Dsh" -Name "AllowNewsAndInterests" -Force -ErrorAction SilentlyContinue } catch {}
        }
        CheckCommand   = {
            # Verificamos valores (usando SilentlyContinue por si no existen)
            $userVal = (Get-ItemProperty -Path "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarDa" -ErrorAction SilentlyContinue).TaskbarDa
            $policyVal = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Dsh" -Name "AllowNewsAndInterests" -ErrorAction SilentlyContinue).AllowNewsAndInterests
            
            # Logica: Si ALGUNO de los dos es 0, visualmente los widgets desaparecen.
            $isUserDisabled = ($null -ne $userVal) -and ($userVal -eq 0)
            $isPolicyDisabled = ($null -ne $policyVal) -and ($policyVal -eq 0)
            
            return ($isUserDisabled -or $isPolicyDisabled)
        }
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Activar Mensajes Detallados de Inicio de Sesion"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Muestra informacion detallada sobre los procesos que se estan cargando durante el inicio y cierre de sesion."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
        RegistryKey    = "VerboseStatus"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Anadir 'Finalizar Tarea' al Menu Contextual de la Barra de Tareas"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Agrega una opcion para forzar el cierre de programas al hacer clic derecho en su icono de la barra de tareas (Windows 11 23H2 hasta 26H2)."
        Method         = "Registry"
        MinimumBuild   = 22621
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "TaskbarEndTask"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
	[PSCustomObject]@{
        Name           = "Deshabilitar Busqueda Web en Menu Inicio (Directiva GPO)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Elimina completamente los resultados web de Bing y las sugerencias en linea de la caja de busqueda usando la ruta oficial Windows\Explorer (efectivo en Windows 10 y 11 hasta 26H2)."
        Method         = "Command"
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer'; Name='DisableSearchBoxSuggestions'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Name='DisableSearchBoxSuggestions'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name='DisableWebSearch'},
                @{Path='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name='ConnectedSearchUseWeb'},
                @{Path='Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search'; Name='BingSearchEnabled'}
            )
        }
        RestoreCommand = { param($snapshot) Restore-AegisRegistryValuesSnapshot -Values @($snapshot) }
        EnableCommand  = {
            # Ruta oficial donde Windows 10/11 22H2-26H2 lee DisableSearchBoxSuggestions
            $expCu = "Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer"
            $expLm = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer"
            if (-not (Test-Path -LiteralPath $expCu)) { New-Item -Path $expCu -Force | Out-Null }
            if (-not (Test-Path -LiteralPath $expLm)) { New-Item -Path $expLm -Force | Out-Null }
            Set-ItemProperty -LiteralPath $expCu -Name "DisableSearchBoxSuggestions" -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $expLm -Name "DisableSearchBoxSuggestions" -Value 1 -Type DWord -Force

            # Directivas complementarias de Windows Search
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
            if (-not (Test-Path -LiteralPath $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $policyPath -Name "DisableWebSearch" -Value 1 -Type DWord -Force
            Set-ItemProperty -LiteralPath $policyPath -Name "ConnectedSearchUseWeb" -Value 0 -Type DWord -Force
            
            # Ajuste de usuario
            $searchCu = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search"
            if (-not (Test-Path -LiteralPath $searchCu)) { New-Item -Path $searchCu -Force | Out-Null }
            Set-ItemProperty -LiteralPath $searchCu -Name "BingSearchEnabled" -Value 0 -Type DWord -Force
        }
        DisableCommand = {
            Remove-ItemProperty -LiteralPath "Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -Force -ErrorAction SilentlyContinue
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
            if (Test-Path -LiteralPath $policyPath) {
                Remove-ItemProperty -LiteralPath $policyPath -Name "DisableWebSearch" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -LiteralPath $policyPath -Name "ConnectedSearchUseWeb" -Force -ErrorAction SilentlyContinue
                Remove-ItemProperty -LiteralPath $policyPath -Name "DisableSearchBoxSuggestions" -Force -ErrorAction SilentlyContinue
            }
            Remove-ItemProperty -LiteralPath "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search" -Name "BingSearchEnabled" -Force -ErrorAction SilentlyContinue
        }
        CheckCommand   = {
            $valCu = (Get-ItemProperty -LiteralPath "Registry::HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -ErrorAction SilentlyContinue).DisableSearchBoxSuggestions
            $valLm = (Get-ItemProperty -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -ErrorAction SilentlyContinue).DisableSearchBoxSuggestions
            return ($valCu -eq 1 -or $valLm -eq 1)
        }
        RestartNeeded  = "Explorer"
    },
	[PSCustomObject]@{
        Name           = "Mostrar Extensiones de Archivo (Seguridad)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Obliga al Explorador a mostrar siempre la extension de los archivos (.exe, .bat, .txt). Fundamental para detectar malware disfrazado."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "HideFileExt"
        EnabledValue   = 0  # 0 = Mostrar (No ocultar)
        DefaultValue   = 1  # 1 = Ocultar
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
	[PSCustomObject]@{
        Name           = "Desactivar Atajo de Teclas Especiales (Sticky Keys)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Evita que aparezca el dialogo de 'Teclas Especiales' al presionar Shift 5 veces. Vital para gaming."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Control Panel\Accessibility\StickyKeys"
        RegistryKey    = "Flags"
        EnabledValue   = "506" # Valor magico que desactiva el atajo
        DefaultValue   = "510" # Valor por defecto
        RegistryType   = "String"
        RestartNeeded  = "Session"
    },
	[PSCustomObject]@{
        Name           = "Forzar Cierre de Apps al Apagar (AutoEndTasks)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Evita que Windows te pregunte si quieres cerrar programas abiertos al apagar. ADVERTENCIA: Puede causar perdida de datos no guardados."
        Method         = "Registry"
        RiskLevel      = "High"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Control Panel\Desktop"
        RegistryKey    = "AutoEndTasks"
        EnabledValue   = "1"
        DefaultValue   = "0"
        RegistryType   = "String"
        RestartNeeded  = "Session"
    },
	[PSCustomObject]@{
        Name           = "Abrir Explorador en 'Este Equipo' (No Acceso Rapido)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Al abrir el explorador de archivos, muestra tus discos y carpetas directamente en lugar de la lista de 'Archivos recientes' o 'Acceso rapido'."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "LaunchTo"
        EnabledValue   = 1 # 1 = Este Equipo, 2 = Acceso Rapido
        DefaultValue   = 2
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Desactivar 'Aero Shake' (Agitar ventana para minimizar)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Evita que todas las ventanas se minimicen accidentalmente si mueves el mouse rapidamente mientras arrastras una ventana."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "DisallowShaking"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Habilitar Rutas Largas de Windows (>260 Caracteres)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Elimina el limite historico MAX_PATH de 260 caracteres en las APIs Win32. Muy util para respaldos profundos, Git, Node.js, Python y herramientas de desarrollo."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\FileSystem"
        RegistryKey    = "LongPathsEnabled"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Reboot"
    },
    [PSCustomObject]@{
        Name           = "Activar Historial del Portapapeles (Win + V)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Habilita el historial multiple del portapapeles local (accesible con Win + V) sin activar la sincronizacion en la nube."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Clipboard"
        RegistryKey    = "EnableClipboardHistory"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },
    [PSCustomObject]@{
        Name           = "Mostrar Archivos y Carpetas Ocultos en el Explorador"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Muestra archivos y carpetas con atributo Oculto (como AppData o ProgramData) directamente en el Explorador de archivos."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "Hidden"
        EnabledValue   = 1
        DefaultValue   = 2
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Abrir Ventanas del Explorador en Proceso Independiente"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Aisla cada ventana de carpeta en un proceso propio. Si una carpeta o unidad de red se bloquea, no cuelga ni reinicia la barra de tareas ni el escritorio."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "SeparateProcess"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "No Combinar Botones de la Barra de Tareas (Mostrar Etiquetas)"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Muestra cada ventana abierta con su etiqueta individual en la barra de tareas en lugar de agruparlas por aplicacion (Windows 10 y 11 23H2-26H2)."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "TaskbarGlomLevel"
        EnabledValue   = 2
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "Explorer"
    },
    [PSCustomObject]@{
        Name           = "Mostrar Segundos en el Reloj de la Barra de Tareas"
        Category       = "Comportamiento del Sistema y UI"
        Description    = "Muestra los segundos en el reloj del area de notificacion. Muy util para soporte tecnico y correlacion de eventos en logs."
        Method         = "Registry"
        RegistryPath   = "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        RegistryKey    = "ShowSecondsInSystemClock"
        EnabledValue   = 1
        DefaultValue   = 0
        RegistryType   = "DWord"
        RestartNeeded  = "None"
    },

	# --- Categoria: Extras ---
	[PSCustomObject]@{
        Name           = "Desinstalar OneDrive conservando datos"
        Category       = "Extras"
        Description    = "Desinstala OneDrive mediante su desinstalador oficial y aplica la directiva de bloqueo. Conserva la carpeta OneDrive y todos los datos del usuario; no fuerza una limpieza manual."
        Method         = "Command"
        RiskLevel      = "High"
        SnapshotCommand = {
            Get-AegisRegistryValuesSnapshot -Values @(
                @{Path='Registry::HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\OneDrive'; Name='DisableFileSyncNGSC'}
            )
        }
        RestoreCommand = {
            param($snapshot)
            Restore-AegisRegistryValuesSnapshot -Values @($snapshot)
            Write-Warning 'Se restauro la directiva previa. Si OneDrive fue desinstalado, debes reinstalarlo para recuperar el cliente.'
        }
        EnableCommand  = {
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\OneDrive"
            if (-not (Test-Path $policyPath)) { New-Item -Path $policyPath -Force | Out-Null }
            Set-ItemProperty -Path $policyPath -Name "DisableFileSyncNGSC" -Value 1 -Type DWord -Force

            foreach ($process in @(Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue)) {
                if ($process.MainWindowHandle -ne 0) { [void]$process.CloseMainWindow() }
            }
            Start-Sleep -Seconds 2

            $installerPath = $null
            $possiblePaths = @(
                "$env:SystemRoot\SysWOW64\OneDriveSetup.exe",
                "$env:SystemRoot\System32\OneDriveSetup.exe",
                "$env:LOCALAPPDATA\Microsoft\OneDrive\Update\OneDriveSetup.exe",
                "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDriveSetup.exe",
                "$env:ProgramFiles\Microsoft OneDrive\OneDriveSetup.exe",
                "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDriveSetup.exe"
            )

            foreach ($path in $possiblePaths) {
                if (Test-Path $path) {
                    $installerPath = $path
                    break
                }
            }

            if ($installerPath) {
                Write-Host "   - Desinstalador encontrado en: $installerPath" -ForegroundColor Cyan
                $result = Invoke-AegisNativeProcess -FilePath $installerPath -ArgumentList @('/uninstall') -TimeoutSeconds 900 -ValidExitCodes @(0,1641,3010)
                Write-Host "   - Desinstalador finalizado con codigo $($result.ExitCode)." -ForegroundColor Gray
            } else {
                throw "No se encontro el desinstalador oficial; no se realizara una limpieza manual que pueda borrar datos."
            }
            Write-Host "   - Los archivos de usuario y la carpeta OneDrive se conservaron." -ForegroundColor Green
        }
        DisableCommand = { 
            # Para reactivar, eliminamos la directiva que lo bloquea
            $policyPath = "Registry::HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\OneDrive"
            if (Test-Path $policyPath) { Remove-ItemProperty -Path $policyPath -Name "DisableFileSyncNGSC" -Force -ErrorAction SilentlyContinue }
            
            Write-Warning "La directiva de bloqueo ha sido eliminada."
            Write-Warning "Debes descargar e instalar OneDrive manualmente desde el sitio web de Microsoft para recuperarlo." 
        }
        CheckCommand   = {
            # Se considera "Activado" (es decir, el Tweak aplicado y OneDrive eliminado) si la directiva existe
            $policyValue = (Get-ItemProperty -Path "Registry::HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows\OneDrive" -Name "DisableFileSyncNGSC" -ErrorAction SilentlyContinue).DisableFileSyncNGSC
            return ($null -ne $policyValue -and $policyValue -eq 1)
        }
        RestartNeeded  = "Reboot"
    }
)

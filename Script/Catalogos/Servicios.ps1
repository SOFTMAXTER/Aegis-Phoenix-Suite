# --- CATALOGO CENTRAL DE SERVICIOS ---
# Define todos los servicios gestionables, su proposito, categoria y estado por defecto.
# Esto hace que la funcion sea facilmente extensible.
$script:ServiceCatalog = @(
    # Categoria: Estandar (Servicios que a menudo se pueden desactivar para liberar recursos)
    [PSCustomObject]@{
        Name               = "Fax"
        Description        = "Permite enviar y recibir faxes. Innecesario si no se usa un modem de fax."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "Spooler"
        Description        = "Cola de impresion (Print Spooler). Gestiona los trabajos de impresion. Desactivar si no se utiliza ninguna impresora (fisica o virtual como PDF)."
        Category           = "Estandar"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "RemoteRegistry"
        Description        = "Permite a usuarios remotos modificar el registro. Se recomienda desactivarlo por seguridad."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SysMain"
        Description        = "Mantiene y mejora el rendimiento del sistema (antes Superfetch). Puede causar uso de disco en HDD."
        Category           = "Estandar"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "TabletInputService"
        Description        = "Habilita el teclado tactil y panel de escritura (Windows 10 y W11 21H2). En Windows 11 22H2-26H2 fue reemplazado por TextInputManagementService (que NO debe desactivarse)."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
	},
    [PSCustomObject]@{
        Name               = "WalletService"
        Description        = "Servicio del sistema para la Cartera de Windows. Innecesario si no se utiliza."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
	[PSCustomObject]@{
        Name               = "wisvc"
        Description        = "Gestiona la participacion en el programa Windows Insider. Innecesario si no se usan compilaciones de prueba."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
	},
	[PSCustomObject]@{
        Name               = "AJRouter"
        Description        = "Relacionado con la comunicacion de dispositivos IoT (Internet de las Cosas). Innecesario para la mayoria de usuarios."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
	},	
	[PSCustomObject]@{
        Name               = "MapsBroker"
        Description        = "Para la aplicacion 'Mapas de Windows'. Si usas otros servicios de mapas (Google/Waze), es innecesario."
        Category           = "Estandar"
        DefaultStartupType = "Automatic"
	},
	[PSCustomObject]@{
        Name               = "icssvc"
        Description        = "Permite compartir una conexion a internet con otros dispositivos (Hotspot movil). Innecesario si no se usa esta funcion."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
	},
    [PSCustomObject]@{
        Name               = "WSearch"
        Description        = "Indexacion de contenido para busquedas rapidas de archivos y Outlook de escritorio. Desactivarlo ahorra disco/CPU pero vuelve mas lentas las busquedas locales."
        Category           = "Estandar"
        DefaultStartupType = "Automatic"
    },
	[PSCustomObject]@{
        Name               = "fhsvc"
        Description        = "Servicio de Historial de Archivos. Innecesario si usas otro software de backup o no lo utilizas."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "TrkWks"
        Description        = "Mantiene los accesos directos a archivos que se mueven en unidades NTFS. Bajo impacto, seguro de desactivar."
        Category           = "Estandar"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "RetailDemo"
        Description        = "Ejecuta una demo del sistema operativo para equipos de exhibicion en tiendas. Inutil para usuarios finales."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
	[PSCustomObject]@{
        Name               = "DPS"
        Description        = "Servicio de directivas de diagnostico. Si no usas los solucionadores de problemas integrados de Windows, puedes desactivarlo para ahorrar recursos."
        Category           = "Estandar"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "WdiServiceHost"
        Description        = "Host de servicio de diagnostico. Junto con DPS, es parte de la telemetria de errores y solucion de problemas. Seguro de desactivar si prefieres rendimiento."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "WdiSystemHost"
        Description        = "Host del sistema de diagnostico. Componente hermano de WdiServiceHost. Desactivarlo reduce la actividad de diagnostico en segundo plano."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "PcaSvc"
        Description        = "Asistente para la compatibilidad de programas. Supervisa instalaciones y muestra avisos molestos de '¿Este programa se instalo correctamente?'. Seguro de desactivar."
        Category           = "Estandar"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "FontCache3.0.0.0"
        Description        = "Servicio heredado de cache de fuentes de Windows Presentation Foundation (WPF). Generalmente seguro de desactivar."
        Category           = "Estandar"
        DefaultStartupType = "Manual"
    },
    # Categoria: IA y Telemetria (incluye servicios de Windows 11 24H2 / 25H2 / 26H2)
    [PSCustomObject]@{
        Name               = "DiagTrack"
        Description        = "Servicio de telemetria principal (Connected User Experiences and Telemetry). Desactivarlo mejora la privacidad y reduce trafico en segundo plano."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "dmwappushservice"
        Description        = "Enrutamiento de mensajes push WAP (telemetria y administracion MDM). Seguro de desactivar junto con DiagTrack en equipos domesticos."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "WSAIFabricSvc"
        Description        = "Windows AI Components Host (Windows 11 24H2-26H2). Gestiona componentes locales de IA (Copilot+, Click to Do). Desactivarlo libera RAM si no usas IA nativa."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "Whesvc"
        Description        = "Windows Health and Optimized Experiences (Windows 11 24H2-26H2). Recopila trazas locales de diagnostico de rendimiento y salud en segundo plano."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "InventorySvc"
        Description        = "Inventory and Compatibility Appraisal (Windows 11 25H2-26H2). Evalua inventario de aplicaciones y telemetria de compatibilidad en segundo plano."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "diagnosticshub.standardcollector.service"
        Description        = "Recopilador estandar del concentrador de diagnostico de Microsoft (ETW/Visual Studio). Innecesario si no depuras ni perfilas aplicaciones."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "TroubleshootingSvc"
        Description        = "Servicio de solucion de problemas recomendado. Ejecuta diagnosticos automaticos de Windows en segundo plano."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "WerSvc"
        Description        = "Servicio de informe de errores. Envia datos de fallos a Microsoft cuando una aplicacion se cierra inesperadamente. Seguro de desactivar."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "wercplsupport"
        Description        = "Soporte de Panel de control de Informes de problemas. Complemento heredado de WerSvc; seguro de desactivar."
        Category           = "IA y Telemetria"
        DefaultStartupType = "Manual"
    },
    # Categoria: Avanzado/Opcional (Servicios para funciones especificas)
    [PSCustomObject]@{
        Name               = "FontCache"
        Description        = "Optimiza el rendimiento almacenando fuentes en cache. ADVERTENCIA: Desactivarlo ahorra poca RAM (~10 MB) y puede ralentizar el arranque de apps y fuentes WinUI."
        Category           = "Avanzado"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "TermService"
        Description        = "Permite a los usuarios conectarse de forma remota al equipo usando Escritorio Remoto (RDP)."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "WMPNetworkSvc"
        Description        = "Comparte bibliotecas de Windows Media Player con otros dispositivos de la red."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
	[PSCustomObject]@{
        Name               = "lfsvc"
        Description        = "Permite a las aplicaciones acceder a la ubicacion GPS y de red del equipo. Desactivar por privacidad si no se usa."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
	},
	[PSCustomObject]@{
        Name               = "CscService"
        Description        = "Servicio de Archivos sin conexion, para acceder a recursos compartidos de red sin conexion. Innecesario en equipos domesticos."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
	},
	 [PSCustomObject]@{
        Name               = "StiSvc"
        Description        = "Servicio de Adquisicion de Imagenes de Windows (WIA). Necesario para escaneres y camaras antiguas."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SSDPSRV"
        Description        = "Descubre dispositivos en la red local (servidores multimedia, impresoras). Innecesario si no se comparte multimedia."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "upnphost"
        Description        = "Permite alojar dispositivos UPnP en la red. Similar a SSDPSRV, innecesario si no se comparte en red."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
	[PSCustomObject]@{
        Name               = "WbioSrvc"
        Description        = "Servicio Biometrico de Windows. Se puede desactivar si no usas huella dactilar o reconocimiento facial (Hello)."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
	[PSCustomObject]@{
        Name               = "GraphicsPerfSvc"
        Description        = "Monitoriza el rendimiento grafico. Rara vez necesario a menos que uses herramientas de diagnostico de GPU especificas."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "Wecsvc"
        Description        = "Recopilador de eventos de Windows. Reune eventos de otros equipos en la red. Innecesario para usuarios domesticos."
        Category           = "Avanzado"
        DefaultStartupType = "Manual"
    },
	# Red y Conectividad
	[PSCustomObject]@{
        Name               = "iphlpsvc"
        Description        = "Aplicacion auxiliar IP (tuneles IPv6, Teredo, portproxy). ADVERTENCIA: Desactivarlo puede afectar multijugador Xbox Live, WSL2 y reglas netsh portproxy."
        Category           = "Red y Conectividad"
        DefaultStartupType = "Automatic"
    },
    [PSCustomObject]@{
        Name               = "lmhosts"
        Description        = "Aplicacion auxiliar de NetBIOS sobre TCP/IP. Protocolo de red antiguo para compartir archivos. Innecesario en redes modernas (usa SMB directo)."
        Category           = "Red y Conectividad"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SharedAccess"
        Description        = "Conexion compartida a Internet (ICS). ADVERTENCIA: Usado internamente por Hyper-V (Default Switch), WSL2, Docker y Windows Sandbox (via HNS). NO desactivar si usas virtualizacion."
        Category           = "Red y Conectividad"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "TapiSrv"
        Description        = "Telefonia. Proporciona soporte TAPI para programas antiguos, modems y fax. Totalmente obsoleto para la mayoria de usuarios modernos."
        Category           = "Legacy/Obsoleto"
        DefaultStartupType = "Manual"
    },
	# Legacy/Obsoleto
    [PSCustomObject]@{
        Name               = "WPDBusEnum"
        Description        = "Servicio de enumeracion de dispositivos portatiles. Sincroniza contenido con reproductores MP3/celulares antiguos en Windows Media Player. Rara vez necesario hoy dia."
        Category           = "Legacy/Obsoleto"
        DefaultStartupType = "Manual"
    },
	# Realidad Mixta
    [PSCustomObject]@{
        Name               = "MixedRealityOpenXRSvc"
        Description        = "Windows Mixed Reality OpenXR Service. Habilita funciones para cascos de realidad mixta. Si no tienes hardware VR/AR, es bloatware puro."
        Category           = "Realidad Mixta"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "spectrum"
        Description        = "Windows Perception Service. Gestiona la percepcion espacial para realidad virtual y aumentada (HoloLens). Innecesario para uso de escritorio estandar."
        Category           = "Realidad Mixta"
        DefaultStartupType = "Manual"
    },
	# Seguridad Corporativa
	[PSCustomObject]@{
        Name               = "Netlogon"
        Description        = "Mantiene un canal seguro entre este equipo y el controlador de dominio. Si tu PC es domestico y no pertenece a un dominio empresarial, es totalmente innecesario."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SCardSvr"
        Description        = "Tarjeta inteligente (Smart Card). Administra el acceso a lectores fisicos de tarjetas inteligentes o DNIe. Innecesario en equipos sin lector."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "ScDeviceEnum"
        Description        = "Servicio de enumeracion de dispositivos de tarjeta inteligente. Acompana a SCardSvr; innecesario sin lectores Smart Card."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SCPolicySvc"
        Description        = "Directiva de extraccion de tarjetas inteligentes. Bloquea el escritorio al retirar una tarjeta inteligente corporativa."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "CertPropSvc"
        Description        = "Propagacion de certificados. Copia certificados de usuario y raiz desde tarjetas inteligentes al almacen local."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SessionEnv"
        Description        = "Configuracion de Escritorio Remoto. Gestiona sesiones y politicas de RDP (acompanante de TermService)."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "UmRdpService"
        Description        = "Redirector de puertos en modo usuario de Escritorio Remoto. Redirige impresoras/unidades en sesiones RDP (acompanante de TermService)."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "PeerDistSvc"
        Description        = "BranchCache. Almacena en cache contenido de redes empresariales WAN. Innecesario en equipos domesticos."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "AssignedAccessManagerSvc"
        Description        = "Modo Quiosco / Acceso asignado. Restringe un equipo publico a una sola aplicacion; innecesario en PCs personales."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "RemoteAccess"
        Description        = "Enrutamiento y acceso remoto (RRAS). Solo necesario si el PC actua como enrutador o servidor VPN entrante."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Disabled"
    },
    [PSCustomObject]@{
        Name               = "McpManagementService"
        Description        = "Universal Print Management Service (Windows 11 24H2-26H2). Gestiona impresoras en la nube de Microsoft 365; innecesario en entornos domesticos."
        Category           = "Seguridad Corporativa"
        DefaultStartupType = "Manual"
    },
    # Categoria: Opcional
    [PSCustomObject]@{
        Name               = "XblAuthManager"
        Description        = "Servicio de autenticacion de Xbox Live. Desactivar si no se usan juegos de la Store o la Game Bar."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "XblGameSave"
        Description        = "Servicio para guardar partidas de juegos de Xbox Live en la nube. Innecesario si no se usa esta funcion."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "XboxGipSvc"
        Description        = "Servicio de gestion de accesorios de Xbox. Innecesario si no se conectan perifericos de Xbox al PC."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "XboxNetApiSvc"
        Description        = "Servicio de red de Xbox Live. Desactivar si no se usan las funciones online de la plataforma Xbox."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
	[PSCustomObject]@{
        Name               = "WpcMonSvc"
        Description        = "Servicio de Control Parental. Innecesario si no se gestionan cuentas de menores en el equipo."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
	},
	[PSCustomObject]@{
        Name               = "PhoneSvc"
        Description        = "Servicio de telefono. Gestiona el estado de telefonia en el dispositivo. Generalmente vinculado a la app 'Enlace Movil'. Si no la usas, desactivalo."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SEMgrSvc"
        Description        = "Administrador de pagos y NFC/SE. Gestiona pagos sin contacto y chips NFC; innecesario en equipos sin hardware NFC."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SensrSvc"
        Description        = "Servicio de supervision de sensores (luz ambiental, brillo automatico). Innecesario en PCs de escritorio."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SensorService"
        Description        = "Servicio de sensores (rotacion de pantalla, giroscopio). Innecesario en PCs de escritorio sin pantalla tactil."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "SensorDataService"
        Description        = "Servicio de datos de sensores. Complementa a SensorService en portatiles/tablets; innecesario en escritorio."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "bthserv"
        Description        = "Servicio de compatibilidad con Bluetooth. ADVERTENCIA: Desactivar SOLO en equipos de escritorio que nunca usen dispositivos Bluetooth."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "BTAGService"
        Description        = "Servicio de puerta de enlace de audio Bluetooth (manos libres y llamadas). Desactivar solo si no usas auriculares Bluetooth."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "BthAvctpSvc"
        Description        = "Servicio AVCTP de Bluetooth (controles multimedia de audio). Desactivar solo si no usas dispositivos de audio Bluetooth."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    },
    [PSCustomObject]@{
        Name               = "NaturalAuthentication"
        Description        = "Autenticacion natural / Bloqueo dinamico con dispositivos emparejados. Innecesario si no usas desbloqueo/bloqueo por proximidad."
        Category           = "Opcional"
        DefaultStartupType = "Manual"
    }
)
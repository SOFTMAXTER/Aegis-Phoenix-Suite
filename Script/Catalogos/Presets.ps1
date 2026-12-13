# Catalogo de presets y perfiles integrados de Aegis Phoenix Suite.
# Se carga desde AegisPhoenixSuite.ps1 junto con los demas catalogos.
# Cada preset referencia StableIds SHA-256 de Ajustes y nombres canonicos de Servicios
# para ser 100% independiente del idioma de la interfaz.

$script:AegisBuiltInPresets = @(
    [PSCustomObject]@{
        Id           = 'recommended'
        NameKey      = 'presets.builtin.recommended.name'
        DescKey      = 'presets.builtin.recommended.desc'
        DefaultName  = 'Recomendado (Seguro)'
        DefaultDesc  = 'Optimizaciones seguras de fluidez, usabilidad, seguridad básica y privacidad sin funciones riesgosas.'
        TweakIds     = @(
            'FDF2744BC782B687', # Eliminar Retraso Visual de Menus
            '7F2B8D0C00D2E170', # Deshabilitar Retraso de Apps de Inicio
            '335EC5A89B770FD6', # Aumentar Cache de Iconos (4 MB)
            '27AF6B48E26E3DA3', # Desactivar Ultimo Acceso NTFS (Ahorro SSD)
            '631D5C0E13B339AD', # Informacion Detallada en BSOD
            '31442C38D8284EC0', # Mostrar Extensiones de Archivo
            '6A90148557F95081', # Abrir Explorador en Este Equipo
            'BAA66BBCCA67D7E1', # Rutas Largas (>260 Caracteres)
            '1BB2DD1CCB6697F1', # Anadir 'Finalizar Tarea' en Barra de Tareas
            '0798E0158B065510', # Proteccion PUA en Defender
            'C23CABF4EBB62D20', # Deshabilitar AutoRun USB
            '8082863653B790E8', # Desactivar ID de Publicidad
            'B4837EC57360BF3B', # Bloquear Apps Patrocinadas
            'F672C2ED58DE0E3A'  # Desactivar Consejos y Anuncios
        )
        ServiceNames = @(
            'Fax',
            'RemoteRegistry',
            'RetailDemo',
            'wisvc',
            'DiagTrack',
            'dmwappushservice',
            'WerSvc',
            'wercplsupport'
        )
    },
    [PSCustomObject]@{
        Id           = 'privacy_ai'
        NameKey      = 'presets.builtin.privacy_ai.name'
        DescKey      = 'presets.builtin.privacy_ai.desc'
        DefaultName  = 'Privacidad y Anti-IA'
        DefaultDesc  = 'Reduce telemetría, rastreo publicitario, Copilot, Recall, Click to Do y funciones intrusivas en Edge e Inicio.'
        TweakIds     = @(
            '44D36DAA455EAD21', # Deshabilitar Windows Copilot
            '83801CE817EA23E6', # Desactivar Boton Copilot y Barra Lateral en Edge
            'A4AC61384DF86AAC', # Deshabilitar Windows Recall
            'A2C1C35A56C866A9', # Deshabilitar 'Click to Do'
            '5D277234DBB962A2', # Deshabilitar Funciones IA en Paint y Bloc de Notas
            '069479D73115887A', # Politicas Restrictivas en Microsoft Edge
            '9B29A6968BDB5220', # Deshabilitar Telemetria Edge
            '8082863653B790E8', # Desactivar ID de Publicidad
            '5128B704A6C5C042', # Desactivar Experiencias Personalizadas
            '86684CBEC69A7FB2', # Deshabilitar Historial de Actividad
            '6B802C7405015D75', # Deshabilitar Personalizacion de Entrada
            '58B7836888FFBA46', # Deshabilitar Cortana
            '2727DA0F4094AF64', # Desactivar Telemetria de Busqueda
            'A4D965C19EEF7D98', # Deshabilitar Busqueda Web en Menu Inicio
            'EBCAA4A865473085', # Deshabilitar Publicidad en Menu Inicio
            'AC603728C9261B32', # Deshabilitar Search Highlights
            '065163CEFEA3A88D', # Ocultar Notificaciones Cuenta Microsoft en Inicio
            'B4837EC57360BF3B', # Bloquear Apps Patrocinadas
            'F672C2ED58DE0E3A', # Desactivar Consejos y Anuncios
            '16D0A78C85260D6B', # Desactivar Informe de Errores de Windows
            '647626FAF464AD19'  # Desactivar Optimizacion de Entrega P2P
        )
        ServiceNames = @(
            'DiagTrack',
            'dmwappushservice',
            'WSAIFabricSvc',
            'Whesvc',
            'InventorySvc',
            'diagnosticshub.standardcollector.service',
            'TroubleshootingSvc',
            'WerSvc',
            'wercplsupport',
            'DPS',
            'WdiServiceHost',
            'WdiSystemHost',
            'lfsvc'
        )
    },
    [PSCustomObject]@{
        Id           = 'gaming'
        NameKey      = 'presets.builtin.gaming.name'
        DescKey      = 'presets.builtin.gaming.desc'
        DefaultName  = 'Gaming y Baja Latencia'
        DefaultDesc  = 'Activa Game Mode, HAGS y optimizaciones de juegos en ventana; quita aceleración del ratón, Sticky Keys y DVR en segundo plano.'
        TweakIds     = @(
            '96D5F34545439A3E', # Activar Game Mode
            '5A27C9FDE4332B66', # Optimizaciones para Juegos en Ventana
            '66EDF161220829A4', # Habilitar HAGS
            '3E9CAA4BF78987C1', # Deshabilitar Barra de Juegos y DVR
            'FA045F46AF232BBC', # Desactivar Aceleracion del Raton
            '21C92576C8DD37EB', # Desactivar Sticky Keys
            '7F2B8D0C00D2E170', # Deshabilitar Retraso de Apps de Inicio
            'FDF2744BC782B687', # Eliminar Retraso Visual de Menus
            '27AF6B48E26E3DA3', # Desactivar Ultimo Acceso NTFS
            '971ABCF15C2F7953', # Limitar CPU de Defender al 25%
            '647626FAF464AD19', # Desactivar Optimizacion de Entrega P2P
            '069479D73115887A'  # Politicas Restrictivas en Edge (evitar procesos en segundo plano)
        )
        ServiceNames = @(
            'DiagTrack',
            'dmwappushservice',
            'WSAIFabricSvc',
            'Whesvc',
            'InventorySvc',
            'WerSvc',
            'wercplsupport',
            'RetailDemo',
            'Fax',
            'RemoteRegistry',
            'MapsBroker',
            'MixedRealityOpenXRSvc',
            'spectrum'
        )
    },
    [PSCustomObject]@{
        Id           = 'laptop_battery'
        NameKey      = 'presets.builtin.laptop_battery.name'
        DescKey      = 'presets.builtin.laptop_battery.desc'
        DefaultName  = 'Portátil y Autonomía'
        DefaultDesc  = 'Ahorra batería y mejora la seguridad en portátiles omitiendo cambios de energía/hibernación/bloqueo críticos.'
        TweakIds     = @(
            'CD4B203B7E1A57F1', # Desactivar Efectos de Transparencia
            '4EAD241A33AFAAED', # Bloquear Ejecucion de Apps en Segundo Plano
            '647626FAF464AD19', # Desactivar Optimizacion de Entrega P2P
            '971ABCF15C2F7953', # Limitar CPU Defender al 25%
            '27AF6B48E26E3DA3', # Desactivar Ultimo Acceso NTFS
            '141CA72B02256A03', # Deshabilitar Widgets y Noticias
            '069479D73115887A', # Politicas Restrictivas Edge
            '44D36DAA455EAD21', # Deshabilitar Copilot
            '8082863653B790E8', # Desactivar ID Publicidad
            'B4837EC57360BF3B', # Bloquear Apps Patrocinadas
            'F672C2ED58DE0E3A', # Desactivar Consejos y Anuncios
            '317D75823DC1172A'  # Desactivar LLMNR (seguridad en Wi-Fi publico)
        )
        ServiceNames = @(
            'Fax',
            'RemoteRegistry',
            'RetailDemo',
            'DiagTrack',
            'dmwappushservice',
            'WSAIFabricSvc',
            'Whesvc',
            'InventorySvc',
            'WerSvc',
            'wercplsupport',
            'MixedRealityOpenXRSvc',
            'spectrum'
        )
    },
    [PSCustomObject]@{
        Id           = 'desktop_clean_ui'
        NameKey      = 'presets.builtin.desktop_clean_ui.name'
        DescKey      = 'presets.builtin.desktop_clean_ui.desc'
        DefaultName  = 'Escritorio Clásico y Limpio'
        DefaultDesc  = 'Restaura menú contextual completo, alineación a la izquierda, Explorador compacto y desactiva servicios típicos no usados en PC de escritorio.'
        TweakIds     = @(
            'B802340390ED1F6B', # Menu Contextual Clasico
            '2C883E8FFDF344D1', # Barra de Tareas a la Izquierda
            'B4D2ECE46C62AD3D', # Vista Compacta en Explorador
            '6A90148557F95081', # Abrir Explorador en Este Equipo
            '31442C38D8284EC0', # Mostrar Extensiones de Archivo
            '5510031259DB296F', # Ocultar Chat/Teams
            '141CA72B02256A03', # Deshabilitar Widgets y Noticias
            'AC603728C9261B32', # Deshabilitar Search Highlights
            'AC5F3FBEC57A3C60', # Eliminar Seccion 'Recomendado'
            'FFA7B0A2A2248EA0', # Ocultar Galeria en Explorador
            '0AB5EB0DE4AFBAB6', # Ocultar Phone Link en Inicio
            '8AF32109DFE27C58', # Ocultar Icono Spotlight
            '1BB2DD1CCB6697F1', # Anadir Finalizar Tarea
            'D7C80997A4AA3FB6', # Anadir Copiar Ruta
            'FDF2744BC782B687'  # Eliminar Retraso Visual de Menus
        )
        ServiceNames = @(
            'Fax',
            'RemoteRegistry',
            'RetailDemo',
            'TabletInputService',
            'WalletService',
            'wisvc',
            'AJRouter',
            'MapsBroker',
            'DiagTrack',
            'dmwappushservice',
            'WSAIFabricSvc',
            'WerSvc',
            'wercplsupport',
            'TapiSrv',
            'WPDBusEnum',
            'MixedRealityOpenXRSvc',
            'spectrum',
            'SensrSvc',
            'SensorService',
            'SensorDataService',
            'SEMgrSvc',
            'AssignedAccessManagerSvc'
        )
    }
)

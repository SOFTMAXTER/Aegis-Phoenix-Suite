# Aegis Phoenix Suite v4.9.7 by SOFTMAXTER

<p align="center">
  <img width="240" height="240" alt="Aegis Phoenix Logo" src="https://github.com/user-attachments/assets/0ccf3143-8d95-44b8-bfef-c16865d6c874" />
</p>

**Aegis Phoenix Suite** es un completo script de PowerShell diseñado para simplificar la administración, optimización y mantenimiento de los sistemas operativos Windows 10 y 11. El script encapsula complejas operaciones de `DISM`, directivas de registro, `PowerShell` y gestores de paquetes en una interfaz híbrida que combina la eficiencia de la consola con la usabilidad de **nuevas interfaces gráficas (GUI)** modernas y fáciles de usar.

Fue creado para administradores de TI, técnicos de soporte y entusiastas de Windows que necesitan aplicar una amplia gama de mejoras, reparaciones y personalizaciones de manera eficiente, controlada y reversible.

## Novedades en la Versión v4.9.7 (Changelog)

* **Nuevo Motor de Menús de Consola (`Modulo-UI.ps1`)**: Navegación por teclado (`↑ ↓`, `Enter`, `Esc`), paneles con la descripción de cada opción y ajuste automático del texto al ancho de la consola.
* **Menú Principal Reorganizado en 5 Secciones**: Diagnóstico e informes, Mantenimiento y limpieza, Aplicaciones y servicios, Configuración del equipo y Respaldos y recuperación.
* **Gestión de Software con UniGetUI**: El módulo multi-motor (`Winget`/`Chocolatey`) fue reemplazado por UniGetUI; se puede abrir su página oficial de descarga o instalarlo automáticamente con `Winget`.
* **Catálogo de Ajustes Ampliado (77 → 102 tweaks)**: Rutas largas, Almacenamiento Reservado, LLMNR, AutoRun en USB, protección PUA en Defender, `Click to Do`, funciones de IA en Paint/Bloc de Notas, Modo de Juego, historial del portapapeles y más opciones del Explorador y la barra de tareas.
* **Ajustes Más Seguros y Reversibles**: 20 tweaks guardan el estado previo para poder restaurarlo (antes 6) y 17 se restringen por compilación de Windows (antes 2).
* **Catálogo de Servicios Ampliado (45 → 71)**: Spooler, Bluetooth, tarjetas inteligentes, sensores, Escritorio remoto y servicios de diagnóstico, entre otros. `PrintSpooler` pasa a llamarse `Spooler`.
* **Inventario Mejorado**: Detalle de GPU y memoria de video (VRAM), inventario de antivirus desde el Centro de seguridad, resumen imprimible para el cliente (HTML) con opción de ocultar usuarios, MAC y números de serie, y capturas *Antes/Después* del servicio para comparar cambios.
* **Firewall por Aplicación Reforzado**: Crea una regla de salida y otra de entrada por cada `.exe` bloqueado, elimina también las reglas anteriores al desbloquear, escapa correctamente los argumentos al elevar y muestra los errores en una ventana.
* **Enumeración Segura de Archivos**: Respaldos, Reubicación de carpetas y Limpieza omiten puntos de reparse y recopilan los errores de acceso; Robocopy maneja correctamente las rutas raíz.
* **Núcleo más Robusto**: Sesión de log inicializada de forma centralizada, liberación segura del mutex de instancia única y funciones compartidas (selector de carpetas, instantáneas de servicios, reinicio del Explorador) movidas al script principal.

### Novedades de Versiones Anteriores

* **Monitoreo de Eventos en Tiempo Real (Experimental)**: Nuevo modo dentro del Analizador de Eventos que muestra en vivo los eventos del sistema a medida que ocurren, con filtros por nivel de severidad, registros a monitorear y duración configurable.
* **Control de Firewall por Aplicación (Menú Contextual)**: Nuevos tweaks en el Gestor de Ajustes para añadir "Bloquear en Firewall" / "Desbloquear de Firewall" al menú contextual de archivos `.exe`, ejecutados mediante un auxiliar elevado que valida la ruta y el hash del ejecutable.
* **Limpieza Profunda de Navegadores**: Módulo dedicado para purgar cachés de Chrome, Edge, Firefox, Brave y Opera, cerrando procesos de forma segura.
* **Interfaz Gráfica (GUI) Optimizada**: Mejoras en los gestores (Ajustes, Servicios, Inicio, Drivers, Limpieza) con estilo oscuro, tablas ordenables y renderizado `DoubleBuffered` para evitar parpadeos.

## Caracteristicas Principales

* **Experiencia Visual Renovada**: Navegación por menús de consola principales que lanzan herramientas gráficas (Windows Forms) para una gestión detallada.
* **Módulo de Auto-Actualización Robusto**: Comprueba si hay una nueva versión en GitHub al iniciar, la descarga y la instala de forma segura preservando la integridad del sistema.
* **Autoelevación de Privilegios**: El script verifica si se está ejecutando como Administrador y, de no ser así, solicita los permisos necesarios.
* **Registro Completo de Actividad**: Todas las acciones se guardan en `Logs/Registro.log` para auditoría.
* **Gestor de Ajustes Visual y Dinámico**: GUI optimizada con buscador y filtrado por categorías para aplicar tweaks de rendimiento, seguridad, privacidad y UI de Windows 11.
* **Gestor de Servicios Inteligente**: Interfaces gráficas dedicadas para servicios de sistema y de terceros, con diferenciación visual de estados y protección de configuración original.
* **Gestión de Software con UniGetUI**: Descarga UniGetUI desde su sitio oficial o instálalo automáticamente con `Winget` para administrar actualizaciones e instalaciones desde su interfaz gráfica.
* **Gestión de Inicio 100% Nativa**: GUI para administrar programas de inicio (Registro, Carpetas y Tareas) replicando los valores binarios del Administrador de Tareas.
* **Inventario Profesional**: Generación de reportes detallados (TXT, HTML, CSV) incluyendo salud de discos (S.M.A.R.T.), RAM, GPU y actualizaciones.
* **Herramientas de Diagnóstico y Respaldo**: Diagnóstico de red, análisis inteligente de logs de eventos, respaldo de datos de usuario (Robocopy) y reubicación de carpetas de usuario.

---

## Requisitos

* Sistema Operativo Windows 10 o Windows 11.
* Privilegios de Administrador para ejecutar el script.
* Conexión a Internet para la auto-actualización, gestión de software y descarga de herramientas auxiliares (como `EmptyStandbyList.exe`).

---

## Modo de Uso

1.  Descarga el repositorio como un archivo `.zip` y extráelo.
2.  Asegúrate de que la estructura de carpetas sea la siguiente:
    ```
    TuCarpetaPrincipal/
    │
    ├── AegisPhoenixSuite.exe
    ├── LICENSE
    ├── README.md
    ├── version.txt
    └── Script/
        ├── AegisPhoenixSuite.ps1
        ├── Invoke-AegisFirewallAction.ps1
        ├── Modulo-Ajustes.ps1
        ├── Modulo-Aplicaciones.ps1
        ├── Modulo-Drivers.ps1
        ├── Modulo-Eventos.ps1
        ├── Modulo-Inventario.ps1
        ├── Modulo-Limpieza.ps1
        ├── Modulo-Red.ps1
        ├── Modulo-Respaldos.ps1
        ├── Modulo-ReubicacionPerfil.ps1
        ├── Modulo-Servicios.ps1
        ├── Modulo-ServiciosTerceros.ps1
        ├── Modulo-Sistema.ps1
        ├── Modulo-Software.ps1
        ├── Modulo-TareasProgramadas.ps1
        ├── Modulo-UI.ps1
        ├── Modulo-Wi-fi.ps1
        └── Catalogos/
            ├── Ajustes.ps1
            ├── Bloatware.ps1
            ├── EventSolutions.ps1
            └── Servicios.ps1
    ```
3.  Haz doble clic en **`AegisPhoenixSuite.exe`**. Es un lanzador que solicita automáticamente la elevación a Administrador (UAC) y ejecuta `Script\AegisPhoenixSuite.ps1` con `powershell.exe -NoProfile -ExecutionPolicy Bypass`. Si no encuentra el script en esa ruta, muestra un aviso de error y se cierra.
4.  Navega por los menús de consola y abre las nuevas herramientas gráficas según necesites.

---

## Explicación Detallada de los Módulos

### Menú Principal

Al iniciar, se muestra el menú de inicio con navegación por teclado (`↑ ↓` para mover, `Enter` para abrir y `Esc` para salir/volver). Las herramientas se agrupan en cinco secciones, seguidas de las opciones de la suite (Registro de actividad, Acerca de y Salir).

### 1. Diagnóstico e Informes

* **Inventario del equipo**: Hardware, VRAM, antivirus y software (ver detalle más abajo).
* **Analizar eventos de Windows**: Analizador Inteligente de Registros de Eventos (ver detalle más abajo).
* **Informes de energía y batería**: Diagnósticos `powercfg` (Energy, Battery, Sleep) con barra de progreso visual.
* **Diagnosticar y reparar la red**: Submenú con GUI y consola para Ping, DNS, Tracert, limpiar caché DNS, renovar IP y Reset completo de pila de red.

### 2. Mantenimiento y Limpieza

* **Reparar archivos de Windows**: Secuencia inteligente: `DISM /ScanHealth` -> `DISM /RestoreHealth` (si es necesario) -> `sfc /scannow`. Incluye programación de `CHKDSK` con detección de idioma.
* **Analizar y optimizar unidades**: Desfragmentación (HDD) o TRIM (SSD) con reportes en tiempo real.
* **Reconstruir el índice de búsqueda**: Purgado y regeneración de la base de datos de Windows Search.
* **Liberar espacio en disco (GUI)**: Interfaz gráfica que permite "Escanear" el espacio ocupado por temporales, cachés y `Windows.old`. Incluye ejecución robusta de `CleanMgr` y limpieza de cachés de iconos/miniaturas.
* **Limpiar cachés de Windows**: Limpieza selectiva de DNS, ARP, iconos, Tienda de Windows, fuentes y SSL.
* **Limpiar cachés de navegadores**: Detecta y limpia cachés de Chrome, Edge, Brave, Opera y Firefox, gestionando el cierre de procesos.
* **Purgar RAM en espera (experimental)**: Usa `EmptyStandbyList.exe` para liberar memoria en espera (Standby List).

### 3. Aplicaciones y Servicios

* **Instalar y actualizar software**: Descarga UniGetUI o instálalo con `Winget` (ver detalle más abajo).
* **Programas de inicio (GUI)**: Panel interactivo para habilitar, deshabilitar o eliminar programas de arranque (Registro, Carpetas, Tareas). Muestra rutas y comandos detallados.
* **Revisar aplicaciones preinstaladas (GUI)**: Gestor visual de Bloatware. Clasifica apps por colores (Verde=Protegido, Naranja=Recomendado). Permite selección múltiple y limpieza de residuos en AppData.
* **Servicios de Windows (GUI)**: Interfaz gráfica con buscador y filtros por categoría. Permite deshabilitar o restaurar servicios del sistema con descripciones detalladas.
* **Servicios de aplicaciones (GUI)**: Panel visual que detecta servicios no nativos. Crea backups automáticos en JSON y permite alternar su estado.

### 4. Configuración del Equipo

* **Ajustes de Windows**: Gestor de Ajustes del Sistema (ver detalle más abajo).
* **Administrar controladores**: Gestión de Drivers (ver detalle más abajo).
* **Administración del sistema**: Submenú con tareas programadas, reubicación de carpetas, perfiles Wi-Fi y registros de eventos (ver detalle más abajo).

### 5. Respaldos y Recuperación

* **Respaldar archivos de usuario**: Herramienta de Respaldo de Datos de Usuario (ver detalle más abajo).
* **Crear punto de restauración**: Utiliza `Checkpoint-Computer` con gestión robusta del servicio VSS.

---

## Detalle de las Herramientas

### → Gestor de Ajustes del Sistema (GUI Optimizada)

* **Nueva Interfaz**: Ventana gráfica con buscador en tiempo real y filtrado por categorías.
* **Control Total**: Permite activar/desactivar 102 ajustes individuales (Rendimiento, Privacidad, UI, Seguridad, Red), muchos con respaldo del estado previo y restricción por compilación de Windows.
* **Estado Visual**: Muestra claramente si un ajuste está `[Activado]` (Verde) o `[Desactivado]` (Rojo/Salmón).
* **Bloqueo de Apps por Firewall**: Tweak que añade "Bloquear en Firewall" / "Desbloquear de Firewall" al menú contextual de cualquier `.exe`, apoyado en `Invoke-AegisFirewallAction.ps1` para crear/eliminar las reglas de entrada y salida con privilegios elevados.

### → Inventario y Reportes del Sistema

* Genera reportes detallados en `.txt`, `.html` (interactivo y moderno) o `.csv`.
* Información exhaustiva: Sistema, Hardware, GPU y memoria de video (VRAM), RAM (detalles de slots), Usuarios, Seguridad y antivirus, Discos (S.M.A.R.T.), Procesos Top, Updates y Software instalado.
* **Resumen para el cliente (HTML)**: Informe imprimible que permite elegir qué datos compartir, con opción de ocultar usuarios, MAC y números de serie.
* **Captura Antes/Después del servicio**: Guarda el inventario previo y lo compara con el estado actual del mismo equipo para documentar los cambios realizados.

### → Gestión de Drivers (GUI)

* **Interfaz Visual**: Tabla con todos los drivers de terceros instalados.
* **Backup Selectivo**: Permite marcar drivers específicos o todos para exportar usando `pnputil`.
* **Gestión Total**: Opciones para Instalar (Restaurar) y Eliminar drivers del almacén (con modo forzado).

### → Gestión de Software (UniGetUI)

* **Descargar UniGetUI**: Abre la página oficial de Devolutions para descargar el gestor.
* **Instalar UniGetUI automáticamente**: Lo instala mediante Windows Package Manager (`Winget`).
* **Gestión desde UniGetUI**: Búsqueda, instalación y actualización de programas desde su propia interfaz gráfica.

### → Administración de Sistema (Submenú)

1.  **Tareas Programadas de Terceros (GUI)**: Interfaz para habilitar/deshabilitar/eliminar tareas programadas no nativas.
2.  **Reubicar Carpetas de Usuario**: Asistente seguro para mover carpetas personales (Escritorio, Documentos, etc.) a otra unidad, actualizando el registro.
3.  **Perfiles Wi-Fi Guardados (GUI)**: Visualiza todas las redes guardadas, muestra contraseñas, permite exportar (Backup), importar y eliminar perfiles.
4.  **Respaldar y Borrar Registros de Eventos**: Exporta cada registro de Windows (Application, Security, System, Setup) antes de borrar sus eventos.

### → Analizador Inteligente de Registros de Eventos

* **Escaneo Rápido**: Detecta patrones de problemas comunes en las últimas 24h.
* **Análisis Profundo**: Filtros personalizados por fecha, severidad y origen.
* **Monitoreo en Tiempo Real (Experimental)**: Sigue en vivo los registros System, Application y Security con filtro por nivel de severidad y duración configurable (o manual).
* **Reporte HTML**: Genera informes interactivos y visuales.
* **Base de Conocimientos**: Soluciones integradas para errores comunes (ID 153, 41, etc.).

### → Herramienta de Respaldo de Datos de Usuario

* Interfaz para `Robocopy` con modos Copia, Espejo (Mirror) y Mover.
* Validación anti-bucle y cálculo de espacio previo.
* Verificación de integridad (Rápida `/L` o Hash Profundo SHA256).

---

## Autor y Colaboradores

* **Autor Principal**: SOFTMAXTER
* **Desarrollo y Refinamiento**: Colaboración con **Gemini** para optimización de código, seguridad y diseño de interfaces gráficas.

---

## Apoya el Proyecto

El desarrollo de estas herramientas de automatización y sus interfaces nativas requiere cientos de horas de ingeniería y pruebas continuas. Si Aegis Phoenix Suite ha optimizado tu flujo de trabajo, ahorrándote tiempo y dolores de cabeza en tus tareas de mantenimiento, considera apoyar el desarrollo continuo:

* [💳 Donar vía PayPal](https://www.paypal.com/donate/?hosted_button_id=U65G2GXDTUGML).

---

## Cómo Contribuir

¡Las contribuciones son bienvenidas!

1.  Haz un **Fork** de este repositorio.
2.  Crea una nueva rama (`git checkout -b feature/NuevaFuncionalidad`).
3.  Realiza tus cambios y haz **Commit**.
4.  Haz **Push** a tu rama.
5.  Abre un **Pull Request**.

---

## Descargo de Responsabilidad

Este script realiza operaciones avanzadas que modifican el sistema. El autor no se hace responsable de la pérdida de datos o daños que puedan ocurrir en tu sistema.

**Se recomienda encarecidamente crear una copia de seguridad y utilizar la función "Crear punto de restauración" (sección Respaldos y recuperación) antes de aplicar cambios importantes.**

## 📝 Licencia y Modelo de Negocio (Dual Licensing)

Este proyecto está protegido bajo derechos de autor y utiliza un modelo de **Doble Licencia (Dual Licensing)** para garantizar que siga siendo libre para la comunidad, ofreciendo al mismo tiempo un marco legal estructurado para integraciones corporativas.

### 1. Licencia Comunitaria (Open Source)
Distribuido bajo la **Licencia GNU GPLv3**. Eres libre de usar, estudiar, modificar y compartir este software de forma gratuita. Sin embargo, bajo esta licencia de naturaleza *Copyleft*, cualquier obra derivada, script o producto que integre código de Aegis Phoenix Suite **debe ser publicado con su código fuente abierto** bajo esta misma licencia. El software se entrega "tal cual", sin garantías explícitas o implícitas.

### 2. Licencia Comercial Exclusiva
Si representas a una empresa o entidad que desea integrar el motor o la arquitectura de Aegis Phoenix Suite en una herramienta comercial propietaria (cerrada), distribuirlo sin revelar su código fuente, o requiere un Acuerdo de Nivel de Servicio (SLA) y soporte técnico garantizado, **debes adquirir una Licencia Comercial**. 

Para discutir regalías (royalties), adquisiciones o emitir una licencia comercial para tu corporación, por favor contacta a: `[softmaxter@hotmail.com]`
# Aegis Phoenix Suite v4.9.8 by SOFTMAXTER

<p align="center">🌐 <b>Español</b> | <a href="README.en.md">English</a></p>

<p align="center">
  <img width="240" height="240" alt="Aegis Phoenix Logo" src="https://github.com/user-attachments/assets/0ccf3143-8d95-44b8-bfef-c16865d6c874" />
</p>

**Aegis Phoenix Suite** es un completo script de PowerShell diseñado para simplificar la administración, optimización y mantenimiento de los sistemas operativos Windows 10 y 11. El script encapsula complejas operaciones de `DISM`, directivas de registro, `PowerShell` y gestores de paquetes en una interfaz híbrida que combina la eficiencia de la consola con la usabilidad de **nuevas interfaces gráficas (GUI)** modernas y fáciles de usar.

Fue creado para administradores de TI, técnicos de soporte y entusiastas de Windows que necesitan aplicar una amplia gama de mejoras, reparaciones y personalizaciones de manera eficiente, controlada y reversible.

## Novedades en la Versión v4.9.8 (Changelog)

* **Limpieza Profunda — Ventana de `cleanmgr` siempre accesible (`Modulo-Limpieza.ps1`)**: Nuevo ayudante nativo `AegisCleanMgrWindowHelper` (`HWND_TOPMOST`) que evita que el Liberador de espacio en disco (`cleanmgr.exe`) quede oculto detrás al perder el foco, lo restaura al reactivar la ventana principal e incorpora el botón **"Mostrar ventana de Windows"** cuando está en curso.
* **Limpieza Profunda — Progreso en vivo, detección de `TiWorker` y cancelación segura**: Lectura en tiempo real del porcentaje de `DISM /StartComponentCleanup`, indicador de actividad de `TiWorker` sobre `WinSxS` con tiempo transcurrido, límite de espera ampliado (`7200 s`) y botón **"Cancelar limpieza"** con cierre controlado de procesos y registro `Cancelled` en la bitácora de operaciones.
* **Internacionalización Completa (Español / Inglés)**: Nuevo motor `Script\I18n.ps1` con detección automática del idioma de Windows al iniciar, selector en vivo **Suite → Idioma / Language** con persistencia en `Config\settings.json`, validación bilingüe de respuestas (`S/N` y `Y/N`) y compatibilidad verificada tanto en Windows PowerShell 5.1 como en PowerShell 7.
* **Cobertura Total en Scripts y Catálogos**: Los 25 archivos `.ps1` y 5 catálogos quedaron integrados con `Lang\es.json` y `Lang\en.json` (**2,308 claves por idioma** con paridad 1:1): 102 ajustes (`StableId` SHA-256 invariante entre idiomas), 71 servicios, 5 presets integrados, 7 soluciones de eventos y 16 categorías resueltas dinámicamente, manteniendo intactos los logs forenses y esquemas JSON.
* **Sistema Híbrido de Perfiles y Presets (`Modulo-Presets.ps1` y `Catalogos\Presets.ps1`)**: Incorpora 5 perfiles integrados (*Recomendado (Seguro)*, *Privacidad y Anti-IA*, *Gaming y Baja Latencia*, *Portátil y Autonomía* y *Escritorio Clásico y Limpio*), una barra de presets con guardado/carga `.json` dentro de las GUIs de **Ajustes** y **Servicios**, y el nuevo menú **Configuración del equipo → Perfiles y presets** para aplicar perfiles completos o parciales, capturar el estado actual, importar/exportar JSON o revertir cambios conservando todas las validaciones de seguridad.
* **Compatibilidad Windows 10/11 en Características Opcionales (`Catalogos\Ajustes.ps1`)**: Los ajustes **Deshabilitar PowerShell v2.0** y **Deshabilitar Protocolo Inseguro SMBv1** ahora reconocen los estados `DisablePending`, `DisabledWithPayloadRemoved` y `EnablePending` al ejecutarse con `-NoRestart`, evitando falsos errores de verificación posterior antes de reiniciar (e incluye soporte `EnablePending` en la detección de conflictos VBS/`Containers`).
* **Revisión Ortográfica/Gramatical y Documentación Bilingüe**: Corrección exhaustiva de acentuación, signos de apertura (`¿`, `¡`), concordancia y estilo en `es.json` y `en.json`, junto con `README.md`, `README.en.md`, `Lang\README_TRADUCCION.md` y `Lang\README_TRADUCCION.en.md`.

## Características Principales

* **Internacionalización (Español / Inglés)**: Detección automática del idioma de Windows al iniciar, cambio de idioma en caliente desde **Suite → Idioma / Language** con persistencia en `Config/settings.json` y soporte para paquetes de idioma comunitarios en `Lang/` ([guía de traducción](Lang/README_TRADUCCION.md)).
* **Experiencia Visual Renovada**: Navegación por menús de consola principales que lanzan herramientas gráficas (Windows Forms) para una gestión detallada.
* **Módulo de Auto-Actualización Robusto**: Comprueba si hay una nueva versión en GitHub al iniciar, la descarga y la instala de forma segura preservando la integridad del sistema.
* **Autoelevación de Privilegios**: El script verifica si se está ejecutando como Administrador y, de no ser así, solicita los permisos necesarios.
* **Registro Completo de Actividad**: Todas las acciones se guardan en `Logs/Registro.log` para auditoría.
* **Perfiles y Presets Reutilizables**: 5 perfiles integrados + guardado/carga de presets propios en `Config/Presets/*.json` (independientes del idioma por `StableId`), disponibles tanto en las GUIs de Ajustes/Servicios como de forma combinada en **Perfiles y presets**.
* **Gestor de Ajustes Visual y Dinámico**: GUI optimizada con buscador, filtrado por categorías y barra de presets para marcar, guardar o cargar tweaks de rendimiento, seguridad, privacidad y UI de Windows 11.
* **Gestor de Servicios Inteligente**: Interfaces gráficas dedicadas para servicios de sistema y de terceros, con diferenciación visual de estados y protección de configuración original.
* **Gestión de Software con UniGetUI**: Descarga UniGetUI desde su sitio oficial o instálalo automáticamente con `Winget` para administrar actualizaciones e instalaciones desde su interfaz gráfica.
* **Gestión de Inicio 100% Nativa**: GUI para administrar programas de inicio (Registro, Carpetas y Tareas) replicando los valores binarios del Administrador de Tareas.
* **Inventario Profesional**: Generación de reportes detallados (TXT, HTML, CSV) incluyendo salud de discos (S.M.A.R.T.), RAM, GPU y actualizaciones.
* **Herramientas de Diagnóstico y Respaldo**: Diagnóstico de red, análisis inteligente de logs de eventos, respaldo de datos de usuario (Robocopy) y reubicación de carpetas de usuario.

---

## Requisitos

* Sistema Operativo Windows 10 o Windows 11.
* Privilegios de Administrador para ejecutar el script.
* Conexión a Internet para la auto-actualización y la descarga o gestión de software con `Winget` / UniGetUI.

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
    ├── README.en.md
    ├── version.txt
    ├── Lang/
    │   ├── es.json
    │   ├── en.json
    │   ├── README_TRADUCCION.md
    │   └── README_TRADUCCION.en.md
    └── Script/
        ├── AegisPhoenixSuite.ps1
        ├── I18n.ps1
        ├── Invoke-AegisFirewallAction.ps1
        ├── Modulo-Ajustes.ps1
        ├── Modulo-Aplicaciones.ps1
        ├── Modulo-Drivers.ps1
        ├── Modulo-Eventos.ps1
        ├── Modulo-Inventario.ps1
        ├── Modulo-Limpieza.ps1
        ├── Modulo-Presets.ps1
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
            ├── Presets.ps1
            └── Servicios.ps1
    ```
3.  Haz doble clic en **`AegisPhoenixSuite.exe`**. Es un lanzador que solicita automáticamente la elevación a Administrador (UAC) y ejecuta `Script\AegisPhoenixSuite.ps1` con `powershell.exe -NoProfile -ExecutionPolicy Bypass`. Si no encuentra el script en esa ruta, muestra un aviso de error y se cierra.
4.  Navega por los menús de consola y abre las nuevas herramientas gráficas según necesites.

---

## Explicación Detallada de los Módulos

### Menú Principal

Al iniciar, se muestra el menú de inicio con navegación por teclado (`↑ ↓` para mover, `Enter` para abrir y `Esc` para salir/volver). Las herramientas se agrupan en cinco secciones, seguidas de las opciones de la suite (Registro de actividad, Idioma / Language, Acerca de y Salir).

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
* **Purgar RAM en espera (experimental)**: Invoca la API nativa del kernel de Windows (`NtSetSystemInformation` / `MemoryPurgeStandbyList`) para liberar páginas de memoria en espera (Standby List).

### 3. Aplicaciones y Servicios

* **Instalar y actualizar software**: Descarga UniGetUI o instálalo con `Winget` (ver detalle más abajo).
* **Programas de inicio (GUI)**: Panel interactivo para habilitar, deshabilitar o eliminar programas de arranque (Registro, Carpetas, Tareas). Muestra rutas y comandos detallados.
* **Revisar aplicaciones preinstaladas (GUI)**: Gestor visual de Bloatware. Clasifica apps por colores (Verde=Protegido, Naranja=Recomendado). Permite selección múltiple y limpieza de residuos en AppData.
* **Servicios de Windows (GUI)**: Interfaz gráfica con buscador y filtros por categoría. Permite deshabilitar o restaurar servicios del sistema con descripciones detalladas.
* **Servicios de aplicaciones (GUI)**: Panel visual que detecta servicios no nativos. Crea backups automáticos en JSON y permite alternar su estado.

### 4. Configuración del Equipo

* **Perfiles y presets**: Perfiles integrados y personalizados (Ajustes + Servicios) con captura de estado, exportación/importación JSON y reversión (ver detalle más abajo).
* **Ajustes de Windows**: Gestor de Ajustes del Sistema (ver detalle más abajo).
* **Administrar controladores**: Gestión de Drivers (ver detalle más abajo).
* **Administración del sistema**: Submenú con tareas programadas, reubicación de carpetas, perfiles Wi-Fi y registros de eventos (ver detalle más abajo).

### 5. Respaldos y Recuperación

* **Respaldar archivos de usuario**: Herramienta de Respaldo de Datos de Usuario (ver detalle más abajo).
* **Crear punto de restauración**: Utiliza `Checkpoint-Computer` con gestión robusta del servicio VSS.

---

## Detalle de las Herramientas

### → Perfiles y Presets (`Modulo-Presets.ps1`)

* **5 Perfiles Integrados**: *Recomendado (Seguro)*, *Privacidad y Anti-IA*, *Gaming y Baja Latencia*, *Portátil y Autonomía* y *Escritorio Clásico y Limpio*.
* **Integración en GUIs de Ajustes y Servicios**: Barra superior para premarcar cualquier preset en la lista antes de revisar/aplicar, guardar la selección actual como JSON en `Config/Presets/`, cargar un archivo `.json` o limpiar marcas.
* **Gestión Multi-Módulo y Portabilidad**: Desde **Configuración del equipo → Perfiles y presets** puedes aplicar ajustes + servicios juntos (o por separado), capturar la configuración activa del equipo, importar/exportar archivos `.json` independientes del idioma (`StableId` + nombres canónicos) y revertir cambios conservando punto de restauración opcional, confirmación de riesgo alto, detección de dependencias y bitácora de operaciones.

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
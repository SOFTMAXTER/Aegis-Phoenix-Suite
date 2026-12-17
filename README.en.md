# Aegis Phoenix Suite v4.9.8 by SOFTMAXTER

<p align="center">🌐 <a href="README.md">Español</a> | <b>English</b></p>

<p align="center">
  <img width="240" height="240" alt="Aegis Phoenix Logo" src="https://github.com/user-attachments/assets/0ccf3143-8d95-44b8-bfef-c16865d6c874" />
</p>

**Aegis Phoenix Suite** is a comprehensive PowerShell script designed to simplify the administration, optimization, and maintenance of Windows 10 and Windows 11 operating systems. The script wraps complex `DISM` operations, registry policies, `PowerShell` workflows, and package managers into a hybrid interface combining console efficiency with **modern, easy-to-use graphical interfaces (GUIs)**.

It was created for IT administrators, support technicians, and Windows enthusiasts who need to apply a wide range of enhancements, repairs, and customizations in an efficient, controlled, and reversible way.

## What's New in Version 4.9.8 (Changelog)

* **Deep Cleanup — Accessible `cleanmgr` Window (`Modulo-Limpieza.ps1`)**: New native `AegisCleanMgrWindowHelper` (`HWND_TOPMOST`) keeps Windows Disk Cleanup (`cleanmgr.exe`) from disappearing behind other windows when losing focus, restores it upon reactivating the main dialog, and adds a **"Show Windows Disk Cleanup"** button while running.
* **Deep Cleanup — Live DISM Progress, `TiWorker` Detection & Safe Cancellation**: Real-time percentage tracking for `DISM /StartComponentCleanup`, background `TiWorker` `WinSxS` activity reporting with elapsed timer, extended timeout (`7200 s`), and a **"Cancel cleanup"** button with graceful shutdown and `Cancelled` status logging.
* **Full Bilingual Internationalization (Spanish / English)**: New `Script\I18n.ps1` engine with automatic Windows locale detection on startup, live language switching under **Suite → Idioma / Language** persisted in `Config\settings.json`, bilingual `Y/N` & `S/N` prompt validation, and verified compatibility across both Windows PowerShell 5.1 and PowerShell 7.
* **Complete Script & Catalog Coverage**: All 25 `.ps1` files and 5 catalogs wired to `Lang\es.json` and `Lang\en.json` (**2,308 keys per language** with 1:1 parity): 102 tweaks (language-invariant SHA-256 `StableId`), 71 services, 5 built-in presets, 7 event solutions, and 16 categories resolved dynamically while keeping forensic logs and JSON schemas language-independent.
* **Hybrid Profiles & Presets System (`Modulo-Presets.ps1` & `Catalogos\Presets.ps1`)**: Includes 5 built-in profiles (*Recommended (Safe)*, *Privacy & Anti-AI*, *Gaming & Low Latency*, *Laptop & Battery Life*, and *Classic & Clean Desktop*), an integrated preset toolbar with `.json` save/load inside the **Tweaks** and **Services** GUIs, and the new **Computer configuration → Profiles & presets** menu to apply full or partial profiles, capture the current machine state, import/export portable JSON presets, or revert changes while enforcing all safety guards.
* **Windows 10/11 Optional Features Compatibility (`Catalogos\Ajustes.ps1`)**: **Disable PowerShell v2.0** and **Disable Insecure SMBv1 Protocol** now recognize `DisablePending`, `DisabledWithPayloadRemoved`, and `EnablePending` states when applied with `-NoRestart`, preventing false post-verification errors before reboot (plus `EnablePending` awareness in the VBS/`Containers` conflict check).
* **Full Proofreading & Bilingual Documentation**: Comprehensive spelling, diacritic, punctuation, and grammar review across `es.json` and `en.json`, plus bilingual documentation (`README.md`, `README.en.md`, `Lang\README_TRADUCCION.md`, and `Lang\README_TRADUCCION.en.md`).

## Key Features

* **Internationalization (Spanish / English)**: Automatic Windows UI language detection on startup, live language switching under **Suite → Idioma / Language** with persistence in `Config/settings.json`, and support for community language packs in `Lang/` ([translation guide](Lang/README_TRADUCCION.en.md)).
* **Revamped Visual Experience**: Console main menus launching modern graphical tools (Windows Forms) for detailed management.
* **Robust Auto-Updater Module**: Checks GitHub for new releases on startup, downloads them, and installs updates safely while preserving system integrity.
* **Automatic Privilege Elevation**: Verifies whether the script is running with Administrator rights and prompts for UAC elevation when needed.
* **Full Activity Logging**: All operations are recorded in `Logs/Registro.log` for auditing.
* **Reusable Profiles & Presets**: 5 built-in profiles plus custom `Config/Presets/*.json` saving/loading (language-independent via `StableId`), available both inside the Tweaks/Services GUIs and unified under **Profiles & presets**.
* **Dynamic Visual Tweak Manager**: Optimized GUI with live search, category filtering, and a preset bar to mark, save, or load performance, security, privacy, and Windows 11 UI tweaks.
* **Smart Services Manager**: Dedicated GUIs for Windows system and third-party services, with color-coded states and original configuration backup.
* **Software Management with UniGetUI**: Download UniGetUI from its official site or install it automatically via `Winget` to manage app installs and updates graphically.
* **100% Native Startup Manager**: GUI for managing startup items (Registry, Startup Folders, Scheduled Tasks), replicating Task Manager's binary approval state format.
* **Professional System Inventory**: Generates detailed `.txt`, `.html`, and `.csv` reports including drive health (S.M.A.R.T.), RAM, GPU, and installed updates.
* **Diagnostic & Backup Utilities**: Network diagnostics, smart event log analyzer, user data backup (`Robocopy`), and user folder relocation.

---

## Requirements

* Windows 10 or Windows 11 operating system.
* Administrator privileges to run the script.
* Internet connection for auto-updates and downloading or managing software via `Winget` / UniGetUI.

---

## Usage & Directory Structure

1.  Download the repository as a `.zip` archive and extract it.
2.  Make sure the folder structure matches the following layout:
    ```
    YourMainFolder/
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
3.  Double-click **`AegisPhoenixSuite.exe`**. This launcher automatically requests Administrator (UAC) elevation and executes `Script\AegisPhoenixSuite.ps1` with `powershell.exe -NoProfile -ExecutionPolicy Bypass`. If the script cannot be found at that path, it displays an error dialog and exits.
4.  Navigate through the console menus and open the graphical tools as needed.

---

## Detailed Module Overview

### Main Menu

On startup, the home menu provides keyboard navigation (`↑ ↓` to move, `Enter` to open, and `Esc` to exit/go back). Tools are organized into five sections, followed by suite options (Activity log, Language / Idioma, About Aegis, and Exit).

### 1. Diagnostics & Reports

* **System inventory**: Hardware, VRAM, antivirus, and installed software (see details below).
* **Analyze Windows events**: Smart Event Log Analyzer (see details below).
* **Power & battery reports**: `powercfg` diagnostics (Energy, Battery, Sleep Study) with visual progress tracking.
* **Diagnose & repair network**: GUI and console tools for Ping, DNS tests, Tracert, DNS cache flush, IP release/renew, and full network stack reset.

### 2. Maintenance & Cleanup

* **Repair Windows files**: Smart repair sequence: `DISM /ScanHealth` -> `DISM /RestoreHealth` (when needed) -> `sfc /scannow`. Includes `CHKDSK` scheduling with OS language handling.
* **Analyze & optimize drives**: Defragmentation (HDD) or ReTrim (SSD) with detailed logs.
* **Rebuild search index**: Purges and rebuilds the Windows Search database.
* **Free up disk space (GUI)**: Graphical utility to scan and clean temporary files, caches, and `Windows.old`. Includes controlled `CleanMgr` execution and icon/thumbnail cache cleanup.
* **Clear Windows caches**: Selective cleanup for DNS, ARP, icons, Microsoft Store, fonts, and SSL state.
* **Clear browser caches**: Detects and cleans caches for Chrome, Edge, Brave, Opera, and Firefox with graceful browser closing.
* **Purge standby RAM (experimental)**: Releases cached standby memory pages via native Windows API (`NtSetSystemInformation`).

### 3. Applications & Services

* **Install & update software**: Download UniGetUI or install it via `Winget` (see details below).
* **Startup programs (GUI)**: Interactive panel to enable, disable, or delete startup entries (Registry, Folders, Scheduled Tasks), displaying full target paths and commands.
* **Review preinstalled apps (GUI)**: Visual Bloatware manager classifying apps by color (Green = Protected, Orange = Recommended), with multi-select removal, AppData cleanup, and AppX manifest restore.
* **Windows services (GUI)**: Searchable, category-filtered GUI to disable or restore system services with detailed descriptions.
* **Application services (GUI)**: Detects non-Windows services, creates automatic JSON backups, and allows toggling startup state safely.

### 4. Computer Configuration

* **Profiles & presets**: Built-in and custom profiles (Tweaks + Services) with live-state capture, JSON import/export, and revert support (see details below).
* **Windows tweaks**: System Tweak Manager (see details below).
* **Manage drivers**: Driver Store Manager (see details below).
* **System administration**: Submenu containing third-party scheduled tasks, user folder relocation, saved Wi-Fi profiles, and event log backup/clear (see details below).

### 5. Backups & Recovery

* **Back up user files**: User Data Backup tool (see details below).
* **Create restore point**: Uses `Checkpoint-Computer` with robust `VSS` service management.

---

## Tool Deep Dive

### → Profiles & Presets (`Modulo-Presets.ps1`)

* **5 Built-In Profiles**: *Recommended (Safe)*, *Privacy & Anti-AI*, *Gaming & Low Latency*, *Laptop & Battery Life*, and *Classic & Clean Desktop*.
* **Tweaks & Services GUI Integration**: Top toolbar to pre-check any built-in or custom preset in the grid before reviewing/applying, save checked items to `Config/Presets/*.json`, load an external `.json` preset, or clear checks.
* **Unified Multi-Module Management**: Under **Computer configuration → Profiles & presets**, apply tweaks + services together (or individually), capture the current system configuration, import/export language-independent `.json` files (`StableId` + canonical service names), or revert changes while keeping optional Restore Point creation, high-risk confirmation, service dependency checks, and operation journaling.

### → System Tweak Manager (Optimized GUI)

* **Modern Interface**: Graphical window with real-time search and category filtering.
* **Full Control**: Enables or reverts 102 individual tweaks (Performance, Privacy, UI, Security, Network), many with original state backup and Windows build checks.
* **Visual Status**: Clearly indicates whether each tweak is `[Enabled]` (Green) or `[Disabled]` (Red/Salmon).
* **Per-App Firewall Blocking**: Context menu tweaks adding "Block in Firewall" / "Unblock from Firewall" to `.exe` files, backed by `Invoke-AegisFirewallAction.ps1` to manage inbound/outbound rules with elevation.

### → System Inventory & Reports

* Exports detailed reports in `.txt`, `.html` (interactive), or `.csv` formats.
* Comprehensive coverage: OS, Hardware, GPU and dedicated VRAM, RAM (per-slot details), User accounts, Security & Antivirus, Drives (S.M.A.R.T.), Top Processes, Windows Updates, and Installed Software.
* **Client summary (HTML)**: Printable summary letting technicians choose whether to include or mask user accounts, MAC addresses, and serial numbers.
* **Pre/Post-service Snapshots**: Saves a baseline inventory snapshot and compares it against the post-service state on the same machine to document changes.

### → Driver Management (GUI)

* **Visual Table**: Lists all third-party drivers in the Driver Store.
* **Selective Backup**: Mark specific or all drivers to export with `pnputil`.
* **Full Management**: Options to Install (Restore) or Delete drivers from the store (including `/force` confirmation safeguards).

### → Software Management (UniGetUI)

* **Download UniGetUI**: Opens the official Devolutions download page.
* **Install UniGetUI automatically**: Installs it using Windows Package Manager (`Winget`).
* **Manage via UniGetUI**: Search, install, and update applications from its dedicated graphical interface.

### → System Administration (Submenu)

1.  **Third-Party Scheduled Tasks (GUI)**: Interface to inspect, enable, disable, delete, or restore non-Microsoft scheduled tasks.
2.  **Relocate User Folders**: Safe wizard to move personal folders (Desktop, Documents, etc.) to another drive and update Registry shell paths cleanly.
3.  **Saved Wi-Fi Profiles (GUI)**: Displays saved wireless networks, reveals passwords on demand, and supports encrypted `.aegiswifi` export (backup), import, and deletion.
4.  **Back Up & Clear Event Logs**: Exports each Windows log (`Application`, `Security`, `System`, `Setup`) before clearing its events.

### → Smart Event Log Analyzer

* **Quick Scan**: Detects common critical issue patterns from the last 24 hours.
* **Custom Analysis**: Filters by log, severity, time range, provider, and keywords, with paginated selection and TXT/CSV export.
* **Real-Time Monitoring (Experimental)**: Watches `System`, `Application`, and `Security` logs live with severity filtering and configurable duration (or manual stop).
* **HTML Reports**: Generates interactive executive and detailed HTML reports.
* **Knowledge Base**: Built-in troubleshooting guides for common Windows Event IDs (153, 9, 14, 41, 4227, 7000, 7031).

### → User Data Backup Tool

* Graphical and console wrapper around `Robocopy` supporting Copy, Mirror, and Move modes.
* Anti-nesting/self-overwrite validation and pre-flight free-space checks.
* Integrity verification (Fast `/L` or Deep `SHA-256` hash verification).

---

## Author & Contributors

* **Lead Author**: SOFTMAXTER
* **Development & Refinement**: Collaboration with **Gemini** on code optimization, security hardening, and graphical interface design.

---

## Support the Project

Building these automation tools and native graphical interfaces takes hundreds of hours of engineering and continuous testing. If Aegis Phoenix Suite has streamlined your workflow and saved you time on system maintenance tasks, please consider supporting continued development:

* [💳 Donate via PayPal](https://www.paypal.com/donate/?hosted_button_id=U65G2GXDTUGML)

---

## How to Contribute

Contributions are welcome!

1.  **Fork** this repository.
2.  Create a feature branch (`git checkout -b feature/NewFeature`).
3.  Make your changes and **Commit** them.
4.  **Push** to your branch.
5.  Open a **Pull Request**.

---

## Disclaimer

This script performs advanced operations that modify the operating system. The author is not responsible for any data loss or system damage that may occur.

**It is strongly recommended to create a backup and use the "Create restore point" feature (Backups & recovery section) before applying major changes.**

## 📝 Licensing & Business Model (Dual Licensing)

This project is copyright-protected and uses a **Dual Licensing** model to ensure it remains free for the community while offering a structured legal framework for commercial integrations.

### 1. Community License (Open Source)
Distributed under the **GNU GPLv3 License**. You are free to use, study, modify, and share this software free of charge. However, under this *Copyleft* license, any derivative work, script, or product that incorporates code from Aegis Phoenix Suite **must be released with open source code** under the same license. The software is provided "as is", without explicit or implied warranties.

### 2. Exclusive Commercial License
If you represent a company or entity that wishes to integrate the engine or architecture of Aegis Phoenix Suite into a proprietary (closed-source) commercial tool, distribute it without disclosing its source code, or require a Service Level Agreement (SLA) and guaranteed technical support, **you must acquire a Commercial License**.

To discuss royalties, acquisitions, or issuing a commercial license for your organization, please contact: `softmaxter@hotmail.com`

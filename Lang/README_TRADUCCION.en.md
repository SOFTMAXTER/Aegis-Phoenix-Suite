# Language Packs — Aegis Phoenix Suite

> 🌐 [Español](README_TRADUCCION.md) | **English** · [← Main README](../README.en.md)

Aegis Phoenix Suite automatically detects the host OS language (`[System.Globalization.CultureInfo]::CurrentUICulture`) on startup and loads the matching pack from this `Lang\` folder.

## How detection works

1. **Saved preference (`Config\settings.json`):** When `"Language"` is set to `"auto"` (default), the Windows UI language is used. The preference is read early at startup (even before administrator, single-instance, and updater prompts) and can be switched live under **Suite → Idioma / Language**.
2. **Fallback cascade:** If Windows is set to `pt-BR`, it looks for `Lang\pt-BR.json` first; if missing, `Lang\pt.json`; if still missing, it falls back to `Lang\es.json`.
3. **Per-key fallback & fault tolerance:** If a translation is missing any newly added key, the string from `Lang\es.json` is shown automatically. If `Script\I18n.ps1` is missing, the core activates fallback stubs to display `[key]` without cascading errors.
4. **Technical logs & backups:** Forensic logs (`Logs\Registro.log`), operation journals in `Backup\Operations`, and tweak stable IDs (`Backup\Tweaks`) remain independent of UI language to ensure cross-language compatibility.

## How to create a new translation (example: Portuguese `pt.json`)

1. Copy `Lang\en.json` (or `Lang\es.json`) and rename it with the ISO language code, such as `Lang\pt.json` or `Lang\fr.json`.
2. Edit the `_meta` block at the top of the file:
   ```json
   "_meta": {
     "code": "pt",
     "name": "Portuguese",
     "nativeName": "Português",
     "author": "Your Name"
   }
   ```
3. Translate only the **values** (to the right of `:`). Do not change key names or placeholders like `{0}`, `{1}` that inject paths, numbers, or versions.
4. Save the file as **UTF-8**.
5. Launch Aegis Phoenix Suite: the new language will appear automatically under **Suite → Idioma / Language** and auto-activate on Windows hosts using that locale.

## Usage in new PowerShell modules

```powershell
Write-Host (Get-AegisString 'menu.main.heading_title') -ForegroundColor Cyan
Write-Host (Get-AegisString 'cleaning.status_completed') -ForegroundColor Green

# Messages with {0}, {1} placeholders: pass directly or via -FormatArgs
throw (Get-AegisString 'core.err_process_failed' $FilePath $reason $detail)

# Console menus (↑/↓, Enter and Esc); footer uses ui.footer_nav / ui.footer_back
$items = @(@{ Value = 'OPT1'; Label = (Get-AegisString 'menu.admin.tasks_label') })
$choice = [string](Show-AegisConsoleMenu -Items $items -AllowBack -BackValue 'BACK' -Panel)

# Yes/No validation (supports S/N and Y/N)
if (Test-AegisYesResponse $answer) { ... }
```

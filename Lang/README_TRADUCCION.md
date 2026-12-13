# Paquetes de Idioma — Aegis Phoenix Suite

> 🌐 **Español** | [English](README_TRADUCCION.en.md) · [← README principal](../README.md)

Aegis Phoenix Suite detecta automáticamente el idioma del sistema anfitrión (`[System.Globalization.CultureInfo]::CurrentUICulture`) al iniciar y carga el paquete correspondiente desde esta carpeta `Lang\`.

## Cómo funciona la detección

1. **Preferencia guardada (`Config\settings.json`):** Si `"Language"` está en `"auto"` (predeterminado), se usa el idioma de Windows. La preferencia se lee de forma temprana al arrancar (incluso antes de los avisos de administrador, instancia única y actualizaciones) y puede cambiarse en caliente desde **Suite → Idioma / Language**.
2. **Resolución en cascada:** Si Windows está en `pt-BR`, primero busca `Lang\pt-BR.json`; si no existe, busca `Lang\pt.json`; si tampoco existe, usa `Lang\es.json`.
3. **Respaldo por clave y tolerancia a fallos:** Si a una traducción le falta alguna clave nueva, se muestra automáticamente el texto de `Lang\es.json`. Si faltara el archivo `Script\I18n.ps1`, el núcleo activa funciones de respaldo para mostrar `[clave]` sin generar errores en cadena.
4. **Registros técnicos y respaldos:** Los logs forenses (`Logs\Registro.log`), las bitácoras en `Backup\Operations` y los identificadores estables de ajustes (`Backup\Tweaks`) permanecen independientes del idioma de la interfaz para garantizar compatibilidad entre versiones e idiomas.

## Cómo crear una traducción nueva (ejemplo: portugués `pt.json`)

1. Copia `Lang\en.json` (o `Lang\es.json`) y renómbralo con el código ISO del idioma, por ejemplo `Lang\pt.json` o `Lang\fr.json`.
2. Edita el bloque `_meta` al inicio del archivo:
   ```json
   "_meta": {
     "code": "pt",
     "name": "Portuguese",
     "nativeName": "Português",
     "author": "Tu Nombre"
   }
   ```
3. Traduce solo los **valores** (a la derecha de `:`). No modifiques los nombres de las claves ni los marcadores `{0}`, `{1}` que insertan rutas, números o versiones.
4. Guarda el archivo en **UTF-8**.
5. Abre Aegis Phoenix Suite: el nuevo idioma aparecerá automáticamente en **Suite → Idioma / Language** y se activará automáticamente en sistemas Windows con ese idioma.

## Uso en nuevos módulos PowerShell

```powershell
Write-Host (Get-AegisString 'menu.main.heading_title') -ForegroundColor Cyan
Write-Host (Get-AegisString 'cleaning.status_completed') -ForegroundColor Green

# Mensajes con marcadores {0}, {1}: se pasan como argumentos o con -FormatArgs
throw (Get-AegisString 'core.err_process_failed' $FilePath $reason $detail)

# Menús de consola (↑/↓, Enter y Esc); el pie usa ui.footer_nav / ui.footer_back
$items = @(@{ Value = 'OPT1'; Label = (Get-AegisString 'menu.admin.tasks_label') })
$opcion = [string](Show-AegisConsoleMenu -Items $items -AllowBack -BackValue 'BACK' -Panel)

# Validación de respuestas S/N o Y/N
if (Test-AegisYesResponse $respuesta) { ... }
```

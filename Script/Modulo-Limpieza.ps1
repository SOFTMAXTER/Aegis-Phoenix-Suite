# =================================================================
#  Modulo-Limpieza
#
#  CONTENIDO   : Show-CleaningMenu, Clean-BrowserCaches
#  DEPENDENCIAS DEL NUCLEO (heredadas via dot-source):
#    - Write-Log                      : registro de eventos en el log de la suite
#    - Invoke-AegisNativeProcess      : ejecucion controlada de procesos nativos (wevtutil, dism, robocopy, etc.)
#    - Test-AegisCapability           : verifica disponibilidad de un comando/capacidad del sistema
#    - New-AegisOperationJournal      : abre una bitacora de auditoria para una operacion
#    - Complete-AegisOperationJournal : cierra y guarda la bitacora de una operacion
#
#  CARGA       : . "$PSScriptRoot\Modulo-Limpieza.ps1"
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

function Get-AegisSafeCleanupEntries {
    param([Parameter(Mandatory=$true)][string]$RootPath)
    $files = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    $dirs = [System.Collections.Generic.List[System.IO.DirectoryInfo]]::new()
    $errors = [System.Collections.Generic.List[string]]::new()
    $queue = [System.Collections.Generic.Queue[string]]::new()
    $queue.Enqueue($RootPath)

    while ($queue.Count -gt 0) {
        $currentDir = $queue.Dequeue()
        try {
            $entries = @(Get-ChildItem -LiteralPath $currentDir -Force -ErrorAction Stop)
        } catch {
            $errors.Add("Enumeracion '$currentDir': $($_.Exception.Message)")
            continue
        }
        foreach ($entry in $entries) {
            # Nunca seguir enlaces simbolicos ni junctions (previene borrado fuera de ruta al correr como Admin)
            if (($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
            if ($entry.PSIsContainer) {
                $dirs.Add($entry)
                $queue.Enqueue($entry.FullName)
            } else {
                $files.Add($entry)
            }
        }
    }
    return [PSCustomObject]@{ Files=$files; Directories=$dirs; Errors=$errors }
}

function Get-CleanableSize {
    param([string[]]$Paths)
    [long]$totalSize = 0
    foreach ($path in $Paths) {
        try {
            if (Test-Path -LiteralPath $path -PathType Container) {
                $scan = Get-AegisSafeCleanupEntries -RootPath $path
                foreach ($f in $scan.Files) { $totalSize += [long]$f.Length }
            }
        }
        catch {
            Write-Warning (Get-AegisString 'cleaning.warn_calc_size' $path $_.Exception.Message)
        }
    }
    return $totalSize
}

# --- FUNCIoN AUXILIAR NUEVA: Elimina archivos de forma robusta ---

function Remove-FilesSafely {
    param(
        [string]$Path,
        [switch]$ForceSystemFiles = $false
    )
    
    Write-Host (Get-AegisString 'cleaning.console_cleaning_path' $Path) -ForegroundColor Gray
    
    $result = [ordered]@{ Path=$Path; Scanned=0; Deleted=0; Failed=0; FreedBytes=[long]0; Errors=[System.Collections.Generic.List[string]]::new() }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Write-Host (Get-AegisString 'cleaning.console_path_not_found' $Path) -ForegroundColor Gray
        return [PSCustomObject]$result
    }

    $scan = Get-AegisSafeCleanupEntries -RootPath $Path
    foreach ($enumErr in $scan.Errors) {
        $result.Failed++
        $result.Errors.Add($enumErr)
    }

    foreach ($file in $scan.Files) {
        $result.Scanned++
        $length = [long]$file.Length
        try {
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
            $result.Deleted++
            $result.FreedBytes += $length
        } catch {
            if ($ForceSystemFiles) {
                try {
                    $item = Get-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
                    $item.IsReadOnly = $false
                    Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
                    $result.Deleted++
                    $result.FreedBytes += $length
                } catch {
                    $result.Failed++
                    $result.Errors.Add("$($file.FullName): $($_.Exception.Message)")
                }
            } else {
                $result.Failed++
                $result.Errors.Add("$($file.FullName): $($_.Exception.Message)")
            }
        }
    }

    foreach ($dir in @($scan.Directories | Sort-Object { $_.FullName.Length } -Descending)) {
        try {
            if (-not (Get-ChildItem -LiteralPath $dir.FullName -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                Remove-Item -LiteralPath $dir.FullName -Force -ErrorAction SilentlyContinue
            }
        } catch {
            $result.Errors.Add("Directorio '$($dir.FullName)': $($_.Exception.Message)")
        }
    }

    foreach ($errorDetail in $result.Errors) { Write-Log -LogLevel WARN -Message "LIMPIEZA: $errorDetail" }
    $percent = if ($result.Scanned -gt 0) { [math]::Round(($result.Deleted / $result.Scanned) * 100, 1) } else { 100 }
    Write-Host (Get-AegisString 'cleaning.console_remove_result' $result.Deleted $result.Scanned $percent $result.Failed) -ForegroundColor $(if ($result.Failed -eq 0) { 'Green' } else { 'Yellow' })
    return [PSCustomObject]$result
}

function Initialize-AegisCleanMgrWindowHelper {
    if (-not ([System.Management.Automation.PSTypeName]'AegisCleanMgrWindowHelper').Type) {
        $windowHelperDef = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class AegisCleanMgrWindowHelper {
    [StructLayout(LayoutKind.Sequential)]
    private struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool IsWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    private static extern int GetWindowLong(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll")]
    private static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    private static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    private const int GWL_STYLE = -16;
    private const int GWL_EXSTYLE = -20;
    private const int WS_CAPTION = 0x00C00000;
    private const int WS_EX_TOPMOST = 0x00000008;
    private const int WS_EX_TRANSPARENT = 0x00000020;
    private const int WS_EX_TOOLWINDOW = 0x00000080;
    private const int WS_EX_NOACTIVATE = 0x08000000;
    private const uint SWP_NOSIZE = 0x0001;
    private const uint SWP_NOMOVE = 0x0002;
    private const uint SWP_NOACTIVATE = 0x0010;
    private const uint SWP_SHOWWINDOW = 0x0040;
    private const int SW_SHOWNOACTIVATE = 4;
    private const int SW_RESTORE = 9;
    private const uint WM_CLOSE = 0x0010;

    public static bool IsCandidateAppWindow(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero || !IsWindow(hWnd) || !IsWindowVisible(hWnd)) return false;
        int exStyle = GetWindowLong(hWnd, GWL_EXSTYLE);
        if ((exStyle & (WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW | WS_EX_TRANSPARENT)) != 0) return false;
        int style = GetWindowLong(hWnd, GWL_STYLE);
        if ((style & WS_CAPTION) != WS_CAPTION && GetWindowTextLength(hWnd) <= 0) return false;
        RECT rect;
        if (!GetWindowRect(hWnd, out rect)) return false;
        if (!IsIconic(hWnd) && ((rect.Right - rect.Left) <= 80 || (rect.Bottom - rect.Top) <= 40)) return false;
        return true;
    }

    public static IntPtr[] FindVisibleWindowsByPid(int pid) {
        List<IntPtr> result = new List<IntPtr>();
        if (pid <= 0) return result.ToArray();
        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam) {
            uint windowPid = 0;
            GetWindowThreadProcessId(hWnd, out windowPid);
            if (windowPid == (uint)pid && IsCandidateAppWindow(hWnd)) {
                result.Add(hWnd);
            }
            return true;
        }, IntPtr.Zero);
        return result.ToArray();
    }

    public static bool IsWindowTopMost(IntPtr hWnd) {
        return hWnd != IntPtr.Zero && IsWindow(hWnd) && ((GetWindowLong(hWnd, GWL_EXSTYLE) & WS_EX_TOPMOST) != 0);
    }

    public static int EnsureProcessWindowsTopMost(int pid, bool restoreMinimized) {
        IntPtr[] windows = FindVisibleWindowsByPid(pid);
        int count = 0;
        for (int i = windows.Length - 1; i >= 0; i--) {
            IntPtr hWnd = windows[i];
            if (IsIconic(hWnd)) {
                if (restoreMinimized) {
                    ShowWindow(hWnd, SW_SHOWNOACTIVATE);
                } else {
                    continue;
                }
            }
            if (!IsWindowTopMost(hWnd)) {
                SetWindowPos(hWnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
            }
            count++;
        }
        return count;
    }

    public static bool BringProcessWindowsToFront(int pid) {
        IntPtr[] windows = FindVisibleWindowsByPid(pid);
        if (windows.Length == 0) return false;
        for (int i = windows.Length - 1; i >= 0; i--) {
            IntPtr hWnd = windows[i];
            if (IsIconic(hWnd)) ShowWindow(hWnd, SW_RESTORE);
            SetWindowPos(hWnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
        }
        SetForegroundWindow(windows[0]);
        return true;
    }

    public static int CloseProcessWindows(int pid) {
        IntPtr[] windows = FindVisibleWindowsByPid(pid);
        int posted = 0;
        for (int i = 0; i < windows.Length; i++) {
            if (PostMessage(windows[i], WM_CLOSE, IntPtr.Zero, IntPtr.Zero)) {
                posted++;
            }
        }
        return posted;
    }
}
'@
        Add-Type -TypeDefinition $windowHelperDef -ErrorAction Stop | Out-Null
    }
}

function Invoke-AegisCleaningProcess {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)][string]$FilePath,
        [string[]]$ArgumentList = @(),
        [ValidateRange(0, 86400)][int]$TimeoutSeconds = 7200,
        [int[]]$ValidExitCodes = @(0),
        [switch]$GuiWindow,
        [scriptblock]$OnProcessStarted,
        [scriptblock]$OnOutputChunk,
        [scriptblock]$OnTick,
        [scriptblock]$ShouldCancel,
        [switch]$NoThrow
    )

    if (-not ([System.Management.Automation.PSTypeName]'System.Windows.Forms.Application').Type) {
        Add-Type -AssemblyName System.Windows.Forms
    }

    $resolvedCommand = Get-Command -Name $FilePath -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $resolvedCommand -and -not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        if (Get-Command -Name Get-AegisString -ErrorAction SilentlyContinue) {
            throw (Get-AegisString 'cleaning.err_exe_missing' $FilePath)
        }
        throw "No se encontro el ejecutable requerido: $FilePath"
    }
    $resolvedPath = if ($resolvedCommand) { $resolvedCommand.Source } else { $FilePath }
    if ([string]::IsNullOrWhiteSpace($resolvedPath)) { $resolvedPath = $FilePath }

    $hasArgConverter = $null -ne (Get-Command -Name 'ConvertTo-AegisNativeArgument' -ErrorAction SilentlyContinue)
    $formattedArgs = ($ArgumentList | ForEach-Object {
        $argText = [string]$_
        if ($hasArgConverter) {
            ConvertTo-AegisNativeArgument -Argument $argText
        } elseif ([string]::IsNullOrEmpty($argText)) {
            '""'
        } elseif ($argText -match '[\s"]') {
            '"' + ($argText -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
        } else {
            $argText
        }
    }) -join ' '

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $resolvedPath
    $startInfo.Arguments = $formattedArgs
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = -not $GuiWindow
    $startInfo.RedirectStandardOutput = -not $GuiWindow
    $startInfo.RedirectStandardError = -not $GuiWindow

    if ($GuiWindow) {
        Initialize-AegisCleanMgrWindowHelper
    }

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $startInfo
    $startedAt = Get-Date
    $timedOut = $false
    $cancelled = $false
    $stdout = ''
    $stderr = ''
    $stdoutBuilder = $null
    $stdoutBuffer = $null
    $stdoutReadTask = $null
    $stderrTask = $null

    try {
        if (-not $process.Start()) {
            if (Get-Command -Name Get-AegisString -ErrorAction SilentlyContinue) {
                throw (Get-AegisString 'cleaning.err_process_start' $FilePath)
            }
            throw "No fue posible iniciar '$FilePath'."
        }
        try { [void]$process.Handle } catch {}

        if (-not $GuiWindow) {
            $stdoutBuilder = New-Object System.Text.StringBuilder
            $stdoutBuffer = New-Object char[] 4096
            $stdoutReadTask = $process.StandardOutput.ReadAsync($stdoutBuffer, 0, $stdoutBuffer.Length)
            $stderrTask = $process.StandardError.ReadToEndAsync()
        }

        if ($OnProcessStarted) {
            & $OnProcessStarted $process
        }

        $lastWindowCheck = [DateTime]::MinValue
        $lastTickAt = [DateTime]::MinValue
        while (-not $process.HasExited) {
            [System.Windows.Forms.Application]::DoEvents()

            if (-not $GuiWindow -and $stdoutReadTask) {
                $chunkLoops = 0
                while ($stdoutReadTask -and $stdoutReadTask.IsCompleted -and $chunkLoops -lt 16) {
                    $chunkLoops++
                    try {
                        $charsRead = $stdoutReadTask.GetAwaiter().GetResult()
                        if ($charsRead -gt 0) {
                            $chunk = New-Object string ($stdoutBuffer, 0, $charsRead)
                            [void]$stdoutBuilder.Append($chunk)
                            if ($OnOutputChunk) {
                                & $OnOutputChunk $chunk
                            }
                            $stdoutReadTask = $process.StandardOutput.ReadAsync($stdoutBuffer, 0, $stdoutBuffer.Length)
                        } else {
                            $stdoutReadTask = $null
                        }
                    } catch {
                        $stdoutReadTask = $null
                    }
                }
            }

            if ($ShouldCancel -and (& $ShouldCancel)) {
                $cancelled = $true
                if ($GuiWindow) {
                    [void][AegisCleanMgrWindowHelper]::CloseProcessWindows($process.Id)
                    $cancelDeadline = (Get-Date).AddMilliseconds(3000)
                    while (-not $process.HasExited -and (Get-Date) -lt $cancelDeadline) {
                        [System.Windows.Forms.Application]::DoEvents()
                        [void]$process.WaitForExit(50)
                    }
                    if (-not $process.HasExited) {
                        try { $process.Kill() } catch {}
                        [void]$process.WaitForExit(5000)
                    }
                } else {
                    try { $process.Kill() } catch {}
                    [void]$process.WaitForExit(5000)
                }
                break
            }

            $now = Get-Date
            if ($OnTick -and ($now - $lastTickAt).TotalMilliseconds -ge 1000) {
                $lastTickAt = $now
                & $OnTick ($now - $startedAt) $process
            }

            if ($GuiWindow) {
                if (($now - $lastWindowCheck).TotalMilliseconds -ge 150) {
                    $lastWindowCheck = $now
                    [void][AegisCleanMgrWindowHelper]::EnsureProcessWindowsTopMost($process.Id, $false)
                }
            }

            if ($TimeoutSeconds -gt 0 -and ($now - $startedAt).TotalSeconds -ge $TimeoutSeconds) {
                $timedOut = $true
                try { $process.Kill() } catch {}
                [void]$process.WaitForExit(5000)
                break
            }

            [void]$process.WaitForExit(50)
        }

        if (-not $GuiWindow) {
            $streamWaitMs = if ($cancelled) { 150 } elseif ($timedOut) { 2000 } else { 15000 }
            if ($stdoutReadTask) {
                $drainDeadline = (Get-Date).AddMilliseconds($streamWaitMs)
                while ($stdoutReadTask -and (Get-Date) -lt $drainDeadline) {
                    $remainingMs = [int][Math]::Max(1, ($drainDeadline - (Get-Date)).TotalMilliseconds)
                    if (-not $stdoutReadTask.Wait([Math]::Min(100, $remainingMs))) {
                        [System.Windows.Forms.Application]::DoEvents()
                        continue
                    }
                    try {
                        $charsRead = $stdoutReadTask.GetAwaiter().GetResult()
                        if ($charsRead -gt 0) {
                            $chunk = New-Object string ($stdoutBuffer, 0, $charsRead)
                            [void]$stdoutBuilder.Append($chunk)
                            if ($OnOutputChunk -and -not $cancelled) {
                                & $OnOutputChunk $chunk
                            }
                            if ($cancelled) {
                                $stdoutReadTask = $null
                            } else {
                                $stdoutReadTask = $process.StandardOutput.ReadAsync($stdoutBuffer, 0, $stdoutBuffer.Length)
                            }
                        } else {
                            $stdoutReadTask = $null
                        }
                    } catch {
                        $stdoutReadTask = $null
                    }
                }
            }
            $stdout = if ($stdoutBuilder) { $stdoutBuilder.ToString() } else { '' }
            if ($stderrTask -and $stderrTask.Wait($streamWaitMs)) { $stderr = $stderrTask.Result }
        }
        $exitCode = if ($timedOut -or $cancelled) { -1 } else { $process.ExitCode }
    } finally {
        $process.Dispose()
    }

    $result = [PSCustomObject]@{
        FilePath   = $resolvedPath
        Arguments  = @($ArgumentList)
        ExitCode   = $exitCode
        TimedOut   = $timedOut
        Cancelled  = $cancelled
        Succeeded  = (-not $timedOut -and -not $cancelled -and $exitCode -in $ValidExitCodes)
        StdOut     = [string]$stdout
        StdErr     = [string]$stderr
        DurationMs = [math]::Round(((Get-Date) - $startedAt).TotalMilliseconds)
    }
    if (-not $result.Succeeded -and -not $cancelled -and -not $NoThrow) {
        $detail = @($stderr, $stdout) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1
        if (Get-Command -Name Get-AegisString -ErrorAction SilentlyContinue) {
            $reason = if ($timedOut) { Get-AegisString 'cleaning.reason_timeout' $TimeoutSeconds } else { Get-AegisString 'cleaning.reason_exit_code' $exitCode }
            throw (Get-AegisString 'cleaning.err_process_failed' $FilePath $reason ([string]$detail))
        }
        $reason = if ($timedOut) { "Tiempo de espera agotado ($TimeoutSeconds s)." } else { "Codigo de salida $exitCode." }
        throw "$FilePath fallo. $reason $detail"
    }
    return $result
}

# --- FUNCIoN MEJORADA Y BLINDADA: Menu Principal de Limpieza ---

function Show-CleaningMenu {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    # --- 1. CONFIGURACION DEL FORMULARIO ---
    $form = New-Object System.Windows.Forms.Form
    $form.Text = Get-AegisString 'cleaning.form_title'
    $form.Size = New-Object System.Drawing.Size(900, 650)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
    $form.ForeColor = [System.Drawing.Color]::White

    # --- 2. VARIABLES Y RUTAS ---
    $tempPaths = @(
        "$env:TEMP", "$env:windir\Temp", "$env:windir\Minidump", "$env:LOCALAPPDATA\CrashDumps",
        "$env:windir\Prefetch", "$env:windir\SoftwareDistribution\Download", "$env:windir\LiveKernelReports"
    )
    $cachePaths = @(
        "$env:LOCALAPPDATA\D3DSCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:windir\SoftwareDistribution\DeliveryOptimization"
    )

    # --- 3. UI SUPERIOR ---
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = Get-AegisString 'cleaning.header_title'
    $lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Location = New-Object System.Drawing.Point(20, 15)
    $lblTitle.AutoSize = $true
    $form.Controls.Add($lblTitle)

    $btnScan = New-Object System.Windows.Forms.Button
    $btnScan.Text = Get-AegisString 'cleaning.btn_scan'
    $btnScan.Location = New-Object System.Drawing.Point(700, 20)
    $btnScan.Size = New-Object System.Drawing.Size(160, 30)
    $btnScan.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnScan.ForeColor = [System.Drawing.Color]::White
    $btnScan.FlatStyle = "Flat"
    $form.Controls.Add($btnScan)

    # --- 4. DATAGRIDVIEW ---
    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Location = New-Object System.Drawing.Point(20, 70)
    $grid.Size = New-Object System.Drawing.Size(840, 350)
    $grid.BackgroundColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $grid.BorderStyle = "None"
    $grid.GridColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $grid.RowHeadersVisible = $false
    $grid.AllowUserToAddRows = $false
    $grid.SelectionMode = "FullRowSelect"
    $grid.MultiSelect = $false
    $grid.AutoSizeColumnsMode = "Fill"

    try {
        $dbProp = $grid.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]::Instance -bor [System.Reflection.BindingFlags]::NonPublic)
        if ($dbProp) { $dbProp.SetValue($grid, $true, $null) }
    } catch {}

    # Estilos
    $defaultStyle = New-Object System.Windows.Forms.DataGridViewCellStyle
    $defaultStyle.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)
    $defaultStyle.ForeColor = [System.Drawing.Color]::White
    $defaultStyle.SelectionBackColor = [System.Drawing.Color]::FromArgb(80, 80, 80)
    $defaultStyle.SelectionForeColor = [System.Drawing.Color]::White
    $grid.DefaultCellStyle = $defaultStyle
    $grid.ColumnHeadersDefaultCellStyle = $defaultStyle
    $grid.EnableHeadersVisualStyles = $false

    # Columnas
    $colCheck = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
    $colCheck.HeaderText = Get-AegisString 'cleaning.col_check'
    $colCheck.Width = 30
    $colCheck.Name = "Check"
    $grid.Columns.Add($colCheck) | Out-Null

    $colCat = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colCat.HeaderText = Get-AegisString 'cleaning.col_category'
    $colCat.Name = "Category"
    $colCat.ReadOnly = $true
    $colCat.Width = 150
    $grid.Columns.Add($colCat) | Out-Null

    $colDesc = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colDesc.HeaderText = Get-AegisString 'cleaning.col_description'
    $colDesc.Name = "Desc"
    $colDesc.ReadOnly = $true
    $colDesc.Width = 350
    $grid.Columns.Add($colDesc) | Out-Null

    $colSize = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colSize.HeaderText = Get-AegisString 'cleaning.col_size'
    $colSize.Name = "Size"
    $colSize.ReadOnly = $true
    $colSize.Width = 120
    $grid.Columns.Add($colSize) | Out-Null

    $colType = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $colType.Name = "InternalType"
    $colType.Visible = $false
    $grid.Columns.Add($colType) | Out-Null

    $form.Controls.Add($grid)

    # --- 5. AGREGAR FILAS BASE ---
    $pendingText = Get-AegisString 'cleaning.status_pending'
    $row1 = $grid.Rows.Add($false, (Get-AegisString 'cleaning.row_temp_cat'), (Get-AegisString 'cleaning.row_temp_desc'), $pendingText, "TEMP")
    $row2 = $grid.Rows.Add($false, (Get-AegisString 'cleaning.row_cache_cat'), (Get-AegisString 'cleaning.row_cache_desc'), $pendingText, "CACHE")
    $row3 = $grid.Rows.Add($false, (Get-AegisString 'cleaning.row_bin_cat'), (Get-AegisString 'cleaning.row_bin_desc'), $pendingText, "BIN")
    $row4 = $grid.Rows.Add($false, (Get-AegisString 'cleaning.row_deep_cat'), (Get-AegisString 'cleaning.row_deep_desc'), (Get-AegisString 'cleaning.size_na'), "DEEP")
    
    # Colorear la fila DEEP para advertencia
    $grid.Rows[$row4].DefaultCellStyle.ForeColor = [System.Drawing.Color]::Orange

    # --- 6. BARRA DE PROGRESO Y ESTADO ---
    $progressBar = New-Object System.Windows.Forms.ProgressBar
    $progressBar.Location = New-Object System.Drawing.Point(20, 440)
    $progressBar.Size = New-Object System.Drawing.Size(840, 14)
    $progressBar.Style = "Continuous"
    $progressBar.Visible = $false
    $form.Controls.Add($progressBar)

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = Get-AegisString 'cleaning.status_ready'
    $lblStatus.Location = New-Object System.Drawing.Point(20, 470)
    $lblStatus.AutoSize = $true
    $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
    $form.Controls.Add($lblStatus)

    # --- 7. BOTONES INFERIORES ---
    $btnClean = New-Object System.Windows.Forms.Button
    $btnClean.Text = Get-AegisString 'cleaning.btn_run_clean'
    $btnClean.Location = New-Object System.Drawing.Point(560, 520)
    $btnClean.Size = New-Object System.Drawing.Size(300, 50)
    $btnClean.BackColor = [System.Drawing.Color]::Crimson
    $btnClean.ForeColor = [System.Drawing.Color]::White
    $btnClean.FlatStyle = "Flat"
    $btnClean.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($btnClean)

    $chkForce = New-Object System.Windows.Forms.CheckBox
    $chkForce.Text = Get-AegisString 'cleaning.chk_close_browsers'
    $chkForce.Location = New-Object System.Drawing.Point(20, 520)
    $chkForce.AutoSize = $true
    $chkForce.Checked = $false
    $form.Controls.Add($chkForce)

    $cleanState = @{
        IsRunning         = $false
        ActiveCleanMgrPid = 0
        CancelRequested   = $false
    }

    $btnFocusCleanMgr = New-Object System.Windows.Forms.Button
    $btnFocusCleanMgr.Text = Get-AegisString 'cleaning.btn_show_cleanmgr'
    $btnFocusCleanMgr.Location = New-Object System.Drawing.Point(20, 552)
    $btnFocusCleanMgr.Size = New-Object System.Drawing.Size(220, 30)
    $btnFocusCleanMgr.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
    $btnFocusCleanMgr.ForeColor = [System.Drawing.Color]::White
    $btnFocusCleanMgr.FlatStyle = "Flat"
    $btnFocusCleanMgr.Cursor = [System.Windows.Forms.Cursors]::Hand
    $btnFocusCleanMgr.Visible = $false
    $form.Controls.Add($btnFocusCleanMgr)

    $btnCancelClean = New-Object System.Windows.Forms.Button
    $btnCancelClean.Text = Get-AegisString 'cleaning.btn_cancel'
    $btnCancelClean.Location = New-Object System.Drawing.Point(255, 552)
    $btnCancelClean.Size = New-Object System.Drawing.Size(160, 30)
    $btnCancelClean.BackColor = [System.Drawing.Color]::FromArgb(150, 55, 45)
    $btnCancelClean.ForeColor = [System.Drawing.Color]::White
    $btnCancelClean.FlatStyle = "Flat"
    $btnCancelClean.Cursor = [System.Windows.Forms.Cursors]::Hand
    $btnCancelClean.Visible = $false
    $form.Controls.Add($btnCancelClean)

    $btnFocusCleanMgr.Add_Click({
        if ($cleanState.ActiveCleanMgrPid -gt 0) {
            try {
                Initialize-AegisCleanMgrWindowHelper
                [void][AegisCleanMgrWindowHelper]::BringProcessWindowsToFront($cleanState.ActiveCleanMgrPid)
            } catch {}
        }
    })

    $btnCancelClean.Add_Click({
        if (-not $cleanState.IsRunning) { return }
        if ([System.Windows.Forms.MessageBox]::Show($form, (Get-AegisString 'cleaning.msg_cancel_confirm'), (Get-AegisString 'cleaning.title_cancel_confirm'), [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question) -eq 'Yes') {
            $cleanState.CancelRequested = $true
            $btnCancelClean.Enabled = $false
            $lblStatus.Text = Get-AegisString 'cleaning.status_cancelling'
            $lblStatus.ForeColor = [System.Drawing.Color]::Orange
            $form.Refresh()
        }
    })

    $formatElapsed = {
        param([TimeSpan]$ts)
        if ($ts.TotalHours -ge 1) { return $ts.ToString('hh\:mm\:ss') }
        return $ts.ToString('mm\:ss')
    }

    $form.Add_Activated({
        if ($cleanState.ActiveCleanMgrPid -gt 0) {
            try {
                Initialize-AegisCleanMgrWindowHelper
                [void][AegisCleanMgrWindowHelper]::EnsureProcessWindowsTopMost($cleanState.ActiveCleanMgrPid, $true)
            } catch {}
        }
    })

    $form.Add_FormClosing({
        param($sender, $e)
        if ($cleanState.IsRunning) {
            $e.Cancel = $true
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisString 'cleaning.msg_operation_running'), (Get-AegisString 'cleaning.title_operation_running'), [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
        }
    })

    # --- LOGICA: SCAN ---
    $btnScan.Add_Click({
        $cleanState.IsRunning = $true
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $btnScan.Enabled = $false
        $btnClean.Enabled = $false
        $progressBar.Style = "Continuous"
        $progressBar.Value = 0
        $progressBar.Maximum = 3
        $progressBar.Visible = $true
        $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
        $lblStatus.Text = Get-AegisString 'cleaning.status_scan_temp'
        $form.Refresh()
        [System.Windows.Forms.Application]::DoEvents()

        $shell = $null
        try {
            $sizeTemp = Get-CleanableSize -Paths $tempPaths
            $grid.Rows[0].Cells["Size"].Value = Get-AegisString 'cleaning.size_mb' ([math]::Round($sizeTemp / 1MB, 2))
            $progressBar.Value = 1
            $lblStatus.Text = Get-AegisString 'cleaning.status_scan_cache'
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()

            $sizeCache = Get-CleanableSize -Paths $cachePaths
            $grid.Rows[1].Cells["Size"].Value = Get-AegisString 'cleaning.size_mb' ([math]::Round($sizeCache / 1MB, 2))
            $progressBar.Value = 2
            $lblStatus.Text = Get-AegisString 'cleaning.status_scan_bin'
            $form.Refresh()
            [System.Windows.Forms.Application]::DoEvents()

            [long]$sizeBin = 0
            $shell = New-Object -ComObject Shell.Application
            $binItems = $shell.NameSpace(0x0a).Items()
            foreach ($item in $binItems) {
                if ($item.IsFolder -and (Test-Path -LiteralPath $item.Path -PathType Container)) {
                    $sizeBin += Get-CleanableSize -Paths @($item.Path)
                } else {
                    try { $sizeBin += [long]$item.Size } catch {}
                }
            }
            $grid.Rows[2].Cells["Size"].Value = Get-AegisString 'cleaning.size_mb' ([math]::Round($sizeBin / 1MB, 2))
            $progressBar.Value = 3
            $lblStatus.Text = Get-AegisString 'cleaning.status_scan_done'
            $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
        } catch {
            $lblStatus.Text = Get-AegisString 'cleaning.status_scan_partial' $_.Exception.Message
            $lblStatus.ForeColor = [System.Drawing.Color]::Orange
            Write-Log -LogLevel WARN -Message "LIMPIEZA: Analisis parcial: $($_.Exception.Message)"
        } finally {
            if ($shell) { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
            $cleanState.IsRunning = $false
            $progressBar.Visible = $false
            $progressBar.Value = 0
            $btnScan.Enabled = $true
            $btnClean.Enabled = $true
            $form.Cursor = [System.Windows.Forms.Cursors]::Default
        }
    })

    $grid.Add_KeyDown({
        param($sender, $e)
        if ($e.KeyCode -eq 'Space') {
            $e.SuppressKeyPress = $true
            foreach ($row in $sender.SelectedRows) {
                if (-not $row.Cells["Check"].ReadOnly) {
                    $row.Cells["Check"].Value = -not ($row.Cells["Check"].Value)
                }
            }
        }
    })

    # --- LOGICA: CLEAN ---
    $btnClean.Add_Click({
        $grid.EndEdit()
        # Identificar qué se va a limpiar
        $tasks = @()
        foreach ($row in $grid.Rows) {
            if ($row.Cells["Check"].Value -eq $true) {
                $tasks += $row.Cells["InternalType"].Value
            }
        }

        if ($tasks.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($form, (Get-AegisString 'cleaning.msg_select_category'), (Get-AegisString 'common.notice'), 0, 48) | Out-Null
            return
        }

        # Advertencia especial para DEEP CLEAN
        if ($tasks -contains "DEEP") {
            $warn = Get-AegisString 'cleaning.msg_deep_warning'
            if ([System.Windows.Forms.MessageBox]::Show($form, $warn, (Get-AegisString 'common.critical_warning'), 4, 48) -ne 'Yes') { return }
        }

        # Confirmacion general
        if ([System.Windows.Forms.MessageBox]::Show($form, (Get-AegisString 'cleaning.msg_start_confirm'), (Get-AegisString 'common.confirm'), 4, 32) -ne 'Yes') { return }

        $cleanState.IsRunning = $true
        $cleanState.CancelRequested = $false
        $wasCancelled = $false
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $grid.Enabled = $false
        $chkForce.Enabled = $false
        $btnScan.Enabled = $false
        $btnClean.Enabled = $false
        $progressBar.Style = "Continuous"
        $progressBar.MarqueeAnimationSpeed = 0
        $progressBar.Value = 0
        $progressBar.Maximum = [Math]::Max(1, $tasks.Count)
        $progressBar.Visible = $true
        $currentStep = 0
        [long]$totalFreed = 0
        $cleanErrors = 0
        $journal = New-AegisOperationJournal -Module 'Limpieza' -Action 'Clean' -Targets $tasks -Metadata @{ CloseBrowsers=[bool]$chkForce.Checked }
        $operationResults = [System.Collections.Generic.List[object]]::new()

        try {
        # Cerrar procesos si es necesario
        if ($tasks -contains "TEMP" -or $tasks -contains "CACHE") {
            if ($chkForce.Checked) {
                $lblStatus.Text = Get-AegisString 'cleaning.status_closing_browsers'
                $lblStatus.ForeColor = [System.Drawing.Color]::Yellow
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()
                $browserProcesses = @(Get-Process -Name @('chrome','firefox','msedge','brave','opera') -ErrorAction SilentlyContinue)
                foreach ($browserProcess in $browserProcesses) { try { [void]$browserProcess.CloseMainWindow() } catch {} }
                if ($browserProcesses.Count -gt 0) { Start-Sleep -Seconds 3 }
                foreach ($browserProcess in $browserProcesses) {
                    try {
                        if (-not $browserProcess.HasExited) { Stop-Process -Id $browserProcess.Id -Force -ErrorAction Stop }
                    } catch {
                        $cleanErrors++
                        Write-Log -LogLevel WARN -Message "LIMPIEZA: No se pudo cerrar '$($browserProcess.ProcessName)': $($_.Exception.Message)"
                    }
                }
            }
        }

        # Bucle de tareas
        foreach ($type in $tasks) {
            if ($cleanState.CancelRequested) {
                $wasCancelled = $true
                break
            }
            try {
            switch ($type) {
                "TEMP" {
                    $lblStatus.Text = Get-AegisString 'cleaning.status_cleaning_temp'
                    [System.Windows.Forms.Application]::DoEvents()
                    foreach ($path in $tempPaths) {
                        if (Test-Path -LiteralPath $path) {
                            $cleanResult = Remove-FilesSafely -Path $path
                            $totalFreed += [long]$cleanResult.FreedBytes
                            $cleanErrors += [int]$cleanResult.Failed
                            $operationResults.Add($cleanResult)
                        }
                    }
                }
                "CACHE" {
                    $lblStatus.Text = Get-AegisString 'cleaning.status_cleaning_cache'
                    [System.Windows.Forms.Application]::DoEvents()
                    
                    Stop-Process -Name "explorer" -Force -ErrorAction SilentlyContinue
                    Start-Sleep -Milliseconds 500
                    
                    foreach ($path in $cachePaths) {
                        if (Test-Path -LiteralPath $path) {
                            $cleanResult = Remove-FilesSafely -Path $path
                            $totalFreed += [long]$cleanResult.FreedBytes
                            $cleanErrors += [int]$cleanResult.Failed
                            $operationResults.Add($cleanResult)
                        }
                    }
                    
                    # Miniaturas
                    $thumb = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
                    if (Test-Path -LiteralPath $thumb -PathType Container) {
                        foreach ($thumbFile in @(Get-ChildItem -LiteralPath $thumb -Filter "thumbcache_*.db" -File -ErrorAction SilentlyContinue)) {
                            try {
                                $len = [long]$thumbFile.Length
                                Remove-Item -LiteralPath $thumbFile.FullName -Force -ErrorAction Stop
                                $totalFreed += $len
                            } catch {
                                Write-Log -LogLevel WARN -Message "LIMPIEZA: Miniatura en uso '$($thumbFile.Name)': $($_.Exception.Message)"
                            }
                        }
                    }
                    
                    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
                        Start-Process "explorer.exe"
                    }
                }
                "BIN" {
                    $lblStatus.Text = Get-AegisString 'cleaning.status_cleaning_bin'
                    [System.Windows.Forms.Application]::DoEvents()
                    $shellBin = $null
                    try {
                        $shellBin = New-Object -ComObject Shell.Application
                        $items = $shellBin.NameSpace(0x0a).Items()
                        foreach ($i in $items) {
                            if ($i.IsFolder -and (Test-Path -LiteralPath $i.Path -PathType Container)) {
                                $totalFreed += Get-CleanableSize -Paths @($i.Path)
                            } else {
                                try { $totalFreed += [long]$i.Size } catch {}
                            }
                        }
                        
                        Clear-RecycleBin -Force -Confirm:$false -ErrorAction Stop
                    } catch {
                        $cleanErrors++
                        Write-Log -LogLevel WARN -Message "LIMPIEZA: No se pudo vaciar completamente la papelera: $($_.Exception.Message)"
                    } finally {
                        if ($shellBin) { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shellBin) }
                    }
                }
                "DEEP" {
                    $btnCancelClean.Visible = $true
                    $btnCancelClean.Enabled = $true
                    $progressBar.Value = 0
                    $progressBar.Style = "Marquee"
                    $progressBar.MarqueeAnimationSpeed = 30
                    $lblStatus.Text = Get-AegisString 'cleaning.status_deep_dism_init'
                    $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                    $form.Refresh()
                    [System.Windows.Forms.Application]::DoEvents()
                    
                    $stateFlagsBackup = [System.Collections.Generic.List[object]]::new()
                    try {
                        $dismState = @{
                            Percent     = $null
                            LastTiCheck = [DateTime]::MinValue
                            TiBusy      = $false
                            StartAt     = (Get-Date)
                        }
                        $dismResult = Invoke-AegisCleaningProcess -FilePath 'dism.exe' -ArgumentList @('/Online','/Cleanup-Image','/StartComponentCleanup','/NoRestart') -TimeoutSeconds 7200 -ShouldCancel {
                            $cleanState.CancelRequested
                        } -OnOutputChunk {
                            param($chunk)
                            if ($cleanState.CancelRequested -or [string]::IsNullOrEmpty($chunk)) { return }
                            $pctMatches = [regex]::Matches($chunk, '(\d{1,3}(?:[.,]\d+)?)\s*%')
                            if ($pctMatches.Count -gt 0) {
                                $rawNum = $pctMatches[$pctMatches.Count - 1].Groups[1].Value -replace ',', '.'
                                $parsedPct = 0.0
                                if ([double]::TryParse($rawNum, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsedPct)) {
                                    $clampedPct = [Math]::Max(0.0, [Math]::Min(100.0, $parsedPct))
                                    $dismState.Percent = $clampedPct
                                    $progressBar.Style = "Continuous"
                                    $progressBar.MarqueeAnimationSpeed = 0
                                    $progressBar.Maximum = 100
                                    $progressBar.Value = [int][Math]::Round($clampedPct)
                                    $elapsedText = & $formatElapsed ((Get-Date) - $dismState.StartAt)
                                    $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                                    $lblStatus.Text = Get-AegisString 'cleaning.status_deep_dism_pct' ([Math]::Round($clampedPct, 1)) $elapsedText
                                    $form.Refresh()
                                }
                            }
                        } -OnTick {
                            param($elapsed, $proc)
                            if ($cleanState.CancelRequested) { return }
                            $elapsedText = & $formatElapsed $elapsed
                            if ($null -ne $dismState.Percent) {
                                $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                                $lblStatus.Text = Get-AegisString 'cleaning.status_deep_dism_pct' ([Math]::Round($dismState.Percent, 1)) $elapsedText
                                return
                            }
                            if ($elapsed.TotalSeconds -ge 15) {
                                $now = Get-Date
                                if (($now - $dismState.LastTiCheck).TotalSeconds -ge 5) {
                                    $dismState.LastTiCheck = $now
                                    $dismState.TiBusy = [bool](Get-Process -Name 'TiWorker' -ErrorAction SilentlyContinue)
                                }
                                if ($dismState.TiBusy) {
                                    $lblStatus.ForeColor = [System.Drawing.Color]::Gold
                                    $lblStatus.Text = Get-AegisString 'cleaning.status_deep_dism_tiworker' $elapsedText
                                    return
                                }
                            }
                            $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                            $lblStatus.Text = Get-AegisString 'cleaning.status_deep_dism_running' $elapsedText
                        }

                        if ($dismResult.Cancelled) {
                            $wasCancelled = $true
                            $operationResults.Add([PSCustomObject]@{ Step='DISM StartComponentCleanup'; Success=$false; Cancelled=$true })
                            Write-Log -LogLevel WARN -Message 'LIMPIEZA: Limpieza profunda cancelada por el usuario durante DISM.'
                        } else {
                            $operationResults.Add([PSCustomObject]@{ Step='DISM StartComponentCleanup'; Success=$true; ExitCode=$dismResult.ExitCode })
                            
                            # No incluir Recycle Bin salvo que el usuario haya marcado la Papelera explicitamente
                            $handlers = @("Temporary Files", "Update Cleanup", "Windows Upgrade Log Files", "Previous Installations")
                            if ($tasks -contains "BIN") { $handlers += "Recycle Bin" }
                            foreach ($h in $handlers) {
                                $reg = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\$h"
                                if (Test-Path $reg) {
                                    $existing = Get-ItemProperty -Path $reg -Name 'StateFlags0099' -ErrorAction SilentlyContinue
                                    $hadValue = $null -ne $existing -and $null -ne $existing.PSObject.Properties['StateFlags0099']
                                    $oldValue = if ($hadValue) { $existing.StateFlags0099 } else { $null }
                                    $stateFlagsBackup.Add([PSCustomObject]@{ Path=$reg; HadValue=$hadValue; Value=$oldValue })
                                    Set-ItemProperty -Path $reg -Name "StateFlags0099" -Value 2 -Type DWord -Force -ErrorAction Stop
                                }
                            }
                            
                            if (Test-AegisCapability -Command 'cleanmgr.exe') {
                                $progressBar.Value = 0
                                $progressBar.Style = "Marquee"
                                $progressBar.MarqueeAnimationSpeed = 30
                                $lblStatus.Text = Get-AegisString 'cleaning.status_deep_cleanmgr_init'
                                $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                                $form.Refresh()
                                [System.Windows.Forms.Application]::DoEvents()

                                try {
                                    $cleanMgrResult = Invoke-AegisCleaningProcess -FilePath 'cleanmgr.exe' -ArgumentList @('/sagerun:99') -TimeoutSeconds 7200 -GuiWindow -ShouldCancel {
                                        $cleanState.CancelRequested
                                    } -OnProcessStarted {
                                        param($proc)
                                        $cleanState.ActiveCleanMgrPid = $proc.Id
                                        $btnFocusCleanMgr.Visible = $true
                                        $form.Refresh()
                                        [System.Windows.Forms.Application]::DoEvents()
                                    } -OnTick {
                                        param($elapsed, $proc)
                                        if (-not $cleanState.CancelRequested) {
                                            $lblStatus.ForeColor = [System.Drawing.Color]::Cyan
                                            $lblStatus.Text = Get-AegisString 'cleaning.status_deep_cleanmgr_running' (& $formatElapsed $elapsed)
                                        }
                                    }
                                    if ($cleanMgrResult.Cancelled) {
                                        $wasCancelled = $true
                                        $operationResults.Add([PSCustomObject]@{ Step='CleanMgr'; Success=$false; Cancelled=$true })
                                        Write-Log -LogLevel WARN -Message 'LIMPIEZA: Limpieza profunda cancelada por el usuario durante CleanMgr.'
                                    } else {
                                        $operationResults.Add([PSCustomObject]@{ Step='CleanMgr'; Success=$true; ExitCode=$cleanMgrResult.ExitCode })
                                    }
                                } finally {
                                    $cleanState.ActiveCleanMgrPid = 0
                                    $btnFocusCleanMgr.Visible = $false
                                }
                            } else {
                                Write-Log -LogLevel WARN -Message 'LIMPIEZA: CleanMgr no esta disponible; se completo solamente DISM.'
                            }
                            
                            if (-not $wasCancelled) {
                                $winOldPath = "$env:SystemDrive\Windows.old"
                                if (Test-Path -LiteralPath $winOldPath) {
                                    Write-Log -LogLevel WARN -Message "LIMPIEZA: Windows.old permanece tras DISM/CleanMgr; no se forzo su eliminacion."
                                    $lblStatus.Text = Get-AegisString 'cleaning.status_winold_remains'
                                }
                            }
                        }
                    } catch {
                        $cleanErrors++
                        $operationResults.Add([PSCustomObject]@{ Step='DeepClean'; Success=$false; Error=$_.Exception.Message })
                        Write-Log -LogLevel ERROR -Message "Error en Deep Clean GUI: $($_.Exception.Message)"
                    } finally {
                        $btnCancelClean.Visible = $false
                        $btnCancelClean.Enabled = $true
                        $progressBar.Value = 0
                        $progressBar.Maximum = [Math]::Max(1, $tasks.Count)
                        $progressBar.Style = "Continuous"
                        $progressBar.MarqueeAnimationSpeed = 0
                        foreach ($backupEntry in $stateFlagsBackup) {
                            try {
                                if ($backupEntry.HadValue) {
                                    Set-ItemProperty -Path $backupEntry.Path -Name 'StateFlags0099' -Value $backupEntry.Value -Type DWord -Force -ErrorAction Stop
                                } else {
                                    Remove-ItemProperty -Path $backupEntry.Path -Name 'StateFlags0099' -Force -ErrorAction SilentlyContinue
                                }
                            } catch {
                                $cleanErrors++
                                Write-Log -LogLevel ERROR -Message "LIMPIEZA: No se pudo restaurar StateFlags0099 en '$($backupEntry.Path)': $($_.Exception.Message)"
                            }
                        }
                    }
                }
            }
            } finally {
                $currentStep++
                $progressBar.Value = [Math]::Min($currentStep, $progressBar.Maximum)
                $form.Refresh()
                [System.Windows.Forms.Application]::DoEvents()
            }
        }
        $journalStatus = if ($wasCancelled) { 'Cancelled' } elseif ($cleanErrors -eq 0) { 'Completed' } else { 'Partial' }
        Complete-AegisOperationJournal -Journal $journal -Status $journalStatus -Results @($operationResults) | Out-Null
        } catch {
            $cleanErrors++
            Write-Log -LogLevel ERROR -Message "LIMPIEZA: Fallo no controlado: $($_.Exception.Message)"
            Complete-AegisOperationJournal -Journal $journal -Status Failed -Results @($_.Exception.Message) | Out-Null
        } finally {
            if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
                Start-Process "explorer.exe" -ErrorAction SilentlyContinue
            }
            $cleanState.IsRunning = $false
            $cleanState.CancelRequested = $false
            $cleanState.ActiveCleanMgrPid = 0
            $btnFocusCleanMgr.Visible = $false
            $btnCancelClean.Visible = $false
            $btnCancelClean.Enabled = $true
            $progressBar.Value = 0
            $progressBar.Maximum = [Math]::Max(1, $tasks.Count)
            $progressBar.Style = "Continuous"
            $progressBar.MarqueeAnimationSpeed = 0
            $progressBar.Visible = $false
            $form.Cursor = [System.Windows.Forms.Cursors]::Default
            $grid.Enabled = $true
            $chkForce.Enabled = $true
            $btnScan.Enabled = $true
            $btnClean.Enabled = $true
        }

        $freedMB = [math]::Round($totalFreed / 1MB, 2)
        if ($wasCancelled) {
            $lblStatus.Text = Get-AegisString 'cleaning.status_cancelled'
            $lblStatus.ForeColor = [System.Drawing.Color]::Orange
            $msg = Get-AegisString 'cleaning.msg_cancelled' $cleanErrors
            if ($totalFreed -gt 0) { $msg += (Get-AegisString 'cleaning.msg_freed_space' $freedMB) }
            [System.Windows.Forms.MessageBox]::Show($form, $msg, (Get-AegisString 'common.cancelled'), 0, 48) | Out-Null
        } else {
            $lblStatus.Text = Get-AegisString 'cleaning.status_completed'
            $lblStatus.ForeColor = [System.Drawing.Color]::LightGreen
            $msg = Get-AegisString 'cleaning.msg_completed' $cleanErrors
            if ($totalFreed -gt 0) { $msg += (Get-AegisString 'cleaning.msg_freed_space' $freedMB) }
            [System.Windows.Forms.MessageBox]::Show($form, $msg, (Get-AegisString 'common.result'), 0, $(if ($cleanErrors -eq 0) { 64 } else { 48 })) | Out-Null
        }
    })

    Set-AegisWindowTheme -Form $form
    $form.ShowDialog() | Out-Null
    $form.Dispose()
}

function Clean-BrowserCaches {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Log -LogLevel INFO -Message "MANTENIMIENTO: Inicio de limpieza robusta de navegadores."
    Clear-Host
    Write-AegisMenuHeading -Title (Get-AegisString 'cleaning.browser_heading_title') -Parent (Get-AegisString 'cleaning.browser_heading_parent')
    Write-Host ""
    Write-Host (Get-AegisString 'cleaning.browser_warn_close') -ForegroundColor Yellow
    Write-Host (Get-AegisString 'cleaning.browser_info_locks') -ForegroundColor Gray
    Write-Host ""
    
    if (-not (Test-AegisYesResponse (Read-Host (Get-AegisString 'cleaning.browser_confirm')))) { return }

    # Definición expandida de objetivos
    $browsers = @(
        @{ Name="Google Chrome"; Process="chrome"; Path="$env:LOCALAPPDATA\Google\Chrome\User Data\*\Cache*" },
        @{ Name="Google Chrome (Code Cache)"; Process="chrome"; Path="$env:LOCALAPPDATA\Google\Chrome\User Data\*\Code Cache" },
        @{ Name="Google Chrome (GPU)"; Process="chrome"; Path="$env:LOCALAPPDATA\Google\Chrome\User Data\*\GPUCache*" },
        @{ Name="Microsoft Edge"; Process="msedge"; Path="$env:LOCALAPPDATA\Microsoft\Edge\User Data\*\Cache*" },
        @{ Name="Microsoft Edge (Code Cache)"; Process="msedge"; Path="$env:LOCALAPPDATA\Microsoft\Edge\User Data\*\Code Cache" },
        @{ Name="Microsoft Edge (GPU)"; Process="msedge"; Path="$env:LOCALAPPDATA\Microsoft\Edge\User Data\*\GPUCache*" },
        @{ Name="Brave Browser"; Process="brave"; Path="$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\*\Cache*" },
        @{ Name="Brave Browser (Code Cache)"; Process="brave"; Path="$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\*\Code Cache" },
        @{ Name="Opera Stable"; Process="opera"; Path="$env:LOCALAPPDATA\Opera Software\Opera Stable\Cache*" },
        @{ Name="Opera Stable (Default)"; Process="opera"; Path="$env:LOCALAPPDATA\Opera Software\Opera Stable\Default\Cache*" },
        @{ Name="Opera GX"; Process="opera"; Path="$env:LOCALAPPDATA\Opera Software\Opera GX Stable\Cache*" },
        @{ Name="Opera GX (Default)"; Process="opera"; Path="$env:LOCALAPPDATA\Opera Software\Opera GX Stable\Default\Cache*" },
        @{ Name="Mozilla Firefox"; Process="firefox"; Path="$env:LOCALAPPDATA\Mozilla\Firefox\Profiles\*\cache2*" }
    )

    $globalFreed = 0

    foreach ($browserGroup in ($browsers | Group-Object Process)) {
        $processName = $browserGroup.Name
        $displayNames = ($browserGroup.Group.Name -join ', ')
        Write-Host (Get-AegisString 'cleaning.browser_analyzing' $displayNames) -ForegroundColor Cyan
        if (-not $PSCmdlet.ShouldProcess($displayNames, (Get-AegisString 'cleaning.browser_should_process'))) { continue }

        $processes = @(Get-Process -Name $processName -ErrorAction SilentlyContinue)
        foreach ($browserProcess in $processes) { try { [void]$browserProcess.CloseMainWindow() } catch {} }
        if ($processes.Count -gt 0) { Start-Sleep -Seconds 3 }
        foreach ($browserProcess in $processes) {
            try {
                if (-not $browserProcess.HasExited) { Stop-Process -Id $browserProcess.Id -Force -ErrorAction Stop }
            } catch {
                Write-Log -LogLevel ERROR -Message "BROWSER CLEAN: No se pudo cerrar ${processName}: $($_.Exception.Message)"
            }
        }

        foreach ($target in $browserGroup.Group) {
            foreach ($folder in @(Get-Item -Path $target.Path -ErrorAction SilentlyContinue)) {
                $cleanResult = Remove-FilesSafely -Path $folder.FullName
                $globalFreed += [long]$cleanResult.FreedBytes
            }
        }
    }

    $totalFreedMB = [math]::Round($globalFreed / 1MB, 2)
    Write-Host "`n-------------------------------------------------------" -ForegroundColor Cyan
    Write-Host (Get-AegisString 'cleaning.browser_summary_title') -ForegroundColor Cyan
    if ($totalFreedMB -gt 0) {
        Write-Host (Get-AegisString 'cleaning.browser_freed' $totalFreedMB) -ForegroundColor Green
        Write-Log -LogLevel ACTION -Message "BROWSER CLEAN: Limpieza masiva completada. Recuperados $totalFreedMB MB."
    } else {
        Write-Host (Get-AegisString 'cleaning.browser_nothing') -ForegroundColor White
    }
    Write-Host "-------------------------------------------------------" -ForegroundColor Cyan
    
    Read-Host (Get-AegisString 'common.press_enter_back')
}
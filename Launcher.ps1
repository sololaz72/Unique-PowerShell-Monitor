param([string]$Action = "Toggle")
$ScriptDir = $PSScriptRoot
$MonitorScript = Join-Path $ScriptDir "Monitor.ps1"

Add-Type -TypeDefinition '
using System;
using System.Text;
using System.Runtime.InteropServices;
public class WinControl {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc enumProc, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    public static IntPtr FindMonitorWindow() {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam) {
            if (IsWindowVisible(hWnd)) {
                StringBuilder sb = new StringBuilder(256);
                GetWindowText(hWnd, sb, sb.Capacity);
                if (sb.ToString().Contains("] Monitor")) { found = hWnd; return false; }
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }
}
'

$hwnd = [WinControl]::FindMonitorWindow()

switch ($Action) {
    "Settings" {
        $npp = "${env:ProgramFiles}\Notepad++\notepad++.exe"
        if (Test-Path $npp) { Start-Process $npp -ArgumentList "`"$MonitorScript`"" }
        else { Start-Process "notepad.exe" -ArgumentList "`"$MonitorScript`"" }
    }
    "Close" { if ($hwnd -ne [IntPtr]::Zero) { [WinControl]::PostMessage($hwnd, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null } }
    "Minimize" { (New-Object -ComObject Shell.Application).MinimizeAll() }
    "Restore" {
        if ($hwnd -ne [IntPtr]::Zero) { [WinControl]::PostMessage($hwnd, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null; Start-Sleep -Milliseconds 300 }
        Start-Process "conhost.exe" -ArgumentList "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File `"$MonitorScript`" -RestoreLatest"
    }
    "Maximize" {
        if ($hwnd -ne [IntPtr]::Zero) { [WinControl]::ShowWindow($hwnd, 3) | Out-Null; [WinControl]::SetForegroundWindow($hwnd) | Out-Null }
        else { Start-Process "conhost.exe" -ArgumentList "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File `"$MonitorScript`"" }
    }
    default {
        if ($hwnd -ne [IntPtr]::Zero) {
            if (-not [WinControl]::IsIconic($hwnd)) { [WinControl]::ShowWindow($hwnd, 6) | Out-Null }
            else { [WinControl]::ShowWindow($hwnd, 3) | Out-Null; [WinControl]::SetForegroundWindow($hwnd) | Out-Null }
        } else {
            Start-Process "conhost.exe" -ArgumentList "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File `"$MonitorScript`""
        }
    }
}
param([switch]$RestoreLatest)

$ScriptDir = $PSScriptRoot
$IconPath = Join-Path $ScriptDir "ico\monitor_orange.ico"
$LauncherPath = Join-Path $ScriptDir "Launcher.ps1"
$SessionsRoot = Join-Path $ScriptDir "Sessions"
$LatestPointer = Join-Path $SessionsRoot "latest_session.json"
$ConfigFile = Join-Path $ScriptDir "config.json"

if (-not (Test-Path $SessionsRoot)) { New-Item -ItemType Directory -Path $SessionsRoot -Force | Out-Null }

# Hordozható megjelenítési beállítások betöltése (27"-os kijelzőhöz optimalizálható)
$script:FontSize = 13.0
$script:FontBold = $true
if (Test-Path $ConfigFile) {
    try {
        $cfg = Get-Content $ConfigFile -Raw | ConvertFrom-Json
        if ($cfg.FontSize) { $script:FontSize = [float]$cfg.FontSize }
        if ($null -ne $cfg.FontBold) { $script:FontBold = [bool]$cfg.FontBold }
    } catch {}
}

function Save-MonitorConfig {
    $cfgObj = [PSCustomObject]@{ FontSize = $script:FontSize; FontBold = $script:FontBold }
    [System.IO.File]::WriteAllText($ConfigFile, ($cfgObj | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($true)))
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationFramework

Add-Type -TypeDefinition '
using System;
using System.Runtime.InteropServices;
public class TaskbarHelper {
    [DllImport("shell32.dll", SetLastError = true)]
    public static extern void SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string AppID);
}
'
[TaskbarHelper]::SetCurrentProcessExplicitAppUserModelID("Unique.PowerShell.Monitor")
$caretWinApi = Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern bool HideCaret(IntPtr hWnd);' -Name "WinCaret" -Namespace "MonitorUI" -PassThru

try {
    $jumpList = New-Object System.Windows.Shell.JumpList
    $jumpList.ShowFrequentCategory = $false
    $jumpList.ShowRecentCategory = $false
    $tasks = @(
        @{ Title = "Maximalizálás";            Arg = "-Action Maximize"; Desc = "Monitor ablak maximalizálása" },
        @{ Title = "Asztal kép";               Arg = "-Action Minimize"; Desc = "Minden ablak minimalizálása (tiszta asztal)" },
        @{ Title = "Munkamenet visszatöltése"; Arg = "-Action Restore";  Desc = "Legutóbbi mentett munkamenet visszatöltése" },
        @{ Title = "Settings";                 Arg = "-Action Settings"; Desc = "Beállítások megnyitása" },
        @{ Title = "Bezár";                    Arg = "-Action Close";    Desc = "Monitor bezárása és mentése" }
    )
    foreach ($t in $tasks) {
        $jt = New-Object System.Windows.Shell.JumpTask
        $jt.Title = $t.Title; $jt.Description = $t.Desc
        $jt.ApplicationPath = "$env:SystemRoot\System32\conhost.exe"
        $jt.Arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$LauncherPath`" $($t.Arg)"
        $jt.WorkingDirectory = $ScriptDir; $jt.IconResourcePath = $IconPath; $jt.IconResourceIndex = 0
        $jumpList.JumpItems.Add($jt)
    }
    $jumpList.Apply()
} catch {}

$form = New-Object System.Windows.Forms.Form
$form.Text = "$(if ($global:CrtLang -eq "EN") { "[ACTIVE / WATCHING]" } else { "[AKTÍV / FIGYELÉS ALATT]" }) Monitor"
$form.WindowState = [System.Windows.Forms.FormWindowState]::Maximized
$form.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
$form.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
if (Test-Path $IconPath) { $form.Icon = New-Object System.Drawing.Icon($IconPath) }

$statusBanner = New-Object System.Windows.Forms.Label
$statusBanner.Dock = [System.Windows.Forms.DockStyle]::Top
$statusBanner.Height = 32
$statusBanner.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
$statusBanner.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
$statusBanner.Font = New-Object System.Drawing.Font("Consolas", 10.5, [System.Drawing.FontStyle]::Bold)
$statusBanner.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter

$cmdBarPanel = New-Object System.Windows.Forms.Panel; $cmdBarPanel.Dock = [System.Windows.Forms.DockStyle]::Top; $cmdBarPanel.Height = 38; $cmdBarPanel.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#161B22"); $cmdBarSep = New-Object System.Windows.Forms.Panel; $cmdBarSep.Dock = [System.Windows.Forms.DockStyle]::Bottom; $cmdBarSep.Height = 1; $cmdBarSep.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#30363D"); $cmdBarPanel.Controls.Add($cmdBarSep); $tabBarPanel = New-Object System.Windows.Forms.Panel
$tabBarPanel.Dock = [System.Windows.Forms.DockStyle]::Top
$tabBarPanel.Height = 40
$tabBarPanel.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#161B22")

$tabsFlow = New-Object System.Windows.Forms.FlowLayoutPanel
$tabsFlow.Dock = [System.Windows.Forms.DockStyle]::Fill; $tabsFlow.AutoScroll = $true
$tabsFlow.AutoSize = $true; $tabsFlow.WrapContents = $false
$tabsFlow.Padding = New-Object System.Windows.Forms.Padding(16, 6, 0, 6)

function New-ActionButton([string]$Text) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = " " + $Text.Trim() + " "; $b.AutoSize = $true; $b.AutoSizeMode = "GrowAndShrink"; $b.Padding = New-Object System.Windows.Forms.Padding(1, 0, 1, 0)
    $b.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $b.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $b.FlatAppearance.BorderSize = 1
    $b.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#21262D")
    $b.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $b.Font = New-Object System.Drawing.Font("Consolas", 8.0, [System.Drawing.FontStyle]::Bold)
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    $b.TabStop = $false; $b.Margin = New-Object System.Windows.Forms.Padding(2, 0, 0, 0); $b.Add_Click({ if ($script:CurrentSession -and $script:CurrentSession.Box -and $script:CurrentSession.Box.Visible) { $script:CurrentSession.Box.Focus() | Out-Null } })
    return $b
}

$btnNewTab = New-ActionButton "+"; $btnNewTab.Text = "+"; $btnNewTab.AutoSize = $false; $btnNewTab.Size = New-Object System.Drawing.Size(32, 30); $btnNewTab.TextAlign = "MiddleCenter"; $btnNewTab.Padding = New-Object System.Windows.Forms.Padding(0); $btnNewTab.Font = New-Object System.Drawing.Font("Consolas", 10.5, [System.Drawing.FontStyle]::Bold)
$tabsFlow.Controls.Add($btnNewTab)

$rightBtnPanel = New-Object System.Windows.Forms.FlowLayoutPanel
$rightBtnPanel.Dock = [System.Windows.Forms.DockStyle]::Fill; $rightBtnPanel.AutoSize = $false
$rightBtnPanel.AutoSize = $true; $rightBtnPanel.WrapContents = $false
$rightBtnPanel.Padding = New-Object System.Windows.Forms.Padding(16, 5, 16, 5)

$btnFontMinus = New-ActionButton " A- "
$btnFontInfo  = New-ActionButton " $($script:FontSize)pt "
$btnFontPlus  = New-ActionButton " A+ "
$btnFontBold  = New-ActionButton $(if ($script:FontBold) { " Bold " } else { " Norm " })
$btnClip = New-ActionButton " CLIP "; $btnClip.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR CLIPBOARD CRT ELINDULT" -HexColor "#D98A00"; Show-CrtClipboard -OwnerSession $script:CurrentSession } }); $btnBm = New-ActionButton " BM "; $btnBm.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR BOOKMARKS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtBookmarks -OwnerSession $script:CurrentSession } }); $btnNet = New-ActionButton " NET "; $btnNet.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR NET CRT ELINDULT" -HexColor "#D98A00"; Show-CrtNetMonitor -OwnerSession $script:CurrentSession } }); $btnSnip = New-ActionButton " SNIP "; $btnSnip.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR SNIPPETS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSnippets -OwnerSession $script:CurrentSession } }); $btnLogs = New-ActionButton " LOGS "; $btnLogs.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR LOGS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtLogs -OwnerSession $script:CurrentSession } }); $btnSched = New-ActionButton " SCHED "; $btnSched.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $script:CurrentSession } }); $btnJobs = New-ActionButton " JOBS "; $btnJobs.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $script:CurrentSession } }); $btnWatch = New-ActionButton " WATCH "; $btnWatch.Add_Click({ if ($script:CurrentSession) { $wInit = if (-not $global:CrtWatchDir) { $script:CurrentSession.CurrentDir } else { "" }; $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR WATCHER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWatcher -InitDir $wInit -OwnerSession $script:CurrentSession } }); $btnWin = New-ActionButton " WIN "; $btnWin.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR WINDOWS GUI CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWindowsGui -OwnerSession $script:CurrentSession } }); $btnMail = New-ActionButton " MAIL "; $btnMail.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $script:CurrentSession } }); $btnPass = New-ActionButton " PASS "; $btnPass.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $script:CurrentSession } }); $btnReport = New-ActionButton " REPORT "; $btnReport.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $script:CurrentSession } }); $btnRegex = New-ActionButton " REGEX "; $btnRegex.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $script:CurrentSession } }); $btnDiff = New-ActionButton " DIFF "; $btnDiff.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $script:CurrentSession } }); $btnData = New-ActionButton " DATA "; $btnData.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $script:CurrentSession } }); $btnHash = New-ActionButton " HASH "; $btnHash.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $script:CurrentSession } }); $btnCalc = New-ActionButton " CALC "; $btnCalc.Add_Click({ if ($script:CurrentSession) { if (-not (Get-SessionCalcForm -TargetSess $script:CurrentSession)) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsS = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsS] MONITOR SCIENTIFIC CALC ELINDULT" -HexColor "#D98A00" }; Show-CrtEngineerCalc -OwnerSession $script:CurrentSession } }); $btnMc = New-ActionButton " MC "; $btnMc.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsS = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsS] MONITOR COMMANDER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtCommander -StartDir $script:CurrentSession.CurrentDir -OwnerSession $script:CurrentSession } }); $btnProc = New-ActionButton " PROC "; $btnProc.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsS = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsS] MONITOR PROCESS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtProcessManager -OwnerSession $script:CurrentSession } }); $btnAlias = New-ActionButton " ALIAS "; $btnAlias.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $script:CurrentSession } }); $btnEnv = New-ActionButton " ENV "; $btnEnv.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $script:CurrentSession } }); $btnSys = New-ActionButton " SYS "; $btnSys.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsS = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsS] MONITOR SYSTEM CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSystemMonitor -OwnerSession $script:CurrentSession } }); $btnHelp = New-ActionButton " HELP "; $btnHelp.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsS = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsS] MONITOR HELP CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHelp -OwnerSession $script:CurrentSession } }); $btnScrollNav = New-ActionButton " SCROLL "
$global:CrtLangFile = Join-Path $ScriptDir "lang.json"
$global:CrtLang = "EN"
if (Test-Path $global:CrtLangFile) { try { $jl = (Get-Content $global:CrtLangFile -Raw | ConvertFrom-Json).Lang; if ($jl -in @("EN","HU")) { $global:CrtLang = $jl } } catch {} }
function Save-CrtLang { try { @{ Lang = $global:CrtLang } | ConvertTo-Json | Set-Content -Path $global:CrtLangFile -Encoding UTF8 } catch {} }
$global:CrtDict = @{
    "RestoreLast"   = @{ EN = "Restore..."; HU = "Vissza..." }
    "BrowseSaved"   = @{ EN = "Sessions..."; HU = "Mentések..." }
    "SearchLbl"     = @{ EN = "SEARCH:"; HU = (T "SearchLbl") }
    "EscExit"       = @{ EN = "[Esc - EXIT]"; HU = "[Esc - KILÉPÉS]" }
    "EscCancel"     = @{ EN = "[Esc - CANCEL]"; HU = "[Esc - MÉGSE]" }
    "BtnSave"       = @{ EN = "--[ Save ]--"; HU = "--[ Mentés ]--" }
    "BtnCancel"     = @{ EN = "--[ Cancel ]--"; HU = "--[ Mégse ]--" }
    "BtnClose"      = @{ EN = "--[ Close ]--"; HU = "--[ Bezár ]--" }
    "SafeExitTitle" = @{ EN = "[SAFE EXIT — MONITOR]"; HU = "[BIZTONSÁGOS KILÉPÉS — MONITOR]" }
    "SafeExitAsk"   = @{ EN = "Are you sure you want to close Monitor"; HU = "Biztosan bezárod a Monitort" }
    "OpenCrtWins"   = @{ EN = "Open CRT windows"; HU = "Nyitott CRT ablakok" }
    "ExitAborted"   = @{ EN = " [INFO] Exit aborted."; HU = " [INFO] Kilépés megszakítva." }
    "TabCloseTitle" = @{ EN = "[WARNING — CLOSE TAB"; HU = "[FIGYELMEZTETÉS — FÜL BEZÁRÁSA" }
    "TabCloseBody"  = @{ EN = "CRT windows are open on this tab.`r`nClose tab along with its CRT windows?"; HU = "db CRT ablak van nyitva ezen a fülön.`r`nBezárod a fület a hozzá tartozó CRT ablakokkal együtt?" }
    "StatusReady"   = @{ EN = "READY"; HU = "KÉSZ" }
    "StatusWatch"   = @{ EN = "ACTIVE / WATCHING"; HU = "AKTÍV / FIGYELÉS ALATT" }
}
function T([string]$Key) { if ($global:CrtDict.ContainsKey($Key)) { return $global:CrtDict[$Key][$global:CrtLang] }; return $Key }
$btnRestoreLast = New-ActionButton $(if ($global:CrtLang -eq "EN") { "Restore..." } else { "Vissza..." }); $btnRestoreLast.Margin = New-Object System.Windows.Forms.Padding(6, 0, 0, 0)
$btnBrowseSessions = New-ActionButton $(if ($global:CrtLang -eq "EN") { "Sessions..." } else { "Mentések..." }); $btnLang = New-ActionButton " $global:CrtLang "; $btnLang.Text = " $global:CrtLang "; $btnLang.Margin = New-Object System.Windows.Forms.Padding(6, 0, 0, 0); $script:ApplyUiLanguage = { $btnLang.Text = " $global:CrtLang "; $btnRestoreLast.Text = if ($global:CrtLang -eq "EN") { " Restore... " } else { " Vissza... " }; $btnBrowseSessions.Text = if ($global:CrtLang -eq "EN") { " Sessions... " } else { " Mentések... " }; $form.Text = if ($global:CrtLang -eq "EN") { "[ACTIVE / WATCHING] Monitor" } else { "[AKTÍV / FIGYELÉS ALATT] Monitor" }; Update-StatusBanner }; $btnLang.Add_Click({ $global:CrtLang = if ($global:CrtLang -eq "EN") { "HU" } else { "EN" }; Save-CrtLang; & $script:ApplyUiLanguage; if ($script:LayoutCmdBar) { & $script:LayoutCmdBar } })

foreach ($gb in @($btnScrollNav, $btnSys, $btnLogs, $btnCalc, $btnFontMinus, $btnRestoreLast)) { $gb.Margin = New-Object System.Windows.Forms.Padding(6, 0, 0, 0) }; $rightBtnPanel.AutoSize = $true; $rightBtnPanel.AutoSizeMode = "GrowAndShrink"; $rightBtnPanel.Controls.AddRange(@($btnMail, $btnPass, $btnReport, $btnRegex, $btnDiff, $btnData, $btnHash, $btnMc, $btnWin, $btnScrollNav, $btnClip, $btnBm, $btnSnip, $btnSched, $btnJobs, $btnWatch, $btnAlias, $btnEnv, $btnSys, $btnProc, $btnNET, $btnLogs, $btnHelp, $btnCalc, $btnFontMinus, $btnFontInfo, $btnFontPlus, $btnRestoreLast, $btnBrowseSessions, $btnLang))
$tabBarPanel.Controls.Add($tabsFlow)
$cmdBarPanel.Controls.Add($rightBtnPanel)

$workspaceHost = New-Object System.Windows.Forms.Panel
$workspaceHost.Dock = [System.Windows.Forms.DockStyle]::Fill
$workspaceHost.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
$workspaceHost.Padding = New-Object System.Windows.Forms.Padding(22, 16, 22, 42)

$form.Controls.Add($workspaceHost)
$form.Controls.Add($tabBarPanel); $form.Controls.Add($cmdBarPanel)
$form.Controls.Add($statusBanner)
$script:LayoutCmdBar = {
    try {
        $availW = $cmdBarPanel.ClientSize.Width - 32
        if ($availW -lt 500) { return }
        $groups = @(
            @($btnFontMinus, $btnFontInfo, $btnFontPlus, $btnFontBold),
            @($btnClip, $btnBm, $btnMc, $btnWatch, $btnLogs, $btnSnip),
            @($btnSched, $btnJobs, $btnAlias, $btnEnv),
            @($btnWin, $btnProc, $btnNet, $btnSys),
            @($btnHelp, $btnScrollNav), @($btnHash, $btnPass), @($btnData, $btnDiff, $btnRegex, $btnReport, $btnMail), @($btnCalc),
            @($btnRestoreLast, $btnBrowseSessions), @($btnLang)
        )
        $ordered = New-Object System.Collections.ArrayList
        $gapAfter = @{}
        $totalGaps = 0
        for ($g = 0; $g -lt $groups.Count; $g++) {
            $grp = @($groups[$g] | Where-Object { $_ -ne $null -and $rightBtnPanel.Controls.Contains($_) })
            for ($i = 0; $i -lt $grp.Count; $i++) {
                $idx = $ordered.Add($grp[$i])
                $isLastOverall = ($g -eq ($groups.Count - 1) -and $i -eq ($grp.Count - 1))
                $gp = if ($isLastOverall) { 0 } elseif ($i -eq ($grp.Count - 1)) { 14 } else { 3 }
                $gapAfter[$idx] = $gp
                $totalGaps += $gp
            }
        }
        $cnt = $ordered.Count
        if ($cnt -lt 2) { return }
        $rightBtnPanel.SuspendLayout()
        $rightBtnPanel.Controls.Clear()
        $compactBtns = @($btnFontMinus, $btnFontInfo, $btnFontPlus, $btnFontBold, $btnLang) | Where-Object { $ordered.Contains($_) }; $sessBtns = @($btnRestoreLast, $btnBrowseSessions) | Where-Object { $ordered.Contains($_) }; $compW = 48; $sessW = 98; $fixedTotal = ($compactBtns.Count * $compW) + ($sessBtns.Count * $sessW); $stdCnt = $cnt - $compactBtns.Count - $sessBtns.Count; $btnW = [Math]::Max(42, [Math]::Floor(($availW - $totalGaps - $fixedTotal) / $stdCnt))
        $remW = ($availW - $totalGaps - $fixedTotal) - ($btnW * $stdCnt); $stdIdx = 0
        for ($i = 0; $i -lt $cnt; $i++) {
            $b = $ordered[$i]
            if (-not $b.Tag -or [string]$b.Tag -notmatch 'CRTFLAG') {
                $b.Tag = "CRTFLAG_OFF"
                $b.Add_MouseEnter({ $this.Tag = "CRTFLAG_ON"; $this.Invalidate() })
                $b.Add_MouseLeave({ $this.Tag = "CRTFLAG_OFF"; $this.Invalidate() })
                $b.Add_Paint({
                    param($s, $e)
                    if ([string]$s.Tag -eq "CRTFLAG_ON") {
                        $br = New-Object System.Drawing.SolidBrush($s.ForeColor)
                        $w = $s.ClientSize.Width
                        $pts = [System.Drawing.Point[]]@(
                            (New-Object System.Drawing.Point(($w - 12), 1)),
                            (New-Object System.Drawing.Point(($w - 1), 1)),
                            (New-Object System.Drawing.Point(($w - 1), 12))
                        )
                        $e.Graphics.FillPolygon($br, $pts)
                        $br.Dispose()
                    }
                })
            }
            $b.AutoSize = $false
            $wThis = if ($compactBtns -contains $b) { $compW } elseif ($sessBtns -contains $b) { $sessW } else { $w = $btnW + $(if ($stdIdx -lt $remW) { 1 } else { 0 }); $stdIdx++; $w }
            $b.Size = New-Object System.Drawing.Size($wThis, 26)
            $b.Text = $b.Text.Trim(); $b.Padding = New-Object System.Windows.Forms.Padding(0); $b.TextAlign = "MiddleCenter"
            $b.Margin = New-Object System.Windows.Forms.Padding(0, 0, $gapAfter[$i], 0)
            $rightBtnPanel.Controls.Add($b)
        }
        $rightBtnPanel.ResumeLayout()
    } catch {}
}
$cmdBarPanel.Add_Resize($script:LayoutCmdBar)
$form.Add_Shown($script:LayoutCmdBar)
function Get-ShortDirTitle([string]$PathStr) {
    $trimmed = $PathStr.TrimEnd("\")
    $leaf = Split-Path $trimmed -Leaf
    if ([string]::IsNullOrEmpty($leaf)) { return "...\$trimmed" }
    return "...\$leaf"
}
function Get-ShortDirTitle([string]$PathStr) {
    $trimmed = $PathStr.TrimEnd("\")
    $leaf = Split-Path $trimmed -Leaf
    if ([string]::IsNullOrEmpty($leaf)) { return "...\$trimmed" }
    return "...\$leaf"
}
$tabPopupMenu = New-Object System.Windows.Forms.Panel
$tabPopupMenu.Visible = $false; $tabPopupMenu.AutoSize = $true
$tabPopupMenu.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
$tabPopupMenu.Padding = New-Object System.Windows.Forms.Padding(1)
$tabPopupInner = New-Object System.Windows.Forms.FlowLayoutPanel
$tabPopupInner.FlowDirection = "TopDown"; $tabPopupInner.AutoSize = $true; $tabPopupInner.WrapContents = $false
$tabPopupInner.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#161B22")
$tabPopupInner.Padding = New-Object System.Windows.Forms.Padding(4)
$btnPopRename = New-ActionButton " Fül átnevezése... "; $btnPopRename.Width = 190; $btnPopRename.TextAlign = "MiddleLeft"
$btnPopClose  = New-ActionButton " Fül bezárása      "; $btnPopClose.Width = 190; $btnPopClose.TextAlign = "MiddleLeft"
$tabPopupInner.Controls.AddRange(@($btnPopRename, $btnPopClose))
$tabPopupMenu.Controls.Add($tabPopupInner)
$form.Controls.Add($tabPopupMenu)
$tabPopupMenu.BringToFront()
$btnPopRename.Add_Click({ $tabPopupMenu.Visible = $false; Rename-MonitorSession $tabPopupMenu.Tag })
$btnPopClose.Add_Click({ $tabPopupMenu.Visible = $false; Close-MonitorSession $tabPopupMenu.Tag })
$script:Sessions = New-Object System.Collections.ArrayList
$script:CurrentSession = $null
$script:TabCounter = 0

function Get-CurrentTerminalFont {
    $style = if ($script:FontBold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
    return (New-Object System.Drawing.Font("Consolas", $script:FontSize, $style))
}

function Apply-FontToAllSessions {
    $font = Get-CurrentTerminalFont
    $curW = [int]([Math]::Round($script:FontSize * 0.78))
    $curH = [int]([Math]::Round($script:FontSize * 1.55))
    $btnFontInfo.Text = " $($script:FontSize)pt "
    $btnFontBold.Text = if ($script:FontBold) { " Bold " } else { " Norm " }
    foreach ($s in $script:Sessions) {
        $s.Box.Font = $font
        $s.Cursor.Size = New-Object System.Drawing.Size($curW, $curH)
        $savedSel = $s.Box.SelectionStart
        $pos = 0
        foreach ($ln in $s.Box.Lines) {
            if ($ln -match '^={20,}$') {
                $s.Box.Select($pos, $ln.Length)
                $s.Box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#484F58")
            }
            $pos += $ln.Length + 1
        }
        $s.Box.Select($savedSel, 0)
        $s.Box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#FFFFFF")
    }
    Save-MonitorConfig
    if ($script:CurrentSession) { $script:CurrentSession.Box.Focus() }
}

$btnFontMinus.Add_Click({ if ($script:FontSize -gt 9) { $script:FontSize -= 1; Apply-FontToAllSessions } })
$btnFontPlus.Add_Click({ if ($script:FontSize -lt 26) { $script:FontSize += 1; Apply-FontToAllSessions } })
$btnFontBold.Add_Click({ $script:FontBold = -not $script:FontBold; Apply-FontToAllSessions })

function Update-StatusBanner {
    $ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $telStr = Get-TelemetrySummary
    $statusBanner.Text = "********   [$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))]   $(if ($global:CrtLang -eq "EN") { "STATUS: ACTIVE" } else { "ÁLLAPOT: AKTÍV" })   |   $telStr$wInfo   ********"
    Sync-WinClipboard; Invoke-InboxCheck
}

function Write-SessionLog {
    param($Session, [string]$Text, [string]$HexColor = "#D98A00")
    $box = $Session.Box
    $linesToWrite = $Text -split "`r?`n"
    foreach ($singleLine in $linesToWrite) {
        $box.SelectionStart = $box.TextLength
        $box.SelectionLength = 0
        if ($singleLine -match '^[=\-]{10,}$' -or $singleLine -match '^\s*\[(WATCH|INBOX|MONITOR|SCROLL|MENTÉS)') {
            $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml($HexColor)
            $box.AppendText($singleLine + [Environment]::NewLine)
            continue
        }
        if ($singleLine -match '\b(HIBA|ERROR|Exception|Failed|nem található|sikertelen)\b') {
            $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#FF6B6B")
            $box.AppendText($singleLine + [Environment]::NewLine)
            continue
        }
        if ($singleLine -match '(\[OK\]|\[SIKER\]|\bOK\s*\||\bMENTVE\b|\bELINDULT\b)') {
            $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#52A866")
            $box.AppendText($singleLine + [Environment]::NewLine)
            continue
        }
        $baseColor = [System.Drawing.ColorTranslator]::FromHtml($HexColor)
        $varColor  = [System.Drawing.ColorTranslator]::FromHtml("#FDE68A")
        $strColor  = [System.Drawing.ColorTranslator]::FromHtml("#7DD3FC")
        $tokens = [regex]::Split($singleLine, '(\$[a-zA-Z0-9_:]+|"[^"]*"|\x27[^\x27]*\x27)')
        foreach ($tok in $tokens) {
            if ([string]::IsNullOrEmpty($tok)) { continue }
            $box.SelectionStart = $box.TextLength
            if ($tok.StartsWith('$')) { $box.SelectionColor = $varColor }
            elseif (($tok.StartsWith('"') -and $tok.EndsWith('"')) -or ($tok.StartsWith("'") -and $tok.EndsWith("'"))) { $box.SelectionColor = $strColor }
            else { $box.SelectionColor = $baseColor }
            $box.AppendText($tok)
        }
        $box.SelectionStart = $box.TextLength
        $box.SelectionColor = $baseColor
        $box.AppendText([Environment]::NewLine)
    }
}

function Write-SessionPrompt {
    param($Session)
    Update-StatusBanner
    $labelPart = if ($Session.CustomTitle) { $Session.CustomTitle } else { Get-ShortDirTitle $Session.CurrentDir }
    $wPrefix = if ($Session.Watcher) { "[W] " } else { "" }; $Session.TabButton.Text = "  $wPrefix$labelPart  "
    $box = $Session.Box
    if ($box.TextLength -gt 0 -and -not $box.Text.TrimEnd().EndsWith("================================================================================")) {
        Write-SessionLog -Session $Session -Text "================================================================================" -HexColor "#484F58"
    }
    $box.SelectionStart = $box.TextLength; $box.SelectionLength = 0
    $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $box.AppendText([Environment]::NewLine + ">_: ")
    $box.SelectionStart = $box.TextLength
    $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#FFFFFF")
    $Session.PromptStartIndex = $box.TextLength; $box.SelectionStart = $box.TextLength; $box.SelectionColor = [System.Drawing.Color]::White; $box.ScrollToCaret(); if ($box.Visible -and -not $box.Focused) { $box.Focus() | Out-Null }
    $box.SelectionStart = $box.TextLength
    $box.ScrollToCaret(); if ($box.Visible -and -not $box.Focused) { $box.Focus() | Out-Null }
    $box.SelectionStart = $box.TextLength; $box.ScrollToCaret(); if ($box.Visible -and -not $box.Focused) { $box.Focus() | Out-Null }
}

function Switch-ToSession {
    param($TargetSession)
    if ($script:ActiveScrollPopup) { $tmp = $script:ActiveScrollPopup; $script:ActiveScrollPopup = $null; $tmp.Close(); $tmp.Dispose() }
    $script:CurrentSession = $TargetSession; Sync-TabOwnedPopups -TargetSession $TargetSession
    Set-Location $TargetSession.CurrentDir
    foreach ($s in $script:Sessions) {
        if ($s.Id -eq $TargetSession.Id) {
            $s.Box.Visible = $true
            $s.TabButton.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#21262D")
            $s.TabButton.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
            $s.TabButton.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
        } else {
            $s.Box.Visible = $false
            $s.TabButton.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#161B22")
            $s.TabButton.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
            $s.TabButton.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#30363D")
        }
    }
    $TargetSession.Box.Focus()
    $TargetSession.Box.SelectionStart = $TargetSession.Box.TextLength
}

function Get-TabCompletions([string]$PartialToken, [string]$BaseDir) {
    $clean = $PartialToken.Trim('"', "'")
    $searchPattern = if ([string]::IsNullOrEmpty($clean)) { Join-Path $BaseDir "*" } elseif ([System.IO.Path]::IsPathRooted($clean)) { "$clean*" } else { Join-Path $BaseDir "$clean*" }
    $parentPart = if ($clean -match '[\\/]') { $clean.Substring(0, $clean.LastIndexOfAny(@('\', '/')) + 1) } else { "" }
    $found = @(Get-ChildItem -Path $searchPattern -ErrorAction SilentlyContinue | Sort-Object @{Expression={$_.PSIsContainer};Descending=$true}, Name)
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($item in $found) {
        $rel = $parentPart + $item.Name
        if ($item.PSIsContainer -and -not $rel.EndsWith("\")) { $rel += "\" }
        if ($rel -match '\s') { $rel = "`"$rel`"" }
        $list.Add($rel)
    }
    return ,$list
}
$script:CpuCounter = $null
try {
    $script:CpuCounter = New-Object System.Diagnostics.PerformanceCounter("Processor", "% Processor Time", "_Total")
    $null = $script:CpuCounter.NextValue()
} catch {}

$script:TotalRamBytes = 0
try {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
    if ($cs) { $script:TotalRamBytes = [double]$cs.TotalPhysicalMemory }
} catch {}

$script:MemCounter = $null
try {
    $script:MemCounter = New-Object System.Diagnostics.PerformanceCounter("Memory", "Available Bytes")
} catch {}

function Get-TelemetrySummary {
    $cpuStr = "--%"
    try {
        if ($script:CpuCounter) {
            $val = [int][Math]::Round($script:CpuCounter.NextValue())
            $cpuStr = "$val%"
        }
    } catch {}

    $ramStr = "-- GB"
    try {
        if ($script:TotalRamBytes -gt 0 -and $script:MemCounter) {
            $avail = [double]$script:MemCounter.NextValue()
            $used = $script:TotalRamBytes - $avail
            $totGB = [Math]::Round($script:TotalRamBytes / 1GB, 1)
            $usedGB = [Math]::Round($used / 1GB, 1)
            $pct = [int][Math]::Round(($used / $script:TotalRamBytes) * 100)
            $ramStr = "$usedGB/$totGB GB ($pct%)"
        }
    } catch {}

    return "CPU: $cpuStr | RAM: $ramStr"
}

function Sync-TabOwnedPopups {
    param($TargetSession)
    if (-not $script:OpenEditors) { return }
    foreach ($pop in @($script:OpenEditors)) {
        if ($pop -and -not $pop.IsDisposed) {
            $own = if ($pop.Tag -and $pop.Tag.OwnerSess) { $pop.Tag.OwnerSess } else { $null }
            if ($own -and $TargetSession -and ($own.Id -eq $TargetSession.Id)) {
                if (-not $pop.Visible) { $pop.Show($form) }; $pop.BringToFront(); $pop.Activate()
            } elseif ($own) {
                if ($pop.Visible) { $pop.Hide() }
            }
        }
    }
}

function Show-MiniMonitoris {
    param($OwnerSession = $null)
    $amber  = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $gray   = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $gridC  = [System.Drawing.ColorTranslator]::FromHtml("#21262D")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")

    $tForm = New-Object System.Windows.Forms.Form
    $tForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $tForm.Size = New-Object System.Drawing.Size(540, 620)
    $tForm.StartPosition = "CenterScreen"
    $tForm.BackColor = $bgDark
    $tForm.KeyPreview = $true
    $tForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($tForm, $true, $null)
    $tForm.Add_HandleCreated({  })

    $lblEsc = New-Object System.Windows.Forms.Label
    $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18)
    $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $lblEsc.Add_Click({ $tForm.Close() }.GetNewClosure())
    $tForm.Controls.Add($lblEsc)

    $lblHead = New-Object System.Windows.Forms.Label
    $lblHead.Text = "[miniMONITORIS // AMBER CRT]"
    $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(504, 22)
    $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    $dragT = { param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { try { if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; [Win32Drag]::ReleaseCapture() | Out-Null; [Win32Drag]::SendMessage($tForm.Handle, 0xA1, 0x2, 0) | Out-Null } catch {} } }.GetNewClosure()
    Enable-CrtWindowDrag -TargetForm $tForm -Handles @($lblHead, $tForm)
    $tForm.Controls.Add($lblHead)

    $shapes = @(
        @(@(0,1),@(1,1),@(2,1),@(3,1)),
        @(@(1,0),@(2,0),@(1,1),@(2,1)),
        @(@(1,0),@(0,1),@(1,1),@(2,1)),
        @(@(1,0),@(2,0),@(0,1),@(1,1)),
        @(@(0,0),@(1,0),@(1,1),@(2,1)),
        @(@(0,0),@(0,1),@(1,1),@(2,1)),
        @(@(2,0),@(0,1),@(1,1),@(2,1))
    )

    $hiScore = 0
    try { if ($script:Config -and $script:Config.MiniMonitorisHighScore) { $hiScore = [int]$script:Config.MiniMonitorisHighScore } } catch {}

    $gs = @{
        Board = New-Object 'int[,]' 20, 10
        Cur = $null; CurX = 3; CurY = 0; NextIdx = (Get-Random -Minimum 0 -Maximum 7)
        Score = 0; Lines = 0; Level = 1; HighScore = $hiScore
        Paused = $false; GameOver = $false; Dimmed = $false; OwnerSess = $OwnerSession
    }

    $spawnPiece = {
        $idx = $gs.NextIdx
        $gs.NextIdx = Get-Random -Minimum 0 -Maximum 7
        $gs.Cur = @(); foreach ($pt in $shapes[$idx]) { $gs.Cur += ,(@([int]$pt[0], [int]$pt[1])) }
        $gs.CurX = 3; $gs.CurY = 0
    }.GetNewClosure()

    $canMove = {
        param($pts, [int]$dx, [int]$dy)
        foreach ($pt in $pts) {
            $nx = $pt[0] + $dx; $ny = $pt[1] + $dy
            if ($nx -lt 0 -or $nx -ge 10 -or $ny -ge 20) { return $false }
            if ($ny -ge 0 -and $gs.Board[$ny, $nx] -ne 0) { return $false }
        }
        return $true
    }.GetNewClosure()

    $lockAndClear = {
        foreach ($pt in $gs.Cur) {
            $nx = $pt[0] + $gs.CurX; $ny = $pt[1] + $gs.CurY
            if ($ny -ge 0 -and $ny -lt 20 -and $nx -ge 0 -and $nx -lt 10) { $gs.Board[$ny, $nx] = 1 }
        }
        $cleared = 0
        for ($r = 19; $r -ge 0; $r--) {
            $full = $true
            for ($c = 0; $c -lt 10; $c++) { if ($gs.Board[$r, $c] -eq 0) { $full = $false; break } }
            if ($full) {
                $cleared++
                for ($rr = $r; $rr -gt 0; $rr--) { for ($cc = 0; $cc -lt 10; $cc++) { $gs.Board[$rr, $cc] = $gs.Board[($rr - 1), $cc] } }
                for ($cc = 0; $cc -lt 10; $cc++) { $gs.Board[0, $cc] = 0 }
                $r++
            }
        }
        if ($cleared -gt 0) {
            $ptsMap = @(0, 100, 300, 500, 800)
            $gs.Score += ($ptsMap[$cleared] * $gs.Level)
            $gs.Lines += $cleared
            $gs.Level = [Math]::Floor($gs.Lines / 10) + 1
            if ($gs.Score -gt $gs.HighScore) {
                $gs.HighScore = $gs.Score
                try {
                    if ($script:Config) {
                        $script:Config | Add-Member -MemberType NoteProperty -Name "MiniMonitorisHighScore" -Value $gs.HighScore -Force
                        $script:Config | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $ScriptDir "config.json") -Encoding UTF8
                    }
                } catch {}
            }
        }
        & $spawnPiece
        if (-not (& $canMove $gs.Cur $gs.CurX $gs.CurY)) { $gs.GameOver = $true }
    }.GetNewClosure()

    & $spawnPiece

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 520
    $timer.Add_Tick({
        if ($gs.Paused -or $gs.GameOver -or $gs.Dimmed) { return }
        $timer.Interval = [Math]::Max(90, 520 - (($gs.Level - 1) * 42))
        if (& $canMove $gs.Cur $gs.CurX ($gs.CurY + 1)) { $gs.CurY++ } else { & $lockAndClear }
        $tForm.Invalidate()
    }.GetNewClosure())

    $tForm.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq "Escape") { $tForm.Close(); $e.Handled = $true; return }
        if ($e.KeyCode -eq "P") { if (-not $gs.GameOver) { $gs.Paused = -not $gs.Paused; $tForm.Invalidate() }; $e.Handled = $true; return }
        if ($e.KeyCode -eq "R") {
            $gs.Board = New-Object 'int[,]' 20, 10; $gs.Score = 0; $gs.Lines = 0; $gs.Level = 1; $gs.Paused = $false; $gs.GameOver = $false
            & $spawnPiece; $tForm.Invalidate(); $e.Handled = $true; return
        }
        if ($gs.Paused -or $gs.GameOver) { return }
        switch ($e.KeyCode) {
            { $_ -in @("Left","A") }  { if (& $canMove $gs.Cur ($gs.CurX - 1) $gs.CurY) { $gs.CurX-- } }
            { $_ -in @("Right","D") } { if (& $canMove $gs.Cur ($gs.CurX + 1) $gs.CurY) { $gs.CurX++ } }
            { $_ -in @("Down","S") }  { if (& $canMove $gs.Cur $gs.CurX ($gs.CurY + 1)) { $gs.CurY++; $gs.Score += 1 } else { & $lockAndClear } }
            { $_ -in @("Up","W","Space") } {
                $rot = @(); foreach ($pt in $gs.Cur) { $rot += ,(@((3 - $pt[1]), $pt[0])) }
                if (& $canMove $rot $gs.CurX $gs.CurY) { $gs.Cur = $rot }
                elseif (& $canMove $rot ($gs.CurX - 1) $gs.CurY) { $gs.Cur = $rot; $gs.CurX-- }
                elseif (& $canMove $rot ($gs.CurX + 1) $gs.CurY) { $gs.Cur = $rot; $gs.CurX++ }
            }
            "Return" {
                while (& $canMove $gs.Cur $gs.CurX ($gs.CurY + 1)) { $gs.CurY++; $gs.Score += 2 }
                & $lockAndClear
            }
        }
        $tForm.Invalidate(); $e.Handled = $true
    }.GetNewClosure())
    $tForm.Tag = $gs
    $tForm.Add_Deactivate({ $gs.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $tForm.Invalidate() }.GetNewClosure())
    $tForm.Add_Activated({ $gs.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $tForm.Invalidate() }.GetNewClosure())

    $tForm.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics
        $amb = if ($gs.Dimmed) { $gray } else { $amber }
        $penO = New-Object System.Drawing.Pen($amb, 4); $penI = New-Object System.Drawing.Pen($amb, 1); $penG = New-Object System.Drawing.Pen($gridC, 1)
        $bAmb = New-Object System.Drawing.SolidBrush($amb); $bBg = New-Object System.Drawing.SolidBrush($bgDark); $bSub = New-Object System.Drawing.SolidBrush($gray)
        $fnt = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
        $fntBlk = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold)

        $w = $sender.Width; $h = $sender.Height
        $g.DrawLine($penO, 0, 9, 15, 9); $g.DrawLine($penO, 142, 9, ($w - 112), 9); $g.DrawLine($penO, ($w - 16), 9, $w, 9)
        $g.DrawLine($penI, 7, 14, 15, 14); $g.DrawLine($penI, 142, 14, ($w - 112), 14); $g.DrawLine($penI, ($w - 16), 14, ($w - 8), 14)
        $g.DrawLine($penO, 2, 7, 2, ($h - 10)); $g.DrawLine($penO, ($w - 2), 7, ($w - 2), ($h - 10))
        $g.DrawLine($penI, 7, 14, 7, ($h - 17)); $g.DrawLine($penI, ($w - 8), 14, ($w - 8), ($h - 17))
        $g.DrawLine($penO, 0, ($h - 12), $w, ($h - 12)); $g.DrawLine($penI, 7, ($h - 17), ($w - 8), ($h - 17))
        $g.DrawLine($penI, 15, 48, ($w - 16), 48)

        $bx = 24; $by = 62; $cs = 26
        $g.DrawRectangle($penI, ($bx - 2), ($by - 2), (10 * $cs + 4), (20 * $cs + 4))
        for ($r = 0; $r -lt 20; $r++) {
            for ($c = 0; $c -lt 10; $c++) {
                $cx = $bx + $c * $cs; $cy = $by + $r * $cs
                $g.DrawRectangle($penG, $cx, $cy, $cs, $cs)
                if ($gs.Board[$r, $c] -ne 0) {
                    $g.FillRectangle($bAmb, ($cx + 2), ($cy + 2), ($cs - 4), ($cs - 4))
                    $g.DrawString("[]", $fntBlk, $bBg, ($cx + 2), ($cy + 4))
                }
            }
        }
        if ($gs.Cur -and -not $gs.GameOver) {
            foreach ($pt in $gs.Cur) {
                $nx = $pt[0] + $gs.CurX; $ny = $pt[1] + $gs.CurY
                if ($ny -ge 0 -and $ny -lt 20 -and $nx -ge 0 -and $nx -lt 10) {
                    $cx = $bx + $nx * $cs; $cy = $by + $ny * $cs
                    $g.FillRectangle($bAmb, ($cx + 2), ($cy + 2), ($cs - 4), ($cs - 4))
                    $g.DrawString("[]", $fntBlk, $bBg, ($cx + 2), ($cy + 4))
                }
            }
        }

        $sx = 310
        $g.DrawString("KÖVETKEZŐ ELEM:", $fnt, $bAmb, $sx, 62)
        $g.DrawRectangle($penI, $sx, 86, 112, 112)
        foreach ($pt in $shapes[$gs.NextIdx]) {
            $nx = $sx + 10 + ($pt[0] * 22); $ny = 96 + ($pt[1] * 22)
            $g.FillRectangle($bAmb, $nx, $ny, 20, 20)
            $g.DrawString("[]", $fnt, $bBg, $nx, ($ny + 2))
        }

        $g.DrawString("PONTSZÁM:", $fnt, $bSub, $sx, 220); $g.DrawString("$($gs.Score)", $fntBlk, $bAmb, $sx, 240)
        $g.DrawString("REKORD:", $fnt, $bSub, $sx, 275);   $g.DrawString("$($gs.HighScore)", $fntBlk, $bAmb, $sx, 295)
        $g.DrawString("TÖRLÖTT SOROK:", $fnt, $bSub, $sx, 330); $g.DrawString("$($gs.Lines)", $fntBlk, $bAmb, $sx, 350)
        $g.DrawString("SZINT:", $fnt, $bSub, $sx, 385);    $g.DrawString("$($gs.Level)", $fntBlk, $bAmb, $sx, 405)

        $g.DrawString("IRÁNYÍTÁS:", $fnt, $bAmb, $sx, 450)
        $g.DrawString("<- -> : Mozgatás", $fnt, $bSub, $sx, 472)
        $g.DrawString("Fel   : Forgatás", $fnt, $bSub, $sx, 492)
        $g.DrawString("Le    : Gyorsítás", $fnt, $bSub, $sx, 512)
        $g.DrawString("Enter : Leejtés", $fnt, $bSub, $sx, 532)
        $g.DrawString("P / R : Szünet / Új", $fnt, $bSub, $sx, 552)

        if ($gs.Paused -or $gs.GameOver) {
            $msg = if ($gs.GameOver) { "JÁTÉK VÉGE! [R = ÚJ]" } else { "[ SZÜNETELTETVE ]" }
            $g.FillRectangle($bBg, ($bx + 18), ($by + 225), 224, 46)
            $g.DrawRectangle($penO, ($bx + 18), ($by + 225), 224, 46)
            $g.DrawString($msg, $fnt, $bAmb, ($bx + 32), ($by + 240))
        }

        $penO.Dispose(); $penI.Dispose(); $penG.Dispose(); $bAmb.Dispose(); $bBg.Dispose(); $bSub.Dispose(); $fnt.Dispose(); $fntBlk.Dispose()
    }.GetNewClosure())

    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }
    $script:OpenEditors.Add($tForm)
    $tForm.Add_FormClosed({
        try {
            $timer.Stop(); $timer.Dispose()
            if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession -and $OwnerSession.CalcForm -eq $this) { $OwnerSession.CalcForm = $null }
            if ($OwnerSession) {
                $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
                Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"
                Write-SessionLog -Session $OwnerSession -Text " [$tsStop] miniMONITORIS CRT LEÁLLT [Pontszám: $($gs.Score) | Rekord: $($gs.HighScore)]" -HexColor "#D98A00"
                Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"
                Write-SessionPrompt -Session $OwnerSession
            }
        } catch {}
    }.GetNewClosure())

    $timer.Start()
    $tForm.Show($form)
}
function Enable-CrtWindowDrag {
    param([System.Windows.Forms.Form]$TargetForm, [System.Windows.Forms.Control[]]$Handles)
    $st = @{ Dragging = $false; StartCursor = [System.Drawing.Point]::Empty; StartLoc = [System.Drawing.Point]::Empty }
    foreach ($h in $Handles) {
        if (-not $h) { continue }
        $h.Add_MouseDown({ param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $st.Dragging = $true; $st.StartCursor = [System.Windows.Forms.Cursor]::Position; $st.StartLoc = $TargetForm.Location } }.GetNewClosure())
        $h.Add_MouseMove({ param($s, $e) if ($st.Dragging) { $cur = [System.Windows.Forms.Cursor]::Position; $TargetForm.Location = New-Object System.Drawing.Point(($st.StartLoc.X + ($cur.X - $st.StartCursor.X)), ($st.StartLoc.Y + ($cur.Y - $st.StartCursor.Y))) } }.GetNewClosure())
        $h.Add_MouseUp({ param($s, $e) $st.Dragging = $false }.GetNewClosure())
    }
}
function Show-CrtCommandPalette {
    param($OwnerSession)
    if (-not $OwnerSession) { return }
    $amber  = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $gray   = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")

    $allEntries = New-Object System.Collections.Generic.List[hashtable]
    $seenCmds = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)

    $addEntry = {
        param([string]$Tag, [string]$CmdText, [string]$Desc)
        $clean = $CmdText.Trim()
        if ([string]::IsNullOrWhiteSpace($clean)) { return }
        if ($seenCmds.Add($clean)) {
            $allEntries.Add(@{ Tag = $Tag; Cmd = $clean; Desc = $Desc })
        }
    }

    $allSess = @($OwnerSession) + @($script:Sessions)
    foreach ($sObj in $allSess) {
        if ($sObj -and $sObj.CmdHistory -and $sObj.CmdHistory.Count -gt 0) {
            for ($i = ($sObj.CmdHistory.Count - 1); $i -ge 0; $i--) {
                & $addEntry "[ELŐZMÉNY]" $sObj.CmdHistory[$i] "Munkamenet előzmény"
            }
        }
    }

    $logDir = (Join-Path $ScriptDir "Logs")
    if (Test-Path $logDir) {
        $recentLogs = Get-ChildItem -Path $logDir -Filter "*.log" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 4
        foreach ($lf in $recentLogs) {
            try {
                $lines = Get-Content $lf.FullName -Tail 250 -ErrorAction SilentlyContinue
                for ($j = ($lines.Count - 1); $j -ge 0; $j--) {
                    if ($lines[$j] -match '^>_:\s+(.+?)(?:\s+\[ENTER\s+\|.*)?$') {
                        & $addEntry "[NAPLÓ]" $Matches[1] $lf.Name
                    }
                }
            } catch {}
        }
    }

    $builtIns = @(
        @("mc", "Kétpaneles Monitor Commander CRT fájlkezelő"),
        @("proc", "Élő Monitor Process CRT folyamatkezelő (RAM/CPU)"),
        @("calc", "Mérnöki CRT Számológép (DEG/RAD, HEX/BIN, Memória)"),
        @("sys", "Valós idejű hardver- és rendszertelemetria"),
        @("edit README.md", "CRT szövegszerkesztő megnyitása"),
        @("view README.md", "Csak olvasható CRT fájlnézegető"),
        @("watch", "Automatikus könyvtárfigyelő mód"),
        @("inbox", "Bejövő fájlok könyvtárának megnyitása"),
        @("export", "Munkamenet naplójának exportálása"),
        @("cls", "Aktuális munkamenet képernyőjének törlése"),
        @("help", "Beépített parancsok és gyorsbillentyűk listája")
    )
    foreach ($bi in $builtIns) { & $addEntry "[PARANCS]" $bi[0] $bi[1] }

    $aliasPath = (Join-Path $ScriptDir "aliases.json")
    if (Test-Path $aliasPath) {
        try {
            $aObj = Get-Content $aliasPath -Raw | ConvertFrom-Json
            foreach ($prop in $aObj.PSObject.Properties) {
                & $addEntry "[ALIAS]" $prop.Name "-> $($prop.Value)"
            }
        } catch {}
    }

    $cForm = New-Object System.Windows.Forms.Form
    $cForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $cForm.Size = New-Object System.Drawing.Size(820, 520)
    $cForm.StartPosition = "CenterScreen"
    $cForm.BackColor = $bgDark
    $cForm.KeyPreview = $true
    $cForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($cForm, $true, $null)
    $cForm.Add_HandleCreated({  })

    $cState = @{ Dimmed = $false; Filtered = @(); OwnerSess = $OwnerSession }
    $cForm.Tag = $cState

    $lblEsc = New-Object System.Windows.Forms.Label
    $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18)
    $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($cState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $cForm.Close() }.GetNewClosure())
    $cForm.Controls.Add($lblEsc)

    $lblHead = New-Object System.Windows.Forms.Label
    $lblHead.Text = "[MONITOR COMMAND PALETTE]"
    $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(784, 22)
    $lblHead.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    Enable-CrtWindowDrag -TargetForm $cForm -Handles @($lblHead, $cForm)
    $cForm.Controls.Add($lblHead)

    $cSizes = @(@(700, 440), @(820, 520), @(1020, 640), @(1240, 760))
    $cState.SizeIdx = 1

    $lblPalOut = New-Object System.Windows.Forms.Label
    $lblPalOut.Text = "[ - ]"; $lblPalOut.Location = New-Object System.Drawing.Point(710, 2); $lblPalOut.Size = New-Object System.Drawing.Size(44, 18)
    $lblPalOut.TextAlign = "MiddleCenter"; $lblPalOut.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblPalOut.BackColor = $bgDark; $lblPalOut.ForeColor = $amber; $lblPalOut.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblPalOut.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblPalOut.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($cState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    

    $lblPalIn = New-Object System.Windows.Forms.Label
    $lblPalIn.Text = "[ + ]"; $lblPalIn.Location = New-Object System.Drawing.Point(758, 2); $lblPalIn.Size = New-Object System.Drawing.Size(44, 18)
    $lblPalIn.TextAlign = "MiddleCenter"; $lblPalIn.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblPalIn.BackColor = $bgDark; $lblPalIn.ForeColor = $amber; $lblPalIn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblPalIn.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblPalIn.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($cState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    


    $lblSearch = New-Object System.Windows.Forms.Label
    $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(80, 24)
    $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber
    $cForm.Controls.Add($lblSearch)

    $tbQ = New-Object System.Windows.Forms.TextBox
    $tbQ.Location = New-Object System.Drawing.Point(100, 56); $tbQ.Size = New-Object System.Drawing.Size(480, 24)
    $tbQ.BackColor = $bgDark; $tbQ.ForeColor = $amber; $tbQ.BorderStyle = "FixedSingle"
    $tbQ.Font = New-Object System.Drawing.Font("Consolas", 10)
    $cForm.Controls.Add($tbQ)

    $lblCnt = New-Object System.Windows.Forms.Label
    $lblCnt.Location = New-Object System.Drawing.Point(590, 56); $lblCnt.Size = New-Object System.Drawing.Size(210, 24)
    $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray
    $cForm.Controls.Add($lblCnt)

    $lbWrap = New-Object System.Windows.Forms.Panel
    $lbWrap.Location = New-Object System.Drawing.Point(18, 88); $lbWrap.Size = New-Object System.Drawing.Size(772, 380)
    $lbWrap.BackColor = $bgDark; $lbWrap.BorderStyle = "FixedSingle"
    $cForm.Controls.Add($lbWrap)

    $lbCmd = New-Object System.Windows.Forms.ListBox
    $lbCmd.Location = New-Object System.Drawing.Point(-1, -1); $lbCmd.Size = New-Object System.Drawing.Size(794, 382)
    $lbCmd.BackColor = $bgDark; $lbCmd.ForeColor = $amber; $lbCmd.BorderStyle = "None"
    $lbCmd.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Regular)
    $lbCmd.IntegralHeight = $false; $lbCmd.DrawMode = [System.Windows.Forms.DrawMode]::OwnerDrawFixed; $lbCmd.ItemHeight = 23
    $lbWrap.Controls.Add($lbCmd)

    $crtScroll = New-Object System.Windows.Forms.PictureBox
    $crtScroll.Location = New-Object System.Drawing.Point(793, 88); $crtScroll.Size = New-Object System.Drawing.Size(9, 380)
    $crtScroll.BackColor = $bgDark; $crtScroll.Cursor = [System.Windows.Forms.Cursors]::Hand
    

    $sbState = @{ Dragging = $false; ThumbH = 40 }
    $crtScroll.Add_Paint({
        param($s, $e)
        $g = $e.Graphics; $amb = if ($cState.Dimmed) { $gray } else { $amber }
        $penTrack = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml("#21262D"), 1)
        $bThumb = New-Object System.Drawing.SolidBrush($amb)
        $g.DrawRectangle($penTrack, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $tot = $lbCmd.Items.Count; $vis = [Math]::Max(1, [Math]::Floor($lbWrap.Height / $lbCmd.ItemHeight))
        if ($tot -gt $vis) {
            $th = [Math]::Max(24, [Math]::Floor(($vis / $tot) * ($s.Height - 4)))
            $ratio = [Math]::Min(1.0, [Math]::Max(0.0, ($lbCmd.TopIndex / ($tot - $vis))))
            $ty = 2 + [Math]::Floor($ratio * ($s.Height - 4 - $th))
            $sbState.ThumbH = $th; $g.FillRectangle($bThumb, 2, $ty, ($s.Width - 4), $th)
        } else { $g.FillRectangle($bThumb, 2, 2, ($s.Width - 4), ($s.Height - 4)) }
        $penTrack.Dispose(); $bThumb.Dispose()
    }.GetNewClosure())

    $jumpScroll = {
        param([int]$MouseY)
        $tot = $lbCmd.Items.Count; $vis = [Math]::Max(1, [Math]::Floor($lbWrap.Height / $lbCmd.ItemHeight))
        if ($tot -le $vis) { return }
        $ratio = [Math]::Min(1.0, [Math]::Max(0.0, (($MouseY - ($sbState.ThumbH / 2)) / [Math]::Max(1, ($crtScroll.Height - $sbState.ThumbH)))))
        $lbCmd.TopIndex = [Math]::Round($ratio * ($tot - $vis)); $crtScroll.Invalidate()
    }.GetNewClosure()

    $crtScroll.Add_MouseDown({ param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $sbState.Dragging = $true; & $jumpScroll $e.Y } }.GetNewClosure())
    $crtScroll.Add_MouseMove({ param($s, $e) if ($sbState.Dragging) { & $jumpScroll $e.Y } }.GetNewClosure())
    $crtScroll.Add_MouseUp({ param($s, $e) $sbState.Dragging = $false }.GetNewClosure())
    $lbCmd.Add_MouseWheel({ $crtScroll.Invalidate() }.GetNewClosure())
    $lbCmd.Add_SelectedIndexChanged({ $crtScroll.Invalidate() }.GetNewClosure())

    $lbCmd.Add_DrawItem({
        param($s, $e)
        try {
            if (-not $s -or $s.IsDisposed -or $e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }
            $txt = [string]$s.Items[$e.Index]
            $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected)
            $curCol = if ($cState.Dimmed) { $gray } else { $amber }
            $bg = if ($isSel) { $curCol } else { $bgDark }; $fg = if ($isSel) { $bgDark } else { $curCol }
            $b = New-Object System.Drawing.SolidBrush($bg); $e.Graphics.FillRectangle($b, $e.Bounds); $b.Dispose()
            $fb = New-Object System.Drawing.SolidBrush($fg); $e.Graphics.DrawString($txt, $s.Font, $fb, ($e.Bounds.X + 4), ($e.Bounds.Y + 3)); $fb.Dispose()
        } catch {}
    }.GetNewClosure())
    $applyFilter = {
        $q = $tbQ.Text.Trim()
        $matched = if ([string]::IsNullOrWhiteSpace($q)) { @($allEntries) } else { @($allEntries | Where-Object { $_.Cmd -like "*$q*" -or $_.Desc -like "*$q*" -or $_.Tag -like "*$q*" }) }
        $cState.Filtered = $matched
        $lbCmd.BeginUpdate(); $lbCmd.Items.Clear()
        foreach ($m in $matched) {
            $cStr = if ($m.Cmd.Length -gt 38) { $m.Cmd.Substring(0, 35) + "..." } else { $m.Cmd }
            $null = $lbCmd.Items.Add((" {0,-11} {1,-39} {2}" -f $m.Tag, $cStr, $m.Desc))
        }
        $lbCmd.EndUpdate()
        if ($lbCmd.Items.Count -gt 0) { $lbCmd.SelectedIndex = 0 }
        $lblCnt.Text = "Találatok: $($matched.Count) / $($allEntries.Count)"; $crtScroll.Invalidate()
    }.GetNewClosure()

    $acceptChoice = {
        param([bool]$RunNow)
        if ($lbCmd.SelectedIndex -lt 0 -or $lbCmd.SelectedIndex -ge $cState.Filtered.Count) { return }
        $chosen = $cState.Filtered[$lbCmd.SelectedIndex].Cmd
        $cForm.Close()
        try {
            $box = $OwnerSession.Box
            $lp = $box.Text.LastIndexOf(">_: ")
            $rStart = if ($lp -ge 0) { $lp + 4 } else { $OwnerSession.PromptStartIndex }
            $box.SelectionStart = $rStart
            $box.SelectionLength = ($box.TextLength - $rStart)
            $box.SelectionColor = [System.Drawing.Color]::White
            $box.SelectedText = $chosen
            $box.SelectionStart = $box.TextLength
            $form.Activate()
            $box.Focus() | Out-Null
            if ($RunNow -and $OwnerSession.RunPaletteCmd) { & $OwnerSession.RunPaletteCmd $chosen }
        } catch { Write-Host "[PALETTA ENTER HIBA] $($_.Exception.Message)" -ForegroundColor Red }
    }.GetNewClosure()

    $mkPalBtn = {
        param([string]$Txt, [int]$X, [scriptblock]$OnClick)
        $b = New-Object System.Windows.Forms.Button; $b.Text = $Txt; $b.TabStop = $false
        $b.Location = New-Object System.Drawing.Point($X, 478); $b.Size = New-Object System.Drawing.Size(250, 26)
        $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 8.0, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
        $b.Add_MouseLeave({ $this.ForeColor = if ($cState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $b.Add_Click($OnClick); $cForm.Controls.Add($b); return $b
    }
    $btnRun   = & $mkPalBtn "--[ Enter: Futtatás ]--" 18 { & $acceptChoice $true }.GetNewClosure()
    $btnIns   = & $mkPalBtn "--[ Tab: Promptba illeszt ]--" 285 { & $acceptChoice $false }.GetNewClosure()
    $btnClose = & $mkPalBtn "--[ Esc: Mégse ]--" 552 { $cForm.Close() }.GetNewClosure()

    $tbQ.Add_TextChanged({ & $applyFilter }.GetNewClosure())
    $applyPalLayout = {
        $nw = $cSizes[$cState.SizeIdx][0]; $nh = $cSizes[$cState.SizeIdx][1]
        $cForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $cForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $cForm.Size = New-Object System.Drawing.Size($nw, $nh); $cForm.ClientSize = New-Object System.Drawing.Size($nw, $nh)
        $lblPalIn.Location = New-Object System.Drawing.Point(($nw - 62), 2)
        $lblPalOut.Location = New-Object System.Drawing.Point(($nw - 110), 2)
        $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22)
        $lblCnt.Location = New-Object System.Drawing.Point(($nw - 230), 56)
        $tbQ.Size = New-Object System.Drawing.Size(($nw - 340), 24)
        $listH = $nh - 148
        $lbWrap.Size = New-Object System.Drawing.Size(($nw - 48), $listH)
        $lbCmd.Size = New-Object System.Drawing.Size(($nw - 14), ($listH + 2))
        $crtScroll.Location = New-Object System.Drawing.Point(($nw - 27), 88)
        $crtScroll.Size = New-Object System.Drawing.Size(9, $listH)
        $fSizes = @(8.5, 9.5, 11.5, 13.5)
        $hSizes = @(8.0, 9.5, 11.0, 12.5)
        $iHeights = @(20, 23, 28, 33)
        $curFs = $fSizes[$cState.SizeIdx]
        $curHs = $hSizes[$cState.SizeIdx]
        $lblHead.Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold)
        $lblSearch.Font = New-Object System.Drawing.Font("Consolas", $curFs, [System.Drawing.FontStyle]::Bold)
        $lblCnt.Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold)
        $tbQ.Font = New-Object System.Drawing.Font("Consolas", ($curFs + 0.5))
        $lbCmd.Font = New-Object System.Drawing.Font("Consolas", $curFs, [System.Drawing.FontStyle]::Regular)
        $lbCmd.ItemHeight = $iHeights[$cState.SizeIdx]
        $btnW = [Math]::Floor(($nw - 36 - 34) / 3)
        $btnRun.Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold)
        $btnIns.Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold)
        $btnClose.Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold)
        $btnRun.Location = New-Object System.Drawing.Point(18, ($nh - 50)); $btnRun.Size = New-Object System.Drawing.Size($btnW, 26)
        $btnIns.Location = New-Object System.Drawing.Point((18 + $btnW + 17), ($nh - 50)); $btnIns.Size = New-Object System.Drawing.Size($btnW, 26)
        $btnClose.Location = New-Object System.Drawing.Point((18 + 2 * ($btnW + 17)), ($nh - 50)); $btnClose.Size = New-Object System.Drawing.Size($btnW, 26)
        $lbCmd.Invalidate(); $crtScroll.Invalidate(); $cForm.Invalidate()
    }.GetNewClosure()

    $lblPalOut.Add_Click({ if ($cState.SizeIdx -gt 0) { $cState.SizeIdx--; & $applyPalLayout } }.GetNewClosure())
    $lblPalIn.Add_Click({ if ($cState.SizeIdx -lt 3) { $cState.SizeIdx++; & $applyPalLayout } }.GetNewClosure())
    $navKeys = { param($s, $e) if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($cState.SizeIdx -lt 3) { $cState.SizeIdx++; & $applyPalLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($cState.SizeIdx -gt 0) { $cState.SizeIdx--; & $applyPalLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return }; if ($e.KeyCode -eq "Down") { if ($lbCmd.SelectedIndex -lt ($lbCmd.Items.Count - 1)) { $lbCmd.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbCmd.SelectedIndex -gt 0) { $lbCmd.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $acceptChoice (-not $e.Shift); $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $acceptChoice $false; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Escape") { $cForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbQ.Add_PreviewKeyDown({ param($s, $e) if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } })
    $lbCmd.Add_PreviewKeyDown({ param($s, $e) if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } })
    $tbQ.Add_KeyDown($navKeys); $lbCmd.Add_KeyDown($navKeys); $lbCmd.Add_DoubleClick({ & $acceptChoice $true }.GetNewClosure())

    $cForm.Add_Deactivate({ $cState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblPalOut.ForeColor = $gray; $lblPalIn.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbQ.ForeColor = $gray; $lbCmd.ForeColor = $gray; foreach ($ctrl in @($btnRun, $btnIns, $btnClose)) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $lbCmd.Invalidate(); $crtScroll.Invalidate(); $cForm.Invalidate() }.GetNewClosure())
    $cForm.Add_Activated({ $cState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblPalOut.ForeColor = $amber; $lblPalIn.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbQ.ForeColor = $amber; $lbCmd.ForeColor = $amber; foreach ($ctrl in @($btnRun, $btnIns, $btnClose)) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $lbCmd.Invalidate(); $crtScroll.Invalidate(); $cForm.Invalidate() }.GetNewClosure())
    $syncPal = Enable-CrtChrome -TargetForm $cForm -ScrollCtrl $lbWrap -OnZoomOut { if ($cState.SizeIdx -gt 0) { $cState.SizeIdx--; & $applyPalLayout } }.GetNewClosure() -OnZoomIn { if ($cState.SizeIdx -lt 3) { $cState.SizeIdx++; & $applyPalLayout } }.GetNewClosure() -GetDimmed { $cState.Dimmed }

    & $applyPalLayout; & $applyFilter; if ($syncPal) { & $syncPal }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; if (-not $script:OpenEditors.Contains($cForm)) { $script:OpenEditors.Add($cForm) }; $cForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) } } catch {} }.GetNewClosure()); $cForm.Add_Shown({ $tbQ.Focus() | Out-Null }.GetNewClosure())
    $cForm.Show($form)
}
function Get-SessionCalcForm {
    param($TargetSess)
    if (-not $TargetSess -or -not $script:OpenEditors) { return $null }
    return ($script:OpenEditors | Where-Object {
        $_ -and -not $_.IsDisposed -and $_.Tag -and ($_.Tag.OwnerSess -eq $TargetSess) -and ($_.Controls.Count -gt 1) -and ((($_.Controls | ForEach-Object { $_.Text }) -join " ") -match 'SCIENTIFIC CALC')
    } | Select-Object -First 1)
}
function Show-CrtEngineerCalc {
    param($OwnerSession = $null)
    $existing = Get-SessionCalcForm -TargetSess $OwnerSession
    if ($existing) {
        $existing.Close()
        return
    }
    $amber  = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $gray   = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $grid   = [System.Drawing.ColorTranslator]::FromHtml("#21262D")

    $kForm = New-Object System.Windows.Forms.Form
    $kForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $kForm.Size = New-Object System.Drawing.Size(476, 560)
    $kForm.StartPosition = "CenterScreen"
    $kForm.BackColor = $bgDark
    $kForm.KeyPreview = $true
    $kForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($kForm, $true, $null)
    $kForm.Add_HandleCreated({  })

    $kState = @{ Dimmed = $false; DegMode = $true; Mem = 0.0; Expr = ""; Cur = "0"; JustEval = $false; OwnerSess = $OwnerSession }
    $kForm.Tag = $kState

    $lblEsc = New-Object System.Windows.Forms.Label
    $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18)
    $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($kState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $kForm.Close() }.GetNewClosure())
    $kForm.Controls.Add($lblEsc)

    $lblHead = New-Object System.Windows.Forms.Label
    $lblHead.Text = "[MONITOR SCIENTIFIC CALC]"
    $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(440, 22)
    $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    Enable-CrtWindowDrag -TargetForm $kForm -Handles @($lblHead, $kForm)
    $kForm.Controls.Add($lblHead)

    $dispPanel = New-Object System.Windows.Forms.Panel
    $dispPanel.Location = New-Object System.Drawing.Point(18, 54); $dispPanel.Size = New-Object System.Drawing.Size(440, 102)
    $dispPanel.BackColor = $bgDark; $dispPanel.BorderStyle = "FixedSingle"
    $kForm.Controls.Add($dispPanel)

    $lblMode = New-Object System.Windows.Forms.Label
    $lblMode.Location = New-Object System.Drawing.Point(8, 4); $lblMode.Size = New-Object System.Drawing.Size(422, 18)
    $lblMode.Font = New-Object System.Drawing.Font("Consolas", 8.5, [System.Drawing.FontStyle]::Bold)
    $lblMode.BackColor = $bgDark; $lblMode.ForeColor = $gray
    $dispPanel.Controls.Add($lblMode)

    $lblExpr = New-Object System.Windows.Forms.Label
    $lblExpr.Location = New-Object System.Drawing.Point(8, 24); $lblExpr.Size = New-Object System.Drawing.Size(422, 20)
    $lblExpr.TextAlign = "MiddleRight"; $lblExpr.Font = New-Object System.Drawing.Font("Consolas", 9.5)
    $lblExpr.BackColor = $bgDark; $lblExpr.ForeColor = $gray
    $dispPanel.Controls.Add($lblExpr)

    $lblVal = New-Object System.Windows.Forms.Label
    $lblVal.Text = "0"; $lblVal.Location = New-Object System.Drawing.Point(8, 46); $lblVal.Size = New-Object System.Drawing.Size(422, 34)
    $lblVal.TextAlign = "MiddleRight"; $lblVal.Font = New-Object System.Drawing.Font("Consolas", 18, [System.Drawing.FontStyle]::Bold)
    $lblVal.BackColor = $bgDark; $lblVal.ForeColor = $amber
    $dispPanel.Controls.Add($lblVal)

    $lblRadix = New-Object System.Windows.Forms.Label
    $lblRadix.Location = New-Object System.Drawing.Point(8, 82); $lblRadix.Size = New-Object System.Drawing.Size(422, 16)
    $lblRadix.Font = New-Object System.Drawing.Font("Consolas", 8.5)
    $lblRadix.BackColor = $bgDark; $lblRadix.ForeColor = $gray
    $dispPanel.Controls.Add($lblRadix)
    $updateDisp = {
        $lblExpr.Text = $kState.Expr
        $lblVal.Text = $kState.Cur
        $degTxt = if ($kState.DegMode) { "DEG" } else { "RAD" }
        $memTxt = if ([Math]::Abs($kState.Mem) -gt 1e-12) { "M=$($kState.Mem)" } else { "M=0" }
        $lblMode.Text = "MÓD: [$degTxt]  |  $memTxt  |  PREC: IEEE-754 FLOAT64"
        $num = 0.0
        if ([double]::TryParse($kState.Cur, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$num) -and -not [double]::IsNaN($num) -and -not [double]::IsInfinity($num)) {
            $iv = [int64][Math]::Truncate($num)
            $hexS = [Convert]::ToString($iv, 16).ToUpper()
            $binS = [Convert]::ToString($iv, 2)
            if ($binS.Length -gt 24) { $binS = "..." + $binS.Substring($binS.Length - 21) }
            $lblRadix.Text = "HEX: 0x$hexS  |  BIN: $binS"
        } else { $lblRadix.Text = "HEX: ---  |  BIN: ---" }
    }.GetNewClosure()

    $evalSafe = {
        param([string]$raw)
        try {
            $e = $raw.Replace("π", [Math]::PI.ToString([System.Globalization.CultureInfo]::InvariantCulture)).Replace("e", [Math]::E.ToString([System.Globalization.CultureInfo]::InvariantCulture))
            while ($e -match '([0-9\.]+)\^([0-9\.\-]+)') {
                $v = [Math]::Pow([double]::Parse($Matches[1], [System.Globalization.CultureInfo]::InvariantCulture), [double]::Parse($Matches[2], [System.Globalization.CultureInfo]::InvariantCulture))
                $e = $e.Replace($Matches[0], $v.ToString([System.Globalization.CultureInfo]::InvariantCulture))
            }
            $dt = New-Object System.Data.DataTable
            $res = $dt.Compute($e, "")
            return [double]::Parse(([string]$res), [System.Globalization.CultureInfo]::InvariantCulture)
        } catch { return [double]::NaN }
    }

    $applyUnary = {
        param([string]$fn)
        $x = 0.0
        if (-not [double]::TryParse($kState.Cur, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$x)) { return }
        $rad = if ($kState.DegMode) { $x * [Math]::PI / 180.0 } else { $x }
        $r = switch ($fn) {
            "sin"   { [Math]::Sin($rad) }; "cos" { [Math]::Cos($rad) }; "tan" { [Math]::Tan($rad) }
            "asin"  { $a = [Math]::Asin($x); if ($kState.DegMode) { $a * 180.0 / [Math]::PI } else { $a } }
            "acos"  { $a = [Math]::Acos($x); if ($kState.DegMode) { $a * 180.0 / [Math]::PI } else { $a } }
            "atan"  { $a = [Math]::Atan($x); if ($kState.DegMode) { $a * 180.0 / [Math]::PI } else { $a } }
            "ln"    { [Math]::Log($x) }; "log" { [Math]::Log10($x) }; "sqrt" { [Math]::Sqrt($x) }
            "sqr"   { $x * $x }; "inv" { if ($x -eq 0) { [double]::NaN } else { 1.0 / $x } }
            "exp"   { [Math]::Exp($x) }; "pow10" { [Math]::Pow(10.0, $x) }; "abs" { [Math]::Abs($x) }; "neg" { -$x }
            "fact"  { if ($x -lt 0 -or $x -gt 170) { [double]::NaN } else { $f = 1.0; for ($n = 2; $n -le [int]$x; $n++) { $f *= $n }; $f } }
            default { $x }
        }
        $kState.Expr = "$fn($($kState.Cur))"
        $kState.Cur = if ([double]::IsNaN($r) -or [double]::IsInfinity($r)) { "ERR" } else { ([Math]::Round($r, 12)).ToString([System.Globalization.CultureInfo]::InvariantCulture) }
        $kState.JustEval = $true; & $updateDisp
    }.GetNewClosure()

    $handleKey = {
        param([string]$k)
        if ($kState.Cur -eq "ERR" -and $k -notin @("C","AC")) { $kState.Cur = "0"; $kState.Expr = "" }
        switch ($k) {
            "AC"   { $kState.Cur = "0"; $kState.Expr = ""; $kState.JustEval = $false }
            "C"    { $kState.Cur = "0"; $kState.JustEval = $false }
            "BS"   { if ($kState.Cur.Length -gt 1) { $kState.Cur = $kState.Cur.Substring(0, $kState.Cur.Length - 1) } else { $kState.Cur = "0" } }
            "DEG"  { $kState.DegMode = -not $kState.DegMode }
            "MC"   { $kState.Mem = 0.0 }
            "MR"   { $kState.Cur = $kState.Mem.ToString([System.Globalization.CultureInfo]::InvariantCulture); $kState.JustEval = $true }
            "M+"   { $v = 0.0; if ([double]::TryParse($kState.Cur, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$v)) { $kState.Mem += $v } }
            "M-"   { $v = 0.0; if ([double]::TryParse($kState.Cur, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$v)) { $kState.Mem -= $v } }
            "COPY" { try { [System.Windows.Forms.Clipboard]::SetText($kState.Cur) } catch {} }
            "SEND" { if ($OwnerSession) { try { $box = $OwnerSession.Box; $box.SelectionStart = $box.TextLength; $box.SelectedText = $kState.Cur; $box.Focus() | Out-Null } catch {} } }
            "π"    { $kState.Cur = ([Math]::Round([Math]::PI, 12)).ToString([System.Globalization.CultureInfo]::InvariantCulture); $kState.JustEval = $true }
            "e"    { $kState.Cur = ([Math]::Round([Math]::E, 12)).ToString([System.Globalization.CultureInfo]::InvariantCulture); $kState.JustEval = $true }
            "="    {
                $full = ($kState.Expr + " " + $kState.Cur).Trim()
                $r = & $evalSafe $full; $kState.Expr = "$full ="
                $kState.Cur = if ([double]::IsNaN($r) -or [double]::IsInfinity($r)) { "ERR" } else { ([Math]::Round($r, 12)).ToString([System.Globalization.CultureInfo]::InvariantCulture) }
                $kState.JustEval = $true
            }
            default {
                if ($k -in @("+","-","*","/","%","^")) { $kState.Expr = ($kState.Expr + " " + $kState.Cur + " " + $k).Trim(); $kState.JustEval = $true }
                elseif ($k -in @("sin","cos","tan","asin","acos","atan","ln","log","sqrt","sqr","inv","exp","pow10","abs","neg","fact")) { & $applyUnary $k; return }
                elseif ($k -eq ".") { if ($kState.JustEval) { $kState.Cur = "0."; $kState.JustEval = $false } elseif (-not $kState.Cur.Contains(".")) { $kState.Cur += "." } }
                elseif ($k -match '^[0-9\(\)]$') { if ($kState.JustEval -or $kState.Cur -eq "0") { $kState.Cur = $k; $kState.JustEval = $false } else { $kState.Cur += $k } }
            }
        }
        & $updateDisp
    }.GetNewClosure()
    $rows = @(
        @("DEG", "MC",   "MR",   "M+",   "M-",   "AC"),
        @("sin", "cos",  "tan",  "ln",   "log",  "BS"),
        @("asin","acos", "atan", "eˣ",   "10ˣ",  "C"),
        @("x²",  "xʸ",   "√",    "1/x",  "n!",   "%"),
        @("π",   "7",    "8",    "9",    "/",    "("),
        @("e",   "4",    "5",    "6",    "*",    ")"),
        @("|x|", "1",    "2",    "3",    "-",    "COPY"),
        @("+/-", "0",    ".",    "=",    "+",    "->CMD")
    )

    $allCalcBtns = New-Object System.Collections.Generic.List[System.Windows.Forms.Button]
    $startY = 166
    for ($r = 0; $r -lt $rows.Count; $r++) {
        for ($cIdx = 0; $cIdx -lt 6; $cIdx++) {
            $lbl = $rows[$r][$cIdx]
            $b = New-Object System.Windows.Forms.Button
            $b.Text = $lbl; $b.TabStop = $false
            $b.Location = New-Object System.Drawing.Point((18 + $cIdx * 74), ($startY + $r * 47))
            $b.Size = New-Object System.Drawing.Size(69, 41)
            $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1
            $isAccent = ($lbl -in @("=","AC","->CMD"))
            $b.FlatAppearance.BorderColor = if ($isAccent) { $amber } else { $grid }
            $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
            $b.BackColor = $bgDark; $b.ForeColor = $amber
            $b.Font = New-Object System.Drawing.Font("Consolas", $(if ($lbl.Length -gt 4) { 8.5 } else { 10 }), [System.Drawing.FontStyle]::Bold)
            $b.Tag = $isAccent
            $cmdMap = switch ($lbl) {
                "eˣ" { "exp" }; "10ˣ" { "pow10" }; "x²" { "sqr" }; "xʸ" { "^" }; "√" { "sqrt" }
                "1/x" { "inv" }; "n!" { "fact" }; "|x|" { "abs" }; "+/-" { "neg" }; "->CMD" { "SEND" }; default { $lbl }
            }
            $b.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
            $b.Add_MouseLeave({ $this.ForeColor = if ($kState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
            $b.Add_Click({ & $handleKey $cmdMap }.GetNewClosure())
            $kForm.Controls.Add($b)
            $null = $allCalcBtns.Add($b)
        }
    }

    $kForm.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq "Escape") { $kForm.Close(); $e.Handled = $true }
        elseif ($e.KeyCode -eq "Enter") { & $handleKey "="; $e.Handled = $true }
        elseif ($e.KeyCode -eq "Back") { & $handleKey "BS"; $e.Handled = $true }
        elseif ($e.KeyCode -eq "Delete") { & $handleKey "C"; $e.Handled = $true }
    }.GetNewClosure())
    $kForm.Add_KeyPress({
        param($s, $e)
        $ch = [string]$e.KeyChar
        if ($ch -match '^[0-9\+\-\*\/\.\%\^\(\)]$') { & $handleKey $ch; $e.Handled = $true }
        elseif ($ch -eq "=") { & $handleKey "="; $e.Handled = $true }
    }.GetNewClosure())

    $kForm.Add_Deactivate({
        $kState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblVal.ForeColor = $gray
        foreach ($btn in $allCalcBtns) { $btn.ForeColor = $gray; if ($btn.Tag) { $btn.FlatAppearance.BorderColor = $gray } }
        $kForm.Invalidate()
    }.GetNewClosure())
    $kForm.Add_Activated({
        $kState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblVal.ForeColor = $amber
        foreach ($btn in $allCalcBtns) { $btn.ForeColor = $amber; if ($btn.Tag) { $btn.FlatAppearance.BorderColor = $amber } }
        $kForm.Invalidate()
    }.GetNewClosure())

    $kForm.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics; $amb = if ($kState.Dimmed) { $gray } else { $amber }
        $penO = New-Object System.Drawing.Pen($amb, 4); $penI = New-Object System.Drawing.Pen($amb, 1)
        $w = $sender.Width; $h = $sender.Height
        $g.DrawLine($penO, 0, 9, 15, 9); $g.DrawLine($penO, 142, 9, $w, 9)
        $g.DrawLine($penI, 7, 14, 15, 14); $g.DrawLine($penI, 142, 14, ($w - 8), 14)
        $g.DrawLine($penO, 2, 7, 2, ($h - 10)); $g.DrawLine($penO, ($w - 2), 7, ($w - 2), ($h - 10))
        $g.DrawLine($penI, 7, 14, 7, ($h - 17)); $g.DrawLine($penI, ($w - 8), 14, ($w - 8), ($h - 17))
        $g.DrawLine($penO, 0, ($h - 12), $w, ($h - 12)); $g.DrawLine($penI, 7, ($h - 17), ($w - 8), ($h - 17))
        $g.DrawLine($penI, 15, 48, ($w - 16), 48)
        $penO.Dispose(); $penI.Dispose()
    }.GetNewClosure())

    & $updateDisp
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }
    if (-not $script:OpenEditors.Contains($kForm)) { $script:OpenEditors.Add($kForm) }; if ($OwnerSession) { $OwnerSession.CalcForm = $kForm }
    $kForm.Add_FormClosed({
        try {
            if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession -and $OwnerSession.CalcForm -eq $this) { $OwnerSession.CalcForm = $null }
            if ($OwnerSession) {
                $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
                Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"
                Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR SCIENTIFIC CALC LEÁLLT" -HexColor "#D98A00"
                Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"
                Write-SessionPrompt -Session $OwnerSession
            }
        } catch {}
    }.GetNewClosure())
    $kForm.Show($form)
}
$global:CrtClipStore = New-Object System.Collections.ArrayList
$global:ClipWatchEnabled = $true
$global:LastSeenWinClip = ""
$global:CrtClipFile = (Join-Path $ScriptDir "clipboard.json")
function Save-CrtClips { try { $arr = @($global:CrtClipStore | Select-Object -First 120 | ForEach-Object { @{ Time = $_.Time; Source = $_.Source; Tab = $_.Tab; Dir = $_.Dir; Preview = $_.Preview; FullText = $_.FullText } }); [System.IO.File]::WriteAllText($global:CrtClipFile, ($arr | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding($true))) } catch {} }
function Load-CrtClips { $global:CrtClipStore.Clear(); if (Test-Path $global:CrtClipFile) { try { $raw = [System.IO.File]::ReadAllText($global:CrtClipFile) | ConvertFrom-Json; foreach ($it in @($raw)) { if ($it -and $it.FullText) { [void]$global:CrtClipStore.Add([PSCustomObject]@{ Time = [string]$it.Time; Source = [string]$it.Source; Tab = [string]$it.Tab; Dir = [string]$it.Dir; Preview = [string]$it.Preview; FullText = [string]$it.FullText }) } } } catch {} } }
Load-CrtClips
function Add-CrtClipItem {
    param([string]$Text, [string]$Source = "CRT", $Sess = $null)
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $useS = if ($Sess) { $Sess } else { $script:CurrentSession }
    $dirStr = if ($useS -and $useS.CurrentDir) { $useS.CurrentDir } else { $ScriptDir }
    $tabStr = if ($useS -and $useS.Title) { $useS.Title } else { "Fő" }
    for ($i = $global:CrtClipStore.Count - 1; $i -ge 0; $i--) { if ($global:CrtClipStore[$i].FullText -eq $Text -and $global:CrtClipStore[$i].Source -eq $Source) { $global:CrtClipStore.RemoveAt($i) } }
    $oneLn = ($Text -replace '\r?\n', ' ').Trim(); if ($oneLn.Length -gt 95) { $oneLn = $oneLn.Substring(0, 92) + "..." }
    [void]$global:CrtClipStore.Insert(0, [PSCustomObject]@{ Time = (Get-Date).ToString("HH:mm:ss"); Source = $Source; Tab = $tabStr; Dir = $dirStr; Preview = $oneLn; FullText = $Text })
    while ($global:CrtClipStore.Count -gt 120) { $global:CrtClipStore.RemoveAt($global:CrtClipStore.Count - 1) }; Save-CrtClips
}
function Sync-WinClipboard {
    if (-not $global:ClipWatchEnabled) { return }
    try { if ([System.Windows.Forms.Clipboard]::ContainsText()) { $wt = [System.Windows.Forms.Clipboard]::GetText(); if (-not [string]::IsNullOrWhiteSpace($wt) -and $wt -ne $global:LastSeenWinClip) { $global:LastSeenWinClip = $wt; $isInt = (@($global:CrtClipStore | Where-Object { $_.Source -eq "CRT" -and $_.FullText -eq $wt }).Count -gt 0); if (-not $isInt) { Add-CrtClipItem -Text $wt -Source "KÜLSŐ" } } } } catch {}
}
$global:CrtBookmarksFile = (Join-Path $ScriptDir "bookmarks.json")
$global:CrtBookmarks = New-Object System.Collections.ArrayList
function Save-CrtBookmarks { try { $arr = @($global:CrtBookmarks | ForEach-Object { @{ Name = $_.Name; Path = $_.Path } }); [System.IO.File]::WriteAllText($global:CrtBookmarksFile, ($arr | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding($true))) } catch {} }
function Load-CrtBookmarks {
    $global:CrtBookmarks.Clear()
    if (Test-Path $global:CrtBookmarksFile) { try { $raw = [System.IO.File]::ReadAllText($global:CrtBookmarksFile) | ConvertFrom-Json; foreach ($it in @($raw)) { if ($it -and $it.Path) { [void]$global:CrtBookmarks.Add([PSCustomObject]@{ Name = [string]$it.Name; Path = [string]$it.Path }) } } } catch {} }
    if ($global:CrtBookmarks.Count -eq 0) {
        foreach ($def in @(@{ Name = "Scripts (Monitor)"; Path = $ScriptDir }, @{ Name = "Asztal"; Path = [Environment]::GetFolderPath("Desktop") }, @{ Name = "Dokumentumok"; Path = [Environment]::GetFolderPath("MyDocuments") }, @{ Name = "Felhasználói mappa"; Path = $env:USERPROFILE })) { if ($def.Path) { [void]$global:CrtBookmarks.Add([PSCustomObject]$def) } }
        Save-CrtBookmarks
    }
}
function Add-CrtBookmark { param([string]$Name, [string]$Path); if ([string]::IsNullOrWhiteSpace($Path)) { return }; $cleanP = $Path.TrimEnd('\'); if ($cleanP -match '^[A-Za-z]:$') { $cleanP += '\' }; $lbl = if ([string]::IsNullOrWhiteSpace($Name)) { Split-Path $cleanP -Leaf } else { $Name.Trim() }; if (-not $lbl) { $lbl = $cleanP }; for ($i = $global:CrtBookmarks.Count - 1; $i -ge 0; $i--) { if ($global:CrtBookmarks[$i].Path -eq $cleanP) { $global:CrtBookmarks.RemoveAt($i) } }; [void]$global:CrtBookmarks.Insert(0, [PSCustomObject]@{ Name = $lbl; Path = $cleanP }); Save-CrtBookmarks }
Load-CrtBookmarks
function Get-CrtNetRows {
    param([bool]$ListenOnly = $false)
    $procMap = @{}; foreach ($pr in (Get-Process -ErrorAction SilentlyContinue)) { $procMap[[int]$pr.Id] = $pr.ProcessName }
    $conns = Get-NetTCPConnection -ErrorAction SilentlyContinue | Sort-Object @{Expression={if ($_.State -eq "Listen") { 0 } else { 1 }}}, LocalPort
    $rows = New-Object System.Collections.ArrayList
    foreach ($cn in $conns) {
        $st = [string]$cn.State; if ($ListenOnly -and $st -ne "Listen") { continue }
        $pidVal = [int]$cn.OwningProcess; $pName = if ($procMap.ContainsKey($pidVal)) { $procMap[$pidVal] } else { "System" }
        $loc = "$($cn.LocalAddress):$($cn.LocalPort)"; $rem = if ($st -eq "Listen") { "*:*" } else { "$($cn.RemoteAddress):$($cn.RemotePort)" }
        [void]$rows.Add([PSCustomObject]@{ Proto = "TCP"; State = $st.ToUpper(); Local = $loc; Remote = $rem; Pid = $pidVal; Proc = $pName; Line = (" {0,-5} {1,-12} {2,-24} {3,-24} {4,-7} {5}" -f "TCP", $st.ToUpper(), $loc, $rem, $pidVal, $pName) })
    }
    return ,$rows
}
$global:CrtSnippetsFile = (Join-Path $ScriptDir "snippets.json"); $global:CrtSnippets = New-Object System.Collections.ArrayList
function Save-CrtSnippets { try { $arr = @($global:CrtSnippets | ForEach-Object { @{ Name = $_.Name; Cat = $_.Cat; Code = $_.Code } }); [System.IO.File]::WriteAllText($global:CrtSnippetsFile, ($arr | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding($true))) } catch {} }
function Load-CrtSnippets { $global:CrtSnippets.Clear(); if (Test-Path $global:CrtSnippetsFile) { try { $raw = [System.IO.File]::ReadAllText($global:CrtSnippetsFile) | ConvertFrom-Json; foreach ($it in @($raw)) { if ($it -and $it.Code) { [void]$global:CrtSnippets.Add([PSCustomObject]@{ Name = [string]$it.Name; Cat = [string]$it.Cat; Code = [string]$it.Code }) } } } catch {} }; if ($global:CrtSnippets.Count -eq 0) { foreach ($def in @(@{ Name = "Git állapot és utolsó 5 commit"; Cat = "GIT"; Code = "git status -s; git log -n 5 --oneline" }, @{ Name = "Top 10 RAM fogyasztó folyamat"; Cat = "RENDSZER"; Code = "Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10 Name, Id, @{N='MB';E={[math]::Round($_.WorkingSet64/1MB,1)}}" }, @{ Name = "Legnagyobb fájlok keresése (Top 15)"; Cat = "FÁJL"; Code = "Get-ChildItem -Recurse -File -ErrorAction SilentlyContinue | Sort-Object Length -Descending | Select-Object -First 15 @{N='MB';E={[math]::Round($_.Length/1MB,2)}}, FullName" }, @{ Name = "Aktív DNS és hálózati adapterek"; Cat = "HÁLÓZAT"; Code = "Get-NetIPConfiguration | Select-Object InterfaceAlias, IPv4Address, DNSServer" })) { [void]$global:CrtSnippets.Add([PSCustomObject]$def) }; Save-CrtSnippets } }
function Add-CrtSnippet { param([string]$Name, [string]$Cat = "EGYEDI", [string]$Code); if ([string]::IsNullOrWhiteSpace($Code)) { return }; $lbl = if ([string]::IsNullOrWhiteSpace($Name)) { "Sablon " + (Get-Date -Format "HH:mm") } else { $Name.Trim() }; [void]$global:CrtSnippets.Insert(0, [PSCustomObject]@{ Name = $lbl; Cat = $Cat.ToUpper(); Code = $Code.Trim() }); Save-CrtSnippets }
Load-CrtSnippets
function Get-CrtLogRows {
    param($Sess = $null)
    $rows = New-Object System.Collections.ArrayList
    $useS = if ($Sess) { $Sess } else { $script:CurrentSession }
    if ($useS -and $useS.Box -and -not $useS.Box.IsDisposed) {
        $tName = if ($useS.Title) { $useS.Title } else { "Aktív fül" }
        $lns = @($useS.Box.Lines)
        for ($i = $lns.Count - 1; $i -ge 0; $i--) {
            $ln = $lns[$i]
            if ([string]::IsNullOrWhiteSpace($ln) -or $ln -match '^={10,}$') { continue }
            $kind = if ($ln -match '\[HIBA\]|Exception|Error|Hiba:') { "HIBA" } elseif ($ln -match '^\s*\[20\d{2}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2}\]') { "ESEMÉNY" } elseif ($ln -match '^>_:\s*\S+') { "PARANCS" } else { "KIMENET" }
            [void]$rows.Add([PSCustomObject]@{ Tab = $tName; Kind = $kind; LineIdx = $i; Text = $ln.Trim(); Display = (" [{0,-10}] [{1,-7}] | {2}" -f $tName, $kind, $ln.Trim()) })
            if ($rows.Count -ge 1500) { break }
        }
    }
    return ,$rows
}
$global:CrtWatchEvents = New-Object System.Collections.ArrayList
$global:CrtWatcherObj = $null; $global:CrtWatcherSubs = @(); $global:CrtWatchDir = ""
function Stop-CrtWatcher {
    foreach ($s in @($global:CrtWatcherSubs)) { try { Unregister-Event -SubscriptionId $s.Id -ErrorAction SilentlyContinue; Remove-Job -Id $s.Id -Force -ErrorAction SilentlyContinue } catch {} }
    $global:CrtWatcherSubs = @(); if ($global:CrtWatcherObj) { try { $global:CrtWatcherObj.EnableRaisingEvents = $false; $global:CrtWatcherObj.Dispose() } catch {}; $global:CrtWatcherObj = $null }; $global:CrtWatchDir = ""
}
function Start-CrtWatcher {
    param([string]$TargetDir)
    if (-not (Test-Path $TargetDir)) { return $false }; Stop-CrtWatcher
    $fsw = New-Object System.IO.FileSystemWatcher; $fsw.Path = (Resolve-Path $TargetDir).Path; $fsw.IncludeSubdirectories = $true; $fsw.EnableRaisingEvents = $true
    $act = { $ev = $Event.SourceEventArgs; $ts = (Get-Date).ToString("HH:mm:ss"); $tp = switch ($ev.ChangeType) { "Created" { "ÚJ FÁJL" } "Changed" { "MÓDOSULT" } "Deleted" { "TÖRÖLVE" } "Renamed" { "ÁTNEVEZVE" } default { [string]$ev.ChangeType } }; [void]$global:CrtWatchEvents.Insert(0, [PSCustomObject]@{ Time = $ts; Type = $tp; Name = $ev.Name; FullPath = $ev.FullPath }); while ($global:CrtWatchEvents.Count -gt 500) { $global:CrtWatchEvents.RemoveAt($global:CrtWatchEvents.Count - 1) } }
    foreach ($en in @("Created", "Changed", "Deleted", "Renamed")) { $global:CrtWatcherSubs += (Register-ObjectEvent -InputObject $fsw -EventName $en -Action $act) }
    $global:CrtWatcherObj = $fsw; $global:CrtWatchDir = $fsw.Path; return $true
}
$global:CrtJobs = New-Object System.Collections.ArrayList
function Start-CrtBgJob {
    param([string]$CommandText, $OwnerSession = $null)
    $id = $global:CrtJobs.Count + 1
    $sb = [scriptblock]::Create($CommandText)
    $psJob = Start-Job -ScriptBlock $sb -Name "CRT_Job_$id"
    $item = [PSCustomObject]@{ Id = $id; Cmd = $CommandText; Job = $psJob; StartTime = (Get-Date).ToString("HH:mm:ss"); OwnerSess = $OwnerSession }
    [void]$global:CrtJobs.Add($item)
    return $item
}
function Get-CrtBgJobs {
    $res = New-Object System.Collections.ArrayList
    foreach ($j in $global:CrtJobs) {
        $st = [string]$j.Job.State
        $stLbl = if ($st -eq "Running") { if ($global:CrtLang -eq "EN") { "RUNNING  " } else { "FUT      " } } elseif ($st -eq "Completed") { if ($global:CrtLang -eq "EN") { "COMPLETED" } else { "KÉSZ     " } } else { $st.PadRight(9) }
        [void]$res.Add([PSCustomObject]@{ Id = $j.Id; Cmd = $j.Cmd; State = $st; Job = $j.Job; StartTime = $j.StartTime; Display = (" [#{0,-3}] [{1}] [{2}] | {3}" -f $j.Id, $j.StartTime, $stLbl, $j.Cmd) })
    }
    return $res
}
function Show-CrtJobs {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $jbSizes = @(@(820, 480), @(960, 580), @(1120, 700), @(1280, 800)); $jbState = @{ SizeIdx = 1; Dimmed = $false; Filtered = @() }
    $jbForm = New-Object System.Windows.Forms.Form; $jbForm.FormBorderStyle = "None"; $jbForm.Size = New-Object System.Drawing.Size(960, 580); $jbForm.StartPosition = "CenterScreen"; $jbForm.BackColor = $bgDark; $jbForm.KeyPreview = $true
    $jbForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($jbForm, $true, $null)
    $jbForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($jbState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $jbForm.Close() }.GetNewClosure()); $jbForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(924, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $jbForm -Handles @($lblHead, $jbForm); $jbForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $jbForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(560, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $jbForm.Controls.Add($tbSearch)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(670, 56); $lblCnt.Size = New-Object System.Drawing.Size(270, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $jbForm.Controls.Add($lblCnt)
    $lbJbWrap = New-Object System.Windows.Forms.Panel; $lbJbWrap.Location = New-Object System.Drawing.Point(18, 88); $lbJbWrap.Size = New-Object System.Drawing.Size(910, 420); $lbJbWrap.BackColor = $bgDark
    $lbJb = New-Object System.Windows.Forms.ListBox; $lbJb.Location = New-Object System.Drawing.Point(0, 0); $lbJb.Size = New-Object System.Drawing.Size(932, 420); $lbJb.BackColor = $bgDark; $lbJb.ForeColor = $amber; $lbJb.BorderStyle = "FixedSingle"; $lbJb.IntegralHeight = $false; $lbJb.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbJb.DrawMode = "OwnerDrawFixed"; $lbJb.ItemHeight = 22
    $lbJb.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($jbState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbJbWrap.Controls.Add($lbJb); $jbForm.Controls.Add($lbJbWrap)
    $jbBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Out"; Txt = "Enter Output" }, @{ Act = "Stop"; Txt = "Del Stop/Remove" }, @{ Act = "Copy"; Txt = "C Copy Cmd" }, @{ Act = "Clear"; Txt = "K Clear Done" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Out"; Txt = "Enter Kimenet" }, @{ Act = "Stop"; Txt = "Del Leállít/Töröl" }, @{ Act = "Copy"; Txt = "C Parancs másol" }, @{ Act = "Clear"; Txt = "K Készek törlése" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($jbState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $jbForm.Controls.Add($b); $null = $jbBtns.Add($b)
    }
    $applyJbFilter = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbJb.SelectedIndex; $lbJb.BeginUpdate(); $lbJb.Items.Clear()
        $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR JOBS CRT]  |  BACKGROUND TASKS  (Enter = Read Output | Del = Stop/Remove | bg <cmd> to start)" } else { "[MONITOR JOBS CRT]  |  HÁTTÉRFOLYAMATOK  (Enter = Kimenet olvasása | Del = Leállítás/Törlés | bg <parancs>)" }
        $raw = @(Get-CrtBgJobs); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $jbState.Filtered = $matched
        foreach ($m in $matched) { [void]$lbJb.Items.Add($m.Display) }
        $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Jobs: $($matched.Count) / $($raw.Count)" } else { "Feladatok: $($matched.Count) / $($raw.Count)" }
        if ($lbJb.Items.Count -gt 0) { $lbJb.SelectedIndex = [Math]::Min($lbJb.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbJb.EndUpdate()
    }.GetNewClosure()
    $execJbAct = { param([string]$Act); $sel = if ($lbJb.SelectedIndex -ge 0 -and $lbJb.SelectedIndex -lt $jbState.Filtered.Count) { $jbState.Filtered[$lbJb.SelectedIndex] } else { $null }; switch ($Act) {
        "Out" { if ($sel) { $outTxt = (Receive-Job -Job $sel.Job -Keep -ErrorAction SilentlyContinue | Out-String); if ([string]::IsNullOrWhiteSpace($outTxt)) { $outTxt = if ($global:CrtLang -eq "EN") { "(No output yet or job is still running...)" } else { "(Még nincs kimenet, vagy a feladat még fut...)" } }; if ($OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $OwnerSession -Text "--- [JOB #$($sel.Id) OUTPUT] ($($sel.Cmd)) ---" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text $outTxt.TrimEnd() -HexColor "#52A866"; Write-SessionPrompt -Session $OwnerSession } } }
        "Stop" { if ($sel) { try { Stop-Job -Job $sel.Job -ErrorAction SilentlyContinue; Remove-Job -Job $sel.Job -Force -ErrorAction SilentlyContinue } catch {}; $toRem = $global:CrtJobs | Where-Object { $_.Id -eq $sel.Id }; if ($toRem) { $global:CrtJobs.Remove($toRem) }; & $applyJbFilter } }
        "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.Cmd; [System.Windows.Forms.Clipboard]::SetText($sel.Cmd); Add-CrtClipItem -Text $sel.Cmd -Source "CRT" -Sess $OwnerSession } }
        "Clear" { $done = @($global:CrtJobs | Where-Object { $_.Job.State -ne "Running" }); foreach ($d in $done) { try { Remove-Job -Job $d.Job -Force -ErrorAction SilentlyContinue } catch {}; $global:CrtJobs.Remove($d) }; & $applyJbFilter }
        "Exit" { $jbForm.Close() }
    } }.GetNewClosure()
    $applyJbLayout = { $nw = $jbSizes[$jbState.SizeIdx][0]; $nh = $jbSizes[$jbState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$jbState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$jbState.SizeIdx]; $jbForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $jbForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $jbForm.Size = New-Object System.Drawing.Size($nw, $nh); $jbForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 400), 24); $lblCnt.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $tbSearch.Right - 28), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbJbWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbJb.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbJb.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $jbBtns.Count; $i++) { $jbBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $jbBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $jbBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $jbForm.Invalidate() }.GetNewClosure()
    foreach ($b in $jbBtns) { $b.Add_Click({ & $execJbAct ([string]$this.Tag) }.GetNewClosure()) }; $tbSearch.Add_TextChanged({ & $applyJbFilter }.GetNewClosure()); $lbJb.Add_DoubleClick({ & $execJbAct "Out" }.GetNewClosure())
    $navJb = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($jbState.SizeIdx -lt 3) { $jbState.SizeIdx++; & $applyJbLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($jbState.SizeIdx -gt 0) { $jbState.SizeIdx--; & $applyJbLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbJb.SelectedIndex -lt ($lbJb.Items.Count - 1)) { $lbJb.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbJb.SelectedIndex -gt 0) { $lbJb.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execJbAct "Out"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Delete" -and $s -ne $tbSearch) { & $execJbAct "Stop"; $e.Handled = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbSearch) { & $execJbAct "Copy"; $e.Handled = $true } elseif ($e.KeyCode -eq "K" -and $s -ne $tbSearch) { & $execJbAct "Clear"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $jbForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_KeyDown($navJb); $lbJb.Add_KeyDown($navJb)
    $jbForm.Add_Deactivate({ $jbState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbJb.ForeColor = $gray; foreach ($ctrl in $jbBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $jbForm.Invalidate() }.GetNewClosure())
    $jbForm.Add_Activated({ $jbState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbJb.ForeColor = $amber; foreach ($ctrl in $jbBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $jbForm.Invalidate() }.GetNewClosure())
    $syncJb = Enable-CrtChrome -TargetForm $jbForm -ScrollCtrl $lbJb -OnZoomOut { if ($jbState.SizeIdx -gt 0) { $jbState.SizeIdx--; & $applyJbLayout } }.GetNewClosure() -OnZoomIn { if ($jbState.SizeIdx -lt 3) { $jbState.SizeIdx++; & $applyJbLayout } }.GetNewClosure() -GetDimmed { $jbState.Dimmed }
    $jbTimer = New-Object System.Windows.Forms.Timer; $jbTimer.Interval = 1200; $jbTimer.Add_Tick({ if (-not $jbForm.IsDisposed) { & $applyJbFilter } }.GetNewClosure()); $jbTimer.Start()
    & $applyJbLayout; & $applyJbFilter; if ($syncJb) { & $syncJb }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $jbForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($jbForm)) { $script:OpenEditors.Add($jbForm) }
    $jbForm.Add_FormClosed({ try { $jbTimer.Stop(); $jbTimer.Dispose(); if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR JOBS CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $jbForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $jbForm.Show($form)
}
function Get-CrtEnvVars {
    $res = New-Object System.Collections.ArrayList
    $vars = [System.Environment]::GetEnvironmentVariables()
    foreach ($k in ($vars.Keys | Sort-Object)) {
        $v = [string]$vars[$k]
        [void]$res.Add([PSCustomObject]@{ Name = [string]$k; Value = $v; Display = (" [{0,-24}] | {1}" -f $k, $v) })
    }
    return $res
}
function Get-CrtRegStartup {
    $res = New-Object System.Collections.ArrayList
    $paths = @("HKCU:\Software\Microsoft\Windows\CurrentVersion\Run", "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run")
    foreach ($rp in $paths) {
        if (Test-Path $rp) {
            $hive = if ($rp.StartsWith("HKCU")) { "HKCU" } else { "HKLM" }
            $item = Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue
            if ($item) {
                foreach ($prop in $item.PSObject.Properties) {
                    if ($prop.Name -notin @("PSPath","PSParentPath","PSChildName","PSDrive","PSProvider")) {
                        [void]$res.Add([PSCustomObject]@{ Hive = $hive; Path = $rp; Name = $prop.Name; Value = [string]$prop.Value; Display = (" [{0}] [{1,-22}] | {2}" -f $hive, $prop.Name, $prop.Value) })
                    }
                }
            }
        }
    }
    return $res
}
function Show-CrtEnvReg {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $erSizes = @(@(840, 500), @(980, 600), @(1140, 720), @(1320, 820)); $erState = @{ SizeIdx = 1; Dimmed = $false; Mode = 0; Filtered = @() }
    $erForm = New-Object System.Windows.Forms.Form; $erForm.FormBorderStyle = "None"; $erForm.Size = New-Object System.Drawing.Size(980, 600); $erForm.StartPosition = "CenterScreen"; $erForm.BackColor = $bgDark; $erForm.KeyPreview = $true
    $erForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($erForm, $true, $null)
    $erForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($erState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $erForm.Close() }.GetNewClosure()); $erForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(944, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $erForm -Handles @($lblHead, $erForm); $erForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $erForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $erForm.Controls.Add($tbSearch)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = if ($global:CrtLang -eq "EN") { "View: Env Vars (Tab)" } else { "Nézet: Változók (Tab)" }; $btnMode.Size = New-Object System.Drawing.Size(196, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($erState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $erForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(720, 56); $lblCnt.Size = New-Object System.Drawing.Size(240, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $erForm.Controls.Add($lblCnt)
    $lbErWrap = New-Object System.Windows.Forms.Panel; $lbErWrap.Location = New-Object System.Drawing.Point(18, 88); $lbErWrap.Size = New-Object System.Drawing.Size(930, 440); $lbErWrap.BackColor = $bgDark
    $lbEr = New-Object System.Windows.Forms.ListBox; $lbEr.Location = New-Object System.Drawing.Point(0, 0); $lbEr.Size = New-Object System.Drawing.Size(952, 440); $lbEr.BackColor = $bgDark; $lbEr.ForeColor = $amber; $lbEr.BorderStyle = "FixedSingle"; $lbEr.IntegralHeight = $false; $lbEr.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbEr.DrawMode = "OwnerDrawFixed"; $lbEr.ItemHeight = 22
    $lbEr.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($erState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbErWrap.Controls.Add($lbEr); $erForm.Controls.Add($lbErWrap)
    $erBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Show"; Txt = "Enter Inspect" }, @{ Act = "CopyVal"; Txt = "C Copy Value" }, @{ Act = "CopyName"; Txt = "N Copy Name" }, @{ Act = "Refresh"; Txt = "F5 Refresh" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Show"; Txt = "Enter Kiírás" }, @{ Act = "CopyVal"; Txt = "C Érték másol" }, @{ Act = "CopyName"; Txt = "N Név másol" }, @{ Act = "Refresh"; Txt = "F5 Frissítés" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($erState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $erForm.Controls.Add($b); $null = $erBtns.Add($b)
    }
    $applyErFilter = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbEr.SelectedIndex; $lbEr.BeginUpdate(); $lbEr.Items.Clear()
        if ($erState.Mode -eq 0) {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR ENV & REG CRT]  |  1. VIEW: ENVIRONMENT VARIABLES  (Enter = Print | C = Copy Value | Tab = Switch)" } else { "[MONITOR ENV & REG CRT]  |  1. NÉZET: KÖRNYEZETI VÁLTOZÓK  (Enter = Kiírás | C = Érték másol | Tab = Váltás)" }
            $raw = @(Get-CrtEnvVars); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $erState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbEr.Items.Add($m.Display) }; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Variables: $($matched.Count) / $($raw.Count)" } else { "Változók: $($matched.Count) / $($raw.Count)" }
        } else {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR ENV & REG CRT]  |  2. VIEW: REGISTRY STARTUP KEYS  (Enter = Print | C = Copy Command | Tab = Switch)" } else { "[MONITOR ENV & REG CRT]  |  2. NÉZET: REGISTRY INDÍTÓPULT KULCSOK  (Enter = Kiírás | C = Parancs másol | Tab = Váltás)" }
            $raw = @(Get-CrtRegStartup); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $erState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbEr.Items.Add($m.Display) }; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Startup Keys: $($matched.Count) / $($raw.Count)" } else { "Indítópult kulcsok: $($matched.Count) / $($raw.Count)" }
        }
        if ($lbEr.Items.Count -gt 0) { $lbEr.SelectedIndex = [Math]::Min($lbEr.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbEr.EndUpdate()
    }.GetNewClosure()
    $execErAct = { param([string]$Act); $sel = if ($lbEr.SelectedIndex -ge 0 -and $lbEr.SelectedIndex -lt $erState.Filtered.Count) { $erState.Filtered[$lbEr.SelectedIndex] } else { $null }; switch ($Act) {
        "Show" { if ($sel -and $OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $OwnerSession -Text "--- [$($sel.Name)] ---" -HexColor "#D98A00"; $parts = if ($sel.Name -eq "Path" -or $sel.Name -eq "PSModulePath") { ($sel.Value -split ';') -join "`r`n" } else { $sel.Value }; Write-SessionLog -Session $OwnerSession -Text $parts -HexColor "#52A866"; Write-SessionPrompt -Session $OwnerSession } }
        "CopyVal" { if ($sel) { $script:LastSeenWinClip = $sel.Value; [System.Windows.Forms.Clipboard]::SetText($sel.Value); Add-CrtClipItem -Text $sel.Value -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Value copied!" } else { "Érték másolva!" } } }
        "CopyName" { if ($sel) { $txtN = if ($erState.Mode -eq 0) { "`$env:$($sel.Name)" } else { "$($sel.Path)\$($sel.Name)" }; $script:LastSeenWinClip = $txtN; [System.Windows.Forms.Clipboard]::SetText($txtN); Add-CrtClipItem -Text $txtN -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Name copied!" } else { "Név másolva!" } } }
        "Refresh" { & $applyErFilter }
        "Exit" { $erForm.Close() }
    } }.GetNewClosure()
    $applyErLayout = { $nw = $erSizes[$erState.SizeIdx][0]; $nh = $erSizes[$erState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$erState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$erState.SizeIdx]; $erForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $erForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $erForm.Size = New-Object System.Drawing.Size($nw, $nh); $erForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 560), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbErWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbEr.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbEr.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $erBtns.Count; $i++) { $erBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $erBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $erBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $erForm.Invalidate() }.GetNewClosure()
    $switchMode = { $erState.Mode = ($erState.Mode + 1) % 2; $btnMode.Text = if ($erState.Mode -eq 0) { if ($global:CrtLang -eq "EN") { "View: Env Vars (Tab)" } else { "Nézet: Változók (Tab)" } } else { if ($global:CrtLang -eq "EN") { "View: Registry (Tab)" } else { "Nézet: Registry (Tab)" } }; $lbEr.SelectedIndex = -1; & $applyErFilter }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $erBtns) { $b.Add_Click({ & $execErAct ([string]$this.Tag) }.GetNewClosure()) }; $tbSearch.Add_TextChanged({ & $applyErFilter }.GetNewClosure()); $lbEr.Add_DoubleClick({ & $execErAct "Show" }.GetNewClosure())
    $navEr = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($erState.SizeIdx -lt 3) { $erState.SizeIdx++; & $applyErLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($erState.SizeIdx -gt 0) { $erState.SizeIdx--; & $applyErLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbEr.SelectedIndex -lt ($lbEr.Items.Count - 1)) { $lbEr.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbEr.SelectedIndex -gt 0) { $lbEr.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execErAct "Show"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbSearch) { & $execErAct "CopyVal"; $e.Handled = $true } elseif ($e.KeyCode -eq "N" -and $s -ne $tbSearch) { & $execErAct "CopyName"; $e.Handled = $true } elseif ($e.KeyCode -eq "F5") { & $execErAct "Refresh"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $erForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbEr.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navEr); $lbEr.Add_KeyDown($navEr)
    $erForm.Add_Deactivate({ $erState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbEr.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $erBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $erForm.Invalidate() }.GetNewClosure())
    $erForm.Add_Activated({ $erState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbEr.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $erBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $erForm.Invalidate() }.GetNewClosure())
    $syncEr = Enable-CrtChrome -TargetForm $erForm -ScrollCtrl $lbEr -OnZoomOut { if ($erState.SizeIdx -gt 0) { $erState.SizeIdx--; & $applyErLayout } }.GetNewClosure() -OnZoomIn { if ($erState.SizeIdx -lt 3) { $erState.SizeIdx++; & $applyErLayout } }.GetNewClosure() -GetDimmed { $erState.Dimmed }
    & $applyErLayout; & $applyErFilter; if ($syncEr) { & $syncEr }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $erForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($erForm)) { $script:OpenEditors.Add($erForm) }
    $erForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR ENV & REG CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $erForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $erForm.Show($form)
}
$global:CrtAliasFile = Join-Path $ScriptDir "aliases.json"
$global:CrtAliases = @{}
function Load-CrtAliases {
    $global:CrtAliases = @{}
    if (Test-Path $global:CrtAliasFile) {
        try {
            $raw = Get-Content $global:CrtAliasFile -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($raw) { foreach ($prop in $raw.PSObject.Properties) { $global:CrtAliases[$prop.Name] = [string]$prop.Value } }
        } catch {}
    } else {
        $global:CrtAliases = @{ "gs" = "git status"; "ll" = "Get-ChildItem -Force"; "myip" = "(Invoke-RestMethod -Uri 'https://ipify.org' -TimeoutSec 4)" }
        Save-CrtAliases
    }
}
function Save-CrtAliases { try { $global:CrtAliases | ConvertTo-Json | Set-Content -Path $global:CrtAliasFile -Encoding UTF8 } catch {} }
Load-CrtAliases
function Get-CrtCustomAliases {
    $res = New-Object System.Collections.ArrayList
    foreach ($k in ($global:CrtAliases.Keys | Sort-Object)) { [void]$res.Add([PSCustomObject]@{ Name = $k; Target = $global:CrtAliases[$k]; Display = (" [{0,-16}]  -->  {1}" -f $k, $global:CrtAliases[$k]) }) }
    return $res
}
function Get-CrtPsAliases {
    $res = New-Object System.Collections.ArrayList
    foreach ($a in (Get-Alias | Sort-Object Name)) { [void]$res.Add([PSCustomObject]@{ Name = $a.Name; Target = $a.Definition; Display = (" [{0,-16}]  -->  {1}" -f $a.Name, $a.Definition) }) }
    return $res
}
function Show-CrtAliases {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $alSizes = @(@(840, 500), @(980, 600), @(1140, 720), @(1320, 820)); $alState = @{ SizeIdx = 1; Dimmed = $false; Mode = 0; Filtered = @() }
    $alForm = New-Object System.Windows.Forms.Form; $alForm.FormBorderStyle = "None"; $alForm.Size = New-Object System.Drawing.Size(980, 600); $alForm.StartPosition = "CenterScreen"; $alForm.BackColor = $bgDark; $alForm.KeyPreview = $true
    $alForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($alForm, $true, $null)
    $alForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($alState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $alForm.Close() }.GetNewClosure()); $alForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(944, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $alForm -Handles @($lblHead, $alForm); $alForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $alForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $alForm.Controls.Add($tbSearch)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = if ($global:CrtLang -eq "EN") { "View: Custom (Tab)" } else { "Nézet: Egyedi (Tab)" }; $btnMode.Size = New-Object System.Drawing.Size(196, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($alState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $alForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(720, 56); $lblCnt.Size = New-Object System.Drawing.Size(240, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $alForm.Controls.Add($lblCnt)
    $lbAlWrap = New-Object System.Windows.Forms.Panel; $lbAlWrap.Location = New-Object System.Drawing.Point(18, 88); $lbAlWrap.Size = New-Object System.Drawing.Size(930, 440); $lbAlWrap.BackColor = $bgDark
    $lbAl = New-Object System.Windows.Forms.ListBox; $lbAl.Location = New-Object System.Drawing.Point(0, 0); $lbAl.Size = New-Object System.Drawing.Size(952, 440); $lbAl.BackColor = $bgDark; $lbAl.ForeColor = $amber; $lbAl.BorderStyle = "FixedSingle"; $lbAl.IntegralHeight = $false; $lbAl.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbAl.DrawMode = "OwnerDrawFixed"; $lbAl.ItemHeight = 22
    $lbAl.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($alState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbAlWrap.Controls.Add($lbAl); $alForm.Controls.Add($lbAlWrap)
    $alBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Run"; Txt = "Enter Run" }, @{ Act = "New"; Txt = "N New Alias" }, @{ Act = "Copy"; Txt = "C Copy Cmd" }, @{ Act = "Del"; Txt = "Del Delete" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Run"; Txt = "Enter Futtat" }, @{ Act = "New"; Txt = "N Új álnév" }, @{ Act = "Copy"; Txt = "C Parancs másol" }, @{ Act = "Del"; Txt = "Del Törlés" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($alState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $alForm.Controls.Add($b); $null = $alBtns.Add($b)
    }
    $applyAlFilter = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbAl.SelectedIndex; $lbAl.BeginUpdate(); $lbAl.Items.Clear()
        if ($alState.Mode -eq 0) {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR ALIAS CRT]  |  1. VIEW: CUSTOM CRT ALIASES  (Enter = Run | N = New | Del = Delete | Tab = Switch)" } else { "[MONITOR ALIAS CRT]  |  1. NÉZET: EGYEDI CRT ÁLNEVEK  (Enter = Futtat | N = Új | Del = Törlés | Tab = Váltás)" }
            $raw = @(Get-CrtCustomAliases); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $alState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbAl.Items.Add($m.Display) }; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Custom: $($matched.Count) / $($raw.Count)" } else { "Egyedi: $($matched.Count) / $($raw.Count)" }
        } else {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR ALIAS CRT]  |  2. VIEW: BUILT-IN POWERSHELL ALIASES  (Enter = Run | C = Copy | Tab = Switch)" } else { "[MONITOR ALIAS CRT]  |  2. NÉZET: BEÉPÍTETT POWERSHELL ALIASOK  (Enter = Futtat | C = Másolás | Tab = Váltás)" }
            $raw = @(Get-CrtPsAliases); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $alState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbAl.Items.Add($m.Display) }; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Built-in: $($matched.Count) / $($raw.Count)" } else { "Beépített: $($matched.Count) / $($raw.Count)" }
        }
        if ($lbAl.Items.Count -gt 0) { $lbAl.SelectedIndex = [Math]::Min($lbAl.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbAl.EndUpdate()
    }.GetNewClosure()
    $execAlAct = { param([string]$Act); $sel = if ($lbAl.SelectedIndex -ge 0 -and $lbAl.SelectedIndex -lt $alState.Filtered.Count) { $alState.Filtered[$lbAl.SelectedIndex] } else { $null }; switch ($Act) {
        "Run" { if ($sel -and $OwnerSession) { $alForm.Close(); $OwnerSession.Box.AppendText([Environment]::NewLine); Run-CommandInSession -Session $OwnerSession -Command $sel.Target } }
        "New" { $inp = Show-CrtPromptBox -Title (if ($global:CrtLang -eq "EN") { "[NEW CRT ALIAS]" } else { "[ÚJ CRT ÁLNÉV]" }) -Message (if ($global:CrtLang -eq "EN") { "Format: name=command (e.g. gs=git status):" } else { "Formátum: nev=parancs (pl. gs=git status):" }) -OwnerForm $alForm; if ($inp -and $inp -match '^([^\s=]+)\s*=\s*(.+)$') { $global:CrtAliases[$Matches[1].Trim()] = $Matches[2].Trim(); Save-CrtAliases; & $applyAlFilter } }
        "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.Target; [System.Windows.Forms.Clipboard]::SetText($sel.Target); Add-CrtClipItem -Text $sel.Target -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Command copied!" } else { "Parancs másolva!" } } }
        "Del" { if ($sel -and $alState.Mode -eq 0) { $global:CrtAliases.Remove($sel.Name); Save-CrtAliases; & $applyAlFilter } }
        "Exit" { $alForm.Close() }
    } }.GetNewClosure()
    $applyAlLayout = { $nw = $alSizes[$alState.SizeIdx][0]; $nh = $alSizes[$alState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$alState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$alState.SizeIdx]; $alForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $alForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $alForm.Size = New-Object System.Drawing.Size($nw, $nh); $alForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 560), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbAlWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbAl.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbAl.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $alBtns.Count; $i++) { $alBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $alBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $alBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $alForm.Invalidate() }.GetNewClosure()
    $switchMode = { $alState.Mode = ($alState.Mode + 1) % 2; $btnMode.Text = if ($alState.Mode -eq 0) { if ($global:CrtLang -eq "EN") { "View: Custom (Tab)" } else { "Nézet: Egyedi (Tab)" } } else { if ($global:CrtLang -eq "EN") { "View: Built-in (Tab)" } else { "Nézet: Beépített (Tab)" } }; $lbAl.SelectedIndex = -1; & $applyAlFilter }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $alBtns) { $b.Add_Click({ & $execAlAct ([string]$this.Tag) }.GetNewClosure()) }; $tbSearch.Add_TextChanged({ & $applyAlFilter }.GetNewClosure()); $lbAl.Add_DoubleClick({ & $execAlAct "Run" }.GetNewClosure())
    $navAl = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($alState.SizeIdx -lt 3) { $alState.SizeIdx++; & $applyAlLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($alState.SizeIdx -gt 0) { $alState.SizeIdx--; & $applyAlLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbAl.SelectedIndex -lt ($lbAl.Items.Count - 1)) { $lbAl.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbAl.SelectedIndex -gt 0) { $lbAl.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execAlAct "Run"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "N" -and $s -ne $tbSearch) { & $execAlAct "New"; $e.Handled = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbSearch) { & $execAlAct "Copy"; $e.Handled = $true } elseif ($e.KeyCode -eq "Delete" -and $s -ne $tbSearch) { & $execAlAct "Del"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $alForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbAl.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navAl); $lbAl.Add_KeyDown($navAl)
    $alForm.Add_Deactivate({ $alState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbAl.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $alBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $alForm.Invalidate() }.GetNewClosure())
    $alForm.Add_Activated({ $alState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbAl.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $alBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $alForm.Invalidate() }.GetNewClosure())
    $syncAl = Enable-CrtChrome -TargetForm $alForm -ScrollCtrl $lbAl -OnZoomOut { if ($alState.SizeIdx -gt 0) { $alState.SizeIdx--; & $applyAlLayout } }.GetNewClosure() -OnZoomIn { if ($alState.SizeIdx -lt 3) { $alState.SizeIdx++; & $applyAlLayout } }.GetNewClosure() -GetDimmed { $alState.Dimmed }
    & $applyAlLayout; & $applyAlFilter; if ($syncAl) { & $syncAl }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $alForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($alForm)) { $script:OpenEditors.Add($alForm) }
    $alForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR ALIAS CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $alForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $alForm.Show($form)
}
$global:CrtSchedTasks = New-Object System.Collections.ArrayList
function Add-CrtTimerTask {
    param([int]$IntervalSec, [string]$CommandText, $OwnerSession = $null)
    $id = $global:CrtSchedTasks.Count + 1
    $obj = [PSCustomObject]@{ Id = $id; Sec = [Math]::Max(5, $IntervalSec); Cmd = $CommandText; NextRun = (Get-Date).AddSeconds([Math]::Max(5, $IntervalSec)); RunCount = 0; Active = $true; Timer = $null }
    $tm = New-Object System.Windows.Forms.Timer; $tm.Interval = $obj.Sec * 1000
    $tm.Add_Tick({ if ($obj.Active) { $obj.RunCount++; $obj.NextRun = (Get-Date).AddSeconds($obj.Sec); $null = Start-CrtBgJob -CommandText $obj.Cmd -OwnerSession $OwnerSession } }.GetNewClosure())
    $obj.Timer = $tm; $tm.Start(); [void]$global:CrtSchedTasks.Add($obj)
    return $obj
}
function Get-CrtTimerTasks {
    $res = New-Object System.Collections.ArrayList
    foreach ($t in $global:CrtSchedTasks) {
        $rem = [Math]::Max(0, [int](($t.NextRun - (Get-Date)).TotalSeconds))
        $st = if ($t.Active) { if ($global:CrtLang -eq "EN") { "ACTIVE ({0}s)" -f $rem } else { "AKTÍV ({0}mp)" -f $rem } } else { "STOPPED" }
        [void]$res.Add([PSCustomObject]@{ Id = $t.Id; Obj = $t; Cmd = $t.Cmd; Display = (" [#{0,-3}] [{1,-13}] [#{2,-3}x] | {3}" -f $t.Id, $st, $t.RunCount, $t.Cmd) })
    }
    return $res
}
function Get-CrtWinTasks {
    $res = New-Object System.Collections.ArrayList
    foreach ($wt in (Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskPath -notlike "\Microsoft\Windows\*" } | Sort-Object TaskName)) {
        [void]$res.Add([PSCustomObject]@{ Name = $wt.TaskName; Path = $wt.TaskPath; State = [string]$wt.State; Display = (" [{0,-10}] [{1,-30}] | {2}" -f $wt.State, $wt.TaskName, $wt.TaskPath) })
    }
    return $res
}
function Show-CrtScheduler {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $scSizes = @(@(840, 500), @(980, 600), @(1140, 720), @(1320, 820)); $scState = @{ SizeIdx = 1; Dimmed = $false; Mode = 0; Filtered = @() }
    $scForm = New-Object System.Windows.Forms.Form; $scForm.FormBorderStyle = "None"; $scForm.Size = New-Object System.Drawing.Size(980, 600); $scForm.StartPosition = "CenterScreen"; $scForm.BackColor = $bgDark; $scForm.KeyPreview = $true
    $scForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($scForm, $true, $null)
    $scForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($scState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $scForm.Close() }.GetNewClosure()); $scForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(944, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $scForm -Handles @($lblHead, $scForm); $scForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $scForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $scForm.Controls.Add($tbSearch)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = if ($global:CrtLang -eq "EN") { "View: CRT Timers (Tab)" } else { "Nézet: CRT Időzítő (Tab)" }; $btnMode.Size = New-Object System.Drawing.Size(210, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = $bgDark; $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($scState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $scForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(734, 56); $lblCnt.Size = New-Object System.Drawing.Size(226, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $scForm.Controls.Add($lblCnt)
    $lbScWrap = New-Object System.Windows.Forms.Panel; $lbScWrap.Location = New-Object System.Drawing.Point(18, 88); $lbScWrap.Size = New-Object System.Drawing.Size(930, 440); $lbScWrap.BackColor = $bgDark
    $lbSc = New-Object System.Windows.Forms.ListBox; $lbSc.Location = New-Object System.Drawing.Point(0, 0); $lbSc.Size = New-Object System.Drawing.Size(952, 440); $lbSc.BackColor = $bgDark; $lbSc.ForeColor = $amber; $lbSc.BorderStyle = "FixedSingle"; $lbSc.IntegralHeight = $false; $lbSc.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbSc.DrawMode = "OwnerDrawFixed"; $lbSc.ItemHeight = 22
    $lbSc.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($scState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbScWrap.Controls.Add($lbSc); $scForm.Controls.Add($lbScWrap)
    $scBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "RunNow"; Txt = "Enter Run Now" }, @{ Act = "New"; Txt = "N New Timer" }, @{ Act = "Toggle"; Txt = "T Start/Pause" }, @{ Act = "Del"; Txt = "Del Remove" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "RunNow"; Txt = "Enter Azonnal fut" }, @{ Act = "New"; Txt = "N Új időzítő" }, @{ Act = "Toggle"; Txt = "T Indít/Szünet" }, @{ Act = "Del"; Txt = "Del Törlés" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($scState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $scForm.Controls.Add($b); $null = $scBtns.Add($b)
    }
    $applyScFilter = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbSc.SelectedIndex; $lbSc.BeginUpdate(); $lbSc.Items.Clear()
        if ($scState.Mode -eq 0) {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR SCHEDULER CRT]  |  1. VIEW: CRT TIMERS  (Enter = Run Now | N = New | T = Pause/Resume | Tab = Win Tasks)" } else { "[MONITOR SCHEDULER CRT]  |  1. NÉZET: CRT IDŐZÍTŐK  (Enter = Azonnal | N = Új | T = Szünet/Indít | Tab = Win Feladatok)" }
            $raw = @(Get-CrtTimerTasks); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $scState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbSc.Items.Add($m.Display) }; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Timers: $($matched.Count) / $($raw.Count)" } else { "Időzítők: $($matched.Count) / $($raw.Count)" }
        } else {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR SCHEDULER CRT]  |  2. VIEW: WINDOWS SCHEDULED TASKS  (Enter = Run Task | T = Enable/Disable | Tab = Timers)" } else { "[MONITOR SCHEDULER CRT]  |  2. NÉZET: WINDOWS ÜTEMEZETT FELADATOK  (Enter = Indítás | T = Engedélyez/Tilt | Tab = Időzítők)" }
            $raw = @(Get-CrtWinTasks); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $scState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbSc.Items.Add($m.Display) }; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Tasks: $($matched.Count) / $($raw.Count)" } else { "Feladatok: $($matched.Count) / $($raw.Count)" }
        }
        if ($lbSc.Items.Count -gt 0) { $lbSc.SelectedIndex = [Math]::Min($lbSc.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbSc.EndUpdate()
    }.GetNewClosure()
    $execScAct = { param([string]$Act); $sel = if ($lbSc.SelectedIndex -ge 0 -and $lbSc.SelectedIndex -lt $scState.Filtered.Count) { $scState.Filtered[$lbSc.SelectedIndex] } else { $null }; switch ($Act) {
        "RunNow" { if ($sel) { if ($scState.Mode -eq 0) { $null = Start-CrtBgJob -CommandText $sel.Cmd -OwnerSession $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Started in Jobs!" } else { "Elindítva (Jobs)!" } } else { Start-ScheduledTask -TaskPath $sel.Path -TaskName $sel.Name -ErrorAction SilentlyContinue; & $applyScFilter } } }
        "New" { $inp = Show-CrtPromptBox -Title (if ($global:CrtLang -eq "EN") { "[NEW CRT TIMER]" } else { "[ÚJ CRT IDŐZÍTŐ]" }) -Message (if ($global:CrtLang -eq "EN") { "Format: seconds command (e.g. 60 Get-Date):" } else { "Formátum: masodperc parancs (pl. 60 Get-Date):" }) -OwnerForm $scForm; if ($inp -and $inp -match '^(\d+)\s+(.+)$') { $null = Add-CrtTimerTask -IntervalSec ([int]$Matches[1]) -CommandText $Matches[2].Trim() -OwnerSession $OwnerSession; $scState.Mode = 0; & $applyScFilter } }
        "Toggle" { if ($sel) { if ($scState.Mode -eq 0) { $sel.Obj.Active = -not $sel.Obj.Active; if ($sel.Obj.Active) { $sel.Obj.NextRun = (Get-Date).AddSeconds($sel.Obj.Sec) }; & $applyScFilter } else { if ($sel.State -eq "Disabled") { Enable-ScheduledTask -TaskPath $sel.Path -TaskName $sel.Name -ErrorAction SilentlyContinue | Out-Null } else { Disable-ScheduledTask -TaskPath $sel.Path -TaskName $sel.Name -ErrorAction SilentlyContinue | Out-Null }; & $applyScFilter } } }
        "Del" { if ($sel -and $scState.Mode -eq 0) { try { $sel.Obj.Timer.Stop(); $sel.Obj.Timer.Dispose() } catch {}; $global:CrtSchedTasks.Remove($sel.Obj); & $applyScFilter } }
        "Exit" { $scForm.Close() }
    } }.GetNewClosure()
    $applyScLayout = { $nw = $scSizes[$scState.SizeIdx][0]; $nh = $scSizes[$scState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$scState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$scState.SizeIdx]; $scForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $scForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $scForm.Size = New-Object System.Drawing.Size($nw, $nh); $scForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 574), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbScWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbSc.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbSc.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $scBtns.Count; $i++) { $scBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $scBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $scBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $scForm.Invalidate() }.GetNewClosure()
    $switchMode = { $scState.Mode = ($scState.Mode + 1) % 2; $btnMode.Text = if ($scState.Mode -eq 0) { if ($global:CrtLang -eq "EN") { "View: CRT Timers (Tab)" } else { "Nézet: CRT Időzítő (Tab)" } } else { if ($global:CrtLang -eq "EN") { "View: Win Tasks (Tab)" } else { "Nézet: Win Feladatok (Tab)" } }; $lbSc.SelectedIndex = -1; & $applyScFilter }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $scBtns) { $b.Add_Click({ & $execScAct ([string]$this.Tag) }.GetNewClosure()) }; $tbSearch.Add_TextChanged({ & $applyScFilter }.GetNewClosure()); $lbSc.Add_DoubleClick({ & $execScAct "RunNow" }.GetNewClosure())
    $navSc = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($scState.SizeIdx -lt 3) { $scState.SizeIdx++; & $applyScLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($scState.SizeIdx -gt 0) { $scState.SizeIdx--; & $applyScLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbSc.SelectedIndex -lt ($lbSc.Items.Count - 1)) { $lbSc.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbSc.SelectedIndex -gt 0) { $lbSc.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execScAct "RunNow"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "N" -and $s -ne $tbSearch) { & $execScAct "New"; $e.Handled = $true } elseif ($e.KeyCode -eq "T" -and $s -ne $tbSearch) { & $execScAct "Toggle"; $e.Handled = $true } elseif ($e.KeyCode -eq "Delete" -and $s -ne $tbSearch) { & $execScAct "Del"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $scForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbSc.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navSc); $lbSc.Add_KeyDown($navSc)
    $scForm.Add_Deactivate({ $scState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbSc.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $scBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $scForm.Invalidate() }.GetNewClosure())
    $scForm.Add_Activated({ $scState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbSc.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $scBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $scForm.Invalidate() }.GetNewClosure())
    $syncSc = Enable-CrtChrome -TargetForm $scForm -ScrollCtrl $lbSc -OnZoomOut { if ($scState.SizeIdx -gt 0) { $scState.SizeIdx--; & $applyScLayout } }.GetNewClosure() -OnZoomIn { if ($scState.SizeIdx -lt 3) { $scState.SizeIdx++; & $applyScLayout } }.GetNewClosure() -GetDimmed { $scState.Dimmed }
    $scTimer = New-Object System.Windows.Forms.Timer; $scTimer.Interval = 1000; $scTimer.Add_Tick({ if (-not $scForm.IsDisposed -and $scState.Mode -eq 0) { & $applyScFilter } }.GetNewClosure()); $scTimer.Start()
    & $applyScLayout; & $applyScFilter; if ($syncSc) { & $syncSc }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $scForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($scForm)) { $script:OpenEditors.Add($scForm) }
    $scForm.Add_FormClosed({ try { $scTimer.Stop(); $scTimer.Dispose(); if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR SCHEDULER CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $scForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $scForm.Show($form)
}
function Get-CrtHashResults {
    param([string]$InputText, [bool]$IsFile = $false)
    $res = New-Object System.Collections.ArrayList
    $algos = @("SHA256", "SHA1", "MD5", "SHA512")
    foreach ($alg in $algos) {
        $val = ""
        try {
            if ($IsFile -and (Test-Path -LiteralPath $InputText -PathType Leaf)) {
                $val = (Get-FileHash -LiteralPath $InputText -Algorithm $alg -ErrorAction Stop).Hash
            } else {
                $ha = [System.Security.Cryptography.HashAlgorithm]::Create($alg)
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($InputText)
                $val = ([System.BitConverter]::ToString($ha.ComputeHash($bytes))).Replace("-", "")
                $ha.Dispose()
            }
        } catch { $val = "ERROR" }
        [void]$res.Add([PSCustomObject]@{ Label = $alg; Value = $val; Display = (" [{0,-14}] | {1}" -f $alg, $val) })
    }
    return $res
}
function Get-CrtEncodeResults {
    param([string]$InputText)
    $res = New-Object System.Collections.ArrayList
    $b64Enc = try { [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($InputText)) } catch { "N/A" }
    $b64Dec = try { [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($InputText.Trim())) } catch { "(Not valid Base64)" }
    $urlEnc = try { [System.Uri]::EscapeDataString($InputText) } catch { "N/A" }
    $urlDec = try { [System.Uri]::UnescapeDataString($InputText) } catch { "N/A" }
    $hexStr = try { ([System.BitConverter]::ToString([System.Text.Encoding]::UTF8.GetBytes($InputText))).Replace("-", " ") } catch { "N/A" }
    foreach ($pair in @(@("Base64 Encode", $b64Enc), @("Base64 Decode", $b64Dec), @("URL Encode", $urlEnc), @("URL Decode", $urlDec), @("UTF-8 Hex", $hexStr))) {
        [void]$res.Add([PSCustomObject]@{ Label = $pair[0]; Value = $pair[1]; Display = (" [{0,-14}] | {1}" -f $pair[0], $pair[1]) })
    }
    return $res
}
function Show-CrtHashEncode {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $heSizes = @(@(840, 480), @(980, 560), @(1140, 660), @(1320, 760)); $heState = @{ SizeIdx = 1; Dimmed = $false; Mode = 0; IsFile = $false; Filtered = @() }
    $heForm = New-Object System.Windows.Forms.Form; $heForm.FormBorderStyle = "None"; $heForm.Size = New-Object System.Drawing.Size(980, 560); $heForm.StartPosition = "CenterScreen"; $heForm.BackColor = $bgDark; $heForm.KeyPreview = $true
    $heForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($heForm, $true, $null)
    $heForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($heState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $heForm.Close() }.GetNewClosure()); $heForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(944, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $heForm -Handles @($lblHead, $heForm); $heForm.Controls.Add($lblHead)
    $lblIn = New-Object System.Windows.Forms.Label; $lblIn.Text = if ($global:CrtLang -eq "EN") { "INPUT:" } else { "BEMENET:" }; $lblIn.Location = New-Object System.Drawing.Point(18, 56); $lblIn.Size = New-Object System.Drawing.Size(78, 24); $lblIn.TextAlign = "MiddleLeft"; $lblIn.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblIn.BackColor = $bgDark; $lblIn.ForeColor = $amber; $heForm.Controls.Add($lblIn)
    $tbIn = New-Object System.Windows.Forms.TextBox; $tbIn.Text = "Unique PowerShell Monitor"; $tbIn.Location = New-Object System.Drawing.Point(98, 56); $tbIn.Size = New-Object System.Drawing.Size(420, 24); $tbIn.BackColor = $bgDark; $tbIn.ForeColor = $amber; $tbIn.BorderStyle = "FixedSingle"; $tbIn.Font = New-Object System.Drawing.Font("Consolas", 10); $heForm.Controls.Add($tbIn)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = if ($global:CrtLang -eq "EN") { "View: Hash (Tab)" } else { "Nézet: Hash (Tab)" }; $btnMode.Size = New-Object System.Drawing.Size(196, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = $bgDark; $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($heState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $heForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(720, 56); $lblCnt.Size = New-Object System.Drawing.Size(240, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $heForm.Controls.Add($lblCnt)
    $lbHeWrap = New-Object System.Windows.Forms.Panel; $lbHeWrap.Location = New-Object System.Drawing.Point(18, 88); $lbHeWrap.Size = New-Object System.Drawing.Size(930, 396); $lbHeWrap.BackColor = $bgDark
    $lbHe = New-Object System.Windows.Forms.ListBox; $lbHe.Location = New-Object System.Drawing.Point(0, 0); $lbHe.Size = New-Object System.Drawing.Size(952, 396); $lbHe.BackColor = $bgDark; $lbHe.ForeColor = $amber; $lbHe.BorderStyle = "FixedSingle"; $lbHe.IntegralHeight = $false; $lbHe.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbHe.DrawMode = "OwnerDrawFixed"; $lbHe.ItemHeight = 22
    $lbHe.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($heState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbHeWrap.Controls.Add($lbHe); $heForm.Controls.Add($lbHeWrap)
    $heBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Copy"; Txt = "Enter Copy" }, @{ Act = "Print"; Txt = "P Print Log" }, @{ Act = "File"; Txt = "F File Hash" }, @{ Act = "Verify"; Txt = "V Verify Hash" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Copy"; Txt = "Enter Másolás" }, @{ Act = "Print"; Txt = "P Kiírás" }, @{ Act = "File"; Txt = "F Fájl Hash" }, @{ Act = "Verify"; Txt = "V Ellenőrzés" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($heState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $heForm.Controls.Add($b); $null = $heBtns.Add($b)
    }
    $applyHeCalc = {
        $svSel = $lbHe.SelectedIndex; $lbHe.BeginUpdate(); $lbHe.Items.Clear()
        if ($heState.Mode -eq 0) {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR HASH & ENCODE CRT]  |  1. VIEW: CRYPTOGRAPHIC HASH  (Enter = Copy | F = File | V = Verify | Tab = Encode)" } else { "[MONITOR HASH & ENCODE CRT]  |  1. NÉZET: KRIPTOGRÁFIAI HASH  (Enter = Másol | F = Fájl | V = Ellenőriz | Tab = Kódolás)" }
            $raw = @(Get-CrtHashResults -InputText $tbIn.Text -IsFile $heState.IsFile); $heState.Filtered = $raw
            foreach ($m in $raw) { [void]$lbHe.Items.Add($m.Display) }; $lblCnt.Text = if ($heState.IsFile) { "Source: FILE" } else { "Source: TEXT ($($tbIn.Text.Length) ch)" }
        } else {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR HASH & ENCODE CRT]  |  2. VIEW: BASE64 / URL / HEX ENCODER  (Enter = Copy | P = Print | Tab = Hash)" } else { "[MONITOR HASH & ENCODE CRT]  |  2. NÉZET: BASE64 / URL / HEX KÓDOLÓ  (Enter = Másol | P = Kiírás | Tab = Hash)" }
            $raw = @(Get-CrtEncodeResults -InputText $tbIn.Text); $heState.Filtered = $raw
            foreach ($m in $raw) { [void]$lbHe.Items.Add($m.Display) }; $lblCnt.Text = "Length: $($tbIn.Text.Length) chars"
        }
        if ($lbHe.Items.Count -gt 0) { $lbHe.SelectedIndex = [Math]::Min($lbHe.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbHe.EndUpdate()
    }.GetNewClosure()
    $execHeAct = { param([string]$Act); $sel = if ($lbHe.SelectedIndex -ge 0 -and $lbHe.SelectedIndex -lt $heState.Filtered.Count) { $heState.Filtered[$lbHe.SelectedIndex] } else { $null }; switch ($Act) {
        "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.Value; [System.Windows.Forms.Clipboard]::SetText($sel.Value); Add-CrtClipItem -Text $sel.Value -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "$($sel.Label) copied!" } else { "$($sel.Label) másolva!" } } }
        "Print" { if ($sel -and $OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $OwnerSession -Text " [$($sel.Label)] $($sel.Value)" -HexColor "#52A866"; Write-SessionPrompt -Session $OwnerSession } }
        "File" { $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.InitialDirectory = if ($OwnerSession) { $OwnerSession.CurrentDir } else { $ScriptDir }; if ($ofd.ShowDialog($heForm) -eq "OK") { $heState.Mode = 0; $heState.IsFile = $true; $tbIn.Text = $ofd.FileName; & $applyHeCalc } }
        "Verify" { if ($sel) { $exp = Show-CrtPromptBox -Title "[VERIFY HASH]" -Message (if ($global:CrtLang -eq "EN") { "Paste expected $($sel.Label) hash:" } else { "Illeszd be a várt $($sel.Label) hasht:" }) -OwnerForm $heForm; if ($exp) { $ok = ($exp.Trim().ToUpper() -eq $sel.Value.ToUpper()); $lblCnt.Text = if ($ok) { "[OK] HASH MATCH!" } else { "[ERR] MISMATCH!" } } } }
        "Exit" { $heForm.Close() }
    } }.GetNewClosure()
    $applyHeLayout = { $nw = $heSizes[$heState.SizeIdx][0]; $nh = $heSizes[$heState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$heState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$heState.SizeIdx]; $heForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $heForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $heForm.Size = New-Object System.Drawing.Size($nw, $nh); $heForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbIn.Size = New-Object System.Drawing.Size(($nw - 560), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbIn.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbHeWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbHe.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbHe.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $heBtns.Count; $i++) { $heBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $heBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $heBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $heForm.Invalidate() }.GetNewClosure()
    $switchMode = { $heState.Mode = ($heState.Mode + 1) % 2; $btnMode.Text = if ($heState.Mode -eq 0) { if ($global:CrtLang -eq "EN") { "View: Hash (Tab)" } else { "Nézet: Hash (Tab)" } } else { if ($global:CrtLang -eq "EN") { "View: Encode (Tab)" } else { "Nézet: Kódolás (Tab)" } }; & $applyHeCalc }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $heBtns) { $b.Add_Click({ & $execHeAct ([string]$this.Tag) }.GetNewClosure()) }; $tbIn.Add_TextChanged({ $heState.IsFile = (Test-Path -LiteralPath $tbIn.Text -PathType Leaf); & $applyHeCalc }.GetNewClosure()); $lbHe.Add_DoubleClick({ & $execHeAct "Copy" }.GetNewClosure())
    $navHe = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($heState.SizeIdx -lt 3) { $heState.SizeIdx++; & $applyHeLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($heState.SizeIdx -gt 0) { $heState.SizeIdx--; & $applyHeLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbHe.SelectedIndex -lt ($lbHe.Items.Count - 1)) { $lbHe.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbHe.SelectedIndex -gt 0) { $lbHe.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execHeAct "Copy"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "P" -and $s -ne $tbIn) { & $execHeAct "Print"; $e.Handled = $true } elseif ($e.KeyCode -eq "F" -and $s -ne $tbIn) { & $execHeAct "File"; $e.Handled = $true } elseif ($e.KeyCode -eq "V" -and $s -ne $tbIn) { & $execHeAct "Verify"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $heForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbIn.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbHe.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbIn.Add_KeyDown($navHe); $lbHe.Add_KeyDown($navHe)
    $heForm.Add_Deactivate({ $heState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblIn.ForeColor = $gray; $tbIn.ForeColor = $gray; $lbHe.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $heBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $heForm.Invalidate() }.GetNewClosure())
    $heForm.Add_Activated({ $heState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblIn.ForeColor = $amber; $tbIn.ForeColor = $amber; $lbHe.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $heBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $heForm.Invalidate() }.GetNewClosure())
    $syncHe = Enable-CrtChrome -TargetForm $heForm -ScrollCtrl $lbHe -OnZoomOut { if ($heState.SizeIdx -gt 0) { $heState.SizeIdx--; & $applyHeLayout } }.GetNewClosure() -OnZoomIn { if ($heState.SizeIdx -lt 3) { $heState.SizeIdx++; & $applyHeLayout } }.GetNewClosure() -GetDimmed { $heState.Dimmed }
    & $applyHeLayout; & $applyHeCalc; if ($syncHe) { & $syncHe }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $heForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($heForm)) { $script:OpenEditors.Add($heForm) }
    $heForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR HASH & ENCODE CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $heForm.Add_Shown({ $tbIn.Focus() | Out-Null }.GetNewClosure()); $heForm.Show($form)
}
function Format-CrtStructuredData {
    param([string]$RawText, [bool]$Minify = $false)
    $t = if ($RawText) { $RawText.Trim() } else { "" }
    if (-not $t) { return [PSCustomObject]@{ Kind = "EMPTY"; Valid = $false; Status = "Empty input"; Lines = @("(No data)") } }
    if ($t.StartsWith("{") -or $t.StartsWith("[")) {
        try {
            $obj = $t | ConvertFrom-Json -ErrorAction Stop
            $out = if ($Minify) { $obj | ConvertTo-Json -Depth 20 -Compress } else { $obj | ConvertTo-Json -Depth 20 }
            $lns = @($out -split "`r?`n")
            return [PSCustomObject]@{ Kind = "JSON"; Valid = $true; Status = "VALID JSON ($($lns.Count) lines)"; Lines = $lns; RawOut = $out }
        } catch {
            return [PSCustomObject]@{ Kind = "JSON (ERR)"; Valid = $false; Status = "JSON ERROR: $($_.Exception.Message)"; Lines = @($t -split "`r?`n"); RawOut = $t }
        }
    } elseif ($t.StartsWith("<")) {
        try {
            $xd = New-Object System.Xml.XmlDocument; $xd.LoadXml($t)
            if ($Minify) { $out = $xd.OuterXml } else {
                $sw = New-Object System.IO.StringWriter; $xw = New-Object System.Xml.XmlTextWriter($sw); $xw.Formatting = [System.Xml.Formatting]::Indented; $xw.Indentation = 2; $xd.Save($xw); $xw.Flush(); $out = $sw.ToString()
            }
            $lns = @($out -split "`r?`n")
            return [PSCustomObject]@{ Kind = "XML"; Valid = $true; Status = "VALID XML ($($lns.Count) lines)"; Lines = $lns; RawOut = $out }
        } catch {
            return [PSCustomObject]@{ Kind = "XML (ERR)"; Valid = $false; Status = "XML ERROR: $($_.Exception.Message)"; Lines = @($t -split "`r?`n"); RawOut = $t }
        }
    }
    $lns = @($t -split "`r?`n")
    return [PSCustomObject]@{ Kind = "TEXT"; Valid = $true; Status = "PLAIN TEXT ($($lns.Count) lines)"; Lines = $lns; RawOut = $t }
}
function Show-CrtDataInspector {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $dtSizes = @(@(860, 520), @(1000, 620), @(1180, 740), @(1360, 840)); $dtState = @{ SizeIdx = 1; Dimmed = $false; Minify = $false; SrcName = "Sample"; RawSrc = '{"app":"Unique PowerShell Monitor","version":"v57","bilingual":["EN","HU"],"crt":{"amber":"#D98A00","dark":"#0D1117"}}'; LastOut = "" }
    $dtForm = New-Object System.Windows.Forms.Form; $dtForm.FormBorderStyle = "None"; $dtForm.Size = New-Object System.Drawing.Size(1000, 620); $dtForm.StartPosition = "CenterScreen"; $dtForm.BackColor = $bgDark; $dtForm.KeyPreview = $true
    $dtForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($dtForm, $true, $null)
    $dtForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($dtState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $dtForm.Close() }.GetNewClosure()); $dtForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(964, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $dtForm -Handles @($lblHead, $dtForm); $dtForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $dtForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $dtForm.Controls.Add($tbSearch)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = if ($global:CrtLang -eq "EN") { "Format: Pretty (Tab)" } else { "Formátum: Szép (Tab)" }; $btnMode.Size = New-Object System.Drawing.Size(196, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = $bgDark; $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($dtState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $dtForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(720, 56); $lblCnt.Size = New-Object System.Drawing.Size(260, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $dtForm.Controls.Add($lblCnt)
    $lbDtWrap = New-Object System.Windows.Forms.Panel; $lbDtWrap.Location = New-Object System.Drawing.Point(18, 88); $lbDtWrap.Size = New-Object System.Drawing.Size(950, 462); $lbDtWrap.BackColor = $bgDark
    $lbDt = New-Object System.Windows.Forms.ListBox; $lbDt.Location = New-Object System.Drawing.Point(0, 0); $lbDt.Size = New-Object System.Drawing.Size(972, 462); $lbDt.BackColor = $bgDark; $lbDt.ForeColor = $amber; $lbDt.BorderStyle = "FixedSingle"; $lbDt.IntegralHeight = $false; $lbDt.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbDt.DrawMode = "OwnerDrawFixed"; $lbDt.ItemHeight = 22
    $lbDt.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($dtState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbDtWrap.Controls.Add($lbDt); $dtForm.Controls.Add($lbDtWrap)
    $dtBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "CopyOut"; Txt = "Enter Copy All" }, @{ Act = "Paste"; Txt = "V Paste Clip" }, @{ Act = "File"; Txt = "F Load File" }, @{ Act = "Print"; Txt = "P Print Log" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "CopyOut"; Txt = "Enter Másolás" }, @{ Act = "Paste"; Txt = "V Vágólapról" }, @{ Act = "File"; Txt = "F Fájl nyit" }, @{ Act = "Print"; Txt = "P Kiírás" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($dtState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $dtForm.Controls.Add($b); $null = $dtBtns.Add($b)
    }
    $applyDtView = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbDt.SelectedIndex; $lbDt.BeginUpdate(); $lbDt.Items.Clear()
        $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR DATA INSPECTOR CRT]  |  [$($dtState.SrcName)]  (V = Paste | F = File | Enter = Copy | Tab = Pretty/Minify)" } else { "[MONITOR DATA INSPECTOR CRT]  |  [$($dtState.SrcName)]  (V = Beilleszt | F = Fájl | Enter = Másol | Tab = Szép/Tömör)" }
        $parsed = Format-CrtStructuredData -RawText $dtState.RawSrc -Minify $dtState.Minify
        $dtState.LastOut = $parsed.RawOut
        $lnNo = 0
        foreach ($ln in $parsed.Lines) {
            $lnNo++
            if (-not $q -or $ln.ToLower().Contains($q)) { [void]$lbDt.Items.Add((" {0,4} | {1}" -f $lnNo, $ln)) }
        }
        $lblCnt.Text = $parsed.Status
        if ($lbDt.Items.Count -gt 0) { $lbDt.SelectedIndex = [Math]::Min($lbDt.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbDt.EndUpdate()
    }.GetNewClosure()
    $execDtAct = { param([string]$Act); switch ($Act) {
        "CopyOut" { if ($dtState.LastOut) { $script:LastSeenWinClip = $dtState.LastOut; [System.Windows.Forms.Clipboard]::SetText($dtState.LastOut); Add-CrtClipItem -Text $dtState.LastOut -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Formatted output copied!" } else { "Formázott kimenet másolva!" } } }
        "Paste" { try { $cl = [System.Windows.Forms.Clipboard]::GetText(); if ($cl) { $dtState.RawSrc = $cl; $dtState.SrcName = "Clipboard"; & $applyDtView } } catch {} }
        "File" { $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.Filter = "JSON/XML/Config (*.json;*.xml;*.config;*.txt)|*.json;*.xml;*.config;*.txt|All files (*.*)|*.*"; $ofd.InitialDirectory = if ($OwnerSession) { $OwnerSession.CurrentDir } else { $ScriptDir }; if ($ofd.ShowDialog($dtForm) -eq "OK") { $dtState.RawSrc = [System.IO.File]::ReadAllText($ofd.FileName); $dtState.SrcName = [System.IO.Path]::GetFileName($ofd.FileName); & $applyDtView } }
        "Print" { if ($dtState.LastOut -and $OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $OwnerSession -Text "--- [DATA INSPECTOR OUTPUT] ---" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text $dtState.LastOut -HexColor "#52A866"; Write-SessionPrompt -Session $OwnerSession } }
        "Exit" { $dtForm.Close() }
    } }.GetNewClosure()
    $applyDtLayout = { $nw = $dtSizes[$dtState.SizeIdx][0]; $nh = $dtSizes[$dtState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$dtState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$dtState.SizeIdx]; $dtForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $dtForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $dtForm.Size = New-Object System.Drawing.Size($nw, $nh); $dtForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 580), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbDtWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbDt.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbDt.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $dtBtns.Count; $i++) { $dtBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $dtBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $dtBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $dtForm.Invalidate() }.GetNewClosure()
    $switchMode = { $dtState.Minify = -not $dtState.Minify; $btnMode.Text = if (-not $dtState.Minify) { if ($global:CrtLang -eq "EN") { "Format: Pretty (Tab)" } else { "Formátum: Szép (Tab)" } } else { if ($global:CrtLang -eq "EN") { "Format: Minify (Tab)" } else { "Formátum: Tömör (Tab)" } }; & $applyDtView }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $dtBtns) { $b.Add_Click({ & $execDtAct ([string]$this.Tag) }.GetNewClosure()) }; $tbSearch.Add_TextChanged({ & $applyDtView }.GetNewClosure()); $lbDt.Add_DoubleClick({ & $execDtAct "CopyOut" }.GetNewClosure())
    $navDt = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($dtState.SizeIdx -lt 3) { $dtState.SizeIdx++; & $applyDtLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($dtState.SizeIdx -gt 0) { $dtState.SizeIdx--; & $applyDtLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbDt.SelectedIndex -lt ($lbDt.Items.Count - 1)) { $lbDt.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbDt.SelectedIndex -gt 0) { $lbDt.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execDtAct "CopyOut"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "V" -and $s -ne $tbSearch) { & $execDtAct "Paste"; $e.Handled = $true } elseif ($e.KeyCode -eq "F" -and $s -ne $tbSearch) { & $execDtAct "File"; $e.Handled = $true } elseif ($e.KeyCode -eq "P" -and $s -ne $tbSearch) { & $execDtAct "Print"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $dtForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbDt.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navDt); $lbDt.Add_KeyDown($navDt)
    $dtForm.Add_Deactivate({ $dtState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbDt.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $dtBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $dtForm.Invalidate() }.GetNewClosure())
    $dtForm.Add_Activated({ $dtState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbDt.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $dtBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $dtForm.Invalidate() }.GetNewClosure())
    $syncDt = Enable-CrtChrome -TargetForm $dtForm -ScrollCtrl $lbDt -OnZoomOut { if ($dtState.SizeIdx -gt 0) { $dtState.SizeIdx--; & $applyDtLayout } }.GetNewClosure() -OnZoomIn { if ($dtState.SizeIdx -lt 3) { $dtState.SizeIdx++; & $applyDtLayout } }.GetNewClosure() -GetDimmed { $dtState.Dimmed }
    & $applyDtLayout; & $applyDtView; if ($syncDt) { & $syncDt }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $dtForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($dtForm)) { $script:OpenEditors.Add($dtForm) }
    $dtForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR DATA INSPECTOR CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $dtForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $dtForm.Show($form)
}
function Compare-CrtTextFiles {
    param([string[]]$LinesA, [string[]]$LinesB, [bool]$OnlyDiff = $true)
    $res = New-Object System.Collections.ArrayList
    $diffs = Compare-Object -ReferenceObject @($LinesA) -DifferenceObject @($LinesB) -IncludeEqual:(-not $OnlyDiff) -ErrorAction SilentlyContinue
    $diffCnt = 0
    foreach ($d in $diffs) {
        $ind = switch ($d.SideIndicator) { "<=" { $diffCnt++; "[- A]" } "=>" { $diffCnt++; "[+ B]" } default { "[ == ]" } }
        [void]$res.Add([PSCustomObject]@{ Side = $d.SideIndicator; Text = [string]$d.InputObject; Display = (" {0} | {1}" -f $ind, [string]$d.InputObject) })
    }
    return [PSCustomObject]@{ Items = $res; DiffCount = $diffCnt }
}
function Show-CrtDiff {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $dfSizes = @(@(860, 520), @(1000, 620), @(1180, 740), @(1360, 840)); $dfState = @{ SizeIdx = 1; Dimmed = $false; OnlyDiff = $true; NameA = "Sample_A"; NameB = "Sample_B"; LinesA = @("version=v57", "lang=EN", "theme=amber"); LinesB = @("version=v58", "lang=EN", "theme=amber", "module=DIFF"); Filtered = @() }
    $dfForm = New-Object System.Windows.Forms.Form; $dfForm.FormBorderStyle = "None"; $dfForm.Size = New-Object System.Drawing.Size(1000, 620); $dfForm.StartPosition = "CenterScreen"; $dfForm.BackColor = $bgDark; $dfForm.KeyPreview = $true
    $dfForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($dfForm, $true, $null)
    $dfForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($dfState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $dfForm.Close() }.GetNewClosure()); $dfForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(964, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $dfForm -Handles @($lblHead, $dfForm); $dfForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $dfForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $dfForm.Controls.Add($tbSearch)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = if ($global:CrtLang -eq "EN") { "View: Diff Only (Tab)" } else { "Nézet: Eltérések (Tab)" }; $btnMode.Size = New-Object System.Drawing.Size(206, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = $bgDark; $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($dfState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $dfForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(730, 56); $lblCnt.Size = New-Object System.Drawing.Size(250, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $dfForm.Controls.Add($lblCnt)
    $lbDfWrap = New-Object System.Windows.Forms.Panel; $lbDfWrap.Location = New-Object System.Drawing.Point(18, 88); $lbDfWrap.Size = New-Object System.Drawing.Size(950, 462); $lbDfWrap.BackColor = $bgDark
    $lbDf = New-Object System.Windows.Forms.ListBox; $lbDf.Location = New-Object System.Drawing.Point(0, 0); $lbDf.Size = New-Object System.Drawing.Size(972, 462); $lbDf.BackColor = $bgDark; $lbDf.ForeColor = $amber; $lbDf.BorderStyle = "FixedSingle"; $lbDf.IntegralHeight = $false; $lbDf.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbDf.DrawMode = "OwnerDrawFixed"; $lbDf.ItemHeight = 22
    $lbDf.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($dfState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbDfWrap.Controls.Add($lbDf); $dfForm.Controls.Add($lbDfWrap)
    $dfBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "LoadA"; Txt = "A Load File A" }, @{ Act = "LoadB"; Txt = "B Load File B" }, @{ Act = "Copy"; Txt = "Enter Copy Diff" }, @{ Act = "Print"; Txt = "P Print Log" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "LoadA"; Txt = "A Fájl A nyit" }, @{ Act = "LoadB"; Txt = "B Fájl B nyit" }, @{ Act = "Copy"; Txt = "Enter Másolás" }, @{ Act = "Print"; Txt = "P Kiírás" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($dfState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $dfForm.Controls.Add($b); $null = $dfBtns.Add($b)
    }
    $applyDfView = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbDf.SelectedIndex; $lbDf.BeginUpdate(); $lbDf.Items.Clear()
        $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR TEXT DIFF CRT]  |  [$($dfState.NameA)] vs [$($dfState.NameB)]  (A = File A | B = File B | Tab = Mode)" } else { "[MONITOR TEXT DIFF CRT]  |  [$($dfState.NameA)] vs [$($dfState.NameB)]  (A = Fájl A | B = Fájl B | Tab = Nézet)" }
        $cmp = Compare-CrtTextFiles -LinesA $dfState.LinesA -LinesB $dfState.LinesB -OnlyDiff $dfState.OnlyDiff
        $matched = @($cmp.Items | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $dfState.Filtered = $matched
        foreach ($m in $matched) { [void]$lbDf.Items.Add($m.Display) }
        $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Diffs: $($cmp.DiffCount) | Shown: $($matched.Count)" } else { "Eltérések: $($cmp.DiffCount) | Lista: $($matched.Count)" }
        if ($lbDf.Items.Count -gt 0) { $lbDf.SelectedIndex = [Math]::Min($lbDf.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbDf.EndUpdate()
    }.GetNewClosure()
    $execDfAct = { param([string]$Act); switch ($Act) {
        "LoadA" { $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.InitialDirectory = if ($OwnerSession) { $OwnerSession.CurrentDir } else { $ScriptDir }; if ($ofd.ShowDialog($dfForm) -eq "OK") { $dfState.NameA = [System.IO.Path]::GetFileName($ofd.FileName); $dfState.LinesA = [System.IO.File]::ReadAllLines($ofd.FileName); & $applyDfView } }
        "LoadB" { $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.InitialDirectory = if ($OwnerSession) { $OwnerSession.CurrentDir } else { $ScriptDir }; if ($ofd.ShowDialog($dfForm) -eq "OK") { $dfState.NameB = [System.IO.Path]::GetFileName($ofd.FileName); $dfState.LinesB = [System.IO.File]::ReadAllLines($ofd.FileName); & $applyDfView } }
        "Copy" { if ($dfState.Filtered.Count -gt 0) { $txtOut = ($dfState.Filtered | ForEach-Object { $_.Display }) -join "`r`n"; $script:LastSeenWinClip = $txtOut; [System.Windows.Forms.Clipboard]::SetText($txtOut); Add-CrtClipItem -Text $txtOut -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Diff copied!" } else { "Eltérések másolva!" } } }
        "Print" { if ($dfState.Filtered.Count -gt 0 -and $OwnerSession) { $txtOut = ($dfState.Filtered | ForEach-Object { $_.Display }) -join "`r`n"; $OwnerSession.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $OwnerSession -Text "--- [DIFF: $($dfState.NameA) vs $($dfState.NameB)] ---" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text $txtOut -HexColor "#52A866"; Write-SessionPrompt -Session $OwnerSession } }
        "Exit" { $dfForm.Close() }
    } }.GetNewClosure()
    $applyDfLayout = { $nw = $dfSizes[$dfState.SizeIdx][0]; $nh = $dfSizes[$dfState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$dfState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$dfState.SizeIdx]; $dfForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $dfForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $dfForm.Size = New-Object System.Drawing.Size($nw, $nh); $dfForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 580), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbDfWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbDf.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbDf.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $dfBtns.Count; $i++) { $dfBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $dfBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $dfBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $dfForm.Invalidate() }.GetNewClosure()
    $switchMode = { $dfState.OnlyDiff = -not $dfState.OnlyDiff; $btnMode.Text = if ($dfState.OnlyDiff) { if ($global:CrtLang -eq "EN") { "View: Diff Only (Tab)" } else { "Nézet: Eltérések (Tab)" } } else { if ($global:CrtLang -eq "EN") { "View: All Lines (Tab)" } else { "Nézet: Minden sor (Tab)" } }; & $applyDfView }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $dfBtns) { $b.Add_Click({ & $execDfAct ([string]$this.Tag) }.GetNewClosure()) }; $tbSearch.Add_TextChanged({ & $applyDfView }.GetNewClosure()); $lbDf.Add_DoubleClick({ & $execDfAct "Copy" }.GetNewClosure())
    $navDf = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($dfState.SizeIdx -lt 3) { $dfState.SizeIdx++; & $applyDfLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($dfState.SizeIdx -gt 0) { $dfState.SizeIdx--; & $applyDfLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbDf.SelectedIndex -lt ($lbDf.Items.Count - 1)) { $lbDf.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbDf.SelectedIndex -gt 0) { $lbDf.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execDfAct "Copy"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "A" -and $s -ne $tbSearch) { & $execDfAct "LoadA"; $e.Handled = $true } elseif ($e.KeyCode -eq "B" -and $s -ne $tbSearch) { & $execDfAct "LoadB"; $e.Handled = $true } elseif ($e.KeyCode -eq "P" -and $s -ne $tbSearch) { & $execDfAct "Print"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $dfForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbDf.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navDf); $lbDf.Add_KeyDown($navDf)
    $dfForm.Add_Deactivate({ $dfState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbDf.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $dfBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $dfForm.Invalidate() }.GetNewClosure())
    $dfForm.Add_Activated({ $dfState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbDf.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $dfBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $dfForm.Invalidate() }.GetNewClosure())
    $syncDf = Enable-CrtChrome -TargetForm $dfForm -ScrollCtrl $lbDf -OnZoomOut { if ($dfState.SizeIdx -gt 0) { $dfState.SizeIdx--; & $applyDfLayout } }.GetNewClosure() -OnZoomIn { if ($dfState.SizeIdx -lt 3) { $dfState.SizeIdx++; & $applyDfLayout } }.GetNewClosure() -GetDimmed { $dfState.Dimmed }
    & $applyDfLayout; & $applyDfView; if ($syncDf) { & $syncDf }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $dfForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($dfForm)) { $script:OpenEditors.Add($dfForm) }
    $dfForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR TEXT DIFF CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $dfForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $dfForm.Show($form)
}
function Get-CrtRegexPresets {
    return @(
        [PSCustomObject]@{ Name = "IPv4 Address"; Pattern = '\b(?:(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\.){3}(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\b'; Display = ' [IPv4 Address   ] | \b(?:(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\.){3}(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\b' },
        [PSCustomObject]@{ Name = "Email Address"; Pattern = '[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}'; Display = ' [Email Address  ] | [a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}' },
        [PSCustomObject]@{ Name = "HTTP/HTTPS URL"; Pattern = 'https?://[^\s"''<>]+'; Display = ' [HTTP/HTTPS URL ] | https?://[^\s"''<>]+' },
        [PSCustomObject]@{ Name = "ISO Date"; Pattern = '\b\d{4}-\d{2}-\d{2}\b'; Display = ' [ISO Date       ] | \b\d{4}-\d{2}-\d{2}\b' },
        [PSCustomObject]@{ Name = "Hex Color"; Pattern = '#(?:[0-9a-fA-F]{3}){1,2}\b'; Display = ' [Hex Color      ] | #(?:[0-9a-fA-F]{3}){1,2}\b' },
        [PSCustomObject]@{ Name = "GUID / UUID"; Pattern = '\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b'; Display = ' [GUID / UUID    ] | \b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b' },
        [PSCustomObject]@{ Name = "Windows Path"; Pattern = '[a-zA-Z]:\\(?:[^\\/:*?"<>|\r\n]+\\)*[^\\/:*?"<>|\r\n]*'; Display = ' [Windows Path   ] | [a-zA-Z]:\\(?:[^\\/:*?"<>|\r\n]+\\)*[^\\/:*?"<>|\r\n]*' }
    )
}
function Test-CrtRegexPattern {
    param([string]$Pattern, [string]$SourceText)
    $res = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Pattern)) { return [PSCustomObject]@{ Valid = $false; Status = "Empty pattern"; Items = $res } }
    try {
        $rx = [regex]::new($Pattern, [System.Text.RegularExpressions.RegexOptions]::Multiline)
        $ms = $rx.Matches($SourceText)
        $idx = 0
        foreach ($m in $ms) { $idx++; [void]$res.Add([PSCustomObject]@{ Index = $idx; Value = $m.Value; Pos = $m.Index; Display = (" [#{0,-3}] [Pos:{1,-5}] | {2}" -f $idx, $m.Index, $m.Value) }) }
        return [PSCustomObject]@{ Valid = $true; Status = "Matches: $($res.Count)"; Items = $res }
    } catch { return [PSCustomObject]@{ Valid = $false; Status = "REGEX ERR: $($_.Exception.Message)"; Items = $res } }
}
function Show-CrtRegexLab {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $rxSizes = @(@(860, 520), @(1000, 620), @(1180, 740), @(1360, 840)); $rxState = @{ SizeIdx = 1; Dimmed = $false; Mode = 0; SrcName = "Sample"; RawSrc = "Server 192.168.1.10 (admin@example.com) -> https://github.com on 2026-12-03 #D98A00"; Filtered = @() }
    $rxForm = New-Object System.Windows.Forms.Form; $rxForm.FormBorderStyle = "None"; $rxForm.Size = New-Object System.Drawing.Size(1000, 620); $rxForm.StartPosition = "CenterScreen"; $rxForm.BackColor = $bgDark; $rxForm.KeyPreview = $true
    $rxForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($rxForm, $true, $null)
    $rxForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($rxState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $rxForm.Close() }.GetNewClosure()); $rxForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(964, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $rxForm -Handles @($lblHead, $rxForm); $rxForm.Controls.Add($lblHead)
    $lblPat = New-Object System.Windows.Forms.Label; $lblPat.Text = if ($global:CrtLang -eq "EN") { "PATTERN:" } else { "MINTA:" }; $lblPat.Location = New-Object System.Drawing.Point(18, 56); $lblPat.Size = New-Object System.Drawing.Size(78, 24); $lblPat.TextAlign = "MiddleLeft"; $lblPat.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblPat.BackColor = $bgDark; $lblPat.ForeColor = $amber; $rxForm.Controls.Add($lblPat)
    $tbPat = New-Object System.Windows.Forms.TextBox; $tbPat.Text = '\b(?:(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\.){3}(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\b'; $tbPat.Location = New-Object System.Drawing.Point(98, 56); $tbPat.Size = New-Object System.Drawing.Size(420, 24); $tbPat.BackColor = $bgDark; $tbPat.ForeColor = $amber; $tbPat.BorderStyle = "FixedSingle"; $tbPat.Font = New-Object System.Drawing.Font("Consolas", 10); $rxForm.Controls.Add($tbPat)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = if ($global:CrtLang -eq "EN") { "View: Matches (Tab)" } else { "Nézet: Találatok (Tab)" }; $btnMode.Size = New-Object System.Drawing.Size(206, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = $bgDark; $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($rxState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $rxForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(730, 56); $lblCnt.Size = New-Object System.Drawing.Size(250, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $rxForm.Controls.Add($lblCnt)
    $lbRxWrap = New-Object System.Windows.Forms.Panel; $lbRxWrap.Location = New-Object System.Drawing.Point(18, 88); $lbRxWrap.Size = New-Object System.Drawing.Size(950, 462); $lbRxWrap.BackColor = $bgDark
    $lbRx = New-Object System.Windows.Forms.ListBox; $lbRx.Location = New-Object System.Drawing.Point(0, 0); $lbRx.Size = New-Object System.Drawing.Size(972, 462); $lbRx.BackColor = $bgDark; $lbRx.ForeColor = $amber; $lbRx.BorderStyle = "FixedSingle"; $lbRx.IntegralHeight = $false; $lbRx.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbRx.DrawMode = "OwnerDrawFixed"; $lbRx.ItemHeight = 22
    $lbRx.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($rxState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbRxWrap.Controls.Add($lbRx); $rxForm.Controls.Add($lbRxWrap)
    $rxBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Use"; Txt = "Enter Copy/Use" }, @{ Act = "Paste"; Txt = "V Paste Text" }, @{ Act = "File"; Txt = "F Load File" }, @{ Act = "CopyAll"; Txt = "A Copy All" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Use"; Txt = "Enter Másol/Használ" }, @{ Act = "Paste"; Txt = "V Vágólapról" }, @{ Act = "File"; Txt = "F Fájl nyit" }, @{ Act = "CopyAll"; Txt = "A Összes másol" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($rxState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $rxForm.Controls.Add($b); $null = $rxBtns.Add($b)
    }
    $applyRxView = {
        $svSel = $lbRx.SelectedIndex; $lbRx.BeginUpdate(); $lbRx.Items.Clear()
        if ($rxState.Mode -eq 0) {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR REGEX LAB CRT]  |  [$($rxState.SrcName)]  (V = Paste Text | F = File | Enter = Copy Match | Tab = Presets)" } else { "[MONITOR REGEX LAB CRT]  |  [$($rxState.SrcName)]  (V = Szöveg | F = Fájl | Enter = Találat másol | Tab = Minták)" }
            $res = Test-CrtRegexPattern -Pattern $tbPat.Text -SourceText $rxState.RawSrc; $rxState.Filtered = @($res.Items)
            foreach ($m in $rxState.Filtered) { [void]$lbRx.Items.Add($m.Display) }; $lblCnt.Text = $res.Status
        } else {
            $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR REGEX LAB CRT]  |  BUILT-IN PATTERN PRESETS  (Enter = Load Pattern into Tester | Tab = Back)" } else { "[MONITOR REGEX LAB CRT]  |  BEÉPÍTETT REGEX MINTA-KÖNYVTÁR  (Enter = Minta betöltése | Tab = Vissza)" }
            $prs = @(Get-CrtRegexPresets); $rxState.Filtered = $prs
            foreach ($pItem in $prs) { [void]$lbRx.Items.Add($pItem.Display) }; $lblCnt.Text = "Presets: $($prs.Count)"
        }
        if ($lbRx.Items.Count -gt 0) { $lbRx.SelectedIndex = [Math]::Min($lbRx.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbRx.EndUpdate()
    }.GetNewClosure()
    $execRxAct = { param([string]$Act); $sel = if ($lbRx.SelectedIndex -ge 0 -and $lbRx.SelectedIndex -lt $rxState.Filtered.Count) { $rxState.Filtered[$lbRx.SelectedIndex] } else { $null }; switch ($Act) {
        "Use" { if ($sel) { if ($rxState.Mode -eq 1) { $tbPat.Text = $sel.Pattern; $rxState.Mode = 0; $btnMode.Text = if ($global:CrtLang -eq "EN") { "View: Matches (Tab)" } else { "Nézet: Találatok (Tab)" }; & $applyRxView } else { $script:LastSeenWinClip = $sel.Value; [System.Windows.Forms.Clipboard]::SetText($sel.Value); Add-CrtClipItem -Text $sel.Value -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Match copied!" } else { "Találat másolva!" } } } }
        "Paste" { try { $cl = [System.Windows.Forms.Clipboard]::GetText(); if ($cl) { $rxState.RawSrc = $cl; $rxState.SrcName = "Clipboard"; $rxState.Mode = 0; & $applyRxView } } catch {} }
        "File" { $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.InitialDirectory = if ($OwnerSession) { $OwnerSession.CurrentDir } else { $ScriptDir }; if ($ofd.ShowDialog($rxForm) -eq "OK") { $rxState.RawSrc = [System.IO.File]::ReadAllText($ofd.FileName); $rxState.SrcName = [System.IO.Path]::GetFileName($ofd.FileName); $rxState.Mode = 0; & $applyRxView } }
        "CopyAll" { if ($rxState.Mode -eq 0 -and $rxState.Filtered.Count -gt 0) { $allTxt = ($rxState.Filtered | ForEach-Object { $_.Value }) -join "`r`n"; $script:LastSeenWinClip = $allTxt; [System.Windows.Forms.Clipboard]::SetText($allTxt); Add-CrtClipItem -Text $allTxt -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "All $($rxState.Filtered.Count) copied!" } else { "Mind ($($rxState.Filtered.Count)) másolva!" } } }
        "Exit" { $rxForm.Close() }
    } }.GetNewClosure()
    $applyRxLayout = { $nw = $rxSizes[$rxState.SizeIdx][0]; $nh = $rxSizes[$rxState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$rxState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$rxState.SizeIdx]; $rxForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $rxForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $rxForm.Size = New-Object System.Drawing.Size($nw, $nh); $rxForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbPat.Size = New-Object System.Drawing.Size(($nw - 580), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbPat.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbRxWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbRx.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbRx.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $rxBtns.Count; $i++) { $rxBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $rxBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $rxBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $rxForm.Invalidate() }.GetNewClosure()
    $switchMode = { $rxState.Mode = ($rxState.Mode + 1) % 2; $btnMode.Text = if ($rxState.Mode -eq 0) { if ($global:CrtLang -eq "EN") { "View: Matches (Tab)" } else { "Nézet: Találatok (Tab)" } } else { if ($global:CrtLang -eq "EN") { "View: Presets (Tab)" } else { "Nézet: Minták (Tab)" } }; $lbRx.SelectedIndex = -1; & $applyRxView }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $rxBtns) { $b.Add_Click({ & $execRxAct ([string]$this.Tag) }.GetNewClosure()) }; $tbPat.Add_TextChanged({ if ($rxState.Mode -eq 0) { & $applyRxView } }.GetNewClosure()); $lbRx.Add_DoubleClick({ & $execRxAct "Use" }.GetNewClosure())
    $navRx = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($rxState.SizeIdx -lt 3) { $rxState.SizeIdx++; & $applyRxLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($rxState.SizeIdx -gt 0) { $rxState.SizeIdx--; & $applyRxLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbRx.SelectedIndex -lt ($lbRx.Items.Count - 1)) { $lbRx.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbRx.SelectedIndex -gt 0) { $lbRx.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execRxAct "Use"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "V" -and $s -ne $tbPat) { & $execRxAct "Paste"; $e.Handled = $true } elseif ($e.KeyCode -eq "F" -and $s -ne $tbPat) { & $execRxAct "File"; $e.Handled = $true } elseif ($e.KeyCode -eq "A" -and $s -ne $tbPat) { & $execRxAct "CopyAll"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $rxForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbPat.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbRx.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbPat.Add_KeyDown($navRx); $lbRx.Add_KeyDown($navRx)
    $rxForm.Add_Deactivate({ $rxState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblPat.ForeColor = $gray; $tbPat.ForeColor = $gray; $lbRx.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $rxBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $rxForm.Invalidate() }.GetNewClosure())
    $rxForm.Add_Activated({ $rxState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblPat.ForeColor = $amber; $tbPat.ForeColor = $amber; $lbRx.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $rxBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $rxForm.Invalidate() }.GetNewClosure())
    $syncRx = Enable-CrtChrome -TargetForm $rxForm -ScrollCtrl $lbRx -OnZoomOut { if ($rxState.SizeIdx -gt 0) { $rxState.SizeIdx--; & $applyRxLayout } }.GetNewClosure() -OnZoomIn { if ($rxState.SizeIdx -lt 3) { $rxState.SizeIdx++; & $applyRxLayout } }.GetNewClosure() -GetDimmed { $rxState.Dimmed }
    & $applyRxLayout; & $applyRxView; if ($syncRx) { & $syncRx }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $rxForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($rxForm)) { $script:OpenEditors.Add($rxForm) }
    $rxForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR REGEX LAB CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $rxForm.Add_Shown({ $tbPat.Focus() | Out-Null }.GetNewClosure()); $rxForm.Show($form)
}
function Get-CrtFullReport {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $cpu = (Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1).Name
    $ramTot = if ($cs) { [Math]::Round($cs.TotalPhysicalMemory / 1GB, 2) } else { 0 }
    $ramFree = if ($os) { [Math]::Round($os.FreePhysicalMemory / 1MB, 2) } else { 0 }
    $drv = Get-PSDrive C -ErrorAction SilentlyContinue
    $cFree = if ($drv) { [Math]::Round($drv.Free / 1GB, 2) } else { 0 }
    $ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    return @(
        "================================================================================",
        " UNIQUE POWERSHELL MONITOR (v60) - SYSTEM & WORKSPACE DIAGNOSTIC REPORT",
        " Generated: $ts  |  Language: $global:CrtLang  |  Tabs Open: $($script:Sessions.Count)",
        "================================================================================",
        " [SYSTEM]   Host: $env:COMPUTERNAME  |  User: $env:USERNAME  |  OS: $($os.Caption)",
        " [HARDWARE] CPU : $cpu",
        " [MEMORY]   RAM : $ramFree GB Free / $ramTot GB Total  |  Drive C: $cFree GB Free",
        " [RUNTIME]  PS  : $($PSVersionTable.PSVersion)  |  Root: $ScriptDir",
        " [MODULES]  21 Built-in CRT Modules Active (v60 Milestone Release):",
        "            CLIP | BM | MC | WATCH | LOGS | SNIP | SCHED | JOBS | ALIAS | ENV",
        "            WIN | PROC | NET | SYS | HELP | SCROLL | CALC | HASH | DATA | DIFF | REGEX | REPORT",
        " [STATE]    Custom Aliases: $($global:CrtAliases.Count)  |  Active Timers: $($global:CrtSchedTasks.Count)  |  Bg Jobs: $($global:CrtJobs.Count)",
        "================================================================================"
    )
}
function Show-CrtReport {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $rpSizes = @(@(860, 500), @(1000, 580), @(1180, 700), @(1360, 800)); $rpState = @{ SizeIdx = 1; Dimmed = $false; Lines = @() }
    $rpForm = New-Object System.Windows.Forms.Form; $rpForm.FormBorderStyle = "None"; $rpForm.Size = New-Object System.Drawing.Size(1000, 580); $rpForm.StartPosition = "CenterScreen"; $rpForm.BackColor = $bgDark; $rpForm.KeyPreview = $true
    $rpForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($rpForm, $true, $null)
    $rpForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($rpState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $rpForm.Close() }.GetNewClosure()); $rpForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(964, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $rpForm -Handles @($lblHead, $rpForm); $rpForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $rpForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(560, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $rpForm.Controls.Add($tbSearch)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(670, 56); $lblCnt.Size = New-Object System.Drawing.Size(310, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $rpForm.Controls.Add($lblCnt)
    $lbRpWrap = New-Object System.Windows.Forms.Panel; $lbRpWrap.Location = New-Object System.Drawing.Point(18, 88); $lbRpWrap.Size = New-Object System.Drawing.Size(950, 420); $lbRpWrap.BackColor = $bgDark
    $lbRp = New-Object System.Windows.Forms.ListBox; $lbRp.Location = New-Object System.Drawing.Point(0, 0); $lbRp.Size = New-Object System.Drawing.Size(972, 420); $lbRp.BackColor = $bgDark; $lbRp.ForeColor = $amber; $lbRp.BorderStyle = "FixedSingle"; $lbRp.IntegralHeight = $false; $lbRp.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbRp.DrawMode = "OwnerDrawFixed"; $lbRp.ItemHeight = 22
    $lbRp.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($rpState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbRpWrap.Controls.Add($lbRp); $rpForm.Controls.Add($lbRpWrap)
    $rpBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Copy"; Txt = "Enter Copy All" }, @{ Act = "Save"; Txt = "S Save Report" }, @{ Act = "Print"; Txt = "P Print Log" }, @{ Act = "Refresh"; Txt = "F5 Refresh" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Copy"; Txt = "Enter Másolás" }, @{ Act = "Save"; Txt = "S Mentés fájlba" }, @{ Act = "Print"; Txt = "P Kiírás" }, @{ Act = "Refresh"; Txt = "F5 Frissítés" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($rpState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $rpForm.Controls.Add($b); $null = $rpBtns.Add($b)
    }
    $applyRpView = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbRp.SelectedIndex; $lbRp.BeginUpdate(); $lbRp.Items.Clear()
        $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR SYSTEM REPORT CRT]  |  v60 DIAGNOSTIC SNAPSHOT  (Enter = Copy | S = Save TXT/MD | P = Print)" } else { "[MONITOR SYSTEM REPORT CRT]  |  v60 RENDSZER- & ÁLLAPOTJELENTÉS  (Enter = Másol | S = Mentés | P = Kiírás)" }
        $raw = @(Get-CrtFullReport); $rpState.Lines = $raw
        foreach ($ln in $raw) { if (-not $q -or $ln.ToLower().Contains($q)) { [void]$lbRp.Items.Add($ln) } }
        $lblCnt.Text = "Version: v60 | Lines: $($lbRp.Items.Count)"
        if ($lbRp.Items.Count -gt 0) { $lbRp.SelectedIndex = [Math]::Min($lbRp.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbRp.EndUpdate()
    }.GetNewClosure()
    $execRpAct = { param([string]$Act); $allTxt = $rpState.Lines -join "`r`n"; switch ($Act) {
        "Copy" { $script:LastSeenWinClip = $allTxt; [System.Windows.Forms.Clipboard]::SetText($allTxt); Add-CrtClipItem -Text $allTxt -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Report copied!" } else { "Jelentés másolva!" } }
        "Save" { $sfd = New-Object System.Windows.Forms.SaveFileDialog; $sfd.Filter = "Text Report (*.txt)|*.txt|Markdown (*.md)|*.md"; $sfd.FileName = "Monitor_v60_Report_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"; $sfd.InitialDirectory = $ScriptDir; if ($sfd.ShowDialog($rpForm) -eq "OK") { [System.IO.File]::WriteAllText($sfd.FileName, $allTxt, (New-Object System.Text.UTF8Encoding($true))); $lblCnt.Text = "Saved: $([System.IO.Path]::GetFileName($sfd.FileName))" } }
        "Print" { if ($OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); foreach ($l in $rpState.Lines) { Write-SessionLog -Session $OwnerSession -Text $l -HexColor "#D98A00" }; Write-SessionPrompt -Session $OwnerSession } }
        "Refresh" { & $applyRpView }
        "Exit" { $rpForm.Close() }
    } }.GetNewClosure()
    $applyRpLayout = { $nw = $rpSizes[$rpState.SizeIdx][0]; $nh = $rpSizes[$rpState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$rpState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$rpState.SizeIdx]; $rpForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $rpForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $rpForm.Size = New-Object System.Drawing.Size($nw, $nh); $rpForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 440), 24); $lblCnt.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $tbSearch.Right - 28), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbRpWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbRp.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbRp.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $rpBtns.Count; $i++) { $rpBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $rpBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $rpBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $rpForm.Invalidate() }.GetNewClosure()
    foreach ($b in $rpBtns) { $b.Add_Click({ & $execRpAct ([string]$this.Tag) }.GetNewClosure()) }; $tbSearch.Add_TextChanged({ & $applyRpView }.GetNewClosure()); $lbRp.Add_DoubleClick({ & $execRpAct "Copy" }.GetNewClosure())
    $navRp = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($rpState.SizeIdx -lt 3) { $rpState.SizeIdx++; & $applyRpLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($rpState.SizeIdx -gt 0) { $rpState.SizeIdx--; & $applyRpLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbRp.SelectedIndex -lt ($lbRp.Items.Count - 1)) { $lbRp.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbRp.SelectedIndex -gt 0) { $lbRp.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execRpAct "Copy"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "S" -and $s -ne $tbSearch) { & $execRpAct "Save"; $e.Handled = $true } elseif ($e.KeyCode -eq "P" -and $s -ne $tbSearch) { & $execRpAct "Print"; $e.Handled = $true } elseif ($e.KeyCode -eq "F5") { & $execRpAct "Refresh"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $rpForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_KeyDown($navRp); $lbRp.Add_KeyDown($navRp)
    $rpForm.Add_Deactivate({ $rpState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbRp.ForeColor = $gray; foreach ($ctrl in $rpBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $rpForm.Invalidate() }.GetNewClosure())
    $rpForm.Add_Activated({ $rpState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbRp.ForeColor = $amber; foreach ($ctrl in $rpBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $rpForm.Invalidate() }.GetNewClosure())
    $syncRp = Enable-CrtChrome -TargetForm $rpForm -ScrollCtrl $lbRp -OnZoomOut { if ($rpState.SizeIdx -gt 0) { $rpState.SizeIdx--; & $applyRpLayout } }.GetNewClosure() -OnZoomIn { if ($rpState.SizeIdx -lt 3) { $rpState.SizeIdx++; & $applyRpLayout } }.GetNewClosure() -GetDimmed { $rpState.Dimmed }
    & $applyRpLayout; & $applyRpView; if ($syncRp) { & $syncRp }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $rpForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($rpForm)) { $script:OpenEditors.Add($rpForm) }
    $rpForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR SYSTEM REPORT CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $rpForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $rpForm.Show($form)
}
function New-CrtPasswordBatch {
    param([int]$Length = 16, [int]$Mode = 0, [int]$Count = 8)
    $len = [Math]::Min(64, [Math]::Max(6, $Length))
    $pool = switch ($Mode) {
        1 { "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789" }
        2 { "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%&*+-=?" }
        3 { "0123456789" }
        default { "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^&*()-_=+[]{}|;:,.<>?" }
    }
    $bits = [Math]::Round($len * [Math]::Log($pool.Length, 2))
    $lvl = if ($bits -ge 90) { "STRONG ($bits bit)" } elseif ($bits -ge 60) { "GOOD   ($bits bit)" } else { "BASIC  ($bits bit)" }
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $res = New-Object System.Collections.ArrayList
    for ($n = 1; $n -le $Count; $n++) {
        $sb = New-Object System.Text.StringBuilder; $buf = New-Object byte[] 4
        for ($i = 0; $i -lt $len; $i++) { $rng.GetBytes($buf); $idx = ([System.BitConverter]::ToUInt32($buf, 0)) % [uint32]$pool.Length; [void]$sb.Append($pool[$idx]) }
        $pw = $sb.ToString()
        [void]$res.Add([PSCustomObject]@{ Index = $n; Password = $pw; Strength = $lvl; Display = (" [#{0}] [{1}] | {2}" -f $n, $lvl, $pw) })
    }
    $rng.Dispose()
    return $res
}
function Show-CrtPasswordGen {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $pwSizes = @(@(860, 480), @(1000, 560), @(1180, 660), @(1360, 760)); $pwState = @{ SizeIdx = 1; Dimmed = $false; Mode = 0; Len = 16; CustomPw = ""; Items = @() }
    $pwForm = New-Object System.Windows.Forms.Form; $pwForm.FormBorderStyle = "None"; $pwForm.Size = New-Object System.Drawing.Size(1000, 560); $pwForm.StartPosition = "CenterScreen"; $pwForm.BackColor = $bgDark; $pwForm.KeyPreview = $true
    $pwForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($pwForm, $true, $null)
    $pwForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($pwState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $pwForm.Close() }.GetNewClosure()); $pwForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(964, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $pwForm -Handles @($lblHead, $pwForm); $pwForm.Controls.Add($lblHead)
    $lblLen = New-Object System.Windows.Forms.Label; $lblLen.Text = if ($global:CrtLang -eq "EN") { "LENGTH:" } else { "HOSSZ:" }; $lblLen.Location = New-Object System.Drawing.Point(18, 56); $lblLen.Size = New-Object System.Drawing.Size(78, 24); $lblLen.TextAlign = "MiddleLeft"; $lblLen.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblLen.BackColor = $bgDark; $lblLen.ForeColor = $amber; $pwForm.Controls.Add($lblLen)
    $tbLen = New-Object System.Windows.Forms.TextBox; $tbLen.Text = "16"; $tbLen.Location = New-Object System.Drawing.Point(98, 56); $tbLen.Size = New-Object System.Drawing.Size(70, 24); $tbLen.TextAlign = "Center"; $tbLen.BackColor = $bgDark; $tbLen.ForeColor = $amber; $tbLen.BorderStyle = "FixedSingle"; $tbLen.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $pwForm.Controls.Add($tbLen)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = "Charset: Full + Symbols (Tab)"; $btnMode.Size = New-Object System.Drawing.Size(270, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = $bgDark; $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($pwState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $pwForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(460, 56); $lblCnt.Size = New-Object System.Drawing.Size(520, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $pwForm.Controls.Add($lblCnt)
    $lbPwWrap = New-Object System.Windows.Forms.Panel; $lbPwWrap.Location = New-Object System.Drawing.Point(18, 88); $lbPwWrap.Size = New-Object System.Drawing.Size(950, 396); $lbPwWrap.BackColor = $bgDark
    $lbPw = New-Object System.Windows.Forms.ListBox; $lbPw.Location = New-Object System.Drawing.Point(0, 0); $lbPw.Size = New-Object System.Drawing.Size(972, 396); $lbPw.BackColor = $bgDark; $lbPw.ForeColor = $amber; $lbPw.BorderStyle = "FixedSingle"; $lbPw.IntegralHeight = $false; $lbPw.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbPw.DrawMode = "OwnerDrawFixed"; $lbPw.ItemHeight = 22
    $lbPw.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($pwState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbPwWrap.Controls.Add($lbPw); $pwForm.Controls.Add($lbPwWrap)
    $pwBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Copy"; Txt = "Enter Copy" }, @{ Act = "Gen"; Txt = "G Generate" }, @{ Act = "Custom"; Txt = "C Custom Pwd" }, @{ Act = "Save"; Txt = "S Save File" }, @{ Act = "Email"; Txt = "E Email" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Copy"; Txt = "Enter Másolás" }, @{ Act = "Gen"; Txt = "G Újragenerál" }, @{ Act = "Custom"; Txt = "C Saját jelszó" }, @{ Act = "Save"; Txt = "S Mentés" }, @{ Act = "Email"; Txt = "E E-mail" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($pwState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $pwForm.Controls.Add($b); $null = $pwBtns.Add($b)
    }
    $applyPwGen = {
        $parsedLen = 16; if ([int]::TryParse($tbLen.Text.Trim(), [ref]$parsedLen)) { $pwState.Len = [Math]::Min(64, [Math]::Max(6, $parsedLen)) }
        $svSel = $lbPw.SelectedIndex; $lbPw.BeginUpdate(); $lbPw.Items.Clear()
        $lblHead.Text = if ($global:CrtLang -eq "EN") { "[MONITOR PASSWORD GENERATOR CRT]  |  CSPRNG & CUSTOM CHECKER  (Enter = Copy | G = New | C = Custom | S = Save | E = Email)" } else { "[MONITOR PASSWORD GENERATOR CRT]  |  JELSZÓGENERÁTOR & ELLENŐRZŐ  (Enter = Másol | G = Új | C = Saját | S = Mentés | E = E-mail)" }
        $listAll = New-Object System.Collections.ArrayList
        if (-not [string]::IsNullOrEmpty($pwState.CustomPw)) {
            $cp = $pwState.CustomPw; $poolEst = 26; if ($cp -cmatch '[A-Z]') { $poolEst += 26 }; if ($cp -match '[0-9]') { $poolEst += 10 }; if ($cp -match '[^a-zA-Z0-9]') { $poolEst += 24 }
            $cBits = [Math]::Round($cp.Length * [Math]::Log($poolEst, 2))
            $cLvl = if ($cBits -ge 90) { "STRONG ($cBits bit)" } elseif ($cBits -ge 60) { "GOOD   ($cBits bit)" } else { "WEAK   ($cBits bit)" }
            [void]$listAll.Add([PSCustomObject]@{ Index = 0; Password = $cp; Strength = $cLvl; Display = (" [#C] [$cLvl] | $cp  (CUSTOM)") })
        }
        foreach ($it in (New-CrtPasswordBatch -Length $pwState.Len -Mode $pwState.Mode -Count 8)) { [void]$listAll.Add($it) }
        $pwState.Items = @($listAll)
        foreach ($x in $pwState.Items) { [void]$lbPw.Items.Add($x.Display) }
        $lblCnt.Text = "Len: $($pwState.Len) | [- / +] Len | Tab Charset"
        if ($lbPw.Items.Count -gt 0) { $lbPw.SelectedIndex = [Math]::Min($lbPw.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbPw.EndUpdate()
    }.GetNewClosure()
    $execPwAct = { param([string]$Act); $sel = if ($lbPw.SelectedIndex -ge 0 -and $lbPw.SelectedIndex -lt $pwState.Items.Count) { $pwState.Items[$lbPw.SelectedIndex] } else { $null }; switch ($Act) {
        "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.Password; [System.Windows.Forms.Clipboard]::SetText($sel.Password); Add-CrtClipItem -Text $sel.Password -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = if ($global:CrtLang -eq "EN") { "Password copied to clipboard!" } else { "Jelszó vágólapra másolva!" } } }
        "Gen" { & $applyPwGen }
        "Custom" { $inp = Show-CrtPromptBox -Title (if ($global:CrtLang -eq "EN") { "[CUSTOM PASSWORD]" } else { "[SAJÁT JELSZÓ MEGADÁSA]" }) -Message (if ($global:CrtLang -eq "EN") { "Enter your own password to evaluate, copy, save or email:" } else { "Írd be a saját jelszavadat (kiértékeléshez, másoláshoz, mentéshez vagy e-mailhez):" }) -OwnerForm $pwForm; if ($inp) { $pwState.CustomPw = $inp; & $applyPwGen; $lbPw.SelectedIndex = 0 } }
        "Save" { if ($sel) { $sfd = New-Object System.Windows.Forms.SaveFileDialog; $sfd.Filter = "Text File (*.txt)|*.txt"; $sfd.FileName = "Password_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"; $sfd.InitialDirectory = $ScriptDir; if ($sfd.ShowDialog($pwForm) -eq "OK") { $txtS = "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`r`nStrength : $($sel.Strength)`r`nPassword : $($sel.Password)"; [System.IO.File]::WriteAllText($sfd.FileName, $txtS, (New-Object System.Text.UTF8Encoding($true))); $lblCnt.Text = "Saved: $([System.IO.Path]::GetFileName($sfd.FileName))" } } }
        "Email" { if ($sel) { $subj = [System.Uri]::EscapeDataString("Generated Password ($($sel.Strength))"); $body = [System.Uri]::EscapeDataString("Password: $($sel.Password)`r`nStrength: $($sel.Strength)"); Start-Process "mailto:?subject=$subj&body=$body" } }
        "Exit" { $pwForm.Close() }
    } }.GetNewClosure()
    $applyPwLayout = { $nw = $pwSizes[$pwState.SizeIdx][0]; $nh = $pwSizes[$pwState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$pwState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$pwState.SizeIdx]; $pwForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $pwForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $pwForm.Size = New-Object System.Drawing.Size($nw, $nh); $pwForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $btnMode.Location = New-Object System.Drawing.Point(($tbLen.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbPwWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbPw.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbPw.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 40) / 6); for ($i = 0; $i -lt $pwBtns.Count; $i++) { $pwBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $pwBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $pwBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $pwForm.Invalidate() }.GetNewClosure()
    $switchMode = { $pwState.Mode = ($pwState.Mode + 1) % 4; $btnMode.Text = @("Charset: Full + Symbols (Tab)", "Charset: Alphanumeric (Tab)", "Charset: Safe Symbols (Tab)", "Charset: PIN / Digits (Tab)")[$pwState.Mode]; & $applyPwGen }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $pwBtns) { $b.Add_Click({ & $execPwAct ([string]$this.Tag) }.GetNewClosure()) }; $tbLen.Add_TextChanged({ & $applyPwGen }.GetNewClosure()); $lbPw.Add_DoubleClick({ & $execPwAct "Copy" }.GetNewClosure())
    $navPw = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($pwState.SizeIdx -lt 3) { $pwState.SizeIdx++; & $applyPwLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($pwState.SizeIdx -gt 0) { $pwState.SizeIdx--; & $applyPwLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif (-not $e.Control -and ($e.KeyCode -in @("Add","Oemplus")) -and $s -ne $tbLen) { $tbLen.Text = [string]([Math]::Min(64, $pwState.Len + 2)); $e.Handled = $true } elseif (-not $e.Control -and ($e.KeyCode -in @("Subtract","OemMinus")) -and $s -ne $tbLen) { $tbLen.Text = [string]([Math]::Max(6, $pwState.Len - 2)); $e.Handled = $true } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbPw.SelectedIndex -lt ($lbPw.Items.Count - 1)) { $lbPw.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbPw.SelectedIndex -gt 0) { $lbPw.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execPwAct "Copy"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "G" -and $s -ne $tbLen) { & $execPwAct "Gen"; $e.Handled = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbLen) { & $execPwAct "Custom"; $e.Handled = $true } elseif ($e.KeyCode -eq "S" -and $s -ne $tbLen) { & $execPwAct "Save"; $e.Handled = $true } elseif ($e.KeyCode -eq "E" -and $s -ne $tbLen) { & $execPwAct "Email"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $pwForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbLen.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbPw.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbLen.Add_KeyDown($navPw); $lbPw.Add_KeyDown($navPw)
    $pwForm.Add_Deactivate({ $pwState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblLen.ForeColor = $gray; $tbLen.ForeColor = $gray; $lbPw.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $pwBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $pwForm.Invalidate() }.GetNewClosure())
    $pwForm.Add_Activated({ $pwState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblLen.ForeColor = $amber; $tbLen.ForeColor = $amber; $lbPw.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $pwBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $pwForm.Invalidate() }.GetNewClosure())
    $syncPw = Enable-CrtChrome -TargetForm $pwForm -ScrollCtrl $lbPw -OnZoomOut { if ($pwState.SizeIdx -gt 0) { $pwState.SizeIdx--; & $applyPwLayout } }.GetNewClosure() -OnZoomIn { if ($pwState.SizeIdx -lt 3) { $pwState.SizeIdx++; & $applyPwLayout } }.GetNewClosure() -GetDimmed { $pwState.Dimmed }
    & $applyPwLayout; & $applyPwGen; if ($syncPw) { & $syncPw }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $pwForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($pwForm)) { $script:OpenEditors.Add($pwForm) }
    $pwForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR PASSWORD GENERATOR CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $pwForm.Add_Shown({ $lbPw.Focus() | Out-Null }.GetNewClosure()); $pwForm.Show($form)
}
$global:CrtMailCfgFile = Join-Path $ScriptDir "mail_cfg.json"; $global:CrtMailContactsFile = Join-Path $ScriptDir "mail_contacts.json"; $global:CrtMailContacts = New-Object System.Collections.ArrayList; if (Test-Path $global:CrtMailContactsFile) { try { $mcList = Get-Content $global:CrtMailContactsFile -Raw -Encoding UTF8 | ConvertFrom-Json; foreach ($em in @($mcList)) { if ($em -and -not $global:CrtMailContacts.Contains([string]$em)) { [void]$global:CrtMailContacts.Add([string]$em) } } } catch {} }
$global:CrtMailCfg = @{ Host = "smtp.gmail.com"; Port = 587; User = ""; Pass = ""; From = "" }
if (Test-Path $global:CrtMailCfgFile) { try { $mc = Get-Content $global:CrtMailCfgFile -Raw -Encoding UTF8 | ConvertFrom-Json; if ($mc) { $global:CrtMailCfg.Host = [string]$mc.Host; $global:CrtMailCfg.Port = [int]$mc.Port; $global:CrtMailCfg.User = [string]$mc.User; $global:CrtMailCfg.Pass = [string]$mc.Pass; $global:CrtMailCfg.From = [string]$mc.From } } catch {} }
function Save-CrtMailCfg { try { $global:CrtMailCfg | ConvertTo-Json | Set-Content -Path $global:CrtMailCfgFile -Encoding UTF8 } catch {} }
function Send-CrtSmtpMail {
    param([string]$To, [string]$Subject, [string]$Body, [string]$AttachmentPath = "")
    if (-not $global:CrtMailCfg.Host -or -not $global:CrtMailCfg.User -or -not $global:CrtMailCfg.Pass) { return "ERR: SMTP config missing (press SMTP Setup)" }
    try {
        try { [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12 -bor [System.Net.SecurityProtocolType]::Tls13 } catch { [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12 }
        $hName = $global:CrtMailCfg.Host.Trim(); $port = [int]$global:CrtMailCfg.Port; $usr = $global:CrtMailCfg.User.Trim(); $pwd = ($global:CrtMailCfg.Pass -replace "\s+", ""); $rawFrom = if ($global:CrtMailCfg.From) { $global:CrtMailCfg.From.Trim() } else { "" }; $fromAddr = if ($rawFrom -match "<([^>]+)>") { $Matches[1] } elseif ($rawFrom -match "@") { $rawFrom } else { $usr }; $fromHeader = if ($rawFrom -and $rawFrom -notmatch "@") { "=?UTF-8?B?" + [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($rawFrom)) + "?= <$usr>" } elseif ($rawFrom -match "<") { $rawFrom } else { "<$fromAddr>" }
        $tcp = New-Object System.Net.Sockets.TcpClient; $tcp.Connect($hName, $port); $ns = $tcp.GetStream(); $ssl = $null
        $rd = New-Object System.IO.StreamReader($ns, [System.Text.Encoding]::ASCII); $wr = New-Object System.IO.StreamWriter($ns, [System.Text.Encoding]::ASCII); $wr.AutoFlush = $true
        $readResp = { param($r) $last = ""; do { $last = $r.ReadLine() } while ($last -and $last.Length -ge 4 -and $last[3] -eq '-'); return $last }
        if ($port -eq 465) {
            $ssl = New-Object System.Net.Security.SslStream($ns, $false); $ssl.AuthenticateAsClient($hName)
            $rd = New-Object System.IO.StreamReader($ssl, [System.Text.Encoding]::ASCII); $wr = New-Object System.IO.StreamWriter($ssl, [System.Text.Encoding]::ASCII); $wr.AutoFlush = $true
            $g = & $readResp $rd; if ($g -notmatch '^220') { throw "Greeting: $g" }
            $wr.WriteLine("EHLO localhost"); $null = & $readResp $rd
        } else {
            $g = & $readResp $rd; if ($g -notmatch '^220') { throw "Greeting: $g" }
            $wr.WriteLine("EHLO localhost"); $null = & $readResp $rd
            $wr.WriteLine("STARTTLS"); $st = & $readResp $rd; if ($st -notmatch '^220') { throw "STARTTLS: $st" }
            $ssl = New-Object System.Net.Security.SslStream($ns, $false); $ssl.AuthenticateAsClient($hName)
            $rd = New-Object System.IO.StreamReader($ssl, [System.Text.Encoding]::ASCII); $wr = New-Object System.IO.StreamWriter($ssl, [System.Text.Encoding]::ASCII); $wr.AutoFlush = $true
            $wr.WriteLine("EHLO localhost"); $null = & $readResp $rd
        }
        $wr.WriteLine("AUTH LOGIN"); $a1 = & $readResp $rd; if ($a1 -notmatch '^334') { throw "AUTH: $a1" }
        $wr.WriteLine([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($usr))); $a2 = & $readResp $rd; if ($a2 -notmatch '^334') { throw "USER: $a2" }
        $wr.WriteLine([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($pwd))); $a3 = & $readResp $rd; if ($a3 -notmatch '^235') { throw "LOGIN FAILED: $a3" }
        $wr.WriteLine("MAIL FROM:<$fromAddr>"); $mf = & $readResp $rd; if ($mf -notmatch '^250') { throw "MAIL FROM: $mf" }
        $rcpts = @($To -split '[,;]' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        foreach ($rc in $rcpts) { $wr.WriteLine("RCPT TO:<$rc>"); $rt = & $readResp $rd; if ($rt -notmatch '^250') { throw "RCPT TO: $rt" } }
        $wr.WriteLine("DATA"); $dt = & $readResp $rd; if ($dt -notmatch '^354') { throw "DATA: $dt" }
        $bnd = "----=_UniqueMonitor_" + [Guid]::NewGuid().ToString("N")
        $subjB64 = "=?UTF-8?B?" + [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($Subject)) + "?="
        $escBody = [System.Net.WebUtility]::HtmlEncode($Body).Replace("`r`n", "<br>").Replace("`n", "<br>")
        $htmlStr = "<div style=`"font-family: 'Courier New', Courier, monospace; font-size: 14px; line-height: 1.65; color: #1a1a1a; background-color: #fdfcf8; padding: 24px 28px; border: 1px solid #d8d3c8; max-width: 720px; white-space: pre-wrap;`">$escBody</div>"
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.AppendLine("From: $fromHeader"); [void]$sb.AppendLine("To: $($rcpts -join ', ')"); [void]$sb.AppendLine("Subject: $subjB64"); [void]$sb.AppendLine("MIME-Version: 1.0"); [void]$sb.AppendLine("Content-Type: multipart/mixed; boundary=`"$bnd`""); [void]$sb.AppendLine("")
        [void]$sb.AppendLine("--$bnd"); [void]$sb.AppendLine("Content-Type: text/html; charset=UTF-8"); [void]$sb.AppendLine("Content-Transfer-Encoding: base64"); [void]$sb.AppendLine(""); [void]$sb.AppendLine([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($htmlStr), [System.Base64FormattingOptions]::InsertLineBreaks))
        if ($AttachmentPath -and (Test-Path -LiteralPath $AttachmentPath -PathType Leaf)) {
            $fName = [System.IO.Path]::GetFileName($AttachmentPath); $fBytes = [System.IO.File]::ReadAllBytes($AttachmentPath)
            [void]$sb.AppendLine("--$bnd"); [void]$sb.AppendLine("Content-Type: application/octet-stream; name=`"$fName`""); [void]$sb.AppendLine("Content-Transfer-Encoding: base64"); [void]$sb.AppendLine("Content-Disposition: attachment; filename=`"$fName`""); [void]$sb.AppendLine(""); [void]$sb.AppendLine([Convert]::ToBase64String($fBytes, [System.Base64FormattingOptions]::InsertLineBreaks))
        }
        [void]$sb.AppendLine("--$bnd--"); [void]$sb.AppendLine(".")
        $wr.Write($sb.ToString()); $wr.Flush(); $done = & $readResp $rd; if ($done -notmatch '^250') { throw "SEND: $done" }
        $wr.WriteLine("QUIT"); try { $ssl.Close(); $tcp.Close() } catch {}; return "OK"
    } catch { $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }; return "ERR: $($ex.Message)" }
}
function Show-CrtSmtpSettingsDialog {
    param($OwnerForm)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $gmHost = "smtp" + ".gmail.com"
    $sf = New-Object System.Windows.Forms.Form; $sf.FormBorderStyle = "None"; $sf.Size = New-Object System.Drawing.Size(560, 330); $sf.StartPosition = "CenterParent"; $sf.BackColor = $bgDark; $sf.KeyPreview = $true
    $sf.Add_Paint({ param($s, $e); $pn = New-Object System.Drawing.Pen($amber, 2); $e.Graphics.DrawRectangle($pn, 1, 1, ($s.Width - 3), ($s.Height - 3)); $pn.Dispose() })
    $lh = New-Object System.Windows.Forms.Label; $lh.Text = if ($global:CrtLang -eq "EN") { "[SMTP MAIL SETTINGS]  (Gmail / Office365 / Custom SMTP)" } else { "[SMTP E-MAIL BEÁLLÍTÁSOK]  (Gmail / Office365 / Egyedi SMTP)" }; $lh.Location = New-Object System.Drawing.Point(16, 14); $lh.Size = New-Object System.Drawing.Size(528, 22); $lh.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lh.ForeColor = $amber; $sf.Controls.Add($lh)
    $lHint = New-Object System.Windows.Forms.Label; $lHint.Text = if ($global:CrtLang -eq "EN") { "Tip: Gmail -> $gmHost, Port 587 + 16-char Google App Password" } else { "Tipp: Gmailhez -> $gmHost, Port 587 + 16 jegyű Google Alkalmazásjelszó" }; $lHint.Location = New-Object System.Drawing.Point(16, 38); $lHint.Size = New-Object System.Drawing.Size(528, 18); $lHint.Font = New-Object System.Drawing.Font("Consolas", 8.5); $lHint.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $sf.Controls.Add($lHint)
    $rows = @(@{ L = "SMTP Host:"; V = $global:CrtMailCfg.Host; P = $false }, @{ L = "SMTP Port:"; V = [string]$global:CrtMailCfg.Port; P = $false }, @{ L = "Email/User:"; V = $global:CrtMailCfg.User; P = $false }, @{ L = "App Pass:"; V = $global:CrtMailCfg.Pass; P = $true }, @{ L = "From Name:"; V = $(if ($global:CrtMailCfg.From -and $global:CrtMailCfg.From -ne $global:CrtMailCfg.User) { $global:CrtMailCfg.From } else { "Unique PowerShell Monitor" }); P = $false })
    $tbs = @(); $tbPwdRef = $null
    for ($i = 0; $i -lt $rows.Count; $i++) {
        $y = 66 + ($i * 38)
        $lb = New-Object System.Windows.Forms.Label; $lb.Text = $rows[$i].L; $lb.Location = New-Object System.Drawing.Point(16, ($y + 3)); $lb.Size = New-Object System.Drawing.Size(110, 22); $lb.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lb.ForeColor = $amber; $sf.Controls.Add($lb)
        $tb = New-Object System.Windows.Forms.TextBox; $tb.Text = $rows[$i].V; $tb.Location = New-Object System.Drawing.Point(130, $y); $tb.Size = New-Object System.Drawing.Size(410, 24); $tb.BackColor = $bgDark; $tb.ForeColor = $amber; $tb.BorderStyle = "FixedSingle"; $tb.Font = New-Object System.Drawing.Font("Consolas", 10)
        if ($rows[$i].P) { $tb.UseSystemPasswordChar = $true; $tb.Size = New-Object System.Drawing.Size(336, 24); $tbPwdRef = $tb; $bEye = New-Object System.Windows.Forms.Button; $bEye.Text = if ($global:CrtLang -eq "EN") { "Show" } else { "Mutat" }; $bEye.Location = New-Object System.Drawing.Point(472, ($y - 1)); $bEye.Size = New-Object System.Drawing.Size(68, 26); $bEye.TabStop = $false; $bEye.FlatStyle = "Flat"; $bEye.FlatAppearance.BorderSize = 1; $bEye.FlatAppearance.BorderColor = $amber; $bEye.FlatAppearance.MouseOverBackColor = $bgDark; $bEye.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $bEye.BackColor = $bgDark; $bEye.ForeColor = $amber; $bEye.Font = New-Object System.Drawing.Font("Consolas", 8.5, [System.Drawing.FontStyle]::Bold); $bEye.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $bEye.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = $amber }); $bEye.Add_Click({ $tbPwdRef.UseSystemPasswordChar = -not $tbPwdRef.UseSystemPasswordChar; $this.Text = if ($tbPwdRef.UseSystemPasswordChar) { if ($global:CrtLang -eq "EN") { "Show" } else { "Mutat" } } else { if ($global:CrtLang -eq "EN") { "Hide" } else { "Rejt" } } }.GetNewClosure()); $sf.Controls.Add($bEye) }
        $sf.Controls.Add($tb); $tbs += $tb
    }
    $bSave = New-Object System.Windows.Forms.Button; $bSave.Text = if ($global:CrtLang -eq "EN") { "Save (Enter)" } else { "Mentés (Enter)" }; $bSave.Location = New-Object System.Drawing.Point(16, 272); $bSave.Size = New-Object System.Drawing.Size(170, 30); $bSave.FlatStyle = "Flat"; $bSave.FlatAppearance.BorderColor = $amber; $bSave.ForeColor = $amber; $bSave.BackColor = $bgDark; $bSave.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $bGm = New-Object System.Windows.Forms.Button; $bGm.Text = "Gmail Preset"; $bGm.Location = New-Object System.Drawing.Point(196, 272); $bGm.Size = New-Object System.Drawing.Size(170, 30); $bGm.FlatStyle = "Flat"; $bGm.FlatAppearance.BorderColor = $amber; $bGm.ForeColor = $amber; $bGm.BackColor = $bgDark; $bGm.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $bCan = New-Object System.Windows.Forms.Button; $bCan.Text = if ($global:CrtLang -eq "EN") { "Cancel (Esc)" } else { "Mégse (Esc)" }; $bCan.Location = New-Object System.Drawing.Point(376, 272); $bCan.Size = New-Object System.Drawing.Size(164, 30); $bCan.FlatStyle = "Flat"; $bCan.FlatAppearance.BorderColor = $amber; $bCan.ForeColor = $amber; $bCan.BackColor = $bgDark; $bCan.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $bGm.Add_Click({ $tbs[0].Text = $gmHost; $tbs[1].Text = "587"; if ($tbs[2].Text -and -not $tbs[4].Text) { $tbs[4].Text = $tbs[2].Text } }.GetNewClosure())
    $doSave = { $global:CrtMailCfg.Host = $tbs[0].Text.Trim(); $pt = 587; if ([int]::TryParse($tbs[1].Text.Trim(), [ref]$pt)) { $global:CrtMailCfg.Port = $pt }; $global:CrtMailCfg.User = $tbs[2].Text.Trim(); $global:CrtMailCfg.Pass = ($tbs[3].Text -replace "\s+", ""); $global:CrtMailCfg.From = if ($tbs[4].Text.Trim()) { $tbs[4].Text.Trim() } else { $tbs[2].Text.Trim() }; Save-CrtMailCfg; $script:SmtpSavedOk = $true; $sf.Close() }.GetNewClosure()
    $bSave.Add_Click($doSave); $bCan.Add_Click({ $sf.Close() }.GetNewClosure())
    foreach ($sb in @($bSave, $bGm, $bCan)) { $sb.TabStop = $false; $sb.FlatAppearance.BorderSize = 1; $sb.FlatAppearance.MouseOverBackColor = $bgDark; $sb.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $sb.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $sb.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $sb.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $sb.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = $amber }) }
    $sf.Add_KeyDown({ param($s, $e); if ($e.KeyCode -eq "Enter") { & $doSave; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $sf.Close(); $e.Handled = $true } }.GetNewClosure())
    $sf.Controls.AddRange(@($bSave, $bGm, $bCan)); $script:SmtpSavedOk = $false; $null = $sf.ShowDialog($OwnerForm); return $script:SmtpSavedOk
}
function Show-CrtMailSender {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $mlSizes = @(@(860, 520), @(1000, 620), @(1180, 740), @(1360, 840)); $mlState = @{ SizeIdx = 1; Dimmed = $false; AttPath = "" }
    $mlForm = New-Object System.Windows.Forms.Form; $mlForm.FormBorderStyle = "None"; $mlForm.Size = New-Object System.Drawing.Size(1000, 620); $mlForm.StartPosition = "CenterScreen"; $mlForm.BackColor = $bgDark; $mlForm.KeyPreview = $true
    $mlForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($mlForm, $true, $null)
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($mlState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $mlForm.Close() }.GetNewClosure()); $mlForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(964, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $mlForm -Handles @($lblHead, $mlForm); $mlForm.Controls.Add($lblHead)
    $lblTo = New-Object System.Windows.Forms.Label; $lblTo.Text = if ($global:CrtLang -eq "EN") { "TO:" } else { "CÍMZETT:" }; $lblTo.Location = New-Object System.Drawing.Point(18, 54); $lblTo.Size = New-Object System.Drawing.Size(76, 24); $lblTo.TextAlign = "MiddleLeft"; $lblTo.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblTo.BackColor = $bgDark; $lblTo.ForeColor = $amber; $mlForm.Controls.Add($lblTo)
    $tbTo = New-Object System.Windows.Forms.TextBox; $tbTo.Location = New-Object System.Drawing.Point(96, 54); $tbTo.Size = New-Object System.Drawing.Size(270, 24); $tbTo.BackColor = $bgDark; $tbTo.ForeColor = $amber; $tbTo.BorderStyle = "FixedSingle"; $tbTo.Font = New-Object System.Drawing.Font("Courier New", 10, [System.Drawing.FontStyle]::Bold); $mlForm.Controls.Add($tbTo)
    $bToDrop = New-Object System.Windows.Forms.Button; $bToDrop.Text = [char]0x25BC; $bToDrop.Size = New-Object System.Drawing.Size(24, 24); $bToDrop.TabStop = $false; $bToDrop.FlatStyle = "Flat"; $bToDrop.FlatAppearance.BorderSize = 1; $bToDrop.FlatAppearance.BorderColor = $amber; $bToDrop.BackColor = $bgDark; $bToDrop.ForeColor = $amber; $bToDrop.Font = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold); $lbC = New-Object System.Windows.Forms.ListBox; $lbC.Visible = $false; $lbC.BackColor = $bgDark; $lbC.ForeColor = $amber; $lbC.BorderStyle = "FixedSingle"; $lbC.IntegralHeight = $false; $lbC.ItemHeight = 24; $lbC.Font = New-Object System.Drawing.Font("Courier New", 9.5, [System.Drawing.FontStyle]::Bold); $lbC.DrawMode = "OwnerDrawFixed"; $lbC.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0) { return }; $sel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $br = New-Object System.Drawing.SolidBrush($(if ($sel) { $amber } else { $bgDark })); $e.Graphics.FillRectangle($br, $e.Bounds); [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $(if ($sel) { $bgDark } else { $amber }), ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix)); $br.Dispose() }.GetNewClosure()); $lbC.Add_MouseMove({ param($s, $e); $ix = $s.IndexFromPoint($e.Location); if ($ix -ge 0 -and $s.SelectedIndex -ne $ix) { $s.SelectedIndex = $ix } }); $lbC.Add_Click({ if ($lbC.SelectedItem) { $tbTo.Text = $lbC.SelectedItem.ToString(); $lbC.Visible = $false; $tbTo.Focus() | Out-Null; $tbTo.SelectionStart = $tbTo.Text.Length; $tbTo.SelectionLength = 0 } }.GetNewClosure()); $lbC.Add_KeyDown({ param($s, $e); if ($e.KeyCode -eq "Enter" -and $lbC.SelectedItem) { $tbTo.Text = $lbC.SelectedItem.ToString(); $lbC.Visible = $false; $tbTo.Focus() | Out-Null; $tbTo.SelectionStart = $tbTo.Text.Length; $tbTo.SelectionLength = 0; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $lbC.Visible = $false; $tbTo.Focus() | Out-Null; $e.Handled = $true } }.GetNewClosure()); $lbC.Add_Leave({ $lbC.Visible = $false }.GetNewClosure()); $mlForm.Controls.Add($lbC); $bToDrop.Add_Click({ if ($lbC.Visible) { $lbC.Visible = $false; return }; if ($global:CrtMailContacts.Count -gt 0) { $lbC.Items.Clear(); foreach ($ct in $global:CrtMailContacts) { [void]$lbC.Items.Add($ct) }; $lbC.Location = New-Object System.Drawing.Point($tbTo.Left, ($tbTo.Bottom + 1)); $lbC.Size = New-Object System.Drawing.Size(($tbTo.Width + $bToDrop.Width + 2), [Math]::Min(170, ($global:CrtMailContacts.Count * 24) + 2)); $lbC.SelectedIndex = 0; $lbC.Visible = $true; $lbC.BringToFront(); $lbC.Focus() | Out-Null } }.GetNewClosure()); $mlForm.Controls.Add($bToDrop)
    $lblSubj = New-Object System.Windows.Forms.Label; $lblSubj.Text = if ($global:CrtLang -eq "EN") { "SUBJ:" } else { "TÁRGY:" }; $lblSubj.Location = New-Object System.Drawing.Point(400, 54); $lblSubj.Size = New-Object System.Drawing.Size(58, 24); $lblSubj.TextAlign = "MiddleLeft"; $lblSubj.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSubj.BackColor = $bgDark; $lblSubj.ForeColor = $amber; $mlForm.Controls.Add($lblSubj)
    $tbSubj = New-Object System.Windows.Forms.TextBox; $tbSubj.Location = New-Object System.Drawing.Point(462, 54); $tbSubj.Size = New-Object System.Drawing.Size(310, 24); $tbSubj.BackColor = $bgDark; $tbSubj.ForeColor = $amber; $tbSubj.BorderStyle = "FixedSingle"; $tbSubj.Font = New-Object System.Drawing.Font("Courier New", 10, [System.Drawing.FontStyle]::Bold); $mlForm.Controls.Add($tbSubj)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(780, 54); $lblCnt.Size = New-Object System.Drawing.Size(200, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $mlForm.Controls.Add($lblCnt)
    $tbBodyWrap = New-Object System.Windows.Forms.Panel; $tbBodyWrap.Location = New-Object System.Drawing.Point(18, 86); $tbBodyWrap.Size = New-Object System.Drawing.Size(948, 468); $tbBodyWrap.BackColor = $bgDark
    $tbBody = New-Object System.Windows.Forms.TextBox; $tbBody.Multiline = $true; $tbBody.ScrollBars = "Vertical"; $tbBody.AcceptsReturn = $true; $tbBody.AcceptsTab = $true; $tbBody.Location = New-Object System.Drawing.Point(0, 0); $tbBody.Size = New-Object System.Drawing.Size(968, 468); $tbBody.BackColor = $bgDark; $tbBody.ForeColor = $amber; $tbBody.BorderStyle = "FixedSingle"; $tbBody.Font = New-Object System.Drawing.Font("Courier New", 11); $tbBodyWrap.Controls.Add($tbBody); $mlForm.Controls.Add($tbBodyWrap)
        $mlBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Send"; Txt = "Ctrl+Enter Send" }, @{ Act = "Attach"; Txt = "Attach File" }, @{ Act = "Paste"; Txt = "Paste Clip" }, @{ Act = "Config"; Txt = "SMTP Setup" }, @{ Act = "Clear"; Txt = "Clear All" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Send"; Txt = "Ctrl+Enter Küldés" }, @{ Act = "Attach"; Txt = "Fájl csatolás" }, @{ Act = "Paste"; Txt = "Vágólapról" }, @{ Act = "Config"; Txt = "SMTP Beállít" }, @{ Act = "Clear"; Txt = "Törlés" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) { $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($mlState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $mlForm.Controls.Add($b); $null = $mlBtns.Add($b) }
    $updateMlHead = { $attTxt = if ($mlState.AttPath) { "Attach: $([System.IO.Path]::GetFileName($mlState.AttPath))" } else { "Attach: None" }; $usrTxt = if ($global:CrtMailCfg.From) { [char]0x00AB + " " + $global:CrtMailCfg.From + " " + [char]0x00BB } elseif ($global:CrtMailCfg.User) { $global:CrtMailCfg.User } else { "NOT CONFIGURED (Click SMTP Setup)" }; $lblHead.Text = "[MONITOR SMTP MAIL CRT]  |  FROM: $usrTxt  |  [$attTxt]  |  Typewriter Courier" }.GetNewClosure()
    $execMlAct = { param([string]$Act); switch ($Act) { "Send" { if ([string]::IsNullOrWhiteSpace($tbTo.Text)) { $lblCnt.Text = "ERR: Recipient missing!"; return }; $lblCnt.Text = "Sending SMTP..."; $mlForm.Refresh(); $res = Send-CrtSmtpMail -To $tbTo.Text.Trim() -Subject $tbSubj.Text -Body $tbBody.Text -AttachmentPath $mlState.AttPath; $lblCnt.Text = if ($res -eq "OK") { "[OK] SENT!" } else { "ERR (see log)" }; if ($res -eq "OK") { foreach ($addr in ($tbTo.Text -split "[,;]" | Where-Object { $_.Trim() })) { $cleanA = $addr.Trim(); if (-not $global:CrtMailContacts.Contains($cleanA)) { $global:CrtMailContacts.Insert(0, $cleanA) } }; try { @($global:CrtMailContacts) | ConvertTo-Json | Set-Content -Path $global:CrtMailContactsFile -Encoding UTF8 } catch {}; if ($OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $OwnerSession -Text " [OK] SMTP Email sent to $($tbTo.Text.Trim()) | Subject: $($tbSubj.Text)" -HexColor "#52A866"; Write-SessionPrompt -Session $OwnerSession } } elseif ($OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $OwnerSession -Text " [SMTP $res]" -HexColor "#D98A00"; Write-SessionPrompt -Session $OwnerSession } }; "Attach" { $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.InitialDirectory = if ($OwnerSession) { $OwnerSession.CurrentDir } else { $ScriptDir }; if ($ofd.ShowDialog($mlForm) -eq "OK") { $mlState.AttPath = $ofd.FileName; & $updateMlHead; $lblCnt.Text = "File attached!" } }; "Paste" { try { $cl = [System.Windows.Forms.Clipboard]::GetText(); if ($cl) { $tbBody.AppendText($cl) } } catch {} }; "Config" { if (Show-CrtSmtpSettingsDialog -OwnerForm $mlForm) { & $updateMlHead; $lblCnt.Text = "[OK] SMTP Saved!" } }; "Clear" { $tbSubj.Text = ""; $tbBody.Text = ""; $mlState.AttPath = ""; & $updateMlHead; $lblCnt.Text = "Cleared" }; "Exit" { $mlForm.Close() } } }.GetNewClosure()
    $applyMlLayout = { $nw = $mlSizes[$mlState.SizeIdx][0]; $nh = $mlSizes[$mlState.SizeIdx][1]; $curFs = @(10.0, 11.0, 12.5, 14.0)[$mlState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$mlState.SizeIdx]; $mlForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $mlForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $mlForm.Size = New-Object System.Drawing.Size($nw, $nh); $mlForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $toW = [Math]::Floor(($nw - 400) * 0.48); $subW = [Math]::Floor(($nw - 400) * 0.52); $tbTo.Location = New-Object System.Drawing.Point(96, 54); $tbTo.Size = New-Object System.Drawing.Size(($toW - 26), 24); $bToDrop.Location = New-Object System.Drawing.Point(($tbTo.Right + 2), 54); $lblSubj.Location = New-Object System.Drawing.Point(($bToDrop.Right + 10), 54); $tbSubj.Location = New-Object System.Drawing.Point(($lblSubj.Right + 4), 54); $tbSubj.Size = New-Object System.Drawing.Size($subW, 24); $lblCnt.Location = New-Object System.Drawing.Point(($tbSubj.Right + 8), 54); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $tbSubj.Right - 26), 24); $tbBodyWrap.Size = New-Object System.Drawing.Size(($nw - 52), ($nh - 148)); $tbBody.Size = New-Object System.Drawing.Size(($nw - 32), ($nh - 148)); $tbBody.Font = New-Object System.Drawing.Font("Courier New", $curFs); $bw = [Math]::Floor(($nw - 36 - 40) / 6); for ($i = 0; $i -lt $mlBtns.Count; $i++) { $mlBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $mlBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $mlBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $mlForm.Invalidate() }.GetNewClosure()
        foreach ($b in $mlBtns) { $b.Add_Click({ & $execMlAct ([string]$this.Tag) }.GetNewClosure()) }
    $navMl = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($mlState.SizeIdx -lt 3) { $mlState.SizeIdx++; & $applyMlLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($mlState.SizeIdx -gt 0) { $mlState.SizeIdx--; & $applyMlLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and $e.KeyCode -eq "Enter") { & $execMlAct "Send"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Escape") { $mlForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbTo.Add_KeyDown($navMl); $tbSubj.Add_KeyDown($navMl); $tbBody.Add_KeyDown($navMl); $mlForm.Add_Deactivate({ $mlState.Dimmed = $true; foreach ($ctrl in $mlBtns) { $ctrl.BackColor = $bgDark; $ctrl.FlatAppearance.BorderSize = 1; $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblTo.ForeColor = $gray; $lblSubj.ForeColor = $gray; $tbTo.ForeColor = $gray; $tbSubj.ForeColor = $gray; $tbBody.ForeColor = $gray; $bToDrop.ForeColor = $gray; $bToDrop.FlatAppearance.BorderColor = $gray; $mlForm.Invalidate() }.GetNewClosure()); $mlForm.Add_Activated({ $mlState.Dimmed = $false; foreach ($ctrl in $mlBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblTo.ForeColor = $amber; $lblSubj.ForeColor = $amber; $tbTo.ForeColor = $amber; $tbSubj.ForeColor = $amber; $tbBody.ForeColor = $amber; $bToDrop.ForeColor = $amber; $bToDrop.FlatAppearance.BorderColor = $amber; $mlForm.Invalidate() }.GetNewClosure())
    $syncMl = Enable-CrtChrome -TargetForm $mlForm -ScrollCtrl $tbBody -OnZoomOut { if ($mlState.SizeIdx -gt 0) { $mlState.SizeIdx--; & $applyMlLayout } }.GetNewClosure() -OnZoomIn { if ($mlState.SizeIdx -lt 3) { $mlState.SizeIdx++; & $applyMlLayout } }.GetNewClosure() -GetDimmed { $mlState.Dimmed }; & $applyMlLayout; & $updateMlHead; if ($syncMl) { & $syncMl }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $mlForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($mlForm)) { $script:OpenEditors.Add($mlForm) }; $mlForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR SMTP MAIL CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure()); $mlForm.Add_Shown({ $tbTo.Focus() | Out-Null }.GetNewClosure()); $mlForm.Show($form)
}
function Show-CrtScreensaver {
    param($OwnerSession = $null)
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $ssForm = New-Object System.Windows.Forms.Form; $ssForm.FormBorderStyle = "None"; $ssForm.WindowState = "Maximized"; $ssForm.BackColor = $bgDark; $ssForm.TopMost = $true; $ssForm.KeyPreview = $true; $ssForm.Cursor = [System.Windows.Forms.Cursors]::Hand
    $ssForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($ssForm, $true, $null)
    $st = @{ Mode = 0; Tick = 0; Drops = @(); Stars = @(); Rnd = (New-Object System.Random) }
    $chars = "0123456789ABCDEF<>/{}[]*+-=#:;~@%$"
    $initData = {
        $w = [Math]::Max(800, $ssForm.ClientSize.Width); $h = [Math]::Max(600, $ssForm.ClientSize.Height)
        $cols = [int]($w / 18); $st.Drops = New-Object int[] $cols
        for ($i = 0; $i -lt $cols; $i++) { $st.Drops[$i] = $st.Rnd.Next(-40, [int]($h / 18)) }
        $st.Stars = @(); for ($i = 0; $i -lt 140; $i++) { $st.Stars += [PSCustomObject]@{ X = ($st.Rnd.NextDouble() * 2 - 1); Y = ($st.Rnd.NextDouble() * 2 - 1); Z = ($st.Rnd.NextDouble() * 0.9 + 0.1) } }
    }.GetNewClosure()
    $ssForm.Add_Paint({
        param($s, $e); $g = $e.Graphics; $w = $s.ClientSize.Width; $h = $s.ClientSize.Height
        $bBright = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml("#FFE082"))
        $bAmb = New-Object System.Drawing.SolidBrush($amber)
        $bMid = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml("#8C5800"))
        $bDim = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml("#3D2600"))
        $fMat = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
        if ($st.Mode -eq 0) {
            for ($cIdx = 0; $cIdx -lt $st.Drops.Count; $cIdx++) {
                $yRow = $st.Drops[$cIdx]; $xPx = $cIdx * 18
                for ($t = 0; $t -lt 14; $t++) {
                    $ry = ($yRow - $t) * 18; if ($ry -lt 0 -or $ry -gt $h) { continue }
                    $ch = $chars[$st.Rnd.Next(0, $chars.Length)]
                    $br = if ($t -eq 0) { $bBright } elseif ($t -lt 4) { $bAmb } elseif ($t -lt 9) { $bMid } else { $bDim }
                    $g.DrawString([string]$ch, $fMat, $br, $xPx, $ry)
                }
                $st.Drops[$cIdx]++; if (($st.Drops[$cIdx] * 18) -gt ($h + 240) -and $st.Rnd.NextDouble() -gt 0.92) { $st.Drops[$cIdx] = $st.Rnd.Next(-15, 0) }
            }
        } elseif ($st.Mode -eq 1) {
            $cx = $w / 2; $cy = $h / 2
            foreach ($star in $st.Stars) {
                $star.Z -= 0.018; if ($star.Z -le 0.02) { $star.X = ($st.Rnd.NextDouble() * 2 - 1); $star.Y = ($st.Rnd.NextDouble() * 2 - 1); $star.Z = 1.0 }
                $sx = $cx + ($star.X / $star.Z) * ($w * 0.45); $sy = $cy + ($star.Y / $star.Z) * ($h * 0.45)
                if ($sx -ge 0 -and $sx -lt $w -and $sy -ge 0 -and $sy -lt $h) { $sz = [Math]::Max(2, [int]((1.0 - $star.Z) * 6)); $br = if ($star.Z -lt 0.35) { $bBright } elseif ($star.Z -lt 0.7) { $bAmb } else { $bMid }; $g.FillRectangle($br, [int]$sx, [int]$sy, $sz, $sz) }
            }
        } else {
            $g.SmoothingMode = "AntiAlias"; $cx = [int]($w / 2); $cy = [int]($h / 2); $rad = [int]([Math]::Min($w, $h) * 0.36)
            $pRing = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml("#5C3A00"), 1); $pMain = New-Object System.Drawing.Pen($amber, 2)
            for ($r = 1; $r -le 4; $r++) { $rr = [int]($rad * ($r / 4.0)); $g.DrawEllipse($pRing, ($cx - $rr), ($cy - $rr), ($rr * 2), ($rr * 2)) }
            $g.DrawLine($pRing, ($cx - $rad), $cy, ($cx + $rad), $cy); $g.DrawLine($pRing, $cx, ($cy - $rad), $cx, ($cy + $rad))
            $ang = ($st.Tick * 0.06) % (2 * [Math]::PI); $ex = $cx + [int]([Math]::Cos($ang) * $rad); $ey = $cy + [int]([Math]::Sin($ang) * $rad)
            $g.DrawLine($pMain, $cx, $cy, $ex, $ey)
            for ($ox = 40; $ox -lt ($w - 40); $ox += 8) { $oy = ($h - 90) + [int]([Math]::Sin(($ox * 0.025) + ($st.Tick * 0.18)) * 28); $g.FillRectangle($bAmb, $ox, $oy, 4, 4) }
            $pRing.Dispose(); $pMain.Dispose()
        }
        $pScan = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(45, 0, 0, 0), 1)
        for ($sy = 0; $sy -lt $h; $sy += 4) { $g.DrawLine($pScan, 0, $sy, $w, $sy) }; $pScan.Dispose()
        $mNames = @("AMBER MATRIX RAIN", "CRT 3D STARFIELD")
        $clk = (Get-Date).ToString("HH:mm:ss")
        $fHud = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold)
        $g.DrawString("[UNIQUE CRT SCREENSAVER  |  $($mNames[$st.Mode])  |  $clk  |  SPACE = Switch Mode  |  ESC / CLICK = Exit]", $fHud, $bAmb, 24, 18)
        $bBright.Dispose(); $bAmb.Dispose(); $bMid.Dispose(); $bDim.Dispose(); $fMat.Dispose(); $fHud.Dispose()
    }.GetNewClosure())
    $tmr = New-Object System.Windows.Forms.Timer; $tmr.Interval = 45
    $tmr.Add_Tick({ $st.Tick++; $ssForm.Invalidate() }.GetNewClosure())
    $ssForm.Add_Shown({ & $initData; $tmr.Start() }.GetNewClosure())
    $ssForm.Add_KeyDown({ param($s, $e); if ($e.KeyCode -in @("Space","Tab")) { $st.Mode = ($st.Mode + 1) % 2; $ssForm.Invalidate(); $e.Handled = $true } else { $ssForm.Close() } }.GetNewClosure())
    $ssForm.Add_Click({ $ssForm.Close() }.GetNewClosure())
    $ssForm.Add_FormClosed({ try { $tmr.Stop(); $tmr.Dispose() } catch {}; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR RETRO CRT SCREENSAVER LEÁLLT" -HexColor "#D98A00"; Write-SessionPrompt -Session $OwnerSession } }.GetNewClosure())
    $ssForm.Show($form)
}
$global:CrtWorldZones = New-Object System.Collections.ArrayList
foreach ($zDef in @(
    @{ City = "Budapest (Local)"; Id = "Central Europe Standard Time" },
    @{ City = "UTC / GMT"; Id = "UTC" },
    @{ City = "London"; Id = "GMT Standard Time" },
    @{ City = "New York"; Id = "Eastern Standard Time" },
    @{ City = "Los Angeles"; Id = "Pacific Standard Time" },
    @{ City = "Tokyo"; Id = "Tokyo Standard Time" },
    @{ City = "Sydney"; Id = "AUS Eastern Standard Time" },
    @{ City = "Dubai"; Id = "Arabian Standard Time" },
    @{ City = "Singapore"; Id = "Singapore Standard Time" },
    @{ City = "Sao Paulo"; Id = "E. South America Standard Time" }
)) { [void]$global:CrtWorldZones.Add([PSCustomObject]$zDef) }
function Get-CrtWorldClocks {
    param([Nullable[DateTime]]$BaseLocalTime = $null)
    $refLocal = if ($BaseLocalTime) { $BaseLocalTime } else { [DateTime]::Now }
    $utcNow = $refLocal.ToUniversalTime()
    $res = New-Object System.Collections.ArrayList
    foreach ($z in $global:CrtWorldZones) {
        try {
            $tzi = [System.TimeZoneInfo]::FindSystemTimeZoneById($z.Id)
            $zt = [System.TimeZoneInfo]::ConvertTimeFromUtc($utcNow, $tzi)
            $off = $tzi.GetUtcOffset($utcNow)
            $sgn = if ($off.TotalMinutes -ge 0) { "+" } else { "-" }
            $offStr = "UTC{0}{1:00}:{2:00}" -f $sgn, [Math]::Abs($off.Hours), [Math]::Abs($off.Minutes)
            $dn = if ($zt.Hour -ge 6 -and $zt.Hour -lt 19) { "[DAY  ]" } else { "[NIGHT]" }
            $tStr = $zt.ToString("HH:mm:ss"); $dStr = $zt.ToString("yyyy-MM-dd ddd")
            [void]$res.Add([PSCustomObject]@{ City = $z.City; Time = $tStr; Date = $dStr; Offset = $offStr; DayNight = $dn; Display = (" {0,-18} | {1}  | {2,-14} | {3,-9} | {4}" -f $z.City, $tStr, $dStr, $offStr, $dn) })
        } catch {}
    }
    return $res
}
$global:CrtFlipDotMem = @{ Prev = ""; Curr = ""; AnimStart = [DateTime]::MinValue }
function Draw-CrtRetroClockFace {
    param([System.Drawing.Graphics]$g, [System.Drawing.Rectangle]$rc, [int]$Mode, $Item, [bool]$Dimmed, [bool]$PureMode = $false)
    $g.SmoothingMode = "AntiAlias"
    $amb = if ($Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }
    $hi = if ($Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#A0AAB4") } else { [System.Drawing.ColorTranslator]::FromHtml("#FFBF00") }
    $offCol = [System.Drawing.ColorTranslator]::FromHtml("#261904")
    $bAmb = New-Object System.Drawing.SolidBrush($amb); $bHi = New-Object System.Drawing.SolidBrush($hi); $bOff = New-Object System.Drawing.SolidBrush($offCol)
    $pAmb = New-Object System.Drawing.Pen($amb, 2); $pHi = New-Object System.Drawing.Pen($hi, 3); $pThin = New-Object System.Drawing.Pen($amb, 1)
    if (-not $PureMode) { $g.DrawRectangle($pThin, $rc.X, $rc.Y, ($rc.Width - 1), ($rc.Height - 1)); $fTop = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold); $fSub = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $g.DrawString("$($Item.City.ToUpper())   |   $($Item.Offset)   |   $($Item.DayNight)", $fTop, $bHi, ($rc.X + 16), ($rc.Y + 12)); $g.DrawString("$($Item.Date)", $fSub, $bAmb, ($rc.X + 16), ($rc.Bottom - 26)); $fTop.Dispose(); $fSub.Dispose() }
    $parts = $Item.Time -split ':'; $hh = [int]$parts[0]; $mm = [int]$parts[1]; $ss = [int]$parts[2]
    $cx = $rc.X + [int]($rc.Width / 2); $cy = $rc.Y + [int]($rc.Height / 2) + $(if ($PureMode) { 0 } else { 4 })
    if ($Mode -eq 0) {
        $rad = [Math]::Max(60, [int]([Math]::Min($rc.Width, $rc.Height) * $(if ($PureMode) { 0.48 } else { 0.37 })))
        $g.DrawEllipse($pAmb, ($cx - $rad), ($cy - $rad), ($rad * 2), ($rad * 2))
        $g.DrawEllipse($pThin, ($cx - $rad + 6), ($cy - $rad + 6), (($rad - 6) * 2), (($rad - 6) * 2))
        for ($t = 0; $t -lt 60; $t++) {
            $a = ($t * 6 - 90) * [Math]::PI / 180; $r1 = if ($t % 5 -eq 0) { $rad - 18 } else { $rad - 10 }; $r2 = $rad - 5
            $g.DrawLine($(if ($t % 5 -eq 0) { $pHi } else { $pThin }), ($cx + [int]([Math]::Cos($a) * $r1)), ($cy + [int]([Math]::Sin($a) * $r1)), ($cx + [int]([Math]::Cos($a) * $r2)), ($cy + [int]([Math]::Sin($a) * $r2)))
        }
        $aH = ((($hh % 12) + $mm / 60.0) * 30 - 90) * [Math]::PI / 180
        $aM = (($mm + $ss / 60.0) * 6 - 90) * [Math]::PI / 180
        $aS = ($ss * 6 - 90) * [Math]::PI / 180
        $pHr = New-Object System.Drawing.Pen($hi, 5); $pMn = New-Object System.Drawing.Pen($amb, 3); $pSc = New-Object System.Drawing.Pen($hi, 1.5)
        $g.DrawLine($pHr, $cx, $cy, ($cx + [int]([Math]::Cos($aH) * ($rad * 0.52))), ($cy + [int]([Math]::Sin($aH) * ($rad * 0.52))))
        $g.DrawLine($pMn, $cx, $cy, ($cx + [int]([Math]::Cos($aM) * ($rad * 0.76))), ($cy + [int]([Math]::Sin($aM) * ($rad * 0.76))))
        $g.DrawLine($pSc, ($cx - [int]([Math]::Cos($aS) * 14)), ($cy - [int]([Math]::Sin($aS) * 14)), ($cx + [int]([Math]::Cos($aS) * ($rad * 0.85))), ($cy + [int]([Math]::Sin($aS) * ($rad * 0.85))))
        $g.FillEllipse($bHi, ($cx - 6), ($cy - 6), 12, 12); $pHr.Dispose(); $pMn.Dispose(); $pSc.Dispose()
    } elseif ($Mode -eq 1) {
        $segMap = @{ '0'=0x3F;'1'=0x06;'2'=0x5B;'3'=0x4F;'4'=0x66;'5'=0x6D;'6'=0x7D;'7'=0x07;'8'=0x7F;'9'=0x6F }
        $txt = $Item.Time; $dw = [Math]::Max(34, [int](($rc.Width - 110) / 8)); $dh = if ($PureMode) { [int]($rc.Height * 0.88) } else { [Math]::Min([int]($rc.Height * 0.52), [int]($dw * 1.8)) }; $th = [Math]::Max(5, [int]($dw * 0.16))
        $sx0 = $cx - [int](($dw * 8 + 14) / 2); $sy0 = $cy - [int]($dh / 2)
        for ($i = 0; $i -lt 8; $i++) {
            $ch = $txt[$i]; $bx = $sx0 + $i * ($dw + 2)
            if ($ch -eq ':') { $cb = if ($ss % 2 -eq 0) { $bHi } else { $bOff }; $g.FillEllipse($cb, ($bx + [int]($dw/2) - $th), ($sy0 + [int]($dh*0.32)), ($th*2), ($th*2)); $g.FillEllipse($cb, ($bx + [int]($dw/2) - $th), ($sy0 + [int]($dh*0.64)), ($th*2), ($th*2)); continue }
            $mask = $segMap[[string]$ch]; $hf = [Math]::Max(2, [int]($th / 2)); $gap = 2; $x0 = $bx + $hf; $x1 = $bx + $dw - $hf; $y0 = $sy0 + $hf; $ym = $sy0 + [int]($dh / 2); $y1 = $sy0 + $dh - $hf
            $sl = { param([int]$px, [int]$py) New-Object System.Drawing.Point(($px + [int](($sy0 + $dh - $py) * 0.08)), $py) }
            $polys = @(
                [System.Drawing.Point[]]@((& $sl ($x0+$gap) $y0), (& $sl ($x0+$hf+$gap) ($y0-$hf)), (& $sl ($x1-$hf-$gap) ($y0-$hf)), (& $sl ($x1-$gap) $y0), (& $sl ($x1-$hf-$gap) ($y0+$hf)), (& $sl ($x0+$hf+$gap) ($y0+$hf))),
                [System.Drawing.Point[]]@((& $sl $x1 ($y0+$gap)), (& $sl ($x1+$hf) ($y0+$hf+$gap)), (& $sl ($x1+$hf) ($ym-$hf-$gap)), (& $sl $x1 ($ym-$gap)), (& $sl ($x1-$hf) ($ym-$hf-$gap)), (& $sl ($x1-$hf) ($y0+$hf+$gap))),
                [System.Drawing.Point[]]@((& $sl $x1 ($ym+$gap)), (& $sl ($x1+$hf) ($ym+$hf+$gap)), (& $sl ($x1+$hf) ($y1-$hf-$gap)), (& $sl $x1 ($y1-$gap)), (& $sl ($x1-$hf) ($y1-$hf-$gap)), (& $sl ($x1-$hf) ($ym+$hf+$gap))),
                [System.Drawing.Point[]]@((& $sl ($x0+$gap) $y1), (& $sl ($x0+$hf+$gap) ($y1-$hf)), (& $sl ($x1-$hf-$gap) ($y1-$hf)), (& $sl ($x1-$gap) $y1), (& $sl ($x1-$hf-$gap) ($y1+$hf)), (& $sl ($x0+$hf+$gap) ($y1+$hf))),
                [System.Drawing.Point[]]@((& $sl $x0 ($ym+$gap)), (& $sl ($x0+$hf) ($ym+$hf+$gap)), (& $sl ($x0+$hf) ($y1-$hf-$gap)), (& $sl $x0 ($y1-$gap)), (& $sl ($x0-$hf) ($y1-$hf-$gap)), (& $sl ($x0-$hf) ($ym+$hf+$gap))),
                [System.Drawing.Point[]]@((& $sl $x0 ($y0+$gap)), (& $sl ($x0+$hf) ($y0+$hf+$gap)), (& $sl ($x0+$hf) ($ym-$hf-$gap)), (& $sl $x0 ($ym-$gap)), (& $sl ($x0-$hf) ($ym-$hf-$gap)), (& $sl ($x0-$hf) ($y0+$hf+$gap))),
                [System.Drawing.Point[]]@((& $sl ($x0+$gap) $ym), (& $sl ($x0+$hf+$gap) ($ym-$hf)), (& $sl ($x1-$hf-$gap) ($ym-$hf)), (& $sl ($x1-$gap) $ym), (& $sl ($x1-$hf-$gap) ($ym+$hf)), (& $sl ($x0+$hf+$gap) ($ym+$hf)))
            )
            for ($sIdx = 0; $sIdx -lt 7; $sIdx++) { $on = (($mask -band (1 -shl $sIdx)) -ne 0); $g.FillPolygon($(if ($on) { $bHi } else { $bOff }), $polys[$sIdx]) }
        }
    } else {
        $fnt5x7 = @{ '0'=@("01110","10001","10011","10101","11001","10001","01110"); '1'=@("00100","01100","00100","00100","00100","00100","01110"); '2'=@("01110","10001","00001","00110","01000","10000","11111"); '3'=@("11111","00010","00100","00110","00001","10001","01110"); '4'=@("00010","00110","01010","10010","11111","00010","00010"); '5'=@("11111","10000","11110","00001","00001","10001","01110"); '6'=@("00110","01000","10000","11110","10001","10001","01110"); '7'=@("11111","00001","00010","00100","01000","01000","01000"); '8'=@("01110","10001","10001","01110","10001","10001","01110"); '9'=@("01110","10001","10001","01111","00001","00010","01100"); ':'=@("00000","00100","00100","00000","00100","00100","00000") }
        $txt = $Item.Time
        if ($global:CrtFlipDotMem.Curr -ne $txt) { $global:CrtFlipDotMem.Prev = if ($global:CrtFlipDotMem.Curr) { $global:CrtFlipDotMem.Curr } else { $txt }; $global:CrtFlipDotMem.Curr = $txt; $global:CrtFlipDotMem.AnimStart = [DateTime]::UtcNow }
        $elMs = ([DateTime]::UtcNow - $global:CrtFlipDotMem.AnimStart).TotalMilliseconds
        $wave = if ($elMs -lt 340) { [int]($elMs / 28) } else { 99 }
        $step = if ($PureMode) { [Math]::Max(5, [Math]::Min([int](($rc.Width - 24) / 47), [int](($rc.Height - 10) / 7))) } else { [Math]::Max(6, [int](($rc.Width - 60) / 48)) }; $dot = [Math]::Max(4, $step - 2)
        $sx0 = $cx - [int]((47 * $step) / 2); $sy0 = $cy - [int]((7 * $step) / 2)
        for ($ci = 0; $ci -lt 8; $ci++) {
            $glyNew = $fnt5x7[[string]$txt[$ci]]; $pCh = if ($global:CrtFlipDotMem.Prev.Length -eq 8) { [string]$global:CrtFlipDotMem.Prev[$ci] } else { [string]$txt[$ci] }; $glyOld = $fnt5x7[$pCh]; $ox = $sx0 + ($ci * 6 * $step)
            for ($r = 0; $r -lt 7; $r++) { for ($col = 0; $col -lt 5; $col++) {
                $diag = $r + $col; $newOn = ($glyNew[$r][$col] -eq '1'); $oldOn = ($glyOld[$r][$col] -eq '1')
                if ($diag -lt $wave) { $g.FillEllipse($(if ($newOn) { $bHi } else { $bOff }), ($ox + $col * $step), ($sy0 + $r * $step), $dot, $dot) }
                elseif ($diag -gt $wave) { $g.FillEllipse($(if ($oldOn) { $bHi } else { $bOff }), ($ox + $col * $step), ($sy0 + $r * $step), $dot, $dot) }
                else { $midW = [Math]::Max(2, [int]($dot * 0.35)); $g.FillEllipse($(if ($newOn -or $oldOn) { $bAmb } else { $bOff }), ($ox + $col * $step + [int](($dot - $midW)/2)), ($sy0 + $r * $step), $midW, $dot) }
            } }
        }
    }
    $bAmb.Dispose(); $bHi.Dispose(); $bOff.Dispose(); $pAmb.Dispose(); $pHi.Dispose(); $pThin.Dispose()
}
$global:CrtActiveClockIdx = 0
function Show-CrtPureClockWidget {
    param([int]$InitialDialMode = 0)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $wSqSizes = @(@(280, 280), @(360, 360), @(460, 460), @(580, 580)); $wRectSizes = @(@(360, 145), @(460, 175), @(580, 215), @(720, 260)); $wSt = @{ SizeIdx = 1; Dimmed = $false; DialMode = $InitialDialMode }
    $wf = New-Object System.Windows.Forms.Form; $wf.FormBorderStyle = "None"; $wf.Size = New-Object System.Drawing.Size(340, 340); $wf.StartPosition = "CenterScreen"; $wf.BackColor = $bgDark; $wf.KeyPreview = $true; $wf.ShowInTaskbar = $false
    $wf.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($wf, $true, $null)
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($wSt.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $wf.Close() }.GetNewClosure()); $wf.Controls.Add($lblEsc)
    $face = New-Object System.Windows.Forms.PictureBox; $face.Location = New-Object System.Drawing.Point(16, 26); $face.Size = New-Object System.Drawing.Size(308, 294); $face.BackColor = $bgDark; $face.Cursor = "SizeAll"; $wf.Controls.Add($face)
    Enable-CrtWindowDrag -TargetForm $wf -Handles @($face, $wf)
    $face.Add_Paint({ param($s, $e); $allZ = @(Get-CrtWorldClocks); if ($allZ.Count -gt 0) { $ix = [Math]::Max(0, [Math]::Min($allZ.Count - 1, $global:CrtActiveClockIdx)); Draw-CrtRetroClockFace -g $e.Graphics -rc (New-Object System.Drawing.Rectangle(0, 0, $s.Width, $s.Height)) -Mode $wSt.DialMode -Item $allZ[$ix] -Dimmed $wSt.Dimmed -PureMode $true } }.GetNewClosure())
    $applyWLayout = { $curArr = if ($wSt.DialMode -eq 0) { $wSqSizes } else { $wRectSizes }; $nw = $curArr[$wSt.SizeIdx][0]; $nh = $curArr[$wSt.SizeIdx][1]; $wf.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $wf.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $wf.Size = New-Object System.Drawing.Size($nw, $nh); $wf.ClientSize = New-Object System.Drawing.Size($nw, $nh); $face.Size = New-Object System.Drawing.Size(($nw - 32), ($nh - 46)); $wf.Invalidate(); $face.Invalidate() }.GetNewClosure()
    $wf.Add_KeyDown({ param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($wSt.SizeIdx -lt 3) { $wSt.SizeIdx++; & $applyWLayout }; $e.Handled = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($wSt.SizeIdx -gt 0) { $wSt.SizeIdx--; & $applyWLayout }; $e.Handled = $true } elseif ($e.KeyCode -in @("Tab","Down","Right")) { $wSt.DialMode = ($wSt.DialMode + 1) % 3; & $applyWLayout; $e.Handled = $true } elseif ($e.KeyCode -in @("Up","Left")) { $wSt.DialMode = ($wSt.DialMode + 2) % 3; & $applyWLayout; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $wf.Close(); $e.Handled = $true } }.GetNewClosure())
    $wf.Add_Deactivate({ $wSt.Dimmed = $true; $lblEsc.ForeColor = $gray; $wf.Invalidate(); $face.Invalidate() }.GetNewClosure()); $wf.Add_Activated({ $wSt.Dimmed = $false; $lblEsc.ForeColor = $amber; $wf.Invalidate(); $face.Invalidate() }.GetNewClosure())
    $wf.Add_MouseDown({ param($s, $e); if ($e.Button -eq "Left" -and $e.Y -ge ($wf.Height - 24)) { $mX = [int]($wf.Width / 2); if ($e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)) { $wSt.DialMode = ($wSt.DialMode + 2) % 3; & $applyWLayout } elseif ($e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)) { $wSt.DialMode = ($wSt.DialMode + 1) % 3; & $applyWLayout } } }.GetNewClosure()); $syncW = Enable-CrtChrome -TargetForm $wf -ScrollCtrl $face -OnZoomOut { if ($wSt.SizeIdx -gt 0) { $wSt.SizeIdx--; & $applyWLayout } }.GetNewClosure() -OnZoomIn { if ($wSt.SizeIdx -lt 3) { $wSt.SizeIdx++; & $applyWLayout } }.GetNewClosure() -GetDimmed { $wSt.Dimmed }
    $wTmr = New-Object System.Windows.Forms.Timer; $wTmr.Interval = 50; $wTmr.Add_Tick({ $face.Invalidate() }.GetNewClosure())
    & $applyWLayout; if ($syncW) { & $syncW }; $wf.Add_FormClosed({ try { $wTmr.Stop(); $wTmr.Dispose() } catch {} }.GetNewClosure()); $wf.Add_Shown({ $wTmr.Start(); $wf.Focus() | Out-Null }.GetNewClosure()); $wf.Show()
}
function Show-CrtAnalogClockPopup {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $clkSizes = @(@(380, 420), @(480, 520), @(600, 640), @(740, 780)); $clkState = @{ SizeIdx = 1; Dimmed = $false; DialMode = 0 }
    $clkForm = New-Object System.Windows.Forms.Form; $clkForm.FormBorderStyle = "None"; $clkForm.Size = New-Object System.Drawing.Size(480, 520); $clkForm.StartPosition = "CenterScreen"; $clkForm.BackColor = $bgDark; $clkForm.KeyPreview = $true
    $clkForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($clkForm, $true, $null)
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($clkState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $clkForm.Close() }.GetNewClosure()); $clkForm.Controls.Add($lblEsc)
    $lblSet = New-Object System.Windows.Forms.Label; $lblSet.Text = if ($global:CrtLang -eq "EN") { "[SET - WORLD]" } else { "[SET - VILÁGÓRA]" }; $lblSet.Size = New-Object System.Drawing.Size(134, 18); $lblSet.TextAlign = "MiddleCenter"; $lblSet.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSet.BackColor = $bgDark; $lblSet.ForeColor = $amber; $lblSet.Cursor = "Hand"
    $lblSet.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblSet.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($clkState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblSet.Add_Click({ Show-CrtWorldClock -OwnerSession $OwnerSession }.GetNewClosure()); $clkForm.Controls.Add($lblSet)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(444, 22); $lblHead.TextAlign = "MiddleCenter"; $lblHead.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; $clkForm.Controls.Add($lblHead)
    $faceBox = New-Object System.Windows.Forms.PictureBox; $faceBox.Location = New-Object System.Drawing.Point(18, 54); $faceBox.Size = New-Object System.Drawing.Size(444, 404); $faceBox.BackColor = $bgDark; $faceBox.Cursor = "SizeAll"; $clkForm.Controls.Add($faceBox)
    Enable-CrtWindowDrag -TargetForm $clkForm -Handles @($lblHead, $faceBox, $clkForm)
    $faceBox.Add_Paint({ param($s, $e); $allZ = @(Get-CrtWorldClocks); if ($allZ.Count -gt 0) { $ix = [Math]::Max(0, [Math]::Min($allZ.Count - 1, $global:CrtActiveClockIdx)); Draw-CrtRetroClockFace -g $e.Graphics -rc (New-Object System.Drawing.Rectangle(0, 0, $s.Width, $s.Height)) -Mode $clkState.DialMode -Item $allZ[$ix] -Dimmed $clkState.Dimmed } }.GetNewClosure())
        $clkBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Prev"; Txt = "< City" }, @{ Act = "Dial"; Txt = "Tab Style" }, @{ Act = "Next"; Txt = "City >" }, @{ Act = "Pin"; Txt = "Pure Dial" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Prev"; Txt = "< Város" }, @{ Act = "Dial"; Txt = "Tab Óralap" }, @{ Act = "Next"; Txt = "Város >" }, @{ Act = "Pin"; Txt = "Csak Óralap" }, @{ Act = "Exit"; Txt = "Esc Kilép" }) }
    foreach ($bd in $bDefs) { $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 8.5, [System.Drawing.FontStyle]::Bold); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($clkState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $clkForm.Controls.Add($b); $null = $clkBtns.Add($b) }
    $tickPop = { $mNames = @("ANALOG CRT DIAL", "7-SEGMENT LED", "FLIP-DOT MATRIX"); $lblHead.Text = "[CRT CHRONOMETER]  |  $($mNames[$clkState.DialMode])"; $faceBox.Invalidate() }.GetNewClosure()
    $execPopAct = { param([string]$Act); $cntZ = [Math]::Max(1, $global:CrtWorldZones.Count); switch ($Act) { "Prev" { $global:CrtActiveClockIdx = ($global:CrtActiveClockIdx - 1 + $cntZ) % $cntZ; & $tickPop }; "Next" { $global:CrtActiveClockIdx = ($global:CrtActiveClockIdx + 1) % $cntZ; & $tickPop }; "Dial" { $clkState.DialMode = ($clkState.DialMode + 1) % 3; & $tickPop }; "Pin" { Show-CrtPureClockWidget -InitialDialMode $clkState.DialMode; $clkForm.Close() }; "Exit" { $clkForm.Close() } } }.GetNewClosure()
    $applyPopLayout = { $nw = $clkSizes[$clkState.SizeIdx][0]; $nh = $clkSizes[$clkState.SizeIdx][1]; $curHs = @(8.0, 8.5, 9.5, 11.0)[$clkState.SizeIdx]; $clkForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $clkForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $clkForm.Size = New-Object System.Drawing.Size($nw, $nh); $clkForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblSet.Location = New-Object System.Drawing.Point(($nw - 151), 2); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $faceBox.Size = New-Object System.Drawing.Size(($nw - 36), ($nh - 114)); $bw = [Math]::Floor(($nw - 36 - 24) / 5); for ($i = 0; $i -lt $clkBtns.Count; $i++) { $clkBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 6)), ($nh - 50)); $clkBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $clkBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $clkForm.Invalidate(); $faceBox.Invalidate() }.GetNewClosure()
    foreach ($b in $clkBtns) { $b.Add_Click({ & $execPopAct ([string]$this.Tag) }.GetNewClosure()) }
    $clkForm.Add_KeyDown({ param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($clkState.SizeIdx -lt 3) { $clkState.SizeIdx++; & $applyPopLayout }; $e.Handled = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($clkState.SizeIdx -gt 0) { $clkState.SizeIdx--; & $applyPopLayout }; $e.Handled = $true } elseif ($e.KeyCode -eq "Left") { & $execPopAct "Prev"; $e.Handled = $true } elseif ($e.KeyCode -eq "Right") { & $execPopAct "Next"; $e.Handled = $true } elseif ($e.KeyCode -eq "Tab") { & $execPopAct "Dial"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $clkForm.Close(); $e.Handled = $true } }.GetNewClosure())
    $clkForm.Add_Deactivate({ $clkState.Dimmed = $true; foreach ($ctrl in $clkBtns) { $ctrl.BackColor = $bgDark; $ctrl.FlatAppearance.BorderSize = 1; $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $lblEsc.ForeColor = $gray; $lblSet.ForeColor = $gray; $lblHead.ForeColor = $gray; $clkForm.Invalidate(); $faceBox.Invalidate() }.GetNewClosure()); $clkForm.Add_Activated({ $clkState.Dimmed = $false; foreach ($ctrl in $clkBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $lblEsc.ForeColor = $amber; $lblSet.ForeColor = $amber; $lblHead.ForeColor = $amber; $clkForm.Invalidate(); $faceBox.Invalidate() }.GetNewClosure())
    $syncPop = Enable-CrtChrome -TargetForm $clkForm -ScrollCtrl $faceBox -OnZoomOut { if ($clkState.SizeIdx -gt 0) { $clkState.SizeIdx--; & $applyPopLayout } }.GetNewClosure() -OnZoomIn { if ($clkState.SizeIdx -lt 3) { $clkState.SizeIdx++; & $applyPopLayout } }.GetNewClosure() -GetDimmed { $clkState.Dimmed }; $popTmr = New-Object System.Windows.Forms.Timer; $popTmr.Interval = 50; $popTmr.Add_Tick($tickPop); & $applyPopLayout; & $tickPop; if ($syncPop) { & $syncPop }; $lblSet.BringToFront()
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $clkForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($clkForm)) { $script:OpenEditors.Add($clkForm) }; $clkForm.Add_FormClosed({ try { $popTmr.Stop(); $popTmr.Dispose(); if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) } } catch {} }.GetNewClosure()); $clkForm.Add_Shown({ $popTmr.Start(); $clkForm.Focus() | Out-Null }.GetNewClosure()); $clkForm.Show($form)
}
function Show-CrtWorldClock {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $wcSizes = @(@(860, 500), @(1000, 580), @(1180, 680), @(1360, 780)); $wcState = @{ SizeIdx = 1; Dimmed = $false; DialMode = 0; BaseTime = $null; Items = @() }
    $wcForm = New-Object System.Windows.Forms.Form; $wcForm.FormBorderStyle = "None"; $wcForm.Size = New-Object System.Drawing.Size(1000, 580); $wcForm.StartPosition = "CenterScreen"; $wcForm.BackColor = $bgDark; $wcForm.KeyPreview = $true
    $wcForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($wcForm, $true, $null)
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($wcState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $wcForm.Close() }.GetNewClosure()); $wcForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(964, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $wcForm -Handles @($lblHead, $wcForm); $wcForm.Controls.Add($lblHead)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = "Dial: Analog (Tab)"; $btnMode.Location = New-Object System.Drawing.Point(18, 54); $btnMode.Size = New-Object System.Drawing.Size(250, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = $bgDark; $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($wcState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $wcForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(280, 56); $lblCnt.Size = New-Object System.Drawing.Size(700, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $wcForm.Controls.Add($lblCnt)
    $lbWcWrap = New-Object System.Windows.Forms.Panel; $lbWcWrap.Location = New-Object System.Drawing.Point(18, 88); $lbWcWrap.Size = New-Object System.Drawing.Size(340, 418); $lbWcWrap.BackColor = $bgDark
    $lbWc = New-Object System.Windows.Forms.ListBox; $lbWc.Location = New-Object System.Drawing.Point(0, 0); $lbWc.Size = New-Object System.Drawing.Size(362, 418); $lbWc.BackColor = $bgDark; $lbWc.ForeColor = $amber; $lbWc.BorderStyle = "FixedSingle"; $lbWc.IntegralHeight = $false; $lbWc.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbWc.DrawMode = "OwnerDrawFixed"; $lbWc.ItemHeight = 22
    $lbWc.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($wcState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbWcWrap.Controls.Add($lbWc); $wcForm.Controls.Add($lbWcWrap)
    $dialBox = New-Object System.Windows.Forms.PictureBox; $dialBox.Location = New-Object System.Drawing.Point(368, 88); $dialBox.Size = New-Object System.Drawing.Size(600, 418); $dialBox.BackColor = $bgDark
    $dialBox.Add_Paint({ param($s, $e); if ($wcState.Items.Count -gt 0) { $ix = [Math]::Max(0, $lbWc.SelectedIndex); Draw-CrtRetroClockFace -g $e.Graphics -rc (New-Object System.Drawing.Rectangle(0, 0, $s.Width, $s.Height)) -Mode $wcState.DialMode -Item $wcState.Items[$ix] -Dimmed $wcState.Dimmed } }.GetNewClosure()); $wcForm.Controls.Add($dialBox)
        $wcBtns = New-Object System.Collections.ArrayList
    $bDefs = if ($global:CrtLang -eq "EN") { @(@{ Act = "Dial"; Txt = "Tab Dial Style" }, @{ Act = "Conv"; Txt = "T Convert Time" }, @{ Act = "Live"; Txt = "L Live Clock" }, @{ Act = "Copy"; Txt = "Enter Copy" }, @{ Act = "Print"; Txt = "P Print Log" }, @{ Act = "Exit"; Txt = "Esc Exit" }) } else { @(@{ Act = "Dial"; Txt = "Tab Óralap vált" }, @{ Act = "Conv"; Txt = "T Idő átváltás" }, @{ Act = "Live"; Txt = "L Élő óra" }, @{ Act = "Copy"; Txt = "Enter Másolás" }, @{ Act = "Print"; Txt = "P Kiírás" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }) }
    foreach ($bd in $bDefs) { $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = $bgDark; $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($wcState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $wcForm.Controls.Add($b); $null = $wcBtns.Add($b) }
    $tickWc = { $svSel = if ($lbWc.SelectedIndex -ge 0) { $lbWc.SelectedIndex } else { 0 }; $list = @(Get-CrtWorldClocks -BaseLocalTime $wcState.BaseTime); $wcState.Items = $list; if ($lbWc.Items.Count -ne $list.Count) { $lbWc.BeginUpdate(); $lbWc.Items.Clear(); foreach ($it in $list) { [void]$lbWc.Items.Add((" {0,-16} | {1}" -f $it.City, $it.Time)) }; $lbWc.SelectedIndex = [Math]::Min($lbWc.Items.Count - 1, $svSel); $lbWc.EndUpdate() } else { for ($i = 0; $i -lt $list.Count; $i++) { $nt = (" {0,-16} | {1}" -f $list[$i].City, $list[$i].Time); if ($lbWc.Items[$i].ToString() -ne $nt) { $lbWc.Items[$i] = $nt } } }; $modeTag = if ($wcState.BaseTime) { "CONVERT: $($wcState.BaseTime.ToString('yyyy-MM-dd HH:mm'))" } else { "LIVE CLOCK" }; $lblHead.Text = "[MONITOR WORLD CLOCK CRT]  |  $modeTag  |  Tab = Analog / 7-Segment / Flip-Dot"; $lblCnt.Text = @("Style: 1. Analog CRT Dial", "Style: 2. 7-Segment LED", "Style: 3. Flip-Dot Matrix")[$wcState.DialMode]; $dialBox.Invalidate() }.GetNewClosure()
    $execWcAct = { param([string]$Act); $sel = if ($lbWc.SelectedIndex -ge 0 -and $lbWc.SelectedIndex -lt $wcState.Items.Count) { $wcState.Items[$lbWc.SelectedIndex] } else { $null }; switch ($Act) { "Dial" { $wcState.DialMode = ($wcState.DialMode + 1) % 3; $btnMode.Text = @("Dial: Analog (Tab)", "Dial: 7-Segment (Tab)", "Dial: Flip-Dot (Tab)")[$wcState.DialMode]; & $tickWc }; "Conv" { $inp = Show-CrtPromptBox -Title "[TIME CONVERTER]" -Message "Enter local time (e.g. 14:30 or 2026-12-04 09:00):" -OwnerForm $wcForm; $dt = [DateTime]::Now; if ($inp -and [DateTime]::TryParse($inp.Trim(), [ref]$dt)) { $wcState.BaseTime = $dt; & $tickWc } }; "Live" { $wcState.BaseTime = $null; & $tickWc }; "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.Display.Trim(); [System.Windows.Forms.Clipboard]::SetText($sel.Display.Trim()); Add-CrtClipItem -Text $sel.Display.Trim() -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = "Copied!" } }; "Print" { if ($OwnerSession) { $OwnerSession.Box.AppendText([Environment]::NewLine); foreach ($x in $wcState.Items) { Write-SessionLog -Session $OwnerSession -Text $x.Display -HexColor "#D98A00" }; Write-SessionPrompt -Session $OwnerSession } }; "Exit" { $wcForm.Close() } } }.GetNewClosure()
    $applyWcLayout = { $nw = $wcSizes[$wcState.SizeIdx][0]; $nh = $wcSizes[$wcState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$wcState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$wcState.SizeIdx]; $wcForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $wcForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $wcForm.Size = New-Object System.Drawing.Size($nw, $nh); $wcForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $lblCnt.Size = New-Object System.Drawing.Size(($nw - 298), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lw = [int]($nw * 0.34); $lbWcWrap.Size = New-Object System.Drawing.Size($lw, $snapH); $lbWc.Size = New-Object System.Drawing.Size(($lw + 22), $snapH); $lbWc.Font = New-Object System.Drawing.Font("Consolas", $curFs); $dialBox.Location = New-Object System.Drawing.Point(($lbWcWrap.Right + 10), 88); $dialBox.Size = New-Object System.Drawing.Size(($nw - $lbWcWrap.Right - 38), $snapH); $bw = [Math]::Floor(($nw - 36 - 40) / 6); for ($i = 0; $i -lt $wcBtns.Count; $i++) { $wcBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $wcBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $wcBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $wcForm.Invalidate(); $dialBox.Invalidate() }.GetNewClosure()
        $btnMode.Add_Click({ & $execWcAct "Dial" }.GetNewClosure()); foreach ($b in $wcBtns) { $b.Add_Click({ & $execWcAct ([string]$this.Tag) }.GetNewClosure()) }; $lbWc.Add_SelectedIndexChanged({ if ($lbWc.SelectedIndex -ge 0) { $global:CrtActiveClockIdx = $lbWc.SelectedIndex }; $dialBox.Invalidate() }.GetNewClosure())
    $navWc = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($wcState.SizeIdx -lt 3) { $wcState.SizeIdx++; & $applyWcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($wcState.SizeIdx -gt 0) { $wcState.SizeIdx--; & $applyWcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $execWcAct "Dial"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbWc.SelectedIndex -lt ($lbWc.Items.Count - 1)) { $lbWc.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbWc.SelectedIndex -gt 0) { $lbWc.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execWcAct "Copy"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "T") { & $execWcAct "Conv"; $e.Handled = $true } elseif ($e.KeyCode -eq "L") { & $execWcAct "Live"; $e.Handled = $true } elseif ($e.KeyCode -eq "P") { & $execWcAct "Print"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $wcForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $lbWc.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbWc.Add_KeyDown($navWc); $wcForm.Add_Deactivate({ $wcState.Dimmed = $true; foreach ($ctrl in @($btnMode) + $wcBtns) { $ctrl.BackColor = $bgDark; $ctrl.FlatAppearance.BorderSize = 1; $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lbWc.ForeColor = $gray; $wcForm.Invalidate(); $dialBox.Invalidate() }.GetNewClosure()); $wcForm.Add_Activated({ $wcState.Dimmed = $false; foreach ($ctrl in @($btnMode) + $wcBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lbWc.ForeColor = $amber; $wcForm.Invalidate(); $dialBox.Invalidate() }.GetNewClosure())
    $syncWc = Enable-CrtChrome -TargetForm $wcForm -ScrollCtrl $lbWc -OnZoomOut { if ($wcState.SizeIdx -gt 0) { $wcState.SizeIdx--; & $applyWcLayout } }.GetNewClosure() -OnZoomIn { if ($wcState.SizeIdx -lt 3) { $wcState.SizeIdx++; & $applyWcLayout } }.GetNewClosure() -GetDimmed { $wcState.Dimmed }; $wcTmr = New-Object System.Windows.Forms.Timer; $wcTmr.Interval = 50; $wcTmr.Add_Tick($tickWc); & $applyWcLayout; & $tickWc; if ($syncWc) { & $syncWc }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $wcForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($wcForm)) { $script:OpenEditors.Add($wcForm) }; $wcForm.Add_FormClosed({ try { $wcTmr.Stop(); $wcTmr.Dispose(); if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR WORLD CLOCK CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure()); $wcForm.Add_Shown({ $wcTmr.Start(); $lbWc.Focus() | Out-Null }.GetNewClosure()); $wcForm.Show($form)
}
function Get-CrtWinWindows {
    $res = New-Object System.Collections.ArrayList
    foreach ($pr in (Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 -and -not [string]::IsNullOrWhiteSpace($_.MainWindowTitle) } | Sort-Object ProcessName, MainWindowTitle)) {
        [void]$res.Add([PSCustomObject]@{ Pid = $pr.Id; Proc = $pr.ProcessName; Title = $pr.MainWindowTitle; Handle = $pr.MainWindowHandle; Display = (" [PID {0,-6}] [{1,-18}] | {2}" -f $pr.Id, $pr.ProcessName, $pr.MainWindowTitle) })
    }
    return $res
}
function Get-CrtWinServices {
    $res = New-Object System.Collections.ArrayList
    foreach ($sv in (Get-Service -ErrorAction SilentlyContinue | Sort-Object Status, DisplayName)) {
        $stTxt = if ($sv.Status -eq "Running") { "FUT     " } else { "LEÁLLÍTVA" }
        [void]$res.Add([PSCustomObject]@{ Name = $sv.Name; DisplayName = $sv.DisplayName; Status = [string]$sv.Status; Display = (" [{0}] [{1,-26}] | {2}" -f $stTxt, $sv.Name, $sv.DisplayName) })
    }
    return $res
}
function Get-CrtWinApplets {
    return @(
        [PSCustomObject]@{ Key = "taskmgr"; Cmd = "taskmgr.exe"; Desc = "Windows Feladatkezelő (Task Manager)" },
        [PSCustomObject]@{ Key = "devmgmt"; Cmd = "devmgmt.msc"; Desc = "Eszközkezelő (Device Manager)" },
        [PSCustomObject]@{ Key = "services"; Cmd = "services.msc"; Desc = "Windows Szolgáltatások konzol (Services)" },
        [PSCustomObject]@{ Key = "eventvwr"; Cmd = "eventvwr.msc"; Desc = "Windows Eseménynapló (Event Viewer)" },
        [PSCustomObject]@{ Key = "diskmgmt"; Cmd = "diskmgmt.msc"; Desc = "Lemezkezelés (Disk Management)" },
        [PSCustomObject]@{ Key = "ncpa"; Cmd = "ncpa.cpl"; Desc = "Hálózati kapcsolatok és adapterek" },
        [PSCustomObject]@{ Key = "sysdm"; Cmd = "sysdm.cpl"; Desc = "Rendszertulajdonságok és környezeti változók" },
        [PSCustomObject]@{ Key = "appwiz"; Cmd = "appwiz.cpl"; Desc = "Programok és szolgáltatások (Telepített appok)" },
        [PSCustomObject]@{ Key = "msinfo32"; Cmd = "msinfo32.exe"; Desc = "Részletes rendszerinformáció (System Info)" },
        [PSCustomObject]@{ Key = "resmon"; Cmd = "resmon.exe"; Desc = "Erőforrás-figyelő (Resource Monitor)" }
    )
}
function Show-CrtWindowsGui {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $wgSizes = @(@(840, 500), @(980, 600), @(1140, 720), @(1320, 820)); $wgState = @{ SizeIdx = 1; Dimmed = $false; Mode = 0; Filtered = @() }
    $wgForm = New-Object System.Windows.Forms.Form; $wgForm.FormBorderStyle = "None"; $wgForm.Size = New-Object System.Drawing.Size(980, 600); $wgForm.StartPosition = "CenterScreen"; $wgForm.BackColor = $bgDark; $wgForm.KeyPreview = $true
    $wgForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($wgForm, $true, $null)
    $wgForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($wgState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $wgForm.Close() }.GetNewClosure()); $wgForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(944, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $wgForm -Handles @($lblHead, $wgForm); $wgForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $wgForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $wgForm.Controls.Add($tbSearch)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = "Nézet: Ablakok (Tab)"; $btnMode.Size = New-Object System.Drawing.Size(188, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($wgState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $wgForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(716, 56); $lblCnt.Size = New-Object System.Drawing.Size(244, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $wgForm.Controls.Add($lblCnt)
    $lbWinWrap = New-Object System.Windows.Forms.Panel; $lbWinWrap.Location = New-Object System.Drawing.Point(18, 88); $lbWinWrap.Size = New-Object System.Drawing.Size(930, 440); $lbWinWrap.BackColor = $bgDark
    $lbWin = New-Object System.Windows.Forms.ListBox; $lbWin.Location = New-Object System.Drawing.Point(0, 0); $lbWin.Size = New-Object System.Drawing.Size(952, 440); $lbWin.BackColor = $bgDark; $lbWin.ForeColor = $amber; $lbWin.BorderStyle = "FixedSingle"; $lbWin.IntegralHeight = $false; $lbWin.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbWin.DrawMode = "OwnerDrawFixed"; $lbWin.ItemHeight = 22
    $lbWin.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($wgState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbWinWrap.Controls.Add($lbWin); $wgForm.Controls.Add($lbWinWrap)
    $wgBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "Primary"; Txt = "Enter Végrehajtás" }, @{ Act = "Alt"; Txt = "R Újraindít / Bezár" }, @{ Act = "Copy"; Txt = "C Vágólapra" }, @{ Act = "Refresh"; Txt = "F5 Frissítés" }, @{ Act = "Exit"; Txt = "Esc Kilépés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($wgState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $wgForm.Controls.Add($b); $null = $wgBtns.Add($b)
    }
    $applyWgFilter = {
        $q = $tbSearch.Text.Trim().ToLower(); $svSel = $lbWin.SelectedIndex; $lbWin.BeginUpdate(); $lbWin.Items.Clear()
        if ($wgState.Mode -eq 0) {
            $lblHead.Text = "[MONITOR WINDOWS GUI]  |  1. NÉZET: NYITOTT ABLAKOK  (Enter = Aktiválás | R = Bezárás | C = Másolás)"
            $raw = @(Get-CrtWinWindows); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $wgState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbWin.Items.Add($m.Display) }; $lblCnt.Text = "Aktív ablakok: $($matched.Count) / $($raw.Count)"
        } elseif ($wgState.Mode -eq 1) {
            $lblHead.Text = "[MONITOR WINDOWS GUI]  |  2. NÉZET: SZOLGÁLTATÁSOK  (Enter = Start/Stop | R = Újraindítás | C = Név)"
            $raw = @(Get-CrtWinServices); $matched = @($raw | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $wgState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbWin.Items.Add($m.Display) }; $lblCnt.Text = "Szolgáltatások: $($matched.Count) / $($raw.Count)"
        } else {
            $lblHead.Text = "[MONITOR WINDOWS GUI]  |  3. NÉZET: WINDOWS VEZÉRLŐPULT ÉS RENDSZERESZKÖZÖK  (Enter = Indítás)"
            $raw = @(Get-CrtWinApplets); $matched = @($raw | Where-Object { -not $q -or $_.Key.ToLower().Contains($q) -or $_.Desc.ToLower().Contains($q) }); $wgState.Filtered = $matched
            foreach ($m in $matched) { [void]$lbWin.Items.Add((" [{0,-12}] | {1}" -f $m.Key, $m.Desc)) }; $lblCnt.Text = "Eszközök: $($matched.Count) / $($raw.Count)"
        }
        if ($lbWin.Items.Count -gt 0) { $lbWin.SelectedIndex = [Math]::Min($lbWin.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lbWin.EndUpdate()
    }.GetNewClosure()
    $execWgAct = { param([string]$Act); $sel = if ($lbWin.SelectedIndex -ge 0 -and $lbWin.SelectedIndex -lt $wgState.Filtered.Count) { $wgState.Filtered[$lbWin.SelectedIndex] } else { $null }; switch ($Act) {
        "Primary" { if ($sel) { if ($wgState.Mode -eq 0) { try { $sh = New-Object -ComObject WScript.Shell; $null = $sh.AppActivate($sel.Pid) } catch {} } elseif ($wgState.Mode -eq 1) { try { if ($sel.Status -eq "Running") { Stop-Service -Name $sel.Name -Force -ErrorAction Stop } else { Start-Service -Name $sel.Name -ErrorAction Stop }; & $applyWgFilter } catch { $lblCnt.Text = "HIBA: Rendszergazdai jog kell!" } } else { try { Start-Process $sel.Cmd; $lblCnt.Text = "Elindítva: $($sel.Cmd)" } catch {} } } }
        "Alt" { if ($sel) { if ($wgState.Mode -eq 0) { try { $pr = Get-Process -Id $sel.Pid -ErrorAction SilentlyContinue; if ($pr -and $pr.CloseMainWindow()) { Start-Sleep -Milliseconds 150; & $applyWgFilter } } catch {} } elseif ($wgState.Mode -eq 1) { try { Restart-Service -Name $sel.Name -Force -ErrorAction Stop; & $applyWgFilter } catch { $lblCnt.Text = "HIBA: Rendszergazdai jog kell!" } } } }
        "Copy" { if ($sel) { $txtC = if ($wgState.Mode -eq 0) { "$($sel.Proc) (PID $($sel.Pid)): $($sel.Title)" } elseif ($wgState.Mode -eq 1) { $sel.Name } else { $sel.Cmd }; $script:LastSeenWinClip = $txtC; [System.Windows.Forms.Clipboard]::SetText($txtC); Add-CrtClipItem -Text $txtC -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = "Vágólapra másolva!" } }
        "Refresh" { & $applyWgFilter }
        "Exit" { $wgForm.Close() }
    } }.GetNewClosure()
    $applyWgLayout = { $nw = $wgSizes[$wgState.SizeIdx][0]; $nh = $wgSizes[$wgState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$wgState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$wgState.SizeIdx]; $wgForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $wgForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $wgForm.Size = New-Object System.Drawing.Size($nw, $nh); $wgForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 560), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbWinWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbWin.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbWin.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $wgBtns.Count; $i++) { $wgBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $wgBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $wgBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $wgForm.Invalidate() }.GetNewClosure()
    $switchMode = { $wgState.Mode = ($wgState.Mode + 1) % 3; $btnMode.Text = @("Nézet: Ablakok (Tab)", "Nézet: Szolgáltatás (Tab)", "Nézet: Eszközök (Tab)")[$wgState.Mode]; $lbWin.SelectedIndex = -1; & $applyWgFilter }.GetNewClosure()
    $btnMode.Add_Click($switchMode); foreach ($b in $wgBtns) { $b.Add_Click({ & $execWgAct ([string]$this.Tag) }.GetNewClosure()) }
    $tbSearch.Add_TextChanged({ & $applyWgFilter }.GetNewClosure()); $lbWin.Add_DoubleClick({ & $execWgAct "Primary" }.GetNewClosure())
    $navWg = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($wgState.SizeIdx -lt 3) { $wgState.SizeIdx++; & $applyWgLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($wgState.SizeIdx -gt 0) { $wgState.SizeIdx--; & $applyWgLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Tab") { & $switchMode; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Down") { if ($lbWin.SelectedIndex -lt ($lbWin.Items.Count - 1)) { $lbWin.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbWin.SelectedIndex -gt 0) { $lbWin.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execWgAct "Primary"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif (($e.KeyCode -eq "R" -or $e.KeyCode -eq "Delete") -and $s -ne $tbSearch) { & $execWgAct "Alt"; $e.Handled = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbSearch) { & $execWgAct "Copy"; $e.Handled = $true } elseif ($e.KeyCode -eq "F5") { & $execWgAct "Refresh"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $wgForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbWin.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navWg); $lbWin.Add_KeyDown($navWg)
    $wgForm.Add_Deactivate({ $wgState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbWin.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $wgBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $wgForm.Invalidate() }.GetNewClosure())
    $wgForm.Add_Activated({ $wgState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbWin.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $wgBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $wgForm.Invalidate() }.GetNewClosure())
    $syncWg = Enable-CrtChrome -TargetForm $wgForm -ScrollCtrl $lbWin -OnZoomOut { if ($wgState.SizeIdx -gt 0) { $wgState.SizeIdx--; & $applyWgLayout } }.GetNewClosure() -OnZoomIn { if ($wgState.SizeIdx -lt 3) { $wgState.SizeIdx++; & $applyWgLayout } }.GetNewClosure() -GetDimmed { $wgState.Dimmed }
    & $applyWgLayout; & $applyWgFilter; if ($syncWg) { & $syncWg }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $wgForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($wgForm)) { $script:OpenEditors.Add($wgForm) }
    $wgForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR WINDOWS GUI CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $wgForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $wgForm.Show($form)
}
function Show-CrtWatcher {
    param([string]$InitDir = "", $OwnerSession = $null)
    if ($InitDir) { $null = Start-CrtWatcher -TargetDir $InitDir }
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $wSizes = @(@(800, 480), @(940, 580), @(1120, 700), @(1300, 800)); $wState = @{ SizeIdx = 1; Dimmed = $false; Filtered = @() }
    $wForm = New-Object System.Windows.Forms.Form; $wForm.FormBorderStyle = "None"; $wForm.Size = New-Object System.Drawing.Size(940, 580); $wForm.StartPosition = "CenterScreen"; $wForm.BackColor = $bgDark; $wForm.KeyPreview = $true
    $wForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($wForm, $true, $null)
    $wForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($wState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $wForm.Close() }.GetNewClosure()); $wForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(904, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $wForm -Handles @($lblHead, $wForm); $wForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $wForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(560, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $wForm.Controls.Add($tbSearch)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(670, 56); $lblCnt.Size = New-Object System.Drawing.Size(248, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $wForm.Controls.Add($lblCnt)
    $lbWatchWrap = New-Object System.Windows.Forms.Panel; $lbWatchWrap.Location = New-Object System.Drawing.Point(18, 88); $lbWatchWrap.Size = New-Object System.Drawing.Size(890, 424); $lbWatchWrap.BackColor = $bgDark
    $lbWatch = New-Object System.Windows.Forms.ListBox; $lbWatch.Location = New-Object System.Drawing.Point(0, 0); $lbWatch.Size = New-Object System.Drawing.Size(912, 424); $lbWatch.BackColor = $bgDark; $lbWatch.ForeColor = $amber; $lbWatch.BorderStyle = "FixedSingle"; $lbWatch.IntegralHeight = $false; $lbWatch.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbWatch.DrawMode = "OwnerDrawFixed"; $lbWatch.ItemHeight = 22
    $lbWatch.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($wState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbWatchWrap.Controls.Add($lbWatch); $wForm.Controls.Add($lbWatchWrap)
    $wBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "SetDir"; Txt = "+ Mappa figyelése" }, @{ Act = "View"; Txt = "Space Nézegető" }, @{ Act = "Copy"; Txt = "C Vágólapra" }, @{ Act = "StopClear"; Txt = "Del Törlés / Stop" }, @{ Act = "Exit"; Txt = "Esc Kilépés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($wState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $wForm.Controls.Add($b); $null = $wBtns.Add($b)
    }
    $lastEvCount = -1
    $applyWatchFilter = { param([bool]$Force = $false); $q = $tbSearch.Text.Trim().ToLower(); $lblHead.Text = if ($global:CrtWatchDir) { "[MONITOR WATCHER CRT]  |  FIGYELT MAPPA: $global:CrtWatchDir" } else { "[MONITOR WATCHER CRT]  |  ÁLLAPOT: LEÁLLÍTVA" }; if (-not $Force -and $global:CrtWatchEvents.Count -eq $lastEvCount -and -not $q) { return }; $lastEvCount = $global:CrtWatchEvents.Count; $svSel = $lbWatch.SelectedIndex; $lbWatch.BeginUpdate(); $lbWatch.Items.Clear(); $matched = @($global:CrtWatchEvents | Where-Object { -not $q -or $_.Name.ToLower().Contains($q) -or $_.Type.ToLower().Contains($q) }); $wState.Filtered = $matched; foreach ($m in $matched) { [void]$lbWatch.Items.Add((" [{0}] [{1,-9}] | {2}" -f $m.Time, $m.Type, $m.Name)) }; if ($lbWatch.Items.Count -gt 0) { $lbWatch.SelectedIndex = [Math]::Min($lbWatch.Items.Count - 1, [Math]::Max(0, $svSel)) }; $lblCnt.Text = "Események: $($matched.Count) / $($global:CrtWatchEvents.Count)"; $lbWatch.EndUpdate() }.GetNewClosure()
    $execWatchAct = { param([string]$Act); $sel = if ($lbWatch.SelectedIndex -ge 0 -and $lbWatch.SelectedIndex -lt $wState.Filtered.Count) { $wState.Filtered[$lbWatch.SelectedIndex] } else { $null }; switch ($Act) { "SetDir" { $defD = if ($global:CrtWatchDir) { $global:CrtWatchDir } elseif ($OwnerSession -and $OwnerSession.CurrentDir) { $OwnerSession.CurrentDir } else { $ScriptDir }; $nd = Show-CrtPromptInput -TitleText "[MONITOR WATCHER CRT — MAPPA FIGYELÉSE]" -PromptText "Add meg a valós időben figyelendő mappa útvonalát:" -DefaultValue $defD; if (-not [string]::IsNullOrWhiteSpace($nd)) { if (Start-CrtWatcher -TargetDir $nd.Trim('"', "'", " ")) { & $applyWatchFilter $true } else { $lblCnt.Text = "HIBA: Nem létező mappa!" } } } "View" { if ($sel -and (Test-Path $sel.FullPath -PathType Leaf)) { Show-CrtFileEditor -FilePath $sel.FullPath -ReadOnly $true -CallerForm $wForm } } "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.FullPath; [System.Windows.Forms.Clipboard]::SetText($sel.FullPath); Add-CrtClipItem -Text $sel.FullPath -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = "Útvonal a vágólapon!" } } "StopClear" { Stop-CrtWatcher; $global:CrtWatchEvents.Clear(); & $applyWatchFilter $true } "Exit" { $wForm.Close() } } }.GetNewClosure()
    $applyWatchLayout = { $nw = $wSizes[$wState.SizeIdx][0]; $nh = $wSizes[$wState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$wState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$wState.SizeIdx]; $wForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $wForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $wForm.Size = New-Object System.Drawing.Size($nw, $nh); $wForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 360), 24); $lblCnt.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $tbSearch.Right - 28), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbWatchWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbWatch.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbWatch.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $wBtns.Count; $i++) { $wBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $wBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $wBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $wForm.Invalidate() }.GetNewClosure()
    foreach ($b in $wBtns) { $b.Add_Click({ & $execWatchAct ([string]$this.Tag) }.GetNewClosure()) }
    $tbSearch.Add_TextChanged({ & $applyWatchFilter $true }.GetNewClosure()); $lbWatch.Add_DoubleClick({ & $execWatchAct "View" }.GetNewClosure())
    $navWatch = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($wState.SizeIdx -lt 3) { $wState.SizeIdx++; & $applyWatchLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($wState.SizeIdx -gt 0) { $wState.SizeIdx--; & $applyWatchLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Down") { if ($lbWatch.SelectedIndex -lt ($lbWatch.Items.Count - 1)) { $lbWatch.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbWatch.SelectedIndex -gt 0) { $lbWatch.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Space" -or $e.KeyCode -eq "F3") { & $execWatchAct "View"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbSearch) { & $execWatchAct "Copy"; $e.Handled = $true } elseif ($e.KeyCode -eq "Delete") { & $execWatchAct "StopClear"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $wForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_KeyDown($navWatch); $lbWatch.Add_KeyDown($navWatch)
    $wTimer = New-Object System.Windows.Forms.Timer; $wTimer.Interval = 900; $wTimer.Add_Tick({ & $applyWatchFilter $false }.GetNewClosure()); $wTimer.Start()
    $wForm.Add_Deactivate({ $wState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbWatch.ForeColor = $gray; foreach ($ctrl in $wBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $wForm.Invalidate() }.GetNewClosure())
    $wForm.Add_Activated({ $wState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbWatch.ForeColor = $amber; foreach ($ctrl in $wBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $wForm.Invalidate() }.GetNewClosure())
    $syncWatch = Enable-CrtChrome -TargetForm $wForm -ScrollCtrl $lbWatch -OnZoomOut { if ($wState.SizeIdx -gt 0) { $wState.SizeIdx--; & $applyWatchLayout } }.GetNewClosure() -OnZoomIn { if ($wState.SizeIdx -lt 3) { $wState.SizeIdx++; & $applyWatchLayout } }.GetNewClosure() -GetDimmed { $wState.Dimmed }
    & $applyWatchLayout; & $applyWatchFilter $true; if ($syncWatch) { & $syncWatch }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $wForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($wForm)) { $script:OpenEditors.Add($wForm) }
    $wForm.Add_FormClosed({ try { $wTimer.Stop(); $wTimer.Dispose(); if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR WATCHER CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $wForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $wForm.Show($form)
}
function Show-CrtLogs {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $lSizes = @(@(800, 480), @(940, 580), @(1120, 700), @(1300, 800)); $lState = @{ SizeIdx = 1; Dimmed = $false; KindMode = 0; AllRows = @(); Filtered = @() }
    $lForm = New-Object System.Windows.Forms.Form; $lForm.FormBorderStyle = "None"; $lForm.Size = New-Object System.Drawing.Size(940, 580); $lForm.StartPosition = "CenterScreen"; $lForm.BackColor = $bgDark; $lForm.KeyPreview = $true
    $lForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($lForm, $true, $null)
    $lForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($lState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $lForm.Close() }.GetNewClosure()); $lForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "[MONITOR LOGS CRT]"; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(904, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $lForm -Handles @($lblHead, $lForm); $lForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $lForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(390, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $lForm.Controls.Add($tbSearch)
    $btnKind = New-Object System.Windows.Forms.Button; $btnKind.Text = "Típus: Mind"; $btnKind.Location = New-Object System.Drawing.Point(496, 55); $btnKind.Size = New-Object System.Drawing.Size(172, 26); $btnKind.TabStop = $false; $btnKind.FlatStyle = "Flat"; $btnKind.FlatAppearance.BorderSize = 1; $btnKind.FlatAppearance.BorderColor = $amber; $btnKind.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnKind.BackColor = $bgDark; $btnKind.ForeColor = $amber; $btnKind.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnKind.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnKind.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnKind.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnKind.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $btnKind.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($lState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lForm.Controls.Add($btnKind)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(676, 56); $lblCnt.Size = New-Object System.Drawing.Size(242, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $lForm.Controls.Add($lblCnt)
    $lbLogWrap = New-Object System.Windows.Forms.Panel; $lbLogWrap.Location = New-Object System.Drawing.Point(18, 88); $lbLogWrap.Size = New-Object System.Drawing.Size(890, 424); $lbLogWrap.BackColor = $bgDark
    $lbLog = New-Object System.Windows.Forms.ListBox; $lbLog.Location = New-Object System.Drawing.Point(0, 0); $lbLog.Size = New-Object System.Drawing.Size(912, 424); $lbLog.BackColor = $bgDark; $lbLog.ForeColor = $amber; $lbLog.BorderStyle = "FixedSingle"; $lbLog.IntegralHeight = $false; $lbLog.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbLog.DrawMode = "OwnerDrawFixed"; $lbLog.ItemHeight = 22
    $lbLog.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($lState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbLogWrap.Controls.Add($lbLog); $lForm.Controls.Add($lbLogWrap)
    $lBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "View"; Txt = "Space Nézegető" }, @{ Act = "Insert"; Txt = "Tab Promptba" }, @{ Act = "Copy"; Txt = "C Vágólapra" }, @{ Act = "Snip"; Txt = "F2 + Sablonba" }, @{ Act = "Exit"; Txt = "Esc Kilépés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($lState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $lForm.Controls.Add($b); $null = $lBtns.Add($b)
    }
    $applyLogFilter = { $q = $tbSearch.Text.Trim().ToLower(); $lbLog.BeginUpdate(); $lbLog.Items.Clear(); $src = @($lState.AllRows); if ($lState.KindMode -eq 1) { $src = @($src | Where-Object { $_.Kind -eq "ESEMÉNY" }) } elseif ($lState.KindMode -eq 2) { $src = @($src | Where-Object { $_.Kind -eq "PARANCS" }) } elseif ($lState.KindMode -eq 3) { $src = @($src | Where-Object { $_.Kind -eq "HIBA" }) }; $matched = @($src | Where-Object { -not $q -or $_.Display.ToLower().Contains($q) }); $lState.Filtered = $matched; foreach ($m in $matched) { [void]$lbLog.Items.Add($m.Display) }; if ($lbLog.Items.Count -gt 0) { $lbLog.SelectedIndex = 0 }; $lblCnt.Text = "Naplósorok: $($matched.Count) / $($lState.AllRows.Count)"; $lbLog.EndUpdate() }.GetNewClosure()
    $refreshLogs = { $lState.AllRows = @((Get-CrtLogRows -Sess $OwnerSession) | ForEach-Object { $_ }); & $applyLogFilter }.GetNewClosure()
    $execLogAct = { param([string]$Act); $sel = if ($lbLog.SelectedIndex -ge 0 -and $lbLog.SelectedIndex -lt $lState.Filtered.Count) { $lState.Filtered[$lbLog.SelectedIndex] } else { $null }; switch ($Act) { "Refresh" { & $refreshLogs } "Snip" { if ($sel) { $cmdClean = ($sel.Text -replace '^>_:\s*', '').Trim(); $snName = Show-CrtPromptInput -TitleText "[NAPLÓBÓL SABLONBA — SNIPPETS]" -PromptText "Parancs: $cmdClean`r`nAdd meg a sablon rövid nevét:" -DefaultValue ""; if (-not [string]::IsNullOrWhiteSpace($snName)) { Add-CrtSnippet -Name $snName -Cat "NAPLÓ" -Code $cmdClean; $lblCnt.Text = "Mentve a sablonok közé!" } } } "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.Text; [System.Windows.Forms.Clipboard]::SetText($sel.Text); Add-CrtClipItem -Text $sel.Text -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = "Vágólapra másolva!" } } "Insert" { if ($sel -and $OwnerSession) { $cmdClean = ($sel.Text -replace '^>_:\s*', '').Trim(); $lForm.Close(); $box = $OwnerSession.Box; $lp = $box.Text.LastIndexOf(">_: "); $rs = if ($lp -ge 0) { $lp + 4 } else { $OwnerSession.PromptStartIndex }; $box.SelectionStart = $rs; $box.SelectionLength = ($box.TextLength - $rs); $box.SelectionColor = [System.Drawing.Color]::White; $box.SelectedText = $cmdClean; $box.SelectionStart = $box.TextLength; $form.Activate(); $box.Focus() | Out-Null } } "View" { if ($sel -and $OwnerSession -and $OwnerSession.Box) { $allLns = @($OwnerSession.Box.Lines); $sIdx = [Math]::Max(0, $sel.LineIdx - 15); $eIdx = [Math]::Min($allLns.Count - 1, $sel.LineIdx + 25); $chunk = ($allLns[$sIdx..$eIdx]) -join [Environment]::NewLine; $tf = Join-Path $env:TEMP ("crt_log_" + (Get-Date -Format "HHmmss") + ".log"); [System.IO.File]::WriteAllText($tf, $chunk, (New-Object System.Text.UTF8Encoding($true))); Show-CrtFileEditor -FilePath $tf -ReadOnly $true -CallerForm $lForm } } "Exit" { $lForm.Close() } } }.GetNewClosure()
    $applyLogLayout = { $nw = $lSizes[$lState.SizeIdx][0]; $nh = $lSizes[$lState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$lState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$lState.SizeIdx]; $lForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $lForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $lForm.Size = New-Object System.Drawing.Size($nw, $nh); $lForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 540), 24); $btnKind.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnKind.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnKind.Right - 26), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbLogWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbLog.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbLog.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $lBtns.Count; $i++) { $lBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $lBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $lBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $lForm.Invalidate() }.GetNewClosure()
    $btnKind.Add_Click({ $lState.KindMode = ($lState.KindMode + 1) % 4; $btnKind.Text = @("Típus: Mind", "Típus: Események", "Típus: Parancsok", "Típus: Hibák")[$lState.KindMode]; & $applyLogFilter }.GetNewClosure())
    foreach ($b in $lBtns) { $b.Add_Click({ & $execLogAct ([string]$this.Tag) }.GetNewClosure()) }
    $tbSearch.Add_TextChanged({ & $applyLogFilter }.GetNewClosure()); $lbLog.Add_DoubleClick({ & $execLogAct "View" }.GetNewClosure())
    $navLog = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($lState.SizeIdx -lt 3) { $lState.SizeIdx++; & $applyLogLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($lState.SizeIdx -gt 0) { $lState.SizeIdx--; & $applyLogLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Down") { if ($lbLog.SelectedIndex -lt ($lbLog.Items.Count - 1)) { $lbLog.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbLog.SelectedIndex -gt 0) { $lbLog.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Space" -or $e.KeyCode -eq "F3") { & $execLogAct "View"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $execLogAct "Insert"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbSearch) { & $execLogAct "Copy"; $e.Handled = $true } elseif ($e.KeyCode -eq "F2") { & $execLogAct "Snip"; $e.Handled = $true } elseif ($e.KeyCode -eq "F5") { & $execLogAct "Refresh"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $lForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbLog.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navLog); $lbLog.Add_KeyDown($navLog)
    $lForm.Add_Deactivate({ $lState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbLog.ForeColor = $gray; foreach ($ctrl in @($btnKind) + $lBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $lForm.Invalidate() }.GetNewClosure())
    $lForm.Add_Activated({ $lState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbLog.ForeColor = $amber; foreach ($ctrl in @($btnKind) + $lBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $lForm.Invalidate() }.GetNewClosure())
    $syncLog = Enable-CrtChrome -TargetForm $lForm -ScrollCtrl $lbLog -OnZoomOut { if ($lState.SizeIdx -gt 0) { $lState.SizeIdx--; & $applyLogLayout } }.GetNewClosure() -OnZoomIn { if ($lState.SizeIdx -lt 3) { $lState.SizeIdx++; & $applyLogLayout } }.GetNewClosure() -GetDimmed { $lState.Dimmed }
    & $applyLogLayout; & $refreshLogs; if ($syncLog) { & $syncLog }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $lForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($lForm)) { $script:OpenEditors.Add($lForm) }
    $lForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR LOGS CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $lForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $lForm.Show($form)
}
function Show-CrtSnippets {
    param($OwnerSession = $null)
    Load-CrtSnippets; $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $sSizes = @(@(780, 480), @(920, 580), @(1100, 700), @(1280, 800)); $sState = @{ SizeIdx = 1; Dimmed = $false; Filtered = @() }
    $sForm = New-Object System.Windows.Forms.Form; $sForm.FormBorderStyle = "None"; $sForm.Size = New-Object System.Drawing.Size(920, 580); $sForm.StartPosition = "CenterScreen"; $sForm.BackColor = $bgDark; $sForm.KeyPreview = $true
    $sForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($sForm, $true, $null)
    $sForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($sState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $lblEsc.Add_Click({ $sForm.Close() }.GetNewClosure()); $sForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "[MONITOR SNIPPETS CRT]"; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(884, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"; Enable-CrtWindowDrag -TargetForm $sForm -Handles @($lblHead, $sForm); $sForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $sForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(560, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $sForm.Controls.Add($tbSearch)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(670, 56); $lblCnt.Size = New-Object System.Drawing.Size(232, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $sForm.Controls.Add($lblCnt)
    $lbSnipWrap = New-Object System.Windows.Forms.Panel; $lbSnipWrap.Location = New-Object System.Drawing.Point(18, 88); $lbSnipWrap.Size = New-Object System.Drawing.Size(870, 424); $lbSnipWrap.BackColor = $bgDark
    $lbSnip = New-Object System.Windows.Forms.ListBox; $lbSnip.Location = New-Object System.Drawing.Point(0, 0); $lbSnip.Size = New-Object System.Drawing.Size(892, 424); $lbSnip.BackColor = $bgDark; $lbSnip.ForeColor = $amber; $lbSnip.BorderStyle = "FixedSingle"; $lbSnip.IntegralHeight = $false; $lbSnip.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbSnip.DrawMode = "OwnerDrawFixed"; $lbSnip.ItemHeight = 22
    $lbSnip.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($sState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbSnipWrap.Controls.Add($lbSnip); $sForm.Controls.Add($lbSnipWrap)
    $sBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "Run"; Txt = "Enter Futtatás" }, @{ Act = "Insert"; Txt = "Tab Promptba" }, @{ Act = "View"; Txt = "Space Nézegető" }, @{ Act = "Add"; Txt = "+ Új sablon" }, @{ Act = "Del"; Txt = "Del Törlés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($sState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $sForm.Controls.Add($b); $null = $sBtns.Add($b)
    }
    $applySnipFilter = { $q = $tbSearch.Text.Trim().ToLower(); $lbSnip.BeginUpdate(); $lbSnip.Items.Clear(); $matched = @($global:CrtSnippets | Where-Object { -not $q -or $_.Name.ToLower().Contains($q) -or $_.Cat.ToLower().Contains($q) -or $_.Code.ToLower().Contains($q) }); $sState.Filtered = $matched; foreach ($m in $matched) { $oneLn = ($m.Code -replace '\r?\n', ' ').Trim(); [void]$lbSnip.Items.Add((" [{0,-8}] [{1,-28}] | {2}" -f $m.Cat, $m.Name, $oneLn)) }; if ($lbSnip.Items.Count -gt 0) { $lbSnip.SelectedIndex = 0 }; $lblCnt.Text = "Sablonok: $($matched.Count) / $($global:CrtSnippets.Count)"; $lbSnip.EndUpdate() }.GetNewClosure()
    $execSnipAct = { param([string]$Act); $sel = if ($lbSnip.SelectedIndex -ge 0 -and $lbSnip.SelectedIndex -lt $sState.Filtered.Count) { $sState.Filtered[$lbSnip.SelectedIndex] } else { $null }; switch ($Act) { "Run" { if ($sel -and $OwnerSession) { $sForm.Close(); $box = $OwnerSession.Box; $lp = $box.Text.LastIndexOf(">_: "); $rs = if ($lp -ge 0) { $lp + 4 } else { $OwnerSession.PromptStartIndex }; $box.SelectionStart = $rs; $box.SelectionLength = ($box.TextLength - $rs); $box.SelectionColor = [System.Drawing.Color]::White; $box.SelectedText = $sel.Code; $box.SelectionStart = $box.TextLength; $form.Activate(); $box.Focus() | Out-Null; [System.Windows.Forms.SendKeys]::SendWait("{ENTER}") } } "Insert" { if ($sel -and $OwnerSession) { $sForm.Close(); $box = $OwnerSession.Box; $lp = $box.Text.LastIndexOf(">_: "); $rs = if ($lp -ge 0) { $lp + 4 } else { $OwnerSession.PromptStartIndex }; $box.SelectionStart = $rs; $box.SelectionLength = ($box.TextLength - $rs); $box.SelectionColor = [System.Drawing.Color]::White; $box.SelectedText = $sel.Code; $box.SelectionStart = $box.TextLength; $form.Activate(); $box.Focus() | Out-Null } } "View" { if ($sel) { $tf = Join-Path $env:TEMP ("crt_snip_" + (Get-Date -Format "HHmmss") + ".ps1"); [System.IO.File]::WriteAllText($tf, $sel.Code, (New-Object System.Text.UTF8Encoding($true))); Show-CrtFileEditor -FilePath $tf -ReadOnly $true -CallerForm $sForm } } "Add" { $snName = Show-CrtPromptInput -TitleText "[ÚJ KÓDRÉSZLET — 1/2: NÉV]" -PromptText "Add meg a sablon rövid nevét:" -DefaultValue ""; if (-not [string]::IsNullOrWhiteSpace($snName)) { $defCode = if ($OwnerSession -and $OwnerSession.History.Count -gt 0) { $OwnerSession.History[$OwnerSession.History.Count - 1] } else { "" }; $snCode = Show-CrtPromptInput -TitleText "[ÚJ KÓDRÉSZLET — 2/2: PARANCS]" -PromptText "Add meg a futtatandó PowerShell / CLI parancsot:" -DefaultValue $defCode; if (-not [string]::IsNullOrWhiteSpace($snCode)) { Add-CrtSnippet -Name $snName -Cat "EGYEDI" -Code $snCode; & $applySnipFilter } } } "Del" { if ($sel) { [void]$global:CrtSnippets.Remove($sel); Save-CrtSnippets; & $applySnipFilter } } } }.GetNewClosure()
    $applySnipLayout = { $nw = $sSizes[$sState.SizeIdx][0]; $nh = $sSizes[$sState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$sState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$sState.SizeIdx]; $sForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $sForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $sForm.Size = New-Object System.Drawing.Size($nw, $nh); $sForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 340), 24); $lblCnt.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $tbSearch.Right - 28), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbSnipWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbSnip.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbSnip.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $sBtns.Count; $i++) { $sBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $sBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $sBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $sForm.Invalidate() }.GetNewClosure()
    foreach ($b in $sBtns) { $b.Add_Click({ & $execSnipAct ([string]$this.Tag) }.GetNewClosure()) }
    $tbSearch.Add_TextChanged({ & $applySnipFilter }.GetNewClosure()); $lbSnip.Add_DoubleClick({ & $execSnipAct "Run" }.GetNewClosure())
    $navSnip = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($sState.SizeIdx -lt 3) { $sState.SizeIdx++; & $applySnipLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($sState.SizeIdx -gt 0) { $sState.SizeIdx--; & $applySnipLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Down") { if ($lbSnip.SelectedIndex -lt ($lbSnip.Items.Count - 1)) { $lbSnip.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbSnip.SelectedIndex -gt 0) { $lbSnip.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execSnipAct "Run"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $execSnipAct "Insert"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Space" -or $e.KeyCode -eq "F3") { & $execSnipAct "View"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Delete") { & $execSnipAct "Del"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $sForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbSnip.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navSnip); $lbSnip.Add_KeyDown($navSnip)
    $sForm.Add_Deactivate({ $sState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbSnip.ForeColor = $gray; foreach ($ctrl in $sBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $sForm.Invalidate() }.GetNewClosure())
    $sForm.Add_Activated({ $sState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbSnip.ForeColor = $amber; foreach ($ctrl in $sBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $sForm.Invalidate() }.GetNewClosure())
    $syncSnip = Enable-CrtChrome -TargetForm $sForm -ScrollCtrl $lbSnip -OnZoomOut { if ($sState.SizeIdx -gt 0) { $sState.SizeIdx--; & $applySnipLayout } }.GetNewClosure() -OnZoomIn { if ($sState.SizeIdx -lt 3) { $sState.SizeIdx++; & $applySnipLayout } }.GetNewClosure() -GetDimmed { $sState.Dimmed }
    & $applySnipLayout; & $applySnipFilter; if ($syncSnip) { & $syncSnip }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $sForm.Tag = @{ OwnerSess = $OwnerSession }; $sForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($sForm)) { $script:OpenEditors.Add($sForm) }
    $sForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR SNIPPETS CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $sForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $sForm.Show($form)
}
function Show-CrtNetMonitor {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $nSizes = @(@(820, 500), @(980, 620), @(1160, 740), @(1340, 840)); $nState = @{ SizeIdx = 1; Dimmed = $false; ListenOnly = $false; AllRows = @(); Filtered = @() }
    $nForm = New-Object System.Windows.Forms.Form; $nForm.FormBorderStyle = "None"; $nForm.Size = New-Object System.Drawing.Size(980, 620); $nForm.StartPosition = "CenterScreen"; $nForm.BackColor = $bgDark; $nForm.KeyPreview = $true
    $nForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($nForm, $true, $null)
    $nForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($nState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $nForm.Close() }.GetNewClosure()); $nForm.Controls.Add($lblEsc)
    $localIp = try { ((Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^127\.|^169\.254\.' } | Select-Object -First 1).IPAddress) } catch { "N/A" }; if (-not $localIp) { $localIp = "127.0.0.1" }
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "[MONITOR NET CRT]  |  Helyi IPv4: $localIp"; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(944, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"
    Enable-CrtWindowDrag -TargetForm $nForm -Handles @($lblHead, $nForm); $nForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $nForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $nForm.Controls.Add($tbSearch)
    $btnMode = New-Object System.Windows.Forms.Button; $btnMode.Text = "Állapot: Összes"; $btnMode.Location = New-Object System.Drawing.Point(528, 55); $btnMode.Size = New-Object System.Drawing.Size(166, 26); $btnMode.TabStop = $false; $btnMode.FlatStyle = "Flat"; $btnMode.FlatAppearance.BorderSize = 1; $btnMode.FlatAppearance.BorderColor = $amber; $btnMode.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnMode.BackColor = $bgDark; $btnMode.ForeColor = $amber; $btnMode.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $btnMode.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $btnMode.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnMode.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $btnMode.FlatAppearance.BorderSize = 2 }); $btnMode.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($nState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $nForm.Controls.Add($btnMode)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(702, 56); $lblCnt.Size = New-Object System.Drawing.Size(256, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $nForm.Controls.Add($lblCnt)
    $lblCols = New-Object System.Windows.Forms.Label; $lblCols.Text = (" {0,-5} {1,-12} {2,-24} {3,-24} {4,-7} {5}" -f "PROTO", "ÁLLAPOT", "HELYI CÍM:PORT", "TÁVOLI CÍM:PORT", "PID", "FOLYAMAT"); $lblCols.Location = New-Object System.Drawing.Point(18, 86); $lblCols.Size = New-Object System.Drawing.Size(930, 22); $lblCols.TextAlign = "MiddleLeft"; $lblCols.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCols.BackColor = $amber; $lblCols.ForeColor = $bgDark; $nForm.Controls.Add($lblCols)
    $lbNetWrap = New-Object System.Windows.Forms.Panel; $lbNetWrap.Location = New-Object System.Drawing.Point(18, 110); $lbNetWrap.Size = New-Object System.Drawing.Size(930, 440); $lbNetWrap.BackColor = $bgDark; $lbNet = New-Object System.Windows.Forms.ListBox; $lbNet.Location = New-Object System.Drawing.Point(0, 0); $lbNet.Size = New-Object System.Drawing.Size(952, 440); $lbNet.BackColor = $bgDark; $lbNet.ForeColor = $amber; $lbNet.BorderStyle = "FixedSingle"; $lbNet.IntegralHeight = $false; $lbNet.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbNet.DrawMode = "OwnerDrawFixed"; $lbNet.ItemHeight = 22
    $lbNet.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($nState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbNetWrap = New-Object System.Windows.Forms.Panel; $lbNetWrap.Location = New-Object System.Drawing.Point(18, 110); $lbNetWrap.Size = New-Object System.Drawing.Size(930, 440); $lbNetWrap.BackColor = $bgDark; $lbNet.Location = New-Object System.Drawing.Point(0, 0); $lbNet.Size = New-Object System.Drawing.Size(952, 440); $lbNetWrap.Controls.Add($lbNet); $nForm.Controls.Add($lbNetWrap)
    $nBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "Snip"; Txt = "F2 + Sablonba" }, @{ Act = "Test"; Txt = "Space Port-teszt" }, @{ Act = "Copy"; Txt = "C Vágólapra" }, @{ Act = "Kill"; Txt = "F8 PID Leállítás" }, @{ Act = "Exit"; Txt = "Esc Kilépés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($nState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $nForm.Controls.Add($b); $null = $nBtns.Add($b)
    }
    $applyNetFilter = { $q = $tbSearch.Text.Trim().ToLower(); $svTop = $lbNet.TopIndex; $svSel = $lbNet.SelectedIndex; $lbNet.BeginUpdate(); $lbNet.Items.Clear(); $src = if ($nState.ListenOnly) { @($nState.AllRows | Where-Object { $_.State -eq "LISTEN" }) } else { @($nState.AllRows) }; $matched = @($src | Where-Object { -not $q -or $_.Line.ToLower().Contains($q) }); $nState.Filtered = $matched; foreach ($m in $matched) { [void]$lbNet.Items.Add($m.Line) }; if ($lbNet.Items.Count -gt 0) { $lbNet.SelectedIndex = [Math]::Min($lbNet.Items.Count - 1, [Math]::Max(0, $svSel)); $lbNet.TopIndex = [Math]::Min($lbNet.Items.Count - 1, [Math]::Max(0, $svTop)) }; $lblCnt.Text = "Kapcsolatok: $($matched.Count) / $($nState.AllRows.Count)"; $lbNet.EndUpdate() }.GetNewClosure()
    $refreshNet = { $nState.AllRows = @((Get-CrtNetRows -ListenOnly $false) | ForEach-Object { $_ }); & $applyNetFilter }.GetNewClosure()
    $execNetAct = { param([string]$Act); $sel = if ($lbNet.SelectedIndex -ge 0 -and $lbNet.SelectedIndex -lt $nState.Filtered.Count) { $nState.Filtered[$lbNet.SelectedIndex] } else { $null }; switch ($Act) { "Refresh" { & $refreshNet } "Copy" { if ($sel) { $script:LastSeenWinClip = $sel.Line.Trim(); [System.Windows.Forms.Clipboard]::SetText($sel.Line.Trim()); Add-CrtClipItem -Text $sel.Line.Trim() -Source "CRT" -Sess $OwnerSession; $lblCnt.Text = "Vágólapra másolva!" } } "Test" { if ($sel) { $parts = $sel.Local -split ':'; $pNum = [int]$parts[-1]; $tcp = New-Object System.Net.Sockets.TcpClient; $ok = $tcp.BeginConnect("127.0.0.1", $pNum, $null, $null).AsyncWaitHandle.WaitOne(350, $false); try { $tcp.Close() } catch {}; $lblCnt.Text = if ($ok) { "Port $pNum (127.0.0.1): NYITVA" } else { "Port $($pNum): ZÁRVA / SZŰRVE" } } } "Kill" { if ($sel -and $sel.Pid -gt 4 -and $sel.Pid -ne $PID) { if (Show-CrtConfirmDialog -TitleText "[FOLYAMAT LEÁLLÍTÁSA — PID $($sel.Pid)]" -BodyText "Biztosan leállítod a portot használó folyamatot?`r`nFolyamat: $($sel.Proc) (PID: $($sel.Pid))`r`nPort: $($sel.Local)") { try { Stop-Process -Id $sel.Pid -Force -ErrorAction Stop; & $refreshNet } catch {} } } } "Exit" { $nForm.Close() } } }.GetNewClosure()
    $applyNetLayout = { $nw = $nSizes[$nState.SizeIdx][0]; $nh = $nSizes[$nState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$nState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$nState.SizeIdx]; $nForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $nForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $nForm.Size = New-Object System.Drawing.Size($nw, $nh); $nForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 540), 24); $btnMode.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnMode.Right + 8), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnMode.Right - 26), 24); $lblCols.Size = New-Object System.Drawing.Size(($nw - 50), 22); $snapH = [Math]::Floor(($nh - 172) / 22) * 22; $lbNetWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbNet.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbNet.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $nBtns.Count; $i++) { $nBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $nBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $nBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $nForm.Invalidate() }.GetNewClosure()
    $btnMode.Add_Click({ $nState.ListenOnly = -not $nState.ListenOnly; $btnMode.Text = if ($nState.ListenOnly) { "Állapot: Csak LISTEN" } else { "Állapot: Összes" }; & $applyNetFilter }.GetNewClosure())
    foreach ($b in $nBtns) { $b.Add_Click({ & $execNetAct ([string]$this.Tag) }.GetNewClosure()) }
    $tbSearch.Add_TextChanged({ & $applyNetFilter }.GetNewClosure()); $lbNet.Add_DoubleClick({ & $execNetAct "Test" }.GetNewClosure())
    $navNet = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($nState.SizeIdx -lt 3) { $nState.SizeIdx++; & $applyNetLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($nState.SizeIdx -gt 0) { $nState.SizeIdx--; & $applyNetLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Down") { if ($lbNet.SelectedIndex -lt ($lbNet.Items.Count - 1)) { $lbNet.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbNet.SelectedIndex -gt 0) { $lbNet.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "F5") { & $execNetAct "Refresh"; $e.Handled = $true } elseif ($e.KeyCode -eq "Space") { & $execNetAct "Test"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "C" -and $s -ne $tbSearch) { & $execNetAct "Copy"; $e.Handled = $true } elseif ($e.KeyCode -eq "F8") { & $execNetAct "Kill"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $nForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_KeyDown($navNet); $lbNet.Add_KeyDown($navNet)
    $nForm.Add_Deactivate({ $nState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lblCols.BackColor = $gray; $lbNet.ForeColor = $gray; foreach ($ctrl in @($btnMode) + $nBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $nForm.Invalidate() }.GetNewClosure())
    $nForm.Add_Activated({ $nState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lblCols.BackColor = $amber; $lbNet.ForeColor = $amber; foreach ($ctrl in @($btnMode) + $nBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $nForm.Invalidate() }.GetNewClosure())
    $syncNet = Enable-CrtChrome -TargetForm $nForm -ScrollCtrl $lbNet -OnZoomOut { if ($nState.SizeIdx -gt 0) { $nState.SizeIdx--; & $applyNetLayout } }.GetNewClosure() -OnZoomIn { if ($nState.SizeIdx -lt 3) { $nState.SizeIdx++; & $applyNetLayout } }.GetNewClosure() -GetDimmed { $nState.Dimmed }
    & $applyNetLayout; & $refreshNet; if ($syncNet) { & $syncNet }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $nForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($nForm)) { $script:OpenEditors.Add($nForm) }
    $nForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR NET CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $nForm.Add_Shown({ $lbNet.Focus() | Out-Null }.GetNewClosure()); $nForm.Show($form)
}
function Show-CrtBookmarks {
    param($OwnerSession = $null)
    Load-CrtBookmarks
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $bmSizes = @(@(760, 460), @(900, 560), @(1080, 680), @(1260, 780)); $bmState = @{ SizeIdx = 1; Dimmed = $false; Filtered = @() }
    $bmForm = New-Object System.Windows.Forms.Form; $bmForm.FormBorderStyle = "None"; $bmForm.Size = New-Object System.Drawing.Size(900, 560); $bmForm.StartPosition = "CenterScreen"; $bmForm.BackColor = $bgDark; $bmForm.KeyPreview = $true
    $bmForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($bmForm, $true, $null)
    $bmForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($bmState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $bmForm.Close() }.GetNewClosure()); $bmForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "[MONITOR BOOKMARKS CRT]"; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(864, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"
    Enable-CrtWindowDrag -TargetForm $bmForm -Handles @($lblHead, $bmForm); $bmForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $bmForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(560, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $bmForm.Controls.Add($tbSearch)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(670, 56); $lblCnt.Size = New-Object System.Drawing.Size(212, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $bmForm.Controls.Add($lblCnt)
    $lbBmWrap = New-Object System.Windows.Forms.Panel; $lbBmWrap.Location = New-Object System.Drawing.Point(18, 88); $lbBmWrap.Size = New-Object System.Drawing.Size(850, 404); $lbBmWrap.BackColor = $bgDark; $lbBm = New-Object System.Windows.Forms.ListBox; $lbBm.Location = New-Object System.Drawing.Point(0, 0); $lbBm.Size = New-Object System.Drawing.Size(872, 404); $lbBm.BackColor = $bgDark; $lbBm.ForeColor = $amber; $lbBm.BorderStyle = "FixedSingle"; $lbBm.IntegralHeight = $false; $lbBm.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbBm.DrawMode = "OwnerDrawFixed"; $lbBm.ItemHeight = 22
    $lbBm.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($bmState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbBmWrap.Controls.Add($lbBm); $bmForm.Controls.Add($lbBmWrap)
    $bmBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "Jump"; Txt = "Enter Ugrás (cd)" }, @{ Act = "Mc"; Txt = "Tab MC Megnyitás" }, @{ Act = "Add"; Txt = "+ Aktuális mentése" }, @{ Act = "Rename"; Txt = "F2 Átnevezés" }, @{ Act = "Del"; Txt = "Del Törlés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($bmState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $bmForm.Controls.Add($b); $null = $bmBtns.Add($b)
    }
    $applyBmFilter = { $q = $tbSearch.Text.Trim().ToLower(); $lbBm.BeginUpdate(); $lbBm.Items.Clear(); $matched = @($global:CrtBookmarks | Where-Object { -not $q -or $_.Name.ToLower().Contains($q) -or $_.Path.ToLower().Contains($q) }); $bmState.Filtered = $matched; foreach ($m in $matched) { $st = if (Test-Path $m.Path) { "OK" } else { "HIÁNYZIK" }; [void]$lbBm.Items.Add((" [{0,-22}]  |  {1,-54}  [{2}]" -f $m.Name, $m.Path, $st)) }; if ($lbBm.Items.Count -gt 0) { $lbBm.SelectedIndex = 0 }; $lblCnt.Text = "Könyvjelzők: $($matched.Count) / $($global:CrtBookmarks.Count)"; $lbBm.EndUpdate() }.GetNewClosure()
    $execBmAct = { param([string]$Act); $sel = if ($lbBm.SelectedIndex -ge 0 -and $lbBm.SelectedIndex -lt $bmState.Filtered.Count) { $bmState.Filtered[$lbBm.SelectedIndex] } else { $null }; switch ($Act) { "Jump" { if ($sel -and $OwnerSession) { $bmForm.Close(); $box = $OwnerSession.Box; $lp = $box.Text.LastIndexOf(">_: "); $rs = if ($lp -ge 0) { $lp + 4 } else { $OwnerSession.PromptStartIndex }; $box.SelectionStart = $rs; $box.SelectionLength = ($box.TextLength - $rs); $box.SelectionColor = [System.Drawing.Color]::White; $box.SelectedText = ('cd "' + $sel.Path + '"'); $box.SelectionStart = $box.TextLength; $form.Activate(); $box.Focus() | Out-Null; [System.Windows.Forms.SendKeys]::SendWait("{ENTER}") } } "Mc" { if ($sel) { $bmForm.Close(); Show-CrtCommander -StartDir $sel.Path -OwnerSession $OwnerSession } } "Add" { $curP = if ($OwnerSession -and $OwnerSession.CurrentDir) { $OwnerSession.CurrentDir } else { $ScriptDir }; $defN = Split-Path $curP -Leaf; if (-not $defN) { $defN = $curP }; $nn = Show-CrtPromptInput -TitleText "[ÚJ KÖNYVJELZŐ MENTÉSE]" -PromptText "Útvonal: $curP`r`nAdd meg a könyvjelző rövid nevét:" -DefaultValue $defN; if ($null -ne $nn) { Add-CrtBookmark -Name $nn -Path $curP; & $applyBmFilter } } "Rename" { if ($sel) { $rn = Show-CrtPromptInput -TitleText "[KÖNYVJELZŐ ÁTNEVEZÉSE]" -PromptText "Útvonal: $($sel.Path)`r`nÚj megjelenítendő név:" -DefaultValue $sel.Name; if (-not [string]::IsNullOrWhiteSpace($rn)) { $sel.Name = $rn.Trim(); Save-CrtBookmarks; & $applyBmFilter } } } "Del" { if ($sel) { [void]$global:CrtBookmarks.Remove($sel); Save-CrtBookmarks; & $applyBmFilter } } } }.GetNewClosure()
    $applyBmLayout = { $nw = $bmSizes[$bmState.SizeIdx][0]; $nh = $bmSizes[$bmState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$bmState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$bmState.SizeIdx]; $bmForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $bmForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $bmForm.Size = New-Object System.Drawing.Size($nw, $nh); $bmForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(($nw - 340), 24); $lblCnt.Location = New-Object System.Drawing.Point(($tbSearch.Right + 10), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $tbSearch.Right - 28), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbBmWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbBm.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbBm.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $bmBtns.Count; $i++) { $bmBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $bmBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $bmBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $bmForm.Invalidate() }.GetNewClosure()
    foreach ($b in $bmBtns) { $b.Add_Click({ & $execBmAct ([string]$this.Tag) }.GetNewClosure()) }
    $tbSearch.Add_TextChanged({ & $applyBmFilter }.GetNewClosure()); $lbBm.Add_DoubleClick({ & $execBmAct "Jump" }.GetNewClosure())
    $navBm = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($bmState.SizeIdx -lt 3) { $bmState.SizeIdx++; & $applyBmLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($bmState.SizeIdx -gt 0) { $bmState.SizeIdx--; & $applyBmLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Down") { if ($lbBm.SelectedIndex -lt ($lbBm.Items.Count - 1)) { $lbBm.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbBm.SelectedIndex -gt 0) { $lbBm.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execBmAct "Jump"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $execBmAct "Mc"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "F2") { & $execBmAct "Rename"; $e.Handled = $true } elseif ($e.KeyCode -eq "Delete") { & $execBmAct "Del"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $bmForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbBm.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navBm); $lbBm.Add_KeyDown($navBm)
    $bmForm.Add_Deactivate({ $bmState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbBm.ForeColor = $gray; foreach ($ctrl in $bmBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $bmForm.Invalidate() }.GetNewClosure())
    $bmForm.Add_Activated({ $bmState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbBm.ForeColor = $amber; foreach ($ctrl in $bmBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $bmForm.Invalidate() }.GetNewClosure())
    $syncBm = Enable-CrtChrome -TargetForm $bmForm -ScrollCtrl $lbBm -OnZoomOut { if ($bmState.SizeIdx -gt 0) { $bmState.SizeIdx--; & $applyBmLayout } }.GetNewClosure() -OnZoomIn { if ($bmState.SizeIdx -lt 3) { $bmState.SizeIdx++; & $applyBmLayout } }.GetNewClosure() -GetDimmed { $bmState.Dimmed }
    & $applyBmLayout; & $applyBmFilter; if ($syncBm) { & $syncBm }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $bmForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($bmForm)) { $script:OpenEditors.Add($bmForm) }
    $bmForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR BOOKMARKS CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $bmForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $bmForm.Show($form)
}
function Show-CrtClipboard {
    param($OwnerSession = $null)
    Sync-WinClipboard
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $cbSizes = @(@(780, 480), @(920, 580), @(1100, 700), @(1280, 800)); $cbState = @{ SizeIdx = 1; Dimmed = $false; AllTabs = $false; SrcMode = 0; Filtered = @() }
    $cbForm = New-Object System.Windows.Forms.Form; $cbForm.FormBorderStyle = "None"; $cbForm.Size = New-Object System.Drawing.Size(920, 580); $cbForm.StartPosition = "CenterScreen"; $cbForm.BackColor = $bgDark; $cbForm.KeyPreview = $true
    $cbForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($cbForm, $true, $null)
    $cbForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($cbState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $cbForm.Close() }.GetNewClosure()); $cbForm.Controls.Add($lblEsc)
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "[MONITOR CLIPBOARD CRT]"; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(884, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"
    Enable-CrtWindowDrag -TargetForm $cbForm -Handles @($lblHead, $cbForm); $cbForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(78, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $cbForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(98, 56); $tbSearch.Size = New-Object System.Drawing.Size(260, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $cbForm.Controls.Add($tbSearch)
    $btnWatch = New-Object System.Windows.Forms.Button; $btnWatch.Location = New-Object System.Drawing.Point(368, 55); $btnWatch.Size = New-Object System.Drawing.Size(156, 26); $btnWatch.TabStop = $false; $btnWatch.FlatStyle = "Flat"; $btnWatch.FlatAppearance.BorderSize = 1; $btnWatch.FlatAppearance.BorderColor = $amber; $btnWatch.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnWatch.BackColor = $bgDark; $btnWatch.ForeColor = $amber; $btnWatch.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $btnWatch.Text = if ($global:ClipWatchEnabled) { "Külső figyelés: BE" } else { "Külső figyelés: KI" }; $btnWatch.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $btnWatch.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $cbForm.Controls.Add($btnWatch)
    $btnScope = New-Object System.Windows.Forms.Button; $btnScope.Location = New-Object System.Drawing.Point(532, 55); $btnScope.Size = New-Object System.Drawing.Size(172, 26); $btnScope.TabStop = $false; $btnScope.FlatStyle = "Flat"; $btnScope.FlatAppearance.BorderSize = 1; $btnScope.FlatAppearance.BorderColor = $amber; $btnScope.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnScope.BackColor = $bgDark; $btnScope.ForeColor = $amber; $btnScope.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $btnScope.Text = "Nézet: Aktív mappa"; $btnScope.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $btnScope.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $cbForm.Controls.Add($btnScope); $btnSrc = New-Object System.Windows.Forms.Button; $btnSrc.Text = "Forrás: Mind"; $btnSrc.Size = New-Object System.Drawing.Size(134, 26); $btnSrc.TabStop = $false; $btnSrc.FlatStyle = "Flat"; $btnSrc.FlatAppearance.BorderSize = 1; $btnSrc.FlatAppearance.BorderColor = $amber; $btnSrc.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnSrc.BackColor = $bgDark; $btnSrc.ForeColor = $amber; $btnSrc.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $btnSrc.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $btnSrc.Add_MouseLeave({ $this.ForeColor = if ($cbState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure()); $cbForm.Controls.Add($btnSrc)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(710, 56); $lblCnt.Size = New-Object System.Drawing.Size(192, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $cbForm.Controls.Add($lblCnt)
    $lbClipWrap = New-Object System.Windows.Forms.Panel; $lbClipWrap.Location = New-Object System.Drawing.Point(18, 88); $lbClipWrap.Size = New-Object System.Drawing.Size(870, 424); $lbClipWrap.BackColor = $bgDark; $lbClip = New-Object System.Windows.Forms.ListBox; $lbClip.Location = New-Object System.Drawing.Point(0, 0); $lbClip.Size = New-Object System.Drawing.Size(892, 424); $lbClip.BackColor = $bgDark; $lbClip.ForeColor = $amber; $lbClip.BorderStyle = "FixedSingle"; $lbClip.IntegralHeight = $false; $lbClip.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbClip.DrawMode = "OwnerDrawFixed"; $lbClip.ItemHeight = 22
    $lbClip.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($cbState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbClipWrap.Controls.Add($lbClip); $cbForm.Controls.Add($lbClipWrap)
    $cbBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "Copy"; Txt = "Enter Vágólapra" }, @{ Act = "Insert"; Txt = "Tab Promptba" }, @{ Act = "View"; Txt = "Space Nézegető" }, @{ Act = "Snip"; Txt = "F2 + Sablonba" }, @{ Act = "Del"; Txt = "Del Törlés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($cbState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $cbForm.Controls.Add($b); $null = $cbBtns.Add($b)
    }
    $curDirFilter = if ($OwnerSession -and $OwnerSession.CurrentDir) { $OwnerSession.CurrentDir } else { $ScriptDir }
    $applyCbFilter = { $q = $tbSearch.Text.Trim().ToLower(); $lbClip.BeginUpdate(); $lbClip.Items.Clear(); $src = if ($cbState.AllTabs) { @($global:CrtClipStore) } else { @($global:CrtClipStore | Where-Object { $_.Dir -eq $curDirFilter -or $_.Source -eq "KÜLSŐ" }) }; if ($cbState.SrcMode -eq 1) { $src = @($src | Where-Object { $_.Source -eq "CRT" }) } elseif ($cbState.SrcMode -eq 2) { $src = @($src | Where-Object { $_.Source -eq "KÜLSŐ" }) }; $matched = @($src | Where-Object { -not $q -or $_.FullText.ToLower().Contains($q) -or $_.Source.ToLower().Contains($q) -or $_.Dir.ToLower().Contains($q) }); $cbState.Filtered = $matched; foreach ($m in $matched) { [void]$lbClip.Items.Add(("[{0}] [{1,-6}] ({2}) | {3}" -f $m.Time, $m.Source, (Split-Path $m.Dir -Leaf), $m.Preview)) }; if ($lbClip.Items.Count -gt 0) { $lbClip.SelectedIndex = 0 }; $lblCnt.Text = "Elemek: $($matched.Count) / $($global:CrtClipStore.Count)"; $lbClip.EndUpdate() }.GetNewClosure()
    $execCbAct = { param([string]$Act); $sel = if ($lbClip.SelectedIndex -ge 0 -and $lbClip.SelectedIndex -lt $cbState.Filtered.Count) { $cbState.Filtered[$lbClip.SelectedIndex] } else { $null }; switch ($Act) { "Copy" { if ($sel) { $global:LastSeenWinClip = $sel.FullText; [System.Windows.Forms.Clipboard]::SetText($sel.FullText); $cbForm.Close() } } "Insert" { if ($sel -and $OwnerSession) { $cbForm.Close(); $box = $OwnerSession.Box; $lp = $box.Text.LastIndexOf(">_: "); $rs = if ($lp -ge 0) { $lp + 4 } else { $OwnerSession.PromptStartIndex }; $box.SelectionStart = $rs; $box.SelectionLength = ($box.TextLength - $rs); $box.SelectionColor = [System.Drawing.Color]::White; $box.SelectedText = $sel.FullText; $box.SelectionStart = $box.TextLength; $form.Activate(); $box.Focus() | Out-Null } } "View" { if ($sel) { $tf = Join-Path $env:TEMP ("crt_clip_" + (Get-Date -Format "HHmmss") + ".txt"); [System.IO.File]::WriteAllText($tf, $sel.FullText, (New-Object System.Text.UTF8Encoding($true))); Show-CrtFileEditor -FilePath $tf -ReadOnly $true -CallerForm $cbForm } } "Grab" { try { if ([System.Windows.Forms.Clipboard]::ContainsText()) { $gt = [System.Windows.Forms.Clipboard]::GetText(); $global:LastSeenWinClip = $gt; Add-CrtClipItem -Text $gt -Source "KÜLSŐ" -Sess $OwnerSession; & $applyCbFilter } } catch {} } "Snip" { if ($sel) { $snName = Show-CrtPromptInput -TitleText "[VÁGÓLAPRÓL SABLONBA — SNIPPETS]" -PromptText "Kódrészlet: $($sel.Preview)`r`nAdd meg a sablon rövid nevét:" -DefaultValue ""; if (-not [string]::IsNullOrWhiteSpace($snName)) { Add-CrtSnippet -Name $snName -Cat $sel.Source -Code $sel.FullText; $lblCnt.Text = "Mentve a sablonok közé!" } } } "Del" { if ($sel) { [void]$global:CrtClipStore.Remove($sel); Save-CrtClips; & $applyCbFilter } } } }.GetNewClosure()
    $applyCbLayout = { $nw = $cbSizes[$cbState.SizeIdx][0]; $nh = $cbSizes[$cbState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$cbState.SizeIdx]; $curHs = @(8.5, 9.5, 10.5, 12.0)[$cbState.SizeIdx]; $cbForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $cbForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $cbForm.Size = New-Object System.Drawing.Size($nw, $nh); $cbForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $tbSearch.Size = New-Object System.Drawing.Size(([Math]::Max(130, $nw - 760)), 24); $btnWatch.Location = New-Object System.Drawing.Point(($tbSearch.Right + 8), 55); $btnScope.Location = New-Object System.Drawing.Point(($btnWatch.Right + 6), 55); $btnSrc.Location = New-Object System.Drawing.Point(($btnScope.Right + 6), 55); $lblCnt.Location = New-Object System.Drawing.Point(($btnSrc.Right + 6), 56); $lblCnt.Size = New-Object System.Drawing.Size(($nw - $btnSrc.Right - 24), 24); $snapH = [Math]::Floor(($nh - 150) / 22) * 22; $lbClipWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbClip.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbClip.Font = New-Object System.Drawing.Font("Consolas", $curFs); $bw = [Math]::Floor(($nw - 36 - 32) / 5); for ($i = 0; $i -lt $cbBtns.Count; $i++) { $cbBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 8)), ($nh - 50)); $cbBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $cbBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }; $cbForm.Invalidate() }.GetNewClosure()
    $btnWatch.Add_Click({ $global:ClipWatchEnabled = -not $global:ClipWatchEnabled; $btnWatch.Text = if ($global:ClipWatchEnabled) { "Külső figyelés: BE" } else { "Külső figyelés: KI" } }.GetNewClosure())
    $btnSrc.Add_Click({ $cbState.SrcMode = ($cbState.SrcMode + 1) % 3; $btnSrc.Text = @("Forrás: Mind", "Forrás: CRT", "Forrás: KÜLSŐ")[$cbState.SrcMode]; & $applyCbFilter }.GetNewClosure()); $btnScope.Add_Click({ $cbState.AllTabs = -not $cbState.AllTabs; $btnScope.Text = if ($cbState.AllTabs) { "Nézet: Összes fül" } else { "Nézet: Aktív mappa" }; & $applyCbFilter }.GetNewClosure())
    foreach ($b in $cbBtns) { $b.Add_Click({ & $execCbAct ([string]$this.Tag) }.GetNewClosure()) }
    $tbSearch.Add_TextChanged({ & $applyCbFilter }.GetNewClosure()); $lbClip.Add_DoubleClick({ & $execCbAct "Copy" }.GetNewClosure())
    $navCb = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($cbState.SizeIdx -lt 3) { $cbState.SizeIdx++; & $applyCbLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($cbState.SizeIdx -gt 0) { $cbState.SizeIdx--; & $applyCbLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Down") { if ($lbClip.SelectedIndex -lt ($lbClip.Items.Count - 1)) { $lbClip.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbClip.SelectedIndex -gt 0) { $lbClip.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $execCbAct "Copy"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Tab") { & $execCbAct "Insert"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Space" -or $e.KeyCode -eq "F3") { & $execCbAct "View"; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "F2") { & $execCbAct "Snip"; $e.Handled = $true } elseif ($e.KeyCode -eq "Delete") { & $execCbAct "Del"; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $cbForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $lbClip.Add_PreviewKeyDown({ param($s, $e); if ($e.KeyCode -eq "Tab") { $e.IsInputKey = $true } }); $tbSearch.Add_KeyDown($navCb); $lbClip.Add_KeyDown($navCb)
    $cbForm.Add_Deactivate({ $cbState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbClip.ForeColor = $gray; foreach ($ctrl in @($btnWatch, $btnScope, $btnSrc) + $cbBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $cbForm.Invalidate() }.GetNewClosure())
    $cbForm.Add_Activated({ $cbState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbClip.ForeColor = $amber; foreach ($ctrl in @($btnWatch, $btnScope, $btnSrc) + $cbBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $cbForm.Invalidate() }.GetNewClosure())
    $syncCb = Enable-CrtChrome -TargetForm $cbForm -ScrollCtrl $lbClip -OnZoomOut { if ($cbState.SizeIdx -gt 0) { $cbState.SizeIdx--; & $applyCbLayout } }.GetNewClosure() -OnZoomIn { if ($cbState.SizeIdx -lt 3) { $cbState.SizeIdx++; & $applyCbLayout } }.GetNewClosure() -GetDimmed { $cbState.Dimmed }
    & $applyCbLayout; & $applyCbFilter; if ($syncCb) { & $syncCb }
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $cbForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($cbForm)) { $script:OpenEditors.Add($cbForm) }
    $cbForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR CLIPBOARD CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $cbForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $cbForm.Show($form)
}
function Enable-CrtSelection { param([System.Windows.Forms.RichTextBox]$Rtb)
 if (-not ([System.Management.Automation.PSTypeName]"CrtRtbSelHook").Type) { Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition 'using System; using System.Drawing; using System.Windows.Forms; public class CrtRtbSelHook : NativeWindow { private RichTextBox rtb; public CrtRtbSelHook(RichTextBox r) { rtb = r; if (r.IsHandleCreated) AssignHandle(r.Handle); r.HandleCreated += (s, e) => AssignHandle(r.Handle); r.HandleDestroyed += (s, e) => ReleaseHandle(); r.SelectionChanged += (s, e) => r.Invalidate(); } protected override void WndProc(ref Message m) { base.WndProc(ref m); if (m.Msg == 0x000F && rtb != null && !rtb.IsDisposed && rtb.IsHandleCreated && rtb.SelectionLength > 0 && rtb.Focused) { try { using (Graphics g = Graphics.FromHwnd(rtb.Handle)) using (SolidBrush br = new SolidBrush(ColorTranslator.FromHtml("#D98A00"))) { int s0 = rtb.SelectionStart, s1 = s0 + rtb.SelectionLength; int l0 = rtb.GetLineFromCharIndex(s0), l1 = rtb.GetLineFromCharIndex(s1); for (int ln = l0; ln <= l1; ln++) { int ls = rtb.GetFirstCharIndexFromLine(ln); if (ls < 0) continue; int nextLs = (ln + 1 < rtb.Lines.Length) ? rtb.GetFirstCharIndexFromLine(ln + 1) : rtb.TextLength; int le = (ln + 1 < rtb.Lines.Length && nextLs > ls) ? nextLs - 1 : rtb.TextLength; int a = Math.Max(s0, ls), b = Math.Min(s1, le); if (b <= a) { Point pE = rtb.GetPositionFromCharIndex(ls); g.FillRectangle(br, new Rectangle(pE.X - 1, pE.Y - 1, 8, rtb.Font.Height + 3)); continue; } Point pA = rtb.GetPositionFromCharIndex(a); Point pB = (b < rtb.TextLength) ? rtb.GetPositionFromCharIndex(b) : new Point(pA.X + (int)(g.MeasureString(rtb.Text.Substring(a, b - a), rtb.Font).Width), pA.Y); int w = Math.Max(10, pB.X - pA.X + 10), h = rtb.Font.Height + 3; g.FillRectangle(br, new Rectangle(pA.X - 1, pA.Y - 1, w, h)); TextRenderer.DrawText(g, rtb.Text.Substring(a, b - a), rtb.Font, new Point(pA.X, pA.Y), ColorTranslator.FromHtml("#0D1117"), TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix); } } } catch {} } } }' }
 $null = New-Object CrtRtbSelHook($Rtb)
}
function Enable-CrtChrome {
    param([System.Windows.Forms.Form]$TargetForm, [System.Windows.Forms.Control]$ScrollCtrl, [scriptblock]$OnZoomOut, [scriptblock]$OnZoomIn, [scriptblock]$GetDimmed)
    $st = @{ UpHov = $false; DownHov = $false; MinusHov = $false; PlusHov = $false; Drag = $false; OffY = 0 }
    $sbTrack = New-Object System.Windows.Forms.Panel; $sbTrack.Width = 10; $sbTrack.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $sbTrack.Cursor = "Hand"
    $sbThumb = New-Object System.Windows.Forms.Panel; $sbThumb.Width = 6; $sbThumb.Left = 2; $sbThumb.Top = 2; $sbThumb.Height = 40; $sbThumb.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $sbTrack.Controls.Add($sbThumb); if ($ScrollCtrl -is [System.Windows.Forms.PictureBox]) { $sbTrack.Visible = $false }; if ($ScrollCtrl -is [System.Windows.Forms.TextBoxBase]) { $ScrollCtrl.Add_TextChanged({ if ($syncSb) { & $syncSb } }.GetNewClosure()); $ScrollCtrl.Add_KeyUp({ if ($syncSb) { & $syncSb } }.GetNewClosure()); $ScrollCtrl.Add_MouseWheel({ if ($syncSb) { & $syncSb } }.GetNewClosure()) }; $TargetForm.Controls.Add($sbTrack); $sbTrack.BringToFront(); $TargetForm.Add_Deactivate({ $TargetForm.Invalidate(); if ($syncSb) { & $syncSb } }.GetNewClosure()); $TargetForm.Add_Activated({ $TargetForm.Invalidate(); if ($syncSb) { & $syncSb } }.GetNewClosure())
    $syncSb = {
        if (-not $TargetForm -or $TargetForm.IsDisposed -or -not $ScrollCtrl -or $ScrollCtrl.IsDisposed) { return }; $amb = if (([System.Windows.Forms.Form]::ActiveForm -ne $TargetForm) -or ($GetDimmed -and (& $GetDimmed))) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }
        $sbThumb.BackColor = $amb
        $topOff = if ($ScrollCtrl.Name -eq "ProcList") { 22 } else { 0 }; $realTop = if ($ScrollCtrl.Parent -and $ScrollCtrl.Parent -ne $TargetForm) { $ScrollCtrl.Parent.Top } else { $ScrollCtrl.Top }; $newLoc = New-Object System.Drawing.Point(($TargetForm.Width - 26), $realTop); if ($sbTrack.Location -ne $newLoc -or $sbTrack.Height -ne $ScrollCtrl.Height) { $sbTrack.Location = $newLoc; $sbTrack.Height = $ScrollCtrl.Height; $sbTrack.Invalidate() }
        $tot = 1; $vis = 1; $top = 0
        if ($ScrollCtrl -is [System.Windows.Forms.ListBox]) {
            $tot = [Math]::Max(1, $ScrollCtrl.Items.Count); $vis = [Math]::Max(1, [int]($ScrollCtrl.Height / [Math]::Max(12, $ScrollCtrl.ItemHeight))); $top = $ScrollCtrl.TopIndex
        } elseif ($ScrollCtrl -is [System.Windows.Forms.TextBoxBase]) { $tot = [Math]::Max(1, $ScrollCtrl.GetLineFromCharIndex($ScrollCtrl.TextLength) + 1); $vis = [Math]::Max(1, [int]($ScrollCtrl.Height / [Math]::Max(12, $ScrollCtrl.Font.Height))); $top = [Math]::Max(0, $ScrollCtrl.GetLineFromCharIndex($ScrollCtrl.GetCharIndexFromPosition((New-Object System.Drawing.Point(2, 2))))) }
        if ($tot -le $vis) { $nh = [Math]::Max(16, $sbTrack.Height - 4); if ($sbThumb.Top -ne 2 -or $sbThumb.Height -ne $nh) { $sbThumb.Top = 2; $sbThumb.Height = $nh } }
        else {
            $th = [Math]::Max(22, [int](($vis / $tot) * ($sbTrack.Height - 4))); $maxT = [Math]::Max(1, $sbTrack.Height - 4 - $th); $maxIdx = [Math]::Max(1, $tot - $vis)
            $nt = 2 + [int]([Math]::Min(1.0, ($top / $maxIdx)) * $maxT); if ($sbThumb.Height -ne $th -or $sbThumb.Top -ne $nt) { $sbThumb.Height = $th; $sbThumb.Top = $nt }
        }
    }.GetNewClosure()
    $scrollStep = {
        param([int]$Delta)
        if ($ScrollCtrl -is [System.Windows.Forms.ListBox]) {
            $ScrollCtrl.TopIndex = [Math]::Max(0, [Math]::Min([Math]::Max(0, $ScrollCtrl.Items.Count - 1), $ScrollCtrl.TopIndex + $Delta))
        } elseif ($ScrollCtrl -is [System.Windows.Forms.TextBoxBase]) { [void][Win32Drag]::SendMessage($ScrollCtrl.Handle, 0x00B6, 0, [int]$Delta) }
        & $syncSb
    }.GetNewClosure()
    $sbTrack.Add_Paint({ param($s, $e); $amb = if (([System.Windows.Forms.Form]::ActiveForm -ne $TargetForm) -or ($GetDimmed -and (& $GetDimmed))) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $pn = New-Object System.Drawing.Pen($amb, 1); $e.Graphics.DrawRectangle($pn, 0, 0, ($s.Width - 1), ($s.Height - 1)); $pn.Dispose() }.GetNewClosure())
    $sbThumb.Add_MouseDown({ param($s, $e); if ($e.Button -eq "Left") { $st.Drag = $true; $st.OffY = $e.Y } }.GetNewClosure())
    $sbThumb.Add_MouseMove({ param($s, $e); if ($st.Drag) { $trH = [Math]::Max(1, $sbTrack.Height - 4 - $sbThumb.Height); $nt = [Math]::Min($trH, [Math]::Max(0, $sbThumb.Top - 2 + ($e.Y - $st.OffY))); $sbThumb.Top = 2 + $nt; $ratio = $nt / $trH; if ($ScrollCtrl -is [System.Windows.Forms.ListBox]) { $ScrollCtrl.TopIndex = [int]($ratio * [Math]::Max(0, $ScrollCtrl.Items.Count - 1)) } elseif ($ScrollCtrl -is [System.Windows.Forms.TextBoxBase]) { $curT = ([Win32Drag]::SendMessage($ScrollCtrl.Handle, 0x00CE, 0, 0)).ToInt32(); $allL = ([Win32Drag]::SendMessage($ScrollCtrl.Handle, 0x00BA, 0, 0)).ToInt32(); $tgtL = [int]($ratio * [Math]::Max(0, $allL - 1)); [void][Win32Drag]::SendMessage($ScrollCtrl.Handle, 0x00B6, 0, [int]($tgtL - $curT)) } } }.GetNewClosure())
    $sbThumb.Add_MouseUp({ $st.Drag = $false }.GetNewClosure())
    $TargetForm.Add_MouseMove({ param($s, $e); $mX = [int]($TargetForm.Width / 2); $h = $TargetForm.Height; $uH = ($e.Y -ge ($h - 24) -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)); $dH = ($e.Y -ge ($h - 24) -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)); $mH = ($e.Y -le 22 -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)); $pH = ($e.Y -le 22 -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)); if ($uH -ne $st.UpHov -or $dH -ne $st.DownHov -or $mH -ne $st.MinusHov -or $pH -ne $st.PlusHov) { $st.UpHov = $uH; $st.DownHov = $dH; $st.MinusHov = $mH; $st.PlusHov = $pH; $TargetForm.Invalidate() } }.GetNewClosure())
    $TargetForm.Add_MouseDown({ param($s, $e); if ($e.Button -ne "Left") { return }; $mX = [int]($TargetForm.Width / 2); $h = $TargetForm.Height; $uH = ($e.Y -ge ($h - 24) -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)); $dH = ($e.Y -ge ($h - 24) -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)); $mH = ($e.Y -le 22 -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)); $pH = ($e.Y -le 22 -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)); if ($uH) { & $scrollStep -6 } elseif ($dH) { & $scrollStep 6 } elseif ($mH -and $OnZoomOut) { & $OnZoomOut; & $syncSb } elseif ($pH -and $OnZoomIn) { & $OnZoomIn; & $syncSb } }.GetNewClosure())
    $TargetForm.Add_Paint({ param($sender, $e); $g = $e.Graphics; $g.SmoothingMode = "AntiAlias"; $amb = if (([System.Windows.Forms.Form]::ActiveForm -ne $TargetForm) -or ($GetDimmed -and (& $GetDimmed))) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $penO = New-Object System.Drawing.Pen($amb, 4); $penI = New-Object System.Drawing.Pen($amb, 1); $brA = New-Object System.Drawing.SolidBrush($amb); $w = $sender.Width; $h = $sender.Height; $oL = 2; $oT = 9; $oR = $w - 2; $oB = $h - 12; $iL = 7; $iT = 14; $iR = $w - 8; $iB = $h - 17; $mX = [int]($w / 2); $mL = $mX - 42; $mR = $mL + 22; $pL = $mX + 20; $pR = $pL + 22; $t1S = $mL - 8; $t1E = $mR + 8; $t2S = $pL - 8; $t2E = $pR + 8; $g.DrawLine($penO, 0, $oT, 15, $oT); $g.DrawLine($penO, 142, $oT, $t1S, $oT); $g.DrawLine($penO, $t1E, $oT, $t2S, $oT); $g.DrawLine($penO, $t2E, $oT, $w, $oT); $g.DrawLine($penI, $iL, $iT, 15, $iT); $g.DrawLine($penI, 142, $iT, $t1S, $iT); $g.DrawLine($penI, $t1E, $iT, $t2S, $iT); $g.DrawLine($penI, $t2E, $iT, $iR, $iT); $penGl = New-Object System.Drawing.Pen($amb, 2); $penDk = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml("#0D1117"), 2); $rMin = New-Object System.Drawing.Rectangle($mL, 3, 22, 16); if ($st.MinusHov) { $g.FillRectangle($brA, $rMin); $pM = $penDk } else { $pM = $penGl }; $g.DrawLine($pM, ($mL + 5), 11, ($mR - 5), 11); $rPls = New-Object System.Drawing.Rectangle($pL, 3, 22, 16); if ($st.PlusHov) { $g.FillRectangle($brA, $rPls); $pP = $penDk } else { $pP = $penGl }; $g.DrawLine($pP, ($pL + 5), 11, ($pR - 5), 11); $g.DrawLine($pP, ($pL + 11), 5, ($pL + 11), 17); $penGl.Dispose(); $penDk.Dispose(); $g.DrawLine($penO, $oL, $oT, $oL, $oB + 2); $g.DrawLine($penO, $oR, $oT, $oR, $oB + 2); $g.DrawLine($penI, $iL, $iT, $iL, $iB); $g.DrawLine($penI, $iR, $iT, $iR, $iB); $g.DrawLine($penI, 15, 48, ($w - 16), 48); $uL = $mX - 42; $uT = $h - 20; $uR = $uL + 22; $uB = $h - 4; $dL = $mX + 20; $dT = $h - 20; $dR = $dL + 22; $dB = $h - 4; $b1S = $uL - 8; $b1E = $uR + 8; $b2S = $dL - 8; $b2E = $dR + 8; $g.DrawLine($penO, 0, $oB, $b1S, $oB); $g.DrawLine($penO, $b1E, $oB, $b2S, $oB); $g.DrawLine($penO, $b2E, $oB, $w, $oB); $g.DrawLine($penI, $iL, $iB, $b1S, $iB); $g.DrawLine($penI, $b1E, $iB, $b2S, $iB); $g.DrawLine($penI, $b2E, $iB, $iR, $iB); $upPts = [System.Drawing.Point[]]@((New-Object System.Drawing.Point(($uL + 11), ($uT + 2))), (New-Object System.Drawing.Point(($uL + 3), ($uB - 2))), (New-Object System.Drawing.Point(($uR - 3), ($uB - 2)))); if ($st.UpHov) { $g.FillPolygon($brA, $upPts) } else { $g.DrawPolygon($penI, $upPts) }; $dnPts = [System.Drawing.Point[]]@((New-Object System.Drawing.Point(($dL + 3), ($dT + 2))), (New-Object System.Drawing.Point(($dR - 3), ($dT + 2))), (New-Object System.Drawing.Point(($dL + 11), ($dB - 2)))); if ($st.DownHov) { $g.FillPolygon($brA, $dnPts) } else { $g.DrawPolygon($penI, $dnPts) }; $penO.Dispose(); $penI.Dispose(); $brA.Dispose() }.GetNewClosure())
    $TargetForm.Add_Shown($syncSb); $TargetForm.Add_Resize($syncSb); $TargetForm.Add_Activated($syncSb); $TargetForm.Add_Deactivate($syncSb)
    if ($ScrollCtrl -is [System.Windows.Forms.ListBox]) { $ScrollCtrl.Add_SelectedIndexChanged($syncSb); $ScrollCtrl.Add_MouseWheel($syncSb) } elseif ($ScrollCtrl -is [System.Windows.Forms.TextBoxBase]) { $ScrollCtrl.Add_TextChanged($syncSb); $ScrollCtrl.Add_KeyUp($syncSb); $ScrollCtrl.Add_MouseUp($syncSb); $ScrollCtrl.Add_MouseWheel($syncSb) }
    $sbPoll = New-Object System.Windows.Forms.Timer; $sbPoll.Interval = 150
    $sbPoll.Add_Tick({ if ($TargetForm -and -not $TargetForm.IsDisposed -and $TargetForm.Visible) { & $syncSb } }.GetNewClosure())
    $TargetForm.Add_Shown({ & $syncSb; $sbPoll.Start() }.GetNewClosure())
    $TargetForm.Add_FormClosed({ try { $sbPoll.Stop(); $sbPoll.Dispose() } catch {} }.GetNewClosure())
    return $syncSb
}
function Show-CrtHelp {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $hSizes = @(@(860, 500), @(1040, 620), @(1200, 720), @(1360, 820)); $hState = @{ SizeIdx = 1; Dimmed = $false; Filtered = @() }
    $hForm = New-Object System.Windows.Forms.Form; $hForm.FormBorderStyle = "None"; $hForm.Size = New-Object System.Drawing.Size(900, 580); $hForm.StartPosition = "CenterScreen"; $hForm.BackColor = $bgDark; $hForm.KeyPreview = $true
    $hForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($hForm, $true, $null)
    $hForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($hState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $hForm.Close() }.GetNewClosure()); $hForm.Controls.Add($lblEsc)
    $lblZoomOut = New-Object System.Windows.Forms.Label; $lblZoomOut.Text = "[ - ]"; $lblZoomOut.Location = New-Object System.Drawing.Point(790, 2); $lblZoomOut.Size = New-Object System.Drawing.Size(44, 18); $lblZoomOut.TextAlign = "MiddleCenter"; $lblZoomOut.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblZoomOut.BackColor = $bgDark; $lblZoomOut.ForeColor = $amber; $lblZoomOut.Cursor = "Hand"
    $lblZoomIn = New-Object System.Windows.Forms.Label; $lblZoomIn.Text = "[ + ]"; $lblZoomIn.Location = New-Object System.Drawing.Point(838, 2); $lblZoomIn.Size = New-Object System.Drawing.Size(44, 18); $lblZoomIn.TextAlign = "MiddleCenter"; $lblZoomIn.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblZoomIn.BackColor = $bgDark; $lblZoomIn.ForeColor = $amber; $lblZoomIn.Cursor = "Hand"
    $lblZoomOut.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblZoomOut.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $lblZoomIn.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblZoomIn.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); 
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "[MONITOR HELP CRT]"; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(864, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"
    Enable-CrtWindowDrag -TargetForm $hForm -Handles @($lblHead, $hForm); $hForm.Controls.Add($lblHead)
    $lblSearch = New-Object System.Windows.Forms.Label; $lblSearch.Text = if ($global:CrtLang -eq "EN") { "SEARCH:" } else { "KERESÉS:" }; $lblSearch.Location = New-Object System.Drawing.Point(18, 56); $lblSearch.Size = New-Object System.Drawing.Size(82, 24); $lblSearch.TextAlign = "MiddleLeft"; $lblSearch.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblSearch.BackColor = $bgDark; $lblSearch.ForeColor = $amber; $hForm.Controls.Add($lblSearch)
    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = New-Object System.Drawing.Point(102, 56); $tbSearch.Size = New-Object System.Drawing.Size(420, 24); $tbSearch.BackColor = $bgDark; $tbSearch.ForeColor = $amber; $tbSearch.BorderStyle = "FixedSingle"; $tbSearch.Font = New-Object System.Drawing.Font("Consolas", 10); $hForm.Controls.Add($tbSearch)
    $lblCnt = New-Object System.Windows.Forms.Label; $lblCnt.Location = New-Object System.Drawing.Point(530, 56); $lblCnt.Size = New-Object System.Drawing.Size(350, 24); $lblCnt.TextAlign = "MiddleRight"; $lblCnt.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblCnt.BackColor = $bgDark; $lblCnt.ForeColor = $gray; $hForm.Controls.Add($lblCnt)
    $lbHelpWrap = New-Object System.Windows.Forms.Panel; $lbHelpWrap.Location = New-Object System.Drawing.Point(18, 88); $lbHelpWrap.Size = New-Object System.Drawing.Size(990, 480); $lbHelpWrap.BackColor = $bgDark; $lbHelp = New-Object System.Windows.Forms.ListBox; $lbHelp.Location = New-Object System.Drawing.Point(0, 0); $lbHelp.Size = New-Object System.Drawing.Size(1012, 480); $lbHelp.BackColor = $bgDark; $lbHelp.ForeColor = $amber; $lbHelp.BorderStyle = "FixedSingle"; $lbHelp.IntegralHeight = $false; $lbHelp.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lbHelp.DrawMode = "OwnerDrawFixed"; $lbHelp.ItemHeight = 22
    $lbHelp.Add_DrawItem({ param($s, $e); if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }; $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected); $amb = if ($hState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }; $bg = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $bBack = New-Object System.Drawing.SolidBrush($(if ($isSel) { $amb } else { $bg })); $e.Graphics.FillRectangle($bBack, $e.Bounds); $fg = if ($isSel) { $bg } else { $amb }; [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Items[$e.Index].ToString(), $s.Font, $e.Bounds, $fg, ([System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)); $bBack.Dispose() }.GetNewClosure())
    $lbHelpWrap.Controls.Add($lbHelp); $hForm.Controls.Add($lbHelpWrap)
    $allHelp = New-Object System.Collections.ArrayList
    foreach ($be in @(@{ Cat = "[BILLENTYŰ]"; Key = "F1"; Cmd = "help"; Desc = "Interaktív CRT parancs- és gyorsbillentyű-súgó" }, @{ Cat = "[BILLENTYŰ]"; Key = "history / hist"; Cmd = "history"; Desc = "Parancspaletta és parancstörténet" }, @{ Cat = "[BILLENTYŰ]"; Key = "Ctrl + I"; Cmd = "sys"; Desc = "Élő rendszer- és hardverdiagnosztika" }, @{ Cat = "[BILLENTYŰ]"; Key = "Ctrl + Alt + M"; Cmd = ""; Desc = "miniMONITORIS CRT játék" }, @{ Cat = "[CRT MODUL]"; Key = "mc / commander"; Cmd = "mc"; Desc = "Kétpaneles Monitor Commander fájlkezelő" }, @{ Cat = "[CRT MODUL]"; Key = "proc / top"; Cmd = "proc"; Desc = "Élő CRT folyamatkezelő" }, @{ Cat = "[PARANCS]"; Key = "bm add [név]"; Cmd = "bm add"; Desc = "Aktuális mappa azonnali mentése könyvjelzőként" }, @{ Cat = "[RENDSZER]"; Key = "Ctrl + N"; Cmd = ""; Desc = "Új munkamenet-mappafül megnyitása az aktuális könyvtárban" }, @{ Cat = "[RENDSZER]"; Key = "kill"; Cmd = "kill"; Desc = "Az egész Monitor és az összes munkamenet azonnali, erőltetett bezárása (rákérdezés nélkül)" }, @{ Cat = "[RENDSZER]"; Key = "exit"; Cmd = "exit"; Desc = "Biztonságos Monitor-kilépés (minden fül és aktív/inaktív CRT ablak ellenőrzésével)" }, @{ Cat = "[RENDSZER]"; Key = "quit"; Cmd = "quit"; Desc = "Aktuális mappafül bezárása, visszalépés az előző fülre (+ ottani CRT ablak aktiválása)" }, @{ Cat = "[CRT MODUL]"; Key = "clock / worldclock / tz"; Cmd = "clock"; Desc = "Retro világóra (Analóg számlap / 7-Segment LED / Flip-Dot mátrix) [Ctrl+Alt+W]" }, @{ Cat = "[CRT MODUL]"; Key = "matrix / screensaver / crt"; Cmd = "matrix"; Desc = "Teljes képernyős 2-módú retro CRT képernyővédő: Matrix Rain / 3D Starfield (Space = módváltás) [Ctrl+Alt+S]" }, @{ Cat = "[CRT MODUL]"; Key = "mail / email / smtp"; Cmd = "mail"; Desc = "Közvetlen SMTP e-mail küldő (Gmail/Office365 SMTP Setup, csatolmány, írógép stílus) [Ctrl+Alt+E]" }, @{ Cat = "[CRT MODUL]"; Key = "pass / pwd"; Cmd = "pass"; Desc = "Kriptográfiai jelszógenerátor, saját jelszó elemző, mentés és e-mail küldés (Ctrl+Alt+P)" }, @{ Cat = "[CRT MODUL]"; Key = "report / about"; Cmd = "report"; Desc = "Rendszer- és Monitor állapotjelentés (v60) [Ctrl+Alt+R]" }, @{ Cat = "[CRT MODUL]"; Key = "regex / rx"; Cmd = "regex"; Desc = "Élő reguláris kifejezés tesztelő és minta-könyvtár (Ctrl+Alt+X)" }, @{ Cat = "[CRT MODUL]"; Key = "diff / compare"; Cmd = "diff"; Desc = "Kétfájlos soronkénti szöveg- és kód-összehasonlító (Ctrl+Alt+M)" }, @{ Cat = "[CRT MODUL]"; Key = "data / json / xml"; Cmd = "data"; Desc = "JSON / XML formázó és szintaxis-ellenőrző (Ctrl+Alt+D)" }, @{ Cat = "[CRT MODUL]"; Key = "hash / encode"; Cmd = "hash"; Desc = "Kriptográfiai Hash (SHA/MD5) és Base64/URL/Hex kódoló (Ctrl+Alt+H)" }, @{ Cat = "[CRT MODUL]"; Key = "sched / tasks"; Cmd = "sched"; Desc = "CRT időzítő és Windows feladatütemező (Ctrl+T)" }, @{ Cat = "[CRT MODUL]"; Key = "alias / aliases"; Cmd = "alias"; Desc = "Egyedi és beépített parancs-álnevek (Ctrl+Alt+A)" }, @{ Cat = "[CRT MODUL]"; Key = "env / reg"; Cmd = "env"; Desc = "Környezeti változók és Registry Indítópult (Ctrl+E)" }, @{ Cat = "[CRT MODUL]"; Key = "jobs / bg"; Cmd = "jobs"; Desc = "Háttérfolyamatok kezelése és kimenet-olvasás (Ctrl+J)" }, @{ Cat = "[CRT MODUL]"; Key = "win / gui"; Cmd = "win"; Desc = "Windows Ablakok, Szolgáltatások és Vezérlőpult GUI (Ctrl+G)" }, @{ Cat = "[CRT MODUL]"; Key = "watch"; Cmd = "watch"; Desc = "Valós idejű háttér-fájlfigyelő démon (Ctrl+W)" }, @{ Cat = "[CRT MODUL]"; Key = "logs / logview"; Cmd = "logs"; Desc = "Munkamenet-napló és eseménykereső (Ctrl+L)" }, @{ Cat = "[CRT MODUL]"; Key = "snip / snippets"; Cmd = "snip"; Desc = "Tartós CRT parancs- és kódrészlet-sablonok (Ctrl+K)" }, @{ Cat = "[CRT MODUL]"; Key = "net / ports"; Cmd = "net"; Desc = "Hálózati TCP portok és aktív kapcsolatok (Ctrl+P)" }, @{ Cat = "[CRT MODUL]"; Key = "bm / bookmarks"; Cmd = "bm"; Desc = "Tartós CRT mappa- és projekt-könyvjelzőző (Ctrl+B)" }, @{ Cat = "[CRT MODUL]"; Key = "clip / clipb"; Cmd = "clip"; Desc = "Vágólap-történet ([CRT] + [KÜLSŐ] figyeléssel)" }, @{ Cat = "[CRT MODUL]"; Key = "sys / diag"; Cmd = "sys"; Desc = "Élő rendszer- és hardverdiagnosztikai monitor" }, @{ Cat = "[CRT MODUL]"; Key = "calc"; Cmd = "calc"; Desc = "Tudományos CRT számológép" }, @{ Cat = "[CRT MODUL]"; Key = "view <fájl>"; Cmd = "view "; Desc = "Csak olvasható CRT fájlnézegető" }, @{ Cat = "[CRT MODUL]"; Key = "edit <fájl>"; Cmd = "edit "; Desc = "CRT szövegszerkesztő" }, @{ Cat = "[PARANCS]"; Key = "rename [név]"; Cmd = "rename "; Desc = "Aktív munkamenet-mappafül címének egyedi átnevezése" }, @{ Cat = "[PARANCS]"; Key = "alias [k=v]"; Cmd = "alias "; Desc = "Tartós egyéni parancs-rövidítések (aliasok) kezelése" }, @{ Cat = "[PARANCS]"; Key = "inbox"; Cmd = "inbox"; Desc = "Külső üzenet- és kódcsatorna (inbox\) állapota és olvasása" }, @{ Cat = "[PARANCS]"; Key = "export [clip]"; Cmd = "export "; Desc = "Munkamenet kimenetének mentése / vágólapra" }, @{ Cat = "[PARANCS]"; Key = "help / sugo / ?"; Cmd = "help"; Desc = "CRT Súgó ablak megnyitása" })) { [void]$allHelp.Add([PSCustomObject]$be) }
    if ($script:AliasesMap) { foreach ($ak in ($script:AliasesMap.Keys | Sort-Object)) { [void]$allHelp.Add([PSCustomObject]@{ Cat = "[ALIAS]"; Key = $ak; Cmd = $ak; Desc = "Rövidítés -> $($script:AliasesMap[$ak])" }) } }
    $applyHelpFilter = { $q = $tbSearch.Text.Trim().ToLower(); $lbHelp.BeginUpdate(); $lbHelp.Items.Clear(); $matched = @($allHelp | Where-Object { -not $q -or $_.Cat.ToLower().Contains($q) -or $_.Key.ToLower().Contains($q) -or $_.Desc.ToLower().Contains($q) }); $hState.Filtered = $matched; foreach ($m in $matched) { [void]$lbHelp.Items.Add(("{0,-12} {1,-18} | {2}" -f $m.Cat, $m.Key, $m.Desc)) }; if ($lbHelp.Items.Count -gt 0) { $lbHelp.SelectedIndex = 0 }; $lblCnt.Text = "Találatok: $($matched.Count) / $($allHelp.Count)  (Enter = Azonnali indítás)"; $lbHelp.EndUpdate() }.GetNewClosure()
    $insertSelected = { param([bool]$AutoRun = $true); if ($lbHelp.SelectedIndex -lt 0 -or $lbHelp.SelectedIndex -ge $hState.Filtered.Count) { return }; $selCmd = $hState.Filtered[$lbHelp.SelectedIndex].Cmd; if ($selCmd -match '^(?:help|\?)$') { return }; $hForm.Close(); if ($OwnerSession -and $selCmd) { $box = $OwnerSession.Box; $lp = $box.Text.LastIndexOf(">_: "); $rs = if ($lp -ge 0) { $lp + 4 } else { $OwnerSession.PromptStartIndex }; $box.SelectionStart = $rs; $box.SelectionLength = ($box.TextLength - $rs); $box.SelectionColor = [System.Drawing.Color]::White; $box.SelectedText = $selCmd; $box.SelectionStart = $box.TextLength; $form.Activate(); $box.Focus() | Out-Null; if ($AutoRun -and -not $selCmd.EndsWith(" ") -and $OwnerSession.RunPaletteCmd) { & $OwnerSession.RunPaletteCmd $selCmd } } }.GetNewClosure()
    $applyHelpLayout = { $nw = $hSizes[$hState.SizeIdx][0]; $nh = $hSizes[$hState.SizeIdx][1]; $curFs = @(8.5, 9.5, 11.0, 12.5)[$hState.SizeIdx]; $curHs = @(8.5, 10.0, 11.0, 12.5)[$hState.SizeIdx]; $hForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $hForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $hForm.Size = New-Object System.Drawing.Size($nw, $nh); $hForm.ClientSize = New-Object System.Drawing.Size($nw, $nh); $lblZoomIn.Location = New-Object System.Drawing.Point(($nw - 62), 2); $lblZoomOut.Location = New-Object System.Drawing.Point(($nw - 110), 2); $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold); $lblSearch.Font = New-Object System.Drawing.Font("Consolas", $curFs, [System.Drawing.FontStyle]::Bold); $tbSearch.Font = New-Object System.Drawing.Font("Consolas", ($curFs + 0.5)); $lblCnt.Size = New-Object System.Drawing.Size(($nw - 548), 24); $snapH = [Math]::Floor(($nh - 114) / 22) * 22; $lbHelpWrap.Size = New-Object System.Drawing.Size(($nw - 50), $snapH); $lbHelp.Size = New-Object System.Drawing.Size(($nw - 28), $snapH); $lbHelp.Font = New-Object System.Drawing.Font("Consolas", $curFs); $lbHelp.ItemHeight = @(20, 22, 25, 28)[$hState.SizeIdx]; $hForm.Invalidate() }.GetNewClosure()
    $lblZoomOut.Add_Click({ if ($hState.SizeIdx -gt 0) { $hState.SizeIdx--; & $applyHelpLayout } }.GetNewClosure()); $lblZoomIn.Add_Click({ if ($hState.SizeIdx -lt 3) { $hState.SizeIdx++; & $applyHelpLayout } }.GetNewClosure())
    $tbSearch.Add_TextChanged({ & $applyHelpFilter }.GetNewClosure()); $lbHelp.Add_DoubleClick({ & $insertSelected $true }.GetNewClosure())
    $navHelp = { param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($hState.SizeIdx -lt 3) { $hState.SizeIdx++; & $applyHelpLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($hState.SizeIdx -gt 0) { $hState.SizeIdx--; & $applyHelpLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "Down") { if ($lbHelp.SelectedIndex -lt ($lbHelp.Items.Count - 1)) { $lbHelp.SelectedIndex++ }; $e.Handled = $true } elseif ($e.KeyCode -eq "Up") { if ($lbHelp.SelectedIndex -gt 0) { $lbHelp.SelectedIndex-- }; $e.Handled = $true } elseif ($e.KeyCode -eq "Enter") { & $insertSelected $true; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "Escape") { $hForm.Close(); $e.Handled = $true } }.GetNewClosure()
    $tbSearch.Add_KeyDown($navHelp); $lbHelp.Add_KeyDown($navHelp)
    $hForm.Add_Deactivate({ $hState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblZoomOut.ForeColor = $gray; $lblZoomIn.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblSearch.ForeColor = $gray; $tbSearch.ForeColor = $gray; $lbHelp.ForeColor = $gray; $hForm.Invalidate() }.GetNewClosure())
    $hForm.Add_Activated({ $hState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblZoomOut.ForeColor = $amber; $lblZoomIn.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblSearch.ForeColor = $amber; $tbSearch.ForeColor = $amber; $lbHelp.ForeColor = $amber; $hForm.Invalidate() }.GetNewClosure())
    $syncH = Enable-CrtChrome -TargetForm $hForm -ScrollCtrl $lbHelp -OnZoomOut { if ($hState.SizeIdx -gt 0) { $hState.SizeIdx--; & $applyHelpLayout } }.GetNewClosure() -OnZoomIn { if ($hState.SizeIdx -lt 3) { $hState.SizeIdx++; & $applyHelpLayout } }.GetNewClosure() -GetDimmed { $hState.Dimmed }; & $applyHelpLayout; & $applyHelpFilter; & $syncH
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $hForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($hForm)) { $script:OpenEditors.Add($hForm) }
    $hForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR HELP CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $hForm.Add_Shown({ $tbSearch.Focus() | Out-Null }.GetNewClosure()); $hForm.Show($form)
}
function Show-CrtSystemMonitor {
    param($OwnerSession = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $sSizes = @(@(780, 500), @(920, 600), @(1100, 720), @(1280, 820))
    $sState = @{ SizeIdx = 1; Paused = $false; Dimmed = $false; LastText = "" }
    $sForm = New-Object System.Windows.Forms.Form
    $sForm.FormBorderStyle = "None"; $sForm.Size = New-Object System.Drawing.Size(920, 600)
    $sForm.StartPosition = "CenterScreen"; $sForm.BackColor = $bgDark; $sForm.KeyPreview = $true
    $sForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($sForm, $true, $null)
    $sForm.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($sState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $sForm.Close() }.GetNewClosure()); $sForm.Controls.Add($lblEsc)
    $lblZoomOut = New-Object System.Windows.Forms.Label; $lblZoomOut.Text = "[ - ]"; $lblZoomOut.Location = New-Object System.Drawing.Point(810, 2); $lblZoomOut.Size = New-Object System.Drawing.Size(44, 18); $lblZoomOut.TextAlign = "MiddleCenter"; $lblZoomOut.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblZoomOut.BackColor = $bgDark; $lblZoomOut.ForeColor = $amber; $lblZoomOut.Cursor = "Hand"
    $lblZoomIn = New-Object System.Windows.Forms.Label; $lblZoomIn.Text = "[ + ]"; $lblZoomIn.Location = New-Object System.Drawing.Point(858, 2); $lblZoomIn.Size = New-Object System.Drawing.Size(44, 18); $lblZoomIn.TextAlign = "MiddleCenter"; $lblZoomIn.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblZoomIn.BackColor = $bgDark; $lblZoomIn.ForeColor = $amber; $lblZoomIn.Cursor = "Hand"
    $lblZoomOut.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblZoomOut.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $lblZoomIn.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $lblZoomIn.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); 
    $lblHead = New-Object System.Windows.Forms.Label; $lblHead.Text = "[MONITOR SYSTEM CRT]"; $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(884, 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = "SizeAll"
    Enable-CrtWindowDrag -TargetForm $sForm -Handles @($lblHead, $sForm); $sForm.Controls.Add($lblHead)
    $rtbSys = New-Object System.Windows.Forms.RichTextBox; $rtbSys.Location = New-Object System.Drawing.Point(20, 56); $rtbSys.Size = New-Object System.Drawing.Size(880, 490); $rtbSys.BackColor = $bgDark; $rtbSys.ForeColor = $amber; $rtbSys.BorderStyle = "None"; $rtbSys.ReadOnly = $true; $rtbSys.TabStop = $false; $rtbSys.ScrollBars = "None"; $rtbSys.Font = New-Object System.Drawing.Font("Consolas", 10); $sForm.Controls.Add($rtbSys); Enable-CrtSelection -Rtb $rtbSys
    $sysBtns = New-Object System.Collections.ArrayList
    foreach ($bd in @(@{ Act = "Snip"; Txt = "F2 + Sablonba" }, @{ Act = "Pause"; Txt = "Space Szünet" }, @{ Act = "Copy"; Txt = "C Vágólapra" }, @{ Act = "Exit"; Txt = "Esc Kilépés" })) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $bd.Txt; $b.TabStop = $false; $b.Tag = $bd.Act; $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 8.0, [System.Drawing.FontStyle]::Bold)
        $b.Add_MouseEnter({ $this.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.FlatAppearance.BorderSize = 2 }); $b.Add_MouseLeave({ $this.FlatAppearance.BorderSize = 1; $this.FlatAppearance.BorderColor = if ($sState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $sForm.Controls.Add($b); $null = $sysBtns.Add($b)
    }
    $mkBar = { param([double]$Pct, [int]$W = 26) $pc = [Math]::Max(0, [Math]::Min(100, $Pct)); $fl = [int][Math]::Round(($pc / 100.0) * $W); return ("[" + ("#" * $fl) + ("-" * ($W - $fl)) + "]") }
    $sysStatic = @{ OS = ""; CPU = ""; Cores = 0; Host = $env:COMPUTERNAME }
    try { $osObj = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue; $cpuObj = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1; if ($osObj) { $sysStatic.OS = "$($osObj.Caption) ($($osObj.OSArchitecture))" }; if ($cpuObj) { $sysStatic.CPU = $cpuObj.Name.Trim(); $sysStatic.Cores = [int]$cpuObj.NumberOfLogicalProcessors } } catch {}
    $refreshSys = {
        try {
            $osLive = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
            $cpuLoad = 0; try { $cpuLoad = [double](Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Measure-Object -Property LoadPercentage -Average).Average } catch {}
            $totRam = if ($osLive) { [Math]::Round($osLive.TotalVisibleMemorySize / 1MB, 2) } else { 0 }; $freeRam = if ($osLive) { [Math]::Round($osLive.FreePhysicalMemory / 1MB, 2) } else { 0 }; $usedRam = [Math]::Round($totRam - $freeRam, 2)
            $ramPct = if ($totRam -gt 0) { [Math]::Round(($usedRam / $totRam) * 100, 1) } else { 0 }
            $upStr = "N/A"; if ($osLive -and $osLive.LastBootUpTime) { $u = (Get-Date) - $osLive.LastBootUpTime; $upStr = "{0} nap, {1:00}:{2:00}:{3:00}" -f $u.Days, $u.Hours, $u.Minutes, $u.Seconds }
            $stTag = if ($sState.Paused) { " [SZÜNETELTETVE]" } else { " [ÉLŐ — $(Get-Date -Format 'HH:mm:ss')]" }
            $sb = New-Object System.Text.StringBuilder
            [void]$sb.AppendLine("RENDSZER ÉS HARDVER ÁTTEKINTÉS$stTag`r`n------------------------------------------------------------------------------")
            [void]$sb.AppendLine(("  Gépnév / Felhasználó : {0} ({1}\{2})" -f $sysStatic.Host, $env:USERDOMAIN, $env:USERNAME))
            [void]$sb.AppendLine(("  Operációs rendszer   : {0}" -f $sysStatic.OS))
            [void]$sb.AppendLine(("  Processzor (CPU)     : {0} [{1} mag]" -f $sysStatic.CPU, $sysStatic.Cores))
            [void]$sb.AppendLine(("  Rendszer üzemidő     : {0}`r`n" -f $upStr))
            [void]$sb.AppendLine("ERŐFORRÁS-TERHELÉS`r`n------------------------------------------------------------------------------")
            [void]$sb.AppendLine(("  CPU terhelés         : {0} {1,5:N1} %" -f (& $mkBar $cpuLoad 28), $cpuLoad))
            [void]$sb.AppendLine(("  Memória (RAM)        : {0} {1,5:N1} % ({2:N2} / {3:N2} GB)`r`n" -f (& $mkBar $ramPct 28), $ramPct, $usedRam, $totRam))
            [void]$sb.AppendLine("LOGIKAI MEGHAJTÓK (TÁRHELY)`r`n------------------------------------------------------------------------------")
            foreach ($d in (Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction SilentlyContinue)) {
                $dt = [Math]::Round($d.Size / 1GB, 1); $df = [Math]::Round($d.FreeSpace / 1GB, 1); $du = [Math]::Round($dt - $df, 1); $dp = if ($dt -gt 0) { [Math]::Round(($du / $dt) * 100, 1) } else { 0 }; $vn = if ($d.VolumeName) { $d.VolumeName } else { "Helyi lemez" }
                [void]$sb.AppendLine(("  {0,-3} ({1,-12}) : {2} {3,5:N1} % (Szabad: {4:N1} / {5:N1} GB)" -f $d.DeviceID, $vn, (& $mkBar $dp 22), $dp, $df, $dt))
            }
            [void]$sb.AppendLine("`r`nAKTÍV HÁLÓZATI INTERFÉSZEK`r`n------------------------------------------------------------------------------")
            $nets = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike "127.*" -and $_.PrefixOrigin -ne "WellKnown" }
            if ($nets) { foreach ($n in $nets) { [void]$sb.AppendLine(("  {0,-26} : IPv4 = {1,-15} (/{2})" -f $n.InterfaceAlias, $n.IPAddress, $n.PrefixLength)) } } else { [void]$sb.AppendLine("  Nincs aktív külső IPv4 kapcsolat.") }
            $sState.LastText = $sb.ToString(); $rtbSys.Text = $sState.LastText
        } catch {}
    }.GetNewClosure()
    $applySysLayout = {
        $nw = $sSizes[$sState.SizeIdx][0]; $nh = $sSizes[$sState.SizeIdx][1]; $curFs = @(9.0, 10.0, 11.5, 13.0)[$sState.SizeIdx]; $curHs = @(8.5, 10.0, 11.0, 12.5)[$sState.SizeIdx]
        $sForm.MinimumSize = New-Object System.Drawing.Size($nw, $nh); $sForm.MaximumSize = New-Object System.Drawing.Size($nw, $nh); $sForm.Size = New-Object System.Drawing.Size($nw, $nh); $sForm.ClientSize = New-Object System.Drawing.Size($nw, $nh)
        $lblZoomIn.Location = New-Object System.Drawing.Point(($nw - 62), 2); $lblZoomOut.Location = New-Object System.Drawing.Point(($nw - 110), 2)
        $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22); $lblHead.Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold)
        $rtbSys.Size = New-Object System.Drawing.Size(($nw - 54), ($nh - 124)); $rtbSys.Font = New-Object System.Drawing.Font("Consolas", $curFs)
        $bw = [Math]::Floor(($nw - 36 - 36) / 4)
        for ($i = 0; $i -lt $sysBtns.Count; $i++) { $sysBtns[$i].Location = New-Object System.Drawing.Point((18 + $i * ($bw + 12)), ($nh - 50)); $sysBtns[$i].Size = New-Object System.Drawing.Size($bw, 26); $sysBtns[$i].Font = New-Object System.Drawing.Font("Consolas", $curHs, [System.Drawing.FontStyle]::Bold) }
        $sForm.Invalidate()
    }.GetNewClosure()
    foreach ($b in $sysBtns) { $b.Add_Click({ switch ($this.Tag) { "Refresh" { & $refreshSys } "Pause" { $sState.Paused = -not $sState.Paused; & $refreshSys } "Copy" { if ($sState.LastText) { [System.Windows.Forms.Clipboard]::SetText($sState.LastText) } } "Exit" { $sForm.Close() } } }.GetNewClosure()) }
    $lblZoomOut.Add_Click({ if ($sState.SizeIdx -gt 0) { $sState.SizeIdx--; & $applySysLayout } }.GetNewClosure()); $lblZoomIn.Add_Click({ if ($sState.SizeIdx -lt 3) { $sState.SizeIdx++; & $applySysLayout } }.GetNewClosure())
    $sForm.Add_KeyDown({ param($s, $e); if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($sState.SizeIdx -lt 3) { $sState.SizeIdx++; & $applySysLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($sState.SizeIdx -gt 0) { $sState.SizeIdx--; & $applySysLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.KeyCode -eq "F5") { & $refreshSys; $e.Handled = $true } elseif ($e.KeyCode -eq "Space") { $sState.Paused = -not $sState.Paused; & $refreshSys; $e.Handled = $true; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq "C") { if ($sState.LastText) { [System.Windows.Forms.Clipboard]::SetText($sState.LastText) }; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $sForm.Close(); $e.Handled = $true } }.GetNewClosure())
    $sTimer = New-Object System.Windows.Forms.Timer; $sTimer.Interval = 2000; $sTimer.Add_Tick({ if (-not $sState.Paused -and -not $sState.Dimmed -and $sForm.Visible) { & $refreshSys } }.GetNewClosure())
    $sForm.Add_Deactivate({ $sState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblZoomOut.ForeColor = $gray; $lblZoomIn.ForeColor = $gray; $lblHead.ForeColor = $gray; $rtbSys.ForeColor = $gray; foreach ($ctrl in $sysBtns) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray }; $sForm.Invalidate() }.GetNewClosure())
    $sForm.Add_Activated({ $sState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblZoomOut.ForeColor = $amber; $lblZoomIn.ForeColor = $amber; $lblHead.ForeColor = $amber; $rtbSys.ForeColor = $amber; foreach ($ctrl in $sysBtns) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber }; $sForm.Invalidate() }.GetNewClosure())
    $syncS = Enable-CrtChrome -TargetForm $sForm -ScrollCtrl $rtbSys -OnZoomOut { if ($sState.SizeIdx -gt 0) { $sState.SizeIdx--; & $applySysLayout } }.GetNewClosure() -OnZoomIn { if ($sState.SizeIdx -lt 3) { $sState.SizeIdx++; & $applySysLayout } }.GetNewClosure() -GetDimmed { $sState.Dimmed }; & $applySysLayout; & $refreshSys; & $syncS
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }; $sForm.Tag = @{ OwnerSess = $OwnerSession }; $sForm.Tag = @{ OwnerSess = $OwnerSession }; if (-not $script:OpenEditors.Contains($sForm)) { $script:OpenEditors.Add($sForm) }
    $sForm.Add_FormClosed({ try { $sTimer.Stop(); $sTimer.Dispose(); if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR SYSTEM CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $sTimer.Start(); $sForm.Show($form)
}
function Show-CrtProcessManager {
    param($OwnerSession = $null)
    $amber  = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $gray   = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")

    $pForm = New-Object System.Windows.Forms.Form
    $pForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $pForm.Size = New-Object System.Drawing.Size(960, 660)
    $pForm.StartPosition = "CenterScreen"
    $pForm.BackColor = $bgDark
    $pForm.KeyPreview = $true; $pForm.Add_KeyDown({ param($s, $e) if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($pSizeState.Idx -lt 2) { $pSizeState.Idx++; & $applyProcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($pSizeState.Idx -gt 0) { $pSizeState.Idx--; & $applyProcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return };  }.GetNewClosure())
    $pForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($pForm, $true, $null)
    $pForm.Add_HandleCreated({  })

    $lblEsc = New-Object System.Windows.Forms.Label
    $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18)
    $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($pForm.Tag -and $pForm.Tag.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    $lblEsc.Add_Click({ $pForm.Close() }.GetNewClosure())
    $pForm.Controls.Add($lblEsc)

    $lblHead = New-Object System.Windows.Forms.Label
    $lblHead.Text = "[MONITOR PROCESS CRT]  Élő Folyamatkezelő  (F1=RAM | F2=CPU | F3=Név | Space=Szünet | F8/Del=Leállítás)"
    $lblHead.Location = New-Object System.Drawing.Point(18, 22); $lblHead.Size = New-Object System.Drawing.Size(924, 22)
    $lblHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $lblHead.BackColor = $bgDark; $lblHead.ForeColor = $amber; $lblHead.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    $dragP = { param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { try { if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; [Win32Drag]::ReleaseCapture() | Out-Null; [Win32Drag]::SendMessage($pForm.Handle, 0xA1, 0x2, 0) | Out-Null } catch {} } }.GetNewClosure()
    Enable-CrtWindowDrag -TargetForm $pForm -Handles @($lblHead, $pForm)
    $pForm.Controls.Add($lblHead)

    $lblFilter = New-Object System.Windows.Forms.Label
    $lblFilter.Text = "SZŰRŐ (/):"; $lblFilter.Location = New-Object System.Drawing.Point(18, 56); $lblFilter.Size = New-Object System.Drawing.Size(92, 24)
    $lblFilter.TextAlign = "MiddleLeft"; $lblFilter.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblFilter.BackColor = $bgDark; $lblFilter.ForeColor = $amber
    $pForm.Controls.Add($lblFilter)

    $tbFilter = New-Object System.Windows.Forms.TextBox
    $tbFilter.Location = New-Object System.Drawing.Point(112, 56); $tbFilter.Size = New-Object System.Drawing.Size(260, 24)
    $tbFilter.BackColor = $bgDark; $tbFilter.ForeColor = $amber; $tbFilter.BorderStyle = "FixedSingle"
    $tbFilter.Font = New-Object System.Drawing.Font("Consolas", 10)
    $pForm.Controls.Add($tbFilter)

    $lblStat = New-Object System.Windows.Forms.Label
    $lblStat.Location = New-Object System.Drawing.Point(385, 56); $lblStat.Size = New-Object System.Drawing.Size(555, 24)
    $lblStat.TextAlign = "MiddleRight"; $lblStat.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblStat.BackColor = $bgDark; $lblStat.ForeColor = $gray
    $pForm.Controls.Add($lblStat)

    $lblCols = New-Object System.Windows.Forms.Label
    $lblCols.Text = (" {0,-7} {1,-30} {2,10} {3,11} {4,8}  {5}" -f "PID", "FOLYAMAT NEVE", "RAM (MB)", "CPU (s)", "SZÁLAK", "ÚTVONAL / ÁLLAPOT")
    $lblCols.Location = New-Object System.Drawing.Point(18, 86); $lblCols.Size = New-Object System.Drawing.Size(924, 24)
    $lblCols.TextAlign = "MiddleLeft"; $lblCols.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblCols.BackColor = $amber; $lblCols.ForeColor = $bgDark
    $pForm.Controls.Add($lblCols)

    $lbWrap = New-Object System.Windows.Forms.Panel
    $lbWrap.Location = New-Object System.Drawing.Point(18, 112); $lbWrap.Size = New-Object System.Drawing.Size(912, 496)
    $lbWrap.BackColor = $bgDark; $lbWrap.BorderStyle = "FixedSingle"
    $pForm.Controls.Add($lbWrap)

    $lbProc = New-Object System.Windows.Forms.ListBox; $lbProc.Name = "ProcList"
    $lbProc.Location = New-Object System.Drawing.Point(-1, -1); $lbProc.Size = New-Object System.Drawing.Size(934, 498)
    $lbProc.BackColor = $bgDark; $lbProc.ForeColor = $amber; $lbProc.BorderStyle = "None"
    $lbProc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Regular)
    $lbProc.IntegralHeight = $false; $lbProc.DrawMode = [System.Windows.Forms.DrawMode]::OwnerDrawFixed; $lbProc.ItemHeight = 22
    $lbWrap.Controls.Add($lbProc)

    $crtScroll = New-Object System.Windows.Forms.PictureBox
    $crtScroll.Location = New-Object System.Drawing.Point(933, 112); $crtScroll.Size = New-Object System.Drawing.Size(9, 496)
    $crtScroll.BackColor = $bgDark; $crtScroll.Cursor = [System.Windows.Forms.Cursors]::Hand
    

    $sbState = @{ Dragging = $false; ThumbY = 0; ThumbH = 40 }
    $crtScroll.Add_Paint({
        param($s, $e)
        $g = $e.Graphics
        $amb = if ($pState.Dimmed) { $gray } else { $amber }
        $penTrack = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml("#21262D"), 1)
        $bThumb = New-Object System.Drawing.SolidBrush($amb)
        $g.DrawRectangle($penTrack, 0, 0, ($s.Width - 1), ($s.Height - 1))
        $tot = $lbProc.Items.Count
        $vis = [Math]::Max(1, [Math]::Floor($lbWrap.Height / $lbProc.ItemHeight))
        if ($tot -gt $vis) {
            $th = [Math]::Max(24, [Math]::Floor(($vis / $tot) * ($s.Height - 4)))
            $maxTop = $tot - $vis
            $ratio = [Math]::Min(1.0, [Math]::Max(0.0, ($lbProc.TopIndex / $maxTop)))
            $ty = 2 + [Math]::Floor($ratio * ($s.Height - 4 - $th))
            $sbState.ThumbY = $ty; $sbState.ThumbH = $th
            $g.FillRectangle($bThumb, 2, $ty, ($s.Width - 4), $th)
        } else {
            $g.FillRectangle($bThumb, 2, 2, ($s.Width - 4), ($s.Height - 4))
        }
        $penTrack.Dispose(); $bThumb.Dispose()
    }.GetNewClosure())

    $jumpScroll = {
        param([int]$MouseY)
        $tot = $lbProc.Items.Count
        $vis = [Math]::Max(1, [Math]::Floor($lbWrap.Height / $lbProc.ItemHeight))
        if ($tot -le $vis) { return }
        $maxTop = $tot - $vis
        $usable = [Math]::Max(1, ($crtScroll.Height - $sbState.ThumbH))
        $ratio = [Math]::Min(1.0, [Math]::Max(0.0, (($MouseY - ($sbState.ThumbH / 2)) / $usable)))
        $lbProc.TopIndex = [Math]::Round($ratio * $maxTop)
        $crtScroll.Invalidate()
    }.GetNewClosure()

    $crtScroll.Add_MouseDown({ param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $sbState.Dragging = $true; & $jumpScroll $e.Y } }.GetNewClosure())
    $crtScroll.Add_MouseMove({ param($s, $e) if ($sbState.Dragging) { & $jumpScroll $e.Y } }.GetNewClosure())
    $crtScroll.Add_MouseUp({ param($s, $e) $sbState.Dragging = $false }.GetNewClosure())
    $lbProc.Add_MouseWheel({ $crtScroll.Invalidate() }.GetNewClosure())
    $lbProc.Add_KeyUp({ $crtScroll.Invalidate() }.GetNewClosure())
    $lbProc.Add_SelectedIndexChanged({ $crtScroll.Invalidate() }.GetNewClosure())

    $pState = @{ SortBy = "RAM"; Paused = $false; Items = @(); Dimmed = $false; OwnerSess = $OwnerSession }
    $pSizes = @(@(820, 540), @(960, 660), @(1180, 800))
    $pState.SizeIdx = 1
    $pBtns = @()

    $lblZoomOut = New-Object System.Windows.Forms.Label
    $lblZoomOut.Text = "[ - ]"; $lblZoomOut.Location = New-Object System.Drawing.Point(850, 2); $lblZoomOut.Size = New-Object System.Drawing.Size(44, 18)
    $lblZoomOut.TextAlign = "MiddleCenter"; $lblZoomOut.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblZoomOut.BackColor = $bgDark; $lblZoomOut.ForeColor = $amber; $lblZoomOut.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblZoomOut.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblZoomOut.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($pState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    

    $lblZoomIn = New-Object System.Windows.Forms.Label
    $lblZoomIn.Text = "[ + ]"; $lblZoomIn.Location = New-Object System.Drawing.Point(898, 2); $lblZoomIn.Size = New-Object System.Drawing.Size(44, 18)
    $lblZoomIn.TextAlign = "MiddleCenter"; $lblZoomIn.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblZoomIn.BackColor = $bgDark; $lblZoomIn.ForeColor = $amber; $lblZoomIn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblZoomIn.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblZoomIn.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($pState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    

    $applyProcLayout = {
        $nw = $pSizes[$pState.SizeIdx][0]; $nh = $pSizes[$pState.SizeIdx][1]
        $pForm.Size = New-Object System.Drawing.Size($nw, $nh)
        $lblZoomIn.Location = New-Object System.Drawing.Point(($nw - 62), 2)
        $lblZoomOut.Location = New-Object System.Drawing.Point(($nw - 110), 2)
        $lblHead.Size = New-Object System.Drawing.Size(($nw - 36), 22)
        $lblStat.Size = New-Object System.Drawing.Size(($nw - 405), 24)
        $lblCols.Size = New-Object System.Drawing.Size(($nw - 36), 24)
        $listH = [Math]::Floor(($nh - 172) / 22) * 22
        $lbWrap.Size = New-Object System.Drawing.Size(($nw - 48), $listH)
        $lbProc.Size = New-Object System.Drawing.Size(($nw - 26), ($listH + 2))
        $crtScroll.Location = New-Object System.Drawing.Point(($nw - 27), 112)
        $crtScroll.Size = New-Object System.Drawing.Size(9, $listH)
        $btnW = [Math]::Floor(($nw - 36 - (5 * 7)) / 6)
        $bx2 = 18
        $pAllBtns = @($pForm.Controls | Where-Object { $_ -is [System.Windows.Forms.Button] }); foreach ($btnObj in $pAllBtns) {
            $btnObj.Location = New-Object System.Drawing.Point($bx2, ($nh - 50))
            $btnObj.Size = New-Object System.Drawing.Size($btnW, 26)
            $bx2 += ($btnW + 7)
        }
        $crtScroll.Invalidate(); $pForm.Invalidate()
    }.GetNewClosure()

    $lblZoomOut.Add_Click({ if ($pState.SizeIdx -gt 0) { $pState.SizeIdx--; & $applyProcLayout } }.GetNewClosure())
    $lblZoomIn.Add_Click({ if ($pState.SizeIdx -lt 2) { $pState.SizeIdx++; & $applyProcLayout } }.GetNewClosure())

    $lbProc.Add_DrawItem({
        param($s, $e)
        try {
            if (-not $s -or $s.IsDisposed -or $e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }
            $txt = [string]$s.Items[$e.Index]
            $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected)
            $curCol = if ($pState.Dimmed) { $gray } else { $amber }
            $bg = if ($isSel) { $curCol } else { $bgDark }
            $fg = if ($isSel) { $bgDark } else { $curCol }
            $b = New-Object System.Drawing.SolidBrush($bg); $e.Graphics.FillRectangle($b, $e.Bounds); $b.Dispose()
            $fb = New-Object System.Drawing.SolidBrush($fg); $e.Graphics.DrawString($txt, $s.Font, $fb, ($e.Bounds.X + 2), ($e.Bounds.Y + 3)); $fb.Dispose()
        } catch {}
    }.GetNewClosure())
    $refreshProcs = {
        $selPid = $null
        if ($lbProc.SelectedIndex -ge 0 -and $lbProc.SelectedIndex -lt $pState.Items.Count) { $selPid = $pState.Items[$lbProc.SelectedIndex].Id }
        $flt = $tbFilter.Text.Trim()
        $all = Get-Process -ErrorAction SilentlyContinue
        $totCount = $all.Count
        $totRamMB = [Math]::Round((($all | Measure-Object -Property WorkingSet64 -Sum).Sum / 1MB), 0)

        if ($flt) {
            $all = $all | Where-Object { $_.ProcessName -like "*$flt*" -or "$($_.Id)" -like "*$flt*" }
        }
        $sorted = switch ($pState.SortBy) {
            "CPU"  { $all | Sort-Object -Property CPU -Descending }
            "Name" { $all | Sort-Object -Property ProcessName }
            default { $all | Sort-Object -Property WorkingSet64 -Descending }
        }
        $listArr = @($sorted | Select-Object -First 120)
        $pState.Items = $listArr

        $lbProc.BeginUpdate()
        $lbProc.Items.Clear()
        $newIdx = 0
        for ($i = 0; $i -lt $listArr.Count; $i++) {
            $pr = $listArr[$i]
            if ($selPid -and $pr.Id -eq $selPid) { $newIdx = $i }
            $ram = "{0:N1}" -f ($pr.WorkingSet64 / 1MB)
            $cpu = try { if ($null -ne $pr.CPU) { "{0:N1}" -f $pr.CPU } else { "-" } } catch { "-" }
            $thr = try { $pr.Threads.Count } catch { 0 }
            $pth = try { if ($pr.Path) { $pr.Path } else { "[Rendszer / Védett]" } } catch { "[Rendszer / Védett]" }
            if ($pth.Length -gt 38) { $pth = "..." + $pth.Substring($pth.Length - 35) }
            $pName = if ($pr.ProcessName.Length -gt 29) { $pr.ProcessName.Substring(0, 26) + "..." } else { $pr.ProcessName }
            $null = $lbProc.Items.Add((" {0,-7} {1,-30} {2,10} {3,11} {4,8}  {5}" -f $pr.Id, $pName, $ram, $cpu, $thr, $pth))
        }
        $lbProc.EndUpdate(); if ($lbProc.Items.Count -gt 0) { if ($svSel -ge 0 -and $svSel -lt $lbProc.Items.Count) { $lbProc.SelectedIndex = $svSel }; if ($svTop -ge 0 -and $svTop -lt $lbProc.Items.Count) { $lbProc.TopIndex = $svTop } }
        if ($lbProc.Items.Count -gt 0) { $lbProc.SelectedIndex = $newIdx; if ($svTop -ge 0 -and $svTop -lt $lbProc.Items.Count) { $lbProc.TopIndex = $svTop } }
        $stTxt = if ($pState.Paused) { "SZÜNETELTETVE" } else { "ÉLŐ (2s)" }
        $lblStat.Text = "Folyamatok: $totCount | Össz RAM: $totRamMB MB | Rendezés: $($pState.SortBy) | [$stTxt]"; if ($crtScroll -and -not $crtScroll.IsDisposed) { $crtScroll.Invalidate() }
    }.GetNewClosure()

    $killSelected = {
        if ($lbProc.SelectedIndex -lt 0 -or $lbProc.SelectedIndex -ge $pState.Items.Count) { return }
        $target = $pState.Items[$lbProc.SelectedIndex]
        if ($target.Id -eq $PID) { return }
        if (Show-CrtConfirmDialog -TitleText "[FOLYAMAT LEÁLLÍTÁSA — PID $($target.Id)]" -BodyText "Biztosan leállítod ezt a folyamatot?`r`nNév: $($target.ProcessName) (PID: $($target.Id))") {
            try {
                Stop-Process -Id $target.Id -Force -ErrorAction Stop
                if ($OwnerSession) {
                    $tsK = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
                    Write-SessionLog -Session $OwnerSession -Text " [$tsK] FOLYAMAT LEÁLLÍTVA: $($target.ProcessName) (PID: $($target.Id))" -HexColor "#D98A00"
                }
            } catch {
                if ($OwnerSession) {
                    Write-SessionLog -Session $OwnerSession -Text " [HIBA] Nem sikerült leállítani: $($target.ProcessName) ($($_.Exception.Message))" -HexColor "#F85149"
                }
            }
            & $applyProcLayout; & $refreshProcs; if ($syncProc) { & $syncProc }
        }
    }.GetNewClosure()
    $fnBtns = @(
        @{ Act = "RAM"; Txt = "F1 RAM szerint" }, @{ Act = "CPU"; Txt = "F2 CPU szerint" },
        @{ Act = "Name"; Txt = "F3 Név szerint" }, @{ Act = "Pause"; Txt = "Space Szünet" },
        @{ Act = "Kill"; Txt = "F8 Leállítás" }, @{ Act = "Exit"; Txt = "Esc Kilépés" }
    )
    $bx = 18
    foreach ($fb in $fnBtns) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $fb.Txt; $b.TabStop = $false
        $b.Location = New-Object System.Drawing.Point($bx, 618); $b.Size = New-Object System.Drawing.Size(148, 26)
        $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
        $act = $fb.Act
        $b.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
        $b.Add_MouseLeave({ $this.ForeColor = if ($pState.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $b.Add_Click({
            switch ($act) {
                "RAM"   { $pState.SortBy = "RAM"; & $refreshProcs }
                "CPU"   { $pState.SortBy = "CPU"; & $refreshProcs }
                "Name"  { $pState.SortBy = "Name"; & $refreshProcs }
                "Pause" { $pState.Paused = -not $pState.Paused; & $refreshProcs }
                "Kill"  { & $killSelected }
                "Exit"  { $pForm.Close() }
            }
        }.GetNewClosure())
        $pForm.Controls.Add($b); $null = $pBtns.Add($b)
        $bx += 155
    }

    $tbFilter.Add_TextChanged({ & $refreshProcs }.GetNewClosure())
    $tbFilter.Add_KeyDown({ param($s, $e) if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($pSizeState.Idx -lt 2) { $pSizeState.Idx++; & $applyProcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($pSizeState.Idx -gt 0) { $pSizeState.Idx--; & $applyProcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return }; if ($e.KeyCode -in @("Down","Up","Enter")) { $lbProc.Focus() | Out-Null; $e.Handled = $true } elseif ($e.KeyCode -eq "Escape") { $pForm.Close(); $e.Handled = $true } }.GetNewClosure())

    $lbProc.Add_KeyDown({
        param($s, $e)
        if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($pSizeState.Idx -lt 2) { $pSizeState.Idx++; & $applyProcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return } elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($pSizeState.Idx -gt 0) { $pSizeState.Idx--; & $applyProcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true; return }; if ($e.KeyCode -eq "F1") { $pState.SortBy = "RAM"; & $refreshProcs; $e.Handled = $true }
        elseif ($e.KeyCode -eq "F2") { $pState.SortBy = "CPU"; & $refreshProcs; $e.Handled = $true }
        elseif ($e.KeyCode -eq "F3") { $pState.SortBy = "Name"; & $refreshProcs; $e.Handled = $true }
        elseif ($e.KeyCode -eq "Space") { $pState.Paused = -not $pState.Paused; & $refreshProcs; $e.Handled = $true; $e.SuppressKeyPress = $true }
        elseif ($e.KeyCode -in @("F8","Delete")) { & $killSelected; $e.Handled = $true }
        elseif ($e.KeyCode -eq "Oem2" -or $e.KeyCode -eq "Divide") { $tbFilter.Focus() | Out-Null; $e.Handled = $true; $e.SuppressKeyPress = $true }
        elseif ($e.KeyCode -eq "Escape") { $pForm.Close(); $e.Handled = $true }
    }.GetNewClosure())

    $pTimer = New-Object System.Windows.Forms.Timer; $pTimer.Interval = 2000
    $pTimer.Add_Tick({ if (-not $pState.Paused -and -not $pState.Dimmed -and $pForm.Visible) { & $refreshProcs } }.GetNewClosure())

    $pForm.Tag = $pState
    $pForm.Add_Deactivate({
        $pState.Dimmed = $true; $lblEsc.ForeColor = $gray; $lblZoomOut.ForeColor = $gray; $lblZoomIn.ForeColor = $gray; $lblZoomOut.ForeColor = $gray; $lblZoomIn.ForeColor = $gray; $lblHead.ForeColor = $gray; $lblFilter.ForeColor = $gray
        $tbFilter.ForeColor = $gray; $lblCols.BackColor = $gray; $lbProc.ForeColor = $gray
        foreach ($ctrl in $pForm.Controls) { if ($ctrl -is [System.Windows.Forms.Button]) { $ctrl.ForeColor = $gray; $ctrl.FlatAppearance.BorderColor = $gray } }
        $lbProc.Invalidate(); if ($crtScroll -and -not $crtScroll.IsDisposed) { $crtScroll.Invalidate() }; $pForm.Invalidate()
    }.GetNewClosure())
    $pForm.Add_Activated({
        $pState.Dimmed = $false; $lblEsc.ForeColor = $amber; $lblZoomOut.ForeColor = $amber; $lblZoomIn.ForeColor = $amber; $lblZoomOut.ForeColor = $amber; $lblZoomIn.ForeColor = $amber; $lblHead.ForeColor = $amber; $lblFilter.ForeColor = $amber
        $tbFilter.ForeColor = $amber; $lblCols.BackColor = $amber; $lbProc.ForeColor = $amber
        foreach ($ctrl in $pForm.Controls) { if ($ctrl -is [System.Windows.Forms.Button]) { $ctrl.ForeColor = $amber; $ctrl.FlatAppearance.BorderColor = $amber } }
        $lbProc.Invalidate(); if ($crtScroll -and -not $crtScroll.IsDisposed) { $crtScroll.Invalidate() }; $pForm.Invalidate()
    }.GetNewClosure())

    $syncProc = Enable-CrtChrome -TargetForm $pForm -ScrollCtrl $lbProc -OnZoomOut { if ($pState.SizeIdx -gt 0) { $pState.SizeIdx--; & $applyProcLayout } }.GetNewClosure() -OnZoomIn { if ($pState.SizeIdx -lt 3) { $pState.SizeIdx++; & $applyProcLayout } }.GetNewClosure() -GetDimmed { $pState.Dimmed }

    & $applyProcLayout; & $refreshProcs; if ($syncProc) { & $syncProc }
    $pForm.Add_Shown({ $lbProc.Focus() | Out-Null }.GetNewClosure())
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }
    if (-not $script:OpenEditors.Contains($pForm)) { $script:OpenEditors.Add($pForm) }
    $pForm.Add_FormClosed({
        try {
            $pTimer.Stop(); $pTimer.Dispose()
            if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession -and $OwnerSession.CalcForm -eq $this) { $OwnerSession.CalcForm = $null }
            if ($OwnerSession) {
                $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
                Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"
                Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR PROCESS CRT LEÁLLT" -HexColor "#D98A00"
                Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"
                Write-SessionPrompt -Session $OwnerSession
            }
        } catch {}
    }.GetNewClosure())

    $pTimer.Start()
    $pForm.Show($form)
}
function Show-CrtCommander {
    param([string]$StartDir = $ScriptDir, $OwnerSession = $null)
    $amber  = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $gray   = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    if (-not (Test-Path $StartDir)) { $StartDir = $ScriptDir }

    $ncForm = New-Object System.Windows.Forms.Form
    $ncForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $ncForm.Size = New-Object System.Drawing.Size(1180, 720)
    $ncForm.StartPosition = "CenterScreen"
    $ncForm.BackColor = $bgDark
    $ncForm.KeyPreview = $true
    $ncForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($ncForm, $true, $null)
    $ncForm.Add_HandleCreated({  })

    $lblEsc = New-Object System.Windows.Forms.Label
    $lblEsc.Text = if ($global:CrtLang -eq "EN") { "[Esc - EXIT]" } else { "[Esc - KILÉPÉS]" }; $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18)
    $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $lblEsc.Add_Click({ $ncForm.Close() }.GetNewClosure())
    $ncForm.Controls.Add($lblEsc)

    $lblNcHead = New-Object System.Windows.Forms.Label
    $lblNcHead.Text = "[MONITOR COMMANDER CRT]  Kétpaneles Fájlkezelő  (Tab = Panel | Ctrl+B = +Könyvjelző | F3..F8)"
    $lblNcHead.Location = New-Object System.Drawing.Point(18, 22); $lblNcHead.Size = New-Object System.Drawing.Size(1140, 22)
    $lblNcHead.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $lblNcHead.BackColor = $bgDark; $lblNcHead.ForeColor = $amber; $lblNcHead.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    $dragNc = { param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { try { if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; [Win32Drag]::ReleaseCapture() | Out-Null; [Win32Drag]::SendMessage($ncForm.Handle, 0xA1, 0x2, 0) | Out-Null } catch {} } }.GetNewClosure()
    Enable-CrtWindowDrag -TargetForm $ncForm -Handles @($lblNcHead, $ncForm)
    $ncForm.Controls.Add($lblNcHead)

    $state = @{ LeftDir = $StartDir; RightDir = "C:\"; ActiveSide = "Left"; LeftSel = New-Object System.Collections.Generic.HashSet[string]; RightSel = New-Object System.Collections.Generic.HashSet[string] }; $ncForm.Add_KeyDown({ param($s, $e); if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "B") { $e.Handled = $true; $e.SuppressKeyPress = $true; $curMcDir = if ($state.ActiveSide -eq "Left") { $state.LeftDir } else { $state.RightDir }; $defN = Split-Path $curMcDir -Leaf; if (-not $defN) { $defN = $curMcDir }; $nn = Show-CrtPromptInput -TitleText "[COMMANDER -> BOOKMARKS CRT]" -PromptText "Aktív panel mappa: $curMcDir`r`nAdd meg a könyvjelző nevét:" -DefaultValue $defN; if ($null -ne $nn) { Add-CrtBookmark -Name $nn -Path $curMcDir; $lblNcHead.Text = "[MONITOR COMMANDER CRT]  [OK] Könyvjelző mentve: $curMcDir" } } }.GetNewClosure())

    $mkPanel = {
        param([int]$X, [int]$W)
        $pWrap = New-Object System.Windows.Forms.Panel; $pWrap.Location = New-Object System.Drawing.Point($X, 54); $pWrap.Size = New-Object System.Drawing.Size($W, 608); $pWrap.BackColor = $bgDark
        $lblPath = New-Object System.Windows.Forms.Label; $lblPath.Dock = "Top"; $lblPath.Height = 26; $lblPath.TextAlign = "MiddleLeft"; $lblPath.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblPath.BackColor = $bgDark; $lblPath.ForeColor = $amber
        $lbClip = New-Object System.Windows.Forms.Panel; $lbClip.Dock = "Fill"; $lbClip.BackColor = $bgDark; $lbClip.BorderStyle = "FixedSingle"; $lb = New-Object System.Windows.Forms.ListBox; $lb.Location = New-Object System.Drawing.Point(-1, -1); $lb.Size = New-Object System.Drawing.Size(($pw + 24), 520); $lb.BackColor = $bgDark; $lb.ForeColor = $amber; $lb.BorderStyle = "None"; $lb.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Regular); $lb.IntegralHeight = $false; $lb.DrawMode = [System.Windows.Forms.DrawMode]::OwnerDrawFixed; $lb.ItemHeight = 22; $lbClip.Controls.Add($lb)
        $lblInfo = New-Object System.Windows.Forms.Label; $lblInfo.Dock = "Bottom"; $lblInfo.Height = 24; $lblInfo.TextAlign = "MiddleLeft"; $lblInfo.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Regular); $lblInfo.BackColor = $bgDark; $lblInfo.ForeColor = $gray
        $pWrap.Controls.Add($lbClip); $pWrap.Controls.Add($lblPath); $pWrap.Controls.Add($lblInfo)
        $ncForm.Controls.Add($pWrap)
        return @{ Wrap = $pWrap; PathLbl = $lblPath; List = $lb; InfoLbl = $lblInfo; Items = @() }
    }
    $leftP = & $mkPanel 16 570
    $rightP = & $mkPanel 594 570
    $ncSizes = @(@(980, 580), @(1180, 720), @(1420, 840))
    $ncState = @{ SizeIdx = 1 }
    $ncBtns = New-Object System.Collections.Generic.List[object]

    $lblNcOut = New-Object System.Windows.Forms.Label
    $lblNcOut.Text = "[ - ]"; $lblNcOut.Size = New-Object System.Drawing.Size(44, 18)
    $lblNcOut.TextAlign = "MiddleCenter"; $lblNcOut.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblNcOut.BackColor = $bgDark; $lblNcOut.ForeColor = $amber; $lblNcOut.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblNcOut.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblNcOut.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($ncForm.Tag -and $ncForm.Tag.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    

    $lblNcIn = New-Object System.Windows.Forms.Label
    $lblNcIn.Text = "[ + ]"; $lblNcIn.Size = New-Object System.Drawing.Size(44, 18)
    $lblNcIn.TextAlign = "MiddleCenter"; $lblNcIn.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblNcIn.BackColor = $bgDark; $lblNcIn.ForeColor = $amber; $lblNcIn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblNcIn.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblNcIn.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = if ($ncForm.Tag -and $ncForm.Tag.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
    

    $applyNcLayout = {
        $nw = $ncSizes[$ncState.SizeIdx][0]; $nh = $ncSizes[$ncState.SizeIdx][1]
        $ncForm.Size = New-Object System.Drawing.Size($nw, $nh)
        $lblNcIn.Location = New-Object System.Drawing.Point(($nw - 62), 2)
        $lblNcOut.Location = New-Object System.Drawing.Point(($nw - 110), 2)
        $lblNcHead.Size = New-Object System.Drawing.Size(($nw - 36), 22)
        $paneW = [Math]::Floor(($nw - 40) / 2); $paneH = $nh - 112
        $leftP.Wrap.Location = New-Object System.Drawing.Point(16, 54); $leftP.Wrap.Size = New-Object System.Drawing.Size($paneW, $paneH)
        $rightP.Wrap.Location = New-Object System.Drawing.Point((24 + $paneW), 54); $rightP.Wrap.Size = New-Object System.Drawing.Size($paneW, $paneH); $leftP.List.Size = New-Object System.Drawing.Size(($paneW + 24), ($paneH - 48)); $rightP.List.Size = New-Object System.Drawing.Size(($paneW + 24), ($paneH - 48)); $leftP.PathLbl.Size = New-Object System.Drawing.Size(($paneW - 2), 24); $rightP.PathLbl.Size = New-Object System.Drawing.Size(($paneW - 2), 24); $leftP.InfoLbl.Location = New-Object System.Drawing.Point(0, ($paneH - 24)); $leftP.InfoLbl.Size = New-Object System.Drawing.Size(($paneW - 2), 22); $rightP.InfoLbl.Location = New-Object System.Drawing.Point(0, ($paneH - 24)); $rightP.InfoLbl.Size = New-Object System.Drawing.Size(($paneW - 2), 22)
        $btnW = [Math]::Floor(($nw - 32 - (6 * 6)) / 7)
        $bx2 = 16
        foreach ($btnObj in $ncBtns) {
            $btnObj.Location = New-Object System.Drawing.Point($bx2, ($nh - 50))
            $btnObj.Size = New-Object System.Drawing.Size($btnW, 26)
            $bx2 += ($btnW + 6)
        }
        $leftP.List.Invalidate(); $rightP.List.Invalidate(); $ncForm.Invalidate()
    }.GetNewClosure()

    $lblNcOut.Add_Click({ if ($ncState.SizeIdx -gt 0) { $ncState.SizeIdx--; & $applyNcLayout } }.GetNewClosure())
    $lblNcIn.Add_Click({ if ($ncState.SizeIdx -lt 2) { $ncState.SizeIdx++; & $applyNcLayout } }.GetNewClosure())
    $refreshLabels = {
        param([string]$Side)
        $pane = if ($Side -eq "Left") { $leftP } else { $rightP }
        $selSet = if ($Side -eq "Left") { $state.LeftSel } else { $state.RightSel }
        $pane.List.BeginUpdate()
        for ($idx = 0; $idx -lt $pane.Items.Count; $idx++) {
            $it = $pane.Items[$idx]
            $mark = if ($selSet.Contains($it.FullPath)) { "*" } else { " " }
            $dName = if ($it.Name.Length -gt 31) { $it.Name.Substring(0, 28) + "..." } else { $it.Name }
            $pane.List.Items[$idx] = "{0}{1,-32} {2,9}  {3}" -f $mark, $dName, $it.SizeStr, $it.DateStr
        }
        $pane.List.EndUpdate()
        $pane.InfoLbl.Text = " Elemek: $($pane.Items.Count) | Kijelölve: $($selSet.Count)"
    }.GetNewClosure()

    $loadPane = {
        param([string]$Side)
        $pane = if ($Side -eq "Left") { $leftP } else { $rightP }
        $dir  = if ($Side -eq "Left") { $state.LeftDir } else { $state.RightDir }
        $selSet = if ($Side -eq "Left") { $state.LeftSel } else { $state.RightSel }
        $selSet.Clear()
        $pane.PathLbl.Text = " $dir"
        $isAct = ($state.ActiveSide -eq $Side)
        $pane.PathLbl.BackColor = if ($isAct) { $amber } else { $bgDark }
        $pane.PathLbl.ForeColor = if ($isAct) { $bgDark } else { $amber }

        $entries = New-Object System.Collections.Generic.List[object]
        $parent = Split-Path $dir -Parent
        if ($parent) { $entries.Add([PSCustomObject]@{ Name = "[..]"; FullPath = $parent; IsDir = $true; SizeStr = "<FEL>"; DateStr = "" }) }
        try {
            $dirs = Get-ChildItem -LiteralPath $dir -Directory -Force -ErrorAction SilentlyContinue | Sort-Object Name
            foreach ($d in $dirs) { $entries.Add([PSCustomObject]@{ Name = "[$($d.Name)]"; FullPath = $d.FullName; IsDir = $true; SizeStr = "<DIR>"; DateStr = $d.LastWriteTime.ToString("yyyy-MM-dd HH:mm") }) }
            $files = Get-ChildItem -LiteralPath $dir -File -Force -ErrorAction SilentlyContinue | Sort-Object Name
            foreach ($f in $files) {
                $sz = if ($f.Length -ge 1MB) { "{0:N1} MB" -f ($f.Length / 1MB) } elseif ($f.Length -ge 1KB) { "{0:N0} KB" -f ($f.Length / 1KB) } else { "$($f.Length) B" }
                $entries.Add([PSCustomObject]@{ Name = $f.Name; FullPath = $f.FullName; IsDir = $false; SizeStr = $sz; DateStr = $f.LastWriteTime.ToString("yyyy-MM-dd HH:mm") })
            }
        } catch {}
        $pane.Items = $entries.ToArray()
        $pane.List.BeginUpdate(); $pane.List.Items.Clear()
        foreach ($it in $pane.Items) {
            $cw = [Math]::Max(56, [int][Math]::Floor(($pane.List.ClientSize.Width - 10) / 8.0)); $nameW = [Math]::Max(24, $cw - 31); $dName = if ($it.Name.Length -gt ($nameW - 1)) { $it.Name.Substring(0, ($nameW - 4)) + "..." } else { $it.Name }; $fmt = " {0,-" + $nameW + "} {1,12}  {2}"; $null = $pane.List.Items.Add(($fmt -f $dName, $it.SizeStr, $it.DateStr))
        }
        $pane.List.EndUpdate()
        if ($pane.List.Items.Count -gt 0) { $pane.List.SelectedIndex = 0 }
        $pane.InfoLbl.Text = " Elemek: $($pane.Items.Count) | Kijelölve: 0"
    }.GetNewClosure()

    $leftP.List.Tag = "Left"; $rightP.List.Tag = "Right"
    foreach ($lst in @($leftP.List, $rightP.List)) {
        $lst.Add_DrawItem({
            param($s, $e)
            try {
                if (-not $s -or $s.IsDisposed -or -not $state -or $e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }
                $sd = [string]$s.Tag; $txt = [string]$s.Items[$e.Index]
                $isActSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -eq [System.Windows.Forms.DrawItemState]::Selected) -and ($state.ActiveSide -eq $sd)
                $isMarked = $txt.StartsWith("*")
                $curCol = if ($ncForm.Tag -and $ncForm.Tag.Dimmed) { $gray } else { $amber }
                $bg = if ($isActSel) { $curCol } else { $bgDark }
                $fg = if ($isActSel) { $bgDark } elseif ($isMarked) { [System.Drawing.Color]::White } else { $curCol }
                $b = New-Object System.Drawing.SolidBrush($bg); $e.Graphics.FillRectangle($b, $e.Bounds); $b.Dispose()
                $fb = New-Object System.Drawing.SolidBrush($fg); $e.Graphics.DrawString($txt, $s.Font, $fb, ($e.Bounds.X + 2), ($e.Bounds.Y + 3)); $fb.Dispose()
            } catch {}
        }.GetNewClosure())
    }
    $leftP.List.Add_Enter({ $state.ActiveSide = "Left"; $cNow = if ($ncForm.Tag -and $ncForm.Tag.Dimmed) { $gray } else { $amber }; $leftP.PathLbl.BackColor = $cNow; $leftP.PathLbl.ForeColor = $bgDark; $rightP.PathLbl.BackColor = $bgDark; $rightP.PathLbl.ForeColor = $cNow; $leftP.List.Invalidate(); $rightP.List.Invalidate() }.GetNewClosure())
    $rightP.List.Add_Enter({ $state.ActiveSide = "Right"; $cNow = if ($ncForm.Tag -and $ncForm.Tag.Dimmed) { $gray } else { $amber }; $rightP.PathLbl.BackColor = $cNow; $rightP.PathLbl.ForeColor = $bgDark; $leftP.PathLbl.BackColor = $bgDark; $leftP.PathLbl.ForeColor = $cNow; $leftP.List.Invalidate(); $rightP.List.Invalidate() }.GetNewClosure())
    $promptInput = {
        param([string]$Title, [string]$DefaultVal = "")
        $inDlg = New-Object System.Windows.Forms.Form; $inDlg.FormBorderStyle = "None"; $inDlg.Size = New-Object System.Drawing.Size(520, 165); $inDlg.StartPosition = "CenterScreen"; $inDlg.TopMost = $true; $inDlg.BackColor = $bgDark; $inDlg.KeyPreview = $true
        $lT = New-Object System.Windows.Forms.Label; $lT.Text = "  $Title"; $lT.Location = New-Object System.Drawing.Point(14, 18); $lT.Size = New-Object System.Drawing.Size(492, 24); $lT.BackColor = $amber; $lT.ForeColor = $bgDark; $lT.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $inDlg.Controls.Add($lT)
        $tb = New-Object System.Windows.Forms.TextBox; $tb.Text = $DefaultVal; $tb.Location = New-Object System.Drawing.Point(18, 60); $tb.Size = New-Object System.Drawing.Size(484, 26); $tb.BackColor = $bgDark; $tb.ForeColor = $amber; $tb.BorderStyle = "FixedSingle"; $tb.Font = New-Object System.Drawing.Font("Consolas", 10); $inDlg.Controls.Add($tb)
        $bOk = New-Object System.Windows.Forms.Button; $bOk.Text = "--[ OK ]--"; $bOk.Location = New-Object System.Drawing.Point(130, 108); $bOk.Size = New-Object System.Drawing.Size(120, 30); $bOk.FlatStyle = "Flat"; $bOk.FlatAppearance.BorderColor = $amber; $bOk.BackColor = $bgDark; $bOk.ForeColor = $amber; $bOk.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $bOk.Add_Click({ $inDlg.Tag = $tb.Text; $inDlg.Close() }); $inDlg.Controls.Add($bOk)
        $bCa = New-Object System.Windows.Forms.Button; $bCa.Text = (T "BtnCancel"); $bCa.Location = New-Object System.Drawing.Point(270, 108); $bCa.Size = New-Object System.Drawing.Size(120, 30); $bCa.FlatStyle = "Flat"; $bCa.FlatAppearance.BorderColor = $gray; $bCa.BackColor = $bgDark; $bCa.ForeColor = $gray; $bCa.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $bCa.Add_Click({ $inDlg.Tag = $null; $inDlg.Close() }); $inDlg.Controls.Add($bCa)
        $inDlg.Add_Paint({ param($s, $e) $pO = New-Object System.Drawing.Pen($amber, 4); $pI = New-Object System.Drawing.Pen($amber, 1); $e.Graphics.DrawRectangle($pO, 2, 2, ($s.Width - 4), ($s.Height - 4)); $e.Graphics.DrawRectangle($pI, 7, 7, ($s.Width - 15), ($s.Height - 15)); $pO.Dispose(); $pI.Dispose() })
        $tb.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq "Enter") { $inDlg.Tag = $tb.Text; $inDlg.Close() } elseif ($e.KeyCode -eq "Escape") { $inDlg.Tag = $null; $inDlg.Close() } })
        $null = $inDlg.ShowDialog(); return $inDlg.Tag
    }.GetNewClosure()

    $execNcOp = {
        param([string]$Op)
        $actPane = if ($state.ActiveSide -eq "Left") { $leftP } else { $rightP }
        $actDir  = if ($state.ActiveSide -eq "Left") { $state.LeftDir } else { $state.RightDir }
        $dstDir  = if ($state.ActiveSide -eq "Left") { $state.RightDir } else { $state.LeftDir }
        $selSet  = if ($state.ActiveSide -eq "Left") { $state.LeftSel } else { $state.RightSel }
        $curItem = if ($actPane.List.SelectedIndex -ge 0 -and $actPane.List.SelectedIndex -lt $actPane.Items.Count) { $actPane.Items[$actPane.List.SelectedIndex] } else { $null }
        $targets = if ($selSet.Count -gt 0) { @($selSet) } elseif ($curItem -and $curItem.Name -ne "[..]") { @($curItem.FullPath) } else { @() }

        switch ($Op) {
            "Open" {
                if (-not $curItem) { return }
                if ($curItem.IsDir) {
                    if ($state.ActiveSide -eq "Left") { $state.LeftDir = $curItem.FullPath } else { $state.RightDir = $curItem.FullPath }
                    & $loadPane $state.ActiveSide
                } else { Show-CrtFileEditor -FilePath $curItem.FullPath -ReadOnly $true -CallerForm $ncForm }
            }
            "F3" { if ($curItem -and -not $curItem.IsDir) { Show-CrtFileEditor -FilePath $curItem.FullPath -ReadOnly $true -CallerForm $ncForm } }
            "F4" { if ($curItem -and -not $curItem.IsDir) { Show-CrtFileEditor -FilePath $curItem.FullPath -ReadOnly $false -CallerForm $ncForm } }
            "F5" {
                if ($targets.Count -eq 0) { return }
                if (Show-CrtConfirmDialog -TitleText "[F5 MÁSOLÁS — $($targets.Count) ELEM]" -BodyText "Másolod a kijelölt elem(ek)et ide:`r`n$dstDir") {
                    foreach ($t in $targets) { try { Copy-Item -LiteralPath $t -Destination $dstDir -Recurse -Force } catch {} }
                        foreach ($pnlList in @($leftP.List, $rightP.List)) {
        $pnlList.Add_KeyDown({
            param($s, $e)
            if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($ncState.SizeIdx -lt 2) { $ncState.SizeIdx++; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
            elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($ncState.SizeIdx -gt 0) { $ncState.SizeIdx--; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
        }.GetNewClosure())
    }
    & $applyNcLayout; & $loadPane "Left"; & $loadPane "Right"
                }
            }
            "F6" {
                if ($targets.Count -eq 0) { return }
                if ($targets.Count -eq 1) {
                    $newName = & $promptInput "[F6 ÁTNEVEZÉS / ÁTHELYEZÉS]" (Split-Path $targets -Leaf)
                    if (-not [string]::IsNullOrWhiteSpace($newName)) {
                        $dest = if ([System.IO.Path]::IsPathRooted($newName)) { $newName } else { Join-Path $actDir $newName }
                        try { Move-Item -LiteralPath $targets -Destination $dest -Force } catch {}
                            foreach ($pnlList in @($leftP.List, $rightP.List)) {
        $pnlList.Add_KeyDown({
            param($s, $e)
            if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($ncState.SizeIdx -lt 2) { $ncState.SizeIdx++; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
            elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($ncState.SizeIdx -gt 0) { $ncState.SizeIdx--; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
        }.GetNewClosure())
    }
    & $applyNcLayout; & $loadPane "Left"; & $loadPane "Right"
                    }
                } elseif (Show-CrtConfirmDialog -TitleText "[F6 ÁTHELYEZÉS — $($targets.Count) ELEM]" -BodyText "Áthelyezed a kijelölt elemeket ide:`r`n$dstDir") {
                    foreach ($t in $targets) { try { Move-Item -LiteralPath $t -Destination $dstDir -Force } catch {} }
                        foreach ($pnlList in @($leftP.List, $rightP.List)) {
        $pnlList.Add_KeyDown({
            param($s, $e)
            if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($ncState.SizeIdx -lt 2) { $ncState.SizeIdx++; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
            elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($ncState.SizeIdx -gt 0) { $ncState.SizeIdx--; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
        }.GetNewClosure())
    }
    & $applyNcLayout; & $loadPane "Left"; & $loadPane "Right"
                }
            }
            "F7" {
                $folderName = & $promptInput "[F7 ÚJ MAPPA LÉTREHOZÁSA]" ""
                if (-not [string]::IsNullOrWhiteSpace($folderName)) {
                    try { New-Item -ItemType Directory -Path (Join-Path $actDir $folderName) -Force | Out-Null } catch {}
                    & $loadPane $state.ActiveSide
                }
            }
            "F8" {
                if ($targets.Count -eq 0) { return }
                if (Show-CrtConfirmDialog -TitleText "[F8 TÖRLÉS — $($targets.Count) ELEM]" -BodyText "FIGYELEM! Véglegesen törlöd a kijelölt $($targets.Count) elemet?`r`nElső elem: $(Split-Path $targets -Leaf)") {
                    foreach ($t in $targets) { try { Remove-Item -LiteralPath $t -Recurse -Force } catch {} }
                        foreach ($pnlList in @($leftP.List, $rightP.List)) {
        $pnlList.Add_KeyDown({
            param($s, $e)
            if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($ncState.SizeIdx -lt 2) { $ncState.SizeIdx++; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
            elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($ncState.SizeIdx -gt 0) { $ncState.SizeIdx--; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
        }.GetNewClosure())
    }
    & $applyNcLayout; & $loadPane "Left"; & $loadPane "Right"
                }
            }
            "Exit" { $ncForm.Close() }
        }
    }.GetNewClosure()
    $fnDefs = @(
        @{ Key = "F3"; Txt = "F3 Megnéz" }, @{ Key = "F4"; Txt = "F4 Szerkeszt" }, @{ Key = "F5"; Txt = "F5 Másolás" },
        @{ Key = "F6"; Txt = "F6 Áthelyezés" }, @{ Key = "F7"; Txt = "F7 Új mappa" }, @{ Key = "F8"; Txt = "F8 Törlés" }, @{ Key = "Exit"; Txt = "Esc Kilépés" }
    )
    $bx = 16
    foreach ($fn in $fnDefs) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $fn.Txt; $b.TabStop = $false; $b.Location = New-Object System.Drawing.Point($bx, 670); $b.Size = New-Object System.Drawing.Size(158, 26)
        $b.FlatStyle = "Flat"; $b.FlatAppearance.BorderSize = 1; $b.FlatAppearance.BorderColor = $amber; $b.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $b.FlatAppearance.MouseDownBackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $b.Add_MouseDown({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#FFBF00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#000000") }); $b.Add_MouseUp({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
        $b.BackColor = $bgDark; $b.ForeColor = $amber; $b.Font = New-Object System.Drawing.Font("Consolas", 8.0, [System.Drawing.FontStyle]::Bold)
        $opCode = $fn.Key
        $b.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
        $b.Add_MouseLeave({ $this.ForeColor = if ($ncForm.Tag -and $ncForm.Tag.Dimmed) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") } }.GetNewClosure())
        $b.Add_Click({ & $execNcOp $opCode }.GetNewClosure())
        $ncForm.Controls.Add($b); $null = $ncBtns.Add($b)
        $bx += 165
    }

    foreach ($pItem in @(@{ P = $leftP; S = "Left" }, @{ P = $rightP; S = "Right" })) {
        $pn = $pItem.P; $sd = $pItem.S
        $pn.List.Add_PreviewKeyDown({ param($s, $e) if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Tab) { $e.IsInputKey = $true } })
        $pn.List.Add_DoubleClick({ & $execNcOp "Open" }.GetNewClosure())
        $pn.List.Add_KeyDown({
            param($s, $e)
            $selSet = if ($sd -eq "Left") { $state.LeftSel } else { $state.RightSel }
            if ($e.KeyCode -eq "Tab") { if ($sd -eq "Left") { $rightP.List.Focus() | Out-Null } else { $leftP.List.Focus() | Out-Null }; $e.Handled = $true; $e.SuppressKeyPress = $true }
            elseif ($e.KeyCode -eq "Enter") { & $execNcOp "Open"; $e.Handled = $true; $e.SuppressKeyPress = $true }
            elseif ($e.KeyCode -eq "Insert" -or $e.KeyCode -eq "Space") {
                if ($pn.List.SelectedIndex -ge 0) {
                    $it = $pn.Items[$pn.List.SelectedIndex]
                    if ($it.Name -ne "[..]") {
                        if ($selSet.Contains($it.FullPath)) { $null = $selSet.Remove($it.FullPath) } else { $null = $selSet.Add($it.FullPath) }
                        & $refreshLabels $sd
                        if ($pn.List.SelectedIndex -lt ($pn.List.Items.Count - 1)) { $pn.List.SelectedIndex++ }
                    }
                }
                $e.Handled = $true; $e.SuppressKeyPress = $true
            }
            elseif ($e.KeyCode -in @("F3","F4","F5","F6","F7","F8")) { & $execNcOp $e.KeyCode.ToString(); $e.Handled = $true }
            elseif ($e.KeyCode -eq "Delete") { & $execNcOp "F8"; $e.Handled = $true }
            elseif ($e.KeyCode -eq "Escape" -or ($e.Alt -and $e.KeyCode -eq "F4")) { $ncForm.Close(); $e.Handled = $true }
        }.GetNewClosure())
    }

    $ncForm.Tag = @{ Dimmed = $false; OwnerSess = $OwnerSession }
    $setNcTheme = {
        param([bool]$IsDim)
        if ($ncForm.IsDisposed) { return }
        $ncForm.Tag.Dimmed = $IsDim
        $fgMain = if ($IsDim) { $gray } else { $amber }
        $fgSub  = if ($IsDim) { [System.Drawing.ColorTranslator]::FromHtml("#484F58") } else { $gray }
        $lblEsc.ForeColor = $fgMain; $lblNcOut.ForeColor = $fgMain; $lblNcIn.ForeColor = $fgMain; $lblNcHead.ForeColor = $fgMain
        $leftP.List.ForeColor = $fgMain; $rightP.List.ForeColor = $fgMain
        $leftP.InfoLbl.ForeColor = $fgSub; $rightP.InfoLbl.ForeColor = $fgSub
        $leftP.PathLbl.BackColor = if ($state.ActiveSide -eq "Left") { $fgMain } else { $bgDark }; $leftP.PathLbl.ForeColor = if ($state.ActiveSide -eq "Left") { $bgDark } else { $fgMain }
        $rightP.PathLbl.BackColor = if ($state.ActiveSide -eq "Right") { $fgMain } else { $bgDark }; $rightP.PathLbl.ForeColor = if ($state.ActiveSide -eq "Right") { $bgDark } else { $fgMain }
        foreach ($ctrl in $ncForm.Controls) { if ($ctrl -is [System.Windows.Forms.Button]) { $ctrl.ForeColor = $fgMain; $ctrl.FlatAppearance.BorderColor = $fgMain } }
        $leftP.List.Invalidate(); $rightP.List.Invalidate(); $ncForm.Invalidate()
    }.GetNewClosure()
    $ncForm.Add_Deactivate({ & $setNcTheme $true }.GetNewClosure())
    $ncForm.Add_Activated({ & $setNcTheme $false }.GetNewClosure())

    $ncZoomHov = @{ M = $false; P = $false }
    $ncForm.Add_MouseMove({ param($s, $e); $mX = [int]($ncForm.Width / 2); $mH = ($e.Y -le 22 -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)); $pH = ($e.Y -le 22 -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)); if ($mH -ne $ncZoomHov.M -or $pH -ne $ncZoomHov.P) { $ncZoomHov.M = $mH; $ncZoomHov.P = $pH; $ncForm.Invalidate() } }.GetNewClosure())
    $ncForm.Add_MouseDown({ param($s, $e); if ($e.Button -ne "Left") { return }; $mX = [int]($ncForm.Width / 2); if ($e.Y -le 22 -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)) { if ($ncState.SizeIdx -gt 0) { $ncState.SizeIdx--; & $applyNcLayout } } elseif ($e.Y -le 22 -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)) { if ($ncState.SizeIdx -lt ($ncSizes.Count - 1)) { $ncState.SizeIdx++; & $applyNcLayout } } }.GetNewClosure())
    $ncForm.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics; $g.SmoothingMode = "AntiAlias"; $isDim = ($sender.Tag -and $sender.Tag.Dimmed)
        $amb = if ($isDim) { [System.Drawing.ColorTranslator]::FromHtml("#8B949E") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }
        $penO = New-Object System.Drawing.Pen($amb, 4); $penI = New-Object System.Drawing.Pen($amb, 1); $brA = New-Object System.Drawing.SolidBrush($amb)
        $w = $sender.Width; $h = $sender.Height; $mX = [int]($w / 2); $mL = $mX - 42; $mR = $mL + 22; $pL = $mX + 20; $pR = $pL + 22; $t1S = $mL - 8; $t1E = $mR + 8; $t2S = $pL - 8; $t2E = $pR + 8
        $g.DrawLine($penO, 0, 9, 15, 9); $g.DrawLine($penO, 142, 9, $t1S, 9); $g.DrawLine($penO, $t1E, 9, $t2S, 9); $g.DrawLine($penO, $t2E, 9, $w, 9)
        $g.DrawLine($penI, 7, 14, 15, 14); $g.DrawLine($penI, 142, 14, $t1S, 14); $g.DrawLine($penI, $t1E, 14, $t2S, 14); $g.DrawLine($penI, $t2E, 14, ($w - 8), 14)
        $penGl = New-Object System.Drawing.Pen($amb, 2); $penDk = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml("#0D1117"), 2)
        $rMin = New-Object System.Drawing.Rectangle($mL, 3, 22, 16); if ($ncZoomHov.M) { $g.FillRectangle($brA, $rMin); $pM = $penDk } else { $pM = $penGl }; $g.DrawLine($pM, ($mL + 5), 11, ($mR - 5), 11)
        $rPls = New-Object System.Drawing.Rectangle($pL, 3, 22, 16); if ($ncZoomHov.P) { $g.FillRectangle($brA, $rPls); $pP = $penDk } else { $pP = $penGl }; $g.DrawLine($pP, ($pL + 5), 11, ($pR - 5), 11); $g.DrawLine($pP, ($pL + 11), 5, ($pL + 11), 17)
        $penGl.Dispose(); $penDk.Dispose()
        $g.DrawLine($penO, 2, 7, 2, ($h - 10)); $g.DrawLine($penO, ($w - 2), 7, ($w - 2), ($h - 10))
        $g.DrawLine($penI, 7, 14, 7, ($h - 17)); $g.DrawLine($penI, ($w - 8), 14, ($w - 8), ($h - 17))
        $g.DrawLine($penO, 0, ($h - 12), $w, ($h - 12)); $g.DrawLine($penI, 7, ($h - 17), ($w - 8), ($h - 17))
        $g.DrawLine($penI, 15, 48, ($w - 16), 48); $penO.Dispose(); $penI.Dispose(); $brA.Dispose()
    }.GetNewClosure())

        foreach ($pnlList in @($leftP.List, $rightP.List)) {
        $pnlList.Add_KeyDown({
            param($s, $e)
            if ($e.Control -and ($e.KeyCode -in @("Add","Oemplus"))) { if ($ncState.SizeIdx -lt 2) { $ncState.SizeIdx++; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
            elseif ($e.Control -and ($e.KeyCode -in @("Subtract","OemMinus"))) { if ($ncState.SizeIdx -gt 0) { $ncState.SizeIdx--; & $applyNcLayout }; $e.Handled = $true; $e.SuppressKeyPress = $true }
        }.GetNewClosure())
    }
    & $applyNcLayout; & $loadPane "Left"; & $loadPane "Right"
    $ncForm.Add_Shown({ $leftP.List.Focus() | Out-Null }.GetNewClosure())
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }
    if (-not $script:OpenEditors.Contains($ncForm)) { $script:OpenEditors.Add($ncForm) }
    $ncForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession -and $OwnerSession.CalcForm -eq $this) { $OwnerSession.CalcForm = $null }; if ($OwnerSession) { $tsStop = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $OwnerSession -Text " [$tsStop] MONITOR COMMANDER CRT LEÁLLT" -HexColor "#D98A00"; Write-SessionLog -Session $OwnerSession -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $OwnerSession } } catch {} }.GetNewClosure())
    $ncForm.Show($form)
}
function Show-CrtPromptInput {
    param([string]$TitleText, [string]$PromptText, [string]$DefaultValue = "")
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $gray = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $pDlg = New-Object System.Windows.Forms.Form; $pDlg.FormBorderStyle = "None"; $pDlg.Size = New-Object System.Drawing.Size(580, 224); $pDlg.StartPosition = "Manual"; $pDlg.TopMost = $true; $pDlg.BackColor = $bgDark; $pDlg.KeyPreview = $true; $pDlg.Tag = $null
    $pDlg.Add_Load({ $refW = if ($form -and -not $form.IsDisposed) { $form.Bounds } else { [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).WorkingArea }; $this.Location = New-Object System.Drawing.Point(($refW.X + [int](($refW.Width - $this.Width) / 2)), ($refW.Y + [int](($refW.Height - $this.Height) / 2))) })
    $pDlg.Add_HandleCreated({  })
    $lblEsc = New-Object System.Windows.Forms.Label; $lblEsc.Text = (T "EscCancel"); $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18); $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = "Hand"; $lblEsc.Add_Click({ $pDlg.Close() }); $pDlg.Controls.Add($lblEsc)
    $lblH = New-Object System.Windows.Forms.Label; $lblH.Text = "  $TitleText"; $lblH.Location = New-Object System.Drawing.Point(16, 25); $lblH.Size = New-Object System.Drawing.Size(548, 26); $lblH.TextAlign = "MiddleLeft"; $lblH.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold); $lblH.BackColor = $amber; $lblH.ForeColor = $bgDark; $pDlg.Controls.Add($lblH)
    $lblP = New-Object System.Windows.Forms.Label; $lblP.Text = $PromptText; $lblP.Location = New-Object System.Drawing.Point(18, 60); $lblP.Size = New-Object System.Drawing.Size(544, 46); $lblP.Font = New-Object System.Drawing.Font("Consolas", 9.5); $lblP.ForeColor = $amber; $lblP.BackColor = $bgDark; $pDlg.Controls.Add($lblP)
    $tbIn = New-Object System.Windows.Forms.TextBox; $tbIn.Text = $DefaultValue; $tbIn.Location = New-Object System.Drawing.Point(18, 114); $tbIn.Size = New-Object System.Drawing.Size(544, 26); $tbIn.BackColor = $bgDark; $tbIn.ForeColor = $amber; $tbIn.BorderStyle = "FixedSingle"; $tbIn.Font = New-Object System.Drawing.Font("Consolas", 10.5, [System.Drawing.FontStyle]::Bold); $pDlg.Controls.Add($tbIn)
    $btnOk = New-Object System.Windows.Forms.Button; $btnOk.Text = (T "BtnSave"); $btnOk.Location = New-Object System.Drawing.Point(130, 158); $btnOk.Size = New-Object System.Drawing.Size(150, 32); $btnOk.FlatStyle = "Flat"; $btnOk.FlatAppearance.BorderSize = 1; $btnOk.FlatAppearance.BorderColor = $amber; $btnOk.FlatAppearance.MouseOverBackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $btnOk.BackColor = $bgDark; $btnOk.ForeColor = $amber; $btnOk.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $btnOk.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $btnOk.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }); $btnOk.Add_Click({ $pDlg.Tag = $tbIn.Text; $pDlg.Close() }); $pDlg.Controls.Add($btnOk)
    $btnCa = New-Object System.Windows.Forms.Button; $btnCa.Text = (T "BtnCancel"); $btnCa.Location = New-Object System.Drawing.Point(300, 158); $btnCa.Size = New-Object System.Drawing.Size(150, 32); $btnCa.FlatStyle = "Flat"; $btnCa.FlatAppearance.BorderSize = 1; $btnCa.FlatAppearance.BorderColor = $gray; $btnCa.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::White; $btnCa.BackColor = $bgDark; $btnCa.ForeColor = $gray; $btnCa.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $btnCa.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $btnCa.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E") }); $btnCa.Add_Click({ $pDlg.Close() }); $pDlg.Controls.Add($btnCa)
    $pDlg.Add_Paint({ param($s, $e); $g = $e.Graphics; $amb = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $penO = New-Object System.Drawing.Pen($amb, 4); $penI = New-Object System.Drawing.Pen($amb, 1); $w = $s.Width; $h = $s.Height; $g.DrawLine($penO, 0, 9, 15, 9); $g.DrawLine($penO, 142, 9, $w, 9); $g.DrawLine($penO, 2, 9, 2, $h); $g.DrawLine($penO, ($w - 2), 9, ($w - 2), $h); $g.DrawLine($penO, 0, ($h - 2), $w, ($h - 2)); $g.DrawRectangle($penI, 9, 16, ($w - 19), ($h - 26)); $penO.Dispose(); $penI.Dispose() })
    $pDlg.Add_KeyDown({ param($s, $e); if ($e.KeyCode -eq "Enter") { $pDlg.Tag = $tbIn.Text; $e.Handled = $true; $e.SuppressKeyPress = $true; $pDlg.Close() } elseif ($e.KeyCode -eq "Escape") { $e.Handled = $true; $pDlg.Close() } })
    $pDlg.Add_Shown({ $tbIn.Focus(); $tbIn.SelectAll() }); $ow = if ([System.Windows.Forms.Form]::ActiveForm) { [System.Windows.Forms.Form]::ActiveForm } else { $form }; $null = $pDlg.ShowDialog($ow); return $pDlg.Tag
}
function Show-CrtConfirmDialog {
    param([string]$TitleText, [string]$BodyText)
    $amber  = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $gray   = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")

    $dlg = New-Object System.Windows.Forms.Form
    $dlg.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $dlg.Size = New-Object System.Drawing.Size(580, 232)
    $dlg.StartPosition = "Manual"; $dlg.Add_Load({ $refW = if ($form -and -not $form.IsDisposed) { $form.Bounds } else { [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).WorkingArea }; $this.Location = New-Object System.Drawing.Point(($refW.X + [int](($refW.Width - $this.Width) / 2)), ($refW.Y + [int](($refW.Height - $this.Height) / 2))) })
    $dlg.TopMost = $true
    $dlg.BackColor = $bgDark
    $dlg.KeyPreview = $true
    $dlg.Tag = $false
    $dlg.Add_HandleCreated({  })

    $lblEsc = New-Object System.Windows.Forms.Label
    $lblEsc.Text = (T "EscCancel")
    $lblEsc.Location = New-Object System.Drawing.Point(17, 2); $lblEsc.Size = New-Object System.Drawing.Size(123, 18)
    $lblEsc.TextAlign = "MiddleCenter"; $lblEsc.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEsc.BackColor = $bgDark; $lblEsc.ForeColor = $amber; $lblEsc.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEsc.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEsc.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $lblEsc.Add_Click({ $dlg.Tag = $false; $dlg.Close() })
    $dlg.Controls.Add($lblEsc)

    $lblH = New-Object System.Windows.Forms.Label
    $lblH.Text = "  $TitleText"
    $lblH.Location = New-Object System.Drawing.Point(16, 25); $lblH.Size = New-Object System.Drawing.Size(548, 26)
    $lblH.TextAlign = "MiddleLeft"
    $lblH.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $lblH.BackColor = $amber; $lblH.ForeColor = $bgDark
    $dlg.Controls.Add($lblH)

    $lblB = New-Object System.Windows.Forms.Label
    $lblB.Text = $BodyText; $lblB.Location = New-Object System.Drawing.Point(16, 66); $lblB.Size = New-Object System.Drawing.Size(548, 82); $lblB.TextAlign = "MiddleCenter"
    $lblB.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Regular); $lblB.ForeColor = $amber; $lblB.BackColor = $bgDark
    $dlg.Controls.Add($lblB)

    $btnYes = New-Object System.Windows.Forms.Button
    $btnYes.Text = (T "BtnClose"); $btnYes.Location = New-Object System.Drawing.Point(130, 162); $btnYes.Size = New-Object System.Drawing.Size(150, 32)
    $btnYes.FlatStyle = "Flat"; $btnYes.FlatAppearance.BorderSize = 1; $btnYes.FlatAppearance.BorderColor = $amber; $btnYes.FlatAppearance.MouseOverBackColor = $amber
    $btnYes.BackColor = $bgDark; $btnYes.ForeColor = $amber; $btnYes.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $btnYes.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $btnYes.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $btnYes.Add_Click({ $dlg.Tag = $true; $dlg.Close() })
    $dlg.Controls.Add($btnYes)

    $btnNo = New-Object System.Windows.Forms.Button
    $btnNo.Text = (T "BtnCancel"); $btnNo.Location = New-Object System.Drawing.Point(300, 162); $btnNo.Size = New-Object System.Drawing.Size(150, 32)
    $btnNo.FlatStyle = "Flat"; $btnNo.FlatAppearance.BorderSize = 1; $btnNo.FlatAppearance.BorderColor = $gray; $btnNo.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::White
    $btnNo.BackColor = $bgDark; $btnNo.ForeColor = $gray; $btnNo.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $btnNo.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $btnNo.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E") })
    $btnNo.Add_Click({ $dlg.Tag = $false; $dlg.Close() })
    $dlg.Controls.Add($btnNo)

    $dlg.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics; $amb = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
        $penO = New-Object System.Drawing.Pen($amb, 4); $penI = New-Object System.Drawing.Pen($amb, 1)
        $w = $sender.Width; $h = $sender.Height
        $g.DrawLine($penO, 0, 9, 15, 9); $g.DrawLine($penO, 142, 9, $w, 9)
        $g.DrawLine($penI, 7, 14, 15, 14); $g.DrawLine($penI, 142, 14, ($w - 8), 14)
        $g.DrawLine($penO, 2, 7, 2, ($h - 10)); $g.DrawLine($penO, ($w - 2), 7, ($w - 2), ($h - 10))
        $g.DrawLine($penI, 7, 14, 7, ($h - 17)); $g.DrawLine($penI, ($w - 8), 14, ($w - 8), ($h - 17))
        $g.DrawLine($penO, 0, ($h - 12), $w, ($h - 12)); $g.DrawLine($penI, 7, ($h - 17), ($w - 8), ($h - 17))
        $penO.Dispose(); $penI.Dispose()
    })

    $dlg.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) { $dlg.Tag = $false; $dlg.Close(); $e.SuppressKeyPress = $true }
    })

    $null = $dlg.ShowDialog()
    return [bool]$dlg.Tag
}
function Show-CrtFileEditor {
    param([string]$FilePath, [bool]$ReadOnly = $false, [System.Windows.Forms.Form]$CallerForm = $null)
    $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $green = [System.Drawing.ColorTranslator]::FromHtml("#52A866")
    $cyan  = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $bgDark = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")

    if (-not ([System.Management.Automation.PSTypeName]'Win32Drag').Type) {
        Add-Type -TypeDefinition "using System; using System.Runtime.InteropServices; public class Win32Drag { [DllImport(""user32.dll"")] public static extern bool ReleaseCapture(); [DllImport(""user32.dll"")] public static extern IntPtr SendMessage(IntPtr hWnd, int Msg, int wParam, int lParam); }"
    }

    $exists = Test-Path $FilePath
    $content = if ($exists) { [System.IO.File]::ReadAllText($FilePath, [System.Text.Encoding]::UTF8) } else { "" }
    $modeLabel = if ($ReadOnly) { "NÉZEGETŐ" } else { "SZERKESZTŐ" }

        $edOwnerSess = $script:CurrentSession; $edRoleLabel = if ($ReadOnly) { "CRT NÉZEGETŐ" } else { "CRT SZERKESZTŐ" }; if ($edOwnerSess) { $tsEd1 = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $edOwnerSess -Text " [$tsEd1] $edRoleLabel ELINDULT [$FilePath]" -HexColor "#D98A00" }
    $edForm = New-Object System.Windows.Forms.Form
    $edForm.Text = "[$modeLabel] - $FilePath"
    $edForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $edForm.Size = New-Object System.Drawing.Size(1020, 680)
    $edForm.StartPosition = "CenterScreen"
    $edForm.BackColor = $bgDark
    $edForm.KeyPreview = $true; $edForm.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"Instance,NonPublic,FlattenHierarchy").SetValue($edForm, $true, $null)
    $edForm.Tag = @{ Path = $FilePath; UpHov = $false; DownHov = $false; MinusHov = $false; PlusHov = $false }
    $edForm.Add_HandleCreated({  })

    $lblEscClose = New-Object System.Windows.Forms.Label
    $lblEscClose.Text = (T "EscExit")
    $lblEscClose.Location = New-Object System.Drawing.Point(17, 2)
    $lblEscClose.Size = New-Object System.Drawing.Size(123, 18)
    $lblEscClose.TextAlign = "MiddleCenter"
    $lblEscClose.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEscClose.BackColor = $bgDark; $lblEscClose.ForeColor = $amber; $lblEscClose.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEscClose.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEscClose.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $lblEscClose.Add_Click({ $this.FindForm().Close() })
    $edForm.Controls.Add($lblEscClose)
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = "[$modeLabel]  $FilePath"
    $lblTitle.Location = New-Object System.Drawing.Point(18, 22); $lblTitle.Size = New-Object System.Drawing.Size(520, 22)
        $lblTitle.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $lblTitle.BackColor = $bgDark; $lblTitle.ForeColor = $amber; $lblTitle.Cursor = [System.Windows.Forms.Cursors]::SizeAll
    $lblTitle.Add_MouseDown({ param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; if ($e.Y -le 24 -or $e.Y -ge ($TargetForm.Height - 24)) { return }; [Win32Drag]::ReleaseCapture() | Out-Null; [Win32Drag]::SendMessage($this.FindForm().Handle, 0xA1, 0x2, 0) | Out-Null } })
    $edForm.Controls.Add($lblTitle)

    

    $bodyWrap = New-Object System.Windows.Forms.Panel
    $bodyWrap.Location = New-Object System.Drawing.Point(16, 56); $bodyWrap.Size = New-Object System.Drawing.Size(($edForm.Width - 32), ($edForm.Height - 86)); $bodyWrap.Size = New-Object System.Drawing.Size(988, 598)
    $bodyWrap.Anchor = "Top, Bottom, Left, Right"; $bodyWrap.BackColor = $bgDark
    $edForm.Controls.Add($bodyWrap)

    $crtScrollTrack = New-Object System.Windows.Forms.Panel; $crtScrollTrack.Dock = "Right"; $crtScrollTrack.Width = 14; $crtScrollTrack.BackColor = $bgDark
    $crtThumb = New-Object System.Windows.Forms.Panel; $crtThumb.Width = 8; $crtThumb.Height = 48; $crtThumb.Left = 3; $crtThumb.Top = 0; $crtThumb.BackColor = $amber; $crtThumb.Cursor = [System.Windows.Forms.Cursors]::Hand
    $crtScrollTrack.Controls.Add($crtThumb)

    $rtb = New-Object System.Windows.Forms.RichTextBox; $rtb.Dock = "Fill"; $rtb.BackColor = $bgDark; $rtb.ForeColor = $amber; $rtb.BorderStyle = "None"; $rtb.ScrollBars = [System.Windows.Forms.RichTextBoxScrollBars]::None; $rtb.WordWrap = $true; $rtb.AcceptsTab = $true; $rtb.ReadOnly = $ReadOnly
    $fontSz = if ($script:CurrentFontSize) { $script:CurrentFontSize } else { 11 }
    $rtb.Font = New-Object System.Drawing.Font("Consolas", $fontSz, [System.Drawing.FontStyle]::Regular); $rtb.Text = $content; Enable-CrtSelection -Rtb $rtb
        $searchBar = New-Object System.Windows.Forms.Panel
    $searchBar.Location = New-Object System.Drawing.Point(12, 54); $searchBar.Size = New-Object System.Drawing.Size(996, 32)
    $searchBar.Anchor = "Top, Left, Right"; $searchBar.BackColor = $bgDark; $searchBar.Visible = $false
    $edForm.Controls.Add($searchBar)

    $txtFind = New-Object System.Windows.Forms.TextBox
    $txtFind.Location = New-Object System.Drawing.Point(6, 2); $txtFind.Size = New-Object System.Drawing.Size(340, 26); $txtFind.BackColor = $bgDark; $txtFind.ForeColor = $amber
    $txtFind.BorderStyle = "FixedSingle"; $txtFind.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Regular)
    $searchBar.Controls.Add($txtFind)

    $lblFindCount = New-Object System.Windows.Forms.Label
    $lblFindCount.Text = ""; $lblFindCount.Location = New-Object System.Drawing.Point(523, 2); $lblFindCount.Size = New-Object System.Drawing.Size(150, 26); $lblFindCount.Anchor = "Top, Right"
    $lblFindCount.TextAlign = "MiddleRight"; $lblFindCount.ForeColor = $amber; $lblFindCount.BackColor = $bgDark
    $lblFindCount.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $searchBar.Controls.Add($lblFindCount); $btnFindClose.SendToBack(); $spF1.SendToBack(); $btnFindNext.SendToBack(); $spF2.SendToBack(); $btnFindPrev.SendToBack(); $lblFindCount.SendToBack()

    $btnFindClose = New-Object System.Windows.Forms.Button
    $btnFindClose.Text = "X"; $btnFindClose.Location = New-Object System.Drawing.Point(960, 1); $btnFindClose.Size = New-Object System.Drawing.Size(32, 26); $btnFindClose.Anchor = "Top, Right"; $btnFindClose.FlatStyle = "Flat"
    $btnFindClose.FlatAppearance.BorderSize = 1; $btnFindClose.FlatAppearance.BorderColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $btnFindClose.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::White
    $btnFindClose.BackColor = $bgDark; $btnFindClose.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E")
    $btnFindClose.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $btnFindClose.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $btnFindClose.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E") })
    $searchBar.Controls.Add($btnFindClose)

    $spF1 = New-Object System.Windows.Forms.Panel; $spF1.Width = 6; $spF1.Dock = "Right"; $spF1.BackColor = $bgDark; $searchBar.Controls.Add($spF1)

    $btnFindNext = New-Object System.Windows.Forms.Button
    $btnFindNext.Text = "Következő"; $btnFindNext.Location = New-Object System.Drawing.Point(816, 1); $btnFindNext.Size = New-Object System.Drawing.Size(136, 26); $btnFindNext.Anchor = "Top, Right"; $btnFindNext.FlatStyle = "Flat"
    $btnFindNext.FlatAppearance.BorderSize = 1; $btnFindNext.FlatAppearance.BorderColor = $amber; $btnFindNext.FlatAppearance.MouseOverBackColor = $amber
    $btnFindNext.BackColor = $bgDark; $btnFindNext.ForeColor = $amber; $btnFindNext.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $btnFindNext.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $btnFindNext.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $searchBar.Controls.Add($btnFindNext)

    $spF2 = New-Object System.Windows.Forms.Panel; $spF2.Width = 6; $spF2.Dock = "Right"; $spF2.BackColor = $bgDark; $searchBar.Controls.Add($spF2)

    $btnFindPrev = New-Object System.Windows.Forms.Button
    $btnFindPrev.Text = "Előző"; $btnFindPrev.Location = New-Object System.Drawing.Point(683, 1); $btnFindPrev.Size = New-Object System.Drawing.Size(125, 26); $btnFindPrev.Anchor = "Top, Right"; $btnFindPrev.FlatStyle = "Flat"
    $btnFindPrev.FlatAppearance.BorderSize = 1; $btnFindPrev.FlatAppearance.BorderColor = $amber; $btnFindPrev.FlatAppearance.MouseOverBackColor = $amber
    $btnFindPrev.BackColor = $bgDark; $btnFindPrev.ForeColor = $amber; $btnFindPrev.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $btnFindPrev.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $btnFindPrev.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $searchBar.Controls.Add($btnFindPrev)
    $bodyWrap.Controls.Add($rtb); $bodyWrap.Controls.Add($crtScrollTrack)

    $getTopLine = { $fc = $rtb.GetCharIndexFromPosition((New-Object System.Drawing.Point(2, 2))); return $rtb.GetLineFromCharIndex($fc) }.GetNewClosure()
    $syncThumb = {
        $totalLines = [Math]::Max(1, $rtb.Lines.Count); $firstLine = & $getTopLine
        $visLines = [Math]::Max(1, [int]($rtb.Height / [Math]::Max(12, $rtb.Font.Height)))
        $maxFirst = [Math]::Max(1, $totalLines - $visLines); $trackH = [Math]::Max(40, $crtScrollTrack.Height)
        $thumbH = [Math]::Max(28, [Math]::Min($trackH, [int](($visLines / $totalLines) * $trackH)))
        $crtThumb.Height = $thumbH; $crtThumb.Top = [int]([Math]::Min(1.0, [Math]::Max(0.0, $firstLine / $maxFirst)) * ($trackH - $thumbH))
    }.GetNewClosure()

    $scrollToLine = {
        param([int]$TargetLine)
        $totalLines = [Math]::Max(1, $rtb.Lines.Count); $visLines = [Math]::Max(1, [int]($rtb.Height / [Math]::Max(12, $rtb.Font.Height)))
        $maxFirst = [Math]::Max(0, $totalLines - $visLines); $clamped = [Math]::Min($maxFirst, [Math]::Max(0, $TargetLine))
        $delta = $clamped - (& $getTopLine)
        if ($delta -ne 0) { [Win32Drag]::SendMessage($rtb.Handle, 0x00B6, 0, $delta) | Out-Null }
        & $syncThumb
    }.GetNewClosure()

    $rtb.Add_MouseWheel({ param($s, $e) $cur = & $getTopLine; & $scrollToLine ($cur + $(if ($e.Delta -gt 0) { -4 } else { 4 })) }.GetNewClosure())
        $applyEdZoom = {
        param([int]$NewPt)
        $clampedPt = [Math]::Min(18, [Math]::Max(10, $NewPt))
        $rtb.Font = New-Object System.Drawing.Font("Consolas", $clampedPt, [System.Drawing.FontStyle]::Regular)
        
        $stepDiff = $clampedPt - 11
        $newW = [Math]::Min(([System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Width - 60), [Math]::Max(920, (1020 + ($stepDiff * 65))))
        $newH = [Math]::Min(([System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height - 60), [Math]::Max(580, (680 + ($stepDiff * 42))))
        $edForm.Size = New-Object System.Drawing.Size($newW, $newH)
        $edForm.CenterToScreen()
        $edForm.Invalidate()
        & $syncThumb
    }.GetNewClosure()

        $edForm.Add_Shown({ & $applyEdZoom ([int]$rtb.Font.Size) }.GetNewClosure())

    $rtb.Add_KeyUp($syncThumb); $rtb.Add_TextChanged($syncThumb); $edForm.Add_Resize($syncThumb)
    $edForm.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics; $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $amb = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
        $penOuter = New-Object System.Drawing.Pen($amb, 4); $penInner = New-Object System.Drawing.Pen($amb, 1); $brushAmb = New-Object System.Drawing.SolidBrush($amb)
        $w = $sender.Width; $h = $sender.Height
        $oL = 2; $oT = 9; $oR = $w - 2; $oB = $h - 12; $iL = 7; $iT = 14; $iR = $w - 8; $iB = $h - 17
        $escStart = 15; $escEnd = 142
        $mX = [int]($w / 2); $mL = $mX - 42; $mR = $mL + 22; $pL = $mX + 20; $pR = $pL + 22
        $t1S = $mL - 8; $t1E = $mR + 8; $t2S = $pL - 8; $t2E = $pR + 8
        $g.DrawLine($penOuter, 0, $oT, $escStart, $oT); $g.DrawLine($penOuter, $escEnd, $oT, $t1S, $oT); $g.DrawLine($penOuter, $t1E, $oT, $t2S, $oT); $g.DrawLine($penOuter, $t2E, $oT, $w, $oT)
        $g.DrawLine($penInner, $iL, $iT, $escStart, $iT); $g.DrawLine($penInner, $escEnd, $iT, $t1S, $iT); $g.DrawLine($penInner, $t1E, $iT, $t2S, $iT); $g.DrawLine($penInner, $t2E, $iT, $iR, $iT)
        $penGl = New-Object System.Drawing.Pen($amb, 2); $penDk = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml("#0D1117"), 2)
        $rMin = New-Object System.Drawing.Rectangle($mL, 3, 22, 16)
        if ($sender.Tag.MinusHov) { $g.FillRectangle($brushAmb, $rMin); $pM = $penDk } else { $pM = $penGl }
        $g.DrawLine($pM, ($mL + 5), 11, ($mR - 5), 11)
        $rPls = New-Object System.Drawing.Rectangle($pL, 3, 22, 16)
        if ($sender.Tag.PlusHov) { $g.FillRectangle($brushAmb, $rPls); $pP = $penDk } else { $pP = $penGl }
        $g.DrawLine($pP, ($pL + 5), 11, ($pR - 5), 11); $g.DrawLine($pP, ($pL + 11), 5, ($pL + 11), 17)
        $penGl.Dispose(); $penDk.Dispose()
        $g.DrawLine($penOuter, $oL, $oT, $oL, $oB + 2); $g.DrawLine($penOuter, $oR, $oT, $oR, $oB + 2)
        $g.DrawLine($penInner, $iL, $iT, $iL, $iB); $g.DrawLine($penInner, $iR, $iT, $iR, $iB); $g.DrawLine($penInner, ($iL + 8), 48, ($iR - 8), 48); if ($searchBar.Visible) { $g.DrawLine($penInner, ($iL + 8), 90, ($iR - 8), 90) }
        $mX = [int]($w / 2); $uL = $mX - 42; $uT = $h - 20; $uR = $uL + 22; $uB = $uT + 16; $dL = $mX + 20; $dT = $h - 20; $dR = $dL + 22; $dB = $dT + 16
        $g1S = $uL - 8; $g1E = $uR + 8; $g2S = $dL - 8; $g2E = $dR + 8
        $g.DrawLine($penOuter, 0, $oB, $g1S, $oB); $g.DrawLine($penInner, $iL, $iB, $g1S, $iB)
        $g.DrawLine($penOuter, $g1E, $oB, $g2S, $oB); $g.DrawLine($penInner, $g1E, $iB, $g2S, $iB)
        $g.DrawLine($penOuter, $g2E, $oB, $w, $oB); $g.DrawLine($penInner, $g2E, $iB, $iR, $iB)
        $upPts = [System.Drawing.Point[]]@((New-Object System.Drawing.Point(($uL + 11), ($uT + 2))), (New-Object System.Drawing.Point(($uL + 3), ($uB - 2))), (New-Object System.Drawing.Point(($uR - 3), ($uB - 2))))
        if ($sender.Tag.UpHov) { $g.FillPolygon($brushAmb, $upPts) } else { $g.DrawPolygon($penInner, $upPts) }
        $downPts = [System.Drawing.Point[]]@((New-Object System.Drawing.Point(($dL + 3), ($dT + 2))), (New-Object System.Drawing.Point(($dR - 3), ($dT + 2))), (New-Object System.Drawing.Point(($dL + 11), ($dB - 2))))
        if ($sender.Tag.DownHov) { $g.FillPolygon($brushAmb, $downPts) } else { $g.DrawPolygon($penInner, $downPts) }
        $penOuter.Dispose(); $penInner.Dispose(); $brushAmb.Dispose()
    })

    $edForm.Add_MouseMove({
        param($s, $e)
        $mX = [int]($this.Width / 2); $h = $this.Height
        $uH = ($e.Y -ge ($h - 24) -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16))
        $dH = ($e.Y -ge ($h - 24) -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46))
        $mH = ($e.Y -le 22 -and $e.X -ge ($mX - 46) -and $e.X -le ($mX - 16)); $pH = ($e.Y -le 22 -and $e.X -ge ($mX + 16) -and $e.X -le ($mX + 46)); if ($uH -ne $this.Tag.UpHov -or $dH -ne $this.Tag.DownHov -or $mH -ne $this.Tag.MinusHov -or $pH -ne $this.Tag.PlusHov) { $this.Tag.UpHov = $uH; $this.Tag.DownHov = $dH; $this.Tag.MinusHov = $mH; $this.Tag.PlusHov = $pH; $this.Invalidate() }
    })
    $edForm.Add_MouseClick({
        param($s, $e)
        if ($this.Tag.UpHov) { & $scrollToLine ((& $getTopLine) - 8) }
        elseif ($this.Tag.DownHov) { & $scrollToLine ((& $getTopLine) + 8) } elseif ($this.Tag.MinusHov) { & $applyEdZoom ([int]$rtb.Font.Size - 1) } elseif ($this.Tag.PlusHov) { & $applyEdZoom ([int]$rtb.Font.Size + 1) }
    }.GetNewClosure())

    $dragState = @{ Active = $false; OffsetY = 0 }
    $crtThumb.Add_MouseDown({ param($s, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $dragState.Active = $true; $dragState.OffsetY = $e.Y } }.GetNewClosure())
    $crtThumb.Add_MouseMove({
        param($s, $e)
        if ($dragState.Active) {
            $trackH = [Math]::Max(1, $crtScrollTrack.Height - $crtThumb.Height)
            $newTop = [Math]::Min($trackH, [Math]::Max(0, $crtThumb.Top + ($e.Y - $dragState.OffsetY)))
            $crtThumb.Top = $newTop
            $maxFirst = [Math]::Max(0, [Math]::Max(1, $rtb.Lines.Count) - [Math]::Max(1, [int]($rtb.Height / [Math]::Max(12, $rtb.Font.Height))))
            & $scrollToLine ([int](($newTop / $trackH) * $maxFirst))
        }
    }.GetNewClosure())
    $crtThumb.Add_MouseUp({ $dragState.Active = $false }.GetNewClosure())
    $crtScrollTrack.Add_MouseDown({
        param($s, $e)
        $trackH = [Math]::Max(1, $crtScrollTrack.Height - $crtThumb.Height)
        $ratio = [Math]::Min(1.0, [Math]::Max(0.0, ($e.Y - ($crtThumb.Height / 2)) / $trackH))
        $maxFirst = [Math]::Max(0, [Math]::Max(1, $rtb.Lines.Count) - [Math]::Max(1, [int]($rtb.Height / [Math]::Max(12, $rtb.Font.Height))))
        & $scrollToLine ([int]($ratio * $maxFirst))
    }.GetNewClosure())

    $doSave = {
        param([string]$TargetSavePath)
        $parentDir = Split-Path $TargetSavePath -Parent
        if ($parentDir -and -not (Test-Path $parentDir)) { New-Item -ItemType Directory -Path $parentDir -Force | Out-Null }
        [System.IO.File]::WriteAllText($TargetSavePath, $rtb.Text, (New-Object System.Text.UTF8Encoding($true)))
        $edForm.Tag.Path = $TargetSavePath
        $lblTitle.Text = "[MENTVE $(Get-Date -Format 'HH:mm:ss')]  $TargetSavePath"
        $lblTitle.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#52A866")
    }.GetNewClosure()

    $doSaveAs = {
        $sfd = New-Object System.Windows.Forms.SaveFileDialog
        $sfd.InitialDirectory = Split-Path ([string]$edForm.Tag.Path) -Parent; $sfd.FileName = Split-Path ([string]$edForm.Tag.Path) -Leaf
        $sfd.Filter = "Minden fájl (*.*)|*.*|PowerShell (*.ps1)|*.ps1|Szöveg (*.txt)|*.txt|Markdown (*.md)|*.md|JSON (*.json)|*.json"
        if ($sfd.ShowDialog($edForm) -eq [System.Windows.Forms.DialogResult]::OK) { & $doSave $sfd.FileName }
    }.GetNewClosure()

    if (-not $ReadOnly) {
        $btnSave = New-Object System.Windows.Forms.Button; $btnSave.Text = "Mentés (Ctrl+S)"; $btnSave.Location = New-Object System.Drawing.Point(695, 19); $btnSave.Size = New-Object System.Drawing.Size(145, 26); $btnSave.Anchor = "Top, Right"; $btnSave.FlatStyle = "Flat"; $btnSave.FlatAppearance.BorderSize = 1; $btnSave.FlatAppearance.BorderColor = $green; $btnSave.FlatAppearance.MouseOverBackColor = $green; $btnSave.BackColor = $bgDark; $btnSave.ForeColor = $green; $btnSave.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $btnSave.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $btnSave.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#52A866") }); $btnSave.Add_Click({ & $doSave ([string]$edForm.Tag.Path) }.GetNewClosure()); $edForm.Controls.Add($btnSave)
        $btnSaveAs = New-Object System.Windows.Forms.Button; $btnSaveAs.Text = "Mentés másként..."; $btnSaveAs.Location = New-Object System.Drawing.Point(848, 19); $btnSaveAs.Size = New-Object System.Drawing.Size(156, 26); $btnSaveAs.Anchor = "Top, Right"; $btnSaveAs.FlatStyle = "Flat"; $btnSaveAs.FlatAppearance.BorderSize = 1; $btnSaveAs.FlatAppearance.BorderColor = $cyan; $btnSaveAs.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::White; $btnSaveAs.BackColor = $bgDark; $btnSaveAs.ForeColor = $cyan; $btnSaveAs.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold); $btnSaveAs.Add_MouseEnter({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") }); $btnSaveAs.Add_MouseLeave({ $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E") }); $btnSaveAs.Add_Click($doSaveAs); $edForm.Controls.Add($btnSaveAs)
    }

    $keyHandler = {
        param($s, $e)
        if ($e.Control -and $e.KeyCode -eq [System.Windows.Forms.Keys]::F) { & $openFindBar; $e.SuppressKeyPress = $true } elseif ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) { if ($searchBar.Visible) { & $closeFindBar } else { $edForm.Close() }; $e.SuppressKeyPress = $true }
        elseif ($e.Control -and $e.Shift -and $e.KeyCode -eq [System.Windows.Forms.Keys]::S -and -not $ReadOnly) { & $doSaveAs; $e.SuppressKeyPress = $true }
        elseif ($e.Control -and $e.KeyCode -eq [System.Windows.Forms.Keys]::S -and -not $ReadOnly) { & $doSave ([string]$edForm.Tag.Path); $e.SuppressKeyPress = $true }
    }.GetNewClosure()

    $rtb.Add_PreviewKeyDown({ param($s, $e) if ($e.Control -and $e.KeyCode -eq [System.Windows.Forms.Keys]::F) { $e.IsInputKey = $true; $searchBar.Visible = $true; $searchBar.BringToFront(); $bodyWrap.Top = 96; $bodyWrap.Height = ($edForm.Height - 126); $edForm.Invalidate(); $txtFind.Focus() | Out-Null; $txtFind.SelectAll() } elseif ($e.Shift -and ($e.KeyValue -eq 107 -or $e.KeyCode -eq [System.Windows.Forms.Keys]::Add)) { $e.IsInputKey = $true; & $applyEdZoom 18 } elseif ($e.Shift -and ($e.KeyValue -eq 109 -or $e.KeyCode -eq [System.Windows.Forms.Keys]::Subtract)) { $e.IsInputKey = $true; & $applyEdZoom 10 } elseif ($e.Control -and ($e.KeyValue -eq 107 -or $e.KeyValue -eq 187 -or $e.KeyCode -eq [System.Windows.Forms.Keys]::Add)) { $e.IsInputKey = $true; & $applyEdZoom ([int]$rtb.Font.Size + 1) } elseif ($e.Control -and ($e.KeyValue -eq 109 -or $e.KeyValue -eq 189 -or $e.KeyCode -eq [System.Windows.Forms.Keys]::Subtract)) { $e.IsInputKey = $true; & $applyEdZoom ([int]$rtb.Font.Size - 1) } }.GetNewClosure());     $runFind = {
        param([bool]$Backwards = $false)
        $needle = $txtFind.Text
        if ([string]::IsNullOrEmpty($needle)) { $lblFindCount.Text = ""; return }
        $allMatches = [regex]::Matches($rtb.Text, [regex]::Escape($needle), [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($allMatches.Count -eq 0) { $lblFindCount.Text = "[ 0 TALÁLAT ]"; $lblFindCount.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#8B949E"); return }
        $lblFindCount.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
        $curPos = $rtb.SelectionStart; $chosenIdx = 0
        if (-not $Backwards) {
            $foundNext = $false
            for ($m = 0; $m -lt $allMatches.Count; $m++) { if ($allMatches[$m].Index -gt $curPos) { $chosenIdx = $m; $foundNext = $true; break } }
            if (-not $foundNext) { $chosenIdx = 0 }
        } else {
            $foundPrev = $false
            for ($m = $allMatches.Count - 1; $m -ge 0; $m--) { if ($allMatches[$m].Index -lt $curPos) { $chosenIdx = $m; $foundPrev = $true; break } }
            if (-not $foundPrev) { $chosenIdx = $allMatches.Count - 1 }
        }
        $matchObj = $allMatches[$chosenIdx]
        $rtb.Focus() | Out-Null; $rtb.Select($matchObj.Index, $matchObj.Length); $rtb.ScrollToCaret(); & $syncThumb
        $lblFindCount.Text = "[ $($chosenIdx + 1) / $($allMatches.Count) ]"
    }.GetNewClosure()

    $openFindBar = {
        $searchBar.Visible = $true; $searchBar.BringToFront()
        $bodyWrap.Top = 92; $bodyWrap.Height = ($edForm.Height - 122)
        $txtFind.Focus() | Out-Null; $txtFind.SelectAll()
    }.GetNewClosure()

    $closeFindBar = {
        $searchBar.Visible = $false
        $bodyWrap.Top = 56; $bodyWrap.Height = ($edForm.Height - 86)
        $rtb.Focus() | Out-Null
    }.GetNewClosure()

    $btnFindNext.Add_Click({ & $runFind $false }.GetNewClosure())
    $btnFindPrev.Add_Click({ & $runFind $true }.GetNewClosure())
    $btnFindClose.Add_Click($closeFindBar)
    $txtFind.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Enter) { & $runFind $e.Shift; $e.SuppressKeyPress = $true }
        elseif ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) { & $closeFindBar; $e.SuppressKeyPress = $true }
    }.GetNewClosure())

    $rtb.Add_KeyPress({ param($s, $e) if ([int][char]$e.KeyChar -eq 6) { $e.Handled = $true; & $openFindBar } }.GetNewClosure())
    $edForm.Add_Shown({ $rtb.Focus() | Out-Null }.GetNewClosure())
    $rtb.Add_KeyDown({ param($s, $e); if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "C" -and $s.SelectedText) { $tx = $s.SelectedText; $global:LastSeenWinClip = $tx; Add-CrtClipItem -Text $tx -Source "CRT" } }); $rtb.Add_KeyDown($keyHandler); $edForm.Add_KeyDown($keyHandler)
    if (-not $script:OpenEditors) { $script:OpenEditors = New-Object System.Collections.Generic.List[System.Windows.Forms.Form] }
    $edForm.Tag = @{ OwnerSess = $edOwnerSess }; $script:OpenEditors.Add($edForm); $edForm.Add_FormClosed({ try { if ($script:OpenEditors -and $this) { $null = $script:OpenEditors.Remove($this) }; if ($OwnerSession -and $OwnerSession.CalcForm -eq $this) { $OwnerSession.CalcForm = $null }; if ($edOwnerSess) { $tsEd2 = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $edOwnerSess -Text "================================================================================" -HexColor "#8B949E"; Write-SessionLog -Session $edOwnerSess -Text " [$tsEd2] $edRoleLabel LEÁLLT [$FilePath]" -HexColor "#D98A00"; Write-SessionLog -Session $edOwnerSess -Text "================================================================================" -HexColor "#8B949E"; Write-SessionPrompt -Session $edOwnerSess; if ($CallerForm -and -not $CallerForm.IsDisposed) { $CallerForm.Activate() } } } catch {} }.GetNewClosure()); $edForm.Show($form)
}

function Show-SystemDiagnostics($Sess) {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $uptimeStr = "Ismeretlen"
    if ($os -and $os.LastBootUpTime) {
        $up = (Get-Date) - $os.LastBootUpTime
        $uptimeStr = "{0} nap, {1:00}:{2:00}:{3:00}" -f $up.Days, $up.Hours, $up.Minutes, $up.Seconds
    }

    Write-SessionLog -Session $Sess -Text "================================================================================" -HexColor "#484F58"
    Write-SessionLog -Session $Sess -Text " [RENDSZER-TELEMETRIA ÉS DIAGNOSZTIKA | $((Get-Date).ToString('HH:mm:ss'))]" -HexColor "#D98A00"
    Write-SessionLog -Session $Sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
    Write-SessionLog -Session $Sess -Text "  Gépnév / OS   : $($env:COMPUTERNAME)  |  $($os.Caption) ($($os.Version))" -HexColor "#D98A00"
    Write-SessionLog -Session $Sess -Text "  Processzor    : $($cpu.Name.Trim()) ($($cpu.NumberOfLogicalProcessors) logikai mag)" -HexColor "#D98A00"
    Write-SessionLog -Session $Sess -Text "  Üzemidő       : $uptimeStr" -HexColor "#52A866"
    Write-SessionLog -Session $Sess -Text "  Aktuális terh.: $(Get-TelemetrySummary)" -HexColor "#52A866"
    Write-SessionLog -Session $Sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
    Write-SessionLog -Session $Sess -Text "  MEGHATÓK ÁLLAPOTA:" -HexColor "#D98A00"
    Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction SilentlyContinue | ForEach-Object {
        $tot = [Math]::Round($_.Size / 1GB, 1)
        $free = [Math]::Round($_.FreeSpace / 1GB, 1)
        $freePct = if ($_.Size -gt 0) { [int][Math]::Round(($_.FreeSpace / $_.Size) * 100) } else { 0 }
        $col = if ($freePct -lt 15) { "#FF6B6B" } else { "#52A866" }
        Write-SessionLog -Session $Sess -Text ("    [{0}]  Szabad: {1,6} GB / {2,6} GB  ({3}% szabad)" -f $_.DeviceID, $free, $tot, $freePct) -HexColor $col
    }
    Write-SessionLog -Session $Sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
    Write-SessionLog -Session $Sess -Text "  TOP 5 FOLYAMAT (CPU IDŐ ALAPJÁN):" -HexColor "#D98A00"
    Get-Process | Sort-Object CPU -Descending | Select-Object -First 5 | ForEach-Object {
        $memMB = [Math]::Round($_.WorkingSet64 / 1MB, 0)
        $cpuSec = if ($_.CPU) { [Math]::Round($_.CPU, 1) } else { 0 }
        Write-SessionLog -Session $Sess -Text ("    {0,-24} PID: {1,-6} CPU: {2,7}s   RAM: {3,5} MB" -f $_.ProcessName, $_.Id, $cpuSec, $memMB) -HexColor "#D98A00"
    }
    Write-SessionLog -Session $Sess -Text "================================================================================" -HexColor "#484F58"
}
$script:AliasesFile = (Join-Path $ScriptDir "aliases.json")
$script:AliasesMap = @{}

function Load-MonitorAliases {
    $script:AliasesMap = @{}
    $defaults = [ordered]@{
        "ll"      = "Get-ChildItem -Force"
        "gs"      = "git status"
        "ido"     = "Get-Date -Format 'yyyy. MM. dd. (dddd) HH:mm:ss'"
        "portok"  = "Get-NetTCPConnection -State Listen | Select-Object LocalAddress, LocalPort, OwningProcess | Sort-Object LocalPort"
    }
    if (-not (Test-Path $script:AliasesFile)) {
        [System.IO.File]::WriteAllText($script:AliasesFile, ($defaults | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding($true)))
    }
    try {
        $rawJson = [System.IO.File]::ReadAllText($script:AliasesFile, [System.Text.Encoding]::UTF8)
        $obj = $rawJson | ConvertFrom-Json
        if ($obj) {
            foreach ($prop in $obj.PSObject.Properties) { $script:AliasesMap[$prop.Name] = [string]$prop.Value }
        }
    } catch {
        Copy-Item $script:AliasesFile "$($script:AliasesFile).corrupt.bak" -Force -ErrorAction SilentlyContinue
        [System.IO.File]::WriteAllText($script:AliasesFile, ($defaults | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding($true)))
        foreach ($k in $defaults.Keys) { $script:AliasesMap[$k] = $defaults[$k] }
    }
}

function Save-MonitorAliases {
    $ordered = [ordered]@{}
    foreach ($k in ($script:AliasesMap.Keys | Sort-Object)) {
        $ordered[$k] = $script:AliasesMap[$k]
    }
    $json = $ordered | ConvertTo-Json -Depth 3
    [System.IO.File]::WriteAllText($script:AliasesFile, $json, (New-Object System.Text.UTF8Encoding($true)))
}

Load-MonitorAliases
$script:InboxDir = (Join-Path $ScriptDir "inbox")
$script:InboxProcessedDir = Join-Path $script:InboxDir "processed"
if (-not (Test-Path $script:InboxDir)) { New-Item -ItemType Directory -Path $script:InboxDir -Force | Out-Null }
if (-not (Test-Path $script:InboxProcessedDir)) { New-Item -ItemType Directory -Path $script:InboxProcessedDir -Force | Out-Null }
$script:InboxAutoRun = $false
$script:LastInboxScript = ""

function Invoke-InboxCheck {
    if (-not $script:CurrentSession) { return }
    $files = @(Get-ChildItem -Path $script:InboxDir -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '^\.' } | Sort-Object CreationTime)
    if ($files.Count -eq 0) { return }

    foreach ($f in $files) {
        try {
            $raw = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
        } catch { continue }

        $ts = (Get-Date).ToString("HH:mm:ss")
        $dest = Join-Path $script:InboxProcessedDir ("$((Get-Date).ToString('yyyyMMdd_HHmmss'))_$($f.Name)")
        Move-Item -Path $f.FullName -Destination $dest -Force -ErrorAction SilentlyContinue

        $sObj = $script:CurrentSession
        $box = $sObj.Box
        $lp = $box.Text.LastIndexOf(">_: ")
        $typedTail = if ($lp -ge 0 -and $box.TextLength -gt ($lp + 4)) { $box.Text.Substring($lp + 4) } else { "" }
        if ($lp -ge 0) {
            $box.Select($lp, $box.TextLength - $lp)
            $box.SelectedText = ""
        }

        $ext = $f.Extension.ToLower()
        $kindLabel = if ($ext -eq ".ps1") { "INBOX KÓDCSOMAG (.ps1)" } else { "INBOX ÜZENET ($($f.Name))" }
        Write-SessionLog -Session $sObj -Text "================================================================================" -HexColor "#484F58"
        Write-SessionLog -Session $sObj -Text " [$kindLabel | $ts] Forrás: $($f.Name)" -HexColor "#D98A00"
        Write-SessionLog -Session $sObj -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
        Write-SessionLog -Session $sObj -Text $raw.TrimEnd() -HexColor "#FFFFFF"

        if ($ext -eq ".ps1") {
            $script:LastInboxScript = $dest
            if ($script:InboxAutoRun) {
                Write-SessionLog -Session $sObj -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                Write-SessionLog -Session $sObj -Text " [AUTO-FUTTATÁS AKTÍV] Végrehajtás indítása..." -HexColor "#D98A00"
                $box.SelectionStart = $box.TextLength
                $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
                $box.AppendText([Environment]::NewLine + ">_: ")
                $box.SelectionColor = [System.Drawing.Color]::White
                $sObj.PromptStartIndex = $box.TextLength
                $sess = $sObj; $cmd = $raw.Trim(); $isInboxRun = $true
                return
            } else {
                Write-SessionLog -Session $sObj -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                Write-SessionLog -Session $sObj -Text " [BIZTONSÁGI ELŐNÉZET] Futtatás: inbox run  |  Auto-mód: inbox auto on" -HexColor "#8B949E"
            }
        }

        Write-SessionLog -Session $sObj -Text "================================================================================" -HexColor "#484F58"
        $box.SelectionStart = $box.TextLength
        $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
        $box.AppendText([Environment]::NewLine + ">_: ")
        $box.SelectionColor = [System.Drawing.Color]::White
        if (-not [string]::IsNullOrEmpty($typedTail)) { $box.AppendText($typedTail) }
        $sObj.PromptStartIndex = $box.TextLength - $typedTail.Length
        $box.SelectionStart = $box.TextLength
        $box.ScrollToCaret(); if ($box.Visible -and -not $box.Focused) { $box.Focus() | Out-Null }
    }
}
function Stop-SessionWatch($Sess) {
    if ($Sess.WatchTimer) { $Sess.WatchTimer.Stop(); $Sess.WatchTimer.Dispose(); $Sess.WatchTimer = $null }
    if ($Sess.Watcher) { $Sess.Watcher.EnableRaisingEvents = $false; $Sess.Watcher.Dispose(); $Sess.Watcher = $null }
    $Sess.WatchQueue = $null
    $Sess.WatchTarget = ""
    if ($Sess.TabButton) { Update-SessionTabLabel $Sess }
}

function Start-SessionWatch($Sess, [string]$RawTarget) {
    Stop-SessionWatch $Sess
    $resolved = if ([string]::IsNullOrWhiteSpace($RawTarget) -or $RawTarget -eq ".") { $Sess.CurrentDir }
                elseif ([System.IO.Path]::IsPathRooted($RawTarget)) { $RawTarget }
                else { Join-Path $Sess.CurrentDir $RawTarget }

    if (-not (Test-Path $resolved)) {
        Write-SessionLog -Session $Sess -Text "[WATCH HIBA] A megadott útvonal nem található: $resolved" -HexColor "#FF6B6B"
        return
    }

    $item = Get-Item $resolved
    $watchDir = if ($item.PSIsContainer) { $item.FullName } else { $item.DirectoryName }
    $watchFilter = if ($item.PSIsContainer) { "*.*" } else { $item.Name }

    $q = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
    $fsw = New-Object System.IO.FileSystemWatcher($watchDir, $watchFilter)
    $fsw.IncludeSubdirectories = $item.PSIsContainer
    $fsw.NotifyFilter = [System.IO.NotifyFilters]'FileName, DirectoryName, LastWrite'
    $fsw.EnableRaisingEvents = $true

    $onEvt = {
        param($s, $e)
        if ($e.FullPath -match '\.SynologyWorkingDirectory|\\\.git\\|\\~\$') { return }
        $ts = (Get-Date).ToString("HH:mm:ss")
        $kind = switch ($e.ChangeType) {
            "Created" { "LÉTREHOZVA" }
            "Changed" { "MÓDOSÍTVA " }
            "Deleted" { "TÖRÖLVE   " }
            default   { $e.ChangeType.ToString().ToUpper().PadRight(10) }
        }
        $Event.MessageData.Enqueue(" [$ts]  $kind  |  $($e.FullPath)")
    }
    $onRen = {
        param($s, $e)
        if ($e.FullPath -match '\.SynologyWorkingDirectory|\\\.git\\') { return }
        $ts = (Get-Date).ToString("HH:mm:ss")
        $Event.MessageData.Enqueue(" [$ts]  ÁTNEVEZVE   |  $($e.OldName)  ->  $($e.Name)")
    }

    Register-ObjectEvent -InputObject $fsw -EventName Created -MessageData $q -Action $onEvt | Out-Null
    Register-ObjectEvent -InputObject $fsw -EventName Changed -MessageData $q -Action $onEvt | Out-Null
    Register-ObjectEvent -InputObject $fsw -EventName Deleted -MessageData $q -Action $onEvt | Out-Null
    Register-ObjectEvent -InputObject $fsw -EventName Renamed -MessageData $q -Action $onRen | Out-Null

    $wTimer = New-Object System.Windows.Forms.Timer
    $wTimer.Interval = 400
    $wTimer.Tag = $Sess
    $wTimer.Add_Tick({
        $sObj = $this.Tag
        if (-not $sObj -or -not $sObj.WatchQueue) { return }
        $msg = $null
        $uniqueBatch = New-Object System.Collections.Generic.List[string]
        while ($sObj.WatchQueue.TryDequeue([ref]$msg)) {
            if (-not $uniqueBatch.Contains($msg)) { $uniqueBatch.Add($msg) }
        }
        if ($uniqueBatch.Count -gt 0) {
            $box = $sObj.Box
            $lp = $box.Text.LastIndexOf(">_: ")
            $typedTail = if ($lp -ge 0 -and $box.TextLength -gt ($lp + 4)) { $box.Text.Substring($lp + 4) } else { "" }
            if ($lp -ge 0) {
                $box.Select($lp, $box.TextLength - $lp)
                $box.SelectedText = ""
            }
            Write-SessionLog -Session $sObj -Text "================================================================================" -HexColor "#484F58"
            Write-SessionLog -Session $sObj -Text " [WATCH ESEMÉNY | $((Get-Date).ToString('HH:mm:ss'))]" -HexColor "#D98A00"
            Write-SessionLog -Session $sObj -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
            foreach ($bLine in $uniqueBatch) {
                Write-SessionLog -Session $sObj -Text $bLine -HexColor "#D98A00"
            }
            Write-SessionLog -Session $sObj -Text "================================================================================" -HexColor "#484F58"
            $box.SelectionStart = $box.TextLength
            $box.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
            $box.AppendText([Environment]::NewLine + ">_: ")
            $box.SelectionColor = [System.Drawing.Color]::White
            if (-not [string]::IsNullOrEmpty($typedTail)) { $box.AppendText($typedTail) }
            $sObj.PromptStartIndex = $box.TextLength - $typedTail.Length
            $box.SelectionStart = $box.TextLength
            $box.ScrollToCaret(); if ($box.Visible -and -not $box.Focused) { $box.Focus() | Out-Null }
        }
    })
    $wTimer.Start()

    $Sess.Watcher = $fsw
    $Sess.WatchTimer = $wTimer
    $Sess.WatchQueue = $q
    $Sess.WatchTarget = $item.FullName
    if ($Sess.TabButton) { Update-SessionTabLabel $Sess }
    Write-SessionLog -Session $Sess -Text " [WATCH AKTÍV] Élő figyelés elindítva: $($item.FullName)" -HexColor "#D98A00"
    Write-SessionLog -Session $Sess -Text "               Állapot: watch status   |   Leállítás: watch stop" -HexColor "#8B949E"
}
function New-MonitorSession {
    param([string]$StartDir = $ScriptDir, [switch]$SkipWelcome)
    $script:TabCounter++
    $idx = $script:TabCounter

    $initTitle = Get-ShortDirTitle $StartDir
    $tabBtn = New-ActionButton " [$idx] $initTitle "
    $tabBtn.Font = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
    $tabBtn.Margin = New-Object System.Windows.Forms.Padding(0, 0, 6, 0)

    $box = New-Object System.Windows.Forms.RichTextBox
    $box.Dock = [System.Windows.Forms.DockStyle]::Fill
    $box.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $box.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $box.Font = Get-CurrentTerminalFont; Enable-CrtSelection -Rtb $box
    $box.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $box.ReadOnly = $false; $box.WordWrap = $true; $box.AcceptsTab = $true
    $box.ScrollBars = [System.Windows.Forms.RichTextBoxScrollBars]::Both

    $crtCursor = New-Object System.Windows.Forms.Panel
    $crtCursor.Size = New-Object System.Drawing.Size([int]([Math]::Round($script:FontSize * 0.78)), [int]([Math]::Round($script:FontSize * 1.55)))
    $crtCursor.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $box.Controls.Add($crtCursor)

    $blinkTimer = New-Object System.Windows.Forms.Timer
    $blinkTimer.Interval = 500
    $blinkTimer.Tag = @($box, $crtCursor)
    $blinkTimer.Add_Tick({
        $b = $this.Tag[0]; $c = $this.Tag[1]
        if ($b.Focused -and $b.IsHandleCreated) {
            $caretWinApi::HideCaret($b.Handle) | Out-Null
            $pt = $b.GetPositionFromCharIndex($b.SelectionStart)
            $c.Location = New-Object System.Drawing.Point($pt.X, ($pt.Y + 1))
            $c.Visible = -not $c.Visible
        } else { $c.Visible = $false }
    })
    $blinkTimer.Start()

    $box.Add_Click({ $tabPopupMenu.Visible = $false })
    $box.Add_SelectionChanged({
        if ($this.IsHandleCreated -and $this.Controls.Count -gt 0) {
            $caretWinApi::HideCaret($this.Handle) | Out-Null
            $pt = $this.GetPositionFromCharIndex($this.SelectionStart)
            $this.Controls[0].Location = New-Object System.Drawing.Point($pt.X, ($pt.Y + 1))
            $this.Controls[0].Visible = $true
        }
    })

    $sessionObj = [PSCustomObject]@{
        Id = [Guid]::NewGuid().ToString(); Index = $idx; CurrentDir = $StartDir; CreatedTime = (Get-Date).ToString("HH:mm:ss"); CustomTitle = ""; NavHistory = New-Object System.Collections.ArrayList; CmdHistory = New-Object System.Collections.ArrayList; HistoryIdx = 0; TempInput = ""; Watcher = $null; WatchTimer = $null; WatchQueue = $null; WatchTarget = ""
        TabButton = $tabBtn; Box = $box; Cursor = $crtCursor; Timer = $blinkTimer; PromptStartIndex = 0
    }

    $tabBtn.Tag = $sessionObj
    $tabBtn.Add_Click({ Switch-ToSession $this.Tag })
    $box.Tag = $sessionObj

                    $box.Add_PreviewKeyDown({
            param($sender, $e)
            if ($e.KeyCode -eq "Up" -or $e.KeyCode -eq "Down") {
                $e.IsInputKey = $true
            }
        })
        $box.Add_KeyPress({
            param($sender, $e)
            if ($e.KeyChar -eq [char]9) {
                $e.Handled = $true
                $sess = $this.Tag
                $lpNow = $sender.Text.LastIndexOf(">_: ")
                $promptEndPos = if ($lpNow -ge 0) { $lpNow + 4 } else { $sess.PromptStartIndex }
                $currLine = if ($sender.TextLength -gt $promptEndPos) { $sender.Text.Substring($promptEndPos) } else { "" }
                if (-not $script:TabCycle -or $script:TabCycle.LastOutput -ne $currLine) {
                    $spIdx = $currLine.LastIndexOf(" ")
                    $prefix = if ($spIdx -ge 0) { $currLine.Substring(0, $spIdx + 1) } else { "" }
                    $tok = if ($spIdx -ge 0) { $currLine.Substring($spIdx + 1) } else { $currLine }
                    $cands = Get-TabCompletions -PartialToken $tok -BaseDir $sess.CurrentDir
                    if ($cands.Count -eq 0) { return }
                    $script:TabCycle = [PSCustomObject]@{ Prefix = $prefix; Candidates = $cands; Index = 0; LastOutput = "" }
                } else {
                    $script:TabCycle.Index = ($script:TabCycle.Index + 1) % $script:TabCycle.Candidates.Count
                }
                $newLine = $script:TabCycle.Prefix + $script:TabCycle.Candidates[$script:TabCycle.Index]
                $script:TabCycle.LastOutput = $newLine
                $sender.Select($promptEndPos, $sender.TextLength - $promptEndPos)
                $sender.SelectedText = $newLine
                $sender.SelectionStart = $sender.TextLength
            }
        })
        $box.Add_KeyDown({
        param($sender, $e)
        $sess = $sender.Tag; if ($e.Control -and -not $e.Alt -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; Show-CrtCommandPalette -OwnerSession $sess; return }; if ($e.Control -and $e.Shift -and $e.KeyCode -eq "V") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR CLIPBOARD CRT ELINDULT" -HexColor "#D98A00"; Show-CrtClipboard -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "B") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR BOOKMARKS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtBookmarks -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "N") { $e.Handled = $true; $e.SuppressKeyPress = $true; New-MonitorSession -StartDir $sess.CurrentDir; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR NET CRT ELINDULT" -HexColor "#D98A00"; Show-CrtNetMonitor -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "K") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SNIPPETS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSnippets -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "L") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR LOGS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtLogs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "G") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WINDOWS GUI CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWindowsGui -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "J") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $wInit = if (-not $global:CrtWatchDir) { $sess.CurrentDir } else { "" }; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WATCHER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWatcher -InitDir $wInit -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "C" -and $sess.Box.SelectedText) { $stx = $sess.Box.SelectedText; $global:LastSeenWinClip = $stx; Add-CrtClipItem -Text $stx -Source "CRT" -Sess $sess }; if ($e.Control -and -not $e.Alt -and $e.KeyCode -eq "I") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSystemMonitor -OwnerSession $sess; return }; if ($e.KeyCode -eq "F1") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HELP CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHelp -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] miniMONITORIS CRT EASTER EGG ELINDULT" -HexColor "#D98A00"; Show-MiniMonitoris -OwnerSession $sess; return }
        if ($sender.SelectionStart -lt $sess.PromptStartIndex) { $sender.SelectionStart = $sender.TextLength }
        if (($e.KeyCode -eq [System.Windows.Forms.Keys]::Back -or $e.KeyCode -eq [System.Windows.Forms.Keys]::Left) -and $sender.SelectionStart -le $sess.PromptStartIndex) {
            $e.SuppressKeyPress = $true; return
        }
        if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Home) {
            $e.SuppressKeyPress = $true; $sender.SelectionStart = $sess.PromptStartIndex; return
        }
                $lpHist = $sender.Text.LastIndexOf(">_: ")
                $pEndHist = if ($lpHist -ge 0) { $lpHist + 4 } else { $sess.PromptStartIndex }
                if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Up -and $sess.CmdHistory.Count -gt 0) {
                    $e.SuppressKeyPress = $true; $e.Handled = $true
                    if ($sess.HistoryIdx -eq $sess.CmdHistory.Count) { $sess.TempInput = if ($sender.TextLength -gt $pEndHist) { $sender.Text.Substring($pEndHist) } else { "" } }
                    if ($sess.HistoryIdx -gt 0) { $sess.HistoryIdx-- }
                    $sender.Select($pEndHist, $sender.TextLength - $pEndHist); $sender.SelectionColor = [System.Drawing.Color]::White; $sender.SelectedText = $sess.CmdHistory[$sess.HistoryIdx]; $sender.SelectionStart = $sender.TextLength; return
                }
                if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Down -and $sess.CmdHistory.Count -gt 0) {
                    $e.SuppressKeyPress = $true; $e.Handled = $true
                    if ($sess.HistoryIdx -lt $sess.CmdHistory.Count) { $sess.HistoryIdx++ }
                    $histStr = if ($sess.HistoryIdx -lt $sess.CmdHistory.Count) { $sess.CmdHistory[$sess.HistoryIdx] } else { $sess.TempInput }
                    $sender.Select($pEndHist, $sender.TextLength - $pEndHist); $sender.SelectionColor = [System.Drawing.Color]::White; $sender.SelectedText = $histStr; $sender.SelectionStart = $sender.TextLength; return
                }
        if ($global:PalForcedCmd -or $e.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
            $e.SuppressKeyPress = $true
            $lp = $sender.Text.LastIndexOf(">_: "); $realStart = if ($lp -ge 0) { $lp + 4 } else { $sess.PromptStartIndex }; $cmd = if ($global:PalForcedCmd) { $tmp = $global:PalForcedCmd; $global:PalForcedCmd = $null; $tmp } elseif ($sender.TextLength -gt $realStart) { $sender.Text.Substring($realStart).Trim() } else { "" }
                if (-not [string]::IsNullOrWhiteSpace($cmd)) { if ($sess.CmdHistory.Count -eq 0 -or $sess.CmdHistory[$sess.CmdHistory.Count - 1] -ne $cmd) { [void]$sess.CmdHistory.Add($cmd) }; $sess.HistoryIdx = $sess.CmdHistory.Count; $sess.TempInput = "" }; if ([string]::IsNullOrWhiteSpace($cmd)) { $sender.SelectionStart = $sender.TextLength; $sender.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $sender.AppendText([Environment]::NewLine + ">_: "); $sender.SelectionColor = [System.Drawing.Color]::White; $sess.PromptStartIndex = $sender.TextLength; $sender.SelectionStart = $sender.TextLength; $sender.ScrollToCaret(); return }
                $firstWord = ($cmd -split '\s+', 2)[0]
                if ($script:AliasesMap.ContainsKey($firstWord)) {
                    $restArgs = if ($cmd.Length -gt $firstWord.Length) { $cmd.Substring($firstWord.Length) } else { "" }
                    $cmd = $script:AliasesMap[$firstWord] + $restArgs
                    $aliasBanner = " [ALIAS] $firstWord -> $cmd"
                }
                $firstWord = [string](($cmd -split '\s+', 2)[0])
                if ($script:AliasesMap.ContainsKey($firstWord)) {
                    $restArgs = if ($cmd.Length -gt $firstWord.Length) { $cmd.Substring($firstWord.Length) } else { "" }
                    $cmd = $script:AliasesMap[$firstWord] + $restArgs
                    $aliasBanner = " [ALIAS] $firstWord -> $cmd"
                }
                                                                                if ($cmd -match '^(?:history|hist)$') { Show-CrtCommandPalette -OwnerSession $sess; return }
                if ($cmd -match '^calc$') { if (-not (Get-SessionCalcForm -TargetSess $sess)) { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCIENTIFIC CALC ELINDULT" -HexColor "#D98A00" }; Show-CrtEngineerCalc -OwnerSession $sess; return }
                if ($cmd -match '^(?:proc|top)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PROCESS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtProcessManager -OwnerSession $sess; return }
                if ($cmd -match '^(?:clip|clipboard)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR CLIPBOARD CRT ELINDULT" -HexColor "#D98A00"; Show-CrtClipboard -OwnerSession $sess; return }; if ($cmd -match '^(?:bm|bookmarks)\s+add(?:\s+(.*))?$') { $bName = if ($Matches[1]) { $Matches[1].Trim('"', "'", " ") } else { "" }; $bPath = if ($sess.CurrentDir) { $sess.CurrentDir } else { (Get-Location).Path }; Add-CrtBookmark -Name $bName -Path $bPath; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Könyvjelző mentve: [$($global:CrtBookmarks[0].Name)] -> $bPath" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:bm|bookmarks)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR BOOKMARKS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtBookmarks -OwnerSession $sess; return }; if ($cmd -match '^(?:net|netstat|ports)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR NET CRT ELINDULT" -HexColor "#D98A00"; Show-CrtNetMonitor -OwnerSession $sess; return }; if ($cmd -match '^(?:snip|snippets)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SNIPPETS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSnippets -OwnerSession $sess; return }; if ($cmd -match '^(?:logs|logview)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR LOGS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtLogs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "G") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WINDOWS GUI CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWindowsGui -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "J") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $wInit = if (-not $global:CrtWatchDir) { $sess.CurrentDir } else { "" }; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WATCHER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWatcher -InitDir $wInit -OwnerSession $sess; return }; if ($cmd -match '^kill$') { $script:ForceExitMonitor = $true; $null = $form.BeginInvoke([Action]{ $form.Close() }); return }; if ($cmd -match '^exit$') { $pool = @($script:OpenEditors | Where-Object { $_ -and -not $_.IsDisposed -and $_.Owner -eq $form -and $_.Controls.Count -gt 0 }); $extraInfo = if ($pool.Count -gt 0) { $nStr = (@($pool | ForEach-Object { $lbl = $( $at = "$($_.Text) " + (($_.Controls | ForEach-Object { $_.Text }) -join " "); if ($at -match 'WORLD CLOCK CRT') { 'clock' } elseif ($at -match 'SMTP MAIL CRT') { 'mail' } elseif ($at -match 'PASSWORD GENERATOR CRT') { 'pass' } elseif ($at -match 'SYSTEM REPORT CRT') { 'report' } elseif ($at -match 'REGEX LAB CRT') { 'regex' } elseif ($at -match 'TEXT DIFF CRT') { 'diff' } elseif ($at -match 'DATA INSPECTOR CRT') { 'data' } elseif ($at -match 'HASH & ENCODE CRT') { 'hash' } elseif ($at -match 'SCHEDULER CRT') { 'sched' } elseif ($at -match 'ALIAS CRT') { 'alias' } elseif ($at -match 'ENV & REG CRT') { 'env' } elseif ($at -match 'JOBS CRT') { 'jobs' } elseif ($at -match 'WINDOWS GUI') { 'win' } elseif ($at -match 'WATCHER CRT') { 'watch' } elseif ($at -match 'LOGS CRT') { 'logs' } elseif ($at -match 'SNIPPETS CRT') { 'snippets' } elseif ($at -match 'NET CRT') { 'net' } elseif ($at -match 'BOOKMARKS CRT') { 'bookmarks' } elseif ($at -match 'CLIPBOARD CRT') { 'clipboard' } elseif ($at -match 'COMMAND PALETTE') { 'paletta' } elseif ($at -match 'HELP CRT') { 'help' } elseif ($at -match 'SYSTEM CRT') { 'sys' } elseif ($at -match 'SCIENTIFIC CALC') { 'calc' } elseif ($at -match 'PROCESS CRT') { 'proc' } elseif ($at -match 'COMMANDER CRT') { 'mc' } elseif ($at -match 'miniMONITORIS') { 'miniMONITORIS' } elseif ($at -match 'SZERKESZT') { 'edit' } else { 'view' } ); $lbl }) | Group-Object | ForEach-Object { if ($_.Count -gt 1) { "$($_.Name) ($($_.Count) db)" } else { $_.Name } }) -join ', '; "`r`n$(T 'OpenCrtWins') ($($pool.Count)): --[ $nStr ]--" } else { "" }; $okExit = Show-CrtConfirmDialog -TitleText (T "SafeExitTitle") -BodyText "$(T 'SafeExitAsk') ($($script:Sessions.Count) tabs)?$extraInfo"; if ($okExit) { $script:ForceExitMonitor = $true; $null = $form.BeginInvoke([Action]{ $form.Close() }) } else { $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text (T "ExitAborted") -HexColor "#D98A00"; Write-SessionPrompt -Session $sess }; return }; if ($cmd -match '^quit$') { if ($script:Sessions.Count -gt 1) { $curIdx = $script:Sessions.IndexOf($sess); $prevIdx = if ($curIdx -gt 0) { $curIdx - 1 } else { 1 }; $targetPrev = $script:Sessions[$prevIdx]; $curEds = @($script:OpenEditors | Where-Object { $_ -and -not $_.IsDisposed -and $_.Tag -and $_.Tag.OwnerSess -and ($_.Tag.OwnerSess.Id -eq $sess.Id) }); if ($curEds.Count -gt 0) { $okQ = Show-CrtConfirmDialog -TitleText "[FIGYELMEZTETÉS — FÜL BEZÁRÁSA ($($curEds.Count) CRT ABLAK)]" -BodyText "Ezen a mappafülön nyitva van $($curEds.Count) db CRT ablak.`r`nBezárod a fület a hozzá tartozó CRT ablakokkal együtt?"; if (-not $okQ) { $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [INFO] Fülbezárás megszakítva." -HexColor "#D98A00"; Write-SessionPrompt -Session $sess; return }; foreach ($ce in $curEds) { try { $ce.Close() } catch {} } }; $sess.Timer.Stop(); $tabsFlow.Controls.Remove($sess.TabButton); $workspaceHost.Controls.Remove($sess.Box); [void]$script:Sessions.Remove($sess); Switch-ToSession $targetPrev; $prevPops = @($script:OpenEditors | Where-Object { $_ -and -not $_.IsDisposed -and $_.Tag -and $_.Tag.OwnerSess -and ($_.Tag.OwnerSess.Id -eq $targetPrev.Id) }); if ($prevPops.Count -gt 0) { $topPop = $prevPops[$prevPops.Count - 1]; if (-not $topPop.Visible) { $topPop.Show($form) }; $topPop.BringToFront(); $topPop.Activate(); $topPop.Focus() | Out-Null }; return }; $null = $form.BeginInvoke([Action]{ $form.Close() }); return }; if ($cmd -match '^watch(?:\s+(.*))?$') { $wArg = if ($Matches[1]) { $Matches[1].Trim('"', "'", " ") } else { if (-not $global:CrtWatchDir) { $sess.CurrentDir } else { "" } }; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WATCHER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWatcher -InitDir $wArg -OwnerSession $sess; return }; if ($cmd -match '^lang(?:\s+(en|hu))?$') { if ($Matches[1]) { $global:CrtLang = $Matches[1].ToUpper() } else { $global:CrtLang = if ($global:CrtLang -eq "EN") { "HU" } else { "EN" } }; Save-CrtLang; if ($script:ApplyUiLanguage) { & $script:ApplyUiLanguage }; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Active UI Language / Aktív nyelv: $global:CrtLang (lang.json)" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^bg\s+(.+)$') { $bgCmd = $Matches[1].Trim(); $jb = Start-CrtBgJob -CommandText $bgCmd -OwnerSession $sess; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Background Job #$($jb.Id) started / elindítva: $bgCmd" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:jobs|bg)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:env|reg)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^alias\s+add\s+([^\s=]+)\s*=?\s*(.+)$') { $ak = $Matches[1].Trim(); $av = $Matches[2].Trim(); $global:CrtAliases[$ak] = $av; Save-CrtAliases; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Alias saved / mentve: [$ak] --> $av" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:alias|aliases)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; $firstTok = ($cmd -split '\s+', 2)[0]; if ($global:CrtAliases.ContainsKey($firstTok)) { $restTok = if ($cmd -match '^\S+\s+(.+)$') { " " + $Matches[1] } else { "" }; $cmd = $global:CrtAliases[$firstTok] + $restTok }; if ($cmd -match '^sched\s+(\d+)\s+(.+)$') { $scSec = [int]$Matches[1]; $scCmd = $Matches[2].Trim(); $stObj = Add-CrtTimerTask -IntervalSec $scSec -CommandText $scCmd -OwnerSession $sess; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] CRT Timer #$($stObj.Id) scheduled every $($stObj.Sec)s: $scCmd" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:sched|tasks)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:hash|encode|b64)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:data|json|xml)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:diff|compare)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:regex|rx)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:report|about|ver)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:pass|pwd|passwd)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:mail|email|smtp)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:matrix|screensaver|saver|crt)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:clock|worldclock|tz|time)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT (Tab = Analog / 7-Segment / Flip-Dot)" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:win|gui)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WINDOWS GUI CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWindowsGui -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "J") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:sys|sysinfo)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSystemMonitor -OwnerSession $sess; return }
                if ($cmd -match '^(?:help|\?)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HELP CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHelp -OwnerSession $sess; return }
                if ($cmd -match '^(?:mc|commander)(?:\s+(.*))?$') { $ncArg = if ($cmd.Length -gt 2 -and $cmd -match '\s+') { ($cmd -replace '^(?:mc|commander)\s+', '').Trim('"', "'", " ") } else { $sess.CurrentDir }; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR COMMANDER CRT ELINDULT [$ncArg]" -HexColor "#D98A00"; Show-CrtCommander -StartDir $ncArg -OwnerSession $sess; return }
                if ($cmd -match '^export(?:\s+(.*))?$') {
                    $expArg = if ($cmd.Length -gt 6) { $cmd.Substring(6).Trim('"', "'", " ") } else { "" }
                    $sender.AppendText([Environment]::NewLine)
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    if ($expArg -eq "clip") {
                        [System.Windows.Forms.Clipboard]::SetText($sess.Box.Text)
                        Write-SessionLog -Session $sess -Text " [OK] Az aktív munkamenet teljes tartalma a vágólapra másolva ($($sess.Box.TextLength) karakter)." -HexColor "#52A866"
                    } else {
                        $logsDir = (Join-Path $ScriptDir "Logs")
                        if (-not (Test-Path $logsDir)) { New-Item -ItemType Directory -Path $logsDir -Force | Out-Null }
                        $safeTab = ($sess.TabButton.Text -replace '[^a-zA-Z0-9_-]', '')
                        if ([string]::IsNullOrWhiteSpace($safeTab)) { $safeTab = "Session" }
                        $defaultName = "Monitor_Log_$((Get-Date).ToString('yyyyMMdd_HHmmss'))_$safeTab.log"
                        $targetExp = if ([string]::IsNullOrWhiteSpace($expArg)) { Join-Path $logsDir $defaultName } elseif ([System.IO.Path]::IsPathRooted($expArg)) { $expArg } else { Join-Path $logsDir $expArg }
                        [System.IO.File]::WriteAllText($targetExp, $sess.Box.Text, (New-Object System.Text.UTF8Encoding($true)))
                        Write-SessionLog -Session $sess -Text " [OK] Munkamenet-napló exportálva: $targetExp" -HexColor "#52A866"
                    }
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^(edit|view)\s+(.+)$') {
                    $evParts = $cmd -split '\s+', 2; $evMode = ([string]($evParts | Select-Object -First 1)).ToLower()
                    $rawTarget = ([string]($evParts | Select-Object -Last 1)).Trim('"', "'", " ")
                    $fullTarget = if ([System.IO.Path]::IsPathRooted($rawTarget)) { $rawTarget } else { Join-Path $sess.CurrentDir $rawTarget }
                    $sender.AppendText([Environment]::NewLine)
                    if ($evMode -eq "view" -and -not (Test-Path $fullTarget)) {
                        Write-SessionLog -Session $sess -Text " [HIBA] A megadott fájl nem található: $fullTarget" -HexColor "#FF6B6B"
                    } else {
                        Show-CrtFileEditor -FilePath $fullTarget -ReadOnly ($evMode -eq "view")
                        
                    }
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^(?:sys|sysinfo|diag)$') {
                    $sender.AppendText([Environment]::NewLine)
                    Show-SystemDiagnostics -Sess $sess
                    Write-SessionPrompt -Session $sess; return
                }
                                                                                if ($cmd -match '^(?:history|hist)$') { Show-CrtCommandPalette -OwnerSession $sess; return }
                if ($cmd -match '^calc$') { if (-not (Get-SessionCalcForm -TargetSess $sess)) { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCIENTIFIC CALC ELINDULT" -HexColor "#D98A00" }; Show-CrtEngineerCalc -OwnerSession $sess; return }
                if ($cmd -match '^(?:proc|top)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PROCESS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtProcessManager -OwnerSession $sess; return }
                if ($cmd -match '^(?:clip|clipboard)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR CLIPBOARD CRT ELINDULT" -HexColor "#D98A00"; Show-CrtClipboard -OwnerSession $sess; return }; if ($cmd -match '^(?:bm|bookmarks)\s+add(?:\s+(.*))?$') { $bName = if ($Matches[1]) { $Matches[1].Trim('"', "'", " ") } else { "" }; $bPath = if ($sess.CurrentDir) { $sess.CurrentDir } else { (Get-Location).Path }; Add-CrtBookmark -Name $bName -Path $bPath; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Könyvjelző mentve: [$($global:CrtBookmarks[0].Name)] -> $bPath" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:bm|bookmarks)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR BOOKMARKS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtBookmarks -OwnerSession $sess; return }; if ($cmd -match '^(?:net|netstat|ports)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR NET CRT ELINDULT" -HexColor "#D98A00"; Show-CrtNetMonitor -OwnerSession $sess; return }; if ($cmd -match '^(?:snip|snippets)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SNIPPETS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSnippets -OwnerSession $sess; return }; if ($cmd -match '^(?:logs|logview)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR LOGS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtLogs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "G") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WINDOWS GUI CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWindowsGui -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "J") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $wInit = if (-not $global:CrtWatchDir) { $sess.CurrentDir } else { "" }; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WATCHER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWatcher -InitDir $wInit -OwnerSession $sess; return }; if ($cmd -match '^kill$') { $script:ForceExitMonitor = $true; $null = $form.BeginInvoke([Action]{ $form.Close() }); return }; if ($cmd -match '^exit$') { $pool = @($script:OpenEditors | Where-Object { $_ -and -not $_.IsDisposed -and $_.Owner -eq $form -and $_.Controls.Count -gt 0 }); $extraInfo = if ($pool.Count -gt 0) { $nStr = (@($pool | ForEach-Object { $lbl = $( $at = "$($_.Text) " + (($_.Controls | ForEach-Object { $_.Text }) -join " "); if ($at -match 'WORLD CLOCK CRT') { 'clock' } elseif ($at -match 'SMTP MAIL CRT') { 'mail' } elseif ($at -match 'PASSWORD GENERATOR CRT') { 'pass' } elseif ($at -match 'SYSTEM REPORT CRT') { 'report' } elseif ($at -match 'REGEX LAB CRT') { 'regex' } elseif ($at -match 'TEXT DIFF CRT') { 'diff' } elseif ($at -match 'DATA INSPECTOR CRT') { 'data' } elseif ($at -match 'HASH & ENCODE CRT') { 'hash' } elseif ($at -match 'SCHEDULER CRT') { 'sched' } elseif ($at -match 'ALIAS CRT') { 'alias' } elseif ($at -match 'ENV & REG CRT') { 'env' } elseif ($at -match 'JOBS CRT') { 'jobs' } elseif ($at -match 'WINDOWS GUI') { 'win' } elseif ($at -match 'WATCHER CRT') { 'watch' } elseif ($at -match 'LOGS CRT') { 'logs' } elseif ($at -match 'SNIPPETS CRT') { 'snippets' } elseif ($at -match 'NET CRT') { 'net' } elseif ($at -match 'BOOKMARKS CRT') { 'bookmarks' } elseif ($at -match 'CLIPBOARD CRT') { 'clipboard' } elseif ($at -match 'COMMAND PALETTE') { 'paletta' } elseif ($at -match 'HELP CRT') { 'help' } elseif ($at -match 'SYSTEM CRT') { 'sys' } elseif ($at -match 'SCIENTIFIC CALC') { 'calc' } elseif ($at -match 'PROCESS CRT') { 'proc' } elseif ($at -match 'COMMANDER CRT') { 'mc' } elseif ($at -match 'miniMONITORIS') { 'miniMONITORIS' } elseif ($at -match 'SZERKESZT') { 'edit' } else { 'view' } ); $lbl }) | Group-Object | ForEach-Object { if ($_.Count -gt 1) { "$($_.Name) ($($_.Count) db)" } else { $_.Name } }) -join ', '; "`r`n$(T 'OpenCrtWins') ($($pool.Count)): --[ $nStr ]--" } else { "" }; $okExit = Show-CrtConfirmDialog -TitleText (T "SafeExitTitle") -BodyText "$(T 'SafeExitAsk') ($($script:Sessions.Count) tabs)?$extraInfo"; if ($okExit) { $script:ForceExitMonitor = $true; $null = $form.BeginInvoke([Action]{ $form.Close() }) } else { $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text (T "ExitAborted") -HexColor "#D98A00"; Write-SessionPrompt -Session $sess }; return }; if ($cmd -match '^quit$') { if ($script:Sessions.Count -gt 1) { $curIdx = $script:Sessions.IndexOf($sess); $prevIdx = if ($curIdx -gt 0) { $curIdx - 1 } else { 1 }; $targetPrev = $script:Sessions[$prevIdx]; $curEds = @($script:OpenEditors | Where-Object { $_ -and -not $_.IsDisposed -and $_.Tag -and $_.Tag.OwnerSess -and ($_.Tag.OwnerSess.Id -eq $sess.Id) }); if ($curEds.Count -gt 0) { $okQ = Show-CrtConfirmDialog -TitleText "[FIGYELMEZTETÉS — FÜL BEZÁRÁSA ($($curEds.Count) CRT ABLAK)]" -BodyText "Ezen a mappafülön nyitva van $($curEds.Count) db CRT ablak.`r`nBezárod a fület a hozzá tartozó CRT ablakokkal együtt?"; if (-not $okQ) { $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [INFO] Fülbezárás megszakítva." -HexColor "#D98A00"; Write-SessionPrompt -Session $sess; return }; foreach ($ce in $curEds) { try { $ce.Close() } catch {} } }; $sess.Timer.Stop(); $tabsFlow.Controls.Remove($sess.TabButton); $workspaceHost.Controls.Remove($sess.Box); [void]$script:Sessions.Remove($sess); Switch-ToSession $targetPrev; $prevPops = @($script:OpenEditors | Where-Object { $_ -and -not $_.IsDisposed -and $_.Tag -and $_.Tag.OwnerSess -and ($_.Tag.OwnerSess.Id -eq $targetPrev.Id) }); if ($prevPops.Count -gt 0) { $topPop = $prevPops[$prevPops.Count - 1]; if (-not $topPop.Visible) { $topPop.Show($form) }; $topPop.BringToFront(); $topPop.Activate(); $topPop.Focus() | Out-Null }; return }; $null = $form.BeginInvoke([Action]{ $form.Close() }); return }; if ($cmd -match '^watch(?:\s+(.*))?$') { $wArg = if ($Matches[1]) { $Matches[1].Trim('"', "'", " ") } else { if (-not $global:CrtWatchDir) { $sess.CurrentDir } else { "" } }; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WATCHER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWatcher -InitDir $wArg -OwnerSession $sess; return }; if ($cmd -match '^lang(?:\s+(en|hu))?$') { if ($Matches[1]) { $global:CrtLang = $Matches[1].ToUpper() } else { $global:CrtLang = if ($global:CrtLang -eq "EN") { "HU" } else { "EN" } }; Save-CrtLang; if ($script:ApplyUiLanguage) { & $script:ApplyUiLanguage }; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Active UI Language / Aktív nyelv: $global:CrtLang (lang.json)" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^bg\s+(.+)$') { $bgCmd = $Matches[1].Trim(); $jb = Start-CrtBgJob -CommandText $bgCmd -OwnerSession $sess; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Background Job #$($jb.Id) started / elindítva: $bgCmd" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:jobs|bg)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:env|reg)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^alias\s+add\s+([^\s=]+)\s*=?\s*(.+)$') { $ak = $Matches[1].Trim(); $av = $Matches[2].Trim(); $global:CrtAliases[$ak] = $av; Save-CrtAliases; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] Alias saved / mentve: [$ak] --> $av" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:alias|aliases)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; $firstTok = ($cmd -split '\s+', 2)[0]; if ($global:CrtAliases.ContainsKey($firstTok)) { $restTok = if ($cmd -match '^\S+\s+(.+)$') { " " + $Matches[1] } else { "" }; $cmd = $global:CrtAliases[$firstTok] + $restTok }; if ($cmd -match '^sched\s+(\d+)\s+(.+)$') { $scSec = [int]$Matches[1]; $scCmd = $Matches[2].Trim(); $stObj = Add-CrtTimerTask -IntervalSec $scSec -CommandText $scCmd -OwnerSession $sess; $sess.Box.AppendText([Environment]::NewLine); Write-SessionLog -Session $sess -Text " [OK] CRT Timer #$($stObj.Id) scheduled every $($stObj.Sec)s: $scCmd" -HexColor "#52A866"; Write-SessionPrompt -Session $sess; return }; if ($cmd -match '^(?:sched|tasks)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:hash|encode|b64)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:data|json|xml)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:diff|compare)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:regex|rx)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:report|about|ver)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:pass|pwd|passwd)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:mail|email|smtp)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:matrix|screensaver|saver|crt)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:clock|worldclock|tz|time)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT (Tab = Analog / 7-Segment / Flip-Dot)" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:win|gui)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WINDOWS GUI CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWindowsGui -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "J") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR JOBS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtJobs -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ENV & REG CRT ELINDULT" -HexColor "#D98A00"; Show-CrtEnvReg -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "A") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR ALIAS CRT ELINDULT" -HexColor "#D98A00"; Show-CrtAliases -OwnerSession $sess; return }; if ($e.Control -and -not $e.Shift -and -not $e.Alt -and $e.KeyCode -eq "T") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SCHEDULER CRT ELINDULT" -HexColor "#D98A00"; Show-CrtScheduler -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "H") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HASH & ENCODE CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHashEncode -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "D") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR DATA INSPECTOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDataInspector -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "M") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR TEXT DIFF CRT ELINDULT" -HexColor "#D98A00"; Show-CrtDiff -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "X") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR REGEX LAB CRT ELINDULT" -HexColor "#D98A00"; Show-CrtRegexLab -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "R") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM REPORT CRT ELINDULT" -HexColor "#D98A00"; Show-CrtReport -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "P") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR PASSWORD GENERATOR CRT ELINDULT" -HexColor "#D98A00"; Show-CrtPasswordGen -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "E") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SMTP MAIL CRT ELINDULT" -HexColor "#D98A00"; Show-CrtMailSender -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "S") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR RETRO CRT SCREENSAVER ELINDULT (Space = Módváltás | Esc = Kilépés)" -HexColor "#D98A00"; Show-CrtScreensaver -OwnerSession $sess; return }; if ($e.Control -and $e.Alt -and -not $e.Shift -and $e.KeyCode -eq "W") { $e.Handled = $true; $e.SuppressKeyPress = $true; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR WORLD CLOCK CRT ELINDULT" -HexColor "#D98A00"; Show-CrtWorldClock -OwnerSession $sess; return }; if ($cmd -match '^(?:sys|sysinfo)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR SYSTEM CRT ELINDULT" -HexColor "#D98A00"; Show-CrtSystemMonitor -OwnerSession $sess; return }
                if ($cmd -match '^(?:help|\?)$') { $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR HELP CRT ELINDULT" -HexColor "#D98A00"; Show-CrtHelp -OwnerSession $sess; return }
                if ($cmd -match '^(?:mc|commander)(?:\s+(.*))?$') { $ncArg = if ($cmd.Length -gt 2 -and $cmd -match '\s+') { ($cmd -replace '^(?:mc|commander)\s+', '').Trim('"', "'", " ") } else { $sess.CurrentDir }; $sess.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $sess -Text " [$tsStart] MONITOR COMMANDER CRT ELINDULT [$ncArg]" -HexColor "#D98A00"; Show-CrtCommander -StartDir $ncArg -OwnerSession $sess; return }
                if ($cmd -match '^export(?:\s+(.*))?$') {
                    $expArg = if ($cmd.Length -gt 6) { $cmd.Substring(6).Trim('"', "'", " ") } else { "" }
                    $sender.AppendText([Environment]::NewLine)
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    if ($expArg -eq "clip") {
                        [System.Windows.Forms.Clipboard]::SetText($sess.Box.Text)
                        Write-SessionLog -Session $sess -Text " [OK] Az aktív munkamenet teljes tartalma a vágólapra másolva ($($sess.Box.TextLength) karakter)." -HexColor "#52A866"
                    } else {
                        $logsDir = (Join-Path $ScriptDir "Logs")
                        if (-not (Test-Path $logsDir)) { New-Item -ItemType Directory -Path $logsDir -Force | Out-Null }
                        $safeTab = ($sess.TabButton.Text -replace '[^a-zA-Z0-9_-]', '')
                        if ([string]::IsNullOrWhiteSpace($safeTab)) { $safeTab = "Session" }
                        $defaultName = "Monitor_Log_$((Get-Date).ToString('yyyyMMdd_HHmmss'))_$safeTab.log"
                        $targetExp = if ([string]::IsNullOrWhiteSpace($expArg)) { Join-Path $logsDir $defaultName } elseif ([System.IO.Path]::IsPathRooted($expArg)) { $expArg } else { Join-Path $logsDir $expArg }
                        [System.IO.File]::WriteAllText($targetExp, $sess.Box.Text, (New-Object System.Text.UTF8Encoding($true)))
                        Write-SessionLog -Session $sess -Text " [OK] Munkamenet-napló exportálva: $targetExp" -HexColor "#52A866"
                    }
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^(edit|view)\s+(.+)$') {
                    $evParts = $cmd -split '\s+', 2; $evMode = ([string]($evParts | Select-Object -First 1)).ToLower()
                    $rawTarget = ([string]($evParts | Select-Object -Last 1)).Trim('"', "'", " ")
                    $fullTarget = if ([System.IO.Path]::IsPathRooted($rawTarget)) { $rawTarget } else { Join-Path $sess.CurrentDir $rawTarget }
                    $sender.AppendText([Environment]::NewLine)
                    if ($evMode -eq "view" -and -not (Test-Path $fullTarget)) {
                        Write-SessionLog -Session $sess -Text " [HIBA] A megadott fájl nem található: $fullTarget" -HexColor "#FF6B6B"
                    } else {
                        Show-CrtFileEditor -FilePath $fullTarget -ReadOnly ($evMode -eq "view")
                        
                    }
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^(?:sys|sysinfo|diag)$') {
                    $sender.AppendText([Environment]::NewLine)
                    Show-SystemDiagnostics -Sess $sess
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^(?:help|sugo|súgó)$') {
                    $sender.AppendText([Environment]::NewLine)
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionLog -Session $sess -Text " [UNIQUE-POWERSHELL-MONITOR (v13) — BEÉPÍTETT PARANCSOK ÉS SÚGÓ]" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                    Write-SessionLog -Session $sess -Text "  export / export clip    Aktív fül mentése a Logs\ mappába vagy vágólapra" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  history / hist (Ctrl+R) Interaktív CRT parancstörténet és parancspaletta" -HexColor "#D98A00"`r`n                    Write-SessionLog -Session $sess -Text "  calc                    Mérnöki CRT Számológép (DEG/RAD, HEX/BIN, Memória)" -HexColor "#D98A00"`r`n                    Write-SessionLog -Session $sess -Text "  proc / top              Élő Monitor Process CRT folyamatkezelő (RAM/CPU/Leállítás)" -HexColor "#D98A00"`r`n                    Write-SessionLog -Session $sess -Text "  mc [útvonal]            Kétpaneles Monitor Commander CRT fájlkezelő (F3..F8)" -HexColor "#D98A00"`r`n                    Write-SessionLog -Session $sess -Text "  edit / view <fájl>      Beépített CRT szövegszerkesztő (Ctrl+S) / nézegető" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  sys                     Rendszer-telemetria, tárhely és TOP 5 folyamat
  watch / watch .         Élő fájl- és mappafigyelő indítása (fehér [W] jelző)" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  watch <útvonal>         Megadott mappa vagy fájl figyelése" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  watch status / stop     Figyelő állapotának lekérdezése / leállítása" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  inbox                   Külső üzenet- és kódcsatorna ($ScriptDir\inbox\) állapota" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  inbox run               Beérkezett .ps1 kódcsomag futtatása előnézetből" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  inbox auto on / off     Beérkező .ps1 csomagok azonnali futtatása KI/BE" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  alias                   Mentett gyorsparancsok (aliases.json) listázása" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  alias add <név> = <cmd> Új egyedi gyorsparancs rögzítése" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  alias del <név>         Meglévő gyorsparancs törlése" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "  rename <új név>         Aktív fül átnevezése (üresen: mappanév visszaállítása)" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                    Write-SessionLog -Session $sess -Text "  Billentyűk:  Fel/Le = Parancstörténet  |  Tab = Útvonal- és fájlkiegészítés" -HexColor "#8B949E"
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^rename(?:\s+(.*))?$') {
                    $newTabTitle = if ($Matches.ContainsKey(1)) { $Matches[1].Trim('"', "'", " ") } else { "" }
                    $sess.CustomTitle = $newTabTitle
                    Update-SessionTabLabel $sess
                    $sender.AppendText([Environment]::NewLine)
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    $shownTitle = if ([string]::IsNullOrWhiteSpace($newTabTitle)) { "(Automatikus mappanév visszaállítva)" } else { $newTabTitle }
                    Write-SessionLog -Session $sess -Text " [OK] Fül átnevezve: $shownTitle" -HexColor "#52A866"
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^alias(?:\s+(.*))?$') {
                    $aArg = if ($Matches.ContainsKey(1)) { $Matches.Trim() } else { "" }
                    $sender.AppendText([Environment]::NewLine)
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionLog -Session $sess -Text " [ALIAS GYORSPARANCSOK | $((Get-Date).ToString('HH:mm:ss'))] $cmd" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                    if ($aArg -match '^add\s+([^\s=]+)\s*=\s*(.+)$') {
                        $aName = $Matches.Trim(); $aCmd = $Matches.Trim()
                        $script:AliasesMap[$aName] = $aCmd; Save-MonitorAliases
                        Write-SessionLog -Session $sess -Text " [OK] Alias mentve: $aName  ->  $aCmd" -HexColor "#52A866"
                    } elseif ($aArg -match '^(?:del|rm|remove)\s+([^\s]+)$') {
                        $aName = $Matches.Trim()
                        if ($script:AliasesMap.ContainsKey($aName)) {
                            $script:AliasesMap.Remove($aName); Save-MonitorAliases
                            Write-SessionLog -Session $sess -Text " [OK] Alias törölve: $aName" -HexColor "#52A866"
                        } else { Write-SessionLog -Session $sess -Text " [HIBA] Nem található ilyen alias: $aName" -HexColor "#FF6B6B" }
                    } else {
                        Load-MonitorAliases
                        if ($script:AliasesMap.Count -eq 0) { Write-SessionLog -Session $sess -Text " Nincs mentett alias." -HexColor "#8B949E" }
                        else {
                            foreach ($k in ($script:AliasesMap.Keys | Sort-Object)) {
                                Write-SessionLog -Session $sess -Text ("  {0,-14} ->  {1}" -f $k, $script:AliasesMap[$k]) -HexColor "#D98A00"
                            }
                        }
                        Write-SessionLog -Session $sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                        Write-SessionLog -Session $sess -Text " Új: alias add <név> = <parancs>   |   Törlés: alias del <név>" -HexColor "#8B949E"
                    }
                    Write-SessionPrompt -Session $sess; return
                }
                if ($cmd -match '^inbox(?:\s+(.*))?$') {
                    $iArg = if ($Matches.ContainsKey(1)) { $Matches[1].Trim('"', "'", " ").ToLower() } else { "" }
                    $sender.AppendText([Environment]::NewLine)
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionLog -Session $sess -Text " [INBOX CSATORNA | $((Get-Date).ToString('HH:mm:ss'))] $cmd" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                    if ($iArg -eq "auto on") {
                        $script:InboxAutoRun = $true
                        Write-SessionLog -Session $sess -Text " [INBOX MÓD] Automatikus .ps1 végrehajtás: BEKAPCSOLVA" -HexColor "#D98A00"
                    } elseif ($iArg -eq "auto off") {
                        $script:InboxAutoRun = $false
                        Write-SessionLog -Session $sess -Text " [INBOX MÓD] Biztonsági előnézet (kézi futtatás): AKTÍV" -HexColor "#D98A00"
                    } elseif ($iArg -eq "run") {
                        if (-not [string]::IsNullOrEmpty($script:LastInboxScript) -and (Test-Path $script:LastInboxScript)) {
                            $codeToRun = [System.IO.File]::ReadAllText($script:LastInboxScript, [System.Text.Encoding]::UTF8)
                            Write-SessionLog -Session $sess -Text " [INBOX FUTTATÁS] $(Split-Path $script:LastInboxScript -Leaf)" -HexColor "#D98A00"
                            $cmd = $codeToRun.Trim(); $isInboxRun = $true
                        } else {
                            Write-SessionLog -Session $sess -Text " [INBOX INFO] Nincs futtatásra váró .ps1 csomag." -HexColor "#8B949E"
                        }
                    } else {
                        $modeTxt = if ($script:InboxAutoRun) { "AUTOMATIKUS FUTTATÁS" } else { "BIZTONSÁGI ELŐNÉZET (inbox run)" }
                        Write-SessionLog -Session $sess -Text " [INBOX Mappa]  $script:InboxDir" -HexColor "#D98A00"
                        Write-SessionLog -Session $sess -Text " [Aktív mód]    $modeTxt" -HexColor "#8B949E"
                    }
                    if (-not $isInboxRun) { Write-SessionPrompt -Session $sess; return }
                }
                if ($cmd -match '^watch(?:\s+(.*))?$') {
                    $wArg = if ($Matches.ContainsKey(1)) { $Matches[1].Trim('"', "'", " ") } else { "" }
                    $sender.AppendText([Environment]::NewLine)
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    Write-SessionLog -Session $sess -Text " [WATCH PARANCS | $((Get-Date).ToString('HH:mm:ss'))] $cmd" -HexColor "#D98A00"
                    Write-SessionLog -Session $sess -Text "--------------------------------------------------------------------------------" -HexColor "#484F58"
                    if ($wArg -eq "stop") {
                        if ($sess.Watcher) { $prevT = $sess.WatchTarget; Stop-SessionWatch $sess; Write-SessionLog -Session $sess -Text " [WATCH LEÁLLÍTVA] Megfigyelés befejezve: $prevT" -HexColor "#D98A00" }
                        else { Write-SessionLog -Session $sess -Text " [WATCH INFO] Jelenleg nem fut figyelés ezen a fülön." -HexColor "#8B949E" }
                    } elseif ($wArg -eq "status") {
                        if ($sess.Watcher) { Write-SessionLog -Session $sess -Text " [WATCH ÁLLAPOT] Aktív figyelés: $($sess.WatchTarget)" -HexColor "#D98A00" }
                        else { Write-SessionLog -Session $sess -Text " [WATCH ÁLLAPOT] Inaktív (indítás: watch . vagy watch <útvonal>)" -HexColor "#8B949E" }
                    } else { Start-SessionWatch -Sess $sess -RawTarget $wArg }
                    if (-not $isInboxRun) { Write-SessionPrompt -Session $sess; return }
                }
            $execTime = (Get-Date).ToString("HH:mm:ss")
            $sender.SelectionStart = $sender.TextLength
            $sender.SelectionColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
            $sender.AppendText("  [ENTER | $execTime]" + [Environment]::NewLine)

            if ($cmd -ne "") {
                    $firstWord = ($cmd -split '\s+', 2)[0]
                    if ($script:AliasesMap.ContainsKey($firstWord)) {
                        $restArgs = if ($cmd.Length -gt $firstWord.Length) { $cmd.Substring($firstWord.Length) } else { "" }
                        $expanded = $script:AliasesMap[$firstWord] + $restArgs
                    $aliasBanner = " [ALIAS] $firstWord -> $cmd"
                        $cmd = $expanded
                    }
                if ($cmd -eq "cls" -or $cmd -eq "clear") { $sender.Clear() }
                else {
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                    try {
                        Set-Location $sess.CurrentDir
                        $res = Invoke-Expression $cmd 2>&1 | Out-String
                        $newDir = (Get-Location).Path
                        if ($newDir -ne $sess.CurrentDir) {
                            if ($sess.NavHistory.Count -gt 0) { $sess.NavHistory[$sess.NavHistory.Count - 1].EndChar = $sender.TextLength }
                            $sess.CurrentDir = $newDir; $sess.CustomTitle = ""
                            [void]$sess.NavHistory.Add([PSCustomObject]@{ Time = (Get-Date).ToString("HH:mm:ss"); Dir = $newDir; StartChar = $sender.TextLength; EndChar = -1 })
                        }
                        if (-not [string]::IsNullOrWhiteSpace($res)) { Write-SessionLog -Session $sess -Text $res.TrimEnd() -HexColor "#D98A00" }
                        else { Write-SessionLog -Session $sess -Text "OK | Aktuális könyvtár: $($sess.CurrentDir)" -HexColor "#D98A00" }
                    } catch { Write-SessionLog -Session $sess -Text "[HIBA] $($_.Exception.Message)" -HexColor "#F85149" }
                    Write-SessionLog -Session $sess -Text "================================================================================" -HexColor "#484F58"
                }
            }
            Write-SessionPrompt -Session $sess
        }
        })

    [void]$sessionObj.NavHistory.Add([PSCustomObject]@{ Time = (Get-Date).ToString("HH:mm:ss"); Dir = $StartDir; StartChar = 0; EndChar = -1 })
    $sessionObj | Add-Member -NotePropertyName "RunPaletteCmd" -NotePropertyValue {
        param([string]$CmdText)
        $box.Focus() | Out-Null
        $form.BeginInvoke([Action]{ $box.Focus() | Out-Null; [System.Windows.Forms.SendKeys]::SendWait("{ENTER}") }) | Out-Null
    }.GetNewClosure() -Force
    [void]$script:Sessions.Add($sessionObj)
    $workspaceHost.Controls.Add($box)
    $tabsFlow.Controls.Remove($btnNewTab)
        $tabBtn.Add_Paint({
        param($sender, $e)
        $txt = $sender.Text
        if ($txt -match '^(\s*\[W\]\s*)(.*)$') {
            $wPart = $Matches[1]
            $restPart = $Matches[2]
            $g = $e.Graphics
            $g.Clear($sender.BackColor)
            $isInv = ($sender.BackColor -eq [System.Drawing.ColorTranslator]::FromHtml("#D98A00"))
            $mainColor = if ($isInv) { [System.Drawing.ColorTranslator]::FromHtml("#0D1117") } else { [System.Drawing.ColorTranslator]::FromHtml("#D98A00") }
            $flags = [System.Windows.Forms.TextFormatFlags]::NoPadding -bor [System.Windows.Forms.TextFormatFlags]::SingleLine -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter
            $wSize = [System.Windows.Forms.TextRenderer]::MeasureText($g, $wPart, $sender.Font, [System.Drawing.Size]::Empty, $flags)
            $rSize = [System.Windows.Forms.TextRenderer]::MeasureText($g, $restPart, $sender.Font, [System.Drawing.Size]::Empty, $flags)
            $totalW = $wSize.Width + $rSize.Width
            $startX = [int][Math]::Max(6, ($sender.Width - $totalW) / 2)
            $rectW = New-Object System.Drawing.Rectangle($startX, 0, $wSize.Width, $sender.Height)
            $rectR = New-Object System.Drawing.Rectangle(($startX + $wSize.Width), 0, $rSize.Width, $sender.Height)
            [System.Windows.Forms.TextRenderer]::DrawText($g, $wPart, $sender.Font, $rectW, [System.Drawing.Color]::White, $flags)
            [System.Windows.Forms.TextRenderer]::DrawText($g, $restPart, $sender.Font, $rectR, $mainColor, $flags); [System.Windows.Forms.ControlPaint]::DrawBorder($g, $sender.ClientRectangle, [System.Drawing.ColorTranslator]::FromHtml("#D98A00"), [System.Windows.Forms.ButtonBorderStyle]::Solid)
        }
    })
    $tabsFlow.Controls.Add($tabBtn)
    $tabsFlow.Controls.Add($btnNewTab)

    if (-not $SkipWelcome) {
        Write-SessionLog -Session $sessionObj -Text "================================================================================" -HexColor "#484F58"
        Write-SessionLog -Session $sessionObj -Text " MONITOR MUNKAMENET [$StartDir] ELINDULT" -HexColor "#D98A00"
        Write-SessionLog -Session $sessionObj -Text "================================================================================" -HexColor "#484F58"
        Write-SessionPrompt -Session $sessionObj
    }
    Switch-ToSession $sessionObj
    return $sessionObj
}
$btnNewTab.Add_Click({ New-MonitorSession -StartDir $ScriptDir })

function Load-SingleTabIntoSession($TargetSess, [string]$TabFolder, [string]$DisplaySavedAt) {
    $rtfFile = Join-Path $TabFolder "output.rtf"
    if (-not (Test-Path $rtfFile)) { return }
    $TargetSess.Box.Clear()
    $TargetSess.Box.LoadFile($rtfFile, [System.Windows.Forms.RichTextBoxStreamType]::RichText)
    if ([string]::IsNullOrWhiteSpace($TargetSess.Box.Text)) {
        Write-SessionLog -Session $TargetSess -Text "================================================================================" -HexColor "#484F58"
        Write-SessionLog -Session $TargetSess -Text " MONITOR MUNKAMENET [$($TargetSess.CurrentDir)] ELINDULT" -HexColor "#D98A00"
        Write-SessionLog -Session $TargetSess -Text "================================================================================" -HexColor "#484F58"
        Write-SessionPrompt -Session $TargetSess
    }
    $TargetSess.CustomTitle = ""

    $navFile = Join-Path $TabFolder "nav_history.json"
    if (Test-Path $navFile) {
        try {
            $navObj = Get-Content $navFile -Raw | ConvertFrom-Json
            if ($navObj.CurrentDir -and (Test-Path $navObj.CurrentDir)) {
                $TargetSess.CurrentDir = $navObj.CurrentDir
                Set-Location $TargetSess.CurrentDir
            }
            $TargetSess.NavHistory.Clear()
            foreach ($nh in $navObj.NavHistory) {
                [void]$TargetSess.NavHistory.Add([PSCustomObject]@{ Time = $nh.Time; Dir = $nh.Dir; StartChar = [int]$nh.StartChar; EndChar = [int]$nh.EndChar })
            }
        } catch {}
    }

    Write-SessionLog -Session $TargetSess -Text ([Environment]::NewLine + "================================================================================") -HexColor "#484F58"
    Write-SessionLog -Session $TargetSess -Text " [MUNKAMENET VISSZATÖLTVE] Mentés: $DisplaySavedAt | Mappa: $($TargetSess.CurrentDir)" -HexColor "#D98A00"
    Write-SessionLog -Session $TargetSess -Text "================================================================================" -HexColor "#484F58"
    Write-SessionPrompt -Session $TargetSess
}

function Load-SessionFromFolder([string]$FolderPath) {
    
    # Felesleges extra fülek bezárása visszatöltés előtt, hogy ne halmozódjanak fel
    while ($script:Sessions.Count -gt 1) {
        $extra = $script:Sessions[$script:Sessions.Count - 1]
        $extra.Timer.Stop()
        $tabsFlow.Controls.Remove($extra.TabButton)
        $workspaceHost.Controls.Remove($extra.Box)
        [void]$script:Sessions.Remove($extra)
    }
    $baseSess = $script:Sessions[0]
    Switch-ToSession $baseSess

    $parentDir = Split-Path $FolderPath -Parent
    $metaInParent = Join-Path $parentDir "session.json"
    $batchDir = if ((Split-Path $FolderPath -Leaf) -match '^Tab_\d+$' -and (Test-Path $metaInParent)) { $parentDir } else { $FolderPath }
    $metaFile = Join-Path $batchDir "session.json"
    $savedAt = if (Test-Path $metaFile) { (Get-Content $metaFile -Raw | ConvertFrom-Json).SavedAt } else { $batchDir }

    $tabDirs = @(Get-ChildItem -Path $batchDir -Directory -Filter "Tab_*" -ErrorAction SilentlyContinue | Sort-Object Name)
    if ($tabDirs.Count -gt 0) {
        Load-SingleTabIntoSession $baseSess $tabDirs.FullName $savedAt
        for ($t = 1; $t -lt $tabDirs.Count; $t++) {
            $newTabSess = New-MonitorSession -StartDir $ScriptDir -SkipWelcome
            Load-SingleTabIntoSession $newTabSess $tabDirs[$t].FullName $savedAt
        }
        Switch-ToSession $baseSess
    } else {
        Load-SingleTabIntoSession $baseSess $FolderPath $savedAt
    }
}
$script:IsSaved = $false
function Save-AllSessions {
    if ($script:IsSaved -or $script:Sessions.Count -eq 0) { return }
    $script:IsSaved = $true
    $now = Get-Date
    $monthFolder = Join-Path $SessionsRoot ($now.ToString("yyyy-MM"))
    $batchFolder = Join-Path $monthFolder ("Session_" + $now.ToString("yyyy-MM-dd_HH-mm-ss"))
    New-Item -ItemType Directory -Path $batchFolder -Force | Out-Null

    foreach ($s in $script:Sessions) {
        $sub = if ($script:Sessions.Count -gt 1) { Join-Path $batchFolder ("Tab_$($s.Index)") } else { $batchFolder }
        New-Item -ItemType Directory -Path $sub -Force | Out-Null
        $s.Box.SaveFile((Join-Path $sub "output.rtf"), [System.Windows.Forms.RichTextBoxStreamType]::RichText)
        [System.IO.File]::WriteAllText((Join-Path $sub "output.txt"), $s.Box.Text, (New-Object System.Text.UTF8Encoding($true)))
        $navData = [PSCustomObject]@{ CurrentDir = $s.CurrentDir; NavHistory = [array]$s.NavHistory }
        [System.IO.File]::WriteAllText((Join-Path $sub "nav_history.json"), ($navData | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($true)))
    }

    $firstTarget = if ($script:Sessions.Count -gt 1) { Join-Path $batchFolder "Tab_1" } else { $batchFolder }
    $meta = [PSCustomObject]@{ SavedAt = $now.ToString("yyyy-MM-dd HH:mm:ss"); SessionPath = $firstTarget; TabCount = $script:Sessions.Count }
    $metaJson = $meta | ConvertTo-Json -Depth 5
    $utf8Bom = New-Object System.Text.UTF8Encoding($true)
    [System.IO.File]::WriteAllText((Join-Path $batchFolder "session.json"), $metaJson, $utf8Bom)
    [System.IO.File]::WriteAllText($LatestPointer, $metaJson, $utf8Bom)
}

$btnRestoreLast.Add_Click({
    if (Test-Path $LatestPointer) {
        $latest = Get-Content $LatestPointer -Raw | ConvertFrom-Json
        if (Test-Path $latest.SessionPath) { Load-SessionFromFolder $latest.SessionPath }
    } else {
        Write-SessionLog -Session $script:CurrentSession -Text ([Environment]::NewLine + "[INFO] Még nincs korábbi mentett munkamenet.") -HexColor "#D98A00"
        Write-SessionPrompt -Session $script:CurrentSession
    }
})

function Update-SavedSlots {
    $st = $script:SavedState
    if (-not $st) { return }
    if ($st.SelectedIdx -lt $st.ViewOffset) { $st.ViewOffset = $st.SelectedIdx }
    if ($st.SelectedIdx -ge ($st.ViewOffset + $st.MaxSlots)) { $st.ViewOffset = $st.SelectedIdx - $st.MaxSlots + 1 }
    for ($s = 0; $s -lt $st.MaxSlots; $s++) {
        $itemIdx = $st.ViewOffset + $s
        $lbl = $st.SlotLabels[$s]
        if ($itemIdx -lt $st.Items.Count) {
            $entry = $st.Items[$itemIdx]
            $leafName = Split-Path $entry.SessionPath -Leaf
            $lbl.Text = " [$($itemIdx + 1)] [$($entry.SavedAt)]  $leafName ($($entry.TabCount) fül)"
            $lbl.Tag = $itemIdx; $lbl.Visible = $true
            if ($itemIdx -eq $st.SelectedIdx) {
                $lbl.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
                $lbl.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
            } else {
                $lbl.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
                $lbl.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
            }
        } else { $lbl.Visible = $false }
    }
}

function Invoke-SavedLoad {
    $st = $script:SavedState
    if (-not $st) { return }
    $targetPath = $st.Items[$st.SelectedIdx].SessionPath
    if ($script:ActiveScrollPopup) { $tmp = $script:ActiveScrollPopup; $script:ActiveScrollPopup = $null; $tmp.Close(); $tmp.Dispose() }
    Load-SessionFromFolder $targetPath
}
$btnBrowseSessions.Add_Click({
    if ($script:ActiveScrollPopup) { $script:ActiveScrollPopup.Close(); return }
    $sess = $script:CurrentSession
    if (-not $sess) { return }

    # Összes mentett munkamenet összegyűjtése legfrissebbtől visszafelé
    $allMetas = Get-ChildItem -Path $SessionsRoot -Filter "session.json" -Recurse -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
    $savedItems = New-Object System.Collections.ArrayList
    foreach ($mf in $allMetas) {
        try {
            $mObj = Get-Content $mf.FullName -Raw | ConvertFrom-Json
            if ($mObj.SessionPath -and (Test-Path $mObj.SessionPath)) {
                [void]$savedItems.Add([PSCustomObject]@{
                    SavedAt     = $mObj.SavedAt
                    SessionPath = $mObj.SessionPath
                    TabCount    = if ($mObj.TabCount) { $mObj.TabCount } else { 1 }
                })
            }
        } catch {}
    }

    if ($savedItems.Count -eq 0) {
        Write-SessionLog -Session $sess -Text ([Environment]::NewLine + "[INFO] Még nincs korábbi mentett munkamenet.") -HexColor "#D98A00"
        Write-SessionPrompt -Session $sess
        return
    }

    $maxSlots = 5
    $rowHeight = 28
    $winWidth = 660
    $winHeight = ($maxSlots * $rowHeight) + 56

    $popupForm = New-Object System.Windows.Forms.Form
    $popupForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $popupForm.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $popupForm.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $popupForm.Size = New-Object System.Drawing.Size($winWidth, $winHeight)
    $popupForm.ShowInTaskbar = $false
    $popupForm.KeyPreview = $true
    $dbProp = [System.Windows.Forms.Control].GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"NonPublic,Instance")
    $dbProp.SetValue($popupForm, $true, $null)
    $script:ActiveScrollPopup = $popupForm

    $btnScreen = $btnBrowseSessions.PointToScreen((New-Object System.Drawing.Point(0, $btnBrowseSessions.Height)))
    $popupForm.Location = New-Object System.Drawing.Point(($btnScreen.X + $btnBrowseSessions.Width - $winWidth), ($btnScreen.Y + 4))

    $lblEscClose = New-Object System.Windows.Forms.Label
    $lblEscClose.Text = "[Esc - KILEPES]"
    $lblEscClose.AutoSize = $true
    $lblEscClose.Location = New-Object System.Drawing.Point(20, 1)
    $lblEscClose.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEscClose.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $lblEscClose.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $lblEscClose.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEscClose.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEscClose.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $lblEscClose.Add_Click({ if ($script:ActiveScrollPopup) { $script:ActiveScrollPopup.Close() } })
    $popupForm.Controls.Add($lblEscClose)

    $script:UpHover = $false
    $script:DownHover = $false

    $popupForm.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
        $penOuter = New-Object System.Drawing.Pen($amber, 4)
        $penInner = New-Object System.Drawing.Pen($amber, 1)
        $brushAmber = New-Object System.Drawing.SolidBrush($amber)

        $w = $sender.Width; $h = $sender.Height
        $oL = 2; $oT = 9; $oR = $w - 2; $oB = $h - 12
        $iL = 7; $iT = 14; $iR = $w - 8; $iB = $h - 17

        $escStart = 15; $escEnd = 142
        $g.DrawLine($penOuter, 0, $oT, $escStart, $oT)
        $g.DrawLine($penOuter, $escEnd, $oT, $w, $oT)
        $g.DrawLine($penInner, $iL, $iT, $escStart, $iT)
        $g.DrawLine($penInner, $escEnd, $iT, $iR, $iT)

        $g.DrawLine($penOuter, $oL, $oT, $oL, $oB + 2)
        $g.DrawLine($penOuter, $oR, $oT, $oR, $oB + 2)
        $g.DrawLine($penInner, $iL, $iT, $iL, $iB)
        $g.DrawLine($penInner, $iR, $iT, $iR, $iB)

        $mX = [int]($w / 2)
        $uL = $mX - 42; $uT = $h - 20; $uR = $uL + 22; $uB = $uT + 16
        $dL = $mX + 20; $dT = $h - 20; $dR = $dL + 22; $dB = $dT + 16

        $g1S = $uL - 8; $g1E = $uR + 8
        $g2S = $dL - 8; $g2E = $dR + 8
        $g.DrawLine($penOuter, 0, $oB, $g1S, $oB)
        $g.DrawLine($penInner, $iL, $iB, $g1S, $iB)
        $g.DrawLine($penOuter, $g1E, $oB, $g2S, $oB)
        $g.DrawLine($penInner, $g1E, $iB, $g2S, $iB)
        $g.DrawLine($penOuter, $g2E, $oB, $w, $oB)
        $g.DrawLine($penInner, $g2E, $iB, $iR, $iB)

        $upPts = [System.Drawing.Point[]]@(
            (New-Object System.Drawing.Point(($uL + 11), ($uT + 2))),
            (New-Object System.Drawing.Point(($uL + 3),  ($uB - 2))),
            (New-Object System.Drawing.Point(($uR - 3),  ($uB - 2)))
        )
        if ($script:UpHover) { $g.FillPolygon($brushAmber, $upPts) } else { $g.DrawPolygon($penInner, $upPts) }

        $downPts = [System.Drawing.Point[]]@(
            (New-Object System.Drawing.Point(($dL + 3),  ($dT + 2))),
            (New-Object System.Drawing.Point(($dR - 3),  ($dT + 2))),
            (New-Object System.Drawing.Point(($dL + 11), ($dB - 2)))
        )
        if ($script:DownHover) { $g.FillPolygon($brushAmber, $downPts) } else { $g.DrawPolygon($penInner, $downPts) }
        $penOuter.Dispose(); $penInner.Dispose(); $brushAmber.Dispose()
    })
    $slotsHost = New-Object System.Windows.Forms.Panel
    $slotsHost.Location = New-Object System.Drawing.Point(14, 28)
    $slotsHost.Size = New-Object System.Drawing.Size(($winWidth - 28), ($maxSlots * $rowHeight))
    $slotsHost.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $popupForm.Controls.Add($slotsHost)

    $slotLabels = New-Object System.Collections.ArrayList
    for ($s = 0; $s -lt $maxSlots; $s++) {
        $rowLbl = New-Object System.Windows.Forms.Label
        $rowLbl.Location = New-Object System.Drawing.Point(0, ($s * $rowHeight))
        $rowLbl.Size = New-Object System.Drawing.Size(($winWidth - 28), $rowHeight)
        $rowLbl.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
        $rowLbl.Font = New-Object System.Drawing.Font("Consolas", 10.5, [System.Drawing.FontStyle]::Bold)
        $rowLbl.Cursor = [System.Windows.Forms.Cursors]::Hand
        $rowLbl.Add_MouseEnter({ $script:SavedState.SelectedIdx = [int]$this.Tag; Update-SavedSlots })
        $rowLbl.Add_Click({ $script:SavedState.SelectedIdx = [int]$this.Tag; Invoke-SavedLoad })
        [void]$slotLabels.Add($rowLbl); $slotsHost.Controls.Add($rowLbl)
    }

    $script:SavedState = [PSCustomObject]@{
        Session     = $sess
        Items       = $savedItems
        MaxSlots    = $maxSlots
        SelectedIdx = 0
        ViewOffset  = 0
        SlotLabels  = $slotLabels
    }

    Update-SavedSlots

    $popupForm.Add_MouseMove({
        param($sender, $e)
        $mX = [int]($sender.Width / 2); $h = $sender.Height
        $uR = New-Object System.Drawing.Rectangle(($mX - 42), ($h - 20), 22, 16)
        $dR = New-Object System.Drawing.Rectangle(($mX + 20), ($h - 20), 22, 16)
        $newUp = $uR.Contains($e.Location); $newDown = $dR.Contains($e.Location)
        if ($newUp -ne $script:UpHover -or $newDown -ne $script:DownHover) {
            $script:UpHover = $newUp; $script:DownHover = $newDown
            $sender.Cursor = if ($newUp -or $newDown) { [System.Windows.Forms.Cursors]::Hand } else { [System.Windows.Forms.Cursors]::Default }
            $sender.Invalidate($uR); $sender.Invalidate($dR)
        }
    })

    $popupForm.Add_MouseDown({
        param($sender, $e)
        $st = $script:SavedState
        if (-not $st -or $st.Items.Count -le 1) { return }
        $mX = [int]($sender.Width / 2); $h = $sender.Height
        $uR = New-Object System.Drawing.Rectangle(($mX - 42), ($h - 20), 22, 16)
        $dR = New-Object System.Drawing.Rectangle(($mX + 20), ($h - 20), 22, 16)
        if ($uR.Contains($e.Location)) {
            $st.SelectedIdx = ($st.SelectedIdx - 1 + $st.Items.Count) % $st.Items.Count
            Update-SavedSlots
        } elseif ($dR.Contains($e.Location)) {
            $st.SelectedIdx = ($st.SelectedIdx + 1) % $st.Items.Count
            Update-SavedSlots
        }
    })

    $popupForm.Add_KeyDown({
        param($s, $e)
        $st = $script:SavedState
        if ($e.KeyCode -eq "Escape") { if ($script:ActiveScrollPopup) { $script:ActiveScrollPopup.Close() } }
            if ($e.KeyCode -eq "Up" -and $st -and $st.Items.Count -gt 1) {
            $e.Handled = $true
            $st.SelectedIdx = ($st.SelectedIdx - 1 + $st.Items.Count) % $st.Items.Count
            Update-SavedSlots
        }
            if ($e.KeyCode -eq "Down" -and $st -and $st.Items.Count -gt 1) {
            $e.Handled = $true
            $st.SelectedIdx = ($st.SelectedIdx + 1) % $st.Items.Count
            Update-SavedSlots
        }
        elseif ($e.KeyCode -eq "Enter" -and $st) {
            $e.Handled = $true
            Invoke-SavedLoad
        }
    })

    $popupForm.Add_FormClosed({
        $sRef = $script:SavedState.Session
        $script:ActiveScrollPopup = $null
        $script:SavedState = $null
        if ($sRef) { $sRef.Box.Focus() }
    })

    $popupForm.Show($form)
    $popupForm.Activate()
    $popupForm.Focus()
})
function Update-ScrollSlots {
    $st = $script:ScrollState
    if (-not $st) { return }
    if ($st.SelectedIdx -lt $st.ViewOffset) { $st.ViewOffset = $st.SelectedIdx }
    if ($st.SelectedIdx -ge ($st.ViewOffset + $st.MaxSlots)) { $st.ViewOffset = $st.SelectedIdx - $st.MaxSlots + 1 }
    for ($s = 0; $s -lt $st.MaxSlots; $s++) {
        $itemIdx = $st.ViewOffset + $s
        $lbl = $st.SlotLabels[$s]
        if ($itemIdx -lt $st.Items.Count) {
            $entry = $st.Items[$itemIdx]
            $lbl.Text = " [$($itemIdx + 1)] [$($entry.Time)]  $($entry.Dir)"
            $lbl.Tag = $itemIdx; $lbl.Visible = $true
            if ($itemIdx -eq $st.SelectedIdx) {
                $lbl.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
                $lbl.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
            } else {
                $lbl.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
                $lbl.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
            }
        } else { $lbl.Visible = $false }
    }
}

function Invoke-ScrollBranch {
    if ($script:ScrollState -and $script:ScrollState.Items[$script:ScrollState.SelectedIdx].ExistingSession) { $ex = $script:ScrollState.Items[$script:ScrollState.SelectedIdx].ExistingSession; $script:ScrollState = $null; if ($script:ActiveScrollPopup) { $tmp = $script:ActiveScrollPopup; $script:ActiveScrollPopup = $null; $tmp.Close(); $tmp.Dispose() }; Switch-ToSession -TargetSession $ex; return }
    $st = $script:ScrollState
    if (-not $st) { return }
    $sess = $st.Session
    $entry = $st.Items[$st.SelectedIdx]
    $startPos = $entry.StartChar
    $endPos = if ($entry.EndChar -gt $startPos) { $entry.EndChar } else { $sess.Box.TextLength }
    $sliceLen = [Math]::Max(0, $endPos - $startPos)
    $sess.Box.SelectionStart = $startPos; $sess.Box.SelectionLength = $sliceLen
    $rtfSlice = $sess.Box.SelectedRtf; $sess.Box.SelectionLength = 0
    if ($script:ActiveScrollPopup) { $tmp = $script:ActiveScrollPopup; $script:ActiveScrollPopup = $null; $tmp.Close(); $tmp.Dispose() }
    $branchedSess = New-MonitorSession -StartDir $entry.Dir -SkipWelcome
    if (-not [string]::IsNullOrEmpty($rtfSlice)) { $branchedSess.Box.SelectedRtf = $rtfSlice }
    Write-SessionLog -Session $branchedSess -Text ([Environment]::NewLine + "================================================================================") -HexColor "#484F58"
    Write-SessionLog -Session $branchedSess -Text " [SCROLL ELÁGAZÁS] Mappa: $($entry.Dir) | Időszak: $($entry.Time)" -HexColor "#D98A00"
    Write-SessionLog -Session $branchedSess -Text "================================================================================" -HexColor "#484F58"
    Write-SessionPrompt -Session $branchedSess; $branchedSess.PromptStartIndex = $branchedSess.Box.TextLength
}
# SCROLL Naplóablak: Szkriptszintű állapotkezeléssel (100%-osan élő egér, nyilak, Enter, végtelen görgetés és elágazó fülnyitás)
$btnScrollNav.Add_Click({
    if ($script:ActiveScrollPopup) { $script:ActiveScrollPopup.Close(); return }
    $sess = $script:CurrentSession
    if (-not $sess) { return }; if ($sess.NavHistory.Count -eq 0) { [void]$sess.NavHistory.Add([PSCustomObject]@{ Time = (Get-Date).ToString("HH:mm:ss"); Dir = $sess.CurrentDir; StartChar = 0; EndChar = -1 }) }

    $maxSlots = 5
    $rowHeight = 28
    $winWidth = 660
    $winHeight = ($maxSlots * $rowHeight) + 56

    $popupForm = New-Object System.Windows.Forms.Form
    $popupForm.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $popupForm.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $popupForm.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $popupForm.Size = New-Object System.Drawing.Size($winWidth, $winHeight)
    $popupForm.ShowInTaskbar = $false
    $popupForm.KeyPreview = $true
    $dbProp = [System.Windows.Forms.Control].GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"NonPublic,Instance")
    $dbProp.SetValue($popupForm, $true, $null)
    $script:ActiveScrollPopup = $popupForm

    $btnScreen = $btnScrollNav.PointToScreen((New-Object System.Drawing.Point(0, $btnScrollNav.Height)))
    $popupForm.Location = New-Object System.Drawing.Point(($btnScreen.X + $btnScrollNav.Width - $winWidth), ($btnScreen.Y + 4))

    $lblEscClose = New-Object System.Windows.Forms.Label
    $lblEscClose.Text = "[Esc - KILEPES]"
    $lblEscClose.AutoSize = $true
    $lblEscClose.Location = New-Object System.Drawing.Point(20, 1)
    $lblEscClose.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
    $lblEscClose.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $lblEscClose.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
    $lblEscClose.Cursor = [System.Windows.Forms.Cursors]::Hand
    $lblEscClose.Add_MouseEnter({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117") })
    $lblEscClose.Add_MouseLeave({ $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117"); $this.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#D98A00") })
    $lblEscClose.Add_Click({ if ($script:ActiveScrollPopup) { $script:ActiveScrollPopup.Close() } })
    $popupForm.Controls.Add($lblEscClose)

    $script:UpHover = $false
    $script:DownHover = $false

    $popupForm.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $amber = [System.Drawing.ColorTranslator]::FromHtml("#D98A00")
        $penOuter = New-Object System.Drawing.Pen($amber, 4)
        $penInner = New-Object System.Drawing.Pen($amber, 1)
        $brushAmber = New-Object System.Drawing.SolidBrush($amber)

        $w = $sender.Width; $h = $sender.Height
        $oL = 2; $oT = 9; $oR = $w - 2; $oB = $h - 12
        $iL = 7; $iT = 14; $iR = $w - 8; $iB = $h - 17

        $escStart = 15; $escEnd = 142
        $g.DrawLine($penOuter, 0, $oT, $escStart, $oT)
        $g.DrawLine($penOuter, $escEnd, $oT, $w, $oT)
        $g.DrawLine($penInner, $iL, $iT, $escStart, $iT)
        $g.DrawLine($penInner, $escEnd, $iT, $iR, $iT)

        $g.DrawLine($penOuter, $oL, $oT, $oL, $oB + 2)
        $g.DrawLine($penOuter, $oR, $oT, $oR, $oB + 2)
        $g.DrawLine($penInner, $iL, $iT, $iL, $iB)
        $g.DrawLine($penInner, $iR, $iT, $iR, $iB)

        $mX = [int]($w / 2)
        $uL = $mX - 42; $uT = $h - 20; $uR = $uL + 22; $uB = $uT + 16
        $dL = $mX + 20; $dT = $h - 20; $dR = $dL + 22; $dB = $dT + 16

        $g1S = $uL - 8; $g1E = $uR + 8
        $g2S = $dL - 8; $g2E = $dR + 8
        $g.DrawLine($penOuter, 0, $oB, $g1S, $oB)
        $g.DrawLine($penInner, $iL, $iB, $g1S, $iB)
        $g.DrawLine($penOuter, $g1E, $oB, $g2S, $oB)
        $g.DrawLine($penInner, $g1E, $iB, $g2S, $iB)
        $g.DrawLine($penOuter, $g2E, $oB, $w, $oB)
        $g.DrawLine($penInner, $g2E, $iB, $iR, $iB)

        $upPts = [System.Drawing.Point[]]@(
            (New-Object System.Drawing.Point(($uL + 11), ($uT + 2))),
            (New-Object System.Drawing.Point(($uL + 3),  ($uB - 2))),
            (New-Object System.Drawing.Point(($uR - 3),  ($uB - 2)))
        )
        if ($script:UpHover) { $g.FillPolygon($brushAmber, $upPts) } else { $g.DrawPolygon($penInner, $upPts) }

        $downPts = [System.Drawing.Point[]]@(
            (New-Object System.Drawing.Point(($dL + 3),  ($dT + 2))),
            (New-Object System.Drawing.Point(($dR - 3),  ($dT + 2))),
            (New-Object System.Drawing.Point(($dL + 11), ($dB - 2)))
        )
        if ($script:DownHover) { $g.FillPolygon($brushAmber, $downPts) } else { $g.DrawPolygon($penInner, $downPts) }
        $penOuter.Dispose(); $penInner.Dispose(); $brushAmber.Dispose()
    })
    $slotsHost = New-Object System.Windows.Forms.Panel
    $slotsHost.Location = New-Object System.Drawing.Point(14, 28)
    $slotsHost.Size = New-Object System.Drawing.Size(($winWidth - 28), ($maxSlots * $rowHeight))
    $slotsHost.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0D1117")
    $popupForm.Controls.Add($slotsHost)

    $slotLabels = New-Object System.Collections.ArrayList
    for ($s = 0; $s -lt $maxSlots; $s++) {
        $rowLbl = New-Object System.Windows.Forms.Label
        $rowLbl.Location = New-Object System.Drawing.Point(0, ($s * $rowHeight))
        $rowLbl.Size = New-Object System.Drawing.Size(($winWidth - 28), $rowHeight)
        $rowLbl.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
        $rowLbl.Font = New-Object System.Drawing.Font("Consolas", 10.5, [System.Drawing.FontStyle]::Bold)
        $rowLbl.Cursor = [System.Windows.Forms.Cursors]::Hand
        $rowLbl.Add_MouseEnter({ $script:ScrollState.SelectedIdx = [int]$this.Tag; Update-ScrollSlots })
        $rowLbl.Add_MouseDown({ param($sender, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left -and $script:ScrollState) { $script:ScrollState.SelectedIdx = ($script:ScrollState.ViewOffset + [int]$sender.Tag); Invoke-ScrollBranch } })
        [void]$slotLabels.Add($rowLbl); $slotsHost.Controls.Add($rowLbl)
    }

    $script:ScrollState = [PSCustomObject]@{
        Session     = $sess
        Items   = @( @(foreach ($openS in $script:Sessions) { $tTitle = $openS.TabButton.Text.Trim(); $disp = if ($tTitle) { "$tTitle  [$($openS.CurrentDir)]" } else { $openS.CurrentDir }; [PSCustomObject]@{ Time = $openS.CreatedTime; Dir = $disp; StartChar = -1; EndChar = -1; ExistingSession = $openS } }) )
        MaxSlots    = $maxSlots
        SelectedIdx = 0
        ViewOffset  = 0
        SlotLabels  = $slotLabels
    }

    Update-ScrollSlots
        Items   = @( @(foreach ($openS in $script:Sessions) { $tTitle = $openS.TabButton.Text.Trim(); $disp = if ($tTitle) { "$tTitle  [$($openS.CurrentDir)]" } else { $openS.CurrentDir }; [PSCustomObject]@{ Time = $openS.CreatedTime; Dir = $disp; StartChar = -1; EndChar = -1; ExistingSession = $openS } }) )
    $popupForm.Add_MouseMove({
        param($sender, $e)
        $mX = [int]($sender.Width / 2); $h = $sender.Height
        $uR = New-Object System.Drawing.Rectangle(($mX - 42), ($h - 20), 22, 16)
        $dR = New-Object System.Drawing.Rectangle(($mX + 20), ($h - 20), 22, 16)
        $newUp = $uR.Contains($e.Location); $newDown = $dR.Contains($e.Location)
        if ($newUp -ne $script:UpHover -or $newDown -ne $script:DownHover) {
            $script:UpHover = $newUp; $script:DownHover = $newDown
            $sender.Cursor = if ($newUp -or $newDown) { [System.Windows.Forms.Cursors]::Hand } else { [System.Windows.Forms.Cursors]::Default }
            $sender.Invalidate($uR); $sender.Invalidate($dR)
        }
    })

    $popupForm.Add_MouseDown({
        param($sender, $e)
        $st = $script:ScrollState
        if (-not $st -or $st.Items.Count -le 1) { return }
        $mX = [int]($sender.Width / 2); $h = $sender.Height
        $uR = New-Object System.Drawing.Rectangle(($mX - 42), ($h - 20), 22, 16)
        $dR = New-Object System.Drawing.Rectangle(($mX + 20), ($h - 20), 22, 16)
        if ($uR.Contains($e.Location)) {
            $st.SelectedIdx = ($st.SelectedIdx - 1 + $st.Items.Count) % $st.Items.Count
            Update-ScrollSlots
        } elseif ($dR.Contains($e.Location)) {
            $st.SelectedIdx = ($st.SelectedIdx + 1) % $st.Items.Count
            Update-ScrollSlots
        }
    })

    $popupForm.Add_KeyDown({
        param($s, $e)
        $st = $script:ScrollState
        if ($e.KeyCode -eq "Escape") { if ($script:ActiveScrollPopup) { $script:ActiveScrollPopup.Close() } }
            if ($e.KeyCode -eq "Up" -and $sess.CmdHistory.Count -gt 0) {
            $e.Handled = $true
            $st.SelectedIdx = ($st.SelectedIdx - 1 + $st.Items.Count) % $st.Items.Count
            Update-ScrollSlots
        }
            if ($e.KeyCode -eq "Down" -and $sess.CmdHistory.Count -gt 0) {
            $e.Handled = $true
            $st.SelectedIdx = ($st.SelectedIdx + 1) % $st.Items.Count
            Update-ScrollSlots
        }
        elseif ($e.KeyCode -eq "Enter" -and $st) {
            $e.Handled = $true
            Invoke-ScrollBranch
        }
    })

    $popupForm.Add_FormClosed({
        $sRef = $script:ScrollState.Session
        $script:ActiveScrollPopup = $null
        $script:ScrollState = $null
        if ($sRef) { $sRef.Box.Focus() }
    })

    $popupForm.Show($form)
    $popupForm.Activate()
    $popupForm.Focus()
})
$firstSession = New-MonitorSession -StartDir $ScriptDir
if ($RestoreLatest -and (Test-Path $LatestPointer)) {
    $latest = Get-Content $LatestPointer -Raw | ConvertFrom-Json
    if (Test-Path $latest.SessionPath) { Load-SessionFromFolder $latest.SessionPath }
}

$form.Add_Activated({  }); $script:InboxTimer = New-Object System.Windows.Forms.Timer
$script:InboxTimer.Interval = 500
$script:InboxTimer.Add_Tick({ Sync-WinClipboard; Invoke-InboxCheck })
$script:InboxTimer.Start()
$btnClock = New-ActionButton (" " + (Get-Date).ToString("HH:mm:ss") + " ")
$btnClock.Size = New-Object System.Drawing.Size(112, 26); $btnClock.Anchor = "Bottom,Right"
$btnClock.Location = New-Object System.Drawing.Point(($form.ClientSize.Width - 130), ($form.ClientSize.Height - 36))
$btnClock.Add_Click({ if ($script:CurrentSession) { $script:CurrentSession.Box.AppendText([Environment]::NewLine); $tsStart = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); Write-SessionLog -Session $script:CurrentSession -Text " [$tsStart] MONITOR CRT ANALOG CHRONOMETER ELINDULT" -HexColor "#D98A00"; Show-CrtAnalogClockPopup -OwnerSession $script:CurrentSession } })
$form.Controls.Add($btnClock); $btnClock.BringToFront()
$mainClkTmr = New-Object System.Windows.Forms.Timer; $mainClkTmr.Interval = 1000
$mainClkTmr.Add_Tick({ if ($btnClock -and -not $btnClock.IsDisposed) { $nt = " " + (Get-Date).ToString("HH:mm:ss") + " "; if ($btnClock.Text -ne $nt) { $btnClock.Text = $nt }; $btnClock.BringToFront() } })
$mainClkTmr.Start()
$form.Add_Shown({ if ($script:ApplyUiLanguage) { & $script:ApplyUiLanguage }; $script:CurrentSession.Box.Focus(); $script:CurrentSession.Box.SelectionStart = $script:CurrentSession.Box.TextLength })
$form.Add_FormClosing({
    $allPool = New-Object System.Collections.Generic.List[System.Windows.Forms.Form]; foreach ($ed in @($script:OpenEditors)) { if ($ed -and -not $ed.IsDisposed -and -not $allPool.Contains($ed)) { $allPool.Add($ed) } }; foreach ($ms in @($script:Sessions)) { if ($ms.CalcForm -and -not $ms.CalcForm.IsDisposed -and -not $allPool.Contains($ms.CalcForm)) { $allPool.Add($ms.CalcForm) } }; if (-not $script:ForceExitMonitor -and ($aliveEds = @($allPool)) -and $aliveEds.Count -gt 0) {
        try { ($script:OpenEditors | Select-Object -First 1).BringToFront() } catch {}
        $okToClose = Show-CrtConfirmDialog -TitleText "[FIGYELMEZTETÉS — NYITOTT CRT ABLAKOK ($($aliveEds.Count) DB)]" -BodyText "Jelenleg nyitva van $($aliveEds.Count) db CRT ablak: --[ $((@($aliveEds | ForEach-Object { $lbl = $( $at = "$($_.Text) " + (($_.Controls | ForEach-Object { $_.Text }) -join " "); if ($at -match 'WORLD CLOCK CRT') { 'clock' } elseif ($at -match 'SMTP MAIL CRT') { 'mail' } elseif ($at -match 'PASSWORD GENERATOR CRT') { 'pass' } elseif ($at -match 'SYSTEM REPORT CRT') { 'report' } elseif ($at -match 'REGEX LAB CRT') { 'regex' } elseif ($at -match 'TEXT DIFF CRT') { 'diff' } elseif ($at -match 'DATA INSPECTOR CRT') { 'data' } elseif ($at -match 'HASH & ENCODE CRT') { 'hash' } elseif ($at -match 'SCHEDULER CRT') { 'sched' } elseif ($at -match 'ALIAS CRT') { 'alias' } elseif ($at -match 'ENV & REG CRT') { 'env' } elseif ($at -match 'JOBS CRT') { 'jobs' } elseif ($at -match 'WINDOWS GUI') { 'win' } elseif ($at -match 'WATCHER CRT') { 'watch' } elseif ($at -match 'LOGS CRT') { 'logs' } elseif ($at -match 'SNIPPETS CRT') { 'snippets' } elseif ($at -match 'NET CRT') { 'net' } elseif ($at -match 'BOOKMARKS CRT') { 'bookmarks' } elseif ($at -match 'CLIPBOARD CRT') { 'clipboard' } elseif ($at -match 'COMMAND PALETTE') { 'paletta' } elseif ($at -match 'HELP CRT') { 'help' } elseif ($at -match 'SYSTEM CRT') { 'sys' } elseif ($at -match 'SCIENTIFIC CALC') { 'calc' } elseif ($at -match 'PROCESS CRT') { 'proc' } elseif ($at -match 'COMMANDER CRT') { 'mc' } elseif ($at -match 'miniMONITORIS') { 'miniMONITORIS' } elseif ($at -match 'SZERKESZT') { 'edit' } else { 'view' } ); $lbl }) | Select-Object -Unique) -join ', ') ]--.`r`nBiztosan bezárod a Monitort a nyitott ablakokkal együtt?`r`n(A nem mentett módosítások elvesznek.)"
        if (-not $okToClose) { $_.Cancel = $true; return }
        foreach ($ed in @($script:OpenEditors)) { try { $ed.Close() } catch {} }
    }
    if ($script:OpenEditors) { foreach ($ed in @($script:OpenEditors)) { try { if ($ed -and -not $ed.IsDisposed) { $ed.Close() } } catch {} } }; if ($script:ActiveScrollPopup) { $script:ActiveScrollPopup.Close() }
    foreach ($s in $script:Sessions) { $s.Timer.Stop() }
    Save-AllSessions
})
[void]$form.ShowDialog()
Save-AllSessions

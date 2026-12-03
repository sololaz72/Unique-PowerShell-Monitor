# Unique PowerShell Monitor (`v65`)

A custom, amber-on-dark (`#D98A00` / `#0D1117`) **CRT-styled, multi-tabbed PowerShell terminal workspace and utility ecosystem** for Windows — featuring a **live `EN / HU` bilingual UI toggle** (`lang.json`), relative portability (`$ScriptDir`), and 25 integrated CRT modules.

*(Magyar leírás lentebb / Hungarian overview below)*

---

## Key Features (`v65` — Public Release Ready)

* **Live Bilingual Interface (`EN` / `HU`):** Defaults to English (`EN`) for international users, with a 1-click toolbar toggle (`EN` / `HU`) and CLI command (`lang`, `lang en`, `lang hu`) persisted in `lang.json`.
* **100% Portable & Relative Paths (`$ScriptDir`):** All data stores (`Logs\`, `inbox\`, `aliases.json`, `bookmarks.json`, `clipboard.json`, `snippets.json`, `lang.json`) resolve relative to `$ScriptDir` with zero hardcoded paths.
* **Multi-Tab Session Workspace (`+` / `Ctrl + N`):** Independent tabs with isolated command histories, scroll states, tab-bound CRT windows, custom tab renaming (`rename`), and session persistence (`Restore...` / `Sessions...`).
* **Unified `Enable-CrtChrome` Window Frame:** Double amber CRT border, `[Esc - EXIT]`, top zoom controls (`-` / `+`), bottom scroll arrows (`▲` / `▼`), custom amber scrollbars without native white scrollbars, and `ActiveForm`-based full gray dimming when inactive.
* **Three-Tier Shutdown System:**
  * `kill` — Immediate forced shutdown of Monitor and all sessions without confirmation.
  * `exit` — Safe full shutdown checking all tabs and open/hidden CRT windows via a centered confirmation modal.
  * `quit` — Closes only the active tab, steps back to the previous tab, and restores its associated CRT window if present.

---

## Built-in CRT Modules & Shortcuts

| Module / Feature | CLI Command | Shortcut / Button | Description |
| :--- | :--- | :--- | :--- |
| **Monitor Help CRT** | `help`, `sugo`, `?` | `F1` / `HELP` | Interactive, searchable command & shortcut guide with instant launch |
| **Command Palette** | `history`, `hist` | `Ctrl + R` | Command palette and per-tab command history |
| **Monitor Scheduler CRT** | `sched`, `sched 60 <cmd>` | `Ctrl + T` / `SCHED` | Recurring CRT timers & Windows Scheduled Tasks manager |
| **Monitor Jobs CRT** | `jobs`, `bg <cmd>` | `Ctrl + J` / `JOBS` | Background task runner, live status tracker & output reader |
| **Monitor Windows GUI** | `win`, `gui` | `Ctrl + G` / `WIN` | 3-mode (`Tab` switch) Windows control panel: Open Windows, Windows Services, System Applets |
| **Monitor Watcher CRT** | `watch [path]` | `Ctrl + W` / `WATCH` | Real-time `FileSystemWatcher` background daemon with live event log |
| **Monitor Logs CRT** | `logs`, `logview` | `Ctrl + L` / `LOGS` | Session log & event searcher with `F2 + Sablonba` snippet export |
| **Monitor Snippets CRT** | `snip`, `snippets` | `Ctrl + K` / `SNIP` | Persistent command and code snippet manager (`snippets.json`) |
| **Monitor Net CRT** | `net`, `netstat`, `ports` | `Ctrl + P` / `NET` | Live TCP ports and active network connections monitor |
| **Monitor Bookmarks CRT** | `bm`, `bookmarks`, `bm add` | `Ctrl + B` / `BM` | Persistent folder and project bookmarks (`bookmarks.json`) |
| **Monitor Clipboard CRT** | `clip`, `clipboard` | `Ctrl + Shift + V` / `CLIP` | Clipboard history tracking `[CRT]` & external copies (`F2` snippet export) |
| **Monitor Commander CRT** | `mc`, `commander` | `MC` | Dual-pane file manager (`Tab`, `Ins`, `F3..F8`, `Ctrl + B` bookmarking) |
| **Monitor Process CRT** | `proc`, `top` | `PROC` | Live CRT process manager |
| **Monitor Alias CRT** | `alias`, `alias add k=cmd` | `Ctrl + Alt + A` / `ALIAS` | Persistent custom command aliases (`aliases.json`) & built-in PS aliases |
| **Monitor Env & Reg CRT** | `env`, `reg` | `Ctrl + E` / `ENV` | Environment variables inspector (`PATH` split) & Windows Registry Startup keys |
| **Monitor System CRT** | `sys`, `sysinfo`, `diag` | `Ctrl + I` / `SYS` | Live system & hardware diagnostics monitor |
| **Scientific Calc CRT** | `calc` | `CALC` | Scientific CRT calculator |
| **File Viewer / Editor** | `view <file>`, `edit <file>` | — | Built-in CRT text editor and read-only file viewer |
| **miniMONITORIS CRT** | — | `Ctrl + Alt + M` | Built-in classic CRT mini-game (Easter Egg) |

---

## Installation & Quick Start (No Terminal Knowledge Needed)

1. **Download:** Click the green **<> Code** button above and select **Download ZIP**, then extract the archive to any folder (e.g. C:\Scripts or Documents\Monitor).
2. **Install Desktop Shortcut (Optional):** Double-click **Install_Monitor.bat** to create a Desktop and Start Menu shortcut with the amber CRT icon.
3. **Launch App:** Double-click **Start_Monitor.bat** (or the new Desktop icon) to launch **Unique PowerShell Monitor** directly as a standalone Windows app.

*(Magyar telepítés: Csomagold ki a letöltött ZIP-et, kattints duplán az **Install_Monitor.bat** fájlra az asztali ikon létrehozásához, majd indítsd a programot a **Start_Monitor.bat** fájllal vagy az asztali ikonnal!)*

---

## Magyar összefoglaló (`HU`)

Egyedi, borostyánsárga (`#D98A00`) és mély éjsötét (`#0D1117`) **CRT stílusú, többfüles PowerShell terminál-munkakörnyezet és segédprogram-ökoszisztéma** Windows rendszerre, **élő kétnyelvű (`EN / HU`) felülettel**, 100%-ban relatív (`$ScriptDir`) hordozhatósággal és 25 beépített CRT modullal (`WIN`, `MC`, `CLIP`, `BM`, `SNIP`, `WATCH`, `SYS`, `PROC`, `NET`, `LOGS`, `HELP`, `CALC`). A felső sáv jobb szélén található **`EN` / `HU`** gombbal vagy a **`lang`** paranccsal bármikor azonnal váltható a kezelőfelület nyelve.
### SMTP Mail Setup (MAIL / Ctrl + Alt + E)
- Click **SMTP Setup** (SMTP Beállít) inside the **Monitor SMTP Mail CRT** window to configure your SMTP server (://gmail.com, Port 587), email address, and **16-character App Password** (saved locally in mail_cfg.json, excluded from Git via .gitignore).
- Supports file attachments (**Attach File**) and formats outgoing emails in classic **Courier New mechanical typewriter typography**.

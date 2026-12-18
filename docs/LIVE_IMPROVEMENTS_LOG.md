# TechFlex-Toolkit — Live Improvements Plan (`v1.5.15+`)

> קובץ זה מתעדכן אוטומטית כל דקה בשיפורים, פיצ'רים חדשים, שדרוגי UI/UX ותיקונים מאומתים.  
> **סטטוס:** איסוף ותכנון בלבד (ללא שינויי קוד עד לאישור המשתמש).

---

## Pass #1 (2026-12-18 09:09)

### 1. WPF UI Quick-Action Buttons for New v1.5.14 Backend Features (`TechFlex-Toolkit.ps1`)
- The backend functions `Repair-WinGetEnvironment`, `Invoke-ResetPrintSpooler`, `Restore-WindowsDebloatDefaults`, `Set-TargetReleaseVersionPolicy`, `Export-BitLockerRecoveryKeys`, and `Export-WingetBundleJson` are already implemented in `modules/`, and wired in Rust UI (`Repair WinGet`), **but still need dedicated WPF buttons + `en.json`/`he.json` keys** in `TechFlex-Toolkit.ps1`:
  - **Software tab:** Add `BtnAppsRepairWinget` ("Repair / Reinstall WinGet").
  - **Backup tab:** Add `BtnBackupBitLocker` ("Export BitLocker Recovery Keys") and `BtnBackupWingetJson` ("Export WinGet JSON").
  - **System Tools tab:** Add `BtnSysSpooler` ("Reset Print Spooler"), `BtnSysDebloatRestore` ("Restore Debloat Defaults"), and `BtnSysWuPin24H2` / `TargetReleaseVersion` selector.

### 2. Automated Pester / PowerShell Integration Smoke Suite (`tests/Run-SmokeTests.ps1`)
- Add a headless smoke-test script verifying:
  - `[System.Management.Automation.Language.Parser]::ParseFile` on all `.ps1` files (0 errors).
  - 100% key parity between `languages/en.json` and `languages/he.json`.
  - Unit tests for `Resolve-WinstallPackageIds` (`winstall` + `winget export` JSON), `New-TechFlexOfficeXml` (`2013`–`M365`), `New-TechFlexAutounattendXml` (XML validity via `[xml]`), and `Get-TechFlexCommandCatalog` uniqueness.

---

## Pass #2 (2026-12-18 09:09)

### 1. DNS Latency Benchmark & Wi-Fi / Packet-Loss Triage (`modules/network.ps1` + WPF/Rust UI)
- **Research (`afif25fradana/dns-bench`, `BrettVerney/wifiConnChecker`):**
  - Add `Invoke-DnsLatencyBenchmark` comparing the active adapter's DNS resolver against `1.1.1.1` (Cloudflare), `8.8.8.8` (Google), and `9.9.9.9` (Quad9), reporting median latency (ms) and offering a 1-click button to apply the fastest DNS (`Set-DnsClientServerAddress`).
  - Add `Invoke-WifiSignalAndLossCheck` reporting SSID, BSSID, Wi-Fi channel, RSSI signal %, link speed, and 10-ping jitter + packet-loss %.

### 2. Rust UI Searchable App Picker (`rust-ui/src/main.rs`)
- **Gap:** `Tab::Software` in Rust UI currently only has `Install Core Tech Pack`, `Repair WinGet`, and `winstall.app`.
- **Improvement:** Load the app catalog JSON from PowerShell on startup (or embed the list), add a live search box + multi-select checkboxes + `Install Selected` + `Download for Offline` in Rust UI.

---

## Pass #3 (2026-12-18 09:10)

### 1. Printable Dark-Mode HTML Diagnostic Report (`modules/diagnostics.ps1`)
- **File:** `modules/diagnostics.ps1` (`Export-DiagnosticsReport`, lines 333–367)
- **Improvement:** Add an HTML report generator (`Export-DiagnosticsHtmlReport`) alongside `.txt`, rendering Health Score (`0–100`), color-coded Alerts, BSOD/Kernel-Power timeline, Hardware/SMART/Battery table, and AI Agent summary in a single self-contained `.html` file.

### 2. Pre-Burn USB Speed & Integrity Check (`modules/iso.ps1`)
- **File:** `modules/iso.ps1` (`Write-IsoToUsb`)
- **Improvement:** Add a quick `Test-UsbReadWriteReadiness` check (verifying >= 8 GB capacity, write access, and sequential write speed MB/s on a temp probe) before wiping a USB stick, warning technicians if a slow USB 2.0 or failing flash drive is selected.

---

## Pass #4 (2026-12-18 09:10:35)

### 1. Suspicious Scheduled Task Persistence Audit (`modules/diagnostics.ps1`)
- **Improvement:** Scan `Get-ScheduledTask` for enabled tasks whose `Execute` action points to `%TEMP%`, `%LOCALAPPDATA%\Temp`, or `C:\Users\Public\`, flagging them as `WARN` in the Security/System alerts table.

### 2. Rust UI Live Elapsed Timer & Indeterminate Progress Bar (`rust-ui/src/main.rs`)
- **Improvement:** Track `task_started: Option<std::time::Instant>` in `SharedState` and render a live `mm:ss` elapsed timer + smooth progress bar in the Rust console header during `is_running`.

---

## Pass #5 (2026-12-18 09:10:52)

### 1. Optional Auto-Wi-Fi Injection for Custom ISO / USB (`modules/iso.ps1` + `TechFlex-Toolkit.ps1`)
- **Improvement:** Add optional `WifiSsid` / `WifiPassword` (or "Use Current Wi-Fi Profile") in Custom ISO options so `FirstLogon` (`postinstall.ps1`) automatically connects Wi-Fi-only laptops before running `winget install`.

### 2. Grouped Last-24h Event Log Top-Errors Triage (`modules/diagnostics.ps1` + `cmdhub.ps1`)
- **Improvement:** Add a `Get-TopRecentEventErrors` helper grouping System + Application Critical/Error events from the last 24 hours by `ProviderName` & `EventId` with occurrence counts.

---

## Pass #6 (2026-12-18 09:11:09)

### 1. Rust UI Hebrew Culture Auto-Detect & RTL Sidebar Placement (`rust-ui/src/main.rs`)
- **Improvement:** Auto-detect Windows Hebrew UI culture on startup (via `GetUserDefaultUILanguage` / PowerShell `CultureInfo`) and flip `egui::SidePanel::right` when `lang_he == true` for natural Hebrew RTL navigation.

### 2. Low-Disk Rescue Analyzer & Hibernation Toggle (`modules/sysutils.ps1`)
- **Improvement:** Add `Get-DiskSpaceBreakdown` (measuring `Windows\Temp`, `SoftwareDistribution\Download`, `Recycle.Bin`, `hiberfil.sys`, and user `Downloads`) plus a safe `Set-HibernationEnabled` (`powercfg /h off/on`) helper for rescuing full SSDs.

---

## Pass #7 (2026-12-18 09:11:26)

### 1. Domain / Entra ID (`dsregcmd /status`) Join Health Check (`modules/diagnostics.ps1`)
- **Improvement:** Parse `dsregcmd /status` (`DomainJoined`, `AzureAdJoined`, `TenantName`, `NgcSet`) into a structured object so corporate IT technicians immediately see hybrid/Entra join health.

### 2. Listening TCP Ports Mapped to Process Names (`modules/network.ps1`)
- **Improvement:** Add `Get-ListeningTcpPortsWithProcess` joining `Get-NetTCPConnection -State Listen` with `Get-Process` (`ProcessName`, `Path`) to replace manual `netstat -ano` + `tasklist` lookups.

---

## Pass #8 (2026-12-18 09:11:43)

### 1. Remote Desktop (RDP) Health & Brute-Force Audit (`modules/security.ps1`)
- **Improvement:** Add `Get-RdpHealthAudit` checking `fDenyTSConnections`, NLA (`UserAuthentication`), port `3389` listener, Firewall RDP rules, and failed RDP logons (`Event ID 4625`) from the last 7 days.

### 2. Power Plan Switcher & Ultimate Performance Unlocker (`modules/sysutils.ps1`)
- **Improvement:** Add `Set-TechFlexPowerPlan` (`Balanced`, `HighPerformance`, `UltimatePerformance` via `powercfg /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61`) to fix CPU throttling on client workstations.

---

## Pass #9 (2026-12-18 09:12:00)

### 1. Mapped Network Drives & SMB Shares Backup (`modules/backup.ps1`)
- **Improvement:** Add `Export-MappedDrivesAndPrinters` capturing `Get-SmbMapping` (drive letters -> UNC paths) and `Get-Printer` (installed network/local printers + ports) to a migration `.txt` file before formatting a workstation.

### 2. Microsoft Store Reset & Re-Register (`modules/apps.ps1`)
- **Improvement:** Add `Invoke-RepairMicrosoftStore` (`wsreset.exe -i` + `Add-AppxPackage -Register` for `Microsoft.WindowsStore`) for broken Store / Company Portal installs.

---

## Pass #10 (2026-12-18 09:12:17)

### 1. NTP / Windows Time Sync Repair (`modules/sysutils.ps1`)
- **Improvement:** Add `Invoke-TimeSyncRepair` (`Start-Service w32time` + `w32tm /resync /force` + `w32tm /query /status`) to fix TLS/M365/AD Kerberos/Windows Update failures caused by BIOS clock drift.

### 2. Rust UI Interactive Search & 1-Click Runner in `Tab::CmdHub` (`rust-ui/src/main.rs`)
- **Improvement:** Load the 75+ `Get-TechFlexCommandCatalog` entries into Rust state and add a live keyword search + category filter with 1-click `Run` buttons next to every command.

---

## Pass #11 (2026-12-18 09:12:34)

### 1. All-in-One "Pre-Format Rescue Bundle" (`modules/backup.ps1`)
- **Improvement:** Add `Invoke-PreFormatRescueBundle` combining User Profile Backup + Driver Backup + BitLocker Recovery Keys + Wi-Fi Passwords + Mapped Drives/Printers + `winget export` JSON into one timestamped folder.

### 2. `hosts` File Anomaly Inspector & Reset (`modules/security.ps1`)
- **Improvement:** Add `Get-CustomHostsEntries` scanning `%SystemRoot%\System32\drivers\etc\hosts` for non-comment redirections (malware/stale dev entries) with an optional safe backup-and-reset helper.

---

## Pass #12 (2026-12-18 09:12:51)

### 1. Pagefile & Commit-Limit Exhaustion Check (`modules/diagnostics.ps1`)
- **Improvement:** Query `Win32_PageFileUsage` (`CurrentUsage` vs `AllocatedBaseSize`) and alert when commit/pagefile usage exceeds `85%`, feeding directly into `ai_agent.ps1` memory/slowness recommendations.

### 2. Granular Windows 11 Technician UX Tweaks (`modules/debloat.ps1`)
- **Improvement:** Add optional reversible tweaks for `TaskbarAl=0` (Left-align Win11 Taskbar), `Show This PC on Desktop`, and `Restart Explorer` (`Stop-Process -Name explorer`) so UI tweaks take effect immediately without rebooting.

---

## Pass #13 (2026-12-18 09:13:09)

### 1. 1-Click Microsoft Office Quick / Online Repair (`modules/office.ps1`)
- **Improvement:** Add `Invoke-OfficeRepair` invoking `%ProgramFiles%\Common Files\microsoft shared\ClickToRun\OfficeClickToRun.exe` (`scenario=Repair platform=... RepairType=QuickRepair|FullRepair DisplayLevel=False`) so technicians can fix broken Word/Outlook installs in 1 click without full reinstall.

### 2. Windows License Type & OA3 Key Export (`modules/backup.ps1`)
- **Improvement:** Save Windows Activation channel (`Retail`/`OEM`/`KMS`) and embedded `OA3xOriginalProductKey` into `License-Backup.txt` inside the rescue bundle.

---

## Pass #14 (2026-12-18 09:13:26)

### 1. Deep Cache & Delivery Optimization Cleaner (`modules/sysutils.ps1`)
- **Improvement:** Add `Invoke-DeepCacheCleanup` clearing Delivery Optimization cache (`Delete-DeliveryOptimizationCache`), `ProgramData\Microsoft\Windows\WER\ReportArchive`, and `D3DSCache`, plus reporting `C:\Windows.old` size if present.

### 2. Rust UI Technician Keyboard Shortcuts (`rust-ui/src/main.rs`)
- **Improvement:** Add `F5` (refresh sysinfo), `Ctrl+L` (clear console), and `Ctrl+1..9` (switch tabs) via `ctx.input(|i| ...)` in `TechFlexRustApp::update`.

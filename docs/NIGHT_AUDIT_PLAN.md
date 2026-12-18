# TechFlex Toolkit — Overnight Audit & Improvement Plan (2026-12-17 → 2026-12-18 11:00)

> **Rule:** Do NOT edit source code until **2026-12-18 11:00 AM**. Every 15 minutes overnight, append newly discovered bugs, edge cases, UI/UX polish items, Rust parity gaps, and GitHub research findings below.

## 1. Bugs & Edge Cases Found
- [ ] *(Initial)* `rust-ui/src/main.rs`: Compiler warnings for unused fields `office_lang` and `office_arch` — wire them into the `Deploy Office` command in Rust UI.
- [ ] *(Initial)* `TechFlex-Toolkit.ps1`: Check all `TextBox` placeholder/watermark behavior in Light & Dark mode and ensure DPI scaling / scrollbars behave cleanly on 1080p & 768p screens.

## 2. UI/UX & Rust Parity Improvements
- [ ] *(Initial)* Bring full feature parity to `rust-ui/src/main.rs` (System Info copy buttons, Drivers backup/restore folder picker, Backup User Profile folder picker, Custom ISO `.iso` builder, and CMD & PowerShell Hub tab in Rust).

## 3. New Features & GitHub Research Findings
- *(Overnight research findings will be appended here every 15 minutes...)*

### Audit Pass #1 (2026-12-17 22:58)
- **Bug / Safety Gap:** `Invoke-AutoFixPlan` (`modules/autorepair.ps1`) and `Invoke-WindowsDebloat` (`modules/debloat.ps1`) do not create a Windows System Restore Point before modifying system state/registry. Add an automatic or pre-flight `Checkpoint-Computer` step.
- **Bug / Edge Case:** On Windows Server, Windows 11 LTSC, or freshly installed Windows, `winget.exe` may be missing or uninitialized. Add a **Bootstrap / Repair WinGet** utility (`asheroto/winget-install` / `Microsoft.WinGet.Client` `Repair-WinGetPackageManager`) in `Software & Store` and `System Tools`, and auto-check `winget` in Custom ISO `postinstall.ps1`.
- **Feature (GitHub Research):** Add **Reset Print Spooler & Clear Stuck Print Jobs** (`net stop spooler` -> clean `spool\PRINTERS\*` -> `net start spooler`) to `System Tools` & `CMD Hub` (inspired by `Windows-10-and-11-Simple-System-Health-Tool`).
- **Rust UI Parity:** Wire `office_lang` and `office_arch` in `rust-ui/src/main.rs` (resolving the 2 compiler warnings) and add the `CMD & PowerShell Hub` tab + `Drivers Backup` / `User Profile Backup` / `Custom ISO` actions to `rust-ui/src/main.rs`.

### Audit Pass #2 (2026-12-17 23:13)
- **Bug (`modules/iso.ps1`):** `Apply-CustomUnattendedToRoot` does not forward the selected ISO architecture (`x64` -> `amd64`, `x86` -> `x86`, `ARM64` -> `arm64`) into `New-TechFlexAutounattendXml`. On ARM64 or x86 media, Windows Setup will ignore `autounattend.xml` if `processorArchitecture` is hardcoded to `amd64`.
- **Feature (`modules/iso.ps1` + `PageIso`):** Add **Preview / Export `autounattend.xml`** button so technicians can inspect or save `autounattend.xml` directly onto an existing USB root without re-burning.
- **Feature (GitHub `schneegans/unattend-generator`):** Add optional **Auto-Connect Wi-Fi (SSID + Key)** in Custom ISO / USB `FirstLogonCommands` (`netsh wlan add profile` via XML) so post-install `winget` apps install seamlessly on laptops without Ethernet.
- **UI Polish (`PageOffline`):** Show the localized `OfflineEmpty` message banner when `OfflineApps/` has 0 installers instead of an empty `DataGrid`.

### Audit Pass #3 (2026-12-17 23:28)
- **Bug (`modules/sysutils.ps1`):** `Start-SysTool 'gpedit.msc'` throws an unhandled exception on Windows 10/11 Home editions where Group Policy Editor is absent. Wrap `Start-SysTool` in `try/catch` and show a friendly `WARN` message if a console is unavailable on the OS edition.
- **Bug (`TechFlex-Toolkit.ps1`):** `BtnSysWuPause`, `BtnSysWuResume`, `BtnSysWuBlockDrv`, `BtnSysWuAllowDrv`, `BtnSysWuNoReboot`, and `BtnSecFirewall` call `& $refreshWuStatus` / `& $refreshSecurityTab` immediately after `& $startAsyncTask` instead of inside the `DispatcherTimer` `Handle.IsCompleted` callback, so the status badges show stale values until the tab is reopened.
- **Rust UI (`rust-ui/src/main.rs`):** Add `Tab::CmdHub` (with category filter + custom CMD/PS runner), wire `office_lang` and `office_arch` into `New-TechFlexOfficeXml`, and add `Drivers Backup`, `User Profile Backup`, and `Custom ISO` actions in Rust UI.

### Audit Pass #4 (2026-12-17 23:43)
- **CRITICAL Bug (`modules/iso.ps1` - `New-CustomWindowsIso`):** `IMAPI2FS` `IStream.Read` in PowerShell COM requires 3 arguments (`Read($buf, $buf.Length, $pcbReadPtr)` using `[System.Runtime.InteropServices.Marshal]::AllocHGlobal(4)` + `ReadInt32`) and `$bootOpts.Emulation = 0` (`EmulationNone`). The current 2-argument `.Read($buf, $buf.Length)` call will throw when building a Custom ISO without `oscdimg.exe`.
- **Bug (`modules/iso.ps1` & `modules/backup.ps1`):** `robocopy.exe` exit codes `>= 8` indicate copy failures (`0..7` are success). Add `if ($LASTEXITCODE -ge 8)` checks so failed USB/ISO/Backup copies abort cleanly with an `ERR` log instead of continuing silently.

### Audit Pass #5 (2026-12-17 23:58)
- **Packaging Gap (`build.ps1`):** `TechFlex-Toolkit-Portable.zip` should also include `OfflineISOs/`, `AiMemory/`, and `TechFlex-Toolkit-Rust.exe` (when present in `dist/`) so the portable USB bundle has the complete suite.
- **Offline Installer Gap (`modules/apps.ps1`):** `winget download` for portable packages (e.g., Sysinternals, DDU, Rufus) can download `.zip` archives. Teach `Find-OfflineInstaller` / `Install-ToolkitApp` to recognize `.zip` archives in `OfflineApps/<Id>` and extract portable tools into `C:\TechFlexTools\<Id>` (creating a Desktop shortcut).
- **Bootstrapper (`run.ps1`):** Also ensure `OfflineISOs` and `AiMemory` directories are initialized in `%LOCALAPPDATA%\TechFlex-Toolkit`.

### Audit Pass #6 (2026-12-18 00:13)
- **Check:** Verified zero PowerShell 7-only syntax (`??`, `?.`, `-AsHashtable`, `-Parallel`) across all `.ps1` files.
- **Feature (`modules/backup.ps1`):** Add **Export BitLocker Recovery Key (.txt)** (`Get-BitLockerVolume` -> `RecoveryPassword`) so technicians can safely back up the 48-digit key before BIOS updates or hardware swaps.
- **Feature (`modules/backup.ps1`):** Add **Export Winget Bundle (.json)** (`winget export -o ...`) so technicians can clone a PC's installed apps to a new PC in 1 command.
- **Feature (`modules/apps.ps1`):** Add **Bootstrap / Repair WinGet** button (`Repair-WinGetPackageManager` / `Microsoft.WinGet.Client`) for LTSC, Server, or fresh installs lacking `winget.exe`.

### Audit Pass #7 (2026-12-18 00:28)
- **Bug (`rust-ui/src/main.rs`):** `run_ps` sets `stderr(Stdio::piped())` on `powershell.exe`, but only reads `proc.stdout.take()` and never drains `proc.stderr`. Native executable stderr output could be missed or block if buffer fills. Spawn a thread to drain `stderr` into `shared.logs` with `[WARN]`.
- **New Verified Tools (`modules/apps.ps1`):** Add `lostindark.DriverStoreExplorer` (Rapr — GitHub open-source Driver Store cleaner), `Microsoft.Sysinternals.Sysmon`, and `Microsoft.PCManager`.
- **Rust UI Polish (`rust-ui/src/main.rs`):** Add **Copy Log** button in the console header and **Admin / Elevation check** badge in the top header.

### Audit Pass #8 (2026-12-18 00:43)
- **Bug / UX (`TechFlex-Toolkit.ps1` - `BtnOfficeDeploy`):** When `Offline Install` is selected, pre-check that `$script:OfflineOfficeDir\Office\Data` exists; if missing, warn the user to run `/download` first instead of letting `setup.exe` fail silently. Also log explicit `[OK]`/`[WARN]` exit codes (`0` / `3010`) after `Invoke-OfficeDeployment`.
- **New Verified NirSoft Tools (`modules/apps.ps1`):** Add `NirSoft.WifiInfoView`, `NirSoft.CurrPorts`, and `NirSoft.USBDeview` (all verified in `winget`).

---

## Audit Pass #9 (2026-12-18 00:58)

### 1. Process Stdout/Stderr Pipe Deadlock Risk Across 4 Modules
- **Files:**
  - `modules/network.ps1` (`Invoke-NetworkCommand`, lines 27–33)
  - `modules/sysutils.ps1` (line 32)
  - `modules/iso.ps1` (line 155)
  - `modules/cmdhub.ps1` (line 118)
- **Bug:** All four command runners read `StandardOutput` synchronously (`while (-not $proc.StandardOutput.EndOfStream)`) and only call `$proc.StandardError.ReadToEnd()` afterwards. If a child process writes >4 KB to `stderr` before closing `stdout`, the OS pipe buffer fills and both processes deadlock.
- **Fix:** Start `$stderrTask = $proc.StandardError.ReadToEndAsync()` before the `StandardOutput` loop (or use async `OutputDataReceived`/`ErrorDataReceived` event handlers) and await `$stderrTask.GetAwaiter().GetResult()` after the stdout loop.

### 2. WPF Runspace Logger Performance, Memory Growth & Shutdown Safety (`TechFlex-Toolkit.ps1`)
- **Location:** `TechFlex-Toolkit.ps1` lines 2025–2063 (`$startAsyncTask` / `$logCb`).
- **Issues:**
  1. `$logCb` allocates `[System.Windows.Media.BrushConverter]::new()` twice per log line and uses synchronous `$SyncWindow.Dispatcher.Invoke(...)`.
  2. `TxtConsole.Document.Blocks` grows without bound during verbose commands (`DISM`, `sfc`, `robocopy`, `CmdHub`), causing UI sluggishness over long technician sessions.
  3. `finally` block calls `$SyncWindow.Dispatcher.Invoke` without checking `$SyncWindow.Dispatcher.HasShutdownStarted`, which can throw during window close while a task is active.
- **Fix:** Cache frozen `SolidColorBrush` instances once, cap `TxtConsole.Document.Blocks` (e.g., trim oldest blocks above 1,500 entries), and guard dispatcher calls with `if (-not $SyncWindow.Dispatcher.HasShutdownStarted)`.

### 3. Additional Legal Open-Source Windows IT Tools & Diagnostics Researched
- **`paulmann/RDP-Diagnostic-Tool` (GitHub / PowerShell):** Zero-dependency RDP health audit (X.224/RDP port & TLS cert check, NLA/GPO audit, Event Log brute-force check) — great candidate for a Network/SysTools diagnostic preset or `CmdHub` entry.
- **`Pnwcomputers/SystemTester` & `Microsoft.WinGet.Client`:** Leverage `Microsoft.WinGet.Client` detection/fallback and add RDP/Network Listener quick-audit commands to `modules/cmdhub.ps1`.

---

## Audit Pass #10 (2026-12-18 01:13)

### 1. Missing `TargetReleaseVersion` Implementation & Expiry Bug in `modules/updates.ps1`
- **File:** `modules/updates.ps1` (99 lines total).
- **Bug 1 (Stale Pause Status):** `Get-WindowsUpdateControlStatus` (lines 12–14) reads `PauseUpdatesExpiryTime` and displays `"Paused until ..."` even if that timestamp is already in the past. Should parse via `[datetime]::TryParse` and compare against `[datetime]::UtcNow`.
- **Bug 2 (Unimplemented Feature):** Header comment (line 3) promises `Pin TargetReleaseVersion`, but no function exists in `updates.ps1`. Add `Set-TargetReleaseVersionPolicy` (`ProductVersion="Windows 11"`, `TargetReleaseVersion=1`, `TargetReleaseVersionInfo="24H2"/"25H2"`) + UI control to pin feature updates.
- **Bug 3 (`Invoke-WingetUpgradeAll`):** Line 94 invokes `& $wg.Source ... 2>&1` directly without UTF-8 encoding or exit code reporting. Switch to `ProcessStartInfo` with UTF-8 output encoding and log the exit code.
- *(Note: Verified `en.json` and `he.json` currently have 254 keys each with 0 missing keys.)*

### 2. Startup & Local Admin Edge Cases in `modules/security.ps1`
- **File:** `modules/security.ps1`
- **Bug 1 (`Remove-StartupEntry`, lines 32–48):** `Win32_StartupCommand.Location` can be `Startup` or `Common Startup` (shell startup `.lnk`/`.exe` folders), or `HKU\<other-SID>`; currently `HKU\*` is blindly rewritten to `HKCU:\`, and folder-based startup entries cannot be removed. Add explicit handling for current-user SID vs `HKCU` and `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup` / `%ProgramData%\...\Startup`.
- **Bug 2 (`New-TechFlexLocalAdmin`, lines 89–96):** Sets `-AccountNeverExpires` but not `-PasswordNeverExpires` (optional/technician default), and fails without checking if the user already exists.

### 3. Windows 11 24H2 / 25H2 `autounattend.xml` Hardening (`modules/iso.ps1`)
- **Research (`memstechtips/UnattendedWinstall` & 24H2/25H2 OOBE best practices):**
  - Add `BypassStorageCheck=1` under `HKLM\SYSTEM\Setup\LabConfig` and `AllowUpgradesWithUnsupportedTPMOrCPU=1` under `HKLM\SYSTEM\Setup\MoSetup` when TPM/CPU bypass is enabled.
  - Ensure `HideOnlineAccountScreens` and `LocalAccounts` in `oobeSystem` remain resilient on 25H2 builds where `BypassNRO` alone is restricted.

---

## Audit Pass #11 (2026-12-18 01:28)

### 1. Reversible Debloat & 24H2/25H2 Tweaks (`modules/debloat.ps1`)
- **File:** `modules/debloat.ps1`
- **Gap:** Header claims `# Safe, reversible Windows 10/11 Debloat`, yet there is no `Restore-WindowsDebloatDefaults` function to undo the registry policies (e.g., removing the `CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}` key to restore Win11 context menu, clearing `DisableSearchBoxSuggestions`, `AllowTelemetry`, `DisableWindowsConsumerFeatures`).
- **24H2/25H2 Enhancements (inspired by `Raphire/Win11Debloat` & `ChrisTitusTech/winutil`):**
  - Add optional toggles for disabling Windows Copilot (`HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot\TurnOffWindowsCopilot`) and Windows AI / Recall (`DisableAIDataAnalysis`), plus `Restore Defaults` button in the UI.

### 2. Driver Backup Exit Code & 4 GB VRAM Overflow (`modules/drivers.ps1`)
- **File:** `modules/drivers.ps1`
- **Bug 1 (`Win32_VideoController.AdapterRAM`, line 27):** `AdapterRAM` is a 32-bit `uint32` and caps/overflows at 4096 MB on GPUs with >4 GB VRAM. Read 64-bit `HardwareInformation.qwMemorySize` from the Display adapter class registry key when available, falling back to `AdapterRAM`.
- **Bug 2 (`Invoke-BackupAllDrivers` & `Invoke-RestoreDriversFromFolder`, lines 71–77, 99):** Neither checks `$LASTEXITCODE` from `pnputil.exe`, so a failed export/install still logs `'OK'`. Check `$LASTEXITCODE` and emit `'ERR'`/`'WARN'` on failure.

### 3. Minor Resource Disposal in `modules/sysinfo.ps1`
- **File:** `modules/sysinfo.ps1` (`Test-InternetOnline`, lines 17–36)
- **Fix:** Dispose `[System.Net.NetworkInformation.Ping]` and `[System.Net.Sockets.TcpClient]` in `try { ... } finally { ... }` blocks so repeated header refreshes don't leak handles.

---

## Audit Pass #12 (2026-12-18 01:43)

### 1. False-Positive DNS Fix in Offline Environments (`modules/autorepair.ps1`)
- **File:** `modules/autorepair.ps1` (lines 86–103)
- **Bug:** `Get-FixableSystemIssues` flags `RepairDnsNet` ("DNS resolution failed") whenever an adapter is `Up` and `[System.Net.Dns]::GetHostAddresses('www.microsoft.com')` throws — which happens on every air-gapped / offline LAN!
- **Fix:** Only flag `RepairDnsNet` if an external IP (`1.1.1.1` / `8.8.8.8`) or default gateway is reachable while DNS resolution fails (or label it clearly when offline).

### 2. Office Scrub Offline & Null-Guard (`modules/office.ps1`)
- **File:** `modules/office.ps1` (`Invoke-TechFlexOfficeScrub`, lines 70–86)
- **Bug:** Does not verify that `$setupExe` returned by `Install-OfficeDeploymentTool` is non-empty and exists on disk before calling `Start-Process` (can throw if offline and `setup.exe` is not cached in `WorkDir`), and doesn't pass `-WindowStyle Hidden` on silent scrub.
- **Fix:** Validate `Test-Path -LiteralPath $setupExe`, check local `OfflineOffice\setup.exe` fallback, and pass `-WindowStyle Hidden`.

### 3. Laptop Battery Health Percentage in Hardware Inventory (`modules/drivers.ps1` / `diagnostics.ps1`)
- **Research (`powercfg /batteryreport` + `Win32_Battery` / WMI `BatteryStaticData` & `BatteryFullChargedCapacity`):**
  - On laptops, technicians need instant battery wear/health % (`FullChargeCapacity / DesignCapacity * 100`) and cycle count right inside Hardware Inventory / Deep Diagnostics without manually opening an HTML report.

---

## Audit Pass #13 (2026-12-18 01:58)

### 1. Critical Read-Only `$PID` Variable Bug in `Install-WinstallBundle` (`modules/apps.ps1`)
- **File:** `modules/apps.ps1` (line 334)
- **Bug:** `foreach ($pid in $pkgIds)` attempts to assign to `$pid`, which is PowerShell's case-insensitive read-only/constant automatic variable `$PID` (current process ID)! In PowerShell 5.1 this throws `"Cannot overwrite variable PID because it is read-only or constant"` and aborts `Install-WinstallBundle`.
- **Fix:** Rename loop variable `$pid` -> `$pkgId`.

### 2. Support `winget export` JSON & `msstore --skip-license` in `modules/apps.ps1`
- **File:** `modules/apps.ps1`
- **Gap 1 (`Resolve-WinstallPackageIds`, lines 284–295):** Currently parses `winstall.app` JSON (`$json.apps`), but does not parse standard `winget export` JSON (`$json.Sources[*].Packages[*].PackageIdentifier`). Adding `Sources/Packages` parsing lets users paste or import `winget export` files directly.
- **Gap 2 (`Save-AppOffline` / line 251):** When `$App.Source -eq 'msstore'`, `winget download` often fails without `--skip-license`; pass `--skip-license` when downloading `msstore` packages offline.
- **Catalog Additions (`Get-TechFlexAppCatalog`):** Add `Microsoft.Sysinternals.RAMMap`, `Mobatek.MobaXterm`, and `Mozilla.Firefox`.

### 3. Clean Scope Variable in `modules/diagnostics.ps1`
- **File:** `modules/diagnostics.ps1` (lines 58–60)
- **Cleanup:** Replace `$script:diagScorePenalty` with a local `[hashtable]` state (`$diagState = @{ Penalty = 0 }`) captured by `$addAlert` so module-scope state isn't mutated.

---

## Audit Pass #14 (2026-12-18 02:13)

### 1. ODT 2013 vs Modern ODT `setup.exe` Collision (`modules/office/DeploymentEngine.ps1`)
- **File:** `modules/office/DeploymentEngine.ps1` (lines 56–67)
- **Bug:** Both `ODT` (2016–2024/365) and `ODT2013` place `setup.exe` directly into `$WorkDir\setup.exe`. If a technician deploys Office 365/2021 and later selects Office 2013, `Test-Path $setupExe` evaluates `$true` and reuses the modern `setup.exe` (which does not support Office 2013).
- **Fix:** Isolate `ODT2013` into `Join-Path $WorkDir 'odt2013\setup.exe'`.

### 2. Edge/Firefox Bookmarks & Empty Wi-Fi Backup Handling (`modules/backup.ps1`)
- **File:** `modules/backup.ps1`
- **Gap 1 (`Invoke-UserProfileBackup`, lines 50–55):** Backs up Chrome Bookmarks only; also back up **Microsoft Edge Bookmarks** (`$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Bookmarks`) and **Firefox** `places.sqlite` profiles when present.
- **Gap 2 (`Export-WifiProfilesBackup`, lines 98–107):** On desktops without a Wi-Fi adapter, `$profiles.Count -eq 0` silently writes an empty file; log a clear `INFO` message when no profiles/WLAN adapter exist.

### 3. SMBv1 & SMB Signing Audit (`modules/diagnostics.ps1` & `modules/cmdhub.ps1`)
- **Research:** Add `Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSecuritySignature` to `cmdhub.ps1` and flag enabled legacy SMBv1 in `diagnostics.ps1` security alerts.

---

## Audit Pass #15 (2026-12-18 02:28)

### 1. Rust UI `run_ps` Missing `cmdhub.ps1`, Exit Code Check & Log Cap (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (lines 132–172)
- **Bug 1 (Missing Module):** `full_script` dot-sources 14 modules but omits `cmdhub.ps1`, so any CmdHub command invoked from Rust fails to resolve `Get-TechFlexCommandCatalog` / `Invoke-TechFlexCustomCommand`.
- **Bug 2 (False `[OK]` on Non-Zero Exit):** `let _ = proc.wait();` discards the exit status and unconditionally logs `[OK] Finished: ...`. Check `status.success()` / `status.code()` and log `[ERR]`/`[WARN]` when non-zero.
- **Bug 3 (Path Quoting & Unbounded Logs):** Escape `'` -> `''` in `modules_dir` paths, and cap `st.logs` (e.g., trim oldest entries above 2,000 lines).

### 2. UEFI / Secure Boot / TPM 2.0 / BitLocker Health Summary (`modules/diagnostics.ps1` & `cmdhub.ps1`)
- **Research (`rentasad/SecureBoot-Check`, `Imran76Awan/Windows-11-Scripts`):**
  - Add a read-only `UEFI / Secure Boot / TPM 2.0 / BitLocker` check block to `diagnostics.ps1` (checking `Confirm-SecureBootUEFI`, `Win32_Tpm`/`Get-Tpm`, and `Get-BitLockerVolume` on `$env:SystemDrive`) and matching quick commands to `cmdhub.ps1`.

---

## Audit Pass #16 (2026-12-18 02:43)

### 1. Bootstrapper Speed & Argument Forwarding (`run.ps1` & `TechFlex-Toolkit.ps1`)
- **File:** `run.ps1` (line 42)
  - In PowerShell 5.1, `$ProgressPreference = 'Continue'` (default) makes `Invoke-WebRequest` render a UI progress bar per packet, slowing down GitHub ZIP downloads significantly. Set `$ProgressPreference = 'SilentlyContinue'` during download.
- **File:** `TechFlex-Toolkit.ps1` (lines 67, 82)
  - When self-elevating (`-Verb RunAs`) or respawning into `-STA`, `-InitialLanguage` is dropped if specified by the caller. Forward `-InitialLanguage $InitialLanguage` when non-empty.

### 2. Release Version Synchronization Checklist (`v1.5.14`)
- **Files:** `build.ps1` (line 39 `Version = '1.5.13.0'`), `TechFlex-Toolkit.ps1`, `rust-ui/Cargo.toml`, `rust-ui/src/main.rs`, `languages/en.json`, `languages/he.json`.
- Ensure all version strings are bumped consistently to `1.5.14` / `1.5.14.0` during the 11:00 AM build & release pass.

---

## Audit Pass #17 (2026-12-18 02:58)

### 1. Tab-Switch UI Stutter on Drivers & Security Tabs (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (lines 2188–2189)
- **Issue:** `NavBtnDrivers.Add_Click` and `NavBtnSecurity.Add_Click` synchronously invoke `$refreshDriversHw` (8+ CIM/WMI queries including `SoftwareLicensingProduct`) and `$refreshSecurityTab` (`Get-CimInstance Win32_StartupCommand`, `Get-LocalUser`, `Get-NetFirewallProfile`) on every tab switch, causing noticeable UI stutter.
- **Fix:** Cache initial tab load (`$state.DriversLoaded` / `$state.SecurityLoaded`) so switching back to those tabs is instant, while keeping the manual Refresh buttons active.

### 2. Rust UI `app_root` Single-Quote Escaping (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (lines 327–343)
- **Bug:** `self.app_root.display()` is interpolated into PowerShell single-quoted strings (`'{}'`) without escaping `'` -> `''` (unlike `ai_prompt` on line 342). Use a small `ps_quote(&str) -> String` helper everywhere a path or user string is passed to `run_ps`.

---

## Audit Pass #18 (2026-12-18 03:13)

### 1. Rust UI Office 2013 Engine Bug (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (`Tab::Office`, lines 379–387)
- **Bug:** `Invoke-OfficeDeployment` is hardcoded with `-Engine 'ODT'` even when `Office 2013` (`self.office_ver == 5`) is selected, instead of `-Engine 'ODT2013'`.
- **Fix:** Pass `'ODT2013'` for Office 2013, and wire the `office_lang` (`he-il`/`en-us`/`both`) and `office_arch` (`64`/`32`) selectors.

### 2. Rust UI Custom ISO / USB Controls Unwired (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (`Tab::IsoUsb`, lines 409–424)
- **Bug:** `iso_bypass`, `iso_oobe`, `iso_debloat`, `iso_user`, and `iso_pass` are rendered as checkboxes/inputs, but only a single `Download ISO` button exists and none of those fields are passed to `New-CustomWindowsIso` or `Write-IsoToUsb`.
- **Fix:** Add `Build Custom .ISO` and `Burn to USB` buttons in `Tab::IsoUsb` wired to `New-CustomWindowsIso` / `Write-IsoToUsb` with all user/bypass/debloat options.

---

## Audit Pass #19 (2026-12-18 03:28)

### 1. Theme Switch Wipes App Checkboxes & Light-Mode Style Check (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (`$applyTheme`, line 1721)
- **Bug:** Calling `& $buildAppCards` inside `$applyTheme` recreates every app card checkbox from scratch, discarding any apps the user already checked whenever they toggle Light/Dark mode.
- **Fix:** Capture currently checked `App.Id` values before rebuilding (or bind card brushes to `DynamicResource` so theme switches don't need to destroy/recreate controls), and verify `ComboBox`, `DataGrid`, and `FluentButton` contrast in Light mode.

---

## Audit Pass #20 (2026-12-18 03:43)

### 1. ISO File Dialog Defaults, Disposal & ComboBox Guard (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (lines 2334–2392)
- **Issues:**
  1. `BtnIsoDownload` and `BtnIsoDownloadBurn` index `$state.IsoCatalog[$controls.CmbIsoOs.SelectedIndex]` without checking `SelectedIndex -ge 0`.
  2. `OpenFileDialog` / `SaveFileDialog` in `BtnIsoBurnLocal` and `BtnIsoBuildCustom` do not set `InitialDirectory = $script:OfflineIsoDir` (when present) and are not disposed after `ShowDialog()`.
- **Fix:** Add `SelectedIndex -ge 0` guard, set `InitialDirectory` to `$script:OfflineIsoDir` when it exists, and dispose dialogs in `finally`.

---

## Audit Pass #21 (2026-12-18 03:58)

### 1. Fido Diagnostic Output & Partial ISO Cleanup (`modules/iso.ps1`)
- **File:** `modules/iso.ps1` (`Invoke-DownloadWindowsIso`, lines 144–212)
- **Bug 1 (Empty Fido Error Message `via Fido ()`):** `Fido.ps1` writes its status/error messages to `stdout`, not `stderr`. `$runFidoUrl` discards non-URL `stdout` lines, resulting in `Could not auto-resolve direct URL via Fido ()`. Capture non-URL `stdout` lines and include them in the warning log when `$url` is empty.
- **Bug 2 (Corrupt Partial ISO on Interrupted Download):** Lines 184–209 write directly to `$isoPath`; if the HTTP stream fails mid-download, a truncated `.iso` remains in `OfflineISOs`. Download to `"$isoPath.partial"` and `Move-Item -Force` only after the stream completes.

---

## Audit Pass #22 (2026-12-18 04:13)

### 1. Read-Only USB / Non-Writable `$AppRoot` Fallback (`modules/ai_agent.ps1`)
- **File:** `modules/ai_agent.ps1` (`Get-AiMemoryPaths`, lines 5–17)
- **Issue:** If a technician runs `TechFlex-Toolkit` from a read-only USB drive or write-protected network share, `New-Item -Path (Join-Path $AppRoot 'AiMemory')` throws an unhandled `UnauthorizedAccessException`.
- **Fix:** Test write access to `$AppRoot\AiMemory` and fall back gracefully to `Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\AiMemory'` when `$AppRoot` is read-only.

---

## Audit Pass #23 (2026-12-18 04:28)

### 1. Startup Crash on Read-Only Media (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (lines 35–37)
- **Bug:** `$ErrorActionPreference = 'Stop'` is active when `New-Item -ItemType Directory -Path $script:OfflineAppsDir -Force` runs. Launching `TechFlex-Toolkit.exe` from a read-only USB/ISO/network share throws an unhandled terminating error before the UI window opens.
- **Fix:** Wrap `OfflineAppsDir` creation in `try/catch` and fall back to `Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\OfflineApps'` if `$AppRoot` is not writable.

### 2. Live Heartbeat Progress During ODT Office Install/Download (`modules/office/DeploymentEngine.ps1`)
- **File:** `modules/office/DeploymentEngine.ps1` (line 232)
- *(Note: Verified line 220 already isolates `ODT2013` into `$WorkDir\2013`.)*
- **UX Gap:** `Start-Process ... -Wait -PassThru` blocks silently for 10–20 minutes during Office download/install without live console updates. Replace `-Wait` with a polling loop (`HasExited` every 5–10s) logging elapsed time and `OfficeClickToRun.exe` / folder size growth so the technician sees live progress.

---

## Audit Pass #24 (2026-12-18 04:43)

### 1. Rust `resolve_app_root()` Fails for `dist/TechFlex-Toolkit-Rust.exe` (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (lines 476–490)
- **Bug:** `resolve_app_root()` checks `exe.parent()` (portable zip) and 3 levels up (`target/release/`), skipping 1 level up (`dist/`). Launching `dist/TechFlex-Toolkit-Rust.exe` from outside the repo root falls back to `.` and fails to find `modules/`.
- **Fix:** Check `dir.parent()` (1 level up) before falling back to `.`.

### 2. Rust `Tab::Offline` Missing OfflineOffice / OfflineISOs Launchers (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (lines 449–455)
- **Gap:** `Tab::Offline` only opens `OfflineApps`; add buttons for `OfflineOffice` and `OfflineISOs` (creating the folder if missing) plus a quick file-count summary.

---

## Audit Pass #25 (2026-12-18 04:58)

### 1. Rust UI Background Repaint & Online Badge Refresh (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (`run_ps`, `refresh_sysinfo`, lines 131–207)
- **UX Bug:** Background threads (`run_ps` and `refresh_sysinfo`) update `self.shared` without calling `egui::Context::request_repaint()`. If the user isn't moving the mouse, live console logs and sysinfo updates don't appear immediately. Also, `refresh_sysinfo` doesn't update `IsOnline` status.
- **Fix:** Store `ctx: egui::Context` (from `cc.egui_ctx.clone()` in `new()`) and call `ctx.request_repaint()` whenever `st.logs`, `st.status`, or sysinfo changes; also parse `IsOnline` in `refresh_sysinfo`.

### 2. Offline Guard on WinUtil Launcher (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (`BtnSysWinUtil`, lines 2634–2636)
- **Fix:** Check `$state.IsOnline -and -not $state.ForceOffline` before launching `irm https://christitus.com/win | iex` and log/warn cleanly when offline.

---

## Audit Pass #26 (2026-12-18 05:13)

### 1. Pending Reboot Detection Gap (`modules/diagnostics.ps1`)
- **File:** `modules/diagnostics.ps1` (lines 276–284)
- **Gap:** `RebootPending` checks CBS and WindowsUpdate keys, but misses `HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\PendingFileRenameOperations` (commonly set by driver/software installers).
- **Fix:** Check `PendingFileRenameOperations` (non-empty) as well when evaluating `RebootPending`.

---

## Audit Pass #27 (2026-12-18 05:28)

### 1. Office Product Key Validation & Index Guard (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (`$getSelectedOfficeParams`, lines 2561–2583)
- **Issues:**
  1. Indexes `$state.OfficeCatalog` and `$ver.Editions` without checking `SelectedIndex -ge 0`.
  2. Does not validate or uppercase `ProductKey` before starting ODT deployment; a typo in the 25-char `XXXXX-XXXXX-XXXXX-XXXXX-XXXXX` key can fail late in ODT setup.
- **Fix:** Guard `SelectedIndex -ge 0`, normalize `ProductKey` to uppercase, and warn/confirm if a non-empty key doesn't match the standard 25-character `5x5` format.

### 2. Clear Feedback on `BtnIsoFetchBuilds` for Server Editions (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (line 2325)
- **Fix:** Log an informative message instead of returning silently when `Fetch Live` is clicked while a Windows Server Evaluation item is selected.

---

## Audit Pass #28 (2026-12-18 05:43)

### 1. CRITICAL `Write-IsoToUsb` Missing `-CustomOptions` Parameter (`modules/iso.ps1`)
- **File:** `modules/iso.ps1` (`Write-IsoToUsb`, lines 216–220 & 284–286)
- **Bug:** `TechFlex-Toolkit.ps1` (lines 2360, 2377) calls `Write-IsoToUsb ... -CustomOptions $TaskParams.CustomOpts`, and line 284 checks `if ($CustomOptions)`, **but `[hashtable]$CustomOptions = $null` is missing from `Write-IsoToUsb`'s `param(...)` block!** Every `Download & Burn to USB` and `Burn Local ISO to USB` click throws `ParameterBindingException` and aborts!
- **Fix:** Add `[hashtable]$CustomOptions = $null` to `Write-IsoToUsb`'s `param(...)` block.

### 2. FAT32 >32 GB USB Format Failure in `Write-IsoToUsb` (`modules/iso.ps1`)
- **File:** `modules/iso.ps1` (lines 239–242)
- **Bug:** `New-Partition -UseMaximumSize` + `Format-Volume -FileSystem FAT32` fails on 64 GB / 128 GB / 256 GB USB drives because Windows refuses to format FAT32 volumes >32 GB.
- **Fix:** Cap the FAT32 partition size at `31.9GB` when `disk.Size -gt 31.9GB` (or use a 1 GB FAT32 boot + NTFS data partition), and check `$LASTEXITCODE` after `dism.exe /Split-Image`.

---

## Audit Pass #29 (2026-12-18 05:58)

### 1. Custom ISO Post-Install Silent Flags & Fresh WinGet Readiness (`modules/iso.ps1`)
- **File:** `modules/iso.ps1` (`Apply-CustomUnattendedToRoot`, lines 487–493)
- **Issues:**
  1. Line 488 hardcodes `'/S'` for all offline `.exe` installers during `FirstLogon`, which fails on InnoSetup (`/VERYSILENT /NORESTART`), Chrome (`/silent /install`), or `.msix` packages. Look up matching `SilentArgs` from `Get-TechFlexAppCatalog`!
  2. Line 491 assumes `winget.exe` is ready immediately on a fresh Windows 11 first logon; prepend a `winget source update` / WinGet availability check and end `postinstall.ps1` with `Stop-Transcript`.

---

## Audit Pass #30 (2026-12-18 06:13)

### 1. `autounattend.xml` Empty Component Tags & Reserved Username Guard (`modules/iso.ps1`)
- **File:** `modules/iso.ps1` (`New-TechFlexAutounattendXml`, lines 330–368)
- *(Note: Verified lines 315–317 already include `BypassStorageCheck`, `BypassDiskCheck`, and `AllowUpgradesWithUnsupportedTPMOrCPU`.)*
- **Issues:**
  1. In `specialize` pass (lines 340–346), if `$SkipOobe` is `$false` or `$ComputerName` is empty, an empty `<component>` node is emitted. Only emit `Microsoft-Windows-Deployment` when `$bypassRun` is non-empty, and `Microsoft-Windows-Shell-Setup` when `$compNameXml` is non-empty.
  2. Creating a `<LocalAccount wcm:action="add">` named `Administrator`, `Guest`, `DefaultAccount`, or `WDAGUtilityAccount` causes Windows Setup to fail in OOBE. Reject/warn on reserved account names before generating `autounattend.xml`.

---

## Audit Pass #31 (2026-12-18 06:28)

### 1. Operator Precedence Bug in `Get-FixableSystemIssues` (`modules/autorepair.ps1`)
- **File:** `modules/autorepair.ps1` (line 109)
- **Bug:** `$DiagReport.BugCheckCount -gt 0 -or $DiagReport.DumpCount -gt 0 -or $DiagReport.Alerts | Where-Object { $_.Category -eq 'Software' }` — in PowerShell, `-or` binds tighter than `|`, so the whole `-or` expression is piped into `Where-Object`. When `BugCheckCount -gt 0` is `$true`, `$true | Where-Object ...` evaluates to `$null` (falsy), suppressing `RepairSystemFiles` on BSOD/dump systems!
- **Fix:** Parenthesize the pipeline: `... -or @($DiagReport.Alerts | Where-Object { $_.Category -eq 'Software' }).Count -gt 0`.

---

## Audit Pass #32 (2026-12-18 06:43)

### 1. Stale Battery Report & UEFI Reboot Feedback (`modules/sysutils.ps1`)
- **File:** `modules/sysutils.ps1` (`Invoke-BatteryReport`, lines 127–135; `Invoke-PowerAction`, line 149)
- **Issues:**
  1. `Invoke-BatteryReport` does not delete a pre-existing `%TEMP%\battery-report.html` or check `$code -eq 0`, so on a desktop PC it can reopen a stale report from an earlier run.
  2. `Invoke-PowerAction 'UEFI'` (`shutdown /r /fw /t 0`) gives no feedback if the machine is booted in Legacy BIOS mode (where `/fw` is unsupported).

### 2. Windows Home BitLocker Cmdlet Guard (`modules/security.ps1`)
- **File:** `modules/security.ps1` (line 127)
- **Fix:** Check `Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue` before calling it (avoids unnecessary exception on Windows Home editions).

---

## Audit Pass #33 (2026-12-18 06:58)

### 1. CmdHub PowerShell ErrorRecord Logging (`modules/cmdhub.ps1`)
- **File:** `modules/cmdhub.ps1` (`Invoke-TechFlexCustomCommand`, lines 127–133)
- **Bug:** `& $sb 2>&1` converts PowerShell `ErrorRecord` objects into plain strings logged with `'INFO'`, and always ends with `'PowerShell command completed.' 'OK'` even when errors occurred.
- **Fix:** Check `if ($_ -is [System.Management.Automation.ErrorRecord])` before `Out-String -Stream` to log errors with `'ERR'` and report `'WARN'` if any errors occurred.

---

## Audit Pass #34 (2026-12-18 07:13)

### 1. Automatic `$args` Shadowing & `.zip` Listing in `modules/apps.ps1`
- **File:** `modules/apps.ps1` (`Install-ToolkitApp` line 174, `Get-OfflineRepositorySummary` line 122)
- **Fixes:**
  1. Rename `$args` -> `$installArgs` on line 174 to avoid shadowing PowerShell's automatic `$args` variable.
  2. Include `.zip` in `Get-OfflineRepositorySummary` and `Find-OfflineInstaller` alongside `.msi`/`.exe`/`.msix` so portable tools downloaded by `winget download` appear in the Offline Repository table and are extractable.

---

## Audit Pass #35 (2026-12-18 07:28)

### 1. Documentation Sync for `v1.5.14` (`README.md`)
- **File:** `README.md`
- **Updates Needed at 11:00 AM:**
  - Document `.zip` portable extraction support in `OfflineApps/` (line 83), `TargetReleaseVersion` pinning in Update Control, BitLocker Recovery Key + `winget export` + Edge/Firefox bookmark backups in `Backup & Migration`, `CmdHub` (75+ categorized CMD/PowerShell commands), and full `TechFlex-Toolkit-Rust.exe` parity (including `CmdHub`, Custom ISO/USB, Office `ODT2013`/lang/arch, and `Copy Log`).
  - Refresh/verify sanitized screenshots (`TECH-WORKSTATION-01` simulated environment) if any UI tabs changed.

---

## Audit Pass #36 (2026-12-18 07:43)

### 1. CRITICAL Rust UI Missing Hebrew Font Glyphs (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (`TechFlexRustApp::new`, line 65)
- **Bug:** `egui` 0.29's built-in default font does not include Hebrew Unicode glyphs (`U+0590..U+05FF`), so Hebrew labels (`רשת ואבחון`, `חבילות אופיס`, etc.) render as missing-glyph boxes (`□□□`).
- **Fix:** In `TechFlexRustApp::new(cc, ...)`, load `C:\Windows\Fonts\segoeui.ttf` (falling back to `arial.ttf` or `tahoma.ttf`) into `egui::FontDefinitions` as a `Proportional` fallback and call `cc.egui_ctx.set_fonts(fonts)`.

---

## Audit Pass #37 (2026-12-18 07:58)

### 1. Rust Console `Monospace` Hebrew Fallback & Version/Culture Init (`rust-ui/src/main.rs`)
- **File:** `rust-ui/src/main.rs` (lines 65–93)
- *(Correction to Pass #36: `segoeui.ttf` is already loaded for `FontFamily::Proportional` on lines 68–77, NOT missing there.)*
- **Actual Bug:** `FontFamily::Monospace` (used by the live console on line 279) has **no** Hebrew fallback font, so Hebrew log lines from AI Agent / Auto-Fix render as `□□□`. Load `cour.ttf` (Courier New, which includes Hebrew) or push `segoe_ui` as fallback in `FontFamily::Monospace`.
- **Minor:** Update `v1.5.12` on line 81 to `v1.5.14` and auto-detect Hebrew Windows UI culture on startup.

---

## Audit Pass #38 (2026-12-18 08:13)

### 1. App Search Filter Wipes Checked Selections (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (line 2507)
- **Bug:** `TxtAppsSearch.Add_TextChanged` calls `& $buildAppCards`, which recreates all checkboxes and erases any apps the user already checked before searching!
- **Fix:** Maintain `$state.SelectedAppIds` (`HashSet[string]`) updated via checkbox `Checked`/`Unchecked` events and restore checked states in `$buildAppCards` (fixes both search filtering and theme toggling).

### 2. Safe Clipboard Copy & Read-Only Winstall Export (`TechFlex-Toolkit.ps1`)
- **File:** `TechFlex-Toolkit.ps1` (lines 2482–2490, 2555)
- **Fix:** Wrap `[System.Windows.Clipboard]::SetText` in a safe helper (handling empty strings and `CLIPBRD_E_CANT_OPEN` lock exceptions), and fall back to Desktop/Documents if `$script:AppRoot` is read-only during `BtnAppsWinstallExport`.

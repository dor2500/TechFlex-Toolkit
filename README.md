<div align="center">

# 🛠️ TechFlex Toolkit

**Production-Ready Bilingual (עברית RTL / English LTR) IT Technician & System Deployment Suite**  
**ערכת כלים מקצועית ודו-לשונית לטכנאי IT, תיקון רשתות, התקנות תוכנה ופריסת אופיס (אונליין ואופליין)**

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B%20%7C%20WPF-0284C7?style=for-the-badge&logo=powershell&logoColor=white)](https://github.com/dor2500/TechFlex-Toolkit)
[![Windows](https://img.shields.io/badge/Windows-10%20%2F%2011-0F172A?style=for-the-badge&logo=windows&logoColor=38BDF8)](https://github.com/dor2500/TechFlex-Toolkit)
[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-22C55E?style=for-the-badge)](LICENSE)

### 🇮🇱 [למדריך המלא בעברית לחצו כאן ← README.he.md](README.he.md)

---

### ⚡ Quick Online Run (One-Liner) / הרצה מהירה אונליין

Run directly from an **Administrator PowerShell** window (auto-elevates if needed):  
הריצו ישירות מתוך חלון **PowerShell** (מבקש הרשאות מנהל אוטומטית):

```powershell
irm dor2500.github.io/tf | iex
```

Or download **[TechFlex.cmd](https://github.com/dor2500/TechFlex-Toolkit/releases/latest/download/TechFlex.cmd)** and double-click it.
Prefer an EXE? **[TechFlex-Online.exe](https://github.com/dor2500/TechFlex-Toolkit/releases/latest/download/TechFlex-Online.exe)** does the same: it opens PowerShell and runs the command above.

Full address (same thing):
```powershell
irm https://raw.githubusercontent.com/dor2500/TechFlex-Toolkit/main/run.ps1 | iex
```

**Universal Bypass One-Liner (works on ANY fresh Windows PC, CMD, PowerShell, or `Win+R`, even with `Restricted` ExecutionPolicy):**
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; irm 'https://raw.githubusercontent.com/dor2500/TechFlex-Toolkit/main/run.ps1' | iex"
```

</div>

---

## 📸 Screenshots / צילומי מסך

| English (LTR) — Network & Diagnostics | עברית (RTL) — רשת ואבחון |
| :---: | :---: |
| ![English Network](docs/screenshots/en-network.png) | ![Hebrew Network](docs/screenshots/he-network.png) |

| Pro Tools - Extended mode (EN) | כלי Pro - מצב מורחב (עברית) |
| :---: | :---: |
| ![Pro Tools](docs/screenshots/en-protools.png) | ![כלי Pro](docs/screenshots/he-protools.png) |

| Pi Agent - AI (EN) | סוכן Pi - AI (עברית) |
| :---: | :---: |
| ![English Pi Agent](docs/screenshots/en-piagent.png) | ![Hebrew Pi Agent](docs/screenshots/he-piagent.png) |

| Software & Store (Hybrid Engine) | התקנות תוכנה וחנות (עברית) |
| :---: | :---: |
| ![English Software](docs/screenshots/en-software.png) | ![Hebrew Software](docs/screenshots/he-software.png) |

| Microsoft Office Deployment | כלי מערכת מהירים (עברית) |
| :---: | :---: |
| ![English Office](docs/screenshots/en-office.png) | ![Hebrew System Tools](docs/screenshots/he-systools.png) |

| Light Mode (Fluent Light) | Windows & Server ISO + USB Creator |
| :---: | :---: |
| ![English Light Mode](docs/screenshots/en-light.png) | ![Windows ISO & USB](docs/screenshots/en-iso.png) |

| Drivers, BIOS & Hardware | Security, Startup & Users |
| :---: | :---: |
| ![Drivers & Hardware](docs/screenshots/en-drivers.png) | ![Security & Startup](docs/screenshots/en-security.png) |

| Pro Toolbox (Light) | ארגז כלים מקצועי (עברית) |
| :---: | :---: |
| ![Pro Toolbox](docs/screenshots/en-toolbox-light.png) | ![ארגז כלים](docs/screenshots/he-toolbox.png) |

| IP Scanner | סורק רשת (עברית) |
| :---: | :---: |
| ![IP Scanner](docs/screenshots/en-ipscanner.png) | ![סורק רשת](docs/screenshots/he-ipscanner.png) |
| ![Open Source Guide](docs/screenshots/en-opensource.png) | ![קוד פתוח ומדריכים](docs/screenshots/he-opensource.png) |

---

## 🆕 What's New in v1.22.0: First Setup Wizard

- **First Setup Wizard** (Toolbox, first item): prepare a new/customer PC in one click. Profiles: Home customer / Office / Gaming, with a preview to tick each step on/off — restore point, Windows Update + drivers (OEM tool first, no SDIO by default, separate BIOS approval), base apps via winget per profile, bloatware removal, settings (file extensions, NumLock, performance, no Start ads), health check (disk, battery, BitLocker, Defender) and a customer summary report. Every step is skippable and a failed step never stops the rest.

## What's New in v1.21.2: AnyDesk/RustDesk removed

- **AnyDesk and RustDesk integration removed** (embedded screen, connect, unattended password, catalog/guide entries, Pro tools). Remote Support now offers Quick Assist, Remote Desktop (mstsc), Enable/Disable RDP and the IP scanner.

## What's New in v1.21.1: LAN status page & RustDesk hardening

- **LAN status page (lab-status-web):** binds to this PC's LAN address instead of all interfaces, shows a clear unencrypted-HTTP warning (English + Hebrew), and automatically removes its firewall rule and urlacl when the window closes or on error.
- **RustDesk password warning:** RustDesk only accepts a password on the command line (visible in the process command line locally); this is now documented in code. AnyDesk already sends its password via stdin. Prefer a one-time password or typing it in the RustDesk window.

## 🆕 What's New in v1.21.0: driver source control, BIOS confirmation & driver report

- **Driver source buttons:** new Toolbox options — OEM tool only, Windows Update only, and everything except SDIO (Hebrew + English), next to the existing all-sources auto-install.
- **BIOS confirmation:** before the OEM tool may install BIOS/firmware updates, TechFlex now asks separately; choosing No still installs regular drivers. AC-power and BitLocker pre-flight checks unchanged.
- **Driver report:** every auto-driver run saves a report under `Reports\driver-report-<PC>-<date>.txt` listing sources used, changed devices with provider/version before -> after, and the full run log; the path is printed in the log.
- **Defender exclusion opt-out:** `run.ps1 -NoDefenderExclusion` or `TECHFLEX_NO_DEFENDER_EXCLUSION=1` skips adding the Defender exclusion for the toolkit folder.

## 🆕 What's New in v1.19.2: security & trust

- New **Security & trust** section (README, Hebrew README, site and SECURITY.md): unsigned-build disclosure, SHA-256 verification, process-scoped execution-policy guidance, exact AnyDesk/RustDesk wording (never installed silently; only after an explicit Install/connect click), and a false-positive reporting guide asking for the exact detection name, version, flagged file and screenshot/log (issue #9, from The Windows Forum / DevHunt feedback).
- Release workflow now publishes a `SHA256SUMS.txt` asset with the SHA-256 hash of every release file.

## 🔐 Security & trust — read before downloading

- **Open source, currently unsigned.** TechFlex Toolkit is open source under the **AGPL-3.0** license, so you can inspect exactly what runs. The release EXE files do **not** have a code-signing certificate yet, so Windows SmartScreen and some antivirus/anti-malware scanners may warn about or flag them — unsigned PowerShell-based tools commonly trigger heuristic detections. That warning alone does not prove a file is malicious, and it also does not prove it is safe: verify the download (below) and read the source if in doubt. See the [code signing policy](CODE_SIGNING_POLICY.md) and [SECURITY.md](SECURITY.md).
- **Verify your download (SHA-256).** Every release from v1.19.2 publishes a `SHA256SUMS.txt` asset next to the EXE/ZIP/CMD files. In PowerShell, compare:
  ```powershell
  Get-FileHash .\TechFlex-Toolkit.exe -Algorithm SHA256
  Get-Content .\SHA256SUMS.txt
  ```
  The hash for the file you downloaded must match the line in `SHA256SUMS.txt` exactly. If it does not match, delete the file and download it again from the official release page.
- **Execution policy stays process-scoped.** The one-liners use `-ExecutionPolicy Bypass` for that single PowerShell process only; it does not change the machine-wide or user policy, and it ends when the window closes. Do **not** permanently lower your system-wide execution policy (for example `Set-ExecutionPolicy Unrestricted -Scope LocalMachine`) to run TechFlex — it is not needed.
- **No AnyDesk/RustDesk integration.** Removed in v1.21.2; TechFlex does not download, install or launch them. Remote support is Quick Assist / RDP only.
- **What changes on your PC?** Read-only tools only read. Tools marked CHANGE ask for confirmation first and can be previewed with `-DryRun` where supported; nothing is changed just by opening the app (apart from its own settings folder and, when permitted, a Defender exclusion for that folder only).
- **Reporting a scanner detection (false positive).** Please open an issue with: the exact **detection name**, your **TechFlex version**, the **flagged file**, the scanner name/version, and a **screenshot or log**. With the exact detection name we can submit a false-positive report to the vendor; without it, there is nothing precise to submit.

## 🆕 What's New in v1.19.1: README corrections

- Documentation fix reported in issue #3: the What's New sections are back in version order (v1.19.1 down to v1.6.0, instead of the newest notes being nested under v1.6.0), and the CmdHub feature count now says 1,358 commands instead of 69+.

## 🆕 What's New in v1.19.0: faster start & a more reliable launcher

- the menu now opens about 2.5 seconds sooner — building the 582-tool Pro catalog no longer rescans the whole list on every entry (an O(n²) load that cost ~2 s is now O(1)), cutting module load from ~3.3 s to ~0.6 s. The `irm | iex` launcher no longer stops before the app opens on PCs whose user name makes `%TEMP%` a short 8.3 path (e.g. a Hebrew user name → `C:\Users\5D7A~1\…`): it uses the long temp path and never lets cleanup abort the launch. If the toolkit is blocked during startup it now prints the exact Microsoft Defender threat name instead of closing silently, and it adds a Defender exclusion for its own folder only (never a drive or user root; skipped silently if tamper protection blocks the change).

## 🆕 What's New in v1.18.0: hour-scan expansion (+229 options)

- Magic Lab II adds 46 original native READ tools (PATH Doctor, Wake-Up Culprit, Sleep Blocker, Boot/Logon Autopsy, Pending Reboot X-Ray, Update Failure Translator, Driver Time Capsule, Audio/Camera-Mic/Display doctors, Keyboard Layout Chaos, Time Drift, Proxy Trap, Hosts Watchdog, Mapped Drive Doctor, Listening Port Owner, Local Admin Census, Startup Court, OneDrive/Outlook doctors, Default App and Context Menu audits, Event Log Noise Court, Battery Truth, Temp Profile Alarm, VPN/DNS/Wi-Fi/Ethernet/Bluetooth doctors, Defender/Firewall/Remote Exposure/Root CA/Service Risk audits, Orphan Tasks, Disk Prophet, RAM Slot Map, Thermal Witness, Search Indexer, Browser Bloat, Teams Tangle, Encryption Posture and Restore Guardian; capped scans, no secrets, recovery keys never shown); 32 new OPENS cards (Microsoft portals and diagnostics, Update Catalog, Google Admin Toolbox, VirusTotal, Have I Been Pwned, MXToolbox, DNS Checker, SSL Labs, speed tests, regex101, crontab.guru, ExplainShell, NVD, CISA KEV, urlscan, SecurityHeaders, crt.sh and Dell/HP/Lenovo/ASUS/AMD/NVIDIA official support); app catalog grew to 321 winget tools (240 open-source) with WhyNotWin11, NAPS2, scrcpy, adb Platform Tools, SSHFS-Win, DiskSpd, cloudflared, Syft, Cosign, Gitleaks, HxD, duf, micro, ExifTool, aria2, five more Sysinternals tools, UsbTreeView, KDE Connect, Trivy, mkcert, osquery, Sandboxie Plus, DuckDB, difftastic, bottom, NotepadNext, just, DB Browser for SQLite, Typst, MKVToolNix, Far Manager, ksnip, Raspberry Pi Imager, ILSpy, WinDbg, Inno Setup, NSIS, Stirling PDF, MediaInfo, Wget, HWMonitor and Dell/HP/Lenovo/Intel/Seagate vendor tools, each winget ID verified against winget-pkgs, warnings on the cards); CmdHub grew to 1,358 curated commands   (+100: Settings panels, diagnostics, AD/Entra/Intune, Defender/BitLocker/TPM status, Hyper-V, storage/power, printers/Office/browsers, event logs, registry). Toolbox is now 276 tools. Lightweight as always: no bundled binaries, no download-and-run.

## 🆕 What's New in v1.17.1: fixes & polish

- corrected open-source counts (200 tools, 38 recommended picks) in README/site; Magic Lab snapshot/compare no longer fail on missing CIM data or a corrupt snapshot file; `lab-remote-run` now preflight-checks the chosen tool and explains clearly when it depends on local TechFlex files instead of failing remotely, validates/dedupes computer names; `lab-usb-guard` handles UNC/no-drive-letter roots and always cleans its speed-test file; `lab-version` tolerates non-numeric tags; new smoke tests lock catalog counts, recommended IDs and version-badge consistency.

## 🆕 What's New in v1.17.0: Magic Lab

- 28 original native Toolbox options in a new Magic Lab category (198 tools, 10 categories): Time Machine snapshot/compare, Why Is It Slow, What Changed Yesterday, Internet Blame Game, Crash Detective, Blue Screen Story, certificate/password expiry radars, scheduled-task time bombs, zombie services, ghost devices, disk treasure map, desktop chaos score, old/duplicate downloads preview, Printer Whisperer, Meeting Ready Check, PC Handover Card, redacted support bundle, Find My PC beep, Boss Key, Focus Mode, Screen Flashlight, Mouse Finder, Wi-Fi Identity Card, USB Trust Check and Panic Button Report. Lightweight: built-in Windows/PowerShell only, no bundled binaries, no download-and-run, no secrets in reports.

## 🆕 What's New in v1.16.0: many more CMD/PowerShell commands

- CmdHub curated catalog grew from 840 to 1,258 commands (418 new: network/DNS, system/hardware, repair/disk, processes/services, event logs/updates, security/firewall/certificates, packages/PowerShell, files/text, users, domain, remote/SSH, power, printers, Wi-Fi, performance, Office, WSL, display/audio, registry, Windows Settings panels and tweaks), each with a per-command icon; 18 new icon topics (certificates, hashes, clipboard, SSH, VPN, SMB, Kerberos, time, JSON/CSV, activation and more).

## 🆕 What's New in v1.15.0: many more options

- app catalog grew to 270 winget tools (Winhance, Sophia Script, SDIO, HiBit, GSmartControl, ConfigureDefender, dnscrypt-proxy, AdGuard Home, ZeroTier, WindTerm, Winget-AutoUpdate, topgrade, Veeam Agent, YARA-X, LatencyMon, NetSetMan, YubiKey Manager and 15 NirSoft tools), 10 advanced OPENS cards (MeshCentral, Pangolin, Hayabusa, capa, Velociraptor, TinyWall, PSAppDeployToolkit, PingCastle, IntuneWinAppUtil, Rescuezilla) and 70 native Toolbox options (restore point, Defender/SFC/DISM/CHKDSK, network reset, audits, exports, Windows features and classic panels). All lightweight: no bundled binaries, no download-and-run.

## 🆕 What's New in v1.14.3

- Fully light themes (Light / Paper / Mint), including the console and log colours.

## 🆕 What's New in v1.14.2

- A distinct icon next to every CmdHub command, chosen by what the command does.

## 🆕 What's New in v1.14.1

- Button-by-button audit fixes: external OPENS tools got their own Toolbox category, safer installer file patterns, CmdHub de-duplication and Pro-tool safety fixes.

## 🆕 What's New in v1.14.0

- 21 new lightweight tools: 17 winget catalog additions and 4 external OPENS cards (Sniffnet, ServiWin, AD Explorer, Policy Analyzer).

## 🆕 What's New in v1.13.0

- License changed from MIT to AGPL-3.0. Argus and Deskflow joined the winget catalog; TailRemote and CyberChef are external OPENS cards (nothing extra bundled).

## 🆕 What's New in v1.12.3

- AnyDesk and RustDesk were removed from the app catalog; remote support works with already-installed tools only.

## 🆕 What's New in v1.12.2

- No more automatic download/install of remote-support tools, and the portable build now loads its modules even when PowerShell script execution is restricted (process-scoped bypass).

## 🆕 What's New in v1.12.1

- **12 colour themes:** Dark, Light, Midnight, Nord, Dracula, Forest, Ocean, Sunset, Rose, Paper, Mint and High contrast. Pick one from the theme button in the header; it is remembered.
- **240 free tools, 212 of them open source,** in the Apps page side menu, in 8 clear groups plus *★ Recommended open source* (38 picks): system & disks, desktop & comfort, security & privacy, network/remote & backup, terminal & CLI, dev & local AI, office & documents, media & graphics. Every ID was checked in winget.
- **Every app card has an icon and a one-line description** in Hebrew or English. In Hebrew the cards read right to left.
- **The Rust edition is paused:** `TechFlex-Toolkit-Rust.exe` is no longer in the release or the ZIP. Its source stays in `rust-ui/`.
- **Code signing:** see the [code signing policy](CODE_SIGNING_POLICY.md).
- **Smart App Control:** the EXE files are not code-signed yet, so on PCs with Windows Smart App Control turned on, Windows blocks them. Use `irm dor2500.github.io/tf | iex` there; it always works.
- **TechFlex-Online.exe:** a small EXE that opens PowerShell and runs the short command. It is also in the portable ZIP.
- **15 more ideas (#449-#463)** added to Pro Tools, now **582 tools**: auto-logon with the password kept as an LSA secret, pending servicing locks (pending.xml, RebootPending), delete a locked file at restart, NTFS health (MFT, USN journal, corruption events), RAM slots and dual-channel check, camera Frame Server restart, Wi-Fi drop reasons, busy `svchost` split into services, remote-support pre-flight, a temporary admin that deletes itself, and an SSL-inspection check. `sto-takeown` now backs up permissions first; `sto-dism-source` finds a matching ISO in `OfflineISOs` by itself.
- The ideas table in [docs/PRO_TOOLS.md](docs/PRO_TOOLS.md#ideas) now covers all 463 ideas: 445 built, 17 partial, 1 not built (#61, a Linux edition).

## 🆕 What's New in v1.12.0: Extended mode with 570 Pro Tools

- **Standard / Extended switch** in the title bar. Standard looks as before. Extended adds a **Pro Tools** page with **570 technician tools** in 12 categories: network, security, storage, hardware, Windows, updates and licensing, apps, Office, printers, domain and enterprise, backup and migration, lab and reports. The full list is in **[docs/PRO_TOOLS.md](docs/PRO_TOOLS.md)**.
- Every tool is marked **READ** (only looks), **CHANGE** (TechFlex shows exactly what it will change and asks first) or **OPENS**. A **Dry-run** checkbox and a **Preview plan** button show the plan without changing anything. Tools whose output contains secrets (BitLocker keys, Wi-Fi keys, license keys) are marked ⚠️ and ask before showing them.
- **Ctrl+K** search works in both modes, in English or Hebrew, by name, category or idea number. Also: **Enter** runs, **Ctrl+R** repeats the last tool, **Esc** cancels, **Ctrl+1..9** switches pages, **F5** refreshes.
- **Suggested for this PC**: a quick read-only scan offers the tools that fit (low disk space, device errors, Defender off, pending restart, Fast Startup with long uptime, recent crashes). Also favorites, recent tools, and profiles (field tech / enterprise / lab).
- Output can be copied as is, **copied with private details hidden** (names, IPs, MACs, emails, keys), or saved to a file.
- **Pi Agent** can now run any of the **221 read-only Pro tools** by itself, with private details masked before they reach the model. It never gets change tools or sensitive tools. Pi also works with a **local AI server** (Ollama, LM Studio, llama.cpp, Jan) with no internet and no key.
- **Command line** for RMM / Intune / scheduled tasks: `TechFlex-Toolkit.ps1 -Pro sto-smart,hw-temps -Json` (`-DryRun`, `-ProArgs "Name=value"`, `-ProList`).
- Highlights: service tickets with time tracking and an HTML customer report, before/after report, QA sign-off before handing back a PC, rescue bundle before formatting, encrypted RDP/SSH pack and technician vault (AES-256), workflows that continue after a restart, Ventoy and autounattend templates, Wi-Fi export and import, privacy DNS (DoH) with undo, internal TLS certificates, crash alerts to Teams / Slack / Discord, a phone status page, plugins (`plugins\*.ps1`), and an "Analyze with TechFlex" Explorer right-click menu.
- Language packs: any `languages\<code>.json` file is picked up by the language button.
- **Honest status:** of the 448 ideas in the plan, 429 are built and 17 are partly built. The table at the end of [docs/PRO_TOOLS.md](docs/PRO_TOOLS.md) says what each partial one does. Two are not built: a native Rust check engine and a Linux live-USB edition.

## 🆕 What's New in v1.11.0

- **Pi Agent checks the PC by itself.** Describe the problem (e.g. *"my internet is slow"*) and Pi picks the checks that fit and runs them: network settings, ping and packet loss, DNS speed, download speed, CPU / RAM load, disks, startup programs, event-log errors, blue screens, Windows updates, driver problems, Defender / firewall. It then explains the cause and the fix. Up to 3 rounds of checks per question; the console shows every result.
- The checks are a fixed, **read-only** list inside TechFlex. The AI can only name a check from it; it never runs commands of its own (Claude Code runs with its own tools turned off). No passwords, Wi-Fi keys or product keys are read.
- Hebrew chat now reads right-to-left.
- The **Deep Diagnostics (BSOD)** page was removed from the menu; the blue-screen check is part of Pi Agent.

## 🆕 What's New in v1.10.0

- **Windows 10 1607** is back on the ISO page (build 14393.447, Hebrew included). Its catalog is gone from Microsoft, so TechFlex carries the list of the 101 1607 ESDs still on Microsoft's update server, each checked by SHA1. In English only the N edition is left. 1507 and 1511 were deleted by Microsoft and can't be offered.

![Pi Agent](docs/screenshots/en-piagent.png)
- **Pi Agent (AI)** page (contributed in [PR #1](https://github.com/dor2500/TechFlex-Toolkit/pull/1)): chat with an AI about PC problems. Use OpenRouter with your own API key (stored encrypted with DPAPI; default model: latest DeepSeek Flash), or Claude Code / Codex / Gemini CLI when they are installed and logged in on the PC. It only chats; it never runs commands by itself.

## 🆕 What's New in v1.9.2

- Software & Store opens straight on **winstall - all apps**; the separate "TechFlex catalog" tab was removed.

## 🆕 What's New in v1.9.1

- **RustDesk on the same screen.** Remote Support now has an **AnyDesk | RustDesk | IP Scanner** switch. RustDesk gets the same page: your ID, status, connect with optional password or file transfer, recent connections (with host name, user and OS), unattended password, and its session shown inside TechFlex without its tab bar.
- **Closing TechFlex closes AnyDesk/RustDesk:** the live session ends and every AnyDesk/RustDesk window TechFlex opened is closed. The background service that serves incoming connections keeps running.
- **Missing tools are installed, not just downloaded:** the official signed AnyDesk (or RustDesk from its GitHub releases, signature checked) is installed on first connect or with the new **Install** button. Without admin rights a portable copy is used.
- AnyDesk's own title bar is now hidden by default inside TechFlex.

| RustDesk | AnyDesk |
|---|---|
| ![RustDesk](docs/screenshots/en-rustdesk.png) | ![AnyDesk](docs/screenshots/en-remote.png) |

## 🆕 What's New in v1.9.0

- **A new Remote Support screen, made by TechFlex.** AnyDesk now works in the background: no AnyDesk window, license banner or news on the page.
  - **This computer:** your AnyDesk ID in large type with **Copy**, an online/offline status, alias and version, an alert while someone is connected to this PC, and **unattended access** (set an AnyDesk password, needs admin).
  - **Connect:** ID (or LAN IP) + optional password, **Connect** or **File transfer**, and an **Open in full screen** option. If the connection fails, you get AnyDesk's reason on the page.
  - **Recent connections:** every device you connected to or that connected to you, with address-book names, direction, count and time. Click to fill the ID, double-click to connect.
  - **During a session** the page shows only the remote screen, with TechFlex's own bar: a session timer, **Full screen**, **Hide AnyDesk bar**, **Pop Out** and **End session**.
- [docs/MENU.md](docs/MENU.md) covers every button on the new screen.

| Remote Support | Connecting |
|---|---|
| ![Remote Support](docs/screenshots/en-remote.png) | ![Session](docs/screenshots/en-remote-session.png) |

## 🆕 What's New in v1.8.0

- **All of winstall.app inside TechFlex.** The **winstall - all apps** tab is now built like the site:
  - All **17,455 apps** with their icons and descriptions, as cards, 60 at a time with **Load more**.
  - The site's menu: All apps, Trending, 14 categories (Browsers, AI, Development, Games...) and **698 community packs**.
  - **A page for every app:** full description, publisher, license, tags, website, the install command, and a **version picker** with every version winget has.
  - **A page for every community pack:** all its apps, **Add all to my pack** or **Install this pack now**.
  - **+** on any card adds it to **My pack** (now with icons). The pack installs in one click, each app at the version you picked.
  - **Search Microsoft Store too** finds Store apps as well, and **Import** also accepts a winstall.app pack link.
- [docs/MENU.md](docs/MENU.md) covers all the new buttons.

| All apps | App page | Community packs |
|---|---|---|
| ![winstall](docs/screenshots/en-winstall.png) | ![App page](docs/screenshots/en-winstall-app.png) | ![Packs](docs/screenshots/en-winstall-packs.png) |

## 🆕 What's New in v1.7.3

- **winstall inside TechFlex:** Software & Store got a **winstall - all apps** tab: search, build a pack and install it all at once, save it as a `.ps1` or a `winget import` JSON, or update every installed app.
- **TechFlex full screen for AnyDesk:** the **Full screen** button moves the session into a full-screen TechFlex window (not AnyDesk's own full screen), with a thin bar and **Exit full screen (Esc)**.
- If an AnyDesk window can't be embedded (for example, it runs as administrator while TechFlex doesn't), TechFlex now starts its own copy instead of showing an empty area.
- **[docs/MENU.md](docs/MENU.md)**: a detailed Hebrew guide to every page, button and option in the menu.

## 🆕 What's New in v1.7.0: a completely new look

- **New window design:** the Windows title bar is replaced by the app's own. The sidebar now runs the full height of the window with the logo on top. The pages sit on a rounded workspace sheet, and the title bar shows where you are (for example "Maintenance > Drivers & Hardware").
- **New colours:** a violet accent on a deep charcoal background in dark mode, and a soft off-white in light mode. The log panel stays dark in both, so it is always easy to read.
- **Restyled controls:** buttons, text and password fields, dropdowns, check boxes, tables, scrollbars and tooltips all have new rounded styles with clear hover and focus states. The active page is marked with an accent bar in the sidebar.
- **Info cards** for computer name, IP, MAC and Windows version, each with an icon, plus a tooltip for the full Windows version.
- **Layout fixes:** the Diagnostics buttons get their own row, so the description is no longer cut off. In Hebrew, English program names in the software list keep their brackets the right way round.

## 🆕 What's New in v1.6.1

- **Any Windows release:** the ISO page now offers every Windows 11 (21H2–24H2) and Windows 10 (1607–22H2) release, straight from Microsoft's official Media Creation Tool catalogs (SHA1-verified, Hebrew included).
- **Clearer console:** a progress card above the log shows the current step ("Step 2 of 5"), a plain-language title, a big progress bar with %, size, speed and time left, then "Done" or the reason it failed. The log itself is taller.
- **Drivers & Hardware no longer freezes the app** (~13 s on every visit): it loads in the background and now also lists disks and their health, network adapters and devices with driver problems, plus a Device Manager button. Security & Startup had the same ~7 s freeze, also fixed.
- Building an ISO without admin rights now stops immediately with an explanation instead of after a 4 GB download.
## 🆕 What's New in v1.6.0 / מה חדש

- **🖥️ Remote Support with AnyDesk embedded in the app (`modules/remote.ps1`)**: TechFlex has its own remote-support screen and AnyDesk works in the background: your ID, online status, unattended-access password, connect (with optional password or file transfer) and recent connections. A session opens as a clean AnyDesk session window (`--plain`) that TechFlex hosts inside the page, with Full screen / Hide AnyDesk bar / Pop Out / End session. AnyDesk/RustDesk must already be installed; TechFlex does not download or install remote-support tools. Also: Quick Assist, mstsc, and Enable/Disable RDP (NLA + firewall rule). **Pop Out** moves a session to its own window; closing TechFlex hands a live session back instead of killing it.
- **🧰 Pro Toolbox (`modules/toolbox.ps1`)**: 276 one-click tools in 10 searchable categories:
  - **Quick Fixes:** Explorer restart, icon cache, print spooler, time sync, Store/WinGet repair, search index, WMI, Start/Settings re-register, Office quick repair.
  - **Windows Tweaks:** classic context menu, file extensions, Bing/Copilot/Recall off, End Task, power plans, Fast Startup/hibernation, NumLock.
  - **Network Pro:** DNS benchmark and presets, saved Wi-Fi passwords, public IP, speed test, listening ports, tracert, hosts check/reset.
  - **Backup & Export:** pre-format rescue bundle, BitLocker keys, winget bundle, drives & printers, HTML health report.
  - **System Info:** OEM key and activation, SMART, RAM modules, uptime, top event errors, domain/Entra, RDP audit.
  - **Hardware Tests:** dead pixel, keyboard, speakers, camera, mic.
  - **Windows Features:** .NET 3.5, Sandbox, WSL, Hyper-V, Telnet.
  - **Classic Panels:** 14 shortcuts, plus a God Mode folder.
  - **v1.20.0 Open Source Guide + Auto Motherboard & Driver Installer:** a new Open Source Guide page with 54 common open-source programs in 9 categories ([docs/OPEN_SOURCE.md](docs/OPEN_SOURCE.md)), plus one-click **Scan Motherboard & Drivers Online** and **Auto-Scan, Download & Install All** on the Drivers & Hardware page (detects motherboard/BIOS/chipset/GPU/network/missing drivers, creates a restore point, downloads & installs Windows Update WHQL drivers, runs/installs Dell/Lenovo/HP OEM tools, and runs Snappy Driver Installer Origin online driverpacks automatically). Five catalog entries whose winget ID does not exist are fixed, closed-source freeware tools are labelled as such, Hebrew counters read properly, and four duplicate CmdHub commands are replaced.
  - **v1.19.0 faster start & a more reliable launcher:** the menu now opens about 2.5 seconds sooner — building the 582-tool Pro catalog no longer rescans the whole list on every entry (an O(n²) load that cost ~2 s is now O(1)), cutting module load from ~3.3 s to ~0.6 s. The `irm | iex` launcher no longer stops before the app opens on PCs whose user name makes `%TEMP%` a short 8.3 path (e.g. a Hebrew user name → `C:\Users\5D7A~1\…`): it uses the long temp path and never lets cleanup abort the launch. If the toolkit is blocked during startup it now prints the exact Microsoft Defender threat name instead of closing silently, and it adds a Defender exclusion for its own folder only (never a drive or user root; skipped silently if tamper protection blocks the change).
  - **v1.18.0 hour-scan expansion (+229 options):** Magic Lab II adds 46 original native READ tools (PATH Doctor, Wake-Up Culprit, Sleep Blocker, Boot/Logon Autopsy, Pending Reboot X-Ray, Update Failure Translator, Driver Time Capsule, Audio/Camera-Mic/Display doctors, Keyboard Layout Chaos, Time Drift, Proxy Trap, Hosts Watchdog, Mapped Drive Doctor, Listening Port Owner, Local Admin Census, Startup Court, OneDrive/Outlook doctors, Default App and Context Menu audits, Event Log Noise Court, Battery Truth, Temp Profile Alarm, VPN/DNS/Wi-Fi/Ethernet/Bluetooth doctors, Defender/Firewall/Remote Exposure/Root CA/Service Risk audits, Orphan Tasks, Disk Prophet, RAM Slot Map, Thermal Witness, Search Indexer, Browser Bloat, Teams Tangle, Encryption Posture and Restore Guardian; capped scans, no secrets, recovery keys never shown); 32 new OPENS cards (Microsoft portals and diagnostics, Update Catalog, Google Admin Toolbox, VirusTotal, Have I Been Pwned, MXToolbox, DNS Checker, SSL Labs, speed tests, regex101, crontab.guru, ExplainShell, NVD, CISA KEV, urlscan, SecurityHeaders, crt.sh and Dell/HP/Lenovo/ASUS/AMD/NVIDIA official support); app catalog grew to 321 winget tools (240 open-source) with WhyNotWin11, NAPS2, scrcpy, adb Platform Tools, SSHFS-Win, DiskSpd, cloudflared, Syft, Cosign, Gitleaks, HxD, duf, micro, ExifTool, aria2, five more Sysinternals tools, UsbTreeView, KDE Connect, Trivy, mkcert, osquery, Sandboxie Plus, DuckDB, difftastic, bottom, NotepadNext, just, DB Browser for SQLite, Typst, MKVToolNix, Far Manager, ksnip, Raspberry Pi Imager, ILSpy, WinDbg, Inno Setup, NSIS, Stirling PDF, MediaInfo, Wget, HWMonitor and Dell/HP/Lenovo/Intel/Seagate vendor tools, each winget ID verified against winget-pkgs, warnings on the cards); CmdHub grew to 1,358 curated commands   (+100: Settings panels, diagnostics, AD/Entra/Intune, Defender/BitLocker/TPM status, Hyper-V, storage/power, printers/Office/browsers, event logs, registry). Toolbox is now 276 tools. Lightweight as always: no bundled binaries, no download-and-run.
  - **v1.17.1 fixes & polish:** corrected open-source counts (200 tools, 38 recommended picks) in README/site; Magic Lab snapshot/compare no longer fail on missing CIM data or a corrupt snapshot file; `lab-remote-run` now preflight-checks the chosen tool and explains clearly when it depends on local TechFlex files instead of failing remotely, validates/dedupes computer names; `lab-usb-guard` handles UNC/no-drive-letter roots and always cleans its speed-test file; `lab-version` tolerates non-numeric tags; new smoke tests lock catalog counts, recommended IDs and version-badge consistency.
  - **v1.17.0 Magic Lab:** 28 original native Toolbox options in a new Magic Lab category (198 tools, 10 categories): Time Machine snapshot/compare, Why Is It Slow, What Changed Yesterday, Internet Blame Game, Crash Detective, Blue Screen Story, certificate/password expiry radars, scheduled-task time bombs, zombie services, ghost devices, disk treasure map, desktop chaos score, old/duplicate downloads preview, Printer Whisperer, Meeting Ready Check, PC Handover Card, redacted support bundle, Find My PC beep, Boss Key, Focus Mode, Screen Flashlight, Mouse Finder, Wi-Fi Identity Card, USB Trust Check and Panic Button Report. Lightweight: built-in Windows/PowerShell only, no bundled binaries, no download-and-run, no secrets in reports.
  - **v1.16.0 many more CMD/PowerShell commands:** CmdHub curated catalog grew from 840 to 1,258 commands (418 new: network/DNS, system/hardware, repair/disk, processes/services, event logs/updates, security/firewall/certificates, packages/PowerShell, files/text, users, domain, remote/SSH, power, printers, Wi-Fi, performance, Office, WSL, display/audio, registry, Windows Settings panels and tweaks), each with a per-command icon; 18 new icon topics (certificates, hashes, clipboard, SSH, VPN, SMB, Kerberos, time, JSON/CSV, activation and more).
  - **v1.15.0 many more options:** app catalog grew to 270 winget tools (Winhance, Sophia Script, SDIO, HiBit, GSmartControl, ConfigureDefender, dnscrypt-proxy, AdGuard Home, ZeroTier, WindTerm, Winget-AutoUpdate, topgrade, Veeam Agent, YARA-X, LatencyMon, NetSetMan, YubiKey Manager and 15 NirSoft tools), 10 advanced OPENS cards (MeshCentral, Pangolin, Hayabusa, capa, Velociraptor, TinyWall, PSAppDeployToolkit, PingCastle, IntuneWinAppUtil, Rescuezilla) and 70 native Toolbox options (restore point, Defender/SFC/DISM/CHKDSK, network reset, audits, exports, Windows features and classic panels). All lightweight: no bundled binaries, no download-and-run.
- **💿 Windows download never redirects to a browser anymore**:
  - Fixed a v1.5.14 regression that discarded Fido's URL.
  - Added an automatic Media Creation Tool fallback (official ESD, SHA1-verified, DISM → bootable ISO) for when Microsoft's anti-bot check rejects Fido.
  - Windows Server 2012 R2–2025 evaluation ISOs now download directly.
- **🎨 Design:** grouped sidebar (Main / Install & Deploy / Maintenance), new icons, color-coded tool cards, auto-shrinking console on the AnyDesk page.
- **🐞 Fixes:**
  - All `.ps1` files are now UTF-8 with BOM. Hebrew text was garbled on Windows PowerShell 5.1 with a Hebrew/Western ANSI code page.
  - MAC/IP/Windows version and table cells no longer render reversed in Hebrew RTL.
  - `ERROR`-level log lines are colored red.

---

## ✨ Features / תכונות עיקריות

### 🌐 Bilingual Live UI (`HE / EN`) + Light / Dark Mode
- Instant live toggle between **Hebrew (`RightToLeft`)** and **English (`LeftToRight`)** and between **Dark Mode** and **Light Mode** without restarting.
- Auto-detects Windows UI culture on startup.
- Always-visible **System Info Dashboard** (Computer Name, Primary Active IPv4, MAC Address, Windows Version & Build, Online/Offline status) with **Copy** and **Refresh** buttons.
- Non-blocking **PowerShell Runspaces** with a transparent, real-time line-by-line **Live Execution Console** (`INFO`, `OK`, `WARN`, `ERR`), live step status, elapsed timer (`mm:ss`), **Copy Log**, and **Expand/Collapse** toggle.

### 🔍 Deep System & BSOD Diagnostics + AI Agent (`modules/diagnostics.ps1` + `modules/ai_agent.ps1`)
> Since v1.11.0 this page is no longer in the menu: the **Pi Agent** page runs the checks itself when you describe the problem.
- **Guided Scan & Auto-Fix (`modules/autorepair.ps1`):** Click **Scan & Auto-Fix** to scan the PC for fixable problems (stopped automatic services, temp bloat, Windows Update stuck, Defender disabled, DNS/Winsock errors, BSOD/system file corruption), review the exact list, and click **Yes** to repair everything automatically.
- **AI Diagnostic Agent (100% Offline / Zero API Required):**
  - **Natural-Language Symptom Troubleshooter:** Type a symptom like *"המחשב עובד לאט"* or *"PC is running slow"* (no API key needed!) and the AI Agent automatically runs targeted bottleneck checks (Power Plan throttling, Startup bloat, CPU/RAM pressure, Temp bloat, Disk SMART, Network/DNS, and BSODs).
  - **Cross-Signal Correlation:** Automatically correlates `BugCheck` codes + `WHEA-Logger` + `Kernel-Power 41` + Device Manager faults to pinpoint root causes (e.g., GPU TDR, RAM, PSU/Thermal, or Storage).
  - **Persistent Learning Memory (`./AiMemory/`):** Saves scan snapshots to `history.json` to detect recurring BSODs and memory/health trends across sessions. Technicians can click **Mark Fix Worked** (`knowledge.json`) so the agent remembers and prioritizes proven fixes on future scans.
  - **Optional Gemini API:** Paste a Gemini API key to synthesize deep root-cause action plans when online; works 100% offline otherwise.
- **Single-Screen Health Dashboard:** Health Score (`0–100`), KPI strip, and a 2×2 live grid for Alerts, BSOD/Crash Events, Hardware/SMART, and Top Processes.
- **BSOD & Crash Forensics:** Scans `C:\Windows\Minidump\*.dmp` & `MEMORY.DMP`, parses `BugCheck 1001` hex stop codes with built-in root-cause translation (e.g., `0x00000116 VIDEO_TDR_FAILURE`, `0x00000124 WHEA_UNCORRECTABLE_ERROR`), `Kernel-Power 41` unexpected shutdowns, `WHEA-Logger` hardware errors, and `AppCrash 1000` events.
- **Hardware, Storage & Internals:** Physical disk SMART health/temperature/wear (`Get-PhysicalDisk` / `Get-StorageReliabilityCounter`), low disk space alerts, Device Manager faults (`ConfigManagerErrorCode != 0`), stopped automatic services, pending reboot detection, and top CPU/RAM processes.
- **One-Click Report Export (`TXT` + Printable `HTML`):** Saves a full diagnostic `.txt` or Dark-Mode `.html` report next to the toolkit, plus **Domain / Entra ID** (`dsregcmd`) status and **24h Grouped Event Errors**.

### 🔌 Network Repair & Diagnostics (`modules/network.ps1`)
- **Release IP** (`ipconfig /release`) & **Renew IP** (`ipconfig /renew`)
- **Flush DNS** (`ipconfig /flushdns`)
- **Full Network Reset Combo** (`release` → `renew` → `flushdns` → `netsh winsock reset` → `netsh int ip reset`)
- **Quick Ping Test** (`8.8.8.8`, `1.1.1.1`, and detected Default Gateway), **DNS Latency Benchmark** (`1.1.1.1` / `8.8.8.8` / `9.9.9.9` + 1-Click Switch), **Wi-Fi Signal & Packet-Loss Triage**, and **Listening TCP Ports -> Process Mapper**.
- **Network Connections** shortcut (`ncpa.cpl`) + live active adapters table.

### 📦 Hybrid Software & Microsoft Store Engine (`modules/apps.ps1`)
1. Checks local `./OfflineApps/` first (supports `.exe`, `.msi`, `.msix`, `.appx`, and portable `.zip` archives).
2. Falls back to `winget` (`--silent --accept-package-agreements --accept-source-agreements`) when online.
3. Includes **Download for Offline** to pre-stage packages onto a USB drive.
- **Store Apps:** Company Portal (`9WZDNCRFJ3PZ`), Adobe Acrobat Reader DC
- **Sysinternals & BSOD Forensics:** Microsoft Sysinternals Suite, Process Explorer, Autoruns, TCPView, NirSoft BlueScreenView, Display Driver Uninstaller (DDU)
- **Hardware, SMART & Stress Testing:** CrystalDiskInfo, HWiNFO, CPU-Z, GPU-Z, OCCT Stress Test, WizTree Disk Analyzer, TreeSize Free
- **Network, Remote, VPN & Boot USB:** Rufus, Ventoy, Wireshark, Nmap, Angry IP Scanner, WinSCP, PuTTY, TeamViewer, Tailscale, WireGuard, OpenVPN, iPerf3
- **GitHub Open-Source IT Suite:** Microsoft PowerToys, Windows Terminal, PowerShell 7, UniGetUI, Universal Android Debloater, PyDebloatX, FanControl, LibreHardwareMonitor, Bulk Crap Uninstaller, NanaZip, LocalSend, ShareX, VeraCrypt, KeePassXC, Bitwarden, OpenHashTab, Git, VS Code, SumatraPDF, ImageGlass, EarTrumpet, Twinkle Tray (plus 1-click **Chris Titus WinUtil** launcher in System Tools).
- **Essential Freeware & Cleanup:** Google Chrome, 7-Zip, WinRAR, VLC Media Player, Notepad++, Foxit PDF Reader, Everything Search, Greenshot, BleachBit, Revo Uninstaller, TeraCopy
- **Live Search Filter, Selected Counter, 1-Click "Select Tech Pack" & `winstall.app` Integration:** Browse `winstall.app`, paste any `winstall` command or JSON to install live (checking `./OfflineApps/` first), or export your selection as a `winstall`-compatible `.ps1` script.

### 📄 Microsoft Office Deployment (`modules/office.ps1` + `modules/office/`)
- Powered by the integrated [dor2500/office-installer](https://github.com/dor2500/office-installer) engine and official Microsoft **Office Deployment Tool (ODT)**.
- Supports **Office 2013, 2016, 2019, 2021, 2024, and Microsoft 365**.
- Choose **Hebrew (`he-il`)**, **English (`en-us`)**, or **Both**, **64-bit / 32-bit**, **Online Install (`/configure`)**, **Download Offline (`/download`)**, **Offline Install**, and an optional **Product Key (`PIDKEY` + `AUTOACTIVATE`)**.
- Includes **Preview XML**, **Quick / Online Repair** (`OfficeClickToRun.exe`), and **Remove / Scrub Existing Office** (`<Remove All="TRUE" />`).

### 💿 Windows & Server ISO Downloader + USB Creator (`modules/iso.ps1`)
- **Official Microsoft ISO Catalog:** Supports **Windows 11** (Exact Builds: `Latest`, `26H2`, `25H2`, `24H2 26100.2894 / 26100.1742`, `23H2 22631.4602 / 22631.2861`, `22H2`, `21H2` + live `Fido` Fetch), **Windows 10** (`22H2`–`1909`), **Windows 8.1**, and **Windows Server 2025, 2022, 2019, 2016, 2012 R2**.
- **Direct UEFI Bootable USB Burner:** Formats the selected USB flash drive as UEFI FAT32, mounts the ISO, and automatically splits `install.wim` (>4GB) via `DISM /Split-Image` into `install.swm` so Secure Boot UEFI works out of the box.
- **Custom Unattended ISO / USB Builder (`autounattend.xml` + `$OEM$`):**
  - Optional toggles to **Bypass Win11 TPM/SecureBoot/RAM/CPU**, **Skip OOBE & Microsoft Account (`BypassNRO`)**, **Auto-Debloat on First Boot**, and **Auto-Install Selected Apps / Tech Pack** after setup.
  - Export directly to a **Bootable USB** OR build a standalone **Custom `.ISO`** (`oscdimg.exe` or built-in Windows `IMAPI2`).
- **1-Click Modes:** `Download ISO Only`, `Download & Burn to USB`, `Burn Local ISO to USB`, or `Build Custom .ISO`.

### 🚗 Drivers, BIOS & Hardware Inventory (`modules/drivers.ps1`)
- **Backup & Restore All 3rd-Party Drivers:** 1-click `pnputil /export-driver *` before formatting and `pnputil /add-driver *.inf /subdirs /install` after clean install.
- **Full Hardware & License Inspector:** Motherboard, BIOS Version & Serial, CPU, 64-bit GPU VRAM/Driver, Laptop Battery Health `%`, RAM DIMM slots/speeds, Windows Activation status, and UEFI/BIOS embedded OA3 key.

### 🔐 Security, Startup & Local Users (`modules/security.ps1`)
- **Defender, Firewall & BitLocker Dashboard:** 1-click **Defender Quick Scan** and **Enable All Firewalls**.
- **Startup Manager & Local Users:** Inspect and remove unwanted Startup items, view local users/admins, and create new local Administrator accounts.

### 💾 Backup, Restore Point & Migration (`modules/backup.ps1`)
- **All-in-One Pre-Format Rescue Bundle:** 1-click full migration folder combining User Profile + Drivers + BitLocker Keys + Wi-Fi + Mapped Drives/Printers + Installed Apps + `winget export` + Windows License/OA3 key.
- **System Restore Point, BitLocker Recovery Keys, `winget export` JSON, Installed Apps CSV & Saved Wi-Fi Profiles Export:** 1-click migration prep before OS reinstalls.

### 🔄 Windows & App Update Control (`modules/updates.ps1`)
- **Pause Windows Updates (35 Days) / Resume**, **Block / Allow Automatic Driver Updates**, **Disable Automatic Reboots**, **Pin `TargetReleaseVersion` (`24H2`/`25H2`)**, and **1-Click `winget upgrade --all`**.

### ⌨️ CMD & PowerShell Technician Hub (`modules/cmdhub.ps1`)
- **1,358 Categorized Windows CMD & PowerShell Commands:** Search by keyword or filter by category, run in 1 click with live output, or execute any custom CMD/PowerShell command. Every command has its own icon.

### 🛠️ Quick System, Debloat & Rescue Tools (`modules/sysutils.ps1` + `modules/debloat.ps1`)
- **Safe Windows Debloat & Privacy Hardening:** 1-click **Safe Windows Debloat** (removes pre-installed bloatware, disables telemetry/Bing ads, enables classic Win11 right-click menu & file extensions) or **Privacy & Classic Explorer Only**.
- Streamed **SFC** (`sfc /scannow`), **DISM RestoreHealth**, **DISM Component Cleanup**, **CHKDSK** (`chkdsk /scan`), **Reset Windows Update** (`SoftwareDistribution` & `catroot2`), **Clear Temp Cache**, and **Battery Health Report** (`powercfg /batteryreport`).
- Quick Launchers: Task Manager, Device Manager, Services, Disk Management, Event Viewer, Resource Monitor, Performance Monitor, Registry Editor, Group Policy, System Info (`msinfo32`), DirectX Diag (`dxdiag`), Memory Diagnostic (`mdsched`), Control Panel, Programs & Features, Windows Update.
- Power Actions (with confirmation): Restart, Shut Down, **Restart to UEFI / BIOS** (`shutdown /r /fw /t 0`), and **Advanced Startup / Safe Mode** (`shutdown /r /o /t 0`).

---

## 💾 Offline USB Usage Guide / מדריך שימוש אופליין (דיסק און קי)

1. Download **`TechFlex-Toolkit-Portable.zip`** from the [GitHub Releases](https://github.com/dor2500/TechFlex-Toolkit/releases) page and extract it to your technician USB drive.
2. While connected to the internet, open `TechFlex-Toolkit.exe`:
   - In **Software & Store**, select the apps you want and click **Download for Offline** (saves into `./OfflineApps/`).
   - In **Microsoft Office**, select your Office version/language and choose **Download Offline Package (`/download`)** (saves into `./OfflineOffice/`).
3. On any air-gapped or offline PC, plug in the USB drive and run `TechFlex-Toolkit.exe`! It will automatically detect and install from `./OfflineApps/` and `./OfflineOffice/`.

---

## 🔨 Build from Source / בנייה מקוד המקור

```powershell
git clone https://github.com/dor2500/TechFlex-Toolkit.git
cd TechFlex-Toolkit
.\build.ps1
```

`build.ps1` compiles a small launcher, `dist\TechFlex-Toolkit.exe`, with the C# compiler that ships with Windows (no downloads). The launcher asks for admin and runs `TechFlex-Toolkit.ps1` from its own folder. The build also makes `dist\TechFlex-Toolkit-Portable.zip`, with the script next to the EXE.

---

## 📄 License

Distributed under the [AGPL-3.0 License](LICENSE). Copyright © 2026 [dor2500](https://github.com/dor2500).

## New lightweight tools (v1.13.0)

Argus and Deskflow are available in the app catalog (installed via winget only when you choose). TailRemote and CyberChef are OPENS links to their official sites/releases; no extra binary is bundled, keeping TechFlex light. TechFlex is now licensed under AGPL-3.0.

## תנאי שימוש ופרטיות | Terms and Privacy

[תנאי שימוש | Terms of Use](TERMS.md) · [מדיניות פרטיות | Privacy Policy](PRIVACY.md)

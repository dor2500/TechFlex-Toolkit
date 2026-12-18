# capture-screenshots.ps1
# Captures 2x DPI screenshots of the live TechFlex-Toolkit WPF window in a simulated environment (no personal/host details).
# Run: powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\docs\capture-screenshots.ps1

param([string]$OutDir = (Join-Path $PSScriptRoot 'screenshots'))

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

. (Join-Path $root 'TechFlex-Toolkit.ps1') -SkipElevation -InitialLanguage 'en'

# Override system/network functions with simulated technician environment data
function Test-IsAdmin { return $true }
function Get-ConnectedUsbDrives {
    return @(
        [PSCustomObject]@{
            DiskNumber   = 2
            FriendlyName = 'SanDisk Ultra USB 3.2'
            SizeGB       = 64.0
            DriveLetters = 'E:'
            Display      = 'Disk #2 - SanDisk Ultra USB 3.2 (64.0 GB) [E:]'
        }
    )
}
function Get-FullHardwareInventory {
    return @(
        [PSCustomObject]@{ Category = 'System'; Component = 'Manufacturer / Model'; Value = 'Dell Precision 3660 Tower' },
        [PSCustomObject]@{ Category = 'BIOS'; Component = 'BIOS Version & Serial'; Value = '2.18.0 | SN: TF-SIM-98421' },
        [PSCustomObject]@{ Category = 'Motherboard'; Component = 'BaseBoard'; Value = 'Dell Inc. 0R7W6X' },
        [PSCustomObject]@{ Category = 'CPU'; Component = 'Processor'; Value = 'Intel Core i7-13700H (14C/20T)' },
        [PSCustomObject]@{ Category = 'GPU'; Component = 'Graphics'; Value = 'NVIDIA RTX A2000 (12288 MB) | Driver: 566.36' },
        [PSCustomObject]@{ Category = 'RAM'; Component = 'DIMM #1 (DIMM_A1)'; Value = '16 GB @ 4800 MHz (SK Hynix)' },
        [PSCustomObject]@{ Category = 'RAM'; Component = 'DIMM #2 (DIMM_B1)'; Value = '16 GB @ 4800 MHz (SK Hynix)' },
        [PSCustomObject]@{ Category = 'License'; Component = 'Windows Activation'; Value = 'Licensed (Activated) (Key ending: 3V66T)' }
    )
}
function Get-SecurityStatusSummary {
    return [PSCustomObject]@{ Defender = 'Active'; Firewall = 'All Profiles ON'; BitLocker = 'Off (0%)' }
}
function Get-StartupEntries {
    return @(
        [PSCustomObject]@{ Name = 'SecurityHealth'; Command = 'C:\Windows\system32\SecurityHealthSystray.exe'; Location = 'HKLM\...\Run'; User = 'Public' },
        [PSCustomObject]@{ Name = 'OneDrive'; Command = 'C:\Program Files\Microsoft OneDrive\OneDrive.exe /background'; Location = 'HKCU\...\Run'; User = 'Admin' }
    )
}
function Get-LocalUsersOverview {
    return @(
        [PSCustomObject]@{ Name = 'Admin'; Enabled = $true; IsAdmin = $true; LastLogon = '2026-12-17 09:15' },
        [PSCustomObject]@{ Name = 'Administrator'; Enabled = $false; IsAdmin = $true; LastLogon = 'Never' }
    )
}
function Get-SystemDashboardInfo {
    param([bool]$ForceOffline = $false)
    return [PSCustomObject]@{
        ComputerName   = 'TECH-WORKSTATION-01'
        IPv4           = '10.24.18.105'
        MAC            = '00-15-5D-A4-7C-20'
        Gateway        = '10.24.18.1'
        AdapterName    = 'Ethernet'
        WindowsVersion = 'Windows 11 Pro 24H2 (Build 26100.2894)'
        IsOnline       = (-not $ForceOffline)
        IsAdmin        = $true
    }
}
function Get-ActiveAdaptersSummary {
    return @(
        [PSCustomObject]@{
            Name        = 'Ethernet'
            Description = 'Intel(R) Ethernet Connection I219-LM'
            IPv4        = '10.24.18.105'
            Gateway     = '10.24.18.1'
            DNS         = '1.1.1.1'
            MAC         = '00-15-5D-A4-7C-20'
            Speed       = '1 Gbps'
        },
        [PSCustomObject]@{
            Name        = 'Wi-Fi'
            Description = 'Intel(R) Wi-Fi 6E AX211 160MHz'
            IPv4        = '10.24.18.106'
            Gateway     = '10.24.18.1'
            DNS         = '8.8.8.8'
            MAC         = '00-15-5D-A4-7C-21'
            Speed       = '1.2 Gbps'
        }
    )
}

$script:CaptureFailed = $false

Start-TechFlexGui -OnLoaded {
    param($window, $controls, $state, $applyLanguage, $setNavHighlight, $writeLog, $renderDiagnostics, $renderAiResult, $applyTheme)

    $settle = {
        param([int]$Ms = 300)
        $frame = [System.Windows.Threading.DispatcherFrame]::new()
        $wait = [System.Windows.Threading.DispatcherTimer]::new()
        $wait.Interval = [TimeSpan]::FromMilliseconds($Ms)
        $wait.Tag = $frame
        $wait.Add_Tick({ param($s, $e) $s.Stop(); $s.Tag.Continue = $false })
        $wait.Start()
        [System.Windows.Threading.Dispatcher]::PushFrame($frame)
    }

    $shoot = {
        param([string]$Name)
        $window.UpdateLayout()
        & $settle 350
        $el = $controls.RootGrid
        $scale = 2
        $bmp = [System.Windows.Media.Imaging.RenderTargetBitmap]::new(
            [int]($el.ActualWidth * $scale),
            [int]($el.ActualHeight * $scale),
            96 * $scale, 96 * $scale,
            [System.Windows.Media.PixelFormats]::Pbgra32
        )
        $bmp.Render($el)
        $enc = [System.Windows.Media.Imaging.PngBitmapEncoder]::new()
        $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bmp))
        $stream = [System.IO.File]::Create((Join-Path $OutDir "$Name.png"))
        $enc.Save($stream)
        $stream.Close()
        Write-Host "Saved $Name.png | Lang=$($state.Lang)"
    }

    $controls.RootGrid.IsHitTestVisible = $false
    try {
        # Replace real AppRoot log line with simulated path
        $controls.TxtConsole.Document.Blocks.Clear()
        & $writeLog 'TechFlex Toolkit initialized. AppRoot: D:\TechFlex-Toolkit' 'OK'
        & $writeLog 'Checking primary network adapter and DNS resolver...' 'INFO'
        & $writeLog 'Gateway 10.24.18.1 reachable (avg=1.2ms), 1.1.1.1 reachable (avg=8.4ms)' 'OK'

        # Populate simulated Deep Diagnostics report (zero personal data)
        $simDiag = [PSCustomObject]@{
            Score          = 63
            Verdict        = 'WARNING'
            DumpCount      = 2
            BugCheckCount  = 1
            KP41Count      = 1
            DiskStatus     = 'Healthy'
            DeviceFaults   = 1
            CpuLoadPct     = 22
            RamUsedPct     = 48
            RamTotalGb     = 32
            StoppedAutoSvc = 1
            RebootPending  = $true
            Alerts         = @(
                [PSCustomObject]@{ Severity = 'CRITICAL'; Category = 'BSOD'; Issue = '1 BSOD BugCheck event in last 30 days'; Action = '0x00000116 VIDEO_TDR_FAILURE -> Reinstall GPU driver via DDU' },
                [PSCustomObject]@{ Severity = 'WARN'; Category = 'Power'; Issue = '1 unexpected shutdown (Kernel-Power 41)'; Action = 'Check PSU, battery health, or driver hang' },
                [PSCustomObject]@{ Severity = 'WARN'; Category = 'Hardware'; Issue = '1 device has Device Manager Error Code 43'; Action = 'Open Device Manager & update flagged driver' },
                [PSCustomObject]@{ Severity = 'WARN'; Category = 'Windows'; Issue = 'System restart pending (Updates)'; Action = 'Reboot PC to complete servicing' }
            )
            Crashes        = @(
                [PSCustomObject]@{ Time = '2026-12-16 18:42'; Source = 'BugCheck 1001'; Code = '0x00000116'; Details = 'VIDEO_TDR_FAILURE (GPU driver hang)' },
                [PSCustomObject]@{ Time = '2026-12-16 18:41'; Source = 'Minidump'; Code = '121626-8421-01.dmp'; Details = 'Size: 1842 KB (C:\Windows\Minidump)' },
                [PSCustomObject]@{ Time = '2026-12-14 11:15'; Source = 'Kernel-Power 41'; Code = 'Power Loss'; Details = 'Rebooted without clean shutdown' }
            )
            Hardware       = @(
                [PSCustomObject]@{ Component = 'CPU'; Name = 'Intel Core i7-13700H'; Status = 'Load: 22%'; Details = '14 Cores / 20 Threads' },
                [PSCustomObject]@{ Component = 'Memory'; Name = '32 GB DDR5'; Status = 'Used: 48%'; Details = 'Normal' },
                [PSCustomObject]@{ Component = 'Disk'; Name = 'Samsung PM9A1 1TB NVMe'; Status = 'Healthy'; Details = 'Temp: 41C | Wear: 3%' },
                [PSCustomObject]@{ Component = 'Device Fault'; Name = 'USB-C Controller'; Status = 'Error Code 43'; Details = 'PCI\VEN_8086&DEV_461E' }
            )
            Processes      = @(
                [PSCustomObject]@{ Name = 'chrome'; PID = 8412; MemoryMB = '1240 MB'; CPUTimeS = '142.3s'; Threads = 42 },
                [PSCustomObject]@{ Name = 'svchost'; PID = 1420; MemoryMB = '312 MB'; CPUTimeS = '58.1s'; Threads = 28 },
                [PSCustomObject]@{ Name = 'explorer'; PID = 5104; MemoryMB = '218 MB'; CPUTimeS = '31.4s'; Threads = 64 },
                [PSCustomObject]@{ Name = 'MsMpEng'; PID = 3180; MemoryMB = '195 MB'; CPUTimeS = '44.0s'; Threads = 33 }
            )
        }
        $controls.TxtAiPrompt.Text = 'PC is running slow'
        & $renderDiagnostics $simDiag
        & $renderAiResult ([PSCustomObject]@{
            Mode         = 'Offline AI + Learning Memory'
            PatternKey   = 'GPU_TDR_0x116'
            HistoryCount = 4
            SummaryText  = "[BSOD Root Cause] Stop code 0x00000116 indicates a GPU driver TDR hang. Run DDU in Safe Mode and clean-install the GPU driver.`n[Historical Pattern] Recurring BSOD detected across 2 previous scans on this PC.`n[Learned Past Fix (Worked 3x)] DDU clean uninstall + NVIDIA Studio Driver 566.36 resolved TDR."
        })

        # English LTR screenshots
        & $setNavHighlight 0
        & $shoot 'en-network'

        & $setNavHighlight 1
        & $shoot 'en-diagnostics'

        & $setNavHighlight 2
        & $shoot 'en-software'

        & $setNavHighlight 3
        & $shoot 'en-office'

        & $setNavHighlight 4
        $controls.CmbIsoUsb.Items.Clear()
        $controls.CmbIsoUsb.Items.Add('Disk #2 - SanDisk Ultra USB 3.2 (64.0 GB) [E:]') | Out-Null
        $controls.CmbIsoUsb.SelectedIndex = 0
        & $shoot 'en-iso'

        & $setNavHighlight 5
        $controls.GridDriversHw.ItemsSource = @(Get-FullHardwareInventory)
        & $shoot 'en-drivers'

        & $setNavHighlight 6
        $sec = Get-SecurityStatusSummary
        $controls.ValSecDefender.Text = $sec.Defender
        $controls.ValSecFirewall.Text = $sec.Firewall
        $controls.ValSecBitLocker.Text = $sec.BitLocker
        $controls.GridSecStartup.ItemsSource = @(Get-StartupEntries)
        $controls.GridSecUsers.ItemsSource = @(Get-LocalUsersOverview)
        & $shoot 'en-security'

        & $setNavHighlight 8
        $controls.GridCmdCatalog.ItemsSource = @(Get-TechFlexCommandCatalog)
        & $shoot 'en-cmdhub'

        # Switch to Hebrew RTL
        & $applyLanguage 'he'
        $controls.TxtAiPrompt.Text = 'המחשב עובד לאט'
        & $renderAiResult ([PSCustomObject]@{
            Mode         = 'Offline AI + Learning Memory'
            PatternKey   = 'GPU_TDR_0x116'
            HistoryCount = 4
            SummaryText  = "[אבחון BSOD] קוד 0x00000116 מצביע על קריסת דרייבר תצוגה (GPU TDR). מומלץ לבצע הסרה נקייה עם DDU ולהתקין דרייבר יציב.`n[למידה מההיסטוריה] תקלת BSOD חוזרת זוהתה ב-2 סריקות קודמות במחשב זה.`n[פתרון שנלמד מהעבר (הצליח 3 פעמים)] הסרה נקייה עם DDU + התקנת דרייבר יציב פתרו את התקלה."
        })
        & $setNavHighlight 0
        & $shoot 'he-network'

        & $setNavHighlight 1
        & $shoot 'he-diagnostics'

        & $setNavHighlight 2
        & $shoot 'he-software'

        & $setNavHighlight 10
        & $shoot 'he-systools'

        # Light Mode screenshot (English LTR)
        & $applyLanguage 'en'
        & $applyTheme 'Light'
        & $setNavHighlight 0
        & $shoot 'en-light'
    }
    catch {
        Write-Host "FAILED: $_ $($_.ScriptStackTrace)"
        $script:CaptureFailed = $true
    }
    finally {
        $window.Close()
    }
}

if ($script:CaptureFailed) { exit 1 }

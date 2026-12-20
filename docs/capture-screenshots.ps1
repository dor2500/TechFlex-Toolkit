# capture-screenshots.ps1
# Takes the website's screenshots from the live TechFlex window, with demo data only (no details of the PC it runs on).
# Run once per language:
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\docs\capture-screenshots.ps1 -Lang he
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\docs\capture-screenshots.ps1 -Lang en
# The light-mode shot switches the theme; the script puts the saved theme back when it ends.

param([ValidateSet('he', 'en')][string]$Lang = 'he', [string]$OutDir = (Join-Path $PSScriptRoot 'screenshots'),
      [switch]$Extra)   # -Extra: more scenes for the promo video (toolbox, dry-run plan, themes)
$global:TfxShotExtra = [bool]$Extra

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$global:TfxShotDir = $OutDir
$global:TfxShotLog = [System.Collections.Generic.List[string]]::new()

. (Join-Path $root 'TechFlex-Toolkit.ps1') -SkipElevation -InitialLanguage $Lang

# ---- demo data: every value the screens show about "this PC" ----
function global:Get-SystemDashboardInfo {
    param([bool]$ForceOffline = $false)
    [PSCustomObject]@{
        ComputerName = 'TECH-BENCH-01'; IPv4 = '192.168.10.25'; MAC = '00-1A-2B-3C-4D-5E'; Gateway = '192.168.10.1'
        AdapterName = 'Ethernet'; WindowsVersion = 'Windows 11 Pro 24H2 (Build 26100)'; IsOnline = (-not $ForceOffline); IsAdmin = $true
    }
}
function global:Get-ActiveAdaptersSummary {
    @(
        [PSCustomObject]@{ Name = 'Ethernet'; Description = 'Intel(R) Ethernet Controller I225-V'; IPv4 = '192.168.10.25'; Gateway = '192.168.10.1'; DNS = '1.1.1.1'; MAC = '00-1A-2B-3C-4D-5E'; Speed = '1 Gbps' }
        [PSCustomObject]@{ Name = 'Wi-Fi'; Description = 'Intel(R) Wi-Fi 6E AX211 160MHz'; IPv4 = '-'; Gateway = '-'; DNS = '-'; MAC = '00-1A-2B-3C-4D-5F'; Speed = '-' }
    )
}
function global:Get-ConnectedUsbDrives {
    @([PSCustomObject]@{ DiskNumber = 2; FriendlyName = 'SanDisk Ultra USB 3.2'; SizeGB = 64.0; DriveLetters = 'E:'; Display = 'Disk #2 - SanDisk Ultra USB 3.2 (64.0 GB) [E:]' })
}

function global:Shot($name) {
    $el = $global:W.Content; $el.UpdateLayout()
    $rtb = [System.Windows.Media.Imaging.RenderTargetBitmap]::new([int]$el.ActualWidth, [int]$el.ActualHeight, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($el)
    $enc = [System.Windows.Media.Imaging.PngBitmapEncoder]::new(); $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $fs = [IO.File]::Create((Join-Path $global:TfxShotDir "$($global:S.Lang)-$name.png")); $enc.Save($fs); $fs.Close()
    $global:TfxShotLog.Add("saved $($global:S.Lang)-$name.png")
}
function global:Click($b) { $b.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Button]::ClickEvent)) }
function global:Demo {
    $global:C.ValComputerName.Text = 'TECH-BENCH-01'; $global:C.ValIPv4.Text = '192.168.10.25'; $global:C.ValMAC.Text = '00-1A-2B-3C-4D-5E'
    $global:C.TxtConsole.Document.Blocks.Clear()
    & $global:WriteLog 'TechFlex Toolkit initialized. AppRoot: D:\TechFlex-Toolkit' 'OK'
}
function global:Wait($n) { foreach ($i in 1..$n) { $global:steps.Enqueue({ }) } }
function global:Oss($key) {
    $global:steps.Enqueue({ Click $global:C.NavBtnSoftware })
    $global:steps.Enqueue([scriptblock]::Create("`$it = @(`$global:C.LstWsNav.ItemsSource) | Where-Object Key -eq '$key'; `$global:C.LstWsNav.SelectedItem = `$it"))
}

Start-TechFlexGui -OnLoaded {
    param($window, $controls, $state, $applyLanguage, $setNavHighlight, $writeLog, $renderDiagnostics, $renderAiResult, $applyTheme)
    $global:W = $window; $global:C = $controls; $global:S = $state; $global:WriteLog = $writeLog; $global:ApplyTheme = $applyTheme
    $global:SavedTheme = $state.Pro.Ui.Theme
    $window.ShowActivated = $false; $window.Width = 1500; $window.Height = 940
    $q = [System.Collections.Queue]::new(); $global:steps = $q

    # network
    $q.Enqueue({ Click $global:C.NavBtnNetwork }); Wait 2
    $q.Enqueue({ Demo; Shot 'network' })

    # Pro tools
    $q.Enqueue({ Click $global:C.NavBtnPro }); Wait 3
    # the suggestion and recent rows come from this PC and its history, so they stay out of the picture
    $q.Enqueue({ Demo; $global:C.PanelProSuggest.Visibility = 'Collapsed'; $global:C.PanelProFav.Visibility = 'Collapsed'; Shot 'protools'; $global:C.PanelProSuggest.Visibility = 'Visible'; $global:C.PanelProFav.Visibility = 'Visible' })

    # Pi agent, with a demo conversation
    $q.Enqueue({ Click $global:C.NavBtnPiAgent }); Wait 3
    $q.Enqueue({
        Demo
        $nl = [Environment]::NewLine
        $global:C.TxtPiChat.Text = if ($global:S.Lang -eq 'he') {
            "אתה:${nl}האינטרנט שלי איטי${nl}${nl}$([char]0x2315) Pi בודק: הגדרות רשת, פינג ואיבוד חבילות, מהירות DNS, מהירות הורדה${nl}${nl}Pi · DeepSeek Flash:${nl}הרשת עצמה תקינה: 0% איבוד חבילות, 4 ms לראוטר (192.168.10.1) ו-11 ms ל-1.1.1.1, וה-DNS עונה תוך 9 ms.${nl}המהירות שנמדדה היא 38 Mbps, אבל הכרטיס מחובר ב-Wi-Fi עם אות של 41% בתדר 2.4GHz. זו כנראה הסיבה.${nl}${nl}מה לעשות:${nl}1. להתקרב לראוטר או לעבור לרשת 5GHz.${nl}2. אם אפשר, לחבר כבל רשת ולבדוק שוב."
        } else {
            "You:${nl}my internet is slow${nl}${nl}$([char]0x2315) Pi is checking: network settings, ping and packet loss, DNS speed, download speed${nl}${nl}Pi · DeepSeek Flash:${nl}The network itself is fine: 0% packet loss, 4 ms to the router (192.168.10.1) and 11 ms to 1.1.1.1, and DNS answers in 9 ms.${nl}Measured download speed is 38 Mbps, but the PC is on Wi-Fi with 41% signal on 2.4 GHz. That is the likely cause.${nl}${nl}What to do:${nl}1. Move closer to the router or switch to the 5 GHz network.${nl}2. If you can, plug in a network cable and check again."
        }
        $global:C.TxtPiPrompt.Text = ''; $global:C.TxtPiKey.Clear()
        # the detection line lists the AI tools installed on this PC: demo text instead
        $global:C.TxtPiDetect.Text = if ($global:S.Lang -eq 'he') { 'pi: לא מותקן   |   Claude Code: לא מותקן   |   Codex: לא מותקן   |   Gemini CLI: לא מותקן' } else { 'pi: not installed   |   Claude Code: not installed   |   Codex: not installed   |   Gemini CLI: not installed' }
        Shot 'piagent'
    })

    # remote support, demo AnyDesk ID and history (nothing connects)
    $q.Enqueue({ Click $global:C.NavBtnRemote }); Wait 5
    $q.Enqueue({
        $global:S.RemoteInfoLocked = $true
        $global:S.RemoteInfoBy['anydesk'] = [pscustomobject]@{ Exe = 'x'; Found = $true; Installed = $true; ServiceRunning = $true; Id = '123456789'; Alias = 'tech-bench@ad'; Status = 'online'; Version = '9.7.15' }
        $now = Get-Date
        $global:S.RemoteRecentBy['anydesk'] = @(
            [pscustomobject]@{ Id = '987654321'; IdText = '987 654 321'; Name = 'Office PC'; When = $now.AddHours(-2).ToString('yyyy-MM-dd  HH:mm'); Dir = 'out'; Count = 14 }
            [pscustomobject]@{ Id = '555123777'; IdText = '555 123 777'; Name = ''; When = $now.AddDays(-1).ToString('yyyy-MM-dd  HH:mm'); Dir = 'in'; Count = 3 }
            [pscustomobject]@{ Id = '1112223334'; IdText = '1 112 223 334'; Name = 'Reception laptop'; When = $now.AddDays(-4).ToString('yyyy-MM-dd  HH:mm'); Dir = 'out'; Count = 6 }
            [pscustomobject]@{ Id = '246813579'; IdText = '246 813 579'; Name = ''; When = $now.AddDays(-9).ToString('yyyy-MM-dd  HH:mm'); Dir = 'in'; Count = 1 }
        )
        & $global:S.RemoteApplyInfo; & $global:S.RemoteShowRecent
        $global:C.TxtRemoteConnectId.Text = ''
        Demo
    })
    $q.Enqueue({ Demo; Shot 'remote' })

    # IP scanner, demo network
    $q.Enqueue({ Click $global:C.BtnRemoteTabScan }); Wait 2
    $q.Enqueue({
        $s = $global:S.Strings
        $global:C.TxtScanRange.Text = '192.168.10.0/24'
        $demo = @(
            @('192.168.10.1', 'router.lan', 'Router', '80 HTTP, 443 HTTPS', '00-1A-2B-00-00-01', '1 ms'),
            @('192.168.10.12', 'FRONT-DESK-PC', 'Pc', '445 SMB, 3389 RDP, 7070 AnyDesk', '00-1A-2B-00-00-12', '1 ms'),
            @('192.168.10.14', 'ACCOUNTING-02', 'Pc', '445 SMB, 3389 RDP', '00-1A-2B-00-00-14', '2 ms'),
            @('192.168.10.20', 'nas.lan', 'Linux', '22 SSH, 80 HTTP, 443 HTTPS, 445 SMB', '00-1A-2B-00-00-20', '1 ms'),
            @('192.168.10.25', 'TECH-BENCH-01', 'Self', '445 SMB, 3389 RDP, 7070 AnyDesk', '00-1A-2B-3C-4D-5E', '0 ms'),
            @('192.168.10.31', 'HP-LaserJet-M404', 'Printer', '80 HTTP, 443 HTTPS, 9100 Print', '00-1A-2B-00-00-31', '3 ms'),
            @('192.168.10.40', 'reception-tablet', 'Privatemac', '', '3A-1A-2B-00-00-40', '-'),
            @('192.168.10.52', 'camera-entrance', 'Web', '80 HTTP', '00-1A-2B-00-00-52', '4 ms'),
            @('192.168.10.77', '', 'Device', '', '00-1A-2B-00-00-77', '6 ms'))
        $global:C.GridScan.ItemsSource = @($demo | ForEach-Object { [pscustomobject]@{ IP = $_[0]; Name = $_[1]; KindText = $s.('ScanKind' + $_[2]); Ports = $_[3]; MAC = $_[4]; Ping = $_[5] } })
        $global:C.TxtScanSummary.Text = $s.ScanSummary -f 9
        $global:C.GridScan.SelectedIndex = 1
        Demo
    })
    $q.Enqueue({ Shot 'ipscanner' })
    $q.Enqueue({ Click $global:C.BtnRemoteTabAnyDesk; $global:S.RemoteInfoLocked = $false })

    # apps: recommended open source (TechFlex's own list), then winstall.app's popular apps
    Oss 'oss-rec'; Wait 4
    $q.Enqueue({ Demo; Shot 'software' })
    Oss 'trending'; Wait 8
    $q.Enqueue({ Demo; Shot 'winstall' })

    # Office, ISO & USB, command hub
    $q.Enqueue({ Click $global:C.NavBtnOffice }); Wait 2
    $q.Enqueue({ Demo; Shot 'office' })
    $q.Enqueue({ Click $global:C.NavBtnIso }); Wait 3
    $q.Enqueue({ Demo; Shot 'iso' })
    $q.Enqueue({ Click $global:C.NavBtnCmdHub }); Wait 3
    $q.Enqueue({ Demo; Shot 'cmdhub' })

    # light mode, then the saved theme goes back
    $q.Enqueue({ & $global:ApplyTheme 'Light'; Click $global:C.NavBtnNetwork }); Wait 2
    $q.Enqueue({ Demo; Shot 'light' })

    if ($global:TfxShotExtra) {
        $q.Enqueue({ & $global:ApplyTheme 'Dark'; Click $global:C.NavBtnToolbox }); Wait 3
        $q.Enqueue({ Demo; Shot 'toolbox' })
        # a change tool in Dry-run mode: shows its plan, changes nothing
        $q.Enqueue({ Click $global:C.NavBtnPro }); Wait 3
        $q.Enqueue({
            $global:C.PanelProSuggest.Visibility = 'Collapsed'; $global:C.PanelProFav.Visibility = 'Collapsed'
            $global:C.ChkProDryRun.IsChecked = $true
            $global:C.LstPro.SelectedItem = @($global:C.LstPro.Items | Where-Object { [string]$_.Tag -eq 'net-ipv4-prefer' })[0]
            Click $global:C.BtnProRun
        }); Wait 4
        $q.Enqueue({ Demo; Shot 'prodryrun'; $global:C.ChkProDryRun.IsChecked = $false })
        foreach ($th in 'Midnight', 'Ocean', 'Dracula', 'Rose', 'Paper') {
            $q.Enqueue([scriptblock]::Create("& `$global:ApplyTheme '$th'; Click `$global:C.NavBtnNetwork")); Wait 2
            $q.Enqueue([scriptblock]::Create("Demo; Shot 'theme-$($th.ToLower())'"))
        }
    }
    $q.Enqueue({ & $global:ApplyTheme $(if ($global:SavedTheme) { $global:SavedTheme } else { 'Dark' }); $global:W.Close() })

    $global:T = [System.Windows.Threading.DispatcherTimer]::new(); $global:T.Interval = [TimeSpan]::FromMilliseconds(700)
    $global:T.Add_Tick({ if ($global:steps.Count -gt 0) { try { & ($global:steps.Dequeue()) } catch { $global:TfxShotLog.Add("STEP ERR: $_") } } else { $global:T.Stop() } })
    $global:T.Start()
}
$global:TfxShotLog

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
    param($window, $controls, $state, $applyLanguage, $setNavHighlight, $writeLog)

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

        # English LTR screenshots
        & $setNavHighlight 0
        & $shoot 'en-network'

        & $setNavHighlight 1
        & $shoot 'en-software'

        & $setNavHighlight 2
        & $shoot 'en-office'

        # Switch to Hebrew RTL
        & $applyLanguage 'he'
        & $setNavHighlight 0
        & $shoot 'he-network'

        & $setNavHighlight 1
        & $shoot 'he-software'

        & $setNavHighlight 4
        & $shoot 'he-systools'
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

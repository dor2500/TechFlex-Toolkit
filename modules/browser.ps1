# browser.ps1
# TechFlex In-App Browser (Edge WebView2 Chromium engine with automatic Microsoft signature verification + WPF WebBrowser fallback).
# Supports multi-tab browsing inside TechFlex Toolkit so external links & popups open in-app instead of spawning new windows.

if (-not ('TechFlexBrowser.NativeMethods' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

namespace TechFlexBrowser
{
    public static class NativeMethods
    {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern IntPtr LoadLibrary(string lpFileName);
    }
}
'@ -Language CSharp
}

function Get-TechFlexBrowserBookmarks {
    return @(
        [PSCustomObject]@{ Id = 'Guide';     TitleEn = 'Menu Guide';      TitleHe = 'מדריך התפריטים';    Url = 'https://dor2500.github.io/TechFlex-Toolkit/#menu-guide'; Icon = [string][char]0xE736 },
        [PSCustomObject]@{ Id = 'Home';      TitleEn = 'TechFlex Portal'; TitleHe = 'אתר TechFlex';       Url = 'https://dor2500.github.io/TechFlex-Toolkit/';           Icon = [string][char]0xE80F },
        [PSCustomObject]@{ Id = 'Winstall';  TitleEn = 'winstall.app';    TitleHe = 'winstall';           Url = 'https://winstall.app/';                                 Icon = [string][char]0xE71D },
        [PSCustomObject]@{ Id = 'Rufus';     TitleEn = 'Rufus.ie';        TitleHe = 'Rufus';              Url = 'https://rufus.ie/';                                     Icon = [string][char]0xE945 },
        [PSCustomObject]@{ Id = 'RgStore';   TitleEn = 'MS Store MSIX';   TitleHe = 'MS Store MSIX';      Url = 'https://store.rg-adguard.net/';                         Icon = [string][char]0xE719 },
        [PSCustomObject]@{ Id = 'Router';    TitleEn = 'Router Admin';    TitleHe = 'ניהול ראוטר';       Url = 'http://192.168.1.1/';                                   Icon = [string][char]0xE968 },
        [PSCustomObject]@{ Id = 'MsLearn';   TitleEn = 'Microsoft Learn'; TitleHe = 'Microsoft Learn';    Url = 'https://learn.microsoft.com/';                          Icon = [string][char]0xE8A5 },
        [PSCustomObject]@{ Id = 'SpeedTest'; TitleEn = 'SpeedTest';       TitleHe = 'בדיקת מהירות';      Url = 'https://speed.cloudflare.com/';                         Icon = [string][char]0xEC49 },
        [PSCustomObject]@{ Id = 'VirusTot';  TitleEn = 'VirusTotal';      TitleHe = 'VirusTotal';         Url = 'https://www.virustotal.com/';                           Icon = [string][char]0xEA18 }
    )
}

function Resolve-TechFlexBrowserUrl {
    [CmdletBinding()]
    param([string]$InputText)
    $raw = if ($null -eq $InputText) { '' } else { $InputText.Trim() }
    if (-not $raw) { return 'https://dor2500.github.io/TechFlex-Toolkit/#menu-guide' }
    if ($raw -match '^(https?|file|about)://') { return $raw }
    if ($raw -match '^(localhost|\d{1,3}(\.\d{1,3}){3})(:\d+)?(/.*)?$') {
        return "http://$raw"
    }
    if ($raw -match '^[^\s]+\.[a-zA-Z]{2,}(/.*)?$' -and $raw -notmatch '\s') {
        return "https://$raw"
    }
    return ('https://www.google.com/search?q=' + [uri]::EscapeDataString($raw))
}

function Test-MicrosoftBinarySignature {
    param([Parameter(Mandatory)][string]$FilePath)
    if (-not (Test-Path -LiteralPath $FilePath)) { return $false }
    try {
        $sig = Get-AuthenticodeSignature -LiteralPath $FilePath -ErrorAction Stop
        return ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match 'CN=Microsoft Corporation')
    } catch { return $false }
}

function Initialize-TechFlexWebView2 {
    [CmdletBinding()]
    param(
        [bool]$AllowDownload = $true,
        [scriptblock]$LogCallback = $null
    )
    $log = { param([string]$m, [string]$l = 'INFO') if ($LogCallback) { & $LogCallback $m $l } }

    $arch = if ([Environment]::Is64BitProcess) { 'win-x64' } else { 'win-x86' }
    try {
        if ([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture -eq 'Arm64' -and [Environment]::Is64BitProcess) {
            $arch = 'win-arm64'
        }
    } catch { }

    $toolsBase = if ($env:TECHFLEX_ONLINE_EPHEMERAL -eq '1') {
        Join-Path ([System.IO.Path]::GetTempPath()) 'TechFlex-WebView2\bin'
    } else {
        Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\tools\webview2'
    }
    if (-not (Test-Path -LiteralPath $toolsBase)) {
        New-Item -ItemType Directory -Path $toolsBase -Force | Out-Null
    }

    $coreDll   = Join-Path $toolsBase 'Microsoft.Web.WebView2.Core.dll'
    $wpfDll    = Join-Path $toolsBase 'Microsoft.Web.WebView2.Wpf.dll'
    $loaderDll = Join-Path $toolsBase 'WebView2Loader.dll'

    $haveAll = (Test-Path -LiteralPath $coreDll) -and (Test-Path -LiteralPath $wpfDll) -and (Test-Path -LiteralPath $loaderDll)
    if ($haveAll) {
        if (-not ((Test-MicrosoftBinarySignature $coreDll) -and (Test-MicrosoftBinarySignature $wpfDll) -and (Test-MicrosoftBinarySignature $loaderDll))) {
            $haveAll = $false
        }
    }

    if (-not $haveAll -and $AllowDownload) {
        try {
            & $log 'Preparing Chromium WebView2 engine (Microsoft signed)...' 'INFO'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("TechFlexWv2_" + [guid]::NewGuid().ToString('N').Substring(0, 8))
            New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
            try {
                $zipPath = Join-Path $tmpDir 'wv2.zip'
                $extPath = Join-Path $tmpDir 'ext'
                Invoke-WebRequest -Uri 'https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2/1.0.2903.40' -OutFile $zipPath -UseBasicParsing -TimeoutSec 25
                Expand-Archive -LiteralPath $zipPath -DestinationPath $extPath -Force
                $srcCore   = Join-Path $extPath 'lib\net462\Microsoft.Web.WebView2.Core.dll'
                $srcWpf    = Join-Path $extPath 'lib\net462\Microsoft.Web.WebView2.Wpf.dll'
                $srcLoader = Join-Path $extPath "runtimes\$arch\native\WebView2Loader.dll"
                if ((Test-MicrosoftBinarySignature $srcCore) -and (Test-MicrosoftBinarySignature $srcWpf) -and (Test-MicrosoftBinarySignature $srcLoader)) {
                    Copy-Item -LiteralPath $srcCore   -Destination $coreDll   -Force
                    Copy-Item -LiteralPath $srcWpf    -Destination $wpfDll    -Force
                    Copy-Item -LiteralPath $srcLoader -Destination $loaderDll -Force
                    $haveAll = $true
                    & $log 'WebView2 Chromium engine verified (Microsoft Corporation).' 'OK'
                }
            } finally {
                Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
            }
        } catch {
            & $log "WebView2 download skipped ($($_.Exception.Message)); falling back to built-in WebBrowser." 'WARN'
        }
    }

    if (-not $haveAll) { return $false }

    # Check if WebView2 Runtime exists on the machine
    $rtFound = $false
    foreach ($rp in @(
        "${env:ProgramFiles(x86)}\Microsoft\EdgeWebView\Application",
        "$env:ProgramFiles\Microsoft\EdgeWebView\Application",
        "$env:LOCALAPPDATA\Microsoft\EdgeWebView\Application"
    )) {
        if ((Test-Path -LiteralPath $rp) -and @(Get-ChildItem -LiteralPath $rp -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d+\.\d+' }).Count -gt 0) {
            $rtFound = $true; break
        }
    }
    if (-not $rtFound) { return $false }

    try {
        [void][TechFlexBrowser.NativeMethods]::LoadLibrary($loaderDll)
        if (-not ('Microsoft.Web.WebView2.Core.CoreWebView2Environment' -as [type])) {
            [void][System.Reflection.Assembly]::LoadFrom($coreDll)
        }
        if (-not ('Microsoft.Web.WebView2.Wpf.WebView2' -as [type])) {
            [void][System.Reflection.Assembly]::LoadFrom($wpfDll)
        }
        return [bool]('Microsoft.Web.WebView2.Wpf.WebView2' -as [type])
    } catch {
        return $false
    }
}

function Set-LegacyBrowserEmulation {
    try {
        $procName = [System.IO.Path]::GetFileName([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName)
        if ($procName) {
            $keyPath = 'HKCU:\Software\Microsoft\Internet Explorer\Main\FeatureControl\FEATURE_BROWSER_EMULATION'
            if (-not (Test-Path -LiteralPath $keyPath)) { New-Item -Path $keyPath -Force | Out-Null }
            Set-ItemProperty -LiteralPath $keyPath -Name $procName -Value 11001 -Type DWord -ErrorAction SilentlyContinue
        }
    } catch { }
}

function New-TechFlexBrowserView {
    [CmdletBinding()]
    param(
        [bool]$Hebrew = $false,
        [bool]$Light = $false,
        [string]$InitialUrl = 'https://dor2500.github.io/TechFlex-Toolkit/#menu-guide',
        [scriptblock]$LogCallback = $null
    )
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

    $xaml = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Name="BrowserRoot">
    <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- Tab Strip + New Tab Button -->
    <Border Grid.Row="0" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10,10,0,0" Padding="6,6,6,4">
        <Grid>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <ScrollViewer Grid.Column="0" HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Disabled">
                <StackPanel x:Name="PnlBrowserTabs" Orientation="Horizontal"/>
            </ScrollViewer>
            <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center" Margin="6,0,0,0">
                <Button x:Name="BtnBrNewTab" Style="{DynamicResource FluentButton}" Content="+ New Tab" Padding="10,4" FontSize="11.5" Margin="0,0,6,0"/>
                <Border x:Name="BadgeBrEngine" CornerRadius="99" Background="{DynamicResource AccentSoft}" Padding="8,3" VerticalAlignment="Center">
                    <TextBlock x:Name="TxtBrEngine" Text="Edge WebView2" FontSize="10.5" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                </Border>
            </StackPanel>
        </Grid>
    </Border>

    <!-- Navigation Address Bar -->
    <Border Grid.Row="1" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1,0,1,1" Padding="8,7">
        <Grid FlowDirection="LeftToRight">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <Button x:Name="BtnBrBack"    Grid.Column="0" Style="{DynamicResource FluentButton}" Padding="9,6" Margin="0,0,4,0" ToolTip="Back"><TextBlock Text="&#xE72B;" FontFamily="Segoe MDL2 Assets" FontSize="13"/></Button>
            <Button x:Name="BtnBrForward" Grid.Column="1" Style="{DynamicResource FluentButton}" Padding="9,6" Margin="0,0,4,0" ToolTip="Forward"><TextBlock Text="&#xE72A;" FontFamily="Segoe MDL2 Assets" FontSize="13"/></Button>
            <Button x:Name="BtnBrReload"  Grid.Column="2" Style="{DynamicResource FluentButton}" Padding="9,6" Margin="0,0,4,0" ToolTip="Reload"><TextBlock Text="&#xE72C;" FontFamily="Segoe MDL2 Assets" FontSize="13"/></Button>
            <Button x:Name="BtnBrHome"    Grid.Column="3" Style="{DynamicResource FluentButton}" Padding="9,6" Margin="0,0,8,0" ToolTip="TechFlex Home &amp; Menu Guide"><TextBlock Text="&#xE80F;" FontFamily="Segoe MDL2 Assets" FontSize="13"/></Button>

            <TextBox x:Name="TxtBrAddress" Grid.Column="4" MinHeight="34" Height="34" Padding="10,2" FontSize="12.5" VerticalContentAlignment="Center"
                     Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1"
                     Text="https://dor2500.github.io/TechFlex-Toolkit/#menu-guide"/>

            <Button x:Name="BtnBrGo"       Grid.Column="5" Style="{DynamicResource AccentButton}" Content="Go" Padding="13,6" Margin="6,0,6,0"/>
            <Button x:Name="BtnBrExternal" Grid.Column="6" Style="{DynamicResource FluentButton}" Content="Open External" Padding="10,6"/>
        </Grid>
    </Border>

    <!-- Technician Bookmarks Strip -->
    <Border Grid.Row="2" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1,0,1,1" Padding="8,5">
        <ScrollViewer HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Disabled">
            <StackPanel x:Name="PnlBrowserBookmarks" Orientation="Horizontal"/>
        </ScrollViewer>
    </Border>

    <!-- Web Content Host -->
    <Border x:Name="BrViewportHost" Grid.Row="3" Background="#0B0D12" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1,0,1,0">
        <Grid x:Name="PnlBrViewContainer">
            <StackPanel x:Name="PnlBrInitNotice" VerticalAlignment="Center" HorizontalAlignment="Center">
                <TextBlock Text="&#xE774;" FontFamily="Segoe MDL2 Assets" FontSize="38" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                <TextBlock x:Name="TxtBrLoadingMsg" Text="Ready — open any tab or bookmark above to browse inside TechFlex." FontSize="13" Foreground="{DynamicResource TextMuted}" HorizontalAlignment="Center"/>
            </StackPanel>
        </Grid>
    </Border>

    <!-- Status Strip -->
    <Border Grid.Row="4" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="0,0,10,10" Padding="10,4">
        <Grid>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock x:Name="TxtBrStatus" Grid.Column="0" Text="In-app browser ready (links stay inside this window)" FontSize="11" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
            <ProgressBar x:Name="BarBrLoad" Grid.Column="1" Width="120" Height="5" Minimum="0" Maximum="100" Value="0" IsIndeterminate="False" Visibility="Collapsed" VerticalAlignment="Center"/>
        </Grid>
    </Border>
</Grid>
'@

    $rootEl = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new([xml]$xaml))
    $c = @{}
    foreach ($n in @(
        'BrowserRoot', 'PnlBrowserTabs', 'BtnBrNewTab', 'BadgeBrEngine', 'TxtBrEngine',
        'BtnBrBack', 'BtnBrForward', 'BtnBrReload', 'BtnBrHome', 'TxtBrAddress', 'BtnBrGo', 'BtnBrExternal',
        'PnlBrowserBookmarks', 'BrViewportHost', 'PnlBrViewContainer', 'PnlBrInitNotice', 'TxtBrLoadingMsg',
        'TxtBrStatus', 'BarBrLoad'
    )) { $c[$n] = $rootEl.FindName($n) }

    $userDataRoot = if ($env:TECHFLEX_ONLINE_EPHEMERAL -eq '1') {
        Join-Path ([System.IO.Path]::GetTempPath()) 'TechFlex-WebView2\profile'
    } else {
        Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\tools\webview2-profile'
    }

    $st = @{
        RootEl       = $rootEl
        C            = $c
        LangHe       = [bool]$Hebrew
        Light        = [bool]$Light
        LogCallback  = $LogCallback
        InitialUrl   = $InitialUrl
        Tabs         = [System.Collections.Generic.List[hashtable]]::new()
        ActiveTabId  = $null
        NextId       = 1
        Wv2Checked   = $false
        UseWebView2  = $false
        Visible      = $false
        UserDataRoot = $userDataRoot
    }

    $st['T'] = { param([string]$En, [string]$He) if ($st['LangHe']) { $He } else { $En } }.GetNewClosure()

    $st['GetActiveTab'] = {
        foreach ($tb in $st['Tabs']) { if ($tb.Id -eq $st['ActiveTabId']) { return $tb } }
        return $null
    }.GetNewClosure()

    $st['EnsureEngine'] = {
        if (-not $st['Wv2Checked']) {
            $st['Wv2Checked'] = $true
            $st['UseWebView2'] = Initialize-TechFlexWebView2 -AllowDownload $true -LogCallback $st['LogCallback']
            if (-not $st['UseWebView2']) { Set-LegacyBrowserEmulation }
        }
        $st['C'].TxtBrEngine.Text = if ($st['UseWebView2']) { 'Edge WebView2' } else { (& $st['T'] 'Built-in Fallback' 'דפדפן מובנה') }
        return $st['UseWebView2']
    }.GetNewClosure()

    $st['RenderTabStrip'] = {
        $pnl = $st['C'].PnlBrowserTabs
        $pnl.Children.Clear()
        foreach ($tb in $st['Tabs']) {
            $isAct = ($tb.Id -eq $st['ActiveTabId'])
            $pill = [System.Windows.Controls.Border]::new()
            $pill.CornerRadius = [System.Windows.CornerRadius]::new(8)
            $pill.BorderThickness = [System.Windows.Thickness]::new(1)
            $pill.Padding = [System.Windows.Thickness]::new(9, 4, 6, 4)
            $pill.Margin = [System.Windows.Thickness]::new(0, 0, 5, 0)
            $pill.Cursor = [System.Windows.Input.Cursors]::Hand
            $pill.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $(if ($isAct) { 'AccentSoft' } else { 'BgInput' }))
            $pill.SetResourceReference([System.Windows.Controls.Border]::BorderBrushProperty, $(if ($isAct) { 'AccentBrush' } else { 'BorderBrushSubtle' }))

            $row = [System.Windows.Controls.StackPanel]::new(); $row.Orientation = 'Horizontal'
            $ttl = [System.Windows.Controls.TextBlock]::new()
            $ttlTxt = if ($tb.Title) { $tb.Title } else { (& $st['T'] 'New Tab' 'טאב חדש') }
            if ($ttlTxt.Length -gt 24) { $ttlTxt = $ttlTxt.Substring(0, 22) + '...' }
            $ttl.Text = $ttlTxt
            $ttl.FontSize = 11.5
            $ttl.FontWeight = if ($isAct) { 'SemiBold' } else { 'Normal' }
            $ttl.VerticalAlignment = 'Center'
            $ttl.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
            $ttl.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextPrimary')
            [void]$row.Children.Add($ttl)

            if ($st['Tabs'].Count -gt 1) {
                $cls = [System.Windows.Controls.Button]::new()
                $cls.Content = '×'
                $cls.FontSize = 12
                $cls.FontWeight = 'Bold'
                $cls.Padding = [System.Windows.Thickness]::new(4, 0, 4, 0)
                $cls.Background = [System.Windows.Media.Brushes]::Transparent
                $cls.BorderThickness = [System.Windows.Thickness]::new(0)
                $cls.SetResourceReference([System.Windows.Controls.Button]::ForegroundProperty, 'TextMuted')
                $cls.Tag = @{ St = $st; Id = $tb.Id }
                $cls.Add_Click({
                    param($s2, $e2)
                    $e2.Handled = $true
                    & $s2.Tag.St['CloseTab'] $s2.Tag.Id
                })
                [void]$row.Children.Add($cls)
            }

            $pill.Child = $row
            $pill.Tag = @{ St = $st; Id = $tb.Id }
            $pill.Add_MouseLeftButtonUp({
                param($s2, $e2)
                & $s2.Tag.St['SelectTab'] $s2.Tag.Id
            })
            [void]$pnl.Children.Add($pill)
        }
    }.GetNewClosure()

    $st['RenderBookmarks'] = {
        $pnl = $st['C'].PnlBrowserBookmarks
        $pnl.Children.Clear()
        foreach ($bm in @(Get-TechFlexBrowserBookmarks)) {
            $b = [System.Windows.Controls.Button]::new()
            $b.Padding = [System.Windows.Thickness]::new(9, 3, 9, 3)
            $b.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
            $b.SetResourceReference([System.Windows.Controls.Button]::StyleProperty, 'FluentButton')
            $sp = [System.Windows.Controls.StackPanel]::new(); $sp.Orientation = 'Horizontal'
            $ic = [System.Windows.Controls.TextBlock]::new(); $ic.FontFamily = 'Segoe MDL2 Assets'; $ic.Text = $bm.Icon; $ic.FontSize = 11.5; $ic.VerticalAlignment = 'Center'; $ic.Margin = [System.Windows.Thickness]::new(0, 0, 5, 0)
            $lb = [System.Windows.Controls.TextBlock]::new(); $lb.Text = if ($st['LangHe']) { $bm.TitleHe } else { $bm.TitleEn }; $lb.FontSize = 11.5; $lb.VerticalAlignment = 'Center'
            [void]$sp.Children.Add($ic); [void]$sp.Children.Add($lb)
            $b.Content = $sp
            $b.ToolTip = $bm.Url
            $b.Tag = @{ St = $st; Url = $bm.Url }
            $b.Add_Click({
                param($s2, $e2)
                & $s2.Tag.St['Navigate'] $s2.Tag.Url
            })
            [void]$pnl.Children.Add($b)
        }
    }.GetNewClosure()

    $st['SelectTab'] = {
        param([int]$Id)
        $st['ActiveTabId'] = $Id
        foreach ($tb in $st['Tabs']) {
            $vis = if ($tb.Id -eq $Id) { 'Visible' } else { 'Collapsed' }
            $tb.Control.Visibility = $vis
            if ($tb.Id -eq $Id) {
                $st['C'].TxtBrAddress.Text = if ($tb.Url) { $tb.Url } else { '' }
                $st['C'].PnlBrInitNotice.Visibility = 'Collapsed'
            }
        }
        & $st['RenderTabStrip']
    }.GetNewClosure()

    $st['CloseTab'] = {
        param([int]$Id)
        if ($st['Tabs'].Count -le 1) { return }
        $target = $null
        $idx = -1
        for ($i = 0; $i -lt $st['Tabs'].Count; $i++) {
            if ($st['Tabs'][$i].Id -eq $Id) { $target = $st['Tabs'][$i]; $idx = $i; break }
        }
        if (-not $target) { return }
        try { [void]$st['C'].PnlBrViewContainer.Children.Remove($target.Control) } catch { }
        try { if ($target.Control -is [IDisposable]) { $target.Control.Dispose() } } catch { }
        [void]$st['Tabs'].RemoveAt($idx)
        if ($st['ActiveTabId'] -eq $Id) {
            $next = $st['Tabs'][[Math]::Max(0, $idx - 1)]
            & $st['SelectTab'] $next.Id
        } else {
            & $st['RenderTabStrip']
        }
    }.GetNewClosure()

    $st['NavigateTab'] = {
        param($TabObj, [string]$Url)
        $targetUrl = Resolve-TechFlexBrowserUrl $Url
        $TabObj.Url = $targetUrl
        if ($TabObj.Id -eq $st['ActiveTabId']) {
            $st['C'].TxtBrAddress.Text = $targetUrl
            $st['C'].BarBrLoad.Visibility = 'Visible'
            $st['C'].BarBrLoad.IsIndeterminate = $true
            $st['C'].TxtBrStatus.Text = (& $st['T'] "Loading $targetUrl..." "טוען את $targetUrl...")
        }
        if ($TabObj.Kind -eq 'Wv2') {
            if ($TabObj.Ready -and $TabObj.Control.CoreWebView2) {
                $TabObj.Control.CoreWebView2.Navigate($targetUrl)
            } else {
                $TabObj.PendingUrl = $targetUrl
            }
        } else {
            try { $TabObj.Control.Navigate($targetUrl) } catch { }
        }
    }.GetNewClosure()

    $st['CreateTab'] = {
        param([string]$Url = '')
        if ($st['Tabs'].Count -ge 10) {
            $act = & $st['GetActiveTab']
            if ($act) {
                if ($Url) { & $st['NavigateTab'] $act $Url }
                return $act
            }
        }
        $useWv2 = & $st['EnsureEngine']
        $tabId = $st['NextId']++
        $tabObj = @{
            Id         = $tabId
            Kind       = if ($useWv2) { 'Wv2' } else { 'Legacy' }
            Title      = (& $st['T'] 'Loading...' 'טוען...')
            Url        = if ($Url) { Resolve-TechFlexBrowserUrl $Url } else { $st['InitialUrl'] }
            PendingUrl = if ($Url) { Resolve-TechFlexBrowserUrl $Url } else { $st['InitialUrl'] }
            Ready      = $false
            Control    = $null
        }

        if ($useWv2) {
            $props = [Microsoft.Web.WebView2.Wpf.CoreWebView2CreationProperties]::new()
            $props.UserDataFolder = $st['UserDataRoot']
            $wv = [Microsoft.Web.WebView2.Wpf.WebView2]::new()
            $wv.CreationProperties = $props
            $wv.DefaultBackgroundColor = [System.Drawing.Color]::FromArgb(255, 11, 13, 18)
            $wv.Tag = @{ St = $st; Tab = $tabObj }

            $wv.add_CoreWebView2InitializationCompleted({
                param($sender, $e)
                $tg = $sender.Tag; $tb = $tg.Tab; $sMain = $tg.St
                if ($e.IsSuccess -and $sender.CoreWebView2) {
                    $tb.Ready = $true
                    $core = $sender.CoreWebView2
                    try {
                        $core.Settings.AreDefaultContextMenusEnabled = $true
                        $core.Settings.IsStatusBarEnabled = $false
                    } catch { }
                    $core.add_DocumentTitleChanged({
                        param($c2, $e2)
                        $tb.Title = $c2.DocumentTitle
                        & $sMain['RenderTabStrip']
                    }.GetNewClosure())
                    $core.add_NavigationStarting({
                        param($c2, $e2)
                        $tb.Url = $e2.Uri
                        if ($tb.Id -eq $sMain['ActiveTabId']) {
                            $sMain['C'].TxtBrAddress.Text = $e2.Uri
                            $sMain['C'].BarBrLoad.Visibility = 'Visible'
                            $sMain['C'].BarBrLoad.IsIndeterminate = $true
                            $sMain['C'].TxtBrStatus.Text = (& $sMain['T'] "Loading $($e2.Uri)..." "טוען את $($e2.Uri)...")
                        }
                    }.GetNewClosure())
                    $core.add_NavigationCompleted({
                        param($c2, $e2)
                        if ($tb.Id -eq $sMain['ActiveTabId']) {
                            $sMain['C'].BarBrLoad.Visibility = 'Collapsed'
                            $sMain['C'].BarBrLoad.IsIndeterminate = $false
                            $sMain['C'].TxtBrStatus.Text = if ($e2.IsSuccess) { (& $sMain['T'] "Loaded: $($c2.Source)" "נטען: $($c2.Source)") } else { (& $sMain['T'] "Load warning ($($e2.WebErrorStatus))" "שגיאת טעינה ($($e2.WebErrorStatus))") }
                        }
                    }.GetNewClosure())
                    # Intercept ALL target=_blank / popup window calls so everything stays IN-APP!
                    $core.add_NewWindowRequested({
                        param($c2, $e2)
                        $e2.Handled = $true
                        $newUri = [string]$e2.Uri
                        if ($newUri) {
                            $null = & $sMain['CreateTab'] $newUri
                        }
                    }.GetNewClosure())
                    if ($tb.PendingUrl) {
                        $core.Navigate($tb.PendingUrl)
                    }
                }
            })
            $tabObj.Control = $wv
            [void]$st['C'].PnlBrViewContainer.Children.Add($wv)
            $null = $wv.EnsureCoreWebView2Async()
        } else {
            $wb = [System.Windows.Controls.WebBrowser]::new()
            $wb.Tag = @{ St = $st; Tab = $tabObj }
            $wb.add_Navigated({
                param($sender, $e)
                $tg = $sender.Tag; $tb = $tg.Tab; $sMain = $tg.St
                $tb.Url = "$($e.Uri)"
                if ($tb.Id -eq $sMain['ActiveTabId']) {
                    $sMain['C'].TxtBrAddress.Text = $tb.Url
                    $sMain['C'].BarBrLoad.Visibility = 'Collapsed'
                    $sMain['C'].TxtBrStatus.Text = $tb.Url
                }
                try {
                    $ax = $sender.GetType().GetField('_axIWebBrowser2', [System.Reflection.BindingFlags]'Instance,NonPublic')
                    if ($ax) {
                        $com = $ax.GetValue($sender)
                        if ($com) { [void]$com.GetType().InvokeMember('Silent', [System.Reflection.BindingFlags]::SetProperty, $null, $com, @($true)) }
                    }
                } catch { }
            })
            $wb.add_LoadCompleted({
                param($sender, $e)
                $tg = $sender.Tag; $tb = $tg.Tab; $sMain = $tg.St
                try {
                    $tStr = "$($sender.Document.title)"
                    if ($tStr) { $tb.Title = $tStr; & $sMain['RenderTabStrip'] }
                } catch { }
            })
            $tabObj.Control = $wb
            $tabObj.Ready = $true
            [void]$st['C'].PnlBrViewContainer.Children.Add($wb)
            if ($tabObj.PendingUrl) { try { $wb.Navigate($tabObj.PendingUrl) } catch { } }
        }

        [void]$st['Tabs'].Add($tabObj)
        & $st['SelectTab'] $tabId
        return $tabObj
    }.GetNewClosure()

    $st['Navigate'] = {
        param([string]$Url, [switch]$NewTab)
        $clean = Resolve-TechFlexBrowserUrl $Url
        $act = & $st['GetActiveTab']
        if ($NewTab -or -not $act) {
            $null = & $st['CreateTab'] $clean
        } else {
            & $st['NavigateTab'] $act $clean
        }
    }.GetNewClosure()

    $st['OnEnterPage'] = {
        $st['Visible'] = $true
        if ($st['Tabs'].Count -eq 0) {
            $null = & $st['CreateTab'] $st['InitialUrl']
        }
    }.GetNewClosure()

    $st['OnLeavePage'] = {
        $st['Visible'] = $false
    }.GetNewClosure()

    $st['Cleanup'] = {
        foreach ($tb in @($st['Tabs'])) {
            try { if ($tb.Control -is [IDisposable]) { $tb.Control.Dispose() } } catch { }
        }
        $st['Tabs'].Clear()
        if ($env:TECHFLEX_ONLINE_EPHEMERAL -eq '1' -and (Test-Path -LiteralPath $st['UserDataRoot'])) {
            try { Remove-Item -LiteralPath (Split-Path -Parent $st['UserDataRoot']) -Recurse -Force -ErrorAction SilentlyContinue } catch { }
        }
    }.GetNewClosure()

    # Wire Toolbar Events
    $c.BtnBrNewTab.Tag = $st
    $c.BtnBrNewTab.Add_Click({ param($s2, $e2) $null = & $s2.Tag['CreateTab'] $s2.Tag['InitialUrl'] })

    $c.BtnBrGo.Tag = $st
    $c.BtnBrGo.Add_Click({ param($s2, $e2) & $s2.Tag['Navigate'] $s2.Tag['C'].TxtBrAddress.Text })

    $c.TxtBrAddress.Tag = $st
    $c.TxtBrAddress.Add_KeyDown({
        param($s2, $e2)
        if ($e2.Key -eq 'Return') {
            $e2.Handled = $true
            & $s2.Tag['Navigate'] $s2.Text
        }
    })

    $c.BtnBrHome.Tag = $st
    $c.BtnBrHome.Add_Click({ param($s2, $e2) & $s2.Tag['Navigate'] $s2.Tag['InitialUrl'] })

    $c.BtnBrBack.Tag = $st
    $c.BtnBrBack.Add_Click({
        $act = & $s2.Tag['GetActiveTab']
        if (-not $act) { return }
        if ($act.Kind -eq 'Wv2' -and $act.Control.CanGoBack) { $act.Control.GoBack() }
        elseif ($act.Kind -eq 'Legacy' -and $act.Control.CanGoBack) { $act.Control.GoBack() }
    })

    $c.BtnBrForward.Tag = $st
    $c.BtnBrForward.Add_Click({
        $act = & $s2.Tag['GetActiveTab']
        if (-not $act) { return }
        if ($act.Kind -eq 'Wv2' -and $act.Control.CanGoForward) { $act.Control.GoForward() }
        elseif ($act.Kind -eq 'Legacy' -and $act.Control.CanGoForward) { $act.Control.GoForward() }
    })

    $c.BtnBrReload.Tag = $st
    $c.BtnBrReload.Add_Click({
        $act = & $s2.Tag['GetActiveTab']
        if (-not $act) { return }
        if ($act.Kind -eq 'Wv2' -and $act.Control.CoreWebView2) { $act.Control.Reload() }
        elseif ($act.Kind -eq 'Legacy') { $act.Control.Refresh() }
    })

    $c.BtnBrExternal.Tag = $st
    $c.BtnBrExternal.Add_Click({
        $act = & $s2.Tag['GetActiveTab']
        $u = if ($act -and $act.Url) { $act.Url } else { $s2.Tag['C'].TxtBrAddress.Text }
        if ($u -match '^https?://') { Start-Process $u }
    })

    $st['SetLanguage'] = {
        param([bool]$IsHe, [bool]$IsLight = $false)
        $st['LangHe'] = [bool]$IsHe
        $st['Light'] = [bool]$IsLight
        $c = $st['C']
        $c.BrowserRoot.FlowDirection = if ($IsHe) { 'RightToLeft' } else { 'LeftToRight' }
        $c.BtnBrNewTab.Content = & $st['T'] '+ New Tab' '+ טאב חדש'
        $c.BtnBrGo.Content = & $st['T'] 'Go' 'עבור'
        $c.BtnBrExternal.Content = & $st['T'] 'Open External' 'פתח בדפדפן חיצוני'
        $c.TxtBrLoadingMsg.Text = & $st['T'] 'Ready — open any tab or bookmark above to browse inside TechFlex.' 'מוכן — בחרו טאב או סימנייה לגלישה ישירות מתוך TechFlex.'
        if ($st['Tabs'].Count -eq 0) {
            $c.TxtBrStatus.Text = & $st['T'] 'In-app browser ready (links stay inside this window)' 'דפדפן פנימי מוכן (כל הקישורים והחלונות נפתחים בתוך הכלי)'
        }
        if ($st['Wv2Checked']) {
            $c.TxtBrEngine.Text = if ($st['UseWebView2']) { 'Edge WebView2' } else { (& $st['T'] 'Built-in Fallback' 'דפדפן מובנה') }
        }
        & $st['RenderTabStrip']
        & $st['RenderBookmarks']
    }.GetNewClosure()

    & $st['SetLanguage'] -IsHe:$Hebrew -IsLight:$Light

    return [PSCustomObject]@{
        RootElement = $rootEl
        Controls    = $c
        OpenUrl     = $st['Navigate']
        OnEnterPage = $st['OnEnterPage']
        OnLeavePage = $st['OnLeavePage']
        SetLanguage = $st['SetLanguage']
        Cleanup     = $st['Cleanup']
    }
}

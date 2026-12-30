# toolbox.ps1
# Pro Toolbox: one-click quick fixes, Windows tweaks, network / backup / diagnostics tools,
# hardware tests, optional Windows features and classic Control Panel shortcuts.
#
# Kind = 'Task' -> runs in the background runspace (modules loaded, $logCb and $TaskParams available)
# Kind = 'Ui'   -> runs on the UI thread (opens a window / launches a console)
# Confirm = $true -> the UI asks before running.  PickFolder = $true -> the UI asks for a folder first.

function Get-ToolboxOutDir {
    $dir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'TechFlex-Reports'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    return $dir
}

function Write-ToolboxTable {
    param($InputObject, [scriptblock]$LogCallback, [int]$Width = 160)
    $items = @($InputObject)
    if ($items.Count -eq 0) { if ($LogCallback) { & $LogCallback '(no results)' 'WARN' }; return }
    $text = $items | Format-Table -AutoSize | Out-String -Width $Width
    foreach ($line in ($text -split "`r?`n")) {
        if ($line.Trim() -and $LogCallback) { & $LogCallback $line.TrimEnd() 'INFO' }
    }
}

function Set-TechFlexRegValue {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)]$Value,
        [ValidateSet('DWord', 'String', 'QWord')][string]$Type = 'DWord'
    )
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
}

function Restart-ExplorerShell {
    param([scriptblock]$LogCallback)
    if ($LogCallback) { & $LogCallback 'Restarting Windows Explorer...' 'INFO' }
    Get-Process -Name explorer -ErrorAction SilentlyContinue | Stop-Process -Force
    # Winlogon restarts the shell by itself (AutoRestartShell); only start it if it did not come back.
    for ($i = 0; $i -lt 10; $i++) {
        Start-Sleep -Milliseconds 500
        if (Get-Process -Name explorer -ErrorAction SilentlyContinue) { break }
    }
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
    if ($LogCallback) { & $LogCallback 'Explorer restarted.' 'OK' }
}

function Invoke-RebuildIconCache {
    param([scriptblock]$LogCallback)
    Get-Process -Name explorer -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1
    $paths = @(
        (Join-Path $env:LOCALAPPDATA 'IconCache.db'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer\iconcache_*.db'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer\thumbcache_*.db')
    )
    $n = 0
    foreach ($p in $paths) {
        Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue | ForEach-Object {
            try { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop; $n++ } catch { }
        }
    }
    if ($LogCallback) { & $LogCallback "Deleted $n icon/thumbnail cache file(s)." 'OK' }
    Restart-ExplorerShell -LogCallback $LogCallback
}

function Invoke-RebuildSearchIndex {
    param([scriptblock]$LogCallback)
    if ($LogCallback) { & $LogCallback 'Resetting Windows Search index (it rebuilds in the background)...' 'INFO' }
    Stop-Service -Name WSearch -Force -ErrorAction SilentlyContinue
    Set-TechFlexRegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows Search' -Name 'SetupCompletedSuccessfully' -Value 0
    Start-Service -Name WSearch -ErrorAction SilentlyContinue
    if ($LogCallback) { & $LogCallback 'Search index reset. Results improve as it re-indexes.' 'OK' }
}

function Invoke-RepairWmiRepository {
    param([scriptblock]$LogCallback)
    $verify = (& winmgmt.exe /verifyrepository 2>&1 | Out-String).Trim()
    if ($LogCallback) { & $LogCallback "winmgmt /verifyrepository: $verify" 'INFO' }
    if ($verify -match 'inconsistent|לא עקבי') {
        $salv = (& winmgmt.exe /salvagerepository 2>&1 | Out-String).Trim()
        if ($LogCallback) { & $LogCallback "winmgmt /salvagerepository: $salv" 'OK' }
    } elseif ($LogCallback) { & $LogCallback 'WMI repository is consistent - nothing to repair.' 'OK' }
}

function Invoke-ReregisterShellApps {
    param([scriptblock]$LogCallback)
    $names = 'Microsoft.Windows.ShellExperienceHost', 'Microsoft.Windows.StartMenuExperienceHost', 'Microsoft.Windows.Search', 'windows.immersivecontrolpanel'
    foreach ($n in $names) {
        Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $_.InstallLocation 'AppXManifest.xml') -ErrorAction Stop
                if ($LogCallback) { & $LogCallback "Re-registered $($_.Name)" 'OK' }
            } catch { if ($LogCallback) { & $LogCallback "$($_.Exception.Message)" 'WARN' } }
        }
    }
}

function Get-SavedWifiPasswords {
    $out = @()
    $profiles = (netsh wlan show profiles) | Select-String ':\s*(.+)$' | Where-Object { $_.Line -match 'All User Profile|כל פרופילי|User Profile' } | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() }
    foreach ($p in $profiles) {
        $detail = netsh wlan show profile name="$p" key=clear
        $key = ($detail | Select-String '(Key Content|תוכן מפתח)\s*:\s*(.+)$' | Select-Object -First 1)
        $out += [PSCustomObject]@{ Network = $p; Password = $(if ($key) { $key.Matches[0].Groups[2].Value.Trim() } else { '(open / none)' }) }
    }
    return $out
}

function Invoke-DownloadSpeedTest {
    param([scriptblock]$LogCallback)
    $bytes = 50MB
    $url = "https://speed.cloudflare.com/__down?bytes=$bytes"
    if ($LogCallback) { & $LogCallback 'Downloading 50 MB test file from Cloudflare...' 'INFO' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $wc = [System.Net.WebClient]::new()
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $data = $wc.DownloadData($url)
    $sw.Stop()
    $mbps = [math]::Round(($data.Length * 8 / 1e6) / $sw.Elapsed.TotalSeconds, 1)
    if ($LogCallback) { & $LogCallback "Download speed: $mbps Mbps ($([math]::Round($data.Length / 1MB, 1)) MB in $([math]::Round($sw.Elapsed.TotalSeconds, 1)) s)" 'OK' }
}

function Get-PublicIpInfo {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $r = Invoke-RestMethod -Uri 'https://ipinfo.io/json' -TimeoutSec 10
    return [PSCustomObject]@{ PublicIP = $r.ip; ISP = $r.org; City = $r.city; Country = $r.country }
}

function Get-DiskSmartHealth {
    $list = @()
    foreach ($d in (Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        $rc = $d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
        $list += [PSCustomObject]@{
            Disk       = $d.FriendlyName
            Type       = "$($d.MediaType)/$($d.BusType)"
            SizeGB     = [math]::Round($d.Size / 1GB)
            Health     = $d.HealthStatus
            TempC      = $(if ($rc) { $rc.Temperature } else { '' })
            WearPct    = $(if ($rc) { $rc.Wear } else { '' })
            ReadErrors = $(if ($rc) { $rc.ReadErrorsTotal } else { '' })
            PowerOnHrs = $(if ($rc) { $rc.PowerOnHours } else { '' })
        }
    }
    return $list
}

function Get-WindowsKeyAndActivation {
    $sls = Get-CimInstance -ClassName SoftwareLicensingService -ErrorAction SilentlyContinue
    $prod = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f'" -ErrorAction SilentlyContinue | Select-Object -First 1
    $statusMap = @{ 0 = 'Unlicensed'; 1 = 'Licensed (Activated)'; 2 = 'OOB Grace'; 3 = 'OOT Grace'; 4 = 'Non-Genuine Grace'; 5 = 'Notification'; 6 = 'Extended Grace' }
    return [PSCustomObject]@{
        Edition        = (Get-CimInstance Win32_OperatingSystem).Caption
        Activation     = $(if ($prod) { $statusMap[[int]$prod.LicenseStatus] } else { 'Unknown' })
        Channel        = $(if ($prod) { $prod.ProductKeyChannel } else { '' })
        PartialKey     = $(if ($prod) { "XXXXX-XXXXX-XXXXX-XXXXX-$($prod.PartialProductKey)" } else { '' })
        BiosOemKey     = $(if ($sls -and $sls.OA3xOriginalProductKey) { $sls.OA3xOriginalProductKey } else { '(none in firmware)' })
    }
}

function Get-RamModules {
    Get-CimInstance Win32_PhysicalMemory | ForEach-Object {
        [PSCustomObject]@{
            Slot   = $_.DeviceLocator
            SizeGB = [math]::Round($_.Capacity / 1GB)
            MHz    = $_.ConfiguredClockSpeed
            Maker  = "$($_.Manufacturer)".Trim()
            Part   = "$($_.PartNumber)".Trim()
        }
    }
}

function Get-UptimeInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    $up = (Get-Date) - $os.LastBootUpTime
    return [PSCustomObject]@{ LastBoot = $os.LastBootUpTime; Uptime = ('{0}d {1}h {2}m' -f $up.Days, $up.Hours, $up.Minutes); InstallDate = $os.InstallDate }
}

function Enable-TechFlexOptionalFeature {
    param([Parameter(Mandatory)][string[]]$FeatureNames, [scriptblock]$LogCallback)
    $restart = $false
    foreach ($f in $FeatureNames) {
        if ($LogCallback) { & $LogCallback "Enabling Windows feature '$f' (may take a few minutes)..." 'INFO' }
        try {
            $r = Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart -ErrorAction Stop
            if ($r.RestartNeeded) { $restart = $true }
            if ($LogCallback) { & $LogCallback "'$f' enabled." 'OK' }
        } catch { if ($LogCallback) { & $LogCallback "'$f' failed: $($_.Exception.Message)" 'ERR' } }
    }
    if ($restart -and $LogCallback) { & $LogCallback 'A restart is required to finish.' 'WARN' }
}

function Reset-HostsFile {
    param([scriptblock]$LogCallback)
    $hosts = Join-Path $env:WINDIR 'System32\drivers\etc\hosts'
    Copy-Item -LiteralPath $hosts -Destination "$hosts.techflex-$(Get-Date -Format yyyyMMddHHmmss).bak" -Force
    $default = "# Copyright (c) 1993-2009 Microsoft Corp.`r`n#`r`n# This is a sample HOSTS file used by Microsoft TCP/IP for Windows.`r`n#`r`n# localhost name resolution is handled within DNS itself.`r`n#`t127.0.0.1       localhost`r`n#`t::1             localhost`r`n"
    [IO.File]::WriteAllText($hosts, $default, [Text.Encoding]::ASCII)
    ipconfig /flushdns | Out-Null
    if ($LogCallback) { & $LogCallback 'hosts file reset to Windows default (backup saved next to it).' 'OK' }
}

function Show-DeadPixelTest {
    $colors = '#FF0000', '#00FF00', '#0000FF', '#FFFFFF', '#000000', '#808080'
    $w = [System.Windows.Window]::new()
    $w.WindowStyle = 'None'; $w.WindowState = 'Maximized'; $w.Topmost = $true; $w.ResizeMode = 'NoResize'; $w.Cursor = [System.Windows.Input.Cursors]::None
    $state = @{ I = 0 }
    $bc = [System.Windows.Media.BrushConverter]::new()
    $w.Background = $bc.ConvertFromString($colors[0])
    $tip = [System.Windows.Controls.TextBlock]::new()
    $tip.Text = 'Click / Space = next color   |   Esc = exit'
    $tip.Foreground = [System.Windows.Media.Brushes]::Gray; $tip.FontSize = 16; $tip.Margin = '20'
    $w.Content = $tip
    $next = { $state.I = ($state.I + 1) % $colors.Count; $w.Background = $bc.ConvertFromString($colors[$state.I]); $tip.Visibility = 'Collapsed' }
    $w.Add_MouseLeftButtonUp($next)
    $w.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $w.Close() } elseif ($e.Key -in 'Space', 'Right', 'Enter') { & $next } })
    $w.ShowDialog() | Out-Null
}

function Show-KeyboardTest {
    $w = [System.Windows.Window]::new()
    $w.Title = 'TechFlex - Keyboard Tester'; $w.Width = 760; $w.Height = 420; $w.WindowStartupLocation = 'CenterScreen'
    $w.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#0F172A')
    $sp = [System.Windows.Controls.StackPanel]::new(); $sp.Margin = '20'
    $big = [System.Windows.Controls.TextBlock]::new(); $big.Text = 'Press any key...'; $big.FontSize = 44; $big.FontWeight = 'Bold'; $big.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#38BDF8'); $big.HorizontalAlignment = 'Center'
    $info = [System.Windows.Controls.TextBlock]::new(); $info.FontSize = 13; $info.Foreground = [System.Windows.Media.Brushes]::LightGray; $info.HorizontalAlignment = 'Center'; $info.Margin = '0,8,0,14'
    $seen = [System.Windows.Controls.TextBlock]::new(); $seen.TextWrapping = 'Wrap'; $seen.FontFamily = 'Consolas'; $seen.FontSize = 13; $seen.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#4ADE80')
    $sp.Children.Add($big) | Out-Null; $sp.Children.Add($info) | Out-Null; $sp.Children.Add($seen) | Out-Null
    $w.Content = $sp
    $set = [System.Collections.Generic.SortedSet[string]]::new()
    $w.Add_PreviewKeyDown({
        param($s, $e)
        $k = if ($e.Key -eq 'System') { $e.SystemKey } else { $e.Key }
        $big.Text = "$k"
        $info.Text = "Virtual key: $([System.Windows.Input.KeyInterop]::VirtualKeyFromKey($k))   |   Keys tested: $($set.Count + [int](-not $set.Contains("$k")))"
        [void]$set.Add("$k")
        $seen.Text = ($set -join '  ')
        $e.Handled = $true
    })
    $w.ShowDialog() | Out-Null
}

function Start-SpeakerTest {
    $wav = Join-Path $env:WINDIR 'Media\Windows Notify System Generic.wav'
    if (-not (Test-Path $wav)) { $wav = Get-ChildItem (Join-Path $env:WINDIR 'Media') -Filter *.wav | Select-Object -First 1 -ExpandProperty FullName }
    if ($wav) { [System.Media.SoundPlayer]::new($wav).Play() }
}

function New-GodModeFolder {
    $p = Join-Path ([Environment]::GetFolderPath('Desktop')) 'GodMode.{ED7BA470-8E54-465E-825C-99712043E01C}'
    if (-not (Test-Path -LiteralPath $p)) { New-Item -ItemType Directory -Path $p | Out-Null }
    Start-Process explorer.exe -ArgumentList "`"$p`""
}


# ---------------- Magic Lab (original native helpers, v1.17.0) ----------------
function Write-MagicLine { param($LogCallback,[string]$Text,[string]$Level='INFO') if ($LogCallback) { & $LogCallback $Text $Level } }
function Get-MagicSnapshotData {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction SilentlyContinue
    $ip = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254*' -and $_.IPAddress -ne '127.0.0.1' } | Select-Object -First 1).IPAddress
    [PSCustomObject]@{
        TakenAt=(Get-Date).ToString('s'); Computer=$env:COMPUTERNAME; User=$env:USERNAME
        OS=$os.Caption; Build=$os.BuildNumber; Model=$cs.Model
        RamGB=$(if ($cs -and $cs.TotalPhysicalMemory) { [math]::Round($cs.TotalPhysicalMemory/1GB,1) } else { $null })
        FreeDiskGB=$(if ($disk -and $null -ne $disk.FreeSpace) { [math]::Round($disk.FreeSpace/1GB,1) } else { $null }); IP=$ip
        AutoStoppedServices=@(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.StartType -eq 'Automatic' -and $_.Status -ne 'Running' }).Count
        StartupApps=@(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue).Count
        PendingReboot=[bool](Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
    }
}
function Save-MagicSnapshot { param($LogCallback)
    $o=Join-Path (Get-ToolboxOutDir) 'MagicSnapshot.json'
    Get-MagicSnapshotData | ConvertTo-Json | Set-Content -LiteralPath $o -Encoding UTF8
    Write-MagicLine $LogCallback "Time Machine snapshot saved: $o" 'OK'
}
function Compare-MagicSnapshot { param($LogCallback)
    $o=Join-Path (Get-ToolboxOutDir) 'MagicSnapshot.json'
    if (-not (Test-Path -LiteralPath $o)) { Write-MagicLine $LogCallback 'No snapshot yet. Run Save Time Machine Snapshot first.' 'WARN'; return }
    try { $old=Get-Content -LiteralPath $o -Raw -Encoding UTF8 | ConvertFrom-Json } catch { Write-MagicLine $LogCallback 'Snapshot file is corrupt. Run Save Time Machine Snapshot again to replace it.' 'WARN'; return }
    $new=Get-MagicSnapshotData
    Write-MagicLine $LogCallback "Comparing $($old.TakenAt) -> $($new.TakenAt)" 'INFO'
    foreach ($k in $new.PSObject.Properties.Name) {
        if ("$($old.$k)" -ne "$($new.$k)") { Write-MagicLine $LogCallback "$k : $($old.$k) -> $($new.$k)" 'WARN' }
    }
    Write-MagicLine $LogCallback 'Comparison done. Only changed lines are shown.' 'OK'
}
function Invoke-MagicSlowCheck { param($LogCallback)
    $os=Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue; $free=$(if ($os) { [math]::Round($os.FreePhysicalMemory/1MB,1) } else { 0 })
    Write-MagicLine $LogCallback "Free RAM: $free GB. Top memory processes:" 'INFO'
    Write-ToolboxTable (Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 8 Name,@{n='RAM_MB';e={[math]::Round($_.WorkingSet64/1MB)}},@{n='CPU_s';e={[math]::Round($_.CPU)}}) $LogCallback
    $disk=Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback ("Free disk: {0} GB" -f $(if ($disk) { [math]::Round($disk.FreeSpace/1GB,1) } else { 'unknown' })) 'INFO'
    if ($free -lt 1) { Write-MagicLine $LogCallback 'Verdict: RAM pressure is the likely culprit.' 'WARN' }
    elseif ($disk -and $disk.FreeSpace -lt 10GB) { Write-MagicLine $LogCallback 'Verdict: low free disk space is the likely culprit.' 'WARN' }
    else { Write-MagicLine $LogCallback 'Verdict: no obvious RAM/disk culprit; check the top processes above.' 'OK' }
}
function Invoke-MagicChangedYesterday { param($LogCallback)
    $since=(Get-Date).AddDays(-1)
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='System','Application';Level=1,2;StartTime=$since} -MaxEvents 300 -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "Errors/critical events in last 24h: $($ev.Count)" 'INFO'
    Write-ToolboxTable ($ev | Group-Object ProviderName | Sort-Object Count -Descending | Select-Object -First 10 Count,Name) $LogCallback
    $dl=Join-Path $env:USERPROFILE 'Downloads'
    $new=@(Get-ChildItem $dl -File -ErrorAction SilentlyContinue | Where-Object LastWriteTime -gt $since)
    Write-MagicLine $LogCallback "New/changed files in Downloads (24h): $($new.Count)" 'INFO'
}
function Test-MagicPing { param([string]$Target) try { $r=Test-Connection $Target -Count 2 -Quiet -ErrorAction Stop; return [bool]$r } catch { return $false } }
function Invoke-MagicInternetBlame { param($LogCallback)
    $cfg=Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object IPv4DefaultGateway | Select-Object -First 1
    $gw=$cfg.IPv4DefaultGateway.NextHop; $dns=($cfg.DNSServer.ServerAddresses | Select-Object -First 1)
    $gwOk=if($gw){Test-MagicPing $gw}else{$false}; $netOk=Test-MagicPing '1.1.1.1'
    $dnsOk=$false; try { $null=Resolve-DnsName 'microsoft.com' -QuickTimeout -ErrorAction Stop; $dnsOk=$true } catch {}
    Write-MagicLine $LogCallback "Gateway $gw : $gwOk | Internet 1.1.1.1 : $netOk | DNS $dns resolve : $dnsOk" 'INFO'
    if (-not $gwOk) { Write-MagicLine $LogCallback 'Verdict: local network / router / cable / Wi-Fi.' 'WARN' }
    elseif (-not $netOk) { Write-MagicLine $LogCallback 'Verdict: router is alive, ISP/internet side is down.' 'WARN' }
    elseif (-not $dnsOk) { Write-MagicLine $LogCallback 'Verdict: internet works, DNS is the problem.' 'WARN' }
    else { Write-MagicLine $LogCallback 'Verdict: gateway, internet and DNS all answer.' 'OK' }
}
function Invoke-MagicCrashDetective { param($LogCallback)
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='Application';Id=1000,1001,1002;StartTime=(Get-Date).AddDays(-14)} -MaxEvents 200 -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "App crashes/hangs in 14 days: $($ev.Count)" 'INFO'
    Write-ToolboxTable ($ev | ForEach-Object { if ($_.Message -match 'Faulting application name:\s*([^,]+)') { $Matches[1].Trim() } elseif ($_.Message -match 'The program\s+(\S+)') { $Matches[1] } else { $_.ProviderName } } | Group-Object | Sort-Object Count -Descending | Select-Object -First 12 Count,Name) $LogCallback
}
function Invoke-MagicBsodStory { param($LogCallback)
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='System';Id=1001;StartTime=(Get-Date).AddDays(-90)} -MaxEvents 20 -ErrorAction SilentlyContinue | Where-Object ProviderName -match 'BugCheck|WER')
    if (-not $ev) { Write-MagicLine $LogCallback 'No blue-screen BugCheck events in 90 days.' 'OK'; return }
    foreach ($e in $ev) { Write-MagicLine $LogCallback "$($e.TimeCreated) $($e.Message.Split([Environment]::NewLine)[0])" 'WARN' }
}
function Invoke-MagicCertRadar { param($LogCallback)
    $rows=@()
    foreach ($store in 'Cert:\LocalMachine\My','Cert:\CurrentUser\My') {
        $rows += Get-ChildItem $store -ErrorAction SilentlyContinue | Where-Object NotAfter -lt (Get-Date).AddDays(90) | Select-Object @{n='Store';e={$store}},Subject,NotAfter,@{n='DaysLeft';e={[int]($_.NotAfter-(Get-Date)).TotalDays}}
    }
    if ($rows) { Write-ToolboxTable ($rows | Sort-Object NotAfter) $LogCallback 220 } else { Write-MagicLine $LogCallback 'No certificates expiring in the next 90 days.' 'OK' }
}
function Invoke-MagicPasswordRadar { param($LogCallback)
    $rows=Get-LocalUser -ErrorAction SilentlyContinue | Select-Object Name,Enabled,PasswordLastSet,PasswordExpires,@{n='DaysLeft';e={if($_.PasswordExpires){[int]($_.PasswordExpires-(Get-Date)).TotalDays}else{'never'}}}
    Write-ToolboxTable $rows $LogCallback 220
}
function Invoke-MagicTaskBombs { param($LogCallback)
    $rows=Get-ScheduledTask -ErrorAction SilentlyContinue | ForEach-Object { $info=$_ | Get-ScheduledTaskInfo -ErrorAction SilentlyContinue; [PSCustomObject]@{Task=$_.TaskName;State=$_.State;LastResult=$info.LastTaskResult;NextRun=$info.NextRunTime} } | Where-Object { $_.LastResult -ne 0 -and $_.LastResult -ne 267009 } | Select-Object -First 25
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No failed scheduled tasks found.' 'OK' }
}
function Invoke-MagicZombieServices { param($LogCallback)
    $rows=Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.StartType -eq 'Automatic' -and $_.Status -ne 'Running' } | Select-Object Name,DisplayName,Status
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No zombie automatic services.' 'OK' }
}
function Invoke-MagicGhostDevices { param($LogCallback)
    $rows=Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { -not $_.Present } | Select-Object -First 40 Class,FriendlyName,Status
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No ghost (disconnected) devices listed.' 'OK' }
}
function Get-MagicFolderSizeGB { param([string]$Path) if (-not (Test-Path $Path)) { return 0 }; $sum=(Get-ChildItem $Path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum; return [math]::Round($sum/1GB,2) }
function Invoke-MagicDiskTreasure { param($LogCallback)
    $rows=@('Desktop','Downloads','Documents','Pictures','Videos','Music') | ForEach-Object { [PSCustomObject]@{Folder=$_;GB=Get-MagicFolderSizeGB (Join-Path $env:USERPROFILE $_)} } | Sort-Object GB -Descending
    Write-ToolboxTable $rows $LogCallback
}
function Invoke-MagicDesktopChaos { param($LogCallback)
    $d=[Environment]::GetFolderPath('Desktop'); $items=@(Get-ChildItem $d -Force -ErrorAction SilentlyContinue)
    $score=[math]::Min(100,$items.Count*2)
    Write-MagicLine $LogCallback "Desktop items: $($items.Count). Chaos score: $score/100." $(if($score -gt 60){'WARN'}else{'OK'})
    Write-ToolboxTable ($items | Group-Object Extension | Sort-Object Count -Descending | Select-Object -First 10 Count,Name) $LogCallback
}
function Invoke-MagicOldDownloads { param($LogCallback)
    $dl=Join-Path $env:USERPROFILE 'Downloads'
    $rows=Get-ChildItem $dl -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-90) } | Sort-Object Length -Descending | Select-Object -First 25 Name,@{n='MB';e={[math]::Round($_.Length/1MB,1)}},LastWriteTime
    if ($rows) { Write-MagicLine $LogCallback 'Preview only - nothing was deleted.' 'WARN'; Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No downloads older than 90 days.' 'OK' }
}
function Invoke-MagicDuplicateDownloads { param($LogCallback)
    $dl=Join-Path $env:USERPROFILE 'Downloads'
    $files=@(Get-ChildItem $dl -File -ErrorAction SilentlyContinue | Where-Object Length -gt 10MB | Select-Object -First 200)
    $groups=$files | Group-Object Length | Where-Object Count -gt 1
    $rows=@()
    foreach ($g in $groups) { $hashes=$g.Group | ForEach-Object { [PSCustomObject]@{Name=$_.Name;MB=[math]::Round($_.Length/1MB,1);Hash=(Get-FileHash $_.FullName -Algorithm SHA256 -ErrorAction SilentlyContinue).Hash} }; $rows += $hashes | Group-Object Hash | Where-Object Count -gt 1 | ForEach-Object { $_.Group } }
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No duplicate large files found in Downloads.' 'OK' }
}
function Invoke-MagicPrinterWhisperer { param($LogCallback)
    Write-ToolboxTable (Get-Printer -ErrorAction SilentlyContinue | Select-Object Name,DriverName,PortName,PrinterStatus,Default) $LogCallback 220
    $sp=Get-Service Spooler -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback "Print Spooler: $($sp.Status)" $(if($sp.Status -eq 'Running'){'OK'}else{'WARN'})
    $jobs=@(Get-Printer -ErrorAction SilentlyContinue | ForEach-Object { Get-PrintJob -PrinterName $_.Name -ErrorAction SilentlyContinue })
    Write-MagicLine $LogCallback "Queued print jobs: $($jobs.Count)" 'INFO'
}
function Invoke-MagicMeetingReady { param($LogCallback)
    $cam=@(Get-PnpDevice -Class Camera -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK')
    $audio=@(Get-PnpDevice -Class AudioEndpoint -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK')
    Write-MagicLine $LogCallback "Cameras OK: $($cam.Count) | Audio endpoints OK: $($audio.Count) | Internet: $(Test-MagicPing '1.1.1.1')" 'INFO'
    if ($cam.Count -and $audio.Count) { Write-MagicLine $LogCallback 'Meeting ready: camera and audio are present.' 'OK' } else { Write-MagicLine $LogCallback 'Meeting risk: check camera/microphone permissions and devices.' 'WARN' }
}
function Export-MagicHandoverCard { param($LogCallback)
    $d=Get-MagicSnapshotData; $o=Join-Path (Get-ToolboxOutDir) "HandoverCard-$env:COMPUTERNAME.html"
    $html="<html><head><meta charset='utf-8'><title>TechFlex Handover</title></head><body style='font-family:Segoe UI'><h1>$($d.Computer)</h1><p>Model: $($d.Model)<br>OS: $($d.OS) build $($d.Build)<br>RAM: $($d.RamGB) GB<br>Free disk: $($d.FreeDiskGB) GB<br>IP: $($d.IP)<br>Startup apps: $($d.StartupApps)<br>Pending reboot: $($d.PendingReboot)<br>Created: $($d.TakenAt)</p><p>No passwords or recovery keys are included.</p></body></html>"
    Set-Content -LiteralPath $o -Value $html -Encoding UTF8; Write-MagicLine $LogCallback "Handover card saved: $o" 'OK'; Start-Process $o
}
function Export-MagicSupportBundle { param($LogCallback)
    $o=Join-Path (Get-ToolboxOutDir) "SupportBundle-$env:COMPUTERNAME.txt"
    $lines=@('TechFlex redacted support bundle','No passwords, Wi-Fi keys or BitLocker keys included.','')
    $lines += (Get-MagicSnapshotData | Format-List | Out-String)
    $lines += 'Recent System/Application errors:'
    $lines += @(Get-WinEvent -FilterHashtable @{LogName='System','Application';Level=1,2;StartTime=(Get-Date).AddDays(-2)} -MaxEvents 30 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.TimeCreated) $($_.ProviderName) $($_.Id)" })
    Set-Content -LiteralPath $o -Value $lines -Encoding UTF8; Write-MagicLine $LogCallback "Support bundle saved: $o" 'OK'; Start-Process explorer.exe "/select,`"$o`""
}
function Invoke-MagicUsbTrust { param($LogCallback)
    $drives=Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2' -ErrorAction SilentlyContinue
    if (-not $drives) { Write-MagicLine $LogCallback 'No removable USB drives connected.' 'OK'; return }
    foreach ($d in $drives) {
        $root="$($d.DeviceID)\"; $autorun=Test-Path (Join-Path $root 'autorun.inf')
        $risky=@(Get-ChildItem $root -File -Force -ErrorAction SilentlyContinue | Where-Object Extension -in '.exe','.scr','.bat','.cmd','.ps1','.vbs','.js','.lnk')
        Write-MagicLine $LogCallback "$root $($d.VolumeName) autorun.inf=$autorun risky-root-files=$($risky.Count)" $(if($autorun -or $risky.Count){'WARN'}else{'OK'})
    }
}
function Export-MagicWifiCard { param($LogCallback)
    $o=Join-Path (Get-ToolboxOutDir) "WifiCard-$env:COMPUTERNAME.txt"
    $txt=& netsh.exe wlan show interfaces 2>&1 | Out-String
    Set-Content -LiteralPath $o -Value $txt -Encoding UTF8
    Write-MagicLine $LogCallback "Wi-Fi identity card saved (no password): $o" 'OK'; Start-Process explorer.exe "/select,`"$o`""
}
function Invoke-MagicPanicReport { param($LogCallback)
    Save-MagicSnapshot $LogCallback; Invoke-MagicSlowCheck $LogCallback; Invoke-MagicChangedYesterday $LogCallback; Export-MagicSupportBundle $LogCallback
    Write-MagicLine $LogCallback 'Panic report complete: snapshot + slow check + changes + redacted bundle.' 'OK'
}


# ---------------- Magic Lab II (original native helpers, v1.18.0) ----------------
# All READ/OPENS: capped scans, no secrets, no password/key/recovery-key output.
function Invoke-MagicPathDoctor { param($LogCallback)
    foreach ($scope in 'Machine','User') {
        $raw=[Environment]::GetEnvironmentVariable('Path',$scope)
        $parts=@($raw -split ';' | Where-Object { $_ })
        Write-MagicLine $LogCallback "$scope PATH: $($parts.Count) entries, $($raw.Length) chars." 'INFO'
        $dupes=$parts | Group-Object { $_.TrimEnd('\').ToLowerInvariant() } | Where-Object Count -gt 1
        foreach ($d in $dupes) { Write-MagicLine $LogCallback "Duplicate PATH entry ($scope): $($d.Group[0])" 'WARN' }
        foreach ($p in $parts) { if ($p -notmatch '%' -and -not (Test-Path -LiteralPath $p)) { Write-MagicLine $LogCallback "Missing PATH folder ($scope): $p" 'WARN' } }
    }
    Write-MagicLine $LogCallback 'PATH Doctor done. Read-only, nothing changed.' 'OK'
}
function Invoke-MagicWakeCulprit { param($LogCallback)
    foreach ($args in @('/lastwake'),@('/waketimers'),@('/devicequery','wake_armed')) {
        Write-MagicLine $LogCallback "powercfg $($args -join ' '):" 'INFO'
        try { (& powercfg.exe @args 2>&1 | Select-Object -First 25) | ForEach-Object { Write-MagicLine $LogCallback "  $_" 'INFO' } } catch { Write-MagicLine $LogCallback "  $($_.Exception.Message)" 'WARN' }
    }
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-Power-Troubleshooter';StartTime=(Get-Date).AddDays(-14)} -MaxEvents 5 -ErrorAction SilentlyContinue)
    foreach ($e in $ev) { Write-MagicLine $LogCallback "$($e.TimeCreated) $($e.Message.Split([Environment]::NewLine)[0])" 'INFO' }
}
function Invoke-MagicSleepBlocker { param($LogCallback)
    foreach ($args in @('/requests'),@('/a')) {
        Write-MagicLine $LogCallback "powercfg $($args -join ' '):" 'INFO'
        try { (& powercfg.exe @args 2>&1 | Select-Object -First 40) | ForEach-Object { Write-MagicLine $LogCallback "  $_" 'INFO' } } catch { Write-MagicLine $LogCallback "  $($_.Exception.Message) (requests may need admin)" 'WARN' }
    }
}
function Invoke-MagicBootAutopsy { param($LogCallback)
    $os=Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    if ($os) { Write-MagicLine $LogCallback "Last boot: $($os.LastBootUpTime) (uptime $([math]::Round(((Get-Date)-$os.LastBootUpTime).TotalHours,1)) h)" 'INFO' }
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Diagnostics-Performance/Operational';Id=100,101;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 10 -ErrorAction SilentlyContinue)
    if (-not $ev) { Write-MagicLine $LogCallback 'No Diagnostics-Performance boot events found (log may be disabled).' 'WARN'; return }
    foreach ($e in $ev) { Write-MagicLine $LogCallback "$($e.TimeCreated) event $($e.Id): $($e.Message.Split([Environment]::NewLine)[0])" 'INFO' }
}
function Invoke-MagicLogonAutopsy { param($LogCallback)
    foreach ($log in 'Microsoft-Windows-Winlogon/Operational','Microsoft-Windows-GroupPolicy/Operational','Microsoft-Windows-User Profile Service/Operational') {
        $ev=@(Get-WinEvent -FilterHashtable @{LogName=$log;Level=1,2,3;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 8 -ErrorAction SilentlyContinue)
        Write-MagicLine $LogCallback "$log : $($ev.Count) warning/error events in 7 days (capped)." 'INFO'
        foreach ($e in $ev | Select-Object -First 4) { Write-MagicLine $LogCallback "  $($e.TimeCreated) [$($e.Id)] $($e.Message.Split([Environment]::NewLine)[0])" 'WARN' }
    }
    Write-MagicLine $LogCallback 'Timing is approximate; use these as leads, not proof.' 'INFO'
}
function Invoke-MagicPendingReboot { param($LogCallback)
    $cbs=Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
    $wu=Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    $rename=@((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue).PendingFileRenameOperations).Count
    Write-MagicLine $LogCallback "CBS RebootPending: $cbs | Windows Update RebootRequired: $wu | Pending file renames: $rename" 'INFO'
    if ($cbs -or $wu -or $rename -gt 0) { Write-MagicLine $LogCallback 'Verdict: a reboot really is pending.' 'WARN' } else { Write-MagicLine $LogCallback 'Verdict: no pending-reboot markers found.' 'OK' }
}
function Invoke-MagicUpdateTranslator { param($LogCallback)
    $known=@{ '0x80070005'='Access denied'; '0x80070002'='File not found'; '0x80070643'='Installation failure (often .NET/Office)'; '0x80240022'='All updates failed'; '0x80073712'='Component store corrupt'; '0x800F081F'='Source files not found'; '0x800705B4'='Timeout'; '0x8024402C'='Update server unreachable' }
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WindowsUpdateClient/Operational';Level=1,2;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 15 -ErrorAction SilentlyContinue)
    if (-not $ev) { Write-MagicLine $LogCallback 'No Windows Update failure events in 30 days.' 'OK' }
    foreach ($e in $ev) {
        $line="$($e.TimeCreated) $($e.Message.Split([Environment]::NewLine)[0])"
        foreach ($k in $known.Keys) { if ($e.Message -match [regex]::Escape($k)) { $line += "  => $($known[$k])" } }
        Write-MagicLine $LogCallback $line 'WARN'
    }
    $hot=Get-HotFix -ErrorAction SilentlyContinue | Sort-Object InstalledOn -Descending | Select-Object -First 3
    Write-ToolboxTable $hot $LogCallback
}
function Invoke-MagicDriverCapsule { param($LogCallback)
    $err=@(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object Status -eq 'Error' | Select-Object -First 20 Class,FriendlyName,InstanceId)
    if ($err) { Write-MagicLine $LogCallback 'Devices in error state:' 'WARN'; Write-ToolboxTable $err $LogCallback 220 } else { Write-MagicLine $LogCallback 'No devices in error state.' 'OK' }
    $old=Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { $_.DriverDate -and $_.DriverDate -lt (Get-Date).AddYears(-5) } | Sort-Object DriverDate | Select-Object -First 20 DeviceName,DriverVersion,DriverDate,IsSigned
    if ($old) { Write-MagicLine $LogCallback 'Oldest signed drivers (5+ years):' 'INFO'; Write-ToolboxTable $old $LogCallback 220 }
    $unsigned=@(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { -not $_.IsSigned } | Select-Object -First 15 DeviceName,DriverVersion)
    if ($unsigned) { Write-MagicLine $LogCallback 'Unsigned drivers:' 'WARN'; Write-ToolboxTable $unsigned $LogCallback 220 }
}
function Invoke-MagicAudioDoctor { param($LogCallback)
    $svc=Get-Service Audiosrv -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback "Windows Audio service: $($svc.Status) / $($svc.StartType)" 'INFO'
    $dev=Get-PnpDevice -Class AudioEndpoint,Media -ErrorAction SilentlyContinue | Select-Object -First 25 Class,FriendlyName,Status
    if ($dev) { Write-ToolboxTable $dev $LogCallback 220 } else { Write-MagicLine $LogCallback 'No audio endpoints listed.' 'WARN' }
    $mic=(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone' -Name Value -ErrorAction SilentlyContinue).Value
    Write-MagicLine $LogCallback "Microphone privacy consent (user): $mic" 'INFO'
}
function Invoke-MagicCameraMicWitness { param($LogCallback)
    Write-MagicLine $LogCallback 'Local only. App names only, nothing is sent anywhere.' 'WARN'
    foreach ($cap in 'webcam','microphone') {
        $base="HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$cap"
        $rows=@()
        Get-ChildItem $base -ErrorAction SilentlyContinue | ForEach-Object {
            $p=Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
            if ($p.LastUsedTimeStart) { $rows += [PSCustomObject]@{Capability=$cap;App=$_.PSChildName;LastUsed=[DateTime]::FromFileTime($p.LastUsedTimeStart)} }
        }
        if ($rows) { Write-ToolboxTable ($rows | Sort-Object LastUsed -Descending | Select-Object -First 15) $LogCallback 220 }
        else { Write-MagicLine $LogCallback "No $cap usage records found." 'INFO' }
    }
    $cam=Get-PnpDevice -Class Camera -ErrorAction SilentlyContinue | Select-Object FriendlyName,Status
    if ($cam) { Write-ToolboxTable $cam $LogCallback }
}
function Invoke-MagicDisplayDock { param($LogCallback)
    $gpu=Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object Name,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution,CurrentRefreshRate
    Write-ToolboxTable $gpu $LogCallback 220
    $mon=Get-PnpDevice -Class Monitor -ErrorAction SilentlyContinue | Select-Object FriendlyName,Status
    if ($mon) { Write-ToolboxTable $mon $LogCallback 220 }
    try { Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop; [System.Windows.Forms.Screen]::AllScreens | ForEach-Object { Write-MagicLine $LogCallback "Screen $($_.DeviceName): $($_.Bounds.Width)x$($_.Bounds.Height) primary=$($_.Primary)" 'INFO' } } catch {}
}
function Invoke-MagicKeyboardChaos { param($LogCallback)
    try { Get-WinUserLanguageList | ForEach-Object { Write-MagicLine $LogCallback "Language: $($_.LanguageTag) input: $($_.InputMethodTips -join ', ')" 'INFO' } } catch {}
    $toggle=(Get-ItemProperty 'HKCU:\Keyboard Layout\Toggle' -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "Layout toggle hotkey: $($toggle.'Layout Hotkey') / language hotkey: $($toggle.'Language Hotkey') (1=Alt+Shift, 2=Ctrl+Shift, 3=none)" 'INFO'
    $acc=Get-ItemProperty 'HKCU:\Control Panel\Accessibility\StickyKeys' -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback "StickyKeys flags: $($acc.Flags) (510 = off default)" 'INFO'
    $fk=Get-ItemProperty 'HKCU:\Control Panel\Accessibility\Keyboard Response' -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback "FilterKeys flags: $($fk.Flags) (126 = off default)" 'INFO'
}
function Invoke-MagicTimeDrift { param($LogCallback)
    Write-MagicLine $LogCallback "Timezone: $((Get-TimeZone).Id) | Local time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" 'INFO'
    try { (& w32tm.exe query /status 2>&1 | Select-Object -First 15) | ForEach-Object { Write-MagicLine $LogCallback "  $_" 'INFO' } } catch { Write-MagicLine $LogCallback "w32tm: $($_.Exception.Message)" 'WARN' }
    try { (& w32tm.exe query /source 2>&1) | ForEach-Object { Write-MagicLine $LogCallback "Time source: $_" 'INFO' } } catch {}
}
function Invoke-MagicProxyTrap { param($LogCallback)
    $ie=Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
    $pac=$ie.AutoConfigURL; if ($pac) { $pac=($pac -replace '://[^@/]+@','://***@') }
    $proxy=$ie.ProxyServer; if ($proxy) { $proxy=($proxy -replace '://[^@/]+@','://***@') }
    Write-MagicLine $LogCallback "WinINET proxy enabled: $($ie.ProxyEnable) | server: $proxy | PAC: $pac" 'INFO'
    try { (& netsh.exe winhttp show proxy 2>&1 | Select-Object -First 10) | ForEach-Object { Write-MagicLine $LogCallback "  $_" 'INFO' } } catch {}
    foreach ($v in 'HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','NO_PROXY') { Write-MagicLine $LogCallback "Env $v present: $([bool][Environment]::GetEnvironmentVariable($v))" 'INFO' }
}
function Invoke-MagicHostsWatchdog { param($LogCallback)
    $path=Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    if (-not (Test-Path $path)) { Write-MagicLine $LogCallback 'Hosts file not found.' 'WARN'; return }
    $entries=@(Get-Content $path -ErrorAction SilentlyContinue | Where-Object { $_ -match '^\s*\d' })
    Write-MagicLine $LogCallback "Hosts file: $path | active entries: $($entries.Count) | SHA256: $((Get-FileHash $path -Algorithm SHA256).Hash.Substring(0,16))..." 'INFO'
    $entries | Select-Object -First 30 | ForEach-Object { Write-MagicLine $LogCallback "  $($_.Trim())" 'INFO' }
    if ($entries.Count -gt 2) { Write-MagicLine $LogCallback 'More entries than a default hosts file - review the list above.' 'WARN' }
}
function Invoke-MagicMappedDriveDoctor { param($LogCallback)
    $rows=@()
    Get-CimInstance Win32_MappedLogicalDisk -ErrorAction SilentlyContinue | ForEach-Object {
        $hostName=$null; if ($_.ProviderName -match '^\\\\([^\\]+)') { $hostName=$Matches[1] }
        $reachable='unknown'
        if ($hostName) {
            try { $tcp=New-Object System.Net.Sockets.TcpClient; $iar=$tcp.BeginConnect($hostName,445,$null,$null); $reachable=$iar.AsyncWaitHandle.WaitOne(1500,$false) -and $tcp.Connected; $tcp.Close() } catch { $reachable=$false }
        }
        $rows += [PSCustomObject]@{Drive=$_.Name;Share=$_.ProviderName;SMB445=$reachable}
    }
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No mapped network drives.' 'OK' }
    Write-MagicLine $LogCallback 'Probed TCP 445 with a timeout only; no share was opened.' 'INFO'
}
function Invoke-MagicPortOwner { param($LogCallback)
    $rows=Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Select-Object -First 60 | ForEach-Object {
        $proc=Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
        $sig=''; try { if ($proc.Path) { $sig=(Get-AuthenticodeSignature $proc.Path -ErrorAction Stop).Status } } catch {}
        [PSCustomObject]@{Port=$_.LocalPort;Address=$_.LocalAddress;Process=$proc.ProcessName;PID=$_.OwningProcess;Signature=$sig}
    } | Sort-Object Port
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No listening TCP ports found.' 'INFO' }
}
function Invoke-MagicAdminCensus { param($LogCallback)
    try { $admins=Get-LocalGroupMember -SID 'S-1-5-32-544' -ErrorAction Stop | Select-Object Name,ObjectClass,PrincipalSource; Write-ToolboxTable $admins $LogCallback 220 }
    catch { Write-MagicLine $LogCallback "Local Administrators: $($_.Exception.Message)" 'WARN' }
    $users=Get-LocalUser -ErrorAction SilentlyContinue | Select-Object Name,Enabled,LastLogon,PasswordExpires
    if ($users) { Write-ToolboxTable $users $LogCallback 220 }
}
function Invoke-MagicStartupCourt { param($LogCallback)
    $rows=Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue | Select-Object Name,Location,Command
    if ($rows) { Write-MagicLine $LogCallback "Startup commands: $(@($rows).Count)" 'INFO'; Write-ToolboxTable ($rows | Select-Object -First 30) $LogCallback 220 }
    $tasks=@(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.Triggers | Where-Object { $_.CimClass.CimClassName -match 'Logon|Boot' } })
    Write-MagicLine $LogCallback "Logon/boot scheduled tasks: $($tasks.Count)" 'INFO'
    $auto=@(Get-Service -ErrorAction SilentlyContinue | Where-Object StartType -eq 'Automatic')
    Write-MagicLine $LogCallback "Automatic services: $($auto.Count) (running: $(@($auto | Where-Object Status -eq 'Running').Count))" 'INFO'
}
function Invoke-MagicOneDriveDoctor { param($LogCallback)
    $proc=Get-Process OneDrive -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback "OneDrive running: $([bool]$proc)" 'INFO'
    $root=[Environment]::GetEnvironmentVariable('OneDrive')
    Write-MagicLine $LogCallback "OneDrive folder: $root" 'INFO'
    if ($root -and (Test-Path $root)) {
        $bad=@(Get-ChildItem $root -Recurse -File -Force -ErrorAction SilentlyContinue | Select-Object -First 3000 | Where-Object { $_.Name -match '[<>:"/\\|?*]|^\.|\.$| $' -or $_.FullName.Length -gt 400 })
        if ($bad) { Write-MagicLine $LogCallback "Files with invalid names or very long paths (first scan): $($bad.Count)" 'WARN'; Write-ToolboxTable ($bad | Select-Object -First 15 Name,@{n='PathLen';e={$_.FullName.Length}}) $LogCallback 220 }
        else { Write-MagicLine $LogCallback 'No invalid filenames or over-long paths in the capped scan.' 'OK' }
    }
}
function Invoke-MagicOutlookCourt { param($LogCallback)
    $base=Join-Path $env:LOCALAPPDATA 'Microsoft\Outlook'
    if (Test-Path $base) {
        $rows=Get-ChildItem $base -File -Include *.ost,*.pst -ErrorAction SilentlyContinue | Select-Object Name,@{n='GB';e={[math]::Round($_.Length/1GB,2)}},LastWriteTime
        if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No OST/PST files in the default Outlook folder.' 'INFO' }
    } else { Write-MagicLine $LogCallback 'Outlook data folder not found (new Outlook stores mail differently).' 'INFO' }
    $addins=@()
    foreach ($k in 'HKCU:\Software\Microsoft\Office\Outlook\Addins','HKLM:\Software\Microsoft\Office\Outlook\Addins') {
        Get-ChildItem $k -ErrorAction SilentlyContinue | ForEach-Object { $p=Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue; $addins += [PSCustomObject]@{Addin=$_.PSChildName;LoadBehavior=$p.LoadBehavior} }
    }
    if ($addins) { Write-ToolboxTable $addins $LogCallback 220 } else { Write-MagicLine $LogCallback 'No classic Outlook add-ins registered.' 'INFO' }
    Write-MagicLine $LogCallback 'Mail content was not read.' 'INFO'
}
function Invoke-MagicDefaultAppDoctor { param($LogCallback)
    foreach ($ext in '.pdf','.html','http','https','mailto') {
        $p=Get-ItemProperty "HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\$ext\UserChoice" -ErrorAction SilentlyContinue
        if (-not $p) { $p=Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\$ext\UserChoice" -ErrorAction SilentlyContinue }
        Write-MagicLine $LogCallback "$ext -> $($p.ProgId)" 'INFO'
    }
    $dead=@()
    $shell=New-Object -ComObject WScript.Shell
    foreach ($folder in [Environment]::GetFolderPath('Desktop'),(Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs')) {
        Get-ChildItem $folder -Filter *.lnk -Recurse -ErrorAction SilentlyContinue | Select-Object -First 200 | ForEach-Object {
            try { $target=$shell.CreateShortcut($_.FullName).TargetPath; if ($target -and $target -notmatch '^\\\\' -and -not (Test-Path -LiteralPath $target)) { $dead += [PSCustomObject]@{Shortcut=$_.Name;MissingTarget=$target} } } catch {}
        }
    }
    if ($dead) { Write-MagicLine $LogCallback 'Dead shortcuts:' 'WARN'; Write-ToolboxTable ($dead | Select-Object -First 20) $LogCallback 220 } else { Write-MagicLine $LogCallback 'No dead shortcuts found in the capped scan.' 'OK' }
}
function Invoke-MagicContextMenuBloat { param($LogCallback)
    $rows=@()
    foreach ($k in 'Registry::HKEY_CLASSES_ROOT\*\shellex\ContextMenuHandlers','Registry::HKEY_CLASSES_ROOT\Directory\shellex\ContextMenuHandlers','Registry::HKEY_CLASSES_ROOT\Drive\shellex\ContextMenuHandlers') {
        Get-ChildItem $k -ErrorAction SilentlyContinue | ForEach-Object {
            $clsid=(Get-ItemProperty $_.PSPath -Name '(default)' -ErrorAction SilentlyContinue).'(default)'
            $dll=$null; if ($clsid) { $dll=(Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\CLSID\$clsid\InprocServer32" -Name '(default)' -ErrorAction SilentlyContinue).'(default)' }
            $exists=if ($dll) { Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables($dll)) } else { $false }
            $rows += [PSCustomObject]@{Handler=$_.PSChildName;DllExists=$exists}
        }
    }
    if ($rows) { Write-MagicLine $LogCallback "Context-menu handlers: $($rows.Count) (read-only list)" 'INFO'; Write-ToolboxTable ($rows | Select-Object -First 40) $LogCallback 220 }
    else { Write-MagicLine $LogCallback 'No third-party context-menu handlers found.' 'OK' }
}
function Invoke-MagicAppArchaeology { param($LogCallback)
    $apps=@()
    foreach ($k in 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') {
        $apps += Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object DisplayName | Select-Object DisplayName,DisplayVersion,InstallDate,Publisher
    }
    Write-MagicLine $LogCallback "Installed programs listed: $($apps.Count)" 'INFO'
    $dupes=$apps | Group-Object DisplayName | Where-Object Count -gt 1 | Select-Object Count,Name
    if ($dupes) { Write-MagicLine $LogCallback 'Duplicate program names:' 'WARN'; Write-ToolboxTable ($dupes | Select-Object -First 15) $LogCallback 220 }
    $ancient=$apps | Where-Object { $_.InstallDate -match '^\d{8}$' -and $_.InstallDate -lt (Get-Date).AddYears(-5).ToString('yyyyMMdd') } | Sort-Object InstallDate | Select-Object -First 15 DisplayName,DisplayVersion,InstallDate
    if ($ancient) { Write-MagicLine $LogCallback 'Oldest installs (5+ years):' 'INFO'; Write-ToolboxTable $ancient $LogCallback 220 }
}
function Invoke-MagicEventNoiseCourt { param($LogCallback)
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='System','Application';Level=1,2;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 2000 -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "Error/critical events in 7 days (capped at 2000): $($ev.Count)" 'INFO'
    if ($ev) { Write-ToolboxTable ($ev | Group-Object ProviderName,Id | Sort-Object Count -Descending | Select-Object -First 15 Count,Name) $LogCallback 220 }
    foreach ($log in 'System','Application','Security') {
        $info=Get-WinEvent -ListLog $log -ErrorAction SilentlyContinue
        if ($info) { Write-MagicLine $LogCallback "$log log: $([math]::Round($info.FileSize/1MB,1)) MB, records: $($info.RecordCount), mode: $($info.LogMode)" 'INFO' }
    }
}
function Invoke-MagicBatteryTruth { param($LogCallback)
    $bat=Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    if (-not $bat) { Write-MagicLine $LogCallback 'No battery found (desktop PC?).' 'INFO'; return }
    Write-ToolboxTable ($bat | Select-Object Name,EstimatedChargeRemaining,BatteryStatus,DesignCapacity,FullChargeCapacity) $LogCallback 220
    $out=Join-Path (Get-ToolboxOutDir) 'battery-report.html'
    try { & powercfg.exe /batteryreport /output $out 2>&1 | Out-Null; Write-MagicLine $LogCallback "Full battery report saved: $out" 'OK' } catch { Write-MagicLine $LogCallback "batteryreport failed: $($_.Exception.Message)" 'WARN' }
}
function Invoke-MagicTempProfileAlarm { param($LogCallback)
    $rows=Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Select-Object LocalPath,Loaded,Special,LastUseTime
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 }
    $bak=@(Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction SilentlyContinue | Where-Object PSChildName -match '\.bak$')
    if ($bak) { Write-MagicLine $LogCallback "ProfileList has $($bak.Count) .bak profile key(s) - temp-profile sign. Read-only, no registry repair done." 'WARN' }
    else { Write-MagicLine $LogCallback 'No .bak profile keys found.' 'OK' }
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='Application';Id=1511,1515;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 5 -ErrorAction SilentlyContinue)
    foreach ($e in $ev) { Write-MagicLine $LogCallback "$($e.TimeCreated) temp-profile event $($e.Id)" 'WARN' }
}
function Invoke-MagicVpnSplitBrain { param($LogCallback)
    $vpn=@(Get-VpnConnection -ErrorAction SilentlyContinue | Select-Object Name,ServerAddress,ConnectionStatus,SplitTunneling)
    if ($vpn) { Write-ToolboxTable $vpn $LogCallback 220 } else { Write-MagicLine $LogCallback 'No built-in Windows VPN connections.' 'INFO' }
    $nrpt=@(Get-DnsClientNrptPolicy -ErrorAction SilentlyContinue | Select-Object Namespace,NameServers)
    if ($nrpt) { Write-MagicLine $LogCallback 'NRPT (split-DNS) rules:' 'INFO'; Write-ToolboxTable $nrpt $LogCallback 220 }
    $routes=Get-NetRoute -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object DestinationPrefix -eq '0.0.0.0/0' | Select-Object InterfaceAlias,NextHop,RouteMetric
    if ($routes) { Write-ToolboxTable $routes $LogCallback 220 }
}
function Invoke-MagicDnsSplitView { param($LogCallback)
    $rows=Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object ServerAddresses | Select-Object InterfaceAlias,@{n='DNS';e={$_.ServerAddresses -join ', '}}
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 }
    $cache=@(Get-DnsClientCache -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "DNS cache entries: $($cache.Count)" 'INFO'
    $doh=(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters' -Name EnableAutoDoh -ErrorAction SilentlyContinue).EnableAutoDoh
    Write-MagicLine $LogCallback "DNS-over-HTTPS auto mode value: $doh" 'INFO'
}
function Invoke-MagicWifiDiary { param($LogCallback)
    Write-MagicLine $LogCallback 'Wi-Fi key is never shown.' 'INFO'
    try { (& netsh.exe wlan show interfaces 2>&1 | Select-String 'SSID|Signal|Channel|Radio type|State' | Select-Object -First 12) | ForEach-Object { Write-MagicLine $LogCallback "  $($_.Line.Trim())" 'INFO' } } catch {}
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WLAN-AutoConfig/Operational';Id=8001,8002,8003,11004,11005;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 15 -ErrorAction SilentlyContinue)
    foreach ($e in $ev) { Write-MagicLine $LogCallback "$($e.TimeCreated) [$($e.Id)] $($e.Message.Split([Environment]::NewLine)[0])" 'INFO' }
    if (-not $ev) { Write-MagicLine $LogCallback 'No Wi-Fi connect/disconnect events in 7 days.' 'OK' }
}
function Invoke-MagicEthernetTruth { param($LogCallback)
    $rows=Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' | ForEach-Object {
        $stats=Get-NetAdapterStatistics -Name $_.Name -ErrorAction SilentlyContinue
        [PSCustomObject]@{Adapter=$_.Name;LinkSpeed=$_.LinkSpeed;ReceivedErrors=$stats.ReceivedPacketErrors;OutboundErrors=$stats.OutboundPacketErrors;Discards=$stats.ReceivedDiscardedPackets}
    }
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No active network adapters.' 'WARN' }
    Write-MagicLine $LogCallback 'A 100 Mbps link on a gigabit network usually means cable/port negotiation.' 'INFO'
}
function Invoke-MagicBluetoothDoctor { param($LogCallback)
    $svc=Get-Service bthserv -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback "Bluetooth service: $($svc.Status) / $($svc.StartType)" 'INFO'
    $dev=Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue | Select-Object -First 25 FriendlyName,Status,Present
    if ($dev) { Write-ToolboxTable $dev $LogCallback 220 } else { Write-MagicLine $LogCallback 'No Bluetooth devices listed.' 'WARN' }
}
function Invoke-MagicDefenderExclusionAudit { param($LogCallback)
    try {
        $pref=Get-MpPreference -ErrorAction Stop
        Write-MagicLine $LogCallback "Exclusion paths: $(@($pref.ExclusionPath).Count) | processes: $(@($pref.ExclusionProcess).Count) | extensions: $(@($pref.ExclusionExtension).Count)" 'INFO'
        @($pref.ExclusionPath) | Select-Object -First 15 | ForEach-Object { Write-MagicLine $LogCallback "  path exclusion: $_" 'WARN' }
        @($pref.ExclusionProcess) | Select-Object -First 15 | ForEach-Object { Write-MagicLine $LogCallback "  process exclusion: $_" 'WARN' }
        $status=Get-MpComputerStatus -ErrorAction SilentlyContinue
        if ($status) { Write-MagicLine $LogCallback "Real-time protection: $($status.RealTimeProtectionEnabled) | Tamper protection: $($status.IsTamperProtected) | Signature age (days): $($status.AntivirusSignatureAge)" 'INFO' }
    } catch { Write-MagicLine $LogCallback "Defender audit needs admin or Defender is not the active AV: $($_.Exception.Message)" 'WARN' }
}
function Invoke-MagicFirewallConflictMap { param($LogCallback)
    $profiles=Get-NetFirewallProfile -ErrorAction SilentlyContinue | Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction
    if ($profiles) { Write-ToolboxTable $profiles $LogCallback 220 }
    $rules=@(Get-NetFirewallRule -Enabled True -Direction Inbound -Action Allow -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "Enabled inbound allow rules: $($rules.Count)" 'INFO'
    $any=@($rules | Where-Object { $_.Profile -match 'Any' })
    Write-MagicLine $LogCallback "Inbound allow rules applying to all profiles: $($any.Count)" 'INFO'
}
function Invoke-MagicRemoteExposureMap { param($LogCallback)
    $shares=Get-SmbShare -ErrorAction SilentlyContinue | Select-Object Name,Path,Description
    if ($shares) { Write-ToolboxTable $shares $LogCallback 220 }
    $smb=Get-SmbServerConfiguration -ErrorAction SilentlyContinue
    if ($smb) { Write-MagicLine $LogCallback "SMB1 enabled: $($smb.EnableSMB1Protocol) | SMB2 enabled: $($smb.EnableSMB2Protocol)" 'INFO' }
    $rdp=(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -ErrorAction SilentlyContinue).fDenyTSConnections
    Write-MagicLine $LogCallback "Remote Desktop allowed: $($rdp -eq 0)" 'INFO'
    $listen=Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object LocalPort -in 445,3389,5985,5986 | Select-Object LocalAddress,LocalPort,OwningProcess
    if ($listen) { Write-ToolboxTable $listen $LogCallback 220 }
}
function Invoke-MagicRootCaIntruder { param($LogCallback)
    $rows=Get-ChildItem 'Cert:\LocalMachine\Root' -ErrorAction SilentlyContinue | Where-Object { $_.Subject -notmatch 'Microsoft|DigiCert|GlobalSign|Sectigo|Entrust|GoDaddy|Starfield|Baltimore|USERTrust|Amazon|Google|Apple|ISRG|Let' } | Select-Object -First 30 Subject,NotAfter,@{n='ThumbprintPrefix';e={$_.Thumbprint.Substring(0,8)}}
    if ($rows) { Write-MagicLine $LogCallback 'Root CAs to review (heuristic list, not proof of anything bad):' 'WARN'; Write-ToolboxTable $rows $LogCallback 220 }
    else { Write-MagicLine $LogCallback 'No unusual root CAs by the heuristic list.' 'OK' }
    $expired=@(Get-ChildItem 'Cert:\LocalMachine\Root' -ErrorAction SilentlyContinue | Where-Object NotAfter -lt (Get-Date))
    Write-MagicLine $LogCallback "Expired root certificates: $($expired.Count)" 'INFO'
}
function Invoke-MagicServiceRisk { param($LogCallback)
    $rows=Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Where-Object { $_.StartName -and $_.StartName -notmatch 'LocalSystem|LocalService|NetworkService|NT SERVICE' } | Select-Object -First 25 Name,StartName,State
    if ($rows) { Write-MagicLine $LogCallback 'Services running as a named account:' 'INFO'; Write-ToolboxTable $rows $LogCallback 220 }
    $unquoted=Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Where-Object { $_.PathName -and $_.PathName -notmatch '^\s*"' -and $_.PathName -match '^[A-Za-z]:\\[^ ]* [^ ]*\\' } | Select-Object -First 15 Name,PathName
    if ($unquoted) { Write-MagicLine $LogCallback 'Unquoted service paths with spaces (review):' 'WARN'; Write-ToolboxTable $unquoted $LogCallback 220 }
    else { Write-MagicLine $LogCallback 'No unquoted service paths with spaces found.' 'OK' }
}
function Invoke-MagicOrphanTaskHunter { param($LogCallback)
    $rows=@()
    Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object TaskPath -notmatch '^\\Microsoft\\' | Select-Object -First 200 | ForEach-Object {
        foreach ($action in $_.Actions) {
            $exe=[Environment]::ExpandEnvironmentVariables("$($action.Execute)".Trim('"'))
            if ($exe -and $exe -match '^[A-Za-z]:\\' -and -not (Test-Path -LiteralPath $exe)) {
                $rows += [PSCustomObject]@{Task=$_.TaskName;MissingTarget=$exe}
            }
        }
    }
    if ($rows) { Write-ToolboxTable ($rows | Select-Object -First 25) $LogCallback 220 } else { Write-MagicLine $LogCallback 'No orphan scheduled tasks found (non-Microsoft tasks scanned).' 'OK' }
}
function Invoke-MagicDiskProphet { param($LogCallback)
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='disk','Ntfs','storahci','stornvme';Level=1,2,3;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 100 -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "Disk/NTFS/storage events in 30 days: $($ev.Count)" 'INFO'
    if ($ev) { Write-ToolboxTable ($ev | Group-Object ProviderName,Id | Sort-Object Count -Descending | Select-Object -First 10 Count,Name) $LogCallback 220 }
    $disks=Get-PhysicalDisk -ErrorAction SilentlyContinue | Select-Object FriendlyName,MediaType,HealthStatus,OperationalStatus,@{n='SizeGB';e={[math]::Round($_.Size/1GB)}}
    if ($disks) { Write-ToolboxTable $disks $LogCallback 220 }
}
function Invoke-MagicRamSlotMap { param($LogCallback)
    $rows=Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue | Select-Object DeviceLocator,@{n='GB';e={[math]::Round($_.Capacity/1GB,1)}},Speed,ConfiguredClockSpeed,Manufacturer
    if ($rows) { Write-ToolboxTable $rows $LogCallback 220 } else { Write-MagicLine $LogCallback 'No RAM slot data exposed.' 'WARN' }
    $arr=Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($arr) { Write-MagicLine $LogCallback "Memory slots on board: $($arr.MemoryDevices) | installed sticks: $(@($rows).Count)" 'INFO' }
}
function Invoke-MagicThermalWitness { param($LogCallback)
    $ev=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-Kernel-Processor-Power';Id=37;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 10 -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "Firmware CPU throttling events (id 37) in 30 days: $($ev.Count)" 'INFO'
    foreach ($e in $ev | Select-Object -First 5) { Write-MagicLine $LogCallback "  $($e.TimeCreated) $($e.Message.Split([Environment]::NewLine)[0])" 'WARN' }
    try { $perf=(Get-Counter '\Processor Information(_Total)\% Processor Performance' -ErrorAction Stop).CounterSamples[0].CookedValue; Write-MagicLine $LogCallback "Current processor performance: $([math]::Round($perf))%" 'INFO' } catch {}
    Write-MagicLine $LogCallback 'Temperature sensors are not exposed reliably by Windows, so no temperature is invented here.' 'INFO'
}
function Invoke-MagicSearchIndexerHog { param($LogCallback)
    $svc=Get-Service WSearch -ErrorAction SilentlyContinue
    Write-MagicLine $LogCallback "Windows Search service: $($svc.Status) / $($svc.StartType)" 'INFO'
    $proc=Get-Process SearchIndexer -ErrorAction SilentlyContinue
    if ($proc) { Write-MagicLine $LogCallback "SearchIndexer RAM: $([math]::Round($proc.WorkingSet64/1MB)) MB | CPU seconds: $([math]::Round($proc.CPU))" 'INFO' }
    $catalog=Join-Path $env:ProgramData 'Microsoft\Search\Data\Applications\Windows'
    if (Test-Path $catalog) { Write-MagicLine $LogCallback "Search catalog folder size: $(Get-MagicFolderSizeGB $catalog) GB" 'INFO' }
}
function Invoke-MagicBrowserBloat { param($LogCallback)
    Write-MagicLine $LogCallback 'Sizes and extension counts only. History and cookies are never read.' 'WARN'
    $browsers=@(
        @{Name='Edge';Path=Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data'},
        @{Name='Chrome';Path=Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'},
        @{Name='Firefox';Path=Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles'}
    )
    foreach ($b in $browsers) {
        if (Test-Path $b.Path) {
            $ext=@(Get-ChildItem $b.Path -Directory -Recurse -Depth 3 -Filter 'Extensions' -ErrorAction SilentlyContinue | ForEach-Object { Get-ChildItem $_.FullName -Directory -ErrorAction SilentlyContinue })
            Write-MagicLine $LogCallback "$($b.Name): profile $(Get-MagicFolderSizeGB $b.Path) GB | extension folders: $($ext.Count)" 'INFO'
        }
    }
}
function Invoke-MagicTeamsTangle { param($LogCallback)
    $apps=Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object Name -match 'Teams' | Select-Object Name,Version
    if ($apps) { Write-ToolboxTable $apps $LogCallback 220 } else { Write-MagicLine $LogCallback 'No Teams AppX package found.' 'INFO' }
    $classic=Test-Path (Join-Path $env:LOCALAPPDATA 'Microsoft\Teams\current\Teams.exe')
    Write-MagicLine $LogCallback "Classic Teams installed: $classic" 'INFO'
    foreach ($p in (Join-Path $env:LOCALAPPDATA 'Packages\MSTeams_8wekyb3d8bbwe'),(Join-Path $env:APPDATA 'Microsoft\Teams')) {
        if (Test-Path $p) { Write-MagicLine $LogCallback "Teams data $p : $(Get-MagicFolderSizeGB $p) GB" 'INFO' }
    }
    Write-MagicLine $LogCallback 'Read-only. Cache is not renamed or deleted.' 'INFO'
}
function Invoke-MagicEncryptionPosture { param($LogCallback)
    Write-MagicLine $LogCallback 'Status only. Recovery keys are never read or shown.' 'WARN'
    try { $vol=Get-BitLockerVolume -ErrorAction Stop | Select-Object MountPoint,VolumeStatus,ProtectionStatus,EncryptionPercentage; Write-ToolboxTable $vol $LogCallback 220 }
    catch { Write-MagicLine $LogCallback "BitLocker status unavailable (edition/admin): $($_.Exception.Message)" 'WARN' }
    try { $tpm=Get-Tpm -ErrorAction Stop; Write-MagicLine $LogCallback "TPM present: $($tpm.TpmPresent) | ready: $($tpm.TpmReady) | enabled: $($tpm.TpmEnabled)" 'INFO' } catch {}
    try { Write-MagicLine $LogCallback "Secure Boot: $(Confirm-SecureBootUEFI -ErrorAction Stop)" 'INFO' } catch { Write-MagicLine $LogCallback 'Secure Boot state unavailable (legacy BIOS or no admin).' 'INFO' }
}
function Invoke-MagicRestoreGuardian { param($LogCallback)
    $points=@(Get-ComputerRestorePoint -ErrorAction SilentlyContinue)
    Write-MagicLine $LogCallback "Restore points: $($points.Count)" 'INFO'
    if ($points) { Write-ToolboxTable ($points | Select-Object -Last 8 SequenceNumber,Description,CreationTime) $LogCallback 220 }
    try { (& vssadmin.exe list shadowstorage 2>&1 | Select-Object -First 20) | ForEach-Object { Write-MagicLine $LogCallback "  $_" 'INFO' } } catch {}
}

function Get-TechFlexToolboxCategories {
    return @(
        [PSCustomObject]@{ Id = 'fix';    En = 'Quick Fixes';        He = 'תיקונים מהירים' },
        [PSCustomObject]@{ Id = 'tweak';  En = 'Windows Tweaks';     He = 'שיפורי Windows' },
        [PSCustomObject]@{ Id = 'net';    En = 'Network Pro';        He = 'רשת מתקדם' },
        [PSCustomObject]@{ Id = 'backup'; En = 'Backup & Export';    He = 'גיבוי וייצוא' },
        [PSCustomObject]@{ Id = 'diag';   En = 'System Info';        He = 'מידע מערכת' },
        [PSCustomObject]@{ Id = 'hw';     En = 'Hardware Tests';     He = 'בדיקות חומרה' },
        [PSCustomObject]@{ Id = 'feat';   En = 'Windows Features';   He = 'תכונות Windows' },
        [PSCustomObject]@{ Id = 'cpl';    En = 'Classic Panels';     He = 'לוחות בקרה' },
        [PSCustomObject]@{ Id = 'opens';  En = 'External Tools (OPENS)'; He = 'כלים חיצוניים' },
        [PSCustomObject]@{ Id = 'magic';  En = 'Magic Lab';        He = 'מעבדת קסמים' }
    )
}

function New-ToolboxItem {
    param([string]$Cat, [string]$En, [string]$He, [string]$DescEn, [string]$DescHe, [scriptblock]$Script,
          [ValidateSet('Task', 'Ui')][string]$Kind = 'Task', [switch]$Confirm, [switch]$PickFolder)
    return [PSCustomObject]@{ Cat = $Cat; En = $En; He = $He; DescEn = $DescEn; DescHe = $DescHe; Script = $Script; Kind = $Kind; Confirm = [bool]$Confirm; PickFolder = [bool]$PickFolder }
}

function Get-TechFlexToolboxCatalog {
    $i = @()
    $i += New-ToolboxItem fix 'First Setup Wizard' 'אשף התקנה ראשונית' 'Prepare a new/customer PC with interactive selection: debloat, tweaks, winstall apps, Office detection & all languages, drivers, and cleanup on close' 'הכנת מחשב חדש/לקוח עם מסך בחירה מלא: דיבלוט, הגדרות, בחירת תוכנות winstall, זיהוי והתקנת אופיס עם כל השפות, דרייברים וניקוי שאריות בסגירה' {
        $choice = Show-FirstSetupWizard `
            -Hebrew:($state.Lang -eq 'he') `
            -OwnerWindow $window `
            -Palette $state.Palette `
            -OfflineAppsDir $script:OfflineAppsDir `
            -AppRoot $script:AppRoot `
            -ReturnChoiceOnly
        if (-not $choice) {
            try { Invoke-FirstSetupCleanup -LogCallback $null | Out-Null } catch { }
            return
        }
        if ($choice.CleanupOnlineInstallRoot) {
            $state.CleanupInstallOnExit = $true
        }
        $capturedChoice = $choice
        $offlineDir = $script:OfflineAppsDir
        $rootDir = $script:AppRoot
        & $startAsyncTask 'First Setup Wizard' {
            Invoke-FirstSetupWizard `
                -Profile $capturedChoice.Profile `
                -Steps $capturedChoice.Steps `
                -AppIds $capturedChoice.AppIds `
                -DebloatOptions $capturedChoice.DebloatOptions `
                -SettingsOptions $capturedChoice.SettingsOptions `
                -OfficeConfig $capturedChoice.OfficeConfig `
                -OfflineAppsDir $offlineDir `
                -AppRoot $rootDir `
                -CleanupTempFiles $capturedChoice.CleanupTempFiles `
                -LogCallback $logCb
        } -SuccessMessage 'First setup completed. Please restart the PC if drivers/updates were installed.'
    } -Kind Ui
    # ---------------- Quick fixes ----------------
    $i += New-ToolboxItem fix 'Restart Explorer' 'הפעלה מחדש של סייר' 'Fixes a frozen taskbar / Start / desktop' 'פותר שורת משימות, תפריט התחל או שולחן עבודה תקועים' { Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Rebuild Icon Cache' 'בניית מטמון אייקונים' 'Fixes blank or wrong icons and thumbnails' 'מתקן אייקונים ותמונות ממוזערות ריקים או שגויים' { Invoke-RebuildIconCache -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Reset Print Spooler' 'איפוס תור ההדפסה' 'Clears stuck print jobs and restarts the spooler' 'מנקה עבודות הדפסה תקועות ומפעיל מחדש את השירות' { Invoke-ResetPrintSpooler -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Fix Time Sync' 'תיקון סנכרון שעון' 'Re-registers w32time and syncs with time.windows.com' 'רושם מחדש את שירות הזמן ומסנכרן שעון' { Invoke-TimeSyncRepair -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Repair Microsoft Store' 'תיקון Microsoft Store' 'Resets the Store cache and re-registers it' 'מאפס את מטמון החנות ורושם אותה מחדש' { Invoke-RepairMicrosoftStore -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem fix 'Repair WinGet' 'תיקון WinGet' 'Repairs App Installer / winget sources' 'מתקן את winget ואת מקורות ההתקנה' { Repair-WinGetEnvironment -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem fix 'Rebuild Search Index' 'בניית אינדקס חיפוש' 'Fixes Windows Search not finding files' 'כשהחיפוש של Windows לא מוצא קבצים' { Invoke-RebuildSearchIndex -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Deep Cache Cleanup' 'ניקוי מטמון עמוק' 'Temp, Windows Update, Delivery Optimization, crash dumps' 'קבצים זמניים, עדכונים, דוחות קריסה ועוד' { Invoke-DeepCacheCleanup -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Repair WMI' 'תיקון WMI' 'Verifies and salvages the WMI repository' 'בודק ומתקן את מאגר WMI' { Invoke-RepairWmiRepository -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Re-register Start & Settings' 'רישום מחדש של התחל והגדרות' 'Fixes Start menu / Settings app not opening' 'כשתפריט התחל או ההגדרות לא נפתחים' { Invoke-ReregisterShellApps -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Office Quick Repair' 'תיקון מהיר ל-Office' 'Runs Click-to-Run quick repair' 'מריץ תיקון מהיר של Office' { Invoke-OfficeRepair -RepairType QuickRepair -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem fix 'Reset Firewall to Default' 'איפוס חומת האש' 'Removes all custom firewall rules' 'מוחק את כל חוקי חומת האש המותאמים' { & netsh.exe advfirewall reset 2>&1 | ForEach-Object { if ("$_".Trim()) { & $logCb "$_" 'INFO' } } } -Confirm
    $i += New-ToolboxItem fix 'Undo Debloat' 'ביטול הסרת הבלוט' 'Restores default settings changed by Debloat' 'מחזיר הגדרות שהוסרו בניקוי המערכת' { Restore-WindowsDebloatDefaults -LogCallback $logCb } -Confirm

    # ---------------- Tweaks ----------------
    $i += New-ToolboxItem tweak 'Classic Right-Click Menu' 'תפריט קליק ימני קלאסי' 'Windows 11: full context menu without "Show more"' 'ב-Windows 11: תפריט מלא בלי "הצג אפשרויות נוספות"' { Set-TechFlexRegValue 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' '(default)' '' String; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Modern Right-Click Menu' 'תפריט קליק ימני חדש' 'Restore the default Windows 11 menu' 'החזרת התפריט המקורי של Windows 11' { Remove-Item 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}' -Recurse -Force -ErrorAction SilentlyContinue; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Show Extensions & Hidden' 'הצג סיומות וקבצים מוסתרים' 'Show file extensions and hidden files' 'מציג סיומות קבצים וקבצים מוסתרים' { $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Set-TechFlexRegValue $k 'HideFileExt' 0; Set-TechFlexRegValue $k 'Hidden' 1; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Disable Bing in Start' 'ביטול Bing בתפריט התחל' 'Start search shows only local results' 'החיפוש בתפריט התחל מציג רק תוצאות מהמחשב' { Set-TechFlexRegValue 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1; Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'End Task in Taskbar' 'סיום משימה משורת המשימות' 'Adds "End task" to taskbar right-click' 'מוסיף "סיים משימה" בקליק ימני על אפליקציה' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask' 1; & $logCb 'End Task enabled.' 'OK' }
    $i += New-ToolboxItem tweak 'Taskbar to the Left' 'שורת משימות לשמאל' 'Windows 11: align taskbar icons to the left' 'ב-Windows 11: יישור האייקונים לשמאל' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAl' 0; & $logCb 'Taskbar aligned left.' 'OK' }
    $i += New-ToolboxItem tweak 'Dark Mode' 'מצב כהה' 'Apps and system in dark theme' 'אפליקציות ומערכת בעיצוב כהה' { $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Set-TechFlexRegValue $k 'AppsUseLightTheme' 0; Set-TechFlexRegValue $k 'SystemUsesLightTheme' 0; & $logCb 'Dark mode on.' 'OK' }
    $i += New-ToolboxItem tweak 'Light Mode' 'מצב בהיר' 'Apps and system in light theme' 'אפליקציות ומערכת בעיצוב בהיר' { $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Set-TechFlexRegValue $k 'AppsUseLightTheme' 1; Set-TechFlexRegValue $k 'SystemUsesLightTheme' 1; & $logCb 'Light mode on.' 'OK' }
    $i += New-ToolboxItem tweak 'Disable Copilot' 'ביטול Copilot' 'Turns off Windows Copilot by policy' 'מכבה את Copilot במדיניות' { Set-TechFlexRegValue 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1; Set-TechFlexRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1; Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0; & $logCb 'Copilot disabled.' 'OK' }
    $i += New-ToolboxItem tweak 'Disable Recall' 'ביטול Recall' 'Stops Windows AI snapshots (Recall)' 'עוצר את צילומי המסך של Recall' { Set-TechFlexRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1; Set-TechFlexRegValue 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1; & $logCb 'Recall disabled.' 'OK' }
    $i += New-ToolboxItem tweak 'Enable Long Paths' 'נתיבים ארוכים' 'Allows paths longer than 260 characters' 'מאפשר נתיבים מעל 260 תווים' { Set-TechFlexRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'LongPathsEnabled' 1; & $logCb 'Long paths enabled.' 'OK' }
    $i += New-ToolboxItem tweak 'Disable Fast Startup' 'ביטול הפעלה מהירה' 'Fixes dual-boot, driver and update issues' 'פותר בעיות דרייברים, עדכונים ואתחול כפול' { Set-TechFlexRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0; & $logCb 'Fast Startup disabled.' 'OK' }
    $i += New-ToolboxItem tweak 'Disable Hibernation' 'ביטול שינה עמוקה' 'Deletes hiberfil.sys and frees disk space' 'מוחק את hiberfil.sys ומפנה מקום' { Set-HibernationEnabled -Enable $false -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Enable Hibernation' 'הפעלת שינה עמוקה' 'Turns hibernation back on' 'מחזיר את מצב השינה העמוקה' { Set-HibernationEnabled -Enable $true -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Ultimate Performance Plan' 'תוכנית ביצועים מקסימלית' 'Unlocks and activates Ultimate Performance' 'פותח ומפעיל ביצועים מקסימליים' { Set-TechFlexPowerPlan -Plan UltimatePerformance -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'High Performance Plan' 'תוכנית ביצועים גבוהים' 'Activates the High Performance power plan' 'מפעיל ביצועים גבוהים' { Set-TechFlexPowerPlan -Plan HighPerformance -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Balanced Plan' 'תוכנית מאוזנת' 'Back to the default Balanced plan' 'חזרה לתוכנית ברירת המחדל' { Set-TechFlexPowerPlan -Plan Balanced -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Disable Mouse Acceleration' 'ביטול האצת עכבר' 'Precise 1:1 mouse movement' 'תנועת עכבר מדויקת' { $k = 'HKCU:\Control Panel\Mouse'; Set-TechFlexRegValue $k 'MouseSpeed' '0' String; Set-TechFlexRegValue $k 'MouseThreshold1' '0' String; Set-TechFlexRegValue $k 'MouseThreshold2' '0' String; & $logCb 'Mouse acceleration off (sign out to apply).' 'OK' }
    $i += New-ToolboxItem tweak 'Disable Sticky Keys Popup' 'ביטול חלון מקשים דביקים' 'No more popup after pressing Shift 5 times' 'בלי החלון אחרי 5 לחיצות Shift' { Set-TechFlexRegValue 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '506' String; & $logCb 'Sticky Keys shortcut disabled.' 'OK' }
    $i += New-ToolboxItem tweak 'NumLock On at Boot' 'NumLock דלוק בהפעלה' 'Number pad works on the login screen' 'המקלדת המספרית עובדת במסך הכניסה' { Set-TechFlexRegValue 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard' 'InitialKeyboardIndicators' '2' String; Set-TechFlexRegValue 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' '2' String; & $logCb 'NumLock will be on at boot.' 'OK' }
    $i += New-ToolboxItem tweak 'Verbose Boot Messages' 'הודעות מפורטות באתחול' 'Shows what Windows is doing at startup/shutdown' 'מציג מה Windows עושה בעלייה ובכיבוי' { Set-TechFlexRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'VerboseStatus' 1; & $logCb 'Verbose status enabled.' 'OK' }

    # ---------------- Network ----------------
    $i += New-ToolboxItem net 'DNS Speed Benchmark' 'בדיקת מהירות DNS' 'Compares Cloudflare, Google, Quad9 and more' 'משווה בין שרתי DNS ומראה מי הכי מהיר' { Write-ToolboxTable (Invoke-DnsLatencyBenchmark -LogCallback $logCb) $logCb }
    $i += New-ToolboxItem net 'DNS: Cloudflare 1.1.1.1' 'DNS: קלאודפלייר' 'Set the active adapter to 1.1.1.1 / 1.0.0.1' 'הגדרת 1.1.1.1 בכרטיס הרשת הפעיל' { Set-PrimaryDnsPreset -Preset Cloudflare -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem net 'DNS: Google 8.8.8.8' 'DNS: גוגל' 'Set the active adapter to 8.8.8.8 / 8.8.4.4' 'הגדרת 8.8.8.8 בכרטיס הרשת הפעיל' { Set-PrimaryDnsPreset -Preset Google -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem net 'DNS: Automatic (DHCP)' 'DNS: אוטומטי' 'Back to the router/ISP DNS' 'חזרה ל-DNS של הראוטר' { Set-PrimaryDnsPreset -Preset DHCP -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem net 'Wi-Fi Signal & Packet Loss' 'עוצמת Wi-Fi ואיבוד חבילות' 'Signal strength and 20-ping loss test' 'עוצמת קליטה ובדיקת איבוד חבילות' { Invoke-WifiSignalAndLossCheck -LogCallback $logCb }
    $i += New-ToolboxItem net 'Saved Wi-Fi Passwords' 'סיסמאות Wi-Fi שמורות' 'Shows the password of every saved network' 'מציג את הסיסמה של כל רשת שמורה' { Write-ToolboxTable (Get-SavedWifiPasswords) $logCb }
    $i += New-ToolboxItem net 'Public IP & ISP' 'IP חיצוני וספק' 'Your external IP, ISP and location' 'כתובת ה-IP החיצונית, הספק והמיקום' { Write-ToolboxTable (Get-PublicIpInfo) $logCb }
    $i += New-ToolboxItem net 'Internet Speed Test' 'בדיקת מהירות גלישה' '50 MB download test via Cloudflare' 'בדיקת הורדה של 50MB' { Invoke-DownloadSpeedTest -LogCallback $logCb }
    $i += New-ToolboxItem net 'Open Ports & Processes' 'פורטים פתוחים ותהליכים' 'Listening TCP ports and which app owns them' 'אילו תוכנות מאזינות לאילו פורטים' { Write-ToolboxTable (Get-ListeningTcpPortsWithProcess) $logCb }
    $i += New-ToolboxItem net 'Trace Route' 'מעקב נתיב' 'tracert to 8.8.8.8 (15 hops)' 'מעקב אחרי הנתיב לאינטרנט' { Invoke-SystemCommandStreamed -FilePath 'tracert.exe' -Arguments '-d -h 15 -w 800 8.8.8.8' -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem net 'Show hosts Entries' 'רשומות בקובץ hosts' 'Lists custom entries (malware / blocks)' 'מציג רשומות מותאמות (חסימות, וירוסים)' { Write-ToolboxTable (Get-CustomHostsEntries -LogCallback $logCb) $logCb }
    $i += New-ToolboxItem net 'Reset hosts File' 'איפוס קובץ hosts' 'Restores the default hosts file (backup kept)' 'מחזיר את הקובץ למקור (נשמר גיבוי)' { Reset-HostsFile -LogCallback $logCb } -Confirm

    # ---------------- Backup ----------------
    $i += New-ToolboxItem backup 'Pre-Format Rescue Bundle' 'חבילת חילוץ לפני פרמוט' 'Wi-Fi, apps, drivers list, BitLocker keys, printers - in one folder' 'Wi-Fi, תוכנות, מפתחות BitLocker, מדפסות - בתיקייה אחת' { $d = Invoke-PreFormatRescueBundle -TargetRoot $TaskParams.Folder -LogCallback $logCb; if ($d) { Start-Process explorer.exe $d } } -PickFolder
    $i += New-ToolboxItem backup 'BitLocker Recovery Keys' 'מפתחות שחזור BitLocker' 'Saves recovery keys of all drives' 'שומר את מפתחות השחזור של כל הכוננים' { $o = Join-Path (Get-ToolboxOutDir) "BitLockerKeys-$env:COMPUTERNAME.txt"; if (Export-BitLockerRecoveryKeys -OutTxtPath $o -LogCallback $logCb) { Start-Process explorer.exe "/select,`"$o`"" } }
    $i += New-ToolboxItem backup 'Apps Bundle (winget JSON)' 'רשימת תוכנות לשחזור' 'Reinstall all apps later with one click' 'להתקנה מחדש של כל התוכנות בלחיצה' { $o = Join-Path (Get-ToolboxOutDir) "WingetBundle-$env:COMPUTERNAME.json"; if (Export-WingetBundleJson -OutJsonPath $o -LogCallback $logCb) { Start-Process explorer.exe "/select,`"$o`"" } }
    $i += New-ToolboxItem backup 'Mapped Drives & Printers' 'כונני רשת ומדפסות' 'Saves network drives and printers list' 'שומר רשימת כונני רשת ומדפסות' { $o = Join-Path (Get-ToolboxOutDir) "DrivesPrinters-$env:COMPUTERNAME.txt"; if (Export-MappedDrivesAndPrinters -OutTxtPath $o -LogCallback $logCb) { Start-Process explorer.exe "/select,`"$o`"" } }
    $i += New-ToolboxItem backup 'Full HTML Health Report' 'דוח בריאות מלא (HTML)' 'Runs diagnostics and saves a shareable report' 'סריקה מלאה ודוח לשליחה ללקוח' { $rep = Invoke-DeepSystemDiagnostics -LogCallback $logCb; $o = Join-Path (Get-ToolboxOutDir) "HealthReport-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd-HHmm).html"; Export-DiagnosticsHtmlReport -Report $rep -OutHtmlPath $o | Out-Null; & $logCb "Report saved: $o" 'OK'; Start-Process $o }

    # ---------------- System info ----------------
    $i += New-ToolboxItem diag 'Windows Key & Activation' 'מפתח Windows והפעלה' 'Activation status and the BIOS OEM key' 'סטטוס הפעלה ומפתח המחשב מה-BIOS' { Write-ToolboxTable (Get-WindowsKeyAndActivation) $logCb 200 }
    $i += New-ToolboxItem diag 'Disk SMART Health' 'בריאות דיסקים (SMART)' 'Health, temperature, wear and errors' 'מצב, טמפרטורה, שחיקה ושגיאות' { Write-ToolboxTable (Get-DiskSmartHealth) $logCb }
    $i += New-ToolboxItem diag 'RAM Modules' 'כרטיסי זיכרון' 'Slots, size, speed and part numbers' 'חריצים, נפח, מהירות ודגם' { Write-ToolboxTable (Get-RamModules) $logCb }
    $i += New-ToolboxItem diag 'Uptime & Install Date' 'זמן פעולה ותאריך התקנה' 'Last boot and Windows install date' 'אתחול אחרון ותאריך התקנת Windows' { Write-ToolboxTable (Get-UptimeInfo) $logCb }
    $i += New-ToolboxItem diag 'Top Event Log Errors' 'שגיאות נפוצות ביומן' 'The 15 most frequent errors this week' '15 השגיאות הנפוצות השבוע' { Write-ToolboxTable (Get-TopRecentEventErrors) $logCb 220 }
    $i += New-ToolboxItem diag 'Domain / Entra Join' 'חיבור לדומיין / Entra' 'Domain, Azure AD and Intune status' 'סטטוס דומיין, Azure AD ו-Intune' { Write-ToolboxTable (Get-DomainEntraJoinStatus) $logCb 220 }
    $i += New-ToolboxItem diag 'RDP Security Audit' 'בדיקת אבטחת RDP' 'NLA, port, firewall and exposure checks' 'בדיקת NLA, פורט וחומת אש' { Write-ToolboxTable (Get-RdpHealthAudit -LogCallback $logCb) $logCb }

    # ---------------- Hardware tests ----------------
    $i += New-ToolboxItem hw 'Dead Pixel Test' 'בדיקת פיקסלים מתים' 'Full-screen colors; click to change, Esc to exit' 'מסך מלא בצבעים; קליק להחלפה, Esc ליציאה' { Show-DeadPixelTest } -Kind Ui
    $i += New-ToolboxItem hw 'Keyboard Tester' 'בודק מקלדת' 'Shows every key you press' 'מציג כל מקש שנלחץ' { Show-KeyboardTest } -Kind Ui
    $i += New-ToolboxItem hw 'Speaker Test' 'בדיקת רמקולים' 'Plays a Windows test sound' 'משמיע צליל בדיקה' { Start-SpeakerTest } -Kind Ui
    $i += New-ToolboxItem hw 'Camera Test' 'בדיקת מצלמה' 'Opens the Windows Camera app' 'פותח את אפליקציית המצלמה' { Start-Process 'microsoft.windows.camera:' } -Kind Ui
    $i += New-ToolboxItem hw 'Microphone Test' 'בדיקת מיקרופון' 'Opens sound input settings with live meter' 'פותח הגדרות קלט עם מד עוצמה' { Start-Process 'ms-settings:sound' } -Kind Ui
    $i += New-ToolboxItem hw 'Battery Report' 'דוח סוללה' 'Capacity, wear and history (laptops)' 'קיבולת, שחיקה והיסטוריה (ניידים)' { Invoke-BatteryReport -LogCallback $logCb }
    $i += New-ToolboxItem hw 'Memory Diagnostic' 'בדיקת זיכרון RAM' 'Schedules the Windows RAM test on next boot' 'בדיקת RAM של Windows באתחול הבא' { Start-Process 'mdsched.exe' } -Kind Ui

    # ---------------- Windows features ----------------
    $i += New-ToolboxItem feat '.NET Framework 3.5' '.NET Framework 3.5' 'Needed by many older programs' 'נדרש לתוכנות ישנות רבות' { Enable-TechFlexOptionalFeature -FeatureNames 'NetFx3' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Windows Sandbox' 'Windows Sandbox' 'Disposable desktop to test unknown files (Pro)' 'שולחן עבודה חד-פעמי לבדיקת קבצים (Pro)' { Enable-TechFlexOptionalFeature -FeatureNames 'Containers-DisposableClientVM' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'WSL (Linux)' 'WSL (לינוקס)' 'Windows Subsystem for Linux' 'הרצת לינוקס בתוך Windows' { Enable-TechFlexOptionalFeature -FeatureNames 'Microsoft-Windows-Subsystem-Linux', 'VirtualMachinePlatform' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Hyper-V' 'Hyper-V' 'Microsoft virtual machines (Pro)' 'מכונות וירטואליות של מיקרוסופט (Pro)' { Enable-TechFlexOptionalFeature -FeatureNames 'Microsoft-Hyper-V-All' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Telnet Client' 'Telnet Client' 'Test open ports with telnet' 'לבדיקת פורטים עם telnet' { Enable-TechFlexOptionalFeature -FeatureNames 'TelnetClient' -LogCallback $logCb } -Confirm

    # ---------------- Classic panels ----------------
    $i += New-ToolboxItem cpl 'Network Connections' 'חיבורי רשת' 'ncpa.cpl' 'ncpa.cpl' { Start-Process 'ncpa.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Sound' 'צליל' 'mmsys.cpl' 'mmsys.cpl' { Start-Process 'mmsys.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Power Options' 'אפשרויות צריכת חשמל' 'powercfg.cpl' 'powercfg.cpl' { Start-Process 'powercfg.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'System Properties' 'מאפייני מערכת' 'sysdm.cpl' 'sysdm.cpl' { Start-Process 'sysdm.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'User Accounts (netplwiz)' 'חשבונות משתמשים' 'Auto-login, users and groups' 'כניסה אוטומטית ומשתמשים' { Start-Process 'netplwiz.exe' } -Kind Ui
    $i += New-ToolboxItem cpl 'Firewall' 'חומת אש' 'firewall.cpl' 'firewall.cpl' { Start-Process 'firewall.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Internet Options' 'אפשרויות אינטרנט' 'inetcpl.cpl (proxy, certificates)' 'פרוקסי ותעודות' { Start-Process 'inetcpl.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Region & Language' 'אזור ושפה' 'intl.cpl' 'intl.cpl' { Start-Process 'intl.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Date & Time' 'תאריך ושעה' 'timedate.cpl' 'timedate.cpl' { Start-Process 'timedate.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Printers' 'מדפסות' 'Devices and Printers' 'התקנים ומדפסות' { Start-Process 'control.exe' -ArgumentList 'printers' } -Kind Ui
    $i += New-ToolboxItem cpl 'Credential Manager' 'מנהל אישורים' 'Saved Windows / network passwords' 'סיסמאות רשת שמורות' { Start-Process 'control.exe' -ArgumentList '/name Microsoft.CredentialManager' } -Kind Ui
    $i += New-ToolboxItem cpl 'Optional Features' 'תכונות Windows' 'optionalfeatures.exe' 'optionalfeatures.exe' { Start-Process 'optionalfeatures.exe' } -Kind Ui
    $i += New-ToolboxItem cpl 'Startup Apps' 'אפליקציות הפעלה' 'Settings > Startup apps' 'הגדרות > אפליקציות הפעלה' { Start-Process 'ms-settings:startupapps' } -Kind Ui
    $i += New-ToolboxItem cpl 'God Mode Folder' 'תיקיית God Mode' 'All 200+ settings in one folder on the Desktop' 'כל ההגדרות בתיקייה אחת על שולחן העבודה' { New-GodModeFolder } -Kind Ui
    # ---------------- More options (v1.15.0): native, lightweight, no bundled binaries ----------------
    $i += New-ToolboxItem fix 'Create Restore Point' 'יצירת נקודת שחזור' 'Restore point before risky changes' 'נקודת שחזור לפני שינויים מסוכנים' { Invoke-CreateRestorePoint -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Defender Quick Scan' 'סריקה מהירה של Defender' 'Windows Defender quick malware scan' 'סריקת וירוסים מהירה של Defender' { Invoke-DefenderQuickScan -LogCallback $logCb }
    $i += New-ToolboxItem fix 'SFC System File Scan' 'סריקת קבצי מערכת SFC' 'sfc /scannow - repairs protected Windows files' 'מתקן קבצי Windows מוגנים פגומים' { Invoke-SfcScan -LogCallback $logCb }
    $i += New-ToolboxItem fix 'DISM RestoreHealth' 'תיקון תמונת Windows (DISM)' 'DISM /RestoreHealth from Windows Update' 'תיקון מאגר הרכיבים של Windows' { Invoke-DismRestoreHealth -LogCallback $logCb }
    $i += New-ToolboxItem fix 'DISM Component Cleanup' 'ניקוי מאגר רכיבים' 'Removes old component versions, frees space' 'מוחק גרסאות רכיבים ישנות ומפנה מקום' { Invoke-DismComponentCleanup -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem fix 'CHKDSK Scan (Online)' 'סריקת דיסק CHKDSK' 'Online scan of the system drive, no reboot' 'סריקת כונן המערכת בלי אתחול' { Invoke-ChkdskScan -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Reset Windows Update' 'איפוס Windows Update' 'Clears update cache and re-registers services' 'מנקה מטמון עדכונים ורושם שירותים מחדש' { Invoke-ResetWindowsUpdate -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem fix 'Clear Temp Cache' 'ניקוי קבצים זמניים' 'User and Windows temp folders' 'תיקיות זמניות של המשתמש ושל Windows' { Invoke-ClearTempCache -LogCallback $logCb }
    $i += New-ToolboxItem fix 'Upgrade All Apps (winget)' 'עדכון כל התוכנות (winget)' 'winget upgrade --all for installed apps' 'עדכון כל התוכנות המותקנות ב-winget' { Invoke-WingetUpgradeAll -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem tweak 'Clock Shows Seconds' 'שעון עם שניות' 'Seconds in the taskbar clock' 'שניות בשעון שורת המשימות' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSecondsInSystemClock' 1; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'No Startup App Delay' 'בלי עיכוב אפליקציות הפעלה' 'Startup apps run immediately at sign-in' 'אפליקציות הפעלה רצות מיד בכניסה' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' 'StartupDelayInMSec' 0; & $logCb 'Startup delay removed.' 'OK' }
    $i += New-ToolboxItem tweak 'Hide Taskbar Search' 'הסתרת חיפוש בשורת המשימות' 'Cleaner taskbar, search still in Start' 'שורת משימות נקייה, החיפוש נשאר בהתחל' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 0; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Disable Widgets' 'ביטול Widgets' 'Removes weather/widgets from the taskbar' 'מסיר מזג אוויר ו-Widgets משורת המשימות' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarDa' 0; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Disable Teams Chat Icon' 'ביטול אייקון Chat' 'Removes the Chat icon from the taskbar' 'מסיר את אייקון הצ׳אט משורת המשימות' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarMn' 0; Restart-ExplorerShell -LogCallback $logCb }
    $i += New-ToolboxItem tweak 'Instant Menus' 'תפריטים מיידיים' 'No menu show delay' 'בלי עיכוב בפתיחת תפריטים' { Set-TechFlexRegValue 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '0' String; & $logCb 'Menu delay set to 0 (sign out to apply).' 'OK' }
    $i += New-ToolboxItem tweak 'Auto-End Hung Apps' 'סגירה אוטומטית של תוכנות תקועות' 'Windows closes hung apps at shutdown' 'Windows סוגר תוכנות תקועות בכיבוי' { Set-TechFlexRegValue 'HKCU:\Control Panel\Desktop' 'AutoEndTasks' '1' String; & $logCb 'AutoEndTasks on.' 'OK' }
    $i += New-ToolboxItem tweak 'Disable Transparency' 'ביטול שקיפות' 'Solid windows, less GPU load' 'חלונות אטומים, פחות עומס על כרטיס המסך' { Set-TechFlexRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 0; & $logCb 'Transparency off.' 'OK' }
    $i += New-ToolboxItem net 'Flush DNS Cache' 'ניקוי מטמון DNS' 'ipconfig /flushdns' 'ניקוי מטמון ה-DNS' { Invoke-NetFlushDNS -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem net 'Release IP Address' 'שחרור כתובת IP' 'ipconfig /release (disconnects briefly)' 'ניתוק קצר מהרשת' { Invoke-NetReleaseIP -LogCallback $logCb | Out-Null } -Confirm
    $i += New-ToolboxItem net 'Renew IP Address' 'חידוש כתובת IP' 'ipconfig /renew from DHCP' 'קבלת כתובת חדשה מהראוטר' { Invoke-NetRenewIP -LogCallback $logCb | Out-Null }
    $i += New-ToolboxItem net 'Active Network Adapters' 'כרטיסי רשת פעילים' 'Adapters that are up, speed and MAC' 'כרטיסים פעילים, מהירות ו-MAC' { Write-ToolboxTable (Get-ActiveAdaptersSummary) $logCb }
    $i += New-ToolboxItem net 'Primary Adapter Details' 'פרטי כרטיס הרשת הראשי' 'IP, gateway, DNS and MAC of the main adapter' 'IP, שער, DNS ו-MAC של הכרטיס הראשי' { Write-ToolboxTable (Get-PrimaryNetworkAdapterInfo) $logCb 220 }
    $i += New-ToolboxItem net 'Full Network Reset' 'איפוס רשת מלא' 'Release/renew, flush DNS, Winsock and IP reset' 'איפוס Winsock ו-IP, חידוש כתובת ו-DNS' { Invoke-NetFullReset -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem backup 'Wi-Fi Profiles Export' 'ייצוא פרופילי Wi-Fi' 'Saved networks and passwords to a text file' 'רשתות וסיסמאות שמורות לקובץ טקסט' { $o = Join-Path (Get-ToolboxOutDir) "WifiProfiles-$env:COMPUTERNAME.txt"; Export-WifiProfilesBackup -OutTxtPath $o -LogCallback $logCb | Out-Null; & $logCb "Saved: $o" 'OK' }
    $i += New-ToolboxItem backup 'Installed Apps List (CSV)' 'רשימת תוכנות מותקנות (CSV)' 'Every installed program with version and publisher' 'כל התוכנות עם גרסה ומפרסם' { $o = Join-Path (Get-ToolboxOutDir) "InstalledApps-$env:COMPUTERNAME.csv"; Export-InstalledAppsList -OutCsvPath $o -LogCallback $logCb; & $logCb "Saved: $o" 'OK' }
    $i += New-ToolboxItem backup 'Backup All Drivers' 'גיבוי כל הדרייברים' 'Exports every driver to a folder you pick' 'ייצוא כל הדרייברים לתיקייה שתבחר' { Invoke-BackupAllDrivers -DestinationDir (Join-Path $TaskParams.Folder 'TechFlex-Drivers') -LogCallback $logCb } -PickFolder
    $i += New-ToolboxItem backup 'User Profile Backup' 'גיבוי פרופיל משתמש' 'Documents, Desktop, Pictures and more' 'מסמכים, שולחן עבודה, תמונות ועוד' { Invoke-UserProfileBackup -TargetRoot $TaskParams.Folder -LogCallback $logCb } -PickFolder
    $i += New-ToolboxItem diag 'Startup Entries Audit' 'ביקורת אפליקציות הפעלה' 'Everything that runs at sign-in, with paths' 'כל מה שעולה בכניסה, עם נתיבים' { Write-ToolboxTable (Get-StartupEntries) $logCb 220 }
    $i += New-ToolboxItem diag 'Local Users & Admins' 'משתמשים מקומיים ומנהלים' 'Local accounts and who is administrator' 'חשבונות מקומיים ומי מנהל' { Write-ToolboxTable (Get-LocalUsersOverview) $logCb 220 }
    $i += New-ToolboxItem diag 'Security Status' 'מצב אבטחה' 'Defender, firewall profiles and BitLocker' 'Defender, חומת אש ו-BitLocker' { Write-ToolboxTable (Get-SecurityStatusSummary) $logCb }
    $i += New-ToolboxItem diag 'Problem Devices' 'התקנים עם בעיה' 'Yellow-mark devices in Device Manager, explained' 'התקנים עם סימן צהוב, עם הסבר' { Write-ToolboxTable (Get-ProblemDevices) $logCb 220 }
    $i += New-ToolboxItem diag 'Connected USB Drives' 'כונני USB מחוברים' 'USB disks with size and model' 'דיסקי USB עם נפח ודגם' { Write-ToolboxTable (Get-ConnectedUsbDrives) $logCb }
    $i += New-ToolboxItem diag 'Windows Update Status' 'מצב Windows Update' 'Paused, driver updates and reboot policy' 'השהיה, עדכוני דרייברים ומדיניות אתחול' { Write-ToolboxTable (Get-WindowsUpdateControlStatus) $logCb 220 }
    $i += New-ToolboxItem diag 'System Dashboard' 'לוח מצב מערכת' 'PC name, IP, MAC, gateway and online state' 'שם מחשב, IP, MAC, שער ומצב חיבור' { Write-ToolboxTable (Get-SystemDashboardInfo) $logCb 220 }
    $i += New-ToolboxItem diag 'Full Hardware Inventory' 'מלאי חומרה מלא' 'Every device Windows sees, with status' 'כל ההתקנים ש-Windows רואה, עם סטטוס' { Write-ToolboxTable (Get-FullHardwareInventory) $logCb 220 }
    $i += New-ToolboxItem diag 'Scan Motherboard & Drivers' 'סריקת לוח אם ודרייברים' 'Detects motherboard, installed drivers, missing/generic devices and Windows Update driver matches' 'מזהה לוח אם, דרייברים מותקנים, חסרים ועדכונים זמינים ב-Windows Update' { $scan = Invoke-DriverHardwareScan -LogCallback $logCb; Write-ToolboxTable $scan.Rows $logCb 220 }
    $i += New-ToolboxItem hw 'Auto-Download & Install Drivers' 'הורדה והתקנה אוטומטית של דרייברים' 'Scans motherboard & devices, creates a restore point, downloads and installs missing drivers automatically' 'סורק לוח אם והתקנים, יוצר נקודת שחזור ומוריד ומתקין דרייברים חסרים אוטומטית' { Invoke-AutoInstallDrivers -UseWindowsUpdate:$true -UseOemTool:$true -InstallOemToolIfMissing:$true -LogCallback $logCb | Out-Null } -Confirm
    $i += New-ToolboxItem hw 'Drivers: OEM Tool Only' 'דרייברים: רק כלי יצרן' 'Only the official Dell/Lenovo/HP updater, no Windows Update, no SDIO' 'רק כלי היצרן הרשמי (Dell/Lenovo/HP), בלי Windows Update ובלי SDIO' { Invoke-AutoInstallDrivers -UseWindowsUpdate:$false -UseOemTool:$true -InstallOemToolIfMissing:$true -UseSdioFallback:$false -InstallVendorSoftware:$false -LogCallback $logCb | Out-Null } -Confirm
    $i += New-ToolboxItem hw 'Drivers: Windows Update Only' 'דרייברים: רק Windows Update' 'Only WHQL drivers from Microsoft Update, no OEM tool, no SDIO' 'רק דרייברי WHQL מ-Microsoft Update, בלי כלי יצרן ובלי SDIO' { Invoke-AutoInstallDrivers -UseWindowsUpdate:$true -UseOemTool:$false -UseSdioFallback:$false -InstallVendorSoftware:$false -LogCallback $logCb | Out-Null } -Confirm
    $i += New-ToolboxItem hw 'Drivers: All Except SDIO' 'דרייברים: הכל חוץ מ-SDIO' 'Windows Update + OEM tool, SDIO fallback disabled' 'Windows Update + כלי יצרן, בלי גיבוי SDIO' { Invoke-AutoInstallDrivers -UseWindowsUpdate:$true -UseOemTool:$true -InstallOemToolIfMissing:$true -UseSdioFallback:$false -LogCallback $logCb | Out-Null } -Confirm
    $i += New-ToolboxItem hw 'Display Settings' 'הגדרות תצוגה' 'Resolution, scaling and multiple monitors' 'רזולוציה, קנה מידה ומסכים מרובים' { Start-Process 'ms-settings:display' } -Kind Ui
    $i += New-ToolboxItem hw 'Bluetooth Settings' 'הגדרות Bluetooth' 'Pair and manage Bluetooth devices' 'צימוד וניהול התקני Bluetooth' { Start-Process 'ms-settings:bluetooth' } -Kind Ui
    $i += New-ToolboxItem hw 'Touchpad Settings' 'הגדרות משטח מגע' 'Touchpad sensitivity and gestures' 'רגישות ומחוות משטח מגע' { Start-Process 'ms-settings:devices-touchpad' } -Kind Ui
    $i += New-ToolboxItem feat 'DirectPlay (Old Games)' 'DirectPlay (משחקים ישנים)' 'Needed by many older games' 'נדרש למשחקים ישנים רבים' { Enable-TechFlexOptionalFeature -FeatureNames 'DirectPlay' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'TFTP Client' 'TFTP Client' 'Transfer firmware/config to network gear' 'העברת קושחה והגדרות לציוד רשת' { Enable-TechFlexOptionalFeature -FeatureNames 'TFTP' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Simple TCP/IP Services' 'שירותי TCP/IP פשוטים' 'Echo, daytime, chargen and more' 'Echo, daytime ועוד' { Enable-TechFlexOptionalFeature -FeatureNames 'SimpleTCP' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Microsoft Print to PDF' 'הדפסה ל-PDF' 'The built-in PDF printer' 'מדפסת ה-PDF המובנית' { Enable-TechFlexOptionalFeature -FeatureNames 'Printing-PrintToPDFServices-Features' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'XPS Viewer Services' 'שירותי XPS' 'Open XPS documents' 'פתיחת מסמכי XPS' { Enable-TechFlexOptionalFeature -FeatureNames 'Printing-XPSServices-Features' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Containers' 'Containers' 'Windows containers support' 'תמיכה בקונטיינרים של Windows' { Enable-TechFlexOptionalFeature -FeatureNames 'Containers' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Virtual Machine Platform' 'פלטפורמת מכונות וירטואליות' 'Needed by WSL2, WSA and some emulators' 'נדרש ל-WSL2 ולאמולטורים' { Enable-TechFlexOptionalFeature -FeatureNames 'VirtualMachinePlatform' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'NFS Client' 'לקוח NFS' 'Mount NFS shares from NAS/Linux' 'חיבור שיתופי NFS מ-NAS או לינוקס' { Enable-TechFlexOptionalFeature -FeatureNames 'ServicesForNFS-ClientOnly' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Projected File System' 'מערכת קבצים מוקרנת' 'ProjFS for Git virtualization (Pro)' 'ProjFS לווירטואליזציית Git' { Enable-TechFlexOptionalFeature -FeatureNames 'Client-ProjFS' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem feat 'Work Folders Client' 'לקוח Work Folders' 'Sync work files from a file server' 'סנכרון קבצי עבודה משרת קבצים' { Enable-TechFlexOptionalFeature -FeatureNames 'WorkFolders-Client' -LogCallback $logCb } -Confirm
    $i += New-ToolboxItem cpl 'Services' 'שירותים' 'services.msc' 'services.msc' { Start-Process 'services.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Task Scheduler' 'מתזמן משימות' 'taskschd.msc' 'taskschd.msc' { Start-Process 'taskschd.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Device Manager' 'מנהל ההתקנים' 'devmgmt.msc' 'devmgmt.msc' { Start-Process 'devmgmt.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Disk Management' 'ניהול דיסקים' 'diskmgmt.msc' 'diskmgmt.msc' { Start-Process 'diskmgmt.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Event Viewer' 'מציג האירועים' 'eventvwr.msc' 'eventvwr.msc' { Start-Process 'eventvwr.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Registry Editor' 'עורך הרישום' 'regedit.exe' 'regedit.exe' { Start-Process 'regedit.exe' } -Kind Ui
    $i += New-ToolboxItem cpl 'Computer Management' 'ניהול מחשב' 'compmgmt.msc' 'compmgmt.msc' { Start-Process 'compmgmt.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Local Users and Groups' 'משתמשים וקבוצות מקומיים' 'lusrmgr.msc (Pro)' 'lusrmgr.msc' { Start-Process 'lusrmgr.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Group Policy Editor' 'עורך מדיניות קבוצתית' 'gpedit.msc (Pro)' 'gpedit.msc' { Start-Process 'gpedit.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Certificates' 'תעודות' 'certmgr.msc' 'certmgr.msc' { Start-Process 'certmgr.msc' } -Kind Ui
    $i += New-ToolboxItem cpl 'Programs and Features' 'תוכניות ותכונות' 'appwiz.cpl - uninstall programs' 'הסרת תוכנות' { Start-Process 'appwiz.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Mouse' 'עכבר' 'main.cpl' 'main.cpl' { Start-Process 'main.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Keyboard' 'מקלדת' 'Keyboard properties' 'מאפייני מקלדת' { Start-Process 'control.exe' -ArgumentList 'keyboard' } -Kind Ui
    $i += New-ToolboxItem cpl 'Display (Classic)' 'תצוגה (קלאסי)' 'desk.cpl' 'desk.cpl' { Start-Process 'desk.cpl' } -Kind Ui
    $i += New-ToolboxItem cpl 'Fonts' 'גופנים' 'Installed fonts folder' 'תיקיית הגופנים המותקנים' { Start-Process 'control.exe' -ArgumentList 'fonts' } -Kind Ui
    $i += New-ToolboxItem cpl 'ODBC Data Sources' 'מקורות נתוני ODBC' 'odbcad32.exe' 'odbcad32.exe' { Start-Process 'odbcad32.exe' } -Kind Ui
    $i += New-ToolboxItem cpl 'iSCSI Initiator' 'iSCSI Initiator' 'iscsicpl.exe' 'iscsicpl.exe' { Start-Process 'iscsicpl.exe' } -Kind Ui
    $i += New-ToolboxItem cpl 'Windows Update Settings' 'הגדרות Windows Update' 'Check for updates now' 'בדיקת עדכונים עכשיו' { Start-Process 'ms-settings:windowsupdate' } -Kind Ui
    $i += New-ToolboxItem cpl 'Activation Settings' 'הגדרות הפעלה' 'Windows activation state' 'מצב הפעלת Windows' { Start-Process 'ms-settings:activation' } -Kind Ui
    $i += New-ToolboxItem cpl 'Storage Sense' 'חישת אחסון' 'What fills the disk, cleanup rules' 'מה תופס מקום וחוקי ניקוי' { Start-Process 'ms-settings:storagesense' } -Kind Ui
    $i += New-ToolboxItem cpl 'Clipboard History' 'היסטוריית לוח' 'Clipboard history and sync' 'היסטוריית העתקה וסנכרון' { Start-Process 'ms-settings:clipboard' } -Kind Ui
    $i += New-ToolboxItem cpl 'Multitasking / Snap' 'ריבוי משימות / Snap' 'Snap layouts and Alt-Tab behavior' 'פריסות Snap והתנהגות Alt-Tab' { Start-Process 'ms-settings:multitasking' } -Kind Ui
    # ---------------- External tools (OPENS: official page / installed app only) ----------------
    $i += New-ToolboxItem opens 'TailRemote' 'TailRemote' 'Remote host over Tailscale/LAN (opens installed app or official releases)' 'שליטה מרחוק דרך Tailscale/LAN' { Open-TailRemote | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'CyberChef' 'CyberChef' 'Encode, decode and analyze data in the browser (official site)' 'קידוד, פענוח וניתוח נתונים בדפדפן' { Open-CyberChef | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Sniffnet' 'Sniffnet' 'Network traffic monitor (official releases)' 'ניטור תעבורת רשת' { Open-Sniffnet | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'ServiWin' 'ServiWin' 'NirSoft services/drivers manager (official page)' 'מנהל שירותים ודרייברים של NirSoft' { Open-ServiWin | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'AD Explorer' 'AD Explorer' 'Sysinternals Active Directory explorer (official page)' 'סייר Active Directory של Sysinternals' { Open-ADExplorer | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Policy Analyzer' 'Policy Analyzer' 'Microsoft Group Policy analyzer (official download)' 'מנתח מדיניות קבוצתית של Microsoft' { Open-PolicyAnalyzer | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'MeshCentral' 'MeshCentral' 'Self-hosted RMM - advanced, VPN+2FA required (official releases)' 'RMM עצמי - מתקדם, חובה VPN ו-2FA' { Open-MeshCentral | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Pangolin' 'Pangolin' 'Publish internal apps behind login over WireGuard (official repo)' 'פרסום אפליקציות פנימיות עם התחברות מעל WireGuard' { Open-Pangolin | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Hayabusa' 'Hayabusa' 'Sigma rules over event logs, MITRE timeline (official releases)' 'חוקי Sigma על יומני אירועים וציר MITRE' { Open-Hayabusa | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'capa (Mandiant)' 'capa (Mandiant)' 'What a binary can do, without running it (official releases)' 'מה בינארי יכול לעשות, בלי להריץ אותו' { Open-Capa | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Velociraptor' 'Velociraptor' 'DFIR platform - advanced, EDR may flag it (official releases)' 'פלטפורמת DFIR - מתקדם, EDR עלול לסמן' { Open-Velociraptor | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'TinyWall' 'TinyWall' 'Quiet allowlist firewall (official site)' 'חומת אש שקטה לפי רשימת היתר' { Open-TinyWall | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'PSAppDeployToolkit' 'PSAppDeployToolkit' 'Package apps for Intune/ConfigMgr (official repo)' 'אריזת אפליקציות ל-Intune ו-ConfigMgr' { Open-PSAppDeployToolkit | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'PingCastle' 'PingCastle' 'AD health report - commercial use needs a licence (official site)' 'דוח בריאות AD - שימוש מסחרי דורש רישיון' { Open-PingCastle | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'IntuneWinAppUtil' 'IntuneWinAppUtil' 'Build .intunewin packages (official Microsoft repo)' 'בניית חבילות intunewin' { Open-IntuneWinAppUtil | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Rescuezilla' 'Rescuezilla' 'Bootable disk imaging ISO - pick the right disk (official site)' 'אימג׳ דיסק bootable - לבחור דיסק נכון' { Open-Rescuezilla | Out-Null } -Kind Ui

    $i += New-ToolboxItem opens 'Microsoft Connectivity Analyzer' 'בודק קישוריות Microsoft' 'Exchange, Teams and Autodiscover tests (official)' 'בדיקות Exchange, Teams ו-Autodiscover' { Open-MsConnectivityAnalyzer | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Message Header Analyzer' 'מנתח כותרות מייל' 'Paste mail headers, see the route (official)' 'הדבקת כותרות מייל וראיית המסלול' { Open-MsHeaderAnalyzer | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Microsoft 365 Admin' 'ניהול Microsoft 365' 'Microsoft 365 admin center (official)' 'מרכז הניהול של Microsoft 365' { Open-M365Admin | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Microsoft Entra Admin' 'ניהול Entra' 'Users, groups, MFA and sign-ins (official)' 'משתמשים, קבוצות, MFA וכניסות' { Open-EntraAdmin | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Microsoft Intune Admin' 'ניהול Intune' 'Devices, compliance and apps (official)' 'מכשירים, תאימות ואפליקציות' { Open-IntuneAdmin | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Azure Portal' 'פורטל Azure' 'Azure resources portal (official)' 'פורטל משאבי Azure' { Open-AzurePortal | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Windows Release Health' 'בריאות גרסאות Windows' 'Known issues per Windows release (official)' 'בעיות ידועות לכל גרסת Windows' { Open-WindowsReleaseHealth | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Sysinternals Home' 'בית Sysinternals' 'All Sysinternals tools (official)' 'כל כלי Sysinternals' { Open-SysinternalsHome | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'VirusTotal' 'VirusTotal' 'Scan a file or URL with many engines' 'סריקת קובץ או קישור במנועים רבים' { Open-VirusTotal | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Have I Been Pwned' 'Have I Been Pwned' 'Check an email against known breaches' 'בדיקת מייל מול דליפות ידועות' { Open-HaveIBeenPwned | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'MXToolbox' 'MXToolbox' 'MX, SPF, DKIM and blacklist checks' 'בדיקות MX, SPF, DKIM ורשימות שחורות' { Open-MxToolbox | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'DNS Checker' 'בודק DNS' 'DNS propagation around the world' 'התפשטות DNS בעולם' { Open-DnsChecker | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'SSL Labs Test' 'בדיקת SSL Labs' 'Grade a server TLS configuration' 'ציון לתצורת TLS של שרת' { Open-SslLabs | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Fast.com Speed Test' 'בדיקת מהירות Fast.com' 'Quick internet speed test' 'בדיקת מהירות אינטרנט מהירה' { Open-FastCom | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'IPinfo' 'IPinfo' 'What an IP address reveals' 'מה כתובת IP מגלה' { Open-IpInfo | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'regex101' 'regex101' 'Build and test regular expressions' 'בנייה ובדיקה של ביטויים רגולריים' { Open-Regex101 | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'crontab.guru' 'crontab.guru' 'Cron schedule in plain language' 'לוח זמנים cron בשפה פשוטה' { Open-CrontabGuru | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'ExplainShell' 'ExplainShell' 'Explain a shell command piece by piece' 'הסבר פקודת shell חלק אחר חלק' { Open-ExplainShell | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'NVD Vulnerability Database' 'מאגר פגיעויות NVD' 'CVE details and scores (official)' 'פרטי CVE וציונים' { Open-Nvd | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'CISA Known Exploited Vulns' 'פגיעויות מנוצלות CISA' 'Vulnerabilities exploited in the wild' 'פגיעויות שמנוצלות בפועל' { Open-CisaKev | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Microsoft Update Catalog' 'קטלוג העדכונים של Microsoft' 'Manual KB and driver packages (official)' 'חבילות KB ודרייברים ידנית' { Open-MsUpdateCatalog | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Google Admin Toolbox' 'ארגז כלים Google Admin' 'Dig, Check MX and header tools (official)' 'כלי Dig, בדיקת MX וכותרות' { Open-GoogleAdminToolbox | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Cloudflare Speed Test' 'בדיקת מהירות Cloudflare' 'Speed, latency, jitter and packet loss' 'מהירות, שיהוי, ריצוד ואיבוד מנות' { Open-CloudflareSpeed | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'urlscan.io' 'urlscan.io' 'Render a suspicious URL safely, scans may be public' 'הצגת קישור חשוד בבטחה, סריקות עלולות להיות פומביות' { Open-Urlscan | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'SecurityHeaders' 'SecurityHeaders' 'Grade HTTP security headers' 'ציון לכותרות אבטחת HTTP' { Open-SecurityHeaders | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'crt.sh' 'crt.sh' 'Certificate Transparency search' 'חיפוש שקיפות תעודות' { Open-CrtSh | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Dell Support' 'תמיכת Dell' 'Dell drivers and diagnostics, Dell PCs only' 'דרייברים ואבחון Dell, למחשבי Dell בלבד' { Open-DellSupport | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'HP Support' 'תמיכת HP' 'HP drivers and diagnostics, HP PCs only' 'דרייברים ואבחון HP, למחשבי HP בלבד' { Open-HpSupport | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'Lenovo Support' 'תמיכת Lenovo' 'Lenovo drivers and diagnostics, Lenovo PCs only' 'דרייברים ואבחון Lenovo, למחשבי Lenovo בלבד' { Open-LenovoSupport | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'ASUS Support' 'תמיכת ASUS' 'ASUS drivers and BIOS, ASUS PCs only' 'דרייברים ו-BIOS של ASUS, למחשבי ASUS בלבד' { Open-AsusSupport | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'AMD Drivers' 'דרייברי AMD' 'Radeon and chipset drivers (official)' 'דרייברי Radeon וציפסט' { Open-AmdDrivers | Out-Null } -Kind Ui
    $i += New-ToolboxItem opens 'NVIDIA Drivers' 'דרייברי NVIDIA' 'GeForce and Studio drivers (official)' 'דרייברי GeForce ו-Studio' { Open-NvidiaDrivers | Out-Null } -Kind Ui
    # ---------------- Magic Lab: original one-click ideas (v1.17.0) ----------------
    $i += New-ToolboxItem magic 'Save Time Machine Snapshot' 'שמירת צילום מכונת זמן' 'Save a tiny PC snapshot to compare later' 'שמירת צילום קטן של המחשב להשוואה אחר כך' { Save-MagicSnapshot -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Compare Time Machine' 'השוואת מכונת זמן' 'What changed since the snapshot?' 'מה השתנה מאז הצילום?' { Compare-MagicSnapshot -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Why Is It Slow?' 'למה המחשב איטי?' 'RAM, disk and top processes with a verdict' 'זיכרון, דיסק ותהליכים עם מסקנה' { Invoke-MagicSlowCheck -LogCallback $logCb }
    $i += New-ToolboxItem magic 'What Changed Yesterday?' 'מה השתנה אתמול?' 'Errors and new downloads in 24 hours' 'שגיאות והורדות חדשות ב-24 שעות' { Invoke-MagicChangedYesterday -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Internet Blame Game' 'מי אשם באינטרנט?' 'Router, ISP or DNS - one verdict' 'ראוטר, ספק או DNS - מסקנה אחת' { Invoke-MagicInternetBlame -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Crash Detective' 'בלש קריסות' 'Which apps crashed most in 14 days' 'אילו תוכנות קרסו הכי הרבה ב-14 יום' { Invoke-MagicCrashDetective -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Blue Screen Story' 'סיפור המסך הכחול' 'Blue-screen events from the last 90 days' 'אירועי מסך כחול מ-90 הימים האחרונים' { Invoke-MagicBsodStory -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Certificate Expiry Radar' 'רדאר תפוגת תעודות' 'Certificates expiring within 90 days' 'תעודות שפגות בתוך 90 יום' { Invoke-MagicCertRadar -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Password Expiry Radar' 'רדאר תפוגת סיסמאות' 'Local users and password expiry' 'משתמשים מקומיים ותפוגת סיסמאות' { Invoke-MagicPasswordRadar -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Scheduled Task Time Bombs' 'פצצות זמן במשימות' 'Failed scheduled tasks that may bite later' 'משימות מתוזמנות שנכשלו' { Invoke-MagicTaskBombs -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Zombie Services' 'שירותי זומבי' 'Automatic services that are not running' 'שירותים אוטומטיים שלא רצים' { Invoke-MagicZombieServices -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Ghost Devices' 'התקני רפאים' 'Disconnected devices Windows still remembers' 'התקנים מנותקים ש-Windows זוכר' { Invoke-MagicGhostDevices -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Disk Treasure Map' 'מפת אוצר הדיסק' 'Which user folders eat the disk' 'אילו תיקיות משתמש אוכלות את הדיסק' { Invoke-MagicDiskTreasure -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Desktop Chaos Score' 'ציון כאוס שולחן עבודה' 'How messy is the desktop, 0-100' 'כמה מבולגן שולחן העבודה, 0-100' { Invoke-MagicDesktopChaos -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Old Downloads Preview' 'תצוגת הורדות ישנות' 'Big old downloads, preview only' 'הורדות ישנות וגדולות, תצוגה בלבד' { Invoke-MagicOldDownloads -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Duplicate Large Downloads' 'הורדות כפולות גדולות' 'Find identical large files by hash' 'מציאת קבצים גדולים זהים לפי hash' { Invoke-MagicDuplicateDownloads -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Printer Whisperer' 'לוחש למדפסות' 'Printers, spooler and stuck jobs' 'מדפסות, שירות הדפסה ועבודות תקועות' { Invoke-MagicPrinterWhisperer -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Meeting Ready Check' 'בדיקת מוכנות לפגישה' 'Camera, audio and internet in one check' 'מצלמה, שמע ואינטרנט בבדיקה אחת' { Invoke-MagicMeetingReady -LogCallback $logCb }
    $i += New-ToolboxItem magic 'PC Handover Card' 'כרטיס מסירת מחשב' 'Clean HTML card, no secrets inside' 'כרטיס HTML נקי, בלי סודות' { Export-MagicHandoverCard -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Redacted Support Bundle' 'חבילת תמיכה מצונזרת' 'Support file without passwords or keys' 'קובץ תמיכה בלי סיסמאות או מפתחות' { Export-MagicSupportBundle -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Find My PC Beep' 'מצא את המחשב בצפצוף' 'Beeps so you can find the PC in the room' 'מצפצף כדי למצוא את המחשב בחדר' { 1..5 | ForEach-Object { [Console]::Beep(880,250); Start-Sleep -Milliseconds 150 } } -Kind Ui
    $i += New-ToolboxItem magic 'Boss Key' 'מקש בוס' 'Minimize everything instantly' 'מזעור הכל מיד' { (New-Object -ComObject Shell.Application).MinimizeAll() } -Kind Ui
    $i += New-ToolboxItem magic 'Focus Mode Toggle' 'מתג מצב ריכוז' 'Toggle Windows toast notifications' 'הדלקה וכיבוי של התראות Windows' { $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications'; $cur=(Get-ItemProperty -Path $k -Name ToastEnabled -ErrorAction SilentlyContinue).ToastEnabled; Set-TechFlexRegValue $k 'ToastEnabled' $(if($cur -eq 0){1}else{0}); & $logCb 'Focus notifications toggled.' 'OK' }
    $i += New-ToolboxItem magic 'Screen Flashlight' 'פנס מסך' 'Full white screen, click to close' 'מסך לבן מלא, קליק לסגירה' { Add-Type -AssemblyName PresentationFramework; $w=New-Object System.Windows.Window; $w.WindowStyle='None'; $w.WindowState='Maximized'; $w.Background='White'; $w.Topmost=$true; $w.Add_MouseLeftButtonDown({ $w.Close() }); $null=$w.ShowDialog() } -Kind Ui
    $i += New-ToolboxItem magic 'Mouse Finder Toggle' 'מתג מאתר עכבר' 'Bigger pointer on/off for presentations' 'מצביע גדול יותר להצגות' { $k='HKCU:\Control Panel\Cursors'; $cur=(Get-ItemProperty -Path $k -Name CursorBaseSize -ErrorAction SilentlyContinue).CursorBaseSize; Set-TechFlexRegValue $k 'CursorBaseSize' $(if($cur -gt 48){32}else{96}); & $logCb 'Pointer size toggled (sign out to apply fully).' 'OK' }
    $i += New-ToolboxItem magic 'Wi-Fi Identity Card' 'כרטיס זהות Wi-Fi' 'Current Wi-Fi details, no password' 'פרטי Wi-Fi נוכחיים, בלי סיסמה' { Export-MagicWifiCard -LogCallback $logCb }
    $i += New-ToolboxItem magic 'USB Trust Check' 'בדיקת אמון USB' 'autorun and risky files on USB drives' 'autorun וקבצים מסוכנים בכונני USB' { Invoke-MagicUsbTrust -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Panic Button Report' 'דוח כפתור פאניקה' 'Snapshot, slow check, changes and bundle' 'צילום, בדיקת איטיות, שינויים וחבילה' { Invoke-MagicPanicReport -LogCallback $logCb }
    # ---------------- Magic Lab II: 46 more original READ tools (v1.18.0) ----------------
    $i += New-ToolboxItem magic 'PATH Doctor' 'רופא PATH' 'Duplicate, missing and over-long PATH entries' 'ערכי PATH כפולים, חסרים וארוכים מדי' { Invoke-MagicPathDoctor -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Wake-Up Culprit' 'מי העיר את המחשב' 'Who or what woke the PC from sleep' 'מי או מה העיר את המחשב משינה' { Invoke-MagicWakeCulprit -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Sleep Blocker' 'מי מונע שינה' 'What prevents sleep or display-off' 'מה מונע שינה או כיבוי מסך' { Invoke-MagicSleepBlocker -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Boot Autopsy' 'נתיחת אתחול' 'Last boot and slowest boot degraders' 'אתחול אחרון ומה האט אותו' { Invoke-MagicBootAutopsy -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Logon Autopsy' 'נתיחת כניסה' 'Slow sign-in: profile, policy, Winlogon' 'כניסה איטית: פרופיל, מדיניות, Winlogon' { Invoke-MagicLogonAutopsy -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Pending Reboot X-Ray' 'רנטגן אתחול ממתין' 'Why Windows insists on a reboot' 'למה Windows מתעקש על אתחול' { Invoke-MagicPendingReboot -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Update Failure Translator' 'מתרגם כשלי עדכון' 'Update failures in plain language' 'כשלי עדכון בשפה פשוטה' { Invoke-MagicUpdateTranslator -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Driver Time Capsule' 'קפסולת דרייברים' 'Old, unsigned and error-state drivers' 'דרייברים ישנים, לא חתומים ובשגיאה' { Invoke-MagicDriverCapsule -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Audio Route Doctor' 'רופא נתיב השמע' 'Audio endpoints, service and mic privacy' 'נקודות שמע, שירות ופרטיות מיקרופון' { Invoke-MagicAudioDoctor -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Camera and Mic Witness' 'עד מצלמה ומיקרופון' 'Which apps last used camera or mic' 'אילו תוכנות השתמשו במצלמה או מיקרופון' { Invoke-MagicCameraMicWitness -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Display and Dock Detective' 'בלש מסכים ותחנת עגינה' 'Monitors, refresh rate, GPU and dock' 'מסכים, קצב רענון, GPU ותחנת עגינה' { Invoke-MagicDisplayDock -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Keyboard Layout Chaos' 'כאוס פריסת מקלדת' 'HE/EN layout order and sticky keys' 'סדר פריסות עברית/אנגלית ומקשים דביקים' { Invoke-MagicKeyboardChaos -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Time Drift Doctor' 'רופא סטיית שעון' 'Clock source, sync and timezone' 'מקור שעון, סנכרון ואזור זמן' { Invoke-MagicTimeDrift -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Proxy Trap' 'מלכודת פרוקסי' 'WinINET, WinHTTP and env proxy mismatch' 'אי התאמת פרוקסי בין המערכות' { Invoke-MagicProxyTrap -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Hosts File Watchdog' 'שומר קובץ Hosts' 'Non-default hosts entries' 'ערכים לא ברירת מחדל בקובץ hosts' { Invoke-MagicHostsWatchdog -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Mapped Drive Doctor' 'רופא כונני רשת' 'Dead or slow mapped drives, with timeout' 'כונני רשת מתים או איטיים, עם טיימאאוט' { Invoke-MagicMappedDriveDoctor -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Listening Port Owner' 'בעל הפורט המאזין' 'Listening ports and owning process' 'פורטים מאזינים והתהליך שמאחוריהם' { Invoke-MagicPortOwner -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Local Admin Census' 'מפקד מנהלים מקומיים' 'Local administrators and stale users' 'מנהלים מקומיים ומשתמשים ישנים' { Invoke-MagicAdminCensus -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Startup Impact Court' 'בית משפט לאתחול' 'Startup apps, logon tasks, auto services' 'תוכנות אתחול, משימות כניסה ושירותים' { Invoke-MagicStartupCourt -LogCallback $logCb }
    $i += New-ToolboxItem magic 'OneDrive Sync Doctor' 'רופא סנכרון OneDrive' 'Invalid filenames and long paths' 'שמות קבצים לא תקינים ונתיבים ארוכים' { Invoke-MagicOneDriveDoctor -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Outlook Weight and Add-ins' 'משקל Outlook ותוספים' 'OST/PST size and add-in load behavior' 'גודל OST/PST והתנהגות תוספים' { Invoke-MagicOutlookCourt -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Default App and Shortcut Doctor' 'רופא ברירות מחדל וקיצורים' 'Broken defaults and dead shortcuts' 'ברירות מחדל שבורות וקיצורים מתים' { Invoke-MagicDefaultAppDoctor -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Context Menu Bloat' 'נפיחות תפריט הקשר' 'Right-click handlers and missing DLLs' 'מטפלי קליק ימני ו-DLL חסרים' { Invoke-MagicContextMenuBloat -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Installed App Archaeology' 'ארכאולוגיית תוכנות' 'Duplicate versions and ancient installs' 'גרסאות כפולות והתקנות עתיקות' { Invoke-MagicAppArchaeology -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Event Log Noise Court' 'בית משפט לרעש לוגים' 'Top error providers in 7 days' 'ספקי השגיאות המובילים ב-7 ימים' { Invoke-MagicEventNoiseCourt -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Battery Truth' 'אמת הסוללה' 'Design vs full-charge capacity plus report' 'קיבולת מתוכננת מול מלאה ודוח' { Invoke-MagicBatteryTruth -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Temp Profile Alarm' 'אזעקת פרופיל זמני' 'Temporary profile signs, read-only' 'סימני פרופיל זמני, לקריאה בלבד' { Invoke-MagicTempProfileAlarm -LogCallback $logCb }
    $i += New-ToolboxItem magic 'VPN Split-Brain' 'מוח חצוי VPN' 'Split tunnel, NRPT and route conflicts' 'מנהרה מפוצלת, NRPT והתנגשויות ניתוב' { Invoke-MagicVpnSplitBrain -LogCallback $logCb }
    $i += New-ToolboxItem magic 'DNS Split View' 'תצוגת DNS מפוצלת' 'Per-adapter DNS, cache and DoH' 'DNS לכל מתאם, מטמון ו-DoH' { Invoke-MagicDnsSplitView -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Wi-Fi Roaming Diary' 'יומן נדידת Wi-Fi' 'Disconnect timeline, never the key' 'ציר ניתוקים, אף פעם לא המפתח' { Invoke-MagicWifiDiary -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Ethernet Link Truth' 'אמת קישור קווי' 'Negotiated speed, errors and discards' 'מהירות מוסכמת, שגיאות והשלכות' { Invoke-MagicEthernetTruth -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Bluetooth Pairing Doctor' 'רופא צימוד בלוטות׳' 'Radio, service and device states' 'רדיו, שירות ומצב התקנים' { Invoke-MagicBluetoothDoctor -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Defender Exclusion Audit' 'ביקורת חריגי Defender' 'Excluded paths, processes, extensions' 'נתיבים, תהליכים וסיומות מוחרגים' { Invoke-MagicDefenderExclusionAudit -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Firewall Conflict Map' 'מפת התנגשויות חומת אש' 'Profiles and inbound allow rules' 'פרופילים וחוקי היתר נכנסים' { Invoke-MagicFirewallConflictMap -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Remote Exposure Map' 'מפת חשיפה מרחוק' 'Shares, SMB1, RDP and remote listeners' 'שיתופים, SMB1, RDP ומאזיני רחוק' { Invoke-MagicRemoteExposureMap -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Root CA Intruder' 'פולש למאגר שורש' 'Unusual or expired root certificates' 'תעודות שורש חריגות או פגות' { Invoke-MagicRootCaIntruder -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Service Account and Path Risk' 'סיכון חשבונות שירות' 'Named service accounts, unquoted paths' 'חשבונות שירות ונתיבים בלי גרשיים' { Invoke-MagicServiceRisk -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Orphan Task Hunter' 'צייד משימות יתומות' 'Scheduled tasks whose target vanished' 'משימות שהיעד שלהן נעלם' { Invoke-MagicOrphanTaskHunter -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Disk Error Prophet' 'נביא שגיאות דיסק' 'Disk error trend and SMART health' 'מגמת שגיאות דיסק ובריאות SMART' { Invoke-MagicDiskProphet -LogCallback $logCb }
    $i += New-ToolboxItem magic 'RAM Slot Map' 'מפת חריצי זיכרון' 'Slots used, speeds and free slots' 'חריצים בשימוש, מהירויות ופנויים' { Invoke-MagicRamSlotMap -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Thermal Throttle Witness' 'עד האטה תרמית' 'Firmware throttling events, no fake temps' 'אירועי האטת קושחה, בלי טמפרטורות מומצאות' { Invoke-MagicThermalWitness -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Search Indexer Hog' 'זולל אינדוקס החיפוש' 'Index catalog size and indexer load' 'גודל קטלוג ועומס האינדקסר' { Invoke-MagicSearchIndexerHog -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Browser Profile Bloat' 'נפיחות פרופיל דפדפן' 'Profile size and extension count only' 'גודל פרופיל ומספר תוספים בלבד' { Invoke-MagicBrowserBloat -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Teams Identity Tangle' 'סבך זהות Teams' 'New vs classic Teams and cache size' 'Teams חדש מול קלאסי וגודל מטמון' { Invoke-MagicTeamsTangle -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Encryption Posture' 'יציבת הצפנה ואתחול' 'BitLocker, TPM, Secure Boot status only' 'מצב BitLocker, TPM ו-Secure Boot בלבד' { Invoke-MagicEncryptionPosture -LogCallback $logCb }
    $i += New-ToolboxItem magic 'Restore Point Guardian' 'שומר נקודות שחזור' 'Restore points and shadow storage' 'נקודות שחזור ואחסון צללים' { Invoke-MagicRestoreGuardian -LogCallback $logCb }
    return $i
}

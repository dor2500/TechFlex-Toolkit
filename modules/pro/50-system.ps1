# Pro catalog: system (part 1 - events, shell, search)
$T = 'system'

Add-TfxPro -Id 'sys-reboots' -Cat $T -Refs '166,420' -En 'Last reboots and why (clean, crash, power loss, update)' -He 'אתחולים אחרונים ולמה (רגיל, קריסה, חשמל, עדכון)' -Run {
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41, 1074, 6008, 6005, 6006, 1001 } -MaxEvents 300 -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne 1001 -or $_.ProviderName -match 'BugCheck|WER-SystemErrorReporting' }
    $ev | Where-Object Id -in 41, 1074, 6008, 1001, 6006 | Select-Object -First 25 | ForEach-Object {
        $why = switch ($_.Id) { 1074 { $m = $_.Properties; "Planned by $($m[0].Value) - $($m[2].Value) ($($m[4].Value))" } 6006 { 'Clean shutdown' } 6008 { 'UNEXPECTED shutdown (previous)' } 41 { $bc = $_.Properties[0].Value; if ($bc) { "Kernel-Power 41 after BSOD 0x{0:X}" -f $bc } else { 'Kernel-Power 41: lost power / hard reset / PSU' } } 1001 { "BSOD: $(($_.Message -split "`n")[0])" } }
        [PSCustomObject]@{ Time = $_.TimeCreated; Id = $_.Id; Reason = $why }
    }
}

Add-TfxPro -Id 'sys-timeline' -Cat $T -Refs '8,420,85' -Params @('Hours') -En 'Correlated incident timeline (events grouped within 5 minutes)' -He 'ציר זמן של תקלות (אירועים מקובצים בטווח 5 דקות)' -Run {
    param($a)
    $h = if ($a.Hours) { [int]$a.Hours } else { 48 }
    $ev = foreach ($log in 'System', 'Application') { Get-WinEvent -FilterHashtable @{ LogName = $log; Level = 1, 2; StartTime = (Get-Date).AddHours(-$h) } -MaxEvents 400 -ErrorAction SilentlyContinue }
    $ev += Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41, 6008, 1074, 129, 153, 7, 51, 4101, 20, 19, 43; StartTime = (Get-Date).AddHours(-$h) } -MaxEvents 200 -ErrorAction SilentlyContinue
    $ev = $ev | Sort-Object TimeCreated -Unique
    $group = $null; $last = [datetime]::MinValue
    foreach ($e in $ev) {
        if (($e.TimeCreated - $last).TotalMinutes -gt 5) { if ($group) { $group }; $group = [PSCustomObject]@{ Start = $e.TimeCreated; Events = [System.Collections.Generic.List[string]]::new() } }
        $group.Events.Add("$($e.TimeCreated.ToString('HH:mm:ss')) [$($e.ProviderName -replace 'Microsoft-Windows-', '') $($e.Id)] $((($e.Message -split "`r?`n")[0]).Substring(0, [math]::Min(110, (($e.Message -split "`r?`n")[0]).Length)))")
        $last = $e.TimeCreated
    }
    if ($group) { $group }
}

Add-TfxPro -Id 'sys-event-explain' -Cat $T -Refs '130' -Params @('EventId') -En 'Explain an event ID (ignore vs critical)' -He 'הסבר מספר אירוע (להתעלם או קריטי)' -Run {
    param($a)
    $db = @{
        '41' = 'CRITICAL - Kernel-Power: PC lost power or hung and was hard-reset. BugcheckCode 0 = power/PSU/hard reset; non-zero = BSOD.'; '6008' = 'IMPORTANT - previous shutdown was unexpected.'; '1001' = 'CRITICAL if BugCheck - a blue screen; read the stop code.'
        '7' = 'CRITICAL - bad block on disk. Back up now, check sto-smart.'; '51' = 'IMPORTANT - paging error on disk: cable/disk failing.'; '153' = 'IMPORTANT - disk I/O retried: cable, controller or dying disk.'; '129' = 'IMPORTANT - storage controller reset (storport): driver/firmware or disk.'; '157' = 'IMPORTANT - disk surprise-removed.'
        '4101' = 'IMPORTANT - display driver stopped responding and recovered (TDR).'; '10016' = 'IGNORE - DCOM permission noise, harmless.'; '10010' = 'Usually ignore - DCOM server did not register in time.'; '7000' = 'Check - a service failed to start.'; '7009' = 'Check - service start timeout.'; '7031' = 'Check - a service crashed and was restarted.'; '7034' = 'Check - a service terminated unexpectedly.'
        '1000' = 'App crash - see faulting module.'; '1002' = 'App hang.'; '1026' = '.NET app crashed.'; '17' = 'Hardware corrected error (WHEA) - see hw-whea.'; '18' = 'CRITICAL - fatal hardware error (WHEA).'; '19' = 'Corrected machine check (WHEA).'; '47' = 'Corrected memory error (RAM).'
        '20' = 'Windows Update failed to install.'; '43' = 'Windows Update install started.'; '19 ' = ''; '6005' = 'Info - event log started (boot).'; '6006' = 'Info - clean shutdown.'; '1074' = 'Info - planned restart and who asked.'
        '4625' = 'Security - failed logon (see sec-brute-force).'; '4624' = 'Security - successful logon.'; '4740' = 'Security - account locked out.'; '5719' = 'Domain controller not reachable at boot (network not ready).'; '1129' = 'Group Policy: no network connectivity to DC.'; '1058' = 'Group Policy could not read gpt.ini.'
        '36887' = 'Usually ignore - TLS fatal alert from a remote server.'; '36874' = 'Usually ignore - TLS cipher mismatch with some server.'; '10317' = 'NDIS miniport event - NIC driver.'; '27' = 'Network link disconnected.'; '32' = 'Network link connected.'; '55' = 'CRITICAL - NTFS file system corruption. Run sto-chkdsk-scan.'; '98' = 'Volume needs repair.'
        '219' = 'Driver failed to load at boot (Kernel-PnP).'; '56' = 'Application popup / hypervisor event.'; '37' = 'CPU speed limited by firmware (thermal/power).'; '86' = 'Thermal: CPU throttled by firmware.'; '13' = 'VSS service shut down idle - ignore.'; '8193' = 'VSS failed to create a restore point.'; '12289' = 'VSS error - see sto-vss.'
    }
    $id = "$($a.EventId)".Trim()
    if ($db[$id]) { "Event $id - $($db[$id])" } else { "Event ${id}: not in the built-in list. Recent examples on this PC:" }
    Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; Id = [int]$id } -MaxEvents 3 -ErrorAction SilentlyContinue | ForEach-Object { "--- $($_.TimeCreated) $($_.ProviderName)"; ($_.Message -split "`r?`n" | Select-Object -First 4) }
}

Add-TfxPro -Id 'sys-event-tail' -Cat $T -Refs '226' -Params @('Minutes') -En 'Events from the last minutes (live check while reproducing)' -He 'אירועים מהדקות האחרונות (בדיקה בזמן שחזור תקלה)' -Run {
    param($a)
    $m = if ($a.Minutes) { [int]$a.Minutes } else { 10 }
    foreach ($log in 'System', 'Application') { Get-WinEvent -FilterHashtable @{ LogName = $log; StartTime = (Get-Date).AddMinutes(-$m) } -MaxEvents 80 -ErrorAction SilentlyContinue | Where-Object Level -le 3 | Select-Object @{ n = 'Time'; e = { $_.TimeCreated.ToString('HH:mm:ss') } }, @{ n = 'Log'; e = { $log } }, Id, LevelDisplayName, ProviderName, @{ n = 'Message'; e = { ($_.Message -split "`r?`n")[0] } } }
}

Add-TfxPro -Id 'sys-boot-perf' -Cat $T -Refs '36' -En 'Boot performance (boot time, slow drivers, services, apps)' -He 'ביצועי אתחול (זמן אתחול, דרייברים, שירותים ותוכנות איטיים)' -Run {
    Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 5 -ErrorAction SilentlyContinue | ForEach-Object { $x = [xml]$_.ToXml(); $d = @{}; $x.Event.EventData.Data | ForEach-Object { $d[$_.Name] = $_.'#text' }; [PSCustomObject]@{ Boot = $_.TimeCreated; TotalSec = [math]::Round($d.BootTime / 1000, 1); MainPathSec = [math]::Round($d.MainPathBootTime / 1000, 1); PostBootSec = [math]::Round($d.BootPostBootTime / 1000, 1) } }
    'Things that slowed boot (events 101-110):'
    Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 101, 102, 103, 106, 109 } -MaxEvents 40 -ErrorAction SilentlyContinue | ForEach-Object { $x = [xml]$_.ToXml(); $d = @{}; $x.Event.EventData.Data | ForEach-Object { $d[$_.Name] = $_.'#text' }; [PSCustomObject]@{ Kind = @{ 101 = 'App'; 102 = 'Driver'; 103 = 'Service'; 106 = 'Background'; 109 = 'Device' }[$_.Id]; Name = "$($d.FriendlyName)$($d.Name)"; DelayMs = $d.DegradationTime; TotalMs = $d.TotalTime } } | Sort-Object { [int]$_.DelayMs } -Descending | Select-Object -First 20
}

Add-TfxPro -Id 'sys-reliability' -Cat $T -Refs '8' -En 'Reliability history (stability index and failures)' -He 'היסטוריית אמינות (מדד יציבות ותקלות)' -Run {
    Get-CimInstance Win32_ReliabilityStabilityMetrics -ErrorAction SilentlyContinue | Sort-Object TimeGenerated -Descending | Select-Object -First 7 @{ n = 'Day'; e = { $_.TimeGenerated } }, @{ n = 'Index'; e = { [math]::Round($_.SystemStabilityIndex, 2) } }
    Get-CimInstance Win32_ReliabilityRecords -ErrorAction SilentlyContinue | Where-Object { $_.TimeGenerated -gt (Get-Date).AddDays(-14) } | Group-Object SourceName, ProductName | Sort-Object Count -Descending | Select-Object -First 15 Count, Name
}

Add-TfxPro -Id 'sys-shell-reset' -Cat $T -Mode change -Refs '158,70,423' -En 'Soft reset Explorer, Start, taskbar and search host' -He 'איפוס רך של סייר, תפריט התחל, שורת משימות וחיפוש' -Plan 'Stop explorer, StartMenuExperienceHost, ShellExperienceHost, SearchHost, TextInputHost; start explorer again (open windows close)' -Run {
    'StartMenuExperienceHost', 'ShellExperienceHost', 'SearchHost', 'SearchApp', 'TextInputHost', 'explorer' | ForEach-Object { Get-Process $_ -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
    Start-Sleep 2; if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }; 'Shell restarted.'
}
Add-TfxPro -Id 'sys-shellex' -Cat $T -Refs '70,363' -En 'Right-click / preview extensions (non-Microsoft, slow menus)' -He 'הרחבות קליק ימני ותצוגה מקדימה (לא של Microsoft)' -Run {
    $paths = 'Registry::HKEY_CLASSES_ROOT\*\shellex\ContextMenuHandlers', 'Registry::HKEY_CLASSES_ROOT\Directory\shellex\ContextMenuHandlers', 'Registry::HKEY_CLASSES_ROOT\Directory\Background\shellex\ContextMenuHandlers', 'Registry::HKEY_CLASSES_ROOT\Drive\shellex\ContextMenuHandlers', 'Registry::HKEY_CLASSES_ROOT\Folder\shellex\ContextMenuHandlers'
    $blocked = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' -ErrorAction SilentlyContinue).PSObject.Properties.Name
    foreach ($p in $paths) { foreach ($h in Get-ChildItem $p -ErrorAction SilentlyContinue) {
        $clsid = (Get-ItemProperty $h.PSPath).'(default)'; if ($h.PSChildName -match '^\{') { $clsid = $h.PSChildName }
        $dll = if ($clsid) { (Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\CLSID\$clsid\InprocServer32" -ErrorAction SilentlyContinue).'(default)' }
        $dllx = if ($dll) { [Environment]::ExpandEnvironmentVariables($dll) }
        $sig = if ($dllx) { Get-TfxSigned $dllx } else { 'MISSING' }
        if ($sig -ne 'Microsoft') { [PSCustomObject]@{ Where = ($p -split '\\')[-3]; Name = $h.PSChildName; CLSID = $clsid; Signer = $sig; Blocked = ($blocked -contains $clsid); Dll = $dllx } }
    } }
}
Add-TfxPro -Id 'sys-shellex-block' -Cat $T -Mode change -Refs '70,363' -Params @('CLSID') -En 'Block one shell extension (fix freezing right-click)' -He 'חסימת הרחבת מעטפת (תיקון קליק ימני תקוע)' -Plan 'Add <CLSID> to HKLM\...\Shell Extensions\Blocked (undo: sys-shellex-unblock), restart Explorer' -Run { param($a); $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'; New-Item $k -Force | Out-Null; Set-ItemProperty $k -Name $a.CLSID -Value 'TechFlex'; Stop-Process -Name explorer -Force; 'Blocked; Explorer restarted.' }
Add-TfxPro -Id 'sys-shellex-unblock' -Cat $T -Mode change -Refs '70' -Params @('CLSID') -En 'Unblock a shell extension' -He 'ביטול חסימת הרחבת מעטפת' -Plan 'Remove <CLSID> from Shell Extensions\Blocked' -Run { param($a); Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' -Name $a.CLSID -ErrorAction SilentlyContinue; 'Unblocked.' }
Add-TfxPro -Id 'sys-preview-fix' -Cat $T -Mode change -Refs '363' -En 'Fix PDF/Office preview pane (prevhost crashes, blocked files)' -He 'תיקון חלונית תצוגה מקדימה של PDF/Office' -Plan "Kill prevhost.exe`r`nRe-register the Office/PDF preview handler AppIDs to run out of process (DisableLowILProcessIsolation=0)`r`nClear thumbcache" -Run {
    Get-Process prevhost -ErrorAction SilentlyContinue | Stop-Process -Force
    Get-ChildItem 'Registry::HKEY_CLASSES_ROOT\CLSID' -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty $_.PSPath -Name DisableLowILProcessIsolation -ErrorAction SilentlyContinue).DisableLowILProcessIsolation -eq 1 } | Select-Object -First 5 | ForEach-Object { "Note: $($_.PSChildName) runs without isolation" }
    Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db" -Force -ErrorAction SilentlyContinue
    "Mark-of-the-Web files never preview (Microsoft blocks them since 2023): use sec-motw-unblock on trusted ones."
}
Add-TfxPro -Id 'sys-icon-cache' -Cat $T -Mode change -Refs '158,172' -En 'Rebuild icon and thumbnail cache' -He 'בנייה מחדש של מטמון סמלים ותמונות ממוזערות' -Plan 'Stop Explorer, delete iconcache_*.db / thumbcache_*.db / IconCache.db, start Explorer' -Run {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue; Start-Sleep 1
    Remove-Item "$env:LOCALAPPDATA\IconCache.db", "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache_*.db", "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db" -Force -ErrorAction SilentlyContinue
    Start-Process explorer.exe; 'Rebuilt.'
}
Add-TfxPro -Id 'sys-tray-reset' -Cat $T -Mode change -Refs '172' -En 'Clear stale tray icons and notification flood' -He 'ניקוי סמלי מגש ישנים והצפת התראות' -Plan "Delete HKCU TrayNotify IconStreams / PastIconsStream`r`nRename %LOCALAPPDATA%\Microsoft\Windows\Notifications\wpndatabase.db (notification history)`r`nRestart Explorer and WpnUserService" -Run {
    $k = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\TrayNotify'; Remove-ItemProperty $k -Name IconStreams, PastIconsStream -ErrorAction SilentlyContinue
    Get-Service 'WpnUserService*' -ErrorAction SilentlyContinue | Stop-Service -Force -ErrorAction SilentlyContinue
    $db = "$env:LOCALAPPDATA\Microsoft\Windows\Notifications\wpndatabase.db"; if (Test-Path $db) { Rename-Item $db "wpndatabase.db.bak-$(Get-Date -Format yyyyMMddHHmm)" -ErrorAction SilentlyContinue }
    Get-Service 'WpnUserService*' -ErrorAction SilentlyContinue | Start-Service -ErrorAction SilentlyContinue
    Stop-Process -Name explorer -Force; 'Done.'
}
Add-TfxPro -Id 'sys-notifications' -Cat $T -Refs '172' -En 'Which apps send the most notifications' -He 'אילו תוכנות שולחות הכי הרבה התראות' -Run {
    Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings' -ErrorAction SilentlyContinue | ForEach-Object { $p = Get-ItemProperty $_.PSPath; [PSCustomObject]@{ App = $_.PSChildName; Enabled = ($p.Enabled -ne 0); ShowInCenter = ($p.ShowInActionCenter -ne 0) } } | Sort-Object Enabled -Descending | Select-Object -First 40
}

Add-TfxPro -Id 'sys-search' -Cat $T -Refs '71,423' -En 'Windows Search / indexer health' -He 'בריאות חיפוש Windows והאינדקס' -Run {
    Get-Service WSearch | Select-Object Name, Status, StartType
    $db = Get-ChildItem "$env:ProgramData\Microsoft\Search\Data\Applications\Windows" -Filter 'Windows.*' -ErrorAction SilentlyContinue
    $db | Select-Object Name, @{ n = 'MB'; e = { [math]::Round($_.Length / 1MB) } }
    "Items indexed: $(try { (New-Object -ComObject Microsoft.Search.Interop.CSearchManager -ErrorAction Stop).GetCatalog('SystemIndex').NumberOfItems() } catch { 'n/a' })"
    "Search box disabled by policy: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableSearch')  Web results off: $(Get-TfxRegValue 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions')"
    Get-TfxEvents -Log Application -Provider 'Microsoft-Windows-Search' -Days 7 -Max 8 -Level 2
}
Add-TfxPro -Id 'sys-search-rebuild' -Cat $T -Mode change -Refs '71,423' -En 'Rebuild the search index' -He 'בנייה מחדש של אינדקס החיפוש' -Plan "Stop WSearch`r`nSetupCompletedSuccessfully = 0 (forces rebuild)`r`nDelete Windows.edb / Windows.db`r`nStart WSearch (indexing takes hours)" -Run {
    Stop-Service WSearch -Force
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Search' SetupCompletedSuccessfully 0 -ErrorAction SilentlyContinue
    Remove-Item "$env:ProgramData\Microsoft\Search\Data\Applications\Windows\Windows.edb", "$env:ProgramData\Microsoft\Search\Data\Applications\Windows\Windows.db" -Force -ErrorAction SilentlyContinue
    Set-Service WSearch -StartupType Automatic; Start-Service WSearch; 'Index rebuild started.'
}
Add-TfxPro -Id 'sys-start-reregister' -Cat $T -Mode change -Refs '185,423' -En 'Re-register Start menu, Settings and shell apps' -He 'רישום מחדש של תפריט התחל, הגדרות ואפליקציות מעטפת' -Plan 'Add-AppxPackage -Register for Microsoft.Windows.StartMenuExperienceHost, ShellExperienceHost, Windows.Search/Client.CBS, SecHealthUI, immersivecontrolpanel (Settings); restart Explorer' -Run {
    foreach ($n in 'Microsoft.Windows.StartMenuExperienceHost', 'Microsoft.Windows.ShellExperienceHost', 'MicrosoftWindows.Client.CBS', 'Microsoft.Windows.Search', 'windows.immersivecontrolpanel', 'Microsoft.Windows.SecHealthUI', 'Microsoft.UI.Xaml.CBS') {
        Get-AppxPackage -AllUsers -Name $n -ErrorAction SilentlyContinue | ForEach-Object { try { Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppxManifest.xml" -ErrorAction Stop; "$n OK" } catch { "${n}: $($_.Exception.Message.Split("`n")[0])" } }
    }
    Stop-Process -Name explorer -Force; 'Done.'
}
Add-TfxPro -Id 'sys-lockscreen-reset' -Cat $T -Mode change -Refs '403' -En 'Fix frozen lock screen / Spotlight images' -He 'תיקון מסך נעילה תקוע ותמונות Spotlight' -Plan "Clear ContentDeliveryManager LocalState\Assets and Settings`r`nRe-register Microsoft.Windows.ContentDeliveryManager" -Run {
    $p = Get-ChildItem "$env:LOCALAPPDATA\Packages\Microsoft.Windows.ContentDeliveryManager_*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p) { Remove-Item "$($p.FullName)\LocalState\Assets\*", "$($p.FullName)\Settings\*" -Force -Recurse -ErrorAction SilentlyContinue }
    Get-AppxPackage -AllUsers Microsoft.Windows.ContentDeliveryManager | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppxManifest.xml" -ErrorAction SilentlyContinue }
    'Done. Pick Spotlight again in Settings > Personalization > Lock screen.'
}
Add-TfxPro -Id 'sys-store' -Cat $T -Refs '72,440' -En 'Microsoft Store, App Installer and AppX dependencies' -He 'Microsoft Store, ‏App Installer ותלויות AppX' -Run {
    foreach ($n in 'Microsoft.WindowsStore', 'Microsoft.DesktopAppInstaller', 'Microsoft.VCLibs.140.00', 'Microsoft.VCLibs.140.00.UWPDesktop', 'Microsoft.UI.Xaml.2.8', 'Microsoft.NET.Native.Framework.2.2', 'Microsoft.NET.Native.Runtime.2.2', 'Microsoft.StorePurchaseApp', 'Microsoft.WindowsAppRuntime.1.5') { $p = Get-AppxPackage -Name $n -ErrorAction SilentlyContinue | Sort-Object Version -Descending | Select-Object -First 1; [PSCustomObject]@{ Package = $n; Version = $p.Version; Status = if ($p) { $p.Status } else { 'MISSING' } } }
    Get-Service ClipSVC, AppXSvc, InstallService, wuauserv -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    'Recent AppX deployment errors:'; Get-TfxEvents -Log 'Microsoft-Windows-AppXDeploymentServer/Operational' -Days 3 -Max 8 -Level 2
}
Add-TfxPro -Id 'sys-store-reset' -Cat $T -Mode change -Refs '72,440' -En 'Reset Microsoft Store and re-register it' -He 'איפוס Microsoft Store ורישום מחדש' -Plan "wsreset.exe -i (silent)`r`nRe-register Microsoft.WindowsStore and DesktopAppInstaller for all users" -Run {
    Start-Process wsreset.exe -ArgumentList '-i' -Wait -WindowStyle Hidden -ErrorAction SilentlyContinue
    foreach ($n in 'Microsoft.WindowsStore', 'Microsoft.DesktopAppInstaller') { Get-AppxPackage -AllUsers $n | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppxManifest.xml" -ErrorAction SilentlyContinue; "$n re-registered" } }
}
Add-TfxPro -Id 'sys-codecs' -Cat $T -Refs '72' -En 'Media codecs (HEVC, HEIF, AV1, WebP) and Photos/Media Player' -He 'קודקים (HEVC, HEIF, AV1, WebP) ותמונות/נגן מדיה' -Run {
    foreach ($n in 'Microsoft.HEVCVideoExtension', 'Microsoft.HEVCVideoExtensions', 'Microsoft.HEIFImageExtension', 'Microsoft.AV1VideoExtension', 'Microsoft.VP9VideoExtensions', 'Microsoft.WebpImageExtension', 'Microsoft.RawImageExtension', 'Microsoft.MPEG2VideoExtension', 'Microsoft.Windows.Photos', 'Microsoft.ZuneMusic', 'Microsoft.ZuneVideo') { [PSCustomObject]@{ Package = $n; Installed = [bool](Get-AppxPackage -Name $n -ErrorAction SilentlyContinue) } }
    'Missing ones: winget install 9N4WGH0Z6VHQ (HEVC from device maker), 9PMMSR1CGPWG (HEIF), 9MVZQVXJBQ9V (AV1).'
}

Add-TfxPro -Id 'sys-assoc' -Cat $T -Refs '84,410' -En 'Broken file associations (.exe, .lnk, .bat, .ps1, .reg)' -He 'שיוכי קבצים שבורים (‏exe, lnk, bat, ps1, reg)' -Run {
    $good = @{ '.exe' = 'exefile'; '.lnk' = 'lnkfile'; '.bat' = 'batfile'; '.cmd' = 'cmdfile'; '.reg' = 'regfile'; '.msi' = 'Msi.Package'; '.com' = 'comfile'; '.ps1' = 'Microsoft.PowerShellScript.1' }
    foreach ($e in $good.Keys) { $v = (Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\$e" -ErrorAction SilentlyContinue).'(default)'; $uc = Test-Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\$e\UserChoice"; [PSCustomObject]@{ Ext = $e; Class = $v; Expected = $good[$e]; UserOverride = $uc; OK = ($v -eq $good[$e] -and -not ($uc -and $e -in '.exe', '.lnk')) } }
    'Default browser / PDF (UserChoice):'
    foreach ($p in 'http', 'https') { [PSCustomObject]@{ Ext = $p; Class = (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\$p\UserChoice" -ErrorAction SilentlyContinue).ProgId } }
    foreach ($e in '.pdf', '.htm', '.html') { [PSCustomObject]@{ Ext = $e; Class = (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\$e\UserChoice" -ErrorAction SilentlyContinue).ProgId } }
}
Add-TfxPro -Id 'sys-assoc-fix' -Cat $T -Mode change -Refs '84' -En 'Restore .exe/.lnk/.bat/.cmd/.reg/.msi associations' -He 'שחזור שיוכים של exe/lnk/bat/cmd/reg/msi' -Plan "HKCR\.exe=exefile, .lnk=lnkfile, .bat=batfile, .cmd=cmdfile, .reg=regfile, .msi=Msi.Package, .com=comfile`r`nDelete HKCU FileExts\<ext>\UserChoice and OpenWithList/OpenWithProgids for those extensions" -Run {
    $good = @{ '.exe' = 'exefile'; '.lnk' = 'lnkfile'; '.bat' = 'batfile'; '.cmd' = 'cmdfile'; '.reg' = 'regfile'; '.msi' = 'Msi.Package'; '.com' = 'comfile' }
    foreach ($e in $good.Keys) { Set-ItemProperty "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\$e" '(default)' $good[$e]; Remove-Item "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\$e" -Recurse -Force -ErrorAction SilentlyContinue; Remove-Item "HKCU:\Software\Classes\$e" -Recurse -Force -ErrorAction SilentlyContinue }
    'Restored. Sign out and in.'
}
Add-TfxPro -Id 'sys-userchoice-reset' -Cat $T -Mode change -Refs '410' -Params @('Extension') -En 'Reset a stuck default app (UserChoice hash lock)' -He 'איפוס אפליקציית ברירת מחדל תקועה (נעילת UserChoice)' -Plan 'Delete HKCU FileExts\<Extension>\UserChoice (or UrlAssociations\<http|https>\UserChoice), then open Settings > Default apps to choose again' -Run {
    param($a)
    $e = "$($a.Extension)"; $k = if ($e -in 'http', 'https', 'mailto') { "HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\$e\UserChoice" } else { "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\$(if ($e.StartsWith('.')) { $e } else { ".$e" })\UserChoice" }
    Invoke-TfxNative reg "delete `"$($k -replace '^HKCU:', 'HKCU')`" /f" | Out-Null; Start-Process 'ms-settings:defaultapps'; "Cleared $k - choose the app in Settings."
}

Add-TfxPro -Id 'sys-fonts' -Cat $T -Refs '84,156' -En 'Fonts: broken registrations, font cache, ClearType' -He 'גופנים: רישומים שבורים, מטמון גופנים, ClearType' -Run {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'; $p = Get-ItemProperty $k
    $broken = $p.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | Where-Object { $f = $_.Value; $full = if ([IO.Path]::IsPathRooted($f)) { $f } else { Join-Path "$env:SystemRoot\Fonts" $f }; -not (Test-Path $full) } | Select-Object Name, Value
    "Registered fonts: $(@($p.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' }).Count), pointing to missing files: $(@($broken).Count)"; $broken | Select-Object -First 15
    Get-Service FontCache, FontCache3.0.0.0 -ErrorAction SilentlyContinue | Select-Object Name, Status
    "ClearType (FontSmoothingType 2 = on): $(Get-TfxRegValue 'HKCU:\Control Panel\Desktop' 'FontSmoothingType')"
}
Add-TfxPro -Id 'sys-fontcache-reset' -Cat $T -Mode change -Refs '84,156' -En 'Rebuild font cache and turn ClearType on' -He 'בנייה מחדש של מטמון גופנים והפעלת ClearType' -Plan "Stop FontCache, delete %WinDir%\ServiceProfiles\LocalService\AppData\Local\FontCache\* and FNTCACHE.DAT, start FontCache`r`nFontSmoothing=2, FontSmoothingType=2 for this user" -Run {
    Stop-Service FontCache -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:SystemRoot\ServiceProfiles\LocalService\AppData\Local\FontCache\*" -Force -Recurse -ErrorAction SilentlyContinue; Remove-Item "$env:SystemRoot\System32\FNTCACHE.DAT" -Force -ErrorAction SilentlyContinue
    Start-Service FontCache -ErrorAction SilentlyContinue
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' FontSmoothing '2'; Set-ItemProperty 'HKCU:\Control Panel\Desktop' FontSmoothingType 2 -Type DWord
    'Done. Reboot. Fine-tune with cttune.exe.'
}

# Pro catalog: Windows Update, licensing, upgrades
$T = 'updates'

Add-TfxPro -Id 'upd-errors' -Cat $T -Refs '284,232' -En 'Windows Update / upgrade error decoder (last failures + setuperr.log)' -He 'פענוח שגיאות Windows Update ושדרוג (כולל setuperr.log)' -Run {
    $known = @{ '0x80070643' = 'Install failed - often WinRE partition too small (sto-winre-resize) or .NET'; '0x800f0922' = 'Not enough space on System Reserved / VPN blocking / .NET'; '0x80073712' = 'Component store damaged - sto-dism-source'; '0x800f081f' = 'Source files missing - DISM with ISO'; '0x8024402c' = 'Cannot reach update server (proxy / dead WSUS - upd-wsus-orphan)'; '0x80244022' = 'Update server returned 503 (WSUS)'; '0x8024a105' = 'Update agent busy - upd-reset-deep'; '0x80070005' = 'Access denied - permissions/AV'; '0x8007000d' = 'Corrupt update data - upd-reset-deep'; '0x80240034' = 'Download failed'; '0x80070020' = 'File in use - AV or another installer'; '0xc1900101' = 'Driver blocked the upgrade - see setupapi / drivers rolled back'; '0xc1900208' = 'Incompatible app blocks upgrade'; '0xc1900200' = 'PC does not meet requirements'; '0xc1900104' = 'EFI partition full - sto-esp-fonts'; '0x80070070' = 'Disk full'; '0xc1900223' = 'Download problem / DNS blocking'; '0x8024200b' = 'Update data corrupt'; '0x80240fff' = 'Products/categories issue (WSUS)'; '0x8007371b' = 'Component store transaction failed - DISM'; '0x800705b4' = 'Timeout - Defender update / network' }
    'Recent failures:'
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WindowsUpdateClient'; Id = 20 } -MaxEvents 10 -ErrorAction SilentlyContinue | ForEach-Object { $m = $_.Message; $c = ([regex]::Match($m, '0x[0-9A-Fa-f]{8}')).Value.ToLower(); [PSCustomObject]@{ Time = $_.TimeCreated; Code = $c; Meaning = $known[$c]; Update = ([regex]::Match($m, ':\s*(.+?)\.?\s*$', 'Multiline').Groups[1].Value) } }
    $se = 'C:\$WINDOWS.~BT\Sources\Panther\setuperr.log', "$env:SystemRoot\Panther\setuperr.log", 'C:\$WINDOWS.~BT\Sources\Rollback\setuperr.log' | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($se) { "Upgrade log ($se), last errors:"; Get-Content $se -Tail 400 | Where-Object { $_ -match 'Error|0x[0-9a-f]{8}' } | Select-Object -Last 15 }
    $sa = 'C:\$WINDOWS.~BT\Sources\Panther\CompatData*.xml'; Get-ChildItem $sa -ErrorAction SilentlyContinue | Select-Object -Last 1 | ForEach-Object { 'Upgrade blockers (CompatData):'; Select-String -Path $_.FullName -Pattern 'BlockingType="Hard"' -Context 0, 1 | Select-Object -First 10 | ForEach-Object { $_.Line.Trim() } }
}
Add-TfxPro -Id 'upd-history' -Cat $T -Refs '232' -En 'Update history (KBs installed, dates, failures)' -He 'היסטוריית עדכונים (KB, תאריכים, כשלונות)' -Run {
    $s = New-Object -ComObject Microsoft.Update.Session; $h = $s.CreateUpdateSearcher(); $n = $h.GetTotalHistoryCount()
    $h.QueryHistory(0, [math]::Min(40, $n)) | Where-Object Title | ForEach-Object { [PSCustomObject]@{ Date = $_.Date.ToLocalTime(); Result = @{ 1 = 'InProgress'; 2 = 'OK'; 3 = 'OK (errors)'; 4 = 'FAILED'; 5 = 'Aborted' }[[int]$_.ResultCode]; HResult = if ($_.HResult) { '0x{0:X8}' -f $_.HResult } else { '' }; Title = $_.Title } }
}
Add-TfxPro -Id 'upd-uninstall-kb' -Cat $T -Mode change -Refs '232,122' -Params @('KB') -En 'Uninstall an update by KB number' -He 'הסרת עדכון לפי מספר KB' -Plan "Find package for KB<KB> with DISM /Get-Packages`r`nDISM /Online /Remove-Package /PackageName:<pkg> /NoRestart (wusa fallback)`r`nRestart afterwards. Hide it later with upd-hide." -Run {
    param($a)
    $kb = ($a.KB -replace '\D', '')
    $pkg = (Invoke-TfxNative dism '/Online /Get-Packages /Format:Table' 300) -split "`r?`n" | Where-Object { $_ -match "KB$kb" -or $_ -match 'RollupFix' } | ForEach-Object { ($_ -split '\|')[0].Trim() } | Where-Object { $_ } | Select-Object -First 1
    if ($pkg -and ($pkg -match "KB$kb" -or (Get-HotFix -Id "KB$kb" -ErrorAction SilentlyContinue))) { Invoke-TfxNative dism "/Online /Remove-Package /PackageName:$pkg /NoRestart" 1800 }
    else { Invoke-TfxNative wusa "/uninstall /kb:$kb /quiet /norestart" 1800; "wusa exit (3010 = restart needed)" }
}
Add-TfxPro -Id 'upd-hide' -Cat $T -Mode change -Refs '232' -Params @('KB') -En 'Hide an update so it does not reinstall' -He 'הסתרת עדכון כדי שלא יותקן שוב' -Plan 'Search pending updates via Microsoft.Update.Session; set IsHidden=true on the one with KB<KB>' -Run { param($a); $kb = ($a.KB -replace '\D', ''); $s = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher(); $r = $s.Search('IsInstalled=0'); $n = 0; foreach ($u in $r.Updates) { if ($u.KBArticleIDs -contains $kb) { $u.IsHidden = $true; $n++; "Hidden: $($u.Title)" } }; if (-not $n) { "KB$kb is not offered right now." } }
Add-TfxPro -Id 'upd-recent-drivers' -Cat $T -Refs '122' -En 'Drivers installed in the last 30 days (rollback candidates)' -He 'דרייברים שהותקנו ב-30 הימים האחרונים (מועמדים להחזרה)' -Run {
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-UserPnp'; Id = 20001, 20003 ; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 60 -ErrorAction SilentlyContinue | ForEach-Object { [PSCustomObject]@{ Time = $_.TimeCreated; Event = (($_.Message -split "`r?`n")[0]).Substring(0, [math]::Min(140, (($_.Message -split "`r?`n")[0]).Length)) } }
    Get-WindowsDriver -Online -ErrorAction SilentlyContinue | Where-Object { $_.Date -gt (Get-Date).AddDays(-30) } | Select-Object Driver, ProviderName, ClassName, Version, Date
}
Add-TfxPro -Id 'upd-driver-rollback' -Cat $T -Mode change -Refs '122' -Params @('PublishedName') -En 'Roll back a recent driver (remove oemNN.inf package)' -He 'החזרת דרייבר אחרון (הסרת חבילת oemNN.inf)' -Plan "pnputil /delete-driver <PublishedName> /uninstall /force (Windows falls back to the previous driver in DriverStore)`r`nThen pnputil /scan-devices. Block it with upd-block-driver-updates if Windows Update brings it back." -Run { param($a); Invoke-TfxNative pnputil "/delete-driver $($a.PublishedName) /uninstall /force" 300; Invoke-TfxNative pnputil '/scan-devices' }
Add-TfxPro -Id 'upd-block-driver-updates' -Cat $T -Mode change -Refs '122,133' -En 'Stop Windows Update from installing drivers' -He 'מניעת התקנת דרייברים מ-Windows Update' -Plan 'Policy ExcludeWUDriversInQualityUpdate = 1; SearchOrderConfig = 0' -Run { $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; New-Item $k -Force | Out-Null; Set-ItemProperty $k ExcludeWUDriversInQualityUpdate 1 -Type DWord; Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' SearchOrderConfig 0 -Type DWord; 'Done.' }

Add-TfxPro -Id 'upd-ring' -Cat $T -Refs '133' -En 'Update policy: target version, deferrals, paused, WSUS' -He 'מדיניות עדכונים: גרסת יעד, דחיות, השהיה, ‏WSUS' -Run {
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    Get-TfxRegReport @(@{ Path = $k; Name = 'TargetReleaseVersion' }, @{ Path = $k; Name = 'TargetReleaseVersionInfo' }, @{ Path = $k; Name = 'ProductVersion' }, @{ Path = $k; Name = 'DeferFeatureUpdatesPeriodInDays' }, @{ Path = $k; Name = 'DeferQualityUpdatesPeriodInDays' }, @{ Path = $k; Name = 'WUServer' }, @{ Path = "$k\AU"; Name = 'UseWUServer' }, @{ Path = "$k\AU"; Name = 'NoAutoUpdate' }, @{ Path = $k; Name = 'DisableWindowsUpdateAccess' }, @{ Path = $k; Name = 'DoNotConnectToWindowsUpdateInternetLocations' })
    $u = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; "Paused until: $(Get-TfxRegValue $u 'PauseUpdatesExpiryTime')  Active hours: $(Get-TfxRegValue $u 'ActiveHoursStart')-$(Get-TfxRegValue $u 'ActiveHoursEnd')"
    "This PC: $((Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion')) build $((Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'CurrentBuild')).$((Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'UBR'))"
}
Add-TfxPro -Id 'upd-ring-pin' -Cat $T -Mode change -Refs '133' -Params @('Product', 'Version') -En 'Pin feature version (e.g. Windows 11 24H2) - stay until changed' -He 'נעילת גרסה (למשל Windows 11 24H2) עד שינוי' -Plan "Policy TargetReleaseVersion=1, ProductVersion=<Product: 'Windows 11'>, TargetReleaseVersionInfo=<Version: 24H2>" -Run {
    param($a)
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; New-Item $k -Force | Out-Null
    Set-ItemProperty $k TargetReleaseVersion 1 -Type DWord; Set-ItemProperty $k ProductVersion $(if ($a.Product) { $a.Product } else { 'Windows 11' }); Set-ItemProperty $k TargetReleaseVersionInfo $(if ($a.Version) { $a.Version } else { (Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion') })
    "Pinned to $((Get-ItemProperty $k).ProductVersion) $((Get-ItemProperty $k).TargetReleaseVersionInfo)."
}
Add-TfxPro -Id 'upd-ring-clear' -Cat $T -Mode change -Refs '133,389' -En 'Remove update pins, pauses and blocking policies (back to normal)' -He 'הסרת נעילות, השהיות וחסימות עדכון (חזרה לרגיל)' -Plan "Export HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate to TechFlex-Reports, then delete it`r`nClear Pause* values in UX\Settings`r`nRestart wuauserv" -Run {
    Invoke-TfxNative reg "export `"HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`" `"$(Get-TfxReportDir)\wu-policy-$(Get-Date -Format yyyyMMdd-HHmm).reg`" /y" | Out-Null
    Remove-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Recurse -Force -ErrorAction SilentlyContinue
    $u = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; foreach ($n in 'PauseUpdatesExpiryTime', 'PauseFeatureUpdatesStartTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesStartTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesStartTime') { Remove-ItemProperty $u -Name $n -ErrorAction SilentlyContinue }
    Restart-Service wuauserv -Force -ErrorAction SilentlyContinue; 'Cleared.'
}
Add-TfxPro -Id 'upd-reset-deep' -Cat $T -Mode change -Refs '243,389,452' -En 'Deep Windows Update reset (BITS queue, catroot2, SoftwareDistribution, DLLs)' -He 'איפוס עמוק של Windows Update (תור BITS, ‏catroot2, ‏SoftwareDistribution)' -Plan "Stop wuauserv, bits, cryptsvc, msiserver, usosvc, dosvc`r`nDelete %ALLUSERSPROFILE%\Microsoft\Network\Downloader\qmgr*.dat (BITS queue)`r`nRename SoftwareDistribution and System32\catroot2 to *.tfxold`r`nReset BITS/wuauserv security descriptors to default, re-register WU DLLs, netsh winsock reset is NOT done`r`nStart services" -Run {
    $svc = 'wuauserv', 'bits', 'cryptsvc', 'msiserver', 'usosvc', 'dosvc'; foreach ($s in $svc) { Stop-Service $s -Force -ErrorAction SilentlyContinue }
    Remove-Item "$env:ALLUSERSPROFILE\Microsoft\Network\Downloader\qmgr*.dat" -Force -ErrorAction SilentlyContinue
    $st = Get-Date -Format yyyyMMddHHmm
    foreach ($p in "$env:SystemRoot\SoftwareDistribution", "$env:SystemRoot\System32\catroot2") { if (Test-Path $p) { Rename-Item $p "$(Split-Path $p -Leaf).tfxold-$st" -ErrorAction SilentlyContinue; "Renamed $p" } }
    Invoke-TfxNative sc.exe 'sdset bits D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWLOCRRC;;;AU)(A;;CCLCSWRPWPDTLOCRRC;;;PU)' | Out-Null
    Invoke-TfxNative sc.exe 'sdset wuauserv D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWLOCRRC;;;AU)(A;;CCLCSWRPWPDTLOCRRC;;;PU)' | Out-Null
    foreach ($d in 'atl.dll', 'urlmon.dll', 'mshtml.dll', 'wuapi.dll', 'wuaueng.dll', 'wups.dll', 'wups2.dll', 'wuwebv.dll', 'wucltux.dll', 'msxml3.dll', 'msxml6.dll', 'qmgr.dll', 'qmgrprxy.dll', 'wudriver.dll') { $f = "$env:SystemRoot\System32\$d"; if (Test-Path $f) { Start-Process regsvr32.exe "/s $f" -Wait -WindowStyle Hidden } }
    foreach ($s in 'cryptsvc', 'bits', 'wuauserv', 'usosvc', 'dosvc') { Start-Service $s -ErrorAction SilentlyContinue }
    'Reset done. Check for updates again.'
}
Add-TfxPro -Id 'upd-wsus-orphan' -Cat $T -Refs '260' -En 'Dead WSUS server check (0x8024402c on home/ex-company PCs)' -He 'בדיקת שרת WSUS מת (0x8024402c)' -Run {
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; $s = Get-TfxRegValue $k 'WUServer'
    if (-not $s) { 'No WSUS configured.'; return }
    $u = [uri]$s; "WSUS: $s  UseWUServer=$(Get-TfxRegValue "$k\AU" 'UseWUServer')"
    "Reachable: $(Test-TfxPort $u.Host $u.Port 2000)  Domain-joined: $((Get-CimInstance Win32_ComputerSystem).PartOfDomain)"
}
Add-TfxPro -Id 'upd-wsus-remove' -Cat $T -Mode change -Refs '260' -En 'Remove leftover WSUS settings (use Microsoft Update directly)' -He 'הסרת הגדרות WSUS שנשארו (עדכון ישיר מ-Microsoft)' -Plan 'Back up and delete WUServer, WUStatusServer, UpdateServiceUrlAlternate, AU\UseWUServer; restart wuauserv. On a domain PC Group Policy will put them back.' -Run {
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    Invoke-TfxNative reg "export `"HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`" `"$(Get-TfxReportDir)\wsus-backup.reg`" /y" | Out-Null
    Remove-ItemProperty $k -Name WUServer, WUStatusServer, UpdateServiceUrlAlternate, DoNotConnectToWindowsUpdateInternetLocations -ErrorAction SilentlyContinue
    Remove-ItemProperty "$k\AU" -Name UseWUServer -ErrorAction SilentlyContinue
    Restart-Service wuauserv -Force; 'Removed.'
}
Add-TfxPro -Id 'upd-susclientid' -Cat $T -Refs '348' -En 'WSUS client ID (duplicates on cloned PCs)' -He 'מזהה לקוח WSUS (כפול במחשבים משוכפלים)' -Run { "SusClientId: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate' 'SusClientId')"; 'Compare between PCs: identical IDs show as one machine in WSUS.' }
Add-TfxPro -Id 'upd-susclientid-reset' -Cat $T -Mode change -Refs '348' -En 'Reset WSUS client ID (cloned PC)' -He 'איפוס מזהה לקוח WSUS (מחשב משוכפל)' -Plan 'Stop wuauserv; delete SusClientId, SusClientIdValidation, PingID, AccountDomainSid; start; wuauclt /resetauthorization /detectnow + usoclient StartScan' -Run {
    Stop-Service wuauserv -Force; $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate'; Remove-ItemProperty $k -Name SusClientId, SusClientIdValidation, PingID, AccountDomainSid -ErrorAction SilentlyContinue
    Start-Service wuauserv; Invoke-TfxNative wuauclt '/resetauthorization /detectnow' | Out-Null; Invoke-TfxNative usoclient 'StartScan' | Out-Null; "New ID: $(Get-TfxRegValue $k 'SusClientId')"
}
Add-TfxPro -Id 'upd-scan-now' -Cat $T -Mode change -Refs '133' -En 'Check for updates now (background)' -He 'בדיקת עדכונים עכשיו (ברקע)' -Plan 'UsoClient StartInteractiveScan' -Run { Invoke-TfxNative usoclient 'StartInteractiveScan'; Start-Process 'ms-settings:windowsupdate'; 'Scan started.' }

Add-TfxPro -Id 'upd-do' -Cat $T -Refs '147,315' -En 'Delivery Optimization: mode, cache, peers, bandwidth' -He 'אופטימיזציית מסירה: מצב, מטמון, עמיתים, רוחב פס' -Run {
    Get-DeliveryOptimizationStatus -ErrorAction SilentlyContinue | Select-Object -First 10 FileId, Status, BytesFromPeers, BytesFromHttp, BytesFromLanPeers, @{ n = 'SizeMB'; e = { [math]::Round($_.FileSize / 1MB) } }
    Get-DeliveryOptimizationPerfSnap -ErrorAction SilentlyContinue | Select-Object FilesDownloaded, @{ n = 'CacheGB'; e = { [math]::Round($_.CacheSizeBytes / 1GB, 2) } }, @{ n = 'FromPeers%'; e = { if ($_.TotalBytesDownloaded) { [math]::Round(100 * $_.TotalBytesDownloadedFromPeers / $_.TotalBytesDownloaded) } } }, DownloadMode
    "DODownloadMode policy: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode')  (0 HTTP only, 1 LAN, 2 group, 3 internet, 99 bypass)"
    "Background bandwidth cap: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DOMaxBackgroundDownloadBandwidth') KB/s"
}
Add-TfxPro -Id 'upd-do-cap' -Cat $T -Mode change -Refs '147,315' -Params @('Percent') -En 'Cap update downloads (remote session saver) and LAN-only peers' -He 'הגבלת הורדות עדכונים (לחיבור מרוחק) ועמיתים ברשת בלבד' -Plan 'Policy DODownloadMode=1 (LAN peers only), DOPercentageMaxBackgroundBandwidth=<Percent default 20>, DOPercentageMaxForegroundBandwidth=<Percent>. Undo: upd-do-uncap' -Run { param($a); $p = if ($a.Percent) { [int]$a.Percent } else { 20 }; $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; New-Item $k -Force | Out-Null; Set-ItemProperty $k DODownloadMode 1 -Type DWord; Set-ItemProperty $k DOPercentageMaxBackgroundBandwidth $p -Type DWord; Set-ItemProperty $k DOPercentageMaxForegroundBandwidth $p -Type DWord; Restart-Service DoSvc -Force -ErrorAction SilentlyContinue; "Capped at $p%." }
Add-TfxPro -Id 'upd-do-uncap' -Cat $T -Mode change -Refs '147' -En 'Remove Delivery Optimization caps' -He 'הסרת הגבלות אופטימיזציית מסירה' -Plan 'Delete HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' -Run { Remove-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' -Recurse -Force -ErrorAction SilentlyContinue; Restart-Service DoSvc -Force -ErrorAction SilentlyContinue; 'Removed.' }
Add-TfxPro -Id 'upd-bits-throttle' -Cat $T -Mode change -Refs '147' -Params @('Kbps') -En 'Throttle BITS (all background downloads) during work hours' -He 'הגבלת BITS (כל ההורדות ברקע) בשעות עבודה' -Plan 'Policy BITS EnableBITSMaxBandwidth=1, MaxTransferRateOnSchedule=<Kbps default 1000>, schedule 08:00-18:00' -Run { param($a); $r = if ($a.Kbps) { [int]$a.Kbps } else { 1000 }; $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\BITS'; New-Item $k -Force | Out-Null; Set-ItemProperty $k EnableBITSMaxBandwidth 1 -Type DWord; Set-ItemProperty $k MaxTransferRateOnSchedule $r -Type DWord; Set-ItemProperty $k MaxBandwidthValidFrom 8 -Type DWord; Set-ItemProperty $k MaxBandwidthValidTo 18 -Type DWord; Set-ItemProperty $k UseSystemMaximum 1 -Type DWord; "BITS limited to $r Kbps 08-18." }

Add-TfxPro -Id 'lic-status' -Cat $T -Refs '49,427' -En 'Windows activation and license status (keys masked)' -He 'מצב הפעלה ורישיון Windows (מפתחות מוסתרים)' -Run {
    Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue | Where-Object { $_.ApplicationID -eq '55c92734-d682-4d71-983e-d6ec3f16059f' -or $_.Name -match 'Office' } | ForEach-Object { [PSCustomObject]@{ Product = $_.Name; Channel = ($_.ProductKeyChannel); Status = @('Unlicensed', 'Licensed', 'OOB grace', 'OOT grace', 'Non-genuine grace', 'Notification', 'Extended grace')[[int]$_.LicenseStatus]; KeyEnd = "*****-$($_.PartialProductKey)"; KMS = "$($_.KeyManagementServiceMachine)$($_.DiscoveredKeyManagementServiceMachineName)"; GraceMin = $_.GracePeriodRemaining } }
    $oa3 = (Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKey
    "Firmware (OA3) key: $(if ($oa3) { "present, ends ...$($oa3.Substring($oa3.Length - 5))  edition: $((Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKeyDescription)" } else { 'none' })"
    "Edition: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'EditionID')"
    "Licensing errors: $(((Get-TfxEvents -Log Application -Provider 'Microsoft-Windows-Security-SPP' -Days 14 -Max 3 -Level 2) | Out-String).Trim())"
}
Add-TfxPro -Id 'lic-error' -Cat $T -Refs '427,49' -Params @('Code') -En 'Explain an activation error code' -He 'הסבר קוד שגיאת הפעלה' -Run {
    param($a)
    $db = @{ '0xc004f074' = 'KMS server not reachable - wrong/old KMS host (lic-kms-clear) or need a retail key'; '0xc004c003' = 'Key blocked by Microsoft'; '0xc004f050' = 'Invalid product key'; '0x803f7001' = 'No license found for this hardware - enter a key or link the Microsoft account'; '0xc004c008' = 'Key used on too many PCs'; '0x8007232b' = 'DNS name does not exist - KMS record missing (enterprise key on home PC)'; '0xc004f069' = 'Edition does not match the key'; '0xc004e016' = 'Wrong key channel (MAK vs retail)'; '0x80072f8f' = 'Clock or TLS problem - fix time (net-time-resync)'; '0xc004f213' = 'No product key on this hardware (motherboard changed)'; '0x87e10bc6' = 'Licensing server busy / services disabled' }
    $c = "$($a.Code)".ToLower(); if ($db[$c]) { "$c - $($db[$c])" } else { Invoke-TfxNative certutil "-error $c" }
}
Add-TfxPro -Id 'lic-kms-clear' -Cat $T -Mode change -Refs '215,49' -En 'Clear KMS host / leftover activators and re-activate' -He 'ניקוי שרת KMS / מפעילים לא חוקיים והפעלה מחדש' -Plan "slmgr /ckms (clear KMS host), /ckhc`r`nRemove known KMS activator tasks/services (AutoKMS, KMSAuto, KMS-R@1n) and hosts-file KMS entries`r`nIf a firmware OA3 key exists: slmgr /ipk <OA3 key>`r`nslmgr /ato" -Run {
    $sl = "$env:SystemRoot\System32\slmgr.vbs"
    Invoke-TfxNative cscript "//nologo $sl /ckms"; Invoke-TfxNative cscript "//nologo $sl /ckhc"
    Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object TaskName -match 'AutoKMS|KMSAuto|KMS_VL|AutoPico|KMSpico|R@1n' | ForEach-Object { Unregister-ScheduledTask -TaskName $_.TaskName -TaskPath $_.TaskPath -Confirm:$false; "Removed task $($_.TaskName)" }
    Get-Service -ErrorAction SilentlyContinue | Where-Object Name -match 'KMSELDI|Service_KMS|AutoKMS|KMSpico' | ForEach-Object { Stop-Service $_.Name -Force -ErrorAction SilentlyContinue; Invoke-TfxNative sc.exe "delete $($_.Name)" | Out-Null; "Removed service $($_.Name)" }
    $oa3 = (Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKey
    if ($oa3) { Invoke-TfxNative cscript "//nologo $sl /ipk $oa3" | Out-Null; 'Installed the firmware key.' }
    Invoke-TfxNative cscript "//nologo $sl /ato" 120
}
Add-TfxPro -Id 'lic-backup' -Cat $T -Sensitive -Refs '299' -En 'License key harvester (Windows OA3/installed key, Office, apps) to a private file' -He 'איסוף מפתחות רישיון (Windows, ‏Office, תוכנות) לקובץ פרטי' -Run {
    $f = Join-Path (Get-TfxReportDir) "licenses-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd).txt"
    $dec = { param($d) $map = 'BCDFGHJKMPQRTVWXY2346789'; $k = $d[52..66]; $isWin8 = [math]::Floor($k[14] / 6) -band 1; $k[14] = ($k[14] -band 0xF7) -bor (($isWin8 -band 2) * 4); $out = ''; for ($i = 24; $i -ge 0; $i--) { $cur = 0; for ($j = 14; $j -ge 0; $j--) { $cur = $cur * 256 -bxor $k[$j]; $k[$j] = [math]::Floor($cur / 24); $cur = $cur % 24 }; $out = $map[$cur] + $out; $last = $cur }; if ($isWin8) { $out = $out.Substring(1, $last) + 'N' + $out.Substring($last + 1) }; (0..4 | ForEach-Object { $out.Substring($_ * 5, 5) }) -join '-' }
    $lines = @("TechFlex license backup - $env:COMPUTERNAME - $(Get-Date)")
    $oa3 = (Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKey; if ($oa3) { $lines += "Windows firmware key (OA3): $oa3" }
    $dp = Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DigitalProductId'; if ($dp) { $lines += "Windows installed key: $(& $dec ([byte[]]$dp)) (generic keys mean digital license)" }
    Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL" | Where-Object Name -match 'Office' | ForEach-Object { $lines += "Office: $($_.Name) ends ...$($_.PartialProductKey) (only last 5 stored by Windows)" }
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*') { Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.ProductID -or $_.SerialNumber -or $_.RegOwner } | ForEach-Object { $lines += "App: $($_.DisplayName) ProductID=$($_.ProductID) Serial=$($_.SerialNumber)" } }
    Set-Content $f $lines -Encoding UTF8; $lines; "Saved to $f - contains secrets, store it safely."
}
Add-TfxPro -Id 'lic-upgrade-pro' -Cat $T -Mode change -Refs '215' -Params @('Key') -En 'Upgrade Home to Pro (with your key, or generic key to switch then activate)' -He 'שדרוג Home ל-Pro (עם מפתח או מפתח גנרי)' -Plan "changepk.exe /ProductKey <Key> (default: Microsoft generic Pro key VK7JG-NPHTM-C97JM-9MPGT-3V66T which needs a real license afterwards)`r`nRestarts automatically" -Run { param($a); $k = if ($a.Key) { $a.Key } else { 'VK7JG-NPHTM-C97JM-9MPGT-3V66T' }; Start-Process changepk.exe "/ProductKey $k"; 'Edition change started - Windows restarts.' }

Add-TfxPro -Id 'upd-win11-ready' -Cat $T -Refs '214,99' -En 'Windows 11 readiness (TPM, Secure Boot, CPU, RAM, disk, UEFI/GPT)' -He 'מוכנות ל-Windows 11 (‏TPM, ‏Secure Boot, מעבד, זיכרון, דיסק)' -Run {
    $tpm = try { Get-Tpm -ErrorAction Stop } catch { $null }; $spec = (Get-CimInstance -Namespace root\cimv2\Security\MicrosoftTpm Win32_Tpm -ErrorAction SilentlyContinue).SpecVersion
    $sb = try { Confirm-SecureBootUEFI -ErrorAction Stop } catch { $false }
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1; $ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    $gpt = (Get-Disk | Where-Object IsBoot).PartitionStyle
    $gen = if ($cpu.Name -match 'i[3579]-(\d{4,5})') { [int]$Matches[1].Substring(0, $Matches[1].Length - 3) } elseif ($cpu.Name -match 'Ryzen \d (\d)\d{3}') { [int]$Matches[1] } else { $null }
    $rows = @(
        [PSCustomObject]@{ Check = 'TPM 2.0'; Pass = ($tpm.TpmPresent -and $spec -match '^2\.0'); Value = "$spec" }
        [PSCustomObject]@{ Check = 'Secure Boot capable'; Pass = ($sb -or $env:firmware_type -eq 'UEFI'); Value = "on=$sb" }
        [PSCustomObject]@{ Check = 'UEFI + GPT boot disk'; Pass = ($gpt -eq 'GPT'); Value = $gpt }
        [PSCustomObject]@{ Check = 'RAM >= 4 GB'; Pass = ($ram -ge 4); Value = "$ram GB" }
        [PSCustomObject]@{ Check = 'Disk >= 64 GB'; Pass = ((Get-Disk | Where-Object IsBoot).Size -ge 64GB); Value = "$([math]::Round((Get-Disk | Where-Object IsBoot).Size / 1GB)) GB" }
        [PSCustomObject]@{ Check = 'CPU 2+ cores 1 GHz 64-bit'; Pass = ($cpu.NumberOfCores -ge 2 -and $cpu.MaxClockSpeed -ge 1000); Value = $cpu.Name.Trim() }
        [PSCustomObject]@{ Check = 'CPU on supported list (rough: Intel 8th+, Ryzen 2000+)'; Pass = ($null -eq $gen -or ($cpu.Name -match 'Intel' -and $gen -ge 8) -or ($cpu.Name -match 'Ryzen' -and $gen -ge 2)); Value = "gen $gen" }
    )
    $rows
    if ($gpt -ne 'GPT') { 'MBR disk: run sto-mbr2gpt first.' }
    "Last appraiser result: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\TargetVersionUpgradeExperienceIndicators\GE24H2' 'RedReason')"
}
Add-TfxPro -Id 'upd-msu-install' -Cat $T -Mode change -Refs '113' -Params @('Folder') -En 'Install offline updates (.msu / .cab) from a folder in order' -He 'התקנת עדכונים לא מקוונים (.msu/.cab) מתיקייה לפי סדר' -Plan 'For each .msu/.cab in <Folder> (default OfflineUpdates on the USB), sorted by name (put SSU first): DISM /Online /Add-Package /PackagePath:<file> /NoRestart. Restart at the end.' -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $dir = if ($a.Folder) { $a.Folder } else { Join-Path $root 'OfflineUpdates' }
    $files = Get-ChildItem $dir -Include *.msu, *.cab -Recurse -ErrorAction SilentlyContinue | Sort-Object Name
    if (-not $files) { "No .msu/.cab in $dir. Download them from catalog.update.microsoft.com."; return }
    foreach ($f in $files) { $r = Invoke-TfxNative dism "/Online /Add-Package /PackagePath:`"$($f.FullName)`" /NoRestart /Quiet" 3600; "$($f.Name): $(if ($LASTEXITCODE -in 0, 3010) { 'installed' } else { ($r -split "`r?`n" | Where-Object { $_ -match 'Error' } | Select-Object -First 1) })" }
    'Restart to finish.'
}
Add-TfxPro -Id 'upd-first-online' -Cat $T -Mode change -Refs '338' -En 'Deferred first-time-online checklist (runs when internet appears)' -He 'רשימת משימות כשהאינטרנט חוזר (רץ אוטומטית)' -Plan "Scheduled task 'TechFlex First Online' (SYSTEM, every 15 min) that waits for internet, then: Defender signature update, UsoClient StartScan, winget source update, w32tm /resync; logs to %ProgramData%\TechFlex\first-online.log and deletes itself" -Run {
    $dir = Join-Path $env:ProgramData 'TechFlex'; New-Item -ItemType Directory $dir -Force | Out-Null
    $s = @'
$log = "$env:ProgramData\TechFlex\first-online.log"
if (-not (Test-NetConnection -ComputerName www.msftconnecttest.com -Port 80 -InformationLevel Quiet -WarningAction SilentlyContinue)) { exit }
"$(Get-Date) online" | Add-Content $log
try { Update-MpSignature -ErrorAction Stop; 'Defender signatures updated' | Add-Content $log } catch { "Defender: $_" | Add-Content $log }
w32tm /resync /force | Add-Content $log
UsoClient StartScan; 'Windows Update scan started' | Add-Content $log
Unregister-ScheduledTask -TaskName 'TechFlex First Online' -Confirm:$false
'@
    Set-Content "$dir\first-online.ps1" $s -Encoding UTF8
    $tr = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 15)
    Register-ScheduledTask -TaskName 'TechFlex First Online' -Action (New-ScheduledTaskAction -Execute powershell.exe -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dir\first-online.ps1`"") -Trigger $tr -User SYSTEM -RunLevel Highest -Force | Out-Null
    'Armed. It runs once the PC is online, then removes itself.'
}
Add-TfxPro -Id 'upd-defender-offline-sigs' -Cat $T -Mode change -Refs '274' -En 'Update Defender from a staged mpam-fe.exe on the USB' -He 'עדכון Defender מקובץ mpam-fe.exe שעל ה-USB' -Plan "Look for mpam-fe.exe in OfflineApps\Defender (download it yourself from Microsoft beforehand)`r`nRun it (silent). Nothing is downloaded here." -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $f = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Filter 'mpam-fe*.exe' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $f) { 'Put mpam-fe.exe (x64) in OfflineApps\Defender. Get it from https://www.microsoft.com/wdsi/defenderupdates on an online PC.'; return }
    "Using $($f.Name) ($($f.LastWriteTime), signer $(Get-TfxSigned $f.FullName))"
    Start-Process $f.FullName -Wait; (Get-MpComputerStatus | Select-Object AntivirusSignatureVersion, AntivirusSignatureLastUpdated)
}
Add-TfxPro -Id 'upd-m365-channel' -Cat $T -Refs '262' -En 'Microsoft 365 / Office update channel and version' -He 'ערוץ ועדכון של Microsoft 365 / Office' -Run {
    $k = 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration'
    if (-not (Test-Path $k)) { 'Click-to-Run Office not installed.'; return }
    $ch = @{ '492350f6-3a01-4f97-b9c0-c7c6ddf67d60' = 'Current'; '64256afe-f5d9-4f86-8936-8840a6a4f5be' = 'Current Preview'; '55336b82-a18d-4dd6-b5f6-9e5095c314a6' = 'Monthly Enterprise'; '7ffbc6bf-bc32-4f92-8982-f9dd17fd3114' = 'Semi-Annual'; 'b8f9b850-328d-4355-9145-c59439a0c4cf' = 'Semi-Annual Preview'; '5440fd1f-7ecb-4221-8110-145efaa6372f' = 'Beta' }
    $p = Get-ItemProperty $k
    [PSCustomObject]@{ Version = $p.VersionToReport; Channel = $ch[($p.CDNBaseUrl -split '/')[-1]]; UpdatesEnabled = $p.UpdatesEnabled; Platform = $p.Platform; Products = $p.ProductReleaseIds; Policy = Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate' 'updatebranch' }
}
Add-TfxPro -Id 'upd-m365-channel-set' -Cat $T -Mode change -Refs '262' -Params @('Channel') -En 'Switch Microsoft 365 channel (Current / MonthlyEnterprise / SemiAnnual) and update' -He 'החלפת ערוץ Microsoft 365 ועדכון' -Plan "OfficeC2RClient.exe /changesetting Channel=<Channel>`r`nOfficeC2RClient.exe /update user (Office apps must be closed)" -Run {
    param($a)
    $c = if ($a.Channel) { $a.Channel } else { 'Current' }
    $exe = "$env:CommonProgramFiles\microsoft shared\ClickToRun\OfficeC2RClient.exe"; if (-not (Test-Path $exe)) { 'Click-to-Run not found.'; return }
    Invoke-TfxNative $exe "/changesetting Channel=$c" 120; Start-Process $exe '/update user'; "Switching to $c - Office shows the update window."
}
Add-TfxPro -Id 'upd-m365-rollback' -Cat $T -Mode change -Refs '262' -Params @('Version') -En 'Roll back Microsoft 365 to a specific build' -He 'החזרת Microsoft 365 לגרסה מסוימת' -Plan 'OfficeC2RClient.exe /update user updatetoversion=<Version> (e.g. 16.0.17928.20156), then pin with updates disabled if needed' -Run { param($a); Start-Process "$env:CommonProgramFiles\microsoft shared\ClickToRun\OfficeC2RClient.exe" "/update user updatetoversion=$($a.Version)"; "Rolling back to $($a.Version)." }

# Pro catalog: Office, Outlook, Teams, OneDrive, business apps
$T = 'office'

Add-TfxPro -Id 'off-pst' -Cat $T -Refs '16,257,437' -En 'Outlook data files: PST/OST sizes, limits, signatures' -He 'קבצי Outlook: גודל PST/OST, מגבלות, חתימות' -Run {
    $files = foreach ($d in "$env:LOCALAPPDATA\Microsoft\Outlook", [Environment]::GetFolderPath('MyDocuments') + '\Outlook Files', "$env:USERPROFILE\Documents\Outlook Files", "$env:APPDATA\Microsoft\Outlook") { Get-ChildItem -LiteralPath $d -Include *.pst, *.ost -Recurse -ErrorAction SilentlyContinue }
    $files | Sort-Object FullName -Unique | Select-Object Name, @{ n = 'GB'; e = { [math]::Round($_.Length / 1GB, 2) } }, LastWriteTime, DirectoryName, @{ n = 'Note'; e = { if ($_.Length -gt 45GB) { 'NEAR 50 GB LIMIT' } elseif ($_.Length -gt 20GB) { 'large - slow' } } }
    $k = 'HKCU:\Software\Microsoft\Office\16.0\Outlook\PST'; "MaxLargeFileSize: $(Get-TfxRegValue $k 'MaxLargeFileSize') MB  WarnLargeFileSize: $(Get-TfxRegValue $k 'WarnLargeFileSize') MB (default 51200/48640)"
    "Cached mode sync window: $(Get-TfxRegValue 'HKCU:\Software\Policies\Microsoft\Office\16.0\Outlook\Cached Mode' 'SyncWindowSetting') months (policy)"
    'Signatures:'; Get-ChildItem "$env:APPDATA\Microsoft\Signatures" -Filter *.htm -ErrorAction SilentlyContinue | Select-Object Name, LastWriteTime
    'Outlook profiles:'; Get-ChildItem 'HKCU:\Software\Microsoft\Office\16.0\Outlook\Profiles' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty PSChildName
}
Add-TfxPro -Id 'off-pst-limit' -Cat $T -Mode change -Refs '257' -Params @('GB') -En 'Raise PST/OST size limit' -He 'הגדלת מגבלת גודל PST/OST' -Plan 'HKCU Outlook\PST MaxLargeFileSize = <GB>*1024 MB (default 100 GB), WarnLargeFileSize = 95% of it' -Run { param($a); $g = if ($a.GB) { [int]$a.GB } else { 100 }; $k = 'HKCU:\Software\Microsoft\Office\16.0\Outlook\PST'; New-Item $k -Force | Out-Null; Set-ItemProperty $k MaxLargeFileSize ($g * 1024) -Type DWord; Set-ItemProperty $k WarnLargeFileSize ([int]($g * 1024 * 0.95)) -Type DWord; "Limit $g GB. Restart Outlook." }
Add-TfxPro -Id 'off-pst-backup' -Cat $T -Mode change -Refs '16,10' -Params @('Destination') -En 'Back up PST files and signatures (Outlook closed)' -He 'גיבוי קבצי PST וחתימות (Outlook סגור)' -Plan 'Close Outlook, copy every *.pst (not OST - it re-syncs) and %APPDATA%\Microsoft\Signatures to <Destination> (default TechFlex-Reports\outlook-<date>)' -Run {
    param($a)
    Get-Process OUTLOOK -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null; Start-Sleep 5; if (-not $_.HasExited) { $_.Kill() } }
    $d = if ($a.Destination) { $a.Destination } else { Join-Path (Get-TfxReportDir) "outlook-$(Get-Date -Format yyyyMMdd-HHmm)" }; New-Item -ItemType Directory $d -Force | Out-Null
    foreach ($s in "$env:LOCALAPPDATA\Microsoft\Outlook", "$env:USERPROFILE\Documents\Outlook Files") { Get-ChildItem -LiteralPath $s -Filter *.pst -Recurse -ErrorAction SilentlyContinue | ForEach-Object { Copy-Item -LiteralPath $_.FullName $d -Force; "PST: $($_.Name)" } }
    if (Test-Path "$env:APPDATA\Microsoft\Signatures") { Copy-Item "$env:APPDATA\Microsoft\Signatures" "$d\Signatures" -Recurse -Force; 'Signatures copied.' }
    "Saved to $d"
}
Add-TfxPro -Id 'off-scanpst' -Cat $T -Mode launch -Refs '16,437' -En 'Open the Inbox Repair Tool (scanpst.exe)' -He 'פתיחת כלי תיקון תיבת דואר (scanpst)' -Run { $s = Get-ChildItem "$env:ProgramFiles\Microsoft Office", "${env:ProgramFiles(x86)}\Microsoft Office" -Recurse -Filter SCANPST.EXE -ErrorAction SilentlyContinue | Select-Object -First 1; if ($s) { Start-Process $s.FullName; "Started $($s.FullName)" } else { 'scanpst.exe not found.' } }
Add-TfxPro -Id 'off-outlook-switch' -Cat $T -Mode change -Refs '386' -Params @('Switch') -En 'Start Outlook with a repair switch (safe, resetnavpane, cleanviews, cleanrules...)' -He 'הפעלת Outlook עם מתג תיקון' -Plan 'Close Outlook, then start outlook.exe /<Switch>: safe | resetnavpane | cleanviews | cleanreminders | cleanrules (deletes ALL rules) | resetfolders | cleanautocompletecache | profiles' -Run {
    param($a)
    $ok = 'safe', 'resetnavpane', 'cleanviews', 'cleanreminders', 'cleanrules', 'resetfolders', 'cleanautocompletecache', 'profiles', 'resetfoldernames', 'cleansharing'
    $s = "$($a.Switch)".TrimStart('/').ToLower(); if ($s -notin $ok) { "Use one of: $($ok -join ', ')"; return }
    Get-Process OUTLOOK -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
    $o = Get-ChildItem "$env:ProgramFiles\Microsoft Office\root", "${env:ProgramFiles(x86)}\Microsoft Office\root" -Recurse -Filter OUTLOOK.EXE -ErrorAction SilentlyContinue | Select-Object -First 1
    Start-Process $(if ($o) { $o.FullName } else { 'outlook.exe' }) "/$s"; "Outlook started with /$s"
}
Add-TfxPro -Id 'off-outlook-auth' -Cat $T -Refs '437,358' -En 'Outlook connectivity: Autodiscover, modern auth keys, credential prompts' -He 'חיבור Outlook: ‏Autodiscover, אימות מודרני, בקשות סיסמה' -Run {
    $k = 'HKCU:\Software\Microsoft\Office\16.0\Common\Identity'
    Get-TfxRegReport @(@{ Path = $k; Name = 'EnableADAL'; Note = '0 breaks M365' }, @{ Path = $k; Name = 'DisableADALatopWAMOverride' }, @{ Path = $k; Name = 'DisableAADWAM'; Note = '1 = bypass WAM (old workaround)' }, @{ Path = 'HKCU:\Software\Microsoft\Exchange'; Name = 'AlwaysUseMSOAuthForAutoDiscover' }, @{ Path = 'HKCU:\Software\Microsoft\Office\16.0\Outlook\AutoDiscover'; Name = 'ExcludeExplicitO365Endpoint' }, @{ Path = 'HKCU:\Software\Microsoft\Office\16.0\Outlook\AutoDiscover'; Name = 'ExcludeScpLookup' }, @{ Path = 'HKCU:\Software\Microsoft\Office\16.0\Outlook\AutoDiscover'; Name = 'ExcludeHttpsRootDomain' })
    $mail = (Get-ItemProperty 'HKCU:\Software\Microsoft\Office\16.0\Common\Identity\Identities\*' -ErrorAction SilentlyContinue | Select-Object -First 1).EmailAddress
    if ($mail) { $dom = ($mail -split '@')[1]; "Autodiscover for ${dom}:"; Resolve-DnsName "autodiscover.$dom" -ErrorAction SilentlyContinue | Select-Object -First 2 Name, Type, NameHost, IPAddress }
    'Cached credentials for Office/Outlook:'; (Invoke-TfxNative cmdkey '/list') -split "`r?`n" | Where-Object { $_ -match 'MicrosoftOffice|outlook|msteams|MicrosoftAccount|ADAL' }
}
Add-TfxPro -Id 'off-identity-reset' -Cat $T -Mode change -Refs '358,123,437' -En 'Fix M365 sign-in loops (Office identity cache, WAM broker, stored creds)' -He 'תיקון לולאת כניסה ל-M365 (מטמון זהות, ‏WAM, פרטים שמורים)' -Plan "Close Office apps and Teams`r`nDelete HKCU Office\16.0\Common\Identity and %LOCALAPPDATA%\Microsoft\IdentityCache, \OneAuth`r`nRemove cmdkey entries MicrosoftOffice*, msteams*, OneDrive Cached*`r`nRe-register Microsoft.AAD.BrokerPlugin and reset its LocalState (rename)`r`nSign in again afterwards" -Run {
    'WINWORD', 'EXCEL', 'POWERPNT', 'OUTLOOK', 'ONENOTE', 'MSACCESS', 'ms-teams', 'Teams', 'OneDrive' | ForEach-Object { Get-Process $_ -ErrorAction SilentlyContinue | Stop-Process -Force }
    Remove-Item 'HKCU:\Software\Microsoft\Office\16.0\Common\Identity' -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:LOCALAPPDATA\Microsoft\IdentityCache", "$env:LOCALAPPDATA\Microsoft\OneAuth" -Recurse -Force -ErrorAction SilentlyContinue
    ((Invoke-TfxNative cmdkey '/list') -split "`r?`n" | Where-Object { $_ -match 'Target:\s*(.*(MicrosoftOffice|msteams|OneDrive Cached|ADAL).*)$' } | ForEach-Object { $t = ($_ -replace '^\s*Target:\s*', '' -replace '^LegacyGeneric:target=', '').Trim(); Invoke-TfxNative cmdkey "/delete:$t" | Out-Null; "Removed credential $t" })
    $b = Get-ChildItem "$env:LOCALAPPDATA\Packages\Microsoft.AAD.BrokerPlugin_*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($b) { Rename-Item "$($b.FullName)\LocalState" "LocalState.tfxold-$(Get-Date -Format yyyyMMddHHmm)" -ErrorAction SilentlyContinue }
    Get-AppxPackage Microsoft.AAD.BrokerPlugin -ErrorAction SilentlyContinue | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppxManifest.xml" -ErrorAction SilentlyContinue }
    'Done. Open Word/Outlook and sign in again.'
}
Add-TfxPro -Id 'off-addins' -Cat $T -Refs '123' -En 'Office COM add-ins (load behavior, slow/disabled)' -He 'תוספי COM של Office (טעינה, איטיים, מושבתים)' -Run {
    foreach ($app in 'Outlook', 'Word', 'Excel', 'PowerPoint') { foreach ($h in 'HKCU:\Software\Microsoft\Office', 'HKLM:\SOFTWARE\Microsoft\Office', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office') { Get-ChildItem "$h\$app\Addins" -ErrorAction SilentlyContinue | ForEach-Object { $p = Get-ItemProperty $_.PSPath; [PSCustomObject]@{ App = $app; AddIn = $_.PSChildName; Name = $p.FriendlyName; LoadBehavior = $p.LoadBehavior; Active = ($p.LoadBehavior -band 1) -eq 1; Hive = ($h -split ':')[0] } } } }
    'Disabled by Office (Resiliency\DisabledItems / DoNotDisableAddinList):'
    foreach ($app in 'Outlook', 'Word', 'Excel') { $r = "HKCU:\Software\Microsoft\Office\16.0\$app\Resiliency"; Get-ItemProperty "$r\DoNotDisableAddinList" -ErrorAction SilentlyContinue | ForEach-Object { $_.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { "$app keep-enabled: $($_.Name)" } }; "$app disabled items: $(@((Get-Item "$r\DisabledItems" -ErrorAction SilentlyContinue).Property).Count)" }
}
Add-TfxPro -Id 'off-addin-toggle' -Cat $T -Mode change -Refs '123' -Params @('App', 'AddIn', 'Enable') -En 'Enable / disable an Office COM add-in' -He 'הפעלה/כיבוי תוסף COM של Office' -Plan 'Set LoadBehavior = 3 (enable) or 2 (disable) for <AddIn> under every hive where it exists; when enabling, add it to Resiliency\DoNotDisableAddinList' -Run {
    param($a)
    $v = if ("$($a.Enable)" -match '^(1|yes|true|on)$') { 3 } else { 2 }
    foreach ($h in 'HKCU:\Software\Microsoft\Office', 'HKLM:\SOFTWARE\Microsoft\Office', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office') { $k = "$h\$($a.App)\Addins\$($a.AddIn)"; if (Test-Path $k) { Set-ItemProperty $k LoadBehavior $v -Type DWord; "$k -> $v" } }
    if ($v -eq 3) { $r = "HKCU:\Software\Microsoft\Office\16.0\$($a.App)\Resiliency\DoNotDisableAddinList"; New-Item $r -Force | Out-Null; Set-ItemProperty $r $a.AddIn 1 -Type DWord }
}
Add-TfxPro -Id 'off-c2r' -Cat $T -Refs '123' -En 'Office Click-to-Run health (service, repair options, license)' -He 'בריאות Office Click-to-Run' -Run {
    Get-Service ClickToRunSvc -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    $c = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue; if ($c) { $c | Select-Object VersionToReport, Platform, ProductReleaseIds, ClientCulture, UpdatesEnabled }
    $ospp = Get-ChildItem "$env:ProgramFiles\Microsoft Office\Office16\OSPP.VBS", "${env:ProgramFiles(x86)}\Microsoft Office\Office16\OSPP.VBS" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($ospp) { (Invoke-TfxNative cscript "//nologo `"$($ospp.FullName)`" /dstatus" 60) -split "`r?`n" | Where-Object { $_ -match 'LICENSE NAME|LICENSE STATUS|Last 5|ERROR' } }
}
Add-TfxPro -Id 'off-repair' -Cat $T -Mode change -Refs '123' -Params @('Online') -En 'Repair Office (quick, or online full repair)' -He 'תיקון Office (מהיר או מקוון מלא)' -Plan 'OfficeClickToRun.exe scenario=Repair platform=x64|x86 culture=<lang> RepairType=QuickRepair (or FullRepair if Online=yes - downloads Office again) DisplayLevel=True' -Run {
    param($a)
    $c = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction Stop
    $t = if ("$($a.Online)" -match '^(1|yes|true|online|full)$') { 'FullRepair' } else { 'QuickRepair' }
    Start-Process "$env:CommonProgramFiles\Microsoft Shared\ClickToRun\OfficeClickToRun.exe" "scenario=Repair platform=$($c.Platform) culture=$($c.ClientCulture) forceappshutdown=True RepairType=$t DisplayLevel=True"; "$t started."
}
Add-TfxPro -Id 'off-teams-cache' -Cat $T -Mode change -Refs '202,419' -En 'Clear Teams cache (new and classic) - keeps chats' -He 'ניקוי מטמון Teams (חדש וקלאסי) - צ''אטים נשמרים' -Plan "Kill ms-teams.exe / Teams.exe`r`nNew Teams: delete %LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\*`r`nClassic: delete %APPDATA%\Microsoft\Teams\Cache, blob_storage, databases, GPUCache, IndexedDB, Local Storage, tmp" -Run {
    Get-Process ms-teams, Teams -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
    Remove-Item "$env:LOCALAPPDATA\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\*" -Recurse -Force -ErrorAction SilentlyContinue
    foreach ($d in 'Cache', 'blob_storage', 'databases', 'GPUCache', 'IndexedDB', 'Local Storage', 'tmp', 'Code Cache') { Remove-Item "$env:APPDATA\Microsoft\Teams\$d" -Recurse -Force -ErrorAction SilentlyContinue }
    'Teams cache cleared. Start Teams again.'
}
Add-TfxPro -Id 'off-teams-reset' -Cat $T -Mode change -Refs '419' -En 'Reset new Teams app (re-register MSTeams, WebView2 check)' -He 'איפוס Teams החדש' -Plan 'Reset-AppxPackage MSTeams (or re-register); show WebView2 version' -Run { Get-Process ms-teams -ErrorAction SilentlyContinue | Stop-Process -Force; Get-AppxPackage MSTeams | ForEach-Object { try { Reset-AppxPackage $_ -ErrorAction Stop; 'Reset.' } catch { Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppxManifest.xml"; 'Re-registered.' } }; "WebView2: $(Get-TfxRegValue 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}' 'pv')" }

Add-TfxPro -Id 'off-onedrive' -Cat $T -Refs '55,202,415' -En 'OneDrive status: accounts, Known Folder Move, size, errors' -He 'מצב OneDrive: חשבונות, העברת תיקיות, גודל, שגיאות' -Run {
    $exe = @("$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe", "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    "OneDrive: $exe version $((Get-Item $exe -ErrorAction SilentlyContinue).VersionInfo.ProductVersion) running=$([bool](Get-Process OneDrive -ErrorAction SilentlyContinue))"
    Get-ChildItem 'HKCU:\Software\Microsoft\OneDrive\Accounts' -ErrorAction SilentlyContinue | ForEach-Object { $p = Get-ItemProperty $_.PSPath; if ($p.UserFolder) { [PSCustomObject]@{ Account = $_.PSChildName; Folder = $p.UserFolder; Business = $p.Business; LastSignIn = $p.LastSignInTime } } }
    'Known Folder Move:'; Invoke-TfxPro -Id 'sys-special-folders' | Out-String
    "Files On-Demand policy: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\OneDrive' 'FilesOnDemandEnabled')  KFM silent policy: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\OneDrive' 'KFMSilentOptIn')"
}
Add-TfxPro -Id 'off-onedrive-reset' -Cat $T -Mode change -Refs '202,415' -En 'Reset OneDrive sync engine (keeps files)' -He 'איפוס מנוע הסנכרון של OneDrive (הקבצים נשמרים)' -Plan 'OneDrive.exe /reset, then start OneDrive again after 30 s. Files stay; sync rebuilds (may take a while).' -Run {
    $exe = @("$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe", "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $exe) { 'OneDrive not installed.'; return }
    Start-Process $exe '/reset'; Start-Sleep 30; if (-not (Get-Process OneDrive -ErrorAction SilentlyContinue)) { Start-Process $exe }; 'Reset done.'
}
Add-TfxPro -Id 'off-onedrive-hydrate' -Cat $T -Mode change -Refs '55,415' -Params @('Folder') -En 'Download all online-only OneDrive files in a folder (before unlink)' -He 'הורדת כל קבצי OneDrive שבענן בלבד בתיקייה (לפני ניתוק)' -Plan 'attrib +P -U /S /D on <Folder> (default the OneDrive root) - marks always keep on device; OneDrive downloads everything. Check free space first.' -Run {
    param($a)
    $root = if ($a.Folder) { $a.Folder } else { $env:OneDrive }; if (-not $root) { 'OneDrive folder not found.'; return }
    $cloud = @(Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band 0x400000 })
    "Online-only files: $($cloud.Count), $([math]::Round(($cloud | Measure-Object Length -Sum).Sum / 1GB, 2)) GB; C: free $([math]::Round((Get-Volume -DriveLetter C).SizeRemaining / 1GB, 1)) GB"
    Invoke-TfxNative attrib "+P -U /S /D `"$root\*`"" 600 | Out-Null; 'Marked always-keep. Watch the OneDrive icon until it is done.'
}
Add-TfxPro -Id 'off-onedrive-unlink' -Cat $T -Mode change -Refs '55' -En 'Safe OneDrive unlink: folders back to local (after hydrate)' -He 'ניתוק בטוח של OneDrive: החזרת תיקיות למחשב' -Plan "Refuse if online-only files remain in Desktop/Documents/Pictures (run off-onedrive-hydrate)`r`nRun sys-special-folders-default (copies files to C:\Users\<you>)`r`nStop OneDrive and remove it from startup (not uninstalled)" -Run {
    foreach ($n in 'Desktop', 'Personal', 'My Pictures') { $p = [Environment]::ExpandEnvironmentVariables((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders').$n); if ($p -match 'OneDrive') { $c = @(Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band 0x400000 }).Count; if ($c) { throw "$c online-only file(s) in $p. Run off-onedrive-hydrate and wait." } } }
    Invoke-TfxPro -Id 'sys-special-folders-default'
    Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force; Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name OneDrive -ErrorAction SilentlyContinue
    'OneDrive stopped. Files are local. Sign out of OneDrive in its settings if the account should be removed.'
}
Add-TfxPro -Id 'off-wfh' -Cat $T -Refs '102' -En 'Video call readiness (Teams/Zoom ports, UDP/STUN, mic/cam, bandwidth)' -He 'מוכנות לשיחות וידאו (פורטים, UDP, מצלמה ומיקרופון)' -Run {
    foreach ($t in @(@{ H = 'teams.microsoft.com'; P = 443 }, @{ H = 'zoom.us'; P = 443 }, @{ H = 'worldaz.tr.teams.microsoft.com'; P = 443 }, @{ H = 'meet.google.com'; P = 443 })) { [PSCustomObject]@{ Target = "$($t.H):$($t.P)"; TCP = Test-TfxPort $t.H $t.P 2500 } }
    $udp = try { $c = New-Object Net.Sockets.UdpClient; $c.Client.ReceiveTimeout = 2500; $req = [byte[]](0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42) + [byte[]](1..12); [void]$c.Send($req, $req.Length, 'stun.l.google.com', 19302); $ep = New-Object Net.IPEndPoint([Net.IPAddress]::Any, 0); $r = $c.Receive([ref]$ep); $c.Close(); "OK ($($r.Length) bytes)" } catch { 'BLOCKED - calls fall back to TCP/relay (worse quality)' }
    "UDP / STUN: $udp"
    Get-PnpDevice -Class Camera, Image, AudioEndpoint -PresentOnly -ErrorAction SilentlyContinue | Select-Object Class, FriendlyName, Status
    "Camera allowed: $(Get-TfxRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam' 'Value')  Mic allowed: $(Get-TfxRegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone' 'Value')"
    'For jitter/bufferbloat run net-bufferbloat.'
}
Add-TfxPro -Id 'off-odbc' -Cat $T -Refs '263' -En 'ODBC data sources (32 and 64 bit) and drivers' -He 'מקורות נתונים ODBC ‏(32 ו-64 ביט) ודרייברים' -Run {
    Get-OdbcDsn -ErrorAction SilentlyContinue | Select-Object Name, DsnType, Platform, DriverName, @{ n = 'Server'; e = { $_.Attribute['Server'] + $_.Attribute['DBQ'] } }
    Get-OdbcDriver -ErrorAction SilentlyContinue | Select-Object Name, Platform | Sort-Object Name -Unique
}
Add-TfxPro -Id 'off-odbc-export' -Cat $T -Refs '263' -En 'Export all ODBC DSNs (.reg, both bitnesses) for migration' -He 'ייצוא כל מקורות ODBC לקובץ להעברה' -Run {
    $d = Join-Path (Get-TfxReportDir) "odbc-$env:COMPUTERNAME"; New-Item -ItemType Directory $d -Force | Out-Null
    foreach ($k in 'HKLM\SOFTWARE\ODBC\ODBC.INI', 'HKLM\SOFTWARE\WOW6432Node\ODBC\ODBC.INI', 'HKCU\SOFTWARE\ODBC\ODBC.INI') { Invoke-TfxNative reg "export `"$k`" `"$d\$($k -replace '\\', '_').reg`" /y" | Out-Null }
    "Saved to $d. On the new PC: install the same ODBC drivers, then double-click the .reg files (or off-odbc-import)."
}
Add-TfxPro -Id 'off-odbc-import' -Cat $T -Mode change -Refs '263' -Params @('Folder') -En 'Import ODBC DSNs exported from another PC' -He 'ייבוא מקורות ODBC ממחשב אחר' -Plan 'reg import every .reg in <Folder>; then list DSNs whose driver is missing' -Run { param($a); Get-ChildItem $a.Folder -Filter *.reg | ForEach-Object { Invoke-TfxNative reg "import `"$($_.FullName)`"" }; $drv = (Get-OdbcDriver).Name; Get-OdbcDsn | Where-Object { $_.DriverName -notin $drv } | Select-Object Name, DriverName, @{ n = 'Problem'; e = { 'driver not installed' } } }
Add-TfxPro -Id 'off-sql' -Cat $T -Refs '302' -En 'SQL Server / Express doctor (services, TCP 1433, Browser, firewall)' -He 'בדיקת SQL Server/Express (שירותים, ‏1433, ‏Browser, חומת אש)' -Run {
    Get-Service -Name 'MSSQL*', 'SQLBrowser', 'SQLAgent*', 'SQLWriter' -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    foreach ($i in Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server' -ErrorAction SilentlyContinue | Where-Object PSChildName -match '^MSSQL\d+\.') { $t = "$($i.PSPath)\MSSQLServer\SuperSocketNetLib\Tcp"; [PSCustomObject]@{ Instance = $i.PSChildName; TcpEnabled = (Get-ItemProperty $t -ErrorAction SilentlyContinue).Enabled; StaticPort = (Get-ItemProperty "$t\IPAll" -ErrorAction SilentlyContinue).TcpPort; DynamicPort = (Get-ItemProperty "$t\IPAll" -ErrorAction SilentlyContinue).TcpDynamicPorts } }
    Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName -eq 'sqlservr' } | Select-Object LocalAddress, LocalPort
    "Firewall rules mentioning SQL: $(@(Get-NetFirewallRule -Enabled True -ErrorAction SilentlyContinue | Where-Object DisplayName -match 'SQL').Count)"
}
Add-TfxPro -Id 'off-sql-network' -Cat $T -Mode change -Refs '302' -Params @('Instance') -En 'Open SQL Express to the LAN (TCP 1433, Browser, firewall)' -He 'פתיחת SQL Express לרשת המקומית' -Plan "For instance <Instance> (default SQLEXPRESS): TCP Enabled=1, IPAll TcpPort=1433, TcpDynamicPorts=''`r`nSQLBrowser Automatic + start`r`nFirewall allow TCP 1433 + UDP 1434 (Private/Domain)`r`nRestart the SQL service" -Run {
    param($a)
    $n = if ($a.Instance) { $a.Instance } else { 'SQLEXPRESS' }
    $id = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction Stop).$n
    $t = "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\$id\MSSQLServer\SuperSocketNetLib\Tcp"; Set-ItemProperty $t Enabled 1; Set-ItemProperty "$t\IPAll" TcpPort '1433'; Set-ItemProperty "$t\IPAll" TcpDynamicPorts ''
    Set-Service SQLBrowser -StartupType Automatic -ErrorAction SilentlyContinue; Start-Service SQLBrowser -ErrorAction SilentlyContinue
    New-NetFirewallRule -DisplayName 'TechFlex SQL TCP 1433' -Direction Inbound -Protocol TCP -LocalPort 1433 -Action Allow -Profile Domain, Private | Out-Null
    New-NetFirewallRule -DisplayName 'TechFlex SQL Browser UDP 1434' -Direction Inbound -Protocol UDP -LocalPort 1434 -Action Allow -Profile Domain, Private | Out-Null
    Restart-Service "MSSQL`$$n" -Force; "SQL $n listens on 1433."
}
Add-TfxPro -Id 'off-speakerphone' -Cat $T -Refs '336' -En 'Conference USB speakerphone: default device, sample rate, enhancements' -He 'רמקול ועידה USB: התקן ברירת מחדל, קצב דגימה, שיפורים' -Run {
    Get-PnpDevice -Class AudioEndpoint -PresentOnly -ErrorAction SilentlyContinue | Where-Object FriendlyName -match 'Jabra|Poly|Plantronics|Yealink|Logitech|Anker|eMeet|Speak|Konftel|USB' | Select-Object FriendlyName, Status
    foreach ($r in 'Render', 'Capture') { Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\$r" -ErrorAction SilentlyContinue | ForEach-Object { $p = Get-ItemProperty "$($_.PSPath)\Properties" -ErrorAction SilentlyContinue; $name = $p.'{a45c254e-df1c-4efd-8020-67d146a850e0},2'; if ($name -match 'Jabra|Poly|Yealink|Logitech|Speak|USB|Konftel') { [PSCustomObject]@{ Kind = $r; Name = $name; State = (Get-ItemProperty $_.PSPath).DeviceState; EnhancementsOff = $p.'{1da5d803-d492-4edd-8c23-e0c0ffee7f0e},5' } } } }
    'Crackle fix: Sound > device > Advanced: 48000 Hz, uncheck "exclusive mode" for the second app, disable enhancements; set it as Default Communications Device in Teams/Zoom too; run hw-usb-suspend-off.'
}

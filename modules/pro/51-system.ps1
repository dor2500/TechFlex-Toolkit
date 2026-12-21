# Pro catalog: system (part 2 - locale, environment, services, profiles, dev)
$T = 'system'

Add-TfxPro -Id 'sys-locale' -Cat $T -Refs '59,293,179' -En 'Language, region, Hebrew/encoding (non-Unicode, UTF-8 beta, keyboards)' -He 'שפה, אזור, עברית וקידוד (לא-Unicode, ‏UTF-8, מקלדות)' -Run {
    "System locale (non-Unicode programs): $((Get-WinSystemLocale).Name)  - set to he-IL if old Hebrew apps show gibberish"
    "UTF-8 beta (ACP=65001): $(if ((Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CodePage' 'ACP') -eq '65001') { 'ON - breaks some old Hebrew apps' } else { 'off' })  ACP=$(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CodePage' 'ACP') OEMCP=$(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CodePage' 'OEMCP')"
    "UI language: $((Get-WinUILanguageOverride).Name) / culture $((Get-Culture).Name) / home location $((Get-WinHomeLocation).HomeLocation)"
    'Keyboards:'; (Get-WinUserLanguageList) | Select-Object LanguageTag, @{ n = 'Inputs'; e = { $_.InputMethodTips -join ', ' } }
    "Language hotkey (1 Alt+Shift, 2 Ctrl+Shift, 3 none, 4 grave): $(Get-TfxRegValue 'HKCU:\Keyboard Layout\Toggle' 'Language Hotkey')"
    "ctfmon running: $([bool](Get-Process ctfmon -ErrorAction SilentlyContinue))   Clipboard history (Win+V): $(Get-TfxRegValue 'HKCU:\Software\Microsoft\Clipboard' 'EnableClipboardHistory')"
    Get-WindowsCapability -Online -Name 'Language.*he-IL*' -ErrorAction SilentlyContinue | Select-Object Name, State
}
Add-TfxPro -Id 'sys-locale-hebrew' -Cat $T -Mode change -Refs '59,293' -En 'Hebrew business setup (system locale he-IL, UTF-8 beta off, Hebrew keyboard, Israel region)' -He 'הגדרת עברית לעסק (אזור he-IL, כיבוי UTF-8, מקלדת עברית, ישראל)' -Plan "Set-WinSystemLocale he-IL (reboot)`r`nACP/OEMCP back to 1255/862 if UTF-8 beta is on`r`nAdd he-IL keyboard to the user list (keeps existing)`r`nSet-WinHomeLocation 117 (Israel), Set-Culture he-IL" -Run {
    Set-WinSystemLocale he-IL
    $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CodePage'; if ((Get-TfxRegValue $k 'ACP') -eq '65001') { Set-ItemProperty $k ACP '1255'; Set-ItemProperty $k OEMCP '862'; Set-ItemProperty $k MACCP '10005' }
    $l = Get-WinUserLanguageList; if (-not ($l.LanguageTag -contains 'he')) { $l.Add('he-IL'); Set-WinUserLanguageList $l -Force }
    Set-WinHomeLocation -GeoId 117; Set-Culture he-IL
    'Done. Reboot. Copy to Welcome screen: run sys-locale-copy-welcome.'
}
Add-TfxPro -Id 'sys-locale-copy-welcome' -Cat $T -Mode change -Refs '293' -En 'Copy language settings to Welcome screen and new users' -He 'העתקת הגדרות שפה למסך הפתיחה ולמשתמשים חדשים' -Plan 'Copy-UserInternationalSettingsToSystem -WelcomeScreen $true -NewUser $true (Windows 11)' -Run { if (Get-Command Copy-UserInternationalSettingsToSystem -ErrorAction SilentlyContinue) { Copy-UserInternationalSettingsToSystem -WelcomeScreen $true -NewUser $true; 'Copied.' } else { 'Windows 10: use Control Panel > Region > Administrative > Copy settings.' } }
Add-TfxPro -Id 'sys-ctfmon-fix' -Cat $T -Mode change -Refs '179' -En 'Fix language switching and Win+V (ctfmon, TextInputHost)' -He 'תיקון החלפת שפה ו-Win+V ‏(ctfmon, ‏TextInputHost)' -Plan "Enable task \Microsoft\Windows\TextServicesFramework\MsCtfMonitor and run it`r`nLanguage Hotkey = 1 (Alt+Shift)`r`nEnableClipboardHistory = 1, restart TextInputHost and cbdhsvc" -Run {
    Enable-ScheduledTask -TaskPath '\Microsoft\Windows\TextServicesFramework\' -TaskName MsCtfMonitor -ErrorAction SilentlyContinue | Out-Null
    Start-ScheduledTask -TaskPath '\Microsoft\Windows\TextServicesFramework\' -TaskName MsCtfMonitor -ErrorAction SilentlyContinue
    Start-Process "$env:SystemRoot\System32\ctfmon.exe" -ErrorAction SilentlyContinue
    New-Item 'HKCU:\Keyboard Layout\Toggle' -Force | Out-Null; Set-ItemProperty 'HKCU:\Keyboard Layout\Toggle' 'Language Hotkey' '1'; Set-ItemProperty 'HKCU:\Keyboard Layout\Toggle' Hotkey '1'
    New-Item 'HKCU:\Software\Microsoft\Clipboard' -Force | Out-Null; Set-ItemProperty 'HKCU:\Software\Microsoft\Clipboard' EnableClipboardHistory 1 -Type DWord
    Get-Process TextInputHost -ErrorAction SilentlyContinue | Stop-Process -Force; Get-Service 'cbdhsvc*' -ErrorAction SilentlyContinue | Restart-Service -Force -ErrorAction SilentlyContinue
    'Done.'
}

Add-TfxPro -Id 'sys-path' -Cat $T -Refs '92' -En 'PATH doctor (missing folders, duplicates, length, shadowed tools)' -He 'בדיקת PATH (תיקיות חסרות, כפילויות, אורך, כלים מוסתרים)' -Run {
    foreach ($scope in 'Machine', 'User') {
        $raw = [Environment]::GetEnvironmentVariable('Path', $scope); $parts = $raw -split ';' | Where-Object { $_ }
        "$scope PATH: $($raw.Length) chars, $($parts.Count) entries $(if ($raw.Length -gt 2047) { '- OVER 2047, some tools truncate it' })"
        $seen = @{}
        foreach ($p in $parts) { $x = [Environment]::ExpandEnvironmentVariables($p).TrimEnd('\'); $st = if (-not (Test-Path -LiteralPath $x)) { 'MISSING' } elseif ($seen[$x.ToLower()]) { 'DUPLICATE' } else { '' }; $seen[$x.ToLower()] = 1; if ($st) { [PSCustomObject]@{ Scope = $scope; Status = $st; Entry = $p } } }
    }
    'Which executable wins:'; foreach ($c in 'python', 'python3', 'node', 'java', 'git', 'pwsh', 'dotnet', 'npm', 'pip', 'curl') { $all = @(Get-Command $c -All -CommandType Application -ErrorAction SilentlyContinue); if ($all) { [PSCustomObject]@{ Command = $c; Uses = $all[0].Source; Others = ($all | Select-Object -Skip 1 | ForEach-Object Source) -join ' | ' } } }
    if ((Get-Command python -ErrorAction SilentlyContinue).Source -match 'WindowsApps') { 'python points to the Microsoft Store stub - turn off App execution aliases or reorder PATH.' }
}
Add-TfxPro -Id 'sys-path-clean' -Cat $T -Mode change -Refs '92' -En 'Remove missing and duplicate PATH entries (backup first)' -He 'הסרת רשומות PATH חסרות וכפולות (עם גיבוי)' -Plan "Save Machine and User PATH to TechFlex-Reports\path-backup-<date>.txt`r`nRemove entries whose folder does not exist and exact duplicates; keep order; keep %VARIABLES% unexpanded" -Run {
    $f = Join-Path (Get-TfxReportDir) "path-backup-$(Get-Date -Format yyyyMMdd-HHmm).txt"
    "Machine=$([Environment]::GetEnvironmentVariable('Path', 'Machine'))`r`nUser=$([Environment]::GetEnvironmentVariable('Path', 'User'))" | Set-Content $f
    foreach ($scope in 'Machine', 'User') {
        $k = if ($scope -eq 'Machine') { 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' } else { 'HKCU:\Environment' }
        $raw = (Get-Item $k).GetValue('Path', '', 'DoNotExpandEnvironmentNames'); $seen = @{}; $keep = foreach ($p in $raw -split ';' | Where-Object { $_ }) { $x = [Environment]::ExpandEnvironmentVariables($p).TrimEnd('\').ToLower(); if ((Test-Path -LiteralPath $x) -and -not $seen[$x]) { $seen[$x] = 1; $p } }
        Set-ItemProperty $k Path ($keep -join ';') -Type ExpandString; "$scope PATH: $(@($raw -split ';' | Where-Object { $_ }).Count) -> $(@($keep).Count) entries"
    }
    "Backup: $f. New terminals see the change."
}

Add-TfxPro -Id 'sys-services' -Cat $T -Refs '80,395' -En 'Services: stopped auto-start, wrong start type, missing binaries' -He 'שירותים: אוטומטיים שעצרו, סוג הפעלה שגוי, קבצים חסרים' -Run {
    $defaults = @{ wuauserv = 'Manual'; BITS = 'Manual'; CryptSvc = 'Automatic'; Dnscache = 'Automatic'; Dhcp = 'Automatic'; EventLog = 'Automatic'; LanmanWorkstation = 'Automatic'; LanmanServer = 'Automatic'; mpssvc = 'Automatic'; Spooler = 'Automatic'; Themes = 'Automatic'; AudioSrv = 'Automatic'; AudioEndpointBuilder = 'Automatic'; WSearch = 'Automatic'; Winmgmt = 'Automatic'; RpcSs = 'Automatic'; UsoSvc = 'Automatic'; TrustedInstaller = 'Manual'; msiserver = 'Manual'; W32Time = 'Manual'; nsi = 'Automatic'; netprofm = 'Manual'; NlaSvc = 'Automatic'; ProfSvc = 'Automatic'; Schedule = 'Automatic'; SENS = 'Automatic'; ShellHWDetection = 'Automatic'; wscsvc = 'Automatic'; WinDefend = 'Automatic'; AppXSvc = 'Manual'; ClipSVC = 'Manual'; DoSvc = 'Automatic'; WaaSMedicSvc = 'Manual'; BFE = 'Automatic'; Power = 'Automatic'; PlugPlay = 'Manual'; FontCache = 'Automatic' }
    'Core services not at Windows default:'
    foreach ($s in $defaults.Keys) { $g = Get-Service $s -ErrorAction SilentlyContinue; if ($g -and "$($g.StartType)" -ne $defaults[$s] -and -not ("$($g.StartType)" -eq 'Automatic' -and $defaults[$s] -eq 'Manual')) { [PSCustomObject]@{ Service = $s; Now = $g.StartType; Default = $defaults[$s]; Status = $g.Status } } }
    'Automatic services that are stopped:'
    Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" | Where-Object { $_.Name -notmatch '^(sppsvc|RemoteRegistry|edgeupdate|gupdate|MapsBroker|WbioSrvc|tiledatamodelsvc|GoogleUpdater|BITS|wuauserv|TrustedInstaller|cbdhsvc_|OneSyncSvc_|CDPUserSvc_)' } | Select-Object Name, DisplayName, ExitCode
    'Services whose executable is missing:'
    Get-CimInstance Win32_Service | Where-Object { $_.PathName } | ForEach-Object { $e = Get-TfxExePath $_.PathName; if ($e -and -not (Test-Path -LiteralPath $e)) { [PSCustomObject]@{ Service = $_.Name; Missing = $e } } }
}
Add-TfxPro -Id 'sys-services-defaults' -Cat $T -Mode change -Refs '80,389' -En 'Restore core services to Windows defaults (undo debloaters)' -He 'החזרת שירותי ליבה לברירת מחדל (ביטול "מנקים")' -Plan 'Set start type to Windows default for wuauserv, BITS, UsoSvc, WaaSMedicSvc, DoSvc, CryptSvc, Dnscache, mpssvc, BFE, Spooler, AudioSrv, WSearch, Themes, Schedule, AppXSvc, ClipSVC, msiserver, TrustedInstaller (also WaaSMedicSvc via registry), then start the automatic ones' -Run {
    $d = [ordered]@{ wuauserv = 3; BITS = 3; UsoSvc = 2; WaaSMedicSvc = 3; DoSvc = 2; CryptSvc = 2; Dnscache = 2; mpssvc = 2; BFE = 2; Spooler = 2; AudioSrv = 2; AudioEndpointBuilder = 2; WSearch = 2; Themes = 2; Schedule = 2; AppXSvc = 3; ClipSVC = 3; msiserver = 3; TrustedInstaller = 3; InstallService = 3; LicenseManager = 3; StorSvc = 3 }
    foreach ($s in $d.Keys) { $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$s"; if (Test-Path $k) { try { Set-ItemProperty $k Start $d[$s] -ErrorAction Stop; if ($d[$s] -eq 2) { Start-Service $s -ErrorAction SilentlyContinue }; "$s -> $(@{2='Automatic';3='Manual'}[$d[$s]])" } catch { "${s}: protected ($($_.Exception.Message.Split('.')[0]))" } } }
    'Also check scheduled tasks disabled by debloaters: \Microsoft\Windows\WindowsUpdate\*, \UpdateOrchestrator\*'
}
Add-TfxPro -Id 'sys-service-deps' -Cat $T -Refs '80' -Params @('Service') -En 'Service dependency tree (what it needs and what needs it)' -He 'עץ תלויות של שירות' -Run {
    param($a)
    $s = Get-Service $a.Service -ErrorAction Stop
    "$($s.Name) [$($s.Status), $($s.StartType)] needs:"; $s.ServicesDependedOn | ForEach-Object { "   <- $($_.Name) [$($_.Status), $($_.StartType)]" }
    'Needed by:'; $s.DependentServices | ForEach-Object { "   -> $($_.Name) [$($_.Status)]" }
}
Add-TfxPro -Id 'sys-orphans' -Cat $T -Refs '395' -En 'Orphaned scheduled tasks (missing program)' -He 'משימות מתוזמנות יתומות (תוכנה חסרה)' -Run {
    Get-ScheduledTask -ErrorAction SilentlyContinue | ForEach-Object { $t = $_; foreach ($x in $t.Actions | Where-Object { $_.Execute }) { $e = [Environment]::ExpandEnvironmentVariables(($x.Execute -replace '"', '')); if (-not [IO.Path]::IsPathRooted($e)) { $e = (Get-Command $e -ErrorAction SilentlyContinue).Source }; if (-not $e -or -not (Test-Path -LiteralPath $e)) { [PSCustomObject]@{ Task = "$($t.TaskPath)$($t.TaskName)"; State = $t.State; Missing = $x.Execute } } } }
}
Add-TfxPro -Id 'sys-orphans-remove' -Cat $T -Mode change -Refs '395' -En 'Delete orphaned non-Microsoft tasks and services' -He 'מחיקת משימות ושירותים יתומים (לא של Microsoft)' -Plan "Export each to TechFlex-Reports\orphans-<date>\ (task XML / service reg export)`r`nUnregister non-\Microsoft\ tasks whose program is missing`r`nsc delete services whose binary is missing and are not under C:\Windows" -Run {
    $d = Join-Path (Get-TfxReportDir) "orphans-$(Get-Date -Format yyyyMMdd-HHmm)"; New-Item -ItemType Directory $d -Force | Out-Null
    Get-ScheduledTask | Where-Object TaskPath -notmatch '^\\Microsoft\\' | ForEach-Object { $t = $_; $x = $t.Actions | Where-Object Execute | Select-Object -First 1; if ($x) { $e = [Environment]::ExpandEnvironmentVariables(($x.Execute -replace '"', '')); if ([IO.Path]::IsPathRooted($e) -and -not (Test-Path -LiteralPath $e)) { Export-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath | Set-Content "$d\$($t.TaskName -replace '[\\/:*?"<>|]', '_').xml"; Unregister-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -Confirm:$false; "Task removed: $($t.TaskName)" } } }
    Get-CimInstance Win32_Service | Where-Object PathName | ForEach-Object { $e = Get-TfxExePath $_.PathName; if ($e -and $e -notmatch '^C:\\Windows' -and -not (Test-Path -LiteralPath $e)) { Invoke-TfxNative reg "export `"HKLM\SYSTEM\CurrentControlSet\Services\$($_.Name)`" `"$d\$($_.Name).reg`" /y" | Out-Null; Invoke-TfxNative sc.exe "delete `"$($_.Name)`"" | Out-Null; "Service removed: $($_.Name)" } }
    "Backups in $d"
}
Add-TfxPro -Id 'sys-service-recovery' -Cat $T -Mode change -Refs '254' -Params @('Service') -En 'Auto-restart a business service when it crashes' -He 'הפעלה מחדש אוטומטית של שירות עסקי כשהוא קורס' -Plan 'sc failure <Service> reset= 86400 actions= restart/60000/restart/60000/restart/300000; sc failureflag <Service> 1' -Run { param($a); Invoke-TfxNative sc.exe "failure `"$($a.Service)`" reset= 86400 actions= restart/60000/restart/60000/restart/300000"; Invoke-TfxNative sc.exe "failureflag `"$($a.Service)`" 1"; Invoke-TfxNative sc.exe "qfailure `"$($a.Service)`"" }

Add-TfxPro -Id 'sys-tasks-timeline' -Cat $T -Refs '109' -En '24-hour scheduled task timeline (overlaps at the same hour)' -He 'ציר זמן של משימות מתוזמנות ב-24 שעות (חפיפות)' -Run {
    $rows = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object State -ne 'Disabled' | ForEach-Object { $i = $_ | Get-ScheduledTaskInfo -ErrorAction SilentlyContinue; if ($i.NextRunTime -and $i.NextRunTime -lt (Get-Date).AddHours(24)) { [PSCustomObject]@{ Hour = $i.NextRunTime.ToString('HH:00'); Next = $i.NextRunTime.ToString('HH:mm'); Task = "$($_.TaskPath)$($_.TaskName)"; Microsoft = ($_.TaskPath -match '^\\Microsoft\\') } } }
    $rows | Group-Object Hour | Sort-Object Name | ForEach-Object { "$($_.Name)  $('#' * [math]::Min(40, $_.Count)) $($_.Count) tasks  ($(@($_.Group | Where-Object { -not $_.Microsoft }).Count) third-party)" }
    'Third-party tasks in the next 24 h:'; $rows | Where-Object { -not $_.Microsoft } | Sort-Object Next | Select-Object Next, Task
}
Add-TfxPro -Id 'sys-startup-stagger' -Cat $T -Mode change -Refs '109' -Params @('Name') -En 'Delay one startup app by 2 minutes (move to a task)' -He 'השהיית תוכנת הפעלה ב-2 דקות (העברה למשימה)' -Plan 'Take the Run entry <Name> (HKCU/HKLM), save it to TechFlex-Reports, remove it, and create task "TechFlex Delayed <Name>" at logon with 2-minute delay' -Run {
    param($a)
    foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') {
        $v = Get-TfxRegValue $k $a.Name
        if ($v) {
            Add-Content (Join-Path (Get-TfxReportDir) 'startup-delayed.txt') "$(Get-Date -Format s)`t$k`t$($a.Name)`t$v"
            $exe = Get-TfxExePath $v; $args = $v.Substring([math]::Min($v.Length, $v.IndexOf($exe) + $exe.Length)).Trim(' ', '"')
            $tr = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"; $tr.Delay = 'PT2M'
            Register-ScheduledTask -TaskName "TechFlex Delayed $($a.Name)" -Action (New-ScheduledTaskAction -Execute $exe -Argument $(if ($args) { $args } else { ' ' })) -Trigger $tr -Force | Out-Null
            Remove-ItemProperty $k -Name $a.Name; "Moved $($a.Name) to a delayed task."; return
        }
    }
    "Run entry '$($a.Name)' not found."
}

Add-TfxPro -Id 'sys-win11-polish' -Cat $T -Mode change -Refs '168' -En 'Win11 polish: classic right-click, no widgets/chat/ads, left taskbar option off' -He 'ליטוש Windows 11: תפריט קליק ימני קלאסי, בלי ווידג''טים ופרסומות' -Plan "HKCU CLSID {86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32 = '' (classic menu)`r`nTaskbarDa=0 (widgets), TaskbarMn=0 (chat), ShowCopilotButton=0`r`nContentDeliveryManager: SubscribedContent-338388/338389/353694/353696Enabled=0, SilentInstalledAppsEnabled=0, SystemPaneSuggestionsEnabled=0`r`nStart_IrisRecommendations=0; restart Explorer" -Run {
    New-Item 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' -Force | Out-Null; Set-ItemProperty 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' '(default)' ''
    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; foreach ($n in 'TaskbarDa', 'TaskbarMn', 'ShowCopilotButton', 'Start_IrisRecommendations') { Set-ItemProperty $adv $n 0 -Type DWord -ErrorAction SilentlyContinue }
    $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; foreach ($n in 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled') { Set-ItemProperty $cdm $n 0 -Type DWord -ErrorAction SilentlyContinue }
    Stop-Process -Name explorer -Force; 'Applied for this user.'
}
Add-TfxPro -Id 'sys-win11-polish-undo' -Cat $T -Mode change -Refs '168' -En 'Undo Win11 polish (modern menu, widgets back)' -He 'ביטול ליטוש Windows 11' -Plan 'Delete the CLSID override; TaskbarDa=1; restart Explorer' -Run { Remove-Item 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}' -Recurse -Force -ErrorAction SilentlyContinue; Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' TaskbarDa 1 -Type DWord -ErrorAction SilentlyContinue; Stop-Process -Name explorer -Force; 'Undone.' }
Add-TfxPro -Id 'sys-senior' -Cat $T -Mode change -Refs '168' -En 'Senior / accessibility preset (bigger text, cursor, no transparency)' -He 'הגדרות לגיל השלישי ונגישות (טקסט וסמן גדולים)' -Plan "Text scale 125% (TextScaleFactor)`r`nCursor size 3 + black`r`nTransparency off, animations off`r`nShow file extensions off, single-click off" -Run {
    New-Item 'HKCU:\Software\Microsoft\Accessibility' -Force | Out-Null; Set-ItemProperty 'HKCU:\Software\Microsoft\Accessibility' TextScaleFactor 125 -Type DWord
    New-Item 'HKCU:\Software\Microsoft\Accessibility' -Force | Out-Null; Set-ItemProperty 'HKCU:\Software\Microsoft\Accessibility' CursorSize 3 -Type DWord
    Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' EnableTransparency 0 -Type DWord
    Set-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics' MinAnimate '0'
    'Applied. Sign out and in.'
}

Add-TfxPro -Id 'sys-special-folders' -Cat $T -Refs '163,55' -En 'Where user folders really point (OneDrive, other drive, broken)' -He 'לאן תיקיות המשתמש באמת מפנות (OneDrive, כונן אחר, שבור)' -Run {
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    foreach ($n in 'Desktop', 'Personal', 'My Pictures', 'My Video', 'My Music', '{374DE290-123F-4565-9164-39C4925E467B}', 'Favorites') { $v = [Environment]::ExpandEnvironmentVariables((Get-ItemProperty $k).$n); [PSCustomObject]@{ Folder = $n -replace '\{374DE290.*', 'Downloads' -replace 'Personal', 'Documents'; Path = $v; Exists = (Test-Path -LiteralPath $v); OneDrive = ($v -match 'OneDrive') } }
}
Add-TfxPro -Id 'sys-special-folders-default' -Cat $T -Mode change -Refs '55,415' -En 'Point user folders back to C:\Users\<you> (after OneDrive unlink)' -He 'החזרת תיקיות המשתמש ל-C:\Users (אחרי ניתוק OneDrive)' -Plan "For Desktop, Documents, Pictures, Videos, Music, Downloads: create %USERPROFILE%\<name>, robocopy files from the OneDrive location if it differs (copy only), set User Shell Folders + Shell Folders to the local path`r`nRestart Explorer" -Run {
    $map = [ordered]@{ Desktop = 'Desktop'; Personal = 'Documents'; 'My Pictures' = 'Pictures'; 'My Video' = 'Videos'; 'My Music' = 'Music'; '{374DE290-123F-4565-9164-39C4925E467B}' = 'Downloads' }
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'; $k2 = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders'
    foreach ($e in $map.GetEnumerator()) {
        $old = [Environment]::ExpandEnvironmentVariables((Get-ItemProperty $k).($e.Key)); $new = Join-Path $env:USERPROFILE $e.Value
        New-Item -ItemType Directory $new -Force | Out-Null
        if ($old -and $old -ne $new -and (Test-Path -LiteralPath $old)) { Invoke-TfxNative robocopy "`"$old`" `"$new`" /E /COPY:DAT /R:1 /W:1 /XJ /NFL /NDL /NP" 86400 | Out-Null }
        Set-ItemProperty $k $e.Key "%USERPROFILE%\$($e.Value)" -Type ExpandString; Set-ItemProperty $k2 $e.Key $new
        "$($e.Value): $old -> $new"
    }
    Stop-Process -Name explorer -Force; 'Done. Files online-only in OneDrive must be downloaded first (off-onedrive-hydrate).'
}
Add-TfxPro -Id 'sys-dead-shortcuts' -Cat $T -Refs '342' -En 'Dead shortcuts and UNC links that freeze the desktop' -He 'קיצורי דרך מתים וקישורי רשת שמקפיאים את שולחן העבודה' -Run {
    $sh = New-Object -ComObject WScript.Shell
    foreach ($d in [Environment]::GetFolderPath('Desktop'), "$env:PUBLIC\Desktop", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs", "$env:ProgramData\Microsoft\Windows\Start Menu\Programs", "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar") {
        Get-ChildItem -LiteralPath $d -Filter *.lnk -Recurse -ErrorAction SilentlyContinue | ForEach-Object { $t = $sh.CreateShortcut($_.FullName).TargetPath; if ($t -match '^\\\\') { [PSCustomObject]@{ Shortcut = $_.FullName; Target = $t; Problem = 'UNC (slow if server is gone)' } } elseif ($t -and -not (Test-Path -LiteralPath $t)) { [PSCustomObject]@{ Shortcut = $_.FullName; Target = $t; Problem = 'target missing' } } }
    }
}
Add-TfxPro -Id 'sys-dead-shortcuts-clean' -Cat $T -Mode change -Refs '342' -En 'Move dead shortcuts to a backup folder' -He 'העברת קיצורי דרך מתים לתיקיית גיבוי' -Plan 'Move every .lnk whose local target is missing (Desktop, Public Desktop, Start Menu) to TechFlex-Reports\dead-shortcuts-<date> (UNC ones are only listed)' -Run {
    $d = Join-Path (Get-TfxReportDir) "dead-shortcuts-$(Get-Date -Format yyyyMMdd-HHmm)"; New-Item -ItemType Directory $d -Force | Out-Null; $sh = New-Object -ComObject WScript.Shell; $n = 0
    foreach ($dir in [Environment]::GetFolderPath('Desktop'), "$env:PUBLIC\Desktop", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs", "$env:ProgramData\Microsoft\Windows\Start Menu\Programs") { Get-ChildItem -LiteralPath $dir -Filter *.lnk -Recurse -ErrorAction SilentlyContinue | ForEach-Object { $t = $sh.CreateShortcut($_.FullName).TargetPath; if ($t -and $t -notmatch '^\\\\' -and -not (Test-Path -LiteralPath $t)) { Move-Item -LiteralPath $_.FullName -Destination $d -Force -ErrorAction SilentlyContinue; $n++ } } }
    "Moved $n shortcut(s) to $d"
}

Add-TfxPro -Id 'sys-reg-bookmarks' -Cat $T -Mode launch -Params @('Key') -Refs '90' -En 'Open Regedit at a key (bookmarks: Run, Uninstall, Policies, Services...)' -He 'פתיחת Regedit במפתח (סימניות: Run, ‏Uninstall, מדיניות, שירותים)' -Run {
    param($a)
    $bm = @{ run = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; uninstall = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; policies = 'HKEY_LOCAL_MACHINE\SOFTWARE\Policies'; services = 'HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services'; winlogon = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'; profilelist = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'; usershell = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'; ifeo = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'; office = 'HKEY_CURRENT_USER\Software\Microsoft\Office\16.0'; wu = 'HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' }
    $key = if ($bm[("$($a.Key)").ToLower()]) { $bm[("$($a.Key)").ToLower()] } elseif ($a.Key) { $a.Key -replace '^HKLM:?\\?', 'HKEY_LOCAL_MACHINE\' -replace '^HKCU:?\\?', 'HKEY_CURRENT_USER\' } else { $bm.run }
    $f = Join-Path (Get-TfxReportDir) "regbackup-$(($key -split '\\')[-1] -replace '\W', '_')-$(Get-Date -Format yyyyMMdd-HHmmss).reg"; Invoke-TfxNative reg "export `"$key`" `"$f`" /y" | Out-Null
    Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Applets\Regedit' LastKey "Computer\$key" -ErrorAction SilentlyContinue
    Get-Process regedit -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Process regedit.exe
    "Opened $key (auto-backup $f). Bookmarks: $($bm.Keys -join ', ')"
}
Add-TfxPro -Id 'sys-reg-snapshot' -Cat $T -Refs '90,40' -Params @('Key') -En 'Registry snapshot of a key (for before/after diff)' -He 'צילום מפתח רישום (להשוואה לפני/אחרי)' -Run {
    param($a)
    $key = if ($a.Key) { $a.Key } else { 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' }
    $f = Join-Path (Get-TfxStateDir) ("regsnap-{0}.reg" -f ($key -replace '[\\: ]', '_')); Invoke-TfxNative reg "export `"$key`" `"$f`" /y" | Out-Null
    $prev = "$f.prev"; if (Test-Path $prev) { 'Changes since last snapshot:'; Compare-Object (Get-Content $prev) (Get-Content $f) | Select-Object -First 60 @{ n = 'Change'; e = { if ($_.SideIndicator -eq '=>') { '+' } else { '-' } } }, InputObject }
    Copy-Item $f $prev -Force; "Snapshot saved ($key). Run again later to see the diff."
}
Add-TfxPro -Id 'sys-hive-backup' -Cat $T -Mode change -Refs '308' -En 'Raw hive backup before surgery (reg save SYSTEM/SOFTWARE/SAM/SECURITY/DEFAULT + NTUSER)' -He 'גיבוי Hives מלא לפני ניתוח (reg save)' -Plan 'reg save HKLM\SYSTEM, SOFTWARE, SAM, SECURITY and HKU\.DEFAULT, HKCU to TechFlex-Reports\hives-<date> (restore offline with reg restore or from WinRE copy). SAM/SECURITY contain password hashes: keep the folder private.' -Run {
    $d = Join-Path (Get-TfxReportDir) "hives-$(Get-Date -Format yyyyMMdd-HHmm)"; New-Item -ItemType Directory $d -Force | Out-Null
    foreach ($h in 'HKLM\SYSTEM', 'HKLM\SOFTWARE', 'HKLM\SAM', 'HKLM\SECURITY', 'HKU\.DEFAULT', 'HKCU') { $n = ($h -split '\\')[-1] -replace '\.', ''; Invoke-TfxNative reg "save $h `"$d\$n.hiv`" /y" 600 | Out-Null; "$h -> $n.hiv $([math]::Round((Get-Item "$d\$n.hiv" -ErrorAction SilentlyContinue).Length / 1MB)) MB" }
    "Saved in $d"
}

Add-TfxPro -Id 'sys-safemode' -Cat $T -Mode change -Refs '103' -Params @('Network') -En 'Boot into Safe Mode once (auto-returns to normal)' -He 'אתחול למצב בטוח פעם אחת (חוזר לרגיל לבד)' -Plan "bcdedit /set {current} safeboot minimal (or network)`r`nRunOnce '*TechFlexSafeOff' = bcdedit /deletevalue {current} safeboot (runs in Safe Mode, so the next boot is normal)`r`nRestart in 15 s" -Run {
    param($a)
    $m = if ("$($a.Network)" -match '^(1|yes|true|network)$') { 'network' } else { 'minimal' }
    Invoke-TfxNative bcdedit "/set {current} safeboot $m"
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -Name '*TechFlexSafeOff' -Value 'bcdedit /deletevalue {current} safeboot'
    Invoke-TfxNative shutdown '/r /t 15 /c "TechFlex: Safe Mode once"'; "Restarting to Safe Mode ($m) in 15 s."
}
Add-TfxPro -Id 'sys-safemode-clear' -Cat $T -Mode change -Refs '103' -En 'Leave Safe Mode loop (clear safeboot flag)' -He 'יציאה מלולאת מצב בטוח' -Plan 'bcdedit /deletevalue {current} safeboot' -Run { Invoke-TfxNative bcdedit '/deletevalue {current} safeboot' }
Add-TfxPro -Id 'sys-winre-boot' -Cat $T -Mode change -Refs '388' -En 'Restart into Windows recovery (Advanced startup) now' -He 'אתחול מיידי לסביבת השחזור (הפעלה מתקדמת)' -Plan 'reagentc /boottore; shutdown /r /t 10' -Run { Invoke-TfxNative reagentc '/boottore'; Invoke-TfxNative shutdown '/r /t 10'; 'Restarting into WinRE.' }
Add-TfxPro -Id 'sys-winre-menu' -Cat $T -Mode change -Refs '388' -En 'Show a boot menu with Safe Mode entry for 10 s at every boot' -He 'תפריט אתחול עם מצב בטוח ל-10 שניות בכל הפעלה' -Plan "bcdedit /copy {current} /d 'TechFlex Safe Mode'`r`nSet safeboot minimal on the copy`r`nbcdedit /timeout 10 (undo: delete that entry, /timeout 0)" -Run {
    $r = Invoke-TfxNative bcdedit '/copy {current} /d "TechFlex Safe Mode"'
    if ($r -match '(\{[0-9a-f\-]{36}\})') { Invoke-TfxNative bcdedit "/set $($Matches[1]) safeboot minimal"; Invoke-TfxNative bcdedit '/timeout 10'; "Entry $($Matches[1]) added." } else { $r }
}

Add-TfxPro -Id 'sys-wer-scrub' -Cat $T -Mode change -Refs '326' -En 'Clear crash dumps and Windows Error Reporting queues (all users)' -He 'ניקוי Crash Dumps ותורי דיווח שגיאות (כל המשתמשים)' -Plan 'Delete C:\Users\*\AppData\Local\CrashDumps\*, %ProgramData%\Microsoft\Windows\WER\ReportQueue|ReportArchive\*, C:\Users\*\AppData\Local\Microsoft\Windows\WER\*, %SystemRoot%\LiveKernelReports\*.dmp older than 7 days. Keeps %SystemRoot%\Minidump.' -Run {
    $b = (Get-Volume -DriveLetter C).SizeRemaining
    Remove-Item 'C:\Users\*\AppData\Local\CrashDumps\*', "$env:ProgramData\Microsoft\Windows\WER\ReportQueue\*", "$env:ProgramData\Microsoft\Windows\WER\ReportArchive\*", 'C:\Users\*\AppData\Local\Microsoft\Windows\WER\*' -Recurse -Force -ErrorAction SilentlyContinue
    Get-ChildItem "$env:SystemRoot\LiveKernelReports" -Recurse -Filter *.dmp -ErrorAction SilentlyContinue | Where-Object LastWriteTime -lt (Get-Date).AddDays(-7) | Remove-Item -Force -ErrorAction SilentlyContinue
    "Freed $([math]::Round(((Get-Volume -DriveLetter C).SizeRemaining - $b) / 1GB, 2)) GB"
}

Add-TfxPro -Id 'sys-profiles' -Cat $T -Refs '326,327,77,432' -En 'User profiles: size, last use, temp/.bak problems' -He 'פרופילי משתמש: גודל, שימוש אחרון, בעיות TEMP/.bak' -Run {
    Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Special } | ForEach-Object { [PSCustomObject]@{ Path = $_.LocalPath; LastUse = $_.LastUseTime; Loaded = $_.Loaded; Temp = ($_.Status -band 1) -ne 0; SizeGB = [math]::Round(((Get-ChildItem -LiteralPath $_.LocalPath -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 1) } } | Sort-Object LastUse
    'ProfileList problems (.bak keys = user logs in with a TEMP profile):'
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' | Where-Object { $_.PSChildName -match '\.bak$' -or (Get-ItemProperty $_.PSPath).State -ne 0 -and (Get-ItemProperty $_.PSPath).State -ne $null -and (Get-ItemProperty $_.PSPath).State -band 0x8000 } | ForEach-Object { [PSCustomObject]@{ Key = $_.PSChildName; Path = (Get-ItemProperty $_.PSPath).ProfileImagePath; State = (Get-ItemProperty $_.PSPath).State } }
    "Logged on with TEMP profile now: $($env:USERPROFILE -match '\\TEMP')"
}
Add-TfxPro -Id 'sys-profile-fix-bak' -Cat $T -Mode change -Refs '77,432' -Params @('SID') -En 'Fix TEMP profile logon (.bak ProfileList key)' -He 'תיקון כניסה עם פרופיל זמני (מפתח .bak)' -Plan "Export ProfileList to TechFlex-Reports`r`nIf both <SID> and <SID>.bak exist: rename <SID> to <SID>.tfxold and <SID>.bak to <SID>`r`nSet RefCount=0, State=0 on the fixed key. The user must sign out of the TEMP profile first." -Run {
    param($a)
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
    Invoke-TfxNative reg "export `"HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList`" `"$(Get-TfxReportDir)\ProfileList-$(Get-Date -Format yyyyMMdd-HHmm).reg`" /y" | Out-Null
    $sid = if ($a.SID) { $a.SID } else { (Get-ChildItem $k | Where-Object PSChildName -match '\.bak$' | Select-Object -First 1).PSChildName -replace '\.bak$', '' }
    if (-not $sid) { 'No .bak key found.'; return }
    if (Test-Path "$k\$sid") { Rename-Item "$k\$sid" "$sid.tfxold" }
    if (Test-Path "$k\$sid.bak") { Rename-Item "$k\$sid.bak" $sid }
    Set-ItemProperty "$k\$sid" RefCount 0 -Type DWord -ErrorAction SilentlyContinue; Set-ItemProperty "$k\$sid" State 0 -Type DWord
    "Fixed $sid -> $((Get-ItemProperty "$k\$sid").ProfileImagePath). Restart, then sign in."
}
Add-TfxPro -Id 'sys-profile-check-ntuser' -Cat $T -Refs '77' -Params @('ProfilePath') -En 'Check a profile NTUSER.DAT (size, lock, loadable)' -He 'בדיקת NTUSER.DAT של פרופיל' -Run {
    param($a)
    $f = Join-Path $a.ProfilePath 'NTUSER.DAT'; if (-not (Test-Path -LiteralPath $f)) { 'NTUSER.DAT missing - profile is broken; copy data to a new profile.'; return }
    $i = Get-Item -LiteralPath $f -Force; "Size $([math]::Round($i.Length / 1MB, 1)) MB, modified $($i.LastWriteTime)"
    $r = Invoke-TfxNative reg "load HKU\TFXCHECK `"$f`""; if ($r -match 'success|הושלמה') { 'Hive loads OK.'; [gc]::Collect(); Invoke-TfxNative reg 'unload HKU\TFXCHECK' | Out-Null } else { "Cannot load: $r (in use = user logged on; corrupt = rebuild profile)" }
}
Add-TfxPro -Id 'sys-profile-remove-stale' -Cat $T -Mode change -Refs '327' -Params @('Days') -En 'Delete user profiles not used for N days (Delprof-style)' -He 'מחיקת פרופילים שלא היו בשימוש N ימים' -Plan 'Remove-CimInstance Win32_UserProfile where not Special, not Loaded, LastUseTime older than <Days> (default 180). Never touches the current user or Administrator. Files in those profiles are deleted!' -Run {
    param($a)
    $d = if ($a.Days) { [int]$a.Days } else { 180 }
    Get-CimInstance Win32_UserProfile | Where-Object { -not $_.Special -and -not $_.Loaded -and $_.LastUseTime -and $_.LastUseTime -lt (Get-Date).AddDays(-$d) -and $_.LocalPath -notmatch '\\(Administrator|' + [regex]::Escape($env:USERNAME) + ')$' } | ForEach-Object { $p = $_.LocalPath; Remove-CimInstance $_; "Deleted $p" }
}

Add-TfxPro -Id 'sys-hyperv' -Cat $T -Refs '56,413,335' -En 'Hyper-V: VMs, checkpoints, AVHDX chains, integration services' -He 'Hyper-V: מכונות, נקודות ביקורת, שרשראות AVHDX' -Run {
    if (-not (Get-Command Get-VM -ErrorAction SilentlyContinue)) { 'Hyper-V module not installed.'; return }
    Get-VM | Select-Object Name, State, @{ n = 'RAM GB'; e = { [math]::Round($_.MemoryAssigned / 1GB, 1) } }, Uptime, Version, @{ n = 'Checkpoints'; e = { @(Get-VMSnapshot -VM $_).Count } }
    Get-VM | Get-VMHardDiskDrive | ForEach-Object { $v = Get-VHD $_.Path -ErrorAction SilentlyContinue; [PSCustomObject]@{ VM = $_.VMName; File = Split-Path $_.Path -Leaf; Type = $v.VhdType; GB = [math]::Round($v.FileSize / 1GB, 1); Parent = if ($v.ParentPath) { Split-Path $v.ParentPath -Leaf } } }
    Get-VM | Get-VMIntegrationService | Where-Object { $_.Enabled -and $_.PrimaryStatusDescription -ne 'OK' } | Select-Object VMName, Name, PrimaryStatusDescription
}
Add-TfxPro -Id 'sys-hyperv-merge' -Cat $T -Mode change -Refs '413' -Params @('VMName') -En 'Remove all checkpoints of a VM (merges AVHDX into the disk)' -He 'מחיקת כל נקודות הביקורת של מכונה (מיזוג AVHDX)' -Plan 'Get-VMSnapshot <VMName> | Remove-VMSnapshot -IncludeAllChildSnapshots (merge runs in the background; keep the host on)' -Run { param($a); Get-VMSnapshot -VMName $a.VMName | Remove-VMSnapshot -IncludeAllChildSnapshots; 'Merge started. Watch Hyper-V Manager status.' }

Add-TfxPro -Id 'sys-wsl' -Cat $T -Refs '54,204' -En 'WSL2 doctor (distros, version, .wslconfig, DNS tunneling, LxssManager)' -He 'בדיקת WSL2 (הפצות, גרסה, ‏wslconfig, ‏DNS)' -Run {
    Invoke-TfxNative wsl '--status' 30; Invoke-TfxNative wsl '--list --verbose' 30; Invoke-TfxNative wsl '--version' 30
    Get-Service LxssManager, WslService, vmcompute -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    $cfg = Join-Path $env:USERPROFILE '.wslconfig'; if (Test-Path $cfg) { '.wslconfig:'; Get-Content $cfg } else { 'No .wslconfig (WSL may take 50% RAM).' }
    Get-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform, Microsoft-Windows-Subsystem-Linux -ErrorAction SilentlyContinue | Select-Object FeatureName, State
}
Add-TfxPro -Id 'sys-wslconfig' -Cat $T -Mode change -Refs '54,204' -Params @('MemoryGB') -En 'Write a sane .wslconfig (memory cap, DNS tunneling, mirrored network, sparse VHD)' -He 'כתיבת ‏.wslconfig סביר (הגבלת זיכרון, ‏DNS, רשת mirrored)' -Plan "Back up existing ~/.wslconfig`r`n[wsl2] memory=<MemoryGB or half RAM, max 16>GB, swap=4GB, networkingMode=mirrored, dnsTunneling=true, autoProxy=true`r`n[experimental] sparseVhd=true, autoMemoryReclaim=gradual`r`nwsl --shutdown" -Run {
    param($a)
    $cfg = Join-Path $env:USERPROFILE '.wslconfig'; if (Test-Path $cfg) { Copy-Item $cfg "$cfg.bak-$(Get-Date -Format yyyyMMddHHmm)" }
    $m = if ($a.MemoryGB) { [int]$a.MemoryGB } else { [math]::Min(16, [math]::Max(2, [math]::Floor((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 2GB))) }
    "[wsl2]`r`nmemory=${m}GB`r`nswap=4GB`r`nnetworkingMode=mirrored`r`ndnsTunneling=true`r`nautoProxy=true`r`n`r`n[experimental]`r`nsparseVhd=true`r`nautoMemoryReclaim=gradual`r`n" | Set-Content $cfg -Encoding ASCII
    Invoke-TfxNative wsl '--shutdown' 60 | Out-Null; "Written ($m GB). WSL restarted on next use."
}
Add-TfxPro -Id 'sys-wsl-export' -Cat $T -Mode change -Refs '204' -Params @('Distro') -En 'Export (snapshot) a WSL distro to a .tar' -He 'ייצוא (צילום) הפצת WSL לקובץ tar' -Plan 'wsl --export <Distro> TechFlex-Reports\wsl-<Distro>-<date>.tar (restore: wsl --import)' -Run { param($a); $f = Join-Path (Get-TfxReportDir) "wsl-$($a.Distro)-$(Get-Date -Format yyyyMMdd-HHmm).tar"; Invoke-TfxNative wsl "--export $($a.Distro) `"$f`"" 7200; "Saved $f" }
Add-TfxPro -Id 'sys-wsl-reset' -Cat $T -Mode change -Refs '204' -En 'Restart WSL service stack (hung wsl.exe)' -He 'הפעלה מחדש של WSL (‏wsl.exe תקוע)' -Plan 'wsl --shutdown; restart WslService/LxssManager and vmcompute' -Run { Invoke-TfxNative wsl '--shutdown' 60 | Out-Null; foreach ($s in 'WslService', 'LxssManager', 'vmcompute') { Restart-Service $s -Force -ErrorAction SilentlyContinue }; 'Done.' }

Add-TfxPro -Id 'sys-dev-setup' -Cat $T -Mode change -Refs '54' -En 'Developer workstation: WSL + VM Platform + Developer Mode + Git/VS Code/Terminal via winget' -He 'עמדת מפתח: WSL, פלטפורמת VM, מצב מפתח, Git/VS Code/Terminal' -Plan "Enable-WindowsOptionalFeature Microsoft-Windows-Subsystem-Linux + VirtualMachinePlatform (no restart yet)`r`nDeveloper Mode (AllowDevelopmentWithoutDevLicense=1), long paths on`r`nwinget install Git.Git, Microsoft.VisualStudioCode, Microsoft.WindowsTerminal, Microsoft.PowerShell (downloads)" -Run {
    Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux, VirtualMachinePlatform -All -NoRestart | Out-Null
    New-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -Force | Out-Null; Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' AllowDevelopmentWithoutDevLicense 1 -Type DWord
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' LongPathsEnabled 1 -Type DWord
    foreach ($id in 'Git.Git', 'Microsoft.VisualStudioCode', 'Microsoft.WindowsTerminal', 'Microsoft.PowerShell') { "$id : $((Invoke-TfxNative winget "install --id $id -e --silent --accept-package-agreements --accept-source-agreements" 1800) -split "`r?`n" | Select-Object -Last 1)" }
    'Restart to finish WSL. Then: wsl --install -d Ubuntu'
}
Add-TfxPro -Id 'sys-terminal-setup' -Cat $T -Mode change -Refs '81' -En 'Tech shell: PowerShell profile with useful aliases + Terminal default' -He 'מעטפת טכנאי: פרופיל PowerShell עם קיצורים' -Plan "Append a TechFlex block to `$PROFILE (CurrentUserAllHosts): aliases ll, which, grep(sls), uptime, myip, ports, flushdns; PSReadLine history search on Up/Down`r`nNo modules downloaded" -Run {
    $p = $PROFILE.CurrentUserAllHosts; New-Item -ItemType File $p -Force -ErrorAction SilentlyContinue | Out-Null
    if ((Get-Content $p -Raw -ErrorAction SilentlyContinue) -match 'TechFlex tech shell') { 'Already present.'; return }
    Add-Content $p @'

# --- TechFlex tech shell ---
function ll { Get-ChildItem -Force @args | Format-Table Mode, LastWriteTime, Length, Name -AutoSize }
function which($c) { (Get-Command $c -All).Source }
Set-Alias grep Select-String
function uptime { (Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime }
function myip { Get-NetIPAddress -AddressFamily IPv4 | Where-Object IPAddress -notmatch '^(127|169)' | Select-Object InterfaceAlias, IPAddress }
function ports { Get-NetTCPConnection -State Listen | Sort-Object LocalPort | Select-Object LocalAddress, LocalPort, @{n='Proc';e={(Get-Process -Id $_.OwningProcess).ProcessName}} }
function flushdns { Clear-DnsClientCache; 'DNS cache flushed' }
if (Get-Module -ListAvailable PSReadLine) { Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward; Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward }
# --- end TechFlex ---
'@
    "Added to $p. Open a new PowerShell window."
}
Add-TfxPro -Id 'sys-notes' -Cat $T -Mode launch -Refs '139' -En 'Technician notes for this PC (Ctrl+N)' -He 'פתקי טכנאי למחשב הזה (Ctrl+N)' -Run { $f = Join-Path (Get-TfxStateDir) "notes-$env:COMPUTERNAME.txt"; if (-not (Test-Path $f)) { "TechFlex notes - $env:COMPUTERNAME - started $(Get-Date)" | Set-Content $f -Encoding UTF8 }; Start-Process notepad.exe $f; "Notes: $f (included in the ticket report)" }

Add-TfxPro -Id 'sys-keep-awake-on' -Cat $T -Mode change -Refs '125,397' -En 'Bench keep-awake: no sleep, no screen off, no lock (until undone)' -He 'מצב ספסל: בלי שינה, בלי כיבוי מסך, בלי נעילה' -Plan "Save current AC/DC sleep, monitor and lock timeouts to keepawake.json`r`npowercfg standby/monitor/hibernate timeouts = 0 (AC and DC)`r`nScreen saver lock off. Undo: sys-keep-awake-off" -Run {
    $q = { param($s, $x) $r = Invoke-TfxNative powercfg "/query scheme_current $s $x"; [PSCustomObject]@{ AC = [convert]::ToInt32((([regex]::Match($r, 'Current AC Power Setting Index: 0x([0-9a-f]+)')).Groups[1].Value), 16); DC = [convert]::ToInt32((([regex]::Match($r, 'Current DC Power Setting Index: 0x([0-9a-f]+)')).Groups[1].Value), 16) } }
    $save = @{ standby = & $q 'sub_sleep' 'standbyidle'; monitor = & $q 'sub_video' 'videoidle'; hibernate = & $q 'sub_sleep' 'hibernateidle'; ScreenSaveActive = (Get-TfxRegValue 'HKCU:\Control Panel\Desktop' 'ScreenSaveActive') }
    $save | ConvertTo-Json | Set-Content (Join-Path (Get-TfxStateDir) 'keepawake.json')
    foreach ($x in 'standby-timeout-ac', 'standby-timeout-dc', 'monitor-timeout-ac', 'monitor-timeout-dc', 'hibernate-timeout-ac', 'hibernate-timeout-dc') { Invoke-TfxNative powercfg "/change $x 0" | Out-Null }
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' ScreenSaveActive '0'
    'Keep-awake ON. Remember sys-keep-awake-off before handing the PC back.'
}
Add-TfxPro -Id 'sys-keep-awake-off' -Cat $T -Mode change -Refs '125,397' -En 'Restore sleep / screen settings after bench work' -He 'החזרת הגדרות שינה ומסך אחרי עבודה' -Plan 'Restore timeouts saved by sys-keep-awake-on (defaults if none: sleep 30/15 min, screen 10/5 min)' -Run {
    $f = Join-Path (Get-TfxStateDir) 'keepawake.json'
    $s = if (Test-Path $f) { Get-Content $f -Raw | ConvertFrom-Json } else { [PSCustomObject]@{ standby = @{ AC = 1800; DC = 900 }; monitor = @{ AC = 600; DC = 300 }; hibernate = @{ AC = 0; DC = 0 }; ScreenSaveActive = '1' } }
    Invoke-TfxNative powercfg "/change standby-timeout-ac $([int]($s.standby.AC / 60))" | Out-Null; Invoke-TfxNative powercfg "/change standby-timeout-dc $([int]($s.standby.DC / 60))" | Out-Null
    Invoke-TfxNative powercfg "/change monitor-timeout-ac $([int]($s.monitor.AC / 60))" | Out-Null; Invoke-TfxNative powercfg "/change monitor-timeout-dc $([int]($s.monitor.DC / 60))" | Out-Null
    Invoke-TfxNative powercfg "/change hibernate-timeout-ac $([int]($s.hibernate.AC / 60))" | Out-Null; Invoke-TfxNative powercfg "/change hibernate-timeout-dc $([int]($s.hibernate.DC / 60))" | Out-Null
    if ($null -ne $s.ScreenSaveActive) { Set-ItemProperty 'HKCU:\Control Panel\Desktop' ScreenSaveActive "$($s.ScreenSaveActive)" }
    Remove-Item $f -ErrorAction SilentlyContinue; 'Restored.'
}
Add-TfxPro -Id 'sys-reboot-guard' -Cat $T -Mode change -Refs '125' -En 'Block Windows Update auto-restart during bench work (active hours 8-2)' -He 'מניעת אתחול אוטומטי של Windows Update בזמן עבודה' -Plan 'ActiveHoursStart=8, ActiveHoursEnd=2 (18 h window), SetActiveHours; NoAutoRebootWithLoggedOnUsers=1 (policy). Undo with upd-ring-clear.' -Run {
    $k = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; New-Item $k -Force | Out-Null; Set-ItemProperty $k ActiveHoursStart 8 -Type DWord; Set-ItemProperty $k ActiveHoursEnd 2 -Type DWord
    $p = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; New-Item $p -Force | Out-Null; Set-ItemProperty $p NoAutoRebootWithLoggedOnUsers 1 -Type DWord
    'Auto-restart blocked while someone is signed in.'
}

Add-TfxPro -Id 'sys-file-lock' -Cat $T -Refs '58,453' -Params @('Path') -En 'Which process locks this file (cannot delete / in use)' -He 'איזה תהליך נועל את הקובץ (לא ניתן למחוק)' -Run {
    param($a)
    if (-not ('Tfx.RM' -as [type])) {
        Add-Type -Namespace Tfx -Name RM -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct UNIQUE_PROCESS { public int dwProcessId; public System.Runtime.InteropServices.ComTypes.FILETIME ProcessStartTime; }
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] public struct PROCESS_INFO { public UNIQUE_PROCESS Process; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string strAppName; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string strServiceShortName; public int ApplicationType; public uint AppStatus; public uint TSSessionId; [MarshalAs(UnmanagedType.Bool)] public bool bRestartable; }
[DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)] public static extern int RmStartSession(out uint h, int f, string key);
[DllImport("rstrtmgr.dll")] public static extern int RmEndSession(uint h);
[DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)] public static extern int RmRegisterResources(uint h, uint nf, string[] files, uint na, IntPtr a, uint ns, string[] s);
[DllImport("rstrtmgr.dll")] public static extern int RmGetList(uint h, out uint needed, ref uint n, [In, Out] PROCESS_INFO[] info, ref uint reasons);
'@
    }
    $files = if (Test-Path -LiteralPath $a.Path -PathType Container) { @(Get-ChildItem -LiteralPath $a.Path -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 500 | ForEach-Object FullName) } else { @($a.Path) }
    $h = 0; [void][Tfx.RM]::RmStartSession([ref]$h, 0, [guid]::NewGuid().ToString())
    try {
        [void][Tfx.RM]::RmRegisterResources($h, $files.Count, $files, 0, [IntPtr]::Zero, 0, $null)
        $need = 0; $n = 0; $r = 0; [void][Tfx.RM]::RmGetList($h, [ref]$need, [ref]$n, $null, [ref]$r)
        if ($need -eq 0) { 'Nothing holds it open (try again, or it is locked by the kernel / antivirus).'; return }
        $info = New-Object Tfx.RM+PROCESS_INFO[] $need; $n = $need; [void][Tfx.RM]::RmGetList($h, [ref]$need, [ref]$n, $info, [ref]$r)
        $info | ForEach-Object { [PSCustomObject]@{ PID = $_.Process.dwProcessId; App = $_.strAppName; Service = $_.strServiceShortName; Path = (Get-Process -Id $_.Process.dwProcessId -ErrorAction SilentlyContinue).Path } }
    } finally { [void][Tfx.RM]::RmEndSession($h) }
}

Add-TfxPro -Id 'sys-dumps' -Cat $T -Refs '35,127,367' -En 'Analyze blue-screen dumps (stop code, faulting driver)' -He 'ניתוח קבצי מסך כחול (קוד עצירה, דרייבר אשם)' -Params @('DumpFile') -Run {
    param($a)
    $files = if ($a.DumpFile) { @(Get-Item -LiteralPath $a.DumpFile) } else { Get-ChildItem "$env:SystemRoot\Minidump\*.dmp", "$env:SystemRoot\MEMORY.DMP" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 5 }
    if (-not $files) { 'No dumps. Make sure dumps are on (hw-dumps-on).'; return }
    $cdb = @("${env:ProgramFiles(x86)}\Windows Kits\10\Debuggers\x64\cdb.exe", "$env:ProgramFiles\Windows Kits\10\Debuggers\x64\cdb.exe") + @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WindowsApps", "$env:ProgramFiles\WindowsApps" -Recurse -Filter cdb.exe -ErrorAction SilentlyContinue | Where-Object FullName -match 'amd64|x64' | ForEach-Object FullName) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    foreach ($f in $files) {
        "=== $($f.Name) ($($f.LastWriteTime))"
        $b = [IO.File]::ReadAllBytes($f.FullName) | Select-Object -First 0x1000
        if ([Text.Encoding]::ASCII.GetString($b, 0, 8) -match 'PAGEDU64') { "Stop code: 0x{0:X8}  P1 0x{1:X}  P2 0x{2:X}  P3 0x{3:X}  P4 0x{4:X}" -f [BitConverter]::ToUInt32($b, 0x38), [BitConverter]::ToUInt64($b, 0x40), [BitConverter]::ToUInt64($b, 0x48), [BitConverter]::ToUInt64($b, 0x50), [BitConverter]::ToUInt64($b, 0x58) }
        $txt = [Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes($f.FullName)); $drv = [regex]::Matches($txt, '[A-Za-z0-9_\-]{2,40}\.sys') | ForEach-Object Value | Group-Object | Sort-Object Count -Descending | Where-Object { $_.Name -notmatch '^(ntoskrnl|hal|ci|clfs|tm|pshed|kd|cng|fltmgr|ntfs|ksecdd|msrpc|wdf01000|acpi|pci|volmgr|partmgr|disk|classpnp|storport|stornvme|tcpip|ndis|netio|fwpkclnt|win32k\w*|dxgkrnl|dxgmms\d|watchdog|mountmgr|volsnap|fvevol|rdyboost|iorate|spaceport|cmimcext|werkernel|clipsp|ksecpkg|mssecflt)\.sys$' } | Select-Object -First 6
        if ($drv) { "Third-party drivers present in the dump: $(($drv | ForEach-Object Name) -join ', ')" }
        if ($cdb) { (Invoke-TfxNative $cdb "-z `"$($f.FullName)`" -c `"!analyze -v;q`"" 300) -split "`r?`n" | Where-Object { $_ -match 'BUGCHECK_CODE|MODULE_NAME|IMAGE_NAME|FAILURE_BUCKET_ID|PROCESS_NAME|SYMBOL_NAME' } | Select-Object -First 8 }
    }
    if (-not $cdb) { 'For full stack analysis install WinDbg (winget install Microsoft.WinDbg) - it is used automatically.' }
}

# Pro catalog: security (part 4)
$T = 'security'

Add-TfxPro -Id 'sec-tech-footprints' -Cat $T -Mode change -Refs '333,217' -En 'Clean technician footprints before handover' -He 'ניקוי עקבות טכנאי לפני מסירה' -Plan "Clear RDP history (HKCU Terminal Server Client\Default and Servers)`r`nClear Run dialog history (RunMRU) and PowerShell history file`r`nDelete TechFlex temp files in %TEMP% (tfx-*)`r`nList saved credentials (cmdkey) so you can remove yours with sec-cmdkey-delete" -Run {
    Remove-Item 'HKCU:\Software\Microsoft\Terminal Server Client\Default' -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item 'HKCU:\Software\Microsoft\Terminal Server Client\Servers' -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU' -Recurse -Force -ErrorAction SilentlyContinue
    $h = Join-Path $env:APPDATA 'Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt'; if (Test-Path $h) { Clear-Content $h }
    Get-ChildItem $env:TEMP -Filter 'tfx-*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    'Cleaned. Saved credentials still present:'; Invoke-TfxNative cmdkey '/list'
}

Add-TfxPro -Id 'sec-loaner-clean' -Cat $T -Mode change -Refs '217,364' -En 'Loaner laptop sanitizer (Wi-Fi, recent files, Office sign-in)' -He 'ניקוי מחשב השאלה (‏Wi-Fi, קבצים אחרונים, כניסה ל-Office)' -Plan "Delete saved Wi-Fi profiles except the one connected now`r`nClear Recent items and jump lists`r`nClear Office identity cache (HKCU\Software\Microsoft\Office\16.0\Common\Identity)`r`nDoes not touch documents" -Run {
    $cur = ((Invoke-TfxNative netsh 'wlan show interfaces') -split "`r?`n" | Where-Object { $_ -match '^\s+SSID\s+:' } | ForEach-Object { ($_ -split ':', 2)[1].Trim() })
    foreach ($p in (Invoke-TfxNative netsh 'wlan show profiles') -split "`r?`n" | Where-Object { $_ -match 'All User Profile\s+:\s+(.+)$' } | ForEach-Object { $Matches[1].Trim() }) { if ($p -ne $cur) { Invoke-TfxNative netsh "wlan delete profile name=`"$p`"" | Out-Null; "Wi-Fi removed: $p" } }
    Remove-Item "$env:APPDATA\Microsoft\Windows\Recent\*" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item 'HKCU:\Software\Microsoft\Office\16.0\Common\Identity' -Recurse -Force -ErrorAction SilentlyContinue
    'Done. Browser data: sign out of the browser profile manually (or reset the browser).'
}

Add-TfxPro -Id 'sec-logon-timeline' -Cat $T -Refs '339' -En 'Who used this PC: logons, RDP, lock/unlock timeline' -He 'מי השתמש במחשב: כניסות, ‏RDP, נעילה ושחרור' -Run {
    $map = @{ 2 = 'Interactive'; 3 = 'Network'; 7 = 'Unlock'; 10 = 'RDP'; 11 = 'Cached' }
    Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4624, 4778, 4779, 4800, 4801, 4647; StartTime = (Get-Date).AddDays(-7) } -MaxEvents 600 -ErrorAction SilentlyContinue | ForEach-Object {
        $x = [xml]$_.ToXml(); $d = @{}; $x.Event.EventData.Data | ForEach-Object { $d[$_.Name] = $_.'#text' }
        if ($_.Id -eq 4624 -and ([int]$d.LogonType -notin 2, 7, 10, 11 -or $d.TargetUserName -match '\$$|^(SYSTEM|DWM-|UMFD-)')) { return }
        [PSCustomObject]@{ Time = $_.TimeCreated.ToString('MM-dd HH:mm'); Event = switch ($_.Id) { 4624 { "Logon $($map[[int]$d.LogonType])" } 4778 { 'RDP reconnect' } 4779 { 'RDP disconnect' } 4800 { 'Locked' } 4801 { 'Unlocked' } 4647 { 'Logoff' } }; User = $d.TargetUserName; From = "$($d.IpAddress)$($d.ClientAddress)" }
    } | Select-Object -First 80
}

Add-TfxPro -Id 'sec-brute-force' -Cat $T -Refs '220' -En 'Failed logon bursts (RDP/SMB brute force, event 4625)' -He 'ניסיונות כניסה כושלים (מתקפת RDP/SMB, אירוע 4625)' -Run {
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = (Get-Date).AddDays(-3) } -MaxEvents 5000 -ErrorAction SilentlyContinue | ForEach-Object { $x = [xml]$_.ToXml(); $d = @{}; $x.Event.EventData.Data | ForEach-Object { $d[$_.Name] = $_.'#text' }; [PSCustomObject]@{ IP = $d.IpAddress; User = $d.TargetUserName } }
    "Failed logons (3 days): $(@($ev).Count)"
    'Top sources:'; $ev | Group-Object IP | Sort-Object Count -Descending | Select-Object -First 15 Count, Name
    'Top usernames tried:'; $ev | Group-Object User | Sort-Object Count -Descending | Select-Object -First 15 Count, Name
}
Add-TfxPro -Id 'sec-block-ip' -Cat $T -Mode change -Refs '220' -Params @('IP') -En 'Block an attacking IP in the firewall' -He 'חסימת כתובת תוקפת בחומת האש' -Plan 'New-NetFirewallRule "TechFlex block <IP>" Inbound Block RemoteAddress <IP>' -Run { param($a); New-NetFirewallRule -DisplayName "TechFlex block $($a.IP)" -Direction Inbound -RemoteAddress $a.IP -Action Block | Out-Null; "Blocked $($a.IP)." }

Add-TfxPro -Id 'sec-eventlog-size' -Cat $T -Refs '325' -En 'Event log sizes and retention' -He 'גודל יומני אירועים ושמירה' -Run {
    foreach ($l in 'Security', 'System', 'Application', 'Microsoft-Windows-PowerShell/Operational', 'Windows PowerShell') { $g = Get-WinEvent -ListLog $l -ErrorAction SilentlyContinue; if ($g) { [PSCustomObject]@{ Log = $l; MaxMB = [math]::Round($g.MaximumSizeInBytes / 1MB); UsedMB = [math]::Round($g.FileSize / 1MB, 1); Records = $g.RecordCount; Oldest = try { (Get-WinEvent -LogName $l -MaxEvents 1 -Oldest -ErrorAction Stop).TimeCreated } catch { '' } } } }
}
Add-TfxPro -Id 'sec-eventlog-grow' -Cat $T -Mode change -Refs '325' -En 'Grow event logs for forensics (Security 512 MB, others 128 MB)' -He 'הגדלת יומני אירועים לחקירה' -Plan "wevtutil sl Security /ms:536870912`r`nwevtutil sl System|Application|Microsoft-Windows-PowerShell/Operational /ms:134217728" -Run {
    Invoke-TfxNative wevtutil 'sl Security /ms:536870912'
    foreach ($l in 'System', 'Application', 'Microsoft-Windows-PowerShell/Operational') { Invoke-TfxNative wevtutil "sl `"$l`" /ms:134217728" }
    'Done.'
}

Add-TfxPro -Id 'sec-usb-history' -Cat $T -Refs '170' -En 'USB storage history (every drive ever connected)' -He 'היסטוריית התקני USB (כל כונן שחובר)' -Run {
    Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Enum\USBSTOR' -ErrorAction SilentlyContinue | ForEach-Object {
        $dev = $_.PSChildName
        Get-ChildItem $_.PSPath | ForEach-Object {
            $p = Get-ItemProperty $_.PSPath
            $last = try { (Get-PnpDeviceProperty -InstanceId "USBSTOR\$dev\$($_.PSChildName)" -KeyName 'DEVPKEY_Device_LastArrivalDate' -ErrorAction Stop).Data } catch { $null }
            $first = try { (Get-PnpDeviceProperty -InstanceId "USBSTOR\$dev\$($_.PSChildName)" -KeyName 'DEVPKEY_Device_FirstInstallDate' -ErrorAction Stop).Data } catch { $null }
            [PSCustomObject]@{ Device = $p.FriendlyName; Serial = ($_.PSChildName -split '&')[0]; FirstSeen = $first; LastSeen = $last }
        }
    } | Sort-Object LastSeen -Descending
}

Add-TfxPro -Id 'sec-incident-snapshot' -Cat $T -Refs '28,160' -En 'Incident response snapshot (processes, connections, DNS, new files)' -He 'תמונת מצב לאירוע אבטחה (תהליכים, חיבורים, DNS, קבצים חדשים)' -Run {
    $d = Join-Path (Get-TfxReportDir) ("incident-{0}-{1:yyyyMMdd-HHmmss}" -f $env:COMPUTERNAME, (Get-Date)); New-Item -ItemType Directory $d -Force | Out-Null
    Get-CimInstance Win32_Process | Select-Object ProcessId, ParentProcessId, Name, CommandLine, CreationDate | Export-Csv "$d\processes.csv" -NoTypeInformation -Encoding UTF8
    Get-NetTCPConnection -ErrorAction SilentlyContinue | Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, State, OwningProcess, @{ n = 'Process'; e = { (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName } } | Export-Csv "$d\connections.csv" -NoTypeInformation -Encoding UTF8
    Get-DnsClientCache -ErrorAction SilentlyContinue | Select-Object Entry, Data | Export-Csv "$d\dns-cache.csv" -NoTypeInformation -Encoding UTF8
    Get-SmbShare -ErrorAction SilentlyContinue | Export-Csv "$d\smb-shares.csv" -NoTypeInformation -Encoding UTF8
    Get-ScheduledTask | Where-Object TaskPath -notmatch '^\\Microsoft\\' | Select-Object TaskPath, TaskName, State, @{ n = 'Run'; e = { ($_.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join ' ; ' } } | Export-Csv "$d\tasks.csv" -NoTypeInformation -Encoding UTF8
    $new = foreach ($root in $env:TEMP, $env:APPDATA, $env:LOCALAPPDATA, 'C:\ProgramData', 'C:\Users\Public') { Get-ChildItem $root -Recurse -File -Include *.exe, *.dll, *.ps1, *.bat, *.vbs, *.js, *.hta, *.scr -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt (Get-Date).AddHours(-24) } | Select-Object FullName, Length, LastWriteTime, @{ n = 'Signer'; e = { Get-TfxSigned $_.FullName } }, @{ n = 'SHA256'; e = { (Get-FileHash $_.FullName -ErrorAction SilentlyContinue).Hash } } }
    $new | Export-Csv "$d\new-executables-24h.csv" -NoTypeInformation -Encoding UTF8
    Compress-Archive -Path "$d\*" -DestinationPath "$d.zip" -Force
    "Evidence saved: $d.zip"
    "New executables/scripts in the last 24 h: $(@($new).Count)"; $new | Where-Object Signer -ne 'Microsoft' | Select-Object -First 25 FullName, Signer
}
Add-TfxPro -Id 'sec-isolate' -Cat $T -Mode change -Refs '28' -En 'Isolate this PC from the network (all adapters off)' -He 'בידוד המחשב מהרשת (כיבוי כל הכרטיסים)' -Plan 'Disable-NetAdapter on every physical adapter. Remote support disconnects too! Undo: sec-isolate-off (locally).' -Run { Get-NetAdapter -Physical | Disable-NetAdapter -Confirm:$false; 'All physical adapters disabled.' }
Add-TfxPro -Id 'sec-isolate-off' -Cat $T -Mode change -Refs '28' -En 'Reconnect after isolation' -He 'חיבור מחדש אחרי בידוד' -Plan 'Enable-NetAdapter on every physical adapter' -Run { Get-NetAdapter -Physical | Enable-NetAdapter -Confirm:$false; 'Adapters enabled.' }

Add-TfxPro -Id 'sec-drivers-byovd' -Cat $T -Refs '86' -En 'Loaded drivers: unsigned and known-vulnerable (BYOVD)' -He 'דרייברים טעונים: לא חתומים ופגיעים ידועים' -Run {
    $bad = 'rtcore64|gdrv|dbutil_2_3|asrdrv|winring0|iqvw64e|ene\.sys|mhyprot|aswarpot|kprocesshacker|procexp152|cpuz1|atillk64|gmer|zamguard|amifldrv|bsmi|phymem|rwdrv|nicm|nvflash|piddrv|speedfan|asio|semav6msr|directio|elrawdsk|hwos2ec|truesight|viragt'
    "Vulnerable driver blocklist on: $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config' 'VulnerableDriverBlocklistEnable')"
    Get-CimInstance Win32_SystemDriver | Where-Object State -eq 'Running' | ForEach-Object {
        $p = $_.PathName -replace '^\\\?\?\\', '' -replace '^\\SystemRoot', $env:SystemRoot -replace '^system32', "$env:SystemRoot\System32"
        $s = Get-TfxSigned $p
        if ($s -ne 'Microsoft' -or $p -match $bad) { [PSCustomObject]@{ Driver = $_.Name; Signer = $s; KnownVulnerable = ($p -match $bad); Path = $p } }
    } | Sort-Object KnownVulnerable -Descending
}

Add-TfxPro -Id 'sec-verifier-on' -Cat $T -Mode change -Refs '86,322' -En 'Driver Verifier on 3rd-party drivers (auto-off after 2 boots)' -He 'Driver Verifier על דרייברים חיצוניים (כיבוי אוטומטי אחרי 2 אתחולים)' -Plan "verifier /standard /driver <every running non-Microsoft .sys>`r`nScheduled task 'TechFlex Verifier Guard' at startup: counts boots in %ProgramData%\TechFlex\verifier.cnt and runs verifier /reset at the 3rd boot`r`nExpect a blue screen naming the bad driver; minidumps are kept." -Run {
    $drv = Get-CimInstance Win32_SystemDriver | Where-Object State -eq 'Running' | ForEach-Object { $p = $_.PathName -replace '^\\\?\?\\', '' -replace '^\\SystemRoot', $env:SystemRoot -replace '^system32', "$env:SystemRoot\System32"; if ((Get-TfxSigned $p) -notin 'Microsoft', 'MISSING') { Split-Path $p -Leaf } } | Select-Object -Unique
    if (-not $drv) { 'No third-party drivers running.'; return }
    Invoke-TfxNative verifier "/standard /driver $($drv -join ' ')"
    $dir = Join-Path $env:ProgramData 'TechFlex'; New-Item -ItemType Directory $dir -Force | Out-Null; Set-Content "$dir\verifier.cnt" 0
    $cmd = "`$f='$dir\verifier.cnt'; `$n=[int](Get-Content `$f)+1; Set-Content `$f `$n; if (`$n -ge 3) { verifier /reset; Unregister-ScheduledTask -TaskName 'TechFlex Verifier Guard' -Confirm:`$false }"
    Register-ScheduledTask -TaskName 'TechFlex Verifier Guard' -Action (New-ScheduledTaskAction -Execute powershell.exe -Argument "-NoProfile -WindowStyle Hidden -Command `"$cmd`"") -Trigger (New-ScheduledTaskTrigger -AtStartup) -User SYSTEM -RunLevel Highest -Force | Out-Null
    "Verifier armed for: $($drv -join ', '). Reboot to start. It turns itself off on the 3rd boot."
}
Add-TfxPro -Id 'sec-verifier-off' -Cat $T -Mode change -Refs '86,322' -En 'Turn Driver Verifier off now' -He 'כיבוי Driver Verifier מיד' -Plan 'verifier /reset; remove TechFlex Verifier Guard task' -Run { Invoke-TfxNative verifier '/reset'; Unregister-ScheduledTask -TaskName 'TechFlex Verifier Guard' -Confirm:$false -ErrorAction SilentlyContinue; 'Reboot to finish.' }

Add-TfxPro -Id 'sec-password-gen' -Cat $T -Sensitive -Refs '355' -En 'Generate easy-to-read strong passwords' -He 'יצירת סיסמאות חזקות וקלות לקריאה' -Run {
    $chars = 'ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789!@#$%*-_+='.ToCharArray()
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    1..5 | ForEach-Object { $b = [byte[]]::new(16); $rng.GetBytes($b); -join ($b | ForEach-Object { $chars[$_ % $chars.Length] }) }
    '(no 0/O, 1/l/I) - pick one and store it in the vault.'
}

Add-TfxPro -Id 'sec-wifi-key' -Cat $T -Sensitive -Refs '256' -En 'Show the saved Wi-Fi password of the current network (+ QR text)' -He 'הצגת סיסמת ה-Wi-Fi השמורה של הרשת הנוכחית (וטקסט QR)' -Run {
    $ssid = ((Invoke-TfxNative netsh 'wlan show interfaces') -split "`r?`n" | Where-Object { $_ -match '^\s+SSID\s+:' } | Select-Object -First 1) -replace '^\s+SSID\s+:\s*', ''
    if (-not $ssid) { 'Not connected to Wi-Fi.'; return }
    $raw = Invoke-TfxNative netsh "wlan show profile name=`"$ssid`" key=clear"
    $key = (($raw -split "`r?`n") | Where-Object { $_ -match 'Key Content' }) -replace '^.*:\s*', ''
    $auth = if ($raw -match 'WPA3') { 'SAE' } else { 'WPA' }
    "SSID: $ssid"; "Password: $key"
    "QR payload (any QR app): WIFI:T:$auth;S:$($ssid -replace '([\\;,:"])', '\$1');P:$($key -replace '([\\;,:"])', '\$1');;"
}

Add-TfxPro -Id 'sec-kerberos' -Cat $T -Refs '246,424' -En 'Kerberos tickets and Entra PRT' -He 'כרטיסי Kerberos ו-PRT של Entra' -Run {
    Invoke-TfxNative klist
    (Invoke-TfxNative dsregcmd '/status') -split "`r?`n" | Where-Object { $_ -match 'AzureAdPrt|AzureAdJoined|DomainJoined|TgtUpdateTime|OnPremTgt|CloudTgt' }
}

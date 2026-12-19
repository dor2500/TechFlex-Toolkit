# Pro catalog: enterprise, MSP, deployment
$T = 'enterprise'

Add-TfxPro -Id 'ent-domain' -Cat $T -Refs '261,372' -En 'Domain / workgroup membership, DC, site, time source' -He 'חברות בדומיין/קבוצת עבודה, בקר, אתר, מקור זמן' -Run {
    $cs = Get-CimInstance Win32_ComputerSystem
    [PSCustomObject]@{ Computer = $cs.Name; DomainJoined = $cs.PartOfDomain; Domain = $cs.Domain; Role = @('Standalone WS', 'Member WS', 'Standalone Server', 'Member Server', 'Backup DC', 'Primary DC')[[int]$cs.DomainRole] }
    if ($cs.PartOfDomain) { Invoke-TfxNative nltest "/dsgetdc:$($cs.Domain)" 30; Invoke-TfxNative nltest '/dsgetsite' 15; Invoke-TfxNative w32tm '/query /source' 10 }
}
Add-TfxPro -Id 'ent-join' -Cat $T -Mode change -Refs '261' -Params @('Domain', 'NewName', 'OU') -En 'Join a domain (optional rename / OU)' -He 'צירוף לדומיין (שינוי שם / OU אופציונלי)' -Plan 'Add-Computer -DomainName <Domain> [-NewName <NewName>] [-OUPath <OU>] -Credential (asks for domain admin). Restart needed.' -Run {
    param($a)
    $c = Get-Credential -Message "Account allowed to join $($a.Domain)"
    $p = @{ DomainName = $a.Domain; Credential = $c; Force = $true; ErrorAction = 'Stop' }; if ($a.NewName) { $p.NewName = $a.NewName }; if ($a.OU) { $p.OUPath = $a.OU }
    Add-Computer @p; 'Joined. Restart to finish.'
}
Add-TfxPro -Id 'ent-rename' -Cat $T -Mode change -Refs '261,96' -Params @('NewName') -En 'Rename this computer' -He 'שינוי שם המחשב' -Plan 'Rename-Computer -NewName <NewName> (domain PC asks for credentials). Restart needed.' -Run { param($a); if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { Rename-Computer -NewName $a.NewName -DomainCredential (Get-Credential) -Force } else { Rename-Computer -NewName $a.NewName -Force }; 'Restart to apply.' }
Add-TfxPro -Id 'ent-admin-shares' -Cat $T -Refs '297' -En 'RMM / PDQ readiness: C$ / ADMIN$, RemoteRegistry, WMI, LocalAccountTokenFilterPolicy' -He 'מוכנות ל-RMM/PDQ: ‏C$/ADMIN$, ‏RemoteRegistry, ‏WMI' -Run {
    Get-SmbShare -Special $true -ErrorAction SilentlyContinue | Select-Object Name, Path
    "AutoShareWks: $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' 'AutoShareWks')  (0 = admin shares off)"
    "LocalAccountTokenFilterPolicy: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'LocalAccountTokenFilterPolicy')  (1 = local admins work remotely)"
    Get-Service RemoteRegistry, LanmanServer, Winmgmt, WinRM -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-NetFirewallRule -Enabled True -ErrorAction SilentlyContinue | Where-Object { $_.DisplayGroup -match 'File and Printer Sharing|Windows Management Instrumentation|Remote Service Management|Remote Event Log' } | Group-Object DisplayGroup | Select-Object Count, Name
}
Add-TfxPro -Id 'ent-admin-shares-on' -Cat $T -Mode change -Refs '297' -En 'Enable RMM / PDQ remote management (admin shares, WMI, RemoteRegistry)' -He 'הפעלת ניהול מרחוק ל-RMM/PDQ' -Plan "AutoShareWks=1 (restart LanmanServer)`r`nRemoteRegistry Automatic + start`r`nFirewall groups: File and Printer Sharing, WMI, Remote Service Management, Remote Event Log Management (Domain/Private)`r`nLocalAccountTokenFilterPolicy=1 only if not domain-joined" -Run {
    Remove-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' AutoShareWks -ErrorAction SilentlyContinue; Restart-Service LanmanServer -Force
    Set-Service RemoteRegistry -StartupType Automatic; Start-Service RemoteRegistry
    foreach ($g in 'File and Printer Sharing', 'Windows Management Instrumentation (WMI)', 'Remote Service Management', 'Remote Event Log Management') { Enable-NetFirewallRule -DisplayGroup $g -ErrorAction SilentlyContinue; Get-NetFirewallRule -DisplayGroup $g -ErrorAction SilentlyContinue | Set-NetFirewallRule -Profile Domain, Private -ErrorAction SilentlyContinue }
    if (-not (Get-CimInstance Win32_ComputerSystem).PartOfDomain) { Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' LocalAccountTokenFilterPolicy 1 -Type DWord }
    'Remote management enabled.'
}
Add-TfxPro -Id 'ent-share-access' -Cat $T -Refs '337' -Params @('Share', 'User') -En 'SMB share + NTFS effective access for a user' -He 'הרשאות שיתוף ו-NTFS אפקטיביות למשתמש' -Run {
    param($a)
    $s = Get-SmbShare -Name $a.Share -ErrorAction Stop
    'Share permissions:'; Get-SmbShareAccess -Name $a.Share | Select-Object AccountName, AccessControlType, AccessRight
    'NTFS permissions:'; (Get-Acl -LiteralPath $s.Path).Access | Select-Object IdentityReference, FileSystemRights, AccessControlType, IsInherited
    if ($a.User) {
        try { $id = New-Object Security.Principal.WindowsIdentity($a.User); "Groups of $($a.User): $(($id.Groups | ForEach-Object { try { $_.Translate([Security.Principal.NTAccount]).Value } catch { } }) -join ', ')" } catch { "Cannot resolve groups for $($a.User) here (needs S4U / domain): compare names above manually." }
        'Effective access = the MORE restrictive of share and NTFS for the groups above.'
    }
}
Add-TfxPro -Id 'ent-rds-grace' -Cat $T -Refs '335' -En 'RDS licensing grace period / licensing mode (server)' -He 'תקופת חסד ורישוי RDS (שרת)' -Run {
    $g = Get-CimInstance -Namespace root\cimv2\terminalservices Win32_TerminalServiceSetting -ErrorAction SilentlyContinue
    if (-not $g) { 'Not an RD Session Host.'; return }
    "Licensing mode: $(@{ 2 = 'Per Device'; 4 = 'Per User'; 5 = 'Not configured' }[[int]$g.LicensingType])  License server: $((Invoke-CimMethod -InputObject $g -MethodName GetSpecifiedLicenseServerList -ErrorAction SilentlyContinue).SpecifiedLSList -join ', ')"
    $d = (Invoke-CimMethod -Namespace root\cimv2\terminalservices -ClassName Win32_TerminalServiceSetting -MethodName GetGracePeriodDays -ErrorAction SilentlyContinue).DaysLeft; "Grace days left: $d"
}
Add-TfxPro -Id 'ent-avma' -Cat $T -Refs '335' -En 'Windows Server licensing: edition, AVMA, evaluation expiry' -He 'רישוי Windows Server: מהדורה, ‏AVMA, תפוגת ניסיון' -Run {
    "Edition: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'EditionID')  Product: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'ProductName')"
    (Invoke-TfxNative cscript "//nologo $env:SystemRoot\System32\slmgr.vbs /dlv" 60) -split "`r?`n" | Where-Object { $_ -match 'Name|Description|License Status|Timebased|remaining|Product Key Channel|AVMA' }
    if ((Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'EditionID') -match 'Eval') { 'Evaluation edition: convert with DISM /online /Set-Edition:ServerStandard /ProductKey:<key> /AcceptEula' }
    "Hyper-V guest: $((Get-CimInstance Win32_ComputerSystem).Model -match 'Virtual')  (AVMA keys work only on Datacenter hosts)"
}
Add-TfxPro -Id 'ent-wef' -Cat $T -Mode change -Refs '394' -Params @('Collector') -En 'Configure Windows Event Forwarding to a collector (source-initiated)' -He 'הגדרת העברת אירועים לשרת אוסף (WEF)' -Plan "winrm quickconfig -quiet`r`nPolicy EventLog\EventForwarding\SubscriptionManager = Server=http://<Collector>:5985/wsman/SubscriptionManager/WEC,Refresh=60`r`nAdd NETWORK SERVICE to Event Log Readers (Security log access)`r`ngpupdate" -Run {
    param($a)
    Invoke-TfxNative winrm 'quickconfig -quiet' | Out-Null
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\EventLog\EventForwarding\SubscriptionManager'; New-Item $k -Force | Out-Null; Set-ItemProperty $k '1' "Server=http://$($a.Collector):5985/wsman/SubscriptionManager/WEC,Refresh=60"
    Add-LocalGroupMember -SID 'S-1-5-32-573' -Member 'NT AUTHORITY\NETWORK SERVICE' -ErrorAction SilentlyContinue
    Invoke-TfxNative gpupdate '/force /target:computer' 180 | Out-Null; 'Done. On the collector: wecutil qc and create a source-initiated subscription.'
}
Add-TfxPro -Id 'ent-oem-branding' -Cat $T -Mode change -Refs '329' -Params @('Company', 'Phone', 'Url', 'Hours') -En 'MSP support branding (System > About: your name, phone, site)' -He 'מיתוג תמיכה (מערכת > אודות: שם, טלפון, אתר)' -Plan 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation: Manufacturer=<Company>, SupportPhone=<Phone>, SupportURL=<Url>, SupportHours=<Hours> (Model unchanged)' -Run { param($a); $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'; New-Item $k -Force | Out-Null; if ($a.Company) { Set-ItemProperty $k Manufacturer $a.Company }; if ($a.Phone) { Set-ItemProperty $k SupportPhone $a.Phone }; if ($a.Url) { Set-ItemProperty $k SupportURL $a.Url }; if ($a.Hours) { Set-ItemProperty $k SupportHours $a.Hours }; Get-ItemProperty $k | Select-Object Manufacturer, Model, SupportPhone, SupportURL, SupportHours }
Add-TfxPro -Id 'ent-rustdesk-server' -Cat $T -Mode change -Refs '241' -Params @('IdServer', 'Key') -En 'Point RustDesk at your own server (ID/relay + public key)' -He 'הפניית RustDesk לשרת שלך (ID/Relay ומפתח)' -Plan "Write custom-rendezvous-server=<IdServer>, relay-server=<IdServer>, key=<Key> to %APPDATA%\RustDesk\config\RustDesk2.toml [options] and the service profile copy`r`nNo unattended password is set" -Run {
    param($a)
    $body = "rendezvous_server = '$($a.IdServer):21116'`nnat_type = 1`nserial = 0`n`n[options]`ncustom-rendezvous-server = '$($a.IdServer)'`nrelay-server = '$($a.IdServer)'`nkey = '$($a.Key)'`n"
    foreach ($d in "$env:APPDATA\RustDesk\config", "$env:SystemRoot\ServiceProfiles\LocalService\AppData\Roaming\RustDesk\config") { New-Item -ItemType Directory $d -Force -ErrorAction SilentlyContinue | Out-Null; $f = "$d\RustDesk2.toml"; if (Test-Path $f) { Copy-Item $f "$f.bak" -Force }; Set-Content $f $body -Encoding UTF8 -ErrorAction SilentlyContinue; "Wrote $f" }
    Get-Service RustDesk -ErrorAction SilentlyContinue | Restart-Service -Force -ErrorAction SilentlyContinue; 'Restart the RustDesk app.'
}
Add-TfxPro -Id 'ent-remote-agent' -Cat $T -Refs '241,462' -En 'Remote support agents status (AnyDesk / RustDesk services, IDs, start type)' -He 'מצב סוכני תמיכה מרחוק (AnyDesk/RustDesk)' -Run {
    Get-Service AnyDesk, RustDesk -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    $ad = "$env:ProgramData\AnyDesk\system.conf"; if (Test-Path $ad) { "AnyDesk ID: $(((Get-Content $ad) | Where-Object { $_ -match '^ad\.anynet\.id=' }) -replace '.*=', '')" }
    $rd = "$env:APPDATA\RustDesk\config\RustDesk.toml"; if (Test-Path $rd) { "RustDesk ID: $(((Get-Content $rd) | Where-Object { $_ -match '^id\s*=' }) -replace ".*=\s*'?([^']*)'?", '$1')" }
    'TechFlex embeds both apps; unattended passwords are never set by TechFlex - set them yourself in the app if needed.'
}
Add-TfxPro -Id 'ent-baseline-fleet' -Cat $T -Refs '251,376' -Params @('BaselineFile') -En 'Compare with a healthy reference PC baseline (from another machine)' -He 'השוואה לתמונת מצב של מחשב תקין (ממחשב אחר)' -Run { param($a); Invoke-TfxPro -Id 'sec-baseline-diff' -Arguments @{ BaselineFile = $a.BaselineFile } }
Add-TfxPro -Id 'ent-bsod-webhook' -Cat $T -Mode change -Refs '359' -Params @('WebhookUrl') -En 'Alert a webhook (Teams/Slack/Discord) on blue screen or power loss' -He 'התראה ל-Webhook ‏(Teams/Slack/Discord) על מסך כחול או נפילת חשמל' -Plan "Scheduled task 'TechFlex Crash Alert' (SYSTEM) triggered by System events 1001 (BugCheck) and 41 (Kernel-Power)`r`nIt POSTs {text: '<PC> crashed: <first line>'} to <WebhookUrl> (stored in %ProgramData%\TechFlex\webhook.txt)" -Run {
    param($a)
    if ("$($a.WebhookUrl)" -notmatch '^https://[^\s''"`]+$') { throw 'WebhookUrl must be an https:// address.' }
    $dir = Get-TfxDataDir; Set-Content "$dir\webhook.txt" $a.WebhookUrl
    $s = @'
$u = Get-Content "$env:ProgramData\TechFlex\webhook.txt" -Raw
$e = Get-WinEvent -FilterHashtable @{LogName='System'; Id=1001,41} -MaxEvents 1
$t = "$env:COMPUTERNAME - $($e.TimeCreated): $(($e.Message -split "`n")[0])"
$b = @{ text = $t; content = $t } | ConvertTo-Json
Invoke-RestMethod -Uri $u.Trim() -Method Post -Body $b -ContentType 'application/json'
'@
    Set-Content "$dir\crash-alert.ps1" $s -Encoding UTF8
    $xml = @"
<?xml version="1.0" encoding="UTF-16"?><Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task"><Triggers><EventTrigger><Enabled>true</Enabled><Subscription>&lt;QueryList&gt;&lt;Query Id="0" Path="System"&gt;&lt;Select Path="System"&gt;*[System[(EventID=1001 and Provider[@Name='Microsoft-Windows-WER-SystemErrorReporting']) or EventID=41]]&lt;/Select&gt;&lt;/Query&gt;&lt;/QueryList&gt;</Subscription><Delay>PT2M</Delay></EventTrigger></Triggers><Principals><Principal id="Author"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals><Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><StartWhenAvailable>true</StartWhenAvailable><RunOnlyIfNetworkAvailable>true</RunOnlyIfNetworkAvailable><ExecutionTimeLimit>PT5M</ExecutionTimeLimit></Settings><Actions Context="Author"><Exec><Command>powershell.exe</Command><Arguments>-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "$dir\crash-alert.ps1"</Arguments></Exec></Actions></Task>
"@
    Register-ScheduledTask -TaskName 'TechFlex Crash Alert' -Xml $xml -Force | Out-Null; 'Armed. Remove: Unregister-ScheduledTask "TechFlex Crash Alert".'
}
Add-TfxPro -Id 'ent-rule' -Cat $T -Mode change -Refs '110' -Params @('EventLog', 'EventId', 'ProTool') -En 'If-this-then-fix: run a TechFlex fix when an event appears' -He 'אם-אז: הרצת תיקון של TechFlex כשאירוע מופיע' -Plan "Scheduled task 'TechFlex Rule <EventId>' (SYSTEM) on <EventLog> event <EventId> that runs: powershell -File TechFlex-Toolkit.ps1 -Pro <ProTool> -Json (output in %ProgramData%\TechFlex\rules.log)`r`nTechFlex must stay at its current path (copy it to the PC first if it runs from USB)" -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $main = Join-Path $root 'TechFlex-Toolkit.ps1'
    if (-not (Get-TfxProFeatures | Where-Object Id -eq $a.ProTool)) { throw "Unknown tool $($a.ProTool)" }
    if ("$($a.EventLog)" -notmatch '^[\w\-/ ]{1,100}$') { throw "Invalid event log name: $($a.EventLog)" }
    # The task runs as SYSTEM, so TechFlex must sit where only administrators can change it.
    if (-not (Test-TfxAdminOnlyWritable $root)) { throw "TechFlex is in a folder that non-admin programs can change ($root). Copy it to C:\Program Files\TechFlex and run this from there." }
    $dir = Get-TfxDataDir
    $q = "&lt;QueryList&gt;&lt;Query Id=`"0`" Path=`"$($a.EventLog)`"&gt;&lt;Select Path=`"$($a.EventLog)`"&gt;*[System[EventID=$([int]$a.EventId)]]&lt;/Select&gt;&lt;/Query&gt;&lt;/QueryList&gt;"
    $xml = "<?xml version=`"1.0`" encoding=`"UTF-16`"?><Task version=`"1.2`" xmlns=`"http://schemas.microsoft.com/windows/2004/02/mit/task`"><Triggers><EventTrigger><Enabled>true</Enabled><Subscription>$q</Subscription></EventTrigger></Triggers><Principals><Principal id=`"Author`"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals><Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><ExecutionTimeLimit>PT30M</ExecutionTimeLimit></Settings><Actions Context=`"Author`"><Exec><Command>cmd.exe</Command><Arguments>/c powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$main`" -Pro $($a.ProTool) -Json &gt;&gt; `"$dir\rules.log`" 2&gt;&amp;1</Arguments></Exec></Actions></Task>"
    Register-ScheduledTask -TaskName "TechFlex Rule $($a.EventId) $($a.ProTool)" -Xml $xml -Force | Out-Null; "Rule armed: $($a.EventLog) #$($a.EventId) -> $($a.ProTool)"
}
Add-TfxPro -Id 'ent-rules-list' -Cat $T -Refs '110,64' -En 'List TechFlex rules, alerts and maintenance tasks' -He 'רשימת כללים, התראות ומשימות תחזוקה של TechFlex' -Run { Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object TaskName -like 'TechFlex*' | Select-Object TaskName, State, @{ n = 'Last'; e = { ($_ | Get-ScheduledTaskInfo).LastRunTime } }, @{ n = 'Result'; e = { ($_ | Get-ScheduledTaskInfo).LastTaskResult } } }
Add-TfxPro -Id 'ent-maintenance-agent' -Cat $T -Mode change -Refs '64' -En 'Monthly self-healing maintenance task (safe fixes + report)' -He 'משימת תחזוקה חודשית (תיקונים בטוחים ודוח)' -Plan "Scheduled task 'TechFlex Monthly Maintenance' (SYSTEM, 1st of month 03:00, wake not forced) running TechFlex-Toolkit.ps1 -Pro with: sto-reclaim, upd-scan-now, sto-trim-fix, sto-sfc-verify, sec-defender, sto-smart, sys-reboots`r`nOutput appended to %ProgramData%\TechFlex\maintenance.log. TechFlex must be on the PC (copy it from the USB)." -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $main = Join-Path $root 'TechFlex-Toolkit.ps1'
    if ((Get-Item $root).PSDrive.Root -ne 'C:\' -and (Get-Partition -DriveLetter ($root[0]) -ErrorAction SilentlyContinue | Get-Disk).BusType -eq 'USB') { throw 'TechFlex runs from USB. Copy the folder to C:\Program Files\TechFlex first and run this from there.' }
    if (-not (Test-TfxAdminOnlyWritable $root)) { throw "TechFlex is in a folder that non-admin programs can change ($root). Copy it to C:\Program Files\TechFlex and run this from there." }
    $dir = Get-TfxDataDir
    $tr = New-ScheduledTaskTrigger -Weekly -WeeksInterval 4 -DaysOfWeek Sunday -At 03:00
    $act = New-ScheduledTaskAction -Execute cmd.exe -Argument "/c powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$main`" -Pro sto-reclaim,upd-scan-now,sto-trim-fix,sto-sfc-verify,sec-defender,sto-smart,sys-reboots -Json >> `"$dir\maintenance.log`" 2>&1"
    Register-ScheduledTask -TaskName 'TechFlex Monthly Maintenance' -Action $act -Trigger $tr -User SYSTEM -RunLevel Highest -Settings (New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 3)) -Force | Out-Null
    'Scheduled every 4 weeks (Sunday 03:00).'
}
Add-TfxPro -Id 'ent-sysprep-appx' -Cat $T -Refs '31' -En 'Sysprep blockers: per-user AppX packages not provisioned' -He 'חוסמי Sysprep: חבילות AppX למשתמש בודד' -Run {
    $prov = (Get-AppxProvisionedPackage -Online).DisplayName
    Get-AppxPackage -AllUsers | Where-Object { -not $_.IsFramework -and $_.SignatureKind -ne 'System' -and $_.Name -notin $prov -and $_.NonRemovable -eq $false } | Select-Object Name, Version, @{ n = 'Users'; e = { ($_.PackageUserInformation.UserSecurityId.Username) -join ',' } } | Select-Object -First 40
    $log = "$env:SystemRoot\System32\Sysprep\Panther\setupact.log"; if (Test-Path $log) { 'Last sysprep errors:'; Select-String -Path $log -Pattern 'Error|0x80073cf2' | Select-Object -Last 8 | ForEach-Object Line }
    "Generalize count left: $(Get-TfxRegValue 'HKLM:\SYSTEM\Setup\Status\SysprepStatus' 'GeneralizationState')"
}
Add-TfxPro -Id 'ent-sysprep-fix' -Cat $T -Mode change -Refs '31' -En 'Remove per-user AppX that block Sysprep' -He 'הסרת חבילות AppX שחוסמות Sysprep' -Plan 'Remove-AppxPackage -AllUsers for every non-system, non-framework package installed for a user but not provisioned (store apps the user added). Do this only on an image you are about to sysprep.' -Run {
    $prov = (Get-AppxProvisionedPackage -Online).DisplayName
    Get-AppxPackage -AllUsers | Where-Object { -not $_.IsFramework -and $_.SignatureKind -ne 'System' -and $_.Name -notin $prov -and $_.NonRemovable -eq $false } | ForEach-Object { try { Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction Stop; "Removed $($_.Name)" } catch { "$($_.Name): $($_.Exception.Message.Split("`n")[0])" } }
}
Add-TfxPro -Id 'ent-sysprep-run' -Cat $T -Mode change -Refs '31' -Params @('Unattend') -En 'Generalize with Sysprep (OOBE, shutdown) for imaging' -He 'Sysprep להכנת תמונת מערכת (OOBE וכיבוי)' -Plan 'sysprep.exe /generalize /oobe /shutdown [/unattend:<Unattend>]. The PC shuts down; capture it with DISM /Capture-Image from WinPE.' -Run { param($a); $u = if ($a.Unattend) { " /unattend:`"$($a.Unattend)`"" } else { '' }; Start-Process "$env:SystemRoot\System32\Sysprep\sysprep.exe" "/generalize /oobe /shutdown$u"; 'Sysprep started.' }
Add-TfxPro -Id 'ent-capture-wim' -Cat $T -Refs '31,24' -En 'How to capture install.wim (commands for WinPE)' -He 'איך ללכוד install.wim (פקודות ל-WinPE)' -Run {
    'Boot WinPE (or the Windows ISO: Shift+F10), then:'
    '  diskpart > list vol    (find the Windows volume, e.g. D:, and the USB, e.g. E:)'
    '  dism /Capture-Image /ImageFile:E:\install.wim /CaptureDir:D:\ /Name:"Golden" /Compress:max /CheckIntegrity'
    '  (optional) dism /Export-Image /SourceImageFile:E:\install.wim /SourceIndex:1 /DestinationImageFile:E:\install.esd /Compress:recovery'
    'Copy install.wim into the ISO sources folder (or a Ventoy USB) to deploy.'
}
Add-TfxPro -Id 'ent-app-assoc-export' -Cat $T -Refs '268' -En 'Export default app associations (AppAssoc.xml)' -He 'ייצוא שיוכי אפליקציות ברירת מחדל (AppAssoc.xml)' -Run { $f = Join-Path (Get-TfxReportDir) 'AppAssoc.xml'; Invoke-TfxNative dism "/Online /Export-DefaultAppAssociations:`"$f`""; "Saved $f" }
Add-TfxPro -Id 'ent-app-assoc-import' -Cat $T -Mode change -Refs '268' -Params @('File') -En 'Import default app associations for new users (+ policy)' -He 'ייבוא שיוכי אפליקציות למשתמשים חדשים' -Plan "dism /Online /Import-DefaultAppAssociations:<File> (applies to new profiles)`r`nCopy to %ProgramData%\TechFlex\AppAssoc.xml and set policy DefaultAssociationsConfiguration (applies at every logon)" -Run { param($a); Invoke-TfxNative dism "/Online /Import-DefaultAppAssociations:`"$($a.File)`""; $d = Join-Path $env:ProgramData 'TechFlex'; New-Item -ItemType Directory $d -Force | Out-Null; Copy-Item $a.File "$d\AppAssoc.xml" -Force; $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; New-Item $k -Force | Out-Null; Set-ItemProperty $k DefaultAssociationsConfiguration "$d\AppAssoc.xml"; 'Imported + policy set.' }
Add-TfxPro -Id 'ent-wifi-export' -Cat $T -Refs '277,10' -Sensitive -En 'Export all Wi-Fi profiles (with keys) for migration' -He 'ייצוא כל פרופילי ה-Wi-Fi (עם סיסמאות) להעברה' -Run { $d = Join-Path (Get-TfxReportDir) "wifi-$env:COMPUTERNAME"; New-Item -ItemType Directory $d -Force | Out-Null; Invoke-TfxNative netsh "wlan export profile folder=`"$d`" key=clear"; "Saved to $d - files contain Wi-Fi passwords in clear text." }
Add-TfxPro -Id 'ent-wifi-import' -Cat $T -Mode change -Refs '277' -Params @('Folder') -En 'Import Wi-Fi profiles (WPA2/3-Enterprise XMLs too) for all users' -He 'ייבוא פרופילי Wi-Fi (גם Enterprise) לכל המשתמשים' -Plan 'netsh wlan add profile filename=<each .xml in Folder> user=all' -Run { param($a); Get-ChildItem $a.Folder -Filter *.xml | ForEach-Object { "$($_.Name): $((Invoke-TfxNative netsh "wlan add profile filename=`"$($_.FullName)`" user=all").Trim())" } }
Add-TfxPro -Id 'ent-kiosk' -Cat $T -Refs '270,451' -En 'Kiosk / POS / signage audit (auto-logon, shell, assigned access, sleep)' -He 'בדיקת קיוסק / קופה / שילוט' -Run {
    $w = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    [PSCustomObject]@{ AutoAdminLogon = Get-TfxRegValue $w 'AutoAdminLogon'; DefaultUser = Get-TfxRegValue $w 'DefaultUserName'; PasswordInRegistry = [bool](Get-TfxRegValue $w 'DefaultPassword'); Shell = Get-TfxRegValue $w 'Shell'; ShellLauncher = [bool](Get-CimInstance -Namespace root\standardcimv2\embedded WESL_UserSetting -ErrorAction SilentlyContinue); AssignedAccess = [bool](Get-CimInstance -Namespace root\cimv2\mdm\dmmap MDM_AssignedAccess -ErrorAction SilentlyContinue | Where-Object Configuration); KeyboardFilter = [bool](Get-Service MsKeyboardFilter -ErrorAction SilentlyContinue) }
    if (Get-TfxRegValue $w 'DefaultPassword') { 'WARNING: auto-logon password stored in plain text - use Sysinternals Autologon (LSA secret) instead.' }
    'Sleep / screen timeouts:'; Invoke-TfxNative powercfg '/query scheme_current sub_video videoidle' | Select-String 'Current' ; Invoke-TfxNative powercfg '/query scheme_current sub_sleep standbyidle' | Select-String 'Current'
}
Add-TfxPro -Id 'ent-kiosk-keys' -Cat $T -Mode change -Refs '270,174' -Params @('OnOff') -En 'Kiosk key lockdown (no Task Manager, Win keys, lock/switch user)' -He 'נעילת מקשים לקיוסק (בלי מנהל משימות ומקשי Win)' -Plan "OnOff=on: HKCU policies DisableTaskMgr=1, DisableLockWorkstation=1, DisableChangePassword=1, NoWinKeys=1, HideFastUserSwitching=1 (machine)`r`nOnOff=off: remove them" -Run {
    param($a)
    $on = "$($a.OnOff)" -match '^(on|1|true)$'; $s = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System'; $e = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; New-Item $s -Force | Out-Null; New-Item $e -Force | Out-Null
    if ($on) { foreach ($n in 'DisableTaskMgr', 'DisableLockWorkstation', 'DisableChangePassword') { Set-ItemProperty $s $n 1 -Type DWord }; Set-ItemProperty $e NoWinKeys 1 -Type DWord; Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' HideFastUserSwitching 1 -Type DWord; 'Kiosk keys locked (sign out to apply).' }
    else { Remove-ItemProperty $s -Name DisableTaskMgr, DisableLockWorkstation, DisableChangePassword -ErrorAction SilentlyContinue; Remove-ItemProperty $e NoWinKeys -ErrorAction SilentlyContinue; Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' HideFastUserSwitching -ErrorAction SilentlyContinue; 'Unlocked.' }
}
Add-TfxPro -Id 'ent-start-layout' -Cat $T -Refs '98' -En 'Export Start layout and taskbar pins' -He 'ייצוא פריסת תפריט התחל והצמדות לשורת המשימות' -Run {
    $d = Join-Path (Get-TfxReportDir) "start-layout-$env:COMPUTERNAME"; New-Item -ItemType Directory $d -Force | Out-Null
    try { Export-StartLayout -Path "$d\LayoutModification.json" -ErrorAction Stop; 'Start (Win11) exported.' } catch { try { Export-StartLayout -Path "$d\LayoutModification.xml"; 'Start (Win10) exported.' } catch { "Export-StartLayout: $($_.Exception.Message)" } }
    Copy-Item "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar" "$d\TaskbarPins" -Recurse -Force -ErrorAction SilentlyContinue
    Invoke-TfxNative reg "export `"HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Taskband`" `"$d\Taskband.reg`" /y" | Out-Null
    "Saved to $d"
}
Add-TfxPro -Id 'ent-start-layout-default' -Cat $T -Mode change -Refs '98' -Params @('Folder') -En 'Apply a Start layout to new users (Default profile)' -He 'החלת פריסת התחל למשתמשים חדשים (פרופיל ברירת מחדל)' -Plan 'Copy LayoutModification.json/.xml from <Folder> to C:\Users\Default\AppData\Local\Microsoft\Windows\Shell\ (affects profiles created after this)' -Run { param($a); $t = 'C:\Users\Default\AppData\Local\Microsoft\Windows\Shell'; New-Item -ItemType Directory $t -Force | Out-Null; Get-ChildItem $a.Folder -Filter 'LayoutModification.*' | Copy-Item -Destination $t -Force -PassThru | ForEach-Object { "Copied $($_.Name)" } }
Add-TfxPro -Id 'ent-unattend-gallery' -Cat $T -Mode change -Refs '371,11,451' -Params @('Template', 'Folder') -En 'Write an autounattend.xml template (local account, skip OOBE, Hebrew, bypass TPM)' -He 'כתיבת תבנית autounattend.xml' -Plan "Template: local | hebrew | bypass-tpm (all include: skip EULA/online account screens, local admin 'Tech' with NO password that must be changed at first logon, Israel time zone)`r`nWritten to <Folder> (default TechFlex-Reports) as autounattend.xml - copy to the root of the install USB (or Ventoy: ventoy\script)" -Run {
    param($a)
    $t = if ($a.Template) { $a.Template } else { 'local' }; $lang = if ($t -eq 'hebrew') { 'he-IL' } else { 'en-US' }
    $bypass = if ($t -eq 'bypass-tpm') { @'
<settings pass="windowsPE"><component name="Microsoft-Windows-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS"><RunSynchronous>
<RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassTPMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
<RunSynchronousCommand wcm:action="add"><Order>2</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassSecureBootCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
<RunSynchronousCommand wcm:action="add"><Order>3</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassRAMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
</RunSynchronous><UserData><AcceptEula>true</AcceptEula></UserData></component></settings>
'@ } else { '<settings pass="windowsPE"><component name="Microsoft-Windows-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS"><UserData><AcceptEula>true</AcceptEula></UserData></component></settings>' }
    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
$bypass
<settings pass="specialize"><component name="Microsoft-Windows-Deployment" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS"><RunSynchronous><RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>reg add HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE /v BypassNRO /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand></RunSynchronous></component></settings>
<settings pass="oobeSystem">
<component name="Microsoft-Windows-International-Core" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS"><InputLocale>$lang;en-US</InputLocale><SystemLocale>$lang</SystemLocale><UILanguage>$lang</UILanguage><UserLocale>$lang</UserLocale></component>
<component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
<TimeZone>Israel Standard Time</TimeZone>
<OOBE><HideEULAPage>true</HideEULAPage><HideOnlineAccountScreens>true</HideOnlineAccountScreens><HideWirelessSetupInOOBE>false</HideWirelessSetupInOOBE><ProtectYourPC>3</ProtectYourPC></OOBE>
<UserAccounts><LocalAccounts><LocalAccount wcm:action="add"><Name>Tech</Name><Group>Administrators</Group><Password><Value></Value><PlainText>true</PlainText></Password></LocalAccount></LocalAccounts></UserAccounts>
<FirstLogonCommands><SynchronousCommand wcm:action="add"><Order>1</Order><CommandLine>net user Tech /logonpasswordchg:yes</CommandLine></SynchronousCommand></FirstLogonCommands>
</component></settings></unattend>
"@
    $dir = if ($a.Folder) { $a.Folder } else { Get-TfxReportDir }; $f = Join-Path $dir 'autounattend.xml'; Set-Content $f $xml -Encoding UTF8
    Invoke-TfxPro -Id 'ent-unattend-validate' -Arguments @{ File = $f }; "Written: $f ($t)"
}
Add-TfxPro -Id 'ent-unattend-validate' -Cat $T -Refs '371' -Params @('File') -En 'Validate an autounattend.xml (XML, passes, risky settings)' -He 'בדיקת קובץ autounattend.xml' -Run {
    param($a)
    try { [xml]$x = Get-Content -LiteralPath $a.File -Raw } catch { "INVALID XML: $($_.Exception.Message)"; return }
    $ns = @{ u = 'urn:schemas-microsoft-com:unattend' }
    "Passes: $((Select-Xml -Xml $x -XPath '//u:settings' -Namespace $ns | ForEach-Object { $_.Node.pass }) -join ', ')"
    $disk = Select-Xml -Xml $x -XPath '//u:DiskConfiguration' -Namespace $ns; if ($disk) { 'WARNING: contains DiskConfiguration - it will WIPE disks automatically.' }
    $pk = Select-Xml -Xml $x -XPath '//u:ProductKey/u:Key | //u:ProductKey' -Namespace $ns; if ($pk) { "Product key present: $(($pk.Node.InnerText -replace '\w{5}-\w{5}-\w{5}-\w{5}-', '*****-*****-*****-*****-'))" }
    $pw = Select-Xml -Xml $x -XPath '//u:Password/u:Value | //u:AdministratorPassword/u:Value' -Namespace $ns; if ($pw | Where-Object { $_.Node.InnerText }) { 'Passwords are stored in the file (plain or base64) - keep the USB safe.' }
    "Architectures: $(((Select-Xml -Xml $x -XPath '//u:component' -Namespace $ns).Node.processorArchitecture | Sort-Object -Unique) -join ', ')"
}
Add-TfxPro -Id 'ent-ventoy' -Cat $T -Refs '11' -En 'Ventoy USB detection and ISO / autounattend sync status' -He 'זיהוי Ventoy וסנכרון ISO/autounattend' -Run {
    $v = Get-Volume | Where-Object { $_.FileSystemLabel -eq 'Ventoy' -and $_.DriveLetter }
    if (-not $v) { 'No Ventoy USB mounted (label "Ventoy").'; return }
    $r = "$($v.DriveLetter):\"; "Ventoy: $r free $([math]::Round($v.SizeRemaining / 1GB, 1)) GB"
    Get-ChildItem $r -Filter *.iso -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object Name, @{ n = 'GB'; e = { [math]::Round($_.Length / 1GB, 1) } }
    if (Test-Path "${r}ventoy\ventoy.json") { 'ventoy.json:'; Get-Content "${r}ventoy\ventoy.json" -Raw }
}
Add-TfxPro -Id 'ent-ventoy-sync' -Cat $T -Mode change -Refs '11' -Params @('Template') -En 'Copy ISOs to Ventoy and attach autounattend.xml to Windows ISOs' -He 'העתקת ISO ל-Ventoy וחיבור autounattend.xml' -Plan "Copy OfflineISOs\*.iso that are not already there (size match) to the Ventoy root`r`nWrite ventoy\script\autounattend.xml (template from ent-unattend-gallery, default local)`r`nUpdate ventoy\ventoy.json auto_install entry for every Windows ISO (keeps other settings)" -Run {
    param($a)
    $v = Get-Volume | Where-Object { $_.FileSystemLabel -eq 'Ventoy' -and $_.DriveLetter } | Select-Object -First 1; if (-not $v) { throw 'No Ventoy USB.' }
    $r = "$($v.DriveLetter):\"; $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    foreach ($iso in Get-ChildItem (Join-Path $root 'OfflineISOs') -Filter *.iso -ErrorAction SilentlyContinue) { $t = Join-Path $r $iso.Name; if (-not (Test-Path $t) -or (Get-Item $t).Length -ne $iso.Length) { Copy-Item $iso.FullName $t -Force; "Copied $($iso.Name)" } }
    New-Item -ItemType Directory "${r}ventoy\script" -Force | Out-Null
    Invoke-TfxPro -Id 'ent-unattend-gallery' -Arguments @{ Template = $(if ($a.Template) { $a.Template } else { 'local' }); Folder = "${r}ventoy\script" } | Out-Null
    $jf = "${r}ventoy\ventoy.json"; $j = if (Test-Path $jf) { Get-Content $jf -Raw | ConvertFrom-Json } else { [PSCustomObject]@{} }
    $auto = @(Get-ChildItem $r -Filter *.iso | Where-Object Name -match 'Win' | ForEach-Object { [PSCustomObject]@{ image = "/$($_.Name)"; template = @('/ventoy/script/autounattend.xml') } })
    $j | Add-Member -NotePropertyName auto_install -NotePropertyValue $auto -Force
    $j | ConvertTo-Json -Depth 6 | Set-Content $jf -Encoding UTF8; "ventoy.json updated ($($auto.Count) Windows ISOs)."
}
Add-TfxPro -Id 'ent-inject-drivers-iso' -Cat $T -Refs '105,278' -Params @('WimFile', 'DriverFolder') -En 'Inject storage drivers (Intel VMD/RST, AMD RAID) into boot.wim / install.wim' -He 'הזרקת דרייברי אחסון (VMD/RST, ‏AMD RAID) ל-boot.wim/install.wim' -Mode change -Plan "For each index of <WimFile> (extracted from the ISO, writable copy): DISM /Mount-Image, /Add-Driver /Driver:<DriverFolder> /Recurse, /Unmount-Image /Commit`r`nSlow (minutes per index). Put the WIM back in sources\ on the USB." -Run {
    param($a)
    $mnt = Join-Path $env:TEMP 'tfx-inject'; New-Item -ItemType Directory $mnt -Force | Out-Null
    foreach ($i in (Get-WindowsImage -ImagePath $a.WimFile).ImageIndex) { "Index ${i}:"; Invoke-TfxNative dism "/Mount-Image /ImageFile:`"$($a.WimFile)`" /Index:$i /MountDir:`"$mnt`"" 1800 | Select-Object -Last 1; Invoke-TfxNative dism "/Image:`"$mnt`" /Add-Driver /Driver:`"$($a.DriverFolder)`" /Recurse" 1800 | Select-Object -Last 2; Invoke-TfxNative dism "/Unmount-Image /MountDir:`"$mnt`" /Commit" 1800 | Select-Object -Last 1 }
}
Add-TfxPro -Id 'ent-inject-drivers-offline' -Cat $T -Mode change -Refs '278' -Params @('WindowsDrive', 'DriverFolder') -En 'Add drivers to an offline Windows (from WinPE / another PC)' -He 'הוספת דרייברים ל-Windows לא פעיל (מ-WinPE או מחשב אחר)' -Plan 'DISM /Image:<WindowsDrive>:\ /Add-Driver /Driver:<DriverFolder> /Recurse (fixes INACCESSIBLE_BOOT_DEVICE after controller change)' -Run { param($a); Invoke-TfxNative dism "/Image:$($a.WindowsDrive.TrimEnd(':\')):\ /Add-Driver /Driver:`"$($a.DriverFolder)`" /Recurse" 3600 | Select-Object -Last 6 }
Add-TfxPro -Id 'ent-desired-state' -Cat $T -Mode change -Refs '150' -Params @('File') -En 'Apply a desired-state file (techflex.json: list of Pro tools to run)' -He 'החלת קובץ מצב רצוי (techflex.json)' -Plan "Read <File>: { `"name`": ..., `"steps`": [ {`"id`": `"net-tz-auto`"}, {`"id`": `"ent-oem-branding`", `"args`": {...}} ] }`r`nRun each step with Invoke-TfxPro in order; stop on the first error; log results" -Run {
    param($a)
    $cfg = Get-Content -LiteralPath $a.File -Raw | ConvertFrom-Json
    "Applying '$($cfg.name)' ($(@($cfg.steps).Count) steps)"
    foreach ($s in $cfg.steps) { $h = @{}; if ($s.args) { $s.args.PSObject.Properties | ForEach-Object { $h[$_.Name] = $_.Value } }; "--- $($s.id)"; Invoke-TfxPro -Id $s.id -Arguments $h }
}
Add-TfxPro -Id 'ent-desired-state-sample' -Cat $T -Refs '150,2' -En 'Write sample desired-state / playbook files (office PC, gaming, senior, slow home PC)' -He 'כתיבת קבצי דוגמה של תוכניות עבודה (משרד, גיימינג, גיל שלישי, מחשב איטי)' -Run {
    $d = Join-Path (Get-TfxReportDir) 'playbooks'; New-Item -ItemType Directory $d -Force | Out-Null
    $pb = [ordered]@{
        'office-pc' = @('net-tz-auto', 'sto-storage-sense', 'sys-win11-polish', 'upd-do-cap', 'sec-compliance', 'hw-dumps-on', 'sec-baseline-save')
        'gaming-rig' = @('hw-gaming', 'hw-ultimate-plan', 'hw-usb-suspend-off', 'sys-win11-polish', 'hw-display', 'hw-thermal-test')
        'senior-pc' = @('sys-senior', 'sys-win11-polish', 'sec-remote-tools', 'sec-browser-policies', 'sto-storage-sense')
        'slow-home-pc' = @('sto-bloat', 'sec-persistence', 'sys-boot-perf', 'sto-smart', 'sto-reclaim', 'sto-trim-fix', 'sec-defender', 'hw-temps')
        'enterprise-ws' = @('sec-dsreg', 'sec-gpresult', 'sec-compliance', 'sec-bitlocker', 'ent-admin-shares', 'hw-dumps-on')
    }
    foreach ($k in $pb.Keys) { @{ name = $k; steps = @($pb[$k] | ForEach-Object { @{ id = $_ } }) } | ConvertTo-Json -Depth 4 | Set-Content "$d\$k.techflex.json" -Encoding UTF8 }
    "Written to $d. Run one with ent-desired-state (File = path)."
}
Add-TfxPro -Id 'ent-san-cert' -Cat $T -Mode change -Refs '354' -Params @('DnsNames', 'Years', 'Password') -Sensitive -En 'Internal TLS certificate with SAN names (NAS / ERP / RDP), exported as PFX + CER' -He 'תעודת TLS פנימית עם שמות SAN ‏(NAS/ERP/RDP)' -Plan "New-SelfSignedCertificate with DnsNames=<DnsNames> (comma separated names / IPs), RSA 2048 SHA256, valid <Years> (default 3), in LocalMachine\My`r`nExport PFX (protected by <Password>) and public CER to TechFlex-Reports\certs`r`nImport the CER into Trusted Root on client PCs (sec-cert-import) to remove warnings" -Run {
    param($a)
    $names = @("$($a.DnsNames)" -split '[,; ]+' | Where-Object { $_ }); if (-not $names) { throw 'Give DnsNames.' }
    $y = if ($a.Years) { [int]$a.Years } else { 3 }
    $dns = @($names | Where-Object { $_ -notmatch '^\d+\.\d+\.\d+\.\d+$' }); $ips = @($names | Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' })
    $ext = @(); if ($ips) { $ext = @("2.5.29.17={text}" + (@($dns | ForEach-Object { "DNS=$_" }) + @($ips | ForEach-Object { "IPAddress=$_" }) -join '&')) }
    $p = @{ Subject = "CN=$($names[0])"; CertStoreLocation = 'Cert:\LocalMachine\My'; KeyAlgorithm = 'RSA'; KeyLength = 2048; HashAlgorithm = 'SHA256'; NotAfter = (Get-Date).AddYears($y); KeyExportPolicy = 'Exportable'; KeyUsage = 'DigitalSignature', 'KeyEncipherment'; TextExtension = @('2.5.29.37={text}1.3.6.1.5.5.7.3.1') + $ext }
    if (-not $ips) { $p.DnsName = $dns }
    $c = New-SelfSignedCertificate @p
    $d = Join-Path (Get-TfxReportDir) 'certs'; New-Item -ItemType Directory $d -Force | Out-Null; $n = $names[0] -replace '[^\w\.\-]', '_'
    if ($a.Password) { Export-PfxCertificate -Cert $c -FilePath "$d\$n.pfx" -Password (ConvertTo-SecureString "$($a.Password)" -AsPlainText -Force) | Out-Null }
    Export-Certificate -Cert $c -FilePath "$d\$n.cer" | Out-Null
    "Thumbprint $($c.Thumbprint), valid to $($c.NotAfter.ToShortDateString()). Files in $d$(if (-not $a.Password) { ' (no Password given, so no PFX)' })."
}
Add-TfxPro -Id 'ent-asset' -Cat $T -Refs '79,96' -En 'Asset inventory: serials (system, board, RAM, disks), asset tag, warranty links' -He 'מלאי ציוד: מספרים סידוריים, תג נכס וקישורי אחריות' -Run {
    $b = Get-CimInstance Win32_BIOS; $cs = Get-CimInstance Win32_ComputerSystem; $bb = Get-CimInstance Win32_BaseBoard; $enc = Get-CimInstance Win32_SystemEnclosure
    [PSCustomObject]@{ Maker = $cs.Manufacturer; Model = $cs.Model; Serial = $b.SerialNumber; Board = "$($bb.Manufacturer) $($bb.Product) $($bb.SerialNumber)"; AssetTag = $enc.SMBIOSAssetTag; TechFlexTag = Get-TfxRegValue 'HKLM:\SOFTWARE\TechFlex' 'AssetTag' }
    Get-CimInstance Win32_PhysicalMemory | Select-Object BankLabel, Manufacturer, PartNumber, SerialNumber, @{ n = 'GB'; e = { $_.Capacity / 1GB } }
    Get-PhysicalDisk | Select-Object FriendlyName, SerialNumber, @{ n = 'GB'; e = { [math]::Round($_.Size / 1GB) } }
    $s = [uri]::EscapeDataString("$($b.SerialNumber)".Trim())
    switch -regex ($cs.Manufacturer) {
        'Dell' { "Warranty: https://www.dell.com/support/home/product-support/servicetag/$s" }
        'Lenovo' { "Warranty: https://pcsupport.lenovo.com/warrantylookup (serial $($b.SerialNumber))" }
        'HP|Hewlett' { "Warranty: https://support.hp.com/checkwarranty (serial $($b.SerialNumber))" }
        'ASUS' { "Warranty: https://www.asus.com/support/warranty-status-inquiry/ (serial $($b.SerialNumber))" }
        'Microsoft' { "Warranty: https://mybusinessservice.surface.com (serial $($b.SerialNumber))" }
        default { 'Warranty: check the maker site with the serial above.' }
    }
    'OEM warranty sites need a browser (captcha / sign-in), so TechFlex gives the link instead of scraping them.'
}
Add-TfxPro -Id 'ent-asset-tag' -Cat $T -Mode change -Refs '79' -Params @('Tag', 'Owner', 'Location') -En 'Set an IT asset tag / owner / location on this PC' -He 'הגדרת תג נכס, בעלים ומיקום למחשב' -Plan 'HKLM\SOFTWARE\TechFlex: AssetTag=<Tag>, Owner=<Owner>, Location=<Location> (read by ent-asset, hw-sticker and reports)' -Run { param($a); $k = 'HKLM:\SOFTWARE\TechFlex'; New-Item $k -Force | Out-Null; foreach ($n in 'Tag', 'Owner', 'Location') { if ($a[$n]) { Set-ItemProperty $k $(if ($n -eq 'Tag') { 'AssetTag' } else { $n }) $a[$n] } }; Get-ItemProperty $k | Select-Object AssetTag, Owner, Location }

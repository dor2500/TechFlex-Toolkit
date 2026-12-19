# Pro catalog: security (part 3)
$T = 'security'

Add-TfxPro -Id 'sec-tls12-fix' -Cat $T -Mode change -Refs '340' -En 'Turn on TLS 1.2 for .NET and WinHTTP (old apps)' -He 'הפעלת TLS 1.2 ל-.NET ו-WinHTTP (תוכנות ישנות)' -Plan "SchUseStrongCrypto=1, SystemDefaultTlsVersions=1 (.NET 4, 32 and 64 bit)`r`nWinHttp DefaultSecureProtocols=0xA80 (TLS 1.1+1.2)`r`nSCHANNEL TLS 1.2 Client Enabled=1" -Run {
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\.NETFramework\v4.0.30319', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\.NETFramework\v4.0.30319') { New-Item $k -Force | Out-Null; Set-ItemProperty $k SchUseStrongCrypto 1 -Type DWord; Set-ItemProperty $k SystemDefaultTlsVersions 1 -Type DWord }
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp') { New-Item $k -Force | Out-Null; Set-ItemProperty $k DefaultSecureProtocols 0xA80 -Type DWord }
    $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.2\Client'; New-Item $k -Force | Out-Null; Set-ItemProperty $k Enabled 1 -Type DWord; Set-ItemProperty $k DisabledByDefault 0 -Type DWord
    'Done. Restart the PC.'
}

Add-TfxPro -Id 'sec-lsa' -Cat $T -Refs '374' -En 'LSASS protection, Credential Guard, WDigest' -He 'הגנת LSASS, ‏Credential Guard, ‏WDigest' -Run {
    Get-TfxRegReport @(
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'RunAsPPL'; Good = 1; Note = 'LSA protection' },
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'LsaCfgFlags'; Note = 'Credential Guard (1/2 = on)' },
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest'; Name = 'UseLogonCredential'; Good = 0; Note = '1 = passwords in memory' }
    )
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard Win32_DeviceGuard -ErrorAction SilentlyContinue
    if ($dg) { "Running security services: $(($dg.SecurityServicesRunning | ForEach-Object { @{ 1 = 'CredentialGuard'; 2 = 'HVCI'; 3 = 'SystemGuard'; 4 = 'SMM'; 7 = 'KernelShadowStacks' }[[int]$_] }) -join ', ')" }
}
Add-TfxPro -Id 'sec-lsa-harden' -Cat $T -Mode change -Refs '374' -En 'Harden LSASS (RunAsPPL on, WDigest off)' -He 'הקשחת LSASS ‏(RunAsPPL, כיבוי WDigest)' -Plan "Lsa RunAsPPL = 1`r`nWDigest UseLogonCredential = 0 (reboot needed; some old AV/smartcard drivers may not load)" -Run {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' RunAsPPL 1 -Type DWord
    New-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest' -Force | Out-Null
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest' UseLogonCredential 0 -Type DWord
    'Done. Restart the PC.'
}

Add-TfxPro -Id 'sec-dma' -Cat $T -Refs '375,89' -En 'Kernel DMA protection, VBS and virtualization security' -He 'הגנת DMA, ‏VBS ואבטחת וירטואליזציה' -Run {
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard Win32_DeviceGuard -ErrorAction SilentlyContinue
    if ($dg) {
        $props = @{ 1 = 'Hypervisor'; 2 = 'SecureBoot'; 3 = 'DMA protection'; 4 = 'Secure memory overwrite'; 5 = 'NX'; 6 = 'SMM mitigations'; 7 = 'MBEC' }
        "Available: $(($dg.AvailableSecurityProperties | ForEach-Object { $props[[int]$_] }) -join ', ')"
        "VBS status: $(@('Off', 'Configured', 'Running')[[int]$dg.VirtualizationBasedSecurityStatus])"
    }
    $pol = Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Kernel DMA Protection' 'DeviceEnumerationPolicy'
    "Kernel DMA DeviceEnumerationPolicy = $pol"
    (Invoke-TfxNative msinfo32 '/report NUL' 5) | Out-Null
    Get-PnpDevice -Class System -ErrorAction SilentlyContinue | Where-Object FriendlyName -match 'Thunderbolt|USB4' | Select-Object FriendlyName, Status
}

Add-TfxPro -Id 'sec-secureboot' -Cat $T -Refs '111,214' -En 'Secure Boot keys (db/dbx, Windows UEFI CA 2023)' -He 'מפתחות Secure Boot ‏(db/dbx, ‏CA 2023)' -Run {
    $on = try { Confirm-SecureBootUEFI -ErrorAction Stop } catch { "n/a ($($_.Exception.Message))" }
    "Secure Boot on: $on"
    try { $db = [Text.Encoding]::ASCII.GetString((Get-SecureBootUEFI db -ErrorAction Stop).Bytes); "db has 'Windows UEFI CA 2023': $($db -match 'Windows UEFI CA 2023')"; "db has 'Microsoft Corporation UEFI CA 2011': $($db -match 'UEFI CA 2011')" } catch { }
    try { "dbx size: $((Get-SecureBootUEFI dbx -ErrorAction Stop).Bytes.Length) bytes" } catch { }
    "AvailableUpdates = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Secureboot' 'AvailableUpdates')  UEFICA2023Status = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Secureboot\Servicing' 'UEFICA2023Status')"
    Get-TfxEvents -Log System -Provider 'Microsoft-Windows-TPM-WMI' -Ids 1795, 1796, 1799, 1801, 1808 -Days 60 -Max 8
}

Add-TfxPro -Id 'sec-wsh-off' -Cat $T -Mode change -Refs '383' -En 'Block .vbs/.js/.hta double-click malware' -He 'חסימת קבצי ‏vbs/js/hta זדוניים בלחיצה כפולה' -Plan "HKLM\SOFTWARE\Microsoft\Windows Script Host\Settings Enabled = 0`r`nhtafile, VBSFile, JSFile, WSFFile open verb -> notepad.exe" -Run {
    New-Item 'HKLM:\SOFTWARE\Microsoft\Windows Script Host\Settings' -Force | Out-Null
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Script Host\Settings' Enabled 0 -Type DWord
    foreach ($t in 'htafile', 'VBSFile', 'JSFile', 'WSFFile', 'VBEFile', 'JSEFile') { $k = "Registry::HKEY_CLASSES_ROOT\$t\shell\open\command"; if (Test-Path $k) { Set-ItemProperty $k '(default)' '"C:\Windows\System32\notepad.exe" "%1"' } }
    'Scripts now open in Notepad. Admin scripts still run with cscript if WSH is re-enabled.'
}

Add-TfxPro -Id 'sec-remote-tools' -Cat $T -Refs '399,462' -En 'Remote-access tools on this PC (scam check)' -He 'כלי שליטה מרחוק במחשב (בדיקת הונאה)' -Run {
    $pat = 'AnyDesk|TeamViewer|ScreenConnect|ConnectWise|UltraViewer|Supremo|RustDesk|LogMeIn|GoTo|Splashtop|RemotePC|Ammyy|AeroAdmin|Zoho Assist|Atera|NinjaRMM|Chrome Remote Desktop|DWAgent|Action1|Radmin|VNC|SimpleHelp|MeshAgent|N-able|Kaseya'
    $tfx = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $apps = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match $pat }
    $apps | Select-Object @{ n = 'Kind'; e = { 'Installed' } }, DisplayName, Publisher, InstallDate
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match $pat -or $_.Description -match $pat } | ForEach-Object { [PSCustomObject]@{ Kind = 'Running'; DisplayName = $_.ProcessName; Publisher = (Get-TfxSigned $_.Path); InstallDate = if ($_.Path -and $_.Path.StartsWith($tfx, 'OrdinalIgnoreCase')) { 'TechFlex (yours)' } else { $_.Path } } }
    Get-CimInstance Win32_Service | Where-Object { $_.Name -match $pat -or $_.DisplayName -match $pat } | Select-Object @{ n = 'Kind'; e = { 'Service' } }, @{ n = 'DisplayName'; e = { $_.DisplayName } }, @{ n = 'Publisher'; e = { $_.StartMode } }, @{ n = 'InstallDate'; e = { $_.PathName } }
    'Anything the customer does not recognise, especially installed in the last days, may be from a phone scam: remove it and change passwords.'
}

Add-TfxPro -Id 'sec-browser-policies' -Cat $T -Refs '159,447' -En 'Browser hijack check ("Managed by your organization")' -He 'בדיקת השתלטות על דפדפן ("מנוהל על ידי הארגון")' -Run {
    foreach ($k in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKCU:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge', 'HKCU:\SOFTWARE\Policies\Microsoft\Edge', 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave', 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox') {
        if (-not (Test-Path $k)) { continue }
        $p = Get-ItemProperty $k; $p.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { [PSCustomObject]@{ Key = $k; Policy = $_.Name; Value = "$($_.Value)" } }
        foreach ($sub in Get-ChildItem $k -ErrorAction SilentlyContinue) { $sp = Get-ItemProperty $sub.PSPath; $sp.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { [PSCustomObject]@{ Key = $sub.PSChildName; Policy = $_.Name; Value = "$($_.Value)" } } }
    }
    'Look for ExtensionInstallForcelist, DefaultSearchProvider*, HomepageLocation, RestoreOnStartupURLs you did not set.'
}
Add-TfxPro -Id 'sec-browser-policies-clear' -Cat $T -Mode change -Refs '159,447' -En 'Remove browser policies (backup first)' -He 'הסרת מדיניות דפדפן (עם גיבוי)' -Plan "reg export each Chrome/Edge/Brave policy key to Documents\TechFlex-Reports`r`nDelete HKLM/HKCU\SOFTWARE\Policies\Google\Chrome, Microsoft\Edge, BraveSoftware\Brave" -Run {
    $d = Get-TfxReportDir
    foreach ($k in 'HKLM\SOFTWARE\Policies\Google\Chrome', 'HKCU\SOFTWARE\Policies\Google\Chrome', 'HKLM\SOFTWARE\Policies\Microsoft\Edge', 'HKCU\SOFTWARE\Policies\Microsoft\Edge', 'HKLM\SOFTWARE\Policies\BraveSoftware\Brave') {
        if (Test-Path "Registry::$k") { $f = Join-Path $d ("policy-backup-{0}.reg" -f ($k -replace '[\\ ]', '_')); Invoke-TfxNative reg "export `"$k`" `"$f`" /y" | Out-Null; Remove-Item "Registry::$k" -Recurse -Force; "Removed $k (backup $f)" }
    }
}

Add-TfxPro -Id 'sec-motw' -Cat $T -Refs '404' -Params @('Folder') -En 'Files blocked as "downloaded from the internet"' -He 'קבצים חסומים כ"הורדו מהאינטרנט"' -Run {
    param($a)
    $dir = if ($a.Folder) { $a.Folder } else { Join-Path $env:USERPROFILE 'Downloads' }
    Get-ChildItem -LiteralPath $dir -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 3000 | ForEach-Object { $z = Get-Content -LiteralPath $_.FullName -Stream Zone.Identifier -ErrorAction SilentlyContinue; if ($z) { [PSCustomObject]@{ File = $_.Name; Zone = (($z | Where-Object { $_ -match 'ZoneId' }) -replace 'ZoneId=', ''); From = (($z | Where-Object { $_ -match 'HostUrl' }) -replace 'HostUrl=', ''); Signer = if ($_.Extension -in '.exe', '.msi', '.dll') { Get-TfxSigned $_.FullName } else { '' } } } } | Select-Object -First 200
}
Add-TfxPro -Id 'sec-motw-unblock' -Cat $T -Mode change -Refs '404' -Params @('Folder') -En 'Unblock files in a folder (only ones you trust)' -He 'שחרור חסימה של קבצים בתיקייה (רק קבצים בטוחים)' -Plan 'Unblock-File on every file in <Folder> (not recursive). Only use it on files from a known source.' -Run { param($a); $n = 0; Get-ChildItem -LiteralPath $a.Folder -File | ForEach-Object { Unblock-File -LiteralPath $_.FullName; $n++ }; "Unblocked $n file(s)." }

Add-TfxPro -Id 'sec-sandbox' -Cat $T -Mode launch -Refs '33' -Params @('Folder') -En 'Open a folder read-only in Windows Sandbox (no network)' -He 'פתיחת תיקייה לקריאה בלבד ב-Windows Sandbox (בלי רשת)' -Run {
    param($a)
    if (-not (Test-Path "$env:SystemRoot\System32\WindowsSandbox.exe")) { 'Windows Sandbox is not installed (Pro/Enterprise: Enable-WindowsOptionalFeature Containers-DisposableClientVM).'; return }
    $wsb = Join-Path $env:TEMP 'techflex.wsb'
    @"
<Configuration><Networking>Disable</Networking><ClipboardRedirection>Disable</ClipboardRedirection><PrinterRedirection>Disable</PrinterRedirection><AudioInput>Disable</AudioInput><VideoInput>Disable</VideoInput>
<MappedFolders><MappedFolder><HostFolder>$([Security.SecurityElement]::Escape($a.Folder))</HostFolder><SandboxFolder>C:\Users\WDAGUtilityAccount\Desktop\Suspect</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder></MappedFolders></Configuration>
"@ | Set-Content $wsb -Encoding UTF8
    Start-Process $wsb; 'Sandbox starting. The folder is on its desktop as Suspect (read-only).'
}

Add-TfxPro -Id 'sec-listeners' -Cat $T -Refs '58' -En 'Apps listening on the network (unsigned flagged)' -He 'תוכנות שמאזינות לרשת (לא חתומות מסומנות)' -Run {
    Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalAddress -notin '127.0.0.1', '::1' } | Group-Object OwningProcess | ForEach-Object {
        $p = Get-Process -Id $_.Name -ErrorAction SilentlyContinue
        [PSCustomObject]@{ Process = $p.ProcessName; PID = $_.Name; Ports = (($_.Group.LocalPort | Sort-Object -Unique) -join ','); Signer = if ($p.Path) { Get-TfxSigned $p.Path } else { 'system' }; Path = $p.Path }
    } | Sort-Object Signer
}
Add-TfxPro -Id 'sec-block-app' -Cat $T -Mode change -Refs '58' -Params @('ExePath') -En 'Block an app from the internet (in + out)' -He 'חסימת תוכנה מהאינטרנט (נכנס ויוצא)' -Plan 'New-NetFirewallRule "TechFlex block <exe>" Outbound Block + Inbound Block for <ExePath>' -Run {
    param($a)
    $n = "TechFlex block $(Split-Path $a.ExePath -Leaf)"
    New-NetFirewallRule -DisplayName "$n (out)" -Direction Outbound -Program $a.ExePath -Action Block | Out-Null
    New-NetFirewallRule -DisplayName "$n (in)" -Direction Inbound -Program $a.ExePath -Action Block | Out-Null
    "Blocked. Remove the rules named '$n' to undo."
}

Add-TfxPro -Id 'sec-fw-profiles' -Cat $T -Refs '362' -En 'Firewall profiles and Domain-only allow rules' -He 'פרופילי חומת אש וכללים לתחום בלבד' -Run {
    Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction, LogBlocked
    Get-NetConnectionProfile | Select-Object InterfaceAlias, NetworkCategory
    'Enabled allow rules that only work on the Domain profile (break on home Wi-Fi/VPN):'
    Get-NetFirewallRule -Enabled True -Direction Inbound -Action Allow -ErrorAction SilentlyContinue | Where-Object { $_.Profile -eq 'Domain' -and $_.DisplayGroup -notmatch '^@' } | Select-Object DisplayName, DisplayGroup -First 40
}

Add-TfxPro -Id 'sec-lockdown-on' -Cat $T -Mode change -Refs '174' -Params @('AllowPrograms') -En 'Kiosk / exam lockdown: block all outbound except a list' -He 'נעילת קיוסק/מבחן: חסימת כל היציאה חוץ מרשימה' -Plan "Save current DefaultOutboundAction per profile to %LOCALAPPDATA%\TechFlex-Toolkit\fw-lockdown.json`r`nAllow rules for DNS, DHCP and each program in AllowPrograms (comma separated)`r`nSet DefaultOutboundAction Block on all profiles. Remote support tools stop working unless listed!" -Run {
    param($a)
    Get-NetFirewallProfile | Select-Object Name, DefaultOutboundAction | ConvertTo-Json | Set-Content (Join-Path (Get-TfxStateDir) 'fw-lockdown.json')
    New-NetFirewallRule -DisplayName 'TechFlex lockdown DNS' -Group 'TechFlex lockdown' -Direction Outbound -Protocol UDP -RemotePort 53 -Action Allow | Out-Null
    New-NetFirewallRule -DisplayName 'TechFlex lockdown DHCP' -Group 'TechFlex lockdown' -Direction Outbound -Protocol UDP -RemotePort 67 -Action Allow | Out-Null
    foreach ($p in "$($a.AllowPrograms)" -split '[,;]' | Where-Object { $_.Trim() }) { New-NetFirewallRule -DisplayName "TechFlex lockdown allow $(Split-Path $p.Trim() -Leaf)" -Group 'TechFlex lockdown' -Direction Outbound -Program $p.Trim() -Action Allow | Out-Null }
    Set-NetFirewallProfile -All -DefaultOutboundAction Block
    'Lockdown on. Run sec-lockdown-off to restore.'
}
Add-TfxPro -Id 'sec-lockdown-off' -Cat $T -Mode change -Refs '174' -En 'Undo kiosk / exam lockdown' -He 'ביטול נעילת קיוסק/מבחן' -Plan 'Restore saved DefaultOutboundAction (Allow if no save), remove rules in group "TechFlex lockdown"' -Run {
    $f = Join-Path (Get-TfxStateDir) 'fw-lockdown.json'
    if (Test-Path $f) { foreach ($p in Get-Content $f -Raw | ConvertFrom-Json) { Set-NetFirewallProfile -Name $p.Name -DefaultOutboundAction $(if ($p.DefaultOutboundAction -in 2, 'Block') { 'Block' } else { 'Allow' }) } } else { Set-NetFirewallProfile -All -DefaultOutboundAction Allow }
    Get-NetFirewallRule -Group 'TechFlex lockdown' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    'Lockdown removed.'
}


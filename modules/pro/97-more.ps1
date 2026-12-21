# TechFlex Pro tools for ideas #449-#463 (second ideas log).
$T = 'system'

# 451: auto-logon stored as an LSA secret (never a plain-text registry password)
$tfxLsaType = @'
[StructLayout(LayoutKind.Sequential)] public struct LSA_UNICODE_STRING { public ushort Length; public ushort MaximumLength; public IntPtr Buffer; }
[StructLayout(LayoutKind.Sequential)] public struct LSA_OBJECT_ATTRIBUTES { public int Length; public IntPtr RootDirectory; public IntPtr ObjectName; public uint Attributes; public IntPtr SecurityDescriptor; public IntPtr SecurityQualityOfService; }
[DllImport("advapi32.dll")] public static extern uint LsaOpenPolicy(IntPtr system, ref LSA_OBJECT_ATTRIBUTES attr, uint access, out IntPtr handle);
[DllImport("advapi32.dll")] public static extern uint LsaStorePrivateData(IntPtr handle, ref LSA_UNICODE_STRING key, IntPtr data);
[DllImport("advapi32.dll")] public static extern uint LsaStorePrivateData(IntPtr handle, ref LSA_UNICODE_STRING key, ref LSA_UNICODE_STRING data);
[DllImport("advapi32.dll")] public static extern uint LsaClose(IntPtr handle);
[DllImport("advapi32.dll")] public static extern int LsaNtStatusToWinError(uint status);
public static LSA_UNICODE_STRING Str(string s) { var u = new LSA_UNICODE_STRING(); u.Buffer = Marshal.StringToHGlobalUni(s); u.Length = (ushort)(s.Length * 2); u.MaximumLength = (ushort)(s.Length * 2 + 2); return u; }
public static int Store(string key, string value) {
    var attr = new LSA_OBJECT_ATTRIBUTES(); attr.Length = Marshal.SizeOf(attr); IntPtr h;
    uint st = LsaOpenPolicy(IntPtr.Zero, ref attr, 0x00000020, out h); if (st != 0) return LsaNtStatusToWinError(st);
    var k = Str(key);
    if (value == null) { st = LsaStorePrivateData(h, ref k, IntPtr.Zero); } else { var v = Str(value); st = LsaStorePrivateData(h, ref k, ref v); Marshal.FreeHGlobal(v.Buffer); }
    Marshal.FreeHGlobal(k.Buffer); LsaClose(h); return LsaNtStatusToWinError(st);
}
'@
function Set-TfxLsaSecret {
    param([string]$Key, $Value)   # untyped: $null must reach C# to delete the secret
    if (-not ('Tfx.Lsa' -as [type])) { Add-Type -Namespace Tfx -Name Lsa -MemberDefinition $tfxLsaType }
    [Tfx.Lsa]::Store($Key, $Value)
}

Add-TfxPro -Id 'sys-autologon' -Cat 'system' -Mode change -Refs '451' -Params @('User', 'Password', 'Domain') -Sensitive -En 'Auto-logon for kiosk / lab PCs (password kept as an LSA secret, not in the registry)' -He 'כניסה אוטומטית לקיוסק או מחשב מעבדה (הסיסמה נשמרת כסוד LSA, לא ברג''יסטרי)' -Plan 'Winlogon: AutoAdminLogon=1, DefaultUserName, DefaultDomainName; password stored with LsaStorePrivateData("DefaultPassword"); any plain-text DefaultPassword value is removed' -Run {
    param($a)
    if (-not $a.User) { 'Give User (and Password).'; return }
    $w = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    $dom = if ($a.Domain) { $a.Domain } else { $env:COMPUTERNAME }
    $err = Set-TfxLsaSecret 'DefaultPassword' "$($a.Password)"
    if ($err -ne 0) { "LSA secret failed (Win32 error $err). Run TechFlex as administrator."; return }
    Remove-ItemProperty $w -Name DefaultPassword -ErrorAction SilentlyContinue
    Set-ItemProperty $w AutoAdminLogon '1'; Set-ItemProperty $w DefaultUserName $a.User; Set-ItemProperty $w DefaultDomainName $dom
    "Auto-logon set for $dom\$($a.User). The password is an LSA secret. Turn off with sys-autologon-off."
}
Add-TfxPro -Id 'sys-autologon-off' -Cat 'system' -Mode change -Refs '451' -En 'Turn auto-logon off and erase its saved password' -He 'כיבוי כניסה אוטומטית ומחיקת הסיסמה השמורה' -Plan 'Winlogon AutoAdminLogon=0, delete DefaultPassword (registry) and the DefaultPassword LSA secret' -Run {
    $w = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    Set-ItemProperty $w AutoAdminLogon '0'; Remove-ItemProperty $w -Name DefaultPassword -ErrorAction SilentlyContinue
    $err = Set-TfxLsaSecret 'DefaultPassword' $null
    "Auto-logon off. LSA secret removed: $(if ($err -eq 0 -or $err -eq 2) { 'yes' } else { "error $err" })"
}

# 452: servicing locks
Add-TfxPro -Id 'upd-pending' -Cat 'updates' -Refs '452' -En 'Pending servicing locks: pending.xml, RebootPending, file renames, CBS sessions' -He 'נעילות שירות ממתינות: pending.xml, ‏RebootPending, שינויי שם ממתינים' -Run {
    $cbs = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing'
    [PSCustomObject]@{
        'pending.xml'                   = Test-Path "$env:SystemRoot\WinSxS\pending.xml"
        'CBS RebootPending'             = Test-Path "$cbs\RebootPending"
        'CBS PackagesPending'           = Test-Path "$cbs\PackagesPending"
        'WU RebootRequired'             = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
        'PendingFileRenameOperations'   = @(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' 'PendingFileRenameOperations' | Where-Object { $_ }).Count
        'Computer rename pending'       = (Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ActiveComputerName' 'ComputerName') -ne (Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName' 'ComputerName')
        'TrustedInstaller running'      = [bool](Get-Process TiWorker -ErrorAction SilentlyContinue)
    }
    foreach ($p in "$env:SystemRoot\SoftwareDistribution", "$env:SystemRoot\System32\catroot2") {
        $sz = (Get-ChildItem $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        "$p : $([math]::Round($sz / 1MB)) MB"
    }
    'If anything above is True: restart once, then run the update or install again. Still stuck: upd-reset-deep, sto-winsxs.'
}

# 453: delete a locked file at the next restart
Add-TfxPro -Id 'sys-delete-on-reboot' -Cat 'system' -Mode change -Refs '453' -Params @('Path') -En 'Delete a locked file at the next restart' -He 'מחיקת קובץ נעול באתחול הבא' -Plan 'MoveFileEx(Path, null, MOVEFILE_DELAY_UNTIL_REBOOT): Windows deletes it during the next start' -Run {
    param($a)
    if (-not $a.Path -or -not (Test-Path -LiteralPath $a.Path)) { 'Path not found.'; return }
    if (-not ('Tfx.MoveFile' -as [type])) { Add-Type -Namespace Tfx -Name MoveFile -MemberDefinition '[DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] public static extern bool MoveFileEx(string from, string to, int flags);' }
    $full = (Resolve-Path -LiteralPath $a.Path).ProviderPath
    if ([Tfx.MoveFile]::MoveFileEx($full, $null, 4)) { "Scheduled: $full will be deleted at the next restart." } else { "Failed (Win32 error $([Runtime.InteropServices.Marshal]::GetLastWin32Error())). Run as administrator." }
}

# 456: NTFS metadata health
Add-TfxPro -Id 'sto-ntfs-health' -Cat 'storage' -Refs '456' -Params @('Drive') -En 'NTFS health: dirty bit, MFT size, USN journal, NTFS corruption events' -He 'בריאות NTFS: ביט מלוכלך, גודל MFT, יומן USN ואירועי שחיתות' -Run {
    param($a)
    $d = if ($a.Drive) { "$($a.Drive)".TrimEnd(':\') + ':' } else { $env:SystemDrive }
    $dq = Invoke-TfxNative fsutil "dirty query $d"
    if ($dq -match 'Access is denied|Error 5') { 'Dirty bit and MFT details need TechFlex running as administrator.' } else { $dq }
    (Invoke-TfxNative fsutil "fsinfo ntfsinfo $d") -split "`r?`n" | Where-Object { $_ -match 'Mft Valid Data Length|Mft Zone|Bytes Per Cluster|Total Clusters|Free Clusters|NTFS Version' }
    (Invoke-TfxNative fsutil "usn queryjournal $d") -split "`r?`n" | Where-Object { $_ -match 'Maximum Size|Allocation Delta|First Usn|Next Usn' }
    'NTFS / disk events (30 days):'; Get-TfxEvents -Log System -Ids 55, 98, 137, 140, 7, 51, 153 -Days 30 -Max 15
    'Read-only check without downtime: sto-chkdsk-scan. Stuck boot check loop: sto-chkdsk-loop-fix.'
}

# 458: memory slots, channels and speed
Add-TfxPro -Id 'hw-ram-slots' -Cat 'hardware' -Refs '458' -En 'RAM slots: population, dual channel, rated vs running speed, mixed modules' -He 'זיכרון: חריצים, ערוץ כפול, מהירות מדורגת מול בפועל, מודולים מעורבים' -Run {
    $arr = Get-CimInstance Win32_PhysicalMemoryArray | Select-Object -First 1
    $m = @(Get-CimInstance Win32_PhysicalMemory)
    "Slots: $($arr.MemoryDevices)  used: $($m.Count)  max: $([math]::Round($arr.MaxCapacity / 1MB)) GB"
    $m | Select-Object DeviceLocator, BankLabel, Manufacturer, PartNumber, @{ n = 'GB'; e = { $_.Capacity / 1GB } }, @{ n = 'RatedMHz'; e = { $_.Speed } }, @{ n = 'RunningMHz'; e = { $_.ConfiguredClockSpeed } }
    if ($m.Count -eq 1) { 'WARNING: one module = single channel. A second identical stick roughly doubles memory bandwidth.' }
    if (@($m.PartNumber | Sort-Object -Unique).Count -gt 1) { 'NOTE: mixed modules (different part numbers) can force lower speeds or cause instability.' }
    if (@($m | Where-Object { $_.ConfiguredClockSpeed -and $_.Speed -and $_.ConfiguredClockSpeed -lt $_.Speed }).Count) { 'NOTE: running below rated speed - XMP / EXPO may be off in the BIOS.' }
    $cs = Get-CimInstance Win32_ComputerSystem
    "Pagefile automatic: $($cs.AutomaticManagedPagefile)"; Get-CimInstance Win32_PageFileUsage | Select-Object Name, AllocatedBaseSize, CurrentUsage, PeakUsage
    'WHEA memory / PCIe errors (30 days):'; Get-TfxEvents -Log System -Provider 'Microsoft-Windows-WHEA-Logger' -Days 30 -Max 10
}

# 459: camera frame server
Add-TfxPro -Id 'hw-frameserver-restart' -Cat 'hardware' -Mode change -Refs '459' -En 'Restart the camera Frame Server (camera not found 0xA00F4244)' -He 'הפעלה מחדש של שירות המצלמה (מצלמה לא נמצאה 0xA00F4244)' -Plan 'Close the Camera app, restart FrameServer and FrameServerMonitor services' -Run {
    Get-Process WindowsCamera -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    foreach ($s in 'FrameServerMonitor', 'FrameServer') { $sv = Get-Service $s -ErrorAction SilentlyContinue; if ($sv) { Restart-Service $s -Force -ErrorAction SilentlyContinue; "$s : $((Get-Service $s).Status)" } }
    Get-PnpDevice -Class Camera, Image -PresentOnly -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status, Problem
    'Still missing: check the privacy shutter / Fn camera key, then hw-webcam and hw-camera-allow.'
}

# 460: Wi-Fi disconnect reasons
Add-TfxPro -Id 'net-wifi-drops' -Cat 'network' -Refs '460' -En 'Wi-Fi drops: disconnect reasons, roaming between access points, nearby networks' -He 'ניתוקי Wi-Fi: סיבות ניתוק, מעברים בין נקודות גישה, רשתות סביבה' -Run {
    'Disconnects and failures (7 days):'
    Get-TfxEvents -Log 'Microsoft-Windows-WLAN-AutoConfig/Operational' -Ids 8002, 8003, 11006, 12013 -Days 7 -Max 20
    $roam = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-WLAN-AutoConfig/Operational'; Id = 8001; StartTime = (Get-Date).AddDays(-1) } -ErrorAction SilentlyContinue)
    "Connects in the last 24 h: $($roam.Count) $(if ($roam.Count -gt 30) { '(many - the PC is roaming back and forth or losing the signal)' })"
    'Nearby access points:'
    $cur = ''; foreach ($l in (Invoke-TfxNative netsh 'wlan show networks mode=bssid') -split "`r?`n") {
        if ($l -match '^SSID \d+ : (.*)') { $cur = $Matches[1] }
        elseif ($l -match 'Signal\s*:\s*(\d+)%') { $sig = $Matches[1] }
        elseif ($l -match 'Channel\s*:\s*(\d+)') { [PSCustomObject]@{ SSID = $(if ($cur) { $cur } else { '(hidden)' }); SignalPct = $sig; Channel = $Matches[1]; Band = $(if ([int]$Matches[1] -le 14) { '2.4 GHz' } else { '5/6 GHz' }) } }
    }
    'Tune the adapter: net-wifi-nic. Power saving: net-nic-power.'
}

# 461: which service inside svchost uses the CPU / disk
Add-TfxPro -Id 'hw-svchost-top' -Cat 'hardware' -Refs '461' -En 'Busy svchost split into services (CPU, disk I/O) and storage interrupt mode' -He 'פירוק svchost עמוס לשירותים (מעבד, דיסק) ומצב פסיקות האחסון' -Run {
    $a = @{}; Get-Process svchost -ErrorAction SilentlyContinue | ForEach-Object { $a[$_.Id] = $_.TotalProcessorTime.TotalMilliseconds }
    $io1 = @{}; Get-CimInstance Win32_Process -Filter "Name='svchost.exe'" | ForEach-Object { $io1[[int]$_.ProcessId] = [double]$_.ReadTransferCount + [double]$_.WriteTransferCount }
    Start-Sleep -Seconds 3
    $svc = Get-CimInstance Win32_Service -Filter "State='Running'" | Group-Object ProcessId -AsHashTable -AsString
    $cores = [Environment]::ProcessorCount
    $rows = foreach ($p in Get-CimInstance Win32_Process -Filter "Name='svchost.exe'") {
        $pr = Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue; if (-not $pr -or -not $a.ContainsKey([int]$p.ProcessId)) { continue }
        $cpu = ($pr.TotalProcessorTime.TotalMilliseconds - $a[[int]$p.ProcessId]) / 30 / $cores
        $io = ([double]$p.ReadTransferCount + [double]$p.WriteTransferCount - $io1[[int]$p.ProcessId]) / 3 / 1MB
        [PSCustomObject]@{ PID = $p.ProcessId; CPUpct = [math]::Round($cpu, 1); DiskMBs = [math]::Round($io, 2); RAMMB = [math]::Round($pr.WorkingSet64 / 1MB); Services = (@($svc["$($p.ProcessId)"]) | ForEach-Object { $_.Name }) -join ', ' }
    }
    $rows | Sort-Object { $_.CPUpct + $_.DiskMBs } -Descending | Select-Object -First 12
    'Storage controllers (MSI = message-signaled interrupts; line-based on NVMe/AHCI can cause 100% disk on idle PCs):'
    foreach ($d in Get-PnpDevice -Class SCSIAdapter, HDC -PresentOnly -ErrorAction SilentlyContinue | Where-Object InstanceId -like 'PCI\*') {
        $k = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
        $v = Get-TfxRegValue $k 'MSISupported'
        "  $($d.FriendlyName): $(if ($v -eq 1) { 'MSI' } elseif ($v -eq 0) { 'line-based (check the driver)' } else { 'default' })"
    }
}

# 462: remote-support readiness and a temporary admin that removes itself
Add-TfxPro -Id 'net-remote-preflight' -Cat 'network' -Refs '462' -En 'Remote support pre-flight: Quick Assist, WebView2, reachability of AnyDesk / TeamViewer / ScreenConnect / RustDesk' -He 'בדיקה לפני תמיכה מרחוק: Quick Assist, ‏WebView2 וגישה לשרתי AnyDesk/TeamViewer/RustDesk' -Run {
    $qa = Get-AppxPackage -Name 'MicrosoftCorporationII.QuickAssist' -ErrorAction SilentlyContinue
    "Quick Assist: $(if ($qa) { "installed $($qa.Version)" } else { 'not installed (winget install 9P7BP5VNWKX5)' })"
    $wv = Get-TfxRegValue 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}' 'pv'
    "WebView2 runtime: $(if ($wv) { $wv } else { 'missing' })"
    foreach ($h in @('remoteassistance.support.services.microsoft.com', 'boot.net.anydesk.com', 'router1.teamviewer.com', 'screenconnect.com', 'rs-ny.rustdesk.com')) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $ok = try { $c = [System.Net.Sockets.TcpClient]::new(); $t = $c.ConnectAsync($h, 443); $r = $t.Wait(4000) -and $c.Connected; $c.Close(); $r } catch { $false }
        [PSCustomObject]@{ Host = $h; Port443 = $(if ($ok) { 'OK' } else { 'BLOCKED / no answer' }); Ms = $sw.ElapsedMilliseconds }
    }
    'Installed remote tools and agents: sec-remote-tools, ent-remote-agent.'
}
Add-TfxPro -Id 'ent-temp-admin' -Cat 'enterprise' -Mode change -Sensitive -Refs '462' -Params @('Name', 'Hours') -En 'Temporary technician admin that deletes itself after N hours (random password)' -He 'מנהל זמני לטכנאי שנמחק מעצמו אחרי N שעות (סיסמה אקראית)' -Plan 'New-LocalUser <Name> (20-char random password) in Administrators + a one-time SYSTEM scheduled task that removes the account after <Hours> (default 4)' -Run {
    param($a)
    $name = if ($a.Name) { $a.Name } else { 'tfx-tech' }
    $hours = if ("$($a.Hours)" -match '^\d+$') { [int]$a.Hours } else { 4 }
    if (Get-LocalUser -Name $name -ErrorAction SilentlyContinue) { "$name already exists."; return }
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%*-_'.ToCharArray()
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create(); $bytes = [byte[]]::new(20); $rng.GetBytes($bytes)
    $pw = -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
    New-LocalUser -Name $name -Password (ConvertTo-SecureString $pw -AsPlainText -Force) -Description "TechFlex temporary admin (expires in $hours h)" | Out-Null
    Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $name
    $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -Command `"Remove-LocalUser -Name '$name'; Unregister-ScheduledTask -TaskName 'TechFlex-TempAdmin-$name' -Confirm:`$false`""
    $trg = New-ScheduledTaskTrigger -Once -At (Get-Date).AddHours($hours)
    Register-ScheduledTask -TaskName "TechFlex-TempAdmin-$name" -Action $act -Trigger $trg -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
    "Created $name until $((Get-Date).AddHours($hours).ToString('yyyy-MM-dd HH:mm')). Password: $pw"
}

# 457: TLS inspection (corporate proxy re-signing Microsoft certificates)
Add-TfxPro -Id 'net-tls-inspect' -Cat 'network' -Refs '457' -En 'SSL inspection check: who signed the Microsoft / winget certificates this PC sees' -He 'בדיקת יירוט SSL: מי חתם על תעודות Microsoft ו-winget שהמחשב רואה' -Run {
    foreach ($h in 'login.microsoftonline.com', 'cdn.winget.microsoft.com', 'graph.microsoft.com', 'teams.microsoft.com', 'github.com') {
        $r = try {
            $c = [System.Net.Sockets.TcpClient]::new(); if (-not $c.ConnectAsync($h, 443).Wait(5000)) { throw 'timeout' }
            $s = [System.Net.Security.SslStream]::new($c.GetStream(), $false, { $true })
            $s.AuthenticateAsClient($h); $cert = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($s.RemoteCertificate)
            $iss = $cert.Issuer; $s.Dispose(); $c.Close()
            $mitm = $iss -notmatch 'Microsoft|DigiCert|Sectigo|GlobalSign|Let''s Encrypt|Baltimore|Entrust|ISRG|GoDaddy|Amazon|Google Trust'
            [PSCustomObject]@{ Host = $h; Issuer = $iss; Verdict = $(if ($mitm) { 'INSPECTED - a proxy / firewall re-signs TLS (breaks winget, dotnet, az, git)' } else { 'direct' }) }
        } catch { [PSCustomObject]@{ Host = $h; Issuer = ''; Verdict = "no TLS: $_" } }
        $r
    }
    'Teams media also needs UDP 3478-3481 outbound; full endpoint list: net-ms-endpoints, net-port-matrix.'
}

# Pro catalog: network
$T = 'network'

Add-TfxPro -Id 'net-arp-conflict' -Cat $T -Refs '1,366' -En 'IP / MAC conflict check (ARP table + event 4199)' -He 'בדיקת התנגשויות IP ו-MAC (טבלת ARP ואירוע 4199)' -Run {
    $n = Get-NetNeighbor -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.LinkLayerAddress -and $_.LinkLayerAddress -notmatch '^(00-00-00-00-00-00|FF-FF-FF-FF-FF-FF)$' -and $_.IPAddress -notmatch '^(224|239|255)\.' }
    $dupMac = $n | Group-Object LinkLayerAddress | Where-Object { $_.Count -gt 1 }
    "Neighbors: $(@($n).Count)"
    if ($dupMac) { 'Same MAC answering for several IPs (router/dock passthrough, or a conflict):'; $dupMac | ForEach-Object { "  $($_.Name): $(($_.Group.IPAddress) -join ', ')" } } else { 'No duplicate MAC addresses.' }
    'Windows IP-conflict events (Tcpip 4199):'
    Get-TfxEvents -Log System -Ids 4199 -Days 30 -Max 10
}

Add-TfxPro -Id 'net-wol-send' -Cat $T -Mode change -Refs '12' -Params @('MAC') -En 'Send Wake-on-LAN magic packet' -He 'שליחת חבילת Wake-on-LAN' -Plan 'UDP broadcast of a magic packet (6x FF + 16x MAC) to 255.255.255.255:9' -Run {
    param($a)
    $mac = ($a.MAC -replace '[^0-9A-Fa-f]', '')
    if ($mac.Length -ne 12) { throw 'MAC must have 12 hex digits.' }
    $b = [byte[]](0..5 | ForEach-Object { [Convert]::ToByte($mac.Substring($_ * 2, 2), 16) })
    $pkt = [byte[]]((, 0xFF * 6) + ((1..16) | ForEach-Object { $b }))
    $u = [System.Net.Sockets.UdpClient]::new(); $u.EnableBroadcast = $true
    [void]$u.Send($pkt, $pkt.Length, '255.255.255.255', 9); [void]$u.Send($pkt, $pkt.Length, '255.255.255.255', 7); $u.Close()
    "Magic packet sent to $($a.MAC)."
}

Add-TfxPro -Id 'net-wol-ready' -Cat $T -Refs '296' -En 'Wake-on-LAN readiness (NIC, device wake, Fast Startup)' -He 'מוכנות ל-Wake-on-LAN (כרטיס, השכמה, אתחול מהיר)' -Run {
    foreach ($ad in Get-NetAdapter -Physical -ErrorAction SilentlyContinue) {
        $pm = Get-NetAdapterPowerManagement -Name $ad.Name -ErrorAction SilentlyContinue
        $wol = Get-NetAdapterAdvancedProperty -Name $ad.Name -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match 'Wake on Magic|Wake on magic|WOL|Wake on pattern' }
        [PSCustomObject]@{ Adapter = $ad.Name; Status = $ad.Status; MagicPacket = $pm.WakeOnMagicPacket; DeviceSleep = $pm.DeviceSleepOnDisconnect; AllowTurnOff = $pm.AllowComputerToTurnOffDevice; Advanced = (($wol | ForEach-Object { "$($_.DisplayName)=$($_.DisplayValue)" }) -join '; ') }
    }
    $hb = Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled'
    "Fast Startup (HiberbootEnabled) = $hb  (1 often blocks WoL from shutdown)"
    'Devices allowed to wake the PC:'; Invoke-TfxNative powercfg '/devicequery wake_armed'
    'BIOS: WoL / ErP settings can only be checked in the firmware setup.'
}

Add-TfxPro -Id 'net-mtr' -Cat $T -Refs '144' -Params @('Target') -En 'Hop-by-hop loss and latency (MTR style)' -He 'איבוד חבילות וזמן תגובה לכל קפיצה (בסגנון MTR)' -Run {
    param($a)
    $tgt = if ($a.Target) { $a.Target } else { '1.1.1.1' }
    $tr = Test-NetConnection -ComputerName $tgt -TraceRoute -Hops 15 -WarningAction SilentlyContinue
    $i = 0
    foreach ($h in $tr.TraceRoute) {
        $i++
        if ($h -eq '0.0.0.0') { [PSCustomObject]@{ Hop = $i; Address = '*'; 'Loss%' = '-'; Min = '-'; Avg = '-'; Max = '-' }; continue }
        $p = [System.Net.NetworkInformation.Ping]::new(); $t = @(); $lost = 0
        1..10 | ForEach-Object { try { $r = $p.Send($h, 800); if ($r.Status -eq 'Success') { $t += $r.RoundtripTime } else { $lost++ } } catch { $lost++ } }
        [PSCustomObject]@{ Hop = $i; Address = $h; 'Loss%' = $lost * 10; Min = ($t | Measure-Object -Minimum).Minimum; Avg = [math]::Round((($t | Measure-Object -Average).Average), 1); Max = ($t | Measure-Object -Maximum).Maximum; Jitter = if ($t.Count -gt 1) { ($t | Measure-Object -Maximum).Maximum - ($t | Measure-Object -Minimum).Minimum } else { 0 } }
    }
}

Add-TfxPro -Id 'net-mtu' -Cat $T -Refs '63,441' -Params @('Target') -En 'Path MTU discovery (VPN black-hole check)' -He 'גילוי MTU בנתיב (בדיקת חור שחור ב-VPN)' -Run {
    param($a)
    $tgt = if ($a.Target) { $a.Target } else { '1.1.1.1' }
    $lo = 500; $hi = 1472; $best = 0
    while ($lo -le $hi) {
        $mid = [int](($lo + $hi) / 2)
        $o = & ping.exe -n 1 -w 1000 -f -l $mid $tgt 2>&1 | Out-String
        if ($o -match 'TTL=') { $best = $mid; $lo = $mid + 1 } else { $hi = $mid - 1 }
    }
    if ($best -eq 0) { "No reply from $tgt with DF set (ICMP may be blocked)."; return }
    "Largest unfragmented payload to ${tgt}: $best bytes -> path MTU $($best + 28)."
    if ($best + 28 -lt 1500) { "Lower than 1500: VPN/PPPoE in the path. If sites hang over VPN, set the tunnel MTU to $($best + 28) or lower." }
    Get-NetIPInterface -AddressFamily IPv4 -ConnectionState Connected | Select-Object InterfaceAlias, NlMtu, InterfaceMetric
}

Add-TfxPro -Id 'net-vpn-adapters' -Cat $T -Refs '63,253,441' -En 'VPN and virtual adapters (TAP, Wintun, Forti, AnyConnect)' -He 'מתאמי VPN ומתאמים וירטואליים' -Run {
    Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'TAP|Wintun|WireGuard|Fortinet|Forti|AnyConnect|Cisco|PANGP|GlobalProtect|Check Point|SonicWall|OpenVPN|Tailscale|ZeroTier|Hyper-V|VMware|VirtualBox|vEthernet|TunnelBear|NordLynx|Juniper|Pulse' } |
        Select-Object Name, InterfaceDescription, Status, MacAddress, @{ n = 'Hidden'; e = { $_.Hidden } }
    'NDIS/WFP filter drivers bound to adapters:'
    Get-NetAdapterBinding -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -and $_.ComponentID -notmatch '^ms_' } | Select-Object Name, DisplayName, ComponentID | Sort-Object ComponentID -Unique
}

Add-TfxPro -Id 'net-proxy' -Cat $T -Refs '95,412,273' -En 'Proxy audit: WinINET vs WinHTTP, PAC and WPAD' -He 'בדיקת Proxy: ‏WinINET מול WinHTTP, ‏PAC ו-WPAD' -Run {
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    Get-TfxRegReport @(
        @{ Path = $k; Name = 'ProxyEnable'; Good = 0; Note = 'User (WinINET) proxy on/off' },
        @{ Path = $k; Name = 'ProxyServer'; Note = 'User proxy server' },
        @{ Path = $k; Name = 'AutoConfigURL'; Note = 'PAC script (malware and old VPNs leave these)' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\Internet Settings'; Name = 'ProxySettingsPerUser'; Note = 'Policy' }
    )
    'WinHTTP (Windows Update, Store, PowerShell):'; Invoke-TfxNative netsh 'winhttp show proxy'
    try { $w = [System.Net.Dns]::GetHostEntry('wpad'); "WPAD host resolves to $($w.AddressList -join ', ') - auto-discovery is active." } catch { 'No WPAD host on this network.' }
    foreach ($u in 'https://login.microsoftonline.com', 'https://www.msftconnecttest.com/connecttest.txt') {
        try { $p = [System.Net.WebRequest]::GetSystemWebProxy().GetProxy([Uri]$u); "$u -> $(if ($p.AbsoluteUri -eq $u -or $p.AbsoluteUri -eq "$u/") { 'DIRECT' } else { "PROXY $p" })" } catch { }
    }
}

Add-TfxPro -Id 'net-proxy-reset' -Cat $T -Mode change -Refs '95,412' -En 'Reset leftover proxy settings (WinINET + WinHTTP)' -He 'איפוס הגדרות Proxy שנשארו (WinINET ו-WinHTTP)' -Plan "Set HKCU Internet Settings ProxyEnable=0, remove ProxyServer and AutoConfigURL`r`nnetsh winhttp reset proxy" -Run {
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    Set-ItemProperty -LiteralPath $k -Name ProxyEnable -Value 0
    Remove-ItemProperty -LiteralPath $k -Name ProxyServer, AutoConfigURL -ErrorAction SilentlyContinue
    Invoke-TfxNative netsh 'winhttp reset proxy'
    'Proxy settings reset. Reopen browsers.'
}

Add-TfxPro -Id 'net-smb-doctor' -Cat $T -Refs '67,357,439' -Params @('Server') -En 'SMB / NAS access doctor (0x80070035, guest auth, signing)' -He 'אבחון גישה ל-SMB ו-NAS (‏0x80070035, אורח, חתימה)' -Run {
    param($a)
    $c = Get-SmbClientConfiguration -ErrorAction SilentlyContinue
    if ($c) { "Client: EnableInsecureGuestLogons=$($c.EnableInsecureGuestLogons) RequireSecuritySignature=$($c.RequireSecuritySignature) EnableSecuritySignature=$($c.EnableSecuritySignature)" }
    Get-TfxRegReport @(@{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LanmanWorkstation'; Name = 'AllowInsecureGuestAuth'; Note = 'Policy: guest access to NAS' })
    Get-Service LanmanWorkstation, LanmanServer, FDResPub, fdPHost, WebClient, lmhosts -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    'SMB1 client feature:'; try { (Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol-Client -ErrorAction Stop).State } catch { 'unknown' }
    'Open SMB connections:'; Get-SmbConnection -ErrorAction SilentlyContinue | Select-Object ServerName, ShareName, Dialect, Signed, Encrypted
    'Mapped drives:'; Get-SmbMapping -ErrorAction SilentlyContinue | Select-Object LocalPath, RemotePath, Status
    if ($a.Server) {
        $s = $a.Server.Trim('\')
        "Resolving $s : $(try { ([System.Net.Dns]::GetHostAddresses($s) | ForEach-Object IPAddressToString) -join ', ' } catch { 'FAILED (name resolution)' })"
        "TCP 445 to $s : $(Test-TfxPort $s 445)"
        "TCP 139 to $s : $(Test-TfxPort $s 139)"
        Invoke-TfxNative net "view \\$s" 20
    }
}

Add-TfxPro -Id 'net-smb-sessions' -Cat $T -Refs '230' -En 'SMB open files and sessions on this PC' -He 'קבצים פתוחים וחיבורי SMB למחשב הזה' -Run {
    'Sessions:'; Get-SmbSession -ErrorAction SilentlyContinue | Select-Object ClientComputerName, ClientUserName, NumOpens, SecondsIdle
    'Open files:'; Get-SmbOpenFile -ErrorAction SilentlyContinue | Select-Object FileId, ClientUserName, Path | Select-Object -First 50
    'Shares and share permissions:'
    Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '\$$' } | ForEach-Object { $s = $_; Get-SmbShareAccess -Name $s.Name | Select-Object @{ n = 'Share'; e = { $s.Name } }, @{ n = 'Path'; e = { $s.Path } }, AccountName, AccessRight, AccessControlType }
}

Add-TfxPro -Id 'net-smb-close' -Cat $T -Mode change -Refs '230' -Params @('FileId') -En 'Close a locked SMB file by id' -He 'סגירת קובץ SMB נעול לפי מזהה' -Plan 'Close-SmbOpenFile -FileId <FileId> -Force' -Run { param($a); Close-SmbOpenFile -FileId ([uint64]$a.FileId) -Force; "Closed SMB file $($a.FileId)." }

Add-TfxPro -Id 'net-wifi-scan' -Cat $T -Refs '48,460' -En 'Wi-Fi survey: nearby networks and channel congestion' -He 'סקר Wi-Fi: רשתות קרובות ועומס ערוצים' -Run {
    $raw = Invoke-TfxNative netsh 'wlan show networks mode=bssid'
    $rows = [System.Collections.Generic.List[object]]::new(); $ssid = ''
    foreach ($l in $raw -split "`r?`n") {
        if ($l -match '^SSID \d+ : (.*)$') { $ssid = $Matches[1] }
        elseif ($l -match 'BSSID \d+\s*:\s*(\S+)') { $cur = [ordered]@{ SSID = $ssid; BSSID = $Matches[1]; Signal = ''; Band = ''; Channel = '' }; $rows.Add($cur) }
        elseif ($l -match '^\s+Signal\s*:\s*(\d+)%' -and $rows.Count) { $rows[-1].Signal = [int]$Matches[1] }
        elseif ($l -match '^\s+Band\s*:\s*(.+)$' -and $rows.Count) { $rows[-1].Band = $Matches[1].Trim() }
        elseif ($l -match '^\s+Channel\s*:\s*(\d+)' -and $rows.Count) { $rows[-1].Channel = [int]$Matches[1] }
    }
    if (-not $rows.Count) { $raw; return }
    $rows | ForEach-Object { [PSCustomObject]$_ } | Sort-Object Signal -Descending | Select-Object -First 40
    'Networks per channel (pick a quiet one: 1/6/11 on 2.4 GHz):'
    $rows | ForEach-Object { [PSCustomObject]$_ } | Group-Object Channel | Sort-Object { [int]$_.Name } | ForEach-Object { "  ch $($_.Name): $($_.Count) $('#' * $_.Count)" }
}

Add-TfxPro -Id 'net-wifi-nic' -Cat $T -Refs '48,344,460' -En 'Wi-Fi adapter tuning (band, width, roaming)' -He 'כוונון כרטיס Wi-Fi (פס, רוחב ערוץ, נדידה)' -Run {
    $w = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.NdisPhysicalMedium -eq 9 -or $_.InterfaceDescription -match 'Wi-?Fi|Wireless|802\.11' }
    foreach ($ad in $w) { Get-NetAdapterAdvancedProperty -Name $ad.Name | Where-Object { $_.DisplayName -match 'Band|Roam|Width|802\.11|Mode|MIMO|Power|Throughput|U-APSD|Preferred' } | Select-Object @{ n = 'Adapter'; e = { $ad.Name } }, DisplayName, DisplayValue }
    (Invoke-TfxNative netsh 'wlan show interfaces') -split "`r?`n" | Where-Object { $_ -match 'Radio type|Band|Channel|Receive rate|Transmit rate|Signal' }
}

Add-TfxPro -Id 'net-ipv6' -Cat $T -Refs '181' -En 'IPv6 health and prefix policy' -He 'בריאות IPv6 ומדיניות קידומות' -Run {
    "DisabledComponents = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters' 'DisabledComponents')  (0x20 = prefer IPv4)"
    Get-NetIPAddress -AddressFamily IPv6 -ErrorAction SilentlyContinue | Where-Object { $_.PrefixOrigin -ne 'WellKnown' -and $_.IPAddress -notmatch '^fe80' } | Select-Object InterfaceAlias, PrefixOrigin, AddressState
    foreach ($h in 'ipv6.google.com') {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $ok = try { $ip = [System.Net.Dns]::GetHostAddresses($h) | Where-Object AddressFamily -eq 'InterNetworkV6' | Select-Object -First 1; if ($ip) { $c = [System.Net.Sockets.TcpClient]::new([System.Net.Sockets.AddressFamily]::InterNetworkV6); $ar = $c.BeginConnect($ip, 443, $null, $null); $r = $ar.AsyncWaitHandle.WaitOne(3000) -and $c.Connected; $c.Close(); $r } else { $false } } catch { $false }
        "IPv6 HTTPS to ${h}: $(if ($ok) { "OK ($($sw.ElapsedMilliseconds) ms)" } else { 'FAILED - if browsing stalls ~5 s before loading, prefer IPv4 (net-ipv4-prefer).' })"
    }
    Invoke-TfxNative netsh 'interface ipv6 show prefixpolicies'
}

Add-TfxPro -Id 'net-ipv4-prefer' -Cat $T -Mode change -Refs '181' -En 'Prefer IPv4 over IPv6 (keeps IPv6 on)' -He 'העדפת IPv4 על IPv6 (‏IPv6 נשאר פעיל)' -Plan 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters DisabledComponents = 0x20 (reboot needed)' -Run {
    Set-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters' -Name DisabledComponents -Value 0x20 -Type DWord
    'Done. Restart the PC for the prefix policy to apply.'
}

Add-TfxPro -Id 'net-link-speed' -Cat $T -Refs '182,87' -En 'Ethernet link speed and cable check' -He 'מהירות קישור Ethernet ובדיקת כבל' -Run {
    foreach ($ad in Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.NdisPhysicalMedium -ne 9 -and $_.InterfaceDescription -notmatch 'Wi-?Fi|Wireless|Bluetooth' }) {
        $bps = $ad.ReceiveLinkSpeed
        $flag = if ($ad.Status -ne 'Up') { '' } elseif ($bps -le 100000000) { 'SLOW: 100 Mbps or less - check cable (Cat5e+), wall jack, switch port' } else { 'OK' }
        $st = Get-NetAdapterStatistics -Name $ad.Name -ErrorAction SilentlyContinue
        [PSCustomObject]@{ Adapter = $ad.Name; Status = $ad.Status; Speed = $ad.LinkSpeed; Duplex = $ad.FullDuplex; RxErrors = $st.ReceivedPacketErrors; TxErrors = $st.OutboundPacketErrors; Verdict = $flag }
        Get-NetAdapterAdvancedProperty -Name $ad.Name -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match 'Speed & Duplex|Jumbo|Receive Side Scaling|Energy|Green' } | Select-Object @{ n = 'Adapter'; e = { $ad.Name } }, DisplayName, DisplayValue
    }
    'SMB Multichannel:'; Get-SmbClientConfiguration -ErrorAction SilentlyContinue | Select-Object EnableMultiChannel
}

Add-TfxPro -Id 'net-nic-power' -Cat $T -Refs '157,416,460' -En 'NIC power saving (Wi-Fi dead after sleep)' -He 'חיסכון חשמל בכרטיס רשת (Wi-Fi מת אחרי שינה)' -Run {
    foreach ($ad in Get-NetAdapter -Physical -ErrorAction SilentlyContinue) {
        $pm = Get-NetAdapterPowerManagement -Name $ad.Name -ErrorAction SilentlyContinue
        [PSCustomObject]@{ Adapter = $ad.Name; AllowComputerToTurnOff = $pm.AllowComputerToTurnOffDevice; SelectiveSuspend = $pm.SelectiveSuspend; EEE = ((Get-NetAdapterAdvancedProperty -Name $ad.Name -ErrorAction SilentlyContinue | Where-Object DisplayName -match 'Energy|Green|EEE' | ForEach-Object { "$($_.DisplayName)=$($_.DisplayValue)" }) -join '; ') }
    }
}

Add-TfxPro -Id 'net-nic-power-off' -Cat $T -Mode change -Refs '157,416' -En 'Turn off NIC power saving and EEE' -He 'כיבוי חיסכון חשמל ו-EEE בכרטיסי רשת' -Plan "Disable-NetAdapterPowerManagement on physical adapters`r`nSet 'Energy Efficient Ethernet'/'Green Ethernet' to Disabled where present" -Run {
    foreach ($ad in Get-NetAdapter -Physical -ErrorAction SilentlyContinue) {
        try { Disable-NetAdapterPowerManagement -Name $ad.Name -NoRestart -ErrorAction Stop; "$($ad.Name): power management off" } catch { "$($ad.Name): $($_.Exception.Message)" }
        Get-NetAdapterAdvancedProperty -Name $ad.Name -ErrorAction SilentlyContinue | Where-Object DisplayName -match 'Energy Efficient|Green Ethernet|EEE' | ForEach-Object {
            try { Set-NetAdapterAdvancedProperty -Name $ad.Name -DisplayName $_.DisplayName -DisplayValue 'Disabled' -NoRestart -ErrorAction Stop; "$($ad.Name): $($_.DisplayName) = Disabled" } catch { }
        }
    }
    'Restart the adapters or the PC to apply.'
}

Add-TfxPro -Id 'net-category' -Cat $T -Refs '161' -En 'Network profiles (Public / Private) and stale profiles' -He 'פרופילי רשת (ציבורית/פרטית) ופרופילים ישנים' -Run {
    Get-NetConnectionProfile -ErrorAction SilentlyContinue | Select-Object Name, InterfaceAlias, NetworkCategory, IPv4Connectivity
    $p = Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NetworkList\Profiles' -ErrorAction SilentlyContinue
    "Saved network profiles: $(@($p).Count)"
    $p | ForEach-Object { $v = Get-ItemProperty $_.PSPath; [PSCustomObject]@{ Name = $v.ProfileName; Category = @('Public', 'Private', 'Domain')[[int]$v.Category] } } | Select-Object -First 40
}

Add-TfxPro -Id 'net-set-private' -Cat $T -Mode change -Refs '161' -En 'Set the connected network to Private' -He 'הגדרת הרשת המחוברת כפרטית' -Plan 'Set-NetConnectionProfile -NetworkCategory Private for every connected non-domain profile' -Run {
    Get-NetConnectionProfile | Where-Object NetworkCategory -ne 'DomainAuthenticated' | ForEach-Object { Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Private; "$($_.Name) -> Private" }
}

Add-TfxPro -Id 'net-profiles-purge' -Cat $T -Mode change -Refs '161' -En 'Delete stale saved network profiles (Network 2, 3...)' -He 'מחיקת פרופילי רשת ישנים (Network 2, 3...)' -Plan 'Remove NetworkList\Profiles and Signatures entries that are not connected now' -Run {
    $active = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object Name)
    $n = 0
    foreach ($p in Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NetworkList\Profiles') {
        $name = (Get-ItemProperty $p.PSPath).ProfileName
        if ($active -contains $name) { continue }
        Remove-Item $p.PSPath -Recurse -Force; $n++
        foreach ($sig in 'Managed', 'Unmanaged') { Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NetworkList\Signatures\$sig" -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty $_.PSPath).ProfileGuid -eq $p.PSChildName } | Remove-Item -Recurse -Force }
    }
    "Removed $n stale profiles."
}

Add-TfxPro -Id 'net-excluded-ports' -Cat $T -Refs '164' -En 'Hyper-V / WinNAT reserved port ranges' -He 'טווחי פורטים שמורים של Hyper-V ו-WinNAT' -Run {
    Invoke-TfxNative netsh 'int ipv4 show excludedportrange protocol=tcp'
    foreach ($p in 3000, 5000, 5432, 8000, 8080, 8443) {
        $hit = (Invoke-TfxNative netsh 'int ipv4 show excludedportrange protocol=tcp') -split "`r?`n" | Where-Object { $_ -match '^\s*(\d+)\s+(\d+)' -and [int]$Matches[1] -le $p -and [int]$Matches[2] -ge $p }
        if ($hit) { "Port $p is reserved -> dev servers on $p will fail. Fix: net stop winnat; net start winnat (or set a dynamic port range)." }
    }
}

Add-TfxPro -Id 'net-winnat-restart' -Cat $T -Mode change -Refs '164' -En 'Restart WinNAT to release reserved ports' -He 'הפעלה מחדש של WinNAT לשחרור פורטים' -Plan 'net stop winnat; net start winnat' -Run { Invoke-TfxNative net 'stop winnat'; Invoke-TfxNative net 'start winnat' }

Add-TfxPro -Id 'net-hosts-portproxy' -Cat $T -Refs '199,454' -En 'hosts file overrides and portproxy rules' -He 'שינויים בקובץ hosts וכללי portproxy' -Run {
    $h = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    $lines = Get-Content -LiteralPath $h -ErrorAction SilentlyContinue | Where-Object { $_ -and $_ -notmatch '^\s*#' }
    "hosts entries: $(@($lines).Count)"; $lines
    'portproxy:'; Invoke-TfxNative netsh 'interface portproxy show all'
}

Add-TfxPro -Id 'net-dhcp-lease' -Cat $T -Refs '231' -En 'DHCP lease and DNS registration (A / PTR)' -He 'חכירת DHCP ורישום DNS (‏A ו-PTR)' -Run {
    Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' | ForEach-Object {
        [PSCustomObject]@{ Adapter = $_.Description; DHCP = $_.DHCPEnabled; Server = $_.DHCPServer; Obtained = $_.DHCPLeaseObtained; Expires = $_.DHCPLeaseExpires; DnsDomain = $_.DNSDomain; RegisterDns = $_.FullDNSRegistrationEnabled }
    }
    $fq = [System.Net.Dns]::GetHostEntry('').HostName
    $a = try { Resolve-DnsName $fq -Type A -ErrorAction Stop | Where-Object Type -eq 'A' | ForEach-Object IPAddress } catch { $null }
    "Forward (A) for this PC: $(if ($a) { 'found' } else { 'NOT registered' })"
    foreach ($ip in $a) { "Reverse (PTR) for it: $(try { (Resolve-DnsName $ip -Type PTR -ErrorAction Stop).NameHost } catch { 'NOT found' })" }
}

Add-TfxPro -Id 'net-rogue-dhcp' -Cat $T -Refs '209,435' -En 'Rogue DHCP server detector' -He 'גילוי שרת DHCP זר ברשת' -Run {
    $mac = (Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Select-Object -First 1).MacAddress -replace '-', ''
    if (-not $mac) { 'No connected adapter.'; return }
    $xid = [byte[]](1..4 | ForEach-Object { Get-Random -Maximum 256 })
    $p = [byte[]]::new(300); $p[0] = 1; $p[1] = 1; $p[2] = 6; [Array]::Copy($xid, 0, $p, 4, 4); $p[10] = 0x80
    for ($i = 0; $i -lt 6; $i++) { $p[28 + $i] = [Convert]::ToByte($mac.Substring($i * 2, 2), 16) }
    $p[236] = 99; $p[237] = 130; $p[238] = 83; $p[239] = 99; $p[240] = 53; $p[241] = 1; $p[242] = 1; $p[243] = 255
    $u = [System.Net.Sockets.UdpClient]::new()
    try {
        $u.Client.SetSocketOption('Socket', 'ReuseAddress', $true); $u.ExclusiveAddressUse = $false
        $u.Client.Bind([System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any, 68)); $u.EnableBroadcast = $true
    }
    catch { "Cannot listen on UDP 68 ($($_.Exception.Message)). Known DHCP servers from leases:"; Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'DHCPEnabled=True AND IPEnabled=True' | Select-Object Description, DHCPServer; return }
    [void]$u.Send($p, $p.Length, [System.Net.IPEndPoint]::new([System.Net.IPAddress]::Broadcast, 67))
    $u.Client.ReceiveTimeout = 1000; $servers = @{}; $end = (Get-Date).AddSeconds(5)
    while ((Get-Date) -lt $end) {
        try { $ep = [System.Net.IPEndPoint]::new(0, 0); $r = $u.Receive([ref]$ep); if ($r.Length -gt 240 -and $r[0] -eq 2) { $off = [System.Net.IPAddress]::new([byte[]]$r[16..19]); $servers["$($ep.Address)"] = "offered $off" } } catch { }
    }
    $u.Close()
    if (-not $servers.Count) { 'No DHCP offers received in 5 s (the Windows DHCP client may own port 68).' }
    elseif ($servers.Count -eq 1) { $servers.GetEnumerator() | ForEach-Object { "One DHCP server answered: $($_.Key) ($($_.Value))." } }
    else { 'MORE THAN ONE DHCP server answered - a rogue router is likely on this LAN:'; $servers.GetEnumerator() | ForEach-Object { "  $($_.Key): $($_.Value)" } }
    Get-NetNeighbor -AddressFamily IPv4 | Where-Object { $servers.ContainsKey($_.IPAddress) } | Select-Object IPAddress, LinkLayerAddress
}

Add-TfxPro -Id 'net-name-matrix' -Cat $T -Refs '228,454' -Params @('Name') -En 'Name resolution matrix (DNS, hosts, LLMNR, NetBIOS, mDNS)' -He 'טבלת זיהוי שמות (DNS, ‏hosts, ‏LLMNR, ‏NetBIOS, ‏mDNS)' -Run {
    param($a)
    $n = $a.Name
    $try = { param($s) try { (& $s | Where-Object { $_.IPAddress } | ForEach-Object IPAddress) -join ', ' } catch { "fail: $($_.Exception.Message)" } }
    [PSCustomObject]@{ Method = 'DNS'; Result = & $try { Resolve-DnsName $n -DnsOnly -ErrorAction Stop } }
    [PSCustomObject]@{ Method = 'LLMNR/NetBIOS'; Result = & $try { Resolve-DnsName $n -LlmnrNetbiosOnly -ErrorAction Stop } }
    [PSCustomObject]@{ Method = 'mDNS (.local)'; Result = & $try { Resolve-DnsName "$($n.Split('.')[0]).local" -ErrorAction Stop } }
    [PSCustomObject]@{ Method = 'hosts file'; Result = ((Get-Content "$env:SystemRoot\System32\drivers\etc\hosts" | Where-Object { $_ -notmatch '^\s*#' -and $_ -match "\s$([regex]::Escape($n))(\s|$)" }) -join '; ') }
    [PSCustomObject]@{ Method = 'System (all)'; Result = try { ([System.Net.Dns]::GetHostAddresses($n) | ForEach-Object IPAddressToString) -join ', ' } catch { 'fail' } }
    "LLMNR policy EnableMulticast = $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast')"
}

Add-TfxPro -Id 'net-llmnr-off' -Cat $T -Mode change -Refs '228' -En 'Harden name resolution: turn off LLMNR and NetBIOS' -He 'הקשחה: כיבוי LLMNR ו-NetBIOS' -Plan "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient EnableMulticast=0`r`nNetBIOS over TCP/IP = disabled on all adapters (SetTcpipNetbios 2)" -Run {
    New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' -Force | Out-Null
    Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' -Name EnableMulticast -Value 0 -Type DWord
    Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' | ForEach-Object { [void](Invoke-CimMethod -InputObject $_ -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = [uint32]2 }) }
    'LLMNR and NetBIOS turned off. Old devices that need NetBIOS names will need DNS entries.'
}

Add-TfxPro -Id 'net-split-dns' -Cat $T -Refs '341,454' -Params @('Name') -En 'Split DNS comparator (local DNS vs router vs public)' -He 'השוואת DNS מפוצל (מקומי מול נתב מול ציבורי)' -Run {
    param($a)
    $servers = @(Get-DnsClientServerAddress -AddressFamily IPv4 | ForEach-Object ServerAddresses | Select-Object -Unique)
    $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
    foreach ($s in @($servers + $gw + '1.1.1.1' + '8.8.8.8') | Where-Object { $_ } | Select-Object -Unique) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $r = try { (Resolve-DnsName $a.Name -Server $s -DnsOnly -QuickTimeout -ErrorAction Stop | Where-Object { $_.IPAddress } | ForEach-Object IPAddress) -join ', ' } catch { "fail ($($_.Exception.Message.Split('.')[0]))" }
        [PSCustomObject]@{ Server = $s; Answer = $r; Ms = $sw.ElapsedMilliseconds }
    }
}

Add-TfxPro -Id 'net-dns-cache' -Cat $T -Refs '346,454' -En 'DNS cache with failed (NXDOMAIN) entries' -He 'מטמון DNS כולל רשומות שנכשלו' -Run {
    $c = Get-DnsClientCache -ErrorAction SilentlyContinue
    "Entries: $(@($c).Count)"
    'Negative / failed entries:'; $c | Where-Object { $_.Status -ne 0 } | Select-Object Entry, Status, TimeToLive | Select-Object -First 30
}

Add-TfxPro -Id 'net-dns-flush' -Cat $T -Mode change -Refs '346,454' -En 'Flush DNS cache' -He 'ניקוי מטמון DNS' -Plan 'Clear-DnsClientCache' -Run { Clear-DnsClientCache; 'DNS cache flushed.' }

Add-TfxPro -Id 'net-nrpt' -Cat $T -Refs '290' -En 'VPN split DNS (NRPT) and DNS suffixes' -He 'DNS מפוצל של VPN ‏(NRPT) וסיומות DNS' -Run {
    'NRPT rules:'; Get-DnsClientNrptPolicy -ErrorAction SilentlyContinue | Select-Object Namespace, NameServers
    'Suffix search list:'; (Get-DnsClientGlobalSetting).SuffixSearchList
    Get-DnsClient | Where-Object ConnectionSpecificSuffix | Select-Object InterfaceAlias, ConnectionSpecificSuffix, RegisterThisConnectionsAddress
}

Add-TfxPro -Id 'net-routes' -Cat $T -Refs '360' -En 'Routing table and interface metrics (multi-NIC conflicts)' -He 'טבלת ניתוב ומדדי ממשקים (התנגשויות בין כרטיסים)' -Run {
    'Default routes (lowest RouteMetric+InterfaceMetric wins):'
    Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | ForEach-Object { $i = Get-NetIPInterface -InterfaceIndex $_.ifIndex -AddressFamily IPv4; [PSCustomObject]@{ Interface = $_.InterfaceAlias; Gateway = $_.NextHop; RouteMetric = $_.RouteMetric; IfMetric = $i.InterfaceMetric; Total = $_.RouteMetric + $i.InterfaceMetric; AutoMetric = $i.AutomaticMetric } } | Sort-Object Total
}

Add-TfxPro -Id 'net-public-ip' -Cat $T -Refs '328' -En 'Public IP, ISP location and egress DNS' -He 'כתובת IP ציבורית, ספק ו-DNS יוצא' -Run {
    try { (Invoke-WebRequest 'https://cloudflare.com/cdn-cgi/trace' -UseBasicParsing -TimeoutSec 8).Content -split "`n" | Where-Object { $_ -match '^(ip|loc|colo|warp|tls|http)=' } } catch { "trace failed: $($_.Exception.Message)" }
    try { 'Egress DNS resolver: ' + ((Resolve-DnsName whoami.akamai.net -Type A -ErrorAction Stop | Where-Object IPAddress | ForEach-Object IPAddress) -join ', ') } catch { }
}

Add-TfxPro -Id 'net-port-matrix' -Cat $T -Refs '239,227,316,457' -Params @('Host') -En 'Port reachability matrix (AD, SMB, RDP, mail, web, RMM)' -He 'טבלת זמינות פורטים (AD, ‏SMB, ‏RDP, דואר, ווב, ניטור)' -Run {
    param($a)
    $ports = [ordered]@{ 53 = 'DNS'; 88 = 'Kerberos'; 135 = 'RPC'; 139 = 'NetBIOS'; 389 = 'LDAP'; 443 = 'HTTPS'; 445 = 'SMB'; 465 = 'SMTPS'; 587 = 'Submission'; 636 = 'LDAPS'; 993 = 'IMAPS'; 1433 = 'SQL'; 3389 = 'RDP'; 5985 = 'WinRM'; 9100 = 'Printer RAW'; 10050 = 'Zabbix' }
    $jobs = foreach ($p in $ports.Keys) { $c = [System.Net.Sockets.TcpClient]::new(); @{ P = $p; C = $c; A = $c.BeginConnect($a.Host, $p, $null, $null) } }
    Start-Sleep -Milliseconds 1800
    foreach ($j in $jobs) { [PSCustomObject]@{ Port = $j.P; Service = $ports[$j.P]; Open = ($j.A.IsCompleted -and $j.C.Connected) }; $j.C.Close() }
}

Add-TfxPro -Id 'net-watchlist' -Cat $T -Refs '272' -Params @('Hosts') -En 'Live watchlist: gateway, DNS and your hosts (30 s)' -He 'רשימת מעקב חיה: נתב, DNS ומכשירים (30 שניות)' -Run {
    param($a)
    $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
    $list = @($gw) + @(Get-DnsClientServerAddress -AddressFamily IPv4 | ForEach-Object ServerAddresses | Select-Object -First 1) + @("$($a.Hosts)" -split '[,; ]+' | Where-Object { $_ })
    $list = $list | Where-Object { $_ } | Select-Object -Unique
    $stat = @{}; foreach ($h in $list) { $stat[$h] = @{ Ok = 0; Fail = 0; Ms = @() } }
    $p = [System.Net.NetworkInformation.Ping]::new()
    for ($i = 0; $i -lt 15; $i++) { foreach ($h in $list) { try { $r = $p.Send($h, 900); if ($r.Status -eq 'Success') { $stat[$h].Ok++; $stat[$h].Ms += $r.RoundtripTime } else { $stat[$h].Fail++ } } catch { $stat[$h].Fail++ } }; Start-Sleep -Milliseconds 1000 }
    foreach ($h in $list) { [PSCustomObject]@{ Host = $h; Replies = $stat[$h].Ok; Lost = $stat[$h].Fail; AvgMs = if ($stat[$h].Ms) { [math]::Round(($stat[$h].Ms | Measure-Object -Average).Average, 1) } else { '-' }; MaxMs = ($stat[$h].Ms | Measure-Object -Maximum).Maximum } }
}

Add-TfxPro -Id 'net-pktmon' -Cat $T -Mode change -Refs '41,334' -Params @('Seconds') -En 'Packet capture with pktmon (no Wireshark install)' -He 'הקלטת תעבורה עם pktmon (בלי להתקין Wireshark)' -Plan "pktmon filter add -p 53; -p 67; -p 68; -t TCP SYN`r`npktmon start --capture --pkt-size 0 -f <Documents>\TechFlex-Reports\capture.etl`r`nwait, pktmon stop, pktmon etl2pcap -> capture.pcapng" -Run {
    param($a)
    $sec = if ($a.Seconds -match '^\d+$') { [int]$a.Seconds } else { 20 }
    $d = Get-TfxReportDir; $etl = Join-Path $d ("capture-{0:yyyyMMdd-HHmmss}.etl" -f (Get-Date))
    Invoke-TfxNative pktmon 'filter remove' | Out-Null
    Invoke-TfxNative pktmon 'filter add DNS -p 53' | Out-Null
    Invoke-TfxNative pktmon 'filter add DHCP -p 67' | Out-Null
    Invoke-TfxNative pktmon 'filter add DHCPc -p 68' | Out-Null
    Invoke-TfxNative pktmon 'filter add EAPOL -d 0x888E' | Out-Null
    Invoke-TfxNative pktmon 'filter add SYN -t TCP SYN' | Out-Null
    Invoke-TfxNative pktmon "start --capture --pkt-size 0 -f `"$etl`""
    Start-Sleep -Seconds $sec
    Invoke-TfxNative pktmon 'stop'
    Invoke-TfxNative pktmon 'filter remove' | Out-Null
    $pcap = [IO.Path]::ChangeExtension($etl, '.pcapng')
    Invoke-TfxNative pktmon "etl2pcap `"$etl`" -o `"$pcap`""
    $txt = Invoke-TfxNative pktmon "etl2txt `"$etl`" -o `"$([IO.Path]::ChangeExtension($etl, '.txt'))`""
    "Saved: $pcap (open in Wireshark) and a text version next to it."
}

Add-TfxPro -Id 'net-reset-safe' -Cat $T -Mode change -Refs '324' -En 'Full network reset that keeps static IPs' -He 'איפוס רשת מלא ששומר כתובות IP קבועות' -Plan "Save every static IPv4/gateway/DNS to %LOCALAPPDATA%\TechFlex-Toolkit\net-backup.json`r`nnetsh winsock reset; netsh int ip reset; netsh winhttp reset proxy; ipconfig /flushdns`r`nRegister RunOnce that re-applies the saved static settings after the reboot" -Run {
    $bk = foreach ($c in Get-NetIPConfiguration | Where-Object { $_.IPv4Address }) {
        $if = Get-NetIPInterface -InterfaceIndex $c.InterfaceIndex -AddressFamily IPv4
        if ($if.Dhcp -eq 'Disabled') { [PSCustomObject]@{ Alias = $c.InterfaceAlias; IP = $c.IPv4Address.IPAddress; Prefix = $c.IPv4Address.PrefixLength; Gateway = $c.IPv4DefaultGateway.NextHop; Dns = @($c.DNSServer | Where-Object AddressFamily -eq 2 | ForEach-Object ServerAddresses) } }
    }
    $f = Join-Path (Get-TfxStateDir) 'net-backup.json'
    @($bk) | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $f -Encoding UTF8
    "Saved $(@($bk).Count) static configuration(s) to $f"
    Invoke-TfxNative netsh 'winsock reset'; Invoke-TfxNative netsh 'int ip reset'; Invoke-TfxNative netsh 'winhttp reset proxy'; Invoke-TfxNative ipconfig '/flushdns'
    if (@($bk).Count) {
        $ps = Join-Path (Get-TfxStateDir) 'net-restore.ps1'
        @'
$b = Get-Content -LiteralPath "$env:LOCALAPPDATA\TechFlex-Toolkit\net-backup.json" -Raw | ConvertFrom-Json
foreach ($c in @($b)) {
  try { Remove-NetIPAddress -InterfaceAlias $c.Alias -AddressFamily IPv4 -Confirm:$false -ErrorAction SilentlyContinue
        $p = @{ InterfaceAlias = $c.Alias; IPAddress = $c.IP; PrefixLength = $c.Prefix }; if ($c.Gateway) { $p.DefaultGateway = $c.Gateway }
        New-NetIPAddress @p -ErrorAction Stop | Out-Null; if ($c.Dns) { Set-DnsClientServerAddress -InterfaceAlias $c.Alias -ServerAddresses $c.Dns } } catch { }
}
'@ | Set-Content -LiteralPath $ps -Encoding UTF8
        Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -Name 'TechFlexNetRestore' -Value "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ps`""
        'Static settings will be re-applied automatically after the reboot.'
    }
    'Restart the PC to finish the reset.'
}

Add-TfxPro -Id 'net-ncsi' -Cat $T -Refs '267' -En 'False "No Internet" globe (NCSI) check' -He 'בדיקת "אין אינטרנט" שגוי (NCSI)' -Run {
    Get-TfxRegReport @(
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\NlaSvc\Parameters\Internet'; Name = 'EnableActiveProbing'; Good = 1; Note = '0 = Windows never checks, globe may stay' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\NetworkConnectivityStatusIndicator'; Name = 'NoActiveProbe'; Note = 'Policy' },
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\NlaSvc\Parameters\Internet'; Name = 'ActiveWebProbeHost'; Note = 'Probe host' }
    )
    try { $r = Invoke-WebRequest 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 6 -MaximumRedirection 0 -ErrorAction Stop; "Probe page: '$($r.Content)' (expected 'Microsoft Connect Test')" } catch { "Probe page failed or redirected (captive portal / proxy): $($_.Exception.Message)" }
    try { "dns.msftncsi.com -> $((Resolve-DnsName dns.msftncsi.com -Type A -ErrorAction Stop | Where-Object IPAddress).IPAddress) (expected 131.107.255.255)" } catch { 'dns.msftncsi.com does not resolve.' }
    Get-NetConnectionProfile | Select-Object Name, IPv4Connectivity, IPv6Connectivity
}

Add-TfxPro -Id 'net-airplane' -Cat $T -Refs '332' -En 'Airplane mode / greyed-out Wi-Fi check' -He 'בדיקת מצב טיסה ו-Wi-Fi אפור' -Run {
    Get-Service RmSvc, WlanSvc -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-NetAdapter -IncludeHidden | Where-Object { $_.InterfaceDescription -match 'Wi-?Fi|Wireless|802\.11' } | Select-Object Name, InterfaceDescription, Status, AdminStatus
    Get-PnpDevice -Class Net -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'Wi-?Fi|Wireless' } | Select-Object FriendlyName, Status, Problem
    Invoke-TfxNative netsh 'wlan show interfaces'
}

Add-TfxPro -Id 'net-airplane-fix' -Cat $T -Mode change -Refs '332' -En 'Fix stuck airplane mode (restart radio service, bounce Wi-Fi)' -He 'תיקון מצב טיסה תקוע (שירות רדיו וכרטיס Wi-Fi)' -Plan "Restart-Service RmSvc; set RadioEnable=1 for Wi-Fi device`r`nDisable-PnpDevice / Enable-PnpDevice on the Wi-Fi adapter" -Run {
    Restart-Service RmSvc -Force -ErrorAction SilentlyContinue
    foreach ($d in Get-PnpDevice -Class Net | Where-Object { $_.FriendlyName -match 'Wi-?Fi|Wireless' }) {
        Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction SilentlyContinue; Start-Sleep 2
        Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction SilentlyContinue; "$($d.FriendlyName) restarted"
    }
}

Add-TfxPro -Id 'net-ics' -Cat $T -Mode change -Refs '396' -Params @('FromAdapter', 'ToAdapter') -En 'Share this PC internet to another adapter (ICS)' -He 'שיתוף האינטרנט של המחשב לכרטיס אחר (ICS)' -Plan 'HNetCfg.HNetShare: EnableSharing(0) on FromAdapter (public), EnableSharing(1) on ToAdapter (private, becomes 192.168.137.1)' -Run {
    param($a)
    $m = New-Object -ComObject HNetCfg.HNetShare
    $from = $null; $to = $null
    foreach ($c in $m.EnumEveryConnection) { $p = $m.NetConnectionProps($c); if ($p.Name -eq $a.FromAdapter) { $from = $c }; if ($p.Name -eq $a.ToAdapter) { $to = $c } }
    if (-not $from -or -not $to) { "Adapter names: $((@($m.EnumEveryConnection) | ForEach-Object { $m.NetConnectionProps($_).Name }) -join ', ')"; throw 'Adapter not found.' }
    $m.INetSharingConfigurationForINetConnection($from).EnableSharing(0)
    $m.INetSharingConfigurationForINetConnection($to).EnableSharing(1)
    "Sharing $($a.FromAdapter) -> $($a.ToAdapter). Devices on $($a.ToAdapter) get 192.168.137.x by DHCP."
}

Add-TfxPro -Id 'net-ics-off' -Cat $T -Mode change -Refs '396' -En 'Turn off internet connection sharing' -He 'כיבוי שיתוף חיבור אינטרנט' -Plan 'DisableSharing on every connection' -Run {
    $m = New-Object -ComObject HNetCfg.HNetShare
    foreach ($c in $m.EnumEveryConnection) { $cfg = $m.INetSharingConfigurationForINetConnection($c); if ($cfg.SharingEnabled) { $cfg.DisableSharing(); "Stopped on $($m.NetConnectionProps($c).Name)" } }
}

Add-TfxPro -Id 'net-subnet' -Cat $T -Refs '392' -Params @('CIDR') -En 'Subnet calculator and free static IP finder' -He 'מחשבון רשת ומציאת כתובות פנויות' -Run {
    param($a)
    $cidr = if ($a.CIDR) { $a.CIDR } else { $c = Get-NetIPConfiguration | Where-Object IPv4DefaultGateway | Select-Object -First 1; "$($c.IPv4Address.IPAddress)/$($c.IPv4Address.PrefixLength)" }
    $ip, $len = $cidr -split '/'; $len = [int]$len
    $b = [System.Net.IPAddress]::Parse($ip).GetAddressBytes(); [Array]::Reverse($b); $n = [BitConverter]::ToUInt32($b, 0)
    $mask = if ($len -eq 0) { [uint32]0 } else { [uint32]([math]::Pow(2, 32) - [math]::Pow(2, 32 - $len)) }
    $net = $n -band $mask; $bc = $net -bor (-bnot $mask -band 0xFFFFFFFF)
    $toIp = { param([uint32]$v) $x = [BitConverter]::GetBytes($v); [Array]::Reverse($x); ([System.Net.IPAddress]::new($x)).ToString() }
    "Network $(& $toIp $net)/$len  mask $(& $toIp $mask)  broadcast $(& $toIp $bc)  usable $(& $toIp ($net + 1)) - $(& $toIp ($bc - 1))  hosts $([math]::Max(0, $bc - $net - 1))"
    if ($len -lt 24) { 'Free-IP sweep only runs on /24 or smaller.'; return }
    $tasks = @{}
    for ($v = $net + 1; $v -lt $bc; $v++) { $h = & $toIp $v; $tasks[$h] = ([System.Net.NetworkInformation.Ping]::new()).SendPingAsync($h, 700) }
    try { [System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]@($tasks.Values), 5000) | Out-Null } catch { }
    $arp = @(Get-NetNeighbor -AddressFamily IPv4 | Where-Object { $_.State -in 'Reachable', 'Stale', 'Permanent' } | ForEach-Object IPAddress)
    $free = $tasks.Keys | Where-Object { -not ($tasks[$_].IsCompleted -and $tasks[$_].Result.Status -eq 'Success') -and $arp -notcontains $_ } | Sort-Object { [version]$_ }
    "Free (no ping, not in ARP): $(@($free).Count) addresses. Highest ones (good for printers/NAS):"
    ($free | Select-Object -Last 15) -join ', '
}

Add-TfxPro -Id 'net-static-apply' -Cat $T -Mode change -Refs '207' -Params @('Adapter', 'IPCIDR', 'Gateway', 'DNS') -En 'Field-tech IP profile: set static IP (empty IP = DHCP)' -He 'פרופיל IP לשטח: כתובת קבועה (ריק = DHCP)' -Plan "If IPCIDR empty: Set-NetIPInterface -Dhcp Enabled; Set-DnsClientServerAddress -ResetServerAddresses`r`nElse: New-NetIPAddress <ip>/<prefix> -DefaultGateway <gw>; Set-DnsClientServerAddress <dns>" -Run {
    param($a)
    $al = $a.Adapter
    Remove-NetIPAddress -InterfaceAlias $al -AddressFamily IPv4 -Confirm:$false -ErrorAction SilentlyContinue
    Remove-NetRoute -InterfaceAlias $al -DestinationPrefix '0.0.0.0/0' -Confirm:$false -ErrorAction SilentlyContinue
    if (-not $a.IPCIDR) { Set-NetIPInterface -InterfaceAlias $al -Dhcp Enabled; Set-DnsClientServerAddress -InterfaceAlias $al -ResetServerAddresses; "$al -> DHCP"; return }
    $ip, $len = $a.IPCIDR -split '/'; if (-not $len) { $len = 24 }
    $p = @{ InterfaceAlias = $al; IPAddress = $ip; PrefixLength = [int]$len }; if ($a.Gateway) { $p.DefaultGateway = $a.Gateway }
    New-NetIPAddress @p | Out-Null
    if ($a.DNS) { Set-DnsClientServerAddress -InterfaceAlias $al -ServerAddresses ($a.DNS -split '[,; ]+') }
    "$al -> $ip/$len gw $($a.Gateway) dns $($a.DNS)"
}

Add-TfxPro -Id 'net-lldp' -Cat $T -Refs '211' -Params @('Seconds') -En 'Switch port / VLAN discovery (LLDP, CDP)' -He 'גילוי פורט במתג ו-VLAN ‏(LLDP, ‏CDP)' -Run {
    param($a)
    $sec = if ($a.Seconds -match '^\d+$') { [int]$a.Seconds } else { 65 }
    $d = Get-TfxReportDir; $etl = Join-Path $d 'lldp.etl'; $pcap = Join-Path $d 'lldp.pcapng'
    Invoke-TfxNative pktmon 'filter remove' | Out-Null
    Invoke-TfxNative pktmon 'filter add LLDP -d 0x88CC' | Out-Null
    Invoke-TfxNative pktmon 'filter add CDP -m 01-00-0C-CC-CC-CC' | Out-Null
    Invoke-TfxNative pktmon "start --capture --pkt-size 0 -f `"$etl`"" | Out-Null
    "Listening $sec s (switches announce every 30-60 s)..."
    Start-Sleep -Seconds $sec
    Invoke-TfxNative pktmon 'stop' | Out-Null; Invoke-TfxNative pktmon 'filter remove' | Out-Null
    Invoke-TfxNative pktmon "etl2pcap `"$etl`" -o `"$pcap`"" | Out-Null
    if (-not (Test-Path $pcap)) { 'No capture produced.'; return }
    $bytes = [IO.File]::ReadAllBytes($pcap); $found = $false
    for ($i = 0; $i -lt $bytes.Length - 20; $i++) {
        if ($bytes[$i] -eq 0x88 -and $bytes[$i + 1] -eq 0xCC) {
            $j = $i + 2; $info = [ordered]@{}
            while ($j -lt $bytes.Length - 2) {
                $t = $bytes[$j] -shr 1; $l = (($bytes[$j] -band 1) -shl 8) + $bytes[$j + 1]; $v = $bytes[($j + 2)..($j + 1 + $l)]
                if ($t -eq 0 -or $l -eq 0) { break }
                switch ($t) {
                    2 { $info.Port = [Text.Encoding]::ASCII.GetString($v[1..($v.Count - 1)]) }
                    4 { $info.PortDesc = [Text.Encoding]::ASCII.GetString($v) }
                    5 { $info.Switch = [Text.Encoding]::ASCII.GetString($v) }
                    6 { $info.SwitchDesc = ([Text.Encoding]::ASCII.GetString($v) -split "`n")[0] }
                    8 { if ($v[1] -eq 1) { $info.MgmtIP = "$($v[2]).$($v[3]).$($v[4]).$($v[5])" } }
                    127 { if ($v[0] -eq 0x00 -and $v[1] -eq 0x80 -and $v[2] -eq 0xC2 -and $v[3] -eq 1) { $info.VLAN = $v[4] * 256 + $v[5] } }
                }
                $j += 2 + $l
            }
            if ($info.Count) { [PSCustomObject]$info; $found = $true; break }
        }
    }
    if (-not $found) { "No LLDP frame decoded. CDP-only switches: open $pcap in Wireshark." }
}

Add-TfxPro -Id 'net-bufferbloat' -Cat $T -Refs '247,1' -En 'Bufferbloat: latency idle vs under download' -He 'Bufferbloat: זמן תגובה במנוחה מול בזמן הורדה' -Run {
    $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object RouteMetric | Select-Object -First 1).NextHop
    $pingSet = { param($h, $n) $p = [System.Net.NetworkInformation.Ping]::new(); 1..$n | ForEach-Object { try { $r = $p.Send($h, 1000); if ($r.Status -eq 'Success') { $r.RoundtripTime } } catch { }; Start-Sleep -Milliseconds 150 } }
    $idle = @(& $pingSet '1.1.1.1' 10)
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open(); $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({ try { $wc = [System.Net.WebClient]::new(); [void]$wc.DownloadData('https://speed.cloudflare.com/__down?bytes=50000000') } catch { } })
    $h = $ps.BeginInvoke(); Start-Sleep -Milliseconds 800
    $load = @(& $pingSet '1.1.1.1' 20)
    $ps.Stop(); $ps.Dispose(); $rs.Close()
    $ai = [math]::Round(($idle | Measure-Object -Average).Average, 1); $al = [math]::Round(($load | Measure-Object -Average).Average, 1)
    "Idle avg $ai ms, under load avg $al ms (max $(($load | Measure-Object -Maximum).Maximum)), increase $([math]::Round($al - $ai, 1)) ms"
    $grade = if ($al - $ai -lt 30) { 'A - fine for calls and gaming' } elseif ($al - $ai -lt 100) { 'B/C - calls may stutter during downloads' } else { 'D/F - bufferbloat: enable SQM/QoS on the router' }
    "Grade: $grade"
}

Add-TfxPro -Id 'net-rdp-check' -Cat $T -Refs '188,305,444' -Params @('Host') -En 'Remote Desktop health (service, NLA, firewall, UDP)' -He 'בריאות Remote Desktop (שירות, ‏NLA, חומת אש, UDP)' -Run {
    param($a)
    $ts = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
    Get-TfxRegReport @(
        @{ Path = $ts; Name = 'fDenyTSConnections'; Note = '0 = RDP allowed' },
        @{ Path = "$ts\WinStations\RDP-Tcp"; Name = 'UserAuthentication'; Good = 1; Note = 'NLA' },
        @{ Path = "$ts\WinStations\RDP-Tcp"; Name = 'PortNumber'; Note = 'Port' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services\Client'; Name = 'fClientDisableUDP'; Note = '1 = UDP off (fixes freezes over VPN)' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'; Name = 'fDisableClip'; Note = '1 = clipboard blocked' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'; Name = 'fDisableCpm'; Note = '1 = printer redirection blocked' }
    )
    Get-Service TermService, UmRdpService, SessionEnv -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-NetFirewallRule -Group '@FirewallAPI.dll,-28752' -ErrorAction SilentlyContinue | Select-Object DisplayName, Enabled, Profile
    if ($a.Host) { "TCP 3389 on $($a.Host): $(Test-TfxPort $a.Host 3389)" }
}

Add-TfxPro -Id 'net-rdp-udp-off' -Cat $T -Mode change -Refs '188,444' -En 'RDP client: use TCP only (fixes freezes over VPN)' -He 'לקוח RDP: רק TCP (מתקן קפיאות ב-VPN)' -Plan 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services\Client fClientDisableUDP = 1' -Run {
    New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services\Client' -Force | Out-Null
    Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services\Client' -Name fClientDisableUDP -Value 1 -Type DWord
    'RDP client will use TCP only. Reconnect sessions.'
}

Add-TfxPro -Id 'net-rdp-clip' -Cat $T -Mode change -Refs '313,444' -En 'Fix RDP clipboard (restart rdpclip)' -He 'תיקון לוח העתקה ב-RDP (‏rdpclip)' -Plan 'Stop-Process rdpclip; Start-Process rdpclip.exe' -Run { Get-Process rdpclip -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Process rdpclip.exe; 'rdpclip restarted.' }

Add-TfxPro -Id 'net-credssp' -Cat $T -Refs '380' -En 'RDP CredSSP "encryption oracle" check' -He 'בדיקת CredSSP ‏"encryption oracle" ב-RDP' -Run {
    $v = Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\CredSSP\Parameters' 'AllowEncryptionOracle'
    "AllowEncryptionOracle = $(if ($null -eq $v) { '(not set = Mitigated, the default)' } else { $v }) (0 Force Updated, 1 Mitigated, 2 Vulnerable)"
    'The right fix is to patch the old server. Temporary client workaround: net-credssp-allow (sets 2), then net-credssp-restore.'
}
Add-TfxPro -Id 'net-credssp-allow' -Cat $T -Mode change -Refs '380' -En 'Temporarily allow RDP to unpatched servers (CredSSP = 2)' -He 'היתר זמני ל-RDP לשרת לא מעודכן (CredSSP = 2)' -Plan 'CredSSP\Parameters AllowEncryptionOracle = 2 (Vulnerable). Undo with net-credssp-restore after the server is patched.' -Run {
    New-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\CredSSP\Parameters' -Force | Out-Null
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\CredSSP\Parameters' -Name AllowEncryptionOracle -Value 2 -Type DWord
    'Set to 2. Patch the server, then run net-credssp-restore.'
}
Add-TfxPro -Id 'net-credssp-restore' -Cat $T -Mode change -Refs '380' -En 'Restore safe CredSSP default' -He 'החזרת ברירת המחדל הבטוחה של CredSSP' -Plan 'Remove AllowEncryptionOracle' -Run { Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\CredSSP\Parameters' -Name AllowEncryptionOracle -ErrorAction SilentlyContinue; 'CredSSP back to default.' }

Add-TfxPro -Id 'net-icmp-on' -Cat $T -Mode change -Refs '382' -En 'Allow ping (ICMP echo) on this PC' -He 'היתר פינג (ICMP) למחשב הזה' -Plan 'Enable firewall rules FPS-ICMP4-ERQ-In and FPS-ICMP6-ERQ-In (File and Printer Sharing, local subnet)' -Run {
    Get-NetFirewallRule -Name 'FPS-ICMP4-ERQ-In*', 'FPS-ICMP6-ERQ-In*' -ErrorAction SilentlyContinue | Enable-NetFirewallRule
    'Ping replies enabled.'
}

Add-TfxPro -Id 'net-sharing-wizard' -Cat $T -Mode change -Refs '194,289' -En 'Small-office sharing: discovery + file & printer sharing' -He 'שיתוף במשרד קטן: גילוי רשת ושיתוף קבצים ומדפסות' -Plan "Set services FDResPub, fdPHost, SSDPSRV, upnphost to Automatic (delayed) and start them`r`nEnable firewall groups 'Network Discovery' and 'File and Printer Sharing' on Private" -Run {
    foreach ($s in 'FDResPub', 'fdPHost', 'SSDPSRV', 'upnphost') { Set-Service $s -StartupType Automatic -ErrorAction SilentlyContinue; Start-Service $s -ErrorAction SilentlyContinue; "$s running" }
    Invoke-TfxNative sc 'config FDResPub start= delayed-auto' | Out-Null
    Enable-NetFirewallRule -Group '@FirewallAPI.dll,-32752' -ErrorAction SilentlyContinue
    Enable-NetFirewallRule -Group '@FirewallAPI.dll,-28502' -ErrorAction SilentlyContinue
    Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752', '@FirewallAPI.dll,-28502' -ErrorAction SilentlyContinue | Where-Object { $_.Profile -match 'Private|Any' } | Measure-Object | ForEach-Object { "$($_.Count) firewall rules enabled." }
}

Add-TfxPro -Id 'net-discovery' -Cat $T -Refs '289' -En 'Why is the Network folder empty? (discovery services)' -He 'למה תיקיית רשת ריקה? (שירותי גילוי)' -Run {
    Get-Service FDResPub, fdPHost, SSDPSRV, upnphost, lmhosts, LanmanServer -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-NetConnectionProfile | Select-Object Name, NetworkCategory
    Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' -ErrorAction SilentlyContinue | Group-Object Enabled | ForEach-Object { "Network Discovery rules enabled=$($_.Name): $($_.Count)" }
}

Add-TfxPro -Id 'net-mapped-drives' -Cat $T -Refs '178,439' -En 'Mapped drives and reconnect status (red X)' -He 'כוננים ממופים ומצב חיבור (‏X אדום)' -Run {
    Get-SmbMapping -ErrorAction SilentlyContinue | Select-Object LocalPath, RemotePath, Status
    Get-ChildItem 'HKCU:\Network' -ErrorAction SilentlyContinue | ForEach-Object { $v = Get-ItemProperty $_.PSPath; [PSCustomObject]@{ Drive = $_.PSChildName; Path = $v.RemotePath; ProviderFlags = $v.ProviderFlags; Persistent = $true } }
    "RestoreConnection = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\NetworkProvider' 'RestoreConnection')"
    "Wait for network at logon policy (SyncForegroundPolicy) = $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Winlogon' 'SyncForegroundPolicy')"
}

Add-TfxPro -Id 'net-mapped-reconnect' -Cat $T -Mode change -Refs '178' -En 'Reconnect mapped drives after Wi-Fi/VPN at logon' -He 'חיבור מחדש של כוננים ממופים אחרי Wi-Fi/VPN' -Plan "Register scheduled task 'TechFlex Reconnect Drives' at logon (+30 s delay) that runs net use for each persistent mapping`r`nSet ProviderFlags=1 on HKCU\Network\* entries" -Run {
    Get-ChildItem 'HKCU:\Network' -ErrorAction SilentlyContinue | ForEach-Object { Set-ItemProperty $_.PSPath -Name ProviderFlags -Value 1 -Type DWord }
    $cmd = 'Get-ChildItem HKCU:\Network | ForEach-Object { $p=(Get-ItemProperty $_.PSPath).RemotePath; if (-not (Test-Path ($_.PSChildName + '':\''))) { net use ($_.PSChildName + '':'') $p /persistent:yes | Out-Null } }'
    $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -Command `"$cmd`""
    $trg = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"; $trg.Delay = 'PT30S'
    Register-ScheduledTask -TaskName 'TechFlex Reconnect Drives' -Action $act -Trigger $trg -Force | Out-Null
    'Task registered: drives reconnect 30 s after logon.'
}

Add-TfxPro -Id 'net-webdav' -Cat $T -Refs '365' -En 'WebDAV / SharePoint drive limits' -He 'מגבלות כונן WebDAV ו-SharePoint' -Run {
    Get-Service WebClient -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-TfxRegReport @(
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\WebClient\Parameters'; Name = 'FileSizeLimitInBytes'; Good = 4294967295; Note = 'Default 50 MB' },
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\WebClient\Parameters'; Name = 'AuthForwardServerList'; Note = 'Sites allowed to get Windows creds' },
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\WebClient\Parameters'; Name = 'BasicAuthLevel'; Note = '2 = basic over HTTP/HTTPS' }
    )
}
Add-TfxPro -Id 'net-webdav-fix' -Cat $T -Mode change -Refs '365' -En 'Raise WebDAV file limit to 4 GB and start WebClient' -He 'הגדלת מגבלת WebDAV ל-4GB והפעלת WebClient' -Plan "WebClient\Parameters FileSizeLimitInBytes = 0xFFFFFFFF`r`nWebClient start type Automatic, restart" -Run {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\WebClient\Parameters' -Name FileSizeLimitInBytes -Value 4294967295 -Type DWord
    Set-Service WebClient -StartupType Automatic; Restart-Service WebClient -Force; 'Done.'
}

Add-TfxPro -Id 'net-mail-dns' -Cat $T -Refs '281,203' -Params @('Domain') -En 'Mail domain doctor (MX, SPF, DMARC, Autodiscover, ports)' -He 'אבחון דומיין דואר (‏MX, ‏SPF, ‏DMARC, ‏Autodiscover, פורטים)' -Run {
    param($a)
    $d = $a.Domain
    $mx = try { Resolve-DnsName $d -Type MX -ErrorAction Stop | Where-Object NameExchange | Sort-Object Preference } catch { @() }
    'MX:'; $mx | Select-Object NameExchange, Preference
    'SPF:'; try { (Resolve-DnsName $d -Type TXT -ErrorAction Stop | Where-Object { "$($_.Strings)" -match 'v=spf1' }).Strings } catch { 'none' }
    'DMARC:'; try { (Resolve-DnsName "_dmarc.$d" -Type TXT -ErrorAction Stop).Strings } catch { 'none' }
    'Autodiscover:'; try { (Resolve-DnsName "autodiscover.$d" -ErrorAction Stop | Select-Object -First 1 | ForEach-Object { if ($_.NameHost) { $_.NameHost } else { $_.IPAddress } }) } catch { 'no record' }
    try { (Resolve-DnsName "_autodiscover._tcp.$d" -Type SRV -ErrorAction Stop).NameTarget } catch { }
    $h = if ($mx) { $mx[0].NameExchange } else { $d }
    foreach ($p in 25, 465, 587, 993, 443) { "TCP $p to ${h}: $(Test-TfxPort $h $p 2500)" }
    if ($mx -and $mx[0].NameExchange -match 'protection\.outlook') { 'Microsoft 365 tenant: use smtp.office365.com:587 / outlook.office365.com:993.' }
}

Add-TfxPro -Id 'net-vpn-native' -Cat $T -Refs '408' -En 'Windows built-in VPN errors (809, 789, 619)' -He 'שגיאות VPN מובנה של Windows ‏(809, ‏789, ‏619)' -Run {
    Get-Service RasMan, IKEEXT, PolicyAgent, RemoteAccess -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-TfxRegReport @(@{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\PolicyAgent'; Name = 'AssumeUDPEncapsulationContextOnSendRule'; Good = 2; Note = '2 fixes error 809 behind NAT' })
    Get-VpnConnection -ErrorAction SilentlyContinue | Select-Object Name, ServerAddress, TunnelType, ConnectionStatus
    Get-TfxEvents -Log Application -Provider RasClient -Days 14 -Max 10
}
Add-TfxPro -Id 'net-vpn-natt' -Cat $T -Mode change -Refs '408' -En 'Fix VPN error 809 (L2TP behind NAT)' -He 'תיקון שגיאת VPN ‏809 ‏(L2TP מאחורי NAT)' -Plan "PolicyAgent AssumeUDPEncapsulationContextOnSendRule = 2`r`nRestart IKEEXT, PolicyAgent, RasMan (reboot recommended)" -Run {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\PolicyAgent' -Name AssumeUDPEncapsulationContextOnSendRule -Value 2 -Type DWord
    foreach ($s in 'IKEEXT', 'PolicyAgent', 'RasMan') { Restart-Service $s -Force -ErrorAction SilentlyContinue }
    'Set. Reboot if the VPN still fails.'
}

Add-TfxPro -Id 'net-vswitch' -Cat $T -Refs '352' -En 'Hyper-V / VM virtual switches and bridges' -He 'מתגים וירטואליים של Hyper-V ומכונות וירטואליות' -Run {
    if (Get-Command Get-VMSwitch -ErrorAction SilentlyContinue) { Get-VMSwitch | Select-Object Name, SwitchType, NetAdapterInterfaceDescription, AllowManagementOS }
    Get-NetAdapter -IncludeHidden | Where-Object { $_.InterfaceDescription -match 'Hyper-V|VMware|VirtualBox|vEthernet' } | Select-Object Name, InterfaceDescription, Status
    Get-NetAdapterBinding -ComponentID vms_pp, VMnetBridge, VBoxNetLwf -ErrorAction SilentlyContinue | Where-Object Enabled | Select-Object Name, DisplayName
}

Add-TfxPro -Id 'net-winrm' -Cat $T -Refs '224,216' -En 'WinRM / PowerShell remoting status' -He 'מצב WinRM ו-PowerShell Remoting' -Run {
    Get-Service WinRM | Select-Object Name, Status, StartType
    Invoke-TfxNative winrm 'enumerate winrm/config/listener'
    "TrustedHosts: $(try { (Get-Item WSMan:\localhost\Client\TrustedHosts -ErrorAction Stop).Value } catch { 'n/a' })"
}
Add-TfxPro -Id 'net-winrm-on' -Cat $T -Mode change -Refs '224' -En 'Enable PowerShell remoting (local subnet only)' -He 'הפעלת PowerShell Remoting (רשת מקומית בלבד)' -Plan "Enable-PSRemoting -SkipNetworkProfileCheck -Force`r`nRestrict WINRM-HTTP-In-TCP rules to RemoteAddress LocalSubnet" -Run {
    Enable-PSRemoting -SkipNetworkProfileCheck -Force | Out-Null
    Get-NetFirewallRule -Name 'WINRM-HTTP-In-TCP*' -ErrorAction SilentlyContinue | Set-NetFirewallRule -RemoteAddress LocalSubnet
    'Remoting enabled for the local subnet.'
}

Add-TfxPro -Id 'net-remote-pull' -Cat $T -Refs '216' -Params @('Computer') -En 'Pull diagnostics from another PC (CIM/WinRM)' -He 'משיכת אבחון ממחשב אחר (CIM/WinRM)' -Run {
    param($a)
    $s = New-CimSession -ComputerName $a.Computer -ErrorAction Stop
    try {
        Get-CimInstance -CimSession $s Win32_OperatingSystem | Select-Object CSName, Caption, Version, LastBootUpTime, @{ n = 'FreeGB'; e = { [math]::Round($_.FreePhysicalMemory / 1MB, 1) } }
        Get-CimInstance -CimSession $s Win32_LogicalDisk -Filter 'DriveType=3' | Select-Object DeviceID, @{ n = 'FreeGB'; e = { [math]::Round($_.FreeSpace / 1GB, 1) } }, @{ n = 'SizeGB'; e = { [math]::Round($_.Size / 1GB, 1) } }
        Get-CimInstance -CimSession $s -Namespace root\Microsoft\Windows\Storage MSFT_PhysicalDisk | Select-Object FriendlyName, HealthStatus, MediaType
        Get-CimInstance -CimSession $s Win32_NTLogEvent -Filter "Logfile='System' AND EventType=1" | Sort-Object TimeGenerated -Descending | Select-Object -First 15 TimeGenerated, SourceName, EventCode
    }
    finally { Remove-CimSession $s }
}

Add-TfxPro -Id 'net-openssh' -Cat $T -Refs '225' -En 'OpenSSH server status' -He 'מצב שרת OpenSSH' -Run {
    Get-WindowsCapability -Online -Name OpenSSH* -ErrorAction SilentlyContinue | Select-Object Name, State
    Get-Service sshd, ssh-agent -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
}
Add-TfxPro -Id 'net-openssh-on' -Cat $T -Mode change -Refs '225' -En 'Install and start OpenSSH server (port 22, LAN only)' -He 'התקנה והפעלה של שרת OpenSSH (פורט 22, רשת מקומית)' -Plan "Add-WindowsCapability OpenSSH.Server~~~~0.0.1.0`r`nsshd Automatic + start`r`nFirewall rule TCP 22 RemoteAddress LocalSubnet" -Run {
    Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Out-Null
    Set-Service sshd -StartupType Automatic; Start-Service sshd
    if (-not (Get-NetFirewallRule -Name 'TechFlex-SSH' -ErrorAction SilentlyContinue)) { New-NetFirewallRule -Name 'TechFlex-SSH' -DisplayName 'OpenSSH (TechFlex, LAN)' -Protocol TCP -LocalPort 22 -RemoteAddress LocalSubnet -Action Allow | Out-Null }
    'sshd running. For key-only login set PasswordAuthentication no in C:\ProgramData\ssh\sshd_config.'
}

Add-TfxPro -Id 'net-dc-health' -Cat $T -Refs '372,206,25' -En 'Domain controller reachability (DNS SRV, Kerberos, LDAP, SYSVOL, time)' -He 'זמינות בקר תחום (‏SRV, ‏Kerberos, ‏LDAP, ‏SYSVOL, שעה)' -Run {
    $dom = (Get-CimInstance Win32_ComputerSystem).Domain
    if (-not (Get-CimInstance Win32_ComputerSystem).PartOfDomain) { "Not joined to a domain (workgroup $dom)."; return }
    "Domain: $dom"
    $srv = try { Resolve-DnsName "_ldap._tcp.dc._msdcs.$dom" -Type SRV -ErrorAction Stop | Where-Object NameTarget } catch { @() }
    "DC SRV records: $(($srv.NameTarget) -join ', ')"
    Invoke-TfxNative nltest "/dsgetdc:$dom"
    foreach ($dc in @($srv.NameTarget | Select-Object -First 2)) {
        foreach ($p in 53, 88, 389, 445, 636, 3268) { [PSCustomObject]@{ DC = $dc; Port = $p; Open = Test-TfxPort $dc $p } }
        "SYSVOL on ${dc}: $(Test-Path "\\$dc\SYSVOL")  NETLOGON: $(Test-Path "\\$dc\NETLOGON")"
        Invoke-TfxNative w32tm "/stripchart /computer:$dc /samples:2 /dataonly" 20
    }
    'Secure channel:'; try { Test-ComputerSecureChannel -ErrorAction Stop } catch { $_.Exception.Message }
}

Add-TfxPro -Id 'net-time' -Cat $T -Refs '91,298,330,418,351' -En 'Time sync, clock skew and time zone' -He 'סנכרון שעון, סטייה ואזור זמן' -Run {
    Invoke-TfxNative w32tm '/query /status'
    Invoke-TfxNative w32tm '/query /source'
    'Offset vs time.windows.com:'; Invoke-TfxNative w32tm '/stripchart /computer:time.windows.com /samples:3 /dataonly' 30
    "Time zone: $((Get-TimeZone).Id)  auto time zone service: $((Get-Service tzautoupdate -ErrorAction SilentlyContinue).StartType)"
    'Big clock jumps (dying CMOS battery shows jumps after cold boots):'
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-General'; Id = 1; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 30 -ErrorAction SilentlyContinue |
        ForEach-Object { $x = [xml]$_.ToXml(); $new = [datetime]($x.Event.EventData.Data | Where-Object Name -eq 'NewTime').'#text'; $old = [datetime]($x.Event.EventData.Data | Where-Object Name -eq 'OldTime').'#text'; $d = ($new - $old).TotalMinutes; if ([math]::Abs($d) -gt 2) { [PSCustomObject]@{ When = $_.TimeCreated; JumpMinutes = [math]::Round($d, 1) } } } | Select-Object -First 10
}
Add-TfxPro -Id 'net-time-resync' -Cat $T -Mode change -Refs '91,418,330' -En 'Repair Windows Time and resync now' -He 'תיקון שירות הזמן וסנכרון מיידי' -Plan "w32tm service on Automatic, start`r`nIf not domain-joined: w32tm /config /manualpeerlist:'time.windows.com,0x9 pool.ntp.org,0x9' /syncfromflags:manual /update`r`nw32tm /resync /force" -Run {
    Set-Service W32Time -StartupType Automatic; Start-Service W32Time -ErrorAction SilentlyContinue
    if (-not (Get-CimInstance Win32_ComputerSystem).PartOfDomain) { Invoke-TfxNative w32tm '/config /manualpeerlist:"time.windows.com,0x9 pool.ntp.org,0x9" /syncfromflags:manual /reliable:no /update' }
    Invoke-TfxNative w32tm '/resync /force'
}
Add-TfxPro -Id 'net-tz-auto' -Cat $T -Mode change -Refs '351' -En 'Turn on automatic time zone' -He 'הפעלת אזור זמן אוטומטי' -Plan "tzautoupdate start type Manual (3)`r`nLocation consent Allow for the system" -Run {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\tzautoupdate' -Name Start -Value 3
    New-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' -Force | Out-Null
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' -Name Value -Value 'Allow'
    'Automatic time zone enabled (needs location services on).'
}

Add-TfxPro -Id 'net-ms-endpoints' -Cat $T -Refs '316,457' -En 'Microsoft endpoints test (winget, Store, Windows Update, M365)' -He 'בדיקת שרתי Microsoft ‏(winget, חנות, עדכונים, M365)' -Run {
    foreach ($u in 'https://cdn.winget.microsoft.com/cache/source.msix', 'https://storeedgefd.dsx.mp.microsoft.com', 'https://dl.delivery.mp.microsoft.com', 'https://fe2.update.microsoft.com', 'https://login.microsoftonline.com', 'https://outlook.office365.com', 'https://go.microsoft.com', 'https://github.com') {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $r = try { $q = [System.Net.HttpWebRequest]::Create($u); $q.Method = 'HEAD'; $q.Timeout = 7000; $q.AllowAutoRedirect = $false; $resp = $q.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); "HTTP $c" } catch [System.Net.WebException] { if ($_.Exception.Response) { "HTTP $([int]$_.Exception.Response.StatusCode)" } else { "FAIL: $($_.Exception.Status)" } }
        [PSCustomObject]@{ Url = $u; Result = $r; Ms = $sw.ElapsedMilliseconds }
    }
}

Add-TfxPro -Id 'net-macs-copy' -Cat $T -Refs '304' -En 'Hostname, MACs and serial for DHCP / firewall whitelists' -He 'שם מחשב, ‏MAC ומספר סידורי לרשימות היתר' -Run {
    $sn = (Get-CimInstance Win32_BIOS).SerialNumber
    $rows = Get-NetAdapter -Physical | ForEach-Object { [PSCustomObject]@{ Hostname = $env:COMPUTERNAME; Adapter = $_.Name; Type = if ($_.NdisPhysicalMedium -eq 9) { 'Wi-Fi' } else { 'Ethernet' }; MAC = $_.MacAddress; MACcolon = ($_.MacAddress -replace '-', ':').ToLower(); Serial = $sn } }
    $rows
    'CSV:'; ($rows | ConvertTo-Csv -NoTypeInformation) -join "`r`n"
}

Add-TfxPro -Id 'net-port-owner' -Cat $T -Refs '259,331,58' -En 'Who is listening on which port (80/443/8080 conflicts)' -He 'מי מאזין על איזה פורט (התנגשויות 80/443/8080)' -Run {
    Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Sort-Object LocalPort -Unique | ForEach-Object { $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue; [PSCustomObject]@{ Port = $_.LocalPort; Address = $_.LocalAddress; PID = $_.OwningProcess; Process = $p.ProcessName; Signed = if ($p.Path) { Get-TfxSigned $p.Path } else { '' } } }
    'HTTP.sys URL reservations in use:'; (Invoke-TfxNative netsh 'http show servicestate view=requestq') -split "`r?`n" | Where-Object { $_ -match 'Registered URLs|HTTP://|HTTPS://' } | Select-Object -First 30
    if (Get-Module -ListAvailable WebAdministration) { Import-Module WebAdministration; 'IIS app pools:'; Get-ChildItem IIS:\AppPools | Select-Object Name, State }
}

Add-TfxPro -Id 'net-upnp' -Cat $T -Refs '101' -En 'Router UPnP port forwards (exposed RDP/SMB/cameras)' -He 'הפניות פורטים UPnP בנתב (‏RDP, ‏SMB, מצלמות חשופים)' -Run {
    $n = New-Object -ComObject HNetCfg.NATUPnP
    $c = $n.StaticPortMappingCollection
    if (-not $c) { 'Router does not expose UPnP port mappings to this PC (good, or UPnP is off).'; return }
    foreach ($m in $c) { [PSCustomObject]@{ External = $m.ExternalPort; Protocol = $m.Protocol; Internal = "$($m.InternalClient):$($m.InternalPort)"; Description = $m.Description; Risk = if ($m.ExternalPort -in 3389, 445, 139, 22, 23, 554, 8000, 37777, 5900) { 'DANGER' } else { '' } } }
}
Add-TfxPro -Id 'net-upnp-remove' -Cat $T -Mode change -Refs '101' -Params @('ExternalPort', 'Protocol') -En 'Remove a UPnP port forward from the router' -He 'הסרת הפניית פורט UPnP מהנתב' -Plan 'HNetCfg.NATUPnP StaticPortMappingCollection.Remove(<port>, <TCP|UDP>)' -Run {
    param($a); $n = New-Object -ComObject HNetCfg.NATUPnP; $n.StaticPortMappingCollection.Remove([int]$a.ExternalPort, $(if ($a.Protocol) { $a.Protocol.ToUpper() } else { 'TCP' })); "Removed $($a.ExternalPort)."
}

Add-TfxPro -Id 'net-rds-sessions' -Cat $T -Refs '244,317' -En 'User sessions on this PC / server (quser)' -He 'משתמשים מחוברים למחשב או לשרת (quser)' -Run {
    Invoke-TfxNative quser
    Invoke-TfxNative qwinsta
    $ts = Get-CimInstance -Namespace root\cimv2\TerminalServices Win32_TerminalServiceSetting -ErrorAction SilentlyContinue
    if ($ts) { "RDS licensing mode: $($ts.LicensingType)  grace days left: $(try { (Invoke-CimMethod -InputObject $ts -MethodName GetGracePeriodDays).DaysLeft } catch { 'n/a' })" }
    "fSingleSessionPerUser = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' 'fSingleSessionPerUser')"
}
Add-TfxPro -Id 'net-rdp-shadow' -Cat $T -Mode launch -Refs '244' -Params @('SessionId') -En 'Shadow a user session (mstsc /shadow /control)' -He 'צפייה ושליטה בחיבור של משתמש (mstsc /shadow)' -Run { param($a); Start-Process mstsc.exe "/shadow:$($a.SessionId) /control"; 'Shadow window opened.' }
Add-TfxPro -Id 'net-rdp-connect' -Cat $T -Mode launch -Refs '305' -Params @('Host') -En 'Remote Desktop to a LAN host' -He 'חיבור Remote Desktop למחשב ברשת' -Run { param($a); "Port 3389 open: $(Test-TfxPort $a.Host 3389)"; Start-Process mstsc.exe "/v:$($a.Host)" }

Add-TfxPro -Id 'net-firewall-drops' -Cat $T -Mode change -Refs '245' -Params @('Seconds') -En 'Live firewall drop watcher (event 5157)' -He 'מעקב חי אחרי חסימות חומת אש (אירוע 5157)' -Plan "auditpol /set /subcategory:'Filtering Platform Connection' /failure:enable`r`nwait, collect Security 5157 events, then set it back to the previous value" -Run {
    param($a)
    $sec = if ($a.Seconds -match '^\d+$') { [int]$a.Seconds } else { 30 }
    $guid = '{0CCE9226-69AE-11D9-BED3-505054503030}'
    $before = Invoke-TfxNative auditpol "/get /subcategory:$guid"
    Invoke-TfxNative auditpol "/set /subcategory:$guid /failure:enable" | Out-Null
    $start = Get-Date; "Reproduce the blocked app now ($sec s)..."; Start-Sleep -Seconds $sec
    if ($before -notmatch 'Failure') { Invoke-TfxNative auditpol "/set /subcategory:$guid /failure:disable" | Out-Null }
    Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 5157; StartTime = $start } -MaxEvents 300 -ErrorAction SilentlyContinue | ForEach-Object {
        $x = [xml]$_.ToXml(); $d = @{}; $x.Event.EventData.Data | ForEach-Object { $d[$_.Name] = $_.'#text' }
        [PSCustomObject]@{ App = Split-Path $d.Application -Leaf; Direction = if ($d.Direction -eq '%%14592') { 'In' } else { 'Out' }; Dest = "$($d.DestAddress):$($d.DestPort)"; Proto = $d.Protocol; FilterId = $d.FilterRTID }
    } | Group-Object App, Direction, Dest | Sort-Object Count -Descending | Select-Object -First 30 Count, Name
}

Add-TfxPro -Id 'net-doh-bypass' -Cat $T -Refs '356,454' -En 'Browser secure-DNS (DoH) bypass check' -He 'בדיקת עקיפת DNS בדפדפן (DoH)' -Run {
    foreach ($b in @(@{ N = 'Chrome'; K = 'HKLM:\SOFTWARE\Policies\Google\Chrome' }, @{ N = 'Edge'; K = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' })) {
        "$($b.N) policy DnsOverHttpsMode = $(Get-TfxRegValue $b.K 'DnsOverHttpsMode') (off = uses the office DNS/filter; unset = browser may bypass it)"
    }
    "Windows DoH: $(try { (Get-DnsClientDohServerAddress -ErrorAction Stop | Measure-Object).Count } catch { 0 }) server(s) known"
}
Add-TfxPro -Id 'net-doh-off' -Cat $T -Mode change -Refs '356' -En 'Force browsers to use the office DNS (DoH off)' -He 'חיוב הדפדפנים להשתמש ב-DNS המשרדי (כיבוי DoH)' -Plan 'Policies Chrome and Edge: DnsOverHttpsMode = "off"' -Run {
    foreach ($k in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge') { New-Item $k -Force | Out-Null; Set-ItemProperty $k -Name DnsOverHttpsMode -Value 'off' }
    'Done. Restart the browsers (chrome://policy shows it).'
}

Add-TfxPro -Id 'net-dhcp-trace' -Cat $T -Mode change -Refs '334' -En 'DHCP / 802.1X handshake trace during renew' -He 'מעקב DHCP ו-802.1X בזמן חידוש כתובת' -Plan "pktmon capture on ports 67/68/53 and EAPOL`r`nipconfig /release + /renew (network drops for a few seconds)`r`nsave pcapng to TechFlex-Reports" -Run {
    $d = Get-TfxReportDir; $etl = Join-Path $d 'dhcp.etl'
    Invoke-TfxNative pktmon 'filter remove' | Out-Null
    foreach ($f in 'filter add -p 67', 'filter add -p 68', 'filter add -p 53', 'filter add -d 0x888E') { Invoke-TfxNative pktmon $f | Out-Null }
    Invoke-TfxNative pktmon "start --capture --pkt-size 0 -f `"$etl`"" | Out-Null
    Invoke-TfxNative ipconfig '/release' 30 | Out-Null; Invoke-TfxNative ipconfig '/renew' 60
    Start-Sleep 3; Invoke-TfxNative pktmon 'stop' | Out-Null; Invoke-TfxNative pktmon 'filter remove' | Out-Null
    $txt = [IO.Path]::ChangeExtension($etl, '.txt'); Invoke-TfxNative pktmon "etl2txt `"$etl`" -o `"$txt`"" | Out-Null
    Invoke-TfxNative pktmon "etl2pcap `"$etl`" -o `"$([IO.Path]::ChangeExtension($etl, '.pcapng'))`"" | Out-Null
    (Get-Content $txt -ErrorAction SilentlyContinue | Where-Object { $_ -match 'DHCP|BOOTP|EAP' } | Select-Object -First 40)
    "Full capture: $([IO.Path]::ChangeExtension($etl, '.pcapng'))"
}

Add-TfxPro -Id 'net-privacy-dns' -Cat 'network' -Refs '75' -En 'Privacy DNS (DoH) and telemetry status' -He 'מצב DNS פרטי (DoH) וטלמטריה' -Run {
    Get-DnsClientDohServerAddress -ErrorAction SilentlyContinue | Select-Object ServerAddress, DohTemplate, AutoUpgrade
    Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object ServerAddresses | Select-Object InterfaceAlias, @{ n = 'DNS'; e = { $_.ServerAddresses -join ', ' } }
    "AllowTelemetry policy: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry')"
    Get-Service DiagTrack, dmwappushservice -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    "TechFlex privacy backup: $(Test-Path (Join-Path (Get-TfxStateDir) 'privacy-backup.json'))"
}
Add-TfxPro -Id 'net-privacy-on' -Cat 'network' -Mode change -Refs '75' -Params @('Provider') -En 'Turn on privacy DNS over HTTPS + reduce telemetry (with rollback)' -He 'הפעלת DNS מוצפן (DoH) והפחתת טלמטריה (עם שחזור)' -Plan "Provider: quad9 (default) | cloudflare | cloudflare-family | adguard`r`nSave current DNS servers, AllowTelemetry and DiagTrack start type to privacy-backup.json`r`nAdd-DnsClientDohServerAddress with AutoUpgrade; set the active adapters' DNS to the provider`r`nAllowTelemetry=1 (Required, the lowest for Pro/Home); DiagTrack + dmwappushservice Manual and stopped`r`nUndo: net-privacy-off" -Run {
    param($a)
    $p = @{ quad9 = @('9.9.9.9', '149.112.112.112', 'https://dns.quad9.net/dns-query'); cloudflare = @('1.1.1.1', '1.0.0.1', 'https://cloudflare-dns.com/dns-query'); 'cloudflare-family' = @('1.1.1.3', '1.0.0.3', 'https://family.cloudflare-dns.com/dns-query'); adguard = @('94.140.14.14', '94.140.15.15', 'https://dns.adguard-dns.com/dns-query') }
    $sel = if ($a.Provider -and $p.ContainsKey("$($a.Provider)")) { $p["$($a.Provider)"] } else { $p.quad9 }
    $ad = Get-NetAdapter | Where-Object Status -eq 'Up'
    $bak = @{ Dns = @($ad | ForEach-Object { @{ Index = $_.ifIndex; Servers = @((Get-DnsClientServerAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4).ServerAddresses) } }); Telemetry = Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry'; DiagTrack = (Get-Service DiagTrack -ErrorAction SilentlyContinue).StartType.ToString() }
    $bak | ConvertTo-Json -Depth 4 | Set-Content (Join-Path (Get-TfxStateDir) 'privacy-backup.json') -Encoding UTF8
    foreach ($ip in $sel[0..1]) { try { Add-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $sel[2] -AllowFallbackToUdp $false -AutoUpgrade $true -ErrorAction Stop } catch { Set-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $sel[2] -AllowFallbackToUdp $false -AutoUpgrade $true -ErrorAction SilentlyContinue } }
    $ad | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ServerAddresses $sel[0..1] }
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; New-Item $k -Force | Out-Null; Set-ItemProperty $k AllowTelemetry 1 -Type DWord
    foreach ($s in 'DiagTrack', 'dmwappushservice') { Stop-Service $s -Force -ErrorAction SilentlyContinue; Set-Service $s -StartupType Manual -ErrorAction SilentlyContinue }
    Clear-DnsClientCache; "DoH on ($($sel[2])). Undo with net-privacy-off."
}
Add-TfxPro -Id 'net-privacy-off' -Cat 'network' -Mode change -Refs '75' -En 'Undo privacy DNS / telemetry changes (restore backup)' -He 'ביטול DNS פרטי וטלמטריה (שחזור)' -Plan 'Restore DNS servers per adapter (or DHCP), AllowTelemetry and DiagTrack start type from privacy-backup.json' -Run {
    $f = Join-Path (Get-TfxStateDir) 'privacy-backup.json'; if (-not (Test-Path $f)) { 'No backup - nothing to undo.'; return }
    $b = Get-Content $f -Raw | ConvertFrom-Json
    foreach ($d in $b.Dns) { if (@($d.Servers).Count) { Set-DnsClientServerAddress -InterfaceIndex $d.Index -ServerAddresses $d.Servers -ErrorAction SilentlyContinue } else { Set-DnsClientServerAddress -InterfaceIndex $d.Index -ResetServerAddresses -ErrorAction SilentlyContinue } }
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; if ($null -eq $b.Telemetry) { Remove-ItemProperty $k AllowTelemetry -ErrorAction SilentlyContinue } else { Set-ItemProperty $k AllowTelemetry ([int]$b.Telemetry) -Type DWord }
    if ($b.DiagTrack) { Set-Service DiagTrack -StartupType $b.DiagTrack -ErrorAction SilentlyContinue; if ($b.DiagTrack -eq 'Automatic') { Start-Service DiagTrack -ErrorAction SilentlyContinue } }
    Remove-Item $f; Clear-DnsClientCache; 'Restored.'
}

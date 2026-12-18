# netscan.ps1 - built-in LAN IP scanner (ping sweep + ARP + names + common ports).
# Pure .NET async sockets, so a /24 finishes in a few seconds with no extra tools.

# Plain hashtable: an [ordered] one treats an int key as a position, not a key.
$script:ScanPorts = @{
    22   = 'SSH'
    80   = 'HTTP'
    443  = 'HTTPS'
    445  = 'SMB'
    3389 = 'RDP'
    5900 = 'VNC'
    7070 = 'AnyDesk'
    9100 = 'Print'
}

function ConvertTo-IpUInt32 {
    param([Parameter(Mandatory)][string]$Ip)
    $b = ([System.Net.IPAddress]::Parse($Ip)).GetAddressBytes()
    return ([uint32]$b[0] -shl 24) -bor ([uint32]$b[1] -shl 16) -bor ([uint32]$b[2] -shl 8) -bor [uint32]$b[3]
}

function ConvertFrom-IpUInt32 {
    param([Parameter(Mandatory)][uint32]$Value)
    return '{0}.{1}.{2}.{3}' -f (($Value -shr 24) -band 255), (($Value -shr 16) -band 255), (($Value -shr 8) -band 255), ($Value -band 255)
}

function Get-IpMask {
    param([int]$Prefix)
    return [uint32]([uint64]4294967296 - [uint64][Math]::Pow(2, 32 - $Prefix))
}

function Get-LocalScanRanges {
    # One entry per connected IPv4 network that has a gateway. Bigger networks are narrowed to the
    # /24 around this PC so a scan stays quick.
    $out = @()
    $cfgs = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' })
    foreach ($c in $cfgs) {
        foreach ($a in @($c.IPv4Address)) {
            if (-not $a.IPAddress -or $a.IPAddress -like '169.254.*') { continue }
            $prefix = [Math]::Max([int]$a.PrefixLength, 24)
            $net = (ConvertTo-IpUInt32 $a.IPAddress) -band (Get-IpMask $prefix)
            $range = '{0}/{1}' -f (ConvertFrom-IpUInt32 $net), $prefix
            if (@($out | Where-Object Range -eq $range).Count) { continue }
            $out += [pscustomobject]@{
                Adapter = ($c.InterfaceAlias -replace '[\u200E\u200F\u202A-\u202E]', '')
                SelfIp  = $a.IPAddress
                Gateway = @($c.IPv4DefaultGateway)[0].NextHop
                Range   = $range
            }
        }
    }
    return $out
}

function ConvertTo-IpList {
    # Accepts 192.168.1.0/24, 192.168.1.1-254, 192.168.1.10-192.168.1.60 or a single address.
    param([Parameter(Mandatory)][string]$Text, [int]$Max = 1024)
    $t = $Text.Trim()
    $lo = $null; $hi = $null
    if ($t -match '^(\d{1,3}(?:\.\d{1,3}){3})/(\d{1,2})$') {
        $prefix = [int]$Matches[2]
        if ($prefix -lt 16 -or $prefix -gt 32) { throw "Use a network between /16 and /32." }
        $net = (ConvertTo-IpUInt32 $Matches[1]) -band (Get-IpMask $prefix)
        $bcast = [uint32]([uint64]$net + [uint64][Math]::Pow(2, 32 - $prefix) - 1)
        if ($prefix -ge 31) { $lo = $net; $hi = $bcast } else { $lo = $net + 1; $hi = $bcast - 1 }
    }
    elseif ($t -match '^(\d{1,3}(?:\.\d{1,3}){3})\s*-\s*(\d{1,3}(?:\.\d{1,3}){3})$') {
        $lo = ConvertTo-IpUInt32 $Matches[1]; $hi = ConvertTo-IpUInt32 $Matches[2]
    }
    elseif ($t -match '^((\d{1,3}\.){3})(\d{1,3})\s*-\s*(\d{1,3})$') {
        $lo = ConvertTo-IpUInt32 ($Matches[1] + $Matches[3]); $hi = ConvertTo-IpUInt32 ($Matches[1] + $Matches[4])
    }
    elseif ($t -match '^\d{1,3}(\.\d{1,3}){3}$') {
        $lo = ConvertTo-IpUInt32 $t; $hi = $lo
    }
    else { throw "Unrecognised range: $Text" }
    if ($hi -lt $lo) { $tmp = $lo; $lo = $hi; $hi = $tmp }
    if (($hi - $lo + 1) -gt $Max) { throw "That range has $($hi - $lo + 1) addresses; the limit is $Max." }
    $list = [System.Collections.Generic.List[string]]::new()
    for ($v = [uint64]$lo; $v -le $hi; $v++) { $list.Add((ConvertFrom-IpUInt32 ([uint32]$v))) }
    return , $list.ToArray()
}

function Get-ScanDeviceKind {
    param([string]$Ip, [string]$Mac, [int[]]$OpenPorts, [string]$SelfIp, [string]$Gateway)
    if ($Ip -eq $SelfIp) { return 'self' }
    if ($Ip -eq $Gateway) { return 'router' }
    if ($OpenPorts -contains 9100) { return 'printer' }
    if ($OpenPorts -contains 22) { return 'linux' }
    if ($OpenPorts -contains 3389 -or $OpenPorts -contains 445) { return 'pc' }
    if ($OpenPorts -contains 7070) { return 'anydesk' }
    if ($OpenPorts -contains 80 -or $OpenPorts -contains 443) { return 'web' }
    # Locally administered MAC (2nd hex digit 2/6/A/E): phones and laptops with private Wi-Fi addresses.
    if ($Mac -match '^.[26AEae]') { return 'privatemac' }
    return 'device'
}

function Invoke-NetworkScan {
    param(
        [Parameter(Mandatory)][string]$Range,
        [switch]$CheckPorts,
        [string]$SelfIp = '',
        [string]$Gateway = '',
        [scriptblock]$LogCallback
    )
    $log = { param($m, $l = 'INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $stages = if ($CheckPorts) { 3 } else { 2 }
    $ips = ConvertTo-IpList -Text $Range
    $sw = [Diagnostics.Stopwatch]::StartNew()

    # 1. Ping sweep, 128 hosts at a time.
    Write-TaskStage -Step 1 -Total $stages -En "Pinging $($ips.Count) addresses" -He "שולח פינג ל-$($ips.Count) כתובות"
    & $log "Scanning $Range ($($ips.Count) addresses)..."
    $alive = @{}
    for ($i = 0; $i -lt $ips.Count; $i += 128) {
        $batch = $ips[$i..([Math]::Min($i + 127, $ips.Count - 1))]
        $jobs = foreach ($ip in $batch) {
            $p = [System.Net.NetworkInformation.Ping]::new()
            [pscustomobject]@{ Ip = $ip; Ping = $p; Task = $p.SendPingAsync($ip, 900) }
        }
        try { [void][System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]@($jobs.Task), 3000) } catch { }
        foreach ($j in $jobs) {
            if ($j.Task.Status -eq 'RanToCompletion' -and $j.Task.Result.Status -eq 'Success') { $alive[$j.Ip] = [int]$j.Task.Result.RoundtripTime }
            $j.Ping.Dispose()
        }
    }
    & $log "Ping: $($alive.Count) device(s) answered."

    # 2. ARP table (finds devices that block ping) + names.
    Write-TaskStage -Step 2 -Total $stages -En 'Reading names and MAC addresses' -He 'קורא שמות וכתובות MAC'
    $wanted = [System.Collections.Generic.HashSet[string]]::new([string[]]$ips)
    $macs = @{}
    foreach ($n in @(Get-NetNeighbor -AddressFamily IPv4 -ErrorAction SilentlyContinue)) {
        if (-not $wanted.Contains($n.IPAddress)) { continue }
        if ($n.State -notin 'Reachable', 'Stale', 'Delay', 'Probe', 'Permanent') { continue }
        $mac = "$($n.LinkLayerAddress)".ToUpperInvariant()
        if (-not $mac -or $mac -match '^(00-){5}00$|^(FF-){5}FF$|^01-00-5E') { continue }
        $macs[$n.IPAddress] = $mac
        if (-not $alive.ContainsKey($n.IPAddress)) { $alive[$n.IPAddress] = -1 }
    }
    if ($SelfIp -and $wanted.Contains($SelfIp) -and -not $alive.ContainsKey($SelfIp)) { $alive[$SelfIp] = 0 }
    $hosts = @($alive.Keys | Sort-Object { ConvertTo-IpUInt32 $_ })

    $nameTasks = @{}
    foreach ($h in $hosts) { $nameTasks[$h] = [System.Net.Dns]::GetHostEntryAsync($h) }
    try { [void][System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]@($nameTasks.Values), 4000) } catch { }

    # 3. Common service ports.
    $open = @{}
    if ($CheckPorts -and $hosts.Count -gt 0) {
        Write-TaskStage -Step 3 -Total $stages -En 'Checking open ports' -He 'בודק פורטים פתוחים'
        $probes = foreach ($h in $hosts) {
            foreach ($port in ($script:ScanPorts.Keys | Sort-Object)) {
                $c = [System.Net.Sockets.TcpClient]::new()
                [pscustomobject]@{ Ip = $h; Port = [int]$port; Client = $c; Task = $c.ConnectAsync($h, [int]$port) }
            }
        }
        try { [void][System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]@($probes.Task), 2000) } catch { }
        foreach ($pr in $probes) {
            if ($pr.Task.Status -eq 'RanToCompletion' -and $pr.Client.Connected) {
                if (-not $open.ContainsKey($pr.Ip)) { $open[$pr.Ip] = [System.Collections.Generic.List[int]]::new() }
                $open[$pr.Ip].Add($pr.Port)
            }
            try { $pr.Client.Close() } catch { }
        }
    }

    $rows = foreach ($h in $hosts) {
        $name = ''
        $t = $nameTasks[$h]
        if ($t -and $t.Status -eq 'RanToCompletion' -and $t.Result.HostName -and $t.Result.HostName -ne $h) { $name = $t.Result.HostName }
        if ($h -eq $SelfIp) { $name = $env:COMPUTERNAME }
        $ports = if ($open.ContainsKey($h)) { @($open[$h] | Sort-Object) } else { @() }
        $mac = if ($macs.ContainsKey($h)) { $macs[$h] } elseif ($h -eq $SelfIp) { (Get-NetIPAddress -IPAddress $h -ErrorAction SilentlyContinue | Get-NetAdapter -ErrorAction SilentlyContinue | Select-Object -First 1).MacAddress } else { '' }
        [pscustomobject]@{
            IP        = $h
            Name      = $name
            MAC       = "$mac"
            Ping      = if ($alive[$h] -ge 0) { "$($alive[$h]) ms" } else { '-' }
            Ports     = (@($ports | ForEach-Object { "$_ $($script:ScanPorts[[int]$_])" }) -join ', ')
            OpenPorts = [int[]]$ports
            Kind      = Get-ScanDeviceKind -Ip $h -Mac "$mac" -OpenPorts $ports -SelfIp $SelfIp -Gateway $Gateway
        }
    }
    & $log ("Found {0} device(s) in {1:N1} s." -f @($rows).Count, $sw.Elapsed.TotalSeconds) 'OK'
    return , @($rows)
}

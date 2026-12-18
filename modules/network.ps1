# network.ps1
# Network repair, diagnostics, and quick connectivity tools.

function Invoke-NetworkCommand {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [Parameter(Mandatory)][string]$Arguments,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log "Running: $FilePath $Arguments" 'INFO'
    try {
        $psi = [System.Diagnostics.ProcessStartInfo]::new()
        $psi.FileName = $FilePath
        $psi.Arguments = $Arguments
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true

        $proc = [System.Diagnostics.Process]::Start($psi)
        $stderrTask = $proc.StandardError.ReadToEndAsync()
        while (-not $proc.StandardOutput.EndOfStream) {
            $line = $proc.StandardOutput.ReadLine()
            $trimmed = ($line -replace "`0", '').Trim()
            if ($trimmed) { & $log "  $trimmed" 'INFO' }
        }
        $stderr = $stderrTask.GetAwaiter().GetResult()
        $proc.WaitForExit()
        foreach ($line in ($stderr -split "`r?`n")) {
            $trimmed = ($line -replace "`0", '').Trim()
            if ($trimmed) { & $log "  $trimmed" 'WARN' }
        }

        if ($proc.ExitCode -eq 0) {
            & $log "Completed: $FilePath $Arguments (ExitCode: 0)" 'OK'
            return $true
        }
        else {
            & $log "Finished with ExitCode: $($proc.ExitCode)" 'WARN'
            return $false
        }
    }
    catch {
        & $log "Failed to execute $FilePath $Arguments : $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Invoke-NetReleaseIP {
    param([scriptblock]$LogCallback)
    return Invoke-NetworkCommand -FilePath 'ipconfig.exe' -Arguments '/release' -LogCallback $LogCallback
}

function Invoke-NetRenewIP {
    param([scriptblock]$LogCallback)
    return Invoke-NetworkCommand -FilePath 'ipconfig.exe' -Arguments '/renew' -LogCallback $LogCallback
}

function Invoke-NetFlushDNS {
    param([scriptblock]$LogCallback)
    return Invoke-NetworkCommand -FilePath 'ipconfig.exe' -Arguments '/flushdns' -LogCallback $LogCallback
}

function Invoke-NetFullReset {
    param([scriptblock]$LogCallback)
    if ($LogCallback) { & $LogCallback '=== Starting Full Network Reset Combo ===' 'INFO' }
    Invoke-NetworkCommand -FilePath 'ipconfig.exe' -Arguments '/release' -LogCallback $LogCallback | Out-Null
    Invoke-NetworkCommand -FilePath 'ipconfig.exe' -Arguments '/renew' -LogCallback $LogCallback | Out-Null
    Invoke-NetworkCommand -FilePath 'ipconfig.exe' -Arguments '/flushdns' -LogCallback $LogCallback | Out-Null
    Invoke-NetworkCommand -FilePath 'netsh.exe' -Arguments 'winsock reset' -LogCallback $LogCallback | Out-Null
    Invoke-NetworkCommand -FilePath 'netsh.exe' -Arguments 'int ip reset' -LogCallback $LogCallback | Out-Null
    if ($LogCallback) { & $LogCallback 'Full Network Reset completed. A reboot may be required for Winsock/TCP changes.' 'OK' }
}

function Invoke-NetPingTest {
    param(
        [string]$Gateway = '',
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $targets = @('8.8.8.8', '1.1.1.1')
    if (-not [string]::IsNullOrWhiteSpace($Gateway)) {
        $targets = @($Gateway) + $targets
    }
    else {
        try {
            $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
            if ($gw -and $gw -ne '0.0.0.0') {
                $targets = @($gw) + $targets
            }
        }
        catch { }
    }

    $ping = [System.Net.NetworkInformation.Ping]::new()
    foreach ($target in ($targets | Select-Object -Unique)) {
        & $log "Pinging $target ..." 'INFO'
        $successCount = 0
        $totalMs = 0
        for ($i = 1; $i -le 3; $i++) {
            try {
                $reply = $ping.Send($target, 1500)
                if ($reply.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) {
                    $successCount++
                    $totalMs += $reply.RoundtripTime
                    & $log "  Reply from $target : time=$($reply.RoundtripTime)ms TTL=$($reply.Options.Ttl)" 'OK'
                }
                else {
                    & $log "  Timeout / $($reply.Status) from $target" 'WARN'
                }
            }
            catch {
                & $log "  Ping error for $target : $($_.Exception.Message)" 'ERR'
            }
        }
        if ($successCount -gt 0) {
            $avg = [math]::Round($totalMs / $successCount, 1)
            & $log "Summary for $target : $successCount/3 received, avg=${avg}ms" 'OK'
        }
        else {
            & $log "Summary for $target : 0/3 received (100% loss)" 'ERR'
        }
    }
}

function Open-NetworkConnections {
    Start-Process -FilePath 'ncpa.cpl'
}

function Invoke-DnsLatencyBenchmark {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log '=== Running DNS Resolver Latency Benchmark ===' 'INFO'
    $resolvers = @(
        @{ Name = 'Cloudflare'; IP = '1.1.1.1' },
        @{ Name = 'Google';     IP = '8.8.8.8' },
        @{ Name = 'Quad9';      IP = '9.9.9.9' }
    )
    $results = @()
    foreach ($r in $resolvers) {
        $times = @()
        foreach ($dom in @('microsoft.com', 'github.com', 'cloudflare.com')) {
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            try {
                Resolve-DnsName -Name $dom -Server $r.IP -Type A -DnsOnly -QuickTimeout -ErrorAction Stop | Out-Null
                $sw.Stop()
                $times += $sw.ElapsedMilliseconds
            }
            catch { $sw.Stop() }
        }
        $avg = if ($times.Count -gt 0) { [math]::Round(($times | Measure-Object -Average).Average, 1) } else { 9999 }
        $results += [PSCustomObject]@{ Name = $r.Name; IP = $r.IP; AvgMs = $avg; Hits = $times.Count }
        $lvl = if ($avg -lt 40) { 'OK' } elseif ($avg -lt 150) { 'INFO' } else { 'WARN' }
        & $log "  $($r.Name) ($($r.IP)): ${avg} ms ($($times.Count)/3 resolved)" $lvl
    }
    $best = $results | Sort-Object AvgMs | Select-Object -First 1
    if ($best -and $best.AvgMs -lt 9999) {
        & $log "Fastest DNS: $($best.Name) ($($best.IP)) @ $($best.AvgMs) ms" 'OK'
    }
    return $results
}

function Set-PrimaryDnsPreset {
    param(
        [ValidateSet('Cloudflare', 'Google', 'DHCP')][string]$Preset = 'Cloudflare',
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $net = Get-PrimaryNetworkAdapterInfo
    if (-not $net -or -not $net.InterfaceAlias) {
        & $log 'No active primary network adapter found.' 'ERR'
        return $false
    }
    try {
        if ($Preset -eq 'DHCP') {
            Set-DnsClientServerAddress -InterfaceAlias $net.InterfaceAlias -ResetServerAddresses -ErrorAction Stop
            & $log "Reset DNS to DHCP on $($net.InterfaceAlias)." 'OK'
        } else {
            $ips = if ($Preset -eq 'Google') { @('8.8.8.8', '8.8.4.4') } else { @('1.1.1.1', '1.0.0.1') }
            Set-DnsClientServerAddress -InterfaceAlias $net.InterfaceAlias -ServerAddresses $ips -ErrorAction Stop
            & $log "Applied $Preset DNS ($($ips -join ', ')) on $($net.InterfaceAlias)." 'OK'
        }
        return $true
    }
    catch {
        & $log "Failed updating DNS: $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Invoke-WifiSignalAndLossCheck {
    param([string]$Target = '1.1.1.1', [scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log '=== Wi-Fi Signal & Packet-Loss Triage ===' 'INFO'
    $wlan = (& netsh.exe wlan show interfaces 2>$null) | Out-String
    if ($wlan -match 'SSID\s*:\s*(.+)') {
        foreach ($line in ($wlan -split "`r?`n" | Where-Object { $_ -match 'SSID|BSSID|Radio type|Channel|Signal|Receive rate|Transmit rate' })) {
            & $log "  $($line.Trim())" 'INFO'
        }
    } else {
        & $log '  No active Wi-Fi connection (Ethernet or WLAN off).' 'INFO'
    }
    $ping = [System.Net.NetworkInformation.Ping]::new()
    $rtts = @(); $lost = 0
    try {
        for ($i = 0; $i -lt 10; $i++) {
            $rep = $ping.Send($Target, 1000)
            if ($rep.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) { $rtts += $rep.RoundtripTime } else { $lost++ }
        }
    } finally { $ping.Dispose() }
    $lossPct = [math]::Round(($lost / 10.0) * 100, 0)
    $avgRtt = if ($rtts.Count -gt 0) { [math]::Round(($rtts | Measure-Object -Average).Average, 1) } else { 0 }
    $jitter = if ($rtts.Count -gt 1) { $m = ($rtts | Measure-Object -Minimum -Maximum); [math]::Round($m.Maximum - $m.Minimum, 1) } else { 0 }
    & $log "Ping $Target (10 pkts): Loss=${lossPct}% | Avg=${avgRtt}ms | Jitter=${jitter}ms" $(if ($lossPct -eq 0) { 'OK' } else { 'WARN' })
}

function Get-ListeningTcpPortsWithProcess {
    $list = @()
    try {
        $conns = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Sort-Object LocalPort -Unique
        foreach ($c in $conns) {
            $proc = Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue
            $list += [PSCustomObject]@{
                Port        = $c.LocalPort
                Address     = $c.LocalAddress
                PID         = $c.OwningProcess
                ProcessName = if ($proc) { $proc.ProcessName } else { 'System' }
            }
        }
    } catch { }
    return @($list)
}

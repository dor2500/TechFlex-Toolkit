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

# sysinfo.ps1
# Collects system identity, primary active network adapter IPv4/MAC, Windows version/build, and online status.

function Test-IsAdmin {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = [Security.Principal.WindowsPrincipal]::new($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    catch {
        return $false
    }
}

function Test-InternetOnline {
    $ping = $null
    try {
        $ping = [System.Net.NetworkInformation.Ping]::new()
        $reply = $ping.Send('1.1.1.1', 1200)
        if ($reply.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) {
            return $true
        }
    }
    catch { }
    finally {
        if ($ping) { $ping.Dispose() }
    }

    $tcp = $null
    try {
        $tcp = [System.Net.Sockets.TcpClient]::new()
        $iar = $tcp.BeginConnect('8.8.8.8', 53, $null, $null)
        $wait = $iar.AsyncWaitHandle.WaitOne(1200, $false)
        if ($wait -and $tcp.Connected) {
            $tcp.EndConnect($iar)
            return $true
        }
    }
    catch { }
    finally {
        if ($tcp) { try { $tcp.Close() } catch { }; $tcp.Dispose() }
    }

    return $false
}

function Get-PrimaryNetworkAdapterInfo {
    $result = [PSCustomObject]@{
        InterfaceAlias = ''
        Description    = ''
        IPv4           = 'N/A'
        MAC            = 'N/A'
        Gateway        = ''
    }

    try {
        $virtualPattern = 'Loopback|Hyper-V|Virtual|VMware|VirtualBox|vEthernet|WSL|Teredo|Bluetooth|Pseudo|TAP-|TUN'
        $configs = Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object {
            $_.NetAdapter.Status -eq 'Up' -and
            $_.InterfaceDescription -notmatch $virtualPattern -and
            $_.NetAdapter.InterfaceDescription -notmatch $virtualPattern
        }

        $candidates = foreach ($cfg in $configs) {
            $ipv4Obj = $cfg.IPv4Address | Where-Object {
                $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*'
            } | Select-Object -First 1

            if ($ipv4Obj) {
                $gw = ($cfg.IPv4DefaultGateway | Select-Object -First 1).NextHop
                [PSCustomObject]@{
                    InterfaceAlias = $cfg.InterfaceAlias
                    Description    = $cfg.InterfaceDescription
                    IPv4           = $ipv4Obj.IPAddress
                    MAC            = $cfg.NetAdapter.MacAddress
                    Gateway        = $gw
                    HasGateway     = [bool]$gw
                }
            }
        }

        $primary = $candidates | Sort-Object -Property HasGateway -Descending | Select-Object -First 1
        if ($primary) {
            $result.InterfaceAlias = $primary.InterfaceAlias
            $result.Description    = $primary.Description
            $result.IPv4           = $primary.IPv4
            $result.MAC            = if ($primary.MAC) { $primary.MAC } else { 'N/A' }
            $result.Gateway        = if ($primary.Gateway) { $primary.Gateway } else { '' }
        }
    }
    catch { }

    return $result
}

function Get-ActiveAdaptersSummary {
    $list = @()
    try {
        $adapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' }
        foreach ($ad in $adapters) {
            $ipCfg = Get-NetIPConfiguration -InterfaceIndex $ad.ifIndex -ErrorAction SilentlyContinue
            $ipv4 = ($ipCfg.IPv4Address | Select-Object -First 1).IPAddress
            $gw = ($ipCfg.IPv4DefaultGateway | Select-Object -First 1).NextHop
            $dns = ($ipCfg.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | Select-Object -First 1).ServerAddresses -join ', '
            $list += [PSCustomObject]@{
                Name        = $ad.Name
                Description = $ad.InterfaceDescription
                IPv4        = if ($ipv4) { $ipv4 } else { '-' }
                Gateway     = if ($gw) { $gw } else { '-' }
                DNS         = if ($dns) { $dns } else { '-' }
                MAC         = if ($ad.MacAddress) { $ad.MacAddress } else { '-' }
                Speed       = $ad.LinkSpeed
            }
        }
    }
    catch { }
    return $list
}

function Get-WindowsVersionFormatted {
    try {
        $cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $product = $cv.ProductName
        $buildNum = [int]$cv.CurrentBuildNumber
        if ($buildNum -ge 22000 -and $product -match 'Windows 10') {
            $product = $product -replace 'Windows 10', 'Windows 11'
        }
        $displayVer = if ($cv.DisplayVersion) { $cv.DisplayVersion } elseif ($cv.ReleaseId) { $cv.ReleaseId } else { '' }
        $ubr = if ($null -ne $cv.UBR) { ".$($cv.UBR)" } else { '' }
        if ($displayVer) {
            return "$product $displayVer (Build $buildNum$ubr)"
        }
        return "$product (Build $buildNum$ubr)"
    }
    catch {
        return [System.Environment]::OSVersion.VersionString
    }
}

function Get-SystemDashboardInfo {
    param([bool]$ForceOffline = $false)

    $net = Get-PrimaryNetworkAdapterInfo
    $online = if ($ForceOffline) { $false } else { Test-InternetOnline }

    return [PSCustomObject]@{
        ComputerName   = $env:COMPUTERNAME
        IPv4           = $net.IPv4
        MAC            = $net.MAC
        Gateway        = $net.Gateway
        AdapterName    = $net.InterfaceAlias
        WindowsVersion = Get-WindowsVersionFormatted
        IsOnline       = $online
        IsAdmin        = Test-IsAdmin
    }
}

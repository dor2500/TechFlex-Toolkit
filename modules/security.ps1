# security.ps1
# Security, Startup Manager, Local Users Manager, Firewall, Defender & BitLocker overview.

function Get-StartupEntries {
    $list = @()
    try {
        $items = Get-CimInstance -ClassName Win32_StartupCommand -ErrorAction SilentlyContinue
        foreach ($it in $items) {
            $list += [PSCustomObject]@{
                Name     = $it.Name
                Command  = $it.Command
                Location = $it.Location
                User     = $it.User
            }
        }
    }
    catch { }
    return @($list)
}

function Remove-StartupEntry {
    param(
        [Parameter(Mandatory)][psobject]$Entry,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    try {
        if ($Entry.Location -match '^Startup$|^Common Startup$') {
            $baseDir = if ($Entry.Location -eq 'Common Startup') { [Environment]::GetFolderPath('CommonStartup') } else { [Environment]::GetFolderPath('Startup') }
            $deleted = $false
            if ($baseDir -and (Test-Path -LiteralPath $baseDir)) {
                Get-ChildItem -LiteralPath $baseDir -File -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -eq $Entry.Name -or $_.Name -eq $Entry.Name } | ForEach-Object {
                    Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop
                    $deleted = $true
                }
            }
            if ($deleted) {
                & $log "Removed startup shortcut '$($Entry.Name)' from $baseDir" 'OK'
                return $true
            }
        }
        elseif ($Entry.Location -match '^HKU\\|^HKCU') {
            $mySid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            if ($Entry.Location -match '^HKU\\([^\\]+)\\' -and $Matches[1] -ne $mySid) {
                & $log "Cannot remove startup item for different user SID ($($Matches[1]))." 'WARN'
                return $false
            }
            $regPath = $Entry.Location -replace '^HKU\\[^\\]+\\', 'HKCU:\' -replace '^HKCU\\', 'HKCU:\'
            if (Test-Path -LiteralPath $regPath) {
                Remove-ItemProperty -Path $regPath -Name $Entry.Name -ErrorAction Stop
                & $log "Removed startup entry '$($Entry.Name)' from $regPath" 'OK'
                return $true
            }
        }
        elseif ($Entry.Location -match '^HKLM') {
            $regPath = $Entry.Location -replace '^HKLM\\', 'HKLM:\'
            if (Test-Path -LiteralPath $regPath) {
                Remove-ItemProperty -Path $regPath -Name $Entry.Name -ErrorAction Stop
                & $log "Removed startup entry '$($Entry.Name)' from $regPath" 'OK'
                return $true
            }
        }
        & $log "Cannot auto-remove startup item from location: $($Entry.Location)" 'WARN'
        return $false
    }
    catch {
        & $log "Failed to remove startup entry '$($Entry.Name)': $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Get-LocalUsersOverview {
    $list = @()
    try {
        $admins = @()
        try { $admins = @(Get-LocalGroupMember -Group 'Administrators' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) } catch { }
        $users = @(Get-LocalUser -ErrorAction SilentlyContinue)
        foreach ($u in $users) {
            $isAdmin = ($admins | Where-Object { $_ -like "*\$($u.Name)" -or $_ -eq $u.Name }).Count -gt 0
            $list += [PSCustomObject]@{
                Name      = $u.Name
                Enabled   = $u.Enabled
                IsAdmin   = $isAdmin
                LastLogon = if ($u.LastLogon) { $u.LastLogon.ToString('yyyy-MM-dd HH:mm') } else { 'Never' }
            }
        }
    }
    catch { }
    return @($list)
}

function New-TechFlexLocalAdmin {
    param(
        [Parameter(Mandatory)][string]$Username,
        [string]$Password = '',
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    try {
        $existingUser = Get-LocalUser -Name $Username -ErrorAction SilentlyContinue
        if ($existingUser) {
            Add-LocalGroupMember -Group 'Administrators' -Member $Username -ErrorAction SilentlyContinue
            & $log "User '$Username' already exists; ensured Administrators membership." 'OK'
            return $true
        }
        if ([string]::IsNullOrWhiteSpace($Password)) {
            New-LocalUser -Name $Username -NoPassword -AccountNeverExpires -PasswordNeverExpires -ErrorAction Stop | Out-Null
        }
        else {
            $sec = ConvertTo-SecureString $Password -AsPlainText -Force
            New-LocalUser -Name $Username -Password $sec -AccountNeverExpires -PasswordNeverExpires -ErrorAction Stop | Out-Null
        }
        Add-LocalGroupMember -Group 'Administrators' -Member $Username -ErrorAction Stop
        & $log "Created local Administrator account: $Username" 'OK'
        return $true
    }
    catch {
        & $log "Failed to create user '$Username': $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Get-SecurityStatusSummary {
    $defStatus = 'Unknown'
    $fwStatus = 'Unknown'
    $bitStatus = 'N/A'

    try {
        $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
        if ($mp) {
            $defStatus = if ($mp.RealTimeProtectionEnabled) { 'Active' } else { 'DISABLED' }
        }
    }
    catch { }

    try {
        $fws = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue)
        $disabled = @($fws | Where-Object { -not $_.Enabled })
        $fwStatus = if ($disabled.Count -eq 0 -and $fws.Count -gt 0) { 'All Profiles ON' } elseif ($fws.Count -gt 0) { "$($disabled.Count) Profile(s) OFF" } else { 'Unknown' }
    }
    catch { }

    try {
        if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
            $bl = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction SilentlyContinue
            if ($bl) {
                $bitStatus = "$($bl.ProtectionStatus) ($($bl.EncryptionPercentage)%)"
            }
        }
    }
    catch { }

    return [PSCustomObject]@{
        Defender  = $defStatus
        Firewall  = $fwStatus
        BitLocker = $bitStatus
    }
}

function Invoke-DefenderQuickScan {
    param([scriptblock]$LogCallback)
    if ($LogCallback) { & $LogCallback 'Starting Windows Defender Quick Scan...' 'INFO' }
    try {
        Start-MpScan -ScanType QuickScan -ErrorAction Stop
        if ($LogCallback) { & $LogCallback 'Windows Defender Quick Scan completed cleanly.' 'OK' }
    }
    catch {
        if ($LogCallback) { & $LogCallback "Defender scan error: $($_.Exception.Message)" 'ERR' }
    }
}

function Enable-AllFirewallProfiles {
    param([scriptblock]$LogCallback)
    try {
        Set-NetFirewallProfile -Profile Domain, Public, Private -Enabled True -ErrorAction Stop
        if ($LogCallback) { & $LogCallback 'Enabled Windows Firewall for Domain, Private, and Public profiles.' 'OK' }
    }
    catch {
        if ($LogCallback) { & $LogCallback "Failed to enable Firewall: $($_.Exception.Message)" 'ERR' }
    }
}

function Get-RdpHealthAudit {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log '=== Auditing Remote Desktop (RDP) Health & Security ===' 'INFO'
    $ts = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -ErrorAction SilentlyContinue
    $rdpEnabled = ($ts -and $ts.fDenyTSConnections -eq 0)
    $nlaReg = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -ErrorAction SilentlyContinue
    $nlaEnabled = ($nlaReg -and $nlaReg.UserAuthentication -eq 1)
    $portOpen = $null -ne (Get-NetTCPConnection -LocalPort 3389 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1)
    $failedCount = 0
    try {
        $failedCount = @(Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = (Get-Date).AddDays(-7) } -MaxEvents 100 -ErrorAction SilentlyContinue).Count
    } catch { }
    & $log "  RDP Enabled: $rdpEnabled | NLA Required: $nlaEnabled | TCP/3389 Listening: $portOpen | Failed Logons (7d): $failedCount" $(if ($rdpEnabled -and -not $nlaEnabled) { 'WARN' } else { 'OK' })
}

function Get-CustomHostsEntries {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    if (-not (Test-Path -LiteralPath $hostsPath)) { return @() }
    $entries = @(Get-Content -LiteralPath $hostsPath -ErrorAction SilentlyContinue | Where-Object { $_ -and $_.Trim() -and -not $_.Trim().StartsWith('#') })
    & $log "Hosts file custom entries found: $($entries.Count)" $(if ($entries.Count -gt 0) { 'WARN' } else { 'OK' })
    foreach ($e in $entries) { & $log "  $e" 'INFO' }
    return $entries
}

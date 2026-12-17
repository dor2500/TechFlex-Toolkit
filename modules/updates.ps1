# updates.ps1
# Windows Update & winget App Update Control: Pause 35 days, Resume, Block Driver Updates,
# Disable Auto-Reboot, Pin TargetReleaseVersion, and Update All Apps via winget.

function Get-WindowsUpdateControlStatus {
    $pausedUntil = 'Active (Not Paused)'
    $driversBlocked = $false
    $noAutoReboot = $false

    try {
        $ux = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' -ErrorAction SilentlyContinue
        if ($ux -and $ux.PauseUpdatesExpiryTime) {
            $pausedUntil = "Paused until $($ux.PauseUpdatesExpiryTime.Substring(0, [math]::Min(10, $ux.PauseUpdatesExpiryTime.Length)))"
        }
        $wuPol = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue
        if ($wuPol -and $wuPol.ExcludeWUDriversInQualityUpdate -eq 1) { $driversBlocked = $true }
        $auPol = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' -ErrorAction SilentlyContinue
        if ($auPol -and $auPol.NoAutoRebootWithLoggedOnUsers -eq 1) { $noAutoReboot = $true }
    }
    catch { }

    return [PSCustomObject]@{
        StatusText     = $pausedUntil
        DriversBlocked = $driversBlocked
        NoAutoReboot   = $noAutoReboot
    }
}

function Set-WindowsUpdatesPaused {
    param(
        [int]$Days = 35,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $path = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
    if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force | Out-Null }

    $now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $exp = (Get-Date).ToUniversalTime().AddDays($Days).ToString('yyyy-MM-ddTHH:mm:ssZ')
    foreach ($k in @('PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime', 'PauseUpdatesStartTime')) {
        Set-ItemProperty -Path $path -Name $k -Value $now -Type String -Force
    }
    foreach ($k in @('PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesExpiryTime')) {
        Set-ItemProperty -Path $path -Name $k -Value $exp -Type String -Force
    }
    & $log "Windows Updates paused for $Days days (until $exp)." 'OK'
}

function Resume-WindowsUpdates {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $path = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
    if (Test-Path -LiteralPath $path) {
        foreach ($k in @('PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime', 'PauseUpdatesStartTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesExpiryTime')) {
            Remove-ItemProperty -Path $path -Name $k -ErrorAction SilentlyContinue
        }
    }
    & $log 'Windows Updates resumed (pause cleared).' 'OK'
}

function Set-DriverUpdatesBlocked {
    param([bool]$Block = $true, [scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force | Out-Null }
    Set-ItemProperty -Path $path -Name 'ExcludeWUDriversInQualityUpdate' -Value $(if ($Block) { 1 } else { 0 }) -Type DWord -Force
    & $log $(if ($Block) { 'Blocked automatic driver updates via Windows Update.' } else { 'Allowed driver updates via Windows Update.' }) 'OK'
}

function Set-NoAutoRebootPolicy {
    param([bool]$DisableReboot = $true, [scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
    if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force | Out-Null }
    Set-ItemProperty -Path $path -Name 'NoAutoRebootWithLoggedOnUsers' -Value $(if ($DisableReboot) { 1 } else { 0 }) -Type DWord -Force
    if ($DisableReboot) {
        Set-ItemProperty -Path $path -Name 'AUOptions' -Value 2 -Type DWord -Force
    }
    else {
        Remove-ItemProperty -Path $path -Name 'AUOptions' -ErrorAction SilentlyContinue
    }
    & $log $(if ($DisableReboot) { 'Disabled automatic Windows Update reboots (Notify mode enabled).' } else { 'Restored default Windows Update reboot behavior.' }) 'OK'
}

function Invoke-WingetUpgradeAll {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $wg) {
        & $log 'winget.exe not found on this system.' 'ERR'
        return
    }
    & $log 'Running: winget upgrade --all --accept-package-agreements --accept-source-agreements --silent' 'INFO'
    & $wg.Source upgrade --all --accept-package-agreements --accept-source-agreements --silent 2>&1 | ForEach-Object {
        $t = "$_".Trim()
        if ($t -and $t -notmatch '^[\-\|\\\/\s]+$') { & $log "  $t" 'INFO' }
    }
    & $log 'winget upgrade --all finished.' 'OK'
}

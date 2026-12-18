# sysutils.ps1
# Quick Windows integrity repair (SFC / DISM), Windows Update reset, Temp cleaner, Battery report, consoles, and power actions.

function Invoke-SystemCommandStreamed {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [Parameter(Mandatory)][string]$Arguments,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log "Executing: $FilePath $Arguments" 'INFO'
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
            $clean = ($line -replace "`0", '').Trim()
            if ($clean) { & $log "  $clean" 'INFO' }
        }
        $errOut = $stderrTask.GetAwaiter().GetResult()
        $proc.WaitForExit()
        foreach ($line in ($errOut -split "`r?`n")) {
            $clean = ($line -replace "`0", '').Trim()
            if ($clean) { & $log "  $clean" 'WARN' }
        }

        if ($proc.ExitCode -eq 0) {
            & $log "Completed successfully: $FilePath $Arguments" 'OK'
        }
        else {
            & $log "Finished with ExitCode: $($proc.ExitCode)" 'WARN'
        }
        return $proc.ExitCode
    }
    catch {
        & $log "Error running $FilePath : $($_.Exception.Message)" 'ERR'
        return -1
    }
}

function Invoke-SfcScan {
    param([scriptblock]$LogCallback)
    return Invoke-SystemCommandStreamed -FilePath 'sfc.exe' -Arguments '/scannow' -LogCallback $LogCallback
}

function Invoke-DismRestoreHealth {
    param([scriptblock]$LogCallback)
    return Invoke-SystemCommandStreamed -FilePath 'DISM.exe' -Arguments '/Online /Cleanup-Image /RestoreHealth' -LogCallback $LogCallback
}

function Invoke-DismComponentCleanup {
    param([scriptblock]$LogCallback)
    return Invoke-SystemCommandStreamed -FilePath 'DISM.exe' -Arguments '/Online /Cleanup-Image /StartComponentCleanup' -LogCallback $LogCallback
}

function Invoke-ChkdskScan {
    param([scriptblock]$LogCallback)
    return Invoke-SystemCommandStreamed -FilePath 'chkdsk.exe' -Arguments "$($env:SystemDrive) /scan" -LogCallback $LogCallback
}

function Invoke-ResetWindowsUpdate {
    param([scriptblock]$LogCallback)
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log 'Stopping Windows Update services (wuauserv, bits, cryptsvc)...' 'INFO'
    foreach ($svc in @('wuauserv', 'bits', 'cryptsvc')) {
        try { Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue } catch { }
    }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $sd = Join-Path $env:SystemRoot 'SoftwareDistribution'
    $cr = Join-Path $env:SystemRoot 'System32\catroot2'
    if (Test-Path -LiteralPath $sd) {
        try { Rename-Item -LiteralPath $sd -NewName "SoftwareDistribution.bak.$stamp" -Force -ErrorAction Stop; & $log 'Renamed SoftwareDistribution folder.' 'OK' }
        catch { & $log "Could not rename SoftwareDistribution: $($_.Exception.Message)" 'WARN' }
    }
    if (Test-Path -LiteralPath $cr) {
        try { Rename-Item -LiteralPath $cr -NewName "catroot2.bak.$stamp" -Force -ErrorAction Stop; & $log 'Renamed catroot2 folder.' 'OK' }
        catch { & $log "Could not rename catroot2: $($_.Exception.Message)" 'WARN' }
    }

    & $log 'Restarting Windows Update services...' 'INFO'
    foreach ($svc in @('cryptsvc', 'bits', 'wuauserv')) {
        try { Start-Service -Name $svc -ErrorAction SilentlyContinue } catch { }
    }
    & $log 'Windows Update components reset complete.' 'OK'
}

function Invoke-ClearTempCache {
    param([scriptblock]$LogCallback)
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $targets = @($env:TEMP, (Join-Path $env:SystemRoot 'Temp')) | Select-Object -Unique
    $removed = 0
    foreach ($t in $targets) {
        if (-not (Test-Path -LiteralPath $t)) { continue }
        & $log "Cleaning temporary files in $t ..." 'INFO'
        Get-ChildItem -LiteralPath $t -Force -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
                $removed++
            }
            catch { }
        }
    }
    & $log "Temp cleanup complete ($removed items removed)." 'OK'
}

function Invoke-ResetPrintSpooler {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log 'Stopping Print Spooler and clearing stuck print jobs...' 'INFO'
    try {
        Stop-Service -Name 'Spooler' -Force -ErrorAction SilentlyContinue
        $spoolDir = Join-Path $env:SystemRoot 'System32\spool\PRINTERS'
        if (Test-Path -LiteralPath $spoolDir) {
            Get-ChildItem -LiteralPath $spoolDir -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        }
        Start-Service -Name 'Spooler' -ErrorAction Stop
        & $log 'Print Spooler cleared and restarted.' 'OK'
    }
    catch {
        & $log "Print Spooler reset error: $($_.Exception.Message)" 'ERR'
    }
}

function Invoke-BatteryReport {
    param([scriptblock]$LogCallback)
    $out = Join-Path $env:TEMP 'battery-report.html'
    if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue }
    $code = Invoke-SystemCommandStreamed -FilePath 'powercfg.exe' -Arguments "/batteryreport /output `"$out`"" -LogCallback $LogCallback
    if ($code -eq 0 -and (Test-Path -LiteralPath $out)) {
        Start-Process -FilePath $out
    }
    elseif ($LogCallback) {
        & $LogCallback 'Battery report unavailable (desktop PC or no battery detected).' 'WARN'
    }
    return $code
}

function Start-SysTool {
    param([Parameter(Mandatory)][string]$Target, [scriptblock]$LogCallback)
    try {
        if ($Target -eq 'gpedit.msc' -and -not (Test-Path (Join-Path $env:SystemRoot 'System32\gpedit.msc'))) {
            if ($LogCallback) { & $LogCallback 'gpedit.msc is not available on Windows Home editions.' 'WARN' }
            return $false
        }
        Start-Process -FilePath $Target -ErrorAction Stop
        return $true
    }
    catch {
        if ($LogCallback) { & $LogCallback "Failed to launch ${Target}: $($_.Exception.Message)" 'WARN' }
        return $false
    }
}

function Invoke-PowerAction {
    param(
        [Parameter(Mandatory)][ValidateSet('Restart', 'Shutdown', 'UEFI', 'AdvancedStartup')][string]$Action,
        [scriptblock]$LogCallback
    )
    switch ($Action) {
        'Restart'         { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /t 5' -NoNewWindow }
        'Shutdown'        { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/s /t 5' -NoNewWindow }
        'UEFI'            {
            $p = Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /fw /t 0' -NoNewWindow -PassThru -Wait
            if ($p.ExitCode -ne 0 -and $LogCallback) {
                & $LogCallback 'UEFI Firmware reboot is unsupported on Legacy BIOS systems.' 'WARN'
            }
        }
        'AdvancedStartup' { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /o /t 0' -NoNewWindow }
    }
}

function Invoke-DeepCacheCleanup {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log '=== Running Deep Cache & Delivery Optimization Cleanup ===' 'INFO'
    Invoke-ClearTempCache -LogCallback $LogCallback
    try {
        if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) {
            Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue | Out-Null
            & $log 'Cleared Windows Delivery Optimization cache.' 'OK'
        }
    } catch { }
    foreach ($extra in @(
        (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportArchive'),
        (Join-Path $env:LOCALAPPDATA 'D3DSCache')
    )) {
        if (Test-Path -LiteralPath $extra) {
            Get-ChildItem -LiteralPath $extra -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            & $log "Cleaned $extra" 'OK'
        }
    }
    $winOld = Join-Path $env:SystemDrive 'Windows.old'
    if (Test-Path -LiteralPath $winOld) {
        & $log 'Notice: C:\Windows.old exists on disk (use Disk Cleanup / cleanmgr to reclaim space).' 'WARN'
    }
}

function Invoke-TimeSyncRepair {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log 'Starting Windows Time service and forcing NTP sync...' 'INFO'
    try { Start-Service -Name 'w32time' -ErrorAction SilentlyContinue } catch { }
    Invoke-SystemCommandStreamed -FilePath 'w32tm.exe' -Arguments '/resync /force' -LogCallback $LogCallback | Out-Null
    Invoke-SystemCommandStreamed -FilePath 'w32tm.exe' -Arguments '/query /status' -LogCallback $LogCallback | Out-Null
}

function Set-TechFlexPowerPlan {
    param(
        [ValidateSet('Balanced', 'HighPerformance', 'UltimatePerformance')][string]$Plan = 'HighPerformance',
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $guid = switch ($Plan) {
        'Balanced'            { '381b4222-f694-41f0-9685-ff5bb260df2e' }
        'HighPerformance'     { '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
        'UltimatePerformance' {
            & powercfg.exe /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null | Out-Null
            $list = (& powercfg.exe /list 2>$null) | Out-String
            if ($list -match '([a-f0-9\-]{36})\s+\(Ultimate Performance\)') { $Matches[1] } else { '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
        }
    }
    & powercfg.exe /setactive $guid 2>&1 | Out-Null
    & $log "Active power plan set to $Plan ($guid)." 'OK'
}

function Set-HibernationEnabled {
    param([bool]$Enable = $false, [scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $arg = if ($Enable) { '/h on' } else { '/h off' }
    & powercfg.exe $arg 2>&1 | Out-Null
    & $log $(if ($Enable) { 'Hibernation enabled (hiberfil.sys active).' } else { 'Hibernation disabled (hiberfil.sys removed to free SSD space).' }) 'OK'
}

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
        while (-not $proc.StandardOutput.EndOfStream) {
            $line = $proc.StandardOutput.ReadLine()
            $clean = ($line -replace "`0", '').Trim()
            if ($clean) { & $log "  $clean" 'INFO' }
        }
        $errOut = $proc.StandardError.ReadToEnd()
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

function Invoke-BatteryReport {
    param([scriptblock]$LogCallback)
    $out = Join-Path $env:TEMP 'battery-report.html'
    $code = Invoke-SystemCommandStreamed -FilePath 'powercfg.exe' -Arguments "/batteryreport /output `"$out`"" -LogCallback $LogCallback
    if (Test-Path -LiteralPath $out) {
        Start-Process -FilePath $out
    }
    return $code
}

function Start-SysTool {
    param([Parameter(Mandatory)][string]$Target)
    Start-Process -FilePath $Target
}

function Invoke-PowerAction {
    param(
        [Parameter(Mandatory)][ValidateSet('Restart', 'Shutdown', 'UEFI', 'AdvancedStartup')][string]$Action
    )
    switch ($Action) {
        'Restart'         { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /t 5' -NoNewWindow }
        'Shutdown'        { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/s /t 5' -NoNewWindow }
        'UEFI'            { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /fw /t 0' -NoNewWindow }
        'AdvancedStartup' { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /o /t 0' -NoNewWindow }
    }
}

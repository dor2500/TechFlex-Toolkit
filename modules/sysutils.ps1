# sysutils.ps1
# Quick Windows integrity repair (SFC / DISM), administrative console launchers, and power actions.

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
            # SFC outputs UTF-16 null bytes sometimes; strip nulls cleanly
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

function Start-SysTool {
    param([Parameter(Mandatory)][string]$Target)
    Start-Process -FilePath $Target
}

function Invoke-PowerAction {
    param(
        [Parameter(Mandatory)][ValidateSet('Restart', 'Shutdown', 'UEFI')][string]$Action
    )
    switch ($Action) {
        'Restart'  { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /t 5' -NoNewWindow }
        'Shutdown' { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/s /t 5' -NoNewWindow }
        'UEFI'     { Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /fw /t 0' -NoNewWindow }
    }
}

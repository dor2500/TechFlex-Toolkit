# autorepair.ps1
# Interactive Scan & Auto-Fix engine: detects fixable Windows, service, network, Defender, temp, and integrity issues,
# presents a clear list to the user, and repairs approved items automatically.

function Get-FixableSystemIssues {
    param(
        [psobject]$DiagReport,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log 'Scanning for automatically fixable system issues...' 'INFO'
    $fixes = [System.Collections.Generic.List[psobject]]::new()

    # 1. Stopped Automatic Services
    try {
        $ignoreServices = @('MapsBroker', 'sppsvc', 'WbioSrvc', 'BITS', 'wuauserv', 'TrustedInstaller', 'edgeupdate', 'gupdate', 'RemoteRegistry', 'DoSvc')
        $stopped = @(Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue | Where-Object {
            $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' -and ($ignoreServices -notcontains $_.Name)
        })
        if ($stopped.Count -gt 0) {
            $names = ($stopped | Select-Object -First 5 -ExpandProperty Name) -join ', '
            $fixes.Add([PSCustomObject]@{
                Id       = 'StartStoppedServices'
                TitleEn  = "Start $($stopped.Count) stopped automatic service(s) ($names)"
                TitleHe  = "הפעלת $($stopped.Count) שירותים אוטומטיים שנעצרו ($names)"
                Targets  = @($stopped | Select-Object -ExpandProperty Name)
            })
        }
    }
    catch { }

    # 2. Temporary Files Bloat (> 100 MB)
    try {
        $tempBytes = 0
        foreach ($t in @($env:TEMP, (Join-Path $env:SystemRoot 'Temp')) | Select-Object -Unique) {
            if (Test-Path -LiteralPath $t) {
                $sum = (Get-ChildItem -LiteralPath $t -File -Recurse -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
                if ($sum) { $tempBytes += $sum }
            }
        }
        $tempMb = [math]::Round($tempBytes / 1MB, 0)
        if ($tempMb -ge 100) {
            $fixes.Add([PSCustomObject]@{
                Id      = 'CleanTemp'
                TitleEn = "Clean $tempMb MB of temporary files (%TEMP% & Windows\Temp)"
                TitleHe = "ניקוי $tempMb MB של קבצים זמניים (%TEMP% ו-Windows\Temp)"
                Targets = @()
            })
        }
    }
    catch { }

    # 3. Windows Update Services stopped
    try {
        $wu = Get-Service -Name 'wuauserv' -ErrorAction SilentlyContinue
        if ($wu -and $wu.StartType -ne 'Disabled' -and $wu.Status -ne 'Running') {
            $fixes.Add([PSCustomObject]@{
                Id      = 'ResetWinUpdate'
                TitleEn = 'Reset & restart Windows Update components (wuauserv / bits)'
                TitleHe = 'איפוס והפעלה מחדש של רכיבי Windows Update'
                Targets = @()
            })
        }
    }
    catch { }

    # 4. Windows Defender Real-Time Protection disabled
    try {
        $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
        if ($mp -and $mp.AntivirusEnabled -and -not $mp.RealTimeProtectionEnabled) {
            $fixes.Add([PSCustomObject]@{
                Id      = 'EnableDefender'
                TitleEn = 'Re-enable Windows Defender Real-Time Protection'
                TitleHe = 'הפעלה מחדש של הגנת זמן-אמת ב-Windows Defender'
                Targets = @()
            })
        }
    }
    catch { }

    # 5. DNS Resolution / Network Flush (avoid false positive on air-gapped LANs)
    try {
        $upAdapter = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' } | Select-Object -First 1
        if ($upAdapter) {
            $extReachable = $false
            try {
                $p = [System.Net.NetworkInformation.Ping]::new()
                try {
                    if ($p.Send('1.1.1.1', 900).Status -eq [System.Net.NetworkInformation.IPStatus]::Success) { $extReachable = $true }
                }
                finally { $p.Dispose() }
            }
            catch { }

            if ($extReachable) {
                $dnsOk = $false
                try {
                    [System.Net.Dns]::GetHostAddresses('www.microsoft.com') | Out-Null
                    $dnsOk = $true
                }
                catch { }
                if (-not $dnsOk) {
                    $fixes.Add([PSCustomObject]@{
                        Id      = 'RepairDnsNet'
                        TitleEn = 'Flush DNS cache & reset Winsock (DNS resolution failed)'
                        TitleHe = 'ניקוי מטמון DNS ואיפוס Winsock (זוהה כשל בפענוח כתובות)'
                        Targets = @()
                    })
                }
            }
        }
    }
    catch { }

    # 6. System Integrity Repair (if BSODs or multiple AppCrashes detected)
    if ($DiagReport -and ($DiagReport.BugCheckCount -gt 0 -or $DiagReport.DumpCount -gt 0 -or @($DiagReport.Alerts | Where-Object { $_.Category -eq 'Software' }).Count -gt 0)) {
        $fixes.Add([PSCustomObject]@{
            Id      = 'RepairSystemFiles'
            TitleEn = 'Run DISM /RestoreHealth + SFC /scannow (BSOD/Crash integrity repair)'
            TitleHe = 'הרצת DISM /RestoreHealth + SFC /scannow (תיקון קובצי מערכת עקב קריסות)'
            Targets = @()
        })
    }

    & $log "Auto-Fix scan found $($fixes.Count) repairable issue(s)." $(if ($fixes.Count -gt 0) { 'WARN' } else { 'OK' })
    return @($fixes)
}

function Invoke-AutoFixPlan {
    param(
        [Parameter(Mandatory)][array]$Fixes,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log "=== Starting Guided Auto-Fix ($($Fixes.Count) task(s)) ===" 'INFO'
    if (Get-Command Invoke-CreateRestorePoint -ErrorAction SilentlyContinue) {
        Invoke-CreateRestorePoint -Description 'TechFlex Pre-AutoFix' -LogCallback $LogCallback
    }
    foreach ($fix in $Fixes) {
        & $log "Applying fix: $($fix.TitleEn)" 'INFO'
        switch ($fix.Id) {
            'StartStoppedServices' {
                foreach ($svcName in $fix.Targets) {
                    try {
                        Start-Service -Name $svcName -ErrorAction Stop
                        & $log "  Started service: $svcName" 'OK'
                    }
                    catch {
                        & $log "  Could not start $svcName : $($_.Exception.Message)" 'WARN'
                    }
                }
            }
            'CleanTemp' {
                Invoke-ClearTempCache -LogCallback $LogCallback
            }
            'ResetWinUpdate' {
                Invoke-ResetWindowsUpdate -LogCallback $LogCallback
            }
            'EnableDefender' {
                try {
                    Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop
                    & $log '  Windows Defender Real-Time Protection re-enabled.' 'OK'
                }
                catch {
                    & $log "  Could not re-enable Defender: $($_.Exception.Message)" 'WARN'
                }
            }
            'RepairDnsNet' {
                Invoke-NetFlushDNS -LogCallback $LogCallback | Out-Null
                Invoke-NetworkCommand -FilePath 'netsh.exe' -Arguments 'winsock reset' -LogCallback $LogCallback | Out-Null
            }
            'RepairSystemFiles' {
                Invoke-DismRestoreHealth -LogCallback $LogCallback | Out-Null
                Invoke-SfcScan -LogCallback $LogCallback | Out-Null
            }
        }
    }
    & $log '=== Guided Auto-Fix completed ===' 'OK'
}

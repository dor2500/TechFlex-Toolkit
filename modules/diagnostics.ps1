# diagnostics.ps1
# Deep Windows Diagnostics: BSOD/Minidump analysis, BugCheck/Kernel-Power/WHEA events,
# SMART disk health, Device Manager faults, stopped auto services, top processes, and pending reboot checks.

function Get-BugCheckDescription {
    param([string]$HexCode)
    $norm = ($HexCode -replace '^0x', '').ToUpper().PadLeft(8, '0')
    $map = @{
        '0000000A' = 'IRQL_NOT_LESS_OR_EQUAL (Driver/Memory access at invalid IRQL)'
        '0000001A' = 'MEMORY_MANAGEMENT (Faulty RAM, pagefile, or memory driver)'
        '0000001E' = 'KMODE_EXCEPTION_NOT_HANDLED (Kernel-mode driver exception)'
        '00000024' = 'NTFS_FILE_SYSTEM (Corrupted NTFS volume or failing disk)'
        '0000003B' = 'SYSTEM_SERVICE_EXCEPTION (GPU, AV, or system driver crash)'
        '00000050' = 'PAGE_FAULT_IN_NONPAGED_AREA (Bad RAM, AV software, or driver)'
        '0000007A' = 'KERNEL_DATA_INPAGE_ERROR (Disk/NVMe bad sector or cable/controller)'
        '0000007B' = 'INACCESSIBLE_BOOT_DEVICE (Storage controller/AHCI/RAID/boot BCD)'
        '0000007E' = 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED (Driver incompatibility)'
        '0000009F' = 'DRIVER_POWER_STATE_FAILURE (Driver hung during sleep/shutdown)'
        '000000D1' = 'DRIVER_IRQL_NOT_LESS_OR_EQUAL (Network/storage/third-party driver)'
        '000000EF' = 'CRITICAL_PROCESS_DIED (Core Windows process terminated; run SFC/DISM)'
        '00000101' = 'CLOCK_WATCHDOG_TIMEOUT (CPU overclock/voltage/thermal hang)'
        '00000116' = 'VIDEO_TDR_FAILURE (GPU driver hang/reset; update/DDU GPU driver)'
        '00000119' = 'VIDEO_SCHEDULER_INTERNAL_ERROR (GPU hardware or driver fault)'
        '00000124' = 'WHEA_UNCORRECTABLE_ERROR (Hardware fault: CPU, RAM, PCIe, or PSU)'
        '00000133' = 'DPC_WATCHDOG_VIOLATION (Storage/SSD firmware or driver hang)'
        '00000139' = 'KERNEL_SECURITY_CHECK_FAILURE (Corrupted kernel data / driver)'
        '00000154' = 'UNEXPECTED_STORE_EXCEPTION (SSD/NVMe failing or RAM corruption)'
        '000001D4' = 'UCMUCSI_LPM_TIMEOUT (USB-C / UCSI power driver hang)'
    }
    if ($map.ContainsKey($norm)) { return $map[$norm] }
    return "BugCheck 0x$norm"
}

function Invoke-DeepSystemDiagnostics {
    param([scriptblock]$LogCallback)

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log 'Starting Deep System & BSOD Diagnostics...' 'INFO'

    $alerts = [System.Collections.Generic.List[psobject]]::new()
    $crashes = [System.Collections.Generic.List[psobject]]::new()
    $hardware = [System.Collections.Generic.List[psobject]]::new()
    $processes = [System.Collections.Generic.List[psobject]]::new()
    $score = 100

    $diagState = @{ Penalty = 0 }

    $addAlert = {
        param([string]$Severity, [string]$Category, [string]$Title, [string]$Detail, [int]$Penalty = 0)
        $alerts.Add([PSCustomObject]@{
            Severity = $Severity
            Category = $Category
            Issue    = $Title
            Action   = $Detail
        })
        $diagState.Penalty += $Penalty
    }

    # 1. Minidump & MEMORY.DMP scan
    & $log 'Scanning Minidump & crash dump files...' 'INFO'
    $minidumpDir = Join-Path $env:SystemRoot 'Minidump'
    $dumpFiles = @()
    if (Test-Path -LiteralPath $minidumpDir) {
        $dumpFiles = @(Get-ChildItem -LiteralPath $minidumpDir -Filter '*.dmp' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    }
    $fullDump = Join-Path $env:SystemRoot 'MEMORY.DMP'
    $hasFullDump = Test-Path -LiteralPath $fullDump

    if ($dumpFiles.Count -gt 0) {
        $latest = $dumpFiles[0]
        & $addAlert 'CRITICAL' 'BSOD' "$($dumpFiles.Count) Minidump file(s) found (Latest: $($latest.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))" "Inspect BugCheck events below or analyze $($latest.Name) with WinDbg." 20
        foreach ($d in ($dumpFiles | Select-Object -First 8)) {
            $crashes.Add([PSCustomObject]@{
                Time    = $d.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
                Source  = 'Minidump'
                Code    = $d.Name
                Details = "Size: $([math]::Round($d.Length / 1KB, 0)) KB ($($d.FullName))"
            })
        }
    }
    elseif ($hasFullDump) {
        $fi = Get-Item -LiteralPath $fullDump -ErrorAction SilentlyContinue
        & $addAlert 'WARN' 'BSOD' "Kernel MEMORY.DMP exists ($($fi.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))" 'A full/kernel crash dump was recorded previously.' 10
    }

    # 2. Event Log: BugCheck (1001), Kernel-Power (41), WHEA-Logger, App Crashes (1000)
    & $log 'Querying Windows Event Logs (BugCheck, Kernel-Power 41, WHEA, AppError)...' 'INFO'
    $since30 = (Get-Date).AddDays(-30)
    $since14 = (Get-Date).AddDays(-14)

    try {
        $bugChecks = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since30 } -MaxEvents 10 -ErrorAction SilentlyContinue)
        if ($bugChecks.Count -eq 0) {
            $bugChecks = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1001; StartTime = $since30 } -MaxEvents 10 -ErrorAction SilentlyContinue | Where-Object { $_.Message -match 'bugcheck' })
        }
        foreach ($ev in $bugChecks) {
            $hex = 'Unknown'
            if ($ev.Message -match '0x[0-9a-fA-F]{1,8}') { $hex = $Matches[0] }
            $desc = Get-BugCheckDescription -HexCode $hex
            $crashes.Add([PSCustomObject]@{
                Time    = $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm')
                Source  = 'BugCheck 1001'
                Code    = $hex
                Details = $desc
            })
        }
        if ($bugChecks.Count -gt 0) {
            & $addAlert 'CRITICAL' 'BSOD' "$($bugChecks.Count) BSOD BugCheck event(s) in last 30 days" "Latest: $($crashes[0].Code) - $($crashes[0].Details)" 25
        }
    }
    catch { }

    try {
        $kp41 = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since30 } -MaxEvents 10 -ErrorAction SilentlyContinue)
        if ($kp41.Count -gt 0) {
            & $addAlert 'WARN' 'Power/Crash' "$($kp41.Count) unexpected shutdown(s) (Kernel-Power 41) in last 30 days" 'Check PSU, battery, thermal throttling, or driver hangs.' 12
            foreach ($ev in ($kp41 | Select-Object -First 5)) {
                $crashes.Add([PSCustomObject]@{
                    Time    = $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm')
                    Source  = 'Kernel-Power 41'
                    Code    = 'Unexpected Power Loss'
                    Details = 'System rebooted without cleanly shutting down first.'
                })
            }
        }
    }
    catch { }

    try {
        $whea = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = $since30 } -MaxEvents 10 -ErrorAction SilentlyContinue)
        if ($whea.Count -gt 0) {
            & $addAlert 'CRITICAL' 'Hardware' "$($whea.Count) WHEA hardware error(s) in last 30 days" 'Indicates CPU, RAM, PCIe/GPU, or NVMe hardware instability or overheating.' 25
            foreach ($ev in ($whea | Select-Object -First 5)) {
                $crashes.Add([PSCustomObject]@{
                    Time    = $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm')
                    Source  = 'WHEA-Logger'
                    Code    = "Event $($ev.Id)"
                    Details = ($ev.Message -split "`r?`n")[0]
                })
            }
        }
    }
    catch { }

    try {
        $appErrs = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000; StartTime = $since14 } -MaxEvents 15 -ErrorAction SilentlyContinue)
        if ($appErrs.Count -ge 5) {
            & $addAlert 'WARN' 'Software' "$($appErrs.Count) application crashes (Event 1000) in last 14 days" 'Review crashing executables below.' 8
        }
        foreach ($ev in ($appErrs | Select-Object -First 6)) {
            $appName = 'Application'
            if ($ev.Message -match 'Faulting application name:\s*([^\r\n,]+)') { $appName = $Matches[1].Trim() }
            $crashes.Add([PSCustomObject]@{
                Time    = $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm')
                Source  = 'AppCrash 1000'
                Code    = $appName
                Details = ($ev.Message -split "`r?`n")[0]
            })
        }
    }
    catch { }

    # 3. CPU & RAM Snapshot
    & $log 'Inspecting CPU, Memory, Disks SMART, and Device Manager...' 'INFO'
    $cpuLoad = 0
    $cpuName = 'Unknown CPU'
    $ramTotalGb = 0
    $ramUsedPct = 0
    try {
        $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cpu) {
            $cpuName = $cpu.Name.Trim()
            $cpuLoad = [int]$cpu.LoadPercentage
        }
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
        if ($os) {
            $ramTotalGb = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            $freeGb = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
            $ramUsedPct = [int][math]::Round((($ramTotalGb - $freeGb) / $ramTotalGb) * 100, 0)
        }
        $hardware.Add([PSCustomObject]@{
            Component = 'CPU'
            Name      = $cpuName
            Status    = "Load: $cpuLoad%"
            Details   = "$($cpu.NumberOfCores) Cores / $($cpu.NumberOfLogicalProcessors) Threads"
        })
        $hardware.Add([PSCustomObject]@{
            Component = 'Memory (RAM)'
            Name      = "$ramTotalGb GB Total"
            Status    = "Used: $ramUsedPct%"
            Details   = if ($ramUsedPct -ge 90) { 'High memory pressure!' } else { 'Normal' }
        })
        if ($ramUsedPct -ge 90) {
            & $addAlert 'WARN' 'Memory' "RAM usage is very high ($ramUsedPct%)" 'Check top memory-consuming processes below.' 10
        }
    }
    catch { }

    # 4. Physical Disks & Volumes (SMART / Free Space)
    $diskHealthSummary = 'Healthy'
    try {
        $pDisks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
        foreach ($d in $pDisks) {
            $rel = $null
            try { $rel = $d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue } catch { }
            $sizeGb = [math]::Round($d.Size / 1GB, 0)
            $tempStr = if ($rel -and $rel.Temperature) { "Temp: $($rel.Temperature)C" } else { '' }
            $wearStr = if ($rel -and $null -ne $rel.Wear) { "Wear: $($rel.Wear)%" } else { '' }
            $errStr = if ($rel -and ($rel.ReadErrorsTotal -gt 0 -or $rel.WriteErrorsTotal -gt 0)) { "R/W Errors: $($rel.ReadErrorsTotal)/$($rel.WriteErrorsTotal)" } else { '' }
            $det = (@($d.MediaType, $d.BusType, $tempStr, $wearStr, $errStr) | Where-Object { $_ }) -join ' | '

            $hardware.Add([PSCustomObject]@{
                Component = 'Physical Disk'
                Name      = "$($d.FriendlyName) ($sizeGb GB)"
                Status    = "$($d.HealthStatus) ($($d.OperationalStatus))"
                Details   = $det
            })

            if ($d.HealthStatus -ne 'Healthy') {
                $diskHealthSummary = $d.HealthStatus
                & $addAlert 'CRITICAL' 'Storage' "Disk '$($d.FriendlyName)' reports $($d.HealthStatus)" 'Back up data immediately and replace drive.' 30
            }
            if ($rel -and $rel.Temperature -ge 65) {
                & $addAlert 'WARN' 'Thermal' "Disk '$($d.FriendlyName)' temperature is $($rel.Temperature)C" 'Check case airflow or NVMe heatsink.' 10
            }
        }

        $vols = @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' -and $_.Size -gt 0 })
        foreach ($v in $vols) {
            $freePct = [math]::Round(($v.SizeRemaining / $v.Size) * 100, 1)
            $freeGb = [math]::Round($v.SizeRemaining / 1GB, 1)
            if ($freePct -lt 10) {
                & $addAlert 'WARN' 'Storage' "Drive $($v.DriveLetter): is critically low on space ($freePct% / $freeGb GB free)" 'Clean temporary files or expand partition.' 10
            }
        }
    }
    catch { }

    # 5. Device Manager Faults (ConfigManagerErrorCode != 0)
    $devFaults = 0
    try {
        $badDevs = @(Get-CimInstance -ClassName Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -ne 0 })
        $devFaults = $badDevs.Count
        foreach ($bd in ($badDevs | Select-Object -First 8)) {
            $hardware.Add([PSCustomObject]@{
                Component = 'Device Fault'
                Name      = $bd.Name
                Status    = "Error Code $($bd.ConfigManagerErrorCode)"
                Details   = $bd.PNPDeviceID
            })
        }
        if ($devFaults -gt 0) {
            & $addAlert 'WARN' 'Hardware' "$devFaults device(s) have Device Manager errors" 'Open Device Manager and reinstall or update flagged drivers.' 12
        }
    }
    catch { }

    # 6. Stopped Automatic Services & Pending Reboot
    $stoppedAutoCount = 0
    try {
        $ignoreServices = @('MapsBroker', 'sppsvc', 'WbioSrvc', 'BITS', 'wuauserv', 'TrustedInstaller', 'edgeupdate', 'GoogleUpdaterService*', 'gupdate', 'RemoteRegistry', 'DoSvc')
        $stoppedAuto = @(Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue | Where-Object {
            $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' -and ($ignoreServices -notcontains $_.Name)
        })
        $stoppedAutoCount = $stoppedAuto.Count
        if ($stoppedAutoCount -gt 0) {
            $names = ($stoppedAuto | Select-Object -First 5 -ExpandProperty Name) -join ', '
            & $addAlert 'WARN' 'Services' "$stoppedAutoCount automatic service(s) are stopped" "Stopped: $names" 8
        }
    }
    catch { }

    $rebootPending = $false
    try {
        $sm = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name 'PendingFileRenameOperations' -ErrorAction SilentlyContinue
        $hasRename = ($sm -and $sm.PendingFileRenameOperations -and @($sm.PendingFileRenameOperations).Count -gt 0)
        if ($hasRename -or
            (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
            (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')) {
            $rebootPending = $true
            & $addAlert 'WARN' 'Windows' 'System restart is pending (Updates / Servicing / FileRename)' 'Reboot the PC to complete pending OS/driver changes.' 5
        }
    }
    catch { }

    # 6b. Security Posture: SMBv1 & Secure Boot
    try {
        if (Get-Command Get-SmbServerConfiguration -ErrorAction SilentlyContinue) {
            $smb = Get-SmbServerConfiguration -ErrorAction SilentlyContinue
            if ($smb -and $smb.EnableSMB1Protocol) {
                & $addAlert 'WARN' 'Security' 'Legacy SMBv1 protocol is ENABLED' 'Disable SMBv1 via Disable-WindowsOptionalFeature -FeatureName SMB1Protocol for ransomware defense.' 8
            }
        }
        if (Get-Command Confirm-SecureBootUEFI -ErrorAction SilentlyContinue) {
            try {
                if (-not (Confirm-SecureBootUEFI -ErrorAction Stop)) {
                    & $addAlert 'INFO' 'Security' 'UEFI Secure Boot is disabled' 'Enable Secure Boot in UEFI firmware for stronger boot integrity.' 0
                }
            }
            catch { }
        }
    }
    catch { }

    # 6c. Pagefile Exhaustion & Suspicious Scheduled Tasks
    try {
        foreach ($pf in @(Get-CimInstance -ClassName Win32_PageFileUsage -ErrorAction SilentlyContinue)) {
            if ($pf.AllocatedBaseSize -gt 0) {
                $pfPct = [math]::Round(($pf.CurrentUsage / $pf.AllocatedBaseSize) * 100, 0)
                if ($pfPct -ge 85) {
                    & $addAlert 'WARN' 'Memory' "Pagefile usage critical ($pfPct% of $($pf.AllocatedBaseSize) MB)" 'Increase pagefile or close memory-leaking processes.' 10
                }
            }
        }
        if (Get-Command Get-ScheduledTask -ErrorAction SilentlyContinue) {
            $suspTasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
                $_.State -ne 'Disabled' -and ($_.Actions | Where-Object { $_.Execute -match '\\Temp\\|\\Users\\Public\\' })
            })
            if ($suspTasks.Count -gt 0) {
                $tNames = ($suspTasks | Select-Object -First 3 -ExpandProperty TaskName) -join ', '
                & $addAlert 'WARN' 'Security' "$($suspTasks.Count) scheduled task(s) run from Temp/Public ($tNames)" 'Inspect Autoruns or Task Scheduler for unwanted persistence.' 8
            }
        }
    }
    catch { }

    # 7. Top Resource-Consuming Processes
    & $log 'Collecting top processes by Memory & CPU...' 'INFO'
    try {
        $procs = @(Get-Process -ErrorAction SilentlyContinue | Sort-Object WorkingSet64 -Descending | Select-Object -First 10)
        foreach ($p in $procs) {
            $ramMb = [math]::Round($p.WorkingSet64 / 1MB, 1)
            $cpuSec = if ($null -ne $p.CPU) { [math]::Round($p.CPU, 1) } else { 0 }
            $processes.Add([PSCustomObject]@{
                Name     = $p.ProcessName
                PID      = $p.Id
                MemoryMB = "$ramMb MB"
                CPUTimeS = "${cpuSec}s"
                Threads  = $p.Threads.Count
            })
        }
    }
    catch { }

    if ($alerts.Count -eq 0) {
        & $addAlert 'OK' 'System' 'No critical BSOD, hardware, or storage faults detected' 'All monitored diagnostics passed cleanly.' 0
    }

    $finalScore = [math]::Max(0, [math]::Min(100, (100 - $diagState.Penalty)))
    $verdict = if ($finalScore -ge 85) { 'HEALTHY' } elseif ($finalScore -ge 60) { 'WARNING' } else { 'CRITICAL' }

    & $log "Deep Diagnostics completed: Score $finalScore/100 ($verdict), $($crashes.Count) crash records, $devFaults device faults." $(if ($verdict -eq 'HEALTHY') { 'OK' } elseif ($verdict -eq 'WARNING') { 'WARN' } else { 'ERR' })

    return [PSCustomObject]@{
        Score          = $finalScore
        Verdict        = $verdict
        DumpCount      = $dumpFiles.Count
        BugCheckCount  = @($crashes | Where-Object { $_.Source -eq 'BugCheck 1001' }).Count
        KP41Count      = @($crashes | Where-Object { $_.Source -eq 'Kernel-Power 41' }).Count
        DiskStatus     = $diskHealthSummary
        DeviceFaults   = $devFaults
        CpuLoadPct     = $cpuLoad
        RamUsedPct     = $ramUsedPct
        RamTotalGb     = $ramTotalGb
        StoppedAutoSvc = $stoppedAutoCount
        RebootPending  = $rebootPending
        Alerts         = @($alerts)
        Crashes        = @($crashes)
        Hardware       = @($hardware)
        Processes      = @($processes)
    }
}

function Export-DiagnosticsReport {
    param(
        [Parameter(Mandatory)][psobject]$Report,
        [Parameter(Mandatory)][string]$OutPath
    )
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("============================================================")
    [void]$sb.AppendLine("TechFlex Toolkit - Deep System & BSOD Diagnostics Report")
    [void]$sb.AppendLine("Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') | Host: $env:COMPUTERNAME")
    [void]$sb.AppendLine("Health Score: $($Report.Score)/100 ($($Report.Verdict))")
    [void]$sb.AppendLine("============================================================")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("[ALERTS & RECOMMENDATIONS]")
    foreach ($a in $Report.Alerts) {
        [void]$sb.AppendLine("  [$($a.Severity)] [$($a.Category)] $($a.Issue) -> $($a.Action)")
    }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("[BSOD / CRASHES / EVENT LOGS]")
    if ($Report.Crashes.Count -eq 0) { [void]$sb.AppendLine("  None detected.") }
    foreach ($c in $Report.Crashes) {
        [void]$sb.AppendLine("  $($c.Time) | $($c.Source) | $($c.Code) | $($c.Details)")
    }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("[HARDWARE & STORAGE]")
    foreach ($h in $Report.Hardware) {
        [void]$sb.AppendLine("  [$($h.Component)] $($h.Name) | $($h.Status) | $($h.Details)")
    }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("[TOP PROCESSES]")
    foreach ($p in $Report.Processes) {
        [void]$sb.AppendLine("  $($p.Name) (PID $($p.PID)) | RAM: $($p.MemoryMB) | CPU: $($p.CPUTimeS) | Threads: $($p.Threads)")
    }
    [System.IO.File]::WriteAllText($OutPath, $sb.ToString(), [System.Text.UTF8Encoding]::new($true))
    return $OutPath
}

function Export-DiagnosticsHtmlReport {
    param(
        [Parameter(Mandatory)][psobject]$Report,
        [Parameter(Mandatory)][string]$OutHtmlPath,
        [string]$AiSummary = ''
    )
    $scoreColor = if ($Report.Score -ge 85) { '#4ADE80' } elseif ($Report.Score -ge 60) { '#FBBF24' } else { '#F87171' }
    $alertRows = ($Report.Alerts | ForEach-Object {
        $c = switch ($_.Severity) { 'CRITICAL' { '#F87171' } 'WARN' { '#FBBF24' } default { '#4ADE80' } }
        "<tr><td style='color:$c;font-weight:bold'>$([System.Net.WebUtility]::HtmlEncode($_.Severity))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Category))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Issue))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Action))</td></tr>"
    }) -join "`n"
    $crashRows = ($Report.Crashes | ForEach-Object {
        "<tr><td>$([System.Net.WebUtility]::HtmlEncode($_.Time))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Source))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Code))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Details))</td></tr>"
    }) -join "`n"
    $hwRows = ($Report.Hardware | ForEach-Object {
        "<tr><td>$([System.Net.WebUtility]::HtmlEncode($_.Component))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Name))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Status))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.Details))</td></tr>"
    }) -join "`n"
    $aiBlock = if ($AiSummary) { "<div class='card'><h3>AI Diagnostic Agent Summary</h3><pre>$([System.Net.WebUtility]::HtmlEncode($AiSummary))</pre></div>" } else { '' }

    $html = @"
<!DOCTYPE html>
<html lang="en">
<head><meta charset="utf-8"><title>TechFlex Diagnostics - $env:COMPUTERNAME</title>
<style>
body{font-family:'Segoe UI',sans-serif;background:#0F172A;color:#F8FAFC;margin:28px;line-height:1.5}
.hdr{display:flex;justify-content:space-between;align-items:center;background:#1E293B;padding:20px 24px;border-radius:12px;border:1px solid #334155}
.score{font-size:36px;font-weight:800;color:$scoreColor}
.card{background:#1E293B;border:1px solid #334155;border-radius:10px;padding:16px 20px;margin-top:18px}
table{width:100%;border-collapse:collapse;margin-top:8px;font-size:13px}
th,td{border-bottom:1px solid #334155;padding:8px 10px;text-align:left}
th{color:#38BDF8;font-weight:600}
pre{white-space:pre-wrap;color:#CBD5E1;font-family:Consolas,monospace;font-size:12.5px}
</style></head>
<body>
<div class="hdr">
  <div><h1 style="margin:0;color:#38BDF8">TechFlex Toolkit — System Diagnostics Report</h1><div style="color:#94A3B8">Host: $env:COMPUTERNAME | Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')</div></div>
  <div class="score">$($Report.Score)/100 <span style="font-size:14px">($($Report.Verdict))</span></div>
</div>
$aiBlock
<div class="card"><h3>Alerts &amp; Recommendations</h3><table><tr><th>Severity</th><th>Category</th><th>Issue</th><th>Recommended Action</th></tr>$alertRows</table></div>
<div class="card"><h3>BSOD &amp; Crash Events</h3><table><tr><th>Time</th><th>Source</th><th>Code</th><th>Details</th></tr>$crashRows</table></div>
<div class="card"><h3>Hardware, Storage &amp; SMART</h3><table><tr><th>Component</th><th>Name</th><th>Status</th><th>Details</th></tr>$hwRows</table></div>
</body></html>
"@
    [System.IO.File]::WriteAllText($OutHtmlPath, $html, [System.Text.UTF8Encoding]::new($false))
    return $OutHtmlPath
}

function Get-TopRecentEventErrors {
    $since = (Get-Date).AddHours(-24)
    $all = @()
    foreach ($logName in @('System', 'Application')) {
        try {
            $evs = Get-WinEvent -FilterHashtable @{ LogName = $logName; Level = 1, 2; StartTime = $since } -MaxEvents 200 -ErrorAction SilentlyContinue
            if ($evs) { $all += $evs }
        } catch { }
    }
    return @($all | Group-Object { "$($_.LogName) | $($_.ProviderName) | ID $($_.Id)" } | Sort-Object Count -Descending | Select-Object -First 15 @{N='Count';E={$_.Count}}, @{N='Source';E={$_.Name}})
}

function Get-DomainEntraJoinStatus {
    $raw = (& dsregcmd.exe /status 2>$null) | Out-String
    $res = [ordered]@{ DomainJoined = 'Unknown'; AzureAdJoined = 'Unknown'; TenantName = 'N/A' }
    if ($raw -match 'DomainJoined\s*:\s*(\S+)') { $res.DomainJoined = $Matches[1] }
    if ($raw -match 'AzureAdJoined\s*:\s*(\S+)') { $res.AzureAdJoined = $Matches[1] }
    if ($raw -match 'TenantName\s*:\s*(.+)') { $res.TenantName = $Matches[1].Trim() }
    return [PSCustomObject]$res
}

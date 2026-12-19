# ai_agent.ps1
# AI Diagnostic Agent with persistent learning memory (./AiMemory/) + optional Gemini API reasoning.
# Works 100% offline via correlation & historical trend analysis, and optionally enhances with Gemini when online.

function Get-AiMemoryPaths {
    param([Parameter(Mandatory)][string]$AppRoot)
    $dir = Join-Path $AppRoot 'AiMemory'
    try {
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop | Out-Null
        }
        $probe = Join-Path $dir '.write_test'
        [System.IO.File]::WriteAllText($probe, 'ok')
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
    }
    catch {
        $dir = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\AiMemory'
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force -ErrorAction SilentlyContinue | Out-Null
        }
    }
    return [PSCustomObject]@{
        Dir       = $dir
        History   = Join-Path $dir 'history.json'
        Knowledge = Join-Path $dir 'knowledge.json'
        Config    = Join-Path $dir 'config.json'
    }
}

function Read-JsonArraySafe {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return @() }
    try {
        $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($raw)) { return @() }
        $parsed = $raw | ConvertFrom-Json
        if ($null -eq $parsed) { return @() }
        return @($parsed)
    }
    catch {
        return @()
    }
}

function Save-JsonSafe {
    param([string]$Path, $Data)
    $json = $Data | ConvertTo-Json -Depth 6
    [System.IO.File]::WriteAllText($Path, $json, [System.Text.UTF8Encoding]::new($false))
}

function Get-DiagnosticSignature {
    param([Parameter(Mandatory)][psobject]$Report)
    $codes = @($Report.Crashes | Where-Object { $_.Source -eq 'BugCheck 1001' } | Select-Object -ExpandProperty Code -Unique)
    $cats = @($Report.Alerts | Where-Object { $_.Severity -in @('CRITICAL', 'WARN') } | Select-Object -ExpandProperty Category -Unique)
    return [PSCustomObject]@{
        Timestamp    = (Get-Date).ToString('o')
        ComputerName = $env:COMPUTERNAME
        Score        = $Report.Score
        Verdict      = $Report.Verdict
        DumpCount    = $Report.DumpCount
        BugCheckCount = $Report.BugCheckCount
        KP41Count    = $Report.KP41Count
        DeviceFaults = $Report.DeviceFaults
        RamUsedPct   = $Report.RamUsedPct
        CpuLoadPct   = $Report.CpuLoadPct
        BugCheckCodes = $codes
        AlertCategories = $cats
    }
}

function Save-DiagnosticHistory {
    param(
        [Parameter(Mandatory)][string]$AppRoot,
        [Parameter(Mandatory)][psobject]$Report
    )
    $paths = Get-AiMemoryPaths -AppRoot $AppRoot
    $history = [System.Collections.Generic.List[psobject]]::new()
    foreach ($item in (Read-JsonArraySafe -Path $paths.History)) {
        $history.Add($item)
    }
    $sig = Get-DiagnosticSignature -Report $Report
    $history.Add($sig)
    # Keep last 50 snapshots
    if ($history.Count -gt 50) {
        $history = [System.Collections.Generic.List[psobject]]::new(@($history | Select-Object -Last 50))
    }
    Save-JsonSafe -Path $paths.History -Data $history.ToArray()
    return $sig
}

function Register-LearnedFix {
    param(
        [Parameter(Mandatory)][string]$AppRoot,
        [Parameter(Mandatory)][string]$PatternKey,
        [Parameter(Mandatory)][string]$FixNote
    )
    $paths = Get-AiMemoryPaths -AppRoot $AppRoot
    $kb = [System.Collections.Generic.List[psobject]]::new()
    foreach ($item in (Read-JsonArraySafe -Path $paths.Knowledge)) {
        $kb.Add($item)
    }

    $existing = $kb | Where-Object { $_.PatternKey -eq $PatternKey -and $_.FixNote -eq $FixNote } | Select-Object -First 1
    if ($existing) {
        $existing.SuccessCount = [int]$existing.SuccessCount + 1
        $existing.LastUsed = (Get-Date).ToString('o')
    }
    else {
        $kb.Add([PSCustomObject]@{
            PatternKey   = $PatternKey
            FixNote      = $FixNote
            SuccessCount = 1
            LastUsed     = (Get-Date).ToString('o')
        })
    }
    Save-JsonSafe -Path $paths.Knowledge -Data $kb.ToArray()
}

function Invoke-GeminiAiAnalysis {
    param(
        [Parameter(Mandatory)][string]$ApiKey,
        [Parameter(Mandatory)][string]$PromptText
    )
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    # The key goes in a header, so it never shows up in a URL, a proxy log or an error message.
    $uri = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent'
    $body = @{
        contents = @(
            @{
                parts = @(
                    @{ text = $PromptText }
                )
            }
        )
    } | ConvertTo-Json -Depth 5

    $resp = Invoke-RestMethod -Uri $uri -Method Post -Headers @{ 'x-goog-api-key' = $ApiKey } -ContentType 'application/json; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 20
    if ($resp.candidates -and $resp.candidates[0].content.parts[0].text) {
        return $resp.candidates[0].content.parts[0].text.Trim()
    }
    return ''
}

function Invoke-AiDiagnosticAgent {
    param(
        [Parameter(Mandatory)][string]$AppRoot,
        [Parameter(Mandatory)][psobject]$Report,
        [ValidateSet('en', 'he')][string]$Lang = 'en',
        [string]$GeminiApiKey = '',
        [bool]$SaveToHistory = $true,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log 'AI Agent analyzing telemetry, correlations, and historical memory...' 'INFO'

    $paths = Get-AiMemoryPaths -AppRoot $AppRoot
    $allHistory = @(Read-JsonArraySafe -Path $paths.History)
    $kb = @(Read-JsonArraySafe -Path $paths.Knowledge)

    # Filter prior scans for this computer (before saving current)
    $hostHistory = @($allHistory | Where-Object { $_.ComputerName -eq $env:COMPUTERNAME })
    $prev = if ($hostHistory.Count -gt 0) { $hostHistory[-1] } else { $null }

    if ($SaveToHistory) {
        Save-DiagnosticHistory -AppRoot $AppRoot -Report $Report | Out-Null
    }

    $findings = [System.Collections.Generic.List[string]]::new()
    $patternKey = 'GENERAL_HEALTH'

    # 1. Cross-signal Correlation Engine (Offline AI)
    $hasBsod = ($Report.BugCheckCount -gt 0 -or $Report.DumpCount -gt 0)
    $hasKP41 = ($Report.KP41Count -gt 0)
    $hasWhea = (@($Report.Crashes | Where-Object { $_.Source -eq 'WHEA-Logger' }).Count -gt 0)
    $hasDevFault = ($Report.DeviceFaults -gt 0)
    $codes = @($Report.Crashes | Where-Object { $_.Source -eq 'BugCheck 1001' } | Select-Object -ExpandProperty Code -Unique)

    if ($hasWhea -and $hasKP41) {
        $patternKey = 'WHEA_POWER_HARDWARE'
        if ($Lang -eq 'he') {
            $findings.Add('[מתאם חומרה] שילוב של שגיאות WHEA + Kernel-Power 41 מצביע בסבירות גבוהה על אי-יציבות חשמל/ספק כוח, התחממות מעבד או זיכרון RAM תקול.')
        } else {
            $findings.Add('[Hardware Correlation] WHEA hardware errors + Kernel-Power 41 strongly indicate PSU instability, CPU overheating, or faulty RAM.')
        }
    }
    elseif ($hasBsod -and ($codes -contains '0x00000116' -or $codes -contains '0x00000119')) {
        $patternKey = 'GPU_TDR_0x116'
        if ($Lang -eq 'he') {
            $findings.Add('[אבחון BSOD] קוד 0x116/0x119 מצביע על קריסת דרייבר תצוגה (GPU TDR). מומלץ לבצע הסרה נקייה עם DDU ולהתקין דרייבר יציב.')
        } else {
            $findings.Add('[BSOD Root Cause] Stop code 0x116/0x119 indicates a GPU driver TDR hang. Run DDU in Safe Mode and clean-install the GPU driver.')
        }
    }
    elseif ($hasBsod -and ($codes -contains '0x0000001A' -or $codes -contains '0x00000050')) {
        $patternKey = 'MEMORY_0x1A_0x50'
        if ($Lang -eq 'he') {
            $findings.Add('[אבחון זיכרון] קוד 0x1A/0x50 מצביע על תקלת זיכרון RAM או קובץ Pagefile. הרץ Windows Memory Diagnostic / MemTest86.')
        } else {
            $findings.Add('[Memory Correlation] Stop code 0x1A/0x50 points to RAM corruption or pagefile fault. Run Windows Memory Diagnostic or MemTest86.')
        }
    }
    elseif ($hasBsod -and $hasDevFault) {
        $patternKey = 'DRIVER_DEVICE_FAULT'
        if ($Lang -eq 'he') {
            $findings.Add('[מתאם דרייברים] זוהה גם BSOD וגם שגיאת מנהל התקנים — סביר שדרייבר תקול גורם לקריסות.')
        } else {
            $findings.Add('[Driver Correlation] Both BSOD events and Device Manager faults detected — a faulty device driver is the likely trigger.')
        }
    }
    elseif ($Report.Score -ge 85) {
        if ($Lang -eq 'he') {
            $findings.Add('[מצב תקין] לא זוהו מתאמי תקלה קריטיים בחומרה, באחסון או בקריסות מערכת.')
        } else {
            $findings.Add('[System Healthy] No critical hardware, storage, or BSOD crash correlations detected.')
        }
    }

    # 2. Historical Learning & Trend Comparison
    if ($prev) {
        $scoreDelta = [int]$Report.Score - [int]$prev.Score
        $ramDelta = [int]$Report.RamUsedPct - [int]$prev.RamUsedPct
        $repeatCount = @($hostHistory | Where-Object { $_.BugCheckCount -gt 0 }).Count

        if ($repeatCount -ge 2 -and $Report.BugCheckCount -gt 0) {
            if ($Lang -eq 'he') {
                $findings.Add("[למידה מההיסטוריה] תקלת BSOD חוזרת ($repeatCount סריקות קודמות עם קריסות במחשב זה). יש לשקול בדיקת חומרה מעמיקה או איפוס דרייברים.")
            } else {
                $findings.Add("[Historical Pattern] Recurring BSOD detected across $repeatCount previous scans on this PC. Escalate to hardware/driver isolation.")
            }
        }
        if ($scoreDelta -lt -10) {
            if ($Lang -eq 'he') {
                $findings.Add("[מגמה] ציון הבריאות ירד מ-$($prev.Score) ל-$($Report.Score) מאז הסריקה הקודמת.")
            } else {
                $findings.Add("[Trend Alert] Health score dropped from $($prev.Score) to $($Report.Score) since the last scan.")
            }
        }
        elseif ($scoreDelta -gt 10) {
            if ($Lang -eq 'he') {
                $findings.Add("[שיפור] ציון הבריאות עלה מ-$($prev.Score) ל-$($Report.Score) — נראה שהתיקונים האחרונים עזרו.")
            } else {
                $findings.Add("[Improvement] Health score improved from $($prev.Score) to $($Report.Score) since the last scan.")
            }
        }
        if ($ramDelta -ge 20) {
            if ($Lang -eq 'he') {
                $findings.Add("[זיכרון] צריכת ה-RAM עלתה ב-$ramDelta% מאז הסריקה הקודמת ($($prev.RamUsedPct)% -> $($Report.RamUsedPct)%).")
            } else {
                $findings.Add("[Memory Trend] RAM usage increased by +$ramDelta% since last scan ($($prev.RamUsedPct)% -> $($Report.RamUsedPct)%).")
            }
        }
    }
    else {
        if ($Lang -eq 'he') {
            $findings.Add("[בסיס למידה] זוהי הסריקה הראשונה שנשמרה למחשב זה. הסוכן ילמד מגמות ותקלות חוזרות בסריקות הבאות.")
        } else {
            $findings.Add("[Baseline Saved] First diagnostic snapshot saved for this PC. Future scans will track trends and recurring faults.")
        }
    }

    # 3. Learned Fixes from Knowledge Base
    $learned = @($kb | Where-Object { $_.PatternKey -eq $patternKey } | Sort-Object SuccessCount -Descending | Select-Object -First 2)
    if ($learned.Count -gt 0) {
        $best = $learned[0]
        if ($Lang -eq 'he') {
            $findings.Add("[פתרון שנלמד מהעבר (הצליח $($best.SuccessCount) פעמים)] $($best.FixNote)")
        } else {
            $findings.Add("[Learned Past Fix (Worked $($best.SuccessCount)x)] $($best.FixNote)")
        }
    }

    # 4. Optional Cloud Gemini Enhancement
    $mode = 'Offline AI + Learning Memory'
    if (-not [string]::IsNullOrWhiteSpace($GeminiApiKey)) {
        try {
            & $log 'Querying Gemini AI for deep root-cause synthesis...' 'INFO'
            $langName = if ($Lang -eq 'he') { 'Hebrew' } else { 'English' }
            $summaryJson = ($Report | Select-Object Score, Verdict, DumpCount, BugCheckCount, KP41Count, DiskStatus, DeviceFaults, CpuLoadPct, RamUsedPct, Alerts, Crashes | ConvertTo-Json -Depth 4)
            $prompt = "You are a Senior Windows Systems Engineer AI. Analyze this anonymized Windows diagnostic snapshot and provide a concise 3-bullet root-cause & action plan in $langName. Snapshot: $summaryJson"
            $cloudText = Invoke-GeminiAiAnalysis -ApiKey $GeminiApiKey -PromptText $prompt
            if ($cloudText) {
                $findings.Add("[Gemini AI] $cloudText")
                $mode = 'Gemini Cloud AI + Learning Memory'
            }
        }
        catch {
            & $log "Gemini API unavailable ($($_.Exception.Message)); using Offline AI engine." 'WARN'
        }
    }

    $summaryText = $findings -join "`n"
    & $log "AI Agent analysis complete ($mode)." 'OK'

    return [PSCustomObject]@{
        Mode         = $mode
        PatternKey   = $patternKey
        HistoryCount = ($hostHistory.Count + $(if ($SaveToHistory) { 1 } else { 0 }))
        SummaryText  = $summaryText
    }
}

function Invoke-LocalAiSymptomCheck {
    param(
        [Parameter(Mandatory)][string]$AppRoot,
        [string]$UserPrompt = '',
        [ValidateSet('en', 'he')][string]$Lang = 'en',
        [string]$GeminiApiKey = '',
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $q = if ($UserPrompt) { $UserPrompt.Trim() } else { '' }
    & $log "AI Agent (Offline Mode) analyzing request: '$q'" 'INFO'

    # Detect user intent locally (zero API required)
    $isSlow    = ($q -match 'לאט|איטי|זוחל|נתקע|תקוע|כבד|עמוס|ביצועים|slow|lag|freeze|sluggish|hang|choppy|performance|cpu|ram|memory')
    $isNet     = ($q -match 'רשת|אינטרנט|וויפי|wifi|פינג|dns|מנותק|network|internet|ping|disconnect')
    $isDisk    = ($q -match 'דיסק|אחסון|מלא|מקום|ssd|nvme|hdd|disk|storage|space|full|smart')
    $isBsod    = ($q -match 'כחול|קריסה|קורס|מאתחל|bsod|blue|crash|dump|whea|reboot')

    # Always run full deep system diagnostics as the foundation
    $rep = Invoke-DeepSystemDiagnostics -LogCallback $LogCallback
    $extraFindings = [System.Collections.Generic.List[string]]::new()
    $patternKey = 'SYMPTOM_GENERAL'

    if ($isSlow -or (-not $isNet -and -not $isDisk -and -not $isBsod)) {
        $patternKey = 'SYMPTOM_SLOW_PC'
        & $log 'Running deep Slow-PC bottleneck checks (Power Plan, Startup Bloat, Disk/Temp, Top CPU/RAM)...' 'INFO'

        # 1. Active Power Plan check
        try {
            $schemeOut = (& powercfg.exe /getactivescheme 2>$null) | Out-String
            if ($schemeOut -match 'a1841308-3541-4fab-bc81-f71556f20b4a' -or $schemeOut -match 'Power saver|חיסכון בחשמל') {
                if ($Lang -eq 'he') {
                    $extraFindings.Add('[צוואר בקבוק - תוכנית חשמל] המחשב מוגדר על "חיסכון בחשמל" (Power Saver) שמגביל את מהירות המעבד! מומלץ להעביר ל-Balanced או High Performance.')
                } else {
                    $extraFindings.Add('[Bottleneck - Power Plan] PC is set to "Power Saver" mode, throttling CPU speed! Switch to Balanced or High Performance.')
                }
            }
        }
        catch { }

        # 2. Startup Programs Count
        try {
            $startupItems = @(Get-CimInstance -ClassName Win32_StartupCommand -ErrorAction SilentlyContinue)
            if ($startupItems.Count -ge 10) {
                if ($Lang -eq 'he') {
                    $extraFindings.Add("[האטה בעלייה] זוהו $($startupItems.Count) תוכנות שעולות אוטומטית עם Windows. מומלץ לבטל תוכנות מיותרות ב-Task Manager -> Startup או Autoruns.")
                } else {
                    $extraFindings.Add("[Startup Bloat] $($startupItems.Count) startup programs detected. Disable unnecessary items in Task Manager -> Startup or Autoruns.")
                }
            }
        }
        catch { }

        # 3. CPU / RAM / Top Process Bottleneck
        if ($rep.CpuLoadPct -ge 80 -and $rep.Processes.Count -gt 0) {
            $top = $rep.Processes[0]
            if ($Lang -eq 'he') {
                $extraFindings.Add("[עומס מעבד] עומס CPU גבוה ($($rep.CpuLoadPct)%). התהליך הכבד ביותר כרגע: $($top.Name) ($($top.MemoryMB), זמן מעבד $($top.CPUTimeS)).")
            } else {
                $extraFindings.Add("[High CPU] CPU load is $($rep.CpuLoadPct)%. Heaviest process: $($top.Name) ($($top.MemoryMB), CPU $($top.CPUTimeS)).")
            }
        }
        if ($rep.RamUsedPct -ge 80 -and $rep.Processes.Count -gt 0) {
            $top = $rep.Processes[0]
            if ($Lang -eq 'he') {
                $extraFindings.Add("[עומס זיכרון] צריכת RAM גבוהה ($($rep.RamUsedPct)% מתוך $($rep.RamTotalGb)GB). צרכן מוביל: $($top.Name) ($($top.MemoryMB)).")
            } else {
                $extraFindings.Add("[Memory Pressure] RAM is $($rep.RamUsedPct)% full ($($rep.RamTotalGb)GB). Top consumer: $($top.Name) ($($top.MemoryMB)).")
            }
        }

        # 4. Temp bloat check
        try {
            $tempBytes = 0
            foreach ($t in @($env:TEMP, (Join-Path $env:SystemRoot 'Temp')) | Select-Object -Unique) {
                if (Test-Path -LiteralPath $t) {
                    $sum = (Get-ChildItem -LiteralPath $t -File -Recurse -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
                    if ($sum) { $tempBytes += $sum }
                }
            }
            $tempMb = [math]::Round($tempBytes / 1MB, 0)
            if ($tempMb -ge 150) {
                if ($Lang -eq 'he') {
                    $extraFindings.Add("[קבצים זמניים] הצטברו $tempMb MB של קבצים זמניים — מומלץ ללחוץ 'סרוק ותקן באישור' או 'ניקוי קבצים זמניים'.")
                } else {
                    $extraFindings.Add("[Temp Bloat] $tempMb MB of temporary files found — run 'Scan & Auto-Fix' or 'Clear Temp Cache'.")
                }
            }
        }
        catch { }

        if ($extraFindings.Count -eq 0) {
            if ($Lang -eq 'he') {
                $extraFindings.Add("[בדיקת איטיות] CPU ($($rep.CpuLoadPct)%) ו-RAM ($($rep.RamUsedPct)%) תקינים כרגע. בדוק עדכוני Windows, טמפרטורות ב-HWiNFO, או הרץ WizTree לאיתור קבצים גדולים.")
            } else {
                $extraFindings.Add("[Slow-PC Check] CPU ($($rep.CpuLoadPct)%) and RAM ($($rep.RamUsedPct)%) look normal right now. Check thermals in HWiNFO or disk usage with WizTree.")
            }
        }
    }

    if ($isNet) {
        $patternKey = 'SYMPTOM_NETWORK'
        & $log 'Running AI Network & DNS diagnostics...' 'INFO'
        $dnsOk = $false
        try { [System.Net.Dns]::GetHostAddresses('www.microsoft.com') | Out-Null; $dnsOk = $true } catch { }
        $pingOk = $false
        try { $pingOk = ([System.Net.NetworkInformation.Ping]::new().Send('1.1.1.1', 1200).Status -eq 'Success') } catch { }

        if ($Lang -eq 'he') {
            $extraFindings.Add("[בדיקת רשת] Ping ל-1.1.1.1: $(if ($pingOk) {'תקין'} else {'נכשל'}) | פענוח DNS: $(if ($dnsOk) {'תקין'} else {'נכשל - הרץ Flush DNS / איפוס רשת'}).")
        } else {
            $extraFindings.Add("[Network Check] Ping 1.1.1.1: $(if ($pingOk) {'OK'} else {'FAILED'}) | DNS Resolution: $(if ($dnsOk) {'OK'} else {'FAILED - run Flush DNS / Full Reset'}).")
        }
    }

    # Run core AI Agent (history + correlations + learned fixes, no API needed)
    $baseAi = Invoke-AiDiagnosticAgent -AppRoot $AppRoot -Report $rep -Lang $Lang -GeminiApiKey $GeminiApiKey -SaveToHistory $true -LogCallback $LogCallback

    $combined = @($extraFindings) + @($baseAi.SummaryText)
    return [PSCustomObject]@{
        Report   = $rep
        AiResult = [PSCustomObject]@{
            Mode         = $baseAi.Mode
            PatternKey   = if ($patternKey -ne 'SYMPTOM_GENERAL') { $patternKey } else { $baseAi.PatternKey }
            HistoryCount = $baseAi.HistoryCount
            SummaryText  = ($combined -join "`n")
        }
    }
}

# ai_agent.ps1
# AI Diagnostic Agent with persistent learning memory (./AiMemory/) + optional Gemini API reasoning.
# Works 100% offline via correlation & historical trend analysis, and optionally enhances with Gemini when online.

function Get-AiMemoryPaths {
    param([Parameter(Mandatory)][string]$AppRoot)
    $dir = Join-Path $AppRoot 'AiMemory'
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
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
    $uri = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$ApiKey"
    $body = @{
        contents = @(
            @{
                parts = @(
                    @{ text = $PromptText }
                )
            }
        )
    } | ConvertTo-Json -Depth 5

    $resp = Invoke-RestMethod -Uri $uri -Method Post -ContentType 'application/json; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 20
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

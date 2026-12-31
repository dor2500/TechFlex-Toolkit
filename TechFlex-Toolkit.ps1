# TechFlex-Toolkit.ps1
# Production-ready IT Technician Toolkit (PowerShell 5.1+ / WPF Dark Mode / Bilingual HE-RTL & EN-LTR)

param(
    [switch]$SkipElevation,
    [ValidatePattern('^[a-zA-Z\-]{0,8}$')]
    [string]$InitialLanguage = '',
    # Headless mode (#39): -Pro id[,id] [-ProArgs "Name=value;Name2=value"] [-DryRun] [-Json] runs Pro tools without the window.
    [string]$Pro = '',
    [string]$ProArgs = '',
    [switch]$DryRun,
    [switch]$Json,
    [switch]$ProList
)

$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }

# The portable EXE dot-sources modules\*.ps1 from disk. Allow that for this process only,
# so a Restricted machine policy does not block sysinfo.ps1 (and the other modules) at startup.
try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force -ErrorAction SilentlyContinue } catch { }

# Resolve AppRoot reliably for the .ps1 script (run directly or by the TechFlex-Toolkit.exe launcher)
function Get-TechFlexAppRoot {
    if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot 'languages'))) {
        return $PSScriptRoot
    }
    try {
        $exePath = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        $exeDir = Split-Path -Parent $exePath
        if ($exeDir -and (Test-Path (Join-Path $exeDir 'languages'))) {
            return $exeDir
        }
    }
    catch { }
    return [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\', '/')
}

$script:AppRoot = Get-TechFlexAppRoot
$script:ModulesDir = Join-Path $script:AppRoot 'modules'
$script:LangDir = Join-Path $script:AppRoot 'languages'
$isOnlineEphemeralRoot = ($env:TECHFLEX_ONLINE_EPHEMERAL -eq '1')
if ($isOnlineEphemeralRoot) {
    # Online ephemeral runs execute from %TEMP%\TechFlex-Run-* so code disappears on exit;
    # offline downloads (OfflineApps / OfflineOffice / OfflineISOs) go under %LOCALAPPDATA%\TechFlex-Toolkit only if created on demand.
    $localFallback = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit'
    $script:OfflineAppsDir = Join-Path $localFallback 'OfflineApps'
    $script:OfflineOfficeDir = Join-Path $localFallback 'OfflineOffice'
    $script:OfflineIsoDir = Join-Path $localFallback 'OfflineISOs'
} else {
    $script:OfflineAppsDir = Join-Path $script:AppRoot 'OfflineApps'
    $script:OfflineOfficeDir = Join-Path $script:AppRoot 'OfflineOffice'
    $script:OfflineIsoDir = Join-Path $script:AppRoot 'OfflineISOs'
    try {
        if (-not (Test-Path -LiteralPath $script:OfflineAppsDir)) {
            New-Item -ItemType Directory -Path $script:OfflineAppsDir -Force -ErrorAction Stop | Out-Null
        }
        $probeFile = Join-Path $script:OfflineAppsDir '.write_probe'
        [System.IO.File]::WriteAllText($probeFile, 'ok')
        Remove-Item -LiteralPath $probeFile -Force -ErrorAction SilentlyContinue
    }
    catch {
        $localFallback = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit'
        $script:OfflineAppsDir = Join-Path $localFallback 'OfflineApps'
        $script:OfflineOfficeDir = Join-Path $localFallback 'OfflineOffice'
        $script:OfflineIsoDir = Join-Path $localFallback 'OfflineISOs'
    }
}

# Load modules
. (Join-Path $script:ModulesDir 'sysinfo.ps1')
. (Join-Path $script:ModulesDir 'network.ps1')
. (Join-Path $script:ModulesDir 'apps.ps1')
. (Join-Path $script:ModulesDir 'rgstore.ps1')
. (Join-Path $script:ModulesDir 'office.ps1')
. (Join-Path $script:ModulesDir 'sysutils.ps1')
. (Join-Path $script:ModulesDir 'diagnostics.ps1')
. (Join-Path $script:ModulesDir 'ai_agent.ps1')
. (Join-Path $script:ModulesDir 'autorepair.ps1')
. (Join-Path $script:ModulesDir 'iso.ps1')
. (Join-Path $script:ModulesDir 'debloat.ps1')
. (Join-Path $script:ModulesDir 'drivers.ps1')
. (Join-Path $script:ModulesDir 'security.ps1')
. (Join-Path $script:ModulesDir 'backup.ps1')
. (Join-Path $script:ModulesDir 'snapshot.ps1')
. (Join-Path $script:ModulesDir 'diskmgr.ps1')
. (Join-Path $script:ModulesDir 'bench.ps1')
. (Join-Path $script:ModulesDir 'browser.ps1')
. (Join-Path $script:ModulesDir 'hwmonitor.ps1')
. (Join-Path $script:ModulesDir 'updates.ps1')
. (Join-Path $script:ModulesDir 'cmdhub.ps1')
. (Join-Path $script:ModulesDir 'remote.ps1')
. (Join-Path $script:ModulesDir 'toolbox.ps1')
. (Join-Path $script:ModulesDir 'ossguide.ps1')
. (Join-Path $script:ModulesDir 'netscan.ps1')
. (Join-Path $script:ModulesDir 'piagent.ps1')
. (Join-Path $script:ModulesDir 'firstsetup.ps1')
. (Join-Path $script:ModulesDir 'pro.ps1')

if ($Pro -or $ProList) {
    if ($ProList) {
        $list = @(Get-TfxProFeatures | Select-Object Id, Cat, Mode, Sensitive, Refs, En, He, @{ n = 'Params'; e = { $_.Params -join ',' } })
        if ($Json) { $list | ConvertTo-Json -Depth 3 } else { $list | Format-Table Id, Cat, Mode, En -AutoSize | Out-String -Width 220 }
        return
    }
    $h = @{}
    foreach ($pair in ($ProArgs -split ';')) { if ($pair -match '^\s*([^=]+?)\s*=(.*)$') { $h[$Matches[1]] = $Matches[2] } }
    $isAdm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $results = foreach ($id in ($Pro -split '[,; ]+' | Where-Object { $_ })) {
        $f = Get-TfxProFeatures | Where-Object Id -eq $id | Select-Object -First 1
        $warn = if ($f -and $f.Mode -eq 'change' -and -not $isAdm -and -not $DryRun) { 'WARNING: not running as administrator; this change may fail.' } else { '' }
        $out = Invoke-TfxPro -Id $id -DryRun:$DryRun -Arguments $h
        [PSCustomObject]@{ Id = $id; Mode = $(if ($f) { $f.Mode } else { 'unknown' }); Computer = $env:COMPUTERNAME; Time = (Get-Date).ToString('s'); DryRun = [bool]$DryRun; Output = ("$warn`r`n$out").Trim() }
    }
    if ($Json) { ConvertTo-Json @($results) -Depth 3 } else { foreach ($r in $results) { "===== $($r.Id)"; $r.Output } }
    return
}

# Auto-elevate to Administrator unless -SkipElevation is passed
if (-not $SkipElevation -and -not (Test-IsAdmin)) {
    try {
        $currentProc = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        $isExe = $currentProc -notmatch 'powershell(\.exe)?$|pwsh(\.exe)?$'
        if ($isExe) {
            Start-Process -FilePath $currentProc -Verb RunAs
        }
        else {
            $scriptFile = $MyInvocation.MyCommand.Path
            if (-not $scriptFile) { $scriptFile = Join-Path $script:AppRoot 'TechFlex-Toolkit.ps1' }
            $langArg = if ($InitialLanguage) { " -InitialLanguage $InitialLanguage" } else { '' }
            Start-Process -FilePath $currentProc -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$scriptFile`"$langArg" -Verb RunAs
        }
        return
    }
    catch {
        # User cancelled UAC prompt; continue in non-admin mode with warning
    }
}

# Ensure STA apartment state for WPF
if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
    $currentProc = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    $scriptFile = $MyInvocation.MyCommand.Path
    if (-not $scriptFile) { $scriptFile = Join-Path $script:AppRoot 'TechFlex-Toolkit.ps1' }
    $extra = if ($SkipElevation) { ' -SkipElevation' } else { '' }
    $langArg = if ($InitialLanguage) { " -InitialLanguage $InitialLanguage" } else { '' }
    Start-Process -FilePath $currentProc -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$scriptFile`"$extra$langArg"
    return
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName WindowsFormsIntegration
Add-Type -AssemblyName System.Drawing

function Get-LocalizationStrings {
    # Any languages\<code>.json works (community packs, #129); keys it lacks fall back to English.
    param([Parameter(Mandatory)][string]$Lang)
    $path = Join-Path $script:LangDir "$Lang.json"
    if (-not (Test-Path -LiteralPath $path)) { $path = Join-Path $script:LangDir 'en.json' }
    $obj = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($Lang -ne 'en') {
        $en = [System.IO.File]::ReadAllText((Join-Path $script:LangDir 'en.json'), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        foreach ($p in $en.PSObject.Properties) { if ($null -eq $obj.PSObject.Properties[$p.Name]) { $obj | Add-Member -NotePropertyName $p.Name -NotePropertyValue $p.Value } }
    }
    if ($Lang -in @('he', 'ar', 'fa', 'ur')) {
        foreach ($p in $obj.PSObject.Properties) { if ($p.Value -is [string]) { $p.Value = ConvertTo-TfxBidiSafe $p.Value } }
    }
    return $obj
}

function ConvertTo-TfxBidiSafe {
    # WPF shows brackets in the wrong place in right-to-left text when they touch English,
    # e.g. "סוכן Pi (AI)" became "(Pi (AI סוכן". Invisible LRM marks (U+200E) fix the order.
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text) -or $Text -notmatch '[()]') { return $Text }
    $lrm = [char]0x200E
    if ($Text -notmatch '[\u0590-\u05FF]') { return "$lrm$Text$lrm" }   # English-only text on a Hebrew screen
    $sb = [System.Text.StringBuilder]::new()
    $stack = [System.Collections.Generic.List[object]]::new()
    $prev = [char]0
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $c = $Text[$i]
        if ($c -eq '(') {
            $stack.Add(@{ LatinBefore = ([string]$prev -match '[A-Za-z0-9}]'); Heb = $false })
            [void]$sb.Append($c)
            if ($i + 1 -lt $Text.Length -and './\-#+'.Contains([string]$Text[$i + 1])) { [void]$sb.Append($lrm) }
        }
        elseif ($c -eq ')' -and $stack.Count -gt 0) {
            $top = $stack[$stack.Count - 1]; $stack.RemoveAt($stack.Count - 1)
            if (-not $top.Heb -and $i -gt 0 -and '.:/\-'.Contains([string]$Text[$i - 1])) { [void]$sb.Append($lrm) }
            [void]$sb.Append($c)
            if ($top.LatinBefore -and -not $top.Heb) { [void]$sb.Append($lrm) }
        }
        else {
            if ([string]$c -match '[\u0590-\u05FF]') { foreach ($e in $stack) { $e.Heb = $true } }
            [void]$sb.Append($c)
        }
        if ($c -ne ' ') { $prev = $c }
    }
    return $sb.ToString()
}

# Color themes. Each one sets every brush the window uses, plus CardBg / PillBg for cards built in code.
function Get-TfxThemes {
    $t = [ordered]@{}
    $t['Dark'] = @{ He = 'כהה'; En = 'Dark'; IsLight = $false; Colors = @{ BgSidebar = '#0A0B10'; BgPrimary = '#111319'; BgHeader = '#111319'; BgSurface = '#181B23'; BgSurfaceAlt = '#14161D'; BgSurfaceHover = '#20242F'; BgInput = '#0D0F14'; BgConsole = '#0A0B10'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#262A36'; BorderStrong = '#353A49'; AccentBrush = '#9D8CFF'; AccentStrong = '#6D5BF5'; AccentHoverBrush = '#9D8CFF'; AccentPressed = '#6D5BF5'; AccentSoft = '#2A9D8CFF'; AccentOnText = '#F5F3FF'; TextPrimary = '#ECEEF4'; TextMuted = '#8A90A2'; NavText = '#A9AEBD'; ScrollThumb = '#353A49'; CardBg = '#14161D'; PillBg = '#181B23'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Light'] = @{ He = 'בהיר'; En = 'Light'; IsLight = $true; Colors = @{ BgSidebar = '#ECEDF2'; BgPrimary = '#F8F8FB'; BgHeader = '#F8F8FB'; BgSurface = '#FFFFFF'; BgSurfaceAlt = '#F3F3F7'; BgSurfaceHover = '#EFEDFB'; BgInput = '#FFFFFF'; BgConsole = '#EFF0F6'; BgConsoleInner = '#FFFFFF'; BorderBrushSubtle = '#E1E2EA'; BorderStrong = '#C9CBD6'; AccentBrush = '#5B47E8'; AccentStrong = '#5B47E8'; AccentHoverBrush = '#4C38DB'; AccentPressed = '#3F2DC4'; AccentSoft = '#1F5B47E8'; AccentOnText = '#EDEAFF'; TextPrimary = '#1A1C24'; TextMuted = '#626879'; NavText = '#4A4F5E'; ScrollThumb = '#C9CBD6'; CardBg = '#FFFFFF'; PillBg = '#ECEDF2'; DangerBg = '#FEE2E2'; DangerFg = '#B91C1C'; DangerBorder = '#FCA5A5'; AlertCritBg = '#FEE2E2'; AlertCritFg = '#991B1B'; AlertWarnBg = '#FEF3C7'; AlertWarnFg = '#92400E'; AlertOkBg = '#DCFCE7'; AlertOkFg = '#166534' } }
    $t['Midnight'] = @{ He = 'חצות (כחול)'; En = 'Midnight blue'; IsLight = $false; Colors = @{ BgSidebar = '#070B16'; BgPrimary = '#0B1222'; BgHeader = '#0B1222'; BgSurface = '#111A2E'; BgSurfaceAlt = '#0E1628'; BgSurfaceHover = '#18243D'; BgInput = '#080E1C'; BgConsole = '#070B16'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#1E2A44'; BorderStrong = '#2C3B5C'; AccentBrush = '#60A5FA'; AccentStrong = '#2563EB'; AccentHoverBrush = '#60A5FA'; AccentPressed = '#2563EB'; AccentSoft = '#2A60A5FA'; AccentOnText = '#F5F3FF'; TextPrimary = '#E6EDF8'; TextMuted = '#8796B0'; NavText = '#A6B3CA'; ScrollThumb = '#2C3B5C'; CardBg = '#0E1628'; PillBg = '#111A2E'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Nord'] = @{ He = 'נורד'; En = 'Nord'; IsLight = $false; Colors = @{ BgSidebar = '#242933'; BgPrimary = '#2E3440'; BgHeader = '#2E3440'; BgSurface = '#3B4252'; BgSurfaceAlt = '#353C4A'; BgSurfaceHover = '#434C5E'; BgInput = '#2A303C'; BgConsole = '#242933'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#434C5E'; BorderStrong = '#4C566A'; AccentBrush = '#88C0D0'; AccentStrong = '#5E81AC'; AccentHoverBrush = '#88C0D0'; AccentPressed = '#5E81AC'; AccentSoft = '#2A88C0D0'; AccentOnText = '#F5F3FF'; TextPrimary = '#ECEFF4'; TextMuted = '#9AA5B8'; NavText = '#C0C8D6'; ScrollThumb = '#4C566A'; CardBg = '#353C4A'; PillBg = '#3B4252'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Dracula'] = @{ He = 'דרקולה'; En = 'Dracula'; IsLight = $false; Colors = @{ BgSidebar = '#1E1F29'; BgPrimary = '#282A36'; BgHeader = '#282A36'; BgSurface = '#303241'; BgSurfaceAlt = '#2B2D3A'; BgSurfaceHover = '#3A3C4E'; BgInput = '#21222C'; BgConsole = '#1E1F29'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#3A3C4E'; BorderStrong = '#4D5066'; AccentBrush = '#FF79C6'; AccentStrong = '#BD93F9'; AccentHoverBrush = '#FF79C6'; AccentPressed = '#BD93F9'; AccentSoft = '#2AFF79C6'; AccentOnText = '#F5F3FF'; TextPrimary = '#F8F8F2'; TextMuted = '#9EA3C0'; NavText = '#C3C6DD'; ScrollThumb = '#4D5066'; CardBg = '#2B2D3A'; PillBg = '#303241'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Forest'] = @{ He = 'יער'; En = 'Forest'; IsLight = $false; Colors = @{ BgSidebar = '#08100C'; BgPrimary = '#0D1712'; BgHeader = '#0D1712'; BgSurface = '#13201A'; BgSurfaceAlt = '#101C16'; BgSurfaceHover = '#1B2C23'; BgInput = '#09120E'; BgConsole = '#08100C'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#1F3328'; BorderStrong = '#2D4A3A'; AccentBrush = '#4ADE80'; AccentStrong = '#16A34A'; AccentHoverBrush = '#4ADE80'; AccentPressed = '#16A34A'; AccentSoft = '#2A4ADE80'; AccentOnText = '#F5F3FF'; TextPrimary = '#E7F3EC'; TextMuted = '#86A394'; NavText = '#A9C2B4'; ScrollThumb = '#2D4A3A'; CardBg = '#101C16'; PillBg = '#13201A'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Ocean'] = @{ He = 'אוקיינוס'; En = 'Ocean'; IsLight = $false; Colors = @{ BgSidebar = '#061214'; BgPrimary = '#0A1A1D'; BgHeader = '#0A1A1D'; BgSurface = '#0F2428'; BgSurfaceAlt = '#0C1F22'; BgSurfaceHover = '#163236'; BgInput = '#071518'; BgConsole = '#061214'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#1A3A3F'; BorderStrong = '#285357'; AccentBrush = '#2DD4BF'; AccentStrong = '#0D9488'; AccentHoverBrush = '#2DD4BF'; AccentPressed = '#0D9488'; AccentSoft = '#2A2DD4BF'; AccentOnText = '#F5F3FF'; TextPrimary = '#E3F4F3'; TextMuted = '#7FA5A6'; NavText = '#A3C3C3'; ScrollThumb = '#285357'; CardBg = '#0C1F22'; PillBg = '#0F2428'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Sunset'] = @{ He = 'שקיעה'; En = 'Sunset'; IsLight = $false; Colors = @{ BgSidebar = '#140B07'; BgPrimary = '#1C110B'; BgHeader = '#1C110B'; BgSurface = '#261811'; BgSurfaceAlt = '#22150E'; BgSurfaceHover = '#33211A'; BgInput = '#170D08'; BgConsole = '#140B07'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#3A2619'; BorderStrong = '#523625'; AccentBrush = '#FB923C'; AccentStrong = '#EA580C'; AccentHoverBrush = '#FB923C'; AccentPressed = '#EA580C'; AccentSoft = '#2AFB923C'; AccentOnText = '#F5F3FF'; TextPrimary = '#F8ECE4'; TextMuted = '#B09584'; NavText = '#CDB4A4'; ScrollThumb = '#523625'; CardBg = '#22150E'; PillBg = '#261811'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Rose'] = @{ He = 'ורד'; En = 'Rose'; IsLight = $false; Colors = @{ BgSidebar = '#14080D'; BgPrimary = '#1C0D14'; BgHeader = '#1C0D14'; BgSurface = '#26121C'; BgSurfaceAlt = '#211019'; BgSurfaceHover = '#341927'; BgInput = '#180A11'; BgConsole = '#14080D'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#3A1B2A'; BorderStrong = '#532740'; AccentBrush = '#F472B6'; AccentStrong = '#DB2777'; AccentHoverBrush = '#F472B6'; AccentPressed = '#DB2777'; AccentSoft = '#2AF472B6'; AccentOnText = '#F5F3FF'; TextPrimary = '#F9E8F0'; TextMuted = '#B08699'; NavText = '#CFA9BB'; ScrollThumb = '#532740'; CardBg = '#211019'; PillBg = '#26121C'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    $t['Paper'] = @{ He = 'נייר (בהיר חם)'; En = 'Paper (warm light)'; IsLight = $true; Colors = @{ BgSidebar = '#EFE9DD'; BgPrimary = '#FBF7EF'; BgHeader = '#FBF7EF'; BgSurface = '#FFFDF8'; BgSurfaceAlt = '#F6F0E4'; BgSurfaceHover = '#F1E7D3'; BgInput = '#FFFDF8'; BgConsole = '#F3ECDC'; BgConsoleInner = '#FFFDF8'; BorderBrushSubtle = '#E3D9C6'; BorderStrong = '#CDBFA6'; AccentBrush = '#B45309'; AccentStrong = '#B45309'; AccentHoverBrush = '#9A4507'; AccentPressed = '#7C3906'; AccentSoft = '#1FB45309'; AccentOnText = '#FFFFFF'; TextPrimary = '#2B2418'; TextMuted = '#6E6352'; NavText = '#4F4536'; ScrollThumb = '#CDBFA6'; CardBg = '#FFFDF8'; PillBg = '#EFE9DD'; DangerBg = '#FEE2E2'; DangerFg = '#B91C1C'; DangerBorder = '#FCA5A5'; AlertCritBg = '#FEE2E2'; AlertCritFg = '#991B1B'; AlertWarnBg = '#FEF3C7'; AlertWarnFg = '#92400E'; AlertOkBg = '#DCFCE7'; AlertOkFg = '#166534' } }
    $t['Mint'] = @{ He = 'מנטה (בהיר)'; En = 'Mint (light)'; IsLight = $true; Colors = @{ BgSidebar = '#E3F1EC'; BgPrimary = '#F5FBF8'; BgHeader = '#F5FBF8'; BgSurface = '#FFFFFF'; BgSurfaceAlt = '#EEF7F3'; BgSurfaceHover = '#DDF1E8'; BgInput = '#FFFFFF'; BgConsole = '#E7F3EE'; BgConsoleInner = '#FFFFFF'; BorderBrushSubtle = '#D4E7DF'; BorderStrong = '#B5D3C6'; AccentBrush = '#0F766E'; AccentStrong = '#0F766E'; AccentHoverBrush = '#0B5F58'; AccentPressed = '#094B46'; AccentSoft = '#1F0F766E'; AccentOnText = '#FFFFFF'; TextPrimary = '#14231E'; TextMuted = '#55706A'; NavText = '#3E5751'; ScrollThumb = '#B5D3C6'; CardBg = '#FFFFFF'; PillBg = '#E3F1EC'; DangerBg = '#FEE2E2'; DangerFg = '#B91C1C'; DangerBorder = '#FCA5A5'; AlertCritBg = '#FEE2E2'; AlertCritFg = '#991B1B'; AlertWarnBg = '#FEF3C7'; AlertWarnFg = '#92400E'; AlertOkBg = '#DCFCE7'; AlertOkFg = '#166534' } }
    $t['Contrast'] = @{ He = 'ניגודיות גבוהה'; En = 'High contrast'; IsLight = $false; Colors = @{ BgSidebar = '#000000'; BgPrimary = '#000000'; BgHeader = '#000000'; BgSurface = '#0A0A0A'; BgSurfaceAlt = '#050505'; BgSurfaceHover = '#1A1A1A'; BgInput = '#000000'; BgConsole = '#000000'; BgConsoleInner = '#07080C'; BorderBrushSubtle = '#FFFFFF'; BorderStrong = '#FFFFFF'; AccentBrush = '#FFD400'; AccentStrong = '#FFD400'; AccentHoverBrush = '#FFD400'; AccentPressed = '#FFD400'; AccentSoft = '#40FFD400'; AccentOnText = '#000000'; TextPrimary = '#FFFFFF'; TextMuted = '#E0E0E0'; NavText = '#FFFFFF'; ScrollThumb = '#FFFFFF'; CardBg = '#050505'; PillBg = '#0A0A0A'; DangerBg = '#3A1518'; DangerFg = '#FCA5A5'; DangerBorder = '#6B2228'; AlertCritBg = '#450A0A'; AlertCritFg = '#FCA5A5'; AlertWarnBg = '#451A03'; AlertWarnFg = '#FDE68A'; AlertOkBg = '#052E16'; AlertOkFg = '#86EFAC' } }
    return $t
}

function Get-TechFlexLanguages {
    @(Get-ChildItem -LiteralPath $script:LangDir -Filter '*.json' | ForEach-Object { $_.BaseName } | Sort-Object { if ($_ -eq 'he') { 0 } elseif ($_ -eq 'en') { 1 } else { 2 } }, { $_ })
}

function Test-TechFlexRtl {
    param([string]$Lang, $Strings)
    if ($Strings -and $null -ne $Strings.PSObject.Properties['_rtl']) { return [bool]$Strings._rtl }
    return $Lang -in 'he', 'ar', 'fa', 'ur', 'yi'
}

$script:MainWindowXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        xmlns:sys="clr-namespace:System;assembly=mscorlib"
        x:Name="MainWin"
        Title="TechFlex Toolkit"
        Width="1180" Height="740"
        MinWidth="760" MinHeight="520"
        WindowStartupLocation="CenterScreen"
        Background="{DynamicResource BgSidebar}"
        Foreground="{DynamicResource TextPrimary}"
        FontFamily="Segoe UI Variable Text, Segoe UI"
        TextOptions.TextFormattingMode="Display">

    <WindowChrome.WindowChrome>
        <WindowChrome CaptionHeight="46" ResizeBorderThickness="6" GlassFrameThickness="0" CornerRadius="0" UseAeroCaptionButtons="False"/>
    </WindowChrome.WindowChrome>

    <Window.Resources>
        <!-- ===== Palette (dark defaults; $applyTheme swaps these at runtime) ===== -->
        <SolidColorBrush x:Key="BgSidebar" Color="#0A0B10"/>
        <SolidColorBrush x:Key="BgPrimary" Color="#111319"/>
        <SolidColorBrush x:Key="BgHeader" Color="#111319"/>
        <SolidColorBrush x:Key="BgSurface" Color="#181B23"/>
        <SolidColorBrush x:Key="BgSurfaceAlt" Color="#14161D"/>
        <SolidColorBrush x:Key="BgSurfaceHover" Color="#20242F"/>
        <SolidColorBrush x:Key="BgInput" Color="#0D0F14"/>
        <SolidColorBrush x:Key="BgConsole" Color="#0A0B10"/>
        <SolidColorBrush x:Key="BgConsoleInner" Color="#07080C"/>
        <SolidColorBrush x:Key="BorderBrushSubtle" Color="#262A36"/>
        <SolidColorBrush x:Key="BorderStrong" Color="#353A49"/>
        <SolidColorBrush x:Key="AccentBrush" Color="#9D8CFF"/>
        <SolidColorBrush x:Key="AccentStrong" Color="#6D5BF5"/>
        <SolidColorBrush x:Key="AccentHoverBrush" Color="#7F6EFF"/>
        <SolidColorBrush x:Key="AccentPressed" Color="#5A48E0"/>
        <SolidColorBrush x:Key="AccentSoft" Color="#2A9D8CFF"/>
        <SolidColorBrush x:Key="AccentOnText" Color="#E9E5FF"/>
        <SolidColorBrush x:Key="TextPrimary" Color="#ECEEF4"/>
        <SolidColorBrush x:Key="TextMuted" Color="#8A90A2"/>
        <SolidColorBrush x:Key="NavText" Color="#A9AEBD"/>
        <SolidColorBrush x:Key="ScrollThumb" Color="#3A3F4E"/>
        <SolidColorBrush x:Key="DangerBg" Color="#3A1518"/>
        <SolidColorBrush x:Key="DangerFg" Color="#FCA5A5"/>
        <SolidColorBrush x:Key="DangerBorder" Color="#6B2228"/>
        <SolidColorBrush x:Key="AlertCritBg" Color="#450A0A"/>
        <SolidColorBrush x:Key="AlertCritFg" Color="#FCA5A5"/>
        <SolidColorBrush x:Key="AlertWarnBg" Color="#451A03"/>
        <SolidColorBrush x:Key="AlertWarnFg" Color="#FDE68A"/>
        <SolidColorBrush x:Key="AlertOkBg" Color="#052E16"/>
        <SolidColorBrush x:Key="AlertOkFg" Color="#86EFAC"/>

        <!-- ===== Buttons ===== -->
        <Style x:Key="FluentButton" TargetType="Button">
            <Setter Property="Background" Value="{DynamicResource BgSurface}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="14,8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="10" Padding="{TemplateBinding Padding}" SnapsToDevicePixels="True">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentSoft}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Setter Property="HorizontalContentAlignment" Value="Center"/>
        </Style>

        <Style x:Key="AccentButton" TargetType="Button" BasedOn="{StaticResource FluentButton}">
            <Setter Property="Background" Value="{DynamicResource AccentStrong}"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="{DynamicResource AccentStrong}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="10" Padding="{TemplateBinding Padding}" SnapsToDevicePixels="True">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentHoverBrush}"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource AccentHoverBrush}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentPressed}"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DangerButton" TargetType="Button" BasedOn="{StaticResource FluentButton}">
            <Setter Property="Background" Value="{DynamicResource DangerBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource DangerFg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource DangerBorder}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="10" Padding="{TemplateBinding Padding}" SnapsToDevicePixels="True">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#DC2626"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#DC2626"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="MiniIconButton" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="6,4"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontFamily" Value="Segoe MDL2 Assets"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentSoft}"/>
                                <Setter Property="Foreground" Value="{DynamicResource AccentBrush}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Top-bar pill buttons (theme / language) -->
        <Style x:Key="PillButton" TargetType="Button" BasedOn="{StaticResource FluentButton}">
            <Setter Property="Padding" Value="12,6"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
            <Setter Property="Background" Value="Transparent"/>
        </Style>

        <!-- Window caption buttons -->
        <Style x:Key="CaptionButton" TargetType="Button">
            <Setter Property="Width" Value="46"/>
            <Setter Property="Height" Value="34"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
            <Setter Property="FontFamily" Value="Segoe MDL2 Assets"/>
            <Setter Property="FontSize" Value="10"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="8">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                                <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style x:Key="CaptionCloseButton" TargetType="Button" BasedOn="{StaticResource CaptionButton}">
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="8">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#E5484D"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Sidebar navigation: Tag="active" marks the current page (set from code) -->
        <Style x:Key="NavButton" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="{DynamicResource NavText}"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="12,9"/>
            <Setter Property="Margin" Value="0,0,0,2"/>
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="Normal"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Grid>
                            <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="9" Padding="{TemplateBinding Padding}">
                                <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                            </Border>
                            <Border x:Name="Bar" Width="3" Height="18" CornerRadius="2" HorizontalAlignment="Left" Margin="0,0,0,0" Background="{DynamicResource AccentBrush}" Visibility="Collapsed"/>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                                <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                            </Trigger>
                            <Trigger Property="Tag" Value="active">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentSoft}"/>
                                <Setter TargetName="Bar" Property="Visibility" Value="Visible"/>
                                <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                                <Setter Property="FontWeight" Value="SemiBold"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Rows inside drop-down panels -->
        <Style x:Key="MenuRowButton" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="Padding" Value="12,8"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Segmented switch buttons: Tag="active" marks the selected one -->
        <Style x:Key="SegButton" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="{DynamicResource NavText}"/>
            <Setter Property="Padding" Value="16,7"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                                <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                            </Trigger>
                            <Trigger Property="Tag" Value="active">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentStrong}"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="NavGroupHeader" TargetType="TextBlock">
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
            <Setter Property="Opacity" Value="0.75"/>
        </Style>
        <Style x:Key="NavIcon" TargetType="TextBlock">
            <Setter Property="FontFamily" Value="Segoe MDL2 Assets"/>
            <Setter Property="FontSize" Value="15"/>
            <Setter Property="Width" Value="22"/>
            <Setter Property="Margin" Value="0,0,10,0"/>
            <Setter Property="VerticalAlignment" Value="Center"/>
        </Style>

        <!-- Cards inside pages -->
        <Style x:Key="CardBorder" TargetType="Border">
            <Setter Property="Background" Value="{DynamicResource BgSurface}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="12"/>
            <Setter Property="Padding" Value="14"/>
        </Style>
        <!-- Pages sit directly on the workspace sheet: no box around them -->
        <Style x:Key="PageSurface" TargetType="Border">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="26,20,26,14"/>
        </Style>
        <Style x:Key="InfoChip" TargetType="Border">
            <Setter Property="Background" Value="{DynamicResource BgSurface}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="12"/>
            <Setter Property="Padding" Value="12,8,8,8"/>
        </Style>

        <!-- ===== Inputs ===== -->
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="{DynamicResource BgInput}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="CaretBrush" Value="{DynamicResource AccentBrush}"/>
            <Setter Property="SelectionBrush" Value="{DynamicResource AccentStrong}"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TextBox">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="9" SnapsToDevicePixels="True">
                            <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource BorderStrong}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="PasswordBox">
            <Setter Property="Background" Value="{DynamicResource BgInput}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CaretBrush" Value="{DynamicResource AccentBrush}"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="PasswordBox">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="9">
                            <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBox">
            <Setter Property="Background" Value="{DynamicResource BgInput}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleButton"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          Focusable="False" ClickMode="Press" Cursor="Hand"
                                          Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="TBd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="9">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="32"/>
                                                </Grid.ColumnDefinitions>
                                                <TextBlock Grid.Column="1" Text="&#xE70D;" FontFamily="Segoe MDL2 Assets" FontSize="10" Foreground="{DynamicResource TextMuted}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="TBd" Property="BorderBrush" Value="{DynamicResource BorderStrong}"/>
                                            </Trigger>
                                            <Trigger Property="IsChecked" Value="True">
                                                <Setter TargetName="TBd" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              Margin="12,8,34,8" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                <Grid MinWidth="{TemplateBinding ActualWidth}" MaxHeight="300">
                                    <Border Background="{DynamicResource BgSurface}" BorderBrush="{DynamicResource BorderStrong}" BorderThickness="1" CornerRadius="10" Margin="0,6,0,0" Padding="4">
                                        <ScrollViewer SnapsToDevicePixels="True">
                                            <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Contained"/>
                                        </ScrollViewer>
                                    </Border>
                                </Grid>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="Bd" Background="Transparent" CornerRadius="7" Padding="{TemplateBinding Padding}">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentSoft}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" Background="Transparent">
                            <Border x:Name="Box" Width="18" Height="18" CornerRadius="5" BorderThickness="1.5"
                                    BorderBrush="{DynamicResource BorderStrong}" Background="{DynamicResource BgInput}" VerticalAlignment="Center">
                                <TextBlock x:Name="Mark" Text="&#xE73E;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="#FFFFFF"
                                           HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
                            </Border>
                            <ContentPresenter Margin="9,0,0,0" VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="Box" Property="Background" Value="{DynamicResource AccentStrong}"/>
                                <Setter TargetName="Box" Property="BorderBrush" Value="{DynamicResource AccentStrong}"/>
                                <Setter TargetName="Mark" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Box" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- ===== Tables ===== -->
        <Style TargetType="DataGrid">
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="GridLinesVisibility" Value="Horizontal"/>
            <Setter Property="HorizontalGridLinesBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="SelectionUnit" Value="FullRow"/>
            <Setter Property="FontSize" Value="12.5"/>
        </Style>
        <Style TargetType="DataGridColumnHeader">
            <Setter Property="Background" Value="{DynamicResource BgSurfaceAlt}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="Padding" Value="12,7"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
            <Setter Property="BorderThickness" Value="0,0,0,1"/>
        </Style>
        <Style TargetType="DataGridCell">
            <Setter Property="FlowDirection" Value="LeftToRight"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="10,4"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="DataGridCell">
                        <Border Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsSelected" Value="True">
                    <Setter Property="Background" Value="{DynamicResource AccentSoft}"/>
                    <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <!-- ===== Slim scrollbars ===== -->
        <Style x:Key="ScrollThumbStyle" TargetType="Thumb">
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Thumb">
                        <Border x:Name="T" Background="{DynamicResource ScrollThumb}" CornerRadius="4"/>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="T" Property="Background" Value="{DynamicResource TextMuted}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="ScrollBar">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Width" Value="10"/>
            <Setter Property="MinWidth" Value="10"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ScrollBar">
                        <Grid Background="Transparent" Margin="2">
                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                <Track.Thumb>
                                    <Thumb Style="{StaticResource ScrollThumbStyle}" MinHeight="28"/>
                                </Track.Thumb>
                            </Track>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="Orientation" Value="Horizontal">
                    <Setter Property="Width" Value="Auto"/>
                    <Setter Property="MinWidth" Value="0"/>
                    <Setter Property="Height" Value="10"/>
                    <Setter Property="MinHeight" Value="10"/>
                    <Setter Property="Template">
                        <Setter.Value>
                            <ControlTemplate TargetType="ScrollBar">
                                <Grid Background="Transparent" Margin="2">
                                    <Track x:Name="PART_Track" IsDirectionReversed="False">
                                        <Track.Thumb>
                                            <Thumb Style="{StaticResource ScrollThumbStyle}" MinWidth="28"/>
                                        </Track.Thumb>
                                    </Track>
                                </Grid>
                            </ControlTemplate>
                        </Setter.Value>
                    </Setter>
                </Trigger>
            </Style.Triggers>
        </Style>

        <Style TargetType="ToolTip">
            <Setter Property="Background" Value="{DynamicResource BgSurface}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BorderStrong}"/>
            <Setter Property="Padding" Value="9,5"/>
            <Setter Property="FontSize" Value="12"/>
        </Style>
    </Window.Resources>

    <Border x:Name="OuterHost" Background="{DynamicResource BgSidebar}" BorderBrush="{DynamicResource BorderStrong}" BorderThickness="1" FlowDirection="LeftToRight">
    <Grid x:Name="RootGrid" Background="{DynamicResource BgSidebar}">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="250"/>
            <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>

        <!-- ===== SIDEBAR (full height) ===== -->
        <Grid Grid.Column="0" Margin="14,0,10,14">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <!-- Brand (also the window drag area) -->
            <Grid Grid.Row="0" Margin="4,14,0,18">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border Width="40" Height="40" CornerRadius="11" ClipToBounds="True" Background="{DynamicResource AccentStrong}" VerticalAlignment="Top">
                    <Image x:Name="ImgHeaderLogo" Stretch="UniformToFill"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="11,0,0,0" VerticalAlignment="Center">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="TxtAppTitle" Text="TechFlex Toolkit" FontSize="15.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" VerticalAlignment="Center"/>
                        <Border Background="{DynamicResource AccentSoft}" CornerRadius="6" Padding="6,1" Margin="7,0,0,0" VerticalAlignment="Center">
                            <TextBlock x:Name="TxtVersionBadge" Text="v1.6" FontSize="10.5" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                        </Border>
                    </StackPanel>
                    <TextBlock x:Name="TxtAppSubtitle" Text="IT Technician &amp; System Deployment Suite" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                </StackPanel>
            </Grid>

            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                <StackPanel Margin="0,0,4,0">
                    <TextBlock x:Name="TxtNavGrpMain" Text="MAIN" Style="{StaticResource NavGroupHeader}" Margin="10,0,0,6"/>
                    <Button x:Name="NavBtnNetwork" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE774;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavNetwork" Text="Dashboard &amp; Network" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnHwDash" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE950;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavHwDash" Text="Hardware Dashboard" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <!-- Deep Diagnostics (BSOD) page: removed from the menu in v1.11.0 (Pi Agent runs the checks now). -->
                    <Button x:Name="NavBtnDiagnostics" Style="{StaticResource NavButton}" Visibility="Collapsed">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE9D9;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavDiagnostics" Text="Deep Diagnostics (BSOD)" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnFirstSetup" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE899;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavFirstSetup" Text="First Setup Wizard" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnToolbox" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE90F;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavToolbox" Text="Pro Toolbox" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnPiAgent" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE99A;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavPiAgent" Text="Pi Agent (AI)" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnBrowser" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xEB41;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavBrowser" Text="In-App Browser" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnPro" Style="{StaticResource NavButton}" Visibility="Collapsed">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE721;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavPro" Text="Pro Tools" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <TextBlock x:Name="TxtNavGrpDeploy" Text="INSTALL &amp; DEPLOY" Style="{StaticResource NavGroupHeader}" Margin="10,16,0,6"/>
                    <Button x:Name="NavBtnSoftware" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE71D;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavSoftware" Text="Software &amp; Store" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnOss" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE736;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavOss" Text="Open Source Guide" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnOffice" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xF000;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavOffice" Text="Microsoft Office" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnIso" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE958;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavIso" Text="Windows ISO &amp; USB" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnOffline" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE838;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavOffline" Text="Offline Repository" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <TextBlock x:Name="TxtNavGrpMaint" Text="MAINTENANCE" Style="{StaticResource NavGroupHeader}" Margin="10,16,0,6"/>
                    <Button x:Name="NavBtnSysTools" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE713;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavSysTools" Text="System Tools" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnDrivers" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE7F4;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavDrivers" Text="Drivers &amp; Hardware" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnDisks" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xEDA2;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavDisks" Text="Disk &amp; Partition Pro" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnSecurity" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE72E;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavSecurity" Text="Security &amp; Startup" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnBackup" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE74E;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavBackup" Text="Backup &amp; Migration" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="NavBtnCmdHub" Style="{StaticResource NavButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE756;" Style="{StaticResource NavIcon}"/>
                            <TextBlock x:Name="TxtNavCmdHub" Text="CMD &amp; PowerShell Hub" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                    </Button>
                </StackPanel>
            </ScrollViewer>

            <Border Grid.Row="2" CornerRadius="12" ClipToBounds="True" Height="54" Margin="0,10,0,0">
                <Grid>
                    <Image x:Name="ImgSidebarAccent" Stretch="UniformToFill" Opacity="0.55"/>
                    <Border Background="#99000000"/>
                    <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                        <TextBlock Text="TechFlex Suite" FontSize="12" FontWeight="Bold" Foreground="#FFFFFF" HorizontalAlignment="Center"/>
                        <TextBlock x:Name="TxtSidebarFooter" Text="150+ Tools + AI" FontSize="10.5" Foreground="#D6D0FF" HorizontalAlignment="Center"/>
                    </StackPanel>
                </Grid>
            </Border>
        </Grid>

        <!-- ===== MAIN COLUMN ===== -->
        <Grid Grid.Column="1">
            <Grid.RowDefinitions>
                <RowDefinition Height="46"/>
                <RowDefinition Height="*"/>
            </Grid.RowDefinitions>

            <!-- Title bar: breadcrumb + status + window buttons (WindowChrome caption area) -->
            <Grid Grid.Row="0" Margin="6,0,6,0">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Grid VerticalAlignment="Center" Margin="4,0,8,0">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    <TextBlock x:Name="TxtPageGroup" Grid.Column="0" Text="" FontSize="12" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center"/>
                    <TextBlock x:Name="TxtPageSep" Grid.Column="1" Text="&#xE76C;" FontFamily="Segoe MDL2 Assets" FontSize="9" Foreground="{DynamicResource TextMuted}" Margin="7,1,7,0" VerticalAlignment="Center"/>
                    <TextBlock x:Name="IconPageTitle" Grid.Column="2" Text="&#xE774;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                    <TextBlock x:Name="TxtPageTitle" Grid.Column="3" Text="" FontSize="13" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                </Grid>

                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Border x:Name="BadgeAdmin" Background="Transparent" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="13" Padding="10,4" Margin="0,0,6,0">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE7EF;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtAdminBadge" Text="Administrator" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Border>
                    <Border x:Name="BadgeNetwork" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="13" Padding="10,4" Margin="0,0,10,0">
                        <StackPanel Orientation="Horizontal">
                            <Ellipse x:Name="DotNetwork" Width="7" Height="7" Fill="#22C55E" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtNetworkBadge" Text="ONLINE" FontSize="11.5" FontWeight="SemiBold" Foreground="#DCFCE7" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Border>
                    <Button x:Name="BtnModeToggle" Style="{StaticResource PillButton}" Margin="0,0,6,0">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE945;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtModeToggle" Text="Standard" FontSize="12" FontWeight="SemiBold"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="BtnThemeToggle" Style="{StaticResource PillButton}" Margin="0,0,6,0">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock x:Name="IconThemeToggle" Text="&#xE706;" FontFamily="Segoe MDL2 Assets" FontSize="13" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtThemeToggle" Text="Light" FontSize="12" FontWeight="SemiBold"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="BtnLangToggle" Style="{StaticResource PillButton}">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE775;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtLangToggle" Text="HE / EN" FontSize="12" FontWeight="SemiBold"/>
                        </StackPanel>
                    </Button>
                </StackPanel>

                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="14,0,0,0">
                    <Button x:Name="BtnWinMin" Style="{StaticResource CaptionButton}" Content="&#xE921;"/>
                    <Button x:Name="BtnWinMax" Style="{StaticResource CaptionButton}" Content="&#xE922;"/>
                    <Button x:Name="BtnWinClose" Style="{StaticResource CaptionCloseButton}" Content="&#xE8BB;"/>
                </StackPanel>
            </Grid>

            <!-- Workspace sheet -->
            <Border Grid.Row="1" Background="{DynamicResource BgPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1,1,0,0" CornerRadius="16,0,0,0">
            <Grid x:Name="SheetGrid">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition x:Name="ConsoleRow" Height="250"/>
                </Grid.RowDefinitions>

                <!-- This PC at a glance -->
                <UniformGrid x:Name="InfoCardsRow" Grid.Row="0" Columns="4" Margin="18,16,18,0">
                    <Border Style="{StaticResource InfoChip}" Margin="0,0,6,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center">
                                <TextBlock Text="&#xE7F8;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" Margin="10,0,4,0" VerticalAlignment="Center">
                                <TextBlock x:Name="LblComputerName" Text="Computer Name" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                <TextBlock x:Name="ValComputerName" FlowDirection="LeftToRight" Text="..." FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,1,0,0" HorizontalAlignment="Left"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnCopyComputerName" Style="{StaticResource MiniIconButton}" Content="&#xE8C8;" ToolTip="Copy"/>
                                <Button x:Name="BtnRefreshAll1" Style="{StaticResource MiniIconButton}" Content="&#xE72C;" ToolTip="Refresh"/>
                            </StackPanel>
                        </Grid>
                    </Border>
                    <Border Style="{StaticResource InfoChip}" Margin="3,0,3,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center">
                                <TextBlock Text="&#xE968;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" Margin="10,0,4,0" VerticalAlignment="Center">
                                <TextBlock x:Name="LblIPv4" Text="IPv4 Address" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                <TextBlock x:Name="ValIPv4" FlowDirection="LeftToRight" Text="..." FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,1,0,0" HorizontalAlignment="Left"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnCopyIPv4" Style="{StaticResource MiniIconButton}" Content="&#xE8C8;" ToolTip="Copy"/>
                                <Button x:Name="BtnRefreshAll2" Style="{StaticResource MiniIconButton}" Content="&#xE72C;" ToolTip="Refresh"/>
                            </StackPanel>
                        </Grid>
                    </Border>
                    <Border Style="{StaticResource InfoChip}" Margin="3,0,3,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center">
                                <TextBlock Text="&#xE839;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" Margin="10,0,4,0" VerticalAlignment="Center">
                                <TextBlock x:Name="LblMAC" Text="MAC Address" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                <TextBlock x:Name="ValMAC" FlowDirection="LeftToRight" Text="..." FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,1,0,0" HorizontalAlignment="Left"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnCopyMAC" Style="{StaticResource MiniIconButton}" Content="&#xE8C8;" ToolTip="Copy"/>
                                <Button x:Name="BtnRefreshAll3" Style="{StaticResource MiniIconButton}" Content="&#xE72C;" ToolTip="Refresh"/>
                            </StackPanel>
                        </Grid>
                    </Border>
                    <Border Style="{StaticResource InfoChip}" Margin="6,0,0,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center">
                                <TextBlock Text="&#xE770;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" Margin="10,0,4,0" VerticalAlignment="Center">
                                <TextBlock x:Name="LblWindows" Text="Windows Version" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                <TextBlock x:Name="ValWindows" FlowDirection="LeftToRight" Text="..." FontSize="13.5" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,1,0,0" HorizontalAlignment="Left"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnCopyWindows" Style="{StaticResource MiniIconButton}" Content="&#xE8C8;" ToolTip="Copy"/>
                                <Button x:Name="BtnRefreshAll4" Style="{StaticResource MiniIconButton}" Content="&#xE72C;" ToolTip="Refresh"/>
                            </StackPanel>
                        </Grid>
                    </Border>
                </UniformGrid>

                <!-- CONTENT PAGES -->
                <Grid Grid.Row="1" TextElement.Foreground="{DynamicResource TextPrimary}">
                <!-- PAGE 0: NETWORK -->
                <Border x:Name="PageNetwork" Style="{StaticResource PageSurface}" Visibility="Visible">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>

                            <Grid Grid.Row="0" Margin="0,0,0,10">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                    <TextBlock Text="&#xE774;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtNetHeader" Text="Network Repair &amp; Diagnostics" FontSize="22" FontWeight="SemiBold"/>
                                    <TextBlock x:Name="TxtNetSubheader" Text="Quickly reset network stack..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                                </StackPanel>
                            </Grid>

                            <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,0,0,12">
                                <Button x:Name="BtnNetTabRepair" Style="{StaticResource AccentButton}" Content="Network Repair &amp; Adapters" Padding="14,7" Margin="0,0,8,0"/>
                                <Button x:Name="BtnNetTabMgmt" Style="{StaticResource FluentButton}" Content="Network Tools (IP Scanner)" Padding="14,7"/>
                            </StackPanel>

                            <Grid x:Name="NetRepairPane" Grid.Row="2" Visibility="Visible">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <UniformGrid Grid.Row="0" Columns="3" Margin="0,0,0,14">
                                    <Button x:Name="BtnNetRelease" Style="{StaticResource FluentButton}" Margin="0,0,8,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <TextBlock x:Name="TxtNetReleaseIP" Text="Release IP" FontWeight="Bold" FontSize="13.5"/>
                                            <TextBlock x:Name="TxtNetReleaseIPDesc" Text="ipconfig /release" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnNetRenew" Style="{StaticResource FluentButton}" Margin="4,0,4,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <TextBlock x:Name="TxtNetRenewIP" Text="Renew IP" FontWeight="Bold" FontSize="13.5"/>
                                            <TextBlock x:Name="TxtNetRenewIPDesc" Text="ipconfig /renew" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnNetFlush" Style="{StaticResource FluentButton}" Margin="8,0,0,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <TextBlock x:Name="TxtNetFlushDNS" Text="Flush DNS" FontWeight="Bold" FontSize="13.5"/>
                                            <TextBlock x:Name="TxtNetFlushDNSDesc" Text="ipconfig /flushdns" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnNetFullReset" Style="{StaticResource AccentButton}" Margin="0,0,8,0" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <TextBlock x:Name="TxtNetFullReset" Text="Full Network Reset" FontWeight="Bold" FontSize="13.5"/>
                                            <TextBlock x:Name="TxtNetFullResetDesc" Text="Release + Renew + Flush + Winsock" FontSize="11" Foreground="{DynamicResource AccentOnText}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnNetPing" Style="{StaticResource FluentButton}" Margin="4,0,4,0" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <TextBlock x:Name="TxtNetPingTest" Text="Quick Ping Test" FontWeight="Bold" FontSize="13.5"/>
                                            <TextBlock x:Name="TxtNetPingTestDesc" Text="8.8.8.8, 1.1.1.1, Gateway" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnNetAdapters" Style="{StaticResource FluentButton}" Margin="8,0,0,0" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <TextBlock x:Name="TxtNetOpenAdapters" Text="Network Connections" FontWeight="Bold" FontSize="13.5"/>
                                            <TextBlock x:Name="TxtNetOpenAdaptersDesc" Text="ncpa.cpl" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                </UniformGrid>

                                <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,4,0,6">
                                    <TextBlock Text="&#xE839;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <TextBlock x:Name="TxtNetAdaptersTitle" Text="Active Network Adapters" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                </StackPanel>
                                <DataGrid x:Name="GridAdapters" Grid.Row="2" AutoGenerateColumns="True" IsReadOnly="True"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                          HeadersVisibility="Column" ColumnHeaderHeight="32" RowHeight="28"/>
                            </Grid>

                            <Grid x:Name="RemoteScanPane" Grid.Row="2" Visibility="Collapsed">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <Grid Grid.Row="0" Margin="0,0,0,10">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock x:Name="LblScanRange" Text="Range" FontSize="12.5" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                    <TextBox x:Name="TxtScanRange" Grid.Column="1" Width="210" Height="34" Padding="10,0" FontSize="13.5" FontFamily="Consolas" FlowDirection="LeftToRight" BorderThickness="1" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnScanStart" Grid.Column="2" Style="{StaticResource AccentButton}" Padding="16,7" Margin="0,0,12,0">
                                        <StackPanel Orientation="Horizontal">
                                            <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="13" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="TxtScanStart" Text="Scan network" VerticalAlignment="Center"/>
                                        </StackPanel>
                                    </Button>
                                    <CheckBox x:Name="ChkScanPorts" Grid.Column="3" Content="Check open ports" IsChecked="True" VerticalAlignment="Center" Margin="0,0,12,0"/>
                                    <TextBlock x:Name="TxtScanSummary" Grid.Column="4" Text="" FontSize="12.5" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center" TextWrapping="Wrap"/>
                                </Grid>
                                <DataGrid x:Name="GridScan" Grid.Row="1" AutoGenerateColumns="False" IsReadOnly="True" SelectionMode="Single" CanUserAddRows="False"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          HeadersVisibility="Column" ColumnHeaderHeight="34" RowHeight="30">
                                    <DataGrid.Columns>
                                        <DataGridTextColumn Header="IP Address" Binding="{Binding IP}" Width="120"/>
                                        <DataGridTextColumn Header="Name" Binding="{Binding Name}" Width="4*"/>
                                        <DataGridTextColumn Header="Type" Binding="{Binding KindText}" Width="5*"/>
                                        <DataGridTextColumn Header="Open ports" Binding="{Binding Ports}" Width="6*"/>
                                        <DataGridTextColumn Header="MAC" Binding="{Binding MAC}" Width="140"/>
                                        <DataGridTextColumn Header="Ping" Binding="{Binding Ping}" Width="64"/>
                                    </DataGrid.Columns>
                                </DataGrid>
                                <WrapPanel Grid.Row="2" Margin="0,10,0,0">
                                    <Button x:Name="BtnScanRdp" Style="{StaticResource FluentButton}" Content="Remote Desktop" Padding="12,7" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnScanShare" Style="{StaticResource FluentButton}" Content="Shared folders" Padding="12,7" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnScanWeb" Style="{StaticResource FluentButton}" Content="Open in browser" Padding="12,7" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnScanCopy" Style="{StaticResource FluentButton}" Content="Copy IP" Padding="12,7" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnScanExport" Style="{StaticResource FluentButton}" Content="Export CSV" Padding="12,7" Margin="0,0,0,6"/>
                                </WrapPanel>
                            </Grid>
                        </Grid>
                </Border>

                <!-- PAGE 1: SOFTWARE & STORE -->
                <Border x:Name="PageSoftware" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>

                            <Grid Grid.Row="0" Margin="0,0,0,8">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <Border Width="40" Height="40" CornerRadius="11" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                    <TextBlock Text="&#xE71D;" FontFamily="Segoe MDL2 Assets" FontSize="18" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtAppsHeader" Text="Software &amp; Microsoft Store" FontSize="21.5" FontWeight="SemiBold"/>
                                    <TextBlock x:Name="TxtAppsSubheader" Text="Hybrid engine..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                                </StackPanel>
                                <Border x:Name="BadgeAppsIntegrity" Grid.Column="2" Background="{DynamicResource AccentSoft}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,5" VerticalAlignment="Center" Margin="10,0,0,0" MaxWidth="360">
                                    <TextBlock x:Name="TxtAppsIntegrityHint" Text="Offline downloads include SHA-256 hashes and verification instructions." FontSize="11" Foreground="{DynamicResource AccentBrush}" TextWrapping="Wrap"/>
                                </Border>
                            </Grid>

                                <!-- winstall.app inside TechFlex: the site's catalog with icons, categories, app pages and community packs -->
                            <Grid x:Name="AppsWinstallPane" Grid.Row="1" Grid.RowSpan="2">
                                <Grid.Resources>
                                    <sys:Double x:Key="WsCardW">268</sys:Double>
                                    <Style x:Key="WsCardItem" TargetType="ListBoxItem">
                                        <Setter Property="Padding" Value="0"/>
                                        <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
                                        <Setter Property="Template">
                                            <Setter.Value>
                                                <ControlTemplate TargetType="ListBoxItem">
                                                    <ContentPresenter/>
                                                </ControlTemplate>
                                            </Setter.Value>
                                        </Setter>
                                    </Style>
                                    <Style x:Key="WsCardBorder" TargetType="Border">
                                        <Setter Property="Background" Value="{DynamicResource BgSurface}"/>
                                        <Setter Property="BorderBrush" Value="{DynamicResource BorderBrushSubtle}"/>
                                        <Setter Property="BorderThickness" Value="1"/>
                                        <Setter Property="CornerRadius" Value="12"/>
                                        <Setter Property="Cursor" Value="Hand"/>
                                        <Style.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                                                <Setter Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                                            </Trigger>
                                        </Style.Triggers>
                                    </Style>
                                    <Style x:Key="WsNavItem" TargetType="ListBoxItem">
                                        <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
                                        <Setter Property="Cursor" Value="Hand"/>
                                        <Setter Property="Foreground" Value="{DynamicResource NavText}"/>
                                        <Setter Property="Template">
                                            <Setter.Value>
                                                <ControlTemplate TargetType="ListBoxItem">
                                                    <Border x:Name="Bd" Background="Transparent" CornerRadius="8" Padding="8,4" Margin="0,0,0,2">
                                                        <ContentPresenter/>
                                                    </Border>
                                                    <ControlTemplate.Triggers>
                                                        <Trigger Property="IsMouseOver" Value="True">
                                                            <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurfaceHover}"/>
                                                            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                                                        </Trigger>
                                                        <Trigger Property="IsSelected" Value="True">
                                                            <Setter TargetName="Bd" Property="Background" Value="{DynamicResource AccentSoft}"/>
                                                            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                                                            <Setter Property="FontWeight" Value="SemiBold"/>
                                                        </Trigger>
                                                    </ControlTemplate.Triggers>
                                                </ControlTemplate>
                                            </Setter.Value>
                                        </Setter>
                                    </Style>
                                    <!-- App card, like the tiles on winstall.app: icon, name, publisher, description, add button -->
                                    <DataTemplate x:Key="WsAppCard">
                                        <Border Style="{StaticResource WsCardBorder}" Width="{DynamicResource WsCardW}" Height="98" Margin="0,0,10,10" Padding="12,10,8,10">
                                            <Grid FlowDirection="{Binding CardDir, FallbackValue=LeftToRight}">
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="44"/>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="Auto"/>
                                                </Grid.ColumnDefinitions>
                                                <Grid Width="42" Height="42" VerticalAlignment="Top">
                                                    <Border CornerRadius="10" Background="{DynamicResource AccentSoft}" Visibility="{Binding LetterVis}">
                                                        <TextBlock Text="{Binding Letter}" HorizontalAlignment="Center" VerticalAlignment="Center" FontWeight="Bold" FontSize="18" Foreground="{DynamicResource AccentBrush}"/>
                                                    </Border>
                                                    <Image Tag="{Binding Id}" Width="42" Height="42" FlowDirection="LeftToRight" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                </Grid>
                                                <StackPanel Grid.Column="1" Margin="11,0,4,0">
                                                    <TextBlock Text="{Binding Name}" FlowDirection="LeftToRight" HorizontalAlignment="Left" FontWeight="SemiBold" FontSize="13.5" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis"/>
                                                    <TextBlock Text="{Binding Publisher}" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextTrimming="CharacterEllipsis" Margin="0,1,0,0"/>
                                                    <TextBlock Text="{Binding Desc}" FontSize="11.5" Foreground="{DynamicResource NavText}" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="31" Margin="0,4,0,0"/>
                                                </StackPanel>
                                                <Button Grid.Column="2" Tag="add" Style="{StaticResource MiniIconButton}" Content="{Binding AddGlyph}" FontSize="14" Padding="8,6" VerticalAlignment="Top"/>
                                            </Grid>
                                        </Border>
                                    </DataTemplate>
                                    <!-- Community pack card: name, description, the first app icons and the app count -->
                                    <DataTemplate x:Key="WsPackCard">
                                        <Border Style="{StaticResource WsCardBorder}" Width="{DynamicResource WsCardW}" Height="146" Margin="0,0,10,10" Padding="14,12">
                                            <Grid FlowDirection="LeftToRight">
                                                <Grid.RowDefinitions>
                                                    <RowDefinition Height="Auto"/>
                                                    <RowDefinition Height="*"/>
                                                    <RowDefinition Height="Auto"/>
                                                </Grid.RowDefinitions>
                                                <TextBlock Text="{Binding Name}" FontWeight="SemiBold" FontSize="14" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis"/>
                                                <TextBlock Grid.Row="1" Text="{Binding Desc}" FontSize="11.5" Foreground="{DynamicResource NavText}" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" Margin="0,4,0,6"/>
                                                <Grid Grid.Row="2">
                                                    <Grid.ColumnDefinitions>
                                                        <ColumnDefinition Width="*"/>
                                                        <ColumnDefinition Width="Auto"/>
                                                    </Grid.ColumnDefinitions>
                                                    <ItemsControl ItemsSource="{Binding Icons}" HorizontalAlignment="Left" ClipToBounds="True">
                                                        <ItemsControl.ItemsPanel>
                                                            <ItemsPanelTemplate>
                                                                <StackPanel Orientation="Horizontal"/>
                                                            </ItemsPanelTemplate>
                                                        </ItemsControl.ItemsPanel>
                                                        <ItemsControl.ItemTemplate>
                                                            <DataTemplate>
                                                                <Image Source="{Binding}" Width="24" Height="24" Margin="0,0,6,0" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                            </DataTemplate>
                                                        </ItemsControl.ItemTemplate>
                                                    </ItemsControl>
                                                    <Border Grid.Column="1" Margin="6,0,0,0" HorizontalAlignment="Right" VerticalAlignment="Center" Background="{DynamicResource AccentSoft}" CornerRadius="8" Padding="8,2">
                                                        <TextBlock Text="{Binding CountText}" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                                                    </Border>
                                                </Grid>
                                            </Grid>
                                        </Border>
                                    </DataTemplate>
                                </Grid.Resources>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition x:Name="WsColNav" Width="216"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition x:Name="WsColPack" Width="232"/>
                                </Grid.ColumnDefinitions>

                                <!-- Search row (wraps Store / Update buttons onto a compact sub-row on narrow laptops) -->
                                <Grid Grid.Row="0" Grid.ColumnSpan="3" Margin="0,0,0,8">
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <Grid Grid.Row="0" Grid.Column="0">
                                        <TextBox x:Name="TxtWsSearch" Height="35" Padding="36,0,12,0" VerticalContentAlignment="Center" FontSize="13"/>
                                        <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center" HorizontalAlignment="Left" Margin="11,0,0,0" IsHitTestVisible="False"/>
                                        <TextBlock x:Name="TxtWsSearchHint" Text="Search 17,000+ apps..." Foreground="{DynamicResource TextMuted}" FontSize="12.5" VerticalAlignment="Center" HorizontalAlignment="Left" Margin="36,0,12,0" IsHitTestVisible="False"/>
                                    </Grid>
                                    <Button x:Name="BtnWsSearch" Grid.Row="0" Grid.Column="1" Style="{StaticResource AccentButton}" Padding="14,7" Margin="8,0,0,0">
                                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                            <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="13" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="TxtWsSearchBtn" Text="Search" VerticalAlignment="Center"/>
                                        </StackPanel>
                                    </Button>
                                    <StackPanel x:Name="WsSearchExtras" Grid.Row="0" Grid.Column="2" Orientation="Horizontal">
                                        <Button x:Name="BtnWsRgOpen" Style="{StaticResource FluentButton}" Content="Store Link (.msix)" Padding="10,7" Margin="8,0,0,0"/>
                                        <Button x:Name="BtnWsStore" Style="{StaticResource FluentButton}" Content="Search Microsoft Store too" Padding="10,7" Margin="6,0,0,0"/>
                                        <Button x:Name="BtnWsUpgradeAll" Style="{StaticResource FluentButton}" Content="Update all installed apps" Padding="10,7" Margin="6,0,0,0"/>
                                    </StackPanel>
                                </Grid>

                                <!-- Left: sections and categories, like the winstall.app menu -->
                                <Border Grid.Row="1" Grid.Column="0" Style="{StaticResource CardBorder}" Padding="5,6" Margin="0,0,10,0">
                                    <ListBox x:Name="LstWsNav" Background="Transparent" BorderThickness="0" ItemContainerStyle="{StaticResource WsNavItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
                                        <ListBox.ItemTemplate>
                                            <DataTemplate>
                                                <StackPanel Orientation="Horizontal">
                                                    <TextBlock Text="{Binding Glyph}" FontFamily="Segoe MDL2 Assets" FontSize="14" Width="20" Margin="0,0,9,0" VerticalAlignment="Center"/>
                                                    <TextBlock Text="{Binding Label}" FontSize="13" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                                                </StackPanel>
                                            </DataTemplate>
                                        </ListBox.ItemTemplate>
                                    </ListBox>
                                </Border>

                                <!-- Middle: app / pack cards, or the page of one app or pack -->
                                <Grid x:Name="WsMiddle" Grid.Row="1" Grid.Column="1" Margin="0,0,12,0">
                                    <Grid x:Name="WsBrowse">
                                        <Grid.RowDefinitions>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="*"/>
                                            <RowDefinition Height="Auto"/>
                                        </Grid.RowDefinitions>
                                        <StackPanel Margin="2,0,0,10">
                                            <TextBlock x:Name="TxtWsTitle" Text="All apps" FontSize="18" FontWeight="SemiBold"/>
                                            <TextBlock x:Name="TxtWsStatus" Text="" FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                                        </StackPanel>
                                        <ListBox x:Name="LstWsApps" Grid.Row="1" Background="Transparent" BorderThickness="0" ItemTemplate="{StaticResource WsAppCard}" ItemContainerStyle="{StaticResource WsCardItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
                                            <ListBox.ItemsPanel>
                                                <ItemsPanelTemplate>
                                                    <WrapPanel/>
                                                </ItemsPanelTemplate>
                                            </ListBox.ItemsPanel>
                                        </ListBox>
                                        <ListBox x:Name="LstWsPacks" Grid.Row="1" Visibility="Collapsed" Background="Transparent" BorderThickness="0" ItemTemplate="{StaticResource WsPackCard}" ItemContainerStyle="{StaticResource WsCardItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
                                            <ListBox.ItemsPanel>
                                                <ItemsPanelTemplate>
                                                    <WrapPanel/>
                                                </ItemsPanelTemplate>
                                            </ListBox.ItemsPanel>
                                        </ListBox>
                                        <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,8,0,0">
                                            <Button x:Name="BtnWsMore" Style="{StaticResource FluentButton}" Padding="18,7" Visibility="Collapsed">
                                                <StackPanel Orientation="Horizontal">
                                                    <TextBlock Text="&#xE70D;" FontFamily="Segoe MDL2 Assets" FontSize="12" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                                    <TextBlock x:Name="TxtWsMore" Text="Load more" VerticalAlignment="Center"/>
                                                </StackPanel>
                                            </Button>
                                        </StackPanel>
                                    </Grid>

                                    <!-- One app's page -->
                                    <Grid x:Name="WsAppView" Visibility="Collapsed">
                                        <Grid.RowDefinitions>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="*"/>
                                        </Grid.RowDefinitions>
                                        <Button x:Name="BtnWsBack" Style="{StaticResource FluentButton}" Padding="12,6" HorizontalAlignment="Left" Margin="0,0,0,10">
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock x:Name="GlyphWsBack" Text="&#xE72B;" FontFamily="Segoe MDL2 Assets" FontSize="12" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtWsBack" Text="Back" VerticalAlignment="Center"/>
                                            </StackPanel>
                                        </Button>
                                        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                                            <StackPanel>
                                                <Border Style="{StaticResource CardBorder}" Padding="18">
                                                    <Grid>
                                                        <Grid.ColumnDefinitions>
                                                            <ColumnDefinition Width="Auto"/>
                                                            <ColumnDefinition Width="*"/>
                                                        </Grid.ColumnDefinitions>
                                                        <Grid Width="76" Height="76" VerticalAlignment="Top" FlowDirection="LeftToRight">
                                                            <Border x:Name="WsDetLetterBox" CornerRadius="16" Background="{DynamicResource AccentSoft}">
                                                                <TextBlock x:Name="TxtWsDetLetter" Text="" HorizontalAlignment="Center" VerticalAlignment="Center" FontWeight="Bold" FontSize="32" Foreground="{DynamicResource AccentBrush}"/>
                                                            </Border>
                                                            <Image x:Name="ImgWsDetIcon" Width="76" Height="76" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <StackPanel Grid.Column="1" Margin="18,0,0,0">
                                                            <TextBlock x:Name="TxtWsDetName" Text="" FontSize="22" FontWeight="SemiBold" TextWrapping="Wrap" FlowDirection="LeftToRight" HorizontalAlignment="Left"/>
                                                            <TextBlock x:Name="TxtWsDetPublisher" Text="" FontSize="13" Foreground="{DynamicResource TextMuted}" FlowDirection="LeftToRight" HorizontalAlignment="Left" Margin="0,2,0,0"/>
                                                            <TextBlock x:Name="TxtWsDetDesc" Text="" FontSize="13" TextWrapping="Wrap" FlowDirection="LeftToRight" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                                            <WrapPanel Margin="0,14,0,0">
                                                                <Button x:Name="BtnWsDetAdd" Style="{StaticResource AccentButton}" Padding="14,8" Margin="0,0,8,8">
                                                                    <StackPanel Orientation="Horizontal">
                                                                        <TextBlock x:Name="GlyphWsDetAdd" Text="&#xE710;" FontFamily="Segoe MDL2 Assets" FontSize="12" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                                                        <TextBlock x:Name="TxtWsDetAdd" Text="Add to my pack" VerticalAlignment="Center"/>
                                                                    </StackPanel>
                                                                </Button>
                                                                <Button x:Name="BtnWsDetInstall" Style="{StaticResource FluentButton}" Content="Install now" Padding="14,8" Margin="0,0,8,8"/>
                                                                <Button x:Name="BtnWsDetHome" Style="{StaticResource FluentButton}" Content="Website" Padding="14,8" Margin="0,0,8,8"/>
                                                                <Button x:Name="BtnWsDetSite" Style="{StaticResource FluentButton}" Content="Open on winstall.app" Padding="14,8" Margin="0,0,8,8"/>
                                                            </WrapPanel>
                                                        </StackPanel>
                                                    </Grid>
                                                </Border>
                                                <Border Style="{StaticResource CardBorder}" Padding="18" Margin="0,12,0,0">
                                                    <StackPanel>
                                                        <Grid>
                                                            <Grid.ColumnDefinitions>
                                                                <ColumnDefinition Width="Auto"/>
                                                                <ColumnDefinition Width="*"/>
                                                            </Grid.ColumnDefinitions>
                                                            <TextBlock x:Name="TxtWsDetVersionLbl" Text="Version" FontWeight="SemiBold" VerticalAlignment="Center" Margin="0,0,12,0"/>
                                                            <ComboBox x:Name="CmbWsDetVersion" Grid.Column="1" Width="220" HorizontalAlignment="Left" Height="32" FlowDirection="LeftToRight"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtWsDetCmdLbl" Text="Install command" FontWeight="SemiBold" Margin="0,14,0,6"/>
                                                        <Grid>
                                                            <Grid.ColumnDefinitions>
                                                                <ColumnDefinition Width="*"/>
                                                                <ColumnDefinition Width="Auto"/>
                                                            </Grid.ColumnDefinitions>
                                                            <TextBox x:Name="TxtWsDetCmd" IsReadOnly="True" FontFamily="Consolas" FontSize="12" Padding="8,6" TextWrapping="Wrap" FlowDirection="LeftToRight"/>
                                                            <Button x:Name="BtnWsDetCopy" Grid.Column="1" Style="{StaticResource FluentButton}" Content="Copy" Padding="12,6" Margin="8,0,0,0" VerticalAlignment="Top"/>
                                                        </Grid>
                                                        <Grid Margin="0,16,0,0">
                                                            <Grid.ColumnDefinitions>
                                                                <ColumnDefinition Width="150"/>
                                                                <ColumnDefinition Width="*"/>
                                                            </Grid.ColumnDefinitions>
                                                            <Grid.RowDefinitions>
                                                                <RowDefinition Height="Auto"/>
                                                                <RowDefinition Height="Auto"/>
                                                                <RowDefinition Height="Auto"/>
                                                                <RowDefinition Height="Auto"/>
                                                            </Grid.RowDefinitions>
                                                            <TextBlock x:Name="TxtWsDetIdLbl" Text="Package ID" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,6"/>
                                                            <TextBlock x:Name="TxtWsDetId" Grid.Column="1" Text="" FlowDirection="LeftToRight" HorizontalAlignment="Left" Margin="0,0,0,6"/>
                                                            <TextBlock x:Name="TxtWsDetLicenseLbl" Grid.Row="1" Text="License" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,6"/>
                                                            <TextBlock x:Name="TxtWsDetLicense" Grid.Row="1" Grid.Column="1" Text="" FlowDirection="LeftToRight" HorizontalAlignment="Left" Margin="0,0,0,6"/>
                                                            <TextBlock x:Name="TxtWsDetMinOsLbl" Grid.Row="2" Text="Minimum Windows" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,6"/>
                                                            <TextBlock x:Name="TxtWsDetMinOs" Grid.Row="2" Grid.Column="1" Text="" FlowDirection="LeftToRight" HorizontalAlignment="Left" Margin="0,0,0,6"/>
                                                            <TextBlock x:Name="TxtWsDetTagsLbl" Grid.Row="3" Text="Tags" Foreground="{DynamicResource TextMuted}"/>
                                                            <ItemsControl x:Name="LstWsDetTags" Grid.Row="3" Grid.Column="1" FlowDirection="LeftToRight">
                                                                <ItemsControl.ItemsPanel>
                                                                    <ItemsPanelTemplate>
                                                                        <WrapPanel/>
                                                                    </ItemsPanelTemplate>
                                                                </ItemsControl.ItemsPanel>
                                                                <ItemsControl.ItemTemplate>
                                                                    <DataTemplate>
                                                                        <Border Background="{DynamicResource BgSurfaceHover}" CornerRadius="9" Padding="9,3" Margin="0,0,6,6">
                                                                            <TextBlock Text="{Binding}" FontSize="11.5" Foreground="{DynamicResource NavText}"/>
                                                                        </Border>
                                                                    </DataTemplate>
                                                                </ItemsControl.ItemTemplate>
                                                            </ItemsControl>
                                                        </Grid>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="WsDetAboutCard" Style="{StaticResource CardBorder}" Padding="18" Margin="0,12,0,0">
                                                    <StackPanel>
                                                        <TextBlock x:Name="TxtWsDetAboutLbl" Text="About" FontWeight="SemiBold" Margin="0,0,0,8"/>
                                                        <TextBlock x:Name="TxtWsDetAbout" Text="" FontSize="13" TextWrapping="Wrap" Foreground="{DynamicResource NavText}" FlowDirection="LeftToRight" HorizontalAlignment="Left"/>
                                                    </StackPanel>
                                                </Border>
                                            </StackPanel>
                                        </ScrollViewer>
                                    </Grid>

                                    <!-- One community pack's page -->
                                    <Grid x:Name="WsPackView" Visibility="Collapsed">
                                        <Grid.RowDefinitions>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="*"/>
                                        </Grid.RowDefinitions>
                                        <Button x:Name="BtnWsPackBack" Style="{StaticResource FluentButton}" Padding="12,6" HorizontalAlignment="Left" Margin="0,0,0,10">
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock x:Name="GlyphWsPackBack" Text="&#xE72B;" FontFamily="Segoe MDL2 Assets" FontSize="12" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtWsPackBack" Text="Back" VerticalAlignment="Center"/>
                                            </StackPanel>
                                        </Button>
                                        <Border Grid.Row="1" Style="{StaticResource CardBorder}" Padding="18" Margin="0,0,0,12">
                                            <StackPanel>
                                                <TextBlock x:Name="TxtWsPvName" Text="" FontSize="20" FontWeight="SemiBold" TextWrapping="Wrap" FlowDirection="LeftToRight" HorizontalAlignment="Left"/>
                                                <TextBlock x:Name="TxtWsPvDesc" Text="" FontSize="13" Foreground="{DynamicResource NavText}" TextWrapping="Wrap" FlowDirection="LeftToRight" HorizontalAlignment="Left" Margin="0,6,0,0"/>
                                                <TextBlock x:Name="TxtWsPvCount" Text="" FontSize="12" Foreground="{DynamicResource TextMuted}" Margin="0,6,0,0"/>
                                                <WrapPanel Margin="0,12,0,0">
                                                    <Button x:Name="BtnWsPvAddAll" Style="{StaticResource AccentButton}" Padding="14,8" Margin="0,0,8,0">
                                                        <StackPanel Orientation="Horizontal">
                                                            <TextBlock Text="&#xE710;" FontFamily="Segoe MDL2 Assets" FontSize="12" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                                            <TextBlock x:Name="TxtWsPvAddAll" Text="Add all to my pack" VerticalAlignment="Center"/>
                                                        </StackPanel>
                                                    </Button>
                                                    <Button x:Name="BtnWsPvInstall" Style="{StaticResource FluentButton}" Content="Install this pack now" Padding="14,8" Margin="0,0,8,0"/>
                                                    <Button x:Name="BtnWsPvSite" Style="{StaticResource FluentButton}" Content="Open on winstall.app" Padding="14,8"/>
                                                </WrapPanel>
                                            </StackPanel>
                                        </Border>
                                        <ListBox x:Name="LstWsPackApps" Grid.Row="2" Background="Transparent" BorderThickness="0" ItemTemplate="{StaticResource WsAppCard}" ItemContainerStyle="{StaticResource WsCardItem}" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
                                            <ListBox.ItemsPanel>
                                                <ItemsPanelTemplate>
                                                    <WrapPanel/>
                                                </ItemsPanelTemplate>
                                            </ListBox.ItemsPanel>
                                        </ListBox>
                                    </Grid>

                                    <!-- Direct Microsoft Store Link (.msix / .appx via store.rg-adguard.net) -->
                                    <Grid x:Name="WsRgStoreView" Visibility="Collapsed">
                                        <Grid.RowDefinitions>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="*"/>
                                            <RowDefinition Height="Auto"/>
                                        </Grid.RowDefinitions>

                                        <Border Grid.Row="0" Style="{StaticResource CardBorder}" Padding="14,12" Margin="0,0,0,10">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="Auto"/>
                                                    <ColumnDefinition Width="*"/>
                                                </Grid.ColumnDefinitions>
                                                <Border Width="38" Height="38" CornerRadius="10" Background="{DynamicResource AccentSoft}" VerticalAlignment="Top" Margin="0,0,12,0">
                                                    <TextBlock Text="&#xE719;" FontFamily="Segoe MDL2 Assets" FontSize="18" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                </Border>
                                                <StackPanel Grid.Column="1">
                                                    <TextBlock x:Name="TxtRgHeader" Text="Direct Microsoft Store Downloader &amp; Installer" FontSize="16.5" FontWeight="SemiBold"/>
                                                    <TextBlock x:Name="TxtRgSubheader" Text="Paste any Microsoft Store app URL or Product ID to download &amp; install official signed .msix/.appx packages directly." FontSize="12" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                                                </StackPanel>
                                            </Grid>
                                        </Border>

                                        <Grid Grid.Row="1" Margin="0,0,0,8">
                                            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                                            <Border Grid.Row="0" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10" Margin="0,0,0,8">
                                                <Grid>
                                                    <Grid.ColumnDefinitions>
                                                        <ColumnDefinition Width="*"/>
                                                        <ColumnDefinition Width="86"/>
                                                        <ColumnDefinition Width="Auto"/>
                                                        <ColumnDefinition Width="Auto"/>
                                                    </Grid.ColumnDefinitions>
                                                    <Grid Grid.Column="0">
                                                        <TextBox x:Name="TxtRgUrl" Height="35" Padding="10,0" VerticalContentAlignment="Center" FontSize="12.5" FlowDirection="LeftToRight"/>
                                                        <TextBlock x:Name="TxtRgUrlHint" Text="Paste Microsoft Store link or Product ID (e.g. https://apps.microsoft.com/detail/9NKSQGP7F2NH)..." Foreground="{DynamicResource TextMuted}" FontSize="12" VerticalAlignment="Center" Margin="12,0,12,0" IsHitTestVisible="False" TextTrimming="CharacterEllipsis"/>
                                                    </Grid>
                                                    <ComboBox x:Name="CmbRgRing" Grid.Column="1" Height="35" Margin="8,0,0,0" FlowDirection="LeftToRight" SelectedIndex="0">
                                                        <ComboBoxItem Content="RP"/>
                                                        <ComboBoxItem Content="Retail"/>
                                                        <ComboBoxItem Content="WIS"/>
                                                        <ComboBoxItem Content="WIF"/>
                                                    </ComboBox>
                                                    <Button x:Name="BtnRgPasteFetch" Grid.Column="2" Style="{StaticResource FluentButton}" Content="Paste &amp; Fetch" Padding="12,7" Margin="8,0,0,0"/>
                                                    <Button x:Name="BtnRgFetch" Grid.Column="3" Style="{StaticResource AccentButton}" Content="Fetch Packages" Padding="14,7" Margin="6,0,0,0"/>
                                                </Grid>
                                            </Border>
                                            <WrapPanel x:Name="PanelRgQuick" Grid.Row="1">
                                                <Button x:Name="BtnRgQuickWA" Style="{StaticResource PillButton}" Tag="https://apps.microsoft.com/detail/9NKSQGP7F2NH" Margin="0,0,5,4" Padding="8,4">
                                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Image x:Name="ImgRgQuickWA" Width="16" Height="16" Margin="0,0,6,0" Visibility="Collapsed" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="WhatsApp" FontSize="11.5" VerticalAlignment="Center"/></StackPanel>
                                                </Button>
                                                <Button x:Name="BtnRgQuickTg" Style="{StaticResource PillButton}" Tag="https://apps.microsoft.com/detail/9NZTWSQNTD0S" Margin="0,0,5,4" Padding="8,4">
                                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Image x:Name="ImgRgQuickTg" Width="16" Height="16" Margin="0,0,6,0" Visibility="Collapsed" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="Telegram" FontSize="11.5" VerticalAlignment="Center"/></StackPanel>
                                                </Button>
                                                <Button x:Name="BtnRgQuickSp" Style="{StaticResource PillButton}" Tag="https://apps.microsoft.com/detail/9NCBCSZSJRSB" Margin="0,0,5,4" Padding="8,4">
                                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Image x:Name="ImgRgQuickSp" Width="16" Height="16" Margin="0,0,6,0" Visibility="Collapsed" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="Spotify" FontSize="11.5" VerticalAlignment="Center"/></StackPanel>
                                                </Button>
                                                <Button x:Name="BtnRgQuickNf" Style="{StaticResource PillButton}" Tag="https://apps.microsoft.com/detail/9WZDNCRFJ3TJ" Margin="0,0,5,4" Padding="8,4">
                                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Image x:Name="ImgRgQuickNf" Width="16" Height="16" Margin="0,0,6,0" Visibility="Collapsed" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="Netflix" FontSize="11.5" VerticalAlignment="Center"/></StackPanel>
                                                </Button>
                                                <Button x:Name="BtnRgQuickAm" Style="{StaticResource PillButton}" Tag="https://apps.microsoft.com/detail/9PFHDD62MXS1" Margin="0,0,5,4" Padding="8,4">
                                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Image x:Name="ImgRgQuickAm" Width="16" Height="16" Margin="0,0,6,0" Visibility="Collapsed" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="Apple Music" FontSize="11.5" VerticalAlignment="Center"/></StackPanel>
                                                </Button>
                                                <Button x:Name="BtnRgQuickIc" Style="{StaticResource PillButton}" Tag="https://apps.microsoft.com/detail/9PKTQ5699M62" Margin="0,0,8,4" Padding="8,4">
                                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Image x:Name="ImgRgQuickIc" Width="16" Height="16" Margin="0,0,6,0" Visibility="Collapsed" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="iCloud" FontSize="11.5" VerticalAlignment="Center"/></StackPanel>
                                                </Button>
                                                <Button x:Name="BtnRgCatPopular" Style="{StaticResource PillButton}" Tag="popular" Margin="0,0,5,4" Padding="9,4"><TextBlock Text="&#x2B50; Store Top" FontSize="11.5"/></Button>
                                                <Button x:Name="BtnRgCatMedia" Style="{StaticResource PillButton}" Tag="music video streaming" Margin="0,0,5,4" Padding="9,4"><TextBlock Text="&#xE768; Media &amp; Music" FontFamily="Segoe UI,Segoe MDL2 Assets" FontSize="11.5"/></Button>
                                                <Button x:Name="BtnRgCatProd" Style="{StaticResource PillButton}" Tag="productivity notes pdf" Margin="0,0,5,4" Padding="9,4"><TextBlock Text="Productivity" FontSize="11.5"/></Button>
                                                <Button x:Name="BtnRgCatUtil" Style="{StaticResource PillButton}" Tag="windows utility files" Margin="0,0,0,4" Padding="9,4"><TextBlock Text="Utilities" FontSize="11.5"/></Button>
                                            </WrapPanel>
                                        </Grid>

                                        <Border x:Name="RgRecommendCard" Grid.Row="2" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="10" Padding="12,10" Margin="0,0,0,10" Visibility="Collapsed">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="Auto"/>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="Auto"/>
                                                    <ColumnDefinition Width="Auto"/>
                                                </Grid.ColumnDefinitions>
                                                <Border Grid.Column="0" Width="48" Height="48" CornerRadius="10" Background="#043A2C" VerticalAlignment="Center" Margin="0,0,12,0" ClipToBounds="True">
                                                    <Grid>
                                                        <TextBlock x:Name="FallbackRgRecIcon" Text="&#xE719;" FontFamily="Segoe MDL2 Assets" FontSize="22" Foreground="#6EE7B7" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                        <Image x:Name="ImgRgRecIcon" Width="48" Height="48" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                    </Grid>
                                                </Border>
                                                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                                    <TextBlock x:Name="TxtRgRecTitle" Text="" FontSize="14.5" FontWeight="Bold" Foreground="#FFFFFF" TextTrimming="CharacterEllipsis"/>
                                                    <TextBlock x:Name="TxtRgRecName" Text="" FontSize="12" Foreground="#D1FAE5" FlowDirection="LeftToRight" HorizontalAlignment="Left" TextTrimming="CharacterEllipsis" Margin="0,1,0,0"/>
                                                    <TextBlock x:Name="TxtRgRecMeta" Text="" FontSize="11" Foreground="#A7F3D0" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                                                </StackPanel>
                                                <Button x:Name="BtnRgBackToStore" Grid.Column="2" Style="{StaticResource FluentButton}" Content="Store Results" Padding="11,8" Margin="8,0,0,0" VerticalAlignment="Center" Visibility="Collapsed"/>
                                                <Button x:Name="BtnRgInstallRec" Grid.Column="3" Style="{StaticResource AccentButton}" Background="#10B981" BorderBrush="#34D399" Content="Auto-Install Recommended" Padding="14,8" Margin="8,0,0,0" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>

                                        <Grid Grid.Row="3" Margin="0,0,0,6">
                                            <ListBox x:Name="LstRgCatalog" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled" HorizontalContentAlignment="Stretch" Visibility="Collapsed">
                                                <ListBox.ItemsPanel>
                                                    <ItemsPanelTemplate>
                                                        <WrapPanel Orientation="Horizontal"/>
                                                    </ItemsPanelTemplate>
                                                </ListBox.ItemsPanel>
                                                <ListBox.ItemContainerStyle>
                                                    <Style TargetType="ListBoxItem">
                                                        <Setter Property="Padding" Value="0"/>
                                                        <Setter Property="Margin" Value="0,0,8,8"/>
                                                        <Setter Property="Background" Value="Transparent"/>
                                                        <Setter Property="BorderThickness" Value="0"/>
                                                        <Setter Property="Template">
                                                            <Setter.Value>
                                                                <ControlTemplate TargetType="ListBoxItem">
                                                                    <ContentPresenter/>
                                                                </ControlTemplate>
                                                            </Setter.Value>
                                                        </Setter>
                                                    </Style>
                                                </ListBox.ItemContainerStyle>
                                                <ListBox.ItemTemplate>
                                                    <DataTemplate>
                                                        <Border Width="248" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11,10" Cursor="Hand">
                                                            <Grid FlowDirection="LeftToRight">
                                                                <Grid.RowDefinitions>
                                                                    <RowDefinition Height="Auto"/>
                                                                    <RowDefinition Height="Auto"/>
                                                                </Grid.RowDefinitions>
                                                                <Grid Grid.Row="0">
                                                                    <Grid.ColumnDefinitions>
                                                                        <ColumnDefinition Width="48"/>
                                                                        <ColumnDefinition Width="*"/>
                                                                    </Grid.ColumnDefinitions>
                                                                    <Border Grid.Column="0" Width="44" Height="44" CornerRadius="10" Background="{DynamicResource BgInput}" ClipToBounds="True" HorizontalAlignment="Left" VerticalAlignment="Top">
                                                                        <Grid>
                                                                            <TextBlock Text="&#xE719;" FontFamily="Segoe MDL2 Assets" FontSize="20" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                                            <Image Tag="{Binding ProductId}" Width="44" Height="44" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                                        </Grid>
                                                                    </Border>
                                                                    <StackPanel Grid.Column="1" Margin="8,0,0,0">
                                                                        <TextBlock Text="{Binding Title}" FontSize="12.5" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis"/>
                                                                        <TextBlock Text="{Binding Publisher}" FontSize="11" Foreground="{DynamicResource TextMuted}" TextTrimming="CharacterEllipsis" Margin="0,1,0,0"/>
                                                                        <StackPanel Orientation="Horizontal" Margin="0,3,0,0">
                                                                            <Border Background="#064E3B" CornerRadius="5" Padding="5,1" Margin="0,0,5,0"><TextBlock Text="{Binding Price}" FontSize="10" FontWeight="SemiBold" Foreground="#6EE7B7"/></Border>
                                                                            <TextBlock Text="{Binding RatingBadge}" FontSize="10.5" Foreground="#FBBF24" VerticalAlignment="Center"/>
                                                                        </StackPanel>
                                                                    </StackPanel>
                                                                </Grid>
                                                                <TextBlock Grid.Row="1" Text="{Binding Description}" FontSize="10.5" Foreground="{DynamicResource TextMuted}" TextTrimming="CharacterEllipsis" MaxHeight="20" Margin="0,7,0,0"/>
                                                            </Grid>
                                                        </Border>
                                                    </DataTemplate>
                                                </ListBox.ItemTemplate>
                                            </ListBox>

                                            <DataGrid x:Name="GridRgFiles" AutoGenerateColumns="False" CanUserAddRows="False"
                                                      Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                                      BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                                      HeadersVisibility="Column" ColumnHeaderHeight="30" RowHeight="32" FlowDirection="LeftToRight">
                                                <DataGrid.Columns>
                                                    <DataGridCheckBoxColumn Header="" Binding="{Binding Selected, UpdateSourceTrigger=PropertyChanged}" Width="34"/>
                                                    <DataGridTemplateColumn Header="" Width="36" IsReadOnly="True">
                                                        <DataGridTemplateColumn.CellTemplate>
                                                            <DataTemplate>
                                                                <Grid Width="22" Height="22" HorizontalAlignment="Center" VerticalAlignment="Center">
                                                                    <TextBlock Text="{Binding RowGlyph}" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{Binding RowGlyphColor}" Visibility="{Binding RowGlyphVis}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                                    <Image Tag="{Binding RowIconId}" Width="22" Height="22" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                                </Grid>
                                                            </DataTemplate>
                                                        </DataGridTemplateColumn.CellTemplate>
                                                    </DataGridTemplateColumn>
                                                    <DataGridTextColumn Header="File" Binding="{Binding FileName}" IsReadOnly="True" Width="2*"/>
                                                    <DataGridTextColumn Header="Arch" Binding="{Binding Arch}" IsReadOnly="True" Width="62"/>
                                                    <DataGridTextColumn Header="Size" Binding="{Binding SizeText}" IsReadOnly="True" Width="84"/>
                                                    <DataGridTextColumn Header="Type" Binding="{Binding Kind}" IsReadOnly="True" Width="118"/>
                                                    <DataGridTextColumn Header="SHA-1" Binding="{Binding Sha1}" IsReadOnly="True" Width="105"/>
                                                </DataGrid.Columns>
                                            </DataGrid>
                                        </Grid>

                                        <Grid Grid.Row="4" Margin="0,10,0,0">
                                            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                                            <TextBlock x:Name="TxtRgStatus" Grid.Row="0" Text="" FontSize="12" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,0,0,8"/>
                                            <WrapPanel Grid.Row="1" Orientation="Horizontal">
                                                <Button x:Name="BtnRgInstallChecked" Style="{StaticResource AccentButton}" Content="Install Selected" Padding="13,7" Margin="0,0,8,4" IsEnabled="False"/>
                                                <Button x:Name="BtnRgSaveOffline" Style="{StaticResource FluentButton}" Content="Save Selected to OfflineApps" Padding="12,7" Margin="0,0,8,4" IsEnabled="False"/>
                                                <Button x:Name="BtnRgCopyLink" Style="{StaticResource FluentButton}" Content="Copy Direct Link" Padding="12,7" Margin="0,0,0,4" IsEnabled="False"/>
                                            </WrapPanel>
                                        </Grid>
                                    </Grid>
                                </Grid>

                                <!-- Right: my pack -->
                                <Border Grid.Row="1" Grid.Column="2" Style="{StaticResource CardBorder}" Padding="10">
                                    <Grid>
                                        <Grid.RowDefinitions>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="*"/>
                                            <RowDefinition Height="Auto"/>
                                        </Grid.RowDefinitions>
                                        <StackPanel Margin="0,0,0,8">
                                            <TextBlock x:Name="TxtWsPackTitle" Text="My pack (0)" FontSize="15" FontWeight="SemiBold"/>
                                            <TextBlock x:Name="TxtWsPackHint" Text="" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                        <ListBox x:Name="LstWsPack" Grid.Row="1" Background="Transparent" BorderThickness="0" SelectionMode="Extended" HorizontalContentAlignment="Stretch" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
                                            <ListBox.ItemTemplate>
                                                <DataTemplate>
                                                    <Grid Margin="0,3" FlowDirection="LeftToRight">
                                                        <Grid.ColumnDefinitions>
                                                            <ColumnDefinition Width="30"/>
                                                            <ColumnDefinition Width="*"/>
                                                        </Grid.ColumnDefinitions>
                                                        <Grid Width="26" Height="26" VerticalAlignment="Center">
                                                            <Border CornerRadius="6" Background="{DynamicResource AccentSoft}" Visibility="{Binding LetterVis}">
                                                                <TextBlock Text="{Binding Letter}" HorizontalAlignment="Center" VerticalAlignment="Center" FontWeight="Bold" FontSize="12" Foreground="{DynamicResource AccentBrush}"/>
                                                            </Border>
                                                            <Image Source="{Binding IconUrl}" Width="26" Height="26" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <StackPanel Grid.Column="1" Margin="8,0,0,0">
                                                            <TextBlock Text="{Binding Name}" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis"/>
                                                            <TextBlock Text="{Binding SubLine}" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextTrimming="CharacterEllipsis"/>
                                                        </StackPanel>
                                                    </Grid>
                                                </DataTemplate>
                                            </ListBox.ItemTemplate>
                                        </ListBox>
                                        <StackPanel Grid.Row="2" Margin="0,8,0,0">
                                            <UniformGrid Columns="3" Margin="0,0,0,6">
                                                <Button x:Name="BtnWsRemove" Style="{StaticResource FluentButton}" Content="Remove" FontSize="11.5" Padding="4,5" Margin="0,0,3,0"/>
                                                <Button x:Name="BtnWsClear" Style="{StaticResource FluentButton}" Content="Clear" FontSize="11.5" Padding="4,5" Margin="1.5,0,1.5,0"/>
                                                <Button x:Name="BtnWsImport" Style="{StaticResource FluentButton}" Content="Import" FontSize="11.5" Padding="4,5" Margin="3,0,0,0"/>
                                            </UniformGrid>
                                            <Button x:Name="BtnWsInstallPack" Style="{StaticResource AccentButton}" Padding="10,8" HorizontalAlignment="Stretch" HorizontalContentAlignment="Center" Margin="0,0,0,6">
                                                <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                                    <TextBlock Text="&#xE896;" FontFamily="Segoe MDL2 Assets" FontSize="13" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                    <TextBlock x:Name="TxtWsInstallPack" Text="Install the whole pack" VerticalAlignment="Center"/>
                                                </StackPanel>
                                            </Button>
                                            <UniformGrid Columns="2">
                                                <Button x:Name="BtnWsExport" Style="{StaticResource FluentButton}" Content="Save as script" FontSize="11.5" Padding="4,5" Margin="0,0,3,0"/>
                                                <Button x:Name="BtnWsCopyCmd" Style="{StaticResource FluentButton}" Content="Copy command" FontSize="11.5" Padding="4,5" Margin="3,0,0,0"/>
                                            </UniformGrid>
                                        </StackPanel>
                                    </Grid>
                                </Border>
                            </Grid>

                            <StackPanel x:Name="AppsCatalogTop" Grid.Row="1" Margin="0,0,0,10" Visibility="Collapsed">
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                                    <Button x:Name="BtnAppsSelectAll" Style="{StaticResource FluentButton}" Content="Select All" Margin="0,0,6,0" Padding="10,6"/>
                                    <Button x:Name="BtnAppsTechPack" Style="{StaticResource FluentButton}" Content="Select Tech Pack" Margin="0,0,6,0" Padding="10,6"/>
                                    <Button x:Name="BtnAppsClearAll" Style="{StaticResource FluentButton}" Content="Clear Selection" Margin="0,0,6,0" Padding="10,6"/>
                                    <Button x:Name="BtnAppsInstall" Style="{StaticResource AccentButton}" Content="Install Selected" Margin="0,0,6,0" Padding="10,6"/>
                                    <Button x:Name="BtnAppsBulkUninstall" Style="{StaticResource FluentButton}" Content="Bulk uninstall…" Margin="0,0,6,0" Padding="10,6"/>
                                    <Button x:Name="BtnAppsDownloadOffline" Style="{StaticResource FluentButton}" Content="Download for Offline" Margin="0,0,10,0" Padding="10,6"/>
                                    <TextBox x:Name="TxtAppsSearch" Width="150" Height="28" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,4" FontSize="12" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                                    <TextBlock x:Name="TxtAppsSelectedCount" Text="Selected: 0" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                </StackPanel>
                                <StackPanel Orientation="Horizontal">
                                    <Button x:Name="BtnAppsWinstallOpen" Style="{StaticResource FluentButton}" Content="Browse winstall.app" Padding="10,5" FontSize="12" Margin="0,0,6,0"/>
                                    <Button x:Name="BtnAppsWinstallImport" Style="{StaticResource FluentButton}" Content="Run winstall Cmd/JSON" Padding="10,5" FontSize="12" Margin="0,0,6,0"/>
                                    <Button x:Name="BtnAppsWinstallExport" Style="{StaticResource FluentButton}" Content="Export winstall .ps1" Padding="10,5" FontSize="12"/>
                                </StackPanel>
                            </StackPanel>

                            <ScrollViewer x:Name="AppsCatalogScroll" Grid.Row="2" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
                                <StackPanel>
                                    <TextBlock x:Name="TxtAppsSysinternalsGroup" Text="Sysinternals &amp; BSOD Forensics" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,0,0,8"/>
                                    <WrapPanel x:Name="PanelSysinternalsApps" Margin="0,0,0,14"/>
                                    <TextBlock x:Name="TxtAppsHardwareGroup" Text="Hardware, SMART &amp; Stress Testing" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,0,0,8"/>
                                    <WrapPanel x:Name="PanelHardwareApps" Margin="0,0,0,14"/>
                                    <TextBlock x:Name="TxtAppsNetBootGroup" Text="Network, Remote &amp; Boot USB" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,0,0,8"/>
                                    <WrapPanel x:Name="PanelNetBootApps" Margin="0,0,0,14"/>
                                    <TextBlock x:Name="TxtAppsGitHubGroup" Text="GitHub Open-Source IT Suite" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,0,0,8"/>
                                    <WrapPanel x:Name="PanelGitHubApps" Margin="0,0,0,14"/>
                                    <TextBlock x:Name="TxtAppsStoreGroup" Text="Microsoft Store Apps" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,0,0,8"/>
                                    <WrapPanel x:Name="PanelStoreApps" Margin="0,0,0,14"/>
                                    <TextBlock x:Name="TxtAppsFreewareGroup" Text="Essential Freeware &amp; Cleanup" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,0,0,8"/>
                                    <WrapPanel x:Name="PanelFreewareApps"/>
                                </StackPanel>
                            </ScrollViewer>
                        </Grid>
                </Border>

                <!-- PAGE 2: MICROSOFT OFFICE -->
                <Border x:Name="PageOffice" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>

                            <Grid Grid.Row="0" Margin="0,0,0,12">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                    <Grid>
                                        <TextBlock x:Name="FallbackOfficeHeader" Text="&#xF000;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        <Image x:Name="ImgOfficeHeaderIcon" Width="28" Height="28" RenderOptions.BitmapScalingMode="HighQuality" VerticalAlignment="Center" HorizontalAlignment="Center"/>
                                    </Grid>
                                </Border>
                                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtOfficeHeader" Text="Microsoft Office Deployment" FontSize="22" FontWeight="SemiBold" TextWrapping="Wrap"/>
                                    <TextBlock x:Name="TxtOfficeSubheader" Text="Powered by ODT..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                                </StackPanel>
                                <Border x:Name="BadgeOfficeStatus" Grid.Column="2" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="12,6" VerticalAlignment="Center" Margin="10,0,0,0" MaxWidth="360">
                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                        <Ellipse x:Name="DotOfficeStatus" Width="8" Height="8" Fill="#8B7CF6" Margin="0,0,8,0" VerticalAlignment="Center"/>
                                        <TextBlock x:Name="TxtOfficeStatusBadge" Text="Checking installed Office..." FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                                    </StackPanel>
                                </Border>
                            </Grid>

                            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="1.15*"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>

                                    <!-- Left: Configuration & Presets Card -->
                                    <Border Grid.Column="0" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="0,0,8,0">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                                <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                                    <TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                </Border>
                                                <TextBlock x:Name="TxtOfficeConfigTitle" Text="Deployment &amp; Licensing Settings" FontSize="14" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>

                                            <WrapPanel Margin="0,0,0,8">
                                                <Button x:Name="BtnOfficePreset365" Style="{StaticResource PillButton}" Margin="0,0,5,5" Padding="9,4">
                                                    <StackPanel Orientation="Horizontal">
                                                        <TextBlock Text="&#xE774;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="#3B82F6" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="TxtOfficePreset365" Text="Preset: M365 Business" FontSize="11" VerticalAlignment="Center"/>
                                                    </StackPanel>
                                                </Button>
                                                <Button x:Name="BtnOfficePreset2024" Style="{StaticResource PillButton}" Margin="0,0,5,5" Padding="9,4">
                                                    <StackPanel Orientation="Horizontal">
                                                        <TextBlock Text="&#xE7B8;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="#10B981" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="TxtOfficePreset2024" Text="Preset: LTSC 2024 ProPlus" FontSize="11" VerticalAlignment="Center"/>
                                                    </StackPanel>
                                                </Button>
                                                <Button x:Name="BtnOfficePresetHome" Style="{StaticResource PillButton}" Margin="0,0,5,5" Padding="9,4">
                                                    <StackPanel Orientation="Horizontal">
                                                        <TextBlock Text="&#xE80F;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="#F59E0B" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="TxtOfficePresetHome" Text="Preset: 2021 Home &amp; Student" FontSize="11" VerticalAlignment="Center"/>
                                                    </StackPanel>
                                                </Button>
                                                <Button x:Name="BtnOfficePresetProBundle" Style="{StaticResource PillButton}" Margin="0,0,0,5" Padding="9,4">
                                                    <StackPanel Orientation="Horizontal">
                                                        <TextBlock Text="&#xE8F1;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="#8B5CF6" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="TxtOfficePresetProBundle" Text="Preset: 2024 Pro + Project + Visio" FontSize="11" VerticalAlignment="Center"/>
                                                    </StackPanel>
                                                </Button>
                                            </WrapPanel>

                                            <Grid Margin="0,0,0,8">
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="*"/>
                                                </Grid.ColumnDefinitions>
                                                <StackPanel Grid.Column="0" Margin="0,0,8,0">
                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,3">
                                                        <TextBlock Text="&#xE7C3;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="LblOfficeVersion" Text="Office Version" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                                    </StackPanel>
                                                    <ComboBox x:Name="CmbOfficeVersion" Height="31" Margin="0,0,0,7"/>

                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,3">
                                                        <TextBlock Text="&#xE8EC;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#10B981" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="LblOfficeEdition" Text="Edition" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                                    </StackPanel>
                                                    <ComboBox x:Name="CmbOfficeEdition" Height="31" Margin="0,0,0,7"/>

                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,3">
                                                        <TextBlock Text="&#xE775;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#3B82F6" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="LblOfficeLanguage" Text="Language" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                                    </StackPanel>
                                                    <ComboBox x:Name="CmbOfficeLanguage" Height="31" IsTextSearchEnabled="True" MaxDropDownHeight="360"/>
                                                </StackPanel>

                                                <StackPanel Grid.Column="1" Margin="8,0,0,0">
                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,3">
                                                        <TextBlock Text="&#xE7F8;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#F59E0B" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="LblOfficeArch" Text="Architecture" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                                    </StackPanel>
                                                    <ComboBox x:Name="CmbOfficeArch" Height="31" Margin="0,0,0,7"/>

                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,3">
                                                        <TextBlock Text="&#xE896;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#A855F7" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="LblOfficeMode" Text="Deployment Mode" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                                    </StackPanel>
                                                    <ComboBox x:Name="CmbOfficeMode" Height="31" Margin="0,0,0,7"/>

                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,3">
                                                        <TextBlock Text="&#xE8D7;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#FBBF24" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="LblOfficeProductKey" Text="Product Key (Optional)" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                                    </StackPanel>
                                                    <TextBox x:Name="TxtOfficeProductKey" Height="31" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,4" FontSize="12" FontFamily="Consolas" CharacterCasing="Upper" FlowDirection="LeftToRight" ToolTip="XXXXX-XXXXX-XXXXX-XXXXX-XXXXX"/>
                                                </StackPanel>
                                            </Grid>

                                            <!-- Additional Products: Project / Visio / Proofing -->
                                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,8">
                                                <StackPanel>
                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                                                        <TextBlock Text="&#xE7B8;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#10B981" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="TxtOfficeAddonsTitle" Text="Additional Products (Project &amp; Visio)" FontSize="12" FontWeight="Bold" VerticalAlignment="Center"/>
                                                    </StackPanel>
                                                    <Grid Margin="0,0,0,6">
                                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                                        <StackPanel Grid.Column="0" Margin="0,0,6,0">
                                                            <TextBlock x:Name="LblOfficeProject" Text="Microsoft Project (Add-on / Standalone)" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,3"/>
                                                            <ComboBox x:Name="CmbOfficeProject" Height="30"/>
                                                        </StackPanel>
                                                        <StackPanel Grid.Column="1" Margin="6,0,0,0">
                                                            <TextBlock x:Name="LblOfficeVisio" Text="Microsoft Visio (Add-on / Standalone)" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,3"/>
                                                            <ComboBox x:Name="CmbOfficeVisio" Height="30"/>
                                                        </StackPanel>
                                                    </Grid>
                                                    <WrapPanel Orientation="Horizontal">
                                                        <CheckBox x:Name="ChkOfficeAddonsOnly" Content="Install Project / Visio only (skip core Office suite)" FontSize="11" Margin="0,0,12,2"/>
                                                        <CheckBox x:Name="ChkOfficeProofing" Content="Include Proofing Tools pack" FontSize="11" Margin="0,0,0,2"/>
                                                    </WrapPanel>
                                                </StackPanel>
                                            </Border>

                                            <!-- Installation Behavior & Repair -->
                                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8">
                                                <StackPanel>
                                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                                                        <TextBlock Text="&#xE90F;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                        <TextBlock x:Name="TxtOfficeBehaviorTitle" Text="Installation Behavior &amp; Repair" FontSize="12" FontWeight="Bold" VerticalAlignment="Center"/>
                                                    </StackPanel>
                                                    <WrapPanel Orientation="Horizontal" Margin="0,0,0,6">
                                                        <CheckBox x:Name="ChkOfficeSilent" Content="Silent unattended install (Level=None)" FontSize="11" Margin="0,0,12,3"/>
                                                        <CheckBox x:Name="ChkOfficeRemoveMsi" Content="Auto-remove legacy MSI Office" IsChecked="True" FontSize="11" Margin="0,0,12,3"/>
                                                        <CheckBox x:Name="ChkOfficeUpdates" Content="Enable automatic Office updates" IsChecked="True" FontSize="11" Margin="0,0,0,3"/>
                                                    </WrapPanel>
                                                    <WrapPanel Orientation="Horizontal">
                                                        <Button x:Name="BtnOfficeQuickRepair" Style="{StaticResource FluentButton}" Content="Quick Repair" Padding="10,4" FontSize="11" Margin="0,0,8,0"/>
                                                        <Button x:Name="BtnOfficeFullRepair" Style="{StaticResource FluentButton}" Content="Online Full Repair" Padding="10,4" FontSize="11"/>
                                                    </WrapPanel>
                                                </StackPanel>
                                            </Border>
                                        </StackPanel>
                                    </Border>

                                    <!-- Right: Interactive Visual App Suite (10 Official Icons) + Live XML Preview -->
                                    <Border Grid.Column="1" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="8,0,0,0">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                                <Border Width="28" Height="28" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                                    <TextBlock Text="&#xE71D;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                                </Border>
                                                <TextBlock x:Name="TxtOfficePreviewTitle" Text="Included Suite Apps &amp; Live Summary" FontSize="14.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtOfficeTilesHint" Text="Click an app below to include/exclude it, or toggle Project &amp; Visio:" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,9" TextWrapping="Wrap"/>

                                            <UniformGrid Columns="6" Margin="0,0,0,10" FlowDirection="LeftToRight">
                                                <Border x:Name="TileOfficeWord" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="0,0,3,5" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeWord" Width="28" Height="28" CornerRadius="8" Background="#185ABD"><TextBlock Text="W" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeWord" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppWord" Text="Word" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeExcel" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,3,5" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeExcel" Width="28" Height="28" CornerRadius="8" Background="#107C41"><TextBlock Text="X" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeExcel" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppExcel" Text="Excel" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficePpt" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="1,7" Margin="2,0,3,5" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficePpt" Width="28" Height="28" CornerRadius="8" Background="#C43E1C"><TextBlock Text="P" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficePpt" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppPowerPoint" Text="PowerPoint" FontSize="9" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeOutlook" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,3,5" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeOutlook" Width="28" Height="28" CornerRadius="8" Background="#0078D4"><TextBlock Text="O" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeOutlook" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppOutlook" Text="Outlook" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeOneNote" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,3,5" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeOneNote" Width="28" Height="28" CornerRadius="8" Background="#7719AA"><TextBlock Text="N" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeOneNote" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppOneNote" Text="OneNote" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeAccess" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,0,5" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeAccess" Width="28" Height="28" CornerRadius="8" Background="#A4373A"><TextBlock Text="A" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeAccess" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppAccess" Text="Access" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficePublisher" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="0,0,3,0" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficePublisher" Width="28" Height="28" CornerRadius="8" Background="#077568"><TextBlock Text="Pub" Foreground="#FFFFFF" FontWeight="Bold" FontSize="10" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficePublisher" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppPublisher" Text="Publisher" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeTeams" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,3,0" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeTeams" Width="28" Height="28" CornerRadius="8" Background="#6264A7"><TextBlock Text="T" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeTeams" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppTeams" Text="Teams" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeOneDrive" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,3,0" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeOneDrive" Width="28" Height="28" CornerRadius="8" Background="#0364B8"><TextBlock Text="OD" Foreground="#FFFFFF" FontWeight="Bold" FontSize="10" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeOneDrive" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppOneDrive" Text="OneDrive" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeLync" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,3,0" Cursor="Hand">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeLync" Width="28" Height="28" CornerRadius="8" Background="#00708F"><TextBlock Text="S" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeLync" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppLync" Text="Skype Bus." FontSize="9" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeProject" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,3,0" Cursor="Hand" Opacity="0.45">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeProject" Width="28" Height="28" CornerRadius="8" Background="#217346"><TextBlock Text="Prj" Foreground="#FFFFFF" FontWeight="Bold" FontSize="10" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeProject" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppProject" Text="Project" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                                <Border x:Name="TileOfficeVisio" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1.5" CornerRadius="10" Padding="2,7" Margin="2,0,0,0" Cursor="Hand" Opacity="0.45">
                                                    <StackPanel HorizontalAlignment="Center">
                                                        <Grid Width="30" Height="30" Margin="0,0,0,4" HorizontalAlignment="Center">
                                                            <Border x:Name="FallbackOfficeVisio" Width="28" Height="28" CornerRadius="8" Background="#3955A3"><TextBlock Text="V" Foreground="#FFFFFF" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                                            <Image x:Name="ImgOfficeVisio" Width="30" Height="30" RenderOptions.BitmapScalingMode="HighQuality"/>
                                                        </Grid>
                                                        <TextBlock x:Name="TxtOfficeAppVisio" Text="Visio" FontSize="9.5" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                                                    </StackPanel>
                                                </Border>
                                            </UniformGrid>

                                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11,9" Margin="0,0,0,10">
                                                <StackPanel>
                                                    <Grid Margin="0,0,0,4">
                                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                                        <TextBlock x:Name="LblOfficeSumProduct" Text="Product ID / Channel:" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="0,0,8,0"/>
                                                        <TextBlock x:Name="ValOfficeSumProduct" Grid.Column="1" Text="--" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}" FlowDirection="LeftToRight" TextTrimming="CharacterEllipsis"/>
                                                    </Grid>
                                                    <Grid Margin="0,0,0,4">
                                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                                        <TextBlock x:Name="LblOfficeSumAddons" Text="Add-ons &amp; Options:" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="0,0,8,0"/>
                                                        <TextBlock x:Name="ValOfficeSumAddons" Grid.Column="1" Text="--" FontSize="11.5" FontWeight="SemiBold" Foreground="#10B981" TextTrimming="CharacterEllipsis"/>
                                                    </Grid>
                                                    <Grid Margin="0,0,0,4">
                                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                                        <TextBlock x:Name="LblOfficeSumTarget" Text="Target Language &amp; Arch:" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="0,0,8,0"/>
                                                        <TextBlock x:Name="ValOfficeSumTarget" Grid.Column="1" Text="--" FontSize="11.5" FontWeight="SemiBold" FlowDirection="LeftToRight" HorizontalAlignment="Left" TextTrimming="CharacterEllipsis"/>
                                                    </Grid>
                                                    <Grid>
                                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                                        <TextBlock x:Name="LblOfficeSumMode" Text="Execution Mode:" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="0,0,8,0"/>
                                                        <TextBlock x:Name="ValOfficeSumMode" Grid.Column="1" Text="--" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                                    </Grid>
                                                </StackPanel>
                                            </Border>

                                            <!-- Live configuration.xml Preview -->
                                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,8">
                                                <StackPanel>
                                                    <Grid Margin="0,0,0,5">
                                                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                                            <TextBlock Text="&#xE943;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                            <TextBlock x:Name="TxtOfficeLiveXmlTitle" Text="Live configuration.xml Preview" FontSize="11.5" FontWeight="Bold" VerticalAlignment="Center"/>
                                                        </StackPanel>
                                                        <Button x:Name="BtnOfficeCopyXml" Style="{StaticResource MiniIconButton}" Content="Copy XML" FontFamily="Segoe UI" FontSize="11" Padding="8,2" HorizontalAlignment="Right"/>
                                                    </Grid>
                                                    <TextBox x:Name="TxtOfficeXmlLive" IsReadOnly="True" Height="88" FontFamily="Consolas" FontSize="10.5" FlowDirection="LeftToRight" TextWrapping="NoWrap" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" Background="{DynamicResource BgConsoleInner}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="6,4"/>
                                                </StackPanel>
                                            </Border>

                                            <Border Background="{DynamicResource AccentSoft}" CornerRadius="8" Padding="9,6">
                                                <Grid>
                                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                                    <TextBlock Text="&#xEA99;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="{DynamicResource AccentBrush}" Margin="0,1,7,0" VerticalAlignment="Top"/>
                                                    <TextBlock x:Name="TxtOfficeCleanupHint" Grid.Column="1" Text="Temporary ODT setup files are automatically cleaned after deployment finishes." FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
                                                </Grid>
                                            </Border>
                                        </StackPanel>
                                    </Border>
                                </Grid>
                            </ScrollViewer>

                            <WrapPanel Grid.Row="2" Orientation="Horizontal" Margin="0,12,0,0">
                                <Button x:Name="BtnOfficeDeploy" Style="{StaticResource AccentButton}" Content="Start Office Deployment" Margin="0,0,8,6"/>
                                <Button x:Name="BtnOfficeSwitch" Style="{StaticResource FluentButton}" Content="Switch Installed Version (e.g. 365 to 2021)" Margin="0,0,8,6"/>
                                <Button x:Name="BtnOfficePreviewXml" Style="{StaticResource FluentButton}" Content="Preview XML" Margin="0,0,8,6"/>
                                <Button x:Name="BtnOfficeScrub" Style="{StaticResource DangerButton}" Content="Remove / Scrub Existing Office" Margin="0,0,0,6"/>
                            </WrapPanel>
                        </Grid>
                </Border>

                <!-- PAGE 3: OFFLINE REPOSITORY -->
                <Border x:Name="PageOffline" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>

                            <Grid Grid.Row="0" Margin="0,0,0,12">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                    <TextBlock Text="&#xE838;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtOfflineHeader" Text="Offline Repository &amp; USB Mode" FontSize="22" FontWeight="SemiBold"/>
                                    <TextBlock x:Name="TxtOfflineSubheader" Text="Manage local installers..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                                </StackPanel>
                            </Grid>

                            <UniformGrid Grid.Row="1" Columns="3" Margin="0,0,0,12">
                                <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11" Margin="0,0,6,0">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                        <Border Width="34" Height="34" CornerRadius="9" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,10,0">
                                            <TextBlock Text="&#xE838;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                            <TextBlock x:Name="LblOfflinePath" Text="Local Repository Path" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <TextBlock x:Name="ValOfflinePath" Text=".\OfflineApps" FontSize="12.5" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                        </StackPanel>
                                    </Grid>
                                </Border>
                                <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11" Margin="3,0,3,0">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                        <Border Width="34" Height="34" CornerRadius="9" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,10,0">
                                            <TextBlock Text="&#xE7B8;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="#22C55E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                            <TextBlock x:Name="LblOfflineCount" Text="Cached App Packages" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <TextBlock x:Name="ValOfflineCount" Text="0" FontSize="16" FontWeight="Bold" Foreground="#22C55E" Margin="0,1,0,0"/>
                                        </StackPanel>
                                    </Grid>
                                </Border>
                                <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11" Margin="6,0,0,0">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                        <Border Width="34" Height="34" CornerRadius="9" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,10,0">
                                            <TextBlock Text="&#xF000;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="#3B82F6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                            <TextBlock x:Name="LblOfflineOfficeCache" Text="Offline Office Cache" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <TextBlock x:Name="ValOfflineOfficeCache" Text="0 MB" FontSize="14.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" Margin="0,2,0,0"/>
                                        </StackPanel>
                                    </Grid>
                                </Border>
                            </UniformGrid>

                            <StackPanel Grid.Row="2" Margin="0,0,0,10">
                                <CheckBox x:Name="ChkForceOffline" Content="Force Offline Mode" Margin="0,0,0,10"/>
                                <WrapPanel Orientation="Horizontal">
                                    <Button x:Name="BtnOfflineOpenFolder" Style="{StaticResource AccentButton}" Content="Open OfflineApps Folder" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnOfflineOpenOffice" Style="{StaticResource FluentButton}" Content="Open OfflineOffice Folder" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnOfflineRescan" Style="{StaticResource FluentButton}" Content="Rescan Local Cache" Margin="0,0,0,6"/>
                                </WrapPanel>
                            </StackPanel>

                            <Grid Grid.Row="3">
                                <DataGrid x:Name="GridOfflineFiles" AutoGenerateColumns="True" IsReadOnly="True"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                          HeadersVisibility="Column" ColumnHeaderHeight="32" RowHeight="28"/>
                                <Border x:Name="OfflineEmptyCard" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="24" VerticalAlignment="Center" HorizontalAlignment="Center" MaxWidth="560">
                                    <StackPanel HorizontalAlignment="Center">
                                        <Border Width="48" Height="48" CornerRadius="14" Background="{DynamicResource AccentSoft}" Margin="0,0,0,12" HorizontalAlignment="Center">
                                            <TextBlock Text="&#xE838;" FontFamily="Segoe MDL2 Assets" FontSize="22" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <TextBlock x:Name="TxtOfflineEmptyTitle" Text="No offline app installers cached yet" FontSize="15.5" FontWeight="SemiBold" HorizontalAlignment="Center" TextAlignment="Center"/>
                                        <TextBlock x:Name="TxtOfflineEmptyDesc" Text="Place .exe/.msi installers in OfflineApps, or open Software &amp; Store / Office to stage packages for air-gapped USB installs." FontSize="12.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" TextAlignment="Center" Margin="0,6,0,14"/>
                                        <WrapPanel HorizontalAlignment="Center">
                                            <Button x:Name="BtnOfflineGoWinstall" Style="{StaticResource FluentButton}" Margin="0,0,8,4">
                                                <StackPanel Orientation="Horizontal">
                                                    <TextBlock Text="&#xE71D;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                    <TextBlock x:Name="TxtOfflineQuickWinstall" Text="Open Software &amp; Store" VerticalAlignment="Center"/>
                                                </StackPanel>
                                            </Button>
                                            <Button x:Name="BtnOfflineGoOffice" Style="{StaticResource FluentButton}" Margin="0,0,0,4">
                                                <StackPanel Orientation="Horizontal">
                                                    <TextBlock Text="&#xF000;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#3B82F6" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                    <TextBlock x:Name="TxtOfflineQuickOffice" Text="Open Office Deployment" VerticalAlignment="Center"/>
                                                </StackPanel>
                                            </Button>
                                        </WrapPanel>
                                    </StackPanel>
                                </Border>
                            </Grid>
                        </Grid>
                </Border>

                <!-- PAGE 4: SYSTEM TOOLS -->
                <Border x:Name="PageSysTools" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                        <ScrollViewer VerticalScrollBarVisibility="Auto">
                            <StackPanel>
                                <Grid Margin="0,0,0,12">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                        <TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="TxtSysHeader" Text="Quick System Tools &amp; Repair" FontSize="22" FontWeight="SemiBold"/>
                                        <TextBlock x:Name="TxtSysSubheader" Text="System integrity repair..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Grid>

                                <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                    <TextBlock Text="&#xE90F;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="TxtSysRepairGroup" Text="Windows Integrity &amp; Repair" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                </StackPanel>
                                <Border Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="10" Padding="12,9" Margin="0,0,0,12">
                                    <Grid>
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="Auto"/>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="Auto"/>
                                            <ColumnDefinition Width="Auto"/>
                                        </Grid.ColumnDefinitions>
                                        <TextBlock Text="&#xE777;" FontFamily="Segoe MDL2 Assets" FontSize="18" Foreground="#6EE7B7" VerticalAlignment="Center" Margin="0,0,10,0"/>
                                        <CheckBox x:Name="ChkSysAutoRestore" Grid.Column="1" IsChecked="True" Foreground="#ECFDF5" FontWeight="SemiBold" FontSize="12.5" VerticalAlignment="Center" Content="Auto-create System Restore Point before Debloat, Tweaks, WinUtil &amp; Update Reset (Recommended)"/>
                                        <Button x:Name="BtnSysRestorePt" Grid.Column="2" Style="{StaticResource AccentButton}" Background="#10B981" BorderBrush="#34D399" Content="Create Restore Point Now" Padding="11,6" Margin="10,0,0,0" VerticalAlignment="Center"/>
                                        <Button x:Name="BtnSysRstrui" Grid.Column="3" Style="{StaticResource FluentButton}" Content="Open System Restore (rstrui)" Padding="10,6" Margin="6,0,0,0" VerticalAlignment="Center"/>
                                    </Grid>
                                </Border>
                                <UniformGrid Columns="3" Margin="0,0,0,14">
                                    <Button x:Name="BtnSysSfc" Style="{StaticResource AccentButton}" Margin="0,0,8,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xE90F;" FontFamily="Segoe MDL2 Assets" FontSize="14" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysSfc" Text="Run SFC Scan" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysSfcDesc" Text="sfc /scannow" FontSize="11" Foreground="{DynamicResource AccentOnText}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysDism" Style="{StaticResource AccentButton}" Margin="4,0,4,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xE896;" FontFamily="Segoe MDL2 Assets" FontSize="14" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysDism" Text="Run DISM RestoreHealth" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysDismDesc" Text="DISM /RestoreHealth" FontSize="11" Foreground="{DynamicResource AccentOnText}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysDismClean" Style="{StaticResource FluentButton}" Margin="8,0,0,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xE74D;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysDismClean" Text="DISM Cleanup" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysDismCleanDesc" Text="StartComponentCleanup" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysWinUpdateReset" Style="{StaticResource FluentButton}" Margin="0,0,8,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xE72C;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysWinUpdateReset" Text="Reset Windows Update" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysWinUpdateResetDesc" Text="SoftwareDistribution &amp; catroot2" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysChkdsk" Style="{StaticResource FluentButton}" Margin="4,0,4,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xEDA2;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysChkdsk" Text="Check Disk (Scan)" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysChkdskDesc" Text="chkdsk /scan" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysClearTemp" Style="{StaticResource FluentButton}" Margin="8,0,0,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xEA99;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysClearTemp" Text="Clear Temp Cache" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysClearTempDesc" Text="Clean %TEMP% &amp; Windows\Temp" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysBatteryReport" Style="{StaticResource FluentButton}" Margin="0,0,8,0" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xE83F;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysBatteryReport" Text="Battery Report" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysBatteryReportDesc" Text="powercfg /batteryreport" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysUpdate" Style="{StaticResource FluentButton}" Margin="4,0,4,0" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xE895;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysUpdate" Text="Windows Update" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysUpdateDesc" Text="ms-settings:windowsupdate" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysWinUtil" Style="{StaticResource FluentButton}" Margin="8,0,0,8" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysWinUtil" Text="Chris Titus WinUtil" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysWinUtilDesc" Text="GitHub open-source Windows utility" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysDebloatAll" Style="{StaticResource AccentButton}" Background="#059669" BorderBrush="#34D399" Margin="0,0,8,0" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xEA18;" FontFamily="Segoe MDL2 Assets" FontSize="14" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysDebloatAll" Text="Safe Windows Debloat" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysDebloatAllDesc" Text="Remove bloatware, telemetry, Bing" FontSize="11" Foreground="#D1FAE5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnSysDebloatTweaks" Style="{StaticResource FluentButton}" Margin="4,0,4,0" HorizontalContentAlignment="Stretch" Padding="12">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="&#xEC50;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="TxtSysDebloatTweaks" Text="Privacy &amp; Classic Explorer" FontWeight="Bold" VerticalAlignment="Center"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtSysDebloatTweaksDesc" Text="Telemetry/Ads + Classic right-click" FontSize="11" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Button>
                                </UniformGrid>

                                <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                    <TextBlock Text="&#xE912;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="TxtSysConsolesGroup" Text="Administrative Consoles" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                </StackPanel>
                                <WrapPanel Margin="0,0,0,14">
                                    <Button x:Name="BtnSysTaskMgr" Style="{StaticResource FluentButton}" Content="Task Manager" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysDevMgmt" Style="{StaticResource FluentButton}" Content="Device Manager" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysServices" Style="{StaticResource FluentButton}" Content="Services" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysDiskMgmt" Style="{StaticResource FluentButton}" Content="Disk Management" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysEventVwr" Style="{StaticResource FluentButton}" Content="Event Viewer" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysResMon" Style="{StaticResource FluentButton}" Content="Resource Monitor" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysPerfMon" Style="{StaticResource FluentButton}" Content="Performance Monitor" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysRegedit" Style="{StaticResource FluentButton}" Content="Registry Editor" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysGpedit" Style="{StaticResource FluentButton}" Content="Group Policy" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysMsinfo" Style="{StaticResource FluentButton}" Content="System Info" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysDxdiag" Style="{StaticResource FluentButton}" Content="DirectX Diag" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysMdsched" Style="{StaticResource FluentButton}" Content="Memory Diagnostic" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysControl" Style="{StaticResource FluentButton}" Content="Control Panel" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysAppWiz" Style="{StaticResource FluentButton}" Content="Programs &amp; Features" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysProtectCfg" Style="{StaticResource FluentButton}" Content="System Restore / Protection" Margin="0,0,8,8"/>
                                </WrapPanel>

                                <StackPanel Orientation="Horizontal" Margin="0,12,0,6">
                                    <TextBlock Text="&#xE895;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="TxtSysUpdatesGroup" Text="Windows &amp; App Update Control" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                </StackPanel>
                                <TextBlock x:Name="TxtWuStatusBadge" Text="Active" FontSize="11.5" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,6"/>
                                <WrapPanel Margin="0,0,0,14">
                                    <Button x:Name="BtnSysWuPause" Style="{StaticResource FluentButton}" Content="Pause WU (35 Days)" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysWuResume" Style="{StaticResource FluentButton}" Content="Resume WU" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysWuBlockDrv" Style="{StaticResource FluentButton}" Content="Block Driver Updates" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysWuAllowDrv" Style="{StaticResource FluentButton}" Content="Allow Driver Updates" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysWuNoReboot" Style="{StaticResource FluentButton}" Content="Disable Auto-Reboot" Margin="0,0,8,8"/>
                                    <Button x:Name="BtnSysWingetUpgrade" Style="{StaticResource AccentButton}" Content="Update All Apps (winget)" Margin="0,0,8,8"/>
                                </WrapPanel>

                                <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                    <TextBlock Text="&#xE7E8;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="#F87171" Margin="0,0,7,0" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="TxtSysPowerGroup" Text="Power &amp; Firmware" FontSize="13.5" FontWeight="Bold" Foreground="#F87171" VerticalAlignment="Center"/>
                                </StackPanel>
                                <WrapPanel Orientation="Horizontal">
                                    <Button x:Name="BtnSysRestart" Style="{StaticResource FluentButton}" Content="Restart PC" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnSysShutdown" Style="{StaticResource DangerButton}" Content="Shut Down PC" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnSysUefi" Style="{StaticResource FluentButton}" Content="Restart to UEFI / BIOS" Margin="0,0,8,6"/>
                                    <Button x:Name="BtnSysAdvStartup" Style="{StaticResource FluentButton}" Content="Advanced Startup / Safe Mode" Margin="0,0,0,6"/>
                                </WrapPanel>
                            </StackPanel>
                        </ScrollViewer>
                </Border>

                <!-- PAGE 5: DEEP DIAGNOSTICS (BSOD & SYSTEM INTERNALS) -->
                <Border x:Name="PageDiagnostics" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>

                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>
                            <Grid Grid.ColumnSpan="2">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                    <TextBlock Text="&#xE9D9;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtDiagHeader" Text="Deep System &amp; BSOD Diagnostics" FontSize="22" FontWeight="SemiBold"/>
                                    <TextBlock x:Name="TxtDiagSubheader" Text="Single-screen health analysis..." FontSize="12" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                                </StackPanel>
                            </Grid>
                            <WrapPanel Grid.Row="1" Orientation="Horizontal" Margin="0,10,0,0">
                                <Button x:Name="BtnDiagScan" Style="{StaticResource AccentButton}" Content="Run Full Deep Scan" Margin="0,0,8,4"/>
                                <Button x:Name="BtnDiagAutoFix" Style="{StaticResource AccentButton}" Background="#059669" BorderBrush="#34D399" Content="Scan &amp; Auto-Fix" Margin="0,0,8,4"/>
                                <Button x:Name="BtnDiagExport" Style="{StaticResource FluentButton}" Content="Export Report (.txt)" Margin="0,0,8,4"/>
                                <Button x:Name="BtnDiagMinidump" Style="{StaticResource FluentButton}" Content="Open Minidump Folder" Margin="0,0,0,4"/>
                            </WrapPanel>
                        </Grid>

                        <!-- 5 KPI CARDS -->
                        <UniformGrid Grid.Row="1" Columns="5" Margin="0,0,0,10">
                            <Border x:Name="CardDiagHealth" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="0,0,6,0">
                                <StackPanel>
                                    <TextBlock x:Name="LblDiagHealth" Text="Health Score" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                    <TextBlock x:Name="ValDiagHealth" Text="-- / 100" FontSize="15" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,2,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="3,0,3,0">
                                <StackPanel>
                                    <TextBlock x:Name="LblDiagBsod" Text="BSOD &amp; Crashes" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                    <TextBlock x:Name="ValDiagBsod" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                                </StackPanel>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="3,0,3,0">
                                <StackPanel>
                                    <TextBlock x:Name="LblDiagHardware" Text="Storage &amp; Devices" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                    <TextBlock x:Name="ValDiagHardware" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                                </StackPanel>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="3,0,3,0">
                                <StackPanel>
                                    <TextBlock x:Name="LblDiagResources" Text="CPU &amp; RAM" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                    <TextBlock x:Name="ValDiagResources" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                                </StackPanel>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="6,0,0,0">
                                <StackPanel>
                                    <TextBlock x:Name="LblDiagServices" Text="Services &amp; Reboot" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                    <TextBlock x:Name="ValDiagServices" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                                </StackPanel>
                            </Border>
                        </UniformGrid>

                        <!-- AI DIAGNOSTIC AGENT BANNER (ROW 2) -->
                        <Border Grid.Row="2" Background="{DynamicResource AccentSoft}" BorderBrush="{DynamicResource AccentBrush}" BorderThickness="1" CornerRadius="12" Padding="14,10" Margin="0,0,0,10">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <StackPanel Grid.Column="0" Margin="0,0,12,0">
                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                        <TextBlock Text="&#xE99A;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                        <TextBlock x:Name="TxtAiPanelTitle" Text="AI Diagnostic Agent (Offline / Zero API Required)" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                        <TextBlock x:Name="TxtAiModeBadge" Text="" FontSize="11" Foreground="{DynamicResource TextMuted}" Margin="10,0,0,0" VerticalAlignment="Center"/>
                                    </StackPanel>
                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                        <TextBox x:Name="TxtAiPrompt" Width="390" Height="28" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,4" FontSize="12" Margin="0,0,6,0" ToolTip="Describe issue (e.g. PC is running slow)..."/>
                                        <Button x:Name="BtnAiAnalyze" Style="{StaticResource AccentButton}" Content="Ask AI &amp; Run Checks" Padding="10,5" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnAiMarkWorked" Style="{StaticResource FluentButton}" Content="Mark Fix Worked" Padding="10,5" Margin="0,0,6,0"/>
                                        <PasswordBox x:Name="TxtGeminiApiKey" Width="110" Height="28" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" Padding="6,4" ToolTip="Optional Gemini Key (Not Required)"/>
                                    </StackPanel>
                                    <TextBlock x:Name="TxtAiSummary" Text="Type a symptom (e.g. 'PC is running slow')..." FontSize="11.5" Foreground="{DynamicResource TextPrimary}" TextWrapping="Wrap"/>
                                </StackPanel>
                            </Grid>
                        </Border>

                        <!-- SINGLE-SCREEN 2x2 DIAGNOSTICS GRID -->
                        <Grid Grid.Row="3">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>

                            <!-- TOP-LEFT: ALERTS -->
                            <Grid Grid.Row="0" Grid.Column="0" Margin="0,0,6,6">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <TextBlock x:Name="TxtDiagSecAlerts" Text="Alerts &amp; Recommended Actions" FontSize="12.5" FontWeight="Bold" Foreground="#FBBF24" Margin="0,0,0,4"/>
                                <DataGrid x:Name="GridDiagAlerts" Grid.Row="1" AutoGenerateColumns="True" IsReadOnly="True"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                          HeadersVisibility="Column" ColumnHeaderHeight="28" RowHeight="24">
                                    <DataGrid.RowStyle>
                                        <Style TargetType="DataGridRow">
                                            <Style.Triggers>
                                                <DataTrigger Binding="{Binding Severity}" Value="CRITICAL">
                                                    <Setter Property="Background" Value="{DynamicResource AlertCritBg}"/>
                                                    <Setter Property="Foreground" Value="{DynamicResource AlertCritFg}"/>
                                                </DataTrigger>
                                                <DataTrigger Binding="{Binding Severity}" Value="WARN">
                                                    <Setter Property="Background" Value="{DynamicResource AlertWarnBg}"/>
                                                    <Setter Property="Foreground" Value="{DynamicResource AlertWarnFg}"/>
                                                </DataTrigger>
                                                <DataTrigger Binding="{Binding Severity}" Value="OK">
                                                    <Setter Property="Background" Value="{DynamicResource AlertOkBg}"/>
                                                    <Setter Property="Foreground" Value="{DynamicResource AlertOkFg}"/>
                                                </DataTrigger>
                                            </Style.Triggers>
                                        </Style>
                                    </DataGrid.RowStyle>
                                </DataGrid>
                            </Grid>

                            <!-- TOP-RIGHT: BSOD & CRASHES -->
                            <Grid Grid.Row="0" Grid.Column="1" Margin="6,0,0,6">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <TextBlock x:Name="TxtDiagSecCrashes" Text="BSOD Minidumps, BugCheck &amp; Crash Events" FontSize="12.5" FontWeight="Bold" Foreground="#F87171" Margin="0,0,0,4"/>
                                <DataGrid x:Name="GridDiagCrashes" Grid.Row="1" AutoGenerateColumns="True" IsReadOnly="True"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                          HeadersVisibility="Column" ColumnHeaderHeight="28" RowHeight="24"/>
                            </Grid>

                            <!-- BOTTOM-LEFT: HARDWARE & STORAGE -->
                            <Grid Grid.Row="1" Grid.Column="0" Margin="0,6,6,0">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <TextBlock x:Name="TxtDiagSecHardware" Text="Hardware, SMART Storage &amp; Device Faults" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,0,0,4"/>
                                <DataGrid x:Name="GridDiagHardware" Grid.Row="1" AutoGenerateColumns="True" IsReadOnly="True"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                          HeadersVisibility="Column" ColumnHeaderHeight="28" RowHeight="24"/>
                            </Grid>

                            <!-- BOTTOM-RIGHT: TOP PROCESSES -->
                            <Grid Grid.Row="1" Grid.Column="1" Margin="6,6,0,0">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <TextBlock x:Name="TxtDiagSecProcesses" Text="Top Resource-Consuming Processes" FontSize="12.5" FontWeight="Bold" Foreground="#4ADE80" Margin="0,0,0,4"/>
                                <DataGrid x:Name="GridDiagProcesses" Grid.Row="1" AutoGenerateColumns="True" IsReadOnly="True"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                          HeadersVisibility="Column" ColumnHeaderHeight="28" RowHeight="24"/>
                            </Grid>
                        </Grid>
                    </Grid>
                </Border>
                <!-- PAGE 6: WINDOWS ISO & USB -->
                <Border x:Name="PageIso" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>

                        <Grid Grid.Row="0" Margin="0,0,0,12">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE958;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtIsoHeader" Text="Windows &amp; Server ISO Downloader + USB Creator" FontSize="22" FontWeight="SemiBold" TextWrapping="Wrap"/>
                                <TextBlock x:Name="TxtIsoSubheader" Text="Download official Windows 8.1, 10, 11 &amp; Windows Server ISOs..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="10,0,0,0">
                                <Border Background="{DynamicResource AccentSoft}" CornerRadius="8" Padding="8,4" Margin="0,0,6,0">
                                    <TextBlock x:Name="TxtIsoBadgeUefi" Text="UEFI / GPT Ready" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                                </Border>
                                <Border Background="#064E3B" CornerRadius="8" Padding="8,4">
                                    <TextBlock x:Name="TxtIsoBadgeOfficial" Text="Official Microsoft Links" FontSize="11" FontWeight="SemiBold" Foreground="#6EE7B7"/>
                                </Border>
                            </StackPanel>
                        </Grid>

                        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                        <StackPanel>
                            <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="14,12" Margin="0,0,0,10">
                                <StackPanel>
                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                                        <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                            <TextBlock Text="&#xE770;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <TextBlock x:Name="TxtIsoSourceTitle" Text="Windows / Server Image Source &amp; Target Drive" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                    </StackPanel>
                                    <Grid>
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="*"/>
                                        </Grid.ColumnDefinitions>

                                        <StackPanel Grid.Column="0" Margin="0,0,12,0">
                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                                <TextBlock Text="&#xE770;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="LblIsoOs" Text="Windows / Server Edition" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                            </StackPanel>
                                            <ComboBox x:Name="CmbIsoOs" FlowDirection="LeftToRight" Margin="0,0,0,10"/>

                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                                <TextBlock Text="&#xE895;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#3B82F6" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="LblIsoRelease" Text="Release / Build" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                            </StackPanel>
                                            <Grid Margin="0,0,0,10">
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="Auto"/>
                                                </Grid.ColumnDefinitions>
                                                <ComboBox x:Name="CmbIsoRelease" FlowDirection="LeftToRight" Grid.Column="0" Margin="0,0,8,0"/>
                                                <Button x:Name="BtnIsoFetchBuilds" Grid.Column="1" Style="{StaticResource FluentButton}" Content="Fetch Live" Padding="10,7"/>
                                            </Grid>

                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                                <TextBlock Text="&#xE8EC;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#10B981" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="LblIsoEdition" Text="Edition" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                            </StackPanel>
                                            <ComboBox x:Name="CmbIsoEdition" FlowDirection="LeftToRight"/>
                                        </StackPanel>

                                        <StackPanel Grid.Column="1" Margin="12,0,0,0">
                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                                <TextBlock Text="&#xE775;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#8B5CF6" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="LblIsoLang" Text="ISO Language" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                            </StackPanel>
                                            <ComboBox x:Name="CmbIsoLang" FlowDirection="LeftToRight" Margin="0,0,0,10"/>

                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                                <TextBlock Text="&#xE7F8;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#F59E0B" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="LblIsoArch" Text="Architecture" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                            </StackPanel>
                                            <ComboBox x:Name="CmbIsoArch" FlowDirection="LeftToRight" Margin="0,0,0,10"/>

                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                                <TextBlock Text="&#xE88E;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#22C55E" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="LblIsoUsb" Text="Target USB Drive" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource TextMuted}"/>
                                            </StackPanel>
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="Auto"/>
                                                </Grid.ColumnDefinitions>
                                                <ComboBox x:Name="CmbIsoUsb" FlowDirection="LeftToRight" Grid.Column="0" Margin="0,0,8,0"/>
                                                <Button x:Name="BtnIsoRefreshUsb" Grid.Column="1" Style="{StaticResource FluentButton}" Content="Refresh USBs" Padding="10,7"/>
                                            </Grid>
                                        </StackPanel>
                                    </Grid>
                                </StackPanel>
                            </Border>

                            <!-- Rufus 4.16 Engine & Format Settings -->
                            <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="#38BDF8" BorderThickness="1" CornerRadius="12" Padding="12,11" Margin="0,0,0,10">
                                <StackPanel>
                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                        <Border Width="24" Height="24" CornerRadius="6" Background="#0C4A6E" Margin="0,0,8,0" VerticalAlignment="Center">
                                            <TextBlock Text="&#xE945;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#38BDF8" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <TextBlock x:Name="TxtIsoRufusGroup" Text="Rufus 4.16 Engine &amp; Format Settings (rufus.ie + UEFI:NTFS)" FontSize="13" FontWeight="Bold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                    </StackPanel>
                                    <Grid Margin="0,0,0,8">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="1.25*"/>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="1.15*"/>
                                            <ColumnDefinition Width="0.75*"/>
                                            <ColumnDefinition Width="0.9*"/>
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0" Margin="0,0,8,0">
                                            <TextBlock x:Name="LblIsoEngine" Text="Burn Engine" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <ComboBox x:Name="CmbIsoEngine" FlowDirection="LeftToRight" Margin="0,3,0,0"/>
                                        </StackPanel>
                                        <StackPanel Grid.Column="1" Margin="0,0,8,0">
                                            <TextBlock x:Name="LblIsoPartScheme" Text="Partition Scheme" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <ComboBox x:Name="CmbIsoPartScheme" FlowDirection="LeftToRight" Margin="0,3,0,0"/>
                                        </StackPanel>
                                        <StackPanel Grid.Column="2" Margin="0,0,8,0">
                                            <TextBlock x:Name="LblIsoFileSys" Text="File System" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <ComboBox x:Name="CmbIsoFileSys" FlowDirection="LeftToRight" Margin="0,3,0,0"/>
                                        </StackPanel>
                                        <StackPanel Grid.Column="3" Margin="0,0,8,0">
                                            <TextBlock x:Name="LblIsoCluster" Text="Cluster Size" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <ComboBox x:Name="CmbIsoCluster" FlowDirection="LeftToRight" Margin="0,3,0,0"/>
                                        </StackPanel>
                                        <StackPanel Grid.Column="4">
                                            <TextBlock x:Name="LblIsoVolLabel" Text="Volume Label" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <TextBox x:Name="TxtIsoVolLabel" Text="TECHFLEX_OS" Height="28" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="6,3" FontSize="12" Margin="0,3,0,0"/>
                                        </StackPanel>
                                    </Grid>
                                    <WrapPanel Orientation="Horizontal">
                                        <CheckBox x:Name="ChkIsoListFixedUsb" Content="List USB Hard Drives (-x)" IsChecked="False" FontSize="11.5" Margin="0,0,14,2"/>
                                        <CheckBox x:Name="ChkIsoQuickFormat" Content="Quick Format" IsChecked="True" FontSize="11.5" Margin="0,0,14,2"/>
                                        <CheckBox x:Name="ChkIsoHideUefiNtfs" Content="Auto-Hide UEFI:NTFS Boot Partition" IsChecked="True" FontSize="11.5" Margin="0,0,14,2"/>
                                        <CheckBox x:Name="ChkIsoDisableBitLocker" Content="Disable BitLocker Auto-Encryption" IsChecked="True" FontSize="11.5" Margin="0,0,0,2"/>
                                    </WrapPanel>
                                </StackPanel>
                            </Border>

                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="12">
                                <StackPanel>
                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                        <Border Width="24" Height="24" CornerRadius="6" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                            <TextBlock Text="&#xE90F;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <TextBlock x:Name="TxtIsoCustomGroup" Text="Custom Unattended ISO / USB Options (autounattend.xml)" FontSize="13" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                    </StackPanel>
                                    <UniformGrid Columns="2" Margin="0,0,0,6">
                                        <CheckBox x:Name="ChkIsoBypassWin11" Content="Bypass Win11 TPM / SecureBoot / RAM / CPU" IsChecked="True" Margin="0,0,8,4" FontSize="12"/>
                                        <CheckBox x:Name="ChkIsoSkipOobe" Content="Skip OOBE &amp; Microsoft Account (BypassNRO)" IsChecked="True" Margin="0,0,0,4" FontSize="12"/>
                                        <CheckBox x:Name="ChkIsoAutoDebloat" Content="Auto-Debloat &amp; Privacy Hardening on First Boot" IsChecked="True" Margin="0,0,8,4" FontSize="12"/>
                                        <CheckBox x:Name="ChkIsoPostApps" Content="Auto-Install Apps After Setup" IsChecked="True" Margin="0,0,0,4" FontSize="12"/>
                                    </UniformGrid>
                                    <UniformGrid Columns="3" Margin="0,0,0,8">
                                        <StackPanel Margin="0,0,8,0">
                                            <TextBlock x:Name="LblIsoLocalUser" Text="Local Admin User (Optional)" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <TextBox x:Name="TxtIsoLocalUser" Text="Admin" Height="28" Background="{DynamicResource BgSurface}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="6,3" FontSize="12" Margin="0,2,0,0"/>
                                        </StackPanel>
                                        <StackPanel Margin="4,0,4,0">
                                            <TextBlock x:Name="LblIsoLocalPass" Text="Password (Optional)" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <TextBox x:Name="TxtIsoLocalPass" Text="" Height="28" Background="{DynamicResource BgSurface}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="6,3" FontSize="12" Margin="0,2,0,0"/>
                                        </StackPanel>
                                        <StackPanel Margin="8,0,0,0">
                                            <TextBlock x:Name="LblIsoCompName" Text="Computer Name (Optional)" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                            <TextBox x:Name="TxtIsoCompName" Text="" Height="28" Background="{DynamicResource BgSurface}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="6,3" FontSize="12" Margin="0,2,0,0"/>
                                        </StackPanel>
                                    </UniformGrid>
                                    <WrapPanel Orientation="Horizontal" VerticalAlignment="Center">
                                        <CheckBox x:Name="ChkIsoAutoLogon" Content="Auto-Login on First Boot" IsChecked="True" FontSize="12" Margin="0,0,14,4" VerticalAlignment="Center"/>
                                        <Button x:Name="BtnIsoPickApps" Style="{StaticResource FluentButton}" Content="Choose Post-Install Apps..." Padding="10,4" FontSize="12" Margin="0,0,10,4"/>
                                        <TextBlock x:Name="TxtIsoAppsSummary" Text="Post-Install Apps: Tech Pack" FontSize="11.5" FontWeight="SemiBold" Foreground="#4ADE80" VerticalAlignment="Center" Margin="0,0,0,4"/>
                                    </WrapPanel>
                                </StackPanel>
                            </Border>
                        </StackPanel>
                        </ScrollViewer>

                        <WrapPanel Grid.Row="2" Orientation="Horizontal" Margin="0,10,0,0">
                            <Button x:Name="BtnIsoDownload" Style="{StaticResource FluentButton}" Content="Download ISO Only" Margin="0,0,8,6"/>
                            <Button x:Name="BtnIsoDownloadBurn" Style="{StaticResource AccentButton}" Content="Download &amp; Burn to USB" Margin="0,0,8,6"/>
                            <Button x:Name="BtnIsoBurnLocal" Style="{StaticResource FluentButton}" Content="Burn Local ISO to USB" Margin="0,0,8,6"/>
                            <Button x:Name="BtnIsoBuildCustom" Style="{StaticResource AccentButton}" Background="#059669" BorderBrush="#34D399" Content="Build Custom .ISO" Margin="0,0,8,6"/>
                            <Button x:Name="BtnIsoOpenRufus" Style="{StaticResource FluentButton}" BorderBrush="#38BDF8" Content="Open in Rufus 4.16" Margin="0,0,0,6"/>
                        </WrapPanel>
                    </Grid>
                </Border>

                <!-- PAGE 7: DRIVERS & HARDWARE -->
                <Border x:Name="PageDrivers" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE7F4;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtDrvHeader" Text="Drivers, Motherboard &amp; Hardware" FontSize="22" FontWeight="SemiBold" TextWrapping="Wrap"/>
                                <TextBlock x:Name="TxtDrvSubheader" Text="Scan motherboard &amp; installed drivers, auto-download and install missing/outdated drivers, or back up &amp; restore drivers." FontSize="12.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                            </StackPanel>
                        </Grid>
                        <UniformGrid Grid.Row="1" Columns="4" Margin="0,0,0,10">
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,6,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="30" Height="30" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE7F8;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblDrvCardBoard" Text="Motherboard &amp; BIOS" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValDrvBoard" Text="--" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="3,0,3,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="30" Height="30" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE7F4;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="#3B82F6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblDrvCardChipGpu" Text="CPU &amp; Graphics" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValDrvChipGpu" Text="--" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="3,0,3,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="30" Height="30" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xEA18;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="#22C55E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblDrvCardHealth" Text="Driver Health" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValDrvHealth" Text="--" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="6,0,0,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="30" Height="30" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE896;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="#F59E0B" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblDrvCardUpdates" Text="Driver Updates" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValDrvUpdates" Text="--" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                        </UniformGrid>
                        <WrapPanel Grid.Row="2" Orientation="Horizontal" Margin="0,0,0,8">
                            <Button x:Name="BtnDrvScan" Style="{StaticResource AccentButton}" Content="Scan Motherboard &amp; Drivers Online" Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvAutoInstall" Style="{StaticResource AccentButton}" Background="#059669" BorderBrush="#34D399" Content="Auto-Scan, Download &amp; Install All" Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvSupportPage" Style="{StaticResource FluentButton}" Content="Motherboard Support" Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvVendorPicker" Style="{StaticResource FluentButton}" Content="Choose OEM Software..." Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvBackup" Style="{StaticResource FluentButton}" Content="Backup All Drivers" Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvRestore" Style="{StaticResource FluentButton}" Content="Restore Drivers from Folder" Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvRefresh" Style="{StaticResource FluentButton}" Content="Refresh Hardware" Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvRstrui" Style="{StaticResource FluentButton}" Foreground="#34D399" BorderBrush="#10B981" Content="System Restore..." Margin="0,0,8,6"/>
                            <Button x:Name="BtnDrvDevMgr" Style="{StaticResource FluentButton}" Content="Device Manager" Margin="0,0,0,6"/>
                        </WrapPanel>
                        <Border Grid.Row="3" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="10,6" Margin="0,0,0,10">
                            <WrapPanel Orientation="Horizontal">
                                <Border Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="6" Padding="8,3" Margin="0,1,12,1" VerticalAlignment="Center">
                                    <CheckBox x:Name="ChkDrvRestorePt" Content="Create Restore Point first" IsChecked="True" FontSize="12" FontWeight="SemiBold" Foreground="#ECFDF5" Margin="0" VerticalAlignment="Center"/>
                                </Border>
                                <Border Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="6" Padding="8,3" Margin="0,1,16,1" VerticalAlignment="Center">
                                    <CheckBox x:Name="ChkDrvBackupFirst" Content="Backup existing drivers first (Recommended)" IsChecked="True" FontSize="12" FontWeight="SemiBold" Foreground="#ECFDF5" Margin="0" VerticalAlignment="Center"/>
                                </Border>
                                <CheckBox x:Name="ChkDrvOemAuto" Content="Auto-run/install OEM tool (Dell/Lenovo/HP)" IsChecked="True" FontSize="12" Margin="0,2,16,2" VerticalAlignment="Center"/>
                                <CheckBox x:Name="ChkDrvBiosUpdate" Content="Update BIOS &amp; Firmware if newer found" IsChecked="True" FontSize="12" Margin="0,2,16,2" VerticalAlignment="Center"/>
                                <CheckBox x:Name="ChkDrvVendorApps" Content="Install vendor apps (Intel/NVIDIA/OEM/Samsung)" IsChecked="True" FontSize="12" Margin="0,2,16,2" VerticalAlignment="Center"/>
                                <CheckBox x:Name="ChkDrvOpenVendorPicker" Content="Open OEM software picker after scan" IsChecked="True" FontSize="12" Margin="0,2,16,2" VerticalAlignment="Center"/>
                                <CheckBox x:Name="ChkDrvSdioFallback" Content="Online motherboard/chipset drivers via SDIO" IsChecked="True" FontSize="12" Margin="0,2,0,2" VerticalAlignment="Center"/>
                            </WrapPanel>
                        </Border>
                        <DataGrid x:Name="GridDriversHw" Grid.Row="4" AutoGenerateColumns="True" IsReadOnly="True"
                                  Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                  BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}"
                                  HeadersVisibility="Column" ColumnHeaderHeight="30" RowHeight="26"/>
                    </Grid>
                </Border>

                <!-- PAGE 8: SECURITY, STARTUP & USERS -->
                <Border x:Name="PageSecurity" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE72E;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtSecHeader" Text="Security, Startup &amp; Local Users" FontSize="22" FontWeight="SemiBold"/>
                                <TextBlock x:Name="TxtSecSubheader" Text="Manage Defender, Firewall..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Grid>
                        <UniformGrid Grid.Row="1" Columns="3" Margin="0,0,0,10">
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,6,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" Margin="0,0,10,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xEA18;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="#4ADE80" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblSecDefender" Text="Windows Defender" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValSecDefender" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="#4ADE80" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="3,0,3,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" Margin="0,0,10,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE72E;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblSecFirewall" Text="Windows Firewall" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValSecFirewall" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="6,0,0,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" Margin="0,0,10,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE8D7;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="#F59E0B" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblSecBitLocker" Text="BitLocker" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValSecBitLocker" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                        </UniformGrid>
                        <WrapPanel Grid.Row="2" Orientation="Horizontal" Margin="0,0,0,6">
                            <Button x:Name="BtnSecScan" Style="{StaticResource AccentButton}" Content="Defender Quick Scan" Margin="0,0,6,6" Padding="10,6"/>
                            <Button x:Name="BtnSecFirewall" Style="{StaticResource FluentButton}" Content="Enable All Firewalls" Margin="0,0,6,6" Padding="10,6"/>
                            <Button x:Name="BtnSecDisableStartup" Style="{StaticResource DangerButton}" Content="Remove Selected Startup" Margin="0,0,6,6" Padding="10,6"/>
                            <Button x:Name="BtnSecCreateAdmin" Style="{StaticResource FluentButton}" Content="Create Local Admin" Margin="0,0,6,6" Padding="10,6"/>
                            <Button x:Name="BtnSecRefresh" Style="{StaticResource FluentButton}" Content="Refresh Security" Margin="0,0,0,6" Padding="10,6"/>
                        </WrapPanel>
                        <Grid Grid.Row="3">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid Grid.Column="0" Margin="0,0,6,0">
                                <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                    <TextBlock Text="&#xE768;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="TxtSecGrpStartup" Text="Startup Programs" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                </StackPanel>
                                <DataGrid x:Name="GridSecStartup" Grid.Row="1" AutoGenerateColumns="True" IsReadOnly="True" SelectionMode="Single"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}" HeadersVisibility="Column" ColumnHeaderHeight="28" RowHeight="24"/>
                            </Grid>
                            <Grid Grid.Column="1" Margin="6,0,0,0">
                                <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                    <TextBlock Text="&#xE77B;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="{DynamicResource AccentBrush}" Margin="0,0,6,0" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="TxtSecGrpUsers" Text="Local Users" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                                </StackPanel>
                                <DataGrid x:Name="GridSecUsers" Grid.Row="1" AutoGenerateColumns="True" IsReadOnly="True"
                                          Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" RowBackground="{DynamicResource BgSurfaceAlt}" AlternatingRowBackground="{DynamicResource BgSurface}"
                                          BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="{DynamicResource BorderBrushSubtle}" HeadersVisibility="Column" ColumnHeaderHeight="28" RowHeight="24"/>
                            </Grid>
                        </Grid>
                    </Grid>
                </Border>

                <!-- PAGE 9: BACKUP & MIGRATION -->
                <Border x:Name="PageBackup" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel>
                        <Grid Margin="0,0,0,12">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE74E;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtBkpHeader" Text="Backup, Restore Point &amp; Migration" FontSize="22" FontWeight="SemiBold"/>
                                <TextBlock x:Name="TxtBkpSubheader" Text="Back up Desktop/Documents..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Grid>

                        <UniformGrid Columns="3" Margin="0,0,0,12">
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11,9" Margin="0,0,6,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" Margin="0,0,10,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE777;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="#22C55E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblBkpRestore" Text="System Restore" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValBkpRestore" Text="--" FontSize="13" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11,9" Margin="3,0,3,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" Margin="0,0,10,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE838;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblBkpProfile" Text="User Folders Scope" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValBkpProfile" Text="Desktop · Docs · Chrome · Pics" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            <Border Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="11,9" Margin="6,0,0,0">
                                <Grid>
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                                    <Border Width="32" Height="32" CornerRadius="9" Background="{DynamicResource AccentSoft}" Margin="0,0,10,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE701;" FontFamily="Segoe MDL2 Assets" FontSize="15" Foreground="#3B82F6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblBkpWifi" Text="Saved Wi-Fi Profiles" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                        <TextBlock x:Name="ValBkpWifi" Text="--" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                        </UniformGrid>

                        <Border Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="12" Padding="14,12" Margin="0,0,0,12">
                            <StackPanel>
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                    <Border Width="28" Height="28" CornerRadius="8" Background="#043A2C" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE777;" FontFamily="Segoe MDL2 Assets" FontSize="14.5" Foreground="#6EE7B7" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <TextBlock x:Name="TxtBkpRestoreCardTitle" Text="Windows System Restore &amp; Safety Center" FontSize="14.5" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center"/>
                                </StackPanel>
                                <TextBlock x:Name="TxtBkpRestoreCardDesc" Text="Create a Windows Restore Point before driver updates, debloat, or registry/partition changes." FontSize="11.5" Foreground="#D1FAE5" TextWrapping="Wrap" Margin="0,0,0,10"/>
                                <WrapPanel Orientation="Horizontal">
                                    <Button x:Name="BtnBkpRestorePt" Style="{StaticResource AccentButton}" Background="#10B981" BorderBrush="#34D399" Content="Create Restore Point Now" Margin="0,0,8,4" Padding="14,10"/>
                                    <Button x:Name="BtnBkpManageRestore" Style="{StaticResource FluentButton}" Content="View &amp; Manage Restore Points..." Margin="0,0,8,4" Padding="12,10"/>
                                    <Button x:Name="BtnBkpOpenRstrui" Style="{StaticResource FluentButton}" Content="Launch System Restore Wizard (rstrui)" Margin="0,0,0,4" Padding="12,10"/>
                                </WrapPanel>
                            </StackPanel>
                        </Border>

                        <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="14,12" Margin="0,0,0,12">
                            <StackPanel>
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                                    <Border Width="28" Height="28" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE838;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <TextBlock x:Name="TxtBkpQuickTitle" Text="Profile Backup, Apps &amp; Wi-Fi Export" FontSize="14.5" FontWeight="SemiBold" VerticalAlignment="Center"/>
                                </StackPanel>
                                <UniformGrid Columns="3">
                                    <Button x:Name="BtnBkpProfile" Style="{StaticResource AccentButton}" Content="Backup User Profile" Margin="0,0,6,0" Padding="14,11"/>
                                    <Button x:Name="BtnBkpAppsCsv" Style="{StaticResource FluentButton}" Content="Export Installed Apps (.csv)" Margin="3,0,3,0" Padding="14,11"/>
                                    <Button x:Name="BtnBkpWifi" Style="{StaticResource FluentButton}" Content="Export Wi-Fi Profiles (.txt)" Margin="6,0,0,0" Padding="14,11"/>
                                </UniformGrid>
                            </StackPanel>
                        </Border>

                        <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="14,12">
                            <StackPanel>
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                                    <Border Width="28" Height="28" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <TextBlock Text="&#xE943;" FontFamily="Segoe MDL2 Assets" FontSize="13.5" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <TextBlock x:Name="TxtBkpSnapTitle" Text="PC Environment Snapshot XML (Clone &amp; Pour Settings)" FontSize="14.5" FontWeight="SemiBold" VerticalAlignment="Center"/>
                                </StackPanel>
                                <TextBlock x:Name="TxtBkpSnapWarn" Text="Warning: Scans enabled features, changed registry/settings, wallpaper, languages &amp; apps into XML. Unsafe hardware/security/driver keys are blocked automatically and logged." FontSize="12" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,2,0,10"/>
                                <UniformGrid Columns="4" Margin="0,0,0,10">
                                    <Border Background="{DynamicResource BgInput}" CornerRadius="8" Padding="8,6" Margin="0,0,4,0">
                                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                            <TextBlock Text="&#xE838;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#3B82F6" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="TxtBkpBadgeDocs" Text="User Folders + Bookmarks" FontSize="11" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Background="{DynamicResource BgInput}" CornerRadius="8" Padding="8,6" Margin="2,0,2,0">
                                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                            <TextBlock Text="&#xE8FD;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#10B981" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="TxtBkpBadgeApps" Text="Installed Apps Inventory" FontSize="11" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Background="{DynamicResource BgInput}" CornerRadius="8" Padding="8,6" Margin="2,0,2,0">
                                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                            <TextBlock Text="&#xE701;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#A855F7" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="TxtBkpBadgeWifi" Text="Wi-Fi Keys Backup" FontSize="11" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Background="{DynamicResource BgInput}" CornerRadius="8" Padding="8,6" Margin="4,0,0,0">
                                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                            <TextBlock Text="&#xEA18;" FontFamily="Segoe MDL2 Assets" FontSize="11.5" Foreground="#F59E0B" Margin="0,0,5,0" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="TxtBkpBadgeGuard" Text="Safe Registry Guard Filter" FontSize="11" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                </UniformGrid>
                                <UniformGrid Columns="2">
                                    <Button x:Name="BtnBkpSnapshotExport" Style="{StaticResource AccentButton}" Content="Scan PC &amp; Export Snapshot (.xml)" Margin="0,0,6,0" Padding="14,11"/>
                                    <Button x:Name="BtnBkpSnapshotImport" Style="{StaticResource FluentButton}" Content="Import &amp; Pour Snapshot (.xml)" Margin="6,0,0,0" Padding="14,11"/>
                                </UniformGrid>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                    </ScrollViewer>
                </Border>

                <!-- PAGE 10: CMD & POWERSHELL HUB -->
                <Border x:Name="PageCmdHub" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Grid.Column="0" Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE756;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtCmdHeader" Text="CMD &amp; PowerShell Technician Hub" FontSize="22" FontWeight="SemiBold"/>
                                <TextBlock x:Name="TxtCmdSubheader" Text="Browse categorized Windows CMD &amp; PowerShell commands..." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                <TextBox x:Name="TxtCmdSearch" Width="230" Height="32" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,5" FontSize="12" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                                <Border Background="{DynamicResource AccentSoft}" CornerRadius="8" Padding="9,5" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtCmdCount" Text="72" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                                </Border>
                            </StackPanel>
                        </Grid>
                        <WrapPanel x:Name="PanelCmdCategories" Grid.Row="1" Margin="0,0,0,10"/>
                        <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto">
                            <WrapPanel x:Name="PanelCmdCards"/>
                        </ScrollViewer>
                        <Border Grid.Row="3" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="8,6" Margin="0,10,0,0">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" Text="&gt;_" FontFamily="Consolas" FontWeight="Bold" FontSize="13" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center" Margin="4,0,8,0"/>
                                <TextBox x:Name="TxtCmdCustom" Grid.Column="1" Height="30" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,5" FontFamily="Consolas" FontSize="12" FlowDirection="LeftToRight" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                                <Button x:Name="BtnCmdRunCustomPs" Grid.Column="2" Style="{StaticResource AccentButton}" Content="Run PowerShell" Padding="12,6" Margin="0,0,6,0"/>
                                <Button x:Name="BtnCmdRunCustomCmd" Grid.Column="3" Style="{StaticResource FluentButton}" Content="Run CMD" Padding="12,6"/>
                            </Grid>
                        </Border>
                    </Grid>
                </Border>

                <!-- PAGE 11: FIRST SETUP WIZARD (embedded directly in main window) -->
                <Border x:Name="PageFirstSetup" Style="{StaticResource PageSurface}" Visibility="Collapsed"/>
                <!-- PAGE 12: PRO TOOLBOX (catalog-driven cards from modules/toolbox.ps1) -->
                <Border x:Name="PageToolbox" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Grid.Column="0" Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE90F;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtToolboxHeader" Text="Pro Toolbox" FontSize="22" FontWeight="SemiBold"/>
                                <TextBlock x:Name="TxtToolboxSubheader" Text="One-click fixes, tweaks and tests." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                <TextBox x:Name="TxtToolboxSearch" Width="220" Height="32" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,5" FontSize="12" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                                <Border Background="{DynamicResource AccentSoft}" CornerRadius="8" Padding="9,5" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtToolboxCount" Text="0" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                                </Border>
                            </StackPanel>
                        </Grid>
                        <WrapPanel x:Name="PanelToolboxCats" Grid.Row="1" Margin="0,0,0,8"/>
                        <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto">
                            <WrapPanel x:Name="PanelToolboxCards"/>
                        </ScrollViewer>
                    </Grid>
                </Border>

                <!-- PAGE 15: OPEN SOURCE GUIDE (cards from modules/ossguide.json) -->
                <Border x:Name="PageOss" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Border Grid.Column="0" Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE736;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtOssHeader" Text="Open Source Guide" FontSize="22" FontWeight="SemiBold"/>
                                <TextBlock x:Name="TxtOssSubheader" Text="Common open-source programs, explained." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                <TextBox x:Name="TxtOssSearch" Width="220" Height="32" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,5" FontSize="12" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                                <Border Background="{DynamicResource AccentSoft}" CornerRadius="8" Padding="9,5" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtOssCount" Text="0" FontSize="11.5" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                                </Border>
                            </StackPanel>
                        </Grid>
                        <WrapPanel x:Name="PanelOssCats" Grid.Row="1" Margin="0,0,0,8"/>
                        <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto">
                            <WrapPanel x:Name="PanelOssCards"/>
                        </ScrollViewer>
                    </Grid>
                </Border>

                <!-- PAGE 16: DISK & PARTITION PRO MANAGER (embedded from modules/diskmgr.ps1) -->
                <Border x:Name="PageDisks" Style="{StaticResource PageSurface}" Visibility="Collapsed"/>
                <!-- PAGE 17: LIVE HARDWARE DASHBOARD (embedded from modules/hwmonitor.ps1) -->
                <Border x:Name="PageHwDash" Style="{StaticResource PageSurface}" Visibility="Collapsed"/>
                <!-- PAGE 18: IN-APP BROWSER (embedded from modules/browser.ps1) -->
                <Border x:Name="PageBrowser" Style="{StaticResource PageSurface}" Visibility="Collapsed"/>

                <!-- PAGE 14: PI AGENT (OpenRouter key / Claude Code / Codex / Gemini CLI) -->
                <Border x:Name="PagePiAgent" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE99A;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtPiHeader" Text="Pi Agent" FontSize="22" FontWeight="SemiBold"/>
                                <TextBlock x:Name="TxtPiSubheader" Text="Chat with an AI model." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Grid>
                        <Border Grid.Row="1" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="12,10" Margin="0,0,0,10">
                            <StackPanel>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="230"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <StackPanel Grid.Column="0" Margin="0,0,10,0">
                                        <TextBlock x:Name="LblPiProvider" Text="Provider" FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,4"/>
                                        <ComboBox x:Name="CmbPiProvider" FlowDirection="LeftToRight"/>
                                    </StackPanel>
                                    <StackPanel Grid.Column="1" Margin="0,0,10,0">
                                        <TextBlock x:Name="LblPiModel" Text="Model" FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,0,0,4"/>
                                        <Grid>
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*"/>
                                                <ColumnDefinition Width="*"/>
                                            </Grid.ColumnDefinitions>
                                            <TextBox x:Name="TxtPiModel" Grid.Column="0" Height="36" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="8,5" FontSize="12.5" FlowDirection="LeftToRight" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                                            <ComboBox x:Name="CmbPiModels" Grid.Column="1" FlowDirection="LeftToRight"/>
                                        </Grid>
                                    </StackPanel>
                                    <StackPanel Grid.Column="2" VerticalAlignment="Bottom" Orientation="Horizontal">
                                        <Button x:Name="BtnPiLoadModels" Style="{StaticResource FluentButton}" Content="Load models" Padding="12,8" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnPiRedetect" Style="{StaticResource FluentButton}" Content="Re-check" Padding="12,8"/>
                                    </StackPanel>
                                </Grid>
                                <Grid x:Name="PanelPiKey" Margin="0,10,0,0">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock x:Name="LblPiKey" Grid.Column="0" Text="OpenRouter API key / token" FontSize="12.5" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center" Margin="0,0,10,0"/>
                                    <PasswordBox x:Name="TxtPiKey" Grid.Column="1" Height="32" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" Padding="8,5" FlowDirection="LeftToRight" Margin="0,0,8,0"/>
                                    <CheckBox x:Name="ChkPiRemember" Grid.Column="2" Content="Remember" IsChecked="True" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnPiSaveKey" Grid.Column="3" Style="{StaticResource AccentButton}" Content="Save key" Padding="12,6" Margin="0,0,6,0"/>
                                    <Button x:Name="BtnPiGetKey" Grid.Column="4" Style="{StaticResource FluentButton}" Content="Get a key" Padding="12,6"/>
                                </Grid>
                                <TextBlock x:Name="TxtPiDetect" Text="" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,8,0,0"/>
                            </StackPanel>
                        </Border>
                        <Border Grid.Row="2" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="4">
                            <TextBox x:Name="TxtPiChat" IsReadOnly="True" VerticalContentAlignment="Top" TextWrapping="Wrap" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" Background="Transparent" Foreground="{DynamicResource TextPrimary}" BorderThickness="0" Padding="10,8" FontSize="13" FontFamily="Segoe UI, Consolas"/>
                        </Border>
                        <Grid Grid.Row="3" Margin="0,10,0,0">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <TextBox x:Name="TxtPiPrompt" Grid.Column="0" MinHeight="40" MaxHeight="120" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="10,8" FontSize="13" TextWrapping="Wrap" AcceptsReturn="False" VerticalScrollBarVisibility="Auto" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                            <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnPiSend" Style="{StaticResource AccentButton}" Content="Send" Padding="16,8" Margin="0,0,6,0"/>
                                <Button x:Name="BtnPiTerminal" Style="{StaticResource FluentButton}" Content="Open in terminal" Padding="12,8" Margin="0,0,6,0"/>
                                <Button x:Name="BtnPiCopy" Style="{StaticResource FluentButton}" Content="Copy" Padding="12,8" Margin="0,0,6,0"/>
                                <Button x:Name="BtnPiClear" Style="{StaticResource FluentButton}" Content="New chat" Padding="12,8"/>
                            </StackPanel>
                        </Grid>
                    </Grid>
                </Border>

                <!-- PAGE 15: PRO TOOLS (Extended mode, Ctrl+K) -->
                <Border x:Name="PagePro" Style="{StaticResource PageSurface}" Visibility="Collapsed">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <Grid Grid.Row="0" Margin="0,0,0,8">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Border Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
                                <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                <TextBlock x:Name="TxtProHeader" Text="Pro Tools" FontSize="22" FontWeight="SemiBold"/>
                                <TextBlock x:Name="TxtProSubheader" Text="" FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Grid>
                        <Grid Grid.Row="1" Margin="0,0,0,8">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="190"/>
                                <ColumnDefinition Width="150"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <TextBox x:Name="TxtProSearch" Grid.Column="0" Height="36" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource AccentBrush}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" Padding="10,5" FontSize="13" VerticalContentAlignment="Center" Margin="0,0,8,0"/>
                            <ComboBox x:Name="CmbProCat" Grid.Column="1" Margin="0,0,8,0" VerticalContentAlignment="Center"/>
                            <ComboBox x:Name="CmbProProfile" Grid.Column="2" Margin="0,0,8,0" VerticalContentAlignment="Center"/>
                            <CheckBox x:Name="ChkProDryRun" Grid.Column="3" Content="Dry-run" VerticalAlignment="Center"/>
                        </Grid>
                        <StackPanel Grid.Row="2" Margin="0,0,0,6">
                            <WrapPanel x:Name="PanelProSuggest" Margin="0,0,0,4"/>
                            <WrapPanel x:Name="PanelProFav"/>
                        </StackPanel>
                        <Grid Grid.Row="3">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="2*"/>
                                <ColumnDefinition Width="3*"/>
                            </Grid.ColumnDefinitions>
                            <Grid Grid.Column="0" Margin="0,0,10,0">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <TextBlock x:Name="TxtProCount" Grid.Row="0" Text="" FontSize="11.5" Foreground="{DynamicResource TextMuted}" Margin="2,0,0,4"/>
                                <ListBox x:Name="LstPro" Grid.Row="1" Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.IsVirtualizing="True"/>
                            </Grid>
                            <Grid Grid.Column="1">
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <Border Grid.Row="0" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="12,10" Margin="0,0,0,8">
                                    <StackPanel>
                                        <TextBlock x:Name="TxtProTitle" Text="" FontSize="15.5" FontWeight="SemiBold" TextWrapping="Wrap"/>
                                        <TextBlock x:Name="TxtProMeta" Text="" FontSize="11.5" Foreground="{DynamicResource TextMuted}" Margin="0,3,0,0" TextWrapping="Wrap"/>
                                        <ScrollViewer MaxHeight="110" VerticalScrollBarVisibility="Auto" Margin="0,6,0,0">
                                            <TextBlock x:Name="TxtProPlan" Text="" FontSize="11.5" FontFamily="Consolas" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" FlowDirection="LeftToRight"/>
                                        </ScrollViewer>
                                    </StackPanel>
                                </Border>
                                <StackPanel x:Name="PanelProParams" Grid.Row="1" Margin="0,0,0,4"/>
                                <WrapPanel Grid.Row="2" Margin="0,0,0,8">
                                    <Button x:Name="BtnProRun" Style="{StaticResource AccentButton}" Content="Run" Padding="16,7" Margin="0,0,6,4"/>
                                    <Button x:Name="BtnProPreview" Style="{StaticResource FluentButton}" Content="Preview" Padding="12,7" Margin="0,0,6,4"/>
                                    <Button x:Name="BtnProCancel" Style="{StaticResource FluentButton}" Content="Cancel" Padding="12,7" Margin="0,0,6,4" IsEnabled="False"/>
                                    <Button x:Name="BtnProFav" Style="{StaticResource FluentButton}" Content="Favorite" Padding="12,7" Margin="0,0,6,4"/>
                                    <Button x:Name="BtnProCopy" Style="{StaticResource FluentButton}" Content="Copy" Padding="12,7" Margin="0,0,6,4"/>
                                    <Button x:Name="BtnProCopyRedacted" Style="{StaticResource FluentButton}" Content="Copy (private hidden)" Padding="12,7" Margin="0,0,6,4"/>
                                    <Button x:Name="BtnProSave" Style="{StaticResource FluentButton}" Content="Save" Padding="12,7" Margin="0,0,0,4"/>
                                </WrapPanel>
                                <Border Grid.Row="3" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="10" Padding="4">
                                    <TextBox x:Name="TxtProOut" IsReadOnly="True" TextWrapping="NoWrap" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" Background="Transparent" Foreground="{DynamicResource TextPrimary}" BorderThickness="0" Padding="8,6" FontSize="12" FontFamily="Consolas" FlowDirection="LeftToRight"/>
                                </Border>
                            </Grid>
                        </Grid>
                    </Grid>
                </Border>
            </Grid>

        <!-- LIVE CONSOLE / LOG PANEL -->
        <Border x:Name="ConsoleHost" Grid.Row="2" Background="{DynamicResource BgConsole}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="14" Margin="18,2,18,16" Padding="14,12">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- Friendly task card: what is happening now, in plain words, with a big progress bar -->
                <Border x:Name="TaskCard" Grid.Row="1" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="14,10" Margin="0,0,0,8" Visibility="Collapsed">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
                        <TextBlock x:Name="TxtTaskStep" Text="" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource AccentBrush}"/>
                        <TextBlock x:Name="TxtTaskTitle" Grid.Row="1" Text="" FontSize="16" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" TextTrimming="CharacterEllipsis" Margin="0,1,0,0"/>
                        <TextBlock x:Name="TxtTaskPct" FlowDirection="LeftToRight" Grid.Column="1" Grid.RowSpan="2" Text="" FontSize="26" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center" Margin="16,0,0,0"/>
                        <ProgressBar x:Name="TaskBigProgress" Grid.Row="2" Grid.ColumnSpan="2" Height="14" Minimum="0" Maximum="100" Value="0" Margin="0,8,0,6"
                                     Background="{DynamicResource BgSurface}" Foreground="{DynamicResource AccentBrush}" BorderThickness="0"/>
                        <TextBlock x:Name="TxtTaskDetail" Grid.Row="3" Grid.ColumnSpan="2" Text="" FontSize="12.5" Foreground="{DynamicResource TextMuted}" TextTrimming="CharacterEllipsis"/>
                    </Grid>
                </Border>

                <Grid Grid.Row="0" Margin="0,0,0,6">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <TextBlock x:Name="TxtLogHeader" Text="Live Execution Console" FontSize="12.5" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" VerticalAlignment="Center"/>
                        <TextBlock x:Name="TxtTaskTimer" Text="" FontSize="11.5" FontWeight="SemiBold" Foreground="#16A34A" Margin="10,0,0,0" VerticalAlignment="Center"/>
                    </StackPanel>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                        <Button x:Name="BtnCopyLog" Style="{StaticResource MiniIconButton}" Content="Copy Log" FontFamily="Segoe UI" FontSize="11.5" Padding="8,3" Margin="0,0,4,0"/>
                        <Button x:Name="BtnExpandLog" Style="{StaticResource MiniIconButton}" Content="Expand" FontFamily="Segoe UI" FontSize="11.5" Padding="8,3" Margin="0,0,4,0"/>
                        <Button x:Name="BtnClearLog" Style="{StaticResource MiniIconButton}" Content="Clear Log" FontFamily="Segoe UI" FontSize="11.5" Padding="8,3"/>
                    </StackPanel>
                </Grid>

                <RichTextBox x:Name="TxtConsole" Grid.Row="2" IsReadOnly="True" VerticalScrollBarVisibility="Auto"
                             Background="{DynamicResource BgConsoleInner}" Foreground="{DynamicResource TextPrimary}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1"
                             FontFamily="Consolas" FontSize="13" Padding="8" FlowDirection="LeftToRight">
                    <FlowDocument LineHeight="18"/>
                </RichTextBox>

                <Grid Grid.Row="3" Margin="0,8,0,0">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="240"/>
                    </Grid.ColumnDefinitions>
                    <TextBlock x:Name="TxtStatus" Text="Ready" FontSize="12" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center"/>
                    <ProgressBar x:Name="TaskProgress" Grid.Column="1" Height="10" Minimum="0" Maximum="100" Value="0"
                                 Background="{DynamicResource BgSurface}" Foreground="{DynamicResource AccentBrush}" BorderThickness="0"/>
                </Grid>
            </Grid>
        </Border>
            </Grid>
            </Border>
        </Grid>
    </Grid>
    </Border>
</Window>
'@

function Start-TechFlexGui {
    param(
        [scriptblock]$OnLoaded
    )

    $reader = [System.Xml.XmlNodeReader]::new([xml]$script:MainWindowXaml)
    $window = [Windows.Markup.XamlReader]::Load($reader)

    $controls = @{}
    foreach ($name in @(
        'OuterHost', 'RootGrid', 'RemoteScanPane', 'LblScanRange', 'TxtScanRange', 'BtnScanStart', 'TxtScanStart', 'ChkScanPorts', 'TxtScanSummary', 'GridScan', 'BtnScanRdp', 'BtnScanShare', 'BtnScanWeb', 'BtnScanCopy', 'BtnScanExport', 'TxtPageGroup', 'TxtPageSep', 'IconPageTitle', 'TxtPageTitle', 'BtnWinMin', 'BtnWinMax', 'BtnWinClose', 'ImgHeaderLogo', 'ImgSidebarAccent', 'TxtAppTitle', 'TxtAppSubtitle', 'TxtVersionBadge', 'TxtAdminBadge', 'BadgeNetwork', 'DotNetwork', 'TxtNetworkBadge',
        'BtnThemeToggle', 'IconThemeToggle', 'TxtThemeToggle', 'BtnLangToggle', 'TxtLangToggle', 'BtnModeToggle', 'TxtModeToggle',
        'NavBtnPro', 'TxtNavPro', 'PagePro', 'TxtProHeader', 'TxtProSubheader', 'TxtProSearch', 'CmbProCat', 'CmbProProfile', 'ChkProDryRun', 'PanelProSuggest', 'PanelProFav', 'TxtProCount', 'LstPro',
        'TxtProTitle', 'TxtProMeta', 'TxtProPlan', 'PanelProParams', 'BtnProRun', 'BtnProPreview', 'BtnProCancel', 'BtnProFav', 'BtnProCopy', 'BtnProCopyRedacted', 'BtnProSave', 'TxtProOut',
        'InfoCardsRow', 'LblComputerName', 'ValComputerName', 'BtnCopyComputerName', 'BtnRefreshAll1',
        'LblIPv4', 'ValIPv4', 'BtnCopyIPv4', 'BtnRefreshAll2',
        'LblMAC', 'ValMAC', 'BtnCopyMAC', 'BtnRefreshAll3',
        'LblWindows', 'ValWindows', 'BtnCopyWindows', 'BtnRefreshAll4',
        'NavBtnNetwork', 'TxtNavNetwork', 'NavBtnHwDash', 'TxtNavHwDash', 'NavBtnBrowser', 'TxtNavBrowser', 'PageBrowser', 'NavBtnDiagnostics', 'TxtNavDiagnostics', 'NavBtnSoftware', 'TxtNavSoftware', 'NavBtnOffice', 'TxtNavOffice',
        'NavBtnIso', 'TxtNavIso', 'NavBtnDrivers', 'TxtNavDrivers', 'NavBtnDisks', 'TxtNavDisks', 'NavBtnSecurity', 'TxtNavSecurity', 'NavBtnBackup', 'TxtNavBackup', 'NavBtnCmdHub', 'TxtNavCmdHub',
        'NavBtnOffline', 'TxtNavOffline', 'NavBtnSysTools', 'TxtNavSysTools', 'NavBtnFirstSetup', 'TxtNavFirstSetup', 'NavBtnToolbox', 'TxtNavToolbox', 'TxtNavGrpMain', 'TxtNavGrpDeploy', 'TxtNavGrpMaint', 'TxtSidebarFooter',
        'NavBtnPiAgent', 'TxtNavPiAgent', 'PagePiAgent', 'TxtPiHeader', 'TxtPiSubheader', 'LblPiProvider', 'CmbPiProvider', 'LblPiModel', 'TxtPiModel', 'CmbPiModels', 'BtnPiLoadModels', 'BtnPiRedetect', 'PanelPiKey', 'LblPiKey', 'TxtPiKey', 'ChkPiRemember', 'BtnPiSaveKey', 'BtnPiGetKey', 'TxtPiDetect', 'TxtPiChat', 'TxtPiPrompt', 'BtnPiSend', 'BtnPiTerminal', 'BtnPiCopy', 'BtnPiClear',
        'NavBtnOss', 'TxtNavOss', 'PageOss', 'TxtOssHeader', 'TxtOssSubheader', 'TxtOssSearch', 'TxtOssCount', 'PanelOssCats', 'PanelOssCards',
        'PageToolbox', 'TxtToolboxHeader', 'TxtToolboxSubheader', 'TxtToolboxSearch', 'TxtToolboxCount', 'PanelToolboxCats', 'PanelToolboxCards',
        'PageNetwork', 'PageHwDash', 'PageBrowser', 'PageSoftware', 'PageOffice', 'PageIso', 'PageDrivers', 'PageDisks', 'PageSecurity', 'PageBackup', 'PageCmdHub', 'PageOffline', 'PageSysTools', 'PageDiagnostics',
        'TxtCmdHeader', 'TxtCmdSubheader', 'TxtCmdSearch', 'TxtCmdCount', 'PanelCmdCategories', 'PanelCmdCards', 'TxtCmdCustom', 'BtnCmdRunCustomPs', 'BtnCmdRunCustomCmd',
        'TxtDrvHeader', 'TxtDrvSubheader', 'LblDrvCardBoard', 'ValDrvBoard', 'LblDrvCardChipGpu', 'ValDrvChipGpu', 'LblDrvCardHealth', 'ValDrvHealth', 'LblDrvCardUpdates', 'ValDrvUpdates', 'BtnDrvScan', 'BtnDrvAutoInstall', 'BtnDrvSupportPage', 'BtnDrvVendorPicker', 'BtnDrvBackup', 'BtnDrvRestore', 'BtnDrvRefresh', 'BtnDrvRstrui', 'BtnDrvDevMgr', 'ChkDrvRestorePt', 'ChkDrvBackupFirst', 'ChkDrvOemAuto', 'ChkDrvBiosUpdate', 'ChkDrvVendorApps', 'ChkDrvOpenVendorPicker', 'ChkDrvSdioFallback', 'GridDriversHw',
        'TxtSecHeader', 'TxtSecSubheader', 'LblSecDefender', 'ValSecDefender', 'LblSecFirewall', 'ValSecFirewall', 'LblSecBitLocker', 'ValSecBitLocker',
        'BtnSecScan', 'BtnSecFirewall', 'BtnSecDisableStartup', 'BtnSecCreateAdmin', 'BtnSecRefresh', 'TxtSecGrpStartup', 'GridSecStartup', 'TxtSecGrpUsers', 'GridSecUsers',
        'TxtBkpHeader', 'TxtBkpSubheader', 'LblBkpRestore', 'ValBkpRestore', 'LblBkpProfile', 'ValBkpProfile', 'LblBkpWifi', 'ValBkpWifi', 'TxtBkpRestoreCardTitle', 'TxtBkpRestoreCardDesc', 'BtnBkpManageRestore', 'BtnBkpOpenRstrui', 'TxtBkpQuickTitle', 'TxtBkpBadgeDocs', 'TxtBkpBadgeApps', 'TxtBkpBadgeWifi', 'TxtBkpBadgeGuard', 'BtnBkpProfile', 'BtnBkpRestorePt', 'BtnBkpAppsCsv', 'BtnBkpWifi', 'TxtBkpSnapTitle', 'TxtBkpSnapWarn', 'BtnBkpSnapshotExport', 'BtnBkpSnapshotImport',
        'TxtIsoHeader', 'TxtIsoSubheader', 'TxtIsoBadgeUefi', 'TxtIsoBadgeOfficial', 'TxtIsoSourceTitle', 'LblIsoOs', 'CmbIsoOs', 'LblIsoRelease', 'CmbIsoRelease', 'BtnIsoFetchBuilds', 'LblIsoEdition', 'CmbIsoEdition', 'LblIsoLang', 'CmbIsoLang', 'LblIsoArch', 'CmbIsoArch', 'LblIsoUsb', 'CmbIsoUsb', 'BtnIsoRefreshUsb', 'BtnIsoDownload', 'BtnIsoDownloadBurn', 'BtnIsoBurnLocal', 'BtnIsoBuildCustom', 'BtnIsoOpenRufus',
        'TxtIsoRufusGroup', 'LblIsoEngine', 'CmbIsoEngine', 'LblIsoPartScheme', 'CmbIsoPartScheme', 'LblIsoFileSys', 'CmbIsoFileSys', 'LblIsoCluster', 'CmbIsoCluster', 'LblIsoVolLabel', 'TxtIsoVolLabel', 'ChkIsoListFixedUsb', 'ChkIsoQuickFormat', 'ChkIsoHideUefiNtfs', 'ChkIsoDisableBitLocker',
        'TxtIsoCustomGroup', 'ChkIsoBypassWin11', 'ChkIsoSkipOobe', 'ChkIsoAutoDebloat', 'ChkIsoPostApps',
        'LblIsoLocalUser', 'TxtIsoLocalUser', 'LblIsoLocalPass', 'TxtIsoLocalPass', 'LblIsoCompName', 'TxtIsoCompName', 'ChkIsoAutoLogon', 'BtnIsoPickApps', 'TxtIsoAppsSummary',
        'TxtDiagHeader', 'TxtDiagSubheader', 'BtnDiagScan', 'BtnDiagAutoFix', 'BtnDiagExport', 'BtnDiagMinidump',
        'CardDiagHealth', 'LblDiagHealth', 'ValDiagHealth', 'LblDiagBsod', 'ValDiagBsod',
        'LblDiagHardware', 'ValDiagHardware', 'LblDiagResources', 'ValDiagResources', 'LblDiagServices', 'ValDiagServices',
        'TxtDiagSecAlerts', 'GridDiagAlerts', 'TxtDiagSecCrashes', 'GridDiagCrashes',
        'TxtDiagSecHardware', 'GridDiagHardware', 'TxtDiagSecProcesses', 'GridDiagProcesses',
        'TxtAiPanelTitle', 'TxtAiModeBadge', 'TxtAiPrompt', 'TxtAiSummary', 'TxtGeminiApiKey', 'BtnAiAnalyze', 'BtnAiMarkWorked',
        'TxtNetHeader', 'TxtNetSubheader', 'BtnNetRelease', 'TxtNetReleaseIP', 'TxtNetReleaseIPDesc',
        'BtnNetRenew', 'TxtNetRenewIP', 'TxtNetRenewIPDesc', 'BtnNetFlush', 'TxtNetFlushDNS', 'TxtNetFlushDNSDesc',
        'BtnNetFullReset', 'TxtNetFullReset', 'TxtNetFullResetDesc', 'BtnNetPing', 'TxtNetPingTest', 'TxtNetPingTestDesc',
        'BtnNetAdapters', 'TxtNetOpenAdapters', 'TxtNetOpenAdaptersDesc', 'TxtNetAdaptersTitle', 'GridAdapters',
        'TxtAppsHeader', 'TxtAppsSubheader', 'TxtAppsIntegrityHint', 'BadgeAppsIntegrity', 'AppsWinstallPane', 'WsColNav', 'WsColPack', 'WsSearchExtras', 'AppsCatalogTop', 'AppsCatalogScroll', 'TxtWsSearch', 'TxtWsSearchHint', 'BtnWsSearch', 'TxtWsSearchBtn', 'BtnWsRgOpen', 'BtnWsStore', 'BtnWsUpgradeAll', 'LstWsNav', 'WsMiddle', 'WsBrowse', 'TxtWsTitle', 'TxtWsStatus', 'LstWsApps', 'LstWsPacks', 'BtnWsMore', 'TxtWsMore', 'WsAppView', 'BtnWsBack', 'GlyphWsBack', 'TxtWsBack', 'WsDetLetterBox', 'TxtWsDetLetter', 'ImgWsDetIcon', 'TxtWsDetName', 'TxtWsDetPublisher', 'TxtWsDetDesc', 'BtnWsDetAdd', 'GlyphWsDetAdd', 'TxtWsDetAdd', 'BtnWsDetInstall', 'BtnWsDetHome', 'BtnWsDetSite', 'TxtWsDetVersionLbl', 'CmbWsDetVersion', 'TxtWsDetCmdLbl', 'TxtWsDetCmd', 'BtnWsDetCopy', 'TxtWsDetIdLbl', 'TxtWsDetId', 'TxtWsDetLicenseLbl', 'TxtWsDetLicense', 'TxtWsDetMinOsLbl', 'TxtWsDetMinOs', 'TxtWsDetTagsLbl', 'LstWsDetTags', 'WsDetAboutCard', 'TxtWsDetAboutLbl', 'TxtWsDetAbout', 'WsPackView', 'BtnWsPackBack', 'GlyphWsPackBack', 'TxtWsPackBack', 'TxtWsPvName', 'TxtWsPvDesc', 'TxtWsPvCount', 'LstWsPackApps', 'BtnWsPvAddAll', 'TxtWsPvAddAll', 'BtnWsPvInstall', 'BtnWsPvSite',
        'WsRgStoreView', 'TxtRgHeader', 'TxtRgSubheader', 'TxtRgUrl', 'TxtRgUrlHint', 'CmbRgRing', 'BtnRgPasteFetch', 'BtnRgFetch', 'BtnRgQuickWA', 'BtnRgQuickTg', 'BtnRgQuickSp', 'BtnRgQuickNf', 'BtnRgQuickAm', 'BtnRgQuickIc', 'ImgRgQuickWA', 'ImgRgQuickTg', 'ImgRgQuickSp', 'ImgRgQuickNf', 'ImgRgQuickAm', 'ImgRgQuickIc', 'BtnRgCatPopular', 'BtnRgCatMedia', 'BtnRgCatProd', 'BtnRgCatUtil', 'RgRecommendCard', 'FallbackRgRecIcon', 'ImgRgRecIcon', 'TxtRgRecTitle', 'TxtRgRecName', 'TxtRgRecMeta', 'BtnRgBackToStore', 'BtnRgInstallRec', 'LstRgCatalog', 'GridRgFiles', 'TxtRgStatus', 'BtnRgInstallChecked', 'BtnRgSaveOffline', 'BtnRgCopyLink',
        'TxtWsPackTitle', 'TxtWsPackHint', 'LstWsPack', 'BtnWsRemove', 'BtnWsClear', 'BtnWsImport', 'BtnWsInstallPack', 'TxtWsInstallPack', 'BtnWsExport', 'BtnWsCopyCmd', 'BtnAppsSelectAll', 'BtnAppsTechPack', 'BtnAppsClearAll', 'BtnAppsInstall', 'BtnAppsBulkUninstall', 'BtnAppsDownloadOffline', 'TxtAppsSearch', 'TxtAppsSelectedCount', 'BtnAppsWinstallOpen', 'BtnAppsWinstallImport', 'BtnAppsWinstallExport',
        'TxtAppsSysinternalsGroup', 'PanelSysinternalsApps', 'TxtAppsHardwareGroup', 'PanelHardwareApps',
        'TxtAppsNetBootGroup', 'PanelNetBootApps', 'TxtAppsGitHubGroup', 'PanelGitHubApps', 'TxtAppsStoreGroup', 'PanelStoreApps', 'TxtAppsFreewareGroup', 'PanelFreewareApps',
        'TxtOfficeHeader', 'TxtOfficeSubheader', 'FallbackOfficeHeader', 'ImgOfficeHeaderIcon', 'BadgeOfficeStatus', 'DotOfficeStatus', 'TxtOfficeStatusBadge', 'TxtOfficeConfigTitle', 'BtnOfficePreset365', 'TxtOfficePreset365', 'BtnOfficePreset2024', 'TxtOfficePreset2024', 'BtnOfficePresetHome', 'TxtOfficePresetHome', 'BtnOfficePresetProBundle', 'TxtOfficePresetProBundle',
        'TxtOfficeAddonsTitle', 'LblOfficeProject', 'CmbOfficeProject', 'LblOfficeVisio', 'CmbOfficeVisio', 'ChkOfficeAddonsOnly', 'ChkOfficeProofing',
        'TxtOfficeBehaviorTitle', 'ChkOfficeSilent', 'ChkOfficeRemoveMsi', 'ChkOfficeUpdates', 'BtnOfficeQuickRepair', 'BtnOfficeFullRepair',
        'TxtOfficePreviewTitle', 'TxtOfficeTilesHint',
        'TileOfficeWord', 'TileOfficeExcel', 'TileOfficePpt', 'TileOfficeOutlook', 'TileOfficeOneNote', 'TileOfficeAccess', 'TileOfficePublisher', 'TileOfficeTeams', 'TileOfficeOneDrive', 'TileOfficeLync', 'TileOfficeProject', 'TileOfficeVisio',
        'FallbackOfficeWord', 'ImgOfficeWord', 'FallbackOfficeExcel', 'ImgOfficeExcel', 'FallbackOfficePpt', 'ImgOfficePpt', 'FallbackOfficeOutlook', 'ImgOfficeOutlook', 'FallbackOfficeOneNote', 'ImgOfficeOneNote', 'FallbackOfficeAccess', 'ImgOfficeAccess', 'FallbackOfficePublisher', 'ImgOfficePublisher', 'FallbackOfficeTeams', 'ImgOfficeTeams', 'FallbackOfficeOneDrive', 'ImgOfficeOneDrive', 'FallbackOfficeLync', 'ImgOfficeLync', 'FallbackOfficeProject', 'ImgOfficeProject', 'FallbackOfficeVisio', 'ImgOfficeVisio',
        'TxtOfficeAppWord', 'TxtOfficeAppExcel', 'TxtOfficeAppPowerPoint', 'TxtOfficeAppOutlook', 'TxtOfficeAppOneNote', 'TxtOfficeAppAccess', 'TxtOfficeAppPublisher', 'TxtOfficeAppTeams', 'TxtOfficeAppOneDrive', 'TxtOfficeAppLync', 'TxtOfficeAppProject', 'TxtOfficeAppVisio',
        'LblOfficeSumProduct', 'ValOfficeSumProduct', 'LblOfficeSumAddons', 'ValOfficeSumAddons', 'LblOfficeSumTarget', 'ValOfficeSumTarget', 'LblOfficeSumMode', 'ValOfficeSumMode', 'TxtOfficeLiveXmlTitle', 'BtnOfficeCopyXml', 'TxtOfficeXmlLive', 'TxtOfficeCleanupHint',
        'LblOfficeVersion', 'CmbOfficeVersion', 'LblOfficeEdition', 'CmbOfficeEdition',
        'LblOfficeLanguage', 'CmbOfficeLanguage', 'LblOfficeArch', 'CmbOfficeArch', 'LblOfficeMode', 'CmbOfficeMode', 'LblOfficeProductKey', 'TxtOfficeProductKey',
        'BtnOfficeDeploy', 'BtnOfficeSwitch', 'BtnOfficePreviewXml', 'BtnOfficeScrub',
        'TxtOfflineHeader', 'TxtOfflineSubheader', 'LblOfflinePath', 'ValOfflinePath', 'LblOfflineCount', 'ValOfflineCount',
        'LblOfflineOfficeCache', 'ValOfflineOfficeCache', 'ChkForceOffline', 'BtnOfflineOpenFolder', 'BtnOfflineOpenOffice',
        'BtnOfflineRescan', 'GridOfflineFiles', 'OfflineEmptyCard', 'TxtOfflineEmptyTitle', 'TxtOfflineEmptyDesc', 'BtnOfflineGoWinstall', 'TxtOfflineQuickWinstall', 'BtnOfflineGoOffice', 'TxtOfflineQuickOffice',
        'TxtSysHeader', 'TxtSysSubheader', 'TxtSysRepairGroup', 'ChkSysAutoRestore', 'BtnSysRestorePt', 'BtnSysRstrui', 'BtnSysSfc', 'TxtSysSfc', 'TxtSysSfcDesc',
        'BtnSysDism', 'TxtSysDism', 'TxtSysDismDesc', 'BtnSysDismClean', 'TxtSysDismClean', 'TxtSysDismCleanDesc',
        'BtnSysWinUpdateReset', 'TxtSysWinUpdateReset', 'TxtSysWinUpdateResetDesc', 'BtnSysChkdsk', 'TxtSysChkdsk', 'TxtSysChkdskDesc',
        'BtnSysClearTemp', 'TxtSysClearTemp', 'TxtSysClearTempDesc', 'BtnSysBatteryReport', 'TxtSysBatteryReport', 'TxtSysBatteryReportDesc',
        'BtnSysUpdate', 'TxtSysUpdate', 'TxtSysUpdateDesc', 'BtnSysWinUtil', 'TxtSysWinUtil', 'TxtSysWinUtilDesc', 'BtnSysDebloatAll', 'TxtSysDebloatAll', 'TxtSysDebloatAllDesc', 'BtnSysDebloatTweaks', 'TxtSysDebloatTweaks', 'TxtSysDebloatTweaksDesc',
        'TxtSysConsolesGroup', 'BtnSysTaskMgr', 'BtnSysDevMgmt', 'BtnSysServices', 'BtnSysDiskMgmt', 'BtnSysEventVwr',
        'BtnSysResMon', 'BtnSysPerfMon', 'BtnSysRegedit', 'BtnSysGpedit', 'BtnSysMsinfo', 'BtnSysDxdiag', 'BtnSysMdsched', 'BtnSysControl', 'BtnSysAppWiz', 'BtnSysProtectCfg',
        'TxtSysUpdatesGroup', 'TxtWuStatusBadge', 'BtnSysWuPause', 'BtnSysWuResume', 'BtnSysWuBlockDrv', 'BtnSysWuAllowDrv', 'BtnSysWuNoReboot', 'BtnSysWingetUpgrade',
        'TxtSysPowerGroup', 'BtnSysRestart', 'BtnSysShutdown', 'BtnSysUefi', 'BtnSysAdvStartup',
        'PageFirstSetup', 'NetRepairPane', 'BtnNetTabRepair', 'BtnNetTabMgmt',
        'ConsoleHost', 'TxtLogHeader', 'TxtTaskTimer', 'BtnCopyLog', 'BtnExpandLog', 'BtnClearLog', 'TxtConsole', 'TxtStatus', 'TaskProgress', 'ConsoleRow', 'TaskCard', 'TxtTaskStep', 'TxtTaskTitle', 'TxtTaskPct', 'TaskBigProgress', 'TxtTaskDetail'
    )) {
        $controls[$name] = $window.FindName($name)
    }

    $defaultLang = if ($InitialLanguage) {
        $InitialLanguage
    }
    elseif ([System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'he') {
        'he'
    }
    else {
        'en'
    }

    $state = [hashtable]::Synchronized(@{
        Lang         = $defaultLang
        Theme        = 'Dark'
        ThemeIsLight = $false
        Palette      = (Get-TfxThemes)['Dark'].Colors
        ActivePage   = 0
        ConsoleExpanded = $false
        Strings      = $null
        IsRunning    = $false
        ForceOffline = $false
        IsOnline     = $false
        Gateway      = ''
        AppChecks    = @()
        OfficeCatalog = @(Get-TechFlexOfficeVersions)
        OfficeExcludedApps = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        IsoCatalog    = @(Get-WindowsIsoCatalog)
        IsoLiveRels   = $null
        UsbDrives     = @()
        LastDiagReport = $null
        LastAiResult   = $null
        PendingAutoFixes = $null
        LastDriverScan = $null
        DriverScanReady = $false
        DriverAutoResult = $null
        OpenVendorPickerAfterScan = $false
    })

    $writeLog = {
        param([string]$Message, [string]$Level = 'INFO')
        $window.Dispatcher.Invoke([action]{
            $ts = (Get-Date).ToString('HH:mm:ss')
            if ($Level -eq 'ERROR') { $Level = 'ERR' }
            $color = if ($state.ThemeIsLight) {
                switch ($Level) { 'OK' { '#15803D' } 'WARN' { '#B45309' } 'ERR' { '#DC2626' } default { '#334155' } }
            } else {
                switch ($Level) { 'OK' { '#4ADE80' } 'WARN' { '#FBBF24' } 'ERR' { '#F87171' } default { '#CBD5E1' } }
            }
            $p = [System.Windows.Documents.Paragraph]::new()
            $p.Margin = [System.Windows.Thickness]::new(0, 1, 0, 1)
            if ($Message -match '[\u0590-\u05FF]') { $p.FlowDirection = [System.Windows.FlowDirection]::RightToLeft }
            $r1 = [System.Windows.Documents.Run]::new("[$ts][$Level] ")
            $r1.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($color)
            $r1.FontWeight = 'Bold'
            $r2 = [System.Windows.Documents.Run]::new($Message)
            $r2.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($color)
            $p.Inlines.Add($r1)
            $p.Inlines.Add($r2)
            $controls.TxtConsole.Document.Blocks.Add($p)
            $controls.TxtConsole.ScrollToEnd()
        })
    }

    $updateResponsiveLayout = {
        $winW = if ($window.ActualWidth -gt 100) { [double]$window.ActualWidth } else { 1280.0 }
        $winH = if ($window.ActualHeight -gt 100) { [double]$window.ActualHeight } else { 760.0 }
        $compactW = ($winW -le 1390)
        $ultraCompactW = ($winW -le 1140)
        $compactH = ($winH -le 820)

        if ($controls.WsColNav -and $controls.WsColPack) {
            $navW = if ($ultraCompactW) { 154 } elseif ($compactW) { 170 } else { 216 }
            $packW = if ($ultraCompactW) { 220 } elseif ($compactW) { 238 } else { 248 }
            $controls.WsColNav.Width = [System.Windows.GridLength]::new($navW)
            $controls.WsColPack.Width = [System.Windows.GridLength]::new($packW)
        }
        if ($controls.WsSearchExtras) {
            if ($ultraCompactW) {
                [System.Windows.Controls.Grid]::SetRow($controls.WsSearchExtras, 1)
                [System.Windows.Controls.Grid]::SetColumn($controls.WsSearchExtras, 0)
                [System.Windows.Controls.Grid]::SetColumnSpan($controls.WsSearchExtras, 3)
                $controls.WsSearchExtras.Margin = [System.Windows.Thickness]::new(0, 6, 0, 0)
            } else {
                [System.Windows.Controls.Grid]::SetRow($controls.WsSearchExtras, 0)
                [System.Windows.Controls.Grid]::SetColumn($controls.WsSearchExtras, 2)
                [System.Windows.Controls.Grid]::SetColumnSpan($controls.WsSearchExtras, 1)
                $controls.WsSearchExtras.Margin = [System.Windows.Thickness]::new(0)
            }
        }
        if ($controls.BadgeAppsIntegrity) {
            $controls.BadgeAppsIntegrity.Visibility = if ($ultraCompactW -or $compactH) { 'Collapsed' } else { 'Visible' }
        }
        $isBrowserPage = ($state.ActivePage -eq 18)
        if ($controls.ConsoleHost) {
            $controls.ConsoleHost.Visibility = if ($isBrowserPage) { 'Collapsed' } else { 'Visible' }
        }
        if ($controls.ConsoleRow) {
            if ($isBrowserPage) {
                $controls.ConsoleRow.Height = [System.Windows.GridLength]::new(0)
            } elseif (-not $state.ConsoleExpanded) {
                $idx = $state.ActivePage
                $baseH = if ($idx -in 2, 3, 4, 11, 16 -and -not $state.IsRunning) {
                    if ($compactH) { 112 } else { 155 }
                } else {
                    if ($compactH) { 172 } else { 250 }
                }
                $controls.ConsoleRow.Height = [System.Windows.GridLength]::new($baseH)
            }
        }
    }

    $setNavHighlight = {
        param([int]$Index)
        $state.ActivePage = $Index
        # The "this PC" cards (name, IPv4, MAC, Windows) belong to the main screen only.
        if ($controls.InfoCardsRow) { $controls.InfoCardsRow.Visibility = if ($Index -eq 0) { 'Visible' } else { 'Collapsed' } }
        & $updateResponsiveLayout
        if ($Index -eq 11 -and -not $state.IsRunning -and $controls.TaskCard) { $controls.TaskCard.Visibility = 'Collapsed' }

        $navBtns = @($controls.NavBtnNetwork, $controls.NavBtnDiagnostics, $controls.NavBtnSoftware, $controls.NavBtnOffice, $controls.NavBtnIso, $controls.NavBtnDrivers, $controls.NavBtnSecurity, $controls.NavBtnBackup, $controls.NavBtnCmdHub, $controls.NavBtnOffline, $controls.NavBtnSysTools, $controls.NavBtnFirstSetup, $controls.NavBtnToolbox, $controls.NavBtnPiAgent, $controls.NavBtnPro, $controls.NavBtnOss, $controls.NavBtnDisks, $controls.NavBtnHwDash, $controls.NavBtnBrowser)
        $pages = @($controls.PageNetwork, $controls.PageDiagnostics, $controls.PageSoftware, $controls.PageOffice, $controls.PageIso, $controls.PageDrivers, $controls.PageSecurity, $controls.PageBackup, $controls.PageCmdHub, $controls.PageOffline, $controls.PageSysTools, $controls.PageFirstSetup, $controls.PageToolbox, $controls.PagePiAgent, $controls.PagePro, $controls.PageOss, $controls.PageDisks, $controls.PageHwDash, $controls.PageBrowser)
        for ($i = 0; $i -lt $navBtns.Count; $i++) {
            $navBtns[$i].Tag = if ($i -eq $Index) { 'active' } else { $null }
            $pages[$i].Visibility = if ($i -eq $Index) { 'Visible' } else { 'Collapsed' }
        }
        if ($hwView) {
            if ($Index -eq 17) { & $hwView.StartLive } else { & $hwView.StopLive }
        }
        if ($browserView) {
            if ($Index -eq 18) { & $browserView.OnEnterPage } else { & $browserView.OnLeavePage }
        }
        $pageGlyphs = @(0xE774, 0xE9D9, 0xE71D, 0xF000, 0xE958, 0xE7F4, 0xE72E, 0xE74E, 0xE756, 0xE838, 0xE713, 0xE899, 0xE90F, 0xE99A, 0xE721, 0xE736, 0xEDA2, 0xE950, 0xEB41)
        if ($controls.IconPageTitle -and $Index -ge 0 -and $Index -lt $pageGlyphs.Count) {
            $controls.IconPageTitle.Text = [string][char]$pageGlyphs[$Index]
        }
        # Breadcrumb: "<group> > <page>" in the title bar
        $grp = if ($Index -in 0, 1, 11, 12, 13, 14, 17, 18) { $controls.TxtNavGrpMain } elseif ($Index -in 2, 3, 4, 9, 15) { $controls.TxtNavGrpDeploy } else { $controls.TxtNavGrpMaint }
        $navTxt = @($controls.TxtNavNetwork, $controls.TxtNavDiagnostics, $controls.TxtNavSoftware, $controls.TxtNavOffice, $controls.TxtNavIso, $controls.TxtNavDrivers, $controls.TxtNavSecurity, $controls.TxtNavBackup, $controls.TxtNavCmdHub, $controls.TxtNavOffline, $controls.TxtNavSysTools, $controls.TxtNavFirstSetup, $controls.TxtNavToolbox, $controls.TxtNavPiAgent, $controls.TxtNavPro, $controls.TxtNavOss, $controls.TxtNavDisks, $controls.TxtNavHwDash, $controls.TxtNavBrowser)
        if ($controls.TxtPageTitle) {
            $g = "$($grp.Text)"
            $controls.TxtPageGroup.Text = if ($g.Length -gt 1) { $g.Substring(0, 1) + $g.Substring(1).ToLowerInvariant() } else { $g }
            $controls.TxtPageTitle.Text = $navTxt[$Index].Text
        }
    }

    $refreshSysInfo = {
        & $applySysInfo (Get-SystemDashboardInfo -ForceOffline:$state.ForceOffline) @(Get-ActiveAdaptersSummary)
    }
    $setNetworkBadge = {
        $light = [bool]$state.ThemeIsLight
        $bg, $bd, $fg = if ($state.ForceOffline) {
            if ($light) { '#FEF3C7', '#F59E0B', '#92400E' } else { '#78350F', '#F59E0B', '#FDE68A' }
        } elseif ($state.IsOnline) {
            if ($light) { '#DCFCE7', '#22C55E', '#166534' } else { '#064E3B', '#22C55E', '#DCFCE7' }
        } else {
            if ($light) { '#FEE2E2', '#EF4444', '#991B1B' } else { '#7F1D1D', '#EF4444', '#FECACA' }
        }
        $bc2 = [System.Windows.Media.BrushConverter]::new()
        $controls.BadgeNetwork.Background = $bc2.ConvertFromString($bg)
        $controls.BadgeNetwork.BorderBrush = $bc2.ConvertFromString($bd)
        $controls.DotNetwork.Fill = $bc2.ConvertFromString($bd)
        $controls.TxtNetworkBadge.Foreground = $bc2.ConvertFromString($fg)
    }
    $applySysInfo = {
        param($info, $adapters)
        $state.IsOnline = $info.IsOnline
        $state.Gateway = $info.Gateway
        $controls.ValComputerName.Text = $info.ComputerName
        $controls.ValIPv4.Text = $info.IPv4
        $controls.ValMAC.Text = $info.MAC
        $controls.ValWindows.Text = $info.WindowsVersion
        $controls.ValWindows.ToolTip = $info.WindowsVersion

        $s = $state.Strings
        if ($s) {
            $controls.TxtAdminBadge.Text = if ($info.IsAdmin) { $s.AdminBadge } else { $s.NonAdminBadge }
            $controls.TxtNetworkBadge.Text = if ($state.ForceOffline) { $s.StatusForceOffline } elseif ($info.IsOnline) { $s.StatusOnline } else { $s.StatusOffline }
            & $setNetworkBadge
        }

        $controls.GridAdapters.ItemsSource = @($adapters)
    }

    # Same data, gathered off the window's thread: it takes seconds (WMI, adapters, internet check), longer right
    # after Explorer or the network restarts, and the window must keep responding meanwhile.
    $refreshSysInfoAsync = {
        if ($state.SysInfoBusy) { return }
        $state.SysInfoBusy = $true
        $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
        $ps = [powershell]::Create(); $ps.Runspace = $rs
        $ps.AddScript({
            param($Dir, $Off)
            . (Join-Path $Dir 'sysinfo.ps1'); . (Join-Path $Dir 'network.ps1')
            @{ Info = (Get-SystemDashboardInfo -ForceOffline:$Off); Adapters = @(Get-ActiveAdaptersSummary) }
        }).AddArgument($script:ModulesDir).AddArgument([bool]$state.ForceOffline) | Out-Null
        $h = $ps.BeginInvoke()
        $t = [System.Windows.Threading.DispatcherTimer]::new(); $t.Interval = [TimeSpan]::FromMilliseconds(250)
        $t.Tag = @{ PS = $ps; H = $h; RS = $rs; Start = Get-Date }
        $t.Add_Tick({
            param($sender, $e)
            $g = $sender.Tag
            if (-not $g.H.IsCompleted -and ((Get-Date) - $g.Start).TotalSeconds -lt 60) { return }
            $sender.Stop()
            try { if ($g.H.IsCompleted) { $r = @($g.PS.EndInvoke($g.H))[0]; if ($r -and $r.Info) { & $applySysInfo $r.Info $r.Adapters } } }
            catch { & $writeLog "System info: $($_.Exception.Message)" 'WARN' }
            finally { $g.PS.Dispose(); $g.RS.Dispose(); $state.SysInfoBusy = $false }
        })
        $t.Start()
    }

    $refreshOfflineRepo = {
        $controls.ValOfflinePath.Text = $script:OfflineAppsDir
        $files = @(Get-OfflineRepositorySummary -OfflineDir $script:OfflineAppsDir)
        $controls.ValOfflineCount.Text = "$($files.Count)"
        $controls.GridOfflineFiles.ItemsSource = $files
        if ($controls.OfflineEmptyCard) {
            $controls.OfflineEmptyCard.Visibility = if ($files.Count -eq 0) { 'Visible' } else { 'Collapsed' }
        }

        $officeSizeMb = 0
        if (Test-Path -LiteralPath $script:OfflineOfficeDir) {
            $bytes = (Get-ChildItem -LiteralPath $script:OfflineOfficeDir -File -Recurse -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
            if ($bytes) { $officeSizeMb = [math]::Round($bytes / 1MB, 1) }
        }
        $controls.ValOfflineOfficeCache.Text = "$officeSizeMb MB"
    }

    $updateAppsSelectedCount = {
        $cnt = @($state.AppChecks | Where-Object { $_.IsChecked -eq $true }).Count
        if ($state.Strings) {
            $controls.TxtAppsSelectedCount.Text = "$($state.Strings.AppsSelectedCount) $cnt"
            $isoLabel = if ($cnt -gt 0) { "$cnt" } else { "Tech Pack" }
            $controls.TxtIsoAppsSummary.Text = "$($state.Strings.IsoAppsSummaryPrefix) $isoLabel"
        }
    }

    $buildAppCards = {
        $filter = if ($controls.TxtAppsSearch.Text) { $controls.TxtAppsSearch.Text.Trim().ToLowerInvariant() } else { '' }
        $controls.PanelSysinternalsApps.Children.Clear()
        $controls.PanelHardwareApps.Children.Clear()
        $controls.PanelNetBootApps.Children.Clear()
        $controls.PanelGitHubApps.Children.Clear()
        $controls.PanelStoreApps.Children.Clear()
        $controls.PanelFreewareApps.Children.Clear()
        $state.AppChecks = @()
        if (-not $state.ContainsKey('SelectedAppIds')) {
            $state.SelectedAppIds = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        }
        $s = $state.Strings
        $cardBg = $state.Palette.CardBg
        $cardBd = $state.Palette.BorderBrushSubtle
        $txtMut = $state.Palette.TextMuted

        foreach ($app in (Get-TechFlexAppCatalog)) {
            if ($app.Category -like 'Oss*') { continue }   # OSS tools live in their own side menu, not the Freeware panel
            if ($filter -and ($app.Name.ToLowerInvariant() -notlike "*$filter*") -and ($app.WingetId.ToLowerInvariant() -notlike "*$filter*")) {
                continue
            }
            $localFile = Find-OfflineInstaller -App $app -OfflineDir $script:OfflineAppsDir
            $isLocal = [bool]$localFile

            $card = [System.Windows.Controls.Border]::new()
            $card.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($cardBg)
            $card.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($cardBd)
            $card.BorderThickness = [System.Windows.Thickness]::new(1)
            $card.CornerRadius = [System.Windows.CornerRadius]::new(12)
            $card.Padding = [System.Windows.Thickness]::new(10, 8, 10, 8)
            $card.Margin = [System.Windows.Thickness]::new(0, 0, 10, 10)
            $card.Width = 275

            $sp = [System.Windows.Controls.StackPanel]::new()
            $chk = [System.Windows.Controls.CheckBox]::new()
            $nameTb = [System.Windows.Controls.TextBlock]::new()
            $nameTb.Text = $app.Name
            $nameTb.FlowDirection = 'LeftToRight'
            $nameTb.TextTrimming = 'CharacterEllipsis'
            $chk.Content = $nameTb
            $chk.FontWeight = 'SemiBold'
            $chk.Tag = $app
            $chk.IsChecked = $state.SelectedAppIds.Contains($app.Id)
            $chk.Add_Checked({
                param($sender, $e)
                if ($sender.Tag -and $sender.Tag.Id) { [void]$state.SelectedAppIds.Add($sender.Tag.Id) }
                & $updateAppsSelectedCount
            })
            $chk.Add_Unchecked({
                param($sender, $e)
                if ($sender.Tag -and $sender.Tag.Id) { [void]$state.SelectedAppIds.Remove($sender.Tag.Id) }
                & $updateAppsSelectedCount
            })

            $meta = [System.Windows.Controls.StackPanel]::new()
            $meta.Orientation = 'Horizontal'
            $meta.Margin = [System.Windows.Thickness]::new(22, 4, 0, 0)

            $idTxt = [System.Windows.Controls.TextBlock]::new()
            $idTxt.Text = $app.WingetId
            $idTxt.FontSize = 11
            $idTxt.MaxWidth = 140
            $idTxt.TextTrimming = 'CharacterEllipsis'
            $idTxt.ToolTip = $app.WingetId
            $idTxt.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($txtMut)
            $idTxt.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)

            $badge = [System.Windows.Controls.TextBlock]::new()
            $badge.Text = if ($isLocal) { $s.AppsOfflineReady } else { $s.AppsOnlineOnly }
            $badge.FontSize = 10.5
            $badge.FontWeight = 'Bold'
            $badge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if ($isLocal) { '#16A34A' } else { '#8B7CF6' }))

            $meta.Children.Add($idTxt) | Out-Null
            $meta.Children.Add($badge) | Out-Null
            $sp.Children.Add($chk) | Out-Null
            $sp.Children.Add($meta) | Out-Null
            $card.Child = $sp

            $targetPanel = switch ($app.Category) {
                'Sysinternals' { $controls.PanelSysinternalsApps }
                'Hardware'     { $controls.PanelHardwareApps }
                'NetBoot'      { $controls.PanelNetBootApps }
                'GitHub'       { $controls.PanelGitHubApps }
                'Store'        { $controls.PanelStoreApps }
                default        { $controls.PanelFreewareApps }
            }
            $targetPanel.Children.Add($card) | Out-Null
            $state.AppChecks += $chk
        }
        & $updateAppsSelectedCount
    }

    $populateOfficeCombos = {
        $s = $state.Strings
        $selVerIdx = $controls.CmbOfficeVersion.SelectedIndex
        if ($selVerIdx -lt 0) { $selVerIdx = 0 }

        $controls.CmbOfficeVersion.Items.Clear()
        foreach ($v in $state.OfficeCatalog) {
            $controls.CmbOfficeVersion.Items.Add($(if ($state.Lang -eq 'he') { ConvertTo-TfxBidiSafe $v.DisplayName } else { $v.DisplayName })) | Out-Null
        }
        $controls.CmbOfficeVersion.SelectedIndex = $selVerIdx

        $controls.CmbOfficeLanguage.Items.Clear()
        $langOpts = @(
            [PSCustomObject]@{ Label = $s.OfficeLangHe; Codes = @('he-il') },
            [PSCustomObject]@{ Label = $s.OfficeLangEn; Codes = @('en-us') },
            [PSCustomObject]@{ Label = $s.OfficeLangBoth; Codes = @('he-il', 'en-us') }
        )
        if (Get-Command Get-OfficeLanguagesCatalog -ErrorAction SilentlyContinue) {
            foreach ($ol in (Get-OfficeLanguagesCatalog)) {
                $langOpts += [PSCustomObject]@{
                    Label = "$($ol.Name) - $($ol.NativeName) [$($ol.Code)]"
                    Codes = @($ol.Code)
                }
            }
        }
        $state.OfficeLanguageOptions = $langOpts
        foreach ($lo in $langOpts) {
            $controls.CmbOfficeLanguage.Items.Add($lo.Label) | Out-Null
        }
        $controls.CmbOfficeLanguage.SelectedIndex = if ($state.Lang -eq 'he') { 0 } else { 1 }

        $controls.CmbOfficeArch.Items.Clear()
        $controls.CmbOfficeArch.Items.Add($s.OfficeArch64) | Out-Null
        $controls.CmbOfficeArch.Items.Add($s.OfficeArch32) | Out-Null
        $controls.CmbOfficeArch.SelectedIndex = 0

        $controls.CmbOfficeMode.Items.Clear()
        $controls.CmbOfficeMode.Items.Add($s.OfficeModeOnline) | Out-Null
        $controls.CmbOfficeMode.Items.Add($s.OfficeModeDownload) | Out-Null
        $controls.CmbOfficeMode.Items.Add($s.OfficeModeOffline) | Out-Null
        $controls.CmbOfficeMode.Items.Add($s.OfficeModeDownloadInstall) | Out-Null
        $controls.CmbOfficeMode.SelectedIndex = 0
    }

    $updateOfficePreview = {
        if (-not $controls.ValOfficeSumProduct -or -not $state.OfficeCatalog) { return }
        $vIdx = [math]::Max(0, $controls.CmbOfficeVersion.SelectedIndex)
        if ($vIdx -ge $state.OfficeCatalog.Count) { $vIdx = 0 }
        $ver = $state.OfficeCatalog[$vIdx]
        $eIdx = [math]::Max(0, $controls.CmbOfficeEdition.SelectedIndex)
        $ed = if ($ver.Editions -and $eIdx -lt $ver.Editions.Count) { $ver.Editions[$eIdx] } else { $ver.Editions[0] }
        $lIdx = [math]::Max(0, $controls.CmbOfficeLanguage.SelectedIndex)
        $langCode = if ($state.OfficeLanguageOptions -and $lIdx -lt $state.OfficeLanguageOptions.Count) { ($state.OfficeLanguageOptions[$lIdx].Codes -join ' + ') } else { 'he-il' }
        $archText = if ($controls.CmbOfficeArch.SelectedIndex -eq 1) { 'x86 (32-bit)' } else { 'x64 (64-bit)' }
        $modeText = if ($controls.CmbOfficeMode.SelectedItem) { "$($controls.CmbOfficeMode.SelectedItem)" } else { 'Online' }

        $addonsOnly = ($controls.ChkOfficeAddonsOnly -and $controls.ChkOfficeAddonsOnly.IsChecked -eq $true)
        $projIdx = if ($controls.CmbOfficeProject) { [math]::Max(0, $controls.CmbOfficeProject.SelectedIndex) } else { 0 }
        $visIdx  = if ($controls.CmbOfficeVisio)   { [math]::Max(0, $controls.CmbOfficeVisio.SelectedIndex) }   else { 0 }
        $projId  = if ($ver.ProjectOptions -and $projIdx -lt $ver.ProjectOptions.Count) { [string]$ver.ProjectOptions[$projIdx].ProductId } else { '' }
        $visId   = if ($ver.VisioOptions   -and $visIdx  -lt $ver.VisioOptions.Count)   { [string]$ver.VisioOptions[$visIdx].ProductId }   else { '' }
        $proofing = ($controls.ChkOfficeProofing -and $controls.ChkOfficeProofing.IsChecked -eq $true)

        $controls.ValOfficeSumProduct.Text = if ($addonsOnly) { "$(if ($state.Lang -eq 'he') { 'תוספים בלבד (ללא חבילת ליבה)' } else { 'Add-ons Only (Skip Core Office)' }) · $($ed.Channel)" } else { "$($ed.ProductId)  ($($ed.Channel))" }
        $controls.ValOfficeSumTarget.Text = "$langCode  ·  $archText"
        $controls.ValOfficeSumMode.Text = $modeText

        $addonParts = @()
        if ($projId) { $addonParts += $projId }
        if ($visId)  { $addonParts += $visId }
        if ($proofing) { $addonParts += 'ProofingTools' }
        if ($state.OfficeExcludedApps.Count -gt 0) { $addonParts += ("-" + ($state.OfficeExcludedApps.Count) + " excluded") }
        $controls.ValOfficeSumAddons.Text = if ($addonParts.Count -gt 0) { $addonParts -join '  |  ' } elseif ($state.Lang -eq 'he') { 'חבילה מלאה ללא תוספים' } else { 'Standard Suite (No extras)' }

        $pidStr = [string]$ed.ProductId
        $isHome = $pidStr -match 'HomeStudent|Home2024'
        $isBiz = $pidStr -match 'HomeBusiness|BusinessRetail'
        $accBrush = $window.FindResource('AccentBrush')
        $subBrush = $window.FindResource('BorderBrushSubtle')

        $tileMap = @(
            @{ Tile = $controls.TileOfficeWord;      Id = 'Word';       NA = $false }
            @{ Tile = $controls.TileOfficeExcel;     Id = 'Excel';      NA = $false }
            @{ Tile = $controls.TileOfficePpt;       Id = 'PowerPoint'; NA = $false }
            @{ Tile = $controls.TileOfficeOutlook;   Id = 'Outlook';    NA = $isHome }
            @{ Tile = $controls.TileOfficeOneNote;   Id = 'OneNote';    NA = $false }
            @{ Tile = $controls.TileOfficeAccess;    Id = 'Access';     NA = ($isHome -or $isBiz) }
            @{ Tile = $controls.TileOfficePublisher; Id = 'Publisher';  NA = ($isHome -or $isBiz) }
            @{ Tile = $controls.TileOfficeTeams;     Id = 'Teams';      NA = $isHome }
            @{ Tile = $controls.TileOfficeOneDrive;  Id = 'OneDrive';   NA = $false }
            @{ Tile = $controls.TileOfficeLync;      Id = 'Lync';       NA = ($isHome -or $isBiz) }
        )
        foreach ($tm in $tileMap) {
            $excluded = $addonsOnly -or $tm.NA -or $state.OfficeExcludedApps.Contains($tm.Id)
            $tm.Tile.Opacity = if ($excluded) { 0.30 } else { 1.0 }
            $tm.Tile.BorderBrush = if ($excluded) { $subBrush } else { $accBrush }
        }
        if ($controls.TileOfficeProject) {
            $hasPrj = -not [string]::IsNullOrWhiteSpace($projId)
            $controls.TileOfficeProject.Opacity = if ($hasPrj) { 1.0 } else { 0.38 }
            $controls.TileOfficeProject.BorderBrush = if ($hasPrj) { $accBrush } else { $subBrush }
        }
        if ($controls.TileOfficeVisio) {
            $hasVis = -not [string]::IsNullOrWhiteSpace($visId)
            $controls.TileOfficeVisio.Opacity = if ($hasVis) { 1.0 } else { 0.38 }
            $controls.TileOfficeVisio.BorderBrush = if ($hasVis) { $accBrush } else { $subBrush }
        }

        if ($controls.TxtOfficeXmlLive) {
            try {
                $langs = if ($state.OfficeLanguageOptions -and $lIdx -lt $state.OfficeLanguageOptions.Count) { @($state.OfficeLanguageOptions[$lIdx].Codes) } else { @('he-il') }
                $arch = if ($controls.CmbOfficeArch.SelectedIndex -eq 1) { '32' } else { '64' }
                $silent = ($controls.ChkOfficeSilent -and $controls.ChkOfficeSilent.IsChecked -eq $true)
                $remMsi = (-not $controls.ChkOfficeRemoveMsi -or $controls.ChkOfficeRemoveMsi.IsChecked -eq $true)
                $enUpd  = (-not $controls.ChkOfficeUpdates   -or $controls.ChkOfficeUpdates.IsChecked -eq $true)
                $srcP   = if ($controls.CmbOfficeMode.SelectedIndex -ge 1) { $script:OfflineOfficeDir } else { '' }
                $keyV   = if ($controls.TxtOfficeProductKey) { $controls.TxtOfficeProductKey.Text.Trim().ToUpperInvariant() } else { '' }
                $coreId = if ($addonsOnly) { '' } else { $ed.ProductId }
                $controls.TxtOfficeXmlLive.Text = New-TechFlexOfficeXml -VersionId $ver.Id -ProductId $coreId -Channel $ed.Channel -Architecture $arch -Languages $langs -ExcludedAppIds @($state.OfficeExcludedApps) -VisioProductId $visId -ProjectProductId $projId -IncludeProofingTools $proofing -SourcePath $srcP -ProductKey $keyV -SilentInstall $silent -RemoveMsi $remMsi -EnableUpdates $enUpd
            } catch { }
        }
    }

    $refreshOfficeBanner = {
        $s = $state.Strings
        if (-not $s -or -not $controls.TxtOfficeStatusBadge) { return }
        try {
            $cur = Test-OfficeInstalled
            if ($cur -and $cur.Installed) {
                $controls.TxtOfficeStatusBadge.Text = ($s.OfficeStatusFound -f $cur.Summary)
                $controls.DotOfficeStatus.Fill = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#22C55E')
            } else {
                $controls.TxtOfficeStatusBadge.Text = $s.OfficeStatusNone
                $controls.DotOfficeStatus.Fill = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8B7CF6')
            }
        } catch { }
    }

    $refreshBackupKpis = {
        if ($state.BkpKpiBusy -or -not $controls.ValBkpWifi) { return }
        $state.BkpKpiBusy = $true
        $controls.ValBkpRestore.Text = '...'
        $controls.ValBkpWifi.Text = '...'
        $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
        $ps = [powershell]::Create(); $ps.Runspace = $rs
        $ps.AddScript({
            param($IsHe)
            $rpTxt = if ($IsHe) { '0 נקודות (מוכן)' } else { '0 points (Ready)' }
            try {
                $rps = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Sort-Object -Property SequenceNumber -Descending)
                if ($rps.Count -gt 0) {
                    $latestDt = ''
                    try { $latestDt = ([System.Management.ManagementDateTimeConverter]::ToDateTime([string]$rps[0].CreationTime)).ToString('dd/MM HH:mm') } catch { }
                    $rpTxt = if ($IsHe) { "$($rps.Count) נקודות ($latestDt)" } else { "$($rps.Count) points ($latestDt)" }
                }
            } catch { }
            $wifiCnt = 0
            try {
                $out = netsh wlan show profiles 2>$null
                $wifiCnt = @($out | Where-Object { $_ -match 'All User Profile\s*:' -or $_ -match ':\s+\S+' } | Select-Object -Skip 1).Count
            } catch { }
            @{ Restore = $rpTxt; Wifi = $wifiCnt }
        }).AddArgument($state.Lang -eq 'he') | Out-Null
        $h = $ps.BeginInvoke()
        $tm = [System.Windows.Threading.DispatcherTimer]::new()
        $tm.Interval = [TimeSpan]::FromMilliseconds(180)
        $tm.Tag = @{ PS = $ps; H = $h; RS = $rs }
        $tm.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.H.IsCompleted) { return }
            $sender.Stop()
            try {
                $r = @($tg.PS.EndInvoke($tg.H))[0]
                if ($r) {
                    $controls.ValBkpRestore.Text = [string]$r.Restore
                    $controls.ValBkpWifi.Text = if ($state.Lang -eq 'he') { "$($r.Wifi) רשתות שמורות" } else { "$($r.Wifi) saved profiles" }
                }
            } catch { }
            finally { try { $tg.PS.Dispose() } catch { }; try { $tg.RS.Dispose() } catch { }; $state.BkpKpiBusy = $false }
        })
        $tm.Start()
    }

    $controls.CmbOfficeVersion.Add_SelectionChanged({
        $idx = $controls.CmbOfficeVersion.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $state.OfficeCatalog.Count) { return }
        $ver = $state.OfficeCatalog[$idx]
        $controls.CmbOfficeEdition.Items.Clear()
        foreach ($ed in $ver.Editions) {
            $controls.CmbOfficeEdition.Items.Add($(if ($state.Lang -eq 'he') { ConvertTo-TfxBidiSafe $ed.Name } else { $ed.Name })) | Out-Null
        }
        if ($controls.CmbOfficeEdition.Items.Count -gt 0) { $controls.CmbOfficeEdition.SelectedIndex = 0 }

        if ($controls.CmbOfficeProject) {
            $controls.CmbOfficeProject.Items.Clear()
            foreach ($po in @($ver.ProjectOptions)) {
                $lbl = if ($po.ProductId -eq '') { $(if ($state.Lang -eq 'he') { 'ללא (None)' } else { 'None' }) } else { $(if ($state.Lang -eq 'he') { ConvertTo-TfxBidiSafe $po.Name } else { $po.Name }) }
                $controls.CmbOfficeProject.Items.Add($lbl) | Out-Null
            }
            if ($controls.CmbOfficeProject.Items.Count -gt 0) { $controls.CmbOfficeProject.SelectedIndex = 0 }
        }
        if ($controls.CmbOfficeVisio) {
            $controls.CmbOfficeVisio.Items.Clear()
            foreach ($vo in @($ver.VisioOptions)) {
                $lbl = if ($vo.ProductId -eq '') { $(if ($state.Lang -eq 'he') { 'ללא (None)' } else { 'None' }) } else { $(if ($state.Lang -eq 'he') { ConvertTo-TfxBidiSafe $vo.Name } else { $vo.Name }) }
                $controls.CmbOfficeVisio.Items.Add($lbl) | Out-Null
            }
            if ($controls.CmbOfficeVisio.Items.Count -gt 0) { $controls.CmbOfficeVisio.SelectedIndex = 0 }
        }
        & $updateOfficePreview
    })
    foreach ($cmb in $controls.CmbOfficeEdition, $controls.CmbOfficeLanguage, $controls.CmbOfficeArch, $controls.CmbOfficeMode, $controls.CmbOfficeProject, $controls.CmbOfficeVisio) {
        if ($cmb) { $cmb.Add_SelectionChanged($updateOfficePreview) }
    }
    foreach ($chk in $controls.ChkOfficeAddonsOnly, $controls.ChkOfficeProofing, $controls.ChkOfficeSilent, $controls.ChkOfficeRemoveMsi, $controls.ChkOfficeUpdates) {
        if ($chk) { $chk.Add_Checked($updateOfficePreview); $chk.Add_Unchecked($updateOfficePreview) }
    }
    if ($controls.TxtOfficeProductKey) { $controls.TxtOfficeProductKey.Add_TextChanged($updateOfficePreview) }

    # Interactive click-to-toggle on all 10 Office/Project/Visio visual icon tiles
    foreach ($pair in @(
        @{ Tile = $controls.TileOfficeWord;      AppId = 'Word' }
        @{ Tile = $controls.TileOfficeExcel;     AppId = 'Excel' }
        @{ Tile = $controls.TileOfficePpt;       AppId = 'PowerPoint' }
        @{ Tile = $controls.TileOfficeOutlook;   AppId = 'Outlook' }
        @{ Tile = $controls.TileOfficeOneNote;   AppId = 'OneNote' }
        @{ Tile = $controls.TileOfficeAccess;    AppId = 'Access' }
        @{ Tile = $controls.TileOfficePublisher; AppId = 'Publisher' }
        @{ Tile = $controls.TileOfficeTeams;     AppId = 'Teams' }
        @{ Tile = $controls.TileOfficeOneDrive;  AppId = 'OneDrive' }
        @{ Tile = $controls.TileOfficeLync;      AppId = 'Lync' }
    )) {
        $appIdCopy = $pair.AppId
        $pair.Tile.Add_MouseLeftButtonUp({
            if ($state.OfficeExcludedApps.Contains($appIdCopy)) { [void]$state.OfficeExcludedApps.Remove($appIdCopy) }
            else { [void]$state.OfficeExcludedApps.Add($appIdCopy) }
            & $updateOfficePreview
        }.GetNewClosure())
    }
    if ($controls.TileOfficeProject) {
        $controls.TileOfficeProject.Add_MouseLeftButtonUp({
            if ($controls.CmbOfficeProject.Items.Count -gt 1) {
                $controls.CmbOfficeProject.SelectedIndex = if ($controls.CmbOfficeProject.SelectedIndex -gt 0) { 0 } else { 1 }
            }
        })
    }
    if ($controls.TileOfficeVisio) {
        $controls.TileOfficeVisio.Add_MouseLeftButtonUp({
            if ($controls.CmbOfficeVisio.Items.Count -gt 1) {
                $controls.CmbOfficeVisio.SelectedIndex = if ($controls.CmbOfficeVisio.SelectedIndex -gt 0) { 0 } else { 1 }
            }
        })
    }

    $controls.BtnOfficePreset365.Add_Click({
        $controls.CmbOfficeVersion.SelectedIndex = 0
        if ($controls.CmbOfficeEdition.Items.Count -gt 0) { $controls.CmbOfficeEdition.SelectedIndex = 0 }
        $controls.ChkOfficeAddonsOnly.IsChecked = $false
        & $updateOfficePreview
    })
    $controls.BtnOfficePreset2024.Add_Click({
        for ($i = 0; $i -lt $state.OfficeCatalog.Count; $i++) { if ($state.OfficeCatalog[$i].Id -eq '2024') { $controls.CmbOfficeVersion.SelectedIndex = $i; break } }
        $controls.ChkOfficeAddonsOnly.IsChecked = $false
        & $updateOfficePreview
    })
    $controls.BtnOfficePresetHome.Add_Click({
        for ($i = 0; $i -lt $state.OfficeCatalog.Count; $i++) {
            if ($state.OfficeCatalog[$i].Id -eq '2021') {
                $controls.CmbOfficeVersion.SelectedIndex = $i
                for ($j = 0; $j -lt $state.OfficeCatalog[$i].Editions.Count; $j++) {
                    if ($state.OfficeCatalog[$i].Editions[$j].ProductId -match 'HomeStudent') { $controls.CmbOfficeEdition.SelectedIndex = $j; break }
                }
                break
            }
        }
        $controls.ChkOfficeAddonsOnly.IsChecked = $false
        & $updateOfficePreview
    })
    if ($controls.BtnOfficePresetProBundle) {
        $controls.BtnOfficePresetProBundle.Add_Click({
            for ($i = 0; $i -lt $state.OfficeCatalog.Count; $i++) { if ($state.OfficeCatalog[$i].Id -eq '2024') { $controls.CmbOfficeVersion.SelectedIndex = $i; break } }
            $controls.ChkOfficeAddonsOnly.IsChecked = $false
            if ($controls.CmbOfficeProject.Items.Count -gt 1) { $controls.CmbOfficeProject.SelectedIndex = 1 }
            if ($controls.CmbOfficeVisio.Items.Count -gt 1) { $controls.CmbOfficeVisio.SelectedIndex = 1 }
            & $updateOfficePreview
        })
    }

    $applyTheme = {
        param([string]$Theme)
        $themes = Get-TfxThemes
        if (-not $themes.Contains($Theme)) { $Theme = 'Dark' }
        $state.Theme = $Theme
        $state.ThemeIsLight = [bool]$themes[$Theme].IsLight
        $bc = [System.Windows.Media.BrushConverter]::new()
        $palette = $themes[$Theme].Colors
        $state.Palette = $palette
        if ($state.Pro -and $state.Pro.Ui -and $state.Pro.Ui.Theme -ne $Theme) { $state.Pro.Ui.Theme = $Theme; if ($proSaveUi) { & $proSaveUi } }
        foreach ($k in $palette.Keys) {
            $window.Resources[$k] = $bc.ConvertFromString($palette[$k])
        }
        if ($state.Strings) {
            $controls.TxtThemeToggle.Text = if ($state.Lang -eq 'he') { $themes[$Theme].He } else { $themes[$Theme].En }
            $controls.IconThemeToggle.Text = [char]0xE790
        }
        & $buildAppCards
        & $setNavHighlight $state.ActivePage
        if ($state.ActivePage -eq 12) { & $refreshToolbox }
        if ($state.ActivePage -eq 15) { & $refreshOss }
        if ($setNetworkBadge) { & $setNetworkBadge }
        if ($refreshCmdGrid) { & $refreshCmdGrid }
        if ($proRefresh) { & $proRefresh }
        if ($hwView) { & $hwView.SetLanguage ($state.Lang -eq 'he') $state.ThemeIsLight }
        if ($browserView) { & $browserView.SetLanguage ($state.Lang -eq 'he') $state.ThemeIsLight }
        $window.UpdateLayout()
    }

    $applyLanguage = {
        param([string]$Lang)
        $state.Lang = $Lang
        $s = Get-LocalizationStrings -Lang $Lang
        $state.Strings = $s

        $controls.RootGrid.FlowDirection = if (Test-TechFlexRtl $Lang $s) { 'RightToLeft' } else { 'LeftToRight' }
        $controls.TxtConsole.FlowDirection = 'LeftToRight'
        $window.UpdateLayout()

        $controls.TxtAppTitle.Text = $s.AppTitle
        $controls.TxtAppSubtitle.Text = $s.AppSubtitle
        $controls.TxtVersionBadge.Text = $s.VersionBadge
        $controls.TxtLangToggle.Text = $s.LangToggle

        $controls.LblComputerName.Text = $s.SysInfoComputerName
        $controls.LblIPv4.Text = $s.SysInfoIPv4
        $controls.LblMAC.Text = $s.SysInfoMAC
        $controls.LblWindows.Text = $s.SysInfoWindows

        foreach ($b in @($controls.BtnCopyComputerName, $controls.BtnCopyIPv4, $controls.BtnCopyMAC, $controls.BtnCopyWindows)) { $b.ToolTip = $s.BtnCopy }
        foreach ($b in @($controls.BtnRefreshAll1, $controls.BtnRefreshAll2, $controls.BtnRefreshAll3, $controls.BtnRefreshAll4)) { $b.ToolTip = $s.BtnRefresh }

        $controls.TxtNavNetwork.Text = $s.NavNetwork
        $controls.TxtNavHwDash.Text = $s.NavHwDash
        if ($controls.TxtNavBrowser) { $controls.TxtNavBrowser.Text = $s.NavBrowser }
        $controls.TxtNavDiagnostics.Text = $s.NavDiagnostics
        $controls.TxtNavSoftware.Text = $s.NavSoftware
        $controls.TxtNavOffice.Text = $s.NavOffice
        $controls.TxtNavIso.Text = $s.NavIso
        $controls.TxtNavDrivers.Text = $s.NavDrivers
        $controls.TxtNavSecurity.Text = $s.NavSecurity
        $controls.TxtNavBackup.Text = $s.NavBackup
        $controls.TxtNavCmdHub.Text = $s.NavCmdHub
        $controls.TxtNavOffline.Text = $s.NavOffline
        $controls.TxtNavSysTools.Text = $s.NavSysTools
        $controls.TxtNavFirstSetup.Text = $s.NavFirstSetup
        $controls.BtnNetTabRepair.Content = $s.NetTabRepair
        $controls.BtnNetTabMgmt.Content = $s.NetTabMgmt
        $controls.TxtNavToolbox.Text = $s.NavToolbox
        $controls.TxtNavOss.Text = $s.NavOss
        $controls.TxtNavPiAgent.Text = $s.NavPiAgent
        $controls.TxtNavGrpMain.Text = $s.NavGrpMain
        $controls.TxtNavGrpDeploy.Text = $s.NavGrpDeploy
        $controls.TxtNavGrpMaint.Text = $s.NavGrpMaint
        $controls.LblScanRange.Text = $s.ScanRangeLabel
        $controls.TxtScanStart.Text = $s.ScanStart
        $controls.ChkScanPorts.Content = $s.ScanPorts
        $controls.TxtScanRange.ToolTip = $s.ScanRangeHint
        $controls.BtnScanRdp.Content = $s.ScanRdp
        $controls.BtnScanShare.Content = $s.ScanShare
        $controls.BtnScanWeb.Content = $s.ScanWeb
        $controls.BtnScanCopy.Content = $s.ScanCopy
        $controls.BtnScanExport.Content = $s.ScanExport
        $scanCols = @($s.ScanColIP, $s.ScanColName, $s.ScanColKind, $s.ScanColPorts, $s.ScanColMac, $s.ScanColPing)
        for ($ci = 0; $ci -lt 6; $ci++) { $controls.GridScan.Columns[$ci].Header = $scanCols[$ci] }
        # Hebrew device types read right-to-left inside the (left-to-right) grid
        $kindStyle = [System.Windows.Style]::new([System.Windows.Controls.TextBlock])
        $kindStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.FrameworkElement]::FlowDirectionProperty, [System.Windows.FlowDirection]$(if ($Lang -eq 'he') { 'RightToLeft' } else { 'LeftToRight' })))
        $kindStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.FrameworkElement]::HorizontalAlignmentProperty, [System.Windows.HorizontalAlignment]::Left))
        $kindStyle.Setters.Add([System.Windows.Setter]::new([System.Windows.Controls.TextBlock]::TextTrimmingProperty, [System.Windows.TextTrimming]::CharacterEllipsis))
        $controls.GridScan.Columns[2].ElementStyle = $kindStyle
        if ($state.ScanRows) { & $showScanResults } else { $controls.TxtScanSummary.Text = $s.ScanIdle }
        if ($null -ne $state.ActivePage) { & $setNavHighlight $state.ActivePage }
        $controls.TxtSidebarFooter.Text = $s.SidebarFooter
        $controls.TxtNavDisks.Text = $s.NavDisks
        if ($fsView) { & $fsView.SetLanguage ($Lang -eq 'he') }
        if ($diskView) { & $diskView.SetLanguage ($Lang -eq 'he') }
        if ($hwView) { & $hwView.SetLanguage ($Lang -eq 'he') $state.ThemeIsLight }
        if ($browserView) { & $browserView.SetLanguage ($Lang -eq 'he') $state.ThemeIsLight }
        $controls.TxtToolboxHeader.Text = $s.ToolboxHeader
        $controls.TxtToolboxSubheader.Text = $s.ToolboxSubheader
        $controls.TxtToolboxSearch.ToolTip = $s.ToolboxSearchHint
        $controls.TxtOssHeader.Text = $s.OssHeader
        $controls.TxtOssSubheader.Text = $s.OssSubheader
        $controls.TxtOssSearch.ToolTip = $s.OssSearchHint
        if ($state.ActivePage -eq 12) { & $refreshToolbox }
        if ($state.ActivePage -eq 15) { & $refreshOss }
        $controls.TxtPiHeader.Text = $s.PiHeader
        if ($proApplyLang) { & $proApplyLang }
        $controls.TxtPiSubheader.Text = $s.PiSubheader
        $controls.LblPiProvider.Text = $s.PiProvider
        $controls.LblPiModel.Text = $s.PiModel
        $controls.LblPiKey.Text = $s.PiKeyLabel
        $controls.ChkPiRemember.Content = $s.PiRemember
        $controls.ChkPiRemember.ToolTip = $s.PiRememberHint
        $controls.BtnPiSaveKey.Content = $s.PiSaveKey
        $controls.BtnPiGetKey.Content = $s.PiGetKey
        $controls.BtnPiLoadModels.Content = if ($state.Pi -and $state.Pi.Loading) { $s.PiLoading } else { $s.PiLoadModels }
        $controls.BtnPiRedetect.Content = $s.PiRedetect
        $controls.BtnPiSend.Content = if ($state.Pi -and $state.Pi.Busy) { $s.PiThinking } else { $s.PiSend }
        $controls.BtnPiTerminal.Content = $s.PiTerminal
        $controls.BtnPiCopy.Content = $s.PiCopy
        $controls.BtnPiClear.Content = $s.PiNewChat
        $controls.TxtPiPrompt.ToolTip = $s.PiPromptHint
        $controls.TxtPiModel.ToolTip = $s.PiModelHint
        $controls.TxtPiChat.FlowDirection = if ($state.Lang -eq 'he') { 'RightToLeft' } else { 'LeftToRight' }
        $controls.TxtPiPrompt.FlowDirection = $controls.TxtPiChat.FlowDirection
        if ($state.Pi -and $piRenderProviders) { & $piRenderProviders }

        $controls.TxtNetHeader.Text = $s.NetHeader
        $controls.TxtNetSubheader.Text = $s.NetSubheader
        $controls.TxtNetReleaseIP.Text = $s.NetReleaseIP
        $controls.TxtNetReleaseIPDesc.Text = $s.NetReleaseIPDesc
        $controls.TxtNetRenewIP.Text = $s.NetRenewIP
        $controls.TxtNetRenewIPDesc.Text = $s.NetRenewIPDesc
        $controls.TxtNetFlushDNS.Text = $s.NetFlushDNS
        $controls.TxtNetFlushDNSDesc.Text = $s.NetFlushDNSDesc
        $controls.TxtNetFullReset.Text = $s.NetFullReset
        $controls.TxtNetFullResetDesc.Text = $s.NetFullResetDesc
        $controls.TxtNetPingTest.Text = $s.NetPingTest
        $controls.TxtNetPingTestDesc.Text = $s.NetPingTestDesc
        $controls.TxtNetOpenAdapters.Text = $s.NetOpenAdapters
        $controls.TxtNetOpenAdaptersDesc.Text = $s.NetOpenAdaptersDesc
        $controls.TxtNetAdaptersTitle.Text = $s.NetAdaptersTitle

        $controls.TxtAppsHeader.Text = $s.AppsHeader
        $controls.TxtAppsSubheader.Text = $s.AppsSubheader
        $controls.TxtAppsIntegrityHint.Text = $s.AppsIntegrityHint
        $controls.BtnAppsSelectAll.Content = $s.AppsSelectAll
        $controls.BtnAppsTechPack.Content = $s.AppsSelectTechPack
        $controls.BtnAppsClearAll.Content = $s.AppsClearAll
        $controls.BtnAppsInstall.Content = $s.AppsInstallSelected
        $controls.BtnAppsBulkUninstall.Content = $s.AppsBulkUninstall
        $controls.BtnAppsDownloadOffline.Content = $s.AppsDownloadOffline
        $controls.BtnAppsWinstallOpen.Content = $s.AppsWinstallOpen
        $controls.TxtWsSearchHint.Text = $s.WsSearchHint
        $controls.TxtWsSearchBtn.Text = $s.WsSearch
        $controls.BtnWsRgOpen.Content = $s.RgBtnOpenLinkBar
        $controls.TxtRgHeader.Text = $s.RgHeader
        $controls.TxtRgSubheader.Text = $s.RgSubheader
        $controls.TxtRgUrlHint.Text = $s.RgUrlHint
        $controls.BtnRgPasteFetch.Content = $s.RgBtnPasteFetch
        $controls.BtnRgFetch.Content = $s.RgBtnFetch
        $controls.BtnRgInstallRec.Content = $s.RgBtnInstallRec
        $controls.BtnRgInstallChecked.Content = $s.RgBtnInstallChecked
        $controls.BtnRgSaveOffline.Content = $s.RgBtnSaveOffline
        $controls.BtnRgCopyLink.Content = $s.RgBtnCopyLink
        if (-not $controls.TxtRgStatus.Text) { $controls.TxtRgStatus.Text = $s.RgStatusIdle }
        $controls.BtnWsStore.Content = $s.WsStore
        $controls.BtnWsUpgradeAll.Content = $s.WsUpgradeAll
        $controls.TxtWsPackHint.Text = $s.WsPackHint
        $controls.BtnWsRemove.Content = $s.WsRemove
        $controls.BtnWsClear.Content = $s.WsClear
        $controls.BtnWsImport.Content = $s.WsImport
        $controls.TxtWsInstallPack.Text = $s.WsInstallPack
        $controls.BtnWsExport.Content = $s.WsExport
        $controls.BtnWsCopyCmd.Content = $s.WsCopyCmd
        $controls.TxtWsMore.Text = $s.WsLoadMore
        $controls.TxtWsBack.Text = $s.WsBack
        $controls.TxtWsPackBack.Text = $s.WsBack
        $backGlyph = if ($Lang -eq 'he') { [string][char]0xE72A } else { [string][char]0xE72B }
        $controls.GlyphWsBack.Text = $backGlyph; $controls.GlyphWsPackBack.Text = $backGlyph
        $controls.BtnWsDetInstall.Content = $s.WsInstallNow
        $controls.BtnWsDetHome.Content = $s.WsHomepage
        $controls.BtnWsDetSite.Content = $s.WsOpenSite
        $controls.BtnWsPvSite.Content = $s.WsOpenSite
        $controls.TxtWsDetVersionLbl.Text = $s.WsVersion
        $controls.TxtWsDetCmdLbl.Text = $s.WsCommand
        $controls.BtnWsDetCopy.Content = $s.WsCopy
        $controls.TxtWsDetIdLbl.Text = $s.WsPackageId
        $controls.TxtWsDetLicenseLbl.Text = $s.WsLicense
        $controls.TxtWsDetMinOsLbl.Text = $s.WsMinOs
        $controls.TxtWsDetTagsLbl.Text = $s.WsTags
        $controls.TxtWsDetAboutLbl.Text = $s.WsAbout
        $controls.TxtWsPvAddAll.Text = $s.WsAddAll
        $controls.BtnWsPvInstall.Content = $s.WsInstallThisPack
        if ($state.WsRefreshPack) { & $state.WsRefreshPack }
        if ($state.WsLangChanged) { & $state.WsLangChanged }
        $controls.BtnAppsWinstallImport.Content = $s.AppsWinstallImport
        $controls.BtnAppsWinstallExport.Content = $s.AppsWinstallExport
        $controls.TxtAppsSysinternalsGroup.Text = $s.AppsSysinternalsGroup
        $controls.TxtAppsHardwareGroup.Text = $s.AppsHardwareGroup
        $controls.TxtAppsNetBootGroup.Text = $s.AppsNetBootGroup
        $controls.TxtAppsGitHubGroup.Text = $s.AppsGitHubGroup
        $controls.TxtAppsStoreGroup.Text = $s.AppsStoreGroup
        $controls.TxtAppsFreewareGroup.Text = $s.AppsFreewareGroup

        $controls.TxtOfficeHeader.Text = $s.OfficeHeader
        $controls.TxtOfficeSubheader.Text = $s.OfficeSubheader
        $controls.TxtOfficeConfigTitle.Text = $s.OfficeConfigTitle
        $controls.TxtOfficePreviewTitle.Text = $s.OfficePreviewTitle
        $controls.TxtOfficePreset365.Text = $s.OfficePreset365
        $controls.TxtOfficePreset2024.Text = $s.OfficePreset2024
        $controls.TxtOfficePresetHome.Text = $s.OfficePresetHome
        $controls.TxtOfficePresetProBundle.Text = $s.OfficePresetProBundle
        $controls.TxtOfficeAddonsTitle.Text = $s.OfficeAddonsTitle
        $controls.LblOfficeProject.Text = $s.OfficeProjectLabel
        $controls.LblOfficeVisio.Text = $s.OfficeVisioLabel
        $controls.ChkOfficeAddonsOnly.Content = $s.OfficeChkAddonsOnly
        $controls.ChkOfficeProofing.Content = $s.OfficeChkProofing
        $controls.TxtOfficeBehaviorTitle.Text = $s.OfficeBehaviorTitle
        $controls.ChkOfficeSilent.Content = $s.OfficeChkSilent
        $controls.ChkOfficeRemoveMsi.Content = $s.OfficeChkRemoveMsi
        $controls.ChkOfficeUpdates.Content = $s.OfficeChkUpdates
        $controls.BtnOfficeQuickRepair.Content = $s.OfficeBtnQuickRepair
        $controls.BtnOfficeFullRepair.Content = $s.OfficeBtnFullRepair
        $controls.TxtOfficeTilesHint.Text = $s.OfficeTilesHint
        $controls.TxtOfficeAppProject.Text = $s.OfficeAppProject
        $controls.TxtOfficeAppVisio.Text = $s.OfficeAppVisio
        $controls.LblOfficeSumProduct.Text = $s.OfficeSummaryProduct
        $controls.LblOfficeSumAddons.Text = $s.OfficeSummaryAddons
        $controls.LblOfficeSumTarget.Text = $s.OfficeSummaryTarget
        $controls.LblOfficeSumMode.Text = $s.OfficeSummaryMode
        $controls.TxtOfficeLiveXmlTitle.Text = $s.OfficeLiveXmlTitle
        $controls.BtnOfficeCopyXml.Content = $s.OfficeBtnCopyXml
        $controls.TxtOfficeCleanupHint.Text = $s.OfficeCleanupHint
        $controls.TxtOfficeAppWord.Text = $s.OfficeAppWord
        $controls.TxtOfficeAppExcel.Text = $s.OfficeAppExcel
        $controls.TxtOfficeAppPowerPoint.Text = $s.OfficeAppPowerPoint
        $controls.TxtOfficeAppOutlook.Text = $s.OfficeAppOutlook
        $controls.TxtOfficeAppOneNote.Text = $s.OfficeAppOneNote
        $controls.TxtOfficeAppAccess.Text = $s.OfficeAppAccess
        $controls.TxtOfficeAppPublisher.Text = $s.OfficeAppPublisher
        $controls.TxtOfficeAppTeams.Text = $s.OfficeAppTeams
        $controls.LblOfficeVersion.Text = $s.OfficeVersionLabel
        $controls.LblOfficeEdition.Text = $s.OfficeEditionLabel
        $controls.LblOfficeLanguage.Text = $s.OfficeLanguageLabel
        $controls.LblOfficeArch.Text = $s.OfficeArchLabel
        $controls.LblOfficeMode.Text = $s.OfficeModeLabel
        $controls.LblOfficeProductKey.Text = $s.OfficeProductKeyLabel
        $controls.BtnOfficeDeploy.Content = $s.OfficeBtnDeploy
        $controls.BtnOfficeSwitch.Content = $s.OfficeBtnSwitch
        $controls.BtnOfficeScrub.Content = $s.OfficeBtnScrub
        $controls.BtnOfficePreviewXml.Content = $s.OfficeBtnPreviewXml

        $controls.TxtOfflineHeader.Text = $s.OfflineHeader
        $controls.TxtOfflineSubheader.Text = $s.OfflineSubheader
        $controls.LblOfflinePath.Text = $s.OfflinePathLabel
        $controls.LblOfflineCount.Text = $s.OfflineAppsCountLabel
        $controls.LblOfflineOfficeCache.Text = $s.OfflineOfficeCacheLabel
        $controls.ChkForceOffline.Content = $s.OfflineForceToggle
        $controls.BtnOfflineOpenFolder.Content = $s.OfflineBtnOpenFolder
        $controls.BtnOfflineOpenOffice.Content = $s.OfflineBtnOpenOfficeCache
        $controls.BtnOfflineRescan.Content = $s.OfflineBtnRescan
        $controls.TxtOfflineEmptyTitle.Text = $s.OfflineEmptyTitle
        $controls.TxtOfflineEmptyDesc.Text = $s.OfflineEmptyDesc
        $controls.TxtOfflineQuickWinstall.Text = $s.OfflineQuickWinstall
        $controls.TxtOfflineQuickOffice.Text = $s.OfflineQuickOffice

        $controls.TxtSysHeader.Text = $s.SysHeader
        $controls.TxtSysSubheader.Text = $s.SysSubheader
        $controls.TxtSysRepairGroup.Text = $s.SysRepairGroup
        $controls.ChkSysAutoRestore.Content = $s.SysAutoRestoreChk
        $controls.BtnSysRestorePt.Content = $s.SysBtnRestorePt
        $controls.BtnSysRstrui.Content = $s.SysBtnRstrui
        $controls.TxtSysSfc.Text = $s.SysSfc
        $controls.TxtSysSfcDesc.Text = $s.SysSfcDesc
        $controls.TxtSysDism.Text = $s.SysDism
        $controls.TxtSysDismDesc.Text = $s.SysDismDesc
        $controls.TxtSysDismClean.Text = $s.SysDismClean
        $controls.TxtSysDismCleanDesc.Text = $s.SysDismCleanDesc
        $controls.TxtSysWinUpdateReset.Text = $s.SysWinUpdateReset
        $controls.TxtSysWinUpdateResetDesc.Text = $s.SysWinUpdateResetDesc
        $controls.TxtSysChkdsk.Text = $s.SysChkdsk
        $controls.TxtSysChkdskDesc.Text = $s.SysChkdskDesc
        $controls.TxtSysClearTemp.Text = $s.SysClearTemp
        $controls.TxtSysClearTempDesc.Text = $s.SysClearTempDesc
        $controls.TxtSysBatteryReport.Text = $s.SysBatteryReport
        $controls.TxtSysBatteryReportDesc.Text = $s.SysBatteryReportDesc
        $controls.TxtSysUpdate.Text = $s.SysUpdate
        $controls.TxtSysUpdateDesc.Text = $s.SysUpdateDesc
        $controls.TxtSysWinUtil.Text = $s.SysWinUtil
        $controls.TxtSysWinUtilDesc.Text = $s.SysWinUtilDesc
        $controls.TxtSysDebloatAll.Text = $s.SysDebloatAll
        $controls.TxtSysDebloatAllDesc.Text = $s.SysDebloatAllDesc
        $controls.TxtSysDebloatTweaks.Text = $s.SysDebloatTweaks
        $controls.TxtSysDebloatTweaksDesc.Text = $s.SysDebloatTweaksDesc
        $controls.TxtSysConsolesGroup.Text = $s.SysConsolesGroup
        $controls.BtnSysTaskMgr.Content = $s.SysTaskMgr
        $controls.BtnSysDevMgmt.Content = $s.SysDevMgmt
        $controls.BtnSysServices.Content = $s.SysServices
        $controls.BtnSysDiskMgmt.Content = $s.SysDiskMgmt
        $controls.BtnSysEventVwr.Content = $s.SysEventVwr
        $controls.BtnSysResMon.Content = $s.SysResMon
        $controls.BtnSysPerfMon.Content = $s.SysPerfMon
        $controls.BtnSysRegedit.Content = $s.SysRegedit
        $controls.BtnSysGpedit.Content = $s.SysGpedit
        $controls.BtnSysMsinfo.Content = $s.SysMsinfo
        $controls.BtnSysDxdiag.Content = $s.SysDxdiag
        $controls.BtnSysMdsched.Content = $s.SysMdsched
        $controls.BtnSysControl.Content = $s.SysControl
        $controls.BtnSysAppWiz.Content = $s.SysAppWiz
        $controls.BtnSysProtectCfg.Content = $s.SysBtnProtectCfg
        $controls.TxtSysUpdatesGroup.Text = $s.SysUpdatesGroup
        $controls.BtnSysWuPause.Content = $s.SysWuPause
        $controls.BtnSysWuResume.Content = $s.SysWuResume
        $controls.BtnSysWuBlockDrv.Content = $s.SysWuBlockDrivers
        $controls.BtnSysWuAllowDrv.Content = $s.SysWuAllowDrivers
        $controls.BtnSysWuNoReboot.Content = $s.SysWuNoReboot
        $controls.BtnSysWingetUpgrade.Content = $s.SysWingetUpgrade
        $controls.TxtSysPowerGroup.Text = $s.SysPowerGroup
        $controls.BtnSysRestart.Content = $s.SysRestart
        $controls.BtnSysShutdown.Content = $s.SysShutdown
        $controls.BtnSysUefi.Content = $s.SysUefi
        $controls.BtnSysAdvStartup.Content = $s.SysAdvStartup

        $controls.TxtIsoHeader.Text = $s.IsoHeader
        $controls.TxtIsoSubheader.Text = $s.IsoSubheader
        $controls.TxtIsoBadgeUefi.Text = $s.IsoBadgeUefi
        $controls.TxtIsoBadgeOfficial.Text = $s.IsoBadgeOfficial
        $controls.TxtIsoSourceTitle.Text = $s.IsoSourceTitle
        $controls.LblIsoOs.Text = $s.IsoOsLabel
        $controls.LblIsoRelease.Text = $s.IsoReleaseLabel
        $controls.LblIsoEdition.Text = $s.IsoEditionLabel
        $controls.BtnIsoFetchBuilds.Content = $s.IsoBtnFetchBuilds
        $controls.LblIsoLang.Text = $s.IsoLangLabel
        $controls.LblIsoArch.Text = $s.IsoArchLabel
        $controls.LblIsoUsb.Text = $s.IsoUsbLabel
        $controls.BtnIsoRefreshUsb.Content = $s.IsoBtnRefreshUsb
        $controls.BtnIsoDownload.Content = $s.IsoBtnDownload
        $controls.BtnIsoDownloadBurn.Content = $s.IsoBtnDownloadBurn
        $controls.BtnIsoBurnLocal.Content = $s.IsoBtnBurnLocal
        $controls.BtnIsoBuildCustom.Content = $s.IsoBtnBuildCustom
        if ($controls.BtnIsoOpenRufus) { $controls.BtnIsoOpenRufus.Content = $s.IsoBtnOpenRufus }
        if ($controls.TxtIsoRufusGroup) {
            $controls.TxtIsoRufusGroup.Text = $s.IsoRufusGroup
            $controls.LblIsoEngine.Text = $s.IsoEngineLbl
            $controls.LblIsoPartScheme.Text = $s.IsoPartSchemeLbl
            $controls.LblIsoFileSys.Text = $s.IsoFileSysLbl
            $controls.LblIsoCluster.Text = $s.IsoClusterLbl
            $controls.LblIsoVolLabel.Text = $s.IsoVolLabelLbl
            $controls.ChkIsoListFixedUsb.Content = $s.IsoChkListFixed
            $controls.ChkIsoQuickFormat.Content = $s.IsoChkQuickFormat
            $controls.ChkIsoHideUefiNtfs.Content = $s.IsoChkHideUefiNtfs
            $controls.ChkIsoDisableBitLocker.Content = $s.IsoChkDisableBitLocker
        }
        $controls.TxtIsoCustomGroup.Text = $s.IsoCustomGroup
        $controls.ChkIsoBypassWin11.Content = $s.IsoBypassWin11
        $controls.ChkIsoSkipOobe.Content = $s.IsoSkipOobe
        $controls.ChkIsoAutoDebloat.Content = $s.IsoAutoDebloat
        $controls.ChkIsoPostApps.Content = $s.IsoPostApps
        $controls.LblIsoLocalUser.Text = $s.IsoLocalUserLabel
        $controls.LblIsoLocalPass.Text = $s.IsoLocalPassLabel
        $controls.LblIsoCompName.Text = $s.IsoCompNameLabel
        $controls.ChkIsoAutoLogon.Content = $s.IsoAutoLogon
        $controls.BtnIsoPickApps.Content = $s.IsoBtnPickApps

        if ($controls.CmbIsoOs.Items.Count -eq 0) {
            foreach ($isoItem in $state.IsoCatalog) { $controls.CmbIsoOs.Items.Add($isoItem.Name) | Out-Null }
            $controls.CmbIsoOs.SelectedIndex = 0
            foreach ($l in @('English', 'Hebrew', 'English International')) { $controls.CmbIsoLang.Items.Add($l) | Out-Null }
            $controls.CmbIsoLang.SelectedIndex = if ($Lang -eq 'he') { 1 } else { 0 }
            foreach ($a in @('x64', 'ARM64', 'x86')) { $controls.CmbIsoArch.Items.Add($a) | Out-Null }
            $controls.CmbIsoArch.SelectedIndex = 0
        }
        if ($controls.CmbIsoEngine -and $controls.CmbIsoEngine.Items.Count -eq 0) {
            foreach ($eOpt in @('TechFlex + Rufus UEFI:NTFS (Auto-Burn)', 'Rufus 4.16 Official GUI (rufus.ie)')) { $controls.CmbIsoEngine.Items.Add($eOpt) | Out-Null }
            $controls.CmbIsoEngine.SelectedIndex = 0
            foreach ($pOpt in @('GPT (UEFI non-CSM)', 'MBR (BIOS / UEFI-CSM)')) { $controls.CmbIsoPartScheme.Items.Add($pOpt) | Out-Null }
            $controls.CmbIsoPartScheme.SelectedIndex = 0
            foreach ($fOpt in @('Auto (NTFS + Rufus UEFI:NTFS / FAT32)', 'NTFS (Rufus UEFI:NTFS — Unsplit)', 'FAT32 (Universal + Auto DISM Split)', 'exFAT')) { $controls.CmbIsoFileSys.Items.Add($fOpt) | Out-Null }
            $controls.CmbIsoFileSys.SelectedIndex = 0
            foreach ($cOpt in @('Default', '4096 bytes', '8192 bytes', '16 KB', '32 KB')) { $controls.CmbIsoCluster.Items.Add($cOpt) | Out-Null }
            $controls.CmbIsoCluster.SelectedIndex = 0
        }

        $controls.TxtDrvHeader.Text = $s.DrvHeader
        $controls.TxtDrvSubheader.Text = $s.DrvSubheader
        $controls.LblDrvCardBoard.Text = $s.DrvCardBoard
        $controls.LblDrvCardChipGpu.Text = $s.DrvCardChipGpu
        $controls.LblDrvCardHealth.Text = $s.DrvCardHealth
        $controls.LblDrvCardUpdates.Text = $s.DrvCardUpdates
        $controls.BtnDrvScan.Content = $s.DrvBtnScan
        $controls.BtnDrvAutoInstall.Content = $s.DrvBtnAutoInstall
        $controls.BtnDrvSupportPage.Content = $s.DrvBtnSupportPage
        $controls.BtnDrvVendorPicker.Content = $s.DrvBtnVendorPicker
        $controls.BtnDrvBackup.Content = $s.DrvBtnBackup
        $controls.BtnDrvRestore.Content = $s.DrvBtnRestore
        $controls.BtnDrvRefresh.Content = $s.DrvBtnRefresh
        $controls.BtnDrvRstrui.Content = $s.DrvBtnRstrui
        $controls.BtnDrvDevMgr.Content = $s.DrvBtnDevMgr
        $controls.ChkDrvRestorePt.Content = $s.DrvChkRestorePt
        if ($controls.ChkDrvBackupFirst) { $controls.ChkDrvBackupFirst.Content = $s.DrvChkBackupFirst }
        $controls.ChkDrvOemAuto.Content = $s.DrvChkOemAuto
        $controls.ChkDrvBiosUpdate.Content = $s.DrvChkBiosUpdate
        $controls.ChkDrvVendorApps.Content = $s.DrvChkVendorApps
        $controls.ChkDrvOpenVendorPicker.Content = $s.DrvChkOpenVendorPicker
        $controls.ChkDrvSdioFallback.Content = $s.DrvChkSdioFallback
        if ($state.LastDriverScan) { & $renderDriverScan $state.LastDriverScan }
        else {
            $controls.ValDrvHealth.Text = $s.DrvStatusNotScanned
            $controls.ValDrvUpdates.Text = $s.DrvStatusNotScanned
        }
        $controls.CmbIsoRelease.ToolTip = $s.IsoArchiveHint

        $controls.TxtSecHeader.Text = $s.SecHeader
        $controls.TxtSecSubheader.Text = $s.SecSubheader
        $controls.LblSecDefender.Text = $s.SecKpiDefender
        $controls.LblSecFirewall.Text = $s.SecKpiFirewall
        $controls.LblSecBitLocker.Text = $s.SecKpiBitLocker
        $controls.BtnSecScan.Content = $s.SecBtnScan
        $controls.BtnSecFirewall.Content = $s.SecBtnFirewall
        $controls.BtnSecDisableStartup.Content = $s.SecBtnDisableStartup
        $controls.BtnSecCreateAdmin.Content = $s.SecBtnCreateAdmin
        $controls.BtnSecRefresh.Content = $s.SecBtnRefresh
        $controls.TxtSecGrpStartup.Text = $s.SecGrpStartup
        $controls.TxtSecGrpUsers.Text = $s.SecGrpUsers

        $controls.TxtBkpHeader.Text = $s.BkpHeader
        $controls.TxtBkpSubheader.Text = $s.BkpSubheader
        $controls.LblBkpRestore.Text = $s.BkpKpiRestore
        $controls.LblBkpProfile.Text = $s.BkpKpiProfile
        $controls.ValBkpProfile.Text = $s.BkpKpiProfileVal
        $controls.LblBkpWifi.Text = $s.BkpKpiWifi
        $controls.TxtBkpRestoreCardTitle.Text = $s.BkpRestoreCardTitle
        $controls.TxtBkpRestoreCardDesc.Text = $s.BkpRestoreCardDesc
        $controls.BtnBkpManageRestore.Content = $s.BkpBtnManageRestore
        $controls.BtnBkpOpenRstrui.Content = $s.BkpBtnOpenRstrui
        $controls.TxtBkpQuickTitle.Text = $s.BkpQuickTitle
        $controls.TxtBkpBadgeDocs.Text = $s.BkpBadgeDocs
        $controls.TxtBkpBadgeApps.Text = $s.BkpBadgeApps
        $controls.TxtBkpBadgeWifi.Text = $s.BkpBadgeWifi
        $controls.TxtBkpBadgeGuard.Text = $s.BkpBadgeGuard
        $controls.BtnBkpProfile.Content = $s.BkpBtnProfile
        $controls.BtnBkpRestorePt.Content = $s.BkpBtnRestorePt
        $controls.BtnBkpAppsCsv.Content = $s.BkpBtnAppsCsv
        $controls.BtnBkpWifi.Content = $s.BkpBtnWifi
        $controls.TxtBkpSnapTitle.Text = $s.BkpSnapTitle
        $controls.TxtBkpSnapWarn.Text = $s.BkpSnapWarn
        $controls.BtnBkpSnapshotExport.Content = $s.BkpBtnSnapshotExport
        $controls.BtnBkpSnapshotImport.Content = $s.BkpBtnSnapshotImport

        $controls.TxtCmdHeader.Text = $s.CmdHeader
        $controls.TxtCmdSubheader.Text = $s.CmdSubheader
        $controls.BtnCmdRunCustomPs.Content = $s.CmdBtnRunCustomPs
        $controls.BtnCmdRunCustomCmd.Content = $s.CmdBtnRunCustomCmd
        $controls.TxtCmdCustom.ToolTip = $s.CmdCustomPlaceholder
        $controls.TxtCmdSearch.ToolTip = $s.AppsSearchPlaceholder

        $controls.TxtLogHeader.Text = $s.LogHeader
        $controls.BtnCopyLog.Content = $s.LogCopy
        $controls.BtnExpandLog.Content = if ($state.ConsoleExpanded) { $s.LogCollapse } else { $s.LogExpand }
        $controls.BtnClearLog.Content = $s.LogClear
        if (-not $state.IsRunning) { $controls.TxtStatus.Text = $s.StatusReady }

        $controls.TxtDiagHeader.Text = $s.DiagHeader
        $controls.TxtDiagSubheader.Text = $s.DiagSubheader
        $controls.BtnDiagScan.Content = $s.DiagBtnScan
        $controls.BtnDiagAutoFix.Content = $s.DiagBtnAutoFix
        $controls.BtnDiagExport.Content = $s.DiagBtnExport
        $controls.BtnDiagMinidump.Content = $s.DiagBtnMinidump
        $controls.LblDiagHealth.Text = $s.DiagKpiHealth
        $controls.LblDiagBsod.Text = $s.DiagKpiBsod
        $controls.LblDiagHardware.Text = $s.DiagKpiHardware
        $controls.LblDiagResources.Text = $s.DiagKpiResources
        $controls.LblDiagServices.Text = $s.DiagKpiServices
        $controls.TxtDiagSecAlerts.Text = $s.DiagSecAlerts
        $controls.TxtDiagSecCrashes.Text = $s.DiagSecCrashes
        $controls.TxtDiagSecHardware.Text = $s.DiagSecHardware
        $controls.TxtDiagSecProcesses.Text = $s.DiagSecProcesses
        $controls.TxtAiPanelTitle.Text = $s.AiPanelTitle
        $controls.BtnAiAnalyze.Content = $s.AiBtnAnalyze
        $controls.BtnAiMarkWorked.Content = $s.AiBtnMarkWorked
        $controls.TxtAiPrompt.ToolTip = $s.AiPromptPlaceholder
        $controls.TxtGeminiApiKey.ToolTip = $s.AiGeminiKeyPlaceholder
        if (-not $state.LastAiResult) { $controls.TxtAiSummary.Text = $s.AiDefaultText }

        $controls.TxtAppsSearch.ToolTip = $s.AppsSearchPlaceholder
        $thm = (Get-TfxThemes)[$state.Theme]; if ($thm) { $controls.TxtThemeToggle.Text = if ($state.Lang -eq 'he') { $thm.He } else { $thm.En } }
        & $populateOfficeCombos
        & $updateOfficePreview
        & $refreshOfficeBanner
        & $buildAppCards
        & $refreshSysInfo
        & $refreshOfflineRepo

        # Apply Segoe MDL2 icons uniformly across sub-tabs, action buttons, and admin consoles
        $tfxBtnGlyphs = @{
            BtnNetTabRepair = 0xE968; BtnNetTabMgmt = 0xE721
            BtnScanStop = 0xE71A; BtnScanPing = 0xE968; BtnScanRdp = 0xE8AF; BtnScanWeb = 0xE774; BtnScanCopy = 0xE8C8; BtnScanExport = 0xE74E
            BtnDiagScan = 0xE9D9; BtnDiagAutoFix = 0xE90F; BtnDiagExport = 0xE8A5; BtnDiagMinidump = 0xEBE8
            BtnAiAnalyze = 0xE99A; BtnAiMarkWorked = 0xE73E
            BtnWsStore = 0xE719; BtnWsRgOpen = 0xE71B; BtnRgPasteFetch = 0xE77F; BtnRgFetch = 0xE721; BtnRgInstallChecked = 0xE896; BtnRgSaveOffline = 0xE74E; BtnRgCopyLink = 0xE8C8
            BtnWsUpgradeAll = 0xE896; BtnWsRemove = 0xE74D; BtnWsClear = 0xE74D; BtnWsImport = 0xE896; BtnWsExport = 0xE74E; BtnWsCopyCmd = 0xE8C8
            BtnAppsSelectAll = 0xE762; BtnAppsTechPack = 0xE7B8; BtnAppsClearAll = 0xE74D; BtnAppsInstall = 0xE896; BtnAppsBulkUninstall = 0xE74D; BtnAppsDownloadOffline = 0xE896
            BtnAppsWinstallOpen = 0xE774; BtnAppsWinstallImport = 0xE896; BtnAppsWinstallExport = 0xE74E
            BtnOfficeDeploy = 0xE896; BtnOfficeSwitch = 0xE8AB; BtnOfficePreviewXml = 0xE943; BtnOfficeScrub = 0xE74D; BtnOfficeQuickRepair = 0xE90F; BtnOfficeFullRepair = 0xE774
            BtnIsoFetchBuilds = 0xE72C; BtnIsoRefreshUsb = 0xE88E; BtnIsoPickApps = 0xE71D; BtnIsoDownload = 0xE896; BtnIsoDownloadBurn = 0xE945; BtnIsoBurnLocal = 0xE8B7; BtnIsoBuildCustom = 0xE90F; BtnIsoOpenRufus = 0xE945
            BtnOfflineOpenFolder = 0xE8B7; BtnOfflineOpenOffice = 0xE8A5; BtnOfflineRescan = 0xE72C
            BtnDrvScan = 0xE721; BtnDrvAutoInstall = 0xE896; BtnDrvSupportPage = 0xE774; BtnDrvVendorPicker = 0xE71D; BtnDrvBackup = 0xE74E; BtnDrvRestore = 0xE777; BtnDrvRefresh = 0xE72C; BtnDrvRstrui = 0xE777; BtnDrvDevMgr = 0xE7F4
            BtnSecScan = 0xEA18; BtnSecFirewall = 0xE72E; BtnSecDisableStartup = 0xE74D; BtnSecCreateAdmin = 0xE77B; BtnSecRefresh = 0xE72C
            BtnBkpProfile = 0xE8B7; BtnBkpRestorePt = 0xE777; BtnBkpManageRestore = 0xE81C; BtnBkpOpenRstrui = 0xE777; BtnBkpAppsCsv = 0xE8FD; BtnBkpWifi = 0xE701; BtnBkpSnapshotExport = 0xE74E; BtnBkpSnapshotImport = 0xE896
            BtnSysRestorePt = 0xE777; BtnSysRstrui = 0xE81C; BtnSysProtectCfg = 0xE777; BtnSysWuPause = 0xE769; BtnSysWuResume = 0xE768; BtnSysWuBlockDrivers = 0xE72E; BtnSysWuAllowDrivers = 0xE785; BtnSysWuNoReboot = 0xE7E8; BtnSysWingetUpgrade = 0xE896
            BtnSysTaskMgr = 0xE9D9; BtnSysDevMgmt = 0xE7F4; BtnSysServices = 0xE912; BtnSysDiskMgmt = 0xEDA2; BtnSysEventVwr = 0xE81C; BtnSysResMon = 0xE9D2; BtnSysPerfMon = 0xE9D9
            BtnSysRegedit = 0xE943; BtnSysGpedit = 0xEA18; BtnSysMsinfo = 0xE946; BtnSysDxdiag = 0xE7FC; BtnSysMdsched = 0xE964; BtnSysControl = 0xE713; BtnSysAppWiz = 0xE71D
            BtnCmdRunCustomPs = 0xE756; BtnCmdRunCustomCmd = 0xE756
            BtnPiLoadModels = 0xE72C; BtnPiRedetect = 0xE72C; BtnPiSaveKey = 0xE74E; BtnPiGetKey = 0xE721; BtnPiSend = 0xE724; BtnPiTerminal = 0xE756; BtnPiCopy = 0xE8C8; BtnPiClear = 0xE74D
            BtnProRun = 0xE768; BtnProPreview = 0xE890; BtnProCancel = 0xE71A; BtnProFav = 0xE734; BtnProCopy = 0xE8C8; BtnProCopyRedacted = 0xE72E; BtnProSave = 0xE74E
            BtnCopyLog = 0xE8C8; BtnExpandLog = 0xE740; BtnClearLog = 0xE74D
        }
        foreach ($bk in $tfxBtnGlyphs.Keys) {
            $b = $controls[$bk]
            if (-not $b) { continue }
            $txt = if ($b.Content -is [string]) { $b.Content } elseif ($b.Content -is [System.Windows.Controls.StackPanel] -and $b.Content.Children.Count -ge 2) { $b.Content.Children[1].Text } else { '' }
            if ($txt) {
                $sp = [System.Windows.Controls.StackPanel]::new(); $sp.Orientation = 'Horizontal'; $sp.VerticalAlignment = 'Center'
                $ico = [System.Windows.Controls.TextBlock]::new(); $ico.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe MDL2 Assets'); $ico.Text = [string][char]$tfxBtnGlyphs[$bk]; $ico.FontSize = 13; $ico.VerticalAlignment = 'Center'; $ico.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
                $lbl = [System.Windows.Controls.TextBlock]::new(); $lbl.Text = $txt; $lbl.VerticalAlignment = 'Center'
                [void]$sp.Children.Add($ico); [void]$sp.Children.Add($lbl)
                $b.Content = $sp
            }
        }
    }

    # Async Runspace executor so UI never freezes
    # Applies what the running task queued (log lines, stage, progress). Runs on the window's own thread.
    $taskLogBrushes = @{ Dark = @{}; Light = @{} }
    foreach ($k in @{ OK = '#4ADE80'; WARN = '#FBBF24'; ERR = '#F87171'; INFO = '#C3C7D4' }.GetEnumerator()) {
        $b = [System.Windows.Media.BrushConverter]::new().ConvertFromString($k.Value); $b.Freeze(); $taskLogBrushes.Dark[$k.Key] = $b
    }
    foreach ($k in @{ OK = '#15803D'; WARN = '#B45309'; ERR = '#DC2626'; INFO = '#334155' }.GetEnumerator()) {
        $b = [System.Windows.Media.BrushConverter]::new().ConvertFromString($k.Value); $b.Freeze(); $taskLogBrushes.Light[$k.Key] = $b
    }
    $drainTaskUi = {
        $qu = $state.TaskUi
        if (-not $qu) { return }
        $it = $null; $added = $false; $lastMsg = $null
        while ($qu.TryDequeue([ref]$it)) {
            switch ($it.K) {
                'log' {
                    $lvl = $it.Lvl
                    $brushSet = if ($state.ThemeIsLight) { $taskLogBrushes.Light } else { $taskLogBrushes.Dark }
                    $brush = if ($brushSet.ContainsKey($lvl)) { $brushSet[$lvl] } else { $brushSet['INFO'] }
                    $p = [System.Windows.Documents.Paragraph]::new()
                    $p.Margin = [System.Windows.Thickness]::new(0, 1, 0, 1)
                    if ($it.Msg -match '[\u0590-\u05FF]') { $p.FlowDirection = [System.Windows.FlowDirection]::RightToLeft }
                    $r1 = [System.Windows.Documents.Run]::new("[$($it.Ts)][$lvl] "); $r1.Foreground = $brush; $r1.FontWeight = 'Bold'
                    $r2 = [System.Windows.Documents.Run]::new($it.Msg); $r2.Foreground = $brush
                    $p.Inlines.Add($r1); $p.Inlines.Add($r2)
                    $controls.TxtConsole.Document.Blocks.Add($p)
                    $added = $true; $lastMsg = $it.Msg.Trim()
                    if ($lvl -eq 'ERR') { $state.TaskHadError = $true; $state.TaskLastError = ($it.Msg.Trim() -replace '^Unhandled error:\s*', '') }
                    if (-not $state.TaskHasStage -and $lvl -ne 'ERR') { $controls.TxtTaskTitle.Text = $it.Msg.Trim() }
                }
                'stage' {
                    $state.TaskHasStage = $true
                    $state.ProgSample = $null
                    $controls.TxtTaskStep.Text = $(if ($it.Total -gt 1) { $state.Strings.TaskStep -f $it.Step, $it.Total } else { '' })
                    $controls.TxtTaskTitle.Text = $it.Title
                    $controls.TxtTaskPct.Text = ''
                    $controls.TxtTaskDetail.Text = ''
                    $controls.TaskBigProgress.IsIndeterminate = $true
                }
                'prog' {
                    if ($it.Pct -ge 0) {
                        $controls.TaskBigProgress.IsIndeterminate = $false
                        $controls.TaskBigProgress.Value = $it.Pct
                        $controls.TaskProgress.IsIndeterminate = $false
                        $controls.TaskProgress.Value = $it.Pct
                        $controls.TxtTaskPct.Text = "$($it.Pct)%"
                    }
                    $controls.TxtTaskDetail.Text = $it.Detail
                }
            }
        }
        if ($added) {
            $blocks = $controls.TxtConsole.Document.Blocks
            while ($blocks.Count -gt 1500) { $blocks.Remove($blocks.FirstBlock) }
            $controls.TxtConsole.ScrollToEnd()
            $controls.TxtStatus.Text = $lastMsg
        }
    }
    $finishTaskUi = {
        & $drainTaskUi
        $state.IsRunning = $false
        $controls.TaskProgress.IsIndeterminate = $false
        $controls.TaskProgress.Value = 0
        $controls.TxtStatus.Text = $state.Strings.StatusReady
        $controls.TaskBigProgress.IsIndeterminate = $false
        $controls.TxtTaskStep.Text = ''
        $controls.TxtTaskPct.Text = ''
        if ($state.TaskHadError) {
            $controls.TxtTaskTitle.Text = $state.Strings.TaskFailed
            $controls.TxtTaskDetail.FlowDirection = 'LeftToRight'
            $controls.TxtTaskDetail.Text = [string]$state.TaskLastError
            $controls.TaskBigProgress.Value = 0
            $controls.TaskCard.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#DC2626')
        } else {
            $controls.TxtTaskTitle.Text = $state.Strings.TaskDone
            $controls.TaskBigProgress.Value = 100
            $controls.TaskCard.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#16A34A')
        }
    }

    $startAsyncTask = {
        param([scriptblock]$WorkScript, [hashtable]$Params = @{})
        if ($state.IsRunning) {
            $busyTask = [string]$controls.TxtTaskTitle.Text
            [System.Windows.MessageBox]::Show(($state.Strings.TaskBusy -f $busyTask), $state.Strings.AppTitle, 'OK', 'Warning') | Out-Null
            return
        }

        $state.IsRunning = $true
        $controls.TxtStatus.Text = $state.Strings.StatusRunning
        $controls.TaskProgress.IsIndeterminate = $true
        $state.TaskHasStage = $false
        $state.TaskHadError = $false
        $state.TaskLastError = ''
        $state.ProgSample = $null
        # The task thread only queues what the window should show; the task timer below applies it.
        # (Dispatcher.Invoke with a scriptblock from the task runspace cost ~250 ms of frozen window per line.)
        $state.TaskUi = [System.Collections.Concurrent.ConcurrentQueue[object]]::new()
        $state.ProgLastPost = [datetime]::MinValue
        $controls.TaskCard.Visibility = 'Visible'
        if (-not $state.ConsoleExpanded -and $controls.ConsoleRow.Height.Value -lt 250) { $controls.ConsoleRow.Height = [System.Windows.GridLength]::new(250) }
        $controls.TaskCard.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($state.Palette.BorderStrong)
        $controls.TxtTaskStep.Text = ''
        $controls.TxtTaskTitle.Text = $state.Strings.TaskWorking
        $controls.TxtTaskPct.Text = ''
        $controls.TxtTaskDetail.Text = ''
        $controls.TxtTaskDetail.ClearValue([System.Windows.FrameworkElement]::FlowDirectionProperty)
        $controls.TaskBigProgress.IsIndeterminate = $true
        $taskStartedAt = Get-Date
        $controls.TxtTaskTimer.Text = '00:00'

        $rs = [runspacefactory]::CreateRunspace()
        $rs.ApartmentState = 'STA'
        $rs.ThreadOptions = 'ReuseThread'
        $rs.Open()
        $rs.SessionStateProxy.SetVariable('SyncState', $state)
        $rs.SessionStateProxy.SetVariable('SyncWindow', $window)
        $rs.SessionStateProxy.SetVariable('SyncControls', $controls)
        $rs.SessionStateProxy.SetVariable('ModulesDir', $script:ModulesDir)
        $rs.SessionStateProxy.SetVariable('AppRoot', $script:AppRoot)
        $rs.SessionStateProxy.SetVariable('OfflineAppsDir', $script:OfflineAppsDir)
        $rs.SessionStateProxy.SetVariable('OfflineOfficeDir', $script:OfflineOfficeDir)
        $rs.SessionStateProxy.SetVariable('OfflineIsoDir', $script:OfflineIsoDir)
        $rs.SessionStateProxy.SetVariable('TaskParams', $Params)

        $ps = [powershell]::Create()
        $ps.Runspace = $rs

        $wrapper = {
            . (Join-Path $ModulesDir 'sysinfo.ps1')
            . (Join-Path $ModulesDir 'network.ps1')
            . (Join-Path $ModulesDir 'apps.ps1')
            . (Join-Path $ModulesDir 'office.ps1')
            . (Join-Path $ModulesDir 'sysutils.ps1')
            . (Join-Path $ModulesDir 'diagnostics.ps1')
            . (Join-Path $ModulesDir 'ai_agent.ps1')
            . (Join-Path $ModulesDir 'autorepair.ps1')
            . (Join-Path $ModulesDir 'iso.ps1')
            . (Join-Path $ModulesDir 'debloat.ps1')
            . (Join-Path $ModulesDir 'drivers.ps1')
            . (Join-Path $ModulesDir 'security.ps1')
            . (Join-Path $ModulesDir 'backup.ps1')
            . (Join-Path $ModulesDir 'snapshot.ps1')
            . (Join-Path $ModulesDir 'diskmgr.ps1')
            . (Join-Path $ModulesDir 'updates.ps1')
            . (Join-Path $ModulesDir 'cmdhub.ps1')
            . (Join-Path $ModulesDir 'remote.ps1')
            . (Join-Path $ModulesDir 'toolbox.ps1')
            . (Join-Path $ModulesDir 'netscan.ps1')

            $logCb = {
                param([string]$Msg, [string]$Lvl = 'INFO')
                if ($Lvl -eq 'ERROR') { $Lvl = 'ERR' }
                $SyncState.TaskUi.Enqueue(@{ K = 'log'; Msg = [string]$Msg; Lvl = $Lvl; Ts = (Get-Date).ToString('HH:mm:ss') })
            }

            # Plain-language progress card hooks (modules call Write-TaskStage / Save-UrlToFile reports here).
            $fmtSize = {
                param([double]$Bytes)
                # Hebrew units keep the line purely right-to-left (WPF ignores Unicode embedding marks).
                $he = ($SyncState.Lang -eq 'he')
                if ($Bytes -ge 1GB) { "{0:N2} $(if ($he) { 'ג״ב' } else { 'GB' })" -f ($Bytes / 1GB) } else { "{0:N0} $(if ($he) { 'מ״ב' } else { 'MB' })" -f ($Bytes / 1MB) }
            }
            $TechFlexStageCb = {
                param([int]$Step, [int]$Total, [string]$En, [string]$He)
                if ($SyncWindow.Dispatcher.HasShutdownStarted) { return }
                # Built here, not inside Dispatcher.Invoke: a scriptblock evaluator run on the UI thread would deadlock this runspace.
                $stageTitle = if ($SyncState.Lang -eq 'he' -and $He) { [regex]::Replace(($He -replace '\s*\([A-Za-z][^()]*\)', ''), '[A-Za-z0-9][A-Za-z0-9 .()\-/]*[A-Za-z0-9)]', { param($m) [string][char]0x202A + $m.Value + [char]0x202C }) + [char]0x200F } else { $En }
                $SyncState.TaskUi.Enqueue(@{ K = 'stage'; Step = $Step; Total = $Total; Title = $stageTitle })
            }
            $TechFlexProgressCb = {
                param([string]$Label, [int64]$Read, [int64]$Total)
                if ($SyncWindow.Dispatcher.HasShutdownStarted) { return }
                $now = Get-Date
                if (($now - $SyncState.ProgLastPost).TotalMilliseconds -lt 200 -and $Read -lt $Total) { return }
                $SyncState.ProgLastPost = $now
                $s0 = $SyncState.ProgSample
                if (-not $s0 -or $s0.Label -ne $Label -or $Read -lt $s0.Bytes) { $SyncState.ProgSample = @{ Label = $Label; Time = $now; Bytes = $Read; Speed = 0.0 }; $s0 = $SyncState.ProgSample }
                $dt = ($now - $s0.Time).TotalSeconds
                if ($dt -ge 2) {
                    $inst = ($Read - $s0.Bytes) / $dt
                    $speed = if ($s0.Speed -gt 0) { 0.6 * $s0.Speed + 0.4 * $inst } else { $inst }
                    $SyncState.ProgSample = @{ Label = $Label; Time = $now; Bytes = $Read; Speed = $speed }
                }
                $speedNow = $SyncState.ProgSample.Speed
                $S = $SyncState.Strings
                $parts = @()
                $parts += $(if ($Total -gt 0) { $S.TaskOf -f (& $fmtSize $Read), (& $fmtSize $Total) } else { & $fmtSize $Read })
                if ($speedNow -gt 0) {
                    $parts += ("{0:N1} $(if ($SyncState.Lang -eq 'he') { 'מ״ב לשנייה' } else { 'MB/s' })" -f ($speedNow / 1MB))
                    if ($Total -gt 0) {
                        $left = [math]::Max(0, ($Total - $Read) / $speedNow)
                        $leftTxt = if ($left -ge 90) { $S.TaskMin -f [math]::Ceiling($left / 60) } else { $S.TaskSec -f [math]::Ceiling($left) }
                        $parts += ($S.TaskLeft -f $leftTxt)
                    }
                }
                $detail = $parts -join '   ·   '
                $pct = if ($Total -gt 0) { [math]::Min(100, [math]::Floor($Read * 100 / $Total)) } else { -1 }
                $SyncState.TaskUi.Enqueue(@{ K = 'prog'; Pct = $pct; Detail = $detail })
            }

            try {
                & ([scriptblock]::Create($TaskParams.ScriptBody))
            }
            catch {
                & $logCb "Unhandled error: $($_.Exception.Message)" 'ERR'
            }
        }

        $Params['ScriptBody'] = $WorkScript.ToString()
        $ps.AddScript($wrapper.ToString()) | Out-Null
        $handle = $ps.BeginInvoke()

        $timer = [System.Windows.Threading.DispatcherTimer]::new()
        $timer.Interval = [TimeSpan]::FromMilliseconds(200)
        $timer.Tag = @{ PS = $ps; Handle = $handle; RS = $rs; Started = $taskStartedAt }
        $timer.Add_Tick({
            param($sender, $e)
            $tag = $sender.Tag
            $elapsed = (Get-Date) - $tag.Started
            $controls.TxtTaskTimer.Text = '{0:mm\:ss}' -f $elapsed
            & $drainTaskUi
            if ($tag.Handle.IsCompleted) {
                $sender.Stop()
                $controls.TxtTaskTimer.Text = ''
                try { $tag.PS.EndInvoke($tag.Handle) } catch { $state.TaskUi.Enqueue(@{ K = 'log'; Msg = "Unhandled error: $($_.Exception.Message)"; Lvl = 'ERR'; Ts = (Get-Date).ToString('HH:mm:ss') }) }
                & $finishTaskUi
                $tag.PS.Dispose()
                $tag.RS.Dispose()
                & $refreshSysInfoAsync
                & $refreshOfflineRepo
                if ($controls.AppsCatalogScroll.Visibility -eq 'Visible') { & $buildAppCards }   # the old catalog is hidden
                if ($state.LastDiagReport) { & $renderDiagnostics $state.LastDiagReport }
                if ($state.LastAiResult) { & $renderAiResult $state.LastAiResult }
                if ($state.IsoLiveRels -and $state.IsoLiveRels.Count -gt 0) {
                    $controls.CmbIsoRelease.Items.Clear()
                    foreach ($r in $state.IsoLiveRels) { $controls.CmbIsoRelease.Items.Add($r) | Out-Null }
                    $controls.CmbIsoRelease.SelectedIndex = 0
                    & $writeLog "Loaded $($state.IsoLiveRels.Count) live release(s) from Microsoft." 'OK'
                    $state.IsoLiveRels = $null
                }
                if ($state.ScanNew) {
                    $state.ScanNew = $false
                    & $showScanResults
                    if ($state.ActivePage -eq 0) { & $setNavHighlight 0 }
                }
                if ($state.DriverScanReady) {
                    $state.DriverScanReady = $false
                    if ($state.LastDriverScan) { & $renderDriverScan $state.LastDriverScan }
                    if ($state.DriverAutoResult) {
                        $drvRes = $state.DriverAutoResult
                        $state.DriverAutoResult = $null
                        $state.OpenVendorPickerAfterScan = $false
                        if ($drvRes.RebootRequired) {
                            [System.Windows.MessageBox]::Show($state.Strings.DrvRebootNotice, $state.Strings.DrvHeader, 'OK', 'Information') | Out-Null
                        }
                    }
                    elseif ($state.OpenVendorPickerAfterScan) {
                        $state.OpenVendorPickerAfterScan = $false
                        if ($state.LastDriverScan -and $state.LastDriverScan.Profile) {
                            & $showVendorSoftwarePicker $state.LastDriverScan.Profile $true
                        }
                    }
                }
                if ($null -ne $state.PendingAutoFixes) {
                    $fixesToRun = @($state.PendingAutoFixes)
                    $state.PendingAutoFixes = $null
                    $s = $state.Strings
                    if ($fixesToRun.Count -eq 0) {
                        [System.Windows.MessageBox]::Show($s.AutoFixNoneFound, $s.AutoFixTitle, 'OK', 'Information') | Out-Null
                    }
                    else {
                        $listLines = for ($idx = 0; $idx -lt $fixesToRun.Count; $idx++) {
                            $txt = if ($state.Lang -eq 'he') { $fixesToRun[$idx].TitleHe } else { $fixesToRun[$idx].TitleEn }
                            "$($idx + 1). $txt"
                        }
                        $msg = $s.AutoFixConfirmHeader + ($listLines -join "`n") + $s.AutoFixConfirmFooter
                        if ([System.Windows.MessageBox]::Show($msg, $s.AutoFixTitle, 'YesNo', 'Question') -eq 'Yes') {
                            $langNow = $state.Lang
                            & $startAsyncTask {
                                Invoke-AutoFixPlan -Fixes $TaskParams.Fixes -LogCallback $logCb
                                $rep2 = Invoke-DeepSystemDiagnostics -LogCallback $logCb
                                $aiRes2 = Invoke-AiDiagnosticAgent -AppRoot $AppRoot -Report $rep2 -Lang $TaskParams.Lang -SaveToHistory $true -LogCallback $logCb
                                $SyncState.LastDiagReport = $rep2; $SyncState.LastAiResult = $aiRes2
                            } @{ Fixes = $fixesToRun; Lang = $langNow }
                        }
                    }
                }
            }
        })
        $timer.Start()
    }

    $renderDiagnostics = {
        param([psobject]$Report)
        if (-not $Report) { return }
        $state.LastDiagReport = $Report
        $controls.ValDiagHealth.Text = "$($Report.Score)/100 ($($Report.Verdict))"
        $healthColor = switch ($Report.Verdict) {
            'HEALTHY'  { '#4ADE80' }
            'WARNING'  { '#FBBF24' }
            default    { '#F87171' }
        }
        $controls.ValDiagHealth.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($healthColor)
        $controls.CardDiagHealth.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($healthColor)

        $controls.ValDiagBsod.Text = "$($Report.DumpCount) Dumps | $($Report.BugCheckCount) BSOD | $($Report.KP41Count) KP41"
        $controls.ValDiagHardware.Text = "Disks: $($Report.DiskStatus) | Faults: $($Report.DeviceFaults)"
        $controls.ValDiagResources.Text = "CPU $($Report.CpuLoadPct)% | RAM $($Report.RamUsedPct)% ($($Report.RamTotalGb)GB)"
        $rebText = if ($Report.RebootPending) { 'Reboot Pending' } else { 'No Reboot' }
        $controls.ValDiagServices.Text = "$($Report.StoppedAutoSvc) Stopped | $rebText"

        $controls.GridDiagAlerts.ItemsSource = @($Report.Alerts)
        $controls.GridDiagCrashes.ItemsSource = @($Report.Crashes)
        $controls.GridDiagHardware.ItemsSource = @($Report.Hardware)
        $controls.GridDiagProcesses.ItemsSource = @($Report.Processes)
    }

    $renderAiResult = {
        param([psobject]$AiRes)
        if (-not $AiRes) { return }
        $state.LastAiResult = $AiRes
        $controls.TxtAiModeBadge.Text = "[$($AiRes.Mode) | Scans: $($AiRes.HistoryCount)]"
        $controls.TxtAiSummary.Text = $AiRes.SummaryText
    }

    # Get-Disk takes about half a second: read the USB drives on a background thread.
    $refreshUsbList = {
        param([switch]$Announce)
        if ($state.UsbLoading) { return }
        $state.UsbLoading = $true
        $incFixed = ($controls.ChkIsoListFixedUsb -and $controls.ChkIsoListFixedUsb.IsChecked -eq $true)
        $bg = [powershell]::Create()
        # Pass the function as it is defined now, so a replaced one (tests, screenshots) is used too.
        $bg.AddScript({ param($fn, $fx) ${function:Get-ConnectedUsbDrives} = [scriptblock]::Create($fn); , @(Get-ConnectedUsbDrives -IncludeFixedUsb:$fx) }).AddArgument([string]${function:Get-ConnectedUsbDrives}).AddArgument([bool]$incFixed) | Out-Null
        $bgTimer = [System.Windows.Threading.DispatcherTimer]::new()
        $bgTimer.Interval = [TimeSpan]::FromMilliseconds(200)
        $bgTimer.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke(); Announce = [bool]$Announce }
        $bgTimer.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.Handle.IsCompleted) { return }
            $sender.Stop()
            $drives = @()
            try { $drives = @($tg.PS.EndInvoke($tg.Handle)); if ($drives.Count -eq 1 -and $drives[0] -is [array]) { $drives = @($drives[0]) } } catch { }
            $tg.PS.Dispose()
            $drives = @($drives | Where-Object { $_ })
            $state.UsbDrives = $drives
            $prev = "$($controls.CmbIsoUsb.SelectedItem)"
            $controls.CmbIsoUsb.Items.Clear()
            foreach ($d in $drives) { $controls.CmbIsoUsb.Items.Add($d.Display) | Out-Null }
            if ($controls.CmbIsoUsb.Items.Count -gt 0) { $i = $controls.CmbIsoUsb.Items.IndexOf($prev); $controls.CmbIsoUsb.SelectedIndex = [math]::Max(0, $i) }
            $state.UsbLoading = $false
            if ($tg.Announce) { & $writeLog "USB list refreshed ($($drives.Count) drive(s))." 'INFO' }
        })
        $bgTimer.Start()
    }

    $renderDriverScan = {
        param($scan)
        if (-not $scan) { return }
        $s = $state.Strings
        $p = $scan.Profile
        $controls.ValDrvBoard.Text = "$($p.BoardDisplay) · $($p.BiosVersion)"
        $controls.ValDrvBoard.ToolTip = "$($p.SystemManufacturer) $($p.SystemModel) | BIOS: $($p.BiosDisplay)"
        $controls.ValDrvChipGpu.Text = "$($p.CpuVendor) · $($p.GpuDisplay)"
        $controls.ValDrvChipGpu.ToolTip = "$($p.CpuName)`n$($p.GpuDisplay)`n$($p.NetDisplay)"

        $bcDrv = [System.Windows.Media.BrushConverter]::new()
        $issues = $scan.Summary.ProblemCount
        $gen = $scan.Summary.GenericCount
        if ($issues -eq 0 -and $gen -eq 0) {
            $controls.ValDrvHealth.Text = $s.DrvHealthOk
            $controls.ValDrvHealth.Foreground = $bcDrv.ConvertFromString($(if ($state.ThemeIsLight) { '#15803D' } else { '#4ADE80' }))
        } else {
            $controls.ValDrvHealth.Text = ($s.DrvHealthIssues -f $issues, $gen)
            $controls.ValDrvHealth.Foreground = $bcDrv.ConvertFromString($(if ($issues -gt 0) { if ($state.ThemeIsLight) { '#DC2626' } else { '#F87171' } } else { if ($state.ThemeIsLight) { '#B45309' } else { '#FBBF24' } }))
        }

        if ($scan.WuDriversBlocked) {
            $controls.ValDrvUpdates.Text = $s.DrvUpdatesBlocked
            $controls.ValDrvUpdates.Foreground = $bcDrv.ConvertFromString($(if ($state.ThemeIsLight) { '#B45309' } else { '#FBBF24' }))
        } elseif ($scan.Summary.WuUpdatesCount -gt 0) {
            $controls.ValDrvUpdates.Text = ($s.DrvUpdatesCount -f $scan.Summary.WuUpdatesCount)
            $controls.ValDrvUpdates.Foreground = $bcDrv.ConvertFromString($(if ($state.ThemeIsLight) { '#B45309' } else { '#FBBF24' }))
        } else {
            $controls.ValDrvUpdates.Text = $s.DrvUpdatesNone
            $controls.ValDrvUpdates.Foreground = $bcDrv.ConvertFromString($(if ($state.ThemeIsLight) { '#15803D' } else { '#4ADE80' }))
        }

        $controls.GridDriversHw.ItemsSource = @($scan.Rows)
    }

    # Runs in its own background runspace (not the shared task slot) so the window never freezes
    # and the page loads even while a long task such as an ISO download is running.
    $refreshDriversHw = {
        if ($state.DrvLoading) { return }
        $state.DrvLoading = $true
        $controls.BtnDrvRefresh.IsEnabled = $false
        $controls.GridDriversHw.ItemsSource = @([PSCustomObject]@{ Category = '...'; Component = $state.Strings.DrvLoading; Value = '' })
        $bg = [powershell]::Create()
        $bg.AddScript({
            param($m)
            . (Join-Path $m 'drivers.ps1')
            @{ Rows = @(Get-FullHardwareInventory); Profile = (Get-MotherboardAndSystemProfile) }
        }).AddArgument($script:ModulesDir) | Out-Null
        $bgTimer = [System.Windows.Threading.DispatcherTimer]::new()
        $bgTimer.Interval = [TimeSpan]::FromMilliseconds(250)
        $bgTimer.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke() }
        $bgTimer.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.Handle.IsCompleted) { return }
            $sender.Stop()
            $res = $null
            try { $res = @($tg.PS.EndInvoke($tg.Handle))[0] } catch { & $writeLog "Hardware inventory failed: $($_.Exception.Message)" 'ERR' }
            $tg.PS.Dispose()
            $rows = if ($res -and $res.Rows) { @($res.Rows) } else { @() }
            if (-not ($rows | Where-Object { $_.Category -eq 'Problem' })) {
                $rows += [PSCustomObject]@{ Category = 'Drivers'; Component = $state.Strings.DrvProblemsNone; Value = 'OK' }
            }
            if ($res -and $res.Profile -and -not $state.LastDriverScan) {
                $p = $res.Profile
                $controls.ValDrvBoard.Text = "$($p.BoardDisplay) · $($p.BiosVersion)"
                $controls.ValDrvBoard.ToolTip = "$($p.SystemManufacturer) $($p.SystemModel) | BIOS: $($p.BiosDisplay)"
                $controls.ValDrvChipGpu.Text = "$($p.CpuVendor) · $($p.GpuDisplay)"
                $controls.ValDrvChipGpu.ToolTip = "$($p.CpuName)`n$($p.GpuDisplay)"
                $state.LastBoardProfile = $p
            }
            $controls.GridDriversHw.ItemsSource = $rows
            $controls.BtnDrvRefresh.IsEnabled = $true
            $state.DrvLoading = $false
        })
        $bgTimer.Start()
    }

    # Background runspace: loading the Defender / firewall / BitLocker modules takes ~7 s and used to freeze the window.
    $refreshSecurityTab = {
        if ($state.SecLoading) { return }
        $state.SecLoading = $true
        foreach ($v in $controls.ValSecDefender, $controls.ValSecFirewall, $controls.ValSecBitLocker) { $v.Text = '...' }
        $bg = [powershell]::Create()
        $bg.AddScript({
            param($m)
            . (Join-Path $m 'security.ps1')
            @{ Sec = Get-SecurityStatusSummary; Startup = @(Get-StartupEntries); Users = @(Get-LocalUsersOverview) }
        }).AddArgument($script:ModulesDir) | Out-Null
        $bgTimer = [System.Windows.Threading.DispatcherTimer]::new()
        $bgTimer.Interval = [TimeSpan]::FromMilliseconds(250)
        $bgTimer.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke() }
        $bgTimer.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.Handle.IsCompleted) { return }
            $sender.Stop()
            try {
                $r = @($tg.PS.EndInvoke($tg.Handle))[0]
                $controls.ValSecDefender.Text = $r.Sec.Defender
                $controls.ValSecFirewall.Text = $r.Sec.Firewall
                $controls.ValSecBitLocker.Text = $r.Sec.BitLocker
                $controls.GridSecStartup.ItemsSource = @($r.Startup)
                $controls.GridSecUsers.ItemsSource = @($r.Users)
            }
            catch { & $writeLog "Security status failed: $($_.Exception.Message)" 'ERR' }
            $tg.PS.Dispose()
            $state.SecLoading = $false
        })
        $bgTimer.Start()
    }

    # Embedded First Setup Wizard view inside the main window (native theme & live EN/HE switching)
    $fsView = New-FirstSetupView -Hebrew:($defaultLang -eq 'he') -EmbeddedDynamicResources:$true -AppRoot $script:AppRoot -OnStartAction {
        param($choice)
        if ($choice.CleanupOnlineInstallRoot) { $state.CleanupInstallOnExit = $true }
        $capturedChoice = $choice
        $offlineDir = $script:OfflineAppsDir
        $rootDir = $script:AppRoot
        & $startAsyncTask 'First Setup Wizard' {
            Invoke-FirstSetupWizard `
                -Profile $capturedChoice.Profile `
                -Steps $capturedChoice.Steps `
                -AppIds $capturedChoice.AppIds `
                -DebloatOptions $capturedChoice.DebloatOptions `
                -SettingsOptions $capturedChoice.SettingsOptions `
                -OfficeConfig $capturedChoice.OfficeConfig `
                -OfflineAppsDir $offlineDir `
                -AppRoot $rootDir `
                -CleanupTempFiles $capturedChoice.CleanupTempFiles `
                -LogCallback $logCb
        } -SuccessMessage 'First setup completed. Please restart the PC if drivers/updates were installed.'
    } -OnCancelAction {
        $fsView.ResetToProfile.Invoke()
        try { Invoke-FirstSetupCleanup -AppRoot $script:AppRoot -LogCallback $null | Out-Null } catch { }
        & $writeLog 'First Setup selections reset and temporary files cleaned.' 'OK'
    }
    $controls.PageFirstSetup.Child = $fsView.RootElement
    $diskView = New-TechFlexDiskManagerView -Hebrew:($defaultLang -eq 'he') -OwnerWindow $window -RunAsyncAction $startAsyncTask -LogCallback $writeLog
    $controls.PageDisks.Child = $diskView.RootElement
    $hwView = New-TechFlexHardwareDashboardView -Hebrew:($defaultLang -eq 'he') -Light:($state.ThemeIsLight) -ModulesDir $script:ModulesDir -ElevateAction {
        try {
            $curExe = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
            if ($curExe -notmatch 'powershell(\.exe)?$|pwsh(\.exe)?$') {
                Start-Process -FilePath $curExe -Verb RunAs
            } else {
                $sf = Join-Path $script:AppRoot 'TechFlex-Toolkit.ps1'
                Start-Process -FilePath $curExe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$sf`"" -Verb RunAs
            }
        } catch { }
    } -LogCallback $writeLog
    $controls.PageHwDash.Child = $hwView.RootElement
    $browserView = New-TechFlexBrowserView -Hebrew:($defaultLang -eq 'he') -Light:($state.ThemeIsLight) -LogCallback $writeLog
    $controls.PageBrowser.Child = $browserView.RootElement

    $openUrlInApp = {
        param([string]$Url, [switch]$NewTab)
        if (-not $Url) { return }
        & $setNavHighlight 18
        & $browserView.OpenUrl $Url -NewTab:$NewTab
    }

    # Navigation Events
    $controls.NavBtnNetwork.Add_Click({ & $setNavHighlight 0 })
    $controls.NavBtnHwDash.Add_Click({ & $setNavHighlight 17 })
    $controls.NavBtnBrowser.Add_Click({ & $setNavHighlight 18 })
    $controls.NavBtnFirstSetup.Add_Click({ & $setNavHighlight 11 })
    $setNetTab = {
        param([string]$Tab)
        $isMgmt = ($Tab -eq 'mgmt')
        $controls.NetRepairPane.Visibility = if ($isMgmt) { 'Collapsed' } else { 'Visible' }
        $controls.RemoteScanPane.Visibility = if ($isMgmt) { 'Visible' } else { 'Collapsed' }
        $controls.BtnNetTabRepair.Style = $window.FindResource($(if ($isMgmt) { 'FluentButton' } else { 'AccentButton' }))
        $controls.BtnNetTabMgmt.Style = $window.FindResource($(if ($isMgmt) { 'AccentButton' } else { 'FluentButton' }))
    }
    $controls.BtnNetTabRepair.Add_Click({ & $setNetTab 'repair' })
    $controls.BtnNetTabMgmt.Add_Click({ & $setNetTab 'mgmt' })
    $controls.NavBtnDiagnostics.Add_Click({ & $setNavHighlight 1 })
    $controls.NavBtnSoftware.Add_Click({ & $setNavHighlight 2; & $setAppsTab })
    $controls.NavBtnOffice.Add_Click({ & $setNavHighlight 3; & $refreshOfficeBanner; & $updateOfficePreview })
    $controls.NavBtnIso.Add_Click({ & $setNavHighlight 4; & $refreshUsbList })
    $controls.NavBtnDrivers.Add_Click({ & $setNavHighlight 5; if (-not $state.DriversLoaded) { $state.DriversLoaded = $true; & $refreshDriversHw } })
    $controls.NavBtnSecurity.Add_Click({ & $setNavHighlight 6; if (-not $state.SecurityLoaded) { $state.SecurityLoaded = $true; & $refreshSecurityTab } })
    $state.CmdCategory = 'All'
    # One Segoe MDL2 glyph and colour per command category (pills and cards).
    $cmdCatLook = @{
        'All' = @(0xE71D, '#8B7CF6'); 'Network & DNS' = @(0xE968, '#3B82F6'); 'System & Hardware' = @(0xE7F4, '#06B6D4')
        'Repair & Disk' = @(0xE90F, '#F59E0B'); 'Processes & Services' = @(0xE912, '#A855F7'); 'Event Logs & Updates' = @(0xE895, '#10B981')
        'Security & Firewall' = @(0xEA18, '#EF4444'); 'Packages & PowerShell' = @(0xE7B8, '#0EA5E9'); 'Wi-Fi' = @(0xE701, '#3B82F6')
        'Storage & Files' = @(0xEDA2, '#F97316'); 'Users & Accounts' = @(0xE716, '#EC4899'); 'Domain & Enterprise' = @(0xE821, '#6366F1')
        'Remote & RDP' = @(0xE8AF, '#14B8A6'); 'Power & Battery' = @(0xE83F, '#84CC16'); 'Printers' = @(0xE749, '#64748B')
        'Office & Apps' = @(0xE8A5, '#F97316'); 'Registry' = @(0xE943, '#8B5CF6'); 'Windows Settings' = @(0xE713, '#0EA5E9')
        'Tweaks & Explorer' = @(0xEC50, '#EAB308'); 'Files & Text' = @(0xE70F, '#22C55E'); 'WSL & Virtualization' = @(0xEC7A, '#F43F5E')
        'Display & Audio' = @(0xE767, '#D946EF'); 'Performance & Diagnostics' = @(0xE9D9, '#10B981')
        'All PowerShell commands' = @(0xE756, '#38BDF8'); 'All CMD commands' = @(0xE756, '#FBBF24')
    }
    $cmdLook = { param([string]$Cat) $l = $cmdCatLook[$Cat]; if ($l) { $l } else { @(0xE756, '#8B7CF6') } }
    $cmdCardWidth = {
        $sv = $controls.PanelCmdCards.Parent
        $w = if ($sv -and $sv.ActualWidth -gt 100) { $sv.ActualWidth - 18 } else { 860 }
        $n = [math]::Max(1, [math]::Floor($w / 380))
        [math]::Floor($w / $n) - 11   # each card also has a 10px right margin
    }
    $controls.PanelCmdCards.Parent.Add_SizeChanged({
        $cw = & $cmdCardWidth
        foreach ($c in $controls.PanelCmdCards.Children) { if ($c -is [System.Windows.Controls.Border]) { $c.Width = $cw } }
    })
    $refreshCmdGrid = {
        $bc = [System.Windows.Media.BrushConverter]::new()
        # The catalog is read once (and again when the installed commands arrive), not on every visit.
        if (-not $state.CmdAll -or $state.CmdAllInstalled -ne [bool]$state.CmdInstalledLoaded) {
            $state.CmdAll = if ($state.CmdInstalledLoaded) { @(Get-TechFlexCommandCatalog -IncludeInstalled) } else { @(Get-TechFlexCommandCatalog) }
            $state.CmdAllInstalled = [bool]$state.CmdInstalledLoaded
        }
        $all = $state.CmdAll
        if (-not $state.CmdInstalledLoaded -and -not $state.CmdInstalledQueued) {
            # Scanning every PowerShell cmdlet and System32 program takes seconds: a background runspace does it.
            $state.CmdInstalledQueued = $true
            & $writeLog 'CMD Hub: indexing every PowerShell and CMD command on this PC...' 'INFO'
            $bg = [powershell]::Create()
            $bg.AddScript({ param($m) . (Join-Path $m 'cmdhub.ps1'); , @(Get-TechFlexInstalledCommands) }).AddArgument($script:ModulesDir) | Out-Null
            $bgTimer = [System.Windows.Threading.DispatcherTimer]::new()
            $bgTimer.Interval = [TimeSpan]::FromMilliseconds(300)
            $bgTimer.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke() }
            $bgTimer.Add_Tick({
                param($sender, $e)
                $tg = $sender.Tag
                if (-not $tg.Handle.IsCompleted) { return }
                $sender.Stop()
                try {
                    $list = @($tg.PS.EndInvoke($tg.Handle))
                    if ($list.Count -eq 1 -and $list[0] -is [array]) { $list = @($list[0]) }
                    Set-TechFlexInstalledCommands -List $list
                    & $writeLog "CMD Hub: $($list.Count) installed commands added." 'OK'
                } catch { & $writeLog "CMD Hub: indexing failed: $($_.Exception.Message)" 'WARN' }
                $tg.PS.Dispose()
                $state.CmdInstalledLoaded = $true
                if ($state.ActivePage -eq 8) { & $refreshCmdGrid }
            })
            $bgTimer.Start()
        }
        # Coming back to the page with nothing changed: keep the cards that are already there.
        $gridKey = '{0}|{1}|{2}|{3}|{4}' -f $state.CmdCategory, $controls.TxtCmdSearch.Text, $all.Count, $state.Theme, $state.Lang
        if ($state.CmdGridKey -eq $gridKey -and $controls.PanelCmdCards.Children.Count -gt 0) { return }
        $state.CmdGridKey = $gridKey
        $cats = @('All') + @($all | Select-Object -ExpandProperty Category -Unique)
        $controls.PanelCmdCategories.Children.Clear()
        foreach ($cName in $cats) {
            $isAct = ($state.CmdCategory -eq $cName)
            $pill = [System.Windows.Controls.Button]::new()
            $pill.Style = $window.FindResource('FluentButton')
            $look = & $cmdLook $cName
            $pc = [System.Windows.Controls.StackPanel]::new(); $pc.Orientation = 'Horizontal'
            $pg = [System.Windows.Controls.TextBlock]::new(); $pg.Text = [string][char]$look[0]; $pg.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe MDL2 Assets')
            $pg.FontSize = 12; $pg.VerticalAlignment = 'Center'; $pg.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
            $pg.Foreground = $bc.ConvertFromString($(if ($isAct) { $state.Palette.AccentOnText } else { $look[1] }))
            $pt = [System.Windows.Controls.TextBlock]::new(); $pt.Text = $cName; $pt.VerticalAlignment = 'Center'
            $pc.Children.Add($pg) | Out-Null; $pc.Children.Add($pt) | Out-Null
            $pill.Content = $pc
            $pill.Padding = [System.Windows.Thickness]::new(10, 4, 10, 4)
            $pill.Margin = [System.Windows.Thickness]::new(0, 0, 6, 6)
            $pill.FontSize = 11.5
            $pill.FontWeight = if ($isAct) { 'Bold' } else { 'SemiBold' }
            $pill.Foreground = $bc.ConvertFromString($(if ($isAct) { $state.Palette.AccentOnText } else { $state.Palette.NavText }))
            $pill.Background = $bc.ConvertFromString($(if ($isAct) { $state.Palette.AccentStrong } else { $state.Palette.PillBg }))
            $pill.BorderBrush = $bc.ConvertFromString($(if ($isAct) { $state.Palette.AccentStrong } else { $state.Palette.BorderBrushSubtle }))
            $pill.BorderThickness = [System.Windows.Thickness]::new(1)
            $pill.Cursor = [System.Windows.Input.Cursors]::Hand
            $pill.Tag = $cName
            $pill.Add_Click({
                param($sender, $e)
                $state.CmdCategory = [string]$sender.Tag
                & $refreshCmdGrid
            })
            $controls.PanelCmdCategories.Children.Add($pill) | Out-Null
        }

        $q = if ($controls.TxtCmdSearch.Text) { $controls.TxtCmdSearch.Text.Trim().ToLowerInvariant() } else { '' }
        $filtered = @($all | Where-Object {
            ($state.CmdCategory -eq 'All' -or $_.Category -eq $state.CmdCategory) -and
            (-not $q -or $_.Command.ToLowerInvariant().Contains($q) -or $_.Description.ToLowerInvariant().Contains($q) -or $_.Category.ToLowerInvariant().Contains($q))
        })
        $controls.TxtCmdCount.Text = "$([char]0x200E)$($filtered.Count) / $($all.Count)"
        # Thousands of cards would freeze WPF: show the first part and ask to search for the rest.
        $cmdShowMax = 90
        $cmdHidden = $filtered.Count - $cmdShowMax
        if ($cmdHidden -gt 0) { $filtered = @($filtered | Select-Object -First $cmdShowMax) }
        # Same cards as now (e.g. the installed commands just arrived at the end of the list): only the "more" note changes.
        $cardsKey = '{0}|{1}|{2}|{3}' -f $state.Theme, $state.Lang, (($filtered | ForEach-Object { $_.Command }) -join "`n"), $cmdHidden
        if ($state.CmdCardsKey -eq $cardsKey -and $controls.PanelCmdCards.Children.Count -gt 0) { return }
        $cardsSame = $state.CmdCardsKey -and $state.CmdCardsKey.StartsWith(('{0}|{1}|{2}|' -f $state.Theme, $state.Lang, (($filtered | ForEach-Object { $_.Command }) -join "`n")))
        $state.CmdCardsKey = $cardsKey
        if ($cardsSame -and $controls.PanelCmdCards.Children.Count -gt 0) {
            $last = $controls.PanelCmdCards.Children[$controls.PanelCmdCards.Children.Count - 1]
            if ($last -is [System.Windows.Controls.TextBlock] -and $cmdHidden -gt 0) {
                $last.Text = ([regex]'\d+').Replace($last.Text, "$cmdHidden", 1)
                return
            }
        }
        $controls.PanelCmdCards.Children.Clear()

        $cardBg = $bc.ConvertFromString($($state.Palette.CardBg))
        $cardBd = $bc.ConvertFromString($($state.Palette.BorderBrushSubtle))
        $txtPri = $bc.ConvertFromString($($state.Palette.TextPrimary))
        $txtMut = $bc.ConvertFromString($($state.Palette.TextMuted))
        $cardW = & $cmdCardWidth

        foreach ($item in $filtered) {
            $card = [System.Windows.Controls.Border]::new()
            $card.Background = $cardBg
            $card.BorderBrush = $cardBd
            $card.BorderThickness = [System.Windows.Thickness]::new(1)
            $card.CornerRadius = [System.Windows.CornerRadius]::new(12)
            $card.Padding = [System.Windows.Thickness]::new(12, 10, 12, 10)
            $card.Margin = [System.Windows.Thickness]::new(0, 0, 10, 10)
            $card.Width = $cardW

            $stack = [System.Windows.Controls.StackPanel]::new()
            $topGrid = [System.Windows.Controls.Grid]::new()
            $col0 = [System.Windows.Controls.ColumnDefinition]::new(); $col0.Width = [System.Windows.GridLength]::new(1, 'Star')
            $col1 = [System.Windows.Controls.ColumnDefinition]::new(); $col1.Width = 'Auto'
            $topGrid.ColumnDefinitions.Add($col0)
            $topGrid.ColumnDefinitions.Add($col1)

            $metaPanel = [System.Windows.Controls.StackPanel]::new()
            $metaPanel.Orientation = 'Horizontal'
            $metaPanel.VerticalAlignment = 'Center'
            $badge = [System.Windows.Controls.Border]::new()
            $isPs = ($item.Type -eq 'PowerShell')
            $badge.Background = $bc.ConvertFromString($(if ($state.ThemeIsLight) { if ($isPs) { '#E0F2FE' } else { '#FEF3C7' } } elseif ($isPs) { '#0C4A6E' } else { '#451A03' }))
            $badge.CornerRadius = [System.Windows.CornerRadius]::new(4)
            $badge.Padding = [System.Windows.Thickness]::new(6, 2, 6, 2)
            $badge.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)
            $bTxt = [System.Windows.Controls.TextBlock]::new()
            $bTxt.Text = if ($isPs) { 'PS' } else { 'CMD' }
            $bTxt.FontSize = 10
            $bTxt.FontWeight = 'Bold'
            $bTxt.Foreground = $bc.ConvertFromString($(if ($state.ThemeIsLight) { if ($isPs) { '#0369A1' } else { '#92400E' } } elseif ($isPs) { '#38BDF8' } else { '#FBBF24' }))
            $badge.Child = $bTxt

            $catTxt = [System.Windows.Controls.TextBlock]::new()
            $catTxt.Text = $item.Category
            $catTxt.FontSize = 11
            $catTxt.Foreground = $txtMut
            $catTxt.VerticalAlignment = 'Center'
            $metaPanel.Children.Add($badge) | Out-Null
            $metaPanel.Children.Add($catTxt) | Out-Null
            [System.Windows.Controls.Grid]::SetColumn($metaPanel, 0)

            $actPanel = [System.Windows.Controls.StackPanel]::new()
            $actPanel.Orientation = 'Horizontal'
            $btnRun = [System.Windows.Controls.Button]::new()
            $btnRun.Style = $window.FindResource('FluentButton')
            $btnRun.Content = if ($item.Opens) { 'Open' } elseif ($item.HelpOnly) { 'Help' } else { 'Run' }
            $btnRun.Padding = [System.Windows.Thickness]::new(10, 3, 10, 3)
            $btnRun.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
            $btnRun.FontSize = 11
            $btnRun.FontWeight = 'SemiBold'
            $btnRun.Foreground = $bc.ConvertFromString('#FFFFFF')
            $btnRun.Background = $bc.ConvertFromString('#6D5BF5')
            $btnRun.BorderThickness = [System.Windows.Thickness]::new(0)
            $btnRun.Cursor = [System.Windows.Input.Cursors]::Hand
            $btnRun.Tag = $item
            $btnRun.Add_Click({
                param($sender, $e)
                $it = $sender.Tag
                if ($it.Opens) {
                    try { Start-Process -FilePath $it.Command; & $writeLog "Opened: $($it.Command)" 'OK' } catch { & $writeLog "Could not open $($it.Command): $($_.Exception.Message)" 'ERR' }
                    return
                }
                $runText = $it.Command
                if ($it.HelpOnly) {
                    $runText = if ($it.Type -eq 'PowerShell') { "Get-Help $($it.Command) -Full" }
                               else { "$($it.Command) /?" }
                }
                & $showCommandOutputWindow -ShellType $it.Type -CommandText $runText
            })

            $btnCopy = [System.Windows.Controls.Button]::new()
            $btnCopy.Style = $window.FindResource('FluentButton')
            $btnCopy.Content = 'Copy'
            $btnCopy.Padding = [System.Windows.Thickness]::new(8, 3, 8, 3)
            $btnCopy.FontSize = 11
            $btnCopy.Foreground = $txtPri
            $btnCopy.Background = $bc.ConvertFromString($($state.Palette.PillBg))
            $btnCopy.BorderBrush = $cardBd
            $btnCopy.BorderThickness = [System.Windows.Thickness]::new(1)
            $btnCopy.Cursor = [System.Windows.Input.Cursors]::Hand
            $btnCopy.Tag = $item.Command
            $btnCopy.Add_Click({
                param($sender, $e)
                $cmdStr = [string]$sender.Tag
                $controls.TxtCmdCustom.Text = $cmdStr
                if (& $setClipboardSafe $cmdStr) { & $writeLog "$($state.Strings.CopiedMsg): $cmdStr" 'OK' }
            })
            $actPanel.Children.Add($btnRun) | Out-Null
            $actPanel.Children.Add($btnCopy) | Out-Null
            [System.Windows.Controls.Grid]::SetColumn($actPanel, 1)

            $topGrid.Children.Add($metaPanel) | Out-Null
            $topGrid.Children.Add($actPanel) | Out-Null

            $cmdTxt = [System.Windows.Controls.TextBlock]::new()
            $cmdTxt.Text = $item.Command
            $cmdTxt.FontFamily = [System.Windows.Media.FontFamily]::new('Consolas')
            $cmdTxt.FontSize = 12.5
            $cmdTxt.FontWeight = 'Bold'
            $cmdTxt.Foreground = $txtPri
            $cmdTxt.FlowDirection = 'LeftToRight'
            $cmdTxt.TextWrapping = 'Wrap'
            $cmdTxt.Margin = [System.Windows.Thickness]::new(0, 6, 0, 3)

            $descTxt = [System.Windows.Controls.TextBlock]::new()
            $descTxt.Text = $item.Description
            $descTxt.FontSize = 11.5
            $descTxt.Foreground = $txtMut
            $descTxt.TextWrapping = 'Wrap'

            # Cool per-command icon (matched on what the command does), shown in a
            # gradient tile beside the card and inline right next to the command text.
            $cmdIcon = Get-TechFlexCommandIcon -Command ([string]$item.Command) -Category ([string]$item.Category) -Type ([string]$item.Type) -Description ([string]$item.Description)
            $cmdRow = [System.Windows.Controls.StackPanel]::new()
            $cmdRow.Orientation = 'Horizontal'
            $cmdRow.FlowDirection = 'LeftToRight'
            $cmdRow.Margin = [System.Windows.Thickness]::new(0, 6, 0, 3)
            $cmdIco = [System.Windows.Controls.TextBlock]::new()
            $cmdIco.Text = $cmdIcon.Icon
            $cmdIco.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe UI Emoji')
            $cmdIco.FontSize = 15
            $cmdIco.VerticalAlignment = 'Center'
            $cmdIco.Margin = [System.Windows.Thickness]::new(0, 0, 7, 0)
            $cmdTxt.Margin = [System.Windows.Thickness]::new(0, 0, 0, 0)
            $cmdTxt.VerticalAlignment = 'Center'
            $cmdRow.Children.Add($cmdIco) | Out-Null
            $cmdRow.Children.Add($cmdTxt) | Out-Null
            $stack.Children.Add($topGrid) | Out-Null
            $stack.Children.Add($cmdRow) | Out-Null
            $stack.Children.Add($descTxt) | Out-Null
            $tileCol = [System.Windows.Media.Color]$([System.Windows.Media.ColorConverter]::ConvertFromString($cmdIcon.Color))
            $tile = [System.Windows.Controls.Border]::new()
            $tile.Width = 42; $tile.Height = 42; $tile.CornerRadius = [System.Windows.CornerRadius]::new(12)
            $tile.VerticalAlignment = 'Top'; $tile.Margin = [System.Windows.Thickness]::new(0, 2, 12, 0)
            $grad = [System.Windows.Media.LinearGradientBrush]::new()
            $grad.StartPoint = [System.Windows.Point]::new(0, 0); $grad.EndPoint = [System.Windows.Point]::new(1, 1)
            $grad.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(88, $tileCol.R, $tileCol.G, $tileCol.B), 0))
            $grad.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(28, $tileCol.R, $tileCol.G, $tileCol.B), 1))
            $tile.Background = $grad
            $tile.BorderBrush = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromArgb(130, $tileCol.R, $tileCol.G, $tileCol.B))
            $tile.BorderThickness = [System.Windows.Thickness]::new(1)
            $tg = [System.Windows.Controls.TextBlock]::new(); $tg.Text = $cmdIcon.Icon
            $tg.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe UI Emoji'); $tg.FontSize = 21
            $tg.HorizontalAlignment = 'Center'; $tg.VerticalAlignment = 'Center'
            $tile.Child = $tg
            $row = [System.Windows.Controls.DockPanel]::new()
            [System.Windows.Controls.DockPanel]::SetDock($tile, 'Left')
            $row.Children.Add($tile) | Out-Null
            $row.Children.Add($stack) | Out-Null
            $card.Child = $row
            $controls.PanelCmdCards.Children.Add($card) | Out-Null
        }
        if ($cmdHidden -gt 0) {
            $more = [System.Windows.Controls.TextBlock]::new()
            $more.Text = if ($state.Lang -eq 'he') { "ועוד $cmdHidden פקודות. חפשו או בחרו קטגוריה כדי לראות אותן." } else { "$cmdHidden more commands. Search or pick a category to see them." }
            $more.FontSize = 13
            $more.FontWeight = 'SemiBold'
            $more.Foreground = $txtMut
            $more.Margin = [System.Windows.Thickness]::new(4, 8, 4, 16)
            $more.Width = 850
            $more.TextWrapping = 'Wrap'
            $controls.PanelCmdCards.Children.Add($more) | Out-Null
        }
    }

    $showCommandOutputWindow = {
        param([string]$ShellType, [string]$CommandText)
        $isLight = [bool]$state.ThemeIsLight
        $wBg = $state.Palette.BgPrimary
        $wSurf = $state.Palette.BgSurface
        $wTxt = $state.Palette.TextPrimary
        $wBrd = $state.Palette.BorderBrushSubtle
        $badgeBg = if ($isLight) { if ($ShellType -eq 'PowerShell') { '#E0F2FE' } else { '#FEF3C7' } } elseif ($ShellType -eq 'PowerShell') { '#0C4A6E' } else { '#451A03' }
        $badgeFg = if ($isLight) { if ($ShellType -eq 'PowerShell') { '#0369A1' } else { '#92400E' } } elseif ($ShellType -eq 'PowerShell') { '#38BDF8' } else { '#FBBF24' }
        $wConsole = $state.Palette.BgConsoleInner
        $popStatusFg = if ($isLight) { '#0369A1' } else { '#38BDF8' }
        $escCmd = [System.Security.SecurityElement]::Escape($CommandText)

        $popXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="TechFlex Output - [$ShellType] $escCmd" Height="640" Width="960"
        WindowStartupLocation="CenterOwner" Background="$wBg" Foreground="$wTxt">
    <Grid Margin="14">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
        </Grid.RowDefinitions>
        <Border Grid.Row="0" Background="$wSurf" BorderBrush="$wBrd" BorderThickness="1" CornerRadius="8" Padding="12,10" Margin="0,0,0,10">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Grid.Column="0" Background="$badgeBg" CornerRadius="5" Padding="8,3" Margin="0,0,10,0" VerticalAlignment="Center">
                    <TextBlock Text="$ShellType" FontWeight="Bold" FontSize="11.5" Foreground="$badgeFg"/>
                </Border>
                <TextBlock Grid.Column="1" Text="$escCmd" FontFamily="Consolas" FontSize="13.5" FontWeight="Bold" Foreground="$wTxt" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                <TextBlock x:Name="PopStatus" Grid.Column="2" Text="Running..." FontSize="12" Foreground="$popStatusFg" FontWeight="SemiBold" VerticalAlignment="Center" Margin="10,0,0,0"/>
            </Grid>
        </Border>
        <Grid Grid.Row="1" Margin="0,0,0,8">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="260"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock Grid.Column="0" Text="Filter:" VerticalAlignment="Center" Margin="0,0,8,0" Foreground="$wTxt"/>
            <TextBox x:Name="PopFilter" Grid.Column="1" Height="28" Background="$wSurf" Foreground="$wTxt" BorderBrush="$wBrd" BorderThickness="1" Padding="6,4" VerticalContentAlignment="Center"/>
            <Button x:Name="PopCopy" Grid.Column="3" Content="Copy Output" Padding="12,5" Margin="0,0,6,0" Background="$wSurf" Foreground="$wTxt" BorderBrush="$wBrd" BorderThickness="1"/>
            <Button x:Name="PopSave" Grid.Column="4" Content="Save .TXT" Padding="12,5" Margin="0,0,6,0" Background="#0284C7" Foreground="#FFFFFF" BorderThickness="0"/>
            <Button x:Name="PopClose" Grid.Column="5" Content="Close" Padding="12,5" Background="$wSurf" Foreground="$wTxt" BorderBrush="$wBrd" BorderThickness="1"/>
        </Grid>
        <TextBox x:Name="PopOut" Grid.Row="2" IsReadOnly="True" AcceptsReturn="True" TextWrapping="NoWrap"
                 VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
                 FontFamily="Consolas" FontSize="12.5" Background="$wConsole" Foreground="$wTxt"
                 BorderBrush="$wBrd" BorderThickness="1" Padding="10"/>
    </Grid>
</Window>
"@
        $popWin = [Windows.Markup.XamlReader]::Load(([System.Xml.XmlNodeReader]::new(([xml]$popXaml))))
        $popWin.Owner = $window
        $pStatus = $popWin.FindName('PopStatus')
        $pFilter = $popWin.FindName('PopFilter')
        $pOut = $popWin.FindName('PopOut')
        $pCopy = $popWin.FindName('PopCopy')
        $pSave = $popWin.FindName('PopSave')
        $pClose = $popWin.FindName('PopClose')

        $popLines = [System.Collections.Generic.List[string]]::new()
        $renderPop = {
            $q = if ($pFilter.Text) { $pFilter.Text.Trim().ToLowerInvariant() } else { '' }
            if ($q) {
                $pOut.Text = ($popLines | Where-Object { $_.ToLowerInvariant().Contains($q) }) -join "`r`n"
            } else {
                $pOut.Text = $popLines -join "`r`n"
            }
            $pOut.ScrollToEnd()
        }
        $pFilter.Add_TextChanged($renderPop)
        $pCopy.Add_Click({ & $setClipboardSafe $pOut.Text | Out-Null })
        $pSave.Add_Click({
            $sd = [System.Windows.Forms.SaveFileDialog]::new()
            try {
                $sd.Filter = 'Text Files (*.txt)|*.txt'
                $sd.FileName = "TechFlex-Command-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt"
                if ($sd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                    [System.IO.File]::WriteAllText($sd.FileName, $pOut.Text, [System.Text.UTF8Encoding]::new($true))
                }
            } finally { $sd.Dispose() }
        })
        $pClose.Add_Click({ $popWin.Close() })

        $popWin.Show()

        if (-not $script:CmdPopPool) {
            $iss = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
            $script:CmdPopPool = [runspacefactory]::CreateRunspacePool(1, 4, $iss, $Host)
            $script:CmdPopPool.ApartmentState = 'MTA'
            $script:CmdPopPool.Open()
        }

        $ps = [powershell]::Create()
        $ps.RunspacePool = $script:CmdPopPool
        # The background runspace only queues text lines. A timer on this window's own thread
        # moves them to the screen (WPF controls must not be touched from another thread).
        $popQueue = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
        $popState = [hashtable]::Synchronized(@{ Done = $false })
        [void]$ps.AddScript({
            param($Queue, $State, $CmdText, $ShellTyp)
            try {
                if ($ShellTyp -eq 'CMD') {
                    $psi = [System.Diagnostics.ProcessStartInfo]::new('cmd.exe', "/c $CmdText")
                    $psi.RedirectStandardOutput = $true
                    $psi.RedirectStandardError = $true
                    $psi.UseShellExecute = $false
                    $psi.CreateNoWindow = $true
                    $proc = [System.Diagnostics.Process]::Start($psi)
                    $errTask = $proc.StandardError.ReadToEndAsync()
                    while (-not $proc.StandardOutput.EndOfStream) {
                        $ln = ($proc.StandardOutput.ReadLine() -replace "`0", '').TrimEnd()
                        if ($ln) { $Queue.Enqueue($ln) }
                    }
                    $err = $errTask.GetAwaiter().GetResult()
                    $proc.WaitForExit()
                    foreach ($eLn in ($err -split "`r?`n")) {
                        $t = $eLn.TrimEnd()
                        if ($t) { $Queue.Enqueue("[WARN] $t") }
                    }
                    $State.ExitCode = $proc.ExitCode
                }
                else {
                    $sb = [scriptblock]::Create($CmdText)
                    # One Out-String for the whole stream: Format-Table/List output breaks when formatted object by object.
                    & $sb 2>&1 | ForEach-Object {
                        if ($_ -is [System.Management.Automation.ErrorRecord]) { $Queue.Enqueue("[ERR] $($_.Exception.Message)") } else { $_ }
                    } | Out-String -Stream -Width 250 | ForEach-Object {
                        $t = "$_".TrimEnd()
                        if ($t) { $Queue.Enqueue($t) }
                    }
                }
            }
            catch { $Queue.Enqueue("[ERR] $($_.Exception.Message)") }
            finally { $State.Done = $true }
        }).AddArgument($popQueue).AddArgument($popState).AddArgument($CommandText).AddArgument($ShellType)

        $popTimer = [System.Windows.Threading.DispatcherTimer]::new()
        $popTimer.Interval = [TimeSpan]::FromMilliseconds(80)
        $popTimer.Add_Tick({
            $new = [System.Collections.Generic.List[string]]::new()
            $line = $null
            while ($new.Count -lt 2000 -and $popQueue.TryDequeue([ref]$line)) { $new.Add($line) }
            if ($new.Count -gt 0) {
                $popLines.AddRange($new)
                $q = if ($pFilter.Text) { $pFilter.Text.Trim().ToLowerInvariant() } else { '' }
                $show = if ($q) { @($new | Where-Object { $_.ToLowerInvariant().Contains($q) }) } else { $new }
                if ($show.Count -gt 0) { $pOut.AppendText(($show -join "`r`n") + "`r`n"); $pOut.ScrollToEnd() }
            }
            elseif ($popState.Done) {
                $popTimer.Stop()
                $pStatus.Text = 'Completed'
                $pStatus.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if ($state.ThemeIsLight) { '#15803D' } else { '#4ADE80' }))
            }
        }.GetNewClosure())
        $popTimer.Start()

        $ar = $ps.BeginInvoke()
        $popWin.Add_Closed({
            try { $popTimer.Stop() } catch { }
            try { if (-not $popState.Done) { $ps.Stop() } } catch { }
            try { $ps.Dispose() } catch { }
        }.GetNewClosure())
        & $writeLog "[$ShellType] Opened output window for: $CommandText" 'INFO'
    }

    $controls.TxtCmdSearch.Add_TextChanged($refreshCmdGrid)
    $controls.BtnCmdRunCustomPs.Add_Click({
        $txt = $controls.TxtCmdCustom.Text.Trim()
        if (-not $txt) { return }
        & $showCommandOutputWindow -ShellType 'PowerShell' -CommandText $txt
    })
    $controls.BtnCmdRunCustomCmd.Add_Click({
        $txt = $controls.TxtCmdCustom.Text.Trim()
        if (-not $txt) { return }
        & $showCommandOutputWindow -ShellType 'CMD' -CommandText $txt
    })

    $controls.NavBtnBackup.Add_Click({ & $setNavHighlight 7; & $refreshBackupKpis })
    $controls.NavBtnCmdHub.Add_Click({ & $setNavHighlight 8; & $refreshCmdGrid })
    $controls.NavBtnOffline.Add_Click({ & $setNavHighlight 9; & $refreshOfflineRepo })
    $controls.BtnOfflineGoWinstall.Add_Click({ & $setNavHighlight 2; & $setAppsTab })
    $controls.BtnOfflineGoOffice.Add_Click({ & $setNavHighlight 3; & $refreshOfficeBanner; & $updateOfficePreview })
    $controls.NavBtnSysTools.Add_Click({ & $setNavHighlight 10; & $refreshWuStatus })
    $controls.NavBtnDisks.Add_Click({ & $setNavHighlight 16; if (-not $state.DisksLoaded) { $state.DisksLoaded = $true; & $diskView.Refresh } })

    $showVendorSoftwarePicker = {
        param($Profile, [bool]$OnlyIfHasUninstalled = $false)
        if (-not $Profile) { $Profile = Get-MotherboardAndSystemProfile }
        $s = $state.Strings
        $he = ($state.Lang -eq 'he')
        $allCatalog = @(Get-AllVendorSoftwareCatalog -OemVendor $Profile.OemVendor -CpuVendor $Profile.CpuVendor -GpuDisplay $Profile.GpuDisplay -NetDisplay $Profile.NetDisplay -DiskDisplay $Profile.DiskDisplay -BoardProduct $Profile.BoardProduct -IsLaptop ([bool]$Profile.IsLaptop))
        if ($OnlyIfHasUninstalled) {
            $uninstalledRec = @($allCatalog | Where-Object { $_.Recommended -and -not $_.Installed })
            if ($uninstalledRec.Count -eq 0) { return }
        }

        $pal = $state.Palette
        $pickXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$($s.DrvVendorPickerTitle)"
        Width="700" Height="560" MinWidth="560" MinHeight="420"
        WindowStartupLocation="CenterOwner"
        Background="$($pal.BgPrimary)" Foreground="$($pal.TextPrimary)"
        FlowDirection="$(if ($he) { 'RightToLeft' } else { 'LeftToRight' })"
        FontFamily="Segoe UI Variable Text, Segoe UI">
    <Grid Margin="18">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <StackPanel Grid.Row="0" Margin="0,0,0,12">
            <TextBlock x:Name="TxtTitle" Text="" FontSize="19" FontWeight="SemiBold"/>
            <TextBlock x:Name="TxtSub" Text="" FontSize="12.5" Foreground="$($pal.TextMuted)" TextWrapping="Wrap" Margin="0,4,0,0"/>
        </StackPanel>
        <Border Grid.Row="1" Background="$($pal.BgInput)" BorderBrush="$($pal.BorderBrushSubtle)" BorderThickness="1" CornerRadius="10" Padding="8">
            <ScrollViewer VerticalScrollBarVisibility="Auto">
                <StackPanel x:Name="PanelItems"/>
            </ScrollViewer>
        </Border>
        <Grid Grid.Row="2" Margin="0,12,0,0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <WrapPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                <CheckBox x:Name="ChkShowAll" Content="" IsChecked="False" Foreground="$($pal.TextPrimary)" FontSize="12" Margin="0,0,14,0" VerticalAlignment="Center"/>
                <Button x:Name="BtnSelAll" Content="" Padding="10,5" Margin="0,0,6,0" Background="$($pal.BgSurface)" Foreground="$($pal.TextPrimary)" BorderBrush="$($pal.BorderStrong)" Cursor="Hand"/>
                <Button x:Name="BtnClear" Content="" Padding="10,5" Background="$($pal.BgSurface)" Foreground="$($pal.TextPrimary)" BorderBrush="$($pal.BorderStrong)" Cursor="Hand"/>
            </WrapPanel>
            <StackPanel Grid.Column="1" Orientation="Horizontal">
                <Button x:Name="BtnInstallSel" Content="" Padding="14,7" Margin="0,0,8,0" FontWeight="SemiBold" Background="$($pal.AccentStrong)" Foreground="#FFFFFF" BorderThickness="0" Cursor="Hand"/>
                <Button x:Name="BtnInstallAll" Content="" Padding="14,7" Margin="0,0,8,0" FontWeight="SemiBold" Background="#059669" Foreground="#FFFFFF" BorderThickness="0" Cursor="Hand"/>
                <Button x:Name="BtnClose" Content="" Padding="12,7" IsCancel="True" Background="$($pal.BgSurface)" Foreground="$($pal.TextPrimary)" BorderBrush="$($pal.BorderStrong)" Cursor="Hand"/>
            </StackPanel>
        </Grid>
    </Grid>
</Window>
"@
        $dlg = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new([xml]$pickXaml))
        $dlg.Owner = $window
        $txtTitle = $dlg.FindName('TxtTitle'); $txtSub = $dlg.FindName('TxtSub')
        $panelItems = $dlg.FindName('PanelItems'); $chkShowAll = $dlg.FindName('ChkShowAll')
        $btnSelAll = $dlg.FindName('BtnSelAll'); $btnClear = $dlg.FindName('BtnClear')
        $btnInstallSel = $dlg.FindName('BtnInstallSel'); $btnInstallAll = $dlg.FindName('BtnInstallAll'); $btnClose = $dlg.FindName('BtnClose')

        $txtTitle.Text = $s.DrvVendorPickerTitle
        $txtSub.Text = ($s.DrvVendorPickerSub -f "$($Profile.BoardDisplay) · $($Profile.CpuVendor)")
        $chkShowAll.Content = $s.DrvVendorShowAll
        $btnSelAll.Content = $s.DrvVendorSelectAll
        $btnClear.Content = $s.DrvVendorClearAll
        $btnInstallSel.Content = $s.DrvVendorInstallSel
        $btnInstallAll.Content = $s.DrvVendorInstallAll
        $btnClose.Content = $s.DrvVendorClose

        $bc = [System.Windows.Media.BrushConverter]::new()
        $rowChecks = [System.Collections.Generic.List[object]]::new()
        $buildRows = {
            $panelItems.Children.Clear()
            $rowChecks.Clear()
            $showAll = ($chkShowAll.IsChecked -eq $true)
            $items = if ($showAll) { @($allCatalog) } else { @($allCatalog | Where-Object { $_.Recommended }) }
            if ($items.Count -eq 0) {
                $empty = [System.Windows.Controls.TextBlock]::new()
                $empty.Text = $s.DrvVendorNoneMatched
                $empty.TextWrapping = 'Wrap'
                $empty.Foreground = $bc.ConvertFromString($pal.TextMuted)
                $empty.Margin = [System.Windows.Thickness]::new(10)
                $panelItems.Children.Add($empty) | Out-Null
                return
            }
            foreach ($item in $items) {
                $card = [System.Windows.Controls.Border]::new()
                $card.Background = $bc.ConvertFromString($pal.BgSurface)
                $card.BorderBrush = $bc.ConvertFromString($pal.BorderBrushSubtle)
                $card.BorderThickness = [System.Windows.Thickness]::new(1)
                $card.CornerRadius = [System.Windows.CornerRadius]::new(8)
                $card.Padding = [System.Windows.Thickness]::new(10, 8, 10, 8)
                $card.Margin = [System.Windows.Thickness]::new(2, 3, 2, 3)

                $row = [System.Windows.Controls.Grid]::new()
                foreach ($w in @('Auto', 'Auto', '*', 'Auto')) {
                    $cd = [System.Windows.Controls.ColumnDefinition]::new()
                    $cd.Width = if ($w -eq '*') { [System.Windows.GridLength]::new(1, 'Star') } else { [System.Windows.GridLength]::Auto }
                    $row.ColumnDefinitions.Add($cd)
                }

                $cb = [System.Windows.Controls.CheckBox]::new()
                $cb.IsChecked = ($item.Recommended -and -not $item.Installed)
                $cb.Tag = $item
                $cb.VerticalAlignment = 'Center'
                $cb.Margin = [System.Windows.Thickness]::new(2, 0, 10, 0)
                [System.Windows.Controls.Grid]::SetColumn($cb, 0)
                $row.Children.Add($cb) | Out-Null
                $rowChecks.Add($cb)

                # Official icon tile with vendor-letter fallback
                $icoHost = [System.Windows.Controls.Grid]::new()
                $icoHost.Width = 36; $icoHost.Height = 36
                $icoHost.Margin = [System.Windows.Thickness]::new(0, 0, 10, 0)
                $icoHost.VerticalAlignment = 'Center'
                $letterBd = [System.Windows.Controls.Border]::new()
                $letterBd.Background = $bc.ConvertFromString($pal.AccentSoft)
                $letterBd.CornerRadius = [System.Windows.CornerRadius]::new(8)
                $letterTxt = [System.Windows.Controls.TextBlock]::new()
                $letterTxt.Text = $item.Vendor.Substring(0, 1).ToUpperInvariant()
                $letterTxt.FontWeight = 'Bold'; $letterTxt.FontSize = 15
                $letterTxt.Foreground = $bc.ConvertFromString($pal.AccentBrush)
                $letterTxt.HorizontalAlignment = 'Center'; $letterTxt.VerticalAlignment = 'Center'
                $letterBd.Child = $letterTxt
                $icoHost.Children.Add($letterBd) | Out-Null

                if ($item.IconUrl) {
                    try {
                        $imgBg = [System.Windows.Controls.Border]::new()
                        $imgBg.Background = [System.Windows.Media.Brushes]::White
                        $imgBg.CornerRadius = [System.Windows.CornerRadius]::new(8)
                        $imgBg.Padding = [System.Windows.Thickness]::new(3)
                        $imgBg.Visibility = 'Collapsed'
                        $img = [System.Windows.Controls.Image]::new()
                        $img.Width = 30; $img.Height = 30
                        [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($img, [System.Windows.Media.BitmapScalingMode]::HighQuality)
                        $bi = [System.Windows.Media.Imaging.BitmapImage]::new()
                        $bi.BeginInit()
                        $bi.UriSource = [uri]$item.IconUrl
                        $bi.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                        $bi.EndInit()
                        $img.Source = $bi
                        $imgBg.Child = $img
                        if ($bi.IsDownloading) {
                            $bi.Add_DownloadCompleted({ $imgBg.Visibility = 'Visible' }.GetNewClosure())
                        } else {
                            $imgBg.Visibility = 'Visible'
                        }
                        $icoHost.Children.Add($imgBg) | Out-Null
                    }
                    catch { }
                }
                [System.Windows.Controls.Grid]::SetColumn($icoHost, 1)
                $row.Children.Add($icoHost) | Out-Null

                $info = [System.Windows.Controls.StackPanel]::new()
                $info.VerticalAlignment = 'Center'
                $topLine = [System.Windows.Controls.StackPanel]::new()
                $topLine.Orientation = 'Horizontal'
                $nm = [System.Windows.Controls.TextBlock]::new()
                $nm.Text = $item.Name; $nm.FontWeight = 'SemiBold'; $nm.FontSize = 13.5
                $nm.Foreground = $bc.ConvertFromString($pal.TextPrimary)
                $topLine.Children.Add($nm) | Out-Null
                $vTag = [System.Windows.Controls.Border]::new()
                $vTag.Background = $bc.ConvertFromString($pal.PillBg)
                $vTag.CornerRadius = [System.Windows.CornerRadius]::new(5)
                $vTag.Padding = [System.Windows.Thickness]::new(6, 1, 6, 1)
                $vTag.Margin = [System.Windows.Thickness]::new(8, 0, 0, 0)
                $vTxt = [System.Windows.Controls.TextBlock]::new()
                $vTxt.Text = $item.Vendor; $vTxt.FontSize = 10.5; $vTxt.Foreground = $bc.ConvertFromString($pal.TextMuted)
                $vTag.Child = $vTxt
                $topLine.Children.Add($vTag) | Out-Null
                $info.Children.Add($topLine) | Out-Null

                $desc = [System.Windows.Controls.TextBlock]::new()
                $desc.Text = if ($he -and $item.ReasonHe) { $item.ReasonHe } else { $item.Reason }
                $desc.FontSize = 11.5; $desc.TextWrapping = 'Wrap'
                $desc.Foreground = $bc.ConvertFromString($pal.TextMuted)
                $desc.Margin = [System.Windows.Thickness]::new(0, 2, 0, 0)
                $info.Children.Add($desc) | Out-Null
                [System.Windows.Controls.Grid]::SetColumn($info, 2)
                $row.Children.Add($info) | Out-Null

                $badge = [System.Windows.Controls.Border]::new()
                $badge.CornerRadius = [System.Windows.CornerRadius]::new(6)
                $badge.Padding = [System.Windows.Thickness]::new(8, 3, 8, 3)
                $badge.VerticalAlignment = 'Center'
                $badge.Margin = [System.Windows.Thickness]::new(8, 0, 0, 0)
                $bTxt = [System.Windows.Controls.TextBlock]::new()
                $bTxt.FontSize = 11; $bTxt.FontWeight = 'SemiBold'
                if ($item.Installed) {
                    $badge.Background = $bc.ConvertFromString($pal.AlertOkBg)
                    $bTxt.Foreground = $bc.ConvertFromString($pal.AlertOkFg)
                    $bTxt.Text = $s.DrvVendorInstalled
                } elseif ($item.Method -eq 'web') {
                    $badge.Background = $bc.ConvertFromString($pal.AlertWarnBg)
                    $bTxt.Foreground = $bc.ConvertFromString($pal.AlertWarnFg)
                    $bTxt.Text = $s.DrvVendorWeb
                } else {
                    $badge.Background = $bc.ConvertFromString($pal.AccentSoft)
                    $bTxt.Foreground = $bc.ConvertFromString($pal.AccentBrush)
                    $bTxt.Text = $s.DrvVendorAvailable
                }
                $badge.Child = $bTxt
                [System.Windows.Controls.Grid]::SetColumn($badge, 3)
                $row.Children.Add($badge) | Out-Null

                $card.Child = $row
                $panelItems.Children.Add($card) | Out-Null
            }
        }

        & $buildRows
        $chkShowAll.Add_Checked($buildRows)
        $chkShowAll.Add_Unchecked($buildRows)
        $btnSelAll.Add_Click({ foreach ($c in $rowChecks) { $c.IsChecked = $true } })
        $btnClear.Add_Click({ foreach ($c in $rowChecks) { $c.IsChecked = $false } })

        $runVendorSelection = {
            param([bool]$AllShown)
            $picked = if ($AllShown) {
                @($rowChecks | ForEach-Object { $_.Tag } | Where-Object { -not $_.Installed })
            } else {
                @($rowChecks | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
            }
            if ($picked.Count -eq 0) {
                if ($AllShown) { $picked = @($rowChecks | ForEach-Object { $_.Tag }) }
                if ($picked.Count -eq 0) {
                    [System.Windows.MessageBox]::Show($s.DrvVendorNoneSel, $s.DrvVendorPickerTitle, 'OK', 'Information') | Out-Null
                    return
                }
            }
            $dlg.Close()
            & $startAsyncTask {
                Install-RecommendedVendorSoftware -VendorSoftware $TaskParams.Apps -OpenWebInstallers:$true -ForceOffline:$SyncState.ForceOffline -LogCallback $logCb | Out-Null
            } @{ Apps = $picked }
        }

        $btnInstallSel.Add_Click({ & $runVendorSelection $false }.GetNewClosure())
        $btnInstallAll.Add_Click({ & $runVendorSelection $true }.GetNewClosure())
        $dlg.ShowDialog() | Out-Null
    }

    # Drivers & Hardware Events
    $controls.BtnDrvScan.Add_Click({
        $state.OpenVendorPickerAfterScan = ($controls.ChkDrvOpenVendorPicker.IsChecked -eq $true)
        & $startAsyncTask {
            $scan = Invoke-DriverHardwareScan -ForceOffline:$SyncState.ForceOffline -AppRoot $AppRoot -LogCallback $logCb
            $SyncState.LastDriverScan = $scan
            $SyncState.LastBoardProfile = $scan.Profile
            $SyncState.DriverScanReady = $true
        }
    })
    $controls.BtnDrvVendorPicker.Add_Click({
        $prof = if ($state.LastDriverScan -and $state.LastDriverScan.Profile) { $state.LastDriverScan.Profile } elseif ($state.LastBoardProfile) { $state.LastBoardProfile } else { Get-MotherboardAndSystemProfile }
        & $showVendorSoftwarePicker $prof $false
    })
    $controls.BtnDrvAutoInstall.Add_Click({
        $s = $state.Strings
        if ([System.Windows.MessageBox]::Show($s.DrvAutoConfirm, $s.DrvHeader, 'YesNo', 'Question') -ne 'Yes') { return }
        $opts = @{
            CreateRestorePoint    = ($controls.ChkDrvRestorePt.IsChecked -eq $true)
            BackupDriversFirst    = (-not $controls.ChkDrvBackupFirst -or $controls.ChkDrvBackupFirst.IsChecked -eq $true)
            UseOemTool            = ($controls.ChkDrvOemAuto.IsChecked -eq $true)
            IncludeBiosUpdates    = ($controls.ChkDrvBiosUpdate.IsChecked -eq $true)
            InstallVendorSoftware = ($controls.ChkDrvVendorApps.IsChecked -eq $true)
            UseSdioFallback       = ($controls.ChkDrvSdioFallback.IsChecked -eq $true)
            ExistingScan          = $state.LastDriverScan
        }
        & $startAsyncTask {
            $res = Invoke-AutoInstallDrivers -ScanReport $TaskParams.ExistingScan `
                -CreateRestorePoint:$TaskParams.CreateRestorePoint `
                -BackupDriversFirst:$TaskParams.BackupDriversFirst `
                -UseWindowsUpdate:$true `
                -UseOemTool:$TaskParams.UseOemTool `
                -InstallOemToolIfMissing:$TaskParams.UseOemTool `
                -IncludeBiosUpdates:$TaskParams.IncludeBiosUpdates `
                -InstallVendorSoftware:$TaskParams.InstallVendorSoftware `
                -OpenVendorPages:$TaskParams.InstallVendorSoftware `
                -UseSdioFallback:$TaskParams.UseSdioFallback `
                -ForceOffline:$SyncState.ForceOffline `
                -AppRoot $AppRoot -OfflineAppsDir $OfflineAppsDir -LogCallback $logCb
            $SyncState.DriverAutoResult = $res
            if ($res -and $res.PostScan) {
                $SyncState.LastDriverScan = $res.PostScan
                $SyncState.LastBoardProfile = $res.PostScan.Profile
            }
            $SyncState.DriverScanReady = $true
        } $opts
    })
    $controls.BtnDrvSupportPage.Add_Click({
        $prof = if ($state.LastDriverScan -and $state.LastDriverScan.Profile) { $state.LastDriverScan.Profile } elseif ($state.LastBoardProfile) { $state.LastBoardProfile } else { Get-MotherboardAndSystemProfile }
        if ($prof -and $prof.SupportUrl) {
            & $writeLog "Opening motherboard support page in built-in browser: $($prof.SupportUrl)" 'INFO'
            & $openUrlInApp $prof.SupportUrl -NewTab
        }
    })
    $controls.BtnDrvRefresh.Add_Click({ & $refreshDriversHw })
    $controls.BtnDrvRstrui.Add_Click({
        $pal = (Get-TfxThemes)[$state.Theme].Colors
        Show-TechFlexRestoreManagerDialog -Hebrew:($state.Lang -eq 'he') -OwnerWindow $window -Palette $pal -LogCallback $writeLog
    })
    $controls.BtnDrvDevMgr.Add_Click({ Start-Process 'devmgmt.msc' })
    $controls.BtnDrvBackup.Add_Click({
        $fbd = [System.Windows.Forms.FolderBrowserDialog]::new()
        if ($fbd.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
        $dest = Join-Path $fbd.SelectedPath ("Drivers-$($env:COMPUTERNAME)-$(Get-Date -Format 'yyyyMMdd')")
        & $startAsyncTask { Invoke-BackupAllDrivers -DestinationDir $TaskParams.Dest -LogCallback $logCb } @{ Dest = $dest }
    })
    $controls.BtnDrvRestore.Add_Click({
        $fbd = [System.Windows.Forms.FolderBrowserDialog]::new()
        if ($fbd.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
        $src = $fbd.SelectedPath
        & $startAsyncTask { Invoke-RestoreDriversFromFolder -SourceDir $TaskParams.Src -LogCallback $logCb } @{ Src = $src }
    })

    # Security, Startup & Users Events
    $controls.BtnSecRefresh.Add_Click({ & $refreshSecurityTab; & $writeLog 'Security & Startup overview refreshed.' 'OK' })
    $controls.BtnSecScan.Add_Click({ & $startAsyncTask { Invoke-DefenderQuickScan -LogCallback $logCb } })
    $controls.BtnSecFirewall.Add_Click({ & $startAsyncTask { Enable-AllFirewallProfiles -LogCallback $logCb }; & $refreshSecurityTab })
    $controls.BtnSecDisableStartup.Add_Click({
        $sel = $controls.GridSecStartup.SelectedItem
        if (-not $sel) { return }
        Remove-StartupEntry -Entry $sel -LogCallback $writeLog | Out-Null
        & $refreshSecurityTab
    })
    $controls.BtnSecCreateAdmin.Add_Click({
        Add-Type -AssemblyName Microsoft.VisualBasic
        $u = [Microsoft.VisualBasic.Interaction]::InputBox('Enter new local Admin username:', $state.Strings.AppTitle, 'TechAdmin')
        if ([string]::IsNullOrWhiteSpace($u)) { return }
        $p = [Microsoft.VisualBasic.Interaction]::InputBox('Enter password (leave blank for none):', $state.Strings.AppTitle, '')
        New-TechFlexLocalAdmin -Username $u.Trim() -Password $p -LogCallback $writeLog | Out-Null
        & $refreshSecurityTab
    })

    # Backup & Migration Events
    $controls.BtnBkpProfile.Add_Click({
        $fbd = [System.Windows.Forms.FolderBrowserDialog]::new()
        if ($fbd.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
        $dest = $fbd.SelectedPath
        & $startAsyncTask { Invoke-UserProfileBackup -TargetRoot $TaskParams.Dest -LogCallback $logCb | Out-Null } @{ Dest = $dest }
    })
    $controls.BtnBkpRestorePt.Add_Click({
        & $startAsyncTask { Invoke-CreateRestorePoint -Description ("TechFlex Manual Restore $(Get-Date -Format 'HH:mm')") -LogCallback $logCb | Out-Null }
        $refreshBackupKpis.Invoke()
    })
    $controls.BtnBkpManageRestore.Add_Click({
        $pal = (Get-TfxThemes)[$state.Theme].Colors
        Show-TechFlexRestoreManagerDialog -Hebrew:($state.Lang -eq 'he') -OwnerWindow $window -Palette $pal -LogCallback $writeLog
        & $refreshBackupKpis
    })
    $controls.BtnBkpOpenRstrui.Add_Click({ Open-TechFlexSystemRestore -Mode 'Wizard' -LogCallback $writeLog | Out-Null })
    $controls.BtnBkpAppsCsv.Add_Click({
        $outCsv = Join-Path $script:AppRoot ("InstalledApps-$($env:COMPUTERNAME)-$(Get-Date -Format 'yyyyMMdd-HHmm').csv")
        & $startAsyncTask { Export-InstalledAppsList -OutCsvPath $TaskParams.Out -LogCallback $logCb | Out-Null } @{ Out = $outCsv }
    })
    $controls.BtnBkpWifi.Add_Click({
        $outTxt = Join-Path $script:AppRoot ("WifiProfiles-$($env:COMPUTERNAME)-$(Get-Date -Format 'yyyyMMdd-HHmm').txt")
        & $startAsyncTask { Export-WifiProfilesBackup -OutTxtPath $TaskParams.Out -LogCallback $logCb | Out-Null } @{ Out = $outTxt }
    })
    $controls.BtnBkpSnapshotExport.Add_Click({
        $pal = (Get-TfxThemes)[$state.Theme].Colors
        Show-PcSnapshotExportDialog -Hebrew:($state.Lang -eq 'he') -OwnerWindow $window -Palette $pal -LogCallback $writeLog | Out-Null
    })
    $controls.BtnBkpSnapshotImport.Add_Click({
        $ofd = New-Object Microsoft.Win32.OpenFileDialog
        $ofd.Filter = 'TechFlex PC Snapshot XML (*.xml)|*.xml|All files (*.*)|*.*'
        $repDir = Join-Path $env:USERPROFILE 'Documents\TechFlex-Reports'
        if (Test-Path -LiteralPath $repDir) { $ofd.InitialDirectory = $repDir }
        if (-not $ofd.ShowDialog($window)) { return }
        $pal = (Get-TfxThemes)[$state.Theme].Colors
        $rev = Show-PcSnapshotImportDialog -XmlPath $ofd.FileName -Hebrew:($state.Lang -eq 'he') -OwnerWindow $window -Palette $pal
        if (-not $rev -or -not $rev.Confirmed) { return }
        $opts = $rev.Options
        & $startAsyncTask {
            $res = Invoke-PcSnapshotApply `
                -Snapshot $TaskParams.Snapshot `
                -Audit $TaskParams.Audit `
                -CreateRestorePoint $TaskParams.Opts.CreateRestorePoint `
                -ApplyRegistry $TaskParams.Opts.ApplyRegistry `
                -ApplyFeatures $TaskParams.Opts.ApplyFeatures `
                -ApplyPersonalization $TaskParams.Opts.ApplyPersonalization `
                -ApplyRegional $TaskParams.Opts.ApplyRegional `
                -InstallApps $TaskParams.Opts.InstallApps `
                -LogCallback $logCb
            & $logCb "Snapshot restore log: $($res.LogFilePath)" 'OK'
        } @{ Snapshot = $rev.Snapshot; Audit = $rev.Audit; Opts = $opts }
    })

    $getCustomIsoOptions = {
        $selectedIds = @($state.AppChecks | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag.WingetId })
        if ($controls.ChkIsoPostApps.IsChecked -eq $true -and $selectedIds.Count -eq 0) {
            $selectedIds = @(Get-TechFlexAppCatalog | Where-Object { $_.TechPack } | Select-Object -ExpandProperty WingetId)
        }
        elseif ($controls.ChkIsoPostApps.IsChecked -ne $true) {
            $selectedIds = @()
        }
        return @{
            BypassWin11      = ($controls.ChkIsoBypassWin11.IsChecked -eq $true)
            SkipOobe         = ($controls.ChkIsoSkipOobe.IsChecked -eq $true)
            DisableBitLocker = ($controls.ChkIsoDisableBitLocker -and $controls.ChkIsoDisableBitLocker.IsChecked -eq $true)
            AutoDebloat      = ($controls.ChkIsoAutoDebloat.IsChecked -eq $true)
            LocalUsername    = $controls.TxtIsoLocalUser.Text.Trim()
            LocalPassword    = $controls.TxtIsoLocalPass.Text
            ComputerName     = $controls.TxtIsoCompName.Text.Trim()
            AutoLogon        = ($controls.ChkIsoAutoLogon.IsChecked -eq $true)
            OfflineAppsDir   = $script:OfflineAppsDir
            WingetIds        = $selectedIds
        }
    }

    $getRufusBurnOptions = {
        $engIdx = if ($controls.CmbIsoEngine) { $controls.CmbIsoEngine.SelectedIndex } else { 0 }
        $partIdx = if ($controls.CmbIsoPartScheme) { $controls.CmbIsoPartScheme.SelectedIndex } else { 0 }
        $fsIdx = if ($controls.CmbIsoFileSys) { $controls.CmbIsoFileSys.SelectedIndex } else { 0 }
        $clIdx = if ($controls.CmbIsoCluster) { $controls.CmbIsoCluster.SelectedIndex } else { 0 }
        return @{
            EngineMode      = if ($engIdx -eq 1) { 'RufusGui' } else { 'NativeRufus' }
            PartitionScheme = if ($partIdx -eq 1) { 'MBR' } else { 'GPT' }
            FileSystem      = switch ($fsIdx) { 1 { 'NTFS' } 2 { 'FAT32' } 3 { 'exFAT' } default { 'Auto' } }
            ClusterSize     = switch ($clIdx) { 1 { 4096 } 2 { 8192 } 3 { 16384 } 4 { 32768 } default { 0 } }
            VolumeLabel     = if ($controls.TxtIsoVolLabel) { $controls.TxtIsoVolLabel.Text.Trim() } else { 'TECHFLEX_OS' }
            QuickFormat     = (-not $controls.ChkIsoQuickFormat -or $controls.ChkIsoQuickFormat.IsChecked -eq $true)
            HideUefiNtfs    = (-not $controls.ChkIsoHideUefiNtfs -or $controls.ChkIsoHideUefiNtfs.IsChecked -eq $true)
            IncludeFixedUsb = ($controls.ChkIsoListFixedUsb -and $controls.ChkIsoListFixedUsb.IsChecked -eq $true)
        }
    }

    $controls.BtnIsoPickApps.Add_Click({
        & $setNavHighlight 2
    })

    $controls.CmbIsoOs.Add_SelectionChanged({
        $idx = $controls.CmbIsoOs.SelectedIndex
        if ($idx -lt 0 -or $idx -ge $state.IsoCatalog.Count) { return }
        $os = $state.IsoCatalog[$idx]
        $controls.CmbIsoRelease.Items.Clear()
        foreach ($r in (Get-WindowsIsoReleases -OsId $os.Id)) { $controls.CmbIsoRelease.Items.Add($r) | Out-Null }
        if ($controls.CmbIsoRelease.Items.Count -gt 0) { $controls.CmbIsoRelease.SelectedIndex = 0 }

        $controls.CmbIsoEdition.Items.Clear()
        foreach ($ed in (Get-WindowsIsoEditions -OsId $os.Id)) { $controls.CmbIsoEdition.Items.Add($ed) | Out-Null }
        if ($controls.CmbIsoEdition.Items.Count -gt 0) { $controls.CmbIsoEdition.SelectedIndex = 0 }
    })

    # Windows ISO & USB Events
    $controls.BtnIsoFetchBuilds.Add_Click({
        if ($controls.CmbIsoOs.SelectedIndex -lt 0) { return }
        $os = $state.IsoCatalog[$controls.CmbIsoOs.SelectedIndex]
        if ($os.Engine -ne 'Fido') {
            & $writeLog "Live build lookup applies to Windows 8.1/10/11 only (Server uses Evaluation Center)." 'INFO'
            return
        }
        & $startAsyncTask {
            $rels = @(Get-FidoLiveReleases -FidoWin $TaskParams.FidoWin -WorkDir $OfflineIsoDir -LogCallback $logCb)
            $SyncState.IsoLiveRels = $rels
        } @{ FidoWin = $os.FidoWin }
    })
    $controls.BtnIsoRefreshUsb.Add_Click({ & $refreshUsbList -Announce })
    if ($controls.ChkIsoListFixedUsb) {
        $controls.ChkIsoListFixedUsb.Add_Checked({ & $refreshUsbList })
        $controls.ChkIsoListFixedUsb.Add_Unchecked({ & $refreshUsbList })
    }
    $controls.BtnIsoDownload.Add_Click({
        if ($controls.CmbIsoOs.SelectedIndex -lt 0) { return }
        $osItem = $state.IsoCatalog[$controls.CmbIsoOs.SelectedIndex]
        $relVal = "$($controls.CmbIsoRelease.SelectedItem)"
        $edVal = "$($controls.CmbIsoEdition.SelectedItem)"
        $langVal = "$($controls.CmbIsoLang.SelectedItem)"
        $archVal = "$($controls.CmbIsoArch.SelectedItem)"
        & $startAsyncTask {
            Invoke-DownloadWindowsIso -CatalogItem $TaskParams.Item -Release $TaskParams.Rel -Edition $TaskParams.Ed -Language $TaskParams.Lang -Architecture $TaskParams.Arch -OutDir $OfflineIsoDir -LogCallback $logCb | Out-Null
        } @{ Item = $osItem; Rel = $relVal; Ed = $edVal; Lang = $langVal; Arch = $archVal }
    })
    $controls.BtnIsoDownloadBurn.Add_Click({
        $rufusOpts = & $getRufusBurnOptions
        if ($rufusOpts.EngineMode -ne 'RufusGui') {
            if ($controls.CmbIsoUsb.SelectedIndex -lt 0 -or $state.UsbDrives.Count -eq 0) {
                [System.Windows.MessageBox]::Show($state.Strings.IsoNoUsbSelected, $state.Strings.AppTitle, 'OK', 'Warning') | Out-Null
                return
            }
            if ([System.Windows.MessageBox]::Show($state.Strings.IsoEraseConfirm, $state.Strings.ConfirmTitle, 'YesNo', 'Warning') -ne 'Yes') { return }
        }
        $osItem = $state.IsoCatalog[$controls.CmbIsoOs.SelectedIndex]
        $relVal = "$($controls.CmbIsoRelease.SelectedItem)"
        $edVal = "$($controls.CmbIsoEdition.SelectedItem)"
        $langVal = "$($controls.CmbIsoLang.SelectedItem)"
        $archVal = "$($controls.CmbIsoArch.SelectedItem)"
        $diskNum = if ($controls.CmbIsoUsb.SelectedIndex -ge 0 -and $state.UsbDrives.Count -gt 0) { $state.UsbDrives[$controls.CmbIsoUsb.SelectedIndex].DiskNumber } else { 0 }
        $customOpts = & $getCustomIsoOptions
        & $startAsyncTask {
            $isoPath = Invoke-DownloadWindowsIso -CatalogItem $TaskParams.Item -Release $TaskParams.Rel -Edition $TaskParams.Ed -Language $TaskParams.Lang -Architecture $TaskParams.Arch -OutDir $OfflineIsoDir -LogCallback $logCb
            if ($isoPath) {
                $r = $TaskParams.RufusOpts
                Write-IsoToUsb -IsoPath $isoPath -DiskNumber $TaskParams.DiskNum -CustomOptions $TaskParams.CustomOpts `
                    -PartitionScheme $r.PartitionScheme -FileSystem $r.FileSystem -ClusterSize $r.ClusterSize `
                    -VolumeLabel $r.VolumeLabel -QuickFormat $r.QuickFormat -HideUefiNtfs $r.HideUefiNtfs `
                    -EngineMode $r.EngineMode -IncludeFixedUsb $r.IncludeFixedUsb -LogCallback $logCb
            }
        } @{ Item = $osItem; Rel = $relVal; Ed = $edVal; Lang = $langVal; Arch = $archVal; DiskNum = $diskNum; CustomOpts = $customOpts; RufusOpts = $rufusOpts }
    })
    $controls.BtnIsoBurnLocal.Add_Click({
        $rufusOpts = & $getRufusBurnOptions
        if ($rufusOpts.EngineMode -ne 'RufusGui' -and ($controls.CmbIsoUsb.SelectedIndex -lt 0 -or $state.UsbDrives.Count -eq 0)) {
            [System.Windows.MessageBox]::Show($state.Strings.IsoNoUsbSelected, $state.Strings.AppTitle, 'OK', 'Warning') | Out-Null
            return
        }
        $dlg = [System.Windows.Forms.OpenFileDialog]::new()
        try {
            if (Test-Path -LiteralPath $script:OfflineIsoDir) { $dlg.InitialDirectory = $script:OfflineIsoDir }
            $dlg.Filter = 'ISO Images (*.iso)|*.iso'
            if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $isoFile = $dlg.FileName
        }
        finally { $dlg.Dispose() }
        if ($rufusOpts.EngineMode -ne 'RufusGui') {
            if ([System.Windows.MessageBox]::Show($state.Strings.IsoEraseConfirm, $state.Strings.ConfirmTitle, 'YesNo', 'Warning') -ne 'Yes') { return }
        }
        $diskNum = if ($controls.CmbIsoUsb.SelectedIndex -ge 0 -and $state.UsbDrives.Count -gt 0) { $state.UsbDrives[$controls.CmbIsoUsb.SelectedIndex].DiskNumber } else { 0 }
        $customOpts = & $getCustomIsoOptions
        & $startAsyncTask {
            $r = $TaskParams.RufusOpts
            Write-IsoToUsb -IsoPath $TaskParams.IsoFile -DiskNumber $TaskParams.DiskNum -CustomOptions $TaskParams.CustomOpts `
                -PartitionScheme $r.PartitionScheme -FileSystem $r.FileSystem -ClusterSize $r.ClusterSize `
                -VolumeLabel $r.VolumeLabel -QuickFormat $r.QuickFormat -HideUefiNtfs $r.HideUefiNtfs `
                -EngineMode $r.EngineMode -IncludeFixedUsb $r.IncludeFixedUsb -LogCallback $logCb
        } @{ IsoFile = $isoFile; DiskNum = $diskNum; CustomOpts = $customOpts; RufusOpts = $rufusOpts }
    })
    if ($controls.BtnIsoOpenRufus) {
        $controls.BtnIsoOpenRufus.Add_Click({
            $rufusOpts = & $getRufusBurnOptions
            $isoPre = ''
            if (Test-Path -LiteralPath $script:OfflineIsoDir) {
                $firstIso = Get-ChildItem -LiteralPath $script:OfflineIsoDir -Filter '*.iso' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
                if ($firstIso) { $isoPre = $firstIso.FullName }
            }
            $loc = if ($state.Lang -eq 'he') { 'he-IL' } else { 'en-US' }
            & $startAsyncTask {
                $r = $TaskParams.RufusOpts
                Start-RufusPreconfiguredGui -IsoPath $TaskParams.Iso -FileSystem $r.FileSystem -Locale $TaskParams.Loc -IncludeFixedUsb $r.IncludeFixedUsb -LogCallback $logCb | Out-Null
            } @{ RufusOpts = $rufusOpts; Iso = $isoPre; Loc = $loc }
        })
    }
    $controls.BtnIsoBuildCustom.Add_Click({
        $srcDlg = [System.Windows.Forms.OpenFileDialog]::new()
        $saveDlg = [System.Windows.Forms.SaveFileDialog]::new()
        try {
            if (Test-Path -LiteralPath $script:OfflineIsoDir) {
                $srcDlg.InitialDirectory = $script:OfflineIsoDir
                $saveDlg.InitialDirectory = $script:OfflineIsoDir
            }
            $srcDlg.Filter = 'Source Windows ISO (*.iso)|*.iso'
            if ($srcDlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $saveDlg.Filter = 'Custom Windows ISO (*.iso)|*.iso'
            $saveDlg.FileName = 'TechFlex-Custom-Windows.iso'
            if ($saveDlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $srcFile = $srcDlg.FileName
            $dstFile = $saveDlg.FileName
        }
        finally {
            $srcDlg.Dispose()
            $saveDlg.Dispose()
        }
        $customOpts = & $getCustomIsoOptions
        & $startAsyncTask {
            New-CustomWindowsIso -SourceIsoPath $TaskParams.Src -OutputIsoPath $TaskParams.Dst -CustomOptions $TaskParams.CustomOpts -LogCallback $logCb
        } @{ Src = $srcFile; Dst = $dstFile; CustomOpts = $customOpts }
    })

    # Diagnostics Events
    $controls.BtnDiagScan.Add_Click({
        $langNow = $state.Lang
        $apiKey = $controls.TxtGeminiApiKey.Password
        & $startAsyncTask {
            $rep = Invoke-DeepSystemDiagnostics -LogCallback $logCb
            $aiRes = Invoke-AiDiagnosticAgent -AppRoot $AppRoot -Report $rep -Lang $TaskParams.Lang -GeminiApiKey $TaskParams.ApiKey -SaveToHistory $true -LogCallback $logCb
            $SyncState.LastDiagReport = $rep; $SyncState.LastAiResult = $aiRes
        } @{ Lang = $langNow; ApiKey = $apiKey }
    })
    $controls.BtnAiAnalyze.Add_Click({
        $langNow = $state.Lang
        $apiKey = $controls.TxtGeminiApiKey.Password
        $userPrompt = $controls.TxtAiPrompt.Text
        & $startAsyncTask {
            $res = Invoke-LocalAiSymptomCheck -AppRoot $AppRoot -UserPrompt $TaskParams.UserPrompt -Lang $TaskParams.Lang -GeminiApiKey $TaskParams.ApiKey -LogCallback $logCb
            $SyncState.LastDiagReport = $res.Report; $SyncState.LastAiResult = $res.AiResult
        } @{ UserPrompt = $userPrompt; Lang = $langNow; ApiKey = $apiKey }
    })
    $controls.TxtAiPrompt.Add_KeyDown({
        param($sender, $e)
        if ($e.Key -eq 'Return') {
            $controls.BtnAiAnalyze.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
        }
    })
    $controls.BtnAiMarkWorked.Add_Click({
        if (-not $state.LastAiResult) {
            [System.Windows.MessageBox]::Show($state.Strings.DiagNotScanned, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null
            return
        }
        Add-Type -AssemblyName Microsoft.VisualBasic
        $fixNote = [Microsoft.VisualBasic.Interaction]::InputBox($state.Strings.AiFixPromptMsg, $state.Strings.AiFixPromptTitle, '')
        if (-not [string]::IsNullOrWhiteSpace($fixNote)) {
            $pat = $state.LastAiResult.PatternKey
            Register-LearnedFix -AppRoot $script:AppRoot -PatternKey $pat -FixNote $fixNote
            & $writeLog "$($state.Strings.AiFixSaved): $pat" 'OK'
            $aiRes = Invoke-AiDiagnosticAgent -AppRoot $script:AppRoot -Report $state.LastDiagReport -Lang $state.Lang -SaveToHistory $false -LogCallback $writeLog
            & $renderAiResult $aiRes
        }
    })
    $controls.BtnDiagAutoFix.Add_Click({
        $langNow = $state.Lang
        & $startAsyncTask {
            $rep = Invoke-DeepSystemDiagnostics -LogCallback $logCb
            $fixes = @(Get-FixableSystemIssues -DiagReport $rep -LogCallback $logCb)
            $SyncState.LastDiagReport = $rep; $SyncState.PendingAutoFixes = $fixes
        } @{ Lang = $langNow }
    })
    $controls.BtnDiagExport.Add_Click({
        if (-not $state.LastDiagReport) {
            [System.Windows.MessageBox]::Show($state.Strings.DiagNotScanned, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null
            return
        }
        $outFile = Join-Path $script:AppRoot ("TechFlex-Diag-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt")
        Export-DiagnosticsReport -Report $state.LastDiagReport -OutPath $outFile | Out-Null
        & $writeLog "$($state.Strings.DiagExportSaved): $outFile" 'OK'
    })
    $controls.BtnDiagMinidump.Add_Click({
        $md = Join-Path $env:SystemRoot 'Minidump'
        if (Test-Path -LiteralPath $md) {
            Start-Process explorer.exe $md
        }
        else {
            & $writeLog $state.Strings.DiagNoMinidumpDir 'INFO'
        }
    })

    # Header Events
    $controls.BtnThemeToggle.Add_Click({
        $menu = [System.Windows.Controls.ContextMenu]::new()
        $themes = Get-TfxThemes
        foreach ($k in $themes.Keys) {
            $mi = [System.Windows.Controls.MenuItem]::new()
            $mi.Header = if ($state.Lang -eq 'he') { $themes[$k].He } else { $themes[$k].En }
            $mi.Tag = $k
            $mi.IsCheckable = $true
            $mi.IsChecked = ($state.Theme -eq $k)
            $sw = [System.Windows.Shapes.Rectangle]::new(); $sw.Width = 14; $sw.Height = 14; $sw.RadiusX = 3; $sw.RadiusY = 3
            $sw.Fill = [System.Windows.Media.BrushConverter]::new().ConvertFromString($themes[$k].Colors.AccentStrong)
            $sw.Stroke = [System.Windows.Media.BrushConverter]::new().ConvertFromString($themes[$k].Colors.BgPrimary); $sw.StrokeThickness = 3
            $mi.Icon = $sw
            $mi.Add_Click({ param($sender, $e) & $applyTheme ([string]$sender.Tag) })
            $menu.Items.Add($mi) | Out-Null
        }
        $menu.PlacementTarget = $controls.BtnThemeToggle
        $menu.Placement = 'Bottom'
        $menu.IsOpen = $true
    })
    $controls.BtnLangToggle.Add_Click({
        $langs = @(Get-TechFlexLanguages)
        $i = [array]::IndexOf($langs, $state.Lang)
        $next = $langs[($i + 1) % $langs.Count]
        & $applyLanguage $next
    })
    foreach ($b in @($controls.BtnRefreshAll1, $controls.BtnRefreshAll2, $controls.BtnRefreshAll3, $controls.BtnRefreshAll4)) {
        $b.Add_Click({ & $refreshSysInfoAsync; & $writeLog 'System info refreshed.' 'INFO' })
    }
    $setClipboardSafe = {
        param([string]$Text)
        if ([string]::IsNullOrEmpty($Text)) { return $false }
        try { [System.Windows.Clipboard]::SetDataObject($Text, $true); return $true }
        catch {
            try { Start-Sleep -Milliseconds 60; [System.Windows.Clipboard]::SetText($Text); return $true }
            catch { & $writeLog "Clipboard busy: $($_.Exception.Message)" 'WARN'; return $false }
        }
    }
    $controls.BtnCopyComputerName.Add_Click({ if (& $setClipboardSafe $controls.ValComputerName.Text) { & $writeLog "$($state.Strings.CopiedMsg): $($controls.ValComputerName.Text)" 'OK' } })
    $controls.BtnCopyIPv4.Add_Click({ if (& $setClipboardSafe $controls.ValIPv4.Text) { & $writeLog "$($state.Strings.CopiedMsg): $($controls.ValIPv4.Text)" 'OK' } })
    $controls.BtnCopyMAC.Add_Click({ if (& $setClipboardSafe $controls.ValMAC.Text) { & $writeLog "$($state.Strings.CopiedMsg): $($controls.ValMAC.Text)" 'OK' } })
    $controls.BtnCopyWindows.Add_Click({ if (& $setClipboardSafe $controls.ValWindows.Text) { & $writeLog "$($state.Strings.CopiedMsg): $($controls.ValWindows.Text)" 'OK' } })
    $controls.BtnClearLog.Add_Click({ $controls.TxtConsole.Document.Blocks.Clear() })
    $controls.BtnCopyLog.Add_Click({
        $tr = [System.Windows.Documents.TextRange]::new($controls.TxtConsole.Document.ContentStart, $controls.TxtConsole.Document.ContentEnd)
        if (& $setClipboardSafe $tr.Text) { & $writeLog $state.Strings.LogCopied 'OK' }
    })
    $controls.BtnExpandLog.Add_Click({
        $state.ConsoleExpanded = -not $state.ConsoleExpanded
        $controls.ConsoleRow.Height = [System.Windows.GridLength]::new($(if ($state.ConsoleExpanded) { 460 } else { 250 }))
        $expTxt = if ($state.ConsoleExpanded) { $state.Strings.LogCollapse } else { $state.Strings.LogExpand }
        if ($controls.BtnExpandLog.Content -is [System.Windows.Controls.StackPanel] -and $controls.BtnExpandLog.Content.Children.Count -ge 2) {
            $controls.BtnExpandLog.Content.Children[1].Text = $expTxt
        } else {
            $controls.BtnExpandLog.Content = $expTxt
        }
    })

    # Network Events
    $controls.BtnNetRelease.Add_Click({ & $startAsyncTask { Invoke-NetReleaseIP -LogCallback $logCb } })
    $controls.BtnNetRenew.Add_Click({ & $startAsyncTask { Invoke-NetRenewIP -LogCallback $logCb } })
    $controls.BtnNetFlush.Add_Click({ & $startAsyncTask { Invoke-NetFlushDNS -LogCallback $logCb } })
    $controls.BtnNetFullReset.Add_Click({ & $startAsyncTask { Invoke-NetFullReset -LogCallback $logCb } })
    $controls.BtnNetPing.Add_Click({ & $startAsyncTask { Invoke-NetPingTest -Gateway $SyncState.Gateway -LogCallback $logCb } })
    $controls.BtnNetAdapters.Add_Click({ Open-NetworkConnections })

    # Software Events
    $controls.TxtAppsSearch.Add_TextChanged({ & $buildAppCards })
    $controls.BtnAppsSelectAll.Add_Click({ foreach ($c in $state.AppChecks) { $c.IsChecked = $true } })
    $controls.BtnAppsTechPack.Add_Click({ foreach ($c in $state.AppChecks) { $c.IsChecked = [bool]$c.Tag.TechPack } })
    $controls.BtnAppsClearAll.Add_Click({ foreach ($c in $state.AppChecks) { $c.IsChecked = $false } })
    $controls.BtnAppsInstall.Add_Click({
        $selected = @($state.AppChecks | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
        if ($selected.Count -eq 0) {
            [System.Windows.MessageBox]::Show($state.Strings.AppsNoneSelected, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null
            return
        }
        & $startAsyncTask {
            foreach ($app in $TaskParams.SelectedApps) {
                Install-ToolkitApp -App $app -OfflineDir $OfflineAppsDir -ForceOffline:$SyncState.ForceOffline -IsOnline:$SyncState.IsOnline -LogCallback $logCb | Out-Null
            }
        } @{ SelectedApps = $selected }
    })
    $controls.BtnAppsBulkUninstall.Add_Click({
        $uninstallRoots = @(
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )
        $installed = @(Get-ItemProperty -Path $uninstallRoots -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -and ($_.QuietUninstallString -or $_.UninstallString) -and -not $_.SystemComponent -and -not $_.ParentKeyName -and -not $_.ReleaseType } |
            Sort-Object DisplayName -Unique |
            ForEach-Object { [PSCustomObject]@{ Name = [string]$_.DisplayName; Version = [string]$_.DisplayVersion; Command = [string]$(if ($_.QuietUninstallString) { $_.QuietUninstallString } else { $_.UninstallString }) } })
        if ($installed.Count -eq 0) {
            [System.Windows.MessageBox]::Show($state.Strings.AppsBulkUninstallEmpty, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null
            return
        }

        $dlg = [System.Windows.Window]::new()
        $dlg.Title = $state.Strings.AppsBulkUninstallTitle
        $dlg.Owner = $window; $dlg.WindowStartupLocation = 'CenterOwner'; $dlg.Width = 620; $dlg.Height = 680
        $dlg.MinWidth = 500; $dlg.MinHeight = 420; $dlg.Background = $window.Background; $dlg.Foreground = $window.Foreground
        $root = [System.Windows.Controls.DockPanel]::new(); $root.Margin = [System.Windows.Thickness]::new(18)
        $hint = [System.Windows.Controls.TextBlock]::new(); $hint.Text = $state.Strings.AppsBulkUninstallHint; $hint.TextWrapping = 'Wrap'; $hint.Margin = [System.Windows.Thickness]::new(0,0,0,12)
        [System.Windows.Controls.DockPanel]::SetDock($hint, 'Top'); $root.Children.Add($hint) | Out-Null
        $buttons = [System.Windows.Controls.StackPanel]::new(); $buttons.Orientation = 'Horizontal'; $buttons.HorizontalAlignment = 'Right'; $buttons.Margin = [System.Windows.Thickness]::new(0,12,0,0)
        $remove = [System.Windows.Controls.Button]::new(); $remove.Content = $state.Strings.AppsBulkUninstallRun; $remove.Padding = [System.Windows.Thickness]::new(14,7,14,7); $remove.Margin = [System.Windows.Thickness]::new(0,0,8,0); $remove.IsDefault = $true
        $cancel = [System.Windows.Controls.Button]::new(); $cancel.Content = $state.Strings.RemoteCancel; $cancel.Padding = [System.Windows.Thickness]::new(14,7,14,7); $cancel.IsCancel = $true
        $buttons.Children.Add($remove) | Out-Null; $buttons.Children.Add($cancel) | Out-Null
        [System.Windows.Controls.DockPanel]::SetDock($buttons, 'Bottom'); $root.Children.Add($buttons) | Out-Null
        $list = [System.Windows.Controls.ListBox]::new(); $list.SelectionMode = 'Extended'; $list.DisplayMemberPath = 'Label'; $list.Margin = [System.Windows.Thickness]::new(0,0,0,4)
        foreach ($app in $installed) { $app | Add-Member -NotePropertyName Label -NotePropertyValue $(if ($app.Version) { "$($app.Name)  ($($app.Version))" } else { $app.Name }); $list.Items.Add($app) | Out-Null }
        $root.Children.Add($list) | Out-Null; $dlg.Content = $root
        $remove.Add_Click({
            $selected = @($list.SelectedItems | ForEach-Object { $_ })
            if ($selected.Count -eq 0) { [System.Windows.MessageBox]::Show($state.Strings.AppsNoneSelected, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null; return }
            $names = ($selected | ForEach-Object { $_.Name }) -join "`n"
            $confirm = [System.Windows.MessageBox]::Show(($state.Strings.AppsBulkUninstallConfirm -f $selected.Count, $names), $state.Strings.AppTitle, 'YesNo', 'Warning')
            if ($confirm -ne 'Yes') { return }
            $dlg.Close()
            & $startAsyncTask {
                foreach ($app in $TaskParams.SelectedApps) {
                    try {
                        $command = [string]$app.Command
                        if ($command -match '^\s*"([^"]+)"\s*(.*)$') { $exe = $matches[1]; $args = $matches[2] }
                        elseif ($command -match '^\s*(.+?\.exe)\s*(.*)$') { $exe = $matches[1].Trim(); $args = $matches[2] }
                        else { throw "Could not parse the uninstall command: $command" }
                        if ([IO.Path]::GetFileName($exe) -match '^msiexec(\.exe)?$') { $args = $args -replace '(?i)(^|\s)/I(?=\s*\{)', '$1/X'; if ($args -notmatch '(?i)/q') { $args += ' /qn /norestart' } }
                        Write-TaskStage -Step 1 -Total $TaskParams.SelectedApps.Count -En ($SyncState.Strings.AppsBulkUninstallWorking -f $app.Name) -He ($SyncState.Strings.AppsBulkUninstallWorking -f $app.Name)
                        $process = Start-Process -FilePath $exe -ArgumentList $args -Wait -PassThru -ErrorAction Stop
                        if ($process.ExitCode -in @(0, 1605, 1614, 1641, 3010)) { & $logCb (($SyncState.Strings.AppsBulkUninstallSuccess -f $app.Name, $process.ExitCode)) 'OK' }
                        else { & $logCb (($SyncState.Strings.AppsBulkUninstallFailed -f $app.Name, $process.ExitCode)) 'WARN' }
                    } catch { & $logCb (($SyncState.Strings.AppsBulkUninstallError -f $app.Name, $_.Exception.Message)) 'ERR' }
                }
            } @{ SelectedApps = $selected }
        }.GetNewClosure())
        $dlg.ShowDialog() | Out-Null
    })
    $controls.BtnAppsDownloadOffline.Add_Click({
        $selected = @($state.AppChecks | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
        if ($selected.Count -eq 0) {
            [System.Windows.MessageBox]::Show($state.Strings.AppsNoneSelected, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null
            return
        }
        & $startAsyncTask {
            foreach ($app in $TaskParams.SelectedApps) {
                Save-ToolkitAppOffline -App $app -OfflineDir $OfflineAppsDir -LogCallback $logCb | Out-Null
            }
        } @{ SelectedApps = $selected }
    })
    $controls.BtnAppsWinstallOpen.Add_Click({ & $setAppsTab 'winstall' })

    # ===== winstall.app inside TechFlex: the full catalog with icons, categories, app pages and packs =====
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $glyphAdd = [string][char]0xE710
    $glyphInPack = [string][char]0xE73E
    $state.WsApps = [System.Collections.ObjectModel.ObservableCollection[object]]::new()
    $state.WsPacks = [System.Collections.ObjectModel.ObservableCollection[object]]::new()
    $state.WsPackApps = [System.Collections.ObjectModel.ObservableCollection[object]]::new()
    $state.WsPack = [System.Collections.ObjectModel.ObservableCollection[object]]::new()
    $controls.LstWsApps.ItemsSource = $state.WsApps
    $controls.LstWsPacks.ItemsSource = $state.WsPacks
    $controls.LstWsPackApps.ItemsSource = $state.WsPackApps
    $controls.LstWsPack.ItemsSource = $state.WsPack
    $state.WsView = @{ Kind = ''; Query = ''; Total = 0; Offset = 0 }
    $state.WsSeq = 0
    # Cards share the row evenly (~210+ px on laptop widths so 2+ columns always fit side-by-side, ~250+ px on wide screens).
    $updateWsCardsWidth = {
        $w = $controls.WsMiddle.ActualWidth - 24
        if ($w -lt 100) { return }
        $div = if ($w -lt 680) { 205 } else { 248 }
        $cols = [Math]::Max(1, [Math]::Floor(($w + 10) / $div))
        $cardW = [Math]::Max(175, [Math]::Floor(($w + 10) / $cols) - 10)
        $controls.AppsWinstallPane.Resources['WsCardW'] = [double]$cardW
    }
    $controls.WsMiddle.Add_SizeChanged($updateWsCardsWidth)
    $window.Add_SizeChanged({ & $updateResponsiveLayout; & $updateWsCardsWidth })

    # Runs one API call in a background runspace (the window never waits on the network),
    # then hands the result to OnDone on the UI thread. Work gets one hashtable argument.
    $wsFetch = {
        param([scriptblock]$Work, [hashtable]$WorkArgs, [scriptblock]$OnDone, [hashtable]$Ctx = @{}, [string]$Module = 'apps.ps1')
        $bg = [powershell]::Create()
        $bg.AddScript({
            param($m, $work, $a, $mod)
            . (Join-Path $m $mod)
            try { & ([scriptblock]::Create($work)) $a } catch { [PSCustomObject]@{ WsError = $_.Exception.Message } }
        }).AddArgument($script:ModulesDir).AddArgument($Work.ToString()).AddArgument($WorkArgs).AddArgument($Module) | Out-Null
        $t = [System.Windows.Threading.DispatcherTimer]::new()
        $t.Interval = [TimeSpan]::FromMilliseconds(120)
        $t.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke(); OnDone = $OnDone; Ctx = $Ctx }
        $t.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.Handle.IsCompleted) { return }
            $sender.Stop()
            $res = $null
            try { $res = @($tg.PS.EndInvoke($tg.Handle)) | Select-Object -Last 1 } catch { $res = [PSCustomObject]@{ WsError = $_.Exception.Message } }
            $tg.PS.Dispose()
            if ($null -eq $res) { $res = [PSCustomObject]@{ WsError = 'no data' } }
            try { & $tg.OnDone $res $tg.Ctx } catch { & $writeLog "winstall: $($_.Exception.Message)" 'ERR' }
        })
        $t.Start()
    }

    $wsInPack = { param([string]$Id) foreach ($p in $state.WsPack) { if ($p.Id -eq $Id) { return $true } }; return $false }
    # A card for an app that came from winget itself (Store search, offline list): no icon, so a letter tile.
    $state.WsBmpCache = @{}
    $wsGetCachedBmp = {
        param([string]$AppId)
        if (-not $AppId) { return $null }
        if ($state.WsBmpCache.ContainsKey($AppId)) { return $state.WsBmpCache[$AppId] }
        $cf = Join-Path $env:TEMP ("tfx-icon-cache\" + ($AppId -replace '[^A-Za-z0-9._-]', '_') + ".png")
        try {
            if ((Test-Path -LiteralPath $cf) -and ((Get-Item -LiteralPath $cf).Length -gt 100)) {
                $b = [System.IO.File]::ReadAllBytes($cf)
                if ($b.Length -gt 100 -and (($b[0] -eq 0x89 -and $b[1] -eq 0x50) -or ($b[0] -eq 0xFF -and $b[1] -eq 0xD8) -or ($b[0] -eq 0x00 -and $b[1] -eq 0x00 -and $b[2] -eq 0x01))) {
                    $ms = [System.IO.MemoryStream]::new($b)
                    $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
                    $bmp.BeginInit(); $bmp.DecodePixelWidth = 64; $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                    $bmp.StreamSource = $ms; $bmp.EndInit(); $bmp.Freeze()
                    $ms.Dispose()
                    $state.WsBmpCache[$AppId] = $bmp
                    return $bmp
                }
            }
        } catch { }
        return $null
    }
    $wsPaintVisibleIcons = {
        foreach ($lb in @($controls.LstWsApps, $controls.LstWsPackApps, $controls.LstRgCatalog, $controls.GridRgFiles)) {
            if (-not $lb -or $lb.Visibility -ne 'Visible') { continue }
            $q = [System.Collections.Generic.Queue[System.Windows.DependencyObject]]::new()
            $q.Enqueue($lb)
            while ($q.Count -gt 0) {
                $cur = $q.Dequeue()
                if ($cur -is [System.Windows.Controls.Image] -and $cur.Tag -and $null -eq $cur.Source) {
                    $bmp = & $wsGetCachedBmp ([string]$cur.Tag)
                    if ($bmp) {
                        $cur.Source = $bmp
                        if ($cur.Parent -is [System.Windows.Controls.Grid] -and $cur.Parent.Children.Count -ge 1) {
                            $cur.Parent.Children[0].Visibility = 'Collapsed'
                        }
                    }
                }
                $cnt = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($cur)
                for ($k = 0; $k -lt $cnt; $k++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($cur, $k)) }
            }
        }
    }
    $controls.LstWsApps.AddHandler([System.Windows.Controls.ScrollViewer]::ScrollChangedEvent, [System.Windows.RoutedEventHandler]{ & $wsPaintVisibleIcons })
    $controls.LstWsApps.ItemContainerGenerator.Add_StatusChanged({
        if ($controls.LstWsApps.ItemContainerGenerator.Status -eq [System.Windows.Controls.Primitives.GeneratorStatus]::ContainersGenerated) {
            $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [action]$wsPaintVisibleIcons) | Out-Null
        }
    })
    $wsCacheIconsAsync = {
        $cacheDir = Join-Path $env:TEMP 'tfx-icon-cache'
        if (-not (Test-Path -LiteralPath $cacheDir)) { New-Item -ItemType Directory -Path $cacheDir -Force -ErrorAction SilentlyContinue | Out-Null }
        $jobs = [System.Collections.Generic.List[PSCustomObject]]::new()
        $seen = @{}
        foreach ($it in @($state.WsApps)) {
            $idStr = [string]$it.Id
            if ($state.WsBmpCache.ContainsKey($idStr)) { continue }
            $cf = Join-Path $cacheDir (($idStr -replace '[^A-Za-z0-9._-]', '_') + '.png')
            if (Test-Path -LiteralPath $cf) {
                $null = & $wsGetCachedBmp $idStr
                if ($state.WsBmpCache.ContainsKey($idStr)) { continue }
            }
            $u = [string]$it.IconUrl
            if ($u -and $u -match '^https?://' -and -not $seen.ContainsKey($cf)) {
                $seen[$cf] = $true
                $fb = Get-TfxAppIcon $idStr
                [void]$jobs.Add([PSCustomObject]@{ Id = $idStr; Url = $u; Fallback = $(if($fb -and $fb -ne $u){[string]$fb}else{''}); CacheFile = $cf })
            }
        }
        & $wsPaintVisibleIcons
        if ($jobs.Count -eq 0) { return }
        $pool = [runspacefactory]::CreateRunspacePool(1, 6)
        $pool.Open()
        $handles = [System.Collections.Generic.List[object]]::new()
        $workerCode = {
            param($item)
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
            foreach ($tryUrl in @($item.Url, $item.Fallback)) {
                if (-not $tryUrl) { continue }
                try {
                    if ((Test-Path -LiteralPath $item.CacheFile) -and ((Get-Item -LiteralPath $item.CacheFile).Length -gt 100)) { break }
                    $wc = New-Object System.Net.WebClient; $wc.Headers['User-Agent'] = 'TechFlex-Toolkit'
                    try {
                        $b = $wc.DownloadData($tryUrl)
                        if ($b -and $b.Length -gt 100 -and (($b[0] -eq 0x89 -and $b[1] -eq 0x50) -or ($b[0] -eq 0xFF -and $b[1] -eq 0xD8) -or ($b[0] -eq 0x00 -and $b[1] -eq 0x00 -and $b[2] -eq 0x01))) {
                            $tmpF = "$($item.CacheFile).tmp"
                            [System.IO.File]::WriteAllBytes($tmpF, $b)
                            Move-Item -LiteralPath $tmpF -Destination $item.CacheFile -Force
                            break
                        }
                    } finally { $wc.Dispose() }
                } catch { }
            }
        }
        foreach ($jb in $jobs) {
            $psW = [powershell]::Create(); $psW.RunspacePool = $pool
            $null = $psW.AddScript($workerCode).AddArgument($jb)
            [void]$handles.Add([PSCustomObject]@{ PS = $psW; H = $psW.BeginInvoke() })
        }
        $tm = New-Object System.Windows.Threading.DispatcherTimer
        $tm.Interval = [TimeSpan]::FromMilliseconds(220)
        $tm.Tag = @{ Pool = $pool; Handles = $handles; Ticks = 0; Paint = $wsPaintVisibleIcons }
        $tm.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag; $tg.Ticks++
            & $tg.Paint
            $allDone = (@($tg.Handles | Where-Object { -not $_.H.IsCompleted }).Count -eq 0)
            if (($allDone -and $tg.Ticks -ge 2) -or $tg.Ticks -ge 30) {
                $sender.Stop()
                foreach ($ho in $tg.Handles) { try { $ho.PS.EndInvoke($ho.H) } catch { }; try { $ho.PS.Dispose() } catch { } }
                try { $tg.Pool.Close(); $tg.Pool.Dispose() } catch { }
            }
        })
        $tm.Start()
    }

    $wsCardFromRow = {
        param($r)
        $n = if ($r.Name) { [string]$r.Name } else { [string]$r.Id }
        $ico = Get-TfxAppIcon ([string]$r.Id); if ($ico) { $ico = [string]$ico }
        $dsc = Get-TfxAppDesc ([string]$r.Id) $state.Lang
        if ($dsc -and $state.Lang -eq 'he') { $dsc = ConvertTo-TfxBidiSafe $dsc }
        [PSCustomObject]@{
            Id = [string]$r.Id; Name = $n; Publisher = $(if ($r.Source -eq 'msstore') { 'Microsoft Store' } else { 'winget' })
            Desc = $(if ($dsc) { $dsc } else { [string]$r.Id }); FullDesc = $(if ($dsc) { [string]$r.Id } else { '' }); Version = $(if ($r.Version -and $r.Version -ne 'Unknown') { [string]$r.Version } else { '' })
            IconUrl = $ico; Letter = $n.Trim().Substring(0, 1).ToUpper(); LetterVis = 'Visible'; Source = $(if ($r.Source -eq 'msstore') { 'msstore' } else { 'winget' })
            Downloads = 0; Tags = @(); AddGlyph = $glyphAdd
            CardDir = $(if ($state.Lang -eq 'he') { 'RightToLeft' } else { 'LeftToRight' })
        }
    }
    # Keeps the +/check on every visible card in step with "My pack".
    $wsSyncGlyphs = {
        foreach ($coll in $state.WsApps, $state.WsPackApps) {
            for ($i = 0; $i -lt $coll.Count; $i++) {
                $it = $coll[$i]
                $want = if (& $wsInPack $it.Id) { $glyphInPack } else { $glyphAdd }
                if ($it.AddGlyph -ne $want) { $c = $it.PSObject.Copy(); $c.AddGlyph = $want; $coll[$i] = $c }
            }
        }
        if ($state.WsDet) {
            $in = & $wsInPack $state.WsDet.Id
            $controls.TxtWsDetAdd.Text = if ($in) { $state.Strings.WsInPack } else { $state.Strings.WsAdd }
            $controls.GlyphWsDetAdd.Text = if ($in) { $glyphInPack } else { $glyphAdd }
        }
    }
    $state.WsRefreshPack = {
        $controls.TxtWsPackTitle.Text = $state.Strings.WsPackTitle -f $state.WsPack.Count
        $has = $state.WsPack.Count -gt 0
        foreach ($b in $controls.BtnWsInstallPack, $controls.BtnWsExport, $controls.BtnWsCopyCmd, $controls.BtnWsClear, $controls.BtnWsRemove) { $b.IsEnabled = $has }
        & $wsSyncGlyphs
    }
    $wsPackItem = {
        param($a, [string]$Pin = '')
        $o = $a.PSObject.Copy()
        $sub = if ($Pin) { "$($a.Id)  ·  v$Pin" } else { [string]$a.Id }
        $o | Add-Member -NotePropertyMembers @{ PinVersion = $Pin; SubLine = $sub } -Force
        return $o
    }
    $wsAdd = {
        param($a, [string]$Pin = '')
        if (-not (& $wsInPack $a.Id)) { $state.WsPack.Add((& $wsPackItem $a $Pin)) }
    }
    $wsRemove = {
        param([string]$Id)
        foreach ($p in @($state.WsPack)) { if ($p.Id -eq $Id) { $state.WsPack.Remove($p) | Out-Null } }
    }
    $wsToggle = {
        param($a)
        if (& $wsInPack $a.Id) { & $wsRemove $a.Id } else { & $wsAdd $a }
        & $state.WsRefreshPack
    }

    # ----- titles and status lines (rebuilt when the language changes) -----
    $wsTitle = {
        $v = $state.WsView; $s = $state.Strings
        switch ($v.Kind) {
            'search'   { $s.WsSearchTitle -f $v.Query }
            'store'    { $s.WsStoreTitle -f $v.Query }
            'category' { $s."WsNav_$($v.Query)" }
            'offline'  { $s.WsNav_all }
            default    { $s."WsNav_$($v.Kind -replace '-', '_')" }
        }
    }
    $wsStatus = {
        $v = $state.WsView; $s = $state.Strings
        $shown = if ($v.Kind -like 'packs*') { $state.WsPacks.Count } else { $state.WsApps.Count }
        if ($v.Error) { return ($s.WsApiError -f $v.Error) }
        if ($v.Kind -eq 'offline') { return $s.WsOfflineNote }
        if ($shown -eq 0) { return $(if ($v.Kind -in 'search', 'store') { $s.WsNothing -f $v.Query } else { '' }) }
        if ($v.Kind -like 'packs*') { return ($s.WsShowingPacks -f $shown, $v.Total) }
        if ($v.Kind -in 'search', 'store') { return ($s.WsFound -f $v.Total, $v.Query) }
        return ($s.WsShowing -f $shown, $v.Total)
    }
    $wsShow = {
        param([string]$View)
        $controls.WsBrowse.Visibility      = if ($View -eq 'browse')  { 'Visible' } else { 'Collapsed' }
        $controls.WsAppView.Visibility     = if ($View -eq 'app')     { 'Visible' } else { 'Collapsed' }
        $controls.WsPackView.Visibility    = if ($View -eq 'pack')    { 'Visible' } else { 'Collapsed' }
        $controls.WsRgStoreView.Visibility = if ($View -eq 'rgstore') { 'Visible' } else { 'Collapsed' }
        if ($View -ne 'app') { $state.WsDet = $null }
    }

    # ----- lists: all apps, trending, a category, search results, packs -----
    $wsLoaded = {
        param($res, $ctx)
        if ($ctx.Seq -ne $state.WsSeq) { return }
        $v = $state.WsView
        $controls.BtnWsMore.IsEnabled = $true
        $controls.BtnWsSearch.IsEnabled = $true
        if ($res.WsError) {
            & $writeLog "winstall.app: $($res.WsError)" 'WARN'
            if ($v.Kind -eq 'search') { & $wsStoreSearch $v.Query; return }
            if ($v.Kind -in 'all', 'trending', 'category') {
                if ($state.WsApps.Count -eq 0) {
                    foreach ($r in @(Get-WinstallPopularApps)) { $state.WsApps.Add((& $wsCardFromRow $r)) }
                }
                $v.Kind = 'offline'
                $controls.BtnWsMore.Visibility = 'Collapsed'
                & $wsSyncGlyphs
                $controls.TxtWsStatus.Text = & $wsStatus
                return
            }
            $v.Error = $res.WsError
            $controls.BtnWsMore.Visibility = 'Collapsed'
            $controls.TxtWsStatus.Text = & $wsStatus
            return
        }
        $isPacks = $v.Kind -like 'packs*'
        if (-not $isPacks -and $v.Offset -eq 0 -and @($res.Items).Count -gt 0) {
            $state.WsApps.Clear()
        }
        foreach ($it in @($res.Items)) {
            if ($isPacks) {
                $it | Add-Member -NotePropertyName CountText -NotePropertyValue ($state.Strings.WsAppsCount -f $it.AppCount) -Force
                $state.WsPacks.Add($it)
            } else {
                if (& $wsInPack $it.Id) { $it.AddGlyph = $glyphInPack }
                $it.LetterVis = 'Visible'
                $state.WsApps.Add($it)
            }
        }
        $v.Total = [int]$res.Total
        $v.Offset = [int]$v.Offset + @($res.Items).Count
        $shown = if ($isPacks) { $state.WsPacks.Count } else { $state.WsApps.Count }
        $more = ($v.Kind -notin 'trending', 'packs-trending') -and $shown -lt $v.Total -and @($res.Items).Count -gt 0
        $controls.BtnWsMore.Visibility = if ($more) { 'Visible' } else { 'Collapsed' }
        & $wsCacheIconsAsync
        $controls.TxtWsStatus.Text = & $wsStatus
    }
    $wsLoad = {
        param([string]$Kind, [string]$Query = '', [switch]$Append)
        if (-not $Append) {
            $state.WsView = @{ Kind = $Kind; Query = $Query; Total = 0; Offset = 0; Error = $null }
            $state.WsApps.Clear(); $state.WsPacks.Clear()
            $controls.BtnWsMore.Visibility = 'Collapsed'
        }
        $v = $state.WsView
        $isPacks = $v.Kind -like 'packs*'
        $controls.LstWsApps.Visibility = if ($isPacks) { 'Collapsed' } else { 'Visible' }
        $controls.LstWsPacks.Visibility = if ($isPacks) { 'Visible' } else { 'Collapsed' }
        & $wsShow 'browse'
        $controls.TxtWsTitle.Text = & $wsTitle
        # Show instant curated popular apps right away (no blank screen while winstall.app loads)
        if (-not $Append -and -not $isPacks -and $Kind -in 'all', 'trending', 'category') {
            $catMap = @{ 'browser'='browser'; 'development'='dev'; 'documents'='docs'; 'communication'='comms'; 'collaboration'='comms'; 'security'='security'; 'photo'='media'; 'entertainment'='media'; 'game'='media' }
            $popRows = @(Get-WinstallPopularApps)
            if ($Kind -eq 'category' -and $catMap.ContainsKey($Query)) {
                $targetCat = $catMap[$Query]
                $popRows = @($popRows | Where-Object { $_.Category -eq $targetCat })
            }
            foreach ($pr in $popRows) { $state.WsApps.Add((& $wsCardFromRow $pr)) }
            & $wsSyncGlyphs
            & $wsCacheIconsAsync
        }
        $controls.TxtWsStatus.Text = $state.Strings.WsLoading
        $controls.BtnWsMore.IsEnabled = $false
        $state.WsSeq++
        & $wsFetch {
            param($a)
            switch ($a.Kind) {
                'packs'          { Get-WinstallPacks -Offset $a.Offset -Limit 40 }
                'packs-trending' { Get-WinstallPacks -Trending }
                default          { Get-WinstallApps -Kind $a.Kind -Query $a.Query -Offset $a.Offset -Limit 60 }
            }
        } @{ Kind = $v.Kind; Query = $v.Query; Offset = $v.Offset } $wsLoaded @{ Seq = $state.WsSeq }
    }
    # winstall lists the winget repository; Microsoft Store apps (WhatsApp, Netflix...) come from winget's own search.
    $wsStoreSearch = {
        param([string]$Query)
        if (-not $Query) { return }
        $state.WsView = @{ Kind = 'store'; Query = $Query; Total = 0; Offset = 0; Error = $null }
        $state.WsApps.Clear(); $state.WsPacks.Clear()
        $controls.LstWsApps.Visibility = 'Visible'; $controls.LstWsPacks.Visibility = 'Collapsed'
        $controls.BtnWsMore.Visibility = 'Collapsed'
        & $wsShow 'browse'
        $controls.TxtWsTitle.Text = & $wsTitle
        $controls.TxtWsStatus.Text = $state.Strings.WsSearching -f $Query
        $state.WsSeq++
        & $wsFetch { param($a) [PSCustomObject]@{ Rows = @(Search-WingetCatalog -Query $a.Q) } } @{ Q = $Query } {
            param($res, $ctx)
            if ($ctx.Seq -ne $state.WsSeq) { return }
            if ($res.WsError) { $state.WsView.Error = $res.WsError; $controls.TxtWsStatus.Text = & $wsStatus; return }
            foreach ($r in @($res.Rows)) { $state.WsApps.Add((& $wsCardFromRow $r)) }
            $state.WsView.Total = $state.WsApps.Count
            & $wsSyncGlyphs
            $controls.TxtWsStatus.Text = & $wsStatus
        } @{ Seq = $state.WsSeq }
    }

    # Open-source tools from GitHub, hand-picked by TechFlex (modules\apps.ps1). No network needed to list them.
    $wsLoadOss = {
        param([string]$Key)
        $state.WsView = @{ Kind = $Key; Query = ''; Total = 0; Offset = 0; Error = $null }
        $state.WsSeq++   # a list still loading from winstall.app must not land here
        $state.WsApps.Clear(); $state.WsPacks.Clear()
        $controls.LstWsApps.Visibility = 'Visible'; $controls.LstWsPacks.Visibility = 'Collapsed'
        $controls.BtnWsMore.Visibility = 'Collapsed'
        & $wsShow 'browse'
        $cat = @{ 'oss-system' = 'OssSystem'; 'oss-desktop' = 'OssDesktop'; 'oss-security' = 'OssSecurity'; 'oss-net' = 'OssNet'; 'oss-cli' = 'OssCli'; 'oss-dev' = 'OssDev'; 'oss-office' = 'OssOffice'; 'oss-media' = 'OssMedia' }[$Key]
        $rows = if ($Key -eq 'oss-rec') { @(Get-TechFlexAppCatalog | Where-Object { $script:TfxRecommendedApps -contains $_.WingetId }) }
                else { @(Get-TechFlexAppCatalog | Where-Object { $_.Category -eq $cat }) }
        foreach ($r in $rows) {
            $card = & $wsCardFromRow ([PSCustomObject]@{ Name = $r.Name; Id = $r.WingetId; Source = $r.Source; Version = '' })
            $card.Publisher = $(if ($script:TfxRecommendedApps -contains $r.WingetId) { [char]0x2605 + ' ' + $state.Strings.WsOssRecommended } elseif (Test-TfxOpenSource $r.WingetId) { $state.Strings.WsOssBadge } else { $state.Strings.WsFreeBadge })
            if ($state.Lang -eq 'he') { $card.Publisher = ConvertTo-TfxBidiSafe $card.Publisher }
            $state.WsApps.Add($card)
        }
        $state.WsView.Total = $state.WsApps.Count
        & $wsSyncGlyphs
        $controls.TxtWsTitle.Text = & $wsTitle
        $controls.TxtWsStatus.Text = $state.Strings.WsOssNote -f $state.WsApps.Count
    }

    # ----- left menu -----
    $wsNavDefs = @(
        @{ K = 'all'; G = 0xE71D }, @{ K = 'trending'; G = 0xE734 }, @{ K = 'packs'; G = 0xE7B8 }, @{ K = 'packs-trending'; G = 0xE728 },
        @{ K = 'oss-rec'; G = 0xE735 }, @{ K = 'oss-system'; G = 0xE770 }, @{ K = 'oss-desktop'; G = 0xE771 }, @{ K = 'oss-security'; G = 0xE8D7 },
        @{ K = 'oss-net'; G = 0xE968 }, @{ K = 'oss-cli'; G = 0xE756 }, @{ K = 'oss-dev'; G = 0xE943 }, @{ K = 'oss-office'; G = 0xE8A5 }, @{ K = 'oss-media'; G = 0xE786 },
        @{ K = 'browser'; G = 0xE774 }, @{ K = 'ai'; G = 0xE945 }, @{ K = 'communication'; G = 0xE8BD }, @{ K = 'collaboration'; G = 0xE716 },
        @{ K = 'development'; G = 0xE943 }, @{ K = 'documents'; G = 0xE8A5 }, @{ K = 'entertainment'; G = 0xE714 }, @{ K = 'game'; G = 0xE7FC },
        @{ K = 'photo'; G = 0xEB9F }, @{ K = 'productivity'; G = 0xE9D5 }, @{ K = 'cloud_storage'; G = 0xE753 }, @{ K = 'screenshots'; G = 0xE722 },
        @{ K = 'security'; G = 0xE72E }, @{ K = 'utilities'; G = 0xE90F }
    )
    $state.WsBuildNav = {
        $sel = if ($controls.LstWsNav.SelectedItem) { $controls.LstWsNav.SelectedItem.Key } else { $null }
        $state.WsNavSuppress = $true
        $items = @(foreach ($d in $wsNavDefs) { [PSCustomObject]@{ Key = $d.K; Glyph = [string][char]$d.G; Label = $state.Strings."WsNav_$($d.K -replace '-', '_')" } })
        $controls.LstWsNav.ItemsSource = $items
        if ($sel) { $controls.LstWsNav.SelectedItem = ($items | Where-Object { $_.Key -eq $sel } | Select-Object -First 1) }
        $state.WsNavSuppress = $false
    }
    & $state.WsBuildNav
    $controls.LstWsNav.Add_SelectionChanged({
        if ($state.WsNavSuppress) { return }
        $it = $controls.LstWsNav.SelectedItem
        if (-not $it) { return }
        $controls.TxtWsSearch.Text = ''
        if ($it.Key -like 'oss-*') { & $wsLoadOss $it.Key }
        elseif ($it.Key -in 'all', 'trending', 'packs', 'packs-trending') { & $wsLoad $it.Key } else { & $wsLoad 'category' $it.Key }
    })
    $controls.BtnWsMore.Add_Click({ & $wsLoad $state.WsView.Kind $state.WsView.Query -Append })
    $state.WsLangChanged = {
        & $state.WsBuildNav
        if ($state.WsView.Kind) { $controls.TxtWsTitle.Text = & $wsTitle; if ($controls.BtnWsMore.IsEnabled) { $controls.TxtWsStatus.Text = & $wsStatus } }
        & $wsSyncGlyphs
    }

    # ----- Direct Microsoft Store Link (.msix via store.rg-adguard.net) -----
    $state.RgPackages = @()
    $rgCacheDir = Join-Path $env:TEMP 'tfx-icon-cache'
    if (-not (Test-Path -LiteralPath $rgCacheDir)) { New-Item -ItemType Directory -Path $rgCacheDir -Force | Out-Null }
    if ($controls.LstRgCatalog) {
        $controls.LstRgCatalog.AddHandler([System.Windows.Controls.ScrollViewer]::ScrollChangedEvent, [System.Windows.RoutedEventHandler]{ & $wsPaintVisibleIcons })
        $controls.LstRgCatalog.ItemContainerGenerator.Add_StatusChanged({
            if ($controls.LstRgCatalog.ItemContainerGenerator.Status -eq [System.Windows.Controls.Primitives.GeneratorStatus]::ContainersGenerated) {
                $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [action]$wsPaintVisibleIcons) | Out-Null
            }
        })
    }
    if ($controls.GridRgFiles) {
        $controls.GridRgFiles.Add_LoadingRow({ $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [action]$wsPaintVisibleIcons) | Out-Null })
    }

    $loadRgQuickIcons = {
        if ($state.RgQuickIconsLoaded) { return }
        $state.RgQuickIconsLoaded = $true
        $qTargets = @(
            @{ Ctrl = 'ImgRgQuickWA'; Id = '9NKSQGP7F2NH' },
            @{ Ctrl = 'ImgRgQuickTg'; Id = '9NZTWSQNTD0S' },
            @{ Ctrl = 'ImgRgQuickSp'; Id = '9NCBCSZSJRSB' },
            @{ Ctrl = 'ImgRgQuickNf'; Id = '9WZDNCRFJ3TJ' },
            @{ Ctrl = 'ImgRgQuickAm'; Id = '9PFHDD62MXS1' },
            @{ Ctrl = 'ImgRgQuickIc'; Id = '9PKTQ5699M62' }
        )
        & $wsFetch {
            param($a)
            $out = @{}
            $wcQ = New-Object System.Net.WebClient; $wcQ.Headers['User-Agent'] = 'TechFlex-Toolkit'
            try {
                foreach ($qt in $a.Targets) {
                    try {
                        $cf = Join-Path $a.CacheDir ($qt.Id + '.png')
                        if (Test-Path -LiteralPath $cf) {
                            $out[$qt.Ctrl] = [System.IO.File]::ReadAllBytes($cf)
                            continue
                        }
                        $meta = Get-MsStoreAppMetadata -InputText $qt.Id
                        if ($meta -and $meta.IconUrl) {
                            $bytes = $wcQ.DownloadData($meta.IconUrl)
                            if ($bytes -and $bytes.Length -gt 64) {
                                [System.IO.File]::WriteAllBytes($cf, $bytes)
                                $out[$qt.Ctrl] = $bytes
                            }
                        }
                    } catch { }
                }
            } finally { $wcQ.Dispose() }
            return [pscustomobject]@{ Icons = $out }
        } @{ Targets = $qTargets; CacheDir = $rgCacheDir } {
            param($res, $ctx)
            if (-not $res -or -not $res.Icons) { return }
            foreach ($k in $res.Icons.Keys) {
                $imgC = $controls[$k]
                $rawB = $res.Icons[$k]
                if ($imgC -and $rawB) {
                    try {
                        $msQ = [System.IO.MemoryStream]::new([byte[]]$rawB)
                        $bQ = New-Object System.Windows.Media.Imaging.BitmapImage
                        $bQ.BeginInit(); $bQ.DecodePixelWidth = 32; $bQ.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                        $bQ.StreamSource = $msQ; $bQ.EndInit(); $bQ.Freeze(); $msQ.Dispose()
                        $imgC.Source = $bQ
                        $imgC.Visibility = 'Visible'
                    } catch { }
                }
            }
        } @{} 'rgstore.ps1'
    }
    $runRgStoreSearch = {
        param([string]$Query)
        $q = if ($Query) { $Query.Trim() } else { 'popular' }
        $controls.BtnRgFetch.IsEnabled = $false
        $controls.RgRecommendCard.Visibility = 'Collapsed'
        $controls.GridRgFiles.Visibility = 'Collapsed'
        $controls.LstRgCatalog.Visibility = 'Visible'
        $controls.TxtRgStatus.Text = if ($state.Lang -eq 'he') { "מחפש בחנות Microsoft: $q..." } else { "Searching live Microsoft Store for '$q'..." }
        & $wsFetch {
            param($a)
            $apps = @(Search-MsStoreCatalog -Query $a.Q -Market $a.Mkt -Language $a.Loc -Limit 21)
            $wcC = New-Object System.Net.WebClient; $wcC.Headers['User-Agent'] = 'TechFlex-Toolkit'
            try {
                foreach ($app in $apps) {
                    $cPath = Join-Path $a.CacheDir ($app.ProductId + '.png')
                    if (-not (Test-Path -LiteralPath $cPath) -and $app.IconUrl) {
                        try {
                            $ib = $wcC.DownloadData($app.IconUrl)
                            if ($ib -and $ib.Length -gt 64) { [System.IO.File]::WriteAllBytes($cPath, $ib) }
                        } catch { }
                    }
                    $rBadge = if ($app.Rating -gt 0) { "$([char]0x2605) $($app.Rating)" } else { '' }
                    $app | Add-Member -NotePropertyMembers @{ CachedIconPath = $(if (Test-Path -LiteralPath $cPath) { $cPath } else { $null }); RatingBadge = $rBadge } -Force
                }
            } finally { $wcC.Dispose() }
            return [pscustomobject]@{ Apps = $apps; Query = $a.Q }
        } @{ Q = $q; Mkt = 'IL'; Loc = $(if ($state.Lang -eq 'he') { 'he-il' } else { 'en-us' }); CacheDir = $rgCacheDir } {
            param($res, $ctx)
            $controls.BtnRgFetch.IsEnabled = $true
            if ($res.WsError) { $controls.TxtRgStatus.Text = $res.WsError; return }
            $apps = @($res.Apps)
            $state.RgCatalog = $apps
            $controls.LstRgCatalog.ItemsSource = $apps
            $controls.LstRgCatalog.Visibility = 'Visible'
            $controls.GridRgFiles.Visibility = 'Collapsed'
            $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [action]$wsPaintVisibleIcons) | Out-Null
            $controls.TxtRgStatus.Text = if ($state.Lang -eq 'he') { "נמצאו $($apps.Count) אפליקציות מחנות Microsoft עבור '$($res.Query)'. לחצו על כל אפליקציה להורדה והתקנה ישירה." } else { "Showing $($apps.Count) live Microsoft Store apps for '$($res.Query)'. Click any app to fetch .msix/.appx installers." }
        } @{} 'rgstore.ps1'
    }
    $openRgStoreView = {
        param([string]$PrefillUrl = '', [switch]$AutoFetch)
        $state.WsNavSuppress = $true; $controls.LstWsNav.SelectedIndex = -1; $state.WsNavSuppress = $false
        & $wsShow 'rgstore'
        & $loadRgQuickIcons
        if ($PrefillUrl) { $controls.TxtRgUrl.Text = $PrefillUrl }
        if ($AutoFetch -and $controls.TxtRgUrl.Text.Trim()) {
            $controls.BtnRgFetch.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
        } elseif (-not $state.RgCatalog -and -not $state.RgPackages) {
            & $runRgStoreSearch 'popular'
        } else {
            $controls.TxtRgUrl.Focus() | Out-Null
        }
    }
    $controls.BtnWsRgOpen.Add_Click({ & $openRgStoreView })
    $controls.TxtRgUrl.Add_TextChanged({ $controls.TxtRgUrlHint.Visibility = if ($controls.TxtRgUrl.Text) { 'Collapsed' } else { 'Visible' } })
    $controls.TxtRgUrl.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { $controls.BtnRgFetch.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) } })

    $runRgFetch = {
        $q = $controls.TxtRgUrl.Text.Trim()
        if (-not $q) { & $runRgStoreSearch 'popular'; return }
        # Treat plain keywords without URL / ProductId (12 alphanumeric w/ digit) / PackageFamilyName as a live Store catalog search
        $isDirectStoreTarget = ($q -match '^https?://' -or $q -match '^ms-windows-store://' -or $q -match 'apps\.microsoft\.com' -or ($q -match '^[A-Za-z0-9]{12}$' -and $q -match '\d') -or $q -match '_[a-z0-9]{13}$')
        if (-not $isDirectStoreTarget) {
            & $runRgStoreSearch $q
            return
        }
        $ringItem = $controls.CmbRgRing.SelectedItem
        $ring = if ($ringItem) { "$($ringItem.Content)" } else { 'RP' }
        $controls.BtnRgFetch.IsEnabled = $false
        $controls.BtnRgPasteFetch.IsEnabled = $false
        $controls.RgRecommendCard.Visibility = 'Collapsed'
        $controls.LstRgCatalog.Visibility = 'Collapsed'
        $controls.GridRgFiles.Visibility = 'Visible'
        $controls.GridRgFiles.ItemsSource = $null
        $controls.TxtRgStatus.Text = $state.Strings.RgStatusFetching
        & $wsFetch {
            param($a)
            $r = Get-RgAdguardStorePackages -InputText $a.Q -Ring $a.Ring
            $iconBytes = $null
            $iconFile = ''
            if ($r.AppTitle -or $r.IconUrl) {
                $pidMatch = [regex]::Match($a.Q, '([A-Za-z0-9]{12})')
                $idKey = if ($pidMatch.Success) { $pidMatch.Groups[1].Value.ToUpperInvariant() } else { [math]::Abs($a.Q.GetHashCode()).ToString() }
                $cf = Join-Path $a.CacheDir ($idKey + '.png')
                if (Test-Path -LiteralPath $cf) {
                    $iconBytes = [System.IO.File]::ReadAllBytes($cf)
                    $iconFile = $cf
                } elseif ($r.IconUrl) {
                    try {
                        $wcIco = New-Object System.Net.WebClient; $wcIco.Headers['User-Agent'] = 'TechFlex-Toolkit'
                        try {
                            $iconBytes = $wcIco.DownloadData($r.IconUrl)
                            if ($iconBytes -and $iconBytes.Length -gt 64) {
                                [System.IO.File]::WriteAllBytes($cf, $iconBytes)
                                $iconFile = $cf
                            }
                        } finally { $wcIco.Dispose() }
                    } catch { }
                }
            }
            $r | Add-Member -NotePropertyMembers @{ IconBytes = $iconBytes; IconFile = $iconFile } -Force
            return $r
        } @{ Q = $q; Ring = $ring; CacheDir = $rgCacheDir } {
            param($res, $ctx)
            $controls.BtnRgFetch.IsEnabled = $true
            $controls.BtnRgPasteFetch.IsEnabled = $true
            if ($res.WsError) {
                $controls.TxtRgStatus.Text = $res.WsError
                & $writeLog "Store Link fetch: $($res.WsError)" 'WARN'
                return
            }
            $appBmp = $null
            if ($res.IconBytes -and $res.IconBytes.Length -gt 64) {
                try {
                    $msI = [System.IO.MemoryStream]::new([byte[]]$res.IconBytes)
                    $bI = New-Object System.Windows.Media.Imaging.BitmapImage
                    $bI.BeginInit(); $bI.DecodePixelWidth = 64; $bI.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                    $bI.StreamSource = $msI; $bI.EndInit(); $bI.Freeze(); $msI.Dispose()
                    $appBmp = $bI
                } catch { }
            }
            if ($controls.ImgRgRecIcon) {
                $controls.ImgRgRecIcon.Source = $appBmp
                $controls.FallbackRgRecIcon.Visibility = if ($appBmp) { 'Collapsed' } else { 'Visible' }
            }
            $pkgs = @($res.Packages)
            $rowIconId = if ($res.IconFile -and (Test-Path -LiteralPath $res.IconFile)) { [System.IO.Path]::GetFileNameWithoutExtension($res.IconFile) } else { '' }
            foreach ($pk in $pkgs) {
                $gChar = if ($pk.Kind -eq 'App Package') { [string][char]0xE74C } elseif ($pk.IsDependency) { [string][char]0xE71D } else { [string][char]0xE7C3 }
                $gCol  = if ($pk.Kind -eq 'App Package') { '#38BDF8' } elseif ($pk.IsDependency) { '#F59E0B' } else { '#94A3B8' }
                $pkIconId = if ($pk.Kind -eq 'App Package' -and $rowIconId) { $rowIconId } else { $null }
                $rowGlyphVis = if ($pkIconId) { 'Collapsed' } else { 'Visible' }
                $pk | Add-Member -NotePropertyMembers @{ RowIconId = $pkIconId; RowGlyph = $gChar; RowGlyphColor = $gCol; RowGlyphVis = $rowGlyphVis } -Force
            }
            $state.RgPackages = $pkgs
            $controls.GridRgFiles.ItemsSource = $pkgs
            $controls.GridRgFiles.Visibility = 'Visible'
            $controls.LstRgCatalog.Visibility = 'Collapsed'
            $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [action]$wsPaintVisibleIcons) | Out-Null
            $selCount = @($pkgs | Where-Object { $_.Selected }).Count
            $hasRows = ($pkgs.Count -gt 0)
            foreach ($b in $controls.BtnRgInstallChecked, $controls.BtnRgSaveOffline, $controls.BtnRgCopyLink) { $b.IsEnabled = $hasRows }
            if ($res.Recommended) {
                $rec = $res.Recommended
                $controls.TxtRgRecTitle.Text = if ($res.AppTitle) { "$($res.AppTitle)  ·  $($res.Publisher)" } else { $rec.FileName }
                $controls.TxtRgRecName.Text = $rec.FileName
                $controls.TxtRgRecMeta.Text = "$($rec.Arch) · $($rec.SizeText) · $($rec.Kind) · SHA1: $($rec.Sha1)"
                if ($controls.BtnRgBackToStore) {
                    $controls.BtnRgBackToStore.Content = if ($state.Lang -eq 'he') { '← חזור לחנות' } else { '← Store Catalog' }
                    $controls.BtnRgBackToStore.Visibility = if ($state.RgCatalog) { 'Visible' } else { 'Collapsed' }
                }
                $controls.RgRecommendCard.Visibility = 'Visible'
            }
            $controls.TxtRgStatus.Text = ($state.Strings.RgStatusFound -f $pkgs.Count, $selCount)
        } @{} 'rgstore.ps1'
    }
    $controls.BtnRgFetch.Add_Click($runRgFetch)
    foreach ($qb in $controls.BtnRgQuickWA, $controls.BtnRgQuickTg, $controls.BtnRgQuickSp, $controls.BtnRgQuickNf, $controls.BtnRgQuickAm, $controls.BtnRgQuickIc) {
        if ($qb) {
            $qb.Add_Click({
                param($sender, $e)
                $controls.TxtRgUrl.Text = [string]$sender.Tag
                & $runRgFetch
            })
        }
    }
    foreach ($cb in $controls.BtnRgCatPopular, $controls.BtnRgCatMedia, $controls.BtnRgCatProd, $controls.BtnRgCatUtil) {
        if ($cb) {
            $cb.Add_Click({
                param($sender, $e)
                $controls.TxtRgUrl.Text = ''
                & $runRgStoreSearch ([string]$sender.Tag)
            })
        }
    }
    if ($controls.LstRgCatalog) {
        $controls.LstRgCatalog.Add_SelectionChanged({
            $sel = $controls.LstRgCatalog.SelectedItem
            if ($sel -and $sel.StoreUrl) {
                $controls.LstRgCatalog.SelectedIndex = -1
                $controls.TxtRgUrl.Text = $sel.StoreUrl
                & $runRgFetch
            }
        })
    }
    if ($controls.BtnRgBackToStore) {
        $controls.BtnRgBackToStore.Add_Click({
            $controls.RgRecommendCard.Visibility = 'Collapsed'
            $controls.GridRgFiles.Visibility = 'Collapsed'
            $controls.LstRgCatalog.Visibility = 'Visible'
        })
    }
    $controls.BtnRgPasteFetch.Add_Click({
        try {
            $clip = [System.Windows.Clipboard]::GetText()
            if (-not [string]::IsNullOrWhiteSpace($clip)) {
                $controls.TxtRgUrl.Text = $clip.Trim()
                & $runRgFetch
            }
        } catch { }
    })
    $controls.BtnRgInstallRec.Add_Click({
        $picked = @($state.RgPackages | Where-Object { $_.Selected })
        if ($picked.Count -eq 0) { $picked = @($state.RgPackages | Where-Object { $_.IsRecommended }) }
        if ($picked.Count -eq 0) { return }
        & $startAsyncTask {
            Install-RgAdguardPackages -Packages $TaskParams.Pkgs -InstallAfterDownload:$true -LogCallback $logCb | Out-Null
        } @{ Pkgs = $picked }
    })
    $controls.BtnRgInstallChecked.Add_Click({
        $picked = @($state.RgPackages | Where-Object { $_.Selected })
        if ($picked.Count -eq 0 -and $controls.GridRgFiles.SelectedItem) { $picked = @($controls.GridRgFiles.SelectedItem) }
        if ($picked.Count -eq 0) { return }
        & $startAsyncTask {
            Install-RgAdguardPackages -Packages $TaskParams.Pkgs -InstallAfterDownload:$true -LogCallback $logCb | Out-Null
        } @{ Pkgs = $picked }
    })
    $controls.BtnRgSaveOffline.Add_Click({
        $picked = @($state.RgPackages | Where-Object { $_.Selected })
        if ($picked.Count -eq 0 -and $controls.GridRgFiles.SelectedItem) { $picked = @($controls.GridRgFiles.SelectedItem) }
        if ($picked.Count -eq 0) { return }
        & $startAsyncTask {
            Install-RgAdguardPackages -Packages $TaskParams.Pkgs -SaveDir $OfflineAppsDir -InstallAfterDownload:$false -LogCallback $logCb | Out-Null
        } @{ Pkgs = $picked }
    })
    $controls.BtnRgCopyLink.Add_Click({
        $row = $controls.GridRgFiles.SelectedItem
        if (-not $row) { $row = @($state.RgPackages | Where-Object { $_.IsRecommended }) | Select-Object -First 1 }
        if ($row -and $row.DownloadUrl) {
            if (& $setClipboardSafe $row.DownloadUrl) { & $writeLog "Copied direct Store CDN link for $($row.FileName)" 'OK' }
        }
    })

    # ----- search -----
    $runWsSearch = {
        $q = $controls.TxtWsSearch.Text.Trim()
        if ($q -match '(apps\.microsoft\.com|microsoft\.com/.*store|ms-windows-store://)') {
            & $openRgStoreView -PrefillUrl $q -AutoFetch
            return
        }
        $state.WsNavSuppress = $true; $controls.LstWsNav.SelectedIndex = -1; $state.WsNavSuppress = $false
        if (-not $q) { $controls.LstWsNav.SelectedIndex = 0; return }
        & $wsLoad 'search' $q
    }
    $controls.BtnWsSearch.Add_Click({ & $runWsSearch })
    $controls.TxtWsSearch.Add_KeyDown({ param($sender, $e) if ($e.Key -eq 'Return') { & $runWsSearch } })
    $controls.TxtWsSearch.Add_TextChanged({ $controls.TxtWsSearchHint.Visibility = if ($controls.TxtWsSearch.Text) { 'Collapsed' } else { 'Visible' } })
    $controls.BtnWsStore.Add_Click({
        $q = $controls.TxtWsSearch.Text.Trim()
        if (-not $q) { [System.Windows.MessageBox]::Show($state.Strings.WsStoreNeedQuery, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null; $controls.TxtWsSearch.Focus() | Out-Null; return }
        $state.WsNavSuppress = $true; $controls.LstWsNav.SelectedIndex = -1; $state.WsNavSuppress = $false
        & $wsStoreSearch $q
    })

    # ----- one app's page -----
    $wsSetDetIcon = {
        param($a)
        $controls.ImgWsDetIcon.Source = $null
        if ($a.IconUrl) { try { $controls.ImgWsDetIcon.Source = [System.Windows.Media.Imaging.BitmapImage]::new([uri]$a.IconUrl) } catch { } }
        $controls.TxtWsDetLetter.Text = $a.Letter
        $controls.WsDetLetterBox.Visibility = if ($a.IconUrl) { 'Collapsed' } else { 'Visible' }
    }
    $wsDetPin = { $ci = $controls.CmbWsDetVersion.SelectedItem; if ($ci -and $ci.Tag) { [string]$ci.Tag } else { '' } }
    $wsDetCmd = {
        if (-not $state.WsDet) { return }
        $o = $state.WsDet.PSObject.Copy()
        $o | Add-Member -NotePropertyName PinVersion -NotePropertyValue (& $wsDetPin) -Force
        $controls.TxtWsDetCmd.Text = Get-WinstallInstallLine -App $o
    }
    $wsFillVersions = {
        param($a, [string[]]$Versions)
        $controls.CmbWsDetVersion.Items.Clear()
        $latest = [System.Windows.Controls.ComboBoxItem]::new()
        $latest.Content = if ($a.Version) { $state.Strings.WsLatest -f $a.Version } else { $state.Strings.WsLatest -f '' }
        $latest.Tag = ''
        $controls.CmbWsDetVersion.Items.Add($latest) | Out-Null
        foreach ($ver in @($Versions)) { $ci = [System.Windows.Controls.ComboBoxItem]::new(); $ci.Content = $ver; $ci.Tag = $ver; $controls.CmbWsDetVersion.Items.Add($ci) | Out-Null }
        $controls.CmbWsDetVersion.SelectedIndex = 0
    }
    $wsOpenApp = {
        param($a, [string]$From = 'browse')
        if (-not $a) { return }
        $state.WsBackTo = $From
        & $wsShow 'app'
        $state.WsDet = $a
        & $wsSetDetIcon $a
        $controls.TxtWsDetName.Text = $a.Name
        $controls.TxtWsDetPublisher.Text = $a.Publisher
        $controls.TxtWsDetDesc.Text = $a.Desc
        $controls.TxtWsDetAbout.Text = $a.FullDesc
        $controls.WsDetAboutCard.Visibility = if ($a.FullDesc -and $a.FullDesc -ne $a.Desc) { 'Visible' } else { 'Collapsed' }
        $controls.TxtWsDetId.Text = $a.Id
        $controls.TxtWsDetLicense.Text = '...'
        $controls.TxtWsDetMinOs.Text = '...'
        $controls.LstWsDetTags.ItemsSource = @($a.Tags)
        $controls.BtnWsDetHome.IsEnabled = $false
        $controls.BtnWsDetSite.IsEnabled = $a.Source -ne 'msstore'
        & $wsFillVersions $a @()
        & $wsDetCmd
        & $wsSyncGlyphs
        if ($a.Source -eq 'msstore') { $controls.TxtWsDetLicense.Text = '-'; $controls.TxtWsDetMinOs.Text = '-'; return }
        & $wsFetch { param($x) Get-WinstallAppDetails -Id $x.Id } @{ Id = $a.Id } {
            param($d, $ctx)
            if (-not $state.WsDet -or $state.WsDet.Id -ne $ctx.Id) { return }
            if ($d.WsError) { $controls.TxtWsDetLicense.Text = '-'; $controls.TxtWsDetMinOs.Text = '-'; return }
            $state.WsDet = $d
            $controls.TxtWsDetName.Text = $d.Name
            $controls.TxtWsDetPublisher.Text = $d.Publisher
            if ($d.Desc) { $controls.TxtWsDetDesc.Text = $d.Desc }
            if ($d.FullDesc) { $controls.TxtWsDetAbout.Text = $d.FullDesc }
            $controls.WsDetAboutCard.Visibility = if ($controls.TxtWsDetAbout.Text -and $controls.TxtWsDetAbout.Text -ne $controls.TxtWsDetDesc.Text) { 'Visible' } else { 'Collapsed' }
            $controls.TxtWsDetLicense.Text = if ($d.License) { $d.License } else { '-' }
            $controls.TxtWsDetMinOs.Text = if ($d.MinOS) { $d.MinOS } else { '-' }
            $controls.LstWsDetTags.ItemsSource = @($d.Tags)
            $controls.BtnWsDetHome.IsEnabled = [bool]($d.Homepage -match '^https?://')
            & $wsFillVersions $d $d.Versions
            & $wsDetCmd
        } @{ Id = $a.Id }
    }
    $controls.CmbWsDetVersion.Add_SelectionChanged({ & $wsDetCmd })
    $controls.BtnWsDetAdd.Add_Click({
        $a = $state.WsDet; if (-not $a) { return }
        if (& $wsInPack $a.Id) { & $wsRemove $a.Id } else { & $wsAdd $a (& $wsDetPin) }
        & $state.WsRefreshPack
    })
    $controls.BtnWsDetInstall.Add_Click({ $a = $state.WsDet; if ($a) { & $installWs @(& $wsPackItem $a (& $wsDetPin)) } })
    $controls.BtnWsDetHome.Add_Click({ $a = $state.WsDet; if ($a -and $a.PSObject.Properties['Homepage'] -and $a.Homepage -match '^https?://') { & $openUrlInApp $a.Homepage -NewTab } })
    $controls.BtnWsDetSite.Add_Click({ $a = $state.WsDet; if ($a) { & $openUrlInApp "https://winstall.app/apps/$([uri]::EscapeDataString($a.Id))" -NewTab } })
    $controls.BtnWsDetCopy.Add_Click({ if (& $setClipboardSafe $controls.TxtWsDetCmd.Text) { & $writeLog $state.Strings.WsCopied 'OK' } })
    $controls.BtnWsBack.Add_Click({ & $wsShow $(if ($state.WsBackTo -eq 'pack') { 'pack' } else { 'browse' }) })

    # ----- one community pack's page -----
    $wsOpenPack = {
        param($p)
        if (-not $p) { return }
        $state.WsCurPack = $p
        & $wsShow 'pack'
        $controls.TxtWsPvName.Text = $p.Name
        $controls.TxtWsPvDesc.Text = $p.Desc
        $controls.TxtWsPvCount.Text = $state.Strings.WsAppsCount -f $p.AppCount
        $state.WsPackApps.Clear()
        foreach ($a in @($p.Apps)) { $state.WsPackApps.Add($a) }
        & $wsSyncGlyphs
        if ($p.Id) {
            & $wsFetch { param($x) Get-WinstallPack -Id $x.Id } @{ Id = $p.Id } {
                param($full, $ctx)
                if (-not $state.WsCurPack -or $state.WsCurPack.Id -ne $ctx.Id -or $full.WsError) { return }
                $state.WsCurPack = $full
                $controls.TxtWsPvName.Text = $full.Name
                $controls.TxtWsPvDesc.Text = $full.Desc
                $controls.TxtWsPvCount.Text = $state.Strings.WsAppsCount -f @($full.Apps).Count
                $state.WsPackApps.Clear()
                foreach ($a in @($full.Apps)) { $state.WsPackApps.Add($a) }
                & $wsSyncGlyphs
            } @{ Id = $p.Id }
        }
    }
    $controls.BtnWsPackBack.Add_Click({ & $wsShow 'browse' })
    $controls.BtnWsPvAddAll.Add_Click({ foreach ($a in @($state.WsPackApps)) { & $wsAdd $a }; & $state.WsRefreshPack })
    $controls.BtnWsPvInstall.Add_Click({ & $installWs @($state.WsPackApps) })
    $controls.BtnWsPvSite.Add_Click({ $p = $state.WsCurPack; if ($p -and $p.Id) { & $openUrlInApp "https://winstall.app/packs/$([uri]::EscapeDataString($p.Id))" -NewTab } })

    # Card clicks: the card opens its page, the small button on it adds/removes it from "My pack".
    $wsCardButton = [System.Windows.RoutedEventHandler]{
        param($sender, $e)
        $b = $e.OriginalSource
        if ($b -is [System.Windows.Controls.Button] -and $b.Tag -eq 'add' -and $b.DataContext) { & $wsToggle $b.DataContext; $e.Handled = $true }
    }
    foreach ($lb in $controls.LstWsApps, $controls.LstWsPackApps) { $lb.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, $wsCardButton) }
    $controls.LstWsApps.Add_SelectionChanged({ $it = $controls.LstWsApps.SelectedItem; if ($it) { $controls.LstWsApps.SelectedIndex = -1; & $wsOpenApp $it 'browse' } })
    $controls.LstWsPackApps.Add_SelectionChanged({ $it = $controls.LstWsPackApps.SelectedItem; if ($it) { $controls.LstWsPackApps.SelectedIndex = -1; & $wsOpenApp $it 'pack' } })
    $controls.LstWsPacks.Add_SelectionChanged({ $it = $controls.LstWsPacks.SelectedItem; if ($it) { $controls.LstWsPacks.SelectedIndex = -1; & $wsOpenPack $it } })
    $controls.LstWsPack.Add_MouseDoubleClick({ $it = $controls.LstWsPack.SelectedItem; if ($it) { & $wsOpenApp $it 'browse' } })

    # The Software page is winstall.app only (the old TechFlex catalog tab was removed in v1.9.2).
    $setAppsTab = {
        param([string]$Tab = 'winstall')
        if (-not $state.WsView.Kind) { $controls.LstWsNav.SelectedIndex = 0 }
        $controls.TxtWsSearch.Focus() | Out-Null
    }

    # ----- My pack -----
    $controls.BtnWsRemove.Add_Click({ foreach ($r in @($controls.LstWsPack.SelectedItems)) { $state.WsPack.Remove($r) | Out-Null }; & $state.WsRefreshPack })
    $controls.BtnWsClear.Add_Click({ $state.WsPack.Clear(); & $state.WsRefreshPack })
    $wsLines = { param($items) foreach ($a in @($items)) { Get-WinstallInstallLine -App $a } }
    $installWs = {
        param($items)
        $items = @($items)
        if ($items.Count -eq 0) { return }
        $vers = @{}
        foreach ($a in $items) { if ($a.PSObject.Properties['PinVersion'] -and $a.PinVersion) { $vers[$a.Id] = [string]$a.PinVersion } }
        & $startAsyncTask {
            Install-WinstallBundle -InputText $TaskParams.Text -Versions $TaskParams.Versions -OfflineDir $OfflineAppsDir -ForceOffline:$SyncState.ForceOffline -IsOnline:$SyncState.IsOnline -LogCallback $logCb | Out-Null
        } @{ Text = ((& $wsLines $items) -join "`n"); Versions = $vers }
    }
    $controls.BtnWsInstallPack.Add_Click({ & $installWs @($state.WsPack) })
    $controls.BtnWsCopyCmd.Add_Click({
        $cmd = (& $wsLines @($state.WsPack)) -join "`r`n"
        if (& $setClipboardSafe $cmd) { & $writeLog $state.Strings.WsCopied 'OK' }
    })
    $controls.BtnWsExport.Add_Click({
        $dlg = [Microsoft.Win32.SaveFileDialog]::new()
        $dlg.Filter = 'PowerShell script (*.ps1)|*.ps1|winget JSON (*.json)|*.json'
        $dlg.FileName = "techflex-pack-$(Get-Date -Format 'yyyyMMdd').ps1"
        if (-not $dlg.ShowDialog($window)) { return }
        $items = @($state.WsPack)
        if ($dlg.FileName -like '*.json') {
            # Same layout as "winget export", so "winget import -i file.json" installs it on any PC.
            $byName = @{}
            foreach ($a in $items) {
                $src = if ($a.Source -eq 'msstore') { 'msstore' } else { 'winget' }
                if (-not $byName[$src]) { $byName[$src] = @() }
                $pkg = [ordered]@{ PackageIdentifier = $a.Id }
                if ($a.PSObject.Properties['PinVersion'] -and $a.PinVersion) { $pkg.Version = $a.PinVersion }
                $byName[$src] += $pkg
            }
            $srcInfo = @{ winget = @{ Name = 'winget'; Identifier = 'Microsoft.Winget.Source_8wekyb3d8bbwe'; Argument = 'https://cdn.winget.microsoft.com/cache'; Type = 'Microsoft.PreIndexed.Package' }; msstore = @{ Name = 'msstore'; Identifier = 'StoreEdgeFD'; Argument = 'https://storeedgefd.dsx.mp.microsoft.com/v9.0'; Type = 'Microsoft.Rest' } }
            $doc = [ordered]@{ '$schema' = 'https://aka.ms/winget-packages.schema.2.0.json'; CreationDate = (Get-Date).ToString('o'); Sources = @(foreach ($k in $byName.Keys) { [ordered]@{ Packages = $byName[$k]; SourceDetails = $srcInfo[$k] } }); WinGetVersion = '1.0' }
            $text = $doc | ConvertTo-Json -Depth 6
        } else {
            $text = (@('# TechFlex Toolkit app pack (winstall style). Run in PowerShell.') + @(& $wsLines $items)) -join "`r`n"
        }
        [System.IO.File]::WriteAllText($dlg.FileName, $text, [System.Text.UTF8Encoding]::new($false))
        & $writeLog "$($state.Strings.AppsWinstallExported): $($dlg.FileName)" 'OK'
    })
    $controls.BtnWsImport.Add_Click({
        Add-Type -AssemblyName Microsoft.VisualBasic
        $raw = [Microsoft.VisualBasic.Interaction]::InputBox($state.Strings.WsImportPrompt, $state.Strings.AppsWinstallPromptTitle, '')
        if ([string]::IsNullOrWhiteSpace($raw)) { return }
        # A winstall.app pack link opens that pack's page.
        if ($raw -match 'winstall\.app/packs/([A-Za-z0-9_\-]+)') {
            & $setAppsTab 'winstall'
            & $wsOpenPack ([PSCustomObject]@{ Id = $Matches[1]; Name = ''; Desc = ''; AppCount = 0; Apps = @() })
            return
        }
        $ids = @(Resolve-WinstallPackageIds -InputText $raw)
        foreach ($id in $ids) { & $wsAdd (& $wsCardFromRow ([PSCustomObject]@{ Id = $id; Name = $id; Source = $(if ($id -match '^[A-Z0-9]{12}$') { 'msstore' } else { 'winget' }) })) }
        & $state.WsRefreshPack
        # Fill in real names and icons from winstall.app in the background.
        $wingetIds = @($ids | Where-Object { $_ -notmatch '^[A-Z0-9]{12}$' })
        if ($wingetIds.Count) {
            & $wsFetch { param($x) [PSCustomObject]@{ Apps = @(foreach ($i in $x.Ids) { try { Get-WinstallAppDetails -Id $i } catch { } }) } } @{ Ids = $wingetIds } {
                param($res, $ctx)
                foreach ($d in @($res.Apps)) {
                    for ($i = 0; $i -lt $state.WsPack.Count; $i++) {
                        $p = $state.WsPack[$i]
                        if ($p.Id -eq $d.Id -and -not $p.IconUrl) { $state.WsPack[$i] = (& $wsPackItem $d $p.PinVersion) }
                    }
                }
            }
        }
    })
    & $state.WsRefreshPack
    $controls.BtnWsUpgradeAll.Add_Click({ & $startAsyncTask { Invoke-WingetUpgradeAll -LogCallback $logCb | Out-Null } })
    $controls.BtnAppsWinstallImport.Add_Click({
        Add-Type -AssemblyName Microsoft.VisualBasic
        $rawWinstall = [Microsoft.VisualBasic.Interaction]::InputBox($state.Strings.AppsWinstallPromptMsg, $state.Strings.AppsWinstallPromptTitle, '')
        if ([string]::IsNullOrWhiteSpace($rawWinstall)) { return }
        & $startAsyncTask {
            Install-WinstallBundle -InputText $TaskParams.RawText -OfflineDir $OfflineAppsDir -ForceOffline:$SyncState.ForceOffline -IsOnline:$SyncState.IsOnline -LogCallback $logCb | Out-Null
        } @{ RawText = $rawWinstall }
    })
    $controls.BtnAppsWinstallExport.Add_Click({
        $selected = @($state.AppChecks | Where-Object { $_.IsChecked -eq $true } | ForEach-Object { $_.Tag })
        if ($selected.Count -eq 0) {
            [System.Windows.MessageBox]::Show($state.Strings.AppsNoneSelected, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null
            return
        }
        $lines = @('# Generated by TechFlex Toolkit (winstall.app compatible)')
        foreach ($app in $selected) {
            $srcFlag = if ($app.Source -eq 'msstore') { ' --source msstore' } else { '' }
            $lines += "winget install --id=$($app.WingetId) -e$srcFlag --accept-package-agreements --accept-source-agreements --silent"
        }
        $outPs1 = Join-Path $script:AppRoot ("winstall-bundle-$(Get-Date -Format 'yyyyMMdd-HHmmss').ps1")
        [System.IO.File]::WriteAllText($outPs1, ($lines -join "`r`n"), [System.Text.UTF8Encoding]::new($false))
        & $writeLog "$($state.Strings.AppsWinstallExported): $outPs1" 'OK'
    })

    # Office Events
    $getSelectedOfficeParams = {
        $vIdx = [math]::Max(0, $controls.CmbOfficeVersion.SelectedIndex)
        $ver = $state.OfficeCatalog[$vIdx]
        $eIdx = [math]::Max(0, $controls.CmbOfficeEdition.SelectedIndex)
        $ed = $ver.Editions[$eIdx]
        $lIdx = [math]::Max(0, $controls.CmbOfficeLanguage.SelectedIndex)
        $langs = if ($state.OfficeLanguageOptions -and $lIdx -lt $state.OfficeLanguageOptions.Count) {
            @($state.OfficeLanguageOptions[$lIdx].Codes)
        } else {
            switch ($lIdx) {
                0 { @('he-il') }
                1 { @('en-us') }
                default { @('he-il', 'en-us') }
            }
        }
        $arch = if ($controls.CmbOfficeArch.SelectedIndex -eq 1) { '32' } else { '64' }
        $modeIdx = $controls.CmbOfficeMode.SelectedIndex
        $mode = switch ($modeIdx) {
            1 { 'Download' }
            3 { 'DownloadInstall' }
            default { 'Configure' }
        }
        $srcPath = if ($modeIdx -ge 1) { $script:OfflineOfficeDir } else { '' }
        $rawKey = $controls.TxtOfficeProductKey.Text.Trim().ToUpperInvariant()

        $projIdx = if ($controls.CmbOfficeProject) { [math]::Max(0, $controls.CmbOfficeProject.SelectedIndex) } else { 0 }
        $visIdx  = if ($controls.CmbOfficeVisio)   { [math]::Max(0, $controls.CmbOfficeVisio.SelectedIndex) }   else { 0 }
        $projId  = if ($ver.ProjectOptions -and $projIdx -lt $ver.ProjectOptions.Count) { [string]$ver.ProjectOptions[$projIdx].ProductId } else { '' }
        $visId   = if ($ver.VisioOptions   -and $visIdx  -lt $ver.VisioOptions.Count)   { [string]$ver.VisioOptions[$visIdx].ProductId }   else { '' }
        $addonsOnly = ($controls.ChkOfficeAddonsOnly -and $controls.ChkOfficeAddonsOnly.IsChecked -eq $true)
        $proofing   = ($controls.ChkOfficeProofing   -and $controls.ChkOfficeProofing.IsChecked -eq $true)
        $silent     = ($controls.ChkOfficeSilent     -and $controls.ChkOfficeSilent.IsChecked -eq $true)
        $removeMsi  = (-not $controls.ChkOfficeRemoveMsi -or $controls.ChkOfficeRemoveMsi.IsChecked -eq $true)
        $updates    = (-not $controls.ChkOfficeUpdates   -or $controls.ChkOfficeUpdates.IsChecked -eq $true)

        return @{
            VersionId            = $ver.Id
            ProductId            = $(if ($addonsOnly) { '' } else { $ed.ProductId })
            Channel              = $ed.Channel
            Languages            = $langs
            Arch                 = $arch
            Mode                 = $mode
            SourcePath           = $srcPath
            ProductKey           = $rawKey
            ProjectProductId     = $projId
            VisioProductId       = $visId
            IncludeProofingTools = $proofing
            ExcludedAppIds       = @($state.OfficeExcludedApps)
            SilentInstall        = $silent
            RemoveMsi            = $removeMsi
            EnableUpdates        = $updates
            AddonsOnly           = $addonsOnly
        }
    }

    if ($controls.BtnOfficeCopyXml) {
        $controls.BtnOfficeCopyXml.Add_Click({
            if ($controls.TxtOfficeXmlLive.Text -and (& $setClipboardSafe $controls.TxtOfficeXmlLive.Text)) {
                & $writeLog 'Office configuration.xml copied to clipboard.' 'OK'
            }
        })
    }
    if ($controls.BtnOfficeQuickRepair) {
        $controls.BtnOfficeQuickRepair.Add_Click({ & $startAsyncTask { Invoke-OfficeRepair -RepairType 'QuickRepair' -LogCallback $logCb } })
    }
    if ($controls.BtnOfficeFullRepair) {
        $controls.BtnOfficeFullRepair.Add_Click({ & $startAsyncTask { Invoke-OfficeRepair -RepairType 'FullRepair' -LogCallback $logCb } })
    }

    $controls.BtnOfficePreviewXml.Add_Click({
        $p = & $getSelectedOfficeParams
        $xml = New-TechFlexOfficeXml -VersionId $p.VersionId -ProductId $p.ProductId -Channel $p.Channel -Architecture $p.Arch -Languages $p.Languages -ExcludedAppIds $p.ExcludedAppIds -VisioProductId $p.VisioProductId -ProjectProductId $p.ProjectProductId -IncludeProofingTools $p.IncludeProofingTools -SourcePath $p.SourcePath -ProductKey $p.ProductKey -SilentInstall $p.SilentInstall -RemoveMsi $p.RemoveMsi -EnableUpdates $p.EnableUpdates
        [System.Windows.MessageBox]::Show($xml, $state.Strings.OfficeXmlTitle, 'OK', 'Information') | Out-Null
    })

    $controls.BtnOfficeDeploy.Add_Click({
        $p = & $getSelectedOfficeParams
        if (-not $p.ProductId -and -not $p.ProjectProductId -and -not $p.VisioProductId -and -not $p.IncludeProofingTools) {
            [System.Windows.MessageBox]::Show($(if ($state.Lang -eq 'he') { 'סומן "התקן Project / Visio בלבד" אך לא נבחרו Project, Visio או כלי איות.' } else { 'Add-ons Only is checked, but neither Project, Visio, nor Proofing Tools is selected.' }), $state.Strings.AppTitle, 'OK', 'Warning') | Out-Null
            return
        }
        if ($p.ProductKey -and ($p.ProductKey -notmatch '^[A-Z0-9]{5}(-[A-Z0-9]{5}){4}$')) {
            if ([System.Windows.MessageBox]::Show("Product key '$($p.ProductKey)' does not match standard 25-character XXXXX-XXXXX-XXXXX-XXXXX-XXXXX format. Continue anyway?", $state.Strings.ConfirmTitle, 'YesNo', 'Warning') -ne 'Yes') { return }
        }
        if ($controls.CmbOfficeMode.SelectedIndex -eq 2 -and -not (Test-Path -LiteralPath (Join-Path $script:OfflineOfficeDir 'Office\Data'))) {
            & $writeLog "Offline Office package not found in $($script:OfflineOfficeDir)\Office\Data. Download it first or switch to Online mode." 'ERR'
            return
        }
        $xml = New-TechFlexOfficeXml -VersionId $p.VersionId -ProductId $p.ProductId -Channel $p.Channel -Architecture $p.Arch -Languages $p.Languages -ExcludedAppIds $p.ExcludedAppIds -VisioProductId $p.VisioProductId -ProjectProductId $p.ProjectProductId -IncludeProofingTools $p.IncludeProofingTools -SourcePath $p.SourcePath -ProductKey $p.ProductKey -SilentInstall $p.SilentInstall -RemoveMsi $p.RemoveMsi -EnableUpdates $p.EnableUpdates
        $engine = if ($p.VersionId -eq '2013') { 'ODT2013' } else { 'ODT' }
        & $startAsyncTask {
            $workDir = if ($TaskParams.Mode -eq 'Download' -or $TaskParams.SourcePath) { $OfflineOfficeDir } else { Join-Path $env:TEMP 'TechFlexOffice' }
            $officeLog = {
                param($m)
                & $logCb $m 'INFO'
            }
            if ($TaskParams.Mode -eq 'DownloadInstall') {
                & $logCb 'Downloading the selected Office package before installation.' 'INFO'
                $code = Invoke-OfficeDeployment -Engine $TaskParams.Engine -XmlContent $TaskParams.Xml -Mode Download -WorkDir $workDir -LogCallback $officeLog
                if ($code -eq 0) {
                    & $logCb 'Download finished. Starting installation from the downloaded package.' 'INFO'
                    $code = Invoke-OfficeDeployment -Engine $TaskParams.Engine -XmlContent $TaskParams.Xml -Mode Configure -WorkDir $workDir -LogCallback $officeLog
                }
            }
            else {
                $code = Invoke-OfficeDeployment -Engine $TaskParams.Engine -XmlContent $TaskParams.Xml -Mode $TaskParams.Mode -WorkDir $workDir -LogCallback $officeLog
            }
            if ($code -eq 0) { & $logCb 'Office deployment completed successfully.' 'OK' }
            elseif ($code -eq 3010) { & $logCb 'Office deployment completed (reboot required).' 'WARN' }
            else { & $logCb "Office deployment finished with exit code $code." 'WARN' }
        } @{ Engine = $engine; Xml = $xml; Mode = $p.Mode; SourcePath = $p.SourcePath }
    })

    $controls.BtnOfficeScrub.Add_Click({
        $res = [System.Windows.MessageBox]::Show($state.Strings.OfficeScrubConfirm, $state.Strings.ConfirmTitle, 'YesNo', 'Warning')
        if ($res -ne 'Yes') { return }
        & $startAsyncTask {
            Invoke-TechFlexOfficeScrub -WorkDir (Join-Path $env:TEMP 'TechFlexOffice') -LogCallback $logCb | Out-Null
        }
    })

    $controls.BtnOfficeSwitch.Add_Click({
        $s = $state.Strings
        $he = ($state.Lang -eq 'he')
        $cur = Test-OfficeInstalled
        $curText = if ($cur.Installed) { $cur.Summary } else { $(if ($he) { 'לא זוהה Office קיים' } else { 'None detected' }) }
        $pal = $state.Palette
        $dlgXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$($s.OfficeSwitchDialogTitle)" Width="520" SizeToContent="Height" WindowStartupLocation="CenterOwner" ResizeMode="NoResize"
        Background="$($pal.BgPrimary)" Foreground="$($pal.TextPrimary)"
        FlowDirection="$(if ($he) { 'RightToLeft' } else { 'LeftToRight' })" FontFamily="Segoe UI Variable Text, Segoe UI">
    <StackPanel Margin="20">
        <TextBlock Text="$($s.OfficeSwitchDialogTitle)" FontSize="18" FontWeight="SemiBold"/>
        <TextBlock Text="$($s.OfficeSwitchDialogSub)" FontSize="12" Foreground="$($pal.TextMuted)" TextWrapping="Wrap" Margin="0,4,0,12"/>
        <Border Background="$($pal.BgInput)" BorderBrush="$($pal.BorderBrushSubtle)" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="0,0,0,12">
            <StackPanel Orientation="Horizontal">
                <TextBlock Text="$($s.OfficeSwitchCurrentLbl) " FontSize="12" Foreground="$($pal.TextMuted)"/>
                <TextBlock Text="$(ConvertTo-XmlEscaped $curText)" FontSize="12" FontWeight="Bold" Foreground="#22C55E" FlowDirection="LeftToRight"/>
            </StackPanel>
        </Border>
        <TextBlock Text="$($s.OfficeSwitchTargetVerLbl)" FontSize="12" Foreground="$($pal.TextMuted)" Margin="0,0,0,4"/>
        <ComboBox x:Name="SwVer" Height="32" Margin="0,0,0,10"/>
        <TextBlock Text="$($s.OfficeSwitchTargetEdLbl)" FontSize="12" Foreground="$($pal.TextMuted)" Margin="0,0,0,4"/>
        <ComboBox x:Name="SwEd" Height="32" Margin="0,0,0,10"/>
        <Grid Margin="0,0,0,10">
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0" Margin="0,0,6,0">
                <TextBlock Text="$($s.OfficeSwitchTargetLangLbl)" FontSize="12" Foreground="$($pal.TextMuted)" Margin="0,0,0,4"/>
                <ComboBox x:Name="SwLang" Height="32"/>
            </StackPanel>
            <StackPanel Grid.Column="1" Margin="6,0,0,0">
                <TextBlock Text="$($s.OfficeSwitchTargetArchLbl)" FontSize="12" Foreground="$($pal.TextMuted)" Margin="0,0,0,4"/>
                <ComboBox x:Name="SwArch" Height="32"/>
            </StackPanel>
        </Grid>
        <Grid Margin="0,0,0,10">
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0" Margin="0,0,6,0">
                <TextBlock Text="Project" FontSize="12" Foreground="$($pal.TextMuted)" Margin="0,0,0,4"/>
                <ComboBox x:Name="SwPrj" Height="32"/>
            </StackPanel>
            <StackPanel Grid.Column="1" Margin="6,0,0,0">
                <TextBlock Text="Visio" FontSize="12" Foreground="$($pal.TextMuted)" Margin="0,0,0,4"/>
                <ComboBox x:Name="SwVis" Height="32"/>
            </StackPanel>
        </Grid>
        <TextBlock Text="$($s.OfficeProductKeyLabel)" FontSize="12" Foreground="$($pal.TextMuted)" Margin="0,0,0,4"/>
        <TextBox x:Name="SwKey" Height="32" Padding="8,5" FontFamily="Consolas" CharacterCasing="Upper" FlowDirection="LeftToRight" Margin="0,0,0,10"/>
        <CheckBox x:Name="SwClearLic" Content="$($s.OfficeSwitchClearLicLbl)" IsChecked="True" Margin="0,0,0,16"/>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
            <Button x:Name="SwCancel" Content="$($s.OfficeSwitchCancelBtn)" Padding="16,8" Margin="0,0,8,0"/>
            <Button x:Name="SwGo" Content="$($s.OfficeSwitchRunBtn)" Padding="18,8" FontWeight="Bold" Background="$($pal.AccentBrush)" Foreground="#FFFFFF" BorderThickness="0"/>
        </StackPanel>
    </StackPanel>
</Window>
"@
        $swWin = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new([xml]$dlgXaml))
        $swWin.Owner = $window
        $swVer = $swWin.FindName('SwVer'); $swEd = $swWin.FindName('SwEd')
        $swLang = $swWin.FindName('SwLang'); $swArch = $swWin.FindName('SwArch')
        $swPrj = $swWin.FindName('SwPrj'); $swVis = $swWin.FindName('SwVis')
        $swKey = $swWin.FindName('SwKey'); $swClr = $swWin.FindName('SwClearLic')
        $swGo = $swWin.FindName('SwGo'); $swCan = $swWin.FindName('SwCancel')

        foreach ($v in $state.OfficeCatalog) { $swVer.Items.Add($v.DisplayName) | Out-Null }
        foreach ($lo in $state.OfficeLanguageOptions) { $swLang.Items.Add($lo.Label) | Out-Null }
        foreach ($it in $controls.CmbOfficeArch.Items) { $swArch.Items.Add($it) | Out-Null }
        $swLang.SelectedIndex = [math]::Max(0, $controls.CmbOfficeLanguage.SelectedIndex)
        $swArch.SelectedIndex = [math]::Max(0, $controls.CmbOfficeArch.SelectedIndex)
        $swKey.Text = $controls.TxtOfficeProductKey.Text

        $fillTargetEditions = {
            $vi = [math]::Max(0, $swVer.SelectedIndex)
            $vv = $state.OfficeCatalog[$vi]
            $swEd.Items.Clear()
            foreach ($ee in $vv.Editions) { $swEd.Items.Add($ee.Name) | Out-Null }
            if ($swEd.Items.Count -gt 0) { $swEd.SelectedIndex = 0 }
            $swPrj.Items.Clear()
            foreach ($po in @($vv.ProjectOptions)) { $swPrj.Items.Add($(if ($po.ProductId -eq '') { 'None' } else { $po.Name })) | Out-Null }
            if ($swPrj.Items.Count -gt 0) { $swPrj.SelectedIndex = 0 }
            $swVis.Items.Clear()
            foreach ($vo in @($vv.VisioOptions)) { $swVis.Items.Add($(if ($vo.ProductId -eq '') { 'None' } else { $vo.Name })) | Out-Null }
            if ($swVis.Items.Count -gt 0) { $swVis.SelectedIndex = 0 }
        }
        $swVer.Add_SelectionChanged($fillTargetEditions)
        # Smart default: suggest switching to opposite common version (e.g. if 2024 installed -> M365, else -> 2021)
        $swDefIdx = if ($cur.Summary -match '2024') { 0 } elseif ($cur.Summary -match '365') { 2 } else { 0 }
        $swVer.SelectedIndex = [math]::Min($swDefIdx, $state.OfficeCatalog.Count - 1)
        & $fillTargetEditions

        $swCan.Add_Click({ $swWin.DialogResult = $false; $swWin.Close() })
        $swGo.Add_Click({ $swWin.DialogResult = $true; $swWin.Close() })
        if ($swWin.ShowDialog() -ne $true) { return }

        # Sync chosen target back to main Office dropdowns cleanly
        $controls.CmbOfficeVersion.SelectedIndex = $swVer.SelectedIndex
        if ($swEd.SelectedIndex -ge 0) { $controls.CmbOfficeEdition.SelectedIndex = $swEd.SelectedIndex }
        if ($swLang.SelectedIndex -ge 0) { $controls.CmbOfficeLanguage.SelectedIndex = $swLang.SelectedIndex }
        if ($swArch.SelectedIndex -ge 0) { $controls.CmbOfficeArch.SelectedIndex = $swArch.SelectedIndex }
        if ($swPrj.SelectedIndex -ge 0) { $controls.CmbOfficeProject.SelectedIndex = $swPrj.SelectedIndex }
        if ($swVis.SelectedIndex -ge 0) { $controls.CmbOfficeVisio.SelectedIndex = $swVis.SelectedIndex }
        $controls.TxtOfficeProductKey.Text = $swKey.Text
        $controls.ChkOfficeAddonsOnly.IsChecked = $false

        $p = & $getSelectedOfficeParams
        $p.ClearLic = ($swClr.IsChecked -eq $true)
        if ($p.ProductKey -and ($p.ProductKey -notmatch '^[A-Z0-9]{5}(-[A-Z0-9]{5}){4}$')) {
            if ([System.Windows.MessageBox]::Show("Product key '$($p.ProductKey)' does not match standard 25-character XXXXX-XXXXX-XXXXX-XXXXX-XXXXX format. Continue anyway?", $state.Strings.ConfirmTitle, 'YesNo', 'Warning') -ne 'Yes') { return }
        }
        & $startAsyncTask {
            Invoke-TechFlexOfficeSwitch `
                -VersionId $TaskParams.VersionId `
                -ProductId $TaskParams.ProductId `
                -Channel $TaskParams.Channel `
                -Architecture $TaskParams.Arch `
                -Languages $TaskParams.Languages `
                -ExcludedAppIds $TaskParams.ExcludedAppIds `
                -VisioProductId $TaskParams.VisioProductId `
                -ProjectProductId $TaskParams.ProjectProductId `
                -IncludeProofingTools $TaskParams.IncludeProofingTools `
                -SourcePath $TaskParams.SourcePath `
                -ProductKey $TaskParams.ProductKey `
                -SilentInstall:$TaskParams.SilentInstall `
                -ClearLicensingCache:$TaskParams.ClearLic `
                -WorkDir (Join-Path $env:TEMP 'TechFlexOfficeSwitch') `
                -LogCallback $logCb | Out-Null
        } $p
    })

    # Offline Repository Events
    $controls.ChkForceOffline.Add_Checked({ $state.ForceOffline = $true; & $refreshSysInfoAsync; & $writeLog 'Forced Offline Mode ENABLED.' 'WARN' })
    $controls.ChkForceOffline.Add_Unchecked({ $state.ForceOffline = $false; & $refreshSysInfoAsync; & $writeLog 'Forced Offline Mode DISABLED.' 'INFO' })
    $controls.BtnOfflineOpenFolder.Add_Click({
        if (-not (Test-Path -LiteralPath $script:OfflineAppsDir)) { New-Item -ItemType Directory -Path $script:OfflineAppsDir -Force | Out-Null }
        Start-Process explorer.exe $script:OfflineAppsDir
    })
    $controls.BtnOfflineOpenOffice.Add_Click({
        if (-not (Test-Path -LiteralPath $script:OfflineOfficeDir)) { New-Item -ItemType Directory -Path $script:OfflineOfficeDir -Force | Out-Null }
        Start-Process explorer.exe $script:OfflineOfficeDir
    })
    $controls.BtnOfflineRescan.Add_Click({ & $refreshOfflineRepo; & $buildAppCards; & $writeLog 'Offline repository rescanned.' 'OK' })

    # System Tools Events
    $controls.BtnSysRestorePt.Add_Click({
        & $startAsyncTask { Invoke-CreateRestorePoint -Description ("TechFlex Pre-Repair $(Get-Date -Format 'HH:mm')") -LogCallback $logCb | Out-Null }
    })
    $controls.BtnSysRstrui.Add_Click({
        $pal = (Get-TfxThemes)[$state.Theme].Colors
        Show-TechFlexRestoreManagerDialog -Hebrew:($state.Lang -eq 'he') -OwnerWindow $window -Palette $pal -LogCallback $writeLog
    })
    $controls.BtnSysSfc.Add_Click({ & $startAsyncTask { Invoke-SfcScan -LogCallback $logCb } })
    $controls.BtnSysDism.Add_Click({ & $startAsyncTask { Invoke-DismRestoreHealth -LogCallback $logCb } })
    $controls.BtnSysDismClean.Add_Click({ & $startAsyncTask { Invoke-DismComponentCleanup -LogCallback $logCb } })
    $controls.BtnSysWinUpdateReset.Add_Click({
        $autoRp = ($controls.ChkSysAutoRestore -and $controls.ChkSysAutoRestore.IsChecked -eq $true)
        & $startAsyncTask {
            if ($TaskParams.AutoRestore -and (Get-Command Invoke-CreateRestorePoint -ErrorAction SilentlyContinue)) {
                Invoke-CreateRestorePoint -Description 'TechFlex Pre-WindowsUpdateReset' -LogCallback $logCb | Out-Null
            }
            Invoke-ResetWindowsUpdate -LogCallback $logCb
        } @{ AutoRestore = $autoRp }
    })
    $controls.BtnSysChkdsk.Add_Click({ & $startAsyncTask { Invoke-ChkdskScan -LogCallback $logCb } })
    $controls.BtnSysClearTemp.Add_Click({ & $startAsyncTask { Invoke-ClearTempCache -LogCallback $logCb } })
    $controls.BtnSysBatteryReport.Add_Click({ & $startAsyncTask { Invoke-BatteryReport -LogCallback $logCb } })
    $controls.BtnSysUpdate.Add_Click({ Start-SysTool 'ms-settings:windowsupdate' })
    $controls.BtnSysWinUtil.Add_Click({
        if (-not $state.IsOnline -or $state.ForceOffline) {
            & $writeLog 'Chris Titus WinUtil requires an active internet connection.' 'WARN'
            return
        }
        if ($controls.ChkSysAutoRestore -and $controls.ChkSysAutoRestore.IsChecked -eq $true) {
            Invoke-CreateRestorePoint -Description 'TechFlex Pre-WinUtil' -LogCallback $writeLog | Out-Null
        }
        Start-Process -FilePath 'powershell.exe' -ArgumentList '-NoProfile -ExecutionPolicy Bypass -Command "irm https://christitus.com/win | iex"' -Verb RunAs
    })
    $controls.BtnSysDebloatAll.Add_Click({
        if ([System.Windows.MessageBox]::Show($state.Strings.DebloatConfirm, $state.Strings.ConfirmTitle, 'YesNo', 'Question') -eq 'Yes') {
            $autoRp = ($controls.ChkSysAutoRestore -and $controls.ChkSysAutoRestore.IsChecked -eq $true)
            & $startAsyncTask {
                if ($TaskParams.AutoRestore -and (Get-Command Invoke-CreateRestorePoint -ErrorAction SilentlyContinue)) {
                    Invoke-CreateRestorePoint -Description 'TechFlex Pre-SafeDebloat' -LogCallback $logCb | Out-Null
                }
                Invoke-WindowsDebloat -RemoveBloatApps $true -DisableTelemetry $true -DisableBingAndAds $true -ClassicContextAndExtensions $true -LogCallback $logCb
            } @{ AutoRestore = $autoRp }
        }
    })
    $controls.BtnSysDebloatTweaks.Add_Click({
        if ([System.Windows.MessageBox]::Show($state.Strings.DebloatConfirm, $state.Strings.ConfirmTitle, 'YesNo', 'Question') -eq 'Yes') {
            $autoRp = ($controls.ChkSysAutoRestore -and $controls.ChkSysAutoRestore.IsChecked -eq $true)
            & $startAsyncTask {
                if ($TaskParams.AutoRestore -and (Get-Command Invoke-CreateRestorePoint -ErrorAction SilentlyContinue)) {
                    Invoke-CreateRestorePoint -Description 'TechFlex Pre-PrivacyTweaks' -LogCallback $logCb | Out-Null
                }
                Invoke-WindowsDebloat -RemoveBloatApps $false -DisableTelemetry $true -DisableBingAndAds $true -ClassicContextAndExtensions $true -LogCallback $logCb
            } @{ AutoRestore = $autoRp }
        }
    })
    $controls.BtnSysTaskMgr.Add_Click({ Start-SysTool 'taskmgr.exe' })
    $controls.BtnSysDevMgmt.Add_Click({ Start-SysTool 'devmgmt.msc' })
    $controls.BtnSysServices.Add_Click({ Start-SysTool 'services.msc' })
    $controls.BtnSysDiskMgmt.Add_Click({ Start-SysTool 'diskmgmt.msc' })
    $controls.BtnSysEventVwr.Add_Click({ Start-SysTool 'eventvwr.msc' })
    $controls.BtnSysResMon.Add_Click({ Start-SysTool 'resmon.exe' })
    $controls.BtnSysPerfMon.Add_Click({ Start-SysTool 'perfmon.exe' })
    $controls.BtnSysRegedit.Add_Click({ Start-SysTool 'regedit.exe' })
    $controls.BtnSysGpedit.Add_Click({ Start-SysTool 'gpedit.msc' })
    $controls.BtnSysMsinfo.Add_Click({ Start-SysTool 'msinfo32.exe' })
    $controls.BtnSysDxdiag.Add_Click({ Start-SysTool 'dxdiag.exe' })
    $controls.BtnSysMdsched.Add_Click({ Start-SysTool 'mdsched.exe' })
    $controls.BtnSysControl.Add_Click({ Start-SysTool 'control.exe' })
    $controls.BtnSysAppWiz.Add_Click({ Start-SysTool 'appwiz.cpl' })
    $controls.BtnSysProtectCfg.Add_Click({
        $pal = (Get-TfxThemes)[$state.Theme].Colors
        Show-TechFlexRestoreManagerDialog -Hebrew:($state.Lang -eq 'he') -OwnerWindow $window -Palette $pal -LogCallback $writeLog
    })

    $refreshWuStatus = {
        $wu = Get-WindowsUpdateControlStatus
        $controls.TxtWuStatusBadge.Text = "$($wu.StatusText) | DriversBlocked=$($wu.DriversBlocked) | NoAutoReboot=$($wu.NoAutoReboot)"
    }

    $controls.BtnSysWuPause.Add_Click({ & $startAsyncTask { Set-WindowsUpdatesPaused -Days 35 -LogCallback $logCb }; & $refreshWuStatus })
    $controls.BtnSysWuResume.Add_Click({ & $startAsyncTask { Resume-WindowsUpdates -LogCallback $logCb }; & $refreshWuStatus })
    $controls.BtnSysWuBlockDrv.Add_Click({ & $startAsyncTask { Set-DriverUpdatesBlocked -Block $true -LogCallback $logCb }; & $refreshWuStatus })
    $controls.BtnSysWuAllowDrv.Add_Click({ & $startAsyncTask { Set-DriverUpdatesBlocked -Block $false -LogCallback $logCb }; & $refreshWuStatus })
    $controls.BtnSysWuNoReboot.Add_Click({ & $startAsyncTask { Set-NoAutoRebootPolicy -DisableReboot $true -LogCallback $logCb }; & $refreshWuStatus })
    $controls.BtnSysWingetUpgrade.Add_Click({ & $startAsyncTask { Invoke-WingetUpgradeAll -LogCallback $logCb } })

    $controls.BtnSysRestart.Add_Click({
        if ([System.Windows.MessageBox]::Show($state.Strings.PowerConfirmRestart, $state.Strings.PowerConfirmTitle, 'YesNo', 'Warning') -eq 'Yes') {
            Invoke-PowerAction -Action 'Restart'
        }
    })
    $controls.BtnSysShutdown.Add_Click({
        if ([System.Windows.MessageBox]::Show($state.Strings.PowerConfirmShutdown, $state.Strings.PowerConfirmTitle, 'YesNo', 'Warning') -eq 'Yes') {
            Invoke-PowerAction -Action 'Shutdown'
        }
    })
    $controls.BtnSysUefi.Add_Click({
        if ([System.Windows.MessageBox]::Show($state.Strings.PowerConfirmUefi, $state.Strings.PowerConfirmTitle, 'YesNo', 'Warning') -eq 'Yes') {
            Invoke-PowerAction -Action 'UEFI'
        }
    })
    $controls.BtnSysAdvStartup.Add_Click({
        if ([System.Windows.MessageBox]::Show($state.Strings.PowerConfirmAdvStartup, $state.Strings.PowerConfirmTitle, 'YesNo', 'Warning') -eq 'Yes') {
            Invoke-PowerAction -Action 'AdvancedStartup'
        }
    })

    # ===== IP scanner (Remote Support page) =====
    $showScanResults = {
        $s = $state.Strings
        $culture = [System.Globalization.CultureInfo]::InvariantCulture.TextInfo
        $rows = @(foreach ($r in @($state.ScanRows)) {
            $key = 'ScanKind' + $culture.ToTitleCase([string]$r.Kind)
            [pscustomobject]@{
                IP = $r.IP; Name = $r.Name; KindText = $(if ($s.$key) { $s.$key } else { $r.Kind }); Ports = $r.Ports
                MAC = $r.MAC; Ping = $r.Ping; OpenPorts = $r.OpenPorts
            }
        })
        $controls.GridScan.ItemsSource = $rows
        $controls.TxtScanSummary.Text = $s.ScanSummary -f $rows.Count
    }

    $getScanSelection = {
        $row = $controls.GridScan.SelectedItem
        if (-not $row) { [System.Windows.MessageBox]::Show($state.Strings.ScanPickRow, $state.Strings.AppTitle, 'OK', 'Information') | Out-Null }
        return $row
    }

    $scanRanges = @(Get-LocalScanRanges)
    if ($scanRanges.Count -gt 0) { $state.ScanNet = $scanRanges[0]; $controls.TxtScanRange.Text = $scanRanges[0].Range }
    $controls.BtnScanStart.Add_Click({
        $range = $controls.TxtScanRange.Text.Trim()
        try { [void](ConvertTo-IpList -Text $range) }
        catch {
            [System.Windows.MessageBox]::Show("$($state.Strings.ScanBadRange)`n`n$($_.Exception.Message)", $state.Strings.AppTitle, 'OK', 'Warning') | Out-Null
            return
        }
        $net = $state.ScanNet
        & $startAsyncTask {
            $SyncState.ScanRows = $null
            $SyncState.ScanRows = Invoke-NetworkScan -Range $TaskParams.Range -CheckPorts:$TaskParams.Ports -SelfIp $TaskParams.Self -Gateway $TaskParams.Gw -LogCallback $logCb
            $SyncState.ScanNew = $true
        } @{ Range = $range; Ports = [bool]$controls.ChkScanPorts.IsChecked; Self = "$($net.SelfIp)"; Gw = "$($net.Gateway)" }
    })
    $controls.TxtScanRange.Add_KeyDown({
        param($sender, $e)
        if ($e.Key -eq 'Return') { $controls.BtnScanStart.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Button]::ClickEvent)) }
    })
    $controls.BtnScanRdp.Add_Click({ $r = & $getScanSelection; if ($r) { Start-Process 'mstsc.exe' -ArgumentList "/v:$($r.IP)" } })
    $controls.BtnScanShare.Add_Click({ $r = & $getScanSelection; if ($r) { Start-Process 'explorer.exe' -ArgumentList "\\$($r.IP)" } })
    $controls.BtnScanWeb.Add_Click({
        $r = & $getScanSelection
        if ($r) { $scheme = if (@($r.OpenPorts) -contains 443 -and @($r.OpenPorts) -notcontains 80) { 'https' } else { 'http' }; & $openUrlInApp "${scheme}://$($r.IP)/" -NewTab }
    })
    $controls.BtnScanCopy.Add_Click({ $r = & $getScanSelection; if ($r -and (& $setClipboardSafe $r.IP)) { & $writeLog "$($state.Strings.CopiedMsg): $($r.IP)" 'OK' } })
    $controls.BtnScanExport.Add_Click({
        $rows = @($controls.GridScan.ItemsSource)
        if ($rows.Count -eq 0) { return }
        $dlg = [Microsoft.Win32.SaveFileDialog]::new()
        $dlg.Filter = 'CSV (*.csv)|*.csv'
        $dlg.FileName = "network-scan-$(Get-Date -Format 'yyyy-MM-dd_HHmm').csv"
        if ($dlg.ShowDialog()) {
            $rows | Select-Object IP, Name, KindText, Ports, MAC, Ping | Export-Csv -LiteralPath $dlg.FileName -NoTypeInformation -Encoding UTF8
            & $writeLog "Saved $($rows.Count) device(s) to $($dlg.FileName)" 'OK'
        }
    })
    $controls.GridScan.Add_MouseDoubleClick({
        $r = $controls.GridScan.SelectedItem
        if (-not $r) { return }
        $ports = @($r.OpenPorts)
        if ($ports -contains 3389) { Start-Process 'mstsc.exe' -ArgumentList "/v:$($r.IP)" }
        elseif ($ports -contains 80 -or $ports -contains 443) { & $openUrlInApp "$(if ($ports -contains 80) { 'http' } else { 'https' })://$($r.IP)/" -NewTab }
        elseif ($ports -contains 445) { Start-Process 'explorer.exe' -ArgumentList "\\$($r.IP)" }
    })

    # ===== Pro Toolbox =====
    $state.ToolboxCat = 'all'
    $state.ToolboxCatalog = @(Get-TechFlexToolboxCatalog)
    $catColors = @{ fix = '#F87171'; tweak = '#A78BFA'; net = '#38BDF8'; backup = '#34D399'; diag = '#FBBF24'; hw = '#FB923C'; feat = '#60A5FA'; cpl = '#94A3B8'; opens = '#2DD4BF'; magic = '#E879F9' }

    $runToolboxItem = {
        param($it)
        $s = $state.Strings
        $title = if ($state.Lang -eq 'he') { $it.He } else { $it.En }
        if ($it.Confirm -and [System.Windows.MessageBox]::Show("$($s.ToolboxConfirm)`n`n$title", $s.AppTitle, 'YesNo', 'Question') -ne 'Yes') { return }
        if ($it.Kind -eq 'Ui') {
            try { & $it.Script; & $writeLog $title 'OK' } catch { & $writeLog "$title - $($_.Exception.Message)" 'ERR' }
            return
        }
        $params = @{}
        if ($it.PickFolder) {
            $fbd = [System.Windows.Forms.FolderBrowserDialog]::new()
            if ($fbd.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $params.Folder = $fbd.SelectedPath
        }
        & $writeLog "== $title ==" 'INFO'
        & $startAsyncTask $it.Script $params
    }

    $refreshToolbox = {
        $bc = [System.Windows.Media.BrushConverter]::new()
        $isHe = ($state.Lang -eq 'he')
        $light = [bool]$state.ThemeIsLight
        $all = $state.ToolboxCatalog
        $tbGlyphs = @{ 'all'=0xE71D; 'fix'=0xE90F; 'tweak'=0xEC50; 'net'=0xE968; 'backup'=0xE74E; 'diag'=0xE9D9; 'hw'=0xE7F4; 'feat'=0xE7B8; 'cpl'=0xE713; 'opens'=0xE8A7; 'magic'=0xE734 }
        $cats = @([PSCustomObject]@{ Id = 'all'; En = 'All'; He = 'הכל' }) + @(Get-TechFlexToolboxCategories)
        $controls.PanelToolboxCats.Children.Clear()
        foreach ($c in $cats) {
            $isAct = ($state.ToolboxCat -eq $c.Id)
            $n = if ($c.Id -eq 'all') { $all.Count } else { @($all | Where-Object { $_.Cat -eq $c.Id }).Count }
            $pill = [System.Windows.Controls.Button]::new()
            $pill.Style = $window.FindResource('FluentButton')
            $pillSp = [System.Windows.Controls.StackPanel]::new()
            $pillSp.Orientation = 'Horizontal'
            $pillIco = [System.Windows.Controls.TextBlock]::new()
            $pillIco.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe MDL2 Assets')
            $pillIco.Text = [string][char]$(if ($tbGlyphs.ContainsKey($c.Id)) { $tbGlyphs[$c.Id] } else { 0xE71D })
            $pillIco.FontSize = 12; $pillIco.VerticalAlignment = 'Center'; $pillIco.Margin = [System.Windows.Thickness]::new(0, 0, 5, 0)
            $pillName = [System.Windows.Controls.TextBlock]::new()
            $pillName.Text = if ($isHe) { ConvertTo-TfxBidiSafe $c.He } else { $c.En }
            $pillNum = [System.Windows.Controls.TextBlock]::new()
            $pillNum.Text = "$n"
            $pillNum.Opacity = 0.7
            $pillNum.Margin = [System.Windows.Thickness]::new(7, 0, 0, 0)
            $pillSp.Children.Add($pillIco) | Out-Null
            $pillSp.Children.Add($pillName) | Out-Null
            $pillSp.Children.Add($pillNum) | Out-Null
            $pill.Content = $pillSp
            $pill.Padding = [System.Windows.Thickness]::new(11, 4, 11, 4)
            $pill.Margin = [System.Windows.Thickness]::new(0, 0, 6, 6)
            $pill.FontSize = 11.5
            $pill.FontWeight = if ($isAct) { 'Bold' } else { 'SemiBold' }
            $pill.Foreground = $bc.ConvertFromString($(if ($isAct) { $state.Palette.AccentOnText } else { $state.Palette.NavText }))
            $pill.Background = $bc.ConvertFromString($(if ($isAct) { $state.Palette.AccentStrong } else { $state.Palette.PillBg }))
            $pill.BorderBrush = $bc.ConvertFromString($(if ($isAct) { $state.Palette.AccentStrong } elseif ($catColors.ContainsKey($c.Id)) { $catColors[$c.Id] } else { $state.Palette.BorderBrushSubtle }))
            $pill.BorderThickness = [System.Windows.Thickness]::new(1)
            $pill.Cursor = [System.Windows.Input.Cursors]::Hand
            $pill.Tag = $c.Id
            $pill.Add_Click({ param($sender, $e) $state.ToolboxCat = [string]$sender.Tag; & $refreshToolbox })
            $controls.PanelToolboxCats.Children.Add($pill) | Out-Null
        }

        $q = if ($controls.TxtToolboxSearch.Text) { $controls.TxtToolboxSearch.Text.Trim().ToLowerInvariant() } else { '' }
        $toolboxCategoryNames = @{}
        foreach ($category in $cats) { $toolboxCategoryNames[[string]$category.Id] = "$($category.En) $($category.He) $($category.Id)" }
        $filtered = @($all | Where-Object {
            ($state.ToolboxCat -eq 'all' -or $_.Cat -eq $state.ToolboxCat) -and
            (-not $q -or (("$($_.Id) $($_.Cat) $($toolboxCategoryNames[[string]$_.Cat]) $($_.En) $($_.He) $($_.DescEn) $($_.DescHe)".ToLowerInvariant() -replace '[\s\-]', '').Contains(($q -replace '[\s\-]', ''))))
        })
        $controls.TxtToolboxCount.Text = "$([char]0x200E)$($filtered.Count) / $($all.Count)"   # LRM: a Hebrew window would show "276 / 5"
        $controls.PanelToolboxCards.Children.Clear()
        $cardBg = $bc.ConvertFromString($($state.Palette.CardBg))
        $cardBd = $bc.ConvertFromString($($state.Palette.BorderBrushSubtle))
        $txtPri = $bc.ConvertFromString($($state.Palette.TextPrimary))
        $txtMut = $bc.ConvertFromString($($state.Palette.TextMuted))
        foreach ($it in $filtered) {
            $accentHex = if ($catColors.ContainsKey([string]$it.Cat)) { $catColors[[string]$it.Cat] } else { $state.Palette.AccentStrong }
            $accent = $bc.ConvertFromString([string]$accentHex)
            $btn = [System.Windows.Controls.Button]::new()
            $btn.Style = $window.FindResource('FluentButton')
            $btn.Background = $cardBg
            $btn.BorderBrush = $cardBd
            $btn.Width = 262
            $btn.MinHeight = 74
            $btn.Margin = [System.Windows.Thickness]::new(0, 0, 10, 10)
            $btn.Padding = [System.Windows.Thickness]::new(0)
            $btn.HorizontalContentAlignment = 'Stretch'
            $btn.VerticalContentAlignment = 'Stretch'
            $btn.Tag = $it
            $btn.ToolTip = if ($isHe) { $it.DescHe } else { $it.DescEn }

            $g = [System.Windows.Controls.Grid]::new()
            $c0 = [System.Windows.Controls.ColumnDefinition]::new(); $c0.Width = [System.Windows.GridLength]::new(4)
            $c1 = [System.Windows.Controls.ColumnDefinition]::new(); $c1.Width = [System.Windows.GridLength]::new(1, 'Star')
            $g.ColumnDefinitions.Add($c0); $g.ColumnDefinitions.Add($c1)
            $stripe = [System.Windows.Controls.Border]::new()
            $stripe.Background = $accent
            $stripe.CornerRadius = [System.Windows.CornerRadius]::new(3)
            $stripe.Margin = [System.Windows.Thickness]::new(0, 8, 0, 8)
            $sp = [System.Windows.Controls.StackPanel]::new()
            $sp.Margin = [System.Windows.Thickness]::new(10, 8, 10, 8)
            [System.Windows.Controls.Grid]::SetColumn($sp, 1)
            $t1 = [System.Windows.Controls.TextBlock]::new()
            $t1.Text = if ($isHe) { ConvertTo-TfxBidiSafe $it.He } else { $it.En }
            $t1.FontSize = 13; $t1.FontWeight = 'Bold'; $t1.Foreground = $txtPri; $t1.TextTrimming = 'CharacterEllipsis'
            $t2 = [System.Windows.Controls.TextBlock]::new()
            $t2.Text = if ($isHe) { ConvertTo-TfxBidiSafe $it.DescHe } else { $it.DescEn }
            $t2.FontSize = 11; $t2.FontWeight = 'Normal'; $t2.Foreground = $txtMut; $t2.TextWrapping = 'Wrap'; $t2.Margin = [System.Windows.Thickness]::new(0, 3, 0, 0)
            $sp.Children.Add($t1) | Out-Null
            $sp.Children.Add($t2) | Out-Null
            if ($it.Confirm) {
                $warn = [System.Windows.Controls.TextBlock]::new()
                $warn.Text = $state.Strings.ToolboxNeedsConfirm
                $warn.FontSize = 10; $warn.FontWeight = 'SemiBold'; $warn.Foreground = $bc.ConvertFromString($(if ($light) { '#B45309' } else { '#FBBF24' })); $warn.Margin = [System.Windows.Thickness]::new(0, 3, 0, 0)
                $sp.Children.Add($warn) | Out-Null
            }
            $g.Children.Add($stripe) | Out-Null
            $g.Children.Add($sp) | Out-Null
            $btn.Content = $g
            $btn.Add_Click({ param($sender, $e) & $runToolboxItem $sender.Tag })
            $controls.PanelToolboxCards.Children.Add($btn) | Out-Null
        }
    }
    $controls.NavBtnToolbox.Add_Click({
        try { & $setNavHighlight 12; & $refreshToolbox }
        catch { & $writeLog "Pro Toolbox failed to open: $($_.Exception.Message)" 'ERR'; [System.Windows.MessageBox]::Show($_.Exception.Message, $state.Strings.AppTitle, 'OK', 'Error') | Out-Null }
    })
    $controls.TxtToolboxSearch.Add_TextChanged({
        try { & $refreshToolbox }
        catch { & $writeLog "Pro Toolbox refresh failed: $($_.Exception.Message)" 'ERR' }
    })

    # ===== Open Source Guide =====
    $state.OssCat = 'all'
    $ossOpen = { param($sender, $e) try { Start-Process ([string]$sender.Tag) } catch { & $writeLog "$($sender.Tag) - $($_.Exception.Message)" 'ERR' } }
    $ossInstall = {
        param($sender, $e)
        $app = $sender.Tag
        if ([System.Windows.MessageBox]::Show(($state.Strings.OssInstallConfirm -f $app.Name), $state.Strings.AppTitle, 'YesNo', 'Question') -ne 'Yes') { return }
        & $startAsyncTask {
            Install-WinstallBundle -InputText $TaskParams.Text -OfflineDir $OfflineAppsDir -ForceOffline:$SyncState.ForceOffline -IsOnline:$SyncState.IsOnline -LogCallback $logCb | Out-Null
        } @{ Text = (Get-WinstallInstallLine -App ([PSCustomObject]@{ Id = $app.Id; Source = 'winget' })) }
    }
    $ossText = {
        param([string]$Text, [double]$Size, [string]$Color, [string]$Weight = 'Normal', [double]$Top = 0)
        $tb = [System.Windows.Controls.TextBlock]::new()
        # An LRM before "7-Zip" keeps the digit in front of the name on a right-to-left line.
        $tb.Text = if ($state.Lang -eq 'he') { (ConvertTo-TfxBidiSafe $Text) -replace '7-Zip', "$([char]0x200E)7-Zip" } else { $Text }
        $tb.FontSize = $Size; $tb.FontWeight = $Weight; $tb.TextWrapping = 'Wrap'
        $tb.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($Color)
        $tb.Margin = [System.Windows.Thickness]::new(0, $Top, 0, 0)
        $tb
    }
    $ossButton = {
        param([string]$Text, $Tag, [scriptblock]$OnClick, [string]$Tip, [switch]$Main)
        $bc = [System.Windows.Media.BrushConverter]::new()
        $b = [System.Windows.Controls.Button]::new()
        $b.Style = $window.FindResource('FluentButton')
        $b.Content = $Text; $b.Tag = $Tag; $b.FontSize = 11.5
        if ($Tip) { $b.ToolTip = $Tip }
        $b.Padding = [System.Windows.Thickness]::new(10, 4, 10, 4)
        $b.Margin = [System.Windows.Thickness]::new(0, 0, 6, 6)
        $b.Background = $bc.ConvertFromString($(if ($Main) { $state.Palette.AccentStrong } else { $state.Palette.PillBg }))
        $b.Foreground = $bc.ConvertFromString($(if ($Main) { $state.Palette.AccentOnText } else { $state.Palette.TextPrimary }))
        $b.BorderBrush = $bc.ConvertFromString($(if ($Main) { $state.Palette.AccentStrong } else { $state.Palette.BorderBrushSubtle }))
        $b.Add_Click($OnClick)
        $b
    }
    $refreshOss = {
        $bc = [System.Windows.Media.BrushConverter]::new()
        $s = $state.Strings; $p = $state.Palette
        $isHe = ($state.Lang -eq 'he')
        $all = @(Get-TfxOssGuide)
        $colors = @{}
        $ossGlyphs = @{ 'all'=0xE71D; 'daily'=0xE734; 'office'=0xE8A5; 'media'=0xE768; 'design'=0xEB9F; 'security'=0xEA18; 'files'=0xE8B7; 'system'=0xEDA2; 'net'=0xE968; 'dev'=0xE943 }
        $controls.PanelOssCats.Children.Clear()
        foreach ($c in @([PSCustomObject]@{ Id = 'all'; En = 'All'; He = 'הכל'; Color = $p.BorderBrushSubtle }) + @(Get-TfxOssGuideCategories)) {
            $colors[$c.Id] = $c.Color
            $isAct = ($state.OssCat -eq $c.Id)
            $n = if ($c.Id -eq 'all') { $all.Count } else { @($all | Where-Object { $_.Cat -eq $c.Id }).Count }
            $pill = & $ossButton "$(if ($isHe) { $c.He } else { $c.En })  $n" $c.Id { param($sender, $e) $state.OssCat = [string]$sender.Tag; & $refreshOss } -Main:$isAct
            $gSp = [System.Windows.Controls.StackPanel]::new(); $gSp.Orientation = 'Horizontal'; $gSp.VerticalAlignment = 'Center'
            $gIco = [System.Windows.Controls.TextBlock]::new(); $gIco.FontFamily = [System.Windows.Media.FontFamily]::new('Segoe MDL2 Assets'); $gIco.Text = [string][char]$(if ($ossGlyphs.ContainsKey($c.Id)) { $ossGlyphs[$c.Id] } else { 0xE71D }); $gIco.FontSize = 12; $gIco.VerticalAlignment = 'Center'; $gIco.Margin = [System.Windows.Thickness]::new(0, 0, 5, 0)
            $gLbl = [System.Windows.Controls.TextBlock]::new(); $gLbl.Text = [string]$pill.Content; $gLbl.VerticalAlignment = 'Center'
            [void]$gSp.Children.Add($gIco); [void]$gSp.Children.Add($gLbl); $pill.Content = $gSp
            if (-not $isAct) { $pill.BorderBrush = $bc.ConvertFromString($c.Color) }
            $controls.PanelOssCats.Children.Add($pill) | Out-Null
        }
        $found = @(Find-TfxOssGuide -Query $controls.TxtOssSearch.Text -Category $state.OssCat)
        $controls.TxtOssCount.Text = "$([char]0x200E)$($found.Count) / $($all.Count)"
        $controls.PanelOssCards.Children.Clear()
        if ($found.Count -eq 0) { $controls.PanelOssCards.Children.Add((& $ossText $s.OssNoResults 13 $p.TextMuted)) | Out-Null }
        foreach ($a in $found) {
            $card = [System.Windows.Controls.Border]::new()
            $card.Width = 376; $card.CornerRadius = [System.Windows.CornerRadius]::new(10)
            $card.Margin = [System.Windows.Thickness]::new(0, 0, 12, 12)
            $card.Padding = [System.Windows.Thickness]::new(14, 12, 14, 8)
            $card.Background = $bc.ConvertFromString($p.CardBg)
            $card.BorderBrush = $bc.ConvertFromString($p.BorderBrushSubtle); $card.BorderThickness = [System.Windows.Thickness]::new(1)
            $dock = [System.Windows.Controls.DockPanel]::new()

            $row = [System.Windows.Controls.WrapPanel]::new(); $row.Margin = [System.Windows.Thickness]::new(0, 10, 0, 0)
            [System.Windows.Controls.DockPanel]::SetDock($row, 'Bottom')
            if ($a.Download) { $row.Children.Add((& $ossButton $s.OssDownload $a.Download $ossOpen $s.OssDownloadTip -Main)) | Out-Null }
            else { $row.Children.Add((& $ossButton $s.OssInstall $a $ossInstall "winget: $($a.Id)" -Main)) | Out-Null }
            if ($isHe -and $a.GuideHe) { $row.Children.Add((& $ossButton $s.OssGuideHe $a.GuideHe $ossOpen $a.NoteHe)) | Out-Null }
            $row.Children.Add((& $ossButton $s.OssGuide $a.Guide $ossOpen $a.Guide)) | Out-Null
            $row.Children.Add((& $ossButton $s.OssVideos (Get-TfxOssVideoUrl -Name $a.Name -Lang $state.Lang) $ossOpen $s.OssVideosTip)) | Out-Null
            $row.Children.Add((& $ossButton $s.OssSite $a.Site $ossOpen $a.Site)) | Out-Null
            $dock.Children.Add($row) | Out-Null

            $sp = [System.Windows.Controls.StackPanel]::new()
            $sp.Children.Add((& $ossText $a.Name 15 $p.TextPrimary 'Bold')) | Out-Null
            $stripe = [System.Windows.Controls.Border]::new()
            $stripe.Height = 3; $stripe.Width = 36; $stripe.HorizontalAlignment = 'Left'; $stripe.CornerRadius = [System.Windows.CornerRadius]::new(1.5)
            $stripe.Background = $bc.ConvertFromString($colors[$a.Cat]); $stripe.Margin = [System.Windows.Thickness]::new(0, 5, 0, 0)
            $sp.Children.Add($stripe) | Out-Null
            $sp.Children.Add((& $ossText $(if ($isHe) { $a.He } else { $a.En }) 12.5 $p.TextPrimary 'Normal' 7)) | Out-Null
            $sp.Children.Add((& $ossText $s.OssSteps 12 $p.TextMuted 'SemiBold' 9)) | Out-Null
            $n = 1
            foreach ($step in $(if ($isHe) { $a.StepsHe } else { $a.StepsEn })) { $sp.Children.Add((& $ossText "$n. $step" 12 $p.TextPrimary 'Normal' 3)) | Out-Null; $n++ }
            $sp.Children.Add((& $ossText ($s.OssLicense -f $a.License) 11 $p.TextMuted 'Normal' 8)) | Out-Null
            $dock.Children.Add($sp) | Out-Null
            $card.Child = $dock
            $controls.PanelOssCards.Children.Add($card) | Out-Null
        }
    }
    $controls.NavBtnOss.Add_Click({ & $setNavHighlight 15; & $refreshOss })
    $controls.TxtOssSearch.Add_TextChanged({ & $refreshOss })

    # ===== PI AGENT PAGE: OpenRouter (API key) + Claude Code / Codex / Gemini CLI when logged in =====
    $piCfg = Get-PiAgentConfig
    $state.Pi = @{
        Providers = @([PSCustomObject]@{ Id = 'openrouter'; Name = 'OpenRouter'; Path = $null; Available = $true; Note = '' })
        Scanned = $false; History = [System.Collections.Generic.List[object]]::new(); Busy = $false; Loading = $false
        Models = @(); Cfg = $piCfg; OrModel = $(if ($piCfg.Model) { $piCfg.Model } else { $script:PiAgentDefaultModel }); Suppress = $false; Opened = $false
    }
    $controls.TxtPiKey.Password = $piCfg.ApiKey

    # Runs Work in a background runspace (with piagent.ps1 loaded) and hands its hashtable result to OnDone on the UI thread.
    $piBg = {
        param([scriptblock]$Work, [hashtable]$WorkArgs, [scriptblock]$OnDone)
        $bg = [powershell]::Create()
        $bg.AddScript({
            param($m, $work, $a)
            . (Join-Path $m 'piagent.ps1')
            try { . (Join-Path $m 'pro.ps1') } catch { }
            try { & ([scriptblock]::Create($work)) $a } catch { @{ PiError = $_.Exception.Message } }
        }).AddArgument($script:ModulesDir).AddArgument($Work.ToString()).AddArgument($WorkArgs) | Out-Null
        $t = [System.Windows.Threading.DispatcherTimer]::new()
        $t.Interval = [TimeSpan]::FromMilliseconds(150)
        $t.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke(); OnDone = $OnDone }
        $t.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.Handle.IsCompleted) { return }
            $sender.Stop()
            $res = $null
            try { $res = @($tg.PS.EndInvoke($tg.Handle)) | Select-Object -Last 1 } catch { $res = @{ PiError = $_.Exception.Message } }
            $tg.PS.Dispose()
            if ($null -eq $res) { $res = @{ PiError = 'no data' } }
            try { & $tg.OnDone $res } catch { & $writeLog "Pi Agent: $($_.Exception.Message)" 'ERR' }
        })
        $t.Start()
    }

    $piProvider = { if ($controls.CmbPiProvider.SelectedItem) { [string]$controls.CmbPiProvider.SelectedItem.Tag } else { 'openrouter' } }

    $piRenderStatus = {
        $s = $state.Strings
        if (-not $state.Pi.Scanned) { $controls.TxtPiDetect.Text = $s.PiDetecting; return }
        $parts = [System.Collections.Generic.List[string]]::new()
        $or = $state.Pi.Providers | Where-Object { $_.Id -eq 'openrouter' } | Select-Object -First 1
        $parts.Add($(if ($or -and $or.Path) { "pi: $([char]0x2713) $($s.PiStPiFound)" } else { "pi: $([char]0x2717) $($s.PiStPiMissing)" }))
        foreach ($n in @(@{ Id = 'claude'; Name = 'Claude Code' }, @{ Id = 'codex'; Name = 'Codex' }, @{ Id = 'gemini'; Name = 'Gemini CLI' })) {
            $p = $state.Pi.Providers | Where-Object { $_.Id -eq $n.Id } | Select-Object -First 1
            $txt = if (-not $p) { "$([char]0x2717) $($s.PiStNotInstalled)" } elseif ($p.Available) { "$([char]0x2713) $($s.PiStLoggedIn)" } else { "$([char]0x2022) $($s.PiStNotLoggedIn)" }
            $parts.Add("$($n.Name): $txt")
        }
        $controls.TxtPiDetect.Text = $parts -join '    |    '
    }

    $piOnProviderChanged = {
        $s = $state.Strings
        $id = & $piProvider
        $isOr = $id -eq 'openrouter'
        $controls.PanelPiKey.Visibility = if ($isOr) { 'Visible' } else { 'Collapsed' }
        $controls.BtnPiLoadModels.Visibility = if ($isOr) { 'Visible' } else { 'Collapsed' }
        $state.Pi.Suppress = $true
        $controls.CmbPiModels.Items.Clear()
        if ($isOr) {
            $controls.TxtPiModel.Text = $state.Pi.OrModel
            foreach ($m in $state.Pi.Models) {
                $ci = [System.Windows.Controls.ComboBoxItem]::new(); $ci.Content = $m.Id; $ci.Tag = $m.Id; $ci.ToolTip = $m.Name
                $controls.CmbPiModels.Items.Add($ci) | Out-Null
                if ($m.Id -eq $state.Pi.OrModel) { $controls.CmbPiModels.SelectedItem = $ci }
            }
        }
        else {
            $controls.TxtPiModel.Text = ''
            foreach ($m in (Get-PiAgentCliModels -Provider $id)) {
                $ci = [System.Windows.Controls.ComboBoxItem]::new(); $ci.Content = $(if ($m) { $m } else { $s.PiModelDefault }); $ci.Tag = $m
                $controls.CmbPiModels.Items.Add($ci) | Out-Null
            }
            $controls.CmbPiModels.SelectedIndex = 0
        }
        $state.Pi.Suppress = $false
        $orP = $state.Pi.Providers | Where-Object { $_.Id -eq 'openrouter' } | Select-Object -First 1
        $controls.BtnPiTerminal.IsEnabled = (-not $isOr) -or [bool]($orP -and $orP.Path)
        $controls.BtnPiTerminal.ToolTip = if ($isOr -and -not ($orP -and $orP.Path)) { $s.PiNoPi } else { $s.PiTerminalHint }
    }

    $piRenderProviders = {
        $s = $state.Strings
        $cur = if ($controls.CmbPiProvider.SelectedItem) { [string]$controls.CmbPiProvider.SelectedItem.Tag } else { $state.Pi.Cfg.Provider }
        $state.Pi.Suppress = $true
        $controls.CmbPiProvider.Items.Clear()
        foreach ($p in $state.Pi.Providers) {
            if (-not $p.Available) { continue }
            $ci = [System.Windows.Controls.ComboBoxItem]::new()
            $ci.Content = if ($p.Id -eq 'openrouter') { $s.PiProvOpenRouter } elseif ($p.Id -eq 'local') { "$($p.Name) - $($p.Note)" } else { "$($p.Name) ($($s.PiStLoggedIn))" }
            $ci.Tag = $p.Id
            $controls.CmbPiProvider.Items.Add($ci) | Out-Null
            if ($p.Id -eq $cur) { $controls.CmbPiProvider.SelectedItem = $ci }
        }
        if (-not $controls.CmbPiProvider.SelectedItem -and $controls.CmbPiProvider.Items.Count -gt 0) { $controls.CmbPiProvider.SelectedIndex = 0 }
        $state.Pi.Suppress = $false
        & $piRenderStatus
        & $piOnProviderChanged
    }

    $piDetect = {
        $state.Pi.Scanned = $false
        & $piRenderStatus
        $controls.BtnPiRedetect.IsEnabled = $false
        & $piBg { param($a) @{ Providers = @(Get-PiAgentProviders) } } @{} {
            param($res)
            $controls.BtnPiRedetect.IsEnabled = $true
            if ($res.PiError) { $controls.TxtPiDetect.Text = "$($state.Strings.PiError): $($res.PiError)"; return }
            $state.Pi.Providers = @($res.Providers)
            $state.Pi.Scanned = $true
            & $piRenderProviders
            $names = @($state.Pi.Providers | Where-Object { $_.Available } | ForEach-Object { $_.Name }) -join ', '
            & $writeLog "Pi Agent: available providers: $names" 'INFO'
        }
    }

    $piLoadModels = {
        if ($state.Pi.Loading) { return }
        $state.Pi.Loading = $true
        $controls.BtnPiLoadModels.IsEnabled = $false
        $controls.BtnPiLoadModels.Content = $state.Strings.PiLoading
        & $piBg { param($a) @{ Models = @(Get-OpenRouterModels -ApiKey $a.Key) } } @{ Key = $controls.TxtPiKey.Password } {
            param($res)
            $s = $state.Strings
            $state.Pi.Loading = $false
            $controls.BtnPiLoadModels.IsEnabled = $true
            $controls.BtnPiLoadModels.Content = $s.PiLoadModels
            if ($res.PiError) { & $writeLog "$($s.PiModelsFailed) $($res.PiError)" 'ERR'; return }
            $all = @($res.Models)
            # DeepSeek first (newest first), then everything else newest first
            $state.Pi.Models = @($all | Where-Object { $_.Id -match 'deepseek' }) + @($all | Where-Object { $_.Id -notmatch 'deepseek' })
            $def = Select-PiAgentDefaultModel -Models $all
            if (-not $state.Pi.OrModel -or $state.Pi.OrModel -eq $script:PiAgentDefaultModel) { $state.Pi.OrModel = $def }
            & $writeLog ($s.PiModelsLoaded -f $all.Count, $def) 'OK'
            if ((& $piProvider) -eq 'openrouter') { & $piOnProviderChanged }
        }
    }

    $piAppend = {
        param([string]$Who, [string]$Text)
        $nl = [Environment]::NewLine
        $tb = $controls.TxtPiChat
        if ($tb.Text.Length -gt 0) { $tb.AppendText($nl + $nl) }
        $tb.AppendText($(if ($Text) { $Who + $nl + ($Text -replace '\r?\n', $nl) } else { $Who }))
        $tb.ScrollToEnd()
    }

    # Pi may ask for read-only checks ("RUN: network, ping"): TechFlex runs them, shows what it checked and sends
    # the results back, up to 3 rounds, then Pi answers. Round 9 = "no more checks, answer now".
    $piClean = { param([string]$t) (($t -replace '\*\*', '') -replace '(?m)^#{1,6}\s*', '').Trim() }
    $piDone = {
        $state.Pi.Busy = $false
        $controls.BtnPiSend.IsEnabled = $true
        $controls.BtnPiSend.Content = $state.Strings.PiSend
    }
    $piAsk = {
        param([string]$Prompt, [int]$Round)
        # The callbacks below run later from the dispatcher, so the turn's prompt and round live in $state.
        $state.Pi.TurnPrompt = $Prompt
        $state.Pi.TurnRound = $Round
        $wargs = @{ Provider = $state.Pi.TurnProvider; Model = $state.Pi.TurnModel; Key = $state.Pi.TurnKey; History = @($state.Pi.History.ToArray()); Prompt = $Prompt; Lang = $state.Lang }
        & $piBg { param($a) @{ Reply = (Invoke-PiAgentChat -Provider $a.Provider -Model $a.Model -ApiKey $a.Key -History $a.History -Prompt $a.Prompt -Lang $a.Lang) } } $wargs {
            param($res)
            $s = $state.Strings
            if ($res.PiError) {
                & $piDone
                $msg = if ($res.PiError -eq 'NO_KEY') { $s.PiNeedKey } elseif ($res.PiError -match 'User not found|No auth credentials|Invalid API key|\(401\)') { "$($s.PiBadKey) ($($res.PiError))" } else { [string]$res.PiError }
                & $piAppend "$([char]0x26A0) $($s.PiError):" $msg
                & $writeLog "Pi Agent: $msg" 'ERR'
                return
            }
            $r = $res.Reply
            $text = [string]$r.Text
            $Round = [int]$state.Pi.TurnRound
            $state.Pi.History.Add(@{ role = 'user'; content = [string]$state.Pi.TurnPrompt })
            $state.Pi.History.Add(@{ role = 'assistant'; content = $text })
            $ids = @(Get-PiAgentCheckRequest -Text $text)
            $rest = & $piClean ($text -replace '(?im)^\s*[`*]*RUN\s*:.*$', '')
            if ($ids.Count -gt 0 -and $Round -lt 3) {
                if ($rest) { & $piAppend "Pi $([char]0x00B7) $($r.Model):" $rest }
                $names = @($ids | ForEach-Object { $n = $s."PiCk_$_"; if ($n) { $n } else { $_ } }) -join ', '
                & $piAppend "$([char]0x2315) $($s.PiChecking -f $names)" ''
                $controls.BtnPiSend.Content = $s.PiCheckingBtn
                & $writeLog "Pi Agent: $($s.PiChecking -f $names)" 'INFO'
                & $piBg { param($a) @{ Out = (Invoke-PiAgentChecks -Ids $a.Ids) } } @{ Ids = $ids } {
                    param($res2)
                    $out = if ($res2.PiError) { "The checks failed: $($res2.PiError)" } else { [string]$res2.Out }
                    foreach ($line in ($out -split "`r?`n" | Where-Object { $_.Trim() })) { & $writeLog "  $line" 'INFO' }
                    $next = [int]$state.Pi.TurnRound + 1
                    $p = "Results of the checks you asked for:`n$out"
                    if ($next -ge 3) { $p += "`n`nNo more checks can be run now: answer with what you have." }
                    $controls.BtnPiSend.Content = $state.Strings.PiThinking
                    & $piAsk $p $next
                }
                return
            }
            if ($ids.Count -gt 0 -and $Round -lt 9 -and -not $rest) {
                & $piAsk 'No more checks can be run now: answer with what you have.' 9
                return
            }
            & $piDone
            & $piAppend "Pi $([char]0x00B7) $($r.Model):" $(if ($rest) { $rest } else { & $piClean $text })
        }
    }

    $piSend = {
        if ($state.Pi.Busy) { return }
        $prompt = $controls.TxtPiPrompt.Text.Trim()
        if (-not $prompt) { return }
        $s = $state.Strings
        $prov = & $piProvider
        $key = $controls.TxtPiKey.Password
        if ($prov -eq 'openrouter' -and [string]::IsNullOrWhiteSpace($key)) {
            [System.Windows.MessageBox]::Show($s.PiNeedKey, $s.AppTitle, 'OK', 'Information') | Out-Null
            $controls.TxtPiKey.Focus() | Out-Null
            return
        }
        $state.Pi.Busy = $true
        $state.Pi.TurnProvider = $prov
        $state.Pi.TurnModel = $controls.TxtPiModel.Text.Trim()
        $state.Pi.TurnKey = $key
        $controls.BtnPiSend.IsEnabled = $false
        $controls.BtnPiSend.Content = $s.PiThinking
        $controls.TxtPiPrompt.Text = ''
        & $piAppend "$($s.PiYou):" $prompt
        & $piAsk $prompt 0
    }

    $piSaveCfg = { Save-PiAgentConfig -Provider (& $piProvider) -Model $state.Pi.OrModel -ApiKey $controls.TxtPiKey.Password -RememberKey ([bool]$controls.ChkPiRemember.IsChecked) }

    $controls.CmbPiProvider.Add_SelectionChanged({ if (-not $state.Pi.Suppress) { & $piOnProviderChanged } })
    $controls.CmbPiModels.Add_SelectionChanged({
        if ($state.Pi.Suppress -or -not $controls.CmbPiModels.SelectedItem) { return }
        $state.Pi.Suppress = $true
        $controls.TxtPiModel.Text = [string]$controls.CmbPiModels.SelectedItem.Tag
        $state.Pi.Suppress = $false
        if ((& $piProvider) -eq 'openrouter') { $state.Pi.OrModel = $controls.TxtPiModel.Text }
    })
    $controls.TxtPiModel.Add_TextChanged({ if (-not $state.Pi.Suppress -and (& $piProvider) -eq 'openrouter') { $state.Pi.OrModel = $controls.TxtPiModel.Text.Trim() } })
    $controls.BtnPiLoadModels.Add_Click({ & $piLoadModels })
    $controls.BtnPiRedetect.Add_Click({ & $piDetect })
    $controls.BtnPiSend.Add_Click({ & $piSend })
    $controls.TxtPiPrompt.Add_PreviewKeyDown({
        param($sender, $e)
        if ($e.Key -ne 'Return') { return }
        $e.Handled = $true
        if ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Shift) {
            $i = $sender.CaretIndex
            $sender.Text = $sender.Text.Insert($i, [Environment]::NewLine)
            $sender.CaretIndex = $i + [Environment]::NewLine.Length
        }
        else { & $piSend }
    })
    $controls.BtnPiSaveKey.Add_Click({
        $s = $state.Strings
        try {
            & $piSaveCfg
            & $writeLog $(if ($controls.ChkPiRemember.IsChecked -and $controls.TxtPiKey.Password) { $s.PiKeySaved } else { $s.PiKeySessionOnly }) 'OK'
            & $piLoadModels
        }
        catch { & $writeLog "Pi Agent: $($_.Exception.Message)" 'ERR' }
    })
    $controls.BtnPiGetKey.Add_Click({ & $openUrlInApp 'https://openrouter.ai/keys' -NewTab })
    $controls.BtnPiTerminal.Add_Click({
        $s = $state.Strings
        try {
            Start-PiAgentTerminal -Provider (& $piProvider) -Model $controls.TxtPiModel.Text.Trim() -ApiKey $controls.TxtPiKey.Password
            & $writeLog "Pi Agent: $($s.PiTerminalStarted)" 'OK'
        }
        catch {
            $m = if ($_.Exception.Message -eq 'NO_PI') { $s.PiNoPi } else { $_.Exception.Message }
            [System.Windows.MessageBox]::Show($m, $s.AppTitle, 'OK', 'Information') | Out-Null
        }
    })
    $controls.BtnPiCopy.Add_Click({ if ($controls.TxtPiChat.Text -and (& $setClipboardSafe $controls.TxtPiChat.Text)) { & $writeLog $state.Strings.PiCopied 'OK' } })
    $controls.BtnPiClear.Add_Click({ $state.Pi.History.Clear(); $controls.TxtPiChat.Text = '' })
    $controls.NavBtnPiAgent.Add_Click({
        & $setNavHighlight 13
        if (-not $state.Pi.Opened) {
            $state.Pi.Opened = $true
            & $piDetect
            & $piLoadModels
        }
        $controls.TxtPiPrompt.Focus() | Out-Null
    })
    # Remember the chosen provider / model (and the key, if "Remember" is on) when the window closes.
    $window.Add_Closing({ try { if ($state.Pi.Opened) { & $piSaveCfg } } catch { } })

    # ---------- Pro Tools page, Standard / Extended mode, Ctrl+K palette (#114, #115, #119, #121, #124, #135, #140, #165) ----------
    $state.Pro = @{ Ui = $null; Busy = $false; PS = $null; Timer = $null; Last = $null; Sel = $null; Boxes = @{}; Suggest = @(); SuggestDone = $false; Suppress = $false; RunStart = $null }
    $proUiPath = Join-Path (Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit') 'ui.json'
    $state.Pro.Ui = @{ Mode = 'Standard'; Profile = 'all'; Favorites = @(); Recent = @() }
    try {
        if (Test-Path -LiteralPath $proUiPath) {
            $j = [System.IO.File]::ReadAllText($proUiPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
            if ($j.Mode) { $state.Pro.Ui.Mode = [string]$j.Mode }
            if ($j.Profile) { $state.Pro.Ui.Profile = [string]$j.Profile }
            if ($j.Favorites) { $state.Pro.Ui.Favorites = @($j.Favorites | ForEach-Object { [string]$_ }) }
            if ($j.Recent) { $state.Pro.Ui.Recent = @($j.Recent | ForEach-Object { [string]$_ }) }
            if ($j.Theme) { $state.Pro.Ui.Theme = [string]$j.Theme }
        }
    }
    catch { }
    # A new session log, so "save workflow" (lab-flow-save) picks up only this session's actions.
    try {
        $sessLogPre = Join-Path (Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit') 'session-actions.log'
        if (Test-Path -LiteralPath $sessLogPre) { Remove-Item -LiteralPath $sessLogPre -Force -ErrorAction SilentlyContinue }
    } catch { }

    $proSaveUi = {
        try {
            $d = Split-Path -Parent $proUiPath
            if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
            [System.IO.File]::WriteAllText($proUiPath, ($state.Pro.Ui | ConvertTo-Json -Depth 3), [System.Text.UTF8Encoding]::new($false))
        }
        catch { }
    }
    # The theme picked last time (saved in ui.json).
    if ($state.Pro.Ui.Theme -and $state.Pro.Ui.Theme -ne $state.Theme) { & $applyTheme $state.Pro.Ui.Theme }
    $proProfiles = [ordered]@{
        all        = @()
        field      = @('network', 'hardware', 'system', 'storage', 'print', 'office', 'apps')
        enterprise = @('enterprise', 'security', 'updates', 'apps', 'network', 'backup', 'office')
        lab        = @('lab', 'hardware', 'storage', 'backup', 'system', 'security')
    }
    $proName = { param($f) if ($state.Lang -eq 'he') { ConvertTo-TfxBidiSafe $f.He } else { $f.En } }
    $proModeText = {
        param($f)
        $s = $state.Strings
        $m = switch ($f.Mode) { 'change' { $s.ProModeChange } 'launch' { $s.ProModeLaunch } default { $s.ProModeRead } }
        if ($f.Sensitive) { $m += " | $($s.ProSensitive)" }
        $m
    }

    $proApplyMode = {
        $s = $state.Strings
        $ext = $state.Pro.Ui.Mode -eq 'Extended'
        $controls.NavBtnPro.Visibility = if ($ext) { 'Visible' } else { 'Collapsed' }
        if ($s) {
            $controls.TxtModeToggle.Text = if ($ext) { $s.ModeExtended } else { $s.ModeStandard }
            $controls.BtnModeToggle.ToolTip = $s.ModeHint
        }
    }

    $proRenderFav = {
        $s = $state.Strings
        $controls.PanelProFav.Children.Clear()
        $make = {
            param([string]$Label, [string[]]$Ids)
            if (-not $Ids -or $Ids.Count -eq 0) { return }
            $t = [System.Windows.Controls.TextBlock]::new(); $t.Text = $Label; $t.VerticalAlignment = 'Center'; $t.Margin = [System.Windows.Thickness]::new(0, 0, 8, 4); $t.FontSize = 11.5
            $t.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextMuted')
            $controls.PanelProFav.Children.Add($t) | Out-Null
            foreach ($id in $Ids) {
                $f = Get-TfxProFeatures | Where-Object Id -eq $id | Select-Object -First 1
                if (-not $f) { continue }
                $b = [System.Windows.Controls.Button]::new(); $b.Style = $window.FindResource('FluentButton')
                $b.Content = & $proName $f; $b.Tag = $id; $b.Padding = [System.Windows.Thickness]::new(10, 3, 10, 3); $b.Margin = [System.Windows.Thickness]::new(0, 0, 6, 4); $b.FontSize = 11.5
                $b.ToolTip = $id
                $b.Add_Click({ param($sender, $e) & $proSelect ([string]$sender.Tag) })
                $controls.PanelProFav.Children.Add($b) | Out-Null
            }
        }
        & $make $s.ProFavorites @($state.Pro.Ui.Favorites | Select-Object -First 8)
        & $make $s.ProRecent @($state.Pro.Ui.Recent | Where-Object { $_ -notin $state.Pro.Ui.Favorites } | Select-Object -First 5)
    }

    $proRenderSuggest = {
        $s = $state.Strings
        $controls.PanelProSuggest.Children.Clear()
        if (-not $state.Pro.Suggest -or $state.Pro.Suggest.Count -eq 0) { return }
        $t = [System.Windows.Controls.TextBlock]::new(); $t.Text = $s.ProSuggested; $t.VerticalAlignment = 'Center'; $t.Margin = [System.Windows.Thickness]::new(0, 0, 8, 4); $t.FontSize = 11.5; $t.FontWeight = 'SemiBold'
        $t.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'AccentBrush')
        $controls.PanelProSuggest.Children.Add($t) | Out-Null
        foreach ($sg in $state.Pro.Suggest) {
            $f = Get-TfxProFeatures | Where-Object Id -eq $sg.Id | Select-Object -First 1
            if (-not $f) { continue }
            $b = [System.Windows.Controls.Button]::new(); $b.Style = $window.FindResource('AccentButton')
            $b.Content = & $proName $f; $b.Tag = $sg.Id; $b.ToolTip = $sg.Why
            $b.Padding = [System.Windows.Thickness]::new(10, 3, 10, 3); $b.Margin = [System.Windows.Thickness]::new(0, 0, 6, 4); $b.FontSize = 11.5
            $b.Add_Click({ param($sender, $e) & $proSelect ([string]$sender.Tag) })
            $controls.PanelProSuggest.Children.Add($b) | Out-Null
        }
    }

    $proRefresh = {
        if ($state.Pro.Suppress) { return }
        $s = $state.Strings
        $q = $controls.TxtProSearch.Text
        $cat = if ($controls.CmbProCat.SelectedItem) { [string]$controls.CmbProCat.SelectedItem.Tag } else { '' }
        $cats = $proProfiles[$state.Pro.Ui.Profile]
        $list = @(Find-TfxPro -Query $q | Where-Object { (-not $cat -or $_.Cat -eq $cat) -and (-not $cats -or $cats.Count -eq 0 -or $_.Cat -in $cats) })
        $bc = [System.Windows.Media.BrushConverter]::new()
        # Brushes and names made once, not three brushes and a bidi pass per row (582 rows).
        $modeBrush = if ($state.ThemeIsLight) {
            @{ change = $bc.ConvertFromString('#FFEDD5'); launch = $bc.ConvertFromString('#DBEAFE'); read = $bc.ConvertFromString('#DCFCE7') }
        } else {
            @{ change = $bc.ConvertFromString('#7C2D12'); launch = $bc.ConvertFromString('#1E3A8A'); read = $bc.ConvertFromString('#14532D') }
        }
        $modeFg = if ($state.ThemeIsLight) {
            @{ change = $bc.ConvertFromString('#9A3412'); launch = $bc.ConvertFromString('#1E40AF'); read = $bc.ConvertFromString('#166534') }
        } else {
            @{ change = $bc.ConvertFromString('#F8FAFC'); launch = $bc.ConvertFromString('#F8FAFC'); read = $bc.ConvertFromString('#F8FAFC') }
        }
        foreach ($b in @($modeBrush.Values) + @($modeFg.Values)) { $b.Freeze() }
        if (-not $state.Pro.NameCache -or $state.Pro.NameCacheLang -ne $state.Lang) { $state.Pro.NameCache = @{}; $state.Pro.NameCacheLang = $state.Lang }
        $nameCache = $state.Pro.NameCache
        $controls.LstPro.Items.Clear()
        foreach ($f in $list) {
            $row = [System.Windows.Controls.StackPanel]::new(); $row.Orientation = 'Horizontal'
            $badge = [System.Windows.Controls.Border]::new(); $badge.CornerRadius = [System.Windows.CornerRadius]::new(4); $badge.Padding = [System.Windows.Thickness]::new(5, 0, 5, 0); $badge.Margin = [System.Windows.Thickness]::new(0, 2, 8, 2); $badge.MinWidth = 54
            $badge.Background = $(if ($f.Mode -eq 'change') { $modeBrush.change } elseif ($f.Mode -eq 'launch') { $modeBrush.launch } else { $modeBrush.read })
            $bt = [System.Windows.Controls.TextBlock]::new(); $bt.FontSize = 10; $bt.FontWeight = 'SemiBold'; $bt.Foreground = $(if ($f.Mode -eq 'change') { $modeFg.change } elseif ($f.Mode -eq 'launch') { $modeFg.launch } else { $modeFg.read }); $bt.HorizontalAlignment = 'Center'
            $bt.Text = switch ($f.Mode) { 'change' { $s.ProModeChange } 'launch' { $s.ProModeLaunch } default { $s.ProModeRead } }
            $badge.Child = $bt
            $tx = [System.Windows.Controls.TextBlock]::new(); $nm = $nameCache[$f.Id]; if ($null -eq $nm) { $nm = & $proName $f; $nameCache[$f.Id] = $nm }
            $tx.Text = $nm + $(if ($f.Sensitive) { '  ' + [char]0x26A0 } else { '' }); $tx.FontSize = 12.5; $tx.TextTrimming = 'CharacterEllipsis'; $tx.VerticalAlignment = 'Center'
            $row.Children.Add($badge) | Out-Null; $row.Children.Add($tx) | Out-Null
            $li = [System.Windows.Controls.ListBoxItem]::new(); $li.Content = $row; $li.Tag = $f.Id; $li.ToolTip = "$($f.Id)  |  $($script:TfxProCats[$f.Cat].En)"
            if ($state.Pro.Ui.Favorites -contains $f.Id) { $tx.FontWeight = 'SemiBold' }
            $controls.LstPro.Items.Add($li) | Out-Null
            if ($state.Pro.Sel -and $f.Id -eq $state.Pro.Sel.Id) { $controls.LstPro.SelectedItem = $li }
        }
        $controls.TxtProCount.Text = [string]::Format($s.ProCount, $list.Count, @(Get-TfxProFeatures).Count)
    }

    $proShow = {
        param($f)
        $s = $state.Strings
        $state.Pro.Sel = $f
        $controls.PanelProParams.Children.Clear()
        $state.Pro.Boxes = @{}
        if (-not $f) { $controls.TxtProTitle.Text = $s.ProNoSelection; $controls.TxtProMeta.Text = ''; $controls.TxtProPlan.Text = ''; return }
        $controls.TxtProTitle.Text = & $proName $f
        $catName = if ($state.Lang -eq 'he') { ConvertTo-TfxBidiSafe $script:TfxProCats[$f.Cat].He } else { $script:TfxProCats[$f.Cat].En }
        $controls.TxtProMeta.Text = "$(& $proModeText $f)  |  $catName  |  $($f.Id)$(if ($f.Refs) { "  |  #$($f.Refs -replace ',', ' #')" })"
        $controls.TxtProPlan.Text = if ($f.Mode -eq 'change') { "$($s.ProPlanLabel)`r`n$($f.Plan)" } elseif ($f.Sensitive) { $s.ProSensitiveWarn } else { $s.ProReadNote }
        $controls.BtnProPreview.IsEnabled = $f.Mode -eq 'change'
        $controls.BtnProFav.Content = if ($state.Pro.Ui.Favorites -contains $f.Id) { $s.ProFavRemove } else { $s.ProFavAdd }
        foreach ($p in $f.Params) {
            $g = [System.Windows.Controls.Grid]::new(); $g.Margin = [System.Windows.Thickness]::new(0, 0, 0, 4)
            $c1 = [System.Windows.Controls.ColumnDefinition]::new(); $c1.Width = [System.Windows.GridLength]::new(130)
            $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add([System.Windows.Controls.ColumnDefinition]::new())
            $l = [System.Windows.Controls.TextBlock]::new(); $l.Text = $p; $l.VerticalAlignment = 'Center'; $l.FontSize = 12
            $secret = $p -match 'Pass|Secret|Key$'
            $box = if ($secret) { [System.Windows.Controls.PasswordBox]::new() } else { [System.Windows.Controls.TextBox]::new() }
            $box.Height = 30; $box.FlowDirection = 'LeftToRight'; $box.Padding = [System.Windows.Thickness]::new(6, 3, 6, 3)
            $box.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, 'BgInput')
            $box.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'TextPrimary')
            $box.SetResourceReference([System.Windows.Controls.Control]::BorderBrushProperty, 'BorderBrushSubtle')
            if (-not $secret -and $state.Pro.Last -and $state.Pro.Last.Id -eq $f.Id -and $state.Pro.Last.Args.ContainsKey($p)) { $box.Text = [string]$state.Pro.Last.Args[$p] }
            [System.Windows.Controls.Grid]::SetColumn($box, 1)
            $g.Children.Add($l) | Out-Null; $g.Children.Add($box) | Out-Null
            $controls.PanelProParams.Children.Add($g) | Out-Null
            $state.Pro.Boxes[$p] = $box
        }
    }

    $proSelect = {
        param([string]$Id)
        $f = Get-TfxProFeatures | Where-Object Id -eq $Id | Select-Object -First 1
        if (-not $f) { return }
        & $proOpen
        foreach ($it in $controls.LstPro.Items) { if ($it.Tag -eq $Id) { $controls.LstPro.SelectedItem = $it; $controls.LstPro.ScrollIntoView($it); break } }
        if (-not $state.Pro.Sel -or $state.Pro.Sel.Id -ne $Id) { & $proShow $f }
    }

    $proCollectArgs = {
        $h = @{}
        foreach ($k in $state.Pro.Boxes.Keys) {
            $b = $state.Pro.Boxes[$k]
            $v = if ($b -is [System.Windows.Controls.PasswordBox]) { $b.Password } else { $b.Text.Trim() }
            if ($v) { $h[$k] = $v }
        }
        $h
    }

    $proSetBusy = {
        param([bool]$Busy)
        $state.Pro.Busy = $Busy
        $controls.BtnProRun.IsEnabled = -not $Busy
        $controls.BtnProPreview.IsEnabled = (-not $Busy) -and $state.Pro.Sel -and $state.Pro.Sel.Mode -eq 'change'
        $controls.BtnProCancel.IsEnabled = $Busy
    }

    $proRun = {
        param([string]$Id, [bool]$Dry, [hashtable]$ArgsH)
        $s = $state.Strings
        if ($state.Pro.Busy) { & $writeLog $s.ProBusy 'WARN'; return }
        $f = Get-TfxProFeatures | Where-Object Id -eq $Id | Select-Object -First 1
        if (-not $f) { return }
        if (-not $ArgsH) { $ArgsH = @{} }
        $missing = @($f.Params | Where-Object { -not $ArgsH.ContainsKey($_) })
        if ($missing.Count -gt 0 -and $f.Mode -ne 'read' -and -not $Dry) {
            $r = [System.Windows.MessageBox]::Show(([string]::Format($s.ProParamsMissing, ($missing -join ', '))), $s.AppTitle, 'YesNo', 'Question')
            if ($r -ne 'Yes') { return }
        }
        if ($f.Mode -eq 'change' -and -not $Dry) {
            $msg = "$($s.ProConfirm)`r`n`r`n$($f.Plan)"
            if ($f.Sensitive) { $msg += "`r`n`r`n$($s.ProSensitiveWarn)" }
            if ([System.Windows.MessageBox]::Show($msg, "$($s.AppTitle) - $(& $proName $f)", 'YesNo', 'Warning') -ne 'Yes') { return }
        }
        elseif ($f.Sensitive -and -not $Dry) {
            if ([System.Windows.MessageBox]::Show($s.ProSensitiveWarn, $s.AppTitle, 'OKCancel', 'Warning') -ne 'OK') { return }
        }
        $state.Pro.Last = @{ Id = $Id; Dry = $Dry; Args = $ArgsH }
        $state.Pro.Ui.Recent = @(@($Id) + @($state.Pro.Ui.Recent | Where-Object { $_ -ne $Id }) | Select-Object -First 12)
        & $proSaveUi
        & $proRenderFav
        & $proSetBusy $true
        $controls.TxtProOut.Text = [string]::Format($s.ProRunning, (& $proName $f)) + $(if ($Dry) { "  [$($s.ProDryRunTag)]" } else { '' })
        & $writeLog ("Pro: " + [string]::Format($s.ProRunning, $Id)) 'INFO'
        $bg = [powershell]::Create()
        $bg.AddScript({
            param($m, $id, $dry, $a)
            . (Join-Path $m 'pro.ps1')
            try { Invoke-TfxPro -Id $id -DryRun:$dry -Arguments $a } catch { "ERROR: $($_.Exception.Message)" }
        }).AddArgument($script:ModulesDir).AddArgument($Id).AddArgument($Dry).AddArgument($ArgsH) | Out-Null
        $state.Pro.PS = $bg
        $state.Pro.RunStart = Get-Date
        $t = [System.Windows.Threading.DispatcherTimer]::new()
        $t.Interval = [TimeSpan]::FromMilliseconds(200)
        $t.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke(); Id = $Id; Sens = [bool]$f.Sensitive }
        $state.Pro.Timer = $t
        $t.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            $s = $state.Strings
            if (-not $tg.Handle.IsCompleted) {
                $sec = [int]((Get-Date) - $state.Pro.RunStart).TotalSeconds
                if ($sec -gt 0 -and $controls.TxtProOut.Text -notmatch "`n") { $controls.TxtProOut.Text = ($controls.TxtProOut.Text -replace '\s+\(\d+ s\)$', '') + " ($sec s)" }
                return
            }
            $sender.Stop()
            $txt = ''
            try { $txt = (@($tg.PS.EndInvoke($tg.Handle)) | ForEach-Object { "$_" }) -join "`r`n" }
            catch { $txt = if ($state.Pro.Cancelled) { '' } else { "ERROR: $($_.Exception.Message)" } }
            try { $tg.PS.Dispose() } catch { }
            $state.Pro.PS = $null
            if ($state.Pro.Cancelled) { $txt = "$txt`r`n$($s.ProCancelled)".Trim(); $state.Pro.Cancelled = $false }
            $controls.TxtProOut.Text = $txt
            & $proSetBusy $false
            & $writeLog ("Pro: " + [string]::Format($s.ProDone, $tg.Id)) $(if ($txt -match '^ERROR:') { 'ERR' } else { 'OK' })
        })
        $t.Start()
    }

    $proCancel = {
        if (-not $state.Pro.Busy -or -not $state.Pro.PS) { return }
        $state.Pro.Cancelled = $true
        try { $state.Pro.PS.BeginStop($null, $null) | Out-Null } catch { }
        & $writeLog $state.Strings.ProCancelled 'WARN'
    }

    $proSuggestScan = {
        # Background read-only sampling at first open (#115, #131): a few cheap signals that point at a Pro tool.
        $bg = [powershell]::Create()
        $bg.AddScript({
            $out = [System.Collections.Generic.List[object]]::new()
            try { $c = Get-Volume -DriveLetter C -ErrorAction Stop; if ($c.SizeRemaining / $c.Size -lt 0.15) { $out.Add(@{ Id = 'sto-bloat'; Why = "C: $([math]::Round($c.SizeRemaining / 1GB, 1)) GB free" }) } } catch { }
            try { if (@(Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object ConfigManagerErrorCode).Count) { $out.Add(@{ Id = 'hw-pnp-errors'; Why = 'Device Manager errors' }) } } catch { }
            try { $d = Get-MpComputerStatus -ErrorAction Stop; if (-not $d.RealTimeProtectionEnabled -or $d.AntivirusSignatureAge -gt 3) { $out.Add(@{ Id = 'sec-defender'; Why = 'Defender off or out of date' }) } } catch { }
            try {
                $os = Get-CimInstance Win32_OperatingSystem
                $hb = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -ErrorAction SilentlyContinue).HiberbootEnabled
                if (((Get-Date) - $os.LastBootUpTime).TotalDays -gt 14 -and $hb -eq 1) { $out.Add(@{ Id = 'hw-faststartup'; Why = 'Kernel uptime over 14 days with Fast Startup on' }) }
                if ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize -lt 0.1) { $out.Add(@{ Id = 'hw-leaks'; Why = 'RAM over 90% used' }) }
            }
            catch { }
            if ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')) { $out.Add(@{ Id = 'sys-reboots'; Why = 'Restart pending' }) }
            try { if (@(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41, 1001; StartTime = (Get-Date).AddDays(-7) } -MaxEvents 3 -ErrorAction Stop).Count) { $out.Add(@{ Id = 'sys-dumps'; Why = 'Crash or power loss in the last 7 days' }) } } catch { }
            , $out.ToArray()
        }) | Out-Null
        $t = [System.Windows.Threading.DispatcherTimer]::new()
        $t.Interval = [TimeSpan]::FromMilliseconds(300)
        $t.Tag = @{ PS = $bg; Handle = $bg.BeginInvoke() }
        $t.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.Handle.IsCompleted) { return }
            $sender.Stop()
            try { $state.Pro.Suggest = @($tg.PS.EndInvoke($tg.Handle) | ForEach-Object { $_ }) } catch { $state.Pro.Suggest = @() }
            $tg.PS.Dispose()
            & $proRenderSuggest
        })
        $t.Start()
    }

    $proOpen = {
        & $setNavHighlight 14
        if (-not $state.Pro.SuggestDone) { $state.Pro.SuggestDone = $true; & $proSuggestScan }
        if ($controls.LstPro.Items.Count -eq 0) { & $proRefresh }
    }

    $proApplyLang = {
        $s = $state.Strings
        $state.Pro.Suppress = $true
        $controls.TxtNavPro.Text = $s.ProNav
        $controls.TxtProHeader.Text = $s.ProHeader
        $controls.TxtProSubheader.Text = $s.ProSubheader
        $controls.TxtProSearch.ToolTip = $s.ProSearchHint
        $controls.ChkProDryRun.Content = $s.ProDryRun
        $controls.ChkProDryRun.ToolTip = $s.ProDryRunHint
        $controls.BtnProRun.Content = $s.ProRun
        $controls.BtnProPreview.Content = $s.ProPreview
        $controls.BtnProCancel.Content = $s.ProCancel
        $controls.BtnProCopy.Content = $s.ProCopy
        $controls.BtnProCopyRedacted.Content = $s.ProCopyRedacted
        $controls.BtnProSave.Content = $s.ProSave
        $selCat = if ($controls.CmbProCat.SelectedItem) { [string]$controls.CmbProCat.SelectedItem.Tag } else { '' }
        $controls.CmbProCat.Items.Clear()
        $ci = [System.Windows.Controls.ComboBoxItem]::new(); $ci.Content = $s.ProCatAll; $ci.Tag = ''; $controls.CmbProCat.Items.Add($ci) | Out-Null
        foreach ($k in $script:TfxProCats.Keys) {
            $ci = [System.Windows.Controls.ComboBoxItem]::new(); $ci.Tag = $k
            $ci.Content = $(if ($state.Lang -eq 'he') { ConvertTo-TfxBidiSafe "$($script:TfxProCats[$k].He) ($(@(Get-TfxProFeatures -Cat $k).Count))" } else { "$($script:TfxProCats[$k].En) ($(@(Get-TfxProFeatures -Cat $k).Count))" })
            $controls.CmbProCat.Items.Add($ci) | Out-Null
            if ($k -eq $selCat) { $controls.CmbProCat.SelectedItem = $ci }
        }
        if (-not $controls.CmbProCat.SelectedItem) { $controls.CmbProCat.SelectedIndex = 0 }
        $controls.CmbProProfile.Items.Clear()
        foreach ($k in $proProfiles.Keys) {
            $ci = [System.Windows.Controls.ComboBoxItem]::new(); $ci.Tag = $k
            $ci.Content = switch ($k) { 'field' { $s.ProProfileField } 'enterprise' { $s.ProProfileEnterprise } 'lab' { $s.ProProfileLab } default { $s.ProProfileAll } }
            $controls.CmbProProfile.Items.Add($ci) | Out-Null
            if ($k -eq $state.Pro.Ui.Profile) { $controls.CmbProProfile.SelectedItem = $ci }
        }
        $controls.CmbProProfile.ToolTip = $s.ProProfileHint
        $state.Pro.Suppress = $false
        & $proApplyMode
        & $proRenderFav
        & $proRenderSuggest
        if ($controls.LstPro.Items.Count -gt 0) { & $proRefresh }
        & $proShow $state.Pro.Sel
        if ($state.ActivePage -eq 14) { & $setNavHighlight 14 }
    }

    $controls.BtnModeToggle.Add_Click({
        $state.Pro.Ui.Mode = if ($state.Pro.Ui.Mode -eq 'Extended') { 'Standard' } else { 'Extended' }
        & $proSaveUi
        & $proApplyMode
        if ($state.Pro.Ui.Mode -eq 'Extended') { & $proOpen; $controls.TxtProSearch.Focus() | Out-Null }
        elseif ($state.ActivePage -eq 14) { & $setNavHighlight 0 }
    })
    $controls.NavBtnPro.Add_Click({ & $proOpen; $controls.TxtProSearch.Focus() | Out-Null })
    $controls.TxtProSearch.Add_TextChanged({ & $proRefresh })
    $controls.TxtProSearch.Add_PreviewKeyDown({
        param($sender, $e)
        if ($e.Key -eq 'Down' -and $controls.LstPro.Items.Count -gt 0) { $controls.LstPro.SelectedIndex = 0; ($controls.LstPro.ItemContainerGenerator.ContainerFromIndex(0)).Focus() | Out-Null; $e.Handled = $true }
        elseif ($e.Key -eq 'Return' -and $controls.LstPro.Items.Count -gt 0) { $controls.LstPro.SelectedIndex = 0; $e.Handled = $true }
    })
    $controls.CmbProCat.Add_SelectionChanged({ & $proRefresh })
    $controls.CmbProProfile.Add_SelectionChanged({
        if ($state.Pro.Suppress -or -not $controls.CmbProProfile.SelectedItem) { return }
        $state.Pro.Ui.Profile = [string]$controls.CmbProProfile.SelectedItem.Tag
        & $proSaveUi
        & $proRefresh
    })
    $controls.LstPro.Add_SelectionChanged({
        $it = $controls.LstPro.SelectedItem
        if (-not $it) { return }
        $f = Get-TfxProFeatures | Where-Object Id -eq ([string]$it.Tag) | Select-Object -First 1
        if (-not $state.Pro.Sel -or $state.Pro.Sel.Id -ne $f.Id) { & $proShow $f }
    })
    $controls.LstPro.Add_MouseDoubleClick({ if ($state.Pro.Sel) { & $proRun $state.Pro.Sel.Id ([bool]$controls.ChkProDryRun.IsChecked) (& $proCollectArgs) } })
    $controls.LstPro.Add_PreviewKeyDown({
        param($sender, $e)
        if ($e.Key -eq 'Return' -and $state.Pro.Sel) { $e.Handled = $true; & $proRun $state.Pro.Sel.Id ([bool]$controls.ChkProDryRun.IsChecked) (& $proCollectArgs) }
    })
    $controls.BtnProRun.Add_Click({ if ($state.Pro.Sel) { & $proRun $state.Pro.Sel.Id ([bool]$controls.ChkProDryRun.IsChecked) (& $proCollectArgs) } else { $controls.TxtProOut.Text = $state.Strings.ProNoSelection } })
    $controls.BtnProPreview.Add_Click({ if ($state.Pro.Sel) { & $proRun $state.Pro.Sel.Id $true (& $proCollectArgs) } })
    $controls.BtnProCancel.Add_Click({ & $proCancel })
    $controls.BtnProFav.Add_Click({
        $f = $state.Pro.Sel; if (-not $f) { return }
        if ($state.Pro.Ui.Favorites -contains $f.Id) { $state.Pro.Ui.Favorites = @($state.Pro.Ui.Favorites | Where-Object { $_ -ne $f.Id }) }
        else { $state.Pro.Ui.Favorites = @(@($state.Pro.Ui.Favorites) + $f.Id | Select-Object -Last 8) }
        & $proSaveUi
        $controls.BtnProFav.Content = if ($state.Pro.Ui.Favorites -contains $f.Id) { $state.Strings.ProFavRemove } else { $state.Strings.ProFavAdd }
        & $proRenderFav
    })
    $controls.BtnProCopy.Add_Click({
        if ($state.Pro.Last -and (Get-TfxProFeatures | Where-Object { $_.Id -eq $state.Pro.Last.Id -and $_.Sensitive })) {
            if ([System.Windows.MessageBox]::Show($state.Strings.ProSensitiveWarn, $state.Strings.AppTitle, 'OKCancel', 'Warning') -ne 'OK') { return }
        }
        if (& $setClipboardSafe $controls.TxtProOut.Text) { & $writeLog $state.Strings.ProCopied 'OK' }
    })
    $controls.BtnProCopyRedacted.Add_Click({ if (& $setClipboardSafe (ConvertTo-TfxRedacted $controls.TxtProOut.Text)) { & $writeLog $state.Strings.ProCopiedRedacted 'OK' } })
    $controls.BtnProSave.Add_Click({
        if (-not $controls.TxtProOut.Text) { return }
        $id = if ($state.Pro.Last) { $state.Pro.Last.Id } else { 'pro' }
        $f = Join-Path (Get-TfxReportDir) ("{0}-{1}.txt" -f $id, (Get-Date -Format 'yyyyMMdd-HHmmss'))
        [System.IO.File]::WriteAllText($f, $controls.TxtProOut.Text, [System.Text.UTF8Encoding]::new($true))
        & $writeLog "$($state.Strings.ProSaved) $f" 'OK'
    })

    # Keyboard-first workflow (#135): Ctrl+K search, Ctrl+R repeat, Esc cancel, Ctrl+1..9 pages, F5 refresh.
    $window.Add_PreviewKeyDown({
        param($sender, $e)
        $ctrl = ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control) -ne 0
        $k = if ($e.Key -eq 'System') { $e.SystemKey } else { $e.Key }
        if ($ctrl -and $k -eq 'K') {
            $e.Handled = $true
            & $proOpen
            $controls.TxtProSearch.Focus() | Out-Null
            $controls.TxtProSearch.SelectAll()
        }
        elseif ($ctrl -and $k -eq 'R') {
            $e.Handled = $true
            if ($state.Pro.Last -and -not $state.Pro.Busy) { & $proSelect $state.Pro.Last.Id; & $proRun $state.Pro.Last.Id $state.Pro.Last.Dry $state.Pro.Last.Args }
        }
        elseif ($k -eq 'Escape' -and $state.Pro.Busy) { $e.Handled = $true; & $proCancel }
        elseif ($k -eq 'F5') { $e.Handled = $true; & $refreshSysInfoAsync; & $writeLog 'System info refreshed.' 'INFO' }
        elseif ($ctrl -and $k -ge [System.Windows.Input.Key]::D1 -and $k -le [System.Windows.Input.Key]::D9) {
            $order = @($controls.NavBtnNetwork, $controls.NavBtnDiagnostics, $controls.NavBtnFirstSetup, $controls.NavBtnToolbox, $controls.NavBtnPiAgent, $controls.NavBtnSoftware, $controls.NavBtnOffice, $controls.NavBtnIso, $controls.NavBtnSysTools)
            $b = $order[[int]$k - [int][System.Windows.Input.Key]::D1]
            if ($b) { $e.Handled = $true; $b.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) }
        }
    })
    $window.Add_Closing({
        try { if ($hwView) { & $hwView.StopLive } } catch { }
        try { if ($browserView) { & $browserView.Cleanup } } catch { }
        try { if ($state.Pro.PS) { $state.Pro.PS.Stop() } } catch { }
    })
    $window.Add_Closed({
        try {
            if (Get-Command Invoke-FirstSetupCleanup -ErrorAction SilentlyContinue) {
                $localOnlineDir = try { [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit')).TrimEnd('\') } catch { '' }
                $tempRunBase = try { [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd('\') } catch { '' }
                $curAppRoot = try { [System.IO.Path]::GetFullPath($script:AppRoot).TrimEnd('\') } catch { '' }
                $isLocalOnline = ($localOnlineDir -and $curAppRoot -eq $localOnlineDir -and -not (Test-Path -LiteralPath (Join-Path $curAppRoot '.git')))
                $isTempRuntime = ($tempRunBase -and $curAppRoot.StartsWith($tempRunBase + '\TechFlex-Run-', [System.StringComparison]::OrdinalIgnoreCase))
                $removeOnlineRoot = (($env:TECHFLEX_ONLINE_EPHEMERAL -eq '1') -or $isLocalOnline -or $isTempRuntime -or [bool]$state.CleanupInstallOnExit)
                try { [System.Environment]::CurrentDirectory = [System.IO.Path]::GetTempPath() } catch { }
                Invoke-FirstSetupCleanup -AppRoot $script:AppRoot -IncludeOnlineInstallRoot:$removeOnlineRoot -LogCallback $null | Out-Null
            }
        } catch { }
    })

    $controls.BtnWinMin.Add_Click({ $window.WindowState = 'Minimized' })
    $controls.BtnWinMax.Add_Click({ $window.WindowState = if ($window.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' } })
    $controls.BtnWinClose.Add_Click({ $window.Close() })
    $window.Add_StateChanged({
        # A chromeless window spills past the screen edge when maximised; pad it back in.
        $max = $window.WindowState -eq 'Maximized'
        $controls.OuterHost.Padding = if ($max) { [System.Windows.Thickness]::new(7) } else { [System.Windows.Thickness]::new(0) }
        $controls.OuterHost.BorderThickness = if ($max) { [System.Windows.Thickness]::new(0) } else { [System.Windows.Thickness]::new(1) }
        $controls.BtnWinMax.Content = if ($max) { [string][char]0xE923 } else { [string][char]0xE922 }
    })

    # Start full-screen on both regular Windows and compact WinPE desktops.
    $window.WindowState = 'Maximized'

    $window.Add_Loaded({
        $logoFile = Join-Path $script:AppRoot 'assets\logo.png'
        if (Test-Path -LiteralPath $logoFile) {
            $controls.ImgHeaderLogo.Source = [System.Windows.Media.Imaging.BitmapImage]::new([Uri]$logoFile)
        }
        $offIconsDir = Join-Path $script:AppRoot 'assets\office-icons'
        if (Test-Path -LiteralPath $offIconsDir) {
            $offBind = @(
                @{ File = 'office.png';     Img = $controls.ImgOfficeHeaderIcon; Fb = $controls.FallbackOfficeHeader }
                @{ File = 'word.png';       Img = $controls.ImgOfficeWord;       Fb = $controls.FallbackOfficeWord }
                @{ File = 'excel.png';      Img = $controls.ImgOfficeExcel;      Fb = $controls.FallbackOfficeExcel }
                @{ File = 'powerpoint.png'; Img = $controls.ImgOfficePpt;        Fb = $controls.FallbackOfficePpt }
                @{ File = 'outlook.png';    Img = $controls.ImgOfficeOutlook;    Fb = $controls.FallbackOfficeOutlook }
                @{ File = 'onenote.png';    Img = $controls.ImgOfficeOneNote;    Fb = $controls.FallbackOfficeOneNote }
                @{ File = 'access.png';     Img = $controls.ImgOfficeAccess;     Fb = $controls.FallbackOfficeAccess }
                @{ File = 'publisher.png';  Img = $controls.ImgOfficePublisher;  Fb = $controls.FallbackOfficePublisher }
                @{ File = 'teams.png';      Img = $controls.ImgOfficeTeams;      Fb = $controls.FallbackOfficeTeams }
                @{ File = 'onedrive.png';   Img = $controls.ImgOfficeOneDrive;   Fb = $controls.FallbackOfficeOneDrive }
                @{ File = 'lync.png';       Img = $controls.ImgOfficeLync;       Fb = $controls.FallbackOfficeLync }
                @{ File = 'project.png';    Img = $controls.ImgOfficeProject;    Fb = $controls.FallbackOfficeProject }
                @{ File = 'visio.png';      Img = $controls.ImgOfficeVisio;      Fb = $controls.FallbackOfficeVisio }
            )
            foreach ($ob in $offBind) {
                $fp = Join-Path $offIconsDir $ob.File
                if ($ob.Img -and (Test-Path -LiteralPath $fp)) {
                    try {
                        $b = [System.IO.File]::ReadAllBytes($fp)
                        $ms = [System.IO.MemoryStream]::new($b)
                        $bmp = [System.Windows.Media.Imaging.BitmapImage]::new()
                        $bmp.BeginInit(); $bmp.DecodePixelWidth = 68; $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                        $bmp.StreamSource = $ms; $bmp.EndInit(); $bmp.Freeze(); $ms.Dispose()
                        $ob.Img.Source = $bmp
                        if ($ob.Fb) { $ob.Fb.Visibility = 'Collapsed' }
                    } catch { }
                }
            }
        }
        $sideFile = Join-Path $script:AppRoot 'assets\sidebar_accent.png'
        if (Test-Path -LiteralPath $sideFile) {
            $controls.ImgSidebarAccent.Source = [System.Windows.Media.Imaging.BitmapImage]::new([Uri]$sideFile)
        }
        & $applyLanguage $state.Lang
        & $setNavHighlight 0
        & $writeLog "TechFlex Toolkit initialized. AppRoot: $script:AppRoot" 'OK'
        if ($OnLoaded) {
            & $OnLoaded $window $controls $state $applyLanguage $setNavHighlight $writeLog $renderDiagnostics $renderAiResult $applyTheme
        }
    })

    # Keep a recoverable WPF event error from tearing down the whole Toolkit window.
    $window.Dispatcher.add_UnhandledException({
        param($sender, $e)
        try { & $writeLog "UI event error: $($e.Exception.Message)" 'ERR' } catch { }
        try {
            $message = if ($state.Lang -eq 'he') { "אירעה שגיאה במסך: $($e.Exception.Message)`nהחלון נשאר פתוח; אפשר לעבור למסך אחר ולנסות שוב." } else { "A screen error occurred: $($e.Exception.Message)`nThe window is still open; you can switch pages and try again." }
            [System.Windows.MessageBox]::Show($message, $state.Strings.AppTitle, 'OK', 'Warning') | Out-Null
        } catch { }
        $e.Handled = $true
    })

    $window.ShowDialog() | Out-Null
}

# Only auto-launch if not dot-sourced for screenshot/test harness
if ($MyInvocation.InvocationName -ne '.') {
    Start-TechFlexGui
}

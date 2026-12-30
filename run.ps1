# run.ps1
# Bootstrapper for TechFlex-Toolkit
# Online usage: irm https://raw.githubusercontent.com/dor2500/TechFlex-Toolkit/main/run.ps1 | iex
# Opt out of the Defender exclusion: .\run.ps1 -NoDefenderExclusion
# or set TECHFLEX_NO_DEFENDER_EXCLUSION=1 before launching (works with irm | iex too).
param([switch]$NoDefenderExclusion)
if ($NoDefenderExclusion) { $env:TECHFLEX_NO_DEFENDER_EXCLUSION = '1' }

$ErrorActionPreference = 'Stop'
try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force -ErrorAction SilentlyContinue } catch { }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Add a Microsoft Defender exclusion for the toolkit's own folder, so its scripts are not
# flagged as false positives. Scoped to that one folder only; never a drive or user root.
# Needs administrator rights, and Add-MpPreference itself can be blocked by Defender tamper
# protection on some machines, so it is best-effort and never stops the launch.
function Add-TechFlexDefenderExclusion {
    param([string]$Path)
    if (-not $Path) { return }
    if ($env:TECHFLEX_NO_DEFENDER_EXCLUSION -eq '1') {
        Write-Host 'Defender exclusion skipped (opt-out).' -ForegroundColor DarkGray
        return
    }
    try {
        $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
        # Refuse obviously-too-broad paths (drive root or C:\Users\<name>) as a safety net.
        if ($full -match '^[A-Za-z]:\\?$' -or $full -match '^[A-Za-z]:\\Users\\[^\\]+\\?$') { return }
        $existing = @((Get-MpPreference -ErrorAction Stop).ExclusionPath)
        if ($existing -contains $full) { return }
        Add-MpPreference -ExclusionPath $full -ErrorAction Stop
        Write-Host "Added a Microsoft Defender exclusion for: $full" -ForegroundColor DarkGray
    }
    catch {
        Write-Host "Could not add a Defender exclusion ($($_.Exception.Message)). Continuing." -ForegroundColor DarkGray
    }
}

# Self-elevate to Administrator if not already Admin
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $exe = (Get-Process -Id $PID).Path
    if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot 'TechFlex-Toolkit.ps1'))) {
        $localMain = Join-Path $PSScriptRoot 'TechFlex-Toolkit.ps1'
        Start-Process -FilePath $exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$localMain`"" -Verb RunAs
    }
    else {
        $cmd = "irm https://raw.githubusercontent.com/dor2500/TechFlex-Toolkit/main/run.ps1 | iex"
        Start-Process -FilePath $exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -Command `"$cmd`"" -Verb RunAs
    }
    return
}

# If running from a local clone/folder, launch directly
if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot 'TechFlex-Toolkit.ps1'))) {
    $localMain = Join-Path $PSScriptRoot 'TechFlex-Toolkit.ps1'
    Add-TechFlexDefenderExclusion -Path $PSScriptRoot
    if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
        $exe = (Get-Process -Id $PID).Path
        Start-Process -FilePath $exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$localMain`""
        return
    }
    & $localMain
    return
}

# Otherwise (iex online mode), download and extract the latest main branch to %LOCALAPPDATA%\TechFlex-Toolkit
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$installRoot = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit'
$runId = [guid]::NewGuid().ToString('N')
# A non-English user name can make %TEMP% an 8.3 path (C:\Users\5D7A~1\...), which Remove-Item may reject.
# Prefer the long path; the toolkit started below inherits it.
if ($env:TEMP -match '~\d') {
    $longTemp = Join-Path $env:LOCALAPPDATA 'Temp'
    if ($longTemp -notmatch '~\d' -and (Test-Path -LiteralPath $longTemp)) { $env:TEMP = $longTemp; $env:TMP = $longTemp }
}
$zipPath = Join-Path $env:TEMP "TechFlex-Toolkit-$runId.zip"
$extractTemp = Join-Path $env:TEMP "TechFlex-Toolkit-Extract-$runId"
$zipUrl = 'https://github.com/dor2500/TechFlex-Toolkit/archive/refs/heads/main.zip'

Write-Host 'Downloading TechFlex-Toolkit from GitHub...' -ForegroundColor Cyan
$prevProg = $ProgressPreference
$ProgressPreference = 'SilentlyContinue'
try {
    Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing
}
finally {
    $ProgressPreference = $prevProg
}

if (Test-Path -LiteralPath $extractTemp) { Remove-Item -LiteralPath $extractTemp -Recurse -Force }
Expand-Archive -Path $zipPath -DestinationPath $extractTemp -Force

$repoFolder = Get-ChildItem -LiteralPath $extractTemp -Directory | Select-Object -First 1
if (-not $repoFolder) { throw 'Failed to extract TechFlex-Toolkit archive.' }

if (-not (Test-Path -LiteralPath $installRoot)) {
    New-Item -ItemType Directory -Path $installRoot -Force | Out-Null
}

# Preserve existing OfflineApps / OfflineOffice if already populated
foreach ($item in @('TechFlex-Toolkit.ps1', 'run.ps1', 'modules', 'languages', 'assets')) {
    $src = Join-Path $repoFolder.FullName $item
    $dst = Join-Path $installRoot $item
    if (Test-Path -LiteralPath $src) {
        if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
        Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
    }
}

foreach ($dirName in @('OfflineApps', 'OfflineOffice', 'OfflineISOs', 'AiMemory')) {
    $d = Join-Path $installRoot $dirName
    if (-not (Test-Path -LiteralPath $d)) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
    }
}

# Cleanup must never stop the launch: Remove-Item can throw even with SilentlyContinue.
try { Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue } catch { }
try { Remove-Item -LiteralPath $extractTemp -Recurse -Force -ErrorAction SilentlyContinue } catch { }

Add-TechFlexDefenderExclusion -Path $installRoot

$env:TECHFLEX_ONLINE_EPHEMERAL = '1'
$mainScript = Join-Path $installRoot 'TechFlex-Toolkit.ps1'
$exe = (Get-Process -Id $PID).Path
$launchTime = Get-Date
$proc = Start-Process -FilePath $exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$mainScript`" -SkipElevation" -PassThru

# If the toolkit dies right after starting, say why (including an antivirus block) instead of closing silently.
if ($proc) {
    $null = $proc.Handle
    if ($proc.WaitForExit(15000) -and $proc.ExitCode -ne 0) {
        Write-Host "TechFlex-Toolkit closed during startup (exit code $($proc.ExitCode))." -ForegroundColor Yellow
        try {
            $hits = @(Get-MpThreatDetection -ErrorAction Stop | Where-Object { $_.InitialDetectionTime -ge $launchTime.AddMinutes(-2) -and ($_.Resources -join ' ') -match 'TechFlex' })
            foreach ($hit in $hits) {
                $name = (Get-MpThreat -ThreatID $hit.ThreatID -ErrorAction SilentlyContinue).ThreatName
                Write-Host "Microsoft Defender blocked it: $name (ID $($hit.ThreatID))" -ForegroundColor Red
                $hit.Resources | ForEach-Object { Write-Host "  $_" }
            }
            if ($hits.Count) { Write-Host 'Please send a photo of this message to the developer.' -ForegroundColor Yellow }
        }
        catch { }
    }
}

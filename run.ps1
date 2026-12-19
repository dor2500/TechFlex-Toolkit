# run.ps1
# Bootstrapper for TechFlex-Toolkit
# Online usage: irm https://raw.githubusercontent.com/dor2500/TechFlex-Toolkit/main/run.ps1 | iex

$ErrorActionPreference = 'Stop'
try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force -ErrorAction SilentlyContinue } catch { }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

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

Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $extractTemp -Recurse -Force -ErrorAction SilentlyContinue

$mainScript = Join-Path $installRoot 'TechFlex-Toolkit.ps1'
$exe = (Get-Process -Id $PID).Path
Start-Process -FilePath $exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$mainScript`" -SkipElevation"

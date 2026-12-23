# build.ps1
# Builds dist/TechFlex-Toolkit.exe (a small C# launcher that runs TechFlex-Toolkit.ps1 from its own folder)
# and dist/TechFlex-Online.exe with the C# compiler that ships with Windows, then packages a portable offline template.
# -PackageOnly: only rebuilds the ZIP from the EXE files already in dist (used after the EXEs come back signed).

param(
    [string]$Version = '1.18.0',
    [switch]$PackageOnly
)

$ErrorActionPreference = 'Stop'
# Both EXE files carry the same product name and version (SignPath checks these on every signing request).
$productName = 'TechFlex Toolkit'
$fileVersion = if ($Version -match '^\d+\.\d+\.\d+$') { "$Version.0" } else { $Version }
$root = $PSScriptRoot
$distDir = Join-Path $root 'dist'
$inputPs1 = Join-Path $root 'TechFlex-Toolkit.ps1'
$outputExe = Join-Path $distDir 'TechFlex-Toolkit.exe'
$iconFile = Join-Path $root 'assets\app.ico'

if (-not (Test-Path -LiteralPath $distDir)) {
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
}
$onlineExe = Join-Path $distDir 'TechFlex-Online.exe'

if (-not $PackageOnly) {

# Both launchers are compiled with the C# compiler that ships with Windows (.NET Framework 4).
# No ps2exe: antivirus engines flag ps2exe's packed script host itself, whatever script is inside.
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) { throw "C# compiler not found: $csc" }

function New-LauncherInfo([string]$Path, [string]$Title, [string]$Description) {
    @(
        'using System.Reflection;'
        "[assembly: AssemblyTitle(`"$Title`")]"
        "[assembly: AssemblyDescription(`"$Description`")]"
        "[assembly: AssemblyCompany(`"dor2500`")]"
        "[assembly: AssemblyProduct(`"$productName`")]"
        "[assembly: AssemblyCopyright(`"Copyright (c) 2026 dor2500 (AGPL-3.0 License)`")]"
        "[assembly: AssemblyVersion(`"$fileVersion`")]"
        "[assembly: AssemblyFileVersion(`"$fileVersion`")]"
    ) | Set-Content -LiteralPath $Path -Encoding UTF8
}

# Local launcher: starts Windows PowerShell and runs TechFlex-Toolkit.ps1 next to the EXE.
# The manifest asks for admin once at start, as ps2exe's -RequireAdmin did.
Write-Host 'Compiling TechFlex-Toolkit.exe...' -ForegroundColor Cyan
$localInfo = Join-Path $distDir 'LocalLauncherInfo.cs'
New-LauncherInfo -Path $localInfo -Title 'TechFlex Toolkit' -Description 'Bilingual (HE/EN) IT Technician & System Deployment Toolkit'
$cscArgs = @('-nologo', '-target:winexe', '-optimize+', '-r:System.Windows.Forms.dll',
    "-win32manifest:$(Join-Path $root 'launcher\TechFlexLocalLauncher.manifest')", "-out:$outputExe")
if (Test-Path -LiteralPath $iconFile) { $cscArgs += "-win32icon:$iconFile" }
& $csc @cscArgs (Join-Path $root 'launcher\TechFlexLocalLauncher.cs') $localInfo
$code = $LASTEXITCODE
Remove-Item -LiteralPath $localInfo -Force
if ($code -ne 0 -or -not (Test-Path -LiteralPath $outputExe)) { throw "Build failed: $outputExe was not created." }

# Small online launcher: opens PowerShell and runs irm https://dor2500.github.io/tf/ | iex
Write-Host 'Compiling TechFlex-Online.exe...' -ForegroundColor Cyan
$info = Join-Path $distDir 'LauncherInfo.cs'
New-LauncherInfo -Path $info -Title 'TechFlex Online launcher' -Description 'Opens PowerShell and runs irm dor2500.github.io/tf | iex'
$cscArgs = @('-nologo', '-target:winexe', '-optimize+', '-r:System.Windows.Forms.dll', "-out:$onlineExe")
if (Test-Path -LiteralPath $iconFile) { $cscArgs += "-win32icon:$iconFile" }
& $csc @cscArgs (Join-Path $root 'launcher\TechFlexLauncher.cs') $info
$code = $LASTEXITCODE
Remove-Item -LiteralPath $info -Force
if ($code -ne 0) { throw 'Build failed: TechFlex-Online.exe' }
}   # end of compile (skipped with -PackageOnly)

if (-not (Test-Path -LiteralPath $outputExe)) { throw "No $outputExe to package." }

# Assemble portable offline template bundle in dist/TechFlex-Toolkit-Portable.zip
$portableStaging = Join-Path $distDir 'portable_staging'
if (Test-Path -LiteralPath $portableStaging) { Remove-Item -LiteralPath $portableStaging -Recurse -Force }
New-Item -ItemType Directory -Path $portableStaging -Force | Out-Null

Copy-Item -LiteralPath $outputExe -Destination (Join-Path $portableStaging 'TechFlex-Toolkit.exe') -Force
# The local launcher runs this script, so it ships next to the EXE as plain text.
Copy-Item -LiteralPath $inputPs1 -Destination (Join-Path $portableStaging 'TechFlex-Toolkit.ps1') -Force
if (Test-Path -LiteralPath $onlineExe) {
    Copy-Item -LiteralPath $onlineExe -Destination (Join-Path $portableStaging 'TechFlex-Online.exe') -Force
}
Copy-Item -LiteralPath (Join-Path $root 'modules') -Destination (Join-Path $portableStaging 'modules') -Recurse -Force
Copy-Item -LiteralPath (Join-Path $root 'languages') -Destination (Join-Path $portableStaging 'languages') -Recurse -Force
Copy-Item -LiteralPath (Join-Path $root 'assets') -Destination (Join-Path $portableStaging 'assets') -Recurse -Force
New-Item -ItemType Directory -Path (Join-Path $portableStaging 'OfflineApps') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $portableStaging 'OfflineOffice') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $portableStaging 'OfflineISOs') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $portableStaging 'AiMemory') -Force | Out-Null

$portableZip = Join-Path $distDir 'TechFlex-Toolkit-Portable.zip'
if (Test-Path -LiteralPath $portableZip) { Remove-Item -LiteralPath $portableZip -Force }
Compress-Archive -Path (Join-Path $portableStaging '*') -DestinationPath $portableZip -Force
Remove-Item -LiteralPath $portableStaging -Recurse -Force

Write-Host "Build complete:" -ForegroundColor Green
Write-Host "  EXE: $outputExe" -ForegroundColor Green
Write-Host "  ZIP: $portableZip" -ForegroundColor Green

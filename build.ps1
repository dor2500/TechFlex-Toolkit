# build.ps1
# Compiles TechFlex-Toolkit.ps1 into dist/TechFlex-Toolkit.exe using ps2exe and packages a portable offline template.
# -PackageOnly: only rebuilds the ZIP from the EXE files already in dist (used after the EXEs come back signed).

param(
    [string]$Version = '1.14.0',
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

# Ensure ps2exe is installed non-interactively
if (-not (Get-Module -ListAvailable -Name ps2exe)) {
    Write-Host 'Installing ps2exe module for CurrentUser...' -ForegroundColor Cyan
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    if (-not (Get-PackageProvider -Name NuGet -ErrorAction SilentlyContinue)) {
        Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
    }
    if ((Get-PSRepository -Name PSGallery).InstallationPolicy -ne 'Trusted') {
        Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
    }
    Install-Module -Name ps2exe -Scope CurrentUser -Force -AllowClobber -Confirm:$false
}
Import-Module ps2exe -Force

$ps2exeParams = @{
    InputFile    = $inputPs1
    OutputFile   = $outputExe
    NoConsole    = $true
    RequireAdmin = $true
    Title        = 'TechFlex Toolkit'
    Description  = 'Bilingual (HE/EN) IT Technician & System Deployment Toolkit'
    Company      = 'dor2500'
    Product      = $productName
    Copyright    = 'Copyright (c) 2026 dor2500 (AGPL-3.0 License)'
    Version      = $fileVersion
    STA          = $true
}

if (Test-Path -LiteralPath $iconFile) {
    $ps2exeParams['IconFile'] = $iconFile
}

Write-Host 'Compiling TechFlex-Toolkit.exe...' -ForegroundColor Cyan
Invoke-ps2exe @ps2exeParams

if (-not (Test-Path -LiteralPath $outputExe)) {
    throw "Build failed: $outputExe was not created."
}

# Small online launcher: opens PowerShell and runs irm https://dor2500.github.io/tf/ | iex
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (Test-Path -LiteralPath $csc) {
    Write-Host 'Compiling TechFlex-Online.exe...' -ForegroundColor Cyan
    $info = Join-Path $distDir 'LauncherInfo.cs'
    @(
        'using System.Reflection;'
        "[assembly: AssemblyTitle(`"TechFlex Online launcher`")]"
        "[assembly: AssemblyDescription(`"Opens PowerShell and runs irm dor2500.github.io/tf | iex`")]"
        "[assembly: AssemblyCompany(`"dor2500`")]"
        "[assembly: AssemblyProduct(`"$productName`")]"
        "[assembly: AssemblyCopyright(`"Copyright (c) 2026 dor2500 (AGPL-3.0 License)`")]"
        "[assembly: AssemblyVersion(`"$fileVersion`")]"
        "[assembly: AssemblyFileVersion(`"$fileVersion`")]"
    ) | Set-Content -LiteralPath $info -Encoding UTF8
    $cscArgs = @('-nologo', '-target:winexe', '-optimize+', '-r:System.Windows.Forms.dll', "-out:$onlineExe")
    if (Test-Path -LiteralPath $iconFile) { $cscArgs += "-win32icon:$iconFile" }
    & $csc @cscArgs (Join-Path $root 'launcher\TechFlexLauncher.cs') $info
    $code = $LASTEXITCODE
    Remove-Item -LiteralPath $info -Force
    if ($code -ne 0) { throw 'Build failed: TechFlex-Online.exe' }
}
}   # end of compile (skipped with -PackageOnly)

if (-not (Test-Path -LiteralPath $outputExe)) { throw "No $outputExe to package." }

# Assemble portable offline template bundle in dist/TechFlex-Toolkit-Portable.zip
$portableStaging = Join-Path $distDir 'portable_staging'
if (Test-Path -LiteralPath $portableStaging) { Remove-Item -LiteralPath $portableStaging -Recurse -Force }
New-Item -ItemType Directory -Path $portableStaging -Force | Out-Null

Copy-Item -LiteralPath $outputExe -Destination (Join-Path $portableStaging 'TechFlex-Toolkit.exe') -Force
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

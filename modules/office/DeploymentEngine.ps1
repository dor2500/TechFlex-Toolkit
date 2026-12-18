# DeploymentEngine.ps1
# Handles ODT download/extraction and Office installation execution (ODT C2R and Legacy MSI).

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-MicrosoftSignature {
    param([Parameter(Mandatory)][string]$Path)
    $sig = Get-AuthenticodeSignature -FilePath $Path
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
        throw "$Path is not signed by Microsoft. Delete it and try again."
    }
}

function Get-OfficeDownloadUrl {
    # Every address here is on Microsoft's own servers
    param([Parameter(Mandatory)][ValidateSet('Setup', 'Setup2013', 'ServicePack2010x86', 'ServicePack2010x64')][string]$Name)
    switch ($Name) {
        'Setup'              { 'https://officecdn.microsoft.com/pr/wsus/setup.exe' }
        'Setup2013'          { 'https://download.microsoft.com/download/6/2/3/6230f7a2-d8a9-478b-ac5c-57091b632fcf/officedeploymenttool_x86_5031-1000.exe' }
        'ServicePack2010x86' { 'https://download.microsoft.com/download/4/9/9/499a1b0d-6ff3-466e-888e-dc7d7c788a61/officesp2010-kb2687455-fullfile-x86-en-us.exe' }
        'ServicePack2010x64' { 'https://download.microsoft.com/download/1/f/6/1f6654c2-cf7f-49a0-b01c-e278a2fa5d41/officesp2010-kb2687455-fullfile-x64-en-us.exe' }
    }
}

function Save-MicrosoftFile {
    # Downloads to a temporary name first, so an interrupted download is never mistaken for a finished one
    param([Parameter(Mandatory)][string]$Url, [Parameter(Mandatory)][string]$Path)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $partial = "$Path.partial.exe"
    Invoke-WebRequest -Uri $Url -OutFile $partial -UseBasicParsing
    Assert-MicrosoftSignature $partial
    Move-Item -LiteralPath $partial -Destination $Path -Force
}

function Install-OfficeDeploymentTool {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$WorkDir,
        [string]$Engine = 'ODT',
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Message)
        if ($LogCallback) { & $LogCallback $Message }
    }

    if (-not (Test-Path $WorkDir)) {
        New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
    }
    $setupExe = Join-Path $WorkDir 'setup.exe'

    if ($Engine -eq 'ODT2013') {
        # Office 2013 has its own tool; the current one only installs 2016 and later
        if (-not (Test-Path $setupExe)) {
            $package = Join-Path $WorkDir 'officedeploymenttool.exe'
            & $log 'Downloading the Office 2013 deployment tool from Microsoft...'
            Save-MicrosoftFile -Url (Get-OfficeDownloadUrl 'Setup2013') -Path $package
            $extract = Start-Process -FilePath $package -ArgumentList "/quiet /extract:`"$WorkDir`"" -Wait -PassThru
            if ($extract.ExitCode -ne 0) { throw "The deployment tool could not be unpacked (code $($extract.ExitCode))." }
        }
    }
    else {
        # Keep the tool current, but still work offline with the copy from last time
        $fresh = (Test-Path $setupExe) -and (Get-Item $setupExe).LastWriteTime -gt (Get-Date).AddDays(-7)
        if (-not $fresh) {
            & $log "Downloading Microsoft's Office setup..."
            try { Save-MicrosoftFile -Url (Get-OfficeDownloadUrl 'Setup') -Path $setupExe }
            catch {
                if (-not (Test-Path $setupExe)) { throw "Could not download Microsoft's setup. Check the internet connection. $($_.Exception.Message)" }
                & $log 'Could not reach Microsoft. Using the setup downloaded earlier.'
            }
        }
    }

    if (-not (Test-Path $setupExe)) { throw "setup.exe was not found in $WorkDir." }
    Assert-MicrosoftSignature $setupExe
    & $log "Setup is ready, signed by Microsoft (version $((Get-Item $setupExe).VersionInfo.FileVersion))."
    return $setupExe
}

function Test-LegacyOfficeSetup {
    # True when the file is the setup program of the given version (2007 = 12.x, 2010 = 14.x)
    param([string]$Path, [string]$VersionId)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    $major = @{ '2007' = 12; '2010' = 14 }[$VersionId]
    $info = (Get-Item -LiteralPath $Path).VersionInfo
    return $info.FileMajorPart -eq $major -and "$($info.ProductName) $($info.FileDescription)" -match 'Office'
}

function Find-LegacyOfficeSource {
    # Looks for the user's own Office 2007/2010 copy: discs, USB drives and mounted images, then ISO files and unpacked folders
    param([Parameter(Mandatory)][string]$VersionId, [string[]]$Folders)

    if (-not $Folders) {
        foreach ($drive in [System.IO.DriveInfo]::GetDrives()) {
            if ($drive.DriveType -notin 'CDRom', 'Removable', 'Fixed' -or -not $drive.IsReady) { continue }
            $setup = Join-Path $drive.RootDirectory.FullName 'setup.exe'
            if (Test-LegacyOfficeSetup $setup $VersionId) { return $setup }
        }
        $userProfile = [Environment]::GetFolderPath('UserProfile')
        $Folders = @((Join-Path $userProfile 'Downloads'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'))
    }
    foreach ($folder in $Folders) {
        if (-not $folder -or -not (Test-Path -LiteralPath $folder)) { continue }
        foreach ($exe in Get-ChildItem -LiteralPath $folder -Filter 'setup.exe' -File -Recurse -Depth 2 -ErrorAction SilentlyContinue) {
            if (Test-LegacyOfficeSetup $exe.FullName $VersionId) { return $exe.FullName }
        }
        $iso = Get-ChildItem -LiteralPath $folder -Filter '*.iso' -File -Recurse -Depth 1 -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match 'office' -and $_.Name -match $VersionId } | Select-Object -First 1
        if ($iso) { return $iso.FullName }
    }
    return ''
}

function Get-ExeArchitecture {
    param([Parameter(Mandatory)][string]$Path)
    $stream = [System.IO.File]::OpenRead($Path)
    try {
        $reader = [System.IO.BinaryReader]::new($stream)
        $stream.Position = 0x3C
        $stream.Position = $reader.ReadInt32() + 4
        if ($reader.ReadUInt16() -eq 0x8664) { return 'x64' }
        return 'x86'
    }
    finally { $stream.Dispose() }
}

function Install-Office2010ServicePack {
    param([string]$Architecture, [string]$WorkDir, [scriptblock]$LogCallback)
    $file = Join-Path $WorkDir "office2010-sp2-$Architecture.exe"
    if (-not (Test-Path $file)) {
        & $LogCallback 'Downloading Office 2010 Service Pack 2 from Microsoft (about 650 MB)...'
        Save-MicrosoftFile -Url (Get-OfficeDownloadUrl "ServicePack2010$Architecture") -Path $file
    }
    Assert-MicrosoftSignature $file
    & $LogCallback 'Installing Service Pack 2...'
    $code = (Start-Process -FilePath $file -ArgumentList '/quiet /norestart' -Wait -PassThru).ExitCode
    # 17025: already installed
    if ($code -in 0, 17025) { & $LogCallback 'Service Pack 2 is installed.'; return 0 }
    if ($code -eq 3010) { & $LogCallback 'Service Pack 2 is installed. Windows needs a restart.'; return 3010 }
    throw "Office 2010 is installed, but Service Pack 2 stopped with code $code."
}

function Invoke-OfficeDeployment {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('ODT', 'ODT2013', 'MSI')]
        [string]$Engine,

        [Parameter(Mandatory)]
        [string]$XmlContent,

        [ValidateSet('Configure', 'Download')]
        [string]$Mode = 'Configure',

        [string]$MsiSetupPath = '',
        [string]$Architecture = '64',
        [bool]$ServicePack = $false,
        [string]$WorkDir = (Join-Path $env:TEMP 'OfficeInstaller'),
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Message)
        if ($LogCallback) { & $LogCallback $Message }
    }

    if (-not (Test-Path $WorkDir)) {
        New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
    }

    if ($Engine -eq 'MSI') {
        if ([string]::IsNullOrWhiteSpace($MsiSetupPath) -or -not (Test-Path $MsiSetupPath)) {
            throw 'There is no file at that path.'
        }

        $image = $null
        try {
            $source = $MsiSetupPath
            if ([System.IO.Path]::GetExtension($source) -eq '.iso') {
                & $log "Opening $source"
                $image = Mount-DiskImage -ImagePath $source -PassThru
                $letter = ($image | Get-Volume).DriveLetter
                if (-not $letter) { throw "Windows could not open $source." }
                $source = "${letter}:\"
            }
            if (Test-Path -LiteralPath $source -PathType Leaf) { $source = Split-Path $source -Parent }

            # Some Office 2010 discs hold both architectures in separate folders
            $arch = if ($Architecture -eq '32') { 'x86' } else { 'x64' }
            $resolvedSetup = (Join-Path $source "$arch\setup.exe"), (Join-Path $source 'setup.exe') |
                Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
            if (-not $resolvedSetup) { throw "There is no setup.exe in $MsiSetupPath." }

            $msiConfigPath = Join-Path $WorkDir 'config.xml'
            [System.IO.File]::WriteAllText($msiConfigPath, $XmlContent, [System.Text.UTF8Encoding]::new($false))
            & $log "Running: `"$resolvedSetup`" /config `"$msiConfigPath`""
            $code = (Start-Process -FilePath $resolvedSetup -ArgumentList "/config `"$msiConfigPath`"" -Wait -PassThru).ExitCode
            & $log "Office setup exited with code: $code"

            if ($ServicePack -and $code -in 0, 3010) {
                $spCode = Install-Office2010ServicePack -Architecture (Get-ExeArchitecture $resolvedSetup) -WorkDir $WorkDir -LogCallback $log
                if ($spCode -eq 3010) { $code = 3010 }
            }
            return $code
        }
        finally {
            if ($image) { Dismount-DiskImage -ImagePath $MsiSetupPath | Out-Null }
        }
    }

    # Click-to-Run via Office Deployment Tool (2013-2024 / M365)
    if ($Engine -eq 'ODT2013') { $WorkDir = Join-Path $WorkDir '2013' }
    $setupExe = Install-OfficeDeploymentTool -WorkDir $WorkDir -Engine $Engine -LogCallback $LogCallback
    $configXmlPath = Join-Path $WorkDir 'configuration.xml'
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText($configXmlPath, $XmlContent, $utf8NoBom)

    & $log "Saved configuration.xml to $configXmlPath"
    $odtArg = if ($Mode -eq 'Download') { '/download' } else { '/configure' }
    & $log "Running: `"$setupExe`" $odtArg `"$configXmlPath`""
    $doing = if ($Mode -eq 'Download') { 'downloading' } else { 'downloading and installing' }
    & $log "Microsoft's setup is $doing Office. This can take a while."

    $proc = Start-Process -FilePath $setupExe -ArgumentList "$odtArg `"$configXmlPath`"" -PassThru
    $elapsed = 0
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds 5
        $elapsed += 5
        if ($elapsed % 15 -eq 0) {
            & $log "  Microsoft Office $doing in progress... (${elapsed}s elapsed)"
        }
    }
    $proc.WaitForExit()
    & $log "Office setup exited with code: $($proc.ExitCode)"
    return $proc.ExitCode
}

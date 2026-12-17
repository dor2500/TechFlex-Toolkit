# apps.ps1
# Hybrid Software & Microsoft Store installation engine (OfflineApps first, then winget).

function Get-TechFlexAppCatalog {
    return @(
        # Microsoft Store Apps
        [PSCustomObject]@{
            Id          = 'CompanyPortal'
            Name        = 'Company Portal'
            Category    = 'Store'
            WingetId    = '9WZDNCRFJ3PZ'
            Source      = 'msstore'
            SilentArgs  = ''
            FilePattern = '*CompanyPortal*'
        },
        [PSCustomObject]@{
            Id          = 'AdobeReader'
            Name        = 'Adobe Acrobat Reader DC'
            Category    = 'Store'
            WingetId    = 'Adobe.Acrobat.Reader.64-bit'
            Source      = 'winget'
            SilentArgs  = '/sAll /rs /rps /msi /norestart /quiet'
            FilePattern = '*Acrobat*|*Reader*'
        },
        # Essential Freeware
        [PSCustomObject]@{
            Id          = 'Chrome'
            Name        = 'Google Chrome'
            Category    = 'Freeware'
            WingetId    = 'Google.Chrome'
            Source      = 'winget'
            SilentArgs  = '/silent /install'
            FilePattern = '*Chrome*'
        },
        [PSCustomObject]@{
            Id          = '7Zip'
            Name        = '7-Zip'
            Category    = 'Freeware'
            WingetId    = '7zip.7zip'
            Source      = 'winget'
            SilentArgs  = '/S'
            FilePattern = '*7z*'
        },
        [PSCustomObject]@{
            Id          = 'VLC'
            Name        = 'VLC Media Player'
            Category    = 'Freeware'
            WingetId    = 'VideoLAN.VLC'
            Source      = 'winget'
            SilentArgs  = '/L=1033 /S'
            FilePattern = '*vlc*'
        },
        [PSCustomObject]@{
            Id          = 'NotepadPlusPlus'
            Name        = 'Notepad++'
            Category    = 'Freeware'
            WingetId    = 'Notepad++.Notepad++'
            Source      = 'winget'
            SilentArgs  = '/S'
            FilePattern = '*npp*|*notepad*'
        },
        [PSCustomObject]@{
            Id          = 'FoxitReader'
            Name        = 'Foxit PDF Reader'
            Category    = 'Freeware'
            WingetId    = 'Foxit.FoxitReader'
            Source      = 'winget'
            SilentArgs  = '/VERYSILENT /NORESTART'
            FilePattern = '*Foxit*'
        },
        [PSCustomObject]@{
            Id          = 'Everything'
            Name        = 'Everything Search'
            Category    = 'Freeware'
            WingetId    = 'voidtools.Everything'
            Source      = 'winget'
            SilentArgs  = '/S'
            FilePattern = '*Everything*'
        },
        [PSCustomObject]@{
            Id          = 'AnyDesk'
            Name        = 'AnyDesk'
            Category    = 'Freeware'
            WingetId    = 'AnyDeskSoftwareGmbH.AnyDesk'
            Source      = 'winget'
            SilentArgs  = '--install "C:\Program Files (x86)\AnyDesk" --start-with-win --silent'
            FilePattern = '*AnyDesk*'
        },
        [PSCustomObject]@{
            Id          = 'RustDesk'
            Name        = 'RustDesk'
            Category    = 'Freeware'
            WingetId    = 'RustDesk.RustDesk'
            Source      = 'winget'
            SilentArgs  = '--silent-install'
            FilePattern = '*rustdesk*'
        },
        [PSCustomObject]@{
            Id          = 'PuTTY'
            Name        = 'PuTTY'
            Category    = 'Freeware'
            WingetId    = 'PuTTY.PuTTY'
            Source      = 'winget'
            SilentArgs  = '/qn /norestart'
            FilePattern = '*putty*'
        },
        [PSCustomObject]@{
            Id          = 'WinRAR'
            Name        = 'WinRAR'
            Category    = 'Freeware'
            WingetId    = 'RARLab.WinRAR'
            Source      = 'winget'
            SilentArgs  = '/S'
            FilePattern = '*winrar*|*wrar*'
        },
        [PSCustomObject]@{
            Id          = 'Greenshot'
            Name        = 'Greenshot'
            Category    = 'Freeware'
            WingetId    = 'Greenshot.Greenshot'
            Source      = 'winget'
            SilentArgs  = '/VERYSILENT /NORESTART'
            FilePattern = '*Greenshot*'
        }
    )
}

function Find-OfflineInstaller {
    param(
        [Parameter(Mandatory)][psobject]$App,
        [Parameter(Mandatory)][string]$OfflineDir
    )

    if (-not (Test-Path -LiteralPath $OfflineDir)) { return $null }

    $extensions = @('.msi', '.exe', '.msix', '.appx', '.msixbundle', '.appxbundle')

    # 1. Check dedicated subfolder: OfflineApps/<AppId> or OfflineApps/<WingetId>
    foreach ($sub in @($App.Id, $App.WingetId)) {
        $subPath = Join-Path $OfflineDir $sub
        if (Test-Path -LiteralPath $subPath) {
            $file = Get-ChildItem -LiteralPath $subPath -File -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $extensions -contains $_.Extension.ToLowerInvariant() } |
                Select-Object -First 1
            if ($file) { return $file.FullName }
        }
    }

    # 2. Check root OfflineApps matching FilePattern
    $patterns = $App.FilePattern -split '\|'
    $allFiles = Get-ChildItem -LiteralPath $OfflineDir -File -ErrorAction SilentlyContinue |
        Where-Object { $extensions -contains $_.Extension.ToLowerInvariant() }

    foreach ($pat in $patterns) {
        $match = $allFiles | Where-Object { $_.Name -like $pat } | Select-Object -First 1
        if ($match) { return $match.FullName }
    }

    return $null
}

function Get-OfflineRepositorySummary {
    param([Parameter(Mandatory)][string]$OfflineDir)

    if (-not (Test-Path -LiteralPath $OfflineDir)) {
        New-Item -ItemType Directory -Path $OfflineDir -Force | Out-Null
    }

    $extensions = @('.msi', '.exe', '.msix', '.appx', '.msixbundle', '.appxbundle')
    $files = Get-ChildItem -LiteralPath $OfflineDir -File -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $extensions -contains $_.Extension.ToLowerInvariant() }

    $items = foreach ($f in $files) {
        $sizeMb = [math]::Round($f.Length / 1MB, 2)
        [PSCustomObject]@{
            Name         = $f.Name
            RelativePath = $f.FullName.Substring($OfflineDir.Length).TrimStart('\', '/')
            SizeMB       = "$sizeMb MB"
            FullName     = $f.FullName
        }
    }
    return @($items)
}

function Install-ToolkitApp {
    param(
        [Parameter(Mandatory)][psobject]$App,
        [Parameter(Mandatory)][string]$OfflineDir,
        [bool]$ForceOffline = $false,
        [bool]$IsOnline = $true,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log "Preparing installation: $($App.Name) ($($App.WingetId))" 'INFO'

    # Step 1: Check local OfflineApps first
    $localInstaller = Find-OfflineInstaller -App $App -OfflineDir $OfflineDir
    if ($localInstaller) {
        & $log "Found local offline installer: $localInstaller" 'OK'
        $ext = [System.IO.Path]::GetExtension($localInstaller).ToLowerInvariant()
        try {
            if ($ext -in @('.msix', '.appx', '.msixbundle', '.appxbundle')) {
                Add-AppxPackage -Path $localInstaller -ErrorAction Stop
                & $log "Installed AppX/MSIX package: $($App.Name)" 'OK'
                return $true
            }
            elseif ($ext -eq '.msi') {
                $proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList "/i `"$localInstaller`" /qn /norestart" -Wait -PassThru
                if ($proc.ExitCode -in 0, 3010) {
                    & $log "Installed MSI: $($App.Name) (ExitCode: $($proc.ExitCode))" 'OK'
                    return $true
                }
                & $log "MSI exited with code $($proc.ExitCode) for $($App.Name)" 'WARN'
                return $false
            }
            else {
                $args = if ($App.SilentArgs) { $App.SilentArgs } else { '/S' }
                $proc = Start-Process -FilePath $localInstaller -ArgumentList $args -Wait -PassThru
                if ($proc.ExitCode -in 0, 3010) {
                    & $log "Installed EXE: $($App.Name) (ExitCode: $($proc.ExitCode))" 'OK'
                    return $true
                }
                & $log "Installer exited with code $($proc.ExitCode) for $($App.Name)" 'WARN'
                return $false
            }
        }
        catch {
            & $log "Offline install failed for $($App.Name): $($_.Exception.Message)" 'ERR'
            return $false
        }
    }

    # Step 2: Fallback to winget if online and not forced offline
    if ($ForceOffline -or -not $IsOnline) {
        & $log "Offline mode active and no local installer found for $($App.Name) in $OfflineDir." 'ERR'
        return $false
    }

    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        & $log 'winget.exe is not available on this Windows system. Please use OfflineApps.' 'ERR'
        return $false
    }

    $wgArgs = @('install', '--id', $App.WingetId, '--exact', '--accept-package-agreements', '--accept-source-agreements', '--silent')
    if ($App.Source -eq 'msstore') {
        $wgArgs += @('--source', 'msstore')
    }

    & $log "Running: winget $($wgArgs -join ' ')" 'INFO'
    try {
        $output = & $winget.Source @wgArgs 2>&1
        foreach ($line in $output) {
            $t = "$line".Trim()
            if ($t -and $t -notmatch '^[\-\|\\\/]+$') { & $log "  $t" 'INFO' }
        }
        if ($LASTEXITCODE -eq 0) {
            & $log "Successfully installed $($App.Name) via winget." 'OK'
            return $true
        }
        else {
            & $log "winget returned exit code $LASTEXITCODE for $($App.Name)." 'WARN'
            return $false
        }
    }
    catch {
        & $log "winget failed for $($App.Name): $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Save-ToolkitAppOffline {
    param(
        [Parameter(Mandatory)][psobject]$App,
        [Parameter(Mandatory)][string]$OfflineDir,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        & $log 'winget.exe not found. Cannot download offline installers automatically.' 'ERR'
        return $false
    }

    $targetDir = Join-Path $OfflineDir $App.Id
    if (-not (Test-Path -LiteralPath $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }

    $wgArgs = @('download', '--id', $App.WingetId, '--exact', '-d', $targetDir, '--accept-package-agreements', '--accept-source-agreements')
    if ($App.Source -eq 'msstore') {
        $wgArgs += @('--source', 'msstore')
    }

    & $log "Downloading $($App.Name) to $targetDir ..." 'INFO'
    try {
        $output = & $winget.Source @wgArgs 2>&1
        foreach ($line in $output) {
            $t = "$line".Trim()
            if ($t -and $t -notmatch '^[\-\|\\\/]+$') { & $log "  $t" 'INFO' }
        }
        if ($LASTEXITCODE -eq 0) {
            & $log "Downloaded offline package for $($App.Name)." 'OK'
            return $true
        }
        else {
            & $log "winget download exited with $LASTEXITCODE for $($App.Name)." 'WARN'
            return $false
        }
    }
    catch {
        & $log "Download failed for $($App.Name): $($_.Exception.Message)" 'ERR'
        return $false
    }
}

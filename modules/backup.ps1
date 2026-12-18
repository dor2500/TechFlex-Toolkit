# backup.ps1
# Technician Backup & Rescue: User Profile Backup (robocopy /MT:8), System Restore Point,
# Installed Software Inventory export, and Saved Wi-Fi Profiles export.

function Invoke-CreateRestorePoint {
    param(
        [string]$Description = 'TechFlex Toolkit Restore Point',
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }
    & $log "Creating Windows System Restore Point: '$Description'..." 'INFO'
    try {
        Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        & $log 'System Restore Point created successfully.' 'OK'
    }
    catch {
        & $log "Restore point creation notice: $($_.Exception.Message)" 'WARN'
    }
}

function Invoke-UserProfileBackup {
    param(
        [Parameter(Mandatory)][string]$TargetRoot,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $destBase = Join-Path $TargetRoot ("TechFlex-Backup-$($env:COMPUTERNAME)-$(Get-Date -Format 'yyyyMMdd-HHmm')")
    New-Item -ItemType Directory -Path $destBase -Force | Out-Null
    & $log "Starting User Profile Backup to $destBase ..." 'INFO'

    $userHome = [Environment]::GetFolderPath('UserProfile')
    foreach ($folder in @('Desktop', 'Documents', 'Downloads', 'Pictures')) {
        $src = Join-Path $userHome $folder
        $dst = Join-Path $destBase $folder
        if (Test-Path -LiteralPath $src) {
            & $log "Backing up $folder ..." 'INFO'
            & robocopy.exe $src $dst /E /MT:8 /R:1 /W:1 /NP /NFL /NDL | Out-Null
            & $log "  Completed: $folder" 'OK'
        }
    }

    # Chrome Bookmarks if present
    $chromeBm = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data\Default\Bookmarks'
    if (Test-Path -LiteralPath $chromeBm) {
        Copy-Item -LiteralPath $chromeBm -Destination (Join-Path $destBase 'Chrome-Bookmarks.json') -Force -ErrorAction SilentlyContinue
        & $log 'Backed up Chrome Bookmarks.' 'OK'
    }

    # Microsoft Edge Bookmarks if present
    $edgeBm = Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data\Default\Bookmarks'
    if (Test-Path -LiteralPath $edgeBm) {
        Copy-Item -LiteralPath $edgeBm -Destination (Join-Path $destBase 'Edge-Bookmarks.json') -Force -ErrorAction SilentlyContinue
        & $log 'Backed up Microsoft Edge Bookmarks.' 'OK'
    }

    # Firefox profiles places.sqlite if present
    $ffRoot = Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles'
    if (Test-Path -LiteralPath $ffRoot) {
        Get-ChildItem -LiteralPath $ffRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $places = Join-Path $_.FullName 'places.sqlite'
            if (Test-Path -LiteralPath $places) {
                Copy-Item -LiteralPath $places -Destination (Join-Path $destBase "Firefox-$($_.Name)-places.sqlite") -Force -ErrorAction SilentlyContinue
                & $log "Backed up Firefox bookmarks ($($_.Name))." 'OK'
            }
        }
    }

    & $log "User Profile Backup finished: $destBase" 'OK'
    return $destBase
}

function Export-InstalledAppsList {
    param(
        [Parameter(Mandatory)][string]$OutCsvPath,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log 'Collecting installed software inventory from Registry...' 'INFO'
    $paths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $apps = Get-ItemProperty $paths -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName } |
        Select-Object DisplayName, DisplayVersion, Publisher, InstallDate |
        Sort-Object DisplayName -Unique

    $apps | Export-Csv -Path $OutCsvPath -NoTypeInformation -Encoding UTF8
    & $log "Exported $($apps.Count) installed applications to $OutCsvPath" 'OK'
    return $OutCsvPath
}

function Export-WifiProfilesBackup {
    param(
        [Parameter(Mandatory)][string]$OutTxtPath,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log 'Exporting saved Wi-Fi profiles...' 'INFO'
    $profiles = @(& netsh.exe wlan show profiles 2>$null | Select-String ':\s+(.+)$' | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() })
    $sb = [System.Text.StringBuilder]::new()
    foreach ($p in $profiles) {
        $detail = (& netsh.exe wlan show profile name="$p" key=clear 2>$null) | Out-String
        $key = if ($detail -match 'Key Content\s*:\s*(.+)') { $Matches[1].Trim() } else { '(None / Open)' }
        [void]$sb.AppendLine("SSID: $p | Key: $key")
    }
    [System.IO.File]::WriteAllText($OutTxtPath, $sb.ToString(), [System.Text.UTF8Encoding]::new($true))
    if ($profiles.Count -eq 0) {
        & $log 'No saved Wi-Fi profiles found (or no WLAN adapter present).' 'INFO'
    }
    else {
        & $log "Exported $($profiles.Count) Wi-Fi profile(s) to $OutTxtPath" 'OK'
    }
    return $OutTxtPath
}

function Export-BitLockerRecoveryKeys {
    param(
        [Parameter(Mandatory)][string]$OutTxtPath,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    if (-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)) {
        & $log 'BitLocker cmdlets are unavailable on this Windows edition.' 'WARN'
        return $null
    }
    & $log 'Exporting BitLocker recovery keys...' 'INFO'
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("TechFlex BitLocker Recovery Backup | Host: $env:COMPUTERNAME | Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    $found = 0
    try {
        foreach ($vol in @(Get-BitLockerVolume -ErrorAction Stop)) {
            $rec = @($vol.KeyProtector | Where-Object { $_.KeyProtectorType -eq 'RecoveryPassword' })
            foreach ($kp in $rec) {
                $found++
                [void]$sb.AppendLine("Mount: $($vol.MountPoint) | ID: $($kp.KeyProtectorId) | Key: $($kp.RecoveryPassword)")
            }
        }
        [System.IO.File]::WriteAllText($OutTxtPath, $sb.ToString(), [System.Text.UTF8Encoding]::new($true))
        if ($found -gt 0) {
            & $log "Exported $found BitLocker recovery key(s) to $OutTxtPath" 'OK'
        } else {
            & $log 'No BitLocker RecoveryPassword protectors found on any volume.' 'INFO'
        }
        return $OutTxtPath
    }
    catch {
        & $log "BitLocker export error: $($_.Exception.Message)" 'ERR'
        return $null
    }
}

function Export-WingetBundleJson {
    param(
        [Parameter(Mandatory)][string]$OutJsonPath,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $wg) {
        & $log 'winget.exe not found; cannot export winget bundle.' 'ERR'
        return $null
    }
    & $log "Exporting installed packages via winget export -> $OutJsonPath ..." 'INFO'
    & $wg.Source export -o "$OutJsonPath" --accept-source-agreements 2>&1 | Out-Null
    if (Test-Path -LiteralPath $OutJsonPath) {
        & $log "Exported winget package manifest to $OutJsonPath" 'OK'
        return $OutJsonPath
    }
    & $log "winget export failed (ExitCode: $LASTEXITCODE)." 'WARN'
    return $null
}

function Export-MappedDrivesAndPrinters {
    param(
        [Parameter(Mandatory)][string]$OutTxtPath,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log 'Exporting mapped network drives, printers & Windows license info...' 'INFO'
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("TechFlex Migration Inventory | Host: $env:COMPUTERNAME | Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    [void]$sb.AppendLine('--- MAPPED NETWORK DRIVES ---')
    try {
        $maps = @(Get-SmbMapping -ErrorAction SilentlyContinue)
        if ($maps.Count -eq 0) { [void]$sb.AppendLine('  (None)') }
        foreach ($m in $maps) { [void]$sb.AppendLine("  $($m.LocalPath) -> $($m.RemotePath) ($($m.Status))") }
    } catch { }
    [void]$sb.AppendLine('--- PRINTERS ---')
    try {
        foreach ($pr in @(Get-Printer -ErrorAction SilentlyContinue)) {
            [void]$sb.AppendLine("  $($pr.Name) | Port: $($pr.PortName) | Driver: $($pr.DriverName)")
        }
    } catch { }
    [void]$sb.AppendLine('--- WINDOWS LICENSE / OA3 KEY ---')
    try {
        $oa3 = (Get-CimInstance -ClassName SoftwareLicensingService -ErrorAction SilentlyContinue).OA3xOriginalProductKey
        $lic = Get-CimInstance -ClassName SoftwareLicensingProduct -ErrorAction SilentlyContinue | Where-Object { $_.PartialProductKey -and $_.ApplicationId -eq '55c92734-d682-4d71-983e-d6ec3f16059f' } | Select-Object -First 1
        if ($lic) { [void]$sb.AppendLine("  Status: $($lic.LicenseStatus) | PartialKey: $($lic.PartialProductKey) | Desc: $($lic.Description)") }
        if ($oa3) { [void]$sb.AppendLine("  UEFI OA3 Embedded Key: $oa3") }
    } catch { }
    [System.IO.File]::WriteAllText($OutTxtPath, $sb.ToString(), [System.Text.UTF8Encoding]::new($true))
    & $log "Exported drives, printers & license to $OutTxtPath" 'OK'
    return $OutTxtPath
}

function Invoke-PreFormatRescueBundle {
    param(
        [Parameter(Mandatory)][string]$TargetRoot,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $bundleDir = Join-Path $TargetRoot ("TechFlex-PreFormat-$($env:COMPUTERNAME)-$(Get-Date -Format 'yyyyMMdd-HHmm')")
    New-Item -ItemType Directory -Path $bundleDir -Force | Out-Null
    & $log "=== Starting Full Pre-Format Rescue Bundle -> $bundleDir ===" 'INFO'
    Invoke-UserProfileBackup -TargetRoot $bundleDir -LogCallback $LogCallback | Out-Null
    Export-InstalledAppsList -OutCsvPath (Join-Path $bundleDir 'InstalledApps.csv') -LogCallback $LogCallback | Out-Null
    Export-WifiProfilesBackup -OutTxtPath (Join-Path $bundleDir 'WifiProfiles.txt') -LogCallback $LogCallback | Out-Null
    Export-BitLockerRecoveryKeys -OutTxtPath (Join-Path $bundleDir 'BitLockerRecoveryKeys.txt') -LogCallback $LogCallback | Out-Null
    Export-WingetBundleJson -OutJsonPath (Join-Path $bundleDir 'winget-packages.json') -LogCallback $LogCallback | Out-Null
    Export-MappedDrivesAndPrinters -OutTxtPath (Join-Path $bundleDir 'Drives-Printers-License.txt') -LogCallback $LogCallback | Out-Null
    if (Get-Command Invoke-BackupAllDrivers -ErrorAction SilentlyContinue) {
        Invoke-BackupAllDrivers -DestinationDir (Join-Path $bundleDir 'Drivers') -LogCallback $LogCallback
    }
    & $log "=== Full Pre-Format Rescue Bundle Complete: $bundleDir ===" 'OK'
    return $bundleDir
}

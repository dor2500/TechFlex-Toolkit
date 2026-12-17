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
    & $log "Exported $($profiles.Count) Wi-Fi profile(s) to $OutTxtPath" 'OK'
    return $OutTxtPath
}

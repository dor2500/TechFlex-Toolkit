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
        $srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        if (Test-Path -LiteralPath $srKey) {
            try { New-ItemProperty -Path $srKey -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null } catch { }
        }
        Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        & $log 'System Restore Point created successfully.' 'OK'
        return $true
    }
    catch {
        & $log "Restore point creation notice: $($_.Exception.Message)" 'WARN'
        return $false
    }
}

function Get-TechFlexRestorePoints {
    [CmdletBinding()]
    param()
    $enabled = $false
    try {
        $vss = @(Get-CimInstance -Namespace 'root/default' -ClassName 'SystemRestoreConfig' -ErrorAction SilentlyContinue)
        if ($vss -and $vss[0].RPSessionInterval -ge 0) { }
    } catch { }
    try {
        $cfgKey = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -ErrorAction SilentlyContinue
        if ($cfgKey -and ($cfgKey.RPSessionInterval -gt 0 -or $cfgKey.DisableSR -eq 0)) { $enabled = $true }
    } catch { }
    $points = [System.Collections.Generic.List[PSCustomObject]]::new()
    try {
        $raw = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Sort-Object -Property SequenceNumber -Descending)
        if ($raw.Count -gt 0) { $enabled = $true }
        foreach ($rp in $raw) {
            $dtStr = ''
            try {
                if ($rp.CreationTime) {
                    $dt = [System.Management.ManagementDateTimeConverter]::ToDateTime([string]$rp.CreationTime)
                    $dtStr = $dt.ToString('yyyy-MM-dd HH:mm')
                }
            } catch { $dtStr = [string]$rp.CreationTime }
            $typeTxt = switch ([int]$rp.RestorePointType) {
                0 { 'Application Install' }
                1 { 'Application Uninstall' }
                10 { 'Device Driver Install' }
                12 { 'Modify Settings' }
                13 { 'Cancelled Operation' }
                16 { 'Windows Update' }
                default { "Type $($rp.RestorePointType)" }
            }
            $points.Add([PSCustomObject]@{
                SequenceNumber = [int]$rp.SequenceNumber
                Description    = [string]$rp.Description
                Type           = $typeTxt
                CreatedAt      = $dtStr
            })
        }
    } catch { }
    return [PSCustomObject]@{
        ProtectionEnabled = $enabled
        Points            = $points.ToArray()
    }
}

function Open-TechFlexSystemRestore {
    [CmdletBinding()]
    param(
        [ValidateSet('Wizard', 'Protection')]
        [string]$Mode = 'Wizard',
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    try {
        Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue
        $exe = if ($Mode -eq 'Protection') { 'SystemPropertiesProtection.exe' } else { 'rstrui.exe' }
        Start-Process -FilePath $exe -ErrorAction Stop
        & $log "Launched Windows utility: $exe" 'OK'
        return $true
    } catch {
        & $log "Could not launch Windows System Restore: $($_.Exception.Message)" 'ERR'
        return $false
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
        $lic = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationId='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue | Select-Object -First 1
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

function Show-TechFlexRestoreManagerDialog {
    param(
        [bool]$Hebrew = $false,
        $OwnerWindow = $null,
        [hashtable]$Palette = $null,
        [scriptblock]$LogCallback = $null
    )
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $t = { param([string]$En, [string]$He) if ($Hebrew) { $He } else { $En } }.GetNewClosure()
    $bgWin   = if ($Palette -and $Palette.BgWindow) { $Palette.BgWindow } else { '#0F131D' }
    $bgCard  = if ($Palette -and $Palette.BgSurfaceAlt) { $Palette.BgSurfaceAlt } else { '#161C2B' }
    $bgIn    = if ($Palette -and $Palette.BgInput) { $Palette.BgInput } else { '#0B0F17' }
    $fgMain  = if ($Palette -and $Palette.TextPrimary) { $Palette.TextPrimary } else { '#F1F5F9' }
    $fgMuted = if ($Palette -and $Palette.TextMuted) { $Palette.TextMuted } else { '#94A3B8' }
    $brd     = if ($Palette -and $Palette.BorderBrushSubtle) { $Palette.BorderBrushSubtle } else { '#263147' }

    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$([System.Security.SecurityElement]::Escape((& $t 'Windows System Restore Center' 'מרכז שחזור מערכת ונקודות הגנה')))"
        Width="740" Height="520" MinWidth="600" MinHeight="420" WindowStartupLocation="CenterOwner"
        Background="$bgWin" Foreground="$fgMain" ResizeMode="CanResize">
    <Grid Margin="16" FlowDirection="$(if ($Hebrew) { 'RightToLeft' } else { 'LeftToRight' })">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <Border Grid.Row="0" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="10" Padding="12" Margin="0,0,0,10">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Text="&#xE777;" FontFamily="Segoe MDL2 Assets" FontSize="22" Foreground="#6EE7B7" VerticalAlignment="Center" Margin="0,0,10,0"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Windows System Restore &amp; Protection' 'שחזור מערכת ונקודות הגנה ב-Windows')))" FontSize="15" FontWeight="Bold" Foreground="#FFFFFF"/>
                    <TextBlock x:Name="TxtSrStatus" Text="..." FontSize="12" Foreground="#D1FAE5" Margin="0,2,0,0" TextWrapping="Wrap"/>
                </StackPanel>
                <Button x:Name="BtnSrEnable" Grid.Column="2" Content="$([System.Security.SecurityElement]::Escape((& $t 'Enable on C:' 'הפעל הגנת מערכת')))" Background="#10B981" Foreground="#FFFFFF" BorderThickness="0" Padding="12,7" Cursor="Hand"/>
            </Grid>
        </Border>

        <Border Grid.Row="1" Background="$bgCard" BorderBrush="$brd" BorderThickness="1" CornerRadius="10" Padding="10" Margin="0,0,0,10">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBox x:Name="TxtSrDesc" Height="32" Padding="8,0" VerticalContentAlignment="Center" Background="$bgIn" Foreground="$fgMain" BorderBrush="$brd" Text="$([System.Security.SecurityElement]::Escape("TechFlex Manual Point $(Get-Date -Format 'yyyy-MM-dd HH:mm')"))"/>
                <Button x:Name="BtnSrCreate" Grid.Column="1" Content="$([System.Security.SecurityElement]::Escape((& $t '+ Create Restore Point Now' '+ צור נקודת שחזור עכשיו')))" Background="#059669" Foreground="#FFFFFF" FontWeight="Bold" BorderThickness="0" Padding="14,7" Margin="8,0,0,0" Cursor="Hand"/>
            </Grid>
        </Border>

        <DataGrid x:Name="GridSrPoints" Grid.Row="2" AutoGenerateColumns="False" IsReadOnly="True" CanUserAddRows="False"
                  Background="$bgIn" Foreground="$fgMain" RowBackground="$bgCard" AlternatingRowBackground="$bgWin"
                  BorderBrush="$brd" BorderThickness="1" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="$brd"
                  HeadersVisibility="Column" ColumnHeaderHeight="28" RowHeight="28" FlowDirection="LeftToRight">
            <DataGrid.Columns>
                <DataGridTextColumn Header="#" Binding="{Binding SequenceNumber}" Width="54"/>
                <DataGridTextColumn Header="Description" Binding="{Binding Description}" Width="2*"/>
                <DataGridTextColumn Header="Type" Binding="{Binding Type}" Width="140"/>
                <DataGridTextColumn Header="Created" Binding="{Binding CreatedAt}" Width="135"/>
            </DataGrid.Columns>
        </DataGrid>

        <Grid Grid.Row="3" Margin="0,10,0,0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <WrapPanel Grid.Column="0">
                <Button x:Name="BtnSrRstrui" Content="$([System.Security.SecurityElement]::Escape((& $t 'Launch System Restore (rstrui.exe)' 'הפעל אשף שחזור מערכת (rstrui)')))" Background="#2563EB" Foreground="#FFFFFF" FontWeight="SemiBold" BorderThickness="0" Padding="12,8" Margin="0,0,8,0" Cursor="Hand"/>
                <Button x:Name="BtnSrProps" Content="$([System.Security.SecurityElement]::Escape((& $t 'Protection Settings' 'הגדרות נפח והגנה')))" Background="$bgCard" Foreground="$fgMain" BorderBrush="$brd" BorderThickness="1" Padding="12,8" Cursor="Hand"/>
            </WrapPanel>
            <Button x:Name="BtnSrClose" Grid.Column="1" Content="$([System.Security.SecurityElement]::Escape((& $t 'Close' 'סגור')))" Background="$bgCard" Foreground="$fgMain" BorderBrush="$brd" BorderThickness="1" Padding="14,8" Cursor="Hand"/>
        </Grid>
    </Grid>
</Window>
"@
    $dlg = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new([xml]$xaml))
    if ($OwnerWindow) { $dlg.Owner = $OwnerWindow }
    $cStatus = $dlg.FindName('TxtSrStatus')
    $cEnable = $dlg.FindName('BtnSrEnable')
    $cDesc   = $dlg.FindName('TxtSrDesc')
    $cCreate = $dlg.FindName('BtnSrCreate')
    $cGrid   = $dlg.FindName('GridSrPoints')
    $cRstrui = $dlg.FindName('BtnSrRstrui')
    $cProps  = $dlg.FindName('BtnSrProps')
    $cClose  = $dlg.FindName('BtnSrClose')

    $reload = {
        $info = Get-TechFlexRestorePoints
        $cGrid.ItemsSource = @($info.Points)
        if ($info.ProtectionEnabled -or $info.Points.Count -gt 0) {
            $cStatus.Text = & $t "System Protection is Active · $($info.Points.Count) restore point(s) available." "הגנת המערכת פעילה · נמצאו $($info.Points.Count) נקודות שחזור זמינות."
            $cEnable.Visibility = 'Collapsed'
        } else {
            $cStatus.Text = & $t "System Protection appears disabled or has 0 points on C: — click Enable before making system changes." "הגנת המערכת כבויה או שאין נקודות שחזור — מומלץ להפעיל לפני שינויי מערכת."
            $cEnable.Visibility = 'Visible'
        }
    }.GetNewClosure()
    & $reload

    $cEnable.Add_Click({
        try { Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue } catch { }
        & $reload
    }.GetNewClosure())
    $cCreate.Add_Click({
        $dTxt = if ($cDesc.Text.Trim()) { $cDesc.Text.Trim() } else { 'TechFlex Manual Restore Point' }
        $cCreate.IsEnabled = $false
        $ok = Invoke-CreateRestorePoint -Description $dTxt -LogCallback $LogCallback
        $cCreate.IsEnabled = $true
        & $reload
        if ($ok) {
            [System.Windows.MessageBox]::Show((& $t 'System Restore Point created!' 'נקודת השחזור נוצרה בהצלחה!'), 'TechFlex Toolkit', 'OK', 'Information') | Out-Null
        }
    }.GetNewClosure())
    $cRstrui.Add_Click({ Open-TechFlexSystemRestore -Mode 'Wizard' -LogCallback $LogCallback | Out-Null }.GetNewClosure())
    $cProps.Add_Click({ Open-TechFlexSystemRestore -Mode 'Protection' -LogCallback $LogCallback | Out-Null }.GetNewClosure())
    $cClose.Add_Click({ $dlg.Close() }.GetNewClosure())
    $dlg.ShowDialog() | Out-Null
}

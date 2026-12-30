# firstsetup.ps1
# First Setup Wizard: one-click preparation of a new/customer PC.
# Profiles (Home / Office / Gaming), preview with per-step checkboxes,
# every step skippable, a failed step never stops the rest, live log,
# and a customer summary report at the end.
# Builds on existing modules: drivers.ps1 (Invoke-AutoInstallDrivers),
# debloat.ps1 (Invoke-WindowsDebloat), backup.ps1 (restore point),
# security.ps1 (Get-SecurityStatusSummary), winget for base apps.

function Get-FirstSetupProfiles {
    return @(
        [PSCustomObject]@{
            Id = 'home'; En = 'Home customer'; He = 'לקוח ביתי'
            Apps = @('Google.Chrome', 'VideoLAN.VLC', '7zip.7zip', 'Adobe.Acrobat.Reader.64-bit', 'Zoom.Zoom')
            Debloat = $true; GamingTweaks = $false
        },
        [PSCustomObject]@{
            Id = 'office'; En = 'Office'; He = 'משרד'
            Apps = @('Google.Chrome', '7zip.7zip', 'Adobe.Acrobat.Reader.64-bit', 'Zoom.Zoom', 'Microsoft.Teams', 'VideoLAN.VLC')
            Debloat = $true; GamingTweaks = $false
        },
        [PSCustomObject]@{
            Id = 'gaming'; En = 'Gaming'; He = 'גיימינג'
            Apps = @('Google.Chrome', 'VideoLAN.VLC', '7zip.7zip', 'Valve.Steam', 'Discord.Discord')
            Debloat = $true; GamingTweaks = $true
        }
    )
}

function Get-FirstSetupSteps {
    # Ordered step definitions shown in the preview. Default = checked.
    return @(
        [PSCustomObject]@{ Id = 'restore';  En = 'Create a System Restore Point'; He = 'יצירת נקודת שחזור'; Default = $true },
        [PSCustomObject]@{ Id = 'drivers';  En = 'Windows Update + drivers (OEM tool first, no SDIO)'; He = 'Windows Update + דרייברים (יצרן קודם, בלי SDIO)'; Default = $true },
        [PSCustomObject]@{ Id = 'apps';     En = 'Install base apps for the profile (winget)'; He = 'התקנת תוכנות בסיס לפרופיל (winget)'; Default = $true },
        [PSCustomObject]@{ Id = 'debloat';  En = 'Remove pre-installed bloatware'; He = 'הסרת תוכנות מיותרות מותקנות מראש'; Default = $true },
        [PSCustomObject]@{ Id = 'settings'; En = 'Settings: file extensions, NumLock, performance, no Start ads'; He = 'הגדרות: סיומות קבצים, NumLock, ביצועים, בלי פרסומות בהתחל'; Default = $true },
        [PSCustomObject]@{ Id = 'health';   En = 'Health check: disk, battery, BitLocker, Defender'; He = 'בדיקת בריאות: דיסק, סוללה, BitLocker, Defender'; Default = $true }
    )
}

function Invoke-FirstSetupSettings {
    param([bool]$GamingTweaks = $false, [scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $changed = @()
    $setReg = {
        param($Path, $Name, $Value, $Label)
        try {
            if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
            Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type DWord -Force -ErrorAction Stop
            $script:fsChanged += $Label
        } catch { & $log "Setting failed ($Label): $($_.Exception.Message)" 'WARN' }
    }
    $script:fsChanged = @()
    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    & $setReg $adv 'HideFileExt' 0 'Show file extensions'
    & $setReg 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' 2 'NumLock on at sign-in'
    & $setReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338388Enabled' 0 'No Start menu suggestions'
    & $setReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SystemPaneSuggestionsEnabled' 0 'No Start pane suggestions'
    & $setReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0 'No Start recommendations'
    try {
        # Balanced/High-performance: use the built-in high performance scheme GUID.
        & powercfg.exe /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>&1 | Out-Null
        $script:fsChanged += 'High performance power plan'
    } catch { & $log "Power plan: $($_.Exception.Message)" 'WARN' }
    if ($GamingTweaks) {
        & $setReg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1 'Game Mode on'
        & $setReg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0 'Game DVR background recording off'
    }
    foreach ($c in $script:fsChanged) { & $log "Setting applied: $c" 'OK' }
    return $script:fsChanged
}

function Invoke-FirstSetupHealthCheck {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $lines = @()
    try {
        foreach ($d in (Get-PhysicalDisk -ErrorAction Stop)) {
            $lines += "Disk $($d.FriendlyName): health $($d.HealthStatus), $($d.MediaType), $([math]::Round($d.Size/1GB)) GB"
        }
    } catch { $lines += "Disk health unavailable: $($_.Exception.Message)" }
    try {
        $bat = Get-CimInstance Win32_Battery -ErrorAction Stop
        if ($bat) { $lines += "Battery: $($bat.EstimatedChargeRemaining)% charge, status $($bat.BatteryStatus)" }
        else { $lines += 'Battery: none (desktop)' }
    } catch { $lines += 'Battery: none detected' }
    try {
        if (Get-Command Get-SecurityStatusSummary -ErrorAction SilentlyContinue) {
            foreach ($row in (Get-SecurityStatusSummary)) {
                $lines += ($row.PSObject.Properties | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ', '
            }
        }
    } catch { $lines += "Security status unavailable: $($_.Exception.Message)" }
    foreach ($l in $lines) { & $log $l 'INFO' }
    return $lines
}

function Invoke-FirstSetupWizard {
    param(
        [ValidateSet('home', 'office', 'gaming')][string]$Profile = 'home',
        [string[]]$Steps = @('restore', 'drivers', 'apps', 'debloat', 'settings', 'health'),
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $prof = Get-FirstSetupProfiles | Where-Object { $_.Id -eq $Profile } | Select-Object -First 1
    $report = [ordered]@{ Profile = $prof.En; Installed = @(); Removed = @(); Changed = @(); Health = @(); Failed = @(); Skipped = @() }
    & $log "=== First Setup Wizard: $($prof.En) / $($prof.He) ===" 'INFO'

    foreach ($step in (Get-FirstSetupSteps)) {
        if ($Steps -notcontains $step.Id) {
            $report.Skipped += $step.En
            & $log "Skipped: $($step.En)" 'WARN'
            continue
        }
        & $log "--- $($step.En) ---" 'INFO'
        try {
            switch ($step.Id) {
                'restore' {
                    if (Get-Command Invoke-CreateRestorePoint -ErrorAction SilentlyContinue) {
                        Invoke-CreateRestorePoint -Description 'TechFlex First Setup' -LogCallback $LogCallback
                    } else { throw 'Restore point function not loaded' }
                    $report.Changed += 'System Restore Point created'
                }
                'drivers' {
                    # OEM tool first, Windows Update WHQL, SDIO off by default.
                    # BIOS approval prompt is inside Invoke-AutoInstallDrivers.
                    $res = Invoke-AutoInstallDrivers -CreateRestorePoint:$false -UseWindowsUpdate:$true -UseOemTool:$true -InstallOemToolIfMissing:$true -UseSdioFallback:$false -LogCallback $LogCallback
                    if ($res -and $res.RebootRequired) { $report.Changed += 'Drivers installed (restart required)' }
                    else { $report.Changed += 'Drivers checked/installed via OEM + Windows Update' }
                }
                'apps' {
                    foreach ($appId in $prof.Apps) {
                        & $log "Installing $appId ..." 'INFO'
                        try {
                            $out = & winget.exe install --id $appId --exact --silent --accept-package-agreements --accept-source-agreements 2>&1
                            if ($LASTEXITCODE -eq 0) { $report.Installed += $appId; & $log "Installed: $appId" 'OK' }
                            elseif ("$out" -match 'already installed|No available upgrade') { $report.Installed += "$appId (already present)"; & $log "Already present: $appId" 'OK' }
                            else { $report.Failed += "App $appId (winget exit $LASTEXITCODE)"; & $log "winget failed for $appId (exit $LASTEXITCODE)" 'WARN' }
                        } catch { $report.Failed += "App $appId"; & $log "App $appId failed: $($_.Exception.Message)" 'WARN' }
                    }
                }
                'debloat' {
                    Invoke-WindowsDebloat -RemoveBloatApps:$true -DisableTelemetry:$false -DisableBingAndAds:$true -ClassicContextAndExtensions:$false -LogCallback $LogCallback
                    $report.Removed += 'Pre-installed bloatware (Clipchamp, Bing apps, Solitaire, Xbox overlay, etc.)'
                }
                'settings' {
                    $report.Changed += @(Invoke-FirstSetupSettings -GamingTweaks:$prof.GamingTweaks -LogCallback $LogCallback)
                }
                'health' {
                    $report.Health += @(Invoke-FirstSetupHealthCheck -LogCallback $LogCallback)
                }
            }
        } catch {
            $report.Failed += "$($step.En): $($_.Exception.Message)"
            & $log "Step failed, continuing: $($step.En) - $($_.Exception.Message)" 'WARN'
        }
    }

    # Customer summary report
    $stamp = Get-Date -Format 'yyyyMMdd-HHmm'
    $dir = Join-Path $env:USERPROFILE 'Documents\TechFlex-Reports'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $path = Join-Path $dir "first-setup-$($env:COMPUTERNAME)-$stamp.txt"
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("TechFlex First Setup Report / דוח התקנה ראשונית")
    [void]$sb.AppendLine("PC: $env:COMPUTERNAME | Profile: $($prof.En) / $($prof.He) | $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    foreach ($sec in 'Installed', 'Removed', 'Changed', 'Health', 'Skipped', 'Failed') {
        [void]$sb.AppendLine("`r`n[$sec]")
        if (@($report[$sec]).Count) { foreach ($i in $report[$sec]) { [void]$sb.AppendLine("- $i") } }
        else { [void]$sb.AppendLine('- (none)') }
    }
    [void]$sb.AppendLine("`r`nPlease restart the PC to finish applying drivers and settings. / נא להפעיל מחדש את המחשב לסיום התקנת הדרייברים וההגדרות.")
    Set-Content -LiteralPath $path -Value $sb.ToString() -Encoding UTF8
    & $log "Report saved: $path" 'OK'
    & $log 'First Setup finished. Please restart the PC. / ההתקנה הראשונית הסתיימה, נא להפעיל מחדש.' 'OK'
    return [PSCustomObject]@{ ReportPath = $path; Report = $report }
}

function Show-FirstSetupWizard {
    param([scriptblock]$LogCallback, [bool]$Hebrew = $false)
    Add-Type -AssemblyName PresentationFramework
    $profiles = Get-FirstSetupProfiles
    $steps = Get-FirstSetupSteps
    $title = if ($Hebrew) { 'אשף התקנה ראשונית' } else { 'First Setup Wizard' }
    $win = New-Object System.Windows.Window
    $win.Title = $title; $win.Width = 520; $win.SizeToContent = 'Height'
    $win.WindowStartupLocation = 'CenterScreen'
    $panel = New-Object System.Windows.Controls.StackPanel
    $panel.Margin = '16'
    $combo = New-Object System.Windows.Controls.ComboBox
    foreach ($p in $profiles) { [void]$combo.Items.Add($(if ($Hebrew) { $p.He } else { $p.En })) }
    $combo.SelectedIndex = 0
    [void]$panel.Children.Add($combo)
    $checks = @{}
    foreach ($s in $steps) {
        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Content = if ($Hebrew) { $s.He } else { $s.En }
        $cb.IsChecked = $s.Default; $cb.Margin = '0,8,0,0'
        $checks[$s.Id] = $cb
        [void]$panel.Children.Add($cb)
    }
    $btn = New-Object System.Windows.Controls.Button
    $btn.Content = if ($Hebrew) { 'התחל התקנה ראשונית' } else { 'Start First Setup' }
    $btn.Margin = '0,16,0,0'; $btn.Padding = '12,8'
    $script:fsChoice = $null
    $btn.Add_Click({
        $script:fsChoice = @{
            Profile = $profiles[$combo.SelectedIndex].Id
            Steps = @($steps | Where-Object { $checks[$_.Id].IsChecked } | ForEach-Object { $_.Id })
        }
        $win.Close()
    })
    [void]$panel.Children.Add($btn)
    $win.Content = $panel
    [void]$win.ShowDialog()
    if ($script:fsChoice) {
        Invoke-FirstSetupWizard -Profile $script:fsChoice.Profile -Steps $script:fsChoice.Steps -LogCallback $LogCallback | Out-Null
    }
}

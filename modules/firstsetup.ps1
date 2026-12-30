# firstsetup.ps1
# First Setup Wizard: interactive preparation of a new/customer PC.
# Provides a rich selection dialog for:
# - Profile presets (Home / Office / Gaming) + granular debloat & settings checkboxes
# - Live software picker powered by winstall (popular catalog, live search, winstall.app import)
# - Automatic Microsoft Office detection + full Office install configurator (all 105+ languages)
# - Automatic temporary file cleanup on wizard close and optional ephemeral online install cleanup on app exit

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
    # Ordered step definitions shown in the wizard.
    return @(
        [PSCustomObject]@{ Id = 'restore';  En = 'Create a System Restore Point'; He = 'יצירת נקודת שחזור'; Default = $true },
        [PSCustomObject]@{ Id = 'drivers';  En = 'Windows Update + drivers (OEM tool first, no SDIO)'; He = 'Windows Update + דרייברים (יצרן קודם, בלי SDIO)'; Default = $true },
        [PSCustomObject]@{ Id = 'apps';     En = 'Install selected apps via winstall'; He = 'התקנת תוכנות נבחרות דרך winstall'; Default = $true },
        [PSCustomObject]@{ Id = 'office';   En = 'Install Microsoft Office (if needed / selected)'; He = 'התקנת Microsoft Office (במידה ואינו מותקן / נבחר)'; Default = $false },
        [PSCustomObject]@{ Id = 'debloat';  En = 'Windows Debloat (bloat apps, telemetry, Bing, Copilot)'; He = 'דיבלוט (הסרת אפליקציות מיותרות, טלמטריה, Bing, Copilot)'; Default = $true },
        [PSCustomObject]@{ Id = 'settings'; En = 'Windows Settings & Tweaks (extensions, NumLock, menu, power)'; He = 'שינוי הגדרות וטוויקים (סיומות, NumLock, תפריט קלאסי, ביצועים)'; Default = $true },
        [PSCustomObject]@{ Id = 'health';   En = 'Health check: disk, battery, BitLocker, Defender'; He = 'בדיקת בריאות: דיסק, סוללה, BitLocker, Defender'; Default = $true }
    )
}

function Invoke-FirstSetupSettings {
    param(
        [bool]$ShowFileExt = $true,
        [bool]$NumLockOn = $true,
        [bool]$DisableStartAds = $true,
        [bool]$ClassicContextMenu = $false,
        [bool]$HighPerfPower = $true,
        [bool]$GamingTweaks = $false,
        [scriptblock]$LogCallback
    )

    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $script:fsChanged = @()
    $setReg = {
        param($Path, $Name, $Value, $Label, $Type = 'DWord')
        try {
            if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
            if ($Type -eq 'String') {
                Set-ItemProperty -Path $Path -Name $Name -Value $Value -Force -ErrorAction Stop
            } else {
                Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type DWord -Force -ErrorAction Stop
            }
            $script:fsChanged += $Label
        } catch { & $log "Setting failed ($Label): $($_.Exception.Message)" 'WARN' }
    }

    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    if ($ShowFileExt) {
        & $setReg $adv 'HideFileExt' 0 'Show file extensions'
        & $setReg $adv 'Hidden' 1 'Show hidden files'
    }
    if ($NumLockOn) {
        & $setReg 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' 2 'NumLock on at sign-in'
    }
    if ($DisableStartAds) {
        & $setReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338388Enabled' 0 'No Start menu suggestions'
        & $setReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SystemPaneSuggestionsEnabled' 0 'No Start pane suggestions'
        & $setReg $adv 'Start_IrisRecommendations' 0 'No Start recommendations'
    }
    if ($ClassicContextMenu) {
        $clsid = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
        & $setReg $clsid '(Default)' '' 'Classic Windows 11 context menu' 'String'
    }
    if ($HighPerfPower) {
        try {
            & powercfg.exe /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>&1 | Out-Null
            $script:fsChanged += 'High performance power plan'
        } catch { & $log "Power plan: $($_.Exception.Message)" 'WARN' }
    }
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

function Test-SafeTechFlexOnlineRoot {
    param([string]$AppRoot)

    if ([string]::IsNullOrWhiteSpace($AppRoot)) {
        return [PSCustomObject]@{ Safe = $false; Reason = 'Empty AppRoot' }
    }
    try {
        $fullRoot = [System.IO.Path]::GetFullPath($AppRoot).TrimEnd('\')
        $expectedOnline = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit')).TrimEnd('\')
    } catch {
        return [PSCustomObject]@{ Safe = $false; Reason = 'Invalid path' }
    }

    if (-not (Test-Path -LiteralPath $fullRoot)) {
        return [PSCustomObject]@{ Safe = $false; Reason = 'AppRoot does not exist' }
    }
    if (Test-Path -LiteralPath (Join-Path $fullRoot '.git')) {
        return [PSCustomObject]@{ Safe = $false; Reason = 'Git repository detected; refusing removal' }
    }
    if ($fullRoot -ne $expectedOnline) {
        return [PSCustomObject]@{ Safe = $false; Reason = 'Not the ephemeral LocalAppData online install folder' }
    }
    foreach ($cacheRel in @('OfflineApps', 'OfflineISOs', 'OfflineOffice\Office\Data')) {
        $cacheDir = Join-Path $fullRoot $cacheRel
        if (Test-Path -LiteralPath $cacheDir) {
            $hasFiles = @(Get-ChildItem -LiteralPath $cacheDir -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1).Count -gt 0
            if ($hasFiles) {
                return [PSCustomObject]@{ Safe = $false; Reason = "Populated offline cache found in $cacheRel" }
            }
        }
    }
    return [PSCustomObject]@{ Safe = $true; Path = $fullRoot; Reason = '' }
}

function Invoke-FirstSetupCleanup {
    [CmdletBinding()]
    param(
        [string]$AppRoot = '',
        [switch]$IncludeOnlineInstallRoot,
        [string[]]$ExtraTempPaths = @(),
        [switch]$DryRun,
        [scriptblock]$LogCallback
    )

    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $cleaned = @()
    $scheduledRoot = $false
    $refusedReason = ''

    $tempRoot = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd('\')
    $patterns = @('TechFlex*', 'tfx-*', 'OfficeInstaller')
    $targets = @()
    foreach ($pat in $patterns) {
        $targets += @(Get-ChildItem -LiteralPath $tempRoot -Filter $pat -ErrorAction SilentlyContinue)
    }

    foreach ($extra in @($ExtraTempPaths)) {
        if ([string]::IsNullOrWhiteSpace($extra)) { continue }
        try {
            $fullExtra = [System.IO.Path]::GetFullPath($extra)
            if ($fullExtra.StartsWith($tempRoot + '\', [System.StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $fullExtra)) {
                $targets += (Get-Item -LiteralPath $fullExtra -ErrorAction SilentlyContinue)
            }
        } catch { }
    }

    $seen = @{}
    foreach ($t in $targets) {
        if (-not $t -or -not $t.FullName) { continue }
        if ($seen.ContainsKey($t.FullName)) { continue }
        $seen[$t.FullName] = $true
        if (-not $DryRun) {
            try { Remove-Item -LiteralPath $t.FullName -Recurse -Force -ErrorAction SilentlyContinue } catch { }
        }
        $cleaned += $t.FullName
        & $log "Cleaned temporary item: $($t.FullName)" 'INFO'
    }

    if (-not [string]::IsNullOrWhiteSpace($AppRoot)) {
        $offlineOdtTmp = Join-Path $AppRoot 'OfflineOffice'
        if (Test-Path -LiteralPath $offlineOdtTmp) {
            $hasData = (Test-Path -LiteralPath (Join-Path $offlineOdtTmp 'Office\Data')) -and
                (@(Get-ChildItem -LiteralPath (Join-Path $offlineOdtTmp 'Office\Data') -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1).Count -gt 0)
            if (-not $hasData) {
                foreach ($f in @('setup.exe', 'configuration.xml', 'TechFlex-Download.xml', 'TechFlex-Install.xml')) {
                    $fp = Join-Path $offlineOdtTmp $f
                    if (Test-Path -LiteralPath $fp) {
                        if (-not $DryRun) { try { Remove-Item -LiteralPath $fp -Force -ErrorAction SilentlyContinue } catch { } }
                        $cleaned += $fp
                    }
                }
            }
        }
    }

    if ($IncludeOnlineInstallRoot) {
        $safety = Test-SafeTechFlexOnlineRoot -AppRoot $AppRoot
        if ($safety.Safe) {
            $scheduledRoot = $true
            $cleaned += $safety.Path
            if (-not $DryRun) {
                try {
                    $psi = New-Object System.Diagnostics.ProcessStartInfo
                    $psi.FileName = 'cmd.exe'
                    $psi.Arguments = "/c ping -n 4 127.0.0.1 >nul & rmdir /s /q `"$($safety.Path)`""
                    $psi.CreateNoWindow = $true
                    $psi.UseShellExecute = $false
                    $psi.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden
                    [void][System.Diagnostics.Process]::Start($psi)
                    & $log "Scheduled removal of ephemeral online folder on exit: $($safety.Path)" 'OK'
                } catch {
                    $scheduledRoot = $false
                    $refusedReason = $_.Exception.Message
                }
            }
        } else {
            $refusedReason = $safety.Reason
            & $log "Skipped install-root cleanup: $refusedReason" 'INFO'
        }
    }

    return [PSCustomObject]@{
        CleanedPaths                = $cleaned
        ScheduledInstallRootRemoval = $scheduledRoot
        RefusedReason               = $refusedReason
    }
}

function Export-FirstSetupProfileXml {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Config,
        [string]$Path = ''
    )

    $esc = {
        param([string]$v)
        if ($null -eq $v) { return '' }
        return [System.Security.SecurityElement]::Escape($v)
    }
    $b = { param($v) if ([bool]$v) { 'true' } else { 'false' } }

    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine('<?xml version="1.0" encoding="utf-8"?>')
    [void]$sb.AppendLine("<TechFlexFirstSetup Version=`"1`" ExportedAt=`"$(& $esc ((Get-Date).ToString('o')))`">")
    $profVal = if ($Config.Profile) { [string]$Config.Profile } else { 'home' }
    [void]$sb.AppendLine("  <Profile>$(& $esc $profVal)</Profile>")

    [void]$sb.AppendLine('  <Steps>')
    foreach ($s in @($Config.Steps | Where-Object { $_ })) {
        [void]$sb.AppendLine("    <Step>$(& $esc ([string]$s))</Step>")
    }
    [void]$sb.AppendLine('  </Steps>')

    [void]$sb.AppendLine('  <WinstallApps>')
    foreach ($aid in @($Config.AppIds | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)) {
        [void]$sb.AppendLine("    <AppId>$(& $esc ([string]$aid))</AppId>")
    }
    [void]$sb.AppendLine('  </WinstallApps>')

    $db = $Config.DebloatOptions
    [void]$sb.AppendLine('  <Debloat>')
    [void]$sb.AppendLine("    <RemoveBloatApps>$(& $b $(if ($db -and $db.ContainsKey('RemoveBloatApps')) { $db.RemoveBloatApps } else { $true }))</RemoveBloatApps>")
    [void]$sb.AppendLine("    <DisableBingAndAds>$(& $b $(if ($db -and $db.ContainsKey('DisableBingAndAds')) { $db.DisableBingAndAds } else { $true }))</DisableBingAndAds>")
    [void]$sb.AppendLine("    <DisableTelemetry>$(& $b $(if ($db -and $db.ContainsKey('DisableTelemetry')) { $db.DisableTelemetry } else { $false }))</DisableTelemetry>")
    [void]$sb.AppendLine("    <DisableCopilotAndAi>$(& $b $(if ($db -and $db.ContainsKey('DisableCopilotAndAi')) { $db.DisableCopilotAndAi } else { $false }))</DisableCopilotAndAi>")
    [void]$sb.AppendLine('  </Debloat>')

    $st = $Config.SettingsOptions
    [void]$sb.AppendLine('  <Settings>')
    [void]$sb.AppendLine("    <ShowFileExt>$(& $b $(if ($st -and $st.ContainsKey('ShowFileExt')) { $st.ShowFileExt } else { $true }))</ShowFileExt>")
    [void]$sb.AppendLine("    <NumLockOn>$(& $b $(if ($st -and $st.ContainsKey('NumLockOn')) { $st.NumLockOn } else { $true }))</NumLockOn>")
    [void]$sb.AppendLine("    <DisableStartAds>$(& $b $(if ($st -and $st.ContainsKey('DisableStartAds')) { $st.DisableStartAds } else { $true }))</DisableStartAds>")
    [void]$sb.AppendLine("    <ClassicContextMenu>$(& $b $(if ($st -and $st.ContainsKey('ClassicContextMenu')) { $st.ClassicContextMenu } else { $false }))</ClassicContextMenu>")
    [void]$sb.AppendLine("    <HighPerfPower>$(& $b $(if ($st -and $st.ContainsKey('HighPerfPower')) { $st.HighPerfPower } else { $true }))</HighPerfPower>")
    [void]$sb.AppendLine("    <GamingTweaks>$(& $b $(if ($st -and $st.ContainsKey('GamingTweaks')) { $st.GamingTweaks } else { $false }))</GamingTweaks>")
    [void]$sb.AppendLine('  </Settings>')

    $oc = $Config.OfficeConfig
    $ocEnabled = ($null -ne $oc)
    [void]$sb.AppendLine("  <Office Enabled=`"$(& $b $ocEnabled)`">")
    if ($ocEnabled) {
        [void]$sb.AppendLine("    <VersionId>$(& $esc ([string]$oc.VersionId))</VersionId>")
        [void]$sb.AppendLine("    <ProductId>$(& $esc ([string]$oc.ProductId))</ProductId>")
        [void]$sb.AppendLine("    <Channel>$(& $esc ([string]$oc.Channel))</Channel>")
        [void]$sb.AppendLine("    <Architecture>$(& $esc ([string]$oc.Architecture))</Architecture>")
        [void]$sb.AppendLine('    <Languages>')
        foreach ($lc in @($oc.Languages | Where-Object { $_ })) {
            [void]$sb.AppendLine("      <Language>$(& $esc ([string]$lc))</Language>")
        }
        [void]$sb.AppendLine('    </Languages>')
        [void]$sb.AppendLine('    <ExcludedApps>')
        foreach ($ex in @($oc.ExcludedAppIds | Where-Object { $_ })) {
            [void]$sb.AppendLine("      <ExcludeApp>$(& $esc ([string]$ex))</ExcludeApp>")
        }
        [void]$sb.AppendLine('    </ExcludedApps>')
        [void]$sb.AppendLine("    <ProductKey>$(& $esc ([string]$oc.ProductKey))</ProductKey>")
        [void]$sb.AppendLine("    <SwitchExisting>$(& $b $([bool]$oc.SwitchExisting))</SwitchExisting>")
    }
    [void]$sb.AppendLine('  </Office>')

    $clTemp = if ($null -ne $Config.CleanupTempFiles) { [bool]$Config.CleanupTempFiles } else { $true }
    $clRoot = [bool]$Config.CleanupOnlineInstallRoot
    [void]$sb.AppendLine('  <Cleanup>')
    [void]$sb.AppendLine("    <CleanupTempFiles>$(& $b $clTemp)</CleanupTempFiles>")
    [void]$sb.AppendLine("    <CleanupOnlineInstallRoot>$(& $b $clRoot)</CleanupOnlineInstallRoot>")
    [void]$sb.AppendLine('  </Cleanup>')
    [void]$sb.AppendLine('</TechFlexFirstSetup>')

    $xmlOut = $sb.ToString()
    if (-not [string]::IsNullOrWhiteSpace($Path)) {
        $dir = Split-Path -Parent $Path
        if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        [System.IO.File]::WriteAllText($Path, $xmlOut, [System.Text.UTF8Encoding]::new($true))
        return $Path
    }
    return $xmlOut
}

function Import-FirstSetupProfileXml {
    [CmdletBinding()]
    param(
        [string]$Path = '',
        [string]$XmlContent = ''
    )

    if (-not [string]::IsNullOrWhiteSpace($Path)) {
        if (-not (Test-Path -LiteralPath $Path)) { throw "XML profile not found: $Path" }
        $XmlContent = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    }
    if ([string]::IsNullOrWhiteSpace($XmlContent)) { throw 'XML content is empty.' }

    [xml]$doc = $XmlContent
    $root = $doc.TechFlexFirstSetup
    if (-not $root) { throw 'Invalid First Setup XML: missing <TechFlexFirstSetup> root element.' }

    $toBool = {
        param($nodeVal, [bool]$defaultVal)
        if ($null -eq $nodeVal -or [string]::IsNullOrWhiteSpace([string]$nodeVal)) { return $defaultVal }
        return ([string]$nodeVal).Trim().ToLowerInvariant() -in @('true', '1', 'yes')
    }

    $profId = if ($root.Profile -and ([string]$root.Profile) -in @('home', 'office', 'gaming')) { [string]$root.Profile } else { 'home' }
    $stepsList = @()
    if ($root.Steps -and $root.Steps.Step) {
        $stepsList = @($root.Steps.Step | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
    }
    $appsList = @()
    if ($root.WinstallApps -and $root.WinstallApps.AppId) {
        $appsList = @($root.WinstallApps.AppId | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ } | Select-Object -Unique)
    }

    $debloat = @{
        RemoveBloatApps     = & $toBool $root.Debloat.RemoveBloatApps $true
        DisableBingAndAds   = & $toBool $root.Debloat.DisableBingAndAds $true
        DisableTelemetry    = & $toBool $root.Debloat.DisableTelemetry $false
        DisableCopilotAndAi = & $toBool $root.Debloat.DisableCopilotAndAi $false
    }
    $settings = @{
        ShowFileExt        = & $toBool $root.Settings.ShowFileExt $true
        NumLockOn          = & $toBool $root.Settings.NumLockOn $true
        DisableStartAds    = & $toBool $root.Settings.DisableStartAds $true
        ClassicContextMenu = & $toBool $root.Settings.ClassicContextMenu $false
        HighPerfPower      = & $toBool $root.Settings.HighPerfPower $true
        GamingTweaks       = & $toBool $root.Settings.GamingTweaks $false
    }

    $offCfg = $null
    if ($root.Office -and (& $toBool $root.Office.Enabled $false)) {
        $langs = @()
        if ($root.Office.Languages -and $root.Office.Languages.Language) {
            $langs = @($root.Office.Languages.Language | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
        }
        if ($langs.Count -eq 0) { $langs = @('en-us') }
        $excl = @()
        if ($root.Office.ExcludedApps -and $root.Office.ExcludedApps.ExcludeApp) {
            $excl = @($root.Office.ExcludedApps.ExcludeApp | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
        }
        $offCfg = @{
            VersionId      = if ($root.Office.VersionId) { [string]$root.Office.VersionId } else { 'M365' }
            ProductId      = if ($root.Office.ProductId) { [string]$root.Office.ProductId } else { 'O365ProPlusRetail' }
            Channel        = if ($root.Office.Channel) { [string]$root.Office.Channel } else { 'Current' }
            Architecture   = if (([string]$root.Office.Architecture) -eq '32') { '32' } else { '64' }
            Languages      = $langs
            ExcludedAppIds = $excl
            ProductKey     = if ($root.Office.ProductKey) { ([string]$root.Office.ProductKey).Trim() } else { '' }
            SwitchExisting = & $toBool $root.Office.SwitchExisting $false
            SilentInstall  = $true
        }
    }

    return [PSCustomObject]@{
        Profile                  = $profId
        Steps                    = $stepsList
        AppIds                   = $appsList
        DebloatOptions           = $debloat
        SettingsOptions          = $settings
        OfficeConfig             = $offCfg
        CleanupTempFiles         = & $toBool $root.Cleanup.CleanupTempFiles $true
        CleanupOnlineInstallRoot = & $toBool $root.Cleanup.CleanupOnlineInstallRoot $false
    }
}

function Invoke-FirstSetupWizard {
    param(
        [ValidateSet('home', 'office', 'gaming')][string]$Profile = 'home',
        [string[]]$Steps = @('restore', 'drivers', 'apps', 'debloat', 'settings', 'health'),
        [string[]]$AppIds = @(),
        [hashtable]$DebloatOptions = $null,
        [hashtable]$SettingsOptions = $null,
        [hashtable]$OfficeConfig = $null,
        [string]$ConfigXmlPath = '',
        [string]$OfflineAppsDir = '',
        [string]$AppRoot = '',
        [bool]$CleanupTempFiles = $true,
        [bool]$CleanupOnlineInstallRoot = $false,
        [scriptblock]$LogCallback
    )

    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    if (-not [string]::IsNullOrWhiteSpace($ConfigXmlPath)) {
        $imported = Import-FirstSetupProfileXml -Path $ConfigXmlPath
        $Profile = $imported.Profile
        $Steps = $imported.Steps
        $AppIds = $imported.AppIds
        $DebloatOptions = $imported.DebloatOptions
        $SettingsOptions = $imported.SettingsOptions
        $OfficeConfig = $imported.OfficeConfig
        $CleanupTempFiles = $imported.CleanupTempFiles
        $CleanupOnlineInstallRoot = $imported.CleanupOnlineInstallRoot
        & $log "Loaded First Setup XML configuration: $ConfigXmlPath" 'OK'
    }
    $prof = Get-FirstSetupProfiles | Where-Object { $_.Id -eq $Profile } | Select-Object -First 1
    if (-not $prof) { $prof = Get-FirstSetupProfiles | Select-Object -First 1 }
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
                    $res = Invoke-AutoInstallDrivers -CreateRestorePoint:$false -UseWindowsUpdate:$true -UseOemTool:$true -InstallOemToolIfMissing:$true -UseSdioFallback:$false -LogCallback $LogCallback
                    if ($res -and $res.RebootRequired) { $report.Changed += 'Drivers installed (restart required)' }
                    else { $report.Changed += 'Drivers checked/installed via OEM + Windows Update' }
                }
                'apps' {
                    $chosenApps = @($AppIds | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)
                    if ($chosenApps.Count -eq 0) { $chosenApps = @($prof.Apps) }
                    if ($chosenApps.Count -eq 0) {
                        $report.Skipped += 'No apps selected for winstall'
                        & $log 'No apps selected in winstall picker; skipping apps step.' 'INFO'
                    } elseif (Get-Command Install-WinstallBundle -ErrorAction SilentlyContinue) {
                        $bundleText = $chosenApps -join "`n"
                        Install-WinstallBundle -InputText $bundleText -OfflineDir $OfflineAppsDir -ForceOffline:$false -IsOnline:$true -LogCallback $LogCallback
                        foreach ($a in $chosenApps) { $report.Installed += $a }
                    } else {
                        foreach ($appId in $chosenApps) {
                            & $log "Installing $appId ..." 'INFO'
                            try {
                                $out = & winget.exe install --id $appId --exact --silent --accept-package-agreements --accept-source-agreements 2>&1
                                if ($LASTEXITCODE -eq 0) { $report.Installed += $appId; & $log "Installed: $appId" 'OK' }
                                elseif ("$out" -match 'already installed|No available upgrade') { $report.Installed += "$appId (already present)"; & $log "Already present: $appId" 'OK' }
                                else { $report.Failed += "App $appId (winget exit $LASTEXITCODE)"; & $log "winget failed for $appId (exit $LASTEXITCODE)" 'WARN' }
                            } catch { $report.Failed += "App $appId"; & $log "App $appId failed: $($_.Exception.Message)" 'WARN' }
                        }
                    }
                }
                'office' {
                    $verId = if ($OfficeConfig -and $OfficeConfig.VersionId) { $OfficeConfig.VersionId } else { 'M365' }
                    $prodId = if ($OfficeConfig -and $OfficeConfig.ProductId) { $OfficeConfig.ProductId } else { 'O365ProPlusRetail' }
                    $channel = if ($OfficeConfig -and $OfficeConfig.Channel) { $OfficeConfig.Channel } else { 'Current' }
                    $arch = if ($OfficeConfig -and $OfficeConfig.Architecture -in @('32', '64')) { $OfficeConfig.Architecture } else { '64' }
                    $langs = if ($OfficeConfig -and $OfficeConfig.Languages -and @($OfficeConfig.Languages).Count -gt 0) { @($OfficeConfig.Languages) } else { @('he-il', 'en-us') }
                    $excluded = if ($OfficeConfig -and $OfficeConfig.ExcludedAppIds) { @($OfficeConfig.ExcludedAppIds) } else { @() }
                    $key = if ($OfficeConfig -and $OfficeConfig.ProductKey) { [string]$OfficeConfig.ProductKey } else { '' }
                    $silent = if ($OfficeConfig -and $null -ne $OfficeConfig.SilentInstall) { [bool]$OfficeConfig.SilentInstall } else { $true }
                    $switchExisting = [bool]($OfficeConfig -and $OfficeConfig.SwitchExisting)

                    $officeWork = Join-Path $env:TEMP ('TechFlexOffice-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
                    if ($switchExisting -and (Get-Command Invoke-TechFlexOfficeSwitch -ErrorAction SilentlyContinue)) {
                        & $log ("Switching existing Microsoft Office -> $prodId ($verId, $arch-bit, langs: " + ($langs -join ', ') + ')') 'INFO'
                        $code = Invoke-TechFlexOfficeSwitch `
                            -VersionId $verId `
                            -ProductId $prodId `
                            -Channel $channel `
                            -Architecture $arch `
                            -Languages $langs `
                            -ExcludedAppIds $excluded `
                            -ProductKey $key `
                            -SilentInstall $silent `
                            -WorkDir $officeWork `
                            -LogCallback $LogCallback
                    } else {
                        $xml = New-TechFlexOfficeXml `
                            -VersionId $verId `
                            -ProductId $prodId `
                            -Channel $channel `
                            -Architecture $arch `
                            -Languages $langs `
                            -ExcludedAppIds $excluded `
                            -ProductKey $key `
                            -SilentInstall $silent
                        $engine = if ($verId -eq '2013') { 'ODT2013' } else { 'ODT' }
                        & $log ("Deploying Office: $prodId ($arch-bit, langs: " + ($langs -join ', ') + ')') 'INFO'
                        $code = Invoke-OfficeDeployment -Engine $engine -XmlContent $xml -Mode 'Configure' -WorkDir $officeWork -LogCallback $LogCallback
                    }
                    if ($code -in 0, 3010) {
                        $verb = if ($switchExisting) { 'Switched to' } else { 'Microsoft Office' }
                        $report.Installed += ("$verb ($prodId, $arch-bit, " + ($langs -join '+') + ')')
                        & $log "Office installation succeeded (exit code $code)." 'OK'
                    } else {
                        $report.Failed += "Office $prodId (exit $code)"
                        & $log "Office installer returned exit code $code." 'WARN'
                    }
                }
                'debloat' {
                    $rmBloat = if ($DebloatOptions -and $DebloatOptions.ContainsKey('RemoveBloatApps')) { [bool]$DebloatOptions.RemoveBloatApps } else { $true }
                    $disTel = if ($DebloatOptions -and $DebloatOptions.ContainsKey('DisableTelemetry')) { [bool]$DebloatOptions.DisableTelemetry } else { $false }
                    $disBing = if ($DebloatOptions -and $DebloatOptions.ContainsKey('DisableBingAndAds')) { [bool]$DebloatOptions.DisableBingAndAds } else { $true }
                    $disAi = if ($DebloatOptions -and $DebloatOptions.ContainsKey('DisableCopilotAndAi')) { [bool]$DebloatOptions.DisableCopilotAndAi } else { $false }
                    Invoke-WindowsDebloat `
                        -RemoveBloatApps:$rmBloat `
                        -DisableTelemetry:$disTel `
                        -DisableBingAndAds:$disBing `
                        -ClassicContextAndExtensions:$false `
                        -DisableCopilotAndAi:$disAi `
                        -LogCallback $LogCallback
                    $debloatSummary = @()
                    if ($rmBloat) { $debloatSummary += 'Bloatware apps' }
                    if ($disTel) { $debloatSummary += 'Telemetry' }
                    if ($disBing) { $debloatSummary += 'Bing & consumer ads' }
                    if ($disAi) { $debloatSummary += 'Copilot & AI Recall' }
                    if ($debloatSummary.Count -gt 0) { $report.Removed += ('Debloat: ' + ($debloatSummary -join ', ')) }
                }
                'settings' {
                    $ext = if ($SettingsOptions -and $SettingsOptions.ContainsKey('ShowFileExt')) { [bool]$SettingsOptions.ShowFileExt } else { $true }
                    $num = if ($SettingsOptions -and $SettingsOptions.ContainsKey('NumLockOn')) { [bool]$SettingsOptions.NumLockOn } else { $true }
                    $ads = if ($SettingsOptions -and $SettingsOptions.ContainsKey('DisableStartAds')) { [bool]$SettingsOptions.DisableStartAds } else { $true }
                    $ctx = if ($SettingsOptions -and $SettingsOptions.ContainsKey('ClassicContextMenu')) { [bool]$SettingsOptions.ClassicContextMenu } else { $false }
                    $pwr = if ($SettingsOptions -and $SettingsOptions.ContainsKey('HighPerfPower')) { [bool]$SettingsOptions.HighPerfPower } else { $true }
                    $gam = if ($SettingsOptions -and $SettingsOptions.ContainsKey('GamingTweaks')) { [bool]$SettingsOptions.GamingTweaks } else { [bool]$prof.GamingTweaks }
                    $report.Changed += @(Invoke-FirstSetupSettings -ShowFileExt:$ext -NumLockOn:$num -DisableStartAds:$ads -ClassicContextMenu:$ctx -HighPerfPower:$pwr -GamingTweaks:$gam -LogCallback $LogCallback)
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

    if ($CleanupTempFiles) {
        $null = Invoke-FirstSetupCleanup -AppRoot $AppRoot -IncludeOnlineInstallRoot:$CleanupOnlineInstallRoot -LogCallback $LogCallback
    }

    & $log 'First Setup finished. Please restart the PC. / ההתקנה הראשונית הסתיימה, נא להפעיל מחדש.' 'OK'
    return [PSCustomObject]@{ ReportPath = $path; Report = $report }
}

function Show-FirstSetupWizard {
    param(
        [scriptblock]$LogCallback,
        [bool]$Hebrew = $false,
        $OwnerWindow = $null,
        $Palette = $null,
        [string]$OfflineAppsDir = '',
        [string]$AppRoot = '',
        [switch]$ReturnChoiceOnly
    )

    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase

    $t = {
        param([string]$En, [string]$He)
        if ($Hebrew) { return $He } else { return $En }
    }

    $bgWin = if ($Palette -and $Palette.BgWindow) { $Palette.BgWindow } else { '#0B1220' }
    $bgCard = if ($Palette -and $Palette.BgCard) { $Palette.BgCard } else { '#111A2E' }
    $bgInput = if ($Palette -and $Palette.BgSurface) { $Palette.BgSurface } else { '#0F172A' }
    $fgMain = if ($Palette -and $Palette.TextPrimary) { $Palette.TextPrimary } else { '#F1F5F9' }
    $fgMuted = if ($Palette -and $Palette.TextMuted) { $Palette.TextMuted } else { '#94A3B8' }
    $borderCol = if ($Palette -and $Palette.Border) { $Palette.Border } else { '#263449' }
    $accentCol = if ($Palette -and $Palette.Accent) { $Palette.Accent } else { '#2563EB' }

    $profiles = Get-FirstSetupProfiles
    $officeStatus = if (Get-Command Test-OfficeInstalled -ErrorAction SilentlyContinue) {
        Test-OfficeInstalled
    } else {
        [PSCustomObject]@{ Installed = $false; Products = @(); Summary = '' }
    }
    $officeVersions = if (Get-Command Get-TechFlexOfficeVersions -ErrorAction SilentlyContinue) {
        @(Get-TechFlexOfficeVersions)
    } else { @() }
    $officeAppsCatalog = if (Get-Command Get-OfficeAppsCatalog -ErrorAction SilentlyContinue) {
        @(Get-OfficeAppsCatalog)
    } else { @() }
    $officeLangCatalog = if (Get-Command Get-OfficeLanguagesCatalog -ErrorAction SilentlyContinue) {
        @(Get-OfficeLanguagesCatalog)
    } else {
        @(
            [PSCustomObject]@{ Code = 'he-il'; Name = 'Hebrew'; NativeName = 'עברית'; DefaultSelected = $true },
            [PSCustomObject]@{ Code = 'en-us'; Name = 'English (US)'; NativeName = 'English (US)'; DefaultSelected = $false }
        )
    }
    $popularApps = if (Get-Command Get-WinstallPopularApps -ErrorAction SilentlyContinue) {
        @(Get-WinstallPopularApps)
    } else { @() }

    $flowDir = if ($Hebrew) { 'RightToLeft' } else { 'LeftToRight' }
    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$([System.Security.SecurityElement]::Escape((& $t 'First Setup Wizard - Selection Screen' 'אשף התקנה ראשונית - מסך בחירה')))"
        Width="1120" Height="850" MinWidth="860" MinHeight="640"
        WindowStartupLocation="CenterScreen" Background="$bgWin" Foreground="$fgMain"
        FlowDirection="LeftToRight" FontFamily="Segoe UI">
    <Window.Resources>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="$fgMain"/>
            <Setter Property="Margin" Value="0,4,0,4"/>
            <Setter Property="FontSize" Value="12.5"/>
        </Style>
        <Style TargetType="TextBlock">
            <Setter Property="Foreground" Value="$fgMain"/>
        </Style>
        <Style TargetType="ComboBox">
            <Setter Property="Foreground" Value="#0F172A"/>
            <Setter Property="Background" Value="#F8FAFC"/>
        </Style>
        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="#0F172A"/>
            <Setter Property="Background" Value="#FFFFFF"/>
            <Setter Property="Padding" Value="8,5"/>
        </Style>
        <Style TargetType="Button" x:Key="CatPillBtn">
            <Setter Property="Background" Value="$bgInput"/>
            <Setter Property="Foreground" Value="$fgMuted"/>
            <Setter Property="BorderBrush" Value="$borderCol"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="7,3"/>
            <Setter Property="Margin" Value="0,0,5,4"/>
            <Setter Property="FontSize" Value="11"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
        <Style TargetType="Button" x:Key="WizBtn">
            <Setter Property="Background" Value="$bgInput"/>
            <Setter Property="Foreground" Value="$fgMain"/>
            <Setter Property="BorderBrush" Value="$borderCol"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,6"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
    </Window.Resources>
    <Grid Margin="14" FlowDirection="$flowDir">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <Border Grid.Row="0" Background="$bgCard" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,12">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                    <Border Background="#2563EB28" BorderBrush="#3B82F6" BorderThickness="1" CornerRadius="8" Width="34" Height="34" Margin="0,0,10,0">
                        <TextBlock Text="&#xE899;" FontFamily="Segoe MDL2 Assets" FontSize="16" Foreground="#60A5FA" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <StackPanel VerticalAlignment="Center">
                        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'First Setup Configuration & Package Picker' 'הגדרת התקנה ראשונית ובחירת תוכנות ואופיס')))" FontSize="17" FontWeight="Bold"/>
                        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Choose debloat, Windows settings, winstall apps, Office (all languages), and cleanup after close.' 'בחר דיבלוט, הגדרות ווינדוס, תוכנות דרך winstall, אופיס עם כל השפות האפשריות, וניקוי קבצים בסגירה.')))" FontSize="12" Foreground="$fgMuted" Margin="0,2,0,0"/>
                    </StackPanel>
                </StackPanel>
                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Profile:' 'פרופיל:')))" VerticalAlignment="Center" Foreground="$fgMuted" Margin="0,0,8,0"/>
                    <ComboBox x:Name="CmbProfile" Width="155" Padding="8,5" Margin="0,0,8,0"/>
                    <Button x:Name="BtnImportXml" Style="{StaticResource WizBtn}" Margin="0,0,6,0" ToolTip="$([System.Security.SecurityElement]::Escape((& $t 'Import saved setup XML file' 'ייבא הגדרות מקובץ XML')))">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xE8E5;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#38BDF8" VerticalAlignment="Center" Margin="0,0,5,0"/>
                            <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Import XML' 'ייבוא XML')))" FontSize="12" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="BtnExportXml" Style="{StaticResource WizBtn}" ToolTip="$([System.Security.SecurityElement]::Escape((& $t 'Export current setup selections to XML' 'ייצא את כל הבחירות לקובץ XML')))">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="&#xEDE1;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#34D399" VerticalAlignment="Center" Margin="0,0,5,0"/>
                            <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Export XML' 'ייצוא XML')))" FontSize="12" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                </StackPanel>
            </Grid>
        </Border>

        <Grid Grid.Row="1">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="0.95*"/>
                <ColumnDefinition Width="12"/>
                <ColumnDefinition Width="1.25*"/>
            </Grid.ColumnDefinitions>

            <!-- LEFT COLUMN: Core, Debloat, Settings, Cleanup -->
            <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <StackPanel>
                    <Border Background="$bgCard" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                        <StackPanel>
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                                <Border Background="#2563EB28" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                    <TextBlock Text="&#xE7F4;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#60A5FA" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t '1. System & Drivers' '1. מערכת ודרייברים')))" FontSize="13.5" FontWeight="SemiBold" VerticalAlignment="Center"/>
                            </StackPanel>
                            <CheckBox x:Name="ChkRestore" IsChecked="True">
                                <StackPanel Orientation="Horizontal">
                                    <TextBlock Text="&#xE81C;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#60A5FA" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Create System Restore Point before changes' 'יצירת נקודת שחזור מערכת לפני שינויים')))" VerticalAlignment="Center"/>
                                </StackPanel>
                            </CheckBox>
                            <CheckBox x:Name="ChkDrivers" IsChecked="True">
                                <StackPanel Orientation="Horizontal">
                                    <TextBlock Text="&#xE964;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#38BDF8" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Windows Update + OEM Drivers Scan & Install' 'Windows Update + סריקה והתקנת דרייברי יצרן')))" VerticalAlignment="Center"/>
                                </StackPanel>
                            </CheckBox>
                            <CheckBox x:Name="ChkHealth" IsChecked="True">
                                <StackPanel Orientation="Horizontal">
                                    <TextBlock Text="&#xE9D9;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#34D399" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Hardware & Security Health Check + Customer Report' 'בדיקת בריאות (דיסק, סוללה, אבטחה) + דוח ללקוח')))" VerticalAlignment="Center"/>
                                </StackPanel>
                            </CheckBox>
                        </StackPanel>
                    </Border>

                    <Border Background="$bgCard" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                        <StackPanel>
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                <Border Background="#D9770628" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                    <TextBlock Text="&#xE74D;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#FBBF24" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <CheckBox x:Name="ChkDebloat" IsChecked="True" FontWeight="SemiBold" FontSize="13.5" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '2. Windows Debloat (choose what to clean)' '2. דיבלוט וניקוי מערכת (בחר מה לנקות)')))"/>
                            </StackPanel>
                            <StackPanel x:Name="PnlDebloatSub" Margin="18,4,0,0">
                                <CheckBox x:Name="ChkDebloatApps" IsChecked="True" Content="$([System.Security.SecurityElement]::Escape((& $t 'Remove bloatware Appx (Clipchamp, Bing, Solitaire, Xbox)' 'הסרת אפליקציות מיותרות (Clipchamp, Bing, Solitaire, Xbox)')))"/>
                                <CheckBox x:Name="ChkDebloatBing" IsChecked="True" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Bing search & consumer suggestions' 'ביטול חיפוש Bing בהתחל והמלצות פרסומיות')))"/>
                                <CheckBox x:Name="ChkDebloatTelemetry" IsChecked="False" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Telemetry & Advertising ID' 'ביטול טלמטריה ומזהה פרסום')))"/>
                                <CheckBox x:Name="ChkDebloatCopilot" IsChecked="False" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Windows Copilot & AI Recall policies' 'ביטול Copilot ומדיניות AI Recall')))"/>
                            </StackPanel>
                        </StackPanel>
                    </Border>

                    <Border Background="$bgCard" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                        <StackPanel>
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                                <Border Background="#7C3AED28" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                    <TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#A78BFA" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <CheckBox x:Name="ChkSettings" IsChecked="True" FontWeight="SemiBold" FontSize="13.5" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '3. Windows Settings & Tweaks' '3. שינוי הגדרות וטוויקים בווינדוס')))"/>
                            </StackPanel>
                            <StackPanel x:Name="PnlSettingsSub" Margin="18,4,0,0">
                                <CheckBox x:Name="ChkSetFileExt" IsChecked="True" Content="$([System.Security.SecurityElement]::Escape((& $t 'Show file extensions & hidden files' 'הצג סיומות קבצים וקבצים מוסתרים')))"/>
                                <CheckBox x:Name="ChkSetNumLock" IsChecked="True" Content="$([System.Security.SecurityElement]::Escape((& $t 'Enable NumLock automatically at sign-in' 'הפעל NumLock אוטומטית בהדלקה')))"/>
                                <CheckBox x:Name="ChkSetStartAds" IsChecked="True" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Start menu recommended ads' 'בטל המלצות ופרסומות בתפריט התחל')))"/>
                                <CheckBox x:Name="ChkSetClassicMenu" IsChecked="False" Content="$([System.Security.SecurityElement]::Escape((& $t 'Restore Classic Windows 11 right-click menu' 'תפריט קליק ימני קלאסי (Windows 11)')))"/>
                                <CheckBox x:Name="ChkSetHighPerf" IsChecked="True" Content="$([System.Security.SecurityElement]::Escape((& $t 'Activate High Performance power plan' 'מצב צריכת חשמל ביצועים גבוהים')))"/>
                                <CheckBox x:Name="ChkSetGaming" IsChecked="False" Content="$([System.Security.SecurityElement]::Escape((& $t 'Gaming tweaks (Game Mode ON, Game DVR off)' 'הגדרות גיימינג (Game Mode מופעל, כיבוי Game DVR)')))"/>
                            </StackPanel>
                        </StackPanel>
                    </Border>

                    <Border Background="$bgCard" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="8" Padding="12">
                        <StackPanel>
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                                <Border Background="#0D948828" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                    <TextBlock Text="&#xED62;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#2DD4BF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t '4. Cleanup Leftover Files' '4. ניקוי שאריות לאחר סגירה')))" FontSize="13.5" FontWeight="SemiBold" VerticalAlignment="Center"/>
                            </StackPanel>
                            <CheckBox x:Name="ChkCleanupTemp" IsChecked="True" Content="$([System.Security.SecurityElement]::Escape((& $t 'Clean temporary installers & cache when finished or closed' 'נקה קבצים זמניים ושאריות התקנה בסיום או בסגירת התפריט')))"/>
                            <CheckBox x:Name="ChkCleanupOnlineRoot" Content="$([System.Security.SecurityElement]::Escape((& $t 'Also delete online TechFlex-Toolkit folder on exit (no leftovers)' 'מחק בסגירת התוכנה גם את תיקיית TechFlex-Toolkit הזמנית (בלי שאריות)')))"/>
                        </StackPanel>
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- RIGHT COLUMN: winstall Picker + Office Detection & Full Configurator -->
            <ScrollViewer Grid.Column="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <StackPanel>
                    <!-- WINSTALL SOFTWARE PICKER -->
                    <Border Background="$bgCard" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                        <StackPanel>
                            <Grid Margin="0,0,0,6">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                                    <Border Background="#0284C728" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                        <TextBlock Text="&#xE71D;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#38BDF8" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <CheckBox x:Name="ChkApps" IsChecked="True" FontWeight="SemiBold" FontSize="13.5" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '5. Software via winstall / winget' '5. בחירת תוכנות להתקנה דרך winstall')))"/>
                                    <Border Background="#0EA5E922" BorderBrush="#0284C7" BorderThickness="1" CornerRadius="5" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                        <TextBlock Text="winstall" FontSize="10.5" FontWeight="Bold" Foreground="#38BDF8"/>
                                    </Border>
                                </StackPanel>
                                <TextBlock x:Name="TxtSelectedAppsBadge" Grid.Column="1" VerticalAlignment="Center" Foreground="#38BDF8" FontWeight="SemiBold" FontSize="12"/>
                            </Grid>
                            <StackPanel x:Name="PnlAppsSub">
                                <Grid Margin="0,0,0,6">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBox x:Name="TxtWinstallSearch" Grid.Column="0" Background="$bgInput" Foreground="$fgMain" BorderBrush="$borderCol" Padding="8,5"/>
                                    <Button x:Name="BtnWinstallSearch" Grid.Column="1" Style="{StaticResource WizBtn}" Content="$([System.Security.SecurityElement]::Escape((& $t 'Search winstall' 'חפש ב-winstall')))" Margin="6,0,0,0"/>
                                    <Button x:Name="BtnWinstallReset" Grid.Column="2" Style="{StaticResource WizBtn}" Content="$([System.Security.SecurityElement]::Escape((& $t 'Reset' 'אפס לפרופיל')))" Margin="6,0,0,0"/>
                                </Grid>

                                <WrapPanel x:Name="PnlWinstallCats" Margin="0,0,0,4"/>
                                <Border Background="$bgInput" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="6" MaxHeight="145" Margin="0,0,0,6">
                                    <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                                        <WrapPanel x:Name="PnlPopularApps" Margin="6"/>
                                    </ScrollViewer>
                                </Border>

                                <StackPanel x:Name="PnlSearchResultsWrap" Visibility="Collapsed" Margin="0,0,0,6">
                                    <TextBlock x:Name="LblSearchResults" Text="$([System.Security.SecurityElement]::Escape((& $t 'winstall Search Results (click to add/remove):' 'תוצאות חיפוש winstall (לחץ להוספה/הסרה):')))" FontSize="11.5" Foreground="#38BDF8" Margin="0,0,0,4"/>
                                    <Border Background="$bgInput" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="6" MaxHeight="110">
                                        <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                                            <WrapPanel x:Name="PnlSearchResults" Margin="6"/>
                                        </ScrollViewer>
                                    </Border>
                                </StackPanel>

                                <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Or paste winstall.app script / package IDs (one per line):' 'או הדבק סקריפט / קישור winstall.app / מזהי חבילות:')))" FontSize="11.5" Foreground="$fgMuted" Margin="0,0,0,4"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBox x:Name="TxtSelectedPackageIds" Grid.Column="0" FlowDirection="LeftToRight" Background="$bgInput" Foreground="$fgMain" BorderBrush="$borderCol" Padding="8,5" Height="48" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11.5"/>
                                    <Button x:Name="BtnParseWinstall" Grid.Column="1" Style="{StaticResource WizBtn}" Content="$([System.Security.SecurityElement]::Escape((& $t 'Parse / Sync' 'פענח רשימה')))" Margin="6,0,0,0" VerticalAlignment="Top"/>
                                </Grid>
                            </StackPanel>
                        </StackPanel>
                    </Border>

                    <!-- OFFICE DETECTION & FULL CONFIGURATION -->
                    <Border Background="$bgCard" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="8" Padding="12">
                        <StackPanel>
                            <Border x:Name="BrdOfficeStatus" HorizontalAlignment="Stretch" CornerRadius="6" Padding="12,8" Margin="0,0,0,8" BorderThickness="1">
                                <TextBlock x:Name="TxtOfficeStatus" HorizontalAlignment="Stretch" TextWrapping="Wrap" FontWeight="SemiBold" FontSize="12.5"/>
                            </Border>

                            <Grid Margin="0,0,0,4">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <StackPanel Grid.Column="0" Orientation="Horizontal">
                                    <Border Background="#EA580C28" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                        <TextBlock Text="&#xE8A5;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#FB923C" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <CheckBox x:Name="ChkOffice" FontWeight="SemiBold" FontSize="13.5" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '6. Install Microsoft Office' '6. התקן את Microsoft Office')))"/>
                                </StackPanel>
                                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                    <Button x:Name="BtnOfficePreset2021" Style="{StaticResource CatPillBtn}" Margin="0,0,5,0" Content="365 → 2021"/>
                                    <Button x:Name="BtnOfficePreset2024" Style="{StaticResource CatPillBtn}" Margin="0" Content="365 → 2024"/>
                                </StackPanel>
                            </Grid>
                            <CheckBox x:Name="ChkOfficeSwitch" Margin="28,2,0,4" Foreground="#FBBF24" FontSize="12" Content="$([System.Security.SecurityElement]::Escape((& $t 'Switch / Replace existing Office (remove current first, e.g. 365 -> 2021)' 'החלף גרסת אופיס קיימת (הסר קיימת והתקן חדשה, לדוגמה 365 ← 2021)')))"/>

                            <StackPanel x:Name="PnlOfficeOptions" Margin="0,6,0,0">
                                <Grid Margin="0,0,0,8">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="0.95*"/>
                                        <ColumnDefinition Width="6"/>
                                        <ColumnDefinition Width="1.25*"/>
                                        <ColumnDefinition Width="6"/>
                                        <ColumnDefinition Width="0.65*"/>
                                        <ColumnDefinition Width="6"/>
                                        <ColumnDefinition Width="0.95*"/>
                                    </Grid.ColumnDefinitions>
                                    <StackPanel Grid.Column="0">
                                        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Version' 'גרסה')))" FontSize="11.5" Foreground="$fgMuted" Margin="0,0,0,3"/>
                                        <ComboBox x:Name="CmbOfficeVer" FlowDirection="LeftToRight" Padding="6,4"/>
                                    </StackPanel>
                                    <StackPanel Grid.Column="2">
                                        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Edition' 'מהדורה')))" FontSize="11.5" Foreground="$fgMuted" Margin="0,0,0,3"/>
                                        <ComboBox x:Name="CmbOfficeEd" FlowDirection="LeftToRight" Padding="6,4"/>
                                    </StackPanel>
                                    <StackPanel Grid.Column="4">
                                        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Arch' 'ארכיטקטורה')))" FontSize="11.5" Foreground="$fgMuted" Margin="0,0,0,3"/>
                                        <ComboBox x:Name="CmbOfficeArch" FlowDirection="LeftToRight" Padding="6,4"/>
                                    </StackPanel>
                                    <StackPanel Grid.Column="6">
                                        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Language' 'שפה')))" FontSize="11.5" Foreground="$fgMuted" Margin="0,0,0,3"/>
                                        <ComboBox x:Name="CmbOfficeLangQuick" IsTextSearchEnabled="True" MaxDropDownHeight="340" Padding="6,4"/>
                                    </StackPanel>
                                </Grid>

                                <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Office Apps Included:' 'אפליקציות אופיס להתקנה:')))" FontSize="11.5" Foreground="$fgMuted" Margin="0,0,0,4"/>
                                <WrapPanel x:Name="PnlOfficeApps" Margin="0,0,0,8"/>

                                <Grid Margin="0,0,0,4">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock x:Name="LblOfficeLangs" Grid.Column="0" Text="$([System.Security.SecurityElement]::Escape((& $t 'Languages (all 100+ Office C2R languages available):' 'שפות התקנה (כל 100+ שפות האופיס הרשמיות):')))" FontSize="11.5" Foreground="$fgMuted" VerticalAlignment="Center"/>
                                    <StackPanel Grid.Column="1" Orientation="Horizontal">
                                        <Button x:Name="BtnLangHeEn" Style="{StaticResource WizBtn}" Padding="7,3" FontSize="11" Content="עברית + EN" Margin="0,0,4,0"/>
                                        <Button x:Name="BtnLangHe" Style="{StaticResource WizBtn}" Padding="7,3" FontSize="11" Content="עברית" Margin="0,0,4,0"/>
                                        <Button x:Name="BtnLangEn" Style="{StaticResource WizBtn}" Padding="7,3" FontSize="11" Content="EN-US" Margin="0,0,4,0"/>
                                        <Button x:Name="BtnLangClear" Style="{StaticResource WizBtn}" Padding="7,3" FontSize="11" Content="$([System.Security.SecurityElement]::Escape((& $t 'Clear' 'נקה')))"/>
                                    </StackPanel>
                                </Grid>

                                <TextBox x:Name="TxtOfficeLangFilter" Background="$bgInput" Foreground="$fgMain" BorderBrush="$borderCol" Padding="7,4" Margin="0,0,0,4"/>
                                <Border Background="$bgInput" BorderBrush="$borderCol" BorderThickness="1" CornerRadius="6" Height="115" Margin="0,0,0,6">
                                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                                        <StackPanel x:Name="PnlOfficeLangList" Margin="6"/>
                                    </ScrollViewer>
                                </Border>
                                <TextBlock x:Name="TxtSelectedLangsSummary" FontSize="11.5" Foreground="#38BDF8" Margin="0,0,0,8" TextWrapping="Wrap"/>

                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="$([System.Security.SecurityElement]::Escape((& $t 'Product Key (optional):' 'מפתח מוצר (אופציונלי):')))" VerticalAlignment="Center" Foreground="$fgMuted" Margin="0,0,8,0"/>
                                    <TextBox x:Name="TxtOfficeKey" Grid.Column="1" Background="$bgInput" Foreground="$fgMain" BorderBrush="$borderCol" Padding="7,4" FontFamily="Consolas"/>
                                </Grid>
                            </StackPanel>
                        </StackPanel>
                    </Border>
                </StackPanel>
            </ScrollViewer>
        </Grid>

        <Grid Grid.Row="2" Margin="0,12,0,0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock Grid.Column="0" VerticalAlignment="Center" Foreground="$fgMuted" FontSize="12" Text="$([System.Security.SecurityElement]::Escape((& $t 'When this menu or app closes, temporary files are cleaned automatically.' 'בסיום או בסגירת התפריט, קבצי ההתקנה הזמניים מנוקים אוטומטית.')))"/>
            <Button x:Name="BtnCancel" Grid.Column="1" Style="{StaticResource WizBtn}" Padding="16,9" Content="$([System.Security.SecurityElement]::Escape((& $t 'Cancel & Clean' 'ביטול וניקוי')))" Margin="0,0,8,0"/>
            <Button x:Name="BtnStart" Grid.Column="2" Background="$accentCol" Foreground="White" BorderThickness="0" Padding="20,9" FontWeight="Bold" Cursor="Hand" Content="$([System.Security.SecurityElement]::Escape((& $t 'Start First Setup' 'התחל התקנה ראשונית')))"/>
        </Grid>
    </Grid>
</Window>
"@

    $reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
    $win = [System.Windows.Markup.XamlReader]::Load($reader)
    try {
        $wa = [System.Windows.SystemParameters]::WorkArea
        if ($wa.Width -gt 0 -and $wa.Height -gt 0) {
            $win.MaxWidth = [Math]::Floor($wa.Width * 0.96)
            $win.MaxHeight = [Math]::Floor($wa.Height * 0.95)
            if ($win.Width -gt $win.MaxWidth) { $win.Width = $win.MaxWidth }
            if ($win.Height -gt $win.MaxHeight) { $win.Height = $win.MaxHeight }
        }
    } catch { }
    if ($OwnerWindow) {
        try {
            $win.Owner = $OwnerWindow
            $win.WindowStartupLocation = 'CenterOwner'
        } catch { }
    }

    $c = @{}
    foreach ($name in @(
        'CmbProfile', 'BtnImportXml', 'BtnExportXml', 'ChkRestore', 'ChkDrivers', 'ChkHealth',
        'ChkDebloat', 'PnlDebloatSub', 'ChkDebloatApps', 'ChkDebloatBing', 'ChkDebloatTelemetry', 'ChkDebloatCopilot',
        'ChkSettings', 'PnlSettingsSub', 'ChkSetFileExt', 'ChkSetNumLock', 'ChkSetStartAds', 'ChkSetClassicMenu', 'ChkSetHighPerf', 'ChkSetGaming',
        'ChkCleanupTemp', 'ChkCleanupOnlineRoot',
        'ChkApps', 'PnlAppsSub', 'TxtSelectedAppsBadge', 'TxtWinstallSearch', 'BtnWinstallSearch', 'BtnWinstallReset', 'PnlWinstallCats',
        'PnlPopularApps', 'PnlSearchResultsWrap', 'PnlSearchResults', 'TxtSelectedPackageIds', 'BtnParseWinstall',
        'BrdOfficeStatus', 'TxtOfficeStatus', 'ChkOffice', 'ChkOfficeSwitch', 'BtnOfficePreset2021', 'BtnOfficePreset2024', 'PnlOfficeOptions', 'CmbOfficeVer', 'CmbOfficeEd', 'CmbOfficeArch', 'CmbOfficeLangQuick',
        'PnlOfficeApps', 'BtnLangHeEn', 'BtnLangHe', 'BtnLangEn', 'BtnLangClear', 'TxtOfficeLangFilter', 'PnlOfficeLangList', 'TxtSelectedLangsSummary', 'TxtOfficeKey',
        'BtnCancel', 'BtnStart'
    )) {
        $c[$name] = $win.FindName($name)
    }

    $c.ChkCleanupOnlineRoot.IsChecked = ($env:TECHFLEX_ONLINE_EPHEMERAL -eq '1')
    $c.TxtWinstallSearch.ToolTip = & $t 'Search package name on winstall / winget (e.g. VLC, Firefox, Discord)' 'חפש תוכנה ב-winstall / winget'
    $c.TxtOfficeLangFilter.ToolTip = & $t 'Type to filter languages (e.g. French, Arabic, Russian, he-il)' 'הקלד לחיפוש שפה (למשל Arabic, French, Russian)'

    $selectedIds = [System.Collections.Generic.List[string]]::new()
    $popularCheckMap = @{}
    $searchCheckMap = @{}
    $updatingApps = $false

    $updateSelectedBadge = {
        if (-not $c.ChkApps.IsChecked) {
            $c.TxtSelectedAppsBadge.Text = (& $t '0 selected (disabled)' '0 נבחרו (כבוי)')
        } else {
            $c.TxtSelectedAppsBadge.Text = (& $t ("$($selectedIds.Count) selected") ("נבחרו $($selectedIds.Count)"))
        }
    }

    $syncCheckboxesOnly = {
        $updatingApps = $true
        try {
            foreach ($k in $popularCheckMap.Keys) {
                $popularCheckMap[$k].IsChecked = ($selectedIds -contains $k)
            }
            foreach ($k in $searchCheckMap.Keys) {
                $searchCheckMap[$k].IsChecked = ($selectedIds -contains $k)
            }
            & $updateSelectedBadge
        } finally {
            $updatingApps = $false
        }
    }

    $syncTextAndPopular = {
        $updatingApps = $true
        try {
            $c.TxtSelectedPackageIds.Text = ($selectedIds -join "`r`n")
            & $syncCheckboxesOnly
        } finally {
            $updatingApps = $false
        }
    }

    $setProfileDefaults = {
        $idx = [math]::Max(0, $c.CmbProfile.SelectedIndex)
        $p = $profiles[$idx]
        $selectedIds.Clear()
        foreach ($aid in $p.Apps) {
            if (-not $selectedIds.Contains($aid)) { [void]$selectedIds.Add($aid) }
        }
        $c.ChkDebloat.IsChecked = [bool]$p.Debloat
        $c.ChkSetGaming.IsChecked = [bool]$p.GamingTweaks
        if ($renderPopularApps) { & $renderPopularApps -SortCheckedFirst:$true }
        & $syncTextAndPopular
    }

    $catMeta = @{
        'all'       = @{ Glyph = [char]0xE71D; En = 'All';      He = 'הכל';       Color = '#38BDF8' }
        'browser'   = @{ Glyph = [char]0xE774; En = 'Browsers'; He = 'דפדפנים';   Color = '#60A5FA' }
        'utilities' = @{ Glyph = [char]0xE90F; En = 'Tools';    He = 'כלים';      Color = '#A78BFA' }
        'docs'      = @{ Glyph = [char]0xE8A5; En = 'Docs';     He = 'מסמכים';    Color = '#F59E0B' }
        'comms'     = @{ Glyph = [char]0xE8BD; En = 'Chat';     He = 'תקשורת';    Color = '#34D399' }
        'media'     = @{ Glyph = [char]0xE8B2; En = 'Media';    He = 'מדיה';      Color = '#F472B6' }
        'network'   = @{ Glyph = [char]0xE968; En = 'Network';  He = 'רשת';       Color = '#2DD4BF' }
        'security'  = @{ Glyph = [char]0xE72E; En = 'Security'; He = 'אבטחה';     Color = '#FB7185' }
        'dev'       = @{ Glyph = [char]0xE943; En = 'Dev';      He = 'פיתוח';     Color = '#818CF8' }
    }
    $activeAppCategory = 'all'

    $newIconElement = {
        param([string]$IconUrl, [string]$Letter, [string]$BgHex = '#2563EB')
        $grid = New-Object System.Windows.Controls.Grid
        $grid.Width = 18; $grid.Height = 18; $grid.Margin = '0,0,5,0'
        $grid.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
        $badge = New-Object System.Windows.Controls.Border
        $badge.CornerRadius = [System.Windows.CornerRadius]::new(4)
        $badge.Background = $BgHex
        $txt = New-Object System.Windows.Controls.TextBlock
        $txt.Text = if ($Letter) { $Letter } else { '?' }
        $txt.FontSize = 10; $txt.FontWeight = [System.Windows.FontWeights]::Bold
        $txt.Foreground = [System.Windows.Media.Brushes]::White
        $txt.HorizontalAlignment = 'Center'; $txt.VerticalAlignment = 'Center'
        $badge.Child = $txt
        [void]$grid.Children.Add($badge)

        if (-not [string]::IsNullOrWhiteSpace($IconUrl)) {
            try {
                $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
                $bmp.BeginInit()
                $bmp.UriSource = [Uri]$IconUrl
                $bmp.DecodePixelWidth = 32
                $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                $bmp.EndInit()
                $img = New-Object System.Windows.Controls.Image
                $img.Source = $bmp
                $img.Width = 18; $img.Height = 18
                $img.Stretch = [System.Windows.Media.Stretch]::Uniform
                [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($img, [System.Windows.Media.BitmapScalingMode]::HighQuality)
                $img.Add_ImageFailed({ try { $this.Visibility = 'Collapsed' } catch { } })
                [void]$grid.Children.Add($img)
            } catch { }
        }
        return $grid
    }

    $newAppCheckCard = {
        param([string]$AppId, [string]$AppName, [string]$IconUrl, [string]$CatKey, [bool]$IsSearchItem = $false)
        if (-not $IconUrl -and (Get-Command Get-TfxAppIcon -ErrorAction SilentlyContinue)) {
            $IconUrl = Get-TfxAppIcon $AppId
        }
        $catColor = if ($catMeta.ContainsKey($CatKey)) { $catMeta[$CatKey].Color } else { '#2563EB' }
        $letter = if ($AppName.Trim()) { $AppName.Trim().Substring(0, 1).ToUpper() } else { '?' }

        $chip = New-Object System.Windows.Controls.Border
        $chip.Background = '#0B122066'
        $chip.BorderBrush = $borderCol
        $chip.BorderThickness = '1'
        $chip.CornerRadius = '6'
        $chip.Padding = '6,3'
        $chip.Margin = '2,2,5,4'
        $chip.ToolTip = $AppId

        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Margin = '0'
        $cb.Tag = $AppId
        $cb.IsChecked = ($selectedIds -contains $AppId)

        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Orientation = 'Horizontal'
        $sp.VerticalAlignment = 'Center'
        [void]$sp.Children.Add((& $newIconElement $IconUrl $letter $catColor))
        $lbl = New-Object System.Windows.Controls.TextBlock
        $lbl.Text = if ($IsSearchItem) { "$AppName [$AppId]" } else { $AppName }
        $lbl.FontSize = 11.5
        $lbl.VerticalAlignment = 'Center'
        [void]$sp.Children.Add($lbl)
        $cb.Content = $sp

        $cb.Add_Click({
            if ($updatingApps) { return }
            $id = [string]$this.Tag
            if ($this.IsChecked) {
                if (-not $selectedIds.Contains($id)) { [void]$selectedIds.Add($id) }
            } else {
                [void]$selectedIds.Remove($id)
            }
            & $syncTextAndPopular
        })
        $chip.Child = $cb
        return [PSCustomObject]@{ Chip = $chip; CheckBox = $cb }
    }

    foreach ($p in $profiles) {
        [void]$c.CmbProfile.Items.Add($(if ($Hebrew) { $p.He } else { $p.En }))
    }

    $catButtons = @{}
    $renderPopularApps = {
        param([switch]$SortCheckedFirst)
        $c.PnlPopularApps.Children.Clear()
        $popularCheckMap.Clear()
        $listToShow = @($popularApps | Where-Object {
            $appCat = if ($_.PSObject.Properties['Category'] -and $_.Category) { [string]$_.Category } else { 'utilities' }
            ($activeAppCategory -eq 'all' -or $appCat -eq $activeAppCategory)
        })
        if ($SortCheckedFirst) {
            $checkedPart = @($listToShow | Where-Object { $selectedIds -contains $_.Id })
            $uncheckedPart = @($listToShow | Where-Object { $selectedIds -notcontains $_.Id })
            $listToShow = @($checkedPart + $uncheckedPart)
        }
        foreach ($app in $listToShow) {
            $appCat = if ($app.PSObject.Properties['Category'] -and $app.Category) { [string]$app.Category } else { 'utilities' }
            $iconU = if ($app.PSObject.Properties['IconUrl']) { [string]$app.IconUrl } else { '' }
            $card = & $newAppCheckCard $app.Id $app.Name $iconU $appCat $false
            $popularCheckMap[$app.Id] = $card.CheckBox
            [void]$c.PnlPopularApps.Children.Add($card.Chip)
        }
    }
    foreach ($ck in @('all', 'browser', 'docs', 'comms', 'media', 'utilities', 'network', 'security', 'dev')) {
        $m = $catMeta[$ck]
        $btn = New-Object System.Windows.Controls.Button
        $btn.Tag = $ck
        $btn.Padding = '7,3'
        $btn.Margin = '0,0,5,4'
        $btn.Cursor = 'Hand'
        $btn.BorderThickness = '1'
        $btn.Background = $bgInput
        $btn.BorderBrush = $borderCol
        $btn.Foreground = $fgMain
        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Orientation = 'Horizontal'
        $ic = New-Object System.Windows.Controls.TextBlock
        $ic.Text = [string]$m.Glyph
        $ic.FontFamily = New-Object System.Windows.Media.FontFamily('Segoe MDL2 Assets')
        $ic.FontSize = 11
        $ic.Foreground = $m.Color
        $ic.VerticalAlignment = 'Center'
        $ic.Margin = '0,0,4,0'
        $tx = New-Object System.Windows.Controls.TextBlock
        $tx.Text = if ($Hebrew) { $m.He } else { $m.En }
        $tx.FontSize = 11
        $tx.VerticalAlignment = 'Center'
        [void]$sp.Children.Add($ic)
        [void]$sp.Children.Add($tx)
        $btn.Content = $sp
        $btn.Add_Click({
            $activeAppCategory = [string]$this.Tag
            foreach ($k in $catButtons.Keys) {
                $catButtons[$k].Background = if ($k -eq $activeAppCategory) { '#1E3A5F' } else { $bgInput }
                $catButtons[$k].BorderBrush = if ($k -eq $activeAppCategory) { '#38BDF8' } else { $borderCol }
            }
            & $renderPopularApps
        })
        $catButtons[$ck] = $btn
        [void]$c.PnlWinstallCats.Children.Add($btn)
    }
    $catButtons['all'].Background = '#1E3A5F'
    $catButtons['all'].BorderBrush = '#38BDF8'
    & $renderPopularApps

    $c.CmbProfile.Add_SelectionChanged({ & $setProfileDefaults })
    $c.BtnWinstallReset.Add_Click({ & $setProfileDefaults })
    $c.CmbProfile.SelectedIndex = 0

    $c.BtnParseWinstall.Add_Click({
        $raw = $c.TxtSelectedPackageIds.Text
        $resolved = if (Get-Command Resolve-WinstallPackageIds -ErrorAction SilentlyContinue) {
            @(Resolve-WinstallPackageIds -InputText $raw)
        } else {
            @($raw -split '[\r\n,\s]+' | Where-Object { $_ -match '^[A-Za-z0-9._-]+$' } | Select-Object -Unique)
        }
        $selectedIds.Clear()
        foreach ($r in $resolved) {
            if (-not $selectedIds.Contains($r)) { [void]$selectedIds.Add($r) }
        }
        & $syncTextAndPopular
    })

    $c.TxtSelectedPackageIds.Add_TextChanged({
        if ($updatingApps) { return }
        $rawLines = @($c.TxtSelectedPackageIds.Text -split '[\r\n,]+' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^#' } | Select-Object -Unique)
        $parsedIds = @()
        foreach ($ln in $rawLines) {
            if ($ln -match '--id\s+([A-Za-z0-9._-]+)') { $parsedIds += $Matches[1] }
            elseif ($ln -match '^[A-Za-z0-9][A-Za-z0-9._+-]{1,}$') { $parsedIds += $ln }
        }
        $selectedIds.Clear()
        foreach ($pidItem in ($parsedIds | Select-Object -Unique)) {
            [void]$selectedIds.Add($pidItem)
        }
        & $syncCheckboxesOnly
    })

    $runSearch = {
        $q = $c.TxtWinstallSearch.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($q)) {
            $c.PnlSearchResultsWrap.Visibility = 'Collapsed'
            return
        }
        $c.BtnWinstallSearch.IsEnabled = $false
        $c.PnlSearchResults.Children.Clear()
        $searchCheckMap.Clear()
        $c.PnlSearchResultsWrap.Visibility = 'Visible'
        $lblWait = New-Object System.Windows.Controls.TextBlock
        $lblWait.Text = & $t 'Searching winstall...' 'מחפש ב-winstall...'
        $lblWait.Foreground = $fgMuted
        [void]$c.PnlSearchResults.Children.Add($lblWait)

        try {
            $res = if (Get-Command Get-WinstallApps -ErrorAction SilentlyContinue) {
                Get-WinstallApps -Kind 'search' -Query $q -Limit 18
            } else { $null }
            $c.PnlSearchResults.Children.Clear()
            $items = if ($res -and $res.Items) { @($res.Items) } else { @() }
            if ($items.Count -eq 0) {
                $none = New-Object System.Windows.Controls.TextBlock
                $none.Text = & $t 'No packages found.' 'לא נמצאו תוכנות מתאימות.'
                $none.Foreground = $fgMuted
                [void]$c.PnlSearchResults.Children.Add($none)
            } else {
                foreach ($it in $items) {
                    $sIcon = if ($it.PSObject.Properties['IconUrl']) { [string]$it.IconUrl } else { '' }
                    $sCard = & $newAppCheckCard $it.Id $it.Name $sIcon 'utilities' $true
                    $searchCheckMap[$it.Id] = $sCard.CheckBox
                    [void]$c.PnlSearchResults.Children.Add($sCard.Chip)
                }
            }
        } catch {
            $c.PnlSearchResults.Children.Clear()
            $err = New-Object System.Windows.Controls.TextBlock
            $err.Text = $_.Exception.Message
            [void]$c.PnlSearchResults.Children.Add($err)
        } finally {
            $c.BtnWinstallSearch.IsEnabled = $true
        }
    }
    $c.BtnWinstallSearch.Add_Click($runSearch)
    $c.TxtWinstallSearch.Add_KeyDown({
        if ($_.Key -eq 'Return') { & $runSearch }
    })

    # Enable/disable sub-panels cleanly
    $c.ChkDebloat.Add_Click({ $c.PnlDebloatSub.IsEnabled = [bool]$c.ChkDebloat.IsChecked })
    $c.ChkSettings.Add_Click({ $c.PnlSettingsSub.IsEnabled = [bool]$c.ChkSettings.IsChecked })
    $c.ChkApps.Add_Click({ $c.PnlAppsSub.IsEnabled = [bool]$c.ChkApps.IsChecked; & $updateSelectedBadge })

    # Office status + configurator
    $c.TxtOfficeStatus.Inlines.Clear()
    if ($officeStatus.Installed) {
        $c.BrdOfficeStatus.Background = '#10B98122'
        $c.BrdOfficeStatus.BorderBrush = '#10B981'
        if ($Hebrew) {
            $c.TxtOfficeStatus.Inlines.Add((New-Object System.Windows.Documents.Run("זוהה Microsoft Office מותקן: ")))
            $idRun = New-Object System.Windows.Documents.Run(([string][char]0x200E + $officeStatus.Summary))
            $idRun.Foreground = '#6EE7B7'
            $c.TxtOfficeStatus.Inlines.Add($idRun)
        } else {
            $c.TxtOfficeStatus.Inlines.Add((New-Object System.Windows.Documents.Run("Microsoft Office is installed: $($officeStatus.Summary)")))
        }
        $c.ChkOffice.IsChecked = $false
        $c.ChkOfficeSwitch.IsEnabled = $true
        $c.ChkOfficeSwitch.IsChecked = $false
    } else {
        $c.BrdOfficeStatus.Background = '#F59E0B22'
        $c.BrdOfficeStatus.BorderBrush = '#F59E0B'
        $c.TxtOfficeStatus.Text = (& $t 'Microsoft Office is NOT installed on this PC. Would you like to install Office?' 'Microsoft Office אינו מותקן במחשב זה — האם ברצונך להתקין אופיס?')
        $c.ChkOffice.IsChecked = $true
        $c.ChkOfficeSwitch.IsEnabled = $true
        $c.ChkOfficeSwitch.IsChecked = $false
    }
    $c.PnlOfficeOptions.IsEnabled = [bool]$c.ChkOffice.IsChecked
    $c.ChkOffice.Add_Click({
        $c.PnlOfficeOptions.IsEnabled = [bool]$c.ChkOffice.IsChecked
        if (-not $c.ChkOffice.IsChecked) { $c.ChkOfficeSwitch.IsChecked = $false }
    })
    $c.ChkOfficeSwitch.Add_Click({
        if ($c.ChkOfficeSwitch.IsChecked) {
            $c.ChkOffice.IsChecked = $true
            $c.PnlOfficeOptions.IsEnabled = $true
        }
    })
    $selectOfficeSwitchPreset = {
        param([string]$TargetVerId, [string]$TargetProdId)
        $c.ChkOffice.IsChecked = $true
        $c.ChkOfficeSwitch.IsChecked = $true
        $c.PnlOfficeOptions.IsEnabled = $true
        for ($vi = 0; $vi -lt $officeVersions.Count; $vi++) {
            if ($officeVersions[$vi].Id -eq $TargetVerId) {
                $c.CmbOfficeVer.SelectedIndex = $vi
                for ($ei = 0; $ei -lt $officeVersions[$vi].Editions.Count; $ei++) {
                    if ($officeVersions[$vi].Editions[$ei].ProductId -eq $TargetProdId) {
                        $c.CmbOfficeEd.SelectedIndex = $ei; break
                    }
                }
                break
            }
        }
    }
    $c.BtnOfficePreset2021.Add_Click({ & $selectOfficeSwitchPreset '2021' 'ProPlus2021Volume' })
    $c.BtnOfficePreset2024.Add_Click({ & $selectOfficeSwitchPreset '2024' 'ProPlus2024Volume' })

    foreach ($v in $officeVersions) {
        [void]$c.CmbOfficeVer.Items.Add($v.DisplayName)
    }
    [void]$c.CmbOfficeArch.Items.Add('64-bit (x64)')
    [void]$c.CmbOfficeArch.Items.Add('32-bit (x86)')
    $c.CmbOfficeArch.SelectedIndex = 0

    $officeAppCheckBoxes = @{}
    $populateOfficeApps = {
        $c.PnlOfficeApps.Children.Clear()
        $officeAppCheckBoxes.Clear()
        $vObj = if ($c.CmbOfficeVer.SelectedIndex -ge 0) { $officeVersions[$c.CmbOfficeVer.SelectedIndex] } else { $null }
        $edObj = if ($vObj -and $c.CmbOfficeEd.SelectedIndex -ge 0) { $vObj.Editions[$c.CmbOfficeEd.SelectedIndex] } else { $null }
        $availIds = if ($vObj -and $edObj -and (Get-Command Get-OfficeAvailableAppIds -ErrorAction SilentlyContinue)) {
            @(Get-OfficeAvailableAppIds -VersionId $vObj.Id -ProductId $edObj.ProductId)
        } else {
            @('Word', 'Excel', 'PowerPoint', 'Outlook', 'OneNote', 'Access', 'Publisher')
        }
        foreach ($appObj in $officeAppsCatalog) {
            if ($availIds -notcontains $appObj.Id) { continue }
            $acb = New-Object System.Windows.Controls.CheckBox
            $acb.IsChecked = [bool]$appObj.DefaultSelected
            $acb.Tag = $appObj.OdtExcludeId
            $acb.Margin = '0,2,12,2'
            $appSp = New-Object System.Windows.Controls.StackPanel
            $appSp.Orientation = 'Horizontal'
            $appSp.VerticalAlignment = 'Center'
            $abg = New-Object System.Windows.Controls.Border
            $abg.Width = 17; $abg.Height = 17; $abg.CornerRadius = '4'
            $abg.Background = if ($appObj.Color) { $appObj.Color } else { '#2563EB' }
            $abg.Margin = '0,0,5,0'
            $altr = New-Object System.Windows.Controls.TextBlock
            $altr.Text = if ($appObj.Letter) { $appObj.Letter } else { $appObj.Short.Substring(0, 1) }
            $altr.FontSize = 10; $altr.FontWeight = [System.Windows.FontWeights]::Bold
            $altr.Foreground = [System.Windows.Media.Brushes]::White
            $altr.HorizontalAlignment = 'Center'; $altr.VerticalAlignment = 'Center'
            $abg.Child = $altr
            $albl = New-Object System.Windows.Controls.TextBlock
            $albl.Text = $appObj.Short
            $albl.FontSize = 12
            $albl.VerticalAlignment = 'Center'
            [void]$appSp.Children.Add($abg)
            [void]$appSp.Children.Add($albl)
            $acb.Content = $appSp
            $officeAppCheckBoxes[$appObj.Id] = $acb
            [void]$c.PnlOfficeApps.Children.Add($acb)
        }
    }

    $c.CmbOfficeVer.Add_SelectionChanged({
        $c.CmbOfficeEd.Items.Clear()
        if ($c.CmbOfficeVer.SelectedIndex -lt 0 -or $c.CmbOfficeVer.SelectedIndex -ge $officeVersions.Count) { return }
        $vObj = $officeVersions[$c.CmbOfficeVer.SelectedIndex]
        foreach ($ed in $vObj.Editions) { [void]$c.CmbOfficeEd.Items.Add($ed.Name) }
        if ($c.CmbOfficeEd.Items.Count -gt 0) { $c.CmbOfficeEd.SelectedIndex = 0 }
        & $populateOfficeApps
    })
    $c.CmbOfficeEd.Add_SelectionChanged({ & $populateOfficeApps })
    if ($c.CmbOfficeVer.Items.Count -gt 0) { $c.CmbOfficeVer.SelectedIndex = 0 }

    # All 105+ Office languages: synced between top quick dropdown + multi-language checklist
    $selectedOfficeLangs = [System.Collections.Generic.List[string]]::new()
    if ($Hebrew) {
        [void]$selectedOfficeLangs.Add('he-il')
        [void]$selectedOfficeLangs.Add('en-us')
    } else {
        [void]$selectedOfficeLangs.Add('en-us')
    }

    $quickLangOptions = @(
        [PSCustomObject]@{ Label = $(if ($Hebrew) { 'עברית + אנגלית (he-il + en-us)' } else { 'Hebrew + English (he-il + en-us)' }); Codes = @('he-il', 'en-us') },
        [PSCustomObject]@{ Label = $(if ($Hebrew) { 'עברית (he-il)' } else { 'Hebrew (he-il)' }); Codes = @('he-il') },
        [PSCustomObject]@{ Label = $(if ($Hebrew) { 'אנגלית (en-us)' } else { 'English (en-us)' }); Codes = @('en-us') }
    )
    foreach ($ol in $officeLangCatalog) {
        $quickLangOptions += [PSCustomObject]@{
            Label = "$($ol.Name) - $($ol.NativeName) [$($ol.Code)]"
            Codes = @($ol.Code)
        }
    }
    foreach ($qo in $quickLangOptions) {
        [void]$c.CmbOfficeLangQuick.Items.Add($qo.Label)
    }

    $syncingOfficeLang = $false
    $langCheckMap = @{}
    $updateLangSummary = {
        $text = if ($selectedOfficeLangs.Count -gt 0) { $selectedOfficeLangs -join ', ' } else { 'en-us' }
        $c.TxtSelectedLangsSummary.Text = (& $t "Selected Office languages: $text" "שפות אופיס שנבחרו: $text")
    }
    $rebuildLangList = {
        $filter = $c.TxtOfficeLangFilter.Text.Trim().ToLowerInvariant()
        $c.PnlOfficeLangList.Children.Clear()
        $langCheckMap.Clear()
        foreach ($l in $officeLangCatalog) {
            $hay = "$($l.Name) $($l.NativeName) $($l.Code)".ToLowerInvariant()
            if ($filter -and ($hay -notlike "*$filter*")) { continue }
            $lcb = New-Object System.Windows.Controls.CheckBox
            $lcb.Content = "$($l.Name) - $($l.NativeName) [$($l.Code)]"
            $lcb.Tag = $l.Code
            $lcb.IsChecked = ($selectedOfficeLangs -contains $l.Code)
            $lcb.Margin = '2,2,2,2'
            $lcb.Add_Click({
                $code = [string]$this.Tag
                if ($this.IsChecked) {
                    if (-not $selectedOfficeLangs.Contains($code)) { [void]$selectedOfficeLangs.Add($code) }
                } else {
                    [void]$selectedOfficeLangs.Remove($code)
                }
                & $updateLangSummary
            })
            $langCheckMap[$l.Code] = $lcb
            [void]$c.PnlOfficeLangList.Children.Add($lcb)
        }
        & $updateLangSummary
    }

    $c.CmbOfficeLangQuick.Add_SelectionChanged({
        if ($syncingOfficeLang) { return }
        $qi = $c.CmbOfficeLangQuick.SelectedIndex
        if ($qi -lt 0 -or $qi -ge $quickLangOptions.Count) { return }
        $syncingOfficeLang = $true
        try {
            $selectedOfficeLangs.Clear()
            foreach ($code in $quickLangOptions[$qi].Codes) {
                if (-not $selectedOfficeLangs.Contains($code)) { [void]$selectedOfficeLangs.Add($code) }
            }
            & $rebuildLangList
        } finally {
            $syncingOfficeLang = $false
        }
    })
    $syncingOfficeLang = $true
    $c.CmbOfficeLangQuick.SelectedIndex = if ($Hebrew) { 0 } else { 2 }
    $syncingOfficeLang = $false

    $c.TxtOfficeLangFilter.Add_TextChanged({ & $rebuildLangList })
    $c.BtnLangHeEn.Add_Click({ $c.CmbOfficeLangQuick.SelectedIndex = 0 })
    $c.BtnLangHe.Add_Click({ $c.CmbOfficeLangQuick.SelectedIndex = 1 })
    $c.BtnLangEn.Add_Click({ $c.CmbOfficeLangQuick.SelectedIndex = 2 })
    $c.BtnLangClear.Add_Click({ $selectedOfficeLangs.Clear(); & $rebuildLangList })
    & $rebuildLangList

    $buildChoiceFromUi = {
        $raw = $c.TxtSelectedPackageIds.Text
        $finalIds = if (Get-Command Resolve-WinstallPackageIds -ErrorAction SilentlyContinue) {
            @(Resolve-WinstallPackageIds -InputText $raw)
        } else {
            @($raw -split '[\r\n,\s]+' | Where-Object { $_ -match '^[A-Za-z0-9._-]+$' } | Select-Object -Unique)
        }

        $chosenSteps = @()
        if ($c.ChkRestore.IsChecked) { $chosenSteps += 'restore' }
        if ($c.ChkDrivers.IsChecked) { $chosenSteps += 'drivers' }
        if ($c.ChkApps.IsChecked) { $chosenSteps += 'apps' }
        if ($c.ChkOffice.IsChecked) { $chosenSteps += 'office' }
        if ($c.ChkDebloat.IsChecked) { $chosenSteps += 'debloat' }
        if ($c.ChkSettings.IsChecked) { $chosenSteps += 'settings' }
        if ($c.ChkHealth.IsChecked) { $chosenSteps += 'health' }

        $offCfg = $null
        if ($c.ChkOffice.IsChecked -and $officeVersions.Count -gt 0) {
            $vObj = $officeVersions[[math]::Max(0, $c.CmbOfficeVer.SelectedIndex)]
            $edObj = $vObj.Editions[[math]::Max(0, $c.CmbOfficeEd.SelectedIndex)]
            $excludedIds = @()
            foreach ($k in $officeAppCheckBoxes.Keys) {
                $box = $officeAppCheckBoxes[$k]
                if (-not $box.IsChecked -and $box.Tag) { $excludedIds += [string]$box.Tag }
            }
            $langsToUse = if ($selectedOfficeLangs.Count -gt 0) { @($selectedOfficeLangs.ToArray()) } else { @('en-us') }
            $offCfg = @{
                VersionId      = $vObj.Id
                ProductId      = $edObj.ProductId
                Channel        = $edObj.Channel
                Architecture   = if ($c.CmbOfficeArch.SelectedIndex -eq 1) { '32' } else { '64' }
                Languages      = $langsToUse
                ExcludedAppIds = $excludedIds
                ProductKey     = $c.TxtOfficeKey.Text.Trim()
                SwitchExisting = [bool]$c.ChkOfficeSwitch.IsChecked
                SilentInstall  = $true
            }
        }

        return [PSCustomObject]@{
            Profile                  = $profiles[[math]::Max(0, $c.CmbProfile.SelectedIndex)].Id
            Steps                    = $chosenSteps
            AppIds                   = $finalIds
            DebloatOptions           = @{
                RemoveBloatApps     = [bool]$c.ChkDebloatApps.IsChecked
                DisableTelemetry    = [bool]$c.ChkDebloatTelemetry.IsChecked
                DisableBingAndAds   = [bool]$c.ChkDebloatBing.IsChecked
                DisableCopilotAndAi = [bool]$c.ChkDebloatCopilot.IsChecked
            }
            SettingsOptions          = @{
                ShowFileExt        = [bool]$c.ChkSetFileExt.IsChecked
                NumLockOn          = [bool]$c.ChkSetNumLock.IsChecked
                DisableStartAds    = [bool]$c.ChkSetStartAds.IsChecked
                ClassicContextMenu = [bool]$c.ChkSetClassicMenu.IsChecked
                HighPerfPower      = [bool]$c.ChkSetHighPerf.IsChecked
                GamingTweaks       = [bool]$c.ChkSetGaming.IsChecked
            }
            OfficeConfig             = $offCfg
            CleanupTempFiles         = [bool]$c.ChkCleanupTemp.IsChecked
            CleanupOnlineInstallRoot = [bool]$c.ChkCleanupOnlineRoot.IsChecked
        }
    }

    $applyChoiceToUi = {
        param($cfg)
        if (-not $cfg) { return }
        # Update selected apps BEFORE profile SelectionChanged would overwrite them
        for ($pi = 0; $pi -lt $profiles.Count; $pi++) {
            if ($profiles[$pi].Id -eq $cfg.Profile) { $c.CmbProfile.SelectedIndex = $pi; break }
        }
        $stepsSet = @($cfg.Steps)
        $c.ChkRestore.IsChecked = ($stepsSet -contains 'restore')
        $c.ChkDrivers.IsChecked = ($stepsSet -contains 'drivers')
        $c.ChkApps.IsChecked = ($stepsSet -contains 'apps')
        $c.PnlAppsSub.IsEnabled = [bool]$c.ChkApps.IsChecked
        $c.ChkDebloat.IsChecked = ($stepsSet -contains 'debloat')
        $c.PnlDebloatSub.IsEnabled = [bool]$c.ChkDebloat.IsChecked
        $c.ChkSettings.IsChecked = ($stepsSet -contains 'settings')
        $c.PnlSettingsSub.IsEnabled = [bool]$c.ChkSettings.IsChecked
        $c.ChkHealth.IsChecked = ($stepsSet -contains 'health')

        $selectedIds.Clear()
        foreach ($aid in @($cfg.AppIds | Where-Object { $_ })) {
            if (-not $selectedIds.Contains($aid)) { [void]$selectedIds.Add($aid) }
        }
        & $syncTextAndPopular

        if ($cfg.DebloatOptions) {
            $c.ChkDebloatApps.IsChecked = [bool]$cfg.DebloatOptions.RemoveBloatApps
            $c.ChkDebloatBing.IsChecked = [bool]$cfg.DebloatOptions.DisableBingAndAds
            $c.ChkDebloatTelemetry.IsChecked = [bool]$cfg.DebloatOptions.DisableTelemetry
            $c.ChkDebloatCopilot.IsChecked = [bool]$cfg.DebloatOptions.DisableCopilotAndAi
        }
        if ($cfg.SettingsOptions) {
            $c.ChkSetFileExt.IsChecked = [bool]$cfg.SettingsOptions.ShowFileExt
            $c.ChkSetNumLock.IsChecked = [bool]$cfg.SettingsOptions.NumLockOn
            $c.ChkSetStartAds.IsChecked = [bool]$cfg.SettingsOptions.DisableStartAds
            $c.ChkSetClassicMenu.IsChecked = [bool]$cfg.SettingsOptions.ClassicContextMenu
            $c.ChkSetHighPerf.IsChecked = [bool]$cfg.SettingsOptions.HighPerfPower
            $c.ChkSetGaming.IsChecked = [bool]$cfg.SettingsOptions.GamingTweaks
        }

        $hasOffice = ($stepsSet -contains 'office') -and ($null -ne $cfg.OfficeConfig)
        $c.ChkOffice.IsChecked = $hasOffice
        $c.ChkOfficeSwitch.IsChecked = [bool]($hasOffice -and $cfg.OfficeConfig.SwitchExisting)
        $c.PnlOfficeOptions.IsEnabled = $hasOffice
        if ($cfg.OfficeConfig) {
            $oc = $cfg.OfficeConfig
            for ($vi = 0; $vi -lt $officeVersions.Count; $vi++) {
                if ($officeVersions[$vi].Id -eq $oc.VersionId) {
                    $c.CmbOfficeVer.SelectedIndex = $vi
                    for ($ei = 0; $ei -lt $officeVersions[$vi].Editions.Count; $ei++) {
                        if ($officeVersions[$vi].Editions[$ei].ProductId -eq $oc.ProductId) {
                            $c.CmbOfficeEd.SelectedIndex = $ei; break
                        }
                    }
                    break
                }
            }
            $c.CmbOfficeArch.SelectedIndex = if ($oc.Architecture -eq '32') { 1 } else { 0 }
            $exclList = @($oc.ExcludedAppIds)
            foreach ($ak in $officeAppCheckBoxes.Keys) {
                $box = $officeAppCheckBoxes[$ak]
                if ($box.Tag) { $box.IsChecked = ($exclList -notcontains [string]$box.Tag) }
            }
            $selectedOfficeLangs.Clear()
            foreach ($lc in @($oc.Languages | Where-Object { $_ })) {
                if (-not $selectedOfficeLangs.Contains($lc)) { [void]$selectedOfficeLangs.Add($lc) }
            }
            $syncingOfficeLang = $true
            try {
                if ($oc.Languages.Count -eq 1) {
                    for ($qi = 0; $qi -lt $quickLangOptions.Count; $qi++) {
                        if ($quickLangOptions[$qi].Codes.Count -eq 1 -and $quickLangOptions[$qi].Codes[0] -eq $oc.Languages[0]) {
                            $c.CmbOfficeLangQuick.SelectedIndex = $qi; break
                        }
                    }
                } elseif (($oc.Languages -contains 'he-il') -and ($oc.Languages -contains 'en-us')) {
                    $c.CmbOfficeLangQuick.SelectedIndex = 0
                }
            } finally { $syncingOfficeLang = $false }
            & $rebuildLangList
            $c.TxtOfficeKey.Text = [string]$oc.ProductKey
        }

        $c.ChkCleanupTemp.IsChecked = [bool]$cfg.CleanupTempFiles
        $c.ChkCleanupOnlineRoot.IsChecked = [bool]$cfg.CleanupOnlineInstallRoot
    }

    $c.BtnExportXml.Add_Click({
        $cfg = & $buildChoiceFromUi
        $dlg = New-Object Microsoft.Win32.SaveFileDialog
        $dlg.Filter = 'TechFlex Setup XML (*.xml)|*.xml'
        $dlg.DefaultExt = '.xml'
        $dlg.FileName = "techflex-firstsetup-$($cfg.Profile).xml"
        $repDir = Join-Path $env:USERPROFILE 'Documents\TechFlex-Reports'
        if (-not (Test-Path -LiteralPath $repDir)) { New-Item -ItemType Directory -Path $repDir -Force | Out-Null }
        $dlg.InitialDirectory = $repDir
        if ($dlg.ShowDialog($win)) {
            Export-FirstSetupProfileXml -Config $cfg -Path $dlg.FileName | Out-Null
            [System.Windows.MessageBox]::Show($win, (& $t "Saved setup XML:`n$($dlg.FileName)" "קובץ ההגדרות נשמר בהצלחה:`n$($dlg.FileName)"), (& $t 'Export XML' 'ייצוא XML'), 'OK', 'Information') | Out-Null
        }
    })

    $c.BtnImportXml.Add_Click({
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Filter = 'TechFlex Setup XML (*.xml)|*.xml|All files (*.*)|*.*'
        $repDir = Join-Path $env:USERPROFILE 'Documents\TechFlex-Reports'
        if (Test-Path -LiteralPath $repDir) { $dlg.InitialDirectory = $repDir }
        if ($dlg.ShowDialog($win)) {
            try {
                $importedCfg = Import-FirstSetupProfileXml -Path $dlg.FileName
                & $applyChoiceToUi $importedCfg
                [System.Windows.MessageBox]::Show($win, (& $t "Loaded setup XML:`n$($dlg.FileName)" "הגדרות ההתקנה נטענו מקובץ:`n$($dlg.FileName)"), (& $t 'Import XML' 'ייבוא XML'), 'OK', 'Information') | Out-Null
            } catch {
                [System.Windows.MessageBox]::Show($win, $_.Exception.Message, (& $t 'Import Error' 'שגיאה בייבוא'), 'OK', 'Error') | Out-Null
            }
        }
    })

    $script:fsChoice = $null
    $c.BtnCancel.Add_Click({
        $script:fsChoice = $null
        $win.Close()
    })
    $c.BtnStart.Add_Click({
        $script:fsChoice = & $buildChoiceFromUi
        $win.Close()
    })

    $win.Add_Closed({
        # When closed/cancelled (or after choice captured if not running Office right now), clean temp remnants immediately
        if (-not $script:fsChoice -or $c.ChkCleanupTemp.IsChecked) {
            try { Invoke-FirstSetupCleanup -AppRoot $AppRoot -LogCallback $null | Out-Null } catch { }
        }
    })

    [void]$win.ShowDialog()

    if ($ReturnChoiceOnly) {
        return $script:fsChoice
    }
    if ($script:fsChoice) {
        return Invoke-FirstSetupWizard `
            -Profile $script:fsChoice.Profile `
            -Steps $script:fsChoice.Steps `
            -AppIds $script:fsChoice.AppIds `
            -DebloatOptions $script:fsChoice.DebloatOptions `
            -SettingsOptions $script:fsChoice.SettingsOptions `
            -OfficeConfig $script:fsChoice.OfficeConfig `
            -OfflineAppsDir $OfflineAppsDir `
            -AppRoot $AppRoot `
            -CleanupTempFiles $script:fsChoice.CleanupTempFiles `
            -CleanupOnlineInstallRoot $script:fsChoice.CleanupOnlineInstallRoot `
            -LogCallback $LogCallback
    }
    return $null
}

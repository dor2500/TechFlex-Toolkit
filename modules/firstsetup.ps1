# firstsetup.ps1
# First Setup Wizard: interactive preparation of a new/customer PC.
# Provides a unified UI view (embedded inside PageFirstSetup OR standalone Show-FirstSetupWizard) for:
# - Profile presets (Home / Office / Gaming) + granular debloat & settings checkboxes
# - Live software picker powered by winstall (popular catalog with official icons, category filters, live search, winstall.app import)
# - Automatic Microsoft Office detection + version switcher (365 -> 2021/2024) + all 106 C2R languages
# - XML preset export & import + automatic cleanup on close/exit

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
        $tempBase = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd('\')
    } catch {
        return [PSCustomObject]@{ Safe = $false; Reason = 'Invalid path' }
    }

    if (-not (Test-Path -LiteralPath $fullRoot)) {
        return [PSCustomObject]@{ Safe = $false; Reason = 'AppRoot does not exist' }
    }
    if (Test-Path -LiteralPath (Join-Path $fullRoot '.git')) {
        return [PSCustomObject]@{ Safe = $false; Reason = 'Git repository detected; refusing removal' }
    }
    $isTempRuntime = $fullRoot.StartsWith($tempBase + '\TechFlex-Run-', [System.StringComparison]::OrdinalIgnoreCase)
    if ($fullRoot -ne $expectedOnline -and -not $isTempRuntime) {
        return [PSCustomObject]@{ Safe = $false; Reason = 'Not the ephemeral LocalAppData or Temp online install folder' }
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

    # Clean up transient runtime & empty leftover folders inside %LOCALAPPDATA%\TechFlex-Toolkit
    # without deleting user offline caches (populated OfflineISOs / OfflineApps / OfflineOffice\Office\Data).
    if (-not $DryRun) {
        try {
            $localAppDir = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit')).TrimEnd('\')
            if ((Test-Path -LiteralPath $localAppDir) -and -not (Test-Path -LiteralPath (Join-Path $localAppDir '.git'))) {
                $sessLog = Join-Path $localAppDir 'session-actions.log'
                if (Test-Path -LiteralPath $sessLog) {
                    Remove-Item -LiteralPath $sessLog -Force -ErrorAction SilentlyContinue
                }
                # Purge old legacy online codebase files left by older releases so only user-saved offline data remains
                $isActiveRoot = $false
                try { $isActiveRoot = (-not [string]::IsNullOrWhiteSpace($AppRoot)) -and ([System.IO.Path]::GetFullPath($AppRoot).TrimEnd('\') -eq $localAppDir) } catch { }
                if (-not $isActiveRoot) {
                    foreach ($legacyItem in @('TechFlex-Toolkit.ps1', 'run.ps1', 'modules', 'languages', 'assets', 'Logs', 'Wallpapers', 'Reports', 'ui.json', 'piagent.json')) {
                        $lp = Join-Path $localAppDir $legacyItem
                        if (Test-Path -LiteralPath $lp) {
                            Remove-Item -LiteralPath $lp -Recurse -Force -ErrorAction SilentlyContinue
                        }
                    }
                }
                foreach ($sub in @('OfflineApps', 'OfflineISOs', 'OfflineOffice\Office\Data', 'OfflineOffice', 'AiMemory', 'Logs', 'Wallpapers', 'Reports')) {
                    $sp = Join-Path $localAppDir $sub
                    if ((Test-Path -LiteralPath $sp) -and (@(Get-ChildItem -LiteralPath $sp -Force -ErrorAction SilentlyContinue).Count -eq 0)) {
                        Remove-Item -LiteralPath $sp -Force -ErrorAction SilentlyContinue
                    }
                }
                if (@(Get-ChildItem -LiteralPath $localAppDir -Force -ErrorAction SilentlyContinue).Count -eq 0) {
                    Remove-Item -LiteralPath $localAppDir -Force -ErrorAction SilentlyContinue
                    $cleaned += $localAppDir
                }
            }
        } catch { }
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
                    # Release any CWD lock held by this process before the detached retry loop deletes the folder
                    try {
                        if ([System.Environment]::CurrentDirectory.StartsWith($safety.Path, [System.StringComparison]::OrdinalIgnoreCase)) {
                            [System.Environment]::CurrentDirectory = $tempRoot
                            Set-Location -LiteralPath $tempRoot -ErrorAction SilentlyContinue
                        }
                    } catch { }
                    $targetQ = $safety.Path.Replace('"', '')
                    $psi = New-Object System.Diagnostics.ProcessStartInfo
                    $psi.FileName = 'cmd.exe'
                    # Wait briefly for PowerShell to exit, then retry rmdir up to 15 times until all handles clear
                    $psi.Arguments = "/c cd /d `"$tempRoot`" & ping -n 3 127.0.0.1 >nul & for /l %i in (1,1,15) do @(if not exist `"$targetQ`" (exit 0) else (rmdir /s /q `"$targetQ`" 2>nul & if exist `"$targetQ`" ping -n 2 127.0.0.1 >nul))"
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

function Get-FirstSetupBodyXaml {
    param(
        [bool]$Hebrew = $false,
        [bool]$EmbeddedDynamicResources = $false,
        $Palette = $null
    )

    $t = {
        param([string]$En, [string]$He)
        if ($Hebrew) { return $He } else { return $En }
    }

    $rCardBg = if ($EmbeddedDynamicResources) { '{DynamicResource CardBg}' } elseif ($Palette -and $Palette.CardBg) { $Palette.CardBg } else { '#0E1628' }
    $rInputBg = if ($EmbeddedDynamicResources) { '{DynamicResource BgInput}' } elseif ($Palette -and $Palette.BgInput) { $Palette.BgInput } else { '#080E1C' }
    $rFgMain = if ($EmbeddedDynamicResources) { '{DynamicResource TextPrimary}' } elseif ($Palette -and $Palette.TextPrimary) { $Palette.TextPrimary } else { '#E6EDF8' }
    $rFgMuted = if ($EmbeddedDynamicResources) { '{DynamicResource TextMuted}' } elseif ($Palette -and $Palette.TextMuted) { $Palette.TextMuted } else { '#8796B0' }
    $rBorder = if ($EmbeddedDynamicResources) { '{DynamicResource BorderBrushSubtle}' } elseif ($Palette -and $Palette.BorderBrushSubtle) { $Palette.BorderBrushSubtle } else { '#1E2A44' }
    $rAccent = if ($EmbeddedDynamicResources) { '{DynamicResource AccentStrong}' } elseif ($Palette -and $Palette.AccentStrong) { $Palette.AccentStrong } else { '#2563EB' }
    $rAccentFg = if ($EmbeddedDynamicResources) { '{DynamicResource AccentOnText}' } elseif ($Palette -and $Palette.AccentOnText) { $Palette.AccentOnText } else { '#FFFFFF' }
    $btnStyleRef = if ($EmbeddedDynamicResources) { '{DynamicResource FluentButton}' } else { '{StaticResource WizBtn}' }
    $accentBtnRef = if ($EmbeddedDynamicResources) { '{DynamicResource AccentButton}' } else { '{StaticResource WizAccentBtn}' }
    $flowDir = if ($Hebrew) { 'RightToLeft' } else { 'LeftToRight' }

    $localStyles = if ($EmbeddedDynamicResources) {
        ''
    } else {
        @"
    <Grid.Resources>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="$rFgMain"/>
            <Setter Property="Margin" Value="0,4,0,4"/>
            <Setter Property="FontSize" Value="12.5"/>
        </Style>
        <Style TargetType="TextBlock">
            <Setter Property="Foreground" Value="$rFgMain"/>
        </Style>
        <Style TargetType="Button" x:Key="WizBtn">
            <Setter Property="Background" Value="$rInputBg"/>
            <Setter Property="Foreground" Value="$rFgMain"/>
            <Setter Property="BorderBrush" Value="$rBorder"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,6"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
        <Style TargetType="Button" x:Key="WizAccentBtn">
            <Setter Property="Background" Value="$rAccent"/>
            <Setter Property="Foreground" Value="$rAccentFg"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="16,8"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
    </Grid.Resources>
"@
    }

    return @"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
      xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      x:Name="FsRootGrid" FlowDirection="$flowDir">
$localStyles
    <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <Border Grid.Row="0" Background="$rCardBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
        <Grid>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                <Border Background="#2563EB28" BorderBrush="#3B82F6" BorderThickness="1" CornerRadius="8" Width="34" Height="34" Margin="0,0,10,0">
                    <TextBlock Text="&#xE899;" FontFamily="Segoe MDL2 Assets" FontSize="16" Foreground="#3B82F6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel VerticalAlignment="Center">
                    <TextBlock x:Name="TxtFsTitle" Text="$([System.Security.SecurityElement]::Escape((& $t 'First Setup Configuration & Package Picker' 'הגדרת התקנה ראשונית ובחירת תוכנות ואופיס')))" FontSize="17" FontWeight="Bold" Foreground="$rFgMain"/>
                    <TextBlock x:Name="TxtFsSub" Text="$([System.Security.SecurityElement]::Escape((& $t 'Choose debloat, Windows settings, winstall apps, Office (all languages / version switch), and cleanup.' 'בחר דיבלוט, הגדרות ווינדוס, תוכנות דרך winstall, אופיס (כל השפות / החלפת גרסה) וניקוי שאריות.')))" FontSize="12" Foreground="$rFgMuted" Margin="0,2,0,0" TextWrapping="Wrap"/>
                </StackPanel>
            </StackPanel>
            <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                <TextBlock x:Name="LblFsProfile" Text="$([System.Security.SecurityElement]::Escape((& $t 'Profile:' 'פרופיל:')))" VerticalAlignment="Center" Foreground="$rFgMuted" Margin="0,0,8,0"/>
                <ComboBox x:Name="CmbFsProfile" Width="155" Padding="8,5" Margin="0,0,8,0"/>
                <Button x:Name="BtnFsImportXml" Style="$btnStyleRef" Margin="0,0,6,0" ToolTip="$([System.Security.SecurityElement]::Escape((& $t 'Import saved setup XML file' 'ייבא הגדרות מקובץ XML')))">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE8E5;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#0284C7" VerticalAlignment="Center" Margin="0,0,5,0"/>
                        <TextBlock x:Name="TxtFsImportXml" Text="$([System.Security.SecurityElement]::Escape((& $t 'Import XML' 'ייבוא XML')))" FontSize="12" Foreground="$rFgMain" VerticalAlignment="Center"/>
                    </StackPanel>
                </Button>
                <Button x:Name="BtnFsExportXml" Style="$btnStyleRef" ToolTip="$([System.Security.SecurityElement]::Escape((& $t 'Export current setup selections to XML' 'ייצא את כל הבחירות לקובץ XML')))">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xEDE1;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#10B981" VerticalAlignment="Center" Margin="0,0,5,0"/>
                        <TextBlock x:Name="TxtFsExportXml" Text="$([System.Security.SecurityElement]::Escape((& $t 'Export XML' 'ייצוא XML')))" FontSize="12" Foreground="$rFgMain" VerticalAlignment="Center"/>
                    </StackPanel>
                </Button>
            </StackPanel>
        </Grid>
    </Border>

    <Grid Grid.Row="1">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="0.92*"/>
            <ColumnDefinition Width="12"/>
            <ColumnDefinition Width="1.28*"/>
        </Grid.ColumnDefinitions>

        <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel>
                <Border Background="$rCardBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                    <StackPanel>
                        <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                            <Border Background="#2563EB24" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                <TextBlock Text="&#xE7F4;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#3B82F6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <TextBlock x:Name="TxtFsGrpSys" Text="$([System.Security.SecurityElement]::Escape((& $t '1. System & Drivers' '1. מערכת ודרייברים')))" FontSize="13.5" FontWeight="SemiBold" Foreground="$rFgMain" VerticalAlignment="Center"/>
                        </StackPanel>
                        <Border Background="#064E3B28" BorderBrush="#10B981" BorderThickness="1" CornerRadius="6" Padding="8,5" Margin="0,2,0,5">
                            <CheckBox x:Name="ChkFsRestore" IsChecked="True" Margin="0">
                                <StackPanel Orientation="Horizontal">
                                    <TextBlock Text="&#xE777;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="#10B981" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <TextBlock x:Name="TxtFsRestore" Text="$([System.Security.SecurityElement]::Escape((& $t 'Create System Restore Point before changes (Recommended)' 'יצירת נקודת שחזור מערכת לפני שינויים (מומלץ!)')))" FontWeight="SemiBold" Foreground="$rFgMain" VerticalAlignment="Center" TextWrapping="Wrap"/>
                                </StackPanel>
                            </CheckBox>
                        </Border>
                        <CheckBox x:Name="ChkFsDrivers" IsChecked="True" Margin="0,3,0,3">
                            <StackPanel Orientation="Horizontal">
                                <TextBlock Text="&#xE964;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#0284C7" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                <TextBlock x:Name="TxtFsDrivers" Text="$([System.Security.SecurityElement]::Escape((& $t 'Windows Update + OEM Drivers Scan & Install' 'Windows Update + סריקה והתקנת דרייברי יצרן')))" Foreground="$rFgMain" VerticalAlignment="Center" TextWrapping="Wrap"/>
                            </StackPanel>
                        </CheckBox>
                        <CheckBox x:Name="ChkFsHealth" IsChecked="True" Margin="0,3,0,3">
                            <StackPanel Orientation="Horizontal">
                                <TextBlock Text="&#xE9D9;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="#10B981" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                <TextBlock x:Name="TxtFsHealth" Text="$([System.Security.SecurityElement]::Escape((& $t 'Hardware & Security Health Check + Customer Report' 'בדיקת בריאות (דיסק, סוללה, אבטחה) + דוח ללקוח')))" Foreground="$rFgMain" VerticalAlignment="Center" TextWrapping="Wrap"/>
                            </StackPanel>
                        </CheckBox>
                    </StackPanel>
                </Border>

                <Border Background="$rCardBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                    <StackPanel>
                        <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                            <Border Background="#D9770624" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                <TextBlock Text="&#xE74D;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#D97706" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <CheckBox x:Name="ChkFsDebloat" IsChecked="True" FontWeight="SemiBold" FontSize="13.5" Foreground="$rFgMain" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '2. Windows Debloat (choose what to clean)' '2. דיבלוט וניקוי מערכת (בחר מה לנקות)')))"/>
                        </StackPanel>
                        <StackPanel x:Name="PnlFsDebloatSub" Margin="18,4,0,0">
                            <CheckBox x:Name="ChkFsDebloatApps" IsChecked="True" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Remove bloatware Appx (Clipchamp, Bing, Solitaire, Xbox)' 'הסרת אפליקציות מיותרות (Clipchamp, Bing, Solitaire, Xbox)')))"/>
                            <CheckBox x:Name="ChkFsDebloatBing" IsChecked="True" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Bing search & consumer suggestions' 'ביטול חיפוש Bing בהתחל והמלצות פרסומיות')))"/>
                            <CheckBox x:Name="ChkFsDebloatTelemetry" IsChecked="False" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Telemetry & Advertising ID' 'ביטול טלמטריה ומזהה פרסום')))"/>
                            <CheckBox x:Name="ChkFsDebloatCopilot" IsChecked="False" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Windows Copilot & AI Recall policies' 'ביטול Copilot ומדיניות AI Recall')))"/>
                        </StackPanel>
                    </StackPanel>
                </Border>

                <Border Background="$rCardBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                    <StackPanel>
                        <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
                            <Border Background="#7C3AED24" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                <TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#7C3AED" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <CheckBox x:Name="ChkFsSettings" IsChecked="True" FontWeight="SemiBold" FontSize="13.5" Foreground="$rFgMain" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '3. Windows Settings & Tweaks' '3. שינוי הגדרות וטוויקים בווינדוס')))"/>
                        </StackPanel>
                        <StackPanel x:Name="PnlFsSettingsSub" Margin="18,4,0,0">
                            <CheckBox x:Name="ChkFsSetFileExt" IsChecked="True" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Show file extensions & hidden files' 'הצג סיומות קבצים וקבצים מוסתרים')))"/>
                            <CheckBox x:Name="ChkFsSetNumLock" IsChecked="True" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Enable NumLock automatically at sign-in' 'הפעל NumLock אוטומטית בהדלקה')))"/>
                            <CheckBox x:Name="ChkFsSetStartAds" IsChecked="True" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Disable Start menu recommended ads' 'בטל המלצות ופרסומות בתפריט התחל')))"/>
                            <CheckBox x:Name="ChkFsSetClassicMenu" IsChecked="False" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Restore Classic Windows 11 right-click menu' 'תפריט קליק ימני קלאסי (Windows 11)')))"/>
                            <CheckBox x:Name="ChkFsSetHighPerf" IsChecked="True" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Activate High Performance power plan' 'מצב צריכת חשמל ביצועים גבוהים')))"/>
                            <CheckBox x:Name="ChkFsSetGaming" IsChecked="False" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Gaming tweaks (Game Mode ON, Game DVR off)' 'הגדרות גיימינג (Game Mode מופעל, כיבוי Game DVR)')))"/>
                        </StackPanel>
                    </StackPanel>
                </Border>

                <Border Background="$rCardBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="8" Padding="12">
                    <StackPanel>
                        <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
                            <Border Background="#0D948824" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                <TextBlock Text="&#xED62;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#0D9488" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <TextBlock x:Name="TxtFsGrpCleanup" Text="$([System.Security.SecurityElement]::Escape((& $t '4. Cleanup Leftover Files' '4. ניקוי שאריות לאחר סגירה')))" FontSize="13.5" FontWeight="SemiBold" Foreground="$rFgMain" VerticalAlignment="Center"/>
                        </StackPanel>
                        <CheckBox x:Name="ChkFsCleanupTemp" IsChecked="True" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Clean temporary installers & cache when finished or closed' 'נקה קבצים זמניים ושאריות התקנה בסיום או בסגירת התפריט')))"/>
                        <CheckBox x:Name="ChkFsCleanupOnlineRoot" Foreground="$rFgMain" Margin="0,3,0,3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Also delete online TechFlex-Toolkit folder on exit (no leftovers)' 'מחק בסגירת התוכנה גם את תיקיית TechFlex-Toolkit הזמנית (בלי שאריות)')))"/>
                    </StackPanel>
                </Border>
            </StackPanel>
        </ScrollViewer>

        <ScrollViewer Grid.Column="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel>
                <Border Background="$rCardBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                    <StackPanel>
                        <Grid Margin="0,0,0,6">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                                <Border Background="#0284C724" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                    <TextBlock Text="&#xE71D;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#0284C7" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <CheckBox x:Name="ChkFsApps" IsChecked="True" FontWeight="SemiBold" FontSize="13.5" Foreground="$rFgMain" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '5. Software via winstall / winget' '5. בחירת תוכנות להתקנה דרך winstall')))"/>
                                <Border Background="#0284C722" BorderBrush="#0284C7" BorderThickness="1" CornerRadius="5" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                    <TextBlock Text="winstall" FontSize="10.5" FontWeight="Bold" Foreground="#0284C7"/>
                                </Border>
                            </StackPanel>
                            <TextBlock x:Name="TxtFsSelectedAppsBadge" Grid.Column="1" VerticalAlignment="Center" Foreground="#0284C7" FontWeight="Bold" FontSize="12.5"/>
                        </Grid>
                        <StackPanel x:Name="PnlFsAppsSub">
                            <Grid Margin="0,0,0,6">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <TextBox x:Name="TxtFsWinstallSearch" Grid.Column="0" Background="$rInputBg" Foreground="$rFgMain" BorderBrush="$rBorder" BorderThickness="1" Padding="8,5"/>
                                <Button x:Name="BtnFsWinstallSearch" Grid.Column="1" Style="$btnStyleRef" Content="$([System.Security.SecurityElement]::Escape((& $t 'Search winstall' 'חפש ב-winstall')))" Margin="6,0,0,0"/>
                                <Button x:Name="BtnFsWinstallReset" Grid.Column="2" Style="$btnStyleRef" Content="$([System.Security.SecurityElement]::Escape((& $t 'Reset' 'אפס לפרופיל')))" Margin="6,0,0,0"/>
                            </Grid>

                            <WrapPanel x:Name="PnlFsWinstallCats" Margin="0,0,0,4"/>
                            <Border Background="$rInputBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="6" MaxHeight="145" Margin="0,0,0,6">
                                <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                                    <WrapPanel x:Name="PnlFsPopularApps" Margin="6"/>
                                </ScrollViewer>
                            </Border>

                            <StackPanel x:Name="PnlFsSearchResultsWrap" Visibility="Collapsed" Margin="0,0,0,6">
                                <TextBlock x:Name="LblFsSearchResults" Text="$([System.Security.SecurityElement]::Escape((& $t 'winstall Search Results (click to add/remove):' 'תוצאות חיפוש winstall (לחץ להוספה/הסרה):')))" FontSize="11.5" Foreground="#0284C7" Margin="0,0,0,4"/>
                                <Border Background="$rInputBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="6" MaxHeight="110">
                                    <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                                        <WrapPanel x:Name="PnlFsSearchResults" Margin="6"/>
                                    </ScrollViewer>
                                </Border>
                            </StackPanel>

                            <TextBlock x:Name="LblFsPasteWinstall" Text="$([System.Security.SecurityElement]::Escape((& $t 'Or paste winstall.app script / package IDs (one per line):' 'או הדבק סקריפט / קישור winstall.app / מזהי חבילות:')))" FontSize="11.5" Foreground="$rFgMuted" Margin="0,0,0,4"/>
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <TextBox x:Name="TxtFsSelectedPackageIds" Grid.Column="0" FlowDirection="LeftToRight" Background="$rInputBg" Foreground="$rFgMain" BorderBrush="$rBorder" BorderThickness="1" Padding="8,5" Height="48" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11.5"/>
                                <Button x:Name="BtnFsParseWinstall" Grid.Column="1" Style="$btnStyleRef" Content="$([System.Security.SecurityElement]::Escape((& $t 'Parse / Sync' 'פענח רשימה')))" Margin="6,0,0,0" VerticalAlignment="Top"/>
                            </Grid>
                        </StackPanel>
                    </StackPanel>
                </Border>

                <Border Background="$rCardBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="8" Padding="12">
                    <StackPanel>
                        <Border x:Name="BrdFsOfficeStatus" HorizontalAlignment="Stretch" CornerRadius="6" Padding="12,8" Margin="0,0,0,8" BorderThickness="1">
                            <TextBlock x:Name="TxtFsOfficeStatus" HorizontalAlignment="Stretch" TextWrapping="Wrap" FontWeight="SemiBold" FontSize="12.5"/>
                        </Border>

                        <Grid Margin="0,0,0,4">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <StackPanel Grid.Column="0" Orientation="Horizontal">
                                <Border Background="#EA580C24" CornerRadius="6" Width="22" Height="22" Margin="0,0,8,0">
                                    <TextBlock Text="&#xE8A5;" FontFamily="Segoe MDL2 Assets" FontSize="12.5" Foreground="#EA580C" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <CheckBox x:Name="ChkFsOffice" FontWeight="SemiBold" FontSize="13.5" Foreground="$rFgMain" Margin="0" VerticalAlignment="Center" Content="$([System.Security.SecurityElement]::Escape((& $t '6. Install Microsoft Office' '6. התקן את Microsoft Office')))"/>
                            </StackPanel>
                            <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnFsOfficePreset2021" Style="$btnStyleRef" Padding="8,3" FontSize="11.5" Margin="0,0,5,0" Content="365 → 2021"/>
                                <Button x:Name="BtnFsOfficePreset2024" Style="$btnStyleRef" Padding="8,3" FontSize="11.5" Margin="0" Content="365 → 2024"/>
                            </StackPanel>
                        </Grid>
                        <CheckBox x:Name="ChkFsOfficeSwitch" Margin="28,2,0,4" Foreground="$rAccent" FontWeight="SemiBold" FontSize="12" Content="$([System.Security.SecurityElement]::Escape((& $t 'Switch / Replace existing Office (remove current first, e.g. 365 -> 2021)' 'החלף גרסת אופיס קיימת (הסר קיימת והתקן חדשה, לדוגמה 365 ← 2021)')))"/>

                        <StackPanel x:Name="PnlFsOfficeOptions" Margin="0,6,0,0">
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
                                    <TextBlock x:Name="LblFsOfficeVer" Text="$([System.Security.SecurityElement]::Escape((& $t 'Version' 'גרסה')))" FontSize="11.5" Foreground="$rFgMuted" Margin="0,0,0,3"/>
                                    <ComboBox x:Name="CmbFsOfficeVer" FlowDirection="LeftToRight" Padding="6,4"/>
                                </StackPanel>
                                <StackPanel Grid.Column="2">
                                    <TextBlock x:Name="LblFsOfficeEd" Text="$([System.Security.SecurityElement]::Escape((& $t 'Edition' 'מהדורה')))" FontSize="11.5" Foreground="$rFgMuted" Margin="0,0,0,3"/>
                                    <ComboBox x:Name="CmbFsOfficeEd" FlowDirection="LeftToRight" Padding="6,4"/>
                                </StackPanel>
                                <StackPanel Grid.Column="4">
                                    <TextBlock x:Name="LblFsOfficeArch" Text="$([System.Security.SecurityElement]::Escape((& $t 'Arch' 'ארכיטקטורה')))" FontSize="11.5" Foreground="$rFgMuted" Margin="0,0,0,3"/>
                                    <ComboBox x:Name="CmbFsOfficeArch" FlowDirection="LeftToRight" Padding="6,4"/>
                                </StackPanel>
                                <StackPanel Grid.Column="6">
                                    <TextBlock x:Name="LblFsOfficeLangQuick" Text="$([System.Security.SecurityElement]::Escape((& $t 'Language' 'שפה')))" FontSize="11.5" Foreground="$rFgMuted" Margin="0,0,0,3"/>
                                    <ComboBox x:Name="CmbFsOfficeLangQuick" IsTextSearchEnabled="True" MaxDropDownHeight="340" Padding="6,4"/>
                                </StackPanel>
                            </Grid>

                            <TextBlock x:Name="LblFsOfficeApps" Text="$([System.Security.SecurityElement]::Escape((& $t 'Office Apps Included:' 'אפליקציות אופיס להתקנה:')))" FontSize="11.5" Foreground="$rFgMuted" Margin="0,0,0,4"/>
                            <WrapPanel x:Name="PnlFsOfficeApps" Margin="0,0,0,8"/>

                            <Grid Margin="0,0,0,4">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <TextBlock x:Name="LblFsOfficeLangs" Grid.Column="0" Text="$([System.Security.SecurityElement]::Escape((& $t 'Languages (all 100+ Office C2R languages available):' 'שפות התקנה (כל 100+ שפות האופיס הרשמיות):')))" FontSize="11.5" Foreground="$rFgMuted" VerticalAlignment="Center"/>
                                <StackPanel Grid.Column="1" Orientation="Horizontal">
                                    <Button x:Name="BtnFsLangHeEn" Style="$btnStyleRef" Padding="7,3" FontSize="11" Content="עברית + EN" Margin="0,0,4,0"/>
                                    <Button x:Name="BtnFsLangHe" Style="$btnStyleRef" Padding="7,3" FontSize="11" Content="עברית" Margin="0,0,4,0"/>
                                    <Button x:Name="BtnFsLangEn" Style="$btnStyleRef" Padding="7,3" FontSize="11" Content="EN-US" Margin="0,0,4,0"/>
                                    <Button x:Name="BtnFsLangClear" Style="$btnStyleRef" Padding="7,3" FontSize="11" Content="$([System.Security.SecurityElement]::Escape((& $t 'Clear' 'נקה')))"/>
                                </StackPanel>
                            </Grid>

                            <TextBox x:Name="TxtFsOfficeLangFilter" Background="$rInputBg" Foreground="$rFgMain" BorderBrush="$rBorder" BorderThickness="1" Padding="7,4" Margin="0,0,0,4"/>
                            <Border Background="$rInputBg" BorderBrush="$rBorder" BorderThickness="1" CornerRadius="6" Height="115" Margin="0,0,0,6">
                                <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                                    <StackPanel x:Name="PnlFsOfficeLangList" Margin="6"/>
                                </ScrollViewer>
                            </Border>
                            <TextBlock x:Name="TxtFsSelectedLangsSummary" FontSize="11.5" Foreground="#0284C7" Margin="0,0,0,8" TextWrapping="Wrap"/>

                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <TextBlock x:Name="LblFsOfficeKey" Grid.Column="0" Text="$([System.Security.SecurityElement]::Escape((& $t 'Product Key (optional):' 'מפתח מוצר (אופציונלי):')))" VerticalAlignment="Center" Foreground="$rFgMuted" Margin="0,0,8,0"/>
                                <TextBox x:Name="TxtFsOfficeKey" Grid.Column="1" FlowDirection="LeftToRight" Background="$rInputBg" Foreground="$rFgMain" BorderBrush="$rBorder" BorderThickness="1" Padding="7,4" FontFamily="Consolas"/>
                            </Grid>
                        </StackPanel>
                    </StackPanel>
                </Border>
            </StackPanel>
        </ScrollViewer>
    </Grid>

    <Grid Grid.Row="2" Margin="0,10,0,0">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <TextBlock x:Name="TxtFsFooterHint" Grid.Column="0" VerticalAlignment="Center" Foreground="$rFgMuted" FontSize="12" TextWrapping="Wrap" Text="$([System.Security.SecurityElement]::Escape((& $t 'When this menu or app closes, temporary files are cleaned automatically.' 'בסיום או בסגירת התפריט, קבצי ההתקנה הזמניים מנוקים אוטומטית.')))"/>
        <Button x:Name="BtnFsCancel" Grid.Column="1" Style="$btnStyleRef" Padding="14,8" Content="$([System.Security.SecurityElement]::Escape((& $t 'Reset & Clean Temp' 'איפוס וניקוי זמניים')))" Margin="0,0,8,0"/>
        <Button x:Name="BtnFsStart" Grid.Column="2" Style="$accentBtnRef" Padding="18,8" Content="$([System.Security.SecurityElement]::Escape((& $t 'Start First Setup' 'התחל התקנה ראשונית')))"/>
    </Grid>
</Grid>
"@
}

function New-FirstSetupView {
    param(
        [bool]$Hebrew = $false,
        [bool]$EmbeddedDynamicResources = $false,
        $Palette = $null,
        $OwnerWindow = $null,
        [string]$AppRoot = '',
        [scriptblock]$OnStartAction = $null,
        [scriptblock]$OnCancelAction = $null
    )

    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase

    $xaml = Get-FirstSetupBodyXaml -Hebrew:$Hebrew -EmbeddedDynamicResources:$EmbeddedDynamicResources -Palette:$Palette
    $rootEl = [System.Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$xaml)))

    $c = @{}
    foreach ($name in @(
        'FsRootGrid', 'TxtFsTitle', 'TxtFsSub', 'LblFsProfile', 'CmbFsProfile', 'BtnFsImportXml', 'TxtFsImportXml', 'BtnFsExportXml', 'TxtFsExportXml',
        'TxtFsGrpSys', 'ChkFsRestore', 'TxtFsRestore', 'ChkFsDrivers', 'TxtFsDrivers', 'ChkFsHealth', 'TxtFsHealth',
        'ChkFsDebloat', 'PnlFsDebloatSub', 'ChkFsDebloatApps', 'ChkFsDebloatBing', 'ChkFsDebloatTelemetry', 'ChkFsDebloatCopilot',
        'ChkFsSettings', 'PnlFsSettingsSub', 'ChkFsSetFileExt', 'ChkFsSetNumLock', 'ChkFsSetStartAds', 'ChkFsSetClassicMenu', 'ChkFsSetHighPerf', 'ChkFsSetGaming',
        'TxtFsGrpCleanup', 'ChkFsCleanupTemp', 'ChkFsCleanupOnlineRoot',
        'ChkFsApps', 'PnlFsAppsSub', 'TxtFsSelectedAppsBadge', 'TxtFsWinstallSearch', 'BtnFsWinstallSearch', 'BtnFsWinstallReset', 'PnlFsWinstallCats',
        'PnlFsPopularApps', 'PnlFsSearchResultsWrap', 'LblFsSearchResults', 'PnlFsSearchResults', 'LblFsPasteWinstall', 'TxtFsSelectedPackageIds', 'BtnFsParseWinstall',
        'BrdFsOfficeStatus', 'TxtFsOfficeStatus', 'ChkFsOffice', 'ChkFsOfficeSwitch', 'BtnFsOfficePreset2021', 'BtnFsOfficePreset2024', 'PnlFsOfficeOptions',
        'LblFsOfficeVer', 'CmbFsOfficeVer', 'LblFsOfficeEd', 'CmbFsOfficeEd', 'LblFsOfficeArch', 'CmbFsOfficeArch', 'LblFsOfficeLangQuick', 'CmbFsOfficeLangQuick',
        'LblFsOfficeApps', 'PnlFsOfficeApps', 'LblFsOfficeLangs', 'BtnFsLangHeEn', 'BtnFsLangHe', 'BtnFsLangEn', 'BtnFsLangClear',
        'TxtFsOfficeLangFilter', 'PnlFsOfficeLangList', 'TxtFsSelectedLangsSummary', 'LblFsOfficeKey', 'TxtFsOfficeKey',
        'TxtFsFooterHint', 'BtnFsCancel', 'BtnFsStart'
    )) {
        $c[$name] = $rootEl.FindName($name)
    }
    if (-not $c['FsRootGrid']) { $c['FsRootGrid'] = $rootEl }

    # Single shared state container so every .GetNewClosure() event handler sees live state
    $st = @{
        RootEl             = $rootEl
        C                  = $c
        LangHe             = [bool]$Hebrew
        Embedded           = [bool]$EmbeddedDynamicResources
        OwnerWindow        = $OwnerWindow
        AppRoot            = $AppRoot
        OnStartAction      = $OnStartAction
        OnCancelAction     = $OnCancelAction
        BgInput            = $(if ($Palette -and $Palette.BgInput) { $Palette.BgInput } else { '#080E1C' })
        FgMain             = $(if ($Palette -and $Palette.TextPrimary) { $Palette.TextPrimary } else { '#E6EDF8' })
        FgMuted            = $(if ($Palette -and $Palette.TextMuted) { $Palette.TextMuted } else { '#8796B0' })
        BorderCol          = $(if ($Palette -and $Palette.BorderBrushSubtle) { $Palette.BorderBrushSubtle } else { '#1E2A44' })
        OkBg               = $(if ($Palette -and $Palette.AlertOkBg) { $Palette.AlertOkBg } else { '#052E16' })
        OkFg               = $(if ($Palette -and $Palette.AlertOkFg) { $Palette.AlertOkFg } else { '#86EFAC' })
        WarnBg             = $(if ($Palette -and $Palette.AlertWarnBg) { $Palette.AlertWarnBg } else { '#451A03' })
        WarnFg             = $(if ($Palette -and $Palette.AlertWarnFg) { $Palette.AlertWarnFg } else { '#FDE68A' })
        Profiles           = @(Get-FirstSetupProfiles)
        OfficeStatus       = $(if (Get-Command Test-OfficeInstalled -ErrorAction SilentlyContinue) { Test-OfficeInstalled } else { [PSCustomObject]@{ Installed = $false; Products = @(); Summary = '' } })
        OfficeVersions     = $(if (Get-Command Get-TechFlexOfficeVersions -ErrorAction SilentlyContinue) { @(Get-TechFlexOfficeVersions) } else { @() })
        OfficeAppsCatalog  = $(if (Get-Command Get-OfficeAppsCatalog -ErrorAction SilentlyContinue) { @(Get-OfficeAppsCatalog) } else { @() })
        OfficeLangCatalog  = $(if (Get-Command Get-OfficeLanguagesCatalog -ErrorAction SilentlyContinue) { @(Get-OfficeLanguagesCatalog) } else { @([PSCustomObject]@{ Code = 'he-il'; Name = 'Hebrew'; NativeName = 'עברית'; DefaultSelected = $true }, [PSCustomObject]@{ Code = 'en-us'; Name = 'English (US)'; NativeName = 'English (US)'; DefaultSelected = $false }) })
        PopularApps        = $(if (Get-Command Get-WinstallPopularApps -ErrorAction SilentlyContinue) { @(Get-WinstallPopularApps) } else { @() })
        SelectedIds        = [System.Collections.Generic.List[string]]::new()
        PopularCheckMap    = @{}
        SearchCheckMap     = @{}
        OfficeAppCheckBoxes = @{}
        SelectedOfficeLangs = [System.Collections.Generic.List[string]]::new()
        QuickLangOptions   = @()
        CatButtons         = @{}
        CatTextMap         = @{}
        ActiveCat          = 'all'
        UpdatingApps       = $false
        UpdatingProfiles   = $false
        SyncingOfficeLang  = $false
        PendingIcons       = [System.Collections.Generic.List[hashtable]]::new()
        IconTimer          = $null
        IconTimerTicks     = 0
        IconDownloadStarted = $false
        IconAsyncHandle    = $null
        IconRunspace       = $null
        CatMeta            = @{
            'all'       = @{ Glyph = [char]0xE71D; En = 'All';      He = 'הכל';       Color = '#0284C7' }
            'browser'   = @{ Glyph = [char]0xE774; En = 'Browsers'; He = 'דפדפנים';   Color = '#2563EB' }
            'utilities' = @{ Glyph = [char]0xE90F; En = 'Tools';    He = 'כלים';      Color = '#7C3AED' }
            'docs'      = @{ Glyph = [char]0xE8A5; En = 'Docs';     He = 'מסמכים';    Color = '#D97706' }
            'comms'     = @{ Glyph = [char]0xE8BD; En = 'Chat';     He = 'תקשורת';    Color = '#059669' }
            'media'     = @{ Glyph = [char]0xE8B2; En = 'Media';    He = 'מדיה';      Color = '#DB2777' }
            'network'   = @{ Glyph = [char]0xE968; En = 'Network';  He = 'רשת';       Color = '#0D9488' }
            'security'  = @{ Glyph = [char]0xE72E; En = 'Security'; He = 'אבטחה';     Color = '#E11D48' }
            'dev'       = @{ Glyph = [char]0xE943; En = 'Dev';      He = 'פיתוח';     Color = '#4F46E5' }
        }
    }

    $st.T = { param([string]$En, [string]$He) if ($st.LangHe) { return $He } else { return $En } }.GetNewClosure()
    $st.ApplyThemeColor = {
        param($ctrl, $prop, [string]$resKey, $fallbackBrush)
        if ($st.Embedded) { $ctrl.SetResourceReference($prop, $resKey) }
        else { try { $ctrl.SetValue($prop, ([System.Windows.Media.BrushConverter]::new().ConvertFromString($fallbackBrush))) } catch { } }
    }.GetNewClosure()

    $st.UpdateSelectedBadge = {
        if (-not $st.C.ChkFsApps.IsChecked) {
            $st.C.TxtFsSelectedAppsBadge.Text = & $st.T '0 selected (disabled)' '0 נבחרו (כבוי)'
        } else {
            $st.C.TxtFsSelectedAppsBadge.Text = & $st.T "$($st.SelectedIds.Count) selected" "נבחרו $($st.SelectedIds.Count)"
        }
    }.GetNewClosure()

    $st.SyncCheckboxesOnly = {
        $st.UpdatingApps = $true
        try {
            foreach ($k in $st.PopularCheckMap.Keys) { $st.PopularCheckMap[$k].IsChecked = ($st.SelectedIds -contains $k) }
            foreach ($k in $st.SearchCheckMap.Keys) { $st.SearchCheckMap[$k].IsChecked = ($st.SelectedIds -contains $k) }
            & $st.UpdateSelectedBadge
        } finally { $st.UpdatingApps = $false }
    }.GetNewClosure()

    $st.SyncTextAndPopular = {
        $st.UpdatingApps = $true
        try {
            $st.C.TxtFsSelectedPackageIds.Text = ($st.SelectedIds -join "`r`n")
            & $st.SyncCheckboxesOnly
        } finally { $st.UpdatingApps = $false }
    }.GetNewClosure()

    $st.LoadCachedBitmap = {
        param([string]$filePath, $targetImg, $targetBadge)
        try {
            $bytes = [System.IO.File]::ReadAllBytes($filePath)
            if ($bytes.Length -le 100) { return $false }
            $ms = [System.IO.MemoryStream]::new($bytes)
            $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
            $bmp.BeginInit()
            $bmp.DecodePixelWidth = 36
            $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bmp.StreamSource = $ms
            $bmp.EndInit()
            $bmp.Freeze()
            $ms.Dispose()
            $targetImg.Source = $bmp
            $targetImg.Visibility = 'Visible'
            $targetBadge.Visibility = 'Collapsed'
            return $true
        } catch { return $false }
    }.GetNewClosure()

    $st.StartPendingIconDownload = {
        if ($st.PendingIcons.Count -eq 0) { return }
        if ($st.IconDownloadStarted) { return }
        $jobsList = [System.Collections.Generic.List[PSCustomObject]]::new()
        $seen = @{}
        foreach ($p in $st.PendingIcons) {
            $cf = [string]$p.CacheFile
            $u = [string]$p.Url
            if ($cf -and $u -and -not $seen.ContainsKey($cf)) {
                $seen[$cf] = $true
                [void]$jobsList.Add([PSCustomObject]@{ Url = $u; CacheFile = $cf })
            }
        }
        if ($jobsList.Count -eq 0) { return }
        $st.IconDownloadStarted = $true
        $jobs = @($jobsList)
        $rs = [powershell]::Create()
        $null = $rs.AddScript({
            param($items)
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
            foreach ($it in $items) {
                try {
                    if ((Test-Path -LiteralPath $it.CacheFile) -and ((Get-Item -LiteralPath $it.CacheFile).Length -gt 100)) { continue }
                    $wc = New-Object System.Net.WebClient
                    $wc.Headers['User-Agent'] = 'TechFlex-Toolkit'
                    try {
                        $b = $wc.DownloadData($it.Url)
                        if ($b -and $b.Length -gt 100) {
                            $tmpF = "$($it.CacheFile).tmp"
                            [System.IO.File]::WriteAllBytes($tmpF, $b)
                            Move-Item -LiteralPath $tmpF -Destination $it.CacheFile -Force
                        }
                    } finally { $wc.Dispose() }
                } catch { }
            }
        }).AddArgument($jobs)
        $asyncHandle = $rs.BeginInvoke()

        $st['IconTimerTicks'] = 0
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds(180)
        $timer.Tag = $st
        $st['IconTimer'] = $timer
        $st['IconAsyncHandle'] = $asyncHandle
        $st['IconRunspace'] = $rs
        $timer.Add_Tick({
            param($sender, $e)
            $s = $sender.Tag
            if (-not $s) { $sender.Stop(); return }
            $s['IconTimerTicks'] = [int]$s['IconTimerTicks'] + 1
            $remaining = [System.Collections.Generic.List[hashtable]]::new()
            foreach ($p in $s['PendingIcons']) {
                if ((Test-Path -LiteralPath $p.CacheFile) -and ((Get-Item -LiteralPath $p.CacheFile).Length -gt 100)) {
                    if (-not (& $s['LoadCachedBitmap'] $p.CacheFile $p.Img $p.Badge)) {
                        # Invalid PNG payload: drop
                    }
                } else {
                    [void]$remaining.Add($p)
                }
            }
            $s['PendingIcons'] = $remaining
            $asyncH = $s['IconAsyncHandle']
            $doneBg = ($asyncH -and $asyncH.IsCompleted)
            if ($remaining.Count -eq 0 -or ($doneBg -and ([int]$s['IconTimerTicks'] -gt 2)) -or ([int]$s['IconTimerTicks'] -ge 80)) {
                $sender.Stop()
                try { $s['IconRunspace'].EndInvoke($asyncH) } catch { }
                try { $s['IconRunspace'].Dispose() } catch { }
                $s['IconDownloadStarted'] = $false
                if ($s['PendingIcons'].Count -gt 0 -and [int]$s['IconTimerTicks'] -lt 80) {
                    & $s['StartPendingIconDownload']
                }
            }
        })
        $timer.Start()
    }.GetNewClosure()

    $st.NewIconElement = {
        param([string]$AppId, [string]$IconUrl, [string]$Letter, [string]$BgHex = '#2563EB')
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

        $img = New-Object System.Windows.Controls.Image
        $img.Width = 18; $img.Height = 18
        $img.Stretch = [System.Windows.Media.Stretch]::Uniform
        $img.Visibility = 'Collapsed'
        [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($img, [System.Windows.Media.BitmapScalingMode]::HighQuality)
        [void]$grid.Children.Add($img)

        if (-not [string]::IsNullOrWhiteSpace($IconUrl)) {
            if (Test-Path -LiteralPath $IconUrl) {
                [void](& $st.LoadCachedBitmap $IconUrl $img $badge)
            } else {
                $cacheDir = Join-Path $env:TEMP 'tfx-icon-cache'
                if (-not (Test-Path -LiteralPath $cacheDir)) { New-Item -ItemType Directory -Path $cacheDir -Force -ErrorAction SilentlyContinue | Out-Null }
                $safeKey = ($AppId -replace '[^A-Za-z0-9._-]', '_')
                $cacheFile = Join-Path $cacheDir "$safeKey.png"
                if ((Test-Path -LiteralPath $cacheFile) -and ((Get-Item -LiteralPath $cacheFile).Length -gt 100)) {
                    [void](& $st.LoadCachedBitmap $cacheFile $img $badge)
                } else {
                    [void]$st.PendingIcons.Add(@{ Img = $img; Badge = $badge; Url = $IconUrl; CacheFile = $cacheFile })
                }
            }
        }
        return $grid
    }.GetNewClosure()

    $st.NewAppCheckCard = {
        param([string]$AppId, [string]$AppName, [string]$IconUrl, [string]$CatKey, [bool]$IsSearchItem = $false)
        if (-not $IconUrl -and (Get-Command Get-TfxAppIcon -ErrorAction SilentlyContinue)) { $IconUrl = Get-TfxAppIcon $AppId }
        $catColor = if ($st.CatMeta.ContainsKey($CatKey)) { $st.CatMeta[$CatKey].Color } else { '#2563EB' }
        $letter = if ($AppName.Trim()) { $AppName.Trim().Substring(0, 1).ToUpper() } else { '?' }

        $chip = New-Object System.Windows.Controls.Border
        & $st.ApplyThemeColor $chip ([System.Windows.Controls.Border]::BackgroundProperty) 'BgSurface' $st.BgInput
        & $st.ApplyThemeColor $chip ([System.Windows.Controls.Border]::BorderBrushProperty) 'BorderBrushSubtle' $st.BorderCol
        $chip.BorderThickness = '1'; $chip.CornerRadius = '6'; $chip.Padding = '6,3'; $chip.Margin = '2,2,5,4'; $chip.ToolTip = $AppId

        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Margin = '0'; $cb.Tag = $AppId; $cb.IsChecked = ($st.SelectedIds -contains $AppId)
        & $st.ApplyThemeColor $cb ([System.Windows.Controls.Control]::ForegroundProperty) 'TextPrimary' $st.FgMain

        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Orientation = 'Horizontal'; $sp.VerticalAlignment = 'Center'; $sp.Tag = $st
        [void]$sp.Children.Add((& $st.NewIconElement $AppId $IconUrl $letter $catColor))
        $lbl = New-Object System.Windows.Controls.TextBlock
        $lbl.Text = if ($IsSearchItem) { "$AppName [$AppId]" } else { $AppName }
        $lbl.FontSize = 11.5; $lbl.VerticalAlignment = 'Center'
        & $st.ApplyThemeColor $lbl ([System.Windows.Controls.TextBlock]::ForegroundProperty) 'TextPrimary' $st.FgMain
        [void]$sp.Children.Add($lbl)
        $cb.Content = $sp

        $cb.Add_Click({
            param($sender, $e)
            $s = $sender.Content.Tag
            if (-not $s -or $s.UpdatingApps) { return }
            $id = [string]$sender.Tag
            if ($sender.IsChecked) { if (-not $s.SelectedIds.Contains($id)) { [void]$s.SelectedIds.Add($id) } }
            else { [void]$s.SelectedIds.Remove($id) }
            & $s.SyncTextAndPopular
        })
        $chip.Child = $cb
        return [PSCustomObject]@{ Chip = $chip; CheckBox = $cb }
    }.GetNewClosure()

    $st.RenderPopular = {
        param([switch]$SortCheckedFirst)
        $st.C.PnlFsPopularApps.Children.Clear()
        $st.PopularCheckMap.Clear()
        $listToShow = @($st.PopularApps | Where-Object {
            $appCat = if ($_.PSObject.Properties['Category'] -and $_.Category) { [string]$_.Category } else { 'utilities' }
            ($st.ActiveCat -eq 'all' -or $appCat -eq $st.ActiveCat)
        })
        if ($SortCheckedFirst) {
            $checkedPart = @($listToShow | Where-Object { $st.SelectedIds -contains $_.Id })
            $uncheckedPart = @($listToShow | Where-Object { $st.SelectedIds -notcontains $_.Id })
            $listToShow = @($checkedPart + $uncheckedPart)
        }
        foreach ($app in $listToShow) {
            $appCat = if ($app.PSObject.Properties['Category'] -and $app.Category) { [string]$app.Category } else { 'utilities' }
            $iconU = if ($app.PSObject.Properties['IconUrl']) { [string]$app.IconUrl } else { '' }
            $card = & $st.NewAppCheckCard $app.Id $app.Name $iconU $appCat $false
            $st.PopularCheckMap[$app.Id] = $card.CheckBox
            [void]$st.C.PnlFsPopularApps.Children.Add($card.Chip)
        }
        & $st.StartPendingIconDownload
    }.GetNewClosure()

    $st.SetProfileDefaults = {
        $idx = [math]::Max(0, $st.C.CmbFsProfile.SelectedIndex)
        $p = $st.Profiles[$idx]
        $st.SelectedIds.Clear()
        foreach ($aid in $p.Apps) { if (-not $st.SelectedIds.Contains($aid)) { [void]$st.SelectedIds.Add($aid) } }
        $st.C.ChkFsDebloat.IsChecked = [bool]$p.Debloat
        $st.C.ChkFsSetGaming.IsChecked = [bool]$p.GamingTweaks
        & $st.RenderPopular -SortCheckedFirst:$true
        & $st.SyncTextAndPopular
    }.GetNewClosure()

    $st.StyleCatButtons = {
        foreach ($k in $st.CatButtons.Keys) {
            $b = $st.CatButtons[$k]
            if ($k -eq $st.ActiveCat) {
                & $st.ApplyThemeColor $b ([System.Windows.Controls.Control]::BackgroundProperty) 'AccentSoft' '#1E3A5F'
                & $st.ApplyThemeColor $b ([System.Windows.Controls.Control]::BorderBrushProperty) 'AccentBrush' '#38BDF8'
            } else {
                & $st.ApplyThemeColor $b ([System.Windows.Controls.Control]::BackgroundProperty) 'BgInput' $st.BgInput
                & $st.ApplyThemeColor $b ([System.Windows.Controls.Control]::BorderBrushProperty) 'BorderBrushSubtle' $st.BorderCol
            }
        }
    }.GetNewClosure()

    foreach ($p in $st.Profiles) {
        [void]$c.CmbFsProfile.Items.Add($(if ($st.LangHe) { $p.He } else { $p.En }))
    }
    foreach ($ck in @('all', 'browser', 'docs', 'comms', 'media', 'utilities', 'network', 'security', 'dev')) {
        $m = $st.CatMeta[$ck]
        $btn = New-Object System.Windows.Controls.Button
        $btn.Tag = $ck; $btn.Padding = '7,3'; $btn.Margin = '0,0,5,4'; $btn.Cursor = 'Hand'; $btn.BorderThickness = '1'
        & $st.ApplyThemeColor $btn ([System.Windows.Controls.Control]::ForegroundProperty) 'TextPrimary' $st.FgMain
        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Orientation = 'Horizontal'
        $ic = New-Object System.Windows.Controls.TextBlock
        $ic.Text = [string]$m.Glyph; $ic.FontFamily = New-Object System.Windows.Media.FontFamily('Segoe MDL2 Assets')
        $ic.FontSize = 11; $ic.Foreground = $m.Color; $ic.VerticalAlignment = 'Center'; $ic.Margin = '0,0,4,0'
        $tx = New-Object System.Windows.Controls.TextBlock
        $tx.Text = if ($st.LangHe) { $m.He } else { $m.En }
        $tx.FontSize = 11; $tx.VerticalAlignment = 'Center'
        & $st.ApplyThemeColor $tx ([System.Windows.Controls.TextBlock]::ForegroundProperty) 'TextPrimary' $st.FgMain
        [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
        $btn.Content = $sp
        $btn.Add_Click({
            param($sender, $e)
            $st.ActiveCat = [string]$sender.Tag
            & $st.StyleCatButtons
            & $st.RenderPopular
        }.GetNewClosure())
        $st.CatButtons[$ck] = $btn
        $st.CatTextMap[$ck] = $tx
        [void]$c.PnlFsWinstallCats.Children.Add($btn)
    }
    & $st.StyleCatButtons

    $c.CmbFsProfile.Add_SelectionChanged({ param($s, $e) if (-not $st.UpdatingProfiles) { & $st.SetProfileDefaults } }.GetNewClosure())
    $c.BtnFsWinstallReset.Add_Click({ param($s, $e) & $st.SetProfileDefaults }.GetNewClosure())
    $c.CmbFsProfile.SelectedIndex = 0
    $localOnlineExpected = try { [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit')).TrimEnd('\') } catch { '' }
    $tempRunBase = try { [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd('\') } catch { '' }
    $curAppRootNorm = try { [System.IO.Path]::GetFullPath($st.AppRoot).TrimEnd('\') } catch { '' }
    $c.ChkFsCleanupOnlineRoot.IsChecked = (($env:TECHFLEX_ONLINE_EPHEMERAL -eq '1') -or ($localOnlineExpected -and $curAppRootNorm -eq $localOnlineExpected) -or ($tempRunBase -and $curAppRootNorm.StartsWith($tempRunBase + '\TechFlex-Run-', [System.StringComparison]::OrdinalIgnoreCase)))
    $c.TxtFsWinstallSearch.ToolTip = & $st.T 'Search package name on winstall / winget (e.g. VLC, Firefox, Discord)' 'חפש תוכנה ב-winstall / winget'
    $c.TxtFsOfficeLangFilter.ToolTip = & $st.T 'Type to filter languages (e.g. French, Arabic, Russian, he-il)' 'הקלד לחיפוש שפה (למשל Arabic, French, Russian)'

    $c.BtnFsParseWinstall.Add_Click({
        param($s, $e)
        $raw = $st.C.TxtFsSelectedPackageIds.Text
        $resolved = if (Get-Command Resolve-WinstallPackageIds -ErrorAction SilentlyContinue) { @(Resolve-WinstallPackageIds -InputText $raw) }
                    else { @($raw -split '[\r\n,\s]+' | Where-Object { $_ -match '^[A-Za-z0-9._-]+$' } | Select-Object -Unique) }
        $st.SelectedIds.Clear()
        foreach ($r in $resolved) { if (-not $st.SelectedIds.Contains($r)) { [void]$st.SelectedIds.Add($r) } }
        & $st.SyncTextAndPopular
    }.GetNewClosure())

    $c.TxtFsSelectedPackageIds.Add_TextChanged({
        param($s, $e)
        if ($st.UpdatingApps) { return }
        $rawLines = @($st.C.TxtFsSelectedPackageIds.Text -split '[\r\n,]+' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^#' } | Select-Object -Unique)
        $parsedIds = @()
        foreach ($ln in $rawLines) {
            if ($ln -match '--id\s+([A-Za-z0-9._-]+)') { $parsedIds += $Matches[1] }
            elseif ($ln -match '^[A-Za-z0-9][A-Za-z0-9._+-]{1,}$') { $parsedIds += $ln }
        }
        $st.SelectedIds.Clear()
        foreach ($pidItem in ($parsedIds | Select-Object -Unique)) { [void]$st.SelectedIds.Add($pidItem) }
        & $st.SyncCheckboxesOnly
    }.GetNewClosure())

    $st.RunSearch = {
        $q = $st.C.TxtFsWinstallSearch.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($q)) { $st.C.PnlFsSearchResultsWrap.Visibility = 'Collapsed'; return }
        $st.C.BtnFsWinstallSearch.IsEnabled = $false
        $st.C.PnlFsSearchResults.Children.Clear()
        $st.SearchCheckMap.Clear()
        $st.C.PnlFsSearchResultsWrap.Visibility = 'Visible'
        $lblWait = New-Object System.Windows.Controls.TextBlock
        $lblWait.Text = & $st.T 'Searching winstall...' 'מחפש ב-winstall...'
        & $st.ApplyThemeColor $lblWait ([System.Windows.Controls.TextBlock]::ForegroundProperty) 'TextMuted' $st.FgMuted
        [void]$st.C.PnlFsSearchResults.Children.Add($lblWait)
        try {
            $res = if (Get-Command Get-WinstallApps -ErrorAction SilentlyContinue) { Get-WinstallApps -Kind 'search' -Query $q -Limit 18 } else { $null }
            $st.C.PnlFsSearchResults.Children.Clear()
            $items = if ($res -and $res.Items) { @($res.Items) } else { @() }
            if ($items.Count -eq 0) {
                $none = New-Object System.Windows.Controls.TextBlock
                $none.Text = & $st.T 'No packages found.' 'לא נמצאו תוכנות מתאימות.'
                & $st.ApplyThemeColor $none ([System.Windows.Controls.TextBlock]::ForegroundProperty) 'TextMuted' $st.FgMuted
                [void]$st.C.PnlFsSearchResults.Children.Add($none)
            } else {
                foreach ($it in $items) {
                    $sIcon = if ($it.PSObject.Properties['IconUrl']) { [string]$it.IconUrl } else { '' }
                    $sCard = & $st.NewAppCheckCard $it.Id $it.Name $sIcon 'utilities' $true
                    $st.SearchCheckMap[$it.Id] = $sCard.CheckBox
                    [void]$st.C.PnlFsSearchResults.Children.Add($sCard.Chip)
                }
                & $st.StartPendingIconDownload
            }
        } catch {
            $st.C.PnlFsSearchResults.Children.Clear()
            $err = New-Object System.Windows.Controls.TextBlock
            $err.Text = $_.Exception.Message
            [void]$st.C.PnlFsSearchResults.Children.Add($err)
        } finally { $st.C.BtnFsWinstallSearch.IsEnabled = $true }
    }.GetNewClosure()

    $c.BtnFsWinstallSearch.Add_Click({ param($s, $e) & $st.RunSearch }.GetNewClosure())
    $c.TxtFsWinstallSearch.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { & $st.RunSearch } }.GetNewClosure())

    $c.ChkFsDebloat.Add_Click({ param($s, $e) $st.C.PnlFsDebloatSub.IsEnabled = [bool]$st.C.ChkFsDebloat.IsChecked }.GetNewClosure())
    $c.ChkFsSettings.Add_Click({ param($s, $e) $st.C.PnlFsSettingsSub.IsEnabled = [bool]$st.C.ChkFsSettings.IsChecked }.GetNewClosure())
    $c.ChkFsApps.Add_Click({ param($s, $e) $st.C.PnlFsAppsSub.IsEnabled = [bool]$st.C.ChkFsApps.IsChecked; & $st.UpdateSelectedBadge }.GetNewClosure())

    $st.UpdateOfficeStatusBanner = {
        $st.C.TxtFsOfficeStatus.Inlines.Clear()
        if ($st.OfficeStatus.Installed) {
            & $st.ApplyThemeColor $st.C.BrdFsOfficeStatus ([System.Windows.Controls.Border]::BackgroundProperty) 'AlertOkBg' $st.OkBg
            & $st.ApplyThemeColor $st.C.BrdFsOfficeStatus ([System.Windows.Controls.Border]::BorderBrushProperty) 'BorderStrong' '#10B981'
            & $st.ApplyThemeColor $st.C.TxtFsOfficeStatus ([System.Windows.Controls.TextBlock]::ForegroundProperty) 'AlertOkFg' $st.OkFg
            if ($st.LangHe) {
                $st.C.TxtFsOfficeStatus.Inlines.Add((New-Object System.Windows.Documents.Run("זוהה Microsoft Office מותקן: ")))
                $st.C.TxtFsOfficeStatus.Inlines.Add((New-Object System.Windows.Documents.Run(([string][char]0x200E + $st.OfficeStatus.Summary))))
            } else {
                $st.C.TxtFsOfficeStatus.Inlines.Add((New-Object System.Windows.Documents.Run("Microsoft Office is installed: $($st.OfficeStatus.Summary)")))
            }
        } else {
            & $st.ApplyThemeColor $st.C.BrdFsOfficeStatus ([System.Windows.Controls.Border]::BackgroundProperty) 'AlertWarnBg' $st.WarnBg
            & $st.ApplyThemeColor $st.C.BrdFsOfficeStatus ([System.Windows.Controls.Border]::BorderBrushProperty) 'BorderStrong' '#F59E0B'
            & $st.ApplyThemeColor $st.C.TxtFsOfficeStatus ([System.Windows.Controls.TextBlock]::ForegroundProperty) 'AlertWarnFg' $st.WarnFg
            $st.C.TxtFsOfficeStatus.Text = (& $st.T 'Microsoft Office is NOT installed on this PC. Would you like to install Office?' 'Microsoft Office אינו מותקן במחשב זה — האם ברצונך להתקין אופיס?')
        }
    }.GetNewClosure()
    & $st.UpdateOfficeStatusBanner

    $c.ChkFsOffice.IsChecked = (-not $st.OfficeStatus.Installed)
    $c.ChkFsOfficeSwitch.IsChecked = $false
    $c.PnlFsOfficeOptions.IsEnabled = [bool]$c.ChkFsOffice.IsChecked

    $c.ChkFsOffice.Add_Click({
        param($s, $e)
        $st.C.PnlFsOfficeOptions.IsEnabled = [bool]$st.C.ChkFsOffice.IsChecked
        if (-not $st.C.ChkFsOffice.IsChecked) { $st.C.ChkFsOfficeSwitch.IsChecked = $false }
    }.GetNewClosure())
    $c.ChkFsOfficeSwitch.Add_Click({
        param($s, $e)
        if ($st.C.ChkFsOfficeSwitch.IsChecked) {
            $st.C.ChkFsOffice.IsChecked = $true
            $st.C.PnlFsOfficeOptions.IsEnabled = $true
        }
    }.GetNewClosure())

    $st.SelectOfficeSwitchPreset = {
        param([string]$TargetVerId, [string]$TargetProdId)
        $st.C.ChkFsOffice.IsChecked = $true
        $st.C.ChkFsOfficeSwitch.IsChecked = $true
        $st.C.PnlFsOfficeOptions.IsEnabled = $true
        for ($vi = 0; $vi -lt $st.OfficeVersions.Count; $vi++) {
            if ($st.OfficeVersions[$vi].Id -eq $TargetVerId) {
                $st.C.CmbFsOfficeVer.SelectedIndex = $vi
                for ($ei = 0; $ei -lt $st.OfficeVersions[$vi].Editions.Count; $ei++) {
                    if ($st.OfficeVersions[$vi].Editions[$ei].ProductId -eq $TargetProdId) {
                        $st.C.CmbFsOfficeEd.SelectedIndex = $ei; break
                    }
                }
                break
            }
        }
    }.GetNewClosure()
    $c.BtnFsOfficePreset2021.Add_Click({ param($s, $e) & $st.SelectOfficeSwitchPreset '2021' 'ProPlus2021Volume' }.GetNewClosure())
    $c.BtnFsOfficePreset2024.Add_Click({ param($s, $e) & $st.SelectOfficeSwitchPreset '2024' 'ProPlus2024Volume' }.GetNewClosure())

    $st.PopulateOfficeApps = {
        $st.C.PnlFsOfficeApps.Children.Clear()
        $st.OfficeAppCheckBoxes.Clear()
        $vObj = if ($st.C.CmbFsOfficeVer.SelectedIndex -ge 0) { $st.OfficeVersions[$st.C.CmbFsOfficeVer.SelectedIndex] } else { $null }
        $edObj = if ($vObj -and $st.C.CmbFsOfficeEd.SelectedIndex -ge 0) { $vObj.Editions[$st.C.CmbFsOfficeEd.SelectedIndex] } else { $null }
        $availIds = if ($vObj -and $edObj -and (Get-Command Get-OfficeAvailableAppIds -ErrorAction SilentlyContinue)) {
            @(Get-OfficeAvailableAppIds -VersionId $vObj.Id -ProductId $edObj.ProductId)
        } else { @('Word', 'Excel', 'PowerPoint', 'Outlook', 'OneNote', 'Access', 'Publisher') }

        foreach ($appObj in $st.OfficeAppsCatalog) {
            if ($availIds -notcontains $appObj.Id) { continue }
            $acb = New-Object System.Windows.Controls.CheckBox
            $acb.IsChecked = [bool]$appObj.DefaultSelected; $acb.Tag = $appObj.OdtExcludeId; $acb.Margin = '0,2,12,2'
            & $st.ApplyThemeColor $acb ([System.Windows.Controls.Control]::ForegroundProperty) 'TextPrimary' $st.FgMain
            $appSp = New-Object System.Windows.Controls.StackPanel
            $appSp.Orientation = 'Horizontal'; $appSp.VerticalAlignment = 'Center'
            $abg = New-Object System.Windows.Controls.Border
            $abg.Width = 17; $abg.Height = 17; $abg.CornerRadius = '4'
            $abg.Background = if ($appObj.Color) { $appObj.Color } else { '#2563EB' }
            $abg.Margin = '0,0,5,0'
            $altr = New-Object System.Windows.Controls.TextBlock
            $altr.Text = if ($appObj.Letter) { $appObj.Letter } else { $appObj.Short.Substring(0, 1) }
            $altr.FontSize = 10; $altr.FontWeight = [System.Windows.FontWeights]::Bold; $altr.Foreground = [System.Windows.Media.Brushes]::White
            $altr.HorizontalAlignment = 'Center'; $altr.VerticalAlignment = 'Center'
            $abg.Child = $altr
            $albl = New-Object System.Windows.Controls.TextBlock
            $albl.Text = $appObj.Short; $albl.FontSize = 12; $albl.VerticalAlignment = 'Center'
            & $st.ApplyThemeColor $albl ([System.Windows.Controls.TextBlock]::ForegroundProperty) 'TextPrimary' $st.FgMain
            [void]$appSp.Children.Add($abg); [void]$appSp.Children.Add($albl)
            $acb.Content = $appSp
            $st.OfficeAppCheckBoxes[$appObj.Id] = $acb
            [void]$st.C.PnlFsOfficeApps.Children.Add($acb)
        }
    }.GetNewClosure()

    $c.CmbFsOfficeVer.Add_SelectionChanged({
        param($s, $e)
        $st.C.CmbFsOfficeEd.Items.Clear()
        if ($st.C.CmbFsOfficeVer.SelectedIndex -lt 0 -or $st.C.CmbFsOfficeVer.SelectedIndex -ge $st.OfficeVersions.Count) { return }
        $vObj = $st.OfficeVersions[$st.C.CmbFsOfficeVer.SelectedIndex]
        foreach ($ed in $vObj.Editions) { [void]$st.C.CmbFsOfficeEd.Items.Add($ed.Name) }
        if ($st.C.CmbFsOfficeEd.Items.Count -gt 0) { $st.C.CmbFsOfficeEd.SelectedIndex = 0 }
        & $st.PopulateOfficeApps
    }.GetNewClosure())
    $c.CmbFsOfficeEd.Add_SelectionChanged({ param($s, $e) & $st.PopulateOfficeApps }.GetNewClosure())

    foreach ($v in $st.OfficeVersions) { [void]$c.CmbFsOfficeVer.Items.Add($v.DisplayName) }
    [void]$c.CmbFsOfficeArch.Items.Add('64-bit (x64)')
    [void]$c.CmbFsOfficeArch.Items.Add('32-bit (x86)')
    $c.CmbFsOfficeArch.SelectedIndex = 0
    if ($st.OfficeVersions.Count -gt 0) { $c.CmbFsOfficeVer.SelectedIndex = 0 }

    if ($Hebrew) { [void]$st.SelectedOfficeLangs.Add('he-il'); [void]$st.SelectedOfficeLangs.Add('en-us') }
    else { [void]$st.SelectedOfficeLangs.Add('en-us') }

    $qOpts = @(
        [PSCustomObject]@{ LabelEn = 'Hebrew + English — he-il + en-us'; LabelHe = 'עברית + אנגלית — he-il + en-us'; Codes = @('he-il', 'en-us') },
        [PSCustomObject]@{ LabelEn = 'Hebrew — he-il'; LabelHe = 'עברית — he-il'; Codes = @('he-il') },
        [PSCustomObject]@{ LabelEn = 'English — en-us'; LabelHe = 'אנגלית — en-us'; Codes = @('en-us') }
    )
    foreach ($ol in $st.OfficeLangCatalog) {
        $lbl = "$($ol.Name) - $($ol.NativeName) [$($ol.Code)]"
        $qOpts += [PSCustomObject]@{ LabelEn = $lbl; LabelHe = $lbl; Codes = @($ol.Code) }
    }
    $st.QuickLangOptions = $qOpts
    foreach ($qo in $qOpts) { [void]$c.CmbFsOfficeLangQuick.Items.Add($(if ($st.LangHe) { $qo.LabelHe } else { $qo.LabelEn })) }

    $st.UpdateLangSummary = {
        $text = if ($st.SelectedOfficeLangs.Count -gt 0) { $st.SelectedOfficeLangs -join ', ' } else { 'en-us' }
        $st.C.TxtFsSelectedLangsSummary.Text = (& $st.T "Selected Office languages: $text" "שפות אופיס שנבחרו: $text")
    }.GetNewClosure()

    $st.RebuildLangList = {
        $filter = $st.C.TxtFsOfficeLangFilter.Text.Trim().ToLowerInvariant()
        $st.C.PnlFsOfficeLangList.Children.Clear()
        foreach ($l in $st.OfficeLangCatalog) {
            $hay = "$($l.Name) $($l.NativeName) $($l.Code)".ToLowerInvariant()
            if ($filter -and ($hay -notlike "*$filter*")) { continue }
            $lcb = New-Object System.Windows.Controls.CheckBox
            $lcb.Content = "$($l.Name) - $($l.NativeName) [$($l.Code)]"; $lcb.Tag = @{ Code = $l.Code; St = $st }
            $lcb.IsChecked = ($st.SelectedOfficeLangs -contains $l.Code); $lcb.Margin = '2,2,2,2'
            & $st.ApplyThemeColor $lcb ([System.Windows.Controls.Control]::ForegroundProperty) 'TextPrimary' $st.FgMain
            $lcb.Add_Click({
                param($sender, $e)
                $info = $sender.Tag
                if (-not $info -or -not $info.St) { return }
                $code = [string]$info.Code; $s = $info.St
                if ($sender.IsChecked) { if (-not $s.SelectedOfficeLangs.Contains($code)) { [void]$s.SelectedOfficeLangs.Add($code) } }
                else { [void]$s.SelectedOfficeLangs.Remove($code) }
                & $s.UpdateLangSummary
            })
            [void]$st.C.PnlFsOfficeLangList.Children.Add($lcb)
        }
        & $st.UpdateLangSummary
    }.GetNewClosure()

    $c.CmbFsOfficeLangQuick.Add_SelectionChanged({
        param($s, $e)
        if ($st.SyncingOfficeLang) { return }
        $qi = $st.C.CmbFsOfficeLangQuick.SelectedIndex
        if ($qi -lt 0 -or $qi -ge $st.QuickLangOptions.Count) { return }
        $st.SyncingOfficeLang = $true
        try {
            $st.SelectedOfficeLangs.Clear()
            foreach ($code in $st.QuickLangOptions[$qi].Codes) {
                if (-not $st.SelectedOfficeLangs.Contains($code)) { [void]$st.SelectedOfficeLangs.Add($code) }
            }
            & $st.RebuildLangList
        } finally { $st.SyncingOfficeLang = $false }
    }.GetNewClosure())
    $st.SyncingOfficeLang = $true
    $c.CmbFsOfficeLangQuick.SelectedIndex = if ($Hebrew) { 0 } else { 2 }
    $st.SyncingOfficeLang = $false

    $c.TxtFsOfficeLangFilter.Add_TextChanged({ param($s, $e) & $st.RebuildLangList }.GetNewClosure())
    $c.BtnFsLangHeEn.Add_Click({ param($s, $e) $st.C.CmbFsOfficeLangQuick.SelectedIndex = 0 }.GetNewClosure())
    $c.BtnFsLangHe.Add_Click({ param($s, $e) $st.C.CmbFsOfficeLangQuick.SelectedIndex = 1 }.GetNewClosure())
    $c.BtnFsLangEn.Add_Click({ param($s, $e) $st.C.CmbFsOfficeLangQuick.SelectedIndex = 2 }.GetNewClosure())
    $c.BtnFsLangClear.Add_Click({ param($s, $e) $st.SelectedOfficeLangs.Clear(); & $st.RebuildLangList }.GetNewClosure())
    & $st.RebuildLangList

    $st.BuildChoice = {
        $raw = $st.C.TxtFsSelectedPackageIds.Text
        $finalIds = if (Get-Command Resolve-WinstallPackageIds -ErrorAction SilentlyContinue) { @(Resolve-WinstallPackageIds -InputText $raw) }
                    else { @($raw -split '[\r\n,\s]+' | Where-Object { $_ -match '^[A-Za-z0-9._-]+$' } | Select-Object -Unique) }

        $chosenSteps = @()
        if ($st.C.ChkFsRestore.IsChecked) { $chosenSteps += 'restore' }
        if ($st.C.ChkFsDrivers.IsChecked) { $chosenSteps += 'drivers' }
        if ($st.C.ChkFsApps.IsChecked) { $chosenSteps += 'apps' }
        if ($st.C.ChkFsOffice.IsChecked) { $chosenSteps += 'office' }
        if ($st.C.ChkFsDebloat.IsChecked) { $chosenSteps += 'debloat' }
        if ($st.C.ChkFsSettings.IsChecked) { $chosenSteps += 'settings' }
        if ($st.C.ChkFsHealth.IsChecked) { $chosenSteps += 'health' }

        $offCfg = $null
        if ($st.C.ChkFsOffice.IsChecked -and $st.OfficeVersions.Count -gt 0) {
            $vObj = $st.OfficeVersions[[math]::Max(0, $st.C.CmbFsOfficeVer.SelectedIndex)]
            $edObj = $vObj.Editions[[math]::Max(0, $st.C.CmbFsOfficeEd.SelectedIndex)]
            $excludedIds = @()
            foreach ($k in $st.OfficeAppCheckBoxes.Keys) {
                $box = $st.OfficeAppCheckBoxes[$k]
                if (-not $box.IsChecked -and $box.Tag) { $excludedIds += [string]$box.Tag }
            }
            $langsToUse = if ($st.SelectedOfficeLangs.Count -gt 0) { @($st.SelectedOfficeLangs.ToArray()) } else { @('en-us') }
            $offCfg = @{
                VersionId      = $vObj.Id
                ProductId      = $edObj.ProductId
                Channel        = $edObj.Channel
                Architecture   = if ($st.C.CmbFsOfficeArch.SelectedIndex -eq 1) { '32' } else { '64' }
                Languages      = $langsToUse
                ExcludedAppIds = $excludedIds
                ProductKey     = $st.C.TxtFsOfficeKey.Text.Trim()
                SwitchExisting = [bool]$st.C.ChkFsOfficeSwitch.IsChecked
                SilentInstall  = $true
            }
        }

        return [PSCustomObject]@{
            Profile                  = $st.Profiles[[math]::Max(0, $st.C.CmbFsProfile.SelectedIndex)].Id
            Steps                    = $chosenSteps
            AppIds                   = $finalIds
            DebloatOptions           = @{
                RemoveBloatApps     = [bool]$st.C.ChkFsDebloatApps.IsChecked
                DisableTelemetry    = [bool]$st.C.ChkFsDebloatTelemetry.IsChecked
                DisableBingAndAds   = [bool]$st.C.ChkFsDebloatBing.IsChecked
                DisableCopilotAndAi = [bool]$st.C.ChkFsDebloatCopilot.IsChecked
            }
            SettingsOptions          = @{
                ShowFileExt        = [bool]$st.C.ChkFsSetFileExt.IsChecked
                NumLockOn          = [bool]$st.C.ChkFsSetNumLock.IsChecked
                DisableStartAds    = [bool]$st.C.ChkFsSetStartAds.IsChecked
                ClassicContextMenu = [bool]$st.C.ChkFsSetClassicMenu.IsChecked
                HighPerfPower      = [bool]$st.C.ChkFsSetHighPerf.IsChecked
                GamingTweaks       = [bool]$st.C.ChkFsSetGaming.IsChecked
            }
            OfficeConfig             = $offCfg
            CleanupTempFiles         = [bool]$st.C.ChkFsCleanupTemp.IsChecked
            CleanupOnlineInstallRoot = [bool]$st.C.ChkFsCleanupOnlineRoot.IsChecked
        }
    }.GetNewClosure()

    $st.ApplyChoice = {
        param($cfg)
        if (-not $cfg) { return }
        for ($pi = 0; $pi -lt $st.Profiles.Count; $pi++) {
            if ($st.Profiles[$pi].Id -eq $cfg.Profile) {
                $st.UpdatingProfiles = $true
                try { $st.C.CmbFsProfile.SelectedIndex = $pi } finally { $st.UpdatingProfiles = $false }
                break
            }
        }
        $stepsSet = @($cfg.Steps)
        $st.C.ChkFsRestore.IsChecked = ($stepsSet -contains 'restore')
        $st.C.ChkFsDrivers.IsChecked = ($stepsSet -contains 'drivers')
        $st.C.ChkFsApps.IsChecked = ($stepsSet -contains 'apps')
        $st.C.PnlFsAppsSub.IsEnabled = [bool]$st.C.ChkFsApps.IsChecked
        $st.C.ChkFsDebloat.IsChecked = ($stepsSet -contains 'debloat')
        $st.C.PnlFsDebloatSub.IsEnabled = [bool]$st.C.ChkFsDebloat.IsChecked
        $st.C.ChkFsSettings.IsChecked = ($stepsSet -contains 'settings')
        $st.C.PnlFsSettingsSub.IsEnabled = [bool]$st.C.ChkFsSettings.IsChecked
        $st.C.ChkFsHealth.IsChecked = ($stepsSet -contains 'health')

        $st.SelectedIds.Clear()
        foreach ($aid in @($cfg.AppIds | Where-Object { $_ })) {
            if (-not $st.SelectedIds.Contains($aid)) { [void]$st.SelectedIds.Add($aid) }
        }
        & $st.RenderPopular -SortCheckedFirst:$true
        & $st.SyncTextAndPopular

        if ($cfg.DebloatOptions) {
            $st.C.ChkFsDebloatApps.IsChecked = [bool]$cfg.DebloatOptions.RemoveBloatApps
            $st.C.ChkFsDebloatBing.IsChecked = [bool]$cfg.DebloatOptions.DisableBingAndAds
            $st.C.ChkFsDebloatTelemetry.IsChecked = [bool]$cfg.DebloatOptions.DisableTelemetry
            $st.C.ChkFsDebloatCopilot.IsChecked = [bool]$cfg.DebloatOptions.DisableCopilotAndAi
        }
        if ($cfg.SettingsOptions) {
            $st.C.ChkFsSetFileExt.IsChecked = [bool]$cfg.SettingsOptions.ShowFileExt
            $st.C.ChkFsSetNumLock.IsChecked = [bool]$cfg.SettingsOptions.NumLockOn
            $st.C.ChkFsSetStartAds.IsChecked = [bool]$cfg.SettingsOptions.DisableStartAds
            $st.C.ChkFsSetClassicMenu.IsChecked = [bool]$cfg.SettingsOptions.ClassicContextMenu
            $st.C.ChkFsSetHighPerf.IsChecked = [bool]$cfg.SettingsOptions.HighPerfPower
            $st.C.ChkFsSetGaming.IsChecked = [bool]$cfg.SettingsOptions.GamingTweaks
        }

        $hasOffice = ($stepsSet -contains 'office') -and ($null -ne $cfg.OfficeConfig)
        $st.C.ChkFsOffice.IsChecked = $hasOffice
        $st.C.ChkFsOfficeSwitch.IsChecked = [bool]($hasOffice -and $cfg.OfficeConfig.SwitchExisting)
        $st.C.PnlFsOfficeOptions.IsEnabled = $hasOffice
        if ($cfg.OfficeConfig) {
            $oc = $cfg.OfficeConfig
            for ($vi = 0; $vi -lt $st.OfficeVersions.Count; $vi++) {
                if ($st.OfficeVersions[$vi].Id -eq $oc.VersionId) {
                    $st.C.CmbFsOfficeVer.SelectedIndex = $vi
                    for ($ei = 0; $ei -lt $st.OfficeVersions[$vi].Editions.Count; $ei++) {
                        if ($st.OfficeVersions[$vi].Editions[$ei].ProductId -eq $oc.ProductId) {
                            $st.C.CmbFsOfficeEd.SelectedIndex = $ei; break
                        }
                    }
                    break
                }
            }
            $st.C.CmbFsOfficeArch.SelectedIndex = if ($oc.Architecture -eq '32') { 1 } else { 0 }
            $exclList = @($oc.ExcludedAppIds)
            foreach ($ak in $st.OfficeAppCheckBoxes.Keys) {
                $box = $st.OfficeAppCheckBoxes[$ak]
                if ($box.Tag) { $box.IsChecked = ($exclList -notcontains [string]$box.Tag) }
            }
            $st.SelectedOfficeLangs.Clear()
            foreach ($lc in @($oc.Languages | Where-Object { $_ })) {
                if (-not $st.SelectedOfficeLangs.Contains($lc)) { [void]$st.SelectedOfficeLangs.Add($lc) }
            }
            $st.SyncingOfficeLang = $true
            try {
                if ($oc.Languages.Count -eq 1) {
                    for ($qi = 0; $qi -lt $st.QuickLangOptions.Count; $qi++) {
                        if ($st.QuickLangOptions[$qi].Codes.Count -eq 1 -and $st.QuickLangOptions[$qi].Codes[0] -eq $oc.Languages[0]) {
                            $st.C.CmbFsOfficeLangQuick.SelectedIndex = $qi; break
                        }
                    }
                } elseif (($oc.Languages -contains 'he-il') -and ($oc.Languages -contains 'en-us')) {
                    $st.C.CmbFsOfficeLangQuick.SelectedIndex = 0
                }
            } finally { $st.SyncingOfficeLang = $false }
            & $st.RebuildLangList
            $st.C.TxtFsOfficeKey.Text = [string]$oc.ProductKey
        }
        $st.C.ChkFsCleanupTemp.IsChecked = [bool]$cfg.CleanupTempFiles
        $st.C.ChkFsCleanupOnlineRoot.IsChecked = [bool]$cfg.CleanupOnlineInstallRoot
    }.GetNewClosure()

    $st.GetOwnerWin = {
        if ($st.OwnerWindow) { return $st.OwnerWindow }
        try { return [System.Windows.Window]::GetWindow($st.RootEl) } catch { return $null }
    }.GetNewClosure()

    $c.BtnFsExportXml.Add_Click({
        param($s, $e)
        $cfg = & $st.BuildChoice
        $dlg = New-Object Microsoft.Win32.SaveFileDialog
        $dlg.Filter = 'TechFlex Setup XML (*.xml)|*.xml'
        $dlg.DefaultExt = '.xml'
        $dlg.FileName = "techflex-firstsetup-$($cfg.Profile).xml"
        $repDir = Join-Path $env:USERPROFILE 'Documents\TechFlex-Reports'
        if (-not (Test-Path -LiteralPath $repDir)) { New-Item -ItemType Directory -Path $repDir -Force | Out-Null }
        $dlg.InitialDirectory = $repDir
        $own = & $st.GetOwnerWin
        $res = if ($own) { $dlg.ShowDialog($own) } else { $dlg.ShowDialog() }
        if ($res) {
            Export-FirstSetupProfileXml -Config $cfg -Path $dlg.FileName | Out-Null
            [System.Windows.MessageBox]::Show((& $st.T "Saved setup XML:`n$($dlg.FileName)" "קובץ ההגדרות נשמר בהצלחה:`n$($dlg.FileName)"), (& $st.T 'Export XML' 'ייצוא XML'), 'OK', 'Information') | Out-Null
        }
    }.GetNewClosure())

    $c.BtnFsImportXml.Add_Click({
        param($s, $e)
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Filter = 'TechFlex Setup XML (*.xml)|*.xml|All files (*.*)|*.*'
        $repDir = Join-Path $env:USERPROFILE 'Documents\TechFlex-Reports'
        if (Test-Path -LiteralPath $repDir) { $dlg.InitialDirectory = $repDir }
        $own = & $st.GetOwnerWin
        $res = if ($own) { $dlg.ShowDialog($own) } else { $dlg.ShowDialog() }
        if ($res) {
            try {
                [xml]$chkXml = Get-Content -LiteralPath $dlg.FileName -Raw -Encoding UTF8
                if ($chkXml -and $chkXml.DocumentElement -and $chkXml.DocumentElement.LocalName -eq 'TechFlexPcSnapshot' -and (Get-Command Show-PcSnapshotImportDialog -ErrorAction SilentlyContinue)) {
                    $snapRev = Show-PcSnapshotImportDialog -XmlPath $dlg.FileName -Hebrew:$st.LangHe -OwnerWindow $own
                    if ($snapRev -and $snapRev.Confirmed) {
                        $applyRes = Invoke-PcSnapshotApply `
                            -Snapshot $snapRev.Snapshot `
                            -Audit $snapRev.Audit `
                            -CreateRestorePoint $snapRev.Options.CreateRestorePoint `
                            -ApplyRegistry $snapRev.Options.ApplyRegistry `
                            -ApplyFeatures $snapRev.Options.ApplyFeatures `
                            -ApplyPersonalization $snapRev.Options.ApplyPersonalization `
                            -ApplyRegional $snapRev.Options.ApplyRegional `
                            -InstallApps $snapRev.Options.InstallApps `
                            -LogCallback $null
                        [System.Windows.MessageBox]::Show((& $st.T "PC Snapshot applied!`nApplied: $($applyRes.Applied) | Blocked/Skipped: $($applyRes.Skipped)`nLog: $($applyRes.LogFilePath)" "הגדרות המחשב נשפכו בהצלחה!`nהוחלו: $($applyRes.Applied) | נחסמו/דולגו: $($applyRes.Skipped)`nלוג מפורט: $($applyRes.LogFilePath)"), (& $st.T 'PC Snapshot Applied' 'שפיכת הגדרות הסתיימה'), 'OK', 'Information') | Out-Null
                    }
                    return
                }
                $importedCfg = Import-FirstSetupProfileXml -Path $dlg.FileName
                & $st.ApplyChoice $importedCfg
                [System.Windows.MessageBox]::Show((& $st.T "Loaded setup XML:`n$($dlg.FileName)" "הגדרות ההתקנה נטענו מקובץ:`n$($dlg.FileName)"), (& $st.T 'Import XML' 'ייבוא XML'), 'OK', 'Information') | Out-Null
            } catch {
                [System.Windows.MessageBox]::Show($_.Exception.Message, (& $st.T 'Import Error' 'שגיאה בייבוא'), 'OK', 'Error') | Out-Null
            }
        }
    }.GetNewClosure())

    $c.BtnFsStart.Add_Click({
        param($s, $e)
        $choice = & $st.BuildChoice
        if ($st.OnStartAction) { & $st.OnStartAction $choice }
    }.GetNewClosure())

    $c.BtnFsCancel.Add_Click({
        param($s, $e)
        if ($st.OnCancelAction) { & $st.OnCancelAction }
        else { & $st.SetProfileDefaults; Invoke-FirstSetupCleanup -AppRoot $st.AppRoot -LogCallback $null | Out-Null }
    }.GetNewClosure())

    $st.SetLanguage = {
        param([bool]$IsHe)
        $st.LangHe = [bool]$IsHe
        $st.C.FsRootGrid.FlowDirection = if ($IsHe) { 'RightToLeft' } else { 'LeftToRight' }
        $st.C.TxtFsTitle.Text = & $st.T 'First Setup Configuration & Package Picker' 'הגדרת התקנה ראשונית ובחירת תוכנות ואופיס'
        $st.C.TxtFsSub.Text = & $st.T 'Choose debloat, Windows settings, winstall apps, Office (all languages / version switch), and cleanup.' 'בחר דיבלוט, הגדרות ווינדוס, תוכנות דרך winstall, אופיס (כל השפות / החלפת גרסה) וניקוי שאריות.'
        $st.C.LblFsProfile.Text = & $st.T 'Profile:' 'פרופיל:'
        $st.C.TxtFsImportXml.Text = & $st.T 'Import XML' 'ייבוא XML'
        $st.C.TxtFsExportXml.Text = & $st.T 'Export XML' 'ייצוא XML'
        $st.C.TxtFsGrpSys.Text = & $st.T '1. System & Drivers' '1. מערכת ודרייברים'
        $st.C.TxtFsRestore.Text = & $st.T 'Create System Restore Point before changes (Recommended)' 'יצירת נקודת שחזור מערכת לפני שינויים (מומלץ!)'
        $st.C.TxtFsDrivers.Text = & $st.T 'Windows Update + OEM Drivers Scan & Install' 'Windows Update + סריקה והתקנת דרייברי יצרן'
        $st.C.TxtFsHealth.Text = & $st.T 'Hardware & Security Health Check + Customer Report' 'בדיקת בריאות (דיסק, סוללה, אבטחה) + דוח ללקוח'
        $st.C.ChkFsDebloat.Content = & $st.T '2. Windows Debloat (choose what to clean)' '2. דיבלוט וניקוי מערכת (בחר מה לנקות)'
        $st.C.ChkFsDebloatApps.Content = & $st.T 'Remove bloatware Appx (Clipchamp, Bing, Solitaire, Xbox)' 'הסרת אפליקציות מיותרות (Clipchamp, Bing, Solitaire, Xbox)'
        $st.C.ChkFsDebloatBing.Content = & $st.T 'Disable Bing search & consumer suggestions' 'ביטול חיפוש Bing בהתחל והמלצות פרסומיות'
        $st.C.ChkFsDebloatTelemetry.Content = & $st.T 'Disable Telemetry & Advertising ID' 'ביטול טלמטריה ומזהה פרסום'
        $st.C.ChkFsDebloatCopilot.Content = & $st.T 'Disable Windows Copilot & AI Recall policies' 'ביטול Copilot ומדיניות AI Recall'
        $st.C.ChkFsSettings.Content = & $st.T '3. Windows Settings & Tweaks' '3. שינוי הגדרות וטוויקים בווינדוס'
        $st.C.ChkFsSetFileExt.Content = & $st.T 'Show file extensions & hidden files' 'הצג סיומות קבצים וקבצים מוסתרים'
        $st.C.ChkFsSetNumLock.Content = & $st.T 'Enable NumLock automatically at sign-in' 'הפעל NumLock אוטומטית בהדלקה'
        $st.C.ChkFsSetStartAds.Content = & $st.T 'Disable Start menu recommended ads' 'בטל המלצות ופרסומות בתפריט התחל'
        $st.C.ChkFsSetClassicMenu.Content = & $st.T 'Restore Classic Windows 11 right-click menu' 'תפריט קליק ימני קלאסי (Windows 11)'
        $st.C.ChkFsSetHighPerf.Content = & $st.T 'Activate High Performance power plan' 'מצב צריכת חשמל ביצועים גבוהים'
        $st.C.ChkFsSetGaming.Content = & $st.T 'Gaming tweaks (Game Mode ON, Game DVR off)' 'הגדרות גיימינג (Game Mode מופעל, כיבוי Game DVR)'
        $st.C.TxtFsGrpCleanup.Text = & $st.T '4. Cleanup Leftover Files' '4. ניקוי שאריות לאחר סגירה'
        $st.C.ChkFsCleanupTemp.Content = & $st.T 'Clean temporary installers & cache when finished or closed' 'נקה קבצים זמניים ושאריות התקנה בסיום או בסגירת התפריט'
        $st.C.ChkFsCleanupOnlineRoot.Content = & $st.T 'Also delete online TechFlex-Toolkit folder on exit (no leftovers)' 'מחק בסגירת התוכנה גם את תיקיית TechFlex-Toolkit הזמנית (בלי שאריות)'
        $st.C.ChkFsApps.Content = & $st.T '5. Software via winstall / winget' '5. בחירת תוכנות להתקנה דרך winstall'
        $st.C.LblFsSearchResults.Text = & $st.T 'winstall Search Results (click to add/remove):' 'תוצאות חיפוש winstall (לחץ להוספה/הסרה):'
        $st.C.LblFsPasteWinstall.Text = & $st.T 'Or paste winstall.app script / package IDs (one per line):' 'או הדבק סקריפט / קישור winstall.app / מזהי חבילות:'
        $st.C.ChkFsOffice.Content = & $st.T '6. Install Microsoft Office' '6. התקן את Microsoft Office'
        $st.C.ChkFsOfficeSwitch.Content = & $st.T 'Switch / Replace existing Office (remove current first, e.g. 365 -> 2021)' 'החלף גרסת אופיס קיימת (הסר קיימת והתקן חדשה, לדוגמה 365 ← 2021)'
        $st.C.LblFsOfficeVer.Text = & $st.T 'Version' 'גרסה'
        $st.C.LblFsOfficeEd.Text = & $st.T 'Edition' 'מהדורה'
        $st.C.LblFsOfficeArch.Text = & $st.T 'Arch' 'ארכיטקטורה'
        $st.C.LblFsOfficeLangQuick.Text = & $st.T 'Language' 'שפה'
        $st.C.LblFsOfficeApps.Text = & $st.T 'Office Apps Included:' 'אפליקציות אופיס להתקנה:'
        $st.C.LblFsOfficeLangs.Text = & $st.T 'Languages (all 100+ Office C2R languages available):' 'שפות התקנה (כל 100+ שפות האופיס הרשמיות):'
        $st.C.LblFsOfficeKey.Text = & $st.T 'Product Key (optional):' 'מפתח מוצר (אופציונלי):'
        $st.C.TxtFsFooterHint.Text = & $st.T 'When this menu or app closes, temporary files are cleaned automatically.' 'בסיום או בסגירת התפריט, קבצי ההתקנה הזמניים מנוקים אוטומטית.'
        $fsBtnIcons = @(
            @($st.C.BtnFsWinstallSearch, 0xE721, (& $st.T 'Search winstall' 'חפש ב-winstall')),
            @($st.C.BtnFsWinstallReset, 0xE777, (& $st.T 'Reset' 'אפס לפרופיל')),
            @($st.C.BtnFsParseWinstall, 0xE8FD, (& $st.T 'Parse / Sync' 'פענח רשימה')),
            @($st.C.BtnFsLangClear, 0xE74D, (& $st.T 'Clear' 'נקה')),
            @($st.C.BtnFsCancel, 0xE74D, (& $st.T 'Reset & Clean Temp' 'איפוס וניקוי זמניים')),
            @($st.C.BtnFsStart, 0xE768, (& $st.T 'Start First Setup' 'התחל התקנה ראשונית')),
            @($st.C.BtnFsOfficePreset2021, 0xE8AB, '365 -> 2021'),
            @($st.C.BtnFsOfficePreset2024, 0xE8AB, '365 -> 2024')
        )
        foreach ($fb in $fsBtnIcons) {
            if (-not $fb[0]) { continue }
            $sp = New-Object System.Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.VerticalAlignment = 'Center'
            $ico = New-Object System.Windows.Controls.TextBlock; $ico.FontFamily = 'Segoe MDL2 Assets'; $ico.Text = [string][char]$fb[1]; $ico.FontSize = 12.5; $ico.Margin = '0,0,5,0'; $ico.VerticalAlignment = 'Center'
            $lbl = New-Object System.Windows.Controls.TextBlock; $lbl.Text = $fb[2]; $lbl.VerticalAlignment = 'Center'
            [void]$sp.Children.Add($ico); [void]$sp.Children.Add($lbl); $fb[0].Content = $sp
        }
        foreach ($ck in $st.CatTextMap.Keys) {
            $st.CatTextMap[$ck].Text = if ($IsHe) { $st.CatMeta[$ck].He } else { $st.CatMeta[$ck].En }
        }
        $oldP = [math]::Max(0, $st.C.CmbFsProfile.SelectedIndex)
        $st.UpdatingProfiles = $true
        try {
            $st.C.CmbFsProfile.Items.Clear()
            foreach ($p in $st.Profiles) { [void]$st.C.CmbFsProfile.Items.Add($(if ($IsHe) { $p.He } else { $p.En })) }
            $st.C.CmbFsProfile.SelectedIndex = $oldP
        } finally { $st.UpdatingProfiles = $false }
        & $st.UpdateOfficeStatusBanner
        & $st.UpdateSelectedBadge
        & $st.UpdateLangSummary
    }.GetNewClosure()

    return [PSCustomObject]@{
        RootElement    = $rootEl
        Controls       = $c
        BuildChoice    = $st.BuildChoice
        ApplyChoice    = $st.ApplyChoice
        SetLanguage    = $st.SetLanguage
        ResetToProfile = $st.SetProfileDefaults
    }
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

    $bgWin = if ($Palette -and $Palette.BgPrimary) { $Palette.BgPrimary } else { '#0B1222' }
    $fgMain = if ($Palette -and $Palette.TextPrimary) { $Palette.TextPrimary } else { '#E6EDF8' }
    $title = if ($Hebrew) { 'אשף התקנה ראשונית - מסך בחירה' } else { 'First Setup Wizard - Selection Screen' }

    $win = New-Object System.Windows.Window
    $win.Title = $title
    $win.Width = 1120
    $win.Height = 840
    $win.MinWidth = 860
    $win.MinHeight = 620
    $win.WindowStartupLocation = 'CenterScreen'
    $win.Background = $bgWin
    $win.Foreground = $fgMain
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
        try { $win.Owner = $OwnerWindow; $win.WindowStartupLocation = 'CenterOwner' } catch { }
    }

    $script:fsModalChoice = $null
    $view = New-FirstSetupView -Hebrew:$Hebrew -EmbeddedDynamicResources:$false -Palette:$Palette -OwnerWindow:$win -AppRoot:$AppRoot -OnStartAction {
        param($choice)
        $script:fsModalChoice = $choice
        $win.Close()
    } -OnCancelAction {
        $script:fsModalChoice = $null
        $win.Close()
    }
    $view.Controls.FsRootGrid.Margin = [System.Windows.Thickness]::new(14)
    $view.Controls.BtnFsCancel.Content = if ($Hebrew) { 'ביטול וניקוי' } else { 'Cancel & Clean' }
    $win.Content = $view.RootElement

    $win.Add_Closed({
        if (-not $script:fsModalChoice -or $view.Controls.ChkFsCleanupTemp.IsChecked) {
            try { Invoke-FirstSetupCleanup -AppRoot $AppRoot -LogCallback $null | Out-Null } catch { }
        }
    })

    [void]$win.ShowDialog()

    if ($ReturnChoiceOnly) {
        return $script:fsModalChoice
    }
    if ($script:fsModalChoice) {
        return Invoke-FirstSetupWizard `
            -Profile $script:fsModalChoice.Profile `
            -Steps $script:fsModalChoice.Steps `
            -AppIds $script:fsModalChoice.AppIds `
            -DebloatOptions $script:fsModalChoice.DebloatOptions `
            -SettingsOptions $script:fsModalChoice.SettingsOptions `
            -OfficeConfig $script:fsModalChoice.OfficeConfig `
            -OfflineAppsDir $OfflineAppsDir `
            -AppRoot $AppRoot `
            -CleanupTempFiles $script:fsModalChoice.CleanupTempFiles `
            -CleanupOnlineInstallRoot $script:fsModalChoice.CleanupOnlineInstallRoot `
            -LogCallback $LogCallback
    }
    return $null
}

# snapshot.ps1
# TechFlex PC Snapshot Engine:
# Scans enabled Windows Optional Features, modified Registry settings/tweaks, personalization/wallpaper,
# regional/input settings, and winget-installable apps into a portable XML file, and safely pours them
# onto a new Windows PC with strict safety guardrails, explicit user warnings, and structured logging.

function Get-PcSnapshotLogDir {
    $dir = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\Logs'
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force -ErrorAction SilentlyContinue | Out-Null
    }
    return $dir
}

function Write-PcSnapshotStructuredLog {
    param(
        [string]$LogFilePath,
        [string]$Stage,
        [string]$Level = 'INFO',
        [string]$Message,
        [scriptblock]$LogCallback = $null
    )
    if ($Level -eq 'ERROR') { $Level = 'ERR' }
    $ts = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    $line = "[$ts][$Level][$Stage] $Message"
    if ($LogFilePath) {
        try {
            $parent = Split-Path -Path $LogFilePath -Parent
            if ($parent -and -not (Test-Path -LiteralPath $parent)) {
                New-Item -ItemType Directory -Path $parent -Force -ErrorAction SilentlyContinue | Out-Null
            }
            [System.IO.File]::AppendAllText($LogFilePath, ($line + "`r`n"), [System.Text.UTF8Encoding]::new($true))
        } catch { }
    }
    if ($LogCallback) {
        try { & $LogCallback "[$Stage] $Message" $Level } catch { }
    }
}

function Get-PcSnapshotOsContext {
    $build = 0
    $caption = ''
    $edition = ''
    try {
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        if ($cv) {
            if ($cv.CurrentBuildNumber) { $build = [int]$cv.CurrentBuildNumber }
            if ($cv.ProductName) { $caption = [string]$cv.ProductName }
            if ($cv.EditionID) { $edition = [string]$cv.EditionID }
        }
        if ($build -ge 22000 -and $caption -match 'Windows 10') { $caption = $caption -replace 'Windows 10', 'Windows 11' }
    } catch { }
    $isAdmin = $false
    try {
        $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { }
    $isHome = ($edition -match '^(Core|Home)')
    [PSCustomObject]@{
        ComputerName = $env:COMPUTERNAME
        UserName     = $env:USERNAME
        OsName       = $caption
        OsBuild      = $build
        OsEdition    = $edition
        IsHome       = [bool]$isHome
        IsAdmin      = [bool]$isAdmin
        Architecture = $(if ([Environment]::Is64BitOperatingSystem) { '64-bit' } else { '32-bit' })
    }
}

function Test-PcSnapshotRegistrySafety {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [string]$Type = 'String',
        $Value = $null,
        [int]$MinBuild = 0,
        [bool]$RequiresAdmin = $false,
        $TargetOsContext = $null
    )
    $norm = ([string]$Path).Trim() -replace '/', '\'
    if ($norm -notmatch '^(HKCU|HKLM):\\') {
        return [PSCustomObject]@{
            Allowed = $false; Tier = 'UnsafeSkip'
            ReasonEn = "Blocked untrusted registry hive outside HKCU:/HKLM: ($norm)"
            ReasonHe = "נחסם נתיב רג'יסטרי שאינו תחת HKCU/HKLM ($norm)"
        }
    }

    # Hard block dangerous, hardware-bound, security, driver, boot, activation or persistence paths
    $blockedPathRegex = '(?i)\\(SAM|SECURITY|BCD00000000|HARDWARE|CurrentControlSet\\Enum|CurrentControlSet\\Control\\Class|CurrentControlSet\\Services|Winlogon|AppInit_DLLs|Image File Execution Options|Control\\Lsa|Authentication|Credential Providers|MountedDevices|SoftwareProtectionPlatform|ProfileList|Cryptography|Policies\\Microsoft\\FVE|Tcpip\\Parameters\\Interfaces|NetBT|WlanSvc|SystemCertificates|Policies\\Microsoft\\Windows\\DeviceInstall|CurrentVersion\\Run$|CurrentVersion\\RunOnce$|Policies\\System)'
    if ($norm -match $blockedPathRegex) {
        return [PSCustomObject]@{
            Allowed = $false; Tier = 'UnsafeSkip'
            ReasonEn = "Blocked hardware/security/driver/startup-critical registry path: $norm"
            ReasonHe = "נחסם מפתח מסוכן תלוי חומרה/אבטחה/דרייבר/אקטיבציה: $norm"
        }
    }

    $blockedNameRegex = '(?i)(ProductKey|DigitalProductId|MachineGuid|SecurityIdentifier|EnableLUA|ConsentPrompt|PromptOnSecureDesktop|LegalNotice|DriverDesc|DeviceId|MacAddress|NetCfgInstanceId|Password|Secret|Token)'
    if ($Name -match $blockedNameRegex) {
        return [PSCustomObject]@{
            Allowed = $false; Tier = 'UnsafeSkip'
            ReasonEn = "Blocked sensitive/hardware/UAC registry value name: $Name"
            ReasonHe = "נחסם ערך רג'יסטרי רגיש או תלוי מכונה/UAC: $Name"
        }
    }

    if ($Type -notin @('String', 'ExpandString', 'DWord', 'QWord', 'Binary')) {
        return [PSCustomObject]@{
            Allowed = $false; Tier = 'UnsafeSkip'
            ReasonEn = "Unsupported or unsafe registry value type: $Type"
            ReasonHe = "סוג ערך רג'יסטרי לא נתמך לשחזור: $Type"
        }
    }
    if ($Type -eq 'Binary' -and $Value) {
        $vStr = [string]$Value
        if ($vStr.Length -gt 8192) {
            return [PSCustomObject]@{
                Allowed = $false; Tier = 'UnsafeSkip'
                ReasonEn = "Binary value exceeds safe 8KB limit ($Name)"
                ReasonHe = "ערך בינארי גדול מדי לשחזור בטוח ($Name)"
            }
        }
    }

    # Strict allowlist check: only known personalization, explorer, taskbar, privacy, input & policy paths
    $safePrefixes = @(
        'HKCU:\Control Panel\Desktop',
        'HKCU:\Control Panel\Keyboard',
        'HKCU:\Control Panel\Mouse',
        'HKCU:\Control Panel\Colors',
        'HKCU:\Control Panel\Cursors',
        'HKCU:\Control Panel\International',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
        'HKCU:\Software\Microsoft\Windows\DWM',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\CabinetState',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy',
        'HKCU:\Software\Microsoft\GameBar',
        'HKCU:\System\GameConfigStore',
        'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32',
        'HKCU:\Software\Policies\Microsoft\Windows\Explorer',
        'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot',
        'HKCU:\Software\Policies\Microsoft\Windows\CloudContent',
        'HKCU:\Software\Policies\Microsoft\Windows\Personalization',
        'HKCU:\Software\Policies\Microsoft\Windows\Windows Search',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'
    )
    $isInAllowlist = $false
    foreach ($pref in $safePrefixes) {
        if ($norm.Equals($pref, [System.StringComparison]::OrdinalIgnoreCase) -or
            $norm.StartsWith(($pref + '\'), [System.StringComparison]::OrdinalIgnoreCase)) {
            $isInAllowlist = $true; break
        }
    }
    if (-not $isInAllowlist) {
        return [PSCustomObject]@{
            Allowed = $false; Tier = 'UnsafeSkip'
            ReasonEn = "Path is outside the safe Windows settings allowlist: $norm"
            ReasonHe = "נתיב מחוץ לרשימת המפתחות הבטוחים לשחזור: $norm"
        }
    }

    if ($TargetOsContext) {
        if ($MinBuild -gt 0 -and $TargetOsContext.OsBuild -gt 0 -and $TargetOsContext.OsBuild -lt $MinBuild) {
            return [PSCustomObject]@{
                Allowed = $false; Tier = 'UnsafeSkip'
                ReasonEn = "Requires Windows build >= $MinBuild (target is $($TargetOsContext.OsBuild))"
                ReasonHe = "מיועד לגרסת Windows $MinBuild ומעלה (במחשב היעד: $($TargetOsContext.OsBuild))"
            }
        }
        if (($RequiresAdmin -or $norm.StartsWith('HKLM:', [System.StringComparison]::OrdinalIgnoreCase)) -and -not $TargetOsContext.IsAdmin) {
            return [PSCustomObject]@{
                Allowed = $false; Tier = 'UnsafeSkip'
                ReasonEn = "HKLM policy requires Administrator privileges on target PC"
                ReasonHe = "מפתח HKLM דורש הרשאות מנהל במחשב היעד"
            }
        }
    }

    $tier = if ($norm.StartsWith('HKLM:', [System.StringComparison]::OrdinalIgnoreCase) -or $norm -match '\\Policies\\') { 'WarnReview' } else { 'Safe' }
    $rEn = if ($tier -eq 'WarnReview') { 'System/Policy setting — review before applying' } else { 'Safe user preference' }
    $rHe = if ($tier -eq 'WarnReview') { 'הגדרת מדיניות/מערכת — מומלץ לאשר' } else { 'הגדרת משתמש בטוחה' }
    return [PSCustomObject]@{
        Allowed = $true; Tier = $tier; ReasonEn = $rEn; ReasonHe = $rHe
    }
}

function Test-PcSnapshotFeatureSafety {
    param(
        [Parameter(Mandatory)][string]$FeatureName,
        $TargetOsContext = $null,
        $TargetAvailableFeatures = $null
    )
    $fn = $FeatureName.Trim()
    # Explicitly unsafe / legacy features
    if ($fn -match '(?i)^SMB1Protocol') {
        return [PSCustomObject]@{
            Allowed = $false; Tier = 'UnsafeSkip'
            ReasonEn = 'SMBv1 is legacy and insecure (WannaCry vector) — blocked from auto-restore.'
            ReasonHe = 'SMBv1 הוא פרוטוקול מיושן ולא מאובטח — נחסם משחזור אוטומטי.'
        }
    }

    # Features tied to Windows Edition or BIOS virtualization
    $isVirtFeature = ($fn -match '(?i)(Hyper-V|HypervisorPlatform|VirtualMachinePlatform|Containers-DisposableClientVM|Containers|Microsoft-Windows-Subsystem-Linux)')
    if ($TargetOsContext) {
        if ($TargetOsContext.IsHome -and ($fn -match '(?i)(Hyper-V|Containers-DisposableClientVM)')) {
            return [PSCustomObject]@{
                Allowed = $false; Tier = 'UnsafeSkip'
                ReasonEn = "Feature '$fn' is not supported on Windows Home edition ($($TargetOsContext.OsEdition))."
                ReasonHe = "הפיצ'ר '$fn' אינו נתמך במהדורת Windows Home ($($TargetOsContext.OsEdition))."
            }
        }
        if (-not $TargetOsContext.IsAdmin) {
            return [PSCustomObject]@{
                Allowed = $false; Tier = 'UnsafeSkip'
                ReasonEn = "Enabling Windows Optional Features requires Administrator rights."
                ReasonHe = "הפעלת פיצ'רים של Windows דורשת הרשאות מנהל."
            }
        }
    }

    if ($null -ne $TargetAvailableFeatures -and $TargetAvailableFeatures.Count -gt 0) {
        if (-not $TargetAvailableFeatures.ContainsKey($fn)) {
            return [PSCustomObject]@{
                Allowed = $false; Tier = 'UnsafeSkip'
                ReasonEn = "Feature '$fn' is not present in target Windows image/edition."
                ReasonHe = "הפיצ'ר '$fn' אינו קיים בגרסת ה-Windows שבמחשב היעד."
            }
        }
    }

    if ($isVirtFeature) {
        return [PSCustomObject]@{
            Allowed = $true; Tier = 'WarnReview'
            ReasonEn = 'Virtualization feature — requires BIOS virtualization (VT-x/AMD-V) & reboot.'
            ReasonHe = "פיצ'ר וירטואליזציה — דורש תמיכה בביוס (VT-x/AMD-V) ואתחול."
        }
    }
    return [PSCustomObject]@{
        Allowed = $true; Tier = 'Safe'
        ReasonEn = 'Safe Windows Optional Feature'
        ReasonHe = "פיצ'ר Windows בטוח להפעלה"
    }
}

function Get-PcSnapshotRegistryCatalog {
    @(
        # Appearance & Theme
        [PSCustomObject]@{ Id='theme-apps-light'; Category='Appearance'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='AppsUseLightTheme'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='App theme mode (0=Dark, 1=Light)'; LabelHe='מצב צבע אפליקציות (0=כהה, 1=בהיר)' },
        [PSCustomObject]@{ Id='theme-sys-light'; Category='Appearance'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='SystemUsesLightTheme'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Windows taskbar/Start theme (0=Dark, 1=Light)'; LabelHe='מצב צבע שורת המשימות והתחל (0=כהה, 1=בהיר)' },
        [PSCustomObject]@{ Id='theme-transparency'; Category='Appearance'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='EnableTransparency'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Transparency effects'; LabelHe='אפקטי שקיפות (Transparency)' },
        [PSCustomObject]@{ Id='theme-color-prev'; Category='Appearance'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='ColorPrevalence'; Type='DWord'; Default='0'; MinBuild=0; RequiresAdmin=$false; LabelEn='Show accent color on Start and taskbar'; LabelHe='הצג צבע הדגשה בשורת המשימות ובהתחל' },
        [PSCustomObject]@{ Id='dwm-color-prev'; Category='Appearance'; Path='HKCU:\Software\Microsoft\Windows\DWM'; Name='ColorPrevalence'; Type='DWord'; Default='0'; MinBuild=0; RequiresAdmin=$false; LabelEn='Show accent color on title bars and window borders'; LabelHe='הצג צבע הדגשה בכותרות החלונות' },
        [PSCustomObject]@{ Id='menu-show-delay'; Category='Appearance'; Path='HKCU:\Control Panel\Desktop'; Name='MenuShowDelay'; Type='String'; Default='400'; MinBuild=0; RequiresAdmin=$false; LabelEn='Menu show delay (ms)'; LabelHe='השהיית תצוגת תפריטים (מ"ש)' },
        # File Explorer & Taskbar
        [PSCustomObject]@{ Id='exp-hide-ext'; Category='Explorer'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='HideFileExt'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Hide file extensions (0=Show extensions)'; LabelHe='סיומות קבצים (0=הצג תמיד)' },
        [PSCustomObject]@{ Id='exp-hidden'; Category='Explorer'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='Hidden'; Type='DWord'; Default='2'; MinBuild=0; RequiresAdmin=$false; LabelEn='Hidden files visibility (1=Show, 2=Hide)'; LabelHe='קבצים מוסתרים (1=הצג, 2=הסתר)' },
        [PSCustomObject]@{ Id='exp-super-hidden'; Category='Explorer'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='ShowSuperHidden'; Type='DWord'; Default='0'; MinBuild=0; RequiresAdmin=$false; LabelEn='Show protected OS files'; LabelHe='הצג קבצי מערכת מוגנים' },
        [PSCustomObject]@{ Id='exp-launch-to'; Category='Explorer'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='LaunchTo'; Type='DWord'; Default='2'; MinBuild=0; RequiresAdmin=$false; LabelEn='Open File Explorer to (1=This PC, 2=Home)'; LabelHe='פתיחת סייר הקבצים ב- (1=מחשב זה, 2=בית)' },
        [PSCustomObject]@{ Id='exp-compact-mode'; Category='Explorer'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='UseCompactMode'; Type='DWord'; Default='0'; MinBuild=22000; RequiresAdmin=$false; LabelEn='File Explorer compact view (Win11)'; LabelHe='תצוגה קומפקטית בסייר הקבצים (Win11)' },
        [PSCustomObject]@{ Id='tb-align'; Category='Taskbar'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarAl'; Type='DWord'; Default='1'; MinBuild=22000; RequiresAdmin=$false; LabelEn='Taskbar alignment (0=Left, 1=Center)'; LabelHe='יישור שורת המשימות (0=שמאל, 1=מרכז)' },
        [PSCustomObject]@{ Id='tb-widgets'; Category='Taskbar'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarDa'; Type='DWord'; Default='1'; MinBuild=22000; RequiresAdmin=$false; LabelEn='Taskbar Widgets button'; LabelHe='כפתור ווידג''טים בשורת המשימות' },
        [PSCustomObject]@{ Id='tb-chat'; Category='Taskbar'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarMn'; Type='DWord'; Default='1'; MinBuild=22000; RequiresAdmin=$false; LabelEn='Taskbar Chat icon'; LabelHe='סמל צ''אט בשורת המשימות' },
        [PSCustomObject]@{ Id='tb-taskview'; Category='Taskbar'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='ShowTaskViewButton'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Taskbar Task View button'; LabelHe='כפתור תצוגת משימות בשורת המשימות' },
        [PSCustomObject]@{ Id='win11-classic-ctx'; Category='Explorer'; Path='HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'; Name='(Default)'; Type='String'; Default='__ABSENT__'; MinBuild=22000; RequiresAdmin=$false; LabelEn='Windows 11 Classic Right-Click Context Menu'; LabelHe='תפריט קליק ימני קלאסי (Windows 11)' },
        # Start, Search, Privacy & Policies
        [PSCustomObject]@{ Id='search-box-mode'; Category='StartSearch'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name='SearchboxTaskbarMode'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Taskbar Search box mode (0=Hidden, 1=Icon, 2=Box)'; LabelHe='תצוגת חיפוש בשורת המשימות (0=מוסתר, 1=אייקון, 2=תיבה)' },
        [PSCustomObject]@{ Id='search-bing'; Category='StartSearch'; Path='HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name='DisableSearchBoxSuggestions'; Type='DWord'; Default='__ABSENT__'; MinBuild=0; RequiresAdmin=$false; LabelEn='Disable Bing web search suggestions in Start'; LabelHe='ביטול חיפוש Bing והצעות רשת בהתחל' },
        [PSCustomObject]@{ Id='priv-ad-id'; Category='Privacy'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name='Enabled'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Windows Advertising ID (0=Off)'; LabelHe='מזהה פרסום של Windows (0=כבוי)' },
        [PSCustomObject]@{ Id='start-ads-lock'; Category='StartSearch'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338388Enabled'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Start menu app suggestions (0=Off)'; LabelHe='הצעות אפליקציות בתפריט התחל (0=כבוי)' },
        [PSCustomObject]@{ Id='start-ads-tips'; Category='StartSearch'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338389Enabled'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Windows tips & suggestions (0=Off)'; LabelHe='טיפים והמלצות מערכת (0=כבוי)' },
        [PSCustomObject]@{ Id='start-pane-sug'; Category='StartSearch'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SystemPaneSuggestionsEnabled'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Start pane suggestions (0=Off)'; LabelHe='פרסומות והמלצות בהתחל (0=כבוי)' },
        [PSCustomObject]@{ Id='pol-telemetry'; Category='Privacy'; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name='AllowTelemetry'; Type='DWord'; Default='__ABSENT__'; MinBuild=0; RequiresAdmin=$true; LabelEn='Diagnostic Telemetry Policy (0=Security/Off)'; LabelHe='מדיניות טלמטריה ואבחון (0=מבוטל)' },
        [PSCustomObject]@{ Id='pol-consumer'; Category='Privacy'; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name='DisableWindowsConsumerFeatures'; Type='DWord'; Default='__ABSENT__'; MinBuild=0; RequiresAdmin=$true; LabelEn='Disable Windows Consumer Experience ads'; LabelHe='חסימת הצעות אפליקציות צד-ג של מיקרוסופט' },
        [PSCustomObject]@{ Id='pol-copilot'; Category='Privacy'; Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Type='DWord'; Default='__ABSENT__'; MinBuild=22000; RequiresAdmin=$false; LabelEn='Turn off Windows Copilot policy'; LabelHe='ביטול Windows Copilot דרך מדיניות' },
        # Gaming, Keyboard & Mouse
        [PSCustomObject]@{ Id='game-mode'; Category='Gaming'; Path='HKCU:\Software\Microsoft\GameBar'; Name='AllowAutoGameMode'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Windows Auto Game Mode'; LabelHe='מצב משחק אוטומטי (Game Mode)' },
        [PSCustomObject]@{ Id='game-dvr'; Category='Gaming'; Path='HKCU:\System\GameConfigStore'; Name='GameDVR_Enabled'; Type='DWord'; Default='1'; MinBuild=0; RequiresAdmin=$false; LabelEn='Game DVR background recording (0=Off)'; LabelHe='הקלטת Game DVR ברקע (0=כבוי)' },
        [PSCustomObject]@{ Id='kb-numlock'; Category='KeyboardMouse'; Path='HKCU:\Control Panel\Keyboard'; Name='InitialKeyboardIndicators'; Type='String'; Default='0'; MinBuild=0; RequiresAdmin=$false; LabelEn='NumLock initial state (2=On)'; LabelHe='מצב NumLock ראשוני (2=מופעל)' },
        [PSCustomObject]@{ Id='mouse-sens'; Category='KeyboardMouse'; Path='HKCU:\Control Panel\Mouse'; Name='MouseSensitivity'; Type='String'; Default='10'; MinBuild=0; RequiresAdmin=$false; LabelEn='Mouse pointer speed (1-20, default 10)'; LabelHe='מהירות סמן העכבר (1-20, ברירת מחדל 10)' },
        [PSCustomObject]@{ Id='desktop-autoend'; Category='System'; Path='HKCU:\Control Panel\Desktop'; Name='AutoEndTasks'; Type='String'; Default='0'; MinBuild=0; RequiresAdmin=$false; LabelEn='Auto-end hung apps on shutdown'; LabelHe='סגירה אוטומטית של תוכנות תקועות בכיבוי' }
    )
}

function ConvertTo-PcSnapshotRegValueString {
    param($RawVal, [string]$Type)
    if ($null -eq $RawVal) { return '' }
    if ($Type -eq 'Binary' -and $RawVal -is [byte[]]) {
        return ([System.Convert]::ToBase64String($RawVal))
    }
    return [string]$RawVal
}

function Read-PcSnapshotRegistryValue {
    param([string]$Path, [string]$Name, [string]$Type)
    if (-not (Test-Path -LiteralPath $Path)) {
        return [PSCustomObject]@{ Exists = $false; Value = $null }
    }
    try {
        $item = Get-Item -LiteralPath $Path -ErrorAction Stop
        if ($Name -eq '(Default)') {
            $v = $item.GetValue('')
            if ($null -eq $v) { return [PSCustomObject]@{ Exists = $false; Value = $null } }
            return [PSCustomObject]@{ Exists = $true; Value = (ConvertTo-PcSnapshotRegValueString $v $Type) }
        }
        $names = @($item.GetValueNames())
        if ($names -notcontains $Name) {
            return [PSCustomObject]@{ Exists = $false; Value = $null }
        }
        $v = $item.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        return [PSCustomObject]@{ Exists = $true; Value = (ConvertTo-PcSnapshotRegValueString $v $Type) }
    } catch {
        return [PSCustomObject]@{ Exists = $false; Value = $null }
    }
}

function Export-PcSnapshotScan {
    param(
        [bool]$IncludeRegistry = $true,
        [bool]$ChangedRegistryOnly = $true,
        [bool]$IncludeFeatures = $true,
        [bool]$IncludePersonalization = $true,
        [bool]$EmbedWallpaperBase64 = $true,
        [bool]$IncludeRegional = $true,
        [bool]$IncludeApps = $true,
        [bool]$IncludeWifi = $false,
        [scriptblock]$LogCallback = $null
    )

    $logPath = Join-Path (Get-PcSnapshotLogDir) ("Snapshot-Export-$(Get-Date -Format 'yyyyMMdd-HHmmss').log")
    $osCtx = Get-PcSnapshotOsContext
    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN' -Level 'INFO' -Message "Starting PC Snapshot scan on $($osCtx.ComputerName) ($($osCtx.OsName) build $($osCtx.OsBuild))..." -LogCallback $LogCallback

    $regEntries = [System.Collections.Generic.List[object]]::new()
    $featuresList = [System.Collections.Generic.List[object]]::new()
    $appsList = [System.Collections.Generic.List[object]]::new()
    $skippedList = [System.Collections.Generic.List[object]]::new()
    $warningsList = [System.Collections.Generic.List[string]]::new()

    [void]$warningsList.Add('Snapshot contains system settings, registry configuration, enabled Windows features, and app IDs. Dangerous hardware/security/driver/activation keys are filtered out automatically.')

    # 1. Registry scan (Curated defaults + Safe policy diff)
    if ($IncludeRegistry) {
        $seenReg = @{}
        foreach ($item in (Get-PcSnapshotRegistryCatalog)) {
            $k = "$($item.Path)|$($item.Name)"
            $seenReg[$k] = $true
            $read = Read-PcSnapshotRegistryValue -Path $item.Path -Name $item.Name -Type $item.Type
            if (-not $read.Exists) { continue }
            $isMod = ($item.Default -eq '__ABSENT__') -or ($read.Value -ne [string]$item.Default)
            if ($ChangedRegistryOnly -and -not $isMod -and ($item.Category -ne 'Appearance')) { continue }

            $safe = Test-PcSnapshotRegistrySafety -Path $item.Path -Name $item.Name -Type $item.Type -Value $read.Value -MinBuild $item.MinBuild -RequiresAdmin $item.RequiresAdmin -TargetOsContext $null
            if (-not $safe.Allowed) {
                [void]$skippedList.Add([PSCustomObject]@{ Kind = 'Registry'; Item = "$($item.Path)\$($item.Name)"; ReasonEn = $safe.ReasonEn; ReasonHe = $safe.ReasonHe })
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-SKIP' -Level 'WARN' -Message "Skipped unsafe registry key $($item.Path)\$($item.Name): $($safe.ReasonEn)" -LogCallback $LogCallback
                continue
            }
            [void]$regEntries.Add([PSCustomObject]@{
                Id = $item.Id; Category = $item.Category; Path = $item.Path; Name = $item.Name; Type = $item.Type
                Value = [string]$read.Value; DefaultValue = [string]$item.Default; IsModified = [bool]$isMod
                MinBuild = [int]$item.MinBuild; RequiresAdmin = [bool]$item.RequiresAdmin
                Tier = $safe.Tier; LabelEn = $item.LabelEn; LabelHe = $item.LabelHe
            })
        }

        # Dynamic walk of safe Windows Policy subtrees to catch user/admin custom policies
        foreach ($polRoot in @('HKCU:\Software\Policies\Microsoft\Windows', 'HKLM:\SOFTWARE\Policies\Microsoft\Windows')) {
            if (-not (Test-Path -LiteralPath $polRoot)) { continue }
            $subKeys = @($polRoot) + @(Get-ChildItem -LiteralPath $polRoot -Recurse -ErrorAction SilentlyContinue | Select-Object -ExpandProperty PSPath | ForEach-Object { $_ -replace '^Microsoft\.PowerShell\.Core\\Registry::HKEY_CURRENT_USER', 'HKCU:' -replace '^Microsoft\.PowerShell\.Core\\Registry::HKEY_LOCAL_MACHINE', 'HKLM:' })
            foreach ($sk in $subKeys) {
                try {
                    $regObj = Get-Item -LiteralPath $sk -ErrorAction Stop
                    foreach ($vn in @($regObj.GetValueNames())) {
                        $dispName = if ([string]::IsNullOrEmpty($vn)) { '(Default)' } else { $vn }
                        $keyId = "$sk|$dispName"
                        if ($seenReg.ContainsKey($keyId)) { continue }
                        $seenReg[$keyId] = $true
                        $vk = $regObj.GetValueKind($vn)
                        $typeMap = switch ([string]$vk) {
                            'DWord' { 'DWord' } 'QWord' { 'QWord' } 'ExpandString' { 'ExpandString' } 'Binary' { 'Binary' } default { 'String' }
                        }
                        $valStr = ConvertTo-PcSnapshotRegValueString ($regObj.GetValue($vn, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)) $typeMap
                        $safe = Test-PcSnapshotRegistrySafety -Path $sk -Name $dispName -Type $typeMap -Value $valStr -TargetOsContext $null
                        if (-not $safe.Allowed) {
                            [void]$skippedList.Add([PSCustomObject]@{ Kind = 'PolicyRegistry'; Item = "$sk\$dispName"; ReasonEn = $safe.ReasonEn; ReasonHe = $safe.ReasonHe })
                            Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-SKIP' -Level 'WARN' -Message "Skipped policy $sk\$dispName : $($safe.ReasonEn)" -LogCallback $LogCallback
                            continue
                        }
                        [void]$regEntries.Add([PSCustomObject]@{
                            Id = ('pol-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
                            Category = 'PolicyDiff'; Path = $sk; Name = $dispName; Type = $typeMap
                            Value = $valStr; DefaultValue = '__ABSENT__'; IsModified = $true
                            MinBuild = 0; RequiresAdmin = $sk.StartsWith('HKLM:', [System.StringComparison]::OrdinalIgnoreCase)
                            Tier = $safe.Tier; LabelEn = "Policy: $dispName"; LabelHe = "מדיניות: $dispName"
                        })
                    }
                } catch { }
            }
        }
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-REG' -Level 'INFO' -Message "Captured $($regEntries.Count) safe/review registry settings ($($skippedList.Count) unsafe blocked)." -LogCallback $LogCallback
    }

    # 2. Windows Optional Features (Installed/Enabled)
    if ($IncludeFeatures) {
        try {
            $feats = @(Get-CimInstance -ClassName Win32_OptionalFeature -Filter 'InstallState = 1' -ErrorAction Stop | Sort-Object Name)
            foreach ($f in $feats) {
                $fname = [string]$f.Name
                if (-not $fname) { continue }
                $safeF = Test-PcSnapshotFeatureSafety -FeatureName $fname -TargetOsContext $null
                if (-not $safeF.Allowed) {
                    [void]$skippedList.Add([PSCustomObject]@{ Kind = 'Feature'; Item = $fname; ReasonEn = $safeF.ReasonEn; ReasonHe = $safeF.ReasonHe })
                    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-SKIP' -Level 'WARN' -Message "Flagged unsafe feature '$fname': $($safeF.ReasonEn)" -LogCallback $LogCallback
                    continue
                }
                [void]$featuresList.Add([PSCustomObject]@{
                    Name = $fname; Caption = [string]$f.Caption; Tier = $safeF.Tier
                    ReasonEn = $safeF.ReasonEn; ReasonHe = $safeF.ReasonHe
                })
            }
            Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-FEAT' -Level 'INFO' -Message "Captured $($featuresList.Count) enabled Windows Optional Features." -LogCallback $LogCallback
        } catch {
            Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-FEAT' -Level 'WARN' -Message "Could not enumerate Optional Features: $($_.Exception.Message)" -LogCallback $LogCallback
        }
    }

    # 3. Wallpaper & Personalization
    $personalization = [PSCustomObject]@{
        WallpaperPath   = ''
        WallpaperStyle  = '10'
        TileWallpaper   = '0'
        WallpaperExt    = ''
        WallpaperBase64 = ''
        WallpaperBytes  = 0
        AccentColor     = ''
    }
    if ($IncludePersonalization) {
        try {
            $desk = Get-ItemProperty 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue
            if ($desk) {
                $wp = [string]$desk.WallPaper
                $personalization.WallpaperPath = $wp
                if ($null -ne $desk.WallpaperStyle) { $personalization.WallpaperStyle = [string]$desk.WallpaperStyle }
                if ($null -ne $desk.TileWallpaper) { $personalization.TileWallpaper = [string]$desk.TileWallpaper }
                if ($EmbedWallpaperBase64 -and $wp -and (Test-Path -LiteralPath $wp)) {
                    $fi = Get-Item -LiteralPath $wp -ErrorAction SilentlyContinue
                    if ($fi -and $fi.Length -gt 0 -and $fi.Length -le 6MB) {
                        $bytes = [System.IO.File]::ReadAllBytes($fi.FullName)
                        $personalization.WallpaperBase64 = [System.Convert]::ToBase64String($bytes)
                        $personalization.WallpaperExt = $fi.Extension
                        $personalization.WallpaperBytes = $fi.Length
                        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-WALL' -Level 'INFO' -Message "Embedded desktop wallpaper ($($fi.Name), $([Math]::Round($fi.Length/1KB, 1)) KB)." -LogCallback $LogCallback
                    } elseif ($fi -and $fi.Length -gt 6MB) {
                        [void]$skippedList.Add([PSCustomObject]@{ Kind = 'Wallpaper'; Item = $wp; ReasonEn = 'Wallpaper exceeds 6 MB embed cap; only path recorded.'; ReasonHe = 'קובץ הרקע גדול מ-6MB; נשמר הנתיב בלבד ללא הטמעת התמונה.' })
                        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-WALL' -Level 'WARN' -Message "Wallpaper >6MB; skipped Base64 embedding ($wp)." -LogCallback $LogCallback
                    }
                }
            }
            $dwm = Get-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\DWM' -ErrorAction SilentlyContinue
            if ($dwm -and $null -ne $dwm.AccentColor) { $personalization.AccentColor = [string]$dwm.AccentColor }
        } catch { }
    }

    # 4. Regional, Input Languages, TimeZone & Standard Power Plan
    $regional = [PSCustomObject]@{
        TimeZoneId      = ''
        InputLanguages  = @()
        PowerPlanName   = ''
        PowerPlanGuid   = ''
    }
    if ($IncludeRegional) {
        try { $regional.TimeZoneId = [string](Get-TimeZone -ErrorAction SilentlyContinue).Id } catch { }
        try { $regional.InputLanguages = @((Get-WinUserLanguageList -ErrorAction SilentlyContinue) | ForEach-Object { [string]$_.LanguageTag } | Where-Object { $_ }) } catch { }
        try {
            $pwrOut = (& powercfg.exe /getactivescheme 2>$null) | Out-String
            if ($pwrOut -match 'GUID:\s*([0-9a-fA-F\-]{36})\s*\((.+)\)') {
                $guid = $Matches[1].ToLowerInvariant()
                $pname = $Matches[2].Trim()
                $stdGuids = @('381b4222-f694-41f0-9685-ff5bb260df2e', '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c', 'a1841308-3541-4fab-bc81-f71556f20b4a', 'e9a42b02-d5df-448d-aa00-03f14749eb61')
                if ($stdGuids -contains $guid) {
                    $regional.PowerPlanGuid = $guid; $regional.PowerPlanName = $pname
                } else {
                    [void]$skippedList.Add([PSCustomObject]@{ Kind = 'PowerPlan'; Item = "$pname ($guid)"; ReasonEn = 'Custom OEM power scheme GUID is hardware-specific and not portable.'; ReasonHe = "תכנית חשמל מותאמת יצרן ($pname) היא ייחודית לחומרה ולא תועתק." })
                }
            }
        } catch { }
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-REGIONAL' -Level 'INFO' -Message "Timezone=$($regional.TimeZoneId) | Languages=$($regional.InputLanguages -join ',') | Power=$($regional.PowerPlanName)" -LogCallback $LogCallback
    }

    # 5. Installed Apps via winget export (reliable JSON IDs, no brittle column parsing)
    $officeSummary = ''
    if ($IncludeApps) {
        if (Get-Command Test-OfficeInstalled -ErrorAction SilentlyContinue) {
            try { $oi = Test-OfficeInstalled; if ($oi.Installed) { $officeSummary = [string]$oi.Summary } } catch { }
        }
        $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
        if ($wg) {
            $tmpJson = Join-Path $env:TEMP ("tfx-wg-snap-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.json')
            try {
                & $wg.Source export -o "$tmpJson" --accept-source-agreements 2>&1 | Out-Null
                if (Test-Path -LiteralPath $tmpJson) {
                    $parsed = Get-Content -LiteralPath $tmpJson -Raw -Encoding UTF8 | ConvertFrom-Json
                    foreach ($src in @($parsed.Sources)) {
                        $srcName = if ($src.SourceDetails -and $src.SourceDetails.Name) { [string]$src.SourceDetails.Name } else { 'winget' }
                        foreach ($pkg in @($src.Packages)) {
                            $pkgId = [string]$pkg.PackageIdentifier
                            if (-not $pkgId) { continue }
                            if ($pkgId -match '^ARP\\') {
                                [void]$skippedList.Add([PSCustomObject]@{ Kind = 'App'; Item = $pkgId; ReasonEn = 'Local ARP installer without public winget ID cannot auto-install cleanly.'; ReasonHe = 'תוכנה מקומית ללא מזהה winget ציבורי לא תיכלל בהתקנה האוטומטית.' })
                                continue
                            }
                            [void]$appsList.Add([PSCustomObject]@{ Id = $pkgId; Source = $srcName; Version = [string]$pkg.Version })
                        }
                    }
                }
            } catch {
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-APPS' -Level 'WARN' -Message "winget export notice: $($_.Exception.Message)" -LogCallback $LogCallback
            } finally {
                Remove-Item -LiteralPath $tmpJson -Force -ErrorAction SilentlyContinue
            }
        }
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-APPS' -Level 'INFO' -Message "Captured $($appsList.Count) winget-installable apps." -LogCallback $LogCallback
    }

    # 6. Optional Wi-Fi (explicit opt-in only, with warning)
    $wifiList = [System.Collections.Generic.List[object]]::new()
    if ($IncludeWifi) {
        [void]$warningsList.Add('Wi-Fi passwords ARE included in this XML. Treat this file as sensitive.')
        try {
            $profiles = @(& netsh.exe wlan show profiles 2>$null | Select-String ':\s+(.+)$' | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() })
            foreach ($p in $profiles) {
                $detail = (& netsh.exe wlan show profile name="$p" key=clear 2>$null) | Out-String
                $key = if ($detail -match 'Key Content\s*:\s*(.+)') { $Matches[1].Trim() } else { '' }
                [void]$wifiList.Add([PSCustomObject]@{ Ssid = $p; Key = $key })
            }
            Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN-WIFI' -Level 'WARN' -Message "Included $($wifiList.Count) Wi-Fi profiles (explicit opt-in)." -LogCallback $LogCallback
        } catch { }
    }

    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'SCAN' -Level 'OK' -Message "PC Snapshot scan finished. Log saved to $logPath" -LogCallback $LogCallback

    return [PSCustomObject]@{
        SchemaVersion   = '1.0'
        CapturedAt      = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        SourceMeta      = $osCtx
        OfficeSummary   = $officeSummary
        Warnings        = @($warningsList)
        RegistryEntries = @($regEntries)
        Features        = @($featuresList)
        Personalization = $personalization
        Regional        = $regional
        Applications    = @($appsList)
        WifiProfiles    = @($wifiList)
        SkippedItems    = @($skippedList)
        LogFilePath     = $logPath
    }
}

function Save-PcSnapshotXml {
    param(
        [Parameter(Mandatory)]$Snapshot,
        [Parameter(Mandatory)][string]$Path
    )
    $doc = New-Object System.Xml.XmlDocument
    $decl = $doc.CreateXmlDeclaration('1.0', 'utf-8', $null)
    [void]$doc.AppendChild($decl)
    $root = $doc.CreateElement('TechFlexPcSnapshot')
    $root.SetAttribute('SchemaVersion', [string]$Snapshot.SchemaVersion)
    $root.SetAttribute('CapturedAt', [string]$Snapshot.CapturedAt)
    [void]$doc.AppendChild($root)

    $addEl = {
        param($parent, [string]$tag, [string]$val)
        $el = $doc.CreateElement($tag)
        if ($null -ne $val) { $el.InnerText = [string]$val }
        [void]$parent.AppendChild($el)
        return $el
    }

    $m = $doc.CreateElement('SourceMeta'); [void]$root.AppendChild($m)
    foreach ($prop in @('ComputerName', 'UserName', 'OsName', 'OsBuild', 'OsEdition', 'Architecture')) {
        & $addEl $m $prop ([string]$Snapshot.SourceMeta.$prop) | Out-Null
    }
    if ($Snapshot.OfficeSummary) { & $addEl $m 'OfficeSummary' ([string]$Snapshot.OfficeSummary) | Out-Null }

    $wNode = $doc.CreateElement('Warnings'); [void]$root.AppendChild($wNode)
    foreach ($w in @($Snapshot.Warnings)) { & $addEl $wNode 'Warning' ([string]$w) | Out-Null }

    $pNode = $doc.CreateElement('Personalization'); [void]$root.AppendChild($pNode)
    $p = $Snapshot.Personalization
    if ($p) {
        & $addEl $pNode 'WallpaperPath' ([string]$p.WallpaperPath) | Out-Null
        & $addEl $pNode 'WallpaperStyle' ([string]$p.WallpaperStyle) | Out-Null
        & $addEl $pNode 'TileWallpaper' ([string]$p.TileWallpaper) | Out-Null
        & $addEl $pNode 'WallpaperExt' ([string]$p.WallpaperExt) | Out-Null
        & $addEl $pNode 'AccentColor' ([string]$p.AccentColor) | Out-Null
        & $addEl $pNode 'WallpaperBase64' ([string]$p.WallpaperBase64) | Out-Null
    }

    $rNode = $doc.CreateElement('Regional'); [void]$root.AppendChild($rNode)
    $reg = $Snapshot.Regional
    if ($reg) {
        & $addEl $rNode 'TimeZoneId' ([string]$reg.TimeZoneId) | Out-Null
        & $addEl $rNode 'PowerPlanName' ([string]$reg.PowerPlanName) | Out-Null
        & $addEl $rNode 'PowerPlanGuid' ([string]$reg.PowerPlanGuid) | Out-Null
        $langsNode = $doc.CreateElement('InputLanguages'); [void]$rNode.AppendChild($langsNode)
        foreach ($l in @($reg.InputLanguages)) { & $addEl $langsNode 'Language' ([string]$l) | Out-Null }
    }

    $fNode = $doc.CreateElement('Features'); [void]$root.AppendChild($fNode)
    foreach ($feat in @($Snapshot.Features)) {
        $fe = $doc.CreateElement('Feature')
        $fe.SetAttribute('Name', [string]$feat.Name)
        $fe.SetAttribute('Tier', [string]$feat.Tier)
        $fe.SetAttribute('Caption', [string]$feat.Caption)
        [void]$fNode.AppendChild($fe)
    }

    $regNode = $doc.CreateElement('RegistrySettings'); [void]$root.AppendChild($regNode)
    foreach ($entry in @($Snapshot.RegistryEntries)) {
        $re = $doc.CreateElement('Setting')
        $re.SetAttribute('Id', [string]$entry.Id)
        $re.SetAttribute('Category', [string]$entry.Category)
        $re.SetAttribute('Path', [string]$entry.Path)
        $re.SetAttribute('Name', [string]$entry.Name)
        $re.SetAttribute('Type', [string]$entry.Type)
        $re.SetAttribute('MinBuild', [string]$entry.MinBuild)
        $re.SetAttribute('RequiresAdmin', ([bool]$entry.RequiresAdmin).ToString())
        $re.SetAttribute('Tier', [string]$entry.Tier)
        $re.SetAttribute('LabelEn', [string]$entry.LabelEn)
        $re.SetAttribute('LabelHe', [string]$entry.LabelHe)
        $re.InnerText = [string]$entry.Value
        [void]$regNode.AppendChild($re)
    }

    $aNode = $doc.CreateElement('Applications'); [void]$root.AppendChild($aNode)
    foreach ($app in @($Snapshot.Applications)) {
        $ae = $doc.CreateElement('App')
        $ae.SetAttribute('Id', [string]$app.Id)
        $ae.SetAttribute('Source', [string]$app.Source)
        if ($app.Version) { $ae.SetAttribute('Version', [string]$app.Version) }
        [void]$aNode.AppendChild($ae)
    }

    $wfNode = $doc.CreateElement('WifiProfiles'); [void]$root.AppendChild($wfNode)
    foreach ($wf in @($Snapshot.WifiProfiles)) {
        $we = $doc.CreateElement('Wifi')
        $we.SetAttribute('Ssid', [string]$wf.Ssid)
        $we.InnerText = [string]$wf.Key
        [void]$wfNode.AppendChild($we)
    }

    $skNode = $doc.CreateElement('SkippedDuringScan'); [void]$root.AppendChild($skNode)
    foreach ($sk in @($Snapshot.SkippedItems)) {
        $se = $doc.CreateElement('Skipped')
        $se.SetAttribute('Kind', [string]$sk.Kind)
        $se.SetAttribute('Item', [string]$sk.Item)
        $se.SetAttribute('ReasonEn', [string]$sk.ReasonEn)
        $se.SetAttribute('ReasonHe', [string]$sk.ReasonHe)
        [void]$skNode.AppendChild($se)
    }

    $parentDir = Split-Path -Path $Path -Parent
    if ($parentDir -and -not (Test-Path -LiteralPath $parentDir)) {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
    }
    $settings = New-Object System.Xml.XmlWriterSettings
    $settings.Indent = $true
    $settings.Encoding = [System.Text.UTF8Encoding]::new($true)
    $writer = [System.Xml.XmlWriter]::Create($Path, $settings)
    try { $doc.Save($writer) } finally { $writer.Close() }
    return $Path
}

function Import-PcSnapshotXml {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw "Snapshot XML file not found: $Path" }
    [xml]$doc = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    $root = $doc.SelectSingleNode('/TechFlexPcSnapshot')
    if (-not $root) { throw "Invalid TechFlex PC Snapshot XML format." }

    $mNode = $root.SelectSingleNode('SourceMeta')
    $meta = [PSCustomObject]@{
        ComputerName  = if ($mNode -and $mNode['ComputerName']) { $mNode['ComputerName'].InnerText } else { '' }
        UserName      = if ($mNode -and $mNode['UserName']) { $mNode['UserName'].InnerText } else { '' }
        OsName        = if ($mNode -and $mNode['OsName']) { $mNode['OsName'].InnerText } else { '' }
        OsBuild       = if ($mNode -and $mNode['OsBuild'] -and $mNode['OsBuild'].InnerText) { [int]$mNode['OsBuild'].InnerText } else { 0 }
        OsEdition     = if ($mNode -and $mNode['OsEdition']) { $mNode['OsEdition'].InnerText } else { '' }
        Architecture  = if ($mNode -and $mNode['Architecture']) { $mNode['Architecture'].InnerText } else { '' }
        OfficeSummary = if ($mNode -and $mNode['OfficeSummary']) { $mNode['OfficeSummary'].InnerText } else { '' }
    }

    $pNode = $root.SelectSingleNode('Personalization')
    $pers = [PSCustomObject]@{
        WallpaperPath   = if ($pNode -and $pNode['WallpaperPath']) { $pNode['WallpaperPath'].InnerText } else { '' }
        WallpaperStyle  = if ($pNode -and $pNode['WallpaperStyle']) { $pNode['WallpaperStyle'].InnerText } else { '10' }
        TileWallpaper   = if ($pNode -and $pNode['TileWallpaper']) { $pNode['TileWallpaper'].InnerText } else { '0' }
        WallpaperExt    = if ($pNode -and $pNode['WallpaperExt']) { $pNode['WallpaperExt'].InnerText } else { '' }
        AccentColor     = if ($pNode -and $pNode['AccentColor']) { $pNode['AccentColor'].InnerText } else { '' }
        WallpaperBase64 = if ($pNode -and $pNode['WallpaperBase64']) { $pNode['WallpaperBase64'].InnerText } else { '' }
    }

    $rNode = $root.SelectSingleNode('Regional')
    $regInfo = [PSCustomObject]@{
        TimeZoneId     = if ($rNode -and $rNode['TimeZoneId']) { $rNode['TimeZoneId'].InnerText } else { '' }
        PowerPlanName  = if ($rNode -and $rNode['PowerPlanName']) { $rNode['PowerPlanName'].InnerText } else { '' }
        PowerPlanGuid  = if ($rNode -and $rNode['PowerPlanGuid']) { $rNode['PowerPlanGuid'].InnerText } else { '' }
        InputLanguages = @($root.SelectNodes('Regional/InputLanguages/Language') | ForEach-Object { $_.InnerText } | Where-Object { $_ })
    }

    $features = @($root.SelectNodes('Features/Feature') | ForEach-Object {
        [PSCustomObject]@{ Name = $_.GetAttribute('Name'); Tier = $_.GetAttribute('Tier'); Caption = $_.GetAttribute('Caption') }
    })

    $regEntries = @($root.SelectNodes('RegistrySettings/Setting') | ForEach-Object {
        [PSCustomObject]@{
            Id            = $_.GetAttribute('Id')
            Category      = $_.GetAttribute('Category')
            Path          = $_.GetAttribute('Path')
            Name          = $_.GetAttribute('Name')
            Type          = $_.GetAttribute('Type')
            MinBuild      = $(if ($_.GetAttribute('MinBuild')) { [int]$_.GetAttribute('MinBuild') } else { 0 })
            RequiresAdmin = ($_.GetAttribute('RequiresAdmin') -eq 'True')
            Tier          = $_.GetAttribute('Tier')
            LabelEn       = $_.GetAttribute('LabelEn')
            LabelHe       = $_.GetAttribute('LabelHe')
            Value         = $_.InnerText
        }
    })

    $apps = @($root.SelectNodes('Applications/App') | ForEach-Object {
        [PSCustomObject]@{ Id = $_.GetAttribute('Id'); Source = $_.GetAttribute('Source'); Version = $_.GetAttribute('Version') }
    })

    $wifis = @($root.SelectNodes('WifiProfiles/Wifi') | ForEach-Object {
        [PSCustomObject]@{ Ssid = $_.GetAttribute('Ssid'); Key = $_.InnerText }
    })

    $scanSkipped = @($root.SelectNodes('SkippedDuringScan/Skipped') | ForEach-Object {
        [PSCustomObject]@{ Kind = $_.GetAttribute('Kind'); Item = $_.GetAttribute('Item'); ReasonEn = $_.GetAttribute('ReasonEn'); ReasonHe = $_.GetAttribute('ReasonHe') }
    })

    return [PSCustomObject]@{
        SourcePath      = $Path
        SchemaVersion   = $root.GetAttribute('SchemaVersion')
        CapturedAt      = $root.GetAttribute('CapturedAt')
        SourceMeta      = $meta
        Personalization = $pers
        Regional        = $regInfo
        Features        = $features
        RegistryEntries = $regEntries
        Applications    = $apps
        WifiProfiles    = $wifis
        SkippedDuringScan = $scanSkipped
    }
}

function Invoke-PcSnapshotAudit {
    param(
        [Parameter(Mandatory)]$Snapshot,
        $TargetOsContext = $null,
        $TargetFeaturesMap = $null
    )
    if (-not $TargetOsContext) { $TargetOsContext = Get-PcSnapshotOsContext }
    if ($null -eq $TargetFeaturesMap) {
        $TargetFeaturesMap = @{}
        try {
            foreach ($f in @(Get-CimInstance -ClassName Win32_OptionalFeature -ErrorAction SilentlyContinue)) {
                if ($f.Name) { $TargetFeaturesMap[[string]$f.Name] = [int]$f.InstallState }
            }
        } catch { }
    }

    $applyReg = [System.Collections.Generic.List[object]]::new()
    $applyFeat = [System.Collections.Generic.List[object]]::new()
    $blockedItems = [System.Collections.Generic.List[object]]::new()
    $alreadyMatches = [System.Collections.Generic.List[object]]::new()

    # Re-evaluate EVERY registry entry strictly on the target machine
    foreach ($entry in @($Snapshot.RegistryEntries)) {
        $safety = Test-PcSnapshotRegistrySafety -Path $entry.Path -Name $entry.Name -Type $entry.Type -Value $entry.Value -MinBuild $entry.MinBuild -RequiresAdmin $entry.RequiresAdmin -TargetOsContext $TargetOsContext
        if (-not $safety.Allowed) {
            [void]$blockedItems.Add([PSCustomObject]@{ Kind = 'Registry'; Item = "$($entry.Path)\$($entry.Name) = $($entry.Value)"; ReasonEn = $safety.ReasonEn; ReasonHe = $safety.ReasonHe })
            continue
        }
        $cur = Read-PcSnapshotRegistryValue -Path $entry.Path -Name $entry.Name -Type $entry.Type
        if ($cur.Exists -and $cur.Value -eq [string]$entry.Value) {
            [void]$alreadyMatches.Add([PSCustomObject]@{ Kind = 'Registry'; Item = "$($entry.LabelEn) ($($entry.Name)=$($entry.Value))" })
            continue
        }
        [void]$applyReg.Add([PSCustomObject]@{ Entry = $entry; Tier = $safety.Tier; ReasonEn = $safety.ReasonEn; ReasonHe = $safety.ReasonHe })
    }

    # Re-evaluate EVERY Windows feature on the target machine
    foreach ($feat in @($Snapshot.Features)) {
        $safetyF = Test-PcSnapshotFeatureSafety -FeatureName $feat.Name -TargetOsContext $TargetOsContext -TargetAvailableFeatures $TargetFeaturesMap
        if (-not $safetyF.Allowed) {
            [void]$blockedItems.Add([PSCustomObject]@{ Kind = 'Feature'; Item = $feat.Name; ReasonEn = $safetyF.ReasonEn; ReasonHe = $safetyF.ReasonHe })
            continue
        }
        if ($TargetFeaturesMap.ContainsKey($feat.Name) -and $TargetFeaturesMap[$feat.Name] -eq 1) {
            [void]$alreadyMatches.Add([PSCustomObject]@{ Kind = 'Feature'; Item = $feat.Name })
            continue
        }
        [void]$applyFeat.Add([PSCustomObject]@{ Feature = $feat; Tier = $safetyF.Tier; ReasonEn = $safetyF.ReasonEn; ReasonHe = $safetyF.ReasonHe })
    }

    # Check Power Plan safety
    $powerSafe = $false
    if ($Snapshot.Regional -and $Snapshot.Regional.PowerPlanGuid) {
        $stdGuids = @('381b4222-f694-41f0-9685-ff5bb260df2e', '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c', 'a1841308-3541-4fab-bc81-f71556f20b4a', 'e9a42b02-d5df-448d-aa00-03f14749eb61')
        if ($stdGuids -contains $Snapshot.Regional.PowerPlanGuid.ToLowerInvariant()) {
            $powerSafe = $true
        } else {
            [void]$blockedItems.Add([PSCustomObject]@{ Kind = 'PowerPlan'; Item = $Snapshot.Regional.PowerPlanGuid; ReasonEn = 'Non-standard custom power GUID skipped for safety.'; ReasonHe = 'מזהה תכנית חשמל לא סטנדרטי דולג לבטיחות.' })
        }
    }

    # Check Wallpaper safety (size + image header check if Base64 exists)
    $wallpaperAction = 'None'
    if ($Snapshot.Personalization) {
        if ($Snapshot.Personalization.WallpaperBase64) {
            if ($Snapshot.Personalization.WallpaperBase64.Length -le 9000000) {
                $wallpaperAction = 'RestoreEmbedded'
            } else {
                [void]$blockedItems.Add([PSCustomObject]@{ Kind = 'Wallpaper'; Item = 'Embedded Base64'; ReasonEn = 'Wallpaper payload oversized; skipped cleanly.'; ReasonHe = 'קובץ הרקע ב-XML חורג מהגודל המותר ודולג.' })
            }
        } elseif ($Snapshot.Personalization.WallpaperPath -and (Test-Path -LiteralPath $Snapshot.Personalization.WallpaperPath)) {
            $wallpaperAction = 'RestorePath'
        } elseif ($Snapshot.Personalization.WallpaperPath) {
            [void]$blockedItems.Add([PSCustomObject]@{ Kind = 'Wallpaper'; Item = $Snapshot.Personalization.WallpaperPath; ReasonEn = 'Wallpaper file does not exist on target PC and no image was embedded.'; ReasonHe = 'קובץ הרקע אינו קיים במחשב היעד ולא הוטמע ב-XML.' })
        }
    }

    return [PSCustomObject]@{
        TargetOsContext   = $TargetOsContext
        ApplyRegistry     = @($applyReg)
        ApplyFeatures     = @($applyFeat)
        BlockedItems      = @($blockedItems)
        AlreadyMatches    = @($alreadyMatches)
        PowerSafe         = $powerSafe
        WallpaperAction   = $wallpaperAction
        HasApps           = (@($Snapshot.Applications).Count -gt 0)
        HasLanguages      = ($Snapshot.Regional -and @($Snapshot.Regional.InputLanguages).Count -gt 0)
        HasTimeZone       = ($Snapshot.Regional -and [bool]$Snapshot.Regional.TimeZoneId)
    }
}

function Invoke-PcSnapshotApply {
    param(
        [Parameter(Mandatory)]$Snapshot,
        $Audit = $null,
        [bool]$CreateRestorePoint = $true,
        [bool]$ApplyRegistry = $true,
        [bool]$ApplyFeatures = $true,
        [bool]$ApplyPersonalization = $true,
        [bool]$ApplyRegional = $true,
        [bool]$InstallApps = $true,
        [bool]$DryRun = $false,
        [scriptblock]$LogCallback = $null
    )
    if (-not $Audit) { $Audit = Invoke-PcSnapshotAudit -Snapshot $Snapshot }
    $tsTag = Get-Date -Format 'yyyyMMdd-HHmmss'
    $logDir = Get-PcSnapshotLogDir
    $logPath = Join-Path $logDir "Snapshot-Restore-$tsTag.log"
    $undoPath = Join-Path $logDir "Snapshot-PreChange-Undo-$tsTag.json"

    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'APPLY' -Level 'INFO' -Message "=== Starting TechFlex PC Snapshot Restore (DryRun=$DryRun) ===" -LogCallback $LogCallback
    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'APPLY' -Level 'INFO' -Message "Source: $($Snapshot.SourceMeta.ComputerName) ($($Snapshot.SourceMeta.OsName)) -> Target: $($Audit.TargetOsContext.ComputerName) ($($Audit.TargetOsContext.OsName))" -LogCallback $LogCallback

    # Always log every blocked/unsafe item cleanly first!
    foreach ($blk in @($Audit.BlockedItems)) {
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'BLOCKED-SKIP' -Level 'WARN' -Message "SKIPPED [$($blk.Kind)] $($blk.Item) — $($blk.ReasonEn)" -LogCallback $LogCallback
    }
    foreach ($m in @($Audit.AlreadyMatches)) {
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'MATCH' -Level 'INFO' -Message "Already matches target [$($m.Kind)]: $($m.Item)" -LogCallback $LogCallback
    }

    $appliedCount = 0; $failedCount = 0; $skippedCount = @($Audit.BlockedItems).Count
    $undoRecords = [System.Collections.Generic.List[object]]::new()

    if ($DryRun) {
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'DRYRUN' -Level 'OK' -Message "Dry-run complete: $($Audit.ApplyRegistry.Count) registry, $($Audit.ApplyFeatures.Count) features, $($Snapshot.Applications.Count) apps queued; $skippedCount blocked/skipped." -LogCallback $LogCallback
        return [PSCustomObject]@{ Applied = 0; Failed = 0; Skipped = $skippedCount; LogFilePath = $logPath; UndoFilePath = '' }
    }

    # 1. Optional System Restore Point before touching settings
    if ($CreateRestorePoint -and (Get-Command Invoke-CreateRestorePoint -ErrorAction SilentlyContinue)) {
        Invoke-CreateRestorePoint -Description "TechFlex Snapshot Restore $tsTag" -LogCallback $LogCallback
    }

    # 2. Apply ONLY verified safe/review Registry settings (double-checking safety per key!)
    if ($ApplyRegistry -and @($Audit.ApplyRegistry).Count -gt 0) {
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'REG' -Level 'INFO' -Message "Applying $(@($Audit.ApplyRegistry).Count) verified registry changes..." -LogCallback $LogCallback
        foreach ($item in @($Audit.ApplyRegistry)) {
            $e = $item.Entry
            $recheck = Test-PcSnapshotRegistrySafety -Path $e.Path -Name $e.Name -Type $e.Type -Value $e.Value -MinBuild $e.MinBuild -RequiresAdmin $e.RequiresAdmin -TargetOsContext $Audit.TargetOsContext
            if (-not $recheck.Allowed) {
                $skippedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'REG-SKIP' -Level 'WARN' -Message "Safety recheck skipped $($e.Path)\$($e.Name): $($recheck.ReasonEn)" -LogCallback $LogCallback
                continue
            }
            try {
                $prev = Read-PcSnapshotRegistryValue -Path $e.Path -Name $e.Name -Type $e.Type
                [void]$undoRecords.Add([PSCustomObject]@{ Path = $e.Path; Name = $e.Name; Type = $e.Type; PreviousExists = $prev.Exists; PreviousValue = $prev.Value })
                if (-not (Test-Path -LiteralPath $e.Path)) { New-Item -Path $e.Path -Force | Out-Null }
                $valToSet = switch ($e.Type) {
                    'DWord'  { [int]$e.Value }
                    'QWord'  { [long]$e.Value }
                    'Binary' { [System.Convert]::FromBase64String([string]$e.Value) }
                    default  { [string]$e.Value }
                }
                if ($e.Name -eq '(Default)') {
                    Set-ItemProperty -LiteralPath $e.Path -Name '(Default)' -Value $valToSet -Force -ErrorAction Stop
                } else {
                    Set-ItemProperty -LiteralPath $e.Path -Name $e.Name -Value $valToSet -Type $e.Type -Force -ErrorAction Stop
                }
                $appliedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'REG-OK' -Level 'OK' -Message "Applied $($e.Path)\$($e.Name) = $($e.Value)" -LogCallback $LogCallback
            } catch {
                $failedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'REG-ERR' -Level 'ERR' -Message "Failed registry $($e.Path)\$($e.Name): $($_.Exception.Message)" -LogCallback $LogCallback
            }
        }
    }

    # Save pre-change undo snapshot so user/tech can inspect exact prior registry values
    if ($undoRecords.Count -gt 0) {
        try { [System.IO.File]::WriteAllText($undoPath, ($undoRecords | ConvertTo-Json -Depth 4), [System.Text.UTF8Encoding]::new($true)) } catch { }
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'UNDO' -Level 'INFO' -Message "Saved prior registry state backup to $undoPath" -LogCallback $LogCallback
    }

    # 3. Wallpaper & Personalization
    if ($ApplyPersonalization -and $Audit.WallpaperAction -ne 'None') {
        try {
            $p = $Snapshot.Personalization
            $wpTarget = ''
            if ($Audit.WallpaperAction -eq 'RestoreEmbedded' -and $p.WallpaperBase64) {
                $wpDir = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\Wallpapers'
                if (-not (Test-Path -LiteralPath $wpDir)) { New-Item -ItemType Directory -Path $wpDir -Force | Out-Null }
                $ext = if ($p.WallpaperExt -and $p.WallpaperExt -match '^\.(jpg|jpeg|png|bmp)$') { $p.WallpaperExt } else { '.jpg' }
                $wpTarget = Join-Path $wpDir "restored-wallpaper-$tsTag$ext"
                [System.IO.File]::WriteAllBytes($wpTarget, [System.Convert]::FromBase64String($p.WallpaperBase64))
            } elseif ($Audit.WallpaperAction -eq 'RestorePath') {
                $wpTarget = $p.WallpaperPath
            }
            if ($wpTarget -and (Test-Path -LiteralPath $wpTarget)) {
                Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallpaperStyle' -Value ([string]$p.WallpaperStyle) -Force -ErrorAction SilentlyContinue
                Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'TileWallpaper' -Value ([string]$p.TileWallpaper) -Force -ErrorAction SilentlyContinue
                if (-not ('TfxWallpaperNative' -as [type])) {
                    Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class TfxWallpaperNative { [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni); }' -ErrorAction SilentlyContinue
                }
                [TfxWallpaperNative]::SystemParametersInfo(20, 0, $wpTarget, 3) | Out-Null
                $appliedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'WALLPAPER' -Level 'OK' -Message "Restored desktop wallpaper -> $wpTarget" -LogCallback $LogCallback
            }
        } catch {
            $failedCount++
            Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'WALLPAPER' -Level 'ERR' -Message "Wallpaper error: $($_.Exception.Message)" -LogCallback $LogCallback
        }
    }

    # 4. Regional (Input Languages, TimeZone, Safe Power Plan)
    if ($ApplyRegional -and $Snapshot.Regional) {
        if (@($Snapshot.Regional.InputLanguages).Count -gt 0) {
            try {
                $validTags = @($Snapshot.Regional.InputLanguages | Where-Object { $_ -match '^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$' })
                if ($validTags.Count -gt 0 -and (Get-Command Set-WinUserLanguageList -ErrorAction SilentlyContinue)) {
                    Set-WinUserLanguageList -LanguageList $validTags -Force -ErrorAction Stop
                    $appliedCount++
                    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'LANG' -Level 'OK' -Message "Restored input languages: $($validTags -join ', ')" -LogCallback $LogCallback
                }
            } catch {
                $failedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'LANG' -Level 'WARN' -Message "Language list notice: $($_.Exception.Message)" -LogCallback $LogCallback
            }
        }
        if ($Snapshot.Regional.TimeZoneId) {
            try {
                Set-TimeZone -Id $Snapshot.Regional.TimeZoneId -ErrorAction Stop
                $appliedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'TZ' -Level 'OK' -Message "Set time zone: $($Snapshot.Regional.TimeZoneId)" -LogCallback $LogCallback
            } catch {
                $failedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'TZ' -Level 'WARN' -Message "TimeZone notice: $($_.Exception.Message)" -LogCallback $LogCallback
            }
        }
        if ($Audit.PowerSafe -and $Snapshot.Regional.PowerPlanGuid) {
            try {
                & powercfg.exe /setactive $Snapshot.Regional.PowerPlanGuid 2>&1 | Out-Null
                $appliedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'POWER' -Level 'OK' -Message "Activated power scheme: $($Snapshot.Regional.PowerPlanName)" -LogCallback $LogCallback
            } catch { }
        }
    }

    # 5. Windows Optional Features (safe & compatible only)
    if ($ApplyFeatures -and @($Audit.ApplyFeatures).Count -gt 0) {
        Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'FEATURES' -Level 'INFO' -Message "Enabling $(@($Audit.ApplyFeatures).Count) Windows Optional Features (NoRestart)..." -LogCallback $LogCallback
        foreach ($fi in @($Audit.ApplyFeatures)) {
            $fname = $fi.Feature.Name
            try {
                Enable-WindowsOptionalFeature -Online -FeatureName $fname -All -NoRestart -ErrorAction Stop | Out-Null
                $appliedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'FEAT-OK' -Level 'OK' -Message "Enabled feature: $fname" -LogCallback $LogCallback
            } catch {
                $failedCount++
                Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'FEAT-ERR' -Level 'WARN' -Message "Skipped/failed feature '$fname': $($_.Exception.Message)" -LogCallback $LogCallback
            }
        }
    }

    # 6. Applications via winget
    if ($InstallApps -and @($Snapshot.Applications).Count -gt 0) {
        $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
        if (-not $wg) {
            Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'APPS' -Level 'WARN' -Message "winget.exe is unavailable on target PC; skipped $(@($Snapshot.Applications).Count) apps." -LogCallback $LogCallback
        } else {
            Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'APPS' -Level 'INFO' -Message "Installing $(@($Snapshot.Applications).Count) packages via winget..." -LogCallback $LogCallback
            foreach ($app in @($Snapshot.Applications)) {
                try {
                    if (Get-Command Install-WingetPackage -ErrorAction SilentlyContinue) {
                        Install-WingetPackage -PackageId $app.Id -Name $app.Id -LogCallback $LogCallback
                    } else {
                        & $wg.Source install --id $app.Id --exact --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
                    }
                    $appliedCount++
                    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'APP-OK' -Level 'OK' -Message "Processed package: $($app.Id)" -LogCallback $LogCallback
                } catch {
                    $failedCount++
                    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'APP-ERR' -Level 'WARN' -Message "Failed package $($app.Id): $($_.Exception.Message)" -LogCallback $LogCallback
                }
            }
        }
    }

    # Refresh Explorer shell if UI settings changed
    if ($ApplyRegistry -and $appliedCount -gt 0) {
        try {
            if (-not ('TfxShellNotify' -as [type])) {
                Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class TfxShellNotify { [DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Auto)] public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult); }' -ErrorAction SilentlyContinue
            }
            $res = [UIntPtr]::Zero
            [TfxShellNotify]::SendMessageTimeout([IntPtr]0xffff, 0x001A, [UIntPtr]::Zero, 'ImmersiveColorSet', 2, 1000, [ref]$res) | Out-Null
        } catch { }
    }

    Write-PcSnapshotStructuredLog -LogFilePath $logPath -Stage 'DONE' -Level 'OK' -Message "Restore complete. Applied: $appliedCount | Blocked/Skipped: $skippedCount | Warnings/Errors: $failedCount | Log: $logPath" -LogCallback $LogCallback
    return [PSCustomObject]@{ Applied = $appliedCount; Failed = $failedCount; Skipped = $skippedCount; LogFilePath = $logPath; UndoFilePath = $undoPath }
}

function Show-PcSnapshotExportDialog {
    param([bool]$Hebrew = $false, $OwnerWindow = $null, $Palette = $null, [scriptblock]$LogCallback = $null)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $t = { param([string]$e, [string]$h) if ($Hebrew) { $h } else { $e } }.GetNewClosure()

    $bgWin = if ($Palette -and $Palette.BgPrimary) { $Palette.BgPrimary } else { '#0B1222' }
    $bgSurf = if ($Palette -and $Palette.BgSurface) { $Palette.BgSurface } else { '#111A2E' }
    $bgIn = if ($Palette -and $Palette.BgInput) { $Palette.BgInput } else { '#080E1C' }
    $fgMain = if ($Palette -and $Palette.TextPrimary) { $Palette.TextPrimary } else { '#E6EDF8' }
    $fgMut = if ($Palette -and $Palette.TextMuted) { $Palette.TextMuted } else { '#94A3B8' }
    $bdCol = if ($Palette -and $Palette.BorderBrushSubtle) { $Palette.BorderBrushSubtle } else { '#1E2A44' }
    $warnBg = if ($Palette -and $Palette.AlertWarnBg) { $Palette.AlertWarnBg } else { '#451A03' }
    $warnFg = if ($Palette -and $Palette.AlertWarnFg) { $Palette.AlertWarnFg } else { '#FDE68A' }

    $win = New-Object System.Windows.Window
    $win.Title = & $t 'Scan PC & Export Configuration Snapshot (XML)' 'סריקת מחשב וייצוא קובץ גיבוי הגדרות (XML)'
    $win.Width = 840; $win.Height = 660; $win.WindowStartupLocation = 'CenterOwner'
    $win.Background = $bgWin; $win.Foreground = $fgMain
    if ($OwnerWindow) { try { $win.Owner = $OwnerWindow } catch { } }

    $xaml = @"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Margin="16" FlowDirection="$(if ($Hebrew) { 'RightToLeft' } else { 'LeftToRight' })">
    <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <StackPanel Grid.Row="0" Margin="0,0,0,10">
        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'PC Environment &amp; Settings Snapshot (XML)' 'צילום סביבת מחשב וגיבוי הגדרות ל-XML')))" FontSize="20" FontWeight="Bold" Foreground="$fgMain"/>
        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Scans enabled Windows features, changed settings &amp; registry, wallpaper, languages, and apps to replicate on a new PC.' 'סורק פיצרים מופעלים, שינויי רג''יסטרי והגדרות, רקע שולחן עבודה, שפות ותוכנות כדי לשפוך אותן במחשב חדש.')))" FontSize="12" Foreground="$fgMut" TextWrapping="Wrap" Margin="0,3,0,0"/>
    </StackPanel>
    <Border Grid.Row="1" Background="$warnBg" BorderBrush="#F59E0B" BorderThickness="1.2" CornerRadius="8" Padding="11,9" Margin="0,0,0,12">
        <TextBlock TextWrapping="Wrap" FontSize="12" Foreground="$warnFg" FontWeight="SemiBold" Text="$([System.Security.SecurityElement]::Escape((& $t 'WARNING: This XML captures your Windows configuration, tweaks, installed software list, and desktop wallpaper. Hardware-bound drivers, activation keys, security/SAM/LSA hives, and legacy insecure features (such as SMBv1) are blocked automatically and logged separately.' 'אזהרה: קובץ ה-XML ישמור את הגדרות הווינדוס, שינויי רג''יסטרי, פיצרים, תוכנות ורקע שולחן עבודה. מפתחות מסוכנים (חומרה, דרייברים, אבטחה/SAM/LSA, מפתחות הפעלה) ופיצ''רים בעייתיים (כגון SMBv1) מסוננים החוצה אוטומטית ונרשמים בלוג!')))"/>
    </Border>
    <Border Grid.Row="2" Background="$bgSurf" BorderBrush="$bdCol" BorderThickness="1" CornerRadius="8" Padding="12,10" Margin="0,0,0,10">
        <UniformGrid Columns="2">
            <CheckBox x:Name="ChkExpReg" IsChecked="True" Foreground="$fgMain" Margin="0,3,8,4" Content="$([System.Security.SecurityElement]::Escape((& $t 'Registry tweaks &amp; Windows policies (changed settings)' 'הגדרות ווינדוס ושינויי רג''יסטרי בטוחים')))"/>
            <CheckBox x:Name="ChkExpFeat" IsChecked="True" Foreground="$fgMain" Margin="0,3,0,4" Content="$([System.Security.SecurityElement]::Escape((& $t 'Enabled Windows Optional Features' 'פיצ''רי Windows מופעלים (Optional Features)')))"/>
            <CheckBox x:Name="ChkExpWall" IsChecked="True" Foreground="$fgMain" Margin="0,3,8,4" Content="$([System.Security.SecurityElement]::Escape((& $t 'Embed Desktop Wallpaper (Base64 <= 6MB)' 'הטמעת תמונת רקע שולחן עבודה (עד 6MB)')))"/>
            <CheckBox x:Name="ChkExpRegi" IsChecked="True" Foreground="$fgMain" Margin="0,3,0,4" Content="$([System.Security.SecurityElement]::Escape((& $t 'Keyboard languages, TimeZone &amp; standard Power Plan' 'שפות מקלדת, אזור זמן ותכנית צריכת חשמל')))"/>
            <CheckBox x:Name="ChkExpApps" IsChecked="True" Foreground="$fgMain" Margin="0,3,8,2" Content="$([System.Security.SecurityElement]::Escape((& $t 'Installed Apps list via winget' 'תוכנות מותקנות להתקנה חוזרת (winget)')))"/>
            <CheckBox x:Name="ChkExpWifi" IsChecked="False" Foreground="#EF4444" Margin="0,3,0,2" Content="$([System.Security.SecurityElement]::Escape((& $t 'Include Wi-Fi passwords (sensitive!)' 'כלול סיסמאות Wi-Fi שמורות (קובץ רגיש!)')))"/>
        </UniformGrid>
    </Border>
    <TabControl Grid.Row="3" Background="$bgSurf" BorderBrush="$bdCol">
        <TabControl.Resources>
            <Style TargetType="TabItem">
                <Setter Property="Foreground" Value="$fgMut"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="TabItem">
                            <Border x:Name="Bd" Background="$bgSurf" BorderBrush="$bdCol" BorderThickness="1,1,1,0" CornerRadius="6,6,0,0" Padding="14,7" Margin="0,0,4,0">
                                <ContentPresenter ContentSource="Header" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsSelected" Value="True">
                                    <Setter TargetName="Bd" Property="Background" Value="$bgIn"/>
                                    <Setter TargetName="Bd" Property="BorderBrush" Value="#3B82F6"/>
                                    <Setter Property="Foreground" Value="$fgMain"/>
                                    <Setter Property="FontWeight" Value="SemiBold"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>
        </TabControl.Resources>
        <TabItem Header="$([System.Security.SecurityElement]::Escape((& $t 'Captured (Will Export)' 'יישמר ב-XML (בטוח)')))">
            <ListBox x:Name="LstExpSafe" Background="$bgIn" Foreground="$fgMain" BorderThickness="0" FontSize="12" Padding="6" HorizontalContentAlignment="Stretch"/>
        </TabItem>
        <TabItem Header="$([System.Security.SecurityElement]::Escape((& $t 'Filtered / Blocked (Logged)' 'נחסם / דולג למניעת תקלות')))">
            <ListBox x:Name="LstExpBlocked" Background="$bgIn" Foreground="$warnFg" BorderThickness="0" FontSize="12" Padding="6" HorizontalContentAlignment="Stretch"/>
        </TabItem>
    </TabControl>
    <Grid Grid.Row="4" Margin="0,12,0,0">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <TextBlock x:Name="TxtExpStatus" Grid.Column="0" VerticalAlignment="Center" Foreground="$fgMut" FontSize="12" Text="$([System.Security.SecurityElement]::Escape((& $t 'Click Scan PC Now to preview before saving XML.' 'לחץ סרוק מחשב כעת לתצוגה מקדימה לפני שמירת הקובץ.')))"/>
        <Button x:Name="BtnExpScan" Grid.Column="1" Content="$([System.Security.SecurityElement]::Escape((& $t 'Scan PC Now' 'סרוק מחשב כעת')))" Padding="14,8" Background="#2563EB" Foreground="White" BorderThickness="0" Margin="0,0,8,0"/>
        <Button x:Name="BtnExpSave" Grid.Column="2" Content="$([System.Security.SecurityElement]::Escape((& $t 'Save XML...' 'שמור קובץ XML...')))" Padding="14,8" Background="#16A34A" Foreground="White" BorderThickness="0" IsEnabled="False" Margin="0,0,8,0"/>
        <Button x:Name="BtnExpClose" Grid.Column="3" Content="$([System.Security.SecurityElement]::Escape((& $t 'Close' 'סגור')))" Padding="14,8" Background="#1E293B" Foreground="White" BorderThickness="0"/>
    </Grid>
</Grid>
"@
    $rootEl = [System.Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$xaml)))
    $win.Content = $rootEl
    $c = @{}; foreach ($n in 'ChkExpReg','ChkExpFeat','ChkExpWall','ChkExpRegi','ChkExpApps','ChkExpWifi','LstExpSafe','LstExpBlocked','TxtExpStatus','BtnExpScan','BtnExpSave','BtnExpClose') { $c[$n] = $rootEl.FindName($n) }
    $dlgState = @{ Snapshot = $null; SavedPath = '' }

    $c.BtnExpScan.Add_Click({
        $c.TxtExpStatus.Text = (& $t 'Scanning PC settings, features & apps...' 'סורק הגדרות, פיצ''רים ותוכנות...')
        $snap = Export-PcSnapshotScan `
            -IncludeRegistry ([bool]$c.ChkExpReg.IsChecked) `
            -IncludeFeatures ([bool]$c.ChkExpFeat.IsChecked) `
            -IncludePersonalization $true `
            -EmbedWallpaperBase64 ([bool]$c.ChkExpWall.IsChecked) `
            -IncludeRegional ([bool]$c.ChkExpRegi.IsChecked) `
            -IncludeApps ([bool]$c.ChkExpApps.IsChecked) `
            -IncludeWifi ([bool]$c.ChkExpWifi.IsChecked) `
            -LogCallback $LogCallback
        $dlgState.Snapshot = $snap
        $c.LstExpSafe.Items.Clear(); $c.LstExpBlocked.Items.Clear()
        foreach ($r in $snap.RegistryEntries) {
            $lbl = if ($Hebrew) { $r.LabelHe } else { $r.LabelEn }
            [void]$c.LstExpSafe.Items.Add("$(& $t 'REG' 'רג''יסטרי') ($($r.Tier)): $lbl — $($r.Name) = $($r.Value)")
        }
        foreach ($f in $snap.Features) { [void]$c.LstExpSafe.Items.Add("$(& $t 'FEATURE' 'פיצ''ר') ($($f.Tier)): $($f.Name)") }
        if ($snap.Personalization.WallpaperBase64) { [void]$c.LstExpSafe.Items.Add("$(& $t 'WALLPAPER' 'רקע שולחן עבודה'): $(& $t 'Embedded' 'תמונה מוטמעת') ($([Math]::Round($snap.Personalization.WallpaperBytes/1KB,1)) KB)") }
        if ($snap.Regional.InputLanguages.Count -gt 0) { [void]$c.LstExpSafe.Items.Add("$(& $t 'REGIONAL' 'שפות ואזור זמן'): $($snap.Regional.InputLanguages -join ', ') | TZ: $($snap.Regional.TimeZoneId)") }
        foreach ($a in $snap.Applications) { [void]$c.LstExpSafe.Items.Add("$(& $t 'APP' 'תוכנה'): $($a.Id)") }
        foreach ($s in $snap.SkippedItems) {
            $sr = if ($Hebrew -and $s.ReasonHe) { $s.ReasonHe } else { $s.ReasonEn }
            [void]$c.LstExpBlocked.Items.Add("$($s.Kind): $($s.Item) — $sr")
        }
        $c.TxtExpStatus.Text = (& $t "Scan complete: $($snap.RegistryEntries.Count) reg, $($snap.Features.Count) features, $($snap.Applications.Count) apps | $($snap.SkippedItems.Count) blocked/logged." "סריקה הושלמה: $($snap.RegistryEntries.Count) רג'יסטרי, $($snap.Features.Count) פיצ'רים, $($snap.Applications.Count) תוכנות | $($snap.SkippedItems.Count) נחסמו.")
        $c.BtnExpSave.IsEnabled = $true
    }.GetNewClosure())

    $c.BtnExpSave.Add_Click({
        if (-not $dlgState.Snapshot) { return }
        $sfd = New-Object Microsoft.Win32.SaveFileDialog
        $sfd.Filter = 'TechFlex PC Snapshot XML (*.xml)|*.xml'
        $sfd.DefaultExt = '.xml'
        $sfd.FileName = "TechFlex-Snapshot-$($env:COMPUTERNAME)-$(Get-Date -Format 'yyyyMMdd').xml"
        $repDir = Join-Path $env:USERPROFILE 'Documents\TechFlex-Reports'
        if (-not (Test-Path -LiteralPath $repDir)) { New-Item -ItemType Directory -Path $repDir -Force | Out-Null }
        $sfd.InitialDirectory = $repDir
        if ($sfd.ShowDialog($win)) {
            Save-PcSnapshotXml -Snapshot $dlgState.Snapshot -Path $sfd.FileName | Out-Null
            $dlgState.SavedPath = $sfd.FileName
            [System.Windows.MessageBox]::Show((& $t "Snapshot XML saved successfully:`n$($sfd.FileName)`n`nScan Log:`n$($dlgState.Snapshot.LogFilePath)" "קובץ גיבוי ההגדרות (XML) נשמר בהצלחה:`n$($sfd.FileName)`n`nקובץ לוג מסודר:`n$($dlgState.Snapshot.LogFilePath)"), (& $t 'Snapshot Saved' 'הגיבוי נשמר'), 'OK', 'Information') | Out-Null
        }
    }.GetNewClosure())

    $c.BtnExpClose.Add_Click({ $win.Close() }.GetNewClosure())
    [void]$win.ShowDialog()
    return $dlgState.SavedPath
}

function Show-PcSnapshotImportDialog {
    param([Parameter(Mandatory)][string]$XmlPath, [bool]$Hebrew = $false, $OwnerWindow = $null, $Palette = $null)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $t = { param([string]$e, [string]$h) if ($Hebrew) { $h } else { $e } }.GetNewClosure()

    $bgWin = if ($Palette -and $Palette.BgPrimary) { $Palette.BgPrimary } else { '#0B1222' }
    $bgSurf = if ($Palette -and $Palette.BgSurface) { $Palette.BgSurface } else { '#111A2E' }
    $bgIn = if ($Palette -and $Palette.BgInput) { $Palette.BgInput } else { '#080E1C' }
    $fgMain = if ($Palette -and $Palette.TextPrimary) { $Palette.TextPrimary } else { '#E6EDF8' }
    $fgMut = if ($Palette -and $Palette.TextMuted) { $Palette.TextMuted } else { '#94A3B8' }
    $bdCol = if ($Palette -and $Palette.BorderBrushSubtle) { $Palette.BorderBrushSubtle } else { '#1E2A44' }
    $critBg = if ($Palette -and $Palette.AlertCritBg) { $Palette.AlertCritBg } else { '#450A0A' }
    $critFg = if ($Palette -and $Palette.AlertCritFg) { $Palette.AlertCritFg } else { '#FECACA' }

    $snap = Import-PcSnapshotXml -Path $XmlPath
    $audit = Invoke-PcSnapshotAudit -Snapshot $snap

    $win = New-Object System.Windows.Window
    $win.Title = & $t 'Import & Apply PC Snapshot XML (Pre-Flight Review)' 'ייבוא ושפיכת הגדרות מ-XML — סקירת בטיחות'
    $win.Width = 880; $win.Height = 690; $win.WindowStartupLocation = 'CenterOwner'
    $win.Background = $bgWin; $win.Foreground = $fgMain
    if ($OwnerWindow) { try { $win.Owner = $OwnerWindow } catch { } }

    $xaml = @"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Margin="16" FlowDirection="$(if ($Hebrew) { 'RightToLeft' } else { 'LeftToRight' })">
    <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <StackPanel Grid.Row="0" Margin="0,0,0,8">
        <TextBlock Text="$([System.Security.SecurityElement]::Escape((& $t 'Review &amp; Apply PC Configuration Snapshot' 'בדיקה ושפיכת הגדרות מ-XML למחשב זה')))" FontSize="20" FontWeight="Bold" Foreground="$fgMain"/>
        <TextBlock Text="$([System.Security.SecurityElement]::Escape("$(& $t 'Source' 'מקור'): $($snap.SourceMeta.ComputerName) ($($snap.SourceMeta.OsName))  -->  $(& $t 'Target' 'יעד'): $($audit.TargetOsContext.ComputerName) ($($audit.TargetOsContext.OsName))"))" FontSize="12" Foreground="$fgMut" Margin="0,3,0,0"/>
    </StackPanel>
    <Border Grid.Row="1" Background="$critBg" BorderBrush="#EF4444" BorderThickness="1.3" CornerRadius="8" Padding="11,9" Margin="0,0,0,10">
        <TextBlock TextWrapping="Wrap" FontSize="12" Foreground="$critFg" FontWeight="SemiBold" Text="$([System.Security.SecurityElement]::Escape((& $t 'IMPORTANT WARNING: Applying this XML will modify Windows settings, registry keys, optional features, wallpaper, and installed software on THIS PC. Unsafe hardware/driver/security items and OS-incompatible features have been AUTOMATICALLY BLOCKED below and will be recorded cleanly in the restore log.' 'אזהרה חשובה: פעולה זו תשפוך ותשנה הגדרות ווינדוס, מפתחות רג''יסטרי, פיצ''רים, רקע ותוכנות על מחשב זה! פריטים מסוכנים, תלויי חומרה או שאינם תואמים למערכת נחסמו אוטומטית ולא ישוחזרו, ויתועדו בלוג מסודר.')))"/>
    </Border>
    <Border Grid.Row="2" Background="$bgSurf" BorderBrush="$bdCol" BorderThickness="1" CornerRadius="8" Padding="12,9" Margin="0,0,0,10">
        <UniformGrid Columns="2">
            <CheckBox x:Name="ChkImpRestore" IsChecked="True" Foreground="#16A34A" FontWeight="SemiBold" Margin="0,3,8,4" Content="$([System.Security.SecurityElement]::Escape((& $t 'Create System Restore Point before applying (Recommended)' 'צור נקודת שחזור מערכת לפני השינוי (מומלץ!)')))"/>
            <CheckBox x:Name="ChkImpReg" IsChecked="True" Foreground="$fgMain" Margin="0,3,0,4" Content="$([System.Security.SecurityElement]::Escape((& $t "Apply Registry changes ($($audit.ApplyRegistry.Count))" "החל שינויי רג'יסטרי בטוחים ($($audit.ApplyRegistry.Count))")))"/>
            <CheckBox x:Name="ChkImpFeat" IsChecked="True" Foreground="$fgMain" Margin="0,3,8,4" Content="$([System.Security.SecurityElement]::Escape((& $t "Enable Windows Features ($($audit.ApplyFeatures.Count))" "הפעל פיצ'רי Windows תואמים ($($audit.ApplyFeatures.Count))")))"/>
            <CheckBox x:Name="ChkImpWall" IsChecked="True" Foreground="$fgMain" Margin="0,3,0,4" Content="$([System.Security.SecurityElement]::Escape((& $t "Restore Desktop Wallpaper ($($audit.WallpaperAction))" "שחזר רקע שולחן עבודה ($($audit.WallpaperAction))")))"/>
            <CheckBox x:Name="ChkImpRegi" IsChecked="True" Foreground="$fgMain" Margin="0,3,8,2" Content="$([System.Security.SecurityElement]::Escape((& $t 'Apply Languages, TimeZone &amp; Power Plan' 'החל שפות מקלדת, אזור זמן ותכנית חשמל')))"/>
            <CheckBox x:Name="ChkImpApps" IsChecked="True" Foreground="$fgMain" Margin="0,3,0,2" Content="$([System.Security.SecurityElement]::Escape((& $t "Install Apps via winget ($($snap.Applications.Count))" "התקן תוכנות מהרשימה ($($snap.Applications.Count))")))"/>
        </UniformGrid>
    </Border>
    <TabControl Grid.Row="3" Background="$bgSurf" BorderBrush="$bdCol">
        <TabControl.Resources>
            <Style TargetType="TabItem">
                <Setter Property="Foreground" Value="$fgMut"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="TabItem">
                            <Border x:Name="Bd" Background="$bgSurf" BorderBrush="$bdCol" BorderThickness="1,1,1,0" CornerRadius="6,6,0,0" Padding="14,7" Margin="0,0,4,0">
                                <ContentPresenter ContentSource="Header" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsSelected" Value="True">
                                    <Setter TargetName="Bd" Property="Background" Value="$bgIn"/>
                                    <Setter TargetName="Bd" Property="BorderBrush" Value="#3B82F6"/>
                                    <Setter Property="Foreground" Value="$fgMain"/>
                                    <Setter Property="FontWeight" Value="SemiBold"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>
        </TabControl.Resources>
        <TabItem Header="$([System.Security.SecurityElement]::Escape((& $t "Will Apply / Safe ($($audit.ApplyRegistry.Count + $audit.ApplyFeatures.Count + $snap.Applications.Count))" "יבוצע בשחזור ($($audit.ApplyRegistry.Count + $audit.ApplyFeatures.Count + $snap.Applications.Count))")))">
            <ListBox x:Name="LstImpApply" Background="$bgIn" Foreground="$fgMain" BorderThickness="0" FontSize="12" Padding="6" HorizontalContentAlignment="Stretch"/>
        </TabItem>
        <TabItem Header="$([System.Security.SecurityElement]::Escape((& $t "Blocked / Auto-Skipped ($($audit.BlockedItems.Count))" "נחסם / דולג לבטיחות ($($audit.BlockedItems.Count))")))">
            <ListBox x:Name="LstImpBlocked" Background="$bgIn" Foreground="$critFg" BorderThickness="0" FontSize="12" Padding="6" HorizontalContentAlignment="Stretch"/>
        </TabItem>
    </TabControl>
    <Grid Grid.Row="4" Margin="0,12,0,0">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <TextBlock Grid.Column="0" VerticalAlignment="Center" Foreground="$fgMut" FontSize="12" Text="$([System.Security.SecurityElement]::Escape((& $t "Already matched on this PC: $($audit.AlreadyMatches.Count) | Log will be saved automatically." "תואמים כבר במחשב: $($audit.AlreadyMatches.Count) | לוג מפורט וגיבוי Undo יישמרו אוטומטית.")))"/>
        <Button x:Name="BtnImpCancel" Grid.Column="1" Content="$([System.Security.SecurityElement]::Escape((& $t 'Cancel' 'ביטול')))" Padding="14,8" Background="#1E293B" Foreground="White" BorderThickness="0" Margin="0,0,8,0"/>
        <Button x:Name="BtnImpConfirm" Grid.Column="2" Content="$([System.Security.SecurityElement]::Escape((& $t 'Approve Warning &amp; Pour Settings' 'אשר אזהרה ושפוך הגדרות למחשב')))" Padding="16,8" Background="#DC2626" Foreground="White" FontWeight="SemiBold" BorderThickness="0"/>
    </Grid>
</Grid>
"@
    $rootEl = [System.Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$xaml)))
    $win.Content = $rootEl
    $c = @{}; foreach ($n in 'ChkImpRestore','ChkImpReg','ChkImpFeat','ChkImpWall','ChkImpRegi','ChkImpApps','LstImpApply','LstImpBlocked','BtnImpCancel','BtnImpConfirm') { $c[$n] = $rootEl.FindName($n) }

    foreach ($r in $audit.ApplyRegistry) {
        $lbl = if ($Hebrew) { $r.Entry.LabelHe } else { $r.Entry.LabelEn }
        [void]$c.LstImpApply.Items.Add("$(& $t 'REG' 'רג''יסטרי') ($($r.Tier)): $lbl — $($r.Entry.Name) = $($r.Entry.Value)")
    }
    foreach ($f in $audit.ApplyFeatures) { [void]$c.LstImpApply.Items.Add("$(& $t 'FEATURE' 'פיצ''ר') ($($f.Tier)): $($f.Feature.Name)") }
    if ($audit.WallpaperAction -ne 'None') { [void]$c.LstImpApply.Items.Add("$(& $t 'WALLPAPER' 'רקע שולחן עבודה'): $($audit.WallpaperAction)") }
    if ($audit.HasLanguages -or $audit.HasTimeZone) { [void]$c.LstImpApply.Items.Add("$(& $t 'REGIONAL' 'שפות ואזור זמן'): $($snap.Regional.InputLanguages -join ', ') | TZ: $($snap.Regional.TimeZoneId)") }
    foreach ($a in $snap.Applications) { [void]$c.LstImpApply.Items.Add("$(& $t 'APP' 'תוכנה'): $($a.Id)") }
    foreach ($b in $audit.BlockedItems) {
        $reason = if ($Hebrew -and $b.ReasonHe) { $b.ReasonHe } else { $b.ReasonEn }
        [void]$c.LstImpBlocked.Items.Add("$($b.Kind): $($b.Item) — $reason")
    }

    $resultObj = [PSCustomObject]@{ Confirmed = $false; Snapshot = $snap; Audit = $audit; Options = $null }
    $c.BtnImpConfirm.Add_Click({
        $resultObj.Confirmed = $true
        $resultObj.Options = [PSCustomObject]@{
            CreateRestorePoint   = [bool]$c.ChkImpRestore.IsChecked
            ApplyRegistry        = [bool]$c.ChkImpReg.IsChecked
            ApplyFeatures        = [bool]$c.ChkImpFeat.IsChecked
            ApplyPersonalization = [bool]$c.ChkImpWall.IsChecked
            ApplyRegional        = [bool]$c.ChkImpRegi.IsChecked
            InstallApps          = [bool]$c.ChkImpApps.IsChecked
        }
        $win.Close()
    }.GetNewClosure())
    $c.BtnImpCancel.Add_Click({ $win.Close() }.GetNewClosure())
    [void]$win.ShowDialog()
    return $resultObj
}

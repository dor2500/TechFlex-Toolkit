# drivers.ps1
# Driver Backup/Restore (pnputil / Export-WindowsDriver), Hardware/BIOS/Serial Inventory,
# Windows License check, and Automated Motherboard & Driver Scanner / Downloader / Installer.

function Get-FullHardwareInventory {
    $items = [System.Collections.Generic.List[psobject]]::new()
    try {
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
        $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue
        $board = Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction SilentlyContinue
        $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        $gpus = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue)
        $mems = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction SilentlyContinue)

        if ($cs) {
            $items.Add([PSCustomObject]@{ Category = 'System'; Component = 'Manufacturer / Model'; Value = "$($cs.Manufacturer) $($cs.Model)".Trim() })
        }
        if ($bios) {
            $items.Add([PSCustomObject]@{ Category = 'BIOS'; Component = 'BIOS Version & Serial'; Value = "$($bios.SMBIOSBIOSVersion) | SN: $($bios.SerialNumber)" })
        }
        if ($board) {
            $items.Add([PSCustomObject]@{ Category = 'Motherboard'; Component = 'BaseBoard'; Value = "$($board.Manufacturer) $($board.Product)".Trim() })
        }
        if ($cpu) {
            $items.Add([PSCustomObject]@{ Category = 'CPU'; Component = 'Processor'; Value = "$($cpu.Name.Trim()) ($($cpu.NumberOfCores)C/$($cpu.NumberOfLogicalProcessors)T)" })
        }
        $gpuVramMap = @{}
        try {
            Get-ItemProperty -Path 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue | ForEach-Object {
                if ($_.DriverDesc -and $_.'HardwareInformation.qwMemorySize') {
                    $gpuVramMap[$_.DriverDesc] = [int64]$_.'HardwareInformation.qwMemorySize'
                }
            }
        }
        catch { }
        foreach ($g in $gpus) {
            $rawVram = if ($gpuVramMap.ContainsKey($g.Name)) { $gpuVramMap[$g.Name] } elseif ($g.AdapterRAM) { [int64]$g.AdapterRAM } else { 0 }
            $vram = if ($rawVram -gt 0) { " ($([math]::Round($rawVram / 1MB, 0)) MB)" } else { '' }
            $items.Add([PSCustomObject]@{ Category = 'GPU'; Component = 'Graphics'; Value = "$($g.Name)$vram | Driver: $($g.DriverVersion)" })
        }
        $slotIdx = 1
        foreach ($m in $mems) {
            $capGb = [math]::Round($m.Capacity / 1GB, 0)
            $items.Add([PSCustomObject]@{ Category = 'RAM'; Component = "DIMM #$slotIdx ($($m.DeviceLocator))"; Value = "$capGb GB @ $($m.Speed) MHz ($($m.Manufacturer))" })
            $slotIdx++
        }

        try {
            foreach ($d in @(Get-PhysicalDisk -ErrorAction Stop | Sort-Object DeviceId)) {
                $sizeGb = [math]::Round($d.Size / 1GB, 0)
                $items.Add([PSCustomObject]@{ Category = 'Disk'; Component = "Disk #$($d.DeviceId) ($($d.MediaType), $($d.BusType))"; Value = "$($d.FriendlyName) | $sizeGb GB | Health: $($d.HealthStatus)" })
            }
        }
        catch { }
        try {
            foreach ($n in @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { $_.Status -ne 'Not Present' } | Sort-Object Name)) {
                $items.Add([PSCustomObject]@{ Category = 'Network'; Component = ($n.Name -replace '[\u200E\u200F]', ''); Value = "$($n.InterfaceDescription) | $($n.Status) $(if ($n.Status -eq 'Up') { $n.LinkSpeed }) | Driver: $($n.DriverVersion)" })
            }
        }
        catch { }
        foreach ($pd in @(Get-ProblemDevices)) {
            $items.Add([PSCustomObject]@{ Category = 'Problem'; Component = $pd.Name; Value = "$($pd.Problem) | $($pd.InstanceId)" })
        }

        # A filtered query: listing every SoftwareLicensingProduct takes ~12 s on some PCs.
        $lic = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationId='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($lic) {
            $statusMap = @{ 0 = 'Unlicensed'; 1 = 'Licensed (Activated)'; 2 = 'OOBGrace'; 3 = 'OOTGrace'; 4 = 'NonGenuineGrace'; 5 = 'Notification'; 6 = 'ExtendedGrace' }
            $st = if ($statusMap.ContainsKey([int]$lic.LicenseStatus)) { $statusMap[[int]$lic.LicenseStatus] } else { "Code $($lic.LicenseStatus)" }
            $items.Add([PSCustomObject]@{ Category = 'License'; Component = 'Windows Activation'; Value = "$st (Key ending: $($lic.PartialProductKey))" })
        }

        $oa3 = (Get-CimInstance -ClassName SoftwareLicensingService -ErrorAction SilentlyContinue).OA3xOriginalProductKey
        if ($oa3) {
            $items.Add([PSCustomObject]@{ Category = 'License'; Component = 'UEFI/BIOS Embedded Key'; Value = $oa3 })
        }

        try {
            $bStat = Get-CimInstance -Namespace 'root\wmi' -ClassName BatteryStaticData -ErrorAction SilentlyContinue | Select-Object -First 1
            $bFull = Get-CimInstance -Namespace 'root\wmi' -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($bStat -and $bFull -and $bStat.DesignedCapacity -gt 0) {
                $wearPct = [math]::Round(($bFull.FullChargedCapacity / $bStat.DesignedCapacity) * 100, 1)
                $items.Add([PSCustomObject]@{ Category = 'Battery'; Component = 'Battery Health'; Value = "$wearPct% ($($bFull.FullChargedCapacity) / $($bStat.DesignedCapacity) mWh)" })
            }
        }
        catch { }
    }
    catch { }
    return @($items)
}

function Get-ProblemDevices {
    # Devices Device Manager shows with a yellow/red mark (missing or broken driver), with the reason in plain words.
    $reasons = @{ 1 = 'Not configured'; 3 = 'Driver corrupted or missing'; 10 = 'Cannot start'; 12 = 'Resource conflict'; 14 = 'Needs a restart'; 18 = 'Reinstall the driver'; 19 = 'Registry problem'; 22 = 'Disabled'; 24 = 'Not present / no driver'; 28 = 'Driver not installed'; 31 = 'Driver failed to load'; 32 = 'Driver service disabled'; 37 = 'Driver failed to initialize'; 39 = 'Driver corrupt or missing'; 43 = 'Device reported a failure'; 45 = 'Not connected'; 52 = 'Driver signature cannot be verified' }
    $list = @()
    try {
        $bad = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop)
        foreach ($d in $bad) {
            $code = [int]$d.ConfigManagerErrorCode
            if ($code -in 22, 45) { continue } # disabled on purpose / unplugged: not a driver problem
            $why = if ($reasons.ContainsKey($code)) { $reasons[$code] } else { "Error code $code" }
            $name = if ($d.Name) { $d.Name } else { 'Unknown device' }
            $list += [PSCustomObject]@{ Name = $name; Problem = "$why (code $code)"; Code = $code; InstanceId = $d.PNPDeviceID; Class = $d.PNPClass }
        }
    }
    catch { }
    return @($list)
}

function Invoke-BackupAllDrivers {
    param(
        [Parameter(Mandatory)][string]$DestinationDir,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    if (-not (Test-Path -LiteralPath $DestinationDir)) {
        New-Item -ItemType Directory -Path $DestinationDir -Force | Out-Null
    }

    & $log "Exporting all third-party Windows drivers to $DestinationDir ..." 'INFO'
    try {
        & pnputil.exe /export-driver * "$DestinationDir" 2>&1 | ForEach-Object {
            $t = "$_".Trim()
            if ($t) { & $log "  $t" 'INFO' }
        }
        $code = $LASTEXITCODE
        $count = @(Get-ChildItem -LiteralPath $DestinationDir -Filter '*.inf' -Recurse -ErrorAction SilentlyContinue).Count
        if ($code -eq 0) {
            & $log "Driver backup complete ($count driver .inf packages exported)." 'OK'
        } else {
            & $log "pnputil driver export exited with code $code ($count .inf packages exported)." 'WARN'
        }
    }
    catch {
        & $log "Driver export failed: $($_.Exception.Message)" 'ERR'
    }
}

function Invoke-RestoreDriversFromFolder {
    param(
        [Parameter(Mandatory)][string]$SourceDir,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    if (-not (Test-Path -LiteralPath $SourceDir)) {
        & $log "Driver folder not found: $SourceDir" 'ERR'
        return
    }

    & $log "Installing drivers from $SourceDir ..." 'INFO'
    & pnputil.exe /add-driver "$SourceDir\*.inf" /subdirs /install 2>&1 | ForEach-Object {
        $t = "$_".Trim()
        if ($t) { & $log "  $t" 'INFO' }
    }
    if ($LASTEXITCODE -in 0, 3010) {
        & $log "Driver import/install finished (ExitCode: $LASTEXITCODE)." 'OK'
    } else {
        & $log "pnputil driver install finished with ExitCode: $LASTEXITCODE" 'WARN'
    }
}

# ==============================================================================
# Smart Motherboard & Driver Auto-Scan / Download / Install Engine
# ==============================================================================

function Resolve-BoardVendorName {
    param([string]$RawName)
    $s = "$RawName".Trim()
    if (-not $s -or $s -match '^(Default string|To be filled by O\.E\.M\.|System manufacturer|Not Specified|None|OEM)$') {
        return ''
    }
    if ($s -match 'ASUSTeK|ASUS') { return 'ASUS' }
    if ($s -match 'Micro-Star|MSI\b') { return 'MSI' }
    if ($s -match 'Gigabyte') { return 'Gigabyte' }
    if ($s -match 'ASRock') { return 'ASRock' }
    if ($s -match '\bDell\b') { return 'Dell' }
    if ($s -match 'LENOVO|Lenovo') { return 'Lenovo' }
    if ($s -match 'Hewlett-Packard|\bHP\b') { return 'HP' }
    if ($s -match '\bAcer\b') { return 'Acer' }
    if ($s -match 'Microsoft') { return 'Microsoft' }
    if ($s -match 'Intel') { return 'Intel' }
    if ($s -match '\bAMD\b|Advanced Micro Devices') { return 'AMD' }
    if ($s -match 'Biostar') { return 'Biostar' }
    if ($s -match 'Supermicro') { return 'Supermicro' }
    if ($s -match 'EVGA') { return 'EVGA' }
    if ($s -match 'Razer') { return 'Razer' }
    if ($s -match 'Samsung') { return 'Samsung' }
    if ($s -match 'LG Electronics') { return 'LG' }
    if ($s -match 'Framework') { return 'Framework' }
    if ($s -match 'VMware|QEMU|VirtualBox|innotek|Xen|Parallels') { return 'VirtualMachine' }
    return ($s -replace '\s+(Inc\.?|Corp\.?|Corporation|Co\.?,?\s*Ltd\.?|Technology).*$', '').Trim()
}

function Get-MotherboardSupportUrl {
    param(
        [string]$Vendor,
        [string]$BoardProduct,
        [string]$SystemModel,
        [string]$SerialNumber
    )
    $queryRaw = if ($BoardProduct -and $BoardProduct -notmatch '^(Default string|To be filled|Not Specified|Base Board)') { $BoardProduct } else { $SystemModel }
    $q = [System.Uri]::EscapeDataString("$queryRaw".Trim())
    $sn = "$SerialNumber".Trim()
    if ($sn -match '^(Default string|To be filled|System Serial|None|0+|123456789)$') { $sn = '' }

    switch ($Vendor) {
        'Dell' {
            if ($sn) { return "https://www.dell.com/support/home/en-us/product-support/servicetag/$([System.Uri]::EscapeDataString($sn))/drivers" }
            return 'https://www.dell.com/support/home/en-us'
        }
        'Lenovo' {
            if ($q) { return "https://pcsupport.lenovo.com/us/en/search?query=$q" }
            return 'https://pcsupport.lenovo.com/'
        }
        'HP' { return 'https://support.hp.com/us-en/drivers' }
        'ASUS' {
            if ($q) { return "https://www.asus.com/searchresult?searchType=support&searchKey=$q" }
            return 'https://www.asus.com/support/download-center/'
        }
        'MSI' {
            if ($q) { return "https://www.msi.com/search/$q" }
            return 'https://www.msi.com/support/download'
        }
        'Gigabyte' {
            if ($q) { return "https://www.gigabyte.com/Search?kw=$q" }
            return 'https://www.gigabyte.com/Support'
        }
        'ASRock' {
            if ($q) { return "https://www.asrock.com/support/index.asp?Model=$q" }
            return 'https://www.asrock.com/support/index.asp'
        }
        'Acer' { return 'https://www.acer.com/us-en/support/drivers-and-manuals' }
        'Intel' { return 'https://www.intel.com/content/www/us/en/support/detect.html' }
        'Framework' { return 'https://knowledgebase.frame.work/en_us/categories/bios-and-drivers-rk85S192h' }
        default { return 'https://www.catalog.update.microsoft.com/' }
    }
}

function Get-DriverDeviceCategory {
    param(
        [string]$DeviceClass,
        [string]$DeviceName
    )
    $cls = "$DeviceClass".Trim()
    $name = "$DeviceName".Trim()
    if ($cls -eq 'Display' -or $name -match 'Graphics|Radeon|GeForce|RTX|GTX|Arc\(TM\)|UHD Graphics|Iris|Basic Display') { return 'Display / GPU' }
    if ($cls -eq 'Net' -or $name -match 'Wi-Fi|Wireless|Ethernet|Gigabit|LAN|Network|802\.11|Realtek PCIe.*Family|Intel\(R\) Ethernet|Killer') { return 'Network / Wi-Fi' }
    if ($cls -eq 'Bluetooth' -or $name -match 'Bluetooth') { return 'Bluetooth' }
    if ($cls -in @('MEDIA', 'AudioEndpoint') -or $name -match 'Audio|Sound|Realtek.*Audio|Nahimic|High Definition Audio') { return 'Audio' }
    if ($cls -in @('SCSIAdapter', 'HDC', 'DiskDrive', 'NVMe') -or $name -match 'NVMe|AHCI|RAID|Storage|SATA') { return 'Storage / NVMe' }
    if ($cls -in @('USB', 'Thunderbolt') -or $name -match 'USB|xHCI|Thunderbolt|USB4') { return 'USB / Thunderbolt' }
    if ($cls -in @('Camera', 'Image', 'HIDClass', 'Biometric') -or $name -match 'Camera|Webcam|Fingerprint|Touchpad|I2C HID|ELAN|Synaptics') { return 'Camera / HID' }
    if ($cls -eq 'System' -or $name -match 'Chipset|SMBus|LPC|Management Engine|Serial IO|GPIO|I2C|PCI Express|PSP|Bridge|ACPI|Firmware') { return 'Chipset / System' }
    return 'Other'
}

function Get-DriverHealthClassification {
    param(
        [string]$DeviceName,
        [string]$DeviceClass,
        [int]$ConfigManagerErrorCode = 0,
        [string]$DriverProviderName = '',
        [string]$DriverVersion = '',
        [Nullable[datetime]]$DriverDate = $null,
        [Nullable[bool]]$IsSigned = $true,
        [string]$HardwareId = ''
    )
    if ($ConfigManagerErrorCode -notin @(0, 22, 45)) {
        if ($ConfigManagerErrorCode -eq 28) {
            return [PSCustomObject]@{ Status = 'Missing'; Priority = 1; Reason = 'No driver installed (Code 28)' }
        }
        return [PSCustomObject]@{ Status = 'Problem'; Priority = 1; Reason = "Device error (Code $ConfigManagerErrorCode)" }
    }

    $name = "$DeviceName".Trim()
    $prov = "$DriverProviderName".Trim()
    $cls = "$DeviceClass".Trim()

    if ($name -match 'Microsoft Basic Display Adapter|Microsoft Basic Render Driver') {
        return [PSCustomObject]@{ Status = 'Generic'; Priority = 2; Reason = 'Generic Microsoft display driver (GPU driver needed)' }
    }

    $isVirtualOrSystemHelper = $name -match 'Virtual|WAN Miniport|Loopback|RAS Async|Teredo|IPHTTPS|6to4|Kernel|Redirector|Root Enumerator|Composite Bus|Print Queue|Microsoft Wi-Fi Direct|Microsoft Bluetooth|Bluetooth Device \(RFCOMM|Bluetooth Device \(Personal Area|Remote Desktop|Hyper-V'
    if (-not $isVirtualOrSystemHelper) {
        if ($cls -eq 'MEDIA' -and $prov -eq 'Microsoft' -and $name -match '^High Definition Audio Device$') {
            return [PSCustomObject]@{ Status = 'Generic'; Priority = 2; Reason = 'Generic Windows audio driver (OEM audio driver recommended)' }
        }
        if ($cls -in @('Display', 'Net', 'Bluetooth') -and $prov -eq 'Microsoft' -and $HardwareId -match '^(PCI|USB|BTH)\\') {
            return [PSCustomObject]@{ Status = 'Generic'; Priority = 2; Reason = 'Generic Microsoft inbox driver' }
        }
    }

    if ($IsSigned -eq $false -and $DriverVersion) {
        return [PSCustomObject]@{ Status = 'Unsigned'; Priority = 3; Reason = 'Unsigned driver' }
    }

    # Windows ships inbox/baseline drivers dated 2006-06-21; only flag genuinely old vendor drivers (> 4 years) on key classes.
    if ($DriverDate -and $cls -in @('Display', 'Net', 'MEDIA', 'Bluetooth') -and $prov -and $prov -ne 'Microsoft') {
        if ($DriverDate -lt (Get-Date).AddYears(-4)) {
            return [PSCustomObject]@{ Status = 'Outdated'; Priority = 4; Reason = "Driver older than 4 years ($($DriverDate.ToString('yyyy-MM-dd')))" }
        }
    }

    return [PSCustomObject]@{ Status = 'OK'; Priority = 9; Reason = 'Driver installed' }
}

function Get-InstalledOemUpdateTool {
    param([string]$OemVendor)
    $candidates = @(
        @{ Vendor = 'Dell'; Name = 'Dell Command Update'; WingetId = 'Dell.CommandUpdate.Universal'; Paths = @("${env:ProgramFiles}\Dell\CommandUpdate\dcu-cli.exe", "${env:ProgramFiles(x86)}\Dell\CommandUpdate\dcu-cli.exe") },
        @{ Vendor = 'Lenovo'; Name = 'Lenovo System Update'; WingetId = 'Lenovo.SystemUpdate'; Paths = @("${env:ProgramFiles(x86)}\Lenovo\System Update\tvsu.exe", "${env:ProgramFiles}\Lenovo\System Update\tvsu.exe") },
        @{ Vendor = 'HP'; Name = 'HP Image Assistant'; WingetId = 'HP.ImageAssistant'; Paths = @("${env:SystemDrive}\SWSetup\HPImageAssistant\HPImageAssistant.exe", "${env:ProgramFiles(x86)}\HP\HPIA\HPImageAssistant.exe", "${env:ProgramFiles}\HP\HPIA\HPImageAssistant.exe") }
    )
    foreach ($c in $candidates) {
        $found = @($c.Paths | Where-Object { $_ -and (Test-Path -LiteralPath $_) }) | Select-Object -First 1
        if ($found -or ($OemVendor -and $c.Vendor -eq $OemVendor)) {
            return [PSCustomObject]@{
                Vendor    = $c.Vendor
                ToolName  = $c.Name
                WingetId  = $c.WingetId
                Installed = [bool]$found
                ExePath   = $found
            }
        }
    }
    return $null
}

function ConvertFrom-WingetInstallerYaml {
    param([Parameter(Mandatory)][string]$YamlText)
    $unquote = {
        param([string]$V)
        $t = "$V".Trim()
        if (($t.StartsWith('"') -and $t.EndsWith('"')) -or ($t.StartsWith("'") -and $t.EndsWith("'"))) {
            return $t.Substring(1, $t.Length - 2)
        }
        return $t
    }

    $pkgId = ''
    $pkgVer = ''
    $topType = ''
    $topNestedType = ''
    $topSilent = ''
    $topRelFile = ''
    $section = ''
    $subSection = ''
    $installers = [System.Collections.Generic.List[hashtable]]::new()
    $cur = $null

    foreach ($rawLine in ($YamlText -split '\r?\n')) {
        if ($rawLine -match '^\s*#' -or [string]::IsNullOrWhiteSpace($rawLine)) { continue }

        if ($rawLine -match '^([A-Za-z0-9_]+):\s*(.*)$') {
            $k = $Matches[1]; $v = & $unquote $Matches[2]
            $section = $k; $subSection = ''
            switch ($k) {
                'PackageIdentifier'   { $pkgId = $v }
                'PackageVersion'      { $pkgVer = $v }
                'InstallerType'       { $topType = $v }
                'NestedInstallerType' { $topNestedType = $v }
            }
            continue
        }

        if ($section -eq 'InstallerSwitches' -and $rawLine -match '^\s{2}Silent:\s*(.+)$') {
            $topSilent = & $unquote $Matches[1]
            continue
        }
        if ($section -eq 'NestedInstallerFiles' -and $rawLine -match '^\s*-\s*RelativeFilePath:\s*(.+)$') {
            if (-not $topRelFile) { $topRelFile = & $unquote $Matches[1] }
            continue
        }

        if ($section -eq 'Installers') {
            if ($rawLine -match '^-\s*([A-Za-z0-9_]+):\s*(.*)$') {
                if ($cur) { $installers.Add($cur) }
                $cur = @{ Architecture = ''; InstallerUrl = ''; InstallerSha256 = ''; InstallerType = ''; NestedInstallerType = ''; Silent = ''; RelativeFilePath = '' }
                $subSection = ''
                $k = $Matches[1]; $v = & $unquote $Matches[2]
                if ($cur.ContainsKey($k)) { $cur[$k] = $v }
                continue
            }
            if ($cur) {
                if ($rawLine -match '^\s{2}([A-Za-z0-9_]+):\s*(.*)$') {
                    $k = $Matches[1]; $v = & $unquote $Matches[2]
                    $subSection = $k
                    if ($cur.ContainsKey($k)) { $cur[$k] = $v }
                    continue
                }
                if ($subSection -eq 'InstallerSwitches' -and $rawLine -match '^\s{4}Silent:\s*(.+)$') {
                    $cur['Silent'] = & $unquote $Matches[1]
                }
                elseif ($subSection -eq 'NestedInstallerFiles' -and $rawLine -match '^\s*-\s*RelativeFilePath:\s*(.+)$') {
                    if (-not $cur['RelativeFilePath']) { $cur['RelativeFilePath'] = & $unquote $Matches[1] }
                }
            }
        }
    }
    if ($cur) { $installers.Add($cur) }

    $valid = @($installers | Where-Object { $_['InstallerUrl'] })
    $prefOrder = if ([Environment]::Is64BitOperatingSystem) { @('x64', 'neutral', 'x86') } else { @('x86', 'neutral') }
    $picked = $null
    foreach ($arch in $prefOrder) {
        $picked = $valid | Where-Object { $_['Architecture'] -eq $arch } | Select-Object -First 1
        if ($picked) { break }
    }
    if (-not $picked) { $picked = $valid | Select-Object -First 1 }
    if (-not $picked) { return $null }

    return [PSCustomObject]@{
        PackageIdentifier   = $pkgId
        PackageVersion      = $pkgVer
        Architecture        = $picked['Architecture']
        InstallerUrl        = $picked['InstallerUrl']
        InstallerSha256     = $picked['InstallerSha256']
        InstallerType       = if ($picked['InstallerType']) { $picked['InstallerType'] } else { $topType }
        NestedInstallerType = if ($picked['NestedInstallerType']) { $picked['NestedInstallerType'] } else { $topNestedType }
        SilentSwitch        = if ($picked['Silent']) { $picked['Silent'] } else { $topSilent }
        RelativeFilePath    = if ($picked['RelativeFilePath']) { $picked['RelativeFilePath'] } else { $topRelFile }
    }
}

function Resolve-WingetManifestInstaller {
    param([Parameter(Mandatory)][string]$PackageId)
    if ($PackageId -notmatch '^[A-Za-z0-9][A-Za-z0-9\-\+_]*(\.[A-Za-z0-9][A-Za-z0-9\-\+_]*)+$') { return $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $parts = $PackageId -split '\.'
        $letter = $parts[0].Substring(0, 1).ToLowerInvariant()
        $manifestPath = "$letter/$($parts -join '/')"
        $headers = @{ 'User-Agent' = 'TechFlex-Toolkit' }
        $dirs = Invoke-RestMethod -Uri "https://api.github.com/repos/microsoft/winget-pkgs/contents/manifests/$manifestPath" -Headers $headers -TimeoutSec 12 -ErrorAction Stop
        $verDir = ($dirs | Where-Object { $_.type -eq 'dir' } | Sort-Object {
            try { [version](($_.name -replace '[^0-9.]', '') -replace '^\.|\.$', '') } catch { [version]'0.0' }
        } -Descending | Select-Object -First 1).name
        if (-not $verDir) { return $null }

        $files = Invoke-RestMethod -Uri "https://api.github.com/repos/microsoft/winget-pkgs/contents/manifests/$manifestPath/$verDir" -Headers $headers -TimeoutSec 12 -ErrorAction Stop
        $instFile = $files | Where-Object { $_.name -like '*.installer.yaml' } | Select-Object -First 1
        if (-not $instFile -or -not $instFile.download_url) { return $null }

        $yaml = (Invoke-WebRequest -Uri $instFile.download_url -UseBasicParsing -TimeoutSec 12 -ErrorAction Stop).Content
        return (ConvertFrom-WingetInstallerYaml -YamlText $yaml)
    }
    catch {
        return $null
    }
}

function Install-FromWingetManifest {
    param(
        [Parameter(Mandatory)][string]$PackageId,
        [string]$PortableTargetDir = '',
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log "Bypassing winget: resolving official manifest for $PackageId from microsoft/winget-pkgs..." 'INFO'
    $m = Resolve-WingetManifestInstaller -PackageId $PackageId
    if (-not $m -or -not $m.InstallerUrl) {
        & $log "Could not resolve direct installer manifest for $PackageId." 'WARN'
        return $false
    }

    $workDir = Join-Path $env:TEMP ("TechFlex-Pkg\" + ($PackageId -replace '[^A-Za-z0-9._-]', '_'))
    if (-not (Test-Path -LiteralPath $workDir)) { New-Item -ItemType Directory -Path $workDir -Force | Out-Null }
    $uriPath = ([System.Uri]$m.InstallerUrl).AbsolutePath
    $fileName = [System.IO.Path]::GetFileName($uriPath)
    if (-not $fileName) { $fileName = "$PackageId.bin" }
    $dlFile = Join-Path $workDir $fileName

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        & $log "Downloading $($m.PackageIdentifier) v$($m.PackageVersion) from $($m.InstallerUrl)..." 'INFO'
        $prevProg = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
        try { Invoke-WebRequest -Uri $m.InstallerUrl -OutFile $dlFile -UseBasicParsing -TimeoutSec 180 -ErrorAction Stop }
        finally { $ProgressPreference = $prevProg }

        if ($m.InstallerSha256) {
            $actualHash = (Get-FileHash -LiteralPath $dlFile -Algorithm SHA256).Hash.ToUpperInvariant()
            $expectedHash = $m.InstallerSha256.ToUpperInvariant()
            if ($actualHash -ne $expectedHash) {
                & $log "SHA-256 verification failed for $PackageId (expected $expectedHash, got $actualHash). Aborting install." 'WARN'
                return $false
            }
            & $log "SHA-256 verified ($($expectedHash.Substring(0, 12))...)." 'OK'
        }

        $instType = "$($m.InstallerType)".ToLowerInvariant()
        $exeToRun = $dlFile
        $effectiveType = $instType

        if ($instType -eq 'zip' -or $dlFile -match '\.zip$') {
            $dest = if ($m.NestedInstallerType -eq 'portable' -and $PortableTargetDir) { $PortableTargetDir } else { Join-Path $workDir 'extracted' }
            if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force -ErrorAction SilentlyContinue }
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
            Expand-Archive -LiteralPath $dlFile -DestinationPath $dest -Force
            if ($m.NestedInstallerType -eq 'portable') {
                & $log "$PackageId portable archive extracted to $dest." 'OK'
                return $true
            }
            $effectiveType = "$($m.NestedInstallerType)".ToLowerInvariant()
            $exeToRun = if ($m.RelativeFilePath) {
                $cand = Join-Path $dest ($m.RelativeFilePath -replace '/', '\')
                if (Test-Path -LiteralPath $cand) { $cand } else { $null }
            } else { $null }
            if (-not $exeToRun) {
                $exeToRun = (Get-ChildItem -LiteralPath $dest -Include *.exe, *.msi -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
            }
            if (-not $exeToRun) {
                & $log "No executable found inside extracted archive for $PackageId." 'WARN'
                return $false
            }
        }

        if ($effectiveType -eq 'msi' -or $exeToRun -match '\.msi$') {
            $p = Start-Process -FilePath 'msiexec.exe' -ArgumentList "/i `"$exeToRun`" /qn /norestart" -Wait -PassThru
            $ok = ($p.ExitCode -in @(0, 1641, 3010))
            & $log "$PackageId MSI install finished (ExitCode: $($p.ExitCode))." $(if ($ok) { 'OK' } else { 'WARN' })
            return $ok
        }

        $sw = "$($m.SilentSwitch)".Trim()
        if ($sw) {
            $installLoc = Join-Path $env:SystemDrive ("SWSetup\" + ($PackageId -replace '[^A-Za-z0-9._-]', '_'))
            $sw = $sw -replace '<INSTALLPATH>', $installLoc
        } else {
            $sw = switch ($effectiveType) {
                'inno'     { '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' }
                'nullsoft' { '/S' }
                default    { '/silent' }
            }
        }
        & $log "Running silent installer: $(Split-Path -Leaf $exeToRun) $sw" 'INFO'
        $proc = Start-Process -FilePath $exeToRun -ArgumentList $sw -WorkingDirectory (Split-Path -Parent $exeToRun) -Wait -PassThru
        $ok = ($proc.ExitCode -in @(0, 2, 6, 1168, 1641, 3010))
        & $log "$PackageId install finished (ExitCode: $($proc.ExitCode))." $(if ($ok) { 'OK' } else { 'WARN' })
        return $ok
    }
    catch {
        & $log "Direct manifest install failed for ${PackageId}: $($_.Exception.Message)" 'WARN'
        return $false
    }
}

function Install-TechFlexPackageWithBypass {
    param(
        [Parameter(Mandatory)][string]$PackageId,
        [string]$Source = 'winget',
        [string]$DisplayName = '',
        [string]$PortableTargetDir = '',
        [string]$FallbackWebUrl = '',
        [bool]$OpenWebFallback = $false,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $label = if ($DisplayName) { $DisplayName } else { $PackageId }
    $hasWinget = [bool](Get-Command winget.exe -ErrorAction SilentlyContinue)

    if ($hasWinget) {
        & $log "Installing $label via winget ($PackageId / $Source)..." 'INFO'
        try {
            & winget.exe install --id $PackageId -e --source $Source --silent --accept-package-agreements --accept-source-agreements 2>&1 | ForEach-Object {
                $t = "$_".Trim()
                if ($t -and $t -notmatch '^[\-\|\\/\s]+$') { & $log "  $t" 'INFO' }
            }
            $wgCode = [int]$LASTEXITCODE
            $wgInfo = if (Get-Command Resolve-WinGetExitCode -ErrorAction SilentlyContinue) { Resolve-WinGetExitCode -ExitCode $wgCode } else { $null }
            if ($wgCode -in @(0, -1978335189) -or ($wgInfo -and $wgInfo.TreatAsOk)) {
                & $log "$label installed ($($wgInfo.MessageEn))." 'OK'
                return $true
            }
            $reason = if ($wgInfo) { "$($wgInfo.MessageEn) ($wgCode / $($wgInfo.Hex))" } else { "code $wgCode" }
            & $log "winget: $reason for $label; trying bypass..." 'WARN'
        }
        catch {
            & $log "winget error for ${label}: $($_.Exception.Message); trying bypass..." 'WARN'
        }
    } else {
        & $log "winget.exe is not available on this PC; bypassing winget for $label..." 'INFO'
    }

    if ($Source -eq 'winget') {
        if ($PackageId -eq 'Dell.CommandUpdate.Universal') {
            # Dell Command Update Universal requires .NET Desktop Runtime 8 when installed outside winget.
            Install-FromWingetManifest -PackageId 'Microsoft.DotNet.DesktopRuntime.8' -LogCallback $LogCallback | Out-Null
        }
        if (Install-FromWingetManifest -PackageId $PackageId -PortableTargetDir $PortableTargetDir -LogCallback $LogCallback) {
            return $true
        }
    }

    # Special direct-vendor bypass for NVIDIA App when msstore is unavailable
    if ($PackageId -eq 'XP8CLZL93F5Z4P') {
        $nv = Get-NvidiaOnlineDriverInfo -GpuName 'NVIDIA' -InstalledVersion ''
        if ($nv -and $nv.DownloadUrl) {
            try {
                $nvDir = Join-Path $env:TEMP 'TechFlex-Pkg\NVIDIA'
                if (-not (Test-Path -LiteralPath $nvDir)) { New-Item -ItemType Directory -Path $nvDir -Force | Out-Null }
                $nvExe = Join-Path $nvDir 'NVIDIA-Official-Setup.exe'
                & $log "msstore unavailable; downloading official NVIDIA package ($($nv.LatestVersion)) directly..." 'INFO'
                $prevProg = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
                try { Invoke-WebRequest -Uri $nv.DownloadUrl -OutFile $nvExe -UseBasicParsing -TimeoutSec 240 -ErrorAction Stop }
                finally { $ProgressPreference = $prevProg }
                $nvProc = Start-Process -FilePath $nvExe -ArgumentList '-s -noreboot' -Wait -PassThru
                if ($nvProc.ExitCode -in @(0, 1, 3010)) {
                    & $log "NVIDIA package installed (ExitCode: $($nvProc.ExitCode))." 'OK'
                    return $true
                }
            }
            catch {
                & $log "Direct NVIDIA download failed: $($_.Exception.Message)" 'WARN'
            }
        }
    }

    if ($FallbackWebUrl) {
        & $log "Manual/web installer link for ${label}: $FallbackWebUrl" 'INFO'
        if ($OpenWebFallback) {
            try { Start-Process $FallbackWebUrl } catch { }
        }
    }
    return $false
}

function Get-SdioExecutablePath {
    param([string]$AppRoot = '')
    $roots = @()
    if ($AppRoot) {
        $roots += (Join-Path $AppRoot 'OfflineApps')
        $roots += $AppRoot
    }
    $roots += @(
        (Join-Path $env:ProgramFiles 'Snappy Driver Installer Origin'),
        (Join-Path ${env:ProgramFiles(x86)} 'Snappy Driver Installer Origin'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Snappy Driver Installer Origin'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages')
    )
    foreach ($r in $roots) {
        if (-not $r -or -not (Test-Path -LiteralPath $r)) { continue }
        $exe = Get-ChildItem -LiteralPath $r -Filter 'SDIO*64*.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $exe) {
            $exe = Get-ChildItem -LiteralPath $r -Filter 'SDIO*.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
        }
        if ($exe) { return $exe.FullName }
    }
    return $null
}

function Test-IsLaptopChassis {
    try {
        $enc = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($enc -and $enc.ChassisTypes) {
            foreach ($t in @($enc.ChassisTypes)) {
                if ([int]$t -in @(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32)) { return $true }
            }
        }
    }
    catch { }
    return $false
}

function Test-VendorAppInstalled {
    param(
        [string]$MatchPattern,
        [string[]]$Paths = @()
    )
    foreach ($p in @($Paths)) {
        if ($p -and (Test-Path -LiteralPath $p)) { return $true }
    }
    if ($MatchPattern) {
        try {
            $regPaths = @(
                'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
            )
            foreach ($rp in $regPaths) {
                $hit = Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match $MatchPattern } | Select-Object -First 1
                if ($hit) { return $true }
            }
        }
        catch { }
        try {
            $appx = Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $MatchPattern -or $_.PackageFamilyName -match $MatchPattern } | Select-Object -First 1
            if ($appx) { return $true }
        }
        catch { }
    }
    return $false
}

function Test-IsSupportedSamsungRetailSsd {
    param([string]$DiskDisplay = '')
    if (-not $DiskDisplay) { return $false }
    foreach ($disk in ($DiskDisplay -split '\s*;\s*')) {
        $d = "$disk".Trim()
        if ($d -notmatch 'Samsung') { continue }
        # OEM / enterprise Samsung drives (PM9xx, SM9xx, MZVL/MZAL/MZ7L...) are not supported by Samsung Magician.
        if ($d -match '\b(PM\d{3,4}|SM\d{3,4}|CM\d{3,4}|MZ[A-Z0-9]{3,})\b') { continue }
        if ($d -match '\b(840|850|860|870|950|960|970|980|990|9100|EVO|PRO|QVO|T5|T7|T9)\b') {
            return $true
        }
    }
    return $false
}

function Get-VendorSoftwareDefinitions {
    return @(
        [PSCustomObject]@{ Key = 'DellDCU'; Vendor = 'Dell'; Name = 'Dell Command | Update'; Method = 'winget'; Id = 'Dell.CommandUpdate.Universal'; Source = 'winget'; Url = 'https://www.dell.com/support/home/'; IconUrl = 'https://api.winstall.app/icons/Dell.CommandUpdate.Universal.png'; Reason = 'Official Dell driver & BIOS updater'; ReasonHe = 'כלי עדכון רשמי לדרייברים ו-BIOS של Dell'; MatchPattern = 'Dell Command.*Update'; Paths = @("${env:ProgramFiles}\Dell\CommandUpdate\dcu-cli.exe", "${env:ProgramFiles(x86)}\Dell\CommandUpdate\dcu-cli.exe") },
        [PSCustomObject]@{ Key = 'LenovoSysUpd'; Vendor = 'Lenovo'; Name = 'Lenovo System Update'; Method = 'winget'; Id = 'Lenovo.SystemUpdate'; Source = 'winget'; Url = 'https://pcsupport.lenovo.com/'; IconUrl = 'https://api.winstall.app/icons/Lenovo.SystemUpdate.png'; Reason = 'Official Lenovo driver & BIOS updater'; ReasonHe = 'כלי עדכון רשמי לדרייברים ו-BIOS של Lenovo'; MatchPattern = 'Lenovo System Update'; Paths = @("${env:ProgramFiles(x86)}\Lenovo\System Update\tvsu.exe") },
        [PSCustomObject]@{ Key = 'LenovoVantage'; Vendor = 'Lenovo'; Name = 'Lenovo Vantage'; Method = 'winget'; Id = '9WZDNCRFJ4MV'; Source = 'msstore'; Url = 'https://pcsupport.lenovo.com/'; IconUrl = 'https://www.google.com/s2/favicons?domain=lenovo.com&sz=128'; Reason = 'Lenovo companion & firmware app'; ReasonHe = 'אפליקציית הניהול והקושחה הרשמית של Lenovo'; MatchPattern = 'LenovoVantage|Lenovo Vantage'; Paths = @() },
        [PSCustomObject]@{ Key = 'HpSupport'; Vendor = 'HP'; Name = 'HP Support Assistant'; Method = 'winget'; Id = 'HP.SupportAssistant'; Source = 'winget'; Url = 'https://support.hp.com/us-en/drivers'; IconUrl = 'https://www.google.com/s2/favicons?domain=hp.com&sz=128'; Reason = 'Official HP driver & diagnostics suite'; ReasonHe = 'חבילת התמיכה והדרייברים הרשמית של HP'; MatchPattern = 'HP Support Assistant'; Paths = @("${env:ProgramFiles(x86)}\Hewlett-Packard\HP Support Framework\HPSF.exe") },
        [PSCustomObject]@{ Key = 'HpHpia'; Vendor = 'HP'; Name = 'HP Image Assistant'; Method = 'winget'; Id = 'HP.ImageAssistant'; Source = 'winget'; Url = 'https://ftp.ext.hp.com/pub/caps-softpaq/cmit/HPIA.html'; IconUrl = 'https://www.google.com/s2/favicons?domain=hp.com&sz=128'; Reason = 'HP automated driver/BIOS CLI'; ReasonHe = 'כלי אוטומטי לעדכון דרייברים ו-BIOS של HP'; MatchPattern = 'HP Image Assistant'; Paths = @("${env:SystemDrive}\SWSetup\HPImageAssistant\HPImageAssistant.exe", "${env:ProgramFiles(x86)}\HP\HPIA\HPImageAssistant.exe") },
        [PSCustomObject]@{ Key = 'MyAsus'; Vendor = 'ASUS'; Name = 'MyASUS'; Method = 'winget'; Id = '9N7R5S6B0ZZH'; Source = 'msstore'; Url = 'https://www.asus.com/support/'; IconUrl = 'https://www.google.com/s2/favicons?domain=asus.com&sz=128'; Reason = 'Official ASUS laptop driver & BIOS companion'; ReasonHe = 'אפליקציית הדרייברים וה-BIOS הרשמית למחשבים ניידים של ASUS'; MatchPattern = 'MyASUS|ASUS.*SystemControlInterface'; Paths = @() },
        [PSCustomObject]@{ Key = 'AsusArmoury'; Vendor = 'ASUS'; Name = 'ASUS Armoury Crate'; Method = 'winget'; Id = 'Asus.ArmouryCrate'; Source = 'winget'; Url = 'https://www.asus.com/support/'; IconUrl = 'https://api.winstall.app/icons/Asus.ArmouryCrate.png'; Reason = 'Official ASUS motherboard drivers & utility'; ReasonHe = 'תוכנת הדרייברים והשליטה הרשמית ללוחות אם של ASUS'; MatchPattern = 'Armoury Crate'; Paths = @("${env:ProgramFiles}\ASUS\ARMOURY CRATE\ArmouryCrate.exe") },
        [PSCustomObject]@{ Key = 'MsiCenter'; Vendor = 'MSI'; Name = 'MSI Center'; Method = 'winget'; Id = 'MSI.MSICenter'; Source = 'winget'; Url = 'https://www.msi.com/support'; IconUrl = 'https://www.google.com/s2/favicons?domain=msi.com&sz=128'; Reason = 'Official MSI motherboard & driver center'; ReasonHe = 'מרכז הדרייברים וה-BIOS הרשמי של MSI'; MatchPattern = 'MSI Center'; Paths = @("${env:ProgramFiles(x86)}\MSI\MSI Center\MSI Center.exe", "${env:ProgramFiles}\MSI\MSI Center\MSI Center.exe") },
        [PSCustomObject]@{ Key = 'AcerCare'; Vendor = 'Acer'; Name = 'Acer Care Center S'; Method = 'winget'; Id = '9P8BB54NQNQ4'; Source = 'msstore'; Url = 'https://www.acer.com/us-en/support'; IconUrl = 'https://www.google.com/s2/favicons?domain=acer.com&sz=128'; Reason = 'Official Acer driver & system companion'; ReasonHe = 'אפליקציית הדרייברים והתחזוקה הרשמית של Acer'; MatchPattern = 'AcerCareCenter|Acer Care Center'; Paths = @() },
        [PSCustomObject]@{ Key = 'GigabyteGcc'; Vendor = 'Gigabyte'; Name = 'GIGABYTE Control Center (GCC)'; Method = 'web'; Id = ''; Source = 'web'; Url = 'https://www.gigabyte.com/Consumer/Software/GIGABYTE-Control-Center'; IconUrl = 'https://icons.duckduckgo.com/ip3/www.gigabyte.com.ico'; Reason = 'Official Gigabyte motherboard driver & BIOS suite (web download)'; ReasonHe = 'מרכז הדרייברים וה-BIOS הרשמי של Gigabyte (הורדה מהאתר)'; MatchPattern = 'GIGABYTE Control Center'; Paths = @("${env:ProgramFiles}\GIGABYTE\Control Center\GCC.exe", "${env:ProgramFiles(x86)}\GIGABYTE\Control Center\GCC.exe") },
        [PSCustomObject]@{ Key = 'IntelDsa'; Vendor = 'Intel'; Name = 'Intel Driver & Support Assistant'; Method = 'winget'; Id = 'Intel.IntelDriverAndSupportAssistant'; Source = 'winget'; Url = 'https://www.intel.com/content/www/us/en/support/detect.html'; IconUrl = 'https://www.google.com/s2/favicons?domain=intel.com&sz=128'; Reason = 'Official Intel chipset, Wi-Fi, Bluetooth & iGPU updater'; ReasonHe = 'כלי העדכון הרשמי של Intel לציפסט, Wi-Fi, Bluetooth וכרטיס מסך מובנה'; MatchPattern = 'Intel.*Driver.*Support Assistant'; Paths = @("${env:ProgramFiles(x86)}\Intel\Driver and Support Assistant\DSAService.exe", "${env:ProgramFiles}\Intel\Driver and Support Assistant\DSAService.exe") },
        [PSCustomObject]@{ Key = 'NvidiaApp'; Vendor = 'NVIDIA'; Name = 'NVIDIA App'; Method = 'winget'; Id = 'XP8CLZL93F5Z4P'; Source = 'msstore'; Url = 'https://www.nvidia.com/en-us/software/nvidia-app/'; IconUrl = 'https://www.google.com/s2/favicons?domain=nvidia.com&sz=128'; Reason = 'Official NVIDIA GPU driver & control app'; ReasonHe = 'אפליקציית הדרייברים והבקרה הרשמית של NVIDIA'; MatchPattern = 'NVIDIA App|NVIDIA GeForce Experience|NVIDIACorp\.NVIDIAControlPanel'; Paths = @("${env:ProgramFiles}\NVIDIA Corporation\NVIDIA App\CEF\NVIDIA App.exe") },
        [PSCustomObject]@{ Key = 'AmdAdrenalin'; Vendor = 'AMD'; Name = 'AMD Software: Adrenalin / Auto-Detect'; Method = 'web'; Id = ''; Source = 'web'; Url = 'https://www.amd.com/en/support/download/drivers.html'; IconUrl = 'https://www.google.com/s2/favicons?domain=amd.com&sz=128'; Reason = 'Official AMD Radeon GPU & Ryzen chipset auto-detector (web download)'; ReasonHe = 'זיהוי והתקנת דרייברים רשמי של AMD Radeon וציפסט (הורדה מהאתר)'; MatchPattern = 'AMD Software|Radeon Software|AMD Chipset Software'; Paths = @("${env:ProgramFiles}\AMD\CNext\CNext\RadeonSoftware.exe") },
        [PSCustomObject]@{ Key = 'SamsungMagician'; Vendor = 'Samsung'; Name = 'Samsung Magician'; Method = 'winget'; Id = 'XPDDT99J9GKB5C'; Source = 'msstore'; Url = 'https://semiconductor.samsung.com/consumer-storage/magician/'; IconUrl = 'https://www.google.com/s2/favicons?domain=samsung.com&sz=128'; Reason = 'Official Samsung NVMe/SSD firmware & health tool'; ReasonHe = 'כלי הניהול ועדכוני הקושחה הרשמי לכונני Samsung SSD'; MatchPattern = 'Samsung Magician|SamsungElectronics\.SamsungMagician'; Paths = @("${env:ProgramFiles(x86)}\Samsung\Samsung Magician\SamsungMagician.exe") }
    )
}

function Get-RecommendedVendorKeys {
    param(
        [string]$OemVendor,
        [string]$CpuVendor,
        [string]$GpuDisplay,
        [string]$NetDisplay,
        [string]$DiskDisplay = '',
        [string]$BoardProduct = '',
        [bool]$IsLaptop = $false
    )
    if ($OemVendor -eq 'VirtualMachine') { return @() }
    $keys = [System.Collections.Generic.List[string]]::new()
    switch ($OemVendor) {
        'Dell'     { $keys.Add('DellDCU') }
        'Lenovo'   { $keys.Add('LenovoSysUpd'); $keys.Add('LenovoVantage') }
        'HP'       { $keys.Add('HpSupport'); $keys.Add('HpHpia') }
        'ASUS'     { if ($IsLaptop) { $keys.Add('MyAsus') } elseif ($BoardProduct -notmatch '\b(WS|Server|KGPE|KCMA|Z10|P10S|P11C|P12R)\b') { $keys.Add('AsusArmoury') } }
        'MSI'      { $keys.Add('MsiCenter') }
        'Acer'     { $keys.Add('AcerCare') }
        'Gigabyte' { $keys.Add('GigabyteGcc') }
    }
    if ($OemVendor -notin @('Dell', 'Lenovo', 'HP') -and ($CpuVendor -eq 'Intel' -or $GpuDisplay -match 'Intel' -or $NetDisplay -match 'Intel')) {
        $keys.Add('IntelDsa')
    }
    if ($GpuDisplay -match 'NVIDIA' -and $GpuDisplay -match 'GeForce|RTX|GTX|Quadro|TITAN') {
        $keys.Add('NvidiaApp')
    }
    if ($GpuDisplay -match 'AMD|Radeon') {
        $keys.Add('AmdAdrenalin')
    }
    if (Test-IsSupportedSamsungRetailSsd -DiskDisplay $DiskDisplay) {
        $keys.Add('SamsungMagician')
    }
    return @($keys)
}

function Get-AllVendorSoftwareCatalog {
    param(
        [string]$OemVendor = '',
        [string]$CpuVendor = '',
        [string]$GpuDisplay = '',
        [string]$NetDisplay = '',
        [string]$DiskDisplay = '',
        [string]$BoardProduct = '',
        [bool]$IsLaptop = $false,
        [switch]$SkipInstalledCheck
    )
    $recKeys = @(Get-RecommendedVendorKeys -OemVendor $OemVendor -CpuVendor $CpuVendor -GpuDisplay $GpuDisplay -NetDisplay $NetDisplay -DiskDisplay $DiskDisplay -BoardProduct $BoardProduct -IsLaptop $IsLaptop)
    $out = foreach ($def in @(Get-VendorSoftwareDefinitions)) {
        $installed = if ($SkipInstalledCheck) { $false } else { Test-VendorAppInstalled -MatchPattern $def.MatchPattern -Paths $def.Paths }
        [PSCustomObject]@{
            Key         = $def.Key
            Vendor      = $def.Vendor
            Name        = $def.Name
            Method      = $def.Method
            Id          = $def.Id
            Source      = $def.Source
            Url         = $def.Url
            IconUrl     = $def.IconUrl
            Reason      = $def.Reason
            ReasonHe    = $def.ReasonHe
            Installed   = $installed
            Recommended = ($recKeys -contains $def.Key)
        }
    }
    return @($out)
}

function Get-RecommendedVendorSoftware {
    param(
        [string]$OemVendor,
        [string]$CpuVendor,
        [string]$GpuDisplay,
        [string]$NetDisplay,
        [string]$DiskDisplay = '',
        [string]$BoardProduct = '',
        [bool]$IsLaptop = $false,
        [switch]$SkipInstalledCheck
    )
    if ($OemVendor -eq 'VirtualMachine') { return @() }
    return @(Get-AllVendorSoftwareCatalog -OemVendor $OemVendor -CpuVendor $CpuVendor -GpuDisplay $GpuDisplay -NetDisplay $NetDisplay -DiskDisplay $DiskDisplay -BoardProduct $BoardProduct -IsLaptop $IsLaptop -SkipInstalledCheck:$SkipInstalledCheck | Where-Object { $_.Recommended })
}

function Install-RecommendedVendorSoftware {
    param(
        [psobject[]]$VendorSoftware = @(),
        [bool]$OpenWebInstallers = $false,
        [switch]$ForceOffline,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    if (-not $VendorSoftware -or $VendorSoftware.Count -eq 0) { return @() }

    $results = [System.Collections.Generic.List[psobject]]::new()

    foreach ($app in $VendorSoftware) {
        if ($app.Installed) {
            & $log "Vendor app already installed: $($app.Name) ($($app.Vendor))" 'OK'
            $results.Add([PSCustomObject]@{ Name = $app.Name; Status = 'AlreadyInstalled' })
            continue
        }
        if ($ForceOffline) {
            & $log "Offline mode: skipping vendor app install for $($app.Name)." 'WARN'
            $results.Add([PSCustomObject]@{ Name = $app.Name; Status = 'SkippedOffline' })
            continue
        }
        if ($app.Method -eq 'winget' -and $app.Id) {
            $ok = Install-TechFlexPackageWithBypass -PackageId $app.Id -Source $app.Source -DisplayName $app.Name -FallbackWebUrl $app.Url -OpenWebFallback:$OpenWebInstallers -LogCallback $LogCallback
            $results.Add([PSCustomObject]@{ Name = $app.Name; Status = $(if ($ok) { 'Installed' } else { 'Fallback' }) })
        }
        elseif ($app.Method -eq 'web' -and $app.Url) {
            & $log "Manufacturer software available via official installer ($($app.Name)): $($app.Url)" 'INFO'
            if ($OpenWebInstallers) {
                try { Start-Process $app.Url } catch { }
            }
            $results.Add([PSCustomObject]@{ Name = $app.Name; Status = 'WebLink' })
        }
    }
    return @($results)
}

function Get-MotherboardAndSystemProfile {
    param([switch]$Fast)
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
    $board = Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction SilentlyContinue
    $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue
    $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $gpus = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue)
    $nics = if ($Fast) { @() } else { @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -ne 'Not Present' }) }

    $sysVendor = Resolve-BoardVendorName $cs.Manufacturer
    $boardVendor = Resolve-BoardVendorName $board.Manufacturer
    $oemVendor = if ($sysVendor -in @('Dell', 'Lenovo', 'HP', 'Acer', 'Microsoft', 'Framework')) { $sysVendor }
                 elseif ($boardVendor) { $boardVendor }
                 elseif ($sysVendor) { $sysVendor }
                 else { 'Other' }

    $boardProd = "$($board.Product)".Trim()
    if ($boardProd -match '^(Default string|To be filled by O\.E\.M\.|Not Specified)$') { $boardProd = '' }
    $sysModel = "$($cs.Model)".Trim()
    if ($sysModel -match '^(Default string|To be filled by O\.E\.M\.|System Product Name|Not Specified)$') { $sysModel = '' }

    $boardDisplay = if ($boardVendor -and $boardProd) {
        if ($boardProd -like "$boardVendor*") { $boardProd } else { "$boardVendor $boardProd" }
    } elseif ($sysVendor -and $sysModel) {
        if ($sysModel -like "$sysVendor*") { $sysModel } else { "$sysVendor $sysModel" }
    } elseif ($boardProd) { $boardProd } elseif ($sysModel) { $sysModel } else { 'Unknown Motherboard' }

    $cpuName = if ($cpu -and $cpu.Name) { ($cpu.Name -replace '\s+', ' ').Trim() } else { 'Unknown CPU' }
    $cpuVendor = if ($cpuName -match 'AMD|Ryzen|EPYC|Athlon') { 'AMD' } elseif ($cpuName -match 'Intel|Core|Xeon|Pentium|Celeron') { 'Intel' } elseif ($cpuName -match 'Snapdragon|Qualcomm') { 'Qualcomm' } else { 'Other' }

    $chipsetHits = if ($Fast) { @() } else {
        @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='System'" -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match 'Chipset|SMBus|LPC|Management Engine|Serial IO|AMD PSP|AMD GPIO|Host Bridge|PCI Express Root' } |
            Select-Object -ExpandProperty Name -Unique | Select-Object -First 4)
    }

    $gpuDisplay = @($gpus | ForEach-Object { "$($_.Name) (v$($_.DriverVersion))" }) -join '; '
    if (-not $gpuDisplay) { $gpuDisplay = 'No GPU detected' }
    $netDisplay = @($nics | ForEach-Object { "$($_.InterfaceDescription)" }) -join '; '
    if (-not $netDisplay) { $netDisplay = 'No physical NIC' }

    $biosDateStr = if ($bios -and $bios.ReleaseDate) {
        try { ([datetime]$bios.ReleaseDate).ToString('yyyy-MM-dd') } catch { "$($bios.ReleaseDate)" }
    } else { '' }
    $biosDisplay = if ($bios) { "$($bios.SMBIOSBIOSVersion)$(if ($biosDateStr) { " ($biosDateStr)" })" } else { 'Unknown BIOS' }

    $oemTool = if ($Fast) { $null } else { Get-InstalledOemUpdateTool -OemVendor $oemVendor }
    $supportUrl = if ($Fast) { '' } else { Get-MotherboardSupportUrl -Vendor $oemVendor -BoardProduct $boardProd -SystemModel $sysModel -SerialNumber $bios.SerialNumber }
    $isLaptop = Test-IsLaptopChassis
    $diskNames = @()
    if (-not $Fast) {
        try { $diskNames = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FriendlyName) } catch { }
    }
    $diskDisplay = $diskNames -join '; '
    $vendorApps = if ($Fast) { @() } else { @(Get-RecommendedVendorSoftware -OemVendor $oemVendor -CpuVendor $cpuVendor -GpuDisplay $gpuDisplay -NetDisplay $netDisplay -DiskDisplay $diskDisplay -BoardProduct $boardProd -IsLaptop $isLaptop) }

    return [PSCustomObject]@{
        OemVendor          = $oemVendor
        IsLaptop           = $isLaptop
        SystemManufacturer = "$($cs.Manufacturer)".Trim()
        SystemModel        = $sysModel
        SystemFamily       = "$($cs.SystemFamily)".Trim()
        BoardManufacturer  = "$($board.Manufacturer)".Trim()
        BoardProduct       = $boardProd
        BoardVersion       = "$($board.Version)".Trim()
        BoardDisplay       = $boardDisplay
        BiosVersion        = "$($bios.SMBIOSBIOSVersion)".Trim()
        BiosDate           = $biosDateStr
        BiosSerial         = "$($bios.SerialNumber)".Trim()
        BiosDisplay        = $biosDisplay
        FirmwareType       = "$($env:firmware_type)".Trim()
        CpuName            = $cpuName
        CpuVendor          = $cpuVendor
        ChipsetDevices     = $chipsetHits
        GpuDisplay         = $gpuDisplay
        NetDisplay         = $netDisplay
        DiskDisplay        = $diskDisplay
        OemTool            = $oemTool
        VendorSoftware     = $vendorApps
        SupportUrl         = $supportUrl
    }
}

function Get-InstalledDriverAudit {
    $signedMap = @{}
    try {
        foreach ($sd in @(Get-CimInstance -ClassName Win32_PnPSignedDriver -ErrorAction Stop)) {
            if ($sd.DeviceID -and -not $signedMap.ContainsKey($sd.DeviceID)) {
                $signedMap[$sd.DeviceID] = $sd
            }
        }
    }
    catch { }

    $pnpEntities = @()
    try {
        $pnpEntities = @(Get-CimInstance -ClassName Win32_PnPEntity -ErrorAction Stop)
    }
    catch { }

    $keyClasses = @('Display', 'Net', 'MEDIA', 'Bluetooth', 'SCSIAdapter', 'HDC', 'USB', 'Camera', 'Image', 'System', 'HIDClass', 'Biometric', 'Ports', 'Printer', 'Unknown')
    $audit = [System.Collections.Generic.List[psobject]]::new()
    $seenKeys = [System.Collections.Generic.HashSet[string]]::new()

    foreach ($dev in $pnpEntities) {
        $id = "$($dev.PNPDeviceID)"
        if (-not $id) { continue }
        $errCode = [int]$dev.ConfigManagerErrorCode
        $cls = "$($dev.PNPClass)"
        $name = if ($dev.Name) { "$($dev.Name)".Trim() } else { 'Unknown Device' }

        # Skip disabled/unplugged devices and noisy root/software devices unless they have an error
        if ($errCode -in @(22, 45)) { continue }
        if ($errCode -eq 0) {
            if ($cls -notin $keyClasses) { continue }
            if ($id -notmatch '^(PCI|USB|HDAUDIO|ACPI|BTH|HID|SCSI|NVME|DISPLAY|SWD\\MMDEVAPI)') { continue }
            if ($cls -eq 'System' -and $name -notmatch 'Chipset|SMBus|LPC|Management Engine|Serial IO|PSP|GPIO|I2C|Thunderbolt|USB4|ACPI') { continue }
            if ($cls -eq 'HIDClass' -and $name -notmatch 'Touch|Pen|I2C|Precision|ELAN|Synaptics') { continue }
        }

        $sd = if ($signedMap.ContainsKey($id)) { $signedMap[$id] } else { $null }
        $prov = if ($sd -and $sd.DriverProviderName) { "$($sd.DriverProviderName)".Trim() } else { '' }
        $ver = if ($sd -and $sd.DriverVersion) { "$($sd.DriverVersion)".Trim() } else { '' }
        $dt = $null
        if ($sd -and $sd.DriverDate) {
            try { $dt = [datetime]$sd.DriverDate } catch { $dt = $null }
        }
        $signed = if ($sd -and $null -ne $sd.IsSigned) { [bool]$sd.IsSigned } else { $true }
        $hwId = if ($dev.HardwareID -and $dev.HardwareID.Count -gt 0) { "$($dev.HardwareID[0])" } else { $id }

        $health = Get-DriverHealthClassification -DeviceName $name -DeviceClass $cls -ConfigManagerErrorCode $errCode `
            -DriverProviderName $prov -DriverVersion $ver -DriverDate $dt -IsSigned $signed -HardwareId $hwId
        $cat = Get-DriverDeviceCategory -DeviceClass $cls -DeviceName $name

        $dedupKey = "$cat|$name|$ver|$($health.Status)"
        if ($health.Status -eq 'OK' -and -not $seenKeys.Add($dedupKey)) { continue }

        $audit.Add([PSCustomObject]@{
            Priority     = $health.Priority
            Status       = $health.Status
            Category     = $cat
            DeviceName   = $name
            Provider     = if ($prov) { $prov } else { '-' }
            Version      = if ($ver) { $ver } else { '-' }
            DriverDate   = if ($dt) { $dt.ToString('yyyy-MM-dd') } else { '-' }
            IsSigned     = $signed
            ErrorCode    = $errCode
            Reason       = $health.Reason
            InstanceId   = $id
            HardwareId   = $hwId
        })
    }

    return @($audit | Sort-Object Priority, Category, DeviceName)
}

function Test-WindowsUpdateDriversBlocked {
    try {
        $wuPol = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue
        if ($wuPol -and $wuPol.ExcludeWUDriversInQualityUpdate -eq 1) { return $true }
    }
    catch { }
    return $false
}

function Get-DriverUpdateCandidates {
    param(
        [switch]$ForceOffline,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $blocked = Test-WindowsUpdateDriversBlocked

    if ($ForceOffline) {
        return [PSCustomObject]@{ BlockedByPolicy = $blocked; Error = 'ForceOffline enabled'; Updates = @() }
    }

    $updates = [System.Collections.Generic.List[psobject]]::new()
    try {
        & $log 'Querying Microsoft Windows Update driver catalog for matched hardware...' 'INFO'
        $session = New-Object -ComObject Microsoft.Update.Session
        $searcher = $session.CreateUpdateSearcher()
        $searcher.Online = $true
        $res = $searcher.Search("IsInstalled=0 and IsHidden=0 and Type='Driver'")
        foreach ($u in $res.Updates) {
            if ($u.IsHidden) { continue }
            $hwIds = @()
            try { if ($u.DriverHardwareID) { $hwIds = @("$($u.DriverHardwareID)") } } catch { }
            $sizeMb = try { [math]::Round([double]$u.MaxDownloadSize / 1MB, 1) } catch { 0 }
            $verDate = try { if ($u.DriverVerDate) { ([datetime]$u.DriverVerDate).ToString('yyyy-MM-dd') } else { '' } } catch { '' }
            $updates.Add([PSCustomObject]@{
                Title              = "$($u.Title)"
                DriverClass        = "$($u.DriverClass)"
                DriverModel        = "$($u.DriverModel)"
                DriverManufacturer = "$($u.DriverManufacturer)"
                DriverVerDate      = $verDate
                DriverVerVersion   = "$($u.DriverVerVersion)"
                HardwareIDs        = $hwIds
                UpdateID           = "$($u.Identity.UpdateID)"
                MaxDownloadSizeMB  = $sizeMb
                IsDownloaded       = [bool]$u.IsDownloaded
                RebootRequired     = [bool]$u.RebootRequired
                ComUpdate          = $u
            })
        }
        & $log "Windows Update driver scan complete: $($updates.Count) matched driver update(s) found." $(if ($updates.Count -gt 0) { 'WARN' } else { 'OK' })
        return [PSCustomObject]@{ BlockedByPolicy = $blocked; Error = ''; Updates = @($updates) }
    }
    catch {
        $msg = $_.Exception.Message
        & $log "Windows Update driver query could not complete: $msg" 'WARN'
        return [PSCustomObject]@{ BlockedByPolicy = $blocked; Error = $msg; Updates = @() }
    }
}

function Get-NvidiaOnlineDriverInfo {
    param(
        [string]$GpuName,
        [string]$InstalledVersion
    )
    if ($GpuName -notmatch 'NVIDIA|GeForce|RTX|GTX|Quadro') { return $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $url = 'https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=120&pfid=930&osID=57&languageCode=1033&isWHQL=1&dch=1&numberOfResults=1'
        $resp = Invoke-RestMethod -Uri $url -TimeoutSec 8 -ErrorAction Stop
        $info = $resp.IDS[0].downloadInfo
        if (-not $info -or -not $info.Version) { return $null }
        $latestVer = "$($info.Version)".Trim()
        # Windows reports NVIDIA driver version like 32.0.15.6636 where last 5 digits = 566.36
        $curNorm = ''
        if ($InstalledVersion -match '(\d+)\.(\d{4})$') {
            $tail = "$($Matches[1])$($Matches[2])"
            if ($tail.Length -ge 5) {
                $five = $tail.Substring($tail.Length - 5)
                $curNorm = "$($five.Substring(0,3)).$($five.Substring(3,2))"
            }
        }
        $isNewer = ($curNorm -and ($curNorm -ne $latestVer) -and ([version]"$latestVer.0" -gt [version]"$curNorm.0"))
        return [PSCustomObject]@{
            GpuName          = $GpuName
            InstalledDisplay = if ($curNorm) { $curNorm } else { $InstalledVersion }
            LatestVersion    = $latestVer
            ReleaseDate      = "$($info.ReleaseDateTime)"
            DownloadUrl      = "$($info.DownloadURL)"
            IsUpdateAvailable = $isNewer
        }
    }
    catch {
        return $null
    }
}

function Test-BiosUpdatePreFlight {
    param([bool]$IsLaptop = $false)
    $onAc = $true
    $hasBattery = $false
    try {
        $bats = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
        if ($bats.Count -gt 0) {
            $hasBattery = $true
            $onAc = @($bats | Where-Object { [int]$_.BatteryStatus -in @(2, 6, 7, 8, 9) }).Count -gt 0
        }
        if ($hasBattery -and -not $onAc) {
            $wmiBat = Get-CimInstance -Namespace 'root\wmi' -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($wmiBat -and $wmiBat.PowerOnline) { $onAc = $true }
        }
    }
    catch { }

    $bitLockerActive = $false
    try {
        $bl = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction SilentlyContinue
        if ($bl -and "$($bl.ProtectionStatus)" -eq 'On') { $bitLockerActive = $true }
    }
    catch { }

    return [PSCustomObject]@{
        IsLaptop         = ($IsLaptop -or $hasBattery)
        OnAC             = $onAc
        BitLockerActive  = $bitLockerActive
        SafeForBiosFlash = ($onAc -or (-not $hasBattery -and -not $IsLaptop))
    }
}

function Invoke-DriverHardwareScan {
    param(
        [switch]$ForceOffline,
        [string]$AppRoot = '',
        [switch]$SkipOnlineCatalog,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }

    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 1 -Total 4 -En 'Detecting motherboard, BIOS and chipset' -He 'מזהה לוח אם, BIOS וציפסט'
    }
    try { & pnputil.exe /scan-devices 2>&1 | Out-Null } catch { }
    $profile = Get-MotherboardAndSystemProfile
    & $log "System: $($profile.SystemManufacturer) $($profile.SystemModel) | Motherboard: $($profile.BoardDisplay) | BIOS: $($profile.BiosDisplay)" 'INFO'
    & $log "CPU/Platform: $($profile.CpuName) | GPU: $($profile.GpuDisplay)" 'INFO'

    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 2 -Total 4 -En 'Auditing installed and missing drivers' -He 'בודק דרייברים מותקנים, חסרים ושגויים'
    }
    $audit = @(Get-InstalledDriverAudit)
    $problems = @($audit | Where-Object { $_.Status -in @('Missing', 'Problem') })
    $generic = @($audit | Where-Object { $_.Status -eq 'Generic' })
    $outdated = @($audit | Where-Object { $_.Status -eq 'Outdated' })
    $unsigned = @($audit | Where-Object { $_.Status -eq 'Unsigned' })

    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 3 -Total 4 -En 'Checking OEM tools and SDIO availability' -He 'בודק כלי יצרן ו-SDIO'
    }
    $sdioPath = Get-SdioExecutablePath -AppRoot $AppRoot

    $wuRes = if ($SkipOnlineCatalog) {
        [PSCustomObject]@{ BlockedByPolicy = (Test-WindowsUpdateDriversBlocked); Error = 'Skipped'; Updates = @() }
    } else {
        if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
            Write-TaskStage -Step 4 -Total 4 -En 'Searching online catalogs for matched drivers' -He 'מחפש ברשת דרייברים מתאימים ללוח ולהתקנים'
        }
        Get-DriverUpdateCandidates -ForceOffline:$ForceOffline -LogCallback $LogCallback
    }

    $nvidiaOnline = $null
    if (-not $SkipOnlineCatalog -and -not $ForceOffline) {
        $nvGpu = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'NVIDIA|GeForce|RTX|GTX|Quadro' } | Select-Object -First 1)
        if ($nvGpu) {
            $nvidiaOnline = Get-NvidiaOnlineDriverInfo -GpuName $nvGpu.Name -InstalledVersion $nvGpu.DriverVersion
            if ($nvidiaOnline -and $nvidiaOnline.IsUpdateAvailable) {
                & $log "Online NVIDIA driver check: installed $($nvidiaOnline.InstalledDisplay) -> latest WHQL $($nvidiaOnline.LatestVersion) ($($nvidiaOnline.ReleaseDate))." 'WARN'
            }
        }
    }

    if ($wuRes.BlockedByPolicy) {
        & $log 'Note: Driver updates via Windows Update are currently blocked by policy (ExcludeWUDriversInQualityUpdate=1).' 'WARN'
    }

    # Build unified DataGrid rows: available WU updates + problem/generic/outdated + installed hardware drivers
    $rows = [System.Collections.Generic.List[psobject]]::new()
    $biosNote = "OEM: $($profile.OemVendor)$(if ($profile.OemTool) { " ($($profile.OemTool.ToolName))" })"
    if ($profile.BiosDate) {
        try {
            $biosAgeMonths = [math]::Round(((Get-Date) - [datetime]$profile.BiosDate).TotalDays / 30.4)
            if ($biosAgeMonths -ge 18) { $biosNote += " | BIOS is $biosAgeMonths months old" }
        }
        catch { }
    }
    $rows.Add([PSCustomObject]@{
        Status          = 'INFO'
        Category        = 'Motherboard'
        Device          = $profile.BoardDisplay
        CurrentDriver   = "BIOS $($profile.BiosDisplay)"
        AvailableUpdate = $biosNote
    })
    foreach ($u in @($wuRes.Updates)) {
        $metaParts = @()
        if ($u.DriverVerVersion) { $metaParts += "v$($u.DriverVerVersion)" }
        if ($u.DriverVerDate) { $metaParts += $u.DriverVerDate }
        if ($u.MaxDownloadSizeMB -gt 0) { $metaParts += "$($u.MaxDownloadSizeMB) MB" }
        $metaStr = if ($metaParts.Count -gt 0) { " ($($metaParts -join ' | '))" } else { '' }
        $rows.Add([PSCustomObject]@{
            Status          = 'UPDATE'
            Category        = if ($u.DriverClass) { $u.DriverClass } else { 'Driver Update' }
            Device          = if ($u.DriverModel) { $u.DriverModel } else { $u.Title }
            CurrentDriver   = 'Installed / Inbox'
            AvailableUpdate = "$($u.Title)$metaStr"
        })
    }
    if ($nvidiaOnline -and $nvidiaOnline.IsUpdateAvailable) {
        $rows.Add([PSCustomObject]@{
            Status          = 'UPDATE'
            Category        = 'Display / GPU'
            Device          = $nvidiaOnline.GpuName
            CurrentDriver   = "NVIDIA $($nvidiaOnline.InstalledDisplay)"
            AvailableUpdate = "NVIDIA Official WHQL $($nvidiaOnline.LatestVersion) ($($nvidiaOnline.ReleaseDate))"
        })
    }
    foreach ($va in @($profile.VendorSoftware)) {
        $rows.Add([PSCustomObject]@{
            Status          = if ($va.Installed) { 'VENDOR-OK' } else { 'VENDOR-APP' }
            Category        = "Vendor ($($va.Vendor))"
            Device          = $va.Name
            CurrentDriver   = if ($va.Installed) { 'Installed' } else { 'Not installed' }
            AvailableUpdate = if ($va.Installed) { $va.Reason } elseif ($va.Method -eq 'winget') { "Auto-install via $($va.Source): $($va.Id) ($($va.Reason))" } else { "Official web installer: $($va.Url)" }
        })
    }
    foreach ($d in $audit) {
        $rows.Add([PSCustomObject]@{
            Status          = $d.Status.ToUpperInvariant()
            Category        = $d.Category
            Device          = $d.DeviceName
            CurrentDriver   = "$($d.Provider) | v$($d.Version) ($($d.DriverDate))"
            AvailableUpdate = $d.Reason
        })
    }

    $extraUpdates = if ($nvidiaOnline -and $nvidiaOnline.IsUpdateAvailable) { 1 } else { 0 }
    $actionNeeded = $problems.Count + $generic.Count + @($wuRes.Updates).Count + $extraUpdates
    & $log "Driver scan summary: $($problems.Count) problem/missing, $($generic.Count) generic, $($outdated.Count) outdated, $(@($wuRes.Updates).Count + $extraUpdates) online driver update(s) ready." $(if ($actionNeeded -gt 0) { 'WARN' } else { 'OK' })

    return [PSCustomObject]@{
        ScannedAt        = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        Profile          = $profile
        SdioPath         = $sdioPath
        InstalledDrivers = $audit
        ProblemDevices   = $problems
        GenericDrivers   = $generic
        OutdatedDrivers  = $outdated
        UnsignedDrivers  = $unsigned
        WuDriverUpdates  = @($wuRes.Updates)
        NvidiaOnline     = $nvidiaOnline
        WuDriversBlocked = [bool]$wuRes.BlockedByPolicy
        WuSearchError    = "$($wuRes.Error)"
        Summary          = [PSCustomObject]@{
            TotalAudited      = $audit.Count
            ProblemCount      = $problems.Count
            GenericCount      = $generic.Count
            OutdatedCount     = $outdated.Count
            UnsignedCount     = $unsigned.Count
            WuUpdatesCount    = (@($wuRes.Updates).Count + $extraUpdates)
            ActionNeededCount = $actionNeeded
        }
        Rows             = @($rows)
    }
}

function Invoke-AutoInstallDrivers {
    param(
        [psobject]$ScanReport = $null,
        [bool]$CreateRestorePoint = $true,
        [bool]$BackupDriversFirst = $true,
        [bool]$UseWindowsUpdate = $true,
        [bool]$UseOemTool = $true,
        [bool]$InstallOemToolIfMissing = $true,
        [bool]$IncludeBiosUpdates = $true,
        [bool]$InstallVendorSoftware = $true,
        [bool]$OpenVendorPages = $false,
        [bool]$UseSdioFallback = $true,
        [bool]$ConfirmBiosUpdates = $true,
        [scriptblock]$BiosConfirmCallback = $null,
        [switch]$ForceOffline,
        [string]$AppRoot = '',
        [string]$OfflineAppsDir = '',
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $totalSteps = 7
    $rebootRequired = $false
    $installedCount = 0

    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 1 -Total $totalSteps -En 'Scanning hardware, motherboard and missing drivers' -He 'סורק לוח אם, חומרה ודרייברים חסרים'
    }
    if (-not $ScanReport) {
        $ScanReport = Invoke-DriverHardwareScan -ForceOffline:$ForceOffline -AppRoot $AppRoot -LogCallback $LogCallback
    }
    $profile = $ScanReport.Profile
    $auditBefore = @()
    try { $auditBefore = @(Get-InstalledDriverAudit) } catch { }
    $runLog = [System.Collections.Generic.List[string]]::new()
    $origLog = $log
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); $runLog.Add("[$Lvl] $Msg"); & $origLog $Msg $Lvl }

    # Step 2: Optional Restore Point & automatic driver backup before driver/BIOS changes
    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 2 -Total $totalSteps -En 'Creating restore point & backing up existing drivers' -He 'יוצר נקודת שחזור ומגבה דרייברים קיימים'
    }
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($CreateRestorePoint) {
        if ($isAdmin) {
            if (Get-Command Invoke-CreateRestorePoint -ErrorAction SilentlyContinue) {
                Invoke-CreateRestorePoint -Description "TechFlex Auto-Drivers ($($profile.BoardDisplay))" -LogCallback $log | Out-Null
            } else {
                try {
                    & $log 'Creating System Restore Point before driver changes...' 'INFO'
                    Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue
                    $srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
                    if (Test-Path -LiteralPath $srKey) { try { New-ItemProperty -Path $srKey -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null } catch { } }
                    Checkpoint-Computer -Description "TechFlex Auto-Drivers ($($profile.BoardDisplay))" -RestorePointType 'DEVICE_DRIVER_INSTALL' -ErrorAction Stop
                    & $log 'System Restore Point created.' 'OK'
                } catch {
                    & $log "Restore point skipped: $($_.Exception.Message)" 'WARN'
                }
            }
        } else {
            & $log 'Skipping Restore Point (requires Administrator).' 'WARN'
        }
    }
    if ($BackupDriversFirst) {
        if ($isAdmin) {
            try {
                $docsRoot = [Environment]::GetFolderPath('MyDocuments')
                if ([string]::IsNullOrWhiteSpace($docsRoot)) { $docsRoot = Join-Path $env:USERPROFILE 'Documents' }
                $drvBakDir = Join-Path $docsRoot ("TechFlex-DriverBackup-$(Get-Date -Format 'yyyyMMdd-HHmm')")
                Invoke-BackupAllDrivers -DestinationDir $drvBakDir -LogCallback $log
            } catch {
                & $log "Pre-install driver backup skipped: $($_.Exception.Message)" 'WARN'
            }
        } else {
            & $log 'Skipping automatic driver backup (requires Administrator).' 'WARN'
        }
    }

    try { & pnputil.exe /scan-devices 2>&1 | Out-Null } catch { }

    # Step 3: Offline driver repository (OfflineApps\Drivers or OfflineDrivers)
    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 3 -Total $totalSteps -En 'Checking offline driver packages' -He 'בודק חבילות דרייברים מקומיות'
    }
    $offlineDrvDirs = @()
    if ($OfflineAppsDir) { $offlineDrvDirs += (Join-Path $OfflineAppsDir 'Drivers') }
    if ($AppRoot) { $offlineDrvDirs += (Join-Path $AppRoot 'OfflineDrivers') }
    foreach ($od in ($offlineDrvDirs | Select-Object -Unique)) {
        if ($od -and (Test-Path -LiteralPath $od)) {
            $infs = @(Get-ChildItem -LiteralPath $od -Filter '*.inf' -Recurse -ErrorAction SilentlyContinue)
            if ($infs.Count -gt 0) {
                & $log "Found $($infs.Count) offline .inf package(s) in $od. Installing..." 'INFO'
                Invoke-RestoreDriversFromFolder -SourceDir $od -LogCallback $LogCallback
            }
        }
    }

    # Step 4: Download & Install matched drivers from Windows Update
    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 4 -Total $totalSteps -En 'Downloading & installing Windows Update drivers' -He 'מוריד ומתקין דרייברים מ-Windows Update'
    }
    if ($UseWindowsUpdate -and -not $ForceOffline) {
        if ($ScanReport.WuDriversBlocked) {
            & $log 'Windows Update driver installation skipped because ExcludeWUDriversInQualityUpdate=1 policy is active.' 'WARN'
        }
        elseif (@($ScanReport.WuDriverUpdates).Count -gt 0) {
            try {
                $session = New-Object -ComObject Microsoft.Update.Session
                $toDownload = New-Object -ComObject Microsoft.Update.UpdateColl
                foreach ($item in $ScanReport.WuDriverUpdates) {
                    $u = $item.ComUpdate
                    if (-not $u) { continue }
                    if (-not $u.EulaAccepted) {
                        try { $u.AcceptEula() } catch { }
                    }
                    [void]$toDownload.Add($u)
                }
                if ($toDownload.Count -gt 0) {
                    & $log "Downloading $($toDownload.Count) matched driver update(s) from Microsoft Update..." 'INFO'
                    $dl = $session.CreateUpdateDownloader()
                    $dl.Updates = $toDownload
                    $dlRes = $dl.Download()
                    & $log "Driver download finished (ResultCode=$($dlRes.ResultCode))." 'INFO'

                    $toInstall = New-Object -ComObject Microsoft.Update.UpdateColl
                    foreach ($u in $toDownload) {
                        if ($u.IsDownloaded) { [void]$toInstall.Add($u) }
                    }
                    if ($toInstall.Count -gt 0) {
                        & $log "Installing $($toInstall.Count) downloaded driver(s)..." 'INFO'
                        $inst = $session.CreateUpdateInstaller()
                        $inst.Updates = $toInstall
                        $instRes = $inst.Install()
                        $installedCount += $toInstall.Count
                        if ($instRes.RebootRequired) { $rebootRequired = $true }
                        for ($idx = 0; $idx -lt $toInstall.Count; $idx++) {
                            $u = $toInstall.Item($idx)
                            $ur = $instRes.GetUpdateResult($idx)
                            if ($ur.ResultCode -eq 2) {
                                & $log "  [Installed] $($u.Title)" 'OK'
                            } else {
                                # Some WU driver/firmware packages (ResultCode 4/5) defer to OEM tools or a reboot; keep going without failing the whole run.
                                & $log "  [Deferred ResultCode=$($ur.ResultCode)] $($u.Title)" 'WARN'
                            }
                        }
                    } else {
                        & $log 'No downloaded driver packages were ready to install.' 'WARN'
                    }
                }
            }
            catch {
                & $log "Windows Update driver step deferred ($($_.Exception.Message)); continuing with OEM/SDIO." 'WARN'
            }
        } else {
            & $log 'Windows Update reported 0 pending driver updates for this hardware.' 'INFO'
        }
    }

    # Step 5: OEM Official Silent CLI Updater (Dell / Lenovo / HP) + optional SDIO fallback
    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 5 -Total $totalSteps -En 'Checking OEM updater & fallback driver packs' -He 'מריץ כלי יצרן וגיבוי SDIO לפי צורך'
    }
    if ($UseOemTool -and -not $ForceOffline -and $profile.OemTool) {
        $oemTool = $profile.OemTool
        if (-not $oemTool.Installed -and $InstallOemToolIfMissing) {
            & $log "Detected $($oemTool.Vendor) system. Installing $($oemTool.ToolName)..." 'INFO'
            Install-TechFlexPackageWithBypass -PackageId $oemTool.WingetId -Source 'winget' -DisplayName $oemTool.ToolName -FallbackWebUrl $profile.SupportUrl -LogCallback $LogCallback | Out-Null
            $oemTool = Get-InstalledOemUpdateTool -OemVendor $profile.OemVendor
        }
        if ($oemTool -and $oemTool.Installed -and $oemTool.ExePath) {
            $biosPre = Test-BiosUpdatePreFlight -IsLaptop:$profile.IsLaptop
            $allowBiosHere = ($IncludeBiosUpdates -and $biosPre.SafeForBiosFlash)
            if ($allowBiosHere -and $ConfirmBiosUpdates) {
                $biosOk = $false
                if ($BiosConfirmCallback) { try { $biosOk = [bool](& $BiosConfirmCallback) } catch { $biosOk = $false } }
                else {
                    try {
                        Add-Type -AssemblyName PresentationFramework -ErrorAction Stop
                        $ans = [System.Windows.MessageBox]::Show("A BIOS/firmware update may be installed by $($oemTool.ToolName). Keep AC power connected and do not turn off the PC during the update.`n`nInstall BIOS/firmware updates too? Choosing No still installs regular drivers.", 'TechFlex - BIOS update confirmation', 'YesNo', 'Warning')
                        $biosOk = ($ans -eq 'Yes')
                    } catch { $biosOk = $false }
                }
                if (-not $biosOk) { $allowBiosHere = $false; & $log 'BIOS/firmware updates declined by user; regular drivers will still run.' 'WARN' }
            }
            if ($IncludeBiosUpdates -and -not $biosPre.SafeForBiosFlash) {
                & $log 'Laptop is running on battery (no AC adapter detected). Skipping BIOS/Firmware flash for safety; driver updates will still run.' 'WARN'
            }
            elseif ($allowBiosHere -and $biosPre.BitLockerActive) {
                & $log 'BitLocker is active on system drive; suspending BitLocker for 1 reboot before BIOS/Firmware check...' 'INFO'
                try { Suspend-BitLocker -MountPoint $env:SystemDrive -RebootCount 1 -ErrorAction SilentlyContinue | Out-Null } catch { }
            }

            & $log "Running $($oemTool.ToolName) silent scan & install (BIOS/Firmware: $allowBiosHere)..." 'INFO'
            try {
                switch ($oemTool.Vendor) {
                    'Dell' {
                        $dcuTypes = if ($allowBiosHere) { 'bios,firmware,driver,application,utility' } else { 'driver,application,utility' }
                        & $oemTool.ExePath /applyUpdates "-updateType=$dcuTypes" -autoSuspendBitLocker=enable -reboot=disable 2>&1 | ForEach-Object { $t = "$_".Trim(); if ($t) { & $log "  $t" 'INFO' } }
                        $okCodes = @(0, 1, 5, 500, 3010)
                        $rebCodes = @(1, 5, 3010)
                    }
                    'Lenovo' {
                        $lenScope = if ($allowBiosHere) { 'A' } else { 'R' }
                        & $oemTool.ExePath /CM -search $lenScope -action INSTALL -noreboot -noicons -nolicense 2>&1 | ForEach-Object { $t = "$_".Trim(); if ($t) { & $log "  $t" 'INFO' } }
                        $okCodes = @(0, 3010)
                        $rebCodes = @(3010)
                    }
                    'HP' {
                        $hpRep = Join-Path $env:TEMP 'TechFlex-HPIA'
                        if (-not (Test-Path -LiteralPath $hpRep)) { New-Item -ItemType Directory -Path $hpRep -Force | Out-Null }
                        $hpCat = if ($allowBiosHere) { 'All' } else { 'Drivers' }
                        & $oemTool.ExePath /Operation:Analyze "/Category:$hpCat" /Action:Install /Selection:All /Silent /Noninteractive /ReportFolder:"$hpRep" 2>&1 | ForEach-Object { $t = "$_".Trim(); if ($t) { & $log "  $t" 'INFO' } }
                        $okCodes = @(0, 256, 3010)
                        $rebCodes = @(3010)
                    }
                }
                $exitCode = $LASTEXITCODE
                $lvl = if ($exitCode -in $okCodes) { 'OK' } else { 'WARN' }
                & $log "$($oemTool.ToolName) finished (ExitCode: $exitCode)." $lvl
                if ($exitCode -in $rebCodes) { $rebootRequired = $true }
            }
            catch {
                & $log "$($oemTool.ToolName) failed: $($_.Exception.Message)" 'WARN'
            }
        }
    }

    # Check if problems/generic/custom-board drivers remain and run SDIO online scan & auto-install
    $midAudit = @(Get-InstalledDriverAudit)
    $remainingIssues = @($midAudit | Where-Object { $_.Status -in @('Missing', 'Problem', 'Generic', 'Outdated') })
    $isCustomBoard = -not $profile.OemTool
    if ($UseSdioFallback -and ($remainingIssues.Count -gt 0 -or $isCustomBoard -or $installedCount -eq 0)) {
        $sdioExe = Get-SdioExecutablePath -AppRoot $AppRoot
        if (-not $sdioExe -and -not $ForceOffline) {
            $sdioTarget = if ($OfflineAppsDir) { Join-Path $OfflineAppsDir 'SDIO' } elseif ($AppRoot) { Join-Path $AppRoot 'OfflineApps\SDIO' } else { Join-Path $env:TEMP 'TechFlex-Pkg\SDIO' }
            & $log 'Installing Snappy Driver Installer Origin (SDIO) to scan & install motherboard/chipset/device drivers online...' 'INFO'
            Install-TechFlexPackageWithBypass -PackageId 'GlennDelahoy.SnappyDriverInstallerOrigin' -Source 'winget' -DisplayName 'Snappy Driver Installer Origin (SDIO)' -PortableTargetDir $sdioTarget -LogCallback $LogCallback | Out-Null
            $sdioExe = Get-SdioExecutablePath -AppRoot $AppRoot
            if (-not $sdioExe -and (Test-Path -LiteralPath $sdioTarget)) {
                $sdioExe = (Get-ChildItem -LiteralPath $sdioTarget -Filter 'SDIO*64*.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
                if (-not $sdioExe) { $sdioExe = (Get-ChildItem -LiteralPath $sdioTarget -Filter 'SDIO*.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
            }
        }
        if ($sdioExe) {
            & $log "Launching Snappy Driver Installer Origin ($sdioExe) to scan online indexes, download and install needed drivers..." 'INFO'
            try {
                $sdioProc = Start-Process -FilePath $sdioExe -ArgumentList '-license -autoupdate -autoinstall -autoclose -norestorepnt' -WorkingDirectory (Split-Path -Parent $sdioExe) -Wait -PassThru
                & $log "SDIO finished with ExitCode $($sdioProc.ExitCode)." $(if ($sdioProc.ExitCode -eq 0) { 'OK' } else { 'WARN' })
            }
            catch {
                & $log "SDIO execution failed: $($_.Exception.Message)" 'WARN'
            }
        } else {
            & $log 'SDIO executable not found. You can install it from Apps -> Snappy Driver Installer Origin.' 'WARN'
        }
    }

    # Step 6: Install matching manufacturer / vendor software (Intel DSA, NVIDIA App, ASUS/MSI/Dell/Lenovo/HP/Samsung, etc.)
    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 6 -Total $totalSteps -En 'Installing matching manufacturer software' -He 'מתקין תוכנות יצרן מתאימות (Intel/NVIDIA/OEM)'
    }
    if ($InstallVendorSoftware -and $profile.VendorSoftware) {
        Install-RecommendedVendorSoftware -VendorSoftware $profile.VendorSoftware -OpenWebInstallers:$OpenVendorPages -ForceOffline:$ForceOffline -LogCallback $LogCallback | Out-Null
    }

    # Step 7: Post-install re-scan
    if (Get-Command Write-TaskStage -ErrorAction SilentlyContinue) {
        Write-TaskStage -Step 7 -Total $totalSteps -En 'Re-scanning devices and verifying drivers' -He 'סורק מחדש ומוודא את מצב הדרייברים'
    }
    try { & pnputil.exe /scan-devices 2>&1 | Out-Null } catch { }
    $postScan = Invoke-DriverHardwareScan -ForceOffline:$ForceOffline -AppRoot $AppRoot -SkipOnlineCatalog:$true -LogCallback $LogCallback

    if ($rebootRequired) {
        & $log 'One or more installed drivers require a Windows restart to finish applying.' 'WARN'
    }
    & $log "Auto-driver run finished. Remaining problem/missing devices: $($postScan.Summary.ProblemCount) | Generic: $($postScan.Summary.GenericCount)." 'OK'

    $reportPath = ''
    try {
        $auditAfter = @(Get-InstalledDriverAudit)
        $beforeMap = @{}; foreach ($d in $auditBefore) { $beforeMap[$d.InstanceId] = $d }
        $repDir = if ($AppRoot) { Join-Path $AppRoot 'Reports' } else { Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\Reports' }
        if (-not (Test-Path -LiteralPath $repDir)) { New-Item -ItemType Directory -Path $repDir -Force | Out-Null }
        $reportPath = Join-Path $repDir ("driver-report-{0}-{1}.txt" -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd-HHmmss'))
        $sb = [System.Text.StringBuilder]::new()
        [void]$sb.AppendLine("TechFlex driver report - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - $env:COMPUTERNAME")
        [void]$sb.AppendLine("Sources used: WindowsUpdate=$UseWindowsUpdate OEM=$UseOemTool SDIO=$UseSdioFallback BIOS=$IncludeBiosUpdates")
        [void]$sb.AppendLine("Installed (Windows Update count): $installedCount | Reboot required: $rebootRequired")
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine('Changed devices (before -> after):')
        $changed = 0
        foreach ($d in $auditAfter) {
            $b = $beforeMap[$d.InstanceId]
            if (-not $b -or $b.Version -ne $d.Version -or $b.Provider -ne $d.Provider -or $b.Status -ne $d.Status) {
                $changed++
                $bv = if ($b) { "$($b.Provider) $($b.Version) [$($b.Status)]" } else { '(new)' }
                [void]$sb.AppendLine("- $($d.DeviceName): $bv -> $($d.Provider) $($d.Version) [$($d.Status)]")
            }
        }
        if ($changed -eq 0) { [void]$sb.AppendLine('- none detected') }
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine('Run log:')
        foreach ($l in $runLog) { [void]$sb.AppendLine($l) }
        Set-Content -LiteralPath $reportPath -Value $sb.ToString() -Encoding UTF8
        & $log "Driver report saved: $reportPath" 'OK'
    } catch { & $log "Driver report failed: $($_.Exception.Message)" 'WARN' }

    return [PSCustomObject]@{
        PostScan       = $postScan
        InstalledCount = $installedCount
        RebootRequired = $rebootRequired
        ReportPath     = $reportPath
    }
}

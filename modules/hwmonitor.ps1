# hwmonitor.ps1
# Read-only Live Hardware Dashboard for TechFlex Toolkit.
# Reuses sysinfo.ps1, drivers.ps1, and diskmgr.ps1 where possible without heavy polling overhead.

function Get-HardwareDashboardStatusColor {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('CPU', 'Memory', 'Disk', 'GPU', 'Battery', 'Network')]
        [string]$Component,
        [double]$LoadPct = -1,
        [double]$TempC = -999,
        [double]$UsedPct = -1,
        [double]$FreePct = -1,
        [string]$HealthText = '',
        [double]$BatteryHealthPct = -1,
        [double]$BatteryChargePct = -1,
        [bool]$BatteryCharging = $false,
        [bool]$HasBattery = $true,
        [bool]$NetUp = $true,
        [string]$NetIp = ''
    )

    $h = if ($HealthText) { $HealthText.Trim() } else { '' }
    switch ($Component) {
        'CPU' {
            if (($LoadPct -ge 90) -or ($TempC -ge 85)) { return 'Problem' }
            if (($LoadPct -ge 75) -or ($TempC -ge 75)) { return 'Warning' }
            return 'Healthy'
        }
        'Memory' {
            if ($UsedPct -ge 92) { return 'Problem' }
            if ($UsedPct -gt 85) { return 'Warning' }
            return 'Healthy'
        }
        'Disk' {
            $effFree = if ($FreePct -ge 0) { $FreePct } elseif ($UsedPct -ge 0) { 100.0 - $UsedPct } else { 100.0 }
            if (($h -match 'Unhealthy|Fail|Pred Fail|Critical|Bad') -or ($TempC -ge 60) -or ($effFree -ge 0 -and $effFree -lt 10)) { return 'Problem' }
            if (($h -match 'Warning|Degraded|Caution') -or ($TempC -ge 50) -or ($effFree -ge 0 -and $effFree -lt 15)) { return 'Warning' }
            return 'Healthy'
        }
        'GPU' {
            if ($TempC -ge 85) { return 'Problem' }
            if (($TempC -ge 75) -or ($LoadPct -ge 90)) { return 'Warning' }
            return 'Healthy'
        }
        'Battery' {
            if (-not $HasBattery) { return 'Unavailable' }
            if (($BatteryHealthPct -ge 0 -and $BatteryHealthPct -lt 50) -or (-not $BatteryCharging -and $BatteryChargePct -ge 0 -and $BatteryChargePct -le 10)) { return 'Problem' }
            if (($BatteryHealthPct -ge 0 -and $BatteryHealthPct -lt 75) -or (-not $BatteryCharging -and $BatteryChargePct -ge 0 -and $BatteryChargePct -le 20)) { return 'Warning' }
            return 'Healthy'
        }
        'Network' {
            if (-not $NetUp) { return 'Problem' }
            if ([string]::IsNullOrWhiteSpace($NetIp) -or $NetIp -eq 'N/A' -or $NetIp -eq '-') { return 'Warning' }
            return 'Healthy'
        }
    }
    return 'Healthy'
}

function Get-HardwareStatusHex {
    param([string]$StateName, [bool]$Light = $false)
    switch ($StateName) {
        'Problem'     { return $(if ($Light) { '#DC2626' } else { '#EF4444' }) }
        'Warning'     { return $(if ($Light) { '#D97706' } else { '#F59E0B' }) }
        'Unavailable' { return '#64748B' }
        default       { return $(if ($Light) { '#16A34A' } else { '#22C55E' }) }
    }
}

function Get-HardwareStatusBadgeStyle {
    param([string]$StateName, [bool]$Light = $false)
    switch ($StateName) {
        'Problem'     { if ($Light) { return @('#FEE2E2', '#DC2626', '#991B1B') } else { return @('#7F1D1D', '#EF4444', '#FECACA') } }
        'Warning'     { if ($Light) { return @('#FEF3C7', '#D97706', '#92400E') } else { return @('#78350F', '#F59E0B', '#FDE68A') } }
        'Unavailable' { if ($Light) { return @('#E2E8F0', '#94A3B8', '#475569') } else { return @('#1E293B', '#475569', '#94A3B8') } }
        default       { if ($Light) { return @('#DCFCE7', '#16A34A', '#166534') } else { return @('#064E3B', '#22C55E', '#DCFCE7') } }
    }
}

function New-HardwareArcGeometry {
    param([double]$Percent = 0, [double]$Size = 54, [double]$Stroke = 5.5)
    $pct = [Math]::Min(99.9, [Math]::Max(0.0, $Percent))
    if ($pct -le 0.5) { return [System.Windows.Media.Geometry]::Empty }
    $r = ($Size - $Stroke) / 2.0
    $cx = $Size / 2.0; $cy = $Size / 2.0
    $angle = ($pct / 100.0) * 360.0
    $rad = ($angle - 90.0) * [Math]::PI / 180.0
    $ex = $cx + $r * [Math]::Cos($rad)
    $ey = $cy + $r * [Math]::Sin($rad)
    $sx = $cx; $sy = $cy - $r
    $large = if ($angle -gt 180.0) { 1 } else { 0 }
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $d = [string]::Format($inv, 'M {0:F2},{1:F2} A {2:F2},{2:F2} 0 {3} 1 {4:F2},{5:F2}', $sx, $sy, $r, $large, $ex, $ey)
    return [System.Windows.Media.Geometry]::Parse($d)
}

function Get-HardwareDashboardStaticSnapshot {
    [CmdletBinding()]
    param()

    $isAdmin = if (Get-Command Test-IsAdmin -ErrorAction SilentlyContinue) { Test-IsAdmin } else { $false }
    $profile = $null
    if (Get-Command Get-MotherboardAndSystemProfile -ErrorAction SilentlyContinue) {
        try { $profile = Get-MotherboardAndSystemProfile -Fast } catch { }
    }

    # CPU static specs
    $cpuObj = $null
    try { $cpuObj = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1 } catch { }
    $cpuModel = if ($profile -and $profile.CpuName) { $profile.CpuName } elseif ($cpuObj -and $cpuObj.Name) { ($cpuObj.Name -replace '\s+', ' ').Trim() } else { 'Not available' }
    $cpuCores = if ($cpuObj -and $cpuObj.NumberOfCores) { [int]$cpuObj.NumberOfCores } else { 0 }
    $cpuThreads = if ($cpuObj -and $cpuObj.NumberOfLogicalProcessors) { [int]$cpuObj.NumberOfLogicalProcessors } else { [Environment]::ProcessorCount }
    $cpuMaxMhz = if ($cpuObj -and $cpuObj.MaxClockSpeed) { [int]$cpuObj.MaxClockSpeed } else { 0 }

    # Memory static specs (total slots & DIMM speed)
    $dimms = @()
    try { $dimms = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction SilentlyContinue) } catch { }
    $memArr = $null
    try { $memArr = Get-CimInstance -ClassName Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue | Select-Object -First 1 } catch { }
    $slotsUsed = $dimms.Count
    $slotsTotal = if ($memArr -and $memArr.MemoryDevices -gt 0) { [int]$memArr.MemoryDevices } else { 0 }
    $memSpeedMhz = 0
    $dimmBytes = [uint64]0
    foreach ($dm in $dimms) {
        if ($dm.ConfiguredClockSpeed -gt $memSpeedMhz) { $memSpeedMhz = [int]$dm.ConfiguredClockSpeed }
        elseif ($dm.Speed -gt $memSpeedMhz) { $memSpeedMhz = [int]$dm.Speed }
        if ($dm.Capacity) { $dimmBytes += [uint64]$dm.Capacity }
    }

    # GPU static specs
    $gpuList = [System.Collections.Generic.List[PSCustomObject]]::new()
    try {
        foreach ($g in @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue)) {
            $gName = if ($g.Name) { [string]$g.Name } else { 'Unknown GPU' }
            $gVer = if ($g.DriverVersion) { [string]$g.DriverVersion } else { '' }
            $vramGb = $null
            if ($g.AdapterRAM -and [uint64]$g.AdapterRAM -gt 0) {
                $vramGb = [Math]::Round(([uint64]$g.AdapterRAM) / 1GB, 1)
            }
            [void]$gpuList.Add([PSCustomObject]@{
                Name          = $gName
                DriverVersion = $gVer
                VramGB        = $vramGb
                IsNvidia      = ($gName -match 'NVIDIA')
            })
        }
    } catch { }
    $primaryGpu = $gpuList | Sort-Object -Property @{ E = { if ($_.Name -match 'NVIDIA|Radeon RX|Arc') { 1 } else { 0 } }; Descending = $true } | Select-Object -First 1

    # Detect nvidia-smi cleanly once
    $nvSmiPath = ''
    try {
        $cand = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
        if ($cand) { $nvSmiPath = $cand.Source }
        elseif (Test-Path -LiteralPath 'C:\Windows\System32\nvidia-smi.exe') { $nvSmiPath = 'C:\Windows\System32\nvidia-smi.exe' }
    } catch { }

    # Motherboard + BIOS
    $boardModel = if ($profile -and $profile.BoardDisplay) { $profile.BoardDisplay } else { 'Not available' }
    $biosVer = if ($profile -and $profile.BiosVersion) { $profile.BiosVersion } else { 'Not available' }
    $biosDate = if ($profile -and $profile.BiosDate) { $profile.BiosDate } else { 'Not available' }
    $fwType = if ($profile -and $profile.FirmwareType) { $profile.FirmwareType } elseif ($env:firmware_type) { $env:firmware_type } else { '' }

    # Battery static design capacity
    $hasBatt = $false
    $designCap = $null
    try {
        $wb = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
        if ($wb.Count -gt 0) { $hasBatt = $true }
    } catch { }
    if ($hasBatt) {
        try {
            $bsd = Get-CimInstance -Namespace 'root\wmi' -ClassName 'BatteryStaticData' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($bsd -and $bsd.DesignedCapacity -gt 0) { $designCap = [int]$bsd.DesignedCapacity }
        } catch { }
    }

    # Physical disks baseline (fast direct PhysicalDisk + Disk partition letter mapping, plus non-admin WMI fallback)
    $diskStatic = [System.Collections.Generic.List[PSCustomObject]]::new()
    try {
        $physMap = @{}
        foreach ($pd in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
            $devId = [string]$pd.DeviceId
            if ($devId -match '^\d+$') { $physMap[[int]$devId] = $pd }
        }
        $partsByDisk = @{}
        foreach ($pt in @(Get-Partition -ErrorAction SilentlyContinue)) {
            if ($pt.DriveLetter -and ([string]$pt.DriveLetter).Trim()) {
                $dn = [int]$pt.DiskNumber
                if (-not $partsByDisk.ContainsKey($dn)) { $partsByDisk[$dn] = [System.Collections.Generic.List[string]]::new() }
                [void]$partsByDisk[$dn].Add("$(([string]$pt.DriveLetter).Trim().ToUpperInvariant()):")
            }
        }
        foreach ($d in @(Get-Disk -ErrorAction Stop | Sort-Object Number)) {
            $num = [int]$d.Number
            $pd = if ($physMap.ContainsKey($num)) { $physMap[$num] } else { $null }
            $media = if ($pd -and $pd.BusType -eq 'NVMe') { 'NVMe SSD' }
                     elseif ($pd -and $pd.MediaType -match 'SSD') { 'SSD' }
                     elseif ($pd -and $pd.MediaType -match 'HDD') { 'HDD' }
                     elseif ([string]$d.BusType -eq 'USB') { 'USB' }
                     elseif ($pd -and $pd.MediaType -and [string]$pd.MediaType -ne 'Unspecified') { [string]$pd.MediaType }
                     else { [string]$d.BusType }
            $hlth = if ($pd -and $pd.HealthStatus) { [string]$pd.HealthStatus } elseif ([string]$d.HealthStatus) { [string]$d.HealthStatus } else { 'Healthy' }
            $letters = if ($partsByDisk.ContainsKey($num)) { @($partsByDisk[$num] | Select-Object -Unique) } else { @() }
            [void]$diskStatic.Add([PSCustomObject]@{
                DiskNumber = $num
                Model      = if ($d.FriendlyName) { [string]$d.FriendlyName } else { "Disk $num" }
                MediaKind  = $media
                TotalGB    = [Math]::Round([uint64]$d.Size / 1GB, 1)
                Health     = $hlth
                TempC      = $null
                Letters    = $letters
            })
        }
    } catch { }
    if ($diskStatic.Count -eq 0) {
        try {
            foreach ($wd in @(Get-CimInstance -ClassName Win32_DiskDrive -ErrorAction SilentlyContinue | Sort-Object Index)) {
                $mKind = if ($wd.Model -match 'NVMe') { 'NVMe SSD' } elseif ($wd.MediaType -match 'SSD' -or $wd.Model -match 'SSD') { 'SSD' } elseif ($wd.InterfaceType -eq 'USB') { 'USB' } else { 'HDD' }
                [void]$diskStatic.Add([PSCustomObject]@{
                    DiskNumber = [int]$wd.Index
                    Model      = if ($wd.Model) { [string]$wd.Model } else { "Disk $($wd.Index)" }
                    MediaKind  = $mKind
                    TotalGB    = if ($wd.Size -gt 0) { [Math]::Round([uint64]$wd.Size / 1GB, 1) } else { 0.0 }
                    Health     = if ($wd.Status -eq 'OK') { 'Healthy' } elseif ($wd.Status) { [string]$wd.Status } else { 'Not available' }
                    TempC      = $null
                    Letters    = @()
                })
            }
        } catch { }
    }

    # Initial primary network info (reusing sysinfo.ps1)
    $netInit = if (Get-Command Get-PrimaryNetworkAdapterInfo -ErrorAction SilentlyContinue) { Get-PrimaryNetworkAdapterInfo } else { $null }

    return [PSCustomObject]@{
        IsAdmin           = $isAdmin
        IsLaptop          = $(if ($profile) { [bool]$profile.IsLaptop } else { $hasBatt })
        CpuModel          = $cpuModel
        CpuCores          = $cpuCores
        CpuThreads        = $cpuThreads
        CpuMaxMhz         = $cpuMaxMhz
        MemTotalGB        = if ($dimmBytes -gt 0) { [Math]::Round($dimmBytes / 1GB, 1) } else { $null }
        MemSpeedMhz       = $memSpeedMhz
        MemSlotsUsed      = $slotsUsed
        MemSlotsTotal     = $slotsTotal
        GpuModel          = if ($primaryGpu) { $primaryGpu.Name } else { 'Not available' }
        GpuDriver         = if ($primaryGpu -and $primaryGpu.DriverVersion) { $primaryGpu.DriverVersion } else { 'Not available' }
        GpuVramGB         = if ($primaryGpu -and $primaryGpu.VramGB) { $primaryGpu.VramGB } else { $null }
        GpuCount          = $gpuList.Count
        NvidiaSmiPath     = $nvSmiPath
        BoardModel        = $boardModel
        BiosVersion       = $biosVer
        BiosDate          = $biosDate
        FirmwareType      = $fwType
        HasBattery        = $hasBatt
        BatteryDesignCap  = $designCap
        NetPrimaryAlias   = if ($netInit) { $netInit.InterfaceAlias } else { '' }
        Disks             = $diskStatic.ToArray()
    }
}

function Get-HardwareDashboardLiveMetrics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][psobject]$StaticInfo,
        [hashtable]$RuntimeCache = $null,
        [int]$TickIndex = 0
    )

    if (-not $RuntimeCache) { $RuntimeCache = @{} }

    # 1. CPU Load %, Clock Speed, and ACPI Thermal Zone (graceful non-admin fallback)
    $cpuLoad = $null
    $cpuClockMhz = $null
    $cpuTempC = $null

    try {
        if (-not $RuntimeCache.ContainsKey('CpuPctCounter')) {
            try {
                $cPct = [System.Diagnostics.PerformanceCounter]::new('Processor Information', '% Processor Utility', '_Total')
                $null = $cPct.NextValue()
                $RuntimeCache.CpuPctCounter = $cPct
            } catch {
                try {
                    $cPct = [System.Diagnostics.PerformanceCounter]::new('Processor', '% Processor Time', '_Total')
                    $null = $cPct.NextValue()
                    $RuntimeCache.CpuPctCounter = $cPct
                } catch { $RuntimeCache.CpuPctCounter = $null }
            }
        }
        if ($RuntimeCache.CpuPctCounter) {
            $cpuLoad = [Math]::Min(100.0, [Math]::Max(0.0, [Math]::Round([double]$RuntimeCache.CpuPctCounter.NextValue(), 1)))
        }
    } catch { }

    try {
        if (-not $RuntimeCache.ContainsKey('CpuFreqCounter')) {
            try {
                $cFreq = [System.Diagnostics.PerformanceCounter]::new('Processor Information', 'Processor Frequency', '_Total')
                $null = $cFreq.NextValue()
                $RuntimeCache.CpuFreqCounter = $cFreq
            } catch { $RuntimeCache.CpuFreqCounter = $null }
        }
        if ($RuntimeCache.CpuFreqCounter) {
            $fVal = [double]$RuntimeCache.CpuFreqCounter.NextValue()
            if ($fVal -gt 100) { $cpuClockMhz = [Math]::Round($fVal, 0) }
        }
    } catch { }

    if ($null -eq $cpuLoad) {
        try {
            $cp = Get-CimInstance -ClassName Win32_Processor -Property LoadPercentage, CurrentClockSpeed -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($cp) {
                if ($null -ne $cp.LoadPercentage) { $cpuLoad = [double]$cp.LoadPercentage }
                if ($null -eq $cpuClockMhz -and $cp.CurrentClockSpeed) { $cpuClockMhz = [int]$cp.CurrentClockSpeed }
            }
        } catch { }
    } elseif ($null -eq $cpuClockMhz -and $StaticInfo.CpuMaxMhz -gt 0) {
        $cpuClockMhz = [int]$StaticInfo.CpuMaxMhz
    }

    if (-not $RuntimeCache.ThermalBlocked) {
        try {
            $tz = @(Get-CimInstance -Namespace 'root\wmi' -ClassName 'MSAcpi_ThermalZoneTemperature' -ErrorAction Stop)
            $temps = @($tz | ForEach-Object { [Math]::Round(([double]$_.CurrentTemperature / 10.0) - 273.15, 1) } | Where-Object { $_ -gt 15 -and $_ -lt 115 })
            if ($temps.Count -gt 0) {
                $cpuTempC = ($temps | Measure-Object -Maximum).Maximum
            } else {
                $RuntimeCache.ThermalBlocked = $true
            }
        } catch {
            $RuntimeCache.ThermalBlocked = $true
        }
    }

    # 2. Memory Used / Free / Total (fast lightweight Win32_OperatingSystem query)
    $memTotalGb = $StaticInfo.MemTotalGB
    $memUsedGb = $null
    $memFreeGb = $null
    $memUsedPct = $null
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -Property TotalVisibleMemorySize, FreePhysicalMemory -ErrorAction SilentlyContinue
        if ($os -and $os.TotalVisibleMemorySize -gt 0) {
            $totB = [double]$os.TotalVisibleMemorySize * 1KB
            $freeB = [double]$os.FreePhysicalMemory * 1KB
            $usedB = [Math]::Max(0.0, $totB - $freeB)
            $memTotalGb = [Math]::Round($totB / 1GB, 1)
            $memFreeGb = [Math]::Round($freeB / 1GB, 1)
            $memUsedGb = [Math]::Round($usedB / 1GB, 1)
            $memUsedPct = [Math]::Round(($usedB * 100.0) / $totB, 1)
        }
    } catch { }

    # 3. GPU Load & Temp (via nvidia-smi if available + Windows GPU Engine counter fallback)
    $gpuTempC = $null
    $gpuLoad = $null
    if ($StaticInfo.NvidiaSmiPath -and (Test-Path -LiteralPath $StaticInfo.NvidiaSmiPath)) {
        try {
            $nvOut = & $StaticInfo.NvidiaSmiPath '--query-gpu=temperature.gpu,utilization.gpu' '--format=csv,noheader,nounits' 2>$null | Select-Object -First 1
            if ($nvOut -and $nvOut -match '^\s*(\d+)\s*,\s*(\d+)') {
                $gpuTempC = [double]$Matches[1]
                $gpuLoad = [double]$Matches[2]
            }
        } catch { }
    }
    if ($null -eq $gpuLoad -and -not $RuntimeCache.GpuCounterChecked) {
        try {
            $cat = [System.Diagnostics.PerformanceCounterCategory]::new('GPU Engine')
            $insts = @($cat.GetInstanceNames() | Where-Object { $_ -match 'engtype_3D' } | Select-Object -First 6)
            $RuntimeCache.GpuInsts = $insts
        } catch { $RuntimeCache.GpuInsts = @() }
        $RuntimeCache.GpuCounterChecked = $true
    }
    if ($null -eq $gpuLoad -and $RuntimeCache.GpuInsts -and $RuntimeCache.GpuInsts.Count -gt 0) {
        try {
            $sumGpu = 0.0
            if (-not $RuntimeCache.GpuCounters) {
                $RuntimeCache.GpuCounters = @()
                foreach ($inName in $RuntimeCache.GpuInsts) {
                    try {
                        $pc = [System.Diagnostics.PerformanceCounter]::new('GPU Engine', 'Utilization Percentage', $inName)
                        $null = $pc.NextValue()
                        $RuntimeCache.GpuCounters += $pc
                    } catch { }
                }
            }
            foreach ($pc in $RuntimeCache.GpuCounters) {
                try { $sumGpu += [double]$pc.NextValue() } catch { }
            }
            $gpuLoad = [Math]::Min(100.0, [Math]::Round($sumGpu, 1))
        } catch { }
    }

    # 4. Storage: instant logical volumes + physical SMART/temperature refreshed every 4 ticks (~10s)
    $drives = @{}
    try {
        foreach ($di in [System.IO.DriveInfo]::GetDrives()) {
            if ($di.DriveType -eq 'Fixed' -and $di.IsReady -and $di.TotalSize -gt 0) {
                $ltr = $di.Name.Substring(0, 2).ToUpperInvariant()
                $drives[$ltr] = [PSCustomObject]@{
                    Letter   = $ltr
                    TotalGB  = [Math]::Round($di.TotalSize / 1GB, 1)
                    FreeGB   = [Math]::Round($di.AvailableFreeSpace / 1GB, 1)
                    UsedPct  = [Math]::Round((($di.TotalSize - $di.AvailableFreeSpace) * 100.0) / $di.TotalSize, 1)
                    FreePct  = [Math]::Round(($di.AvailableFreeSpace * 100.0) / $di.TotalSize, 1)
                }
            }
        }
    } catch { }

    if (-not $RuntimeCache.SmartMap -or ($TickIndex % 4 -eq 0)) {
        $smartMap = @{}
        try {
            foreach ($pd in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
                $devId = [string]$pd.DeviceId
                if ($devId -match '^\d+$') {
                    $tc = $null
                    try {
                        $rel = Get-StorageReliabilityCounter -PhysicalDisk $pd -ErrorAction SilentlyContinue
                        if ($rel -and $null -ne $rel.Temperature -and [int]$rel.Temperature -gt 0 -and [int]$rel.Temperature -lt 120) {
                            $tc = [int]$rel.Temperature
                        }
                    } catch { }
                    $smartMap[[int]$devId] = [PSCustomObject]@{
                        Health = [string]$pd.HealthStatus
                        TempC  = $tc
                    }
                }
            }
        } catch { }
        if (-not $RuntimeCache.SmartFailChecked) {
            try {
                $preds = @(Get-CimInstance -Namespace 'root\wmi' -ClassName 'MSStorageDriver_FailurePredictStatus' -ErrorAction SilentlyContinue)
                $RuntimeCache.PredictFails = @($preds | Where-Object { $_.PredictFailure -eq $true }).Count
            } catch { $RuntimeCache.PredictFails = $null }
            $RuntimeCache.SmartFailChecked = $true
        }
        $RuntimeCache.SmartMap = $smartMap
    }

    $diskRows = [System.Collections.Generic.List[PSCustomObject]]::new()
    foreach ($sd in @($StaticInfo.Disks)) {
        $sInfo = if ($RuntimeCache.SmartMap -and $RuntimeCache.SmartMap.ContainsKey($sd.DiskNumber)) { $RuntimeCache.SmartMap[$sd.DiskNumber] } else { $null }
        $hlth = if ($sInfo -and $sInfo.Health) { $sInfo.Health } else { $sd.Health }
        if ($RuntimeCache.PredictFails -gt 0) { $hlth = 'Failure Predicted' }
        $dTemp = if ($sInfo -and $null -ne $sInfo.TempC) { $sInfo.TempC } else { $sd.TempC }

        $totVol = 0.0; $freeVol = 0.0; $ltrTxt = ''
        if ($sd.Letters -and $sd.Letters.Count -gt 0) {
            $ltrTxt = ($sd.Letters -join ', ')
            foreach ($lt in $sd.Letters) {
                if ($drives.ContainsKey($lt)) {
                    $totVol += $drives[$lt].TotalGB
                    $freeVol += $drives[$lt].FreeGB
                }
            }
        } elseif ($StaticInfo.Disks.Count -eq 1 -and $drives.ContainsKey('C:')) {
            $ltrTxt = 'C:'
            $totVol = $drives['C:'].TotalGB
            $freeVol = $drives['C:'].FreeGB
        }
        $dTotal = if ($totVol -gt 0) { [Math]::Round($totVol, 1) } else { $sd.TotalGB }
        $dFree = if ($totVol -gt 0) { [Math]::Round($freeVol, 1) } else { $null }
        $dUsedPct = if ($totVol -gt 0) { [Math]::Round((($totVol - $freeVol) * 100.0) / $totVol, 1) } else { -1.0 }
        $dFreePct = if ($totVol -gt 0) { [Math]::Round(($freeVol * 100.0) / $totVol, 1) } else { -1.0 }

        $dState = Get-HardwareDashboardStatusColor -Component 'Disk' -HealthText $hlth -TempC $(if ($null -ne $dTemp) { [double]$dTemp } else { -999 }) -UsedPct $dUsedPct -FreePct $dFreePct
        [void]$diskRows.Add([PSCustomObject]@{
            DiskNumber  = $sd.DiskNumber
            Model       = $sd.Model
            MediaKind   = $sd.MediaKind
            Letters     = $ltrTxt
            Health      = $hlth
            TempC       = $dTemp
            TotalGB     = $dTotal
            FreeGB      = $dFree
            UsedPct     = $dUsedPct
            Status      = $dState
        })
    }

    # 5. Battery live % + Wear/Health + Cycle Count
    $battCharge = $null
    $battCharging = $false
    $battHealthPct = $null
    $battWearPct = $null
    $battCycles = $null
    if ($StaticInfo.HasBattery) {
        try {
            $wb = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($wb) {
                $battCharge = [int]$wb.EstimatedChargeRemaining
                $battCharging = ($wb.BatteryStatus -in 2, 6, 7, 8, 9)
            }
        } catch { }
        try {
            if ($StaticInfo.BatteryDesignCap -and $StaticInfo.BatteryDesignCap -gt 0) {
                $bfc = Get-CimInstance -Namespace 'root\wmi' -ClassName 'BatteryFullChargedCapacity' -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($bfc -and $bfc.FullChargedCapacity -gt 0) {
                    $hp = [Math]::Min(100.0, [Math]::Round(([double]$bfc.FullChargedCapacity * 100.0) / [double]$StaticInfo.BatteryDesignCap, 0))
                    $battHealthPct = $hp
                    $battWearPct = [Math]::Max(0.0, [Math]::Round(100.0 - $hp, 0))
                }
            }
        } catch { }
        try {
            $bcc = Get-CimInstance -Namespace 'root\wmi' -ClassName 'BatteryCycleCount' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($bcc -and $bcc.CycleCount -gt 0) { $battCycles = [int]$bcc.CycleCount }
        } catch { }
    }

    # 6. Ultra-fast .NET Network sampling (~3ms CPU per tick!)
    $netName = 'Not available'; $netIp = 'N/A'; $netSpeed = 'Not available'; $netUp = $false
    try {
        $vPat = 'Loopback|Hyper-V|Virtual|VMware|VirtualBox|vEthernet|WSL|Teredo|Bluetooth|Pseudo|TAP-|TUN'
        $allNics = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()
        $cand = $allNics | Where-Object {
            $_.OperationalStatus -eq 'Up' -and
            $_.NetworkInterfaceType -ne 'Loopback' -and
            $_.Description -notmatch $vPat
        }
        $picked = $null
        if ($StaticInfo.NetPrimaryAlias) {
            $picked = $cand | Where-Object { $_.Name -eq $StaticInfo.NetPrimaryAlias } | Select-Object -First 1
        }
        foreach ($nic in @($cand)) {
            if ($picked) { break }
            $ips = $nic.GetIPProperties().UnicastAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' }
            $ip4 = ($ips | Select-Object -First 1).Address.IPAddressToString
            if ($ip4 -and $ip4 -notlike '127.*' -and $ip4 -notlike '169.254.*') { $picked = $nic; break }
        }
        if ($picked) {
            $netName = "$($picked.Name) ($($picked.Description))"
            $ips = $picked.GetIPProperties().UnicastAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' }
            $ip4 = ($ips | Select-Object -First 1).Address.IPAddressToString
            if ($ip4) { $netIp = $ip4; $netUp = $true }
            if ($picked.Speed -ge 1000000000) {
                $netSpeed = "$([Math]::Round($picked.Speed / 1000000000.0, 1)) Gbps"
            } elseif ($picked.Speed -ge 1000000) {
                $netSpeed = "$([Math]::Round($picked.Speed / 1000000.0, 0)) Mbps"
            }
        }
    } catch { }

    $cpuState  = Get-HardwareDashboardStatusColor -Component 'CPU' -LoadPct $(if ($null -ne $cpuLoad) { $cpuLoad } else { -1 }) -TempC $(if ($null -ne $cpuTempC) { $cpuTempC } else { -999 })
    $memState  = Get-HardwareDashboardStatusColor -Component 'Memory' -UsedPct $(if ($null -ne $memUsedPct) { $memUsedPct } else { -1 })
    $gpuState  = Get-HardwareDashboardStatusColor -Component 'GPU' -TempC $(if ($null -ne $gpuTempC) { $gpuTempC } else { -999 }) -LoadPct $(if ($null -ne $gpuLoad) { $gpuLoad } else { -1 })
    $batState  = Get-HardwareDashboardStatusColor -Component 'Battery' -HasBattery:$StaticInfo.HasBattery -BatteryHealthPct $(if ($null -ne $battHealthPct) { $battHealthPct } else { -1 }) -BatteryChargePct $(if ($null -ne $battCharge) { $battCharge } else { -1 }) -BatteryCharging:$battCharging
    $netState  = Get-HardwareDashboardStatusColor -Component 'Network' -NetUp:$netUp -NetIp $netIp

    $allStates = @($cpuState, $memState, $gpuState, $netState) + $(if ($StaticInfo.HasBattery) { @($batState) } else { @() }) + @($diskRows | ForEach-Object { $_.Status })
    $overall = if ($allStates -contains 'Problem') { 'Problem' } elseif ($allStates -contains 'Warning') { 'Warning' } else { 'Healthy' }

    return [PSCustomObject]@{
        Timestamp         = (Get-Date).ToString('HH:mm:ss')
        OverallStatus     = $overall
        CpuLoadPct        = $cpuLoad
        CpuClockMhz       = $cpuClockMhz
        CpuTempC          = $cpuTempC
        CpuStatus         = $cpuState
        MemTotalGB        = $memTotalGb
        MemUsedGB         = $memUsedGb
        MemFreeGB         = $memFreeGb
        MemUsedPct        = $memUsedPct
        MemStatus         = $memState
        GpuTempC          = $gpuTempC
        GpuLoadPct        = $gpuLoad
        GpuStatus         = $gpuState
        BatteryChargePct  = $battCharge
        BatteryCharging   = $battCharging
        BatteryHealthPct  = $battHealthPct
        BatteryWearPct    = $battWearPct
        BatteryCycles     = $battCycles
        BatteryStatus     = $batState
        NetAdapter        = $netName
        NetSpeed          = $netSpeed
        NetIp             = $netIp
        NetStatus         = $netState
        Disks             = $diskRows.ToArray()
    }
}

function New-TechFlexHardwareDashboardView {
    [CmdletBinding()]
    param(
        [bool]$Hebrew = $false,
        [bool]$Light = $false,
        [string]$ModulesDir = '',
        [scriptblock]$ElevateAction = $null,
        [scriptblock]$LogCallback = $null
    )
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

    $xaml = @'
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Name="HwDashRoot">
    <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
    </Grid.RowDefinitions>

    <!-- Header -->
    <Grid Grid.Row="0" Margin="0,0,0,10">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <Border Grid.Column="0" Width="42" Height="42" CornerRadius="12" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center" Margin="0,0,12,0">
            <TextBlock Text="&#xE950;" FontFamily="Segoe MDL2 Assets" FontSize="19" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <StackPanel Grid.Column="1" VerticalAlignment="Center">
            <StackPanel Orientation="Horizontal">
                <TextBlock x:Name="TxtHwHeader" Text="Live Hardware Dashboard" FontSize="22" FontWeight="SemiBold" VerticalAlignment="Center"/>
                <Border x:Name="BadgeHwLive" CornerRadius="99" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" Padding="8,2" Margin="10,0,0,0" VerticalAlignment="Center">
                    <StackPanel Orientation="Horizontal">
                        <Ellipse x:Name="DotHwLive" Width="7" Height="7" Fill="#22C55E" Margin="0,0,5,0" VerticalAlignment="Center"/>
                        <TextBlock x:Name="TxtHwLiveBadge" Text="LIVE · 2.5s" FontSize="11" FontWeight="SemiBold" Foreground="#ECFDF5"/>
                    </StackPanel>
                </Border>
            </StackPanel>
            <TextBlock x:Name="TxtHwSubheader" Text="Real-time read-only telemetry: Storage SMART &amp; temperature, CPU, Memory, GPU, Motherboard/BIOS, Battery, and Network." FontSize="12.5" Foreground="{DynamicResource TextMuted}" Margin="0,2,0,0" TextWrapping="Wrap"/>
        </StackPanel>
        <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
            <Button x:Name="BtnHwTabMonitor" Style="{DynamicResource AccentButton}" Content="Live Hardware" Padding="11,7" Margin="0,0,6,0"/>
            <Button x:Name="BtnHwTabBench" Style="{DynamicResource FluentButton}" Content="Cinebench Stress" Padding="11,7" Margin="0,0,10,0"/>
            <Button x:Name="BtnHwElevate" Style="{DynamicResource FluentButton}" Content="Run Elevated" Padding="10,7" Margin="0,0,6,0" Visibility="Collapsed"/>
            <Button x:Name="BtnHwPause" Style="{DynamicResource FluentButton}" Content="Pause Live" Padding="10,7" Margin="0,0,6,0"/>
            <Button x:Name="BtnHwRefresh" Style="{DynamicResource AccentButton}" Content="Refresh Now" Padding="12,7"/>
        </StackPanel>
    </Grid>

    <!-- Overall Status + Standard-User Graceful Notice -->
    <Border x:Name="HwBanner" Grid.Row="1" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="#22C55E" BorderThickness="1" CornerRadius="10" Padding="12,8" Margin="0,0,0,10">
        <Grid>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <Ellipse x:Name="DotHwOverall" Width="10" Height="10" Fill="#22C55E" Margin="0,0,10,0" VerticalAlignment="Center"/>
            <TextBlock x:Name="TxtHwOverall" Grid.Column="1" Text="Checking hardware sensors..." FontSize="13" FontWeight="SemiBold" VerticalAlignment="Center" TextWrapping="Wrap"/>
            <TextBlock x:Name="TxtHwTimestamp" Grid.Column="2" Text="" FontSize="11.5" Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center" Margin="10,0,0,0"/>
        </Grid>
    </Border>

    <ScrollViewer x:Name="HwMonitorHost" Grid.Row="2" VerticalScrollBarVisibility="Auto">
        <StackPanel>
            <!-- Row 1: CPU, Memory, GPU with radial ring gauges & visual badges -->
            <UniformGrid Columns="3" Margin="0,0,0,10">
                <!-- CPU Card -->
                <Border x:Name="CardHwCpu" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="0,0,6,0">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,10,0">
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,7,0"><TextBlock Text="&#xE950;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                <TextBlock x:Name="LblHwCpuTitle" Text="Processor (CPU)" FontSize="13" FontWeight="Bold" VerticalAlignment="Center"/>
                                <Border x:Name="PillHwCpuStatus" CornerRadius="99" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtHwCpuStatus" Text="OK" FontSize="10" FontWeight="Bold" Foreground="#DCFCE7"/>
                                </Border>
                            </StackPanel>
                            <TextBlock x:Name="ValHwCpuModel" Text="--" FontSize="12" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Margin="0,0,0,5"/>
                            <TextBlock x:Name="ValHwCpuMeta" Text="--" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
                        </StackPanel>
                        <Grid Grid.Column="1" Width="56" Height="56" VerticalAlignment="Center" FlowDirection="LeftToRight">
                            <Ellipse Width="56" Height="56" Stroke="{DynamicResource BgInput}" StrokeThickness="5.5"/>
                            <Path x:Name="ArcHwCpu" Width="56" Height="56" Stroke="#22C55E" StrokeThickness="5.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                            <TextBlock x:Name="ValHwCpuLoad" Text="--" FontSize="12" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Grid>
                    </Grid>
                </Border>

                <!-- Memory Card -->
                <Border x:Name="CardHwMem" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="3,0,3,0">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,10,0">
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,7,0"><TextBlock Text="&#xE964;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                <TextBlock x:Name="LblHwMemTitle" Text="Memory (RAM)" FontSize="13" FontWeight="Bold" VerticalAlignment="Center"/>
                                <Border x:Name="PillHwMemStatus" CornerRadius="99" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtHwMemStatus" Text="OK" FontSize="10" FontWeight="Bold" Foreground="#DCFCE7"/>
                                </Border>
                            </StackPanel>
                            <TextBlock x:Name="ValHwMemMain" Text="--" FontSize="12" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Margin="0,0,0,5"/>
                            <TextBlock x:Name="ValHwMemMeta" Text="--" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
                        </StackPanel>
                        <Grid Grid.Column="1" Width="56" Height="56" VerticalAlignment="Center" FlowDirection="LeftToRight">
                            <Ellipse Width="56" Height="56" Stroke="{DynamicResource BgInput}" StrokeThickness="5.5"/>
                            <Path x:Name="ArcHwMem" Width="56" Height="56" Stroke="#22C55E" StrokeThickness="5.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                            <TextBlock x:Name="ValHwMemPct" Text="--" FontSize="12" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Grid>
                    </Grid>
                </Border>

                <!-- GPU Card -->
                <Border x:Name="CardHwGpu" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="6,0,0,0">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,8,0">
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,7,0"><TextBlock Text="&#xE7FC;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                <TextBlock x:Name="LblHwGpuTitle" Text="Graphics (GPU)" FontSize="13" FontWeight="Bold" VerticalAlignment="Center"/>
                                <Border x:Name="PillHwGpuStatus" CornerRadius="99" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtHwGpuStatus" Text="OK" FontSize="10" FontWeight="Bold" Foreground="#DCFCE7"/>
                                </Border>
                            </StackPanel>
                            <TextBlock x:Name="ValHwGpuModel" Text="--" FontSize="12" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Margin="0,0,0,4"/>
                            <TextBlock x:Name="ValHwGpuDriver" Text="--" FontSize="11.5" Foreground="{DynamicResource TextPrimary}" Margin="0,0,0,3" TextTrimming="CharacterEllipsis"/>
                            <TextBlock x:Name="ValHwGpuSensors" Text="--" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
                        </StackPanel>
                        <Border Grid.Column="1" Width="54" Height="48" CornerRadius="12" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" VerticalAlignment="Center" FlowDirection="LeftToRight">
                            <Canvas Width="42" Height="34">
                                <Rectangle Canvas.Left="2" Canvas.Top="4" Width="38" Height="22" RadiusX="4" RadiusY="4" Fill="#0F172A" Stroke="#6366F1" StrokeThickness="1.5"/>
                                <Ellipse Canvas.Left="6" Canvas.Top="8" Width="13" Height="13" Stroke="#38BDF8" StrokeThickness="1.6" Fill="#1E293B"/>
                                <Ellipse Canvas.Left="10.5" Canvas.Top="12.5" Width="4" Height="4" Fill="#38BDF8"/>
                                <Ellipse Canvas.Left="23" Canvas.Top="8" Width="13" Height="13" Stroke="#38BDF8" StrokeThickness="1.6" Fill="#1E293B"/>
                                <Ellipse Canvas.Left="27.5" Canvas.Top="12.5" Width="4" Height="4" Fill="#38BDF8"/>
                                <Rectangle Canvas.Left="8" Canvas.Top="27" Width="16" Height="3" RadiusX="1" RadiusY="1" Fill="#F59E0B"/>
                                <Rectangle Canvas.Left="27" Canvas.Top="27" Width="7" Height="3" RadiusX="1" RadiusY="1" Fill="#F59E0B"/>
                            </Canvas>
                        </Border>
                    </Grid>
                </Border>
            </UniformGrid>

            <!-- Row 2: Motherboard/BIOS, Battery, Network -->
            <UniformGrid Columns="3" Margin="0,0,0,10">
                <!-- Motherboard + BIOS Card -->
                <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="0,0,6,0">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,8,0">
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,7,0"><TextBlock Text="&#xE7F4;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                <TextBlock x:Name="LblHwBoardTitle" Text="Motherboard &amp; BIOS" FontSize="13" FontWeight="Bold" VerticalAlignment="Center"/>
                            </StackPanel>
                            <TextBlock x:Name="ValHwBoardModel" Text="--" FontSize="12" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Margin="0,0,0,4"/>
                            <TextBlock x:Name="ValHwBiosVer" Text="--" FontSize="11.5" Foreground="{DynamicResource TextPrimary}" TextWrapping="Wrap" Margin="0,0,0,2"/>
                            <TextBlock x:Name="ValHwBiosDate" Text="--" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
                        </StackPanel>
                        <Border Grid.Column="1" Width="48" Height="48" CornerRadius="12" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" VerticalAlignment="Center">
                            <Canvas Width="32" Height="32">
                                <Rectangle Canvas.Left="4" Canvas.Top="4" Width="24" Height="24" RadiusX="3" RadiusY="3" Stroke="#38BDF8" StrokeThickness="1.8" Fill="#0F172A"/>
                                <Rectangle Canvas.Left="10" Canvas.Top="10" Width="12" Height="12" RadiusX="2" RadiusY="2" Fill="#38BDF8"/>
                                <Line X1="9" Y1="2" X2="9" Y2="4" Stroke="#38BDF8" StrokeThickness="1.8"/>
                                <Line X1="16" Y1="2" X2="16" Y2="4" Stroke="#38BDF8" StrokeThickness="1.8"/>
                                <Line X1="23" Y1="2" X2="23" Y2="4" Stroke="#38BDF8" StrokeThickness="1.8"/>
                                <Line X1="9" Y1="28" X2="9" Y2="30" Stroke="#38BDF8" StrokeThickness="1.8"/>
                                <Line X1="16" Y1="28" X2="16" Y2="30" Stroke="#38BDF8" StrokeThickness="1.8"/>
                                <Line X1="23" Y1="28" X2="23" Y2="30" Stroke="#38BDF8" StrokeThickness="1.8"/>
                            </Canvas>
                        </Border>
                    </Grid>
                </Border>

                <!-- Battery Card -->
                <Border x:Name="CardHwBatt" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="3,0,3,0">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,10,0">
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,7,0"><TextBlock Text="&#xE83F;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                <TextBlock x:Name="LblHwBattTitle" Text="Battery (Laptop)" FontSize="13" FontWeight="Bold" VerticalAlignment="Center"/>
                                <Border x:Name="PillHwBattStatus" CornerRadius="99" Background="#1E293B" BorderBrush="#475569" BorderThickness="1" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtHwBattStatus" Text="N/A" FontSize="10" FontWeight="Bold" Foreground="#94A3B8"/>
                                </Border>
                            </StackPanel>
                            <TextBlock x:Name="ValHwBattState" Text="--" FontSize="12" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Margin="0,0,0,4"/>
                            <TextBlock x:Name="ValHwBattMeta" Text="--" FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
                        </StackPanel>
                        <Grid Grid.Column="1" Width="56" Height="56" VerticalAlignment="Center" FlowDirection="LeftToRight">
                            <Ellipse Width="56" Height="56" Stroke="{DynamicResource BgInput}" StrokeThickness="5.5"/>
                            <Path x:Name="ArcHwBatt" Width="56" Height="56" Stroke="#64748B" StrokeThickness="5.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                            <TextBlock x:Name="ValHwBattPct" Text="--" FontSize="11.5" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Grid>
                    </Grid>
                </Border>

                <!-- Network Card -->
                <Border x:Name="CardHwNet" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="13,11" Margin="6,0,0,0">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,8,0">
                            <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                <Border Width="26" Height="26" CornerRadius="7" Background="{DynamicResource AccentSoft}" Margin="0,0,7,0"><TextBlock Text="&#xE774;" FontFamily="Segoe MDL2 Assets" FontSize="13" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                                <TextBlock x:Name="LblHwNetTitle" Text="Active Network" FontSize="13" FontWeight="Bold" VerticalAlignment="Center"/>
                                <Border x:Name="PillHwNetStatus" CornerRadius="99" Background="#064E3B" BorderBrush="#22C55E" BorderThickness="1" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                    <TextBlock x:Name="TxtHwNetStatus" Text="UP" FontSize="10" FontWeight="Bold" Foreground="#DCFCE7"/>
                                </Border>
                            </StackPanel>
                            <TextBlock x:Name="ValHwNetAdapter" Text="--" FontSize="12" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Margin="0,0,0,4"/>
                            <TextBlock x:Name="ValHwNetSpeed" Text="--" FontSize="11.5" Foreground="{DynamicResource TextPrimary}" Margin="0,0,0,2"/>
                            <TextBlock x:Name="ValHwNetIp" Text="--" FontSize="11.5" Foreground="{DynamicResource TextMuted}" FlowDirection="LeftToRight" HorizontalAlignment="Left"/>
                        </StackPanel>
                        <Border Grid.Column="1" Width="54" Height="48" CornerRadius="12" Background="{DynamicResource BgInput}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" VerticalAlignment="Center" FlowDirection="LeftToRight">
                            <Canvas Width="38" Height="34">
                                <Rectangle Canvas.Left="4" Canvas.Top="21" Width="6" Height="8" RadiusX="2" RadiusY="2" Fill="#22C55E"/>
                                <Rectangle Canvas.Left="12" Canvas.Top="16" Width="6" Height="13" RadiusX="2" RadiusY="2" Fill="#22C55E"/>
                                <Rectangle Canvas.Left="20" Canvas.Top="11" Width="6" Height="18" RadiusX="2" RadiusY="2" Fill="#38BDF8"/>
                                <Rectangle Canvas.Left="28" Canvas.Top="5" Width="6" Height="24" RadiusX="2" RadiusY="2" Fill="#38BDF8"/>
                            </Canvas>
                        </Border>
                    </Grid>
                </Border>
            </UniformGrid>

            <!-- Row 3: Physical Storage & SMART Disks with custom vector drive illustrations -->
            <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="12" Padding="14,12">
                <StackPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                        <Border Width="28" Height="28" CornerRadius="8" Background="{DynamicResource AccentSoft}" Margin="0,0,8,0"><TextBlock Text="&#xEDA2;" FontFamily="Segoe MDL2 Assets" FontSize="14" Foreground="{DynamicResource AccentBrush}" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                        <TextBlock x:Name="LblHwDisksTitle" Text="Physical Storage &amp; SMART Health" FontSize="14" FontWeight="Bold" VerticalAlignment="Center"/>
                    </StackPanel>
                    <StackPanel x:Name="PnlHwDisks"/>
                </StackPanel>
            </Border>
        </StackPanel>
    </ScrollViewer>
    <Border x:Name="HwBenchHost" Grid.Row="2" Visibility="Collapsed"/>
</Grid>
'@

    $rootEl = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new([xml]$xaml))
    $c = @{}
    foreach ($n in @(
        'HwDashRoot', 'HwMonitorHost', 'HwBenchHost', 'TxtHwHeader', 'TxtHwSubheader', 'BadgeHwLive', 'DotHwLive', 'TxtHwLiveBadge',
        'BtnHwTabMonitor', 'BtnHwTabBench', 'BtnHwElevate', 'BtnHwPause', 'BtnHwRefresh', 'HwBanner', 'DotHwOverall', 'TxtHwOverall', 'TxtHwTimestamp',
        'LblHwCpuTitle', 'PillHwCpuStatus', 'TxtHwCpuStatus', 'ValHwCpuModel', 'ValHwCpuLoad', 'ArcHwCpu', 'ValHwCpuMeta',
        'LblHwMemTitle', 'PillHwMemStatus', 'TxtHwMemStatus', 'ValHwMemMain', 'ValHwMemPct', 'ArcHwMem', 'ValHwMemMeta',
        'LblHwGpuTitle', 'PillHwGpuStatus', 'TxtHwGpuStatus', 'ValHwGpuModel', 'ValHwGpuDriver', 'ValHwGpuSensors',
        'LblHwBoardTitle', 'ValHwBoardModel', 'ValHwBiosVer', 'ValHwBiosDate',
        'LblHwBattTitle', 'PillHwBattStatus', 'TxtHwBattStatus', 'ValHwBattState', 'ValHwBattPct', 'ArcHwBatt', 'ValHwBattMeta',
        'LblHwNetTitle', 'PillHwNetStatus', 'TxtHwNetStatus', 'ValHwNetAdapter', 'ValHwNetSpeed', 'ValHwNetIp',
        'LblHwDisksTitle', 'PnlHwDisks'
    )) { $c[$n] = $rootEl.FindName($n) }

    $st = @{
        RootEl        = $rootEl
        C             = $c
        LangHe        = [bool]$Hebrew
        Light         = [bool]$Light
        ModulesDir    = $ModulesDir
        Active        = $false
        Paused        = $false
        Busy          = $false
        StaticInfo    = $null
        TickCount     = 0
        LastRender    = $null
        WorkerRS      = $null
        BgPS          = $null
        BgHandle      = $null
    }

    $st['T'] = { param([string]$En, [string]$He) if ($st['LangHe']) { $He } else { $En } }.GetNewClosure()
    $st['NA'] = { & $st['T'] 'Not available' 'לא זמין' }.GetNewClosure()
    $st['Brush'] = { param([string]$Hex) [System.Windows.Media.BrushConverter]::new().ConvertFromString($Hex) }.GetNewClosure()

    $st['SetStatusPill'] = {
        param($pillBorder, $pillText, [string]$StateName)
        $cols = Get-HardwareStatusBadgeStyle $StateName -Light:([bool]$st['Light'])
        $pillBorder.Background = & $st['Brush'] $cols[0]
        $pillBorder.BorderBrush = & $st['Brush'] $cols[1]
        $pillText.Foreground = & $st['Brush'] $cols[2]
        $pillText.Text = switch ($StateName) {
            'Problem'     { & $st['T'] 'Problem' 'בעיה' }
            'Warning'     { & $st['T'] 'Warning' 'אזהרה' }
            'Unavailable' { & $st['T'] 'N/A' 'ללא' }
            default       { & $st['T'] 'Healthy' 'תקין' }
        }
    }.GetNewClosure()

    # Builds a custom crisp vector graphic per drive type (NVMe M.2 stick, 2.5" SSD, Spinning HDD, or USB flash)
    $st['NewDriveArtwork'] = {
        param([string]$MediaKind, [string]$HexAccent)
        $wrap = [System.Windows.Controls.Border]::new()
        $wrap.Width = 52; $wrap.Height = 52; $wrap.CornerRadius = [System.Windows.CornerRadius]::new(11)
        $wrap.BorderThickness = [System.Windows.Thickness]::new(1.5)
        $wrap.BorderBrush = & $st['Brush'] $HexAccent
        $wrap.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'BgSurfaceAlt')

        $cv = [System.Windows.Controls.Canvas]::new(); $cv.Width = 38; $cv.Height = 38
        $br = & $st['Brush'] $HexAccent
        $chipBr = & $st['Brush'] '#38BDF8'
        $goldBr = & $st['Brush'] '#FBBF24'

        if ($MediaKind -match 'NVMe') {
            # M.2 NVMe circuit stick with gold edge pins and controller/NAND packages
            $pcb = [System.Windows.Shapes.Rectangle]::new(); $pcb.Width = 32; $pcb.Height = 16; $pcb.RadiusX = 2; $pcb.RadiusY = 2
            $pcb.Stroke = $br; $pcb.StrokeThickness = 1.5; $pcb.Fill = & $st['Brush'] '#0F172A'
            [System.Windows.Controls.Canvas]::SetLeft($pcb, 3); [System.Windows.Controls.Canvas]::SetTop($pcb, 11)
            $nand1 = [System.Windows.Shapes.Rectangle]::new(); $nand1.Width = 8; $nand1.Height = 9; $nand1.RadiusX = 1; $nand1.RadiusY = 1; $nand1.Fill = $chipBr
            [System.Windows.Controls.Canvas]::SetLeft($nand1, 7); [System.Windows.Controls.Canvas]::SetTop($nand1, 14.5)
            $nand2 = [System.Windows.Shapes.Rectangle]::new(); $nand2.Width = 8; $nand2.Height = 9; $nand2.RadiusX = 1; $nand2.RadiusY = 1; $nand2.Fill = $chipBr
            [System.Windows.Controls.Canvas]::SetLeft($nand2, 17); [System.Windows.Controls.Canvas]::SetTop($nand2, 14.5)
            $pins = [System.Windows.Shapes.Rectangle]::new(); $pins.Width = 5; $pins.Height = 10; $pins.Fill = $goldBr
            [System.Windows.Controls.Canvas]::SetLeft($pins, 28); [System.Windows.Controls.Canvas]::SetTop($pins, 14)
            [void]$cv.Children.Add($pcb); [void]$cv.Children.Add($nand1); [void]$cv.Children.Add($nand2); [void]$cv.Children.Add($pins)
        } elseif ($MediaKind -match 'HDD') {
            # Traditional HDD chassis with magnetic platter + actuator arm
            $box = [System.Windows.Shapes.Rectangle]::new(); $box.Width = 26; $box.Height = 32; $box.RadiusX = 3; $box.RadiusY = 3
            $box.Stroke = $br; $box.StrokeThickness = 1.5; $box.Fill = & $st['Brush'] '#0F172A'
            [System.Windows.Controls.Canvas]::SetLeft($box, 6); [System.Windows.Controls.Canvas]::SetTop($box, 3)
            $plat = [System.Windows.Shapes.Ellipse]::new(); $plat.Width = 18; $plat.Height = 18; $plat.Stroke = $chipBr; $plat.StrokeThickness = 1.6; $plat.Fill = & $st['Brush'] '#1E293B'
            [System.Windows.Controls.Canvas]::SetLeft($plat, 10); [System.Windows.Controls.Canvas]::SetTop($plat, 6)
            $hub = [System.Windows.Shapes.Ellipse]::new(); $hub.Width = 5; $hub.Height = 5; $hub.Fill = $br
            [System.Windows.Controls.Canvas]::SetLeft($hub, 16.5); [System.Windows.Controls.Canvas]::SetTop($hub, 12.5)
            $arm = [System.Windows.Shapes.Line]::new(); $arm.X1 = 11; $arm.Y1 = 29; $arm.X2 = 20; $arm.Y2 = 21; $arm.Stroke = $goldBr; $arm.StrokeThickness = 2
            [void]$cv.Children.Add($box); [void]$cv.Children.Add($plat); [void]$cv.Children.Add($hub); [void]$cv.Children.Add($arm)
        } else {
            # Solid-State Drive (2.5" SATA / Flash) with status LED bar
            $box = [System.Windows.Shapes.Rectangle]::new(); $box.Width = 28; $box.Height = 28; $box.RadiusX = 4; $box.RadiusY = 4
            $box.Stroke = $br; $box.StrokeThickness = 1.6; $box.Fill = & $st['Brush'] '#0F172A'
            [System.Windows.Controls.Canvas]::SetLeft($box, 5); [System.Windows.Controls.Canvas]::SetTop($box, 5)
            $core = [System.Windows.Shapes.Rectangle]::new(); $core.Width = 14; $core.Height = 10; $core.RadiusX = 2; $core.RadiusY = 2; $core.Fill = $chipBr
            [System.Windows.Controls.Canvas]::SetLeft($core, 12); [System.Windows.Controls.Canvas]::SetTop($core, 11)
            $led = [System.Windows.Shapes.Rectangle]::new(); $led.Width = 12; $led.Height = 3; $led.RadiusX = 1.5; $led.RadiusY = 1.5; $led.Fill = $br
            [System.Windows.Controls.Canvas]::SetLeft($led, 13); [System.Windows.Controls.Canvas]::SetTop($led, 25)
            [void]$cv.Children.Add($box); [void]$cv.Children.Add($core); [void]$cv.Children.Add($led)
        }
        $wrap.Child = $cv
        return $wrap
    }.GetNewClosure()

    $st['ApplyRender'] = {
        param($static, $live)
        if (-not $static -or -not $live) { return }
        $st['LastRender'] = @{ Static = $static; Live = $live }
        $c = $st['C']; $na = & $st['NA']; $light = [bool]$st['Light']

        # Banner + Timestamp + Admin notice
        $ovColor = Get-HardwareStatusHex $live.OverallStatus -Light:$light
        $ovBrush = & $st['Brush'] $ovColor
        $c.HwBanner.BorderBrush = $ovBrush
        $c.DotHwOverall.Fill = $ovBrush
        $ovMsg = switch ($live.OverallStatus) {
            'Problem' { & $st['T'] 'Attention required — one or more hardware thresholds exceeded!' 'נדרשת תשומת לב — נמצאה חריגה או אזהרת חומרה קריטית!' }
            'Warning' { & $st['T'] 'Warning — elevated temperature, memory/disk usage, or battery wear detected.' 'אזהרה — זוהתה טמפרטורה גבוהה, עומס זיכרון/אחסון או שחיקת סוללה.' }
            default   { & $st['T'] 'All detected hardware sensors look healthy.' 'כל רכיבי החומרה והחיישנים נראים תקינים.' }
        }
        if (-not $static.IsAdmin) {
            $ovMsg += (& $st['T'] '  (Standard user — some thermal/SMART sensors may read Not available)' '  (משתמש רגיל — חלק מחיישני טמפרטורה/SMART עשויים להציג לא זמין)')
            $c.BtnHwElevate.Visibility = 'Visible'
        } else {
            $c.BtnHwElevate.Visibility = 'Collapsed'
        }
        $c.TxtHwOverall.Text = $ovMsg
        $c.TxtHwTimestamp.Text = (& $st['T'] "Updated $($live.Timestamp)" "עודכן $($live.Timestamp)")

        # CPU
        $cpuHex = Get-HardwareStatusHex $live.CpuStatus -Light:$light
        & $st['SetStatusPill'] $c.PillHwCpuStatus $c.TxtHwCpuStatus $live.CpuStatus
        $c.ArcHwCpu.Stroke = & $st['Brush'] $cpuHex
        $c.ArcHwCpu.Data = New-HardwareArcGeometry -Percent $(if ($null -ne $live.CpuLoadPct) { $live.CpuLoadPct } else { 0 })
        $c.ValHwCpuModel.Text = $static.CpuModel
        $c.ValHwCpuLoad.Text = if ($null -ne $live.CpuLoadPct) { "$($live.CpuLoadPct)%" } else { $na }
        $clkTxt = if ($live.CpuClockMhz -gt 0) { "$([Math]::Round($live.CpuClockMhz / 1000.0, 2)) GHz" } else { $na }
        $tempTxt = if ($null -ne $live.CpuTempC) { "$($live.CpuTempC) °C" } else { $na }
        $coreTxt = if ($static.CpuCores -gt 0) { "$($static.CpuCores)C/$($static.CpuThreads)T" } else { "$($static.CpuThreads)T" }
        $c.ValHwCpuMeta.Text = (& $st['T'] "Clock: $clkTxt  ·  Temp: $tempTxt`nCores: $coreTxt" "תדר: $clkTxt  ·  טמפ': $tempTxt`nליבות: $coreTxt")

        # Memory
        $memHex = Get-HardwareStatusHex $live.MemStatus -Light:$light
        & $st['SetStatusPill'] $c.PillHwMemStatus $c.TxtHwMemStatus $live.MemStatus
        $c.ArcHwMem.Stroke = & $st['Brush'] $memHex
        $c.ArcHwMem.Data = New-HardwareArcGeometry -Percent $(if ($null -ne $live.MemUsedPct) { $live.MemUsedPct } else { 0 })
        $c.ValHwMemMain.Text = if ($null -ne $live.MemTotalGB) {
            (& $st['T'] "Used: $($live.MemUsedGB) / $($live.MemTotalGB) GB" "בשימוש: $($live.MemUsedGB) / $($live.MemTotalGB) GB")
        } else { $na }
        $c.ValHwMemPct.Text = if ($null -ne $live.MemUsedPct) { "$($live.MemUsedPct)%" } else { $na }
        $spdTxt = if ($static.MemSpeedMhz -gt 0) { "$($static.MemSpeedMhz) MHz" } else { $na }
        $slotTxt = if ($static.MemSlotsTotal -gt 0) { "$($static.MemSlotsUsed)/$($static.MemSlotsTotal)" } elseif ($static.MemSlotsUsed -gt 0) { "$($static.MemSlotsUsed)" } else { $na }
        $freeM = if ($null -ne $live.MemFreeGB) { "$($live.MemFreeGB) GB" } else { $na }
        $c.ValHwMemMeta.Text = (& $st['T'] "Free: $freeM  ·  Speed: $spdTxt`nSlots used: $slotTxt" "פנוי: $freeM  ·  מהירות: $spdTxt`nחריצים: $slotTxt")

        # GPU
        & $st['SetStatusPill'] $c.PillHwGpuStatus $c.TxtHwGpuStatus $live.GpuStatus
        $c.ValHwGpuModel.Text = $static.GpuModel
        $c.ValHwGpuDriver.Text = (& $st['T'] "Driver: $($static.GpuDriver)" "דרייבר: $($static.GpuDriver)")
        $gTemp = if ($null -ne $live.GpuTempC) { "$($live.GpuTempC) °C" } else { $na }
        $gLoad = if ($null -ne $live.GpuLoadPct) { "$($live.GpuLoadPct)%" } else { $na }
        $gVram = if ($null -ne $static.GpuVramGB) { " · $($static.GpuVramGB) GB" } else { '' }
        $c.ValHwGpuSensors.Text = (& $st['T'] "Load: $gLoad · Temp: $gTemp$gVram" "עומס: $gLoad · טמפ': $gTemp$gVram")

        # Motherboard + BIOS
        $c.ValHwBoardModel.Text = $static.BoardModel
        $c.ValHwBiosVer.Text = (& $st['T'] "BIOS: $($static.BiosVersion)" "גרסת BIOS: $($static.BiosVersion)")
        $fwNote = if ($static.FirmwareType) { " · $($static.FirmwareType)" } else { '' }
        $c.ValHwBiosDate.Text = (& $st['T'] "BIOS Date: $($static.BiosDate)$fwNote" "תאריך BIOS: $($static.BiosDate)$fwNote")

        # Battery
        $batHex = Get-HardwareStatusHex $live.BatteryStatus -Light:$light
        & $st['SetStatusPill'] $c.PillHwBattStatus $c.TxtHwBattStatus $live.BatteryStatus
        $c.ArcHwBatt.Stroke = & $st['Brush'] $batHex
        if (-not $static.HasBattery) {
            $c.ArcHwBatt.Data = New-HardwareArcGeometry -Percent 0
            $c.ValHwBattState.Text = & $st['T'] 'Not available (Desktop / No battery)' 'לא זמין (מחשב נייח / ללא סוללה)'
            $c.ValHwBattPct.Text = 'N/A'
            $c.ValHwBattMeta.Text = & $st['T'] "Health: $na · Cycles: $na" "בריאות: $na · מחזורים: $na"
        } else {
            $c.ArcHwBatt.Data = New-HardwareArcGeometry -Percent $(if ($null -ne $live.BatteryChargePct) { $live.BatteryChargePct } else { 0 })
            $c.ValHwBattState.Text = if ($live.BatteryCharging) { & $st['T'] 'Charging / On AC' 'בטעינה / מחובר לחשמל' } else { & $st['T'] 'Discharging (On Battery)' 'פורק (על סוללה)' }
            $c.ValHwBattPct.Text = if ($null -ne $live.BatteryChargePct) { "$($live.BatteryChargePct)%" } else { $na }
            $bhTxt = if ($null -ne $live.BatteryHealthPct) { "$($live.BatteryHealthPct)% ($($live.BatteryWearPct)% wear)" } else { $na }
            $bcTxt = if ($null -ne $live.BatteryCycles) { "$($live.BatteryCycles)" } else { $na }
            $c.ValHwBattMeta.Text = (& $st['T'] "Health: $bhTxt · Cycles: $bcTxt" "בריאות: $bhTxt · מחזורים: $bcTxt")
        }

        # Network
        & $st['SetStatusPill'] $c.PillHwNetStatus $c.TxtHwNetStatus $live.NetStatus
        $c.ValHwNetAdapter.Text = $live.NetAdapter
        $c.ValHwNetSpeed.Text = (& $st['T'] "Link speed: $($live.NetSpeed)" "מהירות חיבור: $($live.NetSpeed)")
        $c.ValHwNetIp.Text = (& $st['T'] "IP: $($live.NetIp)" "IP: $($live.NetIp)")

        # Physical Disks with Drive Illustrations + Health/Temp Pill Badges + Space Bar
        $c.PnlHwDisks.Children.Clear()
        foreach ($dk in @($live.Disks)) {
            $dkHex = Get-HardwareStatusHex $dk.Status -Light:$light
            $dkBr = & $st['Brush'] $dkHex
            $dkCols = Get-HardwareStatusBadgeStyle $dk.Status -Light:$light

            $card = [System.Windows.Controls.Border]::new()
            $card.CornerRadius = [System.Windows.CornerRadius]::new(11)
            $card.BorderThickness = [System.Windows.Thickness]::new(1)
            $card.Padding = [System.Windows.Thickness]::new(12, 10, 12, 10)
            $card.Margin = [System.Windows.Thickness]::new(0, 0, 0, 8)
            $card.BorderBrush = $dkBr
            $card.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'BgInput')

            $g = [System.Windows.Controls.Grid]::new()
            $c1 = [System.Windows.Controls.ColumnDefinition]::new(); $c1.Width = 'Auto'
            $c2 = [System.Windows.Controls.ColumnDefinition]::new(); $c2.Width = '*'
            $c3 = [System.Windows.Controls.ColumnDefinition]::new(); $c3.Width = [System.Windows.GridLength]::new(240)
            [void]$g.ColumnDefinitions.Add($c1); [void]$g.ColumnDefinitions.Add($c2); [void]$g.ColumnDefinitions.Add($c3)

            # Custom Drive Graphic Illustration (NVMe stick / SSD / HDD platter)
            $art = & $st['NewDriveArtwork'] $dk.MediaKind $dkHex
            $art.Margin = [System.Windows.Thickness]::new(0, 0, 12, 0)
            [System.Windows.Controls.Grid]::SetColumn($art, 0); [void]$g.Children.Add($art)

            $midStack = [System.Windows.Controls.StackPanel]::new(); $midStack.VerticalAlignment = 'Center'
            $topLine = [System.Windows.Controls.WrapPanel]::new()
            $mTxt = [System.Windows.Controls.TextBlock]::new(); $mTxt.Text = "$($dk.Model)  "; $mTxt.FontWeight = 'Bold'; $mTxt.FontSize = 13; $mTxt.VerticalAlignment = 'Center'
            $mTxt.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextPrimary')

            $typePill = [System.Windows.Controls.Border]::new(); $typePill.CornerRadius = '6'; $typePill.Padding = '7,2'; $typePill.Margin = '0,0,6,0'; $typePill.VerticalAlignment = 'Center'
            $typePill.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'AccentSoft')
            $typeLbl = [System.Windows.Controls.TextBlock]::new(); $typeLbl.Text = "$($dk.MediaKind)$(if($dk.Letters){" · $($dk.Letters)"})"; $typeLbl.FontSize = 11; $typeLbl.FontWeight = 'SemiBold'
            $typeLbl.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'AccentBrush')
            $typePill.Child = $typeLbl
            [void]$topLine.Children.Add($mTxt); [void]$topLine.Children.Add($typePill)

            # Visual SMART Health Pill + Temp Pill
            $badgeRow = [System.Windows.Controls.WrapPanel]::new(); $badgeRow.Margin = '0,5,0,0'
            $hPill = [System.Windows.Controls.Border]::new(); $hPill.CornerRadius = '99'; $hPill.BorderThickness = '1'; $hPill.Padding = '8,2'; $hPill.Margin = '0,0,8,0'
            $hPill.Background = & $st['Brush'] $dkCols[0]; $hPill.BorderBrush = & $st['Brush'] $dkCols[1]
            $hSp = [System.Windows.Controls.StackPanel]::new(); $hSp.Orientation = 'Horizontal'
            $hIcon = [System.Windows.Controls.TextBlock]::new(); $hIcon.FontFamily = 'Segoe MDL2 Assets'; $hIcon.FontSize = 11; $hIcon.Margin = '0,0,5,0'; $hIcon.VerticalAlignment = 'Center'
            $hIcon.Foreground = & $st['Brush'] $dkCols[2]
            $hIcon.Text = switch ($dk.Status) { 'Problem' { [string][char]0xEA39 } 'Warning' { [string][char]0xE7BA } default { [string][char]0xEA18 } }
            $hLbl = [System.Windows.Controls.TextBlock]::new(); $hLbl.FontSize = 11; $hLbl.FontWeight = 'SemiBold'; $hLbl.Foreground = & $st['Brush'] $dkCols[2]
            $hlthDisp = switch -Regex ($dk.Health) {
                '^Healthy$' { & $st['T'] 'Healthy' 'תקין' }
                '^Warning$' { & $st['T'] 'Warning' 'אזהרה' }
                'Fail|Unhealthy' { & $st['T'] 'Problem' 'תקלה' }
                default { $dk.Health }
            }
            $hLbl.Text = "SMART: $hlthDisp"
            [void]$hSp.Children.Add($hIcon); [void]$hSp.Children.Add($hLbl); $hPill.Child = $hSp

            $tState = if ($null -ne $dk.TempC -and $dk.TempC -ge 60) { 'Problem' } elseif ($null -ne $dk.TempC -and $dk.TempC -ge 50) { 'Warning' } elseif ($null -ne $dk.TempC) { 'Healthy' } else { 'Unavailable' }
            $tCols = Get-HardwareStatusBadgeStyle $tState -Light:$light
            $tPill = [System.Windows.Controls.Border]::new(); $tPill.CornerRadius = '99'; $tPill.BorderThickness = '1'; $tPill.Padding = '8,2'
            $tPill.Background = & $st['Brush'] $tCols[0]; $tPill.BorderBrush = & $st['Brush'] $tCols[1]
            $tLbl = [System.Windows.Controls.TextBlock]::new(); $tLbl.FontSize = 11; $tLbl.FontWeight = 'SemiBold'; $tLbl.Foreground = & $st['Brush'] $tCols[2]
            $dtTemp = if ($null -ne $dk.TempC) { "$($dk.TempC) °C" } else { $na }
            $tLbl.Text = (& $st['T'] "Temp: $dtTemp" "טמפ': $dtTemp")
            $tPill.Child = $tLbl

            [void]$badgeRow.Children.Add($hPill); [void]$badgeRow.Children.Add($tPill)
            [void]$midStack.Children.Add($topLine); [void]$midStack.Children.Add($badgeRow)
            [System.Windows.Controls.Grid]::SetColumn($midStack, 1); [void]$g.Children.Add($midStack)

            # Right column: Clear Capacity Graph Bar + Used/Free Stats
            $rightStack = [System.Windows.Controls.StackPanel]::new(); $rightStack.VerticalAlignment = 'Center'
            $spTxt = [System.Windows.Controls.TextBlock]::new(); $spTxt.FontSize = 12; $spTxt.FontWeight = 'SemiBold'; $spTxt.HorizontalAlignment = 'Right'
            $spTxt.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextPrimary')
            $spTxt.Text = if ($null -ne $dk.FreeGB) {
                (& $st['T'] "Free: $($dk.FreeGB) GB / $($dk.TotalGB) GB" "פנוי: $($dk.FreeGB) GB מתוך $($dk.TotalGB) GB")
            } else { "$($dk.TotalGB) GB" }
            $pb = [System.Windows.Controls.ProgressBar]::new(); $pb.Height = 9; $pb.Minimum = 0; $pb.Maximum = 100
            $pb.Value = if ($dk.UsedPct -ge 0) { $dk.UsedPct } else { 0 }; $pb.Foreground = $dkBr; $pb.BorderThickness = '0'; $pb.Margin = '0,5,0,3'
            $pb.SetResourceReference([System.Windows.Controls.ProgressBar]::BackgroundProperty, 'BgSurfaceAlt')
            $pctSub = [System.Windows.Controls.TextBlock]::new(); $pctSub.FontSize = 10.5; $pctSub.HorizontalAlignment = 'Right'
            $pctSub.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextMuted')
            $pctSub.Text = if ($dk.UsedPct -ge 0) { (& $st['T'] "$($dk.UsedPct)% used" "$($dk.UsedPct)% בשימוש") } else { '' }
            [void]$rightStack.Children.Add($spTxt); [void]$rightStack.Children.Add($pb); [void]$rightStack.Children.Add($pctSub)
            [System.Windows.Controls.Grid]::SetColumn($rightStack, 2); [void]$g.Children.Add($rightStack)

            $card.Child = $g
            [void]$c.PnlHwDisks.Children.Add($card)
        }
    }.GetNewClosure()

    $st['SampleOnce'] = {
        param([switch]$ForceStatic)
        if (-not $st['Active'] -or $st['Busy']) { return }
        $st['Busy'] = $true
        if ($ForceStatic) { $st['StaticInfo'] = $null; $st['TickCount'] = 0 }
        $st['TickCount']++

        if (-not $st['WorkerRS']) {
            $rs = [runspacefactory]::CreateRunspace()
            $rs.Open()
            $psInit = [powershell]::Create(); $psInit.Runspace = $rs
            $null = $psInit.AddScript({
                param($mDir)
                foreach ($mod in 'sysinfo.ps1', 'drivers.ps1', 'hwmonitor.ps1') {
                    $p = Join-Path $mDir $mod
                    if (Test-Path -LiteralPath $p) { . $p }
                }
                $script:HwCache = @{}
            }).AddArgument($st['ModulesDir'])
            try { $psInit.Invoke() | Out-Null } catch { }
            $psInit.Dispose()
            $st['WorkerRS'] = $rs
        }

        $ps = [powershell]::Create()
        $ps.Runspace = $st['WorkerRS']
        $null = $ps.AddScript({
            param($staticIn, $tickIdx)
            $sObj = if ($staticIn) { $staticIn } else { Get-HardwareDashboardStaticSnapshot }
            $lObj = Get-HardwareDashboardLiveMetrics -StaticInfo $sObj -RuntimeCache $script:HwCache -TickIndex $tickIdx
            return [PSCustomObject]@{ Static = $sObj; Live = $lObj }
        }).AddArgument($st['StaticInfo']).AddArgument($st['TickCount'])
        $st['BgPS'] = $ps
        $st['BgHandle'] = $ps.BeginInvoke()

        $poll = [System.Windows.Threading.DispatcherTimer]::new()
        $poll.Interval = [TimeSpan]::FromMilliseconds(100)
        $poll.Tag = @{ St = $st; Ps = $ps; Handle = $st['BgHandle'] }
        $poll.Add_Tick({
            param($sender, $e)
            $tg = $sender.Tag
            if (-not $tg.Handle.IsCompleted) { return }
            $sender.Stop()
            $res = $null
            try { $res = @($tg.Ps.EndInvoke($tg.Handle))[0] } catch { }
            try { $tg.Ps.Dispose() } catch { }
            $tg.St['Busy'] = $false
            if ($tg.St['Active'] -and $res -and $res.Static -and $res.Live) {
                $tg.St['StaticInfo'] = $res.Static
                & $tg.St['ApplyRender'] $res.Static $res.Live
            }
        })
        $poll.Start()
    }.GetNewClosure()

    $timer = [System.Windows.Threading.DispatcherTimer]::new()
    $timer.Interval = [TimeSpan]::FromMilliseconds(2500)
    $timer.Tag = $st
    $timer.Add_Tick({
        param($sender, $e)
        $s = $sender.Tag
        if ($s['Active'] -and -not $s['Paused']) { & $s['SampleOnce'] }
    })
    $st['LiveTimer'] = $timer

    $c.BtnHwRefresh.Tag = $st
    $c.BtnHwRefresh.Add_Click({ param($s2, $e2) & $s2.Tag['SampleOnce'] -ForceStatic })

    $c.BtnHwPause.Tag = $st
    $c.BtnHwPause.Add_Click({
        param($s2, $e2)
        $s = $s2.Tag
        $s['Paused'] = -not $s['Paused']
        & $s['UpdateHeaderState']
        if (-not $s['Paused']) { & $s['SampleOnce'] }
    })

    if ($ElevateAction) {
        $c.BtnHwElevate.Tag = $ElevateAction
        $c.BtnHwElevate.Add_Click({ param($s2, $e2) & $s2.Tag })
    }

    $benchSub = $null
    if (Get-Command New-TechFlexBenchView -ErrorAction SilentlyContinue) {
        $benchSub = New-TechFlexBenchView -Hebrew:$Hebrew -Light:$Light -ModulesDir $ModulesDir
        $c.HwBenchHost.Child = $benchSub.RootElement
    }
    $st['BenchSub'] = $benchSub
    $st['SubTab'] = 'monitor'

    $st['SwitchTab'] = {
        param([string]$TabName)
        $st['SubTab'] = $TabName
        $c = $st['C']
        $isBench = ($TabName -eq 'bench')
        $c.HwMonitorHost.Visibility = if ($isBench) { 'Collapsed' } else { 'Visible' }
        $c.HwBanner.Visibility = if ($isBench) { 'Collapsed' } else { 'Visible' }
        $c.HwBenchHost.Visibility = if ($isBench) { 'Visible' } else { 'Collapsed' }
        try {
            $accStyle = $c.HwDashRoot.FindResource('AccentButton')
            $fltStyle = $c.HwDashRoot.FindResource('FluentButton')
            if ($accStyle -and $fltStyle) {
                $c.BtnHwTabMonitor.Style = if ($isBench) { $fltStyle } else { $accStyle }
                $c.BtnHwTabBench.Style = if ($isBench) { $accStyle } else { $fltStyle }
            }
        } catch { }
    }.GetNewClosure()

    $c.BtnHwTabMonitor.Tag = $st
    $c.BtnHwTabMonitor.Add_Click({ param($s2, $e2) & $s2.Tag['SwitchTab'] 'monitor' })
    $c.BtnHwTabBench.Tag = $st
    $c.BtnHwTabBench.Add_Click({ param($s2, $e2) & $s2.Tag['SwitchTab'] 'bench' })

    $st['UpdateHeaderState'] = {
        $c = $st['C']
        $paused = [bool]$st['Paused']
        $c.BtnHwTabMonitor.Content = & $st['T'] 'Live Hardware' 'חומרה חיה'
        $c.BtnHwTabBench.Content = & $st['T'] 'Cinebench Stress Test' 'בדיקת עומס (Cinebench)'
        $c.TxtHwLiveBadge.Text = if ($paused) { & $st['T'] 'PAUSED' 'מושהה' } else { & $st['T'] 'LIVE · 2.5s' 'חי · 2.5 שנ׳' }
        $c.DotHwLive.Fill = & $st['Brush'] $(if ($paused) { '#F59E0B' } else { '#22C55E' })
        $c.BadgeHwLive.BorderBrush = & $st['Brush'] $(if ($paused) { '#F59E0B' } else { '#22C55E' })
        $c.BtnHwPause.Content = if ($paused) { & $st['T'] 'Resume Live' 'המשך רענון חי' } else { & $st['T'] 'Pause Live' 'השהה רענון' }
        $c.BtnHwRefresh.Content = & $st['T'] 'Refresh Now' 'רענן עכשיו'
        $c.BtnHwElevate.Content = & $st['T'] 'Run Elevated' 'הפעל כמנהל'
    }.GetNewClosure()

    $st['SetLanguage'] = {
        param([bool]$IsHe, [bool]$IsLight = $false)
        $st['LangHe'] = [bool]$IsHe
        $st['Light'] = [bool]$IsLight
        $c = $st['C']
        $c.HwDashRoot.FlowDirection = if ($IsHe) { 'RightToLeft' } else { 'LeftToRight' }
        $c.TxtHwHeader.Text = & $st['T'] 'Live Hardware Dashboard' 'לוח חומרה חי (Hardware Dashboard)'
        $c.TxtHwSubheader.Text = & $st['T'] 'Real-time read-only telemetry: Storage SMART & temperature, CPU, Memory, GPU, Motherboard/BIOS, Battery, and Network.' 'ניטור חומרה חי לקריאה בלבד: כוננים ו-SMART, טמפרטורות, מעבד, זיכרון, כרטיס מסך, לוח אם/BIOS, סוללה ורשת.'
        $c.LblHwCpuTitle.Text = & $st['T'] 'Processor (CPU)' 'מעבד (CPU)'
        $c.LblHwMemTitle.Text = & $st['T'] 'Memory (RAM)' 'זיכרון (RAM)'
        $c.LblHwGpuTitle.Text = & $st['T'] 'Graphics (GPU)' 'כרטיס מסך (GPU)'
        $c.LblHwBoardTitle.Text = & $st['T'] 'Motherboard & BIOS' 'לוח אם ו-BIOS'
        $c.LblHwBattTitle.Text = & $st['T'] 'Battery (Laptop)' 'סוללה (מחשב נייד)'
        $c.LblHwNetTitle.Text = & $st['T'] 'Active Network' 'רשת פעילה'
        $c.LblHwDisksTitle.Text = & $st['T'] 'Physical Storage & SMART Health' 'אחסון פיזי, בריאות SMART וטמפרטורה'
        & $st['UpdateHeaderState']
        if ($st['BenchSub']) {
            try { & $st['BenchSub'].SetLanguage -IsHe:$IsHe -IsLight:$IsLight } catch { }
        }
        if ($st['LastRender']) {
            & $st['ApplyRender'] $st['LastRender'].Static $st['LastRender'].Live
        }
    }.GetNewClosure()

    $st['StartLive'] = {
        $st['Active'] = $true
        if (-not $st['LiveTimer'].IsEnabled) { $st['LiveTimer'].Start() }
        & $st['SampleOnce']
    }.GetNewClosure()

    $st['StopLive'] = {
        $st['Active'] = $false
        if ($st['LiveTimer'].IsEnabled) { $st['LiveTimer'].Stop() }
        if ($st['BenchSub']) { try { & $st['BenchSub'].StopBench } catch { } }
        if ($st['WorkerRS']) {
            try { $st['WorkerRS'].Close(); $st['WorkerRS'].Dispose() } catch { }
            $st['WorkerRS'] = $null
        }
        $st['Busy'] = $false
    }.GetNewClosure()

    & $st['SetLanguage'] -IsHe:$Hebrew -IsLight:$Light
    return [PSCustomObject]@{
        RootElement = $rootEl
        Controls    = $c
        StartLive   = $st['StartLive']
        StopLive    = $st['StopLive']
        OpenBench   = { & $st['SwitchTab'] 'bench' }.GetNewClosure()
        BenchSub    = $st['BenchSub']
        RefreshOnce = { param([switch]$ForceStatic) & $st['SampleOnce'] -ForceStatic:$ForceStatic }.GetNewClosure()
        SetLanguage = $st['SetLanguage']
    }
}

# drivers.ps1
# Driver Backup/Restore (pnputil / Export-WindowsDriver), Hardware/BIOS/Serial Inventory, and Windows License check.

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
    $reasons = @{ 1 = 'Not configured'; 3 = 'Driver corrupted or missing'; 10 = 'Cannot start'; 12 = 'Resource conflict'; 14 = 'Needs a restart'; 18 = 'Reinstall the driver'; 19 = 'Registry problem'; 22 = 'Disabled'; 24 = 'Not present / no driver'; 28 = 'Driver not installed'; 31 = 'Driver failed to load'; 32 = 'Driver service disabled'; 37 = 'Driver failed to initialize'; 39 = 'Driver corrupted or missing'; 43 = 'Device reported a failure'; 45 = 'Not connected'; 52 = 'Driver signature cannot be verified' }
    $list = @()
    try {
        $bad = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop)
        foreach ($d in $bad) {
            $code = [int]$d.ConfigManagerErrorCode
            if ($code -in 22, 45) { continue } # disabled on purpose / unplugged: not a driver problem
            $why = if ($reasons.ContainsKey($code)) { $reasons[$code] } else { "Error code $code" }
            $name = if ($d.Name) { $d.Name } else { 'Unknown device' }
            $list += [PSCustomObject]@{ Name = $name; Problem = "$why (code $code)"; InstanceId = $d.PNPDeviceID }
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

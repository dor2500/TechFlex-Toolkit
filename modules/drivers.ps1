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
        foreach ($g in $gpus) {
            $vram = if ($g.AdapterRAM) { " ($([math]::Round($g.AdapterRAM / 1MB, 0)) MB)" } else { '' }
            $items.Add([PSCustomObject]@{ Category = 'GPU'; Component = 'Graphics'; Value = "$($g.Name)$vram | Driver: $($g.DriverVersion)" })
        }
        $slotIdx = 1
        foreach ($m in $mems) {
            $capGb = [math]::Round($m.Capacity / 1GB, 0)
            $items.Add([PSCustomObject]@{ Category = 'RAM'; Component = "DIMM #$slotIdx ($($m.DeviceLocator))"; Value = "$capGb GB @ $($m.Speed) MHz ($($m.Manufacturer))" })
            $slotIdx++
        }

        $lic = Get-CimInstance -ClassName SoftwareLicensingProduct -ErrorAction SilentlyContinue |
            Where-Object { $_.PartialProductKey -and $_.ApplicationId -eq '55c92734-d682-4d71-983e-d6ec3f16059f' } |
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
    }
    catch { }
    return @($items)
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
        $count = @(Get-ChildItem -LiteralPath $DestinationDir -Filter '*.inf' -Recurse -ErrorAction SilentlyContinue).Count
        & $log "Driver backup complete ($count driver .inf packages exported)." 'OK'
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
    & $log 'Driver import/install finished.' 'OK'
}

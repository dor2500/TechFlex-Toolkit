# diskmgr.ps1
# TechFlex Disk & Partition Pro Manager:
# Visual proportional partition maps, SMART health/temperature/wear telemetry, unallocated gap calculation,
# safe resize (shrink/extend via Get-PartitionSupportedSize), create/format/label/letter, online/read-only,
# MBR->GPT non-destructive validate/convert, TRIM/CheckDisk, Folder Space Analyzer, and OS protection guardrails.

function Test-TechFlexIsAdmin {
    try {
        return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function Get-TechFlexFreeDriveLetters {
    $used = @([System.IO.DriveInfo]::GetDrives() | ForEach-Object { $_.Name.Substring(0, 1).ToUpperInvariant() })
    $letters = [System.Collections.Generic.List[string]]::new()
    foreach ($code in 67..90) {
        $ch = [string][char]$code
        if ($used -notcontains $ch) { [void]$letters.Add($ch) }
    }
    return @($letters)
}

function Get-TechFlexDiskInventory {
    param([switch]$Rescan)
    if ($Rescan) {
        try { Update-HostStorageCache -ErrorAction SilentlyContinue | Out-Null } catch { }
    }

    $physMap = @{}
    $relMap = @{}
    try {
        foreach ($pd in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
            $devId = [string]$pd.DeviceId
            if ($devId -match '^\d+$') {
                $physMap[[int]$devId] = $pd
                try {
                    $rel = Get-StorageReliabilityCounter -PhysicalDisk $pd -ErrorAction SilentlyContinue
                    if ($rel) { $relMap[[int]$devId] = $rel }
                } catch { }
            }
        }
    } catch { }

    $volByLetter = @{}
    $volByPath = @{}
    try {
        foreach ($v in @(Get-Volume -ErrorAction SilentlyContinue)) {
            if ($v.DriveLetter) { $volByLetter[[string]$v.DriveLetter] = $v }
            if ($v.UniqueId) { $volByPath[[string]$v.UniqueId] = $v }
        }
    } catch { }

    $disksOut = [System.Collections.Generic.List[object]]::new()
    $disks = @()
    try { $disks = @(Get-Disk -ErrorAction Stop | Sort-Object Number) } catch { }

    foreach ($d in $disks) {
        $num = [int]$d.Number
        $pd = if ($physMap.ContainsKey($num)) { $physMap[$num] } else { $null }
        $rel = if ($relMap.ContainsKey($num)) { $relMap[$num] } else { $null }

        $diskSize = [uint64]$d.Size
        $parts = @()
        try { $parts = @(Get-Partition -DiskNumber $num -ErrorAction SilentlyContinue | Sort-Object Offset) } catch { }

        $segments = [System.Collections.Generic.List[object]]::new()
        $cursor = [uint64]0
        $allocatedBytes = [uint64]0
        $minGapBytes = [uint64]8MB

        foreach ($p in $parts) {
            $pOffset = [uint64]$p.Offset
            $pSize = [uint64]$p.Size
            if ($pOffset -gt $cursor) {
                $gap = [uint64]($pOffset - $cursor)
                if ($gap -ge $minGapBytes -and $diskSize -gt 0) {
                    [void]$segments.Add([PSCustomObject]@{
                        Kind           = 'Unallocated'
                        DiskNumber     = $num
                        PartitionNumber = 0
                        DriveLetter    = ''
                        Label          = 'Unallocated'
                        Role           = 'Unallocated'
                        FileSystem     = ''
                        Offset         = $cursor
                        SizeBytes      = $gap
                        SizeGB         = [Math]::Round($gap / 1GB, 2)
                        UsedGB         = 0.0
                        FreeGB         = [Math]::Round($gap / 1GB, 2)
                        UsedPct        = 0.0
                        WidthPct       = [Math]::Max(3.0, [Math]::Round(($gap * 100.0) / $diskSize, 2))
                        ColorHex       = '#334155'
                        IsProtectedOS  = $false
                        IsBoot         = $false
                        IsSystem       = $false
                        PartitionType  = 'Unallocated'
                        ProtectReasonEn = ''
                        ProtectReasonHe = ''
                    })
                }
            }

            $allocatedBytes += $pSize
            $dl = if ($p.DriveLetter -and ([string]$p.DriveLetter).Trim()) { ([string]$p.DriveLetter).Trim().ToUpperInvariant() } else { '' }
            $vol = $null
            if ($dl -and $volByLetter.ContainsKey($dl)) { $vol = $volByLetter[$dl] }
            else {
                try { $vol = Get-Volume -Partition $p -ErrorAction SilentlyContinue | Select-Object -First 1 } catch { }
            }

            $fs = if ($vol -and $vol.FileSystem) { [string]$vol.FileSystem } else { '' }
            $lbl = if ($vol -and $vol.FileSystemLabel) { [string]$vol.FileSystemLabel } elseif ($p.Type) { [string]$p.Type } else { '' }
            $freeB = if ($vol -and $null -ne $vol.SizeRemaining) { [uint64]$vol.SizeRemaining } else { [uint64]0 }
            $volTotal = if ($vol -and $vol.Size -gt 0) { [uint64]$vol.Size } else { $pSize }
            $usedB = if ($volTotal -ge $freeB -and $vol -and $vol.Size -gt 0) { [uint64]($volTotal - $freeB) } else { [uint64]0 }
            $usedPct = if ($volTotal -gt 0 -and $vol -and $vol.Size -gt 0) { [Math]::Round(($usedB * 100.0) / $volTotal, 1) } else { 0.0 }

            $pType = [string]$p.Type
            $sysDrive = if ($env:SystemDrive) { $env:SystemDrive.Substring(0, 1).ToUpperInvariant() } else { 'C' }
            $isOsBoot = ([bool]$p.IsBoot -or ($dl -eq $sysDrive))
            $isSys = ([bool]$p.IsSystem -or ($pType -eq 'System'))

            $role, $color = if ($isOsBoot) { 'WindowsOS', '#2563EB' }
            elseif ($isSys -or $pType -eq 'System') { 'EFI', '#0891B2' }
            elseif ($pType -eq 'Reserved') { 'MSR', '#64748B' }
            elseif ($pType -eq 'Recovery') { 'Recovery', '#D97706' }
            else { 'Data', '#16A34A' }

            $isProtected = ($isOsBoot -or $isSys -or ($role -in 'EFI', 'MSR'))
            $protEn = if ($isOsBoot) { 'Protected Windows Boot / OS volume' }
            elseif ($isSys -or $role -eq 'EFI') { 'Protected EFI Bootloader partition' }
            elseif ($role -eq 'MSR') { 'Protected Microsoft Reserved (MSR) partition' }
            elseif ($role -eq 'Recovery') { 'Windows Recovery (WinRE) partition — caution' }
            else { '' }
            $protHe = if ($isOsBoot) { 'מחיצת מערכת ההפעלה (Windows OS) מוגנת' }
            elseif ($isSys -or $role -eq 'EFI') { 'מחיצת אתחול EFI מוגנת' }
            elseif ($role -eq 'MSR') { 'מחיצת מערכת שמורה MSR מוגנת' }
            elseif ($role -eq 'Recovery') { 'מחיצת שחזור WinRE — זהירות בשינוי' }
            else { '' }

            [void]$segments.Add([PSCustomObject]@{
                Kind            = 'Partition'
                DiskNumber      = $num
                PartitionNumber = [int]$p.PartitionNumber
                DriveLetter     = $dl
                Label           = $lbl
                Role            = $role
                FileSystem      = $fs
                Offset          = $pOffset
                SizeBytes       = $pSize
                SizeGB          = [Math]::Round($pSize / 1GB, 2)
                UsedGB          = [Math]::Round($usedB / 1GB, 2)
                FreeGB          = [Math]::Round($freeB / 1GB, 2)
                UsedPct         = $usedPct
                WidthPct        = if ($diskSize -gt 0) { [Math]::Max(3.5, [Math]::Round(($pSize * 100.0) / $diskSize, 2)) } else { 10.0 }
                ColorHex        = $color
                IsProtectedOS   = [bool]$isProtected
                IsBoot          = [bool]$isOsBoot
                IsSystem        = [bool]$isSys
                PartitionType   = $pType
                ProtectReasonEn = $protEn
                ProtectReasonHe = $protHe
            })

            $endOfPart = [uint64]($pOffset + $pSize)
            if ($endOfPart -gt $cursor) { $cursor = $endOfPart }
        }

        if ($diskSize -gt $cursor) {
            $tailGap = [uint64]($diskSize - $cursor)
            if ($tailGap -ge $minGapBytes -and $diskSize -gt 0) {
                [void]$segments.Add([PSCustomObject]@{
                    Kind           = 'Unallocated'
                    DiskNumber     = $num
                    PartitionNumber = 0
                    DriveLetter    = ''
                    Label          = 'Unallocated'
                    Role           = 'Unallocated'
                    FileSystem     = ''
                    Offset         = $cursor
                    SizeBytes      = $tailGap
                    SizeGB         = [Math]::Round($tailGap / 1GB, 2)
                    UsedGB         = 0.0
                    FreeGB         = [Math]::Round($tailGap / 1GB, 2)
                    UsedPct        = 0.0
                    WidthPct       = [Math]::Max(3.0, [Math]::Round(($tailGap * 100.0) / $diskSize, 2))
                    ColorHex       = '#334155'
                    IsProtectedOS  = $false
                    IsBoot         = $false
                    IsSystem       = $false
                    PartitionType  = 'Unallocated'
                    ProtectReasonEn = ''
                    ProtectReasonHe = ''
                })
            }
        }

        # Normalize visual segment widths to sum nicely so Grid Star weights align cleanly
        $unallocBytes = if ($diskSize -gt $allocatedBytes) { [uint64]($diskSize - $allocatedBytes) } else { [uint64]0 }
        $media = if ($pd -and $pd.MediaType -and [string]$pd.MediaType -ne 'Unspecified') { [string]$pd.MediaType } else { [string]$d.BusType }
        $health = if ($pd -and $pd.HealthStatus) { [string]$pd.HealthStatus } elseif ([string]$d.HealthStatus) { [string]$d.HealthStatus } else { 'Healthy' }

        [void]$disksOut.Add([PSCustomObject]@{
            DiskNumber        = $num
            FriendlyName      = if ($d.FriendlyName) { [string]$d.FriendlyName } else { "Disk $num" }
            BusType           = [string]$d.BusType
            MediaType         = $media
            PartitionStyle    = [string]$d.PartitionStyle
            SizeBytes         = $diskSize
            SizeGB            = [Math]::Round($diskSize / 1GB, 2)
            AllocatedGB       = [Math]::Round($allocatedBytes / 1GB, 2)
            UnallocatedGB     = [Math]::Round($unallocBytes / 1GB, 2)
            OperationalStatus = [string]$d.OperationalStatus
            IsOffline         = [bool]$d.IsOffline
            IsReadOnly        = [bool]$d.IsReadOnly
            IsBoot            = [bool]$d.IsBoot
            IsSystem          = [bool]$d.IsSystem
            HealthStatus      = $health
            TemperatureC      = $(if ($rel -and $null -ne $rel.Temperature -and [int]$rel.Temperature -gt 0) { [int]$rel.Temperature } else { $null })
            WearPct           = $(if ($rel -and $null -ne $rel.Wear) { [int]$rel.Wear } else { $null })
            ReadErrors        = $(if ($rel -and $null -ne $rel.ReadErrorsUncorrected) { [int64]$rel.ReadErrorsUncorrected } else { 0 })
            PowerOnHours      = $(if ($rel -and $null -ne $rel.PowerOnHours) { [int64]$rel.PowerOnHours } else { $null })
            Segments          = @($segments)
        })
    }

    return @($disksOut)
}

function Test-TechFlexPartitionSafety {
    param(
        [Parameter(Mandatory)][ValidateSet('Create','Extend','Shrink','Format','Delete','ChangeLetter','Rename','Initialize','OnlineClearRO','MbrToGpt','Optimize','CheckScan')]
        [string]$Action,
        $Disk = $null,
        $Segment = $null,
        [bool]$IsAdmin = $(Test-TechFlexIsAdmin)
    )
    if (-not $IsAdmin -and $Action -ne 'CheckScan') {
        return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'Requires Administrator privileges.'; ReasonHe = 'פעולה זו דורשת הרשאות מנהל (Administrator).' }
    }

    switch ($Action) {
        'Initialize' {
            if (-not $Disk) { return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'No disk selected.'; ReasonHe = 'לא נבחר דיסק.' } }
            if ($Disk.PartitionStyle -ne 'RAW') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = "Disk #$($Disk.DiskNumber) is already $($Disk.PartitionStyle). Only RAW/uninitialized disks can be initialized safely."; ReasonHe = "דיסק #$($Disk.DiskNumber) כבר מוגדר כ-$($Disk.PartitionStyle). אתחול GPT/MBR מותר רק על דיסק RAW." }
            }
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Warn'; ReasonEn = 'Initializes RAW disk as GPT or MBR.'; ReasonHe = 'מאתחל דיסק ריק ל-GPT או MBR.' }
        }
        'MbrToGpt' {
            if (-not $Disk) { return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'No disk selected.'; ReasonHe = 'לא נבחר דיסק.' } }
            if ($Disk.PartitionStyle -ne 'MBR') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = "Disk #$($Disk.DiskNumber) is $($Disk.PartitionStyle), not MBR."; ReasonHe = "דיסק #$($Disk.DiskNumber) הוא $($Disk.PartitionStyle), לא MBR." }
            }
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Warn'; ReasonEn = 'Validates MBR->GPT conversion without data loss using mbr2gpt.'; ReasonHe = 'מאמת וממיר MBR ל-GPT ללא איבוד מידע.' }
        }
        'Create' {
            if (-not $Segment -or $Segment.Kind -ne 'Unallocated') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'Select an Unallocated space block to create a partition.'; ReasonHe = 'בחר מקטע של שטח לא מוקצה (Unallocated) כדי ליצור מחיצה.' }
            }
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Safe'; ReasonEn = 'Creates & formats a new volume in unallocated space.'; ReasonHe = 'יוצר ומפרמט מחיצה חדשה בשטח הפנוי.' }
        }
        'Delete' {
            if (-not $Segment -or $Segment.Kind -ne 'Partition') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'Select an existing partition.'; ReasonHe = 'בחר מחיצה קיימת.' }
            }
            if ($Segment.IsProtectedOS) {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = "Blocked: $($Segment.ProtectReasonEn)"; ReasonHe = "נחסם לבטיחות: $($Segment.ProtectReasonHe)" }
            }
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Danger'; ReasonEn = 'WARNING: Deleting a partition permanently erases its data!'; ReasonHe = 'אזהרה: מחיקת מחיצה מוחקת לצמיתות את כל המידע שעליה!' }
        }
        'Format' {
            if (-not $Segment -or $Segment.Kind -ne 'Partition') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'Select an existing partition.'; ReasonHe = 'בחר מחיצה קיימת.' }
            }
            if ($Segment.IsProtectedOS -or $Segment.Role -eq 'Recovery') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = "Blocked: Cannot format $($Segment.Role) system/protected partition."; ReasonHe = "נחסם לבטיחות: אסור לפרמט מחיצת מערכת/הפעלה ($($Segment.Role))." }
            }
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Danger'; ReasonEn = 'WARNING: Formatting permanently erases all files on this volume!'; ReasonHe = 'אזהרה: פירמוט מוחק את כל הקבצים במחיצה לצמיתות!' }
        }
        'ChangeLetter' {
            if (-not $Segment -or $Segment.Kind -ne 'Partition' -or $Segment.Role -in 'EFI','MSR','Recovery') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'Only Basic/Data partitions support drive letters cleanly.'; ReasonHe = 'שינוי אות כונן מתאפשר למחיצות נתונים רגילות בלבד.' }
            }
            if ($Segment.IsBoot) {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'Cannot change the active Windows OS boot drive letter live.'; ReasonHe = 'לא ניתן לשנות את אות הכונן של מערכת ההפעלה הפעילה.' }
            }
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Safe'; ReasonEn = 'Changes or assigns the drive letter without erasing files.'; ReasonHe = 'משנה או מקצה אות כונן ללא מחיקת מידע.' }
        }
        { $_ -in 'Shrink','Extend' } {
            if (-not $Segment -or $Segment.Kind -ne 'Partition' -or $Segment.Role -in 'EFI','MSR') {
                return [PSCustomObject]@{ Allowed = $false; Severity = 'Blocked'; ReasonEn = 'Only NTFS/Data/OS volumes can be resized online.'; ReasonHe = 'שינוי גודל מתאפשר עבור מחיצות נתונים / Windows תקינות.' }
            }
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Warn'; ReasonEn = 'Resizes partition online within safe bounds.'; ReasonHe = 'משנה את גודל המחיצה אונליין בגבולות המותרים.' }
        }
        default {
            return [PSCustomObject]@{ Allowed = $true; Severity = 'Safe'; ReasonEn = 'Safe storage operation.'; ReasonHe = 'פעולת אחסון בטוחה.' }
        }
    }
}

function Get-TechFlexPartitionResizeBounds {
    param([int]$DiskNumber, [int]$PartitionNumber)
    $part = Get-Partition -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -ErrorAction Stop
    $sup = Get-PartitionSupportedSize -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -ErrorAction Stop
    $curGB = [Math]::Round($part.Size / 1GB, 2)
    $minGB = [Math]::Round($sup.SizeMin / 1GB, 2)
    $maxGB = [Math]::Round($sup.SizeMax / 1GB, 2)
    [PSCustomObject]@{
        CurrentBytes   = [uint64]$part.Size
        SizeMinBytes   = [uint64]$sup.SizeMin
        SizeMaxBytes   = [uint64]$sup.SizeMax
        CurrentGB      = $curGB
        MinGB          = $minGB
        MaxGB          = $maxGB
        CanShrinkGB    = [Math]::Max(0.0, [Math]::Round($curGB - $minGB, 2))
        CanExtendGB    = [Math]::Max(0.0, [Math]::Round($maxGB - $curGB, 2))
    }
}

function New-TechFlexPartition {
    param(
        [int]$DiskNumber,
        [double]$SizeGB = 0,
        [string]$DriveLetter = '',
        [ValidateSet('NTFS','exFAT','FAT32')][string]$FileSystem = 'NTFS',
        [string]$Label = 'New Volume',
        [bool]$QuickFormat = $true,
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator privileges required to create a partition.' }
    $d = Get-Disk -Number $DiskNumber -ErrorAction Stop
    if ($d.PartitionStyle -eq 'RAW') {
        & $log "Disk #$DiskNumber is RAW; initializing as GPT first..." 'INFO'
        Initialize-Disk -Number $DiskNumber -PartitionStyle GPT -ErrorAction Stop
    }
    if ($FileSystem -eq 'FAT32' -and $SizeGB -gt 32) {
        throw "Windows Format-Volume caps FAT32 partitions at 32 GB (requested $SizeGB GB). Use exFAT or NTFS for >32 GB."
    }

    $npArgs = @{ DiskNumber = $DiskNumber; ErrorAction = 'Stop' }
    if ($SizeGB -gt 0) { $npArgs['Size'] = [uint64]([Math]::Round($SizeGB * 1GB)) }
    else { $npArgs['UseMaximumSize'] = $true }
    if ($DriveLetter -and $DriveLetter -match '^[A-Za-z]$') { $npArgs['DriveLetter'] = $DriveLetter.ToUpperInvariant() }
    else { $npArgs['AssignDriveLetter'] = $true }

    & $log "Creating partition on Disk #$DiskNumber (SizeGB=$(if($SizeGB -gt 0){$SizeGB}else{'MAX'}), FS=$FileSystem)..." 'INFO'
    $newPart = New-Partition @npArgs
    & $log "Formatting Partition #$($newPart.PartitionNumber) as $FileSystem (Label='$Label')..." 'INFO'
    $vol = Format-Volume -Partition $newPart -FileSystem $FileSystem -NewFileSystemLabel $Label -Full:(-not $QuickFormat) -Confirm:$false -ErrorAction Stop
    & $log "Partition created & formatted cleanly: Drive $($newPart.DriveLetter): ($Label, $FileSystem)" 'OK'
    return $vol
}

function Resize-TechFlexPartitionPro {
    param(
        [int]$DiskNumber,
        [int]$PartitionNumber,
        [double]$NewSizeGB,
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator privileges required to resize partitions.' }
    $bounds = Get-TechFlexPartitionResizeBounds -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber
    $targetBytes = [uint64]([Math]::Round($NewSizeGB * 1GB))
    if ($targetBytes -lt $bounds.SizeMinBytes) { $targetBytes = $bounds.SizeMinBytes }
    if ($targetBytes -gt $bounds.SizeMaxBytes) { $targetBytes = $bounds.SizeMaxBytes }
    & $log "Resizing Disk #$DiskNumber Partition #$PartitionNumber from $($bounds.CurrentGB) GB -> $([Math]::Round($targetBytes/1GB, 2)) GB..." 'INFO'
    Resize-Partition -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -Size $targetBytes -ErrorAction Stop
    & $log "Resize completed cleanly." 'OK'
}

function Remove-TechFlexPartitionPro {
    param(
        [int]$DiskNumber,
        [int]$PartitionNumber,
        [string]$ConfirmWord = '',
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    if ($ConfirmWord -ne 'DELETE') { throw "Deletion aborted: confirmation token 'DELETE' did not match." }
    $inv = Get-TechFlexDiskInventory
    $disk = $inv | Where-Object { $_.DiskNumber -eq $DiskNumber } | Select-Object -First 1
    $seg = if ($disk) { $disk.Segments | Where-Object { $_.Kind -eq 'Partition' -and $_.PartitionNumber -eq $PartitionNumber } | Select-Object -First 1 } else { $null }
    $guard = Test-TechFlexPartitionSafety -Action 'Delete' -Disk $disk -Segment $seg
    if (-not $guard.Allowed) { throw $guard.ReasonEn }

    & $log "Deleting Disk #$DiskNumber Partition #$PartitionNumber ($($seg.DriveLetter): $($seg.Label))..." 'WARN'
    Remove-Partition -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -Confirm:$false -ErrorAction Stop
    & $log "Partition #$PartitionNumber deleted." 'OK'
}

function Format-TechFlexVolumePro {
    param(
        [int]$DiskNumber,
        [int]$PartitionNumber,
        [ValidateSet('NTFS','exFAT','FAT32')][string]$FileSystem = 'NTFS',
        [string]$Label = '',
        [bool]$QuickFormat = $true,
        [string]$ConfirmWord = '',
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    if ($ConfirmWord -ne 'FORMAT') { throw "Format aborted: confirmation token 'FORMAT' did not match." }
    $inv = Get-TechFlexDiskInventory
    $disk = $inv | Where-Object { $_.DiskNumber -eq $DiskNumber } | Select-Object -First 1
    $seg = if ($disk) { $disk.Segments | Where-Object { $_.Kind -eq 'Partition' -and $_.PartitionNumber -eq $PartitionNumber } | Select-Object -First 1 } else { $null }
    $guard = Test-TechFlexPartitionSafety -Action 'Format' -Disk $disk -Segment $seg
    if (-not $guard.Allowed) { throw $guard.ReasonEn }

    $part = Get-Partition -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -ErrorAction Stop
    if ($FileSystem -eq 'FAT32' -and ($part.Size / 1GB) -gt 32) {
        throw 'FAT32 formatting via Windows Format-Volume requires partition size <= 32 GB. Use exFAT or NTFS.'
    }
    & $log "Formatting Disk #$DiskNumber Partition #$PartitionNumber as $FileSystem (Label='$Label', Quick=$QuickFormat)..." 'WARN'
    $v = Format-Volume -Partition $part -FileSystem $FileSystem -NewFileSystemLabel $Label -Full:(-not $QuickFormat) -Confirm:$false -ErrorAction Stop
    & $log "Format completed cleanly." 'OK'
    return $v
}

function Set-TechFlexDriveLetter {
    param(
        [int]$DiskNumber,
        [int]$PartitionNumber,
        [string]$NewLetter = '',
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $inv = Get-TechFlexDiskInventory
    $disk = $inv | Where-Object { $_.DiskNumber -eq $DiskNumber } | Select-Object -First 1
    $seg = if ($disk) { $disk.Segments | Where-Object { $_.Kind -eq 'Partition' -and $_.PartitionNumber -eq $PartitionNumber } | Select-Object -First 1 } else { $null }
    $guard = Test-TechFlexPartitionSafety -Action 'ChangeLetter' -Disk $disk -Segment $seg
    if (-not $guard.Allowed) { throw $guard.ReasonEn }

    if (-not $NewLetter -or $NewLetter -eq '(None)') {
        if ($seg.DriveLetter) {
            Remove-PartitionAccessPath -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -AccessPath "$($seg.DriveLetter):\" -ErrorAction Stop
            & $log "Removed drive letter $($seg.DriveLetter): from Disk #$DiskNumber Partition #$PartitionNumber." 'OK'
        }
        return
    }
    $cleanL = $NewLetter.Trim().Substring(0, 1).ToUpperInvariant()
    Set-Partition -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -NewDriveLetter $cleanL -ErrorAction Stop
    & $log "Assigned drive letter ${cleanL}: to Disk #$DiskNumber Partition #$PartitionNumber." 'OK'
}

function Set-TechFlexVolumeLabel {
    param([string]$DriveLetter, [string]$NewLabel, [scriptblock]$LogCallback = $null)
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $dl = $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant()
    Set-Volume -DriveLetter $dl -NewFileSystemLabel $NewLabel -ErrorAction Stop
    & $log "Renamed drive ${dl}: label -> '$NewLabel'" 'OK'
}

function Initialize-TechFlexDiskPro {
    param([int]$DiskNumber, [ValidateSet('GPT','MBR')][string]$PartitionStyle = 'GPT', [scriptblock]$LogCallback = $null)
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $inv = Get-TechFlexDiskInventory
    $disk = $inv | Where-Object { $_.DiskNumber -eq $DiskNumber } | Select-Object -First 1
    $guard = Test-TechFlexPartitionSafety -Action 'Initialize' -Disk $disk
    if (-not $guard.Allowed) { throw $guard.ReasonEn }
    Initialize-Disk -Number $DiskNumber -PartitionStyle $PartitionStyle -ErrorAction Stop
    & $log "Initialized Disk #$DiskNumber as $PartitionStyle." 'OK'
}

function Set-TechFlexDiskState {
    param([int]$DiskNumber, [switch]$BringOnline, [switch]$ClearReadOnly, [scriptblock]$LogCallback = $null)
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator privileges required.' }
    if ($BringOnline) {
        Set-Disk -Number $DiskNumber -IsOffline $false -ErrorAction Stop
        & $log "Disk #$DiskNumber brought Online." 'OK'
    }
    if ($ClearReadOnly) {
        Set-Disk -Number $DiskNumber -IsReadOnly $false -ErrorAction Stop
        & $log "Cleared Read-Only flag on Disk #$DiskNumber." 'OK'
    }
}

function Invoke-TechFlexMbrToGpt {
    param([int]$DiskNumber, [switch]$ValidateOnly, [string]$ConfirmWord = '', [scriptblock]$LogCallback = $null)
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $inv = Get-TechFlexDiskInventory
    $disk = $inv | Where-Object { $_.DiskNumber -eq $DiskNumber } | Select-Object -First 1
    $guard = Test-TechFlexPartitionSafety -Action 'MbrToGpt' -Disk $disk
    if (-not $guard.Allowed) { throw $guard.ReasonEn }
    $exe = Join-Path $env:WINDIR 'System32\mbr2gpt.exe'
    if (-not (Test-Path -LiteralPath $exe)) { throw 'mbr2gpt.exe was not found on this Windows installation.' }

    & $log "Running mbr2gpt /validate /disk:$DiskNumber /allowFullOS ..." 'INFO'
    $valOut = (& $exe /validate /disk:$DiskNumber /allowFullOS 2>&1) | Out-String
    $valCode = $LASTEXITCODE
    if ($valOut) { & $log $valOut.Trim() $(if ($valCode -eq 0) { 'OK' } else { 'WARN' }) }
    if ($ValidateOnly) {
        return [PSCustomObject]@{ Valid = ($valCode -eq 0); Output = $valOut.Trim() }
    }
    if ($valCode -ne 0) { throw "MBR2GPT validation failed (exit $valCode). Conversion aborted without modifying disk." }
    if ($ConfirmWord -ne 'CONVERT') { throw "Conversion aborted: confirmation token 'CONVERT' missing." }
    & $log "Converting Disk #$DiskNumber from MBR -> GPT..." 'WARN'
    $convOut = (& $exe /convert /disk:$DiskNumber /allowFullOS 2>&1) | Out-String
    $convCode = $LASTEXITCODE
    & $log $convOut.Trim() $(if ($convCode -eq 0) { 'OK' } else { 'ERR' })
    if ($convCode -ne 0) { throw "MBR2GPT convert exited with code $convCode." }
    return [PSCustomObject]@{ Valid = $true; Converted = $true; Output = $convOut.Trim() }
}

function Invoke-TechFlexDriveMaintenance {
    param(
        [Parameter(Mandatory)][string]$DriveLetter,
        [ValidateSet('CheckScan','Repair','OptimizeTrim')][string]$Action,
        [string]$MediaType = 'SSD',
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $dl = $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant()
    switch ($Action) {
        'CheckScan' {
            & $log "Scanning ${dl}: filesystem health (Repair-Volume -Scan)..." 'INFO'
            $res = Repair-Volume -DriveLetter $dl -Scan -ErrorAction Stop
            & $log "Filesystem Scan ${dl}: result -> $res" 'OK'
            return $res
        }
        'Repair' {
            if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator privileges required to repair volume.' }
            & $log "Running online spot fix on ${dl}: ..." 'INFO'
            $res = Repair-Volume -DriveLetter $dl -SpotFix -ErrorAction Stop
            & $log "Online SpotFix ${dl}: result -> $res" 'OK'
            return $res
        }
        'OptimizeTrim' {
            if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator privileges required to TRIM/optimize volume.' }
            if ($MediaType -match 'SSD|NVMe|SCM') {
                & $log "Sending TRIM (ReTrim) to SSD volume ${dl}: ..." 'INFO'
                Optimize-Volume -DriveLetter $dl -ReTrim -Verbose:$false -ErrorAction Stop
                & $log "TRIM completed on ${dl}:" 'OK'
            } else {
                & $log "Defragmenting / optimizing HDD volume ${dl}: ..." 'INFO'
                Optimize-Volume -DriveLetter $dl -Defrag -ErrorAction Stop
                & $log "Optimization completed on ${dl}:" 'OK'
            }
        }
    }
}

function Get-TechFlexDriveSpaceAnalysis {
    param([Parameter(Mandatory)][string]$DriveLetter, [int]$TopCount = 14)
    $dl = $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant()
    $root = "${dl}:\"
    if (-not (Test-Path -LiteralPath $root)) { return @() }
    $items = [System.Collections.Generic.List[object]]::new()
    $fso = $null
    try { $fso = New-Object -ComObject Scripting.FileSystemObject } catch { }
    foreach ($dir in @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue)) {
        $bytes = [int64]0
        try {
            if ($fso) {
                $f = $fso.GetFolder($dir.FullName)
                $bytes = [int64]$f.Size
            }
        } catch { }
        if ($bytes -le 0) {
            try {
                $bytes = [int64](Get-ChildItem -LiteralPath $dir.FullName -File -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
            } catch { }
        }
        [void]$items.Add([PSCustomObject]@{
            Name    = $dir.Name
            Path    = $dir.FullName
            SizeGB  = [Math]::Round($bytes / 1GB, 2)
            SizeMB  = [Math]::Round($bytes / 1MB, 1)
            Bytes   = $bytes
        })
    }
    return @($items | Sort-Object Bytes -Descending | Select-Object -First $TopCount)
}

function Get-TechFlexUsbWriteProtectStatus {
    param([int]$DiskNumber = -1, [string]$DriveLetter = '')
    $regPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies'
    $regLocked = $false
    try {
        $p = Get-ItemProperty -LiteralPath $regPath -ErrorAction SilentlyContinue
        if ($p -and $p.WriteProtect -eq 1) { $regLocked = $true }
    } catch { }

    $diskRO = $false; $bus = ''; $isUefiNtfs = $false; $volLabel = ''
    if ($DiskNumber -ge 0) {
        try {
            $d = Get-Disk -Number $DiskNumber -ErrorAction Stop
            $diskRO = [bool]$d.IsReadOnly
            $bus = [string]$d.BusType
        } catch { }
    }
    if ($DriveLetter) {
        $dl = $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant()
        try {
            $v = Get-Volume -DriveLetter $dl -ErrorAction SilentlyContinue
            if ($v) {
                $volLabel = [string]$v.FileSystemLabel
                if ($volLabel -match '(?i)^(UEFI_NTFS|VTOYEFI)$' -or ($bus -eq 'USB' -and $v.Size -gt 0 -and $v.Size -le 64MB -and $v.FileSystem -match '^FAT')) {
                    $isUefiNtfs = $true
                }
            }
        } catch { }
    }
    [PSCustomObject]@{
        RegistryWriteProtect = $regLocked
        DiskReadOnly         = $diskRO
        BusType              = $bus
        DriveLetter          = $DriveLetter
        VolumeLabel          = $volLabel
        IsRufusUefiNtfs      = $isUefiNtfs
    }
}

function Invoke-TechFlexWriteProtectFix {
    param(
        [Parameter(Mandatory)][int]$DiskNumber,
        [string]$DriveLetter = '',
        [bool]$ClearRegistryPolicy = $true,
        [bool]$ClearDiskAndVolumeReadOnly = $true,
        [bool]$HideUefiNtfsLetter = $false,
        [bool]$ExcludeFromAutoChkdsk = $false,
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator privileges required to clear disk/volume write-protection.' }

    $d = Get-Disk -Number $DiskNumber -ErrorAction Stop
    if ($d.IsBoot -or $d.IsSystem) {
        # Never hide or run destructive diskpart edits on the OS disk blindly, though clearing StorageDevicePolicies is safe
        & $log "Notice: Disk #$DiskNumber contains OS/Boot partitions — running safe USB policy & status checks only." 'WARN'
    }

    $actions = [System.Collections.Generic.List[string]]::new()

    # 1. Clear global USB StorageDevicePolicies\WriteProtect if set in Windows Registry
    if ($ClearRegistryPolicy) {
        $regPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies'
        if (Test-Path -LiteralPath $regPath) {
            $cur = Get-ItemProperty -LiteralPath $regPath -ErrorAction SilentlyContinue
            if ($cur -and $cur.WriteProtect -eq 1) {
                Set-ItemProperty -LiteralPath $regPath -Name 'WriteProtect' -Value 0 -Type DWord -Force -ErrorAction Stop
                [void]$actions.Add('Cleared HKLM StorageDevicePolicies\WriteProtect = 0')
                & $log 'Cleared Windows Registry USB WriteProtect policy (WriteProtect -> 0).' 'OK'
            }
        }
    }

    # 2. Clear Disk & Volume Read-Only flags (Set-Disk + diskpart attributes disk/volume clear readonly)
    if ($ClearDiskAndVolumeReadOnly -and -not $d.IsBoot) {
        try {
            if ($d.IsOffline) { Set-Disk -Number $DiskNumber -IsOffline $false -ErrorAction SilentlyContinue }
            if ($d.IsReadOnly) {
                Set-Disk -Number $DiskNumber -IsReadOnly $false -ErrorAction Stop
                [void]$actions.Add("Set-Disk #$DiskNumber -IsReadOnly `$false")
                & $log "Cleared Disk #$DiskNumber Read-Only attribute via Storage API." 'OK'
            }
        } catch {
            & $log "Set-Disk notice: $($_.Exception.Message)" 'WARN'
        }

        $dpScript = [System.Text.StringBuilder]::new()
        [void]$dpScript.AppendLine("select disk $DiskNumber")
        [void]$dpScript.AppendLine('attributes disk clear readonly')
        if ($DriveLetter -and $DriveLetter -match '^[A-Za-z]$') {
            $dlClean = $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant()
            [void]$dpScript.AppendLine("select volume $dlClean")
            [void]$dpScript.AppendLine('attributes volume clear readonly')
        }
        $dpFile = Join-Path $env:TEMP ("tfx-dp-ro-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
        try {
            [System.IO.File]::WriteAllText($dpFile, $dpScript.ToString(), [System.Text.Encoding]::ASCII)
            $dpOut = (& diskpart.exe /s $dpFile 2>&1) | Out-String
            [void]$actions.Add("Ran diskpart attributes disk/volume clear readonly on Disk #$DiskNumber")
            & $log ("diskpart clear readonly output:`n" + $dpOut.Trim()) 'INFO'
        } finally {
            Remove-Item -LiteralPath $dpFile -Force -ErrorAction SilentlyContinue
        }
    }

    # 3. Handle Rufus UEFI_NTFS tiny boot partition (hide drive letter so Windows stops nagging/error-checking it on every PC!)
    if ($HideUefiNtfsLetter -and -not $d.IsBoot) {
        foreach ($part in @(Get-Partition -DiskNumber $DiskNumber -ErrorAction SilentlyContinue)) {
            if (-not $part.DriveLetter) { continue }
            $pl = [string]$part.DriveLetter
            $pv = Get-Volume -Partition $part -ErrorAction SilentlyContinue | Select-Object -First 1
            $isUefi = ($pv -and ($pv.FileSystemLabel -match '(?i)^(UEFI_NTFS|VTOYEFI)$' -or ($part.Size -le 64MB -and $pv.FileSystem -match '^FAT')))
            if ($isUefi -or ($DriveLetter -and $pl -eq $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant() -and $part.Size -le 64MB)) {
                Remove-PartitionAccessPath -DiskNumber $DiskNumber -PartitionNumber $part.PartitionNumber -AccessPath "${pl}:\" -ErrorAction Stop
                [void]$actions.Add("Hid UEFI_NTFS partition letter ${pl}: (bootable intact, Explorer nag prevented)")
                & $log "Removed drive letter ${pl}: from Rufus UEFI_NTFS boot partition (USB remains 100% bootable, prevents Windows write-protect/scan popups!)." 'OK'
                try {
                    if ($d.PartitionStyle -eq 'GPT') {
                        Set-Partition -DiskNumber $DiskNumber -PartitionNumber $part.PartitionNumber -NoDefaultDriveLetter $true -ErrorAction SilentlyContinue
                    } else {
                        # On MBR volumes, diskpart 'attributes volume set nodefaultdriveletter' stops Windows auto-mounting this volume
                        $dpNd = Join-Path $env:TEMP ("tfx-dp-nd-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
                        [System.IO.File]::WriteAllText($dpNd, "select disk $DiskNumber`r`nselect partition $($part.PartitionNumber)`r`nattributes volume set nodefaultdriveletter`r`n", [System.Text.Encoding]::ASCII)
                        try { & diskpart.exe /s $dpNd 2>&1 | Out-Null } finally { Remove-Item -LiteralPath $dpNd -Force -ErrorAction SilentlyContinue }
                    }
                    [void]$actions.Add('Set NoDefaultDriveLetter so Windows does not auto-mount UEFI_NTFS')
                    & $log 'Set NoDefaultDriveLetter on UEFI_NTFS partition so Windows stops auto-assigning a drive letter!' 'OK'
                } catch { }
            }
        }
    }

    # 4. Prevent boot-time auto-check nagging if requested
    if ($ExcludeFromAutoChkdsk -and $DriveLetter -and $DriveLetter -match '^[A-Za-z]$') {
        $dlClean = $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant()
        try {
            $chkOut = (& chkntfs.exe /x "${dlClean}:" 2>&1) | Out-String
            [void]$actions.Add("chkntfs /x ${dlClean}:")
            & $log "Excluded ${dlClean}: from automatic boot check: $($chkOut.Trim())" 'OK'
        } catch { }
    }

    # 5. Live Write-Test probe on target drive letter (if still mounted) to detect physical hardware NAND lock!
    $hardwareLocked = $false
    if ($DriveLetter -and $DriveLetter -match '^[A-Za-z]$') {
        $dlClean = $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant()
        $probeRoot = "${dlClean}:\"
        if (Test-Path -LiteralPath $probeRoot) {
            $probeFile = Join-Path $probeRoot (".tfx-write-probe-" + [guid]::NewGuid().ToString('N').Substring(0, 6) + '.tmp')
            try {
                [System.IO.File]::WriteAllText($probeFile, 'ok')
                Remove-Item -LiteralPath $probeFile -Force -ErrorAction SilentlyContinue
                & $log "Write test PASSED on ${dlClean}:\ — drive is writable!" 'OK'
            } catch {
                $errMsg = $_.Exception.Message
                if ($errMsg -match '(?i)(write protect|מוגן מפני כתיבה|read-only|Media is write protected)') {
                    $hardwareLocked = $true
                    & $log "HARDWARE WRITE-LOCK DETECTED on ${dlClean}:\ ($errMsg). Windows software locks are cleared, which means the USB/SD controller itself locked NAND to Read-Only (or it has a physical lock switch). Back up data and replace the drive." 'ERR'
                } else {
                    & $log "Write probe notice on ${dlClean}:\: $errMsg" 'WARN'
                }
            }
        }
    }

    return [PSCustomObject]@{
        ActionsTaken   = @($actions)
        HardwareLocked = $hardwareLocked
    }
}

function Get-TechFlexBuiltInDiskToolsCatalog {
    @(
        # Group: Health, SMART, Dirty-Bit & TRIM (Built-in CLI / PowerShell)
        [PSCustomObject]@{ Id='smart-reliability'; Group='Health'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='SMART Counters & SSD Wear'; He='מדדי SMART, טמפרטורה ושחיקת SSD'
            CmdText='Get-PhysicalDisk | Get-StorageReliabilityCounter'
            DescEn='Read temperature, wear %, power-on hours & read/write errors'; DescHe='טמפרטורה, אחוז שחיקה, שעות עבודה ושגיאות קריאה/כתיבה'
            ExplainEn='Reads the disk internal health sensors (SMART) without changing anything. Tells you if the drive is overheating, worn out, or has bad read/write errors.'
            ExplainHe='בדיקת קריאה בלבד (ללא שום שינוי בדיסק): קורא מחיישני הבריאות הפנימיים של הדיסק את הטמפרטורה, אחוז השחיקה של ה-SSD, שעות העבודה ואם היו שגיאות קריאה/כתיבה.' },
        [PSCustomObject]@{ Id='smart-predict'; Group='Health'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='SMART Failure Prediction'; He='בדיקת התראת כשל SMART'
            CmdText='Get-CimInstance -Namespace root\wmi MSStorageDriver_FailurePredictStatus'
            DescEn='Hardware PredictFailure flag directly from storage controller'; DescHe='בודק אם בקר הדיסק מדווח על כשל מתקרב (PredictFailure)'
            ExplainEn='Asks each hard drive / SSD controller directly if it predicts an imminent hardware failure. False = healthy.'
            ExplainHe='בדיקת קריאה בלבד: שואל ישירות את הבקר הפיזי של כל כונן אם הוא צופה תקלה מתקרבת בחומרה. ערך False אומר שהכל תקין.' },
        [PSCustomObject]@{ Id='dirty-query'; Group='Health'; IsLauncher=$false; NeedsDrive=$true; SafeReadOnly=$true
            En='Check Dirty Bit (Scan Flag)'; He='בדיקת דגל שגיאות (Dirty Bit)'
            CmdText='fsutil dirty query {D}:'
            DescEn='See why Windows keeps asking to Scan & Fix this drive'; DescHe='בודק אם הכונן מסומן כפגום (הסיבה לחלון "סרוק ותקן")'
            ExplainEn='Checks Windows internal "Dirty" flag on the selected drive. When Dirty is set (often after unplugging a USB without Eject), Windows keeps nagging to scan & fix the drive.'
            ExplainHe='בדיקת קריאה בלבד: בודק אם קיים בווינדוס דגל "פגום" (Dirty Bit) על הכונן — זו הסיבה שקופצת בכל חיבור הודעת "סרוק ותקן" (לרוב בגלל שליפת USB בלי הוצאה בטוחה).' },
        [PSCustomObject]@{ Id='chkntfs-query'; Group='Health'; IsLauncher=$false; NeedsDrive=$true; SafeReadOnly=$true
            En='Check Boot Auto-Chkdsk'; He='בדיקת תזמון סריקה בעלייה'
            CmdText='chkntfs {D}:'
            DescEn='Checks whether this drive is scheduled for chkdsk at boot'; DescHe='בודק אם Windows תזמן סריקת chkdsk לכונן בהפעלה הבאה'
            ExplainEn='Checks whether Windows plans to automatically run a disk check on this drive at the next reboot.'
            ExplainHe='בדיקת קריאה בלבד: בודק אם Windows תזמן בדיקת תיקון אוטומטית לכונן הזה בפעם הבאה שהמחשב יידלק.' },
        [PSCustomObject]@{ Id='chkntfs-exclude'; Group='Health'; IsLauncher=$false; NeedsDrive=$true; SafeReadOnly=$false
            En='Exclude Drive from Boot Scan'; He='מנע סריקת chkdsk בהפעלת המחשב'
            CmdText='chkntfs /x {D}:'
            DescEn='Stops Windows from auto-scanning a nagging drive on startup'; DescHe='מונע מווינדוס לסרוק אוטומטית כונן מציק בכל הדלקה'
            ExplainEn='Tells Windows NOT to auto-scan this drive letter during startup. Safe for data; stops repetitive boot-time scan delays.'
            ExplainHe='שינוי בטוח (אינו מוחק קבצים): מורה לווינדוס לא לבצע סריקה אוטומטית לכונן הזה בכל הדלקת מחשב — פתרון מצוין לכונן שמציק בהפעלה.' },
        [PSCustomObject]@{ Id='trim-status'; Group='Health'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='Verify SSD TRIM Status'; He='בדוק אם TRIM פעיל ל-SSD'
            CmdText='fsutil behavior query DisableDeleteNotify'
            DescEn='Confirm 0 (TRIM enabled) so SSD performance stays optimal'; DescHe='מוודא ש-DisableDeleteNotify = 0 (TRIM מופעל ותקין)'
            ExplainEn='Checks whether Windows TRIM cleanup is active for SSDs. Value 0 means TRIM is ON (recommended so SSD stays fast and healthy).'
            ExplainHe='בדיקת קריאה בלבד: בודק אם מנגנון ה-TRIM מופעל בווינדוס. כשהמנגנון פועל (0), המחשב מנקה תאים מחוקים ב-SSD ושומר על המהירות ואורך החיים שלו.' },
        [PSCustomObject]@{ Id='trim-enable'; Group='Health'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$false
            En='Enable SSD TRIM Globally'; He='הפעל TRIM ל-SSD במערכת'
            CmdText='fsutil behavior set DisableDeleteNotify 0'
            DescEn='Enables TRIM notification for NTFS & ReFS volumes'; DescHe='מפעיל פקודת TRIM עבור כל כונני NTFS ו-ReFS'
            ExplainEn='Turns ON Windows TRIM support for all SSD drives. Completely safe and recommended for modern SSD/NVMe drives.'
            ExplainHe='שינוי בטוח לחלוטין: מפעיל את פקודת ה-TRIM לכל כונני ה-SSD במחשב כדי שלא יואטו לאורך זמן.' },
        [PSCustomObject]@{ Id='flush-cache'; Group='Health'; IsLauncher=$false; NeedsDrive=$true; SafeReadOnly=$false
            En='Flush Drive Write Cache'; He='ניקוי Cache לפני ניתוק בטוח'
            CmdText='Write-VolumeCache -DriveLetter {D}'
            DescEn='Flushes pending OS write buffers before unplugging USB'; DescHe='מרוקן קבצים ממתינים מהזיכרון לדיסק לפני שליפת USB'
            ExplainEn='Forces Windows to finish writing all queued/cached data in RAM straight onto the disk — prevents file corruption & Dirty Bit when unplugging USB!'
            ExplainHe='פעולת בטיחות: מאלץ את Windows לכתוב מיד את כל הנתונים שעדיין ממתינים בזיכרון לדיסק. מונע השחתת קבצים ודגל Dirty Bit לפני שליפת USB!' },

        # Group: Partitioning, Boot, VSS & BitLocker (Built-in CLI)
        [PSCustomObject]@{ Id='diskpart-dump'; Group='Advanced'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='DiskPart Full Table Dump'; He='פלט טבלאות DiskPart מלא'
            CmdText='diskpart: list disk / list volume / list vdisk'
            DescEn='Safe read-only diskpart summary printed cleanly to console'; DescHe='מציג רשימת דיסקים, ווליומים ודיסקים וירטואליים לקונסולה'
            ExplainEn='Runs DiskPart in read-only mode to list every physical disk, volume letter, size, and virtual disk (VHD) on this PC.'
            ExplainHe='קריאה בלבד (אינו משנה דבר): שולף את רשימת כל הדיסקים, המחיצות והאותיות מתוך DiskPart כדי לראות הכל בצורה מסודרת.' },
        [PSCustomObject]@{ Id='disk-rescan'; Group='Advanced'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='Force Disk & USB Rescan'; He='רענון חומרת דיסקים בכוח (Rescan)'
            CmdText='diskpart: rescan + Update-HostStorageCache'
            DescEn='Re-detects hot-plugged SATA/USB drives and hidden partitions'; DescHe='מאלץ את Windows לסרוק מחדש כוננים ומחיצות שהתווספו'
            ExplainEn='Tells Windows storage subsystem to re-scan all SATA/NVMe/USB ports right now — useful when a plugged-in USB or new partition did not appear yet.'
            ExplainHe='פעולת רענון בטוחה: מבקש מווינדוס לסרוק מחדש את כל חיבורי ה-USB והכוננים אם חיברתם דיסק או שיניתם מחיצה והיא עדיין לא הופיעה.' },
        [PSCustomObject]@{ Id='vss-storage'; Group='Advanced'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='Shadow Copies Space Usage'; He='שטח עותקי צל ונקודות שחזור'
            CmdText='vssadmin list shadowstorage'
            DescEn='Shows hidden GB consumed by System Restore & Volume Shadow Copies'; DescHe='מראה כמה GB תפוסים ע"י נקודות שחזור ועותקי צל נסתרים'
            ExplainEn='Checks how much disk space is reserved by hidden Windows System Restore points & Shadow Copies — explains missing free GB on C:.'
            ExplainHe='בדיקת קריאה בלבד: מראה כמה גיגה-בייט מוסתרים תופסים קבצי הגיבוי ונקודות השחזור (Shadow Copies) — עוזר להבין לאן נעלם מקום בכונן C.' },
        [PSCustomObject]@{ Id='bitlocker-status'; Group='Advanced'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='BitLocker Encryption Status'; He='מצב הצפנת BitLocker'
            CmdText='manage-bde -status'
            DescEn='Lists encryption state, protection & algorithm for all drives'; DescHe='מציג מצב הצפנה, הגנה ואלגוריתם לכל המחיצות'
            ExplainEn='Reads BitLocker encryption status on every partition (Locked, Unlocked, On, Off) without decrypting or modifying anything.'
            ExplainHe='בדיקת קריאה בלבד: מציג עבור כל כונן אם הוא מוצפן ב-BitLocker, איזו שיטת הצפנה פועלת והאם ההגנה מופעלת או כבויה.' },
        [PSCustomObject]@{ Id='mountvol-map'; Group='Advanced'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='Volume GUID & EFI Mounts'; He='מיפוי ווליומים ומזהי GUID'
            CmdText='mountvol'
            DescEn='Shows Volume GUID paths including unmounted EFI / Recovery'; DescHe='מציג מזהי GUID של כל הווליומים כולל מחיצות EFI נסתרות'
            ExplainEn='Lists internal Windows Volume GUIDs and mount paths, including hidden EFI/Recovery partitions that do not have drive letters.'
            ExplainHe='בדיקת קריאה בלבד: מציג את המזהים הפנימיים והמיפוי של כל מחיצה במחשב, כולל מחיצות מערכת נסתרות שאין להן אות כונן.' },
        [PSCustomObject]@{ Id='boot-winre'; Group='Advanced'; IsLauncher=$false; NeedsDrive=$false; SafeReadOnly=$true
            En='Boot & WinRE Recovery Info'; He='בדיקת אתחול (BCD) ו-WinRE'
            CmdText='reagentc /info & bcdedit /enum {current}'
            DescEn='Checks active boot partition, UEFI/BIOS path & Recovery image'; DescHe='בודק תצורת Boot ומצב מחיצת ההתאוששות (WinRE)'
            ExplainEn='Checks which partition boots Windows (UEFI/BIOS path) and whether the built-in Windows Recovery Environment (WinRE) is enabled.'
            ExplainHe='בדיקת קריאה בלבד: בודק מאיזו מחיצה המחשב עולה (Boot/EFI) והאם סביבת ההתאוששות המובנית (WinRE) מופעלת ותקינה.' },

        # Group: Native Windows GUI Consoles & Terminals (Zero 3rd-party software)
        [PSCustomObject]@{ Id='gui-diskpart'; Group='Consoles'; IsLauncher=$true; NeedsDrive=$false; SafeReadOnly=$true
            En='Open DiskPart Terminal'; He='פתח חלון DiskPart (מנהל)'
            CmdText='diskpart.exe'
            DescEn='Opens native Windows interactive diskpart shell as Administrator'; DescHe='פותח שורת פקודה ייעודית של DiskPart לניהול ידני מלא'
            ExplainEn='Opens Windows built-in DiskPart command-line window cleanly without touching any disk until you type commands yourself.'
            ExplainHe='פותח את חלון ה-DiskPart הרשמי של Windows (לא משנה כלום עד שתקלידו פקודות בעצמכם). הקונסולה כאן תדפיס לכם תזכורת לפקודות שימושיות.' },
        [PSCustomObject]@{ Id='gui-defrag'; Group='Consoles'; IsLauncher=$true; NeedsDrive=$false; SafeReadOnly=$true
            En='Optimize & Defrag Drives UI'; He='כלי מיטוב ו-TRIM של Windows'
            CmdText='dfrgui.exe'
            DescEn='Built-in Windows Drive Optimizer for SSD TRIM & HDD Defrag'; DescHe='הממשק המובנה למיטוב SSD (TRIM) ואיחוי HDD'
            ExplainEn='Opens Windows built-in Optimize Drives window where you can see last TRIM/Defrag date and schedule automatic optimization.'
            ExplainHe='פותח את החלון הרשמי של Windows למיטוב כוננים — שם אפשר לראות מתי בוצע לאחרונה TRIM ל-SSD או איחוי לדיסק מכני.' },
        [PSCustomObject]@{ Id='gui-cleanmgr'; Group='Consoles'; IsLauncher=$true; NeedsDrive=$false; SafeReadOnly=$true
            En='Windows Disk Cleanup'; He='ניקוי דיסק של Windows'
            CmdText='cleanmgr.exe'
            DescEn='Clean Windows Update leftovers, cache & old OS files'; DescHe='מנקה קבצי מערכת ישנים, עדכוני Windows וזבל בבטחה'
            ExplainEn='Opens Windows Disk Cleanup so you can safely reclaim gigabytes from Recycle Bin, temporary files, and old Windows Update cache.'
            ExplainHe='פותח את כלי ניקוי הדיסק המובנה — מאפשר לפנות בבטחה גיגה-בייטים של קבצי עדכון ישנים, סל מיחזור וקבצים זמניים.' },
        [PSCustomObject]@{ Id='gui-settings-disks'; Group='Consoles'; IsLauncher=$true; NeedsDrive=$false; SafeReadOnly=$true
            En='Win11 Disks & Volumes Settings'; He='הגדרות דיסקים וווליומים (Windows)'
            CmdText='ms-settings:disksandvolumes'
            DescEn='Opens modern Windows Settings Storage Disks & Volumes view'; DescHe='פותח את ניהול הכוננים המודרני בהגדרות Windows'
            ExplainEn='Opens the modern Windows Settings -> Storage -> Disks & Volumes panel.'
            ExplainHe='פותח את תפריט הכוננים המודרני ישירות בתוך הגדרות Windows.' },
        [PSCustomObject]@{ Id='gui-resmon'; Group='Consoles'; IsLauncher=$true; NeedsDrive=$false; SafeReadOnly=$true
            En='Disk Activity Monitor'; He='מוניטור פעילות דיסק בזמן אמת'
            CmdText='resmon.exe'
            DescEn='See which process is reading/writing to disk right now (100% Disk)'; DescHe='מראה איזה תהליך תוקע את הדיסק בקריאה/כתיבה בזמן אמת'
            ExplainEn='Opens Windows Resource Monitor — switch to the Disk tab to see exactly which program is causing 100% disk usage.'
            ExplainHe='פותח את מוניטור המשאבים של Windows: עברו ללשונית Disk כדי לראות מיד איזו תוכנה מעמיסה כרגע 100% על הדיסק.' },
        [PSCustomObject]@{ Id='gui-bitlocker'; Group='Consoles'; IsLauncher=$true; NeedsDrive=$false; SafeReadOnly=$true
            En='BitLocker Control Panel'; He='ניהול הצפנת BitLocker'
            CmdText='control /name Microsoft.BitLockerDriveEncryption'
            DescEn='Manage BitLocker encryption & backup recovery keys'; DescHe='פתיחת מסך הפעלה/כיבוי וגיבוי מפתחות BitLocker'
            ExplainEn='Opens Windows BitLocker Drive Encryption Control Panel to back up your recovery key or turn encryption On/Off safely.'
            ExplainHe='פותח את לוח הבקרה של BitLocker לגיבוי מפתח שחזור או הפעלה/כיבוי של ההצפנה.' }
    )
}

function Invoke-TechFlexBuiltInDiskTool {
    param(
        [Parameter(Mandatory)][string]$Id,
        [string]$DriveLetter = '',
        [int]$DiskNumber = 0,
        [bool]$Hebrew = $true,
        [scriptblock]$LogCallback = $null
    )
    $log = { param($m, $l='INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $dl = if ($DriveLetter -and $DriveLetter -match '^[A-Za-z]') { $DriveLetter.Trim().Substring(0, 1).ToUpperInvariant() }
          elseif ($env:SystemDrive) { $env:SystemDrive.Substring(0, 1).ToUpperInvariant() } else { 'C' }
    $toolMeta = Get-TechFlexBuiltInDiskToolsCatalog | Where-Object { $_.Id -eq $Id } | Select-Object -First 1

    & $log '------------------------------------------------------------' 'INFO'
    if ($toolMeta) {
        $titleTxt = if ($Hebrew) { $toolMeta.He } else { $toolMeta.En }
        $expTxt = if ($Hebrew) { $toolMeta.ExplainHe } else { $toolMeta.ExplainEn }
        $cmdShow = ($toolMeta.CmdText -replace '\{D\}', $dl)
        & $log ("$(if($Hebrew){'הפעלת כלי:'}else{'Running tool:'}) $titleTxt") 'INFO'
        & $log ("$(if($Hebrew){'הסבר למשתמש:'}else{'What this does:'}) $expTxt") 'INFO'
        & $log ("$(if($Hebrew){'פקודה מובנית:'}else{'Windows command:'}) $cmdShow") 'INFO'
    }

    switch ($Id) {
        'smart-reliability' {
            $rows = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | ForEach-Object {
                $r = Get-StorageReliabilityCounter -PhysicalDisk $_ -ErrorAction SilentlyContinue
                [PSCustomObject]@{ Disk=$_.DeviceId; Model=$_.FriendlyName; Media=$_.MediaType; Health=$_.HealthStatus; TempC=$r.Temperature; WearPct=$r.Wear; PowerHrs=$r.PowerOnHours; ReadErr=$r.ReadErrorsUncorrected; WriteErr=$r.WriteErrorsUncorrected }
            })
            $txt = ($rows | Format-Table -AutoSize | Out-String -Width 160).Trim()
            & $log "`n$txt" 'OK'
            foreach ($row in $rows) {
                $tInfo = if ($row.TempC) { "$($row.TempC)°C" } else { if($Hebrew){'לא מדווח'}else{'N/A'} }
                $wInfo = if ($null -ne $row.WearPct) { "$($row.WearPct)%" } else { if($Hebrew){'לא מדווח'}else{'N/A'} }
                $warnMsg = if ($row.Health -ne 'Healthy' -or $row.ReadErr -gt 0 -or $row.WriteErr -gt 0) {
                    if ($Hebrew) { "שימו לב: ייתכנו שגיאות בכונן! מומלץ לגבות מידע חשוב." } else { "Warning: drive reports errors/warning! Back up important data." }
                } elseif ($row.TempC -and $row.TempC -ge 60) {
                    if ($Hebrew) { "הדיסק חם יחסית ($tInfo) — בדקו אוורור." } else { "Drive temperature is high ($tInfo) — check airflow." }
                } else {
                    if ($Hebrew) { "הדיסק נראה תקין ובריא." } else { "Drive sensors look healthy." }
                }
                & $log ("=> Disk #$($row.Disk) ($($row.Model)): $(if($Hebrew){'מצב'}else{'Health'})=$($row.Health), $(if($Hebrew){'טמפרטורה'}else{'Temp'})=$tInfo, $(if($Hebrew){'שחיקה'}else{'Wear'})=$wInfo. $warnMsg") $(if($row.Health -eq 'Healthy'){'OK'}else{'WARN'})
            }
            return $txt
        }
        'smart-predict' {
            try {
                $p = @(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop | Select-Object InstanceName, PredictFailure, Reason)
                $txt = ($p | Format-Table -AutoSize | Out-String -Width 160).Trim()
                $bad = @($p | Where-Object { $_.PredictFailure }).Count
                & $log "`n$txt" $(if ($bad -gt 0) { 'WARN' } else { 'OK' })
                & $log $(if ($bad -gt 0) {
                    if ($Hebrew) { "התראה חמורה: אחד הדיסקים צופה תקלה קרובה! גבו את כל הקבצים מיד." } else { "ALERT: Drive predicts hardware failure soon! Back up immediately." }
                } else {
                    if ($Hebrew) { "משמעות התוצאה: כל הדיסקים מדווחים PredictFailure=False — אין התראת כשל צפוי בחומרה." } else { "Meaning: All disks report PredictFailure=False — no imminent hardware failure predicted." }
                }) $(if ($bad -gt 0) { 'ERR' } else { 'OK' })
                return $txt
            } catch {
                & $log "FailurePredictStatus notice: $($_.Exception.Message)" 'WARN'
            }
        }
        'dirty-query' {
            $out = (& fsutil.exe dirty query "${dl}:" 2>&1) | Out-String
            $clean = ($out -match 'NOT Dirty|אינו פגום')
            & $log $out.Trim() $(if ($clean) { 'OK' } else { 'WARN' })
            & $log $(if ($clean) {
                if ($Hebrew) { "משמעות התוצאה: כונן ${dl}: נקי משגיאות! לא מסומן לבדיקה אוטומטית." } else { "Meaning: Drive ${dl}: is clean (NOT Dirty). No forced error scan pending." }
            } else {
                if ($Hebrew) { "משמעות התוצאה: כונן ${dl}: מסומן כ-Dirty (לרוב משליפת USB בלי 'הוצא בבטחה'). תוכלו להריץ 'בדיקת תקינות' או ללחוץ 'מנע סריקת chkdsk בהפעלה'." } else { "Meaning: Drive ${dl}: is marked Dirty — Windows will keep prompting Scan & Fix. Run Check Health or Exclude from boot scan." }
            }) $(if ($clean) { 'OK' } else { 'WARN' })
            return $out.Trim()
        }
        'chkntfs-query' {
            $out = (& chkntfs.exe "${dl}:" 2>&1) | Out-String
            & $log $out.Trim() 'INFO'
            & $log $(if ($Hebrew) { "משמעות: כאן רואים אם לכונן ${dl}: מתוכננת בדיקת דיסק בעליית Windows הבאה." } else { "Meaning: Shows whether drive ${dl}: has a boot-time chkdsk queued." }) 'OK'
            return $out.Trim()
        }
        'chkntfs-exclude' {
            if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator rights required for chkntfs /x.' }
            $out = (& chkntfs.exe /x "${dl}:" 2>&1) | Out-String
            & $log $out.Trim() 'OK'
            & $log $(if ($Hebrew) { "בוצע! מעכשיו Windows ידלג על סריקת כונן ${dl}: בזמן ההדלקה ולא יעכב את פתיחת המחשב." } else { "Done! Windows will now skip scanning drive ${dl}: during startup." }) 'OK'
            return $out.Trim()
        }
        'trim-status' {
            $out = (& fsutil.exe behavior query DisableDeleteNotify 2>&1) | Out-String
            $on = ($out -match 'DisableDeleteNotify\s*=\s*0')
            & $log $out.Trim() 'OK'
            & $log $(if ($on) {
                if ($Hebrew) { "משמעות התוצאה: מצוין! הערך הוא 0 — משמעותו ש-TRIM פועל, והמחשב שומר על מהירות ה-SSD אוטומטית." } else { "Meaning: Value is 0 — TRIM is ON and keeping your SSD fast & healthy." }
            } else {
                if ($Hebrew) { "משמעות התוצאה: TRIM כבוי או מוגבל! לחצו על 'הפעל TRIM ל-SSD במערכת' כדי לשפר ביצועים." } else { "Meaning: TRIM is disabled. Click 'Enable SSD TRIM Globally' to turn it on." }
            }) $(if ($on) { 'OK' } else { 'WARN' })
            return $out.Trim()
        }
        'trim-enable' {
            if (-not (Test-TechFlexIsAdmin)) { throw 'Administrator rights required to enable TRIM.' }
            $out = (& fsutil.exe behavior set DisableDeleteNotify 0 2>&1) | Out-String
            & $log $out.Trim() 'OK'
            & $log $(if ($Hebrew) { "בוצע! פקודת TRIM הופעלה עבור כל כונני ה-SSD במחשב." } else { "Done! TRIM notifications are now enabled system-wide." }) 'OK'
            return $out.Trim()
        }
        'flush-cache' {
            Write-VolumeCache -DriveLetter $dl -ErrorAction Stop
            & $log $(if ($Hebrew) { "הושלם! כל הקבצים שהמתינו בזיכרון המחשב נכתבו במלואם לכונן ${dl}: — כעת בטוח לשלוף אותו." } else { "Done! All pending memory buffers have been written to drive ${dl}: — safe to unplug." }) 'OK'
        }
        'diskpart-dump' {
            $tmpDp = Join-Path $env:TEMP ("tfx-dp-dump-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
            [System.IO.File]::WriteAllText($tmpDp, "list disk`r`nlist volume`r`nlist vdisk`r`n", [System.Text.Encoding]::ASCII)
            try {
                $out = (& diskpart.exe /s $tmpDp 2>&1) | Out-String
                & $log "`n$($out.Trim())" 'OK'
                & $log $(if ($Hebrew) { "הסבר: זו תמונת המצב המדויקת של DiskPart — למעלה הדיסקים הפיזיים, באמצע האותיות והמחיצות, ולמטה דיסקים וירטואליים." } else { "Summary: Top shows physical disks, middle shows volumes/letters, bottom shows virtual VHD disks." }) 'OK'
                return $out.Trim()
            } finally { Remove-Item -LiteralPath $tmpDp -Force -ErrorAction SilentlyContinue }
        }
        'disk-rescan' {
            try { Update-HostStorageCache -ErrorAction SilentlyContinue | Out-Null } catch { }
            $tmpDp = Join-Path $env:TEMP ("tfx-dp-rs-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
            [System.IO.File]::WriteAllText($tmpDp, "rescan`r`n", [System.Text.Encoding]::ASCII)
            try { (& diskpart.exe /s $tmpDp 2>&1) | Out-Null } finally { Remove-Item -LiteralPath $tmpDp -Force -ErrorAction SilentlyContinue }
            & $log $(if ($Hebrew) { "סריקת החומרה מחדש הושלמה! לחצו על 'רענן כוננים ו-SMART' למעלה כדי לעדכן את הכרטיסים." } else { "Hardware storage rescan finished! Click 'Rescan Disks & SMART' above to update cards." }) 'OK'
        }
        'vss-storage' {
            $out = (& vssadmin.exe list shadowstorage 2>&1) | Out-String
            & $log "`n$($out.Trim())" 'INFO'
            & $log $(if ($Hebrew) { "הסבר: השורה 'Used Shadow Copy Storage space' מראה כמה מקום תופסים גיבויי נקודות השחזור. 'Maximum' זה הגבול המקסימלי שווינדוס מרשה להקצות להן." } else { "Meaning: 'Used Shadow Copy Storage space' shows exact space taken by restore points & shadow copies." }) 'OK'
            return $out.Trim()
        }
        'bitlocker-status' {
            $out = (& manage-bde.exe -status 2>&1) | Out-String
            & $log "`n$($out.Trim())" 'INFO'
            $encOn = ($out -match 'Protection Status:\s*Protection On')
            & $log $(if ($encOn) {
                if ($Hebrew) { "משמעות: לפחות כונן אחד מוצפן ומוגן ב-BitLocker! ודאו שגיביתם את מפתח השחזור (Recovery Key) לפני החלפת חומרה/פירמוט." } else { "Meaning: At least one drive has BitLocker Protection ON! Ensure you backed up its recovery key." }
            } else {
                if ($Hebrew) { "משמעות: הצפנת BitLocker כבויה כעת על הכוננים שנבדקו." } else { "Meaning: BitLocker protection is currently OFF on checked drives." }
            }) 'OK'
            return $out.Trim()
        }
        'mountvol-map' {
            $out = (& mountvol.exe 2>&1) | Out-String
            & $log "`n$($out.Trim())" 'INFO'
            & $log $(if ($Hebrew) { "הסבר: כאן מופיעים מזהי ה-GUID של כל המחיצות — גם מחיצות מערכת נסתרות שאין להן אות כמו C או D." } else { "Meaning: Shows internal GUID identifiers for every volume, including hidden EFI/Recovery partitions." }) 'OK'
            return $out.Trim()
        }
        'boot-winre' {
            $rOut = (& reagentc.exe /info 2>&1) | Out-String
            $bOut = (& bcdedit.exe /enum '{current}' 2>&1) | Out-String
            & $log "`n--- WinRE ---`n$($rOut.Trim())`n--- BCD Current ---`n$($bOut.Trim())" 'INFO'
            $winreOn = ($rOut -match 'Enabled|מופעל')
            & $log $(if ($winreOn) {
                if ($Hebrew) { "משמעות: סביבת ההתאוששות (WinRE) פעילה ותקינה — כלומר מסך תיקון האתחול של Windows זמין במקרה תקלה." } else { "Meaning: Windows Recovery (WinRE) is Enabled and healthy." }
            } else {
                if ($Hebrew) { "שימו לב: WinRE לא נראה מופעל כעת (מצב Disabled)." } else { "Notice: Windows Recovery (WinRE) appears Disabled." }
            }) $(if ($winreOn) { 'OK' } else { 'WARN' })
        }
        'gui-diskpart' {
            Start-Process diskpart.exe
            & $log $(if ($Hebrew) { "נפתח חלון DiskPart! פקודות שימושיות: 'list disk' להצגת דיסקים -> 'select disk X' לבחירת דיסק -> 'list partition' -> 'detail disk'." } else { "DiskPart launched! Useful commands: 'list disk', 'select disk X', 'list partition', 'detail disk'." }) 'OK'
        }
        'gui-defrag' {
            Start-Process dfrgui.exe
            & $log $(if ($Hebrew) { "נפתח חלון מיטוב הכוננים של Windows! בחרו כונן ולחצו 'מטב' (Optimize) להרצת TRIM על SSD או איחוי על דיסק קשיח רגיל." } else { "Optimize Drives opened! Select a drive and click Optimize to TRIM an SSD or defragment an HDD." }) 'OK'
        }
        'gui-cleanmgr' {
            Start-Process cleanmgr.exe
            & $log $(if ($Hebrew) { "נפתח ניקוי הדיסק! טיפ למשתמש: לחצו בתחתית על 'נקה קבצי מערכת' כדי לפנות עשרות גיגה-בייט משאריות עדכוני Windows." } else { "Disk Cleanup opened! Tip: click 'Clean up system files' to reclaim space from old Windows Updates." }) 'OK'
        }
        'gui-settings-disks' { Start-Process 'ms-settings:disksandvolumes'; & $log $(if($Hebrew){'נפתח תפריט ההגדרות המודרני של כוננים וווליומים בווינדוס.'}else{'Opened Windows Storage Disks & Volumes Settings.'}) 'OK' }
        'gui-resmon' {
            Start-Process resmon.exe
            & $log $(if ($Hebrew) { "נפתח מוניטור המשאבים! לחצו למעלה על הלשונית Disk ותראו מיד איזה תהליך קורא/כותב הכי הרבה לדיסק." } else { "Resource Monitor opened! Switch to the Disk tab to spot heavy disk read/write processes." }) 'OK'
        }
        'gui-bitlocker' { Start-Process control.exe '/name Microsoft.BitLockerDriveEncryption'; & $log $(if($Hebrew){'נפתח מסך ניהול וגיבוי מפתחות BitLocker.'}else{'Opened BitLocker Control Panel.'}) 'OK' }
    }
}

function New-TechFlexDiskManagerView {
    param(
        [bool]$Hebrew = $false,
        $OwnerWindow = $null,
        [scriptblock]$RunAsyncAction = $null,
        [scriptblock]$LogCallback = $null
    )
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

    $t = { param([string]$En, [string]$He) if ($Hebrew) { $He } else { $En } }.GetNewClosure()

    $xaml = @"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" x:Name="DiskRootGrid" FlowDirection="$(if ($Hebrew) { 'RightToLeft' } else { 'LeftToRight' })">
    <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
    </Grid.RowDefinitions>

    <Grid Grid.Row="0" Margin="0,0,0,10">
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <StackPanel Grid.Column="0">
            <TextBlock x:Name="TxtDiskHeader" Text="Disk &amp; Partition Pro Manager" FontSize="22" FontWeight="SemiBold"/>
            <TextBlock x:Name="TxtDiskSubheader" Text="Visual NVMe/SSD/HDD partition maps, SMART health, temperature &amp; wear, safe resize, MBR-to-GPT, TRIM &amp; space analyzer." FontSize="12.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,2,0,0"/>
        </StackPanel>
        <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
            <Button x:Name="BtnDiskRescan" Style="{DynamicResource AccentButton}" Content="Rescan Disks &amp; SMART" Padding="13,7" Margin="0,0,8,0"/>
            <Button x:Name="BtnDiskRestoreMgr" Style="{DynamicResource FluentButton}" Foreground="#34D399" BorderBrush="#10B981" Content="System Restore..." Padding="11,7" Margin="0,0,8,0"/>
            <Button x:Name="BtnDiskLegacyMgmt" Style="{DynamicResource FluentButton}" Content="diskmgmt.msc" Padding="11,7"/>
        </StackPanel>
    </Grid>

    <!-- Summary KPI Cards -->
    <UniformGrid Grid.Row="1" Columns="4" Margin="0,0,0,10">
        <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="11,8" Margin="0,0,6,0">
            <StackPanel>
                <TextBlock x:Name="LblKpiDisks" Text="Physical Disks" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                <TextBlock x:Name="ValKpiDisks" Text="—" FontSize="17" FontWeight="Bold" Margin="0,2,0,0"/>
            </StackPanel>
        </Border>
        <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="11,8" Margin="3,0,3,0">
            <StackPanel>
                <TextBlock x:Name="LblKpiTotalCap" Text="Total Capacity" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                <TextBlock x:Name="ValKpiTotalCap" Text="—" FontSize="17" FontWeight="Bold" Margin="0,2,0,0"/>
            </StackPanel>
        </Border>
        <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="11,8" Margin="3,0,3,0">
            <StackPanel>
                <TextBlock x:Name="LblKpiUnalloc" Text="Unallocated Space" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                <TextBlock x:Name="ValKpiUnalloc" Text="—" FontSize="17" FontWeight="Bold" Foreground="{DynamicResource AccentBrush}" Margin="0,2,0,0"/>
            </StackPanel>
        </Border>
        <Border Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="11,8" Margin="6,0,0,0">
            <StackPanel>
                <TextBlock x:Name="LblKpiSmart" Text="SMART Health" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                <TextBlock x:Name="ValKpiSmart" Text="—" FontSize="17" FontWeight="Bold" Margin="0,2,0,0"/>
            </StackPanel>
        </Border>
    </UniformGrid>

    <!-- Action Bar + Selection Safety Inspector -->
    <Border Grid.Row="2" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="0,0,0,10">
        <StackPanel>
            <WrapPanel Margin="0,0,0,6">
                <Button x:Name="BtnDskCreate" Style="{DynamicResource AccentButton}" Content="Create Partition" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskExtend" Style="{DynamicResource FluentButton}" Content="Extend" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskShrink" Style="{DynamicResource FluentButton}" Content="Shrink" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskLetter" Style="{DynamicResource FluentButton}" Content="Drive Letter" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskRename" Style="{DynamicResource FluentButton}" Content="Rename Label" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskOptimize" Style="{DynamicResource FluentButton}" Content="TRIM / Optimize" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskCheck" Style="{DynamicResource FluentButton}" Content="Check Health" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskSpace" Style="{DynamicResource FluentButton}" Content="Space Analyzer" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskExplore" Style="{DynamicResource FluentButton}" Content="Open Folder" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskInit" Style="{DynamicResource FluentButton}" Content="Initialize (GPT/MBR)" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskOnlineRO" Style="{DynamicResource FluentButton}" Content="Online / Clear RO" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskWriteProtect" Style="{DynamicResource FluentButton}" Content="Fix Write-Protect / UEFI_NTFS" Padding="10,5" Margin="0,0,6,4" Foreground="#F59E0B" IsEnabled="False"/>
                <Button x:Name="BtnDskMbrGpt" Style="{DynamicResource FluentButton}" Content="MBR -> GPT" Padding="10,5" Margin="0,0,6,4" IsEnabled="False"/>
                <Button x:Name="BtnDskFormat" Style="{DynamicResource FluentButton}" Content="Format..." Padding="10,5" Margin="0,0,6,4" Foreground="#EF4444" IsEnabled="False"/>
                <Button x:Name="BtnDskDelete" Style="{DynamicResource FluentButton}" Content="Delete" Padding="10,5" Margin="0,0,0,4" Foreground="#EF4444" IsEnabled="False"/>
            </WrapPanel>
            <TextBlock x:Name="TxtDiskSelInfo" Text="Click any disk block or row below to inspect and manage partitions safely." FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
        </StackPanel>
    </Border>

    <!-- Visual Proportional Partition Map per Disk -->
    <ScrollViewer Grid.Row="3" MaxHeight="265" VerticalScrollBarVisibility="Auto" Margin="0,0,0,8">
        <StackPanel x:Name="PnlDiskVisualMap"/>
    </ScrollViewer>

    <!-- Tabs: Partitions Table vs Built-in Zero-Software Windows Tools & Commands -->
    <TabControl Grid.Row="4" Background="{DynamicResource BgSurface}" BorderBrush="{DynamicResource BorderBrushSubtle}">
        <TabControl.Resources>
            <Style TargetType="TabItem">
                <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
                <Setter Property="Template">
                    <Setter.Value>
                        <ControlTemplate TargetType="TabItem">
                            <Border x:Name="Bd" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="1,1,1,0" CornerRadius="6,6,0,0" Padding="13,6" Margin="0,0,4,0">
                                <ContentPresenter ContentSource="Header" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsSelected" Value="True">
                                    <Setter TargetName="Bd" Property="Background" Value="{DynamicResource BgSurface}"/>
                                    <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                                    <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                                    <Setter Property="FontWeight" Value="SemiBold"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Setter.Value>
                </Setter>
            </Style>
        </TabControl.Resources>
        <TabItem x:Name="TabDiskParts" Header="Partitions &amp; Volumes">
            <DataGrid x:Name="GridDiskSegments" AutoGenerateColumns="False" IsReadOnly="True" HeadersVisibility="Column"
                      GridLinesVisibility="Horizontal" SelectionMode="Single" FlowDirection="LeftToRight"
                      Background="{DynamicResource BgInput}" Foreground="{DynamicResource TextPrimary}"
                      RowBackground="{DynamicResource BgSurface}" AlternatingRowBackground="{DynamicResource BgSurfaceAlt}"
                      BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="0" CanUserAddRows="False">
                <DataGrid.Columns>
                    <DataGridTextColumn Header="Disk" Binding="{Binding DiskCol}" Width="55"/>
                    <DataGridTextColumn Header="Part" Binding="{Binding PartCol}" Width="55"/>
                    <DataGridTextColumn Header="Letter" Binding="{Binding LetterCol}" Width="55"/>
                    <DataGridTextColumn Header="Label" Binding="{Binding Label}" Width="140"/>
                    <DataGridTextColumn Header="Role" Binding="{Binding Role}" Width="95"/>
                    <DataGridTextColumn Header="FS" Binding="{Binding FileSystem}" Width="65"/>
                    <DataGridTextColumn Header="Size (GB)" Binding="{Binding SizeGB}" Width="80"/>
                    <DataGridTextColumn Header="Used (GB)" Binding="{Binding UsedGB}" Width="80"/>
                    <DataGridTextColumn Header="Free (GB)" Binding="{Binding FreeGB}" Width="80"/>
                    <DataGridTextColumn Header="Used %" Binding="{Binding UsedPctCol}" Width="70"/>
                    <DataGridTextColumn Header="Protection / Notes" Binding="{Binding NoteCol}" Width="*"/>
                </DataGrid.Columns>
            </DataGrid>
        </TabItem>
        <TabItem x:Name="TabDiskBuiltIn" Header="Built-in Windows Disk Tools &amp; Commands (No 3rd-Party Software)">
            <DockPanel LastChildFill="True">
                <Border DockPanel.Dock="Top" Background="{DynamicResource BgSurfaceAlt}" BorderBrush="{DynamicResource BorderBrushSubtle}" BorderThickness="0,0,0,1" Padding="10,7">
                    <TextBlock x:Name="TxtDiskBuiltInBanner" Text="Click any tool below: it explains step-by-step in plain language what it checks, runs the native Windows command (zero 3rd-party software), and translates the result below." FontSize="11.5" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap"/>
                </Border>
                <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="8">
                    <WrapPanel x:Name="PnlDiskBuiltInTools"/>
                </ScrollViewer>
            </DockPanel>
        </TabItem>
    </TabControl>
</Grid>
"@

    $rootEl = [System.Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$xaml)))
    $c = @{}
    foreach ($n in @(
        'DiskRootGrid','TxtDiskHeader','TxtDiskSubheader','BtnDiskRescan','BtnDiskRestoreMgr','BtnDiskLegacyMgmt',
        'LblKpiDisks','ValKpiDisks','LblKpiTotalCap','ValKpiTotalCap','LblKpiUnalloc','ValKpiUnalloc','LblKpiSmart','ValKpiSmart',
        'BtnDskCreate','BtnDskExtend','BtnDskShrink','BtnDskLetter','BtnDskRename','BtnDskOptimize','BtnDskCheck',
        'BtnDskSpace','BtnDskExplore','BtnDskInit','BtnDskOnlineRO','BtnDskWriteProtect','BtnDskMbrGpt','BtnDskFormat','BtnDskDelete',
        'TxtDiskSelInfo','PnlDiskVisualMap','TabDiskParts','TabDiskBuiltIn','TxtDiskBuiltInBanner','GridDiskSegments','PnlDiskBuiltInTools'
    )) { $c[$n] = $rootEl.FindName($n) }

    $st = @{
        RootEl = $rootEl; C = $c; LangHe = [bool]$Hebrew; OwnerWindow = $OwnerWindow
        RunAsyncAction = $RunAsyncAction; LogCallback = $LogCallback
        Inventory = @(); SelectedDisk = $null; SelectedSeg = $null
    }

    $st['T'] = { param([string]$En, [string]$He) if ($st['LangHe']) { $He } else { $En } }.GetNewClosure()

    $st['PromptDialog'] = {
        param([string]$Title, [string]$Body, [string]$DefaultVal = '', [string]$WarnBanner = '', [switch]$Danger)
        $own = $st['OwnerWindow']
        if (-not $own) { try { $own = [System.Windows.Window]::GetWindow($st['RootEl']) } catch { } }
        $pw = New-Object System.Windows.Window
        $pw.Title = $Title; $pw.Width = 460; $pw.SizeToContent = 'Height'; $pw.WindowStartupLocation = 'CenterOwner'
        $pw.Background = '#111A2E'; $pw.Foreground = '#E6EDF8'
        if ($own) { try { $pw.Owner = $own } catch { } }
        $px = @"
<StackPanel xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Margin="16" FlowDirection="$(if ($st['LangHe']) { 'RightToLeft' } else { 'LeftToRight' })">
    $(if ($WarnBanner) { "<Border Background='$(if($Danger){'#450A0A'}else{'#451A03'})' BorderBrush='$(if($Danger){'#EF4444'}else{'#F59E0B'})' BorderThickness='1' CornerRadius='6' Padding='10,8' Margin='0,0,0,10'><TextBlock TextWrapping='Wrap' Foreground='$(if($Danger){'#FECACA'}else{'#FDE68A'})' FontSize='12' FontWeight='SemiBold' Text='$([System.Security.SecurityElement]::Escape($WarnBanner))'/></Border>" } else { '' })
    <TextBlock Text="$([System.Security.SecurityElement]::Escape($Body))" TextWrapping="Wrap" FontSize="12.5" Foreground="#E6EDF8" Margin="0,0,0,8"/>
    <TextBox x:Name="TxtPromptIn" Text="$([System.Security.SecurityElement]::Escape($DefaultVal))" Background="#080E1C" Foreground="#F8FAFC" BorderBrush="#334155" BorderThickness="1" Padding="8,6" FontSize="13" FlowDirection="LeftToRight" Margin="0,0,0,14"/>
    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
        <Button x:Name="BtnOk" Content="$(if ($st['LangHe']) { 'אשר' } else { 'OK' })" Padding="14,6" Background="$(if ($Danger) { '#DC2626' } else { '#2563EB' })" Foreground="White" BorderThickness="0" Margin="0,0,8,0"/>
        <Button x:Name="BtnCancel" Content="$(if ($st['LangHe']) { 'ביטול' } else { 'Cancel' })" Padding="14,6" Background="#1E293B" Foreground="White" BorderThickness="0"/>
    </StackPanel>
</StackPanel>
"@
        $pRoot = [System.Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$px)))
        $pw.Content = $pRoot
        $tb = $pRoot.FindName('TxtPromptIn'); $bOk = $pRoot.FindName('BtnOk'); $bCa = $pRoot.FindName('BtnCancel')
        $resBox = @{ Confirmed = $false; Value = '' }
        $bOk.Tag = @{ Win = $pw; Tb = $tb; Res = $resBox }
        $bOk.Add_Click({ param($s2,$e2) $s2.Tag.Res.Confirmed = $true; $s2.Tag.Res.Value = $s2.Tag.Tb.Text; $s2.Tag.Win.Close() })
        $bCa.Tag = $pw
        $bCa.Add_Click({ param($s2,$e2) $s2.Tag.Close() })
        [void]$pw.ShowDialog()
        return $resBox
    }.GetNewClosure()

    $st['UpdateButtons'] = {
        $d = $st['SelectedDisk']; $seg = $st['SelectedSeg']; $he = $st['LangHe']
        $c = $st['C']
        $hasDisk = ($null -ne $d)
        $isUnalloc = ($null -ne $seg -and $seg.Kind -eq 'Unallocated')
        $isPart = ($null -ne $seg -and $seg.Kind -eq 'Partition')
        $hasLetter = ($isPart -and [bool]$seg.DriveLetter)

        $c.BtnDskCreate.IsEnabled = $isUnalloc
        $c.BtnDskExtend.IsEnabled = ($isPart -and (Test-TechFlexPartitionSafety -Action 'Extend' -Disk $d -Segment $seg).Allowed)
        $c.BtnDskShrink.IsEnabled = ($isPart -and (Test-TechFlexPartitionSafety -Action 'Shrink' -Disk $d -Segment $seg).Allowed)
        $c.BtnDskLetter.IsEnabled = ($isPart -and (Test-TechFlexPartitionSafety -Action 'ChangeLetter' -Disk $d -Segment $seg).Allowed)
        $c.BtnDskRename.IsEnabled = $hasLetter
        $c.BtnDskOptimize.IsEnabled = $hasLetter
        $c.BtnDskCheck.IsEnabled = $hasLetter
        $c.BtnDskSpace.IsEnabled = $hasLetter
        $c.BtnDskExplore.IsEnabled = $hasLetter
        $c.BtnDskFormat.IsEnabled = ($isPart -and (Test-TechFlexPartitionSafety -Action 'Format' -Disk $d -Segment $seg).Allowed)
        $c.BtnDskDelete.IsEnabled = ($isPart -and (Test-TechFlexPartitionSafety -Action 'Delete' -Disk $d -Segment $seg).Allowed)
        $c.BtnDskInit.IsEnabled = ($hasDisk -and $d.PartitionStyle -eq 'RAW')
        $c.BtnDskOnlineRO.IsEnabled = ($hasDisk -and ($d.IsOffline -or $d.IsReadOnly))
        $c.BtnDskWriteProtect.IsEnabled = $hasDisk
        $c.BtnDskMbrGpt.IsEnabled = ($hasDisk -and $d.PartitionStyle -eq 'MBR')

        if (-not $seg) {
            $c.TxtDiskSelInfo.Text = if ($he) { 'לחץ על כל מחיצה, שטח פנוי או שורה כדי לנהל בבטחה.' } else { 'Click any partition block, unallocated gap, or row to inspect and manage safely.' }
        } elseif ($isUnalloc) {
            $c.TxtDiskSelInfo.Text = if ($he) { "נבחר שטח פנוי (Unallocated) בדיסק #$($d.DiskNumber): $($seg.SizeGB) GB — מוכן ליצירת מחיצה." } else { "Selected Unallocated space on Disk #$($d.DiskNumber): $($seg.SizeGB) GB — ready to create a partition." }
        } else {
            $prot = if ($he) { $seg.ProtectReasonHe } else { $seg.ProtectReasonEn }
            $ltr = if ($seg.DriveLetter) { "$($seg.DriveLetter):" } else { 'No Letter' }
            $c.TxtDiskSelInfo.Text = if ($he) {
                "נבחר: דיסק #$($d.DiskNumber) | מחיצה #$($seg.PartitionNumber) [$ltr] ($($seg.Role), $($seg.FileSystem), $($seg.SizeGB) GB)$(if ($prot) { " — $prot" } else { '' })"
            } else {
                "Selected: Disk #$($d.DiskNumber) | Partition #$($seg.PartitionNumber) [$ltr] ($($seg.Role), $($seg.FileSystem), $($seg.SizeGB) GB)$(if ($prot) { " — $prot" } else { '' })"
            }
        }
    }.GetNewClosure()

    $st['RenderVisual'] = {
        $he = $st['LangHe']; $c = $st['C']
        $c.PnlDiskVisualMap.Children.Clear()
        $rows = [System.Collections.Generic.List[object]]::new()

        foreach ($d in $st['Inventory']) {
            $card = New-Object System.Windows.Controls.Border
            $card.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'BgSurfaceAlt')
            $card.SetResourceReference([System.Windows.Controls.Border]::BorderBrushProperty, 'BorderBrushSubtle')
            $card.BorderThickness = '1'; $card.CornerRadius = '9'; $card.Padding = '12,10'; $card.Margin = '0,0,0,8'

            $sp = New-Object System.Windows.Controls.StackPanel
            # Top meta row per disk
            $hdr = New-Object System.Windows.Controls.DockPanel
            $hdr.Margin = '0,0,0,8'
            $leftTxt = New-Object System.Windows.Controls.TextBlock
            $leftTxt.FontWeight = 'SemiBold'; $leftTxt.FontSize = 13
            $leftTxt.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextPrimary')
            $tempPart = if ($null -ne $d.TemperatureC) { " | $($d.TemperatureC)°C" } else { '' }
            $wearPart = if ($null -ne $d.WearPct) { " | Wear $($d.WearPct)%" } else { '' }
            $statePart = if ($d.IsOffline) { ' | OFFLINE' } elseif ($d.IsReadOnly) { ' | READ-ONLY' } else { '' }
            $leftTxt.Text = "Disk $($d.DiskNumber): $($d.FriendlyName)  [$($d.MediaType) · $($d.BusType) · $($d.PartitionStyle)] — $($d.SizeGB) GB$tempPart$wearPart$statePart"
            [void]$hdr.Children.Add($leftTxt)

            $badge = New-Object System.Windows.Controls.Border
            $badge.CornerRadius = '6'; $badge.Padding = '8,2'; $badge.HorizontalAlignment = 'Right'
            $isOk = ($d.HealthStatus -eq 'Healthy' -and -not $d.IsOffline)
            $badge.Background = if ($isOk) { '#14532D' } else { '#7F1D1D' }
            $bt = New-Object System.Windows.Controls.TextBlock
            $bt.Text = "$($d.HealthStatus)$(if ($d.UnallocatedGB -gt 0.05) { " · $($d.UnallocatedGB) GB Free" } else { '' })"
            $bt.FontSize = 11; $bt.FontWeight = 'SemiBold'; $bt.Foreground = if ($isOk) { '#86EFAC' } else { '#FCA5A5' }
            $badge.Child = $bt
            [System.Windows.Controls.DockPanel]::SetDock($badge, $(if ($he) { 'Left' } else { 'Right' }))
            [void]$hdr.Children.Add($badge)
            [void]$sp.Children.Add($hdr)

            # Proportional Partition Bar (LTR geometry so offsets read accurately left->right)
            $barGrid = New-Object System.Windows.Controls.Grid
            $barGrid.Height = 50; $barGrid.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
            $ci = 0
            foreach ($seg in $d.Segments) {
                $col = New-Object System.Windows.Controls.ColumnDefinition
                $col.Width = [System.Windows.GridLength]::new([Math]::Max(3.0, $seg.WidthPct), [System.Windows.GridUnitType]::Star)
                [void]$barGrid.ColumnDefinitions.Add($col)

                $segBtn = New-Object System.Windows.Controls.Button
                $segBtn.Padding = '4,3'; $segBtn.Margin = '1,0,1,0'
                $segBtn.HorizontalContentAlignment = 'Stretch'; $segBtn.VerticalContentAlignment = 'Stretch'
                $segBtn.Background = $seg.ColorHex
                $isSel = ($st['SelectedSeg'] -and $st['SelectedDisk'] -and $st['SelectedDisk'].DiskNumber -eq $d.DiskNumber -and $st['SelectedSeg'].Offset -eq $seg.Offset)
                $segBtn.BorderBrush = if ($isSel) { '#FACC15' } elseif ($seg.Kind -eq 'Unallocated') { '#64748B' } else { '#0F172A' }
                $segBtn.BorderThickness = if ($isSel) { '2.5' } else { '1' }

                $segGrid = New-Object System.Windows.Controls.Grid
                if ($seg.Kind -eq 'Partition' -and $seg.UsedPct -gt 0) {
                    $fillBar = New-Object System.Windows.Controls.ProgressBar
                    $fillBar.Minimum = 0; $fillBar.Maximum = 100; $fillBar.Value = $seg.UsedPct
                    $fillBar.Height = 5; $fillBar.VerticalAlignment = 'Bottom'
                    $fillBar.Background = '#33000000'
                    $fillBar.Foreground = if ($seg.UsedPct -ge 90) { '#EF4444' } else { '#F8FAFC' }
                    $fillBar.BorderThickness = '0'
                    [void]$segGrid.Children.Add($fillBar)
                }

                $segTxt = New-Object System.Windows.Controls.TextBlock
                $segTxt.Foreground = '#FFFFFF'; $segTxt.FontSize = 10.5; $segTxt.FontWeight = 'SemiBold'
                $segTxt.TextTrimming = 'CharacterEllipsis'; $segTxt.VerticalAlignment = 'Center'
                $titleTop = if ($seg.Kind -eq 'Unallocated') { "Unallocated`n$($seg.SizeGB) GB" }
                elseif ($seg.DriveLetter) { "$($seg.DriveLetter): $($seg.Label)`n$($seg.SizeGB) GB ($($seg.FileSystem))" }
                else { "$($seg.Role)`n$($seg.SizeGB) GB" }
                $segTxt.Text = $titleTop
                $segBtn.ToolTip = "$titleTop$(if($seg.Kind -eq 'Partition' -and $seg.FreeGB -gt 0){"`nFree: $($seg.FreeGB) GB ($($seg.UsedPct)% used)"})"
                [void]$segGrid.Children.Add($segTxt)
                $segBtn.Content = $segGrid

                $segBtn.Tag = @{ St = $st; Disk = $d; Seg = $seg }
                $segBtn.Add_Click({
                    param($sender, $e)
                    $info = $sender.Tag
                    $info.St['SelectedDisk'] = $info.Disk
                    $info.St['SelectedSeg'] = $info.Seg
                    & $info.St['UpdateButtons']
                    & $info.St['RenderVisual']
                })
                [System.Windows.Controls.Grid]::SetColumn($segBtn, $ci)
                [void]$barGrid.Children.Add($segBtn)
                $ci++

                [void]$rows.Add([PSCustomObject]@{
                    DiskCol    = "#$($d.DiskNumber)"
                    PartCol    = if ($seg.PartitionNumber -gt 0) { "#$($seg.PartitionNumber)" } else { '—' }
                    LetterCol  = if ($seg.DriveLetter) { "$($seg.DriveLetter):" } else { '—' }
                    Label      = $seg.Label
                    Role       = $seg.Role
                    FileSystem = if ($seg.FileSystem) { $seg.FileSystem } else { '—' }
                    SizeGB     = $seg.SizeGB
                    UsedGB     = $seg.UsedGB
                    FreeGB     = $seg.FreeGB
                    UsedPctCol = if ($seg.Kind -eq 'Partition' -and $seg.UsedPct -gt 0) { "$($seg.UsedPct)%" } else { '—' }
                    NoteCol    = if ($he -and $seg.ProtectReasonHe) { $seg.ProtectReasonHe } elseif ($seg.ProtectReasonEn) { $seg.ProtectReasonEn } else { $seg.PartitionType }
                    _DiskRef   = $d
                    _SegRef    = $seg
                })
            }

            if ($d.Segments.Count -eq 0) {
                $emptyBtn = New-Object System.Windows.Controls.Button
                $emptyBtn.Height = 40; $emptyBtn.Content = "RAW / Empty Disk $($d.DiskNumber) ($($d.SizeGB) GB) — Click to select & Initialize"
                $emptyBtn.Background = '#334155'; $emptyBtn.Foreground = '#F8FAFC'
                $emptyBtn.Tag = @{ St = $st; Disk = $d; Seg = $null }
                $emptyBtn.Add_Click({ param($s2,$e2) $s2.Tag.St['SelectedDisk'] = $s2.Tag.Disk; $s2.Tag.St['SelectedSeg'] = $null; & $s2.Tag.St['UpdateButtons'] })
                [void]$barGrid.Children.Add($emptyBtn)
            }
            [void]$sp.Children.Add($barGrid)
            $card.Child = $sp
            [void]$c.PnlDiskVisualMap.Children.Add($card)
        }
        $c.GridDiskSegments.ItemsSource = $rows
    }.GetNewClosure()

    $st['Refresh'] = {
        param([switch]$Rescan)
        $inv = @(Get-TechFlexDiskInventory -Rescan:$Rescan)
        $st['Inventory'] = $inv
        $c = $st['C']
        $totGB = [Math]::Round((($inv | Measure-Object SizeGB -Sum).Sum), 1)
        $unallocGB = [Math]::Round((($inv | Measure-Object UnallocatedGB -Sum).Sum), 1)
        $badCount = @($inv | Where-Object { $_.HealthStatus -ne 'Healthy' }).Count
        $c.ValKpiDisks.Text = [string]$inv.Count
        $c.ValKpiTotalCap.Text = if ($totGB -ge 1000) { "$([Math]::Round($totGB/1024, 2)) TB" } else { "$totGB GB" }
        $c.ValKpiUnalloc.Text = "$unallocGB GB"
        $c.ValKpiSmart.Text = if ($badCount -eq 0) { & $st['T'] 'All Healthy' 'הכל תקין' } else { & $st['T'] "$badCount Warning" "$badCount אזהרות" }
        $c.ValKpiSmart.Foreground = if ($badCount -eq 0) { '#22C55E' } else { '#EF4444' }
        $st['SelectedDisk'] = $null; $st['SelectedSeg'] = $null
        & $st['RenderVisual']
        & $st['UpdateButtons']
    }.GetNewClosure()

    # DataGrid selection syncs back to selected disk/segment
    $c.GridDiskSegments.Tag = $st
    $c.GridDiskSegments.Add_SelectionChanged({
        param($sender, $e)
        $s = $sender.Tag; $row = $sender.SelectedItem
        if ($s -and $row) {
            $s['SelectedDisk'] = $row._DiskRef
            $s['SelectedSeg'] = $row._SegRef
            & $s['UpdateButtons']
        }
    })

    # Button Handlers (tagged safely so no nested closure issues!)
    $c.BtnDiskRescan.Tag = $st
    $c.BtnDiskRescan.Add_Click({ param($s2,$e2) & $s2.Tag['Refresh'] -Rescan })
    $c.BtnDiskLegacyMgmt.Add_Click({ Start-Process diskmgmt.msc })
    $c.BtnDiskRestoreMgr.Tag = $st
    $c.BtnDiskRestoreMgr.Add_Click({
        param($s2,$e2) $s = $s2.Tag
        if (Get-Command Show-TechFlexRestoreManagerDialog -ErrorAction SilentlyContinue) {
            Show-TechFlexRestoreManagerDialog -Hebrew:$s['LangHe'] -OwnerWindow $s['OwnerWindow'] -LogCallback $s['LogCallback']
        } elseif (Get-Command Open-TechFlexSystemRestore -ErrorAction SilentlyContinue) {
            Open-TechFlexSystemRestore -Mode 'Wizard' -LogCallback $s['LogCallback'] | Out-Null
        } else { Start-Process rstrui.exe }
    })

    $c.BtnDskExplore.Tag = $st
    $c.BtnDskExplore.Add_Click({
        param($s2,$e2) $seg = $s2.Tag['SelectedSeg']
        if ($seg -and $seg.DriveLetter) { Start-Process explorer.exe "$($seg.DriveLetter):\" }
    })

    $c.BtnDskCreate.Tag = $st
    $c.BtnDskCreate.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $d -or -not $seg -or $seg.Kind -ne 'Unallocated') { return }
        $freeL = @(Get-TechFlexFreeDriveLetters)
        $defL = if ($freeL.Count -gt 0) { $freeL[0] } else { '' }
        $r = & $s['PromptDialog'] (& $s['T'] 'Create Partition' 'יצירת מחיצה חדשה') (& $s['T'] "Format: SizeGB,DriveLetter,FileSystem,Label (Max $($seg.SizeGB) GB). Example:" "הזן בפורמט: גודל_בGB,אות,מערכת_קבצים,שם (מקסימום $($seg.SizeGB) GB):") "$($seg.SizeGB),$defL,NTFS,Data" ''
        if (-not $r.Confirmed) { return }
        $parts = @($r.Value -split ',')
        $sz = [double]$parts[0].Trim(); $ltr = if ($parts.Count -ge 2) { $parts[1].Trim() } else { $defL }
        $fs = if ($parts.Count -ge 3 -and $parts[2].Trim() -in 'NTFS','exFAT','FAT32') { $parts[2].Trim() } else { 'NTFS' }
        $lbl = if ($parts.Count -ge 4) { $parts[3].Trim() } else { 'Data' }
        try {
            New-TechFlexPartition -DiskNumber $d.DiskNumber -SizeGB $sz -DriveLetter $ltr -FileSystem $fs -Label $lbl -LogCallback $s['LogCallback'] | Out-Null
            & $s['Refresh'] -Rescan
        } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Create Partition', 'OK', 'Error') | Out-Null }
    })

    $c.BtnDskExtend.Tag = $st
    $c.BtnDskExtend.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $d -or -not $seg) { return }
        try {
            $b = Get-TechFlexPartitionResizeBounds -DiskNumber $d.DiskNumber -PartitionNumber $seg.PartitionNumber
            if ($b.CanExtendGB -le 0.02) { [System.Windows.MessageBox]::Show((& $s['T'] 'No contiguous unallocated space directly after this partition.' 'אין שטח פנוי צמוד מיד אחרי מחיצה זו להרחבה.'), 'Extend', 'OK', 'Information') | Out-Null; return }
            $r = & $s['PromptDialog'] (& $s['T'] 'Extend Volume' 'הרחבת מחיצה') (& $s['T'] "Current: $($b.CurrentGB) GB | Max allowed: $($b.MaxGB) GB. Enter target total size (GB):" "גודל נוכחי: $($b.CurrentGB) GB | מקסימום אפשרי: $($b.MaxGB) GB. הזן גודל יעד כולל (GB):") ([string]$b.MaxGB) ''
            if ($r.Confirmed) { Resize-TechFlexPartitionPro -DiskNumber $d.DiskNumber -PartitionNumber $seg.PartitionNumber -NewSizeGB ([double]$r.Value) -LogCallback $s['LogCallback']; & $s['Refresh'] -Rescan }
        } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Extend', 'OK', 'Error') | Out-Null }
    })

    $c.BtnDskShrink.Tag = $st
    $c.BtnDskShrink.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $d -or -not $seg) { return }
        try {
            $b = Get-TechFlexPartitionResizeBounds -DiskNumber $d.DiskNumber -PartitionNumber $seg.PartitionNumber
            if ($b.CanShrinkGB -le 0.1) { [System.Windows.MessageBox]::Show((& $s['T'] 'Windows cannot shrink this partition further right now.' 'לא ניתן לכווץ מחיצה זו מעבר לגודל הנוכחי כעת.'), 'Shrink', 'OK', 'Information') | Out-Null; return }
            $defTarget = [Math]::Round($b.CurrentGB - [Math]::Min(10.0, ($b.CanShrinkGB / 2)), 2)
            $r = & $s['PromptDialog'] (& $s['T'] 'Shrink Volume' 'כיווץ מחיצה') (& $s['T'] "Current: $($b.CurrentGB) GB | Min allowed: $($b.MinGB) GB (Up to $($b.CanShrinkGB) GB reclaimable). Enter new size (GB):" "גודל נוכחי: $($b.CurrentGB) GB | מינימום מותר: $($b.MinGB) GB (ניתן לפנות עד $($b.CanShrinkGB) GB). הזן גודל חדש (GB):") ([string]$defTarget) ''
            if ($r.Confirmed) { Resize-TechFlexPartitionPro -DiskNumber $d.DiskNumber -PartitionNumber $seg.PartitionNumber -NewSizeGB ([double]$r.Value) -LogCallback $s['LogCallback']; & $s['Refresh'] -Rescan }
        } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Shrink', 'OK', 'Error') | Out-Null }
    })

    $c.BtnDskLetter.Tag = $st
    $c.BtnDskLetter.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $d -or -not $seg) { return }
        $freeL = (Get-TechFlexFreeDriveLetters) -join ', '
        $r = & $s['PromptDialog'] (& $s['T'] 'Change Drive Letter' 'שינוי אות כונן') (& $s['T'] "Available letters: $freeL`nEnter new single letter (or '(None)' to remove):" "אותיות פנויות: $freeL`nהזן אות כונן חדשה (או '(None)' להסרה):") ($freeL.Split(',')[0].Trim()) ''
        if ($r.Confirmed) { try { Set-TechFlexDriveLetter -DiskNumber $d.DiskNumber -PartitionNumber $seg.PartitionNumber -NewLetter $r.Value -LogCallback $s['LogCallback']; & $s['Refresh'] } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Letter', 'OK', 'Error') | Out-Null } }
    })

    $c.BtnDskRename.Tag = $st
    $c.BtnDskRename.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $seg = $s['SelectedSeg']
        if (-not $seg -or -not $seg.DriveLetter) { return }
        $r = & $s['PromptDialog'] (& $s['T'] 'Rename Volume Label' 'שינוי שם כונן') (& $s['T'] "Enter new label for drive $($seg.DriveLetter)::" "הזן שם חדש לכונן $($seg.DriveLetter)::") $seg.Label ''
        if ($r.Confirmed) { try { Set-TechFlexVolumeLabel -DriveLetter $seg.DriveLetter -NewLabel $r.Value -LogCallback $s['LogCallback']; & $s['Refresh'] } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Rename', 'OK', 'Error') | Out-Null } }
    })

    $c.BtnDskOptimize.Tag = $st
    $c.BtnDskOptimize.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $seg -or -not $seg.DriveLetter) { return }
        $dl = $seg.DriveLetter; $mt = $d.MediaType
        if ($s['RunAsyncAction']) { & $s['RunAsyncAction'] { Invoke-TechFlexDriveMaintenance -DriveLetter $TaskParams.Dl -Action 'OptimizeTrim' -MediaType $TaskParams.Mt -LogCallback $logCb } @{ Dl = $dl; Mt = $mt } }
        else { Invoke-TechFlexDriveMaintenance -DriveLetter $dl -Action 'OptimizeTrim' -MediaType $mt -LogCallback $s['LogCallback'] }
    })

    $c.BtnDskCheck.Tag = $st
    $c.BtnDskCheck.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $seg = $s['SelectedSeg']
        if (-not $seg -or -not $seg.DriveLetter) { return }
        $dl = $seg.DriveLetter
        if ($s['RunAsyncAction']) { & $s['RunAsyncAction'] { Invoke-TechFlexDriveMaintenance -DriveLetter $TaskParams.Dl -Action 'CheckScan' -LogCallback $logCb } @{ Dl = $dl } }
        else { Invoke-TechFlexDriveMaintenance -DriveLetter $dl -Action 'CheckScan' -LogCallback $s['LogCallback'] }
    })

    $c.BtnDskSpace.Tag = $st
    $c.BtnDskSpace.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $seg = $s['SelectedSeg']
        if (-not $seg -or -not $seg.DriveLetter) { return }
        $dl = $seg.DriveLetter
        if ($s['RunAsyncAction']) {
            & $s['RunAsyncAction'] {
                & $logCb "Scanning top folders on ${TaskParams.Dl}:\ ..." 'INFO'
                foreach ($row in @(Get-TechFlexDriveSpaceAnalysis -DriveLetter $TaskParams.Dl -TopCount 14)) {
                    & $logCb ("  {0,8:N2} GB  |  {1}" -f $row.SizeGB, $row.Path) 'INFO'
                }
                & $logCb "Space scan on ${TaskParams.Dl}:\ complete." 'OK'
            } @{ Dl = $dl }
        } else {
            foreach ($row in @(Get-TechFlexDriveSpaceAnalysis -DriveLetter $dl)) {
                if ($s['LogCallback']) { & $s['LogCallback'] ("{0} GB - {1}" -f $row.SizeGB, $row.Path) 'INFO' }
            }
        }
    })

    $c.BtnDskInit.Tag = $st
    $c.BtnDskInit.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']
        if (-not $d) { return }
        $r = & $s['PromptDialog'] (& $s['T'] 'Initialize RAW Disk' 'אתחול דיסק ריק') (& $s['T'] "Enter partition style for Disk #$($d.DiskNumber) (GPT or MBR):" "בחר סוג מחיצות לדיסק #$($d.DiskNumber) (GPT או MBR):") 'GPT' (& $s['T'] 'GPT is recommended for modern UEFI systems and drives > 2TB.' 'מומלץ GPT למערכות UEFI מודרניות ולכוננים מעל 2TB.')
        if ($r.Confirmed) { try { $ps = if ($r.Value -match 'MBR') { 'MBR' } else { 'GPT' }; Initialize-TechFlexDiskPro -DiskNumber $d.DiskNumber -PartitionStyle $ps -LogCallback $s['LogCallback']; & $s['Refresh'] -Rescan } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Initialize', 'OK', 'Error') | Out-Null } }
    })

    $c.BtnDskOnlineRO.Tag = $st
    $c.BtnDskOnlineRO.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']
        if (-not $d) { return }
        try { Set-TechFlexDiskState -DiskNumber $d.DiskNumber -BringOnline:($d.IsOffline) -ClearReadOnly:($d.IsReadOnly) -LogCallback $s['LogCallback']; & $s['Refresh'] -Rescan }
        catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Disk State', 'OK', 'Error') | Out-Null }
    })

    $c.BtnDskWriteProtect.Tag = $st
    $c.BtnDskWriteProtect.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $d) { return }
        $dl = if ($seg -and $seg.DriveLetter) { $seg.DriveLetter } else { '' }
        $status = Get-TechFlexUsbWriteProtectStatus -DiskNumber $d.DiskNumber -DriveLetter $dl
        $msg = if ($s['LangHe']) {
            "תיקון 'הדיסק מוגן מפני כתיבה' ומניעת התראות Rufus / UEFI_NTFS על דיסק #$($d.DiskNumber)$(if($dl){" ($($dl): $($status.VolumeLabel))"}):`n" +
            "1. מנקה חסימת Registry (StorageDevicePolicies\WriteProtect)`n" +
            "2. מסיר Read-Only מהדיסק ומהמחיצה (Set-Disk + diskpart)`n" +
            "3. אם קיימת מחיצת האתחול Rufus UEFI_NTFS (כמו E:\UEFI_NTFS): מסיר ממנה את אות הכונן (ומגדיר NoDefaultDriveLetter ב-GPT) כדי שווינדוס לא יציק עם שגיאות כתיבה באף מחשב — בלי לפגוע באתחול!`n" +
            "4. מבצע בדיקת כתיבה חיה לזיהוי נעילת חומרה פיזית של בקר ה-USB.`n`n" +
            "הקלד FIX (או FIX+HIDE להסתרת אות הכונן של UEFI_NTFS / מחיצת אתחול קטנה):"
        } else {
            "Fix 'The disk is write-protected' & stop Rufus UEFI_NTFS nagging on Disk #$($d.DiskNumber)$(if($dl){" ($($dl): $($status.VolumeLabel))"}):`n" +
            "1. Clears StorageDevicePolicies\WriteProtect in Windows Registry`n" +
            "2. Clears Disk & Volume Read-Only via Storage API + diskpart`n" +
            "3. Optionally hides Rufus UEFI_NTFS bootloader drive letter (keeps USB 100% bootable, stops Windows error-check/write-protect popups!)`n" +
            "4. Runs live write test to detect permanent flash controller hardware lock.`n`n" +
            "Type FIX (or FIX+HIDE to hide the tiny UEFI_NTFS partition letter):"
        }
        $defMode = if ($status.IsRufusUefiNtfs) { 'FIX+HIDE' } else { 'FIX' }
        $r = & $s['PromptDialog'] (& $s['T'] 'Fix Write-Protection / UEFI_NTFS' 'תיקון ומניעת הגנת כתיבה (USB / Rufus)') $msg $defMode (& $s['T'] 'Safe fix: removes Windows Read-Only locks and optionally hides tiny Rufus UEFI_NTFS partition without erasing data.' 'תיקון בטוח ללא מחיקת קבצים! מסיר חסימות כתיבה ויכול להסתיר את מחיצת האתחול הקטנה של Rufus.')
        if ($r.Confirmed) {
            try {
                $hide = ($r.Value -match '(?i)HIDE')
                $fixRes = Invoke-TechFlexWriteProtectFix -DiskNumber $d.DiskNumber -DriveLetter $dl -HideUefiNtfsLetter:$hide -LogCallback $s['LogCallback']
                $summary = if ($fixRes.HardwareLocked) {
                    & $s['T'] "Software locks cleared, BUT the flash controller itself returned hardware write-protection! Back up your files and replace this USB/SD drive." "הוסרו חסימות התוכנה, אך בקר ה-USB עצמו נעול בחומרה לקריאה בלבד (תקלת שבב זיכרון או מתג פיזי)! גבה את החומר והחלף דיסק-און-קי."
                } else {
                    & $s['T'] "Write-protection fix complete!`nActions:`n- $($fixRes.ActionsTaken -join "`n- ")" "התיקון הושלם!`nפעולות שבוצעו:`n- $($fixRes.ActionsTaken -join "`n- ")"
                }
                [System.Windows.MessageBox]::Show($summary, (& $s['T'] 'Write-Protection Result' 'תוצאת תיקון הגנת כתיבה'), 'OK', $(if($fixRes.HardwareLocked){'Warning'}else{'Information'})) | Out-Null
                & $s['Refresh'] -Rescan
            } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Write-Protect Fix', 'OK', 'Error') | Out-Null }
        }
    })

    $c.BtnDskMbrGpt.Tag = $st
    $c.BtnDskMbrGpt.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']
        if (-not $d) { return }
        try {
            $val = Invoke-TechFlexMbrToGpt -DiskNumber $d.DiskNumber -ValidateOnly -LogCallback $s['LogCallback']
            if (-not $val.Valid) { [System.Windows.MessageBox]::Show((& $s['T'] "Validation failed — disk cannot be converted live:`n$($val.Output)" "הבדיקה נכשלה — לא ניתן להמיר את הדיסק:`n$($val.Output)"), 'MBR -> GPT', 'OK', 'Warning') | Out-Null; return }
            $r = & $s['PromptDialog'] (& $s['T'] 'Convert MBR -> GPT' 'המרת MBR ל-GPT ללא מחיקה') (& $s['T'] "Validation PASSED! Type CONVERT to convert Disk #$($d.DiskNumber) from MBR to GPT (Remember to switch BIOS boot mode to UEFI if OS disk):" "בדיקת התקינות עברה! הקלד CONVERT להמרת דיסק #$($d.DiskNumber) מ-MBR ל-GPT (לדיסק מערכת העבר את הביוס ל-UEFI אחרי ההמרה):") '' (& $s['T'] 'Non-destructive mbr2gpt conversion passed pre-check.' 'הבדיקה המקדימה עברה בהצלחה — המרה ללא איבוד נתונים.') -Danger
            if ($r.Confirmed) { Invoke-TechFlexMbrToGpt -DiskNumber $d.DiskNumber -ConfirmWord $r.Value -LogCallback $s['LogCallback'] | Out-Null; & $s['Refresh'] -Rescan }
        } catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'MBR -> GPT', 'OK', 'Error') | Out-Null }
    })

    $c.BtnDskFormat.Tag = $st
    $c.BtnDskFormat.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $d -or -not $seg) { return }
        $r = & $s['PromptDialog'] (& $s['T'] 'FORMAT VOLUME (DANGEROUS)' 'פירמוט מחיצה (מסוכן!)') (& $s['T'] "Target: Disk #$($d.DiskNumber) Partition #$($seg.PartitionNumber) [$($seg.DriveLetter): $($seg.Label)]`nType FORMAT,FileSystem,Label to confirm (e.g. FORMAT,NTFS,Backup):" "יעד: דיסק #$($d.DiskNumber) מחיצה #$($seg.PartitionNumber) [$($seg.DriveLetter): $($seg.Label)]`nהקלד FORMAT,מערכת_קבצים,שם לאישור (לדוגמה FORMAT,NTFS,Backup):") '' (& $s['T'] 'WARNING: ALL FILES on this partition will be permanently ERASED!' 'אזהרה חמורה: פירמוט ימחק לצמיתות את כל הקבצים במחיצה זו!') -Danger
        if ($r.Confirmed) {
            $p2 = @($r.Value -split ',')
            $tok = $p2[0].Trim(); $fs = if ($p2.Count -ge 2 -and $p2[1].Trim() -in 'NTFS','exFAT','FAT32') { $p2[1].Trim() } else { 'NTFS' }; $lbl = if ($p2.Count -ge 3) { $p2[2].Trim() } else { $seg.Label }
            try { Format-TechFlexVolumePro -DiskNumber $d.DiskNumber -PartitionNumber $seg.PartitionNumber -FileSystem $fs -Label $lbl -ConfirmWord $tok -LogCallback $s['LogCallback'] | Out-Null; & $s['Refresh'] -Rescan }
            catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Format', 'OK', 'Error') | Out-Null }
        }
    })

    $c.BtnDskDelete.Tag = $st
    $c.BtnDskDelete.Add_Click({
        param($s2,$e2) $s = $s2.Tag; $d = $s['SelectedDisk']; $seg = $s['SelectedSeg']
        if (-not $d -or -not $seg) { return }
        $r = & $s['PromptDialog'] (& $s['T'] 'DELETE PARTITION (DANGEROUS)' 'מחיקת מחיצה (מסוכן!)') (& $s['T'] "Target: Disk #$($d.DiskNumber) Partition #$($seg.PartitionNumber) [$($seg.DriveLetter): $($seg.Label) ($($seg.SizeGB) GB)]`nType DELETE to permanently remove this partition:" "יעד: דיסק #$($d.DiskNumber) מחיצה #$($seg.PartitionNumber) [$($seg.DriveLetter): $($seg.Label) ($($seg.SizeGB) GB)]`nהקלד DELETE לאישור סופי:") '' (& $s['T'] 'WARNING: Deleting a partition permanently destroys all data on it!' 'אזהרה חמורה: מחיקת מחיצה תמחק את כל המידע שעליה לצמיתות!') -Danger
        if ($r.Confirmed) {
            try { Remove-TechFlexPartitionPro -DiskNumber $d.DiskNumber -PartitionNumber $seg.PartitionNumber -ConfirmWord $r.Value.Trim() -LogCallback $s['LogCallback']; & $s['Refresh'] -Rescan }
            catch { [System.Windows.MessageBox]::Show($_.Exception.Message, 'Delete', 'OK', 'Error') | Out-Null }
        }
    })

    $st['RenderBuiltInTools'] = {
        $he = $st['LangHe']; $c = $st['C']
        $c.PnlDiskBuiltInTools.Children.Clear()
        foreach ($tool in (Get-TechFlexBuiltInDiskToolsCatalog)) {
            $cardBtn = New-Object System.Windows.Controls.Button
            $cardBtn.Width = 282; $cardBtn.Margin = '0,0,8,8'; $cardBtn.Padding = '10,8'
            $cardBtn.HorizontalContentAlignment = 'Stretch'; $cardBtn.VerticalContentAlignment = 'Top'
            $cardBtn.SetResourceReference([System.Windows.Controls.Control]::StyleProperty, 'FluentButton')

            $sp = New-Object System.Windows.Controls.StackPanel
            $topRow = New-Object System.Windows.Controls.DockPanel
            $toolGlyphMap = @{
                'smart-reliability'=@(0xE9D9,'#22C55E'); 'smart-predict'=@(0xEA18,'#22C55E'); 'dirty-query'=@(0xE7BA,'#F59E0B')
                'chkntfs-query'=@(0xE81C,'#38BDF8'); 'chkntfs-exclude'=@(0xE72E,'#F59E0B'); 'trim-status'=@(0xE945,'#06B6D4')
                'trim-enable'=@(0xE945,'#22C55E'); 'flush-cache'=@(0xE74E,'#3B82F6'); 'diskpart-dump'=@(0xE756,'#A855F7')
                'disk-rescan'=@(0xE72C,'#38BDF8'); 'vss-storage'=@(0xE777,'#F97316'); 'bitlocker-status'=@(0xE72E,'#EAB308')
                'mountvol-map'=@(0xEDA2,'#14B8A6'); 'boot-winre'=@(0xE90F,'#6366F1'); 'gui-diskpart'=@(0xE756,'#60A5FA')
                'gui-defrag'=@(0xE945,'#10B981'); 'gui-cleanmgr'=@(0xE74D,'#F43F5E'); 'gui-settings-disks'=@(0xE713,'#38BDF8')
                'gui-resmon'=@(0xE9D2,'#EC4899'); 'gui-bitlocker'=@(0xE72E,'#EAB308')
            }
            $gm = if ($toolGlyphMap.ContainsKey($tool.Id)) { $toolGlyphMap[$tool.Id] } else { @(0xEDA2, '#38BDF8') }
            $icoChip = New-Object System.Windows.Controls.Border
            $icoChip.Width = 22; $icoChip.Height = 22; $icoChip.CornerRadius = '5'; $icoChip.Background = $gm[1]; $icoChip.Margin = '0,0,7,0'
            $icoTb = New-Object System.Windows.Controls.TextBlock
            $icoTb.FontFamily = 'Segoe MDL2 Assets'; $icoTb.Text = [string][char]$gm[0]; $icoTb.FontSize = 12; $icoTb.Foreground = '#FFFFFF'
            $icoTb.HorizontalAlignment = 'Center'; $icoTb.VerticalAlignment = 'Center'; $icoChip.Child = $icoTb
            [void]$topRow.Children.Add($icoChip)
            $titleTb = New-Object System.Windows.Controls.TextBlock
            $titleTb.Text = if ($he) { $tool.He } else { $tool.En }
            $titleTb.FontWeight = 'SemiBold'; $titleTb.FontSize = 12.5; $titleTb.TextWrapping = 'Wrap'; $titleTb.VerticalAlignment = 'Center'
            $titleTb.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextPrimary')
            [void]$topRow.Children.Add($titleTb)
            [void]$sp.Children.Add($topRow)

            $cmdTb = New-Object System.Windows.Controls.TextBlock
            $cmdTb.Text = $tool.CmdText
            $cmdTb.FontFamily = 'Consolas'; $cmdTb.FontSize = 10.5; $cmdTb.FlowDirection = [System.Windows.FlowDirection]::LeftToRight
            $cmdTb.TextTrimming = 'CharacterEllipsis'; $cmdTb.Margin = '0,3,0,2'
            $cmdTb.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'AccentBrush')
            [void]$sp.Children.Add($cmdTb)

            $descTb = New-Object System.Windows.Controls.TextBlock
            $descTb.Text = if ($he) { $tool.DescHe } else { $tool.DescEn }
            $descTb.FontSize = 11; $descTb.TextWrapping = 'Wrap'
            $descTb.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'TextMuted')
            [void]$sp.Children.Add($descTb)

            $cardBtn.Content = $sp
            $cardBtn.Tag = @{ St = $st; Tool = $tool }
            $cardBtn.Add_Click({
                param($sender, $e)
                $s = $sender.Tag.St; $tl = $sender.Tag.Tool; $he = [bool]$s['LangHe']
                $seg = $s['SelectedSeg']; $d = $s['SelectedDisk']
                $dl = if ($seg -and $seg.DriveLetter) { $seg.DriveLetter } elseif ($env:SystemDrive) { $env:SystemDrive.Substring(0,1) } else { 'C' }
                $dn = if ($d) { $d.DiskNumber } else { 0 }
                $expLine = if ($he) { $tl.ExplainHe } else { $tl.ExplainEn }
                $s['C'].TxtDiskSelInfo.Text = "$(if($he){$tl.He}else{$tl.En}): $expLine"
                if ($tl.IsLauncher) {
                    try { Invoke-TechFlexBuiltInDiskTool -Id $tl.Id -DriveLetter $dl -DiskNumber $dn -Hebrew:$he -LogCallback $s['LogCallback'] | Out-Null }
                    catch { [System.Windows.MessageBox]::Show($_.Exception.Message, $tl.En, 'OK', 'Error') | Out-Null }
                    return
                }
                if ($s['RunAsyncAction']) {
                    & $s['RunAsyncAction'] {
                        Invoke-TechFlexBuiltInDiskTool -Id $TaskParams.Id -DriveLetter $TaskParams.Dl -DiskNumber $TaskParams.Dn -Hebrew:$TaskParams.He -LogCallback $logCb | Out-Null
                    } @{ Id = $tl.Id; Dl = $dl; Dn = $dn; He = $he }
                } else {
                    Invoke-TechFlexBuiltInDiskTool -Id $tl.Id -DriveLetter $dl -DiskNumber $dn -Hebrew:$he -LogCallback $s['LogCallback'] | Out-Null
                }
            })
            [void]$c.PnlDiskBuiltInTools.Children.Add($cardBtn)
        }
    }.GetNewClosure()

    $st['SetLanguage'] = {
        param([bool]$IsHe)
        $st['LangHe'] = [bool]$IsHe
        $c = $st['C']
        $c.DiskRootGrid.FlowDirection = if ($IsHe) { 'RightToLeft' } else { 'LeftToRight' }
        $c.TxtDiskHeader.Text = & $st['T'] 'Disk & Partition Pro Manager' 'ניהול כוננים ומחיצות מתקדם'
        $c.TxtDiskSubheader.Text = & $st['T'] 'Visual NVMe/SSD/HDD partition maps, SMART health/temp/wear, safe resize, MBR-to-GPT, TRIM & built-in Windows tools.' 'מפת מחיצות חזותית לדיסקים, מדדי SMART/טמפרטורה/שחיקה, כיווץ והרחבה, MBR ל-GPT, תיקון הגנת כתיבה וכלים מובנים.'
        $setTabIco = {
            param($tab, [int]$g, [string]$lbl)
            $sp = New-Object System.Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.VerticalAlignment = 'Center'
            $i = New-Object System.Windows.Controls.TextBlock; $i.FontFamily = 'Segoe MDL2 Assets'; $i.Text = [string][char]$g; $i.FontSize = 13; $i.Margin = '0,0,6,0'; $i.VerticalAlignment = 'Center'
            $t2 = New-Object System.Windows.Controls.TextBlock; $t2.Text = $lbl; $t2.VerticalAlignment = 'Center'
            [void]$sp.Children.Add($i); [void]$sp.Children.Add($t2); $tab.Header = $sp
        }
        & $setTabIco $c.TabDiskParts 0xEDA2 (& $st['T'] 'Partitions & Volumes' 'מחיצות וווליומים')
        & $setTabIco $c.TabDiskBuiltIn 0xE756 (& $st['T'] 'Built-in Windows Tools & Commands (No Software)' 'כלים ופקודות מובנים (ללא תוכנות)')
        $c.TxtDiskBuiltInBanner.Text = & $st['T'] 'Click any tool below: it explains step-by-step in plain language what it does, runs the native Windows command (zero 3rd-party software), and explains what the result means.' 'בחרו כל כלי למטה — הכלי יסביר בעברית פשוטה מה הוא הולך לבדוק או לשנות, יריץ את הפקודה המובנית של Windows (ללא תוכנות חיצוניות), ויתרגם לכם בסוף מה התוצאה אומרת.'
        $c.LblKpiDisks.Text = & $st['T'] 'Physical Disks' 'דיסקים פיזיים'
        $c.LblKpiTotalCap.Text = & $st['T'] 'Total Capacity' 'נפח כולל'
        $c.LblKpiUnalloc.Text = & $st['T'] 'Unallocated Space' 'שטח פנוי להקצאה'
        $c.LblKpiSmart.Text = & $st['T'] 'SMART Health' 'בריאות SMART'
        $dskBtns = @(
            @($c.BtnDiskRescan, 0xE72C, (& $st['T'] 'Rescan Disks & SMART' 'רענן כוננים ו-SMART')),
            @($c.BtnDiskRestoreMgr, 0xE777, (& $st['T'] 'System Restore...' 'שחזור מערכת...')),
            @($c.BtnDiskLegacyMgmt, 0xE713, (& $st['T'] 'Windows diskmgmt.msc' 'ניהול דיסקים הקלאסי')),
            @($c.BtnDskCreate, 0xE710, (& $st['T'] 'Create Partition' 'צור מחיצה')),
            @($c.BtnDskExtend, 0xE740, (& $st['T'] 'Extend' 'הרחב')),
            @($c.BtnDskShrink, 0xE73F, (& $st['T'] 'Shrink' 'כווץ')),
            @($c.BtnDskLetter, 0xE8AC, (& $st['T'] 'Drive Letter' 'אות כונן')),
            @($c.BtnDskRename, 0xE70F, (& $st['T'] 'Rename Label' 'שנה שם')),
            @($c.BtnDskOptimize, 0xE945, (& $st['T'] 'TRIM / Optimize' 'TRIM / מיטוב')),
            @($c.BtnDskCheck, 0xE9D9, (& $st['T'] 'Check Health' 'בדיקת תקינות')),
            @($c.BtnDskSpace, 0xE9D2, (& $st['T'] 'Space Analyzer' 'ניתוח נפח תיקיות')),
            @($c.BtnDskExplore, 0xE8B7, (& $st['T'] 'Open Folder' 'פתח בסייר')),
            @($c.BtnDskInit, 0xE90F, (& $st['T'] 'Initialize (GPT/MBR)' 'אתחול (GPT/MBR)')),
            @($c.BtnDskOnlineRO, 0xE785, (& $st['T'] 'Online / Clear RO' 'העלה לאונליין / שחרר RO')),
            @($c.BtnDskWriteProtect, 0xEA18, (& $st['T'] 'Fix Write-Protect / UEFI_NTFS' 'תקן / מנע הגנת כתיבה')),
            @($c.BtnDskMbrGpt, 0xE8AB, (& $st['T'] 'MBR -> GPT' 'המרה MBR -> GPT')),
            @($c.BtnDskFormat, 0xE777, (& $st['T'] 'Format...' 'פירמוט...')),
            @($c.BtnDskDelete, 0xE74D, (& $st['T'] 'Delete' 'מחק מחיצה'))
        )
        foreach ($db in $dskBtns) {
            $sp = New-Object System.Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.VerticalAlignment = 'Center'
            $ico = New-Object System.Windows.Controls.TextBlock; $ico.FontFamily = 'Segoe MDL2 Assets'; $ico.Text = [string][char]$db[1]; $ico.FontSize = 12.5; $ico.Margin = '0,0,5,0'; $ico.VerticalAlignment = 'Center'
            $lbl = New-Object System.Windows.Controls.TextBlock; $lbl.Text = $db[2]; $lbl.VerticalAlignment = 'Center'
            [void]$sp.Children.Add($ico); [void]$sp.Children.Add($lbl); $db[0].Content = $sp
        }
        $cols = $c.GridDiskSegments.Columns
        $hdrs = if ($IsHe) { @('דיסק','מחיצה','אות','שם תווית','תפקיד','מע"ק','גודל GB','בשימוש GB','פנוי GB','אחוז','הגנה / הערות') } else { @('Disk','Part','Letter','Label','Role','FS','Size (GB)','Used (GB)','Free (GB)','Used %','Protection / Notes') }
        for ($i = 0; $i -lt $cols.Count; $i++) { $cols[$i].Header = $hdrs[$i] }
        & $st['RenderBuiltInTools']
        & $st['UpdateButtons']
    }.GetNewClosure()

    & $st['RenderBuiltInTools']
    return [PSCustomObject]@{
        RootElement = $rootEl
        Controls    = $c
        Refresh     = $st['Refresh']
        SetLanguage = $st['SetLanguage']
    }
}

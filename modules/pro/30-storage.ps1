# Pro catalog: storage and disks
$T = 'storage'

Add-TfxPro -Id 'sto-smart' -Cat $T -Refs '42,438' -En 'SSD/HDD health: wear, errors, temperature, power-on hours' -He 'בריאות SSD/HDD: בלאי, שגיאות, טמפרטורה, שעות פעולה' -Run {
    foreach ($d in Get-PhysicalDisk) {
        $c = $d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
        [PSCustomObject]@{ Disk = $d.FriendlyName; Bus = $d.BusType; Media = $d.MediaType; SizeGB = [math]::Round($d.Size / 1GB); Health = $d.HealthStatus; 'Wear%' = $c.Wear; TempC = $c.Temperature; MaxTempC = $c.TemperatureMax; PowerOnHours = $c.PowerOnHours; ReadErrors = $c.ReadErrorsUncorrected; WriteErrors = $c.WriteErrorsUncorrected; StartStop = $c.StartStopCycleCount
            Verdict = if ($d.HealthStatus -ne 'Healthy' -or $c.ReadErrorsUncorrected -gt 0 -or $c.Wear -ge 90) { 'BACK UP NOW' } elseif ($c.Wear -ge 70 -or $c.Temperature -ge 70) { 'Watch' } else { 'OK' } }
    }
    'Disk errors in the event log (7, 11, 51, 153, 157):'; Get-TfxEvents -Log System -Ids 7, 11, 51, 153, 157 -Days 30 -Max 10
}

Add-TfxPro -Id 'sto-pcie-link' -Cat $T -Refs '42,107,438' -En 'PCIe link speed and width (NVMe/GPU stuck at x1 or Gen1)' -He 'מהירות ורוחב PCIe ‏(NVMe/GPU שתקוע על x1)' -Run {
    $gen = @{ 1 = 'Gen1'; 2 = 'Gen2'; 3 = 'Gen3'; 4 = 'Gen4'; 5 = 'Gen5'; 6 = 'Gen6' }
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Class -in 'SCSIAdapter', 'Display', 'Net', 'HDC', 'DiskDrive' -and $_.InstanceId -like 'PCI\*' } | ForEach-Object {
        $p = @{}; foreach ($k in 'DEVPKEY_PciDevice_CurrentLinkSpeed', 'DEVPKEY_PciDevice_CurrentLinkWidth', 'DEVPKEY_PciDevice_MaxLinkSpeed', 'DEVPKEY_PciDevice_MaxLinkWidth') { $p[$k] = try { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName $k -ErrorAction Stop).Data } catch { $null } }
        if ($null -ne $p.DEVPKEY_PciDevice_CurrentLinkWidth) {
            [PSCustomObject]@{ Device = $_.FriendlyName; Current = "$($gen[[int]$p.DEVPKEY_PciDevice_CurrentLinkSpeed]) x$($p.DEVPKEY_PciDevice_CurrentLinkWidth)"; Max = "$($gen[[int]$p.DEVPKEY_PciDevice_MaxLinkSpeed]) x$($p.DEVPKEY_PciDevice_MaxLinkWidth)"
                Note = if ($p.DEVPKEY_PciDevice_CurrentLinkWidth -lt $p.DEVPKEY_PciDevice_MaxLinkWidth -or $p.DEVPKEY_PciDevice_CurrentLinkSpeed -lt $p.DEVPKEY_PciDevice_MaxLinkSpeed) { 'Below max (idle GPUs drop speed; NVMe should not) - reseat / check slot' } else { 'OK' } }
        }
    }
}

Add-TfxPro -Id 'sto-latency' -Cat $T -Refs '266' -En 'Disk latency and queue (prove a dying disk, 10 s)' -He 'השהיית דיסק ותור (הוכחת דיסק גוסס, 10 שניות)' -Run {
    $c = Get-Counter '\PhysicalDisk(*)\Avg. Disk sec/Read', '\PhysicalDisk(*)\Avg. Disk sec/Write', '\PhysicalDisk(*)\Current Disk Queue Length', '\PhysicalDisk(*)\% Idle Time' -SampleInterval 1 -MaxSamples 10 -ErrorAction SilentlyContinue
    $c.CounterSamples | Where-Object InstanceName -ne '_total' | Group-Object { "$($_.InstanceName)|$($_.Path.Split('\')[-1])" } | ForEach-Object {
        $i, $n = $_.Name -split '\|'; $avg = ($_.Group.CookedValue | Measure-Object -Average).Average; $max = ($_.Group.CookedValue | Measure-Object -Maximum).Maximum
        $isSec = $n -match 'sec/'
        [PSCustomObject]@{ Disk = $i; Counter = $n; Avg = if ($isSec) { "$([math]::Round($avg * 1000, 1)) ms" } else { [math]::Round($avg, 1) }; Max = if ($isSec) { "$([math]::Round($max * 1000, 1)) ms" } else { [math]::Round($max, 1) }; Flag = if ($isSec -and $avg -gt 0.025) { 'SLOW (>25 ms)' } else { '' } }
    }
}

Add-TfxPro -Id 'sto-io-hogs' -Cat $T -Refs '240' -En 'Top disk I/O processes right now' -He 'התהליכים שמעמיסים על הדיסק עכשיו' -Run {
    Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin '_Total', 'Idle' } | Sort-Object IODataBytesPersec -Descending | Select-Object -First 15 Name, IDProcess, @{ n = 'IO MB/s'; e = { [math]::Round($_.IODataBytesPersec / 1MB, 2) } }, @{ n = 'Read MB/s'; e = { [math]::Round($_.IOReadBytesPersec / 1MB, 2) } }, @{ n = 'Write MB/s'; e = { [math]::Round($_.IOWriteBytesPersec / 1MB, 2) } }, PercentProcessorTime
    'Network per adapter:'; Get-CimInstance Win32_PerfFormattedData_Tcpip_NetworkInterface | Select-Object Name, @{ n = 'Mbps'; e = { [math]::Round($_.BytesTotalPersec * 8 / 1MB, 2) } }
}
Add-TfxPro -Id 'sto-lower-priority' -Cat $T -Mode change -Refs '240' -Params @('ProcessName') -En 'Lower priority of a hog process' -He 'הורדת עדיפות של תהליך מעמיס' -Plan 'Set PriorityClass = Idle for every process named <ProcessName> (until it restarts)' -Run { param($a); Get-Process -Name $a.ProcessName -ErrorAction Stop | ForEach-Object { $_.PriorityClass = 'Idle'; "$($_.ProcessName) $($_.Id) -> Idle" } }

Add-TfxPro -Id 'sto-bloat' -Cat $T -Refs '15,280' -En 'Hidden space hogs (hiberfil, shadows, Windows.old, caches, VHDX)' -He 'זוללי מקום נסתרים (‏hiberfil, צללים, ‏Windows.old, מטמונים, VHDX)' -Run {
    $sz = { param($p) try { [math]::Round(((Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 2) } catch { 0 } }
    $rows = [System.Collections.Generic.List[object]]::new()
    $hf = Get-Item 'C:\hiberfil.sys' -Force -ErrorAction SilentlyContinue; if ($hf) { $rows.Add([PSCustomObject]@{ Item = 'hiberfil.sys'; GB = [math]::Round($hf.Length / 1GB, 2); Fix = 'sto-hibernate-off' }) }
    $pf = Get-Item 'C:\pagefile.sys' -Force -ErrorAction SilentlyContinue; if ($pf) { $rows.Add([PSCustomObject]@{ Item = 'pagefile.sys'; GB = [math]::Round($pf.Length / 1GB, 2); Fix = '(keep)' }) }
    foreach ($x in @(@{ I = 'Windows.old'; P = 'C:\Windows.old'; F = 'sto-windows-old' }, @{ I = 'Delivery Optimization cache'; P = "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache"; F = 'sto-reclaim' }, @{ I = 'Windows Update downloads'; P = "$env:SystemRoot\SoftwareDistribution\Download"; F = 'sto-reclaim' }, @{ I = 'User temp'; P = $env:TEMP; F = 'sto-reclaim' }, @{ I = 'Windows temp'; P = "$env:SystemRoot\Temp"; F = 'sto-reclaim' }, @{ I = 'Crash dumps (all users)'; P = 'C:\Users\*\AppData\Local\CrashDumps'; F = 'sys-wer-scrub' }, @{ I = 'npm cache'; P = "$env:LOCALAPPDATA\npm-cache"; F = 'npm cache clean --force' }, @{ I = 'pip cache'; P = "$env:LOCALAPPDATA\pip\Cache"; F = 'pip cache purge' }, @{ I = 'NuGet cache'; P = "$env:USERPROFILE\.nuget\packages"; F = 'dotnet nuget locals all --clear' }, @{ I = 'Recycle Bin'; P = 'C:\$Recycle.Bin'; F = 'Clear-RecycleBin' })) {
        $p = @(Resolve-Path $x.P -ErrorAction SilentlyContinue); if ($p) { $g = ($p | ForEach-Object { & $sz $_.Path } | Measure-Object -Sum).Sum; if ($g -gt 0.05) { $rows.Add([PSCustomObject]@{ Item = $x.I; GB = $g; Fix = $x.F }) } }
    }
    foreach ($v in Get-ChildItem "$env:LOCALAPPDATA\Packages\*\LocalState\ext4.vhdx", "$env:LOCALAPPDATA\Docker\wsl\*\*.vhdx", "$env:LOCALAPPDATA\Docker\wsl\*.vhdx" -ErrorAction SilentlyContinue) { $rows.Add([PSCustomObject]@{ Item = "VHDX $($v.Directory.Parent.Name)"; GB = [math]::Round($v.Length / 1GB, 2); Fix = 'sto-vhdx-compact' }) }
    $ss = (Invoke-TfxNative vssadmin 'list shadowstorage') -split "`r?`n" | Where-Object { $_ -match 'Used Shadow Copy Storage space' }
    $rows | Sort-Object GB -Descending
    'Shadow copies:'; $ss
    $v = Get-Volume -DriveLetter C; "C: free $([math]::Round($v.SizeRemaining / 1GB, 1)) GB of $([math]::Round($v.Size / 1GB, 1)) GB"
}

Add-TfxPro -Id 'sto-reclaim' -Cat $T -Mode change -Refs '15,384' -En 'Safe space reclaim pipeline (reports GB freed per step)' -He 'שחרור מקום בטוח בשלבים (כמה GB כל שלב)' -Plan "1. User + Windows temp files older than 1 day`r`n2. Delivery Optimization cache`r`n3. Windows Update download cache (stops wuauserv/bits briefly)`r`n4. Recycle Bin`r`n5. DISM /Online /Cleanup-Image /StartComponentCleanup (long)`r`nDoes not touch hiberfil.sys, Downloads or user files." -Run {
    $free = { [math]::Round((Get-Volume -DriveLetter C).SizeRemaining / 1GB, 2) }
    $step = { param($n, $s) $b = & $free; try { & $s } catch { }; $a = & $free; [PSCustomObject]@{ Step = $n; FreedGB = [math]::Round($a - $b, 2); FreeNowGB = $a } }
    & $step 'Temp files' { foreach ($t in $env:TEMP, "$env:SystemRoot\Temp") { Get-ChildItem $t -Force -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue } }
    & $step 'Delivery Optimization' { Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue }
    & $step 'Windows Update cache' { Stop-Service wuauserv, bits -Force -ErrorAction SilentlyContinue; Remove-Item "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue; Start-Service wuauserv, bits -ErrorAction SilentlyContinue }
    & $step 'Recycle Bin' { Clear-RecycleBin -Force -ErrorAction SilentlyContinue }
    & $step 'Component store (DISM)' { Invoke-TfxNative dism '/Online /Cleanup-Image /StartComponentCleanup' 1800 | Out-Null }
}

Add-TfxPro -Id 'sto-hibernate-off' -Cat $T -Mode change -Refs '15' -En 'Turn off hibernation (deletes hiberfil.sys)' -He 'כיבוי מצב שינה עמוקה (מוחק hiberfil.sys)' -Plan 'powercfg /hibernate off (also turns off Fast Startup)' -Run { Invoke-TfxNative powercfg '/hibernate off'; 'Hibernation off.' }

Add-TfxPro -Id 'sto-windows-old' -Cat $T -Refs '295' -En 'Rollback window and Windows.old' -He 'חלון החזרה לגרסה קודמת ו-Windows.old' -Run {
    Invoke-TfxNative dism '/Online /Get-OSUninstallWindow'
    if (Test-Path 'C:\Windows.old') { "Windows.old exists: $([math]::Round(((Get-ChildItem C:\Windows.old -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 1)) GB" } else { 'No Windows.old.' }
}
Add-TfxPro -Id 'sto-windows-old-extend' -Cat $T -Mode change -Refs '295' -En 'Extend rollback window to 30 days' -He 'הארכת חלון ההחזרה ל-30 יום' -Plan 'DISM /Online /Set-OSUninstallWindow /Value:30' -Run { Invoke-TfxNative dism '/Online /Set-OSUninstallWindow /Value:30' }
Add-TfxPro -Id 'sto-windows-old-remove' -Cat $T -Mode change -Refs '295' -En 'Remove Windows.old (no rollback after this)' -He 'מחיקת Windows.old (אין חזרה אחרי זה)' -Plan "DISM /Online /Remove-OSUninstall`r`ntakeown + delete C:\Windows.old if still there" -Run {
    Invoke-TfxNative dism '/Online /Remove-OSUninstall' 600
    if (Test-Path 'C:\Windows.old') { Invoke-TfxNative takeown '/f C:\Windows.old /r /d y' 1200 | Out-Null; Invoke-TfxNative icacls 'C:\Windows.old /grant Administrators:F /t /c /q' 1200 | Out-Null; Remove-Item 'C:\Windows.old' -Recurse -Force -ErrorAction SilentlyContinue }
    "Windows.old present: $(Test-Path 'C:\Windows.old')"
}

Add-TfxPro -Id 'sto-treemap' -Cat $T -Refs '76,163' -Params @('Path') -En 'Biggest folders and files (treemap list)' -He 'התיקיות והקבצים הגדולים ביותר' -Run {
    param($a)
    $root = if ($a.Path) { $a.Path } else { $env:USERPROFILE }
    $dirs = Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object { [PSCustomObject]@{ Folder = $_.Name; GB = [math]::Round(((Get-ChildItem -LiteralPath $_.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 2) } } | Sort-Object GB -Descending
    $total = ($dirs | Measure-Object GB -Sum).Sum
    $dirs | Select-Object -First 20 | ForEach-Object { $_ | Add-Member -NotePropertyName Bar -NotePropertyValue ('#' * [math]::Min(40, [math]::Round(40 * $_.GB / [math]::Max(0.01, $total)))) -PassThru }
    'Largest files:'; Get-ChildItem -LiteralPath $root -Recurse -Force -File -ErrorAction SilentlyContinue | Sort-Object Length -Descending | Select-Object -First 15 @{ n = 'GB'; e = { [math]::Round($_.Length / 1GB, 2) } }, LastWriteTime, FullName
    'Forgotten installers in Downloads (> 100 MB):'; Get-ChildItem (Join-Path $env:USERPROFILE 'Downloads') -File -Include *.iso, *.exe, *.msi, *.zip, *.7z, *.rar -Recurse -ErrorAction SilentlyContinue | Where-Object Length -gt 100MB | Select-Object Name, @{ n = 'GB'; e = { [math]::Round($_.Length / 1GB, 2) } }, LastWriteTime
}

Add-TfxPro -Id 'sto-dupes' -Cat $T -Refs '76' -Params @('Path') -En 'Duplicate files (SHA-256)' -He 'קבצים כפולים (‏SHA-256)' -Run {
    param($a)
    $root = if ($a.Path) { $a.Path } else { $env:USERPROFILE }
    $groups = Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue | Where-Object Length -gt 1MB | Group-Object Length | Where-Object Count -gt 1
    $dupes = foreach ($g in $groups) { $g.Group | ForEach-Object { [PSCustomObject]@{ Hash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256 -ErrorAction SilentlyContinue).Hash; Size = $_.Length; Path = $_.FullName } } | Group-Object Hash | Where-Object { $_.Count -gt 1 -and $_.Name } }
    $waste = ($dupes | ForEach-Object { $_.Group[0].Size * ($_.Count - 1) } | Measure-Object -Sum).Sum
    "Duplicate sets: $(@($dupes).Count), wasted $([math]::Round($waste / 1GB, 2)) GB"
    $dupes | Sort-Object { $_.Group[0].Size * $_.Count } -Descending | Select-Object -First 25 | ForEach-Object { "$([math]::Round($_.Group[0].Size / 1MB, 1)) MB x$($_.Count):"; $_.Group.Path | ForEach-Object { "   $_" } }
}

Add-TfxPro -Id 'sto-trim' -Cat $T -Refs '223' -En 'SSD TRIM status' -He 'מצב TRIM ב-SSD' -Run { Invoke-TfxNative fsutil 'behavior query DisableDeleteNotify'; Get-PhysicalDisk | Select-Object FriendlyName, MediaType }
Add-TfxPro -Id 'sto-trim-fix' -Cat $T -Mode change -Refs '223' -En 'Enable TRIM and re-trim SSD volumes now' -He 'הפעלת TRIM והרצת ReTrim עכשיו' -Plan "fsutil behavior set DisableDeleteNotify NTFS 0 / ReFS 0`r`nOptimize-Volume -ReTrim on every SSD volume" -Run {
    Invoke-TfxNative fsutil 'behavior set DisableDeleteNotify NTFS 0'; Invoke-TfxNative fsutil 'behavior set DisableDeleteNotify ReFS 0'
    Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | ForEach-Object { try { Optimize-Volume -DriveLetter $_.DriveLetter -ReTrim -ErrorAction Stop; "$($_.DriveLetter): re-trimmed" } catch { "$($_.DriveLetter): $($_.Exception.Message)" } }
}

Add-TfxPro -Id 'sto-partitions' -Cat $T -Refs '229,47' -En 'Partition map (GPT/MBR, EFI, recovery, 4K alignment, BitLocker)' -He 'מפת מחיצות (‏GPT/MBR, ‏EFI, שחזור, יישור 4K, ‏BitLocker)' -Run {
    foreach ($d in Get-Disk) {
        "Disk $($d.Number) $($d.FriendlyName) $([math]::Round($d.Size / 1GB)) GB $($d.PartitionStyle) $($d.BusType) $(if ($d.IsBoot) { '[boot]' })"
        Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | ForEach-Object {
            $bl = if ($_.DriveLetter) { (Get-BitLockerVolume -MountPoint "$($_.DriveLetter):" -ErrorAction SilentlyContinue).ProtectionStatus } else { '' }
            [PSCustomObject]@{ Part = $_.PartitionNumber; Letter = $_.DriveLetter; Type = $_.Type; GptType = if ($_.GptType) { switch ($_.GptType) { '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}' { 'EFI' } '{e3c9e316-0b5c-4db8-817d-f92df00215ae}' { 'MSR' } '{de94bba4-06d1-4d40-a16a-bfd50179d6ac}' { 'Recovery' } '{ebd0a0a2-b9e5-4433-87c0-68b6b72699c7}' { 'Basic data' } default { $_ } } } else { '' }; SizeGB = [math]::Round($_.Size / 1GB, 2); OffsetMB = [math]::Round($_.Offset / 1MB, 1); Aligned4K = ($_.Offset % 4096 -eq 0); BitLocker = $bl }
        }
    }
}

Add-TfxPro -Id 'sto-esp' -Cat $T -Refs '443' -En 'EFI partition free space and contents' -He 'מקום פנוי ותוכן מחיצת EFI' -Run {
    $letter = [char[]](90..71) | Where-Object { -not (Test-Path "$($_):\") } | Select-Object -First 1
    Invoke-TfxNative mountvol "$($letter): /s" | Out-Null
    try {
        $v = Get-PSDrive $letter -ErrorAction SilentlyContinue
        "EFI partition: free $([math]::Round($v.Free / 1MB)) MB, used $([math]::Round($v.Used / 1MB)) MB $(if ($v.Free -lt 15MB) { '- TOO LOW for feature updates (0xc1900104)' })"
        Get-ChildItem "$($letter):\EFI" -Directory -ErrorAction SilentlyContinue | ForEach-Object { [PSCustomObject]@{ Folder = $_.Name; MB = [math]::Round(((Get-ChildItem $_.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1MB, 1) } } | Sort-Object MB -Descending
        'Large files (vendor firmware backups can be moved off):'; Get-ChildItem "$($letter):\" -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object Length -gt 2MB | Select-Object FullName, @{ n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } }
    }
    finally { Invoke-TfxNative mountvol "$($letter): /d" | Out-Null }
}
Add-TfxPro -Id 'sto-esp-fonts' -Cat $T -Mode change -Refs '443' -En 'Free EFI space: remove boot fonts (safe, Microsoft method)' -He 'פינוי מקום ב-EFI: הסרת גופני אתחול (שיטת Microsoft)' -Plan "mountvol <letter>: /s`r`nDelete \EFI\Microsoft\Boot\Fonts\* (boot menu falls back to default font)`r`nmountvol <letter>: /d" -Run {
    $letter = [char[]](90..71) | Where-Object { -not (Test-Path "$($_):\") } | Select-Object -First 1
    Invoke-TfxNative mountvol "$($letter): /s" | Out-Null
    try { $b = (Get-PSDrive $letter).Free; Remove-Item "$($letter):\EFI\Microsoft\Boot\Fonts\*" -Force -ErrorAction SilentlyContinue; "Freed $([math]::Round(((Get-PSDrive $letter).Free - $b) / 1MB, 1)) MB" } finally { Invoke-TfxNative mountvol "$($letter): /d" | Out-Null }
}

Add-TfxPro -Id 'sto-bcd' -Cat $T -Refs '47,373,443' -En 'Boot entries (BCD) and UEFI firmware boot order' -He 'רשומות אתחול (BCD) וסדר אתחול UEFI' -Run { Invoke-TfxNative bcdedit '/enum'; 'Firmware boot entries:'; Invoke-TfxNative bcdedit '/enum firmware' }
Add-TfxPro -Id 'sto-bootnext' -Cat $T -Mode change -Refs '373' -Params @('EntryId') -En 'Boot once into a firmware entry (USB / PXE) next restart' -He 'אתחול חד-פעמי לרשומת קושחה (‏USB/PXE) בהפעלה הבאה' -Plan 'bcdedit /set {fwbootmgr} bootsequence <EntryId> (copy the {id} from sto-bcd)' -Run { param($a); Invoke-TfxNative bcdedit "/set {fwbootmgr} bootsequence $($a.EntryId)" }
Add-TfxPro -Id 'sto-bcd-backup' -Cat $T -Refs '47,443' -En 'Back up the BCD store' -He 'גיבוי מאגר האתחול (BCD)' -Run { $f = Join-Path (Get-TfxReportDir) ("bcd-{0:yyyyMMdd-HHmm}.bak" -f (Get-Date)); Invoke-TfxNative bcdedit "/export `"$f`""; "Restore with: bcdedit /import `"$f`"" }
Add-TfxPro -Id 'sto-bcdboot' -Cat $T -Mode change -Refs '47' -En 'Rebuild boot files on the EFI partition (bcdboot)' -He 'בנייה מחדש של קבצי האתחול (bcdboot)' -Plan "Back up BCD, then bcdboot C:\Windows /f ALL" -Run { $f = Join-Path (Get-TfxReportDir) 'bcd-before-bcdboot.bak'; Invoke-TfxNative bcdedit "/export `"$f`"" | Out-Null; Invoke-TfxNative bcdboot "$env:SystemRoot /f ALL" }

Add-TfxPro -Id 'sto-mbr2gpt' -Cat $T -Refs '47,421,99' -En 'MBR to GPT readiness (validate only)' -He 'מוכנות להמרת MBR ל-GPT (בדיקה בלבד)' -Run {
    $d = Get-Disk | Where-Object IsBoot
    "Boot disk style: $($d.PartitionStyle)"
    if ($d.PartitionStyle -eq 'GPT') { 'Already GPT.'; return }
    Invoke-TfxNative mbr2gpt "/validate /disk:$($d.Number) /allowFullOS" 120
}
Add-TfxPro -Id 'sto-mbr2gpt-convert' -Cat $T -Mode change -Refs '47,421' -En 'Convert boot disk MBR to GPT (keeps data)' -He 'המרת דיסק האתחול מ-MBR ל-GPT (שומר נתונים)' -Plan "Suspend BitLocker 1 reboot`r`nmbr2gpt /convert /disk:<boot> /allowFullOS`r`nThen switch the BIOS from Legacy/CSM to UEFI before Windows boots again!" -Run {
    $d = Get-Disk | Where-Object IsBoot
    if ($d.PartitionStyle -eq 'GPT') { 'Already GPT.'; return }
    Suspend-BitLocker -MountPoint C: -RebootCount 1 -ErrorAction SilentlyContinue | Out-Null
    Invoke-TfxNative mbr2gpt "/convert /disk:$($d.Number) /allowFullOS" 600
    'Now restart, enter BIOS, set boot mode to UEFI (CSM off).'
}

Add-TfxPro -Id 'sto-winre' -Cat $T -Refs '94,442,14' -En 'Recovery environment (WinRE) and recovery partition size' -He 'סביבת השחזור (WinRE) וגודל מחיצת השחזור' -Run {
    $i = Invoke-TfxNative reagentc '/info'; $i
    $rp = Get-Partition | Where-Object { $_.GptType -eq '{de94bba4-06d1-4d40-a16a-bfd50179d6ac}' -or $_.MbrType -eq 39 }
    foreach ($p in $rp) { $free = try { $v = Get-Volume -Partition $p -ErrorAction Stop; [math]::Round($v.SizeRemaining / 1MB) } catch { '?' }; [PSCustomObject]@{ Disk = $p.DiskNumber; Partition = $p.PartitionNumber; SizeMB = [math]::Round($p.Size / 1MB); FreeMB = $free; Note = if ($p.Size -lt 750MB) { 'Small: KB5034441 / 0x80070643 risk' } else { 'OK' } } }
    if ($i -match 'Disabled') { 'WinRE is DISABLED. Run sto-winre-enable.' }
}
Add-TfxPro -Id 'sto-winre-enable' -Cat $T -Mode change -Refs '94,442' -En 'Enable WinRE (restore Winre.wim from an ISO if missing)' -He 'הפעלת WinRE (שחזור Winre.wim מ-ISO אם חסר)' -Plan "reagentc /enable`r`nIf Winre.wim is missing: look for a mounted Windows ISO or OfflineISOs\*.iso, extract Windows\System32\Recovery\Winre.wim from install.wim index 1 via DISM, copy to C:\Windows\System32\Recovery, reagentc /setreimage + /enable" -Run {
    $r = Invoke-TfxNative reagentc '/enable'; $r
    if ($r -notmatch 'successful|הצליחה|ok') {
        $wim = Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root 'sources\install.wim' } | Where-Object { Test-Path $_ } | Select-Object -First 1
        if (-not $wim) { 'Mount a Windows ISO of the same version (double-click it) and run again.'; return }
        $mnt = Join-Path $env:TEMP 'tfx-wim'; New-Item -ItemType Directory $mnt -Force | Out-Null
        Invoke-TfxNative dism "/Mount-Image /ImageFile:`"$wim`" /Index:1 /MountDir:`"$mnt`" /ReadOnly" 900
        Copy-Item "$mnt\Windows\System32\Recovery\Winre.wim" "$env:SystemRoot\System32\Recovery\Winre.wim" -Force
        Invoke-TfxNative dism "/Unmount-Image /MountDir:`"$mnt`" /Discard" 600
        Invoke-TfxNative reagentc "/setreimage /path $env:SystemRoot\System32\Recovery"
        Invoke-TfxNative reagentc '/enable'
    }
}
Add-TfxPro -Id 'sto-winre-resize' -Cat $T -Mode change -Refs '94,442' -En 'Grow the recovery partition by 250 MB (Microsoft KB5028997 method)' -He 'הגדלת מחיצת השחזור ב-250MB (שיטת KB5028997)' -Plan "Only when the recovery partition directly follows C: on the same disk.`r`nreagentc /disable`r`nShrink C: by 250 MB, delete the recovery partition, create a new one in the freed space (same GPT type/attributes), format NTFS 'Recovery'`r`nreagentc /enable" -Run {
    $c = Get-Partition -DriveLetter C; $rp = Get-Partition -DiskNumber $c.DiskNumber | Where-Object { $_.GptType -eq '{de94bba4-06d1-4d40-a16a-bfd50179d6ac}' -and $_.PartitionNumber -gt $c.PartitionNumber } | Select-Object -First 1
    if (-not $rp) { throw 'Recovery partition is not right after C: - resize manually.' }
    if ((Get-Disk $c.DiskNumber).PartitionStyle -ne 'GPT') { throw 'Only GPT disks are handled here.' }
    Invoke-TfxNative reagentc '/disable'
    Resize-Partition -DriveLetter C -Size ($c.Size - 250MB)
    $newSize = $rp.Size + 250MB
    Remove-Partition -DiskNumber $rp.DiskNumber -PartitionNumber $rp.PartitionNumber -Confirm:$false
    $np = New-Partition -DiskNumber $c.DiskNumber -Size $newSize -GptType '{de94bba4-06d1-4d40-a16a-bfd50179d6ac}'
    Format-Volume -Partition $np -FileSystem NTFS -NewFileSystemLabel 'Recovery' -Confirm:$false | Out-Null
    $np | Set-Partition -NoDefaultDriveLetter $true
    "select disk $($c.DiskNumber)`nselect partition $($np.PartitionNumber)`ngpt attributes=0x8000000000000001`nexit" | Set-Content "$env:TEMP\tfx-dp.txt" -Encoding ASCII
    Invoke-TfxNative diskpart "/s `"$env:TEMP\tfx-dp.txt`""
    Invoke-TfxNative reagentc '/enable'
}

Add-TfxPro -Id 'sto-vss' -Cat $T -Refs '82,249,434,407' -En 'Shadow copies, shadow storage and VSS writers' -He 'עותקי צל, אחסון צל וכותבי VSS' -Run {
    'Writers (any not Stable/No error breaks backups):'
    $w = (Invoke-TfxNative vssadmin 'list writers' 120) -split "`r?`n"; $name = ''
    foreach ($l in $w) { if ($l -match "Writer name: '(.+)'") { $name = $Matches[1] } elseif ($l -match 'State: \[\d+\] (.+)') { $st = $Matches[1] } elseif ($l -match 'Last error: (.+)') { [PSCustomObject]@{ Writer = $name; State = $st; LastError = $Matches[1]; Flag = if ($Matches[1] -ne 'No error' -or $st -ne 'Stable') { 'PROBLEM' } else { '' } } } }
    Invoke-TfxNative vssadmin 'list shadowstorage'
    Get-CimInstance Win32_ShadowCopy -ErrorAction SilentlyContinue | Select-Object ID, VolumeName, InstallDate, @{ n = 'Device'; e = { $_.DeviceObject } }
}
Add-TfxPro -Id 'sto-vss-fix' -Cat $T -Mode change -Refs '407,434' -En 'Restart VSS-related services (fix failed writers)' -He 'הפעלה מחדש של שירותי VSS (תיקון כותבים)' -Plan 'Restart VSS, swprv, CryptSvc, Winmgmt-dependent writers (EventSystem, COMSysApp) and SQLWriter if present' -Run {
    foreach ($s in 'VSS', 'swprv', 'EventSystem', 'COMSysApp', 'CryptSvc', 'SQLWriter') { if (Get-Service $s -ErrorAction SilentlyContinue) { Restart-Service $s -Force -ErrorAction SilentlyContinue; "$s restarted" } }
}
Add-TfxPro -Id 'sto-vss-mount' -Cat $T -Mode change -Refs '82' -Params @('ShadowId') -En 'Open a shadow copy as a folder (file time machine)' -He 'פתיחת עותק צל כתיקייה (מכונת זמן לקבצים)' -Plan 'mklink /d C:\TechFlexShadow-<date> <DeviceObject>\ for the shadow with ID <ShadowId> (from sto-vss); read-only view' -Run {
    param($a)
    $s = Get-CimInstance Win32_ShadowCopy | Where-Object ID -eq $a.ShadowId
    if (-not $s) { throw 'Shadow ID not found (copy the full {GUID} from sto-vss).' }
    $link = "C:\TechFlexShadow-$((Get-Date $s.InstallDate).ToString('yyyyMMdd-HHmm'))"
    cmd.exe /c "mklink /d `"$link`" `"$($s.DeviceObject)\`"" | Out-Null
    Start-Process explorer.exe $link; "Opened $link - copy files out, then delete the link folder (rmdir)."
}
Add-TfxPro -Id 'sto-vss-size' -Cat $T -Mode change -Refs '249' -Params @('Percent') -En 'Set shadow storage limit for C: (restore points space)' -He 'הגדרת מקום לעותקי צל ב-C: (נקודות שחזור)' -Plan 'vssadmin resize shadowstorage /for=C: /on=C: /maxsize=<Percent>% (default 8)' -Run { param($a); $p = if ($a.Percent) { $a.Percent } else { 8 }; Invoke-TfxNative vssadmin "resize shadowstorage /for=C: /on=C: /maxsize=$p%" }
Add-TfxPro -Id 'sto-vss-schedule' -Cat $T -Mode change -Refs '321' -En 'Previous Versions: snapshots at 08:00 and 13:00 daily' -He 'גרסאות קודמות: צילום ב-08:00 וב-13:00 כל יום' -Plan "Turn on System Protection for C:`r`nScheduled task 'TechFlex Shadow Copies' (SYSTEM) at 08:00 and 13:00 creating a Win32_ShadowCopy of C:\" -Run {
    Enable-ComputerRestore -Drive 'C:\' -ErrorAction SilentlyContinue
    $act = New-ScheduledTaskAction -Execute powershell.exe -Argument '-NoProfile -WindowStyle Hidden -Command "Invoke-CimMethod -ClassName Win32_ShadowCopy -MethodName Create -Arguments @{Volume=''C:\''}"'
    Register-ScheduledTask -TaskName 'TechFlex Shadow Copies' -Action $act -Trigger @((New-ScheduledTaskTrigger -Daily -At 08:00), (New-ScheduledTaskTrigger -Daily -At 13:00)) -User SYSTEM -RunLevel Highest -Force | Out-Null
    'Scheduled. Users can right-click a file > Properties > Previous Versions.'
}

Add-TfxPro -Id 'sto-dirty' -Cat $T -Refs '177,196,393,456' -En 'Dirty bit, boot-time CHKDSK loop and last CHKDSK result' -He 'סימון "מלוכלך", לולאת CHKDSK ותוצאת CHKDSK אחרונה' -Run {
    Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | ForEach-Object { "$($_.DriveLetter): $((Invoke-TfxNative fsutil "dirty query $($_.DriveLetter):") -replace '\s+', ' ')" }
    "BootExecute: $((Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' 'BootExecute') -join ' | ')  (normal: autocheck autochk *)"
    'Last CHKDSK results (Wininit 1001):'
    Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Microsoft-Windows-Wininit', 'Chkdsk'; Id = 1001, 26226 } -MaxEvents 2 -ErrorAction SilentlyContinue | ForEach-Object { "--- $($_.TimeCreated)"; ($_.Message -split "`r?`n" | Where-Object { $_ -match 'found|fixed|bad|error|problem|corrupt|KB in' } | Select-Object -First 15) }
}
Add-TfxPro -Id 'sto-chkdsk-scan' -Cat $T -Mode change -Refs '196,393,456' -Params @('Drive') -En 'Online CHKDSK scan (+ spot fix)' -He 'סריקת CHKDSK בזמן עבודה (ותיקון נקודתי)' -Plan "chkdsk <Drive> /scan`r`nIf problems: chkdsk <Drive> /spotfix (system drive: scheduled at next boot)" -Run {
    param($a); $d = if ($a.Drive) { $a.Drive.TrimEnd('\') } else { 'C:' }
    $r = Invoke-TfxNative chkdsk "$d /scan" 3600; ($r -split "`r?`n" | Select-Object -Last 25)
    if ($r -match 'found problems|נמצאו בעיות|errors') { Invoke-TfxNative cmd.exe "/c echo Y| chkdsk $d /spotfix" 600 }
}
Add-TfxPro -Id 'sto-chkdsk-boot' -Cat $T -Mode change -Refs '393' -Params @('Drive') -En 'Schedule full CHKDSK /f at next boot' -He 'תזמון CHKDSK /f מלא באתחול הבא' -Plan 'echo Y | chkdsk <Drive> /f (runs at next restart). Read the result afterwards with sto-dirty.' -Run { param($a); $d = if ($a.Drive) { $a.Drive.TrimEnd('\') } else { 'C:' }; Invoke-TfxNative cmd.exe "/c echo Y| chkdsk $d /f" 60 }
Add-TfxPro -Id 'sto-chkdsk-loop-fix' -Cat $T -Mode change -Refs '177,456' -En 'Stop endless boot-time CHKDSK' -He 'עצירת CHKDSK שרץ בכל אתחול' -Plan "BootExecute = 'autocheck autochk *'`r`nchkntfs /d (default), then run sto-chkdsk-scan to see if the disk really has errors" -Run {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name BootExecute -Value ([string[]]@('autocheck autochk *')) -Type MultiString
    Invoke-TfxNative chkntfs '/d'; 'Done.'
}

Add-TfxPro -Id 'sto-sfc-verify' -Cat $T -Refs '196,233' -En 'Read-only integrity check (SFC verify, DISM CheckHealth, CBS unrepairable)' -He 'בדיקת שלמות לקריאה בלבד (SFC, ‏DISM, קבצים שלא תוקנו)' -Run {
    (Invoke-TfxNative sfc '/verifyonly' 3600) -replace "`0", '' -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 4
    Invoke-TfxNative dism '/Online /Cleanup-Image /CheckHealth' 600
    'Files SFC could not repair (CBS.log):'
    Select-String -Path "$env:SystemRoot\Logs\CBS\CBS.log" -Pattern 'Cannot repair member file' -ErrorAction SilentlyContinue | Select-Object -Last 15 | ForEach-Object { ($_.Line -replace '^.*Cannot repair member file ', '').Substring(0, [math]::Min(160, ($_.Line -replace '^.*Cannot repair member file ', '').Length)) }
}
Add-TfxPro -Id 'sto-dism-source' -Cat $T -Mode change -Refs '233,37,463' -En 'DISM RestoreHealth from a mounted ISO, then SFC' -He 'DISM RestoreHealth ממקור ISO מחובר ואז SFC' -Plan "Find sources\install.wim or install.esd on a mounted drive or USB; if none, mount (read-only) a Windows ISO from OfflineISOs whose build matches this PC`r`nDISM /Online /Cleanup-Image /RestoreHealth /Source:wim:<file>:<index matching edition> /LimitAccess`r`nsfc /scannow" -Run {
    $src = Get-PSDrive -PSProvider FileSystem | ForEach-Object { foreach ($n in 'install.wim', 'install.esd') { $p = Join-Path $_.Root "sources\$n"; if (Test-Path $p) { $p } } } | Select-Object -First 1
    $mounted = $null
    if (-not $src) {
        $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
        foreach ($iso in Get-ChildItem (Join-Path $root 'OfflineISOs') -Filter *.iso -Recurse -ErrorAction SilentlyContinue) {
            $img = Mount-DiskImage -ImagePath $iso.FullName -Access ReadOnly -PassThru -ErrorAction SilentlyContinue; if (-not $img) { continue }
            $dl = ($img | Get-Volume).DriveLetter
            $f = foreach ($n in 'install.wim', 'install.esd') { $p = "${dl}:\sources\$n"; if (Test-Path $p) { $p } }
            $build = [Environment]::OSVersion.Version.Build
            $ok = $f -and (Get-WindowsImage -ImagePath $f[0] -Index 1 -ErrorAction SilentlyContinue).Version -match "\.$build\."
            if ($ok) { $src = $f[0]; $mounted = $iso.FullName; "Using $($iso.Name) (build $build)"; break }
            Dismount-DiskImage -ImagePath $iso.FullName | Out-Null
        }
    }
    if (-not $src) { 'No matching source. Mount a Windows ISO of the same version (or put one in OfflineISOs) first.'; return }
    $ed = (Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'EditionID')
    $idx = (Get-WindowsImage -ImagePath $src | Where-Object { (Get-WindowsImage -ImagePath $src -Index $_.ImageIndex).EditionId -eq $ed } | Select-Object -First 1).ImageIndex; if (-not $idx) { $idx = 1 }
    $kind = if ($src -like '*.esd') { 'esd' } else { 'wim' }
    Invoke-TfxNative dism "/Online /Cleanup-Image /RestoreHealth /Source:${kind}:`"$src`":$idx /LimitAccess" 7200
    (Invoke-TfxNative sfc '/scannow' 7200) -replace "`0", '' -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 4
    if ($mounted) { Dismount-DiskImage -ImagePath $mounted | Out-Null }
}

Add-TfxPro -Id 'sto-write-protect' -Cat $T -Refs '238' -En 'Write-protected disk / USB check' -He 'בדיקת דיסק או USB מוגן מכתיבה' -Run {
    "StorageDevicePolicies WriteProtect = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies' 'WriteProtect')"
    "Removable storage deny-write policy = $(Get-TfxRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices\{53f5630d-b6bf-11d0-94f2-00a0c91efb8b}' 'Deny_Write')"
    Get-Disk | Select-Object Number, FriendlyName, BusType, IsReadOnly, IsOffline, OperationalStatus
}
Add-TfxPro -Id 'sto-write-protect-clear' -Cat $T -Mode change -Refs '238' -Params @('DiskNumber') -En 'Clear write protection on a disk' -He 'הסרת הגנת כתיבה מדיסק' -Plan "StorageDevicePolicies WriteProtect = 0`r`nSet-Disk <DiskNumber> -IsReadOnly `$false -IsOffline `$false (if it stays read-only, the flash controller has failed)" -Run {
    param($a)
    New-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies' -Force | Out-Null; Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies' WriteProtect 0 -Type DWord
    Set-Disk -Number ([int]$a.DiskNumber) -IsOffline $false -ErrorAction SilentlyContinue; Set-Disk -Number ([int]$a.DiskNumber) -IsReadOnly $false
    "Disk $($a.DiskNumber) read-only now: $((Get-Disk -Number ([int]$a.DiskNumber)).IsReadOnly)"
}

Add-TfxPro -Id 'sto-format-usb' -Cat $T -Mode change -Refs '258' -Params @('DriveLetter', 'FileSystem', 'Label') -En 'Format a USB drive (FAT32 / exFAT / NTFS) - erases it' -He 'פרמוט כונן USB ‏(FAT32/exFAT/NTFS) - מוחק הכל' -Plan 'Only USB disks. Clear-Disk, GPT, one partition, Format-Volume <FileSystem> (FAT32 limited to 32 GB by Windows; larger drives get exFAT). ALL DATA ON THAT USB IS ERASED.' -Run {
    param($a)
    $v = Get-Volume -DriveLetter $a.DriveLetter.TrimEnd(':') -ErrorAction Stop; $disk = $v | Get-Partition | Get-Disk
    if ($disk.BusType -ne 'USB' -or $disk.IsBoot -or $disk.IsSystem) { throw "Refusing: disk $($disk.Number) is $($disk.BusType) (only non-system USB disks)." }
    $fs = if ($a.FileSystem) { $a.FileSystem.ToUpper() } else { 'EXFAT' }
    if ($fs -eq 'FAT32' -and $disk.Size -gt 32GB) { $fs = 'EXFAT'; 'Drive is over 32 GB: using exFAT (Windows cannot create larger FAT32).' }
    Clear-Disk -Number $disk.Number -RemoveData -RemoveOEM -Confirm:$false
    Initialize-Disk -Number $disk.Number -PartitionStyle MBR -ErrorAction SilentlyContinue
    $p = New-Partition -DiskNumber $disk.Number -UseMaximumSize -DriveLetter $a.DriveLetter.TrimEnd(':')
    Format-Volume -Partition $p -FileSystem $fs -NewFileSystemLabel $(if ($a.Label) { $a.Label } else { 'USB' }) -Confirm:$false | Select-Object DriveLetter, FileSystem, Size
}
Add-TfxPro -Id 'sto-bitlocker-to-go' -Cat $T -Mode change -Sensitive -Refs '258,169' -Params @('DriveLetter', 'Password') -En 'Encrypt a USB drive with a password (BitLocker To Go)' -He 'הצפנת כונן USB בסיסמה (BitLocker To Go)' -Plan 'Enable-BitLocker <DriveLetter> -PasswordProtector -EncryptionMethod XtsAes128 -UsedSpaceOnly; add a recovery password and print it' -Run {
    param($a)
    $d = "$($a.DriveLetter.TrimEnd(':')):"
    Enable-BitLocker -MountPoint $d -EncryptionMethod Aes128 -UsedSpaceOnly -PasswordProtector -Password (ConvertTo-SecureString $a.Password -AsPlainText -Force) | Out-Null
    $r = Add-BitLockerKeyProtector -MountPoint $d -RecoveryPasswordProtector
    "Encrypting $d. Recovery key: $(($r.KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword' | Select-Object -Last 1).RecoveryPassword)"
}

Add-TfxPro -Id 'sto-takeown' -Cat $T -Mode change -Refs '234,455' -Params @('Path') -En 'Take ownership and reset permissions on a rescued folder' -He 'לקיחת בעלות ואיפוס הרשאות לתיקייה משוחזרת' -Plan "icacls <Path> /save <reports>\acl-backup-<time>.txt /t (restore: icacls <parent> /restore <file>)`r`ntakeown /f <Path> /r /d y`r`nicacls <Path> /reset /t /c /q (re-enables inheritance)`r`nicacls <Path> /grant Administrators:F SYSTEM:F <you>:F /t /c /q" -Run {
    param($a)
    if (-not $a.Path -or -not (Test-Path -LiteralPath $a.Path)) { 'Path not found.'; return }
    $bk = Join-Path (Get-TfxReportDir) "acl-backup-$(Get-Date -Format yyyyMMdd-HHmmss).txt"
    Invoke-TfxNative icacls "`"$($a.Path)`" /save `"$bk`" /t /c /q" 3600 | Out-Null
    "ACL backup: $bk  (undo: icacls `"$(Split-Path $a.Path -Parent)`" /restore `"$bk`")"
    Invoke-TfxNative takeown "/f `"$($a.Path)`" /r /d y" 3600 | Select-Object -Last 2
    Invoke-TfxNative icacls "`"$($a.Path)`" /reset /t /c /q" 3600
    Invoke-TfxNative icacls "`"$($a.Path)`" /grant *S-1-5-32-544:F *S-1-5-18:F `"$env:USERDOMAIN\$env:USERNAME`":F /t /c /q" 3600
}

Add-TfxPro -Id 'sto-longpaths' -Cat $T -Refs '235' -Params @('Path') -En 'Long paths (>260) and broken junctions before migration' -He 'נתיבים ארוכים (מעל 260) וקיצורי NTFS שבורים לפני העברה' -Run {
    param($a)
    "LongPathsEnabled = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'LongPathsEnabled')"
    $root = if ($a.Path) { $a.Path } else { $env:USERPROFILE }
    $long = Get-ChildItem -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.FullName.Length -gt 250 }
    "Paths over 250 chars under ${root}: $(@($long).Count)"; $long | Select-Object -First 20 @{ n = 'Len'; e = { $_.FullName.Length } }, FullName
    'Junctions / symlinks with missing targets:'
    Get-ChildItem -LiteralPath $root -Recurse -Force -Attributes ReparsePoint -ErrorAction SilentlyContinue | ForEach-Object { $t = $_.Target; if ($t -and -not (Test-Path -LiteralPath $t)) { [PSCustomObject]@{ Link = $_.FullName; Target = $t } } } | Select-Object -First 20
}
Add-TfxPro -Id 'sto-longpaths-on' -Cat $T -Mode change -Refs '235' -En 'Enable long paths in Windows' -He 'הפעלת נתיבים ארוכים ב-Windows' -Plan 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem LongPathsEnabled = 1' -Run { Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' LongPathsEnabled 1 -Type DWord; 'Enabled.' }

Add-TfxPro -Id 'sto-storage-spaces' -Cat $T -Refs '169' -En 'Storage Spaces pools and virtual disks (degraded mirrors)' -He 'מאגרי Storage Spaces ודיסקים וירטואליים' -Run {
    Get-StoragePool -IsPrimordial $false -ErrorAction SilentlyContinue | Select-Object FriendlyName, HealthStatus, OperationalStatus, @{ n = 'SizeGB'; e = { [math]::Round($_.Size / 1GB) } }, @{ n = 'UsedGB'; e = { [math]::Round($_.AllocatedSize / 1GB) } }
    Get-VirtualDisk -ErrorAction SilentlyContinue | Select-Object FriendlyName, ResiliencySettingName, HealthStatus, OperationalStatus
    Get-PhysicalDisk | Where-Object { $_.CanPool -eq $false -and $_.Usage -ne 'Auto-Select' } | Select-Object FriendlyName, Usage, HealthStatus
}

Add-TfxPro -Id 'sto-image-mount' -Cat $T -Mode change -Refs '406' -Params @('ImagePath') -En 'Mount a VHDX / VHD / ISO read-only' -He 'חיבור VHDX/VHD/ISO לקריאה בלבד' -Plan 'Mount-DiskImage -ImagePath <ImagePath> -Access ReadOnly. Dismount with sto-image-unmount.' -Run { param($a); $m = Mount-DiskImage -ImagePath $a.ImagePath -Access ReadOnly -PassThru; ($m | Get-Disk -ErrorAction SilentlyContinue | Get-Partition -ErrorAction SilentlyContinue | Where-Object DriveLetter | ForEach-Object { "Mounted as $($_.DriveLetter):" }); ($m | Get-Volume -ErrorAction SilentlyContinue | ForEach-Object { "ISO as $($_.DriveLetter):" }) }
Add-TfxPro -Id 'sto-image-unmount' -Cat $T -Mode change -Refs '406' -Params @('ImagePath') -En 'Dismount a mounted image' -He 'ניתוק קובץ תמונה מחובר' -Plan 'Dismount-DiskImage -ImagePath <ImagePath>' -Run { param($a); Dismount-DiskImage -ImagePath $a.ImagePath | Out-Null; 'Dismounted.' }

Add-TfxPro -Id 'sto-vhdx-compact' -Cat $T -Mode change -Refs '149' -En 'Compact WSL2 / Docker virtual disks' -He 'דחיסת דיסקים וירטואליים של WSL2 ו-Docker' -Plan "wsl --shutdown (closes every WSL distro and Docker Desktop)`r`nFor each ext4.vhdx / docker vhdx: Optimize-VHD -Mode Full (Hyper-V module) or diskpart compact vdisk" -Run {
    Invoke-TfxNative wsl '--shutdown' 60 | Out-Null
    Get-Process 'Docker Desktop', 'com.docker.backend' -ErrorAction SilentlyContinue | Stop-Process -Force
    foreach ($v in Get-ChildItem "$env:LOCALAPPDATA\Packages\*\LocalState\ext4.vhdx", "$env:LOCALAPPDATA\Docker\wsl\*\*.vhdx", "$env:LOCALAPPDATA\Docker\wsl\*.vhdx" -ErrorAction SilentlyContinue) {
        $b = $v.Length
        if (Get-Command Optimize-VHD -ErrorAction SilentlyContinue) { Optimize-VHD -Path $v.FullName -Mode Full }
        else { "select vdisk file=`"$($v.FullName)`"`nattach vdisk readonly`ncompact vdisk`ndetach vdisk`nexit" | Set-Content "$env:TEMP\tfx-compact.txt" -Encoding ASCII; Invoke-TfxNative diskpart "/s `"$env:TEMP\tfx-compact.txt`"" 3600 | Out-Null }
        "$($v.FullName): $([math]::Round($b / 1GB, 1)) GB -> $([math]::Round((Get-Item $v.FullName).Length / 1GB, 1)) GB"
    }
}

Add-TfxPro -Id 'sto-driverstore' -Cat $T -Refs '279' -En 'Old driver versions in DriverStore (reclaimable)' -He 'גרסאות דרייבר ישנות ב-DriverStore (אפשר לפנות)' -Run {
    $drv = Get-WindowsDriver -Online -ErrorAction SilentlyContinue | Where-Object { -not $_.Inbox }
    $old = $drv | Group-Object OriginalFileName | Where-Object Count -gt 2 | ForEach-Object { $_.Group | Sort-Object { [version]($_.Version -replace '[^\d\.]', '') } -Descending | Select-Object -Skip 2 }
    $size = ($old | ForEach-Object { $f = Get-ChildItem "$env:SystemRoot\System32\DriverStore\FileRepository" -Directory -Filter "$([IO.Path]::GetFileNameWithoutExtension($_.OriginalFileName))*" -ErrorAction SilentlyContinue; ($f | Get-ChildItem -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / [math]::Max(1, @($f).Count) } | Measure-Object -Sum).Sum
    "Third-party driver packages: $(@($drv).Count). Superseded (keeping newest 2 per driver): $(@($old).Count), about $([math]::Round($size / 1GB, 2)) GB"
    $old | Select-Object Driver, OriginalFileName, ProviderName, Version, Date | Select-Object -First 40
}
Add-TfxPro -Id 'sto-driverstore-prune' -Cat $T -Mode change -Refs '279' -En 'Delete superseded driver packages (keeps newest 2)' -He 'מחיקת חבילות דרייבר ישנות (שומר את 2 החדשות)' -Plan 'For every third-party driver with more than 2 versions: pnputil /delete-driver oemNN.inf for the older ones (never /force, so in-use drivers are skipped)' -Run {
    $drv = Get-WindowsDriver -Online | Where-Object { -not $_.Inbox }
    $old = $drv | Group-Object OriginalFileName | Where-Object Count -gt 2 | ForEach-Object { $_.Group | Sort-Object { [version]($_.Version -replace '[^\d\.]', '') } -Descending | Select-Object -Skip 2 }
    foreach ($o in $old) { $r = Invoke-TfxNative pnputil "/delete-driver $($o.Driver)"; "$($o.Driver) $($o.OriginalFileName) $($o.Version): $(if ($r -match 'deleted|נמחק') { 'deleted' } else { 'kept (in use)' })" }
}

Add-TfxPro -Id 'sto-winsxs' -Cat $T -Refs '280,452' -En 'WinSxS real size vs reclaimable' -He 'הגודל האמיתי של WinSxS ומה אפשר לפנות' -Run { Invoke-TfxNative dism '/Online /Cleanup-Image /AnalyzeComponentStore' 900 }
Add-TfxPro -Id 'sto-winsxs-resetbase' -Cat $T -Mode change -Refs '280,452' -En 'Deep component cleanup (ResetBase - updates cannot be uninstalled)' -He 'ניקוי רכיבים עמוק (‏ResetBase - אי אפשר להסיר עדכונים)' -Plan 'DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase' -Run { Invoke-TfxNative dism '/Online /Cleanup-Image /StartComponentCleanup /ResetBase' 3600 }

Add-TfxPro -Id 'sto-storage-sense' -Cat $T -Mode change -Refs '390' -En 'Storage Sense: temp > 7 days, Recycle Bin > 14 days, keep Downloads' -He 'חוש אחסון: זמניים מעל 7 ימים, סל מחזור מעל 14, בלי הורדות' -Plan 'HKCU StorageSense\Parameters\StoragePolicy: 01=1, 04=1 (temp), 08=1 + 256=14 (recycle bin), 32=0 + 512=0 (Downloads never), 2048=7 (run weekly)' -Run {
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; New-Item $k -Force | Out-Null
    foreach ($kv in @{ '01' = 1; '04' = 1; '08' = 1; '256' = 14; '32' = 0; '512' = 0; '2048' = 7 }.GetEnumerator()) { Set-ItemProperty $k -Name $kv.Key -Value $kv.Value -Type DWord }
    'Storage Sense configured for this user.'
}

Add-TfxPro -Id 'sto-wipe-free' -Cat $T -Mode change -Refs '65' -Params @('Drive') -En 'Wipe free space + data destruction certificate' -He 'מחיקת שטח פנוי ותעודת השמדת מידע' -Plan "cipher /w:<Drive> (3 passes over free space, slow)`r`nHTML certificate with disk model + serial, method, start/end time in TechFlex-Reports" -Run {
    param($a)
    $d = if ($a.Drive) { $a.Drive.TrimEnd('\') } else { 'C:' }
    $start = Get-Date; Invoke-TfxNative cipher "/w:$d\" 86400 | Select-Object -Last 3; $end = Get-Date
    $disk = Get-Partition -DriveLetter $d.TrimEnd(':') | Get-Disk
    $html = "<html><meta charset='utf-8'><body style='font-family:Segoe UI;max-width:700px'><h2>Data Sanitization Certificate</h2><p>Computer: $env:COMPUTERNAME<br>Disk: $($disk.FriendlyName)<br>Serial: $($disk.SerialNumber)<br>Volume: $d<br>Method: Free-space overwrite, 3 passes (0x00, 0xFF, random) - cipher /w (NIST SP 800-88 Clear, free space only)<br>Started: $start<br>Finished: $end</p><p>Technician: ______________________ &nbsp; Signature: ______________________</p></body></html>"
    $f = Join-Path (Get-TfxReportDir) "wipe-certificate-$($disk.SerialNumber -replace '\W', '')-$(Get-Date -Format yyyyMMdd).html"; Set-Content $f $html -Encoding UTF8; "Certificate: $f"
}

Add-TfxPro -Id 'sto-robocopy' -Cat $T -Mode change -Refs '276,42' -Params @('Source', 'Destination') -En 'Fast multithreaded copy / dying-drive rescue (robocopy)' -He 'העתקה מהירה מרובת תהליכים / הצלת דיסק גוסס' -Plan 'robocopy <Source> <Destination> /E /COPY:DAT /MT:16 /R:1 /W:1 /XJ /FFT /NP /TEE /LOG:<Reports>\robocopy-<date>.log (copies only - never deletes at the destination)' -Run {
    param($a)
    $log = Join-Path (Get-TfxReportDir) ("robocopy-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
    $r = Invoke-TfxNative robocopy "`"$($a.Source)`" `"$($a.Destination)`" /E /COPY:DAT /MT:16 /R:1 /W:1 /XJ /FFT /NP /NFL /NDL /LOG:`"$log`"" 86400
    Get-Content $log -Tail 14
    'Files that failed:'; Select-String -Path $log -Pattern 'ERROR' | Select-Object -First 20 | ForEach-Object Line
}

Add-TfxPro -Id 'sto-move-userfolders' -Cat $T -Mode change -Refs '163' -Params @('TargetRoot') -En 'Move Desktop/Documents/Downloads/Pictures/Videos to another drive' -He 'העברת שולחן עבודה, מסמכים, הורדות, תמונות וסרטונים לכונן אחר' -Plan "For each folder: robocopy <old> <TargetRoot>\<name> /E /COPY:DAT /MT:16 /R:1 /W:1`r`nUpdate HKCU User Shell Folders to the new path`r`nOld folders are left in place (delete them yourself after checking). Sign out afterwards." -Run {
    param($a)
    $map = [ordered]@{ Desktop = 'Desktop'; Personal = 'Documents'; '{374DE290-123F-4565-9164-39C4925E467B}' = 'Downloads'; 'My Pictures' = 'Pictures'; 'My Video' = 'Videos' }
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    foreach ($e in $map.GetEnumerator()) {
        $old = [Environment]::ExpandEnvironmentVariables((Get-ItemProperty $k).($e.Key)); $new = Join-Path $a.TargetRoot $e.Value
        New-Item -ItemType Directory $new -Force | Out-Null
        Invoke-TfxNative robocopy "`"$old`" `"$new`" /E /COPY:DAT /MT:16 /R:1 /W:1 /XJ /NFL /NDL /NP" 86400 | Out-Null
        Set-ItemProperty $k -Name $e.Key -Value $new -Type ExpandString; "$($e.Value): $old -> $new"
    }
    'Sign out and in. Then check the new folders and delete the old ones.'
}

Add-TfxPro -Id 'sto-raid-ahci' -Cat $T -Mode change -Refs '314' -En 'Prepare RAID/RST <-> AHCI switch (no 0x7B)' -He 'הכנה להחלפה בין RAID/RST ל-AHCI (בלי 0x7B)' -Plan "bcdedit /set {current} safeboot minimal`r`nRunOnce '*TechFlexClearSafeboot' -> bcdedit /deletevalue {current} safeboot (runs in Safe Mode)`r`nNow reboot, change SATA mode in BIOS, Windows boots Safe Mode once, loads the new driver, next boot is normal." -Run {
    Invoke-TfxNative bcdedit '/set {current} safeboot minimal'
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -Name '*TechFlexClearSafeboot' -Value 'bcdedit /deletevalue {current} safeboot'
    'Reboot, switch the storage mode in BIOS, and let Windows boot (Safe Mode once).'
}

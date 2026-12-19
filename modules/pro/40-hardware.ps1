# Pro catalog: hardware and power (part 1)
$T = 'hardware'

Add-TfxPro -Id 'hw-temps' -Cat $T -Refs '3,134' -En 'Temperatures and thermal throttling now' -He 'טמפרטורות והאטה תרמית עכשיו' -Run {
    Get-CimInstance -Namespace root\wmi MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue | ForEach-Object { [PSCustomObject]@{ Sensor = $_.InstanceName; Celsius = [math]::Round($_.CurrentTemperature / 10 - 273.15, 1); CriticalC = [math]::Round($_.CriticalTripPoint / 10 - 273.15) } }
    Get-CimInstance Win32_PerfFormattedData_Counters_ThermalZoneInformation -ErrorAction SilentlyContinue | Select-Object Name, @{ n = 'Celsius'; e = { $_.HighPrecisionTemperature / 10 - 273.15 } }, PercentPassiveLimit, ThrottleReasons
    foreach ($d in Get-PhysicalDisk) { $c = $d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue; if ($c.Temperature) { [PSCustomObject]@{ Sensor = "Disk $($d.FriendlyName)"; Celsius = $c.Temperature } } }
    $f = Get-Counter '\Processor Information(_Total)\% of Maximum Frequency', '\Processor Information(_Total)\% Performance Limit' -SampleInterval 1 -MaxSamples 3 -ErrorAction SilentlyContinue
    if ($f) { $f.CounterSamples | Group-Object Path | ForEach-Object { "$(($_.Name -split '\\')[-1]): $([math]::Round(($_.Group.CookedValue | Measure-Object -Average).Average))%" } }
    'Thermal / throttling events:'; Get-TfxEvents -Log System -Provider 'Microsoft-Windows-Kernel-Processor-Power' -Ids 37, 86 -Days 14 -Max 8
    'GPU temperature: open Task Manager > Performance > GPU, or HWiNFO from the Toolbox (Windows has no generic GPU sensor API).'
}

Add-TfxPro -Id 'hw-thermal-test' -Cat $T -Refs '287,32,264' -En '60 s CPU load test: idle, peak and cool-down temperature' -He 'בדיקת עומס 60 שניות: טמפרטורה במנוחה, בשיא ובקירור' -Run {
    $temp = { $z = Get-CimInstance -Namespace root\wmi MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue | Select-Object -First 1; if ($z) { [math]::Round($z.CurrentTemperature / 10 - 273.15, 1) } else { $null } }
    $freq = { [math]::Round((Get-Counter '\Processor Information(_Total)\% of Maximum Frequency' -ErrorAction SilentlyContinue).CounterSamples[0].CookedValue) }
    $rows = [System.Collections.Generic.List[object]]::new()
    $rows.Add([PSCustomObject]@{ Phase = 'idle'; Sec = 0; TempC = & $temp; 'Freq%' = & $freq })
    $pool = [runspacefactory]::CreateRunspacePool(1, [Environment]::ProcessorCount); $pool.Open()
    $jobs = 1..[Environment]::ProcessorCount | ForEach-Object { $ps = [powershell]::Create(); $ps.RunspacePool = $pool; [void]$ps.AddScript({ $e = (Get-Date).AddSeconds(60); $x = 1.0; while ((Get-Date) -lt $e) { for ($i = 0; $i -lt 200000; $i++) { $x = [math]::Sqrt($x + $i) } } }); @{ PS = $ps; H = $ps.BeginInvoke() } }
    for ($s = 10; $s -le 60; $s += 10) { Start-Sleep 10; $rows.Add([PSCustomObject]@{ Phase = 'load'; Sec = $s; TempC = & $temp; 'Freq%' = & $freq }) }
    foreach ($j in $jobs) { try { $j.PS.EndInvoke($j.H) } catch { }; $j.PS.Dispose() }; $pool.Close()
    Start-Sleep 30; $rows.Add([PSCustomObject]@{ Phase = 'cool-down'; Sec = 90; TempC = & $temp; 'Freq%' = & $freq })
    $rows
    $peak = ($rows | Where-Object Phase -eq 'load' | Measure-Object TempC -Maximum).Maximum; $minF = ($rows | Where-Object Phase -eq 'load' | Measure-Object 'Freq%' -Minimum).Minimum
    if ($null -eq $peak) { 'This PC exposes no ACPI temperature: watch the frequency column (falling under load = throttling).' }
    "Verdict: $(if ($peak -ge 95 -or $minF -lt 60) { 'THROTTLING / too hot - clean the cooler, replace thermal paste' } elseif ($peak -ge 85) { 'Warm - acceptable for a laptop under full load' } else { 'Cooling OK' })"
}

Add-TfxPro -Id 'hw-bench' -Cat $T -Refs '152' -En '15 s micro-benchmark (CPU single/multi, RAM, disk 4K)' -He 'בנצ''מרק קצר של 15 שניות (מעבד, זיכרון, דיסק 4K)' -Run {
    $one = { $sw = [Diagnostics.Stopwatch]::StartNew(); $n = 0; $x = 1.0; while ($sw.ElapsedMilliseconds -lt 3000) { for ($i = 0; $i -lt 10000; $i++) { $x = [math]::Sqrt($x * 1.000001 + $i) }; $n++ }; $n }
    $single = & $one
    $pool = [runspacefactory]::CreateRunspacePool(1, [Environment]::ProcessorCount); $pool.Open()
    $jobs = 1..[Environment]::ProcessorCount | ForEach-Object { $ps = [powershell]::Create(); $ps.RunspacePool = $pool; [void]$ps.AddScript($one); @{ PS = $ps; H = $ps.BeginInvoke() } }
    $multi = ($jobs | ForEach-Object { $_.PS.EndInvoke($_.H); $_.PS.Dispose() } | Measure-Object -Sum).Sum; $pool.Close()
    $buf = [byte[]]::new(256MB); $dst = [byte[]]::new(256MB); $sw = [Diagnostics.Stopwatch]::StartNew(); for ($i = 0; $i -lt 8; $i++) { [Buffer]::BlockCopy($buf, 0, $dst, 0, $buf.Length) }; $ram = [math]::Round(8 * 256 / 1024 / $sw.Elapsed.TotalSeconds, 1)
    $f = Join-Path $env:TEMP 'tfx-bench.bin'; $fs = [IO.FileStream]::new($f, 'Create', 'ReadWrite', 'None', 4096, [IO.FileOptions]'WriteThrough, RandomAccess')
    $fs.SetLength(256MB); $blk = [byte[]]::new(4096); (New-Object Random).NextBytes($blk); $rnd = New-Object Random; $ops = 0; $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt 3000) { $fs.Position = [long]$rnd.Next(0, 65535) * 4096; $fs.Write($blk, 0, 4096); $ops++ }
    $fs.Close(); Remove-Item $f -ErrorAction SilentlyContinue
    [PSCustomObject]@{ CpuSingle = $single; CpuMulti = $multi; Threads = [Environment]::ProcessorCount; 'RAM copy GB/s' = $ram; 'Disk 4K write IOPS' = [math]::Round($ops / 3) }
    'Save these numbers before and after a repair (thermal paste, XMP, SSD) to compare.'
}

Add-TfxPro -Id 'hw-battery' -Cat $T -Refs '193,306,391,430,148' -En 'Battery health, wear, cycles, charge rate and trend' -He 'בריאות סוללה: בלאי, מחזורים, קצב טעינה ומגמה' -Run {
    $s = Get-CimInstance -Namespace root\wmi BatteryStaticData -ErrorAction SilentlyContinue | Select-Object -First 1
    $f = Get-CimInstance -Namespace root\wmi BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1
    $c = Get-CimInstance -Namespace root\wmi BatteryCycleCount -ErrorAction SilentlyContinue | Select-Object -First 1
    $st = Get-CimInstance -Namespace root\wmi BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $s) { 'No battery (desktop). UPS units show under hw-ups.'; return }
    $health = if ($s.DesignedCapacity) { [math]::Round(100 * $f.FullChargedCapacity / $s.DesignedCapacity, 1) } else { $null }
    [PSCustomObject]@{ Model = $s.DeviceName; DesignmWh = $s.DesignedCapacity; FullmWh = $f.FullChargedCapacity; 'Health%' = $health; Cycles = $c.CycleCount; OnAC = $st.PowerOnline; Charging = $st.Charging; 'RateW' = [math]::Round(($st.ChargeRate - $st.DischargeRate) / 1000, 1); Voltage = $st.Voltage }
    if ($st.PowerOnline -and $st.Charging -and $st.ChargeRate -gt 0 -and $st.ChargeRate -lt 15000) { 'Charging under 15 W: weak USB-C charger or cable.' }
    $tf = Join-Path (Get-TfxStateDir) 'battery-trend.csv'
    if (-not (Test-Path $tf)) { 'Date,Serial,Health,Cycles' | Set-Content $tf }
    Add-Content $tf "$(Get-Date -Format yyyy-MM-dd),$($s.SerialNumber),$health,$($c.CycleCount)"
    'History on this PC:'; Import-Csv $tf | Where-Object Serial -eq "$($s.SerialNumber)" | Select-Object -Last 8
    $r = Join-Path (Get-TfxReportDir) 'battery-report.html'; Invoke-TfxNative powercfg "/batteryreport /output `"$r`"" | Out-Null; "Full report: $r"
}

Add-TfxPro -Id 'hw-sleep' -Cat $T -Refs '46,430,173' -En 'Sleep / battery drain detective (requests, wake timers, last wake)' -He 'בלש שינה וריקון סוללה (בקשות, טיימרים, השכמה אחרונה)' -Run {
    'What blocks sleep now:'; Invoke-TfxNative powercfg '/requests'
    'Wake timers:'; Invoke-TfxNative powercfg '/waketimers'
    'Last wake source:'; Invoke-TfxNative powercfg '/lastwake'
    'Devices allowed to wake:'; Invoke-TfxNative powercfg '/devicequery wake_armed'
    "Modern Standby (S0): $(if ((Invoke-TfxNative powercfg '/a') -match 'Standby \(S0 Low Power Idle\)') { 'yes' } else { 'no' })"
    $r = Join-Path (Get-TfxReportDir) 'sleepstudy.html'; Invoke-TfxNative powercfg "/sleepstudy /output `"$r`" /duration 3" | Out-Null; if (Test-Path $r) { "Sleep study: $r (top drainers per session)" }
}
Add-TfxPro -Id 'hw-wake-off' -Cat $T -Mode change -Refs '46,173' -Params @('DeviceName') -En 'Stop a device from waking the PC' -He 'מניעת השכמת המחשב על ידי התקן' -Plan 'powercfg /devicedisablewake "<DeviceName>" (exact name from hw-sleep)' -Run { param($a); Invoke-TfxNative powercfg "/devicedisablewake `"$($a.DeviceName)`"" }
Add-TfxPro -Id 'hw-waketimers-off' -Cat $T -Mode change -Refs '173,46' -En 'Disable wake timers and maintenance wake-up' -He 'כיבוי טיימרי השכמה והשכמה לתחזוקה' -Plan "powercfg: Allow wake timers = Disabled (AC and DC) on the active plan`r`nHKLM Schedule\Maintenance WakeUp = 0" -Run {
    Invoke-TfxNative powercfg '/setacvalueindex scheme_current sub_sleep bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d 0'
    Invoke-TfxNative powercfg '/setdcvalueindex scheme_current sub_sleep bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d 0'
    Invoke-TfxNative powercfg '/setactive scheme_current'
    New-Item 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance' -Force | Out-Null; Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance' WakeUp 0 -Type DWord
    'Wake timers off.'
}

Add-TfxPro -Id 'hw-energy' -Cat $T -Refs '306' -En 'Energy efficiency report summary (10 s)' -He 'סיכום דוח יעילות אנרגיה (10 שניות)' -Run {
    $r = Join-Path (Get-TfxReportDir) 'energy-report.html'; Invoke-TfxNative powercfg "/energy /duration 10 /output `"$r`"" 60 | Select-Object -Last 3
    if (Test-Path $r) { $h = Get-Content $r -Raw; ([regex]::Matches($h, "<span class=`"err`">([^<]+)</span>") | Select-Object -First 5 | ForEach-Object { "ERROR: $($_.Groups[1].Value)" }); ([regex]::Matches($h, "<span class=`"warn`">([^<]+)</span>") | Select-Object -First 5 | ForEach-Object { "WARN: $($_.Groups[1].Value)" }); "Full report: $r" }
}

Add-TfxPro -Id 'hw-usb-tree' -Cat $T -Refs '68,136' -En 'USB devices, controllers and slow (USB 2) links' -He 'התקני USB, בקרים וחיבורים איטיים (USB 2)' -Run {
    Get-PnpDevice -Class USB -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'Host Controller|Root Hub|USB4|Thunderbolt' } | Select-Object FriendlyName, Status
    foreach ($d in Get-Disk | Where-Object BusType -eq 'USB') {
        $pnp = Get-PnpDevice -PresentOnly | Where-Object { $_.Class -eq 'DiskDrive' -and $_.FriendlyName -eq $d.FriendlyName } | Select-Object -First 1
        $spd = 'unknown'; $id = $pnp.InstanceId
        for ($i = 0; $i -lt 4 -and $id; $i++) { $id = try { (Get-PnpDeviceProperty -InstanceId $id -KeyName DEVPKEY_Device_Parent -ErrorAction Stop).Data } catch { $null }; $n = (Get-PnpDevice -InstanceId $id -ErrorAction SilentlyContinue).FriendlyName; if ($n -match 'USB 3|SuperSpeed|xHCI|eXtensible|3\.\d') { $spd = 'USB 3.x'; break } elseif ($n -match 'USB 2|Enhanced|EHCI') { $spd = 'USB 2.0 (slow!)'; break } }
        $v = $d | Get-Partition -ErrorAction SilentlyContinue | Where-Object DriveLetter | Get-Volume
        [PSCustomObject]@{ Disk = $d.FriendlyName; SizeGB = [math]::Round($d.Size / 1GB); Link = $spd; Letters = ($v.DriveLetter -join ','); FreeGB = [math]::Round(($v | Measure-Object SizeRemaining -Sum).Sum / 1GB, 1) }
    }
    $self = $PSScriptRoot.Substring(0, 2)
    $sd = Get-Partition -DriveLetter $self[0] -ErrorAction SilentlyContinue | Get-Disk
    if ($sd.BusType -eq 'USB') { "TechFlex runs from USB $self (free $([math]::Round((Get-Volume -DriveLetter $self[0]).SizeRemaining / 1GB, 1)) GB) - keep 10 GB free for ISO downloads." }
    'USB errors (Code 43 / descriptor failures):'; Get-PnpDevice -PresentOnly | Where-Object { $_.Status -eq 'Error' -and $_.InstanceId -like 'USB*' } | Select-Object FriendlyName, Problem, InstanceId
}
Add-TfxPro -Id 'hw-usb-reset' -Cat $T -Mode change -Refs '68,448' -En 'Reset failed USB devices and root hubs (no reboot)' -He 'איפוס התקני USB תקועים ו-Root Hubs (בלי אתחול)' -Plan 'Disable-PnpDevice / Enable-PnpDevice on USB devices in Error state and their root hubs (keyboard/mouse may blink off for a second)' -Run {
    foreach ($d in Get-PnpDevice -PresentOnly | Where-Object { $_.Status -eq 'Error' -and $_.InstanceId -like 'USB*' }) { Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction SilentlyContinue; Start-Sleep 1; Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction SilentlyContinue; "$($d.FriendlyName) reset" }
    Invoke-TfxNative pnputil '/scan-devices'
}

Add-TfxPro -Id 'hw-ghost' -Cat $T -Refs '153,448' -En 'Ghost devices (disconnected NICs, COM ports, monitors, audio)' -He 'התקני רפאים (כרטיסי רשת, ‏COM, מסכים ושמע מנותקים)' -Run {
    $g = Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { -not $_.Present -and $_.Class -in 'Net', 'Ports', 'Monitor', 'AudioEndpoint', 'MEDIA', 'USB', 'HIDClass', 'DiskDrive', 'Printer', 'Bluetooth', 'Image', 'Camera', 'WPD' }
    "Ghost devices: $(@($g).Count)"; $g | Group-Object Class | Select-Object Count, Name; $g | Select-Object -First 40 Class, FriendlyName
}
Add-TfxPro -Id 'hw-ghost-remove' -Cat $T -Mode change -Refs '153,448' -Params @('Class') -En 'Remove ghost devices of a class (Net, Ports, Monitor...)' -He 'הסרת התקני רפאים מסוג מסוים' -Plan 'pnputil /remove-device <InstanceId> for every non-present device of <Class> (empty = Net, Ports, Monitor, AudioEndpoint)' -Run {
    param($a)
    $cls = if ($a.Class) { @($a.Class) } else { @('Net', 'Ports', 'Monitor', 'AudioEndpoint') }
    $n = 0; foreach ($d in Get-PnpDevice | Where-Object { -not $_.Present -and $_.Class -in $cls }) { Invoke-TfxNative pnputil "/remove-device `"$($d.InstanceId)`"" | Out-Null; $n++ }
    "Removed $n ghost device(s)."
}

Add-TfxPro -Id 'hw-pnp-errors' -Cat $T -Refs '379,51' -En 'Device Manager errors decoded (Code 10, 28, 43, 52...)' -He 'שגיאות מנהל ההתקנים בהסבר (קוד 10, 28, 43, 52...)' -Run {
    $codes = @{ 1 = 'Not configured'; 3 = 'Driver corrupt / low memory'; 10 = 'Cannot start (driver failed)'; 12 = 'Not enough free resources'; 14 = 'Restart needed'; 18 = 'Reinstall drivers'; 19 = 'Registry config damaged'; 21 = 'Being removed'; 22 = 'Disabled'; 24 = 'Not present / failed'; 28 = 'No driver installed'; 29 = 'Disabled in firmware'; 31 = 'Not working (driver load)'; 32 = 'Service disabled'; 37 = 'Driver failed init'; 39 = 'Driver corrupt or missing'; 41 = 'Hardware missing'; 43 = 'Windows stopped it (hardware/firmware reported a problem)'; 45 = 'Not connected'; 48 = 'Blocked driver'; 52 = 'Unsigned driver blocked'; 54 = 'Failed, resetting' }
    Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -ne 0 } | ForEach-Object { [PSCustomObject]@{ Device = $_.Name; Code = $_.ConfigManagerErrorCode; Meaning = $codes[[int]$_.ConfigManagerErrorCode]; InstanceId = $_.PNPDeviceID } }
}
Add-TfxPro -Id 'hw-pnp-bounce' -Cat $T -Mode change -Refs '379' -Params @('InstanceId') -En 'Disable and re-enable one device' -He 'כיבוי והפעלה מחדש של התקן' -Plan 'Disable-PnpDevice <InstanceId>; Enable-PnpDevice <InstanceId>' -Run { param($a); Disable-PnpDevice -InstanceId $a.InstanceId -Confirm:$false; Start-Sleep 2; Enable-PnpDevice -InstanceId $a.InstanceId -Confirm:$false; (Get-PnpDevice -InstanceId $a.InstanceId | Select-Object FriendlyName, Status) }

Add-TfxPro -Id 'hw-gaming' -Cat $T -Refs '57,192' -En 'Gaming sanity: RAM speed (XMP), refresh rate, HAGS, Game Mode' -He 'בדיקת גיימינג: מהירות זיכרון (XMP), קצב רענון, HAGS' -Run {
    Get-CimInstance Win32_PhysicalMemory | Select-Object BankLabel, Manufacturer, @{ n = 'GB'; e = { $_.Capacity / 1GB } }, @{ n = 'RatedMHz'; e = { $_.Speed } }, @{ n = 'RunningMHz'; e = { $_.ConfiguredClockSpeed } }, @{ n = 'Note'; e = { if ($_.ConfiguredClockSpeed -and $_.ConfiguredClockSpeed -lt $_.Speed) { 'below rated' } elseif ($_.Speed -in 2133, 2400, 4800) { 'JEDEC base speed - enable XMP/EXPO in BIOS?' } else { '' } } }
    Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, CurrentHorizontalResolution, CurrentVerticalResolution, CurrentRefreshRate, MaxRefreshRate, @{ n = 'Note'; e = { if ($_.MaxRefreshRate -gt 75 -and $_.CurrentRefreshRate -le 60) { 'Monitor can do more - set Hz in Display settings' } } }
    Get-TfxRegReport @(@{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode'; Note = '2 = HAGS on' }, @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Note = 'Game Mode' }, @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name = 'SystemResponsiveness'; Note = 'MMCSS (20 default)' }, @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'; Name = 'OverlayTestMode'; Note = '5 = MPO off' })
    'Resizable BAR: check GPU control panel (NVIDIA System Information / AMD Software) - Windows does not expose it.'
}

Add-TfxPro -Id 'hw-display' -Cat $T -Refs '51,73,192,361,426' -En 'Display lab: monitors (EDID), MPO, TDR, HAGS, DPI' -He 'מעבדת תצוגה: מסכים (EDID), ‏MPO, ‏TDR, ‏HAGS, ‏DPI' -Run {
    $dec = { param($a) -join ($a | Where-Object { $_ -gt 0 } | ForEach-Object { [char]$_ }) }
    Get-CimInstance -Namespace root\wmi WmiMonitorID -ErrorAction SilentlyContinue | ForEach-Object { [PSCustomObject]@{ Monitor = & $dec $_.UserFriendlyName; Maker = & $dec $_.ManufacturerName; Serial = & $dec $_.SerialNumberID; Year = $_.YearOfManufacture } }
    Get-CimInstance -Namespace root\wmi WmiMonitorConnectionParams -ErrorAction SilentlyContinue | Select-Object InstanceName, @{ n = 'Connection'; e = { @{ 0 = 'VGA'; 4 = 'DVI'; 5 = 'HDMI'; 10 = 'DisplayPort'; 11 = 'DisplayPort embedded'; 2147483648 = 'Internal' }[[long]$_.VideoOutputTechnology] } }
    Get-TfxRegReport @(@{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'; Name = 'OverlayTestMode'; Note = '5 = MPO disabled (fixes flicker/black screens)' }, @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'TdrDelay'; Note = 'default 2 s; 8-10 helps 0x116' }, @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name = 'HwSchMode' })
    'GPU resets (TDR, event 4101) and display crashes:'; Get-TfxEvents -Log System -Ids 4101 -Days 30 -Max 10
    Get-TfxEvents -Log System -Provider 'Microsoft-Windows-WER-SystemErrorReporting' -Days 30 -Max 5
}
Add-TfxPro -Id 'hw-mpo-off' -Cat $T -Mode change -Refs '51,192' -En 'Disable MPO (flicker / black screen fix)' -He 'כיבוי MPO (תיקון הבהובים ומסך שחור)' -Plan 'HKLM\SOFTWARE\Microsoft\Windows\Dwm OverlayTestMode = 5 (reboot). Undo: hw-mpo-on' -Run { Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' OverlayTestMode 5 -Type DWord; 'Reboot to apply.' }
Add-TfxPro -Id 'hw-mpo-on' -Cat $T -Mode change -Refs '51,192' -En 'Re-enable MPO' -He 'הפעלה מחדש של MPO' -Plan 'Remove OverlayTestMode' -Run { Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' OverlayTestMode -ErrorAction SilentlyContinue; 'Reboot to apply.' }
Add-TfxPro -Id 'hw-tdr' -Cat $T -Mode change -Refs '51' -Params @('Seconds') -En 'Set GPU timeout (TdrDelay) for 0x116 crashes' -He 'הגדרת זמן המתנה לכרטיס מסך (TdrDelay) לקריסות 0x116' -Plan 'GraphicsDrivers TdrDelay = <Seconds> (default 8), TdrDdiDelay = same' -Run { param($a); $s = if ($a.Seconds) { [int]$a.Seconds } else { 8 }; $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Set-ItemProperty $k TdrDelay $s -Type DWord; Set-ItemProperty $k TdrDdiDelay $s -Type DWord; 'Reboot to apply.' }
Add-TfxPro -Id 'hw-hags' -Cat $T -Mode change -Refs '192' -Params @('OnOff') -En 'Toggle hardware-accelerated GPU scheduling' -He 'הפעלה/כיבוי תזמון GPU בחומרה (HAGS)' -Plan 'GraphicsDrivers HwSchMode = 2 (on) or 1 (off); reboot' -Run { param($a); $v = if ("$($a.OnOff)" -match '^(on|1|true)$') { 2 } else { 1 }; Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' HwSchMode $v -Type DWord; "HwSchMode=$v. Reboot." }
Add-TfxPro -Id 'hw-display-reset' -Cat $T -Mode change -Refs '361,73,301' -En 'Reset stuck monitor layout cache (HDMI/projector not detected)' -He 'איפוס זיכרון סידור מסכים (HDMI/מקרן לא מזוהה)' -Plan "reg export GraphicsDrivers\Configuration and \Connectivity to TechFlex-Reports`r`nDelete both keys (Windows rebuilds them; layouts reset)`r`nReboot" -Run {
    $d = Get-TfxReportDir
    foreach ($k in 'Configuration', 'Connectivity', 'ScaleFactors') { $p = "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\$k"; Invoke-TfxNative reg "export `"$p`" `"$d\display-$k.reg`" /y" | Out-Null; Remove-Item "Registry::$p" -Recurse -Force -ErrorAction SilentlyContinue }
    "Removed (backups in $d). Reboot, then reconnect the screens."
}
Add-TfxPro -Id 'hw-display-backup' -Cat $T -Refs '73' -En 'Back up the multi-monitor layout' -He 'גיבוי סידור המסכים' -Run {
    $d = Join-Path (Get-TfxReportDir) "display-layout-$(Get-Date -Format yyyyMMdd-HHmm)"; New-Item -ItemType Directory $d -Force | Out-Null
    foreach ($k in 'Configuration', 'Connectivity', 'ScaleFactors') { Invoke-TfxNative reg "export `"HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\$k`" `"$d\$k.reg`" /y" | Out-Null }
    Invoke-TfxNative reg "export `"HKCU\Control Panel\Desktop\PerMonitorSettings`" `"$d\PerMonitorSettings.reg`" /y" | Out-Null
    "Saved to $d. Restore: hw-display-restore with this folder."
}
Add-TfxPro -Id 'hw-display-restore' -Cat $T -Mode change -Refs '73' -Params @('Folder') -En 'Restore a saved monitor layout' -He 'שחזור סידור מסכים שמור' -Plan 'reg import every .reg in <Folder>, then reboot' -Run { param($a); Get-ChildItem $a.Folder -Filter *.reg | ForEach-Object { Invoke-TfxNative reg "import `"$($_.FullName)`"" }; 'Reboot to apply.' }
Add-TfxPro -Id 'hw-dpi-app' -Cat $T -Mode change -Refs '73,426' -Params @('ExePath') -En 'Fix a blurry app on 4K / mixed DPI' -He 'תיקון תוכנה מטושטשת במסך 4K' -Plan 'HKCU AppCompatFlags\Layers <ExePath> = "~ GDIDPISCALING DPIUNAWARE" (System Enhanced scaling)' -Run { param($a); $k = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'; New-Item $k -Force | Out-Null; Set-ItemProperty $k -Name $a.ExePath -Value '~ GDIDPISCALING DPIUNAWARE'; 'Restart the app.' }

Add-TfxPro -Id 'hw-ddu-pipeline' -Cat $T -Mode change -Refs '51' -En 'Clean GPU driver reinstall: Safe Mode + DDU' -He 'התקנה נקייה של דרייבר מסך: מצב בטוח ו-DDU' -Plan "Needs DDU (Display Driver Uninstaller) in OfflineApps or Toolbox`r`nbcdedit safeboot minimal + RunOnce '*TechFlexDDU' that runs DDU silently (-silent -cleannvidia/-cleanamd/-cleanintel -restart) and clears safeboot`r`nReboot now - install the new driver after" -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $ddu = Get-ChildItem $root -Recurse -Filter 'Display Driver Uninstaller.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $ddu) { 'DDU not found. Download it in Toolbox or put it in OfflineApps\DDU, then run again.'; return }
    $gpu = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name
    $sw = if ($gpu -match 'NVIDIA') { '-cleannvidia' } elseif ($gpu -match 'AMD|Radeon') { '-cleanamd' } else { '-cleanintel' }
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -Name '*TechFlexDDU' -Value "cmd /c bcdedit /deletevalue {current} safeboot & `"$($ddu.FullName)`" -silent $sw -restart"
    Invoke-TfxNative bcdedit '/set {current} safeboot minimal'
    Invoke-TfxNative shutdown '/r /t 15 /c "TechFlex: Safe Mode for DDU"'
    "Restarting in 15 s. DDU cleans $gpu and restarts normally."
}

Add-TfxPro -Id 'hw-whea' -Cat $T -Refs '255,347,458' -En 'Hardware errors (WHEA: RAM, CPU cache, PCIe)' -He 'שגיאות חומרה (WHEA: זיכרון, מטמון מעבד, PCIe)' -Run {
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = (Get-Date).AddDays(-60) } -MaxEvents 200 -ErrorAction SilentlyContinue
    "WHEA events (60 days): $(@($ev).Count)"
    $ev | Group-Object Id | ForEach-Object { [PSCustomObject]@{ Id = $_.Name; Count = $_.Count; Meaning = @{ '17' = 'Corrected PCIe error (often a bad slot/riser/ASPM)'; '18' = 'FATAL machine check (CPU/RAM/overclock)'; '19' = 'Corrected machine check (cache/memory)'; '47' = 'Corrected memory error (RAM)'; '1' = 'Fatal hardware error' }[$_.Name]; Last = ($_.Group | Select-Object -First 1).TimeCreated } }
    'Memory diagnostic results:'; Get-TfxEvents -Log System -Provider 'Microsoft-Windows-MemoryDiagnostics-Results' -Days 365 -Max 3
    Get-CimInstance Win32_PhysicalMemoryArray | Select-Object @{ n = 'ECC'; e = { @{ 3 = 'None'; 4 = 'Parity'; 5 = 'Single-bit ECC'; 6 = 'Multi-bit ECC' }[[int]$_.MemoryErrorCorrection] } }, MaxCapacity
}
Add-TfxPro -Id 'hw-memtest' -Cat $T -Mode change -Refs '255,458' -En 'Schedule Windows Memory Diagnostic at next restart' -He 'תזמון בדיקת זיכרון של Windows באתחול הבא' -Plan 'Launch mdsched.exe (choose "check at next restart")' -Run { Start-Process mdsched.exe; 'Choose when to restart. Results appear in hw-whea.' }

Add-TfxPro -Id 'hw-rma' -Cat $T -Refs '347' -En 'Warranty / RMA evidence report' -He 'דוח ראיות לאחריות / RMA' -Run {
    $cs = Get-CimInstance Win32_ComputerSystem; $bios = Get-CimInstance Win32_BIOS; $bb = Get-CimInstance Win32_BaseBoard
    $sec = [ordered]@{
        'System' = "$($cs.Manufacturer) $($cs.Model) | Serial $($bios.SerialNumber) | BIOS $($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate)) | Board $($bb.Manufacturer) $($bb.Product) $($bb.SerialNumber)"
        'Disks' = (Get-PhysicalDisk | ForEach-Object { $c = $_ | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue; "$($_.FriendlyName) SN $($_.SerialNumber) health $($_.HealthStatus) wear $($c.Wear)% readErr $($c.ReadErrorsUncorrected) hours $($c.PowerOnHours)" }) -join '<br>'
        'Memory' = (Get-CimInstance Win32_PhysicalMemory | ForEach-Object { "$($_.BankLabel) $($_.Manufacturer) $($_.PartNumber) SN $($_.SerialNumber) $($_.Capacity / 1GB) GB" }) -join '<br>'
        'WHEA errors' = (Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger' } -MaxEvents 20 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.TimeCreated) id $($_.Id): $(($_.Message -split "`n")[0])" }) -join '<br>'
        'Crashes' = (Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1001, 41 } -MaxEvents 15 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.TimeCreated) id $($_.Id): $(($_.Message -split "`n")[0])" }) -join '<br>'
        'Thermal' = (Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 86, 125 } -MaxEvents 10 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.TimeCreated): $(($_.Message -split "`n")[0])" }) -join '<br>'
        'Device errors' = (Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode | ForEach-Object { "$($_.Name) code $($_.ConfigManagerErrorCode)" }) -join '<br>'
    }
    $html = "<html><meta charset='utf-8'><body style='font-family:Segoe UI'><h2>Hardware fault evidence</h2><p>$(Get-Date)</p>" + (($sec.GetEnumerator() | ForEach-Object { "<h3>$($_.Key)</h3><p>$(if ($_.Value) { $_.Value } else { 'none' })</p>" }) -join '') + '</body></html>'
    $f = Join-Path (Get-TfxReportDir) "RMA-$($bios.SerialNumber -replace '\W', '')-$(Get-Date -Format yyyyMMdd).html"; Set-Content $f $html -Encoding UTF8; "Report: $f"
}

Add-TfxPro -Id 'hw-cmos' -Cat $T -Refs '298,91' -En 'Dying CMOS battery check (clock resets)' -He 'בדיקת סוללת CMOS חלשה (איפוס שעון)' -Run {
    $bios = Get-CimInstance Win32_BIOS
    "BIOS date: $($bios.ReleaseDate)"
    $jumps = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-General'; Id = 1; StartTime = (Get-Date).AddDays(-60) } -MaxEvents 100 -ErrorAction SilentlyContinue | ForEach-Object { $x = [xml]$_.ToXml(); $n = [datetime]($x.Event.EventData.Data | Where-Object Name -eq 'NewTime').'#text'; $o = [datetime]($x.Event.EventData.Data | Where-Object Name -eq 'OldTime').'#text'; if (($n - $o).TotalHours -gt 1) { [PSCustomObject]@{ When = $_.TimeCreated; ClockWasBehindHours = [math]::Round(($n - $o).TotalHours, 1) } } }
    $jumps | Select-Object -First 10
    if (@($jumps).Count -ge 2) { 'Clock was far behind several times after power-off: replace the CR2032 battery.' } else { 'No sign of clock resets.' }
}

Add-TfxPro -Id 'hw-ups' -Cat $T -Refs '320' -En 'UPS (USB) status and shutdown settings' -He 'מצב אל-פסק (USB) והגדרות כיבוי' -Run {
    Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object Name, DeviceID, EstimatedChargeRemaining, EstimatedRunTime, BatteryStatus
    Get-PnpDevice -PresentOnly | Where-Object { $_.FriendlyName -match 'UPS|APC|Eaton|CyberPower|Battery' } | Select-Object FriendlyName, Status
    'Critical battery action / level:'
    (Invoke-TfxNative powercfg '/query scheme_current sub_battery') -split "`r?`n" | Where-Object { $_ -match 'Critical|Current AC|Current DC' } | Select-Object -First 12
}

Add-TfxPro -Id 'hw-touch-off' -Cat $T -Mode change -Refs '310' -En 'Disable touch screen (cracked screen ghost touches)' -He 'כיבוי מסך מגע (מגעי רפאים במסך סדוק)' -Plan 'Disable-PnpDevice on every "HID-compliant touch screen" (touchpad and mouse stay on). Undo: hw-touch-on' -Run { Get-PnpDevice -PresentOnly | Where-Object FriendlyName -match 'touch screen|מסך מגע' | ForEach-Object { Disable-PnpDevice -InstanceId $_.InstanceId -Confirm:$false; "Disabled $($_.FriendlyName)" } }
Add-TfxPro -Id 'hw-touch-on' -Cat $T -Mode change -Refs '310' -En 'Re-enable touch screen' -He 'הפעלה מחדש של מסך המגע' -Plan 'Enable-PnpDevice on touch screen devices' -Run { Get-PnpDevice | Where-Object FriendlyName -match 'touch screen|מסך מגע' | ForEach-Object { Enable-PnpDevice -InstanceId $_.InstanceId -Confirm:$false; "Enabled $($_.FriendlyName)" } }
Add-TfxPro -Id 'hw-touchpad' -Cat $T -Refs '162' -En 'Touchpad / touchscreen / pen (I2C HID) check' -He 'בדיקת משטח מגע, מסך מגע ועט (I2C HID)' -Run {
    Get-PnpDevice -Class HIDClass, Mouse -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'I2C|touch|pen|precision|ELAN|Synaptics|ALPS|Goodix|Wacom' } | Select-Object FriendlyName, Status, Problem
    Get-PnpDevice -PresentOnly | Where-Object { $_.Status -eq 'Error' -and $_.FriendlyName -match 'I2C|Serial IO|GPIO' } | Select-Object FriendlyName, Problem
    "Precision touchpad: $(if (Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PrecisionTouchPad') { 'yes' } else { 'no' })"
    Get-Service hidserv | Select-Object Name, Status, StartType
    'I2C/GPIO errors after a clean install = install the chipset "Serial IO" driver from the laptop maker.'
}

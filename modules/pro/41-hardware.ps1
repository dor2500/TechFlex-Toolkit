# Pro catalog: hardware and power (part 2)
$T = 'hardware'

Add-TfxPro -Id 'hw-audio' -Cat $T -Refs '191,200,53,428' -En 'Audio and Bluetooth headset doctor (HFP vs A2DP, endpoints, enhancements)' -He 'רופא שמע ואוזניות Bluetooth ‏(HFP מול A2DP, התקנים, שיפורים)' -Run {
    Get-Service Audiosrv, AudioEndpointBuilder, bthserv, BthAvctpSvc -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-PnpDevice -Class AudioEndpoint -PresentOnly -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status
    $hf = Get-PnpDevice -Class AudioEndpoint -PresentOnly -ErrorAction SilentlyContinue | Where-Object FriendlyName -match 'Hands-Free|Headset|AG Audio'
    if ($hf) { 'Hands-Free (HFP) endpoints exist: when an app opens the headset mic, music drops to phone quality. Use a separate mic, or disable the Hands-Free endpoint (hw-hfp-off).' }
    Get-PnpDevice -Class Bluetooth -PresentOnly -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status, Problem
    'Bluetooth errors:'; Get-TfxEvents -Log System -Provider 'BTHUSB', 'BTHPORT' -Days 7 -Max 8
}
Add-TfxPro -Id 'hw-hfp-off' -Cat $T -Mode change -Refs '191' -En 'Disable Bluetooth Hands-Free endpoints (keep stereo quality)' -He 'כיבוי מצב Hands-Free ב-Bluetooth (שמירה על איכות סטריאו)' -Plan 'Disable-PnpDevice on AudioEndpoint devices named Hands-Free / Headset (Bluetooth). The headset mic stops working. Undo: hw-hfp-on' -Run { Get-PnpDevice -Class AudioEndpoint -PresentOnly | Where-Object FriendlyName -match 'Hands-Free|Headset' | ForEach-Object { Disable-PnpDevice -InstanceId $_.InstanceId -Confirm:$false; "Disabled $($_.FriendlyName)" } }
Add-TfxPro -Id 'hw-hfp-on' -Cat $T -Mode change -Refs '191' -En 'Re-enable Bluetooth Hands-Free endpoints' -He 'הפעלה מחדש של Hands-Free ב-Bluetooth' -Plan 'Enable-PnpDevice on Hands-Free / Headset endpoints' -Run { Get-PnpDevice -Class AudioEndpoint | Where-Object FriendlyName -match 'Hands-Free|Headset' | ForEach-Object { Enable-PnpDevice -InstanceId $_.InstanceId -Confirm:$false; "Enabled $($_.FriendlyName)" } }
Add-TfxPro -Id 'hw-audio-reset' -Cat $T -Mode change -Refs '200,428' -En 'Restart the audio stack' -He 'הפעלה מחדש של מערכת השמע' -Plan 'Restart-Service AudioEndpointBuilder (and Audiosrv with it)' -Run { Restart-Service AudioEndpointBuilder -Force; Start-Service Audiosrv; 'Audio restarted.' }
Add-TfxPro -Id 'hw-bt-reset' -Cat $T -Mode change -Refs '191,53' -En 'Reset Bluetooth stack (service + radio)' -He 'איפוס Bluetooth (שירות ורדיו)' -Plan 'Restart bthserv; Disable/Enable the Bluetooth radio device' -Run {
    Restart-Service bthserv -Force -ErrorAction SilentlyContinue
    Get-PnpDevice -Class Bluetooth -PresentOnly | Where-Object FriendlyName -match 'Radio|Adapter|Wireless Bluetooth|Intel|Realtek|MediaTek|Qualcomm' | Select-Object -First 1 | ForEach-Object { Disable-PnpDevice -InstanceId $_.InstanceId -Confirm:$false; Start-Sleep 2; Enable-PnpDevice -InstanceId $_.InstanceId -Confirm:$false; "Reset $($_.FriendlyName)" }
}

Add-TfxPro -Id 'hw-webcam' -Cat $T -Refs '402,248,459' -En 'Camera / mic privacy: global switches and which apps used them' -He 'פרטיות מצלמה ומיקרופון: מתגים ואילו תוכנות השתמשו' -Run {
    foreach ($c in 'webcam', 'microphone') {
        $k = "HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$c"
        "$c - user: $(Get-TfxRegValue $k 'Value')  machine: $(Get-TfxRegValue ("HKLM:" + $k.Substring(5)) 'Value')"
        foreach ($sub in Get-ChildItem $k -Recurse -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty $_.PSPath).LastUsedTimeStop }) { $p = Get-ItemProperty $sub.PSPath; [PSCustomObject]@{ Device = $c; App = ($sub.PSChildName -replace '#', '\'); Allowed = $p.Value; LastUsed = [DateTime]::FromFileTime($p.LastUsedTimeStop) } }
    }
    Get-PnpDevice -Class Camera, Image -PresentOnly -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status, Problem
}
Add-TfxPro -Id 'hw-camera-allow' -Cat $T -Mode change -Refs '402,248,459' -En 'Allow camera and microphone (desktop apps too)' -He 'מתן גישה למצלמה ולמיקרופון (גם לתוכנות שולחניות)' -Plan 'ConsentStore webcam / microphone Value=Allow (HKCU and HKLM, incl. NonPackaged)' -Run {
    foreach ($c in 'webcam', 'microphone') { foreach ($h in 'HKCU', 'HKLM') { foreach ($k in "${h}:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$c", "${h}:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$c\NonPackaged") { New-Item $k -Force | Out-Null; Set-ItemProperty $k Value 'Allow' } } }
    'Allowed. A physical privacy shutter or Fn key can still block the camera.'
}

Add-TfxPro -Id 'hw-dock' -Cat $T -Refs '301,136' -En 'Dock / USB-C / Thunderbolt check' -He 'בדיקת תחנת עגינה, ‏USB-C ו-Thunderbolt' -Run {
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'Dock|Thunderbolt|USB4|DisplayLink|WD19|WD22|TB16|TB18|UD-|ThinkPad.*Dock|HP.*Dock|Realtek USB GbE|ASIX|USB.*Ethernet' } | Select-Object Class, FriendlyName, Status, Problem
    Get-Service -Name 'DisplayLink*', 'ThunderboltService', 'TbtP2pShortcutService' -ErrorAction SilentlyContinue | Select-Object Name, Status
    'Firmware updates for docks come from the laptop maker tool (Dell Command, Lenovo Vantage, HP Support Assistant) - see hw-oem-tools.'
}

Add-TfxPro -Id 'hw-usb-suspend-off' -Cat $T -Mode change -Refs '157,416' -En 'Disable USB selective suspend + USB power saving (dropouts)' -He 'כיבוי השהיה סלקטיבית ב-USB וחיסכון חשמל (ניתוקים)' -Plan "powercfg USB selective suspend = Disabled (AC and DC) on the active plan`r`nUncheck 'Allow the computer to turn off this device' on USB hubs and controllers" -Run {
    foreach ($m in '/setacvalueindex', '/setdcvalueindex') { Invoke-TfxNative powercfg "$m scheme_current 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0" | Out-Null }
    Invoke-TfxNative powercfg '/setactive scheme_current' | Out-Null
    Get-CimInstance -Namespace root\wmi MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object InstanceName -match 'USB' | ForEach-Object { $_ | Set-CimInstance -Property @{ Enable = $false } -ErrorAction SilentlyContinue }
    'USB power saving off.'
}

Add-TfxPro -Id 'hw-lid' -Cat $T -Mode change -Refs '303,269' -Params @('Action') -En 'Lid close action on AC (nothing / sleep / hibernate / shutdown)' -He 'מה קורה בסגירת מכסה בחשמל (כלום/שינה/תרדמה/כיבוי)' -Plan 'powercfg SUB_BUTTONS LIDACTION on AC = 0 nothing, 1 sleep, 2 hibernate, 3 shutdown (default 0 for docked laptops)' -Run {
    param($a)
    $v = switch -regex ("$($a.Action)") { 'sleep|1' { 1 } 'hiber|2' { 2 } 'shut|3' { 3 } default { 0 } }
    Invoke-TfxNative powercfg "/setacvalueindex scheme_current sub_buttons lidaction $v"; Invoke-TfxNative powercfg '/setactive scheme_current'; "Lid action on AC = $v"
}
Add-TfxPro -Id 'hw-cooling' -Cat $T -Mode change -Refs '287' -Params @('Mode') -En 'Cooling policy and max CPU state (quiet / cool laptop)' -He 'מדיניות קירור ומקסימום מעבד (מחשב שקט וקריר)' -Plan "Mode=quiet: Max processor state 99% (turbo off) + passive cooling`r`nMode=normal: 100% + active cooling" -Run {
    param($a)
    $q = "$($a.Mode)" -match 'quiet|cool'
    foreach ($m in '/setacvalueindex', '/setdcvalueindex') {
        Invoke-TfxNative powercfg "$m scheme_current sub_processor procthrottlemax $(if ($q) { 99 } else { 100 })" | Out-Null
        Invoke-TfxNative powercfg "$m scheme_current sub_processor syscoolpol $(if ($q) { 0 } else { 1 })" | Out-Null
    }
    Invoke-TfxNative powercfg '/setactive scheme_current' | Out-Null; "Cooling mode: $(if ($q) { 'quiet (turbo off)' } else { 'normal' })"
}
Add-TfxPro -Id 'hw-power-plans' -Cat $T -Refs '287,46' -En 'Power plans and active overlay' -He 'תוכניות צריכת חשמל' -Run { Invoke-TfxNative powercfg '/list'; "Overlay (Win11 power mode): $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' 'ActiveOverlayAcPowerScheme')" }
Add-TfxPro -Id 'hw-ultimate-plan' -Cat $T -Mode change -Refs '287' -En 'Add Ultimate Performance plan' -He 'הוספת תוכנית Ultimate Performance' -Plan 'powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 and activate it' -Run { $r = Invoke-TfxNative powercfg '-duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61'; if ($r -match '([0-9a-f\-]{36})') { Invoke-TfxNative powercfg "/setactive $($Matches[1])"; "Active: $($Matches[1])" } else { $r } }

Add-TfxPro -Id 'hw-com' -Cat $T -Refs '186,208' -En 'COM / serial ports and USB-serial adapters' -He 'יציאות COM וממירי USB לטורי' -Run {
    Get-CimInstance Win32_SerialPort -ErrorAction SilentlyContinue | Select-Object DeviceID, Description, PNPDeviceID
    Get-PnpDevice -Class Ports -ErrorAction SilentlyContinue | Select-Object FriendlyName, Present, Status, Problem
    "Reserved COM numbers (ComDB): $(@(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\COM Name Arbiter' 'ComDB').Count) bytes - ghosts keep COM numbers busy (hw-ghost-remove Ports)"
    Get-PnpDevice -Class Ports -PresentOnly | Where-Object FriendlyName -match 'Prolific|PL2303' | ForEach-Object { 'Prolific PL2303 found: fake chips fail with new drivers (Code 10) - use the 3.3.2.105 driver or a FTDI/CH340 adapter.' }
}
Add-TfxPro -Id 'hw-com-renumber' -Cat $T -Mode change -Refs '186' -Params @('InstanceId', 'Port') -En 'Change the COM number of a serial device' -He 'שינוי מספר COM של התקן טורי' -Plan 'Set Device Parameters\PortName = COM<Port> for <InstanceId>, then restart the device' -Run {
    param($a)
    $k = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($a.InstanceId)\Device Parameters"
    Set-ItemProperty $k PortName "COM$($a.Port -replace '\D', '')"
    Disable-PnpDevice -InstanceId $a.InstanceId -Confirm:$false; Enable-PnpDevice -InstanceId $a.InstanceId -Confirm:$false; 'Done.'
}

Add-TfxPro -Id 'hw-bios' -Cat $T -Refs '353,214,198,323' -En 'BIOS / UEFI info: version, mode, Secure Boot, VT-x, age' -He 'מידע BIOS/UEFI: גרסה, מצב, ‏Secure Boot, וירטואליזציה' -Run {
    $b = Get-CimInstance Win32_BIOS; $cs = Get-CimInstance Win32_ComputerSystem; $p = Get-CimInstance Win32_Processor | Select-Object -First 1
    [PSCustomObject]@{ Maker = $cs.Manufacturer; Model = $cs.Model; Serial = $b.SerialNumber; BIOS = $b.SMBIOSBIOSVersion; Date = $b.ReleaseDate; AgeYears = [math]::Round(((Get-Date) - $b.ReleaseDate).TotalDays / 365, 1); Firmware = $env:firmware_type; SecureBoot = try { Confirm-SecureBootUEFI -ErrorAction Stop } catch { 'n/a' }; VTx = $p.VirtualizationFirmwareEnabled; SLAT = $p.SecondLevelAddressTranslationExtensions; HyperVisorPresent = $cs.HypervisorPresent }
    "Firmware type (bcdedit path): $(if ((Invoke-TfxNative bcdedit '/enum {current}') -match 'winload\.efi') { 'UEFI' } else { 'Legacy BIOS' })"
}
Add-TfxPro -Id 'hw-oem-tools' -Cat $T -Refs '198,353,29' -En 'OEM update tools on this PC (Dell / Lenovo / HP)' -He 'כלי עדכון של יצרן המחשב (Dell/Lenovo/HP)' -Run {
    $m = (Get-CimInstance Win32_ComputerSystem).Manufacturer
    "Maker: $m"
    $tools = @{ 'Dell Command Update' = "${env:ProgramFiles}\Dell\CommandUpdate\dcu-cli.exe", "${env:ProgramFiles(x86)}\Dell\CommandUpdate\dcu-cli.exe"; 'Lenovo System Update' = "${env:ProgramFiles(x86)}\Lenovo\System Update\tvsu.exe"; 'Lenovo Vantage' = ''; 'HP Image Assistant' = "${env:ProgramFiles(x86)}\HP\HPIA\HPImageAssistant.exe"; 'HP Support Assistant' = "${env:ProgramFiles(x86)}\Hewlett-Packard\HP Support Framework\HPSF.exe" }
    foreach ($t in $tools.GetEnumerator()) { $found = @($t.Value) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1; [PSCustomObject]@{ Tool = $t.Key; Installed = [bool]$found; Path = $found } }
    'winget ids: Dell.CommandUpdate, Lenovo.SystemUpdate, HP.ImageAssistant (install from the Apps page).'
}
Add-TfxPro -Id 'hw-oem-scan' -Cat $T -Mode change -Refs '198,29' -En 'Run the OEM tool: scan and apply driver/BIOS updates' -He 'הרצת כלי היצרן: סריקה והתקנת עדכוני דרייבר ו-BIOS' -Plan "Dell: dcu-cli /applyUpdates -reboot=disable`r`nLenovo: tvsu /CM -search A -action INSTALL -noreboot`r`nHP: HPImageAssistant /Operation:Analyze /Action:Install /Selection:All /Silent /Noninteractive`r`nBIOS updates included - plug in AC; BitLocker is suspended by the tool." -Run {
    $dell = @("${env:ProgramFiles}\Dell\CommandUpdate\dcu-cli.exe", "${env:ProgramFiles(x86)}\Dell\CommandUpdate\dcu-cli.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($dell) { Invoke-TfxNative $dell '/applyUpdates -reboot=disable' 3600; return }
    $len = "${env:ProgramFiles(x86)}\Lenovo\System Update\tvsu.exe"; if (Test-Path $len) { Invoke-TfxNative $len '/CM -search A -action INSTALL -noreboot -noicons -nolicense' 3600; return }
    $hp = "${env:ProgramFiles(x86)}\HP\HPIA\HPImageAssistant.exe"; if (Test-Path $hp) { Invoke-TfxNative $hp "/Operation:Analyze /Action:Install /Selection:All /Silent /Noninteractive /ReportFolder:`"$(Get-TfxReportDir)\HPIA`"" 3600; return }
    'No OEM tool installed. See hw-oem-tools.'
}
Add-TfxPro -Id 'hw-driver-scan' -Cat $T -Refs '198,379' -En 'Scan motherboard, installed drivers and available Windows Update drivers' -He 'סריקת לוח אם, דרייברים מותקנים ועדכוני דרייברים זמינים' -Run {
    if (-not (Get-Command Invoke-DriverHardwareScan -ErrorAction SilentlyContinue)) { . (Join-Path (Split-Path -Parent $PSScriptRoot) 'drivers.ps1') }
    $scan = Invoke-DriverHardwareScan
    $scan.Rows
}
Add-TfxPro -Id 'hw-driver-autoinstall' -Cat $T -Mode change -Refs '198,379' -En 'Auto-detect motherboard & missing drivers, download and install drivers, BIOS/firmware + vendor software' -He 'זיהוי לוח אם ודרייברים חסרים והתקנה אוטומטית של דרייברים, BIOS/קושחה ותוכנות יצרן' -Plan "1. Scan motherboard, BIOS and installed PnP drivers`r`n2. Create a System Restore Point (DEVICE_DRIVER_INSTALL)`r`n3. Download & install matched WHQL drivers & UEFI firmware from Microsoft Update (Type='Driver')`r`n4. Run/install OEM updater with BIOS/Firmware updates (AC + BitLocker safety check) + SDIO online driverpacks`r`n5. Install matching manufacturer software (Intel DSA, NVIDIA App, ASUS/MSI/Lenovo/HP/Samsung)`r`n6. Re-scan PnP devices and report reboot status" -Run {
    if (-not (Get-Command Invoke-AutoInstallDrivers -ErrorAction SilentlyContinue)) { . (Join-Path (Split-Path -Parent $PSScriptRoot) 'drivers.ps1') }
    $res = Invoke-AutoInstallDrivers -CreateRestorePoint:$true -UseWindowsUpdate:$true -UseOemTool:$true -InstallOemToolIfMissing:$true -IncludeBiosUpdates:$true -InstallVendorSoftware:$true -UseSdioFallback:$true -LogCallback { param($m, $l) "[$l] $m" }
    $res.PostScan.Rows
}
Add-TfxPro -Id 'hw-oem-bios-settings' -Cat $T -Refs '323,292' -En 'Read BIOS settings via OEM WMI (Dell / Lenovo / HP)' -He 'קריאת הגדרות BIOS דרך WMI של היצרן' -Run {
    $l = Get-CimInstance -Namespace root\wmi -ClassName Lenovo_BiosSetting -ErrorAction SilentlyContinue; if ($l) { $l | Where-Object CurrentSetting | Select-Object -ExpandProperty CurrentSetting | Select-Object -First 120; return }
    $h = Get-CimInstance -Namespace root\HP\InstrumentedBIOS -ClassName HP_BIOSEnumeration -ErrorAction SilentlyContinue; if ($h) { $h | Select-Object Name, CurrentValue | Select-Object -First 120; return }
    $d = Get-ChildItem 'DellSmbios:\' -ErrorAction SilentlyContinue; if ($d) { foreach ($c in $d) { Get-ChildItem "DellSmbios:\$($c.Category)" -ErrorAction SilentlyContinue | Select-Object @{ n = 'Category'; e = { $c.Category } }, Attribute, CurrentValue }; return }
    'No OEM BIOS WMI on this model (Dell needs the DellBIOSProvider module).'
}

Add-TfxPro -Id 'hw-snapshot' -Cat $T -Refs '43,251,343' -En 'Hardware snapshot (save) for later diff' -He 'צילום מצב חומרה (שמירה) להשוואה בהמשך' -Run {
    $s = [ordered]@{ Created = (Get-Date).ToString('s'); PC = $env:COMPUTERNAME
        CPU = (Get-CimInstance Win32_Processor).Name; Board = "$((Get-CimInstance Win32_BaseBoard).Manufacturer) $((Get-CimInstance Win32_BaseBoard).Product)"; BIOS = (Get-CimInstance Win32_BIOS).SMBIOSBIOSVersion
        RAM = @(Get-CimInstance Win32_PhysicalMemory | ForEach-Object { "$($_.BankLabel)|$($_.Capacity / 1GB)GB|$($_.Speed)|$($_.PartNumber.Trim())|$($_.SerialNumber)" })
        Disks = @(Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName)|$($_.SerialNumber)|$([math]::Round($_.Size / 1GB))GB" })
        GPU = @(Get-CimInstance Win32_VideoController | ForEach-Object { "$($_.Name)|$($_.DriverVersion)" })
        NIC = @(Get-NetAdapter -Physical | ForEach-Object { "$($_.InterfaceDescription)|$($_.MacAddress)" })
        Battery = (Get-CimInstance -Namespace root\wmi BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1).FullChargedCapacity
    }
    $f = Join-Path (Get-TfxStateDir) "hw-snapshot-$env:COMPUTERNAME.json"; $s | ConvertTo-Json -Depth 3 | Set-Content $f -Encoding UTF8
    Copy-Item $f (Join-Path (Get-TfxReportDir) "hw-snapshot-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd).json") -Force
    "Saved. Next visit: run hw-snapshot-diff to see swapped parts."
}
Add-TfxPro -Id 'hw-snapshot-diff' -Cat $T -Refs '43,251' -Params @('SnapshotFile') -En 'Compare hardware with the saved snapshot (swapped parts)' -He 'השוואת חומרה לצילום שמור (רכיבים שהוחלפו)' -Run {
    param($a)
    $f = if ($a.SnapshotFile) { $a.SnapshotFile } else { Join-Path (Get-TfxStateDir) "hw-snapshot-$env:COMPUTERNAME.json" }
    if (-not (Test-Path $f)) { 'No snapshot yet - run hw-snapshot.'; return }
    $o = Get-Content $f -Raw | ConvertFrom-Json
    $n = @{ CPU = (Get-CimInstance Win32_Processor).Name; BIOS = (Get-CimInstance Win32_BIOS).SMBIOSBIOSVersion; RAM = @(Get-CimInstance Win32_PhysicalMemory | ForEach-Object { "$($_.BankLabel)|$($_.Capacity / 1GB)GB|$($_.Speed)|$($_.PartNumber.Trim())|$($_.SerialNumber)" }); Disks = @(Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName)|$($_.SerialNumber)|$([math]::Round($_.Size / 1GB))GB" }); GPU = @(Get-CimInstance Win32_VideoController | ForEach-Object { "$($_.Name)|$($_.DriverVersion)" }); NIC = @(Get-NetAdapter -Physical | ForEach-Object { "$($_.InterfaceDescription)|$($_.MacAddress)" }) }
    "Snapshot from $($o.Created)"
    foreach ($k in 'CPU', 'BIOS') { if ("$($o.$k)" -ne "$($n[$k])") { [PSCustomObject]@{ Part = $k; Change = 'CHANGED'; Item = "$($o.$k) -> $($n[$k])" } } }
    foreach ($k in 'RAM', 'Disks', 'GPU', 'NIC') { Compare-Object @($o.$k) @($n[$k]) | ForEach-Object { [PSCustomObject]@{ Part = $k; Change = if ($_.SideIndicator -eq '=>') { 'ADDED' } else { 'REMOVED' }; Item = $_.InputObject } } }
}

Add-TfxPro -Id 'hw-sticker' -Cat $T -Refs '300,96,79' -En 'Asset sticker / spec label (HTML, printable, with QR text)' -He 'מדבקת ציוד / מפרט להדפסה (HTML עם טקסט QR)' -Run {
    $cs = Get-CimInstance Win32_ComputerSystem; $b = Get-CimInstance Win32_BIOS
    $ram = [math]::Round($cs.TotalPhysicalMemory / 1GB); $disk = (Get-PhysicalDisk | Select-Object -First 1); $os = Get-CimInstance Win32_OperatingSystem
    $qr = "TFX|$($b.SerialNumber)|$($cs.Model)|$((Get-CimInstance Win32_Processor).Name.Trim())|${ram}GB|$([math]::Round($disk.Size / 1GB))GB|$($os.Caption)"
    $html = "<html><meta charset='utf-8'><body style='font-family:Segoe UI'><div style='border:2px solid #000;width:340px;padding:10px'><b>$($cs.Manufacturer) $($cs.Model)</b><br>S/N: $($b.SerialNumber)<br>CPU: $((Get-CimInstance Win32_Processor).Name.Trim())<br>RAM: $ram GB &nbsp; Disk: $([math]::Round($disk.Size / 1GB)) GB $($disk.MediaType)<br>OS: $($os.Caption)<br>Service date: $(Get-Date -Format yyyy-MM-dd)<br><small>QR text: $qr</small></div></body></html>"
    $f = Join-Path (Get-TfxReportDir) "sticker-$($b.SerialNumber -replace '\W', '').html"; Set-Content $f $html -Encoding UTF8; "Sticker: $f"
    "QR payload: $qr"
}
Add-TfxPro -Id 'hw-spec-cert' -Cat $T -Refs '96,148,195,197' -En 'Spec certificate for sale / pre-purchase check' -He 'תעודת מפרט למכירה / בדיקה לפני קנייה' -Run {
    $cs = Get-CimInstance Win32_ComputerSystem; $b = Get-CimInstance Win32_BIOS; $os = Get-CimInstance Win32_OperatingSystem
    $bat = try { $s = Get-CimInstance -Namespace root\wmi BatteryStaticData -ErrorAction Stop | Select-Object -First 1; $f = Get-CimInstance -Namespace root\wmi BatteryFullChargedCapacity | Select-Object -First 1; "$([math]::Round(100 * $f.FullChargedCapacity / $s.DesignedCapacity))% of design" } catch { 'no battery' }
    $lic = (Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f'" -ErrorAction SilentlyContinue | Select-Object -First 1).LicenseStatus
    $rows = [ordered]@{ Model = "$($cs.Manufacturer) $($cs.Model)"; Serial = $b.SerialNumber; CPU = (Get-CimInstance Win32_Processor).Name.Trim(); RAM = "$([math]::Round($cs.TotalPhysicalMemory / 1GB)) GB"; Storage = ((Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName) $([math]::Round($_.Size / 1GB)) GB $($_.MediaType) $($_.HealthStatus)" }) -join '; '); GPU = ((Get-CimInstance Win32_VideoController).Name -join '; '); Battery = $bat; Windows = "$($os.Caption) $($os.Version)"; Activated = ($lic -eq 1); Device_errors = @(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode).Count; MDM_or_Autopilot = [bool](Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Provisioning\Diagnostics\Autopilot' 'CloudAssignedTenantId'); BitLocker = (Get-BitLockerVolume -MountPoint C: -ErrorAction SilentlyContinue).ProtectionStatus; Checked = (Get-Date) }
    [PSCustomObject]$rows
    $html = "<html><meta charset='utf-8'><body style='font-family:Segoe UI'><h2>Computer specification certificate</h2><table border=1 cellpadding=5>" + (($rows.GetEnumerator() | ForEach-Object { "<tr><td>$($_.Key -replace '_', ' ')</td><td>$($_.Value)</td></tr>" }) -join '') + '</table><p>Checked with TechFlex Toolkit.</p></body></html>'
    $f = Join-Path (Get-TfxReportDir) "spec-$($b.SerialNumber -replace '\W', '').html"; Set-Content $f $html -Encoding UTF8; "Certificate: $f"
}

Add-TfxPro -Id 'hw-dpc' -Cat $T -Refs '142,282,190,461' -En 'DPC / interrupt latency (audio crackle, stutter) 10 s' -He 'השהיית DPC ופסיקות (קרקושים, גמגום) 10 שניות' -Run {
    $c = Get-Counter '\Processor(_Total)\% DPC Time', '\Processor(_Total)\% Interrupt Time', '\Processor(_Total)\DPCs Queued/sec' -SampleInterval 1 -MaxSamples 10 -ErrorAction SilentlyContinue
    $c.CounterSamples | Group-Object Path | ForEach-Object { [PSCustomObject]@{ Counter = ($_.Name -split '\\')[-1]; Avg = [math]::Round(($_.Group.CookedValue | Measure-Object -Average).Average, 2); Max = [math]::Round(($_.Group.CookedValue | Measure-Object -Maximum).Maximum, 2) } }
    'Over 2-3% DPC/interrupt time is high. Usual suspects: Wi-Fi, NVIDIA/AMD, ACPI, storport, USB audio. For per-driver numbers use LatencyMon (Toolbox) or wpr -start CPU.'
}

Add-TfxPro -Id 'hw-leaks' -Cat $T -Refs '237,282,66,189,414' -En 'Memory, handle and GDI leak hunt' -He 'איתור דליפות זיכרון, ‏Handles ו-GDI' -Run {
    Add-Type -Namespace Tfx -Name Gdi -MemberDefinition '[DllImport("user32.dll")] public static extern int GetGuiResources(IntPtr h, int f);' -ErrorAction SilentlyContinue
    Get-Process | ForEach-Object { $gdi = try { [Tfx.Gdi]::GetGuiResources($_.Handle, 0) } catch { 0 }; [PSCustomObject]@{ Process = $_.ProcessName; PID = $_.Id; PrivateMB = [math]::Round($_.PrivateMemorySize64 / 1MB); Handles = $_.HandleCount; GDI = $gdi; Threads = $_.Threads.Count; Flag = if ($_.HandleCount -gt 10000 -or $gdi -gt 5000 -or $_.PrivateMemorySize64 -gt 4GB) { 'LEAK?' } else { '' } } } | Sort-Object PrivateMB -Descending | Select-Object -First 20
    $p = Get-Counter '\Memory\Pool Nonpaged Bytes', '\Memory\Pool Paged Bytes', '\Memory\Committed Bytes', '\Memory\Commit Limit' -ErrorAction SilentlyContinue
    $p.CounterSamples | ForEach-Object { "$(($_.Path -split '\\')[-1]): $([math]::Round($_.CookedValue / 1MB)) MB" }
    'Nonpaged pool over 1-2 GB = a driver leak (poolmon from the WDK shows which tag).'
}

Add-TfxPro -Id 'hw-pagefile' -Cat $T -Refs '137,30,180,458' -En 'Page file and crash dump settings' -He 'קובץ החלפה והגדרות Crash Dump' -Run {
    Get-CimInstance Win32_PageFileUsage | Select-Object Name, AllocatedBaseSize, CurrentUsage, PeakUsage
    "Automatic page file: $((Get-CimInstance Win32_ComputerSystem).AutomaticManagedPagefile)"
    $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl'
    Get-TfxRegReport @(@{ Path = $k; Name = 'CrashDumpEnabled'; Note = '0 none, 1 complete, 2 kernel, 3 small, 7 automatic' }, @{ Path = $k; Name = 'AutoReboot' }, @{ Path = $k; Name = 'MinidumpDir' }, @{ Path = $k; Name = 'Overwrite' })
    "Minidumps: $(@(Get-ChildItem "$env:SystemRoot\Minidump" -ErrorAction SilentlyContinue).Count)"
}
Add-TfxPro -Id 'hw-dumps-on' -Cat $T -Mode change -Refs '137,30' -En 'Make sure BSODs leave dumps (auto page file, small+auto dump)' -He 'וידוא שמסכים כחולים שומרים Dump (קובץ החלפה אוטומטי)' -Plan "AutomaticManagedPagefile = True`r`nCrashDumpEnabled = 7 (automatic), AutoReboot = 1, MinidumpDir = %SystemRoot%\Minidump" -Run {
    Get-CimInstance Win32_ComputerSystem | Set-CimInstance -Property @{ AutomaticManagedPagefile = $true } -ErrorAction SilentlyContinue
    $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl'; Set-ItemProperty $k CrashDumpEnabled 7; Set-ItemProperty $k AutoReboot 1; Set-ItemProperty $k MinidumpDir '%SystemRoot%\Minidump' -Type ExpandString
    'Done. Reboot.'
}

Add-TfxPro -Id 'hw-vbs' -Cat $T -Refs '89,375' -En 'VBS / Memory integrity / Hyper-V (performance and anti-cheat)' -He 'VBS, שלמות זיכרון ו-Hyper-V (ביצועים ומשחקים)' -Run {
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard Win32_DeviceGuard -ErrorAction SilentlyContinue
    "VBS: $(@('Off', 'Configured', 'Running')[[int]$dg.VirtualizationBasedSecurityStatus])  HVCI running: $($dg.SecurityServicesRunning -contains 2)"
    "HVCI setting: $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled')"
    "hypervisorlaunchtype: $(((Invoke-TfxNative bcdedit '/enum {current}') -split "`r?`n" | Where-Object { $_ -match 'hypervisorlaunchtype' }) -replace '\s+', ' ')"
    Get-WindowsOptionalFeature -Online -ErrorAction SilentlyContinue | Where-Object { $_.FeatureName -in 'Microsoft-Hyper-V-All', 'VirtualMachinePlatform', 'HypervisorPlatform', 'Microsoft-Windows-Subsystem-Linux', 'Containers-DisposableClientVM' } | Select-Object FeatureName, State
}
Add-TfxPro -Id 'hw-hvci' -Cat $T -Mode change -Refs '89' -Params @('OnOff') -En 'Memory integrity (HVCI) on or off' -He 'הפעלה/כיבוי שלמות זיכרון (HVCI)' -Plan 'DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity Enabled = 1/0; reboot. Off = faster games, less protection.' -Run { param($a); $v = if ("$($a.OnOff)" -match '^(on|1|true)$') { 1 } else { 0 }; $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; New-Item $k -Force | Out-Null; Set-ItemProperty $k Enabled $v -Type DWord; "HVCI=$v. Reboot." }

Add-TfxPro -Id 'hw-faststartup' -Cat $T -Refs '312,46,151,449' -En 'Fast Startup state (and real uptime)' -He 'מצב הפעלה מהירה (וזמן פעולה אמיתי)' -Run {
    "HiberbootEnabled = $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled')"
    $os = Get-CimInstance Win32_OperatingSystem; "Kernel uptime: $([math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 1)) days (Fast Startup does not reset this - use Restart, not Shut down)"
    $hf = Get-Item "$env:SystemDrive\hiberfil.sys" -Force -ErrorAction SilentlyContinue; "hiberfil.sys: $(if ($hf) { "$([math]::Round($hf.Length / 1GB, 1)) GB" } else { 'none' })"
}
Add-TfxPro -Id 'hw-faststartup-off' -Cat $T -Mode change -Refs '312,449' -En 'Turn Fast Startup off (dual boot, driver updates, Wake-on-LAN)' -He 'כיבוי הפעלה מהירה (Dual boot, עדכוני דרייברים, WoL)' -Plan 'HKLM\...\Session Manager\Power HiberbootEnabled = 0' -Run { Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' HiberbootEnabled 0 -Type DWord; 'Fast Startup off.' }

Add-TfxPro -Id 'hw-qc-screen' -Cat $T -Mode launch -Refs '154,264,18' -En 'Dead pixel / backlight test (full-screen colors)' -He 'בדיקת פיקסלים מתים ותאורה (צבעים במסך מלא)' -Run {
    $s = @'
Add-Type -AssemblyName System.Windows.Forms
$c = @('Black','White','Red','Lime','Blue','Gray'); $i = 0
$f = New-Object Windows.Forms.Form; $f.FormBorderStyle = 'None'; $f.WindowState = 'Maximized'; $f.TopMost = $true; $f.BackColor = $c[0]; $f.Cursor = [Windows.Forms.Cursors]::No
$f.Add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $f.Close() } else { $script:i = ($script:i + 1) % $c.Count; $f.BackColor = $c[$script:i] } })
$f.Add_MouseClick({ $script:i = ($script:i + 1) % $c.Count; $f.BackColor = $c[$script:i] })
[void]$f.ShowDialog()
'@
    $p = Join-Path $env:TEMP 'tfx-qc-screen.ps1'; Set-Content $p $s -Encoding UTF8
    Start-Process powershell.exe "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$p`""
    'Full-screen colors: click or any key = next color, Esc = exit.'
}
Add-TfxPro -Id 'hw-qc-keys' -Cat $T -Mode launch -Refs '154,18' -En 'Keyboard tester (every key lights up)' -He 'בודק מקלדת (כל מקש נדלק)' -Run {
    $s = @'
Add-Type -AssemblyName System.Windows.Forms
$f = New-Object Windows.Forms.Form; $f.Text = 'TechFlex keyboard test - Esc twice to exit'; $f.Size = '900,420'; $f.KeyPreview = $true; $f.StartPosition = 'CenterScreen'
$l = New-Object Windows.Forms.Label; $l.Dock = 'Fill'; $l.Font = New-Object Drawing.Font('Consolas', 13); $f.Controls.Add($l)
$seen = New-Object System.Collections.Generic.SortedSet[string]; $esc = 0
$f.Add_KeyDown({ $_.SuppressKeyPress = $true; $k = "$($_.KeyCode)"; if ($k -eq 'Escape') { $script:esc++; if ($script:esc -ge 2) { $f.Close() } } else { $script:esc = 0 }; [void]$seen.Add($k); $l.Text = "Last: $k   (scan $($_.KeyValue))`r`n`r`nKeys that work ($($seen.Count)):`r`n" + ($seen -join '  ') })
[void]$f.ShowDialog()
'@
    $p = Join-Path $env:TEMP 'tfx-qc-keys.ps1'; Set-Content $p $s -Encoding UTF8
    Start-Process powershell.exe "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$p`""
    'Keyboard tester opened.'
}
Add-TfxPro -Id 'hw-qc-checklist' -Cat $T -Refs '154,264,96,18' -En 'Refurb QC checklist (auto checks + manual list)' -He 'רשימת בדיקות איכות למחשב משופץ' -Run {
    $auto = [ordered]@{
        'Device Manager clean' = (@(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode).Count -eq 0)
        'Windows activated' = ((Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f'" -ErrorAction SilentlyContinue | Select-Object -First 1).LicenseStatus -eq 1)
        'Disks healthy' = (@(Get-PhysicalDisk | Where-Object HealthStatus -ne 'Healthy').Count -eq 0)
        'Network connected' = [bool](Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object IPv4Connectivity -eq 'Internet')
        'Audio device present' = [bool](Get-PnpDevice -Class AudioEndpoint -PresentOnly -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK')
        'Camera present' = [bool](Get-PnpDevice -Class Camera, Image -PresentOnly -ErrorAction SilentlyContinue)
        'Wi-Fi adapter' = [bool](Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.PhysicalMediaType -match '802.11' })
        'Bluetooth' = [bool](Get-PnpDevice -Class Bluetooth -PresentOnly -ErrorAction SilentlyContinue)
        'No WHEA errors 30d' = (@(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 1 -ErrorAction SilentlyContinue).Count -eq 0)
    }
    $auto.GetEnumerator() | ForEach-Object { [PSCustomObject]@{ Check = $_.Key; Result = if ($_.Value) { 'PASS' } else { 'FAIL' } } }
    'Manual: [ ] hw-qc-screen  [ ] hw-qc-keys  [ ] touchpad clicks  [ ] every USB port  [ ] HDMI out  [ ] speakers L/R  [ ] mic  [ ] webcam image  [ ] charger + battery (hw-battery)  [ ] hinges / case / screen'
}

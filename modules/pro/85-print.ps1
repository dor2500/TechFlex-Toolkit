# Pro catalog: printing, scanning, peripherals
$T = 'print'

Add-TfxPro -Id 'prn-list' -Cat $T -Refs '7,429' -En 'Printers, ports, IPs, drivers and stuck jobs' -He 'מדפסות, יציאות, כתובות, דרייברים ועבודות תקועות' -Run {
    $ports = @{}; Get-PrinterPort -ErrorAction SilentlyContinue | ForEach-Object { $ports[$_.Name] = $_ }
    Get-Printer -ErrorAction SilentlyContinue | ForEach-Object { $p = $ports[$_.PortName]; [PSCustomObject]@{ Printer = $_.Name; Status = $_.PrinterStatus; Port = $_.PortName; Address = "$($p.PrinterHostAddress)$($p.HostName)"; Online = if ($p.PrinterHostAddress) { Test-TfxPort $p.PrinterHostAddress 9100 800 } else { '' }; Driver = $_.DriverName; Shared = $_.Shared; Jobs = @(Get-PrintJob -PrinterName $_.Name -ErrorAction SilentlyContinue).Count; Default = ((Get-CimInstance Win32_Printer -Filter "Name='$($_.Name -replace "'", "''")'" -ErrorAction SilentlyContinue).Default) } }
    "Spooler: $((Get-Service Spooler).Status)  Spool folder files: $(@(Get-ChildItem "$env:SystemRoot\System32\spool\PRINTERS" -ErrorAction SilentlyContinue).Count)"
}
Add-TfxPro -Id 'prn-spooler-reset' -Cat $T -Mode change -Refs '7,429' -En 'Print spooler rescue (clear stuck jobs, restart)' -He 'חילוץ מנהל ההדפסה (ניקוי עבודות תקועות, הפעלה מחדש)' -Plan 'Stop Spooler (and PrintNotify), delete spool\PRINTERS\*, start Spooler' -Run { Stop-Service Spooler -Force; Stop-Service PrintNotify -Force -ErrorAction SilentlyContinue; Remove-Item "$env:SystemRoot\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue; Start-Service Spooler; "Spooler $((Get-Service Spooler).Status)." }
Add-TfxPro -Id 'prn-backup' -Cat $T -Refs '7' -En 'Back up all printers, ports and drivers (printbrm)' -He 'גיבוי כל המדפסות, היציאות והדרייברים (printbrm)' -Run { $f = Join-Path (Get-TfxReportDir) "printers-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd).printerExport"; Invoke-TfxNative "$env:SystemRoot\System32\spool\tools\PrintBrm.exe" "-b -f `"$f`" -O FORCE" 900 | Select-Object -Last 3; "Backup: $f" }
Add-TfxPro -Id 'prn-restore' -Cat $T -Mode change -Refs '7' -Params @('File') -En 'Restore printers from a printbrm backup' -He 'שחזור מדפסות מגיבוי printbrm' -Plan 'PrintBrm.exe -r -f <File> -O FORCE (overwrites printers with the same name)' -Run { param($a); Invoke-TfxNative "$env:SystemRoot\System32\spool\tools\PrintBrm.exe" "-r -f `"$($a.File)`" -O FORCE" 1800 | Select-Object -Last 5 }
Add-TfxPro -Id 'prn-share-errors' -Cat $T -Refs '212,429' -En 'Shared printer errors 0x11b / 0x709 / 0xbc4 (policies and patches)' -He 'שגיאות מדפסת משותפת 0x11b / 0x709 / 0xbc4' -Run {
    Get-TfxRegReport @(
        @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Print'; Name = 'RpcAuthnLevelPrivacyEnabled'; Note = '0 = old workaround for 0x11b (removed by MS in 2023 updates)' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC'; Name = 'RpcUseNamedPipeProtocol'; Note = '1 = use named pipes (fixes 0xbc4/0x709 on 22H2+)' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC'; Name = 'RpcProtocols' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint'; Name = 'RestrictDriverInstallationToAdministrators'; Note = '1 = only admins install drivers (0x...bcb prompts)' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers'; Name = 'CopyFilesPolicy' }
    )
    'Fix path: same patch level on both PCs; on the client set RpcUseNamedPipeProtocol=1 (prn-share-fix) or connect by IP (prn-wsd-to-ip).'
}
Add-TfxPro -Id 'prn-share-fix' -Cat $T -Mode change -Refs '212,429' -En 'Client fix for 0x709/0xbc4: RPC over named pipes' -He 'תיקון לקוח ל-0x709/0xbc4: ‏RPC דרך Named Pipes' -Plan 'Policy Printers\RPC RpcUseNamedPipeProtocol=1, RpcProtocols=0x7; restart Spooler. (The print server must allow named pipes.)' -Run { $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC'; New-Item $k -Force | Out-Null; Set-ItemProperty $k RpcUseNamedPipeProtocol 1 -Type DWord; Set-ItemProperty $k RpcProtocols 7 -Type DWord; Restart-Service Spooler -Force; 'Applied. Re-add the shared printer.' }
Add-TfxPro -Id 'prn-ghost-ports' -Cat $T -Refs '429' -En 'Unused printer ports and drivers (ghosts)' -He 'יציאות ודרייברים של מדפסות שאינם בשימוש' -Run {
    $used = (Get-Printer -ErrorAction SilentlyContinue).PortName; $usedDrv = (Get-Printer -ErrorAction SilentlyContinue).DriverName
    'Ports not used by any printer:'; Get-PrinterPort | Where-Object { $_.Name -notin $used -and $_.Name -notmatch '^(LPT|COM|FILE:|PORTPROMPT:|nul:|SHRFAX:)' } | Select-Object Name, PrinterHostAddress, Description
    'Drivers not used:'; Get-PrinterDriver | Where-Object { $_.Name -notin $usedDrv -and $_.Name -notmatch 'Microsoft|Remote Desktop' } | Select-Object Name, MajorVersion, Manufacturer
}
Add-TfxPro -Id 'prn-ghost-clean' -Cat $T -Mode change -Refs '429' -En 'Remove unused printer ports and third-party drivers' -He 'הסרת יציאות ודרייברים שאינם בשימוש' -Plan 'Back up with prn-backup first. Remove-PrinterPort for unused TCP/WSD ports; Remove-PrinterDriver for unused non-Microsoft drivers (in-use ones fail safely)' -Run {
    Invoke-TfxPro -Id 'prn-backup' | Out-Null
    $used = (Get-Printer).PortName; $usedDrv = (Get-Printer).DriverName
    Get-PrinterPort | Where-Object { $_.Name -notin $used -and $_.Name -notmatch '^(LPT|COM|FILE:|PORTPROMPT:|nul:|SHRFAX:)' } | ForEach-Object { try { Remove-PrinterPort -Name $_.Name -ErrorAction Stop; "Port removed: $($_.Name)" } catch { } }
    Get-PrinterDriver | Where-Object { $_.Name -notin $usedDrv -and $_.Name -notmatch 'Microsoft|Remote Desktop' } | ForEach-Object { try { Remove-PrinterDriver -Name $_.Name -ErrorAction Stop; "Driver removed: $($_.Name)" } catch { "In use: $($_.Name)" } }
}
Add-TfxPro -Id 'prn-isolation' -Cat $T -Mode change -Refs '222' -Params @('Driver') -En 'Run a crashing printer driver isolated (spoolsv crash fix)' -He 'הרצת דרייבר מדפסת מבודד (תיקון קריסות spoolsv)' -Plan 'Set HKLM\...\Print\Environments\Windows x64\Drivers\Version-3\<Driver> PrintDriverIsolationGroups = isolated; restart Spooler' -Run {
    param($a)
    $k = "HKLM:\SYSTEM\CurrentControlSet\Control\Print\Environments\Windows x64\Drivers\Version-3\$($a.Driver)"; if (-not (Test-Path $k)) { $k = "HKLM:\SYSTEM\CurrentControlSet\Control\Print\Environments\Windows x64\Drivers\Version-4\$($a.Driver)" }
    if (-not (Test-Path $k)) { "Driver not found. Names: $((Get-PrinterDriver).Name -join '; ')"; return }
    Set-ItemProperty $k PrintDriverIsolationGroups 'isolated' -Type MultiString; Restart-Service Spooler -Force; "$($a.Driver) now runs isolated."
    'Spooler crashes in the log:'; Get-TfxEvents -Log Application -Ids 1000 -Days 30 -Max 5 | Where-Object { "$_" -match 'spoolsv' }
}
Add-TfxPro -Id 'prn-wsd-to-ip' -Cat $T -Mode change -Refs '429,7' -Params @('Printer', 'IP') -En 'Switch a WSD printer to a fixed TCP/IP port' -He 'העברת מדפסת WSD ליציאת TCP/IP קבועה' -Plan 'Add-PrinterPort IP_<IP> (RAW 9100), Set-Printer <Printer> -PortName IP_<IP>. Give the printer a DHCP reservation so the IP stays.' -Run { param($a); $pn = "IP_$($a.IP)"; if (-not (Get-PrinterPort -Name $pn -ErrorAction SilentlyContinue)) { Add-PrinterPort -Name $pn -PrinterHostAddress $a.IP }; Set-Printer -Name $a.Printer -PortName $pn; "$($a.Printer) -> $pn" }
Add-TfxPro -Id 'prn-pdf-fix' -Cat $T -Mode change -Refs '175' -En 'Repair Microsoft Print to PDF / XPS writer' -He 'תיקון Microsoft Print to PDF' -Plan "Disable + enable the Printing-PrintToPDFServices-Features optional feature`r`nRe-add the printer if missing (port PORTPROMPT:, driver 'Microsoft Print To PDF')" -Run {
    Disable-WindowsOptionalFeature -Online -FeatureName Printing-PrintToPDFServices-Features -NoRestart -ErrorAction SilentlyContinue | Out-Null
    Enable-WindowsOptionalFeature -Online -FeatureName Printing-PrintToPDFServices-Features -NoRestart -ErrorAction SilentlyContinue | Out-Null
    if (-not (Get-Printer -Name 'Microsoft Print to PDF' -ErrorAction SilentlyContinue)) { Add-Printer -Name 'Microsoft Print to PDF' -DriverName 'Microsoft Print To PDF' -PortName 'PORTPROMPT:' -ErrorAction SilentlyContinue }
    "Present: $([bool](Get-Printer -Name 'Microsoft Print to PDF' -ErrorAction SilentlyContinue))"
}
Add-TfxPro -Id 'prn-audit' -Cat $T -Refs '370' -En 'Who printed what (PrintService log; enables it if off)' -He 'מי הדפיס מה (יומן PrintService; מפעיל אם כבוי)' -Run {
    $l = Get-WinEvent -ListLog 'Microsoft-Windows-PrintService/Operational' -ErrorAction SilentlyContinue
    if (-not $l.IsEnabled) { Invoke-TfxNative wevtutil 'sl Microsoft-Windows-PrintService/Operational /e:true' | Out-Null; 'Print logging was off - turned on now (history starts from here).' }
    Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-PrintService/Operational'; Id = 307 } -MaxEvents 50 -ErrorAction SilentlyContinue | ForEach-Object { $p = $_.Properties; [PSCustomObject]@{ Time = $_.TimeCreated; User = $p[2].Value; PC = $p[3].Value; Printer = $p[4].Value; Pages = $p[7].Value; Document = $p[1].Value } }
}
Add-TfxPro -Id 'prn-snmp' -Cat $T -Refs '219' -Params @('IP') -En 'Printer SNMP: model, page counter, toner levels' -He 'SNMP של מדפסת: דגם, מונה דפים, רמות טונר' -Run {
    param($a)
    $enc = { param($oid) $p = $oid -split '\.' | ForEach-Object { [int64]$_ }; $b = [System.Collections.Generic.List[byte]]::new(); $b.Add([byte](40 * $p[0] + $p[1])); foreach ($n in $p[2..($p.Count - 1)]) { $t = [System.Collections.Generic.List[byte]]::new(); $t.Insert(0, [byte]($n -band 0x7F)); $n = $n -shr 7; while ($n) { $t.Insert(0, [byte](($n -band 0x7F) -bor 0x80)); $n = $n -shr 7 }; $b.AddRange($t) }; , $b.ToArray() }
    $tlv = { param($t, [byte[]]$v) $l = $v.Length; $len = if ($l -lt 128) { [byte[]]@($l) } elseif ($l -lt 256) { [byte[]]@(0x81, $l) } else { [byte[]]@(0x82, ($l -shr 8), ($l -band 255)) }; , ([byte[]]@($t) + $len + $v) }
    $get = { param($ip, $oid) $o = & $enc $oid; $vb = & $tlv 0x30 ((& $tlv 0x06 $o) + [byte[]](5, 0)); $pdu = & $tlv 0xA0 ([byte[]](2, 1, 1, 2, 1, 0, 2, 1, 0) + (& $tlv 0x30 $vb)); $msg = & $tlv 0x30 ([byte[]](2, 1, 0) + (& $tlv 0x04 ([Text.Encoding]::ASCII.GetBytes('public'))) + $pdu)
        $u = New-Object Net.Sockets.UdpClient; $u.Client.ReceiveTimeout = 1500; try { [void]$u.Send($msg, $msg.Length, $ip, 161); $ep = New-Object Net.IPEndPoint([Net.IPAddress]::Any, 0); $r = $u.Receive([ref]$ep) } catch { return $null } finally { $u.Close() }
        $i = $r.Length; $oidb = & $enc $oid; for ($k = 0; $k -lt $r.Length - $oidb.Length; $k++) { $m = $true; for ($j = 0; $j -lt $oidb.Length; $j++) { if ($r[$k + $j] -ne $oidb[$j]) { $m = $false; break } }; if ($m) { $i = $k + $oidb.Length } }
        if ($i -ge $r.Length) { return $null }; $t = $r[$i]; $l = $r[$i + 1]; $s = $i + 2; if ($l -band 0x80) { $nb = $l -band 0x7F; $l = 0; for ($j = 0; $j -lt $nb; $j++) { $l = $l * 256 + $r[$s + $j] }; $s += $nb }
        if ($t -eq 0x04) { [Text.Encoding]::ASCII.GetString($r, $s, $l) } elseif ($t -in 0x02, 0x41, 0x42, 0x43) { $v = [int64]0; for ($j = 0; $j -lt $l; $j++) { $v = $v * 256 + $r[$s + $j] }; if ($t -eq 0x02 -and $l -gt 0 -and $r[$s] -band 0x80) { $v -= [math]::Pow(2, 8 * $l) }; $v } else { $null } }
    $ip = $a.IP
    "Model: $(& $get $ip '1.3.6.1.2.1.25.3.2.1.3.1')"; "Name: $(& $get $ip '1.3.6.1.2.1.1.5.0')"; "Page counter: $(& $get $ip '1.3.6.1.2.1.43.10.2.1.4.1.1')"; "Status (3 idle, 4 printing, 5 warmup): $(& $get $ip '1.3.6.1.2.1.25.3.5.1.1.1')"
    for ($n = 1; $n -le 8; $n++) { $d = & $get $ip "1.3.6.1.2.1.43.11.1.1.6.1.$n"; if (-not $d) { break }; $max = & $get $ip "1.3.6.1.2.1.43.11.1.1.8.1.$n"; $lvl = & $get $ip "1.3.6.1.2.1.43.11.1.1.9.1.$n"; [PSCustomObject]@{ Supply = $d.Trim([char]0); Level = $lvl; Max = $max; Percent = if ($max -gt 0 -and $lvl -ge 0) { [math]::Round(100 * $lvl / $max) } elseif ($lvl -eq -3) { 'some left' } else { '?' } } }
    $alert = & $get $ip '1.3.6.1.2.1.43.18.1.1.8.1.1'; if ($alert) { "Alert: $alert" }
}
Add-TfxPro -Id 'prn-raw9100' -Cat $T -Mode change -Refs '294' -Params @('IP') -En 'Raw print test to port 9100 (bypasses Windows and drivers)' -He 'בדיקת הדפסה ישירה ליציאה 9100 (בלי Windows ודרייבר)' -Plan 'Open TCP <IP>:9100 and send a short plain-text page + form feed. Prints one page if the printer accepts raw text (PCL/PostScript printers usually do).' -Run {
    param($a)
    $c = New-Object Net.Sockets.TcpClient; $c.Connect($a.IP, 9100); $s = $c.GetStream()
    $b = [Text.Encoding]::ASCII.GetBytes("`e%-12345X`r`nTechFlex raw print test`r`n$(Get-Date)`r`nFrom $env:COMPUTERNAME`r`nIf you can read this, the network path and the printer are fine.`r`n`f`e%-12345X")
    $s.Write($b, 0, $b.Length); $s.Flush(); $c.Close(); "Sent $($b.Length) bytes to $($a.IP):9100."
}
Add-TfxPro -Id 'prn-scanner' -Cat $T -Refs '201' -En 'Scanner / MFP doctor (WIA, WSD, scan-to-folder share)' -He 'בדיקת סורק ומדפסת משולבת (WIA, ‏WSD, סריקה לתיקייה)' -Run {
    Get-Service stisvc, FDResPub, fdPHost, SSDPSRV, upnphost -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-PnpDevice -Class Image -PresentOnly -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status, InstanceId
    try { $dm = New-Object -ComObject WIA.DeviceManager; $dm.DeviceInfos | ForEach-Object { [PSCustomObject]@{ WIA = $_.Properties.Item('Name').Value; Type = $_.Type } } } catch { 'WIA not available.' }
    'Scan-to-folder needs: an SMB share + a local user the MFP logs in with; SMBv2+ on the MFP (old MFPs need SMB1 - avoid, use FTP or email).'
    Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '\$$' } | Select-Object Name, Path
}
Add-TfxPro -Id 'prn-scan-share' -Cat $T -Mode change -Refs '201' -Params @('Folder', 'User') -En 'Create a scan-to-folder share for an MFP' -He 'יצירת שיתוף סריקה לתיקייה עבור מכשיר משולב' -Plan "Create <Folder> (default C:\Scans), local user <User> (default scanner) with a random password shown once, Change permission on share 'Scans' and NTFS Modify, set network profile hint" -Sensitive -Run {
    param($a)
    $dir = if ($a.Folder) { $a.Folder } else { 'C:\Scans' }; $u = if ($a.User) { $a.User } else { 'scanner' }
    New-Item -ItemType Directory $dir -Force | Out-Null
    $chars = 'ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789'.ToCharArray(); $rb = [byte[]]::new(14); [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($rb); $pw = -join ($rb | ForEach-Object { $chars[$_ % $chars.Length] })
    if (-not (Get-LocalUser $u -ErrorAction SilentlyContinue)) { New-LocalUser $u -Password (ConvertTo-SecureString $pw -AsPlainText -Force) -PasswordNeverExpires -UserMayNotChangePassword -Description 'TechFlex scan-to-folder' | Out-Null } else { Set-LocalUser $u -Password (ConvertTo-SecureString $pw -AsPlainText -Force) }
    if (-not (Get-SmbShare -Name Scans -ErrorAction SilentlyContinue)) { New-SmbShare -Name Scans -Path $dir -ChangeAccess "$env:COMPUTERNAME\$u" | Out-Null }
    Invoke-TfxNative icacls "`"$dir`" /grant `"$env:COMPUTERNAME\${u}:(OI)(CI)M`"" | Out-Null
    "Share: \\$env:COMPUTERNAME\Scans  user: $env:COMPUTERNAME\$u  password: $pw"
}
Add-TfxPro -Id 'prn-label' -Cat $T -Refs '271,377' -En 'Label / receipt printers and barcode scanners (Zebra, Dymo, Brother, Epson TM)' -He 'מדפסות מדבקות וקבלות וסורקי ברקוד' -Run {
    Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.DriverName -match 'Zebra|ZDesigner|DYMO|Brother QL|Brother PT|TSC|Godex|Epson TM|Star|Citizen|Bixolon|Xprinter|Honeywell|Datamax' } | Select-Object Name, DriverName, PortName, PrinterStatus
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'Zebra|Symbol|Honeywell|Datalogic|Metrologic|Barcode|Scanner|POS|Cash Drawer|Opticon|Newland' -or $_.Class -eq 'POSDevices' } | Select-Object Class, FriendlyName, Status
    'Barcode scanner types: keyboard-wedge (HID, types like a keyboard - check the keyboard layout is EN when scanning!), USB-COM (needs a COM port: hw-com), OPOS/JPOS (vendor service).'
}
Add-TfxPro -Id 'prn-zpl-test' -Cat $T -Mode change -Refs '271,377' -Params @('IP') -En 'Print a ZPL test label to a network Zebra (port 9100)' -He 'הדפסת מדבקת בדיקה ZPL למדפסת Zebra ברשת' -Plan 'Send a small ZPL label (text + Code128 barcode with the computer name) to <IP>:9100' -Run { param($a); $z = "^XA^CF0,30^FO30,30^FDTechFlex label test^FS^FO30,75^BY2^BCN,70,Y,N,N^FD$env:COMPUTERNAME^FS^XZ"; $c = New-Object Net.Sockets.TcpClient; $c.Connect($a.IP, 9100); $b = [Text.Encoding]::ASCII.GetBytes($z); $c.GetStream().Write($b, 0, $b.Length); $c.Close(); 'Sent.' }

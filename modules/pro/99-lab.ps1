# Pro catalog: technician lab, tickets, workflows, kit
$T = 'lab'

function Get-TfxHealthSnapshot {
    $c = Get-Volume -DriveLetter C -ErrorAction SilentlyContinue
    $dns = try { (Measure-Command { Resolve-DnsName -Name 'www.microsoft.com' -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop | Out-Null }).TotalMilliseconds } catch { -1 }
    $os = Get-CimInstance Win32_OperatingSystem
    [ordered]@{
        Time = (Get-Date).ToString('s'); FreeGB = [math]::Round($c.SizeRemaining / 1GB, 1)
        Startup = @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue).Count
        AutoServicesStopped = @(Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" -ErrorAction SilentlyContinue).Count
        DeviceErrors = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object ConfigManagerErrorCode).Count
        DnsMs = [math]::Round($dns); RamUsedPct = [math]::Round(100 - 100 * $os.FreePhysicalMemory / $os.TotalVisibleMemorySize)
        Errors24h = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2; StartTime = (Get-Date).AddHours(-24) } -MaxEvents 500 -ErrorAction SilentlyContinue).Count
        Processes = @(Get-Process).Count; DefenderOn = [bool](Get-MpComputerStatus -ErrorAction SilentlyContinue).RealTimeProtectionEnabled
        PendingReboot = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
    }
}

Add-TfxPro -Id 'lab-before' -Cat $T -Refs '4,40,450' -En 'Before-repair snapshot (free space, startup, services, DNS, errors)' -He 'צילום מצב לפני תיקון (מקום, הפעלה, שירותים, DNS, שגיאות)' -Run { $s = Get-TfxHealthSnapshot; $s | ConvertTo-Json | Set-Content (Join-Path (Get-TfxStateDir) 'before.json') -Encoding UTF8; [PSCustomObject]$s; 'Saved. After the repair run lab-after.' }
Add-TfxPro -Id 'lab-after' -Cat $T -Refs '4,27,450' -En 'After-repair report (compare with the before snapshot, HTML)' -He 'דוח אחרי תיקון (השוואה לצילום הקודם, HTML)' -Run {
    $f = Join-Path (Get-TfxStateDir) 'before.json'; if (-not (Test-Path $f)) { 'Run lab-before first.'; return }
    $b = Get-Content $f -Raw | ConvertFrom-Json; $a = Get-TfxHealthSnapshot
    $better = @{ FreeGB = 1; Startup = -1; AutoServicesStopped = -1; DeviceErrors = -1; DnsMs = -1; RamUsedPct = -1; Errors24h = -1; Processes = -1 }
    $rows = foreach ($k in $better.Keys) { $o = [double]$b.$k; $n = [double]$a[$k]; [PSCustomObject]@{ Metric = $k; Before = $o; After = $n; Result = if ($n -eq $o) { '=' } elseif ((($n - $o) * $better[$k]) -gt 0) { 'better' } else { 'worse' } } }
    $rows; [PSCustomObject]@{ Metric = 'PendingReboot'; Before = $b.PendingReboot; After = $a.PendingReboot; Result = '' }
    $html = "<html><meta charset='utf-8'><body style='font-family:Segoe UI;max-width:760px'><h2>Repair report - $env:COMPUTERNAME</h2><p>Before: $($b.Time) &nbsp; After: $($a.Time)</p><table border=1 cellpadding=6 style='border-collapse:collapse'><tr><th>Metric</th><th>Before</th><th>After</th><th></th></tr>" + (($rows | ForEach-Object { "<tr><td>$($_.Metric)</td><td>$($_.Before)</td><td>$($_.After)</td><td style='color:$(if ($_.Result -eq 'better') { 'green' } elseif ($_.Result -eq 'worse') { 'red' } else { 'gray' })'>$($_.Result)</td></tr>" }) -join '') + '</table></body></html>'
    $r = Join-Path (Get-TfxReportDir) "repair-report-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd-HHmm).html"; Set-Content $r $html -Encoding UTF8; "Report: $r"
}

Add-TfxPro -Id 'lab-ticket-open' -Cat $T -Mode change -Refs '27,450' -Params @('Customer', 'Problem', 'Technician') -En 'Open a service ticket (time tracking + action log + before snapshot)' -He 'פתיחת כרטיס שירות (מעקב זמן, יומן פעולות, צילום לפני)' -Plan 'Write ticket.json (customer, problem, technician, start time) in the TechFlex state folder; every Pro action is logged to ticket-actions.log until lab-ticket-close; runs lab-before' -Run {
    param($a)
    $st = Get-TfxStateDir; Remove-Item (Join-Path $st 'ticket-actions.log') -ErrorAction SilentlyContinue
    [ordered]@{ Id = "TFX-$(Get-Date -Format yyyyMMdd-HHmm)"; Customer = $a.Customer; Problem = $a.Problem; Technician = $a.Technician; PC = $env:COMPUTERNAME; Opened = (Get-Date).ToString('s') } | ConvertTo-Json | Set-Content (Join-Path $st 'ticket.json') -Encoding UTF8
    Invoke-TfxPro -Id 'lab-before' | Out-Null; "Ticket opened. Actions are logged; close with lab-ticket-close."
}
Add-TfxPro -Id 'lab-ticket-close' -Cat $T -Mode change -Refs '27,139,4,450' -Params @('Resolution', 'Company') -En 'Close the ticket: branded HTML customer report (time, actions, before/after, notes)' -He 'סגירת כרטיס: דוח ללקוח (זמן, פעולות, לפני/אחרי, הערות)' -Plan 'Build TechFlex-Reports\ticket-<id>.html with duration, actions from ticket-actions.log, before/after table, technician notes (sys-notes) and <Resolution>; header shows <Company>; then remove ticket.json' -Run {
    param($a)
    $st = Get-TfxStateDir; $tf = Join-Path $st 'ticket.json'; if (-not (Test-Path $tf)) { 'No open ticket.'; return }
    $t = Get-Content $tf -Raw | ConvertFrom-Json; $dur = (Get-Date) - [datetime]$t.Opened
    $acts = if (Test-Path (Join-Path $st 'ticket-actions.log')) { Get-Content (Join-Path $st 'ticket-actions.log') | ForEach-Object { $p = $_ -split "`t"; "<tr><td>$($p[0].Substring(11))</td><td>$([Net.WebUtility]::HtmlEncode($p[2]))</td><td>$($p[3])</td></tr>" } } else { @() }
    $notes = $(if (Test-Path (Join-Path $st "notes-$env:COMPUTERNAME.txt")) { [Net.WebUtility]::HtmlEncode((Get-Content (Join-Path $st "notes-$env:COMPUTERNAME.txt") -Raw)) } else { '' })
    $after = (Invoke-TfxPro -Id 'lab-after' | Out-String)
    $e = { param($s) [Net.WebUtility]::HtmlEncode("$s") }
    $html = "<html><meta charset='utf-8'><body style='font-family:Segoe UI;max-width:800px;margin:auto'><h1>$(& $e $(if ($a.Company) { $a.Company } else { 'Service report' }))</h1><p><b>Ticket:</b> $($t.Id) &nbsp; <b>Computer:</b> $($t.PC)<br><b>Customer:</b> $(& $e $t.Customer)<br><b>Problem:</b> $(& $e $t.Problem)<br><b>Technician:</b> $(& $e $t.Technician)<br><b>Opened:</b> $($t.Opened) &nbsp; <b>Closed:</b> $((Get-Date).ToString('s')) &nbsp; <b>Time:</b> $([int]$dur.TotalHours)h $($dur.Minutes)m</p><h3>Resolution</h3><p>$(& $e $a.Resolution)</p><h3>Actions</h3><table border=1 cellpadding=4 style='border-collapse:collapse'>$($acts -join '')</table><h3>Before / after</h3><pre>$(& $e $after)</pre><h3>Notes</h3><pre>$notes</pre><p>Signature: ____________________</p></body></html>"
    $f = Join-Path (Get-TfxReportDir) "ticket-$($t.Id).html"; Set-Content $f $html -Encoding UTF8
    Remove-Item $tf; Move-Item (Join-Path $st 'ticket-actions.log') (Join-Path (Get-TfxReportDir) "ticket-$($t.Id)-actions.log") -Force -ErrorAction SilentlyContinue
    "Report: $f (time $([int]$dur.TotalMinutes) min, $(@($acts).Count) actions)"
}
Add-TfxPro -Id 'lab-qa-signoff' -Cat $T -Refs '288,154,450' -En 'Ready-for-customer QA sign-off audit' -He 'בדיקת איכות לפני מסירה ללקוח' -Run {
    $c = [ordered]@{
        'Windows activated' = ((Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f'" -ErrorAction SilentlyContinue | Select-Object -First 1).LicenseStatus -eq 1)
        'No pending reboot' = -not ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'))
        'Device Manager clean' = (@(Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode).Count -eq 0)
        'Defender on + current' = [bool]((Get-MpComputerStatus -ErrorAction SilentlyContinue) | Where-Object { $_.RealTimeProtectionEnabled -and $_.AntivirusSignatureAge -lt 3 })
        'Firewall on (all profiles)' = (@(Get-NetFirewallProfile | Where-Object { -not $_.Enabled }).Count -eq 0)
        'C: over 15% free' = ((Get-Volume -DriveLetter C).SizeRemaining / (Get-Volume -DriveLetter C).Size -gt 0.15)
        'Updated in last 30 days' = [bool](Get-HotFix -ErrorAction SilentlyContinue | Where-Object { $_.InstalledOn -gt (Get-Date).AddDays(-30) })
        'Sleep settings restored (no keep-awake)' = -not (Test-Path (Join-Path (Get-TfxStateDir) 'keepawake.json'))
        'No TechFlex lockdown / safe-mode flags' = -not ((Invoke-TfxNative bcdedit '/enum {current}') -match 'safeboot') -and -not (Get-NetFirewallRule -Group 'TechFlex lockdown' -ErrorAction SilentlyContinue)
        'No technician RDP history' = -not (Test-Path 'HKCU:\Software\Microsoft\Terminal Server Client\Servers')
        'Time synced' = ((Invoke-TfxNative w32tm '/query /status') -notmatch 'Local CMOS Clock')
        'Restore point in last 7 days' = [bool](Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object { [Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime) -gt (Get-Date).AddDays(-7) })
    }
    $c.GetEnumerator() | ForEach-Object { [PSCustomObject]@{ Check = $_.Key; Result = if ($_.Value) { 'PASS' } else { 'FAIL' } } }
    "Passed $(@($c.Values | Where-Object { $_ }).Count)/$($c.Count)"
}
Add-TfxPro -Id 'lab-escalation' -Cat $T -Refs '28,400,126' -En 'Escalation bundle (redacted logs, system info, events) as a zip' -He 'חבילת הסלמה (יומנים מוסתרים, מידע מערכת, אירועים) כ-zip' -Run {
    $d = Join-Path $env:TEMP "tfx-escalate-$(Get-Random)"; New-Item -ItemType Directory $d | Out-Null
    (Get-ComputerInfo -ErrorAction SilentlyContinue | Out-String) | ConvertTo-TfxRedacted | Set-Content "$d\computerinfo.txt" -Encoding UTF8
    foreach ($l in 'System', 'Application') { Get-WinEvent -FilterHashtable @{ LogName = $l; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-3) } -MaxEvents 400 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.TimeCreated) [$($_.ProviderName) $($_.Id) $($_.LevelDisplayName)] $(($_.Message -split "`r?`n")[0])" } | ConvertTo-TfxRedacted | Set-Content "$d\$l.txt" -Encoding UTF8 }
    (Invoke-TfxNative ipconfig '/all') | ConvertTo-TfxRedacted | Set-Content "$d\ipconfig.txt"
    Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode | Select-Object Name, ConfigManagerErrorCode | Out-String | Set-Content "$d\device-errors.txt"
    Get-ChildItem "$env:SystemRoot\Minidump" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 3 | Copy-Item -Destination $d
    if (Test-Path "$env:SystemRoot\Logs\CBS\CBS.log") { Get-Content "$env:SystemRoot\Logs\CBS\CBS.log" -Tail 3000 | ConvertTo-TfxRedacted | Set-Content "$d\CBS-tail.log" }
    $z = Join-Path (Get-TfxReportDir) "escalation-$(Get-Date -Format yyyyMMdd-HHmm).zip"; Compress-Archive "$d\*" $z -Force; Remove-Item $d -Recurse -Force
    "Bundle: $z (names, IPs, MACs, emails and keys masked; minidumps are binary and not masked)"
}
Add-TfxPro -Id 'lab-triage-script' -Cat $T -Refs '400' -En 'Make a zero-install triage script to send to a customer' -He 'יצירת סקריפט אבחון ללא התקנה לשליחה ללקוח' -Run {
    $s = @'
# TechFlex customer triage - read-only. Right-click > Run with PowerShell. Creates TechFlex-Triage.txt on the Desktop.
$o = Join-Path ([Environment]::GetFolderPath('Desktop')) 'TechFlex-Triage.txt'
& {
  "=== TechFlex triage $(Get-Date) ==="
  Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, LastBootUpTime | Format-List | Out-String
  Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, TotalPhysicalMemory | Format-List | Out-String
  Get-Volume | Where-Object DriveLetter | Select-Object DriveLetter, @{n='FreeGB';e={[math]::Round($_.SizeRemaining/1GB,1)}}, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}} | Format-Table | Out-String
  Get-PhysicalDisk | Select-Object FriendlyName, MediaType, HealthStatus | Format-Table | Out-String
  'Device errors:'; Get-CimInstance Win32_PnPEntity | Where-Object ConfigManagerErrorCode | Select-Object Name, ConfigManagerErrorCode | Format-Table | Out-String
  'Startup:'; Get-CimInstance Win32_StartupCommand | Select-Object Name, Command | Format-Table -AutoSize | Out-String -Width 200
  'Recent crashes:'; Get-WinEvent -FilterHashtable @{LogName='System'; Id=41,1001,6008} -MaxEvents 10 -ErrorAction SilentlyContinue | Select-Object TimeCreated, Id, ProviderName | Format-Table | Out-String
  'Network:'; Get-NetIPConfiguration | Select-Object InterfaceAlias, IPv4DefaultGateway, DNSServer | Format-List | Out-String
  'Internet:'; Test-NetConnection www.microsoft.com -Port 443 -InformationLevel Quiet
} | Out-File $o -Encoding UTF8
Write-Host "Saved $o - send this file to your technician." -ForegroundColor Green; Start-Sleep 5
'@
    $f = Join-Path (Get-TfxReportDir) 'TechFlex-Triage.ps1'; Set-Content $f $s -Encoding UTF8
    "Written $f. Send it; the customer runs it (read-only) and sends back TechFlex-Triage.txt."
}
Add-TfxPro -Id 'lab-field-manual' -Cat $T -Refs '350' -En 'Field manual: boot menu / BIOS keys by maker + this PC' -He 'מדריך שטח: מקשי תפריט אתחול ו-BIOS לפי יצרן' -Run {
    $m = (Get-CimInstance Win32_ComputerSystem).Manufacturer
    $t = @(
        @('Dell', 'F12', 'F2'), @('HP', 'F9 (Esc menu)', 'F10'), @('Lenovo (ThinkPad)', 'F12', 'F1 / Enter then F1'), @('Lenovo (IdeaPad)', 'F12 / Novo button', 'F2 / Novo'), @('Asus', 'F8 / Esc', 'F2 / Del'), @('Acer', 'F12 (enable in BIOS)', 'F2'), @('MSI', 'F11', 'Del'), @('Gigabyte', 'F12', 'Del'), @('ASRock', 'F11', 'F2 / Del'), @('Microsoft Surface', 'Hold Vol-Down + power', 'Hold Vol-Up + power'), @('Samsung', 'F10 / Esc', 'F2'), @('Toshiba / Dynabook', 'F12', 'F2'), @('Sony Vaio', 'Assist button', 'Assist / F2'), @('Intel NUC', 'F10', 'F2'), @('Fujitsu', 'F12', 'F2'), @('Huawei / Honor', 'F12', 'F2'), @('Xiaomi', 'F12', 'F2'), @('Apple Intel (Boot Camp)', 'Hold Option', '-')
    ) | ForEach-Object { [PSCustomObject]@{ Maker = $_[0]; BootMenu = $_[1]; BIOS = $_[2]; ThisPC = ($m -match ($_[0] -split ' ')[0]) } }
    $t | Sort-Object ThisPC -Descending
    'From Windows: shutdown /r /fw /t 0 (straight to UEFI setup) or sys-winre-boot.'
    $mem = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) | Join-Path -ChildPath 'AiMemory'; if (Test-Path $mem) { "Team notes folder: $mem ($(@(Get-ChildItem $mem -File).Count) files)" }
}
Add-TfxPro -Id 'lab-uefi' -Cat $T -Mode change -Refs '350' -En 'Restart straight into BIOS / UEFI setup' -He 'אתחול ישירות להגדרות BIOS/UEFI' -Plan 'shutdown /r /fw /t 5' -Run { Invoke-TfxNative shutdown '/r /fw /t 5'; 'Restarting to firmware setup.' }

Add-TfxPro -Id 'lab-flow-save' -Cat $T -Mode change -Refs '50,103' -Params @('Name', 'Steps') -En 'Save a workflow (.tfxflow): list of Pro tool ids' -He 'שמירת תהליך עבודה (.tfxflow): רשימת כלים' -Plan 'Write <TechFlex>\flows\<Name>.tfxflow (JSON) with the comma separated ids in <Steps>, or the ids from this session''s action log if empty' -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $d = Join-Path $root 'flows'; New-Item -ItemType Directory $d -Force | Out-Null
    $ids = if ($a.Steps) { "$($a.Steps)" -split '[,; ]+' | Where-Object { $_ } } else { $log = Join-Path (Get-TfxStateDir) 'session-actions.log'; if (Test-Path $log) { Get-Content $log | ForEach-Object { ($_ -split "`t")[1] } } }
    $bad = @($ids | Where-Object { -not ($script:TfxPro | Where-Object Id -eq $_) }); if ($bad) { throw "Unknown ids: $($bad -join ', ')" }
    @{ name = $a.Name; created = (Get-Date).ToString('s'); steps = @($ids | ForEach-Object { @{ id = $_ } }) } | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $d "$($a.Name).tfxflow") -Encoding UTF8
    "Saved flow '$($a.Name)' with $(@($ids).Count) steps."
}
Add-TfxPro -Id 'lab-flow-run' -Cat $T -Mode change -Refs '50,103,2' -Params @('Name') -En 'Run a saved workflow (continues after reboot)' -He 'הרצת תהליך עבודה שמור (ממשיך אחרי אתחול)' -Plan "Run every step of <Name>.tfxflow in order. Progress is saved in flow-state.json; if a step restarts the PC, a RunOnce entry resumes the flow from the next step with TechFlex -Pro" -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $f = Join-Path $root "flows\$($a.Name).tfxflow"; if (-not (Test-Path $f)) { $f = Join-Path $root "flows\$($a.Name)" }
    $flow = Get-Content $f -Raw | ConvertFrom-Json; $stf = Join-Path (Get-TfxStateDir) 'flow-state.json'
    $start = 0; if (Test-Path $stf) { $s = Get-Content $stf -Raw | ConvertFrom-Json; if ($s.name -eq $flow.name) { $start = [int]$s.next } }
    $main = Join-Path $root 'TechFlex-Toolkit.ps1'
    for ($i = $start; $i -lt @($flow.steps).Count; $i++) {
        @{ name = $flow.name; next = $i + 1 } | ConvertTo-Json | Set-Content $stf
        Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -Name 'TechFlexFlow' -Value "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$main`" -Pro lab-flow-run -ProArgs `"Name=$($a.Name)`""
        $st = $flow.steps[$i]; $h = @{}; if ($st.args) { $st.args.PSObject.Properties | ForEach-Object { $h[$_.Name] = $_.Value } }
        "=== [$($i + 1)/$(@($flow.steps).Count)] $($st.id)"; Invoke-TfxPro -Id $st.id -Arguments $h
    }
    Remove-Item $stf -ErrorAction SilentlyContinue; Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -Name 'TechFlexFlow' -ErrorAction SilentlyContinue; "Flow '$($flow.name)' finished."
}
Add-TfxPro -Id 'lab-flows' -Cat $T -Refs '50' -En 'List saved workflows and sample playbooks' -He 'רשימת תהליכי עבודה ותוכניות שמורים' -Run { $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); Get-ChildItem (Join-Path $root 'flows') -Filter *.tfxflow -ErrorAction SilentlyContinue | ForEach-Object { $j = Get-Content $_.FullName -Raw | ConvertFrom-Json; [PSCustomObject]@{ Flow = $j.name; Steps = (@($j.steps).id -join ' > ') } }; 'Samples: ent-desired-state-sample' }

Add-TfxPro -Id 'lab-fix-my' -Cat $T -Refs '132,117' -Params @('Problem') -En 'Fix my X: suggest Pro tools for a plain-language problem' -He 'תקן לי את X: הצעת כלים לבעיה במילים פשוטות' -Run {
    param($a)
    $map = [ordered]@{
        'slow|איטי' = 'sto-bloat, sys-boot-perf, sto-io-hogs, hw-temps, sec-persistence, sto-smart'
        'internet|wifi|אינטרנט|רשת|ווייפיי' = 'net-ncsi, net-dns-cache, net-link-speed, net-proxy, net-bufferbloat, net-wifi-nic'
        'print|מדפס' = 'prn-list, prn-spooler-reset, prn-share-errors, prn-ghost-ports'
        'outlook|mail|מייל|דואר' = 'off-pst, off-outlook-auth, off-addins, off-identity-reset'
        'teams|zoom|שיחה|מצלמה|camera|mic' = 'off-wfh, hw-webcam, hw-audio, off-teams-cache'
        'blue|bsod|crash|קורס|כחול' = 'sys-dumps, sys-reboots, hw-whea, sec-drivers-byovd, hw-dumps-on'
        'update|עדכון' = 'upd-errors, upd-history, upd-reset-deep, sto-winre'
        'disk|space|מקום|דיסק' = 'sto-bloat, sto-treemap, sto-reclaim, sto-smart'
        'battery|סוללה|sleep|שינה' = 'hw-battery, hw-sleep, hw-energy'
        'sound|audio|שמע|רמקול|אוזניות|bluetooth' = 'hw-audio, hw-hfp-off, hw-bt-reset, off-speakerphone'
        'start|search|חיפוש|תפריט' = 'sys-shell-reset, sys-search, sys-start-reregister'
        'virus|scam|נוזק|וירוס|הונאה' = 'sec-remote-tools, sec-persistence, sec-browser-policies, sec-defender, sec-incident-snapshot'
        'login|password|pin|סיסמה|כניסה' = 'sec-hello, sec-local-admins, sys-profiles, sec-trust'
        'screen|display|מסך|flicker|הבהוב' = 'hw-display, hw-mpo-off, hw-display-reset, hw-dpi-app'
        'onedrive|sync|סנכרון' = 'off-onedrive, off-onedrive-reset, sys-special-folders'
        'usb' = 'hw-usb-tree, hw-usb-reset, sto-write-protect, hw-ghost'
        'activation|license|רישיון|הפעלה' = 'lic-status, lic-error, lic-kms-clear'
        'app|program|תוכנה|dll' = 'app-missing-dll, app-runtimes, app-msi-busy, sys-store'
    }
    $hit = $map.GetEnumerator() | Where-Object { $a.Problem -match $_.Key }
    if (-not $hit) { "No match. Try Ctrl+K search with one word (for example: dns, spooler, bitlocker)."; return }
    foreach ($h in $hit) { foreach ($id in $h.Value -split ',\s*') { $f = $script:TfxPro | Where-Object Id -eq $id; if ($f) { [PSCustomObject]@{ Id = $id; Mode = $f.Mode; What = $f.En } } } }
}
Add-TfxPro -Id 'lab-file-analyze' -Cat $T -Refs '127' -Params @('File') -En 'Analyze a dropped file (.dmp, .evtx, .log, .exe/.msi, .xml)' -He 'ניתוח קובץ שנגרר (‏dmp, evtx, log, exe/msi, xml)' -Run {
    param($a)
    $f = $a.File; switch -regex ([IO.Path]::GetExtension($f).ToLower()) {
        '\.dmp' { Invoke-TfxPro -Id 'sys-dumps' -Arguments @{ DumpFile = $f } }
        '\.evtx' { Get-WinEvent -Path $f -MaxEvents 2000 -ErrorAction SilentlyContinue | Where-Object Level -le 3 | Group-Object ProviderName, Id | Sort-Object Count -Descending | Select-Object -First 20 Count, Name, @{ n = 'Example'; e = { (($_.Group[0].Message -split "`r?`n")[0]) } } }
        '\.log|\.txt' { $l = Get-Content -LiteralPath $f -Tail 20000 -ErrorAction Stop; "Lines scanned: $($l.Count)"; $l | Where-Object { $_ -match 'error|fail|0x8[0-9a-f]{7}|0xc[0-9a-f]{7}|cannot|denied|corrupt' } | Group-Object { ($_ -replace '^\S+\s+\S+\s+', '' -replace '\d', '#').Substring(0, [math]::Min(120, ($_ -replace '^\S+\s+\S+\s+', '').Length)) } | Sort-Object Count -Descending | Select-Object -First 20 Count, @{ n = 'Pattern'; e = { $_.Group[0].Substring(0, [math]::Min(160, $_.Group[0].Length)) } } }
        '\.exe|\.msi|\.msix' { Invoke-TfxPro -Id 'app-installer-type' -Arguments @{ File = $f }; if ($f -match '\.exe$') { Invoke-TfxPro -Id 'app-missing-dll' -Arguments @{ ExePath = $f } } }
        '\.xml' { Invoke-TfxPro -Id 'ent-unattend-validate' -Arguments @{ File = $f } }
        '\.ps1' { Invoke-TfxPro -Id 'app-ps-ast-check' -Arguments @{ ScriptPath = $f } }
        default { "SHA256 $((Get-FileHash -LiteralPath $f).Hash)  signer $(Get-TfxSigned $f)" }
    }
}

Add-TfxPro -Id 'lab-tray' -Cat $T -Mode launch -Refs '120,134' -En 'Tray quick-actions + watchdog (low disk / hot CPU / Defender off alerts)' -He 'סמל במגש עם פעולות מהירות ושומר (דיסק מלא, חום, Defender)' -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $main = Join-Path $root 'TechFlex-Toolkit.ps1'
    $s = @"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
`$main = '$($main -replace "'", "''")'
`$n = New-Object Windows.Forms.NotifyIcon; `$n.Icon = [Drawing.SystemIcons]::Shield; `$n.Text = 'TechFlex'; `$n.Visible = `$true
`$m = New-Object Windows.Forms.ContextMenuStrip
function Add-I(`$t, `$sb) { `$i = `$m.Items.Add(`$t); `$i.Add_Click(`$sb) }
Add-I 'Open TechFlex' { Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ```"`$main```"" }
Add-I 'Flush DNS' { Clear-DnsClientCache; `$n.ShowBalloonTip(2000, 'TechFlex', 'DNS cache flushed', 'Info') }
Add-I 'Restart Explorer' { Stop-Process -Name explorer -Force }
Add-I 'Restart print spooler' { Start-Process powershell.exe '-NoProfile -Command Restart-Service Spooler -Force' -Verb RunAs }
Add-I 'Keep awake (toggle)' { if (`$script:ka) { `$script:ka = `$false; `$n.Text = 'TechFlex' } else { `$script:ka = `$true; `$n.Text = 'TechFlex - keep awake' } }
Add-I 'Exit' { `$n.Visible = `$false; [Windows.Forms.Application]::Exit() }
`$n.ContextMenuStrip = `$m
Add-Type -Namespace Tfx -Name Pwr -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
`$t = New-Object Windows.Forms.Timer; `$t.Interval = 60000; `$script:tick = 0
`$t.Add_Tick({
  if (`$script:ka) { [void][Tfx.Pwr]::SetThreadExecutionState(0x80000003) } else { [void][Tfx.Pwr]::SetThreadExecutionState(0x80000000) }
  `$script:tick++; if (`$script:tick % 5) { return }
  `$c = Get-Volume -DriveLetter C; if (`$c.SizeRemaining / `$c.Size -lt 0.08) { `$n.ShowBalloonTip(5000, 'TechFlex', "C: almost full (`$([math]::Round(`$c.SizeRemaining/1GB,1)) GB free)", 'Warning') }
  `$z = Get-CimInstance -Namespace root\wmi MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue | Select-Object -First 1; if (`$z -and (`$z.CurrentTemperature/10-273.15) -gt 90) { `$n.ShowBalloonTip(5000, 'TechFlex', 'CPU over 90 C', 'Warning') }
  `$d = Get-MpComputerStatus -ErrorAction SilentlyContinue; if (`$d -and -not `$d.RealTimeProtectionEnabled) { `$n.ShowBalloonTip(5000, 'TechFlex', 'Defender real-time protection is off', 'Warning') }
})
`$t.Start(); [Windows.Forms.Application]::Run()
"@
    $p = Join-Path (Get-TfxStateDir) 'tray.ps1'; Set-Content $p $s -Encoding UTF8
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object CommandLine -match 'tray\.ps1' | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
    Start-Process powershell.exe "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$p`""; 'Tray icon started (right-click it). Exit from its menu.'
}
Add-TfxPro -Id 'lab-status-web' -Cat $T -Mode change -Plan 'WARNING / אזהרה: plain HTTP, NOT encrypted - anyone sniffing this LAN can see the token and the status data. Use only on a trusted private network. Adds a netsh http urlacl and a Private-profile inbound firewall rule for the chosen port, binds to this PC LAN address, then starts the token-protected status page. Close the minimized PowerShell window to stop it; the firewall rule and urlacl are removed automatically on close.' -Refs '30,85' -Params @('Port') -En 'Phone status page on the LAN (read-only, token-protected)' -He 'דף מצב לטלפון ברשת המקומית (קריאה בלבד, עם קוד)' -Run {
    param($a)
    $port = if ($a.Port) { [int]$a.Port } else { 8765 }
    $rb = [byte[]]::new(16); [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($rb); $tok = -join ($rb | ForEach-Object { $_.ToString('x2') })
    $ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notmatch '^(127|169)' -and $_.PrefixOrigin -ne 'WellKnown' } | Select-Object -First 1).IPAddress
    $bindHost = if ($ip) { $ip } else { '+' }
    $s = @"
`$l = New-Object Net.HttpListener; `$l.Prefixes.Add('http://${bindHost}:$port/')
try { `$l.Start()
while (`$l.IsListening) { `$c = `$l.GetContext(); `$r = `$c.Response
  if (`$c.Request.Url.AbsolutePath -ne '/$tok') { `$r.StatusCode = 404; `$r.Close(); continue }
  `$os = Get-CimInstance Win32_OperatingSystem; `$cpu = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average; `$v = Get-Volume -DriveLetter C
  `$z = Get-CimInstance -Namespace root\wmi MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue | Select-Object -First 1
  `$h = "<html><meta name=viewport content='width=device-width'><meta http-equiv=refresh content=10><body style='font-family:sans-serif;font-size:20px'><h3>`$env:COMPUTERNAME</h3>CPU `$cpu%<br>RAM `$([math]::Round(100-100*`$os.FreePhysicalMemory/`$os.TotalVisibleMemorySize))%<br>C: free `$([math]::Round(`$v.SizeRemaining/1GB,1)) GB<br>Temp `$(if(`$z){[math]::Round(`$z.CurrentTemperature/10-273.15)}else{'n/a'}) C<br>Uptime `$([math]::Round(((Get-Date)-`$os.LastBootUpTime).TotalHours,1)) h<br><small>`$(Get-Date)</small></body></html>"
  `$b = [Text.Encoding]::UTF8.GetBytes(`$h); `$r.ContentType = 'text/html; charset=utf-8'; `$r.OutputStream.Write(`$b, 0, `$b.Length); `$r.Close() }
} finally { try { `$l.Stop(); `$l.Close() } catch { }; Remove-NetFirewallRule -DisplayName 'TechFlex status page $port' -ErrorAction SilentlyContinue; netsh http delete urlacl url=http://${bindHost}:$port/ | Out-Null }
"@
    $p = Join-Path (Get-TfxStateDir) 'status-web.ps1'; Set-Content $p $s -Encoding UTF8
    Invoke-TfxNative netsh "http add urlacl url=http://${bindHost}:$port/ user=`"$env:USERDOMAIN\$env:USERNAME`"" | Out-Null
    New-NetFirewallRule -DisplayName "TechFlex status page $port" -Direction Inbound -Protocol TCP -LocalPort $port -Action Allow -Profile Private -ErrorAction SilentlyContinue | Out-Null
    Start-Process powershell.exe "-NoProfile -WindowStyle Minimized -ExecutionPolicy Bypass -File `"$p`""
    "WARNING: plain HTTP, not encrypted - anyone sniffing this LAN can see the token and status data. Trusted private network only. / אזהרה: HTTP לא מוצפן - מי שמאזין לרשת המקומית רואה את הקוד ואת הנתונים. רשת פרטית מהימנה בלבד."
    "Open on the phone (same Wi-Fi): http://${ip}:$port/$tok  - close the minimized PowerShell window to stop it; the firewall rule and urlacl are removed automatically."
}
Add-TfxPro -Id 'lab-remote-run' -Cat $T -Refs '21,205,216' -Params @('Computers', 'Tool') -En 'Run a read-only Pro check on other PCs (WinRM) - mini fleet console' -He 'הרצת בדיקה לקריאה בלבד על מחשבים אחרים (WinRM)' -Run {
    param($a)
    if (-not $a.Tool) { throw 'Choose a tool: Tool=<pro-id> (read-only, no parameters).' }
    if (-not $a.Computers) { throw 'Choose computers: Computers=PC1,PC2' }
    $f = $script:TfxPro | Where-Object Id -eq $a.Tool; if (-not $f) { throw "Unknown tool $($a.Tool)" }; if ($f.Mode -ne 'read' -or $f.Params.Count) { throw 'Only read-only tools without parameters run remotely.' }
    if ("$($f.Run)" -match '\$PSScriptRoot|OfflineApps|OfflineISOs|OfflineOffice|AiMemory|DriverLibrary') { throw "'$($a.Tool)' depends on local TechFlex files/folders, so it cannot run on a remote PC by itself. Pick a self-contained read-only check, or run TechFlex on that PC." }
    $pro = Split-Path -Parent $PSScriptRoot
    $code = (Get-Content (Join-Path $pro 'pro.ps1') -Raw) -replace '(?s)# ---------- catalog ----------.*$', ''
    $cat = Get-ChildItem (Join-Path $pro 'pro') -Filter *.ps1 | Where-Object { (Get-Content $_.FullName -Raw) -match "-Id '$([regex]::Escape($a.Tool))'" } | Select-Object -First 1
    $code += "`n" + (Get-Content $cat.FullName -Raw)
    $pcs = @("$($a.Computers)" -split '[,; ]+' | Where-Object { $_ } | Select-Object -Unique)
    if (-not $pcs.Count) { throw 'No computer names given.' }
    $r = Invoke-Command -ComputerName $pcs -ThrottleLimit 16 -ScriptBlock { param($c, $id) . ([scriptblock]::Create($c)); Invoke-TfxPro -Id $id } -ArgumentList $code, $a.Tool -ErrorAction SilentlyContinue -ErrorVariable errs
    foreach ($x in $r) { "===== $($x.PSComputerName)"; $x }
    foreach ($e in $errs) { "===== $($e.TargetObject): FAILED - $($e.Exception.Message.Split("`n")[0])" }
}
Add-TfxPro -Id 'lab-bench-post' -Cat $T -Mode change -Refs '205' -Params @('Stage') -En 'Repair bench: post this PC status to the shared bench board (USB/share)' -He 'ספסל תיקונים: עדכון מצב המחשב בלוח המשותף' -Plan 'Write <TechFlex>\bench\<PC>.json with stage (<Stage>: waiting / diagnosing / repairing / testing / ready), health snapshot and time. The board (lab-bench-board) reads every json in that folder.' -Run { param($a); $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $d = Join-Path $root 'bench'; New-Item -ItemType Directory $d -Force | Out-Null; $s = Get-TfxHealthSnapshot; $s.Stage = if ($a.Stage) { $a.Stage } else { 'diagnosing' }; $s.PC = $env:COMPUTERNAME; $s | ConvertTo-Json | Set-Content (Join-Path $d "$env:COMPUTERNAME.json") -Encoding UTF8; "Posted $env:COMPUTERNAME = $($s.Stage)" }
Add-TfxPro -Id 'lab-bench-board' -Cat $T -Refs '205,21' -En 'Repair bench board: every PC that posted its status' -He 'לוח ספסל תיקונים: כל המחשבים שדיווחו' -Run { $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); Get-ChildItem (Join-Path $root 'bench') -Filter *.json -ErrorAction SilentlyContinue | ForEach-Object { $j = Get-Content $_.FullName -Raw | ConvertFrom-Json; [PSCustomObject]@{ PC = $j.PC; Stage = $j.Stage; Updated = $j.Time; FreeGB = $j.FreeGB; DeviceErrors = $j.DeviceErrors; PendingReboot = $j.PendingReboot } } | Sort-Object Stage }

Add-TfxPro -Id 'lab-kb-add' -Cat $T -Mode change -Refs '62' -Params @('Symptom', 'Fix') -En 'Add to the team fix knowledge base (local, on the USB)' -He 'הוספה למאגר התיקונים של הצוות (מקומי, ב-USB)' -Plan 'Append {symptom, fix, model, OS build, date} to <TechFlex>\AiMemory\fixes.json (no customer data; text is redacted)' -Run { param($a); $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $f = Join-Path $root 'AiMemory\fixes.json'; New-Item -ItemType Directory (Split-Path $f) -Force | Out-Null; $l = @(if (Test-Path $f) { (Get-Content $f -Raw | ConvertFrom-Json) | ForEach-Object { $_ } }); $l += [PSCustomObject]@{ Symptom = (ConvertTo-TfxRedacted $a.Symptom); Fix = (ConvertTo-TfxRedacted $a.Fix); Model = (Get-CimInstance Win32_ComputerSystem).Model; Build = (Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'CurrentBuild'); Date = (Get-Date -Format yyyy-MM-dd) }; ConvertTo-Json @($l) -Depth 3 | Set-Content $f -Encoding UTF8; "Saved ($($l.Count) fixes)." }
Add-TfxPro -Id 'lab-kb-search' -Cat $T -Refs '62' -Params @('Query') -En 'Search the team fix knowledge base' -He 'חיפוש במאגר התיקונים של הצוות' -Run { param($a); $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $f = Join-Path $root 'AiMemory\fixes.json'; if (-not (Test-Path $f)) { 'Empty - add with lab-kb-add.'; return }; (Get-Content $f -Raw | ConvertFrom-Json) | ForEach-Object { $_ } | Where-Object { -not $a.Query -or "$($_.Symptom) $($_.Fix) $($_.Model)" -match [regex]::Escape($a.Query) } | Select-Object Date, Model, Symptom, Fix }
Add-TfxPro -Id 'lab-sync-reports' -Cat $T -Mode change -Refs '100' -Params @('Target') -En 'Sync TechFlex reports to a NAS / OneDrive / S3 (rclone) target' -He 'סנכרון דוחות TechFlex ל-NAS / OneDrive / S3' -Plan "Target = a folder or UNC path: robocopy Documents\TechFlex-Reports -> <Target> (copy only)`r`nTarget = remote:path and rclone.exe in OfflineApps: rclone copy (S3, B2, Drive... as configured in rclone)" -Run {
    param($a)
    $src = Get-TfxReportDir
    if ($a.Target -match '^[A-Za-z0-9_\-]+:' -and $a.Target -notmatch '^[A-Za-z]:\\') { $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $rc = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Filter rclone.exe -ErrorAction SilentlyContinue | Select-Object -First 1; if (-not $rc) { 'Put rclone.exe in OfflineApps and run rclone config once.'; return }; Invoke-TfxNative $rc.FullName "copy `"$src`" `"$($a.Target)`" --transfers 8" 7200 }
    else { (Invoke-TfxNative robocopy "`"$src`" `"$($a.Target)`" /E /COPY:DAT /R:1 /W:1 /XO /NFL /NDL /NP" 7200) -split "`r?`n" | Where-Object { $_ -match '^\s+(Files|Bytes)\s*:' } }
}

Add-TfxPro -Id 'lab-plugin-install' -Cat $T -Mode change -Refs '116,26' -Params @('File') -En 'Install a plugin (.ps1 or .tfxpack zip with plugin.json)' -He 'התקנת תוסף (.ps1 או חבילת tfxpack)' -Plan "Check the file with app-ps-ast-check first`r`n.ps1 -> copy to <TechFlex>\plugins`r`n.tfxpack / .zip -> extract to plugins\<name>\ (must contain plugin.json with name, version, entry)`r`nRestart TechFlex to load it" -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $pd = Join-Path $root 'plugins'; New-Item -ItemType Directory $pd -Force | Out-Null
    if ($a.File -match '\.ps1$') { Invoke-TfxPro -Id 'app-ps-ast-check' -Arguments @{ ScriptPath = $a.File }; Copy-Item -LiteralPath $a.File $pd -Force; "Installed $(Split-Path $a.File -Leaf)."; return }
    $tmp = Join-Path $env:TEMP "tfx-plugin-$(Get-Random)"; Copy-Item -LiteralPath $a.File "$tmp.zip"; Expand-Archive "$tmp.zip" $tmp; Remove-Item "$tmp.zip"
    $man = Get-Content (Join-Path $tmp 'plugin.json') -Raw -ErrorAction Stop | ConvertFrom-Json
    Get-ChildItem $tmp -Filter *.ps1 -Recurse | ForEach-Object { Invoke-TfxPro -Id 'app-ps-ast-check' -Arguments @{ ScriptPath = $_.FullName } }
    $dst = Join-Path $pd ($man.name -replace '[^\w\-]', '_'); if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }; Move-Item $tmp $dst
    "Installed plugin $($man.name) $($man.version). Restart TechFlex."
}
Add-TfxPro -Id 'lab-plugins' -Cat $T -Refs '26,116' -En 'Installed plugins and catalog load errors' -He 'תוספים מותקנים ושגיאות טעינה' -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    Get-ChildItem (Join-Path $root 'plugins') -ErrorAction SilentlyContinue | ForEach-Object { if ($_.PSIsContainer) { $m = Get-Content (Join-Path $_.FullName 'plugin.json') -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json; [PSCustomObject]@{ Plugin = $m.name; Version = $m.version; Path = $_.FullName } } else { [PSCustomObject]@{ Plugin = $_.BaseName; Version = ''; Path = $_.FullName } } }
    "Pro tools loaded: $($script:TfxPro.Count)"; if ($script:TfxProLoadErrors) { 'Load errors:'; $script:TfxProLoadErrors }
}
Add-TfxPro -Id 'lab-selftest' -Cat $T -Refs '60' -En 'Self-test of the Pro catalog (ids, plans, parse, redaction)' -He 'בדיקה עצמית של קטלוג Pro' -Run {
    $ids = $script:TfxPro.Id; "Tools: $($ids.Count)  unique: $(@($ids | Sort-Object -Unique).Count)"
    "Change tools without a plan: $(@($script:TfxPro | Where-Object { $_.Mode -eq 'change' -and -not $_.Plan }).Count)"
    "Missing Hebrew name: $(@($script:TfxPro | Where-Object { -not $_.He }).Count)"
    $t = 'PC DESK-1 user a@b.com 10.0.0.5 00-11-22-33-44-55 key ABCDE-ABCDE-ABCDE-ABCDE-ABCDE'
    "Redaction test: $(ConvertTo-TfxRedacted $t)"
    "Load errors: $(@($script:TfxProLoadErrors).Count)"
    $tests = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'tests'; if (Test-Path "$tests\Pro.Tests.ps1") { 'Full tests: powershell -File tests\Pro.Tests.ps1' }
}

Add-TfxPro -Id 'lab-usb-guard' -Cat $T -Refs '45,250' -En 'Technician USB health (free space, file system, write speed, missing folders)' -He 'בריאות ה-USB של הטכנאי (מקום, מערכת קבצים, מהירות)' -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $drive = if ($root -match '^[A-Za-z]:') { $root[0] } else { $null }
    $v = if ($drive) { Get-Volume -DriveLetter $drive -ErrorAction SilentlyContinue } else { $null }
    $disk = if ($drive) { Get-Partition -DriveLetter $drive -ErrorAction SilentlyContinue | Get-Disk -ErrorAction SilentlyContinue } else { $null }
    [PSCustomObject]@{ Drive = $(if ($drive) { "$drive`:" } else { $root }); Bus = $disk.BusType; FileSystem = $v.FileSystem; FreeGB = $(if ($v) { [math]::Round($v.SizeRemaining / 1GB, 1) }); SizeGB = $(if ($v) { [math]::Round($v.Size / 1GB, 1) }); Health = $v.HealthStatus }
    $f = Join-Path $root 'tfx-speed.tmp'
    try {
        $buf = [byte[]]::new(64MB); $sw = [Diagnostics.Stopwatch]::StartNew(); [IO.File]::WriteAllBytes($f, $buf); $w = [math]::Round(64 / [math]::Max($sw.Elapsed.TotalSeconds, 0.001))
        "Write speed: $w MB/s $(if ($w -lt 20) { '(slow - USB 2 port or old stick)' })"
    } catch { "Write speed: could not test ($($_.Exception.Message.Split("`n")[0]))" }
    finally { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
    foreach ($d in 'OfflineApps', 'OfflineISOs', 'OfflineOffice', 'DriverLibrary', 'flows', 'plugins') { [PSCustomObject]@{ Folder = $d; Exists = (Test-Path (Join-Path $root $d)); GB = [math]::Round(((Get-ChildItem (Join-Path $root $d) -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 2) } }
    if ($v -and $v.FileSystem -eq 'FAT32') { 'FAT32 cannot hold files over 4 GB (ISOs!) - use exFAT or NTFS.' }
}
Add-TfxPro -Id 'lab-usb-kit' -Cat $T -Mode change -Refs '250,45' -Params @('TargetDrive') -En 'Build / update a master technician USB kit (copy TechFlex + offline folders)' -He 'בניית/עדכון ערכת USB של טכנאי (העתקת TechFlex ותיקיות)' -Plan "Refuse non-removable / system drives`r`nrobocopy the whole TechFlex folder to <TargetDrive>:\TechFlex (mirror of code, copy-only for Offline* folders, skips files that are already identical)`r`nRun app-offline-checksums on the copy" -Run {
    param($a)
    $d = "$($a.TargetDrive)".TrimEnd(':\'); $disk = Get-Partition -DriveLetter $d -ErrorAction Stop | Get-Disk
    if ($disk.IsSystem -or $disk.IsBoot) { throw 'Refusing: that is the system disk.' }
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $dst = "${d}:\TechFlex"
    Invoke-TfxNative robocopy "`"$root`" `"$dst`" /E /XD .git rust-ui\target /XF piagent.json /COPY:DAT /MT:16 /R:1 /W:1 /XO /NFL /NDL /NP" 86400 | Where-Object { $_ -match '^\s+(Dirs|Files|Bytes|Times)\s*:' }
    "Kit at $dst. Run lab-usb-guard from there to check it."
}
Add-TfxPro -Id 'lab-version' -Cat $T -Refs '45' -En 'Check for a newer TechFlex release on GitHub' -He 'בדיקת גרסה חדשה של TechFlex ב-GitHub' -Run {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $mine = "$((Get-Content (Join-Path $root 'languages\en.json') -Raw -Encoding UTF8 | ConvertFrom-Json).VersionBadge)".TrimStart('v')
    $r = Invoke-RestMethod 'https://api.github.com/repos/dor2500/TechFlex-Toolkit/releases/latest' -Headers @{ 'User-Agent' = 'TechFlex' } -TimeoutSec 15
    $latest = $r.tag_name.TrimStart('v'); "This copy: $mine  Latest release: $latest ($($r.published_at))"
    $mv = $null; $lv = $null; [void][version]::TryParse($mine, [ref]$mv); [void][version]::TryParse($latest, [ref]$lv)
    if ($mv -and $lv -and $lv -gt $mv) { "Update available: $($r.html_url)" } else { 'Up to date (or newer than the last release).' }
}
Add-TfxPro -Id 'lab-redact' -Cat $T -Refs '126' -Params @('Text') -En 'Redact text (mask names, IPs, MACs, emails, keys) for sharing' -He 'הסתרת מידע בטקסט (שמות, כתובות, מפתחות) לשיתוף' -Run { param($a); ConvertTo-TfxRedacted "$($a.Text)" }

Add-TfxPro -Id 'lab-local-ai' -Cat $T -Refs '23' -En 'Local AI servers on this PC (Ollama, LM Studio, llama.cpp) for Pi offline' -He 'שרתי AI מקומיים במחשב (Ollama, ‏LM Studio, ‏llama.cpp) עבור Pi' -Run {
    foreach ($s in @(@{ N = 'Ollama'; U = 'http://127.0.0.1:11434/v1/models' }, @{ N = 'LM Studio'; U = 'http://127.0.0.1:1234/v1/models' }, @{ N = 'llama.cpp server'; U = 'http://127.0.0.1:8080/v1/models' }, @{ N = 'Jan'; U = 'http://127.0.0.1:1337/v1/models' })) {
        $m = try { (Invoke-RestMethod $s.U -TimeoutSec 2).data.id -join ', ' } catch { $null }
        [PSCustomObject]@{ Server = $s.N; Running = [bool]$m; Models = $m }
    }
    'Running servers appear in Pi Agent as "Local AI (offline)" (press Re-check) - no internet or key needed. Portable: put llama-server.exe + a .gguf model in OfflineApps\llama and start it with lab-local-ai-start.'
}
Add-TfxPro -Id 'lab-local-ai-start' -Cat $T -Mode launch -Refs '23' -En 'Start a portable llama.cpp server from the USB (OfflineApps\llama)' -He 'הפעלת שרת llama.cpp נייד מה-USB' -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $d = Join-Path $root 'OfflineApps\llama'
    $exe = Get-ChildItem $d -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1; $gguf = Get-ChildItem $d -Recurse -Filter *.gguf -ErrorAction SilentlyContinue | Sort-Object Length | Select-Object -First 1
    if (-not $exe -or -not $gguf) { "Put llama-server.exe (github.com/ggml-org/llama.cpp releases) and a small .gguf model (for example a 3-4B instruct, Q4) in $d."; return }
    Start-Process $exe.FullName "-m `"$($gguf.FullName)`" --port 8080 -c 8192" -WindowStyle Minimized; "Started with $($gguf.Name) on port 8080. Pi Agent will list 'Local AI'."
}
Add-TfxPro -Id 'lab-pxe' -Cat $T -Mode launch -Refs '20' -En 'PXE network boot server (starts iVentoy / Serva from OfflineApps)' -He 'שרת אתחול רשת PXE (מפעיל iVentoy/Serva מ-OfflineApps)' -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $x = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Include 'iVentoy_64.exe', 'iventoy*.exe', 'Serva*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $x) { 'Put iVentoy (www.iventoy.com, free) or Serva in OfflineApps. iVentoy boots any ISO from OfflineISOs over the LAN with PXE.'; return }
    Start-Process $x.FullName -WorkingDirectory $x.DirectoryName; "Started $($x.Name). In iVentoy set the ISO folder to $(Join-Path $root 'OfflineISOs') and press Start."
}
Add-TfxPro -Id 'lab-winpe-build' -Cat $T -Mode change -Refs '22' -Params @('TargetDrive') -En 'Build a WinPE rescue USB that starts TechFlex (needs Windows ADK + WinPE add-on)' -He 'בניית USB חילוץ WinPE שמפעיל את TechFlex (דורש ADK)' -Plan "Needs the Windows ADK and WinPE add-on installed (not downloaded here)`r`ncopype amd64 %TEMP%\tfx-winpe; add WinPE-WMI, NetFx, Scripting, PowerShell, StorageWMI, DismCmdlets optional components`r`nCopy TechFlex into X:\TechFlex and set startnet.cmd to start it`r`nMakeWinPEMedia /UFD <TargetDrive>: (FORMATS that USB drive)" -Run {
    param($a)
    $adk = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit"; $pe = "$adk\Windows Preinstallation Environment"
    if (-not (Test-Path "$pe\amd64")) { 'Install Windows ADK + WinPE add-on first (learn.microsoft.com/windows-hardware/get-started/adk-install).'; return }
    $d = "$($a.TargetDrive)".TrimEnd(':\'); $disk = Get-Partition -DriveLetter $d -ErrorAction Stop | Get-Disk; if ($disk.BusType -ne 'USB' -or $disk.IsSystem) { throw 'Target must be a non-system USB drive.' }
    $w = Join-Path $env:TEMP 'tfx-winpe'; if (Test-Path $w) { Remove-Item $w -Recurse -Force }
    $env:WinPERoot = $pe; $env:OSCDImgRoot = "$adk\Deployment Tools\amd64\Oscdimg"; $dism = "$adk\Deployment Tools\amd64\DISM\dism.exe"
    Invoke-TfxNative cmd.exe "/c `"$pe\copype.cmd`" amd64 `"$w`"" 600 | Select-Object -Last 2
    $mnt = "$w\mount"; Invoke-TfxNative $dism "/Mount-Image /ImageFile:`"$w\media\sources\boot.wim`" /Index:1 /MountDir:`"$mnt`"" 900 | Out-Null
    foreach ($oc in 'WinPE-WMI', 'WinPE-NetFx', 'WinPE-Scripting', 'WinPE-PowerShell', 'WinPE-StorageWMI', 'WinPE-DismCmdlets', 'WinPE-SecureStartup') { Invoke-TfxNative $dism "/Image:`"$mnt`" /Add-Package /PackagePath:`"$pe\amd64\WinPE_OCs\$oc.cab`"" 900 | Out-Null; "Added $oc" }
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    Invoke-TfxNative robocopy "`"$root`" `"$mnt\TechFlex`" /E /XD .git rust-ui OfflineISOs OfflineOffice OfflineApps /NFL /NDL /NP" 1800 | Out-Null
    "wpeinit`r`npowershell -NoProfile -ExecutionPolicy Bypass -STA -File X:\TechFlex\TechFlex-Toolkit.ps1" | Set-Content "$mnt\Windows\System32\startnet.cmd" -Encoding ASCII
    Invoke-TfxNative $dism "/Unmount-Image /MountDir:`"$mnt`" /Commit" 900 | Out-Null
    Invoke-TfxNative cmd.exe "/c echo Y| `"$pe\MakeWinPEMedia.cmd`" /UFD `"$w`" ${d}:" 1800 | Select-Object -Last 3
}
Add-TfxPro -Id 'lab-wtg' -Cat $T -Mode change -Refs '146' -Params @('DiskNumber', 'ImageFile', 'Index') -En 'Windows on an external SSD (To-Go style: apply image + boot files)' -He 'Windows על SSD חיצוני (בסגנון To-Go)' -Plan "ERASES disk <DiskNumber> (must be USB, not system): GPT, 300 MB EFI (FAT32) + Windows (NTFS)`r`nDISM /Apply-Image <ImageFile> (install.wim/esd from OfflineISOs) /Index:<Index default 1>`r`nbcdboot <win>\Windows /s <efi>: /f UEFI`r`nSAN policy 4 + no Windows Update drivers recommended; Microsoft no longer supports Windows To Go officially" -Run {
    param($a)
    $disk = Get-Disk -Number ([int]$a.DiskNumber); if ($disk.BusType -ne 'USB' -or $disk.IsSystem -or $disk.IsBoot) { throw "Refusing: disk $($a.DiskNumber) is $($disk.BusType) / system." }
    Clear-Disk -Number $disk.Number -RemoveData -RemoveOEM -Confirm:$false -ErrorAction SilentlyContinue; Initialize-Disk -Number $disk.Number -PartitionStyle GPT -ErrorAction SilentlyContinue
    $efi = New-Partition -DiskNumber $disk.Number -Size 300MB -GptType '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}' -AssignDriveLetter; Format-Volume -Partition $efi -FileSystem FAT32 -NewFileSystemLabel SYSTEM -Confirm:$false | Out-Null
    $win = New-Partition -DiskNumber $disk.Number -UseMaximumSize -AssignDriveLetter; Format-Volume -Partition $win -FileSystem NTFS -NewFileSystemLabel WindowsToGo -Confirm:$false | Out-Null
    $e = (Get-Partition -DiskNumber $disk.Number -PartitionNumber $efi.PartitionNumber).DriveLetter; $w = (Get-Partition -DiskNumber $disk.Number -PartitionNumber $win.PartitionNumber).DriveLetter
    Invoke-TfxNative dism "/Apply-Image /ImageFile:`"$($a.ImageFile)`" /Index:$(if ($a.Index) { $a.Index } else { 1 }) /ApplyDir:${w}:\" 7200 | Select-Object -Last 2
    "<?xml version='1.0' encoding='utf-8'?><unattend xmlns='urn:schemas-microsoft-com:unattend'><settings pass='offlineServicing'><component name='Microsoft-Windows-PartitionManager' processorArchitecture='amd64' publicKeyToken='31bf3856ad364e35' language='neutral' versionScope='nonSxS'><SanPolicy>4</SanPolicy></component></settings></unattend>" | Set-Content "${w}:\san_policy.xml" -Encoding UTF8
    Invoke-TfxNative dism "/Image:${w}:\ /Apply-Unattend:${w}:\san_policy.xml" 600 | Out-Null
    Invoke-TfxNative bcdboot "${w}:\Windows /s ${e}: /f UEFI" | Select-Object -Last 1
    "Done. Boot the target PC from this SSD (boot menu key: lab-field-manual)."
}
Add-TfxPro -Id 'lab-sam-offline' -Cat $T -Mode change -Refs '345' -Params @('WindowsDrive') -En 'Offline: enable + unlock built-in Administrator of another Windows (WinPE / other disk)' -He 'לא מקוון: הפעלה ושחרור של מנהל המערכת המובנה ב-Windows אחר' -Plan "Only for a Windows that is NOT running (from WinPE or a disk connected to another PC)`r`nBack up <WindowsDrive>:\Windows\System32\config\SAM to SAM.tfxbak`r`nreg load HKLM\TFXSAM SAM; in Domains\Account\Users\000001F4 'F' value clear the 'account disabled' (0x0001) and 'locked' flags (offset 0x38)`r`nreg unload. The account password is NOT changed: if Administrator has an unknown password, this does not bypass it." -Run {
    param($a)
    $d = "$($a.WindowsDrive)".TrimEnd(':\'); if ("${d}:" -eq $env:SystemDrive) { throw 'This is the running Windows - use sec-user-unlock instead.' }
    $sam = "${d}:\Windows\System32\config\SAM"; if (-not (Test-Path $sam)) { throw "No SAM at $sam" }
    Copy-Item $sam "$sam.tfxbak-$(Get-Date -Format yyyyMMddHHmm)" -Force
    Invoke-TfxNative reg "load HKLM\TFXSAM `"$sam`"" | Out-Null
    try {
        $k = 'HKLM:\TFXSAM\SAM\Domains\Account\Users\000001F4'
        if (-not (Test-Path $k)) { throw 'Cannot read SAM (run as SYSTEM or from WinPE: SAM key needs SYSTEM rights).' }
        $f = [byte[]](Get-ItemProperty $k).F; $before = [BitConverter]::ToUInt16($f, 0x38)
        $flags = $before -band (-bnot 0x0001) -band (-bnot 0x0400); $bb = [BitConverter]::GetBytes([uint16]$flags); $f[0x38] = $bb[0]; $f[0x39] = $bb[1]
        Set-ItemProperty $k F $f -Type Binary; "Administrator flags 0x{0:X4} -> 0x{1:X4} (enabled, unlocked)." -f $before, $flags
    } finally { [gc]::Collect(); Invoke-TfxNative reg 'unload HKLM\TFXSAM' | Out-Null }
}
Add-TfxPro -Id 'lab-safe-change' -Cat $T -Mode change -Refs '106' -Params @('Tool', 'Check') -En 'Safe change: snapshot, run a fix, verify, auto-rollback if worse' -He 'שינוי בטוח: צילום מצב, תיקון, בדיקה וחזרה אוטומטית אם החמיר' -Plan "Closest feasible part of the 'digital twin' idea (no VM clone of the live PC):`r`n1. System restore point + export of HKLM\SOFTWARE and HKLM\SYSTEM\CurrentControlSet\Services + health snapshot`r`n2. Run the change tool <Tool>`r`n3. Run read-only <Check> (default lab-after) and compare: if device errors, stopped auto services or DNS got worse, re-import the registry exports and say so (a restart may be needed); the restore point stays as a second way back" -Run {
    param($a)
    $f = $script:TfxPro | Where-Object Id -eq $a.Tool; if (-not $f) { throw "Unknown tool $($a.Tool)" }; if ($f.Mode -ne 'change') { throw 'Tool must be a change tool.' }; if ($f.Params.Count) { throw 'Tool takes parameters; run it directly so its inputs are not empty.' }
    $check = if ($a.Check) { $a.Check } else { 'lab-after' }; $cf = $script:TfxPro | Where-Object Id -eq $check; if (-not $cf -or $cf.Mode -ne 'read' -or $cf.Params.Count) { throw 'Check must be a read-only tool without parameters.' }
    $d = Join-Path (Get-TfxStateDir) "safe-$(Get-Date -Format yyyyMMdd-HHmmss)"; New-Item -ItemType Directory $d | Out-Null
    try { Checkpoint-Computer -Description "TechFlex before $($a.Tool)" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop; 'Restore point created.' } catch { "Restore point: $($_.Exception.Message.Split("`n")[0])" }
    Invoke-TfxNative reg "export HKLM\SOFTWARE `"$d\software.reg`" /y" 600 | Out-Null; Invoke-TfxNative reg "export HKLM\SYSTEM\CurrentControlSet\Services `"$d\services.reg`" /y" 600 | Out-Null
    $before = Get-TfxHealthSnapshot
    "--- running $($a.Tool)"; Invoke-TfxPro -Id $a.Tool
    "--- check $check"; Invoke-TfxPro -Id $check
    $after = Get-TfxHealthSnapshot
    $worse = @(foreach ($k in 'DeviceErrors', 'AutoServicesStopped') { if ($after[$k] -gt $before[$k]) { "$k $($before[$k]) -> $($after[$k])" } }); if ($before.DnsMs -ge 0 -and ($after.DnsMs -lt 0)) { $worse += 'DNS stopped resolving' }
    if ($worse) { "WORSE: $($worse -join '; ') - rolling back registry"; Invoke-TfxNative reg "import `"$d\services.reg`"" 600 | Out-Null; Invoke-TfxNative reg "import `"$d\software.reg`"" 600 | Out-Null; 'Rolled back. Restart, then check again; System Restore point is also available.' }
    else { "No regression detected. Snapshot kept in $d." }
}
Add-TfxPro -Id 'lab-explorer-menu' -Cat $T -Mode change -Refs '118,127' -En 'Add "Analyze with TechFlex" to the Explorer right-click menu (.dmp .evtx .log .msi .exe .xml .ps1)' -He 'הוספת "ניתוח עם TechFlex" לתפריט הקליק הימני' -Plan "For the current user only (HKCU\Software\Classes\SystemFileAssociations\<ext>\shell\TechFlexAnalyze): command = powershell -NoExit -File <TechFlex>\TechFlex-Toolkit.ps1 -Pro lab-file-analyze -ProArgs `"File=%1`"`r`nTechFlex must stay at its current path. Remove with lab-explorer-menu-off." -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $main = Join-Path $root 'TechFlex-Toolkit.ps1'
    foreach ($x in '.dmp', '.evtx', '.log', '.msi', '.exe', '.xml', '.ps1') {
        $k = "HKCU:\Software\Classes\SystemFileAssociations\$x\shell\TechFlexAnalyze"; New-Item "$k\command" -Force | Out-Null
        Set-ItemProperty $k '(default)' 'Analyze with TechFlex'; Set-ItemProperty $k Icon 'imageres.dll,-5302'
        Set-ItemProperty "$k\command" '(default)' "powershell.exe -NoProfile -NoExit -ExecutionPolicy Bypass -File `"$main`" -Pro lab-file-analyze -ProArgs `"File=%1`""
    }
    'Added. On Windows 11 it is under "Show more options" (Shift+F10).'
}
Add-TfxPro -Id 'lab-explorer-menu-off' -Cat $T -Mode change -Refs '118' -En 'Remove "Analyze with TechFlex" from the Explorer menu' -He 'הסרת "ניתוח עם TechFlex" מתפריט הקליק הימני' -Plan 'Delete HKCU\Software\Classes\SystemFileAssociations\<ext>\shell\TechFlexAnalyze for all extensions' -Run { foreach ($x in '.dmp', '.evtx', '.log', '.msi', '.exe', '.xml', '.ps1') { Remove-Item "HKCU:\Software\Classes\SystemFileAssociations\$x\shell\TechFlexAnalyze" -Recurse -Force -ErrorAction SilentlyContinue }; 'Removed.' }

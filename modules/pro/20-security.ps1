# Pro catalog: security (part 1)
$T = 'security'

Add-TfxPro -Id 'sec-bitlocker' -Cat $T -Refs '6,183,369,433' -En 'BitLocker status of every volume (suspended, cipher, protectors)' -He 'מצב BitLocker בכל הכוננים (מושהה, הצפנה, מגנים)' -Run {
    Get-BitLockerVolume -ErrorAction SilentlyContinue | ForEach-Object {
        [PSCustomObject]@{ Drive = $_.MountPoint; Type = $_.VolumeType; Status = $_.VolumeStatus; Protection = $_.ProtectionStatus; Encrypted = "$($_.EncryptionPercentage)%"; Method = $_.EncryptionMethod; AutoUnlock = $_.AutoUnlockEnabled; Protectors = (($_.KeyProtector.KeyProtectorType) -join ', ')
            Note = if ($_.VolumeStatus -ne 'FullyDecrypted' -and $_.ProtectionStatus -eq 'Off') { 'SUSPENDED - run sec-bitlocker-resume' } elseif ($_.KeyProtector.KeyProtectorType -notcontains 'RecoveryPassword' -and $_.VolumeStatus -ne 'FullyDecrypted') { 'No recovery password protector!' } else { '' } }
    }
    'Escrow hints (AD / Entra backup events):'; Get-TfxEvents -Log 'Microsoft-Windows-BitLocker/BitLocker Management' -Ids 845, 846, 784 -Days 365 -Max 5
}

Add-TfxPro -Id 'sec-bitlocker-keys' -Cat $T -Mode change -Sensitive -Refs '6,433,155' -Params @('Folder') -En 'Back up BitLocker recovery keys to a folder (USB)' -He 'גיבוי מפתחות שחזור BitLocker לתיקייה (USB)' -Plan 'Write every RecoveryPassword + KeyProtectorId to <Folder>\BitLocker-<PC>-<date>.txt (default: Documents\TechFlex-Reports). The file contains secrets: keep the USB safe.' -Run {
    param($a)
    $dir = if ($a.Folder) { $a.Folder } else { Get-TfxReportDir }
    $f = Join-Path $dir ("BitLocker-{0}-{1:yyyyMMdd-HHmm}.txt" -f $env:COMPUTERNAME, (Get-Date))
    $lines = foreach ($v in Get-BitLockerVolume) { foreach ($k in $v.KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword') { "$($v.MountPoint)`tID $($k.KeyProtectorId)`t$($k.RecoveryPassword)" } }
    if (-not $lines) { 'No recovery passwords found (BitLocker off, or no RecoveryPassword protector).'; return }
    Set-Content -LiteralPath $f -Value (@("TechFlex BitLocker key backup - $env:COMPUTERNAME - $(Get-Date)") + $lines) -Encoding UTF8
    "Saved $(@($lines).Count) key(s) to $f"
}

Add-TfxPro -Id 'sec-bitlocker-resume' -Cat $T -Mode change -Refs '183' -En 'Resume suspended BitLocker protection' -He 'חידוש הגנת BitLocker מושהית' -Plan 'Resume-BitLocker on every volume with ProtectionStatus Off and VolumeStatus not FullyDecrypted' -Run {
    Get-BitLockerVolume | Where-Object { $_.ProtectionStatus -eq 'Off' -and $_.VolumeStatus -ne 'FullyDecrypted' } | ForEach-Object { Resume-BitLocker -MountPoint $_.MountPoint | Out-Null; "$($_.MountPoint) resumed" }
}

Add-TfxPro -Id 'sec-bitlocker-rotate' -Cat $T -Mode change -Sensitive -Refs '286,364' -Params @('Drive') -En 'Rotate BitLocker recovery password' -He 'החלפת סיסמת שחזור של BitLocker' -Plan "Add a new RecoveryPassword protector to <Drive> (default C:)`r`nRemove the old RecoveryPassword protectors`r`nShow the new key once - back it up (sec-bitlocker-keys)" -Run {
    param($a)
    $d = if ($a.Drive) { $a.Drive.TrimEnd('\') } else { 'C:' }
    $old = (Get-BitLockerVolume -MountPoint $d).KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword'
    $new = Add-BitLockerKeyProtector -MountPoint $d -RecoveryPasswordProtector
    $nk = ($new.KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword' | Where-Object { $old.KeyProtectorId -notcontains $_.KeyProtectorId })
    foreach ($o in $old) { Remove-BitLockerKeyProtector -MountPoint $d -KeyProtectorId $o.KeyProtectorId | Out-Null }
    "New recovery key for ${d}: $($nk.RecoveryPassword) (ID $($nk.KeyProtectorId)). Removed $(@($old).Count) old key(s)."
    if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { try { Backup-BitLockerKeyProtector -MountPoint $d -KeyProtectorId $nk.KeyProtectorId | Out-Null; 'Backed up to AD.' } catch { } }
    try { BackupToAAD-BitLockerKeyProtector -MountPoint $d -KeyProtectorId $nk.KeyProtectorId -ErrorAction Stop | Out-Null; 'Backed up to Entra ID.' } catch { }
}

Add-TfxPro -Id 'sec-bitlocker-prebios' -Cat $T -Mode change -Refs '353,6' -En 'Prepare for BIOS update (key check, suspend 1 reboot, power check)' -He 'הכנה לעדכון BIOS (מפתח, השהיה לאתחול אחד, חשמל)' -Plan "Check AC power and battery > 30%`r`nCheck a recovery password protector exists`r`nSuspend-BitLocker -MountPoint C: -RebootCount 1" -Run {
    $b = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    if ($b) { "Battery $($b.EstimatedChargeRemaining)% / on AC: $($b.BatteryStatus -eq 2)"; if ($b.EstimatedChargeRemaining -lt 30 -or $b.BatteryStatus -ne 2) { throw 'Plug in the charger and charge above 30% first.' } }
    $v = Get-BitLockerVolume -MountPoint C: -ErrorAction SilentlyContinue
    if (-not $v -or $v.VolumeStatus -eq 'FullyDecrypted') { 'C: is not encrypted. Safe to update BIOS.'; return }
    if (-not ($v.KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword')) { throw 'No recovery password on C:. Add one before flashing.' }
    Suspend-BitLocker -MountPoint C: -RebootCount 1 | Out-Null
    'BitLocker suspended for one reboot. Back up the key (sec-bitlocker-keys), then flash the BIOS.'
}

Add-TfxPro -Id 'sec-bitlocker-pin' -Cat $T -Mode change -Refs '275' -Params @('PIN') -Sensitive -En 'BitLocker TPM + pre-boot PIN' -He 'BitLocker עם TPM וקוד PIN לפני אתחול' -Plan "HKLM\SOFTWARE\Policies\Microsoft\FVE UseAdvancedStartup=1, UseTPMPIN=1, UseEnhancedPin=1`r`nAdd-BitLockerKeyProtector C: -TpmAndPinProtector" -Run {
    param($a)
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\FVE'; New-Item $k -Force | Out-Null
    foreach ($n in 'UseAdvancedStartup', 'UseTPMPIN', 'UseEnhancedPin') { Set-ItemProperty $k -Name $n -Value 1 -Type DWord }
    Set-ItemProperty $k -Name UseTPMPIN -Value 2 -Type DWord
    $pin = ConvertTo-SecureString $a.PIN -AsPlainText -Force
    Add-BitLockerKeyProtector -MountPoint C: -TpmAndPinProtector -Pin $pin | Out-Null
    'TPM+PIN protector added. The PIN is asked at every boot.'
}

Add-TfxPro -Id 'sec-tpm' -Cat $T -Refs '6,318,214' -En 'TPM status, version and attestation readiness' -He 'מצב TPM, גרסה ומוכנות לאימות' -Run {
    try { Get-Tpm | Select-Object TpmPresent, TpmReady, TpmEnabled, TpmActivated, TpmOwned, ManufacturerIdTxt, ManufacturerVersion, LockedOut } catch { $_.Exception.Message }
    Get-CimInstance -Namespace root\cimv2\Security\MicrosoftTpm Win32_Tpm -ErrorAction SilentlyContinue | Select-Object SpecVersion, PhysicalPresenceVersionInfo
    try { $ek = Get-TpmEndorsementKeyInfo -ErrorAction Stop; "EK certificates: $(@($ek.ManufacturerCertificates).Count + @($ek.AdditionalCertificates).Count)  (0 = Autopilot self-deploy may fail)" } catch { }
    Invoke-TfxNative tpmtool 'getdeviceinformation'
}

Add-TfxPro -Id 'sec-persistence' -Cat $T -Refs '13,422,104,311,176' -En 'Persistence audit (tasks, Run keys, Winlogon, IFEO, WMI, services)' -He 'בדיקת התמדה (משימות, Run, ‏Winlogon, ‏IFEO, ‏WMI, שירותים)' -Run {
    'Run / RunOnce:'
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') {
        $p = Get-ItemProperty $k -ErrorAction SilentlyContinue
        if ($p) { $p.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { $exe = Get-TfxExePath $_.Value; [PSCustomObject]@{ Key = ($k -replace 'SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\', ''); Name = $_.Name; Signer = Get-TfxSigned $exe; Suspicious = ($exe -match '\\(Temp|AppData\\Roaming|ProgramData|Users\\Public)\\'); Command = $_.Value } } }
    }
    'Winlogon Shell / Userinit (should be explorer.exe / userinit.exe):'
    Get-TfxRegReport @(@{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name = 'Shell'; Good = 'explorer.exe' }, @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name = 'Userinit'; Good = 'C:\Windows\system32\userinit.exe,' }, @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows'; Name = 'AppInit_DLLs'; Good = '' })
    'IFEO debuggers (hijacks):'
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options' -ErrorAction SilentlyContinue | ForEach-Object { $d = (Get-ItemProperty $_.PSPath).Debugger; if ($d) { [PSCustomObject]@{ Image = $_.PSChildName; Debugger = $d } } }
    'Accessibility binaries (login-screen backdoor check):'
    foreach ($b in 'sethc.exe', 'utilman.exe', 'osk.exe', 'magnify.exe', 'narrator.exe', 'displayswitch.exe') { [PSCustomObject]@{ File = $b; Signer = Get-TfxSigned (Join-Path $env:SystemRoot "System32\$b") } }
    'WMI event subscriptions:'
    Get-CimInstance -Namespace root\subscription -ClassName __EventFilter -ErrorAction SilentlyContinue | Where-Object Name -ne 'SCM Event Log Filter' | Select-Object Name, Query
    Get-CimInstance -Namespace root\subscription -ClassName CommandLineEventConsumer -ErrorAction SilentlyContinue | Select-Object Name, CommandLineTemplate
    'Non-Microsoft scheduled tasks:'
    Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskPath -notmatch '^\\Microsoft\\' -and $_.State -ne 'Disabled' } | ForEach-Object { $x = $_.Actions | Select-Object -First 1; $exe = Get-TfxExePath "$($x.Execute)"; [PSCustomObject]@{ Task = "$($_.TaskPath)$($_.TaskName)"; Signer = Get-TfxSigned $exe; Run = "$($x.Execute) $($x.Arguments)".Trim() } }
    'Unquoted service paths with spaces:'
    Get-CimInstance Win32_Service | Where-Object { $_.PathName -and $_.PathName -notmatch '^"' -and $_.PathName -match '^[^"]+\s[^"]*\.exe' -and $_.PathName -notmatch '^C:\\Windows\\' } | Select-Object Name, PathName
}

Add-TfxPro -Id 'sec-autoruns-signed' -Cat $T -Refs '385,236' -En 'Signature check of every startup item and service' -He 'בדיקת חתימה לכל פריט הפעלה ושירות' -Run {
    $rows = [System.Collections.Generic.List[object]]::new()
    Get-CimInstance Win32_StartupCommand | ForEach-Object { $e = Get-TfxExePath $_.Command; $rows.Add([PSCustomObject]@{ Kind = 'Startup'; Name = $_.Name; Signer = Get-TfxSigned $e; Path = $e }) }
    Get-CimInstance Win32_Service | Where-Object { $_.StartMode -eq 'Auto' } | ForEach-Object { $e = Get-TfxExePath $_.PathName; $s = Get-TfxSigned $e; if ($s -ne 'Microsoft') { $rows.Add([PSCustomObject]@{ Kind = 'Service'; Name = $_.Name; Signer = $s; Path = $e }) } }
    $rows | Sort-Object @{ e = { switch ($_.Signer) { 'MISSING' { 0 } 'UNSIGNED' { 1 } 'UNKNOWN' { 2 } 'Signed' { 3 } default { 4 } } } }, Name
    "Unsigned or missing: $(@($rows | Where-Object Signer -in 'UNSIGNED', 'MISSING').Count)"
}

Add-TfxPro -Id 'sec-baseline-save' -Cat $T -Refs '376,40' -En 'Save a clean handover baseline (services, tasks, startup, apps)' -He 'שמירת תמונת מצב נקייה במסירה (שירותים, משימות, הפעלה, תוכנות)' -Run {
    $b = [ordered]@{
        Created = (Get-Date).ToString('s'); PC = $env:COMPUTERNAME
        Services = @(Get-CimInstance Win32_Service | ForEach-Object { "$($_.Name)|$($_.StartMode)|$($_.PathName)" })
        Tasks = @(Get-ScheduledTask | Where-Object TaskPath -notmatch '^\\Microsoft\\' | ForEach-Object { "$($_.TaskPath)$($_.TaskName)|$($_.State)" })
        Startup = @(Get-CimInstance Win32_StartupCommand | ForEach-Object { "$($_.Location)|$($_.Name)|$($_.Command)" })
        Apps = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName | ForEach-Object { "$($_.DisplayName)|$($_.DisplayVersion)" } | Sort-Object -Unique)
        Drivers = @(Get-CimInstance Win32_PnPSignedDriver | Where-Object DeviceName | ForEach-Object { "$($_.DeviceName)|$($_.DriverVersion)" } | Sort-Object -Unique)
    }
    $f = Join-Path (Get-TfxReportDir) ("baseline-{0}-{1:yyyyMMdd-HHmm}.tfx.json" -f $env:COMPUTERNAME, (Get-Date))
    $b | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $f -Encoding UTF8
    Copy-Item $f (Join-Path (Get-TfxStateDir) 'baseline-last.tfx.json') -Force
    "Baseline saved: $f ($($b.Services.Count) services, $($b.Tasks.Count) tasks, $($b.Startup.Count) startup, $($b.Apps.Count) apps)"
}

Add-TfxPro -Id 'sec-baseline-diff' -Cat $T -Refs '376,40,251' -Params @('BaselineFile') -En 'Compare this PC with a saved baseline' -He 'השוואת המחשב לתמונת מצב שמורה' -Run {
    param($a)
    $f = if ($a.BaselineFile) { $a.BaselineFile } else { Join-Path (Get-TfxStateDir) 'baseline-last.tfx.json' }
    if (-not (Test-Path $f)) { 'No baseline yet. Run sec-baseline-save first (or give a file from another PC).'; return }
    $old = Get-Content $f -Raw | ConvertFrom-Json
    $now = @{
        Services = @(Get-CimInstance Win32_Service | ForEach-Object { "$($_.Name)|$($_.StartMode)|$($_.PathName)" })
        Tasks = @(Get-ScheduledTask | Where-Object TaskPath -notmatch '^\\Microsoft\\' | ForEach-Object { "$($_.TaskPath)$($_.TaskName)|$($_.State)" })
        Startup = @(Get-CimInstance Win32_StartupCommand | ForEach-Object { "$($_.Location)|$($_.Name)|$($_.Command)" })
        Apps = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName | ForEach-Object { "$($_.DisplayName)|$($_.DisplayVersion)" } | Sort-Object -Unique)
        Drivers = @(Get-CimInstance Win32_PnPSignedDriver | Where-Object DeviceName | ForEach-Object { "$($_.DeviceName)|$($_.DriverVersion)" } | Sort-Object -Unique)
    }
    "Baseline from $($old.Created) on $($old.PC)"
    foreach ($k in 'Startup', 'Tasks', 'Services', 'Apps', 'Drivers') {
        $c = Compare-Object @($old.$k) @($now[$k])
        foreach ($d in $c) { [PSCustomObject]@{ Area = $k; Change = if ($d.SideIndicator -eq '=>') { 'ADDED' } else { 'REMOVED' }; Item = $d.InputObject } }
    }
}

Add-TfxPro -Id 'sec-compliance' -Cat $T -Refs '44,319,99' -En 'Security baseline score (CIS-style) + HTML proof' -He 'ציון אבטחה בסגנון CIS ודוח HTML' -Run {
    $r = [System.Collections.Generic.List[object]]::new()
    $add = { param($n, $ok, $v) $r.Add([PSCustomObject]@{ Control = $n; Pass = [bool]$ok; Value = "$v" }) }
    $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
    & $add 'Defender real-time protection' ($mp.RealTimeProtectionEnabled) $mp.RealTimeProtectionEnabled
    & $add 'Defender signatures < 3 days' ($mp -and $mp.AntivirusSignatureAge -lt 3) "$($mp.AntivirusSignatureAge) days"
    foreach ($p in Get-NetFirewallProfile) { & $add "Firewall $($p.Name)" ($p.Enabled) $p.Enabled }
    & $add 'UAC enabled' ((Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA') -eq 1) (Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA')
    & $add 'SMBv1 server off' (-not (Get-SmbServerConfiguration -ErrorAction SilentlyContinue).EnableSMB1Protocol) (Get-SmbServerConfiguration -ErrorAction SilentlyContinue).EnableSMB1Protocol
    $rdp = Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' 'fDenyTSConnections'
    & $add 'RDP off or NLA on' ($rdp -eq 1 -or (Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' 'UserAuthentication') -eq 1) "deny=$rdp"
    $sb = try { Confirm-SecureBootUEFI -ErrorAction Stop } catch { $false }
    & $add 'Secure Boot' $sb $sb
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard Win32_DeviceGuard -ErrorAction SilentlyContinue
    & $add 'Memory integrity (HVCI)' ($dg.SecurityServicesRunning -contains 2) (($dg.SecurityServicesRunning) -join ',')
    & $add 'Credential Guard' ($dg.SecurityServicesRunning -contains 1) ''
    $bl = Get-BitLockerVolume -MountPoint C: -ErrorAction SilentlyContinue
    & $add 'BitLocker on C:' ($bl.ProtectionStatus -eq 'On') $bl.ProtectionStatus
    & $add 'LSA protection (RunAsPPL)' ((Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'RunAsPPL') -ge 1) (Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' 'RunAsPPL')
    & $add 'WDigest plaintext off' ((Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest' 'UseLogonCredential') -ne 1) ''
    $hf = Get-HotFix -ErrorAction SilentlyContinue | Where-Object InstalledOn | Sort-Object InstalledOn -Descending | Select-Object -First 1
    & $add 'OS patched in last 45 days' ($hf -and $hf.InstalledOn -gt (Get-Date).AddDays(-45)) $hf.InstalledOn
    & $add 'Guest account disabled' (-not (Get-LocalUser -Name Guest -ErrorAction SilentlyContinue).Enabled) ''
    $score = [math]::Round(100 * @($r | Where-Object Pass).Count / $r.Count)
    $r
    "Score: $score% ($(@($r | Where-Object Pass).Count)/$($r.Count))"
    $html = "<html><meta charset='utf-8'><body style='font-family:Segoe UI'><h2>Endpoint security proof - $env:COMPUTERNAME</h2><p>$(Get-Date) - score <b>$score%</b></p><table border=1 cellpadding=4>" + (($r | ForEach-Object { "<tr><td>$($_.Control)</td><td style='color:$(if ($_.Pass) { 'green' } else { 'red' })'>$(if ($_.Pass) { 'PASS' } else { 'FAIL' })</td><td>$($_.Value)</td></tr>" }) -join '') + '</table></body></html>'
    $f = Join-Path (Get-TfxReportDir) ("security-proof-{0}-{1:yyyyMMdd}.html" -f $env:COMPUTERNAME, (Get-Date)); Set-Content $f $html -Encoding UTF8; "Report: $f"
}

Add-TfxPro -Id 'sec-defender' -Cat $T -Refs '425,83,307,138,218' -En 'Antivirus state: Defender, ghost AV, exclusions, ASR blocks' -He 'מצב אנטי-וירוס: Defender, שאריות, החרגות, חסימות ASR' -Run {
    'Registered antivirus products (Security Center):'
    Get-CimInstance -Namespace root\SecurityCenter2 AntiVirusProduct -ErrorAction SilentlyContinue | ForEach-Object { $s = '{0:X6}' -f $_.productState; [PSCustomObject]@{ Name = $_.displayName; Enabled = ($s.Substring(2, 2) -in '10', '11'); UpToDate = ($s.Substring(4, 2) -eq '00'); Exe = $_.pathToSignedReportingExe; ExeExists = [bool]($_.pathToSignedReportingExe -and (Test-Path ([Environment]::ExpandEnvironmentVariables($_.pathToSignedReportingExe)))) } }
    $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
    if ($mp) { $mp | Select-Object AMRunningMode, AntivirusEnabled, RealTimeProtectionEnabled, AntivirusSignatureAge, AntivirusSignatureVersion, IsTamperProtected }
    Get-Service WinDefend, Sense, mpssvc, SecurityHealthService, wscsvc -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    $pref = Get-MpPreference -ErrorAction SilentlyContinue
    'Exclusions (risky ones flagged):'
    foreach ($e in @($pref.ExclusionPath) + @($pref.ExclusionProcess) + @($pref.ExclusionExtension) | Where-Object { $_ }) { [PSCustomObject]@{ Exclusion = $e; Risky = ($e -match '^[A-Za-z]:\\?$|\\Temp|\\AppData|\\Downloads|\\Users\\Public|^\.?(exe|dll|ps1|bat|js|vbs)$|^\*') } }
    'ASR / Controlled Folder Access blocks (1121, 1123):'
    Get-TfxEvents -Log 'Microsoft-Windows-Windows Defender/Operational' -Ids 1121, 1123, 1124 -Days 14 -Max 15
    'Filter drivers (conflicting AV shows several):'; Invoke-TfxNative fltmc 'filters'
}

Add-TfxPro -Id 'sec-defender-sigs-reset' -Cat $T -Mode change -Refs '368' -En 'Reset corrupted Defender signatures and update' -He 'איפוס חתימות Defender פגומות ועדכון' -Plan "MpCmdRun.exe -RemoveDefinitions -All`r`nMpCmdRun.exe -SignatureUpdate" -Run {
    $mp = Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe'
    Invoke-TfxNative $mp '-RemoveDefinitions -All' 180
    Invoke-TfxNative $mp '-SignatureUpdate' 600
}

Add-TfxPro -Id 'sec-defender-offline' -Cat $T -Mode change -Refs '74' -En 'Defender Offline boot scan (reboots now)' -He 'סריקת Defender Offline באתחול (מאתחל מיד)' -Plan 'Start-MpWDOScan - the PC restarts within a minute and scans for about 15 minutes before Windows loads.' -Run { Start-MpWDOScan; 'Restarting into Defender Offline...' }

Add-TfxPro -Id 'sec-defender-full' -Cat $T -Mode change -Refs '74' -En 'Defender full scan + second opinion launcher' -He 'סריקה מלאה של Defender וסורק נוסף' -Plan "Start-MpScan -ScanType FullScan (can take an hour)`r`nIf OfflineApps has AdwCleaner/ESET online scanner, start it afterwards" -Run {
    Start-MpScan -ScanType FullScan
    'Detections:'; Get-MpThreatDetection -ErrorAction SilentlyContinue | Select-Object InitialDetectionTime, ThreatID, ActionSuccess, Resources | Select-Object -First 30
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $x = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Include 'adwcleaner*.exe', 'esetonlinescanner*.exe', 'KVRT*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($x) { Start-Process $x.FullName; "Started second opinion: $($x.Name)" } else { 'For a second opinion, put AdwCleaner or ESET Online Scanner in OfflineApps.' }
}

Add-TfxPro -Id 'sec-wmi-repo' -Cat $T -Refs '138' -En 'WMI repository and Security Center health' -He 'בריאות מאגר WMI ומרכז האבטחה' -Run {
    Invoke-TfxNative winmgmt '/verifyrepository'
    Get-Service winmgmt, wscsvc, SecurityHealthService -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
}

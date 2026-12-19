# Pro catalog: security (part 5)
$T = 'security'

Add-TfxPro -Id 'sec-kerberos-purge' -Cat $T -Mode change -Refs '246,424' -En 'Purge Kerberos tickets + gpupdate (new group rights now)' -He 'ניקוי כרטיסי Kerberos ו-gpupdate (הרשאות קבוצה חדשות מיד)' -Plan "klist purge`r`nklist -li 0x3e7 purge (computer)`r`ngpupdate /force" -Run { Invoke-TfxNative klist 'purge'; Invoke-TfxNative klist '-li 0x3e7 purge'; Invoke-TfxNative gpupdate '/force' 180 }

Add-TfxPro -Id 'sec-cmdkey' -Cat $T -Refs '424' -En 'Saved Windows credentials (mapped drives, Office, RDP)' -He 'פרטי התחברות שמורים (כוננים, ‏Office, ‏RDP)' -Run { Invoke-TfxNative cmdkey '/list' }
Add-TfxPro -Id 'sec-cmdkey-delete' -Cat $T -Mode change -Refs '424,333' -Params @('Target') -En 'Delete one saved credential' -He 'מחיקת פרט התחברות שמור' -Plan 'cmdkey /delete:<Target>' -Run { param($a); Invoke-TfxNative cmdkey "/delete:$($a.Target)" }

Add-TfxPro -Id 'sec-smartcard' -Cat $T -Refs '265' -En 'Smart card / USB e-token readers' -He 'קוראי כרטיס חכם ו-eToken' -Run {
    Get-Service SCardSvr, ScDeviceEnum, CertPropSvc -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    Get-PnpDevice -Class SmartCardReader, SmartCard -ErrorAction SilentlyContinue | Select-Object Class, FriendlyName, Status, Problem
    (Invoke-TfxNative certutil '-scinfo -silent' 40) -split "`r?`n" | Select-Object -First 40
}

Add-TfxPro -Id 'sec-trust' -Cat $T -Refs '261' -En 'Domain trust relationship check' -He 'בדיקת יחסי אמון עם הדומיין' -Run {
    if (-not (Get-CimInstance Win32_ComputerSystem).PartOfDomain) { 'Not domain-joined.'; return }
    "Secure channel OK: $(try { Test-ComputerSecureChannel -ErrorAction Stop } catch { $_.Exception.Message })"
    Invoke-TfxNative nltest "/sc_verify:$((Get-CimInstance Win32_ComputerSystem).Domain)"
}
Add-TfxPro -Id 'sec-trust-repair' -Cat $T -Mode change -Refs '261' -En 'Repair broken domain trust without rejoining' -He 'תיקון יחסי אמון עם הדומיין בלי הצטרפות מחדש' -Plan 'Test-ComputerSecureChannel -Repair -Credential (asks for a domain admin)' -Run { $c = Get-Credential -Message 'Domain admin (DOMAIN\user)'; Test-ComputerSecureChannel -Repair -Credential $c }

Add-TfxPro -Id 'sec-ps-policy' -Cat $T -Refs '401' -En 'PowerShell execution policy and language mode' -He 'מדיניות הרצת PowerShell ומצב שפה' -Run {
    Get-ExecutionPolicy -List
    "Language mode: $($ExecutionContext.SessionState.LanguageMode)"
    "__PSLockdownPolicy = $([Environment]::GetEnvironmentVariable('__PSLockdownPolicy', 'Machine'))"
}

Add-TfxPro -Id 'sec-ad-user' -Cat $T -Refs '221' -Params @('User') -En 'Domain user status (password, lockout, groups) without RSAT' -He 'מצב משתמש בדומיין (סיסמה, נעילה, קבוצות) בלי RSAT' -Run { param($a); Invoke-TfxNative net "user `"$($a.User)`" /domain" 40 }

Add-TfxPro -Id 'sec-gpresult' -Cat $T -Refs '213,446,88' -En 'Applied Group Policy (gpresult) and failures' -He 'מדיניות קבוצה שהוחלה (gpresult) ותקלות' -Run {
    Invoke-TfxNative gpresult '/r' 120
    "MDMWinsOverGP = $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\ControlPolicyConflict' 'MDMWinsOverGP')"
    'Group Policy errors (1058/1030/1129):'; Get-TfxEvents -Log System -Provider 'Microsoft-Windows-GroupPolicy' -Ids 1030, 1058, 1129, 1053, 1055 -Days 7 -Max 10
    $f = Join-Path (Get-TfxReportDir) "gpresult-$env:COMPUTERNAME.html"; Invoke-TfxNative gpresult "/h `"$f`" /f" 180 | Out-Null; "Full HTML report: $f"
}
Add-TfxPro -Id 'sec-gpupdate' -Cat $T -Mode change -Refs '213' -En 'gpupdate /force' -He 'רענון מדיניות קבוצה (gpupdate)' -Plan 'gpupdate /force' -Run { Invoke-TfxNative gpupdate '/force' 240 }

Add-TfxPro -Id 'sec-dsreg' -Cat $T -Refs '25,431' -En 'Entra ID / hybrid join and Intune enrollment health' -He 'בריאות הצטרפות ל-Entra ID ורישום Intune' -Run {
    $s = Invoke-TfxNative dsregcmd '/status'
    foreach ($k in 'AzureAdJoined', 'EnterpriseJoined', 'DomainJoined', 'WorkplaceJoined', 'DeviceAuthStatus', 'TenantName', 'AzureAdPrt', 'AzureAdPrtUpdateTime', 'TpmProtected', 'MdmUrl', 'NgcSet', 'KeySignTest') { ($s -split "`r?`n") | Where-Object { $_ -match "^\s*$k\s*:" } | Select-Object -First 1 | ForEach-Object { $_.Trim() } }
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Enrollments' -ErrorAction SilentlyContinue | ForEach-Object { $p = Get-ItemProperty $_.PSPath; if ($p.ProviderID) { [PSCustomObject]@{ Provider = $p.ProviderID; UPN = $p.UPN; State = $p.EnrollmentState } } }
    Get-Service IntuneManagementExtension -ErrorAction SilentlyContinue | Select-Object Name, Status
}

Add-TfxPro -Id 'sec-autopilot-hash' -Cat $T -Refs '25' -En 'Export Windows Autopilot hardware hash (CSV)' -He 'ייצוא Hardware Hash של Autopilot ‏(CSV)' -Run {
    $d = Get-CimInstance -Namespace root/cimv2/mdm/dmmap -Class MDM_DevDetail_Ext01 -Filter "InstanceID='Ext' AND ParentID='./DevDetail'" -ErrorAction Stop
    $sn = (Get-CimInstance Win32_BIOS).SerialNumber
    $f = Join-Path (Get-TfxReportDir) "Autopilot-$sn.csv"
    "Device Serial Number,Windows Product ID,Hardware Hash`r`n$sn,,$($d.DeviceHardwareData)" | Set-Content $f -Encoding ASCII
    "Saved $f - upload it in Intune > Devices > Enrollment > Windows Autopilot."
}

Add-TfxPro -Id 'sec-intune' -Cat $T -Refs '283' -En 'Intune Management Extension log errors' -He 'שגיאות ביומן Intune Management Extension' -Run {
    $log = "$env:ProgramData\Microsoft\IntuneManagementExtension\Logs\IntuneManagementExtension.log"
    if (-not (Test-Path $log)) { 'Intune Management Extension not installed.'; return }
    Get-Service IntuneManagementExtension | Select-Object Name, Status
    Get-Content $log -Tail 4000 | Where-Object { $_ -match 'error|failed|exception' } | ForEach-Object { ($_ -replace '<!\[LOG\[', '' -replace '\]LOG\]!>.*', '').Trim() } | Select-Object -Last 30
}
Add-TfxPro -Id 'sec-intune-sync' -Cat $T -Mode change -Refs '283,431' -En 'Force Intune sync now' -He 'סנכרון Intune מיידי' -Plan "Restart IntuneManagementExtension`r`nStart the EnterpriseMgmt 'Schedule #3 created by enrollment client' task(s)" -Run {
    Restart-Service IntuneManagementExtension -Force -ErrorAction SilentlyContinue
    Get-ScheduledTask -TaskPath '\Microsoft\Windows\EnterpriseMgmt\*' -ErrorAction SilentlyContinue | Where-Object TaskName -match 'Schedule #3|PushLaunch' | ForEach-Object { Start-ScheduledTask -TaskPath $_.TaskPath -TaskName $_.TaskName; "Started $($_.TaskName)" }
}

Add-TfxPro -Id 'sec-mdm-presale' -Cat $T -Refs '195,148' -En 'Pre-sale check: MDM / Autopilot / Computrace locks' -He 'בדיקה לפני מכירה: נעילות MDM, ‏Autopilot, ‏Computrace' -Run {
    "Autopilot profile: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Provisioning\Diagnostics\Autopilot' 'CloudAssignedTenantDomain')"
    "Autopilot tenant id: $(Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\Provisioning\Diagnostics\Autopilot' 'CloudAssignedTenantId')"
    "MDM enrollments: $(@(Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Enrollments' -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty $_.PSPath).ProviderID }).Count)"
    "Computrace / Absolute: $(if (Get-Service rpcnet, CTESService -ErrorAction SilentlyContinue) { 'PRESENT (rpcnet service)' } elseif (Test-Path "$env:SystemRoot\System32\rpcnet.exe") { 'rpcnet.exe present' } else { 'not found' })"
    "Domain joined: $((Get-CimInstance Win32_ComputerSystem).PartOfDomain)"
    Get-BitLockerVolume -MountPoint C: -ErrorAction SilentlyContinue | Select-Object MountPoint, ProtectionStatus
}

Add-TfxPro -Id 'sec-sid' -Cat $T -Refs '349' -En 'Machine SID (cloned image check)' -He 'SID של המחשב (בדיקת שכפול)' -Run {
    $u = Get-LocalUser | Select-Object -First 1
    "Machine SID: $($u.SID.AccountDomainSid)"
    'Compare this value on other PCs: if two match, the image was cloned without Sysprep.'
}

Add-TfxPro -Id 'sec-policy-export' -Cat $T -Refs '88' -En 'Export local security policy and policy registry (backup)' -He 'ייצוא מדיניות אבטחה מקומית (גיבוי)' -Run {
    $d = Join-Path (Get-TfxReportDir) "policy-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd)"; New-Item -ItemType Directory $d -Force | Out-Null
    Invoke-TfxNative secedit "/export /cfg `"$d\secpol.inf`"" | Out-Null
    foreach ($k in 'HKLM\SOFTWARE\Policies', 'HKCU\SOFTWARE\Policies', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies') { Invoke-TfxNative reg "export `"$k`" `"$d\$($k -replace '\\', '_').reg`" /y" | Out-Null }
    "Saved to $d"
}

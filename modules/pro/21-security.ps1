# Pro catalog: security (part 2)
$T = 'security'

Add-TfxPro -Id 'sec-wmi-salvage' -Cat $T -Mode change -Refs '138' -En 'Salvage WMI repository and re-register Windows Security' -He 'שחזור מאגר WMI ורישום מחדש של Windows Security' -Plan "winmgmt /salvagerepository`r`nRe-register Microsoft.SecHealthUI for all users" -Run {
    Invoke-TfxNative winmgmt '/salvagerepository'
    Get-AppxPackage -AllUsers Microsoft.SecHealthUI -ErrorAction SilentlyContinue | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppxManifest.xml" -ErrorAction SilentlyContinue }
    Get-AppxPackage Microsoft.SecHealthUI -ErrorAction SilentlyContinue | Reset-AppxPackage -ErrorAction SilentlyContinue
    'Done. Open Windows Security again.'
}

Add-TfxPro -Id 'sec-applocker' -Cat $T -Refs '167' -En 'AppLocker, WDAC and Smart App Control blocks' -He 'חסימות AppLocker, ‏WDAC ו-Smart App Control' -Run {
    "Smart App Control state: $(switch (Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' 'VerifiedAndReputablePolicyState') { 0 { 'Off' } 1 { 'On (enforced)' } 2 { 'Evaluation' } default { 'n/a' } })"
    try { $p = Get-AppLockerPolicy -Effective -ErrorAction Stop; "AppLocker rule collections: $(@($p.RuleCollections | Where-Object { $_.Count }).Count)" } catch { 'AppLocker: none' }
    "WDAC policies: $(@(Get-ChildItem "$env:SystemRoot\System32\CodeIntegrity\CiPolicies\Active" -ErrorAction SilentlyContinue).Count) active"
    'Recent Code Integrity / AppLocker blocks:'
    Get-TfxEvents -Log 'Microsoft-Windows-CodeIntegrity/Operational' -Ids 3033, 3034, 3076, 3077 -Days 7 -Max 15
    Get-TfxEvents -Log 'Microsoft-Windows-AppLocker/EXE and DLL' -Ids 8004, 8007 -Days 7 -Max 15
}

Add-TfxPro -Id 'sec-local-admins' -Cat $T -Refs '210,171,451' -En 'Local admins, RDP users and password policy' -He 'מנהלים מקומיים, משתמשי RDP ומדיניות סיסמאות' -Run {
    foreach ($g in 'Administrators', 'Remote Desktop Users') { $sid = if ($g -eq 'Administrators') { 'S-1-5-32-544' } else { 'S-1-5-32-555' }; try { Get-LocalGroupMember -SID $sid -ErrorAction Stop | Select-Object @{ n = 'Group'; e = { $g } }, Name, ObjectClass, PrincipalSource } catch { (Invoke-TfxNative net "localgroup `"$g`"") } }
    Get-LocalUser | Select-Object Name, Enabled, PasswordRequired, PasswordExpires, LastLogon
    Invoke-TfxNative net 'accounts'
}
Add-TfxPro -Id 'sec-user-unlock' -Cat $T -Mode change -Refs '171' -Params @('User') -En 'Unlock a local account and set password never expires' -He 'שחרור חשבון מקומי נעול וסיסמה ללא תפוגה' -Plan "net user <User> /active:yes; clear lockout`r`nSet-LocalUser <User> -PasswordNeverExpires `$true" -Run {
    param($a)
    Invoke-TfxNative net "user `"$($a.User)`" /active:yes"
    Get-CimInstance Win32_UserAccount -Filter "LocalAccount=True AND Name='$($a.User)'" | Set-CimInstance -Property @{ Lockout = $false } -ErrorAction SilentlyContinue
    Set-LocalUser -Name $a.User -PasswordNeverExpires $true; "$($a.User) unlocked."
}

Add-TfxPro -Id 'sec-break-glass' -Cat $T -Mode change -Sensitive -Refs '210' -Params @('Name') -En 'Create IT break-glass local admin (random password)' -He 'יצירת מנהל מקומי לחירום (סיסמה אקראית)' -Plan 'New-LocalUser <Name> with a 20-character random password, PasswordNeverExpires, add to Administrators. The password is shown once.' -Run {
    param($a)
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%*-_'.ToCharArray()
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create(); $bytes = [byte[]]::new(20); $rng.GetBytes($bytes)
    $pw = -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
    New-LocalUser -Name $a.Name -Password (ConvertTo-SecureString $pw -AsPlainText -Force) -PasswordNeverExpires -Description 'IT break-glass (TechFlex)' | Out-Null
    Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $a.Name
    "Created $($a.Name). Password: $pw  (store it in the vault: lab-vault-add)"
}

Add-TfxPro -Id 'sec-policy-locks' -Cat $T -Refs '176' -En 'Malware policy locks (TaskMgr, Regedit, CMD, Folder Options)' -He 'נעילות מדיניות של נוזקה (מנהל משימות, ‏Regedit, ‏CMD)' -Run {
    foreach ($h in 'HKCU', 'HKLM') {
        Get-TfxRegReport @(
            @{ Path = "${h}:\Software\Microsoft\Windows\CurrentVersion\Policies\System"; Name = 'DisableTaskMgr'; Good = $null },
            @{ Path = "${h}:\Software\Microsoft\Windows\CurrentVersion\Policies\System"; Name = 'DisableRegistryTools' },
            @{ Path = "${h}:\Software\Policies\Microsoft\Windows\System"; Name = 'DisableCMD' },
            @{ Path = "${h}:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer"; Name = 'NoFolderOptions' },
            @{ Path = "${h}:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer"; Name = 'NoControlPanel' },
            @{ Path = "${h}:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer"; Name = 'NoRun' }
        ) | Where-Object { $_.Value -ne '(not set)' }
    }
    if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { 'Domain PC: these may come from Group Policy on purpose.' }
}
Add-TfxPro -Id 'sec-policy-unlock' -Cat $T -Mode change -Refs '176' -En 'Remove malware policy locks' -He 'הסרת נעילות מדיניות של נוזקה' -Plan 'Remove DisableTaskMgr, DisableRegistryTools, DisableCMD, NoFolderOptions, NoControlPanel, NoRun from HKCU and HKLM policy keys' -Run {
    foreach ($h in 'HKCU', 'HKLM') {
        Remove-ItemProperty "${h}:\Software\Microsoft\Windows\CurrentVersion\Policies\System" -Name DisableTaskMgr, DisableRegistryTools -ErrorAction SilentlyContinue
        Remove-ItemProperty "${h}:\Software\Policies\Microsoft\Windows\System" -Name DisableCMD -ErrorAction SilentlyContinue
        Remove-ItemProperty "${h}:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" -Name NoFolderOptions, NoControlPanel, NoRun -ErrorAction SilentlyContinue
    }
    'Locks removed. Sign out and in again.'
}

Add-TfxPro -Id 'sec-hello' -Cat $T -Refs '184,417' -En 'Windows Hello / PIN / fingerprint health' -He 'בריאות Windows Hello, ‏PIN וטביעת אצבע' -Run {
    Get-Service WbioSrvc, NgcSvc, NgcCtnrSvc -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    $ngc = "$env:SystemRoot\ServiceProfiles\LocalService\AppData\Local\Microsoft\Ngc"
    "NGC folder exists: $(Test-Path $ngc)"
    Get-PnpDevice -Class Biometric -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status, Problem
    try { Get-Tpm | Select-Object TpmReady, TpmOwned, LockedOut } catch { }
    Get-TfxEvents -Log 'Microsoft-Windows-HelloForBusiness/Operational' -Days 7 -Max 10 -Level 2
}
Add-TfxPro -Id 'sec-hello-reset' -Cat $T -Mode change -Refs '184,417' -En 'Reset Windows Hello PIN storage (NGC)' -He 'איפוס אחסון ה-PIN של Windows Hello ‏(NGC)' -Plan "Stop NgcSvc, WbioSrvc`r`ntakeown + icacls on the Ngc folder, rename it to Ngc.bak-<date>`r`nRestart services. Every Hello PIN/face/fingerprint on this PC must be set up again." -Run {
    $ngc = "$env:SystemRoot\ServiceProfiles\LocalService\AppData\Local\Microsoft\Ngc"
    Stop-Service WbioSrvc -Force -ErrorAction SilentlyContinue
    Invoke-TfxNative takeown "/f `"$ngc`" /r /d y" 120 | Out-Null
    Invoke-TfxNative icacls "`"$ngc`" /grant Administrators:F /t /c /q" 120 | Out-Null
    Rename-Item $ngc ("Ngc.bak-{0:yyyyMMddHHmm}" -f (Get-Date)) -ErrorAction Stop
    Start-Service WbioSrvc -ErrorAction SilentlyContinue
    'NGC reset. Sign in with the password, then add a new PIN in Settings > Accounts > Sign-in options.'
}

Add-TfxPro -Id 'sec-uac' -Cat $T -Refs '187' -En 'UAC settings (remote-support black screen)' -He 'הגדרות UAC (מסך שחור בתמיכה מרחוק)' -Run {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
    Get-TfxRegReport @(@{ Path = $k; Name = 'EnableLUA'; Good = 1 }, @{ Path = $k; Name = 'ConsentPromptBehaviorAdmin'; Good = 5; Note = '5 = default prompt' }, @{ Path = $k; Name = 'PromptOnSecureDesktop'; Good = 1; Note = '1 = remote tools see a black screen during prompts' }, @{ Path = $k; Name = 'FilterAdministratorToken' })
}
Add-TfxPro -Id 'sec-uac-remote' -Cat $T -Mode change -Refs '187' -En 'Let remote support see UAC prompts (no secure desktop)' -He 'הצגת חלונות UAC בתמיכה מרחוק (בלי שולחן מאובטח)' -Plan 'PromptOnSecureDesktop = 0 (less isolation of the prompt). Undo with sec-uac-default.' -Run { Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name PromptOnSecureDesktop -Value 0; 'Done.' }
Add-TfxPro -Id 'sec-uac-default' -Cat $T -Mode change -Refs '187' -En 'Restore default UAC' -He 'החזרת UAC לברירת המחדל' -Plan 'EnableLUA=1, ConsentPromptBehaviorAdmin=5, PromptOnSecureDesktop=1' -Run {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
    Set-ItemProperty $k EnableLUA 1; Set-ItemProperty $k ConsentPromptBehaviorAdmin 5; Set-ItemProperty $k PromptOnSecureDesktop 1; 'UAC defaults restored (restart if EnableLUA changed).'
}

Add-TfxPro -Id 'sec-certs' -Cat $T -Refs '242,436,309' -En 'Certificates expiring soon (VPN, Wi-Fi, RDP, client)' -He 'תעודות שפגות בקרוב (‏VPN, ‏Wi-Fi, ‏RDP, לקוח)' -Run {
    foreach ($s in 'Cert:\LocalMachine\My', 'Cert:\CurrentUser\My', 'Cert:\LocalMachine\Remote Desktop') {
        Get-ChildItem $s -ErrorAction SilentlyContinue | ForEach-Object { [PSCustomObject]@{ Store = $s -replace 'Cert:\\', ''; Subject = $_.Subject; Expires = $_.NotAfter; DaysLeft = [int]($_.NotAfter - (Get-Date)).TotalDays; HasKey = $_.HasPrivateKey; Purpose = (($_.EnhancedKeyUsageList.FriendlyName) -join ',') } } | Sort-Object DaysLeft
    }
    "RDP listener certificate: $(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' 'SSLCertificateSHA1Hash' | ForEach-Object { ($_ | ForEach-Object { '{0:X2}' -f $_ }) -join '' })"
    'WinRM HTTPS listeners:'; (Invoke-TfxNative winrm 'enumerate winrm/config/listener') -split "`r?`n" | Where-Object { $_ -match 'Transport|CertificateThumbprint' }
}

Add-TfxPro -Id 'sec-cert-urlfetch' -Cat $T -Refs '436,457' -Params @('Thumbprint') -En 'Check a certificate chain and CRL/OCSP reachability' -He 'בדיקת שרשרת תעודה וזמינות CRL/OCSP' -Run {
    param($a)
    $c = Get-ChildItem Cert:\LocalMachine\My, Cert:\CurrentUser\My | Where-Object Thumbprint -eq $a.Thumbprint | Select-Object -First 1
    if (-not $c) { throw 'Certificate not found in My stores.' }
    $f = Join-Path $env:TEMP "tfx-$($a.Thumbprint).cer"; Export-Certificate -Cert $c -FilePath $f | Out-Null
    (Invoke-TfxNative certutil "-verify -urlfetch `"$f`"" 120) -split "`r?`n" | Where-Object { $_ -match 'Verified|Failed|Error|CRL|OCSP|Leaf|Expired|Revocation' } | Select-Object -First 40
    Remove-Item $f -ErrorAction SilentlyContinue
}

Add-TfxPro -Id 'sec-cert-root-sync' -Cat $T -Mode change -Refs '69' -En 'Refresh trusted root certificates from Windows Update' -He 'רענון תעודות שורש מ-Windows Update' -Plan "certutil -generateSSTFromWU roots.sst`r`nImport roots.sst into LocalMachine\Root" -Run {
    $f = Join-Path $env:TEMP 'tfx-roots.sst'
    Invoke-TfxNative certutil "-generateSSTFromWU `"$f`"" 180
    Import-Certificate -FilePath $f -CertStoreLocation Cert:\LocalMachine\Root | Measure-Object | ForEach-Object { "Imported $($_.Count) root certificates." }
}

Add-TfxPro -Id 'sec-cert-import' -Cat $T -Mode change -Refs '69' -Params @('CertFile') -En 'Import an enterprise/proxy CA into Windows, Java, Python and Git' -He 'ייבוא תעודת CA ארגונית ל-Windows, ‏Java, ‏Python ו-Git' -Plan "Import-Certificate <CertFile> into LocalMachine\Root`r`nkeytool -importcert into every JRE cacerts found (password changeit)`r`nAppend PEM to certifi bundle of every Python found`r`ngit config --system http.sslBackend schannel" -Run {
    param($a)
    Import-Certificate -FilePath $a.CertFile -CertStoreLocation Cert:\LocalMachine\Root | Out-Null; 'Windows: imported.'
    foreach ($k in Get-ChildItem "$env:ProgramFiles\Java", "${env:ProgramFiles}\Eclipse Adoptium", "${env:ProgramFiles(x86)}\Java" -Recurse -Filter keytool.exe -ErrorAction SilentlyContinue) {
        $ca = Get-ChildItem (Split-Path (Split-Path $k.FullName)) -Recurse -Filter cacerts -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($ca) { Invoke-TfxNative $k.FullName "-importcert -noprompt -trustcacerts -alias techflex-$([IO.Path]::GetFileNameWithoutExtension($a.CertFile)) -file `"$($a.CertFile)`" -keystore `"$($ca.FullName)`" -storepass changeit" }
    }
    $pem = "-----BEGIN CERTIFICATE-----`n" + [Convert]::ToBase64String(([System.Security.Cryptography.X509Certificates.X509Certificate2]::new($a.CertFile)).RawData, 'InsertLineBreaks') + "`n-----END CERTIFICATE-----`n"
    foreach ($c in Get-ChildItem "$env:LOCALAPPDATA\Programs\Python", "$env:ProgramFiles\Python*" -Recurse -Filter cacert.pem -ErrorAction SilentlyContinue) { Add-Content $c.FullName $pem; "Python: $($c.FullName)" }
    if (Get-Command git -ErrorAction SilentlyContinue) { git config --system http.sslBackend schannel; 'Git: uses the Windows store (schannel).' }
}

Add-TfxPro -Id 'sec-schannel' -Cat $T -Refs '340,69' -En 'TLS protocols and .NET strong crypto (old portals)' -He 'פרוטוקולי TLS והצפנה חזקה ב-.NET (פורטלים ישנים)' -Run {
    foreach ($p in 'TLS 1.0', 'TLS 1.1', 'TLS 1.2', 'TLS 1.3') { foreach ($s in 'Client', 'Server') { $k = "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\$p\$s"; [PSCustomObject]@{ Protocol = $p; Side = $s; Enabled = Get-TfxRegValue $k 'Enabled'; DisabledByDefault = Get-TfxRegValue $k 'DisabledByDefault' } } }
    foreach ($k in 'HKLM:\SOFTWARE\Microsoft\.NETFramework\v4.0.30319', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\.NETFramework\v4.0.30319') { [PSCustomObject]@{ Key = $k; SchUseStrongCrypto = Get-TfxRegValue $k 'SchUseStrongCrypto'; SystemDefaultTlsVersions = Get-TfxRegValue $k 'SystemDefaultTlsVersions' } }
}

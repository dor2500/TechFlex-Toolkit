# Pro catalog: backup, migration, vault
$T = 'backup'

function Get-TfxBrowserProfiles {
    $list = [System.Collections.Generic.List[object]]::new()
    foreach ($b in @(@{ N = 'Chrome'; P = "$env:LOCALAPPDATA\Google\Chrome\User Data" }, @{ N = 'Edge'; P = "$env:LOCALAPPDATA\Microsoft\Edge\User Data" }, @{ N = 'Brave'; P = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data" }, @{ N = 'Vivaldi'; P = "$env:LOCALAPPDATA\Vivaldi\User Data" })) {
        Get-ChildItem -LiteralPath $b.P -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' } | ForEach-Object { $list.Add([PSCustomObject]@{ Browser = $b.N; Profile = $_.Name; Path = $_.FullName }) }
    }
    Get-ChildItem "$env:APPDATA\Mozilla\Firefox\Profiles" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $list.Add([PSCustomObject]@{ Browser = 'Firefox'; Profile = $_.Name; Path = $_.FullName }) }
    $list
}

Add-TfxPro -Id 'bak-browsers' -Cat $T -Refs '10' -En 'Browser profiles: bookmarks, extensions count, sizes' -He 'פרופילי דפדפן: סימניות, הרחבות, גודל' -Run {
    foreach ($p in Get-TfxBrowserProfiles) {
        $bm = if ($p.Browser -eq 'Firefox') { Test-Path "$($p.Path)\places.sqlite" } else { Test-Path "$($p.Path)\Bookmarks" }
        $ext = if ($p.Browser -eq 'Firefox') { @(Get-ChildItem "$($p.Path)\extensions" -ErrorAction SilentlyContinue).Count } else { @(Get-ChildItem "$($p.Path)\Extensions" -Directory -ErrorAction SilentlyContinue).Count }
        $name = if ($p.Browser -ne 'Firefox') { try { ((Get-Content "$($p.Path)\Preferences" -Raw | ConvertFrom-Json).profile.name) } catch { '' } } else { '' }
        [PSCustomObject]@{ Browser = $p.Browser; Profile = $p.Profile; Name = $name; Bookmarks = $bm; Extensions = $ext; SizeMB = [math]::Round(((Get-ChildItem -LiteralPath $p.Path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1MB) }
    }
}
Add-TfxPro -Id 'bak-browsers-export' -Cat $T -Mode change -Refs '10' -Params @('Destination') -En 'Back up browser bookmarks, extension lists and preferences' -He 'גיבוי סימניות, רשימת הרחבות והעדפות של הדפדפנים' -Plan "Close browsers`r`nFor each Chrome/Edge/Brave/Vivaldi profile copy Bookmarks, Preferences, Top Sites, Favicons + extensions list (names) to <Destination>\browsers\<browser>\<profile>`r`nFirefox: places.sqlite, favicons.sqlite, prefs.js, extensions.json`r`nPasswords and cookies are NOT copied (encrypted per user - use browser sync or its CSV export)" -Run {
    param($a)
    'chrome', 'msedge', 'brave', 'vivaldi', 'firefox' | ForEach-Object { Get-Process $_ -ErrorAction SilentlyContinue | Stop-Process -Force }
    $root = if ($a.Destination) { Join-Path $a.Destination 'browsers' } else { Join-Path (Get-TfxReportDir) "browsers-$(Get-Date -Format yyyyMMdd-HHmm)" }
    foreach ($p in Get-TfxBrowserProfiles) {
        $d = Join-Path $root "$($p.Browser)\$($p.Profile)"; New-Item -ItemType Directory $d -Force | Out-Null
        $files = if ($p.Browser -eq 'Firefox') { 'places.sqlite', 'favicons.sqlite', 'prefs.js', 'extensions.json', 'search.json.mozlz4' } else { 'Bookmarks', 'Preferences', 'Top Sites', 'Favicons', 'Shortcuts' }
        foreach ($f in $files) { Copy-Item -LiteralPath (Join-Path $p.Path $f) $d -ErrorAction SilentlyContinue }
        if ($p.Browser -ne 'Firefox') { Get-ChildItem "$($p.Path)\Extensions" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $m = Get-ChildItem $_.FullName -Recurse -Filter manifest.json -ErrorAction SilentlyContinue | Select-Object -First 1; $n = try { (Get-Content $m.FullName -Raw | ConvertFrom-Json).name } catch { '' }; "$($_.Name)`t$n" } | Set-Content "$d\extensions.txt" -Encoding UTF8 }
        "$($p.Browser)/$($p.Profile) saved"
    }
    "Backup: $root"
}
Add-TfxPro -Id 'bak-browsers-import' -Cat $T -Mode change -Refs '10' -Params @('Folder') -En 'Restore browser bookmarks from a TechFlex backup' -He 'שחזור סימניות דפדפן מגיבוי TechFlex' -Plan 'Close browsers; for each <Folder>\<browser>\<profile>, copy Bookmarks (Chromium) or places.sqlite (Firefox, only into a profile with the same folder name or the default one) over the current profile (old file kept as .tfxold)' -Run {
    param($a)
    'chrome', 'msedge', 'brave', 'vivaldi', 'firefox' | ForEach-Object { Get-Process $_ -ErrorAction SilentlyContinue | Stop-Process -Force }
    $map = @{ Chrome = "$env:LOCALAPPDATA\Google\Chrome\User Data"; Edge = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"; Brave = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"; Vivaldi = "$env:LOCALAPPDATA\Vivaldi\User Data" }
    foreach ($b in Get-ChildItem $a.Folder -Directory) { foreach ($p in Get-ChildItem $b.FullName -Directory) {
        if ($b.Name -eq 'Firefox') { $t = Get-ChildItem "$env:APPDATA\Mozilla\Firefox\Profiles" -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $p.Name -or $_.Name -like '*.default-release' } | Select-Object -First 1; $f = 'places.sqlite' } else { $t = Get-Item (Join-Path $map[$b.Name] $p.Name) -ErrorAction SilentlyContinue; $f = 'Bookmarks' }
        if ($t -and (Test-Path "$($p.FullName)\$f")) { if (Test-Path "$($t.FullName)\$f") { Copy-Item "$($t.FullName)\$f" "$($t.FullName)\$f.tfxold" -Force }; Copy-Item "$($p.FullName)\$f" "$($t.FullName)\$f" -Force; "$($b.Name)/$($p.Name) restored" } else { "$($b.Name)/$($p.Name): no matching profile on this PC (open the browser once first)" }
    } }
}
Add-TfxPro -Id 'bak-preformat' -Cat $T -Refs '252,299,10' -En 'Pre-format safety checklist (what would be lost)' -He 'רשימת בדיקה לפני פרמוט (מה ילך לאיבוד)' -Run {
    $c = [System.Collections.Generic.List[object]]::new()
    $add = { param($item, $state, $act) $c.Add([PSCustomObject]@{ Check = $item; Found = $state; Action = $act }) }
    $bl = Get-BitLockerVolume -ErrorAction SilentlyContinue | Where-Object VolumeStatus -ne 'FullyDecrypted'; & $add 'BitLocker volumes' (@($bl).Count) $(if ($bl) { 'sec-bitlocker-keys' })
    $pst = @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Outlook", "$env:USERPROFILE\Documents\Outlook Files" -Filter *.pst -Recurse -ErrorAction SilentlyContinue); & $add 'Outlook PST files' $pst.Count $(if ($pst) { 'off-pst-backup' })
    & $add 'Browser profiles' (@(Get-TfxBrowserProfiles).Count) 'bak-browsers-export (passwords: browser sync / CSV)'
    & $add 'Wi-Fi profiles' (@((Invoke-TfxNative netsh 'wlan show profiles') -split "`r?`n" | Where-Object { $_ -match 'All User Profile' }).Count) 'ent-wifi-export'
    $od = [bool]$env:OneDrive; $cloud = if ($od) { @(Get-ChildItem -LiteralPath $env:OneDrive -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band 0x400000 }).Count } else { 0 }; & $add 'OneDrive online-only files (safe in cloud)' $cloud ''
    & $add 'Printers' (@(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Microsoft|OneNote|Fax' }).Count) 'prn-backup'
    & $add 'Mapped drives' (@(Get-CimInstance Win32_MappedLogicalDisk -ErrorAction SilentlyContinue).Count) 'net-mapped-drives (note paths)'
    & $add 'ODBC DSNs' (@(Get-OdbcDsn -ErrorAction SilentlyContinue).Count) 'off-odbc-export'
    & $add 'License keys' 'see' 'lic-backup'
    & $add 'Installed apps (for reinstall list)' (@(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName).Count) 'bak-app-list'
    & $add 'Other user profiles' (@(Get-CimInstance Win32_UserProfile | Where-Object { -not $_.Special -and $_.LocalPath -notmatch [regex]::Escape($env:USERNAME) }).Count) 'copy their folders too'
    & $add 'Files outside the user folder (C:\ root folders)' ((Get-ChildItem C:\ -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin 'Windows', 'Program Files', 'Program Files (x86)', 'ProgramData', 'Users', 'PerfLogs', 'Recovery', '$Recycle.Bin', 'System Volume Information', 'Config.Msi', '$WinREAgent', 'Documents and Settings', 'OneDriveTemp', 'Intel', 'AMD', 'NVIDIA', 'Drivers' } | ForEach-Object Name) -join ', ') 'check these'
    & $add 'Drivers for this model' '' 'bak-drivers-export'
    & $add 'Desktop / Documents size GB' ([math]::Round(((Get-ChildItem ([Environment]::GetFolderPath('Desktop')), ([Environment]::GetFolderPath('MyDocuments')) -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 1)) 'bak-rescue-bundle'
    $c
}
Add-TfxPro -Id 'bak-app-list' -Cat $T -Refs '252,52' -En 'Installed apps list + winget reinstall script' -He 'רשימת תוכנות מותקנות וסקריפט התקנה מחדש ב-winget' -Run {
    $d = Get-TfxReportDir
    $apps = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and -not $_.SystemComponent } | Select-Object DisplayName, DisplayVersion, Publisher | Sort-Object DisplayName -Unique
    $apps | Export-Csv "$d\apps-$env:COMPUTERNAME.csv" -NoTypeInformation -Encoding UTF8
    $j = "$d\winget-$env:COMPUTERNAME.json"; Invoke-TfxNative winget "export -o `"$j`" --accept-source-agreements" 300 | Out-Null
    "Apps: $(@($apps).Count) -> $d\apps-$env:COMPUTERNAME.csv"; if (Test-Path $j) { "winget export: $j  (restore: winget import -i `"$j`" --accept-package-agreements)" }
}
Add-TfxPro -Id 'bak-rescue-bundle' -Cat $T -Mode change -Refs '252,34' -Params @('Destination') -En 'Pre-format rescue bundle (user folders + browsers + PST + Wi-Fi + printers + apps)' -He 'חבילת הצלה לפני פרמוט (תיקיות, דפדפנים, PST, ‏Wi-Fi, מדפסות, תוכנות)' -Plan "To <Destination>\<PC>-<date>: robocopy Desktop, Documents, Pictures, Videos, Music, Downloads, Favorites (copy only)`r`nbak-browsers-export, off-pst-backup, ent-wifi-export (contains Wi-Fi keys), prn-backup, bak-app-list, off-odbc-export, lic-backup (contains keys), sec-bitlocker-keys if encrypted`r`nSummary.txt with sizes" -Run {
    param($a)
    if (-not $a.Destination) { throw 'Give a Destination (external drive or share).' }
    $d = Join-Path $a.Destination "$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd-HHmm)"; New-Item -ItemType Directory $d -Force | Out-Null
    foreach ($n in 'Desktop', 'MyDocuments', 'MyPictures', 'MyVideos', 'MyMusic', 'Favorites') { $src = [Environment]::GetFolderPath($n); if ($src -and (Test-Path $src)) { Invoke-TfxNative robocopy "`"$src`" `"$d\User\$n`" /E /COPY:DAT /MT:16 /R:1 /W:1 /XJ /NFL /NDL /NP" 86400 | Out-Null; "Copied $n" } }
    $dl = Join-Path $env:USERPROFILE 'Downloads'; Invoke-TfxNative robocopy "`"$dl`" `"$d\User\Downloads`" /E /COPY:DAT /MT:16 /R:1 /W:1 /XJ /NFL /NDL /NP" 86400 | Out-Null
    Invoke-TfxPro -Id 'bak-browsers-export' -Arguments @{ Destination = $d } | Out-Null; 'Browsers done'
    Invoke-TfxPro -Id 'off-pst-backup' -Arguments @{ Destination = "$d\Outlook" } | Out-Null; 'Outlook done'
    New-Item -ItemType Directory "$d\WiFi" -Force | Out-Null; Invoke-TfxNative netsh "wlan export profile folder=`"$d\WiFi`" key=clear" | Out-Null
    Invoke-TfxNative "$env:SystemRoot\System32\spool\tools\PrintBrm.exe" "-b -f `"$d\printers.printerExport`" -O FORCE" 900 | Out-Null
    Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName | Select-Object DisplayName, DisplayVersion | Sort-Object DisplayName -Unique | Export-Csv "$d\apps.csv" -NoTypeInformation -Encoding UTF8
    foreach ($k in 'HKLM\SOFTWARE\ODBC\ODBC.INI', 'HKLM\SOFTWARE\WOW6432Node\ODBC\ODBC.INI', 'HKCU\SOFTWARE\ODBC\ODBC.INI') { Invoke-TfxNative reg "export `"$k`" `"$d\odbc-$($k -replace '\\', '_').reg`" /y" | Out-Null }
    if (Get-BitLockerVolume -ErrorAction SilentlyContinue | Where-Object VolumeStatus -ne 'FullyDecrypted') { Invoke-TfxPro -Id 'sec-bitlocker-keys' -Arguments @{ Folder = $d } | Out-Null }
    $sz = [math]::Round(((Get-ChildItem $d -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 2)
    "TechFlex rescue bundle $env:COMPUTERNAME $(Get-Date) - $sz GB. Contains Wi-Fi keys; keep private." | Set-Content "$d\Summary.txt"
    "Bundle: $d ($sz GB)"
}
Add-TfxPro -Id 'bak-migrate-to' -Cat $T -Mode change -Refs '34' -Params @('TargetShare') -En 'Copy this user''s data straight to the new PC over the LAN' -He 'העברת נתוני המשתמש ישירות למחשב החדש ברשת' -Plan "<TargetShare> = \\NEWPC\C$\Users\<name> or any share on the new PC (admin credentials may be asked by Windows)`r`nrobocopy Desktop, Documents, Pictures, Videos, Music, Downloads, Favorites into the same folder names (copy only, multithreaded, restartable /Z)`r`nBrowser/Outlook/Wi-Fi exports go to <TargetShare>\TechFlex-Migration" -Run {
    param($a)
    if (-not (Test-Path -LiteralPath $a.TargetShare)) { throw "Cannot reach $($a.TargetShare)" }
    foreach ($n in @(@{ F = 'Desktop'; T = 'Desktop' }, @{ F = 'MyDocuments'; T = 'Documents' }, @{ F = 'MyPictures'; T = 'Pictures' }, @{ F = 'MyVideos'; T = 'Videos' }, @{ F = 'MyMusic'; T = 'Music' }, @{ F = 'Favorites'; T = 'Favorites' })) { $src = [Environment]::GetFolderPath($n.F); if (Test-Path $src) { $r = Invoke-TfxNative robocopy "`"$src`" `"$(Join-Path $a.TargetShare $n.T)`" /E /Z /COPY:DAT /MT:16 /R:2 /W:2 /XJ /NFL /NDL /NP" 86400; "$($n.T): $(($r -split "`r?`n" | Where-Object { $_ -match '^\s+(Files|Bytes)\s*:' }) -join ' | ')" } }
    Invoke-TfxNative robocopy "`"$(Join-Path $env:USERPROFILE 'Downloads')`" `"$(Join-Path $a.TargetShare 'Downloads')`" /E /Z /COPY:DAT /MT:16 /R:2 /W:2 /XJ /NFL /NDL /NP" 86400 | Out-Null
    $m = Join-Path $a.TargetShare 'TechFlex-Migration'; New-Item -ItemType Directory $m -Force | Out-Null
    Invoke-TfxPro -Id 'bak-browsers-export' -Arguments @{ Destination = $m } | Out-Null; Invoke-TfxPro -Id 'off-pst-backup' -Arguments @{ Destination = "$m\Outlook" } | Out-Null
    "Done. On the new PC: bak-browsers-import $m\browsers, open PST files in Outlook."
}
Add-TfxPro -Id 'bak-drivers-export' -Cat $T -Refs '17' -Params @('Destination') -En 'Export this model''s drivers to the USB driver library' -He 'ייצוא דרייברים של הדגם הזה לספריית הדרייברים ב-USB' -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $cs = Get-CimInstance Win32_ComputerSystem
    $model = "$($cs.Manufacturer) $($cs.Model)" -replace '[\\/:*?"<>|]', '' -replace '\s+', ' '
    $d = if ($a.Destination) { $a.Destination } else { Join-Path $root "DriverLibrary\$model" }; New-Item -ItemType Directory $d -Force | Out-Null
    Export-WindowsDriver -Online -Destination $d | Out-Null
    "Exported $(@(Get-ChildItem $d -Directory).Count) driver packages, $([math]::Round(((Get-ChildItem $d -Recurse -File | Measure-Object Length -Sum).Sum) / 1MB)) MB -> $d"
}
Add-TfxPro -Id 'bak-drivers-restore' -Cat $T -Mode change -Refs '17,278' -Params @('Folder') -En 'Install drivers from the USB library for this model' -He 'התקנת דרייברים מספריית ה-USB לדגם הזה' -Plan 'Find DriverLibrary\<Manufacturer Model> on the USB (or <Folder>); pnputil /add-driver *.inf /subdirs /install' -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $cs = Get-CimInstance Win32_ComputerSystem
    $d = if ($a.Folder) { $a.Folder } else { Join-Path $root ("DriverLibrary\$($cs.Manufacturer) $($cs.Model)" -replace '[\\/:*?"<>|]', '' -replace '\s+', ' ') }
    if (-not (Test-Path $d)) { "No library for this model: $d. Available: $((Get-ChildItem (Join-Path $root 'DriverLibrary') -Directory -ErrorAction SilentlyContinue).Name -join '; ')"; return }
    (Invoke-TfxNative pnputil "/add-driver `"$d\*.inf`" /subdirs /install" 3600) -split "`r?`n" | Select-Object -Last 8
}
Add-TfxPro -Id 'bak-csc' -Cat $T -Refs '285' -En 'Offline Files (CSC) status and sync conflicts' -He 'מצב קבצים לא מקוונים (CSC) והתנגשויות' -Run {
    $c = Get-CimInstance -ClassName Win32_OfflineFilesCache -ErrorAction SilentlyContinue; if ($c) { $c | Select-Object Enabled, Active, Location }
    Get-Service CscService -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType
    "Cache size: $([math]::Round(((Get-ChildItem "$env:SystemRoot\CSC" -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 2)) GB"
    Get-TfxEvents -Log 'Microsoft-Windows-OfflineFiles/Operational' -Days 7 -Max 10 -Level 2
}
Add-TfxPro -Id 'bak-csc-reset' -Cat $T -Mode change -Refs '285' -En 'Reset the Offline Files cache (unsynced offline changes are LOST)' -He 'איפוס מטמון קבצים לא מקוונים (שינויים שלא סונכרנו יאבדו)' -Plan 'Make sure files are synced first (Sync Center). Set HKLM\...\CSC\Parameters FormatDatabase=1; restart required.' -Run { $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CSC\Parameters'; New-Item $k -Force | Out-Null; Set-ItemProperty $k FormatDatabase 1 -Type DWord; 'Cache will be cleared at the next restart.' }
Add-TfxPro -Id 'bak-image' -Cat $T -Mode change -Refs '24' -Params @('Target') -En 'Full system image to an external drive (wbadmin, live VSS)' -He 'גיבוי תמונת מערכת מלאה לכונן חיצוני (wbadmin)' -Plan 'wbadmin start backup -backupTarget:<Target> -include:C: -allCritical -quiet (live, via VSS; creates WindowsImageBackup\<PC>\... .vhdx). Restore from WinRE > System Image Recovery.' -Run { param($a); Invoke-TfxNative wbadmin "start backup -backupTarget:$($a.Target.TrimEnd('\')) -include:C: -allCritical -quiet" 86400 | Select-Object -Last 8 }
Add-TfxPro -Id 'bak-disk2vhd' -Cat $T -Mode launch -Refs '24' -En 'Live disk to VHDX (Sysinternals Disk2vhd)' -He 'המרת דיסק חי ל-VHDX ‏(Disk2vhd)' -Run { $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $x = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Filter 'disk2vhd*.exe' -ErrorAction SilentlyContinue | Where-Object Name -match '64' | Select-Object -First 1; if (-not $x) { $x = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Filter 'disk2vhd*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1 }; $p = if ($x) { $x.FullName } else { '\\live.sysinternals.com\tools\disk2vhd64.exe' }; Start-Process $p '-accepteula'; "Started $p" }
Add-TfxPro -Id 'bak-rdp-ssh-pack' -Cat $T -Mode change -Refs '97,411' -Sensitive -Params @('Passphrase', 'Destination') -En 'Encrypted pack: RDP history/.rdp files, SSH keys, PuTTY/WinSCP sessions (AES-256)' -He 'חבילה מוצפנת: היסטוריית RDP, מפתחות SSH, ‏PuTTY/WinSCP ‏(AES-256)' -Plan "Collect HKCU Terminal Server Client\Servers (reg export), *.rdp in Documents, %USERPROFILE%\.ssh, HKCU SimonTatham\PuTTY, HKCU Martin Prikryl\WinSCP 2 into a zip`r`nEncrypt the zip with AES-256-CBC, key from PBKDF2-SHA256(<Passphrase>, random salt, 200000 rounds), HMAC-SHA256 tag`r`nWrite <Destination>\creds-<PC>.tfxpack; restore with bak-rdp-ssh-unpack. Saved Windows passwords are not included (DPAPI, per machine)." -Run {
    param($a)
    if ("$($a.Passphrase)".Length -lt 10) { throw 'Passphrase must be at least 10 characters.' }
    $tmp = Join-Path $env:TEMP "tfx-pack-$(Get-Random)"; New-Item -ItemType Directory $tmp | Out-Null
    Invoke-TfxNative reg "export `"HKCU\Software\Microsoft\Terminal Server Client`" `"$tmp\rdp.reg`" /y" | Out-Null
    Invoke-TfxNative reg "export `"HKCU\Software\SimonTatham\PuTTY`" `"$tmp\putty.reg`" /y" | Out-Null
    Invoke-TfxNative reg "export `"HKCU\Software\Martin Prikryl\WinSCP 2`" `"$tmp\winscp.reg`" /y" | Out-Null
    Get-ChildItem ([Environment]::GetFolderPath('MyDocuments')) -Filter *.rdp -Recurse -Depth 2 -ErrorAction SilentlyContinue | Copy-Item -Destination (New-Item -ItemType Directory "$tmp\rdp-files" -Force) -ErrorAction SilentlyContinue
    if (Test-Path "$env:USERPROFILE\.ssh") { Copy-Item "$env:USERPROFILE\.ssh" "$tmp\ssh" -Recurse }
    $zip = "$tmp.zip"; Compress-Archive "$tmp\*" $zip -Force; $plain = [IO.File]::ReadAllBytes($zip); Remove-Item $tmp, $zip -Recurse -Force
    $salt = [byte[]]::new(16); $iv = [byte[]]::new(16); $rng = [Security.Cryptography.RandomNumberGenerator]::Create(); $rng.GetBytes($salt); $rng.GetBytes($iv)
    $kdf = New-Object Security.Cryptography.Rfc2898DeriveBytes($a.Passphrase, $salt, 200000, [Security.Cryptography.HashAlgorithmName]::SHA256); $key = $kdf.GetBytes(32); $mk = $kdf.GetBytes(32)
    $aes = [Security.Cryptography.Aes]::Create(); $aes.Key = $key; $aes.IV = $iv; $ct = $aes.CreateEncryptor().TransformFinalBlock($plain, 0, $plain.Length)
    $body = [Text.Encoding]::ASCII.GetBytes('TFXPACK1') + $salt + $iv + $ct; $tag = (New-Object Security.Cryptography.HMACSHA256(, $mk)).ComputeHash($body)
    $dst = if ($a.Destination) { $a.Destination } else { Get-TfxReportDir }; $f = Join-Path $dst "creds-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd).tfxpack"
    [IO.File]::WriteAllBytes($f, $body + $tag); "Encrypted pack: $f ($([math]::Round(($body.Length + 32) / 1KB)) KB)"
}
Add-TfxPro -Id 'bak-rdp-ssh-unpack' -Cat $T -Mode change -Refs '97,411' -Sensitive -Params @('File', 'Passphrase') -En 'Restore an encrypted RDP/SSH pack on the new PC' -He 'שחזור חבילת RDP/SSH מוצפנת במחשב החדש' -Plan "Verify HMAC, decrypt, unzip to a temp folder`r`nreg import rdp/putty/winscp, copy .ssh to %USERPROFILE%\.ssh (existing kept as .ssh.tfxold), .rdp files to Documents\RDP" -Run {
    param($a)
    $b = [IO.File]::ReadAllBytes($a.File); if ([Text.Encoding]::ASCII.GetString($b, 0, 8) -ne 'TFXPACK1') { throw 'Not a TechFlex pack.' }
    $salt = $b[8..23]; $iv = $b[24..39]; $ct = $b[40..($b.Length - 33)]; $tag = $b[($b.Length - 32)..($b.Length - 1)]
    $kdf = New-Object Security.Cryptography.Rfc2898DeriveBytes($a.Passphrase, [byte[]]$salt, 200000, [Security.Cryptography.HashAlgorithmName]::SHA256); $key = $kdf.GetBytes(32); $mk = $kdf.GetBytes(32)
    $calc = (New-Object Security.Cryptography.HMACSHA256(, $mk)).ComputeHash([byte[]]$b[0..($b.Length - 33)]); if ([Convert]::ToBase64String($calc) -ne [Convert]::ToBase64String([byte[]]$tag)) { throw 'Wrong passphrase or damaged file.' }
    $aes = [Security.Cryptography.Aes]::Create(); $aes.Key = $key; $aes.IV = [byte[]]$iv; $plain = $aes.CreateDecryptor().TransformFinalBlock([byte[]]$ct, 0, $ct.Length)
    $tmp = Join-Path $env:TEMP "tfx-unpack-$(Get-Random)"; $zip = "$tmp.zip"; [IO.File]::WriteAllBytes($zip, $plain); Expand-Archive $zip $tmp; Remove-Item $zip
    foreach ($r in 'rdp.reg', 'putty.reg', 'winscp.reg') { if (Test-Path "$tmp\$r") { Invoke-TfxNative reg "import `"$tmp\$r`"" | Out-Null; "Imported $r" } }
    if (Test-Path "$tmp\ssh") { if (Test-Path "$env:USERPROFILE\.ssh") { Rename-Item "$env:USERPROFILE\.ssh" ".ssh.tfxold-$(Get-Date -Format yyyyMMddHHmm)" }; Copy-Item "$tmp\ssh" "$env:USERPROFILE\.ssh" -Recurse; Invoke-TfxNative icacls "`"$env:USERPROFILE\.ssh`" /inheritance:r /grant:r `"$env:USERNAME`":F /t" | Out-Null; 'SSH keys restored.' }
    if (Test-Path "$tmp\rdp-files") { $t = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'RDP'; New-Item -ItemType Directory $t -Force | Out-Null; Copy-Item "$tmp\rdp-files\*" $t; ".rdp files -> $t" }
    Remove-Item $tmp -Recurse -Force
}
Add-TfxPro -Id 'bak-rdp-history' -Cat $T -Refs '411' -En 'Saved RDP servers (mstsc history) and .rdp files' -He 'שרתי RDP שמורים (היסטוריית mstsc) וקבצי .rdp' -Run {
    Get-ChildItem 'HKCU:\Software\Microsoft\Terminal Server Client\Servers' -ErrorAction SilentlyContinue | ForEach-Object { [PSCustomObject]@{ Server = $_.PSChildName; User = (Get-ItemProperty $_.PSPath).UsernameHint } }
    (Get-ItemProperty 'HKCU:\Software\Microsoft\Terminal Server Client\Default' -ErrorAction SilentlyContinue).PSObject.Properties | Where-Object Name -match '^MRU' | ForEach-Object { [PSCustomObject]@{ Server = $_.Value; User = '(MRU)' } }
    Get-ChildItem ([Environment]::GetFolderPath('MyDocuments')), ([Environment]::GetFolderPath('Desktop')) -Filter *.rdp -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object FullName
}

function Get-TfxVaultKey([string]$Passphrase, [byte[]]$Salt) { $k = New-Object Security.Cryptography.Rfc2898DeriveBytes($Passphrase, $Salt, 200000, [Security.Cryptography.HashAlgorithmName]::SHA256); , @($k.GetBytes(32), $k.GetBytes(32)) }
function Read-TfxVault([string]$Passphrase) {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $f = Join-Path $root 'vault.tfxvault'
    if (-not (Test-Path $f)) { return @{ File = $f; Items = @() } }
    $b = [IO.File]::ReadAllBytes($f); $salt = [byte[]]$b[8..23]; $iv = [byte[]]$b[24..39]; $ct = [byte[]]$b[40..($b.Length - 33)]; $tag = [byte[]]$b[($b.Length - 32)..($b.Length - 1)]
    $k = Get-TfxVaultKey $Passphrase $salt; $calc = (New-Object Security.Cryptography.HMACSHA256(, $k[1])).ComputeHash([byte[]]$b[0..($b.Length - 33)])
    if ([Convert]::ToBase64String($calc) -ne [Convert]::ToBase64String($tag)) { throw 'Wrong vault passphrase.' }
    $aes = [Security.Cryptography.Aes]::Create(); $aes.Key = $k[0]; $aes.IV = $iv
    $parsed = [Text.Encoding]::UTF8.GetString($aes.CreateDecryptor().TransformFinalBlock($ct, 0, $ct.Length)) | ConvertFrom-Json
    @{ File = $f; Items = @($parsed | ForEach-Object { $_ }) }
}
function Write-TfxVault([string]$File, [string]$Passphrase, $Items) {
    $plain = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json @($Items) -Depth 4)); $salt = [byte[]]::new(16); $iv = [byte[]]::new(16); $r = [Security.Cryptography.RandomNumberGenerator]::Create(); $r.GetBytes($salt); $r.GetBytes($iv)
    $k = Get-TfxVaultKey $Passphrase $salt; $aes = [Security.Cryptography.Aes]::Create(); $aes.Key = $k[0]; $aes.IV = $iv
    $body = [Text.Encoding]::ASCII.GetBytes('TFXVLT01') + $salt + $iv + $aes.CreateEncryptor().TransformFinalBlock($plain, 0, $plain.Length)
    [IO.File]::WriteAllBytes($File, $body + (New-Object Security.Cryptography.HMACSHA256(, $k[1])).ComputeHash($body))
}
Add-TfxPro -Id 'bak-vault-add' -Cat $T -Mode change -Sensitive -Refs '38' -Params @('Passphrase', 'Name', 'Secret', 'Note') -En 'Technician vault on USB: add a secret (AES-256, passphrase)' -He 'כספת טכנאי ב-USB: הוספת סוד (AES-256)' -Plan 'Decrypt vault.tfxvault in the TechFlex folder with <Passphrase> (created on first use), add {Name, Secret, Note, Date}, re-encrypt (PBKDF2-SHA256 200k + AES-256-CBC + HMAC). Lose the passphrase = lose the vault.' -Run {
    param($a)
    if ("$($a.Passphrase)".Length -lt 10) { throw 'Passphrase must be at least 10 characters.' }
    $v = Read-TfxVault $a.Passphrase; $items = @($v.Items | Where-Object { $_.Name -ne $a.Name }) + [PSCustomObject]@{ Name = $a.Name; Secret = $a.Secret; Note = $a.Note; Date = (Get-Date).ToString('s') }
    Write-TfxVault $v.File $a.Passphrase $items; "Saved '$($a.Name)'. Vault has $($items.Count) item(s): $($v.File)"
}
Add-TfxPro -Id 'bak-vault-show' -Cat $T -Sensitive -Refs '38' -Params @('Passphrase', 'Name') -En 'Technician vault: show secrets (all or one)' -He 'כספת טכנאי: הצגת סודות' -Run { param($a); $v = Read-TfxVault $a.Passphrase; $v.Items | Where-Object { -not $a.Name -or $_.Name -like "*$($a.Name)*" } | Select-Object Name, Secret, Note, Date }
Add-TfxPro -Id 'bak-vault-remove' -Cat $T -Mode change -Sensitive -Refs '38' -Params @('Passphrase', 'Name') -En 'Technician vault: delete an item' -He 'כספת טכנאי: מחיקת פריט' -Plan 'Decrypt, remove item <Name>, re-encrypt' -Run { param($a); $v = Read-TfxVault $a.Passphrase; $items = @($v.Items | Where-Object { $_.Name -ne $a.Name }); Write-TfxVault $v.File $a.Passphrase $items; "Vault has $($items.Count) item(s)." }

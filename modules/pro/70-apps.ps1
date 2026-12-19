# Pro catalog: applications, runtimes, installers
$T = 'apps'

Add-TfxPro -Id 'app-runtimes' -Cat $T -Refs '93,141' -En 'Runtime doctor (VC++ 2005-2022, .NET Framework/Desktop, DirectX, Java, WebView2)' -He 'בדיקת רכיבי ריצה (VC++, ‏.NET, ‏DirectX, ‏Java, ‏WebView2)' -Run {
    $apps = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName
    foreach ($y in '2005', '2008', '2010', '2012', '2013', '2015-2022|2015|2017|2019|2022') { foreach ($arch in 'x86', 'x64') { $m = $apps | Where-Object { $_.DisplayName -match "Visual C\+\+ ($y).*$arch" }; [PSCustomObject]@{ Runtime = "VC++ $(($y -split '\|')[0]) $arch"; Installed = [bool]$m; Version = ($m | Select-Object -First 1).DisplayVersion } } }
    $rel = Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' 'Release'
    [PSCustomObject]@{ Runtime = '.NET Framework 4.x'; Installed = [bool]$rel; Version = switch ($rel) { { $_ -ge 533320 } { '4.8.1' } { $_ -ge 528040 } { '4.8' } { $_ -ge 461808 } { '4.7.2' } default { $rel } } }
    [PSCustomObject]@{ Runtime = '.NET Framework 3.5'; Installed = ((Get-TfxRegValue 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v3.5' 'Install') -eq 1); Version = '' }
    if (Get-Command dotnet -ErrorAction SilentlyContinue) { (Invoke-TfxNative dotnet '--list-runtimes') -split "`r?`n" | Where-Object { $_ } | ForEach-Object { [PSCustomObject]@{ Runtime = ($_ -split ' \[')[0]; Installed = $true; Version = '' } } } else { [PSCustomObject]@{ Runtime = '.NET (Core) runtimes'; Installed = $false; Version = '' } }
    [PSCustomObject]@{ Runtime = 'DirectX 9 legacy (d3dx9_43.dll)'; Installed = (Test-Path "$env:SystemRoot\System32\d3dx9_43.dll"); Version = '' }
    [PSCustomObject]@{ Runtime = 'WebView2'; Installed = [bool](Get-TfxRegValue 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}' 'pv'); Version = Get-TfxRegValue 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}' 'pv' }
    [PSCustomObject]@{ Runtime = 'Java'; Installed = [bool](Get-Command java -ErrorAction SilentlyContinue); Version = ((Invoke-TfxNative java '-version' 10) -split "`r?`n" | Select-Object -First 1) }
}
Add-TfxPro -Id 'app-runtimes-install' -Cat $T -Mode change -Refs '93,141' -En 'Install missing runtimes (VC++ AIO, .NET Desktop 8, DirectX, .NET 3.5) via winget / offline' -He 'התקנת רכיבי ריצה חסרים (VC++, ‏.NET, ‏DirectX)' -Plan "Use OfflineApps\Runtimes\* if present, else winget (downloads): Microsoft.VCRedist.2015+.x64/x86, 2013, 2012, 2010, Microsoft.DotNet.DesktopRuntime.8, Microsoft.DirectX`r`nEnable NetFx3 (DISM, from Windows Update or mounted ISO sources\sxs)" -Run {
    foreach ($id in 'Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86', 'Microsoft.VCRedist.2013.x64', 'Microsoft.VCRedist.2013.x86', 'Microsoft.VCRedist.2012.x64', 'Microsoft.VCRedist.2012.x86', 'Microsoft.VCRedist.2010.x64', 'Microsoft.VCRedist.2010.x86', 'Microsoft.DotNet.DesktopRuntime.8', 'Microsoft.DirectX') { "$id : $(((Invoke-TfxNative winget "install --id $id -e --silent --accept-package-agreements --accept-source-agreements" 1200) -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 1))" }
    $sxs = Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root 'sources\sxs' } | Where-Object { Test-Path $_ } | Select-Object -First 1
    $srcArg = if ($sxs) { '/Source:"' + $sxs + '" /LimitAccess' } else { '' }
    Invoke-TfxNative dism "/Online /Enable-Feature /FeatureName:NetFx3 /All /NoRestart $srcArg" 1800 | Select-Object -Last 2
}
Add-TfxPro -Id 'app-missing-dll' -Cat $T -Refs '381' -Params @('ExePath') -En 'Why an app will not start: missing DLLs (PE import check)' -He 'למה תוכנה לא עולה: קבצי DLL חסרים (בדיקת ייבוא)' -Run {
    param($a)
    $read = { param($path) $b = [IO.File]::ReadAllBytes($path); $pe = [BitConverter]::ToInt32($b, 0x3C); $is64 = [BitConverter]::ToUInt16($b, $pe + 24) -eq 0x20B; $nsec = [BitConverter]::ToUInt16($b, $pe + 6); $opt = $pe + 24; $dd = $opt + $(if ($is64) { 112 } else { 96 }); $irva = [BitConverter]::ToUInt32($b, $dd + 8); $st = $opt + [BitConverter]::ToUInt16($b, $pe + 20)
        $r2o = { param($rva) for ($i = 0; $i -lt $nsec; $i++) { $s = $st + 40 * $i; $va = [BitConverter]::ToUInt32($b, $s + 12); $sz = [BitConverter]::ToUInt32($b, $s + 8); $raw = [BitConverter]::ToUInt32($b, $s + 20); if ($rva -ge $va -and $rva -lt $va + [math]::Max($sz, [BitConverter]::ToUInt32($b, $s + 16))) { return $rva - $va + $raw } }; -1 }
        $names = @(); if ($irva) { $o = & $r2o $irva; while ($o -ge 0) { $nrva = [BitConverter]::ToUInt32($b, $o + 12); if (-not $nrva) { break }; $no = & $r2o $nrva; $e = $no; while ($b[$e]) { $e++ }; $names += [Text.Encoding]::ASCII.GetString($b, $no, $e - $no); $o += 20 } }
        [PSCustomObject]@{ Is64 = $is64; Imports = $names } }
    $info = & $read $a.ExePath; "$(Split-Path $a.ExePath -Leaf): $(if ($info.Is64) { '64-bit' } else { '32-bit' }), imports $($info.Imports.Count) DLLs"
    $sys = if ($info.Is64) { "$env:SystemRoot\System32" } else { "$env:SystemRoot\SysWOW64" }
    $search = @((Split-Path $a.ExePath), $sys, $env:SystemRoot) + ($env:Path -split ';')
    foreach ($d in $info.Imports) {
        if ($d -match '^(api|ext)-ms-') { continue }
        $hit = $search | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ $d)) } | Select-Object -First 1
        $hint = switch -regex ($d) { '^(msvcp|vcruntime|vcomp|mfc|concrt)1[0-4]' { 'VC++ 2010-2022 redistributable' } '^(msvcr|msvcp)1[0-2]0' { 'VC++ 2010/2012/2013' } '^d3dx|^xinput1_[123]|^x3daudio|^xaudio2_[0-7]' { 'DirectX June 2010 runtime' } '^mscoree' { '.NET Framework' } default { '' } }
        [PSCustomObject]@{ Dll = $d; Found = [bool]$hit; Where = $hit; Fix = if (-not $hit) { $hint } else { '' } }
    }
}
Add-TfxPro -Id 'app-installer-type' -Cat $T -Refs '143' -Params @('File') -En 'Detect installer type and silent switches' -He 'זיהוי סוג מתקין ומתגים שקטים' -Run {
    param($a)
    $f = Get-Item -LiteralPath $a.File; $bytes = [IO.File]::ReadAllBytes($f.FullName); $txt = [Text.Encoding]::ASCII.GetString($bytes, 0, [math]::Min($bytes.Length, 4MB))
    $kind, $sw = switch -regex ($txt) {
        'Inno Setup' { 'Inno Setup', '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'; break }
        'Nullsoft|NSIS' { 'NSIS', '/S'; break }
        'InstallShield' { 'InstallShield', '/s /v"/qn REBOOT=ReallySuppress"'; break }
        'WiX Toolset|WixBundle|\.wixburn' { 'WiX Burn bundle', '/quiet /norestart'; break }
        'Squirrel' { 'Squirrel (per-user)', '--silent'; break }
        'Advanced Installer' { 'Advanced Installer', '/exenoui /qn'; break }
        'Setup Factory' { 'Setup Factory', '/S'; break }
        '7-Zip|7zS\.sfx' { '7-Zip SFX', '-y'; break }
        'WinRAR SFX' { 'WinRAR SFX', '-s2'; break }
        default { 'Unknown', '/S or /quiet (test in Sandbox: sec-sandbox)' }
    }
    if ($f.Extension -eq '.msi') { $kind = 'MSI'; $sw = "msiexec /i `"$($f.Name)`" /qn /norestart /l*v install.log" }
    if ($f.Extension -in '.msix', '.appx', '.msixbundle') { $kind = 'MSIX'; $sw = 'Add-AppxPackage -Path <file>' }
    [PSCustomObject]@{ File = $f.Name; Type = $kind; Silent = $sw; Signer = Get-TfxSigned $f.FullName; SHA256 = (Get-FileHash $f.FullName).Hash; MB = [math]::Round($f.Length / 1MB, 1) }
}
Add-TfxPro -Id 'app-offline-checksums' -Cat $T -Refs '5' -En 'Build / verify SHA-256 + signature manifest for OfflineApps and OfflineISOs' -He 'בניית ובדיקת מניפסט SHA-256 וחתימות ל-OfflineApps ו-OfflineISOs' -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $man = Join-Path $root 'checksums.json'
    $old = if (Test-Path $man) { Get-Content $man -Raw | ConvertFrom-Json } else { $null }
    $map = @{}; if ($old) { $old.PSObject.Properties | ForEach-Object { $map[$_.Name] = $_.Value } }
    $rows = foreach ($f in Get-ChildItem (Join-Path $root 'OfflineApps'), (Join-Path $root 'OfflineISOs') -Recurse -File -ErrorAction SilentlyContinue) {
        $rel = $f.FullName.Substring($root.Length + 1); $h = (Get-FileHash $f.FullName -Algorithm SHA256).Hash
        $st = if (-not $map[$rel]) { 'NEW' } elseif ($map[$rel].Sha256 -eq $h) { 'OK' } else { 'CHANGED!' }
        $sig = if ($f.Extension -in '.exe', '.msi', '.msix', '.dll') { Get-TfxSigned $f.FullName } else { '' }
        $map[$rel] = [PSCustomObject]@{ Sha256 = $h; Size = $f.Length; Signer = $sig; Checked = (Get-Date).ToString('s') }
        [PSCustomObject]@{ File = $rel; Status = $st; Signer = $sig }
    }
    $map | ConvertTo-Json -Depth 3 | Set-Content $man -Encoding UTF8
    $rows | Sort-Object { $_.Status -ne 'CHANGED!' }, File; "Manifest: $man ($(@($rows).Count) files). CHANGED = file differs from the last check."
}

Add-TfxPro -Id 'app-winget-pins' -Cat $T -Refs '19,52' -En 'winget: upgrades available and pinned packages' -He 'winget: שדרוגים זמינים וחבילות נעולות' -Run { Invoke-TfxNative winget 'upgrade --include-unknown --accept-source-agreements' 300; 'Pinned:'; Invoke-TfxNative winget 'pin list' 60 }
Add-TfxPro -Id 'app-winget-pin' -Cat $T -Mode change -Refs '19' -Params @('Id') -En 'Pin a package (never auto-upgrade it)' -He 'נעילת חבילה (בלי שדרוג אוטומטי)' -Plan 'winget pin add --id <Id> --blocking' -Run { param($a); Invoke-TfxNative winget "pin add --id $($a.Id) --blocking --accept-source-agreements" }
Add-TfxPro -Id 'app-winget-unpin' -Cat $T -Mode change -Refs '19' -Params @('Id') -En 'Unpin a package' -He 'ביטול נעילת חבילה' -Plan 'winget pin remove --id <Id>' -Run { param($a); Invoke-TfxNative winget "pin remove --id $($a.Id)" }
Add-TfxPro -Id 'app-winget-upgrade-safe' -Cat $T -Mode change -Refs '19,52' -En 'Upgrade all unpinned packages silently' -He 'שדרוג כל החבילות שלא נעולות בשקט' -Plan 'winget upgrade --all --silent --accept-package-agreements (pinned skipped). Downloads installers.' -Run { Invoke-TfxNative winget 'upgrade --all --silent --accept-package-agreements --accept-source-agreements --disable-interactivity' 7200 | Select-Object -Last 30 }
Add-TfxPro -Id 'app-winget-repair' -Cat $T -Mode change -Refs '398,440' -En 'Repair winget (source index 0x8a15000f, reset sources, App Installer)' -He 'תיקון winget (מקור פגום, איפוס מקורות, App Installer)' -Plan "winget source reset --force; winget source update`r`nIf winget is missing: re-register Microsoft.DesktopAppInstaller`r`nShow proxy (netsh winhttp) because winget uses it" -Run {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Get-AppxPackage -AllUsers Microsoft.DesktopAppInstaller | ForEach-Object { Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppxManifest.xml" -ErrorAction SilentlyContinue }; 'Re-registered App Installer.' }
    Invoke-TfxNative winget 'source reset --force' 120; Invoke-TfxNative winget 'source update' 300
    Invoke-TfxNative netsh 'winhttp show proxy'
}
Add-TfxPro -Id 'app-msi-busy' -Cat $T -Refs '445' -En 'Windows Installer busy (1618), msiserver, pending installs' -He 'Windows Installer תפוס (1618) והתקנות ממתינות' -Run {
    Get-Service msiserver | Select-Object Name, Status, StartType
    Get-CimInstance Win32_Process -Filter "Name='msiexec.exe'" | Select-Object ProcessId, CreationDate, CommandLine
    "InProgress key: $(Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\InProgress')"
    "PendingFileRenameOperations: $(@(Get-TfxRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' 'PendingFileRenameOperations').Count) entries"
    "Reboot pending: $((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'))"
    'Last MSI errors:'; Get-TfxEvents -Log Application -Provider MsiInstaller -Days 7 -Max 8 -Level 2
}
Add-TfxPro -Id 'app-msi-unstick' -Cat $T -Mode change -Refs '445' -En 'Unstick Windows Installer (kill msiexec, clear InProgress, re-register)' -He 'שחרור Windows Installer תקוע' -Plan "Stop msiserver, kill stray msiexec.exe`r`nDelete HKLM\...\Installer\InProgress`r`nmsiexec /unregister + /regserver; start msiserver" -Run {
    Stop-Service msiserver -Force -ErrorAction SilentlyContinue; Get-Process msiexec -ErrorAction SilentlyContinue | Stop-Process -Force
    Remove-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\InProgress' -Recurse -Force -ErrorAction SilentlyContinue
    Invoke-TfxNative msiexec '/unregister' | Out-Null; Invoke-TfxNative msiexec '/regserver' | Out-Null; Start-Service msiserver -ErrorAction SilentlyContinue; 'Done. Try the installer again.'
}
Add-TfxPro -Id 'app-msi-sourcelist' -Cat $T -Refs '378' -En 'MSI products whose install source is gone ("network resource unavailable")' -He 'מוצרי MSI שמקור ההתקנה שלהם נעלם' -Run {
    $inst = New-Object -ComObject WindowsInstaller.Installer
    foreach ($p in $inst.Products) { try { $src = $inst.ProductInfo($p, 'InstallSource'); $n = $inst.ProductInfo($p, 'ProductName'); $lp = $inst.ProductInfo($p, 'LocalPackage'); if (($src -and -not (Test-Path -LiteralPath $src)) -or ($lp -and -not (Test-Path -LiteralPath $lp))) { [PSCustomObject]@{ Product = $n; Code = $p; SourceExists = [bool]($src -and (Test-Path -LiteralPath $src)); CachedMsiExists = [bool]($lp -and (Test-Path -LiteralPath $lp)); Source = $src } } } catch { } }
    'Missing cached MSI (C:\Windows\Installer) breaks repair/uninstall: get the same-version MSI and run app-msi-source-add.'
}
Add-TfxPro -Id 'app-msi-source-add' -Cat $T -Mode change -Refs '378' -Params @('ProductCode', 'Folder') -En 'Add a new source folder for an MSI product' -He 'הוספת תיקיית מקור למוצר MSI' -Plan 'WindowsInstaller.Installer: AddSource(<ProductCode>, "", <Folder>) - the folder must contain the same MSI version' -Run { param($a); $i = New-Object -ComObject WindowsInstaller.Installer; $i.AddSource($a.ProductCode, '', $a.Folder); "Added $($a.Folder)." }
Add-TfxPro -Id 'app-msi-orphans' -Cat $T -Refs '78,445' -En 'Orphaned uninstall entries (program folder gone)' -He 'רשומות הסרה יתומות (תיקיית התוכנה נעלמה)' -Run {
    Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and -not $_.SystemComponent } | ForEach-Object {
        $loc = $_.InstallLocation; $un = Get-TfxExePath "$($_.UninstallString)"
        $bad = ($loc -and -not (Test-Path -LiteralPath $loc)) -or ($un -and $un -notmatch 'msiexec' -and -not (Test-Path -LiteralPath $un))
        if ($bad) { [PSCustomObject]@{ Name = $_.DisplayName; Version = $_.DisplayVersion; Key = $_.PSChildName; Location = $loc; Uninstaller = $un } }
    }
}
Add-TfxPro -Id 'app-deep-uninstall' -Cat $T -Mode change -Refs '78' -Params @('Name') -En 'Deep uninstall: run uninstaller silently, then scrub leftovers' -He 'הסרה עמוקה: הסרה שקטה ואז ניקוי שאריות' -Plan "Find the app by <Name> in Uninstall keys`r`nRun QuietUninstallString / msiexec /x {code} /qn / UninstallString with detected silent switch`r`nThen list leftovers (Program Files, ProgramData, AppData folders, HKCU/HKLM Software\<Publisher>\<Name>, services, tasks) and move folders to TechFlex-Reports\leftovers-<name> (registry exported, then removed)" -Run {
    param($a)
    $e = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*$($a.Name)*" } | Select-Object -First 1
    if (-not $e) { "Not found: $($a.Name)"; return }
    "Uninstalling $($e.DisplayName) $($e.DisplayVersion)"
    if ($e.PSChildName -match '^\{[0-9A-F\-]{36}\}$' -and "$($e.UninstallString)" -match 'msiexec') { Invoke-TfxNative msiexec "/x $($e.PSChildName) /qn /norestart" 1800 | Out-Null }
    elseif ($e.QuietUninstallString) { Invoke-TfxNative cmd.exe "/c $($e.QuietUninstallString)" 1800 | Out-Null }
    elseif ($e.UninstallString) { $x = Get-TfxExePath $e.UninstallString; $sw = if ((Get-Content -LiteralPath $x -TotalCount 1 -ErrorAction SilentlyContinue) -or $true) { $t = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($x)); if ($t -match 'Inno Setup') { '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' } elseif ($t -match 'Nullsoft') { '/S' } else { '/S /quiet' } }; Invoke-TfxNative $x $sw 1800 | Out-Null }
    Start-Sleep 3
    $bk = Join-Path (Get-TfxReportDir) "leftovers-$($a.Name -replace '\W', '_')-$(Get-Date -Format yyyyMMdd-HHmm)"; New-Item -ItemType Directory $bk -Force | Out-Null
    $names = @($a.Name) + @("$($e.Publisher)" -split '[ ,\.]' | Where-Object { $_.Length -gt 3 -and $_ -notmatch '^(Inc|Ltd|LLC|Corporation|Software|GmbH|Technologies)$' } | Select-Object -First 1)
    foreach ($root in $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:APPDATA, $env:LOCALAPPDATA) { Get-ChildItem $root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*$($a.Name)*" } | ForEach-Object { try { Move-Item -LiteralPath $_.FullName -Destination $bk -Force -ErrorAction Stop; "Moved folder $($_.FullName)" } catch { "In use: $($_.FullName)" } } }
    foreach ($rk in 'HKCU\Software', 'HKLM\SOFTWARE', 'HKLM\SOFTWARE\WOW6432Node') { Get-ChildItem "Registry::$rk" -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like "*$($a.Name)*" } | ForEach-Object { Invoke-TfxNative reg "export `"$($_.Name)`" `"$bk\$($_.PSChildName -replace '\W', '_').reg`" /y" | Out-Null; Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue; "Removed key $($_.Name)" } }
    Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object TaskName -like "*$($a.Name)*" | ForEach-Object { Unregister-ScheduledTask -TaskName $_.TaskName -TaskPath $_.TaskPath -Confirm:$false; "Removed task $($_.TaskName)" }
    Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*$($a.Name)*" } | ForEach-Object { Stop-Service $_.Name -Force -ErrorAction SilentlyContinue; Invoke-TfxNative sc.exe "delete `"$($_.Name)`"" | Out-Null; "Removed service $($_.Name)" }
    "Leftovers backup: $bk"
}
Add-TfxPro -Id 'app-teams-dupes' -Cat $T -Refs '387,419' -En 'Teams: classic vs new, machine-wide installer, duplicates' -He 'Teams: קלאסי מול חדש, מתקין מכונה, כפילויות' -Run {
    [PSCustomObject]@{ NewTeams_MSIX = [bool](Get-AppxPackage -Name MSTeams -AllUsers -ErrorAction SilentlyContinue); ClassicPerUser = (Test-Path "$env:LOCALAPPDATA\Microsoft\Teams\current\Teams.exe"); MachineWideInstaller = [bool](Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName -match 'Teams Machine-Wide'); PersonalTeamsBuiltIn = [bool](Get-AppxPackage -Name MicrosoftTeams -ErrorAction SilentlyContinue); OutlookAddin = [bool](Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName -match 'Teams Meeting Add-in') }
}
Add-TfxPro -Id 'app-teams-classic-remove' -Cat $T -Mode change -Refs '387' -En 'Remove classic Teams and machine-wide installer (keep new Teams)' -He 'הסרת Teams קלאסי ומתקין המכונה (משאיר את החדש)' -Plan "Kill Teams.exe; run %LOCALAPPDATA%\Microsoft\Teams\Update.exe --uninstall -s for this user`r`nmsiexec /x Teams Machine-Wide Installer /qn`r`nRemove consumer 'MicrosoftTeams' (chat) AppX for this user`r`nDoes not touch MSTeams (new Teams)" -Run {
    Get-Process Teams -ErrorAction SilentlyContinue | Stop-Process -Force
    $u = "$env:LOCALAPPDATA\Microsoft\Teams\Update.exe"; if (Test-Path $u) { Invoke-TfxNative $u '--uninstall -s' 300 | Out-Null; 'Classic Teams removed for this user.' }
    Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName -match 'Teams Machine-Wide' | ForEach-Object { Invoke-TfxNative msiexec "/x $($_.PSChildName) /qn /norestart" 600 | Out-Null; 'Machine-Wide Installer removed.' }
    Get-AppxPackage -Name MicrosoftTeams -ErrorAction SilentlyContinue | Remove-AppxPackage -ErrorAction SilentlyContinue
    'Done.'
}
Add-TfxPro -Id 'app-sysinternals' -Cat $T -Mode launch -Refs '52' -Params @('Tool') -En 'Launch a Sysinternals tool (from USB or live.sysinternals.com)' -He 'הפעלת כלי Sysinternals (מה-USB או מהאתר)' -Run {
    param($a)
    $t = if ($a.Tool) { $a.Tool } else { 'procexp' }; if ($t -notmatch '\.exe$') { $t = "$t$(if ([Environment]::Is64BitOperatingSystem -and $t -in 'procexp', 'procmon', 'autoruns', 'tcpview', 'rammap', 'vmmap', 'sigcheck', 'handle', 'listdlls') { '64' }).exe" }
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $local = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Filter $t -ErrorAction SilentlyContinue | Select-Object -First 1
    $p = if ($local) { $local.FullName } else { "\\live.sysinternals.com\tools\$t" }
    Start-Process $p '-accepteula'; "Started $p"
}
Add-TfxPro -Id 'app-rsat' -Cat $T -Refs '128,291' -En 'RSAT and Features on Demand status' -He 'מצב RSAT ותכונות לפי דרישה' -Run { Get-WindowsCapability -Online -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^Rsat|OpenSSH|Language|Print\.Management|WMIC|Media\.WindowsMediaPlayer|Microsoft\.Windows\.Notepad|Browser\.InternetExplorer|NetFX3|Tools\.Graphics' } | Select-Object Name, State }
Add-TfxPro -Id 'app-rsat-install' -Cat $T -Mode change -Refs '128,291' -Params @('Name') -En 'Install RSAT / Feature on Demand (online, or from FoD ISO on USB)' -He 'התקנת RSAT / תכונה לפי דרישה' -Plan "Add-WindowsCapability -Online -Name <Name> (e.g. Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0, or 'rsat-all')`r`nIf OfflineFoD\ or a mounted FoD ISO exists, use it as -Source with -LimitAccess" -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $src = @((Join-Path $root 'OfflineFoD')) + (Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root 'LanguagesAndOptionalFeatures' }) | Where-Object { Test-Path $_ } | Select-Object -First 1
    $names = if ($a.Name -eq 'rsat-all') { (Get-WindowsCapability -Online | Where-Object { $_.Name -like 'Rsat*' -and $_.State -ne 'Installed' }).Name } else { @($a.Name) }
    foreach ($n in $names) { try { if ($src) { Add-WindowsCapability -Online -Name $n -Source $src -LimitAccess -ErrorAction Stop | Out-Null } else { Add-WindowsCapability -Online -Name $n -ErrorAction Stop | Out-Null }; "$n installed" } catch { "${n}: $($_.Exception.Message.Split("`n")[0])" } }
}
Add-TfxPro -Id 'app-optional-feature' -Cat $T -Mode change -Refs '128' -Params @('Feature') -En 'Enable a Windows optional feature (SMB1 client, Telnet, IIS, Hyper-V, Sandbox...)' -He 'הפעלת תכונת Windows אופציונלית' -Plan 'Enable-WindowsOptionalFeature -Online -FeatureName <Feature> -All -NoRestart' -Run { param($a); Enable-WindowsOptionalFeature -Online -FeatureName $a.Feature -All -NoRestart | Select-Object Online, RestartNeeded }
Add-TfxPro -Id 'app-edge-iemode' -Cat $T -Refs '405' -En 'Edge IE mode policy and site list' -He 'מדיניות מצב IE ב-Edge ורשימת אתרים' -Run { Get-TfxRegReport @(@{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'InternetExplorerIntegrationLevel'; Note = '1 = IE mode' }, @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'InternetExplorerIntegrationSiteList' }, @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'InternetExplorerIntegrationReloadInIEModeAllowed' }) }
Add-TfxPro -Id 'app-edge-iemode-set' -Cat $T -Mode change -Refs '405' -Params @('Sites') -En 'Configure Edge IE mode for legacy portals (site list)' -He 'הגדרת מצב IE ב-Edge לפורטלים ישנים' -Plan "Write %ProgramData%\TechFlex\ie-sites.xml (Enterprise Mode v2) with each site in <Sites> (comma separated) as open-in IE11`r`nPolicies: InternetExplorerIntegrationLevel=1, InternetExplorerIntegrationSiteList=file path, ReloadInIEModeAllowed=1" -Run {
    param($a)
    $dir = Join-Path $env:ProgramData 'TechFlex'; New-Item -ItemType Directory $dir -Force | Out-Null; $f = "$dir\ie-sites.xml"
    $sites = "$($a.Sites)" -split '[,; ]' | Where-Object { $_ } | ForEach-Object { "  <site url=`"$([Security.SecurityElement]::Escape(($_ -replace '^https?://', '')))`"><compat-mode>Default</compat-mode><open-in>IE11</open-in></site>" }
    "<site-list version=`"1`">`r`n$($sites -join "`r`n")`r`n</site-list>" | Set-Content $f -Encoding UTF8
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; New-Item $k -Force | Out-Null; Set-ItemProperty $k InternetExplorerIntegrationLevel 1 -Type DWord; Set-ItemProperty $k InternetExplorerIntegrationSiteList "file:///$($f -replace '\\', '/')"; Set-ItemProperty $k InternetExplorerIntegrationReloadInIEModeAllowed 1 -Type DWord
    "Site list $f. Restart Edge; check edge://compat."
}
Add-TfxPro -Id 'app-webview2-repair' -Cat $T -Mode change -Refs '419,93' -En 'Repair / reinstall WebView2 runtime (Teams, Outlook, widgets blank)' -He 'תיקון/התקנה מחדש של WebView2' -Plan 'winget install Microsoft.EdgeWebView2Runtime --force (downloads); or OfflineApps\MicrosoftEdgeWebView2*.exe /silent /install' -Run {
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $off = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Filter 'MicrosoftEdgeWebView2*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($off) { Invoke-TfxNative $off.FullName '/silent /install' 900 } else { Invoke-TfxNative winget 'install --id Microsoft.EdgeWebView2Runtime -e --force --silent --accept-package-agreements --accept-source-agreements' 900 }
}
Add-TfxPro -Id 'app-intunewin' -Cat $T -Mode change -Refs '108' -Params @('SetupFile') -En 'Package an installer as .intunewin (IntuneWinAppUtil)' -He 'אריזת מתקין כ-.intunewin' -Plan "Needs IntuneWinAppUtil.exe in OfflineApps (Microsoft, free)`r`nCopy <SetupFile> to a clean staging folder, run IntuneWinAppUtil -c staging -s file -o TechFlex-Reports\intunewin -q`r`nPrint install/uninstall commands detected by app-installer-type" -Run {
    param($a)
    $root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $tool = Get-ChildItem (Join-Path $root 'OfflineApps') -Recurse -Filter IntuneWinAppUtil.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $tool) { 'Put IntuneWinAppUtil.exe in OfflineApps (github.com/microsoft/Microsoft-Win32-Content-Prep-Tool).'; return }
    $stage = Join-Path $env:TEMP "tfx-intune-$(Get-Random)"; New-Item -ItemType Directory $stage | Out-Null; Copy-Item -LiteralPath $a.SetupFile $stage
    $out = Join-Path (Get-TfxReportDir) 'intunewin'; New-Item -ItemType Directory $out -Force | Out-Null
    Invoke-TfxNative $tool.FullName "-c `"$stage`" -s `"$(Split-Path $a.SetupFile -Leaf)`" -o `"$out`" -q" 900
    Invoke-TfxPro -Id 'app-installer-type' -Arguments @{ File = $a.SetupFile }
    Remove-Item $stage -Recurse -Force; "Output: $out"
}
Add-TfxPro -Id 'app-script-sign' -Cat $T -Mode change -Refs '112' -Params @('ScriptPath') -En 'Sign a PowerShell script (self-signed code-signing cert, trusted on this PC)' -He 'חתימה על סקריפט PowerShell (תעודה עצמית)' -Plan "Create (once) a CN=TechFlex Code Signing certificate in CurrentUser\My, valid 3 years`r`nTrust it in LocalMachine\Root and TrustedPublisher`r`nSet-AuthenticodeSignature <ScriptPath> with timestamp (if online)" -Run {
    param($a)
    $c = Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert | Where-Object Subject -eq 'CN=TechFlex Code Signing' | Select-Object -First 1
    if (-not $c) { $c = New-SelfSignedCertificate -Subject 'CN=TechFlex Code Signing' -Type CodeSigningCert -CertStoreLocation Cert:\CurrentUser\My -NotAfter (Get-Date).AddYears(3); $tmp = Join-Path $env:TEMP 'tfx-cs.cer'; Export-Certificate -Cert $c -FilePath $tmp | Out-Null; Import-Certificate $tmp -CertStoreLocation Cert:\LocalMachine\Root | Out-Null; Import-Certificate $tmp -CertStoreLocation Cert:\LocalMachine\TrustedPublisher | Out-Null; Remove-Item $tmp }
    $r = try { Set-AuthenticodeSignature -FilePath $a.ScriptPath -Certificate $c -TimestampServer 'http://timestamp.digicert.com' -ErrorAction Stop } catch { Set-AuthenticodeSignature -FilePath $a.ScriptPath -Certificate $c }
    "$($r.Status) - $($a.ScriptPath). Other PCs need the certificate in Root + TrustedPublisher for AllSigned."
}
Add-TfxPro -Id 'app-ps-ast-check' -Cat $T -Refs '145' -Params @('ScriptPath') -En 'Safety scan of a script before running it (dangerous commands)' -He 'בדיקת בטיחות לסקריפט לפני הרצה (פקודות מסוכנות)' -Run {
    param($a)
    $tok = $null; $err = $null; $ast = [System.Management.Automation.Language.Parser]::ParseFile($a.ScriptPath, [ref]$tok, [ref]$err)
    if ($err) { "Parse errors: $($err.Count)"; $err | Select-Object -First 5 | ForEach-Object { "  line $($_.Extent.StartLineNumber): $($_.Message)" } }
    $risk = @{ 'Remove-Item' = 'deletes files'; 'Format-Volume' = 'formats a drive'; 'Clear-Disk' = 'wipes a disk'; 'Remove-Partition' = 'deletes a partition'; 'Initialize-Disk' = 'initializes a disk'; 'Invoke-Expression' = 'runs dynamic code'; 'iex' = 'runs dynamic code'; 'Invoke-WebRequest' = 'downloads'; 'iwr' = 'downloads'; 'Start-BitsTransfer' = 'downloads'; 'Set-MpPreference' = 'changes Defender'; 'Add-MpPreference' = 'adds Defender exclusions'; 'New-LocalUser' = 'creates a user'; 'Add-LocalGroupMember' = 'adds to a group'; 'Set-ExecutionPolicy' = 'changes policy'; 'Stop-Computer' = 'shuts down'; 'Restart-Computer' = 'restarts'; 'bcdedit' = 'changes boot'; 'vssadmin' = 'shadow copies (delete = ransomware sign)'; 'cipher' = 'wipes free space'; 'diskpart' = 'disk changes'; 'reg' = 'registry'; 'Remove-ItemProperty' = 'deletes registry values'; 'Disable-NetAdapter' = 'disconnects'; 'Set-NetFirewallProfile' = 'firewall'; 'netsh' = 'network config' }
    $cmds = $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.CommandAst] }, $true)
    $cmds | ForEach-Object { $n = $_.GetCommandName(); if ($n -and $risk.ContainsKey($n)) { [PSCustomObject]@{ Line = $_.Extent.StartLineNumber; Command = $n; Risk = $risk[$n]; Text = $_.Extent.Text.Substring(0, [math]::Min(100, $_.Extent.Text.Length)) } } }
    if ((Get-Content -LiteralPath $a.ScriptPath -Raw) -match 'FromBase64String|-enc(odedcommand)?\s') { 'Contains Base64 / encoded command: inspect carefully.' }
    "Commands: $(@($cmds).Count). Signature: $((Get-AuthenticodeSignature $a.ScriptPath).Status)"
}

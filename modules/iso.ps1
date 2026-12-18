# iso.ps1
# Official Windows (8.1, 10, 11) & Windows Server (2012 R2 - 2025) ISO Downloader (via Microsoft / Fido)
# and UEFI-compatible Bootable USB Creator (with automatic >4GB install.wim FAT32 splitting via DISM).

function Get-WindowsIsoCatalog {
    return @(
        [PSCustomObject]@{ Id = 'Win11'; Name = 'Windows 11 (All Releases & Editions)'; Engine = 'Fido'; FidoWin = '11'; EvalUrl = 'https://www.microsoft.com/software-download/windows11' },
        [PSCustomObject]@{ Id = 'Win10'; Name = 'Windows 10 (All Releases & Editions)'; Engine = 'Fido'; FidoWin = '10'; EvalUrl = 'https://www.microsoft.com/software-download/windows10ISO' },
        [PSCustomObject]@{ Id = 'Win81'; Name = 'Windows 8.1'; Engine = 'Fido'; FidoWin = '8.1'; EvalUrl = 'https://www.microsoft.com/software-download/windows8ISO' },
        [PSCustomObject]@{ Id = 'Srv2025'; Name = 'Windows Server 2025 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2025' },
        [PSCustomObject]@{ Id = 'Srv2022'; Name = 'Windows Server 2022 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2022' },
        [PSCustomObject]@{ Id = 'Srv2019'; Name = 'Windows Server 2019 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2019' },
        [PSCustomObject]@{ Id = 'Srv2016'; Name = 'Windows Server 2016 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2016' },
        [PSCustomObject]@{ Id = 'Srv2012R2'; Name = 'Windows Server 2012 R2 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2012-r2' }
    )
}

function Get-WindowsIsoReleases {
    param([Parameter(Mandatory)][string]$OsId)
    switch ($OsId) {
        'Win11' {
            return @(
                'Latest (Microsoft Official Current)',
                '26H2 (Build 26300.9457 - 2026.09)'
            )
        }
        'Win10' {
            return @(
                'Latest (Microsoft Official Current)',
                '22H2'
            )
        }
        'Win81' { return @('Latest (8.1 Update 3 - Build 9600)') }
        default { return @('Evaluation (180-Day ISO)') }
    }
}

function Get-WindowsIsoEditions {
    param([Parameter(Mandatory)][string]$OsId)
    switch ($OsId) {
        'Win11' { return @('Home/Pro/Edu (Multi-Edition)', 'Windows 11 Home', 'Windows 11 Pro', 'Windows 11 Pro for Workstations', 'Windows 11 Education') }
        'Win10' { return @('Home/Pro/Edu (Multi-Edition)', 'Windows 10 Home', 'Windows 10 Pro', 'Windows 10 Pro for Workstations', 'Windows 10 Education') }
        'Win81' { return @('Windows 8.1 (Home / Pro)') }
        default { return @('Standard / Datacenter (Desktop Experience + Core)') }
    }
}

function Get-FidoLiveReleases {
    param(
        [Parameter(Mandatory)][string]$FidoWin,
        [Parameter(Mandatory)][string]$WorkDir,
        [scriptblock]$LogCallback
    )
    $fidoPath = Get-FidoScriptPath -WorkDir $WorkDir -LogCallback $LogCallback
    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$fidoPath`" -Win $FidoWin -Rel List"
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()
    $rels = @($stdout -split "`r?`n" | ForEach-Object { ($_ -replace '^\s*-\s*', '').Trim() } | Where-Object { $_ -and $_ -notmatch '^Please|^Reading|^Available|^http' })
    return @('Latest (Microsoft Official Current)') + $rels
}

function Get-ConnectedUsbDrives {
    $list = @()
    try {
        $usbDisks = @(Get-Disk -ErrorAction SilentlyContinue | Where-Object { $_.BusType -eq 'USB' -and $_.Size -gt 1GB })
        foreach ($d in $usbDisks) {
            $sizeGb = [math]::Round($d.Size / 1GB, 1)
            $letters = @(Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter } | Select-Object -ExpandProperty DriveLetter)
            $letterStr = if ($letters.Count -gt 0) { ($letters | ForEach-Object { "${_}:" }) -join ', ' } else { 'Unallocated' }
            $list += [PSCustomObject]@{
                DiskNumber   = $d.Number
                FriendlyName = $d.FriendlyName
                SizeGB       = $sizeGb
                DriveLetters = $letterStr
                Display      = "Disk #$($d.Number) - $($d.FriendlyName) ($sizeGb GB) [$letterStr]"
            }
        }
    }
    catch { }
    return @($list)
}

function Get-FidoScriptPath {
    param(
        [Parameter(Mandatory)][string]$WorkDir,
        [scriptblock]$LogCallback
    )
    if (-not (Test-Path -LiteralPath $WorkDir)) {
        New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
    }
    $fidoPath = Join-Path $WorkDir 'Fido.ps1'
    $fresh = (Test-Path -LiteralPath $fidoPath) -and ((Get-Item -LiteralPath $fidoPath).LastWriteTime -gt (Get-Date).AddDays(-14))
    if (-not $fresh) {
        if ($LogCallback) { & $LogCallback 'Downloading Fido.ps1 (official Rufus Microsoft ISO fetcher)...' 'INFO' }
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/pbatard/Fido/master/Fido.ps1' -OutFile $fidoPath -UseBasicParsing
    }
    return $fidoPath
}

function Invoke-DownloadWindowsIso {
    param(
        [Parameter(Mandatory)][psobject]$CatalogItem,
        [string]$Release = 'Latest',
        [string]$Edition = 'Home/Pro/Edu (Multi-Edition)',
        [string]$Language = 'English',
        [string]$Architecture = 'x64',
        [Parameter(Mandatory)][string]$OutDir,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    if (-not (Test-Path -LiteralPath $OutDir)) {
        New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
    }

    if ($CatalogItem.Engine -eq 'EvalCenter') {
        & $log "Opening Microsoft Evaluation Center for $($CatalogItem.Name)..." 'INFO'
        & $log "URL: $($CatalogItem.EvalUrl)" 'INFO'
        Start-Process $CatalogItem.EvalUrl
        & $log 'Download the ISO from Microsoft Evaluation Center, then click "Burn Local ISO to USB" to write it to your USB.' 'OK'
        return $null
    }

    $fidoPath = Get-FidoScriptPath -WorkDir $OutDir -LogCallback $LogCallback
    & $log "Resolving official Microsoft ISO URL for $($CatalogItem.Name) [$Release | $Edition] ($Language / $Architecture)..." 'INFO'

    $fidoRel = $Release
    if ($Release -match '^([0-9]{2}H[12]|2004|1909)\b') { $fidoRel = $Matches[1] }
    $relArg = if ($fidoRel -and $fidoRel -notmatch '^Latest') { " -Rel `"$fidoRel`"" } else { '' }
    $edArg = if ($Edition -match 'Education') { ' -Ed "Edu"' } else { '' }

    $runFidoUrl = {
        param([string]$ExtraArgs)
        $psi = [System.Diagnostics.ProcessStartInfo]::new()
        $psi.FileName = 'powershell.exe'
        $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$fidoPath`" -Win $($CatalogItem.FidoWin)$ExtraArgs -GetUrl"
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        $stdout = $proc.StandardOutput.ReadToEnd()
        $stderr = $proc.StandardError.ReadToEnd()
        $proc.WaitForExit()
        $errLines = @($stdout -split "`r?`n" | Where-Object { $_ -and $_ -notmatch '^https?://' } | Select-Object -Last 3) -join ' | '
        return @{ Url = $found; Stderr = $(if ($stderr.Trim()) { $stderr.Trim() } else { $errLines }) }
    }

    $res = & $runFidoUrl "$relArg$edArg -Lang `"$Language`" -Arch $Architecture"
    if (-not $res.Url -and $relArg) {
        & $log "Release '$Release' is no longer served directly by Microsoft. Falling back to Latest available release..." 'WARN'
        $res = & $runFidoUrl "$edArg -Lang `"$Language`" -Arch $Architecture"
    }
    $url = $res.Url
    $stderr = $res.Stderr
    if (-not $url) {
        & $log "Could not auto-resolve direct URL via Fido ($stderr). Opening official Microsoft page..." 'WARN'
        Start-Process $CatalogItem.EvalUrl
        return $null
    }

    & $log "Resolved Microsoft CDN URL: $($url.Substring(0, [math]::Min(90, $url.Length)))..." 'OK'
    $fileName = "$($CatalogItem.Id)-$Release-$Language-$Architecture.iso" -replace '[^A-Za-z0-9\.\-_]', '_'
    $isoPath = Join-Path $OutDir $fileName
    $partialIso = "$isoPath.partial"
    & $log "Downloading ISO to $isoPath (this may take several minutes)..." 'INFO'

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $req = [System.Net.HttpWebRequest]::Create($url)
    $resp = $req.GetResponse()
    $totalBytes = $resp.ContentLength
    $inStream = $resp.GetResponseStream()
    if (Test-Path -LiteralPath $partialIso) { Remove-Item -LiteralPath $partialIso -Force -ErrorAction SilentlyContinue }
    $outStream = [System.IO.File]::Create($partialIso)
    $downloadOk = $false
    try {
        $buf = New-Object byte[] 65536
        $readTotal = 0L
        $lastReport = Get-Date
        while (($read = $inStream.Read($buf, 0, $buf.Length)) -gt 0) {
            $outStream.Write($buf, 0, $read)
            $readTotal += $read
            if (((Get-Date) - $lastReport).TotalSeconds -ge 3) {
                $mb = [math]::Round($readTotal / 1MB, 1)
                if ($totalBytes -gt 0) {
                    $pct = [math]::Round(($readTotal / $totalBytes) * 100, 1)
                    $totMb = [math]::Round($totalBytes / 1MB, 0)
                    & $log "  Downloading ISO: $mb MB / $totMb MB ($pct%)" 'INFO'
                } else {
                    & $log "  Downloading ISO: $mb MB..." 'INFO'
                }
                $lastReport = Get-Date
            }
        }
        $downloadOk = $true
    }
    finally {
        $outStream.Close()
        $inStream.Close()
        $resp.Close()
        if (-not $downloadOk -and (Test-Path -LiteralPath $partialIso)) {
            Remove-Item -LiteralPath $partialIso -Force -ErrorAction SilentlyContinue
        }
    }
    Move-Item -LiteralPath $partialIso -Destination $isoPath -Force

    & $log "ISO downloaded successfully: $isoPath" 'OK'
    return $isoPath
}

function Write-IsoToUsb {
    param(
        [Parameter(Mandatory)][string]$IsoPath,
        [Parameter(Mandatory)][int]$DiskNumber,
        [hashtable]$CustomOptions = $null,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    if (-not (Test-Path -LiteralPath $IsoPath)) {
        throw "ISO file not found: $IsoPath"
    }

    $disk = Get-Disk -Number $DiskNumber -ErrorAction Stop
    if ($disk.BusType -ne 'USB') {
        throw "Safety abort: Disk #$DiskNumber is not a USB drive (BusType=$($disk.BusType))."
    }

    & $log "Preparing USB Disk #$DiskNumber ($($disk.FriendlyName))..." 'INFO'
    Clear-Disk -Number $DiskNumber -RemoveData -RemoveOEM -Confirm:$false -ErrorAction Stop
    Initialize-Disk -Number $DiskNumber -PartitionStyle GPT -ErrorAction Stop
    # Windows refuses to format FAT32 partitions larger than 32 GB
    $maxFat32 = [int64](31.9GB)
    if ($disk.Size -gt $maxFat32) {
        & $log 'USB drive exceeds 32 GB; creating a 31.9 GB FAT32 UEFI boot partition...' 'INFO'
        $part = New-Partition -DiskNumber $DiskNumber -Size $maxFat32 -AssignDriveLetter -ErrorAction Stop
    }
    else {
        $part = New-Partition -DiskNumber $DiskNumber -UseMaximumSize -AssignDriveLetter -ErrorAction Stop
    }
    $usbLetter = $part.DriveLetter
    & $log "Formatting ${usbLetter}: as FAT32 (UEFI compatible)..." 'INFO'
    Format-Volume -DriveLetter $usbLetter -FileSystem FAT32 -NewFileSystemLabel 'TECHFLEX_OS' -Confirm:$false -ErrorAction Stop | Out-Null

    & $log "Mounting ISO: $IsoPath" 'INFO'
    $img = Mount-DiskImage -ImagePath $IsoPath -PassThru -ErrorAction Stop
    try {
        $isoLetter = ($img | Get-Volume).DriveLetter
        if (-not $isoLetter) { throw 'Failed to resolve mounted ISO drive letter.' }
        $srcRoot = "${isoLetter}:\"
        $dstRoot = "${usbLetter}:\"

        $wimPath = Join-Path $srcRoot 'sources\install.wim'
        $needsSplit = $false
        if (Test-Path -LiteralPath $wimPath) {
            $wimSize = (Get-Item -LiteralPath $wimPath).Length
            if ($wimSize -gt 3.9GB) { $needsSplit = $true }
        }

        if ($needsSplit) {
            & $log 'install.wim exceeds 4GB FAT32 limit — copying base files and splitting WIM via DISM...' 'INFO'
            & robocopy.exe $srcRoot $dstRoot /E /XF install.wim /NFL /NDL /NJH /NJS | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying ISO files to USB (ExitCode: $LASTEXITCODE)." }
            $dstSources = Join-Path $dstRoot 'sources'
            if (-not (Test-Path -LiteralPath $dstSources)) { New-Item -ItemType Directory -Path $dstSources -Force | Out-Null }
            $swmOut = Join-Path $dstSources 'install.swm'
            & $log "Running: Dism /Split-Image /ImageFile:`"$wimPath`" /SWMFile:`"$swmOut`" /FileSize:3800" 'INFO'
            & dism.exe /Split-Image /ImageFile:"$wimPath" /SWMFile:"$swmOut" /FileSize:3800 2>&1 | ForEach-Object {
                $t = "$_".Trim()
                if ($t) { & $log "  $t" 'INFO' }
            }
            if ($LASTEXITCODE -ne 0) { throw "DISM /Split-Image failed with ExitCode $LASTEXITCODE." }
        }
        else {
            & $log "Copying ISO contents from $srcRoot to $dstRoot ..." 'INFO'
            & robocopy.exe $srcRoot $dstRoot /E /NFL /NDL /NJH /NJS | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying ISO files to USB (ExitCode: $LASTEXITCODE)." }
        }

        $bootsect = Join-Path $srcRoot 'boot\bootsect.exe'
        if (Test-Path -LiteralPath $bootsect) {
            & $log "Applying boot sector to ${usbLetter}:..." 'INFO'
            & $bootsect /nt60 "${usbLetter}:" /force 2>&1 | Out-Null
        }

        & $log "Bootable USB created successfully on ${usbLetter}: (Disk #$DiskNumber)!" 'OK'

        if ($CustomOptions) {
            Apply-CustomUnattendedToRoot -TargetRoot $dstRoot -CustomOptions $CustomOptions -LogCallback $LogCallback
        }
    }
    finally {
        Dismount-DiskImage -ImagePath $IsoPath -ErrorAction SilentlyContinue | Out-Null
    }
}

function New-TechFlexAutounattendXml {
    param(
        [bool]$BypassWin11 = $true,
        [bool]$SkipOobe = $true,
        [bool]$HasPostInstall = $false,
        [string]$LocalUsername = '',
        [string]$LocalPassword = '',
        [string]$ComputerName = '',
        [bool]$AutoLogon = $true,
        [string]$Architecture = 'amd64'
    )

    $winPeBlock = ''
    if ($BypassWin11) {
        $winPeBlock = @"
  <settings pass="windowsPE">
    <component name="Microsoft-Windows-Setup" processorArchitecture="$Architecture" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassTPMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>2</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassSecureBootCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>3</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassRAMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>4</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassCPUCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>5</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassStorageCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>6</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassDiskCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>7</Order><Path>reg add HKLM\SYSTEM\Setup\MoSetup /v AllowUpgradesWithUnsupportedTPMOrCPU /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
      </RunSynchronous>
    </component>
  </settings>
"@
    }

    $compNameXml = ''
    if (-not [string]::IsNullOrWhiteSpace($ComputerName)) {
        $escPc = [System.Security.SecurityElement]::Escape($ComputerName.Trim())
        $compNameXml = "      <ComputerName>$escPc</ComputerName>`r`n"
    }

    $specBlock = ''
    if ($SkipOobe -or $compNameXml) {
        $specComponents = [System.Text.StringBuilder]::new()
        if ($SkipOobe) {
            [void]$specComponents.AppendLine(@"
    <component name="Microsoft-Windows-Deployment" processorArchitecture="$Architecture" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>reg add HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE /v BypassNRO /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
      </RunSynchronous>
    </component>
"@)
        }
        if ($compNameXml) {
            [void]$specComponents.AppendLine(@"
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="$Architecture" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
$compNameXml    </component>
"@)
        }
        $specBlock = "  <settings pass=`"specialize`">`r`n$($specComponents.ToString())  </settings>`r`n"
    }

    $userAccountsXml = ''
    $autoLogonXml = ''
    $reservedUsers = @('administrator', 'guest', 'defaultaccount', 'wdagutilityaccount')
    if (-not [string]::IsNullOrWhiteSpace($LocalUsername) -and ($reservedUsers -notcontains $LocalUsername.Trim().ToLowerInvariant())) {
        $escUser = [System.Security.SecurityElement]::Escape($LocalUsername.Trim())
        $escPass = [System.Security.SecurityElement]::Escape($LocalPassword)
        $userAccountsXml = @"
      <UserAccounts>
        <LocalAccounts>
          <LocalAccount wcm:action="add">
            <Name>$escUser</Name>
            <DisplayName>$escUser</DisplayName>
            <Group>Administrators</Group>
            <Password>
              <Value>$escPass</Value>
              <PlainText>true</PlainText>
            </Password>
          </LocalAccount>
        </LocalAccounts>
      </UserAccounts>
"@
        if ($AutoLogon) {
            $autoLogonXml = @"
      <AutoLogon>
        <Enabled>true</Enabled>
        <LogonCount>1</LogonCount>
        <Username>$escUser</Username>
        <Password>
          <Value>$escPass</Value>
          <PlainText>true</PlainText>
        </Password>
      </AutoLogon>
"@
        }
    }

    $oobeXml = ''
    if ($SkipOobe) {
        $oobeXml = @"
      <OOBE>
        <HideEULAPage>true</HideEULAPage>
        <HideOEMRegistrationScreen>true</HideOEMRegistrationScreen>
        <HideOnlineAccountScreens>true</HideOnlineAccountScreens>
        <HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE>
        <ProtectYourPC>3</ProtectYourPC>
      </OOBE>
"@
    }

    $firstLogonXml = ''
    if ($HasPostInstall) {
        $firstLogonXml = @"
      <FirstLogonCommands>
        <SynchronousCommand wcm:action="add">
          <Order>1</Order>
          <Description>TechFlex Post-Install Automation</Description>
          <CommandLine>powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\TechFlexPostInstall\postinstall.ps1</CommandLine>
        </SynchronousCommand>
      </FirstLogonCommands>
"@
    }

    return @"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
$winPeBlock$specBlock  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="$Architecture" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
$oobeXml$userAccountsXml$autoLogonXml$firstLogonXml    </component>
  </settings>
</unattend>
"@
}

function Apply-CustomUnattendedToRoot {
    param(
        [Parameter(Mandatory)][string]$TargetRoot,
        [Parameter(Mandatory)][hashtable]$CustomOptions,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $hasApps = ($CustomOptions.WingetIds -and $CustomOptions.WingetIds.Count -gt 0)
    $hasDebloat = [bool]$CustomOptions.AutoDebloat
    $hasPost = ($hasApps -or $hasDebloat)

    $archVal = if ([string]$CustomOptions.Architecture -eq 'x86') { 'x86' } elseif ([string]$CustomOptions.Architecture -eq 'arm64') { 'arm64' } else { 'amd64' }
    $xml = New-TechFlexAutounattendXml `
        -BypassWin11 ([bool]$CustomOptions.BypassWin11) `
        -SkipOobe ([bool]$CustomOptions.SkipOobe) `
        -HasPostInstall $hasPost `
        -LocalUsername ([string]$CustomOptions.LocalUsername) `
        -LocalPassword ([string]$CustomOptions.LocalPassword) `
        -ComputerName ([string]$CustomOptions.ComputerName) `
        -AutoLogon ([bool]$CustomOptions.AutoLogon) `
        -Architecture $archVal
    $unattendPath = Join-Path $TargetRoot 'autounattend.xml'
    [System.IO.File]::WriteAllText($unattendPath, $xml, [System.Text.UTF8Encoding]::new($false))
    & $log "Injected autounattend.xml (BypassWin11=$($CustomOptions.BypassWin11), SkipOobe=$($CustomOptions.SkipOobe), PostInstall=$hasPost)." 'OK'

    if ($hasPost) {
        $postDir = Join-Path $TargetRoot 'sources\$OEM$\$1\TechFlexPostInstall'
        if (-not (Test-Path -LiteralPath $postDir)) {
            New-Item -ItemType Directory -Path $postDir -Force | Out-Null
        }

        $sb = [System.Text.StringBuilder]::new()
        [void]$sb.AppendLine('# TechFlex Toolkit Automated Post-Install Script')
        [void]$sb.AppendLine('$ErrorActionPreference = "SilentlyContinue"')
        [void]$sb.AppendLine('Start-Transcript -Path "C:\TechFlexPostInstall\postinstall.log" -Append')

        if ($hasDebloat) {
            [void]$sb.AppendLine('# === Auto-Debloat & Privacy Hardening ===')
            [void]$sb.AppendLine('foreach ($pat in @("Clipchamp.Clipchamp","Microsoft.BingNews","Microsoft.BingWeather","Microsoft.GetHelp","Microsoft.Getstarted","Microsoft.MicrosoftOfficeHub","Microsoft.MicrosoftSolitaireCollection","Microsoft.People","Microsoft.WindowsFeedbackHub","Microsoft.XboxGamingOverlay","Microsoft.YourPhone","Microsoft.549981C3F5F10","MicrosoftTeams")) {')
            [void]$sb.AppendLine('  Get-AppxPackage -Name "*$pat*" -AllUsers | Remove-AppxPackage -AllUsers')
            [void]$sb.AppendLine('  Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like "*$pat*" } | Remove-AppxProvisionedPackage -Online | Out-Null')
            [void]$sb.AppendLine('}')
            [void]$sb.AppendLine('reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" /v AllowTelemetry /t REG_DWORD /d 0 /f | Out-Null')
            [void]$sb.AppendLine('reg add "HKCU\Software\Policies\Microsoft\Windows\Explorer" /v DisableSearchBoxSuggestions /t REG_DWORD /d 1 /f | Out-Null')
            [void]$sb.AppendLine('reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v HideFileExt /t REG_DWORD /d 0 /f | Out-Null')
            [void]$sb.AppendLine('reg add "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" /ve /t REG_SZ /d "" /f | Out-Null')
        }

        if ($hasApps) {
            [void]$sb.AppendLine('# === Post-Install Software (OfflineApps first, then winget) ===')
            [void]$sb.AppendLine('if (Get-Command winget.exe -ErrorAction SilentlyContinue) { winget source update --disable-interactivity | Out-Null }')
            $catalog = if (Get-Command Get-TechFlexAppCatalog -ErrorAction SilentlyContinue) { @(Get-TechFlexAppCatalog) } else { @() }
            $offlineSrc = [string]$CustomOptions.OfflineAppsDir
            $offlineDst = Join-Path $postDir 'OfflineApps'
            foreach ($wid in $CustomOptions.WingetIds) {
                $copiedLocal = $false
                if ($offlineSrc -and (Test-Path -LiteralPath $offlineSrc)) {
                    $sub = Join-Path $offlineSrc $wid
                    if (Test-Path -LiteralPath $sub) {
                        $dstSub = Join-Path $offlineDst $wid
                        New-Item -ItemType Directory -Path $dstSub -Force | Out-Null
                        Copy-Item -Path (Join-Path $sub '*') -Destination $dstSub -Recurse -Force -ErrorAction SilentlyContinue
                        $copiedLocal = $true
                    }
                }
                if ($copiedLocal) {
                    $catMatch = $catalog | Where-Object { $_.WingetId -eq $wid } | Select-Object -First 1
                    $silentFlags = if ($catMatch -and $catMatch.SilentArgs) { $catMatch.SilentArgs } else { '/S' }
                    $escapedFlags = $silentFlags -replace "'", "''"
                    [void]$sb.AppendLine("Get-ChildItem -Path `"C:\TechFlexPostInstall\OfflineApps\$wid`" -File | Select-Object -First 1 | ForEach-Object { if (`$_.Extension -eq '.msi') { Start-Process msiexec.exe -ArgumentList `"/i `"`"`$(`$_.FullName)`"`" /qn /norestart`" -Wait } elseif (`$_.Extension -in @('.msix','.appx','.msixbundle','.appxbundle')) { Add-AppxPackage -Path `$_.FullName } else { Start-Process `$_.FullName -ArgumentList '$escapedFlags' -Wait } }")
                }
                else {
                    [void]$sb.AppendLine("winget install --id $wid --exact --silent --accept-package-agreements --accept-source-agreements")
                }
            }
        }

        [void]$sb.AppendLine('Stop-Transcript')
        $postScriptPath = Join-Path $postDir 'postinstall.ps1'
        [System.IO.File]::WriteAllText($postScriptPath, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
        & $log "Staged FirstLogon postinstall.ps1 ($($CustomOptions.WingetIds.Count) app(s), Debloat=$hasDebloat)." 'OK'
    }
}

function New-CustomWindowsIso {
    param(
        [Parameter(Mandatory)][string]$SourceIsoPath,
        [Parameter(Mandatory)][string]$OutputIsoPath,
        [Parameter(Mandatory)][hashtable]$CustomOptions,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $stageDir = Join-Path $env:TEMP ("TechFlexIsoStage_" + (Get-Date -Format 'yyyyMMddHHmmss'))
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

    & $log "Mounting source ISO: $SourceIsoPath" 'INFO'
    $img = Mount-DiskImage -ImagePath $SourceIsoPath -PassThru -ErrorAction Stop
    try {
        $isoLetter = ($img | Get-Volume).DriveLetter
        if (-not $isoLetter) { throw 'Failed to resolve mounted ISO drive letter.' }
        $srcRoot = "${isoLetter}:\"
        & $log "Extracting ISO contents to staging folder..." 'INFO'
        & robocopy.exe $srcRoot $stageDir /E /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy failed extracting source ISO (ExitCode: $LASTEXITCODE)." }

        # Clear read-only attributes from extracted ISO files
        Get-ChildItem -Path $stageDir -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Attributes -band [IO.FileAttributes]::ReadOnly) {
                $_.Attributes = $_.Attributes -bxor [IO.FileAttributes]::ReadOnly
            }
        }

        Apply-CustomUnattendedToRoot -TargetRoot $stageDir -CustomOptions $CustomOptions -LogCallback $LogCallback

        $oscdimg = Get-ChildItem -Path "${env:ProgramFiles(x86)}\Windows Kits" -Filter 'oscdimg.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        $efiBoot = Join-Path $stageDir 'efi\microsoft\boot\efisys.bin'
        $biosBoot = Join-Path $stageDir 'boot\etfsboot.com'

        if ($oscdimg) {
            & $log "Building bootable Custom ISO via oscdimg.exe -> $OutputIsoPath" 'INFO'
            $bootArg = if ((Test-Path $biosBoot) -and (Test-Path $efiBoot)) { "-bootdata:2#p0,e,b`"$biosBoot`"#pEF,e,b`"$efiBoot`"" } elseif (Test-Path $efiBoot) { "-b`"$efiBoot`"" } else { '' }
            $proc = Start-Process -FilePath $oscdimg.FullName -ArgumentList "-m -o -u2 -udfver102 $bootArg `"$stageDir`" `"$OutputIsoPath`"" -Wait -PassThru -NoNewWindow
            if ($proc.ExitCode -ne 0) { throw "oscdimg.exe exited with code $($proc.ExitCode)" }
        }
        else {
            & $log "Building bootable Custom ISO via native Windows IMAPI2 -> $OutputIsoPath" 'INFO'
            $fsi = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
            $fsi.FileSystemsToCreate = 4 # UDF
            $fsi.VolumeName = 'TECHFLEX_CUSTOM'
            $fsi.FreeMediaBlocks = 0

            $bootFile = if (Test-Path $efiBoot) { $efiBoot } elseif (Test-Path $biosBoot) { $biosBoot } else { $null }
            if ($bootFile) {
                $bootStream = New-Object -ComObject ADODB.Stream
                $bootStream.Type = 1
                $bootStream.Open()
                $bootStream.LoadFromFile($bootFile)
                $bootOpts = New-Object -ComObject IMAPI2FS.BootOptions
                $bootOpts.AssignBootImage($bootStream)
                $bootOpts.PlatformId = if ($bootFile -eq $efiBoot) { 0xEF } else { 0 }
                $bootOpts.Emulation = 0
                $fsi.BootImageOptions = $bootOpts
            }

            $fsi.Root.AddTree($stageDir, $false)
            $result = $fsi.CreateResultImage()
            $inStm = $result.ImageStream
            $outFs = [System.IO.File]::Create($OutputIsoPath)
            $pcbRead = [System.Runtime.InteropServices.Marshal]::AllocCoTaskMem(4)
            try {
                $buf = New-Object byte[] 65536
                while ($true) {
                    $inStm.Read($buf, $buf.Length, $pcbRead)
                    $bytesRead = [System.Runtime.InteropServices.Marshal]::ReadInt32($pcbRead)
                    if ($bytesRead -le 0) { break }
                    $outFs.Write($buf, 0, $bytesRead)
                }
            }
            finally {
                [System.Runtime.InteropServices.Marshal]::FreeCoTaskMem($pcbRead)
                $outFs.Close()
                if ($inStm) { [System.Runtime.InteropServices.Marshal]::ReleaseComObject($inStm) | Out-Null }
                if ($bootStream) { try { $bootStream.Close() } catch { } }
            }
        }

        & $log "Custom ISO created successfully: $OutputIsoPath" 'OK'
    }
    finally {
        Dismount-DiskImage -ImagePath $SourceIsoPath -ErrorAction SilentlyContinue | Out-Null
        if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

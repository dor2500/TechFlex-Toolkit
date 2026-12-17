# iso.ps1
# Official Windows (8.1, 10, 11) & Windows Server (2012 R2 - 2025) ISO Downloader (via Microsoft / Fido)
# and UEFI-compatible Bootable USB Creator (with automatic >4GB install.wim FAT32 splitting via DISM).

function Get-WindowsIsoCatalog {
    return @(
        [PSCustomObject]@{ Id = 'Win11'; Name = 'Windows 11 (Latest 24H2/25H2)'; Engine = 'Fido'; FidoWin = '11'; EvalUrl = 'https://www.microsoft.com/software-download/windows11' },
        [PSCustomObject]@{ Id = 'Win10'; Name = 'Windows 10 (22H2)'; Engine = 'Fido'; FidoWin = '10'; EvalUrl = 'https://www.microsoft.com/software-download/windows10ISO' },
        [PSCustomObject]@{ Id = 'Win81'; Name = 'Windows 8.1'; Engine = 'Fido'; FidoWin = '8.1'; EvalUrl = 'https://www.microsoft.com/software-download/windows8ISO' },
        [PSCustomObject]@{ Id = 'Srv2025'; Name = 'Windows Server 2025 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2025' },
        [PSCustomObject]@{ Id = 'Srv2022'; Name = 'Windows Server 2022 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2022' },
        [PSCustomObject]@{ Id = 'Srv2019'; Name = 'Windows Server 2019 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2019' },
        [PSCustomObject]@{ Id = 'Srv2016'; Name = 'Windows Server 2016 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2016' },
        [PSCustomObject]@{ Id = 'Srv2012R2'; Name = 'Windows Server 2012 R2 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2012-r2' }
    )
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
    & $log "Resolving official Microsoft ISO URL for $($CatalogItem.Name) ($Language / $Architecture)..." 'INFO'

    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$fidoPath`" -Win $($CatalogItem.FidoWin) -Lang `"$Language`" -Arch $Architecture -GetUrl"
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()

    $url = ($stdout -split "`r?`n" | Where-Object { $_ -match '^https?://' } | Select-Object -Last 1)
    if (-not $url) {
        & $log "Could not auto-resolve direct URL via Fido ($stderr). Opening official Microsoft page..." 'WARN'
        Start-Process $CatalogItem.EvalUrl
        return $null
    }

    & $log "Resolved Microsoft CDN URL: $($url.Substring(0, [math]::Min(90, $url.Length)))..." 'OK'
    $fileName = "$($CatalogItem.Id)-$Language-$Architecture.iso" -replace '[^A-Za-z0-9\.\-_]', '_'
    $isoPath = Join-Path $OutDir $fileName
    & $log "Downloading ISO to $isoPath (this may take several minutes)..." 'INFO'

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $req = [System.Net.HttpWebRequest]::Create($url)
    $resp = $req.GetResponse()
    $totalBytes = $resp.ContentLength
    $inStream = $resp.GetResponseStream()
    $outStream = [System.IO.File]::Create($isoPath)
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
    }
    finally {
        $outStream.Close()
        $inStream.Close()
        $resp.Close()
    }

    & $log "ISO downloaded successfully: $isoPath" 'OK'
    return $isoPath
}

function Write-IsoToUsb {
    param(
        [Parameter(Mandatory)][string]$IsoPath,
        [Parameter(Mandatory)][int]$DiskNumber,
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
    $part = New-Partition -DiskNumber $DiskNumber -UseMaximumSize -AssignDriveLetter -ErrorAction Stop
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
            $dstSources = Join-Path $dstRoot 'sources'
            if (-not (Test-Path -LiteralPath $dstSources)) { New-Item -ItemType Directory -Path $dstSources -Force | Out-Null }
            $swmOut = Join-Path $dstSources 'install.swm'
            & $log "Running: Dism /Split-Image /ImageFile:`"$wimPath`" /SWMFile:`"$swmOut`" /FileSize:3800" 'INFO'
            & dism.exe /Split-Image /ImageFile:"$wimPath" /SWMFile:"$swmOut" /FileSize:3800 2>&1 | ForEach-Object {
                $t = "$_".Trim()
                if ($t) { & $log "  $t" 'INFO' }
            }
        }
        else {
            & $log "Copying ISO contents from $srcRoot to $dstRoot ..." 'INFO'
            & robocopy.exe $srcRoot $dstRoot /E /NFL /NDL /NJH /NJS | Out-Null
        }

        $bootsect = Join-Path $srcRoot 'boot\bootsect.exe'
        if (Test-Path -LiteralPath $bootsect) {
            & $log "Applying boot sector to ${usbLetter}:..." 'INFO'
            & $bootsect /nt60 "${usbLetter}:" /force 2>&1 | Out-Null
        }

        & $log "Bootable USB created successfully on ${usbLetter}: (Disk #$DiskNumber)!" 'OK'
    }
    finally {
        Dismount-DiskImage -ImagePath $IsoPath -ErrorAction SilentlyContinue | Out-Null
    }
}

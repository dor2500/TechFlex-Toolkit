# iso.ps1
# Official Windows (8.1, 10, 11) & Windows Server (2012 R2 - 2025) ISO Downloader (via Microsoft / Fido)
# and UEFI-compatible Bootable USB Creator (with automatic >4GB install.wim FAT32 splitting via DISM).

function Get-WindowsIsoCatalog {
    return @(
        [PSCustomObject]@{ Id = 'Win11'; Name = 'Windows 11 (All Releases & Editions)'; Engine = 'Fido'; FidoWin = '11'; EvalUrl = 'https://www.microsoft.com/software-download/windows11' },
        [PSCustomObject]@{ Id = 'Win10'; Name = 'Windows 10 (All Releases & Editions)'; Engine = 'Fido'; FidoWin = '10'; EvalUrl = 'https://www.microsoft.com/software-download/windows10ISO' },
        [PSCustomObject]@{ Id = 'Win81'; Name = 'Windows 8.1'; Engine = 'Fido'; FidoWin = '8.1'; EvalUrl = 'https://www.microsoft.com/software-download/windows8ISO' },
        # IsoUrl = Microsoft's own direct fwlink to the en-US x64 evaluation ISO (as linked from the Evaluation Center).
        [PSCustomObject]@{ Id = 'Srv2025'; Name = 'Windows Server 2025 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2025'; IsoUrl = 'https://go.microsoft.com/fwlink/?linkid=2293312&clcid=0x409&culture=en-us&country=us' },
        [PSCustomObject]@{ Id = 'Srv2022'; Name = 'Windows Server 2022 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2022'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195280&clcid=0x409&culture=en-us&country=US' },
        [PSCustomObject]@{ Id = 'Srv2019'; Name = 'Windows Server 2019 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2019'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195167&clcid=0x409&culture=en-us&country=US' },
        [PSCustomObject]@{ Id = 'Srv2016'; Name = 'Windows Server 2016 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2016'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195174&clcid=0x409&culture=en-us&country=US' },
        [PSCustomObject]@{ Id = 'Srv2012R2'; Name = 'Windows Server 2012 R2 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2012-r2'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195443&clcid=0x409&culture=en-us&country=US' }
    )
}

# Media Creation Tool catalogs: signed Microsoft CABs listing the direct ESD downloads (with SHA1).
# Unlike the software-download page these are not behind Microsoft's anti-bot "Sentinel" check.
$script:MctCatalogUrls = @{
    '11' = 'https://go.microsoft.com/fwlink/?linkid=2156292'
    '10' = 'https://go.microsoft.com/fwlink/?LinkId=841361'
}

# Every past Windows 10/11 release Microsoft still serves: the Media Creation Tool catalog each version shipped with.
# All hosted on download.microsoft.com and pointing at official, SHA1-listed ESDs on dl.delivery.mp.microsoft.com.
# (Checked 2026-12: every entry below still downloads, in Hebrew too. 1507-1607 catalogs are gone from Microsoft.)
$script:WindowsReleaseArchive = @(
    [PSCustomObject]@{ Os = 'Win11'; Rel = '24H2'; Build = '26100.4349'; Year = '2025'; Cab = 'https://download.microsoft.com/download/8e0c23e7-ddc2-45c4-b7e1-85a808b408ee/Products-Win11-24H2-6B.cab' }
    [PSCustomObject]@{ Os = 'Win11'; Rel = '23H2'; Build = '22631.2861'; Year = '2023'; Cab = 'https://download.microsoft.com/download/6/2/b/62b47bc5-1b28-4bfa-9422-e7a098d326d4/products_win11_20231208.cab' }
    [PSCustomObject]@{ Os = 'Win11'; Rel = '22H2'; Build = '22621.1702'; Year = '2023'; Cab = 'https://download.microsoft.com/download/b/1/9/b19bd7fd-78c4-4f88-8c40-3e52aee143c2/products_win11_20230510.cab.cab' }
    [PSCustomObject]@{ Os = 'Win11'; Rel = '21H2'; Build = '22000.318';  Year = '2021'; Cab = 'https://download.microsoft.com/download/1/b/4/1b4e06e2-767a-4c9a-9899-230fe94ba530/products_Win11_20211115.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '22H2'; Build = '19045.3803'; Year = '2023'; Cab = 'https://go.microsoft.com/fwlink/?LinkId=841361' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '21H2'; Build = '19044.1288'; Year = '2021'; Cab = 'https://download.microsoft.com/download/3/9/6/396ae429-afb2-49da-81d8-c16c6782d082/products_Win10_20211115.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '21H1'; Build = '19043.1288'; Year = '2021'; Cab = 'https://download.microsoft.com/download/8/3/e/83e5badb-90bd-45c0-b868-28ada88230a0/products_win10_20211029.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '20H2'; Build = '19042.631';  Year = '2020'; Cab = 'https://download.microsoft.com/download/4/3/0/430e9adb-cf08-4b68-9032-eafca8378d42/products_20201119.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '2004'; Build = '19041.508';  Year = '2020'; Cab = 'https://download.microsoft.com/download/7/4/4/744ccd60-3203-4eea-bfa2-4d04e18a1552/products.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1909'; Build = '18363.592';  Year = '2020'; Cab = 'https://download.microsoft.com/download/8/2/b/82b12fa5-cab6-4d37-8167-16630c6151eb/products_20200116.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1903'; Build = '18362.356';  Year = '2019'; Cab = 'https://download.microsoft.com/download/4/e/4/4e491657-24c8-4b7d-a8c2-b7e4d28670db/products_20190912.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1809'; Build = '17763.379';  Year = '2019'; Cab = 'https://download.microsoft.com/download/8/E/8/8E852CBF-0BCC-454E-BDF5-60443569617C/products_20190314.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1803'; Build = '17134.112';  Year = '2018'; Cab = 'https://download.microsoft.com/download/5/C/B/5CB83D2A-2D7E-4129-9AFE-353F8459AA8B/products_20180705.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1709'; Build = '16299.125';  Year = '2018'; Cab = 'https://download.microsoft.com/download/3/2/3/323D0F94-95D2-47DE-BB83-1D4AC3331190/products_20180105.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1703'; Build = '15063.0';    Year = '2017'; Cab = 'https://download.microsoft.com/download/9/5/4/954415FD-D9D7-4E1F-8161-41B3A4E03D5E/products_20170317.cab' }
)

function Get-WindowsReleaseLabel {
    param([Parameter(Mandatory)][psobject]$Entry)
    return "$($Entry.Rel) (Build $($Entry.Build) - $($Entry.Year))"
}

function Find-WindowsReleaseArchive {
    # Maps a Release dropdown value ("23H2 (Build ...)", "23H2", "1809") to its archive entry; $null for Latest / unknown.
    param([Parameter(Mandatory)][string]$OsId, [string]$Release)
    if (-not $Release -or $Release -match '^Latest') { return $null }
    $token = ($Release.Trim() -split '[\s(]')[0]
    return $script:WindowsReleaseArchive | Where-Object { $_.Os -eq $OsId -and $_.Rel -eq $token } | Select-Object -First 1
}

function Write-TaskStage {
    # Feeds the friendly progress card in the GUI (no-op when run outside it).
    param([int]$Step, [int]$Total, [string]$En, [string]$He)
    $cb = Get-Variable -Name TechFlexStageCb -ValueOnly -ErrorAction SilentlyContinue
    if ($cb) { & $cb $Step $Total $En $He }
}

function Save-UrlToFile {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$Path,
        [string]$Label = 'file',
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $partial = "$Path.partial"
    if (Test-Path -LiteralPath $partial) { Remove-Item -LiteralPath $partial -Force -ErrorAction SilentlyContinue }

    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) TechFlex-Toolkit'
    $req.AllowAutoRedirect = $true
    $req.ReadWriteTimeout = 120000
    $resp = $req.GetResponse()
    $totalBytes = $resp.ContentLength
    $inStream = $resp.GetResponseStream()
    $outStream = [System.IO.File]::Create($partial)
    $ok = $false
    try {
        $buf = New-Object byte[] 1048576
        $readTotal = 0L
        $lastReport = Get-Date
        $lastCard = Get-Date
        $lastLoggedPct = -10
        $progressCb = Get-Variable -Name TechFlexProgressCb -ValueOnly -ErrorAction SilentlyContinue
        if ($Label -eq 'Microsoft catalog') { $progressCb = $null } # tiny file: keep the progress card on the real step
        while (($read = $inStream.Read($buf, 0, $buf.Length)) -gt 0) {
            $outStream.Write($buf, 0, $read)
            $readTotal += $read
            if ($progressCb -and ((Get-Date) - $lastCard).TotalMilliseconds -ge 500) {
                & $progressCb $Label $readTotal $totalBytes
                $lastCard = Get-Date
            }
            $pctNow = if ($totalBytes -gt 0) { [math]::Floor(($readTotal / $totalBytes) * 100) } else { 0 }
            # With the GUI progress card the log only needs a line every 10%; without it, every 3 seconds.
            $due = if ($progressCb -and $totalBytes -gt 0) { $pctNow -ge ($lastLoggedPct + 10) } else { ((Get-Date) - $lastReport).TotalSeconds -ge 3 }
            if ($due) {
                $lastLoggedPct = $pctNow - ($pctNow % 10)
                $mb = [math]::Round($readTotal / 1MB, 1)
                if ($totalBytes -gt 0) {
                    $pct = [math]::Round(($readTotal / $totalBytes) * 100, 1)
                    $totMb = [math]::Round($totalBytes / 1MB, 0)
                    & $log "  Downloading ${Label}: $mb MB / $totMb MB ($pct%)" 'INFO'
                } else {
                    & $log "  Downloading ${Label}: $mb MB..." 'INFO'
                }
                $lastReport = Get-Date
            }
        }
        if ($progressCb) { & $progressCb $Label $readTotal $totalBytes }
        if ($totalBytes -gt 0 -and $readTotal -ne $totalBytes) {
            throw "Download of $Label was cut short ($readTotal of $totalBytes bytes)."
        }
        $ok = $true
    }
    finally {
        $outStream.Close()
        $inStream.Close()
        $resp.Close()
        if (-not $ok -and (Test-Path -LiteralPath $partial)) {
            Remove-Item -LiteralPath $partial -Force -ErrorAction SilentlyContinue
        }
    }
    Move-Item -LiteralPath $partial -Destination $Path -Force
    return $Path
}

function Get-MctLanguageCode {
    param([string]$Language)
    switch -Regex ($Language) {
        '^English International' { return 'en-gb' }
        '^English'               { return 'en-us' }
        '^Hebrew'                { return 'he-il' }
        '^[a-z]{2}-[a-z]{2}'     { return $Language.ToLowerInvariant() }
        default                  { return $null }
    }
}

function Get-MctEsdEntry {
    param(
        [Parameter(Mandatory)][string]$FidoWin,
        [Parameter(Mandatory)][string]$Language,
        [Parameter(Mandatory)][string]$Architecture,
        [Parameter(Mandatory)][string]$WorkDir,
        [string]$CatalogUrl,
        [scriptblock]$LogCallback
    )
    $catUrl = if ($CatalogUrl) { $CatalogUrl } else { $script:MctCatalogUrls[$FidoWin] }
    if (-not $catUrl) { return $null }
    $cab = Join-Path $WorkDir 'products.cab'
    $xmlPath = Join-Path $WorkDir 'products.xml'
    Save-UrlToFile -Url $catUrl -Path $cab -Label 'Microsoft catalog' | Out-Null
    if (Test-Path -LiteralPath $xmlPath) { Remove-Item -LiteralPath $xmlPath -Force }
    $head = [System.IO.File]::ReadAllBytes($cab) | Select-Object -First 4
    if ([System.Text.Encoding]::ASCII.GetString([byte[]]$head) -eq 'MSCF') { & expand.exe "$cab" -F:products.xml "$xmlPath" | Out-Null } else { Copy-Item -LiteralPath $cab -Destination $xmlPath -Force }
    if (-not (Test-Path -LiteralPath $xmlPath)) { throw 'Could not extract products.xml from the Microsoft catalog.' }
    [xml]$x = [System.IO.File]::ReadAllText($xmlPath)
    $files = @($x.SelectNodes('//File'))

    $code = Get-MctLanguageCode -Language $Language
    $byLang = @($files | Where-Object { $code -and $_.LanguageCode -eq $code })
    if ($byLang.Count -eq 0) { $byLang = @($files | Where-Object { $_.Language -like "$Language*" }) }
    if ($byLang.Count -eq 0) {
        if ($LogCallback) { & $LogCallback "Language '$Language' is not in Microsoft's catalog; using English (United States)." 'WARN' }
        $byLang = @($files | Where-Object { $_.LanguageCode -eq 'en-us' })
    }
    # The consumer (retail) ESD holds Home / Pro / Education / Pro for Workstations.
    # (1703 calls it CLIENTCombined; CombinedSL / N variants are single-language or media-less builds.)
    $arch = @($byLang | Where-Object { $_.Architecture -eq $Architecture })
    $pick = $arch | Where-Object { $_.FileName -match 'CLIENTCONSUMER' } | Select-Object -First 1
    if (-not $pick) { $pick = $arch | Where-Object { $_.FileName -match 'CLIENTCombined_RET' } | Select-Object -First 1 }
    return $pick
}

function Get-EsdEditionIds {
    param([string]$Edition)
    switch -Regex ($Edition) {
        'Workstation' { return @('ProfessionalWorkstation') }
        'Education'   { return @('Education') }
        'Home$'       { return @('Core') }
        'Pro$'        { return @('Professional') }
        default       { return @('Core', 'Professional', 'Education') }
    }
}

function New-IsoFromFolder {
    param(
        [Parameter(Mandatory)][string]$SourceDir,
        [Parameter(Mandatory)][string]$OutputIsoPath,
        [string]$VolumeName = 'TECHFLEX_CUSTOM',
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }
    if (Test-Path -LiteralPath $OutputIsoPath) { Remove-Item -LiteralPath $OutputIsoPath -Force }

    $oscdimg = Get-ChildItem -Path "${env:ProgramFiles(x86)}\Windows Kits" -Filter 'oscdimg.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    $efiBoot = Join-Path $SourceDir 'efi\microsoft\boot\efisys.bin'
    $biosBoot = Join-Path $SourceDir 'boot\etfsboot.com'

    if ($oscdimg) {
        & $log "Building bootable ISO via oscdimg.exe -> $OutputIsoPath" 'INFO'
        $bootArg = if ((Test-Path $biosBoot) -and (Test-Path $efiBoot)) { "-bootdata:2#p0,e,b`"$biosBoot`"#pEF,e,b`"$efiBoot`"" } elseif (Test-Path $efiBoot) { "-b`"$efiBoot`"" } else { '' }
        $proc = Start-Process -FilePath $oscdimg.FullName -ArgumentList "-m -o -u2 -udfver102 -l$VolumeName $bootArg `"$SourceDir`" `"$OutputIsoPath`"" -Wait -PassThru -NoNewWindow
        if ($proc.ExitCode -ne 0) { throw "oscdimg.exe exited with code $($proc.ExitCode)" }
        return $OutputIsoPath
    }

    & $log "Building bootable ISO via native Windows IMAPI2 -> $OutputIsoPath" 'INFO'
    $fsi = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
    $fsi.FileSystemsToCreate = 4 # UDF
    $fsi.VolumeName = $VolumeName
    $fsi.FreeMediaBlocks = 0

    $bootStream = $null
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

    $fsi.Root.AddTree($SourceDir, $false)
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
    return $OutputIsoPath
}

function Invoke-WindowsEsdToIso {
    # Same path Microsoft's Media Creation Tool takes: download the official ESD, then turn it into ISO media.
    param(
        [Parameter(Mandatory)][psobject]$CatalogItem,
        [string]$Edition = 'Home/Pro/Edu (Multi-Edition)',
        [string]$Language = 'English',
        [string]$Architecture = 'x64',
        [Parameter(Mandatory)][string]$OutDir,
        [psobject]$ArchiveEntry,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $work = Join-Path $OutDir '_esd_work'
    New-Item -ItemType Directory -Path $work -Force | Out-Null

    $catUrl = if ($ArchiveEntry) { $ArchiveEntry.Cab } else { $null }
    $what = if ($ArchiveEntry) { "$($CatalogItem.Id -replace 'Win', 'Windows ') $($ArchiveEntry.Rel)" } else { $CatalogItem.Name }
    Write-TaskStage 1 5 "Finding $what at Microsoft" "מאתר את $what אצל מייקרוסופט"
    & $log "Reading Microsoft's Media Creation Tool catalog for $what..." 'INFO'
    $entry = Get-MctEsdEntry -FidoWin $CatalogItem.FidoWin -Language $Language -Architecture $Architecture -WorkDir $work -CatalogUrl $catUrl -LogCallback $LogCallback
    if (-not $entry) { throw "Microsoft's catalog has no $Architecture image for $($CatalogItem.Name) in $Language." }

    # DISM (needed to turn the ESD into an ISO) only runs elevated: say so now, not after a 4 GB download.
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue; throw 'Building a Windows ISO needs administrator rights. Close TechFlex and open it again as administrator.' }

    $build = ($entry.FileName -split '\.')[0..1] -join '.'
    $esdPath = Join-Path $OutDir $entry.FileName
    $haveEsd = (Test-Path -LiteralPath $esdPath) -and ((Get-FileHash -LiteralPath $esdPath -Algorithm SHA1).Hash -eq $entry.Sha1)
    if ($haveEsd) {
        & $log "Reusing verified ESD already on disk: $esdPath" 'OK'
    } else {
        Write-TaskStage 2 5 "Downloading Windows from Microsoft" "מוריד את Windows מהשרתים של מייקרוסופט"
        & $log "Downloading official Microsoft ESD (build $build, $([math]::Round([int64]$entry.Size / 1GB, 2)) GB) from dl.delivery.mp.microsoft.com..." 'INFO'
        Save-UrlToFile -Url $entry.FilePath -Path $esdPath -Label 'Windows ESD' -LogCallback $LogCallback | Out-Null
        Write-TaskStage 3 5 'Checking the download is complete and genuine' 'בודק שההורדה שלמה ומקורית'
        & $log 'Verifying SHA1 checksum against Microsoft catalog...' 'INFO'
        $hash = (Get-FileHash -LiteralPath $esdPath -Algorithm SHA1).Hash
        if ($hash -ne $entry.Sha1) {
            Remove-Item -LiteralPath $esdPath -Force -ErrorAction SilentlyContinue
            throw "ESD checksum mismatch (got $hash, expected $($entry.Sha1)). The download was corrupted; please try again."
        }
        & $log 'Checksum OK.' 'OK'
    }

    $media = Join-Path $work 'media'
    if (Test-Path -LiteralPath $media) { Remove-Item -LiteralPath $media -Recurse -Force }
    New-Item -ItemType Directory -Path $media -Force | Out-Null

    try {
        $images = @(Get-WindowsImage -ImagePath $esdPath -ErrorAction Stop)
        $setupMedia = $images | Where-Object { $_.ImageName -match 'Setup Media' } | Select-Object -First 1
        $pe = $images | Where-Object { $_.ImageName -match 'Windows PE' } | Select-Object -First 1
        $setup = $images | Where-Object { $_.ImageName -match 'Windows Setup' -and $_.ImageName -notmatch 'Media' } | Select-Object -First 1
        if (-not $setupMedia -or -not $pe -or -not $setup) { throw 'Unexpected ESD layout (setup media / WinPE / setup images not found).' }

        Write-TaskStage 4 5 'Preparing the Windows setup files (several minutes)' 'מכין את קבצי ההתקנה של Windows (כמה דקות)'
        & $log 'Extracting Windows setup files from ESD...' 'INFO'
        Expand-WindowsImage -ImagePath $esdPath -Index $setupMedia.ImageIndex -ApplyPath $media -ErrorAction Stop | Out-Null

        $bootWim = Join-Path $media 'sources\boot.wim'
        & $log 'Building sources\boot.wim (WinPE + Windows Setup)...' 'INFO'
        Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $pe.ImageIndex -DestinationImagePath $bootWim -CompressionType max -ErrorAction Stop | Out-Null
        Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $setup.ImageIndex -DestinationImagePath $bootWim -CompressionType max -Setbootable -ErrorAction Stop | Out-Null

        $wanted = Get-EsdEditionIds -Edition $Edition
        $installWim = Join-Path $media 'sources\install.wim'
        $exported = 0
        foreach ($ed in $wanted) {
            $match = $null
            foreach ($img in ($images | Where-Object { $_.ImageIndex -notin @($setupMedia.ImageIndex, $pe.ImageIndex, $setup.ImageIndex) })) {
                $info = Get-WindowsImage -ImagePath $esdPath -Index $img.ImageIndex -ErrorAction SilentlyContinue
                if ($info -and $info.EditionId -eq $ed) { $match = $info; break }
            }
            if (-not $match) { & $log "Edition '$ed' not found in this ESD, skipping." 'WARN'; continue }
            & $log "Adding edition '$($match.ImageName)' to install.wim (this step takes several minutes)..." 'INFO'
            Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $match.ImageIndex -DestinationImagePath $installWim -CompressionType max -ErrorAction Stop | Out-Null
            $exported++
        }
        if ($exported -eq 0) {
            # e.g. Pro for Workstations is not shipped in every language: give the customer Pro (a Workstations key upgrades it).
            $fallback = $images | Where-Object { $_.ImageIndex -notin @($setupMedia.ImageIndex, $pe.ImageIndex, $setup.ImageIndex) } |
                ForEach-Object { Get-WindowsImage -ImagePath $esdPath -Index $_.ImageIndex -ErrorAction SilentlyContinue } |
                Where-Object { $_.EditionId -in @('Professional', 'Core', 'Education') }
            if (-not $fallback) { throw "None of the requested editions ($($wanted -join ', ')) exist in the ESD." }
            & $log "This language has no '$Edition' image; adding Home / Pro / Education instead (a Pro for Workstations key upgrades Pro after setup)." 'WARN'
            foreach ($f in $fallback) {
                Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $f.ImageIndex -DestinationImagePath $installWim -CompressionType max -ErrorAction Stop | Out-Null
            }
        }

        $fileName = "$($CatalogItem.Id)-$build-$Language-$Architecture.iso" -replace '[^A-Za-z0-9\.\-_]', '_'
        $isoPath = Join-Path $OutDir $fileName
        $label = ("$($CatalogItem.Id)_$Architecture" -replace '[^A-Za-z0-9_]', '').ToUpperInvariant()
        Write-TaskStage 5 5 'Creating the ISO file' 'יוצר את קובץ ה-ISO'
        New-IsoFromFolder -SourceDir $media -OutputIsoPath $isoPath -VolumeName $label -LogCallback $LogCallback | Out-Null
        & $log "ISO built successfully: $isoPath" 'OK'
        Remove-Item -LiteralPath $esdPath -Force -ErrorAction SilentlyContinue
        return $isoPath
    }
    finally {
        if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

function Get-WindowsIsoReleases {
    param([Parameter(Mandatory)][string]$OsId)
    switch ($OsId) {
        { $_ -in 'Win11', 'Win10' } {
            $archived = @($script:WindowsReleaseArchive | Where-Object { $_.Os -eq $OsId } | ForEach-Object { Get-WindowsReleaseLabel $_ })
            return @('Latest (Microsoft Official Current)') + $archived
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
    $osId = if ($FidoWin -eq '11') { 'Win11' } elseif ($FidoWin -eq '10') { 'Win10' } else { '' }
    $known = @($script:WindowsReleaseArchive | Where-Object { $_.Os -eq $osId } | ForEach-Object { $_.Rel })
    $extra = @($rels | Where-Object { ($_ -split '[\s(]')[0] -notin $known })
    return @(Get-WindowsIsoReleases -OsId $(if ($osId) { $osId } else { 'Win81' })) + $extra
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
        if ($Language -notmatch '^English') {
            & $log 'Windows Server evaluation ISOs are downloaded in English (United States).' 'WARN'
        }
        $fileName = "$($CatalogItem.Id)-Evaluation-en-us-x64.iso"
        $isoPath = Join-Path $OutDir $fileName
        Write-TaskStage 1 1 "Downloading $($CatalogItem.Name) from Microsoft" "מוריד את $($CatalogItem.Name) מהשרתים של מייקרוסופט"
        & $log "Downloading $($CatalogItem.Name) directly from Microsoft to $isoPath ..." 'INFO'
        try {
            Save-UrlToFile -Url $CatalogItem.IsoUrl -Path $isoPath -Label 'ISO' -LogCallback $LogCallback | Out-Null
            & $log "ISO downloaded successfully: $isoPath" 'OK'
            return $isoPath
        }
        catch {
            & $log "Direct download failed ($($_.Exception.Message)). Opening Microsoft Evaluation Center as a last resort..." 'ERROR'
            Start-Process $CatalogItem.EvalUrl
            return $null
        }
    }

    $archive = Find-WindowsReleaseArchive -OsId $CatalogItem.Id -Release $Release
    if ($archive) {
        & $log "Getting $($CatalogItem.Id -replace 'Win', 'Windows ') $($archive.Rel) (build $($archive.Build)) from Microsoft's official release archive..." 'INFO'
        try {
            return Invoke-WindowsEsdToIso -CatalogItem $CatalogItem -ArchiveEntry $archive -Edition $Edition -Language $Language -Architecture $Architecture -OutDir $OutDir -LogCallback $LogCallback
        }
        catch {
            & $log "Could not build $($archive.Rel): $($_.Exception.Message)" 'ERROR'
            throw
        }
    }

    $fidoPath = $null
    try { $fidoPath = Get-FidoScriptPath -WorkDir $OutDir -LogCallback $LogCallback }
    catch { & $log "Could not fetch Fido.ps1 ($($_.Exception.Message))." 'WARN' }
    Write-TaskStage 1 2 'Asking Microsoft for the download link' 'מבקש ממייקרוסופט קישור הורדה'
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
        $found = @($stdout -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^https?://' } | Select-Object -Last 1)[0]
        $errLines = @($stdout -split "`r?`n" | Where-Object { $_ -and $_ -notmatch '^https?://' } | Select-Object -Last 3) -join ' | '
        return @{ Url = $found; Stderr = $(if ($stderr.Trim()) { $stderr.Trim() } else { $errLines }) }
    }

    $res = @{ Url = $null; Stderr = 'Fido unavailable' }
    if ($fidoPath) {
        $res = & $runFidoUrl "$relArg$edArg -Lang `"$Language`" -Arch $Architecture"
        if (-not $res.Url -and $relArg -and $res.Stderr -notmatch 'Sentinel') {
            & $log "Release '$Release' is no longer served directly by Microsoft. Falling back to Latest available release..." 'WARN'
            $res = & $runFidoUrl "$edArg -Lang `"$Language`" -Arch $Architecture"
        }
    }
    $url = $res.Url

    if (-not $url) {
        if ($script:MctCatalogUrls.ContainsKey([string]$CatalogItem.FidoWin)) {
            & $log "Microsoft's download page refused the ISO link ($($res.Stderr)). Switching to the Media Creation Tool source (official ESD -> ISO)..." 'WARN'
            if ($Release -notmatch '^Latest') {
                & $log "The Media Creation Tool source only provides the latest release, not '$Release'." 'WARN'
            }
            try {
                return Invoke-WindowsEsdToIso -CatalogItem $CatalogItem -Edition $Edition -Language $Language -Architecture $Architecture -OutDir $OutDir -LogCallback $LogCallback
            }
            catch {
                & $log "Media Creation Tool source failed: $($_.Exception.Message)" 'ERROR'
                throw
            }
        }
        & $log "Could not auto-resolve direct URL via Fido ($($res.Stderr)). Opening official Microsoft page as a last resort..." 'WARN'
        Start-Process $CatalogItem.EvalUrl
        return $null
    }

    & $log "Resolved Microsoft CDN URL: $($url.Substring(0, [math]::Min(90, $url.Length)))..." 'OK'
    $fileName = "$($CatalogItem.Id)-$Release-$Language-$Architecture.iso" -replace '[^A-Za-z0-9\.\-_]', '_'
    $isoPath = Join-Path $OutDir $fileName
    Write-TaskStage 2 2 'Downloading Windows from Microsoft' 'מוריד את Windows מהשרתים של מייקרוסופט'
    & $log "Downloading ISO to $isoPath (this may take several minutes)..." 'INFO'
    Save-UrlToFile -Url $url -Path $isoPath -Label 'ISO' -LogCallback $LogCallback | Out-Null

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

        New-IsoFromFolder -SourceDir $stageDir -OutputIsoPath $OutputIsoPath -VolumeName 'TECHFLEX_CUSTOM' -LogCallback $LogCallback | Out-Null

        & $log "Custom ISO created successfully: $OutputIsoPath" 'OK'
    }
    finally {
        Dismount-DiskImage -ImagePath $SourceIsoPath -ErrorAction SilentlyContinue | Out-Null
        if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

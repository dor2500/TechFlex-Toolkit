# rgstore.ps1
# Built-in client for store.rg-adguard.net: resolves Microsoft Store links / Product IDs / PackageFamilyNames
# into direct Microsoft CDN .msix/.appx installers + dependencies, verifies SHA-1, and installs via Add-AppxPackage.

function Resolve-MsStoreProductInput {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$InputText,
        [string]$RequestedType = 'Auto'
    )
    $raw = if ($InputText) { $InputText.Trim() } else { '' }
    if (-not $raw) { throw 'Please enter a Microsoft Store URL, Product ID, or PackageFamilyName.' }

    # Normalize ms-windows-store://pdp/?ProductId=XXXX
    if ($raw -match 'ms-windows-store://[^\s]*[?&]ProductId=([A-Za-z0-9]{12})') {
        return [PSCustomObject]@{ Type = 'ProductId'; Value = $Matches[1].ToUpperInvariant() }
    }
    if ($raw -match '^https?://') {
        return [PSCustomObject]@{ Type = 'url'; Value = $raw }
    }
    if ($RequestedType -ne 'Auto' -and $RequestedType -in @('url', 'ProductId', 'PackageFamilyName', 'CategoryId')) {
        return [PSCustomObject]@{ Type = $RequestedType; Value = $raw }
    }
    if ($raw -match '^[A-Za-z0-9]{12}$') {
        return [PSCustomObject]@{ Type = 'ProductId'; Value = $raw.ToUpperInvariant() }
    }
    if ($raw -match '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$') {
        return [PSCustomObject]@{ Type = 'CategoryId'; Value = $raw.ToLowerInvariant() }
    }
    if ($raw -match '_[a-z0-9]{13}$') {
        return [PSCustomObject]@{ Type = 'PackageFamilyName'; Value = $raw }
    }
    # Fallback: treat as URL if domain was pasted without scheme
    if ($raw -match '(apps\.microsoft\.com|microsoft\.com/.*store)') {
        return [PSCustomObject]@{ Type = 'url'; Value = "https://$raw" }
    }
    return [PSCustomObject]@{ Type = 'ProductId'; Value = $raw }
}

function Get-MsStoreAppMetadata {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$InputText
    )
    $pidMatch = [regex]::Match($InputText, '(?:^|[/?=])(9[A-Za-z0-9]{11}|[A-Za-z0-9]{12})(?:[/?&#\s]|$)')
    if (-not $pidMatch.Success) { return $null }
    $storeId = $pidMatch.Groups[1].Value.ToUpperInvariant()
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $uri = "https://displaycatalog.mp.microsoft.com/v7.0/products?bigIds=$storeId&market=US&languages=en-us,he-il&MS-CV=DGU1mcuYo0WMMp+F.1"
        $j = Invoke-RestMethod -Uri $uri -TimeoutSec 8 -ErrorAction Stop
        if ($j -and $j.Products -and $j.Products.Count -gt 0 -and $j.Products[0].LocalizedProperties -and $j.Products[0].LocalizedProperties.Count -gt 0) {
            $lp = $j.Products[0].LocalizedProperties[0]
            $img = @($lp.Images | Where-Object { $_.ImagePurpose -in @('Logo', 'Tile', 'BoxArt', 'Poster') } | Sort-Object { switch ($_.ImagePurpose) { 'Logo' { 0 } 'Tile' { 1 } 'BoxArt' { 2 } default { 3 } } }) | Select-Object -First 1
            $iconUrl = ''
            if ($img -and $img.Uri) {
                $u = [string]$img.Uri
                if ($u.StartsWith('//')) { $u = "https:$u" }
                $iconUrl = $u
            }
            return [PSCustomObject]@{
                ProductId = $storeId
                Title     = [string]$lp.ProductTitle
                Publisher = [string]$lp.PublisherName
                IconUrl   = $iconUrl
            }
        }
    } catch { }
    return $null
}

function Search-MsStoreCatalog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Query,
        [string]$Market = 'IL',
        [string]$Language = 'en-us',
        [int]$Limit = 24
    )
    $q = if ($Query) { $Query.Trim() } else { '' }
    if (-not $q) { return @() }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $encQ = [System.Uri]::EscapeDataString($q)
    $uri = "https://apps.microsoft.com/api/products/search?gl=$Market&hl=$Language&query=$encQ&mediaType=apps"
    $resp = Invoke-RestMethod -Uri $uri -Headers @{ 'User-Agent' = 'TechFlex-Toolkit/1.27' } -TimeoutSec 10 -ErrorAction Stop
    $list = [System.Collections.Generic.List[PSCustomObject]]::new()
    if ($resp -and $resp.productsList) {
        foreach ($p in ($resp.productsList | Select-Object -First $Limit)) {
            $pidStr = [string]$p.productId
            if (-not $pidStr) { continue }
            $ico = [string]$p.iconUrl
            if (-not $ico -and $p.images -and $p.images.Count -gt 0) {
                $bestImg = @($p.images | Sort-Object { switch ($_.imageType) { 'logo' { 0 } 'tile' { 1 } default { 2 } } }) | Select-Object -First 1
                if ($bestImg -and $bestImg.url) { $ico = [string]$bestImg.url }
            }
            if ($ico -and $ico.StartsWith('//')) { $ico = "https:$ico" }
            $price = if ($p.displayPrice) { [string]$p.displayPrice } else { 'Free' }
            $rating = if ($p.averageRating -gt 0) { [math]::Round([double]$p.averageRating, 1) } else { 0 }
            $list.Add([PSCustomObject]@{
                ProductId   = $pidStr.ToUpperInvariant()
                Title       = [string]$p.title
                Publisher   = [string]$p.publisherName
                Price       = $price
                Rating      = $rating
                Description = (([string]$p.description) -replace '\s+', ' ').Trim()
                IconUrl     = $ico
                StoreUrl    = "https://apps.microsoft.com/detail/$($pidStr.ToUpperInvariant())"
            })
        }
    }
    return $list.ToArray()
}

function ConvertFrom-RgAdguardHtml {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Html
    )
    $rows = [System.Collections.Generic.List[PSCustomObject]]::new()
    $rowMatches = [regex]::Matches($Html, '<tr\b[^>]*>(.*?)</tr>', [System.Text.RegularExpressions.RegexOptions]::Singleline -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    foreach ($rm in $rowMatches) {
        $tr = $rm.Groups[1].Value
        $linkMatch = [regex]::Match($tr, '<a\s+[^>]*href="([^"]+)"[^>]*>(.*?)</a>', [System.Text.RegularExpressions.RegexOptions]::Singleline -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if (-not $linkMatch.Success) { continue }

        $url = [System.Net.WebUtility]::HtmlDecode($linkMatch.Groups[1].Value.Trim())
        $fileName = [System.Net.WebUtility]::HtmlDecode(($linkMatch.Groups[2].Value -replace '<[^>]+>', '').Trim())
        if (-not $url -or -not $fileName) { continue }

        $tdMatches = [regex]::Matches($tr, '<td\b[^>]*>(.*?)</td>', [System.Text.RegularExpressions.RegexOptions]::Singleline -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        $expire = if ($tdMatches.Count -ge 2) { ($tdMatches[1].Groups[1].Value -replace '<[^>]+>', '').Trim() } else { '' }
        $sha1   = if ($tdMatches.Count -ge 3) { ($tdMatches[2].Groups[1].Value -replace '<[^>]+>', '').Trim().ToLowerInvariant() } else { '' }
        $size   = if ($tdMatches.Count -ge 4) { ($tdMatches[3].Groups[1].Value -replace '<[^>]+>', '').Trim() } else { '' }

        $ext = [System.IO.Path]::GetExtension($fileName).ToLowerInvariant()
        $isBlock = ($ext -eq '.blockmap' -or $ext -like '*.eappx*' -or $fileName -match '\.BlockMap$' -or $ext -in @('.eappx', '.emsix', '.eappxbundle', '.emsixbundle'))
        $isInstallable = $ext -in @('.msix', '.msixbundle', '.appx', '.appxbundle')

        $arch = 'neutral'
        if ($fileName -match '_(x64|amd64)_') { $arch = 'x64' }
        elseif ($fileName -match '_(x86)_') { $arch = 'x86' }
        elseif ($fileName -match '_(arm64)_') { $arch = 'arm64' }
        elseif ($fileName -match '_(arm)_') { $arch = 'arm' }

        $ver = ''
        if ($fileName -match '_(\d+\.\d+\.\d+\.\d+)_') { $ver = $Matches[1] }

        $isDep = $isInstallable -and ($fileName -match '^(Microsoft\.VCLibs|Microsoft\.UI\.Xaml|Microsoft\.NET\.Native|Microsoft\.WindowsAppRuntime|Microsoft\.Services\.Store)')
        $kind = if (-not $isInstallable) { 'Metadata / Encrypted' } elseif ($isDep) { 'Dependency' } else { 'App Package' }

        [void]$rows.Add([PSCustomObject]@{
            Selected      = $false
            FileName      = $fileName
            Version       = $ver
            Arch          = $arch
            SizeText      = $size
            Kind          = $kind
            Sha1          = $sha1
            Expire        = $expire
            DownloadUrl   = $url
            Extension     = $ext
            IsInstallable = $isInstallable
            IsDependency  = $isDep
            IsBlockMap    = $isBlock
            IsRecommended = $false
        })
    }

    # Mark recommended installable package(s) for current OS architecture
    $osArch = if ([Environment]::Is64BitOperatingSystem) {
        if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
    } else { 'x86' }

    $mainCandidates = @($rows | Where-Object { $_.IsInstallable -and -not $_.IsDependency -and ($_.Arch -in @($osArch, 'neutral')) })
    $pickMain = $mainCandidates | Where-Object { $_.Extension -in @('.msixbundle', '.appxbundle') } | Select-Object -Last 1
    if (-not $pickMain) {
        $pickMain = $mainCandidates | Where-Object { $_.Arch -eq $osArch } | Select-Object -Last 1
    }
    if (-not $pickMain) {
        $pickMain = $mainCandidates | Select-Object -Last 1
    }
    if ($pickMain) {
        $pickMain.IsRecommended = $true
        $pickMain.Selected = $true
    }

    # Pick latest compatible architecture dependency runtime from each framework family
    $depFamilies = @{}
    foreach ($d in ($rows | Where-Object { $_.IsDependency -and ($_.Arch -in @($osArch, 'neutral')) })) {
        $fam = ($d.FileName -split '_\d+\.\d+')[0]
        $depFamilies[$fam] = $d
    }
    foreach ($k in $depFamilies.Keys) {
        $depFamilies[$k].Selected = $true
    }

    return @($rows)
}

function Get-RgAdguardStorePackages {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$InputText,
        [string]$Type = 'Auto',
        [ValidateSet('RP', 'Retail', 'WIS', 'WIF')][string]$Ring = 'RP',
        [string]$Lang = 'en-US'
    )

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $resolved = Resolve-MsStoreProductInput -InputText $InputText -RequestedType $Type

    $resp = Invoke-WebRequest -Uri 'https://store.rg-adguard.net/api/GetFiles' -Method Post -UseBasicParsing -TimeoutSec 25 -Headers @{
        'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) TechFlex-Toolkit'
        'Referer'    = 'https://store.rg-adguard.net/'
    } -Body @{
        type = $resolved.Type
        url  = $resolved.Value
        ring = $Ring
        lang = $Lang
    }

    $html = [string]$resp.Content
    $catId = ''
    if ($html -match 'CategoryID:\s*</b>\s*<i>([^<]+)</i>') { $catId = $Matches[1].Trim() }

    $packages = @(ConvertFrom-RgAdguardHtml -Html $html)
    if ($packages.Count -eq 0) {
        if ($html -match '(The server returned an empty list|Error|Not found|empty)') {
            throw "No packages returned by store.rg-adguard.net for '$($resolved.Value)' (type=$($resolved.Type), ring=$Ring)."
        }
        throw "No downloadable packages found for '$($resolved.Value)'."
    }

    $meta = Get-MsStoreAppMetadata -InputText $InputText
    if (-not $meta -and $resolved.Type -eq 'ProductId') { $meta = Get-MsStoreAppMetadata -InputText $resolved.Value }

    return [PSCustomObject]@{
        QueryType   = $resolved.Type
        QueryValue  = $resolved.Value
        Ring        = $Ring
        CategoryId  = $catId
        AppTitle    = $(if ($meta -and $meta.Title) { $meta.Title } else { $resolved.Value })
        Publisher   = $(if ($meta -and $meta.Publisher) { $meta.Publisher } else { 'Microsoft Store' })
        IconUrl     = $(if ($meta -and $meta.IconUrl) { $meta.IconUrl } else { '' })
        Packages    = $packages
        Recommended = @($packages | Where-Object { $_.IsRecommended }) | Select-Object -First 1
    }
}

function Install-RgAdguardPackages {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][object[]]$Packages,
        [string]$SaveDir = '',
        [switch]$InstallAfterDownload = $true,
        [scriptblock]$LogCallback
    )

    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    $toProcess = @($Packages | Where-Object { $_ -and $_.DownloadUrl -and $_.FileName })
    if ($toProcess.Count -eq 0) {
        & $log 'No packages selected to download.' 'WARN'
        return $false
    }

    $keepFiles = -not [string]::IsNullOrWhiteSpace($SaveDir)
    $workDir = if ($keepFiles) { $SaveDir } else { Join-Path $env:TEMP ("TechFlex-RgStore-" + [guid]::NewGuid().ToString('N').Substring(0, 8)) }
    if (-not (Test-Path -LiteralPath $workDir)) { New-Item -ItemType Directory -Path $workDir -Force -ErrorAction SilentlyContinue | Out-Null }

    $downloadedMain = [System.Collections.Generic.List[string]]::new()
    $downloadedDeps = [System.Collections.Generic.List[string]]::new()

    try {
        $wc = New-Object System.Net.WebClient
        $wc.Headers['User-Agent'] = 'TechFlex-Toolkit'
        try {
            $idx = 0
            foreach ($pkg in $toProcess) {
                $idx++
                $safeName = $pkg.FileName -replace '[\\/:*?"<>|]', '_'
                $outFile = Join-Path $workDir $safeName
                & $log "[$idx/$($toProcess.Count)] Downloading $($pkg.FileName) ($($pkg.SizeText))..." 'INFO'
                $wc.DownloadFile($pkg.DownloadUrl, $outFile)

                if (-not (Test-Path -LiteralPath $outFile) -or ((Get-Item -LiteralPath $outFile).Length -lt 64)) {
                    throw "Downloaded file invalid or empty: $safeName"
                }

                if ($pkg.Sha1 -and $pkg.Sha1 -match '^[0-9a-f]{40}$') {
                    $actualSha1 = (Get-FileHash -LiteralPath $outFile -Algorithm SHA1).Hash.ToLowerInvariant()
                    if ($actualSha1 -ne $pkg.Sha1) {
                        Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
                        throw "SHA-1 mismatch on $($pkg.FileName)! Expected $($pkg.Sha1), got $actualSha1."
                    }
                    & $log "  SHA-1 verified OK: $actualSha1" 'OK'
                }

                if ($pkg.IsInstallable) {
                    if ($pkg.IsDependency) { [void]$downloadedDeps.Add($outFile) }
                    else { [void]$downloadedMain.Add($outFile) }
                }
            }
        } finally {
            $wc.Dispose()
        }

        if ($InstallAfterDownload) {
            if ($downloadedMain.Count -eq 0 -and $downloadedDeps.Count -gt 0) {
                foreach ($dp in $downloadedDeps) { [void]$downloadedMain.Add($dp) }
                $downloadedDeps.Clear()
            }

            foreach ($mainPkg in $downloadedMain) {
                & $log "Installing $([System.IO.Path]::GetFileName($mainPkg)) via Add-AppxPackage..." 'INFO'
                if ($downloadedDeps.Count -gt 0) {
                    Add-AppxPackage -Path $mainPkg -DependencyPath @($downloadedDeps) -ForceApplicationShutdown -ErrorAction Stop
                } else {
                    Add-AppxPackage -Path $mainPkg -ForceApplicationShutdown -ErrorAction Stop
                }
                & $log "Installed $([System.IO.Path]::GetFileName($mainPkg)) successfully!" 'OK'
            }
        }

        if ($keepFiles) {
            & $log "Saved downloaded Store package(s) to: $workDir" 'OK'
        }
        return $true
    }
    finally {
        if (-not $keepFiles -and (Test-Path -LiteralPath $workDir)) {
            try { Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue } catch { }
        }
    }
}

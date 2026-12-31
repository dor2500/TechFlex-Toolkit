# Run-SmokeTests.ps1
# Automated syntax, localization parity, and core module unit smoke tests for TechFlex-Toolkit.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$failures = 0

function Assert-True {
    param([bool]$Condition, [string]$Name)
    if ($Condition) {
        Write-Host "[PASS] $Name" -ForegroundColor Green
    }
    else {
        Write-Host "[FAIL] $Name" -ForegroundColor Red
        $script:failures++
    }
}

# 1. PowerShell 5.1 AST Syntax Check on all .ps1 files
$ps1Files = Get-ChildItem -Path $root -Filter '*.ps1' -Recurse
$syntaxErrs = 0
foreach ($f in $ps1Files) {
    $errs = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs) | Out-Null
    if ($errs.Count -gt 0) {
        $syntaxErrs += $errs.Count
        Write-Host "  Syntax error in $($f.FullName): $($errs[0].Message)" -ForegroundColor Red
    }
}
Assert-True ($syntaxErrs -eq 0) "AST ParseFile across $($ps1Files.Count) .ps1 files (0 errors)"

# 2. Language JSON Parity Check (en.json vs he.json)
$enKeys = (Get-Content (Join-Path $root 'languages\en.json') -Raw | ConvertFrom-Json).PSObject.Properties.Name
$heKeys = (Get-Content (Join-Path $root 'languages\he.json') -Raw | ConvertFrom-Json).PSObject.Properties.Name
$missingHe = @($enKeys | Where-Object { $_ -notin $heKeys })
$missingEn = @($heKeys | Where-Object { $_ -notin $enKeys })
Assert-True ($missingHe.Count -eq 0 -and $missingEn.Count -eq 0) "Language JSON key parity ($($enKeys.Count) en / $($heKeys.Count) he)"

# 3. Module Unit Smoke Tests
. (Join-Path $root 'modules\apps.ps1')
. (Join-Path $root 'modules\office.ps1')
. (Join-Path $root 'modules\iso.ps1')
. (Join-Path $root 'modules\cmdhub.ps1')

$winstallIds = @(Resolve-WinstallPackageIds -InputText '{"apps":[{"_id":"7zip.7zip"},{"_id":"voidtools.Everything"}]}')
Assert-True ($winstallIds.Count -eq 2 -and $winstallIds -contains '7zip.7zip') 'Resolve-WinstallPackageIds parses winstall.app JSON'

$wingetExportIds = @(Resolve-WinstallPackageIds -InputText '{"Sources":[{"Packages":[{"PackageIdentifier":"Git.Git"}]}]}')
Assert-True ($wingetExportIds.Count -eq 1 -and $wingetExportIds -contains 'Git.Git') 'Resolve-WinstallPackageIds parses winget export JSON'

$officeXml = New-TechFlexOfficeXml -VersionId '2024' -ProductId 'ProPlus2024Volume' -Channel 'PerpetualVL2024' -Architecture '64' -Languages @('he-il', 'en-us') -ProductKey 'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX'
$parsedOffice = [xml]$officeXml
Assert-True ($null -ne $parsedOffice.Configuration.Add.Product.PIDKEY) 'New-TechFlexOfficeXml produces valid XML with PIDKEY'

$unattendXml = New-TechFlexAutounattendXml -BypassWin11 $true -SkipOobe $true -HasPostInstall $true -LocalUsername 'TechUser' -LocalPassword 'Pass123!' -ComputerName 'TECH-PC-01'
$parsedUnattend = [xml]$unattendXml
Assert-True ($null -ne $parsedUnattend.unattend) 'New-TechFlexAutounattendXml produces valid XML'

$isoCatalog = @(Get-WindowsIsoCatalog)
$evalItems = @($isoCatalog | Where-Object { $_.Engine -eq 'EvalCenter' })
Assert-True (@($evalItems | Where-Object { $_.IsoUrl -notmatch '^https://go\.microsoft\.com/' }).Count -eq 0) 'Every Windows Server entry has a direct Microsoft ISO link (no browser redirect)'
Assert-True ((Get-MctLanguageCode 'English') -eq 'en-us' -and (Get-MctLanguageCode 'Hebrew') -eq 'he-il' -and (Get-MctLanguageCode 'English International') -eq 'en-gb') 'Get-MctLanguageCode maps UI languages to Microsoft catalog codes'
Assert-True ((Get-EsdEditionIds 'Windows 11 Pro for Workstations') -join ',' -eq 'ProfessionalWorkstation' -and (Get-EsdEditionIds 'Windows 11 Pro') -join ',' -eq 'Professional' -and (Get-EsdEditionIds 'Home/Pro/Edu (Multi-Edition)').Count -eq 3) 'Get-EsdEditionIds maps UI editions to ESD EditionIds'

. (Join-Path $root 'modules\toolbox.ps1')
. (Join-Path $root 'modules\remote.ps1')
$tb = @(Get-TechFlexToolboxCatalog)
$tbCats = @(Get-TechFlexToolboxCategories | ForEach-Object { $_.Id })
Assert-True ($tb.Count -ge 80) "Get-TechFlexToolboxCatalog contains $($tb.Count) tools (>= 80)"
Assert-True (@($tb | Where-Object { $tbCats -notcontains $_.Cat -or -not $_.En -or -not $_.He -or -not $_.Script }).Count -eq 0) 'Every toolbox item has a known category, EN + HE names and a script'
$archive = @($script:WindowsReleaseArchive)
Assert-True ($archive.Count -ge 15 -and @($archive | Where-Object { -not $_.Esd -and $_.Cab -notmatch '^https://(download|go)\.microsoft\.com/' }).Count -eq 0) "Windows release archive has $($archive.Count) official Microsoft catalogs"
$roundTrip = @($archive | Where-Object { (Find-WindowsReleaseArchive -OsId $_.Os -Release (Get-WindowsReleaseLabel $_)) -ne $_ })
Assert-True ($roundTrip.Count -eq 0 -and -not (Find-WindowsReleaseArchive -OsId 'Win11' -Release 'Latest (Microsoft Official Current)')) 'Every release label maps back to its catalog; Latest stays on the live path'
Assert-True (@(Get-WindowsIsoReleases -OsId 'Win10').Count -eq 13 -and @(Get-WindowsIsoReleases -OsId 'Win11').Count -eq 5) 'ISO page lists Latest + every archived Windows 10 / 11 release'
$e1607 = $script:WindowsReleaseArchive | Where-Object { $_.Rel -eq '1607' }
$he1607 = Get-EmbeddedEsdEntry -Table $e1607.Esd -Language 'Hebrew' -Architecture 'x64'
$en1607 = Get-EmbeddedEsdEntry -Table $e1607.Esd -Language 'English' -Architecture 'x64'
$bad1607 = try { Get-EmbeddedEsdEntry -Table $e1607.Esd -Language 'English' -Architecture 'arm64' | Out-Null; $false } catch { $_.Exception.Message -match 'Languages still available' }
$rows1607 = @(($e1607.Esd -split '\r?\n') | Where-Object { $_.Trim() })
Assert-True ($he1607.Kind -eq 'Combined' -and $he1607.Sha1 -eq 'B7169BF7DA967B3C07970B0EB3B0339C54E77AF2' -and $he1607.FilePath -like 'http://fg.ds.b1.download.windowsupdate.com/*' -and $en1607.Kind -eq 'CombinedN' -and $bad1607) 'Windows 10 1607: Hebrew gets the full image, English the N image, a missing language lists what is left'
Assert-True ($rows1607.Count -ge 100 -and @($rows1607 | Where-Object { $_ -notmatch '^[a-z]{2}(-[a-z]+)+ x(64|86) Combined\w* \d+ [a-z]/Updt/\d{4}/\d{2}/[\w\.\-]+_[0-9a-f]{40}\.esd$' }).Count -eq 0) "Windows 10 1607: $($rows1607.Count) ESDs, each on Microsoft's update server with its SHA1 in the name"

# IP scanner: range parsing and device-type guesses
. (Join-Path $root 'modules\netscan.ps1')
Assert-True ((ConvertTo-IpList '192.168.1.0/24').Count -eq 254 -and (ConvertTo-IpList '192.168.1.0/24')[0] -eq '192.168.1.1' -and (ConvertTo-IpList '192.168.1.0/24')[-1] -eq '192.168.1.254') 'IP scanner: /24 expands to .1-.254'
Assert-True (((ConvertTo-IpList '10.0.0.250-10.0.1.2') -join ',') -eq '10.0.0.250,10.0.0.251,10.0.0.252,10.0.0.253,10.0.0.254,10.0.0.255,10.0.1.0,10.0.1.1,10.0.1.2') 'IP scanner: ranges cross octet boundaries'
Assert-True (((ConvertTo-IpList '172.16.5.7-9') -join ',') -eq '172.16.5.7,172.16.5.8,172.16.5.9' -and @(ConvertTo-IpList '8.8.8.8').Count -eq 1) 'IP scanner: short ranges and single addresses'
$tooBig = $false; try { ConvertTo-IpList '10.0.0.0/16' | Out-Null } catch { $tooBig = $true }
$junk = $false; try { ConvertTo-IpList 'hello' | Out-Null } catch { $junk = $true }
Assert-True ($tooBig -and $junk) 'IP scanner: rejects oversized and malformed ranges'
Assert-True ((Get-ScanDeviceKind -Ip '1.1.1.1' -Gateway '1.1.1.1') -eq 'router' -and (Get-ScanDeviceKind -Ip '1.1.1.5' -OpenPorts 9100) -eq 'printer' -and (Get-ScanDeviceKind -Ip '1.1.1.6' -OpenPorts 3389) -eq 'pc' -and (Get-ScanDeviceKind -Ip '1.1.1.7' -Mac '3A-11-22-33-44-55') -eq 'privatemac') 'IP scanner: device-type guesses'
$heKeys = (Get-Content (Join-Path $root 'languages\he.json') -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties.Name
Assert-True (@('self', 'router', 'printer', 'linux', 'pc', 'web', 'privatemac', 'device' | Where-Object { $heKeys -notcontains ('ScanKind' + (Get-Culture).TextInfo.ToTitleCase($_)) }).Count -eq 0) 'IP scanner: every device type has a translation'

# winstall tab: parsing winget's search table (any language, CR spinner noise, truncated IDs dropped)
. (Join-Path $root 'modules\apps.ps1')
$wgSample = @("   - `r   \ `rName                Id                 Version  Match        Source", '-----------------------------------------------------------------------',
    'VLC media player    VideoLAN.VLC       3.0.24   Moniker: vlc winget', 'WhatsApp            9NKSQGP7F2NH       Unknown               msstore',
    'Some Long App       Vendor.Very.Long…  1.0                   winget')
$wgRows = @(ConvertFrom-WingetTable -Lines $wgSample)
Assert-True ($wgRows.Count -eq 2 -and $wgRows[0].Id -eq 'VideoLAN.VLC' -and $wgRows[0].Version -eq '3.0.24' -and $wgRows[0].Source -eq 'winget' -and $wgRows[1].Source -eq 'msstore') 'winstall: winget search table parses into packages'
$heWs = @(Get-WinstallPopularApps)
Assert-True ($heWs.Count -ge 40 -and @($heWs | Where-Object { $_.Id -notmatch '^[A-Za-z0-9][\w\.\-\+]*\.[\w\.\-\+]+$|^[A-Z0-9]{12}$' }).Count -eq 0) 'winstall: popular list has valid package IDs'
$wsSample = '{"total":2,"data":[{"_id":"VideoLAN.VLC","name":"VLC media player","icon":"VideoLAN.VLC.png","publisher":"VideoLAN","desc":"Plays  everything.","latestVersion":"3.0.24","tags":["video"]},{"_id":"Some.NoIcon","name":"no icon app","publisher":"X"}]}' | ConvertFrom-Json
$wsCards = @(foreach ($a in $wsSample.data) { ConvertTo-WinstallApp $a })
Assert-True ($wsCards[0].IconUrl -eq 'https://api.winstall.app/icons/VideoLAN.VLC.png' -and $wsCards[0].LetterVis -eq 'Collapsed' -and $wsCards[0].Desc -eq 'Plays everything.' -and $wsCards[1].IconUrl -eq $null -and $wsCards[1].Letter -eq 'N' -and $wsCards[1].LetterVis -eq 'Visible') 'winstall.app: API apps become cards with icons or letter tiles'
$wsPackObj = ConvertTo-WinstallPack ('{"_id":"abc","name":"Essentials","description":"d","appCount":14,"apps":[{"_id":"Google.Chrome","name":"Chrome","icon":"Google.Chrome.png"},{"_id":"7zip.7zip","name":"7-Zip"}]}' | ConvertFrom-Json)
Assert-True ($wsPackObj.AppCount -eq 14 -and @($wsPackObj.Apps).Count -eq 2 -and @($wsPackObj.Icons).Count -eq 2 -and @($wsPackObj.Apps)[1].IconUrl -eq (Get-TfxAppIcon '7zip.7zip')) 'winstall.app: community packs keep their apps and icons (TechFlex icon when winstall has none)'
$wsPin = $wsCards[0].PSObject.Copy(); $wsPin | Add-Member PinVersion '3.0.20'
$wsLine = Get-WinstallInstallLine -App $wsPin
Assert-True ($wsLine -match '--id=VideoLAN\.VLC -e -v "3\.0\.20" --source winget' -and (Get-WinstallInstallLine -App $wsCards[0]) -notmatch ' -v ' -and @(Resolve-WinstallPackageIds -InputText $wsLine) -contains 'VideoLAN.VLC') 'winstall.app: install lines pin a chosen version and still parse'
$wsEn = Get-Content (Join-Path $root 'languages\en.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$wsHe = Get-Content (Join-Path $root 'languages\he.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$wsKeys = @('all', 'trending', 'packs', 'packs_trending') + @(Get-WinstallCategoryList)
Assert-True (@($wsKeys | Where-Object { -not $wsEn."WsNav_$_" -or -not $wsHe."WsNav_$_" }).Count -eq 0) 'winstall.app: every menu section and category has a translation'
. (Join-Path $root 'modules\remote.ps1')
$mainText = Get-Content (Join-Path $root 'TechFlex-Toolkit.ps1') -Raw -Encoding UTF8
Assert-True ($mainText -match 'Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass') 'Portable startup bypasses ExecutionPolicy for its own process before loading modules'

# Windows PowerShell 5.1 reads BOM-less files in the ANSI code page, which garbles Hebrew text.
# run.ps1 is the exception: it is fetched with `irm ... | iex`, which keeps a BOM as a stray character and fails.
$noBom = @(Get-ChildItem -Path $root -Filter '*.ps1' -Recurse | Where-Object { $_.Name -ne 'run.ps1' } | Where-Object {
    $b = [System.IO.File]::ReadAllBytes($_.FullName)
    -not ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)
})
Assert-True ($noBom.Count -eq 0) "All .ps1 files are UTF-8 with BOM (missing: $(($noBom | ForEach-Object Name) -join ', '))"
$runBytes = [System.IO.File]::ReadAllBytes((Join-Path $root 'run.ps1'))
Assert-True (@($runBytes | Where-Object { $_ -gt 127 }).Count -eq 0) 'run.ps1 is plain ASCII with no BOM (safe for irm | iex)'
$runErr = $null; [void][System.Management.Automation.PSParser]::Tokenize([System.Text.Encoding]::ASCII.GetString($runBytes), [ref]$runErr)
Assert-True (@($runErr).Count -eq 0) 'run.ps1 parses as a plain string, the way iex receives it'

$cmds = @(Get-TechFlexCommandCatalog)
Assert-True ($cmds.Count -ge 800) "Get-TechFlexCommandCatalog contains $($cmds.Count) curated commands (>= 800)"


# Pi Agent
. (Join-Path $root 'modules\piagent.ps1')
$piModels = @(
    [PSCustomObject]@{ Id = 'deepseek/deepseek-v4-flash'; Created = 100 },
    [PSCustomObject]@{ Id = 'deepseek/deepseek-v4.1-flash'; Created = 200 },
    [PSCustomObject]@{ Id = 'deepseek/deepseek-v4.1-flash:batch'; Created = 300 },
    [PSCustomObject]@{ Id = 'openai/gpt-5'; Created = 400 }
)
Assert-True ((Select-PiAgentDefaultModel -Models $piModels) -eq 'deepseek/deepseek-v4.1-flash') 'Pi Agent: newest DeepSeek Flash is the default when there is no rolling alias'
$piModels += [PSCustomObject]@{ Id = '~deepseek/deepseek-flash-latest'; Created = 50 }
Assert-True ((Select-PiAgentDefaultModel -Models $piModels) -eq '~deepseek/deepseek-flash-latest') 'Pi Agent: the DeepSeek Flash "latest" alias wins when OpenRouter has it'
$piProv = @(Get-PiAgentProviders)
Assert-True (@($piProv | Where-Object { $_.Id -eq 'openrouter' -and $_.Available }).Count -eq 1 -and @($piProv | Where-Object { $_.Id -notin 'openrouter', 'claude', 'codex', 'gemini', 'local' }).Count -eq 0) 'Pi Agent: OpenRouter is always offered; only known CLIs and local AI are detected'
$piTranscript = ConvertTo-PiAgentTranscript -System 'SYS' -History @(@{ role = 'user'; content = 'hi' }, @{ role = 'assistant'; content = 'hello' }) -Prompt 'next'
Assert-True ($piTranscript -match 'SYS' -and $piTranscript -match '\[assistant\]: hello' -and $piTranscript.TrimEnd().EndsWith('next')) 'Pi Agent: CLI transcript keeps the conversation and ends with the new prompt'

$piReq = @(Get-PiAgentCheckRequest -Text "Let me look.`n**RUN: network, ping, format_c, dns**")
Assert-True (($piReq -join ',') -eq 'network,ping,dns' -and @(Get-PiAgentCheckRequest -Text 'I will run the network check').Count -eq 0) 'Pi Agent: only known check ids are taken from a RUN line'
$piSys = Get-PiAgentSystemPrompt -Lang 'he'
Assert-True ($piSys -match 'RUN: id1' -and $piSys -match '- speed:' -and $piSys -match 'Hebrew') 'Pi Agent: the system prompt lists the checks and the RUN format'
$piSysOut = Invoke-PiAgentCheck -Id 'system'
Assert-True ($piSysOut -match '^OS: ' -and $piSysOut -match 'RAM: ' -and (Invoke-PiAgentCheck -Id 'nope') -match 'Unknown') 'Pi Agent: the system check reads OS and RAM; unknown ids do nothing'

# Pro Tools (Extended mode) catalog
. (Join-Path $root 'modules\pro.ps1')
$proAll = @(Get-TfxProFeatures)
Assert-True ($proAll.Count -ge 560 -and @($script:TfxProLoadErrors).Count -eq 0) "Pro: catalog loads $($proAll.Count) tools with no load errors"
Assert-True (@($proAll.Id | Sort-Object -Unique).Count -eq $proAll.Count) 'Pro: tool ids are unique'
Assert-True (@($proAll | Where-Object { $_.Mode -eq 'change' -and -not $_.Plan }).Count -eq 0) 'Pro: every change tool has a plan'
Assert-True (@($proAll | Where-Object { -not $_.He -or -not $_.En }).Count -eq 0) 'Pro: every tool has English and Hebrew names'
$proPi = @(Get-TfxProPiList)
Assert-True ($proPi.Count -gt 100 -and @($proPi | Where-Object { $_.Mode -ne 'read' -or $_.Sensitive -or $_.Params.Count }).Count -eq 0) 'Pro: Pi gets only read-only, non-sensitive tools'
Assert-True ((Invoke-TfxPro -Id 'net-privacy-on' -DryRun) -match '^DRY-RUN') 'Pro: dry-run of a change tool only returns its plan'
Assert-True ((@(Find-TfxPro -Query '#75').Id -contains 'net-privacy-on') -and @(Find-TfxPro -Query 'סוללה').Count -gt 0) 'Pro: search by idea number and in Hebrew'
$red = ConvertTo-TfxRedacted 'mail a@b.com ip 10.1.2.3 mac 00-11-22-33-44-55'
Assert-True ($red -notmatch 'a@b\.com|10\.1\.2\.3|00-11-22') 'Pro: redaction hides email, IP and MAC'
Assert-True ((@(Get-PiAgentCheckRequest -Text 'RUN: sto-bloat, sec-wifi-key') -join ',') -eq 'sto-bloat') 'Pi Agent: Pro read tools allowed, sensitive tools refused'

# Button audit fixes (v1.14.1): OPENS wired, CmdHub dedupe/Opens, anchored offline patterns
. (Join-Path $root 'modules\toolbox.ps1')
$tb = @(Get-TechFlexToolboxCatalog)
foreach ($n in 'TailRemote', 'CyberChef', 'Sniffnet', 'ServiWin', 'AD Explorer', 'Policy Analyzer') {
    Assert-True (@($tb | Where-Object { $_.En -eq $n -and $_.Cat -eq 'opens' }).Count -eq 1) "Toolbox OPENS card wired: $n"
}
$cmdAll = @(Get-TechFlexCommandCatalog -IncludeInstalled)
Assert-True (@($cmdAll.Command | Group-Object | Where-Object { $_.Count -gt 1 }).Count -eq 0) 'CmdHub: no duplicate commands (core/TSV/installed)'
Assert-True (@($cmdAll | Where-Object { $_.Command -match '^\S+\.(msc|cpl)$' -and -not $_.Opens }).Count -eq 0) 'CmdHub: .msc/.cpl launchers are marked Opens'
$shortPats = @(Get-TechFlexAppCatalog | Where-Object { $_.FilePattern -match '^\*[A-Za-z]{1,3}\*$' })
Assert-True ($shortPats.Count -eq 0) 'Apps: no overly broad 1-3 letter offline FilePattern'

# CmdHub per-command icons (v1.14.2): every command gets a cool icon + colour
$cmdIcons = @($cmdAll | ForEach-Object { Get-TechFlexCommandIcon -Command $_.Command -Category $_.Category -Type $_.Type -Description $_.Description })
Assert-True (@($cmdIcons | Where-Object { -not $_.Icon -or $_.Color -notmatch '^#[0-9A-Fa-f]{6}$' }).Count -eq 0) 'CmdHub icons: every command has an icon and a colour'
Assert-True (@($cmdIcons.Icon | Select-Object -Unique).Count -ge 25) 'CmdHub icons: at least 25 distinct icons across the catalog'
Assert-True ((Get-TechFlexCommandIcon -Command 'ipconfig /flushdns' -Category 'Network & DNS' -Type 'CMD').Icon -eq '🧭') 'CmdHub icons: DNS command gets the compass'
Assert-True ((Get-TechFlexCommandIcon -Command 'netsh advfirewall show allprofiles' -Category 'Security & Firewall' -Type 'CMD').Icon -eq '🛡️') 'CmdHub icons: firewall command gets the shield'
Assert-True ((Get-TechFlexCommandIcon -Command 'Get-Process' -Category 'All PowerShell commands' -Type 'PowerShell').Icon -eq '⚙️') 'CmdHub icons: process command gets the gear'
Assert-True ((Get-TechFlexCommandIcon -Command 'Remove-Item' -Category 'All PowerShell commands' -Type 'PowerShell').Icon -eq '🗑️') 'CmdHub icons: Remove verb gets the trash can'
# Many more CMD/PowerShell commands (v1.16.0): 1,258 curated commands, new icon topics
$cmdCurated = @(Get-TechFlexCommandCatalog)
Assert-True ($cmdCurated.Count -ge 1250) 'CmdHub v1.16.0: at least 1,250 curated commands'
Assert-True (@($cmdCurated | Where-Object Type -eq 'CMD').Count -ge 800) 'CmdHub v1.16.0: at least 800 CMD commands'
Assert-True (@($cmdCurated | Where-Object Type -eq 'PowerShell').Count -ge 400) 'CmdHub v1.16.0: at least 400 PowerShell commands'
foreach ($probe in 'netsh wlan export profile folder=%TEMP% key=clear', 'Get-NetTCPConnection -State Established | Format-Table LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess -AutoSize', 'certutil -hashfile C:\Windows\System32\notepad.exe SHA256', 'Get-ChildItem Cert:\LocalMachine\My | Format-Table Subject,NotAfter,Thumbprint -AutoSize', 'wsl --list --verbose', 'slmgr /dli', 'Get-Clipboard') {
    Assert-True (@($cmdCurated | Where-Object { $_.Command -eq $probe }).Count -eq 1) "CmdHub v1.16.0 command present: $probe"
}
Assert-True ((Get-TechFlexCommandIcon -Command 'certutil -store My' -Category 'Security & Firewall' -Type 'CMD' -Description 'Personal certificate store').Icon -eq '📜') 'CmdHub icons: certificate gets the scroll'
Assert-True ((Get-TechFlexCommandIcon -Command 'Get-FileHash file -Algorithm SHA256' -Category 'Security & Firewall' -Type 'PowerShell').Icon -eq '🧬') 'CmdHub icons: hash gets DNA'
Assert-True ((Get-TechFlexCommandIcon -Command 'ssh user@host' -Category 'Remote & RDP' -Type 'CMD').Icon -eq '🔑') 'CmdHub icons: SSH gets the key'
Assert-True ((Get-TechFlexCommandIcon -Command 'Get-Clipboard' -Category 'Files & Text' -Type 'PowerShell').Icon -eq '📋') 'CmdHub icons: clipboard gets the clipboard'
Assert-True (@($cmdIcons.Icon | Select-Object -Unique).Count -ge 40) 'CmdHub icons: at least 40 distinct icons after v1.16.0'

# Light themes fully light (v1.14.3): console surfaces light, no dark console overrides
$mainText = Get-Content -LiteralPath (Join-Path $root 'TechFlex-Toolkit.ps1') -Raw
foreach ($themeName in 'Light', 'Paper', 'Mint') {
    $themeLine = ($mainText -split "`n" | Where-Object { $_ -match "\`$t\['$themeName'\]" } | Select-Object -First 1)
    foreach ($key in 'BgConsole', 'BgConsoleInner', 'DangerBg', 'AlertCritBg', 'AlertWarnBg', 'AlertOkBg') {
        $hex = if ($themeLine -match "$key = '#([0-9A-Fa-f]{6})'") { $Matches[1] } else { '' }
        $lum = if ($hex) { ([Convert]::ToInt32($hex.Substring(0,2),16) + [Convert]::ToInt32($hex.Substring(2,2),16) + [Convert]::ToInt32($hex.Substring(4,2),16)) / 3 } else { 0 }
        Assert-True ($lum -gt 200) "Light theme $themeName`: $key is light ($hex)"
    }
}
Assert-True ($mainText -notmatch 'Background="#07080C" Foreground="#E2E8F0"') 'Console: no hardcoded dark output surface'
Assert-True ($mainText -match 'Background="\{DynamicResource BgConsoleInner\}"') 'Console: output uses themed BgConsoleInner'


# Many more options (v1.15.0): Wave B/C winget cards, OPENS cards, native Toolbox items
$appCat = @(Get-TechFlexAppCatalog)
Assert-True ($appCat.Count -ge 270) "Apps: catalog grew to $($appCat.Count) entries"
Assert-True (@($appCat.WingetId | Sort-Object -Unique).Count -eq $appCat.Count) 'Apps: winget ids are unique'
Assert-True (@($appCat.Id | Sort-Object -Unique).Count -eq $appCat.Count) 'Apps: catalog ids are unique'
foreach ($wid in 'memstechtips.Winhance','TeamSophia.SophiaScript','GlennDelahoy.SnappyDriverInstallerOrigin','HiBitSoftware.HiBitUninstaller','AlexanderShaduri.GSmartControl','AndyFul.ConfigureDefender','DNSCrypt.dnscrypt-proxy','AdGuard.AdGuardHome','ZeroTier.ZeroTierOne','kingToolbox.WindTerm','Romanitho.Winget-AutoUpdate','topgrade-rs.topgrade','Veeam.VeeamAgent','VirusTotal.YARA-X','Resplendence.LatencyMon','NetSetMan.NetSetMan','Yubico.YubikeyManager','NirSoft.WhatIsHang','NirSoft.FullEventLogView') {
    Assert-True (@($appCat | Where-Object { $_.WingetId -eq $wid }).Count -eq 1) "Apps: $wid present once"
    Assert-True ((Get-TfxAppDesc -Id $wid -Lang 'he') -and (Get-TfxAppDesc -Id $wid -Lang 'en')) "Apps: $wid has Hebrew and English descriptions"
}
$tbAll = @(Get-TechFlexToolboxCatalog)
Assert-True ($tbAll.Count -ge 155) "Toolbox: catalog grew to $($tbAll.Count) items"
foreach ($n in 'MeshCentral','Pangolin','Hayabusa','capa (Mandiant)','Velociraptor','TinyWall','PSAppDeployToolkit','PingCastle','IntuneWinAppUtil','Rescuezilla','Create Restore Point','Defender Quick Scan','SFC System File Scan','Flush DNS Cache','Startup Entries Audit','Problem Devices','Services','Device Manager','Group Policy Editor') {
    Assert-True (@($tbAll | Where-Object { $_.En -eq $n }).Count -eq 1) "Toolbox item wired: $n"
}
Assert-True (@($tbAll | Where-Object { -not $_.En -or -not $_.He -or -not $_.DescEn -or -not $_.DescHe }).Count -eq 0) 'Toolbox: every item has English and Hebrew name and description'

# Magic Lab original options (v1.17.0)
$tbMagic = @(Get-TechFlexToolboxCatalog)
Assert-True ($tbMagic.Count -ge 198) "Magic Lab: Toolbox grew to $($tbMagic.Count) items"
Assert-True (@(Get-TechFlexToolboxCategories | Where-Object Id -eq 'magic').Count -eq 1) 'Magic Lab: category exists'
Assert-True (@($tbMagic | Where-Object Cat -eq 'magic').Count -ge 28) 'Magic Lab: at least 28 original options'
foreach ($n in 'Save Time Machine Snapshot','Compare Time Machine','Why Is It Slow?','Internet Blame Game','Crash Detective','Printer Whisperer','PC Handover Card','Redacted Support Bundle','Boss Key','Panic Button Report') {
    Assert-True (@($tbMagic | Where-Object { $_.En -eq $n -and $_.Cat -eq 'magic' }).Count -eq 1) "Magic Lab item wired: $n"
}
foreach ($fn in 'Save-MagicSnapshot','Compare-MagicSnapshot','Invoke-MagicSlowCheck','Invoke-MagicInternetBlame','Invoke-MagicCrashDetective','Export-MagicHandoverCard','Export-MagicSupportBundle','Invoke-MagicPanicReport') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "Magic Lab function exists: $fn"
}


# Fixes & polish (v1.17.1): counts, recommended ids, version consistency, lab preflight text
$ossApps = @($appCat | Where-Object { $_.Category -like 'Oss*' })
Assert-True ($ossApps.Count -ge 200) "Apps: open-source side menu has $($ossApps.Count) tools (>= 200)"
Assert-True (@($script:TfxRecommendedApps | Where-Object { $appCat.WingetId -notcontains $_ }).Count -eq 0) 'Apps: every recommended pick exists in the catalog'
Assert-True (@($script:TfxRecommendedApps | Sort-Object -Unique).Count -eq @($script:TfxRecommendedApps).Count) 'Apps: recommended picks are unique'
$buildText = Get-Content -LiteralPath (Join-Path $root 'build.ps1') -Raw
$buildVer = if ($buildText -match "\$Version = '([0-9.]+)'") { $Matches[1] } else { '' }
Assert-True ($buildVer -and $wsEn.VersionBadge -eq "v$buildVer" -and $wsHe.VersionBadge -eq "v$buildVer") "Version: build.ps1 ($buildVer) matches EN/HE badges"
$labText = Get-Content -LiteralPath (Join-Path $root 'modules\pro\99-lab.ps1') -Raw
Assert-True ($labText -match 'depends on local TechFlex files') 'lab-remote-run: preflight explains local-file-dependent tools'
Assert-True ($labText -match 'Select-Object -Unique') 'lab-remote-run: computer names are deduped'
$tbText = Get-Content -LiteralPath (Join-Path $root 'modules\toolbox.ps1') -Raw
Assert-True ($tbText -match 'Snapshot file is corrupt') 'Magic Lab: corrupt snapshot is handled with a clear message'



# Hour-scan expansion (v1.18.0): Magic Lab II, OPENS wave, winget wave, CmdHub wave
$tb18 = @(Get-TechFlexToolboxCatalog)
Assert-True ($tb18.Count -ge 276) "v1.18.0: Toolbox grew to $($tb18.Count) items"
Assert-True (@($tb18 | Where-Object Cat -eq 'magic').Count -ge 74) 'v1.18.0: Magic Lab has at least 74 options'
foreach ($n in 'PATH Doctor','Wake-Up Culprit','Sleep Blocker','Boot Autopsy','Pending Reboot X-Ray','Keyboard Layout Chaos','Mapped Drive Doctor','Camera and Mic Witness','Encryption Posture','Restore Point Guardian') {
    Assert-True (@($tb18 | Where-Object { $_.En -eq $n -and $_.Cat -eq 'magic' }).Count -eq 1) "v1.18.0 Magic Lab II item wired: $n"
}
foreach ($fn in 'Invoke-MagicPathDoctor','Invoke-MagicWakeCulprit','Invoke-MagicPendingReboot','Invoke-MagicKeyboardChaos','Invoke-MagicEncryptionPosture') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "v1.18.0 Magic Lab II function exists: $fn"
}
foreach ($n in 'Microsoft Connectivity Analyzer','Microsoft 365 Admin','Microsoft Intune Admin','VirusTotal','MXToolbox','Microsoft Update Catalog','Dell Support','NVIDIA Drivers') {
    Assert-True (@($tb18 | Where-Object { $_.En -eq $n -and $_.Cat -eq 'opens' }).Count -eq 1) "v1.18.0 OPENS card wired: $n"
}
$app18 = @(Get-TechFlexAppCatalog)
Assert-True ($app18.Count -ge 321) "v1.18.0: app catalog grew to $($app18.Count) entries"
Assert-True (@($app18 | Where-Object { $_.Category -like 'Oss*' }).Count -ge 240) 'v1.18.0: at least 240 open-source tools'
foreach ($wid in 'rcmaehl.WhyNotWin11','Cyanfish.NAPS2','Genymobile.scrcpy','Google.PlatformTools','Microsoft.Sysinternals.Handle','Microsoft.Sysinternals.ZoomIt','UweSieber.UsbTreeView','AquaSecurity.Trivy','Sandboxie.Plus','Dell.CommandUpdate.Universal') {
    Assert-True (@($app18 | Where-Object { $_.WingetId -eq $wid }).Count -eq 1) "v1.18.0 Apps: $wid present once"
    Assert-True ((Get-TfxAppDesc -Id $wid -Lang 'he') -and (Get-TfxAppDesc -Id $wid -Lang 'en')) "v1.18.0 Apps: $wid has Hebrew and English descriptions"
}
$cmd18 = @(Get-TechFlexCommandCatalog)
Assert-True ($cmd18.Count -ge 1358) "v1.18.0: CmdHub curated catalog has $($cmd18.Count) commands"
foreach ($probe in 'start ms-settings:privacy-webcam','Get-MpComputerStatus | Select-Object AMServiceEnabled,AntivirusEnabled,RealTimeProtectionEnabled,IsTamperProtected,AntivirusSignatureVersion,AntivirusSignatureLastUpdated,QuickScanAge,FullScanAge','Get-VM | Select-Object Name,State,CPUUsage,MemoryAssigned,Uptime,Version') {
    Assert-True (@($cmd18 | Where-Object { $_.Command -eq $probe }).Count -eq 1) "v1.18.0 CmdHub command present: $probe"
}
Assert-True ($tbText -match 'Recovery keys are never read or shown') 'v1.18.0: Encryption Posture never shows recovery keys'


# v1.19.2 security & trust (issue #9)
$readmeText = Get-Content -LiteralPath (Join-Path $root 'README.md') -Raw
$securityText = Get-Content -LiteralPath (Join-Path $root 'SECURITY.md') -Raw
$workflowText = Get-Content -LiteralPath (Join-Path $root '.github\workflows\build-and-sign.yml') -Raw
Assert-True ($readmeText -match 'Security & trust' -and $readmeText -match 'SHA256SUMS\.txt' -and $readmeText -match 'never installed silently') 'v1.19.2: README security & trust section with hashes and remote-tool wording'
Assert-True ($securityText -match 'exact detection name' -and $securityText -match 'process only') 'v1.19.2: SECURITY.md false-positive guide and process-scoped policy'
Assert-True ($workflowText -match 'SHA256SUMS\.txt' -and $workflowText -match 'Get-FileHash') 'v1.19.2: release workflow publishes SHA256SUMS.txt'

# Open Source Guide and catalog fixes (v1.20.0)
. (Join-Path $root 'modules\ossguide.ps1')
$oss = @(Get-TfxOssGuide)
$ossCats = @(Get-TfxOssGuideCategories | ForEach-Object { $_.Id })
Assert-True ($oss.Count -ge 53) "Open Source Guide: $($oss.Count) programs"
Assert-True (@($oss.Id | Sort-Object -Unique).Count -eq $oss.Count) 'Open Source Guide: every program is listed once'
Assert-True (@($oss | Where-Object { $ossCats -notcontains $_.Cat -or -not $_.License -or -not (Test-WinstallPackageId $_.Id) }).Count -eq 0) 'Open Source Guide: known category, license and valid package ID'
Assert-True (@($oss | Where-Object { $_.He -notmatch '[\u05D0-\u05EA]' -or -not $_.En -or @($_.StepsHe).Count -ne 3 -or @($_.StepsEn).Count -ne 3 }).Count -eq 0) 'Open Source Guide: Hebrew and English text with three steps each'
Assert-True (@($oss | Where-Object { $_.Site -notmatch '^https://' -or $_.Guide -notmatch '^https://' -or ($_.GuideHe -and $_.GuideHe -notmatch '^https://') -or ($_.Download -and $_.Download -notmatch '^https://') }).Count -eq 0) 'Open Source Guide: every link is https'
Assert-True (@($ossCats | Where-Object { @(Find-TfxOssGuide -Category $_).Count -eq 0 }).Count -eq 0) 'Open Source Guide: no empty category'
Assert-True (@(Find-TfxOssGuide -Query 'גיבוי').Count -gt 0 -and @(Find-TfxOssGuide -Query '7 zip')[0].Id -eq '7zip.7zip' -and @(Find-TfxOssGuide -Query 'zzzz').Count -eq 0) 'Open Source Guide: search in Hebrew and English'
$ossDoc = [System.IO.File]::ReadAllText((Join-Path $root 'docs\OPEN_SOURCE.md'))
Assert-True (@($oss | Where-Object { -not $ossDoc.Contains($_.Name) -or -not $ossDoc.Contains($_.He) }).Count -eq 0) 'Open Source Guide: docs\OPEN_SOURCE.md is up to date'
$deadIds = 'NirSoft.CurrPorts', 'hellzerg.optimizer', 'Raphire.Win11Debloat', 'OpenHashTab.OpenHashTab', 'ImageGlass.ImageGlass'
Assert-True (@($appCat | Where-Object { $deadIds -contains $_.WingetId }).Count -eq 0) 'Apps: no package IDs that are missing from winget'
Assert-True (@($script:TfxClosedSourceApps | Where-Object { $appCat.WingetId -notcontains $_ }).Count -eq 0 -and -not (Test-TfxOpenSource 'NirSoft.WhatIsHang') -and (Test-TfxOpenSource 'Git.Git')) 'Apps: closed-source tools are marked'
Assert-True (@($script:TfxRecommendedApps | Where-Object { -not (Test-TfxOpenSource $_) }).Count -eq 0) 'Apps: every recommended pick is open source'

# Motherboard & Driver Auto-Scan / Install
. (Join-Path $root 'modules\drivers.ps1')
Assert-True ((Resolve-BoardVendorName 'ASUSTeK COMPUTER INC.') -eq 'ASUS' -and (Resolve-BoardVendorName 'Micro-Star International Co., Ltd.') -eq 'MSI' -and (Resolve-BoardVendorName 'Gigabyte Technology Co., Ltd.') -eq 'Gigabyte' -and (Resolve-BoardVendorName 'Dell Inc.') -eq 'Dell' -and (Resolve-BoardVendorName 'Default string') -eq '') 'Drivers: motherboard vendor normalization handles OEM strings'
Assert-True ((Get-MotherboardSupportUrl -Vendor 'ASUS' -BoardProduct 'ROG STRIX B550-F') -match '^https://www\.asus\.com/' -and (Get-MotherboardSupportUrl -Vendor 'Dell' -SerialNumber 'ABC1234') -match 'servicetag/ABC1234' -and (Get-MotherboardSupportUrl -Vendor 'Other') -eq 'https://www.catalog.update.microsoft.com/') 'Drivers: motherboard support URLs resolve safely'
Assert-True ((Get-DriverDeviceCategory -DeviceClass 'Display' -DeviceName 'NVIDIA GeForce RTX 3070') -eq 'Display / GPU' -and (Get-DriverDeviceCategory -DeviceClass 'Net' -DeviceName 'Intel(R) Wi-Fi 6 AX200') -eq 'Network / Wi-Fi' -and (Get-DriverDeviceCategory -DeviceClass 'System' -DeviceName 'Intel(R) Management Engine Interface') -eq 'Chipset / System') 'Drivers: PnP device categories map cleanly'
$drvMiss = Get-DriverHealthClassification -DeviceName 'PCI Device' -DeviceClass 'Unknown' -ConfigManagerErrorCode 28
$drvGen = Get-DriverHealthClassification -DeviceName 'Microsoft Basic Display Adapter' -DeviceClass 'Display' -DriverProviderName 'Microsoft' -HardwareId 'PCI\VEN_10DE'
$drvOld = Get-DriverHealthClassification -DeviceName 'NVIDIA GeForce GTX 1060' -DeviceClass 'Display' -DriverProviderName 'NVIDIA' -DriverVersion '27.21.14.5671' -DriverDate ([datetime]'2020-09-01')
$drvOk = Get-DriverHealthClassification -DeviceName 'Realtek Gaming GbE' -DeviceClass 'Net' -DriverProviderName 'Realtek' -DriverVersion '10.68.815.2023' -DriverDate (Get-Date).AddMonths(-6)
Assert-True ($drvMiss.Status -eq 'Missing' -and $drvGen.Status -eq 'Generic' -and $drvOld.Status -eq 'Outdated' -and $drvOk.Status -eq 'OK') 'Drivers: health classification flags missing, generic, outdated and OK drivers'
foreach ($fn in 'Get-MotherboardAndSystemProfile', 'Get-InstalledDriverAudit', 'Get-DriverUpdateCandidates', 'Get-RecommendedVendorSoftware', 'Install-RecommendedVendorSoftware', 'Invoke-DriverHardwareScan', 'Invoke-AutoInstallDrivers') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "Drivers: function exists: $fn"
}
$vGig = @(Get-RecommendedVendorSoftware -OemVendor 'Gigabyte' -CpuVendor 'Intel' -GpuDisplay 'NVIDIA GeForce RTX 4070' -NetDisplay 'Realtek Gaming 2.5GbE' -DiskDisplay 'Samsung SSD 990 PRO' -SkipInstalledCheck)
Assert-True (($vGig.Name -contains 'GIGABYTE Control Center (GCC)') -and ($vGig.Id -contains 'Intel.IntelDriverAndSupportAssistant') -and ($vGig.Id -contains 'XP8CLZL93F5Z4P') -and ($vGig.Id -contains 'XPDDT99J9GKB5C')) 'Drivers: Gigabyte + Intel + NVIDIA + Samsung maps matching vendor software'
$vAsusLap = @(Get-RecommendedVendorSoftware -OemVendor 'ASUS' -CpuVendor 'AMD' -GpuDisplay 'AMD Radeon' -IsLaptop $true -SkipInstalledCheck)
$vAsusDesk = @(Get-RecommendedVendorSoftware -OemVendor 'ASUS' -CpuVendor 'AMD' -GpuDisplay 'AMD Radeon' -BoardProduct 'ROG STRIX B650E-F' -IsLaptop $false -SkipInstalledCheck)
$vDellOem = @(Get-RecommendedVendorSoftware -OemVendor 'Dell' -CpuVendor 'Intel' -GpuDisplay 'Intel(R) UHD Graphics' -DiskDisplay 'NVMe SAMSUNG MZVLQ512HBLU-00BD1' -IsLaptop $true -SkipInstalledCheck)
$vVm = @(Get-RecommendedVendorSoftware -OemVendor 'VirtualMachine' -CpuVendor 'Intel' -GpuDisplay 'Microsoft Basic Display Adapter' -DiskDisplay 'Samsung SSD 980 PRO' -SkipInstalledCheck)
Assert-True (($vAsusLap.Id -contains '9N7R5S6B0ZZH') -and ($vAsusDesk.Id -contains 'Asus.ArmouryCrate') -and ($vAsusDesk.Name -contains 'AMD Software: Adrenalin / Auto-Detect')) 'Drivers: ASUS laptop picks MyASUS while desktop picks Armoury Crate + AMD'
Assert-True ((Test-IsSupportedSamsungRetailSsd 'Samsung SSD 990 PRO 2TB') -and -not (Test-IsSupportedSamsungRetailSsd 'NVMe SAMSUNG MZVLQ512HBLU-00BD1') -and -not (Test-IsSupportedSamsungRetailSsd 'SAMSUNG PM9A1 NVMe 512GB')) 'Drivers: Samsung Magician only matches retail SSDs (skips OEM MZ/PM drives)'
Assert-True (($vDellOem.Id -contains 'Dell.CommandUpdate.Universal') -and ($vDellOem.Id -notcontains 'XPDDT99J9GKB5C') -and ($vDellOem.Id -notcontains 'Intel.IntelDriverAndSupportAssistant') -and $vVm.Count -eq 0) 'Drivers: Dell skips OEM Samsung SSD & Intel DSA bloat; VMs skip vendor apps'
$allVendorCatalog = @(Get-AllVendorSoftwareCatalog -OemVendor 'Gigabyte' -CpuVendor 'Intel' -SkipInstalledCheck)
Assert-True ($allVendorCatalog.Count -ge 13 -and @($allVendorCatalog | Where-Object { $_.IconUrl -notmatch '^https://' -or -not $_.ReasonHe -or -not $_.Reason }).Count -eq 0) 'Drivers: all OEM vendor apps have official https icons and EN/HE descriptions'
$sdioYaml = @"
PackageIdentifier: GlennDelahoy.SnappyDriverInstallerOrigin
PackageVersion: 2.0.10.898
InstallerType: zip
NestedInstallerType: portable
Installers:
- Architecture: x86
  NestedInstallerFiles:
  - RelativeFilePath: SDIO_R898.exe
  InstallerUrl: https://www.glenn.delahoy.com/downloads/sdio/SDIO_2.0.10.898.zip
  InstallerSha256: A1B8A52C453BE538457B9D3B74DEEFC5EDA22943E8B19C62A610E60AC8CEF6B1
- Architecture: x64
  NestedInstallerFiles:
  - RelativeFilePath: SDIO_x64_R898.exe
  InstallerUrl: https://www.glenn.delahoy.com/downloads/sdio/SDIO_2.0.10.898.zip
  InstallerSha256: A1B8A52C453BE538457B9D3B74DEEFC5EDA22943E8B19C62A610E60AC8CEF6B1
"@
$parsedSdio = ConvertFrom-WingetInstallerYaml -YamlText $sdioYaml
$dellYaml = @"
PackageIdentifier: Dell.CommandUpdate.Universal
PackageVersion: 5.7.0
InstallerType: exe
InstallerSwitches:
  Silent: /passthrough /S /V/quiet /V/norestart
Installers:
- Architecture: x64
  InstallerUrl: https://dl.dell.com/test.exe
  InstallerSha256: 98C20D9809D7469A760B42A9A258E8C67A35C6CF46AA6A9C173E29D39A056D89
"@
$parsedDell = ConvertFrom-WingetInstallerYaml -YamlText $dellYaml
Assert-True ($parsedSdio.InstallerType -eq 'zip' -and $parsedSdio.NestedInstallerType -eq 'portable' -and $parsedSdio.RelativeFilePath -eq 'SDIO_x64_R898.exe' -and $parsedDell.SilentSwitch -eq '/passthrough /S /V/quiet /V/norestart' -and $parsedDell.InstallerUrl -eq 'https://dl.dell.com/test.exe') 'Drivers: winget-pkgs YAML parser extracts direct URL, SHA256, silent switch and x64 file'
foreach ($fn in 'Resolve-WingetManifestInstaller', 'Install-FromWingetManifest', 'Install-TechFlexPackageWithBypass', 'Test-BiosUpdatePreFlight') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "Drivers: helper exists: $fn"
}
$preDesk = Test-BiosUpdatePreFlight -IsLaptop:$false
Assert-True ($null -ne $preDesk -and ($preDesk.PSObject.Properties.Name -contains 'OnAC') -and ($preDesk.PSObject.Properties.Name -contains 'SafeForBiosFlash')) 'Drivers: Test-BiosUpdatePreFlight reports AC and BitLocker safety state'
Assert-True (@($proAll | Where-Object { $_.Id -in @('hw-driver-scan', 'hw-driver-autoinstall') }).Count -eq 2) 'Pro: hw-driver-scan and hw-driver-autoinstall registered'
Assert-True (@($tbAll | Where-Object { $_.En -in @('Scan Motherboard & Drivers', 'Auto-Download & Install Drivers') }).Count -eq 2) 'Toolbox: driver scan and auto-install items wired'

# First Setup Wizard (v1.22+ upgrades: winstall picker, debloat/settings options, Office detection & all languages, cleanup on close)
. (Join-Path $root 'modules\firstsetup.ps1')
$allOfficeLangs = @(Get-OfficeLanguagesCatalog)
Assert-True ($allOfficeLangs.Count -ge 100) "Office: catalog exposes all $($allOfficeLangs.Count) C2R languages (>= 100)"
foreach ($lc in 'MatchOS', 'he-il', 'en-us', 'ar-sa', 'ru-ru', 'fr-fr', 'de-de', 'es-es', 'zh-cn', 'ja-jp') {
    Assert-True (@($allOfficeLangs | Where-Object { $_.Code -eq $lc }).Count -eq 1) "Office: language present ($lc)"
}
$offCheck = Test-OfficeInstalled
Assert-True ($null -ne $offCheck -and ($offCheck.PSObject.Properties.Name -contains 'Installed') -and ($offCheck.PSObject.Properties.Name -contains 'Summary')) 'Office: Test-OfficeInstalled returns Installed & Summary'
Assert-True ([bool](Get-Command Invoke-TechFlexOfficeSwitch -ErrorAction SilentlyContinue)) 'Office: Invoke-TechFlexOfficeSwitch helper exists'
Assert-True (((Get-Content -LiteralPath (Join-Path $root 'TechFlex-Toolkit.ps1') -Raw) -match 'BtnOfficeSwitch')) 'Office GUI: Switch Version button wired'
$mainRawForCtrls = Get-Content -LiteralPath (Join-Path $root 'TechFlex-Toolkit.ps1') -Raw
$mXaml = [regex]::Match($mainRawForCtrls, '(?s)\$script:MainWindowXaml = @''\r?\n(.*?)\r?\n''@')
$mListed = [regex]::Match($mainRawForCtrls, '(?s)\$controls = @\{\}.*?foreach \(\$name in @\((.*?)\)\)')
$xNamesSet = @([regex]::Matches($mXaml.Groups[1].Value, 'x:Name="([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$usedCtrlsSet = @([regex]::Matches($mainRawForCtrls, '\$controls\.([A-Za-z0-9_]+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$listedCtrlsSet = @([regex]::Matches($mListed.Groups[1].Value, "'([^']+)'") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
$missingCtrls = @($usedCtrlsSet | Where-Object { $listedCtrlsSet -notcontains $_ })
$badListedCtrls = @($listedCtrlsSet | Where-Object { $xNamesSet -notcontains $_ })
Assert-True ($missingCtrls.Count -eq 0 -and $badListedCtrls.Count -eq 0) "GUI controls map: zero missing ($($missingCtrls -join ',')) and zero stale ($($badListedCtrls -join ','))"
foreach ($fn in 'Get-FirstSetupProfiles', 'Get-FirstSetupSteps', 'Invoke-FirstSetupSettings', 'Invoke-FirstSetupCleanup', 'Export-FirstSetupProfileXml', 'Import-FirstSetupProfileXml', 'Get-FirstSetupBodyXaml', 'New-FirstSetupView', 'Invoke-FirstSetupWizard', 'Show-FirstSetupWizard') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "FirstSetup: function exists: $fn"
}
Assert-True ($mainRawForCtrls -match 'x:Name="PageFirstSetup"' -and $mainRawForCtrls -match 'x:Name="NavBtnFirstSetup"' -and $mainRawForCtrls -match 'x:Name="BtnNetTabMgmt"' -and ($mainRawForCtrls -notmatch 'x:Name="NavBtnRemote"')) 'Main GUI: FirstSetup embedded at NavBtnFirstSetup; IP scanner in Network Tools; NavBtnRemote removed'
Assert-True (@(Get-WinstallPopularApps | Where-Object { $_.IconUrl -and $_.Category }).Count -ge 45) 'winstall: popular catalog exposes official IconUrl and Category'
$xmlPresetPath = Join-Path $env:TEMP ('TechFlex-Preset-' + [guid]::NewGuid().ToString('N').Substring(0,6) + '.xml')
$presetIn = [PSCustomObject]@{
    Profile = 'gaming'; Steps = @('restore', 'apps', 'office', 'settings')
    AppIds = @('Google.Chrome', 'Valve.Steam', 'Discord.Discord')
    DebloatOptions = @{ RemoveBloatApps = $true; DisableBingAndAds = $false; DisableTelemetry = $true; DisableCopilotAndAi = $true }
    SettingsOptions = @{ ShowFileExt = $true; NumLockOn = $true; DisableStartAds = $true; ClassicContextMenu = $true; HighPerfPower = $true; GamingTweaks = $true }
    OfficeConfig = @{ VersionId = '2024'; ProductId = 'ProPlus2024Volume'; Channel = 'PerpetualVL2024'; Architecture = '64'; Languages = @('he-il', 'fr-fr'); ExcludedAppIds = @('Access', 'Teams'); ProductKey = 'TEST-KEY'; SwitchExisting = $true; SilentInstall = $true }
    CleanupTempFiles = $true; CleanupOnlineInstallRoot = $true
}
Export-FirstSetupProfileXml -Config $presetIn -Path $xmlPresetPath | Out-Null
$presetOut = Import-FirstSetupProfileXml -Path $xmlPresetPath
Assert-True ($presetOut.Profile -eq 'gaming' -and ($presetOut.AppIds -contains 'Discord.Discord') -and $presetOut.DebloatOptions.DisableTelemetry -and $presetOut.SettingsOptions.ClassicContextMenu -and $presetOut.OfficeConfig.Languages -contains 'fr-fr' -and $presetOut.OfficeConfig.ExcludedAppIds -contains 'Teams' -and $presetOut.OfficeConfig.SwitchExisting -and $presetOut.CleanupOnlineInstallRoot) 'FirstSetup XML: export/import round-trip preserves all selections'
Remove-Item -LiteralPath $xmlPresetPath -Force -ErrorAction SilentlyContinue
Assert-True (@(Get-FirstSetupSteps | Where-Object { $_.Id -eq 'office' }).Count -eq 1) 'FirstSetup: office step registered'
$tmpCleanDir = Join-Path $env:TEMP ('TechFlex-SmokeClean-' + [guid]::NewGuid().ToString('N').Substring(0,6))
New-Item -ItemType Directory -Path $tmpCleanDir -Force | Out-Null
$cleanRes = Invoke-FirstSetupCleanup -AppRoot $root -IncludeOnlineInstallRoot -ExtraTempPaths @($tmpCleanDir)
Assert-True (-not (Test-Path -LiteralPath $tmpCleanDir)) 'FirstSetup cleanup: removes TechFlex temp folders'
Assert-True (-not $cleanRes.ScheduledInstallRootRemoval -and $cleanRes.RefusedReason -match 'Git') 'FirstSetup cleanup: refuses deleting local git repo'
$fakeRunRoot = Join-Path $env:TEMP ('TechFlex-Run-smoke' + [guid]::NewGuid().ToString('N').Substring(0,6))
New-Item -ItemType Directory -Path $fakeRunRoot -Force | Out-Null
$rtSafety = Test-SafeTechFlexOnlineRoot -AppRoot $fakeRunRoot
Assert-True ($rtSafety.Safe -and $rtSafety.Path -eq $fakeRunRoot) 'FirstSetup cleanup: allows ephemeral Temp runtime folder cleanup'
Remove-Item -LiteralPath $fakeRunRoot -Force -ErrorAction SilentlyContinue
Assert-True (((Get-Content -LiteralPath (Join-Path $root 'run.ps1') -Raw) -match 'TECHFLEX_ONLINE_EPHEMERAL')) 'run.ps1: marks ephemeral online launch for exit cleanup'

# PC Snapshot XML Engine (v1.24.0: scan, safety guardrails, XML round-trip, dry-run & logging)
. (Join-Path $root 'modules\snapshot.ps1')
foreach ($fn in 'Get-PcSnapshotOsContext', 'Test-PcSnapshotRegistrySafety', 'Test-PcSnapshotFeatureSafety', 'Get-PcSnapshotRegistryCatalog', 'Export-PcSnapshotScan', 'Save-PcSnapshotXml', 'Import-PcSnapshotXml', 'Invoke-PcSnapshotAudit', 'Invoke-PcSnapshotApply', 'Show-PcSnapshotExportDialog', 'Show-PcSnapshotImportDialog') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "Snapshot: function exists: $fn"
}
Assert-True ((Test-PcSnapshotRegistrySafety -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'HideFileExt' -Type 'DWord' -Value '0').Allowed) 'Snapshot safety: allows safe Explorer preference'
Assert-True (-not (Test-PcSnapshotRegistrySafety -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip' -Name 'Start' -Type 'DWord' -Value '2').Allowed) 'Snapshot safety: blocks Services/driver registry hive'
Assert-True (-not (Test-PcSnapshotRegistrySafety -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'EnableLUA' -Type 'DWord' -Value '0').Allowed) 'Snapshot safety: blocks UAC/Policies\System key'
Assert-True (-not (Test-PcSnapshotRegistrySafety -Path 'HKLM:\SECURITY\Policy' -Name 'Secret' -Type 'String' -Value 'x').Allowed) 'Snapshot safety: blocks SECURITY hive'
$win10Ctx = [PSCustomObject]@{ ComputerName='T'; UserName='U'; OsName='Windows 10 Pro'; OsBuild=19045; OsEdition='Professional'; IsHome=$false; IsAdmin=$true; Architecture='64-bit' }
$homeCtx  = [PSCustomObject]@{ ComputerName='H'; UserName='U'; OsName='Windows 11 Home'; OsBuild=26100; OsEdition='Core'; IsHome=$true; IsAdmin=$true; Architecture='64-bit' }
Assert-True (-not (Test-PcSnapshotRegistrySafety -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'TaskbarAl' -Type 'DWord' -Value '0' -MinBuild 22000 -TargetOsContext $win10Ctx).Allowed) 'Snapshot safety: blocks Win11-only key on Win10 target'
Assert-True (-not (Test-PcSnapshotFeatureSafety -FeatureName 'SMB1Protocol' -TargetOsContext $win10Ctx).Allowed) 'Snapshot safety: blocks legacy SMB1Protocol feature'
Assert-True (-not (Test-PcSnapshotFeatureSafety -FeatureName 'Microsoft-Hyper-V-All' -TargetOsContext $homeCtx).Allowed) 'Snapshot safety: blocks Hyper-V on Windows Home edition'

$snapMock = [PSCustomObject]@{
    SchemaVersion = '1.0'; CapturedAt = '2026-12-30T18:00:00'
    SourceMeta = [PSCustomObject]@{ ComputerName='OLD-PC'; UserName='Dor'; OsName='Windows 11 Pro'; OsBuild=26100; OsEdition='Professional'; Architecture='64-bit' }
    OfficeSummary = 'ProPlus2024Volume'; Warnings = @('Warning test')
    Personalization = [PSCustomObject]@{ WallpaperPath=''; WallpaperStyle='10'; TileWallpaper='0'; WallpaperExt=''; AccentColor=''; WallpaperBase64='' }
    Regional = [PSCustomObject]@{ TimeZoneId='Israel Standard Time'; PowerPlanName='Balanced'; PowerPlanGuid='381b4222-f694-41f0-9685-ff5bb260df2e'; InputLanguages=@('he-IL','en-US') }
    Features = @(
        [PSCustomObject]@{ Name='TelnetClient'; Tier='Safe'; Caption='Telnet' },
        [PSCustomObject]@{ Name='SMB1Protocol'; Tier='UnsafeSkip'; Caption='SMBv1' },
        [PSCustomObject]@{ Name='Microsoft-Hyper-V-All'; Tier='WarnReview'; Caption='Hyper-V' }
    )
    RegistryEntries = @(
        [PSCustomObject]@{ Id='exp-hide-ext'; Category='Explorer'; Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='HideFileExt'; Type='DWord'; Value='0'; DefaultValue='1'; IsModified=$true; MinBuild=0; RequiresAdmin=$false; Tier='Safe'; LabelEn='Show extensions'; LabelHe='הצג סיומות' },
        [PSCustomObject]@{ Id='bad-drv'; Category='Bad'; Path='HKLM:\SYSTEM\CurrentControlSet\Services\BadSvc'; Name='Start'; Type='DWord'; Value='2'; DefaultValue='3'; IsModified=$true; MinBuild=0; RequiresAdmin=$true; Tier='Safe'; LabelEn='Bad svc'; LabelHe='רע' }
    )
    Applications = @([PSCustomObject]@{ Id='Google.Chrome'; Source='winget'; Version='' })
    WifiProfiles = @(); SkippedItems = @()
}
$snapXmlPath = Join-Path $env:TEMP ('TechFlex-Snap-' + [guid]::NewGuid().ToString('N').Substring(0,6) + '.xml')
Save-PcSnapshotXml -Snapshot $snapMock -Path $snapXmlPath | Out-Null
$snapIn = Import-PcSnapshotXml -Path $snapXmlPath
Assert-True ($snapIn.SourceMeta.ComputerName -eq 'OLD-PC' -and ($snapIn.Regional.InputLanguages -contains 'he-IL') -and ($snapIn.Applications.Id -contains 'Google.Chrome')) 'Snapshot XML: save and import round-trip preserves structure'
$auditRes = Invoke-PcSnapshotAudit -Snapshot $snapIn -TargetOsContext $homeCtx -TargetFeaturesMap @{ 'TelnetClient' = 2 }
Assert-True (@($auditRes.BlockedItems | Where-Object { $_.Item -match 'BadSvc' }).Count -eq 1 -and @($auditRes.BlockedItems | Where-Object { $_.Item -eq 'SMB1Protocol' }).Count -eq 1 -and @($auditRes.BlockedItems | Where-Object { $_.Item -eq 'Microsoft-Hyper-V-All' }).Count -eq 1) 'Snapshot audit: blocks tampered driver key, SMBv1, and Hyper-V on Home'
$dryRes = Invoke-PcSnapshotApply -Snapshot $snapIn -Audit $auditRes -DryRun:$true
Assert-True ($dryRes.Skipped -ge 3 -and (Test-Path -LiteralPath $dryRes.LogFilePath) -and ((Get-Content -LiteralPath $dryRes.LogFilePath -Raw) -match 'BLOCKED-SKIP')) 'Snapshot apply dry-run: skips unsafe items and writes structured log'
Remove-Item -LiteralPath $snapXmlPath, $dryRes.LogFilePath -Force -ErrorAction SilentlyContinue

# Disk & Partition Pro Manager (v1.25.0: SMART map, safety guardrails, write-protect & UEFI_NTFS fix)
. (Join-Path $root 'modules\diskmgr.ps1')
foreach ($fn in 'Get-TechFlexFreeDriveLetters', 'Get-TechFlexDiskInventory', 'Test-TechFlexPartitionSafety', 'Get-TechFlexPartitionResizeBounds', 'New-TechFlexPartition', 'Resize-TechFlexPartitionPro', 'Remove-TechFlexPartitionPro', 'Format-TechFlexVolumePro', 'Set-TechFlexDriveLetter', 'Set-TechFlexVolumeLabel', 'Initialize-TechFlexDiskPro', 'Set-TechFlexDiskState', 'Invoke-TechFlexMbrToGpt', 'Invoke-TechFlexDriveMaintenance', 'Get-TechFlexDriveSpaceAnalysis', 'Get-TechFlexUsbWriteProtectStatus', 'Invoke-TechFlexWriteProtectFix', 'New-TechFlexDiskManagerView') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "DiskMgr: function exists: $fn"
}
Assert-True ($mainRawForCtrls -match 'x:Name="PageDisks"' -and $mainRawForCtrls -match 'x:Name="NavBtnDisks"') 'Main GUI: PageDisks and NavBtnDisks wired'
$invLive = @(Get-TechFlexDiskInventory)
Assert-True ($invLive.Count -ge 1 -and $invLive[0].SizeGB -gt 0) "DiskMgr: Get-TechFlexDiskInventory enumerates live disks ($($invLive.Count))"
$mockRawDisk = [PSCustomObject]@{ DiskNumber = 2; PartitionStyle = 'RAW'; IsOffline = $false; IsReadOnly = $false }
$mockGptDisk = [PSCustomObject]@{ DiskNumber = 0; PartitionStyle = 'GPT'; IsOffline = $false; IsReadOnly = $false }
$mockMbrDisk = [PSCustomObject]@{ DiskNumber = 1; PartitionStyle = 'MBR'; IsOffline = $false; IsReadOnly = $false }
$mockBootSeg = [PSCustomObject]@{ Kind = 'Partition'; PartitionNumber = 3; DriveLetter = 'C'; Role = 'WindowsOS'; IsProtectedOS = $true; IsBoot = $true; IsSystem = $false; ProtectReasonEn = 'OS'; ProtectReasonHe = 'OS' }
$mockDataSeg = [PSCustomObject]@{ Kind = 'Partition'; PartitionNumber = 1; DriveLetter = 'D'; Role = 'Data'; IsProtectedOS = $false; IsBoot = $false; IsSystem = $false; ProtectReasonEn = ''; ProtectReasonHe = '' }
$mockUnalloc = [PSCustomObject]@{ Kind = 'Unallocated'; PartitionNumber = 0; DriveLetter = ''; Role = 'Unallocated'; IsProtectedOS = $false; IsBoot = $false; IsSystem = $false }
Assert-True (-not (Test-TechFlexPartitionSafety -Action 'Delete' -Disk $mockGptDisk -Segment $mockBootSeg -IsAdmin:$true).Allowed) 'DiskMgr safety: blocks deleting Windows OS Boot partition'
Assert-True (-not (Test-TechFlexPartitionSafety -Action 'Format' -Disk $mockGptDisk -Segment $mockBootSeg -IsAdmin:$true).Allowed) 'DiskMgr safety: blocks formatting Windows OS Boot partition'
Assert-True (-not (Test-TechFlexPartitionSafety -Action 'ChangeLetter' -Disk $mockGptDisk -Segment $mockBootSeg -IsAdmin:$true).Allowed) 'DiskMgr safety: blocks changing active OS drive letter'
Assert-True ((Test-TechFlexPartitionSafety -Action 'Delete' -Disk $mockGptDisk -Segment $mockDataSeg -IsAdmin:$true).Severity -eq 'Danger') 'DiskMgr safety: marks data partition delete as Danger'
Assert-True ((Test-TechFlexPartitionSafety -Action 'Create' -Disk $mockGptDisk -Segment $mockUnalloc -IsAdmin:$true).Allowed) 'DiskMgr safety: allows creating partition in unallocated gap'
Assert-True ((Test-TechFlexPartitionSafety -Action 'Initialize' -Disk $mockRawDisk -IsAdmin:$true).Allowed -and -not (Test-TechFlexPartitionSafety -Action 'Initialize' -Disk $mockGptDisk -IsAdmin:$true).Allowed) 'DiskMgr safety: allows Initialize only on RAW disks'
Assert-True ((Test-TechFlexPartitionSafety -Action 'MbrToGpt' -Disk $mockMbrDisk -IsAdmin:$true).Allowed -and -not (Test-TechFlexPartitionSafety -Action 'MbrToGpt' -Disk $mockGptDisk -IsAdmin:$true).Allowed) 'DiskMgr safety: allows MBR->GPT only on MBR disks'
$wpStat = Get-TechFlexUsbWriteProtectStatus
Assert-True ($null -ne $wpStat -and ($wpStat.PSObject.Properties.Name -contains 'RegistryWriteProtect') -and ($wpStat.PSObject.Properties.Name -contains 'IsRufusUefiNtfs')) 'DiskMgr: Get-TechFlexUsbWriteProtectStatus reports policy & Rufus UEFI_NTFS flags'
Assert-True ([bool](Get-Command Get-TechFlexBuiltInDiskToolsCatalog -ErrorAction SilentlyContinue) -and [bool](Get-Command Invoke-TechFlexBuiltInDiskTool -ErrorAction SilentlyContinue)) 'DiskMgr: built-in zero-software disk tools helpers exist'
$builtInTools = @(Get-TechFlexBuiltInDiskToolsCatalog)
Assert-True ($builtInTools.Count -ge 18 -and (@($builtInTools | Where-Object { $_.Id -eq 'dirty-query' }).Count -eq 1) -and (@($builtInTools | Where-Object { $_.Id -eq 'trim-status' }).Count -eq 1) -and (@($builtInTools | Where-Object { $_.Id -eq 'diskpart-dump' }).Count -eq 1)) "DiskMgr: built-in tools catalog exposes $($builtInTools.Count) native Windows commands & consoles"
Assert-True ((@($builtInTools | Where-Object { $_.ExplainEn -and $_.ExplainHe }).Count) -eq $builtInTools.Count) 'DiskMgr: every built-in disk tool has plain-language EN & HE explanations'
$expLogs = [System.Collections.Generic.List[string]]::new()
$null = Invoke-TechFlexBuiltInDiskTool -Id 'trim-status' -Hebrew:$true -LogCallback { param($m,$l) [void]$expLogs.Add($m) }
Assert-True ((($expLogs -join "`n") -match 'הסבר למשתמש:') -and (($expLogs -join "`n") -match 'משמעות התוצאה:')) 'DiskMgr: Invoke-TechFlexBuiltInDiskTool prints plain-language before & after explanations'

# Office Project/Visio/Addons-only XML + Direct Microsoft Store (rg-adguard) tests
$officeProjVisXml = New-TechFlexOfficeXml -VersionId '2024' -ProductId '' -Channel 'PerpetualVL2024' -Architecture '64' -Languages @('he-il') -ProjectProductId 'ProjectPro2024Volume' -VisioProductId 'VisioPro2024Volume' -IncludeProofingTools $true -SilentInstall $true
Assert-True ($officeProjVisXml -match 'ProjectPro2024Volume' -and $officeProjVisXml -match 'VisioPro2024Volume' -and $officeProjVisXml -match 'ProofingTools' -and $officeProjVisXml -match 'Display Level="None"') 'Office XML: standalone Project + Visio + ProofingTools + Silent works cleanly'

. (Join-Path $root 'modules\rgstore.ps1')
$rgUrl = Resolve-MsStoreProductInput 'https://apps.microsoft.com/detail/9NKSQGP7F2NH?hl=he-il'
$rgId  = Resolve-MsStoreProductInput '9nksqgp7f2nh'
$rgPfn = Resolve-MsStoreProductInput '5319275A.WhatsAppDesktop_cv1g1gvanyjgm'
Assert-True ($rgUrl.Type -eq 'url' -and $rgId.Type -eq 'ProductId' -and $rgId.Value -eq '9NKSQGP7F2NH' -and $rgPfn.Type -eq 'PackageFamilyName') 'RgStore: Resolve-MsStoreProductInput detects URL, ProductId, and PackageFamilyName'
$mockRgHtml = @'
<table>
<tr><td><a href="http://dl.example.com/pkg1?a=1&amp;b=2">Foo_1.0.0.0_neutral.BlockMap</a></td><td>1970-01-01</td><td>aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa</td><td>100 KB</td></tr>
<tr><td><a href="http://dl.example.com/vclibs">Microsoft.VCLibs.140.00_14.0.33519.0_x64__8wekyb3d8bbwe.appx</a></td><td>2026-12-30</td><td>bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb</td><td>800 KB</td></tr>
<tr><td><a href="http://dl.example.com/main?x=1&amp;y=2">WhatsApp_2.26.0.0_neutral_~_cv1g1gvanyjgm.msixbundle</a></td><td>2026-12-30</td><td>cccccccccccccccccccccccccccccccccccccccc</td><td>200 MB</td></tr>
</table>
'@
$parsedRg = @(ConvertFrom-RgAdguardHtml -Html $mockRgHtml)
Assert-True ($parsedRg.Count -eq 3 -and $parsedRg[2].IsRecommended -and $parsedRg[2].Selected -and $parsedRg[1].Selected -and -not $parsedRg[0].Selected -and $parsedRg[2].DownloadUrl -eq 'http://dl.example.com/main?x=1&y=2') 'RgStore: ConvertFrom-RgAdguardHtml HTML-decodes URLs and pre-selects recommended bundle + matching dependency'
Assert-True ($mainRawForCtrls -match 'x:Name="ImgRgRecIcon"' -and $mainRawForCtrls -match 'x:Name="ImgRgQuickWA"' -and $mainRawForCtrls -match 'x:Name="LstRgCatalog"' -and $mainRawForCtrls -match 'Binding RowIconId') 'RgStore: official app icons, Store catalog browser & row glyphs wired in WsRgStoreView'
Assert-True ([bool](Get-Command Get-MsStoreAppMetadata -ErrorAction SilentlyContinue) -and [bool](Get-Command Search-MsStoreCatalog -ErrorAction SilentlyContinue)) 'RgStore: Get-MsStoreAppMetadata & Search-MsStoreCatalog functions exist'
Assert-True ($mainRawForCtrls -match 'x:Name="TileOfficeOneDrive"' -and $mainRawForCtrls -match 'x:Name="TileOfficeLync"') 'Office: OneDrive & Skype for Business (Lync) tiles wired in PageOffice'
$wgMismatch = Resolve-WinGetExitCode -ExitCode (-1978335090)
$wgUpToDate = Resolve-WinGetExitCode -ExitCode (-1978335189)
Assert-True ($wgMismatch.Hex -eq '0x8A15008E' -and -not $wgMismatch.TreatAsOk -and $wgMismatch.MessageHe -match 'מתקין' -and $wgUpToDate.TreatAsOk) 'WinGet: Resolve-WinGetExitCode translates -1978335090 (tech mismatch) and -1978335189 (up to date)'
. (Join-Path $root 'modules\backup.ps1')
foreach ($fn in 'Get-TechFlexRestorePoints', 'Open-TechFlexSystemRestore', 'Show-TechFlexRestoreManagerDialog') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "Backup/Restore: function exists: $fn"
}
Assert-True ($mainRawForCtrls -match 'x:Name="ChkSysAutoRestore"' -and $mainRawForCtrls -match 'x:Name="BtnBkpManageRestore"' -and $mainRawForCtrls -match 'x:Name="BtnDrvRstrui"') 'Main GUI: System Restore safety emphasis wired across SysTools, Backup, Drivers'
$rpSnap = Get-TechFlexRestorePoints
Assert-True ($null -ne $rpSnap -and ($rpSnap.PSObject.Properties.Name -contains 'ProtectionEnabled') -and ($rpSnap.PSObject.Properties.Name -contains 'Points')) 'Backup/Restore: Get-TechFlexRestorePoints returns status and points array'
Assert-True ($mainRawForCtrls -match 'x:Name="ChkDrvBackupFirst"') 'Drivers: ChkDrvBackupFirst automatic backup option wired'

# Hardware Dashboard (v1.29.0: status thresholds, graceful non-admin degradation, live snapshot + UI)
. (Join-Path $root 'modules\bench.ps1')
. (Join-Path $root 'modules\hwmonitor.ps1')
foreach ($fn in 'Get-HardwareDashboardStatusColor', 'Get-HardwareStatusHex', 'Get-HardwareDashboardStaticSnapshot', 'Get-HardwareDashboardLiveMetrics', 'New-TechFlexHardwareDashboardView') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "HwDash: function exists: $fn"
}
Assert-True ($mainRawForCtrls -match 'x:Name="NavBtnHwDash"' -and $mainRawForCtrls -match 'x:Name="PageHwDash"') 'Main GUI: NavBtnHwDash and PageHwDash wired'
Assert-True ((Get-HardwareDashboardStatusColor -Component 'CPU' -LoadPct 45 -TempC 55) -eq 'Healthy') 'HwDash thresholds: healthy CPU returns Healthy'
Assert-True ((Get-HardwareDashboardStatusColor -Component 'Memory' -UsedPct 87) -eq 'Warning') 'HwDash thresholds: RAM >85% returns Warning'
Assert-True ((Get-HardwareDashboardStatusColor -Component 'Disk' -HealthText 'Unhealthy' -FreePct 50) -eq 'Problem') 'HwDash thresholds: SMART Unhealthy returns Problem'
Assert-True ((Get-HardwareDashboardStatusColor -Component 'Disk' -HealthText 'Healthy' -FreePct 8) -eq 'Problem') 'HwDash thresholds: disk <10% free returns Problem'
Assert-True ((Get-HardwareDashboardStatusColor -Component 'Disk' -HealthText 'Healthy' -TempC 53 -FreePct 50) -eq 'Warning') 'HwDash thresholds: disk >=50C temp returns Warning'
Assert-True ((Get-HardwareDashboardStatusColor -Component 'Battery' -HasBattery:$false) -eq 'Unavailable') 'HwDash thresholds: desktop without battery returns Unavailable'
$hwStatic = Get-HardwareDashboardStaticSnapshot
$hwLive = Get-HardwareDashboardLiveMetrics -StaticInfo $hwStatic
Assert-True ($null -ne $hwStatic -and $hwStatic.CpuModel -and $null -ne $hwLive -and $hwLive.Timestamp) 'HwDash: static snapshot and live metrics collect cleanly without crashing'

# TechFlex Bench (Cinebench-style 3D Raytracer, Stress & Memory Suite)
foreach ($fn in 'Get-TechFlexBenchReferenceScores', 'Invoke-TechFlexBenchQuickSample', 'New-TechFlexBenchView') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "Bench: function exists: $fn"
}
$benchRefs = @(Get-TechFlexBenchReferenceScores -Mode 'Multi')
Assert-True ($benchRefs.Count -ge 5 -and ($benchRefs | Where-Object { $_.Score -gt 10000 }).Count -ge 3) 'Bench: Get-TechFlexBenchReferenceScores returns CPU reference leaderboard'
$benchSample = Invoke-TechFlexBenchQuickSample -ImgW 96 -ImgH 64 -TileSize 32 -Samples 2 -MaxDegree 2
Assert-True ($benchSample.TileCount -eq 6 -and $benchSample.Score -gt 0) 'Bench: Invoke-TechFlexBenchQuickSample renders all 6 raytraced tiles cleanly'

# Rufus Engine & UEFI:NTFS Integration (v1.29.0)
. (Join-Path $root 'modules\iso.ps1')
foreach ($fn in 'Test-RufusAkeoSignature', 'Get-RufusEngineExe', 'Get-RufusUefiNtfsImage', 'Start-RufusPreconfiguredGui', 'Write-IsoToUsb') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "ISO/Rufus: function exists: $fn"
}
Assert-True ($mainRawForCtrls -match 'x:Name="CmbIsoEngine"' -and $mainRawForCtrls -match 'x:Name="CmbIsoPartScheme"' -and $mainRawForCtrls -match 'x:Name="CmbIsoFileSys"' -and $mainRawForCtrls -match 'x:Name="BtnIsoOpenRufus"' -and $mainRawForCtrls -match 'x:Name="ChkIsoDisableBitLocker"') 'Main GUI: Rufus engine UI controls wired in PageIso'
$unattendTest = New-TechFlexAutounattendXml -BypassWin11 $true -SkipOobe $true -DisableBitLocker $true
Assert-True ($unattendTest -match 'BypassTPMCheck' -and $unattendTest -match 'BypassNRO' -and $unattendTest -match 'PreventDeviceEncryption') 'ISO/Rufus: autounattend.xml injects BypassTPM, BypassNRO & PreventDeviceEncryption'
$rufusLocalCheck = Get-RufusEngineExe -AllowDownload $false
if ($rufusLocalCheck) {
    Assert-True ($rufusLocalCheck.SignedBy -match 'Akeo Consulting') 'ISO/Rufus: local Rufus executable passed Akeo Consulting Authenticode signature check'
}

# In-App Browser (modules/browser.ps1)
. (Join-Path $root 'modules\browser.ps1')
foreach ($fn in 'Get-TechFlexBrowserBookmarks', 'Resolve-TechFlexBrowserUrl', 'Initialize-TechFlexWebView2', 'New-TechFlexBrowserView') {
    Assert-True ([bool](Get-Command $fn -ErrorAction SilentlyContinue)) "Browser: function exists: $fn"
}
Assert-True ($mainRawForCtrls -match 'x:Name="NavBtnBrowser"' -and $mainRawForCtrls -match 'x:Name="PageBrowser"' -and $mainRawForCtrls -match 'x:Name="ConsoleHost"') 'Main GUI: NavBtnBrowser, PageBrowser and fullscreen ConsoleHost toggle wired'
$bms = @(Get-TechFlexBrowserBookmarks)
Assert-True ($bms.Count -ge 6 -and ($bms | Where-Object { $_.Id -eq 'Guide' }).Url -match '#menu-guide') 'Browser: Technician bookmarks include interactive Menu Guide'
Assert-True ((Resolve-TechFlexBrowserUrl '192.168.1.1') -eq 'http://192.168.1.1') 'Browser: Resolve-TechFlexBrowserUrl prepends http:// for LAN IP'
Assert-True ((Resolve-TechFlexBrowserUrl 'rufus.ie') -eq 'https://rufus.ie') 'Browser: Resolve-TechFlexBrowserUrl prepends https:// for domains'
Assert-True ((Resolve-TechFlexBrowserUrl 'techflex nvidia') -match '^https://www\.google\.com/search\?q=') 'Browser: Resolve-TechFlexBrowserUrl searches free text on Google'
try {
    $bvTest = New-TechFlexBrowserView -Hebrew:$true
    Assert-True ($null -ne $bvTest -and $null -ne $bvTest.RootElement -and $null -ne $bvTest.OpenUrl) 'Browser: New-TechFlexBrowserView instantiates WPF control cleanly'
    & $bvTest.Cleanup
} catch {
    Assert-True $false "Browser: New-TechFlexBrowserView failed: $($_.Exception.Message)"
}

if ($failures -gt 0) {
    throw "$failures smoke test(s) failed."
}
Write-Host "ALL SMOKE TESTS PASSED!" -ForegroundColor Cyan

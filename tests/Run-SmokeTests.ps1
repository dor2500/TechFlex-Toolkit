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

$cmds = @(Get-TechFlexCommandCatalog)
Assert-True ($cmds.Count -ge 70) "Get-TechFlexCommandCatalog contains $($cmds.Count) commands (>= 70)"

if ($failures -gt 0) {
    throw "$failures smoke test(s) failed."
}
Write-Host "ALL SMOKE TESTS PASSED!" -ForegroundColor Cyan

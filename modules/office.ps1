# office.ps1
# TechFlex wrapper around dor2500/office-installer (modules/office/*.ps1).

$script:OfficeCoreDir = Join-Path $PSScriptRoot 'office'
. (Join-Path $script:OfficeCoreDir 'OfficeCatalog.ps1')
. (Join-Path $script:OfficeCoreDir 'ConfigGenerator.ps1')
. (Join-Path $script:OfficeCoreDir 'DeploymentEngine.ps1')

function Test-OfficeInstalled {
    [CmdletBinding()]
    param()
    $products = [System.Collections.Generic.List[string]]::new()
    try {
        $c2r = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
        if ($c2r -and $c2r.ProductReleaseIds) {
            foreach ($id in ("$($c2r.ProductReleaseIds)" -split ',')) {
                $t = $id.Trim()
                if ($t) { $products.Add($t) }
            }
        }
    }
    catch { }

    if ($products.Count -eq 0) {
        try {
            $uninst = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')
            foreach ($rp in $uninst) {
                Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue |
                    Where-Object { $_.DisplayName -match '^Microsoft (Office|365)' -and $_.DisplayName -notmatch 'Update|Language Pack|Proofing|MUI|Viewer|Connector|Access Database Engine' } |
                    ForEach-Object { $products.Add([string]$_.DisplayName) }
            }
        }
        catch { }
    }

    if ($products.Count -eq 0) {
        foreach ($exe in @(
            (Join-Path ${env:ProgramFiles} 'Microsoft Office\root\Office16\WINWORD.EXE'),
            (Join-Path ${env:ProgramFiles(x86)} 'Microsoft Office\root\Office16\WINWORD.EXE'),
            (Join-Path ${env:ProgramFiles} 'Microsoft Office\Office16\WINWORD.EXE'),
            (Join-Path ${env:ProgramFiles} 'Microsoft Office\Office15\WINWORD.EXE')
        )) {
            if ($exe -and (Test-Path -LiteralPath $exe)) { $products.Add('Microsoft Office (Desktop)'); break }
        }
    }

    $uniq = @($products | Select-Object -Unique)
    return [PSCustomObject]@{
        Installed = ($uniq.Count -gt 0)
        Products  = $uniq
        Summary   = if ($uniq.Count -gt 0) { $uniq -join ', ' } else { '' }
    }
}

function Get-TechFlexOfficeVersions {
    # Expose 2013, 2016, 2019, 2021, 2024, and Microsoft 365
    return @(Get-OfficeVersionsCatalog | Where-Object { $_.Id -in @('M365', '2024', '2021', '2019', '2016', '2013') })
}

function New-TechFlexOfficeXml {
    param(
        [Parameter(Mandatory)][string]$VersionId,
        [AllowEmptyString()][string]$ProductId = '',
        [Parameter(Mandatory)][string]$Channel,
        [string]$Architecture = '64',
        [string[]]$Languages = @('he-il'),
        [string[]]$ExcludedAppIds = @(),
        [string]$VisioProductId = '',
        [string]$ProjectProductId = '',
        [bool]$IncludeProofingTools = $false,
        [string]$SourcePath = '',
        [string]$ProductKey = '',
        [bool]$SilentInstall = $false,
        [bool]$RemoveMsi = $true,
        [bool]$EnableUpdates = $true
    )

    $engine = if ($VersionId -eq '2013') { 'ODT2013' } else { 'ODT' }
    $xml = New-OfficeConfigurationXml `
        -Engine $engine `
        -ProductId $ProductId `
        -Architecture $Architecture `
        -Channel $Channel `
        -Languages $Languages `
        -ExcludedAppIds $ExcludedAppIds `
        -VisioProductId $VisioProductId `
        -ProjectProductId $ProjectProductId `
        -IncludeProofingTools $IncludeProofingTools `
        -AcceptEula $true `
        -SilentInstall $SilentInstall `
        -RemoveMsi $RemoveMsi `
        -EnableUpdates $EnableUpdates `
        -ProductKey $ProductKey `
        -SourcePath $SourcePath

    if (-not [string]::IsNullOrWhiteSpace($ProductKey)) {
        $xml = $xml -replace 'Name="AUTOACTIVATE" Value="0"', 'Name="AUTOACTIVATE" Value="1"'
    }
    return $xml
}

function Invoke-TechFlexOfficeScrub {
    param(
        [Parameter(Mandatory)][string]$WorkDir,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log 'Preparing Office Click-to-Run removal configuration...' 'INFO'
    if (-not (Test-Path -LiteralPath $WorkDir)) {
        New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
    }

    $removeXml = @"
<Configuration>
  <Remove All="TRUE" />
  <Display Level="None" AcceptEULA="TRUE" />
  <Property Name="FORCEAPPSHUTDOWN" Value="TRUE" />
</Configuration>
"@

    # Not "& $log" here: Install-OfficeDeploymentTool has its own $log, and PowerShell's dynamic
    # scoping would make the callback call that one -> endless recursion (call depth overflow).
    $scrubOuterLog = $LogCallback
    $setupExe = Install-OfficeDeploymentTool -WorkDir $WorkDir -Engine 'ODT' -LogCallback {
        param($m)
        if ($scrubOuterLog) { & $scrubOuterLog $m 'INFO' }
    }

    $removePath = Join-Path $WorkDir 'remove-office.xml'
    [System.IO.File]::WriteAllText($removePath, $removeXml, [System.Text.UTF8Encoding]::new($false))
    & $log "Running: `"$setupExe`" /configure `"$removePath`"" 'INFO'

    $proc = Start-Process -FilePath $setupExe -ArgumentList "/configure `"$removePath`"" -PassThru
    $ticks = 0
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds 2
        $ticks += 2
        & $log "  Office removal in progress... (${ticks}s elapsed)" 'INFO'
    }
    $proc.WaitForExit()
    if ($proc.ExitCode -eq 0) {
        & $log 'Existing Microsoft Office installation(s) removed cleanly.' 'OK'
        return 0
    }
    elseif ($proc.ExitCode -eq 3010) {
        & $log 'Office removed. A system restart is recommended.' 'WARN'
        return 3010
    }
    else {
        & $log "Office removal exited with code $($proc.ExitCode)." 'WARN'
        return $proc.ExitCode
    }
}

function Invoke-OfficeRepair {
    param(
        [ValidateSet('QuickRepair', 'FullRepair')][string]$RepairType = 'QuickRepair',
        [scriptblock]$LogCallback
    )
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    $c2r = Join-Path $env:CommonProgramFiles 'microsoft shared\ClickToRun\OfficeClickToRun.exe'
    if (-not (Test-Path -LiteralPath $c2r)) {
        & $log 'Office ClickToRun executable not found on this PC.' 'WARN'
        return -1
    }
    $plat = if ([Environment]::Is64BitOperatingSystem) { 'x64' } else { 'x86' }
    & $log "Starting Microsoft Office $RepairType ..." 'INFO'
    $proc = Start-Process -FilePath $c2r -ArgumentList "scenario=Repair platform=$plat culture=en-us RepairType=$RepairType DisplayLevel=False" -PassThru
    $ticks = 0
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds 5
        $ticks += 5
        if ($ticks % 15 -eq 0) { & $log "  Office $RepairType in progress... (${ticks}s)" 'INFO' }
    }
    $proc.WaitForExit()
    & $log "Office $RepairType finished with ExitCode: $($proc.ExitCode)" $(if ($proc.ExitCode -eq 0) { 'OK' } else { 'WARN' })
    return $proc.ExitCode
}

function Invoke-TechFlexOfficeSwitch {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$VersionId,
        [AllowEmptyString()][string]$ProductId = '',
        [Parameter(Mandatory)][string]$Channel,
        [string]$Architecture = '64',
        [string[]]$Languages = @('he-il', 'en-us'),
        [string[]]$ExcludedAppIds = @(),
        [string]$VisioProductId = '',
        [string]$ProjectProductId = '',
        [bool]$IncludeProofingTools = $false,
        [string]$SourcePath = '',
        [string]$ProductKey = '',
        [bool]$SilentInstall = $true,
        [bool]$ClearLicensingCache = $true,
        [string]$WorkDir = (Join-Path $env:TEMP 'TechFlexOfficeSwitch'),
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $current = Test-OfficeInstalled
    if ($current.Installed) {
        & $log ("Detected installed Office: $($current.Summary). Removing before installing $ProductId ($VersionId)...") 'INFO'
        $scrubCode = Invoke-TechFlexOfficeScrub -WorkDir (Join-Path $WorkDir 'scrub') -LogCallback $LogCallback
        if ($scrubCode -notin 0, 3010) {
            & $log "Existing Office removal returned exit code $scrubCode; continuing with target install..." 'WARN'
        }
    } else {
        & $log "No existing Office installation detected; installing $ProductId ($VersionId) directly..." 'INFO'
    }

    if ($ClearLicensingCache) {
        foreach ($licDir in @(
            (Join-Path $env:LOCALAPPDATA 'Microsoft\Office\Licenses'),
            (Join-Path $env:LOCALAPPDATA 'Microsoft\Office\16.0\Licensing')
        )) {
            if (Test-Path -LiteralPath $licDir) {
                try {
                    Remove-Item -LiteralPath $licDir -Recurse -Force -ErrorAction SilentlyContinue
                    & $log "Cleared Office licensing cache: $licDir" 'INFO'
                } catch { }
            }
        }
        foreach ($licReg in @(
            'HKCU:\Software\Microsoft\Office\16.0\Common\Licensing\LicensingNext',
            'HKCU:\Software\Microsoft\Office\16.0\Common\Licensing\CurrentSkuIdForApp'
        )) {
            if (Test-Path -LiteralPath $licReg) {
                try { Remove-Item -LiteralPath $licReg -Recurse -Force -ErrorAction SilentlyContinue } catch { }
            }
        }
    }

    $xml = New-TechFlexOfficeXml `
        -VersionId $VersionId `
        -ProductId $ProductId `
        -Channel $Channel `
        -Architecture $Architecture `
        -Languages $Languages `
        -ExcludedAppIds $ExcludedAppIds `
        -VisioProductId $VisioProductId `
        -ProjectProductId $ProjectProductId `
        -IncludeProofingTools $IncludeProofingTools `
        -SourcePath $SourcePath `
        -ProductKey $ProductKey `
        -SilentInstall $SilentInstall

    $engine = if ($VersionId -eq '2013') { 'ODT2013' } else { 'ODT' }
    $switchOuterLog = $LogCallback
    $deployLog = {
        param($m)
        if ($switchOuterLog) { & $switchOuterLog $m 'INFO' }
    }
    $installWork = Join-Path $WorkDir 'install'
    & $log ("Deploying target Office: $ProductId ($VersionId, $Architecture-bit, langs: " + ($Languages -join ', ') + ')') 'INFO'
    $code = Invoke-OfficeDeployment -Engine $engine -XmlContent $xml -Mode 'Configure' -WorkDir $installWork -LogCallback $deployLog
    if ($code -eq 0) {
        & $log "Switched Microsoft Office to $ProductId successfully." 'OK'
    } elseif ($code -eq 3010) {
        & $log "Switched Microsoft Office to $ProductId (system restart recommended)." 'WARN'
    } else {
        & $log "Target Office installation finished with exit code $code." 'WARN'
    }
    return $code
}

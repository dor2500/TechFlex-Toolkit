# ConfigGenerator.ps1
# Generates ODT configuration.xml (2013-2024 / M365) and Legacy MSI config.xml (2007-2010).

function ConvertTo-XmlEscaped {
    param([string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { return '' }
    return [System.Security.SecurityElement]::Escape($Value)
}

function New-OfficeConfigurationXml {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('ODT', 'ODT2013', 'MSI')]
        [string]$Engine,

        [AllowEmptyString()]
        [string]$ProductId = '',

        [string]$Architecture = '64',
        [string]$Channel = 'Current',
        [string[]]$Languages = @('en-us'),
        [string[]]$ExcludedAppIds = @(),
        [string]$VisioProductId = '',
        [string]$ProjectProductId = '',
        [bool]$IncludeProofingTools = $false,
        [bool]$AcceptEula = $true,
        [bool]$SilentInstall = $false,
        [bool]$RemoveMsi = $true,
        [bool]$EnableUpdates = $true,
        [string]$ProductKey = '',
        [string]$SourcePath = '',
        [string]$CompanyName = ''
    )

    if (-not $Languages -or $Languages.Count -eq 0) {
        $Languages = @('en-us')
    }

    if ($Engine -eq 'MSI') {
        return New-MsiConfigXml `
            -ProductId $ProductId `
            -Languages $Languages `
            -ExcludedAppIds $ExcludedAppIds `
            -SilentInstall $SilentInstall `
            -AcceptEula $AcceptEula `
            -ProductKey $ProductKey `
            -CompanyName $CompanyName
    }

    $archAttr = if ($Architecture -eq '32') { '32' } else { '64' }
    $displayLevel = if ($SilentInstall) { 'None' } else { 'Full' }
    $eulaAttr = if ($AcceptEula) { 'TRUE' } else { 'FALSE' }
    $updatesAttr = if ($EnableUpdates) { 'TRUE' } else { 'FALSE' }

    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine('<Configuration>')

    $addAttrs = @("OfficeClientEdition=`"$archAttr`"")
    if (-not [string]::IsNullOrWhiteSpace($Channel) -and $Engine -ne 'ODT2013') {
        $addAttrs += "Channel=`"$(ConvertTo-XmlEscaped $Channel)`""
    }
    if (-not [string]::IsNullOrWhiteSpace($SourcePath)) {
        $addAttrs += "SourcePath=`"$(ConvertTo-XmlEscaped $SourcePath)`""
    }
    [void]$sb.AppendLine("  <Add $($addAttrs -join ' ')>")

    $hasCore = -not [string]::IsNullOrWhiteSpace($ProductId) -and $ProductId -ne 'NONE'
    $keyConsumed = $false
    # Primary Office Product
    if ($hasCore) {
        $prodAttrs = @("ID=`"$(ConvertTo-XmlEscaped $ProductId)`"")
        if (-not [string]::IsNullOrWhiteSpace($ProductKey)) {
            $prodAttrs += "PIDKEY=`"$(ConvertTo-XmlEscaped $ProductKey.Trim())`""
            $keyConsumed = $true
        }
        [void]$sb.AppendLine("    <Product $($prodAttrs -join ' ')>")

        foreach ($lang in $Languages) {
            [void]$sb.AppendLine("      <Language ID=`"$(ConvertTo-XmlEscaped $lang)`" />")
        }

        foreach ($appId in ($ExcludedAppIds | Sort-Object -Unique)) {
            # InfoPath is not a valid ExcludeApp ID after Office 2013
            if ($appId -eq 'InfoPath' -and $Engine -ne 'ODT2013') { continue }
            if (-not [string]::IsNullOrWhiteSpace($appId)) {
                [void]$sb.AppendLine("      <ExcludeApp ID=`"$(ConvertTo-XmlEscaped $appId)`" />")
            }
        }
        [void]$sb.AppendLine('    </Product>')
    }

    # Optional Visio Add-on
    if (-not [string]::IsNullOrWhiteSpace($VisioProductId)) {
        $vAttrs = @("ID=`"$(ConvertTo-XmlEscaped $VisioProductId)`"")
        if (-not $keyConsumed -and -not [string]::IsNullOrWhiteSpace($ProductKey)) {
            $vAttrs += "PIDKEY=`"$(ConvertTo-XmlEscaped $ProductKey.Trim())`""
            $keyConsumed = $true
        }
        [void]$sb.AppendLine("    <Product $($vAttrs -join ' ')>")
        foreach ($lang in $Languages) {
            [void]$sb.AppendLine("      <Language ID=`"$(ConvertTo-XmlEscaped $lang)`" />")
        }
        [void]$sb.AppendLine('    </Product>')
    }

    # Optional Project Add-on
    if (-not [string]::IsNullOrWhiteSpace($ProjectProductId)) {
        $pAttrs = @("ID=`"$(ConvertTo-XmlEscaped $ProjectProductId)`"")
        if (-not $keyConsumed -and -not [string]::IsNullOrWhiteSpace($ProductKey)) {
            $pAttrs += "PIDKEY=`"$(ConvertTo-XmlEscaped $ProductKey.Trim())`""
            $keyConsumed = $true
        }
        [void]$sb.AppendLine("    <Product $($pAttrs -join ' ')>")
        foreach ($lang in $Languages) {
            [void]$sb.AppendLine("      <Language ID=`"$(ConvertTo-XmlEscaped $lang)`" />")
        }
        [void]$sb.AppendLine('    </Product>')
    }

    # Optional Proofing Tools (exclude MatchOS because ProofingTools expects explicit locale IDs)
    if ($IncludeProofingTools) {
        $explicitLangs = @($Languages | Where-Object { $_ -ne 'MatchOS' })
        if ($explicitLangs.Count -gt 0) {
            [void]$sb.AppendLine('    <Product ID="ProofingTools">')
            foreach ($lang in $explicitLangs) {
                [void]$sb.AppendLine("      <Language ID=`"$(ConvertTo-XmlEscaped $lang)`" />")
            }
            [void]$sb.AppendLine('    </Product>')
        }
    }

    [void]$sb.AppendLine('  </Add>')

    # The Office 2013 deployment tool predates RemoveMSI
    if ($RemoveMsi -and $Engine -ne 'ODT2013') {
        [void]$sb.AppendLine('  <RemoveMSI />')
    }

    [void]$sb.AppendLine("  <Updates Enabled=`"$updatesAttr`" />")
    [void]$sb.AppendLine("  <Display Level=`"$displayLevel`" AcceptEULA=`"$eulaAttr`" />")
    [void]$sb.AppendLine('  <Property Name="AUTOACTIVATE" Value="0" />')
    [void]$sb.AppendLine('  <Property Name="FORCEAPPSHUTDOWN" Value="TRUE" />')
    [void]$sb.AppendLine('</Configuration>')

    return $sb.ToString()
}

function New-MsiConfigXml {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ProductId,
        [string[]]$Languages = @('en-us'),
        [string[]]$ExcludedAppIds = @(),
        [bool]$SilentInstall = $false,
        [bool]$AcceptEula = $true,
        [string]$ProductKey = '',
        [string]$CompanyName = ''
    )

    $appsCatalog = Get-OfficeAppsCatalog
    $displayLevel = if ($SilentInstall) { 'none' } else { 'basic' }
    $completionNotice = if ($SilentInstall) { 'no' } else { 'yes' }

    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("<Configuration Product=`"$(ConvertTo-XmlEscaped $ProductId)`">")
    [void]$sb.AppendLine("  <Display Level=`"$displayLevel`" CompletionNotice=`"$completionNotice`" SuppressModal=`"yes`" AcceptEula=`"$(if ($AcceptEula) { 'Yes' } else { 'No' })`" />")
    [void]$sb.AppendLine('  <Logging Type="standard" Path="%temp%" Template="Microsoft_Office_Setup(*).txt" />')

    if (-not [string]::IsNullOrWhiteSpace($ProductKey)) {
        $cleanKey = $ProductKey.Trim() -replace '-', ''
        [void]$sb.AppendLine("  <PIDKEY Value=`"$(ConvertTo-XmlEscaped $cleanKey)`" />")
    }

    if (-not [string]::IsNullOrWhiteSpace($CompanyName)) {
        [void]$sb.AppendLine("  <COMPANYNAME Value=`"$(ConvertTo-XmlEscaped $CompanyName)`" />")
    }

    $explicitLangs = @($Languages | Where-Object { $_ -ne 'MatchOS' })
    if ($explicitLangs.Count -gt 0) {
        [void]$sb.AppendLine('  <AddLanguage Id="match" ShellTransform="yes" />')
        foreach ($lang in $explicitLangs) {
            [void]$sb.AppendLine("  <AddLanguage Id=`"$(ConvertTo-XmlEscaped $lang)`" />")
        }
    }

    foreach ($app in $appsCatalog) {
        if (-not [string]::IsNullOrWhiteSpace($app.MsiOptionId)) {
            $state = if ($ExcludedAppIds -contains $app.OdtExcludeId) { 'Absent' } else { 'Local' }
            [void]$sb.AppendLine("  <OptionState Id=`"$($app.MsiOptionId)`" State=`"$state`" Children=`"force`" />")
        }
    }

    [void]$sb.AppendLine('  <Setting Id="SETUP_REBOOT" Value="Never" />')
    [void]$sb.AppendLine('</Configuration>')
    return $sb.ToString()
}

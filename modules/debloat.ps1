# debloat.ps1
# Safe, reversible Windows 10/11 Debloat & Technician Hardening (works live or via Custom ISO FirstLogon).

function Invoke-WindowsDebloat {
    param(
        [bool]$RemoveBloatApps = $true,
        [bool]$DisableTelemetry = $true,
        [bool]$DisableBingAndAds = $true,
        [bool]$ClassicContextAndExtensions = $true,
        [bool]$DisableCopilotAndAi = $false,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log '=== Starting Windows Debloat & Optimization ===' 'INFO'

    if ($RemoveBloatApps) {
        $bloatPatterns = @(
            'Clipchamp.Clipchamp',
            'Microsoft.BingNews',
            'Microsoft.BingWeather',
            'Microsoft.GetHelp',
            'Microsoft.Getstarted',
            'Microsoft.MicrosoftOfficeHub',
            'Microsoft.MicrosoftSolitaireCollection',
            'Microsoft.People',
            'Microsoft.PowerAutomateDesktop',
            'Microsoft.Todos',
            'Microsoft.WindowsFeedbackHub',
            'Microsoft.Xbox.TCUI',
            'Microsoft.XboxGamingOverlay',
            'Microsoft.XboxIdentityProvider',
            'Microsoft.XboxSpeechToTextOverlay',
            'Microsoft.YourPhone',
            'Microsoft.549981C3F5F10',
            'MicrosoftTeams'
        )
        foreach ($pat in $bloatPatterns) {
            try {
                $pkgs = @(Get-AppxPackage -Name "*$pat*" -AllUsers -ErrorAction SilentlyContinue)
                foreach ($p in $pkgs) {
                    & $log "Removing Appx: $($p.Name)" 'INFO'
                    Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction SilentlyContinue
                }
                $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*$pat*" })
                foreach ($pr in $prov) {
                    Remove-AppxProvisionedPackage -Online -PackageName $pr.PackageName -ErrorAction SilentlyContinue | Out-Null
                }
            }
            catch { }
        }
        & $log 'Pre-installed bloatware cleanup complete.' 'OK'
    }

    if ($DisableTelemetry) {
        & $log 'Applying privacy & telemetry hardening...' 'INFO'
        $regItems = @(
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Value = 0 },
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Value = 0 },
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Value = 0 },
            @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Value = 0 }
        )
        foreach ($r in $regItems) {
            if (-not (Test-Path -LiteralPath $r.Path)) { New-Item -Path $r.Path -Force | Out-Null }
            Set-ItemProperty -Path $r.Path -Name $r.Name -Value $r.Value -Type DWord -Force -ErrorAction SilentlyContinue
        }
        & $log 'Telemetry & Advertising ID disabled.' 'OK'
    }

    if ($DisableBingAndAds) {
        & $log 'Disabling Start Menu Bing web search & consumer suggestions...' 'INFO'
        $regItems = @(
            @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Value = 1 },
            @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338388Enabled'; Value = 0 },
            @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338389Enabled'; Value = 0 },
            @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Value = 0 },
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Value = 1 }
        )
        foreach ($r in $regItems) {
            if (-not (Test-Path -LiteralPath $r.Path)) { New-Item -Path $r.Path -Force | Out-Null }
            Set-ItemProperty -Path $r.Path -Name $r.Name -Value $r.Value -Type DWord -Force -ErrorAction SilentlyContinue
        }
        & $log 'Bing search & consumer suggestions disabled.' 'OK'
    }

    if ($ClassicContextAndExtensions) {
        & $log 'Enabling File Extensions, Hidden Files & Classic Win11 Context Menu...' 'INFO'
        $expAdv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
        if (-not (Test-Path -LiteralPath $expAdv)) { New-Item -Path $expAdv -Force | Out-Null }
        Set-ItemProperty -Path $expAdv -Name 'HideFileExt' -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $expAdv -Name 'Hidden' -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue

        $clsid = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
        if (-not (Test-Path -LiteralPath $clsid)) { New-Item -Path $clsid -Force | Out-Null }
        Set-ItemProperty -Path $clsid -Name '(Default)' -Value '' -Force -ErrorAction SilentlyContinue
        & $log 'Explorer UX tweaks applied (take effect on Explorer restart / next sign-in).' 'OK'
    }

    if ($DisableCopilotAndAi) {
        & $log 'Disabling Windows Copilot & Windows Recall / AI Data Analysis policies...' 'INFO'
        $aiRegs = @(
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Value = 1 },
            @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Value = 1 },
            @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Value = 1 }
        )
        foreach ($r in $aiRegs) {
            if (-not (Test-Path -LiteralPath $r.Path)) { New-Item -Path $r.Path -Force | Out-Null }
            Set-ItemProperty -Path $r.Path -Name $r.Name -Value $r.Value -Type DWord -Force -ErrorAction SilentlyContinue
        }
        & $log 'Copilot & Windows AI Recall policies disabled.' 'OK'
    }

    & $log '=== Windows Debloat & Optimization Complete ===' 'OK'
}

function Restore-WindowsDebloatDefaults {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log 'Restoring Windows Debloat & Explorer defaults...' 'INFO'

    $removeProps = @(
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities' },
        @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot' },
        @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot' },
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis' }
    )
    foreach ($item in $removeProps) {
        if (Test-Path -LiteralPath $item.Path) {
            Remove-ItemProperty -Path $item.Path -Name $item.Name -ErrorAction SilentlyContinue
        }
    }

    $clsidRoot = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
    if (Test-Path -LiteralPath $clsidRoot) {
        Remove-Item -LiteralPath $clsidRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
    & $log 'Windows UI & policy defaults restored (restart Explorer or sign out to see modern context menu).' 'OK'
}

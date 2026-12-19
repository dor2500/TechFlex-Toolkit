# apps.ps1
# Hybrid Software & Microsoft Store installation engine (OfflineApps first, then winget).
# Expanded v1.3.0 catalog with 35+ verified IT technician, Sysinternals, hardware, network, and rescue tools.

function Get-TechFlexAppCatalog {
    return @(
        # === Microsoft Store Apps ===
        [PSCustomObject]@{ Id = 'CompanyPortal'; Name = 'Company Portal'; Category = 'Store'; WingetId = '9WZDNCRFJ3PZ'; Source = 'msstore'; SilentArgs = ''; FilePattern = '*CompanyPortal*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'AdobeReader'; Name = 'Adobe Acrobat Reader DC'; Category = 'Store'; WingetId = 'Adobe.Acrobat.Reader.64-bit'; Source = 'winget'; SilentArgs = '/sAll /rs /rps /msi /norestart /quiet'; FilePattern = '*Acrobat*|*Reader*'; TechPack = $false },

        # === Sysinternals & BSOD Forensics ===
        [PSCustomObject]@{ Id = 'SysinternalsSuite'; Name = 'Microsoft Sysinternals Suite'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.Suite'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Sysinternals*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'ProcessExplorer'; Name = 'Process Explorer'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.ProcessExplorer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*procexp*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Autoruns'; Name = 'Autoruns'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.Autoruns'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*autoruns*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'TCPView'; Name = 'TCPView'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.TCPView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*tcpview*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'RAMMap'; Name = 'RAMMap (Memory Map)'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.RAMMap'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*rammap*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Sysmon'; Name = 'Sysinternals Sysmon'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.Sysmon'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*sysmon*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'BlueScreenView'; Name = 'NirSoft BlueScreenView'; Category = 'Sysinternals'; WingetId = 'NirSoft.BlueScreenView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*bluescreenview*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'WifiInfoView'; Name = 'NirSoft WifiInfoView'; Category = 'Sysinternals'; WingetId = 'NirSoft.WifiInfoView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*wifiinfoview*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'CurrPorts'; Name = 'NirSoft CurrPorts'; Category = 'Sysinternals'; WingetId = 'NirSoft.CurrPorts'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*cports*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'USBDeview'; Name = 'NirSoft USBDeview'; Category = 'Sysinternals'; WingetId = 'NirSoft.USBDeview'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*usbdeview*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DriverStoreExplorer'; Name = 'DriverStore Explorer (RAPR)'; Category = 'Sysinternals'; WingetId = 'lostindark.DriverStoreExplorer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DriverStoreExplorer*|*Rapr*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DDU'; Name = 'Display Driver Uninstaller (DDU)'; Category = 'Sysinternals'; WingetId = 'Wagnardsoft.DisplayDriverUninstaller'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DDU*'; TechPack = $true },

        # === Hardware, SMART & Stress Testing ===
        [PSCustomObject]@{ Id = 'CrystalDiskInfo'; Name = 'CrystalDiskInfo'; Category = 'Hardware'; WingetId = 'CrystalDewWorld.CrystalDiskInfo'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*CrystalDiskInfo*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'HWiNFO'; Name = 'HWiNFO'; Category = 'Hardware'; WingetId = 'REALiX.HWiNFO'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*HWiNFO*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'CPUZ'; Name = 'CPU-Z'; Category = 'Hardware'; WingetId = 'CPUID.CPU-Z'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*cpu-z*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'GPUZ'; Name = 'GPU-Z'; Category = 'Hardware'; WingetId = 'TechPowerUp.GPU-Z'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GPU-Z*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OCCT'; Name = 'OCCT Stress Test'; Category = 'Hardware'; WingetId = 'OCBase.OCCT.Personal'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OCCT*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WizTree'; Name = 'WizTree Disk Analyzer'; Category = 'Hardware'; WingetId = 'AntibodySoftware.WizTree'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*wiztree*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'TreeSizeFree'; Name = 'TreeSize Free'; Category = 'Hardware'; WingetId = 'JAMSoftware.TreeSize.Free'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*TreeSize*'; TechPack = $false },

        # === Network, Remote & Boot USB ===
        [PSCustomObject]@{ Id = 'Rufus'; Name = 'Rufus Bootable USB'; Category = 'NetBoot'; WingetId = 'Rufus.Rufus'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*rufus*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'Ventoy'; Name = 'Ventoy Multi-Boot USB'; Category = 'NetBoot'; WingetId = 'Ventoy.Ventoy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ventoy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Wireshark'; Name = 'Wireshark'; Category = 'NetBoot'; WingetId = 'WiresharkFoundation.Wireshark'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Wireshark*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Nmap'; Name = 'Nmap Security Scanner'; Category = 'NetBoot'; WingetId = 'Insecure.Nmap'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*nmap*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'AngryIP'; Name = 'Angry IP Scanner'; Category = 'NetBoot'; WingetId = 'angryziber.AngryIPScanner'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ipscan*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WinSCP'; Name = 'WinSCP'; Category = 'NetBoot'; WingetId = 'WinSCP.WinSCP'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*WinSCP*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'PuTTY'; Name = 'PuTTY'; Category = 'NetBoot'; WingetId = 'PuTTY.PuTTY'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*putty*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'MobaXterm'; Name = 'MobaXterm'; Category = 'NetBoot'; WingetId = 'Mobatek.MobaXterm'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*MobaXterm*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'AnyDesk'; Name = 'AnyDesk'; Category = 'NetBoot'; WingetId = 'AnyDeskSoftwareGmbH.AnyDesk'; Source = 'winget'; SilentArgs = '--install "C:\Program Files (x86)\AnyDesk" --start-with-win --silent'; FilePattern = '*AnyDesk*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'RustDesk'; Name = 'RustDesk'; Category = 'NetBoot'; WingetId = 'RustDesk.RustDesk'; Source = 'winget'; SilentArgs = '--silent-install'; FilePattern = '*rustdesk*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'TeamViewer'; Name = 'TeamViewer'; Category = 'NetBoot'; WingetId = 'TeamViewer.TeamViewer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TeamViewer*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Tailscale'; Name = 'Tailscale Mesh VPN'; Category = 'NetBoot'; WingetId = 'Tailscale.Tailscale'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*tailscale*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WireGuard'; Name = 'WireGuard VPN'; Category = 'NetBoot'; WingetId = 'WireGuard.WireGuard'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*wireguard*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OpenVPN'; Name = 'OpenVPN Connect'; Category = 'NetBoot'; WingetId = 'OpenVPNTechnologies.OpenVPN'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*openvpn*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'iPerf3'; Name = 'iPerf3 Bandwidth Test'; Category = 'NetBoot'; WingetId = 'ar51an.iPerf3'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*iperf*'; TechPack = $false },

        # === GitHub Open-Source IT Suite ===
        [PSCustomObject]@{ Id = 'PowerToys'; Name = 'Microsoft PowerToys'; Category = 'GitHub'; WingetId = 'Microsoft.PowerToys'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PowerToys*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WindowsTerminal'; Name = 'Windows Terminal'; Category = 'GitHub'; WingetId = 'Microsoft.WindowsTerminal'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WindowsTerminal*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'PowerShell7'; Name = 'PowerShell 7'; Category = 'GitHub'; WingetId = 'Microsoft.PowerShell'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*PowerShell*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'UniGetUI'; Name = 'UniGetUI (Winget GUI)'; Category = 'GitHub'; WingetId = 'Marticliment.UniGetUI'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*UniGetUI*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Optimizer'; Name = 'Optimizer (Win Tweaks)'; Category = 'GitHub'; WingetId = 'hellzerg.optimizer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Optimizer*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Win11Debloat'; Name = 'Win11Debloat'; Category = 'GitHub'; WingetId = 'Raphire.Win11Debloat'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Win11Debloat*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'FanControl'; Name = 'FanControl (Thermal)'; Category = 'GitHub'; WingetId = 'Rem0o.FanControl'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FanControl*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'LibreHardwareMonitor'; Name = 'LibreHardwareMonitor'; Category = 'GitHub'; WingetId = 'LibreHardwareMonitor.LibreHardwareMonitor'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LibreHardwareMonitor*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'BCUninstaller'; Name = 'Bulk Crap Uninstaller'; Category = 'GitHub'; WingetId = 'Klocman.BulkCrapUninstaller'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*BCUninstaller*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'NanaZip'; Name = 'NanaZip (Win11 Archive)'; Category = 'GitHub'; WingetId = 'M2Team.NanaZip'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NanaZip*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'LocalSend'; Name = 'LocalSend (LAN Transfer)'; Category = 'GitHub'; WingetId = 'LocalSend.LocalSend'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*LocalSend*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ShareX'; Name = 'ShareX (Capture + OCR)'; Category = 'GitHub'; WingetId = 'ShareX.ShareX'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*ShareX*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'VeraCrypt'; Name = 'VeraCrypt Encryption'; Category = 'GitHub'; WingetId = 'IDRIX.VeraCrypt'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*VeraCrypt*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'KeePassXC'; Name = 'KeePassXC'; Category = 'GitHub'; WingetId = 'KeePassXCTeam.KeePassXC'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*KeePassXC*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Bitwarden'; Name = 'Bitwarden'; Category = 'GitHub'; WingetId = 'Bitwarden.Bitwarden'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Bitwarden*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OpenHashTab'; Name = 'OpenHashTab (Checksums)'; Category = 'GitHub'; WingetId = 'OpenHashTab.OpenHashTab'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*OpenHashTab*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Git'; Name = 'Git for Windows'; Category = 'GitHub'; WingetId = 'Git.Git'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Git-*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'VSCode'; Name = 'Visual Studio Code'; Category = 'GitHub'; WingetId = 'Microsoft.VisualStudioCode'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*VSCode*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SumatraPDF'; Name = 'SumatraPDF Viewer'; Category = 'GitHub'; WingetId = 'SumatraPDF.SumatraPDF'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SumatraPDF*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ImageGlass'; Name = 'ImageGlass Viewer'; Category = 'GitHub'; WingetId = 'ImageGlass.ImageGlass'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*ImageGlass*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'EarTrumpet'; Name = 'EarTrumpet Audio Mixer'; Category = 'GitHub'; WingetId = 'File-New-Project.EarTrumpet'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*EarTrumpet*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'TwinkleTray'; Name = 'Twinkle Tray Brightness'; Category = 'GitHub'; WingetId = 'xanderfrangos.twinkletray'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Twinkle*'; TechPack = $false },

        # === Essential Freeware & Cleanup ===
        [PSCustomObject]@{ Id = 'Chrome'; Name = 'Google Chrome'; Category = 'Freeware'; WingetId = 'Google.Chrome'; Source = 'winget'; SilentArgs = '/silent /install'; FilePattern = '*Chrome*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Firefox'; Name = 'Mozilla Firefox'; Category = 'Freeware'; WingetId = 'Mozilla.Firefox'; Source = 'winget'; SilentArgs = '-ms'; FilePattern = '*Firefox*'; TechPack = $false },
        [PSCustomObject]@{ Id = '7Zip'; Name = '7-Zip'; Category = 'Freeware'; WingetId = '7zip.7zip'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*7z*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'WinRAR'; Name = 'WinRAR'; Category = 'Freeware'; WingetId = 'RARLab.WinRAR'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*winrar*|*wrar*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'VLC'; Name = 'VLC Media Player'; Category = 'Freeware'; WingetId = 'VideoLAN.VLC'; Source = 'winget'; SilentArgs = '/L=1033 /S'; FilePattern = '*vlc*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NotepadPlusPlus'; Name = 'Notepad++'; Category = 'Freeware'; WingetId = 'Notepad++.Notepad++'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*npp*|*notepad*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'FoxitReader'; Name = 'Foxit PDF Reader'; Category = 'Freeware'; WingetId = 'Foxit.FoxitReader'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Foxit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Everything'; Name = 'Everything Search'; Category = 'Freeware'; WingetId = 'voidtools.Everything'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Everything*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'Greenshot'; Name = 'Greenshot'; Category = 'Freeware'; WingetId = 'Greenshot.Greenshot'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Greenshot*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'BleachBit'; Name = 'BleachBit Cleaner'; Category = 'Freeware'; WingetId = 'BleachBit.BleachBit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*BleachBit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'RevoUninstaller'; Name = 'Revo Uninstaller'; Category = 'Freeware'; WingetId = 'RevoUninstaller.RevoUninstaller'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Revo*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'TeraCopy'; Name = 'TeraCopy Fast Copy'; Category = 'Freeware'; WingetId = 'CodeSector.TeraCopy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TeraCopy*'; TechPack = $true }
    )
}

function Find-OfflineInstaller {
    param(
        [Parameter(Mandatory)][psobject]$App,
        [Parameter(Mandatory)][string]$OfflineDir
    )

    if (-not (Test-Path -LiteralPath $OfflineDir)) { return $null }

    $extensions = @('.msi', '.exe', '.msix', '.appx', '.msixbundle', '.appxbundle', '.zip')

    foreach ($sub in @($App.Id, $App.WingetId)) {
        $subPath = Join-Path $OfflineDir $sub
        if (Test-Path -LiteralPath $subPath) {
            $file = Get-ChildItem -LiteralPath $subPath -File -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $extensions -contains $_.Extension.ToLowerInvariant() } |
                Select-Object -First 1
            if ($file) { return $file.FullName }
        }
    }

    $patterns = $App.FilePattern -split '\|'
    $allFiles = Get-ChildItem -LiteralPath $OfflineDir -File -ErrorAction SilentlyContinue |
        Where-Object { $extensions -contains $_.Extension.ToLowerInvariant() }

    foreach ($pat in $patterns) {
        $match = $allFiles | Where-Object { $_.Name -like $pat } | Select-Object -First 1
        if ($match) { return $match.FullName }
    }

    return $null
}

function Get-OfflineRepositorySummary {
    param([Parameter(Mandatory)][string]$OfflineDir)

    if (-not (Test-Path -LiteralPath $OfflineDir)) {
        New-Item -ItemType Directory -Path $OfflineDir -Force | Out-Null
    }

    $extensions = @('.msi', '.exe', '.msix', '.appx', '.msixbundle', '.appxbundle', '.zip')
    $files = Get-ChildItem -LiteralPath $OfflineDir -File -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $extensions -contains $_.Extension.ToLowerInvariant() }

    $items = foreach ($f in $files) {
        $sizeMb = [math]::Round($f.Length / 1MB, 2)
        [PSCustomObject]@{
            Name         = $f.Name
            RelativePath = $f.FullName.Substring($OfflineDir.Length).TrimStart('\', '/')
            SizeMB       = "$sizeMb MB"
            FullName     = $f.FullName
        }
    }
    return @($items)
}

function Install-ToolkitApp {
    param(
        [Parameter(Mandatory)][psobject]$App,
        [Parameter(Mandatory)][string]$OfflineDir,
        [bool]$ForceOffline = $false,
        [bool]$IsOnline = $true,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log "Preparing installation: $($App.Name) ($($App.WingetId))" 'INFO'

    $localInstaller = Find-OfflineInstaller -App $App -OfflineDir $OfflineDir
    if ($localInstaller) {
        & $log "Found local offline installer: $localInstaller" 'OK'
        $ext = [System.IO.Path]::GetExtension($localInstaller).ToLowerInvariant()
        try {
            if ($ext -in @('.msix', '.appx', '.msixbundle', '.appxbundle')) {
                Add-AppxPackage -Path $localInstaller -ErrorAction Stop
                & $log "Installed AppX/MSIX package: $($App.Name)" 'OK'
                return $true
            }
            elseif ($ext -eq '.msi') {
                $proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList "/i `"$localInstaller`" /qn /norestart" -Wait -PassThru
                if ($proc.ExitCode -in 0, 3010) {
                    & $log "Installed MSI: $($App.Name) (ExitCode: $($proc.ExitCode))" 'OK'
                    return $true
                }
                & $log "MSI exited with code $($proc.ExitCode) for $($App.Name)" 'WARN'
                return $false
            }
            elseif ($ext -eq '.zip') {
                $portableDest = Join-Path (Join-Path $env:ProgramFiles 'TechFlexPortable') $App.Id
                if (-not (Test-Path -LiteralPath $portableDest)) {
                    New-Item -ItemType Directory -Path $portableDest -Force | Out-Null
                }
                Expand-Archive -LiteralPath $localInstaller -DestinationPath $portableDest -Force
                $setupInZip = Get-ChildItem -LiteralPath $portableDest -Filter '*setup*.exe' -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($setupInZip) {
                    $installArgs = if ($App.SilentArgs) { $App.SilentArgs } else { '/S' }
                    $proc = Start-Process -FilePath $setupInZip.FullName -ArgumentList $installArgs -Wait -PassThru
                    & $log "Extracted and ran $($setupInZip.Name) for $($App.Name) (ExitCode: $($proc.ExitCode))." 'OK'
                }
                else {
                    & $log "Extracted portable tool $($App.Name) to $portableDest" 'OK'
                }
                return $true
            }
            else {
                $installArgs = if ($App.SilentArgs) { $App.SilentArgs } else { '/S' }
                $proc = Start-Process -FilePath $localInstaller -ArgumentList $installArgs -Wait -PassThru
                if ($proc.ExitCode -in 0, 3010) {
                    & $log "Installed EXE: $($App.Name) (ExitCode: $($proc.ExitCode))" 'OK'
                    return $true
                }
                & $log "Installer exited with code $($proc.ExitCode) for $($App.Name)" 'WARN'
                return $false
            }
        }
        catch {
            & $log "Offline install failed for $($App.Name): $($_.Exception.Message)" 'ERR'
            return $false
        }
    }

    if ($ForceOffline -or -not $IsOnline) {
        & $log "Offline mode active and no local installer found for $($App.Name) in $OfflineDir." 'ERR'
        return $false
    }

    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        & $log 'winget.exe is not available on this Windows system. Please use OfflineApps.' 'ERR'
        return $false
    }

    $wgArgs = @('install', '--id', $App.WingetId, '--exact', '--accept-package-agreements', '--accept-source-agreements', '--silent')
    if ($App.Source -eq 'msstore') {
        $wgArgs += @('--source', 'msstore')
    }
    if ($App.PSObject.Properties['PinVersion'] -and $App.PinVersion -and (Test-WinstallVersion ([string]$App.PinVersion))) {
        $wgArgs += @('--version', [string]$App.PinVersion)
    }

    & $log "Running: winget $($wgArgs -join ' ')" 'INFO'
    try {
        & $winget.Source @wgArgs 2>&1 | ForEach-Object {
            $t = "$_".Trim()
            if ($t -and $t -notmatch '^[\-\|\\\/\s]+$') { & $log "  $t" 'INFO' }
        }
        if ($LASTEXITCODE -eq 0) {
            & $log "Successfully installed $($App.Name) via winget." 'OK'
            return $true
        }
        else {
            & $log "winget returned exit code $LASTEXITCODE for $($App.Name)." 'WARN'
            return $false
        }
    }
    catch {
        & $log "winget failed for $($App.Name): $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Save-ToolkitAppOffline {
    param(
        [Parameter(Mandatory)][psobject]$App,
        [Parameter(Mandatory)][string]$OfflineDir,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        & $log 'winget.exe not found. Cannot download offline installers automatically.' 'ERR'
        return $false
    }

    $targetDir = Join-Path $OfflineDir $App.Id
    if (-not (Test-Path -LiteralPath $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }

    $wgArgs = @('download', '--id', $App.WingetId, '--exact', '-d', $targetDir, '--accept-package-agreements', '--accept-source-agreements')
    if ($App.Source -eq 'msstore') {
        $wgArgs += @('--source', 'msstore', '--skip-license')
    }

    & $log "Downloading $($App.Name): winget $($wgArgs -join ' ')" 'INFO'
    try {
        & $winget.Source @wgArgs 2>&1 | ForEach-Object {
            $t = "$_".Trim()
            if ($t -and $t -notmatch '^[\-\|\\\/\s]+$') { & $log "  $t" 'INFO' }
        }
        if ($LASTEXITCODE -eq 0) {
            & $log "Downloaded offline package for $($App.Name)." 'OK'
            return $true
        }
        else {
            & $log "winget download exited with $LASTEXITCODE for $($App.Name)." 'WARN'
            return $false
        }
    }
    catch {
        & $log "Download failed for $($App.Name): $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Resolve-WinstallPackageIds {
    param([Parameter(Mandatory)][string]$InputText)

    $ids = [System.Collections.Generic.List[string]]::new()
    $trimmed = $InputText.Trim()
    if (-not $trimmed) { return @() }

    # 1. If JSON (winstall.app export OR winget export)
    if ($trimmed.StartsWith('{') -or $trimmed.StartsWith('[')) {
        try {
            $json = $trimmed | ConvertFrom-Json
            if ($json.Sources) {
                foreach ($src in $json.Sources) {
                    foreach ($pkg in $src.Packages) {
                        if ($pkg.PackageIdentifier) { $ids.Add([string]$pkg.PackageIdentifier) }
                    }
                }
            }
            if ($ids.Count -eq 0) {
                $appsNode = if ($json.apps) { $json.apps } elseif ($json -is [System.Array]) { $json } else { @() }
                foreach ($item in $appsNode) {
                    if ($item._id) { $ids.Add([string]$item._id) }
                    elseif ($item.id) { $ids.Add([string]$item.id) }
                    elseif ($item -is [string]) { $ids.Add($item) }
                }
            }
        }
        catch { }
    }

    # 2. Parse winget install commands (--id=X or --id X)
    if ($ids.Count -eq 0) {
        $matches = [regex]::Matches($trimmed, '(?:--id[=\s]+|winget\s+install\s+(?:-e\s+)?)([A-Za-z0-9\.\-_+]+(?:\.[A-Za-z0-9\.\-_+]+)+|[A-Z0-9]{12})')
        foreach ($m in $matches) {
            $val = $m.Groups[1].Value.Trim()
            if ($val -and -not ($ids -contains $val)) {
                $ids.Add($val)
            }
        }
    }

    # Pasted JSON can hold anything: keep only real package IDs, so nothing else reaches winget or an exported script.
    return @($ids | Where-Object { Test-WinstallPackageId $_ } | Select-Object -Unique)
}

function Test-WinstallPackageId {
    param([string]$Id)
    return ($Id -match '^[A-Za-z0-9][A-Za-z0-9\.\-_+]{0,127}$')
}

function Test-WinstallVersion {
    param([string]$Version)
    return ($Version -match '^[A-Za-z0-9][A-Za-z0-9\.\-_+ ]{0,63}$')
}

# ===== winstall-style app picker: the whole winget catalog, searched from inside TechFlex =====

function Get-WinstallPopularApps {
    # Hand-picked popular winget packages shown before the first search (no network needed).
    $list = @(
        'Google Chrome|Google.Chrome', 'Mozilla Firefox|Mozilla.Firefox', 'Brave|Brave.Brave', 'Microsoft Edge|Microsoft.Edge',
        '7-Zip|7zip.7zip', 'WinRAR|RARLab.WinRAR', 'NanaZip|M2Team.NanaZip',
        'VLC media player|VideoLAN.VLC', 'K-Lite Codec Pack Standard|CodecGuide.K-LiteCodecPack.Standard', 'Spotify|Spotify.Spotify', 'Audacity|Audacity.Audacity', 'OBS Studio|OBSProject.OBSStudio', 'HandBrake|HandBrake.HandBrake',
        'Notepad++|Notepad++.Notepad++', 'Visual Studio Code|Microsoft.VisualStudioCode', 'Git|Git.Git', 'Python 3.13|Python.Python.3.13', 'Node.js LTS|OpenJS.NodeJS.LTS', 'PowerShell 7|Microsoft.PowerShell', 'Windows Terminal|Microsoft.WindowsTerminal', 'PowerToys|Microsoft.PowerToys',
        'Adobe Acrobat Reader|Adobe.Acrobat.Reader.64-bit', 'SumatraPDF|SumatraPDF.SumatraPDF', 'LibreOffice|TheDocumentFoundation.LibreOffice', 'Zoom|Zoom.Zoom', 'Microsoft Teams|Microsoft.Teams', 'WhatsApp|9NKSQGP7F2NH', 'Telegram|Telegram.TelegramDesktop', 'Discord|Discord.Discord',
        'AnyDesk|AnyDesk.AnyDesk', 'TeamViewer|TeamViewer.TeamViewer', 'RustDesk|RustDesk.RustDesk', 'PuTTY|PuTTY.PuTTY', 'WinSCP|WinSCP.WinSCP', 'FileZilla|TimKosse.FileZilla.Client', 'Advanced IP Scanner|Famatech.AdvancedIPScanner', 'Wireshark|WiresharkFoundation.Wireshark',
        'CPU-Z|CPUID.CPU-Z', 'HWiNFO|REALiX.HWiNFO', 'CrystalDiskInfo|CrystalDewWorld.CrystalDiskInfo', 'CrystalDiskMark|CrystalDewWorld.CrystalDiskMark', 'Rufus|Rufus.Rufus', 'Ventoy|Ventoy.Ventoy', 'Everything|voidtools.Everything', 'TreeSize Free|JAMSoftware.TreeSize.Free', 'WizTree|AntibodySoftware.WizTree',
        'ShareX|ShareX.ShareX', 'Greenshot|Greenshot.Greenshot', 'qBittorrent|qBittorrent.qBittorrent', 'Steam|Valve.Steam', 'Malwarebytes|Malwarebytes.Malwarebytes', 'KeePassXC|KeePassXCTeam.KeePassXC', 'Bitwarden|Bitwarden.Bitwarden', 'Java Runtime (Temurin 21)|EclipseAdoptium.Temurin.21.JRE', '.NET Desktop Runtime 8|Microsoft.DotNet.DesktopRuntime.8', 'VC++ Redistributable 2015+ x64|Microsoft.VCRedist.2015+.x64'
    )
    foreach ($item in $list) {
        $name, $id = $item -split '\|', 2
        [PSCustomObject]@{ Name = $name; Id = $id; Version = ''; Source = $(if ($id -match '^[A-Z0-9]{12}$') { 'msstore' } else { 'winget' }) }
    }
}

function ConvertFrom-WingetTable {
    # Turns winget's fixed-width table (Name / Id / Version / [Match] / Source) into objects.
    # Column starts come from the header line, so it works whatever language winget prints in.
    param([string[]]$Lines)
    # Progress spinners are redrawn with a bare CR: keep only what follows the last one.
    $Lines = @($Lines | ForEach-Object { ($_.TrimEnd("`r") -split "`r")[-1] })
    $dash = -1
    for ($i = 1; $i -lt $Lines.Count; $i++) { if ($Lines[$i] -match '^-{10,}\s*$') { $dash = $i; break } }
    if ($dash -lt 1) { return @() }
    $header = $Lines[$dash - 1]
    $starts = @([regex]::Matches($header, '\S+') | ForEach-Object { $_.Index })
    if ($starts.Count -lt 3) { return @() }
    $cols = $starts.Count
    $rows = foreach ($line in $Lines[($dash + 1)..($Lines.Count - 1)]) {
        if ($line.Trim().Length -eq 0 -or $line.Length -le $starts[1]) { continue }
        $cell = { param($n) $a = $starts[$n]; if ($a -ge $line.Length) { return '' }; $b = if ($n + 1 -lt $cols) { [Math]::Min($starts[$n + 1], $line.Length) } else { $line.Length }; $line.Substring($a, $b - $a).Trim() }
        $id = & $cell 1
        if (-not $id -or $id -match '…' -or $id -match '\s') { continue }
        [PSCustomObject]@{
            Name    = (& $cell 0)
            Id      = $id
            Version = (& $cell 2)
            Source  = $(if ($cols -ge 5) { & $cell ($cols - 1) } elseif ($id -match '^[A-Z0-9]{12}$') { 'msstore' } else { 'winget' })
        }
    }
    return @($rows)
}

function Search-WingetCatalog {
    # Searches every winget source (community repository + Microsoft Store), like winstall.app does.
    param([Parameter(Mandatory)][string]$Query, [int]$Max = 150)
    $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $wg) { throw 'winget.exe is not available on this PC.' }
    $q = ($Query -replace '"', '').Trim()
    $psi = [System.Diagnostics.ProcessStartInfo]::new($wg.Source, "search --query `"$q`" --accept-source-agreements --disable-interactivity --count $Max")
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    # winget sometimes returns nothing while another winget holds the source lock: try once more.
    foreach ($try in 1, 2) {
        $p = [System.Diagnostics.Process]::Start($psi)
        $out = $p.StandardOutput.ReadToEnd(); $p.WaitForExit(60000) | Out-Null
        $rows = @(ConvertFrom-WingetTable -Lines ($out -split "`n"))
        if ($rows.Count -gt 0 -or $out -match '(?m)^-{10,}') { return $rows }
        Start-Sleep -Milliseconds 1500
    }
    return @()
}

# ===== winstall.app inside TechFlex: the site's own catalog, icons, categories and community packs =====
# winstall.app is built on a public JSON API (api.winstall.app). TechFlex reads the same data,
# so every app the site lists (17k+), with its icon, description, versions and packs, shows in the app.

$script:WinstallApi = 'https://api.winstall.app'
$script:WinstallCategories = @('browser', 'ai', 'communication', 'collaboration', 'development', 'documents', 'entertainment', 'game', 'photo', 'productivity', 'cloud_storage', 'screenshots', 'security', 'utilities')

function Get-WinstallCategoryList { return $script:WinstallCategories }

function Invoke-WinstallApi {
    param([Parameter(Mandatory)][string]$Path)
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $wc = New-Object System.Net.WebClient
    $wc.Encoding = [System.Text.Encoding]::UTF8
    $wc.Headers['User-Agent'] = 'TechFlex-Toolkit'
    $wc.Headers['Accept'] = 'application/json'
    try { return ($wc.DownloadString("$($script:WinstallApi)$Path") | ConvertFrom-Json) } finally { $wc.Dispose() }
}

function ConvertTo-WinstallApp {
    # One API app record -> the object the cards, details view and pack list bind to.
    param($App)
    $id = [string]$App._id
    $name = if ($App.name) { [string]$App.name } else { $id }
    $ver = if ($App.latestVersion) { [string]$App.latestVersion } elseif ($App.appVersion) { [string]$App.appVersion } else { '' }
    $icon = if ($App.icon) { "$($script:WinstallApi)/icons/$([uri]::EscapeDataString([string]$App.icon))" } else { $null }
    $letter = if ($name.Trim()) { $name.Trim().Substring(0, 1).ToUpper() } else { '?' }
    [PSCustomObject]@{
        Id        = $id
        Name      = $name
        Publisher = [string]$App.publisher
        Desc      = (([string]$App.desc) -replace '\s+', ' ').Trim()
        FullDesc  = ([string]$App.fullDesc).Trim()
        Version   = $ver
        IconUrl   = $icon
        Letter    = $letter
        LetterVis = $(if ($icon) { 'Collapsed' } else { 'Visible' })
        Source    = 'winget'
        Downloads = [int]$App.downloadCount
        Tags      = [string[]]@($App.tags | Where-Object { $_ } | ForEach-Object { [string]$_ })
        AddGlyph  = [string][char]0xE710
    }
}

function Get-WinstallApps {
    # Kind: all (most popular first), search, category, tag, publisher, trending.
    param(
        [ValidateSet('all', 'search', 'category', 'tag', 'publisher', 'trending')][string]$Kind = 'all',
        [string]$Query = '',
        [int]$Offset = 0,
        [int]$Limit = 60
    )
    $q = [uri]::EscapeDataString($Query)
    $path = switch ($Kind) {
        'search'    { "/apps/search?q=$q&offset=$Offset&limit=$Limit" }
        'category'  { "/apps/categories/$q`?offset=$Offset&limit=$Limit" }
        'tag'       { "/apps/tags/$q`?offset=$Offset&limit=$Limit" }
        'publisher' { "/publishers/$q`?offset=$Offset&limit=$Limit" }
        'trending'  { '/apps/trending' }
        default     { "/apps?offset=$Offset&limit=$Limit" }
    }
    $r = Invoke-WinstallApi -Path $path
    $items = @(foreach ($a in @($r.data)) { if ($a._id) { ConvertTo-WinstallApp $a } })
    $total = if ($null -ne $r.total) { [int]$r.total } else { $items.Count }
    [PSCustomObject]@{ Total = $total; Offset = $Offset; Items = $items }
}

function Get-WinstallAppDetails {
    # The app page: everything on the list card plus license, homepage, tags and every version.
    param([Parameter(Mandatory)][string]$Id)
    $a = Invoke-WinstallApi -Path "/apps/$([uri]::EscapeDataString($Id))"
    $app = ConvertTo-WinstallApp $a
    $vers = @($a.versions | ForEach-Object { [string]$_.version } | Where-Object { $_ } | Select-Object -Unique)
    $sortKey = { $v = $_ -replace '[^0-9.]', '' -replace '\.{2,}', '.'; $parsed = $null; if ([version]::TryParse(($v.Trim('.') + '.0.0.0').Split('.')[0..3] -join '.', [ref]$parsed)) { $parsed } else { [version]'0.0' } }
    $vers = @($vers | Sort-Object -Property @{ Expression = $sortKey } -Descending)
    $app | Add-Member -NotePropertyMembers ([ordered]@{
        License    = [string]$a.license
        LicenseUrl = [string]$a.licenseUrl
        Homepage   = [string]$a.homepage
        MinOS      = [string]$a.minOS
        Moniker    = [string]$a.moniker
        Versions   = $vers
    }) -Force
    if (-not $app.Version -and $vers.Count) { $app.Version = $vers[0] }
    return $app
}

function ConvertTo-WinstallPack {
    param($Pack)
    $apps = @(foreach ($a in @($Pack.apps)) { if ($a._id) { ConvertTo-WinstallApp $a } })
    $count = if ($Pack.appCount) { [int]$Pack.appCount } else { $apps.Count }
    [PSCustomObject]@{
        Id        = [string]$Pack._id
        Name      = [string]$Pack.name
        Desc      = (([string]$Pack.description) -replace '\s+', ' ').Trim()
        AppCount  = $count
        Icons     = [string[]]@($apps | Where-Object { $_.IconUrl } | Select-Object -First 6 | ForEach-Object { [string]$_.IconUrl })
        Apps      = $apps
        Likes     = [int]$Pack.likeCount
        Downloads = [int]$Pack.downloadCount
    }
}

function Get-WinstallPacks {
    param([switch]$Trending, [int]$Offset = 0, [int]$Limit = 40)
    $r = if ($Trending) { Invoke-WinstallApi -Path '/packs/trending' } else { Invoke-WinstallApi -Path "/packs?offset=$Offset&limit=$Limit" }
    $items = @(foreach ($p in @($r.data)) { if ($p._id) { ConvertTo-WinstallPack $p } })
    $total = if ($null -ne $r.total) { [int]$r.total } else { $items.Count }
    [PSCustomObject]@{ Total = $total; Offset = $Offset; Items = $items }
}

function Get-WinstallPack {
    param([Parameter(Mandatory)][string]$Id)
    ConvertTo-WinstallPack (Invoke-WinstallApi -Path "/packs/$([uri]::EscapeDataString($Id))")
}

function Get-WinstallInstallLine {
    # One winget command per app; Version pins a specific release (winstall's version picker).
    param([Parameter(Mandatory)]$App, [switch]$Upgrade)
    $verb = if ($Upgrade) { 'upgrade' } else { 'install' }
    $src = if ($App.Source -eq 'msstore') { 'msstore' } else { 'winget' }
    # IDs and versions come from winstall.app or pasted JSON and end up in scripts the user runs: check them first.
    if (-not (Test-WinstallPackageId ([string]$App.Id))) { throw "Invalid package ID: $($App.Id)" }
    $pin = if ($App.PSObject.Properties['PinVersion'] -and $App.PinVersion) {
        if (-not (Test-WinstallVersion ([string]$App.PinVersion))) { throw "Invalid version: $($App.PinVersion)" }
        " -v `"$($App.PinVersion)`""
    } else { '' }
    "winget $verb --id=$($App.Id) -e$pin --source $src --accept-package-agreements --accept-source-agreements --silent"
}

function Install-WinstallBundle {
    param(
        [Parameter(Mandatory)][string]$InputText,
        [Parameter(Mandatory)][string]$OfflineDir,
        [bool]$ForceOffline = $false,
        [bool]$IsOnline = $true,
        [hashtable]$Versions = @{},
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $pkgIds = @(Resolve-WinstallPackageIds -InputText $InputText)
    if ($pkgIds.Count -eq 0) {
        & $log 'No valid winget / winstall package IDs found in input.' 'WARN'
        return 0
    }

    & $log "winstall parser detected $($pkgIds.Count) package(s): $($pkgIds -join ', ')" 'OK'
    $catalog = Get-TechFlexAppCatalog
    $installed = 0
    foreach ($pkgId in $pkgIds) {
        $match = $catalog | Where-Object { $_.WingetId -eq $pkgId } | Select-Object -First 1
        if (-not $match) {
            $match = [PSCustomObject]@{
                Id          = ($pkgId -replace '[^A-Za-z0-9]', '')
                Name        = $pkgId
                Category    = 'Winstall'
                WingetId    = $pkgId
                Source      = if ($pkgId -match '^[A-Z0-9]{12}$') { 'msstore' } else { 'winget' }
                SilentArgs  = '/S'
                FilePattern = "*$pkgId*"
                TechPack    = $false
            }
        }
        if ($Versions[$pkgId]) {
            $match = $match.PSObject.Copy()
            $match | Add-Member -NotePropertyName PinVersion -NotePropertyValue ([string]$Versions[$pkgId]) -Force
        }
        if (Install-ToolkitApp -App $match -OfflineDir $OfflineDir -ForceOffline:$ForceOffline -IsOnline:$IsOnline -LogCallback $LogCallback) {
            $installed++
        }
    }
    return $installed
}

function Repair-WinGetEnvironment {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log 'Checking / repairing Windows Package Manager (winget)...' 'INFO'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        if (Get-Command Repair-WinGetPackageManager -ErrorAction SilentlyContinue) {
            Repair-WinGetPackageManager -AllUsers -Force -ErrorAction Stop | Out-Null
            & $log 'WinGet repaired via Microsoft.WinGet.Client.' 'OK'
            return $true
        }
        $wg = Get-Command winget.exe -ErrorAction SilentlyContinue
        if ($wg) {
            & $wg.Source source reset --force 2>&1 | Out-Null
            & $wg.Source source update --disable-interactivity 2>&1 | Out-Null
            & $log 'WinGet sources reset and updated.' 'OK'
            return $true
        }
        $msixPath = Join-Path $env:TEMP 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle'
        & $log 'Downloading latest Microsoft.DesktopAppInstaller from GitHub...' 'INFO'
        Invoke-WebRequest -Uri 'https://github.com/microsoft/winget-cli/releases/latest/download/Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle' -OutFile $msixPath -UseBasicParsing
        Add-AppxPackage -Path $msixPath -ForceApplicationShutdown -ErrorAction Stop
        Remove-Item -LiteralPath $msixPath -Force -ErrorAction SilentlyContinue
        & $log 'WinGet installed/repaired successfully.' 'OK'
        return $true
    }
    catch {
        & $log "WinGet repair failed: $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Invoke-RepairMicrosoftStore {
    param([scriptblock]$LogCallback)
    $log = { param([string]$Msg, [string]$Lvl = 'INFO'); if ($LogCallback) { & $LogCallback $Msg $Lvl } }
    & $log 'Resetting Microsoft Store cache (wsreset) and re-registering Store Appx...' 'INFO'
    try {
        Start-Process -FilePath 'wsreset.exe' -ArgumentList '-i' -WindowStyle Hidden -ErrorAction SilentlyContinue
        Get-AppxPackage -AllUsers '*WindowsStore*' -ErrorAction SilentlyContinue | ForEach-Object {
            $manifest = Join-Path $_.InstallLocation 'AppxManifest.xml'
            if (Test-Path -LiteralPath $manifest) {
                Add-AppxPackage -DisableDevelopmentMode -Register $manifest -ErrorAction SilentlyContinue
            }
        }
        & $log 'Microsoft Store repair completed.' 'OK'
        return $true
    }
    catch {
        & $log "Microsoft Store repair error: $($_.Exception.Message)" 'ERR'
        return $false
    }
}

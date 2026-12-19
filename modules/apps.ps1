# apps.ps1
# Hybrid Software & Microsoft Store installation engine (OfflineApps first, then winget).
# Expanded v1.3.0 catalog with 35+ verified IT technician, Sysinternals, hardware, network, and rescue tools.

# Icons for TechFlex's own app lists (winstall.app's icon, else the project's site or GitHub organisation logo).
$script:TfxAppIcons = @{
    '7zip.7zip' = 'https://api.winstall.app/icons/7zip.7zip.png'
    '9WZDNCRFJ3PZ' = 'https://www.google.com/s2/favicons?domain=microsoft.com&sz=64'
    'Adobe.Acrobat.Reader.64-bit' = 'https://www.google.com/s2/favicons?domain=adobe.com&sz=64'
    'Alacritty.Alacritty' = 'https://www.google.com/s2/favicons?domain=alacritty.org&sz=64'
    'AntibodySoftware.WizTree' = 'https://api.winstall.app/icons/AntibodySoftware.WizTree.png'
    'AnyDeskSoftwareGmbH.AnyDesk' = 'https://www.google.com/s2/favicons?domain=anydesk.com&sz=64'
    'Audacity.Audacity' = 'https://api.winstall.app/icons/Audacity.Audacity.png'
    'AutoHotkey.AutoHotkey' = 'https://www.google.com/s2/favicons?domain=autohotkey.com&sz=64'
    'Balena.Etcher' = 'https://api.winstall.app/icons/Balena.Etcher.png'
    'Bitwarden.Bitwarden' = 'https://api.winstall.app/icons/Bitwarden.Bitwarden.png'
    'BleachBit.BleachBit' = 'https://api.winstall.app/icons/BleachBit.BleachBit.png'
    'BlenderFoundation.Blender' = 'https://www.google.com/s2/favicons?domain=blender.org&sz=64'
    'Brave.Brave' = 'https://api.winstall.app/icons/Brave.Brave.png'
    'CGSecurity.TestDisk' = 'https://api.winstall.app/icons/CGSecurity.TestDisk.png'
    'CPUID.CPU-Z' = 'https://api.winstall.app/icons/CPUID.CPU-Z.png'
    'CharlesMilette.TranslucentTB' = 'https://github.com/TranslucentTB.png?size=96'
    'Chocolatey.Chocolatey' = 'https://www.google.com/s2/favicons?domain=chocolatey.org&sz=64'
    'Cisco.ClamAV' = 'https://www.google.com/s2/favicons?domain=clamav.net&sz=64'
    'CodeSector.TeraCopy' = 'https://api.winstall.app/icons/CodeSector.TeraCopy.png'
    'Cryptomator.Cryptomator' = 'https://api.winstall.app/icons/Cryptomator.Cryptomator.png'
    'CrystalDewWorld.CrystalDiskInfo' = 'https://api.winstall.app/icons/CrystalDewWorld.CrystalDiskInfo.png'
    'CrystalDewWorld.CrystalDiskMark' = 'https://api.winstall.app/icons/CrystalDewWorld.CrystalDiskMark.png'
    'DominikReichl.KeePass' = 'https://api.winstall.app/icons/DominikReichl.KeePass.png'
    'Duplicati.Duplicati' = 'https://api.winstall.app/icons/Duplicati.Duplicati.png'
    'Espanso.Espanso' = 'https://api.winstall.app/icons/Espanso.Espanso.png'
    'Eugeny.Tabby' = 'https://api.winstall.app/icons/Eugeny.Tabby.png'
    'Fastfetch-cli.Fastfetch' = 'https://github.com/fastfetch-cli.png?size=96'
    'File-New-Project.EarTrumpet' = 'https://github.com/File-New-Project.png?size=96'
    'FilesCommunity.Files' = 'https://www.google.com/s2/favicons?domain=files.community&sz=64'
    'Flameshot.Flameshot' = 'https://api.winstall.app/icons/Flameshot.Flameshot.png'
    'Flow-Launcher.Flow-Launcher' = 'https://www.google.com/s2/favicons?domain=flowlauncher.com&sz=64'
    'Foxit.FoxitReader' = 'https://api.winstall.app/icons/Foxit.FoxitReader.png'
    'FujiApple.Trippy' = 'https://api.winstall.app/icons/FujiApple.Trippy.png'
    'GIMP.GIMP.3' = 'https://api.winstall.app/icons/GIMP.GIMP.3.png'
    'Giorgiotani.Peazip' = 'https://api.winstall.app/icons/Giorgiotani.Peazip.png'
    'Git.Git' = 'https://api.winstall.app/icons/Git.Git.png'
    'GitHub.GitHubDesktop' = 'https://api.winstall.app/icons/GitHub.GitHubDesktop.png'
    'GitHub.cli' = 'https://www.google.com/s2/favicons?domain=cli.github.com&sz=64'
    'Google.Chrome' = 'https://api.winstall.app/icons/Google.Chrome.png'
    'Greenshot.Greenshot' = 'https://api.winstall.app/icons/Greenshot.Greenshot.png'
    'Gyan.FFmpeg' = 'https://api.winstall.app/icons/Gyan.FFmpeg.png'
    'HandBrake.HandBrake' = 'https://api.winstall.app/icons/HandBrake.HandBrake.png'
    'IDRIX.VeraCrypt' = 'https://api.winstall.app/icons/IDRIX.VeraCrypt.png'
    'ImageGlass.ImageGlass' = 'https://www.google.com/s2/favicons?domain=imageglass.org&sz=64'
    'Inkscape.Inkscape' = 'https://api.winstall.app/icons/Inkscape.Inkscape.png'
    'Insecure.Nmap' = 'https://api.winstall.app/icons/Insecure.Nmap.png'
    'JAMSoftware.TreeSize.Free' = 'https://api.winstall.app/icons/JAMSoftware.TreeSize.Free.png'
    'Joplin.Joplin' = 'https://api.winstall.app/icons/Joplin.Joplin.png'
    'KDE.Kdenlive' = 'https://api.winstall.app/icons/KDE.Kdenlive.png'
    'KDE.Krita' = 'https://api.winstall.app/icons/KDE.Krita.png'
    'KeePassXCTeam.KeePassXC' = 'https://api.winstall.app/icons/KeePassXCTeam.KeePassXC.png'
    'Klocman.BulkCrapUninstaller' = 'https://api.winstall.app/icons/Klocman.BulkCrapUninstaller.png'
    'Kopia.KopiaUI' = 'https://www.google.com/s2/favicons?domain=kopia.io&sz=64'
    'LibreHardwareMonitor.LibreHardwareMonitor' = 'https://github.com/LibreHardwareMonitor.png?size=96'
    'LibreWolf.LibreWolf' = 'https://api.winstall.app/icons/LibreWolf.LibreWolf.png'
    'LocalSend.LocalSend' = 'https://api.winstall.app/icons/LocalSend.LocalSend.png'
    'Logseq.Logseq' = 'https://api.winstall.app/icons/Logseq.Logseq.png'
    'M2Team.NanaZip' = 'https://github.com/M2Team.png?size=96'
    'Marticliment.UniGetUI' = 'https://www.google.com/s2/favicons?domain=marticliment.com&sz=64'
    'Meltytech.Shotcut' = 'https://api.winstall.app/icons/Meltytech.Shotcut.png'
    'Microsoft.Edit' = 'https://www.google.com/s2/favicons?domain=learn.microsoft.com&sz=64'
    'Microsoft.PowerShell' = 'https://api.winstall.app/icons/Microsoft.PowerShell.png'
    'Microsoft.PowerToys' = 'https://www.google.com/s2/favicons?domain=learn.microsoft.com&sz=64'
    'Microsoft.Sysinternals.Autoruns' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.Autoruns.png'
    'Microsoft.Sysinternals.ProcessExplorer' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.ProcessExplorer.png'
    'Microsoft.Sysinternals.ProcessMonitor' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.ProcessMonitor.png'
    'Microsoft.Sysinternals.RAMMap' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.RAMMap.png'
    'Microsoft.Sysinternals.Suite' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.Suite.png'
    'Microsoft.Sysinternals.Sysmon' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.Sysmon.png'
    'Microsoft.Sysinternals.TCPView' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.TCPView.png'
    'Microsoft.VisualStudioCode' = 'https://api.winstall.app/icons/Microsoft.VisualStudioCode.png'
    'Microsoft.WindowsTerminal' = 'https://api.winstall.app/icons/Microsoft.WindowsTerminal.png'
    'Mobatek.MobaXterm' = 'https://api.winstall.app/icons/Mobatek.MobaXterm.png'
    'Mozilla.Firefox' = 'https://api.winstall.app/icons/Mozilla.Firefox.png'
    'Mozilla.Thunderbird' = 'https://api.winstall.app/icons/Mozilla.Thunderbird.png'
    'Neovim.Neovim' = 'https://api.winstall.app/icons/Neovim.Neovim.png'
    'NickeManarin.ScreenToGif' = 'https://api.winstall.app/icons/NickeManarin.ScreenToGif.png'
    'Nilesoft.Shell' = 'https://api.winstall.app/icons/Nilesoft.Shell.png'
    'NirSoft.BlueScreenView' = 'https://api.winstall.app/icons/NirSoft.BlueScreenView.png'
    'NirSoft.CurrPorts' = 'https://www.google.com/s2/favicons?domain=nirsoft.net&sz=64'
    'NirSoft.USBDeview' = 'https://api.winstall.app/icons/NirSoft.USBDeview.png'
    'NirSoft.WifiInfoView' = 'https://api.winstall.app/icons/NirSoft.WifiInfoView.png'
    'Notepad++.Notepad++' = 'https://api.winstall.app/icons/Notepad++.Notepad++.png'
    'OBSProject.OBSStudio' = 'https://api.winstall.app/icons/OBSProject.OBSStudio.png'
    'OCBase.OCCT.Personal' = 'https://api.winstall.app/icons/OCBase.OCCT.Personal.png'
    'Ollama.Ollama' = 'https://api.winstall.app/icons/Ollama.Ollama.png'
    'Open-Shell.Open-Shell-Menu' = 'https://github.com/Open-Shell.png?size=96'
    'OpenJS.NodeJS.LTS' = 'https://api.winstall.app/icons/OpenJS.NodeJS.LTS.png'
    'OpenRGB.OpenRGB' = 'https://api.winstall.app/icons/OpenRGB.OpenRGB.png'
    'OpenVPNTechnologies.OpenVPN' = 'https://api.winstall.app/icons/OpenVPNTechnologies.OpenVPN.png'
    'OpenWhisperSystems.Signal' = 'https://api.winstall.app/icons/OpenWhisperSystems.Signal.png'
    'Oracle.VirtualBox' = 'https://api.winstall.app/icons/Oracle.VirtualBox.png'
    'PDFsam.PDFsam' = 'https://api.winstall.app/icons/PDFsam.PDFsam.png'
    'PuTTY.PuTTY' = 'https://api.winstall.app/icons/PuTTY.PuTTY.png'
    'Python.Python.3.13' = 'https://api.winstall.app/icons/Python.Python.3.13.png'
    'RARLab.WinRAR' = 'https://api.winstall.app/icons/RARLab.WinRAR.png'
    'REALiX.HWiNFO' = 'https://www.google.com/s2/favicons?domain=hwinfo.com&sz=64'
    'Rainmeter.Rainmeter' = 'https://api.winstall.app/icons/Rainmeter.Rainmeter.png'
    'RamenSoftware.Windhawk' = 'https://api.winstall.app/icons/RamenSoftware.Windhawk.png'
    'Rclone.Rclone' = 'https://api.winstall.app/icons/Rclone.Rclone.png'
    'RedHat.Podman-Desktop' = 'https://www.google.com/s2/favicons?domain=podman-desktop.io&sz=64'
    'Rem0o.FanControl' = 'https://api.winstall.app/icons/Rem0o.FanControl.png'
    'RevoUninstaller.RevoUninstaller' = 'https://api.winstall.app/icons/RevoUninstaller.RevoUninstaller.png'
    'Rufus.Rufus' = 'https://api.winstall.app/icons/Rufus.Rufus.png'
    'RustDesk.RustDesk' = 'https://www.google.com/s2/favicons?domain=rustdesk.com&sz=64'
    'Safing.Portmaster' = 'https://api.winstall.app/icons/Safing.Portmaster.png'
    'ShareX.ShareX' = 'https://api.winstall.app/icons/ShareX.ShareX.png'
    'SoftwareFreedomConservancy.QEMU' = 'https://api.winstall.app/icons/SoftwareFreedomConservancy.QEMU.png'
    'SumatraPDF.SumatraPDF' = 'https://www.google.com/s2/favicons?domain=sumatrapdfreader.org&sz=64'
    'SyncTrayzor.SyncTrayzor' = 'https://github.com/syncthing.png?size=96'
    'Syncthing.Syncthing' = 'https://www.google.com/s2/favicons?domain=syncthing.net&sz=64'
    'Tailscale.Tailscale' = 'https://api.winstall.app/icons/Tailscale.Tailscale.png'
    'TeamViewer.TeamViewer' = 'https://api.winstall.app/icons/TeamViewer.TeamViewer.png'
    'TechPowerUp.GPU-Z' = 'https://api.winstall.app/icons/TechPowerUp.GPU-Z.png'
    'TheDocumentFoundation.LibreOffice' = 'https://api.winstall.app/icons/TheDocumentFoundation.LibreOffice.png'
    'Upscayl.Upscayl' = 'https://api.winstall.app/icons/Upscayl.Upscayl.png'
    'Ventoy.Ventoy' = 'https://api.winstall.app/icons/Ventoy.Ventoy.png'
    'VideoLAN.VLC' = 'https://api.winstall.app/icons/VideoLAN.VLC.png'
    'Wagnardsoft.DisplayDriverUninstaller' = 'https://api.winstall.app/icons/Wagnardsoft.DisplayDriverUninstaller.png'
    'WerWolv.ImHex' = 'https://www.google.com/s2/favicons?domain=imhex.werwolv.net&sz=64'
    'WinDirStat.WinDirStat' = 'https://www.google.com/s2/favicons?domain=windirstat.net&sz=64'
    'WinMerge.WinMerge' = 'https://api.winstall.app/icons/WinMerge.WinMerge.png'
    'WinSCP.WinSCP' = 'https://api.winstall.app/icons/WinSCP.WinSCP.png'
    'WinsiderSS.SystemInformer' = 'https://api.winstall.app/icons/WinsiderSS.SystemInformer.png'
    'WireGuard.WireGuard' = 'https://api.winstall.app/icons/WireGuard.WireGuard.png'
    'WiresharkFoundation.Wireshark' = 'https://api.winstall.app/icons/WiresharkFoundation.Wireshark.png'
    'Zettlr.Zettlr' = 'https://api.winstall.app/icons/Zettlr.Zettlr.png'
    'angryziber.AngryIPScanner' = 'https://api.winstall.app/icons/angryziber.AngryIPScanner.png'
    'ar51an.iPerf3' = 'https://www.google.com/s2/favicons?domain=iperf.fr&sz=64'
    'cURL.cURL' = 'https://api.winstall.app/icons/cURL.cURL.png'
    'calibre.calibre' = 'https://api.winstall.app/icons/calibre.calibre.png'
    'dnSpyEx.dnSpy' = 'https://github.com/dnSpyEx.png?size=96'
    'ente-io.auth-desktop' = 'https://www.google.com/s2/favicons?domain=ente.io&sz=64'
    'glzr-io.glazewm' = 'https://www.google.com/s2/favicons?domain=glzr.io&sz=64'
    'jqlang.jq' = 'https://www.google.com/s2/favicons?domain=jqlang.org&sz=64'
    'junegunn.fzf' = 'https://www.google.com/s2/favicons?domain=junegunn.github.io&sz=64'
    'mRemoteNG.mRemoteNG' = 'https://www.google.com/s2/favicons?domain=mremoteng.org&sz=64'
    'nomic.gpt4all' = 'https://www.google.com/s2/favicons?domain=nomic.ai&sz=64'
    'qBittorrent.qBittorrent' = 'https://api.winstall.app/icons/qBittorrent.qBittorrent.png'
    'restic.restic' = 'https://www.google.com/s2/favicons?domain=restic.net&sz=64'
    'rocksdanister.LivelyWallpaper' = 'https://www.google.com/s2/favicons?domain=rocksdanister.com&sz=64'
    'smartmontools.smartmontools' = 'https://github.com/smartmontools.png?size=96'
    'undergroundwires.privacy.sexy' = 'https://www.google.com/s2/favicons?domain=privacy.sexy&sz=64'
    'voidtools.Everything' = 'https://api.winstall.app/icons/voidtools.Everything.png'
    'wez.wezterm' = 'https://api.winstall.app/icons/wez.wezterm.png'
    'x64dbg.x64dbg' = 'https://www.google.com/s2/favicons?domain=x64dbg.com&sz=64'
    'xanderfrangos.twinkletray' = 'https://www.google.com/s2/favicons?domain=twinkletray.com&sz=64'
    'yt-dlp.yt-dlp' = 'https://github.com/yt-dlp.png?size=96'
}

# Recommended open-source picks: marked with a star and selected by the "Recommended" button.
$script:TfxRecommendedApps = @(
    'WinsiderSS.SystemInformer',
    'WinDirStat.WinDirStat',
    'qarmin.czkawka.gui',
    'CGSecurity.TestDisk',
    'CrystalDewWorld.CrystalDiskMark',
    'Balena.Etcher',
    'Flow-Launcher.Flow-Launcher',
    'Henry++.simplewall',
    'undergroundwires.privacy.sexy',
    'Kopia.KopiaUI',
    'Syncthing.Syncthing',
    'WireGuard.WireGuard',
    'mRemoteNG.mRemoteNG',
    'ar51an.iPerf3',
    'WinMerge.WinMerge',
    'Eugeny.Tabby',
    'TheDocumentFoundation.LibreOffice',
    'PDFsam.PDFsam',
    'Giorgiotani.Peazip',
    'Flameshot.Flameshot',
    'NickeManarin.ScreenToGif',
    'clsid2.mpc-hc',
    'Microsoft.PowerToys',
    'Marticliment.UniGetUI',
    'Klocman.BulkCrapUninstaller',
    'M2Team.NanaZip',
    'ShareX.ShareX',
    'KeePassXCTeam.KeePassXC',
    'LibreHardwareMonitor.LibreHardwareMonitor',
    'OpenHashTab.OpenHashTab',
    'LocalSend.LocalSend',
    'Rufus.Rufus',
    'Ventoy.Ventoy',
    'RustDesk.RustDesk'
)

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
        [PSCustomObject]@{ Id = 'ProcessMonitor'; Name = 'Process Monitor (ProcMon)'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.ProcessMonitor'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*procmon*'; TechPack = $false },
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
        [PSCustomObject]@{ Id = 'TeraCopy'; Name = 'TeraCopy Fast Copy'; Category = 'Freeware'; WingetId = 'CodeSector.TeraCopy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TeraCopy*'; TechPack = $true },
        # === Open source: system, disks & Windows tweaks (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssWinsiderSSSystemInformer'; Name = 'System Informer (Process Hacker)'; Category = 'OssSystem'; WingetId = 'WinsiderSS.SystemInformer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SystemInform*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssWinDirStatWinDirStat'; Name = 'WinDirStat'; Category = 'OssSystem'; WingetId = 'WinDirStat.WinDirStat'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WinDirStat*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossqarminczkawkagui'; Name = 'Czkawka (Duplicate Finder)'; Category = 'OssSystem'; WingetId = 'qarmin.czkawka.gui'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Czkawka*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCGSecurityTestDisk'; Name = 'TestDisk & PhotoRec (Recovery)'; Category = 'OssSystem'; WingetId = 'CGSecurity.TestDisk'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TestDiskPhot*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osssmartmontoolssmartmontools'; Name = 'smartmontools (SMART CLI)'; Category = 'OssSystem'; WingetId = 'smartmontools.smartmontools'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*smartmontool*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCrystalDewWorldCrystalDiskMark'; Name = 'CrystalDiskMark'; Category = 'OssSystem'; WingetId = 'CrystalDewWorld.CrystalDiskMark'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*CrystalDiskM*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBalenaEtcher'; Name = 'balenaEtcher (USB Flasher)'; Category = 'OssSystem'; WingetId = 'Balena.Etcher'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*balenaEtcher*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFlowLauncherFlowLauncher'; Name = 'Flow Launcher'; Category = 'OssSystem'; WingetId = 'Flow-Launcher.Flow-Launcher'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FlowLauncher*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFilesCommunityFiles'; Name = 'Files (Modern Explorer)'; Category = 'OssSystem'; WingetId = 'FilesCommunity.Files'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Files*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssvalinetExplorerPatcher'; Name = 'ExplorerPatcher (Classic Taskbar)'; Category = 'OssSystem'; WingetId = 'valinet.ExplorerPatcher'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ExplorerPatc*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOpenShellOpenShellMenu'; Name = 'Open-Shell (Classic Start)'; Category = 'OssSystem'; WingetId = 'Open-Shell.Open-Shell-Menu'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OpenShell*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNilesoftShell'; Name = 'Nilesoft Shell (Context Menu)'; Category = 'OssSystem'; WingetId = 'Nilesoft.Shell'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NilesoftShel*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRamenSoftwareWindhawk'; Name = 'Windhawk (Windows Mods)'; Category = 'OssSystem'; WingetId = 'RamenSoftware.Windhawk'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Windhawk*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCharlesMiletteTranslucentTB'; Name = 'TranslucentTB'; Category = 'OssSystem'; WingetId = 'CharlesMilette.TranslucentTB'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TranslucentT*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAltSnapAltSnap'; Name = 'AltSnap (Window Drag)'; Category = 'OssSystem'; WingetId = 'AltSnap.AltSnap'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AltSnap*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossglzrioglazewm'; Name = 'GlazeWM (Tiling)'; Category = 'OssSystem'; WingetId = 'glzr-io.glazewm'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GlazeWM*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssHenryMemReduct'; Name = 'Mem Reduct'; Category = 'OssSystem'; WingetId = 'Henry++.MemReduct'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MemReduct*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDittoDitto'; Name = 'Ditto Clipboard'; Category = 'OssSystem'; WingetId = 'Ditto.Ditto'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DittoClipboa*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OsshlukCopyQ'; Name = 'CopyQ Clipboard'; Category = 'OssSystem'; WingetId = 'hluk.CopyQ'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*CopyQClipboa*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssEspansoEspanso'; Name = 'Espanso (Text Expander)'; Category = 'OssSystem'; WingetId = 'Espanso.Espanso'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Espanso*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAutoHotkeyAutoHotkey'; Name = 'AutoHotkey'; Category = 'OssSystem'; WingetId = 'AutoHotkey.AutoHotkey'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AutoHotkey*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRainmeterRainmeter'; Name = 'Rainmeter'; Category = 'OssSystem'; WingetId = 'Rainmeter.Rainmeter'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Rainmeter*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssrocksdanisterLivelyWallpaper'; Name = 'Lively Wallpaper'; Category = 'OssSystem'; WingetId = 'rocksdanister.LivelyWallpaper'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LivelyWallpa*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOpenRGBOpenRGB'; Name = 'OpenRGB (RGB Control)'; Category = 'OssSystem'; WingetId = 'OpenRGB.OpenRGB'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OpenRGB*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFastfetchcliFastfetch'; Name = 'Fastfetch (System Info CLI)'; Category = 'OssSystem'; WingetId = 'Fastfetch-cli.Fastfetch'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Fastfetch*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossaristocratosbtop4win'; Name = 'btop4win (Resource Monitor)'; Category = 'OssSystem'; WingetId = 'aristocratos.btop4win'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*btop4win*'; TechPack = $false },

        # === Open source: security, privacy, VPN & backup (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssHenrysimplewall'; Name = 'simplewall (Firewall)'; Category = 'OssSecurity'; WingetId = 'Henry++.simplewall'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*simplewall*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSafingPortmaster'; Name = 'Portmaster (App Firewall)'; Category = 'OssSecurity'; WingetId = 'Safing.Portmaster'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Portmaster*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCiscoClamAV'; Name = 'ClamAV Antivirus'; Category = 'OssSecurity'; WingetId = 'Cisco.ClamAV'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ClamAVAntivi*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossundergroundwiresprivacysexy'; Name = 'privacy.sexy (Privacy Scripts)'; Category = 'OssSecurity'; WingetId = 'undergroundwires.privacy.sexy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*privacysexy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDominikReichlKeePass'; Name = 'KeePass'; Category = 'OssSecurity'; WingetId = 'DominikReichl.KeePass'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*KeePass*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossenteioauthdesktop'; Name = 'Ente Auth (2FA)'; Category = 'OssSecurity'; WingetId = 'ente-io.auth-desktop'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*EnteAuth*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCryptomatorCryptomator'; Name = 'Cryptomator (Cloud Encryption)'; Category = 'OssSecurity'; WingetId = 'Cryptomator.Cryptomator'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Cryptomator*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssKopiaKopiaUI'; Name = 'KopiaUI (Backup)'; Category = 'OssSecurity'; WingetId = 'Kopia.KopiaUI'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*KopiaUI*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDuplicatiDuplicati'; Name = 'Duplicati (Backup)'; Category = 'OssSecurity'; WingetId = 'Duplicati.Duplicati'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Duplicati*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossresticrestic'; Name = 'restic (Backup CLI)'; Category = 'OssSecurity'; WingetId = 'restic.restic'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*restic*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRcloneRclone'; Name = 'Rclone (Cloud Sync CLI)'; Category = 'OssSecurity'; WingetId = 'Rclone.Rclone'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Rclone*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSyncthingSyncthing'; Name = 'Syncthing (P2P Sync)'; Category = 'OssSecurity'; WingetId = 'Syncthing.Syncthing'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Syncthing*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSyncTrayzorSyncTrayzor'; Name = 'SyncTrayzor (Syncthing GUI)'; Category = 'OssSecurity'; WingetId = 'SyncTrayzor.SyncTrayzor'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SyncTrayzor*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssmRemoteNGmRemoteNG'; Name = 'mRemoteNG (RDP/SSH Manager)'; Category = 'OssSecurity'; WingetId = 'mRemoteNG.mRemoteNG'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*mRemoteNG*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFujiAppleTrippy'; Name = 'Trippy (Traceroute TUI)'; Category = 'OssSecurity'; WingetId = 'FujiApple.Trippy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Trippy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOpenWhisperSystemsSignal'; Name = 'Signal'; Category = 'OssSecurity'; WingetId = 'OpenWhisperSystems.Signal'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Signal*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBraveBrave'; Name = 'Brave Browser'; Category = 'OssSecurity'; WingetId = 'Brave.Brave'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*BraveBrowser*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssLibreWolfLibreWolf'; Name = 'LibreWolf Browser'; Category = 'OssSecurity'; WingetId = 'LibreWolf.LibreWolf'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LibreWolfBro*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssMozillaThunderbird'; Name = 'Thunderbird Mail'; Category = 'OssSecurity'; WingetId = 'Mozilla.Thunderbird'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ThunderbirdM*'; TechPack = $false },

        # === Open source: developer, terminal & local AI (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssWinMergeWinMerge'; Name = 'WinMerge (Diff/Merge)'; Category = 'OssDev'; WingetId = 'WinMerge.WinMerge'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WinMerge*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssMicrosoftEdit'; Name = 'Microsoft Edit (Terminal Editor)'; Category = 'OssDev'; WingetId = 'Microsoft.Edit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MicrosoftEdi*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssEugenyTabby'; Name = 'Tabby Terminal (SSH/Serial)'; Category = 'OssDev'; WingetId = 'Eugeny.Tabby'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TabbyTermina*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osswezwezterm'; Name = 'WezTerm'; Category = 'OssDev'; WingetId = 'wez.wezterm'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WezTerm*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAlacrittyAlacritty'; Name = 'Alacritty'; Category = 'OssDev'; WingetId = 'Alacritty.Alacritty'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Alacritty*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGitHubcli'; Name = 'GitHub CLI'; Category = 'OssDev'; WingetId = 'GitHub.cli'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GitHubCLI*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGitHubGitHubDesktop'; Name = 'GitHub Desktop'; Category = 'OssDev'; WingetId = 'GitHub.GitHubDesktop'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GitHubDeskto*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssJesseDuffieldlazygit'; Name = 'lazygit'; Category = 'OssDev'; WingetId = 'JesseDuffield.lazygit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*lazygit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNeovimNeovim'; Name = 'Neovim'; Category = 'OssDev'; WingetId = 'Neovim.Neovim'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Neovim*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OsscURLcURL'; Name = 'cURL'; Category = 'OssDev'; WingetId = 'cURL.cURL'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*cURL*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossjqlangjq'; Name = 'jq (JSON CLI)'; Category = 'OssDev'; WingetId = 'jqlang.jq'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*jq*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBurntSushiripgrepMSVC'; Name = 'ripgrep'; Category = 'OssDev'; WingetId = 'BurntSushi.ripgrep.MSVC'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ripgrep*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossjunegunnfzf'; Name = 'fzf'; Category = 'OssDev'; WingetId = 'junegunn.fzf'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*fzf*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssPythonPython313'; Name = 'Python 3.13'; Category = 'OssDev'; WingetId = 'Python.Python.3.13'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Python313*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOpenJSNodeJSLTS'; Name = 'Node.js LTS'; Category = 'OssDev'; WingetId = 'OpenJS.NodeJS.LTS'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NodejsLTS*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssChocolateyChocolatey'; Name = 'Chocolatey'; Category = 'OssDev'; WingetId = 'Chocolatey.Chocolatey'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Chocolatey*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOracleVirtualBox'; Name = 'VirtualBox'; Category = 'OssDev'; WingetId = 'Oracle.VirtualBox'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*VirtualBox*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSoftwareFreedomConservancyQEMU'; Name = 'QEMU'; Category = 'OssDev'; WingetId = 'SoftwareFreedomConservancy.QEMU'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*QEMU*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRedHatPodmanDesktop'; Name = 'Podman Desktop'; Category = 'OssDev'; WingetId = 'RedHat.Podman-Desktop'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PodmanDeskto*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOllamaOllama'; Name = 'Ollama (Local AI)'; Category = 'OssDev'; WingetId = 'Ollama.Ollama'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Ollama*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossnomicgpt4all'; Name = 'GPT4All (Local AI)'; Category = 'OssDev'; WingetId = 'nomic.gpt4all'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GPT4All*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssWerWolvImHex'; Name = 'ImHex (Hex Editor)'; Category = 'OssDev'; WingetId = 'WerWolv.ImHex'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ImHex*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssdnSpyExdnSpy'; Name = 'dnSpyEx (.NET Debugger)'; Category = 'OssDev'; WingetId = 'dnSpyEx.dnSpy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*dnSpyEx*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossx64dbgx64dbg'; Name = 'x64dbg (Debugger)'; Category = 'OssDev'; WingetId = 'x64dbg.x64dbg'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*x64dbg*'; TechPack = $false },

        # === Open source: office, media & creative (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssTheDocumentFoundationLibreOffice'; Name = 'LibreOffice'; Category = 'OssMedia'; WingetId = 'TheDocumentFoundation.LibreOffice'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LibreOffice*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssPDFsamPDFsam'; Name = 'PDFsam Basic (PDF Split/Merge)'; Category = 'OssMedia'; WingetId = 'PDFsam.PDFsam'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PDFsamBasic*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGiorgiotaniPeazip'; Name = 'PeaZip'; Category = 'OssMedia'; WingetId = 'Giorgiotani.Peazip'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PeaZip*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFlameshotFlameshot'; Name = 'Flameshot (Screenshots)'; Category = 'OssMedia'; WingetId = 'Flameshot.Flameshot'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Flameshot*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNickeManarinScreenToGif'; Name = 'ScreenToGif'; Category = 'OssMedia'; WingetId = 'NickeManarin.ScreenToGif'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ScreenToGif*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOBSProjectOBSStudio'; Name = 'OBS Studio'; Category = 'OssMedia'; WingetId = 'OBSProject.OBSStudio'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OBSStudio*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossclsid2mpchc'; Name = 'MPC-HC Player'; Category = 'OssMedia'; WingetId = 'clsid2.mpc-hc'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MPCHCPlayer*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssHandBrakeHandBrake'; Name = 'HandBrake (Video Convert)'; Category = 'OssMedia'; WingetId = 'HandBrake.HandBrake'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*HandBrake*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAudacityAudacity'; Name = 'Audacity'; Category = 'OssMedia'; WingetId = 'Audacity.Audacity'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Audacity*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGIMPGIMP3'; Name = 'GIMP'; Category = 'OssMedia'; WingetId = 'GIMP.GIMP.3'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GIMP*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssInkscapeInkscape'; Name = 'Inkscape'; Category = 'OssMedia'; WingetId = 'Inkscape.Inkscape'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Inkscape*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssKDEKrita'; Name = 'Krita'; Category = 'OssMedia'; WingetId = 'KDE.Krita'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Krita*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssMeltytechShotcut'; Name = 'Shotcut'; Category = 'OssMedia'; WingetId = 'Meltytech.Shotcut'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Shotcut*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssKDEKdenlive'; Name = 'Kdenlive'; Category = 'OssMedia'; WingetId = 'KDE.Kdenlive'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Kdenlive*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBlenderFoundationBlender'; Name = 'Blender'; Category = 'OssMedia'; WingetId = 'BlenderFoundation.Blender'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Blender*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssUpscaylUpscayl'; Name = 'Upscayl (AI Upscaler)'; Category = 'OssMedia'; WingetId = 'Upscayl.Upscayl'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Upscayl*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osscalibrecalibre'; Name = 'calibre (eBooks)'; Category = 'OssMedia'; WingetId = 'calibre.calibre'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*calibre*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssJoplinJoplin'; Name = 'Joplin Notes'; Category = 'OssMedia'; WingetId = 'Joplin.Joplin'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*JoplinNotes*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssLogseqLogseq'; Name = 'Logseq'; Category = 'OssMedia'; WingetId = 'Logseq.Logseq'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Logseq*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssZettlrZettlr'; Name = 'Zettlr (Markdown)'; Category = 'OssMedia'; WingetId = 'Zettlr.Zettlr'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Zettlr*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssqBittorrentqBittorrent'; Name = 'qBittorrent'; Category = 'OssMedia'; WingetId = 'qBittorrent.qBittorrent'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*qBittorrent*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossytdlpytdlp'; Name = 'yt-dlp (Video Download CLI)'; Category = 'OssMedia'; WingetId = 'yt-dlp.yt-dlp'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ytdlp*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGyanFFmpeg'; Name = 'FFmpeg'; Category = 'OssMedia'; WingetId = 'Gyan.FFmpeg'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FFmpeg*'; TechPack = $false }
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

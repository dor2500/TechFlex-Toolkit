# apps.ps1
# Hybrid Software & Microsoft Store installation engine (OfflineApps first, then winget).
# Expanded v1.3.0 catalog with 35+ verified IT technician, Sysinternals, hardware, network, and rescue tools.

# Icons for TechFlex's own app lists: winstall.app's icon, else the project's own icon on GitHub, its site icon or
# its GitHub organisation logo. 'tfx:<file>' is a TechFlex icon in assets\appicons (tools that have no icon of their own).
$script:TfxAppIcons = @{
    '7zip.7zip' = 'https://api.winstall.app/icons/7zip.7zip.png'
    '9WZDNCRFJ3PZ' = 'https://www.google.com/s2/favicons?domain=microsoft.com&sz=64'
    'Adobe.Acrobat.Reader.64-bit' = 'https://www.google.com/s2/favicons?domain=adobe.com&sz=64'
    'ajeetdsouza.zoxide' = 'tfx:cli.png'
    'Alacritty.Alacritty' = 'https://www.google.com/s2/favicons?domain=alacritty.org&sz=64'
    'DMDE.DataRecovery.GUI' = 'https://api.winstall.app/icons/DMDE.DataRecovery.GUI.png'
    '9N26S50LN705' = 'https://www.google.com/s2/favicons?domain=microsoft.com&sz=64'
    'CleverFiles.DiskDrill' = 'https://api.winstall.app/icons/CleverFiles.DiskDrill.png'
    'Piriform.Recuva' = 'https://api.winstall.app/icons/Piriform.Recuva.png'
    'AltSnap.AltSnap' = 'https://raw.githubusercontent.com/RamonUnch/AltSnap/main/media/AltSnap-128.png'
    'angryziber.AngryIPScanner' = 'https://api.winstall.app/icons/angryziber.AngryIPScanner.png'
    'AntibodySoftware.WizTree' = 'https://api.winstall.app/icons/AntibodySoftware.WizTree.png'
    'AntoineAflalo.SoundSwitch' = 'https://api.winstall.app/icons/AntoineAflalo.SoundSwitch.png'
    'AppFlowy.AppFlowy' = 'https://raw.githubusercontent.com/AppFlowy-IO/AppFlowy/main/frontend/appflowy_flutter/web/icons/Icon-512.png'
    'ar51an.iPerf3' = 'https://www.google.com/s2/favicons?domain=iperf.fr&sz=64'
    'aristocratos.btop4win' = 'tfx:cli.png'
    'astral-sh.uv' = 'https://api.winstall.app/icons/astral-sh.uv.png'
    'Audacity.Audacity' = 'https://api.winstall.app/icons/Audacity.Audacity.png'
    'AutoHotkey.AutoHotkey' = 'https://www.google.com/s2/favicons?domain=autohotkey.com&sz=64'
    'Balena.Etcher' = 'https://api.winstall.app/icons/Balena.Etcher.png'
    'Bitwarden.Bitwarden' = 'https://api.winstall.app/icons/Bitwarden.Bitwarden.png'
    'BleachBit.BleachBit' = 'https://api.winstall.app/icons/BleachBit.BleachBit.png'
    'BlenderFoundation.Blender' = 'https://www.google.com/s2/favicons?domain=blender.org&sz=64'
    'bootandy.dust' = 'tfx:cli.png'
    'Brave.Brave' = 'https://api.winstall.app/icons/Brave.Brave.png'
    'Bruno.Bruno' = 'https://api.winstall.app/icons/Bruno.Bruno.png'
    'BurntSushi.ripgrep.MSVC' = 'tfx:cli.png'
    'calibre.calibre' = 'https://api.winstall.app/icons/calibre.calibre.png'
    'CGSecurity.TestDisk' = 'https://api.winstall.app/icons/CGSecurity.TestDisk.png'
    'CharlesMilette.TranslucentTB' = 'https://github.com/TranslucentTB.png?size=96'
    'Chocolatey.Chocolatey' = 'https://www.google.com/s2/favicons?domain=chocolatey.org&sz=64'
    'chrisant996.Clink' = 'https://raw.githubusercontent.com/chrisant996/clink/master/clink/app/resources/clink.ico'
    'Cisco.ClamAV' = 'https://www.google.com/s2/favicons?domain=clamav.net&sz=64'
    'clsid2.mpc-hc' = 'https://raw.githubusercontent.com/clsid2/mpc-hc/develop/src/mpc-hc/res/icon.ico'
    'CodeSector.TeraCopy' = 'https://api.winstall.app/icons/CodeSector.TeraCopy.png'
    'CPUID.CPU-Z' = 'https://api.winstall.app/icons/CPUID.CPU-Z.png'
    'Cryptomator.Cryptomator' = 'https://api.winstall.app/icons/Cryptomator.Cryptomator.png'
    'CrystalDewWorld.CrystalDiskInfo' = 'https://api.winstall.app/icons/CrystalDewWorld.CrystalDiskInfo.png'
    'CrystalDewWorld.CrystalDiskMark' = 'https://api.winstall.app/icons/CrystalDewWorld.CrystalDiskMark.png'
    'cURL.cURL' = 'https://api.winstall.app/icons/cURL.cURL.png'
    'darktable.darktable' = 'https://api.winstall.app/icons/darktable.darktable.png'
    'DenoLand.Deno' = 'https://api.winstall.app/icons/DenoLand.Deno.png'
    'DigitalScholar.Zotero' = 'https://api.winstall.app/icons/DigitalScholar.Zotero.png'
    'Ditto.Ditto' = 'https://raw.githubusercontent.com/sabrogden/Ditto/master/DittoSetup/appx/ditto.png'
    'dnSpyEx.dnSpy' = 'https://github.com/dnSpyEx.png?size=96'
    'DominikReichl.KeePass' = 'https://api.winstall.app/icons/DominikReichl.KeePass.png'
    'Duplicati.Duplicati' = 'https://api.winstall.app/icons/Duplicati.Duplicati.png'
    'emoacht.Monitorian' = 'https://raw.githubusercontent.com/emoacht/Monitorian/master/Source/Monitorian/Resources/Icons/AppIcon.ico'
    'ente-io.auth-desktop' = 'https://www.google.com/s2/favicons?domain=ente.io&sz=64'
    'Espanso.Espanso' = 'https://api.winstall.app/icons/Espanso.Espanso.png'
    'Eugeny.Tabby' = 'https://api.winstall.app/icons/Eugeny.Tabby.png'
    'eza-community.eza' = 'tfx:cli.png'
    'Fastfetch-cli.Fastfetch' = 'https://github.com/fastfetch-cli.png?size=96'
    'File-New-Project.EarTrumpet' = 'https://github.com/File-New-Project.png?size=96'
    'FilesCommunity.Files' = 'https://www.google.com/s2/favicons?domain=files.community&sz=64'
    'Flameshot.Flameshot' = 'https://api.winstall.app/icons/Flameshot.Flameshot.png'
    'Flow-Launcher.Flow-Launcher' = 'https://www.google.com/s2/favicons?domain=flowlauncher.com&sz=64'
    'Foxit.FoxitReader' = 'https://api.winstall.app/icons/Foxit.FoxitReader.png'
    'FujiApple.Trippy' = 'https://api.winstall.app/icons/FujiApple.Trippy.png'
    'gerardog.gsudo' = 'https://api.winstall.app/icons/gerardog.gsudo.png'
    'GIMP.GIMP.3' = 'https://api.winstall.app/icons/GIMP.GIMP.3.png'
    'Giorgiotani.Peazip' = 'https://api.winstall.app/icons/Giorgiotani.Peazip.png'
    'Git.Git' = 'https://api.winstall.app/icons/Git.Git.png'
    'GitExtensionsTeam.GitExtensions' = 'https://api.winstall.app/icons/GitExtensionsTeam.GitExtensions.png'
    'GitHub.cli' = 'https://www.google.com/s2/favicons?domain=cli.github.com&sz=64'
    'GitHub.GitHubDesktop' = 'https://api.winstall.app/icons/GitHub.GitHubDesktop.png'
    'GlavSoft.TightVNC' = 'https://api.winstall.app/icons/GlavSoft.TightVNC.png'
    'glzr-io.glazewm' = 'https://www.google.com/s2/favicons?domain=glzr.io&sz=64'
    'GnuPG.Gpg4win' = 'https://api.winstall.app/icons/GnuPG.Gpg4win.png'
    'GoLang.Go' = 'https://api.winstall.app/icons/GoLang.Go.png'
    'Google.Chrome' = 'https://api.winstall.app/icons/Google.Chrome.png'
    'Greenshot.Greenshot' = 'https://api.winstall.app/icons/Greenshot.Greenshot.png'
    'Gyan.FFmpeg' = 'https://api.winstall.app/icons/Gyan.FFmpeg.png'
    'HandBrake.HandBrake' = 'https://api.winstall.app/icons/HandBrake.HandBrake.png'
    'HeidiSQL.HeidiSQL' = 'https://api.winstall.app/icons/HeidiSQL.HeidiSQL.png'
    'Helix.Helix' = 'https://api.winstall.app/icons/Helix.Helix.png'
    'Universal-Debloater-Alliance.uad-ng' = 'https://github.com/Universal-Debloater-Alliance.png?size=64'
    'Henry++.MemReduct' = 'https://raw.githubusercontent.com/henrypp/memreduct/master/src/res/100.ico'
    'Henry++.simplewall' = 'https://raw.githubusercontent.com/henrypp/simplewall/master/src/res/100.ico'
    'hluk.CopyQ' = 'https://raw.githubusercontent.com/hluk/CopyQ/master/src/images/icon_256x256.png'
    'IDRIX.VeraCrypt' = 'https://raw.githubusercontent.com/veracrypt/VeraCrypt/master/src/Resources/Icons/VeraCrypt-128x128.png'
    'DuongDieuPhap.ImageGlass' = 'https://www.google.com/s2/favicons?domain=imageglass.org&sz=64'
    'ImageMagick.ImageMagick' = 'https://api.winstall.app/icons/ImageMagick.ImageMagick.png'
    'Inkscape.Inkscape' = 'https://api.winstall.app/icons/Inkscape.Inkscape.png'
    'Insecure.Nmap' = 'https://api.winstall.app/icons/Insecure.Nmap.png'
    'JAMSoftware.TreeSize.Free' = 'https://api.winstall.app/icons/JAMSoftware.TreeSize.Free.png'
    'Jan.Jan' = 'https://api.winstall.app/icons/Jan.Jan.png'
    'JanDeDobbeleer.OhMyPosh' = 'https://api.winstall.app/icons/JanDeDobbeleer.OhMyPosh.png'
    'JesseDuffield.lazygit' = 'tfx:cli.png'
    'JGraph.Draw' = 'https://raw.githubusercontent.com/jgraph/drawio-desktop/dev/build/icon.png'
    'Joplin.Joplin' = 'https://api.winstall.app/icons/Joplin.Joplin.png'
    'jqlang.jq' = 'https://www.google.com/s2/favicons?domain=jqlang.org&sz=64'
    'junegunn.fzf' = 'https://www.google.com/s2/favicons?domain=junegunn.github.io&sz=64'
    'KDE.Filelight' = 'https://api.winstall.app/icons/KDE.Filelight.png'
    'KDE.Kate' = 'https://api.winstall.app/icons/KDE.Kate.png'
    'KDE.Kdenlive' = 'https://api.winstall.app/icons/KDE.Kdenlive.png'
    'KDE.Krita' = 'https://api.winstall.app/icons/KDE.Krita.png'
    'KDE.Okular' = 'https://api.winstall.app/icons/KDE.Okular.png'
    'KeePassXCTeam.KeePassXC' = 'https://api.winstall.app/icons/KeePassXCTeam.KeePassXC.png'
    'Kitware.CMake' = 'https://api.winstall.app/icons/Kitware.CMake.png'
    'Klocman.BulkCrapUninstaller' = 'https://api.winstall.app/icons/Klocman.BulkCrapUninstaller.png'
    'Kopia.KopiaUI' = 'https://www.google.com/s2/favicons?domain=kopia.io&sz=64'
    'LibreHardwareMonitor.LibreHardwareMonitor' = 'https://github.com/LibreHardwareMonitor.png?size=96'
    'LibreWolf.LibreWolf' = 'https://api.winstall.app/icons/LibreWolf.LibreWolf.png'
    'LizardByte.Sunshine' = 'https://raw.githubusercontent.com/LizardByte/Sunshine/master/sunshine.png'
    'LocalSend.LocalSend' = 'https://api.winstall.app/icons/LocalSend.LocalSend.png'
    'Logseq.Logseq' = 'https://api.winstall.app/icons/Logseq.Logseq.png'
    'lostindark.DriverStoreExplorer' = 'https://raw.githubusercontent.com/lostindark/DriverStoreExplorer/master/Rapr/icon.ico'
    'M2Team.NanaZip' = 'https://github.com/M2Team.png?size=96'
    'Devolutions.UniGetUI' = 'https://www.google.com/s2/favicons?domain=marticliment.com&sz=64'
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
    'MoonlightGameStreamingProject.Moonlight' = 'https://api.winstall.app/icons/MoonlightGameStreamingProject.Moonlight.png'
    'Mozilla.Firefox' = 'https://api.winstall.app/icons/Mozilla.Firefox.png'
    'Mozilla.Thunderbird' = 'https://api.winstall.app/icons/Mozilla.Thunderbird.png'
    'mRemoteNG.mRemoteNG' = 'https://www.google.com/s2/favicons?domain=mremoteng.org&sz=64'
    'mtkennerly.ludusavi' = 'https://raw.githubusercontent.com/mtkennerly/ludusavi/master/assets/icon.png'
    'MullvadVPN.MullvadVPN' = 'https://api.winstall.app/icons/MullvadVPN.MullvadVPN.png'
    'Musescore.Musescore' = 'https://api.winstall.app/icons/Musescore.Musescore.png'
    'Neovim.Neovim' = 'https://api.winstall.app/icons/Neovim.Neovim.png'
    'Netbird.Netbird' = 'https://api.winstall.app/icons/Netbird.Netbird.png'
    'Nextcloud.NextcloudDesktop' = 'https://api.winstall.app/icons/Nextcloud.NextcloudDesktop.png'
    'NickeManarin.ScreenToGif' = 'https://api.winstall.app/icons/NickeManarin.ScreenToGif.png'
    'Nikse.SubtitleEdit' = 'https://api.winstall.app/icons/Nikse.SubtitleEdit.png'
    'Nilesoft.Shell' = 'https://api.winstall.app/icons/Nilesoft.Shell.png'
    'NirSoft.BlueScreenView' = 'https://api.winstall.app/icons/NirSoft.BlueScreenView.png'
    'NirSoft.TcpLogView' = 'https://www.google.com/s2/favicons?domain=nirsoft.net&sz=64'
    'NirSoft.USBDeview' = 'https://api.winstall.app/icons/NirSoft.USBDeview.png'
    'NirSoft.WifiInfoView' = 'https://api.winstall.app/icons/NirSoft.WifiInfoView.png'
    'nomic.gpt4all' = 'https://www.google.com/s2/favicons?domain=nomic.ai&sz=64'
    'Notepad++.Notepad++' = 'https://api.winstall.app/icons/Notepad++.Notepad++.png'
    'OBSProject.OBSStudio' = 'https://api.winstall.app/icons/OBSProject.OBSStudio.png'
    'OCBase.OCCT.Personal' = 'https://api.winstall.app/icons/OCBase.OCCT.Personal.png'
    'Ollama.Ollama' = 'https://api.winstall.app/icons/Ollama.Ollama.png'
    'OnionShare.OnionShare' = 'https://api.winstall.app/icons/OnionShare.OnionShare.png'
    'ONLYOFFICE.DesktopEditors' = 'https://api.winstall.app/icons/ONLYOFFICE.DesktopEditors.png'
    'Open-Shell.Open-Shell-Menu' = 'https://github.com/Open-Shell.png?size=96'
    'namazso.OpenHashTab' = 'https://raw.githubusercontent.com/namazso/OpenHashTab/master/OpenHashTab/OpenHashTab/icons/icon.png'
    'OpenJS.NodeJS.LTS' = 'https://api.winstall.app/icons/OpenJS.NodeJS.LTS.png'
    'OpenRGB.OpenRGB' = 'https://api.winstall.app/icons/OpenRGB.OpenRGB.png'
    'OpenVPNTechnologies.OpenVPN' = 'https://api.winstall.app/icons/OpenVPNTechnologies.OpenVPN.png'
    'OpenWhisperSystems.Signal' = 'https://api.winstall.app/icons/OpenWhisperSystems.Signal.png'
    'Oracle.VirtualBox' = 'https://api.winstall.app/icons/Oracle.VirtualBox.png'
    'Oven-sh.Bun' = 'https://api.winstall.app/icons/Oven-sh.Bun.png'
    'PDFsam.PDFsam' = 'https://api.winstall.app/icons/PDFsam.PDFsam.png'
    'Pinta.Pinta' = 'https://raw.githubusercontent.com/PintaProject/Pinta/master/Pinta.Resources/icons/hicolor/96x96/apps/com.github.PintaProject.Pinta.png'
    'Proton.ProtonVPN' = 'https://api.winstall.app/icons/Proton.ProtonVPN.png'
    'Pulsar-Edit.Pulsar' = 'https://raw.githubusercontent.com/pulsar-edit/pulsar/master/resources/icons/256x256.png'
    'PuTTY.PuTTY' = 'https://api.winstall.app/icons/PuTTY.PuTTY.png'
    'Python.Python.3.13' = 'https://api.winstall.app/icons/Python.Python.3.13.png'
    'qarmin.czkawka.gui' = 'https://raw.githubusercontent.com/qarmin/czkawka/master/czkawka_gui/icons/icon_about.png'
    'qBittorrent.qBittorrent' = 'https://api.winstall.app/icons/qBittorrent.qBittorrent.png'
    'QL-Win.QuickLook' = 'https://raw.githubusercontent.com/QL-Win/QuickLook/master/QuickLook.Appx/Images/Square44x44Logo.targetsize-256.png'
    'Rainmeter.Rainmeter' = 'https://api.winstall.app/icons/Rainmeter.Rainmeter.png'
    'RamenSoftware.Windhawk' = 'https://api.winstall.app/icons/RamenSoftware.Windhawk.png'
    'Teraskull.PyDebloatX' = 'tfx:tweak.png'
    'RARLab.WinRAR' = 'https://api.winstall.app/icons/RARLab.WinRAR.png'
    'RawTherapee.RawTherapee' = 'https://api.winstall.app/icons/RawTherapee.RawTherapee.png'
    'Rclone.Rclone' = 'https://api.winstall.app/icons/Rclone.Rclone.png'
    'REALiX.HWiNFO' = 'https://www.google.com/s2/favicons?domain=hwinfo.com&sz=64'
    'RedHat.Podman-Desktop' = 'https://www.google.com/s2/favicons?domain=podman-desktop.io&sz=64'
    'Rem0o.FanControl' = 'https://api.winstall.app/icons/Rem0o.FanControl.png'
    'restic.restic' = 'https://www.google.com/s2/favicons?domain=restic.net&sz=64'
    'RevoUninstaller.RevoUninstaller' = 'https://api.winstall.app/icons/RevoUninstaller.RevoUninstaller.png'
    'rocksdanister.LivelyWallpaper' = 'https://www.google.com/s2/favicons?domain=rocksdanister.com&sz=64'
    'Rufus.Rufus' = 'https://api.winstall.app/icons/Rufus.Rufus.png'
    'Rustlang.Rustup' = 'https://api.winstall.app/icons/Rustlang.Rustup.png'
    'Safing.Portmaster' = 'https://api.winstall.app/icons/Safing.Portmaster.png'
    'schollz.croc' = 'https://raw.githubusercontent.com/schollz/croc/main/web/public/branding/croc-head-favicon-256.png'
    'ShareX.ShareX' = 'https://api.winstall.app/icons/ShareX.ShareX.png'
    'sharkdp.bat' = 'tfx:cli.png'
    'sharkdp.fd' = 'tfx:cli.png'
    'sharkdp.hyperfine' = 'tfx:cli.png'
    'smartmontools.smartmontools' = 'https://github.com/smartmontools.png?size=96'
    'SoftwareFreedomConservancy.QEMU' = 'https://api.winstall.app/icons/SoftwareFreedomConservancy.QEMU.png'
    'Starship.Starship' = 'https://api.winstall.app/icons/Starship.Starship.png'
    'SumatraPDF.SumatraPDF' = 'https://www.google.com/s2/favicons?domain=sumatrapdfreader.org&sz=64'
    'SUSE.RancherDesktop' = 'https://api.winstall.app/icons/SUSE.RancherDesktop.png'
    'Syncthing.Syncthing' = 'https://www.google.com/s2/favicons?domain=syncthing.net&sz=64'
    'SyncTrayzor.SyncTrayzor' = 'https://github.com/syncthing.png?size=96'
    'Tailscale.Tailscale' = 'https://api.winstall.app/icons/Tailscale.Tailscale.png'
    'Ray-lea.Argus' = 'https://github.com/Ray-lea.png?size=96'
    'Deskflow.Deskflow' = 'https://github.com/deskflow.png?size=96'
    'MrKaran.Doggo' = 'tfx:cli.png'
    'orf.gping' = 'tfx:cli.png'
    'henrygd.beszel-agent' = 'tfx:cli.png'
    'NirSoft.BatteryInfoView' = 'tfx:cli.png'
    'TechPowerUp.NVCleanstall' = 'tfx:cli.png'
    'BitSum.ParkControl' = 'tfx:cli.png'
    'FiloSottile.age' = 'tfx:cli.png'
    'jedisct1.minisign' = 'tfx:cli.png'
    'SecretsOPerationS.SOPS' = 'tfx:cli.png'
    'horsicq.DIE-engine' = 'tfx:cli.png'
    'Yubico.Authenticator' = 'tfx:cli.png'
    'sxyazi.yazi' = 'tfx:cli.png'
    'JesseDuffield.Lazydocker' = 'tfx:cli.png'
    'dandavison.delta' = 'tfx:cli.png'
    'Nushell.Nushell' = 'tfx:cli.png'
    'JohnMacFarlane.Pandoc' = 'tfx:cli.png'
    'twpayne.chezmoi' = 'tfx:cli.png'
    'memstechtips.Winhance' = 'tfx:cli.png'
    'TeamSophia.SophiaScript' = 'tfx:cli.png'
    'GlennDelahoy.SnappyDriverInstallerOrigin' = 'tfx:cli.png'
    'HiBitSoftware.HiBitUninstaller' = 'tfx:cli.png'
    'AlexanderShaduri.GSmartControl' = 'tfx:cli.png'
    'AndyFul.ConfigureDefender' = 'tfx:cli.png'
    'DNSCrypt.dnscrypt-proxy' = 'tfx:cli.png'
    'AdGuard.AdGuardHome' = 'tfx:cli.png'
    'ZeroTier.ZeroTierOne' = 'tfx:cli.png'
    'kingToolbox.WindTerm' = 'tfx:cli.png'
    'Romanitho.Winget-AutoUpdate' = 'tfx:cli.png'
    'topgrade-rs.topgrade' = 'tfx:cli.png'
    'Veeam.VeeamAgent' = 'tfx:cli.png'
    'VirusTotal.YARA-X' = 'tfx:cli.png'
    'Resplendence.LatencyMon' = 'tfx:cli.png'
    'SoftPerfect.NetworkScanner' = 'tfx:cli.png'
    'NetSetMan.NetSetMan' = 'tfx:cli.png'
    'Yubico.YubikeyManager' = 'tfx:cli.png'
    'NirSoft.LastActivityView' = 'tfx:cli.png'
    'NirSoft.USBLogView' = 'tfx:cli.png'
    'NirSoft.NetRouteView' = 'tfx:cli.png'
    'NirSoft.NetworkOpenedFiles' = 'tfx:cli.png'
    'NirSoft.AdvancedRun' = 'tfx:cli.png'
    'NirSoft.RegistryChangesView' = 'tfx:cli.png'
    'NirSoft.ShellMenuView' = 'tfx:cli.png'
    'NirSoft.IPNetInfo' = 'tfx:cli.png'
    'NirSoft.WakeMeOnLan' = 'tfx:cli.png'
    'NirSoft.SimpleProgramDebugger' = 'tfx:cli.png'
    'NirSoft.InstalledPackagesView' = 'tfx:cli.png'
    'NirSoft.UninstallView' = 'tfx:cli.png'
    'NirSoft.WhatIsHang' = 'tfx:cli.png'
    'NirSoft.AppCrashView' = 'tfx:cli.png'
    'NirSoft.FullEventLogView' = 'tfx:cli.png'
    'TeamViewer.TeamViewer' = 'https://api.winstall.app/icons/TeamViewer.TeamViewer.png'
    'TechPowerUp.GPU-Z' = 'https://api.winstall.app/icons/TechPowerUp.GPU-Z.png'
    'TheDocumentFoundation.LibreOffice' = 'https://api.winstall.app/icons/TheDocumentFoundation.LibreOffice.png'
    'TigerVNC.TigerVNC' = 'https://api.winstall.app/icons/TigerVNC.TigerVNC.png'
    'TorProject.TorBrowser' = 'https://api.winstall.app/icons/TorProject.TorBrowser.png'
    'TortoiseGit.TortoiseGit' = 'https://api.winstall.app/icons/TortoiseGit.TortoiseGit.png'
    'undergroundwires.privacy.sexy' = 'https://www.google.com/s2/favicons?domain=privacy.sexy&sz=64'
    'Upscayl.Upscayl' = 'https://api.winstall.app/icons/Upscayl.Upscayl.png'
    'valinet.ExplorerPatcher' = 'tfx:tweak.png'
    'Ventoy.Ventoy' = 'https://api.winstall.app/icons/Ventoy.Ventoy.png'
    'VideoLAN.VLC' = 'https://api.winstall.app/icons/VideoLAN.VLC.png'
    'voidtools.Everything' = 'https://api.winstall.app/icons/voidtools.Everything.png'
    'VSCodium.VSCodium' = 'https://api.winstall.app/icons/VSCodium.VSCodium.png'
    'Wagnardsoft.DisplayDriverUninstaller' = 'https://api.winstall.app/icons/Wagnardsoft.DisplayDriverUninstaller.png'
    'WerWolv.ImHex' = 'https://www.google.com/s2/favicons?domain=imhex.werwolv.net&sz=64'
    'wez.wezterm' = 'https://api.winstall.app/icons/wez.wezterm.png'
    'WinDirStat.WinDirStat' = 'https://www.google.com/s2/favicons?domain=windirstat.net&sz=64'
    'WinMerge.WinMerge' = 'https://api.winstall.app/icons/WinMerge.WinMerge.png'
    'WinSCP.WinSCP' = 'https://api.winstall.app/icons/WinSCP.WinSCP.png'
    'WinsiderSS.SystemInformer' = 'https://api.winstall.app/icons/WinsiderSS.SystemInformer.png'
    'WireGuard.WireGuard' = 'https://api.winstall.app/icons/WireGuard.WireGuard.png'
    'WiresharkFoundation.Wireshark' = 'https://api.winstall.app/icons/WiresharkFoundation.Wireshark.png'
    'x64dbg.x64dbg' = 'https://www.google.com/s2/favicons?domain=x64dbg.com&sz=64'
    'xanderfrangos.twinkletray' = 'https://www.google.com/s2/favicons?domain=twinkletray.com&sz=64'
    'XBMCFoundation.Kodi' = 'https://api.winstall.app/icons/XBMCFoundation.Kodi.png'
    'Xournal++.Xournal++' = 'https://api.winstall.app/icons/Xournal++.Xournal++.png'
    'yt-dlp.yt-dlp' = 'https://github.com/yt-dlp.png?size=96'
    'ZedIndustries.Zed' = 'https://api.winstall.app/icons/ZedIndustries.Zed.png'
    'Zettlr.Zettlr' = 'https://api.winstall.app/icons/Zettlr.Zettlr.png'
    'rcmaehl.WhyNotWin11' = 'https://api.winstall.app/icons/rcmaehl.WhyNotWin11.png'
    'Cyanfish.NAPS2' = 'https://api.winstall.app/icons/Cyanfish.NAPS2.png'
    'Genymobile.scrcpy' = 'https://api.winstall.app/icons/Genymobile.scrcpy.png'
    'Google.PlatformTools' = 'https://api.winstall.app/icons/Google.PlatformTools.png'
    'SSHFS-Win.SSHFS-Win' = 'https://api.winstall.app/icons/SSHFS-Win.SSHFS-Win.png'
    'Microsoft.DiskSpd' = 'https://api.winstall.app/icons/Microsoft.DiskSpd.png'
    'Cloudflare.cloudflared' = 'https://api.winstall.app/icons/Cloudflare.cloudflared.png'
    'Anchore.Syft' = 'https://api.winstall.app/icons/Anchore.Syft.png'
    'Sigstore.Cosign' = 'https://api.winstall.app/icons/Sigstore.Cosign.png'
    'Gitleaks.Gitleaks' = 'https://api.winstall.app/icons/Gitleaks.Gitleaks.png'
    'MHNexus.HxD' = 'https://api.winstall.app/icons/MHNexus.HxD.png'
    'muesli.duf' = 'https://api.winstall.app/icons/muesli.duf.png'
    'zyedidia.micro' = 'https://api.winstall.app/icons/zyedidia.micro.png'
    'OliverBetz.ExifTool' = 'https://api.winstall.app/icons/OliverBetz.ExifTool.png'
    'aria2.aria2' = 'https://api.winstall.app/icons/aria2.aria2.png'
    'Microsoft.Sysinternals.Handle' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.Handle.png'
    'Microsoft.Sysinternals.Sigcheck' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.Sigcheck.png'
    'Microsoft.Sysinternals.ZoomIt' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.ZoomIt.png'
    'Microsoft.Sysinternals.BGInfo' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.BGInfo.png'
    'Microsoft.Sysinternals.RDCMan' = 'https://api.winstall.app/icons/Microsoft.Sysinternals.RDCMan.png'
    'UweSieber.UsbTreeView' = 'https://api.winstall.app/icons/UweSieber.UsbTreeView.png'
    'KDE.KDEConnect' = 'https://api.winstall.app/icons/KDE.KDEConnect.png'
    'Famatech.AdvancedIPScanner' = 'https://api.winstall.app/icons/Famatech.AdvancedIPScanner.png'
    'AquaSecurity.Trivy' = 'https://api.winstall.app/icons/AquaSecurity.Trivy.png'
    'FiloSottile.mkcert' = 'https://api.winstall.app/icons/FiloSottile.mkcert.png'
    'osquery.osquery' = 'https://api.winstall.app/icons/osquery.osquery.png'
    'Sandboxie.Plus' = 'https://api.winstall.app/icons/Sandboxie.Plus.png'
    'DuckDB.cli' = 'https://api.winstall.app/icons/DuckDB.cli.png'
    'Wilfred.difftastic' = 'https://api.winstall.app/icons/Wilfred.difftastic.png'
    'Clement.bottom' = 'https://api.winstall.app/icons/Clement.bottom.png'
    'dail8859.NotepadNext' = 'https://api.winstall.app/icons/dail8859.NotepadNext.png'
    'Casey.Just' = 'https://api.winstall.app/icons/Casey.Just.png'
    'DBBrowserForSQLite.DBBrowserForSQLite' = 'https://api.winstall.app/icons/DBBrowserForSQLite.DBBrowserForSQLite.png'
    'Typst.Typst' = 'https://api.winstall.app/icons/Typst.Typst.png'
    'MoritzBunkus.MKVToolNix' = 'https://api.winstall.app/icons/MoritzBunkus.MKVToolNix.png'
    'FarManager.FarManager' = 'https://api.winstall.app/icons/FarManager.FarManager.png'
    'ksnip.ksnip' = 'https://api.winstall.app/icons/ksnip.ksnip.png'
    'RaspberryPiFoundation.RaspberryPiImager' = 'https://api.winstall.app/icons/RaspberryPiFoundation.RaspberryPiImager.png'
    'icsharpcode.ILSpy' = 'https://api.winstall.app/icons/icsharpcode.ILSpy.png'
    'Microsoft.WinDbg' = 'https://api.winstall.app/icons/Microsoft.WinDbg.png'
    'JRSoftware.InnoSetup' = 'https://api.winstall.app/icons/JRSoftware.InnoSetup.png'
    'NSIS.NSIS' = 'https://api.winstall.app/icons/NSIS.NSIS.png'
    'StirlingTools.StirlingPDF' = 'https://api.winstall.app/icons/StirlingTools.StirlingPDF.png'
    'MediaArea.MediaInfo.GUI' = 'https://api.winstall.app/icons/MediaArea.MediaInfo.GUI.png'
    'JernejSimoncic.Wget' = 'https://api.winstall.app/icons/JernejSimoncic.Wget.png'
    'CPUID.HWMonitor' = 'https://api.winstall.app/icons/CPUID.HWMonitor.png'
    'Intel.IntelDriverAndSupportAssistant' = 'https://api.winstall.app/icons/Intel.IntelDriverAndSupportAssistant.png'
    'Seagate.SeaTools' = 'https://api.winstall.app/icons/Seagate.SeaTools.png'
    'HP.ImageAssistant' = 'https://api.winstall.app/icons/HP.ImageAssistant.png'
    'Dell.CommandUpdate.Universal' = 'https://api.winstall.app/icons/Dell.CommandUpdate.Universal.png'
    'Lenovo.SystemUpdate' = 'https://api.winstall.app/icons/Lenovo.SystemUpdate.png'
    'Microsoft.Edge' = 'https://api.winstall.app/icons/Microsoft.Edge.png'
    'CodecGuide.K-LiteCodecPack.Standard' = 'https://api.winstall.app/icons/CodecGuide.K-LiteCodecPack.Standard.png'
    'Spotify.Spotify' = 'https://api.winstall.app/icons/Spotify.Spotify.png'
    'Zoom.Zoom' = 'https://api.winstall.app/icons/Zoom.Zoom.png'
    'Microsoft.Teams' = 'https://api.winstall.app/icons/Microsoft.Teams.png'
    '9NKSQGP7F2NH' = 'https://www.google.com/s2/favicons?domain=whatsapp.com&sz=64'
    'Telegram.TelegramDesktop' = 'https://api.winstall.app/icons/Telegram.TelegramDesktop.png'
    'Discord.Discord' = 'https://api.winstall.app/icons/Discord.Discord.png'
    'TimKosse.FileZilla.Client' = 'https://www.google.com/s2/favicons?domain=filezilla-project.org&sz=64'
    'Valve.Steam' = 'https://api.winstall.app/icons/Valve.Steam.png'
    'Malwarebytes.Malwarebytes' = 'https://api.winstall.app/icons/Malwarebytes.Malwarebytes.png'
    'EclipseAdoptium.Temurin.21.JRE' = 'https://api.winstall.app/icons/EclipseAdoptium.Temurin.21.JRE.png'
    'Microsoft.DotNet.DesktopRuntime.8' = 'https://api.winstall.app/icons/Microsoft.DotNet.DesktopRuntime.8.png'
    'Microsoft.VCRedist.2015+.x64' = 'https://api.winstall.app/icons/Microsoft.VCRedist.2015%2B.x64.png'
}

# One short line per app for the cards, in both languages.
$script:TfxAppDesc = @{
    '9WZDNCRFJ3PZ' = @('פורטל החברה של Intune לניהול מכשירים', 'Intune Company Portal for managed PCs')
    'Adobe.Acrobat.Reader.64-bit' = @('קורא PDF הרשמי של Adobe', 'The official Adobe PDF reader')
    'Microsoft.Sysinternals.Suite' = @('כל כלי האבחון של Sysinternals בחבילה אחת', 'Every Sysinternals diagnostic tool in one pack')
    'Microsoft.Sysinternals.ProcessExplorer' = @('מנהל משימות מתקדם: תהליכים, DLL וידיות', 'Advanced Task Manager: processes, DLLs, handles')
    'Microsoft.Sysinternals.Autoruns' = @('כל מה שעולה עם Windows, ומה אפשר לכבות', 'Everything that starts with Windows')
    'Microsoft.Sysinternals.TCPView' = @('חיבורי רשת פתוחים לפי תוכנה, בזמן אמת', 'Live network connections per program')
    'Microsoft.Sysinternals.RAMMap' = @('לאן הולך הזיכרון (RAM) במחשב', 'Where your RAM is actually going')
    'Microsoft.Sysinternals.ProcessMonitor' = @('מעקב אחרי קבצים, רישום ותהליכים בזמן אמת', 'Live file, registry and process activity')
    'Microsoft.Sysinternals.Sysmon' = @('רישום אירועי אבטחה מפורט ליומן Windows', 'Detailed security event logging')
    'NirSoft.BlueScreenView' = @('מציג קריסות מסך כחול ואיזה דרייבר אשם', 'Shows blue-screen crashes and the driver behind them')
    'NirSoft.WifiInfoView' = @('סורק רשתות Wi-Fi: עוצמה, ערוץ והצפנה', 'Wi-Fi scanner: signal, channel, security')
    'NirSoft.TcpLogView' = @('יומן חיבורי רשת שנפתחו ונסגרו, לפי תוכנה', 'Log of network connections opened and closed, per program')
    'NirSoft.USBDeview' = @('כל התקני ה-USB שחוברו אי פעם', 'Every USB device ever connected')
    'lostindark.DriverStoreExplorer' = @('ניקוי דרייברים ישנים ממאגר הדרייברים', 'Clean old drivers out of the driver store')
    'Wagnardsoft.DisplayDriverUninstaller' = @('הסרה נקייה של דרייבר כרטיס מסך', 'Clean removal of graphics drivers')
    'CrystalDewWorld.CrystalDiskInfo' = @('בריאות וטמפרטורה של הדיסקים (SMART)', 'Disk health and temperature (SMART)')
    'REALiX.HWiNFO' = @('מידע מלא על החומרה וחיישנים בזמן אמת', 'Full hardware info and live sensors')
    'CPUID.CPU-Z' = @('פרטי מעבד, לוח אם וזיכרון', 'CPU, motherboard and memory details')
    'TechPowerUp.GPU-Z' = @('פרטי כרטיס המסך וחיישנים', 'Graphics card details and sensors')
    'OCBase.OCCT.Personal' = @('מבחן עומס ויציבות למעבד, זיכרון וספק', 'Stress and stability test for CPU, RAM, PSU')
    'AntibodySoftware.WizTree' = @('מה תופס מקום בדיסק, תוך שניות', 'What fills your disk, in seconds')
    'JAMSoftware.TreeSize.Free' = @('גודל תיקיות כעץ, למצוא מה תופס מקום', 'Folder sizes as a tree')
    'Rufus.Rufus' = @('יצירת דיסק און קי להתקנת Windows', 'Make bootable Windows USB drives')
    'Ventoy.Ventoy' = @('דיסק און קי אחד עם הרבה קבצי ISO', 'One USB stick, many ISO files')
    'WiresharkFoundation.Wireshark' = @('הקלטה וניתוח של תעבורת רשת', 'Capture and analyse network traffic')
    'Insecure.Nmap' = @('סריקת רשת: מכשירים ופורטים פתוחים', 'Network scan: devices and open ports')
    'angryziber.AngryIPScanner' = @('סורק IP מהיר לכל המכשירים ברשת', 'Fast IP scanner for your network')
    'WinSCP.WinSCP' = @('העברת קבצים ב-SFTP, FTP ו-SCP', 'File transfer over SFTP, FTP, SCP')
    'PuTTY.PuTTY' = @('לקוח SSH וטלנט קלאסי', 'Classic SSH and Telnet client')
    'Mobatek.MobaXterm' = @('מסוף SSH עם X11, SFTP וכלים לטכנאים', 'SSH terminal with X11, SFTP and more')
    'TeamViewer.TeamViewer' = @('שליטה מרחוק ותמיכה', 'Remote control and support')
    'Tailscale.Tailscale' = @('רשת פרטית בין כל המכשירים שלך', 'Private network between all your devices')
    'Ray-lea.Argus' = @('מנהל משימות מודרני עם היסטוריה, SMART ומי נועל קובץ', 'Modern task manager with history, SMART and file-lock finder')
    'Deskflow.Deskflow' = @('מקלדת ועכבר אחד לכמה מחשבים ברשת מקומית', 'One keyboard and mouse for several PCs on your LAN')
    'MrKaran.Doggo' = @('לקוח DNS מודרני עם DoH ו-JSON', 'Modern DNS client with DoH and JSON')
    'orf.gping' = @('פינג עם גרף חי לכמה יעדים', 'Ping with a live graph for several targets')
    'henrygd.beszel-agent' = @('סוכן ניטור שרתים קל', 'Lightweight server monitoring agent')
    'NirSoft.BatteryInfoView' = @('בריאות סוללה, שחיקה ומחזורים', 'Battery health, wear and cycles')
    'TechPowerUp.NVCleanstall' = @('דרייבר NVIDIA נקי בלי תוספות', 'Clean NVIDIA driver without extras')
    'BitSum.ParkControl' = @('בקרת Core Parking ותוכניות חשמל', 'Core parking and power plan control')
    'FiloSottile.age' = @('הצפנת קובץ בפקודה אחת', 'Encrypt a file in one command')
    'jedisct1.minisign' = @('חתימה ואימות קבצים', 'Sign and verify files')
    'SecretsOPerationS.SOPS' = @('הצפנת סודות ב-YAML ו-JSON', 'Encrypt secrets in YAML and JSON')
    'horsicq.DIE-engine' = @('זיהוי סוג קובץ ופאקר בלי להריץ', 'Identify file type and packer without running it')
    'Yubico.Authenticator' = @('ניהול YubiKey ו-TOTP', 'Manage YubiKey and TOTP')
    'sxyazi.yazi' = @('מנהל קבצים בטרמינל עם תצוגה מקדימה', 'Terminal file manager with previews')
    'JesseDuffield.Lazydocker' = @('ממשק טרמינל ל-Docker', 'Terminal UI for Docker')
    'dandavison.delta' = @('הבדלי Git עם הדגשת תחביר', 'Git diffs with syntax highlighting')
    'Nushell.Nushell' = @('מסוף שמציג פלט כטבלאות מסודרות', 'Structured-data shell with tables')
    'JohnMacFarlane.Pandoc' = @('המרת מסמכים בין פורמטים', 'Convert documents between formats')
    'twpayne.chezmoi' = @('ניהול dotfiles בין מחשבים', 'Manage dotfiles across PCs')
    'memstechtips.Winhance' = @('דיבלוט, הגדרות ו-ISO מותאם - זהירות בהסרת Edge/OneDrive', 'Debloat, settings and custom ISO - careful removing Edge/OneDrive')
    'TeamSophia.SophiaScript' = @('150+ שיפורי Windows עם שחזור - מתקדם', '150+ Windows tweaks with restore - advanced')
    'GlennDelahoy.SnappyDriverInstallerOrigin' = @('דרייברים אופליין מ-USB - דרייבר שגוי עלול לגרום ל-BSOD', 'Offline drivers from USB - wrong driver can BSOD')
    'HiBitSoftware.HiBitUninstaller' = @('הסרה מלאה בכמות - לא לגעת ב-registry cleaner', 'Batch/forced uninstall - skip the registry cleaner')
    'AlexanderShaduri.GSmartControl' = @('ממשק גרפי לבדיקות SMART לדיסקים', 'GUI for disk SMART tests')
    'AndyFul.ConfigureDefender' = @('חיזוק Defender ו-ASR - פריסט MAX עלול לשבור דברים', 'Harden Defender/ASR - MAX preset can break things')
    'DNSCrypt.dnscrypt-proxy' = @('DNS מוצפן מקומי - שים לב ל-rollback של DNS', 'Local encrypted DNS - note the DNS rollback')
    'AdGuard.AdGuardHome' = @('סינון DNS לכל הרשת - שירות פורט 53', 'Network-wide DNS filtering - port 53 service')
    'ZeroTier.ZeroTierOne' = @('רשת LAN וירטואלית בין מחשבים מרוחקים', 'Virtual LAN between remote PCs')
    'kingToolbox.WindTerm' = @('SSH, SFTP, Serial ו-Telnet במסוף אחד', 'SSH, SFTP, Serial and Telnet in one terminal')
    'Romanitho.Winget-AutoUpdate' = @('עדכוני winget אוטומטיים כ-SYSTEM - רק אם בטוח', 'Automatic winget updates as SYSTEM - opt-in only')
    'topgrade-rs.topgrade' = @('מעדכן winget, Scoop, Cargo ועוד - הרץ dry-run קודם', 'Updates winget, Scoop, Cargo and more - dry-run first')
    'Veeam.VeeamAgent' = @('גיבוי אימג׳ מלא ושחזור bare-metal - התקנה כבדה', 'Full image backup and bare-metal restore - heavy install')
    'VirusTotal.YARA-X' = @('סריקת קבצים בחוקי YARA בלי להריץ אותם', 'Scan files with YARA rules without running them')
    'Resplendence.LatencyMon' = @('איתור דרייבר שגורם לקפיצות אודיו ו-DPC', 'Find the driver causing audio/DPC spikes')
    'SoftPerfect.NetworkScanner' = @('סריקת LAN: פורטים, SNMP, WMI - חינם עד 10 מכשירים', 'LAN audit: ports, SNMP, WMI - free up to 10 devices')
    'NetSetMan.NetSetMan' = @('פרופילי IP/DNS למעבר מהיר בין רשתות', 'IP/DNS profiles for fast network switching')
    'Yubico.YubikeyManager' = @('הגדרת YubiKey: PIV, FIDO ו-OTP', 'Configure YubiKey: PIV, FIDO and OTP')
    'NirSoft.LastActivityView' = @('מה קרה במחשב לאחרונה: קבצים, תוכנות, כניסות', 'Recent PC activity: files, apps, logons')
    'NirSoft.USBLogView' = @('יומן חיבור וניתוק התקני USB', 'USB device plug/unplug log')
    'NirSoft.NetRouteView' = @('טבלת הניתוב של Windows בממשק נוח', 'Windows routing table in a friendly GUI')
    'NirSoft.NetworkOpenedFiles' = @('קבצים פתוחים דרך שיתופי רשת', 'Files opened over network shares')
    'NirSoft.AdvancedRun' = @('הרצת תוכנה כמשתמש אחר, SYSTEM או עם עדיפות', 'Run a program as another user, SYSTEM or priority')
    'NirSoft.RegistryChangesView' = @('מה השתנה ברישום בין שתי תמונות מצב', 'Registry changes between two snapshots')
    'NirSoft.ShellMenuView' = @('ניהול פריטי תפריט קליק ימני', 'Manage right-click context menu items')
    'NirSoft.IPNetInfo' = @('פרטי בעלות ומיקום של כתובת IP', 'IP address ownership and location info')
    'NirSoft.WakeMeOnLan' = @('הערת מחשבים ברשת עם Wake-on-LAN', 'Wake PCs on the LAN with Wake-on-LAN')
    'NirSoft.SimpleProgramDebugger' = @('איזה DLL או קובץ חסר לתוכנה שלא עולה', 'Which DLL/file a failing program is missing')
    'NirSoft.InstalledPackagesView' = @('כל חבילות ה-MSI וה-Store המותקנות', 'Every installed MSI and Store package')
    'NirSoft.UninstallView' = @('רשימת תוכנות מותקנות עם ייצוא והסרה', 'Installed programs list with export and uninstall')
    'NirSoft.WhatIsHang' = @('למה תוכנה תקועה ולא מגיבה', 'Why a program is hung and not responding')
    'NirSoft.AppCrashView' = @('דוחות קריסת אפליקציות ממערכת Windows', 'Application crash reports from Windows')
    'NirSoft.FullEventLogView' = @('יומן אירועים מלא עם חיפוש וייצוא', 'Full event log with search and export')
    'WireGuard.WireGuard' = @('VPN מהיר ופשוט', 'Fast, simple VPN')
    'OpenVPNTechnologies.OpenVPN' = @('לקוח VPN לחיבור לרשת העבודה', 'VPN client for work networks')
    'ar51an.iPerf3' = @('בדיקת מהירות בין שני מחשבים ברשת', 'Speed test between two PCs')
    'Microsoft.PowerToys' = @('כלי עזר של Microsoft: חלונות, קיצורים ועוד', 'Microsoft''s utilities: windows, shortcuts, more')
    'Microsoft.WindowsTerminal' = @('המסוף המודרני של Windows עם לשוניות', 'Modern tabbed Windows terminal')
    'Microsoft.PowerShell' = @('הגרסה החדשה של PowerShell', 'The newest PowerShell')
    'Devolutions.UniGetUI' = @('ממשק גרפי ל-winget ולשאר מנהלי החבילות', 'A GUI for winget and other package managers')
    'Universal-Debloater-Alliance.uad-ng' = @('הסרת אפליקציות מיותרות מטלפון אנדרואיד דרך USB', 'Remove unwanted apps from an Android phone over USB')
    'Teraskull.PyDebloatX' = @('הסרת אפליקציות מובנות של Windows בממשק גרפי', 'Remove built-in Windows apps from a simple window')
    'Rem0o.FanControl' = @('שליטה במהירות המאווררים לפי טמפרטורה', 'Control fan speed by temperature')
    'LibreHardwareMonitor.LibreHardwareMonitor' = @('טמפרטורות, מתחים ומאווררים', 'Temperatures, voltages and fans')
    'Klocman.BulkCrapUninstaller' = @('הסרת הרבה תוכנות בבת אחת, כולל שאריות', 'Remove many programs at once, leftovers too')
    'M2Team.NanaZip' = @('פותח ZIP, 7z ו-RAR, משולב ב-Windows 11', 'ZIP, 7z and RAR, built into Windows 11')
    'LocalSend.LocalSend' = @('שליחת קבצים בין מחשב לטלפון ברשת הביתית', 'Send files between PC and phone on your LAN')
    'ShareX.ShareX' = @('צילומי מסך, הקלטה וזיהוי טקסט', 'Screenshots, recording and OCR')
    'IDRIX.VeraCrypt' = @('הצפנת דיסקים ותיקיות', 'Encrypt disks and folders')
    'KeePassXCTeam.KeePassXC' = @('מנהל סיסמאות מקומי ומאובטח', 'Local, secure password manager')
    'Bitwarden.Bitwarden' = @('מנהל סיסמאות עם סנכרון', 'Password manager with sync')
    'namazso.OpenHashTab' = @('בדיקת SHA-256 ו-MD5 מתוך מאפייני הקובץ', 'Check SHA-256 and MD5 from file Properties')
    'Git.Git' = @('ניהול גרסאות לקוד', 'Version control for code')
    'Microsoft.VisualStudioCode' = @('עורך קוד חינמי של Microsoft', 'Microsoft''s free code editor')
    'SumatraPDF.SumatraPDF' = @('קורא PDF וספרים קל ומהיר', 'Light, fast PDF and eBook reader')
    'DuongDieuPhap.ImageGlass' = @('מציג תמונות מהיר', 'Fast image viewer')
    'File-New-Project.EarTrumpet' = @('עוצמת שמע נפרדת לכל תוכנה', 'Volume control per app')
    'xanderfrangos.twinkletray' = @('בהירות לכל מסך משורת המשימות', 'Brightness for every monitor from the tray')
    'Google.Chrome' = @('הדפדפן של Google', 'Google''s web browser')
    'Mozilla.Firefox' = @('דפדפן מהיר ששומר על פרטיות', 'Fast, private web browser')
    '7zip.7zip' = @('דחיסה ופתיחה של קבצי ZIP ו-7z', 'Compress and open ZIP and 7z files')
    'RARLab.WinRAR' = @('פתיחה ויצירה של קבצי RAR', 'Open and create RAR files')
    'VideoLAN.VLC' = @('נגן שמנגן כל סוג וידאו ושמע', 'Plays any video or audio')
    'Notepad++.Notepad++' = @('עורך טקסט וקוד קל', 'Light text and code editor')
    'Foxit.FoxitReader' = @('קורא PDF עם הערות וחתימה', 'PDF reader with notes and signing')
    'voidtools.Everything' = @('חיפוש קבצים מיידי בכל המחשב', 'Instant file search across your PC')
    'Greenshot.Greenshot' = @('צילום מסך עם סימון וחיצים', 'Screenshots with arrows and highlights')
    'BleachBit.BleachBit' = @('ניקוי קבצים זמניים ומטמון', 'Clean temp files and caches')
    'RevoUninstaller.RevoUninstaller' = @('הסרת תוכנות כולל שאריות ברישום', 'Uninstall programs with registry leftovers')
    'CodeSector.TeraCopy' = @('העתקת קבצים מהירה ובטוחה', 'Fast, verified file copying')
    'WinsiderSS.SystemInformer' = @('מנהל משימות מתקדם (Process Hacker)', 'Advanced Task Manager (Process Hacker)')
    'WinDirStat.WinDirStat' = @('מפה צבעונית של מה שתופס מקום בדיסק', 'Colour map of what fills your disk')
    'qarmin.czkawka.gui' = @('מוצא קבצים כפולים ותמונות דומות', 'Finds duplicate files and similar photos')
    'CGSecurity.TestDisk' = @('שחזור מחיצות וקבצים שנמחקו', 'Recover partitions and deleted files')
    'smartmontools.smartmontools' = @('בדיקת בריאות דיסקים משורת הפקודה', 'Disk health checks from the command line')
    'CrystalDewWorld.CrystalDiskMark' = @('בדיקת מהירות קריאה וכתיבה של דיסק', 'Disk read and write speed test')
    'Balena.Etcher' = @('צריבת קובץ ISO או IMG לדיסק און קי', 'Flash ISO or IMG files to USB')
    'Henry++.MemReduct' = @('שחרור זיכרון RAM בלחיצה', 'Free up RAM in one click')
    'OpenRGB.OpenRGB' = @('שליטה בתאורת RGB של כל היצרנים', 'RGB lighting for every brand')
    'KDE.Filelight' = @('מפת עיגולים של נפח התיקיות', 'Ring chart of folder sizes')
    'Flow-Launcher.Flow-Launcher' = @('משגר מהיר: Alt+Space ומקלידים', 'Quick launcher: Alt+Space and type')
    'FilesCommunity.Files' = @('סייר קבצים מודרני עם לשוניות', 'Modern file manager with tabs')
    'valinet.ExplorerPatcher' = @('מחזיר שורת משימות ותפריט התחל קלאסיים', 'Brings back the classic taskbar and Start')
    'Open-Shell.Open-Shell-Menu' = @('תפריט התחל בסגנון Windows 7', 'Windows 7-style Start menu')
    'Nilesoft.Shell' = @('תפריט לחצן ימני מסודר וניתן לעריכה', 'Tidy, editable right-click menu')
    'RamenSoftware.Windhawk' = @('חנות שינויים קטנים ל-Windows', 'A store of small Windows mods')
    'CharlesMilette.TranslucentTB' = @('שורת משימות שקופה', 'Transparent taskbar')
    'DMDE.DataRecovery.GUI' = @('שחזור קבצים ומחיצות, כולל גרסה חינמית','File and partition recovery, free edition included')
    '9N26S50LN705' = @('שחזור קבצים שנמחקו של Microsoft (winfr)','Microsoft deleted-file recovery (winfr)')
    'CleverFiles.DiskDrill' = @('שחזור קבצים מכל דיסק, גרסה חינמית מוגבלת','Recover files from any drive, limited free plan')
    'Piriform.Recuva' = @('שחזור קבצים שנמחקו מהסל','Undelete files removed from the Recycle Bin')
    'AltSnap.AltSnap' = @('גרירת חלונות עם Alt מכל מקום', 'Drag windows with Alt from anywhere')
    'glzr-io.glazewm' = @('סידור חלונות אוטומטי כמו פסיפס', 'Automatic tiling of windows')
    'Ditto.Ditto' = @('היסטוריית לוח (העתק/הדבק)', 'Clipboard history')
    'hluk.CopyQ' = @('היסטוריית לוח עם חיפוש ותגיות', 'Clipboard history with search and tags')
    'Espanso.Espanso' = @('מקלידים קיצור ומקבלים טקסט מלא', 'Type a shortcut, get the full text')
    'AutoHotkey.AutoHotkey' = @('קיצורי מקשים ואוטומציה משלך', 'Your own hotkeys and automation')
    'Rainmeter.Rainmeter' = @('ווידג׳טים לשולחן העבודה', 'Desktop widgets')
    'rocksdanister.LivelyWallpaper' = @('רקע חי: וידאו ואתרים כרקע', 'Live wallpapers: video and web pages')
    'QL-Win.QuickLook' = @('תצוגה מקדימה של קובץ במקש רווח', 'Preview any file with the Space key')
    'emoacht.Monitorian' = @('בהירות לכמה מסכים מהמגש', 'Brightness for several monitors')
    'AntoineAflalo.SoundSwitch' = @('החלפת רמקולים/אוזניות בקיצור מקשים', 'Switch speakers/headset with a hotkey')
    'Henry++.simplewall' = @('חומת אש פשוטה: מה מותר לצאת לאינטרנט', 'Simple firewall: who may go online')
    'Safing.Portmaster' = @('חומת אש לפי תוכנה עם חסימת מעקב', 'Per-app firewall that blocks trackers')
    'Cisco.ClamAV' = @('אנטי-וירוס לסריקה ידנית', 'Antivirus for on-demand scans')
    'undergroundwires.privacy.sexy' = @('סקריפטים לפרטיות ב-Windows עם הסבר', 'Windows privacy scripts, explained')
    'DominikReichl.KeePass' = @('מנהל סיסמאות קלאסי ומקומי', 'Classic local password manager')
    'ente-io.auth-desktop' = @('קודי אימות דו-שלבי (2FA) מגובים', 'Backed-up two-factor (2FA) codes')
    'Cryptomator.Cryptomator' = @('הצפנת קבצים לפני העלאה לענן', 'Encrypt files before they reach the cloud')
    'OpenWhisperSystems.Signal' = @('מסרים מוצפנים', 'Encrypted messaging')
    'Brave.Brave' = @('דפדפן שחוסם פרסומות ומעקב', 'Browser that blocks ads and trackers')
    'LibreWolf.LibreWolf' = @('פיירפוקס עם הגדרות פרטיות מוכנות', 'Firefox with privacy already set')
    'GnuPG.Gpg4win' = @('הצפנה וחתימה של קבצים ומיילים', 'Encrypt and sign files and email')
    'OnionShare.OnionShare' = @('שיתוף קבצים אנונימי דרך Tor', 'Anonymous file sharing over Tor')
    'TorProject.TorBrowser' = @('גלישה אנונימית ברשת Tor', 'Anonymous browsing over Tor')
    'Proton.ProtonVPN' = @('VPN עם גרסה חינמית', 'VPN with a free plan')
    'MullvadVPN.MullvadVPN' = @('VPN פרטי בלי חשבון אישי', 'Private VPN, no personal account')
    'Kopia.KopiaUI' = @('גיבוי מוצפן לדיסק או לענן', 'Encrypted backups to disk or cloud')
    'Duplicati.Duplicati' = @('גיבוי מתוזמן לענן, דרך הדפדפן', 'Scheduled cloud backups, from the browser')
    'restic.restic' = @('גיבוי מהיר משורת הפקודה', 'Fast backups from the command line')
    'Rclone.Rclone' = @('סנכרון קבצים עם 70+ שירותי ענן', 'Sync files with 70+ cloud services')
    'Syncthing.Syncthing' = @('סנכרון תיקיות ישיר בין מכשירים', 'Direct folder sync between devices')
    'SyncTrayzor.SyncTrayzor' = @('ממשק Windows ל-Syncthing', 'Windows app for Syncthing')
    'mRemoteNG.mRemoteNG' = @('ניהול חיבורי RDP, SSH ו-VNC בלשוניות', 'RDP, SSH and VNC connections in tabs')
    'FujiApple.Trippy' = @('Traceroute ו-ping חכם במסוף', 'Smart traceroute and ping in the terminal')
    'TigerVNC.TigerVNC' = @('צפייה ושליטה במחשבים דרך VNC', 'View and control PCs over VNC')
    'GlavSoft.TightVNC' = @('שרת ולקוח VNC לשליטה מרחוק', 'VNC server and viewer')
    'MoonlightGameStreamingProject.Moonlight' = @('הזרמת משחקים ושולחן עבודה ממחשב אחר', 'Stream games and desktop from another PC')
    'LizardByte.Sunshine' = @('שרת הזרמה בשביל Moonlight', 'Streaming host for Moonlight')
    'Netbird.Netbird' = @('רשת פרטית בין מכשירים, אפשר שרת משלך', 'Private mesh network, self-hostable')
    'schollz.croc' = @('שליחת קבצים בין מחשבים עם קוד קצר', 'Send files between PCs with a short code')
    'Nextcloud.NextcloudDesktop' = @('סנכרון עם ענן Nextcloud משלך', 'Sync with your own Nextcloud')
    'mtkennerly.ludusavi' = @('גיבוי שמירות של משחקים', 'Back up game saves')
    'Microsoft.Edit' = @('עורך טקסט פשוט בתוך המסוף', 'Simple text editor inside the terminal')
    'Eugeny.Tabby' = @('מסוף עם SSH, Serial ולשוניות', 'Terminal with SSH, serial and tabs')
    'wez.wezterm' = @('מסוף מהיר עם פיצול חלונות', 'Fast terminal with split panes')
    'Alacritty.Alacritty' = @('המסוף המהיר ביותר, בלי תוספות', 'The fastest no-frills terminal')
    'GitHub.cli' = @('עבודה עם GitHub משורת הפקודה', 'Work with GitHub from the command line')
    'JesseDuffield.lazygit' = @('ממשק Git נוח בתוך המסוף', 'Friendly Git UI in the terminal')
    'Neovim.Neovim' = @('עורך Vim מודרני', 'Modern Vim editor')
    'cURL.cURL' = @('הורדה ובדיקת כתובות משורת הפקודה', 'Fetch and test URLs from the command line')
    'jqlang.jq' = @('סינון ועיצוב של JSON', 'Filter and format JSON')
    'BurntSushi.ripgrep.MSVC' = @('חיפוש טקסט מהיר מאוד בתוך קבצים', 'Very fast text search inside files')
    'junegunn.fzf' = @('בחירה מרשימות בהקלדה חלקית', 'Pick from lists by fuzzy typing')
    'Fastfetch-cli.Fastfetch' = @('סיכום מידע על המחשב במסוף', 'System summary in the terminal')
    'aristocratos.btop4win' = @('מעבד, זיכרון ורשת בגרפים במסוף', 'CPU, RAM and network graphs in the terminal')
    'gerardog.gsudo' = @('הרצת פקודה כמנהל באותו חלון', 'Run a command as admin in the same window')
    'chrisant996.Clink' = @('השלמה והיסטוריה חכמה ל-CMD', 'Smart completion and history for CMD')
    'JanDeDobbeleer.OhMyPosh' = @('שורת פקודה יפה עם מידע', 'Pretty, informative prompt')
    'Starship.Starship' = @('שורת פקודה מהירה לכל מסוף', 'Fast prompt for any shell')
    'ajeetdsouza.zoxide' = @('קפיצה לתיקיות לפי שם חלקי', 'Jump to folders by partial name')
    'sharkdp.bat' = @('הצגת קבצים עם צבעים ומספרי שורות', 'Show files with colours and line numbers')
    'sharkdp.fd' = @('חיפוש קבצים לפי שם, מהיר ופשוט', 'Find files by name, fast and simple')
    'sharkdp.hyperfine' = @('מדידת זמן ריצה של פקודות', 'Time how long commands take')
    'eza-community.eza' = @('רשימת קבצים צבעונית עם פרטים', 'Colourful file listings with details')
    'bootandy.dust' = @('מה תופס מקום, כעץ במסוף', 'What fills the disk, as a tree')
    'Helix.Helix' = @('עורך קוד מודרני במסוף', 'Modern code editor in the terminal')
    'WinMerge.WinMerge' = @('השוואה ומיזוג של קבצים ותיקיות', 'Compare and merge files and folders')
    'GitHub.GitHubDesktop' = @('Git ו-GitHub בממשק גרפי', 'Git and GitHub with a GUI')
    'Python.Python.3.13' = @('שפת התכנות Python', 'The Python language')
    'OpenJS.NodeJS.LTS' = @('הרצת JavaScript מחוץ לדפדפן', 'Run JavaScript outside the browser')
    'Chocolatey.Chocolatey' = @('מנהל חבילות נוסף ל-Windows', 'Another package manager for Windows')
    'Oracle.VirtualBox' = @('הרצת מחשבים וירטואליים', 'Run virtual machines')
    'SoftwareFreedomConservancy.QEMU' = @('אמולטור ומכונות וירטואליות', 'Emulator and virtual machines')
    'RedHat.Podman-Desktop' = @('קונטיינרים בלי Docker Desktop', 'Containers without Docker Desktop')
    'Ollama.Ollama' = @('הרצת מודלי AI על המחשב שלך', 'Run AI models on your own PC')
    'nomic.gpt4all' = @('צ׳אט AI שרץ מקומית', 'AI chat that runs locally')
    'WerWolv.ImHex' = @('עורך הקסה למהנדסים', 'Hex editor for engineers')
    'dnSpyEx.dnSpy' = @('דיבאגר ודה-קומפיילר ל-.NET', '.NET debugger and decompiler')
    'x64dbg.x64dbg' = @('דיבאגר לתוכנות Windows', 'Debugger for Windows programs')
    'VSCodium.VSCodium' = @('VS Code בלי איסוף נתונים', 'VS Code without telemetry')
    'ZedIndustries.Zed' = @('עורך קוד מהיר מאוד עם AI', 'Very fast code editor with AI')
    'GitExtensionsTeam.GitExtensions' = @('ממשק Git מלא ל-Windows', 'Full Git GUI for Windows')
    'TortoiseGit.TortoiseGit' = @('פקודות Git מתוך לחצן ימני', 'Git commands from the right-click menu')
    'GoLang.Go' = @('שפת התכנות Go', 'The Go language')
    'Rustlang.Rustup' = @('התקנה של שפת Rust', 'Installs the Rust language')
    'DenoLand.Deno' = @('סביבת JavaScript ו-TypeScript מאובטחת', 'Secure JavaScript/TypeScript runtime')
    'Oven-sh.Bun' = @('סביבת JavaScript מהירה מאוד', 'Very fast JavaScript runtime')
    'astral-sh.uv' = @('ניהול Python וחבילות, מהיר מאוד', 'Very fast Python and package manager')
    'HeidiSQL.HeidiSQL' = @('ניהול מסדי נתונים MySQL, SQL Server ועוד', 'Manage MySQL, SQL Server and more')
    'Bruno.Bruno' = @('בדיקת API, חלופה ל-Postman', 'API testing, a Postman alternative')
    'SUSE.RancherDesktop' = @('Docker ו-Kubernetes על המחשב', 'Docker and Kubernetes on your PC')
    'Jan.Jan' = @('צ׳אט AI פרטי שרץ על המחשב', 'Private AI chat on your PC')
    'Kitware.CMake' = @('בניית פרויקטים ב-C ו-C++', 'Build C and C++ projects')
    'Pulsar-Edit.Pulsar' = @('ממשיכו של עורך Atom', 'The successor to the Atom editor')
    'KDE.Kate' = @('עורך טקסט וקוד חזק', 'Powerful text and code editor')
    'TheDocumentFoundation.LibreOffice' = @('חבילת משרד חינמית: מסמכים, גיליונות, מצגות', 'Free office suite: docs, sheets, slides')
    'PDFsam.PDFsam' = @('פיצול, מיזוג וסיבוב של קובצי PDF', 'Split, merge and rotate PDFs')
    'Giorgiotani.Peazip' = @('פתיחה ודחיסה של כל סוגי הארכיונים', 'Open and create any archive')
    'calibre.calibre' = @('ניהול והמרה של ספרים דיגיטליים', 'Manage and convert eBooks')
    'Joplin.Joplin' = @('פתקים עם סנכרון והצפנה', 'Notes with sync and encryption')
    'Logseq.Logseq' = @('פתקים ויומן מחוברים', 'Linked notes and journal')
    'Zettlr.Zettlr' = @('כתיבה ב-Markdown לעבודות ומאמרים', 'Markdown writing for papers')
    'Mozilla.Thunderbird' = @('תוכנת דואר ויומן', 'Email and calendar')
    'ONLYOFFICE.DesktopEditors' = @('חבילת משרד שתואמת לקבצי Office', 'Office suite that matches Word/Excel files')
    'KDE.Okular' = @('קורא PDF ומסמכים עם הערות', 'PDF and document reader with notes')
    'Xournal++.Xournal++' = @('כתיבה ביד וסימון על PDF', 'Handwriting and PDF annotation')
    'JGraph.Draw' = @('תרשימי זרימה ודיאגרמות רשת', 'Flowcharts and network diagrams')
    'DigitalScholar.Zotero' = @('ניהול מקורות וציטוטים', 'Manage sources and citations')
    'AppFlowy.AppFlowy' = @('פתקים, משימות ומסדי נתונים, חלופה ל-Notion', 'Notes, tasks and databases, like Notion')
    'Flameshot.Flameshot' = @('צילום מסך עם עריכה מהירה', 'Screenshots with quick editing')
    'NickeManarin.ScreenToGif' = @('הקלטת מסך לקובץ GIF', 'Record the screen to a GIF')
    'OBSProject.OBSStudio' = @('הקלטה ושידור חי של המסך', 'Screen recording and live streaming')
    'clsid2.mpc-hc' = @('נגן וידאו קל וקלאסי', 'Light, classic video player')
    'HandBrake.HandBrake' = @('המרה ודחיסה של סרטונים', 'Convert and shrink videos')
    'Audacity.Audacity' = @('הקלטה ועריכת שמע', 'Record and edit audio')
    'GIMP.GIMP.3' = @('עריכת תמונות מתקדמת', 'Advanced photo editing')
    'Inkscape.Inkscape' = @('גרפיקה וקטורית ולוגואים', 'Vector graphics and logos')
    'KDE.Krita' = @('ציור דיגיטלי', 'Digital painting')
    'Meltytech.Shotcut' = @('עריכת וידאו פשוטה', 'Simple video editing')
    'KDE.Kdenlive' = @('עריכת וידאו מקצועית', 'Professional video editing')
    'BlenderFoundation.Blender' = @('תלת-ממד, אנימציה ועריכת וידאו', '3D, animation and video editing')
    'Upscayl.Upscayl' = @('הגדלת תמונות בעזרת AI', 'Upscale images with AI')
    'qBittorrent.qBittorrent' = @('הורדת טורנטים בלי פרסומות', 'Ad-free torrent client')
    'yt-dlp.yt-dlp' = @('הורדת וידאו משורת הפקודה', 'Download video from the command line')
    'Gyan.FFmpeg' = @('המרת וידאו ושמע משורת הפקודה', 'Convert video and audio from the command line')
    'Pinta.Pinta' = @('עורך תמונות פשוט כמו Paint.NET', 'Simple image editor like Paint.NET')
    'darktable.darktable' = @('עריכת תמונות RAW כמו Lightroom', 'RAW photo editing, like Lightroom')
    'RawTherapee.RawTherapee' = @('פיתוח תמונות RAW', 'Develop RAW photos')
    'XBMCFoundation.Kodi' = @('מרכז מדיה לסרטים, סדרות ומוזיקה', 'Media centre for films, shows, music')
    'Nikse.SubtitleEdit' = @('יצירה ותיקון של כתוביות', 'Create and fix subtitles')
    'Musescore.Musescore' = @('כתיבת תווים ונגינתם', 'Write and play sheet music')
    'ImageMagick.ImageMagick' = @('המרה ועיבוד תמונות משורת הפקודה', 'Convert and process images from the CLI')
    'rcmaehl.WhyNotWin11' = @('בדיקת תאימות מפורטת ל-Windows 11', 'Detailed Windows 11 compatibility check')
    'Cyanfish.NAPS2' = @('סריקה ל-PDF עם OCR ופרופילים', 'Scan to PDF with OCR and profiles')
    'Genymobile.scrcpy' = @('שיקוף ושליטה באנדרואיד, דורש USB debugging', 'Mirror and control Android, needs USB debugging')
    'Google.PlatformTools' = @('כלי adb/fastboot רשמיים, זהירות ב-fastboot', 'Official adb/fastboot tools, careful with fastboot')
    'SSHFS-Win.SSHFS-Win' = @('מיפוי SSH/SFTP ככונן Windows', 'Mount SSH/SFTP as a Windows drive')
    'Microsoft.DiskSpd' = @('בדיקת ביצועי אחסון, יעד שגוי דורס נתונים', 'Storage performance test, wrong target overwrites data')
    'Cloudflare.cloudflared' = @('לקוח מנהרות Cloudflare', 'Cloudflare Tunnel client')
    'Anchore.Syft' = @('יצירת SBOM מתמונות ותיקיות', 'Generate an SBOM from images and folders')
    'Sigstore.Cosign' = @('חתימה ואימות של artifacts', 'Sign and verify containers and artifacts')
    'Gitleaks.Gitleaks' = @('סריקת סודות במאגרי Git', 'Secret scanning in Git repos')
    'MHNexus.HxD' = @('עורך הקס, עריכת דיסק גולמי מסוכנת', 'Hex editor, raw disk editing is dangerous')
    'muesli.duf' = @('שימוש בדיסק מהטרמינל', 'Disk usage from the terminal')
    'zyedidia.micro' = @('עורך טקסט בטרמינל', 'Terminal text editor')
    'OliverBetz.ExifTool' = @('קריאת מטא-דאטה מקבצים', 'Read metadata from files')
    'aria2.aria2' = @('הורדות מהירות מהטרמינל', 'Fast downloads from the terminal')
    'Microsoft.Sysinternals.Handle' = @('אילו קבצים תהליך מחזיק פתוחים', 'Which files a process holds open')
    'Microsoft.Sysinternals.Sigcheck' = @('חתימות דיגיטליות וגרסאות קבצים', 'File signatures and versions')
    'Microsoft.Sysinternals.ZoomIt' = @('זום והערות על המסך להדרכה', 'Screen zoom and annotation for training')
    'Microsoft.Sysinternals.BGInfo' = @('פרטי מחשב על רקע שולחן העבודה', 'PC details on the desktop background')
    'Microsoft.Sysinternals.RDCMan' = @('ניהול חיבורי RDP רבים', 'Manage many RDP connections')
    'UweSieber.UsbTreeView' = @('עץ התקני USB, מהירות ופורטים', 'USB device tree, speeds and ports')
    'KDE.KDEConnect' = @('טלפון ומחשב: התראות, קבצים ולוח', 'Phone and PC: notifications, files, clipboard')
    'Famatech.AdvancedIPScanner' = @('גילוי LAN ושיתופים, מציע Radmin בתשלום', 'LAN discovery and shares, promotes paid Radmin')
    'AquaSecurity.Trivy' = @('סריקת פגיעויות וסודות, מוריד DB גדול', 'Vulnerability and secret scanner, downloads a large DB')
    'FiloSottile.mkcert' = @('תעודות פיתוח מקומיות, מתקין CA מקומי', 'Local dev certificates, installs a local CA')
    'osquery.osquery' = @('מצב מערכת כטבלאות SQL', 'OS state as SQL tables')
    'Sandboxie.Plus' = @('הרצת אפליקציות בבידוד, דרייבר', 'Run apps isolated, installs a driver')
    'DuckDB.cli' = @('SQL אנליטי על קבצים', 'Analytical SQL over files')
    'Wilfred.difftastic' = @('השוואת קוד חכמה', 'Structural code diff')
    'Clement.bottom' = @('מוניטור מערכת בטרמינל', 'Terminal system monitor')
    'dail8859.NotepadNext' = @('עורך טקסט כמו Notepad++', 'Text editor like Notepad++')
    'Casey.Just' = @('הרצת משימות מקובץ justfile', 'Run tasks from a justfile')
    'DBBrowserForSQLite.DBBrowserForSQLite' = @('עריכת מסדי SQLite בממשק גרפי', 'Edit SQLite databases in a GUI')
    'Typst.Typst' = @('כתיבת מסמכים וקומפילציה ל-PDF', 'Typeset documents to PDF')
    'MoritzBunkus.MKVToolNix' = @('עריכת קבצי MKV וכתוביות', 'Edit MKV files and subtitles')
    'FarManager.FarManager' = @('מנהל קבצים קלאסי בשני פאנלים', 'Classic two-panel file manager')
    'ksnip.ksnip' = @('צילומי מסך והערות', 'Screenshots and annotation')
    'RaspberryPiFoundation.RaspberryPiImager' = @('כתיבת מערכת לכרטיס Raspberry Pi', 'Write a Raspberry Pi OS image')
    'icsharpcode.ILSpy' = @('פירוק קוד .NET', 'Decompile .NET code')
    'Microsoft.WinDbg' = @('דיבאג של קריסות ודאמפים', 'Debug crashes and dumps')
    'JRSoftware.InnoSetup' = @('בניית מתקיני Windows', 'Build Windows installers')
    'NSIS.NSIS' = @('בניית מתקינים בסקריפט', 'Scriptable installer builder')
    'StirlingTools.StirlingPDF' = @('עריכת PDF מקומית', 'Local PDF editing toolbox')
    'MediaArea.MediaInfo.GUI' = @('פרטי קודקים ומדיה', 'Codec and media details')
    'JernejSimoncic.Wget' = @('הורדות מהטרמינל', 'Downloads from the terminal')
    'CPUID.HWMonitor' = @('טמפרטורות ומתחים', 'Temperatures and voltages')
    'Intel.IntelDriverAndSupportAssistant' = @('עדכוני דרייבר Intel, עדיף OEM בלפטופ', 'Intel driver updates, OEM first on laptops')
    'Seagate.SeaTools' = @('בדיקות דיסק Seagate, גיבוי לפני בדיקה ארוכה', 'Seagate disk tests, back up before long tests')
    'HP.ImageAssistant' = @('דרייברים ו-BIOS למחשבי HP בלבד', 'Drivers and BIOS for HP PCs only')
    'Dell.CommandUpdate.Universal' = @('דרייברים ו-BIOS למחשבי Dell בלבד', 'Drivers and BIOS for Dell PCs only')
    'Lenovo.SystemUpdate' = @('דרייברים ו-BIOS למחשבי Lenovo בלבד', 'Drivers and BIOS for Lenovo PCs only')
}

function Get-TfxAppIcon {
    param([string]$Id)
    $u = $script:TfxAppIcons[$Id]
    if ($u -and $u.StartsWith('tfx:')) {
        $f = Join-Path (Split-Path -Parent $PSScriptRoot) ('assets\appicons\' + $u.Substring(4))
        if (Test-Path -LiteralPath $f) { return [string]$f }   # a plain string: WPF cannot turn a wrapped PSObject into an image
        return $null
    }
    $u
}

function Get-TfxAppDesc {
    param([string]$Id, [string]$Lang = 'en')
    $d = $script:TfxAppDesc[$Id]
    if (-not $d) { return $null }
    if ($Lang -eq 'he') { $d[0] } else { $d[1] }
}

# Free tools in the Oss* groups whose source code is closed. The cards say so instead of calling them open source.
$script:TfxClosedSourceApps = @(
    'TechPowerUp.NVCleanstall', 'BitSum.ParkControl', 'HiBitSoftware.HiBitUninstaller', 'Veeam.VeeamAgent',
    'Resplendence.LatencyMon', 'SoftPerfect.NetworkScanner', 'NetSetMan.NetSetMan', 'MHNexus.HxD',
    'Famatech.AdvancedIPScanner', 'UweSieber.UsbTreeView', 'kingToolbox.WindTerm', 'Microsoft.WinDbg'
)

function Test-TfxOpenSource {
    param([string]$Id)
    return ($Id -notlike 'NirSoft.*' -and $script:TfxClosedSourceApps -notcontains $Id)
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
    'Devolutions.UniGetUI',
    'Klocman.BulkCrapUninstaller',
    'M2Team.NanaZip',
    'ShareX.ShareX',
    'KeePassXCTeam.KeePassXC',
    'LibreHardwareMonitor.LibreHardwareMonitor',
    'namazso.OpenHashTab',
    'LocalSend.LocalSend',
    'Rufus.Rufus',
    'Ventoy.Ventoy',
    'QL-Win.QuickLook',
    'gerardog.gsudo',
    'ONLYOFFICE.DesktopEditors',
    'JGraph.Draw',
    'schollz.croc'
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
        [PSCustomObject]@{ Id = 'TcpLogView'; Name = 'NirSoft TcpLogView'; Category = 'Sysinternals'; WingetId = 'NirSoft.TcpLogView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*tcplogview*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'USBDeview'; Name = 'NirSoft USBDeview'; Category = 'Sysinternals'; WingetId = 'NirSoft.USBDeview'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*usbdeview*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DriverStoreExplorer'; Name = 'DriverStore Explorer (RAPR)'; Category = 'Sysinternals'; WingetId = 'lostindark.DriverStoreExplorer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DriverStoreExplorer*|*Rapr*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DDU'; Name = 'Display Driver Uninstaller (DDU)'; Category = 'Sysinternals'; WingetId = 'Wagnardsoft.DisplayDriverUninstaller'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'DDU*.zip|DDU*.exe'; TechPack = $true },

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
        [PSCustomObject]@{ Id = 'TeamViewer'; Name = 'TeamViewer'; Category = 'NetBoot'; WingetId = 'TeamViewer.TeamViewer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TeamViewer*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Tailscale'; Name = 'Tailscale Mesh VPN'; Category = 'NetBoot'; WingetId = 'Tailscale.Tailscale'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*tailscale*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Deskflow'; Name = 'Deskflow (KVM)'; Category = 'NetBoot'; WingetId = 'Deskflow.Deskflow'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*deskflow*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WireGuard'; Name = 'WireGuard VPN'; Category = 'NetBoot'; WingetId = 'WireGuard.WireGuard'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*wireguard*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OpenVPN'; Name = 'OpenVPN Connect'; Category = 'NetBoot'; WingetId = 'OpenVPNTechnologies.OpenVPN'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*openvpn*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'iPerf3'; Name = 'iPerf3 Bandwidth Test'; Category = 'NetBoot'; WingetId = 'ar51an.iPerf3'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*iperf*'; TechPack = $false },

        # === GitHub Open-Source IT Suite ===
        [PSCustomObject]@{ Id = 'PowerToys'; Name = 'Microsoft PowerToys'; Category = 'GitHub'; WingetId = 'Microsoft.PowerToys'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PowerToys*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WindowsTerminal'; Name = 'Windows Terminal'; Category = 'GitHub'; WingetId = 'Microsoft.WindowsTerminal'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WindowsTerminal*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'PowerShell7'; Name = 'PowerShell 7'; Category = 'GitHub'; WingetId = 'Microsoft.PowerShell'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*PowerShell*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'UniGetUI'; Name = 'UniGetUI (Winget GUI)'; Category = 'GitHub'; WingetId = 'Devolutions.UniGetUI'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*UniGetUI*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'UadNg'; Name = 'Universal Android Debloater'; Category = 'GitHub'; WingetId = 'Universal-Debloater-Alliance.uad-ng'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*uad-ng*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'PyDebloatX'; Name = 'PyDebloatX'; Category = 'GitHub'; WingetId = 'Teraskull.PyDebloatX'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PyDebloatX*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'FanControl'; Name = 'FanControl (Thermal)'; Category = 'GitHub'; WingetId = 'Rem0o.FanControl'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FanControl*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'LibreHardwareMonitor'; Name = 'LibreHardwareMonitor'; Category = 'GitHub'; WingetId = 'LibreHardwareMonitor.LibreHardwareMonitor'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LibreHardwareMonitor*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'BCUninstaller'; Name = 'Bulk Crap Uninstaller'; Category = 'GitHub'; WingetId = 'Klocman.BulkCrapUninstaller'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*BCUninstaller*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'NanaZip'; Name = 'NanaZip (Win11 Archive)'; Category = 'GitHub'; WingetId = 'M2Team.NanaZip'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NanaZip*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'LocalSend'; Name = 'LocalSend (LAN Transfer)'; Category = 'GitHub'; WingetId = 'LocalSend.LocalSend'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*LocalSend*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ShareX'; Name = 'ShareX (Capture + OCR)'; Category = 'GitHub'; WingetId = 'ShareX.ShareX'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*ShareX*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'VeraCrypt'; Name = 'VeraCrypt Encryption'; Category = 'GitHub'; WingetId = 'IDRIX.VeraCrypt'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*VeraCrypt*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'KeePassXC'; Name = 'KeePassXC'; Category = 'GitHub'; WingetId = 'KeePassXCTeam.KeePassXC'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*KeePassXC*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Bitwarden'; Name = 'Bitwarden'; Category = 'GitHub'; WingetId = 'Bitwarden.Bitwarden'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Bitwarden*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OpenHashTab'; Name = 'OpenHashTab (Checksums)'; Category = 'GitHub'; WingetId = 'namazso.OpenHashTab'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*OpenHashTab*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Git'; Name = 'Git for Windows'; Category = 'GitHub'; WingetId = 'Git.Git'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Git-*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'VSCode'; Name = 'Visual Studio Code'; Category = 'GitHub'; WingetId = 'Microsoft.VisualStudioCode'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*VSCode*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SumatraPDF'; Name = 'SumatraPDF Viewer'; Category = 'GitHub'; WingetId = 'SumatraPDF.SumatraPDF'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SumatraPDF*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ImageGlass'; Name = 'ImageGlass Viewer'; Category = 'GitHub'; WingetId = 'DuongDieuPhap.ImageGlass'; Source = 'winget'; SilentArgs = '/qn /norestart'; FilePattern = '*ImageGlass*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'EarTrumpet'; Name = 'EarTrumpet Audio Mixer'; Category = 'GitHub'; WingetId = 'File-New-Project.EarTrumpet'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*EarTrumpet*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'TwinkleTray'; Name = 'Twinkle Tray Brightness'; Category = 'GitHub'; WingetId = 'xanderfrangos.twinkletray'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Twinkle*'; TechPack = $false },

        # === Essential Freeware & Cleanup ===
        [PSCustomObject]@{ Id = 'Chrome'; Name = 'Google Chrome'; Category = 'Freeware'; WingetId = 'Google.Chrome'; Source = 'winget'; SilentArgs = '/silent /install'; FilePattern = '*Chrome*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Firefox'; Name = 'Mozilla Firefox'; Category = 'Freeware'; WingetId = 'Mozilla.Firefox'; Source = 'winget'; SilentArgs = '-ms'; FilePattern = '*Firefox*'; TechPack = $false },
        [PSCustomObject]@{ Id = '7Zip'; Name = '7-Zip'; Category = 'Freeware'; WingetId = '7zip.7zip'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*7z*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'WinRAR'; Name = 'WinRAR'; Category = 'Freeware'; WingetId = 'RARLab.WinRAR'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*winrar*|*wrar*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'VLC'; Name = 'VLC Media Player'; Category = 'Freeware'; WingetId = 'VideoLAN.VLC'; Source = 'winget'; SilentArgs = '/L=1033 /S'; FilePattern = 'vlc-*-win*.exe|vlc-*-win*.msi'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NotepadPlusPlus'; Name = 'Notepad++'; Category = 'Freeware'; WingetId = 'Notepad++.Notepad++'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*npp*|*notepad*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'FoxitReader'; Name = 'Foxit PDF Reader'; Category = 'Freeware'; WingetId = 'Foxit.FoxitReader'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Foxit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Everything'; Name = 'Everything Search'; Category = 'Freeware'; WingetId = 'voidtools.Everything'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Everything*'; TechPack = $true },
        [PSCustomObject]@{ Id = 'Greenshot'; Name = 'Greenshot'; Category = 'Freeware'; WingetId = 'Greenshot.Greenshot'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Greenshot*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'BleachBit'; Name = 'BleachBit Cleaner'; Category = 'Freeware'; WingetId = 'BleachBit.BleachBit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*BleachBit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'RevoUninstaller'; Name = 'Revo Uninstaller'; Category = 'Freeware'; WingetId = 'RevoUninstaller.RevoUninstaller'; Source = 'winget'; SilentArgs = '/VERYSILENT /NORESTART'; FilePattern = '*Revo*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'TeraCopy'; Name = 'TeraCopy Fast Copy'; Category = 'Freeware'; WingetId = 'CodeSector.TeraCopy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TeraCopy*'; TechPack = $true },
        # === Open source: system & disks (from GitHub, checked in winget) ===
        # === Wave A 2026-12-21 (winget verified) ===
        [PSCustomObject]@{ Id = 'Doggo'; Name = 'doggo (DNS CLI)'; Category = 'OssNet'; WingetId = 'MrKaran.Doggo'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Doggo*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Gping'; Name = 'gping (Ping Graph)'; Category = 'OssNet'; WingetId = 'orf.gping'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Gping*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'BeszelAgent'; Name = 'Beszel Agent (Fleet Monitor)'; Category = 'OssNet'; WingetId = 'henrygd.beszel-agent'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*BeszelAgent*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'BatteryInfoView'; Name = 'BatteryInfoView'; Category = 'OssSystem'; WingetId = 'NirSoft.BatteryInfoView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*BatteryInfoView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NVCleanstall'; Name = 'NVCleanstall'; Category = 'OssSystem'; WingetId = 'TechPowerUp.NVCleanstall'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NVCleanstall*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ParkControl'; Name = 'ParkControl'; Category = 'OssSystem'; WingetId = 'BitSum.ParkControl'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ParkControl*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Age'; Name = 'age (File Encryption)'; Category = 'OssSecurity'; WingetId = 'FiloSottile.age'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'age-v*-windows*.zip|age-*-windows*.exe'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Minisign'; Name = 'minisign (File Signing)'; Category = 'OssSecurity'; WingetId = 'jedisct1.minisign'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Minisign*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SOPS'; Name = 'SOPS (Secrets Encryption)'; Category = 'OssSecurity'; WingetId = 'SecretsOPerationS.SOPS'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SOPS*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DetectItEasy'; Name = 'Detect It Easy'; Category = 'OssSecurity'; WingetId = 'horsicq.DIE-engine'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DetectItEasy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'YubicoAuthenticator'; Name = 'Yubico Authenticator'; Category = 'OssSecurity'; WingetId = 'Yubico.Authenticator'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*YubicoAuthenticator*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Yazi'; Name = 'Yazi (Terminal Files)'; Category = 'OssCli'; WingetId = 'sxyazi.yazi'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Yazi*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Lazydocker'; Name = 'lazydocker'; Category = 'OssCli'; WingetId = 'JesseDuffield.Lazydocker'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Lazydocker*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Delta'; Name = 'delta (Git Diff)'; Category = 'OssCli'; WingetId = 'dandavison.delta'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Delta*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Nushell'; Name = 'Nushell'; Category = 'OssCli'; WingetId = 'Nushell.Nushell'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Nushell*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Pandoc'; Name = 'Pandoc (Document Converter)'; Category = 'OssOffice'; WingetId = 'JohnMacFarlane.Pandoc'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Pandoc*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Chezmoi'; Name = 'chezmoi (Dotfiles)'; Category = 'OssCli'; WingetId = 'twpayne.chezmoi'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Chezmoi*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Argus'; Name = 'Argus (Task Manager)'; Category = 'OssSystem'; WingetId = 'Ray-lea.Argus'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Argus*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssWinsiderSSSystemInformer'; Name = 'System Informer (Process Hacker)'; Category = 'OssSystem'; WingetId = 'WinsiderSS.SystemInformer'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SystemInform*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssWinDirStatWinDirStat'; Name = 'WinDirStat'; Category = 'OssSystem'; WingetId = 'WinDirStat.WinDirStat'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WinDirStat*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossqarminczkawkagui'; Name = 'Czkawka (Duplicate Finder)'; Category = 'OssSystem'; WingetId = 'qarmin.czkawka.gui'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Czkawka*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCGSecurityTestDisk'; Name = 'TestDisk & PhotoRec (Recovery)'; Category = 'OssSystem'; WingetId = 'CGSecurity.TestDisk'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TestDiskPhot*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osssmartmontoolssmartmontools'; Name = 'smartmontools (SMART CLI)'; Category = 'OssSystem'; WingetId = 'smartmontools.smartmontools'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*smartmontool*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCrystalDewWorldCrystalDiskMark'; Name = 'CrystalDiskMark'; Category = 'OssSystem'; WingetId = 'CrystalDewWorld.CrystalDiskMark'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*CrystalDiskM*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBalenaEtcher'; Name = 'balenaEtcher (USB Flasher)'; Category = 'OssSystem'; WingetId = 'Balena.Etcher'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*balenaEtcher*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssHenryMemReduct'; Name = 'Mem Reduct'; Category = 'OssSystem'; WingetId = 'Henry++.MemReduct'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MemReduct*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOpenRGBOpenRGB'; Name = 'OpenRGB (RGB Control)'; Category = 'OssSystem'; WingetId = 'OpenRGB.OpenRGB'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OpenRGB*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssKDEFilelight'; Name = 'Filelight (Disk Usage)'; Category = 'OssSystem'; WingetId = 'KDE.Filelight'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Filelight*'; TechPack = $false },
            # === Data recovery (FXP request 2026-12-26, winget/msstore verified) ===
    [PSCustomObject]@{ Id = 'DMDE'; Name = 'DMDE (Data Recovery)'; Category = 'OssSystem'; WingetId = 'DMDE.DataRecovery.GUI'; Source = 'winget'; SilentArgs = ''; FilePattern = '*DMDE*'; TechPack = $false },
    [PSCustomObject]@{ Id = 'WindowsFileRecovery'; Name = 'Windows File Recovery (winfr)'; Category = 'OssSystem'; WingetId = '9N26S50LN705'; Source = 'msstore'; SilentArgs = ''; FilePattern = '*winfr*'; TechPack = $false },
    [PSCustomObject]@{ Id = 'DiskDrill'; Name = 'Disk Drill (Data Recovery)'; Category = 'OssSystem'; WingetId = 'CleverFiles.DiskDrill'; Source = 'winget'; SilentArgs = ''; FilePattern = '*DiskDrill*'; TechPack = $false },
    [PSCustomObject]@{ Id = 'Recuva'; Name = 'Recuva (Undelete)'; Category = 'OssSystem'; WingetId = 'Piriform.Recuva'; Source = 'winget'; SilentArgs = ''; FilePattern = '*Recuva*'; TechPack = $false },
# === Open source: desktop & Windows tweaks (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssFlowLauncherFlowLauncher'; Name = 'Flow Launcher'; Category = 'OssDesktop'; WingetId = 'Flow-Launcher.Flow-Launcher'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FlowLauncher*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFilesCommunityFiles'; Name = 'Files (Modern Explorer)'; Category = 'OssDesktop'; WingetId = 'FilesCommunity.Files'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Files*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssvalinetExplorerPatcher'; Name = 'ExplorerPatcher (Classic Taskbar)'; Category = 'OssDesktop'; WingetId = 'valinet.ExplorerPatcher'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ExplorerPatc*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOpenShellOpenShellMenu'; Name = 'Open-Shell (Classic Start)'; Category = 'OssDesktop'; WingetId = 'Open-Shell.Open-Shell-Menu'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OpenShell*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNilesoftShell'; Name = 'Nilesoft Shell (Context Menu)'; Category = 'OssDesktop'; WingetId = 'Nilesoft.Shell'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NilesoftShel*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRamenSoftwareWindhawk'; Name = 'Windhawk (Windows Mods)'; Category = 'OssDesktop'; WingetId = 'RamenSoftware.Windhawk'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Windhawk*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCharlesMiletteTranslucentTB'; Name = 'TranslucentTB'; Category = 'OssDesktop'; WingetId = 'CharlesMilette.TranslucentTB'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TranslucentT*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAltSnapAltSnap'; Name = 'AltSnap (Window Drag)'; Category = 'OssDesktop'; WingetId = 'AltSnap.AltSnap'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AltSnap*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossglzrioglazewm'; Name = 'GlazeWM (Tiling)'; Category = 'OssDesktop'; WingetId = 'glzr-io.glazewm'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GlazeWM*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDittoDitto'; Name = 'Ditto Clipboard'; Category = 'OssDesktop'; WingetId = 'Ditto.Ditto'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DittoClipboa*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OsshlukCopyQ'; Name = 'CopyQ Clipboard'; Category = 'OssDesktop'; WingetId = 'hluk.CopyQ'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*CopyQClipboa*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssEspansoEspanso'; Name = 'Espanso (Text Expander)'; Category = 'OssDesktop'; WingetId = 'Espanso.Espanso'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Espanso*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAutoHotkeyAutoHotkey'; Name = 'AutoHotkey'; Category = 'OssDesktop'; WingetId = 'AutoHotkey.AutoHotkey'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AutoHotkey*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRainmeterRainmeter'; Name = 'Rainmeter'; Category = 'OssDesktop'; WingetId = 'Rainmeter.Rainmeter'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Rainmeter*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssrocksdanisterLivelyWallpaper'; Name = 'Lively Wallpaper'; Category = 'OssDesktop'; WingetId = 'rocksdanister.LivelyWallpaper'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LivelyWallpa*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssQLWinQuickLook'; Name = 'QuickLook (Space Preview)'; Category = 'OssDesktop'; WingetId = 'QL-Win.QuickLook'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*QuickLook*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssemoachtMonitorian'; Name = 'Monitorian (Brightness)'; Category = 'OssDesktop'; WingetId = 'emoacht.Monitorian'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Monitorian*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAntoineAflaloSoundSwitch'; Name = 'SoundSwitch (Audio Device Hotkey)'; Category = 'OssDesktop'; WingetId = 'AntoineAflalo.SoundSwitch'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SoundSwitch*'; TechPack = $false },
        # === Open source: security & privacy (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssHenrysimplewall'; Name = 'simplewall (Firewall)'; Category = 'OssSecurity'; WingetId = 'Henry++.simplewall'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*simplewall*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSafingPortmaster'; Name = 'Portmaster (App Firewall)'; Category = 'OssSecurity'; WingetId = 'Safing.Portmaster'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Portmaster*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCiscoClamAV'; Name = 'ClamAV Antivirus'; Category = 'OssSecurity'; WingetId = 'Cisco.ClamAV'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ClamAVAntivi*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossundergroundwiresprivacysexy'; Name = 'privacy.sexy (Privacy Scripts)'; Category = 'OssSecurity'; WingetId = 'undergroundwires.privacy.sexy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*privacysexy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDominikReichlKeePass'; Name = 'KeePass'; Category = 'OssSecurity'; WingetId = 'DominikReichl.KeePass'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*KeePass*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossenteioauthdesktop'; Name = 'Ente Auth (2FA)'; Category = 'OssSecurity'; WingetId = 'ente-io.auth-desktop'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*EnteAuth*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssCryptomatorCryptomator'; Name = 'Cryptomator (Cloud Encryption)'; Category = 'OssSecurity'; WingetId = 'Cryptomator.Cryptomator'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Cryptomator*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOpenWhisperSystemsSignal'; Name = 'Signal'; Category = 'OssSecurity'; WingetId = 'OpenWhisperSystems.Signal'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Signal*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBraveBrave'; Name = 'Brave Browser'; Category = 'OssSecurity'; WingetId = 'Brave.Brave'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*BraveBrowser*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssLibreWolfLibreWolf'; Name = 'LibreWolf Browser'; Category = 'OssSecurity'; WingetId = 'LibreWolf.LibreWolf'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LibreWolfBro*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGnuPGGpg4win'; Name = 'Gpg4win (Email & File Encryption)'; Category = 'OssSecurity'; WingetId = 'GnuPG.Gpg4win'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Gpg4win*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOnionShareOnionShare'; Name = 'OnionShare (Anonymous Sharing)'; Category = 'OssSecurity'; WingetId = 'OnionShare.OnionShare'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OnionShare*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssTorProjectTorBrowser'; Name = 'Tor Browser'; Category = 'OssSecurity'; WingetId = 'TorProject.TorBrowser'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TorBrowser*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssProtonProtonVPN'; Name = 'Proton VPN'; Category = 'OssSecurity'; WingetId = 'Proton.ProtonVPN'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ProtonVPN*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssMullvadVPNMullvadVPN'; Name = 'Mullvad VPN'; Category = 'OssSecurity'; WingetId = 'MullvadVPN.MullvadVPN'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MullvadVPN*'; TechPack = $false },
        # === Open source: network, remote, sync & backup (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssKopiaKopiaUI'; Name = 'KopiaUI (Backup)'; Category = 'OssNet'; WingetId = 'Kopia.KopiaUI'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*KopiaUI*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDuplicatiDuplicati'; Name = 'Duplicati (Backup)'; Category = 'OssNet'; WingetId = 'Duplicati.Duplicati'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Duplicati*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossresticrestic'; Name = 'restic (Backup CLI)'; Category = 'OssNet'; WingetId = 'restic.restic'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*restic*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRcloneRclone'; Name = 'Rclone (Cloud Sync CLI)'; Category = 'OssNet'; WingetId = 'Rclone.Rclone'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Rclone*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSyncthingSyncthing'; Name = 'Syncthing (P2P Sync)'; Category = 'OssNet'; WingetId = 'Syncthing.Syncthing'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Syncthing*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSyncTrayzorSyncTrayzor'; Name = 'SyncTrayzor (Syncthing GUI)'; Category = 'OssNet'; WingetId = 'SyncTrayzor.SyncTrayzor'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SyncTrayzor*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssmRemoteNGmRemoteNG'; Name = 'mRemoteNG (RDP/SSH Manager)'; Category = 'OssNet'; WingetId = 'mRemoteNG.mRemoteNG'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*mRemoteNG*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFujiAppleTrippy'; Name = 'Trippy (Traceroute TUI)'; Category = 'OssNet'; WingetId = 'FujiApple.Trippy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Trippy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssTigerVNCTigerVNC'; Name = 'TigerVNC Viewer'; Category = 'OssNet'; WingetId = 'TigerVNC.TigerVNC'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TigerVNCView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGlavSoftTightVNC'; Name = 'TightVNC'; Category = 'OssNet'; WingetId = 'GlavSoft.TightVNC'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TightVNC*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssMoonlightGameStreamingProjectMoonlight'; Name = 'Moonlight (Game Streaming)'; Category = 'OssNet'; WingetId = 'MoonlightGameStreamingProject.Moonlight'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Moonlight*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssLizardByteSunshine'; Name = 'Sunshine (Streaming Host)'; Category = 'OssNet'; WingetId = 'LizardByte.Sunshine'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Sunshine*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNetbirdNetbird'; Name = 'NetBird (Mesh VPN)'; Category = 'OssNet'; WingetId = 'Netbird.Netbird'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NetBird*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossschollzcroc'; Name = 'croc (Send Files)'; Category = 'OssNet'; WingetId = 'schollz.croc'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*croc*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNextcloudNextcloudDesktop'; Name = 'Nextcloud Desktop'; Category = 'OssNet'; WingetId = 'Nextcloud.NextcloudDesktop'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NextcloudDes*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossmtkennerlyludusavi'; Name = 'Ludusavi (Game Save Backup)'; Category = 'OssNet'; WingetId = 'mtkennerly.ludusavi'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Ludusavi*'; TechPack = $false },
        # === Open source: terminal & command line (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssMicrosoftEdit'; Name = 'Microsoft Edit (Terminal Editor)'; Category = 'OssCli'; WingetId = 'Microsoft.Edit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MicrosoftEdi*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssEugenyTabby'; Name = 'Tabby Terminal (SSH/Serial)'; Category = 'OssCli'; WingetId = 'Eugeny.Tabby'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TabbyTermina*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osswezwezterm'; Name = 'WezTerm'; Category = 'OssCli'; WingetId = 'wez.wezterm'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WezTerm*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAlacrittyAlacritty'; Name = 'Alacritty'; Category = 'OssCli'; WingetId = 'Alacritty.Alacritty'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Alacritty*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGitHubcli'; Name = 'GitHub CLI'; Category = 'OssCli'; WingetId = 'GitHub.cli'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GitHubCLI*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssJesseDuffieldlazygit'; Name = 'lazygit'; Category = 'OssCli'; WingetId = 'JesseDuffield.lazygit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*lazygit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNeovimNeovim'; Name = 'Neovim'; Category = 'OssCli'; WingetId = 'Neovim.Neovim'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Neovim*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OsscURLcURL'; Name = 'cURL'; Category = 'OssCli'; WingetId = 'cURL.cURL'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*cURL*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossjqlangjq'; Name = 'jq (JSON CLI)'; Category = 'OssCli'; WingetId = 'jqlang.jq'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'jq-*-windows*.exe|jq-windows*.exe'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBurntSushiripgrepMSVC'; Name = 'ripgrep'; Category = 'OssCli'; WingetId = 'BurntSushi.ripgrep.MSVC'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ripgrep*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossjunegunnfzf'; Name = 'fzf'; Category = 'OssCli'; WingetId = 'junegunn.fzf'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'fzf-*-windows*.zip|fzf.exe'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssFastfetchcliFastfetch'; Name = 'Fastfetch (System Info CLI)'; Category = 'OssCli'; WingetId = 'Fastfetch-cli.Fastfetch'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Fastfetch*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossaristocratosbtop4win'; Name = 'btop4win (Resource Monitor)'; Category = 'OssCli'; WingetId = 'aristocratos.btop4win'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*btop4win*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossgerardoggsudo'; Name = 'gsudo (sudo for Windows)'; Category = 'OssCli'; WingetId = 'gerardog.gsudo'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*gsudo*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osschrisant996Clink'; Name = 'Clink (Better CMD)'; Category = 'OssCli'; WingetId = 'chrisant996.Clink'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Clink*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssJanDeDobbeleerOhMyPosh'; Name = 'Oh My Posh (Prompt Themes)'; Category = 'OssCli'; WingetId = 'JanDeDobbeleer.OhMyPosh'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*OhMyPosh*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssStarshipStarship'; Name = 'Starship (Prompt)'; Category = 'OssCli'; WingetId = 'Starship.Starship'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Starship*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossajeetdsouzazoxide'; Name = 'zoxide (Smart cd)'; Category = 'OssCli'; WingetId = 'ajeetdsouza.zoxide'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*zoxide*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osssharkdpbat'; Name = 'bat (cat with colours)'; Category = 'OssCli'; WingetId = 'sharkdp.bat'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'bat-v*-windows*.zip|bat-*-windows*.zip'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osssharkdpfd'; Name = 'fd (Find Files)'; Category = 'OssCli'; WingetId = 'sharkdp.fd'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'fd-v*-windows*.zip|fd-*-windows*.zip'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osssharkdphyperfine'; Name = 'hyperfine (Benchmark)'; Category = 'OssCli'; WingetId = 'sharkdp.hyperfine'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*hyperfine*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossezacommunityeza'; Name = 'eza (Better ls)'; Category = 'OssCli'; WingetId = 'eza-community.eza'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'eza-*-windows*.zip|eza.exe'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossbootandydust'; Name = 'dust (Disk Usage CLI)'; Category = 'OssCli'; WingetId = 'bootandy.dust'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'dust-v*-windows*.zip|dust-*-windows*.zip'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssHelixHelix'; Name = 'Helix Editor'; Category = 'OssCli'; WingetId = 'Helix.Helix'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*HelixEditor*'; TechPack = $false },
        # === Open source: development & local AI (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssWinMergeWinMerge'; Name = 'WinMerge (Diff/Merge)'; Category = 'OssDev'; WingetId = 'WinMerge.WinMerge'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WinMerge*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGitHubGitHubDesktop'; Name = 'GitHub Desktop'; Category = 'OssDev'; WingetId = 'GitHub.GitHubDesktop'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GitHubDeskto*'; TechPack = $false },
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
        [PSCustomObject]@{ Id = 'OssVSCodiumVSCodium'; Name = 'VSCodium'; Category = 'OssDev'; WingetId = 'VSCodium.VSCodium'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*VSCodium*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssZedIndustriesZed'; Name = 'Zed Editor'; Category = 'OssDev'; WingetId = 'ZedIndustries.Zed'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ZedEditor*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGitExtensionsTeamGitExtensions'; Name = 'Git Extensions'; Category = 'OssDev'; WingetId = 'GitExtensionsTeam.GitExtensions'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GitExtension*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssTortoiseGitTortoiseGit'; Name = 'TortoiseGit'; Category = 'OssDev'; WingetId = 'TortoiseGit.TortoiseGit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*TortoiseGit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGoLangGo'; Name = 'Go'; Category = 'OssDev'; WingetId = 'GoLang.Go'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'go1*.windows-*.msi'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRustlangRustup'; Name = 'Rustup (Rust)'; Category = 'OssDev'; WingetId = 'Rustlang.Rustup'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Rustup*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDenoLandDeno'; Name = 'Deno'; Category = 'OssDev'; WingetId = 'DenoLand.Deno'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Deno*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssOvenshBun'; Name = 'Bun'; Category = 'OssDev'; WingetId = 'Oven-sh.Bun'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'bun-windows*.zip|bun-*-windows*.zip'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossastralshuv'; Name = 'uv (Python Manager)'; Category = 'OssDev'; WingetId = 'astral-sh.uv'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'uv-*-windows*.zip|uv-installer.exe'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssHeidiSQLHeidiSQL'; Name = 'HeidiSQL'; Category = 'OssDev'; WingetId = 'HeidiSQL.HeidiSQL'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*HeidiSQL*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssBrunoBruno'; Name = 'Bruno (API Client)'; Category = 'OssDev'; WingetId = 'Bruno.Bruno'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Bruno*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssSUSERancherDesktop'; Name = 'Rancher Desktop'; Category = 'OssDev'; WingetId = 'SUSE.RancherDesktop'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*RancherDeskt*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssJanJan'; Name = 'Jan (Local AI)'; Category = 'OssDev'; WingetId = 'Jan.Jan'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'Jan_*.exe|Jan-*.exe'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssKitwareCMake'; Name = 'CMake'; Category = 'OssDev'; WingetId = 'Kitware.CMake'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*CMake*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssPulsarEditPulsar'; Name = 'Pulsar (Atom)'; Category = 'OssDev'; WingetId = 'Pulsar-Edit.Pulsar'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Pulsar*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssKDEKate'; Name = 'Kate'; Category = 'OssDev'; WingetId = 'KDE.Kate'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Kate*'; TechPack = $false },
        # === Open source: office & documents (from GitHub, checked in winget) ===
        [PSCustomObject]@{ Id = 'OssTheDocumentFoundationLibreOffice'; Name = 'LibreOffice'; Category = 'OssOffice'; WingetId = 'TheDocumentFoundation.LibreOffice'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LibreOffice*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssPDFsamPDFsam'; Name = 'PDFsam Basic (PDF Split/Merge)'; Category = 'OssOffice'; WingetId = 'PDFsam.PDFsam'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PDFsamBasic*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGiorgiotaniPeazip'; Name = 'PeaZip'; Category = 'OssOffice'; WingetId = 'Giorgiotani.Peazip'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PeaZip*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osscalibrecalibre'; Name = 'calibre (eBooks)'; Category = 'OssOffice'; WingetId = 'calibre.calibre'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*calibre*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssJoplinJoplin'; Name = 'Joplin Notes'; Category = 'OssOffice'; WingetId = 'Joplin.Joplin'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*JoplinNotes*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssLogseqLogseq'; Name = 'Logseq'; Category = 'OssOffice'; WingetId = 'Logseq.Logseq'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Logseq*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssZettlrZettlr'; Name = 'Zettlr (Markdown)'; Category = 'OssOffice'; WingetId = 'Zettlr.Zettlr'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Zettlr*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssMozillaThunderbird'; Name = 'Thunderbird Mail'; Category = 'OssOffice'; WingetId = 'Mozilla.Thunderbird'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ThunderbirdM*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssONLYOFFICEDesktopEditors'; Name = 'ONLYOFFICE'; Category = 'OssOffice'; WingetId = 'ONLYOFFICE.DesktopEditors'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ONLYOFFICE*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssKDEOkular'; Name = 'Okular (Document Viewer)'; Category = 'OssOffice'; WingetId = 'KDE.Okular'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Okular*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssXournalXournal'; Name = 'Xournal++ (Handwriting & PDF)'; Category = 'OssOffice'; WingetId = 'Xournal++.Xournal++'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Xournal*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssJGraphDraw'; Name = 'draw.io (Diagrams)'; Category = 'OssOffice'; WingetId = 'JGraph.Draw'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*drawio*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssDigitalScholarZotero'; Name = 'Zotero (References)'; Category = 'OssOffice'; WingetId = 'DigitalScholar.Zotero'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Zotero*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssAppFlowyAppFlowy'; Name = 'AppFlowy (Notion Alternative)'; Category = 'OssOffice'; WingetId = 'AppFlowy.AppFlowy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AppFlowy*'; TechPack = $false },
        # === Open source: media & graphics (from GitHub, checked in winget) ===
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
        [PSCustomObject]@{ Id = 'OssqBittorrentqBittorrent'; Name = 'qBittorrent'; Category = 'OssMedia'; WingetId = 'qBittorrent.qBittorrent'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*qBittorrent*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossytdlpytdlp'; Name = 'yt-dlp (Video Download CLI)'; Category = 'OssMedia'; WingetId = 'yt-dlp.yt-dlp'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ytdlp*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssGyanFFmpeg'; Name = 'FFmpeg'; Category = 'OssMedia'; WingetId = 'Gyan.FFmpeg'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FFmpeg*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssPintaPinta'; Name = 'Pinta (Simple Paint)'; Category = 'OssMedia'; WingetId = 'Pinta.Pinta'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Pinta*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ossdarktabledarktable'; Name = 'darktable (RAW Photos)'; Category = 'OssMedia'; WingetId = 'darktable.darktable'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*darktable*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssRawTherapeeRawTherapee'; Name = 'RawTherapee'; Category = 'OssMedia'; WingetId = 'RawTherapee.RawTherapee'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*RawTherapee*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssXBMCFoundationKodi'; Name = 'Kodi (Media Center)'; Category = 'OssMedia'; WingetId = 'XBMCFoundation.Kodi'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Kodi*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssNikseSubtitleEdit'; Name = 'Subtitle Edit'; Category = 'OssMedia'; WingetId = 'Nikse.SubtitleEdit'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SubtitleEdit*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssMusescoreMusescore'; Name = 'MuseScore (Sheet Music)'; Category = 'OssMedia'; WingetId = 'Musescore.Musescore'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MuseScore*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'OssImageMagickImageMagick'; Name = 'ImageMagick'; Category = 'OssMedia'; WingetId = 'ImageMagick.ImageMagick'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ImageMagick*'; TechPack = $false },
        # === Wave B/C + extras 2026-12-21 (winget manifest verified, lightweight cards only) ===
        [PSCustomObject]@{ Id = 'Winhance'; Name = 'Winhance (Debloat + ISO)'; Category = 'OssDesktop'; WingetId = 'memstechtips.Winhance'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Winhance*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SophiaScript'; Name = 'Sophia Script (150+ Tweaks)'; Category = 'OssDesktop'; WingetId = 'TeamSophia.SophiaScript'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SophiaScript*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SDIO'; Name = 'Snappy Driver Installer Origin'; Category = 'OssSystem'; WingetId = 'GlennDelahoy.SnappyDriverInstallerOrigin'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SnappyDriver*|*SDIO*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'HiBitUninstaller'; Name = 'HiBit Uninstaller'; Category = 'OssSystem'; WingetId = 'HiBitSoftware.HiBitUninstaller'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*HiBitUninstaller*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'GSmartControl'; Name = 'GSmartControl (SMART GUI)'; Category = 'OssSystem'; WingetId = 'AlexanderShaduri.GSmartControl'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*GSmartControl*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ConfigureDefender'; Name = 'ConfigureDefender'; Category = 'OssSecurity'; WingetId = 'AndyFul.ConfigureDefender'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ConfigureDefender*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DnscryptProxy'; Name = 'dnscrypt-proxy'; Category = 'OssNet'; WingetId = 'DNSCrypt.dnscrypt-proxy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*dnscrypt*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'AdGuardHome'; Name = 'AdGuard Home'; Category = 'OssNet'; WingetId = 'AdGuard.AdGuardHome'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AdGuardHome*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ZeroTier'; Name = 'ZeroTier One'; Category = 'OssNet'; WingetId = 'ZeroTier.ZeroTierOne'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ZeroTier*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WindTerm'; Name = 'WindTerm (SSH/SFTP/Serial)'; Category = 'OssNet'; WingetId = 'kingToolbox.WindTerm'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WindTerm*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WingetAutoUpdate'; Name = 'Winget-AutoUpdate'; Category = 'OssSystem'; WingetId = 'Romanitho.Winget-AutoUpdate'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Winget-AutoUpdate*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Topgrade'; Name = 'topgrade (Update Everything)'; Category = 'OssCli'; WingetId = 'topgrade-rs.topgrade'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*topgrade*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'VeeamAgent'; Name = 'Veeam Agent Free'; Category = 'OssSystem'; WingetId = 'Veeam.VeeamAgent'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*VeeamAgent*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'YaraX'; Name = 'YARA-X'; Category = 'OssSecurity'; WingetId = 'VirusTotal.YARA-X'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*YARA-X*|*yara-x*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'LatencyMon'; Name = 'LatencyMon'; Category = 'OssSystem'; WingetId = 'Resplendence.LatencyMon'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LatencyMon*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SoftPerfectNetScan'; Name = 'SoftPerfect Network Scanner'; Category = 'OssNet'; WingetId = 'SoftPerfect.NetworkScanner'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NetworkScanner*|*netscan*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NetSetMan'; Name = 'NetSetMan'; Category = 'OssNet'; WingetId = 'NetSetMan.NetSetMan'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NetSetMan*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'YubiKeyManager'; Name = 'YubiKey Manager'; Category = 'OssSecurity'; WingetId = 'Yubico.YubikeyManager'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*YubiKeyManager*|*YubikeyManager*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirLastActivityView'; Name = 'LastActivityView'; Category = 'OssSystem'; WingetId = 'NirSoft.LastActivityView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LastActivityView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirUSBLogView'; Name = 'USBLogView'; Category = 'OssSystem'; WingetId = 'NirSoft.USBLogView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*USBLogView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirNetRouteView'; Name = 'NetRouteView'; Category = 'OssNet'; WingetId = 'NirSoft.NetRouteView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NetRouteView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirNetworkOpenedFiles'; Name = 'NetworkOpenedFiles'; Category = 'OssNet'; WingetId = 'NirSoft.NetworkOpenedFiles'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NetworkOpenedFiles*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirAdvancedRun'; Name = 'AdvancedRun'; Category = 'OssSystem'; WingetId = 'NirSoft.AdvancedRun'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AdvancedRun*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirRegistryChangesView'; Name = 'RegistryChangesView'; Category = 'OssSystem'; WingetId = 'NirSoft.RegistryChangesView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*RegistryChangesView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirShellMenuView'; Name = 'ShellMenuView'; Category = 'OssDesktop'; WingetId = 'NirSoft.ShellMenuView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ShellMenuView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirIPNetInfo'; Name = 'IPNetInfo'; Category = 'OssNet'; WingetId = 'NirSoft.IPNetInfo'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*IPNetInfo*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirWakeMeOnLan'; Name = 'WakeMeOnLan'; Category = 'OssNet'; WingetId = 'NirSoft.WakeMeOnLan'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WakeMeOnLan*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirSimpleProgramDebugger'; Name = 'SimpleProgramDebugger'; Category = 'OssDev'; WingetId = 'NirSoft.SimpleProgramDebugger'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SimpleProgramDebugger*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirInstalledPackagesView'; Name = 'InstalledPackagesView'; Category = 'OssSystem'; WingetId = 'NirSoft.InstalledPackagesView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*InstalledPackagesView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirUninstallView'; Name = 'UninstallView'; Category = 'OssSystem'; WingetId = 'NirSoft.UninstallView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*UninstallView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirWhatIsHang'; Name = 'WhatIsHang'; Category = 'OssSystem'; WingetId = 'NirSoft.WhatIsHang'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WhatIsHang*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirAppCrashView'; Name = 'AppCrashView'; Category = 'OssSystem'; WingetId = 'NirSoft.AppCrashView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AppCrashView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WhyNotWin11'; Name = 'WhyNotWin11 (Win11 Check)'; Category = 'OssSystem'; WingetId = 'rcmaehl.WhyNotWin11'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WhyNotWin11*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NAPS2'; Name = 'NAPS2 (Scan to PDF)'; Category = 'OssOffice'; WingetId = 'Cyanfish.NAPS2'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NAPS2*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Scrcpy'; Name = 'scrcpy (Android Mirror)'; Category = 'OssNet'; WingetId = 'Genymobile.scrcpy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Scrcpy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'PlatformTools'; Name = 'Google Platform Tools (adb)'; Category = 'OssDev'; WingetId = 'Google.PlatformTools'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*PlatformTools*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SshfsWin'; Name = 'SSHFS-Win'; Category = 'OssNet'; WingetId = 'SSHFS-Win.SSHFS-Win'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SshfsWin*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DiskSpd'; Name = 'Microsoft DiskSpd'; Category = 'OssSystem'; WingetId = 'Microsoft.DiskSpd'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DiskSpd*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Cloudflared'; Name = 'cloudflared (Tunnel)'; Category = 'OssNet'; WingetId = 'Cloudflare.cloudflared'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Cloudflared*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Syft'; Name = 'Syft (SBOM)'; Category = 'OssSecurity'; WingetId = 'Anchore.Syft'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Syft*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Cosign'; Name = 'Cosign (Signing)'; Category = 'OssSecurity'; WingetId = 'Sigstore.Cosign'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Cosign*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Gitleaks'; Name = 'Gitleaks (Secret Scan)'; Category = 'OssSecurity'; WingetId = 'Gitleaks.Gitleaks'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Gitleaks*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'HxD'; Name = 'HxD Hex Editor'; Category = 'OssDev'; WingetId = 'MHNexus.HxD'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'HxD*.exe|HxD*.zip'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Duf'; Name = 'duf (Disk Usage)'; Category = 'OssCli'; WingetId = 'muesli.duf'; Source = 'winget'; SilentArgs = '/S'; FilePattern = 'duf_*.zip|duf.exe'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Micro'; Name = 'micro (Terminal Editor)'; Category = 'OssCli'; WingetId = 'zyedidia.micro'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Micro*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'ExifTool'; Name = 'ExifTool'; Category = 'OssMedia'; WingetId = 'OliverBetz.ExifTool'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*ExifTool*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Aria2'; Name = 'aria2 (Downloader)'; Category = 'OssCli'; WingetId = 'aria2.aria2'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Aria2*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SysHandle'; Name = 'Sysinternals Handle'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.Handle'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SysHandle*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SysSigcheck'; Name = 'Sysinternals Sigcheck'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.Sigcheck'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SysSigcheck*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SysZoomIt'; Name = 'Sysinternals ZoomIt'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.ZoomIt'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SysZoomIt*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SysBgInfo'; Name = 'Sysinternals BGInfo'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.BGInfo'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SysBgInfo*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SysRdcMan'; Name = 'Sysinternals RDCMan'; Category = 'Sysinternals'; WingetId = 'Microsoft.Sysinternals.RDCMan'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SysRdcMan*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'UsbTreeView'; Name = 'USB Device Tree Viewer'; Category = 'OssSystem'; WingetId = 'UweSieber.UsbTreeView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*UsbTreeView*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'KdeConnect'; Name = 'KDE Connect'; Category = 'OssDesktop'; WingetId = 'KDE.KDEConnect'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*KdeConnect*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'AdvancedIpScanner'; Name = 'Advanced IP Scanner'; Category = 'OssNet'; WingetId = 'Famatech.AdvancedIPScanner'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*AdvancedIpScanner*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Trivy'; Name = 'Trivy (Vuln Scanner)'; Category = 'OssSecurity'; WingetId = 'AquaSecurity.Trivy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Trivy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Mkcert'; Name = 'mkcert (Local Certs)'; Category = 'OssDev'; WingetId = 'FiloSottile.mkcert'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Mkcert*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Osquery'; Name = 'osquery'; Category = 'OssSecurity'; WingetId = 'osquery.osquery'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Osquery*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SandboxiePlus'; Name = 'Sandboxie Plus'; Category = 'OssSecurity'; WingetId = 'Sandboxie.Plus'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SandboxiePlus*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DuckDb'; Name = 'DuckDB CLI'; Category = 'OssDev'; WingetId = 'DuckDB.cli'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DuckDb*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Difftastic'; Name = 'difftastic (Diff)'; Category = 'OssCli'; WingetId = 'Wilfred.difftastic'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Difftastic*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Bottom'; Name = 'bottom (System Monitor)'; Category = 'OssCli'; WingetId = 'Clement.bottom'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Bottom*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NotepadNext'; Name = 'NotepadNext'; Category = 'OssDesktop'; WingetId = 'dail8859.NotepadNext'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*NotepadNext*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Just'; Name = 'just (Task Runner)'; Category = 'OssDev'; WingetId = 'Casey.Just'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Just*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DbBrowserSqlite'; Name = 'DB Browser for SQLite'; Category = 'OssDev'; WingetId = 'DBBrowserForSQLite.DBBrowserForSQLite'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DbBrowserSqlite*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Typst'; Name = 'Typst'; Category = 'OssOffice'; WingetId = 'Typst.Typst'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Typst*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'MkvToolNix'; Name = 'MKVToolNix'; Category = 'OssMedia'; WingetId = 'MoritzBunkus.MKVToolNix'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MkvToolNix*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'FarManager'; Name = 'Far Manager'; Category = 'OssDesktop'; WingetId = 'FarManager.FarManager'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FarManager*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Ksnip'; Name = 'ksnip (Screenshots)'; Category = 'OssDesktop'; WingetId = 'ksnip.ksnip'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Ksnip*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'RaspberryPiImager'; Name = 'Raspberry Pi Imager'; Category = 'OssSystem'; WingetId = 'RaspberryPiFoundation.RaspberryPiImager'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*RaspberryPiImager*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'IlsPy'; Name = 'ILSpy (.NET Decompiler)'; Category = 'OssDev'; WingetId = 'icsharpcode.ILSpy'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*IlsPy*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'WinDbg'; Name = 'Microsoft WinDbg'; Category = 'OssDev'; WingetId = 'Microsoft.WinDbg'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*WinDbg*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'InnoSetup'; Name = 'Inno Setup'; Category = 'OssDev'; WingetId = 'JRSoftware.InnoSetup'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*InnoSetup*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Nsis'; Name = 'NSIS'; Category = 'OssDev'; WingetId = 'NSIS.NSIS'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Nsis*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'StirlingPdf'; Name = 'Stirling PDF'; Category = 'OssOffice'; WingetId = 'StirlingTools.StirlingPDF'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*StirlingPdf*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'MediaInfoGui'; Name = 'MediaInfo'; Category = 'OssMedia'; WingetId = 'MediaArea.MediaInfo.GUI'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*MediaInfoGui*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'Wget'; Name = 'Wget'; Category = 'OssCli'; WingetId = 'JernejSimoncic.Wget'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*Wget*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'HwMonitor'; Name = 'CPUID HWMonitor'; Category = 'Hardware'; WingetId = 'CPUID.HWMonitor'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*HwMonitor*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'IntelDsa'; Name = 'Intel Driver and Support Assistant'; Category = 'Hardware'; WingetId = 'Intel.IntelDriverAndSupportAssistant'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*IntelDsa*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'SeaTools'; Name = 'Seagate SeaTools'; Category = 'Hardware'; WingetId = 'Seagate.SeaTools'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*SeaTools*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'HpImageAssistant'; Name = 'HP Image Assistant'; Category = 'Hardware'; WingetId = 'HP.ImageAssistant'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*HpImageAssistant*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'DellCommandUpdate'; Name = 'Dell Command Update'; Category = 'Hardware'; WingetId = 'Dell.CommandUpdate.Universal'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*DellCommandUpdate*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'LenovoSystemUpdate'; Name = 'Lenovo System Update'; Category = 'Hardware'; WingetId = 'Lenovo.SystemUpdate'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*LenovoSystemUpdate*'; TechPack = $false },
        [PSCustomObject]@{ Id = 'NirFullEventLogView'; Name = 'FullEventLogView'; Category = 'OssSystem'; WingetId = 'NirSoft.FullEventLogView'; Source = 'winget'; SilentArgs = '/S'; FilePattern = '*FullEventLogView*'; TechPack = $false }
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
        $wgInfo = Resolve-WinGetExitCode -ExitCode ([int]$LASTEXITCODE)
        if ($wgInfo.TreatAsOk) {
            & $log "$($App.Name): $($wgInfo.MessageEn) | $($wgInfo.MessageHe)" 'OK'
            return $true
        }
        else {
            & $log "$($App.Name): $($wgInfo.MessageEn) ($($wgInfo.Code) / $($wgInfo.Hex))" 'WARN'
            & $log "  $($wgInfo.MessageHe)" 'WARN'
            return $false
        }
    }
    catch {
        & $log "winget failed for $($App.Name): $($_.Exception.Message)" 'ERR'
        return $false
    }
}

function Resolve-WinGetExitCode {
    param([Parameter(Mandatory)][int]$ExitCode)

    $hex = '0x' + ([int32]$ExitCode).ToString('X8')
    switch ($ExitCode) {
        0 {
            return [PSCustomObject]@{
                Code = 0; Hex = $hex; TreatAsOk = $true; Level = 'OK'
                MessageEn = 'Installed successfully'
                MessageHe = 'הותקן בהצלחה'
            }
        }
        3010 {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $true; Level = 'OK'
                MessageEn = 'Installed successfully (restart required to complete)'
                MessageHe = 'הותקן בהצלחה (נדרשת הפעלה מחדש להשלמה)'
            }
        }
        -1978335189 {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $true; Level = 'OK'
                MessageEn = 'Already installed and up to date (no newer update available)'
                MessageHe = 'התוכנה כבר מותקנת ומעודכנת לגרסה האחרונה'
            }
        }
        -1978335090 {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $false; Level = 'WARN'
                MessageEn = 'Already installed via a different installer type (e.g. built-in Windows EXE vs MSI); winget skipped in-place upgrade to avoid conflicts'
                MessageHe = 'התוכנה כבר מותקנת מראש עם סוג מתקין שונה (כמו Edge המובנה ב-Windows מול MSI), ולכן winget דילג כדי לא ליצור התנגשות'
            }
        }
        -1978335212 {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $false; Level = 'WARN'
                MessageEn = 'No compatible installer found for this Windows version or CPU architecture'
                MessageHe = 'לא נמצא מתקין תואם לגרסת ה-Windows או לארכיטקטורה של המחשב'
            }
        }
        -1978335187 {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $false; Level = 'WARN'
                MessageEn = 'Application is currently running; close it and retry'
                MessageHe = 'התוכנה פתוחה כרגע ברקע — סגור אותה ונסה שוב'
            }
        }
        -1978335216 {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $false; Level = 'WARN'
                MessageEn = 'Installer security hash mismatch in upstream manifest'
                MessageHe = 'אימות האבטחה (Hash) של מתקין היצרן נכשל'
            }
        }
        -1978335195 {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $false; Level = 'WARN'
                MessageEn = 'Microsoft Store installation is blocked by system policy'
                MessageHe = 'התקנה מ-Microsoft Store חסומה במדיניות המערכת'
            }
        }
        default {
            return [PSCustomObject]@{
                Code = $ExitCode; Hex = $hex; TreatAsOk = $false; Level = 'WARN'
                MessageEn = "winget returned exit code $ExitCode ($hex)"
                MessageHe = "winget החזיר קוד יציאה $ExitCode ($hex)"
            }
        }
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
            $payloadFiles = @(Get-ChildItem -LiteralPath $targetDir -File -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notin @('SHA256SUMS.txt', 'VERIFY-INSTRUCTIONS.txt') } |
                Sort-Object FullName)
            if ($payloadFiles.Count -eq 0) {
                & $log "winget reported success, but no installer files were found in $targetDir." 'WARN'
                return $false
            }

            $manifestLines = [System.Collections.Generic.List[string]]::new()
            foreach ($file in $payloadFiles) {
                $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
                $relativePath = $file.FullName.Substring($targetDir.TrimEnd('\').Length).TrimStart('\')
                $manifestLines.Add("$hash  $relativePath")
                & $log "SHA-256 $hash  $relativePath" 'INFO'
            }
            $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
            [System.IO.File]::WriteAllLines((Join-Path $targetDir 'SHA256SUMS.txt'), $manifestLines, $utf8NoBom)

            $instructions = @(
                "SHA-256 verification for $($App.Name) ($($App.WingetId))"
                ''
                'The hashes below identify the exact bytes saved in this folder.'
                'To check a file in PowerShell, run:'
                "Get-FileHash -Algorithm SHA256 -LiteralPath '.\<file-name>'"
                'Compare the SHA256 value with the matching line in SHA256SUMS.txt.'
                ''
                'A matching hash confirms file integrity relative to this manifest. It does not prove who published the app or that the app is safe. Check the publisher and, when available, the Digital Signatures tab. A checksum is not a code signature and does not disable antivirus scanning.'
            )
            [System.IO.File]::WriteAllLines((Join-Path $targetDir 'VERIFY-INSTRUCTIONS.txt'), $instructions, $utf8NoBom)
            & $log "Downloaded offline package for $($App.Name)." 'OK'
            & $log "Saved SHA256SUMS.txt and VERIFY-INSTRUCTIONS.txt in $targetDir." 'OK'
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
        'Google Chrome|Google.Chrome|browser', 'Mozilla Firefox|Mozilla.Firefox|browser', 'Brave|Brave.Brave|browser', 'Microsoft Edge|Microsoft.Edge|browser',
        '7-Zip|7zip.7zip|utilities', 'WinRAR|RARLab.WinRAR|utilities', 'NanaZip|M2Team.NanaZip|utilities',
        'VLC media player|VideoLAN.VLC|media', 'K-Lite Codec Pack Standard|CodecGuide.K-LiteCodecPack.Standard|media', 'Spotify|Spotify.Spotify|media', 'Audacity|Audacity.Audacity|media', 'OBS Studio|OBSProject.OBSStudio|media', 'HandBrake|HandBrake.HandBrake|media',
        'Notepad++|Notepad++.Notepad++|dev', 'Visual Studio Code|Microsoft.VisualStudioCode|dev', 'Git|Git.Git|dev', 'Python 3.13|Python.Python.3.13|dev', 'Node.js LTS|OpenJS.NodeJS.LTS|dev', 'PowerShell 7|Microsoft.PowerShell|dev', 'Windows Terminal|Microsoft.WindowsTerminal|dev', 'PowerToys|Microsoft.PowerToys|utilities',
        'Adobe Acrobat Reader|Adobe.Acrobat.Reader.64-bit|docs', 'SumatraPDF|SumatraPDF.SumatraPDF|docs', 'LibreOffice|TheDocumentFoundation.LibreOffice|docs', 'Zoom|Zoom.Zoom|comms', 'Microsoft Teams|Microsoft.Teams|comms', 'WhatsApp|9NKSQGP7F2NH|comms', 'Telegram|Telegram.TelegramDesktop|comms', 'Discord|Discord.Discord|comms',
        'TeamViewer|TeamViewer.TeamViewer|network', 'PuTTY|PuTTY.PuTTY|network', 'WinSCP|WinSCP.WinSCP|network', 'FileZilla|TimKosse.FileZilla.Client|network', 'Advanced IP Scanner|Famatech.AdvancedIPScanner|network', 'Wireshark|WiresharkFoundation.Wireshark|network',
        'CPU-Z|CPUID.CPU-Z|utilities', 'HWiNFO|REALiX.HWiNFO|utilities', 'CrystalDiskInfo|CrystalDewWorld.CrystalDiskInfo|utilities', 'CrystalDiskMark|CrystalDewWorld.CrystalDiskMark|utilities', 'Rufus|Rufus.Rufus|utilities', 'Ventoy|Ventoy.Ventoy|utilities', 'Everything|voidtools.Everything|utilities', 'TreeSize Free|JAMSoftware.TreeSize.Free|utilities', 'WizTree|AntibodySoftware.WizTree|utilities',
        'ShareX|ShareX.ShareX|media', 'Greenshot|Greenshot.Greenshot|media', 'qBittorrent|qBittorrent.qBittorrent|network', 'Steam|Valve.Steam|media', 'Malwarebytes|Malwarebytes.Malwarebytes|security', 'KeePassXC|KeePassXCTeam.KeePassXC|security', 'Bitwarden|Bitwarden.Bitwarden|security', 'Java Runtime (Temurin 21)|EclipseAdoptium.Temurin.21.JRE|dev', '.NET Desktop Runtime 8|Microsoft.DotNet.DesktopRuntime.8|dev', 'VC++ Redistributable 2015+ x64|Microsoft.VCRedist.2015+.x64|dev'
    )
    foreach ($item in $list) {
        $parts = $item -split '\|', 3
        $name = $parts[0]; $id = $parts[1]; $cat = if ($parts.Count -ge 3) { $parts[2] } else { 'utilities' }
        $icon = Get-TfxAppIcon $id
        [PSCustomObject]@{
            Name     = $name
            Id       = $id
            Version  = ''
            Category = $cat
            IconUrl  = $icon
            Letter   = $(if ($name.Trim()) { $name.Trim().Substring(0, 1).ToUpper() } else { '?' })
            Source   = $(if ($id -match '^[A-Z0-9]{12}$') { 'msstore' } else { 'winget' })
        }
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
    $icon = if ($App.icon) { "$($script:WinstallApi)/icons/$([uri]::EscapeDataString([string]$App.icon))" } else { Get-TfxAppIcon $id }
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

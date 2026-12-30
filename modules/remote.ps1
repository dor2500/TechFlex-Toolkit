# remote.ps1
# Remote support helpers: Quick Assist / Remote Desktop (mstsc, RDP on/off) and official-page links.
# AnyDesk/RustDesk integration was removed in v1.21.2.

function Start-QuickAssist {
    $qa = Get-AppxPackage -Name 'MicrosoftCorporationII.QuickAssist' -ErrorAction SilentlyContinue
    if ($qa) { Start-Process 'shell:AppsFolder\MicrosoftCorporationII.QuickAssist_8wekyb3d8bbwe!App'; return $true }
    $legacy = Join-Path $env:WINDIR 'System32\quickassist.exe'
    if (Test-Path $legacy) { Start-Process $legacy; return $true }
    return $false
}

function Set-RemoteDesktopEnabled {
    param([bool]$Enable = $true, [scriptblock]$LogCallback)
    $val = if ($Enable) { 0 } else { 1 }
    Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name 'fDenyTSConnections' -Value $val
    if ($Enable) {
        Enable-NetFirewallRule -DisplayGroup 'Remote Desktop' -ErrorAction SilentlyContinue
        Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name 'UserAuthentication' -Value 1
    } else {
        Disable-NetFirewallRule -DisplayGroup 'Remote Desktop' -ErrorAction SilentlyContinue
    }
    if ($LogCallback) { & $LogCallback "Remote Desktop $(if ($Enable) { 'enabled (NLA on, firewall rule open)' } else { 'disabled' })." 'OK' }
}

# TailRemote / CyberChef: lightweight OPENS links only. No bundled binary, no download/install from TechFlex.
function Get-TailRemoteExe {
    foreach ($c in @((Join-Path $env:ProgramFiles 'TailRemote\TailRemote.exe'), (Join-Path ${env:ProgramFiles(x86)} 'TailRemote\TailRemote.exe'))) {
        if (Test-Path -LiteralPath $c) { return $c }
    }
    $cmd = Get-Command 'tailremote' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}
function Open-TailRemote {
    $exe = Get-TailRemoteExe
    if ($exe) { Start-Process -FilePath $exe; return 'started' }
    Start-Process 'https://github.com/LewisOrton/tailremote/releases'
    return 'opened-official-releases'
}
function Open-CyberChef {
    Start-Process 'https://gchq.github.io/CyberChef/'
    return 'opened-official-site'
}

# Wave A OPENS (official pages only, no bundled binary/download):
function Open-Sniffnet { Start-Process 'https://github.com/GyulyVGC/sniffnet/releases'; return 'opened-official-releases' }
function Open-ServiWin { Start-Process 'https://www.nirsoft.net/utils/serviwin.html'; return 'opened-official-site' }
function Open-ADExplorer { Start-Process 'https://learn.microsoft.com/sysinternals/downloads/adexplorer'; return 'opened-official-site' }
function Open-PolicyAnalyzer { Start-Process 'https://www.microsoft.com/en-us/download/details.aspx?id=55319'; return 'opened-official-site' }

# Wave C OPENS (advanced, official pages only, no bundled binary/download; warnings on the cards):
function Open-MeshCentral { Start-Process 'https://github.com/Ylianst/MeshCentral/releases'; return 'opened-official-site' }
function Open-Pangolin { Start-Process 'https://github.com/fosrl/pangolin'; return 'opened-official-site' }
function Open-Hayabusa { Start-Process 'https://github.com/Yamato-Security/hayabusa/releases'; return 'opened-official-site' }
function Open-Capa { Start-Process 'https://github.com/mandiant/capa/releases'; return 'opened-official-site' }
function Open-Velociraptor { Start-Process 'https://github.com/Velocidex/velociraptor/releases'; return 'opened-official-site' }
function Open-TinyWall { Start-Process 'https://tinywall.pados.hu/'; return 'opened-official-site' }
function Open-PSAppDeployToolkit { Start-Process 'https://github.com/PSAppDeployToolkit/PSAppDeployToolkit'; return 'opened-official-site' }
function Open-PingCastle { Start-Process 'https://www.pingcastle.com/'; return 'opened-official-site' }
function Open-IntuneWinAppUtil { Start-Process 'https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool'; return 'opened-official-site' }
function Open-Rescuezilla { Start-Process 'https://rescuezilla.com/'; return 'opened-official-site' }
# Wave D OPENS (v1.18.0, official portals/tools only, no bundled binary/download):
function Open-MsConnectivityAnalyzer { Start-Process 'https://testconnectivity.microsoft.com/'; return 'opened-official-site' }
function Open-MsHeaderAnalyzer { Start-Process 'https://mha.azurewebsites.net/'; return 'opened-official-site' }
function Open-M365Admin { Start-Process 'https://admin.microsoft.com/'; return 'opened-official-site' }
function Open-EntraAdmin { Start-Process 'https://entra.microsoft.com/'; return 'opened-official-site' }
function Open-IntuneAdmin { Start-Process 'https://intune.microsoft.com/'; return 'opened-official-site' }
function Open-AzurePortal { Start-Process 'https://portal.azure.com/'; return 'opened-official-site' }
function Open-WindowsReleaseHealth { Start-Process 'https://learn.microsoft.com/windows/release-health/'; return 'opened-official-site' }
function Open-SysinternalsHome { Start-Process 'https://learn.microsoft.com/sysinternals/'; return 'opened-official-site' }
function Open-VirusTotal { Start-Process 'https://www.virustotal.com/'; return 'opened-official-site' }
function Open-HaveIBeenPwned { Start-Process 'https://haveibeenpwned.com/'; return 'opened-official-site' }
function Open-MxToolbox { Start-Process 'https://mxtoolbox.com/'; return 'opened-official-site' }
function Open-DnsChecker { Start-Process 'https://dnschecker.org/'; return 'opened-official-site' }
function Open-SslLabs { Start-Process 'https://www.ssllabs.com/ssltest/'; return 'opened-official-site' }
function Open-FastCom { Start-Process 'https://fast.com/'; return 'opened-official-site' }
function Open-IpInfo { Start-Process 'https://ipinfo.io/'; return 'opened-official-site' }
function Open-Regex101 { Start-Process 'https://regex101.com/'; return 'opened-official-site' }
function Open-CrontabGuru { Start-Process 'https://crontab.guru/'; return 'opened-official-site' }
function Open-ExplainShell { Start-Process 'https://explainshell.com/'; return 'opened-official-site' }
function Open-Nvd { Start-Process 'https://nvd.nist.gov/'; return 'opened-official-site' }
function Open-CisaKev { Start-Process 'https://www.cisa.gov/known-exploited-vulnerabilities-catalog'; return 'opened-official-site' }
function Open-MsUpdateCatalog { Start-Process 'https://catalog.update.microsoft.com/'; return 'opened-official-site' }
function Open-GoogleAdminToolbox { Start-Process 'https://toolbox.googleapps.com/apps/main/'; return 'opened-official-site' }
function Open-CloudflareSpeed { Start-Process 'https://speed.cloudflare.com/'; return 'opened-official-site' }
function Open-Urlscan { Start-Process 'https://urlscan.io/'; return 'opened-official-site' }
function Open-SecurityHeaders { Start-Process 'https://securityheaders.com/'; return 'opened-official-site' }
function Open-CrtSh { Start-Process 'https://crt.sh/'; return 'opened-official-site' }
function Open-DellSupport { Start-Process 'https://www.dell.com/support/home'; return 'opened-official-site' }
function Open-HpSupport { Start-Process 'https://support.hp.com/'; return 'opened-official-site' }
function Open-LenovoSupport { Start-Process 'https://support.lenovo.com/'; return 'opened-official-site' }
function Open-AsusSupport { Start-Process 'https://www.asus.com/support/'; return 'opened-official-site' }
function Open-AmdDrivers { Start-Process 'https://www.amd.com/en/support'; return 'opened-official-site' }
function Open-NvidiaDrivers { Start-Process 'https://www.nvidia.com/drivers'; return 'opened-official-site' }

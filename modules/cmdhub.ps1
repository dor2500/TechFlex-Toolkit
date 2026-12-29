# cmdhub.ps1
# Categorized Windows CMD & PowerShell Technician Command Reference + Live Runner.
# Sources: the core list below, modules\cmdhub-commands.tsv (curated), and every command found on this PC.

function Get-TechFlexCoreCommands {
    return @(
        # === 1. Network & DNS ===
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'ipconfig /all'; Description = 'Full IP, MAC, DHCP, and DNS configuration' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'ipconfig /displaydns'; Description = 'Show local DNS resolver cache' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'ipconfig /flushdns'; Description = 'Clear local DNS resolver cache' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'ipconfig /release'; Description = 'Release current DHCP IPv4 lease' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'ipconfig /renew'; Description = 'Renew DHCP IPv4 lease' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'netsh wlan show interfaces'; Description = 'Wi-Fi signal, SSID, channel, and link speed' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'netsh wlan show profiles'; Description = 'List all saved Wi-Fi profiles' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'netsh int ip reset'; Description = 'Reset TCP/IP stack' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'netsh winsock reset'; Description = 'Reset Winsock catalog' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'arp -a'; Description = 'Display ARP IP-to-MAC cache table' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'route print'; Description = 'Display IPv4/IPv6 routing table' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'netstat -ano'; Description = 'Active TCP/UDP ports and owning PIDs' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'tracert -d 8.8.8.8'; Description = 'Trace network route to 8.8.8.8' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'CMD'; Command = 'nslookup microsoft.com'; Description = 'Query DNS record for microsoft.com' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'PowerShell'; Command = 'Get-NetAdapter | Format-Table -AutoSize'; Description = 'List all network adapters and link status' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'PowerShell'; Command = 'Get-NetIPAddress -AddressFamily IPv4 | Format-Table InterfaceAlias,IPAddress,PrefixLength'; Description = 'Show IPv4 addresses per adapter' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'PowerShell'; Command = 'Get-NetRoute -DestinationPrefix 0.0.0.0/0 | Format-Table -AutoSize'; Description = 'Show default gateways' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'PowerShell'; Command = 'Get-DnsClientServerAddress -AddressFamily IPv4 | Format-Table -AutoSize'; Description = 'Show configured DNS servers' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'PowerShell'; Command = 'Resolve-DnsName microsoft.com'; Description = 'Resolve DNS via PowerShell' },
        [PSCustomObject]@{ Category = 'Network & DNS'; Type = 'PowerShell'; Command = 'Test-NetConnection 1.1.1.1 -Port 443'; Description = 'Test TCP 443 connectivity to 1.1.1.1' },

        # === 2. System & Hardware ===
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'CMD'; Command = 'systeminfo'; Description = 'Detailed OS, BIOS, RAM, and hotfix summary' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'CMD'; Command = 'hostname'; Description = 'Display computer host name' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'CMD'; Command = 'whoami /all'; Description = 'Current user SID, groups, and privileges' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'CMD'; Command = 'driverquery /v'; Description = 'List all installed device drivers' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'CMD'; Command = 'powercfg /a'; Description = 'Show available sleep/standby states' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'CMD'; Command = 'powercfg /list'; Description = 'List all power plans' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'PowerShell'; Command = 'Get-CimInstance Win32_BIOS | Format-List SMBIOSBIOSVersion,SerialNumber,Manufacturer'; Description = 'BIOS version and system serial number' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'PowerShell'; Command = 'Get-CimInstance Win32_BaseBoard | Format-List Manufacturer,Product,SerialNumber'; Description = 'Motherboard model and serial' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'PowerShell'; Command = 'Get-PhysicalDisk | Format-Table FriendlyName,MediaType,BusType,HealthStatus,Size -AutoSize'; Description = 'Physical disks and SMART health status' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'PowerShell'; Command = 'Get-Volume | Where-Object DriveLetter | Format-Table DriveLetter,FileSystem,SizeRemaining,Size -AutoSize'; Description = 'Volumes and free disk space' },
        [PSCustomObject]@{ Category = 'System & Hardware'; Type = 'PowerShell'; Command = 'Get-PnpDevice -Status Error | Format-Table FriendlyName,InstanceId,Status -AutoSize'; Description = 'List devices with Device Manager errors' },

        # === 3. Repair & Disk ===
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'sfc /verifyonly'; Description = 'Verify integrity of protected Windows files (read-only)' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'sfc /scannow'; Description = 'Scan and repair protected Windows system files' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'DISM /Online /Cleanup-Image /CheckHealth'; Description = 'Quick check for component store corruption' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'DISM /Online /Cleanup-Image /ScanHealth'; Description = 'Deep scan of Windows component store' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'DISM /Online /Cleanup-Image /RestoreHealth'; Description = 'Repair Windows component store image' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'DISM /Online /Cleanup-Image /StartComponentCleanup'; Description = 'Clean up superseded WinSxS components' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'chkdsk C: /scan'; Description = 'Online NTFS volume scan on C:' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'vssadmin list shadows'; Description = 'List Volume Shadow Copies / Restore Points' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'bcdedit /enum'; Description = 'Display Windows Boot Configuration Data' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'CMD'; Command = 'reagentc /info'; Description = 'Check Windows Recovery Environment (WinRE) status' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'PowerShell'; Command = 'Repair-Volume -DriveLetter C -Scan'; Description = 'PowerShell online volume health scan' },

        # === 4. Processes & Services ===
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'CMD'; Command = 'tasklist /svc'; Description = 'List running processes and hosted services' },
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'CMD'; Command = 'schtasks /query /fo TABLE'; Description = 'List scheduled tasks' },
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'CMD'; Command = 'gpresult /r'; Description = 'Display applied Group Policy summary' },
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'CMD'; Command = 'gpupdate /force'; Description = 'Force Group Policy refresh' },
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'PowerShell'; Command = 'Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 15 Name,Id,CPU,WorkingSet64 | Format-Table -AutoSize'; Description = 'Top 15 processes by memory usage' },
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'PowerShell'; Command = 'Get-Service | Where-Object {$_.Status -eq "Running"} | Format-Table Name,DisplayName -AutoSize'; Description = 'List all running Windows services' },
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'PowerShell'; Command = 'Get-CimInstance Win32_Service | Where-Object {$_.StartMode -eq "Auto" -and $_.State -ne "Running"} | Format-Table Name,State,DisplayName -AutoSize'; Description = 'Find stopped Automatic services' },
        [PSCustomObject]@{ Category = 'Processes & Services'; Type = 'PowerShell'; Command = 'Get-CimInstance Win32_StartupCommand | Format-Table Name,Location,Command -AutoSize'; Description = 'List all Startup programs' },

        # === 5. Event Logs & Updates ===
        [PSCustomObject]@{ Category = 'Event Logs & Updates'; Type = 'CMD'; Command = 'wevtutil el'; Description = 'List all Windows Event Log channels' },
        [PSCustomObject]@{ Category = 'Event Logs & Updates'; Type = 'PowerShell'; Command = 'Get-WinEvent -LogName System -MaxEvents 20 | Format-Table TimeCreated,Id,LevelDisplayName,ProviderName -AutoSize'; Description = 'Latest 20 System Event Log entries' },
        [PSCustomObject]@{ Category = 'Event Logs & Updates'; Type = 'PowerShell'; Command = 'Get-WinEvent -FilterHashtable @{LogName="System";Level=2} -MaxEvents 15 | Format-Table TimeCreated,Id,ProviderName,Message -Wrap'; Description = 'Latest 15 Critical/Error System events' },
        [PSCustomObject]@{ Category = 'Event Logs & Updates'; Type = 'PowerShell'; Command = 'Get-WinEvent -FilterHashtable @{LogName="Application";Id=1000} -MaxEvents 15 | Format-Table TimeCreated,Message -Wrap'; Description = 'Latest 15 Application Crash (1000) events' },
        [PSCustomObject]@{ Category = 'Event Logs & Updates'; Type = 'PowerShell'; Command = 'Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 15 | Format-Table HotFixID,Description,InstalledOn -AutoSize'; Description = 'Latest 15 installed Windows Updates (KBs)' },

        # === 6. Security & Firewall ===
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'CMD'; Command = 'netsh advfirewall show allprofiles'; Description = 'Show Windows Firewall profile states' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'CMD'; Command = 'manage-bde -status'; Description = 'Check BitLocker drive encryption status' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'CMD'; Command = 'net user'; Description = 'List local user accounts' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'CMD'; Command = 'net localgroup Administrators'; Description = 'List members of local Administrators group' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'PowerShell'; Command = 'Get-MpComputerStatus | Format-List AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated'; Description = 'Windows Defender protection and signature status' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'PowerShell'; Command = 'Get-MpThreatDetection | Format-Table -AutoSize'; Description = 'Recent Windows Defender threat detections' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'PowerShell'; Command = 'Get-LocalUser | Format-Table Name,Enabled,LastLogon -AutoSize'; Description = 'List local users and last logon times' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'PowerShell'; Command = 'Get-NetFirewallProfile | Format-Table Name,Enabled,DefaultInboundAction,DefaultOutboundAction -AutoSize'; Description = 'Firewall profile rules summary' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'PowerShell'; Command = 'Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSecuritySignature | Format-List'; Description = 'Check SMBv1 status and SMB server signing' },
        [PSCustomObject]@{ Category = 'Security & Firewall'; Type = 'PowerShell'; Command = 'Confirm-SecureBootUEFI; Get-Tpm | Select-Object TpmPresent,TpmReady,ManufacturerVersionTxt'; Description = 'Check UEFI Secure Boot and TPM 2.0 readiness' },
        [PSCustomObject]@{ Category = 'Repair & Disk'; Type = 'PowerShell'; Command = 'Stop-Service Spooler -Force; Remove-Item "$env:SystemRoot\System32\spool\PRINTERS\*" -Force -EA SilentlyContinue; Start-Service Spooler'; Description = 'Clear stuck print jobs and restart Print Spooler' },

        # === 7. Packages & PowerShell ===
        [PSCustomObject]@{ Category = 'Packages & PowerShell'; Type = 'CMD'; Command = 'winget list'; Description = 'List all installed packages known to winget' },
        [PSCustomObject]@{ Category = 'Packages & PowerShell'; Type = 'CMD'; Command = 'winget upgrade'; Description = 'Check for available winget package updates' },
        [PSCustomObject]@{ Category = 'Packages & PowerShell'; Type = 'CMD'; Command = 'winget source list'; Description = 'List configured winget sources' },
        [PSCustomObject]@{ Category = 'Packages & PowerShell'; Type = 'PowerShell'; Command = 'Get-AppxPackage | Select-Object Name,Version | Sort-Object Name | Format-Table -AutoSize'; Description = 'List installed Microsoft Store Appx packages' },
        [PSCustomObject]@{ Category = 'Packages & PowerShell'; Type = 'PowerShell'; Command = 'Get-ExecutionPolicy -List | Format-Table -AutoSize'; Description = 'Show PowerShell script execution policies' },
        [PSCustomObject]@{ Category = 'Packages & PowerShell'; Type = 'PowerShell'; Command = '$PSVersionTable'; Description = 'Show PowerShell engine and OS build details' }
    )
}

# Built-in CMD commands (they live inside cmd.exe, so they are not files).
$script:TfxCmdBuiltins = [ordered]@{
    'assoc' = 'Show or change file extension associations'; 'break' = 'Ctrl+C checking (DOS)'; 'call' = 'Call a batch file or label'
    'cd' = 'Show or change the current folder'; 'chdir' = 'Same as cd'; 'cls' = 'Clear the screen'; 'color' = 'Console colors'
    'copy' = 'Copy files'; 'date' = 'Show or set the date'; 'del' = 'Delete files'; 'dir' = 'List files and folders'
    'echo' = 'Print text or turn echo on/off'; 'endlocal' = 'End local variables in a batch file'; 'erase' = 'Same as del'
    'exit' = 'Quit cmd or a batch file'; 'for' = 'Loop over files, numbers or command output'; 'ftype' = 'File types and the program that opens them'
    'goto' = 'Jump to a label in a batch file'; 'if' = 'Conditions in batch files'; 'md' = 'Create a folder'; 'mkdir' = 'Create a folder'
    'mklink' = 'Create symbolic links and junctions'; 'move' = 'Move files'; 'path' = 'Show or set PATH'; 'pause' = 'Wait for a key'
    'popd' = 'Return to the folder saved by pushd'; 'prompt' = 'Change the prompt'; 'pushd' = 'Save the folder and change to another'
    'rd' = 'Remove a folder'; 'rem' = 'Comment in a batch file'; 'ren' = 'Rename files'; 'rename' = 'Rename files'; 'rmdir' = 'Remove a folder'
    'set' = 'Show or set environment variables'; 'setlocal' = 'Start local variables in a batch file'; 'shift' = 'Shift batch parameters'
    'start' = 'Open a program, file or URL in a new window'; 'time' = 'Show or set the time'; 'title' = 'Window title'
    'type' = 'Print a text file'; 'ver' = 'Windows version'; 'verify' = 'Verify file writes'; 'vol' = 'Volume label and serial'
}

function Get-TfxPeSubsystem {
    # 2 = GUI program, 3 = console program, 0 = unknown.
    param([string]$Path)
    try {
        $fs = [System.IO.File]::OpenRead($Path)
        try {
            $br = [System.IO.BinaryReader]::new($fs)
            if ($fs.Length -lt 0x100) { return 0 }
            $fs.Position = 0x3C; $pe = $br.ReadInt32()
            if ($pe -le 0 -or $pe + 0x60 -ge $fs.Length) { return 0 }
            $fs.Position = $pe + 24 + 68
            return [int]$br.ReadUInt16()
        } finally { $fs.Dispose() }
    } catch { return 0 }
}

function Get-TechFlexCommandIcon {
    # A cool, per-command icon for the CmdHub cards: matched on what the command
    # actually does (not just its category), with verb/category fallbacks so
    # every command - curated or discovered on this PC - gets one.
    param([string]$Command, [string]$Category, [string]$Type, [string]$Description)
    $hay = ("$Command $Description").ToLowerInvariant()
    $rules = @(
        @('certificat|certutil -store|certmgr|certlm|authenticode|thumbprint', '📜', '#F59E0B'),
        @('hashfile|get-filehash|sha256|md5', '🧬', '#06B6D4'),
        @('clipboard|set-clipboard|get-clipboard|\| clip', '📋', '#64748B'),
        @('\bssh\b|\bscp\b|\bsftp\b|openssh', '🔑', '#10B981'),
        @('\bvpn\b|rasdial|ras show|portproxy', '🛣️', '#6366F1'),
        @('smb|net share|net session|net file|openfiles|shared folder', '🤝', '#14B8A6'),
        @('kerberos|klist|spn|ldap|dsquery|dcdiag|repadmin|nltest', '🎫', '#8B5CF6'),
        @('w32tm|tzutil|time zone|get-date|get-uptime|net time', '🕐', '#0EA5E9'),
        @('json|convertto-json|convertfrom-json|csv|export-csv|import-csv', '🧾', '#22C55E'),
        @('guid|get-random|base64', '🎲', '#EC4899'),
        @('winget|choco|scoop|dotnet|node|python|git --version|java -version', '🧑‍💻', '#F97316'),
        @('restore point|checkpoint-computer|wbadmin|backup', '🛟', '#06B6D4'),
        @('recyclebin|recycle bin|temp folder|clear.*temp|disk cleanup|cleanmgr', '🧹', '#84CC16'),
        @('hosts file|drivers\\etc\\hosts', '📇', '#EAB308'),
        @('activation|slmgr|product key|license|changepk', '🪪', '#F43F5E'),
        @('memory diagnostic|mdsched|winsat|perfmon|resmon|reliability', '📊', '#10B981'),
        @('snipping|magnify|narrator|osk|charmap|calculator|notepad|mspaint', '🎒', '#D946EF'),
        @('onedrive|teams|outlook|winword|excel|powerpnt|onenote', '📎', '#2563EB'),
        @('wifi|wlan|wireless|ssid', '📶', '#3B82F6'),
        @('dns|nslookup|resolve-dns|flushdns|registerdns', '🧭', '#06B6D4'),
        @('ping|tracert|trace|test-netconnection|pathping', '📡', '#22C55E'),
        @('firewall|advfirewall', '🛡️', '#EF4444'),
        @('bitlocker|manage-bde|secureboot|secure boot|\btpm\b|credential|password|lsass|defender|antivirus|mpcomputer|threat', '🔐', '#F43F5E'),
        @('printer|spooler|print', '🖨️', '#64748B'),
        @('battery|powercfg|power plan|sleep|hibernat', '🔋', '#84CC16'),
        @('bluetooth', '🔵', '#3B82F6'),
        @('usb|device|pnp|driver|devmgmt', '🔌', '#F97316'),
        @('disk|volume|chkdsk|defrag|storage|partition|ntfs|vssadmin|shadow', '💾', '#F59E0B'),
        @('sfc|dism|repair|restorehealth|component store|reagentc|winre|recovery', '🩺', '#10B981'),
        @('bcdedit|boot|uefi|bios|firmware', '🚀', '#8B5CF6'),
        @('event|wevtutil|winevent|log', '📜', '#14B8A6'),
        @('update|hotfix|windows update|wuau|usoclient', '🔄', '#0EA5E9'),
        @('winget|appx|package|install|uninstall|msiexec', '📦', '#F97316'),
        @('process|tasklist|taskkill|cpu|memory|workingset', '⚙️', '#A855F7'),
        @('service|sc\.exe|get-service|start-service|stop-service|restart-service', '🧩', '#6366F1'),
        @('schtasks|scheduled task|task scheduler', '⏰', '#EAB308'),
        @('registry|reg\.exe|regedit|hklm|hkcu', '🗂️', '#8B5CF6'),
        @('user|account|localgroup|whoami|net user|credential manager', '👤', '#EC4899'),
        @('group policy|gpresult|gpupdate|gpo|domain|active directory|kerberos|ldap|dsquery|nltest', '🏢', '#6366F1'),
        @('remote|rdp|mstsc|winrm|pssession|enter-pssession', '🖥️', '#14B8A6'),
        @('office|outlook|word|excel|teams|onedrive', '📎', '#F97316'),
        @('wsl|docker|hyper-v|virtual|vmware|virtualbox', '🐧', '#F43F5E'),
        @('display|monitor|resolution|audio|sound|volume mixer|brightness', '🎧', '#D946EF'),
        @('explorer|desktop|taskbar|start menu|wallpaper|theme|tweak', '🎨', '#EAB308'),
        @('file|folder|copy|\bmove|del |dir |robocopy|xcopy|findstr|type |attrib', '📁', '#22C55E'),
        @('ipconfig|netsh|arp|route|netstat|adapter|ipv4|ipv6|gateway|dhcp|winsock|tcp|udp|port', '🌐', '#3B82F6'),
        @('systeminfo|hostname|computer|hardware|motherboard|ciminstance|wmic|msinfo', '💻', '#06B6D4'),
        @('settings|control panel|\.cpl$|ms-settings', '🎛️', '#0EA5E9'),
        @('management console|\.msc$', '🧰', '#8B7CF6')
    )
    foreach ($r in $rules) {
        if ($hay -match $r[0]) { return [PSCustomObject]@{ Icon = $r[1]; Color = $r[2] } }
    }
    # PowerShell verb fallbacks (covers every discovered cmdlet).
    $verb = ($Command -split '-')[0]
    $verbs = @{
        'Get' = @('👀', '#38BDF8'); 'Set' = @('🎛️', '#F59E0B'); 'New' = @('✨', '#22C55E')
        'Remove' = @('🗑️', '#EF4444'); 'Start' = @('▶️', '#22C55E'); 'Stop' = @('⏹️', '#EF4444')
        'Restart' = @('🔁', '#0EA5E9'); 'Test' = @('🧪', '#14B8A6'); 'Invoke' = @('⚡', '#EAB308')
        'Enable' = @('✅', '#22C55E'); 'Disable' = @('🚫', '#EF4444'); 'Add' = @('➕', '#22C55E')
        'Clear' = @('🧹', '#06B6D4'); 'Export' = @('📤', '#F97316'); 'Import' = @('📥', '#3B82F6')
        'ConvertTo' = @('🔀', '#A855F7'); 'ConvertFrom' = @('🔀', '#A855F7'); 'Measure' = @('📏', '#14B8A6')
        'Find' = @('🔎', '#EAB308'); 'Search' = @('🔎', '#EAB308'); 'Update' = @('🔄', '#0EA5E9')
        'Install' = @('📦', '#F97316'); 'Uninstall' = @('📦', '#EF4444'); 'Repair' = @('🩺', '#10B981')
        'Backup' = @('🛟', '#06B6D4'); 'Restore' = @('⏪', '#8B5CF6'); 'Send' = @('✉️', '#3B82F6')
        'Read' = @('📖', '#64748B'); 'Write' = @('✍️', '#F59E0B'); 'Open' = @('📂', '#EAB308')
        'Close' = @('📁', '#64748B'); 'Connect' = @('🔗', '#14B8A6'); 'Disconnect' = @('✂️', '#EF4444')
    }
    if ($verbs.ContainsKey($verb)) { $v = $verbs[$verb]; return [PSCustomObject]@{ Icon = $v[0]; Color = $v[1] } }
    $cats = @{
        'Network & DNS' = @('🌐', '#3B82F6'); 'System & Hardware' = @('💻', '#06B6D4')
        'Repair & Disk' = @('🩺', '#F59E0B'); 'Processes & Services' = @('⚙️', '#A855F7')
        'Event Logs & Updates' = @('📜', '#10B981'); 'Security & Firewall' = @('🛡️', '#EF4444')
        'Packages & PowerShell' = @('📦', '#0EA5E9'); 'Wi-Fi' = @('📶', '#3B82F6')
        'Storage & Files' = @('💾', '#F97316'); 'Users & Accounts' = @('👤', '#EC4899')
        'Domain & Enterprise' = @('🏢', '#6366F1'); 'Remote & RDP' = @('🖥️', '#14B8A6')
        'Power & Battery' = @('🔋', '#84CC16'); 'Printers' = @('🖨️', '#64748B')
        'Office & Apps' = @('📎', '#F97316'); 'Registry' = @('🗂️', '#8B5CF6')
        'Windows Settings' = @('🎛️', '#0EA5E9'); 'Tweaks & Explorer' = @('🎨', '#EAB308')
        'Files & Text' = @('📁', '#22C55E'); 'WSL & Virtualization' = @('🐧', '#F43F5E')
        'Display & Audio' = @('🎧', '#D946EF'); 'Performance & Diagnostics' = @('📊', '#10B981')
        'All PowerShell commands' = @('⚡', '#38BDF8'); 'All CMD commands' = @('⌨️', '#FBBF24')
    }
    if ($Category -and $cats.ContainsKey($Category)) { $c = $cats[$Category]; return [PSCustomObject]@{ Icon = $c[0]; Color = $c[1] } }
    if ($Type -eq 'PowerShell') { return [PSCustomObject]@{ Icon = '⚡'; Color = '#38BDF8' } }
    return [PSCustomObject]@{ Icon = '⌨️'; Color = '#FBBF24' }
}

function Get-TechFlexInstalledCommands {
    # Every PowerShell cmdlet/function and every CMD command on this PC. Cached for the session.
    if ($script:TfxInstalledCmds) { return $script:TfxInstalledCmds }
    $list = [System.Collections.Generic.List[object]]::new()
    $catPs = 'All PowerShell commands'
    $catCmd = 'All CMD commands'

    try {
        $seen = @{}
        foreach ($c in (Get-Command -CommandType Cmdlet, Function -ErrorAction SilentlyContinue | Sort-Object Name)) {
            $n = $c.Name
            if ($n -match '^[A-Z]:$' -or $n -match '^(cd\.\.|cd\\)$' -or $seen.ContainsKey($n)) { continue }
            $seen[$n] = 1
            $mod = if ($c.ModuleName) { $c.ModuleName } else { 'built-in' }
            $list.Add([PSCustomObject]@{ Category = $catPs; Type = 'PowerShell'; Command = $n; Description = "$($c.CommandType) - module $mod"; HelpOnly = $true })
        }
    } catch { }

    foreach ($k in $script:TfxCmdBuiltins.Keys) {
        $list.Add([PSCustomObject]@{ Category = $catCmd; Type = 'CMD'; Command = $k; Description = "Built-in: $($script:TfxCmdBuiltins[$k])"; HelpOnly = $true })
    }
    try {
        $sys = [Environment]::GetFolderPath('System')
        $files = Get-ChildItem -LiteralPath $sys -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.exe', '.com', '.msc', '.cpl' } | Sort-Object Name
        foreach ($f in $files) {
            $name = $f.BaseName.ToLowerInvariant()
            $ext = $f.Extension.ToLowerInvariant()
            $desc = ''
            try { $desc = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($f.FullName).FileDescription } catch { }
            if ($ext -eq '.msc' -or $ext -eq '.cpl') {
                $list.Add([PSCustomObject]@{ Category = $catCmd; Type = 'CMD'; Command = "$name$ext"; Description = $(if ($desc) { "Window: $desc" } else { 'Management window' }); HelpOnly = $false; Opens = $true })
                continue
            }
            $sub = Get-TfxPeSubsystem $f.FullName
            if ($sub -eq 3 -or $ext -eq '.com') {
                $list.Add([PSCustomObject]@{ Category = $catCmd; Type = 'CMD'; Command = $name; Description = $(if ($desc) { $desc } else { 'Console program' }); HelpOnly = $true })
            }
            elseif ($sub -eq 2) {
                $list.Add([PSCustomObject]@{ Category = $catCmd; Type = 'CMD'; Command = $name; Description = $(if ($desc) { "Window: $desc" } else { 'Windows program' }); HelpOnly = $false; Opens = $true })
            }
        }
    } catch { }
    $script:TfxInstalledCmds = $list.ToArray()
    return $script:TfxInstalledCmds
}

function Set-TechFlexInstalledCommands {
    # The window indexes installed commands on a background thread, then hands the list over here.
    param([object[]]$List)
    $script:TfxInstalledCmds = @($List)
}

function Get-TechFlexCommandCatalog {
    param([switch]$IncludeInstalled)
    $out = [System.Collections.Generic.List[object]]::new()
    $seen = @{}
    foreach ($c in (Get-TechFlexCoreCommands)) {
        if (-not $seen.ContainsKey($c.Command)) { $seen[$c.Command] = 1; $out.Add($c) }
    }
    $tsv = Join-Path $PSScriptRoot 'cmdhub-commands.tsv'
    if (Test-Path -LiteralPath $tsv) {
        foreach ($line in [System.IO.File]::ReadAllLines($tsv, [System.Text.Encoding]::UTF8) | Select-Object -Skip 1) {
            $p = $line -split "`t"
            if ($p.Count -lt 4 -or -not $p[2] -or $seen.ContainsKey($p[2])) { continue }
            $seen[$p[2]] = 1
            $out.Add([PSCustomObject]@{ Category = $p[0]; Type = $p[1]; Command = $p[2]; Description = $p[3]; HelpOnly = $false; Opens = [bool]($p[2] -match '^\S+\.(msc|cpl)$') })
        }
    }
    if ($IncludeInstalled) { foreach ($c in (Get-TechFlexInstalledCommands)) { if (-not $seen.ContainsKey($c.Command)) { $seen[$c.Command] = 1; $out.Add($c) } } }
    return $out.ToArray()
}

function Invoke-TechFlexCustomCommand {
    param(
        [Parameter(Mandatory)][string]$CommandText,
        [ValidateSet('CMD', 'PowerShell')][string]$ShellType = 'PowerShell',
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    & $log "[$ShellType] Executing: $CommandText" 'INFO'
    try {
        if ($ShellType -eq 'CMD') {
            $psi = [System.Diagnostics.ProcessStartInfo]::new()
            $psi.FileName = 'cmd.exe'
            $psi.Arguments = "/c $CommandText"
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $proc = [System.Diagnostics.Process]::Start($psi)
            $stderrTask = $proc.StandardError.ReadToEndAsync()
            while (-not $proc.StandardOutput.EndOfStream) {
                $line = ($proc.StandardOutput.ReadLine() -replace "`0", '').TrimEnd()
                if ($line) { & $log "  $line" 'INFO' }
            }
            $err = $stderrTask.GetAwaiter().GetResult()
            $proc.WaitForExit()
            foreach ($eLine in ($err -split "`r?`n")) {
                $t = $eLine.Trim()
                if ($t) { & $log "  $t" 'WARN' }
            }
            & $log "Completed (ExitCode: $($proc.ExitCode))" $(if ($proc.ExitCode -eq 0) { 'OK' } else { 'WARN' })
        }
        else {
            $sb = [scriptblock]::Create($CommandText)
            $errCount = 0
            # One Out-String for the whole stream: Format-Table/List output breaks when formatted object by object.
            & $sb 2>&1 | ForEach-Object {
                if ($_ -is [System.Management.Automation.ErrorRecord]) {
                    $errCount++
                    & $log "  $($_.Exception.Message)" 'ERR'
                }
                else { $_ }
            } | Out-String -Stream -Width 250 | ForEach-Object {
                $t = "$_".TrimEnd()
                if ($t) { & $log "  $t" 'INFO' }
            }
            if ($errCount -gt 0) {
                & $log "PowerShell command finished with $errCount error(s)." 'WARN'
            }
            else {
                & $log 'PowerShell command completed.' 'OK'
            }
        }
    }
    catch {
        & $log "Command failed: $($_.Exception.Message)" 'ERR'
    }
}

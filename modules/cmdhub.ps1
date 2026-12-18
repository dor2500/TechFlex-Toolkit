# cmdhub.ps1
# Categorized Windows CMD & PowerShell Technician Command Reference + Live Runner (75+ commands).

function Get-TechFlexCommandCatalog {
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
            & $sb 2>&1 | ForEach-Object {
                if ($_ -is [System.Management.Automation.ErrorRecord]) {
                    $errCount++
                    & $log "  $($_.Exception.Message)" 'ERR'
                }
                else {
                    ($_ | Out-String -Stream) | ForEach-Object {
                        $t = "$_".TrimEnd()
                        if ($t) { & $log "  $t" 'INFO' }
                    }
                }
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

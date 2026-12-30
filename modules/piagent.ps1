# piagent.ps1
# "Pi Agent" page: chat with an AI model from inside TechFlex.
#  - OpenRouter with an API key / token (default model: latest DeepSeek Flash)
#  - Claude Code, Codex and Gemini CLI, offered only when installed AND logged in
#  - "Open in terminal" starts the full interactive agent (pi for OpenRouter, or the CLI itself)

$script:PiAgentDefaultModel = '~deepseek/deepseek-flash-latest'

function Get-PiAgentConfigPath {
    param([switch]$EnsureDir)
    $dir = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit'
    if ($EnsureDir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force -ErrorAction SilentlyContinue | Out-Null }
    return (Join-Path $dir 'piagent.json')
}

# The key is stored with Windows DPAPI: only this Windows user on this PC can decrypt it.
function Get-PiAgentConfig {
    $cfg = [PSCustomObject]@{ Provider = 'openrouter'; Model = ''; ApiKey = '' }
    $path = Get-PiAgentConfigPath
    if (Test-Path -LiteralPath $path) {
        try {
            $raw = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
            if ($raw.Provider) { $cfg.Provider = [string]$raw.Provider }
            if ($raw.Model) { $cfg.Model = [string]$raw.Model }
            if ($raw.KeyEnc) {
                $sec = ConvertTo-SecureString -String ([string]$raw.KeyEnc) -ErrorAction Stop
                $cfg.ApiKey = [System.Net.NetworkCredential]::new('', $sec).Password
            }
        }
        catch { }
    }
    if (-not $cfg.ApiKey -and $env:OPENROUTER_API_KEY) { $cfg.ApiKey = $env:OPENROUTER_API_KEY }
    return $cfg
}

function Save-PiAgentConfig {
    param([string]$Provider, [string]$Model, [string]$ApiKey, [bool]$RememberKey = $true)
    $enc = ''
    if ($RememberKey -and -not [string]::IsNullOrWhiteSpace($ApiKey)) {
        $enc = ConvertTo-SecureString -String $ApiKey.Trim() -AsPlainText -Force | ConvertFrom-SecureString
    }
    $obj = [ordered]@{ Provider = $Provider; Model = $Model; KeyEnc = $enc }
    [System.IO.File]::WriteAllText((Get-PiAgentConfigPath -EnsureDir), ($obj | ConvertTo-Json), [System.Text.UTF8Encoding]::new($false))
}

# Finds a runnable file for a CLI. npm installs a .ps1 and a .cmd shim; the .cmd runs without the execution policy.
function Find-PiAgentCli {
    param([Parameter(Mandatory)][string]$Name)
    $cmds = @(Get-Command $Name -All -ErrorAction SilentlyContinue)
    $app = $cmds | Where-Object { $_.CommandType -eq 'Application' -and $_.Source -match '\.(exe|cmd|bat)$' } | Select-Object -First 1
    if ($app) { return $app.Source }
    $ps1 = $cmds | Where-Object { $_.Source -match '\.ps1$' } | Select-Object -First 1
    if ($ps1) {
        $cmd = [System.IO.Path]::ChangeExtension($ps1.Source, '.cmd')
        if (Test-Path -LiteralPath $cmd) { return $cmd }
        return $ps1.Source
    }
    return $null
}

# Runs a program with UTF-8 stdin/stdout (Hebrew-safe) and a hard timeout.
function Invoke-PiAgentProcess {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string]$Arguments = '',
        [string]$StdIn = $null,
        [string]$WorkDir = $env:TEMP,
        [int]$TimeoutSec = 30,
        [hashtable]$Environment = @{}
    )
    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    if ($FilePath -match '\.ps1$') {
        $psi.FileName = 'powershell.exe'
        $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File ""$FilePath"" $Arguments"
    }
    else {
        $psi.FileName = $FilePath
        $psi.Arguments = $Arguments
    }
    $psi.WorkingDirectory = $WorkDir
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardInput = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $psi.EnvironmentVariables['NO_COLOR'] = '1'
    foreach ($k in $Environment.Keys) { $psi.EnvironmentVariables[$k] = [string]$Environment[$k] }
    $p = [System.Diagnostics.Process]::new()
    $p.StartInfo = $psi
    [void]$p.Start()
    $outTask = $p.StandardOutput.ReadToEndAsync()
    $errTask = $p.StandardError.ReadToEndAsync()
    $utf8 = [System.IO.StreamWriter]::new($p.StandardInput.BaseStream, [System.Text.UTF8Encoding]::new($false))
    if ($StdIn) { $utf8.Write($StdIn) }
    $utf8.Close()
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        try { & taskkill.exe /PID $p.Id /T /F 2>&1 | Out-Null } catch { }
        throw "Timed out after $TimeoutSec s"
    }
    $p.WaitForExit()
    return [PSCustomObject]@{ ExitCode = $p.ExitCode; StdOut = $outTask.Result; StdErr = $errTask.Result }
}

# Local AI (#23): an OpenAI-compatible server on this PC (Ollama, LM Studio, llama.cpp, Jan). No key, nothing leaves the PC.
function Find-PiAgentLocalAi {
    foreach ($u in 'http://127.0.0.1:11434', 'http://127.0.0.1:1234', 'http://127.0.0.1:8080', 'http://127.0.0.1:1337') {
        try {
            $req = [System.Net.HttpWebRequest]::Create("$u/v1/models"); $req.Timeout = 700; $req.ReadWriteTimeout = 1500; $req.Proxy = $null
            $resp = $req.GetResponse(); $rd = [System.IO.StreamReader]::new($resp.GetResponseStream()); $j = $rd.ReadToEnd() | ConvertFrom-Json; $rd.Close(); $resp.Close()
            $ids = @($j.data | ForEach-Object { [string]$_.id } | Where-Object { $_ })
            if ($ids.Count) { return [PSCustomObject]@{ Url = $u; Models = $ids } }
        }
        catch { }
    }
    return $null
}

# Which agents can be used on this PC. Claude Code, Codex and Gemini appear only when installed and logged in.
function Get-PiAgentProviders {
    $list = [System.Collections.Generic.List[psobject]]::new()
    $piPath = Find-PiAgentCli 'pi'
    $list.Add([PSCustomObject]@{ Id = 'openrouter'; Name = 'OpenRouter (API key)'; Path = $piPath; Available = $true; Note = $(if ($piPath) { 'pi' } else { '' }) })

    $claude = Find-PiAgentCli 'claude'
    if ($claude) {
        $ok = $false
        if ($env:ANTHROPIC_API_KEY -or $env:CLAUDE_CODE_OAUTH_TOKEN) { $ok = $true }
        else {
            try {
                $r = Invoke-PiAgentProcess -FilePath $claude -Arguments 'auth status' -TimeoutSec 20
                $ok = ($r.StdOut -match '"loggedIn"\s*:\s*true')
            }
            catch { }
        }
        $list.Add([PSCustomObject]@{ Id = 'claude'; Name = 'Claude Code'; Path = $claude; Available = $ok; Note = $(if ($ok) { 'logged in' } else { 'not logged in' }) })
    }

    $codex = Find-PiAgentCli 'codex'
    if ($codex) {
        $ok = $false
        try {
            $r = Invoke-PiAgentProcess -FilePath $codex -Arguments 'login status' -TimeoutSec 20
            $ok = ($r.ExitCode -eq 0 -and ("$($r.StdOut)$($r.StdErr)" -match 'Logged in'))
        }
        catch { }
        $list.Add([PSCustomObject]@{ Id = 'codex'; Name = 'Codex'; Path = $codex; Available = $ok; Note = $(if ($ok) { 'logged in' } else { 'not logged in' }) })
    }

    $gemini = Find-PiAgentCli 'gemini'
    if ($gemini) {
        $gdir = Join-Path $env:USERPROFILE '.gemini'
        $ok = [bool]($env:GEMINI_API_KEY -or $env:GOOGLE_API_KEY -or (Test-Path -LiteralPath (Join-Path $gdir 'oauth_creds.json')))
        $list.Add([PSCustomObject]@{ Id = 'gemini'; Name = 'Gemini CLI'; Path = $gemini; Available = $ok; Note = $(if ($ok) { 'logged in' } else { 'not logged in' }) })
    }
    $local = Find-PiAgentLocalAi
    if ($local) { $list.Add([PSCustomObject]@{ Id = 'local'; Name = 'Local AI (offline)'; Path = $local.Url; Available = $true; Note = "$($local.Models.Count) models" }) }
    return $list.ToArray()
}

function Invoke-PiAgentHttp {
    param([string]$Uri, [string]$Method = 'GET', [string]$ApiKey = '', [string]$Body = $null, [int]$TimeoutSec = 30)
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $req = [System.Net.HttpWebRequest]::Create($Uri)
    $req.Method = $Method
    $req.Timeout = $TimeoutSec * 1000
    $req.ReadWriteTimeout = $TimeoutSec * 1000
    $req.Accept = 'application/json'
    $req.Headers.Add('HTTP-Referer', 'https://github.com/dor2500/TechFlex-Toolkit')
    $req.Headers.Add('X-Title', 'TechFlex Toolkit')
    if ($ApiKey) { $req.Headers.Add('Authorization', "Bearer $($ApiKey.Trim())") }
    if ($Body) {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentType = 'application/json; charset=utf-8'
        $req.ContentLength = $bytes.Length
        $s = $req.GetRequestStream(); $s.Write($bytes, 0, $bytes.Length); $s.Close()
    }
    try { $resp = $req.GetResponse() }
    catch [System.Net.WebException] {
        $msg = $_.Exception.Message
        if ($_.Exception.Response) {
            $rd = [System.IO.StreamReader]::new($_.Exception.Response.GetResponseStream(), [System.Text.Encoding]::UTF8)
            $txt = $rd.ReadToEnd(); $rd.Close()
            try { $j = $txt | ConvertFrom-Json; if ($j.error.message) { $msg = $j.error.message } } catch { if ($txt) { $msg = $txt } }
        }
        throw $msg
    }
    $reader = [System.IO.StreamReader]::new($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
    $text = $reader.ReadToEnd(); $reader.Close(); $resp.Close()
    return ($text | ConvertFrom-Json)
}

# Every model OpenRouter offers, newest first.
function Get-OpenRouterModels {
    param([string]$ApiKey = '')
    $resp = Invoke-PiAgentHttp -Uri 'https://openrouter.ai/api/v1/models' -ApiKey $ApiKey
    return @($resp.data | Sort-Object -Property @{ Expression = { [long]$_.created }; Descending = $true } | ForEach-Object {
            [PSCustomObject]@{ Id = [string]$_.id; Name = [string]$_.name; Created = [long]$_.created }
        })
}

# The "latest DeepSeek Flash": OpenRouter's rolling alias when it exists, else the newest DeepSeek Flash model.
function Select-PiAgentDefaultModel {
    param([object[]]$Models)
    $ids = @($Models | ForEach-Object { if ($_ -is [string]) { $_ } else { $_.Id } })
    if ($ids -contains $script:PiAgentDefaultModel) { return $script:PiAgentDefaultModel }
    $flash = @($Models | Where-Object { $_ -isnot [string] -and $_.Id -match 'deepseek.*flash' -and $_.Id -notmatch ':' } | Sort-Object -Property Created -Descending)
    if ($flash.Count -gt 0) { return $flash[0].Id }
    $flash = @($ids | Where-Object { $_ -match 'deepseek.*flash' -and $_ -notmatch ':' })
    if ($flash.Count -gt 0) { return $flash[0] }
    return $script:PiAgentDefaultModel
}

# ===== Diagnostic checks the agent may ask for =====
# The model never runs commands itself: it can only name checks from this fixed list, and every check only reads.
# Nothing here reads passwords, Wi-Fi keys, product keys or MAC addresses.
$script:PiAgentChecks = [ordered]@{
    system      = 'Windows version, PC model, CPU, RAM, uptime'
    network     = 'network adapters, link speed, IP / gateway / DNS settings, proxy, VPN, Wi-Fi signal and rate'
    ping        = 'packet loss, latency and jitter to the router, 1.1.1.1 and 8.8.8.8 (10 pings each)'
    dns         = 'how long DNS lookups take with the current DNS and with 1.1.1.1 / 8.8.8.8'
    speed       = 'internet download speed (downloads 25 MB from Cloudflare into memory)'
    performance = 'CPU and RAM load now, top processes by CPU and memory, power plan'
    disk        = 'disk health (SMART), type, free space per drive'
    startup     = 'programs that start with Windows'
    events      = 'most frequent errors in the System / Application event logs, last 24 hours'
    crashes     = 'blue screens (BSOD) and unexpected shutdowns, last 30 days'
    updates     = 'recent Windows updates and whether a restart is pending'
    devices     = 'devices with driver problems (Device Manager errors)'
    security    = 'Microsoft Defender and firewall status'
}

function Invoke-PiAgentCheck {
    param([Parameter(Mandatory)][string]$Id)
    $sb = [System.Text.StringBuilder]::new()
    $w = { param($t) [void]$sb.AppendLine($t) }
    switch ($Id) {
        'system' {
            $os = Get-CimInstance Win32_OperatingSystem
            $cs = Get-CimInstance Win32_ComputerSystem
            $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
            $ver = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue)
            & $w "OS: $($os.Caption) $($ver.DisplayVersion) build $($os.BuildNumber).$($ver.UBR)"
            & $w "PC: $($cs.Manufacturer) $($cs.Model)"
            & $w "CPU: $($cpu.Name.Trim()) ($($cpu.NumberOfCores) cores / $($cpu.NumberOfLogicalProcessors) threads)"
            & $w ("RAM: {0:N1} GB" -f ($cs.TotalPhysicalMemory / 1GB))
            & $w ("Uptime: {0:N1} days" -f ((Get-Date) - $os.LastBootUpTime).TotalDays)
        }
        'network' {
            foreach ($a in @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                & $w "Adapter: $($a.InterfaceDescription) | $($a.MediaType) | link $($a.LinkSpeed) | virtual=$($a.Virtual)"
            }
            foreach ($c in @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway })) {
                & $w "Active: $($c.InterfaceAlias) IPv4=$($c.IPv4Address.IPAddress -join ',') gateway=$($c.IPv4DefaultGateway.NextHop -join ',') DNS=$(@($c.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | ForEach-Object { $_.ServerAddresses }) -join ',')"
            }
            $ie = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
            & $w "Proxy: $(if ($ie.ProxyEnable -eq 1) { "ON ($($ie.ProxyServer))" } else { 'off' })$(if ($ie.AutoConfigURL) { " PAC=$($ie.AutoConfigURL)" })"
            $vpn = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -match 'VPN|TAP|WireGuard|Tunnel|OpenVPN|Fortinet|Cisco AnyConnect|Zscaler|NordLynx|Wintun' })
            & $w "VPN adapters up: $(if ($vpn) { ($vpn.InterfaceDescription -join ', ') } else { 'none' })"
            $wlan = (& netsh.exe wlan show interfaces 2>$null) -join "`n"
            if ($wlan -match '(?m)^\s*State\s*:\s*connected') {
                foreach ($k in 'Radio type', 'Band', 'Channel', 'Receive rate', 'Transmit rate', 'Signal') {
                    if ($wlan -match "(?m)^\s*$k\s*:\s*(.+)$") { & $w "Wi-Fi $k`: $($Matches[1].Trim())" }
                }
            }
            else { & $w 'Wi-Fi: not connected (cable or Wi-Fi off)' }
        }
        'ping' {
            $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
            $ping = [System.Net.NetworkInformation.Ping]::new()
            try {
                foreach ($t in @(@(@{ N = 'router'; A = $gw }, @{ N = 'Cloudflare 1.1.1.1'; A = '1.1.1.1' }, @{ N = 'Google 8.8.8.8'; A = '8.8.8.8' }) | Where-Object { $_.A -and $_.A -ne '0.0.0.0' })) {
                    $rtt = @(); $lost = 0
                    for ($i = 0; $i -lt 10; $i++) {
                        try { $r = $ping.Send($t.A, 1000); if ($r.Status -eq 'Success') { $rtt += $r.RoundtripTime } else { $lost++ } } catch { $lost++ }
                    }
                    $avg = if ($rtt) { [math]::Round(($rtt | Measure-Object -Average).Average) } else { '-' }
                    $jit = if ($rtt.Count -gt 1) { ($rtt | Measure-Object -Maximum).Maximum - ($rtt | Measure-Object -Minimum).Minimum } else { '-' }
                    & $w "$($t.N): loss $($lost * 10)% avg $avg ms jitter $jit ms"
                }
            }
            finally { $ping.Dispose() }
        }
        'dns' {
            foreach ($srv in @($null, '1.1.1.1', '8.8.8.8')) {
                $times = @()
                foreach ($d in 'microsoft.com', 'google.com', 'cloudflare.com') {
                    $sw = [Diagnostics.Stopwatch]::StartNew()
                    try {
                        if ($srv) { Resolve-DnsName -Name $d -Server $srv -Type A -DnsOnly -QuickTimeout -NoHostsFile -ErrorAction Stop | Out-Null }
                        else { Resolve-DnsName -Name $d -Type A -DnsOnly -NoHostsFile -ErrorAction Stop | Out-Null }
                        $times += $sw.ElapsedMilliseconds
                    }
                    catch { }
                }
                $avg = if ($times) { "$([math]::Round(($times | Measure-Object -Average).Average)) ms" } else { 'FAILED' }
                & $w "$(if ($srv) { "DNS $srv" } else { 'Current DNS' }): $avg ($($times.Count)/3 answered)"
            }
        }
        'speed' {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            $req = [System.Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__down?bytes=25000000')
            $req.Timeout = 20000; $req.ReadWriteTimeout = 20000
            $sw = [Diagnostics.Stopwatch]::StartNew(); $total = 0
            try {
                $resp = $req.GetResponse(); $st = $resp.GetResponseStream(); $buf = New-Object byte[] 65536
                while ($sw.Elapsed.TotalSeconds -lt 20) { $n = $st.Read($buf, 0, $buf.Length); if ($n -le 0) { break }; $total += $n }
                $st.Close(); $resp.Close()
                & $w ("Download: {0:N1} Mbps ({1:N1} MB in {2:N1} s)" -f (($total * 8 / 1e6) / $sw.Elapsed.TotalSeconds), ($total / 1MB), $sw.Elapsed.TotalSeconds)
            }
            catch { & $w "Download test failed: $($_.Exception.Message)" }
        }
        'performance' {
            $cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
            $os = Get-CimInstance Win32_OperatingSystem
            & $w ("CPU load now: {0}% | RAM used {1:N1} of {2:N1} GB" -f $cpu, (($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB), ($os.TotalVisibleMemorySize / 1MB))
            $p1 = @(Get-Process -ErrorAction SilentlyContinue | Select-Object Id, ProcessName, CPU)
            Start-Sleep -Milliseconds 1500
            $p2 = @{}; foreach ($p in (Get-Process -ErrorAction SilentlyContinue)) { $p2[$p.Id] = $p }
            $cores = [Environment]::ProcessorCount
            $busy = foreach ($p in $p1) { if ($p2.ContainsKey($p.Id) -and $p.CPU -ne $null) { [PSCustomObject]@{ Name = $p.ProcessName; Pct = [math]::Round((($p2[$p.Id].CPU - $p.CPU) / 1.5) * 100 / $cores, 1) } } }
            & $w "Top CPU now: $(@($busy | Sort-Object Pct -Descending | Select-Object -First 6 | ForEach-Object { "$($_.Name) $($_.Pct)%" }) -join ', ')"
            & $w "Top RAM: $(@($p2.Values | Sort-Object WorkingSet64 -Descending | Select-Object -First 6 | ForEach-Object { "{0} {1:N0} MB" -f $_.ProcessName, ($_.WorkingSet64 / 1MB) }) -join ', ')"
            $plan = (& powercfg.exe /getactivescheme 2>$null) -join ' '
            if ($plan -match '\((.+)\)') { & $w "Power plan: $($Matches[1])" }
        }
        'disk' {
            foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
                $rc = $d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
                & $w ("Disk: {0} | {1}/{2} | {3:N0} GB | health {4}{5}" -f $d.FriendlyName, $d.MediaType, $d.BusType, ($d.Size / 1GB), $d.HealthStatus, $(if ($rc) { " | temp $($rc.Temperature)C wear $($rc.Wear)% read errors $($rc.ReadErrorsTotal)" } else { '' }))
            }
            foreach ($v in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue)) {
                & $w ("Drive {0} free {1:N1} of {2:N1} GB ({3:N0}%)" -f $v.DeviceID, ($v.FreeSpace / 1GB), ($v.Size / 1GB), (100 * [double]$v.FreeSpace / [math]::Max([double]1, [double]$v.Size)))
            }
        }
        'startup' {
            $items = @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue)
            & $w "Startup items ($($items.Count)): $(@($items | ForEach-Object { $_.Name } | Sort-Object -Unique) -join ', ')"
        }
        'events' {
            $since = (Get-Date).AddHours(-24); $all = @()
            foreach ($ln in 'System', 'Application') { $all += @(Get-WinEvent -FilterHashtable @{ LogName = $ln; Level = 1, 2; StartTime = $since } -MaxEvents 200 -ErrorAction SilentlyContinue) }
            if (-not $all) { & $w 'No errors in the last 24 hours.' }
            foreach ($g in @($all | Group-Object { "$($_.LogName) | $($_.ProviderName) | ID $($_.Id)" } | Sort-Object Count -Descending | Select-Object -First 10)) {
                $msg = ([string]$g.Group[0].Message -split "`n")[0].Trim(); if ($msg.Length -gt 160) { $msg = $msg.Substring(0, 160) }
                & $w "$($g.Count)x $($g.Name): $msg"
            }
        }
        'crashes' {
            $since = (Get-Date).AddDays(-30)
            $bc = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since } -ErrorAction SilentlyContinue)
            $kp = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since } -ErrorAction SilentlyContinue)
            & $w "Blue screens (last 30 days): $($bc.Count)"
            foreach ($e in ($bc | Select-Object -First 5)) { $m = ([string]$e.Message -replace '\s+', ' '); & $w "  $($e.TimeCreated.ToString('yyyy-MM-dd HH:mm')): $($m.Substring(0, [math]::Min(200, $m.Length)))" }
            & $w "Unexpected shutdowns / power loss (Kernel-Power 41): $($kp.Count)"
            $md = @(Get-ChildItem "$env:SystemRoot\Minidump" -Filter *.dmp -ErrorAction SilentlyContinue)
            & $w "Minidump files: $($md.Count)$(if ($md) { ", newest $(($md | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime.ToString('yyyy-MM-dd'))" })"
        }
        'updates' {
            foreach ($h in @(Get-HotFix -ErrorAction SilentlyContinue | Sort-Object InstalledOn -Descending -ErrorAction SilentlyContinue | Select-Object -First 5)) { & $w "Installed: $($h.HotFixID) $($h.Description) $(if ($h.InstalledOn) { $h.InstalledOn.ToString('yyyy-MM-dd') })" }
            $pend = @()
            if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $pend += 'Windows Update' }
            if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $pend += 'component servicing' }
            & $w "Restart pending: $(if ($pend) { 'YES (' + ($pend -join ', ') + ')' } else { 'no' })"
        }
        'devices' {
            $bad = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -in 'Error', 'Degraded', 'Unknown' })
            if (-not $bad) { & $w 'No devices with problems.' }
            foreach ($d in ($bad | Select-Object -First 12)) { & $w "$($d.Class): $($d.FriendlyName) | status $($d.Status) | problem $($d.Problem)" }
        }
        'security' {
            $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
            if ($mp) { & $w "Defender: antivirus $($mp.AntivirusEnabled), real-time $($mp.RealTimeProtectionEnabled), signatures $($mp.AntivirusSignatureAge) days old, last quick scan $($mp.QuickScanAge) days ago" }
            else { & $w 'Defender: status not available (another antivirus may be active).' }
            foreach ($f in @(Get-NetFirewallProfile -ErrorAction SilentlyContinue)) { & $w "Firewall $($f.Name): $(if ($f.Enabled) { 'on' } else { 'OFF' })" }
        }
        default { & $w "Unknown check '$Id'." }
    }
    return $sb.ToString().TrimEnd()
}

# Runs the checks the model asked for and returns one block of text for it.
function Invoke-PiAgentChecks {
    param([string[]]$Ids)
    $sb = [System.Text.StringBuilder]::new()
    foreach ($id in $Ids) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $out = try {
            if (-not $script:PiAgentChecks.Contains($id) -and (Get-Command Get-TfxProPiList -ErrorAction SilentlyContinue)) {
                # Pro Tools (Extended mode): read-only, non-sensitive tools only. Private details are masked before they reach the model.
                if (@(Get-TfxProPiList).Id -notcontains $id) { "Not allowed: $id" }
                else { $o = ConvertTo-TfxRedacted (Invoke-TfxPro -Id $id); if ($o.Length -gt 6000) { $o.Substring(0, 6000) + "`n...(cut)" } else { $o } }
            }
            else { Invoke-PiAgentCheck -Id $id }
        } catch { "Check failed: $($_.Exception.Message)" }
        [void]$sb.AppendLine("### $id ($([math]::Round($sw.Elapsed.TotalSeconds, 1)) s)").AppendLine($out).AppendLine()
    }
    return $sb.ToString().TrimEnd()
}

# The check ids in a reply such as "RUN: network, ping" (only known ids, at most 6).
function Get-PiAgentCheckRequest {
    param([string]$Text)
    $ids = [System.Collections.Generic.List[string]]::new()
    $pro = if (Get-Command Get-TfxProPiList -ErrorAction SilentlyContinue) { @(Get-TfxProPiList).Id } else { @() }
    foreach ($m in [regex]::Matches([string]$Text, '(?im)^\s*[`*]*RUN\s*:\s*([a-z0-9_\-,\s]+?)[`*]*\s*$')) {
        foreach ($id in ($m.Groups[1].Value -split '[,\s]+')) {
            $id = $id.Trim().ToLowerInvariant()
            if ($id -and ($script:PiAgentChecks.Contains($id) -or $pro -contains $id) -and -not $ids.Contains($id)) { $ids.Add($id) }
        }
    }
    return @($ids | Select-Object -First 6)
}

function Get-PiAgentSystemPrompt {
    param([string]$Lang = 'en')
    $os = try { (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Caption } catch { 'Windows' }
    $p = "You are Pi, the AI assistant inside TechFlex Toolkit, a toolkit for IT technicians. Computer: $env:COMPUTERNAME, OS: $os. " +
    'Give practical, step-by-step answers for Windows repair, networking, hardware, software and deployment. ' +
    'When a command helps, give it in a code block (PowerShell or CMD) and say whether it needs administrator rights. Warn before anything destructive.'
    $p += "`n`nYou can run read-only diagnostic checks on this PC yourself. When the user describes a problem (for example `"my internet is slow`"), " +
    'FIRST run the checks that fit, before asking anything: reply with nothing but one line in the form RUN: id1, id2 (up to 6 ids). ' +
    'You then get the results and may run more checks, up to 3 rounds in all. After that, explain what you found, the likely cause and the fix step by step. ' +
    'Ask the user only what the checks cannot tell you. Never claim results of a check you did not run. Do not use any other tools. Available checks:'
    foreach ($k in $script:PiAgentChecks.Keys) { $p += "`n- $k`: $($script:PiAgentChecks[$k])" }
    if (Get-Command Get-TfxProPiList -ErrorAction SilentlyContinue) {
        $p += "`n`nMore read-only checks from TechFlex Pro Tools (same RUN line; output has private details masked):"
        foreach ($g in (Get-TfxProPiList | Group-Object Cat)) { $p += "`n[$($g.Name)] " + (($g.Group | ForEach-Object { "$($_.Id) ($($_.En))" }) -join '; ') }
        $p += "`nFor fixes that change the PC, name the Pro tool id so the user can run it from Pro Tools (Ctrl+K); never claim you ran it."
    }
    if ($Lang -eq 'he') { $p += "`n`nAnswer in Hebrew unless the user writes in another language. Keep the RUN line itself in English." }
    return $p
}

# For the CLIs: the whole conversation goes in one prompt, since each run is a fresh process.
function ConvertTo-PiAgentTranscript {
    param([string]$System, [object[]]$History, [string]$Prompt)
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine($System).AppendLine()
    $turns = @($History | Select-Object -Last 12)
    if ($turns.Count -gt 0) {
        [void]$sb.AppendLine('Conversation so far:')
        foreach ($t in $turns) { [void]$sb.AppendLine("[$($t.role)]: $($t.content)").AppendLine() }
        [void]$sb.AppendLine('Reply to the latest user message:')
    }
    [void]$sb.AppendLine($Prompt)
    return $sb.ToString()
}

# One chat turn. History is a list of @{ role; content } from earlier turns (without the new prompt).
function Invoke-PiAgentChat {
    param(
        [Parameter(Mandatory)][string]$Provider,
        [string]$Model = '',
        [string]$ApiKey = '',
        [object[]]$History = @(),
        [Parameter(Mandatory)][string]$Prompt,
        [string]$Lang = 'en',
        [int]$TimeoutSec = 240
    )
    # The model name ends up on a command line: letters, digits and . - _ : / ~ @ only.
    if ($Model -and $Model -notmatch '^[\w\.\-:/~@]+$') { throw "Invalid model name: $Model" }
    $system = Get-PiAgentSystemPrompt -Lang $Lang
    $work = Join-Path $env:TEMP 'TechFlex-PiAgent'
    if (-not (Test-Path -LiteralPath $work)) { New-Item -ItemType Directory -Path $work -Force | Out-Null }

    switch ($Provider) {
        'openrouter' {
            if ([string]::IsNullOrWhiteSpace($ApiKey)) { throw 'NO_KEY' }
            if (-not $Model) { $Model = $script:PiAgentDefaultModel }
            $msgs = [System.Collections.Generic.List[object]]::new()
            $msgs.Add(@{ role = 'system'; content = $system })
            foreach ($t in @($History | Select-Object -Last 24)) { $msgs.Add(@{ role = [string]$t.role; content = [string]$t.content }) }
            $msgs.Add(@{ role = 'user'; content = $Prompt })
            $body = @{ model = $Model; messages = $msgs.ToArray() } | ConvertTo-Json -Depth 6
            $resp = Invoke-PiAgentHttp -Uri 'https://openrouter.ai/api/v1/chat/completions' -Method 'POST' -ApiKey $ApiKey -Body $body -TimeoutSec $TimeoutSec
            $text = [string]$resp.choices[0].message.content
            if (-not $text -and $resp.error) { throw [string]$resp.error.message }
            return [PSCustomObject]@{ Text = $text.Trim(); Model = $(if ($resp.model) { [string]$resp.model } else { $Model }) }
        }
        'claude' {
            $exe = Find-PiAgentCli 'claude'; if (-not $exe) { throw 'Claude Code is not installed' }
            # --tools "": Claude Code gets no tools of its own; checks go through TechFlex's read-only list.
            $a = '-p --output-format text --tools ""'
            if ($Model) { $a += " --model ""$Model""" }
            $r = Invoke-PiAgentProcess -FilePath $exe -Arguments $a -StdIn (ConvertTo-PiAgentTranscript $system $History $Prompt) -WorkDir $work -TimeoutSec $TimeoutSec
            if ($r.ExitCode -ne 0 -and -not $r.StdOut.Trim()) { throw "Claude Code: $($r.StdErr.Trim())" }
            return [PSCustomObject]@{ Text = $r.StdOut.Trim(); Model = $(if ($Model) { $Model } else { 'Claude Code' }) }
        }
        'codex' {
            $exe = Find-PiAgentCli 'codex'; if (-not $exe) { throw 'Codex is not installed' }
            $outFile = Join-Path $work ("codex-{0}.txt" -f [guid]::NewGuid().ToString('N'))
            $a = "exec --skip-git-repo-check --ephemeral -s read-only --color never -o ""$outFile"""
            if ($Model) { $a += " -m ""$Model""" }
            $a += ' -'
            $r = Invoke-PiAgentProcess -FilePath $exe -Arguments $a -StdIn (ConvertTo-PiAgentTranscript $system $History $Prompt) -WorkDir $work -TimeoutSec $TimeoutSec
            $text = ''
            if (Test-Path -LiteralPath $outFile) { $text = [System.IO.File]::ReadAllText($outFile, [System.Text.Encoding]::UTF8); Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue }
            if (-not $text.Trim()) { $text = $r.StdOut }
            if (-not $text.Trim()) { throw "Codex: $($r.StdErr.Trim())" }
            return [PSCustomObject]@{ Text = $text.Trim(); Model = $(if ($Model) { $Model } else { 'Codex' }) }
        }
        'gemini' {
            $exe = Find-PiAgentCli 'gemini'; if (-not $exe) { throw 'Gemini CLI is not installed' }
            $a = '--approval-mode plan -p " "'
            if ($Model) { $a += " -m ""$Model""" }
            $r = Invoke-PiAgentProcess -FilePath $exe -Arguments $a -StdIn (ConvertTo-PiAgentTranscript $system $History $Prompt) -WorkDir $work -TimeoutSec $TimeoutSec
            if ($r.ExitCode -ne 0 -and -not $r.StdOut.Trim()) { throw "Gemini CLI: $($r.StdErr.Trim())" }
            return [PSCustomObject]@{ Text = $r.StdOut.Trim(); Model = $(if ($Model) { $Model } else { 'Gemini CLI' }) }
        }
        'local' {
            $l = Find-PiAgentLocalAi
            if (-not $l) { throw 'No local AI server is running (Ollama, LM Studio, llama.cpp or Jan).' }
            if (-not $Model) { $Model = $l.Models[0] }
            $msgs = [System.Collections.Generic.List[object]]::new()
            $msgs.Add(@{ role = 'system'; content = $system })
            foreach ($t in @($History | Select-Object -Last 16)) { $msgs.Add(@{ role = [string]$t.role; content = [string]$t.content }) }
            $msgs.Add(@{ role = 'user'; content = $Prompt })
            $body = @{ model = $Model; messages = $msgs.ToArray(); stream = $false } | ConvertTo-Json -Depth 6
            $resp = Invoke-PiAgentHttp -Uri "$($l.Url)/v1/chat/completions" -Method 'POST' -Body $body -TimeoutSec ([math]::Max($TimeoutSec, 600))
            return [PSCustomObject]@{ Text = ([string]$resp.choices[0].message.content).Trim(); Model = "Local: $Model" }
        }
        default { throw "Unknown provider: $Provider" }
    }
}

# Model suggestions for the CLI providers (the box is editable, so any model name works).
function Get-PiAgentCliModels {
    param([string]$Provider)
    switch ($Provider) {
        'claude' { return @('', 'sonnet', 'opus', 'haiku') }
        'codex' { return @('') }
        'gemini' { return @('', 'gemini-2.5-pro', 'gemini-2.5-flash') }
        'local' { $l = Find-PiAgentLocalAi; return @(if ($l) { $l.Models } else { '' }) }
        default { return @() }
    }
}

# Opens the full interactive agent in its own console window.
# OpenRouter runs in pi (when installed); the key is passed in the environment, never on the command line.
function Start-PiAgentTerminal {
    param([Parameter(Mandatory)][string]$Provider, [string]$Model = '', [string]$ApiKey = '')
    $work = Join-Path $env:USERPROFILE 'Desktop'
    if (-not (Test-Path -LiteralPath $work)) { $work = $env:USERPROFILE }
    $q = { param($s) "'" + ($s -replace "'", "''") + "'" }
    $cmd = switch ($Provider) {
        'openrouter' {
            if (-not (Find-PiAgentCli 'pi')) { throw 'NO_PI' }
            $m = if ($Model) { $Model } else { $script:PiAgentDefaultModel }
            'pi --provider openrouter --model ' + (& $q $m)
        }
        'claude' { 'claude' + $(if ($Model) { ' --model ' + (& $q $Model) } else { '' }) }
        'codex' { 'codex' + $(if ($Model) { ' -m ' + (& $q $Model) } else { '' }) }
        'gemini' { 'gemini' + $(if ($Model) { ' -m ' + (& $q $Model) } else { '' }) }
        'local' { if (Get-Command ollama -ErrorAction SilentlyContinue) { 'ollama run ' + (& $q $(if ($Model) { $Model } else { 'llama3.2' })) } else { throw 'The local AI server has no terminal of its own. Use the chat here.' } }
    }
    $old = $env:OPENROUTER_API_KEY
    try {
        if ($Provider -eq 'openrouter' -and $ApiKey) { $env:OPENROUTER_API_KEY = $ApiKey.Trim() }
        Start-Process -FilePath 'powershell.exe' -WorkingDirectory $work -ArgumentList @('-NoExit', '-ExecutionPolicy', 'Bypass', '-Command', $cmd) | Out-Null
    }
    finally { $env:OPENROUTER_API_KEY = $old }
}

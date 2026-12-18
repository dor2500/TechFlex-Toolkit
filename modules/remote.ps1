# remote.ps1
# Remote support: AnyDesk embedded inside the TechFlex window (no browser, no manual download),
# plus Quick Assist / Remote Desktop helpers.

if (-not ('TechFlexWin32' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class TechFlexWin32
{
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr hWnd);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder sb, int max);
    [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr hWnd, uint cmd);
    [DllImport("user32.dll")] public static extern IntPtr SetParent(IntPtr child, IntPtr parent);
    [DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr hWnd);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] public static extern IntPtr GetWindowLongPtr(IntPtr hWnd, int idx);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] public static extern IntPtr SetWindowLongPtr(IntPtr hWnd, int idx, IntPtr val);
    [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr hWnd, int x, int y, int w, int h, bool repaint);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int cmd);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);

    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }

    public const int GWL_STYLE = -16;
    public const long WS_CHILD = 0x40000000L, WS_POPUP = 0x80000000L, WS_CAPTION = 0x00C00000L, WS_THICKFRAME = 0x00040000L,
                      WS_MINIMIZEBOX = 0x00020000L, WS_MAXIMIZEBOX = 0x00010000L, WS_SYSMENU = 0x00080000L, WS_VISIBLE = 0x10000000L,
                      WS_MAXIMIZE = 0x01000000L, WS_MINIMIZE = 0x20000000L;

    // Largest visible, unowned top-level window that belongs to one of the given process ids.
    public static IntPtr FindMainWindow(int[] pids) { return FindMainWindow(pids, new long[0]); }

    // Same, skipping windows already known to be unusable (e.g. owned by an elevated AnyDesk).
    public static IntPtr FindMainWindow(int[] pids, long[] skip)
    {
        IntPtr best = IntPtr.Zero; long bestArea = 0;
        var skipSet = new HashSet<long>(skip);
        var set = new HashSet<uint>();
        foreach (int p in pids) set.Add((uint)p);
        EnumWindows(delegate (IntPtr h, IntPtr l) {
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (!set.Contains(pid) || !IsWindowVisible(h) || skipSet.Contains(h.ToInt64())) return true;
            if (GetWindow(h, 4 /*GW_OWNER*/) != IntPtr.Zero) return true;
            // A minimized AnyDesk (parked there when TechFlex closed) is only a tiny strip: still reuse it,
            // but prefer a normal window if there is one.
            if (IsIconic(h)) { if (best == IntPtr.Zero) best = h; return true; }
            RECT r; GetWindowRect(h, out r);
            long area = (long)(r.Right - r.Left) * (r.Bottom - r.Top);
            if (area > bestArea && (r.Right - r.Left) > 300 && (r.Bottom - r.Top) > 250) { best = h; bestArea = area; }
            return true;
        }, IntPtr.Zero);
        return best;
    }

    // Every visible, unowned top-level window of the given processes (used to spot the window a new session opens).
    public static long[] ListWindows(int[] pids)
    {
        var list = new List<long>();
        var set = new HashSet<uint>();
        foreach (int p in pids) set.Add((uint)p);
        EnumWindows(delegate (IntPtr h, IntPtr l) {
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (set.Contains(pid) && IsWindowVisible(h) && GetWindow(h, 4 /*GW_OWNER*/) == IntPtr.Zero) list.Add(h.ToInt64());
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }

    public static int WindowPid(IntPtr h) { uint pid; GetWindowThreadProcessId(h, out pid); return (int)pid; }

    public static long Area(IntPtr h)
    {
        RECT r; if (!GetWindowRect(h, out r)) return 0;
        if ((r.Right - r.Left) < 320 || (r.Bottom - r.Top) < 220) return 0;
        return (long)(r.Right - r.Left) * (r.Bottom - r.Top);
    }

    public static string Title(IntPtr h) { var sb = new StringBuilder(256); GetWindowText(h, sb, 256); return sb.ToString(); }

    public static void Close(IntPtr h) { PostMessage(h, 0x0010 /*WM_CLOSE*/, IntPtr.Zero, IntPtr.Zero); }

    public static long Embed(IntPtr child, IntPtr host, int w, int h)
    {
        ShowWindow(child, 9 /*SW_RESTORE: a maximized window would cover the whole screen once embedded*/);
        long old = GetWindowLongPtr(child, GWL_STYLE).ToInt64() & ~(WS_MAXIMIZE | WS_MINIMIZE);
        long style = old & ~(WS_MAXIMIZE | WS_MINIMIZE | WS_POPUP | WS_CAPTION | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX | WS_SYSMENU);
        style |= WS_CHILD | WS_VISIBLE;
        SetWindowLongPtr(child, GWL_STYLE, new IntPtr(style));
        SetParent(child, host);
        MoveWindow(child, 0, 0, w, h, true);
        ShowWindow(child, 5 /*SW_SHOW*/);
        return old;
    }

    public static void Release(IntPtr child, long oldStyle)
    {
        if (!IsWindow(child)) return;
        SetParent(child, IntPtr.Zero);
        SetWindowLongPtr(child, GWL_STYLE, new IntPtr(oldStyle & ~(WS_MAXIMIZE | WS_MINIMIZE)));
        ShowWindow(child, 9);
        MoveWindow(child, 120, 120, 1000, 700, true);
    }
}
'@
}

$script:AnyDeskDownloadUrl = 'https://download.anydesk.com/AnyDesk.exe'

function Get-AnyDeskCachePath {
    return (Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\AnyDesk\AnyDesk.exe')
}

function Test-AnyDeskSignature {
    param([Parameter(Mandatory)][string]$Path)
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    return ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match 'AnyDesk|philandro')
}

function Get-AnyDeskPath {
    # Installed AnyDesk first, then the portable copy TechFlex keeps; fetch the portable build silently if neither exists.
    param([scriptblock]$LogCallback)
    $candidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'AnyDesk\AnyDesk.exe'),
        (Join-Path $env:ProgramFiles 'AnyDesk\AnyDesk.exe'),
        (Get-AnyDeskCachePath)
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) { return $c }
    }
    $dest = Get-AnyDeskCachePath
    New-Item -ItemType Directory -Path (Split-Path $dest) -Force | Out-Null
    if ($LogCallback) { & $LogCallback 'AnyDesk not found - fetching the official portable AnyDesk (one time, ~5 MB)...' 'INFO' }
    $tmp = "$dest.download"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $script:AnyDeskDownloadUrl -OutFile $tmp -UseBasicParsing
    if (-not (Test-AnyDeskSignature -Path $tmp)) {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        throw 'The downloaded AnyDesk file is not signed by AnyDesk Software GmbH. Aborted.'
    }
    Move-Item -LiteralPath $tmp -Destination $dest -Force
    if ($LogCallback) { & $LogCallback "AnyDesk ready: $dest" 'OK' }
    return $dest
}

function Get-AnyDeskExe {
    # Installed AnyDesk first, then TechFlex's portable copy. Empty when neither exists (nothing is downloaded here).
    foreach ($c in @((Join-Path ${env:ProgramFiles(x86)} 'AnyDesk\AnyDesk.exe'), (Join-Path $env:ProgramFiles 'AnyDesk\AnyDesk.exe'), (Get-AnyDeskCachePath))) {
        if ($c -and (Test-Path -LiteralPath $c)) { return $c }
    }
    return ''
}

function Invoke-AnyDeskCli {
    # AnyDesk's --get-* commands print only through a pipe, and could wait on a stuck AnyDesk: cap at a few seconds.
    param([Parameter(Mandatory)][string]$ExePath, [Parameter(Mandatory)][string]$Argument, [int]$TimeoutMs = 6000)
    $psi = [System.Diagnostics.ProcessStartInfo]::new($env:ComSpec, "/c `"`"$ExePath`" $Argument | more`"")
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $task = $p.StandardOutput.ReadToEndAsync()
    if (-not $p.WaitForExit($TimeoutMs)) { try { $p.Kill() } catch { }; return '' }
    return (($task.Result -split "`r?`n" | Where-Object { $_.Trim() }) -join ' ').Trim()
}

function Get-AnyDeskInfo {
    # Everything the "This computer" card shows. Takes about a second (three quick AnyDesk calls).
    $exe = Get-AnyDeskExe
    $svc = Get-Service -Name 'AnyDesk*' -ErrorAction SilentlyContinue | Select-Object -First 1
    $info = [ordered]@{
        Exe = $exe; Found = [bool]$exe; Installed = [bool]$svc -or ($exe -and $exe -notlike "$env:LOCALAPPDATA*")
        ServiceRunning = [bool]($svc -and $svc.Status -eq 'Running'); Id = ''; Alias = ''; Status = ''; Version = ''
    }
    if ($exe) {
        $id = Invoke-AnyDeskCli -ExePath $exe -Argument '--get-id'
        $info.Id = if ($id -match '^\d{6,}$') { $id } else { Get-AnyDeskId }
        $alias = Invoke-AnyDeskCli -ExePath $exe -Argument '--get-alias'
        $info.Alias = if ($alias -match '^\S+@\S+$') { $alias } else { '' }
        $info.Status = (Invoke-AnyDeskCli -ExePath $exe -Argument '--get-status').ToLower()
        $info.Version = Invoke-AnyDeskCli -ExePath $exe -Argument '--version'
    } else {
        $info.Id = Get-AnyDeskId
    }
    return [pscustomobject]$info
}

function Read-AnyDeskText {
    # AnyDesk writes some files as UTF-16 and keeps them open: read shared, detect the encoding.
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return '' }
    $fs = [System.IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite, Delete')
    try {
        $ms = [System.IO.MemoryStream]::new(); $fs.CopyTo($ms); $b = $ms.ToArray()
    } finally { $fs.Dispose() }
    if ($b.Length -ge 2 -and (($b[0] -eq 0xFF -and $b[1] -eq 0xFE) -or ($b.Length -ge 4 -and $b[1] -eq 0 -and $b[3] -eq 0))) {
        return [System.Text.Encoding]::Unicode.GetString($b).TrimStart([char]0xFEFF)
    }
    return [System.Text.Encoding]::UTF8.GetString($b).TrimStart([char]0xFEFF)
}

function ConvertFrom-AnyDeskConnectionTrace {
    # connection_trace.txt: "Outgoing   2026-12-18, 13:05   User   1234567890   1234567890" (direction, time, how it was
    # accepted: User / Passwd / Token, remote ID). Returns one row per remote device, newest first.
    param([string[]]$Lines, [hashtable]$Names = @{}, [int]$Max = 30)
    $rows = foreach ($l in $Lines) {
        if ($l -match '^\s*(Incoming|Outgoing)\s+(\d{4}-\d{2}-\d{2}),\s*(\d{1,2}:\d{2})\s+(\S+)\s+(\S+)') {
            $when = [datetime]::MinValue
            [void][datetime]::TryParseExact("$($Matches[2]) $($Matches[3])", [string[]]@('yyyy-MM-dd HH:mm', 'yyyy-MM-dd H:mm'), [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$when)
            [pscustomobject]@{ Dir = $(if ($Matches[1] -eq 'Incoming') { 'in' } else { 'out' }); When = $when; Auth = $Matches[4]; Id = $Matches[5] }
        }
    }
    $out = foreach ($g in @($rows | Group-Object Id)) {
        $last = $g.Group | Sort-Object When -Descending | Select-Object -First 1
        $outN = @($g.Group | Where-Object Dir -eq 'out').Count
        [pscustomobject]@{
            Id       = $g.Name
            IdText   = Format-AnyDeskId $g.Name
            Name     = [string]$Names[$g.Name]
            LastTime = $last.When
            When     = $(if ($last.When -gt [datetime]::MinValue) { $last.When.ToString('yyyy-MM-dd  HH:mm') } else { '' })
            Dir      = $last.Dir
            Auth     = $last.Auth
            Count    = $g.Count
            OutCount = $outN
            InCount  = $g.Count - $outN
        }
    }
    return @($out | Sort-Object LastTime -Descending | Select-Object -First $Max)
}

function Get-AnyDeskRecentConnections {
    param([int]$Max = 30)
    $names = @{}
    $conf = Read-AnyDeskText -Path (Join-Path $env:APPDATA 'AnyDesk\user.conf')
    $m = [regex]::Match($conf, '(?m)^ad\.roster\.items=(.*)$')
    if ($m.Success) {
        # id,id,alias,name;...
        foreach ($item in $m.Groups[1].Value.Trim() -split ';') {
            $f = $item -split ','
            if ($f.Count -ge 1 -and $f[0]) { $label = @($f[2..([Math]::Max(2, $f.Count - 1))] | Where-Object { $_ -and $_ -notmatch '^\d+$' }) | Select-Object -First 1; if ($label) { $names[$f[0]] = $label } }
        }
    }
    $lines = foreach ($p in @((Join-Path $env:ProgramData 'AnyDesk\connection_trace.txt'), (Join-Path $env:APPDATA 'AnyDesk\connection_trace.txt'))) {
        (Read-AnyDeskText -Path $p) -split "`r?`n"
    }
    return @(ConvertFrom-AnyDeskConnectionTrace -Lines $lines -Names $names -Max $Max)
}

function Get-AnyDeskTracePath { return (Join-Path $env:APPDATA 'AnyDesk\ad.trace') }

function Read-AnyDeskTraceTail {
    # New lines of AnyDesk's log since Offset (-1 = start from the end now). Handles the log being rotated.
    param([string]$Path = (Get-AnyDeskTracePath), [long]$Offset = -1)
    if (-not (Test-Path -LiteralPath $Path)) { return [pscustomobject]@{ Offset = 0L; Lines = @() } }
    $fs = [System.IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite, Delete')
    try {
        $len = $fs.Length
        if ($Offset -lt 0) { return [pscustomobject]@{ Offset = $len; Lines = @() } }
        if ($len -lt $Offset) { $Offset = 0 }
        if ($len -eq $Offset) { return [pscustomobject]@{ Offset = $len; Lines = @() } }
        $fs.Position = $Offset
        $buf = New-Object byte[] ([int][Math]::Min($len - $Offset, 4MB))
        $n = $fs.Read($buf, 0, $buf.Length)
        $text = [System.Text.Encoding]::UTF8.GetString($buf, 0, $n)
        # Keep a half-written last line for the next read.
        $cut = $text.LastIndexOf("`n")
        if ($cut -lt 0) { return [pscustomobject]@{ Offset = $Offset; Lines = @() } }
        $used = [System.Text.Encoding]::UTF8.GetByteCount($text.Substring(0, $cut + 1))
        return [pscustomobject]@{ Offset = $Offset + $used; Lines = @($text.Substring(0, $cut) -split "`r?`n") }
    } finally { $fs.Dispose() }
}

function ConvertFrom-AnyDeskTraceLines {
    # Turns ad.trace lines into session events:
    #   Count       ad_app.control "Session count: (all, incoming)"
    #   OutRequest  a connection request left (Pid = the process that shows the session window)
    #   OutError    AnyDesk's "disconnected" dialog with its reason (wrong ID, declined, offline...)
    #   OutStarted / OutStopped   app.frontend_session (you control another device; Pid = that window's process)
    #   InStarted / InStopped     app.backend_session (someone controls this computer)
    # Since (UTC, the log's own clock) drops older lines, e.g. the whole old log read again after it rotated.
    param([string[]]$Lines, [datetime]$Since = [datetime]::MinValue)
    foreach ($l in $Lines) {
        if ($l -notmatch '^\s*\w+\s+(\S+)\s+(\S+)\s+(\w+)\s+(\d+)\s+\d+\s+(\S+) - (.*)$') { continue }
        $procId = [int]$Matches[4]; $src = $Matches[5]; $msg = $Matches[6]
        if ($Since -ne [datetime]::MinValue) {
            $t = [datetime]::MinValue
            if (-not [datetime]::TryParseExact("$($Matches[1]) $($Matches[2])", [string[]]@('yyyy-MM-dd HH:mm:ss.fff', 'yyyy-MM-dd HH:mm:ss'), [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$t) -or $t -lt $Since) { continue }
        }
        if ($src -eq 'ad_app.control' -and $msg -match '^Session count: \((\d+), (\d+)\)') {
            [pscustomobject]@{ Type = 'Count'; Pid = $procId; Total = [int]$Matches[1]; Incoming = [int]$Matches[2] }
        } elseif ($src -eq 'win_app.frontend' -and ($msg -match '^Auto-connecting to client' -or $msg -match '^Session count: [1-9]')) {
            [pscustomobject]@{ Type = 'OutRequest'; Pid = $procId }
        } elseif ($src -eq 'gui.display_panel' -and $msg -match '^Showing the disconnect dialog \((.+)$') {
            [pscustomobject]@{ Type = 'OutError'; Pid = $procId; Reason = ($Matches[1].Trim().TrimEnd(')').Trim()) }
        } elseif ($src -eq 'app.frontend_session' -and $msg -match '^Session started') {
            [pscustomobject]@{ Type = 'OutStarted'; Pid = $procId }
        } elseif ($src -eq 'app.frontend_session' -and $msg -match '^Session stopped') {
            [pscustomobject]@{ Type = 'OutStopped'; Pid = $procId }
        } elseif ($src -eq 'app.backend_session' -and $msg -match '^Session started') {
            [pscustomobject]@{ Type = 'InStarted'; Pid = $procId }
        } elseif ($src -eq 'app.backend_session' -and $msg -match '^Session stopped') {
            [pscustomobject]@{ Type = 'InStopped'; Pid = $procId }
        }
    }
}

function Get-AnyDeskSessionArguments {
    param([Parameter(Mandatory)][string]$Target, [switch]$FileTransfer, [switch]$Plain, [switch]$WithPassword)
    $t = ($Target -replace '\s', '')
    # An ID, an alias (name@ad) or an IP address / host name - never anything that could add switches.
    if ($t -notmatch '^[A-Za-z0-9][\w\.\-@:]*$' -or $t -match '--') { throw "Not a valid AnyDesk ID or address: $Target" }
    $a = @($t)
    if ($FileTransfer) { $a += '--file-transfer' }
    if ($Plain) { $a += '--plain' }
    if ($WithPassword) { $a += '--with-password' }
    return ($a -join ' ')
}

function Start-AnyDeskSession {
    # --plain opens the session in a window with no AnyDesk frame or menus, so TechFlex can host just the remote screen.
    # A password goes through stdin (--with-password), never on the command line where Task Manager would show it.
    param([Parameter(Mandatory)][string]$ExePath, [Parameter(Mandatory)][string]$Target, [string]$Password = '', [switch]$FileTransfer, [switch]$Plain)
    $argLine = Get-AnyDeskSessionArguments -Target $Target -FileTransfer:$FileTransfer -Plain:$Plain -WithPassword:([bool]$Password)
    $psi = [System.Diagnostics.ProcessStartInfo]::new($ExePath, $argLine)
    if ($Password) {
        $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true
        $p = [System.Diagnostics.Process]::Start($psi)
        $p.StandardInput.WriteLine($Password); $p.StandardInput.Close()
    } else {
        $psi.UseShellExecute = $true
        $p = [System.Diagnostics.Process]::Start($psi)
    }
    return $p
}

function Set-AnyDeskUnattendedPassword {
    # Sets the password for Unattended Access (AnyDesk needs administrator rights for this). Returns the exit code.
    param([Parameter(Mandatory)][string]$ExePath, [Parameter(Mandatory)][string]$Password)
    $psi = [System.Diagnostics.ProcessStartInfo]::new($ExePath, '--set-password')
    $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true; $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $p.StandardInput.WriteLine($Password); $p.StandardInput.Close()
    if (-not $p.WaitForExit(20000)) { try { $p.Kill() } catch { }; return -1 }
    return $p.ExitCode
}

function Get-AnyDeskId {
    foreach ($conf in @((Join-Path $env:ProgramData 'AnyDesk\system.conf'), (Join-Path $env:APPDATA 'AnyDesk\system.conf'))) {
        if (Test-Path -LiteralPath $conf) {
            $line = Select-String -LiteralPath $conf -Pattern '^ad\.anynet\.id=(\d+)' | Select-Object -First 1
            if ($line) { return $line.Matches[0].Groups[1].Value }
        }
    }
    return ''
}

function Format-AnyDeskId {
    param([string]$Id)
    if ($Id -match '^\d{9,10}$') { return ($Id -replace '(\d)(?=(\d{3})+$)', '$1 ') }
    return $Id
}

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

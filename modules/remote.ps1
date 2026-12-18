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

function Start-AnyDeskForEmbed {
    # Starts (or reuses) AnyDesk and returns the handle of its main window, waiting up to $TimeoutSec.
    param(
        [Parameter(Mandatory)][string]$ExePath,
        [string]$ConnectTo = '',
        [int]$TimeoutSec = 25
    )
    $argLine = if ($ConnectTo) { ($ConnectTo -replace '\s', '') } else { '' }
    if ($argLine) { Start-Process -FilePath $ExePath -ArgumentList $argLine | Out-Null }
    else { Start-Process -FilePath $ExePath | Out-Null }

    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 400
        $pids = @(Get-Process -Name 'AnyDesk' -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
        if ($pids.Count -gt 0) {
            $h = [TechFlexWin32]::FindMainWindow([int[]]$pids)
            if ($h -ne [IntPtr]::Zero) { return $h }
        }
    }
    return [IntPtr]::Zero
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

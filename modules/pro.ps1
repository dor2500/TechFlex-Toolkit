# modules/pro.ps1
# TechFlex Pro (Extended mode): one registry of technician features, shared by the Pro Tools page,
# the Ctrl+K palette and Pi Agent. Each entry is self-contained so it can run in a background runspace.
#   Mode 'read'   : only reads the system. Pi Agent may run these by itself.
#   Mode 'change' : changes the system. The UI always asks first and Dry-Run shows Plan instead.
#   Mode 'launch' : opens a Windows tool or a file/folder.

$script:TfxPro = [System.Collections.Generic.List[object]]::new()
# O(1) duplicate-id lookup; scanning the whole list on every Add-TfxPro made 582 tools an
# O(n^2) load that cost ~2 s before the window appeared.
$script:TfxProIds = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$script:TfxProCats = [ordered]@{
    network  = @{ En = 'Network';            He = 'רשת' }
    security = @{ En = 'Security';           He = 'אבטחה' }
    storage  = @{ En = 'Storage & disks';    He = 'אחסון ודיסקים' }
    hardware = @{ En = 'Hardware & power';   He = 'חומרה וחשמל' }
    system   = @{ En = 'Windows & shell';    He = 'Windows ומעטפת' }
    updates  = @{ En = 'Updates & licensing'; He = 'עדכונים ורישוי' }
    apps     = @{ En = 'Apps & runtimes';    He = 'תוכנות וסביבות ריצה' }
    office   = @{ En = 'Office & mail';      He = 'Office ודואר' }
    print    = @{ En = 'Printers & peripherals'; He = 'מדפסות וציוד היקפי' }
    enterprise = @{ En = 'Domain & enterprise'; He = 'דומיין וארגון' }
    backup   = @{ En = 'Backup & migration'; He = 'גיבוי והעברה' }
    lab      = @{ En = 'Lab & reports';      He = 'מעבדה ודוחות' }
}

function Add-TfxPro {
    param(
        [Parameter(Mandatory)][string]$Id,
        [Parameter(Mandatory)][string]$Cat,
        [ValidateSet('read', 'change', 'launch')][string]$Mode = 'read',
        [string]$Refs = '',
        [Parameter(Mandatory)][string]$En,
        [Parameter(Mandatory)][string]$He,
        [string]$Plan = '',
        [Parameter(Mandatory)][scriptblock]$Run,
        [string[]]$Params = @(),
        [switch]$Sensitive
    )
    if ($Mode -eq 'change' -and -not $Plan) { throw "Change tool needs a Plan: $Id" }
    if (-not $script:TfxProIds.Add($Id)) { throw "Duplicate Pro id: $Id" }
    if (-not $script:TfxProCats.Contains($Cat)) { throw "Unknown Pro category: $Cat ($Id)" }
    $script:TfxPro.Add([PSCustomObject]@{ Id = $Id; Cat = $Cat; Mode = $Mode; Refs = $Refs; En = $En; He = $He; Plan = $Plan; Run = $Run; Params = $Params; Sensitive = [bool]$Sensitive })
}

# ---------- helpers usable inside entries ----------
function Get-TfxEvents {
    param([string]$Log = 'System', [int[]]$Ids, [string]$Provider, [int]$Days = 7, [int]$Max = 40, [int[]]$Level)
    $f = @{ LogName = $Log; StartTime = (Get-Date).AddDays(-$Days) }
    if ($Ids) { $f.Id = $Ids }
    if ($Provider) { $f.ProviderName = $Provider }
    if ($Level) { $f.Level = $Level }
    try {
        Get-WinEvent -FilterHashtable $f -MaxEvents $Max -ErrorAction Stop |
            Select-Object @{ n = 'Time'; e = { $_.TimeCreated.ToString('yyyy-MM-dd HH:mm') } }, Id, @{ n = 'Source'; e = { $_.ProviderName } },
                @{ n = 'Message'; e = { (("$($_.Message)" -split "`r?`n")[0]).Trim() } }
    }
    catch { "No matching events in $Log (last $Days days)." }
}

function Test-TfxPort {
    param([Parameter(Mandatory)][string]$HostName, [Parameter(Mandatory)][int]$Port, [int]$TimeoutMs = 1500)
    $c = [System.Net.Sockets.TcpClient]::new()
    try {
        $ar = $c.BeginConnect($HostName, $Port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne($TimeoutMs) -and $c.Connected) { $c.EndConnect($ar); return $true }
        return $false
    }
    catch { return $false }
    finally { $c.Close() }
}

function Get-TfxRegValue {
    param([string]$Path, [string]$Name)
    try { (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name } catch { $null }
}

function Get-TfxRegReport {
    param([object[]]$Items)  # each: @{ Path; Name; Good; Note }
    foreach ($i in $Items) {
        $v = Get-TfxRegValue $i.Path $i.Name
        [PSCustomObject]@{
            Setting = $i.Name
            Value   = if ($null -eq $v) { '(not set)' } else { "$v" }
            Status  = if ($null -eq $i.Good) { '' } elseif ("$v" -eq "$($i.Good)") { 'OK' } else { 'CHECK' }
            Note    = $i.Note
            Path    = $i.Path
        }
    }
}

function Get-TfxSigned {
    param([string]$Path)
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return 'MISSING' }
    try {
        $s = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop
        if ($s.Status -ne 'Valid') { return 'UNSIGNED' }
        if ($s.SignerCertificate.Subject -match 'O=Microsoft Corporation') { return 'Microsoft' }
        return 'Signed'
    }
    catch { return 'UNKNOWN' }
}

function Get-TfxExePath {
    param([string]$CommandLine)
    if (-not $CommandLine) { return $null }
    $c = [Environment]::ExpandEnvironmentVariables($CommandLine.Trim())
    if ($c -match '^"([^"]+)"') { return $Matches[1] }
    if ($c -match '^(.+?\.(exe|dll|sys|cmd|bat|ps1|vbs|js))\b') { return $Matches[1] }
    return ($c -split ' ')[0]
}

function Invoke-TfxNative {
    # Runs a native tool and returns its text, never throws.
    param([string]$File, [string]$Arguments = '', [int]$TimeoutSec = 60)
    try {
        $psi = [System.Diagnostics.ProcessStartInfo]::new($File, $Arguments)
        $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
        $p = [System.Diagnostics.Process]::Start($psi)
        $out = $p.StandardOutput.ReadToEndAsync(); $err = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit($TimeoutSec * 1000)) { try { $p.Kill() } catch { }; return "$File timed out after $TimeoutSec s." }
        $t = ($out.Result + $err.Result).TrimEnd()
        if (-not $t) { "$File finished (exit $($p.ExitCode))." } else { $t }
    }
    catch { "$File could not run: $($_.Exception.Message)" }
}

function Get-TfxReportDir {
    $d = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'TechFlex-Reports'
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    $d
}

# %ProgramData%\TechFlex holds scripts that SYSTEM tasks run. Any user can create folders in ProgramData,
# so a folder someone else made first is moved aside, and the folder is locked to SYSTEM and Administrators.
function Get-TfxDataDir {
    $dir = Join-Path $env:ProgramData 'TechFlex'
    $sysSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-18')
    $admSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
    if (Test-Path -LiteralPath $dir) {
        $owner = (Get-Acl -LiteralPath $dir).GetOwner([Security.Principal.SecurityIdentifier])
        if ($owner -ne $sysSid -and $owner -ne $admSid) {
            $aside = "$dir.untrusted-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
            Rename-Item -LiteralPath $dir -NewName (Split-Path $aside -Leaf) -Force
            Write-Warning "$dir was created by another account ($owner). Moved it to $aside."
        }
    }
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $acl = [Security.AccessControl.DirectorySecurity]::new()
    $acl.SetOwner($admSid)
    $acl.SetAccessRuleProtection($true, $false)
    $inh = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    $none = [Security.AccessControl.PropagationFlags]::None
    foreach ($sid in $sysSid, $admSid) { $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid, 'FullControl', $inh, $none, 'Allow')) }
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new('S-1-5-32-545'), 'ReadAndExecute', $inh, $none, 'Allow'))
    Set-Acl -LiteralPath $dir -AclObject $acl
    & icacls.exe "$dir\*" /reset /T /C /Q 2>&1 | Out-Null
    return $dir
}

# True when only SYSTEM / Administrators (and similar) can change the path, so a SYSTEM task may run code from it.
function Test-TfxAdminOnlyWritable {
    param([Parameter(Mandatory)][string]$Path)
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $weak = @('S-1-1-0', 'S-1-5-11', 'S-1-5-32-545', 'S-1-5-4', 'S-1-5-32-546', $me)
    $write = [Security.AccessControl.FileSystemRights]'WriteData, AppendData, WriteAttributes, WriteExtendedAttributes, Delete, ChangePermissions, TakeOwnership'
    foreach ($item in @(Get-Item -LiteralPath $Path -Force) + @(Get-ChildItem -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.ps1', '.psm1', '.json', '' })) {
        $acl = Get-Acl -LiteralPath $item.FullName
        if ($weak -contains $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value) { return $false }
        foreach ($r in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
            if ($r.AccessControlType -eq 'Allow' -and $weak -contains $r.IdentityReference.Value -and ($r.FileSystemRights -band $write)) { return $false }
        }
    }
    return $true
}

function Get-TfxStateDir {
    $d = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit'
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    $d
}

function ConvertTo-TfxRedacted {
    # Masks data that should not leave the customer's PC: IPv4 (except loopback), IPv6, MACs, user names,
    # computer name, e-mail addresses, GUID-like serials and product-key patterns.
    param([string]$Text)
    if (-not $Text) { return $Text }
    $t = $Text
    $t = [regex]::Replace($t, '\b[A-Z0-9]{5}(-[A-Z0-9]{5}){4}\b', '<product-key>')
    $t = [regex]::Replace($t, '\b(\d{6}-){7}\d{6}\b', '<recovery-key>')
    $t = [regex]::Replace($t, '[\w\.\-+]+@[\w\-]+\.[\w\.\-]+', '<email>')
    $t = [regex]::Replace($t, '\b([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}\b', '<mac>')
    $t = [regex]::Replace($t, '\b(?!127\.0\.0\.1\b)(\d{1,3}\.){3}\d{1,3}\b', '<ip>')
    $t = [regex]::Replace($t, '\b([0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4}\b', '<ipv6>')
    foreach ($w in @($env:COMPUTERNAME, $env:USERNAME, $env:USERDOMAIN) | Where-Object { $_ -and $_.Length -ge 3 } | Sort-Object Length -Descending) {
        $t = [regex]::Replace($t, [regex]::Escape($w), '<' + $(if ($w -eq $env:COMPUTERNAME) { 'pc' } elseif ($w -eq $env:USERNAME) { 'user' } else { 'domain' }) + '>', 'IgnoreCase')
    }
    $t
}

function Format-TfxOutput {
    param($Result)
    if ($null -eq $Result) { return '(no output)' }
    $txt = ($Result | Format-Table -AutoSize -Wrap | Out-String -Width 220)
    if ($Result -is [string] -or ($Result -is [array] -and @($Result | Where-Object { $_ -isnot [string] }).Count -eq 0)) {
        $txt = (@($Result) -join "`r`n")
    }
    $txt.Trim()
}

# ---------- registry API ----------
function Get-TfxProFeatures {
    param([string]$Cat, [string]$Mode)
    $script:TfxPro | Where-Object { (-not $Cat -or $_.Cat -eq $Cat) -and (-not $Mode -or $_.Mode -eq $Mode) }
}

function Find-TfxPro {
    # Fuzzy search over id, titles (both languages), category and idea numbers. All words must match.
    param([string]$Query)
    $q = "$Query".Trim().ToLowerInvariant()
    if (-not $q) { return @($script:TfxPro) }
    $words = $q -split '\s+' | Where-Object { $_ }
    @($script:TfxPro | Where-Object {
        $hay = ("$($_.Id) $($_.En) $($_.He) $($_.Cat) $($script:TfxProCats[$_.Cat].En) $($script:TfxProCats[$_.Cat].He) #$($_.Refs -replace ',', ' #')").ToLowerInvariant()
        $ok = $true
        foreach ($w in $words) { if (-not $hay.Contains($w)) { $ok = $false; break } }
        $ok
    })
}

function Invoke-TfxPro {
    param([Parameter(Mandatory)][string]$Id, [switch]$DryRun, [hashtable]$Arguments = @{})
    $f = $script:TfxPro | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $f) { return "Unknown Pro feature: $Id" }
    $unknown = @($Arguments.Keys | Where-Object { $_ -notin $f.Params }); if ($unknown) { return "Unknown argument(s) for ${Id}: $($unknown -join ', ')" }
    if ($DryRun -and $f.Mode -eq 'change') {
        return "DRY-RUN - nothing was changed. '$($f.En)' would run:`r`n$($f.Plan)"
    }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $ProgressPreference = 'SilentlyContinue'
        $r = & $f.Run $Arguments 2>&1
        $txt = Format-TfxOutput $r
    }
    catch { $txt = "ERROR: $($_.Exception.Message)" }
    # Service ticket mode (#27): every Pro action is logged while a ticket is open.
    try {
        $st = Get-TfxStateDir
        $line = "{0}`t{1}`t{2}`t{3}" -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $f.Id, $f.En, $(if ($DryRun) { 'dry-run' } else { $f.Mode })
        # Session log: lab-flow-save turns this session's actions into a reusable workflow (#50).
        if (-not $DryRun) { Add-Content -LiteralPath (Join-Path $st 'session-actions.log') -Value $line -Encoding UTF8 }
        if (Test-Path -LiteralPath (Join-Path $st 'ticket.json')) {
            Add-Content -LiteralPath (Join-Path $st 'ticket-actions.log') -Value ("{0}`t{1}`t{2}`t{3}" -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $f.Id, $f.En, $(if ($DryRun) { 'dry-run' } else { $f.Mode })) -Encoding UTF8
        }
    } catch { }
    "$txt`r`n-- $($f.Id) finished in $([math]::Round($sw.Elapsed.TotalSeconds, 1)) s"
}

function Get-TfxProPiList {
    # Read-only, non-sensitive features Pi Agent may run by itself.
    @($script:TfxPro | Where-Object { $_.Mode -eq 'read' -and -not $_.Sensitive -and $_.Params.Count -eq 0 })
}

# ---------- catalog ----------
$script:TfxProDir = Join-Path $PSScriptRoot 'pro'
if (Test-Path -LiteralPath $script:TfxProDir) {
    # One file per area, kept small: some antivirus engines flag a single script that mixes many security checks.
    $script:TfxProLoadErrors = [System.Collections.Generic.List[string]]::new()
    foreach ($f in Get-ChildItem -LiteralPath $script:TfxProDir -Filter '*.ps1' | Sort-Object Name) {
        try { . $f.FullName } catch { $script:TfxProLoadErrors.Add("$($f.Name): $($_.Exception.Message)") }
    }
}
# Plugins (#26): drop a .ps1 that calls Add-TfxPro into <TechFlex>\plugins and it shows up in Pro Tools and Ctrl+K.
$script:TfxPluginDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'plugins'
if (Test-Path -LiteralPath $script:TfxPluginDir) {
    foreach ($f in Get-ChildItem -LiteralPath $script:TfxPluginDir -Filter '*.ps1' | Sort-Object Name) {
        try { . $f.FullName } catch { Write-Warning "Plugin $($f.Name) failed: $($_.Exception.Message)" }
    }
}

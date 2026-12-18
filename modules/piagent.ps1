# piagent.ps1
# "Pi Agent" page: chat with an AI model from inside TechFlex.
#  - OpenRouter with an API key / token (default model: latest DeepSeek Flash)
#  - Claude Code, Codex and Gemini CLI, offered only when installed AND logged in
#  - "Open in terminal" starts the full interactive agent (pi for OpenRouter, or the CLI itself)

$script:PiAgentDefaultModel = '~deepseek/deepseek-flash-latest'

function Get-PiAgentConfigPath {
    $dir = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force -ErrorAction SilentlyContinue | Out-Null }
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
    [System.IO.File]::WriteAllText((Get-PiAgentConfigPath), ($obj | ConvertTo-Json), [System.Text.UTF8Encoding]::new($false))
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

function Get-PiAgentSystemPrompt {
    param([string]$Lang = 'en')
    $os = try { (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Caption } catch { 'Windows' }
    $p = "You are Pi, the AI assistant inside TechFlex Toolkit, a toolkit for IT technicians. Computer: $env:COMPUTERNAME, OS: $os. " +
    'Give practical, step-by-step answers for Windows repair, networking, hardware, software and deployment. ' +
    'When a command helps, give it in a code block (PowerShell or CMD) and say whether it needs administrator rights. Warn before anything destructive.'
    if ($Lang -eq 'he') { $p += ' Answer in Hebrew unless the user writes in another language.' }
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
            $a = '-p --output-format text'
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
    }
    $old = $env:OPENROUTER_API_KEY
    try {
        if ($Provider -eq 'openrouter' -and $ApiKey) { $env:OPENROUTER_API_KEY = $ApiKey.Trim() }
        Start-Process -FilePath 'powershell.exe' -WorkingDirectory $work -ArgumentList @('-NoExit', '-ExecutionPolicy', 'Bypass', '-Command', $cmd) | Out-Null
    }
    finally { $env:OPENROUTER_API_KEY = $old }
}

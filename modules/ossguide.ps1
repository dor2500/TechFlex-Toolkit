# ossguide.ps1
# Open Source Guide: common open-source programs with a plain explanation, first steps and guide links.
# The data lives in ossguide.json (UTF-8 without BOM). docs\OPEN_SOURCE.md is built from it by docs\build-open-source-guide.ps1.
#
# GuideHe  = a guide written in Hebrew (empty when no good one was found).  NoteHe = what to expect from it.
# Download = set when the program is not in winget, so the card opens the official download page instead of installing.

function Get-TfxOssGuideCategories {
    return @(
        [PSCustomObject]@{ Id = 'daily'; En = 'Everyday'; He = 'יומיום'; Color = '#38BDF8' },
        [PSCustomObject]@{ Id = 'office'; En = 'Office & documents'; He = 'משרד ומסמכים'; Color = '#60A5FA' },
        [PSCustomObject]@{ Id = 'media'; En = 'Video & audio'; He = 'וידאו ושמע'; Color = '#FB923C' },
        [PSCustomObject]@{ Id = 'design'; En = 'Images & design'; He = 'תמונות ועיצוב'; Color = '#E879F9' },
        [PSCustomObject]@{ Id = 'security'; En = 'Security & privacy'; He = 'אבטחה ופרטיות'; Color = '#F87171' },
        [PSCustomObject]@{ Id = 'files'; En = 'Files & backup'; He = 'קבצים וגיבוי'; Color = '#34D399' },
        [PSCustomObject]@{ Id = 'system'; En = 'System & USB'; He = 'מערכת ודיסק און קי'; Color = '#FBBF24' },
        [PSCustomObject]@{ Id = 'net'; En = 'Network & remote'; He = 'רשת ושליטה מרחוק'; Color = '#2DD4BF' },
        [PSCustomObject]@{ Id = 'dev'; En = 'Development & AI'; He = 'פיתוח ובינה מלאכותית'; Color = '#A78BFA' }
    )
}

function Get-TfxOssGuide {
    # Read once per session.
    if ($script:TfxOssGuide) { return $script:TfxOssGuide }
    $file = Join-Path $PSScriptRoot 'ossguide.json'
    $script:TfxOssGuide = @([System.IO.File]::ReadAllText($file, [System.Text.Encoding]::UTF8) | ConvertFrom-Json | ForEach-Object { $_ })
    return $script:TfxOssGuide
}

function Get-TfxOssVideoUrl {
    # A YouTube search, not one fixed video: videos get deleted, a search does not.
    param([Parameter(Mandatory)][string]$Name, [string]$Lang = 'en')
    $q = if ($Lang -eq 'he') { "מדריך $Name בעברית" } else { "$Name tutorial for beginners" }
    return 'https://www.youtube.com/results?search_query=' + [uri]::EscapeDataString($q)
}

function Find-TfxOssGuide {
    param([string]$Query, [string]$Category = 'all')
    $names = @{}
    foreach ($c in (Get-TfxOssGuideCategories)) { $names[$c.Id] = "$($c.En) $($c.He)" }
    $q = "$Query".ToLowerInvariant() -replace '[\s\-]', ''
    return @(Get-TfxOssGuide | Where-Object {
        ($Category -eq 'all' -or $_.Cat -eq $Category) -and
        (-not $q -or ("$($_.Name) $($_.Id) $($names[$_.Cat]) $($_.He) $($_.En)".ToLowerInvariant() -replace '[\s\-]', '').Contains($q))
    })
}

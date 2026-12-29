# build-open-source-guide.ps1
# Writes docs\OPEN_SOURCE.md (Hebrew) from modules\ossguide.json. Run it after every change to the JSON.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'modules\ossguide.ps1')

$apps = @(Get-TfxOssGuide)
$heb = @($apps | Where-Object { $_.GuideHe }).Count
$sb = [System.Text.StringBuilder]::new()
$add = { param([string]$Line = '') [void]$sb.Append($Line).Append("`n") }

& $add '<div dir="rtl">'
& $add
& $add '# 📖 תוכנות קוד פתוח נפוצות: הסברים ומדריכים'
& $add
& $add "$($apps.Count) תוכנות חינמיות שהקוד שלהן פתוח לכולם. לכל אחת יש הסבר קצר, שלושה צעדים ראשונים וקישורים."
& $add
& $add 'אותה רשימה נמצאת בתוך TechFlex Toolkit, בעמוד **קוד פתוח ומדריכים**, עם חיפוש והתקנה בלחיצה.'
& $add
& $add "**על המדריכים:** ל-$heb תוכנות יש קישור לדף בעברית, ולידו כתוב מה יש בו. לשאר לא נמצא דף טוב בעברית, ולכן הקישור הוא לתיעוד הרשמי באנגלית. ""סרטונים בעברית"" פותח חיפוש ב-YouTube."
& $add
& $add '## תוכן עניינים'
& $add
foreach ($c in (Get-TfxOssGuideCategories)) {
    $names = @($apps | Where-Object Cat -eq $c.Id | ForEach-Object { $_.Name }) -join ', '
    & $add "- [$($c.He)](#oss-$($c.Id)): $names"
}
foreach ($c in (Get-TfxOssGuideCategories)) {
    & $add
    & $add '---'
    & $add
    & $add "<a id=""oss-$($c.Id)""></a>"
    & $add "## $($c.He)"
    foreach ($a in @($apps | Where-Object Cat -eq $c.Id)) {
        & $add
        & $add "### $($a.Name)"
        & $add
        & $add $a.He
        & $add
        $n = 1
        foreach ($step in $a.StepsHe) { & $add "$n. $step"; $n++ }
        & $add
        $links = @("[האתר הרשמי]($($a.Site))", "[מדריך רשמי (אנגלית)]($($a.Guide))")
        if ($a.GuideHe) { $links += "[דף בעברית]($($a.GuideHe))" }
        $links += "[סרטונים בעברית]($(Get-TfxOssVideoUrl -Name $a.Name -Lang 'he'))"
        & $add ($links -join ' · ')
        if ($a.GuideHe -and $a.NoteHe) { & $add; & $add "על הדף בעברית: $($a.NoteHe)" }
        & $add
        $install = if ($a.Download) { "הורדה: [$($a.Name)]($($a.Download)) (לא נמצאת ב-winget)" } else { "התקנה: ``winget install -e --id $($a.Id)``" }
        & $add "$install · רישיון: $($a.License)"
    }
}
& $add
& $add '</div>'

$out = Join-Path $PSScriptRoot 'OPEN_SOURCE.md'
[System.IO.File]::WriteAllText($out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
Write-Host "Wrote $out ($($apps.Count) programs)"

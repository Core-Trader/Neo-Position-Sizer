# Neo Position Sizer by CoreTrader: tests for the upstream update tools.
# Run: pwsh tools/tests/NeoUpstream.Tests.ps1   (prints NEO_UPSTREAM_TESTS passed=N failed=M, exit 1 on failure)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$tools = Split-Path -Parent $here
$repo = Split-Path -Parent $tools
Import-Module (Join-Path $tools 'NeoUpstream.psm1') -Force

$script:passed = 0; $script:failed = 0
function Check([bool]$condition, [string]$name) {
    if ($condition) { $script:passed++; Write-Output "PASS $name" }
    else { $script:failed++; Write-Output "FAIL $name" }
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
function New-TestDir { $d = Join-Path ([IO.Path]::GetTempPath()) ("neo-upstream-test-" + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $d | Out-Null; $d }
function Put([string]$dir, [string]$rel, [string]$text) {
    $p = Join-Path $dir $rel; New-Item -ItemType Directory -Force (Split-Path -Parent $p) | Out-Null
    [IO.File]::WriteAllText($p, $text, $utf8)
}
function Get([string]$dir, [string]$rel) { [IO.File]::ReadAllText((Join-Path $dir $rel), $utf8) }
function Lines([string[]]$l) { ($l -join "`r`n") + "`r`n" }
function Result($results, [string]$rel) { $results | Where-Object { $_.Path -eq $rel } | Select-Object -First 1 }

$base = Lines @('one','two','three','four','five','six','seven','eight','nine','ten')

# --- Merge-NeoUpstreamFolder ---
$old = New-TestDir; $new = New-TestDir; $neo = New-TestDir
# A file Neo never changed: takes upstream's new version.
Put $old 'Plain.mqh' $base; Put $neo 'Plain.mqh' $base; Put $new 'Plain.mqh' ($base -replace 'two','TWO')
# A file Neo changed at the top, upstream at the bottom: both kept.
Put $old 'Hooked.mqh' $base
Put $neo 'Hooked.mqh' ($base -replace 'one',"one`r`nNEO HOOK")
Put $new 'Hooked.mqh' ($base -replace 'ten','TEN')
# A file both changed on the same line: conflict.
Put $old 'Clash.mqh' $base; Put $neo 'Clash.mqh' ($base -replace 'five','neo five'); Put $new 'Clash.mqh' ($base -replace 'five','upstream five')
# Upstream's main file maps to Neo's renamed main file.
Put $old 'Position Sizer.mq5' $base; Put $neo 'NeoPositionSizer.mq5' ($base -replace 'three','neo three'); Put $new 'Position Sizer.mq5' ($base -replace 'nine','NINE')
# A new upstream file, in a subfolder.
Put $new 'Translations\Greek.mqh' (Lines @('greek'))
# A file upstream removed that Neo never changed: removed.
Put $old 'Gone.mqh' $base; Put $neo 'Gone.mqh' $base
# A file upstream removed that Neo changed: kept, reported.
Put $old 'GoneHooked.mqh' $base; Put $neo 'GoneHooked.mqh' ($base -replace 'one','neo one')
# A binary file upstream changed and Neo never changed: replaced.
[IO.File]::WriteAllBytes((Join-Path $old 'Icon.ico'), [byte[]](0,1,2)); [IO.File]::WriteAllBytes((Join-Path $neo 'Icon.ico'), [byte[]](0,1,2)); [IO.File]::WriteAllBytes((Join-Path $new 'Icon.ico'), [byte[]](0,9,9))
# A file upstream did not change but Neo did: left alone.
Put $old 'Defines.mqh' $base; Put $new 'Defines.mqh' $base; Put $neo 'Defines.mqh' ($base -replace 'four','neo four')

$results = Merge-NeoUpstreamFolder -OldUpstream $old -NewUpstream $new -NeoDir $neo -RenameMap @{ 'Position Sizer.mq5' = 'NeoPositionSizer.mq5' }

Check ((Result $results 'Plain.mqh').Action -eq 'Updated' -and (Get $neo 'Plain.mqh') -eq ($base -replace 'two','TWO')) 'file Neo never changed takes the new upstream version'
$hooked = Get $neo 'Hooked.mqh'
Check ((Result $results 'Hooked.mqh').Action -eq 'Merged' -and $hooked.Contains('NEO HOOK') -and $hooked.Contains('TEN') -and -not $hooked.Contains('ten')) 'Neo hook and upstream change are both kept'
Check ((Result $results 'Clash.mqh').Action -eq 'Conflict' -and (Get $neo 'Clash.mqh').Contains('<<<<<<<')) 'same-line change is a conflict with markers'
$main = Get $neo 'NeoPositionSizer.mq5'
Check ((Result $results 'NeoPositionSizer.mq5').Action -eq 'Merged' -and $main.Contains('neo three') -and $main.Contains('NINE')) 'upstream Position Sizer.mq5 merges into NeoPositionSizer.mq5'
Check (-not (Test-Path (Join-Path $neo 'Position Sizer.mq5'))) 'no stray Position Sizer.mq5 in the Neo folder'
Check ((Result $results 'Translations\Greek.mqh').Action -eq 'Added' -and (Test-Path (Join-Path $neo 'Translations\Greek.mqh'))) 'new upstream file is added'
Check ((Result $results 'Gone.mqh').Action -eq 'Removed' -and -not (Test-Path (Join-Path $neo 'Gone.mqh'))) 'file removed upstream and unchanged by Neo is removed'
Check ((Result $results 'GoneHooked.mqh').Action -eq 'Conflict' -and (Test-Path (Join-Path $neo 'GoneHooked.mqh'))) 'file removed upstream but changed by Neo is kept and reported'
Check ((Result $results 'Icon.ico').Action -eq 'Updated' -and [IO.File]::ReadAllBytes((Join-Path $neo 'Icon.ico'))[1] -eq 9) 'binary file Neo never changed is replaced'
Check ((Result $results 'Defines.mqh').Action -eq 'Unchanged' -and (Get $neo 'Defines.mqh').Contains('neo four')) 'Neo change survives when upstream did not change the file'
Check (-not (Get $neo 'Hooked.mqh').Contains("`n`n`n")) 'merge keeps line structure'

# --- Pins: lines Neo owns, such as upstream's VERSION define ---
$old = New-TestDir; $new = New-TestDir; $neo = New-TestDir
$up = Lines @('#property copyright "x"','#define VERSION "3.17"','#property version VERSION','body')
Put $old 'Position Sizer.mq5' $up
Put $new 'Position Sizer.mq5' ($up -replace '3\.17','3.18' -replace 'body','new body')
Put $neo 'NeoPositionSizer.mq5' (Lines @('#property copyright "x"','#define VERSION "1.10" // Neo','#define NEO_VERSION_NAME "1.1"','#property version VERSION','body'))
$pins = @(@{ File = 'NeoPositionSizer.mq5'; Pattern = '^#define VERSION ' })
$results = Merge-NeoUpstreamFolder -OldUpstream $old -NewUpstream $new -NeoDir $neo -RenameMap @{ 'Position Sizer.mq5' = 'NeoPositionSizer.mq5' } -Pins $pins
$main = Get $neo 'NeoPositionSizer.mq5'
Check ((Result $results 'NeoPositionSizer.mq5').Action -eq 'Merged') 'upstream VERSION bump does not conflict with a pinned line'
Check ($main.Contains('#define VERSION "1.10" // Neo') -and -not $main.Contains('3.18') -and $main.Contains('new body')) 'pinned line keeps Neo''s text, rest of the upgrade applies'
Check ((Get $old 'Position Sizer.mq5').Contains('"3.17"')) 'pins do not change the upstream folders on disk'

# --- Line endings: a Neo file saved with LF still merges with CRLF upstream files ---
$old = New-TestDir; $new = New-TestDir; $neo = New-TestDir
Put $old 'Hooked.mqh' $base; Put $new 'Hooked.mqh' ($base -replace 'ten','TEN')
Put $neo 'Hooked.mqh' (($base -replace 'one',"one`r`nNEO HOOK") -replace "`r`n","`n")
Put $old 'Plain.mqh' $base; Put $new 'Plain.mqh' ($base -replace 'two','TWO'); Put $neo 'Plain.mqh' ($base -replace "`r`n","`n")
$results = Merge-NeoUpstreamFolder -OldUpstream $old -NewUpstream $new -NeoDir $neo
$hooked = Get $neo 'Hooked.mqh'
Check ((Result $results 'Hooked.mqh').Action -eq 'Merged' -and $hooked.Contains("NEO HOOK`n") -and $hooked.Contains('TEN') -and -not $hooked.Contains("`r")) 'LF Neo file merges with CRLF upstream and stays LF'
Check ((Result $results 'Plain.mqh').Action -eq 'Updated' -and (Get $neo 'Plain.mqh') -eq (($base -replace 'two','TWO') -replace "`r`n","`n")) 'line endings alone do not count as a Neo change'

# --- Get-UpstreamVersionFromSource ---
Check ((Get-UpstreamVersionFromSource -Text (Lines @('#define VERSION "3.18a"'))) -eq '3.18a') 'reads upstream VERSION from Position Sizer.mq5'

# --- Update-NeoUpstreamVersion ---
$d = New-TestDir
Put $d 'NeoPositionSizer.mq5' (Lines @(
    '//|          EarnForex Position Sizer 3.17                           |',
    '#define UPSTREAM_POSITION_SIZER_VERSION "3.17" // note',
    '#property description "Neo Position Sizer 1.1 by CoreTrader, based on EarnForex Position Sizer 3.17.\r\n"'))
Put $d 'NOTICE' (Lines @('(https://github.com/EarnForex/PositionSizer), version 3.17, which is'))
Put $d 'README.md' (Lines @('The current release, **Neo 1.1**, is based on Position Sizer **3.17** for MT5.','Everything in Position Sizer 3.17 works.','the upstream 3.17 source','## Neo 1.0 (based on Position Sizer 3.17)'))
$changed = Update-NeoUpstreamVersion -Old '3.17' -New '3.18a' -Files @((Join-Path $d 'NeoPositionSizer.mq5'), (Join-Path $d 'NOTICE'), (Join-Path $d 'README.md'))
$mq5 = Get $d 'NeoPositionSizer.mq5'
Check ($mq5.Contains('UPSTREAM_POSITION_SIZER_VERSION "3.18a"') -and $mq5.Contains('EarnForex Position Sizer 3.18a.\r\n"')) 'version define and description are updated'
$header = ($mq5 -split "`r`n")[0]
Check ($header -eq '//|          EarnForex Position Sizer 3.18a                          |') 'boxed header line keeps its width'
Check ((Get $d 'NOTICE').Contains('version 3.18a, which')) 'NOTICE version is updated'
$readme = Get $d 'README.md'
Check ($readme.Contains('Position Sizer **3.18a**') -and $readme.Contains('Position Sizer 3.18a works') -and $readme.Contains('upstream 3.18a source')) 'README versions are updated'
Check ($readme.Contains('## Neo 1.0 (based on Position Sizer 3.17)')) 'release history headings are not rewritten'
Check ($changed.Count -eq 3) 'reports the files it changed'

# --- Test-NeoHooks ---
$d = New-TestDir
Put $d 'NeoPositionSizer.mq5' (Lines @('int OnInit()','{','    NeoTelegramInit();','    if (x) { y(); }','    return 0;','}','void OnTimer()','{','    PollPositionSizerTelegramIfDue();','}'))
Put $d 'Other.mqh' (Lines @('// fine', '// ======= not a marker'))
$manifest = @{ Hooks = @(
    @{ File = 'NeoPositionSizer.mq5'; Text = 'NeoTelegramInit();'; Function = 'OnInit'; Name = 'Telegram setup in OnInit' },
    @{ File = 'NeoPositionSizer.mq5'; Text = 'PollPositionSizerTelegramIfDue();'; Function = 'OnTimer'; Name = 'Telegram poll in OnTimer' }
) }
$problems = Test-NeoHooks -NeoDir $d -Manifest $manifest
Check ($problems.Count -eq 0) 'all hooks present passes'
Put $d 'NeoPositionSizer.mq5' (Lines @('int OnInit()','{','    return 0;','}','void OnTimer()','{','    NeoTelegramInit();','    PollPositionSizerTelegramIfDue();','}'))
$problems = Test-NeoHooks -NeoDir $d -Manifest $manifest
Check ($problems.Count -eq 1 -and $problems[0] -match 'Telegram setup in OnInit') 'hook moved to the wrong function is reported'
Put $d 'NeoPositionSizer.mq5' (Lines @('int OnInit()','{','<<<<<<< Neo','    NeoTelegramInit();','=======','>>>>>>> upstream new','}','void OnTimer()','{','    PollPositionSizerTelegramIfDue();','}'))
$problems = Test-NeoHooks -NeoDir $d -Manifest $manifest
Check (@($problems | Where-Object { $_ -match 'conflict marker' }).Count -ge 1) 'leftover conflict markers are reported'
$problems = Test-NeoHooks -NeoDir $d -Manifest @{ Hooks = @(@{ File = 'Missing.mqh'; Text = 'x'; Name = 'missing file hook' }) }
Check (@($problems | Where-Object { $_ -match 'missing file hook' }).Count -eq 1) 'hook in a missing file is reported'
Put $d 'Defines.mqh' (Lines @('#resource "Images\\CheckBoxOn.bmp"'))
$problems = Test-NeoHooks -NeoDir $d -Manifest @{ Hooks = @(); Absent = @(@{ File = 'Defines.mqh'; Name = 'upstream image paths'; Text = '#resource "Images\\' }) }
Check (@($problems | Where-Object { $_ -match 'upstream image paths' }).Count -eq 1) 'upstream text that must be gone is reported'

# --- The real Neo folder passes the real manifest ---
$realManifest = Import-PowerShellDataFile (Join-Path $tools 'neo-hooks.psd1')
$problems = Test-NeoHooks -NeoDir (Join-Path $repo 'MQL5\Experts\NeoPositionSizer') -Manifest $realManifest
foreach ($p in $problems) { Write-Output "  $p" }
Check ($problems.Count -eq 0) 'the Neo folder has every hook in neo-hooks.psd1'
Check ($realManifest.Hooks.Count -ge 10) 'the manifest lists the Neo hooks'

# --- Real upstream history: take Neo back to 3.16d, then forward to 3.17, and compare ---
$haveTags = $true
foreach ($t in '3.16d','3.17') { git -C $repo rev-parse -q --verify "refs/tags/$t" *> $null; if ($LASTEXITCODE -ne 0) { $haveTags = $false } }
if ($haveTags) {
    $u316 = Export-UpstreamFolder -Repo $repo -Rev '3.16d'
    $u317 = Export-UpstreamFolder -Repo $repo -Rev '3.17'
    $neoNow = Join-Path $repo 'MQL5\Experts\NeoPositionSizer'
    $neoOld = New-TestDir; Copy-Item -Recurse -Force (Join-Path $neoNow '*') $neoOld
    $back = Merge-NeoUpstreamFolder -OldUpstream $u317 -NewUpstream $u316 -NeoDir $neoOld -RenameMap $realManifest.RenameMap -Pins $realManifest.Pins
    $backConflicts = @($back | Where-Object { $_.Action -eq 'Conflict' })
    foreach ($c in $backConflicts) { Write-Output "  back conflict: $($c.Path) $($c.Note)" }
    Check ($backConflicts.Count -eq 0) 'Neo hooks apply to upstream 3.16d without conflicts'
    $forward = Merge-NeoUpstreamFolder -OldUpstream $u316 -NewUpstream $u317 -NeoDir $neoOld -RenameMap $realManifest.RenameMap -Pins $realManifest.Pins
    $fwdConflicts = @($forward | Where-Object { $_.Action -eq 'Conflict' })
    foreach ($c in $fwdConflicts) { Write-Output "  forward conflict: $($c.Path) $($c.Note)" }
    Check ($fwdConflicts.Count -eq 0) 'upgrading that Neo from 3.16d to 3.17 has no conflicts'
    $diff = @(Get-ChildItem -Recurse -File $neoNow | Where-Object {
        $rel = $_.FullName.Substring($neoNow.Length + 1)
        $other = Join-Path $neoOld $rel
        -not (Test-Path $other) -or ([IO.File]::ReadAllBytes($_.FullName) -join ',') -ne ([IO.File]::ReadAllBytes($other) -join ',')
    })
    foreach ($f in $diff) { Write-Output "  differs: $($f.Name)" }
    Check ($diff.Count -eq 0) 'the round trip gives back today''s Neo folder exactly'
    Check ((Test-NeoHooks -NeoDir $neoOld -Manifest $realManifest).Count -eq 0) 'hooks are all present after the round trip'
} else {
    Write-Output "SKIP real upstream round trip (fetch the upstream tags 3.16d and 3.17 to run it)"
}

# --- Update-Upstream.ps1 end to end, in a scratch clone, against a made-up upstream release 9.99 ---
if ($haveTags) {
    $clone = New-TestDir
    git clone -q --no-hardlinks $repo $clone 2>&1 | Out-Null
    git -C $clone config user.name CoreTrader; git -C $clone config user.email 333476105+Core-Trader@users.noreply.github.com
    $ident = @('-c', 'user.name=CoreTrader', '-c', 'user.email=333476105+Core-Trader@users.noreply.github.com')
    git -C $clone fetch -q $repo 'refs/tags/3.17:refs/tags/3.17' 2>&1 | Out-Null
    git -C $clone switch -q -c test-current (git -C $repo rev-parse HEAD) 2>&1 | Out-Null
    # Bring the working tools into the clone, as committed files, so the script under test is today's.
    Copy-Item -Recurse -Force (Join-Path $repo 'tools\*') (Join-Path $clone 'tools')
    git -C $clone add -A tools; git -C $clone @ident commit -q -m 'tools under test' 2>&1 | Out-Null
    # Upstream 9.99: VERSION bump, a new line in the class near Neo's block, a new file.
    $lastUpstream = (git -C $repo log -1 --format=%H HEAD -- 'MQL5/Experts/Position Sizer')
    git -C $clone switch -q -c fake-upstream $lastUpstream 2>&1 | Out-Null
    $up = Join-Path $clone 'MQL5\Experts\Position Sizer'
    $mq5 = [IO.File]::ReadAllText((Join-Path $up 'Position Sizer.mq5')) -replace '#define VERSION "3.17"', '#define VERSION "9.99"'
    $mq5 = $mq5 -replace '(?m)^(#include "TesterSupport.mqh")', "`$1`r`n#include `"NewUpstreamFeature.mqh`""
    [IO.File]::WriteAllText((Join-Path $up 'Position Sizer.mq5'), $mq5, $utf8)
    $mqh = [IO.File]::ReadAllText((Join-Path $up 'Position Sizer.mqh')) -replace '(?m)^(\s*virtual void\s+EmulateMinMaxClick\(\);)', "`$1`r`n    void             NewUpstreamMethod();"
    [IO.File]::WriteAllText((Join-Path $up 'Position Sizer.mqh'), $mqh, $utf8)
    Put $up 'NewUpstreamFeature.mqh' (Lines @('// new upstream file'))
    git -C $clone add -A; git -C $clone @ident commit -q -m 'upstream 9.99' 2>&1 | Out-Null
    git -C $clone tag 9.99
    git -C $clone switch -q test-current 2>&1 | Out-Null

    $out = & pwsh -NoProfile -File (Join-Path $clone 'tools\Update-Upstream.ps1') -Tag 9.99 -NoFetch -DryRun 2>&1 | Out-String
    Check ($LASTEXITCODE -eq 0 -and $out -match 'Dry run' -and (git -C $clone status --porcelain).Count -eq 0) 'dry run reports and changes nothing'

    $out = & pwsh -NoProfile -File (Join-Path $clone 'tools\Update-Upstream.ps1') -Tag 9.99 -NoFetch 2>&1 | Out-String
    Write-Output ($out.Trim() -split "`n" | ForEach-Object { "  | $_" })
    Check ($LASTEXITCODE -eq 0) 'update to 9.99 finishes without conflicts'
    $neoDir = Join-Path $clone 'MQL5\Experts\NeoPositionSizer'
    $main = [IO.File]::ReadAllText((Join-Path $neoDir 'NeoPositionSizer.mq5'))
    Check ($main.Contains('#include "NewUpstreamFeature.mqh"') -and $main.Contains('#include "NeoSignals.mqh"')) 'upstream include and Neo include are both there'
    Check ($main.Contains('#define UPSTREAM_POSITION_SIZER_VERSION "9.99"') -and $main -match '#define VERSION "1\.\d+"' -and -not $main.Contains('#define VERSION "9.99"')) 'Neo keeps its own VERSION and names upstream 9.99'
    Check ([IO.File]::ReadAllText((Join-Path $neoDir 'Position Sizer.mqh')).Contains('NewUpstreamMethod();')) 'upstream class change is applied'
    Check (Test-Path (Join-Path $neoDir 'NewUpstreamFeature.mqh')) 'new upstream file is copied into the Neo folder'
    git -C $clone diff --quiet test-current HEAD -- 'MQL5/Experts/NeoPositionSizer/Translations'
    Check ($LASTEXITCODE -eq 0) 'files upstream did not change are left exactly as they were'
    Check ([IO.File]::ReadAllText((Join-Path $clone 'NOTICE')).Contains('version 9.99')) 'NOTICE names upstream 9.99'
    Check ((git -C $clone rev-parse --abbrev-ref HEAD) -eq 'upstream-9.99' -and (git -C $clone status --porcelain).Count -eq 0) 'work is committed on branch upstream-9.99'
    Check ((git -C $clone log -1 --format=%P).Split(' ').Count -eq 2) 'the commit is a merge of upstream 9.99'

    $out = & pwsh -NoProfile -File (Join-Path $clone 'tools\Update-Upstream.ps1') -Tag 9.99 -NoFetch 2>&1 | Out-String
    Check ($LASTEXITCODE -eq 0 -and $out -match 'already') 'running it again says Neo is already on 9.99'
    Remove-Item -Recurse -Force $clone -ErrorAction SilentlyContinue
}

Write-Output "NEO_UPSTREAM_TESTS passed=$($script:passed) failed=$($script:failed)"
if ($script:failed -gt 0) { exit 1 }

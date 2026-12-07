<#
.SYNOPSIS
Neo Position Sizer by CoreTrader: moves Neo onto a new EarnForex Position Sizer release.

.DESCRIPTION
1. Merges the upstream release into a new branch, upstream-<tag> (this updates MQL4/ and
   MQL5/Experts/Position Sizer/, which Neo never edits).
2. Applies what upstream changed between the old and the new release to Neo's folder,
   MQL5/Experts/NeoPositionSizer, with a three-way merge per file, so Neo's hooks stay in place.
   Upstream's VERSION line stays Neo's (tools/neo-hooks.psd1, Pins).
3. Updates the upstream version Neo names (credit lines, UPSTREAM_POSITION_SIZER_VERSION, NOTICE, README).
4. Checks every Neo hook (tools/neo-hooks.psd1) and that no conflict marker is left.
5. Commits the merge only if all of that is clean. Otherwise it stops with the list of files to fix.

Nothing is pushed. Run with -DryRun first to see what would happen without changing anything.

.EXAMPLE
pwsh tools/Update-Upstream.ps1 -DryRun
pwsh tools/Update-Upstream.ps1 -Tag 3.18
#>
param(
    [string]$Tag = '',        # Upstream release tag, such as 3.18. Default: EarnForex's latest release.
    [switch]$DryRun,          # Report what would change; change nothing.
    [switch]$NoFetch,         # Use the tags already in this repository (no network).
    [string]$UpstreamUrl = 'https://github.com/EarnForex/PositionSizer.git'
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

$repo = (& git -C $PSScriptRoot rev-parse --show-toplevel).Trim()
Set-Location $repo
Import-Module (Join-Path $repo 'tools/NeoUpstream.psm1') -Force
$manifest = Import-PowerShellDataFile (Join-Path $repo 'tools/neo-hooks.psd1')
$neoDir = Join-Path $repo 'MQL5/Experts/NeoPositionSizer'
$upstreamFolder = 'MQL5/Experts/Position Sizer'
$upstreamPaths = @('MQL4/', "$upstreamFolder/")

function Invoke-Git { & git @args; if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed" } }
function Write-Step([string]$Text) { Write-Output "== $Text" }

# Which release Neo is on now, and which one to move to.
$neoMain = [IO.File]::ReadAllText((Join-Path $neoDir 'NeoPositionSizer.mq5'))
$current = [regex]::Match($neoMain, '#define UPSTREAM_POSITION_SIZER_VERSION "([^"]+)"').Groups[1].Value
if (-not $current) { throw 'UPSTREAM_POSITION_SIZER_VERSION not found in NeoPositionSizer.mq5.' }

if (-not $NoFetch) {
    Write-Step "Fetching upstream tags from $UpstreamUrl"
    Invoke-Git fetch --quiet --no-tags $UpstreamUrl '+refs/tags/*:refs/tags/*'
}
if (-not $Tag) {
    try { $Tag = (& gh release view --repo EarnForex/PositionSizer --json tagName --jq .tagName 2>$null) } catch { $Tag = '' }
    if (-not $Tag) { throw 'Could not read the latest upstream release; pass -Tag (for example -Tag 3.18).' }
    $Tag = $Tag.Trim()
}
& git rev-parse -q --verify "refs/tags/$Tag^{commit}" *> $null
if ($LASTEXITCODE -ne 0) { throw "Tag $Tag is not in this repository. Run without -NoFetch, or check the tag name." }
$newVersion = Get-UpstreamVersionFromSource -Text ((& git show "refs/tags/${Tag}:$upstreamFolder/Position Sizer.mq5") -join "`n")
if ($newVersion -eq $current) { Write-Output "Neo is already on upstream Position Sizer $current. Nothing to do."; exit 0 }
Write-Output "Neo is on upstream Position Sizer $current; moving to $newVersion (tag $Tag)."

# The old upstream folder is the one this branch already has; it must be the release Neo names.
$oldUpstream = Export-UpstreamFolder -Repo $repo -Rev 'HEAD'
$oldVersion = Get-UpstreamVersionFromSource -Text ([IO.File]::ReadAllText((Join-Path $oldUpstream 'Position Sizer.mq5')))
if ($oldVersion -ne $current) {
    throw "The upstream folder on this branch is $oldVersion, but Neo names $current. Fix that first, so the merge has the right base."
}
$newUpstream = Export-UpstreamFolder -Repo $repo -Rev "refs/tags/$Tag"

if ($DryRun) {
    Write-Step 'Dry run: merging into a scratch copy of the Neo folder'
    $scratch = Join-Path ([IO.Path]::GetTempPath()) ('neo-dryrun-' + [guid]::NewGuid().ToString('N'))
    Copy-Item -Recurse $neoDir $scratch
    $results = Merge-NeoUpstreamFolder -OldUpstream $oldUpstream -NewUpstream $newUpstream -NeoDir $scratch -RenameMap $manifest.RenameMap -Pins $manifest.Pins
    $results | Where-Object Action -ne 'Unchanged' | Format-Table Path, Action, Note -AutoSize | Out-String -Width 200 | Write-Output
    $problems = Test-NeoHooks -NeoDir $scratch -Manifest $manifest
    $conflicts = @($results | Where-Object Action -eq 'Conflict')
    Remove-Item -Recurse -Force $scratch
    if ($conflicts.Count -eq 0 -and $problems.Count -eq 0) { Write-Output 'Dry run: the update would apply cleanly. Run again without -DryRun to do it.'; exit 0 }
    Write-Output "Dry run: $($conflicts.Count) file(s) would need a hand merge."
    $problems | ForEach-Object { Write-Output "  $_" }
    exit 1
}

if (@(& git status --porcelain).Count -gt 0) { throw 'The working tree has uncommitted changes. Commit or set them aside first.' }
$branch = "upstream-$Tag"
Write-Step "Creating branch $branch"
Invoke-Git switch --quiet -c $branch

Write-Step "Merging upstream $Tag (MQL4/ and $upstreamFolder/)"
& git merge --no-ff --no-commit --quiet "refs/tags/$Tag" 2>&1 | Out-Null
$kept = @()
foreach ($path in @(& git diff --name-only --diff-filter=U)) {
    if ($upstreamPaths | Where-Object { $path.StartsWith($_) }) {
        throw "Upstream folder file $path has a merge conflict. Neo must not edit upstream folders; check what changed it."
    }
    # A file Neo owns at the top of the repository, such as README.md: Neo's copy stays.
    Invoke-Git checkout --ours -- $path
    Invoke-Git add -- $path
    $kept += $path
}

Write-Step 'Applying the upstream changes to the Neo folder'
$results = Merge-NeoUpstreamFolder -OldUpstream $oldUpstream -NewUpstream $newUpstream -NeoDir $neoDir -RenameMap $manifest.RenameMap -Pins $manifest.Pins
$results | Where-Object Action -ne 'Unchanged' | Format-Table Path, Action, Note -AutoSize | Out-String -Width 200 | Write-Output

Write-Step "Naming upstream $newVersion in Neo's credit lines, NOTICE and README"
$versionFiles = @($manifest.VersionFiles | ForEach-Object { Join-Path $repo $_ })
$changed = Update-NeoUpstreamVersion -Old $current -New $newVersion -Files $versionFiles
$changed | ForEach-Object { Write-Output "  $([IO.Path]::GetRelativePath($repo, $_))" }

Write-Step 'Checking the Neo hooks'
$problems = Test-NeoHooks -NeoDir $neoDir -Manifest $manifest
$conflicts = @($results | Where-Object Action -eq 'Conflict')
Invoke-Git add -A -- 'MQL5/Experts/NeoPositionSizer' 'NOTICE' 'README.md'

if ($kept.Count -gt 0) {
    Write-Output 'Kept Neo''s copy of these files, which upstream also changed. Check whether anything there should be taken over:'
    $kept | ForEach-Object { Write-Output "  $_   (see: git diff $oldVersion $Tag -- `"$_`")" }
}
if ($conflicts.Count -gt 0 -or $problems.Count -gt 0) {
    Write-Output ''
    Write-Output 'STOPPED: the update needs a hand merge. Nothing is committed; the merge is in progress on this branch.'
    $conflicts | ForEach-Object { Write-Output "  conflict: $($_.Path) - $($_.Note)" }
    $problems | ForEach-Object { Write-Output "  $_" }
    Write-Output 'Fix each file (look for <<<<<<< markers), run "pwsh tools/Test-NeoHooks.ps1", then "git add -A" and "git commit".'
    Write-Output ("To give up instead: git merge --abort; git switch -; git branch -D $branch")
    exit 1
}

Invoke-Git commit --quiet -m "Merge upstream Position Sizer $newVersion" -m "Neo's hooks re-applied by tools/Update-Upstream.ps1; every hook in tools/neo-hooks.psd1 is in place."
Write-Output ''
Write-Output "Done: branch $branch has Neo on upstream Position Sizer $newVersion. Nothing was pushed."
Write-Output 'Next:'
Write-Output '  1. Compile NeoPositionSizer.mq5, NeoSelfTest.mq5 and both test scripts: 0 errors, 0 warnings.'
Write-Output '  2. Run PositionSizerSignalTests and PositionSizerDashboardSignalTests on a chart: failed=0.'
Write-Output '  3. Run NeoSelfTest in the Strategy Tester: NEO_SELF_TEST ... failed=0.'
Write-Output '  4. Demo test: paste a signal, send one through Telegram, try risk 0.5, Trade and Reset.'
Write-Output '  5. Add a CHANGELOG entry, push the branch and open a pull request.'
exit 0

# Neo Position Sizer by CoreTrader: re-applies Neo's changes to a new upstream Position Sizer release.
#
# Neo's folder (MQL5/Experts/NeoPositionSizer) is upstream's MQL5/Experts/Position Sizer plus Neo's own
# files and a few hooks. Each upstream file is updated with a three-way merge: what upstream changed
# between the old and the new release is applied to Neo's copy, so Neo's hooks stay where they are.
# A change that cannot be merged is left with conflict markers and reported; nothing is guessed.

$script:Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:BinaryExtensions = @('.bmp', '.ico', '.png', '.jpg', '.gif', '.ex5', '.ex4', '.dll')

function Get-RelativeFiles([string]$Dir) {
    if (-not (Test-Path $Dir)) { return @() }
    $full = (Resolve-Path $Dir).Path.TrimEnd('\', '/')
    @(Get-ChildItem -LiteralPath $full -Recurse -File | ForEach-Object { $_.FullName.Substring($full.Length + 1) })
}

function Test-SameBytes([string]$A, [string]$B) {
    if (-not (Test-Path -LiteralPath $A) -or -not (Test-Path -LiteralPath $B)) { return $false }
    $x = [IO.File]::ReadAllBytes($A); $y = [IO.File]::ReadAllBytes($B)
    if ($x.Length -ne $y.Length) { return $false }
    return [Linq.Enumerable]::SequenceEqual($x, $y)
}

function Test-BinaryFile([string]$Path) {
    if ($script:BinaryExtensions -contains [IO.Path]::GetExtension($Path).ToLowerInvariant()) { return $true }
    $bytes = [IO.File]::ReadAllBytes($Path)
    $n = [Math]::Min($bytes.Length, 8000)
    for ($i = 0; $i -lt $n; $i++) { if ($bytes[$i] -eq 0) { return $true } }
    return $false
}

# Text with its BOM (if any) kept apart, so a rewrite gives back the same bytes around the change.
function Read-TextFile([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $bom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $start = $(if ($bom) { 3 } else { 0 })
    [pscustomobject]@{ Bom = $bom; Text = $script:Utf8.GetString($bytes, $start, $bytes.Length - $start) }
}

function Write-TextFile([string]$Path, $File) {
    $body = $script:Utf8.GetBytes($File.Text)
    if ($File.Bom) { $body = [byte[]](0xEF, 0xBB, 0xBF) + $body }
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllBytes($Path, $body)
}

# Splits text into lines that keep their own line endings, so joining them gives back the text exactly.
function Split-LinesKeepEndings([string]$Text) {
    [regex]::Split($Text, '(?<=\n)') | Where-Object { $_ -ne '' }
}

function Get-LineBody([string]$Line) { $Line.TrimEnd("`r", "`n") }
function Get-LineEnding([string]$Line) { $Line.Substring((Get-LineBody $Line).Length) }

# Copies an upstream file for merging into a Neo file: line endings follow the Neo file (an editor or a
# checkout may have saved it with LF or CRLF), and each pinned line is replaced by Neo's own line, so
# upstream's change to a line Neo owns (such as the VERSION define) is not merged into Neo.
function New-UpstreamCopy([string]$Source, [string]$NeoFile, $FilePins, [string]$TempDir) {
    $copy = Join-Path $TempDir ([guid]::NewGuid().ToString('N'))
    $src = Read-TextFile $Source
    $neoText = (Read-TextFile $NeoFile).Text
    $ending = $(if ($neoText.Contains("`r`n") -or -not $neoText.Contains("`n")) { "`r`n" } else { "`n" })
    $src.Text = ($src.Text -replace "`r`n", "`n") -replace "`n", $ending
    $neoLines = Split-LinesKeepEndings $neoText
    $lines = @(Split-LinesKeepEndings $src.Text)
    foreach ($pin in $FilePins) {
        $neoLine = $neoLines | Where-Object { (Get-LineBody $_) -match $pin.Pattern } | Select-Object -First 1
        if ($null -eq $neoLine) { continue }
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ((Get-LineBody $lines[$i]) -match $pin.Pattern) { $lines[$i] = (Get-LineBody $neoLine) + (Get-LineEnding $lines[$i]); break }
        }
    }
    Write-TextFile $copy ([pscustomobject]@{ Bom = $src.Bom; Text = ($lines -join '') })
    return $copy
}

function New-MergeResult([string]$Path, [string]$Action, [string]$Note = '') {
    [pscustomobject]@{ Path = $Path; Action = $Action; Note = $Note }
}

<#
.SYNOPSIS
Updates the Neo folder from one upstream release folder to another.
.OUTPUTS
One result per file: Action is Updated (Neo never changed it; upstream's new file copied), Merged
(upstream's change applied around Neo's change), Added, Removed, Unchanged or Conflict (left for a
person; text files get conflict markers).
#>
function Merge-NeoUpstreamFolder {
    param(
        [Parameter(Mandatory)][string]$OldUpstream,
        [Parameter(Mandatory)][string]$NewUpstream,
        [Parameter(Mandatory)][string]$NeoDir,
        [hashtable]$RenameMap = @{},
        [object[]]$Pins = @()
    )
    $temp = Join-Path ([IO.Path]::GetTempPath()) ("neo-merge-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $temp | Out-Null
    $results = New-Object System.Collections.Generic.List[object]
    try {
        $oldFiles = @(Get-RelativeFiles $OldUpstream)
        $newFiles = @(Get-RelativeFiles $NewUpstream)
        $all = @($oldFiles + $newFiles | Sort-Object -Unique)
        foreach ($rel in $all) {
            $neoRel = $(if ($RenameMap.ContainsKey($rel)) { $RenameMap[$rel] } else { $rel })
            $old = Join-Path $OldUpstream $rel; $new = Join-Path $NewUpstream $rel; $neo = Join-Path $NeoDir $neoRel
            $inOld = $oldFiles -contains $rel; $inNew = $newFiles -contains $rel; $inNeo = Test-Path -LiteralPath $neo

            if ($inNew -and -not $inOld) {
                if (-not $inNeo) {
                    New-Item -ItemType Directory -Force (Split-Path -Parent $neo) | Out-Null
                    Copy-Item -LiteralPath $new -Destination $neo
                    $results.Add((New-MergeResult $neoRel 'Added')); continue
                }
                if (Test-SameBytes $neo $new) { $results.Add((New-MergeResult $neoRel 'Unchanged')); continue }
                $results.Add((New-MergeResult $neoRel 'Conflict' 'new upstream file has the same name as a different Neo file')); continue
            }
            if ($inOld -and -not $inNew) {
                if (-not $inNeo) { $results.Add((New-MergeResult $neoRel 'Unchanged')); continue }
                $oldCompare = $(if (Test-BinaryFile $old) { $old } else { New-UpstreamCopy $old $neo @() $temp })
                if (Test-SameBytes $neo $oldCompare) {
                    Remove-Item -LiteralPath $neo
                    $results.Add((New-MergeResult $neoRel 'Removed')); continue
                }
                $results.Add((New-MergeResult $neoRel 'Conflict' 'upstream removed this file, but Neo changed it; kept')); continue
            }

            # In both releases.
            if (-not $inNeo) {
                if (Test-SameBytes $old $new) { $results.Add((New-MergeResult $neoRel 'Unchanged')); continue }
                $results.Add((New-MergeResult $neoRel 'Conflict' 'upstream changed this file, but Neo does not have it')); continue
            }
            if (Test-BinaryFile $new) {
                if ((Test-SameBytes $old $new) -or (Test-SameBytes $neo $new)) { $results.Add((New-MergeResult $neoRel 'Unchanged')); continue }
                if (Test-SameBytes $neo $old) {
                    Copy-Item -LiteralPath $new -Destination $neo -Force
                    $results.Add((New-MergeResult $neoRel 'Updated')); continue
                }
                $results.Add((New-MergeResult $neoRel 'Conflict' 'binary file changed by both Neo and upstream')); continue
            }

            $filePins = @($Pins | Where-Object { $_.File -eq $neoRel })
            $base = New-UpstreamCopy $old $neo $filePins $temp
            $other = New-UpstreamCopy $new $neo $filePins $temp
            if (Test-SameBytes $base $other) { $results.Add((New-MergeResult $neoRel 'Unchanged')); continue }
            if (Test-SameBytes $neo $base) {
                Copy-Item -LiteralPath $other -Destination $neo -Force
                $results.Add((New-MergeResult $neoRel 'Updated')); continue
            }
            if (Test-SameBytes $neo $other) { $results.Add((New-MergeResult $neoRel 'Unchanged')); continue }

            & git merge-file -L 'Neo' -L 'upstream old' -L 'upstream new' $neo $base $other 2>&1 | Out-Null
            $code = $LASTEXITCODE
            if ($code -eq 0) { $results.Add((New-MergeResult $neoRel 'Merged')) }
            elseif ($code -gt 0) { $results.Add((New-MergeResult $neoRel 'Conflict' "$code conflicting change(s), marked in the file")) }
            else { throw "git merge-file failed on $neoRel (exit $code)" }
        }
    }
    finally { Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue }
    return $results.ToArray()
}

function Get-UpstreamVersionFromSource([Parameter(Mandatory)][string]$Text) {
    $m = [regex]::Match($Text, '(?m)^#define VERSION "([^"]+)"')
    if (-not $m.Success) { throw 'No #define VERSION line found in upstream Position Sizer.mq5.' }
    return $m.Groups[1].Value
}

<#
.SYNOPSIS
Replaces the upstream version Neo names (credit lines, UPSTREAM_POSITION_SIZER_VERSION, NOTICE, README).
Release-history headings (lines starting with "#") are left as they are. Returns the files changed.
#>
function Update-NeoUpstreamVersion {
    param([Parameter(Mandatory)][string]$Old, [Parameter(Mandatory)][string]$New, [Parameter(Mandatory)][string[]]$Files)
    $pattern = '(Position Sizer \*\*|Position Sizer |UPSTREAM_POSITION_SIZER_VERSION "|version |upstream )' + [regex]::Escape($Old) + '(?![0-9A-Za-z])'
    $changed = @()
    foreach ($path in $Files) {
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $file = Read-TextFile $path
        $lines = @(Split-LinesKeepEndings $file.Text)
        $any = $false
        for ($i = 0; $i -lt $lines.Count; $i++) {
            $body = Get-LineBody $lines[$i]
            if ($body.StartsWith('#') -and -not $body.StartsWith('#define') -and -not $body.StartsWith('#property')) { continue }
            $updated = [regex]::Replace($body, $pattern, { param($m) $m.Groups[1].Value + $New })
            if ($updated -eq $body) { continue }
            # Boxed header lines such as "//|   ...   |" keep their width.
            if ($body -match '^//\|.*\|$' -and $updated.Length -ne $body.Length) {
                $inner = $updated.Substring(0, $updated.Length - 1)
                $diff = $updated.Length - $body.Length
                if ($diff -gt 0 -and $inner.EndsWith(' ' * ($diff + 1))) { $inner = $inner.Substring(0, $inner.Length - $diff) }
                elseif ($diff -lt 0) { $inner = $inner + (' ' * (-$diff)) }
                $updated = $inner + '|'
            }
            $lines[$i] = $updated + (Get-LineEnding $lines[$i]); $any = $true
        }
        if ($any) { $file.Text = ($lines -join ''); Write-TextFile $path $file; $changed += $path }
    }
    return , $changed
}

# The text of a function's body (from its opening brace to the matching closing brace), or $null.
function Get-FunctionBody([string]$Text, [string]$Name) {
    $m = [regex]::Match($Text, '(?m)^[ \t]*[\w<>]+[ \t]+(?:\w+::)?' + [regex]::Escape($Name) + '[ \t]*\([^;{]*\)[ \t]*(?://[^\n]*)?\r?\n?[ \t]*\{')
    if (-not $m.Success) { return $null }
    $start = $m.Index + $m.Length - 1
    $depth = 0; $inString = $false; $inLineComment = $false; $inBlockComment = $false
    for ($i = $start; $i -lt $Text.Length; $i++) {
        $c = $Text[$i]; $next = $(if ($i + 1 -lt $Text.Length) { $Text[$i + 1] } else { [char]0 })
        if ($inLineComment) { if ($c -eq "`n") { $inLineComment = $false }; continue }
        if ($inBlockComment) { if ($c -eq '*' -and $next -eq '/') { $inBlockComment = $false; $i++ }; continue }
        if ($inString) { if ($c -eq '\') { $i++ } elseif ($c -eq '"') { $inString = $false }; continue }
        if ($c -eq '/' -and $next -eq '/') { $inLineComment = $true; $i++; continue }
        if ($c -eq '/' -and $next -eq '*') { $inBlockComment = $true; $i++; continue }
        if ($c -eq '"') { $inString = $true; continue }
        if ($c -eq '{') { $depth++ }
        elseif ($c -eq '}') { $depth--; if ($depth -eq 0) { return $Text.Substring($start, $i - $start + 1) } }
    }
    return $null
}

<#
.SYNOPSIS
Checks that every Neo hook is in place and that no merge conflict markers are left.
Returns a list of problems; an empty list means the Neo folder is complete.
#>
function Test-NeoHooks {
    param([Parameter(Mandatory)][string]$NeoDir, [Parameter(Mandatory)][hashtable]$Manifest)
    $problems = New-Object System.Collections.Generic.List[string]
    Get-ChildItem -LiteralPath $NeoDir -Recurse -File -Include *.mq5, *.mqh | ForEach-Object {
        $n = 0
        foreach ($line in [IO.File]::ReadLines($_.FullName)) {
            $n++
            if ($line -match '^(<{7} |>{7} |\|{7} |={7}$)') { $problems.Add("conflict marker in $($_.Name) line ${n}: $line") }
        }
    }
    foreach ($hook in $Manifest.Hooks) {
        $path = Join-Path $NeoDir $hook.File
        if (-not (Test-Path -LiteralPath $path)) { $problems.Add("$($hook.Name): $($hook.File) not found"); continue }
        $text = (Read-TextFile $path).Text
        $where = $text; $scope = ''
        if ($hook.Function) {
            $where = Get-FunctionBody $text $hook.Function
            $scope = " inside $($hook.Function)()"
            if ($null -eq $where) { $problems.Add("$($hook.Name): function $($hook.Function)() not found in $($hook.File)"); continue }
        }
        if (-not $where.Contains($hook.Text)) { $problems.Add("$($hook.Name): '$($hook.Text)' not found in $($hook.File)$scope") }
    }
    foreach ($rule in @($Manifest.Absent)) {
        if ($null -eq $rule) { continue }
        $path = Join-Path $NeoDir $rule.File
        if ((Test-Path -LiteralPath $path) -and (Read-TextFile $path).Text.Contains($rule.Text)) {
            $problems.Add("$($rule.Name): '$($rule.Text)' must not be in $($rule.File)")
        }
    }
    return , $problems.ToArray()
}

# Extracts upstream's MQL5/Experts/Position Sizer folder at a commit or tag into a temporary folder.
function Export-UpstreamFolder {
    param([Parameter(Mandatory)][string]$Repo, [Parameter(Mandatory)][string]$Rev,
          [string]$Folder = 'MQL5/Experts/Position Sizer')
    $dir = Join-Path ([IO.Path]::GetTempPath()) ("neo-upstream-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $dir | Out-Null
    $zip = Join-Path $dir 'upstream.zip'
    & git -C $Repo archive --format=zip -o $zip $Rev -- $Folder
    if ($LASTEXITCODE -ne 0) { throw "git archive failed for $Rev" }
    Expand-Archive -LiteralPath $zip -DestinationPath $dir
    Remove-Item $zip
    return (Join-Path $dir $Folder)
}

Export-ModuleMember -Function Merge-NeoUpstreamFolder, Get-UpstreamVersionFromSource, Update-NeoUpstreamVersion, Test-NeoHooks, Get-FunctionBody, Export-UpstreamFolder

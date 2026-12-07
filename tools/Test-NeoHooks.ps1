<#
.SYNOPSIS
Neo Position Sizer by CoreTrader: checks that every Neo hook in tools/neo-hooks.psd1 is in place in
MQL5/Experts/NeoPositionSizer and that no merge conflict marker is left. Exit code 1 if anything is wrong.
#>
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Import-Module (Join-Path $repo 'tools/NeoUpstream.psm1') -Force
$manifest = Import-PowerShellDataFile (Join-Path $repo 'tools/neo-hooks.psd1')
$problems = Test-NeoHooks -NeoDir (Join-Path $repo 'MQL5/Experts/NeoPositionSizer') -Manifest $manifest
if ($problems.Count -eq 0) {
    Write-Output "All $($manifest.Hooks.Count) Neo hooks are in place; no conflict markers."
    exit 0
}
Write-Output "$($problems.Count) problem(s):"
$problems | ForEach-Object { Write-Output "  $_" }
exit 1

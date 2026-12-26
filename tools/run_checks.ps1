<#
.SYNOPSIS
    Imports the project and runs every test file, in parallel.
.DESCRIPTION
    Each tests/test_*.gd runs in its own headless Godot process on its own ports.
.PARAMETER Only
    Run one test file, for example test_net.
.EXAMPLE
    pwsh tools/run_checks.ps1
.EXAMPLE
    pwsh tools/run_checks.ps1 -Only test_net
.NOTES
    Needs godot 4.8 on PATH. Exit codes: 0 success | 2 godot missing | 3 a check failed
#>
[CmdletBinding()]
param([string]$Only)

$project = Split-Path $PSScriptRoot -Parent
if (-not (Get-Command godot -ErrorAction SilentlyContinue)) { Write-Error 'godot is not on PATH'; exit 2 }

# ============ PHASE 1: IMPORT ============
# New assets can only be preloaded after their first import, so scripts using them
# fail once. Import again before calling it an error.
foreach ($try in 1..2) {
    $import = godot --headless --path $project --import 2>&1 | Out-String
    # Godot can exit 0 after a script error, so read the text as well.
    $bad = $import -match 'SCRIPT ERROR|(?m)^ERROR:'
    if (-not $bad) { break }
}
if ($bad) { $import -split "`n" | Select-String 'ERROR|^\s+at:'; exit 3 }

# ============ PHASE 2: TESTS ============
$files = Get-ChildItem "$project/tests/test_*.gd" | Where-Object BaseName -ne 'test_case' | ForEach-Object BaseName
if ($Only) { $files = $files | Where-Object { $_ -eq $Only } }
if (-not $files) { Write-Error "No test file named '$Only'"; exit 3 }
# These take long, so their tests run side by side as well.
# The third player test shares its ports with others: it runs in the last phase, alone.
$alone = 'test_net_link.test_third_player_and_leaving'
$items = $files | ForEach-Object {
    $file = $_
    if ($file -notin 'test_computer', 'test_net_link') { return $file }
    Select-String -Path "$project/tests/$file.gd" -Pattern '^func (test_\w+)' | ForEach-Object { "$file." + $_.Matches[0].Groups[1].Value }
}
$results = @($items | Where-Object { $_ -ne $alone } | ForEach-Object -ThrottleLimit 6 -Parallel {
    $text = godot --headless --path $using:project --script tests/run_tests.gd -- $_ 2>&1 | Out-String
    [pscustomobject]@{ Name = $_; Ok = $LASTEXITCODE -eq 0; Text = $text }
})
if ($items -contains $alone) {
    $text = godot --headless --path $project --script tests/run_tests.gd -- $alone 2>&1 | Out-String
    $results += [pscustomobject]@{ Name = $alone; Ok = $LASTEXITCODE -eq 0; Text = $text }
}
$results | ForEach-Object { $_.Text }
exit (($results | Where-Object { -not $_.Ok }) ? 3 : 0)

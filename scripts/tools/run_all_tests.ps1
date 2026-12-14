# Runs every Godot test script (tests/ + scripts/tests/) and prints a summary.
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\tools\run_all_tests.ps1
#   ... -Godot 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
# Exit code 0 = every file reported a pass, 1 = at least one failure/missing result.
param(
    [string]$Godot = "C:\tools\Godot\4.7.2\godot\Godot_v4.7.2-stable_win64_console.exe"
)
# Godot writes warnings to stderr; keep native stderr from becoming a
# terminating error under Windows PowerShell.
$ErrorActionPreference = "Continue"
$projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $projectRoot

$files = @()
$files += Get-ChildItem tests -Filter 'test_*.gd' | Sort-Object Name
$files += Get-ChildItem scripts/tests -Filter 'test_*.gd' | Sort-Object Name

$results = foreach ($t in $files) {
    $rel = $t.FullName.Substring($projectRoot.Length + 1) -replace '\\', '/'
    $out = & $Godot --headless --path . --script ("res://" + $rel) --quit-after 400 2>&1
    $line = ($out | Select-String -Pattern 'RESULT:|FAILURES=|TESTS PASSED|Failed:' | ForEach-Object { $_.Line }) | Select-Object -Last 1
    if (-not $line) { $line = 'NO RESULT LINE' }
    [pscustomobject]@{ File = $rel; Result = $line.Trim() }
}

$results | ForEach-Object { "{0}: {1}" -f $_.File, $_.Result }
$bad = @($results | Where-Object { $_.Result -match 'NO RESULT|RESULT: FAIL\b|FAILURES=[1-9]|Failed: [1-9]' }).Count
"TOTAL: $($results.Count) files, FAILED: $bad"
exit $(if ($bad -eq 0) { 0 } else { 1 })

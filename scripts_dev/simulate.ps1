# Headless balance simulation on Windows (GDD §22).
# Usage: $env:GODOT = "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"; .\scripts_dev\simulate.ps1 --runs 2000 --bots hasty,careful
$ErrorActionPreference = "Stop"
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
Set-Location (Join-Path $PSScriptRoot "..")
& $godot --headless --import | Out-Null
& $godot --headless -s res://scripts_dev/simulate.gd -- @args
exit $LASTEXITCODE

# Runs the full GUT suite headless on Windows.
# Usage: $env:GODOT = "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"; .\scripts_dev\run_tests.ps1
$ErrorActionPreference = "Stop"
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
Set-Location (Join-Path $PSScriptRoot "..")
& $godot --headless --import | Out-Null
& $godot --headless -s res://addons/gut/gut_cmdln.gd
exit $LASTEXITCODE

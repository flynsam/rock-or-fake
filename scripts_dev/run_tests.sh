#!/usr/bin/env bash
# Runs the full GUT suite headless. Usage: GODOT=/path/to/godot ./scripts_dev/run_tests.sh
set -euo pipefail
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless -s res://addons/gut/gut_cmdln.gd

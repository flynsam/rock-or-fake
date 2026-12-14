#!/usr/bin/env bash
# Headless balance simulation (GDD §22). Usage:
#   GODOT=/path/to/godot ./scripts_dev/simulate.sh --runs 2000 --bots hasty,careful
#   GODOT=/path/to/godot ./scripts_dev/simulate.sh --campaign 6 --players 300 --bots hasty
set -euo pipefail
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless -s res://scripts_dev/simulate.gd -- "$@"

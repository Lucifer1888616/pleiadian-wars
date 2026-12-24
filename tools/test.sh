#!/usr/bin/env bash
# Runs the rule tests, then a dedicated server with two clients.
# Usage: GODOT=/path/to/godot tools/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
saves="user://test-server-$$"
"$GODOT" --headless --path . --import >/dev/null 2>&1
"$GODOT" --headless --path . -s res://tests/test_sim.gd
"$GODOT" --headless --path . -- --server --port=7799 --save-dir="$saves" &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
sleep 4
timeout 120 "$GODOT" --headless --path . -s res://tests/net_bots.gd

#!/usr/bin/env bash
# Runs the rule tests, a short fuzz of the rules, then a server with two clients.
# Usage: GODOT=/path/to/godot tools/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
saves="user://test-server-$$"
"$GODOT" --headless --path . --import >/dev/null 2>&1
"$GODOT" --headless --path . -s res://tests/test_sim.gd
# Script errors do not change Godot's exit code, so they are looked for.
fuzz_log="$(mktemp)"
"$GODOT" --headless --path . -s res://tools/fuzz.gd -- 1 300 2>&1 | tee "$fuzz_log"
if grep -q "SCRIPT ERROR" "$fuzz_log"; then echo "fuzz: script errors"; exit 1; fi
rm -f "$fuzz_log"
server_log="$(mktemp)"
"$GODOT" --headless --path . -- --server --port=7799 --save-dir="$saves" >"$server_log" 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
sleep 4
timeout 120 "$GODOT" --headless --path . -s res://tests/net_bots.gd
if grep -q "SCRIPT ERROR" "$server_log"; then echo "server: script errors"; grep -A3 "SCRIPT ERROR" "$server_log"; exit 1; fi

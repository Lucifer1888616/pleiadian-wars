#!/usr/bin/env bash
# Runs the rule tests, a short fuzz of the rules, a playthrough of every quest,
# then a server with two clients.
# Usage: GODOT=/path/to/godot tools/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
# Nothing is drawn on top of anything else.
python3 tools/placement.py --list
saves="user://test-server-$$"
"$GODOT" --headless --path . --import >/dev/null 2>&1
# Every script must compile: the rule tests never load the drawing code.
compile_log="$(mktemp)"
"$GODOT" --headless --path . -s res://tools/compile.gd >"$compile_log" 2>&1 || true
if grep -q "SCRIPT ERROR\|Parse Error" "$compile_log"; then echo "compile: script errors"; cat "$compile_log"; exit 1; fi
rm -f "$compile_log"
test_log="$(mktemp)"
"$GODOT" --headless --path . -s res://tests/test_sim.gd 2>&1 | tee "$test_log"
# A script error abandons a test without failing it.
if grep -q "SCRIPT ERROR" "$test_log"; then echo "tests: script errors"; exit 1; fi
rm -f "$test_log"
# Script errors do not change Godot's exit code, so they are looked for.
fuzz_log="$(mktemp)"
"$GODOT" --headless --path . -s res://tools/fuzz.gd -- 1 300 2>&1 | tee "$fuzz_log"
if grep -q "SCRIPT ERROR" "$fuzz_log"; then echo "fuzz: script errors"; exit 1; fi
rm -f "$fuzz_log"
# Every quest can be finished by following the gold marker.
voyage_log="$(mktemp)"
"$GODOT" --headless --path . -s res://tools/voyage.gd 2>&1 | tee "$voyage_log"
if grep -q "SCRIPT ERROR" "$voyage_log"; then echo "voyage: script errors"; exit 1; fi
rm -f "$voyage_log"
server_log="$(mktemp)"
"$GODOT" --headless --path . -- --server --port=7799 --save-dir="$saves" >"$server_log" 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
sleep 4
timeout 120 "$GODOT" --headless --path . -s res://tests/net_bots.gd
if grep -q "SCRIPT ERROR" "$server_log"; then echo "server: script errors"; grep -A3 "SCRIPT ERROR" "$server_log"; exit 1; fi

#!/usr/bin/env bash
# Checks an exported Linux build, not the source: its title screen starts, and
# as a server it carries all the game's content and serves real clients.
# Usage: GODOT=/path/to/godot tools/check_build.sh build/linux/pleiadian-wars.x86_64
set -euo pipefail
build="$(readlink -f "$1")"
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
log="$(mktemp)"
away="$(mktemp -d)"

# Run from elsewhere, so nothing can be read from the source tree by accident.
(cd "$away" && timeout 60 "$build" --headless --quit-after 120) >"$log" 2>&1
if grep -qE "SCRIPT ERROR|^ERROR" "$log"; then echo "build: the title screen reports errors"; cat "$log"; exit 1; fi

"$GODOT" --headless --path . --import >/dev/null 2>&1
(cd "$away" && exec "$build" --headless -- --server --port=7799 --save-dir="user://test-build-$$") >"$log" 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
sleep 4
timeout 120 "$GODOT" --headless --path . -s res://tests/net_bots.gd
# The test attacks the server on purpose, so only script errors count here.
if grep -q "SCRIPT ERROR" "$log"; then echo "build: the server reports errors"; cat "$log"; exit 1; fi
echo "build: ok"

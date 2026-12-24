#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Usage: GODOT=/path/to/godot tools/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
"$GODOT" --headless --path . --import >/dev/null 2>&1
for t in test_game test_flow; do
	timeout 600 "$GODOT" --headless --path . -s "res://tests/$t.gd" 2>&1 | tee "$log"
	# Godot can print script errors and still exit 0.
	if grep -q "SCRIPT ERROR" "$log"; then exit 1; fi
done

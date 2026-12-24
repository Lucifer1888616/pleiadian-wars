#!/usr/bin/env bash
# Starts a dedicated server.  Usage: tools/run_server.sh [port]
cd "$(dirname "$0")/.."
exec "${GODOT:-godot}" --headless --path . -- --server --port="${1:-7777}"

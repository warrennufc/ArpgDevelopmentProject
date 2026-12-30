#!/usr/bin/env bash
# Imports the project headless and fails on any error Godot reports while doing so.
# Usage: GODOT=/path/to/godot tools/ci/import_project.sh
# run_tests.sh calls it. CI calls it as a step of its own, to save the import before the tests.
set -uo pipefail

GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/../.."
LOG_DIR="${LOG_DIR:-build/logs}"
mkdir -p "$LOG_DIR"

echo "== Importing project"
"$GODOT" --headless --import 2>&1 | tee "$LOG_DIR/import.log"
status="${PIPESTATUS[0]}"
if [ "$status" -ne 0 ]; then
  echo "::error::Godot's import stopped with exit code $status"
  exit 1
fi
# Godot carries on after an import error, so scan the output as well.
if grep -E "SCRIPT ERROR|Parse Error|ERROR: Failed to load|Failed loading resource" "$LOG_DIR/import.log"; then
  echo "::error::Godot reported errors in $LOG_DIR/import.log"
  exit 1
fi

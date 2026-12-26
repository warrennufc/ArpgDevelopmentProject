#!/usr/bin/env bash
# Imports the project, runs the unit tests and a short smoke run of the main
# scene, all headless. Usage: GODOT=/path/to/godot tools/ci/run_tests.sh
set -uo pipefail

GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/../.."
LOG_DIR="${LOG_DIR:-build/logs}"
mkdir -p "$LOG_DIR"

check_log() {
  # Godot keeps running after script errors, so scan the output as well.
  if grep -E "SCRIPT ERROR|Parse Error|ERROR: Failed to load|Failed loading resource" "$1"; then
    echo "::error::Godot reported errors in $1"
    return 1
  fi
}

status=0

echo "== Security scan (docs/production/security.md)"
python3 tools/ci/security_scan.py || status=1

echo "== Checking test coverage (informational)"
tools/ci/check_test_coverage.sh

echo "== Importing project"
"$GODOT" --headless --import 2>&1 | tee "$LOG_DIR/import.log"
check_log "$LOG_DIR/import.log" || status=1

echo "== Running unit tests"
"$GODOT" --headless --script res://tests/test_runner.gd 2>&1 | tee "$LOG_DIR/tests.log"
[ "${PIPESTATUS[0]}" -eq 0 ] || status=1
check_log "$LOG_DIR/tests.log" || status=1

echo "== Checking the test runner catches script errors"
tools/ci/check_test_runner.sh || status=1

echo "== Smoke-running the main scene for 300 frames"
"$GODOT" --headless --quit-after 300 2>&1 | tee "$LOG_DIR/smoke.log"
[ "${PIPESTATUS[0]}" -eq 0 ] || status=1
check_log "$LOG_DIR/smoke.log" || status=1

exit $status

#!/usr/bin/env bash
# Imports the project, runs the unit tests and a short smoke run of the main
# scene, all headless. Usage: GODOT=/path/to/godot tools/ci/run_tests.sh
# TEST_PARTS=1 runs the unit tests in one process (default: one per core, at most 4).
# SKIP_IMPORT=1 leaves out the import, for CI, which has just run import_project.sh.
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

if [ "${SKIP_IMPORT:-0}" != 1 ]; then
  tools/ci/import_project.sh || status=1
fi

echo "== Running unit tests"
tools/ci/run_unit_tests.sh || status=1
check_log "$LOG_DIR/tests.log" || status=1

echo "== Checking the test runner catches script errors"
tools/ci/check_test_runner.sh || status=1

echo "== Smoke-running the main scene for 300 frames"
"$GODOT" --headless --quit-after 300 2>&1 | tee "$LOG_DIR/smoke.log"
[ "${PIPESTATUS[0]}" -eq 0 ] || status=1
check_log "$LOG_DIR/smoke.log" || status=1

exit $status

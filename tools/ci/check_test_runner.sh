#!/usr/bin/env bash
# Self-test for tests/test_runner.gd, run from run_tests.sh.
# 1. On tests/fixtures/runner_selftest, a test that hits a script error must be
#    reported as FAIL (even after assertions, in a helper, after an await, or in
#    a deferred call), and the run must exit non-zero.
# 2. On tests/fixtures/runner_clean, a clean run (including a push_error, which
#    is not a script error) must pass and exit 0, so a runner that always fails
#    can't pass this check either.
# Usage: GODOT=/path/to/godot tools/ci/check_test_runner.sh
set -uo pipefail

GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/../.."
LOG_DIR="${LOG_DIR:-build/logs}"
mkdir -p "$LOG_DIR"
status=0

run_fixture() { # <dir name> <log>; prints the runner's exit code
  timeout 120 "$GODOT" --headless --script res://tests/test_runner.gd \
    -- "--test-dir=res://tests/fixtures/$1" >"$2" 2>&1
  echo $?
}

expect() { # <log> <file> <PASS|FAIL> <test name>
  local file_re="${2//./\\.}"
  if ! grep -qE "^$3 +$file_re :: $4\$" "$1"; then
    echo "::error::runner self-test: expected '$3 $4' in $1"
    status=1
  fi
}

expect_line() { # <log> <exact line>
  if ! grep -qxF "$2" "$1"; then
    echo "::error::runner self-test: expected the line '$2' in $1"
    status=1
  fi
}

bad="$LOG_DIR/runner_selftest.log"
code=$(run_fixture runner_selftest "$bad")
f=test_runner_fixtures.gd
expect "$bad" $f PASS test_clean_passes
expect "$bad" $f FAIL test_error_after_an_assertion
expect "$bad" $f FAIL test_error_in_a_helper
expect "$bad" $f FAIL test_error_after_an_await
expect "$bad" $f FAIL test_error_in_a_deferred_call
expect_line "$bad" "5 tests, 1 passed, 4 failed"
if [ "$code" -ne 1 ]; then
  echo "::error::runner self-test: exit code $code on failing fixtures, expected 1"
  status=1
fi

good="$LOG_DIR/runner_selftest_clean.log"
code=$(run_fixture runner_clean "$good")
f=test_runner_clean.gd
expect "$good" $f PASS test_clean_passes
expect "$good" $f PASS test_push_error_does_not_fail
expect_line "$good" "2 tests, 2 passed, 0 failed"
if [ "$code" -ne 0 ]; then
  echo "::error::runner self-test: exit code $code on clean fixtures, expected 0"
  status=1
fi

if [ "$status" -eq 0 ]; then
  echo "Runner self-test passed: script errors fail their test and the run."
else
  grep -hE "^(PASS|FAIL)|tests," "$bad" "$good"
fi
exit $status

#!/usr/bin/env bash
# Runs the unit tests in several Godot processes side by side. Each takes the next file
# that nobody has claimed (tests/support/test_parts.gd). Then checks that together they
# ran every test file exactly once. Import the project first.
# Each process first runs files marked FREE_CLOCK, in a Godot that does not wait for the
# real clock, and then the others in one that does.
# Usage: GODOT=/path/to/godot tools/ci/run_unit_tests.sh [res://tests/dir]
# TEST_PARTS sets the number of processes (default: one per core, at most 4).
# Logs: $LOG_DIR/tests.log, and tests.part<i>.log for each part.
set -uo pipefail

GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/../.."
LOG_DIR="${LOG_DIR:-build/logs}"
mkdir -p "$LOG_DIR"
test_dir="${1:-res://tests/unit}"
log="$LOG_DIR/tests.log"
rm -f "$log" "$LOG_DIR"/tests.part*.log

parts="${TEST_PARTS:-}"
if [ -z "$parts" ]; then
  parts=$(nproc 2>/dev/null || echo 1)
  [ "$parts" -le 4 ] || parts=4
fi
case "$parts" in
  "" | *[!0-9]* | 0*) echo "::error::TEST_PARTS must be 1 or more, not '$parts'"; exit 1 ;;
esac

if [ "$parts" -eq 1 ]; then
  "$GODOT" --headless --script res://tests/test_runner.gd -- "--test-dir=$test_dir" 2>&1 | tee "$log"
  exit "${PIPESTATUS[0]}"
fi

# Frames per second for the free clock. A prime, so that against 60 or 120 ticks a second
# frames fall at every point between two ticks, and close to the 145 of a headless Godot.
FREE_FPS=149

run_part() { # runs both kinds of files; fails if either Godot does
  local clock code=0
  for clock in free real; do
    local pace=()
    [ "$clock" = real ] || pace=(--fixed-fps "$FREE_FPS")
    "$GODOT" --headless "${pace[@]}" --script res://tests/test_runner.gd \
      -- "--test-dir=$test_dir" "--claims=$claims" "--clock=$clock" || code=$?
  done
  return "$code"
}

status=0
claims=$(mktemp -d)
trap 'rm -rf "$claims"' EXIT
pids=()
for i in $(seq 1 "$parts"); do
  run_part >"$LOG_DIR/tests.part$i.log" 2>&1 &
  pids+=($!)
done
for i in $(seq 1 "$parts"); do
  code=0
  wait "${pids[$((i - 1))]}" || code=$?
  part_log="$LOG_DIR/tests.part$i.log"
  { echo "-- part $i of $parts"; cat "$part_log"; } | tee -a "$log"
  if [ "$code" -ne 0 ]; then
    echo "::error::unit tests: part $i of $parts failed (exit code $code)"
    status=1
  fi
  if [ "$(grep -cE "^[0-9]+ tests, [0-9]+ passed" "$part_log")" -ne 2 ]; then
    echo "::error::unit tests: part $i of $parts stopped before its end"
    status=1
  fi
done

want=$(find "${test_dir#res://}" -maxdepth 1 -name "test_*.gd" -printf "%f\n" | sort)
ran=$(sed -nE "s/^RAN (test_.*\.gd) [0-9.]+ s\$/\1/p" "$LOG_DIR"/tests.part*.log | sort)
if [ -z "$want" ]; then
  echo "::error::unit tests: no test files in $test_dir"
  status=1
elif [ "$want" != "$ran" ]; then
  echo "::error::unit tests: the parts did not run every test file exactly once (< missing, > extra):"
  diff <(echo "$want") <(echo "$ran")
  status=1
fi

sed -nE "s/^([0-9]+) tests, ([0-9]+) passed, ([0-9]+) failed\$/\1 \2 \3/p" "$LOG_DIR"/tests.part*.log |
  awk -v n="$parts" '{t += $1; p += $2; f += $3}
    END {printf "\nAll %d parts: %d tests, %d passed, %d failed\n", n, t, p, f}'
exit $status

#!/usr/bin/env bash
# Lists scripts in scripts/ that have no matching tests/unit/test_<name>.gd.
# Informational only: prints a GitHub warning per gap and always exits 0, so
# QA can see which systems still need tests without blocking other PRs.
set -uo pipefail
cd "$(dirname "$0")/../.."

total=0
missing=0
while IFS= read -r script; do
  total=$((total + 1))
  name="$(basename "$script" .gd)"
  if [ ! -f "tests/unit/test_${name}.gd" ]; then
    missing=$((missing + 1))
    echo "::warning file=${script}::no tests/unit/test_${name}.gd"
  fi
done < <(find scripts -name '*.gd' | sort)

echo "Test coverage: $((total - missing)) of ${total} scripts have a test file"
exit 0

#!/usr/bin/env bash
# Rebuild the loops of the two-legged Sluagh (assets/animation/sluagh_locomotion.glb and .clips.json) and check them.
#
#   PYTHON=/path/to/python-with-bpy tools/animation/build_sluagh.sh [body.glb] [out.glb]
#
# The same steps as build_locomotion.sh, from sluagh_jobs.json and without the hero's idle and breath.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
body="${1:-${BODY:-$repo/docs/art/blender/export/emberfall_castaway.glb}}"
out="${2:-$repo/assets/animation/sluagh_locomotion.glb}"
python="${PYTHON:-python3}"
if [ -z "${STYLE100:-}" ] || [ -z "${UAL2:-}" ]; then
  eval "$("$here/fetch_sources.sh" "${MOCAP:-/tmp/mocap}")"
fi
"$python" "$here/locomotion.py" --body "$body" --jobs "$here/sluagh_jobs.json" --out "$out"
"$python" "$here/check_locomotion.py" "$out"

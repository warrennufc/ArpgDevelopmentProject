#!/usr/bin/env bash
# Rebuild the hero locomotion library (assets/animation/hero_locomotion.glb and .clips.json) in one go.
#
#   tools/animation/build_locomotion.sh [body.glb] [out.glb]
#
# body.glb defaults to $BODY: Art's newest castaway (docs/art/blender/export/emberfall_castaway.glb if unset).
# PYTHON is a Python with bpy 5.3.1 (default python3). MOCAP is where the captures are kept (default /tmp/mocap).
# idle_sway is M-approved and is never rebuilt (its shoulders were corrected once, #252, its feet put on the ground once, #417, and its breathing became the clip breath once, #97): both are copied key for key from IDLE_GLB, by default the library in the repo.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
body="${1:-${BODY:-$repo/docs/art/blender/export/emberfall_castaway.glb}}"
out="${2:-$repo/assets/animation/hero_locomotion.glb}"
python="${PYTHON:-python3}"
if [ -z "${STYLE100:-}" ] || [ -z "${UAL1:-}" ]; then
  eval "$("$here/fetch_sources.sh" "${MOCAP:-/tmp/mocap}")"
fi
"$python" "$here/locomotion.py" --body "$body" --idle-glb "${IDLE_GLB:-$repo/assets/animation/hero_locomotion.glb}" \
  --out "$out"
"$python" "$here/check_locomotion.py" "$out"

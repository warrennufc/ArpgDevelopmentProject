#!/usr/bin/env bash
# Rebuild every clip of the shieldmaiden on her own skeleton (issue #249), in about a minute, and check them:
# assets/animation/shieldmaiden_{locomotion,dodges,hits}.glb, each with its .clips.json.
#
#   PYTHON=/path/to/python-with-bpy tools/animation/build_shieldmaiden.sh [body.glb] [out dir]
#
# The same captures, recipes and checks as the soldier's. shieldmaiden.json holds what her shorter legs need
# otherwise. Run it again after a change to his jobs files, his idle_sway or her body.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
body="$(realpath "${1:-$repo/docs/art/blender/export/emberfall_shieldmaiden_merged.glb}")"
out="$(realpath "${2:-$repo/assets/animation}")"
python="${PYTHON:-python3}"
if [ -z "${STYLE100:-}" ] || [ -z "${UAL1:-}" ] || [ -z "${UAL2:-}" ]; then
  eval "$("$here/fetch_sources.sh" "${MOCAP:-/tmp/mocap}")"
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tune="$here/shieldmaiden.json"

# the standing sway M approved, its breath and the arms of the Dash: fitted to her, not captured again
"$python" "$here/fit_clip.py" "$repo/assets/animation/hero_locomotion.glb" "$work/idle.glb" --body "$body" \
  --clips idle_sway,breath
"$python" "$here/fit_clip.py" "$here/sources/dash_arms.glb" "$work/base.glb" --body "$body" \
  --onto "$work/idle.glb" --clips run_jog_100style_bowready

"$python" "$here/locomotion.py" --body "$body" --idle-glb "$work/idle.glb" --tune "$tune" \
  --out "$out/shieldmaiden_locomotion.glb" >"$work/log" 2>&1 || { tail -20 "$work/log"; exit 1; }
"$python" "$here/check_locomotion.py" "$out/shieldmaiden_locomotion.glb"

"$python" -c 'import json, sys; json.dump(json.load(open(sys.argv[1]))["sources"], open(sys.argv[2], "w"))' \
  "$here/dodge_jobs.json" "$work/sources.json"
"$python" "$here/retarget.py" --body "$body" --jobs "$work/sources.json" --own-collarbones \
  --blend "$work/sources.blend" --glb "$work/sources.glb" >"$work/log" 2>&1 || { tail -20 "$work/log"; exit 1; }
"$python" "$here/key_dodges.py" --sources "$work/sources.glb" --base "$work/base.glb" --tune "$tune" \
  --out "$out/shieldmaiden_dodges.glb"

"$python" "$here/hit_reactions.py" --body "$body" --tune "$tune" --work "$work/hits" --out "$out" --name shieldmaiden_hits \
  --save-capture "$here/tests/data/shieldmaiden_hits_capture.json.gz" \
  >"$work/log" 2>&1 || { tail -20 "$work/log"; exit 1; }
tail -1 "$work/log"

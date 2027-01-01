#!/bin/bash
# Rebuilds assets/animation/hero_dodges.glb and its .clips.json (Warrior leap, Ranger dash, Mage blink; issue #92).
#
#   eval "$(tools/animation/fetch_sources.sh /tmp/mocap)"      # sets UAL1 and UAL2
#   tools/animation/build_dodges.sh <castaway body.glb> [out.glb]
#
# They start and end in the idle_sway of assets/animation/hero_locomotion.glb: run this again when that changes.
# PYTHON is a Python with bpy (only the retarget step needs it).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
body=$(realpath "$1")
out=${2:-$here/../../assets/animation/hero_dodges.glb}
: "${UAL1:?run fetch_sources.sh first}" "${UAL2:?run fetch_sources.sh first}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
python3 -c 'import json, sys; json.dump(json.load(open(sys.argv[1]))["sources"], open(sys.argv[2], "w"))' \
    "$here/dodge_jobs.json" "$work/sources.json"
"${PYTHON:-python}" "$here/retarget.py" --body "$body" --jobs "$work/sources.json" \
    --own-collarbones --blend "$work/sources.blend" --glb "$work/sources.glb" >"$work/log" 2>&1 || { tail -20 "$work/log"; exit 1; }
python3 "$here/fit_clip.py" "$here/../../assets/animation/hero_locomotion.glb" "$work/idle.glb" --body "$body" \
    --clips idle_sway
python3 "$here/fit_clip.py" "$here/sources/dash_arms.glb" "$work/base.glb" --body "$body" --onto "$work/idle.glb" \
    --clips run_jog_100style_bowready
python3 "$here/key_dodges.py" --sources "$work/sources.glb" --base "$work/base.glb" --out "$out"

#!/usr/bin/env bash
# Rebuild everything the two-legged Sluagh moves with and check it: its loops (assets/animation/sluagh_locomotion.glb),
# its strike (sluagh_attacks.glb), the .clips.json beside each, and its oar (assets/models/mobs/oar.glb).
#
#   PYTHON=/path/to/python-with-bpy tools/animation/build_sluagh.sh [body.glb] [out dir]
#
# The loops come from sluagh_jobs.json, the strike from sluagh_strike.json, and oar_grip.json says how the oar lies in
# the fists. With another body, or another "lean" in oar_grip.json, close the fingers again first: fit_oar_fist.py body.glb
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
body="${1:-${BODY:-$repo/assets/characters/sluagh.glb}}"
out="${2:-$repo/assets/animation}"
oar="$repo/assets/models/mobs/oar.glb"
[ -z "${2:-}" ] || oar="$out/oar.glb"
python="${PYTHON:-python3}"
if [ -z "${STYLE100:-}" ] || [ -z "${UAL2:-}" ] || [ ! -f "$STYLE100/Rushed/Rushed_SR.bvh" ]; then
  eval "$("$here/fetch_sources.sh" "${MOCAP:-/tmp/mocap}")"
fi
"$python" "$here/make_oar.py" "$oar"
"$python" "$here/locomotion.py" --body "$body" --jobs "$here/sluagh_jobs.json" --out "$out/sluagh_locomotion.glb"
"$python" "$here/key_oar.py" --body "$body" --out "$out/sluagh_attacks.glb"
"$python" "$here/check_locomotion.py" "$out/sluagh_locomotion.glb"
"$python" "$here/check_strike.py" "$out/sluagh_attacks.glb" "$out/sluagh_locomotion.glb"

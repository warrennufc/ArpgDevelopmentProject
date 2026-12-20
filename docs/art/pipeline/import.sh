#!/usr/bin/env bash
# One step from a raw generated model (TRELLIS.2 glb) to a checked, game-ready asset.
#   docs/art/pipeline/import.sh RAW.glb KIND NAME [extra import_asset.py flags]
#   KIND: mob | prop | gear:<Slot>   e.g. import.sh sluagh_raw.glb mob Sluagh --height 2.0
# Env: BLENDER_PY (python with the bpy module, default python3), GODOT (Godot 4.8 binary),
#      OUT (output folder, default assets/models/generated).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
raw="$1"; kind="$2"; name="$3"; shift 3
out="${OUT:-$here/../../../assets/models/generated}"
"${BLENDER_PY:-python3}" "$here/../blender/import_asset.py" "$raw" "$out" --kind "$kind" --name "$name" "$@"
glb="$out/emberfall_${kind%%:*}_$(echo "$name" | tr '[:upper:]' '[:lower:]').glb"
if [ -n "${GODOT:-}" ]; then
  "$GODOT" --headless -s "$here/../godot_check/check_one.gd" -- "$glb" "$kind" 2>&1 | grep RESULT
fi
echo "report: $out/$(echo "$name" | tr '[:upper:]' '[:lower:]')_report.json"

#!/usr/bin/env bash
# Download the open motion libraries used by hero_jobs.json, locomotion_jobs.json and sluagh_jobs.json into $1 (default /tmp/mocap).
# Licences: Quaternius UAL 1 and 2 are CC0; 100STYLE is CC BY 4.0 (credit "The 100STYLE Dataset - Ian Mason").
# Prints the environment variables retarget.py's jobs file expects.
set -euo pipefail
out="${1:-/tmp/mocap}"
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$out/ual" "$out/100style"
for z in universal_animation_librarystandard.zip universal_animation_library_2standard.zip; do
  [ -f "$out/ual/$z" ] || curl -sfL -o "$out/ual/$z" "https://opengameart.org/sites/default/files/$z"
  unzip -q -o "$out/ual/$z" -d "$out/ual/${z%.zip}"
done
python3 -I "$here/fetch_100style_zip.py" "$out/100style" >&2 \
  100STYLE/Neutral/Neutral_FR.bvh 100STYLE/Neutral/Neutral_ID.bvh 100STYLE/Neutral/Neutral_FW.bvh \
  100STYLE/Neutral/Neutral_BR.bvh 100STYLE/Neutral/Neutral_BW.bvh 100STYLE/Neutral/Neutral_SR.bvh \
  100STYLE/Heavyset/Heavyset_FR.bvh 100STYLE/Heavyset/Heavyset_FW.bvh \
  100STYLE/BentForward/BentForward_FR.bvh 100STYLE/Rushed/Rushed_SR.bvh
echo "export UAL1=\"$out/ual/universal_animation_librarystandard/Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb\""
echo "export UAL2=\"$out/ual/universal_animation_library_2standard/Universal Animation Library 2 [Standard]/Unreal-Godot/UAL2_Standard.glb\""
echo "export STYLE100=\"$out/100style/100STYLE\""

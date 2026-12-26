#!/usr/bin/env bash
# Renders the combat sound showcase to an mp4 with the game's own mixed audio.
#
#   tools/audio/render_sync.sh hero.glb castaway after [more showcase options]
#   tools/audio/render_sync.sh hero.glb castaway before --clips=walk@sand
#
# Output: $OUT/<rig>_<mode>.mp4 and .log (one line per sound with its error).
# Movie Maker mode steps the game at a fixed 60 fps and writes the bus mix, so
# the picture and sound stay in step however slow the machine is.
#
# GODOT  Godot 4.8 binary    OUT   output folder (default /tmp/render)
# SCALE  3D resolution share of the 1600x900 frame (default 0.6, 960x540, for
#        software rendering)
# SECONDS_MAX  stop after this many seconds   KEEP_AVI=1 keeps the raw movie
set -euo pipefail

if [ $# -lt 3 ]; then
  sed -n '2,16p' "$0"
  exit 1
fi
glb="$(realpath "$1")"
rig="$2"
mode="$3"
shift 3

GODOT="${GODOT:-/tmp/gd/Godot_v4.8-stable_linux.x86_64}"
OUT="${OUT:-/tmp/render}"
SCALE="${SCALE:-0.6}"
cd "$(dirname "$0")/../.."
mkdir -p "$OUT"
name="$OUT/${NAME:-${rig}_${mode}}"

limit=()
if [ -n "${SECONDS_MAX:-}" ]; then
  limit=(--quit-after "$((SECONDS_MAX * 60))")
fi

# New takes are silent until they are imported.
"$GODOT" --headless --import >/dev/null 2>&1
rm -f "$name.avi"

xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT" \
  --rendering-driver opengl3 \
  --write-movie "$name.avi" --fixed-fps 60 --disable-vsync "${limit[@]}" \
  res://scenes/dev/combat_sound_showcase.tscn -- \
  "--glb=$glb" "--rig=$rig" "--mode=$mode" "--scale=$SCALE" "$@" 2>&1 | tee "$name.log" |
  grep -E "^(tick|mode|installed|[0-9]+ marker|no )|ERROR|combat_sound_showcase:" || true

ffmpeg -y -loglevel error -i "$name.avi" \
  -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p \
  -c:a aac -b:a 256k -movflags +faststart "$name.mp4"
[ -n "${KEEP_AVI:-}" ] || rm -f "$name.avi"
echo "$name.mp4"

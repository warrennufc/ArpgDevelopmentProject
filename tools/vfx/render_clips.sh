#!/usr/bin/env bash
# Records the skill showcase with Godot's Movie Maker and encodes MP4 clips
# with sound. Needs a display (or xvfb-run) and ffmpeg.
# Usage: [FPS=60] GODOT=/path/to/godot tools/vfx/render_clips.sh OUT_DIR [warrior ranger mage status]
set -euo pipefail
GODOT="${GODOT:-godot}"
FPS="${FPS:-60}"  # 60 shows motion as smooth as the game runs; 30 halves render time
OUT="${1:-build/clips}"
shift || true
SEQS=("${@:-warrior ranger mage status}")
cd "$(dirname "$0")/../.."
mkdir -p "$OUT"
RUN=()
if [ -z "${DISPLAY:-}" ]; then RUN=(xvfb-run -a -s "-screen 0 1600x900x24"); fi
for seq in ${SEQS[@]}; do
  frames="$(mktemp -d)"
  "${RUN[@]}" "$GODOT" --rendering-method gl_compatibility --write-movie "$frames/f.png" \
    --fixed-fps "$FPS" res://scenes/dev/skill_showcase.tscn -- --sequence="$seq" --quit
  ffmpeg -loglevel error -y -framerate "$FPS" -i "$frames/f%08d.png" -i "$frames/f.wav" \
    -c:v libx264 -pix_fmt yuv420p -crf 20 -c:a aac -b:a 160k -shortest "$OUT/$seq.mp4"
  rm -rf "$frames"
  echo "wrote $OUT/$seq.mp4"
done

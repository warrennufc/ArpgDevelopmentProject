#!/usr/bin/env bash
# Films the procedural mobs with Godot's Movie Maker and cuts the review clips:
# side by side BEFORE (the same body sliding, as mobs do today) and AFTER at
# the game camera and game speed, plus slow motion close up.
#
#   GODOT=/path/to/godot tools/animation/capture_mobs.sh OUT_DIR [creature] [clip]
#
# creature: shellback_crab, each_uisce or all. clip: move, rough, fight,
# slow_gait, slow_fight, slow_interrupt (attacks cut off by a hit and by death),
# run_death or all; canter and slow_canter only by name, for each_uisce.
# Needs ffmpeg, and xvfb-run on a machine
# without a screen. Close every running copy of the editor first: the project
# window is resized through a temporary override.cfg.
set -euo pipefail

GODOT="${GODOT:-godot}"
out="$(mkdir -p "$1" && cd "$1" && pwd)"
creatures="${2:-all}"
clips="${3:-all}"
[ "$creatures" = all ] && creatures="shellback_crab each_uisce"
[ "$clips" = all ] && clips="move rough fight slow_gait slow_fight slow_interrupt run_death"
cd "$(dirname "$0")/../.."
work="$(mktemp -d)"
trap 'rm -rf "$work" override.cfg' EXIT
# Half of a 1600 x 900 screen, so the scale is the game's 50 pixels a metre.
{
  echo '[display]'
  printf 'window/size/%s=800\n' viewport_width window_width_override
  printf 'window/size/%s=900\n' viewport_height window_height_override
} > override.cfg

screen=()
[ -n "${DISPLAY:-}" ] || screen=(xvfb-run -a)

film() { # name, stage arguments...
  local name="$1"
  shift
  mkdir -p "$work/$name"
  "${screen[@]}" "$GODOT" --rendering-method gl_compatibility --fixed-fps 60 \
    --write-movie "$work/$name/f.png" res://scenes/dev/mob_motion_stage.tscn -- "$@" \
    > "$work/$name.log" 2>&1
  grep -E "SCRIPT ERROR|worst planted" "$work/$name.log" || true
}

encode=(-c:v libx264 -crf 19 -preset medium -pix_fmt yuv420p -movflags +faststart)

for creature in $creatures; do
  for clip in $clips; do
    who=(--creature="$creature" --shot="$clip")
    case "$clip" in
      slow_* | run_death)
        view=close
        [ "$creature/$clip" = each_uisce/slow_gait ] && view=side
        film slow "${who[@]}" --view="$view" --slow=0.3 --label="Slow_motion_30%,_PLACEHOLDER_body"
        ffmpeg -loglevel error -y -framerate 60 -i "$work/slow/f%08d.png" "${encode[@]}" \
          "$out/${creature}_${clip}.mp4"
        rm -rf "$work/slow"
        ;;
      *)
        film before "${who[@]}" --rigid --label="BEFORE:_body_slides,_no_leg_motion"
        film after "${who[@]}" --label="AFTER:_procedural_rig_+_keyed_moves"
        ffmpeg -loglevel error -y -framerate 60 -i "$work/before/f%08d.png" \
          -framerate 60 -i "$work/after/f%08d.png" -filter_complex \
          '[0]crop=800:600:0:150[a];[1]crop=800:600:0:150[b];[a][b]hstack=shortest=1' \
          "${encode[@]}" "$out/${creature}_${clip}_before_after.mp4"
        rm -rf "$work/before" "$work/after"
        ;;
    esac
  done
done

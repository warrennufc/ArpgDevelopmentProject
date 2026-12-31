#!/usr/bin/env bash
# Build one hero, body to finished glb: heroes/build_hero.sh OUT_DIR MPFB_DATA [hero.json]
# Without a hero file it builds the default castaway. The result is OUT_DIR/hero.glb (separate
# meshes) and OUT_DIR/hero_merged.glb (one body mesh plus Head_Hair, what the game loads).
# PY = a Python with bpy, numpy, pillow and scikit-image. EMBER_TEX=1024 gives a quick shape
# preview (about 4 minutes); leave it unset for the real 4K textures (about 15 minutes).
# Two 4K builds at once run a 15 GB machine out of memory, so builds queue on /tmp/render.lock.
set -euo pipefail
OUT=$(mkdir -p "$1" && cd "$1" && pwd)
DATA=$(cd "$2" && pwd)
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
PY=${PY:-/tmp/bl/bin/python}
if [ -n "${3:-}" ]; then
	EMBER_HERO=$(realpath "$3")
	export EMBER_HERO
else
	unset EMBER_HERO
fi
step() {
	echo "== $*"
	flock "${EMBER_LOCK:-/tmp/render.lock}" "$PY" "$HERE/$1" "${@:2}"
}
mkdir -p "$OUT/raw"
step build_body_mh.py "$OUT" "$DATA"
step game_ready.py "$OUT" body
cp "$OUT/base_body.blend" "$OUT/raw/"
step build_gear.py "$OUT/raw" castaway
step retarget_kit.py "$OUT/raw" "$OUT" castaway
step game_ready.py "$OUT" castaway
step bake_kit.py "$OUT" castaway
step cloth_bones.py "$OUT" castaway
step half_joints.py -- "$OUT/emberfall_castaway.glb" "$OUT/hero.glb"
step half_joints.py -- "$OUT/emberfall_castaway_merged.glb" "$OUT/hero_merged.glb"
step lay_tail.py "$OUT/hero_merged.glb" "$OUT/hero_merged.glb"
step finish_tail.py "$OUT/hero_merged.glb" "$OUT/hero_merged.glb"
echo "HERO BUILT $OUT/hero_merged.glb"

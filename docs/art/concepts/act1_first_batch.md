# First TRELLIS batch: the Sluagh and three Act 1 props

The first assets to go through the generated-model pipeline (`../pipeline/README.md`). Each
brief has the asset's job in the game, its look, its numbers, the prompt for the concept
image, and the import command. Run order on M's PC: concept image (local FLUX.1 schnell,
Apache 2.0, or a drawn sheet) -> TRELLIS.2 (low-VRAM fork) -> copy the glb to the cloud ->
`import.sh`.

House rules for every concept image (they make TRELLIS output clean and riggable):

- One subject, centred, whole subject in frame, plain light-grey background, flat even
  light, no cast shadow, no text, no frame.
- Front three-quarter view for props; straight front view for creatures.
- Creatures stand in a rest pose: upright, arms 30-45 degrees down from the shoulder, legs
  apart, hands open, mouth closed. Their hunch, crawl and lunge come from animation, not
  from the model, because the auto-rig needs an upright body.
- Colours from the art bible: cold grey-blue, bone, peat brown, sea-green black. Hostile
  green `#B6FF3A` only on Sluagh eyes. No orange (player, fire and beacons only), no red.
- Stylised painterly, not photoreal: big readable shapes and soft hand-painted texture.

## 1. Sluagh wretch (basic Act 1 enemy)

- **Job:** the swarm enemy of the Drowned Strand, and the first thing the player kills. It
  must read at the game camera (45 degrees down, about 12 m away) as hunched, long-armed
  and hostile, the opposite of the upright player.
- **Look:** a drowned, starved human shape gone wrong. Grey-blue skin pulled tight over
  ribs and spine, the spine ridged with bone points, arms reaching past the knees with
  long-fingered hands, a torn wet rag of a fisherman's tunic at the waist, kelp tangled
  in thin hair, and small glowing green eyes. No weapon.
- **Numbers:** 1.9 m tall in the rest pose (it reads about 1.4 m once hunched in
  animation). 20k triangles, one 2048 texture, rigged on the 56-bone skeleton.
  Dies into ash and crows (VFX), bleeds black ichor.
- **Concept prompt:** `full body concept art of a gaunt drowned ghoul, upright rest pose,
  arms angled down away from the body, legs apart, very long arms and long fingers,
  grey-blue tight skin over ribs, bony spine ridge, torn wet fisherman tunic rag at the
  waist, kelp in thin hair, small glowing acid green eyes, stylised painterly game art,
  front view, plain light grey background, flat even lighting, no shadow`
- **Import:** `import.sh sluagh.glb mob SluaghWretch --height 1.9`
- **Check after import:** report `rig.fit_cm.mean` under 3 cm; the eyes are the only
  `hostile_green` in the audit; arms deform at the shoulder in the fist test.

## 2. Round-tower ruin (environment set piece)

- **Job:** the landmark seen from the beach in the first zone, and the silhouette that
  says "Ireland" before any text does. It's a broken stump of a tall stone tower that
  the player walks around and that hides enemies behind it.
- **Look:** a ruined Irish round tower. Grey limestone in rough courses, a raised doorway
  2 m up, one small window, the top broken off at an angle about 9 m high, moss in the
  cracks, a fallen stone ring at the base.
- **Numbers:** 9 m tall, 5 m across at the base. 6k triangles, one 2048 texture,
  static, with a separate simple collision made in Godot.
- **Concept prompt:** `ruined medieval irish round tower, tall cylindrical stone tower
  with broken slanted top, rough grey limestone courses, raised arched doorway, small
  window, moss in cracks, fallen stones around the base, stylised painterly game art,
  three quarter view, plain light grey background, flat even lighting, no shadow`
- **Import:** `import.sh round_tower.glb prop RoundTowerRuin --height 9 --tris 6000`

## 3. Bog cairn (path marker and loot spot)

- **Job:** a small heap of stones that marks paths through the bog and sometimes hides
  loot. There will be many of them, so it has to be cheap.
- **Look:** a knee-to-waist-high pile of flat dark stones, peat-stained at the bottom, a
  sun-bleached sheep skull wedged near the top, a strip of faded cloth tied to a stick.
- **Numbers:** 1.1 m tall. 1.5k triangles, a 1024 texture, static.
- **Concept prompt:** `small cairn of stacked flat dark stones, peat stained base, bleached
  sheep skull wedged near the top, faded cloth strip tied to a thin stick, stylised
  painterly game prop, three quarter view, plain light grey background, flat even
  lighting, no shadow`
- **Import:** `import.sh bog_cairn.glb prop BogCairn --height 1.1 --tris 1500`

## 4. Holy-well stone (save point, safe-zone landmark)

- **Job:** the save point of Act 1. It must be recognisable from far away and work
  with the warm beacon light (the fire VFX is separate; the stone stays cold grey).
- **Look:** a low ring of fitted stones around a dark water hole, with an upright
  standing stone behind it carved with a worn spiral knot. Rags and votive ribbons are
  tied to a thorn twig in the wall. Wet dark stone sits at the rim.
- **Numbers:** 1.6 m tall (the standing stone), 2 m across. 4k triangles, one 2048
  texture, static.
- **Concept prompt:** `ancient irish holy well, low ring of fitted grey stones around dark
  water, upright standing stone behind it carved with a worn spiral knot, rags and ribbons
  tied to a small thorn twig, wet dark stone at the rim, stylised painterly game prop,
  three quarter view, plain light grey background, flat even lighting, no shadow`
- **Import:** `import.sh holy_well.glb prop HolyWellStone --height 1.6 --tris 4000`

## TRELLIS.2 settings (low-VRAM fork, RTX 3080 Ti 12 GB)

- Input: the concept image only (single view). Background removal on.
- Output: glb with a 2048 texture (1024 for the cairn). Keep the fork's mesh simplification
  at its default; `import.sh` decimates to budget, so more triangles in is fine.
- Save as `<name>.glb` and drop the files where the cloud can read them (project files
  `art/generated/raw/`). Everything after that is automatic.

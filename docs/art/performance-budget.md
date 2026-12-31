# Emberfall graphics budget (v0.1, 2026-12-18)

Question from M: how detailed can the art get without hurting performance, and
can it feel fluid like a stylised action adventure while looking rich?

## The benchmark

`godot_check/bench.gd` (Godot 4.8): the hero plus 30 or 50 enemies on the
test floor under the game camera (orthographic, 35 degrees down, 45 degrees
round), every skeleton animated each frame, 4 to 12 dynamic omni lights, 16
looping skill-impact particle bursts, directional shadows, glow, 1920x1080.
Characters are the real class kits (about 30k triangles each, 2048 atlases).

Limit of this test: the cloud machine has no GPU, so it renders in software
(Mesa llvmpipe, Compatibility renderer). Absolute FPS here means nothing; the
useful numbers are the counts and the relative costs. A real FPS number needs
one run on a Windows PC with a mid-range GPU (`bench.gd` prints it).

| Scene (1080p) | Draw calls | Triangles drawn | Relative frame cost |
|---|---|---|---|
| Floor, lights, VFX, no characters | 31 | 33k | 1.0 |
| 30 enemies + hero, merged meshes | 373 | 0.80M | 2.2 |
| 50 enemies + hero, separate gear meshes | 2,068 | 1.14M | 2.7 |
| 50 enemies + hero, merged (one mesh per character) | 599 | 1.31M | 2.7 |
| ... with 4 lights instead of 12 | 599 | 1.31M | 2.7 |
| ... without shadows | 305 | 1.12M | 2.1 |
| ... without VFX | 583 | 1.31M | 2.7 |
| ... stylised (toon) shader instead of PBR | 599 | 1.31M | 2.1 |

What it shows:
- Triangles and shadows are the main cost; extra lights and particles are
  close to free at these counts.
- Splitting gear into many meshes multiplies draw calls (2,068). Merging each
  character into one skinned mesh with two materials (`blender/merge_kit.py`)
  cuts that to 599 at no visual cost. Draw calls are what hurt a mid-range CPU
  first, so merging is the rule for the game.
- The stylised shader is about 20% cheaper than full PBR here.

## Estimate for the target PC (60 fps, 1080p)

A mid-range GPU from the last five years (GTX 1660 Super / RTX 3060 / RX 6600
class) draws several million skinned triangles per frame at 60 fps in Godot's
Forward+ renderer, and Forward+ clusters lights so 16 to 32 visible omni lights
are normal. The worst case above (1.3M triangles, 600 draw calls, 12 lights,
shadows) sits well inside that, with room to spare for the world. This is an
estimate from typical hardware throughput, not a measurement; confirm it with
one run on the target PC.

## Detail budget (proposal)

| Item | Triangles | Textures |
|---|---|---|
| Hero, dressed | up to 30k (now 29k to 32k) | 2048 body + 2048 kit atlas |
| Hero castaway (realistic body, hair cards) | 101k (no beard; hands at full finger detail; face sculpt + one smoothed face subdivision kept near full, body 24k, 21 Dec); ceiling 110k | 4096 skin albedo + 4096 skin detail normal + 4096 kit atlas (colour, normal, MR, emission) + 1024x2048 hair strands; about 113 MB of VRAM with BC7 compression and mipmaps, about 4x that if the glb is loaded at runtime uncompressed. So **import the hero through the editor with VRAM compression, never with GLTFDocument in the game** |
| Hero soldier (in the game) / shieldmaiden | 106k / 108k (crop, long tied tail; whole bare arms and shins since 27 Dec); same 110k ceiling, long hair is paid for by the shirt. One is on screen at a time | same set as the castaway |
| Common enemy | 8k to 12k | one 1024 atlas |
| Elite / champion | 15k to 20k | 2048 atlas |
| Act boss | 40k to 60k | two 2048 atlases |
| Whole screen incl. world and shadow casters | set in one place: [technical direction, section 3](../production/direction/technical.md#3-characters-skeleton-and-asset-budgets), zone alone and in a fight | VRAM under 2 GB |

- One mesh per character (merge on export), at most 3 materials (the hero uses 4: skin, eyes, kit, hair cards).
  The hero's hair is a second mesh, `Head_Hair`, so a helmet can hide it. That is one extra surface to
  draw (6 instead of 5 with the two eyes), and hiding it saves 52.5k of the hero's 101k triangles.
- Hair stop line (19 Dec, raised 20 Dec at M's request to 110k): the hero is the only character this
  close to the player, so it can carry the extra hair; 80k was the recommended point. Past that, at the fixed isometric camera the head is roughly 25 px tall at 1080p and more
  cards add overdraw (alpha cut-out layers) without visible detail. Realism from here comes from
  shading (hair shader, painterly pass), not triangles. Enemies stay at their budgets above.
- Lights: one directional with shadows, up to 16 visible omni/spot lights,
  2 to 4 of them shadowed (the hero's ember light and big fires).
- VFX: up to about 2,000 live particles; glow on. Damage-type colours per the
  art bible.
- LODs: Godot generates them on import; enemies further than half a screen
  use them automatically.

## Fluid, stylised feel

The fluid feel comes mostly from animation, not polygons: 60 fps, smooth
blends between moves, clear wind-ups, quick recoveries, and readable shapes.
That costs almost nothing. The look is a separate choice: keep the current
detailed, darker shading, or move to the stylised painterly treatment (soft
two-band cel light, cold rim light, lifted saturation; `assets/shaders/painterly.gdshader`, chosen by M on 2026-12-18).
Both fit the budget above. Side by side: `mockups/character/36_shading_pbr_vs_stylised.png`.

# Emberfall art direction (v0.2)

Status: proposal for M's review, 2026-12-18. v0.2 adds M's direction: one universal character model with gear attached, more detailed modelling, and rich glow lighting. Owner: Art & Audio. Place and people names are still settling in the Story and Characters threads, so this doc uses class and act names where it can.

![Art direction board](mockups/art_direction_board.png)

## v0.4: base character model v1, the rigging master (2026-12-18)

![Base character board](mockups/character/31_base_character_v1_board.png)

M: get the base model right first; no character customisation; one model for
rigging, and every item made later must rig easily onto it.

- **Body:** sculpt-level source (1.5M triangles, built from ~170 anatomical
  forms: muscles, five-finger hands, toes, face with lids, lips and ears),
  reduced to a 22k-triangle game mesh with a baked 2048 normal map. Separate
  eyeballs on eye bones.
- **Skeleton:** 56 bones named to Godot's humanoid profile (Root, Hips, Spine,
  Chest, UpperChest, Neck, Head, Jaw, eyes, shoulders, arms, full fingers,
  legs, toes), so animations retarget in Godot without a bone map.
- **Weights:** custom visibility-based solver (no bleeding between fingers or
  legs), max 4 influences, tested on fists, elbows and knees.
- **Items:** the rules for making gear that fits are in
  [character-rig-standard.md](character-rig-standard.md). The Warrior kit has
  been refitted to this body as proof.
- Built by script in `blender/` (`sdf_body.py`, `build_body.py`); exported to
  `blender/export/emberfall_base_body.glb`.
- Class kits on the same body: Warrior (Gallowglass: bascinet, mail, long
  axe), Ranger (Kern: hood, fringed mantle, jerkin, longbow, quiver), Mage
  (Solasi: cowl, robe, glyph wraps, staff with a starglass shard). Board:
  [32_three_class_kits.png](mockups/character/32_three_class_kits.png).
- Second weapon setups: bearded axe + round targe, paired skeans, wand +
  caged starglass focus ([33_six_loadouts.png](mockups/character/33_six_loadouts.png)).
- v1.1 painted skin: 2048 albedo painted from baked AO and surface-position
  masks (cavities, lips, brows, stubble, flushed knuckles, knees, cheeks and
  ears, fine mottling) plus an iris/pupil eye texture. Both ship in the glb.
- Kit textures: each kit is baked to one 2048 atlas (base colour with AO
  grime, metal-roughness, glow), so the glbs show correctly in Godot
  ([34_textured_kits.png](mockups/character/34_textured_kits.png)).
- Gear normal maps baked from the procedural bump (mail rings, quilting,
  grain). LODs: Godot 4 generates mesh LODs on import.
- Next: edge-loop retopology by hand, sculpted gear detail, more kit variants
  per rarity tier.

## v0.3: first Blender model (2026-12-18)

![Blender warrior board](mockups/character/30_blender_warrior_board.png)

- The universal body is now a real Blender model (11k tris) on the 17-bone
  skeleton, built entirely by script in `docs/art/blender/` so agents can
  rebuild and extend it.
- First kit: Warrior heavy set in the Gallowglass look (bascinet, aventail,
  mail hauberk over a quilted aketon, steel spaulders, belt, gloves, boots,
  long axe). Exported as a skinned `.glb` for Godot.
- Classes are back (M, 2026-12-18): Warrior, Ranger, Mage, each with two
  weapon setups and a class dodge (Leap, Dash, Blink). Every class wears its
  kits on the same body; next kits are Ranger light (Kern mantle, bow) and
  Mage (Solasi robes, staff).
- Still a blockout: sculpted face, UVs, chain-mail and hand-painted textures,
  and LODs come next.

## v0.2: universal character and rich lighting (M, 2026-12-18)

![Universal character board](mockups/character/board.png)

M's direction: more detail on the character; **one universal character model with armour and gear rigged onto it**; modelling with more polygons in a chunky, heroic ARPG style; and **rich, glowing lighting effects**. This replaces the flat-shaded "chunky low-poly" rule for characters (pillar 3) and the character budgets below. The voxel and clean low-poly options in `mockups/style-options/` were considered and dropped. Inspiration only: nothing is copied from any existing game.

### One body, many kits

| Part | Rule |
| --- | --- |
| Base body | One shared, fully skinned body mesh (two body types later if needed) with simple underclothes. Heroic proportions: broad shoulders, big hands and feet, slightly large head, so gear reads from the camera. |
| Skeleton | One humanoid skeleton for every character: pelvis, spine, chest, neck, head, and per side upper arm, forearm, hand, thigh, shin, foot (17 bones in the mock-up; finger and cloth bones can be added). |
| Gear slots (10 visible) | Head, Shoulders, Chest, Hands, Belt, Legs, Feet, Back, Main hand, Off hand. Jewellery has no mesh. Matches the 10 gear slots in the combat spec. |
| Rigid gear | Helms, pauldrons, weapons, shields, quivers: attached to one bone (Godot `BoneAttachment3D`). |
| Deforming gear | Chest pieces, robes, mantles, trousers, boots: skinned to the same skeleton so they bend with the body. Each piece hides the body parts it covers to avoid clipping. |
| Animation | One animation set on the shared skeleton drives every gear combination; weapon type picks the attack set (axe, bow, staff). |
| Kits, not classes | The mock-up shows three gear sets on one body (heavy: mail and axe; light: wool mantle and bow; caster: robe and staff), so the model works whether or not the game keeps classes. |
| Ember | Every character keeps the small ember glow at the chest; it shows through gaps in armour. |

### Lighting (glow-rich, still grim)

| Element | Rule |
| --- | --- |
| Key light | Warm from fires, braziers and the player's ember; the brightest thing near the player. |
| Rim light | A cold blue light from behind the camera's view in every zone, so armour edges and silhouettes glow against the dark. |
| Bloom | On, tuned so only emissive things bloom: fire, the ember, skill effects, magic gems, enemy eyes, loot beams. Godot: Environment glow with HDR threshold about 0.8. |
| Skill effects | Bright additive arcs, rings and sparks that bloom, coloured by damage type (fire orange, frost pale blue, lightning white-violet, chaos dark purple (M; green stays reserved for enemies), physical white-red sparks). Player identity stays orange. |
| Metal | Polished metal with strong highlights so the rim light reads; cloth and leather rough. |
| Ambient | Dim and cold (the Long Dusk). Saturation lives in the lights and effects, not in the ambient. |
| Godot 4 settings | Forward+, ACES or Filmic tonemap, glow on, SSAO on, soft shadows on the key light and the player light, volumetric fog light in caves and the capital. |

### Character budgets (replace the v0.1 numbers)

| Asset | Budget |
| --- | --- |
| Base body | ~22,000 triangles plus a 2048 normal map (v0.4), 1 skin material |
| Gear piece | 500 to 3,000 triangles each; a fully dressed character 20,000 to 30,000 |
| Common enemy | 4,000 to 10,000 triangles |
| Boss | up to 40,000 triangles |
| Textures | Hand-painted style albedo, 1024 x 1024 per gear piece (2048 for the body and bosses), light normal maps on metal only, emissive masks for glow |

The mock-ups here are built from primitive shapes to show the system and the lighting. Production assets need real modelling and painting (Blender), which is the next art task.

## The look in one line

**A cold, grey-blue world under the Long Dusk, where the only warm colour is fire and the ember in the player's chest.** Warm light means safety; the edge of the light is where danger starts. Characters are detailed and heroic (one shared body, see v0.4); the world is modelled with clean shapes and painted textures, seen from the fixed isometric camera.

## Pillars

1. **Ember against the dusk.** The world is desaturated and cold. Orange and gold are reserved for the player, fire, beacons and campfires. If something warm appears in the world, it is either safe or it is the player's doing.
2. **Readable first.** Combat must read on the plain white test floor and in the darkest act. The player, every enemy, every telegraph and every hit must be clear at gameplay distance. Pretty never wins over readable.
3. **Chunky, heroic and detailed (v0.2).** Characters are modelled with more polygons and hand-painted textures; big readable shapes first, detail second. (v0.1 said flat-shaded low-poly; superseded for characters.)
4. **Darkness is navy, not black.** Dark areas are deep blue-grey so silhouettes still read. Pure black is only for openings (doors, mine mouths, pits).
5. **Original, with an Irish 1300-1600 tone.** M chose Ireland 1300-1600 (anglicised Irish names) for the land of Dorcha on 2026-12-18. It fits the grim mood: wet black rock, sea cliffs, peat bog, standing stones, ring forts, round towers, drystone walls, beehive huts, carved knotwork worn smooth, ruined abbeys, tower houses, gallowglass axes, holy wells and pilgrim hospices. Used as flavour in shapes and props, never copied from another game or from real sacred sites.

## Camera and framing

- Fixed orthographic camera, 45 degrees yaw, about 35 degrees pitch, no zoom (matches the GDD and the prototype). All mock-ups in `mockups/` use that exact camera.
- At this framing the player is about 1/10 of screen height. Detail smaller than a hand will not be seen, so do not model it.
- Tall props (cliffs, towers, trees) go behind the play space (top of screen) or are cut down, so they never hide the player. Anything that can stand between the camera and the player should fade out when it does (Gameplay to implement).

## Palette

![Palette](mockups/00_palette.png)

| Group | Rule |
| --- | --- |
| World (the Long Dusk) | Low saturation. Slate, ash, wet sand, drift timber, bone, moonlight blue. Ground value stays in the dark-middle range so characters stand out. |
| Ember | `#FF8A2A`, `#FFC46A`, `#FFA040`. Player chest glow, player light, fire, beacons, player attack trails. Nothing else may glow orange. |
| Hostile | `#B6FF3A` (Sluagh eye green) for enemy eyes, enemy rings and hazards such as the toxic tide. Every enemy shows it somewhere. |
| Telegraph | `#E0352B`, used only for ground warnings of incoming enemy attacks. Never used for decoration. |
| Rarity | Common white, magic blue, rare yellow, unique orange in a deeper amber-gold with a tall light beam on the drop, so it reads as loot, not fire (M, 2026-12-18). Shown on the drop beam, label and item frame only. |
| Act accents | Each act adds one or two accent hues on top of the dusk base (see below). |

## Light

- **Ambient** is cold and dim (moonlight blue from above, near-black bounce from below).
- **The player carries a warm light** about 6 to 7 m across, from the chest ember. This is the "safe circle" and should be visible on the ground as a warm pool.
- **Campfires, braziers, lanterns and beacons** add more warm pools. Towns ration their light (a few lanterns, not many).
- **Enemies have no light of their own**, only small glowing eyes, so they appear out of the dark at the edge of the warm circle.
- **Act brightness** runs from dim (Act 1) through bright snow (Act 2) and coloured glow (Act 3) to near-total dark (Act 4), where the player's light is almost the only light.
- After a beacon is relit, that act gets a slightly warmer, brighter ambient on revisits (Story's "light returns region by region").

## Acts

| Act | Base | Accent | Irish flavour | Mock-up |
| --- | --- | --- | --- | --- |
| 1 The shore and Ballywrack | Black-blue sea, wet black sand, grey timber | Pale foam, sickly green toxic tide, rationed lanterns | Sea cliffs, upturned-currach and hull houses, a dead lighthouse on a headland | [Panel 3](mockups/10_panel03_the_wreck.png), [Panel 4](mockups/11_panel04_coast_town.png) |
| 2 Slieve Morne and Dunkeel | Blue-white snow, slate rock | Cold cyan ice crystals, amber lamp slits | Drystone hill holds, tower houses, ring forts, cairns, gallowglass arms | [Mood](mockups/12_act2_mountains_mood.png) |
| 3 Caves into Doirewood, Kilfarrow | Black-green moss and canopy | Spore teal and bloom violet, glowing without a sun | Ancient oak and yew grown monstrous, bog pools, holy wells, a ruined abbey (Thorn Abbess) | [Mood](mockups/13_act3_jungle_mood.png) |
| 4 Rathsolas, the ruined capital | Charred stone, black streets | Tarnished gilt, the player's warm circle | Round towers, high crosses, ruined abbeys and great halls of the Black Queen's court | [Panel 11](mockups/14_panel11_ruined_capital.png) |

## Characters

![Class lineup](mockups/01_class_lineup.png)
![Silhouettes](mockups/02_class_silhouettes.png)

The three peoples must be told apart by silhouette alone (see the silhouette test above):

| Class | People (working name) | Silhouette | Colours | Signature read |
| --- | --- | --- | --- | --- |
| Warrior | Gallowglass | Wide and top-heavy: mail shirt over a padded coat, heavy shoulders, long two-handed axe (the mock-up still shows a hammer) | Iron, rust, fur brown, grey skin | Mass |
| Ranger | Kern | Tall and cloaked: long fringed wool mantle, hood, bow across the back | Sea-green, sailcloth, leather | Vertical cloak plus bow arc |
| Mage | Solasi | Narrow and upright: pale robe, dark wraps, staff raised above the head | Pale robe, dark wraps, blue-violet knotwork glyph-scars | Staff line plus glowing forearms |

- **All three carry the same ember at the chest**: a small orange core that also casts the player's light. It is the player's identity in every scene.
- **Enemies (the Sluagh)** are hunched and horizontal, the opposite of the upright player: long arms, bone spines, green eyes. Revenants in Rathsolas are tall dark armour with green eye slits, spear upright.
- Proportions: slightly large heads and hands, weapons about 1.3 times real size, so they read from the camera.

## Combat readability

![Combat readability](mockups/03_combat_readability_test_floor.png)

| Element | Rule |
| --- | --- |
| Player | Warm ring under the feet (`#E8742A`); ember at the chest. |
| Enemy | Green ring under the feet only while in combat or targeted; green eyes always. |
| Player attacks | Warm arcs and trails (flame gold), fast, gone within 0.2 s. |
| Enemy telegraphs | Red ground decals: an outline that appears at wind-up and a fill that grows to the edge at the moment of impact. |
| Hits | White and gold spark burst, plus flinch and knockback from Gameplay (0 ms hit-stop, M 2026-12-18). Crits use a bigger burst and a gold number. |
| Damage numbers | White normal, gold for crits, with a dark outline so they read on white floor and black ground. |
| Loot | Short rarity-coloured beam plus a label in the same colour. |

## Environment and props

- Flat-shaded, faceted shapes with slight random jitter so nothing looks machine-perfect.
- Ground uses per-face colour variation of two close tones instead of textures.
- Ash or snow flecks drift in every outdoor zone, sparse enough not to look like stars.
- Telegraph red, player orange and hostile green must never appear in props.

## Technical budgets (Windows target, Forward+; character rows superseded by v0.2)

| Asset | Budget |
| --- | --- |
| Player character | 1,500 to 3,000 triangles, one material |
| Common enemy | 600 to 1,500 triangles |
| Boss | up to 8,000 triangles |
| Props | 20 to 500 triangles |
| Textures | None, or one shared 256 x 256 palette texture; colour by vertex colour or palette UV |
| Materials | Flat shading, no normal maps; emissive only for ember, eyes, fire and magic |
| Lights | Player light plus up to about 8 dynamic lights on screen; shadows on the main light and the player light only |

## How the mock-ups were made

The images in `mockups/` are rendered from simple low-poly shapes with the game's exact camera, using the small three.js rig in [`rig/`](rig/README.md). They are style and mood targets, not final assets. Godot ignores this folder (`.gdignore`).

## v0.5 In Godot (2026-12-18)

The base body and the three kits import into Godot 4.8 with all 56 bones
matching `SkeletonProfileHumanoid`, skinning working when a bone is posed in
engine, and one atlas material per kit (`godot_check/`, board
`mockups/character/35_ingame_godot.png`). The check found two problems, now
fixed by `blender/game_ready.py` (run between `build_gear.py` and
`bake_kit.py`): the eye meshes clashed with the eye bone names, and the dressed
kits were 70k to 115k triangles. Gear is now decimated to slot budgets and the
hidden body removed: Warrior 28.6k, Ranger 31.9k, Mage 31.6k. Metals read
darker in the Compatibility renderer without reflection probes; the game scene
needs a ReflectionProbe or sky.

## v0.6 Performance and shading test (2026-12-18)

Benchmark and detail budget in [performance-budget.md](performance-budget.md).
Side-by-side of the current shading and a stylised painterly treatment, same
scene in Godot: [36_shading_pbr_vs_stylised.png](mockups/character/36_shading_pbr_vs_stylised.png).

## v0.7 Painterly shading (DECIDED by M, 2026-12-18)

M chose the stylised painterly treatment over full PBR. The game shader is
`assets/shaders/painterly.gdshader`: soft two-band cel light with a cool
shadow tint (shadows go blue-violet, never black), a crisp stylised highlight
on metal plus a painted cool sheen on up-facing plates, a cold rim on the lit
edge, saturation lifted 1.3x, and emissive glow feeding bloom. It reads the
same glTF atlases (base colour, metal-roughness, normal at 0.7 strength,
emissive), so the Blender pipeline is unchanged. The grim palette stays: navy
darkness, ember orange reserved for the player, fire and beacons. Fluidity
comes from animation (blends, wind-ups, quick recoveries) at 60 fps. Lineup:
[37_painterly_lineup.png](mockups/character/37_painterly_lineup.png)
(left full PBR, right painterly).

## v0.8 Full-body motion and hanging cloth (2026-12-18)

M asked for every limb to move and for gear to fall naturally. All three kits
now have cloth bone chains (skirts, robe, tunic hems, mantle, hood) driven by
Godot spring bones with leg and body colliders, so cloth hangs under gravity,
trails on turns and settles. A full-body walk drives hips (bob, sway, twist),
spine counter-twist, head, shoulders, arms, elbows, hands, fingers, legs,
knees, feet and toes (`godot_check/walk_demo.gd`). Clip frames:
[38_walk_cloth_frames.png](mockups/character/38_walk_cloth_frames.png). The
walk is a procedural stand-in; the skill animations thread authors the real
locomotion clips on the same skeleton.

## v0.9 Realistic base body and the TRELLIS pipeline (2026-12-18)

M said the scripted models do not fit the "more realistic, painterly" look, chose
no freelance artist, and chose TRELLIS.2 (free, MIT, runs on M's RTX 3080 Ti) to
turn Art's 2D concepts into 3D bases. The engine stays Godot 4.8.

- Base body v2 (`blender/build_body_mh.py`, export `blender/export/emberfall_base_body.glb`, source `export/base_body_v2.blend`):
  the CC0 MakeHuman base mesh shaped to an adult male hero (1.84 m), skeleton placed on
  MakeHuman's joint helpers, MakeHuman's painted game-engine weights, bones renamed to
  the same 56 Godot humanoid names as v1. 26.8k tris, 2048 painted albedo (cropped hair,
  stubble, flushed joints, AO cavities), separate eyes. Godot check: 56/56 bones, nothing missing.
  It replaces the v1 primitive-built body, which read lumpy.
- Needs `src/mpfb/data` of github.com/makehumancommunity/mpfb2 (assets CC0 1.0) as input.
- The three class kits are rebuilt on v2 (`blender/retarget_kit.py`): build_gear.py still models
  them on v1, then the v1 skeleton is posed onto v2's joints (stretch along each bone, body-width
  ratio across, no rotation for spine/head conventions), close layers keep their v1 gap and are
  only ever pushed out, hard pieces (helmet, aventail, belts, spaulders) move box-to-box so they
  keep their shape, and everything is re-skinned from v2. Then game_ready, bake_kit, cloth_bones
  as before. Godot check: 56/56 humanoid bones + 32 cloth bones on all three. In-engine lineup:
  [kits_on_body_v2_ingame](mockups/character/39_kits_on_body_v2.png).
- Budget: game_ready.py now thins the masked body to 9k (face partly protected), so the dressed
  kits are Warrior 28.8k, Ranger 29.8k, Mage 25.6k triangles (budget 20-30k).
- Known polish: mage cowl brow edge shows skin; emberfall_weapons.glb still has v1 grips.
- Import pipeline (front-loaded in the cloud, so a TRELLIS run on M's PC is one step):
  concept sheet -> TRELLIS glb -> clean (holes, floaters, scale, facing) -> decimate to the
  slot budget -> auto-rig onto the 56-bone skeleton -> painterly repaint -> Godot check.

## Next

1. Turn the lineup into real Godot placeholder models for the three peoples and the wretch (issue #14 can build on this).
2. Hit VFX and telegraph decals in-engine on the test floor.
3. Re-render the act moods with Irish props (round towers, tower houses, bog, abbeys), then more storyboard panels: 5 (Act 1 boss), 6 first beacon, 9 jungle village, 1 and 2 intro stills.

## Decisions for M

- Approve "ember against the dusk": orange only for the player, fire and beacons.
- Approve the reserved signal colours: hostile green, telegraph red.
- Unique items: DECIDED by M (2026-12-18): deeper amber-gold orange with a tall drop beam. Starglass violet is not a rarity colour; Chaos stays dark purple.

## v1.0 Worn, dark gear and gear tiers (M, 2026-12-19)

- Armour sits on the body: `retarget_kit.py` pulls each cloth layer to a set skin gap (snug pass), keeps
  some fold detail, pins hems, and cinches the belt round whatever is under it.
- All gear is dark, gritty and broken in. The palette is darker and duller (steel 0.2, mail 0.11, linen and the
  Solasi robe now dark). `bake_kit.py` paints wear into every atlas: dirt in folds, grit, old stains, mud up
  the hems, dark rust in the hollows of steel, scuffed edges. Skirts, the mantle and sleeves have ragged, torn
  hems (`fray()` in build_gear.py).
- Less armour at the start; gear gets heavier and more ornate with progress. See gear-tiers.md. Starter kits are
  `<class>_starter`, and the full kits are tier 2.
- The Mage wears dark hose under the robe, and the skin under it is removed (`SEALS` in game_ready.py). The robe
  front keeps 65% leg weight (`FOLLOW_LEGS` in cloth_bones.py), so the pleat parts in wide stances.

## v1.1 Painted look and stylised proportions (M, 2026-12-19)

M: the look must read as a painted adventure game, not a dark low-detail MMO (inspiration only;
everything stays original), while playing like an ARPG.
- `assets/shaders/painterly.gdshader` v2: a three-step light ramp whose edges are broken by world-space
  brush strokes, cool violet shadows with a warm saturated terminator band, hemisphere fill (cool sky,
  warm ground bounce), a painted top light, a broad soft rim and stylised metal. Dark albedo is lifted
  into a readable mid range (value_lift).
- `assets/shaders/painted_ground.gdshader`: soft moss, dry grass, peat and stone patches with brush-dab
  breakup. Test scene: `godot_check/lineup.gd look=v2` (sky fill, light haze, pale-gold key light).
- Stylised proportions, chosen by M on a card: `build_body_mh.py` scales the head (x1.22), hands (x1.3)
  and feet (x1.15), blended in at the neck, wrists and ankles. The joint helpers move with the mesh, so
  the skeleton, weights, gear slots and animations carry over. `EMBER_STYLISE=0` builds the realistic body.
- Fit: helmets sit on a thin arming cap (5th-percentile gap 6 mm). The aventail, hood and cowl are rebuilt as
  shells of the final body (`RESHELL` in retarget_kit.py), with a face opening and a soft peak on hoods.
  The shoulder lames are flatter.

## v1.2 A painted picture and heavier blows (M, 2027-01-01)

M asked for the artwork and the animation to go in the direction of Diablo 3. What that means here, with the study behind it: [painted-picture.md](painted-picture.md) for the picture and [../animation/heavy-blow-timing.md](../animation/heavy-blow-timing.md) for the blows. Only the principles are borrowed: one strong colour per area, a dim painted background, the hero and his effects as the brightest things, blows that land at once and are then held. Models, textures, motion, places and creatures stay our own.

Unchanged until M decides otherwise: realistic body proportions (19 December) and the camera's distance (spec 0001).

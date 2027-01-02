# Blender character pipeline (script-built)

Everything here is plain Python driving Blender, so any agent can rebuild the
character without opening the Blender UI.

```
python -m venv /tmp/bl && /tmp/bl/bin/pip install bpy==5.3.1 pillow numpy scikit-image
/tmp/bl/bin/python build_body_mh.py /tmp/eb MPFB_DATA   # base body v2 (CC0 MakeHuman, src/mpfb/data of mpfb2) -> base_body.blend + glb (~1 min)
cp /tmp/eb/base_body.blend /tmp/eb/raw/
/tmp/bl/bin/python build_gear.py /tmp/eb/raw warrior  # or ranger / mage / <class>_starter: modelled straight on the final body
/tmp/bl/bin/python retarget_kit.py /tmp/eb/raw /tmp/eb warrior   # same body, so no transfer: snug fit, reshell, seals, re-skin
/tmp/bl/bin/python render.py /tmp/eb/base_body.blend out.png three_q --pose fist_test
/tmp/bl/bin/python render.py /tmp/eb/base_body.blend x.png three_q --bones          # x-ray skeleton
/tmp/bl/bin/python render.py /tmp/eb/warrior_heavy.blend game.png game --pose hero --floor dungeon --w 1600 --h 900
/tmp/bl/bin/python game_ready.py /tmp/eb warrior  # eye names, slot budgets, body mask (~2 s); "body" fixes base_body.blend
/tmp/bl/bin/python bake_kit.py /tmp/eb warrior    # bake a kit to one textured atlas -> game-ready emberfall_<class>.glb (~3 min)
/tmp/bl/bin/python cloth_bones.py /tmp/eb warrior   # add the 32 cloth bones, hang skirts/capes -> final emberfall_<class>.glb + _merged.glb (merge_kit.py: Character, plus Head_Hair when the kit has hair)
/tmp/bl/bin/python build_weapons.py /tmp/eb/raw   # second setups -> <class>_alt.blend; copy each to <class>_alt_kit.blend,
/tmp/bl/bin/python retarget_kit.py /tmp/eb/raw /tmp/eb warrior_alt   # then the same chain (bake_kit ... --alt)
/tmp/bl/bin/python export_weapons.py /tmp/eb       # v2 emberfall_weapons.glb from the three alt kits
python3 loadouts.py /tmp/eb loadouts.png           # six-loadout board (L_*.png, A_*.png renders)
python3 board.py /tmp/eb board.png                 # base body board (f_*.png renders)
python3 lineup.py /tmp/eb lineup.png               # three-class board (L_*.png, G_*.png renders)
```

- `sdf_body.py`: the anatomy. ~170 primitives (muscle masses, phalanges, face
  features) smooth-unioned into a signed distance field, meshed with marching
  cubes. Edit landmarks and forms here; everything else follows.
- `build_body.py`: sculpt -> even remesh -> 22k-triangle game mesh, UVs,
  2048 normal bake, painted 2048 skin albedo (AO + position masks), eye
  texture, 56-bone Godot-humanoid skeleton, visibility-based skin
  weights (bone heat bled between limbs on this mesh), eyes, glb export.
- `build_gear.py`: gear is modelled on the final body. Worn pieces are cut from
  the body surface (inheriting its weights), shoulder plates are shaped on the
  deltoid, footwear is voxel-filled so boots don't show toes, and lathed pieces
  (skirts, belts, mantle) are written in design numbers that `body_profile.py`
  lays onto this body's joints and cross-sections (`v1_profile.json` is the
  design scale). Weapons bone-parented to the hands. See `../character-rig-standard.md`.
- `poses.py`: armature-space pose library (`apose`, `relaxed`, `hero`,
  `ranger`, `mage`, `warrior_shield`, `ranger_daggers`, `mage_wand`,
  `fist_test`); hands can be gripped with a haft or palm aimed at a target.
- `render.py`: Cycles CPU (headless), studio, close-up (`--focus`, `--scale`,
  `--dir=x,y,z`), x-ray (`--bones`) or in-game camera; bloom in post.
- `export/`: `emberfall_base_body.glb` (rigging master) and the class kits
  `emberfall_warrior.glb`, `emberfall_ranger.glb`, `emberfall_mage.glb`, and
  `emberfall_weapons.glb` (second setups, rigid on hand / forearm bones), kept under `docs/` (ignored by Godot) until the
  Gameplay team pulls them in-engine.

Gear materials are procedural in Blender; `bake_kit.py` bakes them (base
colour x AO, metal-roughness, emissive, normal) into one 2048 atlas per kit, which is
what the exported kit glbs carry, with a tangent normal map for the bump
detail (mail rings, quilting, grain). Godot generates mesh LODs on import, so
no hand-made LODs are needed for now. The game mesh is a decimated triangle mesh;
hand retopology into edge loops, a painted skin texture and LODs come next.
QuadriFlow refuses to run headless, so it is not used.

## The male and female heroes

`heroes/s2_soldier.json` and `heroes/e2_shieldmaiden.json` are the two looks M picked. One command builds
one, body to finished glb (about 15 minutes at 4K, 4 minutes with `EMBER_TEX=1024` to check shapes):

```
git clone https://github.com/makehumancommunity/mpfb2 /tmp/mpfb2 && git -C /tmp/mpfb2 checkout 30c159e4632ce72a6c0c6ec9650987cf432608cc
heroes/build_hero.sh /tmp/soldier /tmp/mpfb2/src/mpfb/data heroes/s2_soldier.json
```

That commit is the MakeHuman data (CC0) the faces were shaped with; other versions may move the targets.
The hero file reaches both build scripts as `EMBER_HERO`. Its main keys:

- `targets`, `face`: body build and face shape. `skin_mul`, `stubble`, `stubble_paint`, `lip_tint`, `iris`,
  `hair_paint`, `brow_paint`, `marks`: skin and eyes.
- `hair` (`tied`, `ponytail`, `loose`, `crop`), `sides`, `hairline`, `tie_h`, `tail`, `tendrils`: hair shape.
- `card_col`, `grey`: the game's hair colour (linear, before `hair.gdshader` darkens it) and the share of
  grey strands (a crop is greyest at the temples). `scalp_shade`: the scalp under the cards, tuned by eye in Godot to match them.
  `hair_col` and `melanin` colour only the old Cycles mock-ups (`heroes/mockup_render.py`). Judge hair in the
  game's own light as well as a neutral one: grey that looked right up close went black under the dusk key.

The finished heroes are `export/emberfall_soldier_merged.glb` (106k triangles) and
`export/emberfall_shieldmaiden_merged.glb` (108k). **The soldier is the hero in the game**:
`assets/models/soldier/soldier.glb` is a copy of his export, and a test fails if the two differ. **After copying
him, run `python docs/art/blender/unpack_textures.py assets/models/soldier/soldier.glb`**, then the import, and commit
the pictures too: the game draws the ones beside the model, and Godot never replaces them by itself. Judge the
result from `res://assets/`, not from the export, which carries its own pictures. PLACEHOLDER
(#249): the shieldmaiden's model is in `assets/` too, but the player cannot choose her yet. Her clips are ready
(`assets/animation/shieldmaiden_*.glb`, see "The shieldmaiden's clips" in `docs/animation/README.md`).

### Last step: no skin or lining through the clothes

`half_joints.py` leaves small patches of skin showing behind the armpits, the soldier's right one all the time he
stood idle. `drop_showing_skin.py` finds them in the game's own poses and removes them; the cloth has an inside,
so a fold that opens shows cloth.

```
godot --headless -s res://docs/art/godot_check/dump_poses.gd -- body=res://assets/models/soldier/soldier.glb out=/tmp/poses.bin \
  clips=res://assets/animation/hero_locomotion.glb,res://assets/animation/hero_dodges.glb,res://assets/animation/hero_hits.glb
python drop_showing_skin.py hero_merged.glb export/emberfall_soldier_merged.glb /tmp/poses.bin
```

It takes half a minute and changes only triangle lists. Run it again when clips are added. On the soldier
(27 Dec) it removed 64 triangles of skin: points that show go from 13.5 a pose to 10.6 (worst 28 to 17). What
still counts is mostly skin that is meant to show, at the cuffs; whole arms have more points there than the thin
ones did (6.2 a pose). It leaves the open collar and the arm inside the sleeve's mouth alone: a hole there would show.

It also closes thin dark slits in the shirt. The cloth is thick, and where it folds the lining cuts out through
the outside. On the trunk and shoulders the lining that ever does that goes too (404 triangles).

The trousers are checked the same way, down to just above the torn hem: bare skin came through his left knee in the
Leap. The axe swing was among the poses (28 Dec). Add `hero_axe.glb` to `clips=` once it is in the game.

Its heights are the soldier's and move with the hero's own knees, hips and head (`fit`): on the shieldmaiden a
patch of bare knee came through in the Leap because her knee lay below them. Low in the trouser legs the lining
stays (`LEG_LINING`), or a bent knee shows the ground through the leg's mouth. That limit is newer than the
soldier's model, so look at his knees after his next build.

She has been through it with her own clips (`shieldmaiden_*.glb`). `assets/models/shieldmaiden/shieldmaiden.glb` is a
copy of her export, like his: same rules, same tests.

### A long tail of hair

`finish_tail.py` (seconds, after `lay_tail.py`) mends what only shows once the tail swings:

- **Only its own bones hold the tail.** Its lower part kept 30% of the weights of the back it lies on, so it shrank and
  dragged when it swung. Hair within 8 mm of the skull stays on the head, or the nape's hair peels off with it.
- **No solid volume under the cards.** It ended in brown flaps behind the ears, hidden by the tail at rest. The cards
  cover the head alone; that saves 3,000 triangles and a draw call.
- **Short fine hairs at the nape and behind the ears**, sparser further out, where the cards ended in a straight cut line.
  They start a third of the way along the strand picture: its dark roots drew a row of dashes on the skin.

`finish_hairline.py` (seconds, after `finish_tail.py`) covers the pale scalp and its cut rim, which showed between the card
roots at the middle of the forehead once her head went back. Short hairs with tapered roots start just in front of the
rim and run back under the cards, until she reaches 110,000 triangles.

`ClothRig` gives hair its own gravity (5) and stiffness, and puts a ball round skull and jaw. At the cloth's gravity the
tail stood out level across her face whenever she ran backwards, then stayed wrapped round her neck. Balls and capsules
alone don't hold it: the nod of her head carries the tail past them between two frames, and out in front of her throat.
Two flat walls behind the neck do, because nothing gets past a wall. They hold the hair only. Judge a tail in the
real game, moving, not in a pose.

### Torn cloth

- **`rip` cuts torn edges, `tear` drops faces.** `tear` works on the thin cloth before the drape and is fine for a
  collar, but it can only remove whole squares, which left hems with square teeth, and the smoothing after it
  rounded the sleeves and trouser legs off to clean tubes. `rip` runs last, makes the cloth fine near the edge
  and cuts through the faces along one worn line, with narrow rips every 4 to 12 cm. `thin_edges` tapers the
  cloth there.
- **The shirt's loose tail is its own piece, but must not look like one** (`sew` in `retarget_kit.py`). Its top
  lies flush with the outside of the shirt, and the shirt ends just under it. It used to stand 2 cm proud all
  round, like a short skirt with a belt.
- **The tail goes with the thighs in front and swings behind** (`LIES_ON_LEGS` in `cloth_bones.py`), and is slit at
  both hips and in front. Held by the cloth chains, the thighs came through it; without the front slit it
  stretched from one thigh to the other.
- **`even_trunk` eases the shirt once it is thinned** (`game_ready.py`): a dent across one long triangle baked as a
  dark smudge with straight edges. The lining is drawn in behind it, or a full chest shows it through. Don't lift faint shade in the bake instead; that washes the dirt out of the cloth.
- **The tail hangs onto the thighs** (`lay_tail.py`, seconds, after `half_joints.py`). Cut as a cone it stood 10 cm off
  the trousers, and as it moves with the thighs, the front stood out like a shelf in the axe swing's lunge. The
  script draws it in round both legs. Two things it must keep doing: even out the folds, and hang straight past the
  groin's hollow. Without them the light from above left a hard dark blotch on the front.
- **The tail hides nothing** (`SWINGS` and `LINED` in `game_ready.py`): the cloth under it and its own inside stay.
- **The dark patch in the right armpit at the end of the axe swing was paint, not cloth.** It stayed with shadows
  off and with the cloth held still, and the model alone shows only a soft smudge there. The side of his chest
  turns from the light under the arm, and the hard edge of the darkest shading band cut a toothed, near-black
  shape out of it. The rags now have softer bands (`CLOTH_PARAMS` in `painterly_look.gd`). Tried first and
  dropped: letting the cloth there follow its neighbours' bones. Narrow, it changed nothing; wide, it opened a
  pale gap at the side of the chest.
- PLACEHOLDER (#101), close up only: small angular gaps under the sleeve's mouth when an arm is raised.

### Close up: what keeps the hero from looking like plastic

- **Bare limbs keep every triangle** (`LIMB_KEEP` in `game_ready.py`). Thinned with the covered skin, a forearm
  was left with about 20 triangles: a straight tube with a corner for an elbow. A test counts them.
  With whole arms the weights' steps showed as a dent inside the bend, so `even_elbows` in `half_joints.py`
  smooths them. Three passes only: ten looked the same and pinched the elbow more at hard bends.
- **The weave is in the colour, hardly in the normals** (`bake_kit.py`). The painted light has hard steps, and a
  deep weave made them catch on every thread: ribbed cloth with saw-toothed shadows. Folds keep their full relief.
- **The cold edge light takes most of its colour from the cloth** (`rim_tint` in `painterly.gdshader`) and is full
  only at the very edge. It used to be near white with a hard inner side, so any surface seen at a slant turned
  into a white band: a stripe down the back in runs, a white thigh in the Leap, a pale spot in the armpit's fold.
  From the game camera it stays colder (`rim_tint_far`), or dark trousers sink into dark ground.
- **Dirt and blotches are laid out on the body, not on the UV sheet** (`patches` in `build_body_mh.py`), or they
  stop dead at a seam. The face still uses the sheet, so an approved face does not change.
- **The ember glows from its heart** (`light_from_within` in `build_gear.py`) and gets 7 times its share of the
  sheet. Only the heart reaches full strength: lit all over, Filmic turned it a flat yellow disc.

There is one skeleton per sex. The build stops if a bone's rest pose differs from
`heroes/skeleton_rest.json` (male) or `heroes/skeleton_rest_female.json`, or if that file is missing. Only
when a base changes on purpose, build once with `EMBER_WRITE_REST=1` and commit the new file.

## Worn gear, piece by piece

`gear/` builds armour the hero can put on and take off, one script per piece. The first is the Riveted Coif
(Plate, band 2), a mail hood under an iron cap:

```
python gear/build_coif.py ../../../assets/models/soldier/soldier.glb coif.glb      # 15 s; the shieldmaiden the same way
python gear/pokes.py HERO.glb coif.glb /tmp/poses.bin                              # 2 s; poses from dump_poses.gd
python unpack_textures.py ../../../assets/models/gear/*.glb                        # after replacing one in assets/
```

- **Fit.** The room round the hero is a 4 mm grid that knows how far each point is from him. Mail lies where a
  5.5 cm ball rolling over him would stop it, so it spans the hollow of the throat and lies on the shoulders.
  A cloth simulation was tried first: it crumpled on the shirt collar and took a minute.
- **Weights** are his own, evened out; the last rows keep exactly those of the shirt under them, or the hem lifts
  off the shoulder when an arm goes up. All iron, and the mail it presses flat, moves with `Head` alone.
- **Pictures** (`mail_paint.py`) are drawn from the finished mesh, 1024 x 1024. In the game the cap's plates are
  lighter than the mail and its strips lighter still, with a line of soot and rust beside each strip. Near-black
  plates read as holes: from above and behind, the cap looked like an empty basket.
- **Checks.** `pokes.py` counts skin and cloth that come through the piece in the game's poses, and how far its hem
  lifts. The limits of `docs/design/gear/armour.md` are tested in `tests/unit/test_worn_gear.gd`.
- **In the game** `WornGear` (`scripts/art/worn_gear.gd`, `HeroModel.gear`) moves the meshes onto the hero's
  skeleton and hides his hair under a head piece. It refuses a piece made for the other hero.
- A new piece can reuse `Hero`, `Draped`, `Build` and `weigh`. Judge it at the game camera first.

### The Riveted Hauberk

`gear/build_hauberk.py HERO.glb OUT.glb` makes the body piece of the same line: a mail shirt over a padded coat, two
lames of iron on each shoulder and a hemp cord. It needs `scipy`, `scikit-image`, `pyvista` and `pyacvd`, takes about
two minutes and 9 GB at full size, so build one hero at a time. `EMBER_TEX=1024` gives a quick preview.

- **Fit.** The same rolling ball, but as a surface cut from the grid and laid out again in even triangles. Round the
  neck both layers lie thin, so that any head piece fits over them.
- **Skirt.** Whole, no slits: with them each half followed its own leg, and he looked as if he wore shorts. Each side
  follows its own thigh. The middle in front hangs on `SkirtFront1` and the middle behind on `SkirtBack1`, and
  `scripts/art/skirt_drape.gd` lays those two on the leading and on the trailing leg while the piece is worn, because its mesh
  carries the custom property `heavy_skirt`. Leave that off a jerkin or a robe. It also turns the front down under a
  forearm or a fist that lies across his lap, as in the Leap and at the end of the axe swing. Shared
  between both thighs, the middle lagged halfway and the raised thigh came straight through the front whenever he
  backed off. `BLEND` says how gently the skirt goes over to the other leg. Behind, the skirt lies on him
  down to just above the coat's upper edge (`SEAT`): lower and that edge shows through the mail, higher and his seat does.
- **Four bones to a point is all the game keeps.** With a fifth, the weakest is dropped, the weights jump from one
  point to the next and the hem gets a notch.
- **The coat's skirt is one closed skin,** outside, lip and inside (`lined`). It used to be a turned-in hem with an inner
  skirt at the same depth, and black patches flickered inside it. The inside is darker, so the two don't run together. The mail
  below the belt has a dark inner side too (`backed`), or the ground shows through over the coat's upper edge.
- **The coat's collar** lies another 1 cm further in (`COLLAR`, `sunk`): where a blow or a run lifts a shoulder, its edge came
  out through the coif's cape as pale points beside the shoulder iron.
- **The coat under the mail** lies 2 cm further in and moves with the mail over it, or its edge comes through behind.
- **No white specks.** The mail is 0.45 metal (the plates keep 0.95) and its barest rings are held near the rest (`calm` in
  `mail_paint.py`), with the mail's mean kept. At 0.8 metal a strong light turned a back into white speckle; making it
  rougher only spread that. `test_worn_hauberk.gd` holds both numbers.
- **Tone.** The coat has to be over twice as light as the mail (0.12 linear), or the band under the mail that tells Plate
  apart is gone at game size. `mail_paint.py` prints the mean lightness of every material as it paints.
- **Shoulder iron** moves with `ShoulderHalf` alone, so it never bends.
- **What it covers.** `gear/covers.py HERO.glb PIECE.glb` paints the skin and rags that are always hidden into
  `PIECE_covers.png`, and `painterly.gdshaderinc` presses those 2 cm inwards while the piece is worn. That is how rags stay
  out of sight without a second body. Under the arms that is not enough: when he reaches forward, as at the end of the
  axe swing or in the Leap, the shirt stretches up to 10 cm past the mail and showed as a pale patch. The rags there that are
  shut in by the piece from at least nine sides in ten are therefore not drawn at all (full alpha in the picture,
  half for pressed). Only `painterly_under_armour.gdshader` can do that, and `WornGear` uses it on his rags only while a
  piece with a covers picture is worn. `pokes.py` takes the picture into account. Give it poses from
  `dump_poses.gd` with `drape=1`, or it finds thighs in front of a skirt that in the game lies over them.
- **Unwrapping** now and then fails for the whole piece. The build then stops with "the flat pieces are laid out
  wrongly"; run it again.
- **Pictures** are 2048 x 2048 and must be imported with mipmaps and as BC7 (`compress/mode=2`, `high_quality=true`,
  `detect_3d/compress_to=0`, `normal_map=1` for the normal picture). Without mipmaps the rings shimmer as he walks.

### The Riveted Greaves

`gear/build_greaves.py HERO.glb OUT.glb` makes the boots of the line: an iron plate on the shin and a smaller one over the calf,
strapped round a padded legging that stands in a turned shoe. Ten seconds; then `gear/covers.py`, as for the hauberk.

- **One leg, built once.** His rags are torn differently left and right, so both legs are laid over each other, one leg
  is built over the larger of the two and then mirrored. Both share one 1024 picture, with twice the detail.
- **Rigid.** Plate, padding and straps hang on `LowerLeg` alone. Only the shoe and its ankle strap bend.
- **His old boots are not drawn** (full alpha in the covers picture, for everything below the rim), so the new shoe may be
  slimmer than they are. The mesh carries `boot_top`, the depth of its rim under the knee in front and behind (less than nothing:
  above it). The game leaves out a triangle whole when one of its corners is left out. His trousers have few points at the
  knee, so that tore holes up to 4 cm above the rim: a point whose triangles reach out of the boot is pressed instead.
- **The back.** From the game camera he is mostly seen from behind, and padding with thin straps read there as one brown tube. So
  a plate closes the calf, a tenth lighter than the shin (it hangs in the coat's shade), and two black straps 43 mm wide (2 px)
  cross it. The straps alone hold it, riveted on the inner side and buckled behind. Its top dips 16 mm where the calf folds.
- **Hose over the knee.** One trouser leg is torn off just under the knee: its points stood up out of the boot, and bare skin showed
  in front of a knee bent all the way. Close hose is drawn up over both trouser legs, to 3 cm above the knee, and moves as the
  trousers under it do; where it goes into the padding it turns rigid, as that is. `boot_top` is the hose's upper edge, and
  `covers.py` presses his trousers and the skin of his knee in under it.
- **No padding behind iron.** Faces of the legging shut in by a plate are not built. That pays for the calf plate.
- **Tone.** The padding is a third as light as the coat (0.037 linear). As light as the coat it read as striped socks and
  blurred the pale hem that tells Plate apart.

### The Riveted Gauntlets

`gear/build_gauntlets.py HERO.glb HAUBERK.glb OUT.glb` makes the gloves of the line: hide gloves, one iron plate on the back of the
hand, a small one on each finger, and a flared iron cuff. Fifteen seconds; then `gear/covers.py`, as for the hauberk.

- **The glove is his own hand**, 2 mm further out (1 mm in the palm, so the grip stays where the hold put it) and with a fifth
  of the triangles. It takes the weights of the skin under it, so it closes round a haft exactly as his bare hand does.
- **His bare hands are not drawn.** A finger is thinner than the 2 cm that covered points are pressed in, and would come out on
  its other side. The mesh carries `glove_top`, where the glove ends above the wrist. `WornGear` gives his skin the shader that
  can leave points out only while gloves are on.
- **Rigid.** The plate hangs on `Hand`, each finger's on the first bone of that finger, the cuff on `LowerArm`. The hide between
  cuff and plate does all the bending.
- **Over the sleeve.** The cuff is measured over the hauberk's padded sleeve (that is why the script reads it), and its edge dips
  24 mm on the inner side of the arm, where the elbow closes.
- **Tone.** The iron is half as light again as on the other pieces (0.095 linear) and the hide is darker and greyer. In the line's own
  tones the gloves read as bare hands close up, and at game size a small dark hand was lost against the mail.

PLACEHOLDER: no item gives the coif, the hauberk, the greaves or the gauntlets yet, so nobody sees them in play (#160). Close up, the coif's rings
meet in a seam under the chin. When he lies dead on his back, a little of the rags shows through the hauberk's skirt.

## Creatures

`creatures/build_shellback_crab.py` models, paints, skins and exports the Shellback Crab in about 15 seconds, with no source file to keep. `creatures/loft_kit.py` holds the method: every part is a surface S(u, v), and the game mesh and the colour, roughness and normal pictures are all read off the same surface. Run it, then `unpack_textures.py` on the glb, then the import.

`creatures/build_each_uisce.py` does the same for the Each-uisce in under a minute: `each_uisce_form.py` blends the muscle volumes into one hide, `each_uisce_parts.py` adds kelp, chain, teeth and barnacles, `each_uisce_paint.py` paints. Both load onto the rig the game makes in code through `scripts/animation/mobs/creature_model.gd`; `tools/animation/dump_creature_rig.gd` writes down that rig for the build.

## Deformation check under mocap

`deform_check.py` plays every clip in an all-clips glb (the Animation team's
`castaway_mocap_clips.glb`) on the hero and measures, every `--step` frames:

- **Joint rings** at shoulders, elbows, wrists, hips and knees: each skin or
  rag vertex near the joint is compared with its rest distance to the bones
  (`deform_math.radius_ratios`). p10 under 0.7 = the skin is collapsing
  (pinch or candy wrapper), p90 over 1.45 = ballooning. The shoulder ring also
  reads the shirt sleeve, so its numbers run lower than what you see; check the
  close-up before acting on a shoulder flag.
- **Skin through rags**: body vertices with cloth over them at rest that have
  none in front and some just behind when posed. Until 26 Dec this test read
  thick cloth such as the shirt as "never covered", so older numbers are far too
  low and can't be compared.
- **Twist budget**: bone roll past `deform_math.TWIST_BUDGET` (see the rig
  standard). Our 56-bone skeleton has no twist bones, so too much roll on one
  bone pinches the skin at the joint above it.

```
python -I deform_check.py -- castaway_mocap_clips.glb /tmp/deform --step 2 --sheet 6
```

It writes `deform_report.json` (summary + per-frame numbers) and, with
`--sheet N`, renders the N worst clips from the game camera plus a close-up of
the worst joint, collapsing rings orange and poking skin red (Workbench needs
`libegl1` and `libgl1-mesa-dri` in the cloud). The maths has plain-Python tests:
`pytest tools/art` from the repo root (needs numpy; CI runs it). The maths lives in `tools/art/deform_math.py`.

## Half-joint helpers (pinch fix)

`half_joints.py -- IN.glb OUT.glb` adds the six half-joint helpers (elbows,
wrists, knees) with their weights to every skinned mesh, shares big
forearm/hand roll with the bone above, and keys the helpers on every frame of
every action (maths in `tools/art/half_joint_math.py`, tests in
`tools/art/tests`). About 40 s for the all-clips glb. First run (20 Dec, 57
clips, against clips with no helpers and no roll sharing): worst elbow ring
0.01 -> 0.49, elbow frames flagged 291 -> 175, wrist 77 -> 53. Its board,
`art/joint_pinch_fix_before_after.png`, says "from the game camera" in the
title, but the after panels are close-ups; the true game-camera-size
before/after is `art/joint_helpers_game_camera_before_after.png`.

Re-bake with the roll unwrap fix (20 Dec 22:00 UTC, 82 clips, 1,141 frames
sampled). The worst joint is now the **shoulder**, not the elbow: shoulder ring
0.09 (right, `sword_a_rec`) and 0.10 (left, `sword_b`), about 205-250 frames
flagged per side, with UpperArm roll up to 160 deg (`sword_b_heavy_targe`,
`bow_release`) because the shoulder has no bone above to share it with. Known
gap, issue #101 (with the collar pokes, chest faceting, knee pinch and the
`bow_release` forearm passing through the head).

PLACEHOLDER (#101): the knee pinch, the `bow_release` forearm passing through the
head and a few shoulder frames (see the rig standard) are still wrong.

PLACEHOLDER (#109): the class gear kits (`warrior`, `ranger`, `mage` and their
`_alt` / `_starter` versions) have no helper bones or weights yet; run
`half_joints.py` on every kit export when gear work resumes.

Smooth roll sharing (25 Dec, #168). The old rule waited for the hand to roll
past 60 deg, then moved a whole share onto the forearm in one frame: 7.3 deg in
1/60 s in `idle_wandready`, now 0.46 (measured on that clip with the old sharing
undone). `half_joints.py` also reads a whole clip before keying it, so a still
pose no longer creeps. Joint rings over the 82 clips are level or slightly
better (elbow frames flagged 216 -> 208, worst elbow 0.35 -> 0.36, shoulder
unchanged). Running the tool twice on one glb moves an arm by up to 5 deg (the
hand stays put), so run it once, on the source clips. Clips baked before this
need a re-bake from their source.

What the helper weights add on their own is **marginal**. "Before" here keeps
the roll sharing and folds only the helper weights back: elbow frames flagged
272 -> 240, worst elbow ring 0.33 -> 0.37 (left) and 0.39 -> 0.43 (right),
knee frames 543 -> 508, wrists flat (55 -> 57 frames, worst ring
0.53 -> 0.55), and `melee_hook` f4 left elbow 0.59 -> 0.56. At the game camera
the before and after are hard to tell apart; most of the first run's gain came
from the roll sharing. LowerArm roll now stays at its 90 deg budget (was 96).
Board: project files `art/joint_helpers_game_camera_before_after.png`.

Re-run on the current **beardless** hero (21 Dec, PR 61 head 5541ec5: no
beard, new face, full-finger hands), with its meshes swapped into the same
82-clip glb (rest bones agree within 5 mm). The helpers do more on this mesh
than on the bearded one: `melee_hook` f4 left elbow 0.52 -> 0.60, `roll` f10
0.29 -> 0.43, `bow_release` f2 right elbow 0.41 -> 0.48; elbow frames flagged
166 -> 111 (left) and 119 -> 110 (right), knees 285 -> 275 and 213 -> 206;
wrists and hips unchanged. The shoulder is still the worst joint (0.12 both
sides, `sword_a_rec` f6 and `dash_sword` f6, 220-298 frames flagged) and the
`bow_release` forearm still passes through the hair at the back of the head
(#101). Board: project files
`art/joint_helpers_game_camera_before_after_beardless.png`.

Shoulder helpers (26 Dec, #101): `half_joints.py` now also adds three helpers
per shoulder (see the rig standard). Same clips glb (76 clips, 1,141 frames
sampled; the six `grip_` clips are skipped), castaway of PR #61 before and after:

| | Before | After |
| --- | --- | --- |
| Worst shoulder ring, left / right | 0.17 / 0.11 | 0.44 / 0.38 |
| Shoulder frames flagged, left / right | 286 / 298 | 125 / 156 |
| Worst elbow ring, left / right | 0.36 / 0.44 | 0.36 / 0.44 |
| Elbow frames flagged, left / right | 108 / 100 | 108 / 102 |
| Skin through rags, mean / worst vertices a frame | 17.4 / 62 | 12.8 / 30 |

A few frames got worse: 18 or so left-shoulder frames are newly flagged (worst
`sword_c_heavy_targe` f8), and see the open items in the rig standard. The ring
also reads the inside of the shirt, which now sits 6 mm nearer the arm.

At the game camera the difference is small; it shows close up and in the
sleeve's outline. Board and films: project files `art/shoulder_helpers/`.
After a new `emberfall_castaway.glb`, rebuild the merged one from it (`merge_kit.merge_skinned`).

`deform_check.py --show clip:frame:Joint,...` renders chosen frames for
before/after pairs.

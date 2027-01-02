# The Wrack Mother's lair (Act 1, zone 3): level plan

![Wrack Mother's lair level plan](plan_layout.png)

The image is drawn by code from the layout data (`python3 tools/world/levels/zone_plan.py data/world/levels/act1/wrack_mothers_lair.json plan_layout.png`), so every size and position here is the one the game uses. North is up, the grid is 10 m, and the blue diamond shows one screen at the game camera (32 x 31 m of ground). The layout is written by `tools/world/levels/layouts/act1_wrack_mothers_lair.py`; edit that, then run it.

## What the zone is

The act's last zone and its boss. The hero leaves Ballywrack by the cliff stair and follows a shelf of black basalt under the cliff, along a shore where a whole fleet died. The road runs through the broken back of a queen's ship, over a gully on the wreckers' plank, and through **the Muster**, where drowned Lady Aoife still draws up her ships and figureheads in ranks. A causeway leads out to the skerry of the monks who kept the light. The last warm fire of the act burns there. Then the ground goes under water, the lights turn green, and the hero wades up the gully into the torn foot of the dead lighthouse, where the Wrack Mother is.

## References (named first)

1. **Lair packs** `2026-12-20-act1-wrack-mothers-lair` (PR 108) and `2026-12-21-act1-wrack-mothers-lair-the-nest` (PR 117): the round tower on a basalt point with its seaward foot torn open, the flooded approach, the flooded vault, the hoard on a bank of wrack, skulls in rows, a ship cast off like a shell.
2. **M on PR 108** (21 Dec): the environment "looks really cool", especially the water reflection, sky and rain; a looming landmark at the end of a long approach. Bosses are a minor element of zone work, so the Wrack Mother herself is a stand-in here.
3. **Real places**: Hook Head (a squat medieval light tower kept by monks, vaulted inside), Fair Head and the Antrim shore (basalt columns), Streedagh (three ships of 1588 broken on one strand), Skellig (corbelled stone cells).
4. **Bestiary, Act 1** (PR 50) for the rosters, and **story.md** for the Wrack Mother and Lady Aoife.
5. **M's level rules** (21 Dec): one way through, no backtracking; every light has a visible source; water reflection, particles and ambient colour in every zone.

## Size

- Bounds are 276 x 244 m. Walkable ground is about 3,930 m² (6%); the rest is sea, cliff and broken columns.
- One route, **316 m** from the spawn to the exit. No ground lies more than 12 m off it (limit 15).
- **18 pack markers, 73 mobs** (23 per 100 m, inside the 18 to 40 band): 11 normal, 2 rare, 1 elite (Barnacle Hulk), 1 neutral (gulls), 2 ambushers (Grey Seals) and the boss. The widest stretch with no pack is 28 m.
- It is shorter than the Drowned Strand (453 m) on purpose: it is a boss zone, and players will come back to it to farm.
- At 6 m/s the run is about 53 seconds end to end. A first clear should take 6 to 8 minutes with the boss (an estimate; nobody has played it).

## The route

| # | Space | Size | What happens | From the references |
| --- | --- | --- | --- | --- |
| 1 | **Cliff stair** (entrance, player spawn) | 6 m wide, 6.6 m down to 1.5 m | A calm start under the foot of Ballywrack's stair gate: the stem and sternpost of a wrecked galley bound together over the way, a bell and two lanterns (`beacon_gate.gd`, the same gate as in town) | Ballywrack's exit |
| 2 | **Wreckers' landing** | 28 x 19 m | Ballywrack's salvage, left in a hurry: half a ship still up on the slip where they were breaking her (`slip_hull`), her cargo sorted beside her, a hoist with casks still swinging in its net, a plank half sawn, a gun lashed on a sledge, a sail shelter with its fire cold, a last lantern. 4 Sluagh Wretches (pack 1) | Ballywrack pack |
| 3 | **Shelf way** | 6-7 m | A minke whale torn open on the bank (`shelf_whale`); 2 Shellback Crabs among cast shells (pack 2) | Fair Head |
| 4 | **Tide pools** | 28 x 21 m | Two pools split the fight into lanes: Wretches and Oarsmen (pack 3), a Merrow (rare, pack 4) | pack 01: wet shelf |
| 5 | **Broken ship** | **4.2 m gap** | The road runs through her back: the stern on the cliff side with its decks open, the bow going down into the surf. 4 Oarsmen hold the gap (pack 5), 5 Wretches wait behind (pack 6) | Streedagh |
| 6 | **Wreckers' plank** | **2.0 m deck, 10.3 m long** | The only crossing of the sea-cave gully, bedded into each bank so nobody trips on its side; a Grey Seal waits beside it (pack 7) | pack 01: flooded gully |
| 7 | **The Muster** | 36 x 26 m | Ships drawn up keel-up, painted figureheads in two files, a ship's bell, the admiral's banner, green corpse-lights. Guard, crabs and rear ranks (packs 8, 10, 11) round the **Barnacle Hulk** (elite, pack 9) | Lady Aoife's fleet |
| 8 | **Drowned causeway** | **4.2 m** | Sea on both sides; a Grey Seal (pack 12), 4 Oarsmen at the far end (pack 13) | long approach |
| 9 | **Monks' skerry** (WAYPOINT and save) | 22 x 20 m | A corbelled cell with a rushlight inside, an iron cresset somebody still feeds, grass. Gulls lift off (neutral, pack 14) | Skellig, Hook Head's monks |
| 10 | **Flooded gully** | 6-7.5 m, ankle deep | The bones of a great whale along the bank, a corpse-light in the lee of its skull; a door of wreck to walk in through at the mouth. Wretches (pack 15), Crabs (pack 16), a mixed rare pack at the mouth (pack 17) | pack 01 |
| 11 | **Breach arena** (BOSS) | **36 x 30 m**, ankle deep | The Wrack Mother (pack 18) in front of the torn tower, inside a wall of ships she has dragged round her | pack 02 |
| 12 | **Flooded vault** | 13 m across | After her death: dusk falling through the broken vault, the hoard, the ship she outgrew along the north wall, and her egg cases in the lee of the breach | pack 03 |
| 13 | **Mural stair** (EXIT) | 1.5 m door | Up inside the wall toward the beacon; leads to `act2_slieve_morne` | pack 03 |

## The boss arena

- `Markers/BossArena` (group `zone_boss_arena`) carries the boss's pack id and the arena's radii. `Markers/Exit` carries `opens_after: p18_wrack_mother`. Nothing reads them yet (PLACEHOLDER).
- The floor is flat and clear in the middle; fallen masonry, guns and shells lie only at the edge, so nothing solid stands where she turns.
- **What she has left there** (PROPOSED, for Story and Design): a claw she cast, longer than a man, on the west side; three nest banks of ship's timber, wrack and bone along the foot of the tower; and the lighthouse's iron fire basket, fallen from the top. All stand at the arena's edge. In the vault behind her lie six **egg cases** (PROPOSED for Story): the mermaid's purses of any Irish beach, as long as a child, two of them split and empty.
- **The nest wall** (`lair_arena.gd`, PROPOSED for Story): what she has built round the arena from the fleet. Two banks of broken hulls, spars and sails, a galley's prow on the west and the stern of a greater ship on the east, the cast legs of her own moults, and two clutches of eggs in the lee. It follows `nest_walls` in the layout, with `nest_gaps` where the way goes through. It rises only on the up-screen sides and keeps outside the arena's ring.
- No other pack stands inside the arena, and the waypoint is about 70 m back down a cleared route.
- She has no lair behind her to backtrack to: the vault is on the way out.

## Camera rule

The game camera looks north-west. The cliff, the ship's stern, the monks' cell and the lighthouse stand on the north and west side of the floor they belong to. On the south and east side the columns are held to about knee height near the route. The tower's breach faces the camera, so the player sees into the vault through the opening. The zone test sends rays from every fight, the arena and the whole route to the camera.

## Mood and graphical ambience

- **Light** has three kinds, each with a source in view. Warm: the stair's lanterns, a lantern at the landing, the cresset and the monks' rushlight. Green: six ship's stern lanterns burning corpse-light, only on hostile ground. Cold: dusk down the tower's throat.
- **Water**: the Act 1 sea on both sides, still pools, and an ankle-deep sheet over the gully, arena and vault that mirrors the hero, the boss and the lamps, with rain rings.
- **Ground** (`basalt_shelf` shader): one basalt pavement from the stair to the tower. The columns are planed nearly level where people walk, each its own grey, with silt in the joints and a few sunk ones filled with shingle or rain. Weed grows out of the joints, and turf keeps to the skerry, with the monks' path worn through it. The standing columns (`basalt_column`) come from the same field (`basalt_field.gd`), which `lair_rock.gd` hands to the shader as a small picture, so the floor climbs into them without a seam. The floor is paler and calmer than the banks on purpose, so the hero and the fight stand out.
- **Shell** (`shell_beds`, PROPOSED for Story: what she leaves where she feeds) runs up the gully, across the arena and in a trodden trail through the breach to her nest. It is fine grit, with whole shells left only along its edge, so nothing busy lies behind the hero. The same pale layer is the shingle ballast that spilled from the broken ship.
- **Banks**: the columns stand in uneven blocks with ledges, leaning groups and coves of sea-rounded boulders (`lair_rock.gd`), because evenly mixed heights read as a tiled fence.
- **Tower** (`tower_ashlar` shader): dressed courses laid round the drum, old lime harling flaking off them, rain and algae streaks, and a rubble core where she tore the foot open.
- **Ships** (`lair_fleet.gd`) are built of the Drowned Strand's timber, board by board. The queen's ship lies with her decks torn open over the road, her stern castle and its rail still up, her mast down across the shelf with a cloth of the course on it, and her ballast black in the hold. Her bow is stripped to the frames, with ballast stones, beams and kelp in it. The Muster's galleys lie keel-up as crews stored them for winter, each under a weighted net and shored at the sides, with a hole stove in the bottom.
- **Everything he walks round stops him**: both halves of the ship, her fallen mast, the galleys, the hoist, the shelter, the sledge, the saw horse and the oar rack are solid. `keep_off` in the layout takes scraps of floor behind them off the walkable ground. No prop stands so close to the rock or to another that a Leap could drop him behind it with no gap of 1.1 m to leave by (`ZoneRoute.tight_pockets`).
- **What the sea left**: bronze guns, a ship's bell, cast crab shells and skulls are modelled as themselves, no longer as blocks. The Muster's figureheads are carved women on their ship's stems (PROPOSED, for Story).
- **Weather**: the Act 1 storm with rain, low mist, embers, drips in the vault. Climate `cold_coast`.

## Known gaps (PLACEHOLDER)

Tracked in issue #183, and #125 for shared systems.

- **The Wrack Mother** has no model, moves or arena logic; the preview shows a dark hump of her size. The arena size is a proposal for Design.
- **The exit** does not lock, and the arena does not close behind the hero.
- **Story**: the wreckers' landing (and that its people left in the middle of their work), the Muster, the monks' skerry, the gate with its bell, both whales, the nest wall and the egg clutches are proposals. The way from the beacon stair to Slieve Morne needs a line from Story.
- **Look**: every prop is modelled in code, so they hold at the game camera and not in a close-up. The queen's sail hangs rather straight, the moulted hull is mostly ribs, the landing's south half is still plain, the nest wall shows only at the edges of the picture from the middle of the arena, the great whale's skull is a little like a bird's, and big fields of columns can still look regular from above.
- **The tower cannot be seen from far off.** The fixed camera shows about 10 m of height, so the long view of the lighthouse in the concept pack does not happen in play.
- **Readable fights**: every fight is measured for the mobs (`mob_contrast.json`) and for the hero (`hero_contrast.json`, also every 10 m between the fights), and the zone test holds both. The weakest spot on the way is 290 m, in the shade of the nest wall before the breach: 8.4 L* of the 8 asked, with his own light off. Weed and the ribs of both whales are kept off the way for the same reason (`shell_beds`, `keep_off`).
- **Draw load** is measured per view in `draw_load.json` and held by the zone test. **Frame rate** is not measured on the minimum spec; cloud machines have no GPU.

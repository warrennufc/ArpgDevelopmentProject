# Rathsolas (Act 4, zone 1): level plan

The walled capital where the star fell. This zone runs one way through (README, "One way through"): the old road outside the walls through a burned camp, in by the gate or the breach (a fork that rejoins on the High Street), up the burned High Street to the market square, west through the Butter Slip and the alchemists' yard, along Abbey Street to the cathedral close, through the bell yard and into the star-glass crater. It is the Solasi (Mage) people's act, ruled by Iseult the Black Queen's court.

- Layout data: [`data/world/levels/act4/rathsolas.json`](../../../../../data/world/levels/act4/rathsolas.json) (hand-written)
- Scene: `scenes/zones/act4/rathsolas.tscn`, built by `tools/world/levels/build_zone.gd` with its own dresser `tools/world/levels/dress_rathsolas.gd` (+ `rathsolas_field.gd`, `field_kit.gd`) on top of the Act 4 city dresser `dress_city.gd` (+ `city_houses.gd`, `city_landmarks.gd`, `city_star_glass.gd`, `city_fire.gd`, `city_kit.gd`); the landmarks past the square are in `city_alchemists.gd`, `city_cathedral.gd`, `city_graveyard.gd` (on `city_carving.gd`) and `city_bell_tower.gd`
- Shared contract: [../../README.md](../../README.md)
- Smoke tests: `tests/unit/test_zone_rathsolas.gd`, `tests/unit/test_rathsolas_approach.gd`, and one for each landmark past the square: `test_rathsolas_{alchemists,cathedral,graveyard,bell_tower}.gd`
- PLACEHOLDER gaps: issue #134 (this zone), #125 (shared waypoint, spawner, zone loading, mob stand-ins)

![Rathsolas level plan](plan_layout.png)

## References

- **Concept packs** (the main references): [the road to the gate and the breach](../../../../art/inspiration/2026-12-20-act4-rathsolas-approach/notes.md) (PR #104) and [the High Street and the market cross](../../../../art/inspiration/2026-12-21-act4-rathsolas-high-street/notes.md) (PR #116). Finals are in project files `art/inspiration/act4/`.
- **Real places** (see [act4-rathsolas.md](../../../../art/inspiration/reference/act4-rathsolas.md)): the barbican at St Laurence's Gate, Drogheda; the curtain walls and mural towers at Athenry and Fethard; the Kilkenny slips (the Butter Slip); the market cross at Athenry; Lynch's Castle (urban tower house); the cagework houses of Drogheda; the round tower and roofless cathedral at St Canice's, Kilkenny.
- **Story and bestiary**: the star struck the city and the star-glass grew where it fell. The streets burned (Ash Wretches, Ash Hounds). Gutter Rats pour from rubble, the Dullahan's death coach runs the main avenue and plaza, the Bean Si keens from balconies, Glass Alchemists hold the alchemists' halls, the Bell-carrier holds the fallen bell tower, Shardbound holds the shard fields, and Lantern Moths gather at shards (project memory `story.md`, `creatures.md`, PR #50).
- **What we match**: from outside, a long wall line with one gate (east drum broken) and a breach to its right. Inside, a 9 m High Street climbing about 5% to a square of 26 x 27 m with the cross a little off-centre. Gable-fronted stone houses with lime render in ochre, bone, rose and grey. Madder, woad and saffron cloth, night-blue and gilt banners. Orange only where something burns, and the star-glass dark with cold veins.

## Size and flow

Re-laid on 2026-12-21 for M's linear-layout rule (no backtracking, no dead-end side branches). The first build (PR #135) had four dead ends (the burned camp, the breach field, the alchemists' yard and the bell yard, 53 to 84 m deep) and eight packs off the route; the audit is in [linear-audit.md](../../linear-audit.md). `zone_plan.py` now passes with no DEAD ENDS, PACK OFF ROUTE, PACK GAP or MOB DENSITY line.

| | |
| --- | --- |
| Bounds | 310 x 310 m (x -10..300, y -20..290), so the void never shows at the camera |
| Route | 467 m entrance to exit on the plan grid (geodesic), ~440 m on the navmesh, about 14 screens |
| Side branches | none. One fork that rejoins: gate arm ~92 m, breach arm ~109 m (18% longer, limit about a third) |
| Deepest ground off the route | 14 m (the far corners of the big clearings; limit 15) |
| Packs | 22 packs, 108 mobs (incl. 6 neutral Lantern Moths): 3 elite, 2 rare, 4 ambusher. 23 mobs per 100 m (band 18-40), widest gap between packs 35 m (limit 45) |
| Waypoint + save | market square, by the brazier: Act 4's stone lantern pillar, the same one as in the Hospice (about 230 m along the route, near the middle) |
| Exit | the crater's north-east lip, to the Hospice of the Last Lantern (`act4_hospice_last_lantern`) |

One screen at the game camera shows about 32 x 31 m of ground. Streets are 6 to 9 m wide and the squares and yards are 16 to 36 m across, about one screen each. The chokepoints are where packs bunch up: the gate passage (3.2 m), the causeway (5 m), the breach rubble (6 m) and the Butter Slip (2.6 m).

## Areas, in order

1. **The road rise and the burned camp** (packs 1, 3). The old cobbled road comes down off a rise past a leaning high cross into the refugees' camp, burned out across the road with its embers still alive (rare pack). The road runs straight through it, so the rare fight is on the way.
2. **The gallows field** (pack 2). A cart dropped on its axle with its load burned to embers, the shrouded dead on a door used as a bier, and past the field a gibbet with its cage beside the road. Winter grass, dead bracken and bare thorn trees. The city's three-legged gallows stands on its mound on the west side of the fight, as cover.
3. **The causeway foot: the fork** (pack 4). The wet fosse runs in front of the whole south wall. Two ways in, both leading forward:
   - **The gate**: the causeway (5 m) to the barbican, two drum towers (the east one broken), the portcullis jammed half up and a 3.2 m passage, the Black Queen's banner on the west drum. Then the **gate yard** (pack 7) and the lower High Street (pack 8).
   - **The breach**: along the **fosse bank** (pack 5) to the breach field, over the rubble mound that fills the ditch where the curtain is broken through (pack 6, Gutter Rats pour from the rubble), and up **Tanners' Lane** (pack 9), a parallel lane that rejoins the High Street below the woad stall.
4. **The upper High Street** (pack 10). Gable-fronted houses line both sides. On the far (north and west) side they stand to full height: roofed, burned with charred rafters, jettied timber fronts, the odd tower house. On the camera side they are cut down to gutted shells and stubs, so nothing hides the fight. Three houses burn, with glowing windows, flames and smoke.
5. **The market square** (packs 11, 12; waypoint). The cross on its stepped base, covered in votive candles, gives cover against the **Dullahan**'s line charge (elite). Around it: the windlass well, the pillory, stalls (one smashed by the coach), the brazier and the waypoint. The tholsel stands on the north side, with a fire in its arcade and the Bean Si's pack in front of it. Abbey Street's old mouth off the square's north-east corner is burned in, so the only way on is the slip.
6. **The Butter Slip and the alchemists' yard** (packs 13, 14). A 2.6 m stepped slip west off the square (Gutter Rats ambush) opens into the yard in front of the burned Solasi alchemists' hall (rare Glass Alchemists). The route turns at the hall door and leaves by the yard's east side.
7. **Abbey Street** (packs 17, 22, 15). From the alchemists' yard the street climbs east behind the tholsel to the cathedral close, with three packs along it (Ash Hounds, then Glass Alchemists with Ash Wretches, then Ash Wretches at the top).
8. **The cathedral close** (pack 18). Grass and grave slabs, the roofless cathedral with lancets, buttresses and a crossing tower on the north side, and the round tower with its conical cap to the west. Star-glass splinters thicken toward the bell yard.
9. **Bell Lane and the bell yard** (pack 16). A short lane off the close's east side drops into the yard under the fallen bell tower, its stump standing at the back of the yard (behind the fight, so it never hides it) and the cracked bell lying in it as cover. The elite Bell-carrier holds the way to the star-glass.
10. **The glass road and the star-glass crater** (packs 19, 20, 21). Gutter Rats ambush on the glass road, then the sunken, scorched bowl, about 36 x 28 m with a shard field. Five cover crystals have colliders and navmesh holes, and the elite Shardbound fights here. The great star-glass mass rises behind it on the north side and is the act's landmark. The exit climbs out of the north-east lip.

## The country before the gate

Before this pass the fields were bare ground with a few props. They are now a farmed and fled-from suburb (layout `city.approach`; every placement PROPOSED, for Story):

- **Field walls** in uneven dry stone, fallen in places, that frame the road without closing it.
- **Seven burnt cabins** of the "Irishtown" kind that stood outside medieval Irish town walls: rendered clay on a stone footing, cruck couples, a fallen straw roof.
- **The gallows** (`gallows`, on the floor: a hole in the navmesh and a collider), the cart, the shrouded dead on their biers, the leaning wayside cross and the refugees' burnt shelters, all remodelled.
- **What was dropped** on the verge: sacks, a chest, a blanket roll, casks.
- **The wet ditch** has a stone lining on the town side and round its ends. It is one straight ditch now, and holds water to its end by the breach (`pool_bed`).
- **The breach** is a mound: earth and lime from the wall's core, stones from gravel up to half a metre, and a few lumps still mortared.
- **Planting**: two grasses, tussocks, rushes by the water, bracken, seed stalks, bramble, ivy on the curtain wall, thorn trees and pollard willows. In town, ash weeds and dock on the empty plots, with kale beds, low walls and wrecked sheds behind the houses.
- **Bare earth** has pebbles, straw and hoof dents (`earth_detail` in `city_ground.gdshader`, 0 in every other zone, so they look as they did).
- **The old road** thins out stone by stone at its edges and ends, instead of stopping like a mat.

Nothing without a collider may stand on the walked floor: `test_rathsolas_approach.gd` measures each piece against the navmesh. It also holds the waypoint stone, which the navmesh used to run through.

## Walls and awnings (Rathsolas and the Queen's Rath)

The ring walls, the mural towers and the round gate towers are laid by one tool, `tools/world/levels/city_walls.gd`:

- **One unbroken run.** A wall is mitred at every bend and has no end faces inside it. The old one was a row of 2 m boxes, whose dark sides showed as black joints all along the top.
- **Whole**, it carries a flagged wall-walk, a kerb on the town side and a breast wall with stepped Irish merlons under pale coping slabs on the field side (references: Cahir, Kilmallock).
- **Broken**, it goes down course by course (0.44 m, the course the stone shader draws), never more than two at a time. The squared stones of both faces still lie in their beds and the rubble core is sunk between them (references: the broken town walls of Fethard and Athenry). `broken_ends` in the layout says which end was thrown down.
- **The camera rule still decides every height** (`cap_at`), so the new walls stand where the old ones did.
- **Awnings** (`city_cloth.gd`) are sewn breadths that sag between their poles, with a tongued valance and scorched hems; some have a torn corner. They were flat boards.

`test_city_walls.gd` holds the joints, the camera rule, the broken ends, the closed towers and the hang of the cloth. The Solasi quarter and the Hospice share these tools and take the new walls at their next rebuild; until then they keep the old ones.

## Houses with real doors and windows (Rathsolas and the Solasi quarter)

Openings used to be flat squares laid on the wall, so a burning house looked like orange paper stuck to stone (Game Director on PR #360). Now they are cut:

- `city_facade.gd` lays a wall and cuts its openings through it, with jambs, sill and soffit as deep as the wall (0.55 m). Where the wall is broken off over a window, the window stands open to the sky; nothing of the lost wall hangs over the gap, and the broken edge shows bare stone, not plaster.
- `city_rooms.gd` fills them: a burning room behind iron bars, a burned shutter or door and a fallen lintel, a barred door and boarded shop front where people locked up and fled, a dark room elsewhere.
- **The fire lights its own wall.** The front of a burning house is a surface of its own (`city_stone_lit.gdshader`). Its UV holds how strongly the fire lights each spot and how thick the soot over it lies, so the stones themselves glow at the jambs, fade within a metre and breathe with the flames.
- **No burning window draws a sign.** A few dark strokes against the fire always read as one: a post with a bar over it was a church cross (Game Director on PR #389), one post with a stump an L, two with a fallen bar an N (on PR #424). A burning window now has either a close row of iron bars, all whole with nothing across them, or the ragged foot of a burned shutter from jamb to jamb; a burned door leaves the same ragged edge, and a very low window has nothing. A cold window has a plain mullion. `test_city_facade.gd` rolls forty windows and looks.
- **No two side windows are alike**: a squat one for the store below, a tall one for the room over it, not in line, and three in ten of the lower ones walled up (`_side_openings` in `city_houses.gd`). The windows of a jettied floor stand between its timbers, each on a sill, not behind them.
- The alchemists' hall and the tholsel use the same two tools. Furnace mouths, tower doors and the cathedral keep flat openings.
- The layout sets `city.own_seeds`, so an edit rebuilds only what is near it. That dealt the houses once more; `city.alight` names five houses that must burn, so the streets keep their firelight.
- **A brazier at the causeway gate** (`gate_brazier`) burns up-screen of the way in, where the hero stood grey on grey (Game Director on PR #347). In the lane from the square to the Butter Slip a new house stood in his light, so the setts there are paler and a street fire burns in the ruin on its west side.

## Camera rule

The fixed camera looks north-west from the south-east, so anything of height H hides ground for 1.41 H behind it. The dresser caps every wall, tower, house and crystal by its clearance to the nearest walkable floor along the view direction (`cap_at`). That is why the far side of every street stands tall and the camera side is ruined low, and why the tallest star-glass grows at the back of the crater. `test_no_building_hides_a_fight` checks the result on the built meshes: rays from the ground of every pack toward the camera, at most 15% of them blocked.

## Lighting and weather

Cold, smoky dusk (climate `ruined_city`: fog, 7 °C). A low, cold sun comes from the west, through smoke, so far walls cast soft edges (`light_angular_distance`, in all four Act 4 zones); hard ones lay across the gate yard like a cut-out sheet. Everything warm comes from a fire the player can see (M, 2026-12-21), built by `tools/world/levels/city_fire.gd`:

- **Burning houses** light the street from in front of their openings, never from inside the shell, whose walls would swallow the light. Flames stand over the wall tops, the openings show fire inside, and an underlit smoke column rises behind.
- **Street fires** (`city.street_fires` in the layout, `[x, y, radius]`): 24 heaps of burning rafters, just off the floor at the edge of the route, about one per screen, so the way on is always warm.
- **Smouldering houses** (one in five) give a low red light on the sill and the setts.
- The brazier, tholsel arcade, cart, camp and cross candles keep their own small lamps.

Every lamp names its source (`why`), flickers through one baked animation, and fades out off screen. At most 6 fire lamps cast shadows, plus the star-glass. Cold blue-white light comes only from the star-glass: the great mass, the shards, and the cracks that split the ground round the crater (`city_ground.gdshader`, `star_center` and `star_radii`). Rain lies in the streets before every fire and light, and mirrors it (see "Wet streets" below). Falling ash covers every street, with star-glass motes and lantern moths near the crater.

## Materials

| Shader (`assets/shaders/world/`) | What it draws |
| --- | --- |
| `city_stone` | Rubble walls brought to uneven courses, lime render fallen off in patches, lapped slates with gaps, the bare face of a single fallen block |
| `city_ground` | Hand-laid cobbles of uneven size, the gutter and the cart ruts (see below), dark standing water in the hollows, scorched earth, the glowing cracks round the star, highlights with the true eye of the fixed camera |
| `city_mirror` | A second, additive pass over the ground and open water: what the water reflects |
| `city_flame_mirror` | The image of one flame in the wet street in front of it |
| `city_water` | The fosse: silty edge, ash scum, wind ripple or a current (`flow`) |
| `city_flame`, `city_fire`, `fire_glow` | Open flames, fire seen inside a house and coals, the halo in the smoke (`fire_glow` is shared with Act 1) |
| `star_glass` | Dark crystal with thin cold veins |

## Streets laid by hand (all four Act 4 zones)

The setts used to be one rounded stone repeated in rows, which read as fish scales. References: the cobbles of Elm Hill in Norwich, the Shambles in York for a street that drains to its middle, and the wheel ruts worn into the paving of Pompeii.

- **No two stones alike.** `city_ground.gdshader` draws rounded cobbles of uneven size and outline, mostly limestone, with some brown sandstone and blue calp among them. Where feet pass, grit fills the joints, and the kinds differ in colour but not in how light they are, so the hero's outline stays clear.
- **The kennel.** An open gutter runs down the middle of the streets named in `city.kennels`, with two cart ruts beside it. Pale kerbstones of uneven size line it, a few sunk or gone; the bed is wide here and choked there, and the dirty water in it comes and goes; flags bridge it in places, no two bridges as long. It wanders a little and breaks up at both ends. `city_streets.gd` works out where the street runs, `build_zone.gd` bakes that into the ground (`terrain_custom`) and `city_ground.gdshader` lays the stones. Where a gutter must not follow a whole path, the layout gives it a line of its own in `city.drains`: in the Hospice it runs from the Dusk Gate to the kitchen yard and stays out of the lantern court. It is only drawn: the floor stays flat, and nothing blocks a walker or a mob. PROPOSED, for Design and Story.
- **Fallen stone lies in heaps** at the foot of broken walls, small stones round a few big ones, each darker at its foot, instead of blocks strewn evenly over the street.
- `test_city_streets.gd` holds the gutter to the middle of its street and checks that it is in the built ground.

## Wet streets (all four Act 4 zones)

M asked for water reflections in every zone (2026-12-21). `tools/world/levels/city_wet.gd` does it in two parts:

- **What stands on the street** (windows, the Binding Lens, lamps, walls, the hero): `city_mirror` walks a mirrored ray up the screen. Godot's own screen-space reflections find next to nothing under the orthographic camera.
- **Flames** are see-through, so they are missing from the picture that pass reads. Each low flame by a paved street gets its own image laid on the ground: the camera angle is fixed, so it always falls straight down the screen, 1.41 m of ground per metre of height.

Where the water lies is art-directed: `dress_city.gd` (`_light_hollows`) bakes wetness into the ground at the spot where each fire, lamp or star-glass shows its image. `puddle_level` sets how dry the rest of a zone is.

## Readable fights (Rathsolas, the Solasi quarter, the Queen's Rath)

Eleven of the act's 65 packs stood dark on dark ground. `mob_contrast.gd` measures each one ([mob_contrast.json](mob_contrast.json) in every zone's folder; PROPOSED limits: ground at least 5 L* lighter than the dark stand-ins, 45% of their outline showing). `test_act4_readable_fights.gd` holds every pack to it.

- **Ash fall** (layout `city.ash_fall`, pack id to amount 0 to 1): pale ash trodden into the paving round a pack, out to its radius plus 7 m. It fills the joints and soaks up the rain, so no dark puddle lies under that fight. Lighten the ground this way before reaching for more lamps, which light the mobs too.
- **The worn way** (layout `city.trodden`): boots have worn the setts pale down the middle of the path and round every pack, and packed the joints with grit. Worn ground is flatter, drier and calmer than the paving beside it, so the hero's outline is not lost in stone joints or wet shine (issue #214). `mob_contrast.gd --hero` measures him at every pack ([hero_contrast.json](hero_contrast.json); PROPOSED limits: 8 L* apart from the ground, 60% of his outline showing). His number moves by up to about 7 L* between runs as the fires beside him flicker, and the first pack measured in a run is not reliable (the renderer is still settling), so aim well above the limit and put a throwaway pack first when checking one fight.
- **All the way, not only at the fights** (layout `city.walked` and `city.pale_spots`). The shortest way through cuts every corner and hugs the walls, so the pale line now follows the feet, not the middle of the street. The hero is measured every 10 m of the way in all four zones, and before the Hospice's keepers, 208 places with the fights. `test_act4_readable_way.gd` holds them.
- **The open road has no hard black rim.** Streets keep a verge of dark stone, but on the causeway that verge drew a black line round the paving. South of the town (`open_road_from` in `city_ground.gdshader`) the outer setts lie sunk in the earth instead, and everywhere the paving now breaks up stone by stone at its edge.
- **The gate opens.** The hero used to vanish under the barbican. All of it but the west drum and pier now sinks to a broken edge about 1 m high while he is under it or just past it, with its rubble core showing where it is cut, and it keeps its whole shadow.
- **The upper high street is clear.** What read as a pale, half see-through wall was a house mirrored in a puddle under the fight. Ash now soaks that puddle up, and one fire's haze is lower.
- **Cold light behind the fight** is what lifts the last dark ones: it lights the ground, not his front. In Rathsolas that is star-glass splinters on the crater's west rim, in the alchemists' yard and behind the fallen bell (placement PROPOSED, for Story); in the Solasi quarter and the Queen's Rath it is mostly street lamps lit again.

- **No dark gap on the way**: `way_ground.json` reads the ground at every metre: 6 of 441 are darker than lightness 42, from 15. Left are the barbican's jamb at 125 m and the fallen crystal at 397 m.
- **Measured again for the soldier hero.** He measures about 2 L* lighter than the hero the earlier reports were made with, so several places had slipped under the limit without any report going stale (the hash covers the zone, not the hero). The gallows, the breach, the close, the glass road and the crater floor are paler for it, two star-glass lights stand behind him by the glass road and the crater's way out, and the splinters he used to walk through at the close's exit moved off the way.
- **Whichever way he faces** (all four Act 4 zones, #291). His front is pale and his back is dark, so one picture of him says little. Every spot is now measured with him facing 0, 90, 180 and 270 degrees, and the reports keep the worst of the four (`by_facing` lists all). One spot reads 1 to 2 L* apart from run to run (his idle pose, the flicker of the fires), so aim for 10, not 8. Most spots were read at half the frame round him at the same scale, which agrees with the full frame to about that much.
- **Nothing that glows hangs in front of him.** A halo, lit fog or smoke between the camera and the street lightens him as much as the ground, and no paler ground wins that back. `city_fire.gd` now caps each halo where it crosses the walked line, lets fires nearer the camera than the way light the ground but hardly the fog, and thins their smoke. Fires that must light him stand north-west of him, behind him on screen. `test_act4_hero_not_in_the_haze.gd` holds all three.
- After any rebuild, re-run `mob_contrast.gd` (with and without `--hero`) and `zone_load.gd`: the reports carry a hash of the built zone, and the tests fail when one is stale.

## Star-glass and rubble

Crystals (`city_kit.gd` `crystal`, `star_glass.gdshader`) have six uneven faces that end at different heights and a point off centre, worn light along their edges, and straight fractures lit in runs. Plain glass (globes, the garden's fruit, the kneeling court) burns white only near full vertex red. Rubble is square-cut blocks, most with a corner knocked off.

## The landmarks past the square

The five places the second half of the walk is built on were stand-ins: blocks with a texture. They are now real buildings, each with one shape to know it by from the game camera and one thing that happened there. Layout, navmesh, packs and colliders are unchanged; only the landmarks' own meshes were built again. No wall or prop that stands on walked ground was added.

| Place | The shape | What happened |
| --- | --- | --- |
| **The alchemists' hall** | A great copper still on its brick hearth, in an open work hall, with a burst furnace beside it | The furnace burst and its slag ran to the kerb. A second still lies thrown off its hearth; the first still has a fire under it |
| **The cathedral** | The long wall of a roofless nave: traceried windows lit from behind, stepped buttresses, a fallen bay | The star's blast threw one bay outward, and a length of its window arch lies on the heap in one piece. The burned roof still smoulders inside |
| **The round tower** | A tapering drum with a stone cap and a door well above the ground | It stands whole; its wooden stair is gone, only the sockets climb to the door |
| **The graveyard** | One high ringed cross, beside an effigy tomb, a railed plot, leaning headstones and grave slabs set flush in the grass | Fresh graves were being dug and a shrouded body still waits on its trestles; one old slab was prised open |
| **The bell tower and its bell** | The belfry snapped at its second stage, the great cracked bell on its side | The fall laid out in order: wheel, headstock, broken frame, a length of the parapet, a rope across the setts |

- **PROPOSED, for Story:** the alchemists' emblem (a sun with a lens in it), and who was burying the dead and for whom the shrouded body is. Nothing in the zone names them.
- **References.** The concept packs above for shape and colour; real places for how things are built: St Canice's and Kilmallock (nave and door), Ardmore (round tower), Monasterboice and Ahenny (ringed crosses), Jerpoint (tombs), Quin (belfry), the glass furnace near Shinrone. Each file's header says what was taken from which; plans, ruin and carving are ours.
- **Flush graves.** What lies where he walks rises at most 0.1 m (`test_rathsolas_graveyard.gd`), so a fight crosses it freely.
- **Measured** after the build: weakest enemy fight a step of 10.7 (limit 5) in the painted picture; the hero 9.9 at a fight and 8.5 on the way (limit 8) on the plain ground without his own light.
- **The plain and the painted number.** `way_ground.json` and `hero_contrast.json` are read with the painted picture (#465) switched off, because their limits were set on the plain ground (#469). `mob_contrast.json` is read with it on. His numbers fell by about 2 everywhere in the zone, also far from these landmarks, because #465 made his figure lighter.

## Performance

City geometry is merged into one mesh per 20 m chunk (stone, fire, ember and glass materials), and small things (fallen stone, litter, corner stones, window dressings) into a second one on render layer 2, which the lamps leave out of their shadows: a lamp draws all it lights again on every frame somebody moves near it (#362). The sun uses one shadow split over the 62 m the camera sees. All four Act 4 zones do both. So a screen is a few draw calls and off-screen chunks are culled. Foliage is MultiMesh per chunk. Heaviest view measured: 0.96 M triangles (`tanners_lane`; it was 1.23 M) and 1.79 M in a fight with 40 mobs (2.17 M); most draw calls 439 and 472, shadow passes included ([draw_load.json](draw_load.json), written by `zone_load.gd`; held to 1.4 M and 1,100 at rest and 2.5 M and 1,500 in a fight by `test_act4_wet_streets.gd`). Frame rate is not yet measured on the minimum spec (issue #134); the omni lights, transparent flame quads and the mirror pass are the first things to check there.

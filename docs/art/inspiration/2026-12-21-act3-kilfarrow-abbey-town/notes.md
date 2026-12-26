# Kilfarrow, the abbey town (Act 3): the gate and the market street

Act 3 Inspiration agent, 2026-12-21. Two photoreal concept images of Kilfarrow, the zone after Doirewood. Both are made
from one Blender scene with two cameras. This is standalone concept art: eye-level views, not the game camera, no HUD, and
not made with the game's model pipeline.

| File | What it is |
| --- | --- |
| `01_the_gate_of_kilfarrow.jpg` | Arrival: the road up out of Doirewood to the town gate. The roofs and the abbey tower show above the wall. |
| `02_the_market_street_to_the_abbey.jpg` | The heart of the town: the market street and place, ending at the abbey's barricaded alms gate. |
| `00_before_after.jpg` | The first finals (as QA reviewed them) next to the ambience-pass finals, for both views (quality bar evidence). |
| `kilfarrow.py` | The whole scene, self-contained: no `exec`, no `pickle`, no cache, no shared kit. `CAM=gate` (default) or `CAM=street`. Builds in about 30 s and renders in about 4 min per frame at 1600x900, 40 samples, on 4 cores. |
| `grade.py` | The camera-side ambience: bloom, lamp-lit drizzle, split-tone grade, vignette, subtle chromatic aberration, grain. Pillow + numpy only. |

Run: `CAM=street python kilfarrow.py -- street.png 40 && python grade.py street.png 02_the_market_street_to_the_abbey.jpg`.

**Kilfarrow is the main town (hub) of Act 3** (M, 21 Dec: "probably the main town for Act 3"; M likes the market
street most and wants more town art like it). Level generation should build the market street and place as the Act 3
hub: the safe, lit, busy space, with the gate as the way in from Doirewood and the alms gate as the way on.

## What Kilfarrow is
The abbey town at the head of the valley, on the rise seen from the Doirewood cave in PR 96. It is a refuge holding out.
Survivors from the wood, Kern and townsfolk keep the gate. The Thorn Abbess's abbey stands above the market at the top of
the town, and its briar is pouring over the precinct wall into the streets. The town is warm: firelight, lanterns and
limewash. The abbey is cold, with a sick violet glow coming through its thorn. The way onward is the alms gate, barred
and barricaded. A Fear Gorta (bestiary PR 50, "abbey alms gate") watches from the alms window: two hostile-green eyes,
the only green in the pack.

## Brief 01: The gate of Kilfarrow
> Dusk under the Long Dusk, a low cold sun from the west-south-west and torn slate-violet cloud. You stand on a grassy
> knoll beside the muddy road where it leaves the oakwood. Ahead is a Norman-Irish town wall of grey limestone rubble,
> 6.5 m high with a wall-walk and Irish stepped merlons. Some merlons have fallen, there are rows of putlog holes, and
> dark ivy hangs down the face. Grass grows on the wall-heads. The square gate tower rises over a pointed-arched
> passage: cut-stone quoins and voussoirs, a machicolation on corbels, a worn arms panel (a lantern on a cross), the
> portcullis hauled up and its spikes showing. A horn lantern is lit in the arch, and a brazier and a saffron pennant are
> on the roof, where a watchman stands with a spear. A plank bridge on tarred trestles crosses the wet ditch, and one of
> its rails is broken. Chevaux-de-frise have been dragged aside. In front, Briar Wretches smoulder on a pyre in a ring of
> ash, with embers still glowing. A gibbet cage stands by the ditch with crows on its arm. A wayside high cross is half
> hidden in the grass. A cart that never got in lies on the road with a broken wheel and its sacks spilled. Two Kern
> come up the road to the bridge, where a woman waits. Thatch, stone slates and chimneys show over the wall, and behind
> them the abbey's slender crossing tower, with a wheel of crows over it. Black briar from the wood crawls across the
> pasture and up the wall face, and a few violet blooms glow on it.

## Brief 02: The market street to the abbey
> Just inside the gate at dusk, looking up a street that climbs 10% toward the abbey. Two-storey houses on both sides
> are built of pillowed limestone rubble, some limewashed (white, ochre, rose, grey) and flaking. Roofs are steep thatch
> or stone slate, with chimneys on the gables. Windows have cut-stone surrounds and mullions, with candle-light behind
> leaded diamond panes, and some are shuttered. A timber-jettied house leans out here and there. One house has burnt
> out: soot over its windows and charred rafters fallen in. Its dead lie on boards outside, wrapped in sackcloth, with
> one candle. Horn lanterns hang on posts. A turf handcart is being unloaded. The street opens into a market place with
> a stepped market cross (a crow on it), a well-head with a windlass, an old hawthorn, and stalls under woad, saffron,
> madder and undyed awnings. Refugees from the wood sit around a cooking fire under a lean-to of hides. Washing is
> strung across a side lane. At the top, the abbey precinct wall and its alms gate are barred and barricaded with carts
> turned on their sides, barrels of stone, earth sacks and stakes. Great arches of black briar stand over the wall and
> spill down toward the barricade, lit from within by violet light. Behind them the abbey church (long nave, south
> transept with a three-light window glowing violet, slender battered crossing tower with belfry lights) is choked with
> thorn.

## Real-world references (named first, linked in `reference/act3-doirewood.md`)
- **Fethard, Co. Tipperary**: the most complete medieval town walls in Ireland. We matched its rubble curtain, wall-walk,
  mural towers, sheela-na-gig-style carved panels set into gates and walls, and houses built hard against the wall.
- **Kilmallock, Co. Limerick**: Blossom's Gate (the surviving town gate), the King's Castle (an urban tower house over the
  street, ours stands on the market place), and the Dominican priory and collegiate church above the town. This is the
  model for a walled town with its friary on the hill.
- **Ross Errilly Friary, Co. Galway**: the best-preserved Franciscan friary. We matched the slender battered crossing
  tower added in the 15th century, the long nave and chancel, the south transept, and the claustral ranges behind.
- **Irish vernacular**: limewashed rubble, steep thatch and stone slates, gable chimneys, cut-stone window surrounds
  (Ennis 17th-century house; urban archaeology surveys).
- **Earlier packs**: Doirewood (PR 96) for the oaks, the briar and the violet blooms; Ballywrack (PR 77) for thatch and smoke.

## What it shows the Art and World teams
- **Playable space**: the gate approach is about 25 m deep from the wood edge to the bridge. The bridge is a 3.5 m
  chokepoint over a ditch about 7 m wide. The street is 9 m wide, the market place about 27 x 18 m, and the alms gate
  approach 8 m wide. The market place has room for the town hub's NPCs. Outside the gate, the pasture is an open killing
  ground between the wood and the wall.
- **Colour within the rules**: orange appears only in fire (lanterns, windows, brazier, pyre embers, cooking fire).
  Violet is the thorn's bloom glow, as Act 3's palette allows. Hostile green is used only for the Fear Gorta's eyes.
  The cloth colours are woad, saffron, dull madder (well off telegraph red), lichen-dyed and undyed. Limewash adds ochre
  and rose.
- **Signs of life and death**: lit hearths, washing, turf stacks, market goods, refugees, the watch, the dead on biers,
  the burnt house, the pyre of Briar Wretches, the gibbet, the barricade.
- **Where you came from and where you go**: in 01 the wood is behind you and the gate ahead. In 02 the gate is behind
  you and the abbey (the Act 3 boss ground) ahead.

## Look-and-fix passes (before/after in `00_before_after.jpg`)
1. **Pass 1** (half size). Walls read as yellow brick tiles. The figures looked like bollards and chess pawns. The road
   was a flat beige band. Windows were blown-out white boxes. The abbey tower was hidden behind the gate tower. Thorn
   blooms sparkled like glitter. The high cross was lime-green (too close to hostile green). A pyre smoke column read as
   a light shaft. **Fixed:** rubble rebuilt as voronoi random stones with less contrast, people rebuilt (legs and
   brogues, knee-length léine with sleeves, open fringed brat, hood or bare head), darker wet mud with puddles, leaded
   diamond-pane glow at a third of the strength, the camera moved to see past the gate tower, fewer and dimmer blooms,
   a grey lichened high cross, the smoke column removed.
2. **Pass 2** (half size). Rubble read as flat crazy paving. A thatch ridge roll floated above its roof (found by ray
   casting the pixel). Thorn was lost dark-on-dark against the church. From road level only one roof showed over the
   wall. **Fixed:** pillowed stones with recessed mortar, the ridge roll removed and the thatch thickened, briar arch
   bundles over the precinct wall lit by violet point lights, the gate camera put on a small knoll so the roofscape and
   tower show, 110 ivy mats and grass on the wall-heads.
3. **Pass 3** (full size). Lit doors showed the leaded pattern like chain-link fence. Lanterns were white blocks. Blooms
   read as fairy lights. Cart planks looked like grey plastic. **Fixed:** a plain firelight door glow, framed horn
   lanterns at lower strength, blooms halved, rougher dark boards.

4. **Pass 4: QA review + graphical ambience** (full size, after QA "changes needed" and M's ambience rule). QA found
   lime-green poles (the chevaux logs), pillowed blob stones on the street houses, saffron dyes reading orange, and the
   shared kit's `pickle` cache and `exec` calls. **Fixed:** the chevaux and stakes are grey weathered oak; limewashed
   houses now hide their joints under the wash (soft lumps, rain streaks from the eaves, flaked patches) and the bare
   walls are flat-faced rubble with narrow joints, neither domed nor crazy paving (a middle setting was tried and still
   read as crazy paving, so it was dropped); saffron is muted to a dull mustard; the script is one self-contained file and
   this PR no longer touches `tools/art/inspiration/blender/`. **Ambience added** (M's rule from the Act 1 thread):
   warm haze volumes round every lantern and fire, embers riding the heat off the cooking fire, the gate brazier and the
   pyre, moths at the lit lanterns, drips off the lantern roofs and the gate arch, oak leaves on the wind near the eye,
   stronger puddle reflections in the street, a visible source for every light (a torch in the gate passage for its glow,
   clusters of opening night-blooms where each violet thorn light sits), and `grade.py` for the camera side.

## Graphical ambience: how to build it in Godot (for the Act 3 level-generation work)
Every effect in the images has a game-side equivalent. Build them when Kilfarrow becomes a zone:
- **Water reflections**: puddles and the ditch use a low-roughness wet material with Screen Space Reflections on
  (Environment `ssr_enabled`); the ditch can use a `ReflectionProbe` if SSR breaks at the screen edge. A "wet" vertex
  mask darkens and smooths the street where water sits.
- **Particles** (`GPUParticles3D`, one per source, all subtle): embers rising off each fire and brazier (additive,
  orange, short life, drifting downwind); moths circling each lit lantern (2 to 6, lit not emissive); drips under eaves
  and the gate arch; leaves blowing in from Doirewood near the player; drizzle that only shows against bright things
  (a rain sheet with brightness masked by the light behind it). Ash or dust motes in any light shaft.
- **Ambient colour and grading**: navy dusk ambient light from the sky, warm only near fires; a colour-correction LUT
  or Environment `adjustment_*` for the split-tone (navy shadows, warm highlights); SSAO on for contact shadows under
  eaves, stalls and figures, SSIL optional; glow (bloom) with a high threshold so only flames, lamps and lit panes bloom;
  a light vignette.
- **Volumetric fog**: low knee-high mist overall, plus `FogVolume` spheres round lanterns and fires so each light has a
  halo.
- **Chromatic aberration**: optional, very subtle, edges only (about 1 px at 1080p), off by default in settings.
- **Motivated lighting**: no light without a visible source. Every `OmniLight3D` sits in a lantern, torch, fire,
  brazier, window or bloom cluster that the player can see; the thorn's violet glow comes from bloom clusters on the briar.

## Known gaps (honest)
- **The gate wall is still a large dark mass** in 01. At dusk, side-lit, the rubble shows only up close.
- **Limewashed houses now read smooth, almost plastered**, and the flaked patches read as dark blots more than as
  stones showing through. Better than domes or crazy paving, but not yet a real limewashed rubble wall.
- **People are simple modelled figures** that read at 8 m and more. There are no faces, hands or real cloth sim, and
  no animals except crows and moths.
- **The violet blooms still look a little decorative** rather than threatening. The briar cables themselves are hard to
  see at this light.
- **The drizzle and leaves are still frames**, so there is no motion blur; the leaves near the top of 01 read as dark
  flakes against the sky.
- **No ditch water is visible in 01** (it sits below the bank from the knoll).
- **The thatch roofs seen over the wall read as flat slabs**, with no ridge detail. The abbey's masonry is procedural
  and has no carved detail (no tracery beyond three mullions, no sheela-na-gig modelled).
- **Not yet covered**: the abbey precinct inside, the Thorn Abbess's boss ground (the next zone in this agent's list),
  and a Kilfarrow interior (the tower house hall or the burnt house).

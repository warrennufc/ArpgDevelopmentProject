# Bestiary: creatures of the four acts

Owner: Design · Status: direction approved by M on 2026-12-19 (three-family mix). Environment review by the
Game Director and World & Levels on 2026-12-20; every creature is now a fusion (see below).
Living doc for comments: https://claude.ai/artifact/KBaA1sKwPxz9BqM4R3sMRT

**This page is direction, not numbers.** It says who lives in each act, what each one is for and how it
reads. Life, damage and attack times come from the roles in
[the fundamentals](../fundamentals/03-levelling-and-zone-difficulty.md) and from a stat sheet per creature,
written when that creature is built ([spec 0007](../specs/0007-test-mobs.md) is the first). World and Story
work is on hold in M's order of work, so nothing here jumps the queue: the level plans already name these
creatures, and this page is what they point to.

**Built so far** (bodies are placeholders, #157): the two-legged Sluagh chaser of spec 0007, the Shellback
Crab and the Each-uisce.

## Families

Every act mixes three families, about 10 creatures per act (7 regular + 3 elites), before the
act boss.

| Family | What it is | Share of an act |
| --- | --- | --- |
| Dusk-touched wildlife | Real animals of Ireland 1300-1600, starved and warped by the Long Dusk | 3 or 4 |
| Sluagh strain | The host of the unforgiven dead, reshaped by the land they died in | 4 or 5 |
| Folklore beings | Old Irish creatures woken by the Dusk | 2 or 3 |

The Sluagh are the enemy of the story, so they lead every act; no family has fewer than two. The neutral
animal is always wildlife. Counted from the tables below:

| Act | Wildlife | Sluagh | Folklore |
| --- | --- | --- | --- |
| 1 Drowned Strand | 4 | 4 | 2 |
| 2 Slieve Morne | 3 | 4 | 3 |
| 3 Doirewood | 3 | 5 | 2 |
| 4 Rathsolas | 3 | 5 | 2 |

## Rules

1. **One shape, one job.** Role must read from the silhouette at the game camera (45 degrees
   down, about 12 m): low and wide = chaser or bruiser that charges, tall and thin = ranged,
   small and many = swarmer.
2. **Same seven roles every act:** swarmer, chaser, ranged, bruiser, support, ambusher, and a
   neutral animal. "Ranged" covers anything that hurts from a distance, thrown stone or spell. An
   elite is a stronger role plus one extra mechanic.
3. **Honest telegraphs.** Heavy attacks show telegraph red `#E0352B` on the ground first.
   Hostile green `#B6FF3A` only on eyes and hazards. **No orange on enemies, with one exception:
   real fire.** The palette keeps orange for the hero's ember and for fire
   ([art direction](../../art/art-direction.md)), so an enemy that carries or throws actual flame
   (the Ash Wretch's thatch, the Glass Alchemist's flask pools) burns orange like any fire.
   Nothing else on an enemy glows orange: no eyes, runes, trails or weak points.
4. **Hit feel.** No hit-stop. Small mobs flinch on every hit, bruisers on heavy hits only,
   elites never flinch but stagger at a damage threshold.
5. **Deaths by family.** Sluagh: black ichor, ash and crows. Wildlife: carcass for a few
   seconds. Folklore: breaks apart into its element (seawater, peat, frost, smoke).
6. **Drop theme per creature**, tied to item types by the gear design. Item level comes from
   the zone.
7. **Rigs.** Humanoids use the 56-bone skeleton; beasts need quadruped, bird and serpent rigs.
   Art writes a concept brief per creature. 3D generation with TRELLIS is parked until the gear
   stage (M, 2026-12-20), so no brief waits on it.
8. **Every creature is a fusion** (next section), except small swarmers and neutral animals.

## Fusion template

Each creature = a base creature fused with ONE object from its land or story (M's example: an
octopus with a cannon on one tentacle). Fill six fields per creature:

1. **Base:** the real animal, folk being or Sluagh body. A folk being or a named real animal
   links a public reference in its table row; a Sluagh body is described by who the dead person
   was.
2. **Fused object:** one thing from the act's world (wreck gear, Gallowglass arms, abbey relics,
   alchemy kit). Everyday objects (a net, an oar, a collar) need no link. An object a reader may
   not know links a reference. Picture references for both go into Art's concept brief.
3. **Mount point:** where it sits on the body; 20-40% of the creature's mass, on the silhouette
   edge so it reads at the game camera.
4. **Combat use:** the object is the attack, the tell, or the weak point (often all three).
5. **Habitat:** where it lives in the act's zones and which terrain or hazard it uses.
6. **Drop theme:** usually a piece of the object.

Worked example, **Wreck Octopus** (Act 1): base an octopus of Irish waters grown cart-sized;
object a bronze [swivel gun](https://en.wikipedia.org/wiki/Swivel_gun) (16th-century ship's
anti-boarding gun) wrapped in the raised front-right tentacle; fires a short grapeshot cone from
flooded hulls at high tide, tentacle rears back as the tell, hitting the gun makes it misfire and
stuns it; stranded and slow on sand at low tide, inks to retreat; drops gun bronze and ink.
Concept prompt: `full body concept art of a large grey-blue octopus, one tentacle wrapped around a
small bronze ship swivel gun held upright, barnacles, glowing acid green eyes, stylised painterly
game art, top three quarter view, plain light grey background, flat even lighting, no shadow`


## Act 1: Drowned Strand

Wet dunes, reeds and tidal channels in rain and fog. Physical, some Frost. Boss: the Wrack Mother.
Water creatures use fixed seal holes, channel rails and wave lanes rather than free swimming, so
they work with the tide simulation.

| Creature | Family, role | Base + fused object | Mount point | Combat use | Habitat | Drop |
| --- | --- | --- | --- | --- | --- | --- |
| Sluagh Wretch | Sluagh, swarmer | Drowned deckhand + fishing net trailing from shoulders | Across both shoulders, trailing 1 m behind | Packs of 4-8; net snags (short slow) | Dune hollows, wreck debris | Ash, sea-glass |
| Drowned Oarsman | Sluagh, chaser | Galley rower + oar through the forearm | Right forearm; the blade end stands above the head | Fast close, wide oar sweep | Channel banks, beached longboats | Cloth, rope |
| Wreck Octopus | Wildlife, ranged | Octopus + [swivel gun](https://en.wikipedia.org/wiki/Swivel_gun) in one tentacle | Raised front-right tentacle, gun held upright | Grapeshot cone; hit gun to misfire | Flooded hulls; stranded at low tide | Gun bronze, ink |
| Shellback Crab | Wildlife, bruiser | Shore crab + wreck hatch-cover shell | Whole back; the hatch overhangs the front like a visor | Hatch blocks front; heavy hits splinter it | Tidelines; flips when tide drains | Planks, crab meat (food) |
| Grey Seal | Wildlife, ambusher | Scarred starved bull + rusted [harpoon](https://en.wikipedia.org/wiki/Harpoon) and line in its back | Between the shoulders; the line trails behind | Lunge on flood tide; line drags you to water | 3-4 fixed seal holes per channel | Seal fat (food), harpoon iron |
| Merrow | Folklore, support | [Merrow](https://en.wikipedia.org/wiki/Merrow) + drowned [ship's bell](https://en.wikipedia.org/wiki/Ship%27s_bell) as her cap | On the head, as a cap | Bell rings shield drowned; break it and she can't dive | Sandbars at reed edges (melee reachable) | Bell bronze, scales |
| Carrion Gull | Wildlife, neutral | Plain gulls | None (plain animal) | Lift off near hidden Sluagh (VFX only) | Masts, dune tops | None |
| Each-uisce | Folklore, elite chaser | [Each-uisce](https://en.wikipedia.org/wiki/Each-uisge) + anchor-chain bridle | Head and neck; loose chain ends swing at the jaw | Channel charge on a rail; chain hooks and drags | Deep channels only | Hair, chain links |
| Barnacle Hulk | Sluagh, elite bruiser | Drowned sailor + ship's anchor as a fist | Right arm from the elbow down | Telegraphed slam, chain pull | Hull clearings 8 m+ | Ship iron, fluke |
| Wrack Herald | Sluagh, elite ranged | Drowned officer + fleet banner on a mast-spar | Carried upright in the left hand, 1.5 times his height | Planted banner sends a lane wave; calls Wretches at half life | Flagship deck, channel heads | Braid, banner silk |

## Act 2: Slieve Morne

Snowy passes, cliffs, barrows, tunnels and Gallowglass holds. Frost, Lightning on peaks.
Boss: Lord Marshal Fergal the Unlit.

| Creature | Family, role | Base + fused object | Mount point | Combat use | Habitat | Drop |
| --- | --- | --- | --- | --- | --- | --- |
| Tunnel Bats | Wildlife, swarmer | Plain bats | None (plain swarm) | Scatter from light, dive when it dims | Enclosed tunnels only, no flying over walls | Wing, guano |
| Grey Wolf | Wildlife, chaser | [Wolf](https://en.wikipedia.org/wiki/Wolves_in_Ireland) + spiked kennel collar on the leader | Neck of the pack leader only | Leader's howl buffs pack; flank in snow | Open passes | Pelt, spikes, meat (food) |
| Unlit Gallowglass | Sluagh, bruiser | [Gallowglass](https://en.wikipedia.org/wiki/Gallowglass) + long axe grown into the arm, mail frozen on | Right arm, the axe head above the shoulder | Slow wide cleave, ignores light hits | Dark hold halls | Mail rings, axe heads |
| Cairn Kern | Sluagh, ranged | [Kern](https://en.wikipedia.org/wiki/Kern_(soldier)) + cairn stones grown from his back | Upper back, a hump of five stones that shrinks as he throws | Throws own stones (Chill), visible ammo, melee when empty | Fixed cliff perches | Stones, sling cord |
| Lamplighter | Sluagh, support | Dead lamplighter + iron lantern-cage head | In place of the head | Shrinks your light circle; break cage to restore | Barrow mouths, dark holds | Lantern iron |
| Barrow Péist | Folklore, ambusher | [Péist](https://en.wikipedia.org/wiki/Oilliph%C3%A9ist) worm + [dolmen](https://en.wikipedia.org/wiki/Dolmen) capstone on its back | Middle of the back, the first thing to break the snow | Erupts from below; leaves a standing stone as cover | Fixed burrow points, snow furrow trail | Hide, capstone chip |
| Wild Goat | Wildlife, neutral | Plain goats | None (plain animal) | Flee; set off placed rockfalls | Cliff paths | Meat (food), horn |
| The Púca | Folklore, elite chaser | [Púca](https://en.wikipedia.org/wiki/P%C3%BAca) + empty saddle in horse form | On its back in horse form | Goat knockback charge; saddle = trample tell | Valley arenas, 20 m lane | Horn, saddle leather |
| Cailleach's Daughter | Folklore, elite ranged | [Cailleach](https://en.wikipedia.org/wiki/Cailleach)'s daughter + blackthorn staff capped with frozen standing stone | Held upright; the stone cap stands above her head | Planted staff = storm centre, break to shrink; Shatter | Summit arena | Blackthorn, frost stone |
| Dunkeel Warden | Sluagh, elite bruiser | Gatekeeper + [portcullis](https://en.wikipedia.org/wiki/Portcullis) shield | Left arm, covering him from knee to brow | Front block, line slam | Hold gates | Hold iron, gate key |

## Act 3: Doirewood

Caves into a steaming thorn jungle of old oak, bogs, black pools and an abbey. Chaos (Blind,
Wither) and bleeds. Boss: the Thorn Abbess.

| Creature | Family, role | Base + fused object | Mount point | Combat use | Habitat | Drop |
| --- | --- | --- | --- | --- | --- | --- |
| Briar Wretch | Sluagh, swarmer | Dead pilgrim + bramble cage bursting from ribs | Chest, the canes arching over the shoulders | Slowing thorn patch on death | Pilgrim-road thickets | Thorn, ash |
| Wild Boar | Wildlife, chaser | Boar + snapped hunting spear in flank | Left flank, the shaft pointing up and back | Short lane charges that bleed | Root clearings, wallows | Hide, tusk, meat (food) |
| Thorn Sister | Sluagh, ranged | Dead nun + reliquary [censer](https://en.wikipedia.org/wiki/Censer) | Swung on a chain from the right hand | Censer smoke carries rooting seeds; swing = tell | Abbey grounds | Censer brass, cloth |
| Bog Body | Sluagh, bruiser | [Bog body](https://en.wikipedia.org/wiki/Old_Croghan_Man) + bog-oak post lashed on with hazel withies | Lashed along the right arm, reaching past the hand | Withering slam; heals in bog water | Bogs | Peat, bog oak |
| Grey Heron | Wildlife, support | Heron + pilgrim's mirror badge | On the breast, where it catches the light | Badge flash marks you for extra damage | Shallow bog edges | Plumes, badge |
| Dobhar-chú | Folklore, ambusher | [Dobhar-chú](https://en.wikipedia.org/wiki/Dobhar-ch%C3%BA) + sunken eel trap on its jaws | Over the muzzle like a cage | Grab and drag from pool; weak on land | Fixed black pools | Pelt, trap wicker |
| Moss Stag | Wildlife, neutral | Red deer + briar antlers, steam | The antlers | Flees; charges once if cornered | Glades | Venison (food), antler |
| Fear Gorta | Folklore, elite support | [Fear gorta](https://en.wikipedia.org/wiki/Fear_gorta) + alms bowl fused to hand | Left hand, held out in front | Drinks your food buffs, stops regen, heals allies | Abbey alms gate | Bowl, famine bread |
| Bog Elk | Sluagh, elite chaser | [Irish elk](https://en.wikipedia.org/wiki/Irish_elk) skeleton + uprooted oak in antlers | Across the antlers, wider than the body | Wide sweep, charge through placed fallen trees | Its bog-edge arena | Antler, bone |
| Briar Knight | Sluagh, elite bruiser | Kern war-chief + shield grown into vine flail | Left arm; the flail hangs to the ground | Flail pull, Blinding thorn burst | Abbey approach | Briar heart, brooch |

## Act 4: Rathsolas

The ruined star-struck capital. Fire, Lightning, Chaos. Boss: Iseult the Black Queen.

| Creature | Family, role | Base + fused object | Mount point | Combat use | Habitat | Drop |
| --- | --- | --- | --- | --- | --- | --- |
| Ash Wretch | Sluagh, swarmer | Burned citizen + burning thatch on back | Across the back and shoulders | Blinding ash cloud on death | Burned streets | Ash, cinder |
| Ash Hound | Wildlife, chaser | Noble's [wolfhound](https://en.wikipedia.org/wiki/Irish_Wolfhound) + war collar with dragging chain | Neck; 1.5 m of chain drags behind | Lock-on leaps only; chain lashes on landing | Squares, alleys | Pelt, collar iron |
| Glass Alchemist | Sluagh, ranged | Solasi alchemist + [alembic](https://en.wikipedia.org/wiki/Alembic) in chest | Set into the chest, glowing through the ribs | Igniting flask pools; glow shows refill | Alchemists' halls | Vial, notes |
| Bell-carrier | Sluagh, bruiser | Hulk + cracked tower bell on back | Upper back, the mouth of the bell over his head | Ring shockwave that Shocks | Fallen bell towers | Bell bronze |
| Bean Sí | Folklore, support | [Bean sí](https://en.wikipedia.org/wiki/Banshee) + silver comb | Right hand, drawn through her hair | Combing = keen tell; empowers Sluagh, marks you | Reachable balconies | Comb, silk |
| Gutter Rats | Wildlife, ambusher | Rats + starglass splinters (white glint) | Along the spine, a white glint | Pour from rubble; stacking Wither | Rubble spawn points | Rat tails |
| Lantern Moths | Wildlife, neutral | Plain moths | None (plain swarm) | Gather on loot shards (VFX only) | Near shards | None |
| Dullahan | Folklore, elite chaser | [Dullahan](https://en.wikipedia.org/wiki/Dullahan) + [cóiste bodhar](https://en.wikipedia.org/wiki/Death_coach) death coach | He rides on it; the coach is the creature's outline | Coach = line-charge tell; mark until line of sight breaks; dismounts in narrow streets | Main avenue, plaza | Spine whip, coach nail |
| Shardbound | Sluagh, elite ranged | Sluagh + star fragment in chest | Centre of the chest, lighting the body from inside | Lightning rings; shard links share damage | Shard fields | Star splinter |
| Queen's Lanternguard | Sluagh, elite bruiser | Royal guard + palace lantern tower shield | Left arm; the lantern sits at the top of the shield | Reflects only while lit; break lantern | Palace approach | Royal plate, sigil |

## Reserve creatures

| Act | Creature | Base + fused object | Adds |
| --- | --- | --- | --- |
| 1 | Conger Eels | Eels + rusted hooks on their backs | Swarm in the channels |
| 2 | Storm Eagle | Golden eagle + bronze spearhead in breast that draws lightning | Lightning creature; grab and drop |
| 2 | Rime Kern | Kern frozen into ice walls | Wakes when your light reaches it |
| 3 | Mire Toad | Natterjack toad + bog-gas sac | Blinding steam; fire explodes it |
| 3 | Thorn-eel | Eel + thorn spine | The unnatural serpent of the pools |
| 4 | Slag Badger | Badger + starglass shards in back | Collapses rubble into new routes |

## Homecoming notes

Act 2 Gallowglass dead and Cairn Kern, Act 3 Briar Knight and Thorn Sisters, and Act 4 Glass
Alchemists and Shardbound belong to the Warrior's, Ranger's and Mage's peoples; Story adds class lines.

## How we test it

The roster is done when a tester can tick each line for every creature that has a body in the game:

1. **Role from the outline.** Shown as a flat black shape at the game camera (45 degrees down, 12 m), three
   people who have not seen it name its role from the seven of rule 2. Two of three must be right.
2. **The object reads.** In the same black shape, the fused object can be pointed to, sits on the edge of the
   outline and covers 20 to 40% of it.
3. **The object does something.** Its row's "Combat use" happens in the game: the attack, tell or weak point
   comes from the object, and breaking a breakable one changes the fight as the row says.
4. **Colours.** Telegraph red only on the ground before heavy attacks, hostile green only on eyes and
   hazards, orange only on real fire.
5. **It dies as its family does** (rule 5), and drops from its row's drop theme.
6. **The act's mix.** Every act has the seven roles among its seven regular creatures, three elites, and
   the family counts of the table above.

Lines 1, 2 and 4 can be checked on a concept or a model before any code. Numbers (life, damage, attack
times, pack sizes) are not tested here: they belong to each creature's stat sheet and to the fight targets
of the fundamentals.

## Next

- Art: Act 1 concept briefs in order Wreck Octopus, Drowned Oarsman, Barnacle Hulk, Grey Seal (the Shellback Crab is built; the Wretch
  brief exists; add its net). 3D generation with TRELLIS stays parked until the gear stage. Beast rigs
  (quadruped, bird, serpent, octopus).
- Design: a stat sheet per creature as it is built; Act 1 first.
- World: spawn tables per zone; seal holes, channel rails and wave lanes for the tide.
- Story: one lore note and death line per creature.

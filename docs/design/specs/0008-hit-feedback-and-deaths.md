# Spec 0008: Hit feedback and death reactions

Issue: #24 · Owner: Gameplay (the `HitFeedback` dispatcher, #11), Animation and Art (bodies, sprays), Audio (sounds), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. Every number is in [`data/combat/hit_feedback.json`](../../../data/combat/hit_feedback.json), which is their only home. This page says what they mean.

**Decided by M:** hit-stop is 0 ms on every hit. The five layers on one frame, black ichor, ash and crows for the Sluagh, red blood only for living people, bursting bodies when the killing blow is over half the enemy's life, and a Gore setting (2026-12-18, [approved doc](https://claude.ai/artifact/2QK6WcvYMtAASD1NYJE7QB)). Bodies also burst on a kill by the core skill or a capstone (2026-12-28). Heavy attacks are the ones that ignore Dodge (2026-12-26). The doc's event values are approved as **starting values**; what this spec changes in them is listed under "What this changes elsewhere".

## Goal

You should know, without reading a number, **who** you hit, **how hard**, **with what**, and **whether it died**. A light cut is a tick. A two-handed chop is an event. A kill is the best moment of all. And when you are the one being hit, you know at once how bad it was.

**References and the qualities matched.** (1) M's approved doc: one signal, five layers, one frame. (2) Specs 0002 and 0003: what you see is what hits, control is never taken away. (3) [hero-hits-and-deaths.md](../../animation/hero-hits-and-deaths.md) and the [creature rules](../../animation/creatures/README.md): the reactions that already exist. (4) Genre principle: in the best isometric ARPGs contrast does the work. Small hits stay small, so the big one lands, and an enemy's death tells you what your build did.

## What is wrong today

On `main` at 9b3676a, in the playable fight.

| # | Today | Why it matters | Rule |
| --- | --- | --- | --- |
| 1 | A killed chaser rocks 20°, **stands straight up again within 0.5 s**, and stays standing until it vanishes at 1.5 s | The best moment in the fight looks like a miss | 8 |
| 2 | Every hit flashes at the same strength, 0.45: the body becomes a **flat white cut-out** for 4 frames | A dagger would look like an axe | 2 |
| 3 | No spray, camera kick, damage number or crit in the fight (they exist only in the skill showcase) | Three of the five layers are missing | 1 |
| 4 | Every blow on the hero starts a full red pulse at the screen's edge. Seven chasers can land **seven in one second** (three make three) | More than three red flashes a second over a large area is a known seizure risk ([WCAG 2.3.1](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html)), and a strobe says nothing about how bad each blow was | 7 |
| 5 | Under the half-life rule alone, bodies burst **less often as the hero grows**: see "How often does a body burst?" | The reward fades over the game | 9 |

## Rules for hits

1. **One event, one tick.** Combat sends one `hit_landed` per enemy per blow, with weight, damage type, material, crit and kill. `HitFeedback` looks up the row and starts flash, body, spray, camera and sound on that tick. Combat code starts none of them itself. Nothing ever waits: no hit-stop, no slow motion (**M**).
2. **Weight sets the size of every layer.** Flash 0.16 / 0.28 / 0.45, push 0.2 / 0.5 / 1.0 m, spray 8 / 13 / 18 pieces, and a camera kick and ground dust for heavy hits only. The flash steps were chosen on real bodies at the game camera (table below). The body also squashes 5% along the blow and is back in 0.12 s.
   - **A heavy blow flashes where it bites** (PROPOSED by Art). A slash along the swing and spikes along the blow, 3 m long, white-hot and then ember orange: full size in 0.04 s, gone after 0.15 s. Half as long (`windup_share`) when an enemy it would reach is winding up, the struck one or one beside it, 1.4 times on a crit, and also on a kill. It is drawn over the enemy, and under the red rings and a hero who stands in front.
   - **Few big pieces, many small** (PROPOSED by Art). Pieces are 7 to 42 cm (up to 52 cm from a burst body, `burst_size`), most of them small, and the small ones fly fastest and farthest. They keep within 50 degrees of the blow.
3. **A crit adds, it doesn't replace:** push × 1.5, 8 more pieces, a 40 ms yellow edge after the white, a yellow number 1.5 times as large, a bright ring in the sound, and 6 px instead of 4 if the hit is heavy.
4. **The body answers by role.** *Normal* mobs flinch on every hit and are pushed. *Bruisers* click on a light or medium hit, flinch on a heavy one, and are never pushed. *Elites and bosses* show nothing on a plain hit and are never pushed, by any event. **A full Stagger bar** staggers a mob of any role; [spec 0009](0009-status-effects.md) rule 4 says what fills it, and its table holds the numbers. A mob in its wind-up rocks half as far (10°) and is not pushed (spec 0002), and its flash is never stronger than a light hit's, 0.16, so the attack that is coming stays readable (PROPOSED by Gameplay, `flash_in_windup_max`).
5. **When several things happen to one enemy at once, each layer has its own rule.** "Biggest" goes in this order: Shatter, Overload, overkill, kill, Stagger, Freeze, Ignite spread, plain hit.

| Layer | What is shown |
| --- | --- |
| Flash | The biggest event's own. A kill or overkill has none: the death is the answer. The flash where a heavy blow bites stays |
| Push | The larger of the weapon's and the event's, × 1.5 for a crit, × the role's share |
| Spray and dust | Weapon + crit + the one biggest event. Never two events |
| Camera | One kick per tick for the whole blow, the largest, however many enemies it reached. Kicks from different ticks may overlap up to 8 px (spec 0003) |
| Stain | The largest for each enemy that died. Otherwise one for the whole blow |
| Sound | The weapon's impact, always, plus the biggest event's. One blow on several enemies: rule 6 |

6. **Crowds stay readable.** On one tick the flash where a heavy blow bites is full on the nearest enemy and 0.6 as large on the others (`rest_share`, PROPOSED by Art), and shrinks with the square root of the share of pieces a crowd leaves it. The four enemies nearest the hero get their full spray and the rest get half, and never more than 420 pieces start in one tick: past that, all are thinned by the same share. Sprays are gone in 0.4 s, are drawn under the red rings, and fly away from the attacker. **Damage over time** shows only a small number (0.7 size): no flash, no flinch, no sound of its own per tick.
   - **One blow is one sound, a little bigger** (PROPOSED, built in #353). Of the same sound started twice or more by one blow, the first is at full level and each further one 4 dB softer. Four enemies are then about 3 dB louder than one, not 7. A hit goes silent only when all voices of its sound started on that same tick; it never cuts the first one off. A crit's ring is a sound of its own, so it is heard whole whichever enemy it lands on. Enemy warnings and blows are never softened this way.
   - **Low life never hides a warning** (PROPOSED). Under 30% life the sound effects get duller. A warning may lose at most 3 dB (A-weighted) at 10% life, so the dodge can still be heard coming when it matters most. On the filter's curve: chaser 0.2, Each-uisce 0.3, oarsman 0.4, crab 1.5.

### The other events

| Event | Look and body | Camera | Pieces | Sound |
| --- | --- | --- | --- | --- |
| Stagger (bar full) | White flash; a normal mob stumbles back 1.0 m, a bruiser, elite or boss staggers on the spot | 2 px | 12 dust, a ring at the feet | A deep stumble |
| Freeze | Blue-white frost over the body in 0.15 s; it locks in its pose | none | 12 ice | A hard crack |
| Shatter | Bright ice-white flash; the ice bursts off | **8 px, the biggest** | 40 ice | Glass burst, the loudest hit |
| Overload | Two violet-white pulses of 2 frames; enemies within 3 m pushed 1.5 m | 6 px | 40, a ring of fire | Thunderclap |
| Ignite spreads | Orange flash on each new target | none | 10 flame | Whoosh between them |
| Leap lands | Push and reach as in the dodge's data file (1.0 m, within 1.8 m); cracked ground, 2 s | 5 px, down | 24 dust | Landing thud |
| Boss slam | Dust, whether or not it hits him | 6 px, down | 24 dust | The boss's own blow |
| Dash | A streak while he is untouchable | none | 10 dust | Cloth and boots |
| Blink, out and in | Cold blue flash, 0.15 s | none | 30 sparks at each end | Whoosh out, chime in |
| Momentum at 5 | The axe glows ember orange and embers trail each swing, until the stacks drop | none | 20 a second | none |
| Steady Aim full | The string glints; the next shot draws a thin line of light along its path for 0.15 s | none | none | none |

## Rules for hits on the hero

7. **Say how bad it was, once.** The hero never gets a damage number.

| What happened | Screen edge | Body | Camera | Sound |
| --- | --- | --- | --- | --- |
| Untouchable (Dash, Blink) | none | none | none | none |
| Dodge chance saved him | none | none | none | A short whisk of air |
| The blow kills him | Red, 0.55, and 8 drops of dark red blood | Death | 3 px | Death cry |
| Blocked by the targe | none | none; 10 sparks at the shield | none | Wood and iron clang |
| Mana Barrier took all of it | Cold blue, 0.30 | Flinch | none | Glassy knock |
| Damage over time | none | none | none | none |
| **Big hit:** heavy, or costs over 15% of his maximum life after defences | Red, 0.55, and 8 drops of blood | Stagger if he is idle, else a flinch | 3 px | Stagger cry |
| Small hit: everything else | Red, 0.30 | Flinch | none | Flinch cry |

- **The first row that fits, from the top, is the one shown.** So a blocked slam is "blocked", although 30% of it still gets through, and a slam the Barrier only partly stops is "big". A hit halved by the Leap is judged on what it cost.
- **Heavy counts as big whatever it costs.** The crab's slam costs a level 15 Warrior 28 of 210 life, 13%, because Armor works against it. The 15% line alone would call the biggest blow in the act small.
- **What the pauses hold back.** *Edge:* see the next rule. *Flinch:* at least 0.8 s apart. *Cries:* the voice's own rests ([combat-sound-events.md](../../audio/combat-sound-events.md)). **Never held back:** the attacker's own blow sound on the contact tick, the kick, and a stagger. So every blow that lands is heard.
- **The edge lights up at most three times in any 1 s, whatever the hits.** Every time it jumps up counts, in either colour, also when a pulse that is still fading jumps to a bigger one. A pulse fades over 0.15 s.
  - *Small hits* (and a full Barrier) start a pulse only if the last one began at least 0.34 s ago and fewer than **two** began in the last second. Otherwise the edge skips them. This keeps the third place free for a big hit.
  - *Big hits* (and the killing blow) don't wait for the 0.34 s: the edge goes to 0.55 at once, even if a small pulse is lit. If a big pulse is already lit, it answers this one too. If three have begun in the last second, the pulse starts on the first tick that has room, and one pulse answers every big hit that was waiting.
- **During his own wind-up** a flinch moves only the neck and head, so the axe stays on the arc that deals the damage.
- **A blow never pushes a hero who is doing something.** The stagger's own steps already carry an idle hero 0.55 to 0.75 m; a push in the middle of a swing or dodge would move the blow the player has just aimed.

## Rules for deaths

8. **Dead at a glance.** On the killing tick the eyes go dark, the enemy's ring, outline and life bar go out, it stops blocking and being a target, and the death starts from the pose it is in. It never returns to standing. Within 0.15 s the type can be seen: thrown (Physical), alight (Fire), pale blue (Frost), arcs and flung arms (Lightning), purple and shrinking (Chaos). It lies still by the time in the table, stays **1.5 s after that**, then crumbles for 0.5 s.
   - **Room to lie** (PROPOSED, built in #327). It lies along the blow. If a wall or a drop is in the way, it turns to the nearest side with room, in steps of 30 degrees. With no room anywhere it slumps on the spot to under a third of its height. It lies on slopes and steps as they are, and a body thrown over an edge falls to the ground below. A death without a blow (a tick, a fall) drops it where it stood.
9. **The killing blow's damage type picks the death.** A tick of Ignite kills with fire, a tick of Bleed with Physical. **Overkill** bursts the body: the killing blow, counted in full, is over 50% of the enemy's maximum life (**M**), **or** it is damage dealt by the class's core skill or a capstone itself (**M**; not built yet: hits don't name their skill). A tick never bursts a body and never throws it, and a capstone that only strengthens other attacks doesn't count. If a blow has several damage types, the one that took most life picks the death; on a tie, the skill's own type.

| Killing blow | Normal death | Lies still by | Overkill: comes apart within 0.15 s |
| --- | --- | --- | --- |
| Physical | Thrown 2.5 × the weapon's push along the blow, collapses, ichor | 0.6 s | Bursts into bone and ash; a heavy blade splits it |
| Fire | Staggers half a step, burns to a black husk that crumbles | 0.8 s | Bursts into embers and falling ash |
| Frost | Freezes in its pose, topples, cracks | 0.8 s | Shatters into ice (the Shatter event) |
| Lightning | One hard spasm, drops smoking | 0.7 s | Thrown up in a spray of sparks |
| Chaos | Withers and sinks into a dark stain | 0.8 s | Dissolves into a dark purple cloud of flies |

- **The throw is only the picture.** A dead body no longer collides with anyone, stops at walls and takes 0.4 s to land. So an axe kill throws it 2.5 m, and a crit 3.75 m. It flies in an arc a quarter as high as it is long, lands in 16 pieces of dust and slides the last 18% of the way (PROPOSED by Art).
- **What it is made of decides the spray:**

| Body | Spray | On overkill |
| --- | --- | --- |
| Sluagh | Black ichor, bone chips. 1 death in 4 sends up 2 or 3 crows, 6 in the air at most | Bursts, always with crows |
| Wildlife (crab, boar) | Black ichor, shell or hide | Doesn't burst; what it carries (the crab's hatch) flies off |
| Folklore | Its element: water, peat, smoke | Breaks up into its element |
| Living people | Dark maroon blood | Doesn't burst: the normal death |
| Training dummy | Straw and wood | Never dies |

- **Bodies with their own hand-made death** (every boss and elite, and creatures like the crab) always play it, whatever their material and the damage type. The type then shows only in the spray and tint, and the times above don't apply: the crab is still after 2.3 s, the Each-uisce after 3.4 s.

## Numbers

All in the data file; the ones people ask for are above. Four needed evidence.

**Flash strength.** The white layer over a chaser, a crab and an Each-uisce, brightness of the body before and during (0 to 1, linear light). Picture: project files, `design/hit_feedback/flash_strength.jpg`.

| Strength | Rathsolas street | Doirewood path | What it looks like |
| --- | --- | --- | --- |
| No flash | 0.05 | 0.05 | |
| 0.08 | 0.16 | 0.21 | On Rathsolas's grey street the body **melts into the ground** |
| **0.16, light** | 0.27 | 0.37 | Clearly lit, its own shading still shows |
| **0.28, medium** | 0.42 | 0.55 | Bright |
| **0.45, heavy** | 0.60 | 0.76 | White cut-out: kept on purpose, for heavy hits only |
| 0.65 and 0.85 | not measured | not measured | The same cut-out: nothing left to gain |

**How often does a body burst?** Share of kills that burst, 8,000 single fights a cell, with the skill trees' numbers (PROPOSED), average gear, crits and damage rolls. The two numbers are the two assumptions tried about the time between fights (0.2 to 1 s, and 1 to 4 s). They differ a lot, so read this as a direction, not a forecast. Script: project files, `design/hit_feedback/`.

| Enemy | Level | Half its life alone (**M**): Warrior / Ranger / Mage | With the core skill too (**M**): Warrior / Ranger / Mage |
| --- | --- | --- | --- |
| Chaser | 1 | 78, 7 / 45, 2 / 8, 0% | 86, 7 / 73, 3 / 86, 0% |
| Chaser | 30 | 4, 3 / 5, 3 / 5, 0% | 26, 33 / 27, 4 / 58, 0% |
| Chaser | 60 | 5, 5 / 6, 3 / 2, 0% | 39, 56 / 27, 30 / 13, 0% |
| Swarmer | 60 | 48, 79 / 64, 76 / 34, 54% | the same |
| Bruiser | any | 0 | 9 to 71% |

So from level 30 the half-life rule alone bursts about 1 chaser in 20 and never a bruiser, because life grows faster than the size of one blow. Adding the core skill gives the choice to the player: save your big button for the finish and the body comes apart. Swarmers burst often either way, which is what makes a crowd feel thin. The other cure, a lower limit (30%), gives 9 to 59% at level 30 by itself, but it rewards luck instead of a choice. The Mage's 0% in the slower case is his opening Fireball never being the last hit.

**Does a big hit show at once?** Seven chasers around a hero who stands still, 100 fights of a minute for each share of big hits. A chaser alone gives only small hits; bruisers bring the big ones. Every rule below keeps to three a second. Script: project files, `design/hit_feedback/red_big_hits.py`.

| Big hits | Always wait 0.34 s | Three a second, first come first served | **Third place kept for big hits (chosen)** |
| --- | --- | --- | --- |
| 10% | 50% at once | 91% | **97%** |
| 25% | 50% | 84% | **92%** |
| 50% | 49% | 73% | **81%** |

The price is that 38% of small hits light the edge instead of 47% (at 10% big hits). The longest wait is 0.55 s, and only when three have just been shown. Sound, kick and stagger never wait.

**The worst tick.** Seven enemies, all critically hit and overkilled by one axe swing: 4 × 74 + 3 × 37 = **407 pieces** (limit 420), one 6 px kick and 7 pools. Seven bodies that land together raise 4 × 16 + 3 × 8 = 88 pieces of dust, because the fifth onward is halved, on a later tick. At the attack-speed cap (a swing every 0.49 s), with every swing leaving a stain and one pack of seven dying, 26 marks lie on the ground against the limit of 30. A second pack inside those 8.8 s would pass it, and then the oldest mark goes first. Each lasts 8 s and fades in 0.8 s. The sprays of two swings never overlap.

**Worked example.** A level 1 Warrior swings the axe at three chasers of 80 life: A has 15 left, B has 60 and is winding up, C has 80 and the hit crits. All on contact tick 48 (120 Hz):

- **A** takes 18 and dies: no flash, ichor spray of 28 pieces plus dust, a 0.6 m pool, thrown 2.5 m. 18 is 22% of its life, so it doesn't burst.
- **B** takes 18: white flash at 0.16 only, because it is winding up, rocks 10°, isn't pushed, and its blow still comes.
- **C** takes 27: the same flash with a yellow edge, rocks 20°, pushed 1.5 m, a large yellow "27".
- **Once for the swing:** a 6 px kick along the swing, because one hit was a crit, and A's pool is the only mark.

## Settings (for #27)

| Gore | Bursts | Pools, stains | Sprays, ice, the hero's blood | Crows | An overkill then shows |
| --- | --- | --- | --- | --- | --- |
| Full | yes | yes | yes | yes | The burst and its sound |
| Reduced | no | no | yes | yes | The normal death of its type and that death's sound |
| Off | no | no | no | no | The body falls to ash, with the normal death's sound |

Dust, shield sparks, flash, flinch and kick are not gore and always stay. Damage numbers (*On, Crits only, Off*) are their own setting.

- **Reduced flashing** (not built yet: it comes with the settings, #27). No flash above 0.16, one pulse where there were two (Overload), the flash where a heavy blow bites at half strength, and the hero's edge at half strength.
- **Camera shake**, 0 to 100%, scales every kick.

## What this changes elsewhere

- **0002:** knockback and kick have their home in the table's weight rows; `AttackData.weight` picks the row. The game reads them from there.
- **0003:** the shake limit is 6 px, and 8 px for Shatter alone, as the approved doc has it.
- **The approved doc:** core skills and capstones burst bodies too (**M**, 2026-12-28). The rest is PROPOSED: no push on a busy hero (it had 0.3 m on every big hit); living people, wildlife and hand-made deaths don't burst (it named nobody); the Leap's push is spec 0006's 1.0 m (it had 1.5 m); flash strength by weight.
- **Added while building #11 (PROPOSED by Gameplay, Design to check):** the table's `spray` and `number` blocks (size, speed and spread of the pieces, one piece in three a chip, how a number rises and fades), and colours for bone, shell, straw, wood, an element and dust.
- **Added with the red edge, #11 step 3 (PROPOSED by Gameplay, Design to check):** `flash_in_windup_max` (rule 4) and a kick time of 0.12 s in the three hero rows that kick the camera. If the hero lands a blow and takes one on the same tick, the camera kicks once, for the harder of the two. His blood takes no enemy's place in rule 6's count, but it does count toward the 420.
- **Added for more force (PROPOSED by Art, Design to check; M asked on 2027-01-01 for the direction of Diablo 3):**

| Number | Was | Is | Why |
| --- | --- | --- | --- |
| Physical death, `throw_share` | 1.5 | 2.5 | At the game camera 1.5 m is less than a body's length: it fell over instead of flying |
| Physical overkill, `throw_share` | 2.0 | 3.5 | Stays above the normal death |
| `kill`, `particles` | 0 | 10 | A kill is bigger than a hit |
| `speed` of pieces, m/s | 2.5 to 6 | 4 to 13 | They outrun the thrown body |
| `rise` | 1.9 | 1.3 | Along the blow, not up |
| `spread_degrees` | 80 | 50 | The same |
| `drop_m`, `chip_m` | 0.09 to 0.17, 0.07 to 0.12 | 0.07 to 0.36, 0.07 to 0.42 | One size read as crumbs |
| `dust_m`, `dust_speed` | 0.25 to 0.5, 0.8 to 2.2 | 0.4 to 0.9, 1 to 3 | Dust was not visible |
| Colour `dust` | #8C8272 | #D6CCB8 | The same |
| The body's rise in flight, for each metre (was in code) | 0.12 | 0.25, `throw_rise` | The arc can be read |

  New: `impact_m` in the weight rows, crit `impact_multiplier`, the block `impact`, `land_dust`, `throw_slide`, `few_big`, `burst_size`, `burst_speed`, `hero_share` (the hero's own blood flies half as large and fast, so he stays in sight), `push_off_dust` and `start_share` (the dust where a Leap pushes off, and the Dash's share at its start) and `impact_share`.
- **`BodyFlash`** ran for 0.07 s; it now runs for the table's 0.06 s. Its strength comes from the weight row.
- **`HitReactions`' hookup rules** (hero-hits-and-deaths.md, "Which hits show what") are now this spec.

## Out of scope

What the status effects do (#22), the Low life heartbeat, boss deaths, final sounds and models, loot (#8).

## How to test

**Automatic now:** `tests/unit/test_hit_feedback_table.gd` checks that every row is whole, heavier is bigger in every layer, the game's copies match the table, each sound exists or is listed as missing, the worst tick and the marks stay inside the limits, and the red edge can't strobe.

**Automatic with #11,** real player scene, 60 and 120 Hz:

- One axe contact on three chasers that survive: flash, spray, number and sound for each start on the contact tick, and exactly one kick. `Engine.time_scale` stays 1.
- On 7 enemies in one tick: 4 full sprays, 3 halves, one kick of 4 px, one stain (nobody dying, no crit).
- The flash where a heavy blow bites starts on the contact tick, only for heavy, half as long in a wind-up, and nothing is left of it 0.25 s later. The fastest axe swings less than three times a second, so it never strobes.
- A killed chaser's body never tilts back toward upright. 0.25 s after a Physical death its head is at least 0.3 m from where it was; from 0.6 s until it crumbles, every part of it is below 0.6 m. It blocks nobody from the killing tick on.
- Overkill: a chaser with 1 life left and 80 maximum bursts from a 41 damage blow and not from a 40 one; it bursts from any core skill's or capstone's own hit, but not from that skill's Ignite or from an attack a capstone only strengthens; a living person never does.
- Damage over time for 5 s: numbers only, no flash or flinch.
- Seven chasers on a hero who stands still for 20 s: never more than 3 red pulses in any 1 s window. A small hit and then a big one 0.1 s later: the edge reaches 0.55 on the big one's tick, and the same 0.2 s later. Small hits at 0 and 0.4 s, big ones at 0.5 and 0.7 s: the last pulse starts at 1.0 s, not before. The same twenty seconds with every fourth blow a slam: still never more than 3. Every landed blow plays the attacker's sound on its own tick.
- A crab's slam that is not blocked, dodged or fully absorbed gives the big row at every level. Block, dodge chance and a full Barrier give their own rows and never the red edge, for a slam too.
- Each row of "The other events" fires once per event, with its kick, on the tick the event starts. An axe crit that also Shatters shows one 8 px kick and one event spray.
- Gore Off and Reduced flashing: the same damage, numbers and ticks as Full.

**By eye (five minutes, game camera, sound off, then on):** hit the dummy with a light, a medium and a heavy hit in a random order; a tester names each one 9 times out of 10 (needs one attack of each weight; until then, the skill showcase). Kill ten chasers in a pack; the tester points at each death without looking at a life bar. Watch one kill of each damage type and name the type. Then stand in a pack of seven: the edge should warn, not flicker.

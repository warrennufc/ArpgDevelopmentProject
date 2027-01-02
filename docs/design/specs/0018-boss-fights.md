# Spec 0018: Boss fights, and the Wrack Mother

Issue: #183 (the lair's missing fight) · Owner: Design (rules, numbers), Gameplay (the fight), Animation and Art (body, marks), Audio (warnings), World & Levels (arenas), QA (tests) · Status: **PROPOSED**. Nothing of it is built. Simulation: [`tools/design/boss_fight.py`](../../../tools/design/boss_fight.py).

**Decided by M and kept:** 0 ms hit-stop; no mana, rage or potions; death costs nothing and puts him back where he entered the zone; killed mobs stay dead; fixed zone levels; every blow over 15% of hero life warns; only heavy blows ignore Dodge; slows on a boss 30% at most; half-length Freeze and Stun on bosses, then a short immunity; standing still is punished; both control schemes get full quality. Everything else here is PROPOSED.

## Goal

A boss is one enemy you learn. You lose, you know why, and the next try goes better. Aim ([game direction](../../production/direction/game.md), PROPOSED there): **a new player wins in about three tries.**

**References and the qualities matched.** (1) Path of Exile 2, as our [research note](../research/combat-feel.md) describes it: bosses with clear wind-ups and ground markers. We take that principle, none of its bosses. (2) [Spec 0006](0006-class-dodge.md)'s measured dodges, and [spec 0003](0003-combat-feel-targets.md): what you see is what hits, and a dodge pressed when the warning starts is always in time.

## Rules: the fight

1. **It starts** when the hero's middle is 3 m inside the arena, on foot, by a dodge or by a skill. On that tick the way in closes behind him, her name and life bar show, and the music changes. She can be hurt from that tick. Her first warning starts **2.0 s** later. Before it starts, nothing hurts her, so nobody shoots her from the road.
2. **There is no walking out.** The way in is shut by something solid that he can see through (World & Levels picks it for each arena). An open arena would let one wrong click in click-to-move throw the fight away. He can always leave by the menu: spec 0011's window tells him the price.
3. **If he dies,** her wind-up ends with no blow (spec 0007 rule 8), helpers vanish and the way in opens. He comes back where he entered the zone (M). On the tick he comes back to life, if she still lives, **she is at full life again** in her place. So no boss is worn down by dying at her.
4. **Nothing is saved during the fight** (spec 0011). Her life and phase are never in a save. Leaving the game goes back to the last save, with her alive and whole.
5. **When she dies,** marks and helpers go out on that tick and both ways open. She stays dead until he starts the zone Fresh (0011 rule 8). Her death is not a save point: her loot is safe once he walks into the next zone or comes within 20 m of a waypoint. If both would die on one tick, the hero's hit counts first (doc 02). An arrow or fire of his that kills her before he comes back to life counts: she stays dead and the loot waits for him.
6. **Loot** is [spec 0010](0010-loot-and-experience.md)'s. One addition: items land 0.8 to 1.6 m from the **edge** of her body, on the hero's side. Measured from her middle they would lie under her.

## Rules: attacks

7. **One attack at a time:** wind-up, contact, rest, turn, then the next. Of the attacks that fit his distance and are off cooldown, she takes the one she used longest ago; on a tie, the first in the table. No dice, so he can learn the order. If none is ready she walks to him.
8. **She turns only after a rest,** on the spot, at 90° a second, until he is within 10° of her nose or 1.5 s have passed. If he is still more than 30° off her nose then, only attacks without a front fit.
9. **Place and direction lock on the wind-up's first tick** (0007 rule 3), and the whole mark shows then. Every attack is aimed at where he stands on that tick. One with a front starts only if he is within 30° of her nose; she squares up to the mark in the first 0.33 s. **Two of her blows** never land within 1.0 s of each other.
10. **Weights:**

| Weight | Damage | Warning, at least | Mark | Ignores Dodge chance | Camera |
| --- | --- | --- | --- | --- | --- |
| Light | 0.6x to under 1.0x | 1.2 s | Light ring style (0007) | No | none |
| Heavy | 1.0x to 1.7x | 1.4 s | Heavy ring style | Yes | 0008's boss slam |

   Every boss blow is over the 15% line at every level, so every one warns. No single blow is over 1.7x: **two in a row never kill an average hero with full life,** in any act.
11. **Everyone can walk out.** From where he stands when the mark appears, the way out is never longer than **4 m**, and a player who reacts in 0.35 s (spec 0007's average) makes it on foot, **even if he is rooted** in the wind-up of a basic attack he began just before he reacted (0002). A dodge is for late answers.
12. **Free floor.** All marks alive together, helpers' too, cover at most a **quarter** of the arena.
13. **Rest.** At least one rest of 2.0 s in any 12 s, always after a heavy blow, with her body low and still. That is when melee earns its damage.
14. **What stops her blows:**

| Answer | Light | Heavy |
| --- | --- | --- |
| Out of the mark | Yes | Yes |
| Dash, Blink (untouchable) | Yes | Yes |
| Leap, in the air | Half | Half |
| Dodge chance | Yes | **No** |
| Block by chance or by a skill, if her middle is in his front 120° | 70% off | 70% off |
| Armor (Physical), resistance, Mana Barrier | Yes | Yes |

15. **Phases.** A boss of acts 1 to 3 has two; the second starts at 50% life. She finishes her attack and its rest, then **2.5 s** pass with no attack while body, sound and music change. Damage lands all that time. Phase 2 brings **one** new attack and **one pair for a near hero, one for a far hero**: two known attacks, the second warning starting as the first blow lands, with no rest or turn between. On that tick the second must be ready and fit where he is now, distance and front. If he has changed either, she rests and turns as usual. So leaving her reach, or getting behind her, breaks a pair. Her hit and warnings never change.
16. **No burst protection.** No damage limit, no untouchable time, no anger timer. The zone is fixed and the hero grows, so a boss he outgrew should fall fast. Doc 04's great gear still needs about 50 s, so he sees both phases.
17. **Helpers** are for bosses that need them: at most 4 swarmers alive, called only in a rest, waiting for their turn in spec 0015's queues. They pay no XP and drop nothing (0010).
18. **Holds and slows** are [spec 0009](0009-status-effects.md)'s; its boss row has the numbers. A Stagger, Freeze or Stun in her wind-up breaks that attack: the mark goes, no blow lands, its cooldown runs, and she chooses again when the hold ends. Once a blow is moving (the Keel Run) a hold waits for its end. Chill slows her walk, her turn, her rests and the **next** wind-up, never one that has begun. The bar carries over into phase 2.
19. **Near and far cost about the same.** Her far kit offers 80 to 100% of the damage a second of her near kit. Every boss can reach a hero at any distance, and only a mark ever drives melee off.
20. **Both control schemes.** Her clickable body is the circle she stands on. Ground that shows under claws or behind the hull takes a ground click, so click-to-move can always click the way out. When she hides the hero or a mark from the camera, the hull turns see-through. Shift and click attacks without walking.

## Rules: the arena

21. **At least 28 m across** both ways (the [levels README](../../world/levels/README.md)'s rule, kept), at most 40 m, round or nearly so, no corner under 90°. Flat.
22. **The inner 80% of each radius is clear:** no solid thing has any part there, except a boss who never moves. A run stops at the first solid thing.
23. **The lair's 36 x 30 m is right for her.** But five solid pieces have their middle inside the inner 80%: two heaps of masonry, the anchor, a gun and the casks. The nearest starts 8.2 m from the centre, in the way of a run, and a few more reach in with an edge. World & Levels moves them out.

## The Wrack Mother

From the repo: a huge crab that wears a ship as its shell, four green eyes on stalks under the bow, one great claw raised and one low, oars still in the hull's ports, a net over the keel. Water is ankle deep and never slows him. Attack names are working names.

- **Body:** a circle of radius 2.5 m, as the zone preview's 5.5 x 4.6 m stand-in. The concept's 15 m hull would fill half the arena: Art scales it. Claws and legs reach over the circle but don't block.
- **Moves:** walks 3.0 m/s and gathers speed as spec 0007 says for heavy, many-legged bodies. Low Claw, High Claw, Net and Keel Run have a front; Hull Drop and Oars don't.
- **The Keel Run** is the exception to 0007: 14 m/s from its first tick, for her legs gather in the wind-up. Her middle stops where his middle was when the mark appeared, or at the first solid thing, and she stops dead. Her hull reaches that spot after (distance − 2.5) ÷ 14 s; it hits a hero in the lane on the tick it touches his middle, once. Her rest starts when she stops.
- **All her damage is Physical,** and nothing she does holds him: she is the first boss.
- **Pairs in phase 2:** near, Low Claw then High Claw; far, Net then Keel Run. **No helpers.**

<!-- boss:attacks -->
| Attack | Weight | Shape | Hero from her middle | Wind-up, s | Rest, s | Cooldown, s | Damage | Phase |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Low Claw | Light | 120° in front, 5.5 m from her middle | up to 5.5 m | 1.2 | 0.6 | 0.0 | 0.8x = 39 | 1, 2 |
| High Claw | Heavy | Circle, radius 2.5 m | up to 6 m | 1.4 | 1.0 | 4.0 | 1.6x = 77 | 1, 2 |
| Hull Drop | Heavy | Circle, radius 6.0 m | up to 6 m | 1.6 | 2.0 | 10.0 | 1.7x = 82 | 1, 2 |
| Net | Light | Circle, radius 2.0 m | 6 m or more | 1.2 | 0.6 | 3.5 | 0.8x = 39 | 1, 2 |
| Keel Run | Heavy | Lane, 5.5 m wide, to 2.5 m past where he stood | 6 m or more | 1.6 | 2.0 | 7.0 | 1.7x = 82 | 1, 2 |
| Oars | Heavy | 8 lines from her, 1 m wide, 14 m long | up to 14 m | 1.4 | 1.0 | 9.0 | 1.6x = 77 | 2 |

1.0x is the boss's hit of level 15, 48.1 before defences. The blow lands as the wind-up ends. Only the Keel Run's comes later, by (distance - 2.5) / 14 s: 0.68 s at 12 m.

| Attack | Farthest way out | Walking it | Spare after a 0.35 s reaction | The same, just rooted in a blow of his own | Share of the arena marked, at most | Of base life |
| --- | --- | --- | --- | --- | --- | --- |
| Low Claw | 2.6 m | 0.57 s | 0.28 s | 0.03 s | 3% | 22% |
| High Claw | 2.5 m | 0.55 s | 0.50 s | 0.25 s | 2% | 44% |
| Hull Drop | 3.1 m | 0.65 s | 0.60 s | 0.35 s | 13% | 47% |
| Net | 2.0 m | 0.47 s | 0.38 s | 0.03 s | 1% | 22% |
| Keel Run | 2.8 m | 0.59 s | 0.66 s | 0.31 s | 22% | 47% |
| Oars | 0.5 m | 0.20 s | 0.85 s | 0.50 s | 11% | 44% |

| The hero fights | Phase | A blow every | Her damage, of doc 04's boss | A rest of 2 s or more every | Shortest time between two blows |
| --- | --- | --- | --- | --- | --- |
| Near, melee | 1 | 2.9 s | 101% | 11 s, 12 s at most | 2.4 s |
| Near, melee | 2 | 2.7 s | 116% | 11 s, 11 s at most | 1.4 s |
| Far, ranged | 1 | 3.4 s | 83% | 8 s, 10 s at most | 2.0 s |
| Far, ranged | 2 | 3.0 s | 100% | 9 s, 12 s at most | 2.2 s |
<!-- /boss:attacks -->

| Attack | What he sees | The answer |
| --- | --- | --- |
| **Low Claw** | The low claw draws back to her side, then rakes the water | Step back; from her flank, go behind her |
| **High Claw** | The raised claw opens over the spot where he stood. After the blow it sticks in the shelf | One step aside, then hit her |
| **Hull Drop** | All legs straighten, the whole ship rises, then falls round her | Get out from under her. Come back: the longest rest |
| **Net** | She drags the net off the keel and throws it where he stood. A hit slows him 30% for 1.5 s: no hold, and a dodge is never slowed | Step aside before the next warning |
| **Keel Run** | She sinks low, eyes drawn in, then runs the lane. She doesn't carry him along | Out to the side, then close in |
| **Oars** (phase 2) | The oars run out of their ports, then shoot out along eight lines, 45° apart. The first points at him | Half a metre aside, into a gap. At 4 m from her middle it is 2.1 m wide |

**How it must read (Animation, Art, Audio).** At the game camera, sound off, her outline alone tells the six wind-ups apart by 0.4 s. Each has its own warning sound on the first tick. Red only in the marks, hostile green only in her eyes. In a rest the eyes droop and the hull lies on the water.

## What it does to a fight

Doc 04's average hero at level 15, act 1's last, where `loot_sim.py` puts the boss too. *Average* and the new player's 70% of heavy blows avoided are doc 04's `moving_hero` and its clumsy hero, themselves assumptions. **ASSUMPTION:** melee fights at 4 m and ranged at 12 m from her middle; she turns 0.4 s for a near hero, 0.2 s for a far one, 1.0 s after a Keel Run; the new player attacks 60% of the time; the good one attacks 85% and avoids 85% and 92%.

<!-- boss:fight -->
She has 6,276 life. Attacked without pause she lasts 71 / 75 / 79 s, inside doc 04's 60 to 120 s. Each cell: Warrior / Ranger / Mage.

| Player | Attacks | Light blows avoided | Heavy avoided | Seconds to kill, fights won | Blows taken in a fight | Blows it takes to kill him | Dies after, s | Wins |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Stands still | 100% | 0 / 0 / 0% | 0% | - / - / - | 5.0 / 4.8 / 6.0 | 5.0 / 4.8 / 6.0 | 13 / 16 / 18 | 0 / 0 / 0% |
| New, first try | 60% | 50 / 70 / 70% | 70% | 118 / 125 / 131 | 9.4 / 7.0 / 11.6 | 9.0 / 6.8 / 12.3 | 64 / 71 / 94 | 19 / 32 / 91% |
| Average | 70% | 50 / 70 / 70% | 80% | 101 / 107 / 113 | 9.0 / 6.1 / 8.2 | 9.2 / 6.5 / 9.7 | 66 / 69 / 86 | 63 / 73 / 98% |
| Good | 85% | 85 / 85 / 85% | 92% | 83 / 88 / 93 | 2.9 / 2.4 / 3.0 | 6.0 / 5.0 / - | 56 / 58 / - | 100 / 99 / 100% |
<!-- /boss:fight -->
**Tries.** **ASSUMPTION:** each try teaches 5 points, of heavy blows avoided and of time attacking, until he is *average*.
<!-- boss:tries -->
| A new player | Wins try 1 | Try 2 | Try 3 | Try 4 | Has won within three | Tries on average |
| --- | --- | --- | --- | --- | --- | --- |
| Warrior | 19% | 36% | 63% | 63% | 81% | 2.6 |
| Ranger | 32% | 51% | 73% | 73% | 91% | 2.1 |
| Mage | 91% | 95% | 98% | 98% | 100% | 1.1 |
<!-- /boss:tries -->
**If a number is wrong** (one change at a time):
<!-- boss:wrong -->
| What is different | New, first try, wins | Average, wins | Tries a new player needs |
| --- | --- | --- | --- |
| **As above** | 19 / 32 / 91% | 63 / 73 / 98% | 2.6 / 2.1 / 1.1 |
| Avoids 10 points more of every blow | 62 / 70 / 99% | 96 / 97 / 100% | 1.4 / 1.3 / 1.0 |
| Avoids 10 points fewer | 2 / 6 / 63% | 21 / 30 / 88% | 6.3 / 4.7 / 1.5 |
| Attacks 10 points more of the time | 23 / 40 / 92% | 72 / 77 / 98% | 2.3 / 1.9 / 1.1 |
| Attacks 10 points less | 11 / 22 / 87% | 54 / 64 / 97% | 3.0 / 2.5 / 1.1 |
| Learns nothing from a try | 19 / 32 / 91% | 63 / 73 / 98% | 5.3 / 3.1 / 1.1 |
| Comes two levels early | 4 / 12 / 74% | 37 / 49 / 94% | 4.1 / 3.2 / 1.3 |
| Comes two levels late | 35 / 50 / 95% | 79 / 84 / 99% | 2.0 / 1.7 / 1.1 |
| Every full Stagger bar breaks a wind-up it meets | 30 / 38 / 91% | 78 / 79 / 98% | 2.1 / 1.9 / 1.1 |
| The barrier refills after 12 s without damage, not 4 | 19 / 32 / 48% | 63 / 73 / 81% | 2.6 / 2.1 / 1.7 |
| Her damage +10% | 9 / 20 / 79% | 47 / 62 / 96% | 3.4 / 2.6 / 1.2 |
<!-- /boss:wrong -->

**What this says.**

- **The Warrior and the Ranger come near the aim on paper:** 2.6 and 2.1 tries, 81 and 91% within three. If a try teaches nothing, 5.3 and 3.1. Whoever stands still is dead in under 20 s.
- **The Mage does not.** She wins 91% of first tries. Blows come seconds apart, so her barrier often refills between them. A pack rarely gives her those 4 s. Question 2.
- **The avoid rate decides everything.** Ten points move the Warrior's first try from 19% to 2% or 62%. So these numbers are a start, and only a playtest can set them. First lever: her damage, 10% at a time. Then the rests.
- **Her life stays as it is:** doc 04's 60 to 120 s holds. Won fights take 83 to 131 s.
- **Level and Stagger count:** two levels early costs the Warrior 1.5 more tries, two levels late saves 0.6. If he fills her bar about every 11 s (0009's table), he wins 30% of first tries.

**Worked example.** Level 15 Warrior, 215 life. She raises the High Claw: 1.6 x 48.1 = 77.0. He reacts after 0.35 s, needs 0.55 s to walk 2.5 m and is out with 0.50 s left; then her rest gives him 1.0 s, one or two swings. Had he stood, his 88 Armor removes 90% x 88 / (88 + 385) = 16.8%, and 64 of his 215 life are gone.

**The walk back.** Entered on foot: 271 m from the zone's start to the arena, 45 s. From the waypoint 56 m, 9 s (measured on the walkable floor, 6 m/s). Question 1.

## The other three bosses

The same attack table with the other acts' life and hit:

<!-- boss:acts -->
| Act | Life | Hit, 1.0x | Killed without pause in | Doc 04 | New, first try, wins | Average, wins |
| --- | --- | --- | --- | --- | --- | --- |
| 1, level 15 | 6,276 | 48 | 71 / 75 / 79 s | 60 to 120 s | 19 / 32 / 91% | 63 / 73 / 98% |
| 2, level 30 | 15,135 | 96 | 77 / 81 / 83 s | 60 to 120 s | 9 / 23 / 74% | 50 / 65 / 96% |
| 3, level 45 | 30,880 | 190 | 72 / 76 / 76 s | 60 to 120 s | 12 / 26 / 79% | 48 / 67 / 96% |
| 4, level 60 | 62,137 | 372 | 84 / 89 / 87 s | 60 to 150 s | 4 / 18 / 68% | 36 / 60 / 92% |
<!-- /boss:acts -->

The same rhythm gets harder by itself, and elemental damage, which Armor doesn't stop, is not in it. So later bosses need new questions, not bigger hits. Mechanics only, no story.

| | Lord Marshal Fergal the Unlit (act 2) | The Thorn Abbess (act 3) | Iseult the Black Queen (act 4) |
| --- | --- | --- | --- |
| Arena today | 36 x 31 m, clear | 39 x 32 m, solid canes beside her place | Hall 33 x 38 m in the plan, 29 x 32 m by its layout radii; clear |
| Body | Man-like: radius at most 1.0 m, so Dash and Leap go through | Rooted: never moves, never turns her back | Man-like |
| New question | **When?** Strings of two or three light blows (his exception to rule 7's rest); the rest comes only after the last | **Where?** Ground is taken and given back; he chooses where to stand | **Which?** One attack from each boss before, in other shapes |
| Needs | Chases fast, so far heroes must move. One heavy Frost blow may Freeze at full Chill (0009) | Reaches all the floor. A free strip for melee beside her at all times. 4 swarmers at most | Three phases, at 66% and 33%, one new attack in each |
| Must not | Hold more than 0009 allows | Cover over a quarter with lasting ground | Last over doc 04's 150 s |
| Damage | Physical, Frost | Physical, Chaos | Fire, Lightning, Chaos |

## What this changes elsewhere

| Where | Change | Who |
| --- | --- | --- |
| 0003 "Boss tell"; 0015's warnings table, boss row | 1.2 s light, 1.4 s heavy; ring as its weight | Design |
| 0010 rule 2; 0007 rule 7 | Items land from the edge of a wide body; a boss is whole again once the dead hero is back | Design |
| Doc 03, telegraph table | A boss's biggest blow is 1.7 times its row | Design |
| Levels README, "Boss zones" | Rules 21 and 22. It says a death costs a short walk from the waypoint, but 0011 rule 10 puts him where he entered: question 1 | World & Levels |
| Lair and Queen's Rath layouts | Five solid pieces move; the gully mouth closes. Which hall is meant, 33 x 38 or 29 x 32 m? Both pass rule 21 | World & Levels |
| CI | `test_boss_fight.py` and `boss_fight.py --check`, beside the smith's | QA |

## How sure this is, and out of scope

The model knows no places. It takes the avoid rates as given, so it can't say if the Oars are harder than the Net. It gives melee and ranged the same time attacking, though a Warrior who must run back in may attack less. Targe builds, food and single skills are left out. `fundamentals.json` still has the axe at 0.40 s; the game's is 0.25. When that is corrected, run `boss_fight.py --write`.

Out of scope: her model and clips, the look of the life bar, music, lore, other bosses' attack tables, elites, the endgame.

## How to test

**Now:** `tools/design/test_boss_fight.py`: the hero against doc 04, rules 7 to 15 and 19 on her table, and doc 04's boss time in all four acts.

**When built,** real scene, 60 and 120 Hz, both control schemes, numbers read from the data:

- **Start:** at 2.9 m inside nothing happens; at 3.1 m the way closes and her first warning starts 2.0 s later (± 1 tick). An arrow shot at her from the road does nothing.
- **Order:** an idle hero who cannot die, beside her for 60 s: attacks come in the order of `turns(False, still=True)`, each blow within ± 1 tick. One who can die does so in 10 to 14 s, each class (worked out: 11 to 13).
- **Keel Run:** a hero 12 m away is hit 1.6 + 9.5 ÷ 14 = 2.28 s after its mark appears, and her middle ends within 0.1 m of where his was.
- **Turn and pairs:** a hero put 90° off her nose in a rest: 0.89 s after the rest (80° at 90° a second) the next warning starts. In phase 2, a hero behind her as the Low Claw lands breaks the pair.
- **Marks:** 5 cm inside each shape he is hit, 5 cm outside he is not; moving never moves the mark. In 10 minutes the marks never cover over 25% of the arena.
- **Way out,** from the farthest place in the table: an axe or bow attack begun 0.34 s after the first tick, then walking with the key held: no damage. Nor with each class's dodge on the first tick.
- **Defences:** 1,000 heavy blows on a Ranger: none dodged by chance. A targe's block from the front takes 70% off.
- **Phase and holds:** at 50% in a wind-up, that blow still lands, she rests, then 2.5 s pass without a warning. Killed from 51% in one blow, she dies with no phase 2. A full bar in the Hull Drop's wind-up: mark gone on that tick, no blow.
- **Death:** he dies at 30% of her life: still 30% until he is back to life, then 100% in her place, the way open. An arrow in flight that kills her in between: dead for good. Quitting: 100%. She dies: both ways open; after a save and load she is still dead.

**Playtest (M or QA, three people a class who have not seen her):** count tries; the middle one of nine should be 2 to 4. After each death ask what killed him: 8 of 10 answers must be right. Then ask when he could hit her safely.

## Questions for M

1. **May a death in a boss arena put him at the zone's waypoint, if he has woken it?** *Recommended: yes.* 9 s back instead of 45 s. It is an exception to your rule, so until you say yes, the rule stands.
2. **The Mage is too safe here.** *Recommended: playtest first; if she still wins too easily, her barrier waits 12 s in a boss fight instead of 4.* That gives 48% of first tries and 1.7 tries: closer, still under the aim.
3. **Is a boss at full life again after he dies?** *Recommended: yes.* Otherwise every boss falls after enough deaths, without learning her.
4. **Does the way in close?** *Recommended: yes,* with the menu as the way out.

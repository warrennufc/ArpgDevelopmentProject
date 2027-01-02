# Spec 0018: Boss fights, and the Wrack Mother

Issue: #183 (the lair's missing fight) · Owner: Design (rules, numbers), Gameplay (the fight), Animation and Art (body, marks), Audio (warnings), World & Levels (arenas), QA (tests) · Status: **PROPOSED**. Nothing of it is built. Simulation: [`tools/design/boss_fight.py`](../../../tools/design/boss_fight.py).

**Decided by M and kept:** 0 ms hit-stop; no mana, rage or potions; death costs nothing and puts him back where he entered the zone; killed mobs stay dead; fixed zone levels; every blow over 15% of hero life warns; only heavy blows ignore Dodge; slows on a boss 30% at most; half-length Freeze and Stun on bosses, then a short immunity; standing still is punished; both control schemes get full quality. Everything else here is PROPOSED.

## Goal

A boss is one enemy you learn. You lose, you know why, and the next try goes better. Aim ([game direction](../../production/direction/game.md), PROPOSED there): **a new player wins in about three tries.**

**References and the qualities matched.** (1) Path of Exile 2, as our [research note](../research/combat-feel.md) describes it: bosses with clear wind-ups and ground markers. We take that principle, none of its bosses. (2) [Spec 0006](0006-class-dodge.md)'s measured dodges, and [spec 0003](0003-combat-feel-targets.md): what you see is what hits, and a dodge pressed when the warning starts is always in time.

## Rules: the fight

1. **It starts** when the hero's middle is 3 m inside the arena, on foot, by a dodge or by a skill. On that tick the way in closes behind him, her name and life bar show, and the music changes. She can be hurt from that tick. Her first warning starts **2.0 s** later. Before it starts, nothing hurts her, so nobody shoots her from the road.
2. **There is no walking out.** The way in is shut by something solid that he can see through (World & Levels picks it for each arena). An open arena would let one wrong click in click-to-move throw the fight away. He can always leave by the menu: spec 0011's window tells him the price.
3. **If he dies,** her wind-up ends with no blow (spec 0007 rule 8), helpers vanish and the way in opens. He comes back where he entered the zone (M). **She is at full life again,** in her place. So each try is a whole fight, and a boss can't be worn down by dying at her.
4. **Nothing is saved during the fight** (spec 0011). Her life and phase are never in a save. Leaving the game goes back to the last save, with her alive and whole.
5. **When she dies,** marks and helpers go out on that tick and both ways open. She stays dead until he starts the zone Fresh (0011 rule 8). Her death is not a save point: her loot is safe once he walks into the next zone or comes within 20 m of a waypoint. If both would die on one tick, the hero's hit counts first (doc 02). If he is dead already and his arrow or fire kills her, she stays dead and the loot waits for him.
6. **Loot** is [spec 0010](0010-loot-and-experience.md)'s. One addition: items land 0.8 to 1.6 m from the **edge** of her body, on the hero's side. Measured from her middle they would lie under her.

## Rules: attacks

7. **One attack at a time:** wind-up, contact, rest, then the next. Of the attacks that fit his distance and are off cooldown, she takes the one she used longest ago; on a tie, the first in the table. No dice, so he can learn the order. If none is ready she walks to him. An attack with a front fits only if he is within 60° of her nose.
8. **Direction and place lock on the wind-up's first tick** (0007 rule 3), and the whole mark shows on that tick. She turns only between attacks.
9. **Two blows never land within 1.0 s of each other.**
10. **Weights:**

| Weight | Damage | Warning, at least | Mark | Ignores Dodge chance | Camera |
| --- | --- | --- | --- | --- | --- |
| Light | 0.6x to under 1.0x | 1.0 s | Light ring style (0007) | No | none |
| Heavy | 1.0x to 1.7x | 1.2 s | Heavy ring style | Yes | 0008's boss slam |

   Every boss blow is over the 15% line at every level, so every one warns. No single blow is over 1.7x: **two in a row never kill an average hero with full life,** in any act.
11. **Everyone can walk out.** From where he stands when the mark appears, the way out is never longer than **4 m**, and a player who reacts in 0.35 s (spec 0007's average) makes it on foot. A dodge is for late answers.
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

15. **Phases.** A boss of acts 1 to 3 has two; the second starts at 50% life. She finishes her attack and its rest, then **2.5 s** pass with no attack while body, sound and music change. Damage lands all that time. Phase 2 brings **one** new attack and **one** pair: two known attacks, the second warning starting as the first blow lands. Her hit and warnings never change.
16. **No burst protection.** No damage limit, no untouchable time, no anger timer. The zone is fixed and the hero grows, so a boss he outgrew should fall fast. Doc 04's great gear still needs about 50 s, so he sees both phases.
17. **Helpers** are for bosses that need them: at most 4 swarmers alive, called only in a rest, waiting for their turn in spec 0015's queues. They pay no XP and drop nothing (0010).
18. **Holds and slows** are [spec 0009](0009-status-effects.md)'s; its boss row has the numbers. A Stagger, Freeze or Stun in her wind-up breaks that attack: the mark goes, no blow lands, its cooldown runs, and she chooses again when the hold ends. Once a blow is moving (the Keel Run) a hold waits for its end. Chill slows her walk, her turn, her rests and the **next** wind-up, never one that has begun. The bar carries over into phase 2.
19. **Near and far cost about the same.** Her kit for a far hero offers 85 to 100% of the damage a second of her near kit. Every boss can reach a hero at any distance, and only a mark ever drives melee off.
20. **Both control schemes.** Her clickable body is the circle she stands on. Ground that shows under claws or behind the hull takes a ground click, so click-to-move can always click the way out. When she hides the hero or a mark from the camera, the hull turns see-through. Shift and click attacks without walking.

## Rules: the arena

21. **At least 28 m across** both ways (the [levels README](../../world/levels/README.md)'s rule, kept), at most 40 m, round or nearly so, no corner under 90°. Flat.
22. **The inner 80% of each radius is clear:** no solid thing has any part there, except a boss who never moves. A run stops at the first solid thing.
23. **The lair's 36 x 30 m is right for her.** But four solid pieces have their middle inside the inner 80%: two heaps of masonry, the anchor and a gun. The nearest starts 8.2 m from the centre, in the way of a 14 m run, and a few more reach in with an edge. World & Levels moves them out.

## The Wrack Mother

From the repo: a huge crab that wears a ship as its shell, four green eyes on stalks under the bow, one great claw raised and one low, oars still in the hull's ports, a net over the keel. Water is ankle deep and never slows him. Attack names are working names.

- **Body:** a circle of radius 2.5 m, as the zone preview's 5.5 x 4.6 m stand-in. The concept's 15 m hull would fill half the arena: Art scales it. Claws and legs reach over the circle but don't block.
- **Moves:** walks 3.0 m/s, turns 90° a second between attacks. Gathers speed as spec 0007 says for many-legged heavy bodies.
- **All her damage is Physical,** and nothing she does holds him: she is the first boss.
- **Pairs in phase 2:** Low Claw then High Claw, Net then Keel Run. **No helpers.**

<!-- boss:attacks -->
| Attack | Weight | Shape | Hero from her middle | Wind-up, s | Contact, s | Rest, s | Cooldown, s | Damage | Phase |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Low Claw | Light | 120° in front, 5.5 m from her middle | under 6 m | 1.0 | 0.0 | 0.8 | 0.0 | 0.7x = 34 | 1, 2 |
| High Claw | Heavy | Circle, radius 2.5 m | under 6 m | 1.2 | 0.0 | 1.4 | 4.0 | 1.4x = 67 | 1, 2 |
| Hull Drop | Heavy | Circle, radius 6.0 m | under 6 m | 1.6 | 0.0 | 2.4 | 10.0 | 1.7x = 82 | 1, 2 |
| Net | Light | Circle, radius 2.0 m | 6 to 14 m | 1.0 | 0.0 | 0.8 | 3.5 | 0.7x = 34 | 1, 2 |
| Keel Run | Heavy | Lane, 5.5 m wide, 14 m long | 6 to 14 m | 1.5 | 0.8 | 2.0 | 7.0 | 1.7x = 82 | 1, 2 |
| Oars | Heavy | 8 lines from her, 1 m wide, 14 m long | any | 1.3 | 0.0 | 1.2 | 9.0 | 1.4x = 67 | 2 |

1.0x is the boss's hit of level 15, 48.1 before defences.

| Attack | Farthest way out | Walking it | Time to spare after a 0.35 s reaction | Share of the arena marked | Of base life |
| --- | --- | --- | --- | --- | --- |
| Low Claw | 2.6 m | 0.57 s | 0.08 s | 3% | 19% |
| High Claw | 2.5 m | 0.55 s | 0.30 s | 2% | 39% |
| Hull Drop | 3.1 m | 0.65 s | 0.60 s | 13% | 47% |
| Net | 2.0 m | 0.47 s | 0.18 s | 1% | 19% |
| Keel Run | 2.8 m | 0.59 s | 0.56 s | 9% | 47% |
| Oars | 0.5 m | 0.20 s | 0.75 s | 11% | 39% |

| The hero fights | Phase | A blow every | Her damage, of doc 04's boss | A rest of 2 s or more every | Shortest time between two blows |
| --- | --- | --- | --- | --- | --- |
| Near, melee | 1 | 2.7 s | 101% | 11 s, 11 s at most | 2.0 s |
| Near, melee | 2 | 2.5 s | 113% | 10 s, 10 s at most | 1.2 s |
| Far, ranged | 1 | 3.0 s | 91% | 7 s, 9 s at most | 1.8 s |
| Far, ranged | 2 | 2.6 s | 104% | 7 s, 10 s at most | 1.0 s |
<!-- /boss:attacks -->

| Attack | What he sees | The answer |
| --- | --- | --- |
| **Low Claw** | The low claw draws back to her side, then rakes the water | Step back; from her flank, go behind her |
| **High Claw** | The raised claw opens over the spot where he stood. After the blow it sticks in the shelf | One step aside, then hit her |
| **Hull Drop** | All legs straighten, the whole ship rises, then falls round her | Get out from under her. Come back: the longest rest |
| **Net** | She drags the net off the keel and throws it where he stood. A hit slows him 30% for 1.5 s: no hold, and a dodge is never slowed | Step aside before the next warning |
| **Keel Run** | She sinks low, eyes drawn in, and runs the lane. The blow lands as her hull reaches him, once. She doesn't carry him along | Out to the side, then close in |
| **Oars** (phase 2) | The oars run out of their ports, then shoot out along eight lines | Stand in a gap. At 4 m from her middle it is 2.1 m wide |

**How it must read (Animation, Art, Audio).** At the game camera, sound off, her outline alone tells the six wind-ups apart by 0.4 s. Each has its own warning sound on the first tick. Red only in the marks, hostile green only in her eyes. In a rest the eyes droop and the hull lies on the water.

## What it does to a fight

Doc 04's average hero at level 15, act 1's last level, where the loot simulation puts the act's boss too. Three levels of play, and a new player's first try. *Average* and the new player's 70% of heavy blows avoided are doc 04's `moving_hero` and its clumsy hero, themselves assumptions. **ASSUMPTION:** the new player attacks 60% of the time; the good one attacks 85% and avoids 85% and 92%.

<!-- boss:fight -->
She has 6,276 life. Attacked without pause she lasts 71 / 75 / 79 s, inside doc 04's 60 to 120 s. Each cell: Warrior / Ranger / Mage.

| Player | Attacks | Light blows avoided | Heavy avoided | Seconds to kill, fights won | Blows taken in a fight | Blows it takes to kill him | Dies after, s | Wins |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Stands still | 100% | 0 / 0 / 0% | 0% | - / - / - | 7.0 / 5.0 / 6.0 | 7.0 / 5.0 / 6.0 | 18 / 17 / 17 | 0 / 0 / 0% |
| New, first try | 60% | 50 / 70 / 70% | 70% | 118 / 125 / 131 | 10.6 / 7.4 / 13.0 | 10.1 / 7.2 / 12.8 | 65 / 69 / 89 | 21 / 20 / 83% |
| Average | 70% | 50 / 70 / 70% | 80% | 101 / 107 / 113 | 10.0 / 6.8 / 9.4 | 10.1 / 7.3 / 9.3 | 66 / 72 / 65 | 70 / 64 / 98% |
| Good | 85% | 85 / 85 / 85% | 92% | 83 / 88 / 93 | 3.1 / 2.7 / 3.5 | 7.0 / 5.9 / - | 60 / 66 / - | 100 / 99 / 100% |
<!-- /boss:fight -->

**Tries.** **ASSUMPTION:** each try teaches 5 points, of heavy blows avoided and of time attacking, until he is *average*.

<!-- boss:tries -->
| A new player | Wins try 1 | Try 2 | Try 3 | Try 4 | Has won within three | Tries on average |
| --- | --- | --- | --- | --- | --- | --- |
| Warrior | 21% | 46% | 70% | 70% | 87% | 2.4 |
| Ranger | 20% | 42% | 64% | 64% | 84% | 2.5 |
| Mage | 83% | 93% | 98% | 98% | 100% | 1.2 |
<!-- /boss:tries -->

**If a number is wrong** (one change at a time):

<!-- boss:wrong -->
| What is different | New, first try, wins | Average, wins | Tries a new player needs |
| --- | --- | --- | --- |
| **As above** | 21 / 20 / 83% | 70 / 64 / 98% | 2.4 / 2.5 / 1.2 |
| Avoids 10 points more of every blow | 72 / 70 / 97% | 98 / 96 / 100% | 1.3 / 1.4 / 1.0 |
| Avoids 10 points fewer | 2 / 3 / 49% | 24 / 24 / 82% | 5.8 / 5.3 / 1.7 |
| Attacks 10 points more of the time | 30 / 30 / 89% | 76 / 73 / 98% | 2.1 / 2.1 / 1.1 |
| Attacks 10 points less | 13 / 16 / 80% | 64 / 63 / 96% | 2.8 / 2.7 / 1.2 |
| Learns nothing from a try | 21 / 20 / 83% | 70 / 64 / 98% | 5.0 / 5.3 / 1.2 |
| Comes two levels early | 6 / 8 / 67% | 43 / 45 / 92% | 3.8 / 3.7 / 1.4 |
| Comes two levels late | 41 / 40 / 92% | 85 / 81 / 99% | 1.8 / 1.8 / 1.1 |
| Every full Stagger bar breaks a wind-up it meets | 32 / 29 / 83% | 77 / 73 / 98% | 2.1 / 2.2 / 1.2 |
| The barrier refills after 12 s without damage, not 4 | 21 / 20 / 39% | 70 / 64 / 79% | 2.4 / 2.5 / 1.9 |
| Her damage +10% | 11 / 14 / 72% | 54 / 54 / 94% | 3.1 / 3.0 / 1.3 |
<!-- /boss:wrong -->

**What this says.**

- **The Warrior and the Ranger meet the aim on paper:** 2.4 and 2.5 tries, 84 to 87% within three. If a try teaches nothing it is 5. A standing hero of any class is dead in under 20 s.
- **The Mage does not.** She wins 83% of first tries. Blows come several seconds apart, so her barrier often refills between them. A pack rarely gives her those 4 s. Question 2.
- **The avoid rate decides everything.** Ten points move 21% to 2% or 72%. So these numbers are a start, and only a playtest can set them. First lever: her damage, 10% at a time. Then the rests.
- **Life stays as it is:** doc 04's 60 to 120 s holds. Real wins take 83 to 131 s.
- **Level and Stagger count:** two levels early costs the Warrior 1.4 more tries, two levels late saves 0.6. If he fills her bar every 11 s (0009's table), he wins 32% of first tries instead of 21%.

**Worked example.** Level 15 Warrior, 215 life. She raises the High Claw: 1.4 x 48.1 = 67.4. He reacts after 0.35 s, needs 0.55 s to walk 2.5 m and is out with 0.30 s left; then her rest gives him 1.4 s, one or two swings. Had he stood, his 88 Armor removes 90% x 88 / (88 + 337) = 18.7%, and 55 of his 215 life are gone.

**The walk back.** Entered on foot: 271 m from the zone's start to the arena, 45 s. From the waypoint 56 m, 9 s (measured on the walkable floor, 6 m/s). Question 1.

## The other three bosses

The same attack table with the other acts' life and hit:

<!-- boss:acts -->
| Act | Life | Hit, 1.0x | Killed without pause in | Doc 04 | New, first try, wins | Average, wins |
| --- | --- | --- | --- | --- | --- | --- |
| 1, level 15 | 6,276 | 48 | 71 / 75 / 79 s | 60 to 120 s | 21 / 20 / 83% | 70 / 64 / 98% |
| 2, level 30 | 15,135 | 96 | 77 / 81 / 83 s | 60 to 120 s | 13 / 16 / 70% | 54 / 62 / 93% |
| 3, level 45 | 30,880 | 190 | 72 / 76 / 76 s | 60 to 120 s | 12 / 17 / 71% | 57 / 62 / 93% |
| 4, level 60 | 62,137 | 372 | 84 / 89 / 87 s | 60 to 150 s | 5 / 11 / 59% | 43 / 54 / 89% |
<!-- /boss:acts -->

The same rhythm gets harder by itself, and elemental damage, which Armor doesn't stop, is not in it. So later bosses need new questions, not bigger hits. Mechanics only; no story is meant.

| | Lord Marshal Fergal the Unlit (act 2) | The Thorn Abbess (act 3) | Iseult the Black Queen (act 4) |
| --- | --- | --- | --- |
| Arena today | 36 x 31 m, clear | 39 x 32 m, solid canes beside her place | 33 x 38 m hall, clear |
| Body | Man-like: radius at most 1.0 m, so Dash and Leap go through | Rooted: never moves, never turns her back | Man-like |
| New question | **When?** Strings of two or three light blows; the rest comes only after the last | **Where?** Ground is taken and given back; he chooses where to stand | **Which?** One attack from each boss before, in other shapes |
| Needs | Chases fast, so far heroes must move. One heavy Frost blow may Freeze at full Chill (0009) | Reaches all the floor. A free strip for melee beside her at all times. 4 swarmers at most | Three phases, at 66% and 33%, one new attack in each |
| Must not | Hold more than 0009 allows | Cover over a quarter with lasting ground | Last over doc 04's 150 s |
| Damage | Physical, Frost | Physical, Chaos | Fire, Lightning, Chaos |

## What this changes elsewhere

| Where | Change | Who |
| --- | --- | --- |
| 0003, "Boss tell" | At least 1.0 s, for every boss blow | Design |
| 0015, its warnings table | Boss row: "1.0 s light, 1.2 s heavy; ring as its weight" | Design |
| 0010 rule 2 | Items land from the edge of a body wider than 0.8 m | Design |
| 0007 rule 7, "heals" | A boss is whole again after a hero's death | Design |
| Doc 03, telegraph table | A boss's biggest blow is 1.7 times its row | Design |
| Levels README, "Boss zones" | Rules 21 and 22. It says a death costs a short walk from the waypoint, but 0011 rule 10 puts him where he entered: question 1 | World & Levels |
| Lair layout | Four solid pieces move; the gully mouth closes | World & Levels |
| CI | `test_boss_fight.py` and `boss_fight.py --check`, beside the smith's | QA |

## How sure this is, and out of scope

The model knows no places. It takes the avoid rates as given, so it can't say if the Oars are harder than the Net. It gives melee and ranged the same time attacking, though a Warrior who must run back in may attack less. Targe builds, food and single skills are left out.

Out of scope: her model and clips, the life bar's look, the music, lore, other bosses' attack tables, elites, the endgame, achievements.

## How to test

**Now:** `tools/design/test_boss_fight.py`: the hero against doc 04, rules 9 to 13 and 19 on her table, the phase change, and doc 04's boss time in all four acts.

**When built,** real scene, 60 and 120 Hz, both control schemes, numbers read from the data:

- **Start:** at 2.9 m inside nothing happens; at 3.1 m the way closes, and her first warning starts 2.0 s later (± 1 tick). An arrow shot at her from the road does nothing.
- **Order:** an idle hero beside her for 60 s: attacks come in the order `turns()` prints, each blow within ± 1 tick.
- **What you see is what hits:** for each shape, 5 cm inside the mark he is hit and 5 cm outside he is not. Moving in the wind-up never moves the mark.
- **Way out:** for each attack, from the farthest place in the table: walking 0.35 s after the first tick takes no damage. So does each class's dodge on that tick.
- **Floor:** in 10 minutes of fight the marks never cover over 25% of the arena.
- **Blocks:** 1,000 heavy blows on a Ranger: none dodged by chance. Blocked from the front by a targe, 70% goes.
- **Phase:** at 50% in a wind-up, that blow still lands; then 2.5 s without a warning. Killed from 51% in one blow, she dies with no phase 2.
- **Holds:** a full bar in the Hull Drop's wind-up: mark gone on that tick, no blow.
- **Death:** he dies at 30% of her life: back at 100%, in her place, the way open. The same after quitting. She dies: both ways open; after a save and load she is still dead.
- **Damage:** a hero who stands still dies in 12 to 18 s, each class (worked out: 13.4 to 15.8 s).

**Playtest (M or QA, three people a class who have not seen her):** count tries; the middle one of nine should be 2 to 4. After each death ask what killed him: 8 of 10 answers must be right. Then ask when he could hit her safely.

## Questions for M

1. **May a death in a boss arena put him at the zone's waypoint, if he has woken it?** *Recommended: yes.* 9 s back instead of 45 s. It is an exception to your rule, so until you say yes, the rule stands.
2. **The Mage is too safe here.** *Recommended: playtest first; if she still wins too easily, her barrier waits 12 s in a boss fight instead of 4.* That gives 39% and 1.9 tries.
3. **Is a boss at full life again after he dies?** *Recommended: yes.* Otherwise every boss falls after enough deaths, without learning her.
4. **Does the way in close?** *Recommended: yes,* with the menu as the way out.

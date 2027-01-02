# Spec 0019: Magic and rare enemies

Owner: Design (rules, numbers), Gameplay (traits), Art, Animation and Audio (signs), World & Levels (placing), QA (tests) · Status: **PROPOSED** by Design. Nothing of it is built. `tools/design/rank_fight.py` works out every table below.

**Decided by M and kept:** blue for magic and yellow for rare **loot**; only heavy attacks ignore Dodge; any attack over 15% of hero life is warned; standing still is punished; fixed zone levels; 0 ms hit-stop; surfaces and weather never change a fight. **Already in `fundamentals.json`, PROPOSED there:** magic ×2 life and ×1.15 damage, rare ×5 and ×1.35.

## Goal

You see blue or yellow, read one or two words, look at the body, and change how you fight. Today a rare is only a longer fight, and most heroes win it without moving.

**References and the qualities matched.** (1) [Spec 0007](0007-test-mobs.md): a blow you can see coming, in a place that is locked. (2) The [skill pages](../skills/README.md): an enemy type is a question, and every class has an answer. (3) Genre principle, from Diablo 3 and Grim Dawn: a champion is a known enemy with a twist, told by colour and name. The traits come from our own water, wind, dark and weight.

## Rules: who they are

1. **A magic pack** is an ordinary pack with **two magic chasers or two magic ranged enemies, or one magic bruiser** (from act 2). They share one trait. A **rare** is one enemy with its own traits; the rest of its pack is ordinary.
2. **Who may be rare:** chasers and ranged enemies. A rare bruiser would have 12.5 chasers of life, which is an elite's job. Swarmers are the crowd and too small for a sign: never magic, never rare. Supports and ambushers wait for their own numbers. Bosses, elites, neutral and summoned animals never.
3. **How many traits.** Magic: 1. Rare: 1 in act 1, 2 from act 2 on, never more.
4. **Three families, each with its own place on the body:** *Hide* (harder to hurt) on the trunk, *Blow* (strikes differently) on what it strikes with, *Way* (moves or changes over time) around it and on the ground behind it. At most one of each, and never a pair from "Never with".
5. **The roll** is made when a fresh zone instance opens, and stays when the hero dies. Each zone deals its traits like cards: none comes twice before all that fit have come once. The layout may fix a pack's traits.
6. **Nothing else changes.** Creature, attacks and weak point stay. Holds follow [spec 0009](0009-status-effects.md): a rare has the bar of 200 and the longer rests, a magic one is like a normal mob.
7. **The roll knows the hero's class, never his build or gear,** and the trait's tooltip says so. Only Resistant uses it: a Mage meets Fire, Frost or Lightning, a Ranger Fire or Chaos, each as likely. These are the elements of his class's skills. A Warrior doesn't meet Resistant: no skill of his deals an element, only a mod on his weapon can, so it would be almost empty. It is drawn again.
8. **Packs.** [Spec 0015](0015-packs-and-warnings.md) owns recipes. This spec asks it for a row **Magic**, 5 swarmers and 2 magic chasers (6.0 chasers of life), in act 2 with 7 swarmers (6.8); and for **7 swarmers instead of 10 in act 2's Rare** (7.8, the price of act 2's ordinary packs).
9. **How many.** About one ordinary pack in four becomes magic. That gives the 8% magic enemies the average hero's gear counts on (`loot_sim.py`). Until 0015 is in, a magic one replaces two normal ones of its kind: the same life, the same XP.
10. **Not the bestiary's elites.** An [elite](../creatures/bestiary.md) is one of three named creatures an act, with its own body, clearing, death and one hand-made mechanic. It never flinches and **never has a trait**.

**Recognising one.** Rarity colours stand only on the **name plate**, never on the ground or the body.

| | Magic | Rare |
| --- | --- | --- |
| Size | ×1.1, a man 97 px tall at 1080p | ×1.25, 110 px (normal 88) |
| Plate above the head, from 15 m | Blue `#7FB2FF` on dark, **one notch**. On the nearest of the two; the other shows its bar | Yellow `#F2D64B` on dark, **two notches**, twice as wide |
| Text | "Ebbing Grey Wolf", 16 px | "Grey Wolf", 16 px; below it "Nimble, Ebbing", 14 px, white |
| Ring under its feet | The usual green one | The same, with a double line |
| Hit reaction (0008 rule 4) | As its role | Flinches on heavy hits only, never pushed, as a bruiser |

- Body, stopping place and strike circle grow by the same factor, so the weapon still lands in its circle.
- Yellow lies 47° of hue from the warning red, blue 147°; the notches help who can't tell colours apart. Red rings are drawn over plates. No invented names: story is on hold.

**Its death** is the usual one of its body and damage type ([spec 0008](0008-hit-feedback-and-deaths.md) rules 8 and 9). Every sign, trait and blow on its way ends on the killing tick; nothing explodes or stays behind. Loot is [spec 0010](0010-loot-and-experience.md)'s: a magic enemy drops an item 15% of the time, a rare one always 1 or 2. XP ×2 and ×6.

## The ten traits

"Taken" multiplies damage after Armor and resistance. Armoured, Nimble, Veiled and Resistant are the skill pages' types. C chaser, R ranged, B magic bruiser.

| Trait, family | You see, on a man and on a beast | Rule | Melee answer | Ranged answer | Who, from act | Never with |
| --- | --- | --- | --- | --- | --- | --- |
| **Armoured**, Hide | Thick slabs (mail, bog oak, plate) on chest and shoulders; on a beast along neck and flanks. Dull clank | Armor by the formula below | Heavy skills, Bleed | Heavy shots, poison, any element | C B, 2 | Steeped, Ebbing, Galebound |
| **Nimble**, Hide | Starved to a narrow outline, bare of cloth or mane, always shifting its feet. It leans out of a missed blow, with a whisk of air | 20% Dodge, never against heavy hits, ground areas or damage over time | Heavy hits | Ground areas | C R, 1 | |
| **Veiled**, Hide | A thin grey shroud over back and head that tears as it is hit; a grey bar over the life bar | The veil is 30% of its life, back after 4 s unhit; it knits for the last 0.5 s | Stay on it | Never leave it alone for 4 s | C R B, 1 | |
| **Resistant**, Hide | A crust on back and shoulders: charred black for Fire, pale rime for Frost, branching scars for Lightning, a purple stain for Chaos | 40% resistance to one element (rule 7) | A Warrior never meets it | A second element, or Shock | C R B, 2 | Steeped |
| **Duskhide**, Hide | Dark smoke lies on it while it is far and is gone as it comes near | Taken ×0.65 while its middle is more than **3.5 m** from the hero's | Nothing to fear up close | Let it come, shoot, then dodge away | C B, 3 | Galebound |
| **Steeped**, Blow | Weapon and forearms, or jaw and forelegs, in its act's element: rime, purple-black, white sparks | Blows ×1.1, half in the element: Frost in act 2, Chaos in 3, Lightning in 4. They Chill (**first step only**), Blind or Shock him | Don't trade blows: hit, step out | Keep away | C R B, 2 | Armoured, Resistant, Overrunning |
| **Twice-falling**, Blow | A stone on a short chain, from the weapon or a beast's collar. After the blow the ring empties and fills again as the stone swings over. A shooter holds a second shot | The same circle is struck again, as hard, 0.7 s later (ranged 0.9 s) | Stay out until the second blow, then you have 0.9 s | Keep moving | C R, 1 | |
| **Ebbing**, Way | Water climbs its legs and streams off it, then all falls with a slap and leaves it dry and white with salt | 5 s flood: taken ×0.6, walks 20% faster. 3 s ebb: taken ×1.3, walks 20% slower. Each turn shows 0.5 s ahead | Dodge in the flood, big skills in the ebb | The same | C R B, 1 | Armoured |
| **Galebound**, Way | Pale streaks of spray, snow or ash, 5 m long, cross it one way at knee height | Taken ×0.6 on the side the wind blows toward ("The wind" below) | Step round it: 1 s | Run past it, or close in first | C R B, 2 | Armoured, Duskhide |
| **Overrunning**, Way | Runs with its head below its shoulders, two dark furrows 3 m long behind it. No streaks, no cloth | Runs 5.5 m/s, stops late (`stop_brake` 8): winds up 1.9 m short and slides into its blow. If a running attack misses, it rests 0.8 s longer | Step aside, then strike | The same: you run 6.0 m/s | C, 3 | Steeped |

- **Armoured's rating** = 4 × *B*, where *B* is the basic hit of the **expected** hero of his class at the zone's level: *B* = average damage of the class's two-handed weapon × `expected_hero.weapon` × 1.04^(level − 1) × (1 + his bonuses ÷ 100). It never reads the real hero, so better gear does help. Warrior, level 23: *B* = 57, so 229 Armor, which takes 40% off a hit of 57 and 21% off one of 2.6 times that.
- **The wind.** A line through its middle, square to the wind, cuts the ground in two halves of 180°. What counts is where **the hero** stands on the tick of the hit, also for bursts, traps and ground areas. Exactly on the line is the good side. Damage over time keeps the value of the hit that set it. The first wind, as it wakes, blows 45° to one side of the line from him to it, so he starts on the good side. Every 8 s the wind turns 90°, left or right by chance; the streaks swing for 1.0 s first, and the rule changes when they stop.
- **Signs are shapes, not tints:** a body shows one tint at a time (0009 rule 9), and the hero's status effects need it. No sign is red, orange or a rarity colour.
- **Why these may not meet.** The three Armoured pairs with Steeped, Ebbing and Galebound break a limit. Resistant and Steeped put two element crusts on one body. Duskhide and Galebound ask a ranged hero to stand in two places. A Chilled hero (5.4 m/s) can't outrun an Overrunning enemy.
- **Wind and water are its own,** like a skill. Rain, snow and real puddles still change nothing.

## Fairness

1. **Warnings.** A rare chaser warns for **0.7 s** from level 1, so its rhythm is learned once. A magic chaser warns for 0.6 s, and for 0.7 s from level 40, where its blow passes 15% of base life (doc 03). **Steeped and Overrunning ones always warn for 0.7 s:** ×1.1 passes the line sooner, and the slide takes 0.69 s. Ranged enemies and bruisers keep 0015's 0.9 s. `attack_interval` stays, so the rest becomes 0.9 s instead of 1.0. Walking out of a rare's circle takes 0.30 s (worked out); with an average reaction of 0.35 s that is 0.65 s.
2. **Dodge works.** No trait makes a blow heavy. Dodge chance rolls for each blow of a Twice-falling enemy. A dodged blow leaves no effect.
3. **No sign, no effect.** If a sign can't be drawn, the trait is off.
4. **No lock.** No trait Freezes, Stuns, Roots, pulls, pushes or walls him in, or brings him to full Chill.
5. **On the floor:** no hazard but rings, **6 light ones** at most (0015 W4). If six are alive as a Twice-falling enemy winds up, that attack is a plain one. Streaks and furrows are never closed shapes and lie under every ring.
6. **Limits,** against a plain rare, for every class and act: **1.6 times** the seconds to kill, **1.35 times** the hurt a second, **1.75 times** the hurt in the whole fight. A plain rare costs a moving Warrior up to 53% of his life before healing, so at 1.75 one rare still can't take all of it; at 1.6 it lasts less than a third of a boss. A moving hero who hits three wins 85% of magic and rare packs, as doc 04 asks of hard packs.

## Numbers

<!-- ranks:start -->
_Generated by `tools/design/rank_fight.py`. Do not edit by hand._

**What the built zones place today:**

| Act | Magic packs | Rare packs | Led by | Led by a role rule 2 refuses | Of these, another in the pack can lead | Elites | Normal packs to make magic |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0 | 5 | 1 chaser, 2 support, 2 swarmer | 4 | 2 | 3 | 6 of 29 |
| 2 | 0 | 10 | 3 bruiser, 3 chaser, 4 support | 7 | 1 | 4 | 12 of 47 |
| 3 | 0 | 5 | 1 bruiser, 3 ranged, 1 swarmer | 2 | 0 | 4 | 7 of 31 |
| 4 | 0 | 6 | 1 elite bruiser, 1 elite ranged, 2 ranged, 1 support, 1 swarmer | 4 | 2 | 7 | 11 of 39 |

**One chaser of each rank, no trait** (Warrior / Ranger / Mage). He moves, but for the column "standing". Hurt: before healing, in % of his life:

| Act | Seconds to kill: normal | Magic | Rare | Blows taken: normal | Magic | Rare | Rare: seconds, standing | Rare: hurt |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3.9 / 4.3 / 4.6 | 8.1 / 8.7 / 9.2 | 20.5 / 21.7 / 23.3 | 1.2 / 0.6 / 0.8 | 2.5 / 1.2 / 1.7 | 6.5 / 2.9 / 4.3 | 14.4 / 15.3 / 16.4 | 53 / 34 / 51% |
| 2 | 3.5 / 3.7 / 3.8 | 7.0 / 7.6 / 7.7 | 17.9 / 19.0 / 19.5 | 1.1 / 0.5 / 0.7 | 2.2 / 1.1 / 1.5 | 5.6 / 2.7 / 3.7 | 12.6 / 13.4 / 13.8 | 48 / 31 / 43% |
| 3 | 3.4 / 3.8 / 3.7 | 7.2 / 7.7 / 7.6 | 18.0 / 19.2 / 19.3 | 1.0 / 0.5 / 0.7 | 2.3 / 1.0 / 1.5 | 5.8 / 2.8 / 3.7 | 12.7 / 13.5 / 13.5 | 53 / 32 / 42% |
| 4 | 3.4 / 3.9 / 3.6 | 7.1 / 7.6 / 7.5 | 18.0 / 19.2 / 19.1 | 1.0 / 0.5 / 0.7 | 2.2 / 1.1 / 1.4 | 5.8 / 2.6 / 3.7 | 12.8 / 13.5 / 13.4 | 53 / 30 / 42% |

**What each trait does to a rare,** 1.00 = a rare without traits, mean of the acts it is met in (Warrior / Ranger / Mage):

| Trait | From act | Seconds to kill, moving | Hurt a second, moving | Hurt in the whole fight, moving | Whole fight, standing |
| --- | --- | --- | --- | --- | --- |
| **Armoured** | 2 | 1.40 / 1.49 / 1.12 | 0.99 / 0.97 / 0.99 | 1.39 / 1.46 / 1.11 | 1.40 / 1.49 / 1.13 |
| **Nimble** | 1 | 1.11 / 1.18 / 1.11 | 0.99 / 1.00 / 0.99 | 1.10 / 1.18 / 1.10 | 1.11 / 1.18 / 1.11 |
| **Veiled** | 1 | 1.30 / 1.30 / 1.30 | 1.00 / 0.98 / 1.00 | 1.30 / 1.28 / 1.29 | 1.30 / 1.30 / 1.30 |
| **Resistant** | 2 | not met / 1.05 / 1.27 | not met / 0.97 / 0.99 | not met / 1.02 / 1.25 | not met / 1.05 / 1.27 |
| **Duskhide** | 3 | 1.02 / 1.16 / 1.12 | 0.97 / 0.99 / 0.99 | 0.98 / 1.15 / 1.11 | 1.02 / 1.17 / 1.12 |
| **Steeped** | 2 | 1.08 / 1.04 / 1.06 | 1.13 / 0.96 / 0.98 | 1.23 / 1.00 / 1.03 | 1.30 / 1.11 / 1.14 |
| **Twice-falling** | 1 | 1.00 / 1.00 / 1.00 | 1.14 / 0.99 / 0.99 | 1.14 / 0.99 / 0.99 | 1.39 / 1.39 / 1.40 |
| **Ebbing** | 1 | 1.16 / 1.15 / 1.16 | 0.99 / 1.00 / 0.99 | 1.14 / 1.16 / 1.15 | 1.16 / 1.16 / 1.16 |
| **Galebound** | 2 | 1.05 / 1.10 / 1.08 | 1.00 / 0.96 / 0.99 | 1.05 / 1.06 / 1.07 | 1.27 / 1.26 / 1.27 |
| **Overrunning** | 3 | not modelled / 1.00 / 1.00 | not modelled / 1.04 / 1.04 | not modelled / 1.04 / 1.03 | not modelled / not modelled / not modelled |

One build stands out: Armoured leaves the worst Ranger build 59% of its damage in act 3.

**Pairs.** 25 are allowed: 16 in act 2 and all from act 3. Hurt most in the whole fight: Veiled + Steeped 1.70 (Warrior, act 3), Armoured + Twice-falling 1.60 (Warrior, act 4), Armoured + Overrunning 1.52 (Ranger, act 4). Refused: Armoured + Steeped (seconds to kill 1.66 and whole fight 1.78), Armoured + Ebbing (seconds to kill 1.76), Armoured + Galebound (seconds to kill 1.66), Resistant + Steeped (no limit, refused by hand), Duskhide + Galebound (no limit, refused by hand), Steeped + Overrunning (no limit, refused by hand).

**Rare packs,** share of fights won (Warrior / Ranger / Mage):

| Act | Seconds, moving, plain | Stands, hits all: plain | Stands: mean of all trait sets | Moves, hits 3: plain | Moves: hardest set | Hardest set |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 23 / 24 / 26 | 100 / 99 / 65% | 95 / 53 / 4% | 100 / 100 / 100% | 99 / 100 / 100% | Twice-falling |
| 2 | 22 / 23 / 23 | 100 / 100 / 99% | 68 / 53 / 13% | 100 / 100 / 99% | 88 / 100 / 99% | Armoured + Twice-falling |
| 3 | 20 / 22 / 21 | 100 / 100 / 100% | 58 / 61 / 24% | 100 / 100 / 100% | 88 / 100 / 100% | Veiled + Steeped |
| 4 | 20 / 21 / 21 | 100 / 100 / 100% | 62 / 73 / 35% | 100 / 100 / 100% | 91 / 100 / 100% | Veiled + Twice-falling |

Magic packs, over every trait, act and class: who moves wins 97% or more, who stands and hits all 34% or more. With spec 0015's ten swarmers in act 2, the moving Warrior wins less than 85% of the fights with 11 of the 16 pairs, and 57% at worst.

**If an assumption is wrong:** hurt in the whole fight in act 4 (Warrior / Ranger / Mage), then the worst allowed pair with this trait, which may reach 1.75:

| Assumption | Trait | As assumed | Lower | Higher |
| --- | --- | --- | --- | --- |
| Share of his hits from beyond 3.5 m: half, twice | Duskhide | 0.97 / 1.18 / 1.09; 1.31 | 0.98 / 1.05 / 1.02; 1.24 | 1.01 / 1.39 / 1.21; 1.51 |
| Time to get round the wind: half, twice | Galebound | 1.03 / 1.05 / 1.05; 1.51 | 1.02 / 1.06 / 1.03; 1.39 | 1.10 / 1.22 / 1.13; 1.57 |
| Swings a runner lands on ranged heroes: 0, 20 points more, not 10 | Overrunning | 1.00 / 1.06 / 1.03; 1.56 | 1.00 / 0.75 / 0.72; 1.46 | 1.00 / 1.35 / 1.36; 2.01 |
| Steps back into the circle: never, 3 times as often | Twice-falling | 1.11 / 1.01 / 0.92; 1.70 | 1.03 / 0.93 / 0.90; 1.60 | 1.36 / 1.17 / 1.12; 1.95 |
<!-- ranks:end -->

**What this says.**

- **It matches doc 04:** a plain rare takes 12.6 to 16.4 s, standing.
- **Without traits, standing still beats nearly every rare pack;** with them such a hero wins 4 to 95% instead of 65 to 100%. Twice-falling and Galebound cost him clearly more than a mover. The Warrior still gets away with it in act 1, and magic packs punish only the Mage. Hard packs stay the answer there (doc 04, risk 9).
- **Moving is enough:** the hardest pair leaves the Warrior above 85%. **Veiled and Steeped is close to the limit:** 1.70 here, up to 1.73 with other dice, of 1.75.
- **Armoured on a Ranger with skeans** takes 1.7 times as long. The limit of 1.6 holds for class averages; playtest it.
- **How sure this is.** Calculations, not play. Only chasers were tried. Everybody is in reach at once, with no queue for blows, no weight, no crowd control and no walking, so Ebbing's speed and a runner's effect on a Warrior are missing. Resistant is counted against the build's main element, its worst case. How much a mover avoids is doc 04's ASSUMPTION; the last table holds ours.
- **Two traits hang on a guess.** In the last table's "Higher" column, Overrunning and Twice-falling pass 1.75. Playtest both before pairs go in. Levers: `rest_after_miss_seconds` and `second_damage`.

## Worked example

**Act 2, level 23: a rare Grey Wolf, Twice-falling and Ebbing,** against a Warrior of 303 life. It has 2,158 life. A blow is 37.6, and 25.1 of a Physical one gets through his Armor. The ring is locked at 0.0 s: he must start walking by 0.4 s. The wolf bites at 0.7 s, the stone on its collar swings into the same place at 1.4 s, and it rests until 2.3 s. If that is in the ebb, his big skill does 1.3 times its damage. Alone with it he needs 20.6 s on the move and is hurt for 63% of his life before healing (17.9 s and 47% without traits). Standing still it is 107% instead of 66%.

## Edge cases

- **Two traits change damage taken:** they multiply.
- **The hero dies:** its life stays as it was (0007: it doesn't heal). A veil is whole again.
- **Holds** work through a veil, as the skill pages say of Stagger and Root. The clocks of flood and wind run on.
- **A wind-up broken,** or a hold between the two blows: the second blow and its ring are gone.
- **Skeans:** a rare's edge is 1.5 m off when it stops, and the jab reaches 1.3 m (0014). Until 0004's lunge is built, a Rogue must step in.

## Data format (proposed, not in the repo yet)

One file, `data/enemies/ranks.json`. Life and damage stay in `fundamentals.json`. A layout's pack gets tier `magic`, and may have `"traits": ["nimble"]`.

```json
{
  "traits_most": {"magic": [1, 1, 1, 1], "rare": [1, 2, 2, 2]},
  "roles": {"magic": ["chaser", "ranged", "bruiser"], "rare": ["chaser", "ranged"]},
  "size": {"magic": 1.1, "rare": 1.25},
  "warning_seconds": {"rare": 0.7, "magic_over_the_line": 0.7, "magic_always": {"steeped": 0.7, "overrunning": 0.7}},
  "plate": {"magic": "#7FB2FF", "rare": "#F2D64B", "from_m": 15}, "light_rings_most": 6,
  "traits": {
    "armoured": {"family": "hide", "act": 2, "roles": ["chaser", "bruiser"], "never": ["steeped", "ebbing", "galebound"], "armor_in_basic_hits": 4},
    "nimble": {"family": "hide", "act": 1, "roles": ["chaser", "ranged"], "never": [], "dodge_pct": 20},
    "veiled": {"family": "hide", "act": 1, "roles": ["chaser", "ranged", "bruiser"], "never": [], "veil_pct_of_life": 30, "back_after_seconds": 4.0, "knits_seconds": 0.5},
    "resistant": {"family": "hide", "act": 2, "roles": ["chaser", "ranged", "bruiser"], "never": ["steeped"], "resistance_pct": 40, "element_by_class": {"warrior": [], "ranger": ["fire", "chaos"], "mage": ["fire", "frost", "lightning"]}},
    "duskhide": {"family": "hide", "act": 3, "roles": ["chaser", "bruiser"], "never": ["galebound"], "dark_from_m": 3.5, "taken": 0.65},
    "steeped": {"family": "blow", "act": 2, "roles": ["chaser", "ranged", "bruiser"], "never": ["armoured", "resistant", "overrunning"], "damage": 1.1, "element_share": 0.5, "element_by_act": {"2": "frost", "3": "chaos", "4": "lightning"}, "chill_steps_most": 1},
    "twice_falling": {"family": "blow", "act": 1, "roles": ["chaser", "ranged"], "never": [], "second_after_seconds": {"chaser": 0.7, "ranged": 0.9}, "second_damage": 1.0},
    "ebbing": {"family": "way", "act": 1, "roles": ["chaser", "ranged", "bruiser"], "never": ["armoured"], "flood_seconds": 5.0, "ebb_seconds": 3.0, "taken": [0.6, 1.3], "speed": [1.2, 0.8], "shows_before_seconds": 0.5},
    "galebound": {"family": "way", "act": 2, "roles": ["chaser", "ranged", "bruiser"], "never": ["armoured", "duskhide"], "lee_degrees": 180, "turn_degrees": 90, "turn_every_seconds": 8.0, "turn_shows_seconds": 1.0, "taken_into_wind": 0.6},
    "overrunning": {"family": "way", "act": 3, "roles": ["chaser"], "never": ["steeped"], "move_speed": 5.5, "stop_brake": 8.0, "rest_after_miss_seconds": 0.8}
  }
}
```

## Build order for Gameplay

Each step can ship alone.

1. **Rank on a mob:** life, damage, XP and drops, size, plate, warning, hit reaction. No trait. A test key puts one out.
2. **Nimble and Veiled:** two checks in the damage step, two signs. Act 1 gets its first magic packs.
3. **Twice-falling and Ebbing.** Act 1 is complete.
4. **The roll** (rules 5 and 7) and pairs.
5. **Armoured, Resistant, Galebound,** then **Steeped** (needs the hero's side of 0009). Act 2 uses today's packs and rule 9's swap: 0015 rule 7 holds its recipes until act 2 has a swarmer for open ground.
6. **Duskhide,** then **Overrunning** (needs 0007's Weight), after a playtest against bow and staff.

## What this changes elsewhere

| Where | Change | Who |
| --- | --- | --- |
| 0015, recipes | Row Magic; act 2's Rare with 7 swarmers | Design (PR 476) |
| 0015, warnings | Rare chasers 0.7 s from level 1, not 15. Steeped and Overrunning always 0.7 s. W2 books both blows of Twice-falling; the second has no wind-up of its own, only the ring filling again | Design (PR 476) |
| 0007, rule 4 | "1.0 s after its last blow" becomes `attack_interval` less the warning | Design |
| 0008, rule 4 | Rares react as bruisers do | Design |
| Art direction, "Rarity" | Also on enemy name plates, **if M agrees** (question 2) | Art |
| Zone layouts | Tier `magic`. 17 of 26 rare packs are led by a role rule 2 refuses: in 5 another creature of the pack can lead, 7 have a support that waits for its numbers, 5 need a new leader or the tier elite | World & Levels |
| `fundamentals.json` | Nothing. When its axe timing changes (0014), run `rank_fight.py --write` | Design |
| CI | `test_rank_fight.py` and `rank_fight.py --check` (30 s) | QA |

## Out of scope

Elites, bosses, supports, levels past 60, final models and sounds, names, uniques.

## How to test

- **Now:** `tools/design/test_rank_fight.py` checks limits, pairs, packs, warnings, colours, zone counts and the data block above.
- **Each trait, real scene, 60 and 120 Hz:** the rule column, to the tick. Twice-falling: a hero in the circle is hit again 42 / 84 ticks later, one who left is not. Ebbing: 100 damage gives 60, then 130. Galebound: 60 and 100 at 1° on either side of the line, a trap judged by where the hero stands, no change while the streaks swing. Duskhide: 65 at 3.6 m, 100 at 3.4 m. Armoured: the same rating for a naked and a well-dressed hero. Steeped, act 2: never slower than 90%.
- **Warnings:** every blow over 15% of base life at levels 1, 15, 35, 40 and 60 warns for 0.7 s at least.
- **Rolls:** 10,000 rares an act and class: no refused pair or role, each element of rule 7 as often (± 3 points), none for a Warrior. The same traits after a death.
- **Rings:** a rare and a magic pack, both Twice-falling, 20 s, six seeds: never more than 6 light rings. Killed between its blows: no blow, ring or sign on the next tick.
- **Standing still:** a Ranger and a Mage who stand and swing lose at least 12 of 24 fights with act 2's Rare recipe, Veiled and Twice-falling. The average player of 0007 wins at least 20.
- **By eye (five minutes, sound off, game camera):** every trait once on a man and once on a beast, in three ranks. A tester who knows only the trait words names the rank every time and the trait 8 times in 10, and takes no plate or sign for a warning.

## Open questions for M

1. **May an enemy dodge?** Nimble has 20%. *Recommended: yes, on this one trait.* No skill depends on it. Without it act 1 has three traits.
2. **Rarity colours on enemy name plates?** This **widens your rule** of 18 December, which the art direction writes down as loot's beam, label and frame only. *Recommended: yes, on the plate only.* If not, plates stay white and the notches and size tell the rank.
3. **Two traits at most, and no rare bruisers?** *Recommended: yes.* A third has no place left on the body.

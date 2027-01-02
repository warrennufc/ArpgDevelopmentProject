# Spec 0019: Magic and rare enemies

Owner: Design (rules, numbers), Gameplay (traits), Art, Animation and Audio (signs), World & Levels (placing), QA (tests) · Status: **PROPOSED** by Design. Nothing of it is built. Numbers: `tools/design/rank_fight.py` works out every table below.

**Decided by M and kept:** magic is blue and rare is yellow; only heavy attacks ignore Dodge; any attack over 15% of hero life is warned; standing still is punished; fixed zone levels; 0 ms hit-stop; surfaces and weather never change a fight. **Already in the data, PROPOSED there:** magic ×2 life and ×1.15 damage, rare ×5 and ×1.35 (`mobs.ranks` in `fundamentals.json`).

## Goal

You see blue or yellow, read one or two words, look at the body, and change how you fight. Today a rare is only a longer fight: same blows, 5 times the life, and most heroes beat it without moving.

**References and the qualities matched.** (1) [Spec 0007](0007-test-mobs.md): a blow you can see coming, and a place that is locked. (2) The [skill pages](../skills/README.md): an enemy type is a question, and every class has an answer. (3) Genre principle, from Diablo 3 and Grim Dawn: a champion is a known enemy with a twist, told by colour and name. We take the principle; the traits come from our own water, wind, dark and weight.

## Rules: who they are

1. **A magic pack** is an ordinary pack with **two magic enemies of one kind, sharing one trait.** A **rare** is one enemy with its own traits; its pack is ordinary and has none.
2. **Who may be one.** Magic: chasers, ranged enemies, bruisers. Rare: chasers and ranged enemies. Never swarmers: they are the crowd, and too small to carry a sign. No rare bruiser: 12.5 chasers of life is an elite's job (rule 10). Supports and ambushers wait for their own numbers. Bosses, elites, neutral and summoned animals never.
3. **How many traits.** Magic: 1. Rare: 1 in act 1, 2 from act 2 on, never more, so that every trait keeps its own place on the body.
4. **Three families:** *Hide* (harder to hurt), *Blow* (strikes differently), *Way* (changes over time or moves differently). **At most one of each,** and never a pair from the "Never with" column.
5. **The roll** is made when a fresh zone instance opens and then stays, also when the hero dies. Each zone deals its traits like cards: none comes twice before all that fit have come once. The layout may fix a pack's traits.
6. **Nothing else changes.** Creature, attacks and weak point stay. Holds follow [spec 0009](0009-status-effects.md): a rare has the bar of 200 and the longer rests, a magic one is like a normal mob.
7. **A Warrior never meets Resistant.** None of his skills deals an element, so it would be an empty trait. It is drawn again.

**Recognising one.** Rarity colours stand only on the **name plate**: never on the ground, the body or a glow.

| | Magic | Rare |
| --- | --- | --- |
| Size | ×1.1, a man 97 px tall at 1080p | ×1.25, 110 px (normal 88) |
| Plate above the head | Blue `#7FB2FF` on dark, **one notch**, on the nearest of the two; the other shows its bar | Yellow `#F2D64B` on dark, **two notches**, twice as wide |
| Text | "Ebbing Grey Wolf", 16 px | "Grey Wolf", 16 px; below it "Nimble, Ebbing", 14 px, white |
| Shown | From the moment it is within 15 m and in sight | The same |
| Ring under its feet | The green one every enemy has | The same, with a double line |
| Hit reaction (0008 rule 4) | As its role | As a bruiser: flinches on heavy hits only, never pushed |

- Body, place where it stops and strike circle all grow by the same factor. So the weapon still lands in its circle, and the picture stays true.
- Yellow lies 47° of hue from the warning red, blue 147°. The notches are for players who can't tell the colours apart. Loot labels lie on the ground and have no life bar. A red ring is drawn over every plate (0010 rule 6).
- No invented names: story is on hold. The trait words do the teaching.

**Its death** is the ordinary one of its body and damage type, with overkill as always ([spec 0008](0008-hit-feedback-and-deaths.md) rules 8 and 9). Every sign and trait ends on the killing tick, a second blow on its way too. **Nothing explodes, nothing stays behind.** It pays what [spec 0010](0010-loot-and-experience.md) and `drops.json` say: a magic enemy drops an item 15% of the time, a rare one always 1 or 2. XP ×2 and ×6.

8. **Packs.** [Spec 0015](0015-packs-and-warnings.md) owns recipes. This spec asks it for two changes. A new row **Magic**: 5 swarmers and 2 magic chasers (6.0 chasers of life), in act 2 with 7 swarmers (6.8). And **Rare in act 2 with 7 swarmers instead of 10** (7.8, what act 2's ordinary packs cost): with ten, most pairs are too hard for the Warrior. Two ranged enemies, or one bruiser from act 2, may take the magic chasers' place.
9. **How many.** About one ordinary pack in four becomes magic. That gives the 8% magic enemies the average hero's gear counts on (`loot_sim.py`). In today's zones a magic one replaces two normal ones of its kind: the same life and the same XP.
10. **Not the bestiary's elites.** An [elite](../creatures/bestiary.md) is one of three named creatures an act, with its own body, its own clearing, one hand-made mechanic that is always the same, its own death, and no flinch. It **never has a trait**. A rare is an ordinary creature, 25% bigger, in any pack; what is special about it is rolled from this page.

## The ten traits

"Taken" is a multiplier on damage taken, after Armor and resistance. Armoured, Nimble, Veiled and Resistant are the skill pages' enemy types, unchanged; only signs and limits are new. C chaser, R ranged, B magic bruiser.

| Trait, family | You see | Rule | Melee hero | Ranged hero | Who, from act | Never with |
| --- | --- | --- | --- | --- | --- | --- |
| **Armoured**, Hide | Slabs of its land tied to chest and shoulders: frozen mail, bog oak, palace plate. Dull clank | Armor worth 4 of the hero's basic hits | Heavy skills, Bleed | Heavy shots, poison, any element | C B, 2 | Steeped, Ebbing, Galebound |
| **Nimble**, Hide | Low, never still, long rags trailing. It leans out of a missed blow, with a whisk of air | 20% Dodge, never against heavy hits or ground areas | Heavy hits | Ground areas | C R, 1 | |
| **Veiled**, Hide | A thin grey shroud that tears as it is hit, and a grey bar over the life bar | The veil is 30% of its life and is back after 4 s unhit; it knits for the last 0.5 s | Stay on it | Never leave it alone for 4 s | C R B, 1 | |
| **Resistant**, Hide | Crust in its element's look: charred black, pale rime, branching scars, purple stain | 40% resistance to that one element | Not met by the Warrior | A second element, or Shock | C R B, 2 | |
| **Duskhide**, Hide | Dark smoke lies over it while it is far. It burns off as it comes near | Taken ×0.65 while its middle is more than **3.5 m** from the hero, the edge of his light | Nothing to fear up close | Let it come, shoot, then dodge away | C B, 3 | Galebound |
| **Steeped**, Blow | Weapon and forearms covered in its act's element: rime, purple-black, white sparks | Blows ×1.1, half of each in the element: Frost in act 2, Chaos in 3, Lightning in 4. So they Chill (**first step only**), Blind or Shock him (0009) | Don't trade blows: hit, step out | Keep away | C R B, 2 | Armoured, Overrunning |
| **Twice-falling**, Blow | A stone on a chain hangs from the weapon. After the blow the ring empties and fills again as the stone comes round. A shooter holds a second shot | The same circle is struck again 0.7 s later, as hard. The circle doesn't move | Stay out until the second blow, then you have 0.9 s | Keep moving | C R, 1 | |
| **Ebbing**, Way | Water climbs its body and streams off it; then it all falls with a slap and leaves it dry and white with salt | 5 s flood: taken ×0.6, walks 20% faster. 3 s ebb: taken ×1.3, walks 20% slower. Each turn shows for 0.5 s before it counts | Dodge in the flood, big skills in the ebb | The same | C R B, 1 | Armoured |
| **Galebound**, Way | Long streaks of spray, snow or ash cross it one way at knee height, 5 m long, and its rags fly with them | Hits from the side the wind blows toward: taken ×0.6. Every 8 s the wind turns a quarter, and the streaks swing round for 1.0 s first | Step round it: 1 s | Run past it, or close in first | C R B, 2 | Armoured, Duskhide |
| **Overrunning**, Way | Bent forward, a torn rope dragging, long slide marks | Runs 5.5 m/s and stops late (`stop_brake` 8): it winds up while still 1.9 m short and slides into its blow. If that running blow misses, it rests 0.8 s longer | Step aside, then strike | The same. You are faster, at 6.0 m/s | C, 3 | Steeped |

- **Signs are shapes, not tints,** because a body shows only one tint (0009 rule 9) and it belongs to the hero's status effects. No sign is red, orange, or a rarity colour.
- **Why these may not meet:** the three Armoured ones break a limit below. Duskhide and Galebound ask a ranged hero to stand in two places at once. A Chilled hero (5.4 m/s) can't outrun an Overrunning enemy.
- **The wind and water are its own,** like a skill. Rain, snow and real puddles still change nothing. Duskhide counts metres, not how bright the zone is.

## Fairness

1. **Warnings.** A rare chaser always warns for **0.7 s**, from level 1, so its rhythm is learned once. A magic one warns for 0.6 s, as its role does, and for 0.7 s from the level its blow passes 15% of base life: chasers from 40, **Steeped ones always**. Doc 03 holds the table: rare chasers pass the line at 15, rare ranged ones at 50. Ranged enemies and bruisers keep 0015's 0.9 s. Blows still come as often as `attack_interval` says, so a longer warning shortens the rest: 0.9 s instead of 1.0.
   *Enough?* A 1.25 times bigger circle takes 0.30 s to walk out of from where the enemy strikes (0.26 s today; both worked out). With an average reaction of 0.35 s that is 0.65 s.
2. **Dodge works.** No trait makes a blow heavy. The Ranger's Dodge chance rolls against every blow that isn't a bruiser's slam, and against both blows of a Twice-falling enemy. A dodged blow leaves no Chill, Blind or Shock.
3. **No sign, no effect.** If a sign can't be drawn, the trait is off.
4. **No lock.** No trait Freezes, Stuns, Roots, pulls, pushes or walls him in. A Steeped enemy can't bring him to full Chill, so it can't set up a Freeze.
5. **On the floor at once:** nothing but rings. At most **6 light rings** (0015 W4). If six are alive when a Twice-falling enemy starts its wind-up, that blow is a plain one. Its second blow takes its turn in 0015's queue together with the first. Streaks, slide marks and drips are pale or dark, never closed shapes, and lie under every ring.
6. **Limits.** Against a plain rare, for every class and act: at most **1.6 times** the seconds to kill, **1.35 times** the hurt a second, **1.75 times** the hurt in the whole fight. Why: a plain rare costs a moving Warrior up to 53% of his life before healing, so at 1.75 one rare still can't take all of it; and at 1.6 it lasts less than a third of a boss. A moving hero who hits three wins 85% of rare and magic packs, as doc 04 asks of hard packs.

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
| **Overrunning** | 3 | 1.00 / 1.00 / 1.00 | 1.00 / 1.04 / 1.04 | 1.00 / 1.04 / 1.03 | 1.00 / 1.00 / 1.00 |

One build stands out: Armoured leaves the worst Ranger build 59% of its damage in act 3.

**Pairs.** 26 are allowed: 17 in act 2 and all from act 3. Hurt most in the whole fight: Veiled + Steeped 1.70 (Warrior, act 3), Armoured + Twice-falling 1.60 (Warrior, act 4), Armoured + Overrunning 1.52 (Ranger, act 4). Refused: Armoured + Steeped (seconds to kill 1.66 and whole fight 1.78), Armoured + Ebbing (seconds to kill 1.76), Armoured + Galebound (seconds to kill 1.66), Duskhide + Galebound (no limit, refused by hand), Steeped + Overrunning (no limit, refused by hand).

**Rare packs,** share of fights won (Warrior / Ranger / Mage):

| Act | Seconds, moving, plain | Stands, hits all: plain | Stands: mean of all trait sets | Moves, hits 3: plain | Moves: hardest set | Hardest set |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 23 / 24 / 26 | 100 / 99 / 65% | 95 / 53 / 4% | 100 / 100 / 100% | 99 / 100 / 100% | Twice-falling |
| 2 | 22 / 23 / 23 | 100 / 100 / 99% | 70 / 56 / 13% | 100 / 100 / 99% | 88 / 100 / 99% | Armoured + Twice-falling |
| 3 | 20 / 22 / 21 | 100 / 100 / 100% | 59 / 63 / 23% | 100 / 100 / 100% | 88 / 100 / 100% | Veiled + Steeped |
| 4 | 20 / 21 / 21 | 100 / 100 / 100% | 63 / 74 / 34% | 100 / 100 / 100% | 91 / 100 / 100% | Veiled + Twice-falling |

Magic packs, over every trait, act and class: who moves wins 97% or more, who stands and hits all 34% or more. With spec 0015's ten swarmers in act 2, the moving Warrior wins less than 85% of the fights with 12 of the 17 pairs, and 57% at worst.

**If an assumption is wrong:** hurt in the whole fight in act 4 (Warrior / Ranger / Mage), then the worst allowed pair with this trait, which may reach 1.75:

| Assumption | Trait | As assumed | Lower | Higher |
| --- | --- | --- | --- | --- |
| Share of his hits from beyond the light: half, twice | Duskhide | 0.97 / 1.18 / 1.09; 1.31 | 0.98 / 1.05 / 1.02; 1.24 | 1.01 / 1.39 / 1.21; 1.51 |
| Time to get round the wind: half, twice | Galebound | 1.03 / 1.05 / 1.05; 1.51 | 1.02 / 1.06 / 1.03; 1.39 | 1.10 / 1.22 / 1.13; 1.57 |
| Swings a runner lands on ranged heroes: 0, 20 points more, not 10 | Overrunning | 1.00 / 1.06 / 1.03; 1.56 | 1.00 / 0.75 / 0.72; 1.46 | 1.00 / 1.35 / 1.36; 2.01 |
| Steps back into the circle: never, 3 times as often | Twice-falling | 1.11 / 1.01 / 0.92; 1.70 | 1.03 / 0.93 / 0.90; 1.60 | 1.36 / 1.17 / 1.12; 1.95 |
<!-- ranks:end -->

**What this says.**

- **It matches doc 04:** a plain rare takes 12.6 to 16.4 s, the same as its table.
- **Without traits, standing still beats nearly every rare pack.** With them such a hero wins 4 to 95% instead of 65 to 100%. Twice-falling and Galebound do most of it: both cost him clearly more than a moving one. The Warrior still gets away with it in act 1, and magic packs barely punish anyone but the Mage. The hard packs stay the answer there (doc 04, risk 9).
- **Moving is always enough.** The hardest set leaves the Warrior above 85%.
- **Armoured is hardest on a Ranger with skeans.** In and Out needs 1.7 times as long, over the limit of 1.6, which holds for class averages. Poison is that build's answer, and the limit is worth a playtest.
- **How sure this is.** Calculations, not play. Each trait was tried on chasers only, not on ranged enemies or bruisers. Everybody is in reach at once and there is no queue for blows, no weight, no crowd control; Ebbing's changes of speed are not counted. How much a mover avoids is doc 04's ASSUMPTION; the last table holds ours.
- **Two traits hang on a guess.** If an Overrunning enemy lands 20 points more blows on a ranged hero instead of 10, or if players step back into a Twice-falling circle three times as often as assumed, the worst pairs pass 1.75. Playtest both before pairs go in; the lever is `rest_after_miss_seconds` for the first and `second_damage` for the second.

## Worked example

**Act 2, level 23. A rare Grey Wolf, Twice-falling and Ebbing,** against a Warrior of 303 life. It has 2,158 life. One blow is 37.6; of a Physical one 25.1 gets through his Armor.

The wind-up starts at 0.0 s and the ring is locked: he must start walking by 0.4 s. The first blow falls at 0.7 s, the ring empties and fills again, and the second falls in the same place at 1.4 s. Then it rests until 2.3 s. If that rest is in the ebb, his big skill does 1.3 times its damage.

Alone with it he needs 20.6 s on the move and is hurt for 63% of his life before healing; without traits 17.9 s and 47%. If he stands still he is hurt for 107% instead of 66%.

## Edge cases

- **Two traits change damage taken:** they multiply. Armor and resistance come first.
- **The hero dies:** traits stay as rolled and its life stays as it was (0007: it doesn't heal). A veil is whole again.
- **Holds** work through a veil, as the skill pages say of Stagger and Root. The clocks of flood and wind run on meanwhile.
- **Broken wind-up:** the second blow of a Twice-falling enemy goes with it. A Stagger between the two blows stops the second and its ring.
- **Skeans:** a rare stops 2.0 m from the hero, so its edge is 1.5 m off and the jab reaches 1.3 m (0014). Until the lunge of 0004 is built, a Rogue must take a step in.
- **Two packs at once** share the queue and the six rings.

## Data format (proposed, not in the repo yet)

One file, `data/enemies/ranks.json`. Life and damage stay in `fundamentals.json`, warnings of roles in their own files. A layout's pack gets tier `magic`, and may have `"traits": ["nimble"]`.

```json
{
  "traits_most": {"magic": [1, 1, 1, 1], "rare": [1, 2, 2, 2]},
  "roles": {"magic": ["chaser", "ranged", "bruiser"], "rare": ["chaser", "ranged"]},
  "size": {"magic": 1.1, "rare": 1.25},
  "warning_seconds": {"rare": 0.7, "magic_over_the_line": 0.7},
  "plate": {"magic": "#7FB2FF", "rare": "#F2D64B", "from_m": 15}, "light_rings_most": 6,
  "traits": {
    "armoured": {"family": "hide", "act": 2, "roles": ["chaser", "bruiser"], "never": ["steeped", "ebbing", "galebound"], "armor_in_basic_hits": 4},
    "nimble": {"family": "hide", "act": 1, "roles": ["chaser", "ranged"], "never": [], "dodge_pct": 20},
    "veiled": {"family": "hide", "act": 1, "roles": ["chaser", "ranged", "bruiser"], "never": [], "veil_pct_of_life": 30, "back_after_seconds": 4.0, "knits_seconds": 0.5},
    "resistant": {"family": "hide", "act": 2, "roles": ["chaser", "ranged", "bruiser"], "never": [], "resistance_pct": 40},
    "duskhide": {"family": "hide", "act": 3, "roles": ["chaser", "bruiser"], "never": ["galebound"], "dark_from_m": 3.5, "taken": 0.65},
    "steeped": {"family": "blow", "act": 2, "roles": ["chaser", "ranged", "bruiser"], "never": ["armoured", "overrunning"], "damage": 1.1, "element_share": 0.5, "element_by_act": {"2": "frost", "3": "chaos", "4": "lightning"}, "chill_steps_most": 1},
    "twice_falling": {"family": "blow", "act": 1, "roles": ["chaser", "ranged"], "never": [], "second_after_seconds": 0.7, "second_damage": 1.0},
    "ebbing": {"family": "way", "act": 1, "roles": ["chaser", "ranged", "bruiser"], "never": ["armoured"], "flood_seconds": 5.0, "ebb_seconds": 3.0, "taken": [0.6, 1.3], "speed": [1.2, 0.8], "shows_before_seconds": 0.5},
    "galebound": {"family": "way", "act": 2, "roles": ["chaser", "ranged", "bruiser"], "never": ["armoured", "duskhide"], "turn_every_seconds": 8.0, "turn_shows_seconds": 1.0, "taken_into_wind": 0.6},
    "overrunning": {"family": "way", "act": 3, "roles": ["chaser"], "never": ["steeped"], "move_speed": 5.5, "stop_brake": 8.0, "rest_after_miss_seconds": 0.8}
  }
}
```

## Build order for Gameplay

Each step can ship alone.

1. **Rank on a mob:** life, damage, XP and drops by rank, size, plate, warning, hit reaction. No trait. Needs 0015's packs or a test key.
2. **Nimble and Veiled:** two checks in the damage step, two signs. Act 1's magic packs work from here.
3. **Twice-falling and Ebbing.** Act 1 is complete.
4. **The roll** (rule 5) and pairs.
5. **Armoured, Resistant, Steeped** (needs the hero's side of 0009), **Galebound.** Act 2 is complete.
6. **Duskhide,** then **Overrunning** (needs 0007's Weight rules), after a playtest against the bow and staff.

## What this changes elsewhere

| Where | Change | Who |
| --- | --- | --- |
| 0015, recipes and warnings | Row Magic; Rare in act 2 with 7 swarmers; W2 books two blows for Twice-falling | Design (PR 476) |
| 0007, rule 4 | "1.0 s after its last blow" becomes `attack_interval` less the warning: 0.9 s where the warning is 0.7 s | Design |
| 0008, rule 4 | Rares react as bruisers do | Design |
| Art direction, "Rarity" | Also on an enemy's name plate | Art |
| Zone layouts | Tier `magic`. 17 of 26 rare packs are led by a role rule 2 refuses: in 5 another creature of the pack can lead, 7 are led by a support that waits for its numbers, 5 need a new leader or the tier elite | World & Levels |
| `fundamentals.json` | Nothing. When its axe timing changes (0014), run `rank_fight.py --write` | Design |
| CI | Run `test_rank_fight.py` and `rank_fight.py --check` (30 s) beside the town smith's step | QA |

## Out of scope

Elites, bosses, supports, levels past 60, final models and sounds, names, uniques.

## How to test

- **Now:** `tools/design/test_rank_fight.py` checks the limits, every allowed and refused pair, the warnings, the colours, the zone counts, and that the data block above matches the tool.
- **Each trait, real scene, 60 and 120 Hz:** the rule column, to the tick. Twice-falling: a hero in the circle is hit 42 / 84 ticks after the first blow, one who left is not. Ebbing: 100 damage gives 60 in the flood and 130 in the ebb. Galebound: 60 from the far side, 100 from the near one, and no change while the streaks still swing. Duskhide: 65 at 3.6 m, 100 at 3.4 m. Steeped: after ten blows in a row the hero is never slower than 90%.
- **Warnings:** every blow over 15% of base life at levels 1, 15, 40 and 60 warns for 0.7 s at least.
- **Rolls:** 10,000 rares an act: never two traits of a family, never a refused pair, never a refused role, no Resistant for a Warrior. The same zone instance gives the same traits after a death.
- **Rings:** a rare and a magic pack, both Twice-falling, 20 s, six seeds: never more than 6 light rings.
- **Death:** a rare killed between its two blows: no second blow, no ring, no sign on the next tick. 1 or 2 items.
- **Standing still:** a Ranger and a Mage who stand and swing lose at least 12 of 24 fights with act 2's rare pack, Veiled and Twice-falling. The scripted average player of 0007 wins at least 20.
- **By eye (five minutes, sound off, game camera):** ten enemies, three ranks, every trait once. A tester who has read only the trait words names the rank 10 times out of 10 and the trait 8 out of 10. Nobody takes a plate or a sign for a warning.

## Open questions for M

1. **May an enemy dodge?** Nimble has 20%, never against heavy hits or ground areas. *Recommended: yes, on this one trait.* No skill depends on it. Without it act 1 has three traits.
2. **Rarity colours on enemy name plates?** Until now they belonged to loot alone. *Recommended: yes, on the plate only.*
3. **Two traits at most, and no rare bruisers?** *Recommended: yes.* A third trait has no place left on the body, and bruisers that big are elites.

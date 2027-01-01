# Fundamentals 01: Stats and defences

Status: **PROPOSED** by Design, waiting on M. Lines marked (M) are already decided. Every number lives in [`data/balance/fundamentals.json`](../../../data/balance/fundamentals.json); key names are in `code`.

## Goal

Every stat does one clear thing, and an attribute point keeps its value all game instead of fading away. Each class survives in its own way: the Warrior shrugs hits off, the Ranger avoids them, the Mage soaks them.

**Reference hit.** We measure toughness in "reference hits": 10 damage at level 1, growing 4% a level (`reference_hit`). That is 101 at level 60.

## Rules: what each stat does

Every hero starts with 10 in all four attributes. Only points **above 10** give a bonus. They come from gear and passives, not from levelling.

| Stat | What you get | Limit |
| --- | --- | --- |
| Stamina | +1% max life per point | none |
| Strength | +0.25% Armor per point, any class. Warrior: also +0.5% damage | none |
| Agility | +0.25% Dodge rating per point, any class. Ranger: also +0.5% damage | none |
| Intellect | +0.25% Mana Barrier per point, any class. Mage: also +0.5% damage | none |
| Crit chance | Starts at 5% (5 to 7.5% by weapon). Every source adds points | 75% |
| Crit damage | Starts at 150% of the hit | none |
| Attack and cast speed | Attack time = base / (1 + speed) | +75% |
| Move speed | Walk faster | +50% |
| Cooldown recovery | Cooldown = base / (1 + recovery) | +40% |
| Damage over time (DoT) | Stronger Bleed, Ignite and Wither; details in doc 02 | none |
| Life regen | 1% of max life a second, doubled after 4 s without damage (the doubling is M's; the 1% is PROPOSED) | none |

- **Max life** = 10 reference hits x (1 + 1% x Stamina above 10). That is 100 at level 1.
- **Slows** (Chill and others) lower the same speeds, never below -50% on any target. Bosses can never be slowed by more than 30% (M, `status.boss_slow_cap_pct`).
- **At the caps,** the 0.85 s axe swing takes 0.49 s and a 10 s skill cooldown takes 7.1 s.
- **Basic attacks speed up skills (M).** Each one that lands takes 0.25 s off every skill cooldown. The class dodge gets neither this nor cooldown recovery (the second half is PROPOSED).
- **Crit example.** An axe with 5%, a +6% roll on it and +3 points from a talent give 14% (PROPOSED, #323).
- **Life regen on gear** is a share of life too (PROPOSED, #324). It is added to the 1% first, then the total doubles. Regen never refills Mana Barrier.

## Rules: death and coming back

Death costs nothing, puts him back where he entered the zone, and killed mobs stay dead (M; where exactly: spec 0011 rule 10). The rest is PROPOSED and mostly built (`player_vitals.gd`):

1. **He lies dead for 2.5 s** (`respawn_delay`), long enough to see what killed him. No input counts in that time, and nothing pressed before or during it happens afterwards.
2. **He stands up whole:** full life, full Mana Barrier, no damage over time or other effect, dodge and skills ready. Momentum and Steady Aim start from zero.
3. **Nobody is waiting for him.** What was chasing him goes idle, and nobody notices him until his first order (spec 0007 rule 8). Every living mob is back in its place at full life, as when he returns to a zone (spec 0011 rule 8), so a boss can't be worn down by dying at it.

Not built yet: Mana Barrier, skills and the effects, which don't exist in the game, and the whole of rule 3 after "goes idle".

**Room for life on kill.** No item or skill gives it today. If one ever does, it follows life on hit's rule: a share of maximum life, never a flat number, once per attack however many it kills, and counted in doc 04's sustain tables before it drops.

## Rules: how the defences layer

A hit meets these in order (M, issue #22). Each one works on what the last one let through.

| Step | Works on | What it does |
| --- | --- | --- |
| 1. Dodge | Any hit except attacks tagged heavy | Avoids it completely |
| 2. Block (shield, front 120°) | Any hit, heavy ones too | Removes 70% |
| 3. Armor, or the matching resistance | Armor: Physical. Resistance: its own type | Removes a share |
| 4. Mana Barrier | Everything, DoT included | Soaks what is left |
| 5. Life | | Loses the rest |

"Damage taken" effects such as Shock apply between steps 3 and 4 (doc 02).

**The shared curve (M).** Dodge, Block and Armor all use `90% x R / (R + K)`, where R is your rating. Each point adds less percentage than the last, so 90% can be approached but never passed. Only K differs.

| Defence | K | In plain words |
| --- | --- | --- |
| Armor | 5 x the incoming hit | Superb against many small hits, weaker against one big one |
| Dodge | 6.5 x the reference hit at the **attacker's** level | Hit size doesn't matter; higher-level mobs are harder to dodge |
| Block | 60, always | Block points don't grow with level, so neither does K |

**Dodge has no bad-luck streaks.** A hidden meter starts at a random 0 to 99%. Every dodgeable hit adds your dodge chance. When it reaches 100%, that hit is dodged and 100% is taken off. All attackers share one meter. After 4 s without damage, on loading a save, or when your Dodge rating changes, the meter starts again at a new random value, so nobody can save up a dodge on weak mobs. At 30% dodge you never take more than 3 hits in a row, because the 4th at the latest is dodged.

**Mana Barrier** is a barrier, not a resource (M). It holds up to 100% of max life. After 4 s without damage it refills fully over 2 s.

**Resistances** are plain: 40% Fire resistance removes 40% of Fire damage. The cap is 75%; special gear can raise it to 90% (M).

## Numbers: what a rating is worth

Ratings are in reference hits, attributes included, against one Physical reference hit from an on-level mob. "Lasts" is hits survived, starting from 10 hits of life.

| Rating | At level 60 | Armor removes | Lasts | Dodge avoids | Lasts | Mana Barrier lasts |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 0 | 0% | 10 | 0% | 10 | 10 |
| 2 | 202 | 25.7% | 13.5 | 21.2% | 12.7 | 12 |
| 4 | 405 | 40.0% | 16.7 | 34.3% | 15.2 | 14 |
| 6 | 607 | 49.1% | 19.6 | 43.2% | 17.6 | 16 |
| 10 | 1,012 | 60.0% | 25.0 | 54.5% | 22.0 | 20 (cap) |
| 20 | 2,023 | 72.0% | 35.7 | 67.9% | 31.2 | 20 (cap) |

Percentages flatten, but hits survived keep climbing, so more Armor or Dodge always helps. Dodge is a little weaker per point because it also stops elemental hits. Mana Barrier is weaker again because it refills and stops every damage type.

| Block points | 21 (first targe) | 26 (band 6 targe) | 40 | 60 |
| --- | --- | --- | --- | --- |
| Block chance | 23.3% | 27.2% | 36.0% | 45.0% |

### Why attributes give a percent, not flat points

Spec 0005 gave +2 Armor per Strength. Here is +50 Strength on a plain full Plate kit (4 reference hits of Armor):

| Level | Kit alone | 0005: +100 Armor | This spec: +12.5% Armor |
| --- | --- | --- | --- |
| 1 | 40.0% | 66.3% | 42.6% |
| 15 | 40.0% | 59.5% | 42.6% |
| 30 | 40.0% | 53.1% | 42.6% |
| 60 | 40.0% | 44.9% | 42.6% |

+100 Armor is 10 reference hits at level 1, more than twice the whole kit, but only 1 at level 60. The percent works the same all game.

**What 10 more points buy an average hero** (doc 04 has every class):

| Level | +10 main attribute: damage | +10 main attribute: lasts longer | +10 Stamina: life |
| --- | --- | --- | --- |
| 1 | +4.7 to 5.0% | 0% (no armour yet) | +10.0% |
| 30 | +3.5 to 4.0% | +0.4 to 0.6% | +7.6% |
| 60 | +2.9 to 3.5% | +0.3 to 0.6% | +6.5% |

Bonuses of one kind add together, so each new 10 points is a slightly smaller step than the last. Two honest notes: the defence half of a main attribute is small, a nudge and not a reason to pick it. And Stamina is the best defensive roll at every level, so it competes with damage, not with Armor. If M wants the defence half to be felt, raise `defence_pct_per_attribute` and retune doc 04.

## Worked examples: effective life at level 60

"Effective life" is the damage a mob must throw at you, on average, to kill you. The heroes come from `expected_hero`, the average of many simulated loot runs ([doc 04](04-balance-targets.md#the-gear-we-assume)). All three have **1,558 life** (54 Stamina above 10) and 88 points above 10 in their main attribute, so their defence is x1.22. An on-level chaser hits for 148.9.

- **Warrior.** Armor 3.48 x 101.15 x 1.22 = 429. Armor removes 90% x 429 / (429 + 744) = 32.9%. 1,558 / 0.671 = **2,322**.
- **Ranger.** Dodge 2.30 x 101.15 x 1.22 = 284. Dodge avoids 90% x 284 / (284 + 657) = 27.1%. 1,558 / 0.729 = **2,138**.
- **Mage.** Mana Barrier 2.55 x 101.15 x 1.22 = 315. 1,558 + 315 = **1,872**, or **2,187** if it refills once in the fight.

| Situation (level 60, no Block, class dodge or regen) | Warrior | Ranger | Mage, one barrier |
| --- | --- | --- | --- |
| Physical chaser hits | **2,322** | 2,138 | 1,872 |
| Half the hits elemental, 32% resistance | 2,306 | **2,545** | 2,229 |
| Heavy Physical boss slam (372.2) | **1,874** | 1,558 | 1,872 |
| Slams survived | 5 | 4 | 5 |

**Why this is fair.** The best is never more than 1.24x the worst (our limit is 1.4x, `targets.time_to_die_class_spread_max`). The Warrior is best against Physical hits, so his lead shrinks as later acts bring more elemental damage. The Ranger is best against mixed damage and worst against slams, so must Dash. The Mage all but ties with the Warrior against slams and is weakest in the other two rows, so range and Blink matter most to her: she must break away for 4 s to get the barrier back. Doc 04 simulates the same heroes against packs.

**Block example.** That Warrior swaps to a targe with 26 points (ignoring the targe's own Armor). A blocked slam drops from 372.2 to 111.7. Armor then sees a smaller hit and removes 39.1%, so 68 lands instead of 309. Average effective life against slams rises from 1,874 to 2,379 (+27%), in exchange for the two-hander's damage.

## Edge cases

- **What resets the 4 s timer:** any damage, including DoT ticks, blocked hits and damage the barrier soaked. A dodged hit doesn't.
- **Mixed hits.** Armor's K uses only the Physical part, after Block. Each other type uses its own resistance.
- **Barrier breaks mid-hit:** the rest of that hit goes to life.
- **Hit during the refill:** the refill stops, what came back stays, and the 4 s starts again.
- **Zero rating:** a percent bonus to nothing is nothing. Strength gives no Armor to a hero wearing none.
- **Hybrid armour:** layers multiply. 30% Dodge and 30% Armor let 49% through.
- **Dodge meter:** heavy attacks and DoT don't add to it. Block has no meter; it is a plain roll.
- **Changing gear:** life and barrier keep their current points, cut down to the new maximum if it is lower. If the maximum barrier rises, the extra part starts empty and the 4 s wait restarts. So swapping never heals.
- **No matching gear:** a Mage with Strength but no Armor gets nothing from the Strength.

## Acceptance criteria

1. A level 1 hero with 10 in everything has 100 life and no attribute bonus.
2. A level 60 hero with 63 Stamina has 1,548 life (± 1).
3. 425 Armor removes 32.7% (± 0.1) of a 148.9 Physical hit and none of a Fire hit.
4. 283 Dodge gives 27.1% against a level 60 attacker and 23.5% against level 65.
5. At 30% dodge, over 10,000 dodgeable hits, 30% (± 0.1) are dodged and never more than 3 in a row land.
6. A heavy attack is never dodged by the stat, but can be blocked.
7. A hit from outside the front 120° is never blocked.
8. An emptied barrier starts refilling 4.0 s after the last damage and is full at 6.0 s.
9. Taking a Mana Barrier robe off and on in a fight leaves the barrier empty, not full.
10. Speed, crit, cooldown and resistance stats past their caps change nothing.
11. Regen is 1% of max life a second, and 2% after 4 s without damage.

## Which attacks ignore Dodge (decided)

Any attack over 15% of hero life must be telegraphed (M). Magic chasers cross that line at level 40 and rare chasers at level 15, even with ordinary swings. If every telegraphed attack also ignored Dodge, the Ranger would lose their defence against them. **Decided by M, 2026-12-26:** everything over the line shows a warning, but only attacks tagged "heavy" (bruiser slams, boss heavies) ignore Dodge.

## What this changes elsewhere

- **Spec 0005, attributes:** the "+2 per point" becomes +0.25% per point.
- **Spec 0005, Block:** targe values (21 to 26) and the "+% Chance to Block" mod become Block points.
- **Spec 0005, sustain:** life regen on gear is a share of life now (#324). Life on hit is a share of life too, healed once per attack (#335).
- **Issue #22:** Dodge's K follows the attacker's level instead of a per-act constant, which would jump at act borders. It is 6.5, not 5, so the Leather figures in 0005 come out slightly lower.
- **`Health` script:** 50 + 5 per Stamina becomes the max life rule above, and flat regen becomes 1%.

## Out of scope

The full damage order, DoT and slows (doc 02); levels and mobs (doc 03); time-to-kill targets (doc 04); skills; the stat screen; tuning above level 60.

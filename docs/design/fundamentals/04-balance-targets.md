# Fundamentals 04: Balance targets

Owner: Design · Status: **PROPOSED**, waiting on M's review. All numbers live in [`data/balance/fundamentals.json`](../../../data/balance/fundamentals.json).

## Goal

A fight should feel the same length at level 5 and level 55, while the numbers grow and the mistakes cost more. A normal mob dies in about three seconds. A pack kills you in seven to nine seconds if you just stand there. A boss is a one to two minute fight. The story takes about ten hours.

## Principles

1. **Seconds first, numbers second.** We choose how long a fight lasts, then set life and damage to fit.
2. **The hero grows, the zone does not.** Difficulty is fixed per zone. Coming back stronger feels strong.
3. **Skill beats stats.** Standing still loses. Moving, dodging and hitting several mobs wins.
4. **A small hit never surprises you.** Anything over 15% of base life is telegraphed (`mobs.telegraph_above_pct_of_base_life`).
5. **Different, not better.** Each class has its own way to survive. In average gear, none may last more than 1.4 times as long as another.
6. **An average hero, not a perfect one.** We tune for the gear people really find.

## Targets and why

| Target (`targets`) | Acts 1 / 2 / 3 / 4 | Why |
| --- | --- | --- |
| Kill a normal mob | 2.4-3.5 / 2.4-3.5 / 2.2-3.2 / 2-3 s | Three to six hits. Each hit matters, and a pack does not drag. |
| Kill a boss, attacking without pause | 60-120 s, act 4 up to 150 s | Real fights run longer, because you stop to dodge. If you attack 70% of the time, 80 s becomes about 115 s. |
| Die while standing still | 7-11 / 7-10 / 6-9 / 5-8 s | Time to read the fight and react. It tightens as players learn. |
| Safest class over weakest | 1.4x at most in average gear, 1.6x in great gear | Keeps every class playable. |
| Story length | 9 to 11 hours | M's target of about 10. |

Every class must meet the kill and die targets at the middle level of every act. A test checks this on every pull request.

## How the classes differ

- **Warrior.** Lasts longest in acts 1 and 2, and pays for it by fighting in reach of everything. Armor still works on heavy attacks. It does nothing against elements, so his lead is gone by act 3, and he most needs to hit groups in act 4.
- **Ranger.** Dodge works on every normal hit, whatever the element, but not on heavy attacks. From act 2 on, a bruiser in the pack costs her more time than it costs the Warrior. She has range, and the slowest single-target kills from act 2.
- **Mage.** Lasts the shortest time standing still, by up to 1.3 times in act 1 and less later. The barrier comes back between fights, so the Mage starts each pack fresh. Kills slowest at level 1, then fastest from act 2, because Mage gear also rolls spell damage.

## Worked examples

**A Warrior kills a level 1 chaser.** The axe averages 18. Level 1 skills are worth 1.25 times a basic attack, so a hit is 22.5. The mob has 80 life, so it takes 4 hits. The first lands at 0.40 s and the other three follow 0.85 s apart: 0.40 + 3 x 0.85 = **2.95 s**. With basic attacks only it takes 5 hits, or **3.80 s**, which matches spec 0002.

**Three chasers attack a level 1 Warrior.** Each hits for 10 every 1.6 s, so 18.75 damage a second. His 30 Armor removes 90% x 30 / (30 + 50) = 33.75% of Physical damage. 5% of hits are elemental and ignore Armor. He takes 18.75 x (0.95 x 0.6625 + 0.05) = 12.7 a second, and heals 1. 100 life / 11.7 = **8.5 s**.

## The gear we assume

`expected_hero` comes from playing out loot drops for all three classes to level 60, using spec 0005's drop rates and mod tables. It assumes a two-handed weapon, which fills nine item slots.

| At level | Items with the main attribute | Items with Stamina | Main attribute from gear | Stamina from gear |
| --- | --- | --- | --- | --- |
| 15 | about 4 | about 3 | 29 | 17 |
| 30 | about 4 to 5 | about 3 to 4 | 41 | 20 |
| 45 | about 4 to 5 | about 4 | 47 | 28 |
| 60 | about 5 | about 4 | 60 | 34 |

Passives make up the rest: by level 60 about 30 main attribute, 20 Stamina and 30% more defences. **The skill-tree design has to deliver that**, along with the `skill` budget of 2.4 times basic-attack damage at level 60. Vendors and crafting are not counted. The loot simulation was a one-off script and is not in the repo, so this table is a snapshot, not a tested number.

## Levers, in the order to pull them

Change one at a time, then run the simulation.

| If this feels wrong | Pull first | Then | Leave alone |
| --- | --- | --- | --- |
| Mobs die too fast or slow everywhere | `mobs.life_at_level_1` | | Weapon damage |
| Only late mobs feel wrong | `mobs.life_extra_per_level` | The `skill` budget | 1.04 growth |
| One mob type feels wrong | Its `life`, `damage` or `attack_interval` in `mobs.roles` | Its rank | The hero |
| Hero dies too fast | `acts.attackers` (pack size) | `mobs.damage_extra_per_level`, downward only | Base life |
| One class is too weak or strong | Its skills and passives | Its defence on gear, then `dodge_k_per_reference_hit` for the Ranger | Shared rules |
| Bosses too short or long | `mobs.roles.boss.life` | Boss pauses and phases | Rank multipliers |
| Story too short or long | `levelling.kills_plateau` | Mobs per zone | The XP growth rate |

The 1.04 growth per level comes last, because gear, life, mobs and XP all share it.

## Simulation results

<!-- generated:start -->
_Generated by `tools/design/fundamentals/simulate.gd`. Do not edit by hand._

### The hero these tables assume

An average hero in the gear they are likely to have. Source: `expected_hero`.

| Level | Life | Damage per second, Warrior / Ranger / Mage | Warrior: Physical removed | Ranger: hits dodged | Mage: barrier, share of life | Chaser life | Chaser hit |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 100 | 27 / 26 / 22 | 34% | 20% | 23% | 80 | 10 |
| 15 | 210 | 83 / 78 / 83 | 42% | 28% | 28% | 206 | 19 |
| 30 | 405 | 182 / 172 / 203 | 35% | 27% | 23% | 503 | 38 |
| 45 | 803 | 423 / 399 / 484 | 35% | 29% | 25% | 1141 | 76 |
| 60 | 1558 | 877 / 829 / 1029 | 33% | 29% | 22% | 2480 | 149 |

### Time to kill one mob

Hero attacks without pause. The quick column is life / damage per second; the others are simulated swing by swing with damage rolls and crits.

| Act | Class | Normal, quick | Normal | Magic | Rare | Boss | Normal target | Boss target |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 (level 8) | Warrior | 2.7 s | 2.7 s | 5.4 s | 13.7 s | 80 s | 2.4 to 3.5 s | 60 to 120 s |
| 1 (level 8) | Ranger | 2.9 s | 2.9 s | 5.8 s | 14.5 s | 85 s | 2.4 to 3.5 s | 60 to 120 s |
| 1 (level 8) | Mage | 3.0 s | 3.0 s | 6.0 s | 14.9 s | 88 s | 2.4 to 3.5 s | 60 to 120 s |
| 2 (level 23) | Warrior | 2.7 s | 2.6 s | 5.3 s | 13.2 s | 78 s | 2.4 to 3.5 s | 60 to 120 s |
| 2 (level 23) | Ranger | 2.8 s | 2.8 s | 5.6 s | 14.1 s | 82 s | 2.4 to 3.5 s | 60 to 120 s |
| 2 (level 23) | Mage | 2.5 s | 2.5 s | 5.0 s | 12.4 s | 73 s | 2.4 to 3.5 s | 60 to 120 s |
| 3 (level 38) | Warrior | 2.7 s | 2.7 s | 5.5 s | 13.7 s | 81 s | 2.2 to 3.2 s | 60 to 120 s |
| 3 (level 38) | Ranger | 2.9 s | 3.0 s | 5.8 s | 14.5 s | 85 s | 2.2 to 3.2 s | 60 to 120 s |
| 3 (level 38) | Mage | 2.4 s | 2.5 s | 4.9 s | 12.1 s | 71 s | 2.2 to 3.2 s | 60 to 120 s |
| 4 (level 53) | Warrior | 2.8 s | 2.8 s | 5.6 s | 13.9 s | 81 s | 2 to 3 s | 60 to 150 s |
| 4 (level 53) | Ranger | 2.9 s | 2.9 s | 5.9 s | 14.6 s | 86 s | 2 to 3 s | 60 to 150 s |
| 4 (level 53) | Mage | 2.4 s | 2.4 s | 4.7 s | 11.9 s | 70 s | 2 to 3 s | 60 to 150 s |

### Time to die standing still

Hero does nothing while the act's usual number of chasers attack. Unlucky is the worst 1 in 10. With a bruiser: one chaser is swapped for one, and its heavy hits ignore Dodge. Spread is safest class over weakest.

| Act | Class | Quick | Simulated | Unlucky | With a bruiser | Target | Spread |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 (level 8) | Warrior | 9.7 s | 9.5 s | 8.9 s | 8.4 s | 7 to 11 s |  |
| 1 (level 8) | Ranger | 8.0 s | 8.1 s | 7.4 s | 7.0 s | 7 to 11 s |  |
| 1 (level 8) | Mage | 7.4 s | 7.2 s | 6.6 s | 6.9 s | 7 to 11 s | 1.33x |
| 2 (level 23) | Warrior | 9.5 s | 9.4 s | 8.8 s | 8.5 s | 7 to 10 s |  |
| 2 (level 23) | Ranger | 9.1 s | 8.9 s | 8.3 s | 7.3 s | 7 to 10 s |  |
| 2 (level 23) | Mage | 8.0 s | 7.9 s | 7.1 s | 7.5 s | 7 to 10 s | 1.19x |
| 3 (level 38) | Warrior | 7.9 s | 8.1 s | 6.6 s | 7.1 s | 6 to 9 s |  |
| 3 (level 38) | Ranger | 8.1 s | 8.4 s | 6.6 s | 7.0 s | 6 to 9 s |  |
| 3 (level 38) | Mage | 7.1 s | 7.3 s | 5.8 s | 6.9 s | 6 to 9 s | 1.14x |
| 4 (level 53) | Warrior | 6.9 s | 7.0 s | 6.6 s | 6.5 s | 5 to 8 s |  |
| 4 (level 53) | Ranger | 7.4 s | 7.4 s | 6.6 s | 6.5 s | 5 to 8 s |  |
| 4 (level 53) | Mage | 6.4 s | 6.4 s | 5.8 s | 6.2 s | 5 to 8 s | 1.15x |

### Trading blows with a pack

Same pack, hero attacks but never moves or dodges. Share of fights won.

| Act | Class | Hits 1 mob | Hits 2 mobs | Hits all |
| --- | --- | --- | --- | --- |
| 1 (level 8) | Warrior | 100% (41% life left) | 100% (62% life left) | 100% (71% life left) |
| 1 (level 8) | Ranger | 100% (27% life left) | 100% (53% life left) | 100% (64% life left) |
| 1 (level 8) | Mage | 100% (22% life left) | 100% (58% life left) | 100% (75% life left) |
| 2 (level 23) | Warrior | 100% (43% life left) | 100% (64% life left) | 100% (72% life left) |
| 2 (level 23) | Ranger | 100% (38% life left) | 100% (60% life left) | 100% (69% life left) |
| 2 (level 23) | Mage | 100% (43% life left) | 100% (73% life left) | 100% (85% life left) |
| 3 (level 38) | Warrior | 65% (20% life left) | 100% (51% life left) | 100% (66% life left) |
| 3 (level 38) | Ranger | 59% (19% life left) | 100% (49% life left) | 100% (64% life left) |
| 3 (level 38) | Mage | 65% (25% life left) | 100% (62% life left) | 100% (80% life left) |
| 4 (level 53) | Warrior | 20% (2% life left) | 100% (37% life left) | 100% (59% life left) |
| 4 (level 53) | Ranger | 49% (4% life left) | 100% (41% life left) | 100% (60% life left) |
| 4 (level 53) | Mage | 51% (5% life left) | 100% (51% life left) | 100% (76% life left) |

### Too low or too high for the zone

Average of the three classes. The zone never changes; the hero's level does.

| Act and zone | Hero level | Kill a normal | Kill the boss | Die |
| --- | --- | --- | --- | --- |
| 1 (level 8) | 3 (-5) | 4.5 s | 130 s | 5.9 s |
| 1 (level 8) | 8 | 2.9 s | 85 s | 8.3 s |
| 1 (level 8) | 13 (+5) | 1.9 s | 56 s | 12.3 s |
| 2 (level 23) | 18 (-5) | 3.5 s | 103 s | 6.7 s |
| 2 (level 23) | 23 | 2.6 s | 78 s | 8.7 s |
| 2 (level 23) | 28 (+5) | 2.0 s | 59 s | 11.8 s |
| 3 (level 38) | 33 (-5) | 3.6 s | 105 s | 5.9 s |
| 3 (level 38) | 38 | 2.7 s | 79 s | 7.9 s |
| 3 (level 38) | 43 (+5) | 2.1 s | 60 s | 10.3 s |
| 4 (level 53) | 48 (-5) | 3.5 s | 101 s | 5.2 s |
| 4 (level 53) | 53 | 2.7 s | 79 s | 7.0 s |
| 4 (level 53) | 58 (+5) | 2.1 s | 62 s | 9.0 s |

### Naked hero

On-level weapon only: no armour, attributes or resistance. Skills, crit and speed stay.

| Act | Hero | Kill a normal | Kill the boss | Die |
| --- | --- | --- | --- | --- |
| 1 (level 8) | Expected gear | 2.9 s | 85 s | 8.3 s |
| 1 (level 8) | Only a plain weapon | 3.2 s | 96 s | 5.2 s |
| 2 (level 23) | Expected gear | 2.6 s | 78 s | 8.7 s |
| 2 (level 23) | Only a plain weapon | 3.6 s | 105 s | 4.4 s |
| 3 (level 38) | Expected gear | 2.7 s | 79 s | 7.9 s |
| 3 (level 38) | Only a plain weapon | 4.0 s | 116 s | 3.4 s |
| 4 (level 53) | Expected gear | 2.7 s | 79 s | 7.0 s |
| 4 (level 53) | Only a plain weapon | 4.2 s | 125 s | 2.9 s |

### What if skills or gear miss the budget

Average of the three classes. Poor gear is weapon x0.8, attributes x0.5, defences x0.6, resistance x0.5. Great gear is weapon x1.4, attributes x1.5, defences x2.0, resistance x1.5.

| Act | Case | Kill a normal | Kill the boss | Die |
| --- | --- | --- | --- | --- |
| 2 (level 23) | Expected | 2.6 s | 78 s | 8.7 s |
| 2 (level 23) | Skills at half budget | 5.3 s | 156 s | 8.7 s |
| 2 (level 23) | Skills at 1.5x budget | 1.8 s | 52 s | 8.7 s |
| 2 (level 23) | Poor gear | 3.8 s | 111 s | 6.8 s |
| 2 (level 23) | Great gear | 1.7 s | 50 s | 12.7 s |
| 2 (level 23) | Great gear and 1.5x skills | 1.1 s | 33 s | 12.7 s |
| 4 (level 53) | Expected | 2.7 s | 79 s | 7.0 s |
| 4 (level 53) | Skills at half budget | 5.4 s | 159 s | 7.0 s |
| 4 (level 53) | Skills at 1.5x budget | 1.7 s | 53 s | 7.0 s |
| 4 (level 53) | Poor gear | 4.2 s | 121 s | 4.6 s |
| 4 (level 53) | Great gear | 1.6 s | 48 s | 11.2 s |
| 4 (level 53) | Great gear and 1.5x skills | 1.1 s | 32 s | 11.2 s |

### Class by class: average against great gear

Standing still, as above. Great gear is the same as in the table before this one.

| Act | Gear | Warrior | Ranger | Mage | Safest over weakest |
| --- | --- | --- | --- | --- | --- |
| 1 (level 8) | Average | 9.7 s | 8.0 s | 7.4 s | 1.30x |
| 1 (level 8) | Great | 13.9 s | 10.6 s | 9.4 s | 1.48x |
| 2 (level 23) | Average | 9.5 s | 9.1 s | 8.0 s | 1.19x |
| 2 (level 23) | Great | 14.2 s | 13.8 s | 10.9 s | 1.31x |
| 3 (level 38) | Average | 7.9 s | 8.1 s | 7.1 s | 1.15x |
| 3 (level 38) | Great | 12.3 s | 13.3 s | 10.2 s | 1.31x |
| 4 (level 53) | Average | 6.9 s | 7.4 s | 6.4 s | 1.16x |
| 4 (level 53) | Great | 11.3 s | 12.9 s | 9.6 s | 1.35x |

### What 10 more points are worth

On top of the average hero's gear. Main attribute is Strength, Agility or Intellect.

| Level | Class | +10 main: damage | +10 main: time to die | +10 Stamina: life |
| --- | --- | --- | --- | --- |
| 1 | Warrior | +5.0% | +0.8% | +10.0% |
| 1 | Ranger | +5.0% | +0.5% | +10.0% |
| 1 | Mage | +5.0% | +0.5% | +10.0% |
| 30 | Warrior | +3.9% | +0.6% | +7.7% |
| 30 | Ranger | +3.9% | +0.6% | +7.7% |
| 30 | Mage | +2.8% | +0.4% | +7.7% |
| 60 | Warrior | +3.4% | +0.4% | +6.5% |
| 60 | Ranger | +3.4% | +0.6% | +6.5% |
| 60 | Mage | +2.4% | +0.4% | +6.5% |

### One hit as a share of a hero's base life

Over 15% the attack must be telegraphed (issue #6).

| Mob | Level 1 | Level 30 | Level 60 |
| --- | --- | --- | --- |
| Normal Swarmer | 5.0% | 6.2% | 7.4% |
| Normal Ranged | 8.0% | 9.9% | 11.8% |
| Normal Chaser | 10.0% | 12.3% | 14.7% |
| Magic Chaser | 11.5% | 14.2% | 16.9% (telegraph) |
| Rare Chaser | 13.5% | 16.6% (telegraph) | 19.9% (telegraph) |
| Normal Bruiser | 20.0% (telegraph) | 24.6% (telegraph) | 29.4% (telegraph) |
| Boss | 25.0% (telegraph) | 30.8% (telegraph) | 36.8% (telegraph) |

### Hours per act

At 13 normal-kill equivalents a minute, walking and looting included.

| Act | Levels | Kills | Time |
| --- | --- | --- | --- |
| 1 | 1 to 15 | 1420 | 1.8 h |
| 2 | 15 to 30 | 2100 | 2.7 h |
| 3 | 30 to 45 | 2100 | 2.7 h |
| 4 | 45 to 60 | 2100 | 2.7 h |
| Story | 1 to 60 | 7720 | 9.9 h |

### XP from mobs below your level

Share of the mob's normal XP. Mobs above your level give no bonus.

| Levels below you | XP kept |
| --- | --- |
| 3 | 100% |
| 4 | 85% |
| 5 | 70% |
| 6 | 55% |
| 7 | 40% |
| 8 | 25% |
| 9 | 10% |
| 15 | 10% |

### What +50 Strength does to Physical damage removed

Spec 0005's flat +2 Armor per point against this spec's percent.

| Level | Without it | Old rule: +2 Armor a point | New rule: percent |
| --- | --- | --- | --- |
| 1 | 34% | 65% | 36% |
| 15 | 43% | 61% | 45% |
| 30 | 37% | 52% | 40% |
| 60 | 36% | 42% | 39% |

### Dodge streak protection

The most dodgeable hits that can land in a row.

| Dodge chance | Longest streak of hits |
| --- | --- |
| 10% | 9 |
| 20% | 4 |
| 30% | 3 |
| 40% | 2 |
| 50% | 1 |
| 90% | 1 |
<!-- generated:end -->

How to read them: if the "quick" and simulated columns drift apart, whole hits and luck matter more than the averages suggest.

## What the tables tell us

- **Hitting one mob at a time loses in act 4.** A hero who stands still and hits only one mob usually dies: the Warrior wins about one fight in five, the Ranger and Mage about half. Hitting two wins every time. So every build needs a way to hit a group by act 4.
- **Five levels too low is hard but possible.** Five levels too high is easy, but pays only 70% XP.
- **Great gear pulls the classes apart** most in act 1, where a Warrior in great Plate lasts about 1.5 times as long as a Mage.
- **Armour matters more every act.** A hero without it, or the attributes and resistance on it, lasts about 60% as long in act 1 and 40% in act 4.
- **Skills are the biggest risk.** At half budget, kills take twice as long. With great gear and strong skills, act 4 mobs die in about a second.

## Known risks

1. **Skill budget.** Nothing here works until the trees land near the `skill` row. Check every tree against it.
2. **Mob damage has almost no room to grow.** At level 60 a normal chaser hits for 14.7% of base life. The telegraph limit is 15%. More danger must come from more mobs, not bigger hits.
3. **Magic and rare mobs pass that limit** before level 60, so their basic attacks need a warning too. If "telegraphed" also means "ignores Dodge", the Ranger loses her defence against them. PROPOSED: only bruiser and boss heavy attacks ignore Dodge.
4. **Mage gear.** Staff spell damage makes the Mage the best single-target class from act 2. Spec 0002 wanted the lowest. PROPOSED for spec 0005: stop doubling spell damage on staves.
5. **Great gear is far above average gear.** A good rare set in spec 0005 has about four times the defence of the average hero's. The tables test twice, not four times. At four times, the class gap passes 1.6x. PROPOSED for spec 0005: narrow the gap between average and good rares.
6. **Flat life regen is strong early and weak late.** In the loot runs it reached about 1.5 to 2% of life a second around level 10, and 0.3% at level 60. The tables leave gear regen out.
7. **The Warrior in act 4.** Elements get past Armor, so he trails when he hits one mob at a time. Act 2 to 4 elemental share is already set lower (25 / 35 / 40%) to help. Next step if he still trails: some elemental protection in the Bulwark or Warcry tree.
8. **The average hero is an assumption** (PLACEHOLDER, #148). The targets are only as good as that row. It must be worked out again once spec 0005 and the skill trees are on `main`.
9. **Levels 61 to 100 are parked.** Those values are rough and have no targets.

## Edge cases

- The simulated hero never moves, uses the class dodge, blocks, or gains life on hit. Real players do better.
- Skills are modelled as stronger basic attacks. Real skills come in bursts, so openers will feel faster.
- Every class deals Physical damage here, as in the Alpha. If the Mage's staff later deals Fire, bosses no longer cut it by 15%, and an act 4 boss dies in about 60 s, right on the lower limit.
- Damage over time, Shock and Wither have formulas and tests but are not in the fight tables.

## Acceptance criteria

- `tests/unit/test_fundamentals.gd` passes. It checks the formulas, the targets and that the tables above match the data.
- After any change to the JSON, run `godot --headless --script res://tools/design/fundamentals/simulate.gd -- --write` and commit the result.
- Playtest: at level 1 with no gear, each class kills the test chaser with basic attacks in 3.5 to 5 seconds.
- Playtest: at the middle of each act, a hero standing still in a normal pack dies inside the target band.

## Changes to other specs

- **0005:** attribute effects become percentages (see the +50 Strength table). Mob life grows faster than 1.04 per level. Leather gives slightly less Dodge, because Dodge K is now 6.5. Staff spell damage needs a look.
- **#6 (mobs):** takes mob life, damage and the telegraph limit from here.
- **#5 (skills):** takes the `skill` budget and the passive totals from here.

## Out of scope

Levels 61 to 100, uniques, vendors, crafting, food buffs, single mob designs and boss phases.

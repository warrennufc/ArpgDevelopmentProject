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
| Die while doing nothing (no moving, no attacking) | 7-11 / 7-10 / 6-9 / 5-8 s | Time to read the fight and react. It tightens as players learn. |
| Harder pack: win while fighting from one spot | 10% at most, however many mobs you hit | Standing still must lose somewhere, or moving is pointless. |
| Harder pack: win while moving | 85% at least when each attack hits three, 50% when it hits two | It must reward skill, not be unfair. |
| Harder pack: win while moving clumsily | 65% at least when each attack hits three | One mistake more should hurt, not end every fight. |
| Safest class over weakest | 1.4x at most in average gear, 1.6x in great gear | Keeps every class playable. |
| Story length | 9 to 11 hours | M's target of about 10. |

Every class must meet the kill and die targets at the middle level of every act. A test checks this on every pull request.

## How the classes differ

- **Warrior.** Lasts longest in acts 1 and 2, and pays for it by fighting in reach of everything. Armor still works on heavy attacks. It does nothing against elements, so his lead is gone by act 3.
- **Ranger.** Dodge works on every normal hit, whatever the element, but not on heavy attacks. From act 2 on, a bruiser in the pack costs her more time than it costs the Warrior. She has range, and slightly slower single-target kills than the Warrior.
- **Mage.** Lasts the shortest time standing still, by up to 1.3 times in act 1 and less later. The barrier comes back between fights, so the Mage starts each pack fresh. Kills slowest in act 1, then keeps pace with the others, because Mage gear also rolls spell damage.

## Worked examples

**A Warrior kills a level 1 chaser.** The axe averages 18. Level 1 skills are worth 1.3 times a basic attack, so a hit is 23.4. The mob has 80 life, so it takes 4 hits. The first lands at 0.40 s and the other three follow 0.85 s apart: 0.40 + 3 x 0.85 = **2.95 s**. With basic attacks only it takes 5 hits, or **3.80 s**, which matches spec 0002.

**Three chasers attack a level 1 Warrior.** Each hits for 10 every 1.6 s, so 18.75 damage a second. His 30 Armor removes 90% x 30 / (30 + 50) = 33.75% of Physical damage. 5% of hits are elemental and ignore Armor. He takes 18.75 x (0.95 x 0.6625 + 0.05) = 12.7 a second, and heals 1. 100 life / 11.7 = **8.5 s**.

## The gear we assume

`expected_hero` comes from playing out loot drops for all three classes to level 60, using spec 0005's drop rates and mod tables. It assumes a two-handed weapon, which fills nine item slots.

| At level | Items with the main attribute | Items with Stamina | Main attribute from gear | Stamina from gear |
| --- | --- | --- | --- | --- |
| 15 | about 4 | about 3 | 29 | 17 |
| 30 | about 4 to 5 | about 3 to 4 | 41 | 20 |
| 45 | about 4 to 5 | about 4 | 47 | 28 |
| 60 | about 5 | about 4 | 60 | 34 |

Passives make up the rest: by level 60 about 30 main attribute, 20 Stamina and 30% more defences. **The skill-tree design has to deliver that**, along with the `skill` budget of 2.6 times basic-attack damage at level 60. The `skill` row now follows the simulated trees in #152. Vendors and crafting are not counted. The loot simulation was a one-off script and is not in the repo, so this table is a snapshot, not a tested number.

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
| 1 | 100 | 28 / 27 / 23 | 34% | 20% | 23% | 80 | 10 |
| 15 | 210 | 101 / 96 / 92 | 42% | 28% | 28% | 236 | 19 |
| 30 | 405 | 241 / 227 / 232 | 35% | 27% | 23% | 611 | 38 |
| 45 | 803 | 492 / 464 / 481 | 35% | 29% | 25% | 1236 | 76 |
| 60 | 1558 | 951 / 898 / 945 | 33% | 29% | 22% | 2468 | 149 |

### Time to kill one mob

Hero attacks without pause. The quick column is life / damage per second; the others are simulated swing by swing with damage rolls and crits.

| Act | Class | Normal, quick | Normal | Magic | Rare | Boss | Normal target | Boss target |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 (level 8) | Warrior | 2.6 s | 2.7 s | 5.2 s | 13.0 s | 76 s | 2.4 to 3.5 s | 60 to 120 s |
| 1 (level 8) | Ranger | 2.7 s | 2.7 s | 5.6 s | 13.8 s | 81 s | 2.4 to 3.5 s | 60 to 120 s |
| 1 (level 8) | Mage | 3.0 s | 3.0 s | 6.0 s | 15.0 s | 89 s | 2.4 to 3.5 s | 60 to 120 s |
| 2 (level 23) | Warrior | 2.5 s | 2.5 s | 4.9 s | 12.2 s | 72 s | 2.4 to 3.5 s | 60 to 120 s |
| 2 (level 23) | Ranger | 2.6 s | 2.6 s | 5.2 s | 13.0 s | 76 s | 2.4 to 3.5 s | 60 to 120 s |
| 2 (level 23) | Mage | 2.6 s | 2.6 s | 5.2 s | 13.1 s | 77 s | 2.4 to 3.5 s | 60 to 120 s |
| 3 (level 38) | Warrior | 2.5 s | 2.5 s | 5.1 s | 12.6 s | 74 s | 2.2 to 3.2 s | 60 to 120 s |
| 3 (level 38) | Ranger | 2.7 s | 2.7 s | 5.4 s | 13.4 s | 79 s | 2.2 to 3.2 s | 60 to 120 s |
| 3 (level 38) | Mage | 2.6 s | 2.6 s | 5.1 s | 13.0 s | 77 s | 2.2 to 3.2 s | 60 to 120 s |
| 4 (level 53) | Warrior | 2.6 s | 2.5 s | 5.1 s | 12.7 s | 75 s | 2 to 3 s | 60 to 150 s |
| 4 (level 53) | Ranger | 2.7 s | 2.8 s | 5.4 s | 13.5 s | 79 s | 2 to 3 s | 60 to 150 s |
| 4 (level 53) | Mage | 2.6 s | 2.5 s | 5.2 s | 12.9 s | 76 s | 2 to 3 s | 60 to 150 s |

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
| 1 (level 8) | Warrior | 100% (43% life left) | 100% (64% life left) | 100% (71% life left) |
| 1 (level 8) | Ranger | 100% (29% life left) | 100% (55% life left) | 100% (65% life left) |
| 1 (level 8) | Mage | 100% (22% life left) | 100% (58% life left) | 100% (75% life left) |
| 2 (level 23) | Warrior | 100% (45% life left) | 100% (65% life left) | 100% (73% life left) |
| 2 (level 23) | Ranger | 100% (42% life left) | 100% (62% life left) | 100% (71% life left) |
| 2 (level 23) | Mage | 100% (38% life left) | 100% (69% life left) | 100% (84% life left) |
| 3 (level 38) | Warrior | 78% (24% life left) | 100% (55% life left) | 100% (68% life left) |
| 3 (level 38) | Ranger | 76% (24% life left) | 100% (52% life left) | 100% (66% life left) |
| 3 (level 38) | Mage | 51% (21% life left) | 100% (58% life left) | 100% (78% life left) |
| 4 (level 53) | Warrior | 70% (7% life left) | 100% (45% life left) | 100% (64% life left) |
| 4 (level 53) | Ranger | 70% (8% life left) | 100% (43% life left) | 100% (62% life left) |
| 4 (level 53) | Mage | 31% (3% life left) | 100% (48% life left) | 100% (74% life left) |

### Trading blows with a harder pack

Attackers: 6 in act 1 (2 bruisers), 7 in act 2 (2 bruisers), 7 in act 3 (2 bruisers), 7 in act 4 (2 bruisers). Every hit is the same size as before. Share of fights won, chasers killed first. **Stands** never moves or dodges. **Moves** attacks 70% of the time, avoids 50% (Warrior), 70% (Ranger) or 70% (Mage) of ordinary swings, and 80% of slams. **Clumsy** avoids only 70% of slams.

| Act | Class | Stands, hits 1 | Stands, hits 2 | Stands, hits 4 | Stands, hits all | Moves, hits 1 | Moves, hits 2 | Moves, hits 3 | Clumsy, hits 3 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 (level 8) | Warrior | 0% | 0% | 0% | 2% | 34% (13% life left) | 89% (40% life left) | 96% (52% life left) | 83% |
| 1 (level 8) | Ranger | 0% | 0% | 0% | 0% | 38% (18% life left) | 85% (42% life left) | 94% (49% life left) | 71% |
| 1 (level 8) | Mage | 0% | 0% | 0% | 0% | 55% (39% life left) | 91% (63% life left) | 95% (69% life left) | 85% |
| 2 (level 23) | Warrior | 0% | 0% | 0% | 4% | 6% (2% life left) | 64% (24% life left) | 91% (41% life left) | 75% |
| 2 (level 23) | Ranger | 0% | 0% | 0% | 0% | 25% (11% life left) | 78% (37% life left) | 91% (49% life left) | 72% |
| 2 (level 23) | Mage | 0% | 0% | 0% | 0% | 36% (22% life left) | 90% (56% life left) | 98% (69% life left) | 84% |
| 3 (level 38) | Warrior | 0% | 0% | 0% | 3% | 5% (2% life left) | 56% (20% life left) | 92% (42% life left) | 74% |
| 3 (level 38) | Ranger | 0% | 0% | 0% | 0% | 30% (13% life left) | 79% (39% life left) | 94% (51% life left) | 79% |
| 3 (level 38) | Mage | 0% | 0% | 0% | 3% | 43% (28% life left) | 92% (59% life left) | 96% (71% life left) | 89% |
| 4 (level 53) | Warrior | 0% | 0% | 0% | 4% | 7% (2% life left) | 69% (25% life left) | 92% (42% life left) | 70% |
| 4 (level 53) | Ranger | 0% | 0% | 0% | 0% | 27% (12% life left) | 83% (40% life left) | 93% (50% life left) | 72% |
| 4 (level 53) | Mage | 0% | 0% | 0% | 4% | 52% (33% life left) | 95% (64% life left) | 97% (73% life left) | 93% |

### Too low or too high for the zone

Average of the three classes. The zone never changes; the hero's level does.

| Act and zone | Hero level | Kill a normal | Kill the boss | Die |
| --- | --- | --- | --- | --- |
| 1 (level 8) | 3 (-5) | 4.5 s | 133 s | 5.9 s |
| 1 (level 8) | 8 | 2.8 s | 82 s | 8.3 s |
| 1 (level 8) | 13 (+5) | 1.8 s | 52 s | 12.3 s |
| 2 (level 23) | 18 (-5) | 3.4 s | 101 s | 6.7 s |
| 2 (level 23) | 23 | 2.6 s | 75 s | 8.7 s |
| 2 (level 23) | 28 (+5) | 1.9 s | 56 s | 11.8 s |
| 3 (level 38) | 33 (-5) | 3.3 s | 97 s | 5.9 s |
| 3 (level 38) | 38 | 2.6 s | 77 s | 7.9 s |
| 3 (level 38) | 43 (+5) | 2.0 s | 60 s | 10.3 s |
| 4 (level 53) | 48 (-5) | 3.2 s | 96 s | 5.2 s |
| 4 (level 53) | 53 | 2.6 s | 77 s | 7.0 s |
| 4 (level 53) | 58 (+5) | 2.1 s | 62 s | 9.0 s |

### Naked hero

On-level weapon only: no armour, attributes or resistance. Skills, crit and speed stay.

| Act | Hero | Kill a normal | Kill the boss | Die |
| --- | --- | --- | --- | --- |
| 1 (level 8) | Expected gear | 2.8 s | 82 s | 8.3 s |
| 1 (level 8) | Only a plain weapon | 3.1 s | 91 s | 5.2 s |
| 2 (level 23) | Expected gear | 2.6 s | 75 s | 8.7 s |
| 2 (level 23) | Only a plain weapon | 3.3 s | 97 s | 4.4 s |
| 3 (level 38) | Expected gear | 2.6 s | 77 s | 7.9 s |
| 3 (level 38) | Only a plain weapon | 3.6 s | 107 s | 3.4 s |
| 4 (level 53) | Expected gear | 2.6 s | 77 s | 7.0 s |
| 4 (level 53) | Only a plain weapon | 4.0 s | 116 s | 2.9 s |

### What if skills or gear miss the budget

Average of the three classes. Poor gear is weapon x0.8, attributes x0.5, defences x0.6, resistance x0.5. Great gear is weapon x1.4, attributes x1.5, defences x2.0, resistance x1.5.

| Act | Case | Kill a normal | Kill the boss | Die |
| --- | --- | --- | --- | --- |
| 2 (level 23) | Expected | 2.6 s | 75 s | 8.7 s |
| 2 (level 23) | Skills at half budget | 5.1 s | 150 s | 8.7 s |
| 2 (level 23) | Skills at 1.5x budget | 1.7 s | 50 s | 8.7 s |
| 2 (level 23) | Poor gear | 3.6 s | 106 s | 6.8 s |
| 2 (level 23) | Great gear | 1.7 s | 48 s | 12.7 s |
| 2 (level 23) | Great gear and 1.5x skills | 1.1 s | 32 s | 12.7 s |
| 4 (level 53) | Expected | 2.6 s | 77 s | 7.0 s |
| 4 (level 53) | Skills at half budget | 5.2 s | 154 s | 7.0 s |
| 4 (level 53) | Skills at 1.5x budget | 1.7 s | 51 s | 7.0 s |
| 4 (level 53) | Poor gear | 3.9 s | 115 s | 4.6 s |
| 4 (level 53) | Great gear | 1.6 s | 47 s | 11.2 s |
| 4 (level 53) | Great gear and 1.5x skills | 1.1 s | 31 s | 11.2 s |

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
| 30 | Mage | +3.3% | +0.4% | +7.7% |
| 60 | Warrior | +3.4% | +0.4% | +6.5% |
| 60 | Ranger | +3.4% | +0.6% | +6.5% |
| 60 | Mage | +2.8% | +0.4% | +6.5% |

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

- **Hitting one mob at a time loses in act 4.** A hero who stands still and hits only one mob is gambling: the Warrior and Ranger win about 7 fights in 10, the Mage about 3. Hitting two wins every time. So every build needs a way to hit a group by act 4.
- **Five levels too low is hard but possible.** Five levels too high is easy, but pays only 70% XP.
- **Great gear pulls the classes apart** most in act 1, where a Warrior in great Plate lasts about 1.5 times as long as a Mage.
- **Armour matters more every act.** A hero without it, or the attributes and resistance on it, lasts about 60% as long in act 1 and 40% in act 4.
- **Skills are the biggest risk.** At half budget, kills take twice as long. With great gear and strong skills, act 4 mobs die in about a second.

## Known risks

1. **Skill budget.** The `skill` row comes from the simulated trees in #152, not from play. Check it again whenever a tree changes.
2. **Mob damage has almost no room to grow.** At level 60 a normal chaser hits for 14.7% of base life. The telegraph limit is 15%. More danger must come from more mobs, not bigger hits.
3. **Magic and rare mobs pass that limit** before level 60, so their basic attacks need a warning too. If "telegraphed" also means "ignores Dodge", the Ranger loses her defence against them. M decided on 2026-12-26: only attacks tagged heavy (bruisers and bosses) ignore Dodge.
4. **Mage gear.** These tables assume spell damage on Mage gear is **half** of what spec 0005 has today (PROPOSED). As 0005 is written, the Mage would kill fastest from act 2.
5. **Great gear is far above average gear.** A good rare set in spec 0005 has about four times the defence of the average hero's. The tables test twice, not four times. At four times, the class gap passes 1.6x. PROPOSED for spec 0005: narrow the gap between average and good rares.
6. **Flat life regen is strong early and weak late.** In the loot runs it reached about 1.5 to 2% of life a second around level 10, and 0.3% at level 60. The tables leave gear regen out.
7. **The Mage in act 4** loses most often when standing still and hitting one mob at a time. That suits a class built to hit groups and keep away, but playtests should watch it.
8. **The average hero is an assumption** (PLACEHOLDER, #148). The targets are only as good as that row. It must be worked out again once spec 0005 and the skill trees are on `main`.
9. **Attacking without ever moving beats an ordinary pack.** Principle 3 says it should lose. The target above covers a hero who does nothing at all; one who fights back thins the pack out first. With the simulated skill trees (#152), all twelve builds beat the act's usual pack of 3 to 4 chasers from one spot, with 38% life or more left. It takes 5 to 8 chasers in reach at once in act 1, and 6 to 9 in act 4, to kill them. **Answer (approved by M, 2026-12-26):** harder packs. Our build of it (`hard_pack`): 6 attackers in act 1 and 7 from act 2, two of them bruisers, with every single hit unchanged (risk 2). Fighting from one spot wins 4% at most, even if every swing hits all of them. A hero who moves is no longer assumed to be perfect: they attack 70% of the time, and are caught by 1 slam in 5 and by 3 to 5 ordinary swings in 10. They win about 90% or more when each attack hits three (the Warrior in acts 2 and 3 a little under, down to 87% with other random seeds, so the target is 85%), and 56% or more when it hits two. **Slams matter most:** caught by 3 in 10 instead of 2, the same hero drops to 70% at worst. Ordinary swings and attacking time count too, a little less. **Hitting one mob at a time loses more often than not** for almost everyone, so the first hard pack must come after the player's first group attack. Still open: how many packs in a zone are hard ones, which World & Levels sets. Run against the twelve builds in #152: 46 of 48 cases lose standing still, as they should. The two that win too often are both Gatekeeper.
10. **Levels 61 to 100 are parked.** Those values are rough and have no targets.

## Edge cases

- The simulated hero never moves, uses the class dodge, blocks, or gains life on hit. Real players do better. The one exception is the "Moves" and "Clumsy" columns of the harder-pack table; their avoid rates are an ASSUMPTION until playtests count them, and range is not modelled. A scripted average player in the real game, with the chaser of spec 0007 and the axe, avoids more than assumed: about 75% of the blows of three chasers and 87% of seven, with a dodge. So the assumption is on the careful side for ordinary swings; slams were not counted.
- Every attacker here is always in reach. In today's build only 4 or 5 of 7 chasers get there; spec 0007's rule 5 fixes that.
- Mobs here keep swinging while they are being hit. The game does the same since #210 (**a wind-up holds its ground**, spec 0002 with PR #219): a hero who holds attack still takes about 81% of the blows. They also assume one swing per attack time, which spec 0002's rule "Moving never makes him attack faster" keeps true.
- Skills are modelled as stronger basic attacks. Real skills come in bursts, so openers will feel faster.
- Every class deals Physical damage here, as in the Alpha. Bosses take 85% of every damage type, so a staff that deals Fire later kills them just as fast.
- Damage over time, Shock and Wither have formulas and tests but are not in the fight tables.

## Acceptance criteria

- `tests/unit/test_fundamentals.gd` passes. It checks the formulas, the targets and that the tables above match the data.
- After any change to the JSON, run `godot --headless --script res://tools/design/fundamentals/simulate.gd -- --write` and commit the result.
- Playtest: at level 1 with no gear, each class kills the test chaser with basic attacks in 3.5 to 5 seconds.
- Playtest: at the middle of each act, a hero who neither moves nor attacks in a normal pack dies inside the target band.

## Changes to other specs

- **0005:** attribute effects become percentages (see the +50 Strength table). Mob life grows faster than 1.04 per level. Leather gives slightly less Dodge, because Dodge K is now 6.5. Spell damage on Mage gear is halved.
- **#6 (mobs):** takes mob life, damage and the telegraph limit from here.
- **#5 (skills):** takes the `skill` budget and the passive totals from here.

## Out of scope

Levels 61 to 100, uniques, vendors, crafting, food buffs, single mob designs and boss phases.

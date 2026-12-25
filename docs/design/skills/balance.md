# Skill trees: balance

Owner: Design · Status: **PROPOSED**. Every number comes from a simulation, none from play. Rules and targets: [README.md](README.md). The average hero, mob life and time bands are those of the core fundamentals, PR #149, also PROPOSED.

**The class targets are met only if the Mage's spell damage on gear is halved** (+65% at level 60 in #149; its own risk 4 proposes the cut for spec 0005). The trees are tuned for that case. Without it the Mage is 19% ahead on level 60 bosses.

## The nine trees side by side

For the build that leads with the tree, level 60, average gear. 100 is the mean of the three classes. Boss and pack: with spell damage halved, in brackets with #149's gear as written. "Skill budget" is the full rotation ÷ #149's plain basic attack; its goal is 2.4.

| Class | Tree (build) | Role | Boss | Pack | Skill budget | Hits survived | Control | Range | Mobility | Weakness |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Warrior | Bulwark (Gatekeeper) | Holds the front, answers blows | 85 (80) | 84 (80) | 2.16 | 40 | Stagger, pull | 2.5 m | Shield Rush 7 m, Leap | Hits from behind, slow on wide packs |
| Warrior | Ravager (Reaper) | Clears packs | 93 (88) | 123 (116) | 2.38 | 20 | Knock-through only | 2.5 m | Headlong 8 m, Leap | No block, long commitments |
| Warrior | Warcry (Muster) | Burst windows | 96 (90) | 111 (105) | 2.44 | 21 | Stagger, cower, flee, weaker enemies | 2.5 m, shouts 4 to 6 m | Charge 8 m, Leap | Flat between shouts |
| Ranger | Hunter (Lane Warden) | Long-range single target | 106 (100) | 99 (93) | 2.88 | 16 | Root, slow | 12 to 14 m | Dash, shoots on the run | Packs before level 30, being surrounded |
| Ranger | Rogue (In and Out) | Takes one enemy apart | 96 (90) | 87 (82) | 2.59 | 17 | None but hiding | 1.3 m | Step 6 m and back, Dash | Armour, packs |
| Ranger | Saboteur (Powder and Wire) | Prepares ground | 103 (97) | 88 (83) | 2.79 | 16 | Root, slow, gather, push | 10 m | Dash | Bosses at level 30, drops without warning |
| Mage | Fire (Long Burn) | Lasting ground damage | 108 (119) | 107 (117) | 2.74 | 17 | None | 9 to 12 m | Blink | One Fire-resistant enemy |
| Mage | Frost (Icebreaker) | Control and protection | 109 (121) | 84 (94) | 2.79 | 15 | Slow, Freeze | 12 m, Hoar Ring 5 m | Blink | Lowest Mage pack damage |
| Mage | Storm (Stormglass) | Chains and reactions | 104 (116) | 120 (133) | 2.67 | 18 | Short Stun | 9 to 12 m | Blink | Constant pressure on the Barrier |

## The skill budget against #149

**What is measured.** Damage per second of the full rotation on one target, divided by that of a plain basic attack with the class's two-handed weapon. Level, gear quality and attributes are the same in both. Passives, buffs, capstones, Momentum and Steady Aim count only in the rotation, because #149's basic attack has none of them. This is the number its mob life rests on.

| Level | 1 | 15 | 30 | 45 | 60 | 100 (parked) |
| --- | --- | --- | --- | --- | --- | --- |
| Warrior | 1.54 | 1.83 | 2.40 | 2.31 | 2.36 | 2.25 |
| Ranger | 1.22 | 2.07 | 2.55 | 2.57 | 2.71 | 2.54 |
| Mage | 1.24 | 1.85 | 2.38 | 2.49 | 2.74 | 2.87 |
| **Mean** | **1.34** | **1.92** | **2.44** | **2.46** | **2.61** | **2.55** |
| #149 | 1.25 | 1.55 | 1.85 | 2.15 | 2.40 | 3.20 |
| Difference | +7% | +24% | +32% | +14% | +9% | −20% |
| **#149 should use** | **1.3** | **1.9** | **2.45** | **2.5** | **2.6** | **2.6** |

**Levels 1, 45 and 60 fit on average. Levels 15 and 30 do not, and we keep our numbers.** #149 draws a nearly straight line. A real hero climbs in a curve: one skill at level 1, four by level 10, five with a capstone at 30. After that the bar is full, and points add variety more than damage.

No shared lever bends that curve. The 25% SP per second of cooldown, rank growth and the tree caps move every level at once. Cutting enough to reach 1.85 at level 30 would drop level 60 to about 2.0. It would also hurt the feel: against the same hero's own basics, passives and Momentum included, a level 30 Warrior's rotation is worth 1.87. Cut by a quarter, it would be about 1.4 for pressing five keys. New skills should feel strong when they arrive, so the mobs should follow the hero.

**What makes the kill times fit:**

1. The `skill` row above, so that #149's quick formula describes the hero we have.
2. Mob life +5% a level up to 30, then +2% up to 60, instead of +3.5% throughout. Life at level 60 is the same.
3. Spell damage on Mage gear halved.

With 2 and 3, all twelve builds are inside #149's bands in all four acts, for mobs and bosses, except one act 1 mob: Muster at 2.3 s against 2.4. The means are 2.6 to 2.7 s a mob and 72 to 74 s a boss. #149's own `simulate.gd` still has to be run. With 3 alone, acts 1 to 3 stay a little quick.

## What the numbers say

- **With the gear change, the classes are level at 10, 30 and 60:** bosses 91 to 108, packs 88 to 115. The tightest are the Mage at level 10 (91 on a boss) and the Warrior at level 10 (115 on a pack, right on the limit).
- **The Mage is ahead because of gear, not trees.** #149 gives only the Mage extra damage from gear: +28% at level 15, +65% at 60, +140% at 100. Tuning the trees down to the full bonus would sink him at level 10, where he is already the lowest on bosses.
- **#149's boss is hard on weapons.** It takes 85% Physical and everything else in full, so Warriors lose 13 to 15% and Mages 2 to 5%. The index above leaves this out. On such a boss the Mage gains another 7 points.
- **Early packs belong to the Warrior.** The Sparth's basic attack hits everything in its arc (spec 0002, decided) while an arrow stops at the first body. Cleave and Reaper's Spin are priced under budget for it, the Ranger's pack skills over it.
- **Great gear no longer deletes a pack in one press.** With #149's steeper mob life, a level 60 pack takes 2 to 5 s in great gear and 3 to 7 s in average gear (act 4). Single mobs in great gear die in 1 to 2 s.
- **Every build hits groups by act 4.** At level 45 the slowest presses a skill that hits two or more every 3.4 s. At level 60 it is Shield and Drum, every 4.6 s, and it leans on Hold the Line.
- **The core skill is still the best boss button** for builds that leave it off the bar: +5 to +21% on a boss, −5 to +14% on a pack. That is fine for a swap before a boss, but Muster gains on both by dropping Gallowglass Charge, so that bar pays for its mobility. In place of Battle Shout the core changes −6 to +5% on a boss and loses 5 to 15% on a pack.
- **Special enemies.** Armoured ones take 30 to 33% off a Warrior and 23 to 39% off a Ranger, Resistant ones 15 to 27% off a Mage. The Mage has the easiest special enemies.

## Targets missed

1. **Without the gear change:** Mage 119 on level 60 bosses (limit 110) and 117 on packs (115), Ranger 84 on level 30 packs (85).
2. **Skill budget at levels 15 and 30**, for the Warrior at level 1 (Momentum starts at once), for Ranger and Mage at 45 (2.57 and 2.49, limit 2.47), and for most at 100: see above.
3. **Kill times in #149's bands as written:** normal mobs too quick in acts 1 to 3 (means 2.3, 2.1 and 2.2 s), bosses under 60 s for most Mage builds from act 2 (47 to 59 s) and two Ranger builds (58 s). The changes above are the fix.
4. **Level 1 kill times:** 2.4 s with the Sparth and 4.2 s with wand + focus, against 2.5 to 4 s.
5. **Level 10 packs:** Muster 3.5 s against 5 s. Walking up to the pack is left out.
6. **Hits survived with off-hand and tree:** 43 against 15 in average gear, a factor of 2.9, and more than before the review, because Bulwark's skills now each block one hit for certain. Two-handed kits alone are within 1.21. The targe is the root: its Armor grows with the kit and Block comes on top. Range, Blink and Freeze are not in the figure.
7. **Single trees, not covered by a target:** Reaper's 123 and Stormglass's 120 on packs, against 84 for Bulwark and Icebreaker. Stormglass is at 133 if the gear stays as it is. Hunter's level 10 pack is 76. Saboteur passes at level 30 by one point (86%).
8. **Level 100** misses the class targets even with the gear change (Mage 122). #149 parks levels 61 to 100, and so do we.

## The report

<!-- report:start -->
### Class index by level

100 = mean of the three classes, average gear. First #149's gear as written, then in bold with its Mage spell damage halved, the case these trees are tuned for.

| Class | Fight | Level 10 | Level 30 | Level 60 | Level 100 |
| --- | --- | --- | --- | --- | --- |
| Warrior | boss | 100 / **103** | 97 / **102** | 87 / **92** | 78 / **86** |
| Ranger | boss | 104 / **106** | 96 / **101** | 94 / **100** | 83 / **92** |
| Mage | boss | 96 / **91** | 106 / **97** | 119 / **108** | 138 / **122** |
| Warrior | pack | 112 / **115** | 104 / **109** | 97 / **103** | 89 / **98** |
| Ranger | pack | 93 / **95** | 84 / **88** | 86 / **91** | 72 / **79** |
| Mage | pack | 95 / **91** | 112 / **102** | 117 / **106** | 138 / **122** |

### Targets

| Target | Result | Worst case | With Mage spell damage on gear halved |
| --- | --- | --- | --- |
| Boss damage per second, level 10: classes within ±10% | met | mage 96 | mage 91 |
| Boss damage per second, level 30: classes within ±10% | met | mage 106 | mage 97 |
| Boss damage per second, level 60: classes within ±10% | **missed** | mage 119 | mage 108 |
| Boss damage per second, level 100: classes within ±10% | **missed** | mage 138 | mage 122, **missed** |
| Pack damage per second, level 10: classes within ±15% | met | warrior 112 | warrior 115 |
| Pack damage per second, level 30: classes within ±15% | **missed** | ranger 84 | ranger 88 |
| Pack damage per second, level 60: classes within ±15% | **missed** | mage 117 | ranger 91 |
| Pack damage per second, level 100: classes within ±15% | **missed** | mage 138 | mage 122, **missed** |
| Weakest tree on its better test, level 10: at least 85% of the strongest | met | Bulwark 91% |  |
| Weakest tree on its better test, level 30: at least 85% of the strongest | met | Saboteur 86% |  |
| Weakest tree on its better test, level 60: at least 85% of the strongest | met | Bulwark 88% |  |
| Weakest tree on its better test, level 100: at least 85% of the strongest | met | Rogue 91% |  |
| Split build against one tree, level 60: within 15% | met | Shield and Drum, boss +7% |  |
| Rotation ÷ basic attack, level 1: 1.25 ±15% (#149) | **missed** | mean 1.34; warrior 1.54 |  |
| Rotation ÷ basic attack, level 15: 1.55 ±15% (#149) | **missed** | mean 1.92; ranger 2.07 |  |
| Rotation ÷ basic attack, level 30: 1.85 ±15% (#149) | **missed** | mean 2.44; ranger 2.55 |  |
| Rotation ÷ basic attack, level 45: 2.15 ±15% (#149) | **missed** | mean 2.46; ranger 2.57 |  |
| Rotation ÷ basic attack, level 60: 2.4 ±15% (#149) | met | mean 2.61; mage 2.74 |  |
| Rotation ÷ basic attack, level 100: 3.2 ±15% (#149) | **missed** | mean 2.55; warrior 2.25 |  |
| Level 1 mob, core and basics: 2.5 to 4 s | **missed** | 2.4 to 4.2 s |  |
| Act 1 normal mob: 2.4 to 3.5 s (#149) | **missed** | 2.2 to 2.5 s, 5 of 12 builds inside | 2.2 to 2.7 s, 5 of 12 builds inside, **missed** |
| Act 1 boss: 60 to 120 s (#149) | met | 63 to 67 s, 12 of 12 builds inside | 63 to 70 s, 12 of 12 builds inside |
| Act 2 normal mob: 2.4 to 3.5 s (#149) | **missed** | 1.8 to 2.4 s, 1 of 12 builds inside | 2.0 to 2.6 s, 2 of 12 builds inside, **missed** |
| Act 2 boss: 60 to 120 s (#149) | **missed** | 47 to 68 s, 5 of 12 builds inside | 54 to 68 s, 6 of 12 builds inside, **missed** |
| Act 3 normal mob: 2.2 to 3.2 s (#149) | **missed** | 2.0 to 2.6 s, 7 of 12 builds inside | 2.1 to 2.6 s, 11 of 12 builds inside, **missed** |
| Act 3 boss: 60 to 120 s (#149) | **missed** | 51 to 72 s, 8 of 12 builds inside | 59 to 72 s, 10 of 12 builds inside, **missed** |
| Act 4 normal mob: 2 to 3 s (#149) | **missed** | 1.9 to 2.9 s, 11 of 12 builds inside | 2.2 to 2.9 s, 12 of 12 builds inside |
| Act 4 boss: 60 to 150 s (#149) | **missed** | 51 to 83 s, 8 of 12 builds inside | 59 to 83 s, 11 of 12 builds inside, **missed** |
| Pack of 5, level 10: 5 to 15 s | **missed** | Muster 3.5 s, flint_and_steel 7.0 s |  |
| Group skill at least every 6 s, levels 30 to 60 | met | all builds |  |
| Hits survived, two-handed, average gear: within 1.4 times (#149) | met | 1.21 |  |
| The same with off-hand, tree and bar, average gear | **missed** | Shield and Drum 43, icebreaker 15: 2.94 |  |
| Hits survived, two-handed, great gear: within 1.6 times (#149) | met | 1.53 |  |
| The same with off-hand, tree and bar, great gear | **missed** | Shield and Drum 104, icebreaker 27: 3.84 |  |

### Boss damage per second, 100 = mean of the three classes

One target that takes every damage type in full, 120 s, average gear.

| Build | Tree | Level 10 | Level 30 | Level 60 | Level 100 | 60, great gear | 60, spell damage halved |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | mean | **100** | **97** | **87** | **78** | **87** | **92** |
| **Ranger** | mean | **104** | **96** | **94** | **83** | **95** | **100** |
| **Mage** | mean | **96** | **106** | **119** | **138** | **118** | **108** |
| Gatekeeper | Bulwark | 95 | 92 | 80 | 78 | 80 | 85 |
| Reaper | Ravager | 102 | 98 | 88 | 74 | 88 | 93 |
| Muster | Warcry | 104 | 102 | 90 | 84 | 90 | 96 |
| Shield and Drum | Bulwark + Warcry |  |  | 91 |  | 91 | 97 |
| lane_warden | Hunter | 103 | 110 | 100 | 91 | 101 | 106 |
| in_and_out | Rogue | 112 | 99 | 90 | 80 | 90 | 96 |
| powder_and_wire | Saboteur | 97 | 87 | 97 | 87 | 97 | 103 |
| bog_thief | Rogue + Saboteur | 104 | 90 | 90 | 75 | 90 | 96 |
| long_burn | Fire | 95 | 109 | 119 | 135 | 118 | 108 |
| icebreaker | Frost | 95 | 106 | 121 | 152 | 120 | 109 |
| stormglass | Storm | 96 | 103 | 116 | 131 | 115 | 104 |
| flint_and_steel | Fire + Storm | 98 | 108 | 120 | 135 | 119 | 109 |

### Pack damage per second, 100 = mean of the three classes

Five enemies that never die, 120 s, average gear.

| Build | Tree | Level 10 | Level 30 | Level 60 | Level 100 | 60, great gear | 60, spell damage halved |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | mean | **112** | **104** | **97** | **89** | **97** | **103** |
| **Ranger** | mean | **93** | **84** | **86** | **72** | **87** | **91** |
| **Mage** | mean | **95** | **112** | **117** | **138** | **117** | **106** |
| Gatekeeper | Bulwark | 90 | 89 | 80 | 79 | 79 | 84 |
| Reaper | Ravager | 131 | 113 | 116 | 91 | 116 | 123 |
| Muster | Warcry | 115 | 109 | 105 | 98 | 105 | 111 |
| Shield and Drum | Bulwark + Warcry |  |  | 87 |  | 87 | 93 |
| lane_warden | Hunter | 74 | 91 | 93 | 76 | 94 | 99 |
| in_and_out | Rogue | 97 | 79 | 82 | 70 | 82 | 87 |
| powder_and_wire | Saboteur | 93 | 78 | 83 | 71 | 84 | 88 |
| bog_thief | Rogue + Saboteur | 106 | 89 | 86 | 72 | 87 | 92 |
| long_burn | Fire | 97 | 118 | 117 | 142 | 117 | 107 |
| icebreaker | Frost | 85 | 94 | 94 | 145 | 93 | 84 |
| stormglass | Storm | 108 | 117 | 133 | 138 | 133 | 120 |
| flint_and_steel | Fire + Storm | 91 | 121 | 124 | 129 | 124 | 113 |

### Two half trees against one tree, level 60

| Split build | Fight | Split | Mean of the two builds that lead with its trees | Difference |
| --- | --- | --- | --- | --- |
| Shield and Drum | boss | 91 | 85 | +7% |
| bog_thief | boss | 90 | 93 | -4% |
| flint_and_steel | boss | 120 | 117 | +2% |
| Shield and Drum | pack | 87 | 92 | -5% |
| bog_thief | pack | 86 | 83 | +5% |
| flint_and_steel | pack | 124 | 125 | -1% |

### Rotation against basic attacks, one target

First number: full rotation ÷ #149's basic attack (the class's two-handed weapon, same level, gear and attributes, no tree, no Momentum or Steady Aim). Everything a class adds is in the upper half. Second number: the same rotation ÷ basics of the same hero with an empty bar, passives, Momentum and Steady Aim in both halves. Levels 15 and 45 use builds made from the written ones.

| Build | Level 1 | Level 15 | Level 30 | Level 45 | Level 60 | Level 100 |
| --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | **1.54** / 1.24 | **1.83** / 1.51 | **2.40** / 1.87 | **2.31** / 1.82 | **2.36** / 1.84 | **2.25** / 1.79 |
| **Ranger** | **1.22** / 1.33 | **2.07** / 2.27 | **2.55** / 2.66 | **2.57** / 2.64 | **2.71** / 2.66 | **2.54** / 2.42 |
| **Mage** | **1.24** / 1.30 | **1.85** / 1.89 | **2.38** / 2.37 | **2.49** / 2.39 | **2.74** / 2.38 | **2.87** / 2.32 |
| All three classes | **1.34** | **1.92** | **2.44** | **2.46** | **2.61** | **2.55** |
| #149 `skill` | 1.25 | 1.55 | 1.85 | 2.15 | 2.40 | 3.20 |
| Difference | +7% | +24% | +32% | +14% | +9% | -20% |
| Gatekeeper | 1.45 / 1.26 | 1.76 / 1.51 | 2.30 / 1.85 | 2.16 / 1.77 | 2.16 / 1.78 | 2.23 / 1.86 |
| Reaper | 1.63 / 1.22 | 1.90 / 1.47 | 2.44 / 1.79 | 2.33 / 1.70 | 2.38 / 1.75 | 2.12 / 1.64 |
| Muster | 1.63 / 1.22 | 1.90 / 1.47 | 2.56 / 1.99 | 2.29 / 1.80 | 2.44 / 1.79 | 2.41 / 1.87 |
| Shield and Drum | 1.45 / 1.26 | 1.76 / 1.57 | 2.31 / 1.86 | 2.45 / 2.00 | 2.47 / 2.04 |  |
| lane_warden | 1.39 / 1.26 | 2.07 / 1.71 | 2.91 / 2.14 | 2.79 / 2.05 | 2.88 / 2.09 | 2.77 / 2.01 |
| in_and_out | 1.06 / 1.41 | 2.28 / 2.90 | 2.62 / 3.28 | 2.49 / 3.13 | 2.59 / 3.26 | 2.45 / 2.98 |
| powder_and_wire | 1.39 / 1.26 | 1.84 / 1.65 | 2.29 / 2.05 | 2.38 / 2.09 | 2.79 / 2.02 | 2.64 / 1.91 |
| bog_thief | 1.06 / 1.41 | 2.10 / 2.80 | 2.38 / 3.17 | 2.62 / 3.29 | 2.59 / 3.26 | 2.29 / 2.78 |
| long_burn | 1.30 / 1.30 | 1.81 / 1.81 | 2.43 / 2.43 | 2.52 / 2.40 | 2.74 / 2.11 | 2.80 / 2.16 |
| icebreaker | 1.30 / 1.30 | 1.80 / 1.58 | 2.37 / 2.08 | 2.45 / 2.07 | 2.79 / 2.15 | 3.16 / 2.43 |
| stormglass | 1.19 / 1.31 | 1.89 / 2.06 | 2.30 / 2.38 | 2.50 / 2.42 | 2.67 / 2.59 | 2.71 / 2.31 |
| flint_and_steel | 1.19 / 1.31 | 1.90 / 2.10 | 2.41 / 2.58 | 2.49 / 2.65 | 2.76 / 2.68 | 2.80 / 2.38 |

### Level 1, starting weapon, seconds to kill

Average damage, so a kill can take part of a hit.

| Weapon | Core skill | One mob, core and basics | One mob, basics alone | Pack of 5 |
| --- | --- | --- | --- | --- |
| sparth | sundering_strike | 2.4 | 3.6 | 7.2 |
| axe_targe | sundering_strike | 2.6 | 3.6 | 8.5 |
| bow | blast_shot | 2.9 | 3.9 | 12.1 |
| skeans | blast_shot | 3.6 | 5.4 | 12.0 |
| staff | fireball | 3.7 | 4.8 | 10.6 |
| wand_focus | fireball | 4.2 | 5.4 | 13.7 |

### Seconds to kill, #149's mob life: normal mob in a running rotation / normal mob fresh / pack of 5 fresh / boss

Running: life ÷ damage per second, the way #149's quick column counts. Fresh: every skill ready, standing next to a tight pack, capstones saved. The boss takes 85% Physical damage. Our slope: +5% life a level up to 30, then +2% up to 60, instead of +3.5% throughout; both end at the same life at level 60.

| Build | Act 1, level 8 | Act 2, level 23 | Act 3, level 38 | Act 4, level 53 | 60, great gear: mob / pack / boss |
| --- | --- | --- | --- | --- | --- |
| Gatekeeper | 2.3 / 1.9 / 8.1 / 67 | 2.3 / 0.9 / 6.1 / 68 | 2.4 / 3.8 / 6.5 / 72 | 2.9 / 3.3 / 6.8 / 83 | 0.7 / 4.5 / 56 |
| Reaper | 2.2 / 2.3 / 5.1 / 65 | 2.2 / 2.7 / 3.4 / 64 | 2.3 / 2.6 / 4.9 / 66 | 2.7 / 2.8 / 4.2 / 77 | 1.3 / 2.7 / 52 |
| Muster | 2.2 / 1.0 / 3.6 / 64 | 2.2 / 1.0 / 3.5 / 64 | 2.1 / 0.9 / 4.7 / 63 | 2.8 / 2.2 / 5.7 / 79 | 0.9 / 2.2 / 50 |
| Shield and Drum | 2.2 / 1.0 / 8.7 / 65 | 2.3 / 0.9 / 6.3 / 68 | 2.3 / 1.5 / 5.8 / 68 | 2.5 / 1.4 / 5.6 / 74 | 0.7 / 4.5 / 52 |
| lane_warden | 2.2 / 1.5 / 6.6 / 66 | 2.0 / 1.4 / 5.9 / 58 | 2.2 / 3.0 / 3.5 / 62 | 2.4 / 2.3 / 3.2 / 66 | 2.3 / 2.3 / 44 |
| in_and_out | 2.2 / 1.0 / 5.2 / 65 | 2.0 / 1.3 / 6.1 / 58 | 2.4 / 2.4 / 5.6 / 67 | 2.7 / 2.6 / 5.1 / 73 | 1.7 / 4.2 / 47 |
| powder_and_wire | 2.4 / 2.4 / 4.6 / 67 | 2.4 / 2.3 / 5.9 / 68 | 2.6 / 2.3 / 6.5 / 71 | 2.5 / 2.3 / 6.8 / 70 | 2.3 / 3.6 / 45 |
| bog_thief | 2.2 / 2.5 / 5.1 / 63 | 2.1 / 2.4 / 5.3 / 60 | 2.3 / 2.7 / 5.2 / 63 | 2.6 / 2.6 / 5.4 / 72 | 2.1 / 4.7 / 47 |
| long_burn | 2.5 / 2.9 / 6.3 / 66 | 2.3 / 2.0 / 6.0 / 59 | 2.0 / 2.6 / 5.8 / 53 | 1.9 / 2.5 / 5.6 / 51 | 1.8 / 4.3 / 33 |
| icebreaker | 2.5 / 1.9 / 7.1 / 66 | 1.8 / 1.8 / 6.0 / 47 | 2.1 / 1.8 / 5.8 / 54 | 2.1 / 1.7 / 6.9 / 56 | 1.4 / 4.2 / 33 |
| stormglass | 2.5 / 1.9 / 4.6 / 65 | 2.0 / 1.5 / 4.0 / 50 | 2.1 / 1.8 / 4.7 / 55 | 2.1 / 2.2 / 4.5 / 54 | 1.2 / 2.0 / 34 |
| flint_and_steel | 2.4 / 1.8 / 5.7 / 63 | 1.9 / 2.3 / 5.0 / 51 | 2.0 / 2.2 / 4.8 / 51 | 2.1 / 1.8 / 5.1 / 55 | 1.6 / 3.9 / 34 |
| **Mean** | **2.3 / 1.8 / 5.9 / 65** | **2.1 / 1.7 / 5.3 / 60** | **2.2 / 2.3 / 5.3 / 62** | **2.4 / 2.3 / 5.4 / 68** |  |
| #149 band | 2.4 to 3.5 / / / 60 to 120 | 2.4 to 3.5 / / / 60 to 120 | 2.2 to 3.2 / / / 60 to 120 | 2 to 3 / / / 60 to 150 |  |
| Mean with spell damage halved | 2.4 / / / 66; inside: 5 and 12 of 12 | 2.2 / / / 62; inside: 2 and 6 of 12 | 2.3 / / / 65; inside: 11 and 10 of 12 | 2.6 / / / 71; inside: 12 and 11 of 12 |  |
| Mean with our mob life slope | 2.5 / / / 71; inside: 11 and 12 of 12 | 2.5 / / / 71; inside: 9 and 10 of 12 | 2.5 / / / 71; inside: 12 and 11 of 12 | 2.5 / / / 70; inside: 12 and 8 of 12 |  |
| Mean with both | 2.6 / / / 72; inside: 11 and 12 of 12 | 2.6 / / / 73; inside: 12 and 12 of 12 | 2.7 / / / 74; inside: 12 and 12 of 12 | 2.6 / / / 73; inside: 12 and 12 of 12 |  |

### Group attacks: seconds between skills that hit two or more

Pack of five, 120 s, with the skill pressed most. #149 asks every build for a group attack by act 4; the line drawn here is one at least every 6 s.

| Build | Level 30 | Level 45 (act 4 starts) | Level 60 |
| --- | --- | --- | --- |
| Gatekeeper | 1.9 s, sundering_strike | 2.6 s, shield_rush | 2.5 s, shield_rush |
| Reaper | 1.6 s, sundering_strike | 2.0 s, cleave | 1.9 s, cleave |
| Muster | 3.2 s, sundering_strike | 3.4 s, cleave | 3.4 s, cleave |
| Shield and Drum | 2.4 s, sundering_strike | 2.4 s, sundering_strike | 4.6 s, hold_the_line |
| lane_warden | 1.9 s, blast_shot | 2.3 s, piercing_shot | 2.3 s, piercing_shot |
| in_and_out | 1.2 s, twin_cut | 1.4 s, twin_cut | 1.3 s, twin_cut |
| powder_and_wire | 2.1 s, blast_shot | 2.2 s, piercing_shot | 2.2 s, piercing_shot |
| bog_thief | 1.1 s, twin_cut | 1.2 s, twin_cut | 1.1 s, twin_cut |
| long_burn | 3.0 s, fireball | 2.9 s, fireball | 2.8 s, fireball |
| icebreaker | 2.9 s, fireball | 2.9 s, fireball | 2.7 s, fireball |
| stormglass | 1.3 s, spark_lash | 1.2 s, spark_lash | 1.2 s, spark_lash |
| flint_and_steel | 1.4 s, spark_lash | 1.5 s, spark_lash | 1.4 s, spark_lash |

### What a normal mob's life is worth in skill damage

Life ÷ (Skill Power × the average hero's attribute and spell damage bonus), before crit. Compare it with the % SP in a card or combo.

| Weapon | SP, level 1 | Level 1 | Level 10 | Level 20 | Level 30 | Level 45 | Level 60 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| sparth | 18.0 | 444% | 494% | 574% | 702% | 836% | 1044% |
| axe_targe | 17.1 | 469% | 521% | 606% | 742% | 883% | 1102% |
| bow | 15.6 | 513% | 570% | 662% | 810% | 965% | 1204% |
| skeans | 14.4 | 556% | 617% | 718% | 878% | 1045% | 1305% |
| staff | 13.2 | 606% | 579% | 608% | 696% | 806% | 983% |
| wand_focus | 10.3 | 777% | 743% | 780% | 893% | 1034% | 1261% |

### Physical chaser hits survived, level 60

| Build | Weapon | Average gear | With its tree and bar | Great gear | With its tree and bar | Life healed in 20 s |
| --- | --- | --- | --- | --- | --- | --- |
| Gatekeeper | axe_targe | 23 | 40 | 55 | 97 | 16% |
| Reaper | sparth | 16 | 20 | 35 | 45 | 20% |
| Muster | sparth | 16 | 21 | 35 | 47 | 9% |
| Shield and Drum | axe_targe | 23 | 43 | 55 | 104 | 16% |
| lane_warden | bow | 15 | 16 | 31 | 35 | 0% |
| in_and_out | skeans | 15 | 17 | 31 | 40 | 0% |
| powder_and_wire | bow | 15 | 16 | 31 | 35 | 0% |
| bog_thief | skeans | 15 | 17 | 31 | 40 | 0% |
| long_burn | staff | 13 | 17 | 23 | 27 | 36% |
| icebreaker | staff | 13 | 15 | 23 | 27 | 0% |
| stormglass | wand_focus | 14 | 18 | 25 | 29 | 36% |
| flint_and_steel | wand_focus | 14 | 18 | 25 | 29 | 36% |

### Damage left against special enemies, level 60, one target

Warded: 30% more to chew through. No rotation leaves the 4 s gap that refills the barrier, so it is the same for all while in reach.

| Build | #149 boss (85% Physical taken) | Armoured | Nimble | Resistant to the build's main element | Warded |
| --- | --- | --- | --- | --- | --- |
| Gatekeeper | 85% | 67% | 88% | 100% | 77% |
| Reaper | 87% | 70% | 90% | 100% | 77% |
| Muster | 85% | 67% | 88% | 100% | 77% |
| Shield and Drum | 85% | 70% | 87% | 100% | 77% |
| lane_warden | 87% | 67% | 88% | 93% | 77% |
| in_and_out | 89% | 61% | 85% | 95% | 77% |
| powder_and_wire | 90% | 77% | 87% | 93% | 77% |
| bog_thief | 90% | 64% | 87% | 95% | 77% |
| long_burn | 95% | 86% | 90% | 73% | 77% |
| icebreaker | 96% | 88% | 94% | 83% | 77% |
| stormglass | 97% | 91% | 91% | 85% | 77% |
| flint_and_steel | 98% | 92% | 88% | 78% | 77% |

### Basic attacks, item level 1

| Weapon | Damage | Skill Power | Basic damage a second, one target | The same in SP a second |
| --- | --- | --- | --- | --- |
| sparth | 18 | 18.0 | 21.2 | 118% |
| axe_targe | 11 | 17.1 | 18.3 | 108% |
| bow | 13 | 15.6 | 20.0 | 128% |
| skeans | 6 | 14.4 | 15.0 | 104% |
| staff | 12 | 13.2 | 17.1 | 130% |
| wand_focus | 7 | 10.3 | 15.6 | 151% |

### Level 60 bars without the core skill: what putting it back does

| Build | Slot that gains most on a boss | Boss / pack | In place of Battle Shout, boss / pack |
| --- | --- | --- | --- |
| Gatekeeper | hold_the_line | +21% / +5% | +3% / -5% |
| Reaper | headlong | +18% / +6% | +5% / -8% |
| Muster | gallowglass_charge | +17% / +14% | -2% / -15% |
| Shield and Drum | hold_the_line | +20% / +6% | -6% / -9% |
| lane_warden | beacon_arrow | +6% / +1% |  |
| in_and_out | knife_in_the_dark | +5% / -0% |  |
| powder_and_wire | wreckers_gambit | +10% / +4% |  |
| bog_thief | caltrops | +5% / -5% |  |

### What the results rest on: change in class index, level 60

Largest first.

| Assumption changed | Boss: Warrior / Ranger / Mage | Pack: Warrior / Ranger / Mage |
| --- | --- | --- |
| Basics hit one enemy only | +0 / +0 / +0 | -11 / +6 / +5 |
| Mage spell damage on gear halved | +5 / +6 / -11 | +6 / +5 / -11 |
| Warriors attack 85% of the time, others all | -10 / +4 / +5 | -10 / +4 / +6 |
| No Momentum | -10 / +4 / +6 | -10 / +4 / +6 |
| Every enemy takes 85% Physical, as #149's boss | -5 / -2 / +7 | -7 / -1 / +7 |
| No Steady Aim | +2 / -5 / +3 | +2 / -3 / +2 |
| Light weapons' skill time paid at their real basic damage | +1 / -5 / +4 | -0 / -4 / +4 |
| Steady Aim always full | -1 / +2 / -1 | -1 / +2 / -1 |
| Mage bursts (Shatter, Overload, Whin Fire) hit one enemy | +0 / +0 / +0 | +1 / +1 / -2 |
| Skill recovery cancelled into the next skill | +1 / -2 / +1 | +1 / -2 / +1 |
| Great gear | -0 / +1 / -1 | -0 / +0 / -0 |
<!-- report:end -->
## What the review changed

| Class | Weakness found | Fix |
| --- | --- | --- |
| Warrior | Bulwark's damage passives waited for a lucky block | Shield Rush, Shield Bash and Iron Oath each make one block certain |
| Warrior | Blood Up was a flat bonus nobody had to think about | One skill within 3 s of the fifth Momentum stack, once every 8 s |
| Warrior | The Song summoned three followers and played itself; too close to another game | One cut a second, only as an answer to your own hits |
| Warrior | A Sparth hero found a single useful talent in Bulwark | Rooted Oak works with either weapon and counts hits taken |
| Ranger | Beacon Arrow's sure crits made Steady Aim worthless in the bow's best moment | +25 points of crit, and crit damage that grows with Steady Aim |
| Ranger | Basic attacks set off traps by accident | Each trap answers only to its own key, or to an aimed Blast Shot |
| Ranger | Caltrops was a round patch known from another game | A strip across the line of aim, or along it from rank 3 |
| Ranger | Saboteur had no pack kill early and its heal came last | Blackpowder Keg at tier 1, Field Dressing at tier 2 |
| Mage | Frost Nova's name and ring were another game's | Hoar Ring runs out, comes back and Freezes 0.4 s later |
| Mage | Black Ice made Lightning end your own Freeze | The ice Shatters when the Freeze runs out |
| Mage | Restless Glass asked players to count basic attacks | A lit charge that waits for a burning or Frozen enemy |
| Mage | Storm Mantle and Whole Glass did little without Cloth | A temporary Barrier of 15% of life |
| Mage | Answering Thunder gave back more than the cooldown cap allows | 0.6 → 0.3 s at rank 3, and refunds now count towards the cap |

## What was changed

Class index, original draft → now with spell damage halved (in brackets: gear as written). The draft was measured on older gear assumptions, so it is not like for like.

| Level | Boss: Warrior | Ranger | Mage | Pack: Warrior | Ranger | Mage |
| --- | --- | --- | --- | --- | --- | --- |
| 10 | 114 → 103 (100) | 95 → 106 (104) | 91 → 91 (96) | 131 → 115 (112) | 76 → 95 (93) | 93 → 91 (95) |
| 30 | 117 → 102 (97) | 93 → 101 (96) | 90 → 97 (106) | 122 → 109 (104) | 79 → 88 (84) | 99 → 102 (112) |
| 60 | 100 → 92 (87) | 94 → 100 (94) | 106 → 108 (119) | 117 → 103 (97) | 80 → 91 (86) | 104 → 106 (117) |
| 100 | 96 → 86 (78) | 90 → 92 (83) | 114 → 122 (138) | 115 → 98 (89) | 75 → 79 (72) | 110 → 122 (138) |

| Number | Original → now | Why |
| --- | --- | --- |
| Skill Power factor, staff / wand + focus | 1.00 / 1.60 → 1.10 / 1.47 | Early levels against #149's spell damage on gear |
| Skill Power factor, bow / skeans | 1.00 / 2.00 → 1.20 / 2.40 | Ranger behind on packs |
| Skill Power factor, hand axe + targe | 1.45 → 1.55 | Bulwark under 85% of Ravager |
| Every skill point | Nothing → +0.5 main attribute, +0.33 Stamina, +0.5% own defence | #149 needs it by level 60, and no passive has to be a plain stat |
| Core skills, rank 5 | 1.5 → 1.3 times rank 1 | Free ranks outgrew paid ones |
| Sundering Strike rank 5 | 384 → 333% | Same |
| Cleave | 165 → 248 becomes 145 → 218% | Warrior packs at level 10; the Sparth's basic already hits the arc |
| Reaper's Spin | 6 × 66 → 6 × 99 becomes 6 × 50 → 6 × 75% | Its Momentum stacks were not priced; then as Cleave |
| Battle Shout | 205 → 308 becomes 190 → 285% | Muster on level 10 packs |
| Shield Bash | 165 → 248 becomes 172 → 258% | Bulwark on bosses |
| Blood Up | +15% at five Momentum → +36% on one skill every 8 s | A decision instead of a flat bonus |
| Song of the Fallen Legion | 30 blows of 40% → 10 cuts of 120%, one for each second with a hit | The review; same total |
| Blast Shot | 230 → 345 becomes 265 → 345% | 18% under budget at rank 1 |
| Piercing Shot | 205 → 308 becomes 230 → 345% | Ranger packs |
| Rain of Shafts | 250 → 375 becomes 270 → 405% | Ranger packs |
| Blackpowder Keg | 265 → 398 becomes 285 → 428% | Ranger packs |
| Caltrops, standing still | 110 → 165 becomes 118 → 177%, one 6 s Bleed per strip | Saboteur packs at level 30; the old wording allowed twice the damage |
| Cutthroat Step | 135 → 203 becomes 150 → 225% | Rogue packs |
| Twin Cut | One target → the last cut in an arc for up to 3, and 45% of the total instead of 35% | Rogue packs; damage on one target is the same |
| Pinning Shot | 190 → 285 becomes 170 → 255% | Hunter's lead on bosses |
| Beacon Arrow | Every hit crits → +25 points of crit, up to +45% crit damage | The review |
| Snare Trap, damage taken | 10 → 20 becomes 14 → 28% | The trap was worth less than the core skill |
| Envenom | 480 → 720% over 14 s becomes 498 → 747% over 15 s | #149's Wither: 5 s a stack, each with its own time |
| Fireball | 245 + 40 → 365 + 60 becomes 262 + 40 → 341 + 52% | More at level 1 to 10, where the Mage is behind; free ranks grow less |
| Hoar Ring (was Frost Nova), rank 3 | Double ring Freezes → the second ring counts once and needs Chill | Blink, ring, Fireball took over 80% of a level 10 pack in 1.1 s |
| Long Winter, wave | 250 → 430% | The budget counted shards a boss rarely sees |
| Firebrand, bonus damage | 8 → 15 becomes 12 → 25% | Taking it off the bar cost 1% on a boss |
| Deep Burn | 5 / 10 / 15 → 6 / 12 / 18% | Fire was the weakest tree at level 30 |
| Ball of Starlight | 225 → 340 becomes 205 → 308% | Storm's lead on packs |
| Whole Glass | 6 / 12 / 18 → 3 / 6 / 9% | Mage ahead at level 60; most Mage builds take it |
| Lone Tree | 5 / 10 / 15 → 3 / 5.5 / 8% | Mage ahead on late bosses |
| Answering Thunder | 0.2 / 0.4 / 0.6 → 0.1 / 0.2 / 0.3 s | The 15% cap on cooldown recovery |
| Glacier Shell rank 3 | Barrier full on leaving → refill starts on leaving, full 2 s later | #149's 2 s refill |
| "Strongest" Bleed or Ignite | Highest rate → most damage left | #149 |
| Bonus damage over time | Added to the other bonuses → multiplies the damage over time | #149; worth more to Fire |

## Running it again

```
python3 tools/design/skill_sim.py --check    # rules, builds, wording, and whether this page is current
python3 tools/design/skill_sim.py --report   # the tables above
python3 tools/design/skill_sim.py --write    # puts them into this page
```

Change a number in a class file's sim table and in its card, run `--write`, then `--check`. The assumptions are at the top of `skill_sim.py`; `skill_fight.py` holds the fight and `skill_data.py` the constants, with a copy of #149's hero to replace by its JSON once that is on `main`. The check does not compare the numbers in a card with its row, and the text above the report is written by hand.

## Where the model is weak

- Nobody moves. The Warrior's boss index falls by 10 points if he attacks only 85% of the time, the likeliest error here. The Song too assumes that hits never stop.
- Hand axe, skeans and wand are assumed to grow like #149's two-handed weapons, and the average hero's crit and speed are given to every class.
- Uptimes of positional passives (The Blind Side, Hawk on the Rath, Held Breath, Lone Tree) are guesses. Bulwark's blocks follow from an assumed boss hit every 2.5 s, which #149 does not state.
- How many of a pack a shape hits is an estimate, and packs stand still and tight.
- Nobody saves a big skill for Blood Up or Called Stroke, and Storm's weakness, a broken Barrier, is only an uptime.
- Traps always catch their target, and Wrecker's Gambit always has three traps out.
- The rotation is greedy. Small changes can flip its order and move a single build by a few points.
- The survival table counts Physical chaser hits only, one a second. The Armor of the targe and the Barrier of the focus are read from spec 0005.

# Skill trees: balance

Owner: Design · Status: **PROPOSED**. Every number comes from a simulation, none from play. Rules and targets: [README.md](README.md). The average hero, mob life and time bands are those of the core fundamentals, #149, also PROPOSED. Since 28 December 2026 that hero is worked out from the real gear files ([doc 04](../fundamentals/04-balance-targets.md#the-gear-we-assume), #148); the trees themselves did not change. Enemy life followed him. The same day crit and life regen on gear were put right (#323, #324, PROPOSED), which moved most numbers here by a point or two. On 29 December life on hit followed (#335: a share of life, once per attack), and three skill numbers changed to close two missed targets: Paid in Iron, The Last Gate and Rime Ward (PROPOSED, [why](#targets-missed)). On 31 December a boss's two sure rares became ones for the hero's class (PROPOSED, [spec 0010](../specs/0010-loot-and-experience.md)); that moved results here by a point or two at most, and no target changed sides. In January 2027 the blows of the axe, hand axe, skeans and wand began to land sooner inside the same total ([spec 0014](../specs/0014-weight-of-a-blow.md)), and the two bruisers of a harder pack got 10% more life ([spec 0015](../specs/0015-packs-and-warnings.md)), both PROPOSED. Again no target changed sides, but one more case now misses the clumsy target.

**The class targets rest on the spell damage on Mage gear, which was halved on 30 December 2026** (PROPOSED, #155: the coordinator's choice, M can reverse it). The trees are tuned for the half: +27% at level 60. With the old numbers, twice as high, the Mage is 15% ahead on level 60 bosses. One number brings them back: `SPELL_DAMAGE_SHARE` in `tools/design/gen_gear_tables.py`.

## The nine trees side by side

For the build that leads with the tree, level 60, average gear. 100 is the mean of the three classes. Boss and pack: #149's average hero, in brackets with Mage gear not halved. "Skill budget" is the full rotation ÷ #149's plain basic attack; its goal is 2.6.

| Class | Tree (build) | Role | Boss | Pack | Skill budget | Hits survived | Control | Range | Mobility | Weakness |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Warrior | Bulwark (Gatekeeper) | Holds the front, answers blows | 85 (81) | 84 (80) | 2.12 | 25, or 34 with every hit in front | Stagger, pull | 2.5 m | Shield Rush 7 m, Leap | Hits from behind, slow on wide packs |
| Warrior | Ravager (Reaper) | Clears packs | 95 (90) | 124 (118) | 2.36 | 20 | Knock-through only | 2.5 m | Headlong 8 m, Leap | No block, long commitments |
| Warrior | Warcry (Muster) | Burst windows | 98 (93) | 114 (109) | 2.43 | 21 | Stagger, cower, flee, weaker enemies | 2.5 m, shouts 4 to 6 m | Charge 8 m, Leap | Flat between shouts |
| Ranger | Hunter (Lane Warden) | Long-range single target | 106 (101) | 96 (91) | 2.82 | 16 | Root, slow | 12 to 14 m | Dash, shoots on the run | Packs before level 30, being surrounded |
| Ranger | Rogue (In and Out) | Takes one enemy apart | 96 (91) | 86 (82) | 2.54 | 17 | None but hiding | 1.3 m | Step 6 m and back, Dash | Armour, packs |
| Ranger | Saboteur (Powder and Wire) | Prepares ground | 103 (98) | 90 (85) | 2.72 | 16 | Root, slow, gather, push | 10 m | Dash | Bosses at level 30, drops without warning |
| Mage | Fire (Long Burn) | Lasting ground damage | 108 (117) | 106 (115) | 2.80 | 16 | None | 9 to 12 m | Blink | One Fire-resistant enemy |
| Mage | Frost (Icebreaker) | Control and protection | 104 (114) | 83 (91) | 2.70 | 15 | Slow, Freeze | 12 m, Hoar Ring 5 m | Blink | Lowest Mage pack damage |
| Mage | Storm (Stormglass) | Chains and reactions | 102 (112) | 117 (129) | 2.65 | 17 | Short Stun | 9 to 12 m | Blink | Constant pressure on the Barrier |

## The skill budget against #149

**What is measured.** Damage per second of the full rotation on one target, divided by that of a plain basic attack with the class's two-handed weapon. Level, gear quality and attributes are the same in both. Passives, buffs, capstones, Momentum and Steady Aim count only in the rotation, because #149's basic attack has none of them. This is the number its mob life rests on.

| Level | 1 | 8 | 15 | 23 | 30 | 38 | 45 | 53 | 60 | 100 (parked) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Warrior | 1.54 | 1.73 | 1.83 | 2.02 | 2.39 | 2.40 | 2.29 | 2.34 | 2.33 | 2.25 |
| Ranger | 1.22 | 1.80 | 2.08 | 2.27 | 2.53 | 2.43 | 2.53 | 2.64 | 2.67 | 2.53 |
| Mage | 1.24 | 1.69 | 1.86 | 2.19 | 2.37 | 2.40 | 2.50 | 2.67 | 2.73 | 2.95 |
| **Mean** | **1.34** | **1.74** | **1.92** | **2.16** | **2.43** | **2.41** | **2.44** | **2.55** | **2.58** | **2.58** |
| #149 | 1.30 | 1.60 | 1.90 | 2.19 | 2.45 | 2.48 | 2.50 | 2.55 | 2.60 | 2.60 |
| Difference | +3% | +9% | +1% | −2% | −1% | −3% | −2% | 0% | −1% | −1% |

**The two agree, because #149 took its row from these trees.** So the match shows that both pages describe the same hero, not that the numbers are right. Only the Warrior at level 1 is outside ±15% (1.54 against 1.3), because Momentum starts at once.

A hero climbs in a curve: one skill at level 1, four by level 10, five with a capstone at 30. After that the bar is full, and points add variety more than damage. #149's mob life follows a similar curve, +5.8% a level to 23 and then +2.15% to 60.

**Kill times.** All twelve builds are inside #149's bands in all four acts, for mobs and bosses, with no exceptions left. The means are 2.7 to 2.8 s a mob and 78 to 84 s a boss. The boss takes 85% of every damage type. #149 also ran its own simulation with these values and reports that all its targets hold; it uses the average rotation, not the single trees.

## What the numbers say

- **The classes are level at 10, 30 and 60:** bosses 92 to 106, packs 89 to 114. The tightest are the Mage at level 10 (92 on a boss) and the Warrior at level 10 (114 on a pack, one point inside the limit).
- **Without the halving the Mage would be ahead because of gear, not trees.** Only the Mage gets extra damage from gear: +13% at level 15, +27% at 60, +56% at 100, and the old numbers were twice that. Tuning the trees down to them would sink the Mage at level 10, already the lowest class on bosses there.
- **Early packs belong to the Warrior.** The Sparth's basic attack hits everything in its arc (spec 0002, decided) while an arrow stops at the first body. Cleave and Reaper's Spin are priced under budget for it, the Ranger's pack skills over it.
- **Great gear no longer deletes a pack in one press.** A level 60 pack takes 2 to 6 s in great gear, and an act 4 pack 3 to 9 s in average gear. Single mobs in great gear die in 1 to 2 s.
- **Every build hits groups by act 4.** At level 45 the slowest presses a skill that hits two or more every 3.3 s. At level 60 it is Shield and Drum, every 4.6 s, and it leans on Hold the Line.
- **The core skill is still the best boss button** for builds that leave it off the bar: +3 to +22% on a boss, −5 to +13% on a pack. That is fine for a swap before a boss, but Muster gains on both by dropping Gallowglass Charge, so that bar pays for its mobility. In place of Battle Shout the core changes −4 to +4% on a boss and loses 5 to 16% on a pack.
- **Crit gear is a real choice (#323, PROPOSED).** The weakest of the four damage rolls on a weapon is worth 0.39 to 0.66 of the best, where it was 0.05. A full crit set gives 0.98 to 1.04 times the damage of a full speed and attribute set, averaged over the builds. The Hunter gains most (up to 1.16), the builds that lean on burns and bursts least. With everybody in crit gear the classes stay within their limits.
- **Special enemies.** Armoured ones take 30 to 33% off a Warrior and 23 to 39% off a Ranger, Resistant ones 15 to 27% off a Mage. The Mage has the easiest special enemies.

## Targets missed

1. **Only if Mage gear is not halved (#155):** Mage 115 on level 60 bosses (limit 110). Packs are just inside (114 of 115), and one Mage build kills act 2 mobs too quickly.
2. **Skill budget at level 1** for the Warrior: 1.54 against 1.3, 18% over.
3. **Kill times by act:** none missed any more.
4. **Level 1 kill times:** 2.2 s with the Sparth and 4.2 s with wand + focus, against 2.5 to 4 s.
5. **Level 10 packs:** Muster 4.3 s against 5 s. Walking up to the pack is left out.
6. **Hits survived.** M decided on 26 December that the targe blocks but gives no Armor ([why](#why-the-targe-gives-no-armor)). In average gear that brings the targe inside the goals.
   - *Gear alone:* met in average gear, 1.38 in act 1 down to 1.20 in act 4, against a limit of 1.4. Great gear at level 60 misses: 1.72, against 1.6.
   - *With tree and bar, no targe:* met since 29 December. Muster is 1.38 times Icebreaker, against a limit of 1.4. It was 1.45: Icebreaker, the build of the protection tree, lasted least of all twelve, because the other Mages heal from a Fire passive it does not take. Rime Ward now cuts 15 → 30% of damage instead of 10 → 20% (PROPOSED). Great gear still misses: 1.72, against 1.6.
   - *With the targe's own tree:* Shield and Drum is 1.82 times Icebreaker, inside a PROPOSED 2.0. Great gear is now just inside too: 2.27, against 2.3.
   - The level 60 figures are for Physical hits, the harshest case. Range, Blink and Freeze are not in them, so the Mage is safer than they say.
7. **Single trees, not covered by a target:** Reaper's 124 and Stormglass's 117 on packs, against 84 for Bulwark and 83 for Icebreaker. Stormglass is at 129 with Mage gear not halved. Hunter's level 10 pack is 76.
8. **Level 100** misses the class targets (Mage 119). #149 parks levels 61 to 100, and so do we.
9. **Fighting without moving wins.** Every build beats the usual pack in every act from one spot, with 23% life or more left (#149, risk 9). It takes 5 to 9 chasers in act 1 and 5 to 8 in act 4 to kill the hero. Pack size is the lever, not these trees: M approved harder packs on 26 December, and #149 builds them (6 or 7 attackers, two of them bruisers). They [punish standing still](#the-harder-pack).
10. **The harder pack, #149's targets for each build.**
    - *Standing still:* met since 29 December: no build wins more than the 10% allowed. Gatekeeper is the highest, with 6% in act 3 and 7% in act 4. It had 14% and 18% once regen and life on hit from gear were counted. Two things carried it, and both changed (PROPOSED): Paid in Iron heals 0.3 / 0.4 / 0.5% of life a block instead of 0.6 / 0.8 / 1.0%, and The Last Gate's blow is 500% SP instead of 600%. Moving, Gatekeeper still wins 98% or more.
    - *Moving, three hit at most:* met everywhere; the lowest are Lane Warden and Powder and Wire in act 1, with 88%. (The target was 90% until 27 December; #207 says why it moved.)
    - *Clumsy:* met in 46 of 48 cases. Lane Warden and Powder and Wire in act 1 have 64% against 65%. Powder and Wire had 68% until the bruisers of a harder pack got 10% more life. Left open on purpose: 1,000 fights are good to about 1.5 points, so both are on the line and not clearly under it. The fixes tried on 29 December either did nothing (Piercing Shot at the most its budget allows, 235%) or overshot (its cooldown at 5 s lifted this to 75% but put the skill 24% over budget, made one Hunter build kill act 2 mobs too quickly and dropped Saboteur under 85% of the strongest tree at level 30).
    - Moving with two hit at most is met everywhere.

## The harder pack

M's decision of 26 December: standing still must be punished. #149's `hard_pack` was tested there with one average hero per class. Here it meets the twelve builds, with their real kill order, defences, heals, buffs and capstones.

1. **It works.** From one spot, no build without a targe wins more than 3% of its fights in any act (Icebreaker in act 4; most win none).
2. **Gatekeeper comes closest,** with 6% in act 3 and 7% in act 4, inside the limit since Paid in Iron and The Last Gate were lowered on 29 December (with the targe's old Armor it would be 11 and 17%). With every hit in front, as in a doorway, Gatekeeper wins 68% in act 4. A shield should shine there, so a zone should not put every harder pack behind a door.
3. **Moving wins with every class.** Averaged over a class's four builds and act by act, the Warrior wins 98 to 99%, the Mage 97 to 99% and the Ranger 91 to 95%.
4. **The Ranger has the least room.** Slams ignore Dodge (M's decision), so the two bruisers skip the Ranger's only defence, and with the capstone on cooldown 1 of 16 Ranger cases misses the goal instead of none. Act 1 is the weak spot, for the Hunter and the Saboteur: packs before level 30.

**PROPOSED: change no number yet.** The Ranger's result rests on one guess, that a moving hero avoids 70% of ordinary swings. At 60%, 6 of 16 cases miss. The first measurements are kinder: with the axe and a dodge, a scripted average player avoids about 69% of three chasers' blows and 82% of seven (spec 0007). The bow cannot be measured until it is playable. If the 70% holds, raise the Hunter's early pack damage first, and leave the bruisers and Dodge alone.

**Not in this model:** Freeze, Stagger, Root and slows stop no swing, which undersells Icebreaker, Muster and the Saboteur; with Freeze counted, no Mage case misses. The class dodge is only part of the avoided share, and The Last Gate's 6 s of not dying is left out. Heals are spread evenly over the fight. Every mob reaches the hero, bow or not. And mobs must keep swinging while they are hit, the "wind-up holds its ground" rule PROPOSED on #42; without it, standing still wins again.

## Why the targe gives no Armor

**Decided by M, 26 December 2026: the targe blocks hits and gives no Armor.** Every table in the report counts it that way, with the old Armor kept as a comparison. The gear side, spec 0005 and its tables, follows in PR #205.

**What was wrong.** With Armor and Block together the targe hero lasted too long. Block only covers the front 120°. Three to five chasers evenly round the hero put 20 to 33% of their hits there; the same chasers side by side in front of the hero put 60 to 100% there. We count half. Level 60, average gear, Physical hits, starting from the old targe:

| Take away | Gear alone (goal 1.4) | With tree (goal 2.0) |
| --- | --- | --- |
| Nothing | 1.60 | 2.09 |
| The targe's Armor | 1.40 | 1.82 |
| All Block, by chance and by skill | 1.42 | 1.58 |

With a tree, Block matters more than Armor. But Block is what a targe is for, and Bulwark is built on it. The Armor was a second chest piece that nobody reads as the shield's job.

**What the change does:**

1. Both average-gear goals are met. Halving the Armor would have left gear alone at 1.49.
2. With each act's own hits, gear alone meets #149's limit of 1.4 in the middle of every act: 1.38, 1.33, 1.23 and 1.20, instead of 1.58, 1.48, 1.34 and 1.30.
3. The targe is still worth holding: 20.3 hits against the Sparth's 18.3 in act 1 before any skill, and 25 to 27 against 20 to 21 at level 60 with a tree.
4. **Weight of the Targe moved with it** (its numbers stay PROPOSED): 0.25 / 0.5 / 0.75% bonus damage per 1% Armor reduction, still 30% at most, so it is full at 40% instead of 50%. An average hero has 41% at level 60 (4.2 reference hits), so it stays full.

**What changes in spec 0005 (PR #205):** the targe's base Armor goes, and so do both Armor mods on it, "+# Armor" and "% increased Armor (this item)". Otherwise a good-rare targe would still add 9% of a good-rare kit. Its other mods stay, "+#% Chance to Block" first of all.

**How sure this is.** It rests on the front share. Against Physical hits at level 60 both goals hold while up to half of the hits come from the front (1.40 and 1.82); at 60% gear alone misses (1.43) and the tree goal still holds (1.92). Pure Physical hits miss slightly in every act, at 1.42 to 1.51. QA can measure the share on the test floor by counting hits in the front 120° against three to five chasers.

**Still open:**

- **Great gear** misses for gear alone: 1.72 against 1.6. With a tree it is now inside, 2.27 against 2.3. Block and the Mage's smaller Barrier both play a part.
- **Without a targe,** Muster against Icebreaker is at 1.38 (limit 1.4), and at 1.72 in great gear (limit 1.6).
- **Shield and Drum pays too little.** It is the build that lasts longest, and at 97 on a boss it is level with Muster (98) and beats Reaper (95). It does pay on packs: 93, against 114 and 124. That needs its own pass over Warcry.
- **A doorway,** where every hit is in front, still gives 2.44 with a tree, against 2.81 with the targe's old Armor. A shield should shine there, so no goal is set.
- **Bosses are not modelled.** One boss hits only from the front, harder and less often, and each sure block then stops a larger share of its hits.

**The goal of 2.0 is new.** #149's limit of 1.4 covers gear. These pages had stretched it over trees too, which no defence tree worth taking can meet. PROPOSED: gear alone stays at 1.4 (1.6 in great gear), and so does every build without a targe. A targe build may last 2.0 times as long as the weakest (2.3 in great gear, the same step up), because it should pay in damage. Gatekeeper does: 85 on bosses and 84 on packs, against 98 for Muster on bosses and 124 for Reaper on packs.

## The report

<!-- report:start -->
### Class index by level

100 = mean of the three classes, average gear. First with twice the spell damage on Mage gear, as it was before #155, then in bold with the gear as it is, the case these trees are tuned for.

| Class | Fight | Level 10 | Level 30 | Level 60 | Level 100 |
| --- | --- | --- | --- | --- | --- |
| Warrior | boss | 99 / **102** | 100 / **104** | 89 / **94** | 81 / **88** |
| Ranger | boss | 104 / **106** | 99 / **102** | 96 / **101** | 86 / **93** |
| Mage | boss | 97 / **92** | 101 / **94** | 115 / **105** | 133 / **119** |
| Warrior | pack | 111 / **114** | 106 / **111** | 99 / **104** | 92 / **99** |
| Ranger | pack | 92 / **94** | 86 / **89** | 87 / **92** | 75 / **81** |
| Mage | pack | 96 / **91** | 108 / **100** | 114 / **104** | 133 / **119** |

### Targets

| Target | Result | Worst case | With Mage gear not halved |
| --- | --- | --- | --- |
| Boss damage per second, level 10: classes within ±10% | met | mage 92 | ranger 104 |
| Boss damage per second, level 30: classes within ±10% | met | mage 94 | ranger 99 |
| Boss damage per second, level 60: classes within ±10% | met | warrior 94 | mage 115, **missed** |
| Boss damage per second, level 100: classes within ±10% | **missed** | mage 119 | mage 133, **missed** |
| Pack damage per second, level 10: classes within ±15% | met | warrior 114 | warrior 111 |
| Pack damage per second, level 30: classes within ±15% | met | warrior 111 | ranger 86 |
| Pack damage per second, level 60: classes within ±15% | met | ranger 92 | mage 114 |
| Pack damage per second, level 100: classes within ±15% | **missed** | mage 119 | mage 133, **missed** |
| Weakest tree on its better test, level 10: at least 85% of the strongest | met | Bulwark 91% |  |
| Weakest tree on its better test, level 30: at least 85% of the strongest | met | Saboteur 87% |  |
| Weakest tree on its better test, level 60: at least 85% of the strongest | met | Bulwark 87% |  |
| Weakest tree on its better test, level 100: at least 85% of the strongest | met | Ravager 92% |  |
| Split build against one tree, level 60: within 15% | met | bog_thief, pack +7% |  |
| Damage rolls on a weapon, level 15, boss: the least is worth a third of the best (#323) | met | 0.47 of it |  |
| Full crit set ÷ full speed and attribute set, level 15, boss: 0.9 to 1.1 (#323) | met | 0.98 |  |
| Damage rolls on a weapon, level 15, pack: the least is worth a third of the best (#323) | met | 0.51 of it |  |
| Full crit set ÷ full speed and attribute set, level 15, pack: 0.9 to 1.1 (#323) | met | 0.98 |  |
| Damage rolls on a weapon, level 30, boss: the least is worth a third of the best (#323) | met | 0.51 of it |  |
| Full crit set ÷ full speed and attribute set, level 30, boss: 0.9 to 1.1 (#323) | met | 1.01 |  |
| Damage rolls on a weapon, level 30, pack: the least is worth a third of the best (#323) | met | 0.66 of it |  |
| Full crit set ÷ full speed and attribute set, level 30, pack: 0.9 to 1.1 (#323) | met | 1.01 |  |
| Damage rolls on a weapon, level 60, boss: the least is worth a third of the best (#323) | met | 0.39 of it |  |
| Full crit set ÷ full speed and attribute set, level 60, boss: 0.9 to 1.1 (#323) | met | 1.02 |  |
| All in a full crit set, level 60, boss: classes within ±10% | met | warrior 95 |  |
| Damage rolls on a weapon, level 60, pack: the least is worth a third of the best (#323) | met | 0.51 of it |  |
| Full crit set ÷ full speed and attribute set, level 60, pack: 0.9 to 1.1 (#323) | met | 1.04 |  |
| All in a full crit set, level 60, pack: classes within ±15% | met | warrior 106 |  |
| Rotation ÷ basic attack, level 1: 1.3 ±15% (#149) | **missed** | mean 1.34; warrior 1.54 |  |
| Rotation ÷ basic attack, level 8: 1.6 ±15% (#149) | met | mean 1.74; ranger 1.80 |  |
| Rotation ÷ basic attack, level 15: 1.9 ±15% (#149) | met | mean 1.92; ranger 2.08 |  |
| Rotation ÷ basic attack, level 23: 2.193 ±15% (#149) | met | mean 2.16; warrior 2.02 |  |
| Rotation ÷ basic attack, level 30: 2.45 ±15% (#149) | met | mean 2.43; mage 2.37 |  |
| Rotation ÷ basic attack, level 38: 2.477 ±15% (#149) | met | mean 2.41; warrior 2.40 |  |
| Rotation ÷ basic attack, level 45: 2.5 ±15% (#149) | met | mean 2.44; warrior 2.29 |  |
| Rotation ÷ basic attack, level 53: 2.553 ±15% (#149) | met | mean 2.55; warrior 2.34 |  |
| Rotation ÷ basic attack, level 60: 2.6 ±15% (#149) | met | mean 2.58; warrior 2.33 |  |
| Rotation ÷ basic attack, level 100: 2.6 ±15% (#149) | met | mean 2.58; mage 2.95 |  |
| Level 1 mob, core and basics: 2.5 to 4 s | **missed** | 2.2 to 4.2 s |  |
| Act 1 normal mob: 2.4 to 3.5 s (#149) | met | 2.6 to 3.2 s, 12 of 12 builds inside | 2.6 to 3.0 s, 12 of 12 builds inside |
| Act 1 boss: 60 to 120 s (#149) | met | 77 to 94 s, 12 of 12 builds inside | 77 to 87 s, 12 of 12 builds inside |
| Act 2 normal mob: 2.4 to 3.5 s (#149) | met | 2.4 to 3.2 s, 12 of 12 builds inside | 2.3 to 2.9 s, 11 of 12 builds inside, **missed** |
| Act 2 boss: 60 to 120 s (#149) | met | 71 to 95 s, 12 of 12 builds inside | 68 to 87 s, 12 of 12 builds inside |
| Act 3 normal mob: 2.2 to 3.2 s (#149) | met | 2.5 to 3.1 s, 12 of 12 builds inside | 2.4 to 3.1 s, 12 of 12 builds inside |
| Act 3 boss: 60 to 120 s (#149) | met | 74 to 90 s, 12 of 12 builds inside | 71 to 90 s, 12 of 12 builds inside |
| Act 4 normal mob: 2 to 3 s (#149) | met | 2.4 to 3.0 s, 12 of 12 builds inside | 2.1 to 3.0 s, 12 of 12 builds inside |
| Act 4 boss: 60 to 150 s (#149) | met | 72 to 87 s, 12 of 12 builds inside | 63 to 87 s, 12 of 12 builds inside |
| Pack of 5, level 10: 5 to 15 s | **missed** | Muster 4.3 s, lane_warden 9.9 s |  |
| Group skill at least every 6 s, levels 30 to 60 | met | all builds |  |
| Hits survived, average gear, with tree and bar, no targe: within 1.4 times | met | 1.38 (Muster 21, icebreaker 15, Physical); 1.20 on the other mix |  |
| Hits survived, average gear, with tree and bar, targe builds too: within 2 times | met | 1.82 (Shield and Drum 28, icebreaker 15, Physical); 1.55 on the other mix |  |
| Hits survived, great gear, gear alone, off-hands included: within 1.6 times | **missed** | 1.72 (Gatekeeper 39, long_burn 23, Physical); 1.38 on the other mix |  |
| Hits survived, great gear, with tree and bar, no targe: within 1.6 times | **missed** | 1.72 (Muster 47, long_burn 27, Physical); 1.45 on the other mix |  |
| Hits survived, great gear, with tree and bar, targe builds too: within 2.3 times | met | 2.27 (Shield and Drum 62, long_burn 27, Physical); 1.51 on the other mix |  |
| Hits survived, average gear alone, off-hands included, middle of every act: within 1.4 times (#149) | met | 1.38, 1.33, 1.23, 1.20 in acts 1 to 4 |  |
| Fighting the usual pack without moving loses (#149, risk 9) | **missed** | 48 of 48 cases win; it takes 5 to 9 chasers in act 1, 5 to 8 in act 4 |  |
| Harder pack won while moving, 3 hit at most: at least 85% (#149) | met | lane_warden act 1 88%; 0 of 48 cases below |  |
| Harder pack won while moving, 2 hit at most: at least 50% (#149) | met | powder_and_wire act 3 76%; 0 of 48 cases below |  |
| Harder pack won while clumsy, 3 hit at most: at least 65% (#149) | **missed** | powder_and_wire act 1 64%; 2 of 48 cases below |  |
| Harder pack won standing still: 10% at most (#149) | met | Gatekeeper act 4 7%; 0 of 48 cases above |  |

### Boss damage per second, 100 = mean of the three classes

One target that takes every damage type in full, 120 s, average gear.

| Build | Tree | Level 10 | Level 30 | Level 60 | Level 100 | 60, great gear | 60, Mage gear not halved |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | mean | **102** | **104** | **94** | **88** | **93** | **89** |
| **Ranger** | mean | **106** | **102** | **101** | **93** | **101** | **96** |
| **Mage** | mean | **92** | **94** | **105** | **119** | **105** | **115** |
| Gatekeeper | Bulwark | 96 | 97 | 85 | 88 | 85 | 81 |
| Reaper | Ravager | 104 | 104 | 95 | 82 | 95 | 90 |
| Muster | Warcry | 106 | 111 | 98 | 94 | 98 | 93 |
| Shield and Drum | Bulwark + Warcry |  |  | 97 |  | 97 | 92 |
| lane_warden | Hunter | 105 | 116 | 106 | 99 | 107 | 101 |
| in_and_out | Rogue | 115 | 106 | 96 | 90 | 96 | 91 |
| powder_and_wire | Saboteur | 99 | 92 | 103 | 95 | 103 | 98 |
| bog_thief | Rogue + Saboteur | 107 | 96 | 99 | 87 | 99 | 94 |
| long_burn | Fire | 90 | 97 | 108 | 118 | 108 | 117 |
| icebreaker | Frost | 91 | 93 | 104 | 129 | 104 | 114 |
| stormglass | Storm | 92 | 89 | 102 | 114 | 102 | 112 |
| flint_and_steel | Fire + Storm | 94 | 95 | 107 | 115 | 107 | 116 |

### Pack damage per second, 100 = mean of the three classes

Five enemies that never die, 120 s, average gear.

| Build | Tree | Level 10 | Level 30 | Level 60 | Level 100 | 60, great gear | 60, Mage gear not halved |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | mean | **114** | **111** | **104** | **99** | **104** | **99** |
| **Ranger** | mean | **94** | **89** | **92** | **81** | **92** | **87** |
| **Mage** | mean | **91** | **100** | **104** | **119** | **104** | **114** |
| Gatekeeper | Bulwark | 92 | 92 | 84 | 87 | 84 | 80 |
| Reaper | Ravager | 133 | 122 | 124 | 101 | 124 | 118 |
| Muster | Warcry | 117 | 118 | 114 | 109 | 114 | 109 |
| Shield and Drum | Bulwark + Warcry |  |  | 93 |  | 93 | 88 |
| lane_warden | Hunter | 76 | 96 | 96 | 84 | 97 | 91 |
| in_and_out | Rogue | 99 | 84 | 86 | 78 | 87 | 82 |
| powder_and_wire | Saboteur | 95 | 83 | 90 | 81 | 90 | 85 |
| bog_thief | Rogue + Saboteur | 108 | 94 | 95 | 84 | 95 | 90 |
| long_burn | Fire | 92 | 106 | 106 | 124 | 105 | 115 |
| icebreaker | Frost | 82 | 83 | 83 | 121 | 83 | 91 |
| stormglass | Storm | 103 | 105 | 117 | 121 | 117 | 129 |
| flint_and_steel | Fire + Storm | 88 | 106 | 112 | 113 | 111 | 121 |

### Two half trees against one tree, level 60

| Split build | Fight | Split | Mean of the two builds that lead with its trees | Difference |
| --- | --- | --- | --- | --- |
| Shield and Drum | boss | 97 | 91 | +6% |
| bog_thief | boss | 99 | 99 | -1% |
| flint_and_steel | boss | 107 | 105 | +2% |
| Shield and Drum | pack | 93 | 99 | -6% |
| bog_thief | pack | 95 | 88 | +7% |
| flint_and_steel | pack | 112 | 111 | +0% |

### What damage rolls on gear are worth

The first five: more damage from the best roll of spec 0005 on a weapon, for the average hero's gear, mean of the twelve builds over a whole rotation. Speed adds less than its number, because cooldowns don't get shorter. The sets put six best rolls on weapon, amulet, head and gloves of a hero with no other crit: 3 crit chance and 3 crit damage, or 2 attack speed and 4 main attribute. Mean, lowest and highest build.

| Level | Fight | Attack speed | Main attribute | Crit chance | Crit damage | Crit damage, after one crit chance roll | Full crit set ÷ full speed and attribute set |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 15 | boss | +4.9% | +3.3% | +2.3% | +2.7% | +3.6% | 0.98 (0.92 to 1.08) |
| 15 | pack | +4.2% | +3.3% | +2.1% | +2.4% | +3.3% | 0.98 (0.92 to 1.07) |
| 30 | boss | +6.3% | +4.3% | +3.3% | +3.8% | +5.4% | 1.01 (0.93 to 1.13) |
| 30 | pack | +4.9% | +4.3% | +3.2% | +3.4% | +4.9% | 1.01 (0.91 to 1.14) |
| 60 | boss | +13.0% | +7.0% | +5.1% | +5.3% | +8.3% | 1.02 (0.95 to 1.16) |
| 60 | pack | +9.3% | +7.0% | +5.1% | +4.7% | +7.7% | 1.04 (0.92 to 1.16) |

### Rotation against basic attacks, one target

First number: full rotation ÷ #149's basic attack (the class's two-handed weapon, same level, gear and attributes, no tree, no Momentum or Steady Aim). Everything a class adds is in the upper half. Second number: the same rotation ÷ basics of the same hero with an empty bar, passives, Momentum and Steady Aim in both halves. Levels 15 and 45 use builds made from the written ones.

| Build | Level 1 | Level 8 | Level 15 | Level 23 | Level 30 | Level 38 | Level 45 | Level 53 | Level 60 | Level 100 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | **1.54** / 1.24 | **1.73** / 1.42 | **1.83** / 1.51 | **2.02** / 1.59 | **2.39** / 1.87 | **2.40** / 1.88 | **2.29** / 1.81 | **2.34** / 1.85 | **2.33** / 1.82 | **2.25** / 1.80 |
| **Ranger** | **1.22** / 1.33 | **1.80** / 2.01 | **2.08** / 2.27 | **2.27** / 2.40 | **2.53** / 2.64 | **2.43** / 2.51 | **2.53** / 2.61 | **2.64** / 2.65 | **2.67** / 2.65 | **2.53** / 2.47 |
| **Mage** | **1.24** / 1.30 | **1.69** / 1.78 | **1.86** / 1.90 | **2.19** / 2.19 | **2.37** / 2.35 | **2.40** / 2.37 | **2.50** / 2.40 | **2.67** / 2.39 | **2.73** / 2.38 | **2.95** / 2.42 |
| All three classes | **1.34** | **1.74** | **1.92** | **2.16** | **2.43** | **2.41** | **2.44** | **2.55** | **2.58** | **2.58** |
| #149 `skill` | 1.30 | 1.60 | 1.90 | 2.19 | 2.45 | 2.48 | 2.50 | 2.55 | 2.60 | 2.60 |
| Difference | +3% | +9% | +1% | -2% | -1% | -3% | -2% | -0% | -1% | -1% |
| Gatekeeper | 1.45 / 1.26 | 1.69 / 1.49 | 1.76 / 1.51 | 1.99 / 1.59 | 2.26 / 1.82 | 2.21 / 1.80 | 2.11 / 1.73 | 2.17 / 1.77 | 2.12 / 1.75 | 2.25 / 1.89 |
| Reaper | 1.63 / 1.22 | 1.71 / 1.30 | 1.91 / 1.48 | 2.04 / 1.59 | 2.43 / 1.78 | 2.44 / 1.79 | 2.30 / 1.68 | 2.38 / 1.75 | 2.36 / 1.73 | 2.11 / 1.64 |
| Muster | 1.63 / 1.22 | 1.78 / 1.36 | 1.90 / 1.47 | 2.07 / 1.60 | 2.60 / 2.03 | 2.55 / 2.00 | 2.30 / 1.81 | 2.30 / 1.80 | 2.43 / 1.78 | 2.40 / 1.88 |
| Shield and Drum | 1.45 / 1.26 | 1.73 / 1.53 | 1.76 / 1.57 | 1.96 / 1.57 | 2.28 / 1.83 | 2.38 / 1.94 | 2.44 / 2.00 | 2.52 / 2.06 | 2.42 / 2.00 |  |
| lane_warden | 1.39 / 1.26 | 1.81 / 1.58 | 2.08 / 1.71 | 2.41 / 1.77 | 2.86 / 2.11 | 2.64 / 1.95 | 2.70 / 2.00 | 2.78 / 2.07 | 2.82 / 2.09 | 2.70 / 2.05 |
| in_and_out | 1.06 / 1.41 | 1.82 / 2.43 | 2.28 / 2.90 | 2.41 / 3.02 | 2.62 / 3.28 | 2.38 / 2.99 | 2.47 / 3.11 | 2.55 / 3.21 | 2.54 / 3.19 | 2.46 / 2.99 |
| powder_and_wire | 1.39 / 1.26 | 1.72 / 1.55 | 1.85 / 1.65 | 1.99 / 1.78 | 2.28 / 2.02 | 2.18 / 1.93 | 2.37 / 2.10 | 2.63 / 2.06 | 2.72 / 2.02 | 2.60 / 1.98 |
| bog_thief | 1.06 / 1.41 | 1.85 / 2.46 | 2.10 / 2.80 | 2.27 / 3.03 | 2.36 / 3.15 | 2.53 / 3.17 | 2.58 / 3.24 | 2.59 / 3.26 | 2.61 / 3.28 | 2.37 / 2.88 |
| long_burn | 1.30 / 1.30 | 1.66 / 1.66 | 1.81 / 1.81 | 1.89 / 1.89 | 2.46 / 2.46 | 2.47 / 2.41 | 2.56 / 2.44 | 2.85 / 2.20 | 2.80 / 2.16 | 2.92 / 2.28 |
| icebreaker | 1.30 / 1.30 | 1.66 / 1.66 | 1.80 / 1.58 | 2.35 / 2.07 | 2.35 / 2.07 | 2.36 / 2.07 | 2.47 / 2.09 | 2.61 / 2.14 | 2.70 / 2.08 | 3.20 / 2.49 |
| stormglass | 1.19 / 1.31 | 1.68 / 1.86 | 1.92 / 2.09 | 2.26 / 2.32 | 2.25 / 2.32 | 2.32 / 2.39 | 2.47 / 2.40 | 2.56 / 2.49 | 2.65 / 2.57 | 2.84 / 2.44 |
| flint_and_steel | 1.19 / 1.31 | 1.75 / 1.93 | 1.90 / 2.10 | 2.24 / 2.47 | 2.41 / 2.57 | 2.44 / 2.60 | 2.51 / 2.67 | 2.66 / 2.74 | 2.77 / 2.70 | 2.85 / 2.46 |

### Level 1, starting weapon, seconds to kill

Average damage, so a kill can take part of a hit.

| Weapon | Core skill | One mob, core and basics | One mob, basics alone | Pack of 5 |
| --- | --- | --- | --- | --- |
| sparth | sundering_strike | 2.2 | 3.5 | 7.1 |
| axe_targe | sundering_strike | 2.5 | 3.5 | 8.5 |
| bow | blast_shot | 2.9 | 3.9 | 12.1 |
| skeans | blast_shot | 3.5 | 4.9 | 12.0 |
| staff | fireball | 3.0 | 4.8 | 8.9 |
| wand_focus | fireball | 4.2 | 4.9 | 13.3 |

### Seconds to kill, #149's mob life: normal mob in a running rotation / normal mob fresh / pack of 5 fresh / boss

Running: life ÷ damage per second, the way #149's quick column counts. Fresh: every skill ready, standing next to a tight pack, capstones saved. The boss takes 85% of every damage type.

| Build | Act 1, level 8 | Act 2, level 23 | Act 3, level 38 | Act 4, level 53 | 60, great gear: mob / pack / boss |
| --- | --- | --- | --- | --- | --- |
| Gatekeeper | 2.7 / 2.4 / 9.7 / 81 | 2.8 / 3.8 / 7.5 / 82 | 2.9 / 3.7 / 7.7 / 84 | 3.0 / 3.3 / 6.7 / 87 | 0.7 / 4.9 / 58 |
| Reaper | 2.7 / 2.9 / 5.1 / 80 | 2.7 / 3.3 / 4.9 / 79 | 2.6 / 3.1 / 4.8 / 76 | 2.7 / 2.7 / 4.0 / 82 | 1.3 / 2.6 / 54 |
| Muster | 2.6 / 1.0 / 4.3 / 77 | 2.7 / 1.0 / 4.8 / 78 | 2.5 / 1.8 / 5.3 / 74 | 2.8 / 2.8 / 5.7 / 81 | 1.6 / 2.9 / 51 |
| Shield and Drum | 2.7 / 2.4 / 9.4 / 78 | 2.8 / 3.8 / 7.7 / 84 | 2.7 / 1.4 / 5.7 / 78 | 2.6 / 1.4 / 5.6 / 75 | 0.7 / 4.9 / 52 |
| lane_warden | 2.7 / 2.4 / 7.9 / 80 | 2.4 / 2.8 / 7.3 / 72 | 2.5 / 3.0 / 4.0 / 74 | 2.5 / 2.3 / 3.2 / 72 | 2.3 / 2.3 / 46 |
| in_and_out | 2.7 / 1.9 / 7.8 / 79 | 2.4 / 2.1 / 8.6 / 71 | 2.8 / 3.3 / 8.3 / 83 | 2.7 / 2.6 / 6.5 / 80 | 1.7 / 4.5 / 51 |
| powder_and_wire | 2.8 / 2.4 / 6.0 / 84 | 2.9 / 2.4 / 6.5 / 87 | 3.1 / 3.2 / 7.9 / 90 | 2.6 / 2.4 / 7.3 / 77 | 2.3 / 3.6 / 47 |
| bog_thief | 2.6 / 2.5 / 5.3 / 78 | 2.6 / 2.4 / 5.6 / 75 | 2.6 / 2.6 / 5.5 / 78 | 2.7 / 2.6 / 6.1 / 79 | 2.1 / 4.0 / 51 |
| long_burn | 3.2 / 3.5 / 8.0 / 93 | 3.2 / 3.3 / 7.3 / 95 | 2.7 / 3.8 / 8.0 / 80 | 2.4 / 3.1 / 7.8 / 72 | 1.8 / 5.4 / 46 |
| icebreaker | 3.2 / 2.8 / 9.7 / 94 | 2.6 / 2.7 / 9.2 / 76 | 2.9 / 3.1 / 9.3 / 85 | 2.6 / 3.1 / 9.1 / 78 | 1.6 / 5.4 / 49 |
| stormglass | 3.1 / 1.9 / 7.1 / 92 | 2.7 / 1.8 / 4.9 / 78 | 2.9 / 2.6 / 5.6 / 85 | 2.7 / 2.6 / 5.8 / 78 | 1.5 / 3.6 / 49 |
| flint_and_steel | 3.0 / 3.1 / 8.0 / 89 | 2.7 / 2.8 / 5.4 / 80 | 2.8 / 2.8 / 6.1 / 81 | 2.6 / 2.1 / 5.5 / 75 | 1.5 / 5.3 / 47 |
| **Mean** | **2.8 / 2.4 / 7.4 / 84** | **2.7 / 2.7 / 6.6 / 80** | **2.7 / 2.9 / 6.5 / 81** | **2.7 / 2.6 / 6.1 / 78** |  |
| #149 band | 2.4 to 3.5 / / / 60 to 120 | 2.4 to 3.5 / / / 60 to 120 | 2.2 to 3.2 / / / 60 to 120 | 2 to 3 / / / 60 to 150 |  |
| Mean with Mage gear not halved | 2.8 / / / 81; inside: 12 and 12 of 12 | 2.6 / / / 77; inside: 11 and 12 of 12 | 2.6 / / / 77; inside: 12 and 12 of 12 | 2.6 / / / 75; inside: 12 and 12 of 12 |  |

### Group attacks: seconds between skills that hit two or more

Pack of five, 120 s, with the skill pressed most. #149 asks every build for a group attack by act 4; the line drawn here is one at least every 6 s.

| Build | Level 30 | Level 45 (act 4 starts) | Level 60 |
| --- | --- | --- | --- |
| Gatekeeper | 1.9 s, sundering_strike | 2.6 s, shield_rush | 2.5 s, shield_rush |
| Reaper | 1.5 s, sundering_strike | 1.9 s, cleave | 1.9 s, cleave |
| Muster | 3.1 s, sundering_strike | 3.3 s, cleave | 3.4 s, cleave |
| Shield and Drum | 2.4 s, sundering_strike | 2.4 s, sundering_strike | 4.6 s, hold_the_line |
| lane_warden | 1.9 s, blast_shot | 2.4 s, piercing_shot | 2.3 s, piercing_shot |
| in_and_out | 1.2 s, twin_cut | 1.3 s, twin_cut | 1.3 s, twin_cut |
| powder_and_wire | 2.1 s, blast_shot | 2.1 s, piercing_shot | 2.1 s, piercing_shot |
| bog_thief | 1.1 s, twin_cut | 1.1 s, twin_cut | 1.1 s, twin_cut |
| long_burn | 3.0 s, fireball | 2.9 s, fireball | 2.9 s, fireball |
| icebreaker | 2.9 s, fireball | 2.7 s, fireball | 2.7 s, fireball |
| stormglass | 1.3 s, spark_lash | 1.2 s, spark_lash | 1.2 s, spark_lash |
| flint_and_steel | 1.4 s, spark_lash | 1.5 s, spark_lash | 1.4 s, spark_lash |

### What a normal mob's life is worth in skill damage

Life ÷ (Skill Power × the average hero's attribute and spell damage bonus), before crit. Compare it with the % SP in a card or combo.

| Weapon | SP, level 1 | Level 1 | Level 10 | Level 20 | Level 30 | Level 45 | Level 60 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| sparth | 18.0 | 444% | 597% | 701% | 897% | 896% | 1129% |
| axe_targe | 17.1 | 469% | 631% | 740% | 947% | 946% | 1191% |
| bow | 15.6 | 513% | 689% | 809% | 1035% | 1034% | 1302% |
| skeans | 14.4 | 556% | 747% | 876% | 1122% | 1120% | 1411% |
| staff | 13.2 | 566% | 747% | 851% | 1071% | 1051% | 1296% |
| wand_focus | 10.3 | 727% | 958% | 1092% | 1374% | 1348% | 1662% |

### Chaser hits survived, level 60: gear alone / with its tree and bar

A pack puts about 50% of its hits on the targe's side (an assumption); a doorway puts all of them there. Only Block cares.

| Build | Weapon | Average gear, Physical, 50% from the front | Average gear, 40% elemental, 50% from the front | Average gear, Physical, 100% from the front | Average gear, 40% elemental, 100% from the front | Great gear, Physical, 50% from the front | Great gear, 40% elemental, 50% from the front | Life healed in 20 s |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Gatekeeper | axe_targe | 18 / 25 | 17 / 25 | 20 / 34 | 20 / 33 | 39 / 57 | 33 / 47 | 12% |
| Reaper | sparth | 16 / 20 | 16 / 20 | 16 / 20 | 16 / 20 | 35 / 45 | 29 / 38 | 20% |
| Muster | sparth | 16 / 21 | 16 / 21 | 16 / 21 | 16 / 21 | 35 / 47 | 29 / 39 | 9% |
| Shield and Drum | axe_targe | 18 / 28 | 17 / 27 | 20 / 37 | 20 / 35 | 39 / 62 | 33 / 51 | 12% |
| lane_warden | bow | 14 / 16 | 16 / 18 | 14 / 16 | 16 / 18 | 31 / 35 | 39 / 43 | 0% |
| in_and_out | skeans | 14 / 17 | 16 / 19 | 14 / 17 | 16 / 19 | 31 / 40 | 39 / 49 | 0% |
| powder_and_wire | bow | 14 / 16 | 16 / 18 | 14 / 16 | 16 / 18 | 31 / 35 | 39 / 43 | 0% |
| bog_thief | skeans | 14 / 17 | 16 / 19 | 14 / 17 | 16 / 19 | 31 / 40 | 39 / 49 | 0% |
| long_burn | staff | 13 / 16 | 14 / 19 | 13 / 16 | 14 / 19 | 23 / 27 | 28 / 34 | 36% |
| icebreaker | staff | 13 / 15 | 14 / 17 | 13 / 15 | 14 / 17 | 23 / 28 | 28 / 35 | 0% |
| stormglass | wand_focus | 13 / 17 | 15 / 20 | 13 / 17 | 15 / 20 | 25 / 29 | 30 / 36 | 36% |
| flint_and_steel | wand_focus | 13 / 17 | 15 / 20 | 13 / 17 | 15 / 20 | 25 / 29 | 30 / 36 | 36% |

### What narrows the targe's lead: safest build ÷ weakest, level 60, gear alone / with tree and bar

Goals: 1.4 / 2.0 in average gear, 1.6 / 2.3 in great gear.

| Change to the targe | Average gear, Physical, 50% front | Average gear, act 4 mix, 50% front | Average gear, Physical, 100% front | Great gear, Physical, 50% front |
| --- | --- | --- | --- | --- |
| Block, no Armor (decided) | 1.40 / 1.82 | 1.20 / 1.55 | 1.60 / 2.44 | 1.72 / 2.27 |
| With its old Armor | 1.60 / 2.09 | 1.30 / 1.68 | 1.83 / 2.81 | 1.96 / 2.58 |
| Half of its old Armor | 1.50 / 1.96 | 1.25 / 1.62 | 1.71 / 2.63 | 1.84 / 2.43 |
| A blocked hit loses 50%, not 70% | 1.35 / 1.70 | 1.17 / 1.45 | 1.49 / 2.08 | 1.68 / 2.13 |
| Hold the Line up half as often | 1.40 / 1.73 | 1.20 / 1.48 | 1.60 / 2.15 | 1.72 / 2.16 |
| Its old Armor and no Block at all | 1.42 / 1.58 | 1.16 / 1.30 | 1.42 / 1.58 | 1.74 / 1.95 |

### The same by act, average gear alone: hits survived by targe, Sparth and the weakest kit, then safest ÷ weakest

50% of the hits from the front. #149's limit of 1.4 is for the act's own mix, first row of each pair.

| Change to the targe | Act 1, level 8 | Act 2, level 23 | Act 3, level 38 | Act 4, level 53 |
| --- | --- | --- | --- | --- |
| Block, no Armor (decided), the act's mix | 20.3, 18.3, 14.7: 1.38 | 19.1, 17.2, 14.4: 1.33 | 17.4, 15.6, 14.1: 1.23 | 17.2, 15.5, 14.3: 1.20 |
| Block, no Armor (decided), Physical only | 21.1, 19.0, 14.4: 1.47 | 20.2, 18.1, 13.4: 1.51 | 18.5, 16.5, 12.9: 1.44 | 18.0, 16.0, 12.7: 1.42 |
| With its old Armor, the act's mix | 23.3, 18.3, 14.7: 1.58 | 21.3, 17.2, 14.4: 1.48 | 18.9, 15.6, 14.1: 1.34 | 18.7, 15.5, 14.3: 1.30 |
| With its old Armor, Physical only | 24.8, 19.0, 14.4: 1.72 | 23.6, 18.1, 13.4: 1.76 | 21.3, 16.5, 12.9: 1.66 | 20.7, 16.0, 12.7: 1.64 |

### How much rests on the front share: average gear, Physical, level 60, gear alone / with tree and bar

| Change to the targe | 33% front | 50% front | 60% front | 70% front | 100% front |
| --- | --- | --- | --- | --- | --- |
| Block, no Armor (decided) | 1.34 / 1.67 | 1.40 / 1.82 | 1.43 / 1.92 | 1.47 / 2.03 | 1.60 / 2.44 |
| With its old Armor | 1.53 / 1.92 | 1.60 / 2.09 | 1.64 / 2.20 | 1.68 / 2.33 | 1.83 / 2.81 |

### Fighting without moving: life left after the usual pack, and the pack size that kills

Chasers in reach from the start, each swinging every 1.6 s until it dies. Average gear, tree and bar, the act's elemental share. No walking and no class dodge. 50% of the hits come from the front. Averages, no dice.

| Build | Act 1, level 8, usual 3 | Act 2, level 23, usual 3.25 | Act 3, level 38, usual 3.5 | Act 4, level 53, usual 4 |
| --- | --- | --- | --- | --- |
| Gatekeeper | 69%, 7 | 70%, 7 | 61%, 7 | 59%, 7 |
| Reaper | 68%, 7 | 65%, 8 | 65%, 8 | 69%, 8 |
| Muster | 86%, 9 | 88%, 8 | 63%, 7 | 55%, 7 |
| Shield and Drum | 68%, 6 | 70%, 7 | 67%, 8 | 66%, 8 |
| lane_warden | 59%, 6 | 73%, 6 | 62%, 7 | 64%, 8 |
| in_and_out | 70%, 6 | 70%, 6 | 56%, 6 | 52%, 7 |
| powder_and_wire | 69%, 6 | 70%, 7 | 48%, 6 | 52%, 6 |
| bog_thief | 71%, 7 | 72%, 7 | 57%, 6 | 51%, 7 |
| long_burn | 56%, 5 | 59%, 5 | 35%, 5 | 23%, 5 |
| icebreaker | 59%, 5 | 66%, 5 | 50%, 5 | 38%, 5 |
| stormglass | 94%, 6 | 98%, 7 | 73%, 7 | 65%, 7 |
| flint_and_steel | 74%, 5 | 92%, 7 | 78%, 7 | 63%, 7 |

### The harder pack: fights won standing still / moving, 3 hit at most (life left) / moving, 2 at most / clumsy, 3 at most

#149's `hard_pack`, two of them bruisers with 10% more life, 1000 fights a cell. Standing, a skill hits as many as its table says. The moving hero is #149's: attacks 70% of the time, avoids 80% of slams (clumsy 70%) and 50% (Warrior) or 70% of other swings. Life left counts a loss as 0. #149 lets every attack hit three; here three is the most, and a shot still hits one.

| Build | Act 1, level 8, 6 attackers | Act 2, level 23, 7 attackers | Act 3, level 38, 7 attackers | Act 4, level 53, 7 attackers |
| --- | --- | --- | --- | --- |
| Gatekeeper | 1% / 100% (71%) / 100% / 97% | 0% / 98% (61%) / 94% / 93% | 6% / 100% (73%) / 99% / 98% | 7% / 100% (72%) / 98% / 96% |
| Reaper | 0% / 97% (54%) / 96% / 88% | 0% / 96% (51%) / 83% / 82% | 0% / 95% (51%) / 88% / 83% | 0% / 92% (43%) / 80% / 77% |
| Muster | 0% / 100% (67%) / 99% / 97% | 0% / 99% (60%) / 95% / 93% | 0% / 99% (56%) / 96% / 96% | 0% / 98% (54%) / 94% / 91% |
| Shield and Drum | 0% / 97% (59%) / 97% / 87% | 0% / 99% (62%) / 94% / 92% | 0% / 99% (59%) / 92% / 94% | 4% / 100% (71%) / 98% / 98% |
| lane_warden | 0% / 88% (51%) / 85% / 64% | 0% / 93% (55%) / 83% / 71% | 0% / 95% (58%) / 84% / 79% | 0% / 96% (62%) / 88% / 86% |
| in_and_out | 0% / 96% (56%) / 94% / 81% | 0% / 90% (48%) / 87% / 69% | 0% / 90% (50%) / 88% / 70% | 0% / 94% (56%) / 87% / 77% |
| powder_and_wire | 0% / 88% (50%) / 83% / 64% | 0% / 95% (64%) / 89% / 74% | 0% / 90% (51%) / 76% / 67% | 0% / 97% (65%) / 84% / 85% |
| bog_thief | 0% / 98% (61%) / 97% / 88% | 0% / 94% (55%) / 92% / 82% | 0% / 89% (47%) / 86% / 69% | 0% / 91% (49%) / 87% / 71% |
| long_burn | 0% / 96% (73%) / 86% / 83% | 0% / 97% (84%) / 91% / 87% | 0% / 98% (88%) / 93% / 91% | 0% / 98% (85%) / 93% / 92% |
| icebreaker | 0% / 97% (76%) / 88% / 84% | 0% / 94% (66%) / 82% / 78% | 0% / 99% (81%) / 95% / 94% | 3% / 99% (84%) / 96% / 96% |
| stormglass | 0% / 99% (85%) / 99% / 96% | 0% / 99% (82%) / 96% / 95% | 0% / 98% (80%) / 93% / 92% | 0% / 100% (93%) / 99% / 99% |
| flint_and_steel | 0% / 98% (84%) / 97% / 92% | 0% / 98% (77%) / 90% / 89% | 0% / 99% (90%) / 96% / 94% | 0% / 100% (95%) / 99% / 99% |

### What the moving result rests on: cases under 85%, and the lowest

Moving, 3 hit at most. Frozen seconds are taken off the end of a mob's life, so the last row flatters Frost a little.

| Change | Warrior | Ranger | Mage |
| --- | --- | --- | --- |
| As above | 0 of 16, Reaper act 4 92% | 0 of 16, lane_warden act 1 88% | 0 of 16, icebreaker act 2 94% |
| Avoids 10 points fewer swings | 1 of 16, Reaper act 4 84% | 6 of 16, powder_and_wire act 3 82% | 1 of 16, icebreaker act 2 84% |
| Avoids 10 points more swings | 0 of 16, Reaper act 4 98% | 0 of 16, powder_and_wire act 1 93% | 0 of 16, icebreaker act 1 98% |
| A Frozen mob does not swing | 0 of 16, Reaper act 4 92% | 0 of 16, lane_warden act 1 88% | 0 of 16, long_burn act 1 96% |
| Capstones still on cooldown | 0 of 16, Muster act 4 94% | 1 of 16, powder_and_wire act 3 81% | 0 of 16, icebreaker act 2 94% |

### Standing in the harder pack behind a targe: fights won in acts 1 / 2 / 3 / 4

50% is the assumption used everywhere, 33% an even ring, 100% a doorway.

| Case | Gatekeeper | Shield and Drum |
| --- | --- | --- |
| Block, no Armor (decided), 33% front | 0% / 0% / 1% / 2% | 0% / 0% / 0% / 0% |
| Block, no Armor (decided), 50% front | 1% / 0% / 6% / 7% | 0% / 0% / 0% / 4% |
| Block, no Armor (decided), 100% front | 30% / 24% / 60% / 68% | 0% / 19% / 29% / 58% |
| With its old Armor, 33% front | 0% / 0% / 3% / 4% | 0% / 0% / 0% / 2% |
| With its old Armor, 50% front | 4% / 1% / 11% / 17% | 0% / 1% / 2% / 8% |
| With its old Armor, 100% front | 61% / 47% / 76% / 81% | 3% / 40% / 49% / 74% |

### Damage left against special enemies, level 60, one target

Veiled: 30% more to chew through. No rotation leaves the 4 s gap that refills the barrier, so it is the same for all while in reach.

| Build | Armoured | Nimble | Resistant to the build's main element | Veiled |
| --- | --- | --- | --- | --- |
| Gatekeeper | 68% | 88% | 100% | 77% |
| Reaper | 70% | 90% | 100% | 77% |
| Muster | 67% | 89% | 100% | 77% |
| Shield and Drum | 70% | 87% | 100% | 77% |
| lane_warden | 68% | 88% | 94% | 77% |
| in_and_out | 61% | 85% | 95% | 77% |
| powder_and_wire | 77% | 87% | 93% | 77% |
| bog_thief | 64% | 87% | 95% | 77% |
| long_burn | 86% | 90% | 73% | 77% |
| icebreaker | 87% | 94% | 84% | 77% |
| stormglass | 91% | 91% | 85% | 77% |
| flint_and_steel | 92% | 88% | 78% | 77% |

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
| Gatekeeper | hold_the_line | +21% / +5% | +3% / -4% |
| Reaper | headlong | +19% / +6% | +4% / -9% |
| Muster | gallowglass_charge | +17% / +13% | -2% / -16% |
| Shield and Drum | hold_the_line | +22% / +9% | -4% / -8% |
| lane_warden | beacon_arrow | +6% / +3% |  |
| in_and_out | knife_in_the_dark | +6% / +2% |  |
| powder_and_wire | wreckers_gambit | +10% / +2% |  |
| bog_thief | cutthroat_step | +3% / -5% |  |

### What the results rest on: change in class index, level 60

Largest first.

| Assumption changed | Boss: Warrior / Ranger / Mage | Pack: Warrior / Ranger / Mage |
| --- | --- | --- |
| Basics hit one enemy only | +0 / +0 / +0 | -12 / +7 / +5 |
| Warriors attack 85% of the time, others all | -10 / +5 / +5 | -11 / +5 / +6 |
| No Momentum | -10 / +5 / +5 | -11 / +5 / +6 |
| Mage spell damage on gear not halved (#155) | -5 / -5 / +10 | -5 / -4 / +10 |
| Light weapons' skill time paid at their real basic damage | +2 / -5 / +4 | -0 / -4 / +4 |
| No Steady Aim | +2 / -5 / +3 | +2 / -3 / +2 |
| Mage bursts (Shatter, Overload, Whin Fire) hit one enemy | +0 / +0 / +0 | +1 / +1 / -2 |
| Steady Aim always full | -1 / +2 / -1 | -1 / +1 / -1 |
| Skill recovery cancelled into the next skill | +1 / -2 / +1 | +1 / -1 / -0 |
| Great gear | -0 / +0 / -0 | -0 / +0 / -0 |
<!-- report:end -->
## What the review changed

The enemy type with a barrier is now called **Veiled** (PROPOSED). Its old name was the word M replaced with Ember-Lit on gear. Story has the last word on it.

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

Class index, original draft → now with #149's average hero (in brackets: Mage gear not halved). The draft was measured on older gear assumptions, so it is not like for like.

| Level | Boss: Warrior | Ranger | Mage | Pack: Warrior | Ranger | Mage |
| --- | --- | --- | --- | --- | --- | --- |
| 10 | 114 → 102 (99) | 95 → 106 (103) | 91 → 92 (97) | 131 → 114 (111) | 76 → 94 (92) | 93 → 91 (96) |
| 30 | 117 → 104 (100) | 93 → 102 (98) | 90 → 94 (102) | 122 → 111 (107) | 79 → 89 (86) | 99 → 100 (108) |
| 60 | 100 → 94 (89) | 94 → 100 (95) | 106 → 106 (115) | 117 → 104 (99) | 80 → 91 (87) | 104 → 105 (114) |
| 100 | 96 → 88 (82) | 90 → 92 (86) | 114 → 119 (133) | 115 → 99 (92) | 75 → 81 (75) | 110 → 120 (133) |

| Number | Original → now | Why |
| --- | --- | --- |
| Skill Power factor, staff / wand + focus | 1.00 / 1.60 → 1.10 / 1.47 | Early levels, where Mage gear has little spell damage |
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
| Paid in Iron (29 Dec) | 0.6 / 0.8 / 1.0 → 0.3 / 0.4 / 0.5% of life a blocked hit | Gatekeeper won 14 and 18% of harder packs standing still, limit 10 |
| The Last Gate (29 Dec) | 600 → 500% SP with six blocks | Same |
| Rime Ward (29 Dec) | 10 → 20 becomes 15 → 30% less damage taken | Icebreaker lasted least of all builds; Muster outlasted it 1.45 times, limit 1.4 |
| "Strongest" Bleed or Ignite | Highest rate → most damage left | #149 |
| Bonus damage over time | Added to the other bonuses → multiplies the damage over time | #149; worth more to Fire |

## Running it again

```
python3 tools/design/skill_sim.py --check    # rules, builds, wording, and whether this page is current
python3 tools/design/skill_sim.py --report   # the tables above
python3 tools/design/skill_sim.py --write    # puts them into this page
```

Change a number in a class file's sim table and in its card, run `--write`, then `--check`. The assumptions are at the top of `skill_sim.py`; `skill_fight.py` holds the fight and `skill_data.py` the constants, and `skill_rules.py` reads #149's hero, mobs and targets from `data/balance/fundamentals.json`, so there is no second copy. The check does not compare the numbers in a card with its row. The text above the report is written by hand; the check compares three of its tables with the report (the nine trees, the skill budget without its difference row, and what the targe's lead comes from), not the sentences.

## Where the model is weak

- Nobody moves. The Warrior's boss index falls by 10 points if he attacks only 85% of the time, the likeliest error here. The Song too assumes that hits never stop.
- Hand axe, skeans and wand are assumed to grow like #149's two-handed weapons, and the average hero's crit and speed are given to every class.
- Uptimes of positional passives (The Blind Side, Hawk on the Rath, Held Breath, Lone Tree) are guesses. Bulwark's blocks follow from an assumed boss hit every 2.5 s, which #149 does not state.
- How many of a pack a shape hits is an estimate, and packs stand still and tight.
- Nobody saves a big skill for Blood Up or Called Stroke, and Storm's weakness, a broken Barrier, is only an uptime.
- Traps always catch their target, and Wrecker's Gambit always has three traps out.
- The rotation is greedy. Small changes can flip its order and move a single build by a few points.
- The survival table counts chaser hits only, one a second. The targe gives no Armor; the Barrier of the focus is read from spec 0005. Half of a pack's hits come from the front 120°, an assumption (`FRONT` in `skill_sim.py`) until the test floor can count them. Bulwark's damage still assumes enough frontal hits to fill Hold the Line and keep Answering Edge up, so on a surrounded hero it reads a little high.
- In the tables on fighting without moving and on the harder pack, a defence works at its average uptime from the first second, no skill hits more than five enemies, and every chaser reaches the hero, bow or not.

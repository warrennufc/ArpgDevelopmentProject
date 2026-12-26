# Skill trees: balance

Owner: Design · Status: **PROPOSED**. Every number comes from a simulation, none from play. Rules and targets: [README.md](README.md). The average hero, mob life and time bands are those of the core fundamentals, PR #149, also PROPOSED.

**The class targets rest on one change to spec 0005: half the spell damage on Mage gear.** #149's average hero already assumes it (+33% at level 60, PROPOSED); spec 0005 (PR #51) still gives +65%. The trees are tuned for the half. With 0005 as written the Mage is 19% ahead on level 60 bosses.

## The nine trees side by side

For the build that leads with the tree, level 60, average gear. 100 is the mean of the three classes. Boss and pack: #149's average hero, in brackets with spec 0005's Mage gear as written. "Skill budget" is the full rotation ÷ #149's plain basic attack; its goal is 2.6.

| Class | Tree (build) | Role | Boss | Pack | Skill budget | Hits survived | Control | Range | Mobility | Weakness |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Warrior | Bulwark (Gatekeeper) | Holds the front, answers blows | 84 (80) | 84 (79) | 2.16 | 30, or 41 with every hit in front | Stagger, pull | 2.5 m | Shield Rush 7 m, Leap | Hits from behind, slow on wide packs |
| Warrior | Ravager (Reaper) | Clears packs | 93 (88) | 122 (115) | 2.38 | 20 | Knock-through only | 2.5 m | Headlong 8 m, Leap | No block, long commitments |
| Warrior | Warcry (Muster) | Burst windows | 95 (90) | 111 (105) | 2.44 | 21 | Stagger, cower, flee, weaker enemies | 2.5 m, shouts 4 to 6 m | Charge 8 m, Leap | Flat between shouts |
| Ranger | Hunter (Lane Warden) | Long-range single target | 106 (100) | 99 (93) | 2.88 | 16 | Root, slow | 12 to 14 m | Dash, shoots on the run | Packs before level 30, being surrounded |
| Ranger | Rogue (In and Out) | Takes one enemy apart | 95 (90) | 87 (82) | 2.59 | 17 | None but hiding | 1.3 m | Step 6 m and back, Dash | Armour, packs |
| Ranger | Saboteur (Powder and Wire) | Prepares ground | 103 (97) | 88 (83) | 2.79 | 16 | Root, slow, gather, push | 10 m | Dash | Bosses at level 30, drops without warning |
| Mage | Fire (Long Burn) | Lasting ground damage | 108 (119) | 107 (117) | 2.79 | 17 | None | 9 to 12 m | Blink | One Fire-resistant enemy |
| Mage | Frost (Icebreaker) | Control and protection | 109 (121) | 84 (94) | 2.80 | 15 | Slow, Freeze | 12 m, Hoar Ring 5 m | Blink | Lowest Mage pack damage |
| Mage | Storm (Stormglass) | Chains and reactions | 104 (116) | 120 (134) | 2.68 | 18 | Short Stun | 9 to 12 m | Blink | Constant pressure on the Barrier |

## The skill budget against #149

**What is measured.** Damage per second of the full rotation on one target, divided by that of a plain basic attack with the class's two-handed weapon. Level, gear quality and attributes are the same in both. Passives, buffs, capstones, Momentum and Steady Aim count only in the rotation, because #149's basic attack has none of them. This is the number its mob life rests on.

| Level | 1 | 15 | 30 | 45 | 60 | 100 (parked) |
| --- | --- | --- | --- | --- | --- | --- |
| Warrior | 1.54 | 1.83 | 2.40 | 2.31 | 2.36 | 2.25 |
| Ranger | 1.22 | 2.07 | 2.55 | 2.57 | 2.71 | 2.54 |
| Mage | 1.24 | 1.85 | 2.39 | 2.51 | 2.77 | 2.90 |
| **Mean** | **1.34** | **1.92** | **2.45** | **2.46** | **2.61** | **2.56** |
| #149 | 1.30 | 1.90 | 2.45 | 2.50 | 2.60 | 2.60 |
| Difference | +3% | +1% | 0% | −1% | +1% | −1% |

**The two agree, because #149 took its row from these trees.** So the match shows that both pages describe the same hero, not that the numbers are right. Only the Warrior at level 1 is outside ±15% (1.54 against 1.3), because Momentum starts at once.

A hero climbs in a curve: one skill at level 1, four by level 10, five with a capstone at 30. After that the bar is full, and points add variety more than damage. #149's mob life follows the same curve, +5% a level to 30 and then +2% to 60.

**Kill times.** All twelve builds are inside #149's bands in all four acts, for mobs and bosses, except one act 1 mob: Muster at 2.3 s against 2.4. The means are 2.6 to 2.7 s a mob and 76 to 78 s a boss. The boss takes 85% of every damage type. #149 also ran its own simulation with these values and reports that all its targets hold; it uses the average rotation, not the single trees.

## What the numbers say

- **The classes are level at 10, 30 and 60:** bosses 91 to 108, packs 88 to 115. The tightest are the Mage at level 10 (91 on a boss) and the Warrior at level 10 (115 on a pack, right on the limit).
- **With spec 0005 as written the Mage is ahead because of gear, not trees.** Only the Mage gets extra damage from gear: +28% at level 15, +65% at 60, +140% at 100, twice what #149 assumes. Tuning the trees down to the full bonus would sink the Mage at level 10, already the lowest class on bosses there.
- **Early packs belong to the Warrior.** The Sparth's basic attack hits everything in its arc (spec 0002, decided) while an arrow stops at the first body. Cleave and Reaper's Spin are priced under budget for it, the Ranger's pack skills over it.
- **Great gear no longer deletes a pack in one press.** A level 60 pack takes 2 to 5 s in great gear, and an act 4 pack 3 to 9 s in average gear. Single mobs in great gear die in 1 to 2 s.
- **Every build hits groups by act 4.** At level 45 the slowest presses a skill that hits two or more every 3.4 s. At level 60 it is Shield and Drum, every 4.6 s, and it leans on Hold the Line.
- **The core skill is still the best boss button** for builds that leave it off the bar: +5 to +21% on a boss, −5 to +14% on a pack. That is fine for a swap before a boss, but Muster gains on both by dropping Gallowglass Charge, so that bar pays for its mobility. In place of Battle Shout the core changes −6 to +5% on a boss and loses 5 to 15% on a pack.
- **Special enemies.** Armoured ones take 30 to 33% off a Warrior and 23 to 39% off a Ranger, Resistant ones 15 to 27% off a Mage. The Mage has the easiest special enemies.

## Targets missed

1. **With spec 0005's Mage gear as written:** Mage 119 on level 60 bosses (limit 110) and 117 on packs (115), Ranger 84 on level 30 packs (85). Three Mage builds also kill act 2 mobs too quickly.
2. **Skill budget at level 1** for the Warrior: 1.54 against 1.3, 18% over.
3. **One kill time:** Muster takes 2.3 s for an act 1 mob, against 2.4.
4. **Level 1 kill times:** 2.4 s with the Sparth and 4.2 s with wand + focus, against 2.5 to 4 s.
5. **Level 10 packs:** Muster 4.3 s against 5 s. Walking up to the pack is left out.
6. **Hits survived.** The targe hero lasts too long; causes and the proposed fix are [below](#why-the-targe-lasts-too-long).
   - *Gear alone:* the targe lasts 1.60 times as long as the staff Mage in act 1 and 1.42 in act 2, against a limit of 1.4. Acts 3 and 4 pass. Great gear at level 60: 1.96, against 1.6.
   - *With tree and bar, no targe:* Muster is 1.42 times Icebreaker, just over 1.4. Great gear 1.73, against 1.6.
   - *With the targe's own tree:* Shield and Drum is 2.19 times Icebreaker, against a PROPOSED 2.0. Great gear 2.67, against 2.3.
   - The level 60 figures are for Physical hits, the harshest case. Range, Blink and Freeze are not in them, so the Mage is safer than they say.
7. **Single trees, not covered by a target:** Reaper's 122 and Stormglass's 120 on packs, against 84 for Bulwark and Icebreaker. Stormglass is at 134 with spec 0005 as written. Hunter's level 10 pack is 76. Saboteur passes at level 30 by one point (86%).
8. **Level 100** misses the class targets (Mage 122). #149 parks levels 61 to 100, and so do we.
9. **Fighting without moving wins.** Every build beats the usual pack in every act from one spot, with 38% life or more left (#149, risk 9). It takes 5 to 8 chasers in act 1 and 6 to 9 in act 4 to kill the hero. Pack size is the lever, not these trees: M approved harder packs on 26 December, and #149 builds them (6 or 7 attackers, two of them bruisers). They [punish standing still](#the-harder-pack).
10. **The harder pack, #149's targets for each build.**
    - *Standing still:* 45 of 48 cases lose, as they should. Three targe cases win more than the 10% allowed: Gatekeeper in acts 3 and 4 (21 and 31%) and Shield and Drum in act 4 (14%).
    - *Moving, three hit at most:* 6 of 48 cases win less than 90%, all between 82 and 90%: four Ranger builds, Icebreaker and Reaper. The lowest is Lane Warden in act 1.
    - *Clumsy:* 2 of 48 are under 65%, both the Ranger's: Lane Warden in act 1 (57%) and In and Out in act 2 (63%).
    - Moving with two hit at most is met everywhere.

## The harder pack

M's decision of 26 December: standing still must be punished. #149's `hard_pack` was tested there with one average hero per class. Here it meets the twelve builds, with their real kill order, defences, heals, buffs and capstones.

1. **It works.** From one spot, no build without a targe wins more than 7% of its fights in any act.
2. **The exception is the targe again.** With [Block and no Armor](#why-the-targe-lasts-too-long), Shield and Drum drops to 6% and Gatekeeper to 12% in act 3 and 18% in act 4. That is a second reason for the change, but it does not close the gap alone. What is left is The Last Gate, whose blow lands on a full pack: while it is on cooldown, Gatekeeper wins 1% in act 4 instead of 31%. With every hit in front, as in a doorway, Gatekeeper wins 84% in act 4 even after the change. A shield should shine there, so a zone should not put every harder pack behind a door.
3. **Moving wins with every class.** Averaged over a class's four builds and act by act, the Warrior wins 96 to 99%, the Mage 95 to 99% and the Ranger 90 to 95%.
4. **The Ranger has the least room.** Slams ignore Dodge (M's decision), so the two bruisers skip the Ranger's only defence, and with the capstone on cooldown 7 of 16 Ranger cases miss the goal instead of 4. Lane Warden in act 1 is the known weak spot of the Hunter: packs before level 30.

**PROPOSED: change no number yet.** The Ranger's result rests on one guess, that a moving hero avoids 70% of ordinary swings. At 80% only 1 of 16 cases misses; at 60%, 12 do. QA can count it on the test floor: swings started within reach, against swings that land. If the 70% holds, raise the Hunter's early pack damage first, and leave the bruisers and Dodge alone.

**Not in this model:** Freeze, Stagger, Root and slows stop no swing, which undersells Icebreaker, Muster and the Saboteur; with Freeze counted, no Mage case misses. The class dodge is only part of the avoided share, and The Last Gate's 6 s of not dying is left out. Heals are spread evenly over the fight. Every mob reaches the hero, bow or not. And mobs must keep swinging while they are hit, the "wind-up holds its ground" rule PROPOSED on #42; without it, standing still wins again.

## Why the targe lasts too long

PROPOSED, for spec 0005 (PR #51) and Gameplay. The report below has the tables.

**Two causes, and one error of ours.** Earlier drafts counted every hit in a pack as coming from the front, but Block only covers the front 120°. Three to five chasers evenly round the hero put 20 to 33% of their hits there; the same chasers side by side in front of the hero put 60 to 100% there. We now count half, which brings the lead with a tree from 3.00 to 2.19. The rest comes from Armor and Block together. Level 60, average gear, Physical hits:

| Take away | Gear alone (goal 1.4) | With tree (goal 2.0) |
| --- | --- | --- |
| Nothing | 1.56 | 2.19 |
| The targe's Armor | 1.36 | 1.91 |
| All Block, by chance and by skill | 1.38 | 1.62 |

With a tree, Block matters more than Armor. But Block is what a targe is for, and Bulwark is built on it. The Armor is a second chest piece that nobody reads as the shield's job.

**Recommended: the targe gives Block and no Armor.**

1. Short of removing Block, it is the only single change that meets both average-gear goals. Halving the Armor, a weaker block (50% instead of 70%) or half as much Hold the Line each leave gear alone at 1.46 or more.
2. With each act's own hits, gear alone meets #149's limit of 1.4 in the middle of every act: 1.39, 1.28, 1.20 and 1.18, instead of 1.60, 1.42, 1.31 and 1.28.
3. The targe is still worth holding: 18.4 hits against the Sparth's 16.6 in act 1 before any skill, and 26 to 28 against 20 to 21 at level 60 with a tree.
4. **Both Armor mods leave the targe** in spec 0005: "+# Armor" and "% increased Armor (this item)". Otherwise a good-rare targe would still add 9% of a good-rare kit. Its other mods stay, "+#% Chance to Block" first of all.
5. **Weight of the Targe moves with it.** It is full at 50% Armor reduction, and without the targe's Armor an average hero has 41% at level 60 (4.2 reference hits). It would give 0.25 / 0.5 / 0.75% bonus damage per 1%, still 30% at most, so it is full at 40%. Bulwark's level 60 damage then stays as simulated.

**How sure this is.** It rests on the front share. Against Physical hits at level 60 the change holds while up to 60% of hits come from the front; at 70% it misses both goals (1.44 and 2.14). Pure Physical hits in acts 1 and 2 also miss slightly, at 1.43 and 1.45. QA can measure the share on the test floor by counting hits in the front 120° against three to five chasers.

**Still open after the change:**

- **Great gear** misses: 1.72 against 1.6 for gear alone, and 2.35 against 2.3 with a tree. Block and the Mage's smaller Barrier both play a part.
- **Without a targe,** Muster against Icebreaker stays at 1.42, and 1.73 in great gear.
- **Shield and Drum pays too little.** It is the build that lasts longest, and at 97 on a boss it also edges out Muster (95) and Reaper (93). It does pay on packs: 93, against 111 and 122. That needs its own pass over Warcry.
- **A doorway,** where every hit is in front, still gives 2.61 with a tree, down from 3.00. A shield should shine there, so no goal is set.
- **Bosses are not modelled.** One boss hits only from the front, harder and less often, and each sure block then stops a larger share of its hits.

**The goal of 2.0 is new.** #149's limit of 1.4 covers gear. These pages had stretched it over trees too, which no defence tree worth taking can meet. PROPOSED: gear alone stays at 1.4 (1.6 in great gear), and so does every build without a targe. A targe build may last 2.0 times as long as the weakest (2.3 in great gear, the same step up), because it should pay in damage. Gatekeeper does: 84 on bosses and 84 on packs, against 95 for Muster on bosses and 122 for Reaper on packs.

## The report

<!-- report:start -->
### Class index by level

100 = mean of the three classes, average gear. First with spec 0005's spell damage on Mage gear as it is written, then in bold with #149's hero, who has half of it, the case these trees are tuned for.

| Class | Fight | Level 10 | Level 30 | Level 60 | Level 100 |
| --- | --- | --- | --- | --- | --- |
| Warrior | boss | 100 / **103** | 97 / **102** | 87 / **92** | 78 / **86** |
| Ranger | boss | 104 / **106** | 96 / **101** | 94 / **100** | 83 / **92** |
| Mage | boss | 96 / **91** | 106 / **97** | 119 / **108** | 138 / **122** |
| Warrior | pack | 112 / **115** | 104 / **109** | 97 / **103** | 89 / **98** |
| Ranger | pack | 93 / **95** | 84 / **88** | 86 / **91** | 72 / **79** |
| Mage | pack | 95 / **91** | 112 / **102** | 117 / **106** | 138 / **122** |

### Targets

| Target | Result | Worst case | With spec 0005's Mage gear as written |
| --- | --- | --- | --- |
| Boss damage per second, level 10: classes within ±10% | met | mage 91 | mage 96 |
| Boss damage per second, level 30: classes within ±10% | met | mage 97 | mage 106 |
| Boss damage per second, level 60: classes within ±10% | met | mage 108 | mage 119, **missed** |
| Boss damage per second, level 100: classes within ±10% | **missed** | mage 122 | mage 138, **missed** |
| Pack damage per second, level 10: classes within ±15% | met | warrior 115 | warrior 112 |
| Pack damage per second, level 30: classes within ±15% | met | ranger 88 | ranger 84, **missed** |
| Pack damage per second, level 60: classes within ±15% | met | ranger 91 | mage 117, **missed** |
| Pack damage per second, level 100: classes within ±15% | **missed** | mage 122 | mage 138, **missed** |
| Weakest tree on its better test, level 10: at least 85% of the strongest | met | Bulwark 91% |  |
| Weakest tree on its better test, level 30: at least 85% of the strongest | met | Saboteur 86% |  |
| Weakest tree on its better test, level 60: at least 85% of the strongest | met | Bulwark 88% |  |
| Weakest tree on its better test, level 100: at least 85% of the strongest | met | Rogue 91% |  |
| Split build against one tree, level 60: within 15% | met | Shield and Drum, boss +7% |  |
| Rotation ÷ basic attack, level 1: 1.3 ±15% (#149) | **missed** | mean 1.34; warrior 1.54 |  |
| Rotation ÷ basic attack, level 15: 1.9 ±15% (#149) | met | mean 1.92; ranger 2.07 |  |
| Rotation ÷ basic attack, level 30: 2.45 ±15% (#149) | met | mean 2.45; ranger 2.55 |  |
| Rotation ÷ basic attack, level 45: 2.5 ±15% (#149) | met | mean 2.46; warrior 2.31 |  |
| Rotation ÷ basic attack, level 60: 2.6 ±15% (#149) | met | mean 2.61; warrior 2.36 |  |
| Rotation ÷ basic attack, level 100: 2.6 ±15% (#149) | met | mean 2.56; warrior 2.25 |  |
| Level 1 mob, core and basics: 2.5 to 4 s | **missed** | 2.4 to 4.2 s |  |
| Act 1 normal mob: 2.4 to 3.5 s (#149) | **missed** | 2.3 to 2.9 s, 11 of 12 builds inside | 2.3 to 2.7 s, 11 of 12 builds inside, **missed** |
| Act 1 boss: 60 to 120 s (#149) | met | 69 to 85 s, 12 of 12 builds inside | 69 to 80 s, 12 of 12 builds inside |
| Act 2 normal mob: 2.4 to 3.5 s (#149) | met | 2.4 to 3.0 s, 12 of 12 builds inside | 2.1 to 2.9 s, 9 of 12 builds inside, **missed** |
| Act 2 boss: 60 to 120 s (#149) | met | 70 to 90 s, 12 of 12 builds inside | 64 to 84 s, 12 of 12 builds inside |
| Act 3 normal mob: 2.2 to 3.2 s (#149) | met | 2.4 to 3.0 s, 12 of 12 builds inside | 2.2 to 3.0 s, 12 of 12 builds inside |
| Act 3 boss: 60 to 120 s (#149) | met | 72 to 89 s, 12 of 12 builds inside | 66 to 89 s, 12 of 12 builds inside |
| Act 4 normal mob: 2 to 3 s (#149) | met | 2.3 to 3.0 s, 12 of 12 builds inside | 2.0 to 3.0 s, 12 of 12 builds inside |
| Act 4 boss: 60 to 150 s (#149) | met | 69 to 85 s, 12 of 12 builds inside | 59 to 85 s, 11 of 12 builds inside, **missed** |
| Pack of 5, level 10: 5 to 15 s | **missed** | Muster 4.3 s, lane_warden 9.1 s |  |
| Group skill at least every 6 s, levels 30 to 60 | met | all builds |  |
| Hits survived, average gear, with tree and bar, no targe: within 1.4 times | **missed** | 1.42 (Muster 21, icebreaker 15, Physical); 1.24 on the other mix |  |
| Hits survived, average gear, with tree and bar, targe builds too: within 2 times | **missed** | 2.19 (Shield and Drum 32, icebreaker 15, Physical); 1.79 on the other mix |  |
| Hits survived, great gear, gear alone, off-hands included: within 1.6 times | **missed** | 1.96 (Gatekeeper 45, long_burn 23, Physical); 1.38 on the other mix |  |
| Hits survived, great gear, with tree and bar, no targe: within 1.6 times | **missed** | 1.73 (Muster 47, icebreaker 27, Physical); 1.46 on the other mix |  |
| Hits survived, great gear, with tree and bar, targe builds too: within 2.3 times | **missed** | 2.67 (Shield and Drum 72, icebreaker 27, Physical); 1.74 on the other mix |  |
| Hits survived, average gear alone, off-hands included, middle of every act: within 1.4 times (#149) | **missed** | 1.60, 1.42, 1.31, 1.28 in acts 1 to 4 |  |
| Fighting the usual pack without moving loses (#149, risk 9) | **missed** | 48 of 48 cases win; it takes 5 to 8 chasers in act 1, 6 to 9 in act 4 |  |
| Harder pack won while moving, 3 hit at most: at least 90% (#149) | **missed** | lane_warden act 1 82%; 6 of 48 cases below |  |
| Harder pack won while moving, 2 hit at most: at least 50% (#149) | met | icebreaker act 2 72%; 0 of 48 cases below |  |
| Harder pack won while clumsy, 3 hit at most: at least 65% (#149) | **missed** | lane_warden act 1 57%; 2 of 48 cases below |  |
| Harder pack won standing still: 10% at most (#149) | **missed** | Gatekeeper act 4 31%; 3 of 48 cases above |  |

### Boss damage per second, 100 = mean of the three classes

One target that takes every damage type in full, 120 s, average gear.

| Build | Tree | Level 10 | Level 30 | Level 60 | Level 100 | 60, great gear | 60, spec 0005 as written |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | mean | **103** | **102** | **92** | **86** | **92** | **87** |
| **Ranger** | mean | **106** | **101** | **100** | **92** | **100** | **94** |
| **Mage** | mean | **91** | **97** | **108** | **122** | **107** | **119** |
| Gatekeeper | Bulwark | 97 | 97 | 84 | 85 | 84 | 80 |
| Reaper | Ravager | 104 | 102 | 93 | 81 | 93 | 88 |
| Muster | Warcry | 107 | 107 | 95 | 92 | 96 | 90 |
| Shield and Drum | Bulwark + Warcry |  |  | 97 |  | 96 | 91 |
| lane_warden | Hunter | 105 | 115 | 106 | 100 | 107 | 100 |
| in_and_out | Rogue | 115 | 104 | 95 | 88 | 96 | 90 |
| powder_and_wire | Saboteur | 99 | 91 | 103 | 95 | 103 | 97 |
| bog_thief | Rogue + Saboteur | 107 | 94 | 95 | 83 | 96 | 90 |
| long_burn | Fire | 90 | 99 | 108 | 120 | 108 | 119 |
| icebreaker | Frost | 90 | 96 | 109 | 133 | 109 | 121 |
| stormglass | Storm | 91 | 93 | 104 | 116 | 104 | 116 |
| flint_and_steel | Fire + Storm | 93 | 98 | 109 | 119 | 109 | 120 |

### Pack damage per second, 100 = mean of the three classes

Five enemies that never die, 120 s, average gear.

| Build | Tree | Level 10 | Level 30 | Level 60 | Level 100 | 60, great gear | 60, spec 0005 as written |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | mean | **115** | **109** | **103** | **98** | **102** | **97** |
| **Ranger** | mean | **95** | **88** | **91** | **79** | **92** | **86** |
| **Mage** | mean | **91** | **102** | **106** | **122** | **106** | **117** |
| Gatekeeper | Bulwark | 92 | 94 | 84 | 87 | 84 | 79 |
| Reaper | Ravager | 134 | 119 | 122 | 100 | 122 | 115 |
| Muster | Warcry | 118 | 115 | 111 | 108 | 111 | 105 |
| Shield and Drum | Bulwark + Warcry |  |  | 93 |  | 92 | 87 |
| lane_warden | Hunter | 76 | 95 | 99 | 84 | 99 | 93 |
| in_and_out | Rogue | 99 | 83 | 87 | 76 | 87 | 82 |
| powder_and_wire | Saboteur | 95 | 82 | 88 | 79 | 89 | 83 |
| bog_thief | Rogue + Saboteur | 109 | 93 | 91 | 79 | 92 | 86 |
| long_burn | Fire | 92 | 108 | 107 | 126 | 106 | 117 |
| icebreaker | Frost | 81 | 85 | 84 | 127 | 84 | 94 |
| stormglass | Storm | 102 | 106 | 120 | 122 | 120 | 134 |
| flint_and_steel | Fire + Storm | 87 | 110 | 113 | 114 | 113 | 125 |

### Two half trees against one tree, level 60

| Split build | Fight | Split | Mean of the two builds that lead with its trees | Difference |
| --- | --- | --- | --- | --- |
| Shield and Drum | boss | 97 | 90 | +7% |
| bog_thief | boss | 95 | 99 | -4% |
| flint_and_steel | boss | 109 | 106 | +3% |
| Shield and Drum | pack | 93 | 98 | -5% |
| bog_thief | pack | 91 | 87 | +5% |
| flint_and_steel | pack | 113 | 113 | +0% |

### Rotation against basic attacks, one target

First number: full rotation ÷ #149's basic attack (the class's two-handed weapon, same level, gear and attributes, no tree, no Momentum or Steady Aim). Everything a class adds is in the upper half. Second number: the same rotation ÷ basics of the same hero with an empty bar, passives, Momentum and Steady Aim in both halves. Levels 15 and 45 use builds made from the written ones.

| Build | Level 1 | Level 15 | Level 30 | Level 45 | Level 60 | Level 100 |
| --- | --- | --- | --- | --- | --- | --- |
| **Warrior** | **1.54** / 1.24 | **1.83** / 1.51 | **2.40** / 1.87 | **2.31** / 1.82 | **2.36** / 1.84 | **2.25** / 1.79 |
| **Ranger** | **1.22** / 1.33 | **2.07** / 2.27 | **2.55** / 2.66 | **2.57** / 2.64 | **2.71** / 2.66 | **2.54** / 2.42 |
| **Mage** | **1.24** / 1.30 | **1.85** / 1.89 | **2.39** / 2.38 | **2.51** / 2.40 | **2.77** / 2.39 | **2.90** / 2.34 |
| All three classes | **1.34** | **1.92** | **2.45** | **2.46** | **2.61** | **2.56** |
| #149 `skill` | 1.30 | 1.90 | 2.45 | 2.50 | 2.60 | 2.60 |
| Difference | +3% | +1% | -0% | -1% | +1% | -1% |
| Gatekeeper | 1.45 / 1.26 | 1.76 / 1.51 | 2.30 / 1.85 | 2.16 / 1.77 | 2.16 / 1.78 | 2.23 / 1.86 |
| Reaper | 1.63 / 1.22 | 1.90 / 1.47 | 2.44 / 1.79 | 2.33 / 1.70 | 2.38 / 1.75 | 2.12 / 1.64 |
| Muster | 1.63 / 1.22 | 1.90 / 1.47 | 2.56 / 1.99 | 2.29 / 1.80 | 2.44 / 1.79 | 2.41 / 1.87 |
| Shield and Drum | 1.45 / 1.26 | 1.76 / 1.57 | 2.31 / 1.86 | 2.45 / 2.00 | 2.47 / 2.04 |  |
| lane_warden | 1.39 / 1.26 | 2.07 / 1.71 | 2.91 / 2.14 | 2.79 / 2.05 | 2.88 / 2.09 | 2.77 / 2.01 |
| in_and_out | 1.06 / 1.41 | 2.28 / 2.90 | 2.62 / 3.28 | 2.49 / 3.13 | 2.59 / 3.26 | 2.45 / 2.98 |
| powder_and_wire | 1.39 / 1.26 | 1.84 / 1.65 | 2.29 / 2.05 | 2.38 / 2.09 | 2.79 / 2.02 | 2.64 / 1.91 |
| bog_thief | 1.06 / 1.41 | 2.10 / 2.80 | 2.38 / 3.17 | 2.62 / 3.29 | 2.59 / 3.26 | 2.29 / 2.78 |
| long_burn | 1.30 / 1.30 | 1.81 / 1.81 | 2.46 / 2.46 | 2.55 / 2.43 | 2.79 / 2.14 | 2.84 / 2.18 |
| icebreaker | 1.30 / 1.30 | 1.80 / 1.58 | 2.37 / 2.08 | 2.45 / 2.07 | 2.80 / 2.15 | 3.17 / 2.43 |
| stormglass | 1.19 / 1.31 | 1.89 / 2.06 | 2.31 / 2.38 | 2.51 / 2.42 | 2.68 / 2.59 | 2.76 / 2.34 |
| flint_and_steel | 1.19 / 1.31 | 1.90 / 2.10 | 2.41 / 2.58 | 2.52 / 2.68 | 2.81 / 2.71 | 2.84 / 2.41 |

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

Running: life ÷ damage per second, the way #149's quick column counts. Fresh: every skill ready, standing next to a tight pack, capstones saved. The boss takes 85% of every damage type.

| Build | Act 1, level 8 | Act 2, level 23 | Act 3, level 38 | Act 4, level 53 | 60, great gear: mob / pack / boss |
| --- | --- | --- | --- | --- | --- |
| Gatekeeper | 2.5 / 1.9 / 9.7 / 73 | 2.7 / 3.8 / 7.1 / 80 | 2.8 / 3.8 / 7.4 / 80 | 3.0 / 3.3 / 6.8 / 85 | 0.7 / 4.5 / 56 |
| Reaper | 2.4 / 2.7 / 5.1 / 72 | 2.6 / 2.7 / 5.0 / 77 | 2.6 / 3.3 / 4.9 / 76 | 2.8 / 2.8 / 4.2 / 81 | 1.3 / 2.7 / 53 |
| Muster | 2.3 / 1.0 / 4.3 / 69 | 2.6 / 1.0 / 4.2 / 76 | 2.4 / 1.9 / 5.4 / 73 | 2.8 / 2.9 / 5.7 / 81 | 0.9 / 2.2 / 49 |
| Shield and Drum | 2.4 / 1.9 / 8.7 / 70 | 2.7 / 3.8 / 7.8 / 81 | 2.6 / 1.5 / 5.8 / 76 | 2.6 / 1.4 / 5.6 / 75 | 0.7 / 4.5 / 52 |
| lane_warden | 2.4 / 2.5 / 6.6 / 71 | 2.4 / 2.4 / 7.3 / 70 | 2.5 / 3.0 / 4.1 / 72 | 2.4 / 2.3 / 3.2 / 71 | 2.3 / 2.3 / 45 |
| in_and_out | 2.4 / 1.9 / 7.5 / 71 | 2.4 / 2.1 / 8.5 / 70 | 2.8 / 3.1 / 7.8 / 81 | 2.7 / 2.6 / 6.6 / 81 | 1.7 / 4.2 / 50 |
| powder_and_wire | 2.6 / 2.4 / 5.2 / 76 | 2.9 / 2.3 / 5.9 / 84 | 3.0 / 2.8 / 8.1 / 89 | 2.6 / 2.3 / 7.3 / 77 | 2.3 / 3.6 / 47 |
| bog_thief | 2.4 / 2.5 / 5.2 / 70 | 2.5 / 2.4 / 5.4 / 73 | 2.6 / 2.7 / 5.6 / 76 | 2.7 / 2.6 / 5.9 / 79 | 2.1 / 4.4 / 49 |
| long_burn | 2.9 / 2.9 / 7.1 / 85 | 3.0 / 3.1 / 6.7 / 90 | 2.6 / 3.2 / 7.1 / 77 | 2.3 / 3.1 / 6.8 / 69 | 1.8 / 4.8 / 44 |
| icebreaker | 2.9 / 2.3 / 7.8 / 85 | 2.4 / 2.7 / 8.6 / 72 | 2.7 / 3.2 / 9.6 / 81 | 2.6 / 3.1 / 8.6 / 77 | 1.6 / 5.4 / 44 |
| stormglass | 2.9 / 1.9 / 6.7 / 84 | 2.6 / 1.8 / 4.9 / 77 | 2.8 / 2.6 / 5.7 / 80 | 2.6 / 2.5 / 5.9 / 74 | 1.5 / 2.0 / 45 |
| flint_and_steel | 2.8 / 2.7 / 7.0 / 82 | 2.6 / 2.8 / 5.0 / 78 | 2.6 / 2.4 / 5.7 / 76 | 2.5 / 2.1 / 5.6 / 74 | 1.6 / 4.4 / 45 |
| **Mean** | **2.6 / 2.2 / 6.7 / 76** | **2.6 / 2.6 / 6.4 / 77** | **2.7 / 2.8 / 6.4 / 78** | **2.6 / 2.6 / 6.0 / 77** |  |
| #149 band | 2.4 to 3.5 / / / 60 to 120 | 2.4 to 3.5 / / / 60 to 120 | 2.2 to 3.2 / / / 60 to 120 | 2 to 3 / / / 60 to 150 |  |
| Mean with spec 0005's Mage gear as written | 2.5 / / / 74; inside: 11 and 12 of 12 | 2.5 / / / 74; inside: 9 and 12 of 12 | 2.5 / / / 75; inside: 12 and 12 of 12 | 2.5 / / / 73; inside: 12 and 11 of 12 |  |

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
| sparth | 18.0 | 444% | 544% | 672% | 854% | 905% | 1039% |
| axe_targe | 17.1 | 469% | 575% | 710% | 902% | 956% | 1097% |
| bow | 15.6 | 513% | 628% | 776% | 985% | 1045% | 1199% |
| skeans | 14.4 | 556% | 680% | 841% | 1068% | 1132% | 1298% |
| staff | 13.2 | 606% | 687% | 802% | 980% | 1022% | 1154% |
| wand_focus | 10.3 | 777% | 881% | 1029% | 1257% | 1312% | 1480% |

### Chaser hits survived, level 60: gear alone / with its tree and bar

A pack puts about 50% of its hits on the targe's side (an assumption); a doorway puts all of them there. Only Block cares.

| Build | Weapon | Average gear, Physical, 50% from the front | Average gear, 40% elemental, 50% from the front | Average gear, Physical, 100% from the front | Average gear, 40% elemental, 100% from the front | Great gear, Physical, 50% from the front | Great gear, 40% elemental, 50% from the front | Life healed in 20 s |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Gatekeeper | axe_targe | 20 / 30 | 19 / 28 | 23 / 41 | 22 / 39 | 45 / 67 | 38 / 56 | 15% |
| Reaper | sparth | 16 / 20 | 16 / 21 | 16 / 20 | 16 / 21 | 35 / 45 | 32 / 41 | 20% |
| Muster | sparth | 16 / 21 | 16 / 21 | 16 / 21 | 16 / 21 | 35 / 47 | 32 / 43 | 9% |
| Shield and Drum | axe_targe | 20 / 32 | 19 / 31 | 23 / 44 | 22 / 41 | 45 / 72 | 38 / 61 | 14% |
| lane_warden | bow | 15 / 16 | 17 / 19 | 15 / 16 | 17 / 19 | 31 / 35 | 41 / 45 | 0% |
| in_and_out | skeans | 15 / 17 | 17 / 21 | 15 / 17 | 17 / 21 | 31 / 40 | 41 / 51 | 0% |
| powder_and_wire | bow | 15 / 16 | 17 / 19 | 15 / 16 | 17 / 19 | 31 / 35 | 41 / 45 | 0% |
| bog_thief | skeans | 15 / 17 | 17 / 21 | 15 / 17 | 17 / 21 | 31 / 40 | 41 / 51 | 0% |
| long_burn | staff | 13 / 17 | 15 / 20 | 13 / 17 | 15 / 20 | 23 / 27 | 30 / 35 | 36% |
| icebreaker | staff | 13 / 15 | 15 / 17 | 13 / 15 | 15 / 17 | 23 / 27 | 30 / 35 | 0% |
| stormglass | wand_focus | 14 / 18 | 16 / 21 | 14 / 18 | 16 / 21 | 25 / 29 | 32 / 38 | 36% |
| flint_and_steel | wand_focus | 14 / 18 | 16 / 21 | 14 / 18 | 16 / 21 | 25 / 29 | 32 / 38 | 36% |

### What narrows the targe's lead: safest build ÷ weakest, level 60, gear alone / with tree and bar

Goals: 1.4 / 2.0 in average gear, 1.6 / 2.3 in great gear.

| Change to the targe | Average gear, Physical, 50% front | Average gear, act 4 mix, 50% front | Average gear, Physical, 100% front | Great gear, Physical, 50% front |
| --- | --- | --- | --- | --- |
| As written | 1.56 / 2.19 | 1.29 / 1.79 | 1.79 / 3.00 | 1.96 / 2.67 |
| Half of its Armor | 1.46 / 2.05 | 1.24 / 1.72 | 1.67 / 2.81 | 1.84 / 2.51 |
| No Armor, Block only | 1.36 / 1.91 | 1.19 / 1.65 | 1.56 / 2.61 | 1.72 / 2.35 |
| A blocked hit loses 50%, not 70% | 1.51 / 2.05 | 1.25 / 1.67 | 1.67 / 2.57 | 1.90 / 2.51 |
| Hold the Line up half as often | 1.56 / 2.07 | 1.29 / 1.70 | 1.79 / 2.62 | 1.96 / 2.52 |
| No Armor, and a blocked hit loses 50% | 1.32 / 1.78 | 1.15 / 1.54 | 1.45 / 2.23 | 1.68 / 2.21 |
| No Block at all | 1.38 / 1.62 | 1.15 / 1.35 | 1.38 / 1.62 | 1.74 / 1.97 |

### The same by act, average gear alone: hits survived by targe, Sparth and the weakest kit, then safest ÷ weakest

50% of the hits from the front. #149's limit of 1.4 is for the act's own mix, first row of each pair.

| Change to the targe | Act 1, level 8 | Act 2, level 23 | Act 3, level 38 | Act 4, level 53 |
| --- | --- | --- | --- | --- |
| As written, the act's mix | 21.1, 16.6, 13.2: 1.60 | 20.1, 16.3, 14.2: 1.42 | 19.3, 15.9, 14.7: 1.31 | 19.4, 16.1, 15.2: 1.28 |
| As written, Physical only | 21.9, 17.0, 13.1: 1.67 | 22.6, 17.4, 13.4: 1.69 | 21.0, 16.3, 13.1: 1.60 | 20.4, 15.9, 13.0: 1.57 |
| No Armor, Block only, the act's mix | 18.4, 16.6, 13.2: 1.39 | 18.1, 16.3, 14.2: 1.28 | 17.7, 15.9, 14.7: 1.20 | 17.9, 16.1, 15.2: 1.18 |
| No Armor, Block only, Physical only | 18.8, 17.0, 13.1: 1.43 | 19.4, 17.4, 13.4: 1.45 | 18.2, 16.3, 13.1: 1.39 | 17.8, 15.9, 13.0: 1.37 |

### How much rests on the front share: average gear, Physical, level 60, gear alone / with tree and bar

| Change to the targe | 33% front | 50% front | 60% front | 70% front | 100% front |
| --- | --- | --- | --- | --- | --- |
| As written | 1.49 / 1.99 | 1.56 / 2.19 | 1.60 / 2.32 | 1.64 / 2.46 | 1.79 / 3.00 |
| No Armor, Block only | 1.31 / 1.74 | 1.36 / 1.91 | 1.40 / 2.02 | 1.44 / 2.14 | 1.56 / 2.61 |

### Fighting without moving: life left after the usual pack, and the pack size that kills

Chasers in reach from the start, each swinging every 1.6 s until it dies. Average gear, tree and bar, the act's elemental share. No walking and no class dodge. 50% of the hits come from the front. Averages, no dice.

| Build | Act 1, level 8, usual 3 | Act 2, level 23, usual 3 | Act 3, level 38, usual 3.5 | Act 4, level 53, usual 4 |
| --- | --- | --- | --- | --- |
| Gatekeeper | 70%, 7 | 71%, 7 | 65%, 7 | 64%, 7 |
| Reaper | 69%, 7 | 66%, 8 | 64%, 8 | 70%, 8 |
| Muster | 84%, 8 | 86%, 8 | 70%, 7 | 54%, 7 |
| Shield and Drum | 74%, 7 | 71%, 7 | 70%, 8 | 70%, 9 |
| lane_warden | 52%, 5 | 72%, 6 | 63%, 7 | 66%, 8 |
| in_and_out | 65%, 6 | 69%, 6 | 56%, 6 | 53%, 7 |
| powder_and_wire | 64%, 6 | 72%, 7 | 55%, 6 | 53%, 6 |
| bog_thief | 67%, 7 | 72%, 7 | 58%, 7 | 52%, 7 |
| long_burn | 57%, 5 | 61%, 5 | 45%, 5 | 38%, 6 |
| icebreaker | 61%, 5 | 63%, 5 | 52%, 5 | 41%, 6 |
| stormglass | 100%, 6 | 100%, 7 | 81%, 7 | 76%, 7 |
| flint_and_steel | 66%, 5 | 95%, 7 | 86%, 7 | 69%, 7 |

### The harder pack: fights won standing still / moving, 3 hit at most (life left) / moving, 2 at most / clumsy, 3 at most

#149's `hard_pack`, two of them bruisers, 1000 fights a cell. Standing, a skill hits as many as its table says. The moving hero is #149's: attacks 70% of the time, avoids 80% of slams (clumsy 70%) and 50% (Warrior) or 70% of other swings. Life left counts a loss as 0. #149 lets every attack hit three; here three is the most, and a shot still hits one.

| Build | Act 1, level 8, 6 attackers | Act 2, level 23, 7 attackers | Act 3, level 38, 7 attackers | Act 4, level 53, 7 attackers |
| --- | --- | --- | --- | --- |
| Gatekeeper | 2% / 100% (69%) / 100% / 98% | 1% / 99% (61%) / 95% / 95% | 21% / 100% (74%) / 100% / 100% | 31% / 100% (72%) / 100% / 99% |
| Reaper | 0% / 96% (48%) / 95% / 85% | 0% / 90% (42%) / 77% / 72% | 0% / 97% (50%) / 85% / 88% | 0% / 92% (41%) / 77% / 75% |
| Muster | 0% / 99% (57%) / 98% / 94% | 0% / 98% (52%) / 92% / 90% | 1% / 99% (52%) / 98% / 96% | 0% / 99% (54%) / 94% / 94% |
| Shield and Drum | 0% / 98% (56%) / 98% / 91% | 1% / 99% (61%) / 94% / 95% | 4% / 99% (62%) / 97% / 97% | 14% / 100% (74%) / 100% / 99% |
| lane_warden | 0% / 82% (43%) / 79% / 57% | 0% / 87% (46%) / 77% / 66% | 0% / 94% (53%) / 84% / 78% | 0% / 97% (59%) / 91% / 88% |
| in_and_out | 0% / 94% (51%) / 93% / 82% | 0% / 88% (41%) / 86% / 63% | 0% / 90% (45%) / 88% / 70% | 0% / 94% (51%) / 89% / 81% |
| powder_and_wire | 0% / 90% (48%) / 79% / 67% | 0% / 92% (59%) / 86% / 72% | 0% / 92% (50%) / 72% / 68% | 0% / 97% (60%) / 84% / 87% |
| bog_thief | 0% / 95% (53%) / 93% / 84% | 0% / 93% (50%) / 91% / 80% | 0% / 92% (46%) / 87% / 69% | 0% / 91% (48%) / 89% / 72% |
| long_burn | 0% / 92% (61%) / 88% / 76% | 0% / 95% (79%) / 91% / 88% | 0% / 99% (86%) / 93% / 94% | 0% / 99% (88%) / 96% / 97% |
| icebreaker | 0% / 94% (65%) / 88% / 81% | 0% / 88% (54%) / 72% / 68% | 1% / 98% (79%) / 94% / 94% | 6% / 99% (84%) / 96% / 97% |
| stormglass | 0% / 99% (78%) / 97% / 94% | 0% / 100% (81%) / 96% / 96% | 0% / 99% (78%) / 95% / 96% | 4% / 100% (92%) / 99% / 99% |
| flint_and_steel | 0% / 98% (76%) / 94% / 91% | 0% / 97% (70%) / 89% / 90% | 0% / 100% (89%) / 97% / 98% | 2% / 100% (93%) / 100% / 99% |

### What the moving result rests on: cases under 90%, and the lowest

Moving, 3 hit at most. Frozen seconds are taken off the end of a mob's life, so the last row flatters Frost a little.

| Change | Warrior | Ranger | Mage |
| --- | --- | --- | --- |
| As above | 1 of 16, Reaper act 2 90% | 4 of 16, lane_warden act 1 82% | 1 of 16, icebreaker act 2 88% |
| Avoids 10 points fewer swings | 2 of 16, Reaper act 2 81% | 12 of 16, lane_warden act 1 76% | 4 of 16, icebreaker act 2 73% |
| Avoids 10 points more swings | 0 of 16, Reaper act 2 96% | 1 of 16, lane_warden act 1 89% | 0 of 16, long_burn act 1 97% |
| A Frozen mob does not swing | 1 of 16, Reaper act 2 90% | 4 of 16, lane_warden act 1 82% | 0 of 16, icebreaker act 2 92% |
| Capstones still on cooldown | 1 of 16, Reaper act 2 90% | 7 of 16, powder_and_wire act 3 79% | 1 of 16, icebreaker act 2 88% |

### Standing in the harder pack behind a targe: fights won in acts 1 / 2 / 3 / 4

50% is the assumption used everywhere, 33% an even ring, 100% a doorway.

| Case | Gatekeeper | Shield and Drum |
| --- | --- | --- |
| As written, 33% front | 0% / 0% / 10% / 15% | 0% / 0% / 1% / 4% |
| As written, 50% front | 2% / 1% / 21% / 31% | 0% / 1% / 4% / 14% |
| As written, 100% front | 46% / 42% / 88% / 92% | 6% / 37% / 59% / 86% |
| Targe with no Armor, Block only, 33% front | 0% / 0% / 4% / 5% | 0% / 0% / 0% / 1% |
| Targe with no Armor, Block only, 50% front | 0% / 0% / 12% / 18% | 0% / 0% / 1% / 6% |
| Targe with no Armor, Block only, 100% front | 21% / 23% / 78% / 84% | 2% / 20% / 44% / 72% |

### Damage left against special enemies, level 60, one target

Veiled: 30% more to chew through. No rotation leaves the 4 s gap that refills the barrier, so it is the same for all while in reach.

| Build | Armoured | Nimble | Resistant to the build's main element | Veiled |
| --- | --- | --- | --- | --- |
| Gatekeeper | 67% | 88% | 100% | 77% |
| Reaper | 70% | 90% | 100% | 77% |
| Muster | 67% | 88% | 100% | 77% |
| Shield and Drum | 70% | 87% | 100% | 77% |
| lane_warden | 67% | 88% | 93% | 77% |
| in_and_out | 61% | 85% | 95% | 77% |
| powder_and_wire | 77% | 87% | 93% | 77% |
| bog_thief | 64% | 87% | 95% | 77% |
| long_burn | 86% | 90% | 73% | 77% |
| icebreaker | 88% | 94% | 83% | 77% |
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
| Basics hit one enemy only | +0 / +0 / +0 | -12 / +7 / +5 |
| Mage spell damage on gear as in spec 0005 today | -5 / -6 / +11 | -6 / -5 / +11 |
| Warriors attack 85% of the time, others all | -10 / +5 / +5 | -11 / +5 / +6 |
| No Momentum | -11 / +5 / +5 | -11 / +5 / +6 |
| No Steady Aim | +3 / -6 / +3 | +2 / -4 / +2 |
| Light weapons' skill time paid at their real basic damage | +1 / -5 / +4 | -0 / -4 / +4 |
| Steady Aim always full | -1 / +2 / -1 | -1 / +2 / -1 |
| Mage bursts (Shatter, Overload, Whin Fire) hit one enemy | +0 / +0 / +0 | +1 / +1 / -2 |
| Skill recovery cancelled into the next skill | +1 / -2 / +1 | +1 / -2 / +1 |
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

Class index, original draft → now with #149's average hero (in brackets: spec 0005's Mage gear as written). The draft was measured on older gear assumptions, so it is not like for like.

| Level | Boss: Warrior | Ranger | Mage | Pack: Warrior | Ranger | Mage |
| --- | --- | --- | --- | --- | --- | --- |
| 10 | 114 → 103 (100) | 95 → 106 (104) | 91 → 91 (96) | 131 → 115 (112) | 76 → 95 (93) | 93 → 91 (95) |
| 30 | 117 → 102 (97) | 93 → 101 (96) | 90 → 97 (106) | 122 → 109 (104) | 79 → 88 (84) | 99 → 102 (112) |
| 60 | 100 → 92 (87) | 94 → 100 (94) | 106 → 108 (119) | 117 → 103 (97) | 80 → 91 (86) | 104 → 106 (117) |
| 100 | 96 → 86 (78) | 90 → 92 (83) | 114 → 122 (138) | 115 → 98 (89) | 75 → 79 (72) | 110 → 122 (138) |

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
- The survival table counts chaser hits only, one a second. The Armor of the targe and the Barrier of the focus are read from spec 0005. Half of a pack's hits come from the front 120°, an assumption (`FRONT` in `skill_sim.py`) until the test floor can count them. Bulwark's damage still assumes enough frontal hits to fill Hold the Line and keep Answering Edge up, so on a surrounded hero it reads a little high.
- In the tables on fighting without moving and on the harder pack, a defence works at its average uptime from the first second, no skill hits more than five enemies, and every chaser reaches the hero, bow or not.

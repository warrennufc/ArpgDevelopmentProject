# Spec 0016: Gold and vendors

Issue: #124 (what unlearning may cost) · Owner: Design (numbers), Gameplay (deals, window), Story (names, who is rescued), Art and Audio (the window, coins) · Status: PROPOSED by Design, except what M decided, marked **M**. Nothing of it is built yet.

Data: [`data/items/vendors.json`](../../../data/items/vendors.json), the only home of the new numbers. Gold drops stay in `gold.json`, the base price in `smith.json`. Simulation: [`tools/design/gold_sim.py`](../../../tools/design/gold_sim.py).

**Decided by M:** gold is a drop from level 1 and grows in straight lines; its curve is approved for now. No potions, no mana, no hunger: a hero heals by life regen and by food that strengthens him. Unlearning skills is free for now, in town only. Each act has one town.

## Goal

Gold has one good use, and the player chooses where it goes. He never has to go back and earn more. The best things still come off the floor.

**The problem, in numbers.** A hero finds about 40,000 gold in the story. The smith takes 31% of it. The other 69% has no use today.

**References and the qualities matched.** (1) Grim Dawn, in principle: gold buys something that goes **onto** a piece you found, so buying makes finds better and doesn't replace them. (2) Diablo 2, in principle, for what to avoid: paying for a mystery item. We measured our own version and dropped it (below). (3) [Spec 0012](0012-the-town-smith.md): he knows what he gets before he pays. Names, numbers and look are our own.

## Who sells what

1. **Two people in each town.** The **trader** (`vendor`: salvor, oil-chandler, mercer, pedlar) is there from the start. He buys anything, has a small shelf, and lines armour. The **cook** (`food_buffs`) opens once he is rescued, and sells one meal at a time. All traders share one shelf and one buy-back.
2. **The trader's level** is the smith's (0012, rule 5): the hero's own, or that of the highest zone he has set foot in, if that is lower. The **base price** is 5 + 2 × level.

## Rules: selling, and the shelf

3. **He takes anything from the bag** for a fifth of its price ([0005](0005-gear-levels-and-stat-ranges.md): common 1 base price, magic 3, rare 8), rounded down, at least 1 gold. At item level 60 that is 25, 75 and 200. A unique counts as a rare. Worn pieces can't be sold.
4. **Buy-back:** the last ten pieces he sold, at what he got for them, until he leaves town. Each comes back exactly as it was.
5. **The shelf lies in the same window:** 3 common and 4 magic pieces for the hero's class, at the trader's level, on the newest base it allows. He can wear each at once. Never a weapon, a rare, a unique or +1 to skills. Magic pieces roll one step behind the finds, like the smith's work (0012, rule 8).
6. **A new shelf comes with a new level, and in no other way.** It is rolled when he first arrives in any town at that level, and saved by the save that arriving makes ([0011](0011-saving-and-loading.md), rule 2). Leaving, another town, a fresh zone or loading show the same shelf with the same gaps.
7. **Gold never becomes silver.** What the trader sold gives none when it is broken up, also after the smith has worked on it (0012, rule 2). A found piece that was sold and bought back gives what it would have given.

*What the shelf is for:* empty places in act 1, where he buys about four pieces. After that he buys one in act 2, and one in acts 3 and 4 together. So it gets no window of its own.

## Rules: linings, the main use of gold

8. **The trader sews a lining into a piece of armour:** head, chest, gloves, boots or belt, found or bought, worn or in the bag. It must be one the hero can wear now. No weapon or jewellery.

| Lining (PROPOSED names) | What it gives, at any level | Best for |
| --- | --- | --- |
| Sheepskin | +2 Stamina | Acts 1 and 2, and who gets hit |
| Waxed linen | +3% to all resistances | Acts 3 and 4, with their elements |
| Combed wool | 0.05% of Life regenerated per second | Who is hit seldom, the Ranger most |

9. **A new lining costs 28 base prices** of the trader's level: 980 gold at level 15, 1,820 at 30, 3,500 at 60. Nothing in it is chance. One for each piece; a new one replaces the old.
10. **A lining can be moved, for half of that:** 14 base prices, from one of his pieces to another of the same kind. The old piece loses it. So a better find costs him a fee, never the lining.
11. **Finds are compared without linings.** The two totals of [0010](0010-loot-and-experience.md) leave linings out on both sides. Under them stands: "Your Sheepskin can be moved: 910 gold".
12. **The smith keeps it.** Renew, Raise and Rework leave a lining as it is. It takes up no line, and no deal can touch it.
13. **It can't be lost by a slip.** "Break up magic items" (0012, rule 3) leaves lined pieces out, and breaking one up by itself takes the 1.0 s hold, whatever its rarity. The lining is then gone. It adds nothing to what a piece sells for, and comes back with buy-back.

*The decision in it:* five places, and gold for one or two linings in act 2. Which piece first, and which of the three?

**Life regen has one owner: doc 01.** All four towns also hold a closed `life_regen` service, the herbalist (Ballywrack, Dunkeel, Kilfarrow, Hospice of the Last Lantern), without a spec. PROPOSED: his is the lasting gift for a rescue (decision 0001); wool and broth are what gold can buy. His spec must count both: together they are already worth 7 to 10% power to a hero who avoids 70% of the blows.

## Rules: meals

14. **One meal, 3 base prices, for 500 enemies killed,** about two zones. At level 10 it costs 75 gold, at 30 195, at 60 375.

| Dish (PROPOSED names) | What it gives | Best for |
| --- | --- | --- |
| Salt mutton | +3 Stamina | Acts 1 and 2 |
| Herb bannock | +5% to all resistances | Acts 3 and 4 |
| Bone broth | 0.1% of Life regenerated per second | Who is hit seldom |

15. **Only kills use it up, never time.** Each kill that pays experience counts as one, whatever made it. A pause, a town, or a death takes nothing off.
16. **It is never replaced by accident.** While a meal lasts, the dishes say "Bone broth: about 120 kills left". Another one then takes a 1.0 s hold and starts at 500; what was left is lost.
17. **No meal heals at once.** Life keeps its share when the maximum changes: 60% before is 60% after, when he eats and when the meal ends.
18. **No dish adds damage,** so nobody feels he must eat before a boss. There is no hunger (**M**): a hero who never eats is as strong as the balance tables expect.

## What gold may never buy

Silver, or anything that gives silver. Weapons, rares and uniques. The top roll of a mod, or +1 to skills. Experience or skill points. More than five linings at work, so a hoard or a farmed zone never buys a leap.

## What the player sees

19. **One window for each** (F within 3 m or a click, in both control schemes). The trader's: the shelf and buy-back on the left, the linings in the middle, his worn things and the bag on the right. The cook's: the three dishes. It shows:
    - His gold and silver. The price on every piece, and on a bag piece what he would get.
    - On a shelf piece the same page as in the bag, and "Gives no silver". Above the shelf: "New goods at level 31".
    - For each lining: what it gives, the change in Toughness, the price, and what it replaces. Wool has 0010's small dot for a line the totals don't count.
    - What he can't pay is greyed out and says what is missing: "1,820 gold, you have 1,333".
20. **Right click or drag** buys from the shelf and sells from the bag. A lining, new or moved, takes a 0.3 s hold. With a full bag nothing is bought: "Bag full".
21. **Every deal is settled and saved on its tick** (0011, rule 2).

## Worked example: a Warrior at level 30

He comes to Kilfarrow with 2,450 gold, saved up for his next lining. (The average hero, who pays as soon as he can, holds about 1,300 at this level.) His hauberk is a good rare from level 28. His boots are poor.

- **Sheepskin in the hauberk:** 28 × 65 = 1,820 gold. He has 33 Stamina from gear and passives, so 312 × 1.33 = 415 life. With 35 it is 312 × 1.35 = **421**.
- **Broth:** 3 × 65 = 195 gold. He regenerates 1.1% of his life a second, not 1%: 4.6 instead of 4.2 life, doubled after 4 s without a blow.
- **Left:** 435 gold. Renewing a piece costs 8 × 65 = 520, so he sells a rare of item level 30 for 8 × 65 ÷ 5 = 104, and has 539.

At level 33 he finds a better hauberk. The page compares the two without the sheepskin: Toughness +4%. He wears it at once and keeps the old one in the bag. In town the trader moves the lining for 14 × 71 = 994 gold, and the old hauberk can be broken up.

## What it does to the game

The story's planned kills, as in the tools of 0010 and 0012. The average hero goes to the smith like 0012's patient player, buys from the shelf what makes him 3% better, lines a piece once he has worn it for 20 minutes, moves linings, keeps back the price of one Renew, and always eats. He picks linings and meals by what his class avoids: 50% of the blows for the Warrior, 70% for the others (`moving_hero` in `fundamentals.json`, itself an assumption).

<!-- gold:start -->
_Generated by `tools/design/gold_sim.py` from 60 simulated heroes of each kind. Do not edit by hand._

The average hero's gold (and how often he pays):

| Act | Found | Sold | Smith | Shelf | New linings | Linings moved | Meals | Purse at its end |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1,487 | 119 | 73 | 213 (3.7) | 318 (0.3) | 0 (0.0) | 75 (1.0) | 927 |
| 2 | 5,934 | 354 | 2,360 | 133 (1.0) | 2,079 (1.6) | 724 (1.0) | 580 (4.0) | 1,340 |
| 3 | 12,198 | 574 | 4,072 | 141 (0.6) | 5,270 (2.3) | 1,751 (1.6) | 730 (3.0) | 2,148 |
| 4 | 20,516 | 795 | 6,101 | 161 (0.5) | 2,161 (0.8) | 2,821 (1.9) | 976 (3.0) | 11,238 |
| Story | 40,135 | 1,842 | 12,607 | 647 (5.8) | 9,827 (5.0) | 5,297 (4.5) | 2,361 (11.0) | 11,238 |

| The player | Gold left | Upgrades an hour from the floor, act 2 / 3 / 4 | Longest wait for an upgrade: usual / unluckiest 1 in 10 |
| --- | --- | --- | --- |
| Never buys (the patient player of 0012) | 69% | 2.4 / 2.1 / 1.5 | 30 / 44 min |
| **Average** | 27% | 2.1 / 1.9 / 1.2 | 30 / 42 min |

Power against the hero who never buys: damage and time alive in his act's usual pack as one number, the root of their product. No meal.

| The player | Blows he avoids | Level 15 | 30 | 45 | 60 |
| --- | --- | --- | --- | --- | --- |
| **Average** | 0% | +1.5% | +2.6% | +2.8% | +2.9% |
| **Average** | 50% | +1.4% | +3.1% | +3.4% | +3.8% |
| **Average** | 70% | +1.2% | +4.1% | +4.6% | +5.6% |
| **Average** | as his class does | +1.5% | +3.9% | +4.6% | +5.3% |

What five linings of one kind, or one dish, are worth in power at 0 / 50 / 70% of blows avoided (median):

| | Level 15 | 30 | 45 | 60 |
| --- | --- | --- | --- | --- |
| Sheepskin | 4.3 / 5.0 / 6.3 | 4.0 / 4.7 / 5.9 | 3.6 / 4.2 / 5.0 | 3.3 / 3.7 / 4.4 |
| Waxed linen | 1.0 / 1.2 / 1.5 | 2.6 / 3.0 / 3.8 | 3.6 / 4.1 / 5.0 | 4.1 / 4.7 / 5.6 |
| Combed wool | 1.4 / 3.2 / 7.0 | 1.3 / 3.0 / 6.4 | 1.1 / 2.6 / 5.2 | 1.0 / 2.3 / 4.8 |
| Salt mutton | 1.3 / 1.5 / 1.9 | 1.2 / 1.4 / 1.8 | 1.1 / 1.3 / 1.5 | 1.0 / 1.1 / 1.3 |
| Herb bannock | 0.3 / 0.4 / 0.5 | 0.9 / 1.0 / 1.3 | 1.2 / 1.3 / 1.6 | 1.3 / 1.5 / 1.8 |
| Bone broth | 0.5 / 1.3 / 2.6 | 0.5 / 1.2 / 2.4 | 0.4 / 1.0 / 2.0 | 0.4 / 0.9 / 1.8 |

The best lining, and the best dish, for each class at the share it avoids:

| Class | Level 15 | 30 | 45 | 60 |
| --- | --- | --- | --- | --- |
| Warrior (50%) | Sheepskin, Salt mutton | Sheepskin, Salt mutton | Waxed linen, Herb bannock | Waxed linen, Herb bannock |
| Ranger (70%) | Combed wool, Bone broth | Combed wool, Bone broth | Combed wool, Bone broth | Waxed linen, Bone broth |
| Mage (70%) | Sheepskin, Bone broth | Sheepskin, Bone broth | Waxed linen, Bone broth | Waxed linen, Herb bannock |

Linings bought: Sheepskin 42%, Waxed linen 36%, Combed wool 22%. Of his 5 places, lined at level 15 / 30 / 45 / 60: 0.3 / 1.9 / 4.0 / 4.9.

Unlearning every skill point at decision 0001's rate (not charged now):

| Level | One point | All of them | Average purse |
| --- | --- | --- | --- |
| 10 | 25 | 225 | 491 |
| 20 | 45 | 855 | 986 |
| 30 | 65 | 1,885 | 1,333 |
| 40 | 85 | 3,315 | 2,506 |
| 50 | 105 | 5,145 | 4,427 |
| 59 | 123 | 7,134 | 11,238 |
<!-- gold:end -->

- **Gold has a use, and he never has to grind.** He ends with 27 to 29% of it (five sets of dice; target 15 to 35%). He pays for everything the smith offers him, as before.
- **The limits hold.** PROPOSED: without a meal, at most about 5% power for a hero who avoids half the blows, and 8% for one who avoids 70%. Five linings reach 5.1% (Sheepskin) and 7.0% (wool), both at level 15. With 300 heroes the average one is 3.9% and 5.2% stronger at level 60; with 60, the dice move that by 2 points or more. A meal adds 1 to 2.6%.
- **No lining wins everywhere.** The fifth table shows who wants which.
- **One lining is a small step,** about 1% power for 1,820 gold. Any stronger, and five break the limit. OPEN: does it feel worth it? Ask in the playtest.
- **Hoarding pays at the end, and costs him the story.** Who buys nothing for 50 levels and then all five at once ends at +5.3%, **above** the average hero's +3.9% (50% avoided, 300 heroes). He plays most of the story without, and can't get more than five.
- **Finds still matter.** In act 2 he finds 2.2 upgrades an hour and not 2.5, in acts 3 and 4 about 0.1 fewer. That is the shelf's doing: without it the loss is gone. Counting smith and shelf too, he has as many as before.
- **The choice ends around level 50.** At 45 four of five places are lined, at 60 all are. After that he only pays to move linings, and the purse grows from 4,500 at level 50 to about 11,500. **OPEN for the spec of levels 60 and up.** We found no use that is simple, adds no power and can be shown in the simulation. Unlearning, once it costs something, takes a part of it.
- **Act 1 has too little gold for a lining,** about 1,000 at its end.
- **The built zones hold only 17% of these kills.** Until the rest is there, prices will feel far too high. Test with a hero who is given the purse of the table.

**What was tried** (150 heroes of each kind; power at 50% avoided, levels 30 / 45 / 60):

| Change | Gold left | Linings bought, moved | Power | Upgrades an hour from the floor, acts 2 / 3 / 4 |
| --- | --- | --- | --- | --- |
| **As above** | 28% | 5.0, 4.4 | +2.8 / +4.0 / +4.0% | 2.2 / 1.8 / 1.3 |
| Lost with the piece, and finds have to beat it | 23% | 7.7, 0 | +2.2 / +3.1 / +3.6% | 2.1 / 1.7 / 1.2 |
| Lost with the piece, finds compared without it | 18% | 8.5, 0 | +2.2 / +2.9 / +4.4% | 2.1 / 1.8 / 1.3 |
| Moving costs a quarter, not half | 35% | 5.0, 4.7 | +2.7 / +4.2 / +4.2% | 2.1 / 1.8 / 1.3 |
| A new lining costs 14 | 38% | 5.0, 6.7 | +3.4 / +4.9 / +4.3% | 2.1 / 1.9 / 1.3 |
| No shelf | 31% | 5.0, 4.6 | +1.7 / +3.9 / +4.2% | 2.5 / 2.0 / 1.5 |

Moving is kinder than losing, and he is stronger for it up to level 45. At a quarter of the price too much gold is left.

**Tried and dropped: ordering a rare.** He named the place and one line, paid 16 to 24 base prices, and chose one of three rares. He wore only 19 to 54% of what he paid for, and with weapons to order damage rose by 21%. A 2,500 gold order that usually disappoints is a slot machine. (Measured with an earlier state of the tool.)

## Unlearning skills (#124)

It **stays free** (**M**). For later, from the last table:

- **Decision 0001's rate, 5 + 2 × level a point, is too dear beside linings.** In the middle of the story, unlearning everything costs more than he has. Once at level 59 it takes 7,134 gold and leaves about 11% of all his gold, under the target.
- **Recommended: 3 + level a point,** about half: 957 gold for everything at level 30, 3,596 at 59. Once near the end leaves about 19%; once in each act comes to 6,900 and leaves about 11%.
- **Recommended time:** when linings are built, all four acts can be played, and logged playthroughs end with at least 20% unspent.

## Edge cases

- **A level 30 hero never beyond a level 22 zone** gets a level 22 shelf, and a lining for 28 × 49 = 1,372 gold. He saves a quarter and pays for it in experience (doc 03).
- **Moving onto a piece that is lined already:** its lining is replaced, and the window names it.
- **Resistance at 75%:** linen and bannock add nothing, and the window shows +0.
- **The last kill of a meal in a fight:** no sound over a warning. Its picture blinks for the last 20 kills.

## What a save must hold

| Kept | How |
| --- | --- |
| Shelf | The hero's level it was made for, and its seven places: an item, or empty once bought |
| Buy-back | Up to ten items. Emptied when he leaves town |
| On an item | `lining`: one of the three ids, left out if there is none. Bought pieces have 0011's `no_silver` |
| Meal | The dish and the kills left |

Put right in 0011's way: an unknown lining or dish is dropped, kills left go to the nearest of 0 to 500, and a shelf that can't be read is made anew. An item keeps its lining's id, not its number, so it follows today's table. Reloading gains nothing: the shelf is saved before he can see it, and no other deal has chance in it.

## What this changes elsewhere

- **0005:** its "later spec" for vendors is this one. **0010:** totals leave linings out (rule 11). **0011:** the four rows above. **0012:** lined pieces and breaking up (rule 13).
- **0013 (interface, [PR 475](https://github.com/warrennufc/ArpgDevelopmentProject/pull/475)):** in its bag, right click wears a piece; with the trader's window open it sells it. "One window at a time" holds only if the bag is **part of** the trader's window. A running meal has no place yet: PROPOSED, a small picture with its kills left beside the life vessel.
- **Bestiary:** the Fear Gorta "drinks your food buffs". PROPOSED: a meal only stops working while he is near.
- **Story:** who the cooks are and when they are rescued. The simulation assumes the first at level 10.

## Build order

1. Selling, buy-back and the shelf (needs the bag, #8). 2. Linings. 3. Meals.

## Out of scope

The look of the window, a stash, buying bag places, food found in the wild, the herbalist, levels 60 to 100.

## How to test

Done with this spec: `test_gold_sim.py` holds every number of `vendors.json`, the prices, the shelf's goods and its refresh, that no round of buying and selling pays at levels 1 to 100, what can be lined, and the two power limits. `gold_sim.py --check` fails when the tables are out of date or a limit is broken.

For the build, automatic, numbers read from `vendors.json`:

- **Prices:** at level 60 a common costs 125 and sells for 25, a magic 375 and 75; at level 1 a common 7 and 1. At levels 15, 30 and 60 a lining costs 980, 1,820 and 3,500, and moving one 490, 910 and 1,750. One gold short, nothing happens and nothing is taken.
- **No loop:** every shelf piece at levels 1 to 60, bought, raised or renewed, and sold: always less gold than before. Sold and bought back: the same gold and the same item. The eleventh sale pushes the first off the list.
- **Shelf, 1,000 at each of levels 1, 12, 25, 47 and 60, for each class:** 3 common and 4 magic, no weapon or off hand, every piece can be worn now, no mod above 0012's rule 8, no +1 to skills.
- **Refresh:** he buys one piece, then leaves and returns, visits another town, opens a fresh zone, closes and loads: the same six. One level later: seven new ones. Closed on the tick after arriving: the same shelf after loading.
- **Silver:** a bought magic piece gives 0, also after Raise, Renew and Rework. A found one, sold and bought back, gives 1.
- **Lining:** the example goes from 415 to 421 life. It is still there after Renew, Raise, Rework, saving and loading. Moved, the old piece has none and the new one has it, for 910 gold at level 30. A weapon, an amulet and a ring can't be lined. The same find gives the same two totals whether the worn piece is lined or not.
- **Breaking up:** "Break up magic items" leaves a lined magic piece in the bag. On a lined magic piece, letting go after 0.9 s breaks nothing.
- **Meal:** at 60% life he eats mutton: 60% after (± 0.1 points), and again when it ends. It works through the 499th kill and has ended after the 500th. Ten minutes of standing still, a town and a death take nothing off. A dummy and a summoned mob don't count. Another dish, let go after 0.9 s: nothing changes. After saving and loading, the same number is left.
- **Window:** with it open, a right click in the bag sells; with it closed it wears.

**Playtest (ten minutes, a level 30 hero, 2,450 gold, two good pieces and three poor ones):** what did you spend it on, and why that? Did the lining feel worth it? Did you ever sell or replace a thing by mistake? After the next zone: did you look forward to the town?

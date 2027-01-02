# Spec 0016: Gold and vendors

Issue: #124 (what unlearning may cost) · Owner: Design (numbers), Gameplay (deals, window), Story (names, who is rescued), Art and Audio (the window, coins) · Status: PROPOSED by Design, except what M decided, marked **M**. Nothing of it is built yet.

Data: [`data/items/vendors.json`](../../../data/items/vendors.json), the only home of the new numbers. Gold drops stay in `gold.json`, the base price in `smith.json`. Simulation: [`tools/design/gold_sim.py`](../../../tools/design/gold_sim.py).

**Decided by M:** gold is a drop from level 1 and grows in straight lines; its curve is approved for now. No potions, no mana, no hunger: a hero heals by life regen and by food that strengthens him. Unlearning skills is free for now, in town only. Each act has one town.

## Goal

Gold always has one good use, and the player has to choose where it goes. He never has to go back and earn more. The best things still come off the floor.

**The problem, in numbers.** The average hero finds about 40,000 gold in the story. The smith takes 31% of it, and with today's rules the other 69% has no use.

**References and the qualities matched.** (1) Grim Dawn, in principle: gold buys something that goes **onto** a piece you found, and is lost with it, so buying makes finds better and doesn't replace them. (2) Diablo 2, in principle, for what to avoid: paying for a mystery item is exciting twice and a habit after that. We measured our own version of it, and dropped it (below). (3) [Spec 0012](0012-the-town-smith.md): he knows what he gets before he pays. Names, numbers and look are our own.

## Who sells what

1. **Two people in each town, and one window for both.**

| Who | Service in the town files | Open | What he does |
| --- | --- | --- | --- |
| The trader: salvor, oil-chandler, mercer, pedlar | `vendor` | From the start | Buys anything, sells from a shelf, lines armour |
| The cook | `food_buffs` | Once he is rescued | Sells one meal at a time |

   All traders are one trader to the rules: same shelf, same prices, same buy-back. So are the cooks. Once one cook is rescued, the hero can always travel back to him. The smith and his silver stay apart.
2. **Two levels matter.** The **trader's level** is the smith's (0012, rule 5): the hero's own, or that of the highest zone he has set foot in, if that is lower. The **base price** is 5 + 2 × level, as at the smith.

## Rules: the shelf

3. **Seven pieces: 3 common and 4 magic,** all for the hero's class, at the trader's level, on the newest base that level allows. He can wear each of them at once.
4. **The trader has no weapons, no rares and no uniques, and never +1 to skills.** His magic pieces roll one step behind the finds, like the smith's work (0012, rule 8).
5. **A new shelf comes with a new level, and in no other way.** It is rolled when he first arrives in any town at that level, and saved by the save that arriving makes ([0011](0011-saving-and-loading.md), rule 2). Leaving and coming back, another town, a fresh zone or loading a save all show the same shelf, with the same gaps. A level passed without visiting a town leaves nothing behind.
6. **Prices, from [spec 0005](0005-gear-levels-and-stat-ranges.md):** common 1 base price, magic 3. At level 30 that is 65 and 195 gold.

*What the shelf is for:* filling an empty place in act 1, when the first four pieces he buys matter, and plain new bases for the smith to raise. Later he buys from it about once an act. That is meant.

## Rules: linings, the main use of gold

7. **The trader sews a lining into a piece of armour:** head, chest, gloves, boots or belt, found, bought or unique, worn or in the bag. It must be one the hero can wear now. He picks one of three:

| Lining (PROPOSED names) | What it gives, at any level |
| --- | --- |
| Sheepskin | +3 Stamina |
| Waxed linen | +3% to all resistances |
| Combed wool | 0.15% of Life regenerated per second |

8. **It costs 28 base prices of the trader's level:** 980 gold at level 15, 1,820 at 30, 3,500 at 60. An old piece is no cheaper. Nothing in it is chance.
9. **One lining for each piece, and it belongs to the piece.** When he changes the piece, the lining goes with the old one. A new lining replaces the old at full price. It can't be taken out, moved or sold. Renew, Raise and Rework keep it. It isn't a mod: it takes up no line, and no deal can touch it.

*The decision in it:* he can pay for two or three an act, and has five places. Which piece will last? Is it better to line the good chest now, or to wait one more zone? And which of the three does this act ask for?

## Rules: meals

10. **One meal at a time, 2 base prices, 30 minutes.** At level 10 it costs 50 gold, at 30 130, at 60 250.

| Dish (PROPOSED names) | What it gives | Best for |
| --- | --- | --- |
| Salt mutton | +4 Stamina | Big blows |
| Herb bannock | +4% to all resistances | Acts 3 and 4 |
| Bone broth | 0.25% of Life regenerated per second | A hero who dodges a lot |

11. **No meal heals at once.** Life keeps its share when the maximum changes: 60% before is 60% after, when he eats and when the meal ends (as with gear, 0010, rule 14).
12. **The time runs wherever the world runs, but not in towns.** Dying doesn't end a meal. A new one replaces the old, and its time starts again at 30 minutes, never more. The window says first: "Salt mutton, 12 minutes left, will be replaced".
13. **No dish adds damage.** Then nobody feels he must eat before a boss. There is no hunger (**M**): a hero who never eats is as strong as the balance tables expect.

## Rules: selling

14. **The trader takes anything from the bag** for a fifth of its price (0005), rounded down, at least 1 gold: at item level 60, 25 for a common piece, 75 for a magic, 200 for a rare. A unique counts as a rare. Worn pieces can't be sold. There is no "sell everything" button; silver is worth more to him.
15. **Buy-back:** the last ten pieces he sold, at what he got for them, until he leaves town. Each comes back exactly as it was, with its lining and its marks. Closing the game in town doesn't clear the list.
16. **Gold never becomes silver.** What the trader sold gives none when it is broken up, also after the smith has worked on it (0012, rule 2). A found piece that was sold and bought back gives what it would have given.

## What gold may never buy

- **Silver,** or anything that gives silver.
- **Weapons, rares and uniques.** They come off the floor; the smith improves them.
- **The top roll of a mod, or +1 to skills.**
- **Experience, skill points, or a way round a zone.**
- **More than five linings at work.** So a hoard or a farmed zone never buys a leap.

## What the player sees

17. **One window** (F within 3 m or a click, in both control schemes). Left: the shelf and the buy-back list, or for the cook the three dishes. Middle: the linings, for the piece he has chosen. Right: his worn things and the bag. It shows these facts:
    - His gold and his silver; the price on every piece; when he points at a bag piece, what he would get.
    - On a shelf piece the same page as in the bag: Damage and Toughness in percent, each differing line, and the worn piece beside it. Also "Gives no silver".
    - For each lining: what it gives, the change in Toughness, the price, and the lining it would replace. Combed wool has the small mark of 0010 for a line the totals don't count.
    - "New goods at level 31."
    - For a meal: what it gives, its price, and what is running with its minutes.
18. **What he can't pay** is greyed out and says what is missing: "1,820 gold, you have 1,377".
19. **On a find,** the comparison counts the lining he would lose, and names it: "Loses: Sheepskin, +3 Stamina".
20. **Buying:** right click or drag. A lining is held for 0.3 s, because it can't be undone. **Selling:** right click or drag from the bag. With a full bag nothing is bought: "Bag full".
21. **Every deal is settled and saved on its tick** (0011, rule 2).

## Worked example: a Warrior at level 30

He comes to Kilfarrow with 2,450 gold, about what the average hero has held back by then. His hauberk is a good rare from level 28. His boots are poor.

- **Sheepskin in the hauberk:** 28 × 65 = 1,820 gold. He has 33 Stamina from gear and passives, so 312 × 1.33 = 415 life. With 36 it is 312 × 1.36 = **424**.
- **What he leaves alone:** the boots. He expects to change them soon, and a lining would go with them.
- **Broth:** 130 gold. He regenerates 1% of his life a second, and now 1.25%: 5.3 instead of 4.2 life, doubled after 4 s without a blow.
- **Left:** 500 gold. Renewing one piece costs 8 × 65 = 520, so he sells one rare he can't use, of item level 30: 8 × 65 ÷ 5 = 104 gold.

Three levels later he finds a better hauberk, without a lining. It has to beat the old one **with** its sheepskin, and the page says so.

## What it does to the game

The story's planned 7,720 kills, as in the tools of 0010 and 0012. The average hero goes to the smith like 0012's patient player, buys from the shelf what makes him 3% better, lines a piece once he has worn it for 20 minutes, keeps back the price of one Renew, and always eats.

<!-- gold:start -->
_Generated by `tools/design/gold_sim.py` from 60 simulated heroes of each kind. Do not edit by hand._

What the average hero takes in and spends, in gold (how often):

| Act | From mobs | Sold | Smith's deals | Shelf | Linings | Meals | In his purse at its end |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1,485 | 119 | 72 | 213 (3.7) | 224 (0.2) | 112 (2.0) | 984 |
| 2 | 5,907 | 360 | 2,526 | 116 (0.8) | 2,636 (2.0) | 553 (5.6) | 1,420 |
| 3 | 12,261 | 584 | 4,196 | 93 (0.4) | 6,698 (3.0) | 858 (5.4) | 2,421 |
| 4 | 20,471 | 805 | 5,812 | 100 (0.3) | 5,666 (1.9) | 1,084 (5.0) | 11,035 |
| Story | 40,124 | 1,868 | 12,606 | 522 | 15,223 | 2,607 | 11,035 |

Stronger is damage / seconds he lasts in his act's usual pack, against the hero who never buys, without meals:

| The player | Gold left at level 60 | Smith's deals in the story | Longest wait for an upgrade: usual / unluckiest 1 in 10 | Stronger at level 15 | 30 | 45 | 60 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Never buys (the patient player of 0012) | 69% | 15 | 30 / 44 min | - | - | - | - |
| **Average: buys what is better, lines what he keeps, eats** | 26% | 16 | 30 / 48 min | +2% / +1% | +1% / +5% | -2% / +8% | -4% / +10% |
| Hoarder: sells all, buys nothing before level 50 | 35% | 15 | 30 / 44 min | +0% / +0% | +0% / +0% | +0% / +0% | -2% / +11% |

Power of the average hero, damage and time alive as one number (the root of their product), at level 15 / 30 / 45 / 60: +1.6% / +3.2% / +2.9% / +2.8%; with salt mutton in him +3.4% / +4.8% / +4.3% / +4.1%.

Power of the hoarder hero, damage and time alive as one number (the root of their product), at level 15 / 30 / 45 / 60: +0.0% / +0.0% / +0.0% / +4.4%; with salt mutton in him +1.8% / +1.6% / +1.5% / +5.7%.

How much longer a meal keeps him alive in his act's usual pack, standing still / avoiding half the blows (median):

| Dish | Act 1 | Act 2 | Act 3 | Act 4 |
| --- | --- | --- | --- | --- |
| Salt mutton | +3.5% / +4.0% | +3.2% / +3.7% | +2.8% / +3.2% | +2.5% / +3.0% |
| Herb bannock | +0.6% / +0.6% | +1.4% / +1.7% | +1.9% / +2.2% | +2.2% / +2.5% |
| Bone broth | +2.8% / +6.7% | +2.7% / +6.3% | +2.5% / +5.7% | +2.2% / +5.2% |

What unlearning every skill point would cost by decision 0001 (not charged now), against the average purse then:

| Level | Points | One point | All of them | In his purse | All of them, of his purse |
| --- | --- | --- | --- | --- | --- |
| 10 | 9 | 25 | 225 | 516 | 44% |
| 20 | 19 | 45 | 855 | 1,107 | 77% |
| 30 | 29 | 65 | 1,885 | 1,417 | 133% |
| 40 | 39 | 85 | 3,315 | 2,498 | 133% |
| 50 | 49 | 105 | 5,145 | 4,560 | 113% |
| 59 | 58 | 123 | 7,134 | 11,035 | 65% |
<!-- gold:end -->

- **Gold has a use.** He ends with about a quarter of it. Over four other sets of dice it is 25 to 27%, and the target is 15 to 35%.
- **He never has to grind.** He makes as many deals with the smith as the hero who never buys, and the fixed zones expect nothing from the shop.
- **He gets a little stronger, and mostly tougher.** With 300 heroes of each kind: +3.1% at level 30, +3.6% at 45, +3.1% at 60; with a meal +4.7%, +5.1% and +4.4%. The limit is about 5%. **As time alive alone it is more:** 8% at levels 45 and 60, and about 11% with a meal, for 1 to 2% less damage. The balance tables of doc 04 don't count this, nor the smith yet.
- **Hoarding pays nothing.** He saves until level 50 and then lines all five pieces: +4.4% at level 60, +5.8% with a meal, which is a little over the limit. Until then he plays without.
- **It doesn't shorten the wait for an upgrade.** That is the smith's work. For the unluckiest in ten the longest wait is even 3 minutes longer, 47 instead of 44 (300 heroes), since a lined piece is harder to beat. OPEN: this is 2 minutes over 0012's target of 45.
- **Act 1 has too little gold for a lining,** about 1,000 at its end. The first one comes early in act 2.
- **The built zones hold only 17% of these kills.** Until the rest is there, a tester will see about a sixth of this gold, and prices will feel far too high. Test with a hero who is given the purse of the table.

**What was tried** (180 heroes of each kind, unless it says otherwise):

| Change | Gold left | Power at 30 / 45 / 60, no meal | |
| --- | --- | --- | --- |
| **As above** (300) | 26% | +3.1 / +3.6 / +3.1% | |
| Linings cost 14 base prices | 45% | +4.3 / +4.8 / +4.3% | All five are always lined: no choice left |
| Linings twice as strong | 31% | +5.1 / +7.9 / +7.6% | Lasts 17% longer. Too much |
| Seven magic pieces on the shelf, not four | 24% | +2.9 / +4.1 / +4.1% | No need |
| He buys at once, without waiting | 26% | +2.8 / +3.8 / +3.7% | Much the same: impatience costs him little |

**Tried and dropped: ordering a rare.** He named the place and one line, paid 16 to 24 base prices, and chose one of three rares made for it. It used up the gold, but he wore only 19 to 30% of what he paid for when it was made a band behind the finds, and with better goods, 27 to 54%. With weapons to order too, damage rose by 21%. A 2,500 gold order that usually disappoints is a slot machine. (45 to 60 heroes, an earlier state of the tool, so these numbers can't be made again with it.)

## Unlearning skills (#124)

It **stays free** (**M**). This is what the gold table says for later. The last table above has 0001's rate, 5 + 2 × level for each point.

- **That rate is too dear beside linings.** In the middle of the story, unlearning everything costs more than the average hero has. Once, at level 59, it takes 7,134 gold and leaves him with about 9% of all his gold, under the target's 15%.
- **Recommended rate, when it is switched on: 3 + level for each point,** about half. Everything costs 957 gold at level 30 and 3,596 at 59. Once near the end leaves him about 18%. One full unlearning in each act comes to about 6,900 gold and leaves about 10%; that is for the player who wants it.
- **Recommended time:** not before (1) linings are built, (2) all four acts can be played, and (3) logged playthroughs end with at least 20% of their gold unspent. Until players know the skills, a price only punishes trying them.

## Edge cases

- **Hero stronger than his zones:** a level 30 hero who has never been beyond level 22 gets a level 22 shelf, and it still changes once a level. Linings cost 28 × 49 = 1,372 gold, and give the same. He gains by it once, and pays for it in experience (doc 03).
- **He enters a higher zone without gaining a level:** the shelf stays. Linings cost the new price from that tick.
- **The last place in the bag:** he can buy one piece. Buy-back needs a place too.
- **Selling an eleventh piece:** the oldest on the list is gone for good.
- **He sells a lined piece:** the lining adds nothing to the price. The same when it is broken up.
- **Resistance at 75%:** linen and bannock add nothing there, and the window shows +0.
- **The meal ends in a fight:** no sound over a warning. Its picture blinks for the last 30 s.
- **Gold is a whole number,** at every price and every sale.

## What a save must hold

| Kept | How |
| --- | --- |
| Shelf | The hero's level it was made for, and its seven places: an item, or empty once bought |
| Buy-back | Up to ten items, each with the gold he got. Emptied when he leaves town |
| On an item | `lining`: one of the three ids, left out if there is none. Bought pieces have 0011's `no_silver` |
| Meal | The dish and the seconds left |

Put right in 0011's way: an unknown lining or dish is dropped, more than 30 minutes becomes 30, a shelf that can't be read is made anew, and a buy-back price is worked out from the item. An item keeps its lining's id and not its number, so it follows today's table.

**Nothing to gain by reloading:** the shelf is saved on the tick he arrives, before he can see it, and no other deal has chance in it.

## What this changes elsewhere

- **0005:** its "later spec" for vendors is this one. Its prices stay. The price of a rare now only matters for selling.
- **0012:** unchanged. Its "Gold is no limit here" still holds.
- **0011:** the four rows above. **0010:** the comparison counts linings (rule 19).
- **0013 (interface, [PR 475](https://github.com/warrennufc/ArpgDevelopmentProject/pull/475)):** two things to settle. In its bag, right click wears a piece; while the trader's window is open it sells it. And its rule "one window at a time" holds only if the bag is **part of** the trader's window, not a second one. It also has no place yet for a running meal: PROPOSED, a small picture with its minutes beside the life vessel.
- **Bestiary:** the Fear Gorta "drinks your food buffs". A paid meal shouldn't be lost for good: PROPOSED, it is only stopped while he is near.
- **Story:** who the cooks are and when they are rescued. The simulation assumes the first one at level 10.

## Build order

1. Selling and buy-back (needs the bag, #8). 2. The shelf. 3. Linings. 4. Meals. Each works without the next.

## Out of scope

The look of the window, a stash, buying bag places, prices that change with the story, food found in the wild, levels 60 to 100.

## How to test

Done with this spec: `test_gold_sim.py` checks the prices below, that no round of buying and selling pays at any level from 1 to 100, and what lies on the shelf. `gold_sim.py --check` fails when the tables above are out of date.

For the build, automatic, numbers read from `vendors.json`:

- **Prices:** at level 60 a common piece costs 125 and sells for 25, a magic 375 and 75. At level 1 a common costs 7 and sells for 1. A lining costs 980, 1,820 and 3,500 at levels 15, 30 and 60. One gold short, nothing happens and nothing is taken.
- **No loop:** every shelf piece at levels 1 to 60, bought, raised or renewed, and sold: always less gold than before. Sold and bought back: exactly the same gold and the same item.
- **Shelf, 1,000 at each of levels 1, 12, 25, 47 and 60, for each class:** 3 common and 4 magic, no weapon or off hand, none of another class's material, every piece can be worn now, no mod above 0012's rule 8, no +1 to skills.
- **Refresh:** he buys one piece, then leaves and returns, visits another town, opens a fresh zone, closes and loads the game: the same six pieces. One level later: seven new ones. The game is closed on the tick after he arrives with a new level: the shelf is the same after loading.
- **Silver:** a bought magic piece gives 0, also after Raise, Renew and Rework. A found one, sold and bought back, gives 1.
- **Lining:** the level 30 example goes from 415 to 424 life. A second lining on the same piece replaces the first. It is still there after Renew, Raise, Rework, saving and loading. A weapon, an amulet and a ring can't be lined. Let go after 0.2 s, nothing is paid.
- **Meal:** at 60% life he eats mutton: 60% after (± 0.1 points), and again when it ends. After 29 min 59 s outside town it works, after 30 min 1 s it doesn't. Ten minutes in town take nothing off. He dies: it goes on. A second meal leaves only the second, with 30 minutes.
- **Window:** every fact of rule 17 is there. With it open, a right click in the bag sells and doesn't wear; with it closed it wears.

**Playtest (ten minutes, a level 30 hero, 2,450 gold, two good pieces and three poor ones):** what did you spend it on, and why that? Was there something you wanted and left? Did you ever sell a thing by mistake? After the next zone: did you look forward to the town?

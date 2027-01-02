# Spec 0012: The town smith

Owner: Design (numbers), Gameplay (deals, window), Story (names, what the smiths say), Art and Audio (the window, the hammer) · Status: PROPOSED by Design, except what M decided, marked **M**. Nothing of it is built yet.

Data: [`data/items/smith.json`](../../../data/items/smith.json), the only home of the numbers below. Simulation: [`tools/design/smith_sim.py`](../../../tools/design/smith_sim.py).

**Decided by M:** crafting works like a Path of Exile economy, with our own materials and rules; they drop from mobs and come out of broken-up gear; at town crafters they change a mod, raise an item's rarity or bring a base to the next band (spec 0005, 19 and 20 December). Gold scales in straight lines. Each act has one town, and the four towns' smiths already stand there.

## Goal

A hero who has found nothing better for a while can go and do something about it, and knows before he pays what he will get. The floor stays the place where the best things come from.

**The problem, in numbers.** From act 2 on, the unluckiest hero in ten waits about 100 minutes for an upgrade (spec 0010), and more loot doesn't shorten that. Target, PROPOSED there: **45 minutes**.

**References and the qualities matched.** (1) M's direction above. (2) Path of Exile, in principle: what you craft with is what you would otherwise leave on the floor, so every find is worth a little. (3) Diablo 3's Mystic, in principle: [one line of an item can be changed, out of a few offers, with the old one always among them](https://news.blizzard.com/en-us/article/11337855/reaper-of-soulstm-first-look-the-mystic), so a deal never makes an item worse. Our main deal, Renew, comes out of our own measurements below. Names, numbers and look are our own.

## Rules: silver

1. **One material: grave silver** (PROPOSED name, for Story: the coins and brooches the dead were buried with). It lies in a purse beside the gold, takes no place in the bag, and is saved.
2. **Breaking up an item gives it:**

| Common | Magic | Rare | Unique | An act's boss, the first time this hero kills him |
| --- | --- | --- | --- | --- |
| 0 | 1 | 3 | 3 | 10 |

   Nothing for common items, so nobody has to pick them up. A hero who breaks up every magic and rare item he doesn't wear gets about **50 an hour**.

   **Three things give none,** and the bag says so on the item: one whose item level is more than 10 below the smith's level (rule 5); one bought from a vendor; one dropped by an act's boss this hero had killed before. Otherwise a strong hero would break up act 1's gear by the hundred, leftover gold would buy silver, and a boss killed again and again on a fresh map would pay more than twice as much as playing on.
3. **He breaks things up anywhere, from the bag:** hold X over an item for 0.3 s, for a rare or unique 1.0 s. "Break up magic items" is a button in the bag, held for 1.0 s; it says how many and for how much silver, and leaves out those he can't wear yet and those with a better total (Damage or Toughness, spec 0010) than what he wears. It also leaves out lined pieces ([spec 0016](0016-gold-and-vendors.md)); breaking one up by itself takes 1.0 s, whatever its rarity. Worn items can't be broken up. It can't be undone.

*Why one material and not several:* every deal draws on the same purse, so a new kind of deal never makes the hero stronger by itself. It only gives him another choice.

## Rules: the deals

4. **Any town's smith does all of it.** He opens with F within 3 m or a click, in both control schemes. He works on items in the bag and on worn ones.
5. **The smith's level** is the hero's level, or the level of the highest zone the hero has set foot in if that is lower. Only Renew uses it, so nobody gets act 3 gear by farming act 1. Raise and Rework roll at the item's own level. An item the hero can't wear yet can't be worked on, and everything the smith hands back can be worn at once.

| Deal | What he gets | Gold, in base prices | Silver |
| --- | --- | --- | --- |
| **Renew** | The same item, brought up to the smith's level (rule 6). Nothing in it is chance: he sees the finished item before he pays | 8 | 20 |
| **Rework** | One line is replaced by one of two offers, or stays as it was (rule 7) | 4 | 20 |
| **Raise** common to magic | The lines it has stay; new ones come until it has 1 or 2 | 2 | 10 |
| **Raise** magic to rare | The lines it has stay; new ones come until it has 3, 4 or 5 | 5 | 30 |

   A base price is 5 + 2 × item level, as at the vendor (spec 0005): of the smith's level for Renew, of the item's own level for the others. Prices are rounded up to whole gold and silver. Common to rare costs 1 + 2 + 5 = 8 base prices with the plain item itself, what a vendor takes for a rare.

   **Weapons cost more:** a two-handed one 3 times, a one-handed axe or wand 2 times, a skean 1.5 times. Both hands together then always cost 3 times a piece of armour (the axe and the targe, 2 + 1).
6. **Renew.** The item level becomes the smith's level, unless it was higher already. The base becomes the newest band of its own line that this level allows, if that is newer than the one it has: same slot, same material, same weapon. Then every mod climbs to the **next** tier it has, if the smith can make that one (rule 8, counted from the new item level), and keeps its place in the range: a roll in the middle stays in the middle. A base's own bonus keeps its place too. Rings, torcs and belts have no bands, so only their mods climb. If neither the base nor any mod would gain, the deal can't be bought. An item far behind climbs one tier each time.
7. **Rework.** He picks the line first. The offers are two different mods of the same kind (a prefix for a prefix, a suffix for a suffix), rolled by spec 0005's odds and never a mod it already has on another line; the old mod may come back with a new roll. Where only one fits, as a targe's prefix, there is one offer, and the window says so before he pays. Mods that belong to a class are the hero's own, also on a ring that dropped for another class; Raise does the same. **An item has one line that can be reworked:** from the first rework on, only that one, as often as he likes. It is marked with a small hammer in the tooltip.
8. **The smith works one step behind the finds.** New tiers open at item levels 1, 8, 16, 25, 35, 45 and 55 (spec 0005). Whatever he rolls or raises is made as if the newest of these steps the item has reached were still shut: at item level 47 a find can have what opens at 45, and his work stops at what opens at 35. Below item level 8 there is no step to lose. Chest and targe Stamina and a staff's cast speed keep their free tier. A mod that is better already stays as it is. A few mods skip steps (movement speed, life regen, life on hit); of those he can sometimes make the best there is. Damage, defences and attributes have a tier at every step, so **the top roll of those always comes off the floor.**
   **+1 to skills he never makes,** nor does he raise it: that line is only ever found.
9. **Limits that stay as they are:** at most 1 + 1 mods on a magic item and 3 + 3 on a rare, no mod twice, fewer where a slot runs out (spec 0005). The level an item needs is worked out anew by 0005's rule. Uniques can't be worked on until they have a spec.

## Rules: what the player sees

10. **The window:** the item on the left, the deals under each other, and on the right what he gets, with the two totals of spec 0010, Damage and Toughness. Renew shows the finished item. Rework shows the two offers beside the old line, and the old one is the marked choice. Raise shows how many lines will come, and how likely each number is.
11. **A deal he can't pay** is greyed out and says what is missing: "20 silver, you have 14". Nothing else is hidden.
12. **Paid is paid.** Gold, silver and the dice are settled on the tick he pays, and the game saves on that tick, so quitting never takes back a roll. In a Rework, choosing an offer is a second deal, settled and saved on its own tick. Until then the item has its old line, and it keeps it when the window closes in any way: Esc, walking off, another deal, or the game ending.
13. **How it feels:** one hammer blow on the tick he pays, and the item's new numbers light up once. No waiting, no progress bar. The blow is the smith's own sound, never a combat sound.

## Worked example: a Warrior's axe at level 25

He still carries a magic Ash-Hafted Sparth from level 17: 22-31 damage, +6 Physical damage (the top of tier 2), +10 Strength (the bottom of tier 3). He is level 25 and stands in a level 25 zone.

- At 25, a find can have tier 4. The smith stops at tier 3.
- **Base:** Iron Sparth, band 3, 32-47. **Physical damage:** tier 2 to 3, still at the top: +8. **Strength:** already tier 3, stays +10.
- A hit averages 26.5 + 6 = 32.5 before and 39.5 + 8 = **47.5** after, 46% more.
- **Price:** the base price at 25 is 55. 8 × 55 × 3 = 1,320 gold, and 20 × 3 = 60 silver: a good hour of breaking things up, for the strongest single deal in the game. The same for his hauberk costs 440 gold and 20 silver.

## What it does to the game

Four kinds of player, the same drops for each. An upgrade makes him at least 3% better at damage and staying alive together.

<!-- smith:start -->
_Generated by `tools/design/smith_sim.py` from 120 simulated heroes of each kind. Do not edit by hand._

| The player | Longest wait for an upgrade: usual hero | Unluckiest 1 in 10 | Upgrades an hour, act 2 / 3 / 4 | Of them from the floor | Deals an hour |
| --- | --- | --- | --- | --- | --- |
| Never goes to the smith | 72 min | 103 min | 2.9 / 2.9 / 2.3 | 2.9 / 2.9 / 2.3 | 0.0 |
| **Goes when he has found nothing for 20 minutes, picks the best deal** | 30 min | 43 min | 3.9 / 3.6 / 3.2 | 2.5 / 2.0 / 1.5 | 1.5 |
| Goes as often, always renews his oldest piece | 42 min | 58 min | 3.6 / 3.4 / 3.0 | 2.6 / 2.3 / 1.6 | 1.7 |
| Spends all he has at every visit | 40 min | 53 min | 4.4 / 4.1 / 3.7 | 2.2 / 2.0 / 1.4 | 2.6 |

How much stronger he is than the same hero without a smith (damage / seconds he lasts in his act's usual pack):

| The player | Level 15 | Level 30 | Level 45 | Level 60 |
| --- | --- | --- | --- | --- |
| Goes when he has found nothing for 20 minutes, picks the best deal | +1% / +0% | +15% / +5% | +12% / +9% | +15% / +15% |
| Goes as often, always renews his oldest piece | +0% / +0% | +6% / +5% | +7% / +8% | +11% / +13% |
| Spends all he has at every visit | +3% / +2% | +14% / +10% | +13% / +14% | +19% / +22% |

The patient player's deals: 76% renew, 7% rework, 7% raise to magic, 10% raise to rare. Of all the gold he found, 71% is left at level 60.
<!-- smith:end -->

- **The target is about met for a player who thinks about it:** 40 to 48 minutes for the unluckiest in ten, depending on the dice (`--seed` 1 to 4 and the table). One who renews his oldest piece without thinking waits about an hour instead of 100 minutes, and nobody is worse off than without the smith.
- **The floor stays ahead where the story is long.** In acts 2 and 3 more than half of his upgrades are found. In act 4 it is a little under half; OPEN, uniques don't bring it back ([0017](0017-unique-items.md)).
- **He gets stronger, but not by leaps.** PROPOSED limit: about **20% more damage and 20% longer alive** at most, at the end of each act and compared with no smith, for the patient player (up to 21% with other dice). The eager one is a little over it at level 60. **The balance tables of doc 04 don't count the smith yet.** Once he is built, the average hero has to be worked out again with him and enemy life from act 2 on set anew; until then fights would be easier than their targets.
- **Gold is no limit here.** Most of it is left over, for vendors, for unlearning skills (#124) and for the endgame. Silver is what he saves up.

**What was tried** (120 heroes, the patient player):

| Change | Wait, unluckiest 1 in 10 | Damage at level 60 | |
| --- | --- | --- | --- |
| **As above** | 43 min | +18% | |
| Without Renew | 91 min | +9% | New lines are a gamble: the better the hero, the more often he loses it |
| Only Renew | 41 min | +22% | Does the work alone. The others are there for choice, not for the wait |
| Renew costs 30 silver | 51 min | +11% | Too dear |
| The smith makes the best tier too | 42 min | +22% | No faster, and no find would be special |
| The smith stops two tiers below | 50 min | +17% | Slower, and hardly weaker |
| Weapons cost 2 times instead of 3 | 40 min | +46% | The weapon is then always the right thing to buy |

"Make me a new rare for this slot" was tried and dropped: a random rare rarely beats what he wears, and a player who bought one at every chance waited as long as without a smith.

**What the simulation leaves out:** one-handed weapons, movement speed, cooldowns and skill levels count for nothing in it, and it visits a town every ten minutes of fighting, about one zone as built so far. It knows each item's worth exactly; a real player knows the two totals.

## What this changes elsewhere

- **0005:** its "crafting comes later" now points here. **0010:** so does its open point about the wait.
- **Saves (#16, [spec 0011](0011-saving-and-loading.md)):** it now holds the purse of silver, and on an item `reworked`, `base_roll` and `no_silver`, with what happens when one of them is wrong. A Rework saves twice, when he pays and when he chooses.
- **Towns (World & Levels):** nothing new; the `smith` services are there.

## Build order

1. Silver and breaking up (needs the bag, #8). 2. Renew with its window: it does most of the work. 3. Raise. 4. Rework. 5. Design's new balance tables, in the same week as step 2.

## Out of scope

Vendors' stock, uniques, moving a mod from one item to another, recipes, levels 60 to 100 (where a hero could renew for ever; the endgame spec has to look at it), the look of the window.

## How to test

Done in this pull request: `test_smith_table.gd` (the data), `test_smith_sim.py` (the rules as the simulation plays them), and CI fails when the table above is out of date.

For the build, automatic, with a fixed seed, numbers read from `smith.json`:

- **The example:** the axe above becomes an Iron Sparth 32-47 with +8 and +10 for exactly 1,320 gold and 60 silver. Renewing it again at level 25 can't be bought.
- **Renew, every base and mod the hero can wear, at levels 1 to 60:** never a number lower than before, also for a band 4 piece at a smith's level of 29; never a tier above rule 8 unless it was there; +1 to skills unchanged; each roll at its old place in the range (± rounding), and the item can be worn at once.
- **Level:** a level 30 hero who has never been beyond a level 22 zone gets his item renewed to level 22, a level 20 hero in a level 30 zone to level 20. Raised or reworked, an item of level 12 stays at level 12 and its new lines are of tier 1.
- **Rework:** 10,000 on a rare: always a prefix for a prefix, never a mod twice, both offers different, odds as in 0005 without +1 to skills (± 1 point). A targe of item level 50 whose prefix is reworked has one offer. A Warrior never gets a Mage's mod on a ring that dropped for a Mage. After the first, the other lines can't be chosen, also after saving and loading, renewing and raising. Keeping the old line leaves the item as it was, but for the mark.
- **Raise:** 10,000 from each rarity: the old lines are untouched, 60 / 40% have 1 / 2 and 50 / 35 / 15% have 3 / 4 / 5 mods (± 1.5 points); a targe stops at 4, for +1 to skills would be its second prefix.
- **Price:** one silver or one gold short, nothing happens and nothing is taken. A skean costs 30 silver to renew, two cost 60; raised to rare at item level 20 it costs 338 gold.
- **Breaking up:** one of each rarity gives 0, 1, 3 and 10. Letting go of X after 0.2 s, or after 0.9 s on a rare, breaks nothing. "Break up magic items" leaves every other rarity, a magic item he can't wear yet and one with a better total. At a smith's level of 40 a rare of item level 30 gives 3 and one of 29 gives 0; a bought one gives 0. The boss pays 10 once; killed again on a fresh map he pays 0, and so do his items.
- **Paid is paid:** the game is closed on the tick after paying for a Rework: gold and silver are gone, the old line is there, and the line is marked. Closed right after choosing: the new line is there. Esc and walking off keep the old one. Closed after a Raise: the same new lines are there.

**Playtest (ten minutes, a level 25 hero, 60 silver, three old pieces):** did you know what you would get before you paid? Did you spend it all at once or save it? After the next zone: would you still bend down for a yellow label?

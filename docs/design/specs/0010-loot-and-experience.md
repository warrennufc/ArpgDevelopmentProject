# Spec 0010: Loot on the ground, picking it up, and experience

Issue: #8 · Owner: Gameplay (drops, labels, bag, XP), Art (item models, beams), Audio (drop sounds), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. Nothing of it is built yet. What an item *is* (bases, mods, rarity odds) belongs to [spec 0005](0005-gear-levels-and-stat-ranges.md); how much XP a kill pays and a level costs belongs to [fundamentals 03](../fundamentals/03-levelling-and-zone-difficulty.md). This page is the way from the kill to the hero's body.

**Decided by M:** no potions; about 75% of drops are for the hero's class; common white, magic blue, rare yellow, unique deep amber-gold with a tall beam; hovering an item shows green and red differences against what is worn; gold is a drop from level 1; killed mobs stay dead; death costs nothing; the game saves only at waypoints, campfires and towns; 1 skill point a level; both control schemes are equal.

## Goal

A kill can pay, and you know it at a glance: something flies out, lands with a sound you learn to love, and its colour says how much to care. Picking it up never gets in the way of the fight. Deciding whether it is better takes two seconds.

**References and the qualities matched.** (1) M's rules above. (2) Spec 0005: "know in two seconds whether it is an upgrade". (3) Spec 0008: contrast does the work, and red warnings come first. (4) Genre principles: Path of Exile's rarity sounds tell you what dropped before you look; Grim Dawn takes gold up by walking over it; Diablo 3 sums an item up in damage and toughness. Principles only; the look, sounds and words are ours.

## Rules: the drop

1. **Rolled on the killing tick.** The tunable numbers are in [`data/items/drops.json`](../../../data/items/drops.json), their only home; the game and Design's simulation both read it. A normal mob drops an item 10% of the time, a magic one 15%, a rare one always 1 or 2, a boss always 3, of which 2 are rare for sure **and for the hero's class** (PROPOSED). Elites use the rare row until they get their own (PROPOSED). Gold follows `gold.json`, separately. Summoned mobs, training dummies and neutral animals (gulls, goats, moths) pay no XP and drop nothing. Hostile beasts such as the crab and the wolf are mobs like any other. If the hero found no unique in the act, one of the boss's three items is a unique on the first kill (PROPOSED, [0017](0017-unique-items.md), rule 12).

   **"For the hero's class"** means the item passes the class roll of spec 0005 without rolling it. The kind of item is drawn first, as always, so a boss doesn't drop more weapons than anyone else. Then:

   | Kind | A sure rare | Any other drop |
   | --- | --- | --- |
   | Weapon or off hand | One his class can hold, each kind as likely | 75% his class |
   | Armour | His own material 62.5%, a hybrid led by it 37.5% (below item level 11 always his own) | 50%, 30%, and 20% the others (below item level 11 about 71% his own and 29% the others) |
   | Amulet, ring, belt | Its mods are drawn from the list open to his class. It need not carry a mod only his class can have | 75% from his class's list |

   The third item is an ordinary drop. Both sure rares may be the same kind of item, and neither is promised to be better than what he wears.
2. **It flies out and lands where he can walk.** The item leaves the body on the killing tick and lands 0.35 s later, 0.8 to 1.6 m from where the mob died and at least 0.6 m from any other item. A spot counts only if the hero can walk to it from where he stands: not in a pool, on a crag, behind a wall, or down the drop the body fell over. With no such spot the search widens to 3.2 m, then to the free spot nearest his feet; only if that is taken too may two items lie on each other.
3. **How long it stays:**

| What happens | Items on the ground |
| --- | --- |
| He dies and comes back to the zone's start | Stay |
| He leaves by a waypoint or the way through, and returns to the same zone instance | Stay |
| He opens a fresh instance, or quits the game | Gone. If a rare or unique is still lying there, the game asks once: "Leave the Rusted Sparth behind?" (when he quits, as a line in the leaving window of [spec 0011](0011-saving-and-loading.md)) |
| Test floor, where mobs come back for ever | The newest 60 stay: the oldest common goes first, then magic, then rare, never a unique |

4. **Kills he doesn't live to see.** If a trap or a Bleed kills while he lies dead, XP and drops still come, and the spot is judged from the zone's start, where he will stand. A level then raises only the maximum; it doesn't wake him. Once he has left the zone, nothing there pays.

| Rarity | On the ground | Sound as it lands |
| --- | --- | --- |
| Common | Its model, label white | A dull knock of its material |
| Magic | Label blue | The knock and one soft bell |
| Rare | Label yellow, beam 1.5 m | A bright two-note bell, heard over a fight |
| Unique | Label amber-gold, beam 6 m (**M**: tall) | Its own three notes; other effects dip 3 dB for 0.5 s, **enemy warnings never do** |
| Gold | Coins, no label | Coins |

## Rules: labels

5. **A label appears when the item lands,** 16 px text at 1080p on a dark plate. Labels never overlap: a newer one moves up. Weapons only another class can hold have a hollow plate.
6. **The fight comes first.** A red ring is always drawn over a label, and a label that touches a ring or an enemy fades to 35% until it is clear.
7. **The floor hides** common items more than one band below the hero's level (spec 0005). Holding Alt shows them; over an item Alt also shows tiers and ranges, as 0005 says. A setting turns the hiding off.

## Rules: picking up

8. **Gold comes by itself** from 2.0 m, with no key, and shows a small "+14".
9. **Both schemes, two ways each.**

| | WASD and mouse aim | Click to move |
| --- | --- | --- |
| **F** (can be rebound) | Takes the nearest item within 2.0 m. Held, it takes one every 0.1 s. It skips hidden items unless Alt is held | The same |
| **Left click on a label** | Takes it if it is within 2.0 m. Farther off, the click is an attack like any other | He walks there and takes it at 1.0 m. Any other order cancels it |

10. **Loot never eats an attack.** A label takes a click only when that click would hit nobody: if spec 0003's aim lock finds a living enemy (under the cursor, within 1.0 m of it, or in the cone in reach), he attacks. Shift and click always attacks. What the button does is settled on the press: held after a label, it does nothing more; held after an attack or a walk, it takes no label. In a melee F is therefore the way to loot. Taking an item needs no animation and stops neither a run, a swing nor a dodge.
11. **The bag** opens with I; the game goes on behind it. It has **40 places, one item each,** whatever its size: no puzzle to sort. By the table below a zone (about 19 minutes) drops 28 items, 9 or 10 of them magic or better, so a hero who leaves the white ones fills it in about four zones, and one who takes everything in one and a half. With a full bag the item hops on the spot and "Bag full" shows, once a press.
12. **Dropping one:** drag it out of the bag, or Ctrl and click. It lands by rule 2, and F leaves it alone until he has been 3 m away from it.

## Rules: is it better?

13. **The tooltip shows the new item beside the worn one,** with each differing line in green or red (**M**), and on top **two totals: Damage and Toughness**, in percent for *this* hero, measured against a normal chaser of his own level.
    - **Damage** = weapon hit × (1 + main attribute and other damage bonuses) × average crit ÷ time of one basic attack.
    - **Toughness** = (life + Mana Barrier) ÷ share that gets through. That share = (1 − Dodge chance) × [Physical part × P + elemental part × (1 − his average resistance) × (1 − Block chance × 70%)]. P = (1 − Block chance) × (1 − Armor's share of the whole blow) + Block chance × 30% × (1 − Armor's share of the blocked blow), because Armor meets the blow after Block (fundamentals 02, step 8). The parts are his act's (`acts` in `fundamentals.json`); at a shared level, such as 15, the earlier act's. Linings ([spec 0016](0016-gold-and-vendors.md)) are left out of both totals, on both sides.
    - Both are two named functions, `damage_total` and `toughness_total`, built from the parts in `scripts/combat/combat_math.gd`, never a second set of formulas. A line neither counts (life regen, life on hit, movement speed, cooldowns, skill levels, stagger) has a small dot, so nobody thinks it was counted.
    - A ring is compared with each finger. A two-handed weapon is compared with both hands together, and a one-hander with a worn two-hander as if the other hand were empty. An item he can't wear yet says so in red: "Needs level 36".
14. **Putting it on:** right click in the bag swaps the two, anywhere, also in a fight. The old item takes the new one's place. A two-hander for two one-handers needs a second free place; without it, "Bag full" and nothing changes. Life and barrier **keep their share**: 60% before is 60% after, so a swap never heals. A barrier he didn't have before starts empty. A swap in the middle of a swing counts from the next one.

**Worked example: why the totals are there.** A level 12 Warrior wears four Rusted pieces; his Rusted Hauberk (19 Armor) has +6 Stamina and +8 Strength. A plain Riveted Hauberk (28 Armor) drops. The Armor line is green, +9. But he would lose 6% of his base life, part of his Armor bonus and 4% damage: life 169 to 160, Armor with its Strength bonus 51 to 60, so 34.2% to 37.5% of a Physical blow removed. Act 1 is 90% Physical, so Toughness goes from 169 ÷ 0.69 = 244 to 160 ÷ 0.66 = 241. The totals read **Damage −4%, Toughness −1%**. Leave it. Without them, most players would put it on.

## Rules: experience

15. **XP counts on the killing tick,** from any distance, whatever did the killing (a trap, a Bleed). Nothing to pick up.
16. **A level is felt, not announced.** On that tick the ember in his chest flares for 0.6 s, a low bell sounds, and the skill button shows a waiting point. No banner over the fight, no pause, no push on enemies, no free heal: life rises by what the maximum rose (doc 03). Several levels at once flare once.

## How it plays out

Measured with the real gear files and the drop rules above. An upgrade is an item that makes him at least 3% better at damage and staying alive together, so it leaves out swaps for a resistance or a skill.

<!-- pace:start -->
_Generated by `tools/design/loot_pace.py` from 240 simulated heroes. Do not edit by hand._

| Part of the story | Items on the floor an hour | He can use, magic or better | He can use, rare | Upgrades an hour | Longest wait for an upgrade: usual hero | Unluckiest 1 in 10 |
| --- | --- | --- | --- | --- | --- | --- |
| Act 1, to level 5 | 91 | 26 | 5.8 | 35.3 | 6 min | 11 min |
| Act 1, from level 5 | 88 | 26 | 6.7 | 7.8 | 26 min | 43 min |
| Act 2 | 87 | 26 | 6.2 | 3.0 | 53 min | 74 min |
| Act 3 | 87 | 26 | 6.2 | 2.9 | 61 min | 94 min |
| Act 4 | 87 | 26 | 6.3 | 2.3 | 63 min | 91 min |
| Whole story | 87 | 26 | 6.3 | 4.2 | 72 min | 98 min |

An act's last boss gives him an upgrade 36% of the time. In 2% of boss kills neither sure rare is one he can use.
<!-- pace:end -->

- **The first levels are right.** Something better every two minutes, and all nine places filled at about level 6.
- **Picking up is no chore.** A pack of seven normal mobs drops 0.7 items on average, and four or more only once in 370 packs.
- **OPEN: from Act 2 on, the wait is too long.** PROPOSED target: nine heroes in ten never wait more than 45 minutes; today the worst wait of the story is 98 for them. **More loot doesn't fix it.** Tried on 80 heroes a class, just before Mage gear was halved, which moved the worst wait from 99 to 100 (scripts: project files, `design/loot_pace_30dec/`):

| Change tried | Longest wait of the story, unluckiest 1 in 10 | Usual hero | Side effect at level 60 |
| --- | --- | --- | --- |
| As it is | 99 min | 71 min | |
| Normal mobs drop 15% instead of 10% | 91 min | 69 min | Weapons 5% stronger, and many more items to look through |
| Twice as many rares | 96 min | 71 min | Weapons and defences 4% stronger |
| Rare mobs always drop magic or better, for his class | 92 min | 69 min | Weapons 6%, defences 5% stronger |

A richer hero is harder to please, so his wait stays about the same. What helps is a way to **aim** for the piece he lacks: the town smith, [spec 0012](0012-the-town-smith.md) (PROPOSED), who brings it to about 45 minutes. So the drop numbers stay.

- **A boss never pays in another class's gear (PROPOSED, 31 December).** Until now four boss kills in ten had a sure rare made for somebody else, and one in twenty had two. Now none has. What is left in the line under the table is a one-handed weapon, a targe or a lantern for a hero who fights two-handed: his class can hold it, this hero doesn't want it.
- **It is a fairer reward, not a sure upgrade.** 480 heroes, acts 1 / 2 / 3 / 4. "Within 3 levels" also counts a piece he has to carry until he is high enough:

| The two sure rares | He puts one of the boss's items on at once | Within 3 levels |
| --- | --- | --- |
| Any class (until now) | 56 / 20 / 32 / 18% | 56 / 45 / 35 / 18% |
| **For his class (chosen)** | 60 / 23 / 41 / 21% | **60 / 52 / 43 / 21%** |
| For his class, and two different kinds of item | 60 / 22 / 41 / 20% | 60 / 52 / 43 / 20% |
| For his class, two kinds, always the newest band | 63 / 14 / 43 / 12% | 63 / 57 / 45 / 12% |

Two kinds gain nothing. Within 3 levels the newest band gains 2 to 5 points in acts 1 to 3, though in act 2 he must carry the piece more often first (at once: 14% instead of 23%). It loses 9 in act 4, whose boss drops level 61 gear to a hero whose story ends at 60. So the simple rule stays. The promise of a boss is **two rares made for him to hold up against his own**; one that surely improves him needs the aimed upgrades above, or the uniques.
- **The balance doesn't move.** Over three other seeds of 600 heroes each, weapon, attributes, Stamina and defences change by 0.1 to 0.4% on average, less than luck between two seeds (1 to 5%). All tables that rest on the average hero were rebuilt with it, and no balance target changed sides. (Scripts: project files, `design/boss_rares_31dec/`.)

## What this changes elsewhere

- **0005:** the drop numbers it states now live in `drops.json`, unchanged, except that a boss's two sure rares are always for the hero's class. Its promised drop simulation is `loot_pace.py` and `test_loot_sim.py`.
- **[Spec 0011](0011-saving-and-loading.md) (saves, #16):** the bag, worn items, gold and XP are saved at save points, items on the ground are not. Quitting anywhere but in town loses what came after the last save, and one window says so before; the question about a rare on the ground is a line in it.

## Out of scope

The bag's and tooltip's final art, vendors ([0016](0016-gold-and-vendors.md)) and crafting ([0012](0012-the-town-smith.md)), uniques ([spec 0017](0017-unique-items.md); below item level 12, and until they are built, a unique roll gives a rare with 5 mods), a stash, quest items, food, and levels 60 to 100.

## How to test

Automatic, at 60 and 120 Hz where time is measured, in both control schemes. Numbers are read from `drops.json`:

- **Data:** `test_drops_table.gd` (in this pull request) holds the file's shape and the values this page and 0005 state. CI checks that the table above is current.
- **Odds:** with a fixed seed, 100,000 level 40 normal kills give 10,000 items (± 300), 68 / 25 / 6.5 / 0.5% by rarity (± 1.5, 1.5, 0.8, 0.3 points), 75% of the weapons for his class (± 3). 100 bosses give 300 items, at least 200 of them rare. Every item records the class it was rolled for, and the sure rares are the first two rolled. For each class, all 200 of them were rolled for it: weapons it can hold, armour that leads with its material, jewellery with no other class's mod. With `sure_rares_for_class` off, about 23% are rolled for somebody else (over 1,000 bosses, ± 3 points). 100 dummies and summoned mobs give none, and no XP.
- **Landing:** 200 kills beside a wall, a pool, a crag and a ledge, the floor cleared in between: every item is 0.35 s (± 1 tick) later at a spot the hero then walks to. 30 items from one spot: all lie 0.6 m or more apart.
- **Staying:** one test for each row of rule 3, and one for a kill while he is dead: XP and item come, he stays dead.
- **F:** at 1.9 m it takes the item, at 2.1 m it doesn't. Held over ten items it takes them all within 1.0 s (± 2 ticks). It skips a hidden common item, and takes it with Alt. During a run, a swing and a dodge the hero's path and the contact tick are the same as without it.
- **Clicks:** a label under the cursor with an enemy 0.8 m from it: he attacks. The same with Shift and no enemy. A held attack swept across five labels takes none. With nobody near, in WASD a label at 1.9 m is taken and one at 5 m starts a swing; in click to move he walks there and takes it, and a new order on the way leaves it.
- **Gold:** taken at 1.9 m and not at 2.1 m, with no key.
- **Labels:** ten items on one spot: no two plates overlap. Over a chaser's ring a label is at 35% within one frame and the ring is drawn on top. A level 25 hero doesn't see a band 1 common, and does with Alt.
- **Bag:** the 41st item stays on the ground, with one message for a held F. A dropped item isn't taken again until he has gone 3 m away. A swap at 60% life leaves 60% (± 0.1 points). A two-hander for two one-handers with a full bag changes nothing.
- **Totals:** the worked example gives −4% and −1% (−3.7% and −1.2% before rounding), and a Ranger's Dodge, a Warrior's Block and a Mage's barrier each move Toughness.
- **XP:** a level 30 hero gets 56.9 for a level 23 rare (± 0.1), once, on the killing tick. A level gained at half life adds to life exactly what it adds to the maximum. Two levels at once flare once.
- **Sound:** with a unique landing during a chaser's wind-up, the warning's level is unchanged (± 0.1 dB).

**Playtest (five minutes):** fight three packs, then say without looking at the bag what dropped. Did you ever attack when you meant to pick up, or the other way round? Take the first three items you find: was each decision quick, and right?

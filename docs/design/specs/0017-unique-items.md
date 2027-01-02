# Spec 0017: Unique items

Owner: Design (rules, numbers), Gameplay (drops, effects, tooltip), Story (names), Art (one bespoke part each, the beam), Audio (the three notes), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. Nothing of it is built yet. None of it is in the Alpha (spec 0005).

Data: [`data/items/uniques.json`](../../../data/items/uniques.json), the only home of the numbers below. Simulation: [`tools/design/unique_sim.py`](../../../tools/design/unique_sim.py).

**Decided by M:** a unique's label is a deeper amber-gold, apart from the hero's ember, with a tall beam. Weapons belong to a class. The targe gives Block and no Armor. Zones and items never scale with the hero.

**Names are working names** for Story to change. There is no flavour text: story content is on hold.

## Goal

A unique changes **how** a skill, the dodge or a defence plays. The hero puts it on and plays a little differently the same minute. It is about as strong as a good rare, so it's a choice and never a must, and a good rare takes its place some hours later.

**References and the qualities matched.** (1) Diablo 3's legendary powers, in principle: an item is remembered for the one sentence that changes a skill, not for its numbers. Left aside on purpose: there the numbers on top grew until nothing else was worth wearing. (2) Path of Exile's uniques, in principle: fixed lines on a normal base, so a player knows what one is before he looks; many are worse than a good rare except in the build they were made for. (3) Spec 0005: two seconds to read an item. Principles only: names, effects, numbers and look are ours.

## Rules: the item

1. **What it is.** A normal base of `gear_bases.json` with **four fixed lines and one effect**. The four lines are ordinary mods of `gear_mods.json`, each allowed on that slot, material and class, never more than 3 prefixes or 3 suffixes. +1 to skills is never among them: that line stays with rares. (0005 allowed 4 to 6 lines. Four is enough: with more, the numbers would do the work instead of the effect.)
2. **How its lines differ from a rare's.** They are always the same four, and they fit together. But their tiers stay low: **from act 3 on no line reaches the best tier its level opens,** so a rare can always have a better one. In act 1 only two tiers are open, and both are in the range. All four together come to about a good rare (0.95 to 1.02 below), and the effect is what it's worn for.
3. **The rolls vary, the effect doesn't.** Each line rolls evenly inside its range, from the lowest value of its first tier to the highest of its last, at most three tiers. The base's own bonus rolls as always. Two of the same unique can therefore differ, and the better one is worth swapping in. The effect's numbers are fixed: nobody should have to look up whether his is a good one.
4. **Its level is its own.** Every unique has one fixed item level. It never rises with the mob that dropped it, with the hero or with the zone. The level he needs follows 0005's rule: the higher of the base's own and 80% of the item level of its best line's last tier.
5. **No two change the same thing.** Each names the one skill, dodge or rule it changes (`changes`), and no other may name that one, so effects never add up on one skill. Effects on **different** things still multiply each other, a mark with a stronger strike for instance; the line under the power table says how far that goes.
6. **An effect sets nothing off, so nothing can loop.** There are three kinds of extra damage:
   - **It changes the skill's own hit** (1, 3, 6): the same hit, the same crit roll.
   - **It adds a hit** (8, 10, 11): that hit has its own crit roll and does what the skill's hit does.
   - **It adds a burst** (2), as in spec 0009: Skill Power, damage bonuses and what the enemy takes more of, but no crit, and it does nothing else.

   Life on hit heals **once a cast**, whatever the kind. No extra hit or burst takes time off cooldowns, adds Momentum or a lodged arrow, or sets off another unique, and no effect makes a skill ready by itself.
7. **Bosses take them too.** No effect is switched off on a boss. Where one can't work there (a boss can't be drawn in), its card says so.
8. **Taken off, it's over.** What is stored on the hero, on the staff or in a body is gone at once; a second counted down stays counted down.

## Rules: the drop

9. **The odds stay.** A unique weighs 0.5 of 100 among the rarities ([`drops.json`](../../../data/items/drops.json)), times the mob's multiplier. That makes one in 2,000 normal kills, one in about 79 rare mobs or elites and 1.0% of an act boss's third item. *The simulation finds no fault in these odds themselves, but it finds one in what comes out:* only 3.6 uniques in the whole story that his class can wear, and **about a third of the heroes see none in act 2, in act 3 or in act 4.** Rules 11 and 12 mend that and leave `drops.json` alone.
10. **Which one.** Only uniques whose item level is at most the drop's own and at most 30 below it. Below item level 12 there is none yet, and the roll gives what it gives today: a rare with 5 mods.
11. **PROPOSED: always one he can wear, and first one for his hands.** One of his class or of any class: with the usual 75% one in four would be a tall beam and a let-down. **Can wear isn't can use,** so weapons and off hands for a setup he isn't holding as the mob dies come only when nothing else is open: a Ranger with two skeans gets the bow in act 1, for lack of another. Homes (rule 14) still show him the other setup. Other drops keep their 75%.
12. **PROPOSED: bad luck ends at the act's boss.** If this hero has found no unique in this act, the boss's **third** item is one, the first time he kills him. His two sure rares stay as they are. The act counts by the zone, and a unique counts as found when it drops, picked up or not.
13. **Duplicates.** One he hasn't found yet is four times as likely as one he has. Found again, it can be a better roll, or silver.
14. **Where to look.** Each unique has a home: one elite or boss of its act. When a drop from that mob comes up unique, it is **that mob's own**, unless he has had it or its level is too high; then rules 10 to 13 decide. The odds of a unique don't change, so it's a hint and no shopping list: an elite drops one in about 79 kills. Because of rule 4, the home's zone must be high enough: **zone level + 2 at least the unique's item level**. Zones have no levels in the data yet, so World & Levels checks this when they get them. The Barnacle Hulk of the Drowned Strand, for one, needs a zone of level 10.
15. **The smith can't work on it** (spec 0012, rule 9, stays). No Renew, Rework or Raise: renewed, a level 12 unique would be worn to the end, and the next ones would mean nothing. **PROPOSED: breaking one up gives 3 silver, like a rare, not 10** (X held for 1.0 s), and by 0012's own rule none when it lies more than 10 levels below the smith. The reason is measured below: with 10, the smith would make the hero too strong.

## Rules: what the player sees

16. **Colours.** Label, frame and beam are a deeper amber-gold, **`#CE9500`** (PROPOSED, for Art to confirm). Today's `#E8A21C` is too near the ember, whose three colours are in `art-direction.md`. Distance in ΔE00, 12 or more wanted:

    | | Ember `#FF8A2A` | `#FFA040` | `#FFC46A` |
    | --- | --- | --- | --- |
    | `#E8A21C` (now) | 13.8 | **8.9** | **9.4** |
    | **`#CE9500`** | 16.6 | 13.1 | 13.7 |

    Fires and beacons are ember-coloured too, so shape and stillness help: the beam is a 6 m still column with a hard edge, and ember flickers. The worn item never glows amber: the piece itself has **one bespoke part** that no base has.
17. **The sound** is spec 0010's: three notes of its own as it lands, other effects 3 dB down for 0.5 s, enemy warnings never.
18. **The tooltip,** from top to bottom: name; "Unique" and the base's name; the two totals, Damage and Toughness, with a dot for "has an effect these don't count"; damage or defence and the base's own bonus; the four lines; **a thin line, then the effect in full, in amber-gold, with its numbers**; the level he needs. Alt shows the ranges, and "Lives with: Bog Elk" once he has found it. If he can't use the effect (he hasn't learned the skill), the effect is grey and ends with "You don't know Hoar Ring".

    > **Corley's Paid Toll** · Unique Ash-Hafted Sparth
    > Damage +7%, Toughness −1% • *(made-up figures, against what he wears)*
    > 22-31 Physical damage · 12% more Stagger
    > Adds 4 Physical damage · 17% increased Damage (this weapon) · +6 Strength · +2% to Critical Strike Chance
    > *Sundering Strike spends all your Momentum: +24% bonus damage for each stack.*
    > Needs level 11

19. **The effect is seen in the fight.** Each has one small sign, in the skill's own colour and never in red, hostile green or the unique's amber: an arrow standing in a body, a lit staff head, a rim of light on the targe for each stored blow.

## The first set

Twelve: three for each class and three for anyone, three in each act. A Mage can wear six at once, a Warrior and a Ranger five: an axe for two hands leaves none for the targe, a bow none for the skean. The three Alpha weapons come first. All twelve sit in different places, so none competes with another. 0005's target is six an act; this is the first half.

<!-- items:start -->
_Generated by `tools/design/unique_sim.py` from `data/items/uniques.json`. Do not edit by hand._

| Item | Base, item level | Needs level | Its four lines | Home |
| --- | --- | --- | --- | --- |
| **Corley's Paid Toll** (Warrior, act 1) | Ash-Hafted Sparth, 12 | 11 | Adds 2-6 Physical damage; 10-24% increased Damage (this weapon); +3-9 Strength; +2-3% to Critical Strike Chance | Barnacle Hulk |
| **Breeda's Long Tally** (Ranger, act 1) | Ash Bow, 12 | 11 | Adds 2-4 Physical damage; 10-24% increased Damage (this weapon); +3-9 Agility; +2-3% to Critical Strike Chance | The Wrack Mother |
| **Orlan's Lit Crook** (Mage, act 1) | Ash Staff, 12 | 11 | Adds 1-3 Fire damage; 10-19% increased Damage (this weapon); 8-12% increased Spell Damage; +3-7 Intellect | The Wrack Mother |
| **Garvan's Borrowed Steps** (Ranger, act 2) | Tanned Boots, 22 | 21 | 15% increased Movement Speed; +3-7 Agility; +2-5 Stamina; +2-5 Dodge rating | The Púca |
| **The Rower's Count** (any class, act 2) | Topaz Ring, 24 | 7 | Adds 1-2 Lightning damage; +2-5 Stamina; Heal 0.12-0.14% of Life when an attack hits; +6-11% Frost Resistance | Fergal the Unlit |
| **The Door of Dunkeel** (Warrior, act 2) | Iron-Rimmed Targe, 25 | 21 | +2-4 Stamina; +2-3% Chance to Block; +3-9 Strength; +6-14% Frost Resistance | Dunkeel Warden |
| **The Netmender's Hauberk** (Warrior, act 3) | Scale Hauberk, 34 | 31 | +9-17 Armor; 27-39% increased Armor / Dodge / Mana Barrier (this item); +2-5 Stamina; +8-11 Strength | Bog Elk |
| **Brother Coll's Cowl** (Mage, act 3) | Ogham-Stitched Cowl, 35 | 31 | +7-13 Mana Barrier; 27-39% increased Armor / Dodge / Mana Barrier (this item); +8-11 Intellect; 4-6% faster Cooldown Recovery | Briar Knight |
| **Oona's Quiet Girdle** (any class, act 3) | Studded Belt, 38 | 35 | +5-6 Stamina; Regenerate 0.16-0.19% of Life per second; +12-17% Fire Resistance; +5-10% Chaos Resistance | Fear Gorta |
| **The Glassblower's Wraps** (Mage, act 4) | Solasi Wraps, 47 | 41 | +10-18 Mana Barrier; 33-48% increased Armor / Dodge / Mana Barrier (this item); +10-14 Intellect; +28-37% Critical Strike Damage | Shardbound |
| **Keelin's Way Home** (Ranger, act 4) | Bog-Iron Skean, 52 | 51 | Adds 4-5 Physical damage; 20-31% increased Damage (this weapon); +8-11 Agility; 13-18% increased Damage over Time | The Dullahan |
| **The Torc of Rathsolas** (any class, act 4) | Gold Torc, 54 | 40 | +5-6 Stamina; +2-4% to Critical Strike Chance; 4-7% faster Cooldown Recovery; Regenerate 0.12-0.19% of Life per second | Queen's Lanternguard |
<!-- items:end -->

**Distances** are between middles unless a card says edge. **"Bonus damage" adds** to the other bonuses (fundamentals 02); SP is Skill Power.

### Act 1

**1. Corley's Paid Toll** · Warrior, two-handed axe · meant for Reaper
> Sundering Strike spends all your Momentum: +24% bonus damage for each stack.

- **Plays:** he builds five stacks with sweeps, then cashes them in, instead of striking whenever it's ready.
- **Rule:** the stacks are read at the press and gone on the contact tick, if the strike hits anyone. Until then they still give their own +4% damage and +3% speed. The strike adds no stack itself. All it hits get the bonus; rank 3's second circle deals half of it, as it does of everything.
- **Edges:** a miss spends nothing. Cancelled by a Leap before contact: nothing spent. Stacks that run out during the wind-up still count. **During Red Harvest Momentum can't fall:** the strike counts at most five of his stacks, +120%, and spends none. On an Armoured enemy the bonus is worth most: one big hit, and Armor takes 21% of it.
- **Worked example, level 12:** the axe averages (26.5 + 4) × 1.17 = 35.7. With rank 2 (275% SP), 10% from Strength and five stacks, a usual strike is 35.7 × 2.75 × (1 + 0.10 + 0.20) = **128**. Paid out, it's 35.7 × 2.75 × (1 + 0.10 + 0.20 + 1.20) = **245**. Then his next five sweeps build up again.

**2. Breeda's Long Tally** · Ranger, bow · meant for Lane Warden
> Arrows of your basic attack stay in the body, 4 at most. Blast Shot bursts them, each for 35% Skill Power.

- **Plays:** four quick arrows into one body, then Blast Shot, and the crowd around it goes too.
- **Rule:** each basic arrow that hits lodges; each new one sets that body's 6 s anew. When Blast Shot's **own arrow or burst** hits a body, all its arrows burst on the same tick in a 2 m circle, and everyone in it, the body too, takes 35% SP for each. Physical, a burst by rule 6. Any number of bodies can hold arrows.
- **Edges:** if Blast Shot hits three bodies with arrows, all three burst, but an enemy is hurt by the largest one only, not by all three. A body that dies with arrows keeps them for what is left of the 6 s, as long as it lies there: a dead one in the middle can be burst too, when Blast Shot's circle touches it. A Nimble enemy that dodges the arrow has none. Arrows in a boss work as in anyone. Traps, Piercing Shot and thrown skeans lodge nothing.
- **Numbers:** four arrows are 140% SP on top of Blast Shot's 265%, every 5 s.

**3. Orlan's Lit Crook** · Mage, staff · meant for Long Burn
> Fireball lights the staff: your next 3 basic attacks are Fire, burst as wide as Fireball, deal +20% bonus damage and Ignite all they hit.

- **Plays:** Fireball is no longer the end of a burst of damage but its start. He has to stay and cast for three bolts.
- **Rule:** the staff is lit when Fireball **leaves it**, for 5 s. Each basic attack pressed in that time uses one of three. It deals its usual damage as Fire, +20%, to all within 2.5 m of where it bursts, and Ignites each for 25% SP over 4 s. A new Fireball sets it to three again.
- **Edges:** the stronger Ignite stays, as 0009 says: a bolt never replaces Fireball's own 40%. A lit bolt isn't a Fireball: it doesn't count for rank 3, costs Fireball nothing and lights no staff. Being Fire, it takes no Chill step from First Frost and adds no Shock. A lit bolt on a Frozen enemy doesn't Shatter it: it is a light hit. A miss uses one up. It sets off Whin Fire as any Ignite does.

### Act 2

**4. Garvan's Borrowed Steps** · Ranger, boots · meant for In and Out
> An enemy whose blow you Dash through takes 25% bonus damage from you for 3 s.

- **Plays:** he waits for the blow instead of leaving early.
- **Rule:** a blow or shot that would have hit him during Dash's untouchable 0.25 s (spec 0006) marks **the one who struck**, whatever the distance. The mark adds 25% bonus damage taken from this hero, beside Shock and Wither. Another blow sets the 3 s anew; it never adds up. Several at once mark all of them.
- **Edges:** a wind-up he merely leaves marks nobody: the blow has to fall, and where he is. Poison pools, burning ground and damage over time have no striker and mark nobody. Blows that his Dodge **stat** avoids don't count. A boss's ring counts once a Dash. Dash's distance, time and 3 s cooldown don't change.

**5. The Rower's Count** · any class, ring
> After each skill, the first basic attack that hits takes 0.75 s off your skills instead of 0.25 s.

- **Plays:** skill, swing, skill, swing. Two skills in a row waste a count.
- **Rule:** using a skill arms it once; a second skill before the swing doesn't arm it twice. The next basic attack that hits anyone takes 0.75 s off every skill's cooldown, once per attack as always, then it is 0.25 s again. **Never off the class dodge** (**M**).
- **Edges:** a miss keeps it armed. Second presses (Starlight, the way back) and the dodge don't arm it. A skill with no damage does. Two of these rings do no more than one (rule 5). *Why it can't loop:* every count needs a skill and a swing. Even the quickest skill in the game (0.20 s) and the quickest swing (0.40 s), both at the 75% speed cap, take 0.34 s; with the 0.75 s that is 1.09 s of cooldown a pair. The shortest cooldown, Ember Bolt's 3 s, is 2.14 s at the 40% cap, so **no skill is ever ready for the next pair.**

**6. The Door of Dunkeel** · Warrior, targe · meant for Gatekeeper
> Blocked hits load the targe, 3 at most. Shield Bash spends them, each for +20% Skill Power, and strikes a wide arc: 50% to those beside the target.

- **Plays:** he lets three blows come, then answers them all.
- **Rule:** each blocked hit, by chance or for sure, adds one; each lasts 6 s. Bash hits everyone in a 120° arc of 2.0 m. The aim-lock target takes 172% SP (rank 1) plus 20% for each stored blow; the others take half of that. **Only the target is staggered,** and rank 3's refund counts for him alone. The arc is there without a stored blow too.
- **Edges:** the stored blows are spent on the contact tick, hit or miss. A Bash cut off before keeps them. Hold the Line can fill it in one moment; a fourth blow sets the oldest one's 6 s anew. Blows from behind can't be blocked and load nothing. No Armor anywhere on it, as M decided.

### Act 3

**7. The Netmender's Hauberk** · Warrior, chest · meant for Reaper
> Leap's landing draws enemies within 4 m to you instead of pushing them away. They take 10% bonus damage from you for 2 s.

- **Plays:** the way out becomes a way in. He jumps into the middle and spins.
- **Rule:** on Leap's landing tick every normal and magic mob whose edge is within 4 m slides to 1.5 m from him in 0.20 s, along the straight line, and stops where it meets a wall, a drop or another body. It flinches and breaks off its attack, **but one enemy's attack at most once in 6 s;** drawn again sooner, it slides and strikes on. Those drawn take 10% more, so with Leap's 3 s the mark is gone for at least 1 s in 3.
- **Edges:** rares, bruisers, elites and bosses stand firm, aren't marked and go on with their attack. **That is the price:** he has no push left to get away with, and the crowd stands on him. One nearer than 1.5 m stays where it is, and is marked. Nobody is ever drawn over a ledge or into a pool. Leap's half damage in the air, distance and cooldown don't change.

**8. Brother Coll's Cowl** · Mage, head · meant for Icebreaker
> Hoar Ring opens at the cursor, up to 9 m away, and its way back deals 100% of its damage.

- **Plays:** the Mage's own shelter becomes a thing he puts down over there. It no longer covers his own feet unless he aims it there.
- **Rule:** the ring's middle is at the cursor, 9 m away at most; beyond that, at 9 m on the line. It needs a free line from him; a wall stops it there. Everything else is the skill's: out in 0.15 s with two Chill steps, back after 0.4 s. On the way back, whoever is inside takes the full damage once more, and only after that the Freeze is checked, so the blow never breaks its own ice.
- **Edges:** the way back is a second hit with its own crit, but life on hit heals once a cast. It adds no Chill: one cast alone still never Freezes an unchilled enemy. Whoever walks out escapes both. Rank 3's second ring still opens where the Blink began and deals its way back too; an enemy is hurt by one of the two. A boss is Chilled and Frozen by 0009's rules for bosses.

**9. Oona's Quiet Girdle** · any class, belt
> Your doubled life regeneration and your Mana Barrier's refill start after 2.5 s without a hit, not 4 s.

- **Plays:** two steps back in a boss fight are worth something. He learns to take a breath.
- **Rule:** both waits of the fundamentals are 2.5 s for him. How fast they fill doesn't change.
- **Edges:** a hit sets it back as before: also one the Barrier soaked and one he blocked, not one he dodged. Damage over time sets it back with each tick, as today. Storm Mantle still fills the Barrier at once. Without a Barrier only the regeneration gains. In a pack it does almost nothing: somebody always hits him.

### Act 4

**10. The Glassblower's Wraps** · Mage, gloves · meant for Stormglass
> Press Ball of Starlight again and it comes back to you, striking up to 5 times more.

- **Plays:** he throws it past them, steps aside and draws it through them again.
- **Rule:** a second press within the orb's 3 s turns it round, at every rank. It flies at 6 m/s toward where he **is**, and follows him, until it reaches him or 1.5 s have passed. On that way it strikes every 0.15 s within its usual radius, each strike as strong as on the way out and with one Shock, and each enemy at most 5 times more.
- **Edges:** there is one second press a cast, so rank 3's "stop it where it is" is given up while he wears them. Not pressed, the orb is as always. A wall stops it, and it hangs there for the rest of the 1.5 s. One Overload an enemy in 2 s, as for any burst. Life on hit heals once a cast. An enemy it flies straight through takes four or five each way; the sim always counts five and five, so its figure is a little kind.

**11. Keelin's Way Home** · Ranger, skean · meant for In and Out
> You can Step back at every rank, and the way back cuts all you pass for 70% of the Step's damage.

- **Plays:** in, one cut, and out through a different man.
- **Rule:** within 2 s of Cutthroat Step's landing a second press takes him back, by rank 3's own rules (30 m/s, within 9 m, stopped by a wall). Every enemy within 1.0 m of that line takes 70% of the Step's damage, once.
- **Edges:** it is a hit like the Step's, medium weight, with its own crit, and life on hit heals once for the two. It counts as neither a new skill nor a basic attack. The Step's cooldown started with the first press. He can be hit on the way. **With Knife in the Dark** the way back is never the attack out of hiding and doesn't end hiding; it hides him on landing, as that skill says. The hit of the way back counts for Envenom, as it is a hit with the skeans.

**12. The Torc of Rathsolas** · any class, torc
> While your dodge is ready and unused, you take 15% less damage.

- **Plays:** the dodge becomes something he holds. He walks out of the small blows and keeps Space for the one that matters, because pressing it costs him his guard for 3 s.
- **Rule:** from the tick the dodge is ready until the tick he presses it, everything he takes is cut by 15%, as its own step beside other cuts. The press ends it, before the dodge protects him. It comes back with the dodge, 3 s later.
- **Edges:** all damage counts, Damage over time too, tick by tick. It saves nobody from a killing blow as such and never moves him. Held, Frozen or Stunned he keeps it while the dodge is ready. A kept press (spec 0006, rule 9) fires on the tick the dodge is ready, so there's no guard in between.

## What they are worth

Each against the best of three rares of the same slot, base and level, on an average hero. 1.00 is that good rare. **Target, PROPOSED: 0.90 to 1.15 overall, at most 1.35 in its own niche, also for a player who hardly ever misses.** A build uses a unique when the skill is on its bar. "Played at 90%" is the best case when 90% of his blows, or of the fight, have Garvan's mark, the Hauberk's mark or the Torc's guard, instead of the usual 28, 25 and 60%. For the Hauberk that is more than the game allows: 2 s of every 3 at best.

<!-- power:start -->
_Generated by `tools/design/unique_sim.py` from `data/items/uniques.json`. Do not edit by hand._

| Item | Builds that use it | With them: boss | Pack | Overall | All builds of the class | Its lines alone | In its own niche | Played at 90% | Single rares that beat it |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Corley's Paid Toll | 2 of 2 | 1.10 | 1.04 | **1.07** | 1.07 | 0.97 | 1.12 (Reaper, boss) |  | 8% |
| Breeda's Long Tally | 2 of 2 | 1.05 | 1.07 | **1.06** | 1.06 | 0.95 | 1.08 (Lane warden, pack) |  | 10% |
| Orlan's Lit Crook | 2 of 2 | 1.01 | 1.16 | **1.08** | 1.08 | 0.98 | 1.15 (Long burn, pack) |  | 7% |
| Garvan's Borrowed Steps | 4 of 4 | 1.05 | 1.03 | **1.04** | 1.04 | 0.98 | 1.05 (In and out, boss) | 1.20 | 3% |
| The Rower's Count | 12 of 12 | 1.05 | 1.06 | **1.06** | 1.06 | 0.98 | 1.14 (Flint and steel, pack) |  | 4% |
| The Door of Dunkeel | 2 of 2 | 1.00 | 1.09 | **1.05** | 1.05 | 0.98 | 1.09 (Gatekeeper, pack) |  | 0% |
| The Netmender's Hauberk | 4 of 4 | 0.99 | 1.08 | **1.04** | 1.04 | 1.00 | 1.10 (Reaper, pack) | 1.33 | 4% |
| Brother Coll's Cowl | 1 of 4 | 1.06 | 1.18 | **1.12** | 1.03 | 1.01 | 1.18 (Icebreaker, pack) |  | 0% |
| Oona's Quiet Girdle | 12 of 12 | 1.10 | 0.98 | **1.04** | 1.04 | 1.00 | 1.13 (Icebreaker, boss) |  | 4% |
| The Glassblower's Wraps | 2 of 4 | 1.08 | 1.14 | **1.11** | 1.06 | 1.00 | 1.15 (Stormglass, pack) |  | 0% |
| Keelin's Way Home | 2 of 2 | 1.08 | 1.10 | **1.09** | 1.09 | 1.02 | 1.09 (In and out, pack) |  | 8% |
| The Torc of Rathsolas | 12 of 12 | 1.13 | 1.09 | **1.11** | 1.11 | 1.01 | 1.17 (Muster, boss) | 1.23 | 1% |

All the effects one hero can wear at once (at most six of the set), at level 54, every line left out: Warrior 1.25 (Reaper) to 1.35 (Gatekeeper); Ranger 1.29 (Lane warden) to 1.40 (Bog thief); Mage 1.34 (Long burn) to 1.66 (Icebreaker).
<!-- power:end -->

- **All twelve are inside the target.** The dearest is Brother Coll's Cowl, 1.12 with the one build that has Hoar Ring. For the class's other three it's just a cowl, so the class as a whole gets 1.03.
- **Strong in one kind of fight, by design.** On a boss the Cowl gives its own build 6%; the Door and the Hauberk give nothing there, because one enemy is no crowd. The Girdle gives nothing in a pack.
- **The Toll and the Tally go out of use.** In the written builds Sundering Strike leaves the bar after level 40 and Blast Shot after 37. From there their effect counts for nothing in the tables below. They drop from level 12 and a unique is worn for about two hours, so they have had their time.
- **All effects at once are strong on paper,** up to 1.66 (an Icebreaker), with the lines left out. In the story a hero finds four different ones and puts on three. OPEN for the endgame, where one could wear six of his own level.

## How many he sees

<!-- drops:start -->
_Generated by `tools/design/unique_sim.py` from `data/items/uniques.json`. Do not edit by hand._

| Drops | Uniques his class can wear, act 1 / 2 / 3 / 4 | By the story's end | Unluckiest 1 in 10 | Different ones | He puts on | See none in act 2 / 3 / 4 |
| --- | --- | --- | --- | --- | --- | --- |
| Uniques, with the odds of `drops.json` and nothing else | 0.3 / 1.1 / 1.3 / 0.9 | 3.6 | 2 | 2.9 | 1.8 | 32% / 28% / 35% |
| **This spec: one he can wear, and the boss makes up for an act without** | 1.1 / 1.6 / 1.8 / 1.4 | 6.0 | 4 | 4.0 | 3.1 | 0% / 0% / 0% |

| Drops | Longest wait for an upgrade: usual hero | Unluckiest 1 in 10 | Upgrades an hour, act 2 / 3 / 4 | Damage at level 60 | Seconds he lasts |
| --- | --- | --- | --- | --- | --- |
| No uniques yet: a rare with 5 mods instead | 72 min | 103 min | 2.9 / 2.9 / 2.3 |  |  |
| Uniques, with the odds of `drops.json` and nothing else | 73 min | 95 min | 2.8 / 3.0 / 2.4 | +3% | -1% |
| **This spec: one he can wear, and the boss makes up for an act without** | 73 min | 99 min | 2.6 / 3.0 / 2.3 | +5% | -0% |

A unique he puts on is worn for 2.1 hours until something replaces it, any other item from level 12 on for 2.0 hours (those still worn at level 60 left out).
<!-- drops:end -->

- **With rules 11 and 12 a hero sees six his class can wear, four of them different, and puts on three.** The unluckiest in ten still sees four. None goes through an act without.
- **The wait for an upgrade doesn't get shorter:** 99 minutes for the unluckiest in ten, 103 without uniques. Six pieces in ten hours are too few. That stays the smith's work.
- **They don't bring act 4's floor back,** as 0012 hoped: 2.3 upgrades an hour with or without them, and 1.5 instead of 1.4 once the smith is there. It needs another lever.
- **OPEN: a first unique is a big step at level 15.** All three of act 1 are weapons, and the boss hands one to whoever has none. Going into act 2 he then deals **about a third more damage** than without uniques, because few heroes have a good rare weapon by then. At level 30 it's 0 to 4%. Either we like act 1's boss to pay like that, or act 1 gets a piece that isn't a weapon in the second set.

**With the smith** (`--smith`, and the same with `--seed` 1 and 2; damage at level 60, the same hero with and without the smith):

| | These dice | Seed 1 | Seed 2 |
| --- | --- | --- | --- |
| No uniques | +18% | +17% | +19% |
| Uniques that break up for 10 silver | +24% | +25% | +22% |
| **Uniques that break up for 3 silver** | **+20%** | **+18%** | **+19%** |

0012 wants at most about 20%. What went over wasn't the effects: with every effect switched off it was still +25 and +23%. It was the silver. A unique can't be renewed, so its share goes into the other places, and above all into the weapon; 10 silver for each one he outgrew paid for more of that. With 3, as for a rare, uniques add nothing to the smith's share. At levels 15, 30 and 45 it is between 1 and 16%. He lasts 15 to 16% longer, as without uniques. **Together with the uniques themselves** (+5 to 6%) he is 24 to 26% ahead of a hero who has neither, which the new balance tables of doc 04 have to count.

**What was tried** (40 heroes a class, `--tried`):

| Change | He sees | None in act 2 / 3 / 4 | Damage at level 60 | |
| --- | --- | --- | --- | --- |
| The odds and nothing else | 3.6 | 32 / 28 / 35% | +3% | A third of the heroes misses the whole idea |
| Always one he can wear | 4.6 | 22 / 18 / 25% | +5% | Still one in five empty-handed |
| **That, and the boss makes up for an act without** | 6.0 | 0 / 0 / 0% | +5% | Chosen |
| The same, also for hands he doesn't fight with | 6.0 | 0 / 0 / 0% | +5% | 2.9 put on instead of 3.1, and a targe for an axe that needs both hands |
| A sure one from every act's boss | 8.6 | 0 / 0 / 0% | +9% | Too much, and a present is no find |

**What the simulation leaves out or assumes.** Homes (it can't tell an elite from a rare). That a player uses an effect as the rotation does: it waits for its stacks and never forgets. How often a blow is Dashed through (28% of the time marked on a boss, 20% in a pack), how often his dodge is ready and unused (60%), how many stand beside an arrowed body (2) and how many a Leap pulls in are **assumptions**, listed in `ASSUMED`. Movement speed counts for nothing. It works with two-handed weapons except where the item is a one-handed one, and it knows each item's worth exactly. Figures move by about 0.02 with other dice, and the niche by 0.03.

## What this changes elsewhere

- **0005:** four lines, not 4 to 6; uniques always for his class; the colour; 24 by level 60 stays the aim, 12 come first.
- **0010:** its placeholder stays only below item level 12. New: rules 11 to 14, and the colour. `drops.json` doesn't change.
- **0012 and `smith.json`:** a unique breaks up for 3 silver, not 10; "the uniques should bring it back" has its answer, no.
- **0011 (saves):** an item stores the unique's id and its rolls; the hero stores which uniques he has found and in which acts. An unknown id loads as the plain base with its lines, never as nothing.
- **0006:** two exceptions, the Hauberk's pull (rule 7) and the Torc's guard, which ends with the press. **Fundamentals:** 4 s and 0.25 s are values of the hero, not constants.
- **0013 (interface):** the effect line and its dot on the item page, and the rarity colour (its branch has `#DC9226`).
- **Art:** `#CE9500` in `art-direction.md` and in the clash sheet, with all three ember colours as pairs.

## Build order

1. The item: lines, rolls, tooltip, colours, beam, saving, with no effect (needs #114 and the bag). 2. Drops, rules 9 to 13. 3. The three weapons of act 1, one by one, each playable on the test floor before the next. 4. The Count, the Girdle and the Torc, which touch the hero's own rules. 5. The rest with their skills, as those are built. 6. Homes, when zones have levels.

## Out of scope

The other twelve; levels 60 to 100 (an endgame copy at a higher item level, or the smith's help, is a question for that spec); set items; a list of found uniques in the interface; vendors selling one (they never do); final names, stories, models and sounds.

## How to test

Done in this pull request: `test_unique_sim.py` (the data and the rules as the simulation plays them) and `unique_sim.py --check`, which fails when a table above is out of date. Both need a line in CI.

For the build, automatic, with a fixed seed, numbers read from `uniques.json`:

- **The item:** 10,000 of each: always the same four lines, each in its range, both ends reached (± 2% of the range), item level and level needed as in the table, whoever dropped it. A Warrior can't hold Breeda's bow.
- **The drop:** 1,000,000 level 40 normal kills give 500 uniques (± 70), all of them wearable by his class and of item level 10 to 40. A bow Ranger never gets Keelin's skean while another is open; a Ranger with skeans at item level 12 gets the bow. At a level 9 mob none, a rare with 5 mods instead. With one of two found, the other comes up 80% of the time (± 2 points).
- **The boss:** no unique in the act: his third item is one, the other two are rares for his class. One found before, also left on the ground: 1.0% (± 0.3) over 10,000. Killed again on a fresh map: 1.0%.
- **Home:** 1,000 forced uniques from a Bog Elk at level 40 to a Warrior without one: the first is the Hauberk, the later ones aren't always. To a Mage: never.
- **The smith:** all three deals are closed for it, with the reason. Broken up at a smith's level of 20, Corley's Paid Toll gives 3 silver; at 23, bought, or from a boss killed again, 0.
- **Nothing loops:** each effect with every skill of its class pressed as soon as it is ready for 60 s, on one dummy and on ten: no effect is ever set off by another, no heal more than once a cast, no cooldown below 0, the dodge's cooldown always 3 s.
- **1:** the worked example, 245 (± 1). A miss and a cancelled strike keep the stacks. In Red Harvest with ten: +120%, and ten after it. **2:** four arrows, Blast Shot: 140% SP extra to each of five within 2 m, no crit in 1,000; two arrowed bodies side by side hurt a third man once. **3:** three lit bolts, never four; after 5.1 s none.
- **4:** a blow on untouchable tick 1 and on the last one marks; one tick later it hurts and doesn't. A wind-up left early marks nobody. **5:** skill, skill, swing, swing: 0.75 and 0.25 s, and the dodge's cooldown untouched. **6:** three blocks: 172 + 60 = 232% SP to the target, 116% to the one beside; one stagger.
- **7:** seven normals spread evenly round him, edges 2 to 4 m away, end 1.5 m (± 0.1) from him in 0.20 s without overlapping, their wind-ups off. Drawn again 3 s later they slide, and their next wind-ups go on; 6 s after the first they break off again. The mark is gone after 2 s. A crab among them doesn't move and hits him. By a ledge nobody falls. **8:** at 12 m the ring opens at 9 m. An enemy at 10% Chill is hit twice and then Frozen; the Freeze holds. **9:** hit at 0 s: the Barrier starts on the tick of 2.5 s, without the belt at 4 s.
- **10:** an enemy that stands on its line both times takes 8 to 10 strikes and as many Shock, never 11. **11:** three on the line take 70% once each; 9.1 m away the key does nothing. With Knife in the Dark, hidden: the way back neither crits for sure nor ends it. **12:** a blow of 100 takes 85 with the dodge ready, 100 on the tick after the press and until 3 s later, 85 again then. A killing blow kills.
- **Taken off and put on again** in a fight: no stored stack, arrow or lit bolt survives.

**Playtest (ten minutes, a level 12 hero, first with a good rare, then with his act 1 unique):** what did you do differently? If the answer is "nothing", the item has failed, whatever the numbers say. Could you tell from the tooltip alone? In the dark, was the beam ever mistaken for the hero's ember? Would you take it off for a rare with better numbers?

## Questions for M

1. **Always one he can wear, first one for the hands he fights with, and the act's boss makes up for an act without?** Recommended: yes. Otherwise a third of the players see no unique in a whole act.
2. **Breaking up a unique gives 3 silver, as a rare does, instead of 0012's 10?** Recommended: yes. With 10 the smith goes over the 20% limit.

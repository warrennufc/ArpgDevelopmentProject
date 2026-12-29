# Ranger skills: Hunter, Rogue, Saboteur

Owner: Design · Status: **PROPOSED**, apart from the changes to the Skills tab (open point 6), which M approved. Built on the [shared standard](README.md); every timing and cooldown is PLACEHOLDER until the tempo pass (#67)

## The class in five lines

- **Rhythm:** the Kern is never where the blow lands. With the bow: stop, draw, loose, move. With skeans: in, cut, out.
- **Trees:** Hunter kills along a lane from 7 to 14 m. Rogue strikes a target in the moments it is open, and poisons what is left. Saboteur decides where the fight happens before it starts.
- **Bow:** Steady Aim (+10 points of crit per 0.5 s standing still, 30 at most) pays for standing still, so Hunter skills either pay you for stopping or let you move without losing it.
- **Skeans:** no Steady Aim and nothing in its place. Their rhythm comes from a rule every class has: a landed basic takes 0.25 s off each skill cooldown. At 0.40 s a cut, a Kern who keeps cutting gets a 5 s skill back in 3.1 s (bow: 3.6 s). Being in reach is what buys the next way in or out.
- **Weakness:** Dodge does nothing against ground areas, heavy telegraphed blows and damage over time, and there is no Block or barrier behind it. Skeans cut lightly, so Armour hurts them most.

**Heavy skills:** Pinning Shot, Beacon Arrow, Blackpowder Keg, Wrecker's Gambit.

Heavy skills fill 25 points of a Stagger bar, cannot be dodged by a mob that dodges, and lose least to Armor. In the cards, a **bonus** adds to every other bonus and a **multiplier** stands alone (README).

## Trap rules

These hold for Caltrops, Snare Trap and Blackpowder Keg. They are camp and hunting craft (forged spikes, a horsehair noose on a bent yew rod, a stolen keg with slow match), never magic, and each is thrown or set by hand with the bow or both skeans held in the other.

| Rule | Value |
| --- | --- |
| Throw | At the cursor, up to 10 m, 16 m/s in a low arc over enemies. Past 10 m it lands at 10 m; a wall stops it at the wall |
| Arming | 0.5 s after landing (30 ticks at 60 Hz, 60 at 120 Hz). Until then it does nothing and cannot be set off |
| Limit | 3 armed or arming at once, any mix. A fourth makes the oldest fall apart with no effect. Layered Ambush rank 3 raises this to 4 |
| Lifetime | 15 s after arming, then it falls apart. An opened Caltrops strip lasts 6 s and still counts towards the limit |
| By an enemy | An enemy's body entering the trigger area sets it off, bosses included. Enemies do not avoid, break or notice traps |
| By hand | While a trap skill is on cooldown, pressing its own key again shoots the armed trap of that kind nearest the cursor, within 12 m of you (skeans 10 m) and with no wall between. If two of that kind are out, only that one goes. It is a second press (README): a new key-down, at least 0.2 s after the throw left your hand; a held key never does it, and the slot icon changes while an armed trap is in reach. With none in reach the key does nothing. Once the cooldown is over, the key throws a new trap |
| The shot | Windup 0.20 s (12 / 24), recovery 0.15 s, then flight: arrow 28 m/s, thrown skean 24 m/s. Attack speed shortens the first two. It passes over enemies and hurts none, earns no 0.25 s, uses up no "next skill" bonus, starts no cooldown and sets no walk target. The dodge cancels it before release |
| Other attacks | Basic attacks and other skills never aim at a trap or set one off, so shooting into a crowd cannot waste one. **The one exception is Blast Shot from rank 3,** with the cursor within 0.6 m of an armed trap and no enemy under it. It may, because it already goes to exactly what is under the cursor, and because it costs a 5 s skill and adds its own burst round the trap: a choice, not a slip |
| Damage | Uses the hero's stats, and rolls crit (Steady Aim included), when it goes off. Damage over time is fixed when it is applied |
| Bosses | Take full trap damage. Root lasts half as long, then 6 s of immunity; slows cap at 30%; nothing moves them |
| Hero | Your own traps never hurt, slow or push you |

**Dodge cancel.** Before release, the dodge cancels the throw and refunds the cooldown. After release the trap is out and the cooldown is spent.

**How to read the cards.** Ticks are 60 / 120 Hz. "Standard" scaling means +0.5% damage per point of Agility and nothing from Stamina, Strength or Intellect. Armour cuts are worked out with the README's Armoured mob for one hit of the stated size, counting 100% SP as the on-level basic. "Medium" and "heavy" are stagger weights (README). Ranks 3 to 5 keep the rank 3 change.

## Tree maps

### Hunter (needs the bow)

| Tier | Points | Actives | Passives |
| --- | --- | --- | --- |
| 1 | 0 | Piercing Shot, Pinning Shot | Hawk on the Rath |
| 2 | 5 | Evasive Stance | Heron's Patience |
| 3 | 10 | | Woodkern's Stride (cross-tree), Fowler's Line (cross-tree) |
| 4 | 15 | Rain of Shafts | Hobbled Quarry |
| 5 | 20, level 30 | **Beacon Arrow** | |

### Rogue (needs paired skeans)

| Tier | Points | Actives | Passives |
| --- | --- | --- | --- |
| 1 | 0 | Twin Cut, Cutthroat Step | The Blind Side |
| 2 | 5 | Envenom | In and Away |
| 3 | 10 | | Leave Them to It (cross-tree), Parting Gift (cross-tree) |
| 4 | 15 | Smoke and Shadow | Held Breath |
| 5 | 20, level 30 | **Knife in the Dark** | |

### Saboteur (either weapon)

| Tier | Points | Actives | Passives |
| --- | --- | --- | --- |
| 1 | 0 | Caltrops, Blackpowder Keg | Patient Ground |
| 2 | 5 | Field Dressing | Driven Game (cross-tree) |
| 3 | 10 | | Yew-Dipped, Fast Country |
| 4 | 15 | Snare Trap | Layered Ambush |
| 5 | 20, level 30 | **Wrecker's Gambit** | |

The order gives a new Saboteur a pack kill at level 2 (the Keg, although it is the tree's signature), the class's only heal at level 6, and at level 16 the Snare Trap that makes both of the first two pay off.

## Core skill

### Blast Shot (`blast_shot`)

- **Role:** the one hit that works at any range with either weapon.
- **Does:** Bow: an arrow, 12 m, 28 m/s. Skeans: one thrown skean, 10 m, 24 m/s. It stops at the first enemy and bursts in a 2 m circle; the struck enemy takes the hit once, not the burst as well. It bursts at full range if it meets nothing. **Rank 3 (level 20):** with an enemy or one of your armed traps under the cursor, it flies over everyone in front and strikes that. You can pick out the caster at the back, or a keg in the middle of a pack; the trap rules say why this skill may do that and no other. An enemy under the cursor always wins over a trap.
- **Numbers:** bow windup 0.55 s, contact tick 33 / 66, recovery 0.45 s; skeans 0.45 s (27 / 54) and 0.35 s. Cooldown 5 s. 265 → 345% SP (a core skill grows 1.3 times, README). Budget (bow): (100 × 1.0 ÷ 0.65 + 125) × 1.0 = 279% (−5%); with skeans 323% (−18%). PR #32 shows 30 damage; this is 41 with a level 1 bow.
- **Scaling:** standard. Attack speed shortens the draw, never the flight.
- **Defences:** Armoured takes 21% off. Nimble can dodge the direct hit; the arrow then flies on. Veiled: a good opener on the barrier. No defence for the hero.
- **Crit, speed, DoT:** one crit roll for hit and burst. Medium weight. No DoT.
- **Control:** standard.
- **Reads as:** a single pale streak that ends in a flat silver ring.
- **Later:** full draw or an overarm throw; ring and splinter burst in pale silver; bow creak, twang and a flat crack, one short effort. Dust or spray lifts off the ground it hits.

## Hunter

### Piercing Shot (`piercing_shot`)

- **Role:** the lane shot: the more of them in a line, the better.
- **Does:** an arrow through every enemy in a line 14 m long and 0.8 m wide, 30 m/s, full damage to each. Walls stop it. **Rank 3:** passing through two or more enemies gives one step of Steady Aim (+10 points) at once, so a moving archer can line up a shot instead of stopping.
- **Numbers:** windup 0.45 s, contact tick 27 / 54, recovery 0.35 s. Cooldown 6 s. 230 → 345% SP. Budget: (100 × 0.80 ÷ 0.65 + 150) × 0.75 = 205% (+12%): a bow's basics stop at the first body, so its lane shot is paid more.
- **Scaling:** standard.
- **Defences:** Armoured takes 23% off. Nimble rolls Dodge one by one; a dodge does not stop the arrow. Veiled: strips the whole line at once.
- **Crit, speed, DoT:** crit rolls per enemy. Medium weight. No DoT.
- **Control:** standard. In click-to-move the arrow goes to the cursor and never walks you closer.
- **Reads as:** one long, thin straight line across the screen that does not stop at a body.
- **Later:** longer anchor at the jaw than the basic shot; a needle-thin silver trail that stays 0.15 s; whip of cut air and a tick per body. It parts smoke and rain along its line.

### Pinning Shot (`pinning_shot`)

- **Role:** stops one chosen enemy, now, at range.
- **Does:** 12 m, 28 m/s, first enemy hit. Roots it for 2 s (boss 1 s), then slows it by 25% for 4 s. A rooted enemy can still turn and attack what is in reach. An enemy immune to Root still takes the damage and the slow. **Rank 3:** while this Root holds, moving does not drain Steady Aim, so you can pin, walk to a better angle and shoot from full aim.
- **Numbers:** windup 0.50 s, contact tick 30 / 60, recovery 0.35 s. Cooldown 10 s. 170 → 255% SP. Budget: (100 × 0.85 ÷ 0.65 + 250) × 1.0 × (1 − 0.35 Root − 0.15 slow) = 190% (−11%): Hunter leads the class on a boss, and this pays for the lane shot.
- **Scaling:** standard. Root and slow times never change with stats.
- **Defences:** heavy, so Nimble cannot dodge it and Armoured takes only 29% off. Veiled: the Root works through a barrier. For the hero: a rooted melee enemy is a melee enemy that does not reach you.
- **Crit, speed, DoT:** can crit. No DoT.
- **Control:** standard. The rank 3 rule reads any movement, walk order or keys.
- **Reads as:** a thick short arrow standing upright in the ground through the target's foot, visible for the whole Root.
- **Later:** a downward-angled release; the shaft stays and shakes; a deep thud and wood creak. No glow. Cracks or splash at the foot.

### Evasive Stance (`evasive_stance`)

- **Role:** six seconds of shooting on the run.
- **Does:** for 6 s, your Dodge rating is raised and shooting no longer slows your walk. Steady Aim still drains when you move. **Rank 3:** every hit you dodge gives one step of Steady Aim (+10 points), so standing near danger becomes a way to aim.
- **Numbers:** no windup, takes effect on the press tick; recovery 0.20 s. Cooldown 20 s. +60 → +100% Dodge rating. No damage, so the formula does not apply. The skills tab says "+30% Dodge". Read as rating that would barely be felt; read as flat points it would put a good kit at the 90% cap.
- **Scaling:** raises the finished rating, gear and Agility (+0.25% each) included. Average gear at level 60 goes from 27% Dodge to 37 → 42%, about 20% fewer hits taken at rank 5; a good rare kit at 56% goes to 65 → 69%, 30% fewer. Stamina covers the hits that ignore Dodge.
- **Defences:** nothing against ground areas, heavy telegraphed blows or damage over time. It adds nothing to Armor or the barrier.
- **Crit, speed, DoT:** only through rank 3's Steady Aim. Cooldown recovery helps most here.
- **Control:** WASD keeps walking and shooting together. In click-to-move, hold the button to keep walking; each skill key fires at the cursor without a new walk target.
- **Reads as:** a low, side-on crouch with the mantle trailing behind in a long tail.
- **Later:** crouched strafe set, mantle swing; two faint pale after-lines at the shoulders, no aura; cloth snap and quick breath. Kicks up dust or spray at each step.

### Rain of Shafts (`rain_of_shafts`)

- **Role:** the bow's answer to a crowd, and to anything that hides behind one.
- **Does:** a volley on a 4 m circle, up to 14 m away, over walls lower than the hero and over enemies. First wave 0.4 s after release, then five waves in all over 2 s, each hitting everyone inside. **Rank 3:** when the first wave lands, the enemy nearest the centre is chosen, and waves two to five follow it at 2 m/s. Centre the first wave on the one that will run, and the rain goes with it. If it dies, the rain stays where it is.
- **Numbers:** windup 0.60 s, release tick 36 / 72, recovery 0.40 s. Cooldown 12 s. 270 → 405% SP over five waves (54 → 81% each). Budget: (100 × 1.0 ÷ 0.65 + 300) × 0.55 = 250% (+8%, for packs).
- **Scaling:** standard. Attack speed shortens the draw, not the fall.
- **Defences:** its bad match is Armoured, which takes 54% off such small hits. Nimble cannot dodge a ground area. Veiled: 2 s of steady hits also hold the barrier's refill back.
- **Crit, speed, DoT:** each wave rolls crit per enemy with the Steady Aim you have at that moment, so keep standing. Medium weight, counted once per cast for stagger. Not a DoT.
- **Control:** standard. The rank 3 rain follows the enemy, never the cursor, so it is the same in both schemes and leaves you free to aim or walk.
- **Reads as:** a round patch of upright shafts with short straight shadows falling into it.
- **Later:** a high two-step draw at the sky; silver streaks, shafts that stand 1 s and fade; a hiss, then a patter. Water in the patch dimples, leaves drop.

### Beacon Arrow (`beacon_arrow`), capstone

- **Role:** a short window in which careful shots hit much harder. It needs a plan for the next six seconds.
- **Does:** a burning arrow at the cursor point, 14 m, 24 m/s. It bursts in 5 m for Fire damage. Enemies caught by the burst are marked for 6 s, and the arrow burns exactly as long. Against a marked enemy your arrows have **+25 points of crit**, and **each step of Steady Aim you hold also gives +15% crit damage**, 45% at three steps. Traps, and anything that is not an arrow, get neither. Enemies that walk in later are lit but not marked.
- **Numbers:** windup 0.70 s, contact tick 42 / 84, recovery 0.50 s. Cooldown 60 s. 450% SP. Budget: (100 × 1.2 ÷ 0.65 + 500 + 600) × 0.55 × (1 − 0.35 mark) = 459%.
- **Why these numbers.** Priced with rank 5 skills, no gear and full Steady Aim. In 6 s an archer fits Pinning, Rain, Blast, Piercing and two basics: about 1,520% SP. The crit gain comes on top, in points of the non-crit value:

  | Against the mark | Crit without → with | Crit damage without → with | Value of a hit | Gain |
  | --- | --- | --- | --- | --- |
  | No Steady Aim | 5 → 30% | 150 → 150% | 1.025 → 1.150 | 12.5 points |
  | Three steps | 35 → 60% | 150 → 195% | 1.175 → 1.570 | 39.5 points, 600% SP |
  | Three steps, Heron's Patience rank 3 | 35 → 60% | 180 → 225% | 1.280 → 1.750 | 47 points, 714% SP |

  With the burst, the capstone is worth 1,050 to 1,164% on a boss, inside the 1,285% that the formula gives a single-target skill. An archer who cancels each recovery into the next skill fits six basics (1,850% SP) and reaches 1,320%, 3% over. Standing still is worth three to four times as much as shooting on the run, so the mark never switches Steady Aim off.
- **Scaling:** standard, plus every source of crit chance and crit damage. The 75% crit cap holds: 60% here leaves 15 points for gear, about one and a half good rolls (#323), so an archer in crit gear wants crit damage next.
- **Defences:** Fire goes past Armor and meets Fire resistance. Heavy, and a ground area, so Nimble cannot dodge the burst; it can still dodge marked arrows. Veiled: the best moment to break a barrier and kill before it refills.
- **Crit, speed, DoT:** the burst can crit but gains nothing from its own mark. Steady Aim and the mark are read when an arrow lands. It does not Ignite.
- **Control:** standard.
- **Reads as:** a low flame, under 1 m, on an arrow in the ground with a leaning trail of dark smoke, and a small flame mark above each marked enemy. It stays low on purpose: a tall one would look like the beam over a unique item.
- **Later:** lights the head at the chest ember, slow draw; ember-orange flame, warm light pool of 5 m, smoke that thins as the 6 s run out; a short roar, then steady crackle. Dry brush burns, rain steams off it.

## Rogue

### Twin Cut (`twin_cut`)

- **Role:** the Rogue's main damage on one target.
- **Does:** three cuts on the aim-lock target, reach 1.3 m, with the class's step-in (magnetism, reach + 2.0 m), then a crossing cut that hits everything in a 120° arc of the same reach, up to three enemies. If the target leaves reach, the remaining cuts still swing. **Rank 3:** if the target dies, the cuts left over go to the nearest enemy within 3 m, with a step to reach it.
- **Numbers:** contacts at 0.20, 0.32, 0.44 and 0.60 s (ticks 12 / 24, 20 / 39, 27 / 53, 36 / 72), total 0.80 s. The dodge can cut it short at any moment; the cooldown is refunded only before the first contact. Cooldown 5 s. 325 → 488% SP: three cuts of 60 → 90% and a last crossing cut of 145 → 218%. Budget: (100 × 0.80 ÷ 0.40 + 125) × 1.0 = 325%; the arc counts as a small splash. It gives 45% of the damage to two more enemies, 1.9 full targets in the table.
- **Scaling:** standard.
- **Defences:** Armoured takes 51% off the first three cuts and 32% off the last, so poison an armoured enemy first. Nimble rolls against each cut, which evens out the luck. Veiled: four fast hits are what a barrier fears.
- **Crit, speed, DoT:** each cut rolls crit. Light weight, the last cut medium. Speed shortens the gaps between cuts too. With Envenom running, four cuts are four stacks on the main target and one on its neighbours.
- **Control:** click-to-move walks into reach first; WASD does not.
- **Reads as:** two crossed pale arcs over the target, twice.
- **Later:** left, right, left, both hands crossing; thin silver arcs; four dry snicks on a rising pitch and one effort. Ichor on the ground, nothing more.

### Cutthroat Step (`cutthroat_step`)

- **Role:** the way in, and from rank 3 the way out.
- **Does:** a gap-closer (spec 0004 §2): up to 6 m at 30 m/s, 0.20 s at most, past the target to 0.5 m behind its far edge, with a turning slash of 180° and 1.2 m radius back towards it that lands on the arrival tick (spec 0003). It hits everything in the arc, so stepping through the front of a pack cuts the pack. You can take damage on the way. If the landing point is blocked, you stop at the nearest free point beside the target. With no target in reach, you travel the full 6 m toward the cursor and slash in front. **Rank 3:** press again within 2 s of landing to go back to where you started, same speed, no strike, once per cast. It works only while you are within 9 m of that point, so the way back takes 0.30 s at most (18 / 36). A wall in between stops you at the wall.
- **Numbers:** contact on arrival, 0.20 s at the full 6 m (12 / 24) and sooner on a shorter trip; recovery 0.40 s, which the next skill cancels. Cooldown 5 s. 150 → 225% SP. Budget: (100 × 0.60 ÷ 0.40 + 125) × 0.75 × (1 − 0.35 gap-closer) = 134% (+12%): the Rogue's only skill for a whole group before the capstone.
- **Scaling:** standard. Attack speed shortens the recovery, never the travel.
- **Defences:** Armoured takes 31% off. Nimble can dodge the slash, but you still count as having stepped past it (The Blind Side). Veiled: small, only a start. For the hero: it ends a melee enemy's aim on you, because most must turn.
- **Crit, speed, DoT:** crit rolls per enemy. Medium weight. No DoT of its own.
- **Control:** both schemes use the aim-lock pick. It never walks first: with the enemy beyond 6 m you travel the full 6 m toward the cursor. The way back is a second press (README) and ignores the cursor; the slot icon shows it only while you are within 9 m.
- **Reads as:** a low dark streak through the enemy, then a half-circle on its far side.
- **Later:** ducked shoulder-first run, pivot on the front foot; mantle blur and a silver half-ring, plus a faint footprint where you started while the return is open; cloth rush, scuff, slice. Puddles split along the path.

### Envenom (`envenom`)

- **Role:** damage that keeps going while you are out of reach.
- **Does:** for 10 s, each hit with the skeans adds a stack of Wither, 5 at most. Each stack lasts its own 5 s; a sixth replaces the one with least left. Every stack deals Chaos damage over time and gives 5% bonus Chaos damage taken, its own included. Thrown skeans count; traps do not. **Rank 3:** a hit on an enemy that already has 5 stacks throws one stack onto the nearest other enemy within 3 m, so a full target becomes the source for the rest.
- **Numbers:** windup 0.20 s, tick 12 / 24, recovery 0.20 s. Cooldown 20 s. A stack deals 30 → 45% SP over 5 s, instead of Wither's default 15% of the hit; five stacks deal 37.5 → 56% SP per second, their own bonus counted. With a hit every 0.4 s for the full time on one target: 498 → 747% SP over 15 s. Budget: (100 × 0.40 ÷ 0.40 + 500) × 1.0 × (1 − 0.15 for the help to other Chaos damage) = 510% (−2%).
- **Scaling:** standard, plus bonus damage over time. Fixed when each stack is applied.
- **Defences:** ignores Armor and Dodge, although the hit that carries it can be dodged. This is the Rogue's answer to Armoured. Veiled: the ticks stop the barrier from refilling.
- **Crit, speed, DoT:** cannot crit. Attack speed only shortens the climb to five stacks, 1.6 s at best without it.
- **Control:** standard. No target needed.
- **Reads as:** both blades run dark purple; poisoned enemies carry one to five purple beads in a row over their heads.
- **Later:** one blade wiped along the other; dark purple film and slow drips, never green; a wet scrape, then a soft hiss per stack. Drips smoke on wet ground.

### Smoke and Shadow (`smoke_and_shadow`)

- **Role:** ends a fight that has gone wrong, and opens the next one better.
- **Does:** hides you for 3 s with +40% move speed. Enemies lose you and go to where you were last seen; blows already started still land, and anything that reaches your true position still hurts. Landing a hit ends it. Setting a trap, Field Dressing, Envenom and the dodge do not. The hit that ends it deals more. A boss turns to where you vanished and strikes there for 1.5 s, then finds you. **Rank 3:** the smoke stays for 4 s as a 3 m cloud; stepping back into it hides you once more, for what is left of the 3 s and at least 1 s.
- **Numbers:** no windup, on the press tick; recovery 0.20 s. Cooldown 20 s. First hit +15 → +25% bonus damage (all of a Twin Cut counts as one hit). No damage, so the formula does not apply.
- **Scaling:** the bonus adds to those from Agility and gear. Move speed counts towards the +50% total cap. Stamina and life regeneration use the pause: 4 s unhit doubles regeneration.
- **Defences:** for the hero it is better than Dodge for 3 s, and it is one of the few answers to being surrounded. It adds no rating. Enemy defences do not matter to it.
- **Crit, speed, DoT:** DoTs you left behind keep running and do not reveal you.
- **Control:** in click-to-move the current walk order is kept, so you do not stop inside the smoke.
- **Reads as:** a grey ball of smoke, and a hero reduced to a thin dark outline with the warm ring still under the feet.
- **Later:** a pouch thrown down, a turn on the heel; grey smoke with a purple edge, no glow; a dull puff, then muffled steps. Wind and rain bend the smoke.

### Knife in the Dark (`knife_in_the_dark`), capstone

- **Role:** ten seconds of vanishing and striking, for a boss or a whole pack.
- **Does:** hides you for 1.5 s at once and starts a 10 s window. During it, each kill and each Cutthroat Step (either way) hides you again for 1.5 s, but not within 1.5 s of the last hidden strike. On the way in, hiding starts after the Step's slash has landed, so the slash does not end it; on the way back, it starts on landing. The first attack out of hiding always crits, deals an extra Chaos hit to everyone within 4 m of its target, and copies the target's Wither stacks to them. Hiding follows Smoke and Shadow's rules.
- **Numbers:** windup 0.20 s, tick 12 / 24, recovery 0.20 s. Cooldown 60 s. Extra hit 110% SP, counted for four hidden attacks: 440% SP. Six is the most the 1.5 s rule allows. Budget: (100 × 0.40 ÷ 0.40 + 500 + 600) × 0.55 × (1 − 0.15 hiding − 0.15 crits) = 462%.
- **Scaling:** standard, plus crit damage. Cooldown recovery matters through Cutthroat Step.
- **Defences:** the Chaos hit goes past Armor. Nimble can still dodge the strike, and then the hiding is spent. Veiled: extra hit and strike land together. For the hero: hidden for up to half the window.
- **Crit, speed, DoT:** the strike's crit is certain; the Chaos hit rolls on its own. Copied stacks keep their strength and start with a fresh 5 s.
- **Control:** standard.
- **Reads as:** the hero's outline blinking in and out, with a flat dark purple star on the ground at each strike.
- **Later:** reverse-grip downward stab, used nowhere else; purple star with a pale edge so it shows on dark floors; all other sound ducks for 0.2 s, then one deep stab. Nearby lamps dim for the window.

## Saboteur

### Caltrops (`caltrops`)

- **Role:** a line that enemies pay to cross.
- **Does:** a trap (rules above): a cord of iron spikes that lands as a strip **7 m long and 2 m wide, across your line of aim** and centred on the cursor point. Once armed, the first enemy to touch the strip pulls the cord, or your shot cuts it, and the spikes lie open for 6 s. Enemies on them are slowed by 30%, and for 1.5 s after they leave, and take a 6 s Bleed, once per strip. **Rank 3:** aimed within 4 m of you, the strip lies along your line of aim instead, from your feet outwards. Across, it stops a rush for a moment; along, everyone who chases you down it runs all 7 m, slowed and bleeding double, in a line made for Piercing Shot.
- **Numbers:** windup 0.30 s, release tick 18 / 36, recovery 0.25 s. Cooldown 10 s. Bleed 118 → 177% SP over 6 s standing still and double while moving. The table holds 177 → 266%, a target that moves half the time, and four of a pack of five, since a strip 2 m deep misses one that hangs back. Budget: bow (100 × 0.55 ÷ 0.65 + 250) × 0.55 × (1 − 0.15 slow) = 156% (+13%, Saboteur was last on packs); skeans 181% (−2%).
- **Scaling:** standard, plus bonus damage over time.
- **Defences:** ignores Armor, Dodge and Block: the opener against Armoured and Nimble. Veiled: ticks keep the barrier from refilling. For the hero: slowed chasers arrive one by one.
- **Crit, speed, DoT:** cannot crit. One Bleed per target, the one with most damage left stays. It states its own % SP, so the default 60% of a hit does not apply.
- **Control:** standard. The direction comes from the hero and the cursor point, so it is the same in both schemes; cast on release shows the strip before it is thrown.
- **Reads as:** a long, straight band of small pale three-pointed spikes on the ground.
- **Later:** a sidearm swing that lets the cord run out; dull steel glints, no aura; a rattle of iron, then small crunches. Spikes sink with a plop in water and mud.

### Blackpowder Keg (`blackpowder_keg`)

- **Role:** the pack killer, on your signal.
- **Does:** a trap that explodes in 4 m, over low walls. An enemy within 1.5 m lights a match that burns 1.0 s; by hand it goes off at once. **Rank 3:** set off by hand, it throws enemies 2.5 m straight away from the keg, so where you put it decides where they go. Behind a pack, it throws them to you; in front, away. Bosses stay put.
- **Numbers:** windup 0.40 s, release tick 24 / 48, recovery 0.30 s. Cooldown 14 s. 285 → 428% SP. Budget: bow (100 × 0.70 ÷ 0.65 + 350) × 0.55 = 252% (+13%, for packs); skeans 289% (−1%).
- **Scaling:** standard.
- **Defences:** Fire goes past Armor and meets Fire resistance. A heavy ground area, so Nimble cannot dodge it. Veiled: a large bite, best followed at once.
- **Crit, speed, DoT:** crit rolls per enemy when it blows, with full Steady Aim if you stood still for the shot. Heavy weight. It does not Ignite.
- **Control:** standard.
- **Reads as:** a small squat barrel with one bright spark, then a round orange blast.
- **Later:** two-handed swing and lob, the bow slung on the arm; ember-orange ball, black smoke, 4 m scorch; hiss, then a deep boom with a small camera kick. Brush burns, puddles jump.

### Field Dressing (`field_dressing`)

- **Role:** the only heal in the class.
- **Does:** heals a share of maximum life over 5 s and clears Bleed and poison from you at once. You can move, fight and be hit while it runs. **Rank 3:** while you stand still or are hidden, it works twice as fast, so the same heal can take 2.5 s if you find the room.
- **Numbers:** windup 0.30 s, tick 18 / 36, recovery 0.30 s. Cooldown 30 s. 20 → 30% of life. No damage: the whole budget goes to the heal.
- **Scaling:** Stamina makes it larger (+1% life per point). Agility, Strength and Intellect do nothing for it.
- **Defences:** covers what Dodge cannot: damage over time and the one blow that landed. It does not refill a Mana Barrier. No effect on enemies.
- **Crit, speed, DoT:** cannot crit. Cooldown recovery is its best stat; landed basics shorten it too.
- **Control:** in click-to-move, let go of the button to stand still. In WASD, let go of the keys.
- **Reads as:** a pale linen band wound round the forearm, with a slow ring closing at the feet.
- **Later:** teeth and one hand pull the knot tight; off-white cloth, no green and no glow; linen tear, a held breath let out. No world reaction.

### Snare Trap (`snare_trap`)

- **Role:** marks one enemy for death, and gathers its friends.
- **Does:** a trap with a trigger circle of 1.0 m radius. It Roots the first enemy in for 3 s (boss 1.5 s), and for 5 s that enemy takes bonus damage from you, Root or no Root. By hand, it catches the nearest enemy within 1.5 m, or springs empty. **Rank 3:** the rod whips the line in: the caught enemy and all others within 2.5 m are dragged to the trap's centre. Bosses are not moved, but what stands round them is.
- **Numbers:** windup 0.30 s, release tick 18 / 36, recovery 0.25 s. Cooldown 12 s. +14 → +28% bonus damage taken, added to Shock and Wither. No damage. Budget: (100 × 0.55 ÷ 0.65 + 300) × (1 − 0.35 Root) = 250% SP, 375% at rank 5, is paid as damage taken: at about 280% SP per second, 5 s of it is worth 196 → 392%.
- **Scaling:** nothing of its own; it raises everything else you do.
- **Defences:** cannot be dodged and works through a barrier. The bonus helps all damage, so it suits Armoured and Veiled alike.
- **Crit, speed, DoT:** crits and running DoTs both gain from it.
- **Control:** standard.
- **Reads as:** a bent rod that snaps upright with a taut line down to the enemy's leg.
- **Later:** kneel-free throw, the rod springs open on landing; plain wood and horsehair, one pale flick; a twang lower than the bow's, then creaking. Grass flattens towards the centre at rank 3.

### Wrecker's Gambit (`wreckers_gambit`), capstone

- **Role:** cashes in the ground you prepared.
- **Does:** throws a tarred charge up to 10 m. When it lands it blows, and so does every trap you have out, armed or not, one each 0.15 s, nearest to the charge first. Each blast is a 4 m circle of Chaos damage with one stack of Wither, on top of what that trap does anyway. An enemy takes at most four blasts. With no traps out you get the charge's single blast, which is the gamble.
- **Numbers:** windup 0.50 s, release tick 30 / 60, recovery 0.50 s. Cooldown 60 s. 145% SP per blast, 580% with four. It does not start or reset trap cooldowns and does not count towards the limit. Budget: bow (100 × 1.0 ÷ 0.65 + 500 + 600) × 0.55 × (1 − 0.15 Wither) = 586%; skeans 631%.
- **Scaling:** standard. Each stack adds 5% to the blasts that follow, so four blasts are worth about 7% more than the figure above.
- **Defences:** Chaos goes past Armor. A heavy ground area, so Nimble cannot dodge it. Veiled: four hits in 0.45 s break most barriers.
- **Crit, speed, DoT:** each blast rolls crit. The stacks last 5 s and deal no damage of their own.
- **Control:** standard.
- **Reads as:** dark purple rings going off one after another in a line across the floor.
- **Later:** overarm throw and a turn of the head away; purple-black rings with a pale rim, tar smoke; a run of booms, each a little lower. Loose props rattle in sequence.

## Passives

None is a plain stat. "Works with" says when a Kern who took it for another tree gets anything from it.

| Id | Tree, tier | Per rank (1 / 2 / 3) | Works with | Why take it |
| --- | --- | --- | --- | --- |
| `hawk_on_the_rath` Hawk on the Rath | Hunter 1 | Bow hits on enemies 7 m or more away deal +5 / 10 / 15% bonus damage | Bow | You hold your distance even when standing closer is safe |
| `herons_patience` Heron's Patience | Hunter 2 | At full Steady Aim, +10 / 20 / 30% crit damage. It adds to Beacon Arrow's 45%: 150 + 45 + 30 = 225% | Bow | Waiting for the last step pays; shooting at 20 points does not |
| `woodkerns_stride` Woodkern's Stride · **cross-tree: Rogue, Saboteur** | Hunter 3 | For 2 s after Dash, and during Evasive Stance, +5 / 10 / 15% speed | Any | Dash becomes an opening as well as an escape, at the risk of not having it when needed |
| `fowlers_line` Fowler's Line · **cross-tree: Saboteur** | Hunter 3 | A trap set off by your own arrow, with its key or with Blast Shot, deals +10 / 20 / 30% bonus damage | Bow | You give 0.35 s and your timing for a bigger blast |
| `hobbled_quarry` Hobbled Quarry | Hunter 4 | Bow hits on slowed or rooted enemies get a damage multiplier of 5 / 10 / 15% | Bow | You spend a slot on Pinning Shot or Caltrops to feed it |
| `blind_side` The Blind Side | Rogue 1 | Skean hits deal +5 / 10 / 15% bonus damage to an enemy that is winding up an attack, Staggered, Rooted or has lost sight of you, and for 1.5 s after you Step past it (every enemy your path or slash touched) | Skeans | You strike into the enemy's attack instead of waiting it out, and Step to make your own opening. It works alone against one enemy that always faces you |
| `in_and_away` In and Away | Rogue 2 | For 2 s after Dash or Cutthroat Step, +20 / 40 / 60% Dodge rating | Any | The first two seconds in are safe; staying is not |
| `leave_them_to_it` Leave Them to It · **cross-tree: Saboteur** | Rogue 3 | When you Dash or use Cutthroat Step, your Bleed, Wither and poison on enemies within 4 m last 1.0 / 1.5 / 2.0 s longer at the same rate; the table counts this as +10 / 15 / 20% bonus damage over time. Once until renewed | Any | Leaving a poisoned enemy stops costing damage; good with Caltrops |
| `parting_gift` Parting Gift · **cross-tree: Saboteur** | Rogue 3 | For 3 s after Cutthroat Step, your next trap arms at once and deals +7 / 14 / 20% bonus damage | Skeans | Traps become a melee opener instead of preparation |
| `held_breath` Held Breath | Rogue 4 | Once no enemy has been within 4 m of you for 1 s, your next skean skill gets a damage multiplier of 8 / 14 / 20%. It is kept while you stay clear and for 3 s after an enemy is within 4 m again | Skeans | Breaking off beats staying in, but each pause costs basics and cooldown |
| `patient_ground` Patient Ground | Saboteur 1 | Traps that land with no enemy within 4 m deal +8 / 16 / 24% bonus damage | Any | Ground laid before they come against a quick drop in the middle of them; it pulls against Parting Gift |
| `driven_game` Driven Game · **cross-tree: Hunter, Rogue** | Saboteur 2 | For 4 s after a trap catches an enemy, +5 / 10 / 15% speed | Any | A trap becomes the start of an attack with the weapon in hand |
| `yew_dipped` Yew-Dipped | Saboteur 3 | Traps add 1 / 2 / 3 stacks of Wither to what they catch: 5% bonus Chaos damage taken each, no damage of their own. Caltrops' wound becomes dark purple poison (Chaos): always 1.5 times the standing Bleed, never doubled by movement, and it can sit beside a Bleed | Any | Better on a boss that stands still, worse on a pack that runs through |
| `fast_country` Fast Country | Saboteur 3 | Slowed, rooted or Withered enemies deal 5 / 10 / 15% less damage to you | Any | A defence that works where Dodge does not, but only on prepared enemies |
| `layered_ambush` Layered Ambush | Saboteur 4 | Trap blasts get a damage multiplier of 7 / 14 / 20% against an enemy that another of your traps caught in the last 4 s. Rank 3: one more trap may be out | Any | One trap used well, or two used together |

**Caps.** Hunter: 15% bonus on bow hits, one multiplier (15%), 15% speed, no permanent crit chance. Rogue: a skean hit reaches 40% bonus (The Blind Side and Smoke and Shadow), a trap 20%, one multiplier (20%). Saboteur: 24% bonus on a trap, one multiplier (20%), 15% speed, 15% less damage taken. Beacon Arrow and Knife in the Dark give crit only for a few seconds a minute; averaged over a fight they are about 3 and 5 points.

## How the pieces work together

All at the ranks given, no gear, no crits, a plain on-level mob. SP at level 1 is 15.6 with the bow and 14.4 with skeans. With average gear counted, a normal mob's life is worth 513% SP to a bow at level 1, 809% at level 20, 1,035% at 30 and 1,302% at 60; to skeans 556, 876, 1,122 and 1,411% ([table](balance.md)).

1. **Gather and blow (Saboteur, bow, level 20 or more).** Snare Trap rank 3 drags everyone within 2.5 m into one heap. A Blackpowder Keg rank 3 lies beside it: 357%. The shot that sets it off is Blast Shot rank 3, which flies over the front rank and also bursts on everyone within 2 m of the keg: 305%. Together 662%, 84% of a level 20 mob's 785%, so whoever stands in both circles is a hit or two from dead. Anyone more than 2 m from the keg keeps a little over half its life. Without the Snare, few of them stand that close. While Blast Shot is on cooldown, the Keg's own key does the same for 357%.
2. **In, drop, out, throw (Rogue and Saboteur, skeans).** Cutthroat Step rank 3 through the pack (contact at 0.20 s, 188%), keg at your feet (released at 0.60 s, armed on landing by Parting Gift), press Step again to go back (0.80 s), then throw Blast Shot at the keg, over the heads of those already chasing you (released at 1.25 s, there by 1.50 s). Keg rank 3 with Parting Gift rank 3: 357 × 1.20 = 428%; Blast Shot rank 3: 305%. That is 733% for everyone near the keg, two thirds of a level 30 mob's 1,089%, and 921%, 85% of it, for those the slash also cut. The keg's own match blows it at about 1.7 s, without the throw-back, so there is no time to hesitate. The safe way is the Keg's key: released at 1.00 s, there by 1.25 s, with the throw-back but without Blast Shot's 305%.
3. **Pin, walk, light the beacon (Hunter).** Stand 1.5 s for full aim. Pinning Shot rank 3 holds a boss for 1 s, and a normal enemy for 2 s, in which you change angle without losing aim. Then Beacon Arrow, and Rain, Blast, Piercing and four basics on the marked target: 1,428% SP before crit (a bow basic is 83% SP). At full aim, 35% crit and 180% crit damage with Heron's Patience rank 3, that is 1,828%; marked, at 60% and 225%, it is 2,499%. Lose your aim and the mark adds only 12.5 points instead of 47. The mark stays on the boss wherever it goes. What costs you is having to run yourself, so fire the Beacon just after the boss's big attack, not before it.
4. **Leave them to it (Rogue).** Envenom rank 5 at 5 stacks deals 56% SP per second, and after your last hit the stacks run out one by one within 5 s: 233%. Leave with Dash and Leave Them to It rank 3 adds 2 s to each: 345%, a quarter of a normal mob's life at level 60 while you are nowhere near it. One second with nobody within 4 m also readies Held Breath, so the next Twin Cut rank 5 deals 488 × 1.20 = 586%. That is 98% more, for a second out and about 0.2 s until the enemy has followed you into reach, which is three basics (125%) that you did not land. (Stepping back in would spend it on the slash.) By itself the pause loses a little; it pays when you had to leave anyway, not as a habit.

## Builds

| Build | Weapon | Leads with | Plays like | Strong / weak |
| --- | --- | --- | --- | --- |
| **Lane Warden** | Bow | Hunter | Finds the line, pins the dangerous one, stands for the shot. From level 31 it adds kegs behind the pack for Fowler's Line | Bosses and long lanes / small rooms, being surrounded |
| **In and Out** | Skeans | Rogue | Step past, Twin Cut while the target is open, Envenom, Step back; the poison works while it waits | Single targets, armoured ones after poison / pack speed before level 60 |
| **Powder and Wire** | Bow | Saboteur | Kegs from level 2, a line of spikes in front, from level 16 a Snare to pull the pack in. Each trap goes off on its own key | Packs, defending a spot / a boss that will not stand still, before Piercing Shot joins at level 31 |
| **Bog Thief** | Skeans | Rogue and Saboteur, half and half | Carries the traps into the pack by hand, using Parting Gift | Packs at close range / no capstone until late, and no room on the bar for the heal |

Damage, kill times and survival of every build are in [balance.md](balance.md).

## Open points

1. **Skeans and the budget formula.** Skill Power makes one skean basic worth 42% SP, but the formula credits skill time as if a basic were 100%. Settled in the README: this is on purpose, because light basics do less damage a second, and balance.md shows Rogue level with Hunter only with it.
2. **Wither** follows #149: 5 s a stack, 5 stacks, each with its own time. Only Envenom's stacks deal damage, at the % SP its card states.
3. **Blind** is in the README. No skill here counts on it.
4. **Points in the other weapon's tree.** At level 100, 27 points go to a third tree. A bow Kern gets only In and Away and Leave Them to It from Rogue. Letting the skills tagged Self (Evasive Stance, Smoke and Shadow) work with either weapon would fix most of that. Needs Design's ruling, since the trees are weapon-locked.
5. **Ranges past 12 m.** Piercing Shot, Rain of Shafts and Beacon Arrow reach 14 m. Spec 0004 left longer bow ranges to this page; the camera has to show 14 m comfortably on every side.
6. **Changes to the Skills tab.** Skills not listed do what the tab says; rank 3 changes and rank growth are new everywhere. Approved by M on 26 Dec 2026. The numbers stay PROPOSED until playtested, and any line can still be taken back by itself:

   | Skill | The tab says | Here | Why |
   | --- | --- | --- | --- |
   | Caltrops | A 3 m patch that slows and Bleeds enemies | A strip 7 m by 2 m across the line of aim, with a slow that stays 1.5 s after leaving it | The round patch was too close to a known skill of another game |
   | Snare Trap | Roots the first enemy to step on it for 3 s | The same, and that enemy takes 14 → 28% bonus damage for 5 s. Now tier 4 | A Root alone gave the tree nothing against a boss |
   | Blackpowder Keg | The tree's signature: a thrown keg that explodes in 4 m | The same Keg, at tier 1 | A pack kill at level 2 |
   | Beacon Arrow | Marks enemies so your hits crit | Arrows on marked enemies get +25 points of crit, and +15% crit damage for each step of Steady Aim, for 6 s | A sure crit made Steady Aim worthless in the bow's best moment |
   | Evasive Stance | +30% Dodge | +60 → 100% Dodge rating | 30% as rating is barely felt, as flat points it reaches the cap |
   | Cutthroat Step | Step behind one target and strike, 10 s | Cuts a half-circle, 5 s (spec 0004) | The Rogue had no pack skill below the capstone |
   | Twin Cut | Four fast strikes on one target | The fourth also hits up to two neighbours | The same |
   | Smoke and Shadow | 3 s of stealth, +40% speed | The same, and the first hit out of it gets +15 → 25% bonus damage | It opens the next fight as well as ending this one |
   | Knife in the Dark | Attacks from stealth always crit and spread poison | The same, and it hides you itself, again on kills and Steps, and adds a Chaos hit | Smoke and Shadow alone gives one such attack in 10 s |
   | Field Dressing | Heals 20% of life | 20 → 30% by rank | Ranks need something to raise |
   | Wrecker's Gambit | All your traps detonate in a chain and inflict Wither | The same, plus a thrown charge that blows even with no trap out | Never a dead key |

7. **Saboteur on a boss at level 30** is still the weakest point in the class, about 21% behind Hunter. It is 13% behind on a pack, so the tree just passes on its better test.
8. **One trap key, two jobs.** When the cooldown ends just as you press to blow a trap, the key throws a new one instead. The slot icon shows which it will do; if playtests still show wrong throws, let the key keep shooting for 0.3 s after the cooldown ends.

## Sim tables

Blast Shot uses its bow row. Traps are priced for both weapons in their cards.

<!-- sim:actives -->
| id | tree | tier | tag | element | weight | cd | windup | recovery | dmg_r1 | dmg_r5 | dot_r1 | dot_r5 | dot_s | targets | area | riders |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| blast_shot | core | 0 | Ranged | Physical | medium | 5 | 0.55 | 0.45 | 265 | 345 | 0 | 0 | 0 | 2 | 1.0 | 0 |
| piercing_shot | hunter | 1 | Ranged | Physical | medium | 6 | 0.45 | 0.35 | 230 | 345 | 0 | 0 | 0 | 3 | 0.75 | 0 |
| pinning_shot | hunter | 1 | Ranged | Physical | heavy | 10 | 0.50 | 0.35 | 170 | 255 | 0 | 0 | 0 | 1 | 1.0 | 0.50 |
| evasive_stance | hunter | 2 | Self | none | none | 20 | 0 | 0.20 | 0 | 0 | 0 | 0 | 0 | 0 | 1.0 | 0 |
| rain_of_shafts | hunter | 4 | Ranged | Physical | medium | 12 | 0.60 | 0.40 | 270 | 405 | 0 | 0 | 0 | 5 | 0.55 | 0 |
| beacon_arrow | hunter | 5 | Ranged | Fire | heavy | 60 | 0.70 | 0.50 | 450 | 450 | 0 | 0 | 0 | 5 | 0.55 | 0.35 |
| twin_cut | rogue | 1 | Melee | Physical | light | 5 | 0.20 | 0.60 | 325 | 488 | 0 | 0 | 0 | 1.9 | 1.0 | 0 |
| cutthroat_step | rogue | 1 | Melee | Physical | medium | 5 | 0.20 | 0.40 | 150 | 225 | 0 | 0 | 0 | 3 | 0.75 | 0.35 |
| envenom | rogue | 2 | Self | Chaos | none | 20 | 0.20 | 0.20 | 0 | 0 | 498 | 747 | 15 | 2 | 1.0 | 0.15 |
| smoke_and_shadow | rogue | 4 | Self | none | none | 20 | 0 | 0.20 | 0 | 0 | 0 | 0 | 0 | 0 | 1.0 | 0 |
| knife_in_the_dark | rogue | 5 | Self | Chaos | medium | 60 | 0.20 | 0.20 | 440 | 440 | 0 | 0 | 0 | 5 | 0.55 | 0.30 |
| caltrops | saboteur | 1 | Trap | Physical | none | 10 | 0.30 | 0.25 | 0 | 0 | 177 | 266 | 6 | 4 | 0.55 | 0.15 |
| blackpowder_keg | saboteur | 1 | Trap | Fire | heavy | 14 | 0.40 | 0.30 | 285 | 428 | 0 | 0 | 0 | 5 | 0.55 | 0 |
| field_dressing | saboteur | 2 | Self | none | none | 30 | 0.30 | 0.30 | 0 | 0 | 0 | 0 | 0 | 0 | 1.0 | 0.35 |
| snare_trap | saboteur | 4 | Trap | none | none | 12 | 0.30 | 0.25 | 0 | 0 | 0 | 0 | 0 | 1 | 1.0 | 0.35 |
| wreckers_gambit | saboteur | 5 | Trap | Chaos | heavy | 60 | 0.50 | 0.50 | 580 | 580 | 0 | 0 | 0 | 5 | 0.55 | 0.15 |

A multiplier that touches only traps (Layered Ambush) is entered as `inc_skill`, because the format has no such stat.

<!-- sim:effects -->
| id | tree | tier | kind | stat | r1 | rmax | condition | up_boss | up_pack |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| evasive_stance | hunter | 2 | buff | dodge_pct | 60 | 100 | 6 s after the cast | 0.40 | 0.40 |
| hawk_on_the_rath | hunter | 1 | passive | inc_damage | 5 | 15 | bow hit from 7 m or more | 0.80 | 0.50 |
| herons_patience | hunter | 2 | passive | crit_damage | 10 | 30 | Steady Aim full, bow | 0.60 | 0.40 |
| woodkerns_stride | hunter | 3 | passive | speed | 5 | 15 | 2 s after Dash, or during Evasive Stance | 0.45 | 0.45 |
| fowlers_line | hunter | 3 | passive | inc_skill:blackpowder_keg | 10 | 30 | trap set off by your own shot | 0.80 | 0.70 |
| hobbled_quarry | hunter | 4 | passive | more_damage | 5 | 15 | bow hit on a slowed or rooted enemy | 0.45 | 0.40 |
| beacon_arrow | hunter | 5 | capstone | crit_chance | 25 | 25 | your arrows on a marked enemy, 6 s | 0.12 | 0.12 |
| beacon_arrow | hunter | 5 | capstone | crit_damage | 45 | 45 | as above at three steps of Steady Aim, 15 for each step | 0.12 | 0.12 |
| blind_side | rogue | 1 | passive | inc_damage | 5 | 15 | skean hit on an enemy winding up, Staggered, Rooted, that lost sight of you, or 1.5 s after a Step past it | 0.55 | 0.40 |
| in_and_away | rogue | 2 | passive | dodge_pct | 20 | 60 | 2 s after Dash or Cutthroat Step | 0.50 | 0.50 |
| leave_them_to_it | rogue | 3 | passive | inc_dot | 10 | 20 | Dash or Step made the wound last longer | 0.50 | 0.50 |
| parting_gift | rogue | 3 | passive | inc_skill:blackpowder_keg | 7 | 20 | trap set within 3 s of Cutthroat Step | 0.70 | 0.70 |
| held_breath | rogue | 4 | passive | more_damage | 8 | 20 | next skean skill after 1 s with no enemy within 4 m | 0.15 | 0.10 |
| smoke_and_shadow | rogue | 4 | buff | inc_damage | 15 | 25 | first hit out of hiding | 0.05 | 0.05 |
| smoke_and_shadow | rogue | 4 | buff | utility | 40 | 40 | move speed while hidden, 3 s | 0.20 | 0.20 |
| knife_in_the_dark | rogue | 5 | capstone | crit_chance | 95 | 95 | attacks from hiding, about 4 per cast | 0.05 | 0.05 |
| patient_ground | saboteur | 1 | passive | inc_skill:blackpowder_keg | 8 | 24 | trap that landed with no enemy within 4 m | 0.35 | 0.40 |
| patient_ground | saboteur | 1 | passive | inc_skill:caltrops | 8 | 24 | trap that landed with no enemy within 4 m | 0.35 | 0.40 |
| driven_game | saboteur | 2 | passive | speed | 5 | 15 | 4 s after a trap catches an enemy | 0.50 | 0.60 |
| yew_dipped | saboteur | 3 | passive | inc_skill:caltrops | 5 | 15 | Wither on the target raises Chaos damage taken | 0.90 | 0.90 |
| fast_country | saboteur | 3 | passive | dr | 5 | 15 | attacker slowed, rooted or Withered | 0.60 | 0.60 |
| layered_ambush | saboteur | 4 | passive | inc_skill:blackpowder_keg | 7 | 20 | enemy caught by another trap in the last 4 s; a multiplier | 0.60 | 0.60 |
| layered_ambush | saboteur | 4 | passive | inc_skill:wreckers_gambit | 7 | 20 | as above; a multiplier | 0.90 | 0.90 |
| snare_trap | saboteur | 4 | buff | taken | 14 | 28 | caught enemy, 5 s | 0.50 | 0.10 |
| field_dressing | saboteur | 2 | buff | heal | 20 | 30 | over 5 s | 1.00 | 1.00 |
| wreckers_gambit | saboteur | 5 | capstone | utility | 1 | 1 | sets off every armed trap; 1 Wither per blast | 0.10 | 0.10 |

<!-- sim:builds -->
| build | setup | level | bar | points |
| --- | --- | --- | --- | --- |
| lane_warden | bow | 10 | blast_shot, piercing_shot, pinning_shot, evasive_stance | piercing_shot:3, pinning_shot:3, hawk_on_the_rath:1, evasive_stance:1, herons_patience:1 |
| lane_warden | bow | 30 | blast_shot, piercing_shot, pinning_shot, rain_of_shafts, beacon_arrow | piercing_shot:5, pinning_shot:5, hawk_on_the_rath:3, evasive_stance:1, herons_patience:3, woodkerns_stride:3, rain_of_shafts:5, hobbled_quarry:3, beacon_arrow:1 |
| lane_warden | bow | 60 | piercing_shot, pinning_shot, rain_of_shafts, beacon_arrow, blackpowder_keg | piercing_shot:5, pinning_shot:5, hawk_on_the_rath:3, evasive_stance:5, herons_patience:3, woodkerns_stride:3, fowlers_line:3, rain_of_shafts:5, hobbled_quarry:3, beacon_arrow:1, blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:1, driven_game:3, yew_dipped:3, fast_country:3 |
| lane_warden | bow | 100 | piercing_shot, pinning_shot, rain_of_shafts, beacon_arrow, blackpowder_keg | piercing_shot:5, pinning_shot:5, hawk_on_the_rath:3, evasive_stance:5, herons_patience:3, woodkerns_stride:3, fowlers_line:3, rain_of_shafts:5, hobbled_quarry:3, beacon_arrow:1, blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:5, driven_game:3, yew_dipped:3, fast_country:3, snare_trap:5, layered_ambush:3, wreckers_gambit:1, twin_cut:5, cutthroat_step:5, blind_side:3, envenom:5, in_and_away:3, leave_them_to_it:3, parting_gift:3 |
| in_and_out | skeans | 10 | blast_shot, twin_cut, cutthroat_step, envenom | twin_cut:4, cutthroat_step:3, envenom:2 |
| in_and_out | skeans | 30 | blast_shot, twin_cut, cutthroat_step, envenom, knife_in_the_dark | twin_cut:5, cutthroat_step:5, blind_side:3, envenom:5, in_and_away:3, leave_them_to_it:3, smoke_and_shadow:1, held_breath:3, knife_in_the_dark:1 |
| in_and_out | skeans | 60 | twin_cut, cutthroat_step, envenom, blackpowder_keg, knife_in_the_dark | twin_cut:5, cutthroat_step:5, blind_side:3, envenom:5, in_and_away:3, leave_them_to_it:3, parting_gift:3, smoke_and_shadow:5, held_breath:3, knife_in_the_dark:1, blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:1, driven_game:3, yew_dipped:3, fast_country:3 |
| in_and_out | skeans | 100 | twin_cut, cutthroat_step, envenom, blackpowder_keg, knife_in_the_dark | twin_cut:5, cutthroat_step:5, blind_side:3, envenom:5, in_and_away:3, leave_them_to_it:3, parting_gift:3, smoke_and_shadow:5, held_breath:3, knife_in_the_dark:1, blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:5, driven_game:3, yew_dipped:3, fast_country:3, snare_trap:5, layered_ambush:3, wreckers_gambit:1, piercing_shot:5, pinning_shot:5, hawk_on_the_rath:3, evasive_stance:5, herons_patience:3, woodkerns_stride:3, fowlers_line:3 |
| powder_and_wire | bow | 10 | blast_shot, caltrops, blackpowder_keg, field_dressing | blackpowder_keg:5, caltrops:3, field_dressing:1 |
| powder_and_wire | bow | 30 | blast_shot, caltrops, blackpowder_keg, snare_trap, wreckers_gambit | blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:1, driven_game:3, yew_dipped:3, fast_country:2, snare_trap:3, layered_ambush:3, wreckers_gambit:1 |
| powder_and_wire | bow | 60 | piercing_shot, caltrops, blackpowder_keg, snare_trap, wreckers_gambit | blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:5, driven_game:3, yew_dipped:3, fast_country:3, snare_trap:5, layered_ambush:3, wreckers_gambit:1, piercing_shot:5, pinning_shot:5, hawk_on_the_rath:3, herons_patience:3, woodkerns_stride:3, fowlers_line:3, rain_of_shafts:1 |
| powder_and_wire | bow | 100 | rain_of_shafts, caltrops, blackpowder_keg, snare_trap, wreckers_gambit | blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:5, driven_game:3, yew_dipped:3, fast_country:3, snare_trap:5, layered_ambush:3, wreckers_gambit:1, piercing_shot:5, pinning_shot:5, hawk_on_the_rath:3, evasive_stance:5, herons_patience:3, woodkerns_stride:3, fowlers_line:3, rain_of_shafts:5, hobbled_quarry:3, beacon_arrow:1, twin_cut:5, cutthroat_step:5, blind_side:3, envenom:5, in_and_away:3, leave_them_to_it:3, parting_gift:3 |
| bog_thief | skeans | 10 | blast_shot, twin_cut, cutthroat_step, blackpowder_keg | twin_cut:3, cutthroat_step:2, blackpowder_keg:4 |
| bog_thief | skeans | 30 | blast_shot, twin_cut, cutthroat_step, caltrops, blackpowder_keg | twin_cut:5, cutthroat_step:4, in_and_away:2, blackpowder_keg:5, parting_gift:3, caltrops:5, patient_ground:2, driven_game:3 |
| bog_thief | skeans | 60 | twin_cut, cutthroat_step, envenom, caltrops, blackpowder_keg | twin_cut:5, cutthroat_step:5, blind_side:3, envenom:5, in_and_away:3, leave_them_to_it:3, parting_gift:3, held_breath:3, blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:4, driven_game:3, yew_dipped:3, fast_country:3, layered_ambush:3 |
| bog_thief | skeans | 100 | twin_cut, cutthroat_step, caltrops, blackpowder_keg, wreckers_gambit | twin_cut:5, cutthroat_step:5, blind_side:3, envenom:5, in_and_away:3, leave_them_to_it:3, parting_gift:3, smoke_and_shadow:5, held_breath:3, knife_in_the_dark:1, blackpowder_keg:5, caltrops:5, patient_ground:3, field_dressing:5, driven_game:3, yew_dipped:3, fast_country:3, snare_trap:5, layered_ambush:3, wreckers_gambit:1, piercing_shot:5, pinning_shot:5, hawk_on_the_rath:3, evasive_stance:5, herons_patience:3, woodkerns_stride:3, fowlers_line:3 |

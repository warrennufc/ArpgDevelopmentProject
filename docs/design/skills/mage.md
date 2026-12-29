# Mage skills: Fire, Frost, Storm

Status: **PROPOSED**. Owner: Design · Builds: Gameplay; Animation, Art and Audio later · Contract: [README.md](README.md) · Weapon rules: spec 0004 (PR #49) · Timings and cooldowns: PLACEHOLDER (#67)

## Class summary

1. **Rhythm:** stand 8 to 10 m away, set up with one or two short casts, set it off with a third, Blink when pressed. Basic attacks fill the gaps and bring the cooldowns back.
2. **What the trees are for:** Fire burns ground and packs and heals. Frost slows, Freezes and protects. Storm chains, raises damage taken and refills the Mana Barrier.
3. **Reactions:** a heavy hit on ice Shatters, Lightning on fire Overloads. Every tree also pays off alone: Fire through Whin Fire or Deep Burn, Frost through its own heavy Shard, Storm through fires lit by its crits and through Shock.
4. **The core ties them together:** Fireball is heavy (breaks ice), Ignites the enemy it strikes (feeds Lightning), sets off Fire's own burst, and from rank 3 bursts wider on an enemy already burning or Frozen.
5. **Weakness:** no gap-closer, no armour, and a Mana Barrier that never refills under steady pressure. A Mage who is surrounded with Blink and one defensive skill on cooldown dies.

**Heavy skills:** Fireball, Frost Shard, Long Winter's opening wave, Starfall.

The break of Rime Ward is heavy too; its table row holds the buff. Heavy skills fill 25 points of a Stagger bar, cannot be dodged by a mob that dodges, and lose least to Armor. In the cards, a **bonus** adds to every other bonus and a **multiplier** stands alone (README).

### Rules the cards rely on

These fill gaps the README leaves open and change one of its values, the wait between Freezes during Long Winter. All PROPOSED.

- **Order inside one hit.** Damage, then reactions with what was already on the target, then the new Ignite, Chill or Shock, then any Freeze. A hit never reacts with its own effect.
- **One burst of a kind per enemy every 2 s.** Shatter, Overload, Whin Fire and Cold Patience each have their own 2 s limit on each enemy, so five overlapping bursts hit an enemy once. An enemy still inside its Overload limit keeps its Ignite; Lightning does not waste it.
- **Bursts are not hits.** They take bonuses, multipliers and Shock, but do not crit, Chill, Ignite or set off another burst. No chain can run by itself.
- **Chill** lasts 4 s, renewed by any Frost hit. One Frost hit is one step unless the card says two.
- **Freeze limits.** Only Frost Shard (rank 3), Hoar Ring, Rime Ward and Long Winter's shards can Freeze. A Freeze uses up the Chill. When it ends or is Shattered, the README's "No permanent lock" rule starts, called **Thaw** here: the enemy can be Chilled but not Frozen. An enemy that is still Frozen cannot be Frozen again.

| Enemy | Frozen for | Thaw | Frozen at most |
| --- | --- | --- | --- |
| Normal | 1.5 s | 3 s | 33% of the time |
| Rare | 1.5 s | 4 s | 27% |
| Boss | 0.75 s | 6 s | 11% |
| Normal, during Long Winter's 12 s | 1.5 s | 1 s | 60%. **The one exception to the README's 3 s.** Rare enemies and bosses keep theirs |

- **Ice breakers:** the heavy skills above, at once. Lightning does not break ice; with Black Ice it makes the ice Shatter when the Freeze runs out.
- **Ignite.** Each skill here states its own % SP, so #149's default of 80% of the hit is not used. One Ignite per enemy; the one with most damage left stays.
- **Every spell comes out of the weapon.** Bolts, lashes and orbs start at the `tip` socket (staff head or wand). Ground spells start where the weapon meets the floor and travel along it. The starglass in the staff head and the lantern focus is what makes these Mage skills and nobody else's.
- **Enemy Armor.** Armor cuts Physical only, and every spell here is Fire, Frost or Lightning, so an Armoured enemy resists only the Mage's basic attacks. The matching counter is the README's Resistant enemy: 40% less from one element, big and small hits alike. Building one element is the risk there; reactions of a second element are the way round it (Overload is Fire, Shatter is Frost).
- **Fire's look.** Ember orange `#FF8A2A` to `#FFC46A`, always moving, always with soot or smoke, low or round in shape. Loot is a still, tall, deeper amber beam, so no Fire skill makes a column. No skill uses green or telegraph red.

| Setup | Cast time | Radii and jumps | Range, projectile speed | What it means |
| --- | --- | --- | --- | --- |
| Staff | As in the tables | As in the tables | As in the cards | 18% wider circles (about 38% more ground), burst on basic attacks |
| Wand + focus | × 0.85 | × 0.85 | Same | Faster casts, basics every 0.45 s so cooldowns return sooner (0.56 against 0.36 s per second of attacking), and the focus adds Mana Barrier |

"Contact" below is the moment the spell leaves the weapon. Ticks are at 60 / 120 Hz.

## Tree maps

### Fire

| Tier | Opens at | Actives | Passives |
| --- | --- | --- | --- |
| 1 | 0 | **Ember Bolt** (lights one target fast); **Pyre** (signature; burning ground that shares fire) | Banked Coals (stronger burns) |
| 2 | 5 | **Cauterize** (heal) | Whin Fire (Fireball bursts a burning enemy) |
| 3 | 10 | none | Struck Flint (Overload relights; **helps Storm**); Wake Fire (burning kills heal) |
| 4 | 15 | **Firebrand** (every spell Ignites) | Deep Burn (reward for not detonating) |
| 5 | 20, level 30 | Capstone: **Second Sun** (nothing beneath it stops burning) | none |

### Frost

| Tier | Opens at | Actives | Passives |
| --- | --- | --- | --- |
| 1 | 0 | **Frost Shard** (heavy bolt, breaks ice); **Hoar Ring** (runs out and Chills, comes back and Freezes) | First Frost (basic attacks Chill) |
| 2 | 5 | **Rime Ward** (signature; Freezes each attacker once) | Brittle (damage multiplier at full Chill) |
| 3 | 10 | none | Cold Patience (denied Freezes bite instead); Black Ice (Lightning makes ice Shatter as it melts; **helps Storm**) |
| 4 | 15 | **Glacier Shell** (immune, then heal, and leave the ice as cover) | Cracked Rime (bigger Barrier, Chills when it breaks) |
| 5 | 20, level 30 | Capstone: **Long Winter** (Shatters throw freezing shards) | none |

### Storm

| Tier | Opens at | Actives | Passives |
| --- | --- | --- | --- |
| 1 | 0 | **Spark Lash** (chains to four); **Ball of Starlight** (signature; slow orb you can park) | Restless Glass (the weapon stores a spark for a burning or Frozen enemy; **helps all**) |
| 2 | 5 | **Storm Mantle** (refills the Barrier, or lends you one) | Struck Tinder (Lightning crits Ignite) |
| 3 | 10 | none | Answering Thunder (reactions shorten cooldowns; **helps Fire and Frost**); Whole Glass (damage while the Barrier holds) |
| 4 | 15 | **Static Field** (three Shock stacks, fenced) | Lone Tree (damage multiplier while you hit one enemy only) |
| 5 | 20, level 30 | Capstone: **Starfall** (one great strike, Overloads) | none |

## Skill cards

### Fireball · `fireball` · core, learned at level 1

- **Role:** The heavy hit every tree uses: it lights fires for Storm, breaks ice for Frost, and sets off Whin Fire. No other Mage skill does all three.
- **Does:** A ball of fire leaves the weapon at 20 m/s, flies up to 12 m along the aim line and bursts on the first enemy, a wall, or at the end. Staff: 2.5 m burst. Wand + focus: 2.1 m. Everything in the burst takes the full hit once; the enemy it struck is also Ignited for 4 s. **Rank 3 (level 20):** if the enemy it strikes was already burning or Frozen, the burst radius is 3.5 m (wand + focus 3.0 m), about twice the ground. It still Ignites only the enemy it struck. So light or Freeze one enemy in the middle of a pack, then throw at that one; a wider burst also Shatters more Frozen enemies.
- **Numbers:** windup 0.52 s, recovery 0.48 s; contact tick 32 / 63 (staff), 27 / 54 (wand); cooldown 5 s. Hit 262 → 341% SP, burn 40 → 52% SP over 4 s (a core skill grows 1.3 times, README). Travel at 6 m: 0.30 s. **Budget:** (100 × 1.00 ÷ 0.70 + 25 × 5) × 1 × 1 = 268%; rank 1 total 302% (+13%): the Mage is behind until the trees fill up, and this is the skill he has from level 1. PR #32 shows 38 damage and no Ignite; with a level 1 staff (13.2 SP) this is 35 plus a burn of 5. Leaving 38 and adding the Ignite would be 328%, 22% over the budget. The wider burst is the rank 3 rule and is not priced: it changes how many are hit, not how hard.
- **Scaling:** Intellect: hit and burn, +0.5% each per point. Stamina, Strength, Agility: nothing.
- **Defences:** Armoured: Armor does not touch it (Fire). Nimble: heavy, cannot be dodged. Veiled: the burn keeps draining and keeps the veil from refilling for 4 s. For the hero: nothing.
- **Crit, speed, DoT:** The hit crits, the burn does not. Speed shortens the cast, not the flight. Bonus damage over time helps only the burn.
- **Control:** Standard. It never steers and never stops at the cursor.
- **Reads as:** A round, tumbling ball with a ragged tail, then a round burst that leaves smoke. The wide burst throws a second, lower ring of flame.
- **Later: animation / VFX / sound:** staff swung over the shoulder, wand flicked underarm / ember core `#FFC46A`, edge `#FF8A2A`, black soot, scorch mark, Dry brush catches / effort grunt, flame launch, low thump; 3 variants.

### Ember Bolt · `ember_bolt` · Fire, tier 1

- **Role:** The fast lighter: one certain Ignite on one chosen enemy, every 3 s. Pyre and Struck Flint do the spreading.
- **Does:** A thin bolt, 28 m/s, 12 m, 0.4 m wide, stops at the first enemy and Ignites it for 4 s. The list says "a chance to Ignite"; here it is certain, because a combo cannot rest on a coin toss. If the enemy already carries an Ignite with more damage left, that one stays. Staff: as written. Wand + focus: same bolt and range, quicker. **Rank 3:** the bolt flies through enemies that are already burning, hitting up to 2 of them, and stops in the first that is not. Aim it through the fire to light the back row.
- **Numbers:** windup 0.30 s, recovery 0.30 s; contact tick 18 / 36 (staff), 16 / 31 (wand); cooldown 3 s. Hit 110 → 165% SP, burn 50 → 75% SP over 4 s. **Budget:** (100 × 0.60 ÷ 0.70 + 25 × 3) × 1 × 1 = 161%; rank 1 total 160% (+0%).
- **Scaling:** Intellect: hit and burn. Nothing else.
- **Defences:** Armoured: Armor does not touch it. Nimble: can be dodged, and a dodged bolt does not Ignite; use Pyre. Veiled: good, a cheap way to stop the veil refilling. For the hero: nothing.
- **Crit, speed, DoT:** The hit crits. 30% of the damage is burn. Speed matters most here: it is a 0.6 s cast on a 3 s cooldown.
- **Control:** Standard.
- **Reads as:** A straight, needle-thin streak, no arc, no burst.
- **Later: animation / VFX / sound:** one-handed staff jab, wand flick / white-hot needle, orange thread of sparks, small flame left on the target / short breath, dry snap like a struck match.

### Pyre · `pyre` · Fire, tier 1

- **Role:** Holds a place: steady damage on ground, and the only thing that copies one Ignite to a whole pack.
- **Does:** The staff butt strikes the floor and a line of fire runs to the cursor, up to 9 m, and opens into a burning patch for 5 s. Radius 3.5 m with a staff, 3.0 m with a wand + focus (the hero kneels and draws the ring with the wand tip). It burns every 0.5 s. On each pulse, if any enemy inside is Ignited, the strongest Ignite is copied, with its remaining time, to every enemy inside that is not burning. Pyre alone does not Ignite. One Pyre at a time. **Rank 3:** a Fireball that bursts inside stokes it: +2 s, once per Pyre.
- **Numbers:** windup 0.45 s, recovery 0.35 s; contact tick 27 / 54 (staff), 23 / 46 (wand); cooldown 12 s. Burn 225 → 338% SP over 5 s. **Budget:** (100 × 0.80 ÷ 0.70 + 25 × 12) × 0.55 × 1 = 228%; rank 1 total 225% (-1%). Damage counts an enemy that stays the full 5 s.
- **Scaling:** Intellect: the burn. Nothing else.
- **Defences:** Armoured, Nimble: both ignored; the ground cannot be dodged. Veiled: the best answer, it never lets the veil refill. For the hero: enemies do not avoid it, so it is no wall.
- **Crit, speed, DoT:** All damage over time: no crit. Speed only shortens the cast. Fire's burn talents apply in full.
- **Control:** Standard. Aimed past 9 m it lands at 9 m.
- **Reads as:** A flat, ragged pool of low flames, wider than it is high, with a dark centre.
- **Later: animation / VFX / sound:** two-handed butt strike, wand kneel / flames under 0.6 m so enemies stay visible, soot edge; never a tall column, which is the loot beam's shape / heavy breath, floor knock, crackle loop that fades with the patch.

### Cauterize · `cauterize` · Fire, tier 2

- **Role:** Fire's heal, and at rank 3 a panic button that starts a combo.
- **Does:** The hero presses the burning staff head, or the wand tip, to the chest. Stops any Bleed at once and heals over 3 s. The heal carries on through a Blink or a hit; casting at full life still works. No Barrier is restored. **Rank 3:** the flare Ignites every enemy within 3 m for 40% SP over 4 s, so the same press that saves you lets Lightning Overload the crowd around you. Staff and wand differ only in cast speed.
- **Numbers:** windup 0.25 s, recovery 0.25 s; contact tick 15 / 30 (staff), 13 / 26 (wand); cooldown 40 s. Heals 20 → 30% of maximum life. **Budget:** no direct damage, so no damage budget; 30% of life every 40 s is 0.75% of life per second, held in reserve for one bad moment.
- **Scaling:** Stamina: directly, it heals a share of life. Intellect: the rank 3 flare only.
- **Defences:** No use against enemy defences beyond the flare, which Nimble enemies cannot dodge. For the hero: refills life, which sits behind the Mana Barrier, so it is best used while the Barrier is down.
- **Crit, speed, DoT:** Heal and flare cannot crit.
- **Control:** Standard; needs no aim.
- **Reads as:** The weapon's glow pulled in to the chest: the only Mage pose where the head points at the hero.
- **Later: animation / VFX / sound:** press and stagger back upright / brief ember glow under the robe, sparks fall, no ring on the floor (the player ring owns that) / hiss, clenched grunt.

### Firebrand · `firebrand` · Fire, tier 4

- **Role:** Turns Frost and Storm spells into fire-starters for 8 s: the bridge between Fire and the other two trees.
- **Does:** The staff head, or the wand tip and the lantern focus, catches fire. For 8 s every spell hit Ignites (60 → 90% SP over 4 s), and your hits deal bonus damage to enemies that are burning. A hit always checks reactions first and Ignites second, so a Lightning spell under Firebrand Overloads the old fire and leaves a new one. **Rank 3:** basic attacks Ignite too, so standing and weaving basics becomes a way to keep a pack lit. Staff: bolts light their whole 1.5 m burst. Wand + focus: one target, more often.
- **Numbers:** windup 0.20 s, recovery 0.20 s; contact tick 12 / 24 (staff), 11 / 21 (wand); cooldown 20 s. Bonus damage to burning enemies 12 → 25% for 8 s. **Budget:** no direct damage, so no damage budget; a 25% bonus at 55% uptime is worth 6 to 7% beside average level 60 gear; the Ignites add 15 to 22% SP per second on each target.
- **Scaling:** Intellect: the Ignites. Nothing else.
- **Defences:** Armoured: from rank 3 even Physical basics carry a burn that ignores Armor. Veiled: every spell now holds the veil down. Nimble: a dodged hit does not Ignite. For the hero: nothing.
- **Crit, speed, DoT:** Speed gives more hits inside the 8 s. Burn talents apply.
- **Control:** Standard; needs no aim. Casting it does not interrupt walking for longer than its 0.4 s.
- **Reads as:** The weapon itself is a torch for 8 s.
- **Later: animation / VFX / sound:** quick strike of the staff butt on the ground, wand struck across the lantern / open flame on the head, tinting trails only at the root so Frost still reads pale blue / flint strike, low torch flutter.

### Second Sun · `second_sun` · Fire, tier 5, capstone

- **Role:** Fire's capstone: ten seconds in which burning costs nothing to detonate.
- **Does:** The hero throws the fire off the staff head, or out of the lantern, to a point up to 10 m away, where it hangs 3 m up for 10 s. Radius 5 m with a staff, 4.3 m with a wand + focus. Everything beneath burns every 0.5 s and is Ignited (40% SP over 4 s) if it is not already. **Beneath it an Ignite does not run down, and neither Overload nor Whin Fire uses it up.** The 2 s burst limit still holds. With Deep Burn, an Overload or Whin Fire beneath the Sun does not start its 3 s wait again, because the Ignite was not used up. When it goes out, normal rules return. It lights the area; the light changes nothing in combat.
- **Numbers:** windup 0.60 s, recovery 0.50 s; contact tick 36 / 72 (staff), 31 / 62 (wand); cooldown 90 s. Burn 930% SP over 10 s. **Budget:** (100 × 1.10 ÷ 0.70 + 25 × 20 + 15 × 70) × 0.55 × 1 = 939%; rank 1 total 930% (-1%). Its Ignites add about 100% to a target that stays; still inside 15%.
- **Scaling:** Intellect: all of it. Nothing else.
- **Defences:** Armoured, Nimble: ignored. Veiled: the veil goes down and stays down. For the hero: none, so stand at its edge.
- **Crit, speed, DoT:** Damage over time: no crit. Speed helps by fitting more Lightning in.
- **Control:** Standard. Fixed where it is cast.
- **Reads as:** A disc of fire hanging above the fight with every shadow pointing away from it.
- **Later: animation / VFX / sound:** two-handed upward heave, lantern opened overhead / white-gold core, moving orange corona, smoke; round and flickering, never a still amber beam / long effort, deep roar, then quiet breathing flame.

### Frost Shard · `frost_shard` · Frost, tier 1

- **Role:** Frost's heavy hit: it deepens Chill, and it is the ice-breaker that needs no other tree.
- **Does:** A spear of ice, 26 m/s, 12 m, 0.5 m wide, stops at the first enemy. Chills two steps instead of one. It is **heavy**, so on a Frozen enemy it Shatters, and then it flies on through up to two more Frozen enemies. **Rank 3:** it can Freeze. An enemy at 10% or more is taken to 30% and Frozen in the same hit, so Shard, Shard, Fireball is a full Freeze and Shatter on one target. A Shard never Shatters the Freeze it has just made. Staff: thrust from the head. Wand + focus: same shard, quicker cast, which makes the boss timing easier.
- **Numbers:** windup 0.36 s, recovery 0.30 s; contact tick 22 / 44 (staff), 19 / 37 (wand); cooldown 3 s. Hit 145 → 218% SP. **Budget:** (100 × 0.66 ÷ 0.70 + 25 × 3) × 1 × 0.85 = 144%; rank 1 total 145% (+1%). The rider is the second Chill step.
- **Scaling:** Intellect: hit and any Shatter. Nothing else.
- **Defences:** Armoured: Armor does not touch it, and it fills a quarter of a stagger bar. Nimble: heavy, cannot be dodged. Veiled: average, it is one hit every 3 s. For the hero: Chill slows enemy attacks by up to 30%.
- **Crit, speed, DoT:** Crits well; the Shatter does not crit. No damage over time.
- **Control:** Standard.
- **Reads as:** A long, straight, pale spike that sticks in the target and breaks.
- **Later: animation / VFX / sound:** full-body staff thrust, wand stab / hard-edged ice, pale blue `#BFE6FF` PLACEHOLDER, frost on the ground beneath / sharp breath, glassy crack; a deeper split on a Shatter.

### Hoar Ring · `hoar_ring` · Frost, tier 1

- **Role:** The only skill that Freezes a whole pack, and only one you have already Chilled, close to you.
- **Does:** The staff butt strikes the floor and a ring of frost runs out from that spot in 0.15 s. Radius 5 m with a staff, 4.3 m with a wand + focus (wand tip to the floor, lantern pulse). **Out:** it deals its damage and adds two Chill steps. **Back:** 0.4 s after contact it draws in again and Freezes every enemy inside that is at 30% Chill. The way back is one check for the whole circle on one tick; it deals no damage and adds no Chill. The ring stays where it was cast, and Blinking away does not stop it.

| Chill before the cast | After the way out | On the way back |
| --- | --- | --- |
| None | 20% | Nothing. **One cast alone never Freezes an unchilled enemy** |
| 10% (one basic attack with First Frost) | 30% | Frozen |
| 20% or 30% | 30% | Frozen |
| Any, but in Thaw or immune | Up to 30% | Not Frozen; Cold Patience pays out if it is at 30% |

  An enemy that another Frost skill brings to 30% before the ring comes back is Frozen too, and one that walks out in those 0.4 s escapes. **Rank 3:** pressed within 1 s after a Blink, a second ring opens where the Blink began. An enemy is affected by one ring only, the one whose centre is nearer. Blink out of a crowd and Freeze it from 6 m away.
- **Numbers:** windup 0.35 s, recovery 0.35 s; contact tick 21 / 42 (staff), 18 / 36 (wand); way back tick 45 / 90 (staff), 42 / 84 (wand); cast speed does not shorten the 0.4 s. Cooldown 12 s. Hit 145 → 218% SP. **Budget:** (100 × 0.70 ÷ 0.70 + 25 × 12) × 0.55 × 0.65 = 143%; rank 1 total 145% (+1%). Riders: Freeze (major). One Chill step belongs to every Frost hit; the second is not charged on top, because the Freeze needs it.
- **Scaling:** Intellect: hit. Nothing else.
- **Defences:** Armoured: Armor does not touch it. Nimble: ground area, cannot be dodged. Veiled: average. For the hero: the strongest protection in the class; a Frozen pack deals nothing for up to 1.5 s. The 0.4 s wait is the price: enemies can still swing in it.
- **Crit, speed, DoT:** Crits; speed shortens the cast made next to enemies, not the ring.
- **Control:** The rings do not depend on the cursor. Blink goes toward the movement keys in WASD and toward the cursor in click-to-move, so the rank 3 pattern is the same in both: Blink away, press the key.
- **Reads as:** A thin ring that races out, halts, and snaps back, leaving enemies stiff behind it.
- **Later: animation / VFX / sound:** two-handed plant and a short pull back, wand kneel / pale ring, rime on the floor for 2 s, still water skins over / effort, stone knock, ice spreading, then a dry snap on the way back.

### Rime Ward · `rime_ward` · Frost, tier 2

- **Role:** Makes being hit useful for 8 s: less damage taken, and the attackers Freeze.
- **Does:** Frost climbs the staff, or the lantern ring, and coats the hero. For 8 s take less damage. An enemy that lands a hit from within 4 m is taken to 30% Chill and Frozen, **once per enemy per Ward**; its later hits in the same Ward Chill it one step. A Freeze that Thaw or immunity stops still counts as that enemy's one. An enemy hitting from farther away is Chilled two steps. Hits absorbed by the Barrier count. **Rank 3:** press the key again to break the Ward early: a heavy Frost hit, 80% SP, in 4 m, which Shatters what the Ward froze. You give up the protection you had left. Staff and wand differ only in cast speed and in the break's radius (3.4 m with a wand + focus).
- **Numbers:** windup 0.20 s, recovery 0.20 s; contact tick 12 / 24 (staff), 11 / 21 (wand); cooldown 20 s. Damage taken −15 → −30% for 8 s (−10 → −20% until 29 Dec 2026, PROPOSED: the protection tree's own build was the one that lasted least). **Budget:** no direct damage, so no damage budget; the 80% break is 40% of what the formula gives a 20 s area skill with a Freeze rider (199%), because it also sets off Shatters.
- **Scaling:** Stamina and Intellect: life and Barrier both last longer under it. Intellect: the break. Strength: helps through Armor, which is applied as well.
- **Defences:** Enemy defences matter only for the break: heavy, so it cannot be dodged. For the hero: the cut multiplies with Armor and applies before the Barrier. Dodged hits do not Freeze the attacker, so Agility works slightly against it.
- **Crit, speed, DoT:** The break can crit; its Shatters cannot.
- **Control:** The second press is the same key in both schemes and follows the README's "Second press" rule: a new key-down, at least 0.2 s after contact. Holding the key does not break the Ward.
- **Reads as:** A jagged white outline on the hero; attackers go stiff mid-swing.
- **Later: animation / VFX / sound:** short guard gesture / frost plates on robe and weapon, thinning as time runs out, outward splinters on the break / inhale, creaking ice, crack.

### Glacier Shell · `glacier_shell` · Frost, tier 4

- **Role:** The one true stop: nothing hurts you for 2 s, and the ice you leave behind is cover.
- **Does:** Ice grows from the planted staff, or from the closed lantern, and encloses the hero for up to 2 s. No damage or status can land; Bleed and Ignite on the hero are put out. The hero cannot act or move. Blink ends it at any time; from 0.3 s after it closes, a new press of a skill or attack ends it and is carried out. Movement never ends it. On leaving, heal. An enemy that strikes the Shell is Chilled one step. **The ice stays:** for 3 s after you leave, a block 1.5 m across stands on that spot. Enemies cannot walk through it and their projectiles stop on it. You and your own spells pass through. It covers what is behind it, not a hero still standing in it. It stops no melee swing or ground area, and a heavy enemy attack or a boss's touch breaks it. **Rank 3:** time in the Shell counts double toward the Mana Barrier's 4 s refill, so a full 2 s starts the refill the moment you leave, and the Barrier is full 2 s later if nothing hits you. Leaving early to act or staying for the refill is the choice.
- **Numbers:** windup 0.15 s, recovery 0.20 s; contact tick 9 / 18 (staff), 8 / 16 (wand); first tick a skill or attack can end it 27 / 54 (staff), 26 / 52 (wand); cooldown 45 s. Heals 10 → 15% of maximum life, scaled by the share of the 2 s spent inside. **Budget:** no direct damage, so no damage budget; 45 s cooldown for 2 s of immunity is 4% of the time. The block is priced as a minor rider beside the heal (0.35 + 0.15): 3 s in 45 s is 7% of the time, one block at a time, no damage, no Freeze.
- **Scaling:** Stamina: the heal. Intellect: the Barrier it brings back. Strength, Agility: nothing.
- **Defences:** No effect on enemy defences. For the hero: ignores the whole defence order while it lasts.
- **Crit, speed, DoT:** None.
- **Control:** Movement keys (WASD) and ground clicks (click-to-move) never end it, new or held; movement still held when it ends is followed then. In click-to-move, a click on an enemy is an attack and ends it. A button held from before the cast, or a skill still on cooldown, does not; a new press of the Shell's own key does.
- **Reads as:** A tall rough block of ice where the hero stood; afterwards the same block, split and empty.
- **Later: animation / VFX / sound:** staff planted, head bowed / opaque pale ice with the ember glowing dimly inside, cracks open on one side, then slumps after 3 s / held breath, dull muffled world, one hard crack on leaving.

### Long Winter · `long_winter` · Frost, tier 5, capstone

- **Role:** Frost's capstone: Shatter turns from a finisher into a chain.
- **Does:** A heavy wave of cold leaves the planted weapon, radius 6 m with a staff, 5.1 m with a wand + focus (430% SP, two Chill steps; it Shatters what is already Frozen). Then for 12 s every Shatter throws 3 shards at other enemies within 6 m, 60% SP each, two Chill steps, able to Freeze. With no other enemy near, all three strike the one that Shattered. A Shatter from Black Ice throws them too. For those 12 s normal enemies need only 1 s between Freezes instead of 3 s; rare enemies keep their 4 s and bosses their 6 s.
- **Numbers:** windup 0.45 s, recovery 0.35 s; contact tick 27 / 54 (staff), 23 / 46 (wand); cooldown 60 s. Hit 430% SP. **Budget:** (100 × 0.80 ÷ 0.70 + 25 × 20 + 15 × 40) × 0.55 × 0.65 = 434%; rank 1 total 430% (-1%). 430% is the wave alone. The shards come only from Shatters, which is what the 35% Freeze rider pays for.
- **Scaling:** Intellect: wave, shards and Shatters. Nothing else.
- **Defences:** Armoured: Armor does not touch it. Nimble: the wave cannot be dodged, the shards can. Veiled: many small hits, very good. For the hero: a normal pack kept Frozen up to 60% of the time for 12 s.
- **Crit, speed, DoT:** Wave and shards crit; Shatter does not. Speed matters: more heavy hits in 12 s.
- **Control:** Standard; centred on the hero.
- **Reads as:** White ground around the hero, and frozen enemies bursting into flat stars of splinters.
- **Later: animation / VFX / sound:** slow two-handed plant, lantern swung low / snow drawn along the floor, pale shards with short trails / long exhale, deep ice groan, bright splinters.

### Spark Lash · `spark_lash` · Storm, tier 1

- **Role:** Quick damage on up to four enemies, and the usual trigger for a pack-wide Overload.
- **Does:** A whip of Lightning jumps from the staff head or wand tip to the first enemy on the aim line within 9 m (1.0 m wide), then to up to three more, 4 m per jump, 0.05 s apart, never the same enemy twice. One Shock stack each. If nothing is in line it cracks at full range. Staff: as written. Wand + focus: jumps of 3.4 m. **Rank 3:** the Lash seeks fire: it prefers burning enemies and will jump up to 8 m to one. Light the ones you want hit.
- **Numbers:** windup 0.30 s, recovery 0.30 s; contact tick 18 / 36 (staff), 16 / 31 (wand); cooldown 4 s. Hit 120 → 180% SP. **Budget:** (100 × 0.60 ÷ 0.70 + 25 × 4) × 0.65 × 1 = 121%; rank 1 total 120% (-1%). Area 0.65: four targets sits between the README's 0.75 for three and 0.55 for five. At 0.75 it would be allowed 139%, but Overload already pays it extra.
- **Scaling:** Intellect: hit and Overloads. Nothing else.
- **Defences:** Armoured: Armor does not touch it, small hits included. Nimble: each jump can be dodged; the chain carries on from where that enemy stands. Veiled: good follow-up. For the hero: nothing.
- **Crit, speed, DoT:** Four chances to crit, so it feeds Struck Tinder. No travel time beyond the jumps.
- **Control:** Standard.
- **Reads as:** One bright crooked line joining enemies like knots on a string.
- **Later: animation / VFX / sound:** sideways whip of the staff, wand crack / white core, violet edge, gone in 0.15 s, water carries it for show / short shout, whip crack, sizzle.

### Ball of Starlight · `ball_of_starlight` · Storm, tier 1

- **Role:** Lasting Lightning you place in space: the slow, steady part of Storm.
- **Does:** An orb rolls out of the starglass at 3 m/s along the aim line for 3 s (9 m), passing through enemies. Every 0.3 s it strikes everything within 2.0 m (1.7 m with a wand + focus) for a fifth of its damage and one Shock stack, at most 5 strikes per enemy. Walls stop it, and it stays there until its time is up. One Overload per enemy per 2 s, as for any burst. **Rank 3:** press the key again (README, "Second press") to stop it where it is; it then hangs there for the rest of its 3 s. Park it on a boss, in a doorway, or in a Pyre.
- **Numbers:** windup 0.40 s, recovery 0.35 s; contact tick 24 / 48 (staff), 21 / 41 (wand); cooldown 12 s. Hit 205 → 308% SP. **Budget:** (100 × 0.75 ÷ 0.70 + 25 × 12) × 0.55 × 1 = 224%; rank 1 total 205% (-8%), because Storm led every tree on packs. Damage counts all 5 strikes.
- **Scaling:** Intellect: hits and Overloads. Nothing else.
- **Defences:** Armoured: Armor does not touch it. Nimble: strikes can be dodged one by one, so about 80% lands; Static Field is safer. Veiled: very good, five hits over 1.5 s. For the hero: nothing, though enemies crossing it arrive Shocked.
- **Crit, speed, DoT:** Five chances to crit per enemy: the best source for Struck Tinder. Speed does not change the orb, as with all travel.
- **Control:** Second press needs no aim and never moves the hero, so in click-to-move it does not clear a held walk.
- **Reads as:** A calm, round, white-violet orb with threads to everything near it.
- **Later: animation / VFX / sound:** slow push from the staff head, lantern swung forward / soft orb `#EDE6FF` PLACEHOLDER, violet threads, no purple dark enough to pass for Chaos / steady breath, rising hum, small ticks.

### Storm Mantle · `storm_mantle` · Storm, tier 2

- **Role:** The class's answer to constant pressure, the one thing the Mana Barrier is weak to.
- **Does:** Lightning closes around the hero. The Barrier refills at once, without waiting 4 s, and for 6 s the hero casts faster and moves 20% faster. **If your full Barrier is smaller than 15% of your maximum life,** as in Plate or Leather, you get a temporary one instead: 15% of life, full at every rank, gone after the 6 s. It counts as your Barrier for Whole Glass, and for Cracked Rime if it breaks. **Rank 3:** a Blink during those 6 s strikes along its path: enemies within 1 m of the line take 2 Shock stacks. Blink keeps its 3 s cooldown. Staff: refills whatever Barrier the Cloth gives. Wand + focus: the focus adds its own Barrier, so the same press restores more.
- **Numbers:** windup 0.20 s, recovery 0.20 s; contact tick 12 / 24 (staff), 11 / 21 (wand); cooldown 25 s. Refills 60 → 100% of the Barrier; cast and attack speed +8 → 15% for 6 s. **Budget:** no direct damage, so no damage budget; 15% speed is the tree's whole allowance. The list's "20% speed" is kept as movement speed.
- **Scaling:** Intellect: a bigger Barrier to refill, the strongest link between a stat and a button in this class. Stamina: the temporary Barrier, a share of life. A Mage in Plate or Leather gets less than one in Cloth, but never nothing.
- **Defences:** No damage. For the hero: worth one full Barrier each cast. That is 3.1 reference hits in average Cloth at level 60 and about 12 in a good rare kit, the largest single save in the class. The temporary Barrier is worth 2.3 there.
- **Crit, speed, DoT:** Speed for every skill and basic attack for 6 s; basics also cut cooldowns faster.
- **Control:** Blink aims with the movement keys in WASD and the cursor in click-to-move; the strike follows the path actually travelled.
- **Reads as:** A close cage of thin arcs from weapon to shoulders, then a streak when the hero Blinks.
- **Later: animation / VFX / sound:** weapon drawn in, then snapped out / white-violet arcs, lantern flares when the Barrier fills / sharp inhale, rising crackle, clear chime.

### Static Field · `static_field` · Storm, tier 4

- **Role:** Makes everything you do hit harder in one place, and makes leaving that place cost something.
- **Does:** The planted staff, or the wand tip, sends Lightning along the floor to a circle up to 9 m away: radius 4 m with a staff, 3.4 m with a wand + focus, 5 s. Every enemy inside is held at 3 Shock stacks (15% bonus damage taken, added to Wither and other such effects) and struck once per second, the first time at once. Stacks last their normal 3 s after leaving. **Rank 3:** an enemy that walks out while at 3 stacks is Stunned for 0.4 s, once per Field, so the edge works as a fence. Knockback out of it does not Stun.
- **Numbers:** windup 0.40 s, recovery 0.30 s; contact tick 24 / 48 (staff), 21 / 41 (wand); cooldown 14 s. Hit 160 → 240% SP. **Budget:** (100 × 0.70 ÷ 0.70 + 25 × 14) × 0.55 × 0.65 = 161%; rank 1 total 160% (-1%). Rider: party-sized debuff. The damage is low because the Shock is the point.
- **Scaling:** Intellect: hits. The Shock is fixed at 15%.
- **Defences:** Armoured: Armor does not touch it, and Shock also raises the Physical basics that Armor does cut. Nimble: ground area, cannot be dodged, and the stacks are certain. Veiled: five hits, good. For the hero: the fence buys distance.
- **Crit, speed, DoT:** Hits crit, once a second. Shock multiplies crits and burns alike.
- **Control:** Standard. Aimed past 9 m it lands at 9 m.
- **Reads as:** A flat circle with a bright crackling rim and a nearly empty middle.
- **Later: animation / VFX / sound:** butt strike, wand kneel / thin arcs on the floor, rim brighter than the inside, water crackles / grunt, buzz loop, snap at the rim.

### Starfall · `starfall` · Storm, tier 5, capstone

- **Role:** Storm's capstone: one enormous, late, aimed hit.
- **Does:** The starglass in the staff or lantern flares and calls down its kin. A white point marks the spot, up to 10 m away; the shard lands 0.6 s after the cast ends and hits everything in 4.5 m (3.8 m with a wand + focus). It is **heavy** Lightning: it Shatters Frozen enemies and Overloads burning ones. **Enemies at 3 Shock stacks count as burning for Starfall,** so a Storm Mage needs no fire. An enemy can take one Shatter and one Overload from it. Cancelling the windup with Blink refunds it; once released it falls even if the hero moves.
- **Numbers:** windup 0.70 s, recovery 0.50 s; contact tick 42 / 84 (staff), 36 / 72 (wand); cooldown 90 s. Hit 850% SP. Lands 1.30 s after the press (staff), 1.20 s (wand). **Budget:** (100 × 1.20 ÷ 0.70 + 25 × 20 + 15 × 70) × 0.55 × 1 = 947%; rank 1 total 850% (-10%). Left 10% low on purpose: the Overload it is built to cause adds 150%.
- **Scaling:** Intellect: everything. Nothing else.
- **Defences:** Armoured: Armor does not touch it. Nimble: cannot be dodged. Veiled: breaks any veil in one blow. For the hero: nothing; the 0.6 s fall is time to Blink away.
- **Crit, speed, DoT:** One hit, so crit is all or nothing. Speed shortens the cast, not the fall.
- **Control:** Standard. The spot is fixed at the press.
- **Reads as:** A single vertical streak out of the dark, then a flat white flash.
- **Later: animation / VFX / sound:** staff raised high, lantern lifted open / white marker point (never red, never a ring that grows like an enemy telegraph), violet-white streak gone in 0.2 s so it cannot pass for a loot beam / long effort, silence, then a crack.

## Passives

| Id | Tree | Tier | Effect at rank 1 / 2 / 3 | Why someone takes it |
| --- | --- | --- | --- | --- |
| `banked_coals` Banked Coals | Fire | 1 | +8 / 14 / 20% bonus damage over time, applied to the burn when it lands | Fire's one plain passive. For Pyre and long burns; poor value if you detonate everything. |
| `whin_fire` Whin Fire | Fire | 2 | Fireball on a burning enemy uses up its Ignite in a burst: 40 / 70 / 100% SP Fire in 2 m, then the Fireball lights a new one | Fire's own reaction, with no second element. It resets Deep Burn, so most builds pick one. |
| `struck_flint` Struck Flint | Fire | 3 | **Cross-tree (Storm).** Overload relights every enemy it hits at 40 / 70 / 100% of the used Ignite's strength, for 4 s | One spark feeds Lightning again and again. Below rank 3 the fire fades with each relight. |
| `wake_fire` Wake Fire | Fire | 3 | An enemy that dies while burning heals you for 1 / 2 / 3% of life, at most 5 times in 8 s | Fire's sustain in packs; nothing on a lone boss, where Cauterize is the answer. |
| `deep_burn` Deep Burn | Fire | 4 | An enemy that has burned for 3 s without its Ignite being used up takes a damage multiplier of 6 / 12 / 18% from you | The case for not pressing Lightning. Overload and Whin Fire reset the 3 s, except beneath Second Sun, where they do not use up the Ignite. Restless Glass sets off Overloads for you, so leave it out. Fire's one multiplier. |
| `first_frost` First Frost | Frost | 1 | Basic attacks Chill one step, never past 20%. Rank 1: the enemy struck. Rank 2: the staff bolt's whole burst, or the nearest second enemy within 1.5 m for a wand. Rank 3: that Chill lasts 6 s, not 4 s. Basics deal +6 / 10 / 14% bonus damage to Chilled enemies | Prepares a pack for Hoar Ring without spending a skill. Asks you to hold attack before you Freeze. |
| `brittle` Brittle | Frost | 2 | A damage multiplier of 8 / 14 / 20% against enemies that are Frozen or at 30% Chill | Rewards keeping full Chill on one enemy. Basics alone cannot reach 30%, so it does not work as a cheap splash. Frost's one multiplier. |
| `cold_patience` Cold Patience | Frost | 3 | When immunity or Thaw stops one of your Freezes, the enemy takes 40 / 70 / 100% SP Frost instead and keeps its Chill | Frost's boss payoff: every Freeze a boss shrugs off still hurts. |
| `black_ice` Black Ice | Frost | 3 | **Cross-tree (Storm).** A Lightning hit on a Frozen enemy does not end the Freeze. When that Freeze ends by itself, the enemy Shatters for 50 / 75 / 100% of a normal Shatter, once, however many Lightning hits landed. A heavy hit before then Shatters it at once in full instead; never both | Lets Storm break ice and keep the whole Freeze. The late Shatter counts as caused by the first Lightning hit, for bonuses and Answering Thunder. |
| `cracked_rime` Cracked Rime | Frost | 4 | Mana Barrier 8 / 16 / 24% larger. When it breaks, enemies within 4 m go to 30% Chill, at most once every 12 / 9 / 6 s | Losing the Barrier becomes the set-up for the next Shard or Ring. Best with a wand + focus. |
| `restless_glass` Restless Glass | Storm | 1 | **Cross-tree (all).** After five / four / three basic attacks that hit, the weapon head lights up. The charge waits up to 6 s and goes by itself into the next basic that hits a burning or Frozen enemy: that hit is Lightning, adds one Shock stack and can Overload. If there is none in 6 s, it lapses. Basics made while it is lit do not count toward the next | Nothing to count: see the light, hit something burning. Fire lights the target; a pure Storm Mage uses Fireball's fire and, better, Struck Tinder's, so take that first. On Frozen enemies it needs Black Ice to do more than Shock. |
| `struck_tinder` Struck Tinder | Storm | 2 | +2 / 4 / 6 points of crit chance. Lightning crits Ignite for 30 / 45 / 60% SP over 4 s | Storm's own fire, so Overload works with no points in Fire. |
| `answering_thunder` Answering Thunder | Storm | 3 | **Cross-tree (Fire, Frost).** Each skill or basic attack that causes a Shatter or Overload takes 0.1 / 0.2 / 0.3 s off your other cooldowns, once per cast; never the skill that caused it, never Blink | Rewards reacting often over reacting big. |
| `whole_glass` Whole Glass | Storm | 3 | +3 / 6 / 9% bonus damage while your Mana Barrier is at least half full | Makes keeping distance an attack stat. Without Cloth it works for the 6 s of each Storm Mantle, through the temporary Barrier. Weak in a brawl. |
| `lone_tree` Lone Tree | Storm | 4 | A damage multiplier of 3 / 5.5 / 8% against an enemy if you have hit no other enemy for 3 s. Every hit, burst, shard and ground pulse of yours counts as hitting; a burn already running on another enemy does not. An area skill checks everything it touches at once: one enemy inside gets the multiplier, two or more get none and start the 3 s again | Lightning finds the lone tree. Storm's boss talent; with helpers around a boss it asks you to aim past them, since Lash and Ball do not choose. Storm's one multiplier. |

Cap check, each tree at full ranks with every condition met: Fire 20% damage over time + 25% Firebrand = 45% bonus; Frost 14% (basics only); Storm 9%. One multiplier each: 18, 20 and 8%. Whin Fire, Cold Patience and the reactions are hits of their own, not bonuses. Crit chance 6 points, cast speed 15%, damage reduction 20%. Answering Thunder counts as cooldown recovery: at rank 3 it returns up to 0.11 s per second at level 60, under the README's 15%.

## Interactions within the class

No talents, gear or crits unless named. SP at level 1 is 13.2 with a staff and 10.3 with a wand. With average gear counted, a normal enemy's life is worth 747% SP to a staff at level 10, 1,079% at 30 and 1,296% at 60; to a wand 958, 1,384 and 1,662% ([table](balance.md)).

**1. Shard, Shard, Fireball (Frost alone; elites and bosses).** Level 10, staff, 4 m away, Shard rank 3 (181.5%), Fireball rank 2 (282% + 43% burn). The first Shard takes Chill to 20%, the second to 30% and Freezes. Press Fireball during the second Shard's flight: it cancels the Shard's recovery, leaves 0.52 s after it and lands 0.57 s after the Freeze starts (0.64 s from 10 m away). A boss is Frozen for 0.75 s, so it fits from any range, without waiting to see the ice. The Fireball then deals 282 + 200 (Shatter) + 43 = 525%, against 325% without the ice. Hoar Ring works too, on a boss that is already Chilled: it Freezes 0.40 s after contact. Fireball pressed at contact lands at 0.72 s, a Shard at 0.51 s, both inside the 0.75 s. Next to the boss a Shard can arrive before the ice does; use Fireball there.

**2. Basic attack, Ring, Fireball (Frost alone; packs).** Level 10, staff, five enemies close together, First Frost rank 2. A basic attack Chills the three in its burst to 10%. Hoar Ring rank 3 deals 5 × 181.5%, takes those three to 30% and the outer two to 20%, and Freezes the three 0.40 s after contact. Fireball, pressed at contact, lands at 0.72 s, 0.32 s into the Freeze, and Shatters all three; between them the bursts reach all five. The struck enemy takes 91 + 181.5 + 282 + 43 + 200 = 797% and the other two in the burst 709%, against a life of 734%: the struck one dies and the other two are left with 3%. The outer two take 382% and keep almost half. That is 79% of the pack's life, in 1.4 s with every recovery cancelled and 2.1 s without. It needs a tight pack, a basic attack first and a 12 s cooldown, and leaves the Mage inside 5 m.

**3. Pyre, Ember Bolt, Spark Lash (Fire + Storm; packs).** Level 30, wand + focus, all rank 5. Pyre leaves the wand at 0.38 s; Ember Bolt leaves at 0.64 s and lights one enemy by 0.84 s; Pyre's pulse at 0.88 s copies the fire to all five; the Lash leaves at 0.90 s or later. The Lash deals 4 × 180 = 720%, and Overload adds 5 × 150 = 750%: the same cast does twice the damage. With Struck Flint rank 3 all five are burning again at 75% SP, so a Lash more than 2 s later does it again without another fire.

**4. Static Field, Starfall (Storm alone).** Level 30, staff. The Field leaves at 0.40 s and holds everything in it at 3 Shock stacks. Starfall, cast at once, lands at 1.70 s. Each enemy takes (850 + 150) × 1.15 = 1,150%, against 850% for Starfall cast cold: 35% more for one 0.4 s set-up, with no fire anywhere.

**5. Ring, Spark Lash with Black Ice (Frost + Storm; packs).** Staff, Lash rank 5, Black Ice rank 3, five Chilled enemies close together. The Ring Freezes all five at 0.40 s. The Lash, cast after the Ring's recovery, lands at 0.65 s, deals 4 × 180 = 720% and leaves the ice whole. The Freeze runs its full 1.5 s and at 1.90 s four enemies Shatter; the bursts reach all five once, 5 × 200 = 1,000%. A Fireball at 0.72 s would have got the same Shatter at once, but ended the Freeze after 0.3 s: speed against safety.

**A tension on purpose:** Deep Burn wants fires left alone, Overload and Whin Fire use them up. The burner is better on a boss it can keep lit; the detonator is better in a pack.

## Builds

Points for levels 10, 30, 60 and 100 are in the sim tables.

- **Long Burn (Fire, staff).** Light everything and let it burn: Ember Bolt, Pyre, Firebrand, Second Sun. It leaves Whin Fire and Struck Flint alone until level 100 and lives on Deep Burn. Below level 100 it uses no reactions at all, which makes it the easy build and the proof that Fire stands alone. At level 100, Restless Glass turns it into a detonator, and Deep Burn then works mostly beneath Second Sun. Weak point: nothing on the bar saves you; swap Second Sun for Cauterize or Storm Mantle.
- **Icebreaker (Frost, staff).** Chill with basics, Freeze with the Ring or the Ward, break with Shard and Fireball. Lowest pack damage and by far the best control. On a boss Shatter adds only about 1% up to level 60, because holding Fireball for the one 0.75 s window in 6.75 s costs more than it gains; take it when it lines up. Cold Patience (about 8%) and Brittle (about 15%) are what carry Frost there.
- **Stormglass (Storm, wand + focus).** Fireball lights, Lash and Ball Overload, Static Field raises it all. Whole Glass asks you to keep the Barrier up. Best in packs. Weak point: one element in most of its hits, so a Lightning-resistant enemy hurts it most, and its bonus is lost while the Barrier is down.
- **Flint and Steel (Fire + Storm, wand + focus).** Both trees taken to tier 4, no capstone before level 100, and even then none on the bar. Ember Bolt or Firebrand lights, Lash and Ball set off, Struck Flint relights, Answering Thunder brings it all round again. Level with Icebreaker for the highest boss damage, behind only Stormglass on a pack, and the most buttons.

Damage, kill times and survival of every build are in [balance.md](balance.md).

## Open points

1. **Fireball damage.** PR #32's 38 should become 35 plus a 5 damage Ignite. Needs Gameplay to change it there.
2. **Changes to the Skills tab.** Approved by M on 26 Dec 2026. The numbers stay PROPOSED until playtested, and each change can still be put back by itself. Skills not listed do what the tab says; the rank 3 rules are additions everywhere, since the tab has none.

| Skill | The tab says | Here |
| --- | --- | --- |
| Fireball | A fire projectile that bursts in 2.5 m | Also Ignites the enemy it strikes; 2.1 m with a wand + focus |
| Ember Bolt | A chance to Ignite | Always Ignites |
| Firebrand | For 8 s, every spell Ignites | Also 12 → 25% bonus damage to burning enemies |
| Cauterize | Heals 30% of life over 3 s | 20 → 30% by rank; also stops Bleed |
| Second Sun | A burning orb for 10 s | Also Ignites, and Ignites beneath it are not used up |
| Frost Nova, now **Hoar Ring** | "A 5 m ring that Chills, and Freezes enemies already Chilled" | New name; the Freeze comes 0.4 s later, when the ring draws back in |
| Rime Ward | 20% less damage; freeze enemies that strike you | 15 → 30% by rank since 29 Dec 2026 (PROPOSED; it was 10 → 20%); Freezes each enemy once per Ward, from within 4 m |
| Glacier Shell | Invulnerable for 2 s, then heal 15% | 10 → 15% by rank; can be left early; the ice stays 3 s as cover |
| Long Winter | For 12 s, Shattered enemies burst into freezing shards | Also an opening wave, 430% SP |
| Static Field | 3 Shock stacks in 4 m | Also 160 → 240% SP over 5 s |
| Storm Mantle | Refill the Barrier, 20% speed for 6 s | 60 → 100% refill by rank; 20% movement speed, 8 → 15% cast and attack speed; a temporary Barrier without Cloth |
| Starfall | Overloads burning enemies | Also heavy, and 3 Shock stacks count as burning |

3. **Early pack bursts.** One Hoar Ring never Freezes an unchilled pack, because Blink, ring, Fireball took over 80% of a level 10 pack in 1.1 s when it did (on #149's earlier, lower mob life). Combo 2 still takes 79% in 1.4 to 2.1 s when the pack stands tight. If play shows that is too much, lower Shatter before the Ring.
4. **The Ring's 0.4 s wait** is a guess. Too short and the way back is not seen; too long and it feels broken. For the first playtest.
5. **Restless Glass before Struck Tinder** is weak for a pure Storm Mage: Lash and Ball have usually used Fireball's fire already. In a trial run of the simulation at rank 1 and level 10 it added nothing on a boss and 2% on a pack; at rank 3 with Struck Tinder 1 to 2%, and 5 to 6% beside Fire. The Storm build therefore takes it after level 10.
6. **Answering Thunder** went from 0.6 to 0.3 s at rank 3, so that refunds stay under the 15% the README allows a tree as cooldown recovery. It now adds 2 to 4% damage to a Storm build and nothing dependable to Frost. If play shows it is not worth its points, give it another effect, not more seconds.
7. **Splitting between two trees** is level with its two parent trees on a pack and 3% ahead on a boss at level 60, inside the README's 15%.
8. **Basic attack element.** Staff and wand basics stay Physical, as in spec 0002. First Frost and Restless Glass then have to recolour them. If basics take an element later, both need another look.
9. **Five slots at level 100.** 99 points buy far more actives than a bar can hold, so late points go mostly into passives. All three classes share this.
10. **Armoured enemies do not resist the Mage** beyond basics. The README's Resistant enemy does, by about as much as Armour costs a Warrior.
11. **Colour codes for Frost and Lightning** are placeholders; the art direction names the colours but gives no values.

## Sim tables

Values are for a staff. Reaction damage is not in the actives table. Bursts and Ignites a passive adds are given as shares, explained in the condition column.

<!-- sim:actives -->

| id | tree | tier | tag | element | weight | cd | windup | recovery | dmg_r1 | dmg_r5 | dot_r1 | dot_r5 | dot_s | targets | area | riders |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| fireball | core | 0 | spell | fire | heavy | 5 | 0.52 | 0.48 | 262 | 341 | 40 | 52 | 4 | 3 | 1 | 0 |
| ember_bolt | fire | 1 | spell | fire | light | 3 | 0.30 | 0.30 | 110 | 165 | 50 | 75 | 4 | 1 | 1 | 0 |
| pyre | fire | 1 | spell | fire | light | 12 | 0.45 | 0.35 | 0 | 0 | 225 | 338 | 5 | 5 | 0.55 | 0 |
| cauterize | fire | 2 | self | fire | none | 40 | 0.25 | 0.25 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0.35 |
| firebrand | fire | 4 | self | fire | none | 20 | 0.20 | 0.20 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 |
| second_sun | fire | 5 | spell | fire | light | 90 | 0.60 | 0.50 | 0 | 0 | 930 | 930 | 10 | 5 | 0.55 | 0 |
| frost_shard | frost | 1 | spell | frost | heavy | 3 | 0.36 | 0.30 | 145 | 218 | 0 | 0 | 0 | 1 | 1 | 0.15 |
| hoar_ring | frost | 1 | spell | frost | medium | 12 | 0.35 | 0.35 | 145 | 218 | 0 | 0 | 0 | 5 | 0.55 | 0.35 |
| rime_ward | frost | 2 | self | frost | none | 20 | 0.20 | 0.20 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0.35 |
| glacier_shell | frost | 4 | self | frost | none | 45 | 0.15 | 0.20 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0.5 |
| long_winter | frost | 5 | spell | frost | heavy | 60 | 0.45 | 0.35 | 430 | 430 | 0 | 0 | 0 | 5 | 0.55 | 0.35 |
| spark_lash | storm | 1 | spell | lightning | light | 4 | 0.30 | 0.30 | 120 | 180 | 0 | 0 | 0 | 4 | 0.65 | 0 |
| ball_of_starlight | storm | 1 | spell | lightning | light | 12 | 0.40 | 0.35 | 205 | 308 | 0 | 0 | 0 | 5 | 0.55 | 0 |
| storm_mantle | storm | 2 | self | lightning | none | 25 | 0.20 | 0.20 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 |
| static_field | storm | 4 | spell | lightning | light | 14 | 0.40 | 0.30 | 160 | 240 | 0 | 0 | 0 | 5 | 0.55 | 0.35 |
| starfall | storm | 5 | spell | lightning | heavy | 90 | 0.70 | 0.50 | 850 | 850 | 0 | 0 | 0 | 5 | 0.55 | 0 |

<!-- sim:effects -->

| id | tree | tier | kind | stat | r1 | rmax | condition | up_boss | up_pack |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| banked_coals | fire | 1 | passive | inc_dot | 8 | 20 | always | 1 | 1 |
| whin_fire | fire | 2 | passive | reaction | 40 | 100 | burst in % SP when a Fireball hits a burning target | 0.8 | 0.9 |
| struck_flint | fire | 3 | passive | reaction | 40 | 100 | relit Ignite in % of the used one; needs Lightning | 1 | 1 |
| wake_fire | fire | 3 | passive | regen | 0.6 | 1.8 | % life per second; burning kills; pack only | 0 | 1 |
| deep_burn | fire | 4 | passive | more_damage | 6 | 18 | target burned 3 s unbroken; Overloads beneath Second Sun do not break it | 0.85 | 0.55 |
| cauterize | fire | 2 | buff | heal | 20 | 30 | on cast; every 33 s with basics | 0.1 | 0.1 |
| cauterize | fire | 2 | buff | utility | 40 | 40 | rank 3 flare; % SP Ignite in 3 m | 0.1 | 0.1 |
| firebrand | fire | 4 | buff | inc_damage | 12 | 25 | burning targets; 8 s after cast | 0.55 | 0.55 |
| firebrand | fire | 4 | buff | utility | 60 | 90 | % SP Ignite on every spell hit; 8 s after cast | 0.55 | 0.55 |
| second_sun | fire | 5 | capstone | utility | 40 | 40 | % SP Ignite beneath it; Ignites not used up; 10 s | 0.17 | 0.17 |
| first_frost | frost | 1 | passive | inc_damage | 6 | 14 | basic attacks on Chilled targets only; uptime includes their share of damage | 0.3 | 0.3 |
| brittle | frost | 2 | passive | more_damage | 8 | 20 | target Frozen or at 30% Chill | 0.8 | 0.35 |
| cold_patience | frost | 3 | passive | reaction | 40 | 100 | % SP when a Freeze is denied, once per 2 s | 0.8 | 0.3 |
| black_ice | frost | 3 | passive | reaction | 50 | 100 | % of a Shatter when a Freeze that Lightning hit ends by itself; uptime is the time Frozen | 0.1 | 0.15 |
| cracked_rime | frost | 4 | passive | barrier_pct | 8 | 24 | always | 1 | 1 |
| rime_ward | frost | 2 | buff | dr | 15 | 30 | 8 s after cast | 0.45 | 0.45 |
| rime_ward | frost | 2 | buff | utility | 80 | 80 | rank 3 break; % SP in 4 m | 0.05 | 0.05 |
| glacier_shell | frost | 4 | buff | heal | 10 | 15 | on leaving the Shell | 0.05 | 0.05 |
| glacier_shell | frost | 4 | buff | utility | 3 | 3 | s the 1.5 m ice block stands after leaving | 0.08 | 0.08 |
| long_winter | frost | 5 | capstone | utility | 60 | 60 | % SP per shard; Thaw 1 s on normal enemies only; 12 s | 0.3 | 0.3 |
| restless_glass | storm | 1 | passive | reaction | 5 | 3 | basics that hit to charge; spent within 6 s on a burning or Frozen target, else lost | 1 | 1 |
| struck_tinder | storm | 2 | passive | crit_chance | 2 | 6 | always | 1 | 1 |
| struck_tinder | storm | 2 | passive | utility | 30 | 60 | % SP Ignite on Lightning crits | 1 | 1 |
| storm_mantle | storm | 2 | buff | speed | 8 | 15 | 6 s after cast | 0.3 | 0.3 |
| storm_mantle | storm | 2 | buff | utility | 60 | 100 | % of Barrier refilled on cast | 0.3 | 0.3 |
| storm_mantle | storm | 2 | buff | utility | 15 | 15 | % of life as a temporary Barrier for 6 s; only if yours is smaller, so 0 for these Cloth builds | 0 | 0 |
| answering_thunder | storm | 3 | passive | reaction | 0.1 | 0.3 | s off the other cooldowns per cast that reacts | 1 | 1 |
| whole_glass | storm | 3 | passive | inc_damage | 3 | 9 | Barrier at least half full, in Cloth; about 0.3 without it | 0.6 | 0.5 |
| static_field | storm | 4 | buff | taken | 15 | 15 | targets in the Field; replaces ordinary Shock | 0.5 | 0.5 |
| lone_tree | storm | 4 | passive | more_damage | 3 | 8 | no other enemy hit for 3 s; boss value allows for helpers | 0.8 | 0 |
| starfall | storm | 5 | capstone | utility | 150 | 150 | % SP Overload at 3 Shock stacks | 0.02 | 0.02 |

<!-- sim:builds -->

| build | setup | level | bar | points |
| --- | --- | --- | --- | --- |
| long_burn | staff | 10 | fireball, ember_bolt, pyre | ember_bolt:5, pyre:3, banked_coals:1 |
| long_burn | staff | 30 | fireball, ember_bolt, pyre, firebrand, second_sun | ember_bolt:5, pyre:5, banked_coals:3, cauterize:4, wake_fire:3, firebrand:5, deep_burn:3, second_sun:1 |
| long_burn | staff | 60 | fireball, ember_bolt, pyre, firebrand, second_sun | ember_bolt:5, pyre:5, banked_coals:3, cauterize:5, wake_fire:3, firebrand:5, deep_burn:3, second_sun:1, spark_lash:5, struck_tinder:3, storm_mantle:5, whole_glass:3, lone_tree:3, first_frost:3, hoar_ring:2, rime_ward:5 |
| long_burn | staff | 100 | fireball, ember_bolt, pyre, firebrand, second_sun | ember_bolt:5, pyre:5, banked_coals:3, cauterize:5, whin_fire:3, struck_flint:3, wake_fire:3, firebrand:5, deep_burn:3, second_sun:1, spark_lash:5, ball_of_starlight:5, restless_glass:3, storm_mantle:5, struck_tinder:3, answering_thunder:3, whole_glass:3, static_field:5, lone_tree:3, starfall:1, first_frost:3, frost_shard:5, brittle:3, rime_ward:5, hoar_ring:5, black_ice:3, cold_patience:3 |
| icebreaker | staff | 10 | fireball, frost_shard, hoar_ring | frost_shard:5, hoar_ring:3, first_frost:1 |
| icebreaker | staff | 30 | fireball, frost_shard, hoar_ring, rime_ward, long_winter | frost_shard:5, hoar_ring:5, first_frost:3, rime_ward:3, brittle:3, cold_patience:3, long_winter:1, ember_bolt:5, whin_fire:1 |
| icebreaker | staff | 60 | fireball, frost_shard, hoar_ring, rime_ward, long_winter | frost_shard:5, hoar_ring:5, first_frost:3, rime_ward:5, brittle:3, cold_patience:3, glacier_shell:2, cracked_rime:3, long_winter:1, spark_lash:5, struck_tinder:3, storm_mantle:2, answering_thunder:3, whole_glass:3, lone_tree:3, ember_bolt:5, banked_coals:3, whin_fire:2 |
| icebreaker | staff | 100 | fireball, frost_shard, hoar_ring, rime_ward, long_winter | frost_shard:5, hoar_ring:5, first_frost:3, rime_ward:5, brittle:3, cold_patience:3, black_ice:3, glacier_shell:5, cracked_rime:3, long_winter:1, spark_lash:5, ball_of_starlight:5, restless_glass:2, storm_mantle:5, struck_tinder:3, answering_thunder:3, whole_glass:3, static_field:5, lone_tree:3, starfall:1, ember_bolt:5, pyre:5, banked_coals:3, whin_fire:3, cauterize:5, wake_fire:3, struck_flint:1, deep_burn:3 |
| stormglass | wand_focus | 10 | fireball, spark_lash, ball_of_starlight | spark_lash:5, ball_of_starlight:4 |
| stormglass | wand_focus | 30 | fireball, spark_lash, ball_of_starlight, static_field, starfall | spark_lash:5, ball_of_starlight:5, restless_glass:3, struck_tinder:3, whole_glass:3, static_field:3, starfall:1, ember_bolt:5, banked_coals:1 |
| stormglass | wand_focus | 60 | fireball, spark_lash, ball_of_starlight, static_field, starfall | spark_lash:5, ball_of_starlight:5, restless_glass:3, storm_mantle:4, struck_tinder:3, answering_thunder:3, whole_glass:3, static_field:5, lone_tree:3, starfall:1, ember_bolt:5, pyre:5, struck_flint:3, wake_fire:3, cauterize:3, banked_coals:3, whin_fire:2 |
| stormglass | wand_focus | 100 | fireball, spark_lash, ball_of_starlight, firebrand, starfall | spark_lash:5, ball_of_starlight:5, restless_glass:3, storm_mantle:5, struck_tinder:3, answering_thunder:3, whole_glass:3, static_field:5, lone_tree:3, starfall:1, ember_bolt:5, pyre:5, banked_coals:3, cauterize:5, whin_fire:3, struck_flint:3, wake_fire:3, firebrand:5, deep_burn:3, second_sun:1, first_frost:3, frost_shard:5, brittle:3, rime_ward:5, hoar_ring:5, black_ice:3, cracked_rime:3 |
| flint_and_steel | wand_focus | 10 | fireball, ember_bolt, spark_lash | ember_bolt:5, spark_lash:4 |
| flint_and_steel | wand_focus | 30 | fireball, ember_bolt, pyre, spark_lash, ball_of_starlight | ember_bolt:5, pyre:5, struck_flint:3, spark_lash:5, ball_of_starlight:5, restless_glass:3, struck_tinder:3 |
| flint_and_steel | wand_focus | 60 | fireball, ember_bolt, firebrand, spark_lash, ball_of_starlight | ember_bolt:5, pyre:5, banked_coals:3, struck_flint:3, wake_fire:3, cauterize:2, firebrand:5, deep_burn:3, spark_lash:5, ball_of_starlight:5, restless_glass:3, struck_tinder:3, answering_thunder:3, whole_glass:3, storm_mantle:5, lone_tree:3 |
| flint_and_steel | wand_focus | 100 | fireball, ember_bolt, firebrand, spark_lash, ball_of_starlight | ember_bolt:5, pyre:5, banked_coals:3, cauterize:5, whin_fire:3, struck_flint:3, wake_fire:3, firebrand:5, deep_burn:3, second_sun:1, spark_lash:5, ball_of_starlight:5, restless_glass:3, storm_mantle:5, struck_tinder:3, answering_thunder:3, whole_glass:3, static_field:5, lone_tree:3, starfall:1, first_frost:3, frost_shard:5, brittle:3, rime_ward:5, hoar_ring:5, black_ice:3, cracked_rime:3 |

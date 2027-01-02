# Warrior skill trees

Owner: Design · Status: **PROPOSED**. Follows [the shared standard](README.md); names and intent come from the combat doc's Skills tab, and spec 0004 wins where the two differ. Timings and cooldowns are PLACEHOLDER (#67)

## The class in five lines

1. **Rhythm:** crash in with a charge or Leap, land two or three heavy blows, basic-attack to bring the cooldowns back, and leave only when a red marker says so.
2. **Bulwark** (hand axe + targe) turns blocked hits into damage, and its own skills each guarantee one block, so it never waits on luck. It is by far the safest tree, better on a boss than on a wide pack, and gives up some damage on both.
3. **Ravager** (Sparth) cuts wide and sets up Bleeds to cash in. It clears packs fastest and has the least protection.
4. **Warcry** (either weapon) makes a few seconds count for more. Its shouts are blows struck with the weapon, stacked and then followed by one big skill.
5. **Momentum** is never spent: Ravager climbs it, Bulwark keeps it alive by standing in the blows, Warcry's windows are worth most at five stacks. **Weakness:** nothing reaches past 8 m, a heavy windup must be cancelled to escape, and Chaos damage and hits from behind get past Armor and Block.

**Heavy skills:** Sundering Strike, Hold the Line's shove, The Last Gate's bursts, Cleave, Headlong, Reaper's Spin, Battle Shout, Gallowglass Charge.

Heavy skills fill 25 points of a Stagger bar, cannot be dodged by a mob that dodges, and lose least to Armor. In the cards, a **bonus** adds to every other bonus and a **multiplier** stands alone (README).

## Tree maps

### Bulwark: needs the targe, except Shoulder First and Rooted Oak

| Tier | Talent | Kind | Ranks | In one line |
| --- | --- | --- | --- | --- |
| 1 | Shield Rush | Active | 5 | Charge in, knock the group back, stagger one |
| 1 | Shield Bash | Active | 5 | Fast single-target interrupt |
| 1 | Shoulder First (cross-tree) | Passive | 3 | Less damage taken after Leap or any charge |
| 2 | Hold the Line | Active | 5 | Guard, store blocked hits, shove them back |
| 2 | Answering Edge | Passive | 3 | More bite for 3 s after a block |
| 3 | Paid in Iron | Passive | 3 | Blocked hits heal |
| 3 | Rooted Oak | Passive | 3 | Hits taken or blocked keep and build Momentum |
| 4 | Iron Oath | Active | 5 | Pull the pack in and take less damage |
| 4 | Weight of the Targe | Passive | 3 | Armor adds damage to shield skills |
| 5 | The Last Gate | Capstone | 1 | Cannot die for 6 s; blocks burst outward |

**Tree rule, the sure block (targe only).** When Shield Rush arrives, Shield Bash hits an enemy or Iron Oath makes contact, the next hit from the front 120° within 2 s is always blocked. One block per cast. It does not stack: a new cast only restarts the 2 s. Hits that cannot be blocked do not use it up, and it counts as a block for every passive.

### Ravager: Cleave, Headlong and Reaper's Spin need the Sparth, the rest works with either weapon

| Tier | Talent | Kind | Ranks | In one line |
| --- | --- | --- | --- | --- |
| 1 | Cleave | Active | 5 | 240° sweep, two Momentum stacks |
| 1 | Headlong | Active | 5 | Rush through the pack, Bleed, cut Armor |
| 1 | Blood Up (cross-tree) | Passive | 3 | At five Momentum, one skill hits harder |
| 2 | Reaper's Spin | Active | 5 | 3 s moving spin |
| 2 | Open Veins | Passive | 3 | Crit chance against Bleeding enemies |
| 3 | Red Wages | Passive | 3 | Hitting Bleeding enemies heals |
| 3 | The Heavy Road | Passive | 3 | Trade Momentum's speed for damage |
| 4 | Bloodrush | Active | 5 | Every hit Bleeds, kills shorten cooldowns |
| 4 | No Quarter | Passive | 3 | Damage multiplier against nearly dead enemies |
| 5 | Red Harvest | Capstone | 1 | Momentum cannot fall and climbs to ten |

### Warcry: either weapon

| Tier | Talent | Kind | Ranks | In one line |
| --- | --- | --- | --- | --- |
| 1 | Battle Shout | Active | 5 | A blow that hits 4 m and raises your damage |
| 1 | Gallowglass Charge | Active | 5 | 8 m charge to one enemy, stagger it |
| 1 | Called Stroke (cross-tree) | Passive | 3 | The next skill after a shout hits harder |
| 2 | Keening | Active | 5 | Enemies hit softer; near ones cower, far ones flee |
| 2 | Deep Lungs | Passive | 3 | Shouting into a crowd shortens that shout |
| 3 | Breath Between Blows | Passive | 3 | Regeneration after a shout |
| 3 | Fear Feeds (cross-tree) | Passive | 3 | Staggered or keened enemies take bonus damage |
| 4 | Defiant Roar | Active | 5 | Cleanse and heal at once |
| 4 | Two Voices | Passive | 3 | Damage multiplier while two shouts overlap |
| 5 | Song of the Fallen Legion | Capstone | 1 | For 10 s, a pale rank of axes answers your hits |

## Cards

Contact ticks are written 60 Hz / 120 Hz. SP at item level 1 is 18 with the Sparth and 17 with hand axe + targe. "Armoured takes n%" is what the README's Armoured mob removes from a rank 1 hit, against 40% from a basic. "Standard" control means the README's rules for both schemes. Budget lines use the 0.60 s basic for Bulwark and the 0.85 s one elsewhere. Melee skills that hit add one Momentum stack each unless a card says otherwise; shouts add none. Every direct hit has 5% crit for 150%. Leap cancels every skill at any moment. None of these skills gains from Agility or Intellect.

A boss is never knocked back or moved, and each Stagger adds 100 points to its bar instead. Hold the Line's guard and Reaper's Spin are channels: walking does not end them, and pressing another skill does (the guard shoves first).

### Sundering Strike (core)

- **Role:** the opener's single big hit, and the class's answer to Armor before any tree is chosen.
- **Does:** overhead chop. Hits everything in a 40° cone, 2.5 m long, and in a 2 m circle where the axe lands; an enemy in both is hit once. Works with both weapons at the same timing. Magnetism carries the hero up to 2 m. It costs no points and gains ranks at levels 10, 20, 30 and 40. *Rank 3 (level 20):* the shockwave runs on and hits a second 2 m circle, centred 2 m behind the first, for half damage. An enemy already hit is not hit again. Line up the one in front with those behind it.
- **Numbers:** windup 0.43 s (26 / 52), recovery 0.73 s, cooldown 5 s. 256 → 333% SP (a core skill grows 1.3 times, README). The second circle deals half of the rank's value, 147% at rank 3 and 167% at rank 5, 0.10 s later (6 / 12). Budget: (100 × 1.16 ÷ 0.85 + 125) × 1.0 = 261. If the second circle is charged as area, halfway to a 3-target skill (0.875), the budget is 229 and 256 is 12% over, inside the tolerance. With the 0.60 s basic it would be 318, so the targe setup gets 20% less than its formula value; the figure is fixed by PR #32.
- **Scaling:** Strength +0.5% damage a point. Stamina nothing.
- **Defences:** Armoured takes 21%. Heavy, so Nimble cannot dodge it. Veiled: opens the barrier but is too slow to keep it down. Hero: none during the windup.
- **Crit, speed, DoT:** one crit roll per enemy; speed shortens both phases; no DoT.
- **Control:** standard.
- **Reads as:** a vertical line that ends in a round ring on the floor, from rank 3 with a fainter ring behind it.
- **Later: animation / VFX / sound:** `twohand_chop` and a one-handed chop; pale silver trail, 2 m dust ring; a short effort and an iron-on-stone crack. The ground cracks, looks only.

### Bulwark

#### Shield Rush

- **Role:** the way in when surrounded or about to be: it makes room, which no other charge does.
- **Does:** charges up to 7 m at 28 m/s, targe first, and stops at the target's edge. On arrival a 2 m circle takes the hit and is knocked back 1.5 m; the target itself is staggered for 1 s and not moved. Cannot be stopped on the way, still takes damage. With no enemy in the pick it runs the full 7 m and slams there. *Rank 3:* the targe is up during the run: frontal hits and projectiles are blocked, and each counts as a block for the passives. The charge can now be aimed into fire. The sure block on arrival comes at every rank.
- **Numbers:** travel is the windup, 0.25 s (15 / 30), recovery 0.35 s, cooldown 6 s. 40 → 60% SP. Budget: (100 × 0.60 ÷ 0.60 + 150) × 1.0 × (1 − 0.85) = 38; riders gap-closer 35, Stagger 35, knockback and sure block 15 together, since both buy the same moment of room.
- **Scaling:** Strength damage and, through Weight of the Targe, Armor. Stamina nothing.
- **Defences:** Armoured takes 52%, so it is not a damage skill against armour. Nimble can dodge the hit and its Stagger; the hero still arrives. Veiled: a small first scratch. Hero: one sure block on arrival, every frontal hit during the run from rank 3.
- **Crit, speed, DoT:** can crit; speed shortens the recovery only, travel never changes; no DoT.
- **Control:** never walks first in click-to-move: out of range it runs its full distance toward the cursor.
- **Reads as:** a low disc driving forward, then bodies opening outward in a ring.
- **Later: animation / VFX / sound:** shoulder-first run and slam; pale silver bow wave, dust; boot thuds, wood-and-iron slam, one grunt.

#### Shield Bash

- **Role:** the class's quickest interrupt, held for the attack that must not land.
- **Does:** targe punch in a line 0.9 m long and 0.8 m wide, through everything in it. The aim-lock target is staggered for 1.5 s, which stops its attack; others in the line only take damage. A boss gets 100 points on its stagger bar instead. The next frontal hit within 2 s is surely blocked. *Rank 3:* a Bash that lands on an enemy in its windup gives back 2 s of its own cooldown, at most once per enemy every 8 s, bosses included. Waiting for the tell beats using it on cooldown, and turning to a second enemy pays the refund again. One enemy cannot be chain-staggered: after each Stagger a normal mob is immune for 1.5 s and a rare one for 4 s (README), whichever skill comes next, and a Bash in that time does damage but stops nothing.
- **Numbers:** windup 0.22 s (14 / 27), recovery 0.40 s, cooldown 6 s. 172 → 258% SP. Budget: (100 × 0.62 ÷ 0.60 + 150) × 1.0 × (1 − 0.35) = 165 (+4%); rider Stagger. The sure block is left out: it belongs to the tree, like a passive. Charged as a minor rider it would hold Bash to 146%, see open point 6.
- **Scaling:** Strength damage and Armor through Weight of the Targe. Stamina nothing.
- **Defences:** Armoured takes 23%. Medium, so Nimble can dodge it, Stagger included: use Hold the Line there. Veiled: the Stagger works through the barrier and buys the time to break it. Hero: normal Block stays up during it, then one sure block.
- **Crit, speed, DoT:** can crit; speed shortens both phases, so the interrupt comes sooner; no DoT.
- **Control:** standard. The 0.9 m reach leans on magnetism, 2.9 m in all.
- **Reads as:** one short straight jab from the shield side, target snapping back.
- **Later: animation / VFX / sound:** `shield_bash` clip (contact marker pending, #106); small silver flash at the rim; flat wooden knock, clipped effort.

#### Hold the Line

- **Role:** turns a barrage into one blow. The only skill that is stronger the more you are attacked.
- **Does:** raises the targe for up to 2 s, or until the key is released, and moves at 50% speed. Every blockable hit from the front 120° is blocked and 30% of its original damage goes back to the attacker. Ground areas, Damage over time and hits from behind get through. The guard ends in a shove, 120° and 2 m, that deals base damage plus a bonus for each hit blocked, three at most. Leap out of the guard forfeits the shove; the cooldown is refunded only if Leap came before the guard was up. *Rank 3:* a hit blocked in the first 0.3 s counts as three and staggers a melee attacker (100 bar points on a boss). A well-read attack can be answered at once instead of held for.
- **Numbers:** guard up in 0.10 s (6 / 12); guard 2.0 s, shove 0.15 s after release, then 0.25 s of recovery: 2.50 s in all if held to the end. Cooldown 10 s. Rank 1: 110% SP + 70% per blocked hit; rank 5: 165% + 105%. Budget: (100 × 2.50 ÷ 0.60 + 250) × 0.75 × (1 − 0.50) = 250, met at two blocks; riders full Block 35, reflect 15. Three blocks give 320%, 28% over, as the reward for three hits taken or one well timed.
- **Scaling:** Strength raises the shove and Armor feeds it (Weight of the Targe). The reflected part follows the enemy's hit only. Stamina gives room for what gets round the guard.
- **Defences:** Armoured takes 16%, the lowest in the tree. The shove is heavy, so Nimble cannot dodge it. Veiled: a strong opener. Hero: Block is certain for 2 s, and Armor then works on the 30% that is left.
- **Crit, speed, DoT:** the shove can crit, the reflect cannot; speed shortens raising, shove and recovery, never the 2 s; no DoT.
- **Control:** the guard faces the cursor. WASD walks any way, so backing off with the guard up is easy. In click-to-move the guard faces the cursor while the left button is up; pressing it locks the guard's facing and walks to the cursor, so backing off works there too.
- **Reads as:** a planted, still shape behind a raised disc, then a short fan forward.
- **Later: animation / VFX / sound:** guard walk, brace on hit, shove; silver sparks at each block, brighter for the timed one; rising knocks of iron on wood, one short grunt on the shove.

#### Iron Oath

- **Role:** gathers the pack. The class's only pull, and its longest damage reduction.
- **Does:** on contact, normal enemies within 6 m are dragged to 1.5 m in front of the hero, stopping at walls; elites and bosses are not moved. For 8 s the hero takes less damage from every type. The first frontal hit in the 2 s after contact is surely blocked. A pull is not a Stagger: a windup carries on. *Rank 3:* pressing the key again once during the stance pulls a second time (0.30 s windup, no refresh, no second sure block). Push with Shield Rush, then pull again.
- **Numbers:** windup 0.30 s (18 / 36), recovery 0.35 s, cooldown 20 s. 20 → 30% less damage taken, up 40% of the time. No damage, so no damage budget. Above the 25% cap at rank 5, under the README's exception for short cooldown skills.
- **Scaling:** Strength (Armor) and Stamina both make the 8 s worth more; the reduction multiplies with them.
- **Defences:** no damage, so enemy defences do not matter, but Nimble mobs are pulled without a roll. Hero: applies after Block and Armor; helps against Chaos and other non-Physical hits, which Armor does not.
- **Crit, speed, DoT:** no crit; speed shortens the cast; also cuts damage over time taken.
- **Control:** standard; needs no aim.
- **Reads as:** many lines running inward to one squat figure.
- **Later: animation / VFX / sound:** axe laid across the targe and drawn in; silver streaks along the floor, a dull rim on the hero; low iron drone, a growl through the teeth.

#### The Last Gate (capstone)

- **Role:** the one moment the Warrior can stand in something deadly on purpose.
- **Does:** for 6 s life cannot fall below 1, whatever the source. Each blocked hit bursts for 83% SP in 3 m, at most once every 0.5 s and six times in all. Bursts not used by the end go off together at half value. When it ends, life below 20% is set to 20%. It adds no Block chance, so Hold the Line is the partner, and Bash or Shield Rush each add one sure block.
- **Numbers:** windup 0.10 s (6 / 12), recovery 0.30 s, cooldown 90 s. 500% SP with six blocks, 250% with none. A pack gives six; a lone boss gives two or three, so 333 to 375%. Budget: (100 × 0.40 ÷ 0.60 + 500 + 1050) × 0.55 × (1 − 0.35) = 578; rider heal. It is paid 14% under that budget on purpose (PROPOSED, 29 Dec 2026): at 600% its blow on a full pack let a Gatekeeper win 18% of act 4's harder packs without moving, against a limit of 10%.
- **Scaling:** Strength damage and Armor through Weight of the Targe. Stamina raises the 20% floor in real life.
- **Defences:** Armoured takes 32% per burst. Bursts are heavy areas, so Nimble cannot dodge them. Veiled: repeated bursts hold the barrier down. Hero: sits after every other defence.
- **Crit, speed, DoT:** each burst rolls crit; speed shortens the cast only; damage over time cannot kill during it.
- **Control:** standard; needs no aim.
- **Reads as:** a standing square of pale light round the hero that kicks outward in rings.
- **Later: animation / VFX / sound:** targe slammed down on its rim; four silver posts at the corners, a ring per burst; a gate-like boom, each block louder. Dust jumps at each ring.

### Ravager

#### Cleave

- **Role:** the pack's bread-and-butter blow and the fastest way to five Momentum.
- **Does:** right-to-left sweep, 240° at 2.5 m; enemies are hit in the order the blade passes them over 0.12 s. Adds two Momentum if it hits anything. *Rank 3:* pressing the key again during recovery swings back left to right for half damage, without Momentum, with a new 0.45 s recovery. Stay for the second cut or walk away.
- **Numbers:** windup 0.40 s (24 / 48), recovery 0.55 s, cooldown 6 s. 145 → 218% SP. Budget: (100 × 0.95 ÷ 0.85 + 150) × 0.75 × (1 − 0.15) = 167 (−13%); rider Momentum. Kept low on purpose: the Sparth's basic already hits everything in its arc.
- **Scaling:** Strength damage. Stamina nothing.
- **Defences:** Armoured takes 32%. Heavy, so Nimble cannot dodge it. Veiled: good across a group, but follow it with basics. Hero: none.
- **Crit, speed, DoT:** crit rolled per enemy; speed shortens both phases and the sweep; no Bleed without Bloodrush.
- **Control:** standard.
- **Reads as:** a wide flat crescent open only at the hero's back.
- **Later: animation / VFX / sound:** full-body sweep and a backhand return; pale silver crescent that lasts under 0.2 s; low rush of air, wet thuds in sequence, one grunt on the first sweep. Grass and cloth in the arc bend.

#### Headlong

- **Role:** goes through, not to. It starts Bleeds, softens Armor and ends on the far side.
- **Does:** rushes the full 8 m at 30 m/s through enemies along a 1.2 m wide path and ends in a 180° sweep at 2.5 m. Each enemy is struck once, by the path or by the sweep, Bleeds and loses 20% of its Armor for 6 s. Stops only at walls. *Rank 3:* an enemy that is already Bleeding takes what is left of that Bleed at once, then the new Bleed starts. Order matters: Bleed first, rush through second.
- **Numbers:** travel 8 ÷ 30 = 0.267 s (16 / 32; the table has 0.266 so it rounds to spec 0004's ticks), recovery 0.45 s, cooldown 7 s. 55 → 83% SP hit + 40 → 60% SP Bleed over 4 s. Budget: (100 × 0.72 ÷ 0.85 + 175) × 0.75 × (1 − 0.50) = 97 against 95; riders gap-closer 35, Armor cut 15; the Bleed is counted as damage, not as a rider.
- **Scaling:** Strength raises hit and Bleed. Stamina nothing.
- **Defences:** Armoured takes 53% off the hit and nothing off the Bleed; afterwards the cut lowers a basic's loss from 40% to 35%. Heavy, so Nimble cannot dodge it. Veiled: the Bleed keeps the barrier from refilling for 4 s. Hero: none beyond Shoulder First.
- **Crit, speed, DoT:** the hit can crit, Bleed and the taken remainder cannot; speed shortens recovery only; the Bleed with most damage left stays.
- **Control:** never walks first in click-to-move. In both schemes it leaves the hero past the target, so against a lone boss aim along its flank or keep it for the return.
- **Reads as:** a long straight streak with a half-moon at its end.
- **Later: animation / VFX / sound:** low run with the haft trailing, turning cut; silver line and dark ichor spray; tearing rush, one long effort.

#### Reaper's Spin

- **Role:** holds a crowd under the axe for 3 s; the best damage over a full pack and a poor choice on one enemy.
- **Does:** spins for 3 s or until released, hitting a full circle at 2.5 m six times and walking at 60% speed. Each turn that hits adds a stack. *Rank 3:* Leap no longer ends it: if the key is still held on landing, the spin goes on for the time it had left, less the time in the air. The spin can now follow a pack or cross a red marker.
- **Numbers:** first hit at 0.30 s (18 / 36), then every 0.50 s; the last hit is 0.80 s before the end; 3.60 s in all, cooldown 12 s. 6 × 50 → 6 × 75% SP. Budget: (100 × 3.60 ÷ 0.85 + 300) × 0.55 × (1 − 0.15) = 338 against 300 (−11%, for the same reason as Cleave); rider Momentum, six stacks, priced like Cleave's. On one target 3.6 s of basics give 424%, so it only pays from two enemies up.
- **Scaling:** Strength damage. Stamina buys the 3 s in the crowd.
- **Defences:** Armoured takes 55% of each small cut, its weak point. Heavy, so Nimble cannot dodge it. Veiled: the best skill in the class, since hits never stop. Hero: none; long and exposed.
- **Crit, speed, DoT:** crit rolled per turn and enemy; speed shortens the whole spin and keeps six hits; with Bloodrush it only refreshes a Bleed.
- **Control:** movement from the keys in WASD, from the held cursor in click-to-move.
- **Reads as:** a full, moving circle with the hero as its hub.
- **Later: animation / VFX / sound:** pivoting steps, haft at full length, stagger-step out; silver ring with a brighter blade point; beating air that quickens, a boot scraping round on each turn. Leaves and dust circle outward.

#### Bloodrush

- **Role:** the hunt window: Bleed on everything and a chain of kills that brings the kit back.
- **Does:** for 8 s every direct hit, basics included, puts a Bleed on the enemy. Each kill takes 1 s off every other skill cooldown, five kills a cast; never off Bloodrush or the class dodge. *Rank 3:* the first kill also makes the last charge used (Headlong, Shield Rush or Gallowglass Charge) ready at once, once per cast. It tells you to finish something, then go.
- **Numbers:** windup 0.25 s (15 / 30), recovery 0.30 s, cooldown 20 s. Bleed 67 → 100% SP over 4 s, renewed by hits, so up to 200 → 300% SP over 12 s. Budget: (100 × 0.55 ÷ 0.85 + 500) × 0.55 × (1 − 0.35) = 202; rider cooldown cut.
- **Scaling:** Strength raises the Bleed. Stamina nothing.
- **Defences:** Bleed ignores Armoured and Nimble (once a hit has landed) and keeps Veiled barriers from refilling. Hero: sustain only through Red Wages.
- **Crit, speed, DoT:** Bleed cannot crit; faster attacks spread it sooner but do not make it stronger; doubled while the target moves.
- **Control:** standard; needs no aim.
- **Reads as:** a hunched forward lean with a dark, dripping axe edge.
- **Later: animation / VFX / sound:** thumb drawn along the blade, shoulders drop; dark red edge kept off telegraph red, ichor drips on Bleeding enemies; a thumb rasping along the edge, a heartbeat under the fight.

#### Red Harvest (capstone)

- **Role:** the long peak. The only way past five Momentum.
- **Does:** for 12 s Momentum cannot fall and its limit rises to ten. Above five, a stack comes only from a kill or from every second basic attack that hits an elite or boss. Each of those kills or basics also adds 1 s, up to 20 s in all, so it lasts while the killing does. Each extra stack gives the usual +4% damage and +3% speed, and +3% cooldown recovery. At the end the hero drops to five. Works with either weapon.
- **Numbers:** windup 0.30 s (18 / 36), recovery 0.30 s, cooldown 60 s. Up to +20% bonus damage, +15% speed and +15% cooldown recovery over a full normal Momentum. No damage of its own, so no damage budget. Goes over Momentum's limit of five on purpose, inside the README's caps for a tree.
- **Scaling:** Strength adds to the same sum of bonuses. Stamina nothing.
- **Defences:** adds nothing against any one type; more speed means steadier hits on Veiled. Hero: none, so plan the defence first.
- **Crit, speed, DoT:** no crit; its speed speeds up every skill and basic; the damage also raises Bleeds applied during it.
- **Control:** standard; needs no aim.
- **Reads as:** the axe held high for a beat, then a trail that grows longer with each kill.
- **Later: animation / VFX / sound:** Sparth or hand axe raised overhead; longer silver trails per stack, ember at the chest brighter; a drum-like pulse that rises with stacks, a rough bellow without words.

### Warcry

All shouts are wordless efforts carried by a blow of the weapon. With the Sparth the haft or head does it; with hand axe + targe the axe on the targe does it. Moving or hitting never interrupts the hero's shout; Stun and Freeze do.

#### Battle Shout

- **Role:** starts the damage window, and is Warcry's own answer to a pack.
- **Does:** the butt of the Sparth is driven into the ground, or the axe beaten once on the targe. Enemies within 4 m are hit and the hero gets bonus damage for 8 s. *Rank 3:* each enemy hit adds 0.5 s, 2 s at most; a boss counts as four. Shout inside the crowd, not on the way to it.
- **Numbers:** windup 0.35 s (21 / 42), recovery 0.30 s, cooldown 20 s. +15 → 23% bonus damage; 190 → 285% SP. Budget: (100 × 0.65 ÷ 0.85 + 500) × 0.55 × (1 − 0.35) = 206 (−8%); rider the damage buff, priced as major. **Changed from the Skills tab, which gives no damage:** the buff alone returns about 190% SP on one target for a 20 s cooldown, too little for a bar slot.
- **Scaling:** Strength raises the blow and adds to the buff. Stamina nothing.
- **Defences:** Armoured takes 27% with the Sparth, 20% with the hand axe. A heavy ground area, so Nimble cannot dodge it. Veiled: opens every barrier around. Hero: none.
- **Crit, speed, DoT:** the blow can crit; speed shortens the cast; the buff raises Bleeds applied while it lasts.
- **Control:** standard; centred on the hero.
- **Reads as:** one downward stamp and one round ring at 4 m.
- **Later: animation / VFX / sound:** haft stamp, targe beat; silver ring and dust, ember glow up for 0.3 s; deep knock on stone or wood with a chest bellow. Pebbles jump, puddles ripple.

#### Gallowglass Charge

- **Role:** the longest reach to one chosen enemy, and the run-up to a shout.
- **Does:** charges up to 8 m at 30 m/s, stops at the target's edge and hits only that enemy, staggering it for 1 s. Works with both weapons. With no enemy in the pick it runs its full distance and hits nothing. *Rank 3:* a shout pressed within 3 s of arrival has no windup, once per charge. Charge and shout become one move.
- **Numbers:** travel 0.267 s (16 / 32), recovery 0.40 s, cooldown 9 s. 90 → 135% SP. Budget: (100 × 0.67 ÷ 0.85 + 225) × 1.0 × (1 − 0.70) = 91; riders gap-closer 35, Stagger 35.
- **Scaling:** Strength damage. Stamina nothing.
- **Defences:** Armoured takes 42% (34% with the hand axe). Heavy, so Nimble cannot dodge the hit or the Stagger. Veiled: arrives, does not break it. Hero: none beyond Shoulder First.
- **Crit, speed, DoT:** can crit; speed shortens recovery only; no DoT.
- **Control:** never walks first in click-to-move. Hovering picks the enemy to reach behind a front line, but the hero still cannot pass through others: the first body in the way is hit instead.
- **Reads as:** an upright, shoulder-led run that ends in one dead stop.
- **Later: animation / VFX / sound:** three driving steps, haft or axe-head shove; short silver wake, dust at the stop; mail clash and one bark of effort.

#### Keening

- **Role:** takes the weight out of a whole pack's attacks, and buys two seconds.
- **Does:** the flat of the Sparth's blade is struck with the gauntlet, or the axe edge drawn down the targe's rim. Enemies within 6 m deal less damage for 6 s. For the first 2 s, normal enemies within 3 m cower on the spot and those from 3 to 6 m flee; both drop any attack they had begun. Elites and bosses do neither but do take the damage cut. Cast it inside the pack to hold it, at its edge to scatter it. *Rank 3:* your first hit on each cowering enemy Staggers it (1 s, from that hit). A hit late in the 2 s stretches the hold to almost 3 s; an early one adds nothing, so choose the order.
- **Numbers:** windup 0.35 s (21 / 42), recovery 0.35 s, cooldown 18 s. 20 → 28% less damage dealt, up a third of the time or a little more. No damage, so no damage budget. The cut at rank 5 is above 25% under the short cooldown skill exception.
- **Scaling:** Strength and Stamina both make each weakened hit matter less. No stat raises the cut.
- **Defences:** needs no hit roll, so Armoured, Nimble and Veiled are all affected; a Veiled enemy's barrier can refill while it flees, so step within 3 m first. Its Stagger follows README's 1.5 s of immunity. Hero: smaller hits also make Armor work better, since K follows the hit.
- **Crit, speed, DoT:** no crit; speed shortens the cast; fleeing enemies are moving, so Bleed on them doubles; cowering ones are not.
- **Control:** standard; centred on the hero.
- **Reads as:** a raised, ringing blade, the near bodies folded down and the far ones turned away.
- **Later: animation / VFX / sound:** blade held upright and struck; thin pale silver rings on the air, not on the floor; a long metal wail over a low, wordless lament. Birds lift, flames lean away.

#### Defiant Roar

- **Role:** the class's only cleanse and its only heal that needs no enemy.
- **Does:** clears Chill, Shock and Blind, heals, and for 4 s those three cannot be put back on. Does not clear Chaos or Bleed, which stay the Warrior's problem. *Rank 3:* it can be pressed while Stunned or Frozen, ends either at once and has no windup when it does. Keep it for the Freeze, or spend it on the heal.
- **Numbers:** windup 0.15 s (9 / 18), recovery 0.35 s, cooldown 25 s. Heals 10 → 15% of life. No damage, so no damage budget.
- **Scaling:** Stamina: the heal is a share of life. Strength nothing direct.
- **Defences:** none against enemies. Hero: refills life, not Armor; does the most against Frost and Lightning, where Armor does nothing.
- **Crit, speed, DoT:** no crit; speed shortens the cast; heals through damage over time but does not remove it.
- **Control:** standard; needs no aim.
- **Reads as:** arms and weapon thrown wide, head back, chest ember flaring.
- **Later: animation / VFX / sound:** open-armed roar, a short break-free version; ember flare at the chest, ice or sparks shaken off; full-throated bellow, mail rattle.

#### Song of the Fallen Legion (capstone)

- **Role:** makes ten seconds of steady hitting count twice. It pays for staying on the enemy.
- **Does:** for 10 s, once in each second, the first weapon hit you land is answered 0.4 s later: a pale rank of gallowglass rises at the target, makes one axe cut together, 5 m wide and 2 m deep, and fades. The rank faces the way you faced. If you hit nothing in a second, no rank comes. Any other shout made during the song also calls a rank at once, in front of you; the shout's own blow is not answered as well. A rank is one cut, not a companion: it does not move, choose targets, block the way or get hit.
- **Numbers:** windup 0.60 s (36 / 72), recovery 0.40 s, cooldown 90 s. The answer comes 0.40 s after the hit (24 / 48). 10 × 120% = 1200% SP on one target if every second has a hit; an extra rank from a shout is another 120% and is not in the table. Budget: (100 × 1.00 ÷ 0.85 + 500 + 1050) × 0.75 = 1251 (−4%).
- **Scaling:** Strength: a cut uses the hero's SP and general bonuses at the moment it lands, Battle Shout and Momentum included, but not Blood Up or Called Stroke. Stamina nothing.
- **Defences:** Armoured takes 36% of a cut. Medium, so Nimble can dodge it. Veiled: a cut each second on top of your own hits keeps any barrier down. Hero: none.
- **Crit, speed, DoT:** each cut rolls crit per enemy with the hero's chance; speed adds no ranks but makes a second without a hit rarer; no Bleed, no Momentum and no cooldown return from a cut.
- **Control:** standard; needs no aim.
- **Reads as:** a wide pale line of axes, shoulder to shoulder, falling once behind each of your blows.
- **Later: animation / VFX / sound:** weapon planted, head bowed; five see-through pale silver figures with no ember and no green that rise to the waist, cut and go like ash; one wordless low voice of many throats per cut, muffled mail. Mist gathers where they rose.

## Passives

Values are for ranks 1 / 2 / 3. "Cross" marks a passive that strengthens another tree.

| Id | Tree | Tier | Effect | Why take it |
| --- | --- | --- | --- | --- |
| `shoulder_first` **cross: Ravager, Warcry** | Bulwark | 1 | 6 / 10 / 14% less damage taken for 3 s after Leap or any charge lands | Three points protect a Sparth hero on arrival. The price is using Leap to go in, not saving it to get out |
| `answering_edge` | Bulwark | 2 | +10 / 20 / 30% bonus damage for 3 s after a block | Says when to swing: Bash or Rush for the sure block, take the hit, then strike. Worth little to someone who avoids every hit |
| `paid_in_iron` | Bulwark | 3 | A blocked hit heals 0.3 / 0.4 / 0.5% of life, three a second at most | Sustain in a crowd. At rank 3 about 0.8% a second in front of five enemies, 0.15% against one slow boss. Halved on 29 Dec 2026 (PROPOSED): it pays most to a hero who stands in the middle of a pack, which is what harder packs must punish |
| `rooted_oak` | Bulwark | 3 | With either weapon, taking or blocking a hit refreshes Momentum / and adds 1 stack / and adds 2 stacks, at most once a second. Damage over time does not count | Keeps Momentum through a 2 s guard or a long windup, and brings it back quickly for Blood Up. Useless to someone who is never hit |
| `weight_of_the_targe` | Bulwark | 4 | Shield Rush, Bash, Hold the Line and The Last Gate deal 0.25 / 0.5 / 0.75% bonus damage per 1% your Armor removes from one reference hit of your level, 10 / 20 / 30% at most | Makes an Armor roll a damage roll for shield skills, and pulls gear away from crit and speed. Full at 40%, which an average hero has at level 60 (4.2 reference hits of Armor). The targe itself gives none (M, 26 Dec 2026) |
| `blood_up` **cross: Bulwark, Warcry** | Ravager | 1 | When a hit brings Momentum to five, or lands while it is there, the next damaging skill you press within 3 s has +12 / 24 / 36% bonus damage, all its hits and its own Bleed included. Once every 8 s. Capstones do not use it | Asks which skill gets it: hold the big one for the fifth stack, or let a quick charge waste it. Works with either weapon |
| `open_veins` | Ravager | 2 | +4 / 7 / 10 points of crit chance against Bleeding enemies | Only for bars with Headlong or Bloodrush; makes the Bleed worth setting up before the big blow |
| `red_wages` | Ravager | 3 | An attack that hits a Bleeding enemy heals 0.4 / 0.6 / 0.8% of life, once per attack or spin turn | The Sparth's sustain, since it cannot block. Stops the moment you stop swinging |
| `the_heavy_road` | Ravager | 3 | Each of the first five Momentum stacks gives 1 / 2 / 3% less speed and 1.5 / 3 / 4.5% extra bonus damage. At rank 3 Momentum's normal speed is gone | A real trade: bigger blows get through Armor better, but fewer basics mean slower cooldowns. Good with Cleave and Spin, poor with the hand axe |
| `no_quarter` | Ravager | 4 | A damage multiplier of 8 / 14 / 20% against enemies below 35% life | Decides who to hit: finish the weak one for Bloodrush, or save skills for a boss's last third. The tree's one multiplier |
| `called_stroke` **cross: Bulwark, Ravager** | Warcry | 1 | The next damaging skill that is not a shout, within 4 s of one, has +15 / 25 / 35% bonus damage, all its hits included | Turns any shout into the set-up for one chosen skill. Reaper's Spin or a full Hold the Line gain most, a quick charge wastes it |
| `deep_lungs` | Warcry | 2 | A shout's own cooldown drops 0.2 / 0.35 / 0.5 s per enemy within 6 m, five at most; a boss counts as five | Up to 2.5 s off, so 14% of Keening. Pays for shouting in the thick of it |
| `breath_between_blows` | Warcry | 3 | After a shout, regain 0.4 / 0.7 / 1.0% of life a second for 4 s; a new shout restarts it | Spread shouts for healing, or stack them for Two Voices. The two passives pull apart on purpose |
| `fear_feeds` **cross: Bulwark, Ravager** | Warcry | 3 | Enemies that are Staggered or under Keening take 4 / 8 / 12% bonus damage from the hero, added to Shock and Wither | Makes Shield Bash, both staggering charges and heavy blows open a target. Little use without a Stagger or Keening |
| `two_voices` | Warcry | 4 | A damage multiplier of 8 / 14 / 20% while the effects of two different shouts run | Burst against coverage: overlap shouts for damage or take turns for steady cover. The tree's one multiplier |

For Two Voices, a shout's effect is Battle Shout's 8 s (10 s at most from rank 3), Keening's 6 s, Defiant Roar's 4 s and the Song's 10 s.

## What works together

All values are % SP on one enemy, at the ranks named, before gear, crit and Momentum. For comparison, a normal on-level mob's life is worth 444% SP with the Sparth at level 1, 897% at level 30 and 1,129% at level 60, with average gear already counted; with the hand axe 469, 947 and 1,191% ([table](balance.md)).

1. **Bleed, then cash in (Ravager).** Bloodrush rank 5, then a Cleave rank 5: 218% and a 100% Bleed over 4 s. One second later 25% has ticked and 75% is left. Headlong rank 3 deals its 69% hit, takes the 75% at once and starts a new 100% Bleed (Bloodrush's is stronger than its own 50%). The rush is worth 144% on contact instead of 69%, on everyone in the path. If one dies, the next charge is ready.
2. **Pull, guard, answer (Bulwark).** Iron Oath drags the pack to 1.5 m, then Hold the Line rank 5. A hit blocked in the first 0.3 s counts as three: 165 + 3 × 105 = 480%. Weight of the Targe at 30% and Answering Edge at 30%, lit by that same block, make it 480 × 1.60 = 768%, 84% of an on-level mob's life at level 30, on everyone in the 120° front. Mistimed, with one block, it is 270 × 1.60 = 432%, a little under half.
3. **Charge, shout, spin (Warcry into Ravager).** Gallowglass Charge rank 3 removes Battle Shout's 0.35 s windup. Battle Shout rank 5 hits for 285% and gives 23%, Called Stroke another 35%. Reaper's Spin rank 5 then deals 450 × 1.58 = 711% to each enemy instead of 450%, if all six turns hit.
4. **Two voices over an opening (Warcry with any weapon).** Battle Shout (+23%) and Keening (Fear Feeds +12% taken, Two Voices' 20% multiplier) come to 1.23 × 1.12 × 1.20 = 1.65. Seven Sparth basics in those 6 s give 1,157% instead of 700%. The second shout costs 0.70 s, or 82% of basics, and leaves nothing for the next 15 s: that is the choice against Breath Between Blows.
5. **The fifth stack (Blood Up).** At three Momentum, a Cleave adds two and lights Blood Up. Reaper's Spin rank 5 inside the next 3 s deals 450 × 1.36 = 612% to each enemy, 162% more. Spent on a Headlong rank 5 it adds 51% (143 × 0.36). A Battle Shout uses it up too, so shout first.

## Builds

| Build | Leads with | Plays like | Boss | Pack |
| --- | --- | --- | --- | --- |
| **Gatekeeper**, hand axe + targe | Bulwark | Rush in, let the sure block take the first hit, strike back, guard, shove, Bash the next windup | Hold the Line on each heavy hit; The Last Gate with Hold inside it | Iron Oath in place of a single-target skill; guard facing the most enemies |
| **Reaper**, Sparth | Ravager | Bloodrush, Cleave, Headlong through, turn and repeat | Cleave and basics, Headlong only to cash in a Bleed; Red Harvest for the last third | Reaper's Spin in place of Battle Shout; finish the weak one first |
| **Muster**, Sparth | Warcry | Charge, shout, one big skill, basics until the next shout | Battle Shout and Keening overlapped inside the Song, each calling a rank; never stop hitting | Shout in the middle, cower the near ones, Cleave |
| **Shield and Drum**, hand axe + targe | Bulwark and Warcry, half each | Shout, then Hold the Line as the Called Stroke | Bash staggers feed Fear Feeds | Keening and guard take turns, so something is always up |

- Talents learned but not on the bar are swaps made between fights. By level 60 a hero has more points than a five-slot bar can show.
- At level 100 the third tree holds 27 points. A Sparth build spends them on a targe set to change into, since only Shoulder First and Rooted Oak work without the targe.
- Muster shows Warcry with the Sparth and Shield and Drum shows it with the targe; neither weapon is needed for the tree.

## Open points

1. **Battle Shout deals damage.** The Skills tab says none. Without it Warcry has one attack of its own before the capstone. M approved the change on 26 Dec 2026; the numbers wait for playtests.
2. **Shield Rush hits for only 40% SP.** The budget charges a gap-closer, a Stagger and a knockback with the sure block. It may feel weak on arrival; leaving out that last 15% would allow 75%.
3. **Red Harvest goes past five Momentum.** The README says five at most. The alternative, a Momentum that only stops decaying, does nothing for a player who already keeps it up, bosses above all.
4. **Defiant Roar while Stunned or Frozen** is an exception to spec 0003, where those two take all control away.
5. **Headlong on a lone boss** lands out of reach, up to 8 m away. Spec 0004 owns the full distance and this file keeps it. PROPOSED for spec 0004: the rush ends 2 m past the last enemy in its path, 4 m at least and 8 m at most.
6. **Blocks.** A targe hero blocks 24 to 36% of frontal hits by chance (22 to 40 points, #149), 27% at level 60. The uptimes below follow from that and the sure blocks, but the boss's pace, one frontal hit every 2.5 s, is a guess: #149 gives none. The sure block is worth about half a hit per cast (70% off, less the 27% that would have been blocked anyway): with two such skills on the bar, about 6% less damage in a pack and 15 to 20% on a boss. It is not charged to Bash. If it were, Bash would fall to 146% and Bulwark to 85% of the strongest tree at level 60, right on the target.
7. **Bulwark offers a Sparth hero two passives,** Shoulder First and Rooted Oak. The second needs ten points in the tree first, seven of them in talents that do nothing without a targe.
8. **The core skill on a boss.** It now grows 1.3 times instead of 1.5, which puts Battle Shout level with it on a boss and well ahead on a pack. It is still the best single boss button: putting it back on a level 60 bar adds 17 to 21% there.
9. **Trail colour.** The README says Physical is pale silver; the art direction still says flame gold for the hero's attacks. This file follows the README.
10. **Blood Up is weak on average.** One skill every 8 s is 12 to 14% of all damage, so rank 3 adds 2 to 3%, or up to 4% if saved for the biggest skill; the old flat bonus added about 6%. For the cap the README now counts such a bonus by the share of damage it touches, which puts Ravager at 47.5% (36 × 0.14 + 22.5 + 20) of the 60 allowed. Counted in full it would be 78.5%, and rank 3 could be 17% at most.

### Changed from the Skills tab

Approved by M on 26 Dec 2026. The numbers stay PROPOSED until playtested, and each change can still be put back alone.

| Talent | Skills tab | Here |
| --- | --- | --- |
| Sundering Strike | 2 m shockwave | A second circle behind it from level 20 |
| Shield Bash | Staggers for 1.5 s | Same, plus damage, the sure block and a 2 s refund at rank 3 |
| Hold the Line | No damage: block and reflect 30% | Ends in a shove that grows with blocked hits |
| Iron Oath | 30% less damage taken | 20% at rank 1, 30% at rank 5; plus the sure block |
| Shield Rush | 10 s cooldown | 6 s (spec 0004), plus the sure block |
| Headlong | 10 s cooldown | 7 s (spec 0004) |
| Red Harvest | Momentum stops decaying while you keep killing | It also climbs to ten |
| Battle Shout | No damage, +15% damage | Also hits everything within 4 m |
| Keening | Warcry's signature skill; every enemy within 6 m flees for 2 s | Tier 2; enemies within 3 m cower, the rest flee |
| Defiant Roar | Clears and heals, not the signature skill | Tier 4, after swapping places with Keening |
| Gallowglass Charge | 12 s cooldown | 9 s (spec 0004) |
| Song of the Fallen Legion | Three spectral gallowglass fight beside you for 10 s | A rank rises for one cut when you hit. Three followers were too close to a skill in Diablo III |

Not in the tab, but changed since the last draft: Blood Up was a flat +5 / 10 / 15% at five Momentum, Rooted Oak needed a blocked hit and the targe, and Iron Oath made enemies attack the hero first (there are no allies to protect).

## Sim tables

Block-dependent rows assume two blocks per Hold the Line and six per Last Gate; against a pack the simulation gives Hold the Line all three. Movement doubling of Bleed is not in the table. The Song's row assumes a hit in each of its ten seconds. Sundering Strike's two targets leave out the second circle, worth about half a target more from rank 3; the simulation adds it.

**Where the block uptimes come from.** The level 60 Gatekeeper's rotation, run against one boss hit every 2.5 s or five chasers attacking every 1.6 s, with 27% Block chance, Hold the Line about every 8 s and a sure block with each Bash and Rush. That gives 0.27 blocks a second on a boss and 1.7 in a pack. Answering Edge then covers 67% and 95% of the damage; the table says 60 and 90% because a player leaps some hits. Hold the Line is up 2 s in 8. A sure block's row is the share of all hits it blocks. Rooted Oak's is the share of time a hit taken or blocked keeps Momentum up: 2 s in 2.5 on a boss. Blood Up's and Called Stroke's are the share of damage they touch, the mean of the level 60 builds.

<!-- sim:actives -->
| id | tree | tier | tag | element | weight | cd | windup | recovery | dmg_r1 | dmg_r5 | dot_r1 | dot_r5 | dot_s | targets | area | riders |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| sundering_strike | core | 0 | melee | physical | heavy | 5 | 0.43 | 0.73 | 256 | 333 | 0 | 0 | 0 | 2 | 1.0 | 0 |
| shield_rush | bulwark | 1 | melee_shield | physical | medium | 6 | 0.25 | 0.35 | 40 | 60 | 0 | 0 | 0 | 3 | 1.0 | 0.85 |
| shield_bash | bulwark | 1 | melee_shield | physical | medium | 6 | 0.22 | 0.40 | 172 | 258 | 0 | 0 | 0 | 1 | 1.0 | 0.35 |
| hold_the_line | bulwark | 2 | shield | physical | heavy | 10 | 0.10 | 2.40 | 250 | 375 | 0 | 0 | 0 | 3 | 0.75 | 0.50 |
| iron_oath | bulwark | 4 | stance_shield | none | none | 20 | 0.30 | 0.35 | 0 | 0 | 0 | 0 | 0 | 5 | 0.55 | 0 |
| the_last_gate | bulwark | 5 | shield | physical | heavy | 90 | 0.10 | 0.30 | 500 | 500 | 0 | 0 | 0 | 5 | 0.55 | 0.35 |
| cleave | ravager | 1 | melee_twohand | physical | heavy | 6 | 0.40 | 0.55 | 145 | 218 | 0 | 0 | 0 | 4 | 0.75 | 0.15 |
| headlong | ravager | 1 | melee_twohand | physical | heavy | 7 | 0.266 | 0.45 | 55 | 83 | 40 | 60 | 4 | 4 | 0.75 | 0.50 |
| reapers_spin | ravager | 2 | melee_twohand | physical | heavy | 12 | 0.30 | 3.30 | 300 | 450 | 0 | 0 | 0 | 5 | 0.55 | 0.15 |
| bloodrush | ravager | 4 | self | physical | none | 20 | 0.25 | 0.30 | 0 | 0 | 200 | 300 | 12 | 5 | 0.55 | 0.35 |
| red_harvest | ravager | 5 | self | none | none | 60 | 0.30 | 0.30 | 0 | 0 | 0 | 0 | 0 | 0 | 1.0 | 0 |
| battle_shout | warcry | 1 | shout | physical | heavy | 20 | 0.35 | 0.30 | 190 | 285 | 0 | 0 | 0 | 5 | 0.55 | 0.35 |
| gallowglass_charge | warcry | 1 | melee | physical | heavy | 9 | 0.266 | 0.40 | 90 | 135 | 0 | 0 | 0 | 1 | 1.0 | 0.70 |
| defiant_roar | warcry | 4 | shout | none | none | 25 | 0.15 | 0.35 | 0 | 0 | 0 | 0 | 0 | 0 | 1.0 | 0 |
| keening | warcry | 2 | shout | none | none | 18 | 0.35 | 0.35 | 0 | 0 | 0 | 0 | 0 | 5 | 0.55 | 0 |
| song_of_the_fallen_legion | warcry | 5 | shout | physical | medium | 90 | 0.60 | 0.40 | 1200 | 1200 | 0 | 0 | 0 | 3 | 0.75 | 0 |

<!-- sim:effects -->
| id | tree | tier | kind | stat | r1 | rmax | condition | up_boss | up_pack |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| shoulder_first | bulwark | 1 | passive | dr | 6 | 14 | 3 s after Leap or a charge lands | 0.40 | 0.50 |
| answering_edge | bulwark | 2 | passive | inc_damage | 10 | 30 | 3 s after a block | 0.60 | 0.90 |
| paid_in_iron | bulwark | 3 | passive | heal | 0.3 | 0.5 | per blocked hit, 3 a second at most | 0.27 | 1 |
| rooted_oak | bulwark | 3 | passive | utility | 1 | 3 | a hit taken or blocked refreshes Momentum, then adds stacks, once a second at most; either weapon | 0.80 | 1 |
| weight_of_the_targe | bulwark | 4 | passive | inc_skill:shield_rush | 10 | 30 | at 40% Armor reduction | 1 | 1 |
| weight_of_the_targe | bulwark | 4 | passive | inc_skill:shield_bash | 10 | 30 | at 40% Armor reduction | 1 | 1 |
| weight_of_the_targe | bulwark | 4 | passive | inc_skill:hold_the_line | 10 | 30 | at 40% Armor reduction | 1 | 1 |
| weight_of_the_targe | bulwark | 4 | passive | inc_skill:the_last_gate | 10 | 30 | at 40% Armor reduction | 1 | 1 |
| hold_the_line | bulwark | 2 | buff | block | 100 | 100 | front 120°, 2 s | 0.25 | 0.25 |
| shield_rush | bulwark | 1 | buff | block | 100 | 100 | sure block: next frontal hit within 2 s, one a cast | 0.40 | 0.06 |
| shield_bash | bulwark | 1 | buff | block | 100 | 100 | sure block: next frontal hit within 2 s, one a cast | 0.40 | 0.06 |
| iron_oath | bulwark | 4 | buff | block | 100 | 100 | sure block: next frontal hit within 2 s, one a cast | 0.14 | 0.02 |
| iron_oath | bulwark | 4 | buff | dr | 20 | 30 | 8 s | 0.40 | 0.40 |
| the_last_gate | bulwark | 5 | capstone | utility | 1 | 1 | cannot fall below 1 life, 6 s | 0.07 | 0.07 |
| blood_up | ravager | 1 | passive | inc_damage | 12 | 36 | one skill within 3 s of a hit at 5 Momentum, once every 8 s; uptime is the share of damage it touches | 0.14 | 0.12 |
| open_veins | ravager | 2 | passive | crit_chance | 4 | 10 | against Bleeding targets | 0.70 | 0.60 |
| red_wages | ravager | 3 | passive | heal | 0.4 | 0.8 | per attack that hits a Bleeding target | 0.70 | 0.60 |
| the_heavy_road | ravager | 3 | passive | inc_damage | 7.5 | 22.5 | at 5 Momentum | 0.80 | 0.85 |
| the_heavy_road | ravager | 3 | passive | speed | -5 | -15 | at 5 Momentum | 0.80 | 0.85 |
| no_quarter | ravager | 4 | passive | more_damage | 8 | 20 | target below 35% life | 0.35 | 0.35 |
| headlong | ravager | 1 | buff | utility | 20 | 20 | target Armor cut, 6 s | 0.60 | 0.60 |
| bloodrush | ravager | 4 | buff | utility | 1 | 1 | s off other cooldowns per kill, 5 kills a cast | 0 | 0.5 |
| red_harvest | ravager | 5 | capstone | inc_damage | 20 | 20 | 10 Momentum, up to 20 s less the climb | 0.45 | 0.45 |
| red_harvest | ravager | 5 | capstone | speed | 15 | 15 | 10 Momentum, up to 20 s less the climb | 0.45 | 0.45 |
| red_harvest | ravager | 5 | capstone | cdr | 15 | 15 | 10 Momentum, up to 20 s less the climb | 0.45 | 0.45 |
| called_stroke | warcry | 1 | passive | inc_damage | 15 | 35 | the next damaging skill that is not a shout, within 4 s of one; uptime is the share of damage it touches | 0.15 | 0.17 |
| deep_lungs | warcry | 2 | passive | utility | 0.2 | 0.5 | s off that shout's cooldown per enemy within 6 m, 5 at most, a boss counts 5 | 1 | 1 |
| breath_between_blows | warcry | 3 | passive | regen | 0.4 | 1.0 | % life a second for 4 s after a shout | 0.45 | 0.45 |
| fear_feeds | warcry | 3 | passive | taken | 4 | 12 | target Staggered or under Keening | 0.40 | 0.45 |
| two_voices | warcry | 4 | passive | more_damage | 8 | 20 | two different shouts running | 0.35 | 0.35 |
| battle_shout | warcry | 1 | buff | inc_damage | 15 | 23 | 8 s | 0.7 | 0.7 |
| defiant_roar | warcry | 4 | buff | heal | 10 | 15 | per cast | 1 | 1 |
| keening | warcry | 2 | buff | dr | 20 | 28 | enemies within 6 m, 6 s | 0.45 | 0.45 |

<!-- sim:builds -->
| build | setup | level | bar | points |
| --- | --- | --- | --- | --- |
| Gatekeeper | axe_targe | 10 | sundering_strike, shield_rush, shield_bash, hold_the_line | shield_rush:1, shield_bash:3, shoulder_first:1, hold_the_line:3, answering_edge:1 |
| Gatekeeper | axe_targe | 30 | sundering_strike, shield_rush, shield_bash, hold_the_line, the_last_gate | shield_rush:3, shield_bash:5, shoulder_first:1, hold_the_line:5, answering_edge:3, paid_in_iron:3, rooted_oak:3, weight_of_the_targe:3, blood_up:2, the_last_gate:1 |
| Gatekeeper | axe_targe | 60 | shield_rush, shield_bash, hold_the_line, battle_shout, the_last_gate | shield_rush:5, shield_bash:5, shoulder_first:3, hold_the_line:5, answering_edge:3, paid_in_iron:3, rooted_oak:3, weight_of_the_targe:3, iron_oath:5, the_last_gate:1, battle_shout:5, called_stroke:3, deep_lungs:3, fear_feeds:3, breath_between_blows:3, defiant_roar:3, blood_up:3 |
| Gatekeeper | axe_targe | 100 | shield_bash, hold_the_line, bloodrush, battle_shout, the_last_gate | shield_rush:5, shield_bash:5, shoulder_first:3, hold_the_line:5, answering_edge:3, paid_in_iron:3, rooted_oak:3, weight_of_the_targe:3, iron_oath:5, the_last_gate:1, battle_shout:5, gallowglass_charge:5, called_stroke:3, deep_lungs:3, defiant_roar:5, fear_feeds:3, breath_between_blows:3, keening:5, two_voices:3, song_of_the_fallen_legion:1, cleave:5, headlong:1, blood_up:3, open_veins:3, red_wages:3, the_heavy_road:3, bloodrush:5, no_quarter:3, red_harvest:1 |
| Reaper | sparth | 10 | sundering_strike, cleave, headlong, reapers_spin | cleave:3, headlong:1, blood_up:1, reapers_spin:3, open_veins:1 |
| Reaper | sparth | 30 | sundering_strike, cleave, headlong, bloodrush, red_harvest | cleave:5, headlong:3, blood_up:3, open_veins:3, red_wages:3, bloodrush:5, no_quarter:3, shoulder_first:3, red_harvest:1 |
| Reaper | sparth | 60 | cleave, headlong, bloodrush, battle_shout, red_harvest | cleave:5, headlong:5, blood_up:3, reapers_spin:5, open_veins:3, red_wages:3, the_heavy_road:3, bloodrush:5, no_quarter:3, red_harvest:1, shoulder_first:3, battle_shout:5, gallowglass_charge:3, called_stroke:3, deep_lungs:3, fear_feeds:3, breath_between_blows:3 |
| Reaper | sparth | 100 | cleave, headlong, bloodrush, battle_shout, red_harvest | cleave:5, headlong:5, blood_up:3, reapers_spin:5, open_veins:3, red_wages:3, the_heavy_road:3, bloodrush:5, no_quarter:3, red_harvest:1, battle_shout:5, gallowglass_charge:5, called_stroke:3, deep_lungs:3, defiant_roar:5, fear_feeds:3, breath_between_blows:3, keening:5, two_voices:3, song_of_the_fallen_legion:1, shield_rush:5, shield_bash:5, shoulder_first:3, hold_the_line:5, answering_edge:3, paid_in_iron:3, rooted_oak:3 |
| Muster | sparth | 10 | sundering_strike, battle_shout, gallowglass_charge, keening | battle_shout:3, gallowglass_charge:1, called_stroke:1, keening:3, deep_lungs:1 |
| Muster | sparth | 30 | sundering_strike, gallowglass_charge, battle_shout, keening, song_of_the_fallen_legion | battle_shout:5, gallowglass_charge:3, called_stroke:3, deep_lungs:3, fear_feeds:3, keening:5, two_voices:3, blood_up:3, song_of_the_fallen_legion:1 |
| Muster | sparth | 60 | cleave, gallowglass_charge, battle_shout, keening, song_of_the_fallen_legion | battle_shout:5, gallowglass_charge:5, called_stroke:3, deep_lungs:3, defiant_roar:5, fear_feeds:3, breath_between_blows:3, keening:5, two_voices:3, song_of_the_fallen_legion:1, cleave:5, headlong:1, blood_up:3, reapers_spin:5, the_heavy_road:3, no_quarter:3, shoulder_first:3 |
| Muster | sparth | 100 | cleave, bloodrush, battle_shout, keening, song_of_the_fallen_legion | battle_shout:5, gallowglass_charge:5, called_stroke:3, deep_lungs:3, defiant_roar:5, fear_feeds:3, breath_between_blows:3, keening:5, two_voices:3, song_of_the_fallen_legion:1, cleave:5, headlong:5, blood_up:3, reapers_spin:5, open_veins:3, red_wages:3, the_heavy_road:3, bloodrush:5, no_quarter:3, red_harvest:1, shield_rush:5, shield_bash:5, shoulder_first:3, hold_the_line:5, answering_edge:3, paid_in_iron:3, rooted_oak:3 |
| Shield and Drum | axe_targe | 60 | shield_bash, hold_the_line, battle_shout, keening, song_of_the_fallen_legion | shield_rush:3, shield_bash:5, shoulder_first:3, hold_the_line:5, answering_edge:3, paid_in_iron:3, rooted_oak:3, weight_of_the_targe:3, battle_shout:5, gallowglass_charge:5, called_stroke:3, deep_lungs:3, fear_feeds:3, breath_between_blows:3, keening:5, two_voices:3, song_of_the_fallen_legion:1 |

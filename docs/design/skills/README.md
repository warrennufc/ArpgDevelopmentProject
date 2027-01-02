# Skill trees: shared standard

Owner: Design (rules, numbers), Gameplay (tree logic, skills), Animation, Art and Audio (later presentation) · Status: **PROPOSED**. Only what is listed under "What M has decided" or marked "M" is decided. Every timing and cooldown is PLACEHOLDER until the tempo pass (#67)

| File | What it holds |
| --- | --- |
| [warrior.md](warrior.md) | Bulwark, Ravager, Warcry |
| [ranger.md](ranger.md) | Hunter, Rogue, Saboteur |
| [mage.md](mage.md) | Fire, Frost, Storm |
| [balance.md](balance.md) | Cross-class table, skill budget, time to kill, what was changed because of it |

This page is the contract the three class files share: one tree shape, one damage formula, one budget. A class file never redefines anything here.

## What M has decided

- Three classes, three weapon-based trees each. 10 talents per tree: 4 actives (5 ranks), 5 passives (3 ranks), 1 capstone (1 rank). Tier 2, 3 and 4 open at 5, 10 and 15 points in the tree; the capstone needs 20 points and character level 30. 100 levels, 1 point per level gained, 99 in total (decision 0001, PR #23).
- No mana, rage or potions. Cooldowns are the only limit. A landed basic attack takes 0.25 s off every skill cooldown, once per attack, and never off the class dodge.
- Class dodge on Space, 3 s: Leap, Dash, Blink. No talent changes that 3 s.
- The heroes make no breathing sound (M, 2027-01-01). No skill may ask for one: no held, steady, heavy or sharp breath. One grunt of effort on a big blow, and the shouts of Warcry, are voice and stay.
- 0 ms hit-stop. The dodge cancels anything, windup included; a skill cancelled in windup refunds its cooldown.
- Classes are weapon-locked, and a skill must only make sense with its own class's weapon (spec 0004, PR #49).
- WASD with mouse aim and click-to-move are both built to full quality.
- **Five skill slots in both control schemes** (M, 26 Dec 2026).
- **The targe blocks hits and gives no Armor** (M, 26 Dec 2026).
- **The changes from the combat doc's Skills tab stay** (M, 26 Dec 2026). Each class file lists them under its open points. What the skills do is decided; their numbers stay PROPOSED until playtested.
- Difficulty is fixed per zone. The world reacts to skills in looks and sound only.
- Skill animation waits until the weapon holds pass (game direction, PR #95). The presentation lines in the class files are a shopping list for later, not a work order.

## Tree shape

| Tier | Opens at (points in the tree) | Talents |
| --- | --- | --- |
| 1 | 0 | 2 actives, 1 passive |
| 2 | 5 | 1 active, 1 passive |
| 3 | 10 | 2 passives |
| 4 | 15 | 1 active, 1 passive |
| 5 | 20, and level 30 | Capstone |

A full tree is 36 points, so 99 points fill two trees and leave 27 for the third.

- **Core skill.** Learned free at level 1, costs no points, sits outside the trees. PROPOSED: it gains a rank by itself at levels 10, 20, 30 and 40, so it stays useful without a point tax.
- **Skill bar.** Five skill slots in both control schemes (decided by M, 26 Dec 2026). WASD: right click, Q, E, R, C. Click-to-move: right click, Q, W, E, R. The combat doc gave WASD four and click-to-move five, which would make one scheme stronger.
- **Ranks.** Damage grows in a straight line from the rank 1 to the rank 5 value; rank 5 is about 1.5 times rank 1, and 1.3 times for the core skill, whose ranks are free. Rank 3 of every active also adds one small rule change, so a point in the middle is worth taking.
- **Gear ranks.** The +1 and +2 skill level mods (spec 0005) can take an active to rank 7. Ranks 6 and 7 continue the damage line and add nothing else. They never add ranks to a talent with no points in it, a passive or a capstone.
- Every tree has at least one passive that strengthens another tree of the same class.

## What every spent skill point also gives

PROPOSED. Each skill point spent, in any tree, also gives **+0.5 main attribute, +0.33 Stamina and +0.5% to the class's own defence** (Armor, Dodge rating or Mana Barrier, worked out on the gear's rating). It is a rule of the tree itself, so no passive has to be a plain stat. A point given back takes its share with it; an unspent point gives nothing.

| Hero level (points) | Main attribute | Stamina | Own defence |
| --- | --- | --- | --- |
| 10 (9) | +4.5 | +3 | +4.5% |
| 30 (29) | +14.5 | +9.6 | +14.5% |
| 60 (59) | +29.5 | +19.5 | +29.5% |
| 100 (99) | +49.5 | +32.7 | +49.5% |

This is what #149 asks of the trees by level 60 (about 30, 20 and 30%). **Its `expected_hero` already contains it:** at level 60 it has 89 main attribute, 59 from gear and 30 from the trees. Never add it on top of that row. The simulation does not.

## Stat rules used here

Base rules: the core fundamentals, `docs/design/fundamentals/` in [PR #149](https://github.com/warrennufc/arpgdevelopmentproject/pull/149), also PROPOSED. They win wherever this folder disagrees, apart from the list further down. What the skills lean on:

| Rule | Value in #149 |
| --- | --- |
| Attributes | All start at 10; only points above 10 count. Main attribute +0.5% bonus damage. Strength, Agility, Intellect +0.25% Armor, Dodge rating, Mana Barrier. Stamina +1% life |
| **Bonus** and **multiplier** | All bonuses add together, then multiply the hit once. A multiplier multiplies by itself and is rare. A 20% multiplier means ×1.20 |
| Order of a hit | Weapon roll, skill %, bonuses, multipliers, crit; then Dodge, Block, Armor or resistance, damage taken, Mana Barrier, life, on-hit effects |
| Crit | 5% chance, 150% damage, 75% chance at most. Gear and trees both add points (gear since #323, PROPOSED) |
| Speed | Attack and cast +75% at most, cooldown recovery +40%. Speed shortens windup and recovery together, never travel time |
| Armor, Dodge, Block | 90% × R ÷ (R + K). Armor K = 5 × the hit after Block. Dodge K = 6.5 reference hits at the attacker's level. Block K = 60 points, a blocked hit loses 70%, front 120° |
| Mana Barrier | 100% of life at most. After 4 s without damage it refills over 2 s |
| Damage taken | Shock (+5% a stack, 3 stacks, 3 s), Wither and every "bonus damage taken" on a skill add together, after Armor |
| Damage over time | Fixed when it lands: after multipliers, before crit. Bonus damage over time multiplies it once more. Ticks every 0.5 s, cannot crit, be dodged or blocked. Bleed also skips Armor. One Bleed and one Ignite per target: **the strongest stays, meaning the one with most damage left to deal** |
| Defaults | Bleed 60% and Ignite 80% of the hit over 4 s, Wither 15% a stack over 5 s, 5 separate stacks. Bleed doubles while the target moves. **A skill that states its own % SP uses that instead**; every Bleed and Ignite here does |
| Mobs | Normal mob: 80 × 1.04^(L−1) × (1 + 6.15% a level from 1 to 23, then 1.94% a level to 60) life. Boss: 25 times that |

**What #149 does not have, added here (PROPOSED):**

The effects themselves (Chill, Freeze, Stun, Blind, Stagger, rests, Shatter, Overload) now live in [spec 0009](../specs/0009-status-effects.md) and `data/combat/status_effects.json`, which win over this table. A skill card that names its own number still wins. New there: a damage type needs 20% of the hit to have its effect, one cast fills a Stagger bar once, a rare's bar is 200 (a skill that staggers still fills it), an unused bar drains, and no hold starts within 1 s of another.

| Rule | Value |
| --- | --- |
| **Skill Power (SP)** | Average weapon damage × a setup factor: Sparth 1.00, hand axe + targe 1.55, bow 1.20, skeans 2.40, staff 1.10, wand + focus 1.47. Every skill's damage is a % of SP. The factor keeps a fast light weapon's skills level with a slow heavy one's; at item level 1 the six give 18, 17.1, 15.6, 14.4, 13.2 and 10.3 |
| **Chill** | Slow of 10, 20 or 30%; each further Frost hit goes up a step; 4 s, renewed by any Frost hit |
| **Freeze, Stun, Blind** | Freeze 1.5 s, when a target at 30% Chill takes a skill that says it can Freeze. Stun 0.4 s. Blind: 20% of the enemy's attacks miss, 4 s |
| **Stagger** | A bar of 100 points on a normal mob, 400 on a boss; light hits add 5, medium 12, heavy 25; full = 1 s. "Staggers" on a skill fills a normal mob's bar at once and adds 100 to a boss's |
| Bosses | Freeze, Stun, Stagger and Root last half as long, then 6 s of immunity to that effect. Slows 30% at most (#149) |
| **No permanent lock** | After a Stagger, Root or Stun ends, a normal mob is immune to that same effect for 1.5 s and a rare mob for 4 s. After a Freeze it is 3 s and 4 s (1 s for normal mobs during the capstone Long Winter). Damage and Stagger points still land; bosses follow the row above |
| **Shatter, Overload** | A heavy hit on a frozen target ends the Freeze and deals 200% SP Frost in 2.5 m. Lightning on an ignited target uses up the Ignite and deals 150% SP Fire in 3 m. One burst of a kind can hit an enemy once per 2 s; bursts do not crit or set off other bursts |
| **Momentum** (Warrior) | Each melee attack that hits adds a stack, 5 at most, 2 s to refresh; +4% bonus damage and +3% speed a stack. Red Harvest, a capstone, allows ten for up to 20 s |
| **Steady Aim** (bow) | +10 points of crit per 0.5 s standing still, 30 at most, drains over 1.5 s of movement |
| Less damage taken by the hero | Each skill's cut multiplies on its own at the "damage taken" step, like Leap's 50% |
| Basic attack totals | Sparth 0.85 s, hand axe 0.60, bow 0.65, skeans 0.40, staff 0.70, wand 0.45 |

**Enemies the skills are checked against.** Plain: none of the below. **Armoured:** Armor worth 4 of the hero's basic hits, so 40% off a basic hit. K follows the hit, so the same Armor takes only 21% off a 260% SP blow: heavy skills are the answer. **Resistant** (from act 2): 40% resistance to one element, shown by its colour; the answer is a second element, Shock or Brittle. **Nimble:** 20% Dodge; ground areas, damage over time and heavy hits ignore it. **Veiled:** a barrier of 30% of its life that any damage drains and that refills after 4 s unhit, so steady damage is the answer.

## Where this differs from #149

#149 has taken over four proposals from the simulation of these trees: the `skill` row (1.3 / 1.9 / 2.45 / 2.5 / 2.6 / 2.6), mob life that climbs fast early and slower later (now +6.15% a level to 23, then +1.94% to 60), a boss that takes 85% of every damage type, and an average Mage with half the spell damage spec 0005 had then. Still open:

| Topic | #149 | Here | Recommendation |
| --- | --- | --- | --- |
| Mage spell damage on gear | Halved in spec 0005 on 30 December (#155, PROPOSED): +27% at level 60 instead of +54% | Tuned for that half. Not halved, the Mage is 15% ahead on bosses and 14% on packs | Done, M can reverse it. **The class balance targets below are met only with the half** |
| Mob Armor | One flat "physical taken" % per role | Armoured mob uses the Armor curve | Keep the flat % for ordinary roles and give the Armoured mob an Armor rating. A flat % treats every hit alike, so heavy skills would have no purpose |
| Mob Dodge | Mobs never dodge | Nimble has 20% | Allow it for this one mob, plain roll, never against heavy hits or areas. If not, drop Nimble: no skill depends on it |
| Block above the curve | 90% cap | Hold the Line blocks every front hit for 2 s | Treat it as a state a skill gives, not as Block points |
| Off-hands | Class survival tested with two-handed weapons only | The targe gives Block and no Armor (M, 26 Dec 2026). Gear alone then lasts at most 1.38 times as long as the weakest kit in every act, inside the limit of 1.4 | Test the targe too, without Armor. In spec 0005 the targe loses its base Armor and both Armor mods (PR #205; [why](balance.md#why-the-targe-gives-no-armor)) |

## Damage budget

One rule prices every skill, so a new one can be checked in a minute:

`rank 1 damage (% of SP) = (100 × skill time ÷ basic attack time + 25 × cooldown) × area × (1 − riders)`

| Part | Value |
| --- | --- |
| Cooldown above 20 s | 15 per second instead of 25 for the part over 20 |
| Area | 1.0 single target or a small splash; 0.75 for about 3 targets (arc, line); 0.65 for 4 targets that are picked one by one (a chain); 0.55 for about 5 (4 m or wider, or lasting) |
| Basic attack time | The one of the tree's weapon: targe 0.60, skeans 0.40, bow 0.65, staff 0.70 (wand + focus uses the staff's value), Sparth 0.85. A tree for either weapon uses the slower one |
| Rider, minor | −15% each: a slow, a short bleed, knockback, a self bonus under 10% |
| Rider, major | −35% each: Freeze, Stagger, Root, a gap-closer, a heal, a party-sized debuff |
| Tolerance | ±15%. Anything outside says why in its card |

Checked on the core skill: Sundering Strike, 1.16 s and 5 s cooldown, gives 100 × 1.16 ÷ 0.85 + 125 = 261% against the 256% (46 ÷ 18) already in PR #32.

**Light weapons are paid a little extra, on purpose.** The formula credits skill time as if a basic were 100% SP, but a skean basic is 42%, a wand basic 68% and a hand axe basic 65%. Their basics also do 25%, 9% and 14% less damage a second than the two-handed weapon of the class, and this makes up for it: without it the simulation drops the Ranger index by 4 to 5 points and Rogue far behind Hunter.

**Wand + focus:** cast times × 0.85, radii and jumps × 0.85, same range and projectile speed. Tables and cards hold staff values.

Buffs and passives have caps, because they multiply everything:

- One tree gives at most +60% bonus damage in total, conditions included, and at most one multiplier, 20% at most.
- A bonus that reaches one skill only (Blood Up, Called Stroke, a "bonus damage of X" line) counts by the share of the damage it touches, not in full: +36% on 14% of the damage counts as 5%. The checker measures that share in the level 60 builds.
- One tree gives at most 10 points of crit chance, 15% speed, 15% cooldown recovery and 25% damage reduction, short cooldown skills aside. A passive that takes seconds off cooldowns counts as cooldown recovery: 0.15 s a second is 15%.
- Nothing makes a skill free of its cooldown for ever: a refund on kill has a cap per cast, and no skill can refund its own cooldown in full.

## Targets

| Target | Value |
| --- | --- |
| On-level normal mob, core skill and basics, level 1 | 2.5 to 4 s (basics alone 3.5 to 5 s, spec 0002) |
| Pack of 5, level 10, average gear | 5 to 15 s (combat doc) |
| Boss damage per second between classes, same level and gear, levels 10 to 60 | within ±10% of the three-class average |
| Pack damage per second between classes | within ±15% |
| Weakest tree of a class against its strongest, on its better test | at least 85% |
| A build of two half trees against the mean of the two builds that lead with those trees, level 60 | within 15% either way |
| Hits survived, safest build ÷ weakest: gear alone with off-hands (each act's own hits), and with a tree but no targe | within 1.4 times in average gear, 1.6 in great gear (#149) |
| The same with a tree, targe builds too | within 2.0 times in average gear, 2.3 in great gear (PROPOSED). The price is less damage than the class's Sparth builds. Shield and Drum does not pay it on bosses yet |
| Rotation ÷ plain basic attack on one target | #149's `skill` row, ±15% |
| Seconds to kill a normal mob and a boss | #149's bands per act |
| #149's harder pack | standing still wins 10% at most; moving wins 85% with three hit at most, 50% with two, and 65% when clumsy, each build in each act |
| Skill that hits two or more, by act 4 | pressed at least every 6 s, every build |

Both class targets are met at levels 10, 30 and 60 with #149's average hero, whose Mage gear has the halved spell damage of #155. Without the halving they are missed. Met and missed targets are listed in [balance.md](balance.md).

## Rules every skill follows

- **Aim.** Melee strikes and gap-closers use spec 0003's aim-lock pick. Projectiles and ground skills go to the raw cursor point. A ground skill aimed past its range lands at its range.
- **Both schemes.** A skill key fires at the cursor in both and never sets a walk target. In click-to-move, a melee skill (gap-closers aside) on an enemy out of reach walks into range first, and a new ground click calls it off; the walk order from before the cast resumes only if the button is still held. In WASD, held movement resumes when recovery is cancelled. Movement during a channel is read from the keys in WASD and from the held cursor in click-to-move.
- **Gap-closers never walk first,** in either scheme. Out of range they travel their full distance toward the cursor (spec 0004).
- **Second press.** Some skills do something when their key is pressed again. That must be a new key-down, at least 0.2 s after the first cast's contact. A held key never triggers it, it fires on key-down in both casting modes, and the slot icon changes while it is available.
- **Phases.** Input to contact is the windup, contact to the end is the recovery. Movement, another skill or the dodge cancels recovery. The cooldown starts on the press.
- **Ticks.** `ceil(t × hz − 0.001)`, press tick = 1.
- **Colour.** Physical pale silver, Fire ember orange, Frost pale blue, Lightning white-violet, Chaos dark purple. Telegraph red and hostile green belong to enemies.
- **Readable.** Every skill names the one shape that identifies it from the fixed camera, at 12 m, in a crowd, with the numbers off.
- **Data.** `data/skills/<id>.tres` holds the skill, one home for each number. PR #32 already keeps `SkillFx` files at the same path, so the two must agree on a layout before either lands: PROPOSED, `SkillFx` moves to `data/skills/fx/<id>.tres`. For the Technical Director.

## Sim tables

Each class file ends with three tables that [`tools/design/skill_sim.py`](../../../tools/design/skill_sim.py) reads. They are the only home for the numbers; the cards describe and do not repeat them where they can avoid it. A comment line before each table marks it.

`<!-- sim:actives -->` one row per active, core skill and capstone:

`id | tree | tier | tag | element | weight | cd | windup | recovery | dmg_r1 | dmg_r5 | dot_r1 | dot_r5 | dot_s | targets | area | riders`

- `dmg` is total direct % SP on one target for one cast, all hits together. `dot` is total % SP over `dot_s` seconds. 0 when none.
- `targets` is how many of a pack of 5 one cast hits. `area` is the budget factor. `riders` is the summed rider discount, for example 0.35.
- A capstone repeats its value in both rank columns.

`<!-- sim:effects -->` one row for each number a passive, buff or capstone changes:

`id | tree | tier | kind | stat | r1 | rmax | condition | up_boss | up_pack`

- `kind` is passive, buff or capstone. `up_boss` and `up_pack` are the share of the fight it is active, 0 to 1, cooldown included. For a buff or capstone the simulation uses its real duration after each cast; the row is for reading and for the survival table.
- The stat keys below are the simulation's own names. `inc_...` and `taken` are bonuses, `more_damage` is a multiplier; `--check` makes sure the card or passive row says that word.
- `stat` is one of: `inc_damage`, `more_damage`, `crit_chance`, `crit_damage`, `speed`, `cdr`, `inc_dot`, `taken` (damage taken on the target), `inc_skill:<id>`, `reaction` (a rule of the Mage's bursts; the condition says the unit), `armor_pct`, `dodge_pct`, `barrier_pct`, `block`, `life_pct`, `dr`, `regen`, `heal` (% life per cast), `utility`.

`<!-- sim:builds -->` at least three builds, one leading with each tree, at levels 10, 30, 60 and 100:

`build | setup | level | bar | points`

- `setup`: sparth, axe_targe, bow, skeans, staff, wand_focus. `bar`: up to 5 ids. `points`: `id:rank` pairs. The checker refuses an illegal build (points, tiers, ranks, level gate, weapon).

## Acceptance criteria

1. `python3 tools/design/skill_sim.py --check` passes: 16 actives and 15 passives per class, tier layout as above, budget and caps kept or excused, every talent the simulation names exists, "bonus" or "multiplier" named, heavy skills listed, every build legal, balance.md up to date, its three checked tables included.
2. `python3 tools/design/skill_sim.py --report` prints the tables in balance.md, unchanged.
3. For each skill: the damage at rank 1 and 5 equals the table with no gear or talents; the cooldown starts on the press and is refunded when the dodge cancels the windup; it hits what is inside its shape and nothing outside it.
4. Each skill does the same thing in both control schemes from the same cursor point.
5. Playtest: someone who has seen each skill once can name nine out of ten from a muted clip at the game camera.

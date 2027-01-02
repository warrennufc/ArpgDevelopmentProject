# 02: The damage pipeline

Status: PROPOSED by Design, waiting on M. The check order and the 90% / 70% / 75% caps are M's (issue #22). Numbers: `data/balance/fundamentals.json` (key names in brackets).

## Goal

Every hit in the game follows the same twelve steps, in the same order. The player gets damage that makes sense: Dodge avoids a hit, a shield softens it, Armor or resistance cuts it, the Mana Barrier soaks what is left, and only then does life drop.

## Rules: the twelve steps

Gameplay builds all twelve as one function. Design owns the numbers.

| # | Step | Side | What happens |
| --- | --- | --- | --- |
| 1 | Weapon damage | Attacker | Roll each damage type, including flat added damage. Mobs start from their level's hit x role x rank. |
| 2 | Skill % | Attacker | Multiply every type by the skill's percentage. A basic attack is 100%. |
| 3 | Bonuses | Attacker | Add up every "+% damage" bonus, then multiply once. |
| 4 | Multipliers | Attacker | Apply each "damage x" multiplier in turn. |
| 5 | Crit | Attacker | One roll for the whole hit. All types crit together. |
| | *Invulnerable?* | Defender | Before step 6. A Ranger inside Dash is not hit at all. |
| 6 | Dodge | Hero | A dodged hit does nothing: no damage, no effects. Attacks tagged heavy (always telegraphed) skip this step. |
| 7 | Block | Hero | Shield only, front 120°. A blocked hit loses 70% of every type. |
| 8 | Armor or resistance | Defender | Armor cuts the Physical part. Each other part meets its own resistance. Mobs use a simple "damage taken" % per role: a bruiser takes 80% of Physical, a boss 85% of every type. |
| 9 | Damage taken | Defender | Shock and Wither are added together. Leap's 50% cut then multiplies. |
| 10 | Mana Barrier | Hero | Soaks any type until empty. |
| 11 | Life | Defender | The rest comes off life. At 0 or less, the target dies. |
| 12 | On-hit effects | Both | Bleed, Ignite, Wither and Shock for each enemy hit. Once per attack that hit anything: life on hit, and 0.25 s off cooldowns for a basic attack. |

**Bonuses against multipliers.** Two +50% bonuses add up to x2.0. Two x1.5 multipliers make x2.25. Multipliers are therefore rare, and kept for skills.

**Rounding.** The maths keeps decimals. Only the number on screen is rounded. A living target never shows 0 life.

**Mobs do not crit or dodge** (PROPOSED). Their big hits come from telegraphed attacks the player can see.

## Numbers

| Value | Number | Key |
| --- | --- | --- |
| Crit chance / damage | 5% / 150% | `offence` |
| Dodge, Block and Armor cap | 90% | `defences.curve_cap_pct` |
| Armor K | 5 x the Physical part after Block | `defences.armor_k_per_hit` |
| Blocked hit loses | 70% | `defences.block_damage_removed_pct` |
| Resistance cap | 75%, raisable to 90% | `defences.resistance_cap_pct` |
| Barrier refill | after 4 s unhit, full in 2 s | `defences.mana_barrier_*` |
| Shock | +5% per stack, 3 stacks, 3 s | `status` |
| Bleed / Ignite | 60% / 80% of the hit over 4 s | `damage_over_time` |
| Wither | 15% per stack over 5 s, 5 stacks, +5% Chaos taken each | `damage_over_time.wither` |
| The same effects from a mob | A quarter of those percentages | `damage_over_time.mob_dot_multiplier` |
| Strongest slow | 50%; 30% on bosses (M) | `offence.speed_floor_pct`, `status.boss_slow_cap_pct` |

## Worked example 1: hero hits mob

A level 30 Warrior with average gear (`expected_hero`) uses an example skill of 190% on a level 30 bruiser. The bruiser has 1,552 life, takes 80% Physical, and has 2 stacks of Shock. The axe carries +10 Fire.

| Step | Physical | Fire | Working |
| --- | --- | --- | --- |
| 1 Weapon | 53.3 | 10.0 | Average roll: 18 x 1.04^29 x 0.95, the average hero's weapon |
| 2 Skill | 101.3 | 19.0 | x 1.9 |
| 3 Bonuses | 128.2 | 24.0 | 53 Strength above 10 = +26.5% |
| 4 Multipliers | 128.2 | 24.0 | None |
| 5 Crit | 208.4 | 39.1 | Crit, x 1.626 |
| 6, 7 | 208.4 | 39.1 | Mobs have no Dodge or Block |
| 8 Mitigation | 166.7 | 39.1 | Physical x 0.8; no Fire resistance |
| 9 Taken | 183.4 | 43.0 | 2 Shock = x 1.10 |
| 10, 11 | **226.4 total** | | 1,552 to 1,326 life |

The same hit without the crit deals 139.2.

## Worked example 2: mob hits hero

A level 30 chaser hits a level 30 Warrior with 412 life, 134.6 Armor, no Dodge rating, no Mana Barrier, a targe worth 22 block points, and 2 stacks of Shock.

| Step | Not blocked | Blocked | Working |
| --- | --- | --- | --- |
| 1 to 5 | 38.4 | 38.4 | 31.2 x 1.232, chaser x 1.0, normal x 1.0 |
| 6 Dodge | 38.4 | 38.4 | 0% chance |
| 7 Block | 38.4 | 11.5 | Chance 90% x 22 / 82 = 24.1%; blocked x 0.3 |
| 8 Armor | 24.2 | 4.3 | Cuts 37.1%, or 63.0% of the smaller blocked hit |
| 9 Taken | 26.6 | 4.7 | x 1.10 |
| 10 Barrier | 26.6 | 4.7 | None |
| 11 Life | **412 to 385** | **412 to 407** | 6.5% or 1.1% of life |

Block and Armor help each other: after Block the hit is smaller, and Armor is best against small hits.

## Worked example 3: damage over time

A damage over time effect (DoT) copies the hit as it stood **after step 4**. It ignores the crit, so crits are not counted twice, and it ignores the target's defences, because each tick meets those itself. Values are fixed when it lands.

- **Each effect uses its own type.** Bleed reads the Physical part, Ignite the Fire part, Wither the Chaos part.
- **It ticks every 0.5 s**, the first tick 0.5 s after it lands. Ticks run steps 8 to 11 only. They cannot crit, be dodged or be blocked.
- **From a mob, it is a quarter as strong** and is based on the hit after Block. Without this, an ordinary chaser at level 60 could take a third of a hero's base life with one unwarned hit and its Bleed.
- **Bleed skips Armor in step 8**: hero Armor, and a bruiser's cut to Physical damage. A boss's 85% covers every damage type, Bleed included.
- **Strongest wins.** For Bleed and Ignite, a new one replaces the old only if it has more damage left to deal. A weaker one does nothing. Wither keeps 5 separate stacks; a sixth replaces the one with least left.

**Bleed on a mob.** The Warrior above lands a basic attack: 53.3 x 1.27 = 67.7. Bleed deals 60%, or 40.6, in 8 ticks of 5.1. Each tick is 10.2 while the target is moving, so a mob that runs the whole time takes 81.3. A boss takes 85% of either figure: 34.5 standing, 69.1 moving.

**Ignite on the hero.** A mob's 38.4 Fire hit adds 20% (a quarter of 80%), or 7.7, in 8 ticks of 0.96. With 30% Fire resistance each tick is 0.67, or 5.4 in total.

## Worked example 4: Mana Barrier

Take a level 30 Mage with 405 life and a 92.2 barrier. A chaser hits for 38.4 every 1.6 s.

| Hit | Time | Barrier after | Life lost |
| --- | --- | --- | --- |
| 1 | 0.0 s | 53.8 | 0 |
| 2 | 1.6 s | 15.4 | 0 |
| 3 | 3.2 s | 0 | 23.0 |

She escapes after hit 3. Refill starts at 7.2 s and is full at 9.2 s (46.1 per second). Any damage in between stops the refill, keeps what is there, and restarts the 4 s wait. **A DoT tick counts as damage**, so an Ignite of 4 s delays the refill until 4 s after its last tick.

## Edge cases

| Case | Rule |
| --- | --- |
| Hit with several types | One Dodge, one Block and one crit check for the whole hit. Step 8 runs per type. The barrier takes the sum. |
| Armor on mixed hits | Only the Physical part counts for K. If half of the 38.4 hit is Physical, Armor cuts that half by 50.7%, not 35.3%. |
| Sweep hits five mobs | Each mob gets its own damage roll, crit and effects. The cooldown cut and life on hit happen once per attack (#335). |
| Hit that applies Shock or Wither | It does not benefit from its own stack. The next hit does. |
| Dodged hit | No effects, and the 4 s unhit wait keeps running. |
| Blocked or fully absorbed hit | It still landed. Effects apply, and the wait restarts. A DoT on a blocked hit uses the smaller, blocked hit. |
| Hit and DoT tick at the same instant | Hits first, then DoTs, oldest first. Stop when the target dies. |
| Hero and mob would kill each other | The hero's hits resolve first. A mob killed on that tick deals nothing more. Its arrows already in flight still count. |
| Kill credit | Any death after the hero has damaged the mob pays XP and loot once, including DoT, trap or hazard deaths, even if the hero died first. A mob the hero never damaged pays nothing. |
| Zero damage | An attack with 0 damage still checks Dodge and Block, then applies effects. It cannot crit and does not restart the wait. |
| Negative damage | Set to 0 after steps 4, 8 and 9. Damage never heals. Negative resistance is allowed and raises damage. |
| Dead or removed target | Later hits and ticks are dropped. No second death. |

**Why Shock comes after Armor.** Armor is weaker against big hits, so raising the hit first would make Shock stronger than its label. For the 38.4 hit, 3 Shock stacks after Armor give 28.6 damage, exactly +15%. Before Armor they would give 29.9, or +20%.

## Acceptance criteria

1. Examples 1 to 4 pass as unit tests, within 0.1.
2. With a fixed random seed, the same hit always gives the same result.
3. An attack tagged heavy hits a hero with a very high Dodge rating every time. The same hero inside Dash is never hit.
4. The same attack leaves the same Bleed whether or not it crits.
5. A sweep on five mobs takes 0.25 s off cooldowns once.
6. A DoT kill pays XP once. Two lethal hits on one tick pay once.
7. No mix of inputs heals a target or deals negative damage.
8. A tick on a full-life Mage restarts the 4 s wait; a dodged hit does not.

## What this changes in other specs

- **0002:** the hit goes through these steps. A burst or sweep rolls crit per target.
- **0005:** "increased Damage (this weapon)" belongs to step 1, spell damage to step 3 as a bonus. "Increased Damage over Time" multiplies the DoT when it lands.
- **0004:** each skill must say whether it gives a bonus or a multiplier, and mark heavy attacks.
- **#22:** Shock and Wither sit after mitigation.

## Out of scope

Skill percentages, mob resistances, the visual side of hits (0002, 0003), how strong Chill is, and reflected damage.

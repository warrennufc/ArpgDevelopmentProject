# Core fundamentals: stats, defences and combat maths

Status: **PROPOSED** by Design, waiting on M's review. Decided by M on 2026-12-26: only heavy attacks ignore Dodge, and harder mob packs must punish standing still. Issues #7, #22, and parts of #6 and #8.

**In one paragraph:** a normal mob takes about three seconds to kill in every act, a boss about 70 to 90 seconds of steady attacking, and a pack kills a hero who does nothing in about 6 to 10 seconds. The story reaches level 60 in about 10 hours. Zones never scale to the hero. Every number sits in one data file, and a simulation checks the targets on every pull request.

| Doc | What it answers |
| --- | --- |
| [01 Stats and defences](01-stats-and-defences.md) | What does each stat do, and how do Armor, Dodge and Mana Barrier protect me? |
| [02 Damage pipeline](02-damage-pipeline.md) | What happens, in order, when a hit lands? |
| [03 Levelling and zone difficulty](03-levelling-and-zone-difficulty.md) | How fast do I level, and how tough is each zone? |
| [04 Balance targets](04-balance-targets.md) | How long should fights last, and do they? |
| [05 Life by damage type](05-life-by-damage-type.md) | Which damage type would kill me soonest? |

Numbers: [`data/balance/fundamentals.json`](../../../data/balance/fundamentals.json). Formulas: [`combat_math.gd`](../../../scripts/combat/combat_math.gd). Simulation: [`simulate.gd`](../../../tools/design/fundamentals/simulate.gd).

## The rules on one page

| Thing | Rule |
| --- | --- |
| Life | 10 on-level mob hits at every level, +1% per Stamina above 10 |
| Strength, Agility, Intellect | +0.5% damage for your class's attribute, +0.25% to the matching defence |
| Armor | Removes a share of Physical hits; best against many small hits; 90% cap |
| Dodge | Chance to avoid a hit, with no bad-luck streaks; heavy attacks ignore it; 90% cap |
| Mana Barrier | Soaks any damage before life; refills after 4 s unhit; at most 100% of life |
| Crit | 5% chance, 150% damage; chance capped at 75% |
| Speed caps | Attack and cast +75%, move +50%, cooldown recovery +40% |
| Life regen | 1% of life a second, 2% after 4 s unhit |
| Levels | 140 normal kills a level from level 9; 59 skill points at level 60 |

## Changes from earlier specs, for M to confirm

1. Attributes give a **percent** of a defence, not spec 0005's flat +2 per point, which was huge at level 1 and nearly nothing at level 60.
2. Mob life grows **faster than 4% a level**, because gear and skills make the hero grow faster too.
3. Dodge depends on the **attacker's level**, not on a fixed number per act (#22), so there is no jump at act borders.
4. Every attack over 15% of base life shows a warning, but only attacks tagged **heavy** ignore Dodge. (Decided.)
5. Spell damage on Mage gear is **half** of what spec 0005 first had (in the gear files since 30 December, #155), so the three classes kill at the same pace.
6. Block on shields becomes points on the shared curve, not a straight percent.

## Rules for other work

- **Skill trees:** a normal rotation should deal about 1.3x basic-attack damage at level 1, 2.45x at 30 and 2.6x at 60 (`expected_hero.skill`, matched to the trees in #152). By level 60, passives should add about 30 main attribute, 20 Stamina and 30% more defences. Every build needs a group attack by act 4.
- **Gameplay:** `combat_math.gd` lives in `scripts/combat/` (#270) and keeps reading the numbers from the JSON.
- **The average hero** (`expected_hero`) is worked out from the gear files, not typed in: run `python3 tools/design/loot_sim.py --write` after a change to gear, drops or skill-point bonuses.
- **Changing a number:** edit the JSON, run `godot --headless --script res://tools/design/fundamentals/simulate.gd -- --write`, and commit both.

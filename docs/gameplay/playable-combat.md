# Playable combat: how the pieces fit

The main scene is a combat sandbox. Every number here that comes from a proposal is PROPOSED until Design signs it off.

| Piece | Job | Never does |
| --- | --- | --- |
| `Player` | Reads input once per physics tick, moves and turns the body | Draw |
| `PlayerDodge` + `data/dodges/*.tres` | Dodge rules in ticks (#17): distance, safe window, when control returns, cooldown | Read input |
| `PlayerAttack` | Presses to swings through `BasicAttack`, lands them on every enemy in the arc | Pick targets by itself (`MeleeAim` does) |
| `PlayerVitals` | Hits taken, flinch or stagger, death, return to the zone's start | Take control away, except on death |
| `HeroModel` | Draws the hero from the player's interpolated place, plays sounds | Decide a rule |
| `CreatureMob` | Moves a `ProceduralCreature`, warns with `AttackRing`, strikes on the contact tick | Turn or walk during a warned attack |

Rules worth knowing before changing anything:

- **Order in a tick:** the player runs before the mobs (`process_physics_priority` -10), so a dodge pressed on the tick of a blow wins.
- **Attack beats move** on the same tick: movement waits for `BasicAttack.may_move()`, asked after all input is read.
- **The picture follows the rule.** A drawn dodge takes its time from `PlayerDodge.drawn_seconds()`. Moment times come from `hero_dodges.clips.json`, not from the `.tres`.
- **Blink** sets the new place first and calls `reset_physics_interpolation()` after it. The other order draws the hero sliding across.
- **What you see is what hits.** A ring's blow lands on whoever stands inside it on the contact tick; the hero faces the locked aim until the swing lands.
- **Tests** use `tests/support/combat_stage.gd`: the real player on real ticks at 60 or 120 Hz. Press keys after `await stage.ticks(n)`; the next tick reads them.

## PLACEHOLDER

- No swing clip or weapon in the hand yet; a pale arc marks where and when the blow lands (#57).
- Every class swings the Warrior's axe until bows and staffs shoot (#11).
- Creature bodies, life and damage (#157, PR 149).

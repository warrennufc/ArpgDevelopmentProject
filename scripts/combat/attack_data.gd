class_name AttackData
extends Resource
## Numbers for one basic attack (Spec 0002). Design owns the values in
## data/skills/. PLACEHOLDER: timings are temporary until the tempo pass
## (issue #67), so every timing lives here and tuning is a data change only.

enum Shape { ARC, ARROW, BOLT }
enum Weight { LIGHT, MEDIUM, HEAVY }

@export var id: StringName = &""
## Seconds from input to the contact frame.
@export var windup: float = 0.4
## Seconds from the contact frame to the end of the attack.
@export var recovery: float = 0.45
## Damage per target before Armor and Dodge.
@export var damage: float = 10.0
@export var shape := Shape.ARC
## Metres to the target's edge (melee) or max flight distance (projectiles).
@export var attack_range: float = 3.0
## Full width of a melee arc in degrees.
@export var arc_degrees: float = 150.0
## m/s; 0 for melee.
@export var projectile_speed: float = 0.0
## Metres; 0 when the attack has no burst.
@export var burst_radius: float = 0.0
## Share of damage dealt by the burst to enemies other than the struck one.
@export var burst_damage_fraction: float = 0.0
## Seconds a buffered press stays alive (spec 0003 section 2). A press is
## dropped if it was made more than this long before the tick its attack
## could start (end of recovery, or the first tick after a dodge). Moves to
## CombatFeel when that resource exists. Not scaled by attack speed.
@export var input_buffer_time: float = 0.3
## Picks the hit feedback row (#24).
@export var weight := Weight.MEDIUM
## Metres pushed directly away from the hero over 0.12 s.
@export var knockback: float = 0.5
## Metres the burst pushes enemies it hits.
@export var burst_knockback: float = 0.0
## How much one swing tires the hero, 0..1 (PROPOSED). Only seen and heard in the
## breath, never a rule: 0.06 has him panting after about 16 swings on the spot.
@export var exertion: float = 0.06
## Screen pixels; heavy attacks only.
@export var camera_kick_px: float = 0.0


## Seconds for one whole attack at the given attack speed.
func total_time(attack_speed: float = 1.0) -> float:
	return (windup + recovery) / maxf(attack_speed, 0.01)


## Damage per second against one target, ignoring crits.
func single_target_dps() -> float:
	var total := windup + recovery
	return damage / total if total > 0.0 else 0.0

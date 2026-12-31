class_name HitFeel
extends RefCounted
## Damage-type colours, and the push and camera kick of a hit for the skill
## showcase. Their numbers live in Design's table ([HitTable]).
##
## Hit-stop is 0 ms on every hit (M, 18 Dec
## 16:01 UTC): no freeze-frames, so input always matches output; impact is
## sold by flinch/stagger, flash, knockback, sound, ichor and overkill bursts.

enum Weight { LIGHT, MEDIUM, HEAVY }
enum DamageType { PHYSICAL, FIRE, FROST, LIGHTNING, CHAOS }

## Damage-type VFX colours. Orange is reserved for fire and the player's
## ember; Chaos is dark purple (M, 18 Dec), darker than the unique-item
## violet and never green, because green always means "enemy".
const DAMAGE_COLOR := {
	DamageType.PHYSICAL: Color(0.93, 0.88, 0.78),
	DamageType.FIRE: Color(1.0, 0.45, 0.12),
	DamageType.FROST: Color(0.55, 0.82, 1.0),
	DamageType.LIGHTNING: Color(0.78, 0.7, 1.0),
	DamageType.CHAOS: Color(0.36, 0.16, 0.5),
}
const HOSTILE_GREEN := Color("#B6FF3A")
const TELEGRAPH_RED := Color("#E0352B")


static func knockback_meters(weight: Weight, crit := false) -> float:
	var meters: float = HitTable.weight(weight)["push_m"]
	return meters * (float(HitTable.crit()["push_multiplier"]) if crit else 1.0)


static func kick_pixels(weight: Weight, crit := false) -> float:
	var px: float = HitTable.weight(weight)["kick_px"]
	return float(HitTable.crit()["kick_px_if_heavy"]) if crit and px > 0.0 else px


static func damage_color(type: DamageType) -> Color:
	return DAMAGE_COLOR[type]

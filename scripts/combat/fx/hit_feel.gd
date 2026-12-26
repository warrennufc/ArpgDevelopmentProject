class_name HitFeel
extends RefCounted
## The approved hit-feel numbers in one place: knockback, camera kick and
## damage-type colours, by weapon weight.
##
## Values come from the combat doc (knockback 0.2 / 0.5 / 1.0 m; shake on
## heavy hits only; crits +50%). Hit-stop is 0 ms on every hit (M, 18 Dec
## 16:01 UTC): no freeze-frames, so input always matches output; impact is
## sold by flinch/stagger, flash, knockback, sound, ichor and overkill bursts.
## Presentation code reads these from here so Design can retune feel in one
## file until the feedback table moves to data/.

enum Weight { LIGHT, MEDIUM, HEAVY }
enum DamageType { PHYSICAL, FIRE, FROST, LIGHTNING, CHAOS }

const KNOCKBACK := {Weight.LIGHT: 0.2, Weight.MEDIUM: 0.5, Weight.HEAVY: 1.0}
## Directional camera kick in screen pixels; zero means no shake.
const KICK_PX := {Weight.LIGHT: 0.0, Weight.MEDIUM: 0.0, Weight.HEAVY: 4.0}
const CRIT_MULTIPLIER := 1.5
const FLASH_SECONDS := 0.06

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
	var meters: float = KNOCKBACK[weight]
	return meters * (CRIT_MULTIPLIER if crit else 1.0)


static func kick_pixels(weight: Weight, crit := false) -> float:
	var px: float = KICK_PX[weight]
	if crit and px > 0.0:
		px = 6.0
	return px


static func damage_color(type: DamageType) -> Color:
	return DAMAGE_COLOR[type]

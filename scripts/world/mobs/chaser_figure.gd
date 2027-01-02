class_name ChaserFigure
extends Node3D
## Where the chaser's rules meet its picture: it passes the wind-up, the blow and the
## hits it takes on to its [SluaghBody], and lays the body down when [BodyFall] says so.
## Only the picture: the feet, the collision and every rule stay where they are.

@onready var body: SluaghBody = $Sluagh


func rock_away(from_position: Vector3) -> void:
	body.rock(MeleeChaser.knockback_offset(from_position, global_position, 1.0))


## The eyes go out.
func darken() -> void:
	body.die()


## Puts a dead body in its place in the world, fading as it crumbles.
func lie(at: Transform3D, crumbled: float) -> void:
	global_transform = at
	body.lie(crumbled)
	if crumbled <= 0.0:
		return
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		part.transparency = crumbled
		# Its own shadow would draw stripes through the fading body.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The blow comes down on this tick.
func lunge() -> void:
	body.land_blow()


## One tick. windup_share runs from 0 to 1 through a wind-up, and is 0 outside it.
func pose(delta: float, windup_share: float) -> void:
	body.tick(delta, windup_share)

class_name ChaserFigure
extends Node3D
## Tilts the chaser's body so its wind-up and the hits it takes can be seen.
## Only the picture: the feet, the collision and every rule stay where they are.
##
## A wind-up leans it back, its last part swings it forward into the blow, and a
## hit rocks it away from the attacker on the same tick, also in a wind-up it
## doesn't break. Once dead, [BodyFall] says how it lies.
## PLACEHOLDER motion for a PLACEHOLDER body (#6).

## Degrees it leans back in its wind-up.
@export var windup_lean: float = 16.0
## Share of the wind-up after which it swings forward.
@export_range(0.1, 0.95) var swing_from: float = 0.8
## Degrees it leans forward on the tick the blow lands.
@export var strike_lean: float = 26.0
## Seconds in which it straightens up after a blow.
@export var strike_settle: float = 0.35
## Degrees a hit rocks it.
@export var hit_lean: float = 20.0
## Seconds in which it straightens up after a hit.
@export var hit_settle: float = 0.25

## Its face once it is dead.
@export var dead_color := Color(0.1, 0.09, 0.11)

var _strike_left := 0.0
var _hit_left := 0.0
## Way the last hit pushes, in the world.
var _hit_way := Vector3.ZERO
var _fading := false


func rock_away(from_position: Vector3) -> void:
	_hit_way = MeleeChaser.knockback_offset(from_position, global_position, 1.0)
	_hit_left = hit_settle


## The eyes go out.
func darken() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = dead_color
	BodyMark.put(dark)
	($FacingMarker as MeshInstance3D).material_override = dark


## Puts a dead body in its place in the world, fading as it crumbles.
func lie(at: Transform3D, crumbled: float) -> void:
	global_transform = at
	if crumbled <= 0.0:
		return
	if not _fading:
		_fading = true
		BodyMark.off(self)
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		part.transparency = crumbled
		# Its own shadow would draw stripes through the fading body.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func lunge() -> void:
	_strike_left = strike_settle


## One tick. windup_share runs from 0 to 1 through a wind-up, and is 0 outside it.
func pose(delta: float, windup_share: float) -> void:
	var forward := -(get_parent() as Node3D).global_basis.z
	var lean := strike_lean * pow(_strike_left / strike_settle, 2.0)
	if windup_share > swing_from:
		var swung := (windup_share - swing_from) / (1.0 - swing_from)
		lean = lerpf(-windup_lean, strike_lean, swung * swung)
	elif windup_share > 0.0:
		# Back fast, then holding: 1 - (1 - x)^2.
		lean -= windup_lean * (1.0 - pow(1.0 - windup_share / swing_from, 2.0))
	var tilt := forward * lean + _hit_way * hit_lean * pow(_hit_left / hit_settle, 2.0)
	_strike_left = maxf(_strike_left - delta, 0.0)
	_hit_left = maxf(_hit_left - delta, 0.0)
	var turn := Basis.IDENTITY
	if tilt.length() > 0.001:
		turn = Basis(Vector3.UP.cross(tilt).normalized(), deg_to_rad(tilt.length()))
	basis = (get_parent() as Node3D).global_basis.inverse() * turn * get_parent().global_basis

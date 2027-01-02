class_name DodgeFx
extends Node
## What the three dodges leave in the world, from Design's table (spec 0008, "The other
## events"): the Leap's dust and shockwave, the Dash's streak, the Blink's cold flashes.
## Each starts on the tick of the rule it shows, full size in a few frames and soon gone.
## Only the picture: nothing here changes a dodge.

## Seconds the Dash's streak stays behind him, and its two edges in metres above his feet.
const STREAK_SHADER := preload("res://assets/shaders/dash_streak.gdshader")
const STREAK_SECONDS := 0.13
const STREAK_LOW := 0.25
const STREAK_HIGH := 1.15
## Metres it starts ahead of his feet: his back is there, bowed along the way.
const STREAK_AHEAD := 0.35
const STREAK_SWELLS := 0.05

var ring := LandingRing.new()
var streak := BladeTrail.new()
var blink_out := BlinkFlare.new(&"blink_out")
var blink_in := BlinkFlare.new(&"blink_in")

## Where the hero stood at the end of the last tick: a Blink has left that place by the
## time it is seen here.
var _stood := Vector3.ZERO

@onready var _player := get_parent() as Player
@onready var _feedback := get_node(^"../Feedback") as HitFeedback


func _init() -> void:
	# After the hero has moved and before the hits of the tick are shown.
	process_physics_priority = HitFeedback.LATE - 1
	# After the body, whose place the streak follows.
	process_priority = 1
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	streak.lasts = STREAK_SECONDS
	for part: Node in [ring, streak, blink_out, blink_in]:
		add_child(part)


func _ready() -> void:
	(streak.material_override as ShaderMaterial).shader = STREAK_SHADER
	_stood = _player.global_position
	_player.dodged.connect(_on_dodged)


func _exit_tree() -> void:
	# A hero may leave in the middle of a Blink's flash, which is on his own body.
	BodyFlash.off(_player.model)


func _physics_process(_delta: float) -> void:
	var dodge := _player.dodge
	if dodge.is_running():
		var here := _player.global_position
		if dodge.happens_now(&"vanish"):
			blink_out.light_up(_stood + Vector3.UP)
		if dodge.happens_now(&"appear"):
			blink_in.light_up(here + Vector3.UP)
			var row := blink_in.row
			var cold := Color(row["flash_color"] as String)
			BodyFlash.on(_player.model, row["flash"], row["flash_seconds"], cold)
		if dodge.happens_now(&"land"):
			_land(here)
	_stood = _player.global_position


func _process(delta: float) -> void:
	var at := _player.model.global_position
	var strength := 0.0
	# Edge on to the camera a streak would be a line, so it always faces it.
	var up := Vector3.UP
	var camera := get_viewport().get_camera_3d()
	if camera != null and is_dashing():
		strength = streak_at(_player.model.animator.dodge)
		up = across(_player.dodge.direction(), camera.global_basis.z)
		at += _player.dodge.direction() * STREAK_AHEAD
	var middle := at + Vector3.UP * (STREAK_LOW + STREAK_HIGH) * 0.5
	var half := up * (STREAK_HIGH - STREAK_LOW) * 0.5
	streak.follow(delta, strength, middle + half, middle - half)


## True while nothing can touch him on a Dash: as long as the streak is made.
func is_dashing() -> bool:
	var dodge := _player.dodge
	return dodge.is_invulnerable() and not dodge.teleports()


## How strong the streak is made at this moment of a dodge: it swells as he sets off and
## has died away by the time he can be hit again, so it has no cut end.
static func streak_at(dodge: HeroDodge) -> float:
	var ends: float = dodge.events().get(&"invulnerable_end", 0.0)
	var swells := smoothstep(0.0, STREAK_SWELLS, dodge.seconds)
	return swells * (1.0 - smoothstep(ends * 0.55, ends, dodge.seconds))


## The way across a path that a camera looking along -sight sees at full width.
static func across(way: Vector3, sight: Vector3) -> Vector3:
	var side := way.cross(sight)
	if side.length() < 0.05:
		return Vector3.UP
	return side.normalized() * (-1.0 if side.y < 0.0 else 1.0)


func _on_dodged(data: DodgeData) -> void:
	var back := -_player.dodge.direction()
	match data.kind:
		&"leap":
			_puff(_stood + back * 0.2, HitTable.event(&"leap_land")["push_off_dust"], 0.0)
		&"dash":
			_puff(_stood + back * 0.2, _dash_dust(true), 0.0)


func _land(at: Vector3) -> void:
	if _player.dodge.data.landing_radius <= 0.0:
		_puff(at + _player.dodge.direction() * 0.4, _dash_dust(false), 0.0)
		return
	var row := HitTable.event(&"leap_land")
	ring.land(at, row["area_m"], row["mark_m"], row["mark_seconds"])
	_puff(at, row["dust"], row["area_m"] * 0.5)
	_feedback.kick.push(Vector3.DOWN, row["kick_px"], row["kick_seconds"])


## Dust on the ground round a place, from so many metres out.
func _puff(at: Vector3, pieces: float, out: float) -> void:
	var spots := 4 if out > 0.0 else 1
	for i in spots:
		var off := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / spots) * out
		(
			_feedback
			. spray
			. burst(
				{
					"at": at + Vector3.UP,
					"ground": at + off,
					"radius": 0.0,
					"from": at,
					"made_of": &"dummy",
					"pieces": 0.0,
					"dust": pieces / spots,
				},
				1.0
			)
		)


## The Dash's dust is shared between the place he leaves and the one he stops at.
static func _dash_dust(starts: bool) -> float:
	var row := HitTable.event(&"dash")
	return row["dust"] * (row["start_share"] if starts else 1.0 - row["start_share"])

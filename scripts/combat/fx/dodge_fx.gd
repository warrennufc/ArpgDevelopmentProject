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
## Pieces of dust where a Leap pushes off (PROPOSED), and the Dash's share at its start.
const PUSH_OFF_DUST := 8
const DASH_START_SHARE := 0.4
## Seconds a Blink's flare lasts; it is as tall as he is.
const FLARE_SECONDS := 0.15
const FLARE_HEIGHT := 2.6

var ring := LandingRing.new()
var streak := BladeTrail.new()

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
	add_child(ring)
	add_child(streak)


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
			_flare(_stood, &"blink_out")
		if dodge.happens_now(&"appear"):
			_flare(here, &"blink_in")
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
			_puff(_stood + back * 0.2, PUSH_OFF_DUST, 0.0)
		&"dash":
			_puff(_stood + back * 0.2, HitTable.event(&"dash")["dust"] * DASH_START_SHARE, 0.0)


func _land(at: Vector3) -> void:
	if _player.dodge.data.landing_radius <= 0.0:
		var scuff: float = HitTable.event(&"dash")["dust"] * (1.0 - DASH_START_SHARE)
		_puff(at + _player.dodge.direction() * 0.4, scuff, 0.0)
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


## One end of a Blink: a cold flash that closes to an upright line as he goes and opens
## from one as he comes, with sparks. Nothing joins the two ends.
func _flare(at: Vector3, kind: StringName) -> void:
	var row := HitTable.event(kind)
	var cold := Color(row["flash_color"] as String)
	var middle := at + Vector3.UP
	var line := Vector3(0.1, 1.1, 1.0)
	var wide := Vector3(0.5, 0.85, 1.0)
	var goes := kind == &"blink_out"
	var glow := FxFactory.glow(self, middle, Color(cold.lightened(0.4), 0.8), FLARE_HEIGHT)
	var paint := (glow.mesh as QuadMesh).material as StandardMaterial3D
	paint.billboard_keep_scale = true
	glow.scale = wide if goes else line
	var tween := glow.create_tween().set_parallel()
	tween.tween_property(glow, "scale", line if goes else wide, FLARE_SECONDS * 0.6)
	tween.tween_property(paint, "albedo_color", Color(cold, 0.0), FLARE_SECONDS).set_ease(
		Tween.EASE_IN
	)
	tween.chain().tween_callback(glow.queue_free)
	FxFactory.flash_light(self, middle, cold, 4.0, FLARE_SECONDS * 1.5)
	var sparks := {
		"amount": int(row["particles"]),
		"size": 0.1,
		"box": Vector3(0.25, 0.8, 0.25),
		"speed_min": 1.0,
		"speed_max": 3.5,
		"gravity": Vector3.ZERO,
		"damping": 4.0,
		"lifetime": 0.35,
	}
	FxFactory.particles(self, middle, cold, sparks)
	if not goes:
		BodyFlash.on(_player.model, row["flash"], row["flash_seconds"], cold)

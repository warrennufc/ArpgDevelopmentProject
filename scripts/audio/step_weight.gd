class_name StepWeight
extends RefCounted
## Weighs each step a character's feet report by what the foot does: it carries a walk
## or a run, stops or turns the body, catches a stumble, or only shuffles. Feed it the
## body's velocity every tick with track(), then weigh() each step.


## How one step sounds.
class Step:
	var gait: StringName = &"walk"
	## How much of a full stop the foot catches, 0 to 1. Above 0 there is grit under it.
	var load := 0.0
	var volume_db := 0.0
	var pitch := 1.0
	var grit_db := 0.0
	## Level of the landing under it, for the foot he steps into a blow with.
	var land_db := -INF


var settings: StepSettings
## Speed over the ground, metres a second.
var speed := 0.0
var running := false

var _clock := 0.0
## Velocities no step has caught yet: [clock, velocity].
var _uncaught: Array[Array] = []
## Where each foot last came down.
var _planted: Array[Vector3] = [Vector3.INF, Vector3.INF]


func _init(new_settings: StepSettings) -> void:
	settings = new_settings


## One tick of the body. While it brings its own feet, as in a dodge, the speed it
## loses is not left for the next step to catch.
func track(delta: float, velocity: Vector2, own_feet: bool = false) -> void:
	_clock += delta
	speed = velocity.length()
	running = speed >= (settings.walk_below if running else settings.run_from)
	if own_feet:
		_uncaught.clear()
	_uncaught.append([_clock, velocity])
	while _clock - float(_uncaught[0][0]) > settings.brake_memory:
		_uncaught.pop_front()


## Weighs the step he puts behind a blow: the whole body comes down on that foot.
func weigh_blow(side: int, at: Vector3) -> Step:
	_uncaught.clear()
	_planted[side] = at
	var step := Step.new()
	step.gait = &"run"
	step.load = 1.0
	step.volume_db = settings.blow_step_db
	step.pitch = settings.blow_pitch
	step.grit_db = settings.blow_step_db
	step.land_db = settings.blow_land_db
	return step


## Weighs the step of a foot, 0 for left and 1 for right, that came down at a place.
func weigh(side: int, at: Vector3, stumbles: bool = false) -> Step:
	var step := Step.new()
	step.load = maxf(brake_load(), settings.catch_load if stumbles else 0.0)
	_uncaught.clear()
	step.volume_db = settings.brake_db * step.load
	if step.load == 0.0 and speed < settings.shuffle_below:
		step.volume_db = shuffle_db(at.distance_to(_planted[side]))
	_planted[side] = at
	if running or step.load > 0.0:
		step.gait = &"run"
	step.pitch = lerpf(1.0, settings.brake_pitch, step.load)
	step.grit_db = lerpf(settings.grit_db, 0.0, step.load)
	return step


## How much of a full stop the next step has to catch, 0 to 1.
func brake_load() -> float:
	if _uncaught.is_empty():
		return 0.0
	var now: Vector2 = _uncaught[-1][1]
	var most := 0.0
	for old in _uncaught:
		var before: Vector2 = old[1]
		# Speed gained the other way is a push-off, not a load.
		var kept := maxf(now.dot(before.normalized()), 0.0)
		most = maxf(most, before.length() - kept)
	return clampf(inverse_lerp(settings.brake_loss.x, settings.brake_loss.y, most), 0.0, 1.0)


## dB of a step by how far the foot was moved, in metres.
func shuffle_db(reach: float) -> float:
	var span := settings.shuffle_reach
	var share := inverse_lerp(span.x, span.y, minf(reach, span.y))
	return lerpf(settings.shuffle_db, 0.0, maxf(share, 0.0))

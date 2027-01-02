class_name CreatureGaze
extends RefCounted
## Where a creature looks, and how much at rest it is. With something to look at
## its head goes there; with nothing it looks about, a few seconds to each place,
## so a body that stands is never frozen. Subclasses read turn and calm and share
## them out over neck, head or eyes.
##
## The places it picks follow from its clock alone, so every frame rate sees the
## same. Give each mob its own start_at(), or a pack looks about in step.

## Seconds it looks at one place at least, and how much longer at most.
const SHORTEST_LOOK := 1.6
const EXTRA_LOOK := 2.6
## Share of the whole turn of its neck it uses for looking about.
const WANDER := 0.55
## Seconds in which it comes to rest, and in which it is roused.
const CALM_TIME := 0.9
const ROUSE_TIME := 0.2
## Spreads the places it picks: two steps of low-discrepancy sequences.
const YAW_STEP := 0.618034
const PITCH_STEP := 0.754878

## Yaw and pitch in degrees from straight ahead: left and up are positive.
var turn := Vector2.ZERO
## 1: stands with nothing to do. 0: walks, strikes, reels or is dead.
var calm: float = 0.0
## 1: has something to look at.
var alert: float = 0.0
## Seconds of its life, for breathing, tail flicks and the like.
var time: float = 0.0

var _spring := DampedSpring.new()
var _looks: int = 0
var _look_ends: float = SHORTEST_LOOK


## Its own place in time, so that no two mobs move alike.
func start_at(seconds: float) -> void:
	time = seconds
	_looks = floori(seconds)
	_look_ends = seconds + SHORTEST_LOOK


func reset() -> void:
	turn = Vector2.ZERO
	calm = 0.0
	alert = 0.0
	_spring.reset()


## at: what it looks at, in its own frame, or Vector3.INF. resting: it stands and
## plays no move. free: its head is its own (not dead or staggered).
func advance(
	delta: float, data: CreatureMotionData, at: Vector3, resting: bool, free: bool
) -> void:
	time += delta
	while time >= _look_ends:
		_looks += 1
		_look_ends += SHORTEST_LOOK + EXTRA_LOOK * fposmod(_looks * PITCH_STEP, 1.0)
	var sees := at.is_finite()
	calm = move_toward(calm, float(resting), delta / (CALM_TIME if resting else ROUSE_TIME))
	alert = move_toward(alert, float(sees), delta / ROUSE_TIME)
	var wanted := Vector2.ZERO
	if free and sees:
		wanted = aim(at - data.look_from, data.most_look)
	elif free:
		wanted = _wander() * data.most_look * smoothstep(0.0, 1.0, calm)
	var pace := lerpf(data.wander_frequency, data.look_frequency, alert)
	var eased := _spring.step(Vector3(wanted.x, wanted.y, 0.0), pace, 0.9, delta)
	turn = Vector2(eased.x, eased.y)


## Yaw and pitch in degrees toward a point, as far as the neck turns. What is
## behind it is out of its sight: the further round, the less it tries.
static func aim(way: Vector3, most: Vector2) -> Vector2:
	var flat := Vector2(way.x, way.z).length()
	if flat < 0.05:
		return Vector2.ZERO
	var yaw := rad_to_deg(atan2(-way.x, -way.z))
	var pitch := rad_to_deg(atan2(way.y, flat))
	var behind := smoothstep(120.0, 175.0, absf(yaw))
	return Vector2(clampf(yaw, -most.x, most.x) * (1.0 - behind), clampf(pitch, -most.y, most.y))


func _wander() -> Vector2:
	var yaw := 2.0 * fposmod(_looks * YAW_STEP, 1.0) - 1.0
	var pitch := 2.0 * fposmod(_looks * PITCH_STEP, 1.0) - 1.0
	return Vector2(yaw, pitch * 0.6 - 0.2) * WANDER

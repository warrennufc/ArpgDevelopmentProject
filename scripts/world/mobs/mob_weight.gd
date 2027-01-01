class_name MobWeight
extends RefCounted
## How a mob's body gathers speed, turns and comes to rest (spec 0007, "Weight").
##
## The mob says where it wants to go; this says how fast its body can. It also knows
## where a moving body will stand once it stops, so a mob can begin to stop early and
## lay its warning circle from there.

## A body that got less than this share of its step is held by something.
const HELD := 0.1
## Metres a second it still pushes with then. Once free it gathers speed from here.
const PUSHES := 0.5

## All in metres and seconds.
var speed_up: float = 14.0
var stop_brake: float = 35.0
## A big creature slows down at this rate as it comes near, to reach its target at no
## more than arrive_speed.
var slow_down: float = 12.0
var arrive_speed: float = 2.0
## Degrees off its nose up to which a hoofed animal has full speed, and from which on
## it has none.
var full_speed_within: float = 30.0
var no_speed_from: float = 90.0
## Its speed now as a share of its usual speed. A slowed body also gathers speed more
## slowly.
var haste: float = 1.0

## Walking velocity on the ground, without pushes.
var velocity := Vector3.ZERO
## What the body really did on the last tick: a wall or another mob may hold it.
var moved := Vector3.ZERO


## One tick along a way, toward a speed.
func walk(way: Vector3, speed: float, brake: float, delta: float) -> void:
	_lose_speed_if_held()
	var now := velocity.length()
	velocity = way * move_toward(now, speed, (speed_up * haste if speed > now else brake) * delta)


## One tick toward a velocity in any direction, for a body with no front. Turning back
## costs it its speed first.
func drift(wanted: Vector3, delta: float) -> void:
	_lose_speed_if_held()
	var gains := wanted.dot(velocity.normalized()) >= velocity.length()
	velocity = velocity.move_toward(wanted, (speed_up * haste if gains else slow_down) * delta)


## One tick of coming to rest.
func stop(delta: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, stop_brake * delta)


## Stands at once: a hit, a push or a freeze took its speed away.
func halt() -> void:
	velocity = Vector3.ZERO


## Goes on from what the body really did, before it stops for a wind-up: one that is
## held has nothing to glide with.
func take_real_speed() -> void:
	velocity = _real()


## From where it is to where it will stand if it stops from this tick on. Counted in
## ticks, as stop() does it, so a body that is already stopping aims at one place.
func glide(delta: float) -> Vector3:
	var real := _real()
	var less := stop_brake * delta
	if less <= 0.0:
		return Vector3.ZERO
	var steps := floorf(real.length() / less)
	var way := (steps * real.length() - less * steps * (steps + 1.0) / 2.0) * delta
	return real.normalized() * way


## Metres nearer to its target it will stand than it is now. Nothing for a body that
## walks round it.
func closes_in(delta: float, from: Vector3, target: Vector3) -> float:
	if moved == Vector3.ZERO or velocity == Vector3.ZERO:
		# Most of a crowd stands, and a crowd must stay cheap.
		return 0.0
	var now := Vector2(target.x - from.x, target.z - from.z)
	var way := glide(delta)
	return maxf(now.length() - (now - Vector2(way.x, way.z)).length(), 0.0)


## Fastest it may go on this tick, this many metres before the place where it strikes.
func approach_speed(room: float, delta: float) -> float:
	# Looks a tick ahead, or it would always brake a tick late.
	var stops := arrive_speed * arrive_speed / (2.0 * stop_brake) + velocity.length() * delta
	var left := maxf(room - stops, 0.0)
	return sqrt(arrive_speed * arrive_speed + 2.0 * slow_down * left)


## Share of its speed an animal with a front has with its target this far off its
## nose, in radians.
func nose_share(off: float) -> float:
	return clampf(inverse_lerp(no_speed_from, full_speed_within, rad_to_deg(absf(off))), 0.0, 1.0)


func _lose_speed_if_held() -> void:
	if moved.length_squared() < velocity.length_squared() * HELD * HELD:
		velocity = velocity.limit_length(PUSHES)


func _real() -> Vector3:
	return moved.normalized() * minf(moved.length(), velocity.length())

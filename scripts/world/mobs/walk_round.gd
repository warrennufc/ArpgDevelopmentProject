class_name WalkRound
extends RefCounted
## Finds one mob's way to its target past the other mobs (spec 0007, rule 5). When
## one stands in its path it circles the target at the distance it has, until the
## path is free, so a pack surrounds him and doesn't queue.

const LEFT := 1.0
const RIGHT := -1.0
## Side sums smaller than this are a tie, and a tie goes left.
const TIE := 0.001

## Metres between two edges at which another mob is in the way.
var block_gap: float = 0.3
## Degrees off its path within which another mob is in the way.
var block_degrees: float = 70.0
## Circling and moved less than this many metres in this many seconds: it is
## stuck, and tries the other way round.
var stuck_distance: float = 0.6
var stuck_time: float = 1.0
## After this many seconds with its path free it forgets which way round it went.
## Sooner, a gap too narrow for it would send it back and forth in front of it.
var keep_side_time: float = 0.5
## Fastest it bends its way, in degrees a second. At the edge of another mob the
## path is free on one tick and not on the next, and it would zigzag.
var bend_speed: float = 600.0

## The way round it goes now: LEFT or RIGHT as it sees it, 0 for straight on.
var side := 0.0
var _free_for := 0.0
## The way it walked last, or zero when it stood.
var _heading := Vector3.ZERO
var _stuck_for := 0.0
var _stuck_at := Vector3.ZERO


## It stands: the next step may go any way.
func stop() -> void:
	side = 0.0
	_heading = Vector3.ZERO


## Direction to walk in this tick, on the ground, for a mob at from.
func way(
	delta: float, from: Vector3, goal: Vector3, radius: float, others: Array[Node3D]
) -> Vector3:
	var wanted := _wanted(delta, from, goal, radius, others)
	if _heading == Vector3.ZERO:
		_heading = wanted
	var turn := _heading.signed_angle_to(wanted, Vector3.UP)
	var most := deg_to_rad(bend_speed) * delta
	_heading = _heading.rotated(Vector3.UP, clampf(turn, -most, most))
	return _heading


func _wanted(
	delta: float, from: Vector3, goal: Vector3, radius: float, others: Array[Node3D]
) -> Vector3:
	var ahead := Player.direction_to_target(from, goal, 0.0)
	var blocked := false
	# How far those in the way stand to the left of the path, all together.
	var lean := 0.0
	for other in others:
		var to := other.global_position - from
		to.y = 0.0
		if to.length() - radius - MeleeAim.radius_of(other) >= block_gap:
			continue
		var toward := to.normalized()
		if toward.dot(ahead) > cos(deg_to_rad(block_degrees)):
			blocked = true
			lean += toward.dot(_left_of(ahead))
	if not blocked:
		_free_for += delta
		if _free_for >= keep_side_time:
			side = 0.0
		return ahead
	_free_for = 0.0
	if side == 0.0:
		side = RIGHT if lean > TIE else LEFT
		_start_watch(from)
	_stuck_for += delta
	if MeleeChaser.planar_distance(from, _stuck_at) >= stuck_distance:
		_start_watch(from)
	elif _stuck_for >= stuck_time:
		side = -side
		_start_watch(from)
	return _left_of(ahead) * side


func _start_watch(from: Vector3) -> void:
	_stuck_for = 0.0
	_stuck_at = from


static func _left_of(ahead: Vector3) -> Vector3:
	return Vector3(ahead.z, 0.0, -ahead.x)

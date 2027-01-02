class_name SolidRound
extends RefCounted
## Finds one mob's way to its target past what is solid: a post, a tree, a rock, a wall
## (spec 0007, "Ways round"). The zone's navigation map gives the long way, and the mob
## feels ahead with its own body and walks along what it meets.
##
## Other mobs are the business of [WalkRound], its speed that of [MobWeight].

const LEFT := 1.0
const RIGHT := -1.0
## A face turned less than this to one side is a tie, and a tie goes left.
const TIE := 0.001
const WORLD := 1
## It feels ahead on one tick of so many, and goes on the same way between. A crowd
## takes turns at it.
const TURNS := 3
## Metres beyond its reach that a target it can't see counts as.
const BEYOND := 0.01
## Metres above the ground at which it feels once something low holds it.
const LOW := 0.02
## Metres from the map at which it stands on ground that has none.
const OFF_MAP := 2.0

var data: SolidRoundData = preload("res://data/enemies/ways_round.tres")
## The way round it goes now: LEFT or RIGHT as it sees it, 0 for straight on.
var side := 0.0
## Level direction away from the face it walks along, or zero while its way is free.
var _face := Vector3.ZERO
var _free_for := 0.0
var _held_for := 0.0
## It feels along the ground, for something too low to meet otherwise that holds it.
var _low := false
## The map's way to the target, and which of its corners comes next.
var _path := PackedVector3Array()
var _next := 1
var _ask_in := 0.0
## The corner it makes for now, if its way turns off before the target.
var _corner := Vector3.ZERO
var _turns_off := false
## Ticks until it thinks again, and seconds since it last did. Below 0: it has never
## walked.
var _think_in := -1
var _since := 0.0
var _feeler := PhysicsShapeQueryParameters3D.new()
## Where its body's shape is, from its feet.
var _shape_at := Transform3D.IDENTITY


## Ground distance to a target as the brain should count it: beyond reach while a wall
## or a post hides it, so it walks on round instead of striking at the post.
static func distance_in_sight(body: Node3D, target: Node3D, distance: float, reach: float) -> float:
	if distance > reach or MeleeChaser.no_wall_between(body, target):
		return distance
	return reach + BEYOND


## It has got there: next time it may go any way.
func forget() -> void:
	side = 0.0
	_face = Vector3.ZERO
	_held_for = 0.0
	_low = false
	_turns_off = false
	_path.clear()


## Direction to walk in this tick, on the ground. Zero when it stands on its goal.
## [param speed] is what the body really did on the last tick.
func way(body: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> Vector3:
	if _think_in < 0:
		_get_ready(body)
	_since += delta
	if _think_in == 0:
		_think_in = TURNS
		_think(body, goal, speed, _since)
		_since = 0.0
	_think_in -= 1
	if _face != Vector3.ZERO:
		return _left_of(-_face) * side
	return Player.direction_to_target(body.global_position, _corner if _turns_off else goal, 0.0)


## Looks where to go, for as long as it takes until its next turn.
func _think(body: CharacterBody3D, goal: Vector3, speed: float, time: float) -> void:
	_ask_in -= time
	if _ask_in <= 0.0:
		_ask_in += data.ask_every
		_ask_the_map(body, goal)
	var at := body.global_position
	while _next < _path.size() - 1 and _is_at(at, _path[_next]):
		_next += 1
	# The map may end before the goal, so its own last point doesn't count.
	_turns_off = _next < _path.size() - 1
	if _turns_off:
		_corner = _path[_next]
	var ahead := Player.direction_to_target(at, _corner if _turns_off else goal, 0.0)
	_face = _feel(body, ahead, minf(data.feel_ahead, MeleeChaser.planar_distance(at, goal)))
	_held_for = _held_for + time if speed < data.held_speed else 0.0
	var held := _held_for >= data.held_time
	if held:
		_held_for = 0.0
	if _face == Vector3.ZERO:
		_low = _low or _held_for >= data.low_after
		_free_for += time
		if _free_for >= data.keep_side_time and not held:
			side = 0.0
			_low = _low and speed < data.held_speed
		return
	_free_for = 0.0
	if side == 0.0:
		side = RIGHT if _face.dot(_left_of(ahead)) < -TIE else LEFT
	elif held:
		side = -side


func _is_at(at: Vector3, corner: Vector3) -> bool:
	return MeleeChaser.planar_distance(at, corner) <= data.corner_near


func _ask_the_map(body: Node3D, goal: Vector3) -> void:
	_next = 1
	_path.clear()
	var map := body.get_world_3d().navigation_map
	# Not ready before its first sync, and then it only logs an error.
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return
	var at := body.global_position
	var path := NavigationServer3D.map_get_path(map, at, goal, true)
	if not path.is_empty() and MeleeChaser.planar_distance(at, path[0]) <= OFF_MAP:
		_path = path


## Level normal of what its body would meet on its way, or zero. The ground, and
## whatever it can walk up, doesn't count.
func _feel(body: CharacterBody3D, ahead: Vector3, far: float) -> Vector3:
	var from := body.global_transform * _shape_at
	from.origin.y += LOW if _low else data.feel_lift
	_feeler.transform = from
	_feeler.motion = ahead * far
	var space := body.get_world_3d().direct_space_state
	var meets: float = space.cast_motion(_feeler)[1]
	if meets >= 1.0:
		return Vector3.ZERO
	from.origin += ahead * far * meets
	_feeler.transform = from
	var touch := space.get_rest_info(_feeler)
	if touch.is_empty():
		return Vector3.ZERO
	var normal: Vector3 = touch["normal"]
	if normal.angle_to(Vector3.UP) <= body.floor_max_angle:
		return Vector3.ZERO
	normal.y = 0.0
	# It may touch something beside or behind it that is not in its way.
	return normal.normalized() if normal.dot(ahead) < 0.0 else Vector3.ZERO


func _get_ready(body: CharacterBody3D) -> void:
	var owner_id := body.get_shape_owners()[0]
	_feeler.shape = body.shape_owner_get_shape(owner_id, 0)
	_shape_at = body.shape_owner_get_transform(owner_id)
	_feeler.collision_mask = WORLD
	# A crowd spreads its work over the ticks. The place tells who goes when, not
	# chance: the same fight must play the same way twice.
	var at := (body.global_position * 100.0).round()
	var lot := absi(hash(Vector2i(int(at.x), int(at.z))))
	_think_in = lot % TURNS
	_ask_in = data.ask_every * float(lot % 97) / 97.0


static func _left_of(ahead: Vector3) -> Vector3:
	return Vector3(ahead.z, 0.0, -ahead.x)

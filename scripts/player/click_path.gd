class_name ClickPath
extends RefCounted
## The way round corners to the point the hero was sent to (spec 0001, "Click to
## move finds its way"), from the zone's navigation map. It only says where to
## head and how far it is; [Player] moves him. Numbers are exports on [Player].

## He holds on to a corner he has passed until he is this far from it, so that
## swinging wide never turns him back. Metres.
const LET_GO := 1.0
## Two asks mean the same corner when they put it this close together. Metres.
const SAME := 0.1
## Once on the map, he may be this far off it before he first walks back. Metres.
## A hero who slides along a wall is up to 0.35 m off.
const OFF_MAP := 0.5
## Points this close to the line between their neighbours are no corners. Metres.
const STRAIGHT := 0.01
## Off the map with a wall before its nearest point, he looks this far round for a
## point with none, in steps of a metre. Metres.
const LOOK_ROUND := 4
const LOOKS := 16

## He got no nearer, so he stands until something changes.
var gave_up := false

var _hero: Player
## Where he was sent, and the nearest point of the map to it.
var _point := Vector3.ZERO
var _goal := Vector3.ZERO
## The goal is an enemy: he goes on to it past the map's edge.
var _to_enemy := false
## The button is held: no long way round.
var _no_detour := false
## From where he was asked for, by every corner, to the end.
var _way := PackedVector3Array()
## The point of the way he is heading for.
var _next := 1
## The way ends at the goal and not at the nearest point he can get to.
var _reaches := true
## He runs straight at a cursor that is far away on foot.
var _straight := false
var _asked_for := Vector3.ZERO
var _since_ask := 0.0
## The last corner he passed, and where he headed from there.
var _passed := Vector3.INF
var _passed_to := Vector3.INF
## Where the way ended that stopped short of the goal. The map may answer with
## another end, just as near, at every ask.
var _short_end := Vector3.INF

## Metres that were left when last looked, to count only his own steps.
var _left := 0.0
var _gain := 0.0
var _least_gain := 0.0
var _since_gain := 0.0
## The same over twice the time, for a hero sent to and fro.
var _net_gain := 0.0
var _net_time := 0.0
var _gave_up_at := Vector3.ZERO


func _init(hero: Player) -> void:
	_hero = hero


## Forgets the way and everything about it.
func clear() -> void:
	_way.clear()
	_passed = Vector3.INF
	_short_end = Vector3.INF
	_straight = false
	_count_afresh()


## Whether a live level answers for the walkable ground nearest to this point.
static func has_map(node: Node3D, point: Vector3) -> bool:
	if not node.is_inside_tree():
		return false
	var map := node.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var region := NavigationServer3D.map_get_closest_point_owner(map, point)
	return Player.is_live_region(map, region)


## Sends him to a point: a new order, or the old one whose goal may have moved.
## False while he has given up on it.
func lead(point: Vector3, fresh: bool, to_enemy := false, no_detour := false) -> bool:
	if fresh:
		clear()
	_count_steps()
	_point = point
	_goal = _hero.reachable_point(point)
	_to_enemy = to_enemy
	_no_detour = no_detour
	if _way.is_empty() or _flat(_goal - _asked_for).length() > _hero.path_ask_moved:
		_ask()
	elif _to_enemy:
		_way[-1] = _point
	elif _reaches or _straight:
		_way[-1] = _goal
	_left = left()
	if gave_up and (_flat(_goal - _gave_up_at).length() >= _hero.retry_moved or _is_free()):
		_count_afresh()
	return not gave_up


## Something else than his own steps moved him, such as a dodge: that is neither
## ground won nor lost, and his next step asks for the way from where he is now.
func carried() -> void:
	_left = left()
	_count_afresh()
	_since_ask = INF


## One tick of walking: asks the map again when it is time, and sees whether he
## gets anywhere. False when he doesn't and should stand.
func walk(delta: float) -> bool:
	_count_steps()
	_since_ask += delta
	if _since_ask >= _hero.path_ask_time - 0.001:
		_ask()
		_left = left()
	if _is_stuck(delta):
		gave_up = true
		_gave_up_at = _goal
	return not gave_up


## True when his steps bring him no nearer. The turn of a hero who still runs the
## other way is forgiven once, and only if he then gains ground.
func _is_stuck(delta: float) -> bool:
	_since_gain += delta
	_net_time += delta
	if _gain - _least_gain >= _hero.stuck_distance:
		_least_gain = _gain
		_since_gain = 0.0
	if _net_time >= _hero.stuck_time * 2.0 - 0.001:
		if _gain - _net_gain < _hero.stuck_distance:
			return true
		_net_gain = _gain
		_net_time = 0.0
	return _since_gain >= _hero.stuck_time - 0.001


## Unit direction on the ground to the next corner or the end, ZERO once there.
func direction() -> Vector3:
	_step_on()
	var at := _hero.global_position
	if _next < _way.size() - 1:
		return Player.direction_to_target(at, _way[_next], 0.0)
	return Player.direction_to_target(at, end(), _hero.arrive_distance)


## Metres left along the way.
func left() -> float:
	_step_on()
	if _way.is_empty():
		return 0.0
	var metres := _flat(_way[_next] - _hero.global_position).length()
	for i in range(_next, _way.size() - 1):
		metres += _flat(_way[i + 1] - _way[i]).length()
	return metres


## Where he will stop, at the height he stands.
func end() -> Vector3:
	var at := _hero.global_position
	return Vector3(_way[-1].x, at.y, _way[-1].z) if not _way.is_empty() else at


func _ask() -> void:
	var at := _hero.global_position
	# A new order may begin far off the map. Later he only brushes along its edge.
	var slack := _hero.corner_distance if _way.is_empty() else OFF_MAP
	if _flat(_goal - _asked_for).length() > _hero.path_ask_moved:
		_short_end = Vector3.INF
	_asked_for = _goal
	_since_ask = 0.0
	_next = 1
	_reaches = true
	_straight = false
	_way = PackedVector3Array([at, _goal])
	var found := _from_map(at, slack)
	if found.size() >= 2:
		if _reaches and not _to_enemy:
			found[-1] = _goal
		if _flat(found[0] - at).length() > slack:
			found.insert(0, at)
		else:
			found[0] = at
		_way = _corners(found)
	if _to_enemy:
		if _flat(_point - _way[-1]).length() < _hero.corner_distance:
			_way[-1] = _point
		else:
			_way.append(_point)
	elif _no_detour and left() > _longest_held(at):
		_straight = true
		_way = PackedVector3Array([at, _goal])
		_next = 1


func _longest_held(at: Vector3) -> float:
	return _flat(_way[-1] - at).length() * _hero.detour_times + _hero.detour_metres


## The map's way to the goal, by every corner. Empty without a live map.
func _from_map(at: Vector3, slack: float) -> PackedVector3Array:
	if not has_map(_hero, _goal):
		return PackedVector3Array()
	var map := _hero.get_world_3d().navigation_map
	var from := _way_onto(map, at, slack, _goal)
	var to := _goal
	if _to_enemy:
		to = _way_onto(map, _point, _hero.corner_distance, at)
	var found := NavigationServer3D.map_get_path(map, from, to, true)
	_reaches = not found.is_empty() and _flat(found[-1] - to).length() < SAME
	if _reaches or found.is_empty():
		return found
	if _short_end.is_finite():
		var same_end := NavigationServer3D.map_get_path(map, from, _short_end, true)
		if not same_end.is_empty() and _flat(same_end[-1] - _short_end).length() < SAME:
			return same_end
	_short_end = found[-1]
	return found


## The point of the map nearest to a spot. When the spot is farther off it than
## slack and a wall stands between, the one without a wall nearest to toward.
func _way_onto(map: RID, spot: Vector3, slack: float, toward: Vector3) -> Vector3:
	var near := NavigationServer3D.map_get_closest_point(map, spot)
	if _flat(near - spot).length() <= slack or _is_open(spot, near):
		return near
	for metres in range(1, LOOK_ROUND + 1):
		var best := Vector3.INF
		for i in LOOKS:
			var there := spot + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / LOOKS) * metres
			if best.distance_to(toward) <= there.distance_to(toward):
				continue
			var on_map := NavigationServer3D.map_get_closest_point(map, there)
			if _flat(on_map - there).length() < SAME and _is_open(spot, on_map):
				best = on_map
		if best.is_finite():
			return best
	return near


## No wall between two spots on the ground, at chest height.
func _is_open(from: Vector3, to: Vector3) -> bool:
	var chest := Vector3.UP * MeleeChaser.CHEST
	var look := PhysicsRayQueryParameters3D.create(from + chest, to + chest, MeleeChaser.WALLS)
	return _hero.get_world_3d().direct_space_state.intersect_ray(look).is_empty()


## Puts the corners he is done with behind him.
func _step_on() -> void:
	var at := _hero.global_position
	while _next < _way.size() - 1:
		var corner := _way[_next]
		var gap := _flat(corner - at).length()
		var known := (
			gap < LET_GO
			and _flat(corner - _passed).length() < SAME
			and _flat(_way[_next + 1] - _passed_to).length() < LET_GO
		)
		if gap >= _hero.corner_distance and not known and not _is_past(at, gap):
			return
		_passed = corner
		_passed_to = _way[_next + 1]
		_next += 1


## True when he ran past the next corner without coming near it: he is over the
## line that halves its bend.
func _is_past(at: Vector3, gap: float) -> bool:
	var corner := _way[_next]
	var into := _flat(corner - _way[_next - 1]).normalized()
	var out := _flat(_way[_next + 1] - corner).normalized()
	return gap < LET_GO and _flat(at - corner).dot(into + out) > 0.0


## Adds up how far his own steps brought him since the last look. A goal that
## moves is no step of his.
func _count_steps() -> void:
	if _way.is_empty():
		return
	var now := left()
	_gain += _left - now
	_left = now
	_least_gain = minf(_least_gain, _gain)


func _count_afresh() -> void:
	gave_up = false
	_gain = 0.0
	_least_gain = 0.0
	_since_gain = 0.0
	_net_gain = 0.0
	_net_time = 0.0


## Whether nothing stands right in front of him any more.
func _is_free() -> bool:
	var ahead := direction() * _hero.stuck_distance
	var from := _hero.global_transform.translated(Vector3.UP * 0.05)
	return ahead != Vector3.ZERO and not _hero.test_move(from, ahead)


## The way without the points where it runs on straight: the map adds one
## wherever it crosses from one of its polygons to the next.
static func _corners(way: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([way[0]])
	for i in range(1, way.size() - 1):
		var along := _flat(way[i + 1] - out[-1])
		var to := _flat(way[i] - out[-1])
		var nearest := Geometry3D.get_closest_point_to_segment(to, Vector3.ZERO, along)
		if to.distance_to(nearest) > STRAIGHT:
			out.append(way[i])
	out.append(way[-1])
	return out


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

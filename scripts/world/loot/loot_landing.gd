class_name LootLanding
extends RefCounted
## Finds where a thing that fell from a body comes to rest (spec 0010, rule 2): close to
## the body, clear of what lies there already, and only where the hero can walk to from
## where he stands. A pool, a crag, the far side of a wall or the foot of a drop don't count.
##
## The walking map answers the long question once, from the body to the hero. Each spot then
## only needs the few metres back to the body, which keeps a whole pack's death cheap.

const WORLD := 1
## Random spots tried in each of the two widths before the whole width is combed through.
const TRIES := 14
## Metres between two rings, and between two spots on one, when it is combed through.
const COMB := 0.4
## Metres above and below the walking map in which the ground itself is looked for.
const ABOVE := 1.5
const BELOW := 1.0
## The ground may lie this far from the walking map, which cuts corners. Higher up is the
## top of a rock.
const OFF_MAP := 0.35
## How far beside the map a spot may fall and still be on it.
const BESIDE := 0.1
## Steeper ground than this (the height of its normal) is a wall.
const LEVEL_ENOUGH := 0.64
## Half the width of the room a thing needs above the ground, and how high that is looked at.
const ROOM := 0.2
const ROOM_AT := 0.45
## Longest walk from a spot back to the body, and from the body to the hero beyond three
## times the straight line. Farther round than that is the other side of something.
const WAY_BACK := 5.0
const DETOUR := 20.0

## Spots looked at so far. [GroundLoot] sets it back on each tick and stops at its limit.
var tries := 0

var _numbers: Dictionary
var _apart_squared := 0.0
var _space: PhysicsDirectSpaceState3D
var _map: RID
var _has_map := false
var _ray := PhysicsRayQueryParameters3D.new()
var _room := PhysicsShapeQueryParameters3D.new()
var _ask := NavigationPathQueryParameters3D.new()
var _answer := NavigationPathQueryResult3D.new()
## The body's place on the map and whether the hero can walk there, for the next thing
## that falls from the same body.
var _body := Vector3.INF
var _hero := Vector3.INF
var _from := Vector3.ZERO
var _tick := -1


func _init(ground_numbers: Dictionary) -> void:
	_numbers = ground_numbers
	_apart_squared = float(_numbers["apart_m"]) ** 2
	_ray.collision_mask = WORLD
	var ball := SphereShape3D.new()
	ball.radius = ROOM
	_room.shape = ball
	_room.collision_mask = WORLD
	_ask.simplify_path = false
	_ask.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_NONE


## Where something from a body at [param body] lands for a hero at [param hero].
## [param taken] are the spots of what lies or flies already. Call it in a physics tick.
func spot(
	world: World3D,
	body: Vector3,
	hero: Vector3,
	taken: PackedVector3Array,
	rng: RandomNumberGenerator
) -> Vector3:
	_space = world.direct_space_state
	_map = world.navigation_map
	_start_from(body, hero)
	var near: float = _numbers["nearest_m"]
	var far: float = _numbers["farthest_m"]
	var full: float = _numbers["farthest_when_full_m"]
	var in_reach := _within(taken, body, full + float(_numbers["apart_m"]))
	for width: Vector2 in [Vector2(near, far), Vector2(far, full)]:
		for i in TRIES:
			var at := body + _flat(rng.randf() * TAU) * rng.randf_range(width.x, width.y)
			var found := _stand(at, in_reach)
			if found != Vector3.INF:
				return found
		var combed := _comb(body, width.x, width.y, in_reach, rng.randf() * TAU)
		if combed != Vector3.INF:
			return combed
	# Nothing round the body: the nearest free spot to the hero himself.
	_from = _on_map(hero)
	in_reach = _within(taken, hero, full + float(_numbers["apart_m"]))
	var at_feet := _comb(hero, 0.0, full, in_reach, 0.0)
	return at_feet if at_feet != Vector3.INF else hero


## Notes where on the map spots are asked from: the body, if the hero can walk there.
func _start_from(body: Vector3, hero: Vector3) -> void:
	var tick := Engine.get_physics_frames()
	if tick == _tick and body == _body and hero == _hero:
		return
	_tick = tick
	_body = body
	_hero = hero
	_has_map = NavigationServer3D.map_get_iteration_id(_map) > 0
	if _has_map:
		var region := NavigationServer3D.map_get_closest_point_owner(_map, hero)
		_has_map = Player.is_live_region(_map, region)
	_from = body
	if not _has_map:
		return
	var home := _on_map(hero)
	_from = _on_map(body)
	if not _walks(home, _from, home.distance_to(_from) * 3.0 + DETOUR):
		_from = home


func _on_map(at: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_map, at) if _has_map else at


## The first good spot from the inside out, ring by ring.
func _comb(
	middle: Vector3, near: float, far: float, taken: PackedVector2Array, turn: float
) -> Vector3:
	var out := near
	while out <= far + 0.001:
		var spots := maxi(ceili(TAU * out / COMB), 1)
		for i in spots:
			var found := _stand(middle + _flat(turn + TAU * i / spots) * out, taken)
			if found != Vector3.INF:
				return found
		out += COMB
	return Vector3.INF


## The ground at a spot, or INF when nothing may come to rest there. Cheapest question first.
func _stand(at: Vector3, taken: PackedVector2Array) -> Vector3:
	tries += 1
	var flat := Vector2(at.x, at.z)
	for other in taken:
		if flat.distance_squared_to(other) < _apart_squared:
			return Vector3.INF
	var level := _level_at(at)
	if level == Vector3.INF:
		return Vector3.INF
	_ray.from = Vector3(at.x, level.y + ABOVE, at.z)
	_ray.to = Vector3(at.x, level.y - BELOW, at.z)
	var ground := _space.intersect_ray(_ray)
	if ground.is_empty() or ground["normal"].y < LEVEL_ENOUGH:
		return Vector3.INF
	var found: Vector3 = ground["position"]
	_room.transform.origin = found + Vector3.UP * ROOM_AT
	var fits := absf(found.y - level.y) <= OFF_MAP and _space.intersect_shape(_room, 1).is_empty()
	if fits and _has_map:
		fits = _walks(level, _from, level.distance_to(_from) + WAY_BACK)
	return found if fits else Vector3.INF


## The walking map over or under a spot, the spot itself without a map, or INF beside it.
func _level_at(at: Vector3) -> Vector3:
	if not _has_map:
		return at
	var level := NavigationServer3D.map_get_closest_point_to_segment(
		_map, at + Vector3.UP * ABOVE, at + Vector3.DOWN * BELOW, true
	)
	var beside := Vector2(level.x - at.x, level.z - at.z).length() > BESIDE
	return Vector3.INF if beside else level


## True when the map leads from one point on it to another in no more than so many metres.
func _walks(from: Vector3, to: Vector3, longest: float) -> bool:
	_ask.map = _map
	_ask.start_position = from
	_ask.target_position = to
	_ask.path_search_max_distance = longest
	NavigationServer3D.query_path(_ask, _answer)
	var way := _answer.path
	return (
		not way.is_empty() and way[-1].distance_to(to) <= BESIDE and _answer.path_length <= longest
	)


## The spots near enough to matter, seen from above.
static func _within(spots: PackedVector3Array, middle: Vector3, far: float) -> PackedVector2Array:
	var near := PackedVector2Array()
	for at in spots:
		if Vector2(at.x - middle.x, at.z - middle.z).length_squared() < far * far:
			near.append(Vector2(at.x, at.z))
	return near


static func _flat(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))

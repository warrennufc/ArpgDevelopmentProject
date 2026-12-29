class_name DodgeRoom
extends RefCounted
## Room for a dodge among solid bodies (spec 0006, rules 4 to 6): which enemies
## the hero passes, where the dodge may end so that it never ends inside one, and
## the step out when something still left them overlapping. Never moves an enemy.

## Metres left between two bodies that "just touch".
const GAP := 0.005
const EPSILON := 0.0001
## The wall check starts this far up, so the ground underfoot is not a wall.
const LIFT := 0.05
## Ends this close to walkable ground count: it stops short of walls and edges.
const GROUND_SLACK := 0.3
## Directions tried for a way out, besides straight away from each enemy.
const WAYS_OUT := 24
## Metres an enemy must stand inside the hero before it is more than a touch.
const INSIDE := 0.1
## Metres up or down within which an enemy stands beside him, not above or below.
const BESIDE := 1.5

var _hero: Player
var _hero_radius := 0.4
## Bodies the hero and they ignore each other with, until they stand apart.
var _passing: Array[PhysicsBody3D] = []


func _init(hero: Player) -> void:
	_hero = hero
	var shape := hero.get_node(^"CollisionShape3D") as CollisionShape3D
	_hero_radius = (shape.shape as CapsuleShape3D).radius


## Lets the hero and every mob up to this body radius through each other. Both
## must ignore the other: a mob that still collides is carried along by the hero.
func pass_through(mobs: Array[Node3D], radius_max: float) -> void:
	for mob in mobs:
		var body := mob as PhysicsBody3D
		if body == null or body in _passing or MeleeAim.radius_of(mob) > radius_max:
			continue
		_hero.add_collision_exception_with(body)
		body.add_collision_exception_with(_hero)
		body.tree_exiting.connect(_let_go.bind(body))
		_passing.append(body)


## Lets the hero and any enemy that stands inside him through each other, whatever
## put it there: a spawn, a push, a fall. Two solid bodies in one place are thrown
## apart by the physics, up into the air or across the map (#123). These step apart
## instead (step_out), and are solid again once they do (close_behind).
func make_room() -> void:
	var here := _hero.global_position
	for mob in MobCrowd.of(_hero.get_tree()).within(here, _hero_radius):
		if absf(mob.global_position.y - here.y) < BESIDE and _overlap(mob) > INSIDE:
			pass_through([mob], INF)


## Makes each body solid again once it stands clear of the hero. Call it before
## the hero moves: enemies still see last tick's place, and would be shoved by it.
func close_behind() -> void:
	for body: PhysicsBody3D in _passing.duplicate():
		if _overlap(body) <= GAP + EPSILON:
			_let_go(body)


## The shortest way out of the enemies the hero stands in, at most this many
## metres. ZERO when nothing is open, so he never walks on the spot.
func step_out(metres: float) -> Vector3:
	var ways: Array[Vector3] = []
	for body in _passing:
		if MeleeAim.is_alive(body) and _overlap(body) > EPSILON:
			ways.append(_flat(_hero.global_position - body.global_position).normalized())
	if ways.is_empty():
		return Vector3.ZERO
	for i in WAYS_OUT:
		ways.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / WAYS_OUT))
	var steps: Array[Vector3] = []
	for way in ways:
		if way != Vector3.ZERO:
			steps.append(way * _first_clear(_taken_stretches(way)))
	steps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length() < b.length())
	for step in steps:
		var wall := _first_wall(step.normalized(), step.length())
		if wall == null or _is_floor(wall):
			return step.limit_length(metres)
	return Vector3.ZERO


func _let_go(body: PhysicsBody3D) -> void:
	_hero.remove_collision_exception_with(body)
	body.remove_collision_exception_with(_hero)
	body.tree_exiting.disconnect(_let_go)
	_passing.erase(body)


## How far a dodge of this many metres should go so that it ends in no enemy it
## passes: longer or shorter, whichever changes it least, else the nearest clear
## spot back, else nowhere.
func clear_distance(direction: Vector3, wanted: float, teleports: bool) -> float:
	var taken := _taken_stretches(direction)
	if taken.is_empty():
		return wanted
	taken.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var longest := longest_way(wanted, taken)
	var from := _hero.global_position
	var path := PackedVector3Array([from, from + direction * longest])
	var free := longest
	var end := wanted
	if teleports:
		path = GroundTravel.path(_hero, direction, longest)
		free = _length(path)
		end = _walkable_metres(path, minf(wanted, free))
	else:
		var wall := _first_wall(direction, longest)
		if wall != null and not _is_floor(wall):
			free = wall.get_travel().length()
			if free < wanted and _slides_along(wall, direction):
				# Nobody knows where the slide ends; step_out() mends it.
				return wanted
		end = minf(wanted, free)
	if not _is_taken(end, taken):
		return wanted
	var best := INF
	for stretch in taken:
		if not _is_taken(end, [stretch]):
			continue
		for spot: float in [stretch.y, stretch.x]:
			var closer := absf(spot - end) < absf(best - end) - EPSILON
			if closer and spot <= free + GAP and _is_good_spot(spot, path, taken):
				best = spot
	if best != INF:
		return best
	best = 0.0
	for stretch in taken:
		if stretch.x > best and stretch.x < end and _is_good_spot(stretch.x, path, taken):
			best = stretch.x
	return best


## The most metres a dodge can grow to: past the enemies at its end and any that
## touch those. Ones further on don't matter, and looking that far costs time.
## The stretches come nearest first.
static func longest_way(wanted: float, taken: Array[Vector2]) -> float:
	var longest := wanted
	for stretch in taken:
		if stretch.x < longest:
			longest = maxf(longest, stretch.y)
	return longest


## Where a Blink of this many metres puts the hero: straight on over the ground,
## however it rises and falls, up to the first wall or the end of walkable ground.
func blink_end(direction: Vector3, metres: float) -> Vector3:
	var path := GroundTravel.path(_hero, direction, metres)
	var length := _length(path)
	var walkable := _walkable_metres(path, length)
	if walkable < length:
		path = GroundTravel.path(_hero, direction, walkable)
	return path[-1]


## This many metres along a path, or fewer: back to the last spot the hero could
## walk on. All of them where he stands off the walkable ground already.
func _walkable_metres(path: PackedVector3Array, metres: float) -> float:
	if _is_walkable(_place_on(path, metres)):
		return metres
	var bad := metres
	for i in range(path.size() - 1, -1, -1):
		var good := _flat(path[i] - path[0]).length()
		if good >= bad:
			continue
		if not _is_walkable(path[i]):
			bad = good
			continue
		while bad - good > GAP:
			var middle := (good + bad) * 0.5
			if _is_walkable(_place_on(path, middle)):
				good = middle
			else:
				bad = middle
		return good
	return metres


static func _length(path: PackedVector3Array) -> float:
	return _flat(path[-1] - path[0]).length()


## The place this many metres (measured flat) along a straight path.
static func _place_on(path: PackedVector3Array, metres: float) -> Vector3:
	for i in range(1, path.size()):
		var before := _flat(path[i - 1] - path[0]).length()
		var after := _flat(path[i] - path[0]).length()
		if metres <= after and after > before:
			return path[i - 1].lerp(path[i], (metres - before) / (after - before))
	return path[-1]


## For each passed enemy near the path, the metres (from, to) at which the hero
## would stand in it.
func _taken_stretches(direction: Vector3) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for body in _passing:
		if not MeleeAim.is_alive(body):
			continue
		var to := _flat(body.global_position - _hero.global_position)
		var along := to.dot(direction)
		var aside := (to - direction * along).length()
		var reach := _touching(body)
		if aside < reach:
			var half := sqrt(reach * reach - aside * aside)
			found.append(Vector2(along - half, along + half))
	return found


static func _is_taken(at: float, taken: Array[Vector2]) -> bool:
	for stretch in taken:
		if at > stretch.x + EPSILON and at < stretch.y - EPSILON:
			return true
	return false


## Metres to the first spot on the way that is in none of these stretches.
static func _first_clear(taken: Array[Vector2]) -> float:
	var at := 0.0
	var sorted := taken.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for stretch: Vector2 in sorted:
		if at > stretch.x - EPSILON and at < stretch.y:
			at = stretch.y
	return at


func _is_good_spot(at: float, path: PackedVector3Array, taken: Array[Vector2]) -> bool:
	if at < 0.0 or _is_taken(at, taken):
		return false
	return _is_walkable(_place_on(path, at))


## Whether there is ground to stand on here, up or down a slope too. True where
## the world has no navigation map to ask.
func _is_walkable(spot: Vector3) -> bool:
	return _flat(_walkable_near(spot) - spot).length() <= GROUND_SLACK


## The walkable ground above, below or else nearest to a spot, or the spot itself
## where the world has no navigation map to ask.
func _walkable_near(spot: Vector3) -> Vector3:
	if _hero.reachable_point(spot) == spot:
		return spot
	return NavigationServer3D.map_get_closest_point_to_segment(
		_hero.get_world_3d().navigation_map, spot + Vector3.UP * 3.0, spot + Vector3.DOWN * 3.0
	)


## What first stops the hero's body on a straight way, or null.
func _first_wall(direction: Vector3, metres: float) -> KinematicCollision3D:
	var hit := KinematicCollision3D.new()
	var from := _hero.global_transform.translated(Vector3.UP * LIFT)
	return hit if _hero.test_move(from, direction * metres, hit) else null


func _is_floor(hit: KinematicCollision3D) -> bool:
	return hit.get_normal().angle_to(Vector3.UP) <= _hero.floor_max_angle


## Whether move_and_slide() would carry on along it. Bodies too big to pass stop
## the hero at any angle.
func _slides_along(hit: KinematicCollision3D, direction: Vector3) -> bool:
	if hit.get_collider() is Node and (hit.get_collider() as Node).is_in_group(&"mobs"):
		return false
	return _flat(hit.get_normal()).angle_to(-direction) > _hero.wall_min_slide_angle


## Metres between the two middles when the bodies just touch.
func _touching(body: Node3D) -> float:
	return _hero_radius + MeleeAim.radius_of(body) + GAP


func _overlap(body: Node3D) -> float:
	return _touching(body) - _flat(_hero.global_position - body.global_position).length()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

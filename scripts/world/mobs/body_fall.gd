class_name BodyFall
extends RefCounted
## A killed body thrown along the blow, dropping to the ground and staying there
## (spec 0008, rule 8). Only the picture: it collides with nobody.
##
## It starts from the pose it is in and never tilts back toward upright. The
## ground, and the room to lie down in, are looked at once, when it starts.
## PLACEHOLDER (#12): the flattened capsule; a real body gets a death clip.

## World layer: what stops a body.
const WORLD := 1
## Degrees it turns away from the blow, nearest first, to find room to lie in.
const TURNS := [0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180]
## Metres a body may lie higher or lower at its head than at its feet.
const STEEPEST := 1.7
## Lying down, what it needs free: from this high over the ground, in metres, to
## that high. Lower things it can lie on.
const FREE_FROM := 0.12
const FREE_TO := 0.4
## Metres it may touch what is beside it.
const TOUCH := 0.03
## Farthest it drops when thrown off an edge, in metres.
const DEEPEST := 20.0
## Share of the time until it lies still that the tilting takes: it lands flat.
const TILT_SHARE := 2.0 / 3.0
## Its thickness lying down, as a share of its width standing.
const FLAT := 0.47
const LENGTH := 1.7
## Its height when there is no room to lie anywhere and it slumps on the spot, as a
## share of its height standing.
const HEAP := 0.3

var age := 0.0
## Seconds until it lies still.
var down_seconds: float
## The way it lies along the ground, from its feet to its head. None where it only slumps.
var lies_along := Vector3.ZERO
## Share of its way it slides after it has landed.
var _slide := HitTable.limit(&"throw_slide")
var _throw_time: float
var _hop: float
## Middle of the lower end of the capsule, over the feet.
var _radius: float
var _places: PackedVector3Array
## Metres it drops at the end of the throw, and the second it leaves the ground.
var _drop := 0.0
var _drop_from := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
## From where this fall would start to where the figure really was. It fades out.
var _slip := Vector3.ZERO
var _thick := FLAT
## Facing it died with, and the lean of its body then, as angles.
var _yaw: Basis
var _tilt_from: float
var _way_from: float
var _tilt_to: float
var _turn: float
## How far it rolls to end on its back or its front, never on its side.
var _roll: float
## Straight up from the ground it comes to lie on.
var _ground_up := Vector3.UP


## Plans the whole fall for a body that dies in this pose. The body must collide
## with the world only.
func _init(
	body: CharacterBody3D,
	figure: Node3D,
	way: Vector3,
	metres: float,
	radius: float,
	death: Dictionary
) -> void:
	down_seconds = death["down_seconds"]
	_throw_time = HitTable.limit(&"throw_seconds")
	_radius = radius
	_places = GroundTravel.path(body, way, metres) if metres > 0.0 else [body.global_position]
	_hop = HitTable.limit(&"throw_rise") * MeleeChaser.planar_distance(_places[0], _places[-1])
	_plan_drop(body)

	_yaw = body.global_basis
	var up := figure.global_basis.y.normalized()
	_tilt_from = up.angle_to(Vector3.UP)
	var lies := _find_room(body.get_world_3d().direct_space_state, way)
	lies_along = lies
	if lies == Vector3.ZERO:
		lies = up
		_thick = HEAP
	_tilt_to = lies.angle_to(Vector3.UP)
	_way_from = _heading(up) if _tilt_from > 0.02 else _heading(lies)
	_turn = angle_difference(_way_from, _heading(lies))
	if _thick != HEAP:
		var side := angle_difference(_heading(-_yaw.z), _heading(lies))
		_roll = side if absf(side) <= PI / 2.0 else angle_difference(PI, side)
	_slip = figure.global_position - pose(0.0).origin


## Seconds until the body hits the ground: tilted all the way, and down from any edge.
## The ground may lie a hair higher than where it died, which is no drop.
func hits_ground_at() -> float:
	return maxf(down_seconds * TILT_SHARE, _drop_from + sqrt(2.0 * maxf(_drop, 0.0) / _gravity))


## Where the feet are now, in the world.
func place() -> Vector3:
	var share := clampf(age / _throw_time, 0.0, 1.0)
	var falling := maxf(age - _drop_from, 0.0)
	var height := _hop * 4.0 * share * (1.0 - share)
	height -= minf(0.5 * _gravity * falling * falling, _drop)
	return _along(_way_gone(age)) + Vector3.UP * height


## The figure's place in the world. crumbled runs from 0 to 1 as it falls to dust.
func pose(crumbled: float) -> Transform3D:
	var share := clampf(age / (down_seconds * TILT_SHARE), 0.0, 1.0)
	var tilt := lerpf(_tilt_from, _tilt_to, pow(share, 1.4))
	var turned := smoothstep(0.0, 1.0, share)
	var axis := Vector3.RIGHT.rotated(Vector3.UP, _way_from + _turn * turned)
	var turn := Basis(axis, -tilt)
	var facing := Basis(Vector3.UP, _roll * turned) * _yaw
	# The lower end rolls on the spot, so the body never dips into the ground.
	var end := place() + Vector3.UP * _radius
	var settled := smoothstep(TILT_SHARE * 0.7, 1.0, age / down_seconds)
	var thick := lerpf(1.0, _thick, settled) * lerpf(1.0, 0.1, crumbled)
	var flatten := _flatten(_ground_up, thick)
	var ground := end - _ground_up * _radius
	var feet := end - turn.y * _radius
	return Transform3D(
		flatten * turn * facing, ground + flatten * (feet - ground) + _slip * (1.0 - turned)
	)


## Angle round the vertical of the way something leans; 0 is forward (-Z).
static func _heading(lean: Vector3) -> float:
	return atan2(-lean.x, -lean.z)


## Shrinks things along one direction.
static func _flatten(along: Vector3, share: float) -> Basis:
	var less := along * (share - 1.0)
	return Basis(
		Vector3.RIGHT + less * along.x, Vector3.UP + less * along.y, Vector3.BACK + less * along.z
	)


## How far it still falls after the throw, and when it goes over the edge.
func _plan_drop(body: CharacterBody3D) -> void:
	var at := Transform3D(body.global_basis, _places[-1])
	# A long look down is a rough one, so it is taken again from closer.
	for reach: float in [DEEPEST, 0.5, 0.05]:
		var ground := KinematicCollision3D.new()
		if not body.test_move(at, Vector3.DOWN * reach, ground):
			break
		at.origin += ground.get_travel()
		_drop -= ground.get_travel().y
	var length := _length()
	var gone := 0.0
	for i in range(1, _places.size()):
		var here := Transform3D(body.global_basis, _places[i])
		if not body.test_move(here, Vector3.DOWN * _drop * 0.5):
			break
		gone += _places[i - 1].distance_to(_places[i])
	if length > 0.0:
		_drop_from = _when_gone(minf(gone / length, 1.0))


## Share of its way behind it: at one speed through the air, then sliding to a stop.
func _way_gone(seconds: float) -> float:
	if seconds < _throw_time:
		return (1.0 - _slide) * seconds / _throw_time
	var slid := clampf((seconds - _throw_time) / _slide_time(), 0.0, 1.0)
	return 1.0 - _slide * (1.0 - slid) * (1.0 - slid)


## The second at which it has this share of its way behind it.
func _when_gone(share: float) -> float:
	if share <= 1.0 - _slide:
		return _throw_time * share / (1.0 - _slide)
	return _throw_time + _slide_time() * (1.0 - sqrt((1.0 - share) / _slide))


func _slide_time() -> float:
	return maxf(down_seconds - _throw_time, 0.05)


## Feet to head once it lies: along the blow, or the nearest way with room, and up,
## down and sideways with the ground. Zero when there is no room at all.
func _find_room(space: PhysicsDirectSpaceState3D, way: Vector3) -> Vector3:
	var feet := _places[-1] + Vector3.DOWN * _drop
	var under := _ray(space, feet + Vector3.UP * _radius, feet + Vector3.DOWN * _radius)
	if not under.is_empty():
		feet = under["position"]
	for degrees: int in TURNS:
		var flat := way.rotated(Vector3.UP, deg_to_rad(degrees))
		var over := feet + flat * (LENGTH - _radius) + Vector3.UP * STEEPEST
		var ground := _ray(space, over, over + Vector3.DOWN * STEEPEST * 2.0)
		if ground.is_empty():
			continue
		var lies := feet.direction_to(ground["position"])
		var up: Vector3 = under.get("normal", Vector3.UP)
		up = (up - lies * lies.dot(up)).normalized()
		if _is_free(space, feet, lies, up):
			_ground_up = up
			return lies
	return Vector3.ZERO


## True when nothing stands where a body lying this way would be.
func _is_free(space: PhysicsDirectSpaceState3D, feet: Vector3, lies: Vector3, up: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(_radius, 0.0, LENGTH * 0.5) * 2.0 - Vector3(TOUCH, 0.0, TOUCH) * 2.0
	box.size.y = FREE_TO - FREE_FROM
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = WORLD
	query.transform.basis = Basis(up.cross(lies), up, lies)
	query.transform.origin = (
		feet + lies * (LENGTH * 0.5 - _radius) + up * (FREE_FROM + FREE_TO) * 0.5
	)
	return space.intersect_shape(query, 1).is_empty()


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD))


## The point this share of the way along the planned places.
func _along(share: float) -> Vector3:
	var left := _length() * share
	for i in range(1, _places.size()):
		var step := _places[i - 1].distance_to(_places[i])
		if left <= step:
			return _places[i - 1].lerp(_places[i], left / step if step > 0.0 else 1.0)
		left -= step
	return _places[-1]


func _length() -> float:
	var length := 0.0
	for i in range(1, _places.size()):
		length += _places[i - 1].distance_to(_places[i])
	return length

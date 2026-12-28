class_name MobCrowd
extends RefCounted
## Every living mob in the game, sorted into squares on the ground once a tick, so
## that a mob finds its neighbours without looking at everyone (#299). Twice the
## mobs then cost twice the time, not four times.

const GROUP := &"mobs"
## Metres along one side of a square: about as far as a chaser looks round itself.
const SQUARE := 1.5
## The squares hold where each mob stood when they were filled. This many metres are
## looked at beyond the edge asked for, more than anyone moves in the rest of a tick.
const DRIFT := 0.5
const NOBODY: PackedInt32Array = []
## Mobs further above or below than this many metres are on other ground.
const TALL := 1.7
## Metres a second at which two that ended up inside each other part again.
const PARTING := 2.0
## Metres of overlap that nobody sees, and that move nobody.
const TOUCH := 0.005
## Times a step is bent before the body counts as wedged.
const TURNS := 6

static var _now: MobCrowd

var _tick := -1
var _tree: SceneTree
## Mobs in the group when it was filled, dead ones too.
var _size := -1
## The living ones: each mob with its life, its radius and where it stood.
var _mobs: Array[Node3D] = []
var _lives: Array[Health] = []
var _radii := PackedFloat32Array()
var _places := PackedVector2Array()
## Which of them stand in each square.
var _squares: Dictionary[Vector2i, PackedInt32Array] = {}
var _widest := 0.0


## The crowd of this tick. It is filled again when there are more or fewer mobs than
## before. One that takes another's place within a tick counts from the next.
static func of(tree: SceneTree) -> MobCrowd:
	var tick := Engine.get_physics_frames()
	if (
		_now == null
		or _now._tick != tick
		or _now._tree != tree
		or _now._size != tree.get_node_count_in_group(GROUP)
	):
		_now = MobCrowd.new()
		_now._tick = tick
		_now._fill(tree)
	return _now


## The living mobs whose edge is less than [param gap] metres from [param from] on
## the ground, but for [param except]. They are measured where they stand now.
func within(from: Vector3, gap: float, except: Node3D = null) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var here := Vector2(from.x, from.z)
	for i in _look_at(here, gap + _widest + DRIFT):
		var reach := gap + _radii[i]
		if here.distance_to(_places[i]) >= reach + DRIFT:
			continue
		if not is_instance_valid(_lives[i]) or not _lives[i].is_alive():
			continue
		var mob := _mobs[i]
		if mob == except or mob.is_queued_for_deletion():
			continue
		var at := mob.global_position
		if here.distance_to(Vector2(at.x, at.z)) < reach:
			found.append(mob)
	return found


## Everyone in the squares that lie within [param out] metres.
func _look_at(here: Vector2, out: float) -> PackedInt32Array:
	var seen := PackedInt32Array()
	var first := _square(here - Vector2(out, out))
	var last := _square(here + Vector2(out, out))
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			seen.append_array(_squares.get(Vector2i(x, z), NOBODY))
	return seen


func _fill(tree: SceneTree) -> void:
	_tree = tree
	_size = tree.get_node_count_in_group(GROUP)
	for mob in MeleeAim.living(tree):
		var at := Vector2(mob.global_position.x, mob.global_position.z)
		var square := _square(at)
		if not _squares.has(square):
			_squares[square] = PackedInt32Array()
		_squares[square].append(_mobs.size())
		_mobs.append(mob)
		_lives.append(mob.get_node(^"Health") as Health)
		_radii.append(MeleeAim.radius_of(mob))
		_places.append(at)
		_widest = maxf(_widest, _radii[-1])


## A step on the ground, bent so that a round body of this radius slides along the
## others and never walks into them. Wedged between several, it stays where it is.
## Physics can do this too, but for a crowd it takes most of a tick's time (#299).
static func step_past(
	others: Array[Node3D], from: Vector3, step: Vector3, radius: float, delta: float
) -> Vector3:
	var ways := PackedVector3Array()
	var rooms := PackedFloat32Array()
	for other in others:
		var to := other.global_position - from
		if absf(to.y) >= TALL:
			continue
		to.y = 0.0
		var apart := to.length()
		if apart < 0.001:
			continue
		var room := apart - radius - MeleeAim.radius_of(other)
		if room < 0.0:
			room = maxf(room, -PARTING * delta) if room < -TOUCH else 0.0
		ways.append(to / apart)
		rooms.append(room)
	# Bent off one of them it may run into another it has already looked at.
	for turn in TURNS:
		var bent := false
		for i in ways.size():
			var over := step.dot(ways[i]) - rooms[i]
			if over > 0.0001:
				step -= ways[i] * over
				bent = true
		if not bent:
			return step
	return Vector3.ZERO


## Metres the deepest of the others reaches into a round body here, 0 for none.
static func overlap(others: Array[Node3D], at: Vector3, radius: float) -> float:
	var deepest := 0.0
	for other in others:
		var to := other.global_position - at
		if absf(to.y) < TALL:
			var apart := Vector2(to.x, to.z).length()
			deepest = maxf(deepest, radius + MeleeAim.radius_of(other) - apart)
	return deepest


static func _square(at: Vector2) -> Vector2i:
	return Vector2i((at / SQUARE).floor())

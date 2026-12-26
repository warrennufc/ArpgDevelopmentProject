extends RefCounted
## Drives a procedural creature along test paths by hand, at any frame rate,
## and measures what its planted feet do.

## Maximum life of the creature: an elite staggers at 60 damage, a quarter of it.
const LIFE := 240.0

var creature: ProceduralCreature
var at := Vector3.ZERO
var yaw: float = 0.0
## Furthest any planted foot, as drawn, moved from where it came down (m).
var worst_slide: float = 0.0
## Furthest any planted foot was drawn from its plant (m).
var worst_miss: float = 0.0
var fewest_down: int = 99
var plants: int = 0
## Worst share of a bone's length by which joints left their bend side.
var bend_flips: int = 0

var _planted := PackedVector3Array()
var _down := PackedByteArray()


func setup(tree: SceneTree, scene_path: String, ground: Callable = Callable()) -> void:
	creature = (load(scene_path) as PackedScene).instantiate()
	tree.root.add_child(creature)
	creature.set_process(false)
	creature.max_life = LIFE
	creature.set_ground_height(
		ground if ground.is_valid() else func(_at: Vector3) -> float: return 0.0
	)
	creature.snap()
	creature.foot.connect(func(_leg: int, _place: Vector3) -> void: plants += 1)
	_planted.resize(creature.data.legs.size())
	_down.resize(creature.data.legs.size())


func free_creature() -> void:
	creature.free()


## Moves for seconds at velocity (world) and turn (radians/s).
func run(seconds: float, velocity: Vector3, turn: float, rate: int) -> void:
	var delta := 1.0 / rate
	for i in roundi(seconds * rate):
		at += velocity * delta
		yaw += turn * delta
		at.y = creature.rig.ground_height(at)
		creature.advance(delta, at, yaw)
		measure()


## Runs forward along the way it faces, so a turn makes a curve.
func run_ahead(seconds: float, speed: float, turn: float, rate: int) -> void:
	for i in roundi(seconds * rate):
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
		run(1.0 / rate, ahead * speed, turn, rate)


func measure() -> void:
	var rig := creature.rig
	fewest_down = mini(fewest_down, rig.feet_down())
	for i in rig.feet.size():
		if rig.states[i] != LegRig.State.DOWN:
			_down[i] = 0
			continue
		var drawn := creature.drawn_foot(i)
		if _down[i] == 0:
			_planted[i] = drawn
			_down[i] = 1
		worst_slide = maxf(worst_slide, drawn.distance_to(_planted[i]))
		worst_miss = maxf(worst_miss, drawn.distance_to(rig.feet[i]))
	_count_flips()


func _count_flips() -> void:
	for i in creature.data.legs.size():
		var leg := creature.data.legs[i]
		var hip := creature.leg_joint(i, 0)
		var line := creature.leg_joint(i, leg.bone_count() - 1) - hip
		var knee := creature.leg_joint(i, 1) - hip
		var out := knee - line * (knee.dot(line) / line.length_squared())
		if out.dot(creature.trunk.basis * leg.bend) < 0.0:
			bend_flips += 1

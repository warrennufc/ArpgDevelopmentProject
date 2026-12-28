class_name MobSpawner
extends Marker3D
## Keeps one mob at this place: spawns it on start and again some time after it
## has died and gone, so there is always something to fight. It waits until
## nobody stands on its place.

const GROUP := &"mob_spawners"
## World, player and enemies: whatever a new mob must not be put into.
const BODIES := 7
const HEIGHT := 1.7
## Seconds until it looks again whether its place is clear.
const LOOK_AGAIN := 0.25

@export var mob_scene: PackedScene
## Seconds between the body disappearing and the next one.
@export var respawn_after: float = 6.0

var mob: Node3D
var _left := 0.0


## True when a body this wide can stand at a spot without touching another.
static func is_clear(near: Node3D, at: Vector3, radius: float) -> bool:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# A little off the ground, which it may touch.
	query.transform.origin = at + Vector3.UP * (HEIGHT * 0.5 + 0.1)
	query.collision_mask = BODIES
	return near.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _ready() -> void:
	add_to_group(GROUP)
	# The scene around it is still being built on this frame.
	spawn.call_deferred()


func _physics_process(delta: float) -> void:
	if is_instance_valid(mob) or mob_scene == null:
		_left = respawn_after
		return
	_left -= delta
	if _left <= 0.0:
		spawn()


func spawn() -> void:
	if mob_scene == null or is_instance_valid(mob):
		return
	var next := mob_scene.instantiate() as Node3D
	if not is_clear(self, global_position, MeleeAim.radius_of(next)):
		next.free()
		_left = LOOK_AGAIN
		return
	mob = next
	# Placed before it enters the tree: overlapping bodies would be flung (#123).
	mob.transform = transform
	get_parent().add_child(mob)
	_left = respawn_after

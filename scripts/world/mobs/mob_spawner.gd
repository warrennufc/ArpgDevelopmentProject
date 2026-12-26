class_name MobSpawner
extends Marker3D
## Keeps one mob at this place: spawns it on start and again some time after it
## has died and gone, so there is always something to fight.

@export var mob_scene: PackedScene
## Seconds between the body disappearing and the next one.
@export var respawn_after: float = 6.0

var mob: Node3D
var _left := 0.0


func _ready() -> void:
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
	mob = mob_scene.instantiate()
	# Placed before it enters the tree: overlapping bodies would be flung (#123).
	mob.transform = transform
	get_parent().add_child(mob)
	_left = respawn_after

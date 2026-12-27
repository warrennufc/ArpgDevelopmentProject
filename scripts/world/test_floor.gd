class_name TestFloor
extends Node3D
## Plain white test arena used by every Alpha feature.
##
## Holds a flat floor, neutral lighting and named spawn points. On ready it
## moves the player to [code]SpawnPoints/PlayerSpawn[/code]. Other features
## (mobs, dummies, QA harnesses) ask for spawn points by name or take all mob
## spawns with [method get_mob_spawns]. No world art lives here on purpose.

const PLAYER_SPAWN := "PlayerSpawn"
const MOB_SPAWN_PREFIX := "MobSpawn"

## Half the width of the walkable floor in metres. Spawns must sit inside it.
@export var half_extent: float = 30.0
## Node moved to the player spawn on ready. Leave empty to skip.
@export var player_path: NodePath = ^"Player"

@onready var spawn_root: Node3D = $SpawnPoints


func _ready() -> void:
	var player := get_node_or_null(player_path) as Node3D
	var spawn := get_spawn(PLAYER_SPAWN)
	if player and spawn:
		player.global_position = spawn.global_position
		# A teleport, not a move: don't blend in from the scene origin.
		player.reset_physics_interpolation()


## Returns the spawn marker with this name, or null if there is none.
func get_spawn(spawn_name: String) -> Marker3D:
	return spawn_root.get_node_or_null(spawn_name) as Marker3D


## Returns every mob spawn marker, in scene order.
func get_mob_spawns() -> Array[Marker3D]:
	var spawns: Array[Marker3D] = []
	for child in spawn_root.get_children():
		if child is Marker3D and child.name.begins_with(MOB_SPAWN_PREFIX):
			spawns.append(child)
	return spawns


## True when a point lies on the floor, with [param margin] metres to spare.
static func is_on_floor_area(point: Vector3, extent: float, margin: float = 0.0) -> bool:
	var limit := extent - margin
	return absf(point.x) <= limit and absf(point.z) <= limit

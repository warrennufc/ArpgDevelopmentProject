class_name ZoneWalk
extends Node3D
## A zone on its own with the hero and the game camera, to walk it. The test menu
## (TestMenu) opens zones with it, and the level tools' zone preview builds on it.
## PLACEHOLDER mob stand-ins (dark capsules) fill each pack marker so a pack's
## footprint reads at the game camera until the real mobs exist.

const PLAYER := preload("res://scenes/player/player.tscn")
const CAMERA_SCRIPT := preload("res://scripts/camera/isometric_camera.gd")

@export_file("*.tscn") var zone_path := "res://scenes/zones/act3/doirewood.tscn"
## Spots worth a look, as [name, plan x, plan y]. These are the Doirewood's; the other
## zones keep theirs in their layout ("preview_shots").
@export var shots: Array = [
	["entrance", 27, 180],
	["slope_foot_pack", 44, 147],
	["plashing", 66, 121],
	["holy_well", 82, 105],
	["glade_lane", 68, 85],
	["moss_glade", 40, 91],
	["thicket_road", 29, 78],
	["thorn_thicket", 55, 56],
	["charcoal_waypoint", 102, 38],
	["black_pools_west", 128, 58],
	["black_pools_centre", 148, 60],
	["togher_chokepoint", 133, 46],
	["bog_east_rare", 168, 58],
	["elk_road", 182, 47],
	["elk_arena", 200, 30],
	["fire_road", 228, 46],
	["kern_fire", 216, 77],
	["onward_road", 250, 84],
	["exit", 262, 85],
]

var _player: Node3D


func _ready() -> void:
	open_zone()


func open_zone() -> void:
	var zone: Node3D = load(zone_path).instantiate()
	add_child(zone)
	_player = PLAYER.instantiate()
	var spawn := zone.get_node("Markers/PlayerSpawn") as Marker3D
	_player.position = spawn.position + Vector3.UP * 0.2
	add_child(_player)
	var rig := Node3D.new()
	rig.set_script(CAMERA_SCRIPT)
	rig.set("target_path", NodePath("../Player"))
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	rig.add_child(cam)
	rig.name = "CameraRig"
	_player.name = "Player"
	add_child(rig)
	_add_standins(zone)
	var first := FirstDraw.new()
	first.name = "FirstDraw"
	# The test keys put these out (SandboxControls).
	first.also = [ChaserPack.CHASER]
	add_child(first)


func _add_standins(zone: Node) -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.38
	body.height = 1.7
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.17, 0.22)
	m.roughness = 0.8
	body.material = m
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for marker in zone.get_tree().get_nodes_in_group("pack_spawn"):
		var count: int = marker.get_meta("count", 1)
		var radius: float = marker.get_meta("radius", 0.0)
		var tier: String = marker.get_meta("tier", "normal")
		for i in range(count):
			var mi := MeshInstance3D.new()
			mi.mesh = body
			var a := TAU * i / maxf(count, 1)
			var r := radius * rng.randf_range(0.3, 1.0)
			mi.position = marker.position + Vector3(cos(a) * r, 0.85, sin(a) * r)
			if tier in ["rare", "elite"]:
				mi.scale = Vector3.ONE * (1.25 if tier == "rare" else 1.8)
				mi.position.y = marker.position.y + 0.85 * mi.scale.y
			if tier == "boss":
				# PLACEHOLDER boss: a hump about as broad as the fight allows for.
				var hump := SphereMesh.new()
				hump.material = m
				mi.mesh = hump
				mi.scale = Vector3(5.5, 4.4, 4.6)
				mi.position.y = marker.position.y + 0.9
			add_child(mi)


## Puts the hero and the camera at a spot [name, plan x, plan y].
func stand_at(spot: Array) -> void:
	_player.global_position = Vector3(spot[1], _ground_y(spot[1], spot[2]) + 0.3, -spot[2])
	# Or he, and the camera after him, glides over from the last spot.
	_player.reset_physics_interpolation()
	var rig := get_node("CameraRig") as Node3D
	rig.global_position = _player.global_position


func _ground_y(x: float, y: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, -y), Vector3(x, -20, -y), 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else 0.0

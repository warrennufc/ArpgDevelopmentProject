extends Node3D
## Plays a zone scene on its own with the hero and the game camera, for walking
## a level and for in-game evidence captures (World & Levels tool, not shipped).
##
## Walk it:   godot --path . res://tools/world/levels/zone_preview.tscn
## Capture:   ZONE_SHOTS=1 godot --path . --fixed-fps 60 --write-movie out/f.png \
##                res://tools/world/levels/zone_preview.tscn
## Another zone: ZONE=res://scenes/zones/act4/rathsolas.tscn; its shots then come
## from the layout's "preview_shots" (data/world/levels/actN/<zone>.json).
## With ZONE_SHOTS set, the hero is moved to each shot in turn (plan x, y) and
## held there for HOLD seconds, so every shot ends on a settled frame; the frame
## numbers are printed. PLACEHOLDER mob stand-ins (dark capsules) fill each pack
## marker so a pack's footprint reads at the game camera until the real mobs exist.

const PLAYER := preload("res://scenes/player/player.tscn")
const CAMERA_SCRIPT := preload("res://scripts/camera/isometric_camera.gd")
## Seconds each capture shot is held (ZONE_HOLD overrides).
const HOLD := 1.0

@export_file("*.tscn") var zone_path := "res://scenes/zones/act3/doirewood.tscn"
## [name, plan x, plan y] per capture shot.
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
var _t := 0.0
var _shot := -1
var _frame := 0
var _capture := OS.has_environment("ZONE_SHOTS")
var _hold := float(OS.get_environment("ZONE_HOLD")) if OS.has_environment("ZONE_HOLD") else HOLD


func _ready() -> void:
	if OS.has_environment("ZONE"):
		zone_path = OS.get_environment("ZONE")
		var layout := zone_path.replace("res://scenes/zones/", "res://data/world/levels/")
		layout = layout.replace(".tscn", ".json")
		if FileAccess.file_exists(layout):
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout))
			shots = data.get("preview_shots", shots)
	var only := OS.get_environment("ZONE_SHOTS")
	if only.length() > 1:
		# Names from the list, or any spot as name@x@y.
		var extra := []
		for want in only.split(","):
			if want.contains("@"):
				var bits := want.split("@")
				extra.append([bits[0], float(bits[1]), float(bits[2])])
		shots = shots.filter(func(s: Array) -> bool: return s[0] in only.split(","))
		shots.append_array(extra)
	if OS.has_environment("ZONE_SCALE"):  # draft captures: 3D at a share of full size
		get_viewport().scaling_3d_scale = float(OS.get_environment("ZONE_SCALE"))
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


func _process(delta: float) -> void:
	if not _capture:
		return
	_frame += 1
	_t += delta
	var want := int(_t / _hold)
	if want != _shot:
		if _shot >= 0:
			# Movie frames count drawn frames; step back a few to stay before the cut.
			print("SHOT %s frame %d" % [shots[_shot][0], _frame - 3])
			# The load of the last full frame, shadow passes included.
			print(
				(
					"LOAD %s triangles %d draw calls %d"
					% [
						shots[_shot][0],
						Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
						Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					]
				)
			)
		_shot = want
		if _shot >= shots.size():
			# The writer saves a frame after this one, so the last shot is on disk.
			get_tree().quit.call_deferred()
			set_process(false)
			return
		var s: Array = shots[_shot]
		_player.global_position = Vector3(s[1], _ground_y(s[1], s[2]) + 0.3, -s[2])
		# Or he, and the camera after him, glides over from the last shot.
		_player.reset_physics_interpolation()
		var rig := get_node("CameraRig") as Node3D
		rig.global_position = _player.global_position


func _ground_y(x: float, y: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, -y), Vector3(x, -20, -y), 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else 0.0

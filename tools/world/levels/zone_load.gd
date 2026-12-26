extends Node
## Measures how heavy a zone is to draw at every preview shot (World & Levels tool,
## not shipped): triangles and draw calls the game camera draws, and the ones its
## lights draw again for shadows. There is no graphics card in the cloud, so this is
## the number to hold down until the zone can be timed on a real one.
##
## Runs small and fast, because counts do not depend on resolution:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
##     --rendering-driver vulkan --resolution 320x180 \
##     res://tools/world/levels/zone_load.tscn -- \
##     res://scenes/zones/act3/thorn_abbey.tscn out.json [shot,shot]
##
## The report carries the layout's sha256, so the zone's smoke test can tell when it is
## stale. Name a few shots and it also lists the heaviest groups of nodes at the worst
## of them (hides each in turn, so it takes longer): that is what to thin. Counts
## are of geometry submitted, before anything off screen is clipped.

## Drawn frames each shot settles for: the first draws every shadow, the last only those
## that move, which is what a player standing there costs.
const SETTLE := 3
const CAMERA_SCRIPT := preload("res://scripts/camera/isometric_camera.gd")
const PREVIEW := preload("res://tools/world/levels/zone_preview.gd")

var _zone: Node3D
var _rig: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <zone.tscn> <out.json>")
		get_tree().quit(1)
		return
	_run.call_deferred(args[0], args[1])


func _run(zone_path: String, out_path: String) -> void:
	var layout_path := zone_path.replace("res://scenes/zones/", "res://data/world/levels/")
	layout_path = layout_path.replace(".tscn", ".json")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
	_zone = load(zone_path).instantiate()
	add_child(_zone)
	_rig = Node3D.new()
	_rig.set_script(CAMERA_SCRIPT)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	_rig.add_child(cam)
	add_child(_rig)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var shots := {}
	var worst := ""
	var spots: Array = layout.get("preview_shots", [])
	if spots.is_empty():
		var preview := PREVIEW.new()
		spots = preview.shots
		preview.free()
	var only := OS.get_cmdline_user_args().slice(2)
	if not only.is_empty():
		spots = spots.filter(func(s: Array) -> bool: return s[0] in only[0].split(","))
	for s in spots:
		await _look(s)
		shots[s[0]] = _count()
		if worst == "" or shots[s[0]]["triangles"] > shots[worst]["triangles"]:
			worst = s[0]
		print("LOAD %s %s" % [s[0], shots[s[0]]])
	var report := {
		"zone": zone_path,
		"layout_sha256": FileAccess.get_sha256(layout_path),
		"built_sha256": ZoneLoadReport.built_sha256(zone_path),
		"worst": worst,
		"shots": shots
	}
	if not only.is_empty():
		report["heaviest_at_worst"] = await _heaviest(spots, worst)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  ") + "\n")
	f.close()
	get_tree().quit()


func _look(shot: Array) -> void:
	_rig.global_position = Vector3(shot[1], _ground_y(shot[1], shot[2]) + 0.3, -shot[2])
	for i in range(SETTLE):
		await get_tree().process_frame


func _count() -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	var seen := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var shade := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var tris := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	var calls := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	var out := {
		"camera": RenderingServer.viewport_get_render_info(vp, seen, tris),
		"shadows": RenderingServer.viewport_get_render_info(vp, shade, tris),
		"draw_calls":
		(
			RenderingServer.viewport_get_render_info(vp, seen, calls)
			+ RenderingServer.viewport_get_render_info(vp, shade, calls)
		)
	}
	out["triangles"] = out["camera"] + out["shadows"]
	return out


func _heaviest(shots: Array, worst: String) -> Array:
	## What each family of nodes adds at the worst shot: hide it and count again.
	for s in shots:
		if s[0] == worst:
			await _look(s)
	var families := {}
	for n in _zone.find_children("*", "GeometryInstance3D", true, false):
		if not (n as GeometryInstance3D).visible:
			continue
		var key := "%s/%s" % [n.get_parent().name, String(n.name).split("_")[0]]
		if n.get_parent() is StaticBody3D:
			key = "Props/%s" % String(n.get_parent().name).split("_")[0]
		if not families.has(key):
			families[key] = []
		families[key].append(n)
	var whole: int = _count()["triangles"]
	var out := []
	for key in families:
		for n in families[key]:
			n.visible = false
		for i in range(2):
			await get_tree().process_frame
		var share: int = whole - int(_count()["triangles"])
		for n in families[key]:
			n.visible = true
		if share > whole * 0.01:
			out.append([key, share])
	out.sort_custom(func(p: Array, q: Array) -> bool: return p[1] > q[1])
	return out.slice(0, 12)


func _ground_y(x: float, y: float) -> float:
	var space := _zone.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, -y), Vector3(x, -20, -y), 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else 0.0

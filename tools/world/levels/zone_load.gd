extends Node
## Measures how heavy a zone is to draw at every preview shot (World & Levels tool,
## not shipped): triangles and draw calls the game camera draws, and the ones its
## lights draw again for shadows. There is no graphics card in the cloud, so this is
## the number to hold down until the zone can be timed on a real one.
##
## Runs small and fast. A zone's own pieces cost the same at any size; models with
## automatic levels of detail do not, so those are picked as for a 1920 pixel wide
## window, whatever size this one has (#362):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
##     --rendering-driver vulkan --resolution 320x180 \
##     res://tools/world/levels/zone_load.tscn -- \
##     res://scenes/zones/act3/thorn_abbey.tscn out.json [shot,shot]
##
## The report carries the layout's sha256, so the zone's smoke test can tell when it is
## stale. Name a few shots and it also lists the heaviest groups of nodes at the worst
## of them (hides each in turn, so it takes longer): that is what to thin. Counts
## are of geometry submitted, before anything off screen is clipped.
##
## Every view is counted twice. At rest a lamp keeps the shadows it has drawn; as soon
## as a character moves in its light it draws all it lights again, every frame. So
## "fight" is the same view with the hero and FIGHT_MOBS moving stand-ins round him.
## Lamps leave the mobs out of their shadows there, as Technical Direction asks
## (PROPOSED, #363); the sun does not.

## A shot is counted once its lamps have drawn their shadows, which takes a few frames and
## far more at the first shot of a run: at least SETTLE frames, then until the count has
## moved by no more than STILL over the last STILL_FOR of them.
const SETTLE := 3
const STILL := 0.002
const STILL_FOR := 4
const LONGEST := 60
const CAMERA_SCRIPT := preload("res://scripts/camera/isometric_camera.gd")
const PREVIEW := preload("res://tools/world/levels/zone_preview.gd")
const HERO := preload("res://scenes/player/player.tscn")
## The window the game is budgeted for, in pixels across.
const PLAYED_WIDTH := 1920.0
const FIGHT_MOBS := 40
## Rings and segments of a stand-in mob: 10k triangles, the budget of a common mob.
const MOB_RINGS := 49
const MOB_SEGMENTS := 100
## Render layer of the stand-ins, which lamps leave out of their shadows.
const MOB_LAYER := 1 << 9

var _zone: Node3D
var _rig: Node3D
var _crowd: Node3D
## Views whose count was still moving when it was read: the report is no use then.
var _unsettled: Array[String] = []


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
	get_viewport().mesh_lod_threshold *= get_window().size.x / PLAYED_WIDTH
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
	_start_fight()
	for s in spots:
		await _look(s)
		shots[s[0]]["fight"] = _count()
		print("FIGHT %s %s" % [s[0], shots[s[0]]["fight"]])
	if not _unsettled.is_empty():
		report["unsettled"] = _unsettled
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  ") + "\n")
	f.close()
	get_tree().quit()


func _look(shot: Array) -> void:
	_rig.global_position = Vector3(shot[1], _ground_y(shot[1], shot[2]) + 0.3, -shot[2])
	if _crowd:
		_crowd.position = _rig.global_position
	var last: Array[int] = []
	for i in range(LONGEST):
		if _crowd:
			_crowd.position.x += 0.02 if i % 2 == 0 else -0.02
		await get_tree().process_frame
		last.append(int(_count()["triangles"]))
		if i >= SETTLE and settled(last, _crowd != null):
			return
		if i >= SETTLE and takes_turns(last) and last[-1] > last[-2]:
			return
	push_warning("%s never settled: %s" % [shot[0], last.slice(-STILL_FOR)])
	_unsettled.append(shot[0])


static func settled(counts: Array[int], sways := false) -> bool:
	## Whether the last few counts agree. A crowd that `sways` between two places can
	## reach into a lamp's light at one of them only: then each place must agree with
	## itself, and the heavier of the two is the one that counts.
	if sways:
		if counts.size() < STILL_FOR * 2 or counts[-1] < counts[-2]:
			return false
		var here: Array[int] = []
		var there: Array[int] = []
		for i in range(STILL_FOR):
			here.append(counts[-1 - 2 * i])
			there.append(counts[-2 - 2 * i])
		return settled(here) and settled(there)
	if counts.size() < STILL_FOR:
		return false
	var tail := counts.slice(-STILL_FOR)
	return tail.max() - tail.min() <= tail.max() * STILL


static func takes_turns(counts: Array[int]) -> bool:
	## Whether the count goes to and fro between the same two numbers, as it does when some
	## lamp draws its shadows again every other frame. Probably lamps that want the same
	## place in the shadow picture: the engine lets one turn another out after half a second,
	## and without a graphics card a frame takes longer. The heavier frame is the one to count.
	if counts.size() < STILL_FOR:
		return false
	var tail := counts.slice(-STILL_FOR)
	for i in range(2, STILL_FOR):
		if absi(tail[i] - tail[i - 2]) > tail.max() * STILL:
			return false
	return true


func _start_fight() -> void:
	## The hero and a crowd: _look puts them where the camera looks and shifts them a
	## little before every counted frame.
	_crowd = Node3D.new()
	add_child(_crowd)
	for n in _zone.find_children("*", "Light3D", true, false):
		if not n is DirectionalLight3D:
			(n as Light3D).shadow_caster_mask &= ~MOB_LAYER
	var hero := HERO.instantiate() as Node3D
	_crowd.add_child(hero)
	hero.set_physics_process(false)  # he stays where he is put
	for c in hero.find_children("*", "Camera3D", true, false):
		(c as Camera3D).current = false
	(_rig.get_node("Camera3D") as Camera3D).current = true
	var body := SphereMesh.new()
	body.radius = 0.4
	body.height = 1.8
	body.rings = MOB_RINGS
	body.radial_segments = MOB_SEGMENTS
	for i in range(FIGHT_MOBS):
		var mob := MeshInstance3D.new()
		mob.mesh = body
		mob.layers = MOB_LAYER
		# Spread evenly over a ring 2 to 7 m from him.
		var out := 2.0 + 5.0 * sqrt((i + 0.5) / FIGHT_MOBS)
		mob.position = Vector3(cos(i * 2.39996) * out, 0.9, sin(i * 2.39996) * out)
		_crowd.add_child(mob)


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

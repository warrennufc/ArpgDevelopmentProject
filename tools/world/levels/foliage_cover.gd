extends SceneTree
## Measures how much of the game camera's view is covered by trees and tall
## bushes at every pack, waypoint, entrance, exit and route point of a zone
## (World & Levels tool, not shipped). QA on PR 126 asked for crown cover to be
## a number with a limit rather than an eye check.
##
## Each sample puts an orthographic camera exactly where the game camera rig
## puts it (isometric_camera.gd: yaw 45, pitch 35.264, size 18, distance 40)
## over the sample point, renders only the tall foliage (oak crowns and trunks,
## holly, drowned snags) on black, and counts the covered pixels in three
## regions: the whole frame, the bottom third (the band below the hero, where
## mobs walk in from), and the fight ellipse around the hero. Each sample is
## rendered twice, with the foliage shader's camera-side cutaway on and off, so
## the report shows what the cutaway buys.
##
## Needs a real renderer (lavapipe works):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan \
##     --script res://tools/world/levels/foliage_cover.gd -- \
##     res://scenes/zones/act3/doirewood.tscn res://data/world/levels/act3/doirewood.json \
##     docs/world/levels/act3/doirewood/foliage_cover.json
##
## The limits live in the report so tests/unit/test_zone_doirewood.gd checks
## the checked-in numbers against them. PROPOSED limits, World & Levels' pick
## until Design agrees them (issue linked in the zone plan).

const CAMERA_SCRIPT := "res://scripts/camera/isometric_camera.gd"
const SIZE := Vector2i(640, 360)
## Route samples are taken every this many metres along each layout path.
const ROUTE_STEP := 15.0
## Tall foliage only: knee-high ground cover (bracken, rushes, moor grass,
## scrub) and boulders belong to the floor and are not counted.
const COUNTED := ["Oak", "Holly", "Sapling", "Snag"]
## A full canopy left as the cutaway's 10% dither ghost alone scores about
## 0.10, so the fight limit sits just above it.
const LIMITS := {"fight": 0.15, "bottom_third": 0.5, "frame": 0.35}
## Fight ellipse radii as a share of the frame (about 9.6 x 6.3 m of
## screen-plane space around the hero at ortho size 18).
const FIGHT_RX := 0.3
const FIGHT_RY := 0.35

var _vp: SubViewport
var _cam: Camera3D
var _leaf_mats: Array[ShaderMaterial] = []
## Each material's own cutaway strength (the shader include's default is 0.9).
var _strength := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage: -- <zone.tscn> <layout.json> <out.json>")
		quit(1)
		return
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	var zone: Node3D = (load(args[0]) as PackedScene).instantiate()
	_vp.add_child(zone)
	_strip_to_tall_foliage(zone)
	var rig: Node3D = (load(CAMERA_SCRIPT) as GDScript).new()
	var pitch: float = rig.get("pitch_degrees")
	var yaw: float = rig.get("yaw_degrees")
	var dist: float = rig.get("distance")
	var ortho: float = rig.get("ortho_size")
	rig.free()
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = ortho
	_cam.far = dist * 4.0
	_cam.rotation_degrees = Vector3(-pitch, yaw, 0.0)
	_vp.add_child(_cam)
	_cam.make_current()
	# Physics needs a couple of frames before rays hit the zone's collision.
	for i in range(3):
		await physics_frame
	var samples := _samples(zone, layout)
	var out := []
	var worst := {"fight": 0.0, "bottom_third": 0.0, "frame": 0.0}
	for s in samples:
		var pos: Vector3 = s["pos"]
		_cam.global_position = pos + _cam.global_transform.basis.z * dist
		var on := await _measure(1.0)
		var off := await _measure(0.0)
		out.append({"name": s["name"], "kind": s["kind"], "on": on, "off": off})
		for k in worst:
			worst[k] = maxf(worst[k], on[k])
		print(
			(
				"%-28s fight %.3f (off %.3f)  bottom %.3f (off %.3f)  frame %.3f (off %.3f)"
				% [
					s["name"],
					on["fight"],
					off["fight"],
					on["bottom_third"],
					off["bottom_third"],
					on["frame"],
					off["frame"]
				]
			)
		)
	var report := {
		"_doc":
		(
			"Tall-foliage cover of the game camera view per sample, cutaway on/off."
			+ " Written by tools/world/levels/foliage_cover.gd; limits PROPOSED."
		),
		"zone": layout["id"],
		# The zone test compares this, so the report goes stale when the layout moves.
		"layout_sha256": FileAccess.get_sha256(args[1]),
		"limits": LIMITS,
		"worst": worst,
		"samples": out,
	}
	var f := FileAccess.open(args[2], FileAccess.WRITE)
	f.store_string(JSON.stringify(report, " ", false) + "\n")
	f.close()
	print("worst with cutaway: %s" % worst)
	quit(0)


func _strip_to_tall_foliage(zone: Node3D) -> void:
	for c in zone.get_children():
		if c.name == "Foliage":
			continue
		if c is Node3D:
			(c as Node3D).visible = false
		if c is WorldEnvironment:
			c.queue_free()
	# Collision stays (hidden), so path samples can find the ground.
	for c in zone.get_node("Foliage").get_children():
		var keep := false
		for prefix in COUNTED:
			if String(c.name).begins_with(prefix):
				keep = true
		(c as Node3D).visible = keep
		if keep and c is MultiMeshInstance3D:
			var mesh := (c as MultiMeshInstance3D).multimesh.mesh
			for i in range(mesh.get_surface_count()):
				var m := mesh.surface_get_material(i)
				if m is ShaderMaterial and not _leaf_mats.has(m):
					_leaf_mats.append(m)
					var own: Variant = m.get_shader_parameter("cutaway_strength")
					_strength[m] = 0.9 if own == null else float(own)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	zone.add_child(we)


func _samples(zone: Node3D, layout: Dictionary) -> Array:
	var out := []
	var markers := zone.get_node("Markers")
	for n in ["Entrance", "PlayerSpawn", "Waypoint", "Exit"]:
		out.append({"name": n, "kind": "marker", "pos": (markers.get_node(n) as Node3D).position})
	for m in markers.get_node("Packs").get_children():
		out.append({"name": String(m.name), "kind": "pack", "pos": (m as Node3D).position})
	var space := _vp.find_world_3d().direct_space_state
	for p in layout["paths"]:
		var pts: Array = p["points"]
		var carry := 0.0
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var d := carry
			while d < a.distance_to(b):
				var q := a.lerp(b, d / a.distance_to(b))
				var ray := PhysicsRayQueryParameters3D.create(
					Vector3(q.x, 60, -q.y), Vector3(q.x, -20, -q.y)
				)
				var hit := space.intersect_ray(ray)
				var y: float = hit.position.y if hit else 0.0
				out.append(
					{
						"name": "%s@%d,%d" % [p["name"], roundi(q.x), roundi(q.y)],
						"kind": "route",
						"pos": Vector3(q.x, y, -q.y)
					}
				)
				d += ROUTE_STEP
			carry = d - a.distance_to(b)
	return out


func _measure(cutaway: float) -> Dictionary:
	for m in _leaf_mats:
		m.set_shader_parameter("cutaway_strength", _strength[m] * cutaway)
	for i in range(3):
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var n_frame := 0
	var n_bottom := 0
	var n_fight := 0
	var t_fight := 0
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var hit := maxf(c.r, maxf(c.g, c.b)) > 0.02
			var ex := (x + 0.5 - w * 0.5) / (w * FIGHT_RX)
			var ey := (y + 0.5 - h * 0.5) / (h * FIGHT_RY)
			var in_fight := ex * ex + ey * ey <= 1.0
			if in_fight:
				t_fight += 1
			if hit:
				n_frame += 1
				if y >= h * 2 / 3:
					n_bottom += 1
				if in_fight:
					n_fight += 1
	return {
		"frame": snappedf(float(n_frame) / (w * h), 0.001),
		"bottom_third": snappedf(float(n_bottom) / (w * (h - h * 2 / 3)), 0.001),
		"fight": snappedf(float(n_fight) / maxf(t_fight, 1), 0.001),
	}

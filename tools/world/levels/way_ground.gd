extends "res://tools/world/levels/mob_contrast.gd"
## Reads how light the ground is under every metre of a zone's way, without the hero
## (World & Levels tool, not shipped).
##
## mob_contrast.gd --hero stands him every ten metres, and the ground between two of those
## spots can be anything. One dark patch there does more harm than its own length: his own
## light (hero_light.gd) comes on for it and then stays on over the paler ground behind it,
## which it makes him melt into (#452). In the Queen's Rath 3 dark metres cost him 35.
## This reads the whole way in about a minute, so a patch can be found and lifted at once.
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
##       --rendering-driver vulkan --fixed-fps 60 --resolution 400x540 \
##       res://tools/world/levels/way_ground.tscn -- \
##       res://scenes/zones/act4/queens_rath.tscn docs/world/levels/act4/queens_rath/way_ground.json
##
## The ground is read without the painted picture laid over it (PaintedPicture), which
## darkens every metre alike by about 12: the limits in test_act4_lamps.gd were set on the
## plain ground, and until #469 settles new ones only the plain number can be held to them.
##
## Writes one row a metre: metres from the entrance, plan x and y, CIE L* of the ground
## beside and behind where he would stand there, from his feet to his head.

## Metres of the way read from one picture, half of them before its middle.
const PICTURE := 10
## The same lightness a fraction beside him as his outline is read against, in metres.
const BESIDE: Array[float] = [-0.62, -0.5, 0.5, 0.62]
const HEIGHTS := 10
const TALL := 1.75


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("usage: -- <zone.tscn> <out.json>")
		get_tree().quit(1)
		return
	_read_way.call_deferred(args[0], args[1])


func _read_way(zone: String, out: String) -> void:
	PaintedPicture.on = false
	_size = HERO_SIZE
	get_window().size = _size
	get_window().content_scale_size = _size
	_zone = load(zone).instantiate()
	add_child(_zone)
	_rig = Node3D.new()
	_rig.set_script(CAMERA_SCRIPT)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	_rig.add_child(cam)
	add_child(_rig)
	var way := await _metres()
	_stop_what_moves()
	var rows: Array[Array] = []
	for middle in range(0, way.size() + PICTURE / 2, PICTURE):
		_rig.global_position = way[mini(middle, way.size() - 1)]
		for i in range(SETTLE + 1):
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if img.get_size() != _size:
			img.resize(_size.x, _size.y, Image.INTERPOLATE_BILINEAR)
		var rgb := img.get_data()
		var first := maxi(0, middle - PICTURE / 2)
		for m in range(first, mini(way.size(), middle + PICTURE / 2)):
			var at := way[m]
			var light := snappedf(_ground_by(cam, rgb, at), 0.1)
			rows.append([m, snappedf(at.x, 0.1), snappedf(-at.z, 0.1), light])
	if rows.size() != way.size():
		push_error("read %d of %d metres" % [rows.size(), way.size()])
		get_tree().quit(1)
		return
	var report := {
		"_doc": "Lightness of the ground along the way: see tools/world/levels/way_ground.gd",
		"zone": zone,
		"built_sha256": ZoneLoadReport.built_sha256(zone),
		"metres": rows
	}
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(report).replace("],[", "],\n[") + "\n")
	f.close()
	print("READ %d metres of %s" % [rows.size(), zone])
	get_tree().quit()


func _metres() -> PackedVector3Array:
	var from: Vector3 = (_zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var to: Vector3 = (_zone.get_node("Markers/Exit") as Node3D).global_position
	var map := get_world_3d().navigation_map
	while NavigationServer3D.map_get_closest_point(map, from) == Vector3.ZERO:
		await get_tree().physics_frame
	return ZoneRoute.stations(map, from, to, 1.0)


## The median of the picture just outside both his sides, for a hero standing at a place.
func _ground_by(cam: Camera3D, rgb: PackedByteArray, at: Vector3) -> float:
	var found: Array[float] = []
	for side in BESIDE:
		for h in range(HEIGHTS):
			var point := at + cam.global_basis.x * side + Vector3.UP * (TALL * h / (HEIGHTS - 1))
			var px := Vector2i(cam.unproject_position(point))
			if Rect2i(Vector2i.ZERO, _size).has_point(px):
				found.append(_lightness(rgb, px.y * _size.x + px.x))
	if found.is_empty():
		return 0.0
	found.sort()
	return found[found.size() / 2]

extends Node3D
## Measures how well mobs stand out from the ground at every pack of a zone (World &
## Levels tool, not shipped). "Dark mobs are hard to see" was an eye check in every
## act; this makes it a number, so a dark fight can be found and lit.
##
## The game camera looks at each pack twice: once as the game draws it, with
## zone_preview.gd's dark capsules standing in for the mobs (a worst case until the
## real creatures exist), and once with the capsules flat blue. The pixels that differ
## are the mobs. Round every mob's outline the picture is then read as lightness (CIE
## L*, 0 black to 100 white, even steps for the eye), just inside and just outside.
##
## Per pack: mobs and ground (median L* inside and outside the outlines), step (ground
## less mobs) and shown (the share of the outline where the two differ by SEEN or more).
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
##       --rendering-driver vulkan --resolution 960x540 \
##       res://tools/world/levels/mob_contrast.tscn -- \
##       res://scenes/zones/act3/doirewood.tscn docs/world/levels/act3/doirewood/mob_contrast.json
##
## A third argument (a comma list of pack ids) measures only those, for quick tries.

const CAMERA_SCRIPT := preload("res://scripts/camera/isometric_camera.gd")
const PREVIEW := preload("res://tools/world/levels/zone_preview.gd")
## The picture is read at this size, so a report does not depend on the window.
const SIZE := Vector2i(960, 540)
## Frames for light, fog and shadows to settle after the camera jumps, and after the
## mobs change colour.
const SETTLE := 5
const REPAINT := 2
## How far inside and outside a mob's outline the picture is read, in pixels.
const INSIDE := 3
const OUTSIDE := 6
## The lightness step taken as plain to see on the move. PROPOSED, for Art and Design.
const SEEN := 6.0
const AROUND: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]

var _zone: Node3D
var _rig: Node3D
var _mobs: Array[MeshInstance3D] = []
var _flat := StandardMaterial3D.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <zone.tscn> <out.json> [pack,pack]")
		get_tree().quit(1)
		return
	_run.call_deferred(args)


func _run(args: PackedStringArray) -> void:
	# Drawn at the size it is read at: a third of the pixels of a full frame.
	get_window().content_scale_size = SIZE
	_flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flat.albedo_color = Color(0, 0, 1)
	_flat.disable_fog = true
	_zone = load(args[0]).instantiate()
	add_child(_zone)
	_stop_what_moves()
	var preview: Node = PREVIEW.new()
	preview.call("_add_standins", _zone)
	for n in preview.get_children():
		preview.remove_child(n)
		add_child(n)
		_mobs.append(n as MeshInstance3D)
	preview.free()
	_rig = Node3D.new()
	_rig.set_script(CAMERA_SCRIPT)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	_rig.add_child(cam)
	add_child(_rig)
	var only := args[2].split(",") if args.size() > 2 else PackedStringArray()
	var packs := {}
	for marker in _zone.get_node("Markers/Packs").get_children():
		if only.is_empty() or String(marker.name) in only:
			packs[String(marker.name)] = await _measure((marker as Node3D).position)
			print("%-24s %s" % [marker.name, packs[String(marker.name)]])
	var report := {
		"_doc": "Lightness of mobs against the ground: see tools/world/levels/mob_contrast.gd",
		"zone": args[0],
		"built_sha256": ZoneLoadReport.built_sha256(args[0]),
		"packs": packs
	}
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  ") + "\n")
	f.close()
	get_tree().quit()


## Rain, falling leaves and flames would count as a difference between the two looks.
func _stop_what_moves() -> void:
	Engine.time_scale = 0.0
	for n in _zone.find_children("*", "GPUParticles3D", true, false):
		(n as Node3D).visible = false


func _measure(at: Vector3) -> Dictionary:
	_rig.global_position = at
	var drawn := await _look(null, SETTLE)
	var flat := await _look(_flat, REPAINT)
	var mob := PackedByteArray()
	mob.resize(SIZE.x * SIZE.y)
	for i in range(mob.size()):
		if absi(flat[i * 3 + 2] - drawn[i * 3 + 2]) > 60:
			mob[i] = 1
	var inner: Array[float] = []
	var outer: Array[float] = []
	var shown := 0
	for y in range(OUTSIDE, SIZE.y - OUTSIDE):
		for x in range(OUTSIDE, SIZE.x - OUTSIDE):
			var i := y * SIZE.x + x
			if mob[i] == 0:
				continue
			for d in AROUND:
				var step := d.x + d.y * SIZE.x
				# An outline pixel, with the body behind it and open ground before it.
				if mob[i + step] or mob[i + step * OUTSIDE] or not mob[i - step * INSIDE]:
					continue
				var body := _lightness(drawn, i - step * INSIDE)
				var ground := _lightness(drawn, i + step * OUTSIDE)
				inner.append(body)
				outer.append(ground)
				shown += 1 if absf(ground - body) >= SEEN else 0
	if inner.is_empty():
		return {"mobs": 0.0, "ground": 0.0, "step": 0.0, "shown": 0.0}
	inner.sort()
	outer.sort()
	var dark := inner[inner.size() / 2]
	var light := outer[outer.size() / 2]
	return {
		"mobs": snappedf(dark, 0.1),
		"ground": snappedf(light, 0.1),
		"step": snappedf(light - dark, 0.1),
		"shown": snappedf(float(shown) / inner.size(), 0.01)
	}


func _look(over: Material, frames: int) -> PackedByteArray:
	for m in _mobs:
		m.material_override = over
	for i in range(frames):
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	return img.get_data()


## CIE L* of one sRGB pixel.
func _lightness(rgb: PackedByteArray, i: int) -> float:
	var c := Color8(rgb[i * 3], rgb[i * 3 + 1], rgb[i * 3 + 2]).srgb_to_linear()
	var y := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return 116.0 * pow(y, 1.0 / 3.0) - 16.0 if y > 0.008856 else 903.3 * y

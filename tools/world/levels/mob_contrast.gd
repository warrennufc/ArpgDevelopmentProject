extends Node3D
## Measures how well mobs stand out from the ground at every pack of a zone (World &
## Levels tool, not shipped). "Dark mobs are hard to see" was an eye check in every
## act; this makes it a number, so a dark fight can be found and lit.
##
## The game camera looks at each pack twice: once as the game draws it, painted over in
## the zone's own look (PaintedPicture, without a hero to gather the light), with
## zone_preview.gd's dark capsules standing in for the mobs (a worst case until the
## real creatures exist), and once with the capsules flat blue. The pixels that differ
## are the mobs. Round every mob's outline the picture is then read as lightness (CIE
## L*, 0 black to 100 white, even steps for the eye), just inside and just outside.
##
## Per pack: mobs and ground (median L* inside and outside the outlines), step (ground
## less mobs), shown (the share of the outline where the two differ by SEEN or more) and
## colour (how far apart they are in CIELAB, lightness and hue together).
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
##       --rendering-driver vulkan --fixed-fps 60 --resolution 960x540 \
##       res://tools/world/levels/mob_contrast.tscn -- \
##       res://scenes/zones/act3/doirewood.tscn docs/world/levels/act3/doirewood/mob_contrast.json
##
## A third argument measures only some spots: a comma list of ids for quick tries, or
## a share like 2/4 (the second of four), to split a long run over processes.
##
## With --hero among the arguments it measures the player's own character instead (the
## real model, alone, standing where each pack stands): "Can I find myself?" (#214).
## His lit and his dark side differ by up to 8 L*, so he is turned to every one of FACINGS
## at each spot and the report keeps the worst of them (#291); by_facing has all the steps.
## The hero may be darker or lighter than the ground, so read step without its sign.
## His own light (#227) is kept out: these numbers are for the ground.
## He is also measured on the way itself, every WAY_STEP metres from the entrance to the
## exit, and before every keeper who is open for trade: a town has no packs to stand at.
## His own light (hero_light.gd) is held off, so the number is the ground's work alone;
## add --lit to let it look, settle and stay on, as in play.
## Add --mail to put the riveted coif and hauberk on him: he is darker in them.
## A spot in the list may also be any place on the plan, as name@x@y.

const HERO := preload("res://scenes/player/player.tscn")
const CAMERA_SCRIPT := preload("res://scripts/camera/isometric_camera.gd")
const MAIL := {
	WornGear.Slot.HEAD: preload("res://assets/models/gear/riveted_coif_soldier.glb"),
	WornGear.Slot.CHEST: preload("res://assets/models/gear/riveted_hauberk_soldier.glb"),
}
const PREVIEW := preload("res://tools/world/levels/zone_preview.gd")
## The picture is read at this size, so a report does not depend on the window.
const SIZE := Vector2i(960, 540)
## The hero stands alone in the middle: the sides of the picture say nothing about him.
## The height stays, because wet ground mirrors what stands up the screen.
const HERO_SIZE := Vector2i(400, 540)
## Frames for light, fog and shadows to settle after the camera jumps, and after the
## mobs change colour.
const SETTLE := 2
const REPAINT := 1
## Metres of the way through between two looks at the hero.
const WAY_STEP := 10.0
## Which ways the hero is turned at every spot, in degrees.
const FACINGS: Array[int] = [0, 90, 180, 270]
## How far inside and outside a mob's outline the picture is read, in pixels.
const INSIDE := 3
const OUTSIDE := 6
## Frames the hero gets to fall into its standing pose before the clock stops.
const POSE := 30
## How far a foot reaches down the picture from the hero's own position, in pixels.
const TOES := 8
## Drawn frames for his own light to look at the picture, switch and settle. After
## an arrival it swings for about 3 s of play before it holds (Design, #343): fewer
## looks stopped in the middle of the swing and read it far too weak.
const LIGHT_LOOKS := 40
## It stands still, and the wait is over, once its strength has moved by no more than
## LIGHT_REST over this many frames (each worth half a look).
const LIGHT_STILL := 14
const LIGHT_REST := 0.05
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
## What each of them wears itself, if anything.
var _own := {}
var _for_hero := false
var _hero: Player
var _light: HeroLight
var _lit := false
var _mail := false
var _flat := StandardMaterial3D.new()
var _size := SIZE


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var hero := args.has("--hero")
	if hero:
		args.remove_at(args.find("--hero"))
	_lit = args.has("--lit")
	if _lit:
		args.remove_at(args.find("--lit"))
	_mail = args.has("--mail")
	if _mail:
		args.remove_at(args.find("--mail"))
	if args.size() < 2:
		push_error("usage: -- <zone.tscn> <out.json> [pack,name@x@y] [--hero [--lit] [--mail]]")
		get_tree().quit(1)
		return
	_run.call_deferred(args, hero)


func _run(args: PackedStringArray, hero: bool) -> void:
	_open(args[0], hero)
	if not painted_as(_rig, args[0]):
		push_error("the camera does not show %s in its painted picture" % args[0])
		get_tree().quit(1)
		return
	var packs := {}
	for marker in _zone.get_node("Markers/Packs").get_children():
		packs[String(marker.name)] = (marker as Node3D).position
	var way := await _way() if hero else {}
	var only := args[2] if args.size() > 2 else ""
	way.merge(_places(only))
	var spots := packs.merged(way)
	_keep_only(spots, only)
	var found := {}
	for id: String in spots:
		found[id] = await _measure(spots[id])
		print("%-24s %s" % [id, found[id]])
	var report := {
		"_doc":
		(
			"Lightness of %s against the ground: see tools/world/levels/mob_contrast.gd"
			% ("the hero" if hero else "mobs")
		),
		"zone": args[0],
		"built_sha256": ZoneLoadReport.built_sha256(args[0]),
		"picture_sha256": MobContrastReport.picture_sha256(args[0]),
		"packs": _pick(found, packs)
	}
	if hero:
		report["way"] = _pick(found, way)
		report["facings"] = FACINGS
		report["own_light"] = _lit
		report["mail"] = _mail
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  ") + "\n")
	f.close()
	get_tree().quit()


## Loads the zone and the game camera over it, with nothing moving.
func _open(zone: String, hero: bool) -> void:
	# Drawn at the size it is read at: a third of the pixels of a full frame.
	_size = HERO_SIZE if hero else SIZE
	get_window().size = _size
	get_window().content_scale_size = _size
	_flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flat.albedo_color = Color(0, 0, 1)
	_flat.disable_fog = true
	_zone = load(zone).instantiate()
	add_child(_zone)
	_for_hero = hero
	if not hero:
		_add_mobs()
	for m in _mobs:
		_own[m] = m.material_override
	_stop_what_moves()
	_rig = Node3D.new()
	_rig.set_script(CAMERA_SCRIPT)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	_rig.add_child(cam)
	add_child(_rig)


## Whether a camera rig shows the painted picture, in the zone's own look: the report's
## picture_sha256 says so, and a picture switched off would pass for a brighter one.
static func painted_as(rig: Node, zone: String) -> bool:
	for picture: PaintedPicture in rig.find_children("*", "PaintedPicture", true, false):
		var look := PaintedPicture.look_of(MobContrastReport.zone_id(zone))
		return picture._rect.is_visible_in_tree() and picture.look == look
	return false


## The spots along the way through and before the open keepers, by name.
func _way() -> Dictionary:
	var out := {}
	var from: Vector3 = (_zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var to: Vector3 = (_zone.get_node("Markers/Exit") as Node3D).global_position
	var map := get_world_3d().navigation_map
	while NavigationServer3D.map_get_closest_point(map, from) == Vector3.ZERO:
		await get_tree().physics_frame
	var stations := ZoneRoute.stations(map, from, to, WAY_STEP)
	for i in range(stations.size()):
		out["way_%03dm" % roundi(i * WAY_STEP)] = stations[i]
	var services := _zone.get_node_or_null("Markers/Services")
	for s in services.get_children() if services else []:
		if s.get_meta("open", false):
			# A step before the keeper, where the hero stands to trade.
			var keeper := s as Node3D
			out["at_" + String(s.name)] = keeper.global_position - keeper.basis.z * 1.8
	return out


## The places of a list written as name@x@y, by that whole text.
func _places(only: String) -> Dictionary:
	var out := {}
	var map := get_world_3d().navigation_map
	for one in only.split(","):
		var part := one.split("@")
		if part.size() == 3:
			var at := Vector3(float(part[1]), 0.0, -float(part[2]))
			out[one] = NavigationServer3D.map_get_closest_point_to_segment(
				map, at + Vector3.UP * 60.0, at + Vector3.DOWN * 60.0
			)
	return out


## Drops every spot not asked for: "" is all of them, "2/4" the second of four shares.
func _keep_only(spots: Dictionary, only: String) -> void:
	var share := only.split("/")
	var ids := spots.keys()
	for i in range(ids.size()):
		if only.is_empty():
			continue
		if share.size() == 2 and i % int(share[1]) == int(share[0]) - 1:
			continue
		if share.size() != 2 and String(ids[i]) in only.split(","):
			continue
		spots.erase(ids[i])


func _pick(found: Dictionary, wanted: Dictionary) -> Dictionary:
	var out := {}
	for id in wanted:
		if found.has(id):
			out[id] = found[id]
	return out


func _add_mobs() -> void:
	var preview: Node = PREVIEW.new()
	preview.call("_add_standins", _zone)
	for n in preview.get_children():
		preview.remove_child(n)
		add_child(n)
		_mobs.append(n as MeshInstance3D)
	preview.free()


## A new hero for every look, so nothing of the last spot is left in his pose: not the
## breath he was on, nor the step he took to turn, nor the swing of his shirt.
func _stand_hero(at: Vector3, facing: int) -> void:
	if _hero:
		_hero.free()
	_hero = HERO.instantiate()
	# This scheme never turns him toward the mouse, so he keeps the way he is put.
	_hero.control_scheme = Player.ControlScheme.CLICK_TO_MOVE
	_hero.position = at + Vector3.UP * 0.05
	_hero.rotation.y = deg_to_rad(facing)
	add_child(_hero)
	_dress()
	_rig.global_position = at
	# Measured without the light he carries (hero_light.gd): the ground must do it alone.
	_light = _hero.model.light
	_light.set_process(false)
	if not _lit:
		_light.blind_strength = 0.0
	# The clock runs while he lands: his body follows on the physics tick. Nothing is read
	# until he stands, so nothing is drawn: several times faster.
	Engine.time_scale = 1.0
	RenderingServer.render_loop_enabled = false
	for i in range(POSE):
		await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true
	Engine.time_scale = 0.0
	_mobs.clear()
	_own.clear()
	for n in _hero.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).is_visible_in_tree():
			_mobs.append(n as MeshInstance3D)
			_own[n] = (n as MeshInstance3D).material_override
	_light.snap()
	var strengths: Array[float] = []
	for i in range(LIGHT_LOOKS if _lit else 0):
		# An answer takes two drawn frames to come back, so half a look's time a
		# frame eases the light as far per answer as in play.
		await RenderingServer.frame_post_draw
		_light._process(HeroLight.LOOK_EVERY / 2.0)
		strengths.append(_light.strength)
		var last := strengths.slice(-LIGHT_STILL)
		if last.size() == LIGHT_STILL and last.max() - last.min() <= LIGHT_REST:
			break


func _dress() -> void:
	for slot: WornGear.Slot in MAIL if _mail else {}:
		_hero.model.gear.wear(slot, MAIL[slot])


## The nearest ground the hero can stand on: an ambusher waits out in the water.
func _footing(at: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	var foot := NavigationServer3D.map_get_closest_point(map, at)
	return foot if foot != Vector3.ZERO else at


## Rain, falling leaves and flames would count as a difference between the two looks.
func _stop_what_moves() -> void:
	Engine.time_scale = 0.0
	for n in _zone.find_children("*", "GPUParticles3D", true, false):
		(n as Node3D).visible = false
	# Fog keeps nine tenths of the last picture, which here is another spot's.
	var sky := get_world_3d().environment
	if sky:
		sky.volumetric_fog_temporal_reprojection_enabled = false


func _measure(at: Vector3) -> Dictionary:
	if not _for_hero:
		_rig.global_position = at
		return await _read()
	var looks: Array[Dictionary] = []
	for facing in FACINGS:
		await _stand_hero(_footing(at), facing)
		looks.append(await _read())
	return worst(looks)


## One look out of several: the one with the smallest step, but with the least outline and
## the least colour of them all, so a spot passes only if he can be seen from every side.
static func worst(looks: Array[Dictionary]) -> Dictionary:
	var out := looks[0]
	for look in looks:
		if absf(look["step"]) < absf(out["step"]):
			out = look
	out = out.duplicate()
	for look in looks:
		out["shown"] = minf(out["shown"], look["shown"])
		out["colour"] = minf(out["colour"], look["colour"])
	out["by_facing"] = looks.map(func(look: Dictionary) -> float: return look["step"])
	return out


## Reads the picture as it stands: the bodies' own look against the same one in blue.
func _read() -> Dictionary:
	var drawn := await _look(null, SETTLE)
	var flat := await _look(_flat, REPAINT)
	var mob := PackedByteArray()
	mob.resize(_size.x * _size.y)
	# Below his feet lies his reflection in wet ground, which is not him.
	var last_row := _size.y
	if _hero:
		var feet := get_viewport().get_camera_3d().unproject_position(_hero.global_position)
		last_row = mini(_size.y, int(feet.y) + TOES)
	for i in range(last_row * _size.x):
		if absi(flat[i * 3 + 2] - drawn[i * 3 + 2]) > 60:
			mob[i] = 1
	var inner: Array[float] = []
	var outer: Array[float] = []
	var inner_at := PackedInt32Array()
	var outer_at := PackedInt32Array()
	var shown := 0
	for y in range(OUTSIDE, _size.y - OUTSIDE):
		for x in range(OUTSIDE, _size.x - OUTSIDE):
			var i := y * _size.x + x
			if mob[i] == 0:
				continue
			for d in AROUND:
				var step := d.x + d.y * _size.x
				# An outline pixel, with the body behind it and open ground before it.
				if mob[i + step] or mob[i + step * OUTSIDE] or not mob[i - step * INSIDE]:
					continue
				var body := _lightness(drawn, i - step * INSIDE)
				var ground := _lightness(drawn, i + step * OUTSIDE)
				inner.append(body)
				outer.append(ground)
				inner_at.append(i - step * INSIDE)
				outer_at.append(i + step * OUTSIDE)
				shown += 1 if absf(ground - body) >= SEEN else 0
	if inner.is_empty():
		return {"mobs": 0.0, "ground": 0.0, "step": 0.0, "shown": 0.0, "colour": 0.0}
	inner.sort()
	outer.sort()
	var dark := inner[inner.size() / 2]
	var light := outer[outer.size() / 2]
	return {
		"mobs": snappedf(dark, 0.1),
		"ground": snappedf(light, 0.1),
		"step": snappedf(light - dark, 0.1),
		"shown": snappedf(float(shown) / inner.size(), 0.01),
		"colour": snappedf(_lab(drawn, inner_at).distance_to(_lab(drawn, outer_at)), 0.1)
	}


## Paints the bodies flat, or gives them their own colours back.
func _wear(over: Material) -> void:
	for m in _mobs:
		m.material_override = over if over else _own.get(m)


func _look(over: Material, frames: int) -> PackedByteArray:
	_wear(over)
	for i in range(frames):
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_size() != _size:
		img.resize(_size.x, _size.y, Image.INTERPOLATE_BILINEAR)
	return img.get_data()


## The median CIELAB colour of some pixels: how far apart two of these are says whether
## hue tells them apart where lightness alone does not (Design's rule for the way, #214).
func _lab(rgb: PackedByteArray, pixels: PackedInt32Array) -> Vector3:
	var axes := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for i in pixels:
		var c := Color8(rgb[i * 3], rgb[i * 3 + 1], rgb[i * 3 + 2]).srgb_to_linear()
		var x := _cube(c.r * 0.4339 + c.g * 0.3762 + c.b * 0.1899)
		var y := _cube(c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722)
		var z := _cube(c.r * 0.0178 + c.g * 0.1095 + c.b * 0.8727)
		axes[0].append(116.0 * y - 16.0)
		axes[1].append(500.0 * (x - y))
		axes[2].append(200.0 * (y - z))
	var out := Vector3.ZERO
	for k in range(3):
		var axis: PackedFloat32Array = axes[k]
		axis.sort()
		out[k] = axis[axis.size() / 2]
	return out


func _cube(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0


## CIE L* of one sRGB pixel.
func _lightness(rgb: PackedByteArray, i: int) -> float:
	var c := Color8(rgb[i * 3], rgb[i * 3 + 1], rgb[i * 3 + 2]).srgb_to_linear()
	var y := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return 116.0 * pow(y, 1.0 / 3.0) - 16.0 if y > 0.008856 else 903.3 * y

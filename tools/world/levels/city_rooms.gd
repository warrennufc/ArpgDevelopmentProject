extends RefCounted
## What stands in the doors and windows of the Act 4 houses (World & Levels tool, not
## shipped): the fire of a burning room behind charred frames, a barred door and shutters
## where people locked up and fled, a dark room where nobody did. It fills the openings
## that city_facade.gd has cut. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const FACADE := preload("res://tools/world/levels/city_facade.gd")
const CHAR := Color(0.03, 0.025, 0.022, 0.0)
const BOARD := Color(0.2, 0.145, 0.095, 0.0)
const BOARD_DARK := Color(0.13, 0.095, 0.065, 0.0)
const IRON := Color(0.07, 0.068, 0.07, 0.0)
const DARK := Color(0.012, 0.011, 0.012, 0.0)
const MULLION := Color(0.4, 0.38, 0.34, 0.0)
const BLOCKING := Color(0.42, 0.41, 0.39, 0.21)
## Bars stand near the wall's face: deeper in, the jamb hid one side of them.
const BARS_AT := -0.07
## A window no taller than this has uprights only: with a bar as well they drew a letter.
const SMALL_WINDOW := 0.8
## And one as low as this is left empty: two stumps in it looked out like a pair of eyes.
const LOW_WINDOW := 0.5
## Vertex colour green is heat in city_fire.gdshader: the fire is hottest at its foot, and
## under the head of an opening it is mostly smoke.
const HOT := Color(1.0, 0.68, 0.3, 0.0)
const COOLER := Color(0.8, 0.4, 0.06, 0.0)
const SMOKY := Color(0.4, 0.17, 0.02, 0.0)
## Kinds of house with floors and a roof, or enough of them, that a room is dark.
const ROOFED := ["roofed", "burned", "jettied", "tower", "hall"]

var stone: SurfaceTool
var fire: SurfaceTool
var lit: SurfaceTool
var kind := ""
var rng := RandomNumberGenerator.new()


func _init(
	stone_tool: SurfaceTool,
	fire_tool: SurfaceTool,
	lit_tool: SurfaceTool,
	house: String,
	its_seed: int
) -> void:
	stone = stone_tool
	fire = fire_tool
	lit = lit_tool
	kind = house
	rng.seed = its_seed


## Fills every opening of a wall. `shutters` off for windows between timbers, which leave a
## shutter no room to hang.
func fill(wall: RefCounted, shutters := true) -> void:
	for cut: Array in wall.get("openings"):
		var top: float = cut[3]
		if not FACADE.is_lit(cut) and not is_inf(top):
			_walled_up(wall, cut)
			continue
		if is_inf(top):
			# The wall broke off here: fire shows as high as a window, the sky over it.
			top = cut[2] + 0.9
		if fire != null:
			_burning(wall, cut, top)
		elif kind in ROOFED:
			_dark(wall, cut, top)
		if is_inf(cut[3]):
			continue
		if float(cut[2]) > 0.01:
			_window(wall, cut, shutters)
		elif cut[1] - cut[0] > 1.5 and kind != "hall":
			_shop(wall, cut)
		else:
			_door(wall, cut)


## The fire fills the room; it is seen in the plane of the wall's inner face.
func _burning(wall: RefCounted, cut: Array, top: float) -> void:
	var xf: Transform3D = wall.get("xf")
	var z: float = 0.03 - float(wall.get("thick"))
	var foot: float = cut[2]
	var tall := top - foot
	var at := [0.0, 0.4, 1.0]
	var heat := [HOT, COOLER, SMOKY]
	fire.set_normal(xf.basis.z.normalized())
	for k in range(2):
		var y0: float = foot + tall * at[k]
		var y1: float = foot + tall * at[k + 1]
		var v := [
			xf * Vector3(cut[0], y0, z),
			xf * Vector3(cut[1], y0, z),
			xf * Vector3(cut[1], y1, z),
			xf * Vector3(cut[0], y1, z),
		]
		for i: int in [0, 2, 1, 0, 3, 2]:
			fire.set_color(heat[k] if i < 2 else heat[k + 1])
			fire.add_vertex(v[i])


func _dark(wall: RefCounted, cut: Array, top: float) -> void:
	var xf: Transform3D = wall.get("xf")
	var z: float = 0.03 - float(wall.get("thick"))
	KIT.quad(
		stone,
		xf * Vector3(cut[0], cut[2], z),
		xf * Vector3(cut[1], cut[2], z),
		xf * Vector3(cut[1], top, z),
		xf * Vector3(cut[0], top, z),
		DARK,
		xf.basis.z
	)


func _box(wall: RefCounted, at: Vector3, size: Vector3, col: Color) -> void:
	KIT.box(stone, wall.get("xf"), at, size, col)


## A stone mullion in a cold window; where it burns, what is left of a wooden grille.
func _window(wall: RefCounted, cut: Array, shutters: bool) -> void:
	var x: float = (cut[0] + cut[1]) * 0.5
	var y: float = (cut[2] + cut[3]) * 0.5
	var tall: float = cut[3] - cut[2]
	var wide: float = cut[1] - cut[0]
	if fire == null:
		_box(wall, Vector3(x, y, BARS_AT), Vector3(0.09, tall, 0.1), MULLION)
	elif tall > LOW_WINDOW:
		_charred_grille(wall, cut)
	# A shutter left hanging beside some windows.
	if shutters and rng.randf() < 0.35 and not cut[4]:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var at := Vector3(x + side * (wide * 0.5 + 0.2), y, 0.05)
		_boards(wall, at, Vector2(0.36, tall), CHAR if fire != null else BOARD)


## Black against the fire, one upright with bars across it reads as a church cross, however
## many bars it has. So a grille has two uprights, never in the middle, and no whole bar: one
## upright has burned through, and the bar hangs from the other or is gone.
func _charred_grille(wall: RefCounted, cut: Array) -> void:
	var xf: Transform3D = wall.get("xf")
	var wide: float = cut[1] - cut[0]
	var tall: float = cut[3] - cut[2]
	# From here on `u` runs from the side of the whole upright, `v` up from the sill.
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var from: float = cut[0] if side > 0.0 else cut[1]
	var at := func(u: float, v: float, deep := 0.0) -> Vector3:
		return xf * Vector3(from + side * wide * u, float(cut[2]) + tall * v, BARS_AT - deep)
	var whole := rng.randf_range(0.24, 0.31)
	var burned := whole + rng.randf_range(0.38, 0.44)
	KIT.beam(stone, at.call(whole, 0.0), at.call(whole, 1.0), 0.075, CHAR)
	var left := rng.randf_range(0.2, 0.5)
	var hangs := tall > SMALL_WINDOW and rng.randf() < 0.45
	if hangs or rng.randf() < 0.7:
		KIT.beam(stone, at.call(burned, 0.0), at.call(burned + 0.03, left), 0.075, CHAR)
	if rng.randf() < 0.5:
		KIT.beam(stone, at.call(burned, 1.0), at.call(burned - 0.02, 0.86), 0.07, CHAR)
	if hangs:
		# Its far end has dropped on what is left of the burned upright.
		var high := rng.randf_range(0.66, 0.8)
		KIT.beam(stone, at.call(whole, high, 0.03), at.call(burned, left, 0.03), 0.06, CHAR)


## A window somebody walled up long before the fire: rough stone, set back from the face.
func _walled_up(wall: RefCounted, cut: Array) -> void:
	# Dark behind the joints, or the fire inside glowed through them.
	_dark(wall, cut, cut[3])
	var y := float(cut[2])
	while y < float(cut[3]) - 0.02:
		var high := minf(rng.randf_range(0.16, 0.24), float(cut[3]) - y)
		var split: float = lerpf(cut[0], cut[1], rng.randf_range(0.3, 0.7))
		for part: Array in [[cut[0], split], [split, cut[1]]]:
			var middle := Vector3((part[0] + part[1]) * 0.5, y + high * 0.5, -0.15)
			middle.z += rng.randf_range(-0.03, 0.03)
			var size := Vector3(part[1] - part[0] - 0.015, high - 0.015, 0.2)
			var col := BLOCKING.darkened(rng.randf_range(0.0, 0.3))
			col.a = BLOCKING.a
			_box(wall, middle, size, col)
		y += high


## Upright boards with two iron straps across them.
func _boards(wall: RefCounted, at: Vector3, size: Vector2, col: Color) -> void:
	_box(wall, at, Vector3(size.x, size.y, 0.05), col)
	var planks := maxi(2, roundi(size.x / 0.22))
	for k in range(1, planks):
		var x := at.x - size.x * 0.5 + size.x * k / planks
		_box(wall, Vector3(x, at.y, at.z + 0.022), Vector3(0.025, size.y * 0.98, 0.02), DARK)
	for up: float in [-0.3, 0.3]:
		var strap := Vector3(at.x, at.y + size.y * up, at.z + 0.03)
		_box(wall, strap, Vector3(size.x * 0.96, 0.06, 0.025), IRON)


func _door(wall: RefCounted, cut: Array) -> void:
	var spring: float = FACADE.springing(cut)
	var x: float = (cut[0] + cut[1]) * 0.5
	var wide: float = cut[1] - cut[0]
	var shut := kind in ["roofed", "tower"] or (kind == "jettied" and rng.randf() < 0.6)
	if fire == null and shut:
		_boards(wall, Vector3(x, spring * 0.5, -0.24), Vector2(wide, spring), BOARD)
	elif fire != null and rng.randf() < 0.6:
		# The door burned through and what is left of it leans across the way in.
		var xf: Transform3D = wall.get("xf")
		for k in range(2):
			var from := Vector3(cut[0] + wide * (0.12 + 0.45 * k), 0.0, -0.28 - 0.1 * k)
			var over := Vector3(wide * rng.randf_range(0.25, 0.5), 0.0, -0.05)
			over.y = spring * (rng.randf_range(0.75, 1.0) - 0.4 * k)
			KIT.beam(stone, xf * from, xf * (from + over), 0.12 - 0.03 * k, CHAR)


## A shop front: a counter board across the arch, and shutters where it was locked up.
func _shop(wall: RefCounted, cut: Array) -> void:
	var spring: float = FACADE.springing(cut)
	var x: float = (cut[0] + cut[1]) * 0.5
	var wide: float = cut[1] - cut[0]
	if fire == null and kind in ["roofed", "jettied"]:
		_boards(wall, Vector3(x, spring * 0.5, -0.24), Vector2(wide, spring), BOARD_DARK)
	if fire == null and kind == "gutted":
		return
	var col := CHAR if fire != null else BOARD
	_box(wall, Vector3(x, 0.86, 0.02), Vector3(wide + 0.1, 0.07, 0.42), col)
	_box(wall, Vector3(x, 0.42, -0.1), Vector3(wide, 0.8, 0.06), col)
	if fire != null:
		# A lintel beam has dropped into the opening.
		var xf: Transform3D = wall.get("xf")
		var low := rng.randf_range(0.9, 1.2)
		var from := Vector3(cut[0], spring * 1.05, -0.34)
		KIT.beam(stone, xf * from, xf * Vector3(cut[1] - 0.25, low, -0.3), 0.15, CHAR)

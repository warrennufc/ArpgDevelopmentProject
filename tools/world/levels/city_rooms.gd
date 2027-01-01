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
## A window as low as this is left empty: stumps in it looked out like a pair of eyes.
const LOW_WINDOW := 0.5
## Metres from one iron bar of a window to the next, and how thick a bar is.
const BAR_GAP := 0.17
const BAR := 0.04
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


## A stone mullion in a cold window; where it burns, its iron bars or a burned shutter.
func _window(wall: RefCounted, cut: Array, shutters: bool) -> void:
	var x: float = (cut[0] + cut[1]) * 0.5
	var y: float = (cut[2] + cut[3]) * 0.5
	var tall: float = cut[3] - cut[2]
	var wide: float = cut[1] - cut[0]
	if fire == null:
		_box(wall, Vector3(x, y, BARS_AT), Vector3(0.09, tall, 0.1), MULLION)
	elif tall > LOW_WINDOW:
		_burned_window(wall, cut)
	# A shutter left hanging beside some windows.
	if shutters and rng.randf() < 0.35 and not cut[4]:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var at := Vector3(x + side * (wide * 0.5 + 0.2), y, 0.05)
		_boards(wall, at, Vector2(0.36, tall), CHAR if fire != null else BOARD)


## Black against the fire, a few strokes always read as a sign: an upright with a bar across
## it was a church cross, one with its foot left an L, two with a fallen bar an N. So there
## is either a close row of iron bars, all whole and nothing across them, as on any strong
## house's window, or what the fire left of a shutter: a ragged edge along the sill.
func _burned_window(wall: RefCounted, cut: Array) -> void:
	var xf: Transform3D = wall.get("xf")
	var wide: float = cut[1] - cut[0]
	var tall: float = cut[3] - cut[2]
	if rng.randf() < 0.5:
		var bars := maxi(3, roundi(wide / BAR_GAP) - 1)
		for k in range(bars):
			var x := lerpf(cut[0], cut[1], (k + 1.0) / (bars + 1.0))
			# The heat has bent them a little.
			var bent := rng.randf_range(-0.02, 0.02)
			var foot := xf * Vector3(x, cut[2], BARS_AT)
			KIT.beam(stone, foot, xf * Vector3(x + bent, cut[3], BARS_AT), BAR, CHAR)
		return
	_burned_boards(wall, cut, Vector2(0.05, 0.26) * tall, BARS_AT)


## What the fire left of a shutter or a door: boards side by side, each burned off aslant,
## a little higher or lower than the last. `high` is the least and the most of them, metres.
func _burned_boards(wall: RefCounted, cut: Array, high: Vector2, z: float) -> void:
	var xf: Transform3D = wall.get("xf")
	var boards := maxi(4, roundi((cut[1] - cut[0]) / 0.12))
	var up := rng.randf_range(lerpf(high.x, high.y, 0.25), lerpf(high.x, high.y, 0.6))
	var step := (high.y - high.x) * 0.42
	for k in range(boards):
		var x0 := lerpf(cut[0], cut[1], float(k) / boards)
		var x1 := lerpf(cut[0], cut[1], (k + 1.0) / boards)
		var tops: Array[float] = []
		for end in range(2):
			up = clampf(up + rng.randf_range(-step, step), high.x, high.y)
			tops.append(float(cut[2]) + up)
		KIT.quad(
			stone,
			xf * Vector3(x0, cut[2], z),
			xf * Vector3(x1, cut[2], z),
			xf * Vector3(x1, tops[1], z),
			xf * Vector3(x0, tops[0], z),
			CHAR,
			xf.basis.z
		)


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
		_burned_boards(wall, cut, Vector2(0.1, 0.7), -0.28)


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

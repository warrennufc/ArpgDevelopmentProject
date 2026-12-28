extends RefCounted
## What the Solasi's workshops made and used, one piece at a time (World & Levels tool,
## not shipped): cordwood for the furnaces, crated lamp globes, crucibles, carboys in
## wicker, casks, lens blanks, sand and cullet, a cold pot kiln, drying racks, a handcart.
## solasi_yards.gd stands them in the yards and the burned shops.
##
## Every piece stands on the origin of `at`, its front along local +Z, and writes into the
## SurfaceTool set with `into`, for city_stone.gdshader (vertex alpha picks the pattern).
##
## References: the wood-fired glass furnace near Shinrone, Co. Offaly, with its crucible
## sherds and cullet; Agricola's "De re metallica" (1556), book XII, for the glassmakers'
## and distillers' yards; carboys in wicker from 16th-century still-houses. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")

const OAK := Color(0.2, 0.145, 0.1, 0.0)
const BOARD := Color(0.29, 0.235, 0.175, 0.0)
const SPLIT := Color(0.43, 0.33, 0.21, 0.0)
const BARK := Color(0.12, 0.095, 0.075, 0.0)
const IRON := Color(0.095, 0.09, 0.09, 0.0)
const CLAY := Color(0.44, 0.31, 0.235, 0.0)
const STRAW := Color(0.45, 0.365, 0.2, 0.0)
const WICKER := Color(0.31, 0.225, 0.13, 0.0)
const SACKING := Color(0.38, 0.33, 0.25, 0.0)
const COPPER := Color(0.36, 0.185, 0.115, 0.0)
const BRONZE := Color(0.42, 0.33, 0.18, 0.0)
const STONE := Color(0.4, 0.375, 0.335, 0.25)
const SAND := Color(0.5, 0.45, 0.36, 0.0)
const SOOT := Color(0.05, 0.045, 0.042, 0.0)
const DARK := Color(0.03, 0.028, 0.026, 0.0)
## Blue, violet, smoke and clear glass. Never orange (fire) and never green (the hostile).
const GLASS := [
	Color(0.17, 0.23, 0.36, 0.0),
	Color(0.26, 0.21, 0.33, 0.0),
	Color(0.23, 0.25, 0.29, 0.0),
	Color(0.38, 0.42, 0.47, 0.0),
]
## Sooty still-house glass: a big bright bottle on the ground reads as a potion to pick up.
const SMOKED := [
	Color(0.17, 0.145, 0.12, 0.0), Color(0.19, 0.19, 0.2, 0.0), Color(0.115, 0.105, 0.11, 0.0)
]

var rng: RandomNumberGenerator
var st: SurfaceTool


func _init(dice: RandomNumberGenerator) -> void:
	rng = dice


func into(tool: SurfaceTool) -> void:
	st = tool


func _glass() -> Color:
	return GLASS[rng.randi() % GLASS.size()]


func _tone(c: Color, spread := 0.18) -> Color:
	var k := rng.randf_range(1.0 - spread, 1.0 + spread)
	return Color(c.r * k, c.g * k, c.b * k, c.a)


# --- shapes -------------------------------------------------------------------


## A lathe-turned body round local Y: `prof` holds [radius, height] from foot to lip.
## Its normals run smoothly round it, so a pot reads as thrown and not as a nut.
func turned(at: Transform3D, prof: Array, col: Color, sides := 10) -> void:
	for k in range(prof.size() - 1):
		var r0: float = prof[k][0]
		var r1: float = prof[k + 1][0]
		var y0: float = prof[k][1]
		var y1: float = prof[k + 1][1]
		var slant := Vector2(y1 - y0, r0 - r1).normalized()
		for i in range(sides):
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var up := Vector3.UP
			var v := [
				[d0 * r0 + up * y0, d0 * slant.x + up * slant.y],
				[d1 * r0 + up * y0, d1 * slant.x + up * slant.y],
				[d1 * r1 + up * y1, d1 * slant.x + up * slant.y],
				[d0 * r1 + up * y1, d0 * slant.x + up * slant.y],
			]
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal((at.basis * (v[j][1] as Vector3)).normalized())
				st.set_color(col)
				st.add_vertex(at * (v[j][0] as Vector3))


## A round lid or mouth at height y, facing up.
func disc(at: Transform3D, r: float, y: float, col: Color, sides := 10) -> void:
	for i in range(sides):
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		KIT.tri(
			st,
			at * Vector3(0, y, 0),
			at * Vector3(cos(a0) * r, y, sin(a0) * r),
			at * Vector3(cos(a1) * r, y, sin(a1) * r),
			col,
			at.basis * Vector3.UP
		)


## A heap of something loose: `steep` 1 is a cone, lower slumps. Its outline wanders.
func heap(at: Transform3D, r: float, h: float, col: Color, steep := 0.7) -> void:
	var sides := 14
	var rings := 5
	var bump := rng.randf() * 50.0
	var spot := func(i: int, k: int) -> Vector3:
		var a := TAU * (k % sides) / sides
		var t := float(i) / rings
		var out := r * (1.0 + 0.16 * sin(a * 3.0 + bump) + 0.08 * sin(a * 7.0 + bump * 2.0))
		var y := h * (pow(1.0 - t, 1.0 + steep) * (1.0 + 0.1 * sin(a * 2.0 + t * 5.0 + bump)))
		return Vector3(cos(a) * out * t, y - 0.04, sin(a) * out * t)
	for i in range(rings):
		for k in range(sides):
			var q := [
				spot.call(i, k), spot.call(i, k + 1), spot.call(i + 1, k + 1), spot.call(i + 1, k)
			]
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var p0: Vector3 = q[tri[0]]
				var p1: Vector3 = q[tri[1]]
				var p2: Vector3 = q[tri[2]]
				if (p1 - p0).cross(p2 - p0).length_squared() < 1e-9:
					continue
				var turn := [p0, p1, p2] if (p1 - p0).cross(p2 - p0).y < 0.0 else [p0, p2, p1]
				for v: Vector3 in turn:
					var out := Vector3(v.x, 0, v.z).normalized() * h / r
					st.set_normal((at.basis * (out + Vector3.UP)).normalized())
					st.set_color(_shade(col, 0.84 + 0.3 * v.y / h))
					st.add_vertex(at * v)


func _shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


func _box(at: Transform3D, c: Vector3, s: Vector3, col: Color) -> void:
	KIT.box(st, at, c, s, col)


func _bar(at: Transform3D, a: Vector3, z: Vector3, w: float, col: Color) -> void:
	KIT.beam(st, at * a, at * z, w, col)


## A lamp globe as it comes off the pipe: round body, short open neck.
func globe(at: Transform3D, r: float, col: Color) -> void:
	turned(
		at,
		[[r * 0.35, 0.0], [r * 0.9, r * 0.45], [r, r], [r * 0.72, r * 1.65], [r * 0.3, r * 2.0]],
		col,
		8
	)
	turned(at, [[r * 0.3, r * 2.0], [r * 0.38, r * 2.35]], _shade(col, 1.25), 8)


# --- goods ----------------------------------------------------------------------


## Split billets for the furnaces, stacked between two stakes, ends to the front.
func cordwood(at: Transform3D, w: float, h: float) -> void:
	var lying := at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	var y := 0.09
	var row := 0
	while y < h:
		var x := -w * 0.5 + 0.1 + (row % 2) * 0.09
		var top := y > h - 0.34
		while x < w * 0.5 - 0.06:
			var r := rng.randf_range(0.075, 0.11)
			if not (top and rng.randf() < 0.35):
				var z0 := -0.45 + rng.randf_range(-0.05, 0.05)
				var foot := Vector3(x, z0, -y)  # local Y of a lying log runs along +Z
				KIT.prism(st, lying, foot, r, r, 0.9, 5, _tone(BARK, 0.3), _tone(SPLIT, 0.25))
			x += r * 2.0
		y += 0.165
		row += 1
	for sx: float in [-1.0, 1.0]:
		_bar(at, Vector3(sx * w * 0.5, -0.1, 0), Vector3(sx * w * 0.54, h + 0.15, 0), 0.09, OAK)


## An open crate of globes bedded in straw.
func crate(at: Transform3D, w := 1.0) -> void:
	var h := 0.55
	var d := 0.72
	_box(at, Vector3(0, h * 0.42, 0), Vector3(w - 0.08, h * 0.8, d - 0.08), _tone(STRAW))
	for k in range(3):
		var y := 0.09 + k * 0.185
		for sz: float in [-1.0, 1.0]:
			_box(at, Vector3(0, y, sz * d * 0.5), Vector3(w, 0.16, 0.035), _tone(BOARD))
		for sx: float in [-1.0, 1.0]:
			_box(at, Vector3(sx * w * 0.5, y, 0), Vector3(0.035, 0.16, d), _tone(BOARD))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(
				at,
				Vector3(sx * w * 0.5, h * 0.52, sz * d * 0.5),
				Vector3(0.08, h + 0.06, 0.08),
				OAK
			)
	for k in range(int(w * 5.0)):
		if rng.randf() < 0.2:
			continue
		var c := Vector3(-w * 0.5 + 0.17 + (k / 2) * 0.33, h * 0.62, -0.17 + (k % 2) * 0.34)
		var lie := Basis(Vector3(rng.randf(), 0.2, rng.randf()).normalized(), rng.randf() * 0.7)
		globe(at * Transform3D(lie, c), rng.randf_range(0.11, 0.14), _glass())


## Shelves of finished globes against a wall, as high as `h` allows.
func rack(at: Transform3D, w: float, h: float) -> void:
	var y := 0.3
	while y < h - 0.35:
		_box(at, Vector3(0, y, 0), Vector3(w, 0.05, 0.42), _tone(BOARD))
		var x := -w * 0.5 + 0.18
		while x < w * 0.5 - 0.1:
			if rng.randf() < 0.72:
				var r := rng.randf_range(0.085, 0.13)
				var c := Vector3(x, y + 0.02, rng.randf_range(-0.06, 0.08))
				globe(at * Transform3D(Basis(), c), r, _glass())
			x += 0.29
		y += 0.56
	for sx: float in [-1.0, 0.0, 1.0]:
		for sz: float in [-1.0, 1.0]:  # open ends: a solid one reads as a black slab
			_box(at, Vector3(sx * w * 0.5, h * 0.5, sz * 0.19), Vector3(0.07, h, 0.07), OAK)


## Fireclay crucibles stacked mouth down, some cracked and thrown aside. One stack in three
## still stands as the potters left it, the others have come down.
func crucibles(at: Transform3D, wide: int) -> void:
	var neat := rng.randf() < 0.34
	var rows := mini(wide, 3) if neat else rng.randi_range(1, 2)
	var loose := 0.03 if neat else 0.1
	var held := range(wide)  # which places of the row below still hold something up
	for row in range(rows):
		var stand := []
		for k in range(wide - row):
			if not (held.has(k) and held.has(k + 1)) and row > 0:
				continue
			if not neat and rng.randf() < 0.3:
				continue
			stand.append(k)
			var c := Vector3((k - (wide - row - 1) * 0.5) * 0.57, row * 0.43, row * 0.03)
			c += Vector3(rng.randf_range(-loose, loose), 0, rng.randf_range(-loose, loose) * 1.6)
			_crucible(at * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c), true)
		held = stand
	for k in range(2 if neat else rng.randi_range(4, 6)):
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 1.45)
		var c := Vector3(rng.randf_range(-1.0, 1.0), 0.22, rng.randf_range(0.5, 1.2))
		_crucible(at * Transform3D(turn, c), false)


func _crucible(at: Transform3D, mouth_down: bool) -> void:
	var c := _tone(CLAY, 0.28).lerp(SOOT, pow(rng.randf(), 1.5) * 0.75)
	if mouth_down:
		turned(at, [[0.27, 0.0], [0.26, 0.1], [0.2, 0.42]], c, 9)
		disc(at, 0.2, 0.42, _shade(c, 1.15), 9)
	else:
		turned(at, [[0.19, -0.22], [0.27, 0.22]], c, 9)
		disc(at, 0.27, 0.215, _shade(c, 1.2), 9)
		disc(at, 0.21, 0.22, DARK, 9)


## A pot kiln for firing crucibles: a clay dome on a stone ring with a stoke hole.
func pot_kiln(at: Transform3D, h: float, glow: SurfaceTool) -> void:
	KIT.prism(st, at, Vector3(0, -0.2, 0), 1.3, 1.25, 0.65, 12, Color(0.4, 0.36, 0.31, 1.0), STONE)
	var shell := _shade(CLAY, 0.8)
	var top := h - 0.45
	turned(
		at,
		[
			[1.12, 0.45],
			[1.14, 0.45 + top * 0.3],
			[0.9, 0.45 + top * 0.65],
			[0.42, 0.45 + top * 0.95],
			[0.34, h]
		],
		shell,
		14
	)
	disc(at, 0.31, h - 0.02, DARK, 10)
	var mouth := glow if glow != null else st
	var inside := Color(1.0, 0.5, 0.2, 0.0) if glow != null else DARK
	KIT.quad(
		mouth,
		at * Vector3(-0.28, 0.12, 1.3),
		at * Vector3(0.28, 0.12, 1.3),
		at * Vector3(0.24, 0.72, 1.17),
		at * Vector3(-0.24, 0.72, 1.17),
		inside,
		at.basis * Vector3.BACK
	)
	for sx: float in [-1.0, 1.0]:
		_box(at, Vector3(sx * 0.37, 0.4, 1.22), Vector3(0.18, 0.8, 0.24), STONE)
	_box(at, Vector3(0, 0.85, 1.14), Vector3(0.95, 0.18, 0.3), STONE)


## A great round bottle in a wicker basket, stoppered with clay. One in three is broken
## off at the shoulder.
func carboy(at: Transform3D) -> void:
	var r := rng.randf_range(0.27, 0.34)
	var col: Color = _tone(SMOKED[rng.randi() % SMOKED.size()])
	turned(at, [[r * 0.8, 0.0], [r * 1.12, r * 0.5], [r * 1.1, r * 1.1]], _tone(WICKER), 10)
	for y: float in [0.45, 0.8, 1.1]:
		turned(at, [[r * 1.14, r * y], [r * 1.14, r * y + 0.05]], _shade(WICKER, 0.6), 10)
	if rng.randf() < 0.35:
		turned(at, [[r, r * 1.05], [r * 0.88, r * 1.42]], col)
		disc(at, r * 0.95, r * 1.2, DARK)
		return
	turned(at, [[r, r * 1.05], [r * 0.82, r * 1.6], [r * 0.3, r * 2.0], [r * 0.22, r * 2.4]], col)
	turned(at, [[r * 0.28, r * 2.35], [r * 0.24, r * 2.6]], CLAY, 8)
	disc(at, r * 0.24, r * 2.6, CLAY, 8)


## A coopered cask, standing or on its side.
func cask(at: Transform3D, lying := false) -> void:
	var h := rng.randf_range(0.78, 0.95)
	var r := h * 0.33
	var on := at
	if lying:
		on = at * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(h * 0.5, r * 1.1, 0))
	var stave := _tone(Color(0.27, 0.2, 0.135, 0.0), 0.25)
	turned(
		on, [[r * 0.86, 0.0], [r * 1.04, h * 0.3], [r * 1.04, h * 0.7], [r * 0.86, h]], stave, 12
	)
	for y: float in [0.06, 0.27, 0.68, 0.89]:
		var bulge := r * (0.93 if y < 0.1 or y > 0.8 else 1.06)
		turned(on, [[bulge, h * y], [bulge, h * y + 0.05]], IRON, 12)
	disc(on, r * 0.84, h - 0.03, _shade(stave, 1.25), 12)


## Sacks of ash or sand, slumped against each other.
func sacks(at: Transform3D, count: int) -> void:
	for k in range(count):
		var up := 0.36 if k >= 3 else 0.0
		var c := Vector3((k % 3 - 1) * 0.5 + up * 0.6, up, rng.randf_range(-0.12, 0.12))
		var lie := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5))
		lie = lie * Basis(Vector3.RIGHT, rng.randf_range(-0.18, 0.12))
		var on := at * Transform3D(lie.scaled(Vector3(1.0, 1.0, 0.72)), c)
		var cloth := _tone(SACKING, 0.25)
		turned(on, [[0.2, 0.0], [0.28, 0.1], [0.26, 0.38], [0.12, 0.54], [0.05, 0.57]], cloth, 9)
		turned(on, [[0.055, 0.56], [0.12, 0.68]], _shade(cloth, 1.15), 7)


## Broken glass thrown back for the next melt: a bank of shards that take the light.
func cullet(at: Transform3D, r: float) -> void:
	heap(at, r, r * 0.5, Color(0.12, 0.135, 0.17, 0.0), 0.35)
	for k in range(int(r * r * 85.0)):
		var a := rng.randf() * TAU
		var out := r * 1.05 * sqrt(rng.randf())
		var y := r * 0.5 * pow(maxf(1.0 - out / (r * 1.05), 0.0), 1.35)
		var c := Vector3(cos(a) * out, y, sin(a) * out)
		var size := rng.randf_range(0.06, 0.15)
		var turn := rng.randf() * TAU
		var tilt := rng.randf_range(-0.2, 0.9)
		var col := _shade(_glass(), rng.randf_range(0.7, 1.35))
		KIT.tri(
			st,
			at * (c + Vector3(cos(turn) * size, tilt * size, sin(turn) * size)),
			at * (c + Vector3(cos(turn + 1.9) * size, 0.03, sin(turn + 1.9) * size)),
			at * (c + Vector3(cos(turn + 4.2) * size, 0.02, sin(turn + 4.2) * size)),
			col,
			Vector3.UP
		)


## Lens blanks on edge in a slotted trestle, ground pale, one of them split.
func lens_rack(at: Transform3D, count: int, r: float) -> void:
	var w := count * 0.42
	for sz: float in [-1.0, 1.0]:
		_box(at, Vector3(0, 0.22, sz * r * 0.55), Vector3(w + 0.3, 0.12, 0.1), OAK)
		for sx: float in [-1.0, 1.0]:
			_box(at, Vector3(sx * w * 0.5, 0.1, sz * r * 0.55), Vector3(0.12, 0.34, 0.12), OAK)
	for k in range(count):
		if rng.randf() < 0.22:
			continue
		var c := Vector3((k - (count - 1) * 0.5) * 0.42, 0.18 + r, 0)
		var lie := (
			Basis(Vector3.UP, 0.45) * Basis(Vector3.BACK, PI * 0.5 + rng.randf_range(-0.1, 0.1))
		)
		blank(at * Transform3D(lie, c), r * rng.randf_range(0.8, 1.0))


## One lens blank, lying flat on its own axis: a pale disc with a bronze rim.
func blank(at: Transform3D, r: float) -> void:
	var pale := Color(0.36, 0.44, 0.56, 0.0)
	for side: float in [-1.0, 1.0]:
		var on := at * Transform3D(Basis(Vector3.RIGHT, 0.0 if side > 0.0 else PI), Vector3.ZERO)
		turned(on, [[r * 0.93, 0.02], [r * 0.6, 0.035], [r * 0.02, 0.045]], pale, 18)
		turned(on, [[r, 0.05], [r * 0.93, 0.05], [r * 0.92, 0.015]], _shade(BRONZE, 1.2), 18)
	turned(at, [[r, -0.05], [r, 0.05]], BRONZE, 18)


## Poles with cords between them, hung with bundles of herbs or straining cloths.
func drying_rack(at: Transform3D, w: float, h: float, cloths: bool) -> void:
	for z: float in [-0.5, 0.5]:
		for sx: float in [-1.0, 1.0]:
			_bar(at, Vector3(sx * w * 0.5, -0.1, z), Vector3(sx * w * 0.5, h, z * 0.3), 0.08, OAK)
	for z: float in [-0.15, 0.15]:
		_bar(at, Vector3(-w * 0.55, h, z), Vector3(w * 0.55, h, z), 0.05, OAK)
	var x := -w * 0.5 + 0.25
	while x < w * 0.5 - 0.15:
		var z := -0.15 if rng.randf() < 0.5 else 0.15
		if cloths:
			var fall := rng.randf_range(0.45, 0.8) * h
			var hem := z + rng.randf_range(-0.1, 0.16)
			var dye := _tone(SACKING, 0.3).lerp(_glass(), 0.35)
			var a := [Vector3(x - 0.2, h, z), Vector3(x + 0.2, h, z)]
			var c := [Vector3(x + 0.23, h - fall, hem), Vector3(x - 0.17, h - fall * 0.92, hem)]
			for side: float in [1.0, -1.0]:
				KIT.quad(
					st,
					at * a[0],
					at * a[1],
					at * c[0],
					at * c[1],
					dye if side > 0.0 else _shade(dye, 0.7),
					at.basis * Vector3(0, 0.1, side)
				)
			x += 0.52
		else:
			var dead := _tone(Color(0.27, 0.24, 0.15, 0.0), 0.3)
			var on := at * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(x, h, z))
			turned(on, [[0.03, 0.0], [0.05, 0.14], [0.13, 0.42], [0.09, 0.52]], dead, 6)
			x += 0.27


## A handcart, its load slid off, resting on its shafts.
func cart(at: Transform3D) -> void:
	var tip := at * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.62, 0))
	_box(tip, Vector3(0, 0, 0), Vector3(1.05, 0.07, 1.7), _tone(BOARD))
	for sx: float in [-1.0, 1.0]:
		for y: float in [0.13, 0.32]:
			_box(tip, Vector3(sx * 0.52, y, 0), Vector3(0.05, 0.14, 1.65), _tone(BOARD))
		_bar(tip, Vector3(sx * 0.42, -0.05, 0.6), Vector3(sx * 0.36, -0.12, 2.35), 0.08, OAK)
		_wheel(at * Transform3D(Basis(), Vector3(sx * 0.68, 0.56, -0.1)), 0.56)
	_box(tip, Vector3(0, 0.22, -0.82), Vector3(1.05, 0.34, 0.05), _tone(BOARD))


func _wheel(at: Transform3D, r: float) -> void:
	for k in range(12):
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		_bar(at, Vector3(0, sin(a0), cos(a0)) * r, Vector3(0, sin(a1), cos(a1)) * r, 0.09, OAK)
		if k % 2 == 0:
			_bar(at, Vector3.ZERO, Vector3(0, sin(a0), cos(a0)) * r, 0.05, OAK)
	_bar(at, Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), 0.16, OAK)


## A bench with a small alembic, a mortar and a few crocks left on it.
func work_bench(at: Transform3D, w: float) -> void:
	_box(at, Vector3(0, 0.8, 0), Vector3(w, 0.09, 0.75), _tone(BOARD))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(at, Vector3(sx * (w * 0.5 - 0.1), 0.38, sz * 0.28), Vector3(0.1, 0.78, 0.1), OAK)
	var on := at * Transform3D(Basis(), Vector3(-w * 0.28, 0.85, 0))
	turned(
		on, [[0.2, 0.0], [0.24, 0.12], [0.16, 0.3], [0.07, 0.4], [0.13, 0.5], [0.02, 0.6]], COPPER
	)
	_bar(on, Vector3(0.08, 0.48, 0), Vector3(0.5, 0.2, 0.06), 0.045, COPPER)
	var x := 0.15
	while x < w * 0.5 - 0.12:
		var c := at * Transform3D(Basis(), Vector3(x, 0.85, rng.randf_range(-0.2, 0.2)))
		if rng.randf() < 0.5:
			globe(c, rng.randf_range(0.08, 0.12), _glass())
		else:
			turned(c, [[0.08, 0.0], [0.11, 0.1], [0.08, 0.22]], _tone(CLAY, 0.3), 8)
			disc(c, 0.07, 0.2, DARK, 8)
		x += 0.3


## An open bay: posts, a plate and a lean-to roof with slates gone from it.
func lean_to(at: Transform3D, w: float, d: float, h: float) -> void:
	for sx: float in [-1.0, 0.0, 1.0]:
		var x := sx * (w * 0.5 - 0.1)
		_bar(at, Vector3(x, -0.2, d * 0.5), Vector3(x, h * 0.78, d * 0.5), 0.15, OAK)
		_bar(at, Vector3(x, -0.2, -d * 0.5), Vector3(x, h, -d * 0.5), 0.15, OAK)
		_bar(at, Vector3(x, h, -d * 0.55), Vector3(x, h * 0.75, d * 0.62), 0.11, OAK)
	_bar(at, Vector3(-w * 0.5, h * 0.78, d * 0.5), Vector3(w * 0.5, h * 0.78, d * 0.5), 0.13, OAK)
	var slate := Color(0.14, 0.145, 0.165, 0.12)
	var bays := maxi(2, int(w / 0.9))
	var hole := rng.randi() % bays
	for k in range(bays):
		var x0 := -w * 0.53 + w * 1.06 * k / bays
		var x1 := -w * 0.53 + w * 1.06 * (k + 1) / bays
		var down := 0.45 if k == hole else 1.0  # this bay has slid off its laths
		var eave := Vector3(
			0, lerpf(h + 0.07, h * 0.75 + 0.05, down), lerpf(-d * 0.55, d * 0.66, down)
		)
		var ridge := Vector3(0, h + 0.07, -d * 0.55)
		KIT.quad(
			st,
			at * (ridge + Vector3(x0, 0, 0)),
			at * (ridge + Vector3(x1, 0, 0)),
			at * (eave + Vector3(x1, 0, 0)),
			at * (eave + Vector3(x0, 0, 0)),
			slate,
			at.basis * Vector3(0, 1, 0.2)
		)
		_bar(at, eave + Vector3(x0, -0.04, 0), eave + Vector3(x1, -0.04, 0), 0.06, OAK)


## Books and charts carried out and stacked, the top ones slid off and lying open.
func books(at: Transform3D, h: float) -> void:
	var skins := [
		Color(0.27, 0.11, 0.08, 0.0), Color(0.12, 0.15, 0.25, 0.0), Color(0.26, 0.2, 0.12, 0.0)
	]
	var page := Color(0.56, 0.51, 0.4, 0.0)
	for pile in range(4):
		var c := Vector3(-0.8 + pile * 0.5, 0.0, rng.randf_range(-0.2, 0.25))
		var y := 0.06
		var top := h * rng.randf_range(0.4, 1.0)
		while y < top:
			var thick := rng.randf_range(0.08, 0.14)
			var turn := Basis(Vector3.UP, rng.randf_range(-0.35, 0.35))
			var on := at * Transform3D(turn, c + Vector3(0, y, 0))
			var skin: Color = _tone(skins[rng.randi() % 3], 0.25)
			_box(on, Vector3.ZERO, Vector3(0.4, thick, 0.3), skin)
			_box(on, Vector3(0.02, 0, 0.012), Vector3(0.38, thick * 0.7, 0.3), page)
			y += thick + 0.005
	for k in range(9):
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var c := Vector3(rng.randf_range(-1.2, 1.2), 0.07, rng.randf_range(0.3, 1.1))
		var on := at * Transform3D(turn, c)
		for sx: float in [-1.0, 1.0]:
			KIT.quad(
				st,
				on * Vector3(0, 0, -0.14),
				on * Vector3(0, 0, 0.14),
				on * Vector3(sx * 0.2, 0.05, 0.14),
				on * Vector3(sx * 0.2, 0.05, -0.14),
				_tone(page, 0.2),
				Vector3.UP
			)


## A graduated ring from some instrument, cut down for its bronze and left lying, the far
## side sunk in the earth. It must lie: standing up, a ring reads as a portal.
func bronze_ring(at: Transform3D, r: float) -> void:
	var lie := at * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.1, 0))
	var dull := _shade(BRONZE, 0.62)
	for k in range(26):
		if k in [4, 5, 6]:
			continue
		var a0 := TAU * k / 26.0
		var a1 := TAU * (k + 1) / 26.0
		var p0 := Vector3(cos(a0), 0, sin(a0)) * r
		var p1 := Vector3(cos(a1), 0, sin(a1)) * r
		_bar(lie, p0, p1, 0.1, dull)
		_bar(lie, p0 * 0.9, p0 * 1.03 + Vector3(0, 0.05, 0), 0.03, _shade(dull, 1.3))


## A stone hearth against a wall, its hood standing as high as `h`.
func hearth(at: Transform3D, h: float) -> void:
	var jamb := Color(0.42, 0.385, 0.34, 0.25)
	for sx: float in [-1.0, 1.0]:
		_box(at, Vector3(sx * 0.85, 0.6, 0.35), Vector3(0.3, 1.2, 0.7), jamb)
	_box(at, Vector3(0, 0.05, 0.45), Vector3(1.9, 0.14, 1.0), _shade(jamb, 0.8))
	_box(at, Vector3(0, 0.62, 0.04), Vector3(1.4, 1.2, 0.08), SOOT)
	if h > 1.5:
		_box(at, Vector3(0, 1.3, 0.38), Vector3(2.1, 0.24, 0.82), jamb)
		KIT.column(
			st, at, -0.9, 0.9, 0.0, 0.55, 1.42, h, h - 0.25, Color(0.4, 0.36, 0.31, 1.0), jamb
		)
	for k in range(5):
		var c := Vector3(rng.randf_range(-0.5, 0.5), 0.17, rng.randf_range(0.2, 0.6))
		_bar(at, c, c + Vector3(rng.randf_range(-0.4, 0.4), 0.05, 0.2), 0.08, SOOT)


## Long blowpipes and shears leaned together on a rail.
func pipes(at: Transform3D, h: float) -> void:
	_bar(at, Vector3(-0.6, 0, 0), Vector3(-0.6, h * 0.62, 0), 0.08, OAK)
	_bar(at, Vector3(0.6, 0, 0), Vector3(0.6, h * 0.62, 0), 0.08, OAK)
	_bar(at, Vector3(-0.7, h * 0.6, 0), Vector3(0.7, h * 0.6, 0), 0.06, OAK)
	for k in range(6):
		var x := -0.5 + k * 0.2 + rng.randf_range(-0.05, 0.05)
		var lean := rng.randf_range(-0.12, 0.12)
		_bar(at, Vector3(x, 0.02, 0.42), Vector3(x + lean, h * 0.95, -0.2), 0.035, IRON)

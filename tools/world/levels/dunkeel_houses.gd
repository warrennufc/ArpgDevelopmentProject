extends "res://tools/world/levels/dunkeel_buildings.gd"
## Dunkeel's houses (World & Levels tool, not shipped): drystone with every shutter
## pulled to, and no two neighbours alike. The layout's `roof` picks the kind:
##   crow    slate between crow-stepped gables, the constable's sort of house
##   thatch  a low house under a thick, round-shouldered straw coat
##   hipped  the same coat, brought down over both ends
##   jetty   an oak-framed upper floor standing out over the street
##   broken  slate fallen in at one end, bare rafters, snow lying indoors
##   hoist   slate with a hoist door in its front and a beam to haul by
## The snow on them is modelled. A house with a fire has melted its roof bare from
## the chimney down; on a cold one it lies whole, so the roofs tell who is at home.
##
## References: docs/art/inspiration/2026-12-26-act2-dunkeel, Irish tower-house towns
## (Carlingford's Mint, Rothe House, Kilkenny's crow steps), Agricola's mine
## buildings, docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

const LIMEWASH := Color(0.4, 0.375, 0.34, 0.1)
const STRAW := Color(0.25, 0.195, 0.12, 0.47)
const ROPE := Color(0.33, 0.28, 0.19, 0.1)
## Depth of the straw coat, metres.
const COAT := 0.34
## Metres between two points of a snow sheet.
const FINE := 0.27
## How far slates and straw hang out past the wall.
const EAVE := 0.36

## This house: half length, half depth, eaves, rise of the roof, and its kind.
var _a := 0.0
var _w := 0.0
var _eaves := 0.0
var _rise := 0.0
var _kind := ""
## Where its chimney goes through the roof (local x), and whether a fire is lit.
var _flue := 0.0
var _warm := false
var _snow: SurfaceTool
var _fall := FastNoiseLite.new()
## Dice of the straw's own, so that a new tuft does not re-deal the rest of the house.
var _dice := RandomNumberGenerator.new()


func _init(dresser: Object) -> void:
	super(dresser)
	_fall.seed = 19
	_fall.frequency = 0.22
	_fall.fractal_octaves = 3


func house(holder: Node, c: Dictionary) -> void:
	begin(c["pos"], c["face"])
	_snow = SurfaceTool.new()
	_snow.begin(Mesh.PRIMITIVE_TRIANGLES)
	_kind = c["roof"]
	_dice.seed = hash(c["id"])
	_a = float(c["size"][0]) * 0.5
	_w = float(c["size"][1]) * 0.5
	_eaves = c["eaves"]
	_rise = _w * (1.18 if _coat() else 1.02)
	_flue = -_a + (1.5 if _coat() else 0.55)
	_warm = c["smoke"]
	var warm: bool = c["slits"] > 0
	var tone := vary(RUBBLE, 0.12)
	_walls(c, tone, warm)
	_gables(tone)
	_foot(tone)
	_cover()
	_chimney(tone, c["smoke"])
	if _kind == "hoist":
		_hoist_door(tone)
	_doorway(_w, warm)
	_finish_house(holder, "House_%s" % c["id"])


func _coat() -> bool:
	return _kind in ["thatch", "hipped"]


func _finish_house(holder: Node, id: String) -> void:
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("stone_mat"))
	if lit:
		mesh = fire.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, d.call("pane_mat"))
	mesh = _snow.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, d.call("crag_mat"))
	b.save_res(mesh, "mesh_%s" % id.to_lower())
	b.call(
		"_prop_body",
		holder,
		id,
		mesh,
		xf,
		box_shape(Vector3(_a * 2.0, 6.0, _w * 2.0)),
		Transform3D(Basis(), Vector3(0, 2.4, 0))
	)


# --- walls --------------------------------------------------------------------


func _walls(c: Dictionary, tone: Color, warm: bool) -> void:
	var hatch: bool = c["id"] == "chandlery"
	var win := "slit" if warm else "shut"
	var left := [-_a * 0.66, -_a * 0.66 + 0.95, [[1.0, 1.85, "hatch" if hatch else win]]]
	if hatch:
		left = [-_a * 0.7, -_a * 0.7 + 1.7, [[0.95, 1.95, "hatch"]]]
	var door := [-0.1, 0.95, [[-0.6, 1.95, "door" if warm else "cold_door"]]]
	var right := [_a * 0.56, _a * 0.56 + 0.8, [[1.05, 1.8, win if c["slits"] > 1 else "shut"]]]
	var top := _eaves
	if _kind == "jetty":
		top = 2.55
		_upper_floor(top)
	elif _eaves > 4.0:
		left[2].append([_eaves - 1.5, _eaves - 0.65, win])
		right[2].append([_eaves - 1.5, _eaves - 0.65, "slit" if warm else "shut"])
	pierced(-_a, _a, -1.2, top, _w, tone, [left, door, right])
	KIT.quad(
		st,
		Vector3(-_a, -1.2, -_w),
		Vector3(_a, -1.2, -_w),
		Vector3(_a, _eaves, -_w),
		Vector3(-_a, _eaves, -_w),
		tone,
		Vector3.FORWARD
	)


## Oak posts and braces with limewashed clay between, standing out over the street on
## the ends of its own floor beams.
func _upper_floor(foot: float) -> void:
	var out := _w + 0.42
	for k in range(int(_a * 2.0 / 0.62)):
		var x := -_a + 0.3 + k * 0.62
		KIT.beam(
			st, Vector3(x, foot - 0.02, _w - 0.3), Vector3(x, foot - 0.02, out + 0.14), 0.19, OAK
		)
	KIT.beam(st, Vector3(-_a, foot + 0.16, out), Vector3(_a, foot + 0.16, out), 0.24, OAK)
	KIT.quad(
		st,
		Vector3(-_a, foot, _w),
		Vector3(_a, foot, _w),
		Vector3(_a, foot, out),
		Vector3(-_a, foot, out),
		OAK,
		Vector3.DOWN
	)
	var y0 := foot + 0.28
	pierced(
		-_a,
		_a,
		y0,
		_eaves + 0.1,
		out - 0.04,
		LIMEWASH,
		[
			[-_a * 0.6, -_a * 0.6 + 0.9, [[_eaves - 1.35, _eaves - 0.55, "slit"]]],
			[_a * 0.3, _a * 0.3 + 0.9, [[_eaves - 1.35, _eaves - 0.55, "slit"]]],
		]
	)
	for s in [-1.0, 1.0]:
		KIT.quad(
			st,
			Vector3(s * _a, foot, _w),
			Vector3(s * _a, foot, out),
			Vector3(s * _a, _eaves + 0.1, out),
			Vector3(s * _a, _eaves + 0.1, _w),
			LIMEWASH,
			Vector3(s, 0, 0)
		)
	KIT.beam(st, Vector3(-_a, _eaves, out), Vector3(_a, _eaves, out), 0.22, OAK)
	var posts := [-_a + 0.1, -_a * 0.6 - 0.14, -_a * 0.6 + 1.04, -0.05, _a * 0.3 - 0.14]
	posts += [_a * 0.3 + 1.04, _a - 0.1]
	for x: float in posts:
		KIT.beam(st, Vector3(x, y0, out), Vector3(x, _eaves, out), 0.19, vary(OAK))
	# Curved braces, paired at the corners and the middle post.
	for q in [[-_a + 0.1, 1.0], [_a - 0.1, -1.0], [-0.05, 1.0], [-0.05, -1.0]]:
		var x: float = q[0]
		var s: float = q[1]
		var knee := Vector3(x + s * 0.18, y0 + 0.75, out + 0.01)
		KIT.beam(st, Vector3(x, _eaves - 0.35, out + 0.01), knee, 0.13, OAK)
		KIT.beam(st, knee, Vector3(x + s * 0.72, y0 + 0.02, out + 0.01), 0.13, OAK)


func _gables(tone: Color) -> void:
	if _kind == "hipped":
		for s in [-1.0, 1.0]:
			_end_wall(s, _eaves, tone)
		return
	for s in [-1.0, 1.0]:
		_end_wall(s, _eaves, tone)
		var x: float = _a * s
		var peak := Vector3(x, _eaves + _rise, 0)
		var front := _w + (0.42 if _kind == "jetty" else 0.0)
		KIT.tri(
			st, Vector3(x, _eaves, -_w), Vector3(x, _eaves, front), peak, tone, Vector3(s, 0, 0)
		)
		if _kind == "crow":
			_crow_steps(s)


func _end_wall(s: float, top: float, tone: Color) -> void:
	var x: float = _a * s
	KIT.quad(
		st,
		Vector3(x, -1.2, -_w),
		Vector3(x, -1.2, _w),
		Vector3(x, top, _w),
		Vector3(x, top, -_w),
		tone,
		Vector3(s, 0, 0)
	)


## The gable stands up through the slates and climbs in steps, each with its own cap.
func _crow_steps(s: float) -> void:
	var n := 6
	var turn := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(s * (_a - 0.12), 0, 0))
	for side in [-1.0, 1.0]:
		for k in range(n):
			var z0: float = side * _w * (1.0 - float(k) / n)
			var z1: float = side * _w * (1.0 - float(k + 1) / n)
			var y := _eaves + _rise * float(k + 1) / n + 0.2
			KIT.column(
				st, turn, minf(z0, z1), maxf(z0, z1), -0.24, 0.2, _eaves - 0.3, y, y, TOWER, BLOCK
			)
			var mid := (z0 + z1) * 0.5
			var wide := absf(z1 - z0) + 0.1
			box(
				Vector3(s * (_a - 0.1), y + 0.05, mid), Vector3(0.62, 0.12, wide), vary(BLOCK, 0.12)
			)
			_cushion(
				Vector3(s * (_a - 0.1), y + 0.1, mid),
				Vector3(0.56, rng.randf_range(0.1, 0.2), wide)
			)
	box(Vector3(s * (_a - 0.1), _eaves + _rise + 0.42, 0), Vector3(0.5, 0.5, 0.42), BLOCK)
	_cushion(Vector3(s * (_a - 0.1), _eaves + _rise + 0.66, 0), Vector3(0.5, 0.2, 0.42))


## Big stones at the foot and a long one at each corner.
func _foot(_tone: Color) -> void:
	for k in range(int(_a * 3.4)):
		var x := lerpf(-_a, _a, (k + 0.5) / int(_a * 3.4))
		if absf(x - 0.42) > 0.8:
			KIT.rock(st, on_ground(x, _w + 0.08, 0.05), Vector3(0.34, 0.24, 0.24), BLOCK, rng)
	var high := 2.4 if _kind == "jetty" else _eaves
	for s in [-1.0, 1.0]:
		for k in range(int(high / 0.62)):
			var long := 0.62 if k % 2 else 0.38
			box(
				Vector3(s * (_a - long * 0.5 + 0.03), 0.2 + k * 0.62, _w - 0.1),
				Vector3(long, 0.3, 0.28),
				vary(BLOCK, 0.15)
			)


func _chimney(tone: Color, smoke: bool) -> void:
	var top := _eaves + _rise + (0.6 if _coat() else 0.9)
	KIT.column(
		st, Transform3D(), _flue - 0.5, _flue + 0.4, -0.45, 0.45, _eaves, top, top, tone, BLOCK
	)
	box(Vector3(_flue - 0.05, top + 0.05, 0), Vector3(1.1, 0.14, 1.1), BLOCK)
	if smoke:
		for s in [-0.2, 0.18]:
			box(Vector3(_flue - 0.05 + s, top + 0.24, 0), Vector3(0.26, 0.3, 0.3), TAR)
		source("smoke", Vector3(_flue - 0.05, top + 0.4, 0))
	else:
		_cushion(Vector3(_flue - 0.05, top + 0.1, 0), Vector3(1.0, 0.34, 1.0))


# --- the roof's own surface ---------------------------------------------------


## How long the roof is on either side of the middle, at `up` (0 eaves, 1 ridge).
func _length(up: float) -> float:
	match _kind:
		"crow":
			return _a - 0.3
		"thatch":
			return _a + 0.2
		"hipped":
			return lerpf(_a + 0.3, _a * 0.42, up)
	return _a + 0.24


## A point of the roof: t runs -1 to 1 along it, up from the eaves to the ridge, side
## 1 is the street's. Old roofs sag between their rafters, straw most of all.
func _on_roof(t: float, up: float, side: float) -> Vector3:
	var out := _w + EAVE
	if _kind == "jetty" and side > 0.0:
		out += 0.42
	var slope := _rise / _w
	var x := t * _length(up)
	var sag := -0.16 * cos(t * PI * 0.5) * up - 0.04 * sin(t * 6.0 + _a)
	var y := _eaves + 0.1 - slope * EAVE + (_rise + slope * EAVE) * up
	if _coat():
		# A round shoulder at the eaves and a rolled ridge.
		y += COAT * (0.35 + 0.65 * smoothstep(0.0, 0.22, up)) - 0.12 * smoothstep(0.86, 1.0, up)
		sag *= 1.5
	return Vector3(x, y + sag, side * out * (1.0 - up))


func _fallen_in(t: float, up: float, side: float) -> bool:
	## Where the broken roof's slates are gone.
	if _kind != "broken" or side < 0.0:
		return false
	var edge := 0.1 + 0.16 * sin(up * 9.0) + 0.07 * sin(up * 23.0)
	return t > edge and t < 0.9 + 0.05 * sin(up * 17.0) and up > 0.2 + 0.07 * sin(t * 21.0)


func _cover() -> void:
	var col := STRAW if _coat() else SLATE
	var cols := maxi(int(_a * 2.0 / (0.36 if _kind == "broken" else 0.8)), 6)
	var rows := 12 if _kind == "broken" else 6 if _coat() else 3
	for side in [-1.0, 1.0]:
		for i in range(cols):
			for j in range(rows):
				var t0 := lerpf(-1.0, 1.0, float(i) / cols)
				var t1 := lerpf(-1.0, 1.0, float(i + 1) / cols)
				var u0 := float(j) / rows
				var u1 := float(j + 1) / rows
				if _fallen_in((t0 + t1) * 0.5, (u0 + u1) * 0.5, side):
					continue
				# UV.x: how much it looks up, told to the shader so that it paints no
				# snow of its own: ours is modelled.
				st.set_uv(Vector2(2.0, 0.0))
				KIT.quad(
					st,
					_on_roof(t0, u0, side),
					_on_roof(t1, u0, side),
					_on_roof(t1, u1, side),
					_on_roof(t0, u1, side),
					vary(col, 0.0 if _coat() else 0.04),
					Vector3(0, 1, side)
				)
				if j == 0:
					var under := Vector3(0, -0.14 if not _coat() else -COAT * 0.9, 0)
					var in_a := Vector3(0, 0, -side * (0.1 if _coat() else 0.0))
					KIT.quad(
						st,
						_on_roof(t0, 0, side),
						_on_roof(t1, 0, side),
						_on_roof(t1, 0, side) + under + in_a,
						_on_roof(t0, 0, side) + under + in_a,
						Color(col.r * 0.7, col.g * 0.7, col.b * 0.7, col.a if _coat() else 0.1),
						Vector3(0, 0, side)
					)
				st.set_uv(Vector2.ZERO)
		_blanket(side)
	if _kind == "hipped":
		_hips(col)
	else:
		_verges()
	if not _coat():
		_ridge()
	else:
		_spars()
	if _kind == "broken":
		_bare_rafters()
	for x in range(int(_a * 2.0 / 0.8)):
		if _coat():
			break
		var at := -_a + 0.3 + x * 0.8
		var foot := _on_roof(clampf(at / _length(0.0), -1, 1), 0.0, 1.0)
		KIT.beam(
			st, Vector3(at, foot.y + 0.42, _w - 0.1), foot + Vector3(0, -0.12, -0.05), 0.1, OAK
		)
	var lip0 := _on_roof(-0.98, 0.0, 1.0) + Vector3(0, -0.12, 0)
	var lip1 := _on_roof(0.98, 0.0, 1.0) + Vector3(0, -0.12, 0)
	if _coat():
		lip0.y -= COAT * 0.7
		lip1.y -= COAT * 0.7
	icicles(lip0, lip1, 6.0 if _warm else 2.5, 0.75 if _warm else 0.4)


## The straw comes down over both ends.
func _hips(col: Color) -> void:
	for s in [-1.0, 1.0]:
		for j in range(6):
			var u0 := j / 6.0
			var u1 := (j + 1) / 6.0
			st.set_uv(Vector2(2.0, 0.0))
			KIT.quad(
				st,
				_on_roof(s, u0, 1.0),
				_on_roof(s, u0, -1.0),
				_on_roof(s, u1, -1.0),
				_on_roof(s, u1, 1.0),
				vary(col, 0.0 if _coat() else 0.04),
				Vector3(s, 0.6, 0)
			)
			st.set_uv(Vector2.ZERO)
		var a := _on_roof(s, 0.0, 1.0)
		var e := _on_roof(s, 0.0, -1.0)
		var under := Vector3(-s * 0.1, -COAT * 0.9, 0)
		KIT.quad(st, a, e, e + under, a + under, STRAW * 0.7, Vector3(s, 0, 0))


## The edge over a gable: a barge board under slate, the cut ends of the straw under
## thatch.
func _verges() -> void:
	if _kind == "crow":
		return
	for s in [-1.0, 1.0]:
		for side in [-1.0, 1.0]:
			for j in range(6):
				var p := _on_roof(s, j / 6.0, side)
				var q := _on_roof(s, (j + 1) / 6.0, side)
				if _coat():
					var under := Vector3(-s * 0.08, -COAT, 0)
					KIT.quad(
						st,
						p,
						q,
						q + under,
						p + under,
						STRAW * Color(0.7, 0.7, 0.7, 1),
						Vector3(s, 0, 0)
					)
				else:
					KIT.beam(st, p - Vector3(0, 0.08, 0), q - Vector3(0, 0.08, 0), 0.17, GREY_OAK)


func _ridge() -> void:
	var long := _length(1.0)
	for k in range(int(long * 2.0 / 0.5)):
		var x := -long + 0.25 + k * 0.5
		if _fallen_in(x / long, 0.95, 1.0) and k % 3:
			continue
		var at := _on_roof(x / long, 1.0, 1.0)
		box(at + Vector3(0, 0.04, 0), Vector3(0.48, 0.16, 0.34), vary(BLOCK, 0.12))


## Hazel rods pegged over the ridge and stones hung on ropes along the eaves: what
## keeps straw on a roof in a gorge.
func _spars() -> void:
	for side in [-1.0, 1.0]:
		var n := int(_a * 2.0 / 0.7)
		for k in range(n):
			var t0 := lerpf(-0.94, 0.94, float(k) / n)
			var t1 := lerpf(-0.94, 0.94, float(k + 1) / n)
			var lift := Vector3(0, 0.03, 0)
			KIT.beam(
				st,
				_on_roof(t0, 0.84, side) + lift,
				_on_roof(t1, 0.94, side) + lift,
				0.045,
				GREY_OAK
			)
			KIT.beam(
				st,
				_on_roof(t0, 0.94, side) + lift,
				_on_roof(t1, 0.84, side) + lift,
				0.045,
				GREY_OAK
			)
		_rope_net(side)
		_wisps(side)


## Straw rope, knotted into a net: lines down the slope that wander, each to a stone at
## the eaves, and lines along it that hang slack between them.
func _rope_net(side: float) -> void:
	var lift := Vector3(0, 0.035, 0)
	var many := int(_a * 2.0 / 1.15)
	var downs := []
	for k in range(many):
		var t := lerpf(-0.88, 0.88, (k + 0.5) / many) + _dice.randf_range(-0.05, 0.05)
		var lean := _dice.randf_range(-0.05, 0.05)
		downs.append([t, lean])
		var prev := _on_roof(t, 0.84, side) + lift
		for up: float in [0.74, 0.62, 0.48, 0.34, 0.2, 0.08, 0.0]:
			var bend := lean * (0.84 - up) + 0.012 * sin(up * 11.0 + k * 2.0)
			var p := _on_roof(t + bend, up, side) + lift
			# The last stretch, over the lip, would stand up through the snow.
			if up > 0.0 or not _under_snow(prev, side):
				_lay_rope(prev, p, 0.05, side)
			prev = p
		if _under_snow(prev, side):
			# It comes out from under the snow's lip.
			prev += Vector3(0, -0.38, side * 0.02)
		var hang := prev + Vector3(0, _dice.randf_range(-0.42, -0.3), side * 0.03)
		KIT.beam(st, prev, hang, 0.04, ROPE)
		KIT.rock(st, hang, Vector3(0.17, 0.15, 0.14), BLOCK, rng)
	for up: float in [0.22, 0.45, 0.66]:
		var high := up + _dice.randf_range(-0.03, 0.03)
		for k in range(-1, many):
			var t0: float = -0.99
			var t1: float = 0.99
			if k >= 0:
				t0 = downs[k][0] + downs[k][1] * (0.84 - up)
			if k < many - 1:
				t1 = downs[k + 1][0] + downs[k + 1][1] * (0.84 - up)
			var slack := _dice.randf_range(0.015, 0.045)
			var prev := _on_roof(t0, high, side) + lift
			for j in range(1, 5):
				var s := j / 4.0
				var hung := high - slack * 4.0 * s * (1.0 - s)
				var p := _on_roof(lerpf(t0, t1, s), hung, side) + lift
				_lay_rope(prev, p, 0.045, side)
				prev = p


## Snow covers whatever lies on the straw there.
func _under_snow(p: Vector3, side: float) -> bool:
	var up := clampf(1.0 - absf(p.z) / (_w + EAVE), 0.0, 1.0)
	return _depth(p, up, side) > 0.02


func _lay_rope(from: Vector3, to: Vector3, thick: float, side: float) -> void:
	if not (_under_snow(from, side) and _under_snow(to, side)):
		KIT.beam(st, from, to, thick, ROPE)


## Straw pulled out of the coat by the wind: small flat tufts that lie down the slope and
## stand off it, and a ragged fringe where the coat was cut at the eaves.
func _wisps(side: float) -> void:
	for k in range(int(_a * 34.0)):
		var fringe := k % 3 == 0
		var t := _dice.randf_range(-0.97, 0.97)
		var up := 0.015 if fringe else _dice.randf_range(0.05, 0.9)
		var long := _dice.randf_range(0.16, 0.34)
		var root := _on_roof(t, up, side)
		if _under_snow(root, side):
			continue
		var tip := _on_roof(
			t + _dice.randf_range(-0.09, 0.09) / _a, maxf(up - long / _w, 0.0), side
		)
		tip += Vector3(0, _dice.randf_range(0.02, 0.09), side * 0.02)
		if fringe:
			tip = (
				root
				+ Vector3(
					_dice.randf_range(-0.07, 0.07), -long, side * _dice.randf_range(0.0, 0.09)
				)
			)
		var half := Vector3(_dice.randf_range(0.03, 0.075), 0, 0)
		if _under_snow(tip, side):
			continue
		var tone := STRAW * _dice.randf_range(0.7, 1.45)
		tone.a = 0.1
		KIT.tri(st, root - half, root + half, tip, tone, Vector3(0, 1, side))


## What stands when the slates have gone in: rafters, some snapped, over a dark room
## with snow on its floor and a heap of broken slate.
func _bare_rafters() -> void:
	var x0 := -_a + 0.2
	var x1 := _a - 0.12
	var floor_y := 1.3
	KIT.quad(
		st,
		Vector3(x0, floor_y, -_w + 0.1),
		Vector3(x1, floor_y, -_w + 0.1),
		Vector3(x1, floor_y, _w - 0.1),
		Vector3(x0, floor_y, _w - 0.1),
		DARK,
		Vector3.UP
	)
	for side in [-1.0, 1.0]:
		KIT.quad(
			st,
			Vector3(x0, floor_y, side * (_w - 0.4)),
			Vector3(x1, floor_y, side * (_w - 0.4)),
			Vector3(x1, _eaves, side * (_w - 0.4)),
			Vector3(x0, _eaves, side * (_w - 0.4)),
			RUBBLE * Color(0.5, 0.5, 0.5, 1),
			Vector3(0, 0, -side)
		)
		KIT.quad(
			st,
			Vector3(x0, _eaves, side * _w),
			Vector3(x1, _eaves, side * _w),
			Vector3(x1, _eaves, side * (_w - 0.4)),
			Vector3(x0, _eaves, side * (_w - 0.4)),
			BLOCK,
			Vector3.UP
		)
	KIT.quad(
		st,
		Vector3(x1, floor_y, -_w),
		Vector3(x1, floor_y, _w),
		Vector3(x1, _eaves + _rise * 0.9, 0.1),
		Vector3(x1, _eaves + _rise * 0.9, -0.1),
		RUBBLE * Color(0.5, 0.5, 0.5, 1),
		Vector3.LEFT
	)
	# The far slope from inside: boards, nearly black.
	KIT.quad(
		st,
		Vector3(x0, _eaves, -_w + 0.1),
		Vector3(x1, _eaves, -_w + 0.1),
		Vector3(x1, _eaves + _rise - 0.1, 0),
		Vector3(x0, _eaves + _rise - 0.1, 0),
		OAK * Color(0.5, 0.5, 0.5, 1),
		Vector3(0, -1, 1)
	)
	for k in range(7):
		var t := lerpf(0.12, 0.92, k / 6.0) + rng.randf_range(-0.02, 0.02)
		var foot := _on_roof(t, 0.12, 1.0) - Vector3(0, 0.1, 0)
		var head := _on_roof(t, 1.0, 1.0) - Vector3(0, 0.08, 0)
		if k in [1, 4]:
			head = foot.lerp(head, rng.randf_range(0.35, 0.6))
			KIT.beam(
				st,
				head + Vector3(0.1, 0.3, -0.5),
				Vector3(head.x + 0.4, floor_y, 0.2),
				0.12,
				GREY_OAK
			)
		KIT.beam(st, foot, head, 0.13, vary(GREY_OAK))
		if rng.randf() < 0.7:
			_drift_line(foot.lerp(head, 0.05), foot.lerp(head, 0.8), 0.09)
	for up in [0.42, 0.72]:
		KIT.beam(
			st,
			_on_roof(0.1, up, 1.0),
			_on_roof(0.62 if up > 0.5 else 0.9, up, 1.0),
			0.08,
			vary(GREY_OAK)
		)
	for k in range(26):
		var at := Vector3(
			rng.randf_range(0.2, x1 - 0.3), floor_y + rng.randf() * 0.25, rng.randf_range(-1.2, 1.4)
		)
		var lean := Basis.from_euler(
			Vector3(rng.randfn(0, 0.5), rng.randf() * TAU, rng.randfn(0, 0.5))
		)
		KIT.box(st, Transform3D(lean, at), Vector3.ZERO, Vector3(0.42, 0.04, 0.3), vary(SLATE, 0.3))
	_heap(Vector3(_a * 0.55, floor_y - 0.05, 0.0), Vector3(_a * 0.42, 0.75, _w * 0.7))


# --- modelled snow ------------------------------------------------------------


## How deep the snow lies at a place on the roof; below zero there is none.
func _depth(p: Vector3, up: float, side: float) -> float:
	var at := Vector2(p.x + xf.origin.x, p.z * 1.4 + xf.origin.z)
	var n := _fall.get_noise_2dv(at)
	var small := _fall.get_noise_2dv(at * 5.0 + Vector2(40, 7))
	var deep := 0.15 + 0.2 * n + 0.09 * small
	if _coat():
		deep += 0.05
	# It slides, and lies deepest above the eaves.
	deep += 0.07 * (1.0 - up)
	if _warm:
		# The fire's heat goes up the flue and out along the ridge.
		var near := Vector2((p.x - _flue) * 0.75, (1.0 - up) * _w * 1.3).length()
		var melt := 1.0 - smoothstep(0.8, 5.2, near + n * 3.0 + small * 1.6)
		deep -= 0.52 * melt + 0.12 * up
	elif side > 0.0 and _coat():
		# Straw is too rough for snow to slide off. The wind has scoured it instead: one
		# broad ragged patch, and a smaller one lower down.
		for bald: Array in [[0.24, 0.56, 1.7, 0.3], [-0.42, 0.3, 1.0, 0.2]]:
			var off := Vector2((p.x - _a * bald[0]) / bald[2], (up - bald[1]) / bald[3])
			var worn := off.length() + n * 0.8 + small * 1.0
			deep -= 0.42 * (1.0 - smoothstep(0.6, 1.3, worn))
	elif side > 0.0 and _kind != "broken":
		# One slab has slid off a cold roof and left clean slate.
		var gone := (
			Vector2((p.x - _a * 0.3) / 0.9, (up - 0.1) / 0.62).length() + n * 0.9 + small * 0.5
		)
		deep -= 0.4 * (1.0 - smoothstep(0.6, 1.25, gone))
	if _coat():
		# It sags between the ropes that hold the straw down.
		deep += 0.035 * absf(sin(p.x * 2.7))
	return deep


## The snow of one slope as its own sheet, standing off the slates by its depth. Where
## it runs out it dips under them, so its edge is as ragged as the weather made it.
func _blanket(side: float) -> void:
	var cols := int(_a * 2.0 / FINE)
	var span := (_w + EAVE) * 1.45
	var n := int(span / FINE)
	var sheet_rows := []
	var keep := []
	for i in range(cols + 1):
		var t := lerpf(-1.0, 1.0, float(i) / cols)
		var row := []
		var has := []
		for j in range(-2, n + 1):
			var up := maxf(float(j) / n, 0.0)
			var p := _on_roof(t, up, side)
			var deep := _depth(p, up, side)
			# Thin at the gable ends, unless a parapet holds it.
			var end := (1.0 - absf(t)) * _a
			if _kind != "crow":
				deep *= smoothstep(-0.1, 0.35, end)
			if _fallen_in(t, up, side):
				deep = -0.2
			deep = clampf(deep, -0.07, 0.42)
			var lift := Vector3(0, deep, side * deep * 0.35)
			if j < 0:
				# It curls over the eaves and is cut off by its own weight.
				var over := maxf(deep, 0.0)
				lift = Vector3(
					0, over * (0.45 if j == -1 else -0.35), side * over * (0.75 if j == -1 else 0.5)
				)
				if deep < 0.03:
					lift = Vector3(0, -0.07, 0)
			row.append(p + lift)
			has.append(deep)
		sheet_rows.append(row)
		keep.append(has)
	_smooth(sheet_rows, keep, side)


func _smooth(rows: Array, keep: Array, side: float) -> void:
	var m: int = rows[0].size()
	var normal := func(i: int, j: int) -> Vector3:
		var along: Vector3 = rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
		var rise: Vector3 = rows[i][mini(j + 1, m - 1)] - rows[i][maxi(j - 1, 0)]
		var n := along.cross(rise).normalized()
		return -n if n.dot(Vector3(0, 1, side)) < 0.0 else n
	for i in range(rows.size() - 1):
		for j in range(m - 1):
			var deepest := maxf(
				maxf(keep[i][j], keep[i + 1][j]), maxf(keep[i][j + 1], keep[i + 1][j + 1])
			)
			if deepest < 0.0:
				continue
			_patch(
				[rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]],
				[
					normal.call(i, j),
					normal.call(i + 1, j),
					normal.call(i + 1, j + 1),
					normal.call(i, j + 1)
				]
			)


## Four corners of smooth snow with their normals.
func _patch(p: Array, n: Array) -> void:
	for q: Array in [[0, 1, 2], [0, 2, 3]]:
		var f: Vector3 = ((p[q[2]] as Vector3) - p[q[0]]).cross((p[q[1]] as Vector3) - p[q[0]])
		if f.length_squared() < 1e-10:
			continue
		var out: bool = f.dot((n[q[0]] as Vector3) + n[q[1]] + n[q[2]]) >= 0.0
		for k: int in q if out else [q[0], q[2], q[1]]:
			_snow.set_normal(n[k])
			_snow.set_color(Color.WHITE)
			_snow.add_vertex(p[k])


## A pad of snow on a flat top, foot at c: a dome with square shoulders.
func _cushion(c: Vector3, size: Vector3) -> void:
	_dome(c, size, 6)


func _heap(c: Vector3, size: Vector3) -> void:
	_dome(c, size * Vector3(2, 1, 2), 9)


func _dome(c: Vector3, size: Vector3, n: int) -> void:
	var at := func(i: int, j: int) -> Vector3:
		var x := lerpf(-1.0, 1.0, float(i) / n)
		var z := lerpf(-1.0, 1.0, float(j) / n)
		var y := pow(maxf((1.0 - pow(absf(x), 4.0)) * (1.0 - pow(absf(z), 4.0)), 0.0), 0.6)
		var lump := 1.0 + 0.8 * _fall.get_noise_2d((c.x + x) * 4.0, (c.z + z) * 4.0)
		return c + Vector3(x * size.x * 0.5, y * size.y * lump - 0.015, z * size.z * 0.5)
	var normal := func(i: int, j: int) -> Vector3:
		var dx: Vector3 = at.call(mini(i + 1, n), j) - at.call(maxi(i - 1, 0), j)
		var dz: Vector3 = at.call(i, mini(j + 1, n)) - at.call(i, maxi(j - 1, 0))
		return dz.cross(dx).normalized()
	for i in range(n):
		for j in range(n):
			_patch(
				[at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)],
				[
					normal.call(i, j),
					normal.call(i + 1, j),
					normal.call(i + 1, j + 1),
					normal.call(i, j + 1)
				]
			)


## Snow along the top of a beam.
func _drift_line(a: Vector3, e: Vector3, thick: float) -> void:
	KIT.beam(st, a + Vector3(0, thick, 0), e + Vector3(0, thick, 0), thick * 1.3, SNOW)


# --- the hoist ----------------------------------------------------------------


## A gabled door high in the front, for hauling sacks and gear up by rope.
func _hoist_door(tone: Color) -> void:
	var x := _a * 0.1
	var half := 0.85
	var z := _w + 0.12
	var foot := _eaves - 0.9
	var top := _eaves + 1.15
	KIT.column(
		st,
		Transform3D(),
		x - half,
		x + half,
		-0.1,
		z,
		foot,
		top,
		top,
		OAK.lerp(GREY_OAK, 0.5),
		GREY_OAK
	)
	KIT.tri(
		st,
		Vector3(x - half, top, z),
		Vector3(x + half, top, z),
		Vector3(x, top + 0.75, z),
		OAK.lerp(GREY_OAK, 0.4),
		Vector3.BACK
	)
	opening([x - 0.42, x + 0.42, foot + 0.35, top - 0.15], z + 0.2, tone, "shut")
	for s in [-1.0, 1.0]:
		var low := Vector3(x + s * (half + 0.22), top - 0.2, z + 0.3)
		var high := Vector3(x, top + 0.82, z + 0.3)
		var far := Vector3(0, 0, -z - 0.5)
		KIT.quad(st, low, high, high + far, low + far, SLATE, Vector3(s, 1, 0))
		KIT.beam(st, low, high, 0.14, GREY_OAK)
		var rows := []
		for i in range(8):
			var row := []
			for j in range(6):
				var p: Vector3 = low.lerp(high, j / 5.0) + far * (i / 7.0) * 0.92
				var deep := (
					0.12 + 0.1 * _fall.get_noise_2d(p.x * 2.0, p.z * 2.0) + 0.05 * (1.0 - j / 5.0)
				)
				row.append(p + Vector3(s * deep * 0.4, deep if i > 0 else deep * 0.2, 0))
			rows.append(row)
		_smooth_side(rows, s)
	var arm := Vector3(x, top + 0.42, z + 1.5)
	KIT.beam(st, Vector3(x, top + 0.42, z - 0.4), arm, 0.18, OAK)
	KIT.beam(st, Vector3(x, top - 0.35, z + 0.05), arm - Vector3(0, 0.05, 0.6), 0.12, OAK)
	_drift_line(Vector3(x, top + 0.46, z + 0.35), arm, 0.08)
	KIT.beam(st, arm - Vector3(0, 0, 0.15), arm - Vector3(0, 2.1, 0.15), 0.04, GREY_OAK)
	KIT.cone(st, Transform3D(), arm - Vector3(0, 0.3, 0.15), 0.14, 0.2, 8, IRON)
	KIT.beam(st, arm - Vector3(0.0, 2.1, 0.15), arm - Vector3(0.12, 2.28, 0.15), 0.05, IRON)


func _smooth_side(rows: Array, s: float) -> void:
	var m: int = rows[0].size()
	for i in range(rows.size() - 1):
		for j in range(m - 1):
			var n := Vector3(s * 0.7, 1.0, 0.25 if i == 0 else 0.0).normalized()
			_patch([rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]], [n, n, n, n])

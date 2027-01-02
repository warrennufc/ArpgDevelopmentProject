extends "res://tools/world/levels/dunkeel_stone.gd"
## Dunkeel's gate at the bridge's end and the parapet on the gorge's lip (World &
## Levels tool, not shipped).
## References: the barbican drums of Trim Castle and the town gate at Fethard (battered
## foot, corbelled wall-walk, rubble with big proud stones); the cope stones of Connemara
## field walls; docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

const SHELL := 0.8  # how thick the fallen drum's wall is
## [from angle, height] round the thrown-down drum. Three parts in five of it stand whole;
## over that one break runs down from behind the lit loop to the outer side, a course at
## a time, and up again at the back.
const BREAK := [
	[-1.5, 2.6],
	[-1.22, 2.25],
	[-0.9, 1.74],
	[0.8, 2.12],
	[1.07, 2.5],
	[1.36, 2.9],
	[TAU - 1.5, 2.9]
]


func gatehouse(holder: Node, id: String, pos: Array) -> void:
	## Two drums on the gorge's lip and a timber fighting-gallery between them, the
	## portcullis hauled up. The right-hand drum was thrown down and never cleared: a whole
	## one would hide the hero for eight metres of the lane behind it. The way through is
	## open to the sky and lies along the camera's line.
	begin_out(pos, 10.0)
	_whole_drum(-4.4, 2.45, 7.6)
	_fallen_drum(4.5, 2.3, 2.9)
	_gallery()
	_portcullis()
	# On the town side: hung before him it lit the hero as brightly as the ground.
	lantern(Vector3(1.6, 2.66, -1.3), "gate lantern")
	KIT.beam(st, Vector3(1.6, 2.66, -0.6), Vector3(1.6, 2.66, -1.35), 0.06, IRON)
	for s in [-1.0, 1.0]:
		_chain(Vector3(s * 1.8, 4.3, 0.95), Vector3(s * 1.65, 1.05, 5.6), 0.5)
	# The gate's cresset stands on the taller drum.
	_cresset(Vector3(-4.4, 8.0, 0.9))
	source("cresset", Vector3(-4.4, 9.1, 0.9))
	var node := finish(holder, "LM_%s" % id)
	_shade_with(node, _gate_shade())
	for q in [["Left", -4.4, 2.4], ["Right", 4.5, 2.25]]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(q[1], 2.0, 0)
		b.add(node, body, "%sDrum" % q[0])
		var cs := CollisionShape3D.new()
		cs.shape = b.call("_cyl", q[2], 10.0)
		b.add(body, cs, "Shape")


## The gate's shadow: two drums, the merlons of the whole one, the gallery on its posts.
func _gate_shade() -> SurfaceTool:
	var shape := _shade_shape()
	var t := Transform3D()
	KIT.prism(shape, t, Vector3(-4.4, -1.2, 0), 2.35, 2.2, 8.6, 14, OAK, OAK)
	for k in range(9):
		var ang := TAU * (k + 0.5) / 9.0
		var at := Vector3(-4.4 + cos(ang) * 2.15, 7.6, sin(ang) * 2.15)
		KIT.box(
			shape,
			Transform3D(Basis(Vector3.UP, -ang), at),
			Vector3.ZERO,
			Vector3(0.4, 1.2, 0.7),
			OAK
		)
	KIT.prism(shape, t, Vector3(4.5, -1.2, 0), 2.2, 2.05, 2.8, 14, OAK, OAK)
	KIT.box(shape, t, Vector3(0, 4.5, 0.9), Vector3(4.4, 1.0, 0.06), OAK)
	KIT.beam(shape, Vector3(-2.4, 4.04, -0.75), Vector3(2.4, 4.04, -0.75), 0.26, OAK)
	for s in [-1.0, 1.0]:
		for z in [0.6, -0.6]:
			KIT.beam(shape, Vector3(s * 1.95, -0.6, z), Vector3(s * 1.95, 5.0, z), 0.26, OAK)
	return shape


# --- timber -------------------------------------------------------------------


## Two frames of oak and between them a planked breast with a slit to watch by.
func _gallery() -> void:
	for s in [-1.0, 1.0]:
		for z in [0.6, -0.6]:
			_balk(Vector3(s * 1.95, -0.6, z), Vector3(s * 1.95, 5.0, z), 0.36, vary(OAK, 0.1))
			_strap(Vector3(s * 1.95, 3.55, z), Vector3.UP, 0.38)
			_strap(Vector3(s * 1.95, 0.75, z), Vector3.UP, 0.38, 0.16)
		_balk(Vector3(s * 1.95, 2.75, 0.6), Vector3(s * 0.85, 4.0, 0.6), 0.27, vary(OAK, 0.1))
	for z in [0.78, -0.75]:
		_balk(Vector3(-2.4, 4.04, z), Vector3(2.4, 4.04, z), 0.36, OAK)
	for x in [-1.45, 0.0, 1.45]:
		_strap(Vector3(x, 4.04, 0.78), Vector3.RIGHT, 0.36, 0.13)
	# Broad planks of uneven length and thickness.
	var x := -2.15
	while x < 2.1:
		var w := minf(rng.randf_range(0.27, 0.46), 2.16 - x)
		var mid := x + w * 0.5
		var z := 0.9 + rng.randf_range(-0.02, 0.03)
		var low := 4.2 - rng.randf_range(0.0, 0.07)
		var tone := vary(OAK.lerp(GREY_OAK, rng.randf() * 0.6), 0.2)
		var spans := [[low, 5.0 + rng.randf_range(-0.05, 0.03)]]
		if absf(mid) < 0.84:
			spans = [[low, 4.5], [4.73, spans[0][1]]]
		for h: Array in spans:
			box(Vector3(mid, (h[0] + h[1]) * 0.5, z), Vector3(w + 0.01, h[1] - h[0], 0.1), tone)
		x += w
	KIT.quad(
		glow(),
		Vector3(-0.85, 4.49, 0.8),
		Vector3(0.85, 4.49, 0.8),
		Vector3(0.85, 4.74, 0.8),
		Vector3(-0.85, 4.74, 0.8),
		PANE_HOT,
		Vector3.BACK
	)
	source("slit", Vector3(0, 4.62, 1.0))
	for s in [-1.0, 1.0]:  # iron bands nailed over the planks
		box(Vector3(s * 1.15, 4.62, 0.98), Vector3(0.12, 0.74, 0.04), swept(IRON * 1.5))
		for y in [4.34, 4.62, 4.9]:
			box(Vector3(s * 1.15, y, 1.01), Vector3(0.07, 0.07, 0.05), swept(IRON * 2.6))
	# No roof on it: one would hide the hero stepping into the yard.
	_balk(Vector3(-2.35, 5.0, 0.84), Vector3(2.35, 5.04, 0.84), 0.2, OAK)
	_balk(Vector3(-2.3, 4.75, -0.75), Vector3(2.3, 4.72, -0.75), 0.16, OAK)
	for q: Array in [[-2.1, -0.35, 0.12], [0.05, 1.0, 0.08], [1.3, 2.15, 0.13]]:
		_ledge_snow(q[0], q[1], func(_x: float) -> float: return 5.12, 0.86, 0.17, q[2])
	_ledge_snow(-1.9, 1.2, func(_x: float) -> float: return 4.82, -0.75, 0.11, 0.07)
	_ice_row(Vector3(-2.2, 3.9, 0.9), Vector3(2.2, 3.9, 0.9), 17, 0.75)


## A straight drift from x0 to x1 on a ledge whose height is `top` (x -> height).
func _ledge_snow(x0: float, x1: float, top: Callable, z: float, half: float, thick: float) -> void:
	var n := maxi(ceili((x1 - x0) / 0.17), 5)
	var line := PackedVector3Array()
	var side := PackedVector3Array()
	for k in range(n + 1):
		var x := lerpf(x0, x1, float(k) / n)
		line.append(Vector3(x, top.call(x), z))
		side.append(Vector3.BACK)
	_drift(line, side, half, thick)


## Hauled up under the gallery: oak bars shod with iron, two iron-bound rails.
func _portcullis() -> void:
	for k in range(7):
		var x := -1.5 + k * 0.5
		_balk(Vector3(x, 3.2, 0.2), Vector3(x, 4.7, 0.2), 0.15, swept(vary(OAK * 1.15)))
		_balk(Vector3(x, 3.1, 0.2), Vector3(x, 3.3, 0.2), 0.19, swept(IRON * 1.5))
		KIT.cone(st, Transform3D(), Vector3(x, 3.1, 0.2), 0.1, -0.3, 4, swept(IRON * 1.8))
	for y in [3.48, 3.95]:
		_balk(Vector3(-1.75, y, 0.24), Vector3(1.75, y, 0.24), 0.16, swept(IRON * 1.35))


# --- the drums ----------------------------------------------------------------


## The foot of a drum runs out in a batter to a set-off, and the shaft stands back on it.
func _girth(r: float) -> Callable:
	return func(y: float) -> float:
		return r + lerpf(0.2, 0.06, smoothstep(-1.0, 1.0, y)) if y < 1.0 else r - 0.11


func _drum_tone(y: float) -> Color:
	# Great pale stones in the foot, darker rubble in the shaft.
	return _granite(HEWN * Color(1.1, 1.1, 1.1, 1.0) if y < 1.0 else HEWN)


## The dark inside of a drum wall up to `top`; it casts the shadow.
func _heart(x: float, r: float, top: float) -> void:
	var t := Transform3D()
	KIT.prism(st, t, Vector3(x, -7.0, 0), r + 0.3, r + 0.22, 5.8, 20, TOWER, BLOCK)
	if top < 0.9:
		return
	KIT.prism(st, t, Vector3(x, -1.2, 0), r + 0.03, r - 0.14, 2.1, 20, MORTAR, MORTAR)
	KIT.prism(st, t, Vector3(x, 0.9, 0), r - 0.24, r - 0.24, top - 0.9, 20, MORTAR, MORTAR)


func _whole_drum(x: float, r: float, tall: float) -> void:
	_heart(x, r, tall - 0.3)
	var loops := [[1.15, 2.6, true], [1.75, 4.4, false], [0.75, 0.6, false]]
	var o := {"x": x, "r": _girth(r), "tone": _drum_tone}
	_lay_round(
		-0.1,
		PI + 0.1,
		o.merged(
			{"foot": -1.3, "top": func(_a: float) -> float: return 1.02, "size": Vector2(1.15, 0.6)}
		)
	)
	_set_off(x, r, 1.0, 0.0, PI)
	_lay_round(
		-0.1,
		PI + 0.1,
		o.merged(
			{
				"foot": 1.06,
				"top": func(_a: float) -> float: return tall - 1.02,
				"size": Vector2(0.84, 0.47),
				"holes": _loop_holes(loops.slice(0, 2), r)
			}
		)
	)
	for q: Array in loops:
		_arrow_loop(_on_drum(x, q[0], r - 0.05 if q[1] > 1.0 else r + 0.12, q[1]), q[2])
	_crown(x, r, tall)


## Room in the stones for the dressed frames of the arrow loops.
func _loop_holes(loops: Array, r: float) -> Array:
	return loops.map(
		func(q: Array) -> Array: return [q[0] - 0.42 / r, q[0] + 0.42 / r, q[1] - 0.86, q[1] + 0.9]
	)


## The sloped stones on the set-off over the batter, and snow in stretches on them.
func _set_off(x: float, r: float, y: float, a0: float, a1: float) -> void:
	var ang := a0 - 0.1
	while ang < a1 + 0.1:
		var w := rng.randf_range(0.55, 1.05)
		var at := _on_drum(x, ang + w * 0.5 / r, r - 0.07, y + rng.randf_range(-0.03, 0.03))
		at.basis = at.basis * Basis(Vector3.RIGHT, 0.3)
		_block(at, Vector3(w * 0.5 - 0.015, 0.11, 0.2), _granite(HEWN * 1.15), 0.05)
		ang += w / r
	var from := a0 + rng.randf_range(0.0, 0.3)
	while from < a1:
		var to := from + rng.randf_range(0.35, 0.8)
		_round_snow([x, r + 0.02, y + 0.1, from, minf(to, a1 + 0.05)], 0.11, 0.1)
		from = to + rng.randf_range(0.2, 0.6)


## A drift lying round a drum: [x, radius, height, from angle, to angle].
func _round_snow(q: Array, half: float, thick: float) -> void:
	var n := maxi(ceili((q[4] - q[3]) * q[1] / 0.16), 5)
	var line := PackedVector3Array()
	var side := PackedVector3Array()
	for k in range(n + 1):
		var at := _on_drum(q[0], lerpf(q[3], q[4], float(k) / n), q[1], q[2])
		line.append(at.origin)
		side.append(at.basis.z)
	_drift(line, side, half, thick)


## A narrow loop framed in great dressed stones, a watcher's light behind if `hot`.
func _arrow_loop(m: Transform3D, hot: bool) -> void:
	var pale := HEWN * Color(1.45, 1.4, 1.36, 1.0)
	KIT.box(
		glow() if hot else st,
		m,
		Vector3(0, 0, -0.02),
		Vector3(0.27, 1.32, 0.1),
		PANE_HOT if hot else DARK
	)
	for s in [-1.0, 1.0]:
		var y := -0.68
		for k in range(3):
			var tall := 0.45
			var w := 0.17 if (k % 2 == 0) == (s > 0) else 0.12  # long and short by turns
			var at := m * Transform3D(Basis(), Vector3(s * (0.115 + w), y + tall * 0.5, 0.02))
			_block(at, Vector3(w, tall * 0.5 - 0.01, 0.16), vary(pale, 0.12), 0.04, 0.2)
			y += tall
	var lintel := m * Transform3D(Basis(Vector3.BACK, 0.03), Vector3(0, 0.79, 0.05))
	_block(lintel, Vector3(0.46, 0.13, 0.2), vary(pale, 0.08), 0.05, 0.25)
	_block(
		m * Transform3D(Basis(), Vector3(0, -0.77, 0.06)), Vector3(0.44, 0.1, 0.2), pale, 0.04, 0.2
	)
	_pillow(m * Transform3D(Basis(), Vector3(-0.08, 0.91, 0.08)), 0.3, 0.13, 0.08)
	if hot:
		source("loop", m * Vector3(0, 0, 0.3))


## The top of the whole drum: corbels, a course of long stones riding on them, and on that
## square merlons.
func _crown(x: float, r: float, tall: float) -> void:
	var out := r + 0.23
	KIT.prism(
		st,
		Transform3D(),
		Vector3(x, tall - 0.38, 0),
		out - 0.12,
		out - 0.12,
		0.12,
		24,
		MORTAR,
		MORTAR
	)
	var dim := HEWN * Color(0.5, 0.5, 0.52, 1.0)
	KIT.prism(st, Transform3D(), Vector3(x, tall - 1.1, 0), r - 0.16, r - 0.16, 0.8, 24, dim, dim)
	var n := 20
	for k in range(-1, n / 2 + 2):
		if k == 3:
			continue  # one has dropped out
		var ang := TAU * (k + rng.randf_range(-0.12, 0.12)) / n
		var h := rng.randf_range(0.26, 0.33)
		var at := _on_drum(x, ang, out - 0.25, tall - 0.4 - h)
		_block(at, Vector3(rng.randf_range(0.19, 0.25), h, 0.27), _granite(HEWN * 1.05), 0.07, 0.45)
	_roof(Vector3(x, tall - 0.2, 0), r - 0.28)
	# The long course.
	var ang := 0.0
	while ang < TAU - 0.12:
		var w := minf(rng.randf_range(0.65, 1.15), (TAU - ang) * out)
		var h := rng.randf_range(0.23, 0.29)
		var at := _on_drum(x, ang + w * 0.5 / out, out - 0.28 + rng.randf_range(-0.04, 0.02), tall)
		at.origin.y = tall - 0.42 + h
		_block(at, Vector3(w * 0.5 - 0.01, h, 0.29), _granite(HEWN * 1.1), 0.07)
		ang += w / out
	# Evenly toothed, but one is down to its first stone and one has gone altogether.
	for k in range(10):
		var high := rng.randf_range(0.74, 0.86)
		if k == 8:
			continue
		_merlon(x, out - 0.28, tall + 0.1, [0.3 + TAU * k / 10.0, 0.47, 0.24 if k == 1 else high])
	for q: Array in [[0.5, 0.74], [1.16, 1.36], [3.64, 3.86], [5.0, 5.5]]:
		_round_snow([x, out - 0.27, tall + 0.1, q[0], q[1]], 0.25, 0.13)
	# Ice under the corbels.
	for a: float in [0.5, 0.58, 0.68, 2.05, 2.14, 2.75]:
		var at := _on_drum(x, a, out - 0.02, tall - 0.4)
		ice_rope(at.origin, 0.1, rng.randf_range(0.7, 1.5), PALE_ICE)


## One merlon of two or three stones, each a little off the one below.
func _merlon(x: float, r: float, y: float, q: Array) -> void:
	var half: float = q[1]
	var left: float = q[2]
	var at := Transform3D()
	var broad := half
	while left > 0.08:
		var h := minf(rng.randf_range(0.3, 0.5), left)
		if left - h < 0.16:
			h = left
		broad = half * rng.randf_range(0.94, 1.03)
		at = _on_drum(x, q[0] + rng.randf_range(-0.012, 0.012), r + rng.randf_range(-0.02, 0.02), y)
		at.origin.y += h * 0.5
		at.basis = at.basis * Basis(Vector3.BACK, rng.randf_range(-0.02, 0.02))
		at.basis = at.basis * Basis(Vector3.UP, rng.randf_range(-0.03, 0.03))
		_block(at, Vector3(broad, h * 0.5 + 0.01, 0.31), _granite(HEWN * 1.12), 0.06, 0.2)
		y += h
		left -= h
	at.origin.y = y - 0.015
	_pillow(at, broad * rng.randf_range(0.82, 0.98), 0.25, rng.randf_range(0.11, 0.19))


## The fighting platform: big flags with trodden snow in patches on them, and one drift
## against the parapet the wind blows at.
func _roof(mid: Vector3, r: float) -> void:
	KIT.prism(st, Transform3D(), mid - Vector3(0, 0.3, 0), r, r, 0.22, 20, MORTAR, HEWN * 0.45)
	var z := -r
	while z < r:
		var deep := rng.randf_range(0.44, 0.62)
		var reach := sqrt(maxf(r * r - pow(z + deep * 0.5, 2.0), 0.0)) + 0.1
		var px := -reach - rng.randf_range(0.0, 0.4)
		while px < reach:
			var w := rng.randf_range(0.55, 0.95)
			var at := mid + Vector3(px + w * 0.5, rng.randf_range(-0.115, -0.085), z + deep * 0.5)
			if Vector2(at.x - mid.x, at.z).length() < r + 0.1:
				var half := Vector3(w * 0.5 - 0.02, 0.1, deep * 0.5 - 0.02)
				_block(Transform3D(Basis(), at), half, _granite(HEWN * 0.95), 0.035, 0.12)
			px += w
		z += deep
	_floor_snow(mid, r, _roof_snow)


func _roof_snow(x: float, z: float) -> float:
	var wind := Vector2(x, z).dot(Vector2(-0.62, -0.78))
	var ragged := 0.14 * sin(x * 2.9 + 0.6) + 0.1 * sin(z * 4.3 + 2.0)
	var drift := 0.6 * smoothstep(0.95, 2.15, wind + ragged) - 0.05
	# Trodden to a crust between the hatch and the fire.
	var crust := sin(x * 2.3 + 2.2) * 0.5 + sin(z * 2.9 + x * 1.9) * 0.5 + 0.25 * sin(x * 6.1)
	var thawed := smoothstep(1.25, 0.75, Vector2(x, z).distance_to(Vector2(0, 0.9)))
	return maxf(drift, 0.055 * smoothstep(0.1, 0.5, crust) - 0.04 - 0.1 * thawed)


## A squat iron fire-basket on a stout post, its coals heaped over the rim.
func _cresset(at: Vector3) -> void:
	var iron := swept(IRON * 1.7)
	_balk(at - Vector3(0, 0.75, 0), at + Vector3(0, 0.42, 0), 0.34, swept(OAK * 1.1))
	_block(Transform3D(Basis(), at - Vector3(0, 0.68, 0)), Vector3(0.4, 0.16, 0.38), _granite())
	_strap(at + Vector3(0, 0.3, 0), Vector3.UP, 0.34)
	var low := at + Vector3(0, 0.42, 0)
	KIT.prism(st, Transform3D(), low, 0.34, 0.44, 0.12, 10, iron, iron)
	for k in range(10):
		var o := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 10.0)
		var o2 := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / 10.0)
		KIT.beam(st, low + o * 0.42, low + o * 0.74 + Vector3(0, 0.62, 0), 0.075, iron)
		for q: Array in [[0.58, 0.28, 0.07], [0.72, 0.54, 0.1]]:
			var up := Vector3(0, q[1], 0)
			KIT.beam(st, low + o * q[0] + up, low + o2 * q[0] + up, q[2], iron)
	for k in range(22):
		var out := sqrt(rng.randf()) * 0.52
		var o := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * out
		KIT.rock(
			glow(),
			low + o + Vector3(0, 0.46 - out * 0.35, 0),
			Vector3(0.17, 0.13, 0.16),
			PANE if k % 4 else PANE_HOT,
			rng
		)


func _breach(ang: float) -> float:
	var a := fposmod(ang + 1.5, TAU) - 1.5
	var h: float = BREAK[0][1]
	for q: Array in BREAK:
		if a >= q[0]:
			h = q[1]
	return h


func _fallen_drum(x: float, r: float, tall: float) -> void:
	_heart(x, r, 0.0)
	var loops := [[PI - 1.15, 1.7, true], [PI - 0.75, 0.6, false]]
	var inner := r - SHELL
	# The wall's core, a wedge at a time.
	var n := 36
	for k in range(n):
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var h := _breach((a0 + a1) * 0.5) - 0.16
		var o0 := Vector3(cos(a0), 0, sin(a0))
		var o1 := Vector3(cos(a1), 0, sin(a1))
		var c := Vector3(x, 0, 0)
		var up := Vector3(0, h, 0)
		var low := Vector3(0, -1, 0)
		var ra := r - 0.24
		var ri := inner + 0.2
		KIT.quad(
			st, c + o0 * ra + low, c + o1 * ra + low, c + o1 * ra + up, c + o0 * ra + up, MORTAR, o0
		)
		KIT.quad(
			st,
			c + o0 * ri + low,
			c + o1 * ri + low,
			c + o1 * ri + up,
			c + o0 * ri + up,
			MORTAR,
			-o0
		)
		KIT.quad(
			st,
			c + o0 * ri + up,
			c + o1 * ri + up,
			c + o1 * ra + up,
			c + o0 * ra + up,
			HEWN * 0.6,
			Vector3.UP
		)
		var next := _breach(a1 + TAU / n * 0.5) - 0.16
		KIT.quad(
			st,
			c + o1 * ri + up,
			c + o1 * ra + up,
			c + o1 * ra + Vector3(0, next, 0),
			c + o1 * ri + Vector3(0, next, 0),
			HEWN * 0.6,
			(o1 - o0) * (1.0 if next < h else -1.0)
		)
	var o := {"x": x, "r": _girth(r), "tone": _drum_tone}
	var foot := func(_a: float) -> float: return 1.02
	_lay_round(-0.1, PI + 0.1, o.merged({"foot": -1.3, "top": foot, "size": Vector2(1.0, 0.52)}))
	_set_off(x, r, 1.0, 0.0, PI)
	_lay_round(
		-0.1,
		PI + 0.1,
		o.merged(
			{
				"foot": 1.04,
				"top": func(a: float) -> float: return _breach(a) - 0.22,
				"size": Vector2(0.84, 0.47),
				"holes": _loop_holes(loops.slice(0, 1), r)
			}
		)
	)
	# The hollow side of what still stands behind.
	_lay_round(
		PI * 0.98,
		TAU - 0.25,
		{
			"x": x,
			"r": func(_y: float) -> float: return inner,
			"inside": true,
			"foot": 1.1,
			"top": func(a: float) -> float: return _breach(a) - 0.2,
			"size": Vector2(0.75, 0.42),
			"tone": func(_y: float) -> Color: return _granite(HEWN * 0.85)
		}
	)
	for q: Array in loops:
		_arrow_loop(_on_drum(x, q[0], r - 0.05 if q[1] > 1.0 else r + 0.12, q[1]), q[2])
	_broken_top(x, r)
	for q: Array in [[2.72, 0.44, 0.76], [3.5, 0.46, 0.84]]:  # two left, on the gate side
		_merlon(x, r - 0.3, tall + 0.04, q)
	_heap(x, r)


## The course that lies on top, level on what stands whole and a stone or two to each step
## of the break.
func _broken_top(x: float, r: float) -> void:
	for i in range(BREAK.size() - 1):
		var a0: float = BREAK[i][0]
		var wide: float = BREAK[i + 1][0] - a0
		var h: float = BREAK[i][1]
		var n := maxi(roundi(wide * r / 0.85), 1)
		for k in range(n):
			var mid := a0 + wide * (k + 0.5) / n
			for q: Array in [[r - 0.3, 0.29], [r - SHELL + 0.16, 0.25]]:
				var thick := rng.randf_range(0.14, 0.17)
				var at := _on_drum(x, mid, q[0] + rng.randf_range(-0.03, 0.02), h - thick)
				at.basis = at.basis * Basis(Vector3.UP, rng.randf_range(-0.04, 0.04))
				var half := wide / n * 0.5 * float(q[0])
				_block(at, Vector3(half, thick, q[1]), _granite(HEWN * 1.12), 0.06, 0.25)
	for q: Array in [[1.5, 2.2, 2.9], [3.95, 4.5, 2.9], [0.1, 0.62, 1.74], [-0.6, -0.1, 1.74]]:
		_round_snow([x, r - 0.32, q[2], q[0], q[1]], 0.24, 0.13)


## Snow over the rubble that fills the hollow, and the stones that came down, in a heap at
## the foot of the break, on the gorge's side where nobody walks.
func _heap(x: float, r: float) -> void:
	_floor_snow(
		Vector3(x, 1.42, 0),
		r - SHELL + 0.25,
		func(px: float, pz: float) -> float:
			return 0.07 * sin(px * 2.3 + 0.7) + 0.06 * sin(pz * 3.1 + px) - 0.08 * px
	)
	for q: Array in [[0.3, 2.6, 0.3], [0.56, 2.66, 0.4], [0.86, 2.6, 0.3], [0.7, 2.5, 0.27]]:
		var at := _on_drum(x, q[0], q[1], 0.0).origin
		# The rim's snow (dunkeel_rock.gd) lies higher here than the ground under it.
		var lift := 0.62 if q[1] < 2.55 else 0.24
		_fallen(Vector3(at.x, maxf(ground(at.x, at.z), 0.05) + lift, at.z), q[2])


## One fallen wall stone, lying as it came to rest, most with snow on it.
func _fallen(at: Vector3, half: float) -> void:
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	var tip := Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
	tip = tip * Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35))
	var size := Vector3(half, half * rng.randf_range(0.45, 0.65), half * rng.randf_range(0.6, 0.8))
	_block(Transform3D(turn * tip, at), size, _granite(HEWN * 1.12), 0.07, 0.5)
	if rng.randf() < 0.55:
		var top := Transform3D(turn * tip.slerp(Basis(), 0.4), at + Vector3(0, size.y * 0.9, 0))
		_pillow(top, size.x * 0.8, size.z * 0.8, rng.randf_range(0.08, 0.14))


# --- the parapet --------------------------------------------------------------


## The parapet on the gorge's lip: laid stones under a cope of great ones, a little
## tumbled, following the ground. Cope stones have slipped or gone over the edge.
func parapet(holder: Node, w: Array, i: int) -> void:
	var a := Vector2(w[0], w[1])
	var c := Vector2(w[2], w[3])
	var tall: float = w[4]
	var mid := (a + c) * 0.5
	var len_m := a.distance_to(c)
	var out := Vector2((c - a).y, -(c - a).x).normalized()
	begin([mid.x, mid.y], [mid.x + out.x, mid.y + out.y])
	var half := len_m * 0.5
	var lip := func(x: float) -> float:
		var dip := smoothstep(
			0.5, 0.8, float(b.noise2.get_noise_2d((mid.x + x) * 3.0, mid.y * 3.0)) + 0.4
		)
		return tall * (1.0 - 0.3 * dip) - 0.08
	# The dark core, which throws the shadow.
	var n := maxi(int(len_m / 0.8), 2)
	var shade := _shade_shape()
	for k in range(n):
		var x0 := lerpf(-half, half, float(k) / n)
		var x1 := lerpf(-half, half, float(k + 1) / n) + 0.02
		var y0 := ground(x0, 0)
		var y1 := ground(x1, 0)
		for to: SurfaceTool in [st, shade]:
			KIT.column(
				to,
				Transform3D(),
				x0,
				x1,
				-0.27,
				0.16,
				minf(y0, y1) - 0.6,
				y0 + float(lip.call(x0)) - 0.06,
				y1 + float(lip.call(x1)) - 0.06,
				MORTAR,
				MORTAR * 2.0
			)
	_parapet_face(half, lip)
	_cope(half, lip)
	var node := finish(
		holder,
		"Wall_%02d" % i,
		box_shape(Vector3(len_m, tall + 1.2, 0.6)),
		Transform3D(Basis(), Vector3(0, tall * 0.4, 0))
	)
	_spare_the_lamps(node)
	_shade_with(node, shade, LAMPLESS)


func _parapet_face(half: float, lip: Callable) -> void:
	# The ground falls away under the outer face: the wall goes down after it.
	var sunk := 0.3
	for k in range(13):
		var x := lerpf(-half, half, k / 12.0)
		sunk = maxf(sunk, minf(ground(x, 0) - ground(x, 0.35), 0.9) + 0.2)
	var top := func(u: float) -> float: return float(lip.call(u - half)) + sunk
	var size := Vector2(0.6, 0.29) if float(lip.call(0.0)) < 1.3 else Vector2(0.78, 0.4)
	for big: Array in _bed(half * 2.0, top, size):
		for k in range(2, 6):  # the courses follow the ground
			big[k] += ground(float(big[k % 2]) - half, 0) - sunk
		var at := DRY.heart(big)
		if (big[4] + big[5]) * 0.5 < ground(at.x - half, 0.3) - 0.05:
			continue
		var face: float = (big[1] - big[0]) * (big[4] - big[2])
		var proud := rng.randf_range(-0.04, 0.02)
		if face > 0.16 and rng.randf() < 0.4:
			proud = rng.randf_range(0.03, 0.08)
		var planes := DRY.planes(big, 0.36, rng, 0.6)
		var whole := planes.size()
		if face > 0.1:
			planes = SPLIT.weathered(planes, 0.045, rng)
		var place := Transform3D(Basis(), Vector3(at.x - half, at.y, 0.3 + proud - 0.18))
		_hew(place, planes, whole, _granite())


## The cope: stones from a forearm to a man's height long, some gone, some slipped toward
## the gorge, with snow on them in broken stretches.
func _cope(half: float, lip: Callable) -> void:
	var x := -half
	var tops := []  # [from, to, height at from, height at to] of each stone in place
	while x < half - 0.05:
		var long := rng.randf_range(0.5, 0.7)
		if rng.randf() < 0.4:
			long = rng.randf_range(0.9, 1.55)
		long = minf(long, half - x)
		if half - x - long < 0.3:
			long = half - x
		var fate := rng.randf()
		var mid := x + long * 0.5
		var y0 := ground(x, 0) + float(lip.call(x))
		var y1 := ground(x + long, 0) + float(lip.call(x + long))
		var tip := atan2(y1 - y0, long)
		var thick := rng.randf_range(0.09, 0.145)
		x += long
		if fate < 0.1 and long < 0.9:
			continue  # over the edge
		var at := Vector3(mid, (y0 + y1) * 0.5 + thick - 0.05, rng.randf_range(-0.05, 0.04))
		var turn := Basis(Vector3.BACK, tip + rng.randf_range(-0.04, 0.04))
		turn = Basis(Vector3.UP, rng.randf_range(-0.07, 0.07)) * turn
		var slipped := fate > 0.88 and long < 0.9
		if slipped:
			at += Vector3(0, -0.03, 0.14)
			turn = Basis(Vector3.UP, 0.3 * signf(rng.randf() - 0.5)) * turn
			turn = turn * Basis(Vector3.RIGHT, 0.22)
		var size := Vector3(long * 0.5 - 0.012, thick, rng.randf_range(0.5, 0.39))
		_block(Transform3D(turn, at), size, _granite(HEWN * 1.15), 0.075, 0.35)
		if not slipped:
			var rise := sin(tip) * long * 0.5
			tops.append([mid - long * 0.5, x, at.y + thick - rise, at.y + thick + rise])
	_cope_snow(tops)


func _cope_snow(tops: Array) -> void:
	var run := []
	var want := rng.randi_range(1, 4)
	for k in range(tops.size() + 1):
		var broke: bool = k == tops.size() or (run and tops[k][0] - run[-1][1] > 0.05)
		if run and (broke or run.size() >= want):
			var all := run.duplicate()
			var height := func(x: float) -> float:
				var h := 0.0
				var sum := 0.0
				for q: Array in all:  # eased over the steps from stone to stone
					var near := clampf(minf(x - q[0], q[1] - x) / 0.3 + 0.5, 0.0, 1.0) + 0.0001
					h += near * lerpf(q[2], q[3], clampf((x - q[0]) / (q[1] - q[0]), 0.0, 1.0))
					sum += near
				return h / sum - 0.02
			var from: float = run[0][0] + rng.randf_range(0.02, 0.2)
			var to: float = run[-1][1] - rng.randf_range(0.02, 0.2)
			if to - from > 0.25:
				var wide := rng.randf_range(0.24, 0.35)
				_ledge_snow(from, to, height, -0.03, wide, rng.randf_range(0.09, 0.17))
			run = []
			want = rng.randi_range(1, 4)
			if rng.randf() < 0.45:
				continue  # blown bare
		if k < tops.size():
			run.append(tops[k])

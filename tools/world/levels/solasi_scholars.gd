extends RefCounted
## What the Solasi's scholars left (World & Levels tool, not shipped): the pyre of their
## books in the college garth, the dead physic beds, and the star tower with the star-glass
## burst out through its side.
##
## References: the concept pack 2026-12-26-act4-solasi-quarter (round tower, crystals
## through its crown, a bent bronze ring) and the round tower of St Canice's, Kilkenny
## (battered foot, laid rings, slit lights). Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const SHAPES := preload("res://tools/world/levels/solasi_shapes.gd")
const LAID := preload("res://tools/world/levels/solasi_masonry.gd")
const ASHLAR := LAID.ASHLAR
const DRESSED := LAID.DRESSED
const JOINT := LAID.JOINT
const CHAR := LAID.CHAR
const COAL := LAID.COAL
const PARCHMENT := Color(0.74, 0.6, 0.42, 0.0)
const SINGED := Color(0.17, 0.115, 0.07, 0.0)
const BRONZE := Color(0.44, 0.31, 0.16, 0.0)
const SOIL := Color(0.33, 0.27, 0.22, 0.0)
## Board colours with the dye burned out of most.
const BOARDS := [
	Color(0.27, 0.11, 0.07, 0.0), Color(0.13, 0.13, 0.17, 0.0), Color(0.27, 0.19, 0.11, 0.0)
]
## The tower faces the camera's way with this half of its round.
const SEEN_FROM := -0.95
const SEEN_TO := 2.55
## Where the star-glass broke out: its bearing (from plan south toward east), middle
## height, half its width along the wall and half its height.
const BURST := [0.16, 7.0, 1.55, 2.6]
## The bronze quarter circle on its wall, from its torn end round to its whole one.
const ARC := Vector2(-2.95, -0.3)
const TOWER_DOOR := PI * 0.25

var w: RefCounted
var st: SurfaceTool
var rng: RandomNumberGenerator


func _init(works: RefCounted) -> void:
	w = works
	st = works.st
	rng = works.rng


static func _shade(c: Color, t: float) -> Color:
	return Color(c.r * t, c.g * t, c.b * t, c.a)


# --- books ------------------------------------------------------------------------


## A shut book lying flat, its spine toward -x: two boards, the block of leaves between
## them drawn in a little, and a rounded back with its bands.
func book(at: Transform3D, size: Vector3, burnt := 0.0) -> void:
	var board: Color = BOARDS[rng.randi() % BOARDS.size()]
	board = _shade(board, rng.randf_range(0.75, 1.25)).lerp(CHAR, burnt)
	var leaves := PARCHMENT.lerp(SINGED, minf(burnt * 1.3, 1.0))
	var h := size * 0.5
	var t := maxf(size.y * 0.16, 0.025)
	LAID.slab(st, at, Vector3(0, h.y - t * 0.5, 0), Vector3(size.x, t, size.z), board)
	LAID.slab(st, at, Vector3(0, t * 0.5 - h.y, 0), Vector3(size.x, t, size.z), _shade(board, 0.7))
	var block := Vector3(size.x * 0.93, size.y - t * 2.0, size.z * 0.91)
	LAID.slab(st, at, Vector3(size.x * 0.01, 0, 0), block, leaves)
	var was := Vector2(-h.x, h.y)
	for k in range(1, 4):
		var a := PI * 0.5 + PI * k / 3.0
		var p := Vector2(-h.x + cos(a) * h.y * 0.6, sin(a) * h.y)
		var n := at.basis * Vector3(-1, (was.y + p.y) * 2.0, 0)
		var q := [
			at * Vector3(was.x, was.y, -h.z),
			at * Vector3(was.x, was.y, h.z),
			at * Vector3(p.x, p.y, h.z),
			at * Vector3(p.x, p.y, -h.z)
		]
		LAID.quad(st, q, _shade(board, 1.2), n)
		was = p


## A book lying open on its back: the leaves rise from the gutter and fall to both sides,
## singed brown toward the edges.
func open_book(at: Transform3D, size: Vector3, burnt: float) -> void:
	var half := size.x
	var z := size.z * 0.5
	var pale := PARCHMENT.lerp(SINGED, burnt)
	for s: float in [-1.0, 1.0]:
		var tall := size.y * rng.randf_range(0.8, 1.3)
		var was := Vector3.ZERO
		for k in range(1, 5):
			var u := k / 4.0
			var p := Vector3(s * half * u, tall * sin(PI * minf(u * 0.9 + 0.08, 1.0)), 0)
			var n := at.basis * Vector3(-(p.y - was.y) * s, absf(p.x - was.x), 0)
			var edge := pale.lerp(SINGED, clampf(u * 1.3 - 0.5, 0.0, 1.0))
			var gut := _shade(pale, 0.55) if k == 1 else pale
			var out := Vector3(0, 0, z)
			LAID.quad(
				st,
				[at * (was - out), at * (p - out), at * (p + out), at * (was + out)],
				[gut, edge, edge, gut],
				n
			)
			var foot := Vector3(p.x, 0, z)
			LAID.quad(
				st,
				[at * (was + out), at * (p + out), at * foot, at * Vector3(was.x, 0, z)],
				_shade(edge, 0.7),
				at.basis.z
			)
			was = p
		var c := Vector3(s * half * 0.52, -0.045, 0)
		LAID.slab(st, at, c, Vector3(half * 1.06, 0.05, size.z * 1.07), BOARDS[0].lerp(CHAR, burnt))


## A rolled chart, its loose end curling off it.
func scroll(at: Transform3D, length: float, r: float, burnt: float) -> void:
	var col := PARCHMENT.lerp(SINGED, burnt)
	var ends := PackedVector3Array(
		[at * Vector3(-length * 0.5, 0, 0), at * Vector3(length * 0.5, 0, 0)]
	)
	SHAPES.tube(st, ends, PackedFloat32Array([r]), 7, col)
	var up := at.basis.y * r
	for e in ends:
		var ring := []
		for k in range(4):
			ring.append(e + (at.basis * Vector3(0, cos(k * PI * 0.5), sin(k * PI * 0.5))) * r)
		LAID.quad(st, ring, SINGED, e - at.origin)
	var flap := at.basis.z * r * 1.9
	LAID.quad(
		st,
		[ends[0] + up, ends[1] + up, ends[1] + flap - up * 0.9, ends[0] + flap - up * 0.9],
		_shade(col, 1.15),
		Vector3.UP
	)


## The loose books other landmarks strew about.
func stray_book(at: Vector3, yaw: float) -> void:
	var lie := Transform3D(
		Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)), at
	)
	if rng.randf() < 0.22:
		open_book(lie, Vector3(0.34, 0.05, 0.46), rng.randf_range(0.1, 0.5))
	else:
		book(lie, Vector3(0.42, 0.13, 0.54) * rng.randf_range(0.85, 1.2), rng.randf() * 0.5)


## The pyre: folios stacked and thrown on in a heap, the fire still in its heart. They lie
## nearly flat, for it is the pale leaves between two dark boards that say "book".
func pyre() -> void:
	_ember_heap(1.5, 0.95)
	# Piles in three rounds: how far out, where they stand, how many piles, books in each.
	for tier: Array in [[1.2, 0.02, 8, 2, 0.15], [0.68, 0.5, 5, 2, 0.35], [0.2, 0.95, 2, 1, 0.5]]:
		var turn := rng.randf() * TAU
		for k in range(tier[2]):
			var a: float = turn + TAU * (k + rng.randf_range(-0.16, 0.16)) / tier[2]
			var out := Vector3(cos(a), 0, sin(a))
			var foot: Vector3 = out * tier[0] * rng.randf_range(0.92, 1.05) + Vector3.UP * tier[1]
			for m in range(tier[3] + rng.randi_range(-1, 1)):
				_thrown(foot, tier[4])
				foot += Vector3(rng.randf_range(-0.07, 0.07), 0.23, rng.randf_range(-0.07, 0.07))
			if k % 3 == 0:
				var lie := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.2)
				open_book(Transform3D(lie, foot), Vector3(0.42, 0.08, 0.62), tier[4])
	_pyre_top()


func _thrown(foot: Vector3, burnt: float) -> void:
	var size := Vector3(rng.randf_range(0.5, 0.66), rng.randf_range(0.18, 0.25), 0)
	size.z = size.x * 1.35
	var lie := Basis(Vector3.UP, rng.randf() * TAU)
	lie = (
		lie
		* Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2))
		* Basis(Vector3.RIGHT, rng.randf_range(-0.16, 0.16))
	)
	book(
		Transform3D(lie, foot + Vector3.UP * size.y * 0.5),
		size,
		clampf(burnt + rng.randf_range(-0.3, 0.3), 0.0, 0.9)
	)


## What lies over the heap: one book flung open, the desk, charts and loose sheets.
func _pyre_top() -> void:
	# The last one on top, flung open.
	var crown := Basis(Vector3.UP, PI * 0.25 + 0.3) * Basis(Vector3.RIGHT, 0.5)
	open_book(Transform3D(crown, Vector3(0.1, 1.3, 0.1)), Vector3(0.52, 0.17, 0.8), 0.3)
	_reading_desk()
	for k in range(7):
		var a := 0.3 + k * 0.93
		var r := rng.randf_range(1.05, 1.5)
		var lie := (
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2))
		)
		var h := 0.1 + maxf(1.3 - r, 0.0) * 1.1
		scroll(
			Transform3D(lie, Vector3(cos(a) * r, h, sin(a) * r)),
			rng.randf_range(0.6, 0.95),
			rng.randf_range(0.055, 0.085),
			rng.randf_range(0.0, 0.6)
		)
	for k in range(34):
		var p: Vector3 = w.gp(rng.randf_range(-5, 5), rng.randf_range(-5, 4.5), 0.05)
		var u := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.19
		var v := Vector3(-u.z, 0.03, u.x) * 0.75
		var col := _shade(PARCHMENT, rng.randf_range(0.6, 1.0))
		KIT.quad(st, p, p + u, p + u + v, p + v, col, Vector3.UP)


## A low mound of embers, hottest where it is buried deepest.
func _ember_heap(r: float, h: float) -> void:
	var fire: SurfaceTool = w._fire()
	var rows := []
	for j in range(5):
		var ring := []
		for k in range(12):
			var q := r * (1.0 - j / 4.0) * rng.randf_range(0.86, 1.08)
			var y := (
				h * sin(PI * 0.5 * j / 4.0) + (rng.randf_range(-0.07, 0.07) if j > 0 else -0.05)
			)
			var hot := rng.randf_range(0.1, 0.55) * (0.5 + j / 6.0)
			ring.append(
				[Vector3(cos(TAU * k / 12) * q, y, sin(TAU * k / 12) * q), Color(1, hot, 0, 0)]
			)
		rows.append(ring)
	for j in range(4):
		for k in range(12):
			var m := (k + 1) % 12
			var c := [rows[j][k], rows[j][m], rows[j + 1][m], rows[j + 1][k]]
			var mid: Vector3 = (c[0][0] + c[2][0]) * 0.5
			LAID.quad(
				fire,
				c.map(func(q: Array) -> Vector3: return q[0]),
				c.map(func(q: Array) -> Color: return q[1]),
				Vector3(mid.x, 0.8, mid.z)
			)


## A scholar's reading desk thrown on last: its sloped top still holds a book, its foot has
## burned through and it leans out of the heap.
func _reading_desk() -> void:
	var wood := Color(0.3, 0.17, 0.1, 0.0)
	var lie := Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, -0.26) * Basis(Vector3.RIGHT, 0.08)
	var at := Transform3D(lie, Vector3(0.85, 0.0, -0.9))
	var top := at * Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(0, 1.28, 0.0))
	LAID.slab(st, at, Vector3(0, 0.6, 0), Vector3(0.17, 1.25, 0.17), _shade(wood, 0.7))
	LAID.slab(st, at, Vector3(0, 0.95, 0), Vector3(0.3, 0.1, 0.3), wood)
	LAID.slab(st, top, Vector3.ZERO, Vector3(1.0, 0.09, 0.74), wood)
	LAID.slab(st, top, Vector3(0, 0.08, 0.35), Vector3(1.0, 0.1, 0.07), _shade(wood, 1.4))
	# Its leaves lie flat: the fire only grazes them, and every rise would be a stripe.
	open_book(top * Transform3D(Basis(), Vector3(-0.05, 0.08, 0.02)), Vector3(0.4, 0.0, 0.56), 0.0)


# --- the physic beds ----------------------------------------------------------------


## A bed raised on a kerb of thin slabs, everything in it dead. A broken one has lost a
## slab of its long side and its soil has run out.
func physic_bed(at: Transform3D) -> void:
	var roll := rng.randf()
	var broken := roll < 0.74
	for s: float in [-1.0, 1.0]:
		var x := -1.15
		while x < 1.1:
			var l := minf(rng.randf_range(0.5, 0.8), 1.15 - x)
			if 1.15 - x - l < 0.25:
				l = 1.15 - x
			var gone := broken and s > 0.0 and x < 0.2 and x + l > -0.1
			var c := Vector3(x + l * 0.5, 0.18, s * 0.72)
			var tilt := Basis(Vector3.RIGHT, 1.25 if gone else s * rng.randf_range(-0.03, 0.12))
			if gone:
				c = Vector3(c.x, 0.12, 0.8)
			_kerb(
				at * Transform3D(tilt, c),
				Vector3(l - 0.03, 0.56 + rng.randf_range(-0.06, 0.04), 0.14)
			)
			x += l
		for z: float in [-0.34, 0.34]:
			_kerb(
				(
					at
					* Transform3D(
						Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05)),
						Vector3(s * 1.12, 0.18, z)
					)
				),
				Vector3(0.14, 0.54, 0.64)
			)
	var high := func(x: float, z: float) -> Vector3:
		var heap := 0.36 + 0.1 * cos(x * 1.3) * cos(z * 1.9) + 0.03 * sin(x * 9.0 + z * 7.0)
		if broken and z > 0.1:
			heap -= 0.3 * smoothstep(0.1, 0.75, z) * smoothstep(0.75, 0.2, absf(x - 0.05))
		return at * Vector3(x, heap, z)
	for i in range(6):
		for j in range(4):
			var x := -1.08 + i * 0.36
			var z := -0.66 + j * 0.33
			var p := [
				high.call(x, z),
				high.call(x + 0.36, z),
				high.call(x + 0.36, z + 0.33),
				high.call(x, z + 0.33)
			]
			LAID.quad(st, p, _shade(SOIL, rng.randf_range(0.85, 1.2)), Vector3.UP)
	if broken:
		for k in range(5):
			var p := Vector3(rng.randf_range(-0.35, 0.45), 0.05, rng.randf_range(0.65, 0.92))
			KIT.rubble(st, at * p, Vector3(0.2, 0.1, 0.16), SOIL, rng)
	# Two rows of clumps, as they were planted; a gap where one was pulled up.
	for k in range(8):
		var p: Vector3 = Vector3(-0.8 + 0.53 * (k % 4), 0.4, -0.34 if k < 4 else 0.3)
		p += Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.06, 0.06))
		if broken and k in [5, 6]:
			continue
		if k % 3 == 1:
			_seed_heads(at * p)
		else:
			_clump(at * p, rng.randf_range(0.8, 1.15))


func _kerb(at: Transform3D, size: Vector3) -> void:
	var t := rng.randf_range(0.8, 1.15)
	SHAPES.block(st, at, size, 0.05, _shade(ASHLAR, t * 1.1), _shade(DRESSED, t * 1.25))


## A dead herb: limp leaves that rise a hand and hang down to the soil all round.
func _clump(foot: Vector3, size: float) -> void:
	var turn := rng.randf() * TAU
	for k in range(10):
		var a := turn + TAU * k / 10.0 + rng.randf_range(-0.5, 0.5)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var reach := size * rng.randf_range(0.16, 0.44)
		var tall := size * rng.randf_range(0.28, 0.68)
		var col := _shade(Color(0.95, 0.8, 0.56, 0.0), rng.randf_range(0.7, 1.15))
		var tip := rng.randf_range(0.1, 0.75)
		var was := [foot, 0.025]
		for q: Array in [[0.3, 0.9, 0.04], [0.8, 0.85, 0.05], [1.1, tip, 0.035]]:
			var p: Vector3 = foot + out * reach * q[0] + Vector3.UP * tall * q[1]
			var wide: float = q[2] * size
			var a0: Vector3 = was[0]
			var n: Vector3 = (p - a0).cross(side)
			n = n if n.dot(LAID.EYE) > 0.0 else -n
			LAID.quad(
				st,
				[a0 - side * was[1], a0 + side * was[1], p + side * wide, p - side * wide],
				col,
				n
			)
			was = [p, wide]


## Hemlock gone to seed: bent stalks with a dry flat head on each.
func _seed_heads(foot: Vector3) -> void:
	var dry := Color(0.6, 0.45, 0.3, 0.0)
	for k in range(3):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var knee := foot + out * 0.1 + Vector3.UP * rng.randf_range(0.5, 0.78)
		var head := knee + out * 0.24 + Vector3.UP * rng.randf_range(-0.1, 0.1)
		KIT.beam(st, foot, knee, 0.035, _shade(dry, 0.75))
		KIT.beam(st, knee, head, 0.03, _shade(dry, 0.75))
		for m in range(5):
			var u := Vector3(cos(m * TAU / 5), 0.1, sin(m * TAU / 5)) * 0.11
			var v := Vector3(cos((m + 0.8) * TAU / 5), 0.1, sin((m + 0.8) * TAU / 5)) * 0.11
			LAID.quad(st, [head + Vector3.UP * 0.05, head + u, head + v, head + v], dry, Vector3.UP)


# --- the star tower --------------------------------------------------------------------


## The tower's outer radius at a height: a battered foot, then a slow taper.
func _round(y: float) -> float:
	return (
		lerpf(4.08, 3.42, clampf(y / 15.0, 0.0, 1.0))
		+ 0.42 * pow(clampf(1.0 - y / 2.1, 0.0, 1.0), 1.5)
	)


func tower() -> void:
	var holes := _tower_openings()
	# The dark bed the rings are laid in; whole only where no opening is cut through it.
	var y := -0.9
	while y < 14.9:
		var tall := rng.randf_range(0.5, 0.64) if y < 10.0 else 0.8
		if y < 5.9 and y + tall > 5.7:
			tall = 5.9 - y
		if y >= 5.89 and y < 6.0:
			_string_course()
			y = 6.3
			continue
		_ring(y, tall, holes)
		y += tall
	KIT.prism(st, Transform3D(), Vector3(0, -1, 0), 3.05, 2.75, 16.0, 12, JOINT, JOINT)
	_crown()
	_burst()
	_sighting_ring()


## Openings as [bearing, half width by height]: the slits, the door and the burst.
func _tower_openings() -> Array:
	var holes := []
	for s: Array in [[-0.55, 2.6], [1.72, 3.4], [1.05, 7.4], [0.62, 10.6], [1.75, 9.3]]:
		var outer := {"a": 0.36, "sill": s[1], "spring": s[1] + 1.35, "apex": s[1] + 1.85}
		var inner := {"a": 0.13, "sill": s[1] + 0.25, "spring": s[1] + 1.35, "apex": s[1] + 1.6}
		holes.append([s[0], outer])
		_opening(s[0], [outer, inner, 3, 0.24], 0.75, Color(0.02, 0.02, 0.025, 0))
	var outer := {"a": 0.82, "sill": 0.0, "spring": 1.55, "apex": 2.5}
	var inner := {"a": 0.62, "sill": 0.0, "spring": 1.55, "apex": 2.25}
	holes.append([TOWER_DOOR, outer])
	_opening(TOWER_DOOR, [outer, inner, 4, 0.34], 0.8, Color(0.02, 0.02, 0.025, 0))
	# Its leaf stands a hand open.
	var at := Transform3D(Basis(Vector3.UP, TOWER_DOOR), Vector3.ZERO)
	for k in range(3):
		var c := Vector3(0.45 - k * 0.27, 1.02, 3.5)
		LAID.slab(
			st,
			at,
			c,
			Vector3(0.25, 2.04 - k * 0.03, 0.1),
			_shade(Color(0.13, 0.095, 0.07, 0), 1.0 + k * 0.15)
		)
	for h: float in [0.5, 1.5]:
		LAID.slab(
			st, at, Vector3(0.2, h, 3.57), Vector3(0.78, 0.1, 0.05), Color(0.1, 0.095, 0.09, 0)
		)
	LAID.slab(st, at, Vector3(0, -0.02, 4.45), Vector3(2.3, 0.28, 0.6), DRESSED)
	return holes


func _opening(bearing: float, sizes: Array, deep: float, dark: Color) -> void:
	var mid: float = (sizes[0]["sill"] + sizes[0]["spring"]) * 0.5
	var out := _round(mid) + (0.08 if sizes[0]["sill"] > 0.0 else 0.04)
	var at := Transform3D(Basis(Vector3.UP, bearing), Vector3.ZERO)
	at.origin = at.basis.z * out
	LAID.frame(st, at, sizes, deep, rng)
	var a: float = sizes[1]["a"] + 0.3
	var lo: float = sizes[0]["sill"]
	var hi: float = sizes[1]["apex"] + 0.1
	LAID.quad(
		st,
		[
			at * Vector3(-a, lo, -deep),
			at * Vector3(a, lo, -deep),
			at * Vector3(a, hi, -deep),
			at * Vector3(-a, hi, -deep)
		],
		dark,
		at.basis.z
	)
	var wide: float = sizes[0]["a"]
	if lo > 0.0:
		LAID.slab(st, at, Vector3(0, lo - 0.3, -0.25), Vector3(wide * 2.0 + 0.5, 0.64, 0.5), ASHLAR)
		LAID.slab(
			st, at, Vector3(0, lo - 0.05, 0.0), Vector3(wide * 2.0 + 0.3, 0.16, 0.34), DRESSED
		)
	LAID.spandrels(st, at, sizes[0], wide + 0.35, _shade(ASHLAR, 0.8))
	LAID.quad(
		st,
		[
			at * Vector3(-wide, lo, 0.14),
			at * Vector3(wide, lo, 0.14),
			at * Vector3(wide, sizes[1]["sill"], -deep),
			at * Vector3(-wide, sizes[1]["sill"], -deep)
		],
		DRESSED,
		at.basis * Vector3(0, 1, 0.2)
	)


## Half the angle an opening takes out of a ring between two heights.
func _cut(hole: Array, y: float, tall: float) -> float:
	var o: Dictionary = hole[1]
	if y + tall <= o["sill"] + 0.05 or y >= o["apex"]:
		return 0.0
	return (LAID.half_at(o, maxf(y, o["sill"])) + 0.1) / _round(y)


## How far the burst has torn a ring open, each side its own way.
func _torn(y: float, s: float) -> float:
	var v := absf(y - BURST[1]) / BURST[3]
	if v >= 1.0:
		return 0.0
	var rough := 0.25 * sin(y * 5.3 + s * 2.0) + 0.15 * sin(y * 11.0 - s)
	return (BURST[2] * sqrt(1.0 - v * v) + rough * 0.8) / _round(y)


func _ring(y: float, tall: float, holes: Array) -> void:
	var cuts := []
	for h: Array in holes:
		var half := _cut(h, y, tall)
		if half > 0.0:
			cuts.append([h[0] - half, h[0] + half])
	var left := _torn(y + tall * 0.5, -1.0)
	if left > 0.0:
		cuts.append([BURST[0] - left, BURST[0] + _torn(y + tall * 0.5, 1.0)])
	cuts.append([SEEN_TO, SEEN_TO + 1.0])
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var from := SEEN_FROM
	for c: Array in cuts:
		if c[0] > from + 0.02:
			_arc(from, c[0], y, tall)
		from = maxf(from, c[1])


func _arc(from: float, to: float, y: float, tall: float) -> void:
	var r0 := _round(y)
	var r1 := _round(y + tall)
	var a := from
	while a < to - 0.01:
		var step := rng.randf_range(0.7, 1.35) / r0
		if to - a < step * 1.45:
			step = to - a
		var mid := a + step * 0.5
		var lean := Basis(Vector3.UP, mid) * Basis(Vector3.RIGHT, -atan2(r0 - r1, tall))
		var at := Transform3D(lean, Vector3(sin(mid), 0, cos(mid)) * (r0 - 0.03) + Vector3.UP * y)
		var h := r0 * tan(step * 0.5) - 0.012
		var t := rng.randf_range(0.72, 1.18)
		# Damp climbs from the ground and runs down from the crown.
		t *= lerpf(0.72, 1.0, clampf(y / 2.0, 0.0, 1.0))
		var warm := rng.randf_range(0.95, 1.05)
		var col := Color(ASHLAR.r * t * warm, ASHLAR.g * t, ASHLAR.b * t / warm, 0.21)
		var p := [
			Vector2(-h, 0.012),
			Vector2(h, 0.012),
			Vector2(h, tall - 0.012),
			Vector2(-h, tall - 0.012)
		]
		LAID.stone(st, at, p, rng.randf_range(0.0, 0.06), 0.03, col, [], 0.9)
		# The bed behind it, so no joint shows the day.
		var back := p.map(
			func(q: Vector2) -> Vector3: return at * Vector3(q.x * 1.06, q.y * 1.06 - 0.03, -0.1)
		)
		LAID.quad(st, back, JOINT, at.basis.z)
		a += step


func _string_course() -> void:
	for tier: Array in [[5.9, 0.16, 0.2], [6.06, 0.24, 0.34]]:
		var ring := {
			"r": _round(6.0) + tier[2],
			"deep": 0.6,
			"tall": tier[1],
			"y": tier[0],
			"length": 1.1,
			"from": BURST[0] + _torn(6.0, 1.0),
			"to": SEEN_TO
		}
		SHAPES.ring_course(st, Transform3D(), rng, ring, DRESSED, DRESSED)
		ring["from"] = SEEN_FROM
		ring["to"] = BURST[0] - _torn(6.0, -1.0)
		SHAPES.ring_course(st, Transform3D(), rng, ring, DRESSED, DRESSED)


## A corbelled crown with most of its merlons gone.
func _crown() -> void:
	var ring := {"r": 3.72, "deep": 0.9, "tall": 0.4, "y": 14.9, "length": 1.1}
	SHAPES.ring_course(st, Transform3D(), rng, ring, DRESSED, DRESSED)
	for k in range(13):
		if k in [2, 3, 8]:
			continue
		var turn := Basis(Vector3.UP, TAU * k / 13.0)
		var tall := rng.randf_range(0.5, 1.5)
		var at := Transform3D(turn, turn.z * 3.3 + Vector3.UP * (15.3 + tall * 0.5))
		SHAPES.block(st, at, Vector3(1.05, tall, 0.55), 0.08, ASHLAR, DRESSED)
	for k in range(14):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.2, 2.6)
		var out := Vector3(cos(a), 0, sin(a))
		var l := rng.randf_range(2.5, 8.0) * (1.0 - r / 4.5)
		KIT.crystal(
			w._glass(),
			out * r + Vector3(0, 15.0, 0),
			out * 0.45 + Vector3.UP,
			l,
			l * 0.15,
			w.VEIN,
			a
		)


## The star-glass grew until the wall gave: a sheaf of crystals leaning out of the breach,
## the broken ends of the rings round it and their stones on the ground below.
func _burst() -> void:
	var out := Vector3(sin(BURST[0]), 0, cos(BURST[0]))
	var side := Vector3(out.z, 0, -out.x)
	var o := out * 2.7 + Vector3.UP * BURST[1]
	# Each: aside, up, length, rise, lean aside, thickness.
	for q: Array in [
		[0.0, -0.9, 5.4, 1.15, 0.05, 0.72],
		[0.75, -0.6, 4.3, 1.35, 0.5, 0.56],
		[-0.8, -0.7, 4.2, 1.1, -0.5, 0.56],
		[0.35, -1.5, 3.4, 0.45, 0.4, 0.5],
		[-0.4, -1.6, 3.1, 0.3, -0.35, 0.46],
		[0.1, 0.9, 3.4, 2.2, 0.1, 0.46],
		[1.05, -1.4, 2.6, 0.6, 1.0, 0.36],
		[-1.1, -1.5, 2.5, 0.55, -0.9, 0.36]
	]:
		var foot: Vector3 = o + side * q[0] + Vector3.UP * q[1]
		var dir: Vector3 = out + Vector3.UP * q[3] + side * q[4]
		_star_crystal(foot, dir.normalized(), q[2], q[5])
	# Ring stones it pushed loose and has not yet dropped.
	for k in range(14):
		var s := -1.0 if k % 2 == 0 else 1.0
		var y: float = BURST[1] + lerpf(-1.9, 1.9, k / 13.0)
		var a: float = BURST[0] + s * (_torn(y, s) + 0.02)
		var at := (
			Vector3(sin(a), 0, cos(a)) * (_round(y) + rng.randf_range(0.0, 0.2)) + Vector3.UP * y
		)
		KIT.rubble(st, at, Vector3(0.42, 0.28, 0.36), Color(0.44, 0.42, 0.38, 1.0), rng)
	for k in range(12):
		var a: float = BURST[0] + rng.randf_range(-0.42, 0.42)
		var r := rng.randf_range(4.5, 6.0)
		var p: Vector3 = w.gp(sin(a) * r, -cos(a) * r, 0.16)
		var big := rng.randf_range(0.28, 0.55)
		KIT.rubble(st, p, Vector3(big, big * 0.65, big * 0.8), Color(0.44, 0.42, 0.38, 1.0), rng)


## One crystal of the burst. KIT.crystal draws them all but black, which is right in a
## lamp-lit street; here they are the only light, so the star still burns in their roots and
## along their worn edges, and dies toward the points. It is drawn as the plain glass of a
## lamp's globe, which burns as its red nears 1 (star_glass.gdshader).
func _star_crystal(foot: Vector3, dir: Vector3, length: float, r: float) -> void:
	var glass: SurfaceTool = w._glass()
	var s1 := dir.cross(Vector3.RIGHT).normalized()
	var s2 := dir.cross(s1).normalized()
	var turn := rng.randf() * TAU
	var tip := foot + dir * length + s1 * r * rng.randf_range(-0.4, 0.4)
	var outs := []
	var tops := []
	for k in range(6):
		var a := turn + TAU * k / 6.0 + rng.randf_range(-0.2, 0.2)
		outs.append((s1 * cos(a) + s2 * sin(a)) * r * rng.randf_range(0.8, 1.15))
		tops.append(rng.randf_range(0.58, 0.82) * length)
	var burn := [Color(0.972, 0, 0, 1), Color(0.957, 0, 0, 1), Color(0.935, 0, 0, 1)]
	for k in range(6):
		var m := (k + 1) % 6
		var out: Vector3 = outs[k] + outs[m]
		var low := [foot + outs[k], foot + outs[m]]
		var mid := [low[1] + dir * tops[m] * 0.5, low[0] + dir * tops[k] * 0.5]
		var high := [low[1] + dir * tops[m], low[0] + dir * tops[k]]
		LAID.quad(glass, low + mid, [burn[0], burn[0], burn[1], burn[1]], out)
		LAID.quad(glass, [mid[1], mid[0]] + high, [burn[1], burn[1], burn[2], burn[2]], out)
		LAID.quad(glass, [high[1], high[0], tip, tip], burn[2], out + dir * r)
		# A worn edge: a line of light from the root to the shoulder, and on to the point.
		var wide := dir.cross(LAID.EYE).normalized() * 0.03
		var off: Vector3 = outs[k].normalized() * 0.015
		if out.dot(LAID.EYE) > 0.0 and k % 2 == 0:
			var run := [low[0] + off - wide, low[0] + off + wide, high[1] + off + wide * 0.6]
			LAID.quad(glass, run + [high[1] + off - wide * 0.6], Color(1, 0, 0, 1), LAID.EYE)


## The great bronze sighting ring over the tower, bent, and the quarter circle that stands
## cramped to the wall below it, its degrees cut in it. The burst tore its upper end loose.
func _sighting_ring() -> void:
	var lean := Transform3D(
		Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, -0.75), Vector3(0.6, 19.6, 0)
	)
	var hoop := PackedVector3Array()
	for k in range(25):
		var a := 0.9 + TAU * 0.78 * k / 24.0
		var bent := 3.7 + 0.35 * sin(a * 2.0)
		hoop.append(lean * Vector3(cos(a) * bent, sin(a) * bent, 0.5 * sin(a * 1.5)))
	SHAPES.tube(st, hoop, PackedFloat32Array([0.16]), 6, BRONZE)
	var n := 14
	for k in range(n):
		var a0 := lerpf(ARC.x, ARC.y, float(k) / n)
		var a1 := lerpf(ARC.x, ARC.y, float(k + 1) / n)
		for lane: Array in [[2.35, 2.72, 0.16], [2.72, 2.88, 0.24]]:
			var tone := _shade(BRONZE, (1.0 if k % 2 == 0 else 0.7) if lane[2] < 0.2 else 1.7)
			var p := [
				_on_tower(a0, lane[0], lane[2]),
				_on_tower(a1, lane[0], lane[2]),
				_on_tower(a1, lane[1], lane[2]),
				_on_tower(a0, lane[1], lane[2])
			]
			LAID.quad(st, p, tone, LAID.EYE)
			var foot := [_on_tower(a1, lane[0], 0.02), _on_tower(a0, lane[0], 0.02)]
			LAID.quad(st, [p[0], p[1]] + foot, _shade(BRONZE, 0.8), Vector3.UP)
	# Iron cramps over it, each with its two ends let into the stone.
	for a: float in [-2.35, -1.75, -1.15, -0.55]:
		var iron := Color(0.17, 0.155, 0.15, 0.0)
		KIT.beam(st, _on_tower(a, 2.12, 0.28), _on_tower(a, 3.1, 0.28), 0.17, iron)
		for r: float in [2.12, 3.1]:
			KIT.beam(st, _on_tower(a, r, -0.15), _on_tower(a, r, 0.36), 0.24, iron)


## A point of the quarter circle, `a` round it and `r` from its middle, laid on the tower's
## curved face and standing `out` from it. Its free end springs away from the wall.
func _on_tower(a: float, r: float, out: float) -> Vector3:
	var y: float = BURST[1] + 0.3 + sin(a) * r
	var bearing: float = BURST[0] + 0.1 + cos(a) * r / _round(y)
	var far := _round(y) + out + 0.9 * pow(clampf((-2.45 - a) * 2.0, 0.0, 1.0), 2.0)
	return Vector3(sin(bearing), 0, cos(bearing)) * far + Vector3.UP * y

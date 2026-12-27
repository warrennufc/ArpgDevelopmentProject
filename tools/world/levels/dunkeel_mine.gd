extends "res://tools/world/levels/dunkeel_yard.gd"
## Dunkeel's mine yard and waypoint stone (World & Levels tool, not shipped): the
## ore road from the iron door, the heaps, the plank floor where ore is picked over
## and the round pit where it was washed. References: Agricola's woodcuts of haul
## roads, sorting floors and buddles, in
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

## Where the ember burns in the waypoint stone, from the stone's foot.
const WAYPOINT_EMBER := Vector3(0.17, 1.6, 0.17)
## The ore road along the ledge (u, v): out of the iron door, round to the heap.
const ORE_ROAD := [
	Vector2(93.2, -16.6), Vector2(93.3, -7.0), Vector2(94.3, 0.1), Vector2(88.2, 3.6)
]
## Rails stand this far either side of the middle.
const GAUGE := 0.42
const SPAR := Color(0.5, 0.46, 0.42, 0.1)
const ORE := Color(0.2, 0.18, 0.2, 0.1)

## A round-cornered stone is this shape, knocked about.
var _ico: Array = []


## One picked stone: twenty faces, no two alike, never a box.
func stone(c: Vector3, r: Vector3, col: Color) -> void:
	if _ico.is_empty():
		_ico = _icosahedron()
	var turn := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
	var v := []
	for p: Vector3 in _ico[0]:
		v.append(c + (turn * p) * r * rng.randf_range(0.72, 1.12))
	for f: Array in _ico[1]:
		var mid: Vector3 = (v[f[0]] + v[f[1]] + v[f[2]]) / 3.0
		# Its underside is never seen.
		if mid.y > c.y - r.y * 0.55:
			KIT.tri(st, v[f[0]], v[f[1]], v[f[2]], vary(col, 0.1), mid - c)


static func _icosahedron() -> Array:
	var g := (1.0 + sqrt(5.0)) * 0.5
	var points := []
	for a: float in [-1.0, 1.0]:
		for q: float in [-g, g]:
			points.append(Vector3(a, q, 0).normalized())
			points.append(Vector3(0, a, q).normalized())
			points.append(Vector3(q, 0, a).normalized())
	var faces := []
	var edge := (points[0] as Vector3).distance_to(points[1]) * 1.01
	for i in range(12):
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				var a: Vector3 = points[i]
				var e: Vector3 = points[j]
				var f: Vector3 = points[k]
				if maxf(a.distance_to(e), maxf(e.distance_to(f), f.distance_to(a))) < edge:
					faces.append([i, j, k])
	return [points, faces]


# --- the ore road -------------------------------------------------------------


func _road_at(t: float) -> Vector2:
	var a: Vector2 = ORE_ROAD[0]
	return a.bezier_interpolate(ORE_ROAD[1], ORE_ROAD[2], ORE_ROAD[3], t)


## A point beside the ore road in this piece's own frame.
func _beside(t: float, side: float, lift: float) -> Vector3:
	var p := _road_at(t)
	var ahead := (_road_at(t + 0.01) - _road_at(t - 0.01)).normalized()
	p += Vector2(-ahead.y, ahead.x) * side
	var q: Vector2 = d.from_ledge(p.x, p.y)
	return xf.affine_inverse() * w3(q.x, q.y, float(b.h_at(q.x, q.y)) + lift)


func _tramway(_s: float) -> Shape3D:
	## Oak rails shod with iron, on sleepers sunk to their backs in a bed of broken
	## spar. One track: from the iron door, round the yard, to the stop by the heap.
	var ties := 27
	for k in range(ties):
		var t := (k + 0.5) / ties
		var a := _beside(t, -0.72 + rng.randf_range(-0.07, 0.07), -0.01)
		var c := _beside(t, 0.72 + rng.randf_range(-0.07, 0.07), -0.01)
		KIT.beam(st, a, c, rng.randf_range(0.15, 0.2), swept(vary(OAK, 0.25)))
	var n := 36
	for side: float in [-GAUGE, GAUGE]:
		for k in range(n):
			var t0 := float(k) / n
			var t1 := float(k + 1) / n
			var wood := swept(vary(OAK, 0.12))
			KIT.beam(st, _beside(t0, side, 0.12), _beside(t1, side, 0.12), 0.13, wood)
			KIT.beam(
				st,
				_beside(t0, side, 0.19),
				_beside(t1, side, 0.19),
				0.05,
				swept(Color(0.34, 0.31, 0.3))
			)
	for k in range(170):
		var t := rng.randf()
		var side := rng.randf_range(-1.0, 1.0)
		if absf(absf(side) - GAUGE) < 0.13:
			continue
		var s := rng.randf_range(0.05, 0.11)
		stone(_beside(t, side, s * 0.3), Vector3(s * 1.3, s, s), SPAR if k % 5 else ORE)
	return null


func _buffer_stop(_s: float) -> Shape3D:
	## Two posts and a beam at the end of the ore road, to catch a runaway tub.
	for x: float in [-0.6, 0.6]:
		KIT.beam(st, on_ground(x, 0, -0.2), Vector3(x, 0.85, 0), 0.2, vary(OAK))
		KIT.beam(st, on_ground(x, 0.62, 0.0), Vector3(x, 0.62, 0.04), 0.14, vary(OAK))
	KIT.beam(st, Vector3(-0.85, 0.66, -0.12), Vector3(0.85, 0.66, -0.12), 0.22, vary(GREY_OAK))
	return box_shape(Vector3(1.7, 1.2, 0.6))


func _ore_cart(_s: float) -> Shape3D:
	## A plank tub on the ore road, heaped and left.
	var sides := [[-0.36, -0.58, 0.32], [0.36, 0.58, 0.32]]
	for q in sides:
		for k in range(4):
			var y0 := 0.42 + k * 0.17
			var lean := lerpf(q[0], q[1], (k + 0.5) / 4.0)
			box(Vector3(lean, y0, 0), Vector3(0.07, 0.16, 1.62), swept(vary(OAK)))
	for s: float in [-1.0, 1.0]:
		for k in range(4):
			var half := lerpf(0.36, 0.58, (k + 0.5) / 4.0)
			box(
				Vector3(0, 0.42 + k * 0.17, s * 0.8),
				Vector3(half * 2.0, 0.16, 0.07),
				swept(vary(GREY_OAK))
			)
		for x: float in [-1.0, 1.0]:
			KIT.beam(
				st, Vector3(x * 0.4, 0.33, s * 0.84), Vector3(x * 0.61, 1.02, s * 0.84), 0.08, RUST
			)
			var hub := Vector3(x * GAUGE - 0.05, 0.36, s * 0.45)
			KIT.prism(
				st,
				Transform3D(Basis(Vector3.BACK, -PI * 0.5), hub),
				Vector3.ZERO,
				0.17,
				0.17,
				0.1,
				12,
				IRON,
				RUST
			)
		KIT.beam(st, Vector3(-0.6, 1.03, s * 0.82), Vector3(0.6, 1.03, s * 0.82), 0.08, RUST)
		KIT.beam(st, Vector3(s * 0.62, 1.03, -0.82), Vector3(s * 0.62, 1.03, 0.82), 0.08, RUST)
	box(Vector3(0, 0.34, 0), Vector3(0.75, 0.1, 1.6), OAK)
	for k in range(46):
		var x := rng.randf_range(-0.48, 0.48)
		var z := rng.randf_range(-0.7, 0.7)
		var y := 0.98 + 0.24 * (1.0 - absf(x) / 0.5) * (1.0 - absf(z) / 0.85)
		var s := rng.randf_range(0.09, 0.17)
		var kind := DEAD_EMBER if k % 5 == 0 else (ROCK if k % 3 == 0 else ORE)
		stone(Vector3(x, y, z), Vector3(s * 1.2, s, s), kind)
	return box_shape(Vector3(1.3, 1.4, 1.8))


func _ore_heap(s: float) -> Shape3D:
	## Tipped, so it lies at the slope loose stone takes: small stuff high on the
	## heap, the big lumps rolled to its foot. A little snow has caught on it.
	KIT.cone(st, Transform3D(), on_ground(0, 0, -0.2), 1.55 * s, 1.1 * s + 0.2, 14, ORE)
	for k in range(int(230 * s)):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.75 * s
		var y := maxf(0.0, 1.0 - r / (1.6 * s)) * 1.08 * s
		var size := lerpf(0.09, 0.2, r / (1.75 * s)) * rng.randf_range(0.7, 1.35)
		var kind := ORE
		if k % 9 == 0:
			kind = DEAD_EMBER
		elif k % 4 == 0:
			kind = ROCK  # takes snow
		elif k % 7 == 0:
			kind = SPAR * Color(0.8, 0.8, 0.8, 1)
		stone(on_ground(cos(a) * r, sin(a) * r, y), Vector3(size * 1.25, size, size), kind)
	KIT.beam(st, on_ground(1.2 * s, 0.6, 0.4), on_ground(1.9 * s, 1.1, 1.3), 0.06, GREY_OAK)
	return b.call("_cyl", 1.4 * s, 1.4)


# --- where the ore was dressed ------------------------------------------------


func _plank_floor(s: float) -> Shape3D:
	## Swept boards under the sorting stone, with what was picked in small piles:
	## dark ore to one side, white spar to the other.
	var z := -1.7 * s
	while z < 1.7 * s:
		var broad := rng.randf_range(0.24, 0.36)
		var x0 := -2.3 * s + rng.randf_range(-0.2, 0.2)
		var x1 := 2.3 * s + rng.randf_range(-0.2, 0.2)
		if rng.randf() < 0.12:
			x1 -= rng.randf_range(0.8, 1.6)
		KIT.beam(
			st,
			on_ground(x0, z, -broad * 0.5 + 0.055),
			on_ground(x1, z, -broad * 0.5 + 0.055),
			broad - 0.03,
			swept(vary(GREY_OAK * Color(1.7, 1.65, 1.6, 1), 0.16))
		)
		z += broad
	for q in [[-1.7, -0.9, ORE], [-1.5, 0.8, DEAD_EMBER], [1.6, -0.7, SPAR], [1.75, 0.75, SPAR]]:
		for k in range(26):
			var a := rng.randf() * TAU
			var r := rng.randf() * 0.42
			var size := rng.randf_range(0.05, 0.1)
			stone(
				on_ground(q[0] * s + cos(a) * r, q[1] * s + sin(a) * r, 0.07 + (0.42 - r) * 0.5),
				Vector3(size * 1.2, size, size),
				q[2]
			)
	return null


func _buddle(_s: float) -> Shape3D:
	## A round washing pit: a low kerb of stones, a boarded cone in the middle and the
	## slurry frozen round it in the rings the sweeps left.
	var stones := 18
	for k in range(stones):
		var a := TAU * k / stones
		var at := on_ground(cos(a) * 1.35, sin(a) * 1.35, 0.1)
		var m := Transform3D(Basis(Vector3.UP, -a), at)
		var tall := rng.randf_range(0.36, 0.46)
		KIT.column(
			st,
			m,
			-0.17,
			0.17,
			-0.23,
			0.225,
			-0.3,
			tall,
			tall + rng.randf_range(-0.05, 0.05),
			BLOCK,
			BLOCK
		)
	var rings := 6
	for k in range(rings):
		var r := lerpf(1.24, 0.5, float(k) / (rings - 1))
		var tone := ICE.lerp(ORE, 0.72 if k % 2 else 0.3)
		KIT.prism(
			st,
			Transform3D(),
			on_ground(0, 0, 0.12 + k * 0.022),
			r,
			r - 0.03,
			0.02,
			24,
			swept(tone),
			swept(tone)
		)
	KIT.cone(st, Transform3D(), on_ground(0, 0, 0.2), 0.46, 0.42, 10, swept(GREY_OAK))
	KIT.beam(st, on_ground(0, 0, 0.3), on_ground(0, 0, 1.25), 0.13, OAK)
	KIT.beam(st, Vector3(-1.05, 1.02, 0.25), Vector3(1.05, 1.02, -0.25), 0.1, GREY_OAK)
	for x: float in [-1.0, 1.0]:
		KIT.beam(st, Vector3(x, 1.02, -x * 0.24), on_ground(x, -x * 0.24, 0.24), 0.07, GREY_OAK)
	return b.call("_cyl", 1.45, 1.0)


func _dead_ember(s: float) -> Shape3D:
	## Ember crystal hauled out of the mountain with its fire gone: black glass on a
	## sled, a cluster grown from one root. Each face has its own tone or it reads as
	## a bundle of logs.
	box(on_ground(0, 0, 0.12), Vector3(2.0, 0.12, 1.3) * s, swept(GREY_OAK))
	for k in range(9):
		var lean := Vector3(rng.randf_range(-0.7, 0.7), 1.0, rng.randf_range(-0.6, 0.6))
		var root := on_ground(rng.randf_range(-0.45, 0.45) * s, rng.randf_range(-0.3, 0.3) * s, 0.1)
		_dead_shard(
			root, lean.normalized(), rng.randf_range(0.7, 1.7) * s, rng.randf_range(0.12, 0.24) * s
		)
	for k in range(16):
		var a := rng.randf() * TAU
		var size := rng.randf_range(0.05, 0.11)
		stone(
			on_ground(cos(a) * 0.9 * s, sin(a) * 0.55 * s, 0.22),
			Vector3(size, size, size * 1.4),
			DEAD_EMBER
		)
	return box_shape(Vector3(1.9, 1.6, 1.2) * s)


func _dead_shard(root: Vector3, up: Vector3, tall: float, r: float) -> void:
	var side := up.cross(Vector3.RIGHT).normalized()
	var ahead := side.cross(up)
	var turn := rng.randf() * TAU
	var tip := root + up * tall + side * r * rng.randf_range(-0.5, 0.5)
	for k in range(6):
		var a0 := turn + TAU * k / 6.0
		var a1 := turn + TAU * (k + 1) / 6.0
		var o0 := side * cos(a0) + ahead * sin(a0)
		var o1 := side * cos(a1) + ahead * sin(a1)
		var shine := rng.randf_range(0.7, 2.6)
		var tone := Color(
			DEAD_EMBER.r * shine, DEAD_EMBER.g * shine, DEAD_EMBER.b * shine * 1.1, 0.1
		)
		var high := up * tall * 0.74
		KIT.quad(
			st,
			root + o0 * r * 0.85,
			root + o1 * r * 0.85,
			root + high + o1 * r,
			root + high + o0 * r,
			tone,
			o0 + o1
		)
		KIT.tri(
			st,
			root + high + o0 * r,
			root + high + o1 * r,
			tip,
			tone * Color(1.4, 1.4, 1.4, 1),
			o0 + o1
		)


# --- the waypoint -------------------------------------------------------------


func waypoint_stone() -> Mesh:
	## A lamp-stone: a split granite pillar with a niche cut through it, the ember
	## behind two iron bars, for this town locks up every flame it has. PLACEHOLDER
	## (issue #177) until World & Levels has one shared waypoint scene.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 177
	var pale := BLOCK * Color(0.86, 0.85, 0.83, 1.0)
	# It faces the fixed camera, as every pillar on this road does.
	var m := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	KIT.column(st, m, -0.43, 0.43, -0.25, 0.25, -0.4, 1.3, 1.3, pale, swept(pale))
	KIT.column(st, m, -0.42, -0.2, -0.245, 0.24, 1.3, 1.92, 1.9, pale, swept(pale))
	KIT.column(st, m, 0.2, 0.41, -0.24, 0.245, 1.3, 1.9, 1.92, pale, swept(pale))
	KIT.column(st, m, -0.21, 0.21, -0.24, -0.1, 1.3, 1.91, 1.91, swept(TAR), swept(TAR))
	KIT.column(st, m, -0.42, 0.41, -0.24, 0.24, 1.9, 2.62, 2.36, pale, pale)
	for x: float in [-0.08, 0.08]:
		KIT.beam(st, m * Vector3(x, 1.28, 0.21), m * Vector3(x, 1.93, 0.21), 0.035, swept(IRON))
	# Ogham down the pillar's edge: strokes across it, in groups.
	var y := 1.12
	for group: int in [2, 4, 1, 3]:
		for k in range(group):
			KIT.beam(st, m * Vector3(0.24, y, 0.252), m * Vector3(0.435, y, 0.252), 0.028, DARK)
			y -= 0.075
		y -= 0.11
	# A kerb of split flags, level with the court, one long gone.
	var flags := 11
	for k in range(flags):
		if k == 7:
			continue
		var a0 := TAU * (k + rng.randf_range(0.03, 0.1)) / flags
		var a1 := TAU * (k + rng.randf_range(0.9, 0.97)) / flags
		var near := rng.randf_range(0.95, 1.05)
		var far := rng.randf_range(1.5, 1.75)
		var top := rng.randf_range(0.08, 0.14)
		var tone := vary(swept(pale), 0.14)
		var ring := []
		for q in [[a0, near], [a0, far], [(a0 + a1) * 0.5, far + 0.09], [a1, far], [a1, near]]:
			ring.append(Vector3(cos(q[0]) * q[1], top, sin(q[0]) * q[1]))
		var mid: Vector3 = (ring[0] + ring[2] + ring[4]) / 3.0
		for i in range(5):
			var p: Vector3 = ring[i]
			var e: Vector3 = ring[(i + 1) % 5]
			var down := Vector3(0, -0.3, 0)
			KIT.tri(st, mid, p, e, tone, Vector3.UP)
			KIT.quad(st, p, e, e + down, p + down, tone, (p + e) * 0.5 - mid)
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("stone_mat"))
	b.save_res(mesh, "mesh_waypoint_stone")
	return mesh

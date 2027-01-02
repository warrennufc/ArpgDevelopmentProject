extends RefCounted
## What grows on Dunkeel's far bank (World & Levels tool, not shipped): mountain pines
## bowed under snow, bare birch and thorn, dead moor grass and bracken, each one mesh that
## dunkeel_bank.gd sets out many times. Drawn by hold_growth.gdshader.
## References: the snow-laden spruce of the High Tatras' tree line for the pines' tiers;
## Scots pine in Glen Affric for trunk and roots. Original work.

const BARK := 0.0
const NEEDLES := 1.0
const GRASS := 2.0

const PINE_BARK := Color(0.25, 0.16, 0.11, 0.0)
const PINE_ROOT := Color(0.15, 0.105, 0.085, 0.0)
const DEEP := Color(0.018, 0.04, 0.036, 0.0)
const GREEN := Color(0.06, 0.125, 0.095, 0.0)
const FROST := Color(0.2, 0.31, 0.26, 0.32)
const WHITE := Color(0.74, 0.79, 0.88, 1.0)
## The wind comes from the south-west: screen left to right.
const LEE := Vector3(0.7071, 0, -0.7071)

var rng := RandomNumberGenerator.new()
var st: SurfaceTool


func start(seed_i: int) -> void:
	rng.seed = seed_i
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func done(mat: Material) -> ArrayMesh:
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## A round limb along `pts`, its colour running through `cols`. Left open at both ends but
## for a lid on the last.
static func limb(
	to: SurfaceTool, pts: Array, radii: Array, cols: Array, sides: int, lid := false
) -> void:
	var rings := []
	var outs := []
	for i in range(pts.size()):
		var fwd: Vector3 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		fwd = fwd.normalized()
		var s1 := fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
		var s2 := fwd.cross(s1)
		var ring := []
		var out := []
		for k in range(sides + 1):
			var a := TAU * (k % sides) / sides
			out.append(s1 * cos(a) + s2 * sin(a))
			ring.append(pts[i] + out[k] * float(radii[i]))
		rings.append(ring)
		outs.append(out)
	for i in range(pts.size() - 1):
		for k in range(sides):
			# Godot's front faces wind clockwise as seen from the front.
			for q: Array in [
				[i, k], [i + 1, k + 1], [i, k + 1], [i, k], [i + 1, k], [i + 1, k + 1]
			]:
				to.set_normal(outs[q[0]][q[1]])
				to.set_color(cols[q[0]])
				to.add_vertex(rings[q[0]][q[1]])
	if not lid:
		return
	var last := pts.size() - 1
	var n: Vector3 = (pts[last] - pts[last - 1]).normalized()
	for k in range(1, sides - 1):
		for j: int in [0, k + 1, k]:
			to.set_normal(n)
			to.set_color(cols[last])
			to.add_vertex(rings[last][j])


# --- pines --------------------------------------------------------------------


## A pine `tall` metres high with `tiers` layers of boughs, the widest `wide` metres out.
func pine(tall: float, tiers: int, wide: float, arms: int, bare: float) -> void:
	st.set_uv(Vector2(BARK, 0))
	var thick := 0.07 + tall * 0.03
	var bow := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var pts := []
	var radii := []
	var cols := []
	for i in range(9):
		var t := i / 8.0
		# It leaned as a sapling and grew straight after: a knee low down.
		var knee := bow * sin(minf(t * 1.9, 1.0) * PI) * tall * 0.1
		pts.append(Vector3(0, t * tall * 0.97 - 0.1, 0) + knee + LEE * t * t * tall * 0.05)
		radii.append(thick * (1.0 - 0.9 * t) * (1.45 if i == 0 else 1.0))
		cols.append(PINE_ROOT.lerp(PINE_BARK, minf(t * 4.0, 1.0)))
	limb(st, pts, radii, cols, 8 if tall > 5.0 else 6)
	if tall > 5.0:
		_roots(thick)
	var first := tall * bare
	# Dead stubs under the crown.
	for k in range(3 if bare > 0.15 else 0):
		var a := rng.randf() * TAU
		var from := _on(pts, tall, first * rng.randf_range(0.55, 0.95))
		var out := Vector3(cos(a), 0.15, sin(a)) * rng.randf_range(0.4, 0.8)
		limb(st, [from, from + out], [0.06, 0.02], [PINE_ROOT, PINE_ROOT], 4)
	for i in range(tiers):
		var t := float(i) / tiers
		# Tiers close up toward the top, and no two reach equally far.
		var y := lerpf(first, tall * 0.96, pow(t, 0.8))
		var reach := wide * pow(1.0 - t, 0.8) * rng.randf_range(0.86, 1.12) + 0.22
		if i == 0:
			reach *= 0.84
		_tier(
			_on(pts, tall, y), reach, maxi(roundi(lerpf(arms, 4.0, t)), 4), 0.55 if i == 0 else 1.0
		)
	_tip(pts[8], tall)


## The trunk's middle at a height.
func _on(pts: Array, tall: float, y: float) -> Vector3:
	var at := clampf((y + 0.1) / (tall * 0.97) * 8.0, 0.0, 7.999)
	return (pts[int(at)] as Vector3).lerp(pts[int(at) + 1], fmod(at, 1.0))


## Roots that stand out of the ground before they dive.
func _roots(thick: float) -> void:
	var n := 5
	var turn := rng.randf() * TAU
	for k in range(n):
		var a := turn + TAU * (k + rng.randf_range(-0.25, 0.25)) / n
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * rng.randf_range(-0.5, 0.5)
		var far := thick * rng.randf_range(3.2, 5.0)
		limb(
			st,
			[
				out * thick * 0.5 + Vector3(0, thick * 2.6, 0),
				out * thick * 1.5 + Vector3(0, thick * 0.9, 0),
				out * far * 0.7 + side * thick + Vector3(0, thick * 0.35, 0),
				out * far + side * thick * 2.2 + Vector3(0, -0.25, 0),
			],
			[thick * 0.55, thick * 0.5, thick * 0.36, thick * 0.16],
			[PINE_BARK, PINE_ROOT, PINE_ROOT, PINE_ROOT],
			5
		)


## One tier: a few broad boughs grown into a skirt, and one soft cap of snow over all of
## them, thick at the trunk and thinning to each bough's tip.
func _tier(from: Vector3, reach: float, boughs: int, bend: float) -> void:
	var turn := rng.randf() * TAU
	var arms := []  # each bough: how far, how low, how much of it is snowed over
	for k in range(boughs):
		var a := turn + TAU * k / boughs
		var far := reach * rng.randf_range(0.74, 1.18)
		far *= 1.0 + 0.16 * Vector3(cos(a), 0, sin(a)).dot(LEE)
		arms.append([far, rng.randf_range(0.4, 0.68) * bend, rng.randf_range(0.74, 0.94)])
	# Across a bough: its middle stands proud, the valley to the next is short and low.
	var steps := [0.0, 0.2, 0.4, 0.6, 0.8]
	var round_it := []
	for k in range(boughs):
		for f: float in steps:
			var one: Array = arms[k]
			var two: Array = arms[(k + 1) % boughs]
			var valley := sin(f * PI)
			var far: float = lerpf(one[0], two[0], smoothstep(0.0, 1.0, f))
			round_it.append(
				[
					turn + TAU * (k + f + rng.randf_range(-0.03, 0.03)) / boughs,
					far * (1.0 - 0.27 * pow(valley, 1.3)),
					lerpf(one[1], two[1], f),
					lerpf(one[2], two[2], f) - 0.06 * valley + rng.randf_range(-0.05, 0.05),
					valley
				]
			)
	var place := func(q: Array, t: float, lift: float) -> Vector3:
		var r: float = q[1] * t
		var y := r * 0.2 - float(q[2]) * r * t - float(q[4]) * 0.11 * r + lift
		return from + Vector3(cos(q[0]) * r, y, sin(q[0]) * r)
	var n := round_it.size()
	# The green: from under the snow to a fringe of hanging sprays.
	for k in range(n):
		var q: Array = round_it[k]
		var q2: Array = round_it[(k + 1) % n]
		var out := Vector3(cos(q[0]), 0, sin(q[0]))
		var up := (Vector3.UP + out * 0.5).normalized()
		var tone := DEEP.lerp(GREEN, 1.0 - 0.75 * float(q[4]))
		var tone2 := DEEP.lerp(GREEN, 1.0 - 0.75 * float(q2[4]))
		var p: Array[Vector3] = [
			place.call(q, 0.4, 0.0),
			place.call(q2, 0.4, 0.0),
			place.call(q2, 1.0, 0.0),
			place.call(q, 1.0, 0.0)
		]
		_leaf([p[0], p[1], p[2]], up, [DEEP, DEEP, tone2])
		_leaf([p[0], p[2], p[3]], up, [DEEP, tone2, tone])
		var wide := p[2].distance_to(p[3])
		var tip := (
			(p[2] + p[3]) * 0.5
			+ out * wide * rng.randf_range(0.1, 0.5)
			+ (p[2] - p[3]) * rng.randf_range(-0.3, 0.3)
		)
		tip -= Vector3.UP * wide * rng.randf_range(0.16, 0.6)
		_leaf([p[3], tip, p[2]], up, [tone, FROST, tone2])
	_cap(round_it, place, from, 0.1 + reach * 0.085)


func _leaf(p: Array, n: Vector3, cols: Array) -> void:
	for i in range(3):
		st.set_normal(n)
		st.set_color(cols[i])
		st.set_uv(Vector2(NEEDLES, p[i].length() * 2.0))
		st.add_vertex(p[i])


## The snow on a tier, one piece right round the trunk.
func _cap(round_it: Array, place: Callable, from: Vector3, thick: float) -> void:
	var outs := [0.1, 0.38, 0.64, 0.85, 1.0]
	var deep := [1.1, 1.0, 0.85, 0.5, 0.02]
	var n := round_it.size()
	var rows := []
	for i in range(outs.size()):
		var row := []
		for q: Array in round_it:
			var t: float = outs[i] * float(q[3])
			row.append(place.call(q, t, thick * float(deep[i]) * (1.0 - 0.25 * float(q[4]))))
		rows.append(row)
	var vertex := func(i: int, k: int) -> void:
		k = k % n
		var p: Vector3 = rows[i][k]
		var along: Vector3 = rows[i][(k + 1) % n] - rows[i][(k + n - 1) % n]
		var down: Vector3 = rows[mini(i + 1, outs.size() - 1)][k] - rows[maxi(i - 1, 0)][k]
		var nrm := along.cross(down).normalized()
		nrm = nrm if nrm.y > 0.0 else -nrm
		var flat := Vector3(p.x - from.x, 0, p.z - from.z).normalized()
		var edge := i == outs.size() - 1
		st.set_normal((nrm + Vector3.UP * 0.25 + flat * (0.9 if edge else 0.15)).normalized())
		st.set_color(Color(0.09, 0.15, 0.13, 0.55) if edge else WHITE)
		st.set_uv(Vector2(NEEDLES, 0.0))
		st.add_vertex(p)
	for i in range(outs.size() - 1):
		for k in range(n):
			for v: Array in [
				[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]
			]:
				vertex.call(v[0], v[1])


## The leader: a thin bent spike, heavy with snow on one side.
func _tip(top: Vector3, tall: float) -> void:
	st.set_uv(Vector2(NEEDLES, 0.0))
	var s := 0.12 + tall * 0.012
	var dark := Color(GREEN.r, GREEN.g, GREEN.b, 0.3)
	limb(
		st,
		[
			top - Vector3.UP * s * 2.6,
			top - Vector3.UP * s * 0.9,
			top + Vector3.UP * s * 0.1 + LEE * s * 0.5,
			top + Vector3.UP * s * 1.0 + LEE * s * 1.0
		],
		[s * 0.9, s * 0.95, s * 0.6, 0.02],
		[dark, WHITE, WHITE, dark],
		6
	)


# --- bare trees ---------------------------------------------------------------


## A birch, thorn or rowan without a leaf: limbs, twigs, and snow lying along them.
func bare_tree(kind: String, tall: float) -> void:
	st.set_uv(Vector2(BARK, 0))
	var thorn := kind == "thorn"
	var bark: Color = {
		"birch": Color(0.72, 0.7, 0.66, 0.0),
		"thorn": Color(0.16, 0.125, 0.1, 0.0),
		"rowan": Color(0.34, 0.31, 0.28, 0.0)
	}[kind]
	var dark := Color(0.14, 0.1, 0.09, 0.0)
	for stem in range(3 if thorn else 2 if kind == "birch" else 1):
		var a := rng.randf() * TAU
		var lean := Vector3(cos(a), 0, sin(a)) * tall * (0.2 if thorn else 0.12 + 0.1 * stem)
		lean += LEE * tall * (0.3 if thorn else 0.1)
		var high := tall * (1.0 - 0.28 * stem)
		var r0 := (0.05 + 0.022 * tall) * (1.1 if thorn else 1.25 - 0.4 * stem)
		var pts := []
		var radii := []
		var cols := []
		for i in range(7):
			var t := i / 6.0
			var kink := Vector3(rng.randfn(), 0, rng.randfn()) * tall * (0.035 if thorn else 0.016)
			pts.append(
				Vector3(0, high * t - 0.15, 0) + lean * pow(t, 1.5) + kink * minf(t * 3.0, 1)
			)
			radii.append(r0 * (1.0 - 0.86 * t) * (1.5 if i == 0 else 1.0))
			cols.append(dark if i == 0 or t > 0.9 or (kind == "birch" and i == 3) else bark)
		limb(st, pts, radii, cols, 7)
		for k in range(5 if thorn else 7):
			var t := rng.randf_range(0.3, 0.95)
			var at: Vector3 = (pts[int(t * 6.0)] as Vector3).lerp(pts[int(t * 6.0) + 1], 0.4)
			var b := a + k * 2.4 + rng.randf_range(-0.4, 0.4)
			var way := Vector3(cos(b), 0.35 if thorn else 1.1, sin(b)).normalized()
			way = (way + LEE * 0.35).normalized()
			_branch(at, way, high * (1.15 - t) * 0.5, r0 * (1.1 - t) * 0.62, [bark, dark], thorn)


func _branch(at: Vector3, way: Vector3, far: float, r: float, cols: Array, thorn: bool) -> void:
	var bend := Vector3(rng.randfn(), 0, rng.randfn()) * 0.16 * far
	var mid := at + way * far * 0.5 + bend
	var sag := Vector3.UP * far * (0.1 if thorn else -0.12)
	var end := at + way * far + sag
	r = maxf(r, 0.03)
	limb(st, [at, mid, end], [r, r * 0.7, r * 0.3], [cols[0], cols[0], cols[1]], 4)
	# Snow lies along the upper side of whatever lies flat enough.
	if way.y < 0.72 or thorn:
		var up := Vector3.UP * r
		limb(
			st,
			[at.lerp(mid, 0.25) + up * 0.6, mid + up * 0.9, mid.lerp(end, 0.7) + up * 0.4],
			[r * 0.5, r * 1.05, r * 0.3],
			[WHITE, WHITE, WHITE],
			3
		)
	for k in range(5):
		var t := 0.3 + 0.17 * k
		var from := at.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(end, t * 2.0 - 1.0)
		var off := Vector3(rng.randfn(), rng.randf_range(-0.2, 1.0), rng.randfn()).normalized()
		var tip := from + (way * 0.8 + off * 0.9).normalized() * far * rng.randf_range(0.3, 0.55)
		var fork := from.lerp(tip, 0.5)
		_twig(from, tip, r * 0.42, cols[1])
		_twig(fork, fork + (off + way).normalized() * far * 0.24, r * 0.3, cols[1])
		_twig(fork, fork + (way - off * 0.6).normalized() * far * 0.24, r * 0.3, cols[1])


## A sliver turned to the camera (the trees hardly turn): a round twig is never seen as one.
func _twig(a: Vector3, c: Vector3, r: float, col: Color) -> void:
	var side := (c - a).cross(Vector3(0.58, 0.57, 0.58)).normalized() * maxf(r, 0.016) * 1.15
	for p: Vector3 in [a - side, a + side, c]:
		st.set_normal(Vector3.UP)
		st.set_color(col)
		st.add_vertex(p)


# --- grass --------------------------------------------------------------------


## A tussock of dead moor grass: many blades out of one narrow foot, fanning upward and
## bowed over by the wind, with a collar of snow round the foot. It is set 12 cm deep.
func tussock(blades: int, tall: float) -> void:
	for k in range(blades):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * r * tall * 0.07
		var high := tall * rng.randf_range(0.6, 1.0) * (1.08 - 0.3 * r)
		var fall := (out * (0.12 + 0.5 * r) + LEE * 0.26) * high
		var mid := foot + Vector3.UP * high * 0.6 + fall * 0.36
		var tip := foot + Vector3.UP * high * rng.randf_range(0.84, 1.0) + fall
		# Broad side to the camera, or a blade is a hair.
		var side := Vector3(0.7071, 0, -0.7071).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		side *= tall * rng.randf_range(0.015, 0.024)
		var straw := Color(0.62, 0.4, 0.17, 0.0).lerp(Color(1.0, 0.78, 0.42, 0.0), rng.randf())
		var half := Color(straw.r * 0.78, straw.g * 0.74, straw.b * 0.68, 0.0)
		var root := Color(straw.r * 0.16, straw.g * 0.13, straw.b * 0.11, 0.0)
		var n := (Vector3.UP * 1.2 + out * 0.5).normalized()
		_blade([foot - side * 0.7, mid - side, foot + side * 0.7], n, [root, half, root])
		_blade([foot + side * 0.7, mid - side, mid + side], n, [root, half, half])
		_blade([mid - side, tip, mid + side], n, [half, straw, half])
	for k in range(7):
		var a0 := TAU * k / 7.0
		var a1 := TAU * (k + 1) / 7.0
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		var low := Vector3(0, 0.07, 0)
		var top := Vector3(0, 0.25, 0)
		_blade(
			[p0 * 0.34 + low, top, p1 * 0.34 + low],
			(Vector3.UP + p0 * 0.5).normalized(),
			[WHITE, WHITE, WHITE]
		)


## Last year's bracken: fronds broken over, rust brown, with snow caught on their backs.
func bracken(fronds: int, tall: float) -> void:
	for k in range(fronds):
		var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / fronds
		var out := (Vector3(cos(a), 0, sin(a)) + LEE * 0.3).normalized()
		var side := Vector3(-out.z, 0, out.x)
		var high := tall * rng.randf_range(0.7, 1.15)
		var far := tall * rng.randf_range(0.7, 1.15)
		var rust := Color(0.42, 0.18, 0.07, 0.0).lerp(Color(0.72, 0.38, 0.15, 0.0), rng.randf())
		var spine := func(t: float) -> Vector3:
			return out * far * t + Vector3.UP * (high * sin(minf(t * 1.25, 1.3) * 2.0) - 0.08)
		var n := (Vector3.UP + out * 0.4).normalized()
		var root := rust * 0.35
		root.a = 0.0
		_blade([-side * 0.02, spine.call(0.45), side * 0.02], n, [root, rust, root])
		for i in range(7):
			var t := 0.24 + 0.108 * i
			var w := tall * 0.36 * (1.08 - t) * rng.randf_range(0.8, 1.2) + 0.03
			var p0: Vector3 = spine.call(t)
			var p1: Vector3 = spine.call(t + 0.06)
			var col := rust
			col.a = 0.36 if t < 0.7 else 0.1
			for s: float in [-1.0, 1.0]:
				var leaf := p0 + side * s * w + out * w * 0.7 - Vector3.UP * w * 0.4
				_blade([p0, leaf, p1], n, [col, rust * 0.8, col])


func _blade(p: Array, n: Vector3, cols: Array) -> void:
	for i in range(3):
		st.set_normal(n)
		st.set_color(cols[i])
		st.set_uv(Vector2(GRASS, 0.0))
		st.add_vertex(p[i])

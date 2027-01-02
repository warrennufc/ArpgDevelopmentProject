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
		var y := lerpf(first, tall * 0.96, pow(t, 0.9))
		var reach := wide * pow(1.0 - t, 0.8) * rng.randf_range(0.86, 1.12) + 0.22
		if i == 0:
			reach *= 0.84
		var n := maxi(roundi(lerpf(arms, 4.0, t)), 4)
		var turn := rng.randf() * TAU
		for k in range(n):
			var a := turn + TAU * (k + rng.randf_range(-0.22, 0.22)) / n
			var far := reach * rng.randf_range(0.78, 1.14)
			far *= 1.0 + 0.16 * Vector3(cos(a), 0, sin(a)).dot(LEE)
			_bough(
				_on(pts, tall, y + rng.randf_range(-0.14, 0.14) * tall / tiers),
				a,
				far,
				far * rng.randf_range(0.42, 0.62) * (0.45 if i == 0 else 1.0),
				minf(far * TAU / n * rng.randf_range(0.36, 0.44), 0.78)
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


## One bough: needles that hang in fingers from a spine bowed by what lies on it, and the
## snow itself, a thick rounded pad that stops short of the green.
func _bough(from: Vector3, a: float, reach: float, droop: float, half: float) -> void:
	var out := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-out.z, 0, out.x)
	var lift := reach * rng.randf_range(0.1, 0.24)
	var curl := reach * rng.randf_range(-0.08, 0.1)
	var spine := func(t: float) -> Vector3:
		return (
			from + out * reach * t + Vector3.UP * (lift * t - droop * t * t) + side * curl * t * t
		)
	var wide := func(t: float) -> float: return half * (0.2 + 0.95 * sin(PI * pow(t, 0.8) * 0.86))
	var n := 4 if reach > 1.7 else 3
	for s: float in [-1.0, 1.0]:
		for i in range(n):
			var t0 := float(i) / n
			var t1 := float(i + 1) / n
			var m0: Vector3 = spine.call(t0)
			var m1: Vector3 = spine.call(t1)
			var w0: float = wide.call(t0)
			var w1: float = wide.call(t1)
			var e0: Vector3 = m0 + side * s * w0 - Vector3.UP * w0 * 0.42
			var e1: Vector3 = m1 + side * s * w1 - Vector3.UP * w1 * 0.42
			var up := (Vector3.UP + side * s * 0.45 + out * 0.25).normalized()
			var c0 := DEEP.lerp(GREEN, t0)
			var c1 := DEEP.lerp(GREEN, t1)
			_leaf([m0, e0, e1], up, [DEEP, c0, c1])
			_leaf([m0, e1, m1], up, [DEEP, c1, c1])
			# The finger: outward, on and down.
			var hang := rng.randf_range(0.34, 0.6) * (w0 + w1) * 0.5 + 0.06
			var tip := (e0 + e1) * 0.5 + side * s * hang * 0.75 + out * hang * 0.8
			tip -= Vector3.UP * hang * rng.randf_range(0.6, 1.0)
			_leaf([e0, tip, e1], up, [c0, FROST, c1])
	var nose: Vector3 = spine.call(1.0)
	var w: float = wide.call(1.0)
	var end := nose + out * reach * 0.13 - Vector3.UP * reach * 0.12
	var low := Vector3.UP * w * 0.42
	_leaf([nose - side * w - low, end, nose + side * w - low], Vector3.UP, [GREEN, FROST, GREEN])
	if rng.randf() < 0.9:  # one in ten has shed its load
		_pad(spine, wide, out, side, n)


func _leaf(p: Array, n: Vector3, cols: Array) -> void:
	for i in range(3):
		st.set_normal(n)
		st.set_color(cols[i])
		st.set_uv(Vector2(NEEDLES, p[i].length() * 2.0))
		st.add_vertex(p[i])


## The snow on a bough.
func _pad(spine: Callable, wide: Callable, out: Vector3, side: Vector3, n: int) -> void:
	var across := [-0.92, -0.62, 0.0, 0.62, 0.92]
	var high := [-0.1, 0.62, 1.0, 0.62, -0.1]
	var lean := [-2.4, -0.9, 0.0, 0.9, 2.4]
	var rows := []
	var from := rng.randf_range(0.05, 0.25)
	for i in range(n + 1):
		var t := lerpf(from, rng.randf_range(0.8, 0.98), float(i) / n)
		var w: float = float(wide.call(t)) * (0.4 if i == n else rng.randf_range(0.62, 0.92))
		var thick := (0.07 + w * 0.34) * (0.3 if i == n else rng.randf_range(0.8, 1.25))
		var row := []
		for j in range(5):
			var x: float = across[j] * w
			var at: Vector3 = spine.call(t)
			at += side * x - Vector3.UP * absf(x) * 0.42 + Vector3.UP * thick * high[j]
			var nrm: Vector3 = Vector3.UP + side * lean[j] + out * (0.9 if i == n else 0.3)
			var col := WHITE
			if j in [0, 4] or i == n:
				col = Color(0.09, 0.15, 0.13, 0.62)
			row.append([at, nrm.normalized(), col])
		rows.append(row)
	for i in range(n):
		for j in range(4):
			for q: Array in [
				rows[i][j],
				rows[i][j + 1],
				rows[i + 1][j + 1],
				rows[i][j],
				rows[i + 1][j + 1],
				rows[i + 1][j]
			]:
				st.set_normal(q[1])
				st.set_color(q[2])
				st.set_uv(Vector2(NEEDLES, 0.0))
				st.add_vertex(q[0])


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
			top + Vector3.UP * s * 0.7 + LEE * s * 0.5,
			top + Vector3.UP * s * 1.7 + LEE * s * 1.6
		],
		[s * 1.3, s * 0.95, s * 0.5, 0.02],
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


## A tussock of dead moor grass: many blades out of one foot, bowed over by the wind.
func tussock(blades: int, tall: float) -> void:
	for k in range(blades):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * r * tall * 0.24 - Vector3.UP * 0.1
		var high := tall * rng.randf_range(0.55, 1.0) * (1.1 - 0.35 * r)
		var fall := (out * (0.2 + 0.45 * r) + LEE * 0.34) * high
		var mid := foot + Vector3.UP * (high * 0.62 + 0.1) + fall * 0.3
		var tip := foot + Vector3.UP * (high * rng.randf_range(0.72, 1.0) + 0.1) + fall
		# Broad side to the camera, or a blade is a hair.
		var side := Vector3(0.7071, 0, -0.7071).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
		side *= tall * rng.randf_range(0.018, 0.03)
		var straw := Color(0.62, 0.4, 0.17, 0.0).lerp(Color(1.0, 0.78, 0.42, 0.0), rng.randf())
		var root := Color(straw.r * 0.3, straw.g * 0.27, straw.b * 0.25, 0.0)
		var n := (Vector3.UP * 1.2 + out * 0.5).normalized()
		_blade([foot - side, mid - side * 0.8, foot + side], n, [root, straw, root])
		_blade([foot + side, mid - side * 0.8, mid + side * 0.8], n, [root, straw, straw])
		_blade([mid - side * 0.8, tip, mid + side * 0.8], n, [straw, straw * 1.1, straw])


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

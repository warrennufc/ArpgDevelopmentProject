extends "res://tools/world/levels/dunkeel_piece.gd"
## Dunkeel's bridge over the gorge (World & Levels tool, not shipped): twenty metres of
## trestle on the river's rocks, decked with split logs, with roped rails and carved posts.
## References: docs/art/inspiration/2026-12-26-act2-dunkeel,
## docs/art/inspiration/reference/act2-slieve-morne.md, the Iron Age oak road of Corlea
## (County Longford) for the split logs, and the old Irish yew figures (Ralaghan) for the
## posts' plain long faces. Original work.

const GROW := preload("res://tools/world/levels/dunkeel_pine.gd")
## Swept clear (alpha 0.1): what snow lies on the bridge is modelled.
const LOG := Color(0.31, 0.215, 0.135, 0.1)
const LOG_GREY := Color(0.35, 0.29, 0.225, 0.1)
const WORN := Color(0.38, 0.3, 0.215, 0.1)
const ROPE := Color(0.42, 0.33, 0.21, 0.1)
const FLUFF := Color(0.74, 0.79, 0.88, 0.0)
## Where the mended and the broken logs lie, by number from the town.
const GAPS := [6, 15, 24, 37]
const SNAPPED := {11: 1.0, 29: -1.0, 41: 1.0}
const MENDED := [[18, 0.62], [33, -0.66]]

## Where snow lies on the deck: side, metres from the middle, half its length, its reach in
## from the rail. Between them the logs are bare to their ends.
const DRIFTS := [
	[-1.0, -8.9, 1.0, 1.0],
	[-1.0, -5.3, 2.0, 1.15],
	[-1.0, -1.5, 0.7, 0.65],
	[-1.0, 2.2, 1.5, 1.05],
	[-1.0, 6.3, 0.8, 1.3],
	[-1.0, 9.4, 0.9, 0.8],
	[1.0, -7.9, 1.5, 1.1],
	[1.0, -4.0, 0.6, 0.7],
	[1.0, -0.7, 1.9, 1.25],
	[1.0, 3.9, 0.9, 0.8],
	[1.0, 8.0, 1.6, 1.1]
]

var _half := 0.0
var _wide := 0.0
var _ends := Vector2.ZERO
var _lie := FastNoiseLite.new()


func bridge(holder: Node, t: Dictionary) -> void:
	var from := Vector2(t["from"][0], t["from"][1])
	var to := Vector2(t["to"][0], t["to"][1])
	_ends = b.call("togher_ends", t)
	var mid := (from + to) * 0.5
	begin_out([mid.x, mid.y], 0.0)
	_lie.seed = 23
	_lie.frequency = 0.5
	_half = from.distance_to(to) * 0.5
	_wide = float(t["width"]) * 0.5
	_trestle()
	_logs()
	_snow()
	for s: float in [-1.0, 1.0]:
		_side(s)
	finish(holder, "Bridge")


## Height of the deck. Local z runs from the town (-half) to the far bank (+half).
func _deck(z: float) -> float:
	return lerpf(_ends.y, _ends.x, (z + _half) / (_half * 2.0))


func _pole(pts: Array, r: float, col: Color, sides := 7) -> void:
	var radii := []
	var cols := []
	for i in range(pts.size()):
		radii.append(r * rng.randf_range(0.9, 1.1))
		cols.append(vary(col, 0.14))
	GROW.limb(st, pts, radii, cols, sides, true)


# --- under the deck -----------------------------------------------------------


func _trestle() -> void:
	var w := _wide
	for x: float in [-w + 0.25, 0.0, w - 0.25]:
		_pole(
			[
				Vector3(x, _deck(-_half) - 0.36, -_half - 0.6),
				Vector3(x, _deck(_half) - 0.36, _half + 0.5)
			],
			0.2,
			OAK
		)
	for tz: float in [-_half + 5.0, 0.6, _half - 4.6]:
		var y := _deck(tz)
		_pole([Vector3(-w - 0.62, y - 0.62, tz), Vector3(w + 0.62, y - 0.62, tz)], 0.2, OAK)
		for s: float in [-1.0, 1.0]:
			var head := Vector3(s * (w - 0.2), y - 0.5, tz)
			var foot := Vector3(s * (w + 2.0), -1.2, tz)
			var knee := head.lerp(foot, 0.5) + Vector3(s * 0.12, 0, 0.06)
			_pole([head, knee, foot], 0.23, OAK, 8)
			_pole(
				[Vector3(s * (w + 0.4), y - 0.7, tz), Vector3(-s * (w + 1.3), y - 6.0, tz)],
				0.13,
				OAK,
				6
			)
			# Lashed where the cross pole rides the leg.
			_lash(head.lerp(foot, 0.36), (foot - head).normalized(), 0.27, 4)
		_pole([Vector3(-w - 1.1, y - 3.6, tz), Vector3(w + 1.1, y - 3.6, tz)], 0.16, OAK)
		icicles(
			Vector3(-w - 0.4, y - 0.75, tz + 0.1), Vector3(w + 0.4, y - 0.75, tz + 0.1), 4.0, 0.9
		)
		# The rocks the legs stand on.
		for s: float in [-1.0, 1.0]:
			boulder(Vector3(s * (w + 2.0), 0.2, tz), Vector3(1.7, 1.2, 1.5), ROCK)
	for s: float in [-1.0, 1.0]:
		_pole(
			[
				Vector3(s * (w - 0.3), 4.6, -_half - 1.2),
				Vector3(s * (w - 0.3), _deck(-_half + 5.0) - 0.6, -_half + 4.9)
			],
			0.17,
			OAK
		)


# --- the deck -----------------------------------------------------------------


## Split logs side by side, round side down, their top edges worn off. A few have shrunk
## apart, one or two have snapped short, and two are patched with a board.
func _logs() -> void:
	var z := -_half - 0.4
	var k := 0
	while z < _half + 0.35:
		var broad := rng.randf_range(0.3, 0.5)
		var x0 := -_wide - rng.randf_range(0.02, 0.38)
		var x1 := _wide + rng.randf_range(0.02, 0.38)
		if SNAPPED.has(k):
			var at := _wide - rng.randf_range(0.34, 0.5)
			if float(SNAPPED[k]) > 0.0:
				x1 = at
			else:
				x0 = -at
		_log(x0, x1, z + broad * 0.5, broad - 0.03)
		for m: Array in MENDED:
			if m[0] == k:
				_patch(m[1], z + broad * 0.5)
		z += broad + (rng.randf_range(0.11, 0.16) if k in GAPS else 0.0)
		k += 1


func _log(x0: float, x1: float, z: float, broad: float) -> void:
	var tone := vary(LOG.lerp(LOG_GREY, rng.randf()), 0.24)
	var lift := rng.randf_range(-0.035, 0.0)
	var turn := rng.randf_range(-0.018, 0.018)
	var n := 8
	# Across the log: front arris, its worn edge, the top, the far worn edge.
	var cut := [[0.5, -0.2], [0.47, -0.065], [0.31, -0.008], [-0.3, 0.0], [-0.48, -0.065]]
	var rows := []
	for i in range(n + 1):
		var t := float(i) / n
		var x := lerpf(x0, x1, t)
		var end := 1.0 - 0.14 * pow(absf(t * 2.0 - 1.0), 6.0)
		var bow := sin(t * 9.0 + z * 5.0) * 0.012
		var worn := smoothstep(1.25, 0.5, absf(x - _way(z)))
		var col := tone.lerp(WORN, worn * 0.55) * rng.randf_range(0.93, 1.07)
		col.a = 0.1
		var row := []
		for q: Array in cut:
			var at := Vector3(x, _deck(z) + lift + q[1] - worn * 0.008, z + q[0] * broad * end)
			at.z += bow + x * turn
			row.append([at, col])
		rows.append(row)
	var outs := [
		Vector3(0, 0.1, 1),
		Vector3(0, 0.75, 0.66),
		Vector3(0, 1, 0.1),
		Vector3(0, 1, -0.1),
		Vector3(0, 0.75, -0.66)
	]
	for i in range(n):
		for j in range(cut.size() - 1):
			for q: Array in [
				[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]
			]:
				st.set_normal((outs[q[1]] as Vector3).normalized())
				st.set_color(
					rows[q[0]][q[1]][1] * (Color(0.45, 0.45, 0.45) if q[1] == 0 else Color.WHITE)
				)
				st.add_vertex(rows[q[0]][q[1]][0])
	# The sawn end, paler than the weathered side.
	var pale := Color(0.4, 0.31, 0.215, 0.1)
	var face: Array = rows[n]
	var low: Vector3 = (face[4][0] as Vector3) - Vector3(0, 0.15, 0)
	for j in range(4):
		KIT.tri(st, low, face[j][0], face[j + 1][0], pale, Vector3.RIGHT)


## A board nailed over a bad place.
func _patch(x: float, z: float) -> void:
	var y := _deck(z) + 0.012
	var turn := rng.randf_range(-0.16, 0.16)
	var tone := Color(0.4, 0.31, 0.22, 0.1)
	box(Vector3(x, y, z), Vector3(0.34, 0.035, 1.25), tone, turn)
	for dz: float in [-0.5, -0.42, 0.44, 0.52]:
		var at := Vector3(x, y + 0.02, z) + Vector3(0.09 * signf(dz * 7.0), 0, dz)
		box(at, Vector3(0.05, 0.03, 0.05), IRON, turn)


# --- snow ---------------------------------------------------------------------


## The middle of the trodden line: people walk a little crooked.
func _way(z: float) -> float:
	return 0.2 * sin(z * 0.43 + 0.7) + 0.16 * _lie.get_noise_1d(z * 1.4)


## Depth of snow on the deck; below zero the logs are bare.
func _heap(x: float, z: float) -> float:
	var lump := _lie.get_noise_2d(x * 2.6, z * 2.2)
	var ragged := 0.5 * _lie.get_noise_2d(x * 3.0 + 50.0, z * 3.4) + 0.35 * lump
	var from_rail := _wide + 0.2 - absf(x)
	var deep := -0.05
	for q: Array in DRIFTS:
		if signf(x) != q[0]:
			continue
		var along := (z - float(q[1])) / float(q[2])
		# Blown from the left: each has a long thin tail and a blunt head.
		var far := Vector2(along, from_rail / float(q[3]) + along * 0.25).length() + ragged
		deep = maxf(deep, 0.1 * (1.0 - far * far))
	return deep + 0.03 * smoothstep(1.5, 1.9, absf(x)) if deep > 0.0 else deep


func _snow() -> void:
	var nx := 30
	var nz := int((_half * 2.0 + 0.9) / 0.2)
	var far := _wide + 0.16
	var at := func(i: int, j: int) -> Vector3:
		var x := lerpf(-far, far, float(i) / nx)
		var z := -_half - 0.36 + j * 0.2
		return Vector3(x, _deck(z) + _heap(x, z) - 0.012, z)
	for j in range(nz):
		for i in range(nx):
			var c: Array[Vector3] = [
				at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)
			]
			var bare := true
			for p in c:
				bare = bare and p.y < _deck(p.z) - 0.03
			if bare:
				continue
			for k: int in [0, 1, 2, 0, 2, 3]:
				var p := c[k]
				var slope := Vector3(
					_heap(p.x - 0.15, p.z) - _heap(p.x + 0.15, p.z),
					0.215,
					_heap(p.x, p.z - 0.15) - _heap(p.x, p.z + 0.15)
				)
				st.set_normal(slope.normalized())
				st.set_color(FLUFF)
				st.add_vertex(p)
	# Its broken edge over the log ends.
	for s: float in [-1.0, 1.0]:
		for j in range(nz):
			var i := 0 if s < 0.0 else nx
			var p: Vector3 = at.call(i, j)
			var q: Vector3 = at.call(i, j + 1)
			if maxf(p.y - _deck(p.z), q.y - _deck(q.z)) > 0.0:
				var low := Vector3(s * 0.05, -0.16, 0)
				KIT.quad(st, p, q, q + low, p + low, SNOW, Vector3(s, 0.4, 0))


# --- rails --------------------------------------------------------------------


func _side(s: float) -> void:
	var n := 6
	var heads := []
	for k in range(n + 1):
		var z := lerpf(-_half + 1.3, _half - 0.15, float(k) / n)
		z += 0.0 if k in [0, n] else rng.randf_range(-0.35, 0.35)
		var foot := Vector3(s * (_wide + 0.22), _deck(z) - 0.5, z)
		var carved := k % 3 == 0
		var lean := Vector3(s * rng.randf_range(0.03, 0.12), 0, rng.randf_range(-0.07, 0.07))
		var top := foot + Vector3(0, 1.56 if carved else rng.randf_range(1.4, 1.52), 0) + lean
		_pole([foot, foot.lerp(top, 0.5), top], 0.18 if carved else 0.14, LOG, 8)
		if carved:
			_head(top, 0.25)
		else:
			_cap(top, 0.17)
		heads.append([foot, top, carved])
	var broken := 3 if s > 0.0 else 1
	for k in range(n):
		for level: float in [0.8, 0.52]:
			var a: Vector3 = (heads[k][0] as Vector3).lerp(heads[k][1], level)
			var c: Vector3 = (heads[k + 1][0] as Vector3).lerp(heads[k + 1][1], level)
			if level < 0.6 and k == broken:
				_slack(a, c)
				continue
			_rail(a, c, s, level > 0.6)
	for h: Array in heads:
		for level: float in [0.8, 0.52]:
			var at: Vector3 = (h[0] as Vector3).lerp(h[1], level)
			_lash(at, Vector3(0.25 * s, 1, 0.3).normalized(), 0.2 if h[2] else 0.165, 3)


## A pole laid from post to post, tired in the middle, with snow on it here and there.
func _rail(a: Vector3, c: Vector3, s: float, top: bool) -> void:
	var r := 0.095 if top else 0.07
	var sag := rng.randf_range(0.07, 0.17)
	var along := (c - a).normalized() * 0.22
	var inside := Vector3(-s * 0.1, 0, 0) if top else Vector3(s * 0.08, 0, 0)
	var pts := []
	for i in range(6):
		var t := i / 5.0
		var at := (a - along).lerp(c + along, t) + inside
		pts.append(at - Vector3(0, sag * sin(t * PI) + rng.randf_range(0, 0.02), 0))
	_pole(pts, r, LOG_GREY if top else LOG, 7)
	if not top:
		return
	var i := rng.randi_range(0, 3)
	while i < 4:
		var n := 1
		var run := []
		var radii := []
		for k in range(n * 2 + 1):
			var t := i + k * 0.5
			var at: Vector3 = (pts[int(t)] as Vector3).lerp(pts[mini(int(t) + 1, 5)], fmod(t, 1.0))
			var end := k in [0, n * 2]
			run.append(at + Vector3(0, r * (0.45 if end else 0.72), 0))
			radii.append(r * (0.35 if end else rng.randf_range(0.85, 1.2)))
		GROW.limb(st, run, radii, run.map(func(_p: Vector3) -> Color: return FLUFF), 6)
		i += n + rng.randi_range(2, 3)


## Where the lower rail is gone somebody has strung a rope.
func _slack(a: Vector3, c: Vector3) -> void:
	var pts := []
	for i in range(8):
		var t := i / 7.0
		pts.append(a.lerp(c, t) - Vector3(0, 0.34 * sin(t * PI), 0))
	_pole(pts, 0.035, ROPE, 5)


## Turns of rope round a post.
func _lash(at: Vector3, axis: Vector3, r: float, turns: int) -> void:
	var s1 := axis.cross(Vector3.RIGHT).normalized()
	var s2 := axis.cross(s1)
	for k in range(turns):
		var mid := at + axis * (k - (turns - 1) * 0.5) * 0.062
		var tilt := rng.randf_range(-0.03, 0.03)
		var pts := []
		for i in range(9):
			var a := TAU * i / 8.0
			pts.append(mid + (s1 * cos(a) + s2 * sin(a)) * r + axis * tilt * cos(a))
		var col := vary(ROPE, 0.18)
		GROW.limb(
			st,
			pts,
			pts.map(func(_p: Vector3) -> float: return 0.036),
			[col, col, col, col, col, col, col, col, col],
			4
		)


## A lump of snow on a post's end.
func _cap(top: Vector3, r: float) -> void:
	GROW.limb(
		st,
		[
			top - Vector3(0, 0.02, 0),
			top + Vector3(0, 0.05, 0),
			top + Vector3(0.01, 0.12, 0),
			top + Vector3(0.02, 0.155, 0)
		],
		[r * 1.0, r * 1.15, r * 0.8, r * 0.2],
		[FLUFF, FLUFF, FLUFF, FLUFF],
		8,
		true
	)


## A post's carved head: a long plain face, brow over sunk eyes, a wedge of a nose, looking
## at whoever comes down the road.
func _head(top: Vector3, r: float) -> void:
	# Height, girth to the side, depth to the front, each in head widths.
	var rows := [
		[-0.5, 0.62, 0.62],
		[-0.3, 0.72, 0.9],
		[0.1, 0.9, 1.05],
		[0.55, 1.0, 1.0],
		[1.0, 1.08, 0.94],
		[1.16, 1.12, 1.2],
		[1.42, 1.06, 1.12],
		[1.8, 0.78, 0.8]
	]
	var tone := LOG_GREY.lightened(0.12)
	tone.a = 0.1
	var n := 12
	var rings := []
	for q: Array in rows:
		var ring := []
		for k in range(n + 1):
			var a := TAU * k / n
			var at := Vector3(sin(a) * q[1], q[0], cos(a) * q[2])
			var shade := 1.0
			if at.z > 0.0:
				# The sockets, either side of the nose.
				if q[0] in [0.55, 1.0] and k in [1, 2, n - 1, n - 2]:
					at.z -= 0.2
					shade = 0.16
				if k in [0, n] and q[0] > 0.4 and q[0] < 1.1:
					at.z += 0.4 if q[0] < 0.9 else 0.24
					shade = 1.5
				if q[0] == 0.1 and k in [0, 1, n - 1, n]:
					at.z -= 0.12
					shade = 0.45
			ring.append([top + at * r, tone * Color(shade, shade, shade, 1.0)])
		rings.append(ring)
	for i in range(rings.size() - 1):
		for k in range(n):
			var p: Array = [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
			var out: Vector3 = (p[0][0] + p[2][0]) * 0.5 - top
			out.y = 0.0
			var normal: Vector3 = (p[2][0] - p[0][0]).cross(p[3][0] - p[1][0]).normalized()
			if normal.dot(out) < 0.0:
				normal = -normal
				p = [p[1], p[0], p[3], p[2]]
			for j: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(normal)
				st.set_color(p[j][1])
				st.add_vertex(p[j][0])
	_cap(top + Vector3(0, r * 1.75, -r * 0.2), r * 0.74)

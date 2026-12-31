extends "res://tools/world/levels/kilfarrow_works.gd"
## The Thorn Abbey's stone works (World & Levels tool, not shipped): broken and
## whole walls with their windows and doors, the cloister arcade, the nave's piers,
## the barred alms gate, the north postern and the round tower of the third beacon.
## Everything here opens before the hero (town_stone_open.gdshader), so no wall can
## hide a fight. Laid out in layouts/act3_thorn_abbey.py.
##
## References: Ross Errilly friary (cloister, slype, church), Corcomroe and Jerpoint
## (nave piers), Kilmacduagh and Glendalough (round towers). Original work.

const ABBEY := Color(0.33, 0.325, 0.33, 1.0)
const OLD := Color(0.36, 0.35, 0.335, 1.0)
const HALF_THICK := 0.5
const FOOT := -1.4


func begin(x: float, y: float, face_to: Variant = null, yaw := 0.0) -> void:
	super(x, y, face_to, yaw)
	opens = true
	rng.seed = hash("abbey_%.1f_%.1f" % [x, y])


# --- walls ------------------------------------------------------------------------


## One wall of the layout: {id, line, height, style, cuts}. Local x runs along the
## line; the dressed face looks at the camera, whichever way the line was drawn.
func abbey_wall(holder: Node, w: Dictionary) -> void:
	var a := Vector2(w["line"][0], w["line"][1])
	var c := Vector2(w["line"][2], w["line"][3])
	var long := a.distance_to(c)
	var mid := (a + c) * 0.5
	begin(mid.x, mid.y, null, rad_to_deg((c - a).angle()))
	opens = _hides_floor(a, c, w["height"])
	var s := 1.0 if xf.basis.z.dot(TO_CAMERA) > 0.0 else -1.0
	var front := frame(Vector3(0, 0, HALF_THICK * s), Vector3(0, 0, s))
	var top: float = w["height"]
	var ruin: bool = w["style"] == "ruin"
	var cuts: Array = w["cuts"].map(
		func(q: Array) -> Array: return [q[0] - long * 0.5, q[1], q[2], q[3], q[4]]
	)
	var xs := _cut_lines(long, cuts)
	var tops := []
	for x: float in xs:
		tops.append(_broken_top(x, long, top, cuts) if ruin else top)
	for i in range(xs.size() - 1):
		_strip(xs[i], xs[i + 1], tops[i], tops[i + 1], cuts, s)
	for e in [[xs[0], tops[0], -1.0], [xs[-1], tops[-1], 1.0]]:
		var end := frame(Vector3(e[0], 0, 0), Vector3(e[2], 0, 0))
		_patch(end, -HALF_THICK, HALF_THICK, FOOT, e[1], ABBEY)
	for q in cuts:
		if q[4] == "arch":
			_way(q, s)
			continue
		opening(front, [q[0] * s - q[1], q[0] * s + q[1], q[2], q[3]], ABBEY, _glass(q[4]))
		if q[4] == "violet":
			_tracery(front, q[0] * s, q)
			source("violet_pane", front * Vector3(q[0] * s, minf(q[2] + 0.6, 2.2), 0.9))
	_beds(xs, cuts)
	if ruin:
		_ragged_top(xs, tops)
		_rubble_fall(long, s)
	else:
		_coping(long, top)
	if w["style"] == "slate":
		_range_roof(long, top, s)
	_wall_body(holder, w["id"], long, top, cuts)


## Whether a hero could stand where this wall would hide them: walkable ground up
## to 1.41 times its height behind it, seen from the camera. Other walls never open.
func _hides_floor(a: Vector2, c: Vector2, height: float) -> bool:
	var away := Vector2(-1, 1).normalized()
	for i in range(int(a.distance_to(c)) + 1):
		var at := a.move_toward(c, float(i))
		for k in range(2, int((height * 1.42 + 1.0) * 2.0)):
			var p := at + away * k * 0.5
			if b.field_at(b.sd_walk, p.x, p.y) < -0.2:
				return true
	return false


func _glass(kind: String) -> String:
	return kind


## Where the wall must be split: every 0.6 m, at each opening's jambs and through
## the curve of each arch.
func _cut_lines(long: float, cuts: Array) -> Array:
	var xs := []
	var n := maxi(int(long / 0.6), 1)
	for k in range(n + 1):
		var x := lerpf(-long * 0.5, long * 0.5, float(k) / n)
		var inside := cuts.any(func(q: Array) -> bool: return absf(x - q[0]) < q[1] + 0.05)
		if not inside:
			xs.append(x)
	for q in cuts:
		var steps := 12 if q[4] == "arch" else 1
		for k in range(steps + 1):
			xs.append(q[0] + q[1] * -cos(PI * k / steps))
	xs.sort()
	# No slivers: two cuts in the same place are one.
	var out := []
	for x: float in xs:
		if out.is_empty() or x - out[-1] > 0.004:
			out.append(x)
	return out


## A wall the roof tore down: it steps and slumps, but always stands over a window.
func _broken_top(x: float, long: float, top: float, cuts: Array) -> float:
	var at := xf * Vector3(x, 0, 0)
	var n: float = b.noise2.get_noise_2d(at.x * 1.3 + 9.0, at.z * 1.3)
	var bite: float = b.noise.get_noise_2d(at.x * 3.1 + 60.0, at.z * 3.1)
	var h := top * (0.86 + 0.16 * n - 0.55 * smoothstep(0.05, 0.4, bite))
	h = snappedf(h, 0.29) + rng.randf_range(-0.05, 0.05)
	# Corners stand longest.
	h = maxf(h, top * 0.9 * smoothstep(2.2, 0.6, long * 0.5 - absf(x)))
	for q in cuts:
		if absf(x - q[0]) < q[1] + 0.75:
			h = maxf(h, float(q[3]) + 0.55)
	return clampf(h, 0.7, top)


func _strip(x0: float, x1: float, h0: float, h1: float, cuts: Array, s: float) -> void:
	var mid := (x0 + x1) * 0.5
	var hole: Array = []
	for q in cuts:
		if absf(mid - q[0]) < q[1]:
			hole = q
	for side in [s, -s]:
		var z: float = side * HALF_THICK
		var out := Vector3(0, 0, side)
		if hole.is_empty() or (hole[4] != "arch" and side != s):
			_band(x0, x1, [FOOT, FOOT], [h0, h1], z, out)
		elif hole[4] == "arch":
			_band(x0, x1, [_arch_y(x0, hole), _arch_y(x1, hole)], [h0, h1], z, out)
		else:
			_band(x0, x1, [FOOT, FOOT], [hole[2], hole[2]], z, out)
			_band(x0, x1, [hole[3], hole[3]], [h0, h1], z, out)
	KIT.quad(
		st,
		Vector3(x0, h0, HALF_THICK),
		Vector3(x1, h1, HALF_THICK),
		Vector3(x1, h1, -HALF_THICK),
		Vector3(x0, h0, -HALF_THICK),
		dim(DRESSED, 0.42),
		Vector3.UP
	)


func _band(x0: float, x1: float, lo: Array, hi: Array, z: float, out: Vector3) -> void:
	KIT.quad(
		st,
		Vector3(x0, lo[0], z),
		Vector3(x1, lo[1], z),
		Vector3(x1, hi[1], z),
		Vector3(x0, hi[0], z),
		ABBEY,
		out
	)


## The intrados of an arch `q` over x: straight jambs, then a round head.
func _arch_y(x: float, q: Array) -> float:
	var u := clampf((x - q[0]) / q[1], -1.0, 1.0)
	return q[3] - q[1] * (1.0 - sqrt(1.0 - u * u))


## The dressed way through: jambs, voussoirs and the vault between the faces.
func _way(q: Array, s: float) -> void:
	var half: float = q[1]
	var line := []
	for p: Vector2 in arch_line(half, float(q[3]) - half, half):
		line.append(p)
	for side in [s, -s]:
		var t := frame(Vector3(q[0], 0, side * HALF_THICK), Vector3(0, 0, side))
		for k in range(line.size() - 1):
			var m: Vector2 = (line[k] + line[k + 1]) * 0.5
			var run: Vector2 = line[k + 1] - line[k]
			var turn := t * Transform3D(Basis(Vector3.BACK, run.angle()), Vector3(m.x, m.y, 0.02))
			var size := Vector3(run.length() + 0.03, 0.38, 0.18)
			_dressed(turn, Vector3(0, 0.19, 0), size, side == s)
		var y := line[0].y - 0.17 as float
		var i := 0
		while y > -0.2:
			var w := 0.5 if i % 2 else 0.32
			for e in [-1.0, 1.0]:
				var c := Vector3(e * (half + w * 0.5), y, 0.02)
				_dressed(t, c, Vector3(w, 0.32, 0.18), side == s)
			y -= 0.34
			i += 1
	var pts := line.duplicate()
	pts.push_front(Vector2(-half, -1.0))
	pts.push_back(Vector2(half, -1.0))
	for k in range(pts.size() - 1):
		var p: Vector2 = pts[k] + Vector2(q[0], 0)
		var r: Vector2 = pts[k + 1] + Vector2(q[0], 0)
		var hub := Vector3(q[0], 1.4, 0)
		KIT.quad(
			st,
			Vector3(p.x, p.y, HALF_THICK),
			Vector3(r.x, r.y, HALF_THICK),
			Vector3(r.x, r.y, -HALF_THICK),
			Vector3(p.x, p.y, -HALF_THICK),
			dim(DRESSED, 0.8),
			hub - Vector3((p.x + r.x) * 0.5, (p.y + r.y) * 0.5, 0)
		)


## One dressed stone of a way through. On the far side of the wall it has no top and no
## back: those lie in the wall's own stone, and once the wall opens they would hang in
## front of its broken core as a thin ring. Without them the shader paints the core there.
func _dressed(t: Transform3D, c: Vector3, size: Vector3, near: bool) -> void:
	var col := vary(DRESSED, 0.14)
	if near:
		box(t, c, size, col)
		return
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return t * (c + Vector3(x, y, z) * h)
	for f in [
		[p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1), t.basis.z],
		[p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1), -t.basis.x],
		[p.call(1, -1, -1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), t.basis.x],
	]:
		KIT.quad(st, f[0], f[1], f[2], f[3], col, f[4])


## Bars and switchline heads in the wide windows.
func _tracery(t: Transform3D, x: float, q: Array) -> void:
	if q[1] < 1.0 or q[2] < 1.0:
		return
	var y: float = q[3] - 0.9
	for k in range(3):
		var at: float = x + (k - 1) * q[1] * 0.66
		for e in [-1.0, 1.0]:
			KIT.beam(
				st,
				t * Vector3(at + e * q[1] * 0.33, y, -0.12),
				t * Vector3(at, y + 0.85, -0.12),
				0.12,
				DRESSED
			)


## Core stone just under the height the wall opens at.
func _beds(xs: Array, cuts: Array) -> void:
	var at: float = xs[0]
	var ways := cuts.filter(func(q: Array) -> bool: return float(q[2]) < 1.0)
	ways.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for q in ways:
		if q[4] == "arch":
			stump(at, q[0] - q[1], -HALF_THICK, HALF_THICK)
			at = q[0] + q[1]
	stump(at, xs[-1], -HALF_THICK, HALF_THICK)


func _coping(long: float, top: float) -> void:
	var n := maxi(int(long / 0.8), 1)
	for k in range(n):
		var x := lerpf(-long * 0.5, long * 0.5, (k + 0.5) / n)
		var tilt := Basis(Vector3.BACK, rng.randf_range(-0.04, 0.04))
		if rng.randf() < 0.9:
			box(
				Transform3D(tilt, Vector3(x, top, 0)),
				Vector3(0, 0.08, 0),
				Vector3(long / n - 0.03, 0.2, HALF_THICK * 2.0 + 0.24),
				vary(DRESSED, 0.16)
			)


## What has come off the top lies along the foot, on the side the camera sees.
func _rubble_fall(long: float, s: float) -> void:
	for k in range(int(long * 1.3)):
		var x := rng.randf_range(-long * 0.5, long * 0.5)
		var out := HALF_THICK + absf(rng.randfn(0.0, 0.4))
		var big := rng.randf_range(0.1, 0.27)
		var p := on_ground(x, s * out, big * 0.3)
		KIT.rock(st, p, Vector3(big * 1.3, big * 0.8, big), dim(DRESSED, 0.72), rng)


## The range behind the wall still has a slope of its roof, holed to the laths.
func _range_roof(long: float, top: float, s: float) -> void:
	var deep := 3.4
	var rise := 2.3
	var nx := maxi(int(long / 0.7), 2)
	var nz := 6
	for k in range(nx + 1):
		if k % 2 == 0:
			var x := lerpf(-long * 0.5, long * 0.5, float(k) / nx)
			KIT.beam(
				st,
				Vector3(x, top - 0.1, s * 0.3),
				Vector3(x, top + rise - 0.12, -s * deep),
				0.14,
				OAK
			)
	for i in range(nx):
		for j in range(nz):
			var x0 := lerpf(-long * 0.5, long * 0.5, float(i) / nx)
			var x1 := lerpf(-long * 0.5, long * 0.5, float(i + 1) / nx)
			var at := xf * Vector3(x0, 0, j)
			if b.noise.get_noise_2d(at.x * 5.0, at.z * 5.0 + 30.0) > 0.16:
				continue
			var v0 := float(j) / nz
			var v1 := float(j + 1) / nz
			var z0 := lerpf(s * 0.85, -s * deep, v0)
			var z1 := lerpf(s * 0.85, -s * deep, v1)
			var sag := 0.12 * sin(PI * float(i) / nx)
			var y0 := top + 0.12 + rise * v0 - sag * v0
			var y1 := top + 0.12 + rise * v1 - sag * v1
			var out := Vector3(0, deep, s * rise)
			KIT.quad(
				st,
				Vector3(x0, y0, z0),
				Vector3(x1, y0, z0),
				Vector3(x1, y1, z1),
				Vector3(x0, y1, z1),
				SLATES,
				out
			)
	for e in [-1.0, 1.0]:
		KIT.tri(
			st,
			Vector3(e * long * 0.5, top, s * 0.4),
			Vector3(e * long * 0.5, top, -s * deep),
			Vector3(e * long * 0.5, top + rise, -s * deep),
			ABBEY,
			Vector3(e, 0, 0)
		)


## What the roof left along a broken top: loose stones of both skins, some gone, bedded
## in the core.
func _ragged_top(xs: Array, tops: Array) -> void:
	for i in range(xs.size() - 1):
		var wide: float = xs[i + 1] - xs[i]
		if wide < 0.2:
			continue
		var slope := Basis(Vector3.BACK, atan2(tops[i + 1] - tops[i], wide) * 0.6)
		for z in [-0.3, 0.02, 0.32]:
			if rng.randf() < 0.24:
				continue
			var high := rng.randf_range(0.12, 0.3)
			var size := Vector3(
				wide * rng.randf_range(0.6, 1.02), high, rng.randf_range(0.26, 0.42)
			)
			var turn := slope * Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
			var at := Vector3(
				(xs[i] + xs[i + 1]) * 0.5 + rng.randf_range(-0.06, 0.06),
				(float(tops[i]) + float(tops[i + 1])) * 0.5 + high * 0.28,
				z + rng.randf_range(-0.05, 0.05)
			)
			_sett(Transform3D(turn, at), size, vary(dim(DRESSED, 0.68), 0.24))


## Colliders between the ways through.
func _wall_body(holder: Node, id: String, long: float, top: float, cuts: Array) -> void:
	var spans := []
	var at := -long * 0.5
	var ways := cuts.filter(func(q: Array) -> bool: return q[4] == "arch")
	ways.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for q in ways:
		spans.append([at, q[0] - q[1]])
		at = q[0] + q[1]
	spans.append([at, long * 0.5])
	spans = spans.filter(func(q: Array) -> bool: return q[1] - q[0] > 0.1)
	var tall := maxf(top, 3.0) + 1.0
	var node: Node3D = null
	for q in spans:
		var size := Vector3(q[1] - q[0], tall, HALF_THICK * 2.0)
		var centre := Vector3((q[0] + q[1]) * 0.5, tall * 0.5 - 1.0, 0)
		if node == null:
			node = finish(holder, "Wall_%s" % id, slab(size), Transform3D(Basis(), centre))
		else:
			block(node, "Shape%d" % node.get_child_count(), centre, size)


# --- the cloister and the nave --------------------------------------------------------


## One side of the garth: a dwarf wall, paired shafts, pointed arches and a coping.
## From bay `broken` on, the roof took it down to stumps.
func arcade(holder: Node, q: Array, i: int) -> void:
	var a := Vector2(q[0], q[1])
	var c := Vector2(q[2], q[3])
	var long := a.distance_to(c)
	begin((a.x + c.x) * 0.5, (a.y + c.y) * 0.5, null, rad_to_deg((c - a).angle()))
	var bays := int(long / 2.0)
	var fallen: int = q[4]
	box(Transform3D(), Vector3(0, -0.1, 0), Vector3(long + 0.6, 1.4, 0.62), ABBEY)
	box(Transform3D(), Vector3(0, 0.64, 0), Vector3(long + 0.7, 0.12, 0.76), DRESSED)
	for k in range(bays + 1):
		var x := lerpf(-long * 0.5, long * 0.5, float(k) / bays)
		var down := fallen >= 0 and k > fallen and k < bays
		var tall := rng.randf_range(0.15, 0.95) if down else 1.35
		for z in [-0.16, 0.16]:
			KIT.prism(st, Transform3D(), Vector3(x, 0.7, z), 0.13, 0.1, 0.14, 8, DRESSED, DRESSED)
			KIT.prism(
				st, Transform3D(), Vector3(x, 0.84, z), 0.075, 0.075, tall, 8, DRESSED, DRESSED
			)
		if down:
			continue
		box(Transform3D(), Vector3(x, 2.27, 0), Vector3(0.38, 0.17, 0.62), DRESSED)
		if k < bays and (fallen < 0 or k + 1 <= fallen):
			_pointed_bay(x, long / bays)
	if fallen >= 0:
		for k in range(26):
			var x := lerpf(-long * 0.5 + fallen * long / bays, long * 0.5, rng.randf())
			var p := on_ground(x, rng.randf_range(-1.1, 1.1), 0.05)
			KIT.rock(st, p, Vector3(0.25, 0.15, 0.2), dim(DRESSED, 0.85), rng)
	finish(
		holder,
		"Arcade_%d" % i,
		slab(Vector3(long + 0.6, 3.0, 0.7)),
		Transform3D(Basis(), Vector3(0, 0.8, 0))
	)


func _pointed_bay(x: float, wide: float) -> void:
	var n := 8
	var head := func(u: float) -> float:
		var d := absf(u - 0.5) * 2.0
		return 2.36 + 0.78 * sqrt(maxf(1.0 - pow(d, 1.7), 0.0))
	for k in range(n):
		var u0 := float(k) / n
		var u1 := float(k + 1) / n
		var x0 := x + 0.15 + (wide - 0.3) * u0
		var x1 := x + 0.15 + (wide - 0.3) * u1
		var y0: float = head.call(u0)
		var y1: float = head.call(u1)
		KIT.column(st, Transform3D(), x0, x1, -0.2, 0.2, maxf(y0, y1), 3.42, 3.42, ABBEY, DRESSED)
		KIT.beam(st, Vector3(x0, y0 + 0.05, 0.22), Vector3(x1, y1 + 0.05, 0.22), 0.13, DRESSED)
		KIT.beam(st, Vector3(x0, y0 + 0.05, -0.22), Vector3(x1, y1 + 0.05, -0.22), 0.13, DRESSED)
	KIT.column(st, Transform3D(), x - 0.15, x + 0.15, -0.2, 0.2, 2.3, 3.42, 3.42, ABBEY, DRESSED)
	box(Transform3D(), Vector3(x + wide * 0.5, 3.5, 0), Vector3(wide - 0.03, 0.15, 0.62), DRESSED)


## A nave pier: clustered shafts, sheared off or still carrying a rib of its arch.
func pier(holder: Node, p: Array, i: int) -> void:
	begin(p[0], p[1])
	var tall: float = p[2]
	var broken := tall < 4.0
	box(Transform3D(), Vector3(0, 0.12, 0), Vector3(1.5, 0.5, 1.5), DRESSED)
	KIT.prism(st, Transform3D(), Vector3(0, 0.36, 0), 0.72, 0.56, 0.24, 8, DRESSED, DRESSED)
	var top := minf(tall, 4.0)
	# Drum on drum, each a hair out of true with the last; four shafts stand against it.
	var y := 0.5
	while y < top + 0.45:
		var high := minf(rng.randf_range(0.36, 0.5), top + 0.5 - y)
		var turn := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), Vector3.ZERO)
		var tone := vary(OLD if rng.randf() < 0.5 else DRESSED, 0.14)
		tone.a = 0.25
		KIT.prism(st, turn, Vector3(0, y, 0), 0.45, 0.45, high - 0.02, 8, tone, dim(tone, 0.6))
		for k in range(4):
			var out := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * k) * 0.44
			if not (broken and y > top - 0.4 and rng.randf() < 0.6):
				KIT.prism(
					st, turn, out + Vector3(0, y, 0), 0.165, 0.165, high - 0.02, 7, tone, tone
				)
		y += high
	KIT.prism(st, Transform3D(), Vector3(0, 0.6, 0), 0.62, 0.52, 0.1, 12, DRESSED, DRESSED)
	if broken:
		for k in range(5):
			var at := Vector3(rng.randfn(0, 0.16), top + 0.5 + 0.09 * (k % 3), rng.randfn(0, 0.16))
			var tip := Basis.from_euler(
				Vector3(rng.randfn(0, 0.2), rng.randf() * TAU, rng.randfn(0, 0.2))
			)
			var size := Vector3(0.42, 0.24, 0.32) * rng.randf_range(0.7, 1.1)
			_sett(Transform3D(tip, at), size, vary(dim(DRESSED, 0.65), 0.2))
		for k in range(9):
			var at := on_ground(rng.randfn(0, 0.9), rng.randfn(0, 0.7), 0.05)
			KIT.rock(st, at, Vector3(0.3, 0.2, 0.25), dim(DRESSED, 0.8), rng)
	else:
		KIT.prism(st, Transform3D(), Vector3(0, 4.35, 0), 0.5, 0.78, 0.4, 8, DRESSED, DRESSED)
		box(Transform3D(), Vector3(0, 4.82, 0), Vector3(1.4, 0.18, 1.2), DRESSED)
		if p[3]:
			_nave_arch(5.2, 4.9)
		else:
			_rib_stub(4.9)
	finish(holder, "Pier_%d" % i, b.call("_cyl", 0.62, 4.0), Transform3D(Basis(), Vector3(0, 2, 0)))


func _nave_arch(span: float, spring: float) -> void:
	var line := arch_line(span * 0.5 - 0.5, spring, 1.9, 14)
	for k in range(line.size() - 1):
		var p := line[k] as Vector2 + Vector2(span * 0.5, 0)
		var q := line[k + 1] as Vector2 + Vector2(span * 0.5, 0)
		var m := (p + q) * 0.5
		var turn := Transform3D(Basis(Vector3.BACK, (q - p).angle()), Vector3(m.x, m.y, 0))
		var size := Vector3(p.distance_to(q) + 0.04, 0.5, 0.85)
		box(turn, Vector3(0, 0.22, 0), size, vary(DRESSED, 0.14))
		if rng.randf() < 0.8:
			var up := Vector3(size.x, rng.randf_range(0.25, 0.7), 0.7)
			box(turn, Vector3(0, 0.45 + up.y * 0.5, 0), up, ABBEY)


func _rib_stub(spring: float) -> void:
	var line := arch_line(2.1, spring, 1.9, 14)
	for k in range(4):
		var p := line[k] as Vector2 + Vector2(2.6, 0)
		var q := line[k + 1] as Vector2 + Vector2(2.6, 0)
		KIT.beam(st, Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), 0.52, vary(DRESSED, 0.14))


# --- gates and the tower ------------------------------------------------------------------


## The gate the town barred, seen from the side it was barred against.
func alms_gate(holder: Node, id: String, pos: Array) -> void:
	super(holder, id, pos)
	# Its light in Kilfarrow is what leaks out of here: no lamp on this side.
	d.sources.pop_back()


## The low north gate in the precinct wall, its leaf torn off and lying in the road.
func postern(holder: Node, id: String, pos: Array) -> void:
	begin(pos[0], pos[1])
	var half := Vector2(2.9, 1.1)
	var top := 4.9
	var arch := arch_line(1.55, 1.9, 1.35)
	arch_face(frame(Vector3(0, 0, half.y), Vector3.BACK), [5.8, FOOT, top], arch, OLD)
	arch_face(frame(Vector3(0, 0, -half.y), Vector3.FORWARD), [5.8, FOOT, top], arch, OLD)
	arch_tunnel(arch, half.y * 2.0, ABBEY)
	for s in [-1.0, 1.0]:
		face(frame(Vector3(s * half.x, 0, 0), Vector3(s, 0, 0)), 2.2, FOOT, top, OLD)
		stump(minf(s * 1.55, s * half.x), maxf(s * 1.55, s * half.x), -half.y, half.y)
	battlements(Transform3D(Basis(), Vector3(0, 0, half.y - 0.2)), 5.8, top)
	for k in range(7):
		var plank := Transform3D(Basis(Vector3.UP, 0.5), on_ground(-0.3, 3.4, 0.1))
		box(plank, Vector3(-0.75 + k * 0.25, 0, 0), Vector3(0.23, 0.09, 2.7), vary(OAK, 0.3))
	var w := half.x - 1.55
	var size := Vector3(w, 6, 2.2)
	var centre := Vector3(1.55 + w * 0.5, 2, 0)
	var node := finish(
		holder, "LM_" + id, slab(size), Transform3D(Basis(), centre * Vector3(-1, 1, 1))
	)
	block(node, "ShapeEast", centre, size)


## The third beacon: a battered drum with its door a man's height and more above the
## ground, dead these forty years. dress_abbey.gd coils the thorn round it.
func round_tower(holder: Node, t: Dictionary) -> void:
	begin(t["pos"][0], t["pos"][1])
	opens = false
	var r: float = t["r"]
	var tall: float = t["height"]
	var sides := 36
	var rows := 12
	var radius := func(y: float) -> float: return r * (1.0 - 0.013 * y)
	var jag := []
	for k in range(sides):
		jag.append(tall * (0.9 + 0.1 * sin(k * 0.52 + 1.0)) + rng.randf_range(-0.4, 0.4))
	for j in range(rows):
		var y0 := lerpf(FOOT, tall, float(j) / rows)
		var y1 := lerpf(FOOT, tall, float(j + 1) / rows)
		for k in range(sides):
			var p := []
			for q in [[k, y0], [k + 1, y0], [k + 1, y1], [k, y1]]:
				var ang: float = TAU * q[0] / sides
				var y := minf(q[1], jag[int(q[0]) % sides])
				p.append(Vector3(cos(ang), 0, sin(ang)) * radius.call(y) + Vector3(0, y, 0))
			var out := Vector3(cos(TAU * (k + 0.5) / sides), 0, sin(TAU * (k + 0.5) / sides))
			KIT.quad(st, p[0], p[1], p[2], p[3], OLD, out)
	# An offset plinth of great stones, half buried in what has grown over them.
	KIT.prism(st, Transform3D(), Vector3(0, -1.0, 0), r + 0.45, r + 0.4, 1.35, 24, DRESSED, DRESSED)
	KIT.prism(st, Transform3D(), Vector3(0, 0.3, 0), r + 0.25, r + 0.22, 0.35, 24, DRESSED, DRESSED)
	var door := frame(Vector3(0.35, 0, 0.94) * r * 0.985, Vector3(0.35, 0, 0.94).normalized())
	opening(door * Transform3D(Basis(), Vector3(0, 0, 0.32)), [-0.42, 0.42, 3.0, 5.0], OLD, "loop")
	for y in [7.6, 11.0]:
		var out := Vector3(0.9, 0, 0.43).normalized()
		var at := frame(out * radius.call(y) * 0.99, out)
		opening(at * Transform3D(Basis(), Vector3(0, 0, 0.3)), [-0.2, 0.2, y, y + 1.1], OLD, "loop")
	finish(
		holder,
		"LM_round_tower",
		b.call("_cyl", r + 0.5, 8.0),
		Transform3D(Basis(), Vector3(0, 3.5, 0))
	)

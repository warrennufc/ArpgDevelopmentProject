extends RefCounted
## Tents of the pilgrims' camp in the Act 4 town (World & Levels tool, not shipped;
## called by hospice_camp.gd). Old sailcloth that hangs: the ridge sags between its
## poles, the walls belly inward, the hem is drawn out at each peg and lifts between
## them, and the breadths of cloth are sewn side by side in slightly different tones.
##
## References: ridge tents and round pavilions in 15th and 16th-century camp drawings
## (seams running from ridge to hem, scalloped hems, guy ropes to wooden pegs), and the
## tents in docs/art/inspiration/2026-12-25-act4-hospice-last-lantern. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const TIMBER := Color(0.16, 0.11, 0.075, 0.0)
const ROPE := Color(0.4, 0.33, 0.2, 0.0)
const STRAW := Color(0.36, 0.28, 0.14, 0.0)
const PEGS := 3


## A ridge tent, its open end toward local +Z.
static func ridge(
	st: SurfaceTool, xf: Transform3D, col: Color, patch: Color, rng: RandomNumberGenerator
) -> void:
	var h := rng.randf_range(1.85, 2.05)
	var w := rng.randf_range(1.25, 1.4)
	var l := 1.7
	var phase := rng.randf() * TAU
	var tones: Array[float] = []
	for k in range(6):
		tones.append(rng.randf_range(0.86, 1.14))
	for s: float in [-1.0, 1.0]:
		var wall := func(u: float, v: float) -> Vector3:
			var peg := absf(sin(PI * PEGS * u))
			var low := pow(1.0 - v, 3.0)
			var x := lerpf(w, 0.0, v) - 0.12 * sin(PI * v) - 0.13 * peg * low
			var y := h * v + 0.12 * peg * low - 0.11 * sin(PI * u) * v
			# Creases run up from the pegs and fade before the ridge.
			x += 0.022 * sin(TAU * PEGS * 2.0 * u + phase) * (1.0 - v) * v * 3.0
			return xf * Vector3(s * x, y, lerpf(-l, l, u))
		var tone := func(u: float, v: float) -> Color: return _breadth(col, tones, u * 6.0, v)
		_sheet(st, wall, tone, 18, 6, xf.basis * Vector3(s, 0.7, 0.0))
		# A patch, sewn on where it once tore.
		var u0 := rng.randf_range(0.12, 0.55)
		var v0 := rng.randf_range(0.2, 0.4)
		var lift := (xf.basis * Vector3(s, 0.7, 0.0)).normalized() * 0.018
		var sewn := func(u: float, v: float) -> Vector3:
			return wall.call(u0 + u * 0.2 + v * 0.02, v0 + v * 0.26 - u * 0.03) + lift
		var cloth := func(u: float, v: float) -> Color:
			var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			return patch * (0.62 if edge < 0.01 else 1.0)
		_sheet(st, sewn, cloth, 4, 2, xf.basis * Vector3(s, 0.7, 0.0))
		for k in range(PEGS + 1):
			var foot: Vector3 = wall.call(float(k) / PEGS, 0.0)
			_peg(st, foot, foot + xf.basis * Vector3(s * 0.34, -0.03, 0.0))
		# The front flap, drawn aside and tied back.
		var flap := func(u: float, v: float) -> Vector3:
			var gather := sin(u * PI * 3.0) * 0.045 * (1.0 - v * 0.6)
			var width := lerpf(0.62, 0.05, v) * lerpf(0.45, 1.0, absf(v * 2.0 - 0.9))
			var x := lerpf(w, 0.0, v) - 0.12 * sin(PI * v) - u * width
			return xf * Vector3(s * x, h * v * 0.99, l + 0.03 + gather + 0.22 * u * (1.0 - v))
		var side := func(u: float, _v: float) -> Color: return col * (0.92 - 0.2 * absf(u - 0.5))
		_sheet(st, flap, side, 7, 5, xf.basis * Vector3(0, 0.2, 1))
	var back := func(u: float, v: float) -> Vector3:
		var half := lerpf(w, 0.0, v) - 0.12 * sin(PI * v)
		var belly := 0.1 * sin(PI * v) * sin(PI * u)
		return xf * Vector3((u * 2.0 - 1.0) * half, h * v, -l + belly)
	var dim := func(u: float, v: float) -> Color: return _breadth(col * 0.85, tones, u * 3.0, v)
	_sheet(st, back, dim, 8, 5, xf.basis * Vector3(0, 0, -1))
	# Poles through the ridge, and the long guys fore and aft.
	KIT.beam(st, xf * Vector3(0, h - 0.02, -l), xf * Vector3(0, h - 0.02, l), 0.05, TIMBER)
	for e: float in [-l, l]:
		KIT.beam(st, xf * Vector3(0, 0, e), xf * Vector3(0, h + 0.2, e), 0.075, TIMBER)
		_peg(st, xf * Vector3(0, h, e), xf * Vector3(0.25, 0, e + signf(e) * 1.45))
	KIT.box(st, xf, Vector3(0, 0.06, -0.2), Vector3(1.5, 0.1, 2.5), STRAW * 0.8)
	KIT.box(st, xf, Vector3(0.3, 0.15, -0.2), Vector3(0.7, 0.1, 1.6), patch)


## A round pavilion on one pole, its door toward local +Z.
static func pavilion(
	st: SurfaceTool, xf: Transform3D, col: Color, patch: Color, rng: RandomNumberGenerator
) -> void:
	var r := 1.42
	var eaves := 0.95
	var h := 2.55
	var tones: Array[float] = []
	for k in range(12):
		tones.append(rng.randf_range(0.88, 1.1) * (1.0 if k % 2 else 0.86))
	var door := 0.3  # half angle left open
	var at := func(u: float, v: float) -> Vector3:
		var a := lerpf(door, TAU - door, u)
		var rope := absf(sin(PI * 6.0 * u))
		var rad := r
		var y := v * 2.0 * eaves
		if v > 0.5:
			var t := (v - 0.5) * 2.0
			rad = lerpf(r + 0.12, 0.05, t) - 0.13 * sin(PI * t) - 0.06 * rope * (1.0 - t)
			y = lerpf(eaves, h, t) - 0.05 * rope * (1.0 - t)
		else:
			rad += 0.05 * sin(PI * 24.0 * u) * (1.0 - v)
		return xf * Vector3(sin(a) * rad, y, cos(a) * rad)
	var tone := func(u: float, v: float) -> Color:
		return _breadth(col, tones, u * 12.0, v) * (0.9 if v < 0.5 else 1.0)
	for part: Vector2 in [Vector2(0.0, 0.499), Vector2(0.501, 1.0)]:
		var half := func(u: float, v: float) -> Vector3: return at.call(u, lerpf(part.x, part.y, v))
		var hue := func(u: float, v: float) -> Color: return tone.call(u, lerpf(part.x, part.y, v))
		_sheet(st, half, hue, 36, 3, Vector3.ZERO, xf.origin)
	# A cut valance hangs over the wall all round.
	var hem := func(u: float, v: float) -> Vector3:
		var a := lerpf(door, TAU - door, u)
		var drop := (1.0 - v) * (0.13 + 0.07 * absf(sin(PI * 18.0 * u)))
		var top: Vector3 = at.call(u, 0.501)
		return top + xf.basis * Vector3(sin(a) * 0.02, -drop, cos(a) * 0.02)
	var trim := func(_u: float, _v: float) -> Color: return patch
	_sheet(st, hem, trim, 54, 1, Vector3.ZERO, xf.origin)
	KIT.beam(st, xf * Vector3(0, 0, 0), xf * Vector3(0, h + 0.3, 0), 0.09, TIMBER)
	for k in range(6):
		var u := (k + 0.5) / 6.0
		var a := lerpf(door, TAU - door, u)
		var out := xf.basis * Vector3(sin(a), 0, cos(a))
		var foot := xf.origin + out * (r + 0.95)
		_peg(st, at.call(u, 0.501), foot)
	KIT.box(st, xf, Vector3(0, 0.05, 0), Vector3(1.7, 0.08, 1.7), STRAW * 0.8)
	KIT.box(st, xf, Vector3(-0.4, 0.14, -0.1), Vector3(0.7, 0.1, 1.5), patch)


## Cloth `u` breadths along: each sewn breadth has its own tone, with a dark seam.
static func _breadth(col: Color, tones: Array[float], u: float, v: float) -> Color:
	var k := clampi(int(u), 0, tones.size() - 1)
	var near := absf(u - roundf(u))
	var seam := 0.72 if near < 0.03 and u > 0.1 and u < tones.size() - 0.1 else 1.0
	# Mud and damp have crept up from the hem.
	return col * tones[k] * seam * lerpf(0.68, 1.0, smoothstep(0.0, 0.3, v))


static func _peg(st: SurfaceTool, from: Vector3, foot: Vector3) -> void:
	KIT.beam(st, from, foot, 0.02, ROPE)
	KIT.beam(st, foot + Vector3(0, -0.05, 0), foot + Vector3(0, 0.12, 0), 0.05, TIMBER)


## A smooth sheet over at(u, v), seen from both sides. `out` says which side is the
## front; when it is zero, the front looks away from the upright line through `core`.
static func _sheet(
	st: SurfaceTool,
	at: Callable,
	tone: Callable,
	nu: int,
	nv: int,
	out: Vector3,
	core := Vector3.ZERO
) -> void:
	var pts := []
	var normals := []
	var tints := []
	for i in range(nu + 1):
		for j in range(nv + 1):
			var u := float(i) / nu
			var v := float(j) / nv
			var p: Vector3 = at.call(u, v)
			var du: Vector3 = at.call(minf(u + 0.02, 1.0), v) - at.call(maxf(u - 0.02, 0.0), v)
			var dv: Vector3 = at.call(u, minf(v + 0.02, 1.0)) - at.call(u, maxf(v - 0.02, 0.0))
			var away := out if out != Vector3.ZERO else (p - core) * Vector3(1, 0, 1)
			var n := du.cross(dv)
			n = away.normalized() if n.length_squared() < 1e-14 else n.normalized()
			pts.append(p)
			normals.append(n if n.dot(away) >= 0.0 else -n)
			# The colour belongs to the cloth between two rows of stitches.
			tints.append(tone.call(clampf(u, 0.001, 0.999), v))
	for i in range(nu):
		for j in range(nv):
			var a := i * (nv + 1) + j
			for t: Array in [[a, a + nv + 2, a + nv + 1], [a, a + 1, a + nv + 2]]:
				var face: Vector3 = (pts[t[1]] - pts[t[0]]).cross(pts[t[2]] - pts[t[0]])
				if face.length_squared() < 1e-12:
					continue
				var front := t if face.dot(normals[t[0]]) < 0.0 else [t[0], t[2], t[1]]
				for k: int in front:
					st.set_normal(normals[k])
					st.set_color(tints[k])
					st.add_vertex(pts[k])
				for k: int in [front[0], front[2], front[1]]:
					st.set_normal(-normals[k])
					st.set_color(tints[k] * 0.5)
					st.add_vertex(pts[k] - normals[k] * 0.012)

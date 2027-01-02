extends "res://tools/world/levels/abbey_graves.gd"
## Parts the stew ponds share (World & Levels tool, not shipped): old thatch with holes
## worn in it, stone-coped gables, and pieces set in the water instead of on the
## ground. Used by abbey_ponds_cells.gd and abbey_ponds_edge.gd. Original work.

const POND_THATCH := Color(0.33, 0.275, 0.19, 0.14)
const POND_MOSS := Color(0.2, 0.215, 0.115, 0.14)
const SILVERED := Color(0.31, 0.275, 0.235, 0.0)

## Where the water stands.
var level := 0.1


## Starts a piece whose zero height is `sink` metres under the water.
func float_at(x: float, y: float, yaw: float, sink := 0.0, tilt := Basis()) -> void:
	begin(x, y, null, yaw)
	opens = false
	xf = Transform3D(xf.basis * tilt, b.w3(x, y, level - sink))


func close(holder: Node, id: String, shadow := true) -> Node3D:
	var n := finish(holder, "Ponds_" + id)
	if not shadow:
		var mi := n.get_node("Mesh") as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## One slope of thatch over a ridge along x. o: half (along the ridge), deep (ridge to
## wall), low and high (the wall's head, the ridge), side (1 looks along +z), holes
## ([share along, share down, size] each), under (its lining shows).
func old_thatch(o: Dictionary) -> void:
	var half: float = o["half"]
	var deep: float = float(o["deep"]) + 0.34
	var side: float = o["side"]
	var drop: float = (o["high"] - o["low"]) * deep / float(o["deep"])
	var nx := int(half * 7.0)
	const NZ := 9
	var off := rng.randf() * 90.0
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / nx
		var v := float(j) / NZ
		var x := lerpf(-half, half, u)
		if j == NZ:
			v += b.noise.get_noise_2d(i * 37.0 + off, 3.0) * 0.07
		var belly: float = b.noise2.get_noise_2d(x * 6.0 + off, v * 11.0) * 0.1
		belly += 0.07 * sin(PI * v) - 0.13 * sin(PI * u) * (1.0 - v)
		# Laid in courses: each one's foot stands out over the next.
		belly += 0.045 * fposmod(v * 4.0, 1.0)
		return Vector3(x, float(o["high"]) + 0.2 - drop * v + belly, side * deep * v)
	# Colour runs on from corner to corner: moss in soft patches, each course dark at its head.
	var shade := func(i: int, j: int, foot: float) -> Color:
		var green: float = b.noise.get_noise_2d(i * 7.0 + off, j * 9.0) * 1.9 + 0.3
		var tone := POND_THATCH.lerp(POND_MOSS, clampf(green, 0.0, 0.9))
		var worn: float = b.noise2.get_noise_2d(i * 17.0, j * 5.0 + off) * 0.28
		return dim(tone, 0.94 + worn + foot)
	var stays := func(i: int, j: int) -> bool:
		if i < 0 or j < 0 or i >= nx or j >= NZ:
			return false
		var ragged: float = b.noise.get_noise_2d(i * 23.0 + off, j * 31.0) * 0.3
		for h: Array in o["holes"]:
			var away := Vector2((i + 0.5) / nx - h[0], ((j + 0.5) / NZ - h[1]) * 0.6).length()
			if away < float(h[2]) + ragged * float(h[2]):
				return false
		return true
	for i in range(nx):
		for j in range(NZ):
			if not stays.call(i, j):
				continue
			var p := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			var tone: Color = shade.call(i, j, 0.0)
			var head := -0.14 if j % 2 == 0 else -0.02
			var foot := -0.02 if j % 2 == 0 else 0.13
			var cols := [
				shade.call(i, j, head),
				shade.call(i + 1, j, head),
				shade.call(i + 1, j + 1, foot),
				shade.call(i, j + 1, foot)
			]
			blended_quad(p, cols, Vector3(0, 1, side))
			var thick := Vector3(0, -0.26, 0)
			if o.get("under", false):
				var lining := dim(tone, 0.4)
				var q := p.map(func(v: Vector3) -> Vector3: return v + thick)
				KIT.quad(st, q[0], q[1], q[2], q[3], lining, Vector3(0, -1, -side))
			for e in [[0, -1, 0, 1], [1, 0, 1, 2], [0, 1, 2, 3], [-1, 0, 3, 0]]:
				if stays.call(i + e[0], j + e[1]):
					continue
				var a: Vector3 = p[e[2]]
				var c: Vector3 = p[e[3]]
				var out := Vector3(e[0], 0.1, side * float(e[1]))
				KIT.quad(st, a, c, c + thick, a + thick, dim(tone, 0.5), out)
				if rng.randf() < 0.6:  # straw hangs loose over the torn edge
					var from := a.lerp(c, rng.randf())
					var to := from + (out * 0.5 + Vector3.DOWN) * rng.randf_range(0.2, 0.45)
					KIT.beam(st, from, to, 0.04, vary(dim(STRAW, 0.7), 0.25))


## A quad with a colour of its own at each corner.
func blended_quad(p: Array, cols: Array, outward: Vector3) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	var order := [0, 2, 1, 0, 3, 2]
	if n.dot(outward) < 0.0:
		n = -n
		order = [0, 1, 2, 0, 2, 3]
	for k: int in order:
		st.set_normal(n)
		st.set_color(cols[k])
		st.add_vertex(p[k])


## The ridge: a roll of straw pegged down by a lattice of split hazel.
func ridge_roll(half: float, high: float, gone := []) -> void:
	var n := int(half * 3.0)
	for k in range(n):
		var u := (k + 0.5) / n
		if gone.any(func(q: Array) -> bool: return absf(u - q[0]) < q[1]):
			continue
		var x0 := lerpf(-half, half, float(k) / n)
		var x1 := lerpf(-half, half, float(k + 1) / n)
		var y0 := high + 0.24 - 0.13 * sin(PI * k / n)
		var y1 := high + 0.24 - 0.13 * sin(PI * (k + 1.0) / n)
		KIT.beam(st, Vector3(x0, y0, 0), Vector3(x1 + 0.03, y1, 0), 0.3, vary(POND_THATCH, 0.15))
		for s in [-1.0, 1.0]:
			var top := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 + 0.1, s * 0.05)
			KIT.beam(st, top, top + Vector3(x1 - x0, -0.55, s * 0.44), 0.035, SILVERED)
			KIT.beam(st, top, top + Vector3(x0 - x1, -0.55, s * 0.44), 0.035, SILVERED)


## Coping stones up both sides of a gable at `x`, standing proud of the thatch.
func coped_gable(x: float, deep: float, low: float, high: float) -> void:
	var long := Vector2(deep + 0.2, high - low + 0.2).length()
	var n := int(long / 0.5)
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, s * atan2(high - low, deep))
		for k in range(n):
			var u := (k + 0.5) / n
			var c := Vector3(x, lerpf(low, high, u) + 0.3, s * (deep + 0.2) * (1.0 - u))
			var size := Vector3(rng.randf_range(0.44, 0.52), 0.17, long / n - 0.025)
			c.y += rng.randf_range(-0.02, 0.03)
			box(Transform3D(turn, c), Vector3.ZERO, size, vary(dim(DRESSED, 0.66), 0.15))
		box(
			Transform3D(),
			Vector3(x, low + 0.1, s * deep),
			Vector3(0.56, 0.34, 0.42),
			dim(DRESSED, 0.66)
		)
	_sett(
		Transform3D(Basis(), Vector3(x, high + 0.46, 0)),
		Vector3(0.58, 0.34, 0.5),
		vary(dim(DRESSED, 0.74), 0.1)
	)


func plank(p: Vector3, q: Vector3, wide: float, thick: float, tone: Color) -> void:
	var along := (q - p).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var t := Transform3D(Basis(along, side.cross(along), side), (p + q) * 0.5)
	box(t, Vector3.ZERO, Vector3(p.distance_to(q), thick, wide), tone)


## A long bottle of peeled willow with a funnel mouth, as eels are taken in. Mouth at +y.
func eel_basket(t: Transform3D, long: float) -> void:
	var line := [[-0.5, 0.05], [-0.38, 0.13], [0.05, 0.2], [0.34, 0.15], [0.5, 0.23]]
	for i in range(line.size() - 1):
		for k in range(8):
			var a := TAU * k / 8.0
			var out := Vector3(cos(a), 0, sin(a))
			var p: Vector3 = out * line[i][1] + Vector3(0, line[i][0] * long, 0)
			var q: Vector3 = out * line[i + 1][1] + Vector3(0, line[i + 1][0] * long, 0)
			KIT.beam(st, t * p, t * q, 0.035, vary(dim(REED, 1.35), 0.2))
	for h: Array in [[-0.4, 0.12], [-0.15, 0.17], [0.08, 0.2], [0.32, 0.155], [0.49, 0.23]]:
		var ring := Vector3(0, h[0] * long, 0)
		KIT.prism(st, t, ring, h[1], h[1], 0.05, 8, dim(REED, 1.1), DARK)

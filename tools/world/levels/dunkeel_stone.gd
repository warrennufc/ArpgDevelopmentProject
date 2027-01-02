extends "res://tools/world/levels/dunkeel_buildings.gd"
## Laid stone and lying snow for Dunkeel's gate and parapet (World & Levels tool, not
## shipped): walls whose every stone is a cut solid with worn edges (drystone.gd lays them,
## split_stone.gd cuts them), chamfered timber with iron straps, and snow in soft pillows
## and drifts. Only what the fixed camera can see is drawn. Original work.

const DRY := preload("res://tools/world/levels/drystone.gd")
const SPLIT := preload("res://tools/world/levels/split_stone.gd")

## What shows in the joints behind the laid stones.
const MORTAR := Color(0.085, 0.08, 0.088, 0.1)
## Hewn stone, without the drawn pattern and the shader's own snow.
const HEWN := Color(0.305, 0.287, 0.292, 0.1)
## Ice against dark stone and timber, where the night would swallow it.
const PALE_ICE := Color(0.66, 0.78, 0.88, 0.15)
## The way to the camera in the world.
const TO_CAMERA := Vector3(0.579, 0.574, 0.579)


func _eye() -> Vector3:
	return xf.basis.inverse() * TO_CAMERA


## One stone's own colour: grey granite, with a pinkish, a bluish or a pale one among them.
func _granite(base := HEWN) -> Color:
	var tone := base * rng.randf_range(0.74, 1.16)
	var pick := rng.randf()
	if pick < 0.16:
		tone *= Color(1.16, 0.97, 0.88)
	elif pick < 0.34:
		tone *= Color(0.76, 0.84, 0.98)
	elif pick < 0.42:
		tone *= 1.3
	tone.a = base.a
	return tone


## Draws a cut solid: lighter on what looks up, lightest on its worn upper edges, dark
## underneath. `whole` is how many of its planes are faces; the rest are worn edges.
func _hew(at: Transform3D, planes: Array[Plane], whole: int, tone: Color) -> void:
	var eye := _eye()
	var sides := SPLIT.faces(planes)
	for i in range(sides.size()):
		var ring: PackedVector3Array = sides[i]
		var out := (at.basis * planes[i].normal).normalized()
		if ring.is_empty() or out.dot(eye) < -0.02:
			continue
		var k := lerpf(0.5, 1.0, smoothstep(-0.6, 0.0, out.y)) + 0.12 * maxf(out.y, 0.0)
		if i >= whole and out.y > 0.1:
			k *= 1.1
		var col := Color(tone.r * k, tone.g * k, tone.b * k, tone.a)
		for j in range(1, ring.size() - 1):
			KIT.tri(st, at * ring[0], at * ring[j], at * ring[j + 1], col, out)


## A squared stone of half sizes `half`, its corners knocked and every edge worn.
func _block(at: Transform3D, half: Vector3, tone: Color, worn := 0.06, bite := 0.3) -> void:
	var planes := SPLIT.block(half, rng, 0.05, 2, bite)
	_hew(at, SPLIT.weathered(planes, worn, rng), planes.size(), tone)


## Where a stone stands on a drum: its face looks out from the middle at angle `ang`
## (0 to the right, a quarter turn to the camera).
func _on_drum(x: float, ang: float, r: float, y: float) -> Transform3D:
	var out := Vector3(cos(ang), 0, sin(ang))
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(x, y, 0) + out * r)


## Squared rubble as a mason beds it: great stones, each in the lowest gap left by the
## ones before, levelled to its neighbour where it comes near; so the courses run a little
## way and break. Returns stones as drystone.gd does. `size` is the mean stone.
func _bed(length: float, top_at: Callable, size: Vector2, holes := []) -> Array:
	var n := maxi(roundi(length / 0.06), 4)
	var cell := length / n
	var line := PackedFloat32Array()
	line.resize(n)
	var out := []
	while true:
		var low := -1
		for i in range(n):
			for h: Array in holes:
				if (i + 0.5) * cell > h[0] and (i + 0.5) * cell < h[1]:
					if line[i] > h[2] - 0.08 and line[i] < h[3]:
						line[i] = h[3]
			if line[i] < float(top_at.call((i + 0.5) * cell)) - 0.09:
				if low < 0 or line[i] < line[low] - 0.001:
					low = i
		if low < 0:
			return out
		var foot := line[low]
		var from := low
		var to := low
		while from > 0 and absf(line[from - 1] - foot) < 0.06:
			from -= 1
		while to < n - 1 and absf(line[to + 1] - foot) < 0.06:
			to += 1
		var wide := (to - from + 1) * cell
		var brim := INF
		if from > 0:
			brim = line[from - 1]
		if to < n - 1:
			brim = minf(brim, line[to + 1])
		var long := size.x * rng.randf_range(0.55, 1.3) * (1.5 if rng.randf() < 0.16 else 1.0)
		var tall := size.y * rng.randf_range(0.65, 1.3)
		if wide - long < size.x * 0.45:
			long = wide
		tall = minf(tall, maxf(long * 0.95, size.y * 0.5))
		if absf(brim - foot - tall) < size.y * 0.35:
			tall = brim - foot
		var most := 0.0
		var cells := clampi(roundi(long / cell), 1, to - from + 1)
		if rng.randf() < 0.5:
			to = from + cells - 1
		else:
			from = to - cells + 1
		for i in range(from, to + 1):
			most = maxf(most, float(top_at.call((i + 0.5) * cell)) - foot)
			for h: Array in holes:
				var x := (i + 0.5) * cell
				if x > h[0] and x < h[1] and foot < h[2]:
					tall = minf(tall, h[2] - foot)
		if tall > most - size.y * 0.3:
			tall = minf(maxf(most, 0.1), tall + size.y * 0.3)
		var tip := rng.randf_range(-0.02, 0.02)
		out.append([from * cell, (to + 1) * cell, foot, foot, foot + tall - tip, foot + tall + tip])
		for i in range(from, to + 1):
			line[i] = foot + tall
	return out


## Lays the face of a round wall from angle `a0` to `a1`. `o`:
##   x       the drum's middle
##   r       its face's radius at a height (height -> metres)
##   foot    where the stones begin
##   top     how high they stand at an angle (angle -> height)
##   size    the mean stone, long and high
##   inside  true for the hollow side, which looks to the middle
##   holes   places left open, [angle from, angle to, foot, top]
##   tone    a stone's colour (height -> Color)
func _lay_round(a0: float, a1: float, o: Dictionary) -> void:
	var r0: float = o["r"].call(o["foot"])
	var foot: float = o["foot"]
	var inside: bool = o.get("inside", false)
	var holes := []
	for h: Array in o.get("holes", []):
		holes.append([(h[0] - a0) * r0, (h[1] - a0) * r0, h[2] - foot, h[3] - foot])
	var top := func(u: float) -> float: return float(o["top"].call(a0 + u / r0)) - foot
	for big: Array in _bed((a1 - a0) * r0, top, o["size"], holes):
		var mid := DRY.heart(big)
		var y := foot + mid.y
		var r: float = o["r"].call(y)
		var ang := a0 + mid.x / r0
		if y < ground(float(o["x"]) + cos(ang) * r, sin(ang) * r) - 0.45:
			continue  # in the ground
		var half: float = (big[1] - big[0]) * 0.5 * r / r0
		big[0] = mid.x - half
		big[1] = mid.x + half
		var size: float = half * (big[4] - big[2])
		# Great stones stand proud and break the outline; small ones sit back.
		var proud := rng.randf_range(-0.045, 0.03)
		if size > 0.13 and rng.randf() < 0.3:
			proud = rng.randf_range(0.08, 0.16) if y > 1.1 else 0.05  # people pass the foot
		var deep := 0.42
		var at := _on_drum(o["x"], ang, r + proud - deep * 0.5, y)
		if inside:
			at = _on_drum(o["x"], ang, r - proud + deep * 0.5, y)
			at.basis = at.basis.rotated(Vector3.UP, PI)
		var planes := DRY.planes(big, deep, rng, 0.45)
		var whole := planes.size()
		if size > 0.02:
			planes = SPLIT.weathered(planes, 0.07, rng)
		_hew(at, planes, whole, o["tone"].call(y))


# --- snow ---------------------------------------------------------------------


## A soft skin over a grid of points; `closed` joins each row's end to its start.
func _soft(rows: Array, closed: bool) -> void:
	var eye := _eye()
	var wide: int = rows[0].size()
	var normals := []
	var sum := 0.0
	for i in range(rows.size()):
		var line := PackedVector3Array()
		for j in range(wide):
			var left := posmod(j - 1, wide) if closed else maxi(j - 1, 0)
			var right := posmod(j + 1, wide) if closed else mini(j + 1, wide - 1)
			var along: Vector3 = rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
			var n := along.cross(rows[i][right] - rows[i][left])
			sum += n.y
			line.append(n)
		normals.append(line)
	var point := func(i: int, j: int) -> Array:
		var n: Vector3 = normals[i][j % wide] * signf(sum)
		return [rows[i][j % wide], Vector3.UP if n.length_squared() < 1e-12 else n.normalized()]
	for i in range(rows.size() - 1):
		for j in range(wide if closed else wide - 1):
			var q: Array = [
				point.call(i, j),
				point.call(i, j + 1),
				point.call(i + 1, j + 1),
				point.call(i + 1, j)
			]
			_snow_tri(q[0], q[1], q[2], eye)
			_snow_tri(q[0], q[2], q[3], eye)


func _snow_tri(a: Array, c: Array, e: Array, eye: Vector3) -> void:
	var flat: Vector3 = (c[0] - a[0]).cross(e[0] - a[0])
	var mean: Vector3 = a[1] + c[1] + e[1]
	if flat.length_squared() < 1e-12 or mean.dot(eye) < -0.3:
		return
	for q: Array in [a, e, c] if flat.dot(mean) > 0.0 else [a, c, e]:
		# The rim of a drift lies in its own blue shade. Vertex colours are linear light.
		var k := lerpf(0.5, 1.0, smoothstep(0.0, 0.95, q[1].y))
		var tone := SNOW.srgb_to_linear() * k
		st.set_normal(q[1])
		st.set_color(Color(tone.r, tone.g, lerpf(tone.b, 0.75, 0.15), SNOW.a))
		st.add_vertex(q[0])


## A pillow of snow on a flat top of half sizes hx, hz, fat in the middle, its rim round
## and hanging a little over.
func _pillow(at: Transform3D, hx: float, hz: float, thick: float) -> void:
	var p0 := rng.randf() * TAU
	var p1 := rng.randf() * TAU
	var rows := []
	for q: Array in [[0.0, 1.0], [0.5, 0.93], [0.8, 0.66], [0.96, 0.3], [1.0, -0.05], [0.95, -0.4]]:
		var row := PackedVector3Array()
		for k in range(14):
			var a := TAU * k / 14.0
			var w: float = q[0] * (1.0 + 0.1 * sin(a * 2.0 + p0) + 0.07 * sin(a * 3.0 + p1))
			var x := signf(cos(a)) * pow(absf(cos(a)), 0.65) * hx * w
			var z := signf(sin(a)) * pow(absf(sin(a)), 0.65) * hz * w
			var tip := 1.0 + 0.25 * sin(a + p0) * float(q[0])
			row.append(at * Vector3(x, thick * float(q[1]) * tip, z))
		rows.append(row)
	_soft(rows, true)


## A drift lying along `line`, `half` metres to each side of it, along `side` at each point.
## It swells and thins as it goes and is round at both ends.
func _drift(line: PackedVector3Array, side: PackedVector3Array, half: float, thick: float) -> void:
	var p0 := rng.randf() * TAU
	var p1 := rng.randf() * TAU
	var rows := []
	var last := line.size() - 1
	for i in range(last + 1):
		var t := absf(2.0 * i / last - 1.0)
		var end := sqrt(maxf(1.0 - pow(t, 5.0), 0.0))
		var at := i * 0.9
		var h := thick * end * (1.0 + 0.3 * sin(at * 0.8 + p0) + 0.15 * sin(at * 1.7 + p1))
		var row := PackedVector3Array()
		for q: Array in [
			[-0.95, -0.4],
			[-1.0, 0.1],
			[-0.86, 0.6],
			[-0.4, 0.97],
			[0.3, 1.0],
			[0.8, 0.7],
			[1.0, 0.15],
			[0.96, -0.45]
		]:
			var edge := 1.0 + 0.16 * sin(at * 1.3 + p1 + signf(q[0]) * 1.4)
			row.append(
				(
					line[i]
					+ side[i] * (half * float(q[0]) * edge * end)
					+ Vector3(0, h * float(q[1]), 0)
				)
			)
		rows.append(row)
	_soft(rows, false)


## Snow lying on a round floor: `h` (x, z from its middle -> height), out to radius `r`.
func _floor_snow(mid: Vector3, r: float, h: Callable) -> void:
	var rows := []
	for i in range(15):
		var row := PackedVector3Array()
		for k in range(40):
			var at := Vector2.from_angle(TAU * k / 40.0) * r * i / 14.0
			row.append(mid + Vector3(at.x, h.call(at.x, at.y), at.y))
		rows.append(row)
	_soft(rows, true)


# --- timber and iron ----------------------------------------------------------


## A squared balk from a to c, `w` thick, its four long edges taken off with an adze.
func _balk(a: Vector3, c: Vector3, w: float, col: Color) -> void:
	var eye := _eye()
	var way := (c - a).normalized()
	var up := Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK
	var s1 := way.cross(up).normalized()
	var s2 := s1.cross(way)
	var h := w * 0.5
	var cut := h * 0.62
	var ring: Array[Vector3] = []
	for q: Vector2 in [
		Vector2(h, -cut),
		Vector2(h, cut),
		Vector2(cut, h),
		Vector2(-cut, h),
		Vector2(-h, cut),
		Vector2(-h, -cut),
		Vector2(-cut, -h),
		Vector2(cut, -h)
	]:
		ring.append(s1 * q.x + s2 * q.y)
	for k in range(8):
		var o0 := ring[k]
		var o1 := ring[(k + 1) % 8]
		if (o0 + o1).dot(eye) < 0.0:
			continue
		# The adzed edges are paler than the weathered faces.
		var tone := col * (1.5 if k % 2 else 1.0)
		tone.a = col.a
		KIT.quad(st, a + o0, a + o1, c + o1, c + o0, tone, o0 + o1)
	for end: Array in [[a, -way], [c, way]]:
		if end[1].dot(eye) < 0.0:
			continue
		for k in range(1, 7):
			KIT.tri(
				st, end[0] + ring[0], end[0] + ring[k], end[0] + ring[k + 1], col * 1.25, end[1]
			)


## An iron strap round a balk (`way` along it) with a stud on the side to the camera.
func _strap(at: Vector3, way: Vector3, w: float, wide := 0.11) -> void:
	var col := IRON * 1.9
	_balk(at - way * wide * 0.5, at + way * wide * 0.5, w + 0.05, swept(col))
	box(at + Vector3(0, 0, w * 0.5 + 0.03), Vector3(0.06, 0.06, 0.04), swept(col * 1.6))


## Ropes of ice along an edge: a few long ones in clusters with short ones between.
func _ice_row(a: Vector3, c: Vector3, n: int, longest: float) -> void:
	for k in range(n):
		var t := clampf((k + rng.randf_range(0.1, 0.9)) / n, 0.02, 0.98)
		var tall := longest * lerpf(0.22, 1.0, pow(0.5 + 0.5 * sin(t * 9.0 + a.x), 2.0))
		tall *= rng.randf_range(0.7, 1.05)
		ice_rope(a.lerp(c, t), 0.045 + tall * 0.07, tall, PALE_ICE)

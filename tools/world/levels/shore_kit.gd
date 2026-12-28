extends RefCounted
## Sea-worn shapes for the coast (World & Levels tool, not shipped): boulders and
## cobbles with rounded, smoothly shaded faces, limp ribbons of weed and hide, and
## round bones and stalks. city_kit.gd's rock() is a broken block of masonry; on a
## beach or in old turf it reads as a black shard of card. Original work.

## The pattern in clachan.gdshader for stone worn round (vertex alpha).
const WORN := 0.035
## Crusts of lichen on the weather side of a stone, and the peat stain at its foot.
const LICHEN := Color(0.46, 0.45, 0.36, 0.0)
const FOOT := Color(0.1, 0.095, 0.075, 0.0)


## A stone `r` (half sizes) round `c`, worn by water or weather: an egg with a few flats
## and hollows, no two alike. `n` is how finely it is cut (2 for a cobble, 4 for a
## boulder). `crust` spots its upper side with lichen, 0 to 1.
static func stone(
	st: SurfaceTool,
	c: Vector3,
	r: Vector3,
	col: Color,
	rng: RandomNumberGenerator,
	n := 2,
	crust := 0.0
) -> void:
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	turn = turn * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
	var flats: Array[Plane] = []
	for k in range(6):
		var out := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		flats.append(Plane(out, rng.randf_range(0.62, 0.9)))
	var lumps: Array[Vector3] = []
	for k in range(3):
		lumps.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 1.7)
	var shade := rng.randf_range(0.82, 1.15)
	var skin := func(d: Vector3) -> Vector3: return c + turn * (_worn(d, flats, lumps) * r)
	for side: Array in [
		[Vector3.RIGHT, Vector3.UP],
		[Vector3.LEFT, Vector3.UP],
		[Vector3.UP, Vector3.BACK],
		[Vector3.DOWN, Vector3.BACK],
		[Vector3.BACK, Vector3.UP],
		[Vector3.FORWARD, Vector3.UP]
	]:
		var out: Vector3 = side[0]
		if out == Vector3.DOWN:
			continue  # it lies on that one
		var across := out.cross(side[1])
		var at := []
		for i in range(n + 1):
			var row := []
			for j in range(n + 1):
				var u := tan((float(i) / n - 0.5) * PI * 0.5)
				var v := tan((float(j) / n - 0.5) * PI * 0.5)
				var d: Vector3 = (out + across * u + (side[1] as Vector3) * v).normalized()
				var s1 := d.cross(Vector3.RIGHT if absf(d.x) < 0.7 else Vector3.UP).normalized()
				var s2 := d.cross(s1)
				var p: Vector3 = skin.call(d)
				var p1: Vector3 = skin.call((d + s1 * 0.08).normalized())
				var p2: Vector3 = skin.call((d + s2 * 0.08).normalized())
				var nrm := (p1 - p).cross(p2 - p).normalized()
				if nrm.dot(p - c) < 0.0:
					nrm = -nrm
				var tone := col * (shade * (0.94 + 0.12 * sin(d.dot(lumps[0]) * 5.0)))
				tone = tone.lerp(FOOT, 0.55 * smoothstep(0.1, -0.5, d.y))
				var spot := sin(d.dot(lumps[1]) * 3.7) * sin(d.dot(lumps[2]) * 4.3 + 1.0)
				tone = tone.lerp(
					LICHEN, crust * smoothstep(0.1, 0.45, spot) * smoothstep(0.0, 0.5, nrm.y)
				)
				tone.a = WORN
				row.append([p, nrm, tone])
			at.append(row)
		for i in range(n):
			for j in range(n):
				face(st, [at[i][j], at[i + 1][j], at[i + 1][j + 1], at[i][j + 1]])


## Where the skin of a unit stone lies in direction `d`.
static func _worn(d: Vector3, flats: Array[Plane], lumps: Array[Vector3]) -> Vector3:
	var p := d
	for k in range(lumps.size()):
		p *= 1.0 + 0.055 * sin(d.dot(lumps[k]) + k * 2.1)
	for f in flats:
		var past := f.distance_to(p)
		if past > 0.0:
			p -= f.normal * past * 0.85
	return p


## A smoothly shaded quad; each corner is [point, normal, colour].
static func face(st: SurfaceTool, q: Array) -> void:
	var flat: Vector3 = (q[1][0] - q[0][0]).cross(q[2][0] - q[0][0])
	# Godot's front faces wind clockwise as seen from the front.
	var ahead: Vector3 = q[0][1] + q[2][1]
	for k: int in [0, 2, 1, 0, 3, 2] if flat.dot(ahead) > 0.0 else [0, 1, 2, 0, 2, 3]:
		st.set_normal(q[k][1])
		st.set_color(q[k][2])
		st.add_vertex(q[k][0])


## A limp strap through `pts`, `wide` metres across at its middle, thin at both ends.
## `lay` is the way its flat side faces at each point (up, for weed on the sand).
static func strap(
	st: SurfaceTool, pts: Array, wide: float, lo: Color, hi: Color, lay: Array = []
) -> void:
	var rows := []
	for k in range(pts.size()):
		var t := float(k) / (pts.size() - 1)
		var fwd: Vector3 = pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
		var up: Vector3 = lay[k] if lay.size() > k else Vector3.UP
		var side := fwd.cross(up).normalized()
		var w := wide * (0.35 + 0.65 * sin(PI * clampf(t * 0.9 + 0.12, 0.0, 1.0)))
		var tone := lo.lerp(hi, t)
		# A strap cups a little, so its two edges catch the sky differently.
		rows.append(
			[
				[pts[k] - side * w * 0.5, (up - side * 0.28).normalized(), tone * 0.8],
				[pts[k] + up * w * 0.08, up, tone * 1.08],
				[pts[k] + side * w * 0.5, (up + side * 0.28).normalized(), tone * 0.88]
			]
		)
	for k in range(rows.size() - 1):
		for j in range(2):
			face(st, [rows[k][j], rows[k + 1][j], rows[k + 1][j + 1], rows[k][j + 1]])


## A round, tapering bar through `pts` (bone, stalk, rope), smoothly shaded.
static func tube(st: SurfaceTool, pts: Array, radii: Array, col: Color, sides := 6) -> void:
	var rings := []
	for k in range(pts.size()):
		var fwd: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var s1 := fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
		var s2 := s1.cross(fwd)
		var ring := []
		for j in range(sides + 1):
			var out := s1 * cos(TAU * j / sides) + s2 * sin(TAU * j / sides)
			var tone := col * (0.85 + 0.2 * out.y)
			tone.a = col.a
			ring.append([pts[k] + out * float(radii[k]), out, tone])
		rings.append(ring)
	for k in range(rings.size() - 1):
		for j in range(sides):
			face(st, [rings[k][j], rings[k][j + 1], rings[k + 1][j + 1], rings[k + 1][j]])
	for k: int in [0, rings.size() - 1]:
		var out: Vector3 = (pts[0] - pts[1] if k == 0 else pts[k] - pts[k - 1]).normalized()
		for j in range(1, sides - 1):
			var cap := []
			for q: int in [0, j, j + 1, j + 1]:
				cap.append([rings[k][q][0], out, col * 0.9])
			face(st, cap)

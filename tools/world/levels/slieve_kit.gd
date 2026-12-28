extends RefCounted
## Weathered stone, thatch and winter trees for Slieve Morne (World & Levels tool,
## not shipped), used by dress_slieve.gd.
##
## References: the Slieve Morne concept packs in docs/art/inspiration/, the ice-smoothed
## granite erratics and tors of the Mournes and Wicklow, and downy birch and Scots pine
## as they stand on Irish mountain bog. Original work.

const ROCK_SHADER := "res://assets/shaders/world/moor_rock.gdshader"
const BIRCH_SHADER := "res://assets/shaders/world/birch_bark.gdshader"
const NEEDLE_SHADER := "res://assets/shaders/world/pine_spray.gdshader"

var b: Object
var rng := RandomNumberGenerator.new()
var _spheres := {}


func _init(builder: Object) -> void:
	b = builder


func shader_mat(key: String, path: String) -> Material:
	if not b.mats.has(key):
		var m := ShaderMaterial.new()
		m.resource_name = key
		m.shader = load(path) as Shader
		b.mats[key] = m
	return b.mats[key]


func rock_mat() -> Material:
	return shader_mat("moor_rock", ROCK_SHADER)


# --- stone --------------------------------------------------------------------


func _sphere(level: int) -> Array:
	## A ball of even triangles: [points, indices], wound to face outward.
	if _spheres.has(level):
		return _spheres[level]
	var t := (1.0 + sqrt(5.0)) * 0.5
	var pts: Array[Vector3] = []
	for v in [
		Vector3(-1, t, 0),
		Vector3(1, t, 0),
		Vector3(-1, -t, 0),
		Vector3(1, -t, 0),
		Vector3(0, -1, t),
		Vector3(0, 1, t),
		Vector3(0, -1, -t),
		Vector3(0, 1, -t),
		Vector3(t, 0, -1),
		Vector3(t, 0, 1),
		Vector3(-t, 0, -1),
		Vector3(-t, 0, 1)
	]:
		pts.append((v as Vector3).normalized())
	var ids := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2]
	ids.append_array([10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9])
	ids.append_array([4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
	for step in range(level):
		var halves := {}
		var next := []
		for i in range(0, ids.size(), 3):
			var mids := []
			for k in range(3):
				var p: int = ids[i + k]
				var q: int = ids[i + (k + 1) % 3]
				var key := Vector2i(mini(p, q), maxi(p, q))
				if not halves.has(key):
					halves[key] = pts.size()
					pts.append(((pts[p] + pts[q]) * 0.5).normalized())
				mids.append(halves[key])
			next.append_array([ids[i], mids[0], mids[2], ids[i + 1], mids[1], mids[0]])
			next.append_array([ids[i + 2], mids[2], mids[1], mids[0], mids[1], mids[2]])
		ids = next
	for i in range(0, ids.size(), 3):
		var p0 := pts[ids[i]]
		if (pts[ids[i + 2]] - p0).cross(pts[ids[i + 1]] - p0).dot(p0) < 0.0:
			var keep: int = ids[i + 1]
			ids[i + 1] = ids[i + 2]
			ids[i + 2] = keep
	_spheres[level] = [pts, ids]
	return _spheres[level]


func stone(st: SurfaceTool, xf: Transform3D, r: Vector3, col: Color, o := {}) -> void:
	## One stone in `xf`, half sizes `r`. The ball is worn down by flat joints whose
	## edges are rounded off (`edge`: higher is sharper), then roughened. `block` starts
	## from the six faces of a box, for crags and walling. `snow` 0..1 is how much
	## snow it may carry (moor_rock.gdshader lays it).
	var made := _sphere(int(o.get("level", 2)))
	var edge: float = o.get("edge", 20.0)
	var rough: float = o.get("rough", 0.045)
	var planes := []
	if o.get("block", false):
		var turn := Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), 0.12)
		for d in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			for s in [-1.0, 1.0]:
				planes.append([turn * (d * s), rng.randf_range(0.5, 0.57)])
	for k in range(int(o.get("cuts", 5))):
		var n := Vector3(rng.randfn(), rng.randfn() * 0.8, rng.randfn()).normalized()
		# The first few bite deep, or a stone comes out a ball.
		var deep: bool = k < 4 and not o.get("block", false)
		planes.append([n, rng.randf_range(0.5, 0.66) if deep else rng.randf_range(0.64, 0.9)])
	var nz: FastNoiseLite = b.noise2
	var off := Vector3(rng.randf(), rng.randf(), rng.randf()) * 300.0
	var snow: float = o.get("snow", 0.0)
	var tone := rng.randf_range(0.9, 1.08)
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for v: Vector3 in made[0]:
		var sum := exp(-edge)
		for pl in planes:
			var d: float = v.dot(pl[0])
			if d > 0.05:
				sum += exp(-edge * float(pl[1]) / d)
		var k := -log(sum) / edge
		var q := v * 20.0 + off
		k *= 1.0 + rough * 2.0 * nz.get_noise_3dv(q) + rough * 0.6 * nz.get_noise_3dv(q * 2.7)
		pts.append(xf * (v * r * k))
		# Damp and dirty at the foot, bleached on top.
		var lift := smoothstep(-0.7, 0.5, (xf.basis * v).normalized().y)
		var c := col * (tone * lerpf(0.58, 1.05, lift))
		c.a = 1.0 - snow
		cols.append(c)
	var bed: float = o.get("bed", -INF)
	st.set_smooth_group(0)
	var ids: Array = made[1]
	for i in range(0, ids.size(), 3):
		if maxf(pts[ids[i]].y, maxf(pts[ids[i + 1]].y, pts[ids[i + 2]].y)) < bed:
			continue  # under the ground
		for k in range(3):
			st.set_color(cols[ids[i + k]])
			st.add_vertex(pts[ids[i + k]])


func boulder(st: SurfaceTool, tone: Color, dark: Color, snow: float, mates: int) -> void:
	## One ice-smoothed boulder about 1 m in radius, its split-off pieces beside it.
	stone(
		st,
		Transform3D(_tilt(0.2), Vector3(0, 0.3, 0)),
		Vector3(1.0, 0.78, 0.86),
		tone.lerp(dark, rng.randf() * 0.4),
		{"snow": snow, "level": 2, "cuts": 8, "bed": -0.12}
	)
	for k in range(mates):
		var a := rng.randf() * TAU
		var size := rng.randf_range(0.16, 0.42)
		stone(
			st,
			Transform3D(_tilt(0.5), Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.95, 1.25)),
			Vector3(1.0, 0.65, 0.8) * size,
			tone.lerp(dark, rng.randf() * 0.7),
			{"snow": snow * 0.7, "level": 1, "bed": -0.12}
		)


func crag(st: SurfaceTool, tone: Color, dark: Color, tiers: int) -> void:
	## A tor breaking out of the hillside: tiers of jointed blocks stepping back and up,
	## its face toward local +z, its back sunk in the slope.
	var y := -0.5
	for l in range(tiers):
		var tall := rng.randf_range(0.7, 1.15)
		var x := rng.randf_range(-2.3, -1.6) + l * 0.35
		var end := rng.randf_range(1.5, 2.4) - l * 0.35
		while x < end:
			var w := rng.randf_range(0.8, 1.7)
			var at := Vector3(x + w * 0.5, y + tall * 0.5, -l * 0.62 + rng.randf_range(-0.22, 0.22))
			stone(
				st,
				Transform3D(_tilt(0.1), at),
				Vector3(w * 1.0, tall * 1.04, 1.5),
				tone.lerp(dark, rng.randf() * 0.7),
				{"block": true, "cuts": 4, "edge": 60.0, "rough": 0.05, "snow": 0.7}
			)
			x += w * 0.94
		y += tall * 0.86


func heap(st: SurfaceTool, base: float, tall: float, tone: Color, dark: Color, o := {}) -> void:
	## A cairn: field stones of every size thrown and laid into a heap, the big ones
	## low, each lying its own way.
	var size: float = o.get("size", 0.3)
	var y := 0.0
	while y < tall:
		var t := y / tall
		var rad := base * (1.0 - t * 0.86)
		var s := size * lerpf(1.2, 0.75, t)
		var n := maxi(1, int(TAU * maxf(rad - s * 0.5, 0.05) / (s * 1.35)))
		var turn := rng.randf() * TAU
		for k in range(n):
			var a := turn + TAU * (k + rng.randf_range(-0.25, 0.25)) / n
			var g := s * rng.randf_range(0.65, 1.3)
			var d := maxf(rad - g * 0.7, 0.0) * rng.randf_range(0.85, 1.08)
			var lean := Basis(Vector3(-sin(a), 0, cos(a)), rng.randf_range(-0.1, 0.4))
			var at := Vector3(cos(a) * d, y + g * 0.32 + rng.randf_range(-0.04, 0.06), sin(a) * d)
			stone(
				st,
				Transform3D(lean * Basis(Vector3.UP, rng.randf() * TAU), at),
				Vector3(1.0, rng.randf_range(0.38, 0.6), rng.randf_range(0.6, 0.9)) * g,
				tone.lerp(dark, rng.randf() * 0.8),
				{"level": 1, "cuts": 6, "edge": 16.0, "snow": lerpf(0.3, 0.75, t)}
			)
		y += s * 0.62


func _tilt(most: float) -> Basis:
	var axis := Vector3(rng.randfn(), 0.0, rng.randfn()).normalized()
	return Basis(axis, rng.randf_range(-most, most)) * Basis(Vector3.UP, rng.randf() * TAU)


func walling(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, snow := 0.0) -> void:
	## One rough walling stone: a box with every corner knocked about.
	var h := size * 0.5
	var c := PackedVector3Array()
	for z in [-1.0, 1.0]:
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var v := Vector3(q.x * h.x, q.y * h.y, z * h.z)
			var knock := Vector3(rng.randf(), rng.randf(), rng.randf())
			c.append(xf * (v * (Vector3.ONE - knock * Vector3(0.22, 0.2, 0.24))))
	var tone := col
	tone.a = 1.0 - snow
	st.set_smooth_group(-1)
	for f in [
		[0, 1, 2, 3, 0.85],
		[5, 4, 7, 6, 0.9],
		[4, 0, 3, 7, 0.8],
		[1, 5, 6, 2, 0.95],
		[3, 2, 6, 7, 1.08],
		[4, 5, 1, 0, 0.6]
	]:
		var shade: float = f[4]
		st.set_color(Color(tone.r * shade, tone.g * shade, tone.b * shade, tone.a))
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(c[f[k]])


# --- peat ---------------------------------------------------------------------


func hag(length: float, half: float, seed_i: int, p: Dictionary) -> Dictionary:
	## An eroded peat hag: the last of the old bog surface, standing on black faces that
	## rain has cut back under a torn mat of turf. Bays and noses along its sides, runnels
	## down the faces, slumped turves at the foot. Returns `face` and `turf` tools and
	## `crown` spots for planting.
	rng.seed = seed_i
	var nz: FastNoiseLite = b.noise2
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turf := SurfaceTool.new()
	turf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(12, int(length / 0.17))
	var sides := []
	for side: float in [-1.0, 1.0]:
		var rings := []
		for i in range(n + 1):
			var t := float(i) / n
			var u := (t - 0.5) * length
			var body := sqrt(maxf(0.0, 1.0 - pow(absf(t - 0.5) * 2.0, 4.0)))
			var bay := nz.get_noise_2d(u * 13.0, seed_i + side * 40.0)
			var nose := nz.get_noise_2d(u * 34.0, seed_i + side * 90.0)
			var rill := nz.get_noise_2d(u * 110.0, seed_i + side * 140.0)
			var bow := nz.get_noise_2d(u * 4.0, seed_i + 50.0) * half * 0.4
			var h := (1.2 + 0.45 * nz.get_noise_2d(u * 9.0, seed_i + 11.0)) * body
			h = maxf(h, 0.05)
			var w := half * body * (0.95 + 0.32 * bay + 0.16 * nose)
			var lip := w + (0.1 + 0.16 * absf(nose)) * body
			var prof := []
			for q in [
				[w + 0.3 * body, -0.2],
				[w + (0.2 + 0.14 * rill) * body, h * 0.12],
				[w - (0.02 + 0.1 * rill) * body, h * 0.36],
				[w - (0.1 + 0.12 * rill) * body, h * 0.62],
				[w - 0.12 * body, h * 0.82],
				[lip, h * (0.86 - 0.1 * absf(rill))],
				[lip - 0.04 * body, h * 0.99],
				[w * 0.72, h * (1.09 + 0.1 * bay)],
				[w * 0.36, h * (1.12 + 0.08 * nose)],
				[0.0, h * 1.12]
			]:
				prof.append(Vector3(u, q[1], bow + side * float(q[0])))
			rings.append(prof)
			if body > 0.35:
				for k in range(1 + i % 2):
					var z := bow + side * lip * rng.randf_range(0.1, 0.92)
					crown_add(p["crown"], Vector3(u, h * 1.02, z))
				if i % 3 == 0:
					crown_add(p["crown"], Vector3(u, h * 0.86, bow + side * (lip + 0.03)))
		sides.append(rings)
		for i in range(n):
			for k in range(rings[i].size() - 1):
				var st := face if k < 5 else turf
				var quad := [
					rings[i][k],
					rings[i + 1][k],
					rings[i + 1][k + 1],
					rings[i][k],
					rings[i + 1][k + 1],
					rings[i][k + 1]
				]
				if side > 0.0:
					quad.reverse()
				for v: Vector3 in quad:
					if k < 5:
						var wash := nz.get_noise_2d(v.x * 60.0, v.y * 45.0 + side * 9.0)
						var band := nz.get_noise_2d(v.x * 6.0, v.y * 130.0)
						var c: Color = (p["peat"] as Color).lerp(
							p["peat_lit"], clampf(0.35 + wash + band * 0.8, 0.0, 1.0)
						)
						st.set_color(c.lerp(p["root"], smoothstep(0.78, 0.95, v.y) * 0.6))
					else:
						var ling := nz.get_noise_2d(v.x * 16.0, v.z * 16.0 + seed_i)
						var c: Color = (p["turf"] as Color).lerp(
							p["ling"], smoothstep(-0.1, 0.25, ling)
						)
						c.a = 0.1
						st.set_color(c)
						st.set_uv2(Vector2(0.3 + 0.5 * maxf(ling, 0.0), 0.0))
					st.add_vertex(v)
	# Turves that have slid off and lie upside down at the foot.
	for k in range(int(length * 0.7)):
		var ring: Array = sides[rng.randi_range(0, 1)][rng.randi_range(
			int(n * 0.15), int(n * 0.85)
		)]
		var out: Vector3 = (ring[0] as Vector3) - (ring[3] as Vector3)
		out.y = 0.0
		var at: Vector3 = (ring[0] as Vector3) + out.normalized() * rng.randf_range(-0.1, 0.3)
		at.y = 0.05
		stone(
			face,
			Transform3D(_tilt(0.5), at),
			Vector3(0.3, 0.16, 0.22) * rng.randf_range(0.7, 1.5),
			(p["peat_lit"] as Color).lerp(p["root"], rng.randf()),
			{"level": 1, "rough": 0.12}
		)
	return {"face": face, "turf": turf}


func crown_add(list: Array, at: Vector3) -> void:
	list.append(at + Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08)))


# --- thatch -------------------------------------------------------------------


func thatch(st: SurfaceTool, roof: Callable, count: int, o: Dictionary) -> void:
	## Straw laid down a roof: thin blades from high to low, each lit like the roof it
	## lies on. `roof` takes (angle, height 0 eave to 1 ridge) and gives the point.
	## Normals are set here, so commit it without generating any.
	var nz: FastNoiseLite = b.noise2
	for i in range(count):
		var a := rng.randf() * TAU
		# Even over the slope: more of it near the eave, where the roof is wide.
		var t := 1.0 - sqrt(rng.randf_range(0.0, 1.0))
		# Laid in courses, each one's butts showing over the next.
		t = lerpf(t, floorf(t * 5.0 + 0.5) / 5.0, 0.55)
		if i % 7 == 0:
			t = rng.randf_range(0.0, 0.08)
		var top: Vector3 = roof.call(a, minf(t + rng.randf_range(0.16, 0.3), 1.0))
		var low: Vector3 = roof.call(a + rng.randfn() * 0.035, t - rng.randf_range(0.04, 0.12))
		var e1: Vector3 = roof.call(a + 0.05, t) - (roof.call(a - 0.05, t) as Vector3)
		var nrm := (top - low).cross(e1).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		var side := e1.normalized() * rng.randf_range(0.03, 0.06)
		top += nrm * 0.02
		low += nrm * rng.randf_range(0.03, 0.11)
		var drift := nz.get_noise_2d(low.x * 16.0 + 70.0, low.z * 16.0) * 0.5 + 0.5
		var tone: Color = (o["old"] as Color).lerp(o["straw"], rng.randf())
		tone = tone.lerp(o["moss"], smoothstep(0.55, 0.75, drift) * 0.5)
		var cols := [tone * 0.72, tone * 0.72, tone]
		var pts := [top - side * 0.7, top + side * 0.7, low]
		if (low - top).cross(side).dot(nrm) < 0.0:
			pts = [pts[1], pts[0], low]  # the lit side is the front
		st.set_normal((nrm + Vector3(rng.randfn(), 0, rng.randfn()) * 0.12).normalized())
		for k in range(3):
			var c: Color = cols[k]
			c.a = 1.0
			st.set_color(c)
			st.add_vertex(pts[k])


# --- trees --------------------------------------------------------------------


func broadleaf(seed_i: int, tall: float, flag: Vector3, p: Dictionary) -> Array:
	## A bare winter birch or rowan: [wood, twigs]. Limbs leave the stem all the way up,
	## each forks again, and the fine twigs hang (birch) or reach (rowan), swept by the
	## south-west wind.
	rng.seed = seed_i
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fine := SurfaceTool.new()
	fine.begin(Mesh.PRIMITIVE_TRIANGLES)
	var droop: float = p["droop"]
	var stem := []
	var girth := []
	var foot := 0.07 + 0.02 * tall
	var bow := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	for i in range(9):
		var t := i / 8.0
		var wob := Vector3(rng.randfn(), 0, rng.randfn()) * 0.07 * t
		stem.append(
			(
				Vector3(0, t * tall - (0.3 if i == 0 else 0.0), 0)
				+ bow * sin(t * 2.6)
				+ flag * tall * 0.12 * t * t
				+ wob
			)
		)
		girth.append(foot * (1.0 - 0.86 * t) * (2.1 if i == 0 else 1.0))
	b.call("_tube", wood, stem, girth, p["bark"], p["bark"], 7)
	var limbs := int(p["limbs"])
	var turn := rng.randf() * TAU
	for li in range(limbs):
		var t := lerpf(float(p["from"]), 0.97, pow(float(li) / (limbs - 1), 0.9))
		var spot := t * 8.0
		var root: Vector3 = (stem[int(spot)] as Vector3).lerp(
			stem[mini(int(spot) + 1, 8)], fposmod(spot, 1.0)
		)
		turn += 2.4 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(turn), 0, sin(turn))
		var reach := tall * lerpf(0.3, 0.1, t) * rng.randf_range(0.85, 1.25)
		var rise := lerpf(0.5, 1.2, t)
		var mid := root + (out * 0.5 + Vector3.UP * rise * 0.42) * reach
		var tip := root + (out + Vector3.UP * (rise * 0.75 - droop * 0.25)) * reach
		tip += flag * reach * 0.4
		var thick := foot * lerpf(0.42, 0.16, t)
		b.call(
			"_tube",
			wood,
			[root, mid, tip],
			[thick, thick * 0.62, thick * 0.2],
			p["limb"],
			p["twig"],
			4
		)
		for j in range(9):
			var u := rng.randf_range(0.25, 1.0)
			var at := root.lerp(mid, u * 2.0) if u < 0.5 else mid.lerp(tip, u * 2.0 - 1.0)
			var way := out.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2))
			way = (way + Vector3.UP * rng.randf_range(-0.1, 0.8) + flag * 0.5).normalized()
			var fork := at + way * reach * rng.randf_range(0.2, 0.55)
			_blade(fine, at, fork, 0.024, p["twig"])
			for q in range(int(p["sprays"])):
				# A long fine twig in two pieces: out along the limb, then over and down.
				var from := at.lerp(fork, rng.randf_range(0.1, 1.0))
				var side := Vector3(rng.randfn(), rng.randfn() * 0.4, rng.randfn()) * 0.45
				var go := (way * 0.7 + side + flag * 0.4).normalized()
				var span := rng.randf_range(0.2, 0.5)
				var knee := from + go * span
				var hang := go * 0.45 + flag * 0.25 + Vector3.UP * lerpf(0.5, -1.0, droop)
				var twig_c: Color = (p["twig"] as Color).lerp(p["tips"], rng.randf())
				_blade(fine, from, knee, 0.014, twig_c)
				_blade(fine, knee, knee + hang.normalized() * span * 1.3, 0.011, twig_c)
	return [wood, fine]


func pine(seed_i: int, tall: float, flag: Vector3, p: Dictionary) -> Array:
	## A wind-shaped Scots pine: [wood, needles]. A bare orange-brown stem, a few heavy
	## crooked limbs, and flat clouds of needles at their ends.
	rng.seed = seed_i
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var green := SurfaceTool.new()
	green.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := []
	var girth := []
	var foot := 0.07 + 0.02 * tall
	var bow := Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
	for i in range(8):
		var t := i / 7.0
		stem.append(Vector3(0, t * tall * 0.93 - 0.1, 0) + bow * sin(t * 3.0) + flag * t * t)
		girth.append(foot * (1.0 - 0.75 * t))
	b.call("_tube", wood, stem, girth, p["bark"], p["bark_high"], 8)
	var turn := rng.randf() * TAU
	var arms := 9
	for li in range(arms):
		var t := lerpf(0.48, 0.96, float(li) / (arms - 1))
		var spot := t * 7.0
		var root: Vector3 = (stem[int(spot)] as Vector3).lerp(
			stem[mini(int(spot) + 1, 7)], fposmod(spot, 1.0)
		)
		turn += 2.4 + rng.randf_range(-0.5, 0.5)
		var out := Vector3(cos(turn), 0, sin(turn))
		var reach := tall * lerpf(0.27, 0.11, (t - 0.48) / 0.48) * rng.randf_range(0.8, 1.15)
		var mid := root + (out * 0.55 + Vector3.UP * 0.05) * reach
		var tip := root + (out + Vector3.UP * rng.randf_range(0.2, 0.42)) * reach + flag * 0.25
		var thick := foot * lerpf(0.4, 0.2, t)
		b.call(
			"_tube",
			wood,
			[root, mid, tip],
			[thick, thick * 0.7, thick * 0.25],
			p["bark_high"],
			p["bark_high"],
			5
		)
		_cloud(green, tip, reach * 0.52, p)
		_cloud(green, mid.lerp(tip, 0.45) + out.cross(Vector3.UP) * reach * 0.26, reach * 0.4, p)
	_cloud(green, (stem[7] as Vector3) + Vector3.UP * 0.25, tall * 0.11, p)
	return [wood, green]


func _cloud(st: SurfaceTool, at: Vector3, r: float, p: Dictionary) -> void:
	## One pad of needles: cards standing out of a flattened dome, dark below.
	for k in range(maxi(14, int(38 * r))):
		var d := Vector3(rng.randfn(), absf(rng.randfn()) * 0.9 - 0.25, rng.randfn()).normalized()
		var from := at + d * Vector3(r, r * 0.42, r) * rng.randf_range(0.25, 0.8)
		var up := (d + Vector3.UP * 0.55).normalized()
		var side := up.cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized()
		var long := rng.randf_range(0.42, 0.66)
		var lit := clampf((from.y - at.y) / (r * 0.42) * 0.5 + 0.5, 0.0, 1.0)
		var c: Color = (p["shade"] as Color).lerp(p["lit"], lit * rng.randf_range(0.6, 1.0))
		if lit > 0.8 and rng.randf() < 0.1:
			c = p["snow"]
		c.a = rng.randf()
		st.set_normal((d * 0.7 + Vector3.UP * 0.5).normalized())
		st.set_color(c)
		var a := from - side * long * 0.6
		var e := from + side * long * 0.6
		var verts := [a, e, e + up * long, a, e + up * long, a + up * long]
		var uvs := [
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
		]
		for i in range(6):
			st.set_uv(uvs[i])
			st.add_vertex(verts[i])


func _blade(st: SurfaceTool, a: Vector3, c: Vector3, w: float, col: Color) -> void:
	var side := (c - a).cross(Vector3(0.55, 0.6, 0.55)).normalized() * w
	st.set_normal(Vector3.UP)
	st.set_color(col)
	for v in [a - side, a + side, c]:
		st.add_vertex(v)

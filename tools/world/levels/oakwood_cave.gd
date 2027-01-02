extends RefCounted
## Doirewood: the cave terrace and the road down from it (World & Levels tool, not shipped).
## The pilgrim road comes out of a broad limestone mouth; centuries of pilgrims have left
## their staves and crosses leaning by it, and nobody has come for a long time.
## Everything it places is listed under "cave_terrace" in the layout: the cave's own pieces
## in the cave's frame (metres across the face to the right, and out of the face toward the
## terrace), the rest in plan metres.
##
## References: the Burren's bedded limestone and the mouths of Aillwee and Keshcorran
## (level beds split by upright joints, a thick roof bed hanging out over worn-back ones,
## ivy from its lip); oaks and ashes rooted on bare rock, their roots poured down its face;
## the staves and crosses pilgrims leave at Croagh Patrick, St Patrick's Purgatory and
## Grabarka; worn sill stones of holy caves; Irish holloways. Concept pack
## 2026-12-20-act3-doirewood-arrival, view 01. Original work.

const LIMESTONE := {
	"dark_color": Color(0.35, 0.342, 0.335),
	"light_color": Color(0.52, 0.505, 0.475),
	"moss_dark": Color(0.13, 0.16, 0.07),
	"moss_light": Color(0.29, 0.32, 0.14),
	"grain": Vector2(1.3, 3.6),
	"moss_on_top": 0.8,
}
## Paving: one calm value to a slab, so whoever stands on it is what the eye finds.
const SLAB := {
	"dark_color": Color(0.33, 0.322, 0.32),
	"light_color": Color(0.365, 0.355, 0.35),
	"grain": Vector2(4.0, 3.5),
	"moss_on_top": 0.0,
}
## The name stone, scoured clean: the palest thing on the road.
const NAME_STONE := {
	"dark_color": Color(0.66, 0.63, 0.56),
	"light_color": Color(0.8, 0.765, 0.68),
	"grain": Vector2(3.0, 2.0),
	"moss_on_top": 0.5,
}
## Poles that were hands' work once: ash and hazel, weathered pale, so they read on the rock.
const STAVE := {
	"dark_color": Color(0.34, 0.28, 0.22),
	"light_color": Color(0.7, 0.61, 0.5),
	"grain": Vector2(24.0, 1.6),
}
## Beds of the crag from the floor up: how thick, how far it stands out of the face, and
## how wide the mouth is there (a share of its half width; 0 is solid right across).
const BEDS := [
	[0.78, 0.16, 1.04],
	[0.56, -0.14, 1.0],
	[0.95, 0.1, 0.97],
	[0.5, -0.2, 0.9],
	[0.86, 0.85, 0.0],
	[0.42, 0.1, 0.0],
	[0.7, 0.2, 0.0],
]
const LINTEL := 4
## Level, drawn in by, light: a bed's edge from its shaded foot to its worn upper rim.
const EDGE := [
	[0.0, 0.14, 0.42], [0.15, 0.0, 0.66], [0.52, 0.05, 0.78], [0.82, 0.0, 0.92], [1.0, 0.15, 1.0]
]
## The beds dip a little, all of them the same way.
const DIP := 0.045
const IVY_GREENS := [Color(0.13, 0.2, 0.1), Color(0.18, 0.25, 0.115), Color(0.25, 0.29, 0.14)]
const RAGS := [
	Color(0.5, 0.42, 0.2), Color(0.34, 0.3, 0.25), Color(0.33, 0.11, 0.09), Color(0.09, 0.11, 0.16)
]

var b: Object
var wood: RefCounted
var kit: RefCounted
var place: Dictionary
var rng := RandomNumberGenerator.new()
var lumps := FastNoiseLite.new()
## Height of the ground under a point of the frame being built in.
var ground := func(_p: Vector3) -> float: return 0.0
## How much light a point of the piece being built keeps.
var light := func(_p: Vector3) -> float: return 1.0


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	wood = dresser
	kit = dresser.kit
	place = b.z["cave_terrace"]
	lumps.seed = 311
	lumps.frequency = 0.8
	lumps.fractal_octaves = 3


func build(holder: Node) -> void:
	## The terrace's own things, then the road down in stretches the camera can leave out.
	_terrace(holder)
	var stretches: Array = place["road"]
	for k in range(stretches.size()):
		_road_down(holder, stretches[k], k)


# --- frames and primitives --------------------------------------------------


func _cave_frame() -> Transform3D:
	var at: Array = place["mouth"]["pos"]
	var turn := deg_to_rad(float(place["mouth"]["yaw_deg"]))
	return Transform3D(Basis(Vector3.UP, turn), b.w3(at[0], at[1], place["mouth"]["height"]))


func _stand_at(x: float, y: float) -> Transform3D:
	## A frame on the ground at a plan point; `ground` then answers for it.
	var xf := Transform3D(Basis(), b.w3(x, y, b.h_at(x, y)))
	ground = func(p: Vector3) -> float:
		var q := xf * Vector3(p.x, 0, p.z)
		return b.h_at(q.x, -q.z) - xf.origin.y
	return xf


func _moved(st: SurfaceTool, xf: Transform3D) -> SurfaceTool:
	var out := SurfaceTool.new()
	out.append_from(st.commit(), 0, xf)
	return out


func _show(holder: Node, name: String, parts: Array, xf: Transform3D, shadow: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.save(parts, name.to_snake_case())
	mi.transform = xf
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, name)


func limestone() -> Material:
	return kit.solid_mat("cave_limestone", LIMESTONE)


func stave_wood() -> Material:
	return kit.solid_mat("stave_wood", STAVE)


func _fern_mat() -> Material:
	return kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)


func _tri(st: SurfaceTool, p: Array, out: Vector3, tones: Array, moss: float) -> void:
	## One face of split stone, seen from the side `out` points to.
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if n.length() < 1e-7:
		return
	n = n.normalized()
	var order := [0, 1, 2]
	if n.dot(out) > 0.0:
		order = [0, 2, 1]
	else:
		n = -n
	var along := Vector3.UP.cross(n).normalized()
	for i: int in order:
		var v: Vector3 = p[i]
		var keep: float = light.call(v)
		st.set_color(Color(clampf(moss, 0.0, 1.0), float(tones[i]) * keep, 0.0, 0.5))
		st.set_uv(Vector2(v.x, v.z * 0.36) if absf(n.y) > 0.75 else Vector2(v.dot(along), v.y))
		st.set_uv2(Vector2.ZERO)
		# A worn top is one surface, however many pieces it is made of.
		st.set_normal(Vector3.UP if n.y > 0.88 else n)
		st.add_vertex(v)


func _bed(st: SurfaceTool, ring: Array, y0: float, y1: float, o := {}) -> void:
	## A block of bedded stone on a plan outline: broken edges, a worn rim, a lit top.
	## o: tone, moss (on its top), rough, dip, hollow (how deep feet have worn it at x = 0).
	var tone: float = o.get("tone", 1.0)
	var moss: float = o.get("moss", 0.25)
	var rough: float = o.get("rough", 0.2)
	var dip: float = o.get("dip", 0.0)
	var wear := minf(y1 - y0, 0.8)
	var uneven := 0.14 * wear
	var n := ring.size()
	var mid := Vector2.ZERO
	for p: Vector2 in ring:
		mid += p / n
	var rows := []
	for level: Array in EDGE:
		var row := []
		for i in range(n):
			var p: Vector2 = ring[i]
			var run: Vector2 = (ring[(i + 1) % n] as Vector2) - ring[(i + n - 1) % n]
			var out := run.orthogonal().normalized()
			if out.dot(p - mid) < 0.0:
				out = -out
			var y := lerpf(y0, y1, level[0])
			var jag := lumps.get_noise_3d(p.x * 1.6, y * 2.4, p.y * 1.6) * rough * 1.6
			var q := p + out * (jag - float(level[1]) * wear)
			var v := Vector3(q.x, y + q.x * dip, q.y)
			v.y += lumps.get_noise_2d(q.x * 1.2 + 40.0, q.y * 1.2) * uneven * float(level[0])
			v.y -= float(o.get("hollow", 0.0)) * exp(-pow(v.x / 0.9, 2.0)) * float(level[0])
			row.append(v)
		rows.append(row)
	var heart := Vector3.ZERO
	for v: Vector3 in rows[-1]:
		heart += v / n
	heart.y += 0.05 * wear
	var low := Vector3(heart.x, (rows[0][0] as Vector3).y, heart.z)
	for i in range(n):
		var k := (i + 1) % n
		for j in range(rows.size() - 1):
			var q := [rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i]]
			var out: Vector3 = (q[0] + q[1]) * 0.5 - heart
			out.y = 0.0
			if j == rows.size() - 2:
				out = out.normalized() + Vector3.UP
			var t0: float = float(EDGE[j][2]) * tone
			var t1: float = float(EDGE[j + 1][2]) * tone
			var green := moss * (0.25 + 0.2 * j)
			_tri(st, [q[0], q[1], q[2]], out, [t0, t0, t1], green)
			_tri(st, [q[0], q[2], q[3]], out, [t0, t1, t1], green)
		var a: Vector3 = rows[-1][i]
		var c: Vector3 = rows[-1][k]
		_tri(st, [a, c, heart], Vector3.UP, [tone, tone, tone * 0.94], moss)
		if o.get("under", false):
			var dim := tone * float(EDGE[0][2])
			_tri(st, [rows[0][i], rows[0][k], low], Vector3.DOWN, [dim, dim, dim * 0.5], 0.0)


func _outline(xa: float, xb: float, front: Callable, back: float) -> Array:
	## Plan outline of a block in a face: its broken front follows `front`, its corners are
	## knocked off, its back is out of sight.
	var ring := [Vector2(xa, back)]
	var chip := minf(0.16, (xb - xa) * 0.15)
	var za: float = front.call(xa)
	var zb: float = front.call(xb)
	var deep := maxi(2, int((za - back) / 0.55))
	for i in range(1, deep):
		ring.append(Vector2(xa, lerpf(back, za - chip, float(i) / deep)))
	ring.append(Vector2(xa, za - chip * rng.randf_range(0.8, 2.0)))
	var steps := maxi(2, int((xb - xa) / 0.3))
	for i in range(1, steps):
		var x := lerpf(xa + chip * 0.5, xb - chip * 0.5, float(i) / steps)
		ring.append(Vector2(x, float(front.call(x))))
	ring.append(Vector2(xb, zb - chip * rng.randf_range(0.8, 2.0)))
	deep = maxi(2, int((zb - back) / 0.55))
	for i in range(1, deep):
		ring.append(Vector2(xb, lerpf(zb - chip, back, float(i) / deep)))
	ring.append(Vector2(xb, back))
	return ring


func _blob(x: float, z: float, rx: float, rz: float, turn := 0.0, boxy := 0.6) -> Array:
	## Plan outline of a loose slab.
	var ring := []
	var n := 11
	for k in range(n):
		var a := TAU * (k + rng.randf_range(-0.28, 0.28)) / n
		# Nearer a rectangle than an egg.
		var square := 1.0 / maxf(absf(cos(a)), absf(sin(a)))
		var r := lerpf(1.0, square, boxy) * rng.randf_range(0.9, 1.04)
		ring.append(Vector2(x, z) + Vector2(cos(a) * rx * r, sin(a) * rz * r).rotated(turn))
	return ring


func _jog(far: float) -> Vector3:
	return (
		Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		* far
	)


func _fern(st: SurfaceTool, at: Vector3, size: float, out := Vector3.ZERO, fronds := 7) -> void:
	for k in range(fronds):
		var a := TAU * (k + rng.randf()) / fronds
		var way := (Vector3(cos(a), 0, sin(a)) + out).normalized()
		var long := size * rng.randf_range(0.7, 1.15)
		(
			kit
			. card(
				st,
				at,
				(way + Vector3.UP * rng.randf_range(0.5, 1.1)).normalized(),
				way.cross(Vector3.UP),
				{
					"cell": kit.FERN,
					"w": long * 0.6,
					"h": long,
					"tint": Color(0.15, 0.215, 0.1).lerp(Color(0.26, 0.31, 0.14), rng.randf()),
					"normal": (Vector3.UP + way * 0.4).normalized(),
					"droop": long * 0.45,
					"segs": 2,
					"root": 0.35,
				}
			)
		)


func _leaf_drift(st: SurfaceTool, at: Vector3, far: float, count: int) -> void:
	## Last autumn's leaves, blown in and never swept out.
	for k in range(count):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var p := at + Vector3(cos(a * 3.0), 0, sin(a * 3.0) * 0.6) * far * sqrt(rng.randf())
		p.y = at.y + float(ground.call(p)) + 0.02 + 0.004 * (k % 5)
		var size := rng.randf_range(0.35, 0.6)
		(
			kit
			. card(
				st,
				p,
				(out + Vector3.UP * 0.05).normalized(),
				out.cross(Vector3.UP),
				{
					"cell": kit.OAK_THIN if k % 2 else kit.OAK[1],
					"w": size,
					"h": size,
					"tint": (kit.RUSSET[k % 4] as Color) * rng.randf_range(0.6, 0.95),
					"normal": Vector3.UP,
				}
			)
		)


# --- the cave mouth ---------------------------------------------------------


func mouth(at: Transform3D, elk: RefCounted) -> Array:
	## The landmark's mesh and colliders, in the landmark's own frame.
	rng.seed = hash("cave_mouth")
	kit.rng.seed = rng.seed
	elk.rng.seed = rng.seed
	var stone: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var bark: SurfaceTool = kit.begin()
	var pale: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	light = _throat_light
	_crag(stone, leaves)
	_sill(stone, leaves)
	light = func(_p: Vector3) -> float: return 1.0
	_oak_on_the_rock(bark, leaves, elk)
	_ivy(leaves, bark)
	for c: Array in place["staves"]:
		_staves(pale, cloth, c)
	for f: Array in place["fallen_staves"]:
		_lying_stave(pale, f)
	_lantern(pale, place["lantern"])
	var into := at.affine_inverse() * _cave_frame()
	var solid := []
	for s: Array in place["solid"]:
		var foot := b.w3(s[0], s[1], float(place["mouth"]["height"]) + 2.0) as Vector3
		solid.append([b._cyl(s[2], 4.0), at.affine_inverse() * foot])
	return [
		[
			[_moved(stone, into), limestone()],
			[_moved(leaves, into), _fern_mat()],
			[_moved(bark, into), kit.log_mat()],
			[_moved(pale, into), stave_wood()],
			[_moved(cloth, into), kit.cloth_mat()],
		],
		solid[0][0],
		solid[0][1],
		solid.slice(1)
	]


func _face(x: float) -> Vector2:
	## Of the crag at x across its face: how far out it stands, and how high it goes.
	var line: Array = place["mouth"]["face"]
	for i in range(line.size() - 1):
		if x <= line[i + 1][0]:
			var t := clampf(inverse_lerp(line[i][0], line[i + 1][0], x), 0.0, 1.0)
			return Vector2(line[i][1], line[i][2]).lerp(Vector2(line[i + 1][1], line[i + 1][2]), t)
	return Vector2(line[-1][1], line[-1][2])


func _throat_light(p: Vector3) -> float:
	## Dusk reaches a stride into the cave, and under the roof bed hardly that.
	var half: float = place["mouth"]["half_width"]
	var keep := lerpf(0.72, 1.0, smoothstep(0.0, 0.8, p.y))
	if absf(p.x) < half + 0.25 and p.y < 3.3 + p.x * DIP:
		keep *= lerpf(0.01, 1.0, smoothstep(-0.55, 0.6, p.z))
	elif p.y > 1.8 and p.y < 2.85 and absf(p.x) < half + 1.2:
		keep *= 0.72
	return keep


func _crag(st: SurfaceTool, leaves: SurfaceTool) -> void:
	var half: float = place["mouth"]["half_width"]
	var ends := Vector2(place["mouth"]["face"][0][0], place["mouth"]["face"][-1][0])
	var y := -0.12
	for j in range(BEDS.size()):
		var thick: float = BEDS[j][0]
		var out: float = BEDS[j][1]
		var spans := []
		if j < LINTEL:
			spans = [[ends.x, -half * float(BEDS[j][2])], [half * float(BEDS[j][2]), ends.y]]
		elif j == LINTEL:
			# The roof: two great blocks and the crack between them.
			spans = [[-half - 1.35, 0.72], [0.8, half + 0.95]]
		else:
			spans = [[ends.x, half + 0.8]]
		for s: Array in spans:
			var x: float = s[0]
			while x < float(s[1]) - 0.25:
				var wide := rng.randf_range(1.0, 2.1)
				if j == LINTEL:
					wide = 99.0
				elif float(s[1]) - x - wide < 0.8:
					wide = 99.0
				var to := minf(x + wide, s[1])
				_crag_block(st, leaves, Vector2(x, to), Vector2(y, y + thick), out, j)
				x = to + 0.035
		y += thick
	for k in range(26):  # fallen from it, with fern between
		var x := lerpf(ends.x, ends.y, rng.randf())
		if absf(x) < half + 0.5:
			continue
		var at := Vector3(x, 0.03, _face(x).x + rng.randf_range(0.25, 0.9))
		var r := Vector3(0.3, 0.2, 0.24) * rng.randf_range(0.4, 1.3)
		kit.rock(st, at, r, 0.4, rng.randi(), 0.8, 9, true)
		if k % 2:
			_fern(leaves, at + _jog(0.2), rng.randf_range(0.5, 0.85), Vector3(0, 0, 0.4))
	# The dark at the back.
	for k in range(6):
		var ring := _blob(-3.0 + k * 1.2, -2.5, 0.9, 0.4)
		_bed(st, ring, -0.1, 3.4, {"tone": 0.4, "moss": 0.0})


func _crag_block(
	st: SurfaceTool, leaves: SurfaceTool, across: Vector2, up: Vector2, out: float, j: int
) -> void:
	var mid := (across.x + across.y) * 0.5
	if up.y > _face(mid).y + 0.25:
		return
	var nudge := rng.randf_range(-0.16, 0.16)
	if j > LINTEL:
		nudge -= 0.45 * (j - LINTEL)
	var front := func(x: float) -> float: return _face(x).x + out + nudge
	var top_bed := up.y + float(BEDS[mini(j + 1, BEDS.size() - 1)][0]) > _face(mid).y + 0.25
	var look := {
		"tone": rng.randf_range(0.82, 1.0),
		"moss": rng.randf_range(0.26, 0.42) if top_bed else rng.randf_range(0.05, 0.3),
		"dip": DIP,
		"under": j == LINTEL,
		"rough": 0.3 if j == LINTEL else 0.22,
	}
	_bed(st, _outline(across.x, across.y, front, -2.7), up.x, up.y, look)
	# Ferns root in the joints and along the ledges.
	for k in range(2 if top_bed else 1):
		if rng.randf() < 0.55:
			var x := lerpf(across.x, across.y, rng.randf())
			if j < LINTEL and absf(x) < float(place["mouth"]["half_width"]) + 0.4:
				continue
			var at := Vector3(x, up.y + x * DIP - 0.03, float(front.call(x)) - 0.14)
			_fern(leaves, at, rng.randf_range(0.4, 0.7), Vector3(0, 0, 0.7), 6)


func _sill(st: SurfaceTool, leaves: SurfaceTool) -> void:
	## Courses of great slabs, no two alike, dished in the middle by all the feet that came
	## out over them.
	for s: Array in place["mouth"]["sill"]:  # left, right, front, back, top
		var x: float = s[0]
		while x < float(s[1]) - 0.2:
			var to := x + rng.randf_range(1.1, 2.2)
			if float(s[1]) - to < 0.7:
				to = s[1]
			var lip := float(s[2]) + rng.randf_range(-0.14, 0.1)
			var skew := rng.randf_range(-0.07, 0.07)
			var mid := (x + to) * 0.5
			var front := func(at: float) -> float: return lip + (at - mid) * skew
			var top := float(s[4]) + rng.randf_range(-0.045, 0.03)
			var look := {"tone": rng.randf_range(0.84, 1.0), "rough": 0.09, "hollow": 0.13}
			look["moss"] = 0.34 if absf(mid) > 1.5 else 0.1
			_bed(st, _outline(x, to, front, s[3]), top - 0.42, top, look)
			x = to + 0.05
	for k in range(5):
		var side := -1.0 if k % 2 else 1.0
		var x := side * rng.randf_range(1.7, 2.2)
		_leaf_drift(leaves, Vector3(x, 0.1, rng.randf_range(0.6, 1.9)), 0.5, 5)


func _ivy(leaves: SurfaceTool, bark: SurfaceTool) -> void:
	## A curtain from the roof bed's lip, parted in the middle where the road came out, and
	## sheets of it over the rock.
	var half: float = place["mouth"]["half_width"]
	var lip: float = _face(0.0).x + float(BEDS[LINTEL][1]) + 0.02
	var roof := 2.9
	for k in range(30):
		var x := lerpf(-half - 0.5, half + 0.4, (k + rng.randf()) / 30.0)
		var parted := smoothstep(0.7, 2.7, absf(x + 0.2))
		var long := lerpf(0.1, 1.7, parted) * rng.randf_range(0.55, 1.1)
		var from := Vector3(x, roof + 0.5 + x * DIP, lip + rng.randf_range(-0.08, 0.08))
		var sway := rng.randf_range(-0.12, 0.12)
		var pts := [from, from + Vector3(0, -0.45, 0.06)]
		pts.append(from + Vector3(sway, -0.5 - long, 0.02))
		kit.tube(bark, pts, [0.016, 0.014, 0.006], {"sides": 3, "shade": 0.6})
		var gone := 0.0
		while gone < long + 0.4:
			var p: Vector3 = from + Vector3(sway * gone / (long + 0.5), -gone, 0.05)
			_ivy_leaf(leaves, p, Vector3(0, 0.15, 1), rng.randf_range(0.26, 0.4))
			gone += rng.randf_range(0.13, 0.2)
	for sheet: Array in place["mouth"]["ivy"]:  # x, y on the face, reach, leaves
		for k in range(int(sheet[3])):
			var a := rng.randf() * TAU
			var r := float(sheet[2]) * sqrt(rng.randf())
			var x := float(sheet[0]) + cos(a) * r
			var y := float(sheet[1]) + sin(a) * r * 0.9
			var z := _face(x).x + 0.28 + (0.6 if y > roof and absf(x) < half + 1.3 else 0.0)
			if y > 0.1:
				var p := Vector3(x, y, z + rng.randf_range(-0.05, 0.1))
				_ivy_leaf(leaves, p, Vector3(0, 0.35, 1), rng.randf_range(0.3, 0.5))


func _ivy_leaf(st: SurfaceTool, at: Vector3, out: Vector3, size: float) -> void:
	var fall := Vector3(rng.randf_range(-0.7, 0.7), -1.0, rng.randf_range(0.1, 0.7)).normalized()
	(
		kit
		. card(
			st,
			at,
			fall,
			fall.cross(out + _jog(0.4)),
			{
				"cell": kit.IVY,
				"w": size,
				"h": size,
				"tint": (IVY_GREENS[rng.randi() % 3] as Color) * rng.randf_range(0.75, 1.15),
				"normal": out.normalized(),
			}
		)
	)


func _oak_on_the_rock(bark: SurfaceTool, leaves: SurfaceTool, elk: RefCounted) -> void:
	## Older than the road: rooted on the shoulder of the crag, its roots poured down the
	## rock, one great mossy limb across over the mouth.
	var oak: Dictionary = place["mouth"]["oak"]
	var bole: Array = oak["bole"].map(_point)
	_grown(bark, elk, oak["bole"], 0.16, 0.62)
	var limb: Array = oak["limb"].map(_point)
	var rings := _grown(bark, elk, oak["limb"], 0.13, 0.85)
	elk._tufts(leaves, rings, 22)
	for r: Array in oak["roots"]:
		var run := _rounded(r, 0.035)
		kit.tube(bark, run[0], run[1], {"moss": 0.55, "moss_end": 0.25, "sides": 7})
	var crown := {
		"heart": Vector3(0.5, 4.6, 0.4),
		"tall": 8.0,
		"wood": bark,
		"cards": leaves,
		"tints": kit.RUSSET + kit.OLIVE,
		"leaves": 0.62,
		"moss": 0.7,
	}
	for t: Array in oak["boughs"]:  # from which point of the limb (or the bole), which way
		var run: Array = limb if t[0] >= 0 else bole
		var from: Vector3 = run[t[0]]
		kit._limb(crown, from, Vector3(t[1], t[2], t[3]).normalized(), t[4], t[5], 2)


func _point(r: Array) -> Vector3:
	return Vector3(r[0], r[1], r[2])


func _rounded(rows: Array, jog := 0.0) -> Array:
	## [points, radii] of a limb through the layout's [x, y, z, radius], with no corners.
	var pts := rows.map(_point)
	var run := []
	var radii := []
	for i in range(pts.size() - 1):
		var before: Vector3 = pts[maxi(i - 1, 0)]
		var after: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in range(3):
			var t := k / 3.0
			var p := (pts[i] as Vector3).cubic_interpolate(pts[i + 1], before, after, t)
			run.append(p + _jog(jog))
			radii.append(lerpf(rows[i][3], rows[i + 1][3], t) * rng.randf_range(0.93, 1.07))
	run.append(pts[-1])
	radii.append(rows[-1][3])
	return [run, radii]


func _grown(st: SurfaceTool, elk: RefCounted, rows: Array, rough: float, moss: float) -> Array:
	var run := _rounded(rows)
	var rings: Array = elk._rings(run[0], run[1], rough)
	var furred := func(n: Vector3) -> float: return moss * smoothstep(-0.5, 0.5, n.y)
	elk._skin(st, rings, furred)
	return rings


# --- what the pilgrims left -------------------------------------------------


func _staves(st: SurfaceTool, cloth: SurfaceTool, c: Array) -> void:
	## Staves left by the rock, [x across the face, how wide, how many, how many crosses]:
	## dropped in by the armful, each bundle fallen its own way, no two of a length. The
	## crosses stand in front, upright enough to be read.
	var armful := 0.0
	var fall := 0.0
	for k in range(int(c[2])):
		if k % 4 == 0:
			armful = float(c[0]) + rng.randf_range(-1, 1) * float(c[1])
			fall = rng.randf_range(-1.1, 1.1)
		var x := armful + rng.randf_range(-0.28, 0.28)
		var wall := _face(x).x + 0.14
		var long := lerpf(0.7, 2.7, pow(rng.randf(), 0.8))
		var out := rng.randf_range(0.25, 0.9)
		var tip := Vector3(x + (fall + rng.randf_range(-0.35, 0.35)) * long * 0.5, 0.0, wall)
		tip.y = sqrt(maxf(long * long - out * out - pow(tip.x - x, 2.0), 0.1))
		_stave(st, cloth, Vector3(x, -0.05, wall + out), tip, false)
	for k in range(int(c[3])):
		var share := (k + rng.randf_range(0.2, 0.8)) / float(c[3])
		var x := float(c[0]) + lerpf(-1.0, 1.0, share) * (float(c[1]) + 0.2)
		var foot := Vector3(x, -0.05, _face(x).x + rng.randf_range(1.0, 1.5))
		var tip := foot + Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(1.5, 2.5), -0.55)
		_stave(st, cloth, foot, tip, true)


func _stave(st: SurfaceTool, cloth: SurfaceTool, foot: Vector3, tip: Vector3, cross: bool) -> void:
	var old := rng.randf()
	var r := rng.randf_range(0.038, 0.058) * (1.3 if cross else 1.0)
	var shade := 1.0 if cross else lerpf(1.0, 0.6, old)
	var look := {"moss": 0.25 * old, "moss_end": 0.0, "sides": 5, "cap": true, "shade": shade}
	var bend := _jog(0.05)
	var belly := foot.lerp(tip, 0.5) + bend
	kit.tube(st, [foot, belly, tip], [r * 1.1, r, r * 0.85], look)
	var way := (tip - foot).normalized()
	var side := way.cross(Vector3(0, 0, 1)).normalized()
	var neck := foot.lerp(tip, 0.8)
	if cross:
		side = (side + _jog(0.12)).normalized()
		var reach := foot.distance_to(tip) * rng.randf_range(0.2, 0.25)
		var front := neck + Vector3(0, 0, r * 1.5)
		kit.tube(st, [front - side * reach, front + side * reach], [r * 0.9, r * 0.8], look)
		var bind := {"sides": 5, "shade": 0.3}
		kit.tube(st, [neck - way * 0.05, neck + way * 0.05], [r * 1.9, r * 1.9], bind)
	elif rng.randf() < 0.4:
		# A crook or a forked head.
		var hook := tip + side * (0.14 if rng.randf() < 0.5 else -0.14) + way * 0.1
		kit.tube(st, [tip - way * 0.03, hook], [r * 0.8, r * 0.6], look)
	if rng.randf() < 0.22:
		wood.marks._rag(cloth, neck + Vector3(0, 0, r * 2.0), RAGS[rng.randi() % RAGS.size()])


func _lying_stave(st: SurfaceTool, f: Array) -> void:
	## [x across, z out, turn in degrees, length, 1 for a cross]: where it slid down.
	var a := deg_to_rad(f[2])
	var way := Vector3(cos(a), 0, sin(a))
	var from := Vector3(f[0], float(f[5]) if f.size() > 5 else 0.05, f[1])
	var to := from + way * float(f[3])
	var look := {"moss": 0.3, "sides": 5, "cap": true, "shade": rng.randf_range(0.6, 0.9)}
	kit.tube(st, [from, from.lerp(to, 0.5) + Vector3(0, 0.02, 0), to], [0.05, 0.046, 0.038], look)
	if f[4]:
		var neck := from.lerp(to, 0.78) + Vector3(0, 0.04, 0)
		var side := way.cross(Vector3.UP).rotated(Vector3.UP, 0.15) * 0.3
		kit.tube(st, [neck - side, neck + side], [0.042, 0.038], look)


func _lantern(st: SurfaceTool, at: Array) -> void:
	## A horn lantern on its side, its ribs stove in: [x across, z out].
	var turn := Basis(Vector3.UP, 0.7) * Basis(Vector3(0, 0, 1), 1.45)
	var xf := Transform3D(turn, Vector3(at[0], 0.17, at[1]))
	for up: float in [-0.2, 0.2]:
		var c := Vector3(0, up, 0)
		var ends := [xf * (c - Vector3(0, 0.025, 0)), xf * (c + Vector3(0, 0.025, 0))]
		kit.tube(st, ends, [0.17, 0.15], {"sides": 9, "cap": true, "shade": 0.7})
	for k in range(5):
		var a := TAU * k / 5.0
		var rib := Vector3(cos(a), 0, sin(a)) * 0.14
		var far := 0.2 if k != 1 else -0.02
		var ends := [xf * (rib - Vector3(0, 0.2, 0)), xf * (rib + Vector3(0, far, 0))]
		kit.tube(st, ends, [0.014, 0.014], {"sides": 4, "shade": 0.8})


# --- the cairn and the ogham stone ------------------------------------------


func cairn(at: Transform3D) -> Array:
	## The landmark's cairn, a few steps nearer the cave than its mark: on the mark itself
	## the bank hides it from the camera, so a mossed boulder stands there.
	rng.seed = hash("pilgrims_cairn")
	var spot: Array = place["cairn"]
	var here := b.w3(spot[0], spot[1], b.h_at(spot[0], spot[1])) as Vector3
	var into := Transform3D(Basis(), here - at.origin)
	var st: SurfaceTool = kit.begin()
	var wood_st: SurfaceTool = kit.begin()
	var white: SurfaceTool = kit.begin()
	for layer in range(7):
		var ring := 0.98 - layer * 0.145
		var n := maxi(int(ring * 11.0), 1)
		for k in range(n):
			var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / n + layer * 0.7
			var c := Vector3(cos(a) * ring, 0.08 + layer * 0.17, sin(a) * ring)
			var r := Vector3(0.3, 0.13, 0.22) * rng.randf_range(0.75, 1.3)
			var tone := rng.randf_range(0.55, 1.0)
			kit.rock(st, c, r, 0.34 if k % 3 == 0 else 0.08, rng.randi(), tone, 9, true)
	_driftwood_cross(wood_st)
	# White quartz carried up from the shore, one for each who came.
	for k in range(26):
		var a := rng.randf_range(-0.9, 2.5)
		var ring := rng.randf_range(0.5, 1.1)
		var c := Vector3(cos(a) * ring, 1.24 - ring * 1.02, sin(a) * ring)
		if k > 17:
			c = Vector3(cos(a) * 1.35, 0.03, sin(a) * 1.35) * rng.randf_range(0.9, 1.15)
		var size := rng.randf_range(0.04, 0.075)
		kit.rock(white, c, Vector3(size, size * 0.7, size), 0.0, rng.randi(), 1.0, 6)
	var stone: SurfaceTool = kit.begin()
	kit.rock(stone, Vector3(0, 0.35, 0), Vector3(0.85, 0.7, 0.75), 0.6, 77, 0.8, 12, true)
	stone.append_from(st.commit(), 0, into)
	return [
		[
			[stone, limestone()],
			[_moved(wood_st, into), stave_wood()],
			[_moved(white, into), kit.pale_stone_mat()],
		],
		b._cyl(0.8, 1.2),
		Vector3(0, 0.6, 0),
		[[b._cyl(1.0, 1.4), into.origin + Vector3(0, 0.7, 0)]]
	]


func _driftwood_cross(st: SurfaceTool) -> void:
	## Two sea-bleached spars, bound with tarred rope, leaning a little now.
	var turn := Transform3D(
		Basis(Vector3.UP, PI * 0.25) * Basis(Vector3(0, 0, 1), 0.07), Vector3(0, 0.5, 0)
	)
	var upright := [
		turn * Vector3(0, 0, 0),
		turn * Vector3(0.03, 0.8, 0.02),
		turn * Vector3(-0.03, 1.6, 0),
		turn * Vector3(0.02, 2.35, -0.03),
	]
	kit.tube(st, upright, [0.1, 0.095, 0.08, 0.055], {"sides": 8, "cap": true})
	var beam := [
		turn * Vector3(-0.72, 1.56, 0.1),
		turn * Vector3(-0.3, 1.66, 0.12),
		turn * Vector3(0.25, 1.66, 0.12),
		turn * Vector3(0.66, 1.78, 0.1),
	]
	kit.tube(st, beam, [0.045, 0.07, 0.072, 0.05], {"sides": 7, "cap": true})
	kit.tube(st, [beam[3], turn * Vector3(0.78, 1.95, 0.08)], [0.04, 0.012], {"sides": 5})
	for k in range(5):
		var up := 1.56 + k * 0.045
		var ring := []
		var thin := []
		for i in range(9):
			var a := TAU * i / 8.0
			var tilt := 0.07 * cos(a) * (1.0 if k % 2 else -1.0)
			ring.append(turn * Vector3(cos(a) * 0.125, up + tilt, 0.05 + sin(a) * 0.15))
			thin.append(0.02)
		kit.tube(st, ring, thin, {"sides": 4, "shade": 0.35})


func ogham_stone() -> Array:
	## A squared pillar with a name cut up the corner the camera sees. One side has dropped
	## its moss; white stones at its foot.
	rng.seed = hash("ogham_stone")
	var st: SurfaceTool = kit.begin()
	var ring: SurfaceTool = kit.begin()
	var lean := Basis(Vector3(1, 0, 0), -0.06) * Basis(Vector3(0, 0, 1), 0.2)
	var xf := Transform3D(lean * Basis(Vector3.UP, 0.1), Vector3(0, -0.3, 0))
	var levels := [
		[0.0, 1.0, 0.55], [0.7, 1.02, 0.8], [1.5, 0.95, 0.9], [2.2, 0.84, 1.0], [2.62, 0.66, 1.0]
	]
	var n := 12
	var rows := []
	for level: Array in levels:
		var row := []
		for k in range(n):
			var a := TAU * k / n + PI / 12.0
			var square := 1.0 / maxf(absf(cos(a)), absf(sin(a)))
			var r := lerpf(1.0, square, 0.8) * float(level[1])
			var p := Vector3(cos(a) * 0.4 * r, level[0], sin(a) * 0.34 * r)
			p += Vector3(p.x, 0, p.z) * lumps.get_noise_3dv(p * 2.0) * 0.16
			# The head is broken on a slant.
			p.y += p.x * 0.5 * smoothstep(1.9, 2.6, p.y)
			row.append(xf * p)
		rows.append(row)
	var head := xf * Vector3(0, 2.7, 0)
	for k in range(n):
		var to := (k + 1) % n
		for j in range(rows.size() - 1):
			var q := [rows[j][k], rows[j][to], rows[j + 1][to], rows[j + 1][k]]
			var out: Vector3 = (q[0] + q[1]) * 0.5 - xf * Vector3(0, levels[j][0], 0)
			# One broad lit face, the next in shade: the corner between them is the name.
			var side := lerpf(1.0, 0.42, smoothstep(0.05, 0.3, out.x - out.z))
			var t0: float = float(levels[j][2]) * side
			var t1: float = float(levels[j + 1][2]) * side
			var moss := 0.45 if out.x < -0.25 else 0.05
			_tri(st, [q[0], q[1], q[2]], out, [t0, t0, t1], moss)
			_tri(st, [q[0], q[2], q[3]], out, [t0, t1, t1], moss)
		_tri(st, [rows[-1][k], rows[-1][to], head], Vector3.UP, [1.0, 1.0, 1.0], 0.3)
	# Strokes either side of the corner between its two lit faces, read upward.
	var up := 0.85
	for letter: Array in [[3, 1], [2, -1], [5, 0], [1, 1], [4, -1], [2, 0]]:
		for k in range(int(letter[0])):
			_ogham_stroke(st, xf, up, letter[1])
			up += 0.062
		up += 0.075
	for k in range(10):
		var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / 10.0
		var c := Vector3(cos(a), 0.06, sin(a)) * Vector3(0.95, 1.0, 0.95)
		var size := Vector3(0.27, 0.2, 0.22) * rng.randf_range(0.8, 1.2)
		kit.rock(ring, c, size, 0.3, rng.randi(), 0.9, 9, true)
	for k in range(9):
		var a := rng.randf_range(0.0, 2.2)
		var c := Vector3(cos(a), 0.05, sin(a)) * rng.randf_range(0.5, 0.72)
		kit.rock(st, c, Vector3(0.055, 0.04, 0.05), 0.0, rng.randi(), 1.0, 6)
	return [
		[[st, kit.solid_mat("name_stone", NAME_STONE)], [ring, limestone()]],
		b._cyl(0.45, 2.0),
		Vector3(0, 1.0, 0)
	]


func _ogham_stroke(st: SurfaceTool, xf: Transform3D, up: float, way: int) -> void:
	## One dark cut across the corner (way 0) or to one side of it.
	var corner := Vector3(0.37, up, 0.31)
	var faces := []
	if way >= 0:
		faces.append([Vector3(-0.19, 0.03, 0.035), Vector3(0, 0, 1)])
	if way <= 0:
		faces.append([Vector3(0.035, 0.03, -0.17), Vector3(1, 0, 0)])
	for f: Array in faces:
		var tip: Vector3 = corner + f[0]
		var raised: Vector3 = (f[1] as Vector3) * 0.05
		kit.tube(
			st,
			[xf * (corner + raised * 0.4), xf * (tip + raised)],
			[0.017, 0.013],
			{"sides": 4, "shade": 0.12}
		)


# --- the terrace ------------------------------------------------------------


func _terrace(holder: Node) -> void:
	rng.seed = hash("cave_terrace")
	kit.rng.seed = rng.seed
	var at: Array = place["mouth"]["pos"]
	var xf := _stand_at(at[0], at[1])
	var into := func(x: float, y: float) -> Vector3: return Vector3(x - at[0], 0, at[1] - y)
	var flags: SurfaceTool = kit.begin()
	var stone: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	for f: Array in place["flags"]:  # x, y, half length, half width, turn, light
		var p: Vector3 = into.call(f[0], f[1])
		_slab(flags, p, Vector2(f[2], f[3]), deg_to_rad(f[4]), f[5])
	for s: Array in place["benches"]:  # x, y, turn
		_bench(stone, into.call(s[0], s[1]), deg_to_rad(s[2]))
	for d: Array in place["drifts"]:  # x, y, reach, leaves
		_leaf_drift(leaves, into.call(d[0], d[1]), d[2], int(d[3]))
	_show(holder, "TerraceFlags", [[flags, kit.solid_mat("calm_slab", SLAB)]], xf, false)
	_show(holder, "TerraceStone", [[stone, limestone()]], xf, true)
	_show(holder, "TerraceLeaves", [[leaves, _fern_mat()]], xf, false)


func _slab(st: SurfaceTool, at: Vector3, half: Vector2, turn: float, tone: float) -> void:
	## A raised paving slab of one value: dark round its foot, its worn rim the lightest of
	## it. Kept dark here, where the hero first stands.
	var n := rng.randi_range(5, 7)
	var rows := [[], [], [], []]
	for k in range(n):
		var a := TAU * (k + rng.randf_range(-0.22, 0.22)) / n
		var far := rng.randf_range(0.9, 1.1)
		for j in range(4):  # foot, edge, rim, face
			var r := far - [0.0, 0.0, 0.07, 0.17][j] as float
			var v := Vector2(cos(a) * half.x, sin(a) * half.y).rotated(turn) * r
			var p := at + Vector3(v.x, 0, v.y)
			p.y = float(ground.call(p)) + float([-0.25, 0.03, 0.075, 0.07][j])
			rows[j].append(p)
	var heart := Vector3(at.x, float(ground.call(at)) + 0.07, at.z)
	var tones := [0.2, 0.25, 1.2, 0.95]
	for k in range(n):
		var to := (k + 1) % n
		for j in range(3):
			var q := [rows[j][k], rows[j][to], rows[j + 1][to], rows[j + 1][k]]
			var out: Vector3 = ((q[0] + q[1]) * 0.5 - heart) * Vector3(1, 0, 1)
			out = out.normalized() + Vector3.UP * j
			var t0: float = tone * float(tones[j])
			var t1: float = tone * float(tones[j + 1])
			_tri(st, [q[0], q[1], q[2]], out, [t0, t0, t1], 0.0)
			_tri(st, [q[0], q[2], q[3]], out, [t0, t1, t1], 0.0)
		var face: float = tone * float(tones[3])
		_tri(st, [rows[3][k], rows[3][to], heart], Vector3.UP, [face, face, face], 0.0)


func _bench(st: SurfaceTool, at: Vector3, turn: float) -> void:
	## A slab on two stones, its seat rubbed pale.
	var up := float(ground.call(at))
	var along := Vector2(1, 0).rotated(turn)
	for side: float in [-0.55, 0.5]:
		var foot := Vector3(at.x + along.x * side, up + 0.12, at.z + along.y * side)
		kit.rock(st, foot, Vector3(0.24, 0.26, 0.28), 0.4, rng.randi(), 0.6, 9, true)
	var seat := _blob(at.x, at.z, 0.95, 0.32, turn)
	_bed(st, seat, up + 0.32, up + 0.52, {"moss": 0.3, "rough": 0.08, "under": true, "tone": 0.75})


# --- the road down ----------------------------------------------------------


func _road_down(holder: Node, s: Dictionary, n: int) -> void:
	## Ledges of the same beds breaking out of the bank, and roots come down over it.
	rng.seed = hash("cave_road") + n
	kit.rng.seed = rng.seed
	var mid: Array = s["middle"]
	var xf := _stand_at(mid[0], mid[1])
	var stone: SurfaceTool = kit.begin()
	var bark: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	for l: Array in s["ledges"]:
		_ledge(stone, leaves, l, mid)
	for r: Array in s["roots"]:
		_root_fan(bark, r, mid)
	var parts := [[stone, limestone()], [bark, kit.dead_mat()], [leaves, _fern_mat()]]
	_show(holder, "CaveRoad%d" % n, parts, xf, false)


func _edge_near(x: float, y: float) -> Array:
	## The nearest point of the floor's edge, and the way out of the floor there.
	var p := Vector2(x, y)
	var out := Vector2.UP
	for i in range(8):
		out = Vector2(
			b.lerp_field(b.sd_walk, p.x + 0.8, p.y) - b.lerp_field(b.sd_walk, p.x - 0.8, p.y),
			b.lerp_field(b.sd_walk, p.x, p.y + 0.8) - b.lerp_field(b.sd_walk, p.x, p.y - 0.8)
		)
		out = out.normalized()
		p -= out * float(b.lerp_field(b.sd_walk, p.x, p.y)) * 0.8
	return [p, out]


func _ledge(st: SurfaceTool, leaves: SurfaceTool, l: Array, mid: Array) -> void:
	## [x, y, length, height, beds, light]: near which point of the road's edge, how big.
	var edge := _edge_near(l[0], l[1])
	var p: Vector2 = edge[0]
	var out: Vector2 = edge[1]
	var along := out.orthogonal()
	var base: float = b.h_at(mid[0], mid[1])
	var thick := float(l[3]) / int(l[4])
	for j in range(int(l[4])):
		var long := float(l[2]) * lerpf(1.0, 0.6, float(j) / int(l[4]))
		var x := -long * 0.5 + rng.randf_range(-0.3, 0.3)
		while x < long * 0.5 - 0.4:
			var to := x + minf(rng.randf_range(1.3, 2.4), long * 0.5 - x + 0.1)
			# Each bed stands further back than the one it lies on, and the ends run into
			# the bank.
			var ends := 0.6 * pow((x + to) / long, 2.0)
			var back := 0.38 * j - 0.4 + ends + rng.randf_range(-0.08, 0.08)
			var ring := []
			for q: Vector2 in _outline(x, to, func(_x: float) -> float: return -back, -back - 1.5):
				var w := p + along * q.x - out * q.y
				ring.append(Vector2(w.x - mid[0], mid[1] - w.y))
			var lip := p + along * (x + to) * 0.5 + out * back
			# The foot follows the road; the top of a bed is level.
			var low := float(b.h_at(lip.x, lip.y)) - base if j == 0 else 0.0
			low += float(b.h_at(p.x, p.y)) - base if j > 0 else 0.0
			var look := {"tone": rng.randf_range(0.66, 0.84) * float(l[5]), "rough": 0.1}
			look["moss"] = rng.randf_range(0.2, 0.4)
			var top := low + thick * (j + 1)
			_bed(st, ring, low + thick * j - (0.4 if j == 0 else 0.03), top, look)
			if rng.randf() < 0.5:
				var road := Vector3(-out.x, 0, out.y)
				var at := Vector3(lip.x - mid[0], top - 0.05, mid[1] - lip.y)
				_fern(leaves, at - road * 0.2, rng.randf_range(0.35, 0.6), road * 0.6, 6)
			x = to + 0.04


func _root_fan(st: SurfaceTool, r: Array, mid: Array) -> void:
	## [x, y, roots, reach, thickness]: out of the lip of the bank, down it and into the road.
	var edge := _edge_near(r[0], r[1])
	var p: Vector2 = edge[0]
	var out: Vector2 = edge[1]
	var along := out.orthogonal()
	var base: float = b.h_at(mid[0], mid[1])
	var lay := func(at: Vector2, up: float) -> Vector3:
		return Vector3(at.x - mid[0], b.h_at(at.x, at.y) - base + up, mid[1] - at.y)
	var count := int(r[2])
	for k in range(count):
		var spread := (float(k) / maxf(count - 1, 1) - 0.5) * 2.0
		var thick := float(r[4]) * rng.randf_range(0.6, 1.0) * (1.0 - 0.3 * absf(spread))
		var far := float(r[3]) * rng.randf_range(0.6, 1.1)
		var pts := []
		var radii := []
		for i in range(8):
			var t := i / 7.0
			var fan := spread * (0.25 + 1.5 * t) + 0.22 * sin(t * 6.0 + k * 2.1)
			var at := p + out * lerpf(1.7, -far, t) + along * fan * float(r[3]) * 0.8
			var width := thick * lerpf(1.0, 0.28, t)
			# On the road it lies sunk to its back; on the bank it stands clear.
			pts.append(lay.call(at, lerpf(width + 0.25, -width * 0.3, smoothstep(0.3, 0.62, t))))
			radii.append(width)
		kit.tube(st, pts, radii, {"moss": 0.5, "moss_end": 0.2, "sides": 6, "shade": 0.8})
		if k % 2 == 0:
			var from: Vector3 = pts[4]
			var flat := Vector2(from.x + mid[0], mid[1] - from.z)
			var side := flat - out * 0.7 + along * rng.randf_range(-0.9, 0.9)
			var thin := float(radii[4])
			var ends := [from, lay.call(flat.lerp(side, 0.5), 0.0), lay.call(side, -0.02)]
			kit.tube(
				st,
				ends,
				[thin * 0.7, thin * 0.5, thin * 0.15],
				{"moss": 0.2, "sides": 5, "shade": 0.75}
			)

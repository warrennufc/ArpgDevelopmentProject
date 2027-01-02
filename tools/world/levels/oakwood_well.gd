extends RefCounted
## Doirewood: the round of the holy well (World & Levels tool, not shipped): the rag
## tree, the well with its bench, the pilgrims' stations, and the pattern, the ring
## path worn round them, with what pilgrims left there and what the Kern robbed.
## Hand-placed things are listed under "well_round" in the layout; the landmarks call
## rag_tree(), holy_well() and station() from oakwood_landmarks.gd. Story PROPOSED.
##
## References: clootie trees at Irish holy wells (rags in layers, the old ones rotted
## dark); wind-flagged hawthorns on the Burren, all their crown to one side, and old
## fruit trees held up on forked poles; the penitential beds of Glencolmcille and Lough
## Derg (heaped stones with cross slabs, a path worn round them by bare feet); crutches
## left at wells by people who walked home. Original work.

## Where the well-house stands from the middle of the holy well.
const WELL_HOUSE := Vector3(1.7, 0.0, -2.3)
const HAWTHORN := {
	"dark_color": Color(0.17, 0.15, 0.137),
	"light_color": Color(0.56, 0.505, 0.445),
	"moss_dark": Color(0.1, 0.115, 0.06),
	"moss_light": Color(0.27, 0.29, 0.14),
	"grain": Vector2(17.0, 2.4),
	"moss_on_top": 0.6
}
## Rags by age: rotted, faded, and tied on this year. Linen, weld, madder, woad; linear
## light, as vertex colours are.
const ROTTED := [Color(0.045, 0.04, 0.032), Color(0.045, 0.02, 0.018), Color(0.02, 0.026, 0.034)]
const FADED := [
	Color(0.15, 0.135, 0.105),
	Color(0.15, 0.11, 0.045),
	Color(0.12, 0.034, 0.028),
	Color(0.038, 0.055, 0.09)
]
const FRESH := [
	Color(0.52, 0.48, 0.39),
	Color(0.42, 0.32, 0.15),
	Color(0.33, 0.1, 0.075),
	Color(0.14, 0.21, 0.3)
]
const CUSHION := {
	"dark_color": Color(0.24, 0.238, 0.24),
	"light_color": Color(0.38, 0.375, 0.37),
	"moss_dark": Color(0.13, 0.155, 0.08),
	"moss_light": Color(0.255, 0.285, 0.15),
	"grain": Vector2(8.0, 7.9),
	"moss_on_top": 1.0
}
## Ash and oak that hands have worn and weather has silvered.
const WORN_WOOD := {
	"dark_color": Color(0.36, 0.315, 0.27),
	"light_color": Color(0.68, 0.62, 0.53),
	"grain": Vector2(16.0, 1.2)
}
const MOSS := Color(0.1, 1.5, 0.0, 0.1)
const CLAY := Color(0.0, 0.0, 1.3, 0.2)
const LEAVES := Color(1.5, 0.15, 0.0, 0.12)
## The fixed camera's frame on the ground: toward the right of the screen, and up it.
const RIGHT := Vector3(0.70711, 0.0, -0.70711)
const BACK := Vector3(-0.70711, 0.0, -0.70711)

var b: Object
var wood: RefCounted
var kit: RefCounted
## oakwood_road.gd, which cuts and lays the stones.
var lay: RefCounted
var place: Dictionary
var rng := RandomNumberGenerator.new()
var grain := FastNoiseLite.new()
## The middle of the worn ring as a closed line of plan points.
var ring: Array[Vector2] = []
## The hero's way through, which stays plain and open.
var way: Array[Vector2] = []


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	wood = dresser
	kit = dresser.kit
	lay = dresser.road
	place = b.z["well_round"]
	grain.seed = 41
	grain.frequency = 0.3
	grain.fractal_octaves = 2


func build(holder: Node) -> void:
	_reseed(hash("well_round"))
	ring = _ring_line()
	for p: Array in place["way"]:
		way.append(Vector2(p[0], p[1]))
	var mid: Array = place["pattern"]["centre"]
	var origin: Vector3 = b.w3(mid[0], mid[1], _ground(mid[0], mid[1]))
	_show(holder, "WellTurf", _turf(origin), origin)
	_show(holder, "WellLitter", _small_things(origin), origin)
	var at: Array = place["cart"]["pos"]
	var stands := Transform3D(Basis(), b.w3(at[0], at[1], _ground(at[0], at[1])))
	var cart: Node = b._prop_body(holder, "WellCart", _cart(), stands, b._cyl(1.0, 1.0))
	for c: Array in place["cart"]["beside"]:
		var cs := CollisionShape3D.new()
		cs.shape = b._cyl(c[2], 1.0)
		cs.position = _from(at, c)
		b.add(cart, cs, "Shape%d" % cart.get_child_count())
	var glow := OmniLight3D.new()
	var lamp: Array = place["tree_candles"]
	glow.position = b.w3(lamp[0], lamp[1], _ground(lamp[0], lamp[1]) + 1.9)
	glow.light_color = Color(1.0, 0.66, 0.36)
	glow.light_energy = 2.8
	glow.omni_range = 7.0
	glow.set_meta("why", "pilgrims' candles at the foot of the rag tree")
	b.add(holder, glow, "RagTreeCandles")


# --- the rag tree -----------------------------------------------------------


func rag_tree() -> Array:
	## An ancient hawthorn, its two stems wrung round each other and the whole crown
	## thrown to one side by the wind, held up on forked poles, black with old rags low
	## down and pale with new ones at the tips.
	_reseed(7702)
	var elk: RefCounted = wood.marks.elk
	elk.rng.seed = rng.seed
	var bark: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var pale: SurfaceTool = kit.begin()
	var bones: Dictionary = place["tree_bones"]
	var main := _line(bones["main"])
	var second := _line(bones["second"])
	elk._skin(
		bark, elk._rings(main, [0.56, 0.36, 0.32, 0.29, 0.26, 0.21, 0.16], 0.26), elk._mossy(0.5)
	)
	elk._skin(
		bark, elk._rings(second, [0.46, 0.29, 0.25, 0.23, 0.2, 0.16, 0.12], 0.26), elk._mossy(0.5)
	)
	for k in range(7):  # roots like knuckles, staying near the foot
		var a := TAU * k / 7.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out * rng.randf_range(0.7, 1.15) + Vector3(-0.12, -0.05, -0.02)
		kit.tube(
			bark,
			[out * 0.2 + Vector3.UP * 0.42, out * 0.46 + Vector3.UP * 0.12, foot],
			[0.16, 0.11, 0.03],
			{"moss": 0.55, "sides": 6}
		)
	var hooks := []
	for bough: Dictionary in bones["boughs"]:
		var from: Vector3 = {"main": main, "second": second}[bough["stem"]][int(bough["at"])]
		_bough(bark, leaves, [from] + (bough["points"] as Array), bough["r"], hooks)
	_hang_rags(cloth, hooks)
	_bind_stems(cloth, main, second)
	var solid := [[b._cyl(0.28, 2.0), _spot(-0.36, 1.0, 0.12)]]
	for p: Array in place["tree_props"]:
		_forked_pole(pale, _from(place["tree"], p), p[2])
		solid.append([b._cyl(0.16, 2.0), _from(place["tree"], p) + Vector3.UP])
	return [
		[
			[bark, kit.solid_mat("hawthorn_bark", HAWTHORN)],
			[leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)],
			[cloth, kit.cloth_mat()],
			[pale, kit.solid_mat("worn_wood", WORN_WOOD)]
		],
		b._cyl(0.3, 2.0),
		Vector3(0, 1.0, 0),
		solid
	]


func _from(at: Array, p: Array) -> Vector3:
	## Plan point p on the ground, as seen from plan point at on the ground.
	return b.w3(p[0], p[1], _ground(p[0], p[1])) - b.w3(at[0], at[1], _ground(at[0], at[1]))


func _spot(right: float, up: float, back: float) -> Vector3:
	return RIGHT * right + BACK * back + Vector3.UP * up


func _line(points: Array) -> Array:
	## Points given as the camera sees them [right, up, back], as Vector3s.
	var out := []
	for p: Variant in points:
		out.append(p if p is Vector3 else _spot(p[0], p[1], p[2]))
	return out


func _bough(bark: SurfaceTool, leaves: SurfaceTool, points: Array, r: float, hooks: Array) -> void:
	## One long crooked limb and its twigs, all combed the way the wind goes.
	var rough := _line(points)
	var pts := [rough[0]]
	for i in range(rough.size() - 1):  # elbows, as a hawthorn grows
		pts.append((rough[i] as Vector3).lerp(rough[i + 1], 0.5) + _jog(0.16))
		pts.append((rough[i + 1] as Vector3) + _jog(0.07))
	var radii := []
	for i in range(pts.size()):
		radii.append(r * lerpf(1.0, 0.22, float(i) / (pts.size() - 1)))
	kit.tube(bark, pts, radii, {"moss": 0.45, "moss_end": 0.05, "sides": 6})
	for i in range(2, pts.size()):
		for k in range(5 if i > 3 else 2):
			var at: Vector3 = (pts[i - 1] as Vector3).lerp(pts[i], rng.randf())
			var toward := (
				RIGHT * rng.randf_range(-1.1, 0.25)
				+ BACK * rng.randf_range(-0.55, 0.9)
				+ Vector3.UP * rng.randf_range(-0.1, 0.75)
			)
			_twig(
				[bark, leaves],
				at,
				toward.normalized(),
				rng.randf_range(0.7, 1.45),
				Vector2(r * 0.3, 1),
				hooks
			)
	_twig(
		[bark, leaves], pts[-1], _spot(-1, 0.1, 0.3).normalized(), 1.0, Vector2(r * 0.25, 1), hooks
	)


func _twig(
	st: Array, from: Vector3, toward: Vector3, long: float, thick: Vector2, hooks: Array
) -> void:
	var pts := [from]
	var d := toward
	for i in range(3):
		# The wind bends it over and its own age bends it down.
		d = (d + _spot(-0.28, -0.1, 0.06) + _jog(0.45)).normalized()
		pts.append((pts[-1] as Vector3) + d * long / 3.0)
	var thin := maxf(thick.x, 0.012)
	kit.tube(
		st[0], pts, [thin, thin * 0.8, thin * 0.6, thin * 0.3], {"sides": 4 if thick.y > 0.0 else 3}
	)
	for i in range(1, 4):
		hooks.append(pts[i])
	if thick.y > 0.0:
		for k in range(2):
			var turn := (d + _jog(0.9)).normalized()
			_twig(st, pts[1 + k], turn, long * 0.6, Vector2(thin * 0.6, 0), hooks)
	var size := rng.randf_range(0.6, 0.95)
	var up := (d + Vector3.UP * 0.25).normalized()
	var look := {"cell": kit.TWIGS, "w": size, "h": size, "tint": Color(0.2, 0.18, 0.165)}
	look["normal"] = (Vector3.UP + BACK * -0.5).normalized()
	kit.card(st[1], pts[2], up, up.cross(BACK + _jog(0.4)), look)
	if rng.randf() < 0.5:  # a few last leaves, dull as the wood's
		look["cell"] = kit.IVY
		look["w"] = size * 0.62
		look["h"] = size * 0.62
		look["tint"] = (kit.RUSSET[rng.randi() % 4] as Color).lerp(Color(0.22, 0.22, 0.12), 0.4)
		kit.card(st[1], pts[3] - up * size * 0.2, up, up.cross(BACK + _jog(0.5)), look)


func _hang_rags(cloth: SurfaceTool, hooks: Array) -> void:
	## New rags go where a hand can still find bare twig, out at the tips; inside them
	## hang the years before. Each tie keeps company with its own colour.
	for k in range(int(place["rags"])):
		var at: Vector3 = hooks[rng.randi() % hooks.size()]
		var age := clampf(at.dot(RIGHT) * -0.15 + rng.randf_range(-0.35, 0.3), 0.0, 1.0)
		var patch := grain.get_noise_2d(at.x * 2.6 + 31.0, at.z * 2.6) * 2.4 + 0.9
		var hue := clampi(roundi(patch + rng.randf_range(-0.9, 0.9)), 0, 3)
		for j in range(rng.randi_range(1, 4)):  # a family ties its strips in one knot
			var col: Color
			if age < 0.16:
				col = ROTTED[hue % 3]
			elif age < 0.42:
				col = FADED[hue]
			else:
				col = FRESH[hue]
			# Over his head, always.
			var long := minf(rng.randf_range(0.45, 1.05), at.y - 2.2)
			if long > 0.25:
				var half := rng.randf_range(0.028, 0.055)
				_rag(cloth, at + _jog(0.06), col * rng.randf_range(0.7, 1.2), long, half)


func _rag(st: SurfaceTool, at: Vector3, col: Color, long: float, half: float) -> void:
	## A torn strip: knotted at the top, streaming a little with the wind, ragged below.
	var a := rng.randf_range(-0.9, 0.9)
	var side := (RIGHT * cos(a) + BACK * sin(a)) * half
	var blow := RIGHT * -rng.randf_range(0.1, 0.5) * long + BACK * rng.randf_range(-0.05, 0.2)
	var face := (side.cross(Vector3.UP).normalized() + Vector3.UP * 0.5).normalized()
	if face.dot(BACK) > 0.0:
		face = (face - BACK * 2.0 * face.dot(BACK)).normalized()
	var wave := rng.randf() * TAU
	var last := [at - side * 0.8, at + side * 0.8]
	for i in range(1, 5):
		var t := i / 4.0
		var c := at + Vector3.DOWN * long * t + blow * t * t
		c += BACK * sin(t * 6.0 + wave) * half * 0.5
		var now := [c - side * (1.0 if i < 4 else 0.5), c + side * (1.0 if i < 4 else 0.9)]
		if i == 4:
			now[0] += Vector3.UP * long * 0.12
		for v: Vector3 in [last[0], last[1], now[1], last[0], now[1], now[0]]:
			st.set_color(col * (1.1 - 0.35 * t))
			st.set_uv(Vector2(v.x, v.y))
			st.set_normal(face)
			st.add_vertex(v)
		last = now


func _bind_stems(cloth: SurfaceTool, main: Array, second: Array) -> void:
	## Years of cloth wound round the stems as high as a child, a woman, a man can reach.
	for stem: Array in [[main, 0.33], [second, 0.27]]:
		for k in range(9):
			var t := rng.randf_range(1.2, 3.3)
			var i := int(t)
			var at: Vector3 = (stem[0][i] as Vector3).lerp(stem[0][i + 1], t - i)
			var along: Vector3 = ((stem[0][i + 1] as Vector3) - stem[0][i]).normalized()
			var turn := Basis(Quaternion(Vector3.UP, (along + _jog(0.25)).normalized()))
			var r: float = stem[1] * lerpf(1.0, 0.8, t / 3.0)
			var col: Color = (ROTTED + FADED)[rng.randi() % 7]
			var h := rng.randf_range(0.05, 0.1)
			kit.lathe(
				cloth,
				Transform3D(turn, at),
				[[0.0, r, col * 0.7], [h * 0.5, r * 1.06, col], [h, r, col * 0.8]],
				{"sides": 10}
			)
			for j in range(2):
				var out := RIGHT * rng.randf_range(-1.0, 1.0) - BACK * rng.randf_range(0.3, 1.0)
				var knot := at + out.normalized() * r * 1.05
				_rag(cloth, knot, col, rng.randf_range(0.25, 0.5), rng.randf_range(0.03, 0.06))


func _forked_pole(st: SurfaceTool, foot: Vector3, tall: float) -> void:
	## A forked ash pole set slantwise under a bough.
	var lean := _spot(0.25, 0.0, -0.1)
	var crotch := foot + Vector3.UP * (tall - 0.45) + lean
	var mid := foot.lerp(crotch, 0.5) + _jog(0.05)
	kit.tube(
		st, [foot - lean * 0.1 - Vector3.UP * 0.2, mid, crotch], [0.095, 0.08, 0.075], {"sides": 7}
	)
	for s: float in [-1.0, 1.0]:
		var tip := crotch + BACK * 0.24 * s + Vector3.UP * 0.6
		kit.tube(
			st,
			[crotch - Vector3.UP * 0.06, crotch + BACK * 0.2 * s + Vector3.UP * 0.2, tip],
			[0.07, 0.058, 0.04],
			{"sides": 6, "cap": true, "shade": 1.15}
		)


# --- the well ---------------------------------------------------------------


func holy_well(works: RefCounted, flame: Material) -> Array:
	## The pool in a round of dry stone: a low kerb to kneel at toward the camera, and
	## behind it the same wall grown to a bench, with capstones people have sat smooth.
	_reseed(7901)
	var st: SurfaceTool = kit.begin()
	var pale: SurfaceTool = kit.begin()
	var caps: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var glow: SurfaceTool = kit.begin()
	var sticks: SurfaceTool = kit.begin()
	for course in range(3):
		for k in range(19):
			var a := TAU * (k + 0.5 * (course % 2)) / 19.0
			var out := Vector3(cos(a), 0, sin(a))
			var front := -out.dot(BACK)  # 1 toward the camera
			if course > 0 and front > 0.1:
				continue
			var at := out * (1.83 - course * 0.02) + Vector3.UP * (0.08 + course * 0.16)
			var size := Vector3(0.6, 0.17, 0.46) * rng.randf_range(0.9, 1.08)
			_set_stone(st, at, out, 0.05, size, 0.3 * rng.randf(), rng.randf_range(0.9, 1.5))
	var at_candle := RIGHT * 0.8 + BACK * 1.62
	for k in range(3):  # on the bench, for the water to double
		_candle(pale, glow, at_candle + RIGHT * 0.13 * (k - 1) + Vector3.UP * 0.62, 0.16 - 0.04 * k)
	for k in range(13):
		var out := BACK.rotated(Vector3.UP, TAU * (6 - k) / 19.0)
		if k == 9:
			continue  # one capstone has gone into the water
		var at := out * 1.84 + Vector3.UP * (0.56 if k > 1 and k < 11 else 0.4)
		_set_stone(caps, at, out, 0.04, Vector3(0.66, 0.12, 0.64), 0.3, rng.randf_range(1.05, 1.45))
	for k in range(6):  # kneeling flags, hollowed by knees
		var at := BACK.rotated(Vector3.UP, PI + (k - 2.5) * 0.27) * (2.35 + 0.12 * (k % 2))
		_set_stone(caps, at, at, 0.03, Vector3(0.58, 0.1, 0.62), 0.25, 1.1 + 0.06 * k)
	var head := Transform3D(Basis(Vector3.UP, PI * 0.25 - 0.1), BACK * 2.0 - RIGHT * 0.3)
	wood.marks.cross_stone(
		pale, head.rotated_local(Vector3.RIGHT, -0.12), Vector3(0.72, 1.35, 0.2), 0.9, 0.3
	)
	# The bullaun, a boulder a third in the ground, packed round with small stones.
	kit.rock(caps, Vector3(2.7, 0.1, 1.0), Vector3(0.78, 0.6, 0.68), 0.2, 64, 1.6)
	kit.rock(st, Vector3(2.7, 0.58, 1.0), Vector3(0.22, 0.05, 0.22), 0.0, 62, 0.35)
	for k in range(9):
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 9.0 + rng.randf_range(-0.2, 0.2))
		var at := Vector3(2.7, 0.04, 1.0) + out * Vector3(0.7, 0, 0.62)
		var size := Vector3(0.36, 0.26, 0.26) * (rng.randf_range(0.8, 1.1) - 0.35 * out.dot(BACK))
		_set_stone(caps, at, out, 0.2, size, 0.4, 1.4)
	for k in range(16):  # white pebbles, one for each round walked
		var a := rng.randf_range(0.2, 1.4) if k % 2 else rng.randf_range(2.6, 4.6)
		var high := 0.19 if k % 2 else 0.64
		var at := Vector3(cos(a) * 1.85, high, sin(a) * 1.85)
		kit.rock(pale, at, Vector3(0.065, 0.045, 0.06), -1.0, rng.randi(), 1.5, 6)
	for k in range(7):
		var at := head.origin + RIGHT * rng.randf_range(-0.3, 0.3) + BACK * -0.16
		_rag(cloth, at + Vector3.UP * 0.86, FRESH[k % 4], rng.randf_range(0.3, 0.6), 0.05)
	works.rng.seed = rng.seed
	works.well_house(st, glow, WELL_HOUSE)
	_left_at_the_house(sticks, cloth, pale, glow)
	return [
		[
			[st, kit.stone_mat()],
			[pale, kit.pale_stone_mat()],
			[caps, _flag_mat()],
			[cloth, kit.cloth_mat()],
			[sticks, kit.solid_mat("worn_wood", WORN_WOOD)],
			[glow, flame],
			[_water(), _water_mat()]
		],
		b._cyl(2.1, 0.8),
		Vector3(0, 0.4, 0),
		[[b._cyl(1.3, 2.0), WELL_HOUSE + Vector3(0, 1.0, 0)]]
	]


func _water() -> SurfaceTool:
	## The pool stands brim full: one dark disc that holds the last of the dusk, with the
	## bench candles drawn down it. Painted, as the camera never moves round it.
	const RINGS := 22
	const SPOKES := 56
	var st: SurfaceTool = kit.begin()
	for i in range(RINGS):
		for k in range(SPOKES):
			for corner: int in [0, 3, 1, 0, 2, 3]:
				var c := Vector2i(corner % 2, corner / 2)
				var far := 1.74 * (i + c.x) / RINGS
				var a := TAU * (k + c.y) / SPOKES
				var p := Vector2(cos(a), sin(a)) * far  # right, and up the screen
				var ripple := grain.get_noise_2d(p.x * 2.0, p.y * 14.0)
				var col := Color(0.008, 0.03, 0.038).lerp(Color(0.004, 0.012, 0.016), far / 1.74)
				var sky := Vector2((p.x + 0.4) / 1.15, (p.y + 0.3) / 0.85).length() + ripple * 0.7
				var dusk := Color(0.05, 0.09, 0.115).lerp(Color(0.13, 0.115, 0.14), 0.5 - p.y / 2)
				col = col.lerp(dusk, 0.85 * smoothstep(1.05, 0.55, sky))
				var wide := 0.1 + 0.07 * (1.3 - p.y)
				var streak := smoothstep(wide, wide * 0.3, absf(p.x - 0.8 + ripple * 0.12))
				streak *= smoothstep(-0.9, 0.9, p.y + ripple * 1.2)
				col = col.lerp(Color(0.7, 0.27, 0.07), streak)
				st.set_color(col)
				st.set_normal(Vector3.UP)
				st.add_vertex(_spot(p.x, 0.1, p.y))
	return st


func _water_mat() -> Material:
	var m := b.mat("well_water", Color.WHITE, 0.2) as StandardMaterial3D
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _left_at_the_house(
	sticks: SurfaceTool, cloth: SurfaceTool, pale: SurfaceTool, glow: SurfaceTool
) -> void:
	## Crutches nobody needed any more, cups, and tallow ends on the flags at its mouth.
	for c: Array in [[0.95, 1.5, 0.12], [1.15, 1.62, -0.1], [1.42, 1.5, 0.05], [-1.0, 1.55, -0.1]]:
		var a := PI * 0.25 + float(c[0])
		var out := Vector3(cos(a), 0, sin(a))
		var along := out.cross(Vector3.UP)
		var foot := WELL_HOUSE + out * 1.52
		var top: Vector3 = WELL_HOUSE + out * 0.98 + Vector3.UP * float(c[1]) + along * float(c[2])
		_crutch(sticks, foot, top, along)
		_rag(cloth, foot.lerp(top, 0.8) + out * 0.05, FRESH[rng.randi() % 4], 0.35, 0.04)
	for k in range(5):
		var at := WELL_HOUSE - BACK.rotated(Vector3.UP, (k - 2) * 0.3) * 1.5
		_set_stone(pale, at, at - WELL_HOUSE, 0.03, Vector3(0.5, 0.14, 0.5), 0.2, 0.7)
	for k in range(9):
		var at := (
			WELL_HOUSE
			- BACK.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * rng.randf_range(1.4, 1.75)
		)
		if k < 4:
			wood.marks.cup(sticks, at + Vector3.UP * 0.08, k == 3)
		else:
			_candle(pale, glow, at + Vector3.UP * 0.07, rng.randf_range(0.08, 0.2))


func _crutch(st: SurfaceTool, foot: Vector3, top: Vector3, along: Vector3) -> void:
	kit.tube(st, [foot, top], [0.034, 0.03], {"sides": 5, "shade": 0.8})
	var arm := along.normalized() * 0.2
	var sag := Vector3.UP * 0.05
	kit.tube(
		st, [top - arm + sag, top, top + arm + sag], [0.035, 0.05, 0.035], {"sides": 5, "cap": true}
	)
	var grip := foot.lerp(top, 0.62)
	kit.tube(st, [grip, grip + arm * 0.75], [0.026, 0.022], {"sides": 4, "cap": true})


func _candle(pale: SurfaceTool, glow: SurfaceTool, at: Vector3, tall: float) -> void:
	kit.rock(pale, at + Vector3.UP * tall * 0.5, Vector3(0.05, tall, 0.05), -1.0, 5, 1.6, 6)
	var tip := at + Vector3.UP * (tall * 1.4 + 0.06)
	kit.rock(glow, tip, Vector3(0.03, 0.075, 0.03), 0.0, rng.randi(), 1.0, 5)


# --- the stations -----------------------------------------------------------


func station(ruined: bool) -> Array:
	## A penitential bed: a knee-high heap of field stones, each carried there by a
	## pilgrim, and a slab with a ringed cross standing out of it. The ruined one has
	## been kicked apart and its slab lies broken on the spill. PROPOSED for Story.
	_reseed(7801 + int(ruined))
	var st: SurfaceTool = kit.begin()
	var slab: SurfaceTool = kit.begin()
	for layer in range(5):
		var reach := 1.02 - layer * 0.2
		var n := maxi(roundi(TAU * reach / 0.4), 1)
		for k in range(n):
			var a := TAU * (k + 0.5 * (layer % 2)) / n + rng.randf_range(-0.1, 0.1)
			var out := Vector3(cos(a), 0, sin(a))
			if ruined and (layer > 2 or out.dot(-BACK) > 0.55 - 0.25 * layer):
				continue
			_set_stone(
				st,
				out * reach + Vector3.UP * (0.07 + layer * 0.14),
				out,
				0.16,
				Vector3(0.44, 0.19, 0.36) * rng.randf_range(0.8, 1.2),
				(0.32 if ruined else 0.1) + 0.12 * rng.randf(),
				rng.randf_range(1.15, 1.6)
			)
	var face := Basis(Vector3.UP, PI * 0.25 + 0.08)
	if not ruined:
		var up := Transform3D(face * Basis(Vector3.RIGHT, -0.14), BACK * 0.25 + Vector3.UP * 0.3)
		wood.marks.cross_stone(slab, up, Vector3(0.74, 1.2, 0.17), 1.05, 0.12)
		for k in range(14):
			var at := _spot(rng.randf_range(-0.75, 0.75), 0.0, rng.randf_range(-0.95, -0.35))
			at.y = 0.2 + 0.7 * (1.0 - at.length())
			kit.rock(st, at, Vector3(0.07, 0.05, 0.065), -1.0, rng.randi(), 1.5, 6)
	else:
		for k in range(7):  # a few stones, toward whoever pulled it down
			var at := _spot(rng.randf_range(-1.3, 1.3), 0.05, -rng.randf_range(1.0, 1.7))
			var size := Vector3(0.4, 0.17, 0.3) * rng.randf_range(0.6, 1.15)
			_set_stone(st, at, _jog(1.0), 0.25, size, 0.3 * rng.randf(), rng.randf_range(0.9, 1.3))
		# The slab, snapped off its foot and propped against the heap; the foot by it.
		var leans := face * Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, -0.38)
		var at_foot := _spot(0.1, -0.06, -0.8)
		wood.marks.cross_stone(
			slab, Transform3D(leans, at_foot), Vector3(0.86, 1.35, 0.18), 1.1, 0.1
		)
		var foot := Transform3D(face * Basis(Vector3.BACK, 1.3), _spot(-1.0, 0.1, -0.95))
		lay.block(slab, foot, Vector3(0.2, 0.55, 0.5), 0.1, 0.9)
	return [
		[[st, _flag_mat()], [slab, kit.pale_stone_mat()]], b._cyl(1.05, 0.5), Vector3(0, 0.25, 0)
	]


func _flag_mat() -> Material:
	return kit.solid_mat("road_flag", lay.FLAG)


# --- the robbed handcart ----------------------------------------------------


func _cart() -> Mesh:
	## A pilgrims' handcart tipped on its tail, shafts in the air and one wheel gone, and
	## the one great bundle it carried, dumped. PROPOSED for Story: the Kern robbed them.
	_reseed(7601)
	var works: RefCounted = wood.marks.works
	works.rng.seed = rng.seed
	var timber: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var turn := Basis(Vector3.UP, float(place["cart"]["yaw"]))
	# x runs along it to the shafts. It has sunk away from the camera, where the wheel went.
	var tipped := Basis(Vector3.BACK, 0.62) * Basis(Vector3.RIGHT, -0.16)
	var xf := Transform3D((turn * tipped).scaled_local(Vector3.ONE * 1.2), Vector3(0, 0.74, 0))
	var bed := func(at: Vector3, size: Vector3, light: float) -> void:
		var spin := Basis(Vector3.UP, rng.randf_range(-0.02, 0.02))
		if size.x > size.z:  # works._timber runs its grain along z
			spin = spin * Basis(Vector3.UP, PI * 0.5)
			size = Vector3(size.z, size.y, size.x)
		works._timber(timber, xf * Transform3D(spin, at), size, 0.12, light)
	for k in range(5):  # floor boards, one stove in
		if k != 3:
			bed.call(Vector3(0, 0, -0.4 + k * 0.2), Vector3(1.55, 0.04, 0.185), 1.0 + 0.1 * (k % 2))
	for side: float in [-1.0, 1.0]:
		for k in range(2):
			bed.call(Vector3(0, 0.13 + k * 0.17, side * 0.49), Vector3(1.6, 0.13, 0.04), 1.6)
		for x: float in [-0.72, 0.0, 0.72]:
			bed.call(Vector3(x, 0.17, side * 0.53), Vector3(0.07, 0.42, 0.06), 0.8)
		bed.call(Vector3(1.2, -0.06, side * 0.36), Vector3(1.25, 0.07, 0.07), 1.2)  # shafts
	for x: float in [-0.78, 0.78]:
		bed.call(Vector3(x, 0.16, 0), Vector3(0.04, 0.28, 0.94), 1.05)
	bed.call(Vector3(1.72, -0.06, 0), Vector3(0.06, 0.06, 0.95), 1.2)
	kit.tube(timber, [xf * Vector3(0, -0.1, -0.7), xf * Vector3(0, -0.1, 0.8)], [0.06, 0.06], {})
	_wheel(timber, xf * Transform3D(Basis(), Vector3(0, -0.1, 0.72)))
	var bundle: Array = place["cart"]["bundle"]
	var lies := Basis(Vector3.UP, bundle[3]) * Basis(Vector3.BACK, 1.45)
	var rows := []
	var shape := [0.0, 0.25, 0.5, 0.06, 0.48, 0.8, 0.45, 0.58, 1.0, 0.5, 0.46, 0.3, 0.6, 0.46, 0.3]
	shape += [0.65, 0.58, 1.05, 1.1, 0.54, 1.0, 1.15, 0.43, 0.3, 1.25, 0.42, 0.3, 1.3, 0.5, 1.0]
	shape += [1.6, 0.34, 0.9, 1.72, 0.14, 0.4, 1.95, 0.32, 1.1]
	for i in range(0, shape.size(), 3):
		var col: Color = FADED[0].lerp(FADED[2], 0.25) * float(shape[i + 2])
		rows.append([shape[i] * bundle[2], shape[i + 1] * bundle[2], col])
	var lies_at := Transform3D(lies, _from(place["cart"]["pos"], bundle) + Vector3.UP * 0.36)
	lies_at = lies_at.translated(lies.y * -0.6)
	kit.lathe(cloth, lies_at, rows, {"sides": 24, "folds": 5, "fold": 0.14, "rough": 0.7})
	var worn := kit.solid_mat("worn_wood", WORN_WOOD) as Material
	return kit.save([[timber, worn], [cloth, kit.cloth_mat()]], "well_cart")


func _wheel(st: SurfaceTool, xf: Transform3D) -> void:
	## Seven spokes in a rim pinned from short felloes; x and y lie in its plane.
	const R := 0.47
	var rim := []
	var radii := []
	for k in range(25):
		var a := TAU * k / 24.0
		rim.append(xf * Vector3(cos(a) * R, sin(a) * R, 0))
		radii.append(0.06)
	kit.tube(st, rim, radii, {"sides": 5, "shade": 1.9})
	for k in range(7):
		var out := Vector3(cos(TAU * k / 7.0), sin(TAU * k / 7.0), 0)
		kit.tube(st, [xf * (out * 0.06), xf * (out * R)], [0.038, 0.03], {"sides": 4, "shade": 1.1})
	kit.tube(
		st,
		[xf * Vector3(0, 0, -0.12), xf * Vector3(0, 0, 0.12)],
		[0.095, 0.085],
		{"sides": 8, "cap": true}
	)


# --- the ground -------------------------------------------------------------


func _ring_line() -> Array[Vector2]:
	## The pattern's middle line, from the layout's [degrees, metres from the centre].
	var table: Array = place["pattern"]["reach"]
	var c: Array = place["pattern"]["centre"]
	var out: Array[Vector2] = []
	for i in range(table.size()):
		var here: Array = table[i]
		var next: Array = table[(i + 1) % table.size()]
		var to: float = float(next[0]) + (360.0 if i == table.size() - 1 else 0.0)
		for k in range(12):
			var t := k / 12.0
			var a := deg_to_rad(lerpf(here[0], to, t))
			var r := lerpf(here[1], next[1], smoothstep(0.0, 1.0, t))
			out.append(Vector2(c[0], c[1]) + Vector2(cos(a), sin(a)) * r)
	out.append(out[0])
	return out


func _off_line(p: Vector2, line: Array[Vector2]) -> float:
	var least := 99.0
	for i in range(line.size() - 1):
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		least = minf(least, q.distance_to(p))
	return least


func _ground(x: float, y: float) -> float:
	## The height of the drawn ground: the terrain's own two triangles to a metre.
	var xi := floori(x)
	var yi := floori(y)
	var fx := x - xi
	var fy := y - yi
	var low: float = b.height[b.idx(xi, yi)]
	var far: float = b.height[b.idx(xi + 1, yi + 1)]
	if fx >= fy:
		var side: float = b.height[b.idx(xi + 1, yi)]
		return low + (side - low) * fx + (far - side) * fy
	var up: float = b.height[b.idx(xi, yi + 1)]
	return low + (up - low) * fy + (far - up) * fx


func _turf(origin: Vector3) -> Mesh:
	## A second skin on the clearing in the ground's own material: the ring trodden bare,
	## moss along it, leaves blown against the rim. Where it changes nothing it isn't there.
	const CUTS := 3
	var st: SurfaceTool = kit.begin()
	var from := Vector2i(67, 91)
	var size := Vector2i(33, 29)
	var looks := {}
	for j in range(size.y * CUTS + 1):
		for i in range(size.x * CUTS + 1):
			var p := Vector2(from) + Vector2(i, j) / CUTS
			looks[Vector2i(i, j)] = _look(p)
	for j in range(size.y * CUTS):
		for i in range(size.x * CUTS):
			var quad := [
				Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)
			]
			if not quad.any(func(q: Vector2i) -> bool: return looks[q][2] > 0.02):
				continue
			for k: int in [0, 2, 1, 0, 3, 2]:
				var q: Vector2i = quad[k]
				var p := Vector2(from) + Vector2(q) / CUTS
				st.set_color(looks[q][0])
				st.set_uv(p * 0.25)
				st.set_uv2(looks[q][1])
				# It rises out of the ground where it begins, so no edge shows.
				var up: float = lerpf(-0.01, 0.014, smoothstep(0.0, 0.15, looks[q][2]))
				st.add_vertex(b.w3(p.x, p.y, _ground(p.x, p.y) + up) - origin)
	st.index()
	st.generate_normals()
	return kit.save([[st, wood.road.bank_mat()]], "well_turf")


func _look(p: Vector2) -> Array:
	## [ground weights, sphagnum and shade, how far from the ground as it was].
	var xi := floori(p.x)
	var yi := floori(p.y)
	var f := p - Vector2(xi, yi)
	var col := Color(0, 0, 0, 0)
	var uv2 := Vector2.ZERO
	for k in range(4):
		var c := Vector2i(k % 2, k / 2)
		var share := absf(1.0 - c.x - f.x) * absf(1.0 - c.y - f.y)
		col += wood.terrain_color(b, xi + c.x, yi + c.y) * share
		uv2 += wood.terrain_uv2(b, xi + c.x, yi + c.y) * share
	var s: float = b.lerp_field(b.sd_walk, p.x, p.y)
	if s > 0.6 or b.lerp_field(b.sd_pool, p.x, p.y) < 0.7:
		return [col, uv2, 0.0]
	var n := grain.get_noise_2d(p.x, p.y)
	var fine := grain.get_noise_2d(p.x * 4.0 + 90.0, p.y * 4.0)
	var d := _off_line(p, ring)
	var quiet := lerpf(0.4, 1.0, smoothstep(0.9, 2.4, _off_line(p, way)))
	quiet *= smoothstep(0.6, 0.0, s) * smoothstep(0.7, 1.3, b.lerp_field(b.sd_pool, p.x, p.y))
	var half: float = place["pattern"]["width"] * 0.5
	var moss := smoothstep(half - 0.1, half + 0.35, d) * smoothstep(2.9, 1.1, d - n * 2.2)
	var drift := smoothstep(-2.6, -0.5, s + n * 2.6)
	for c: Array in place["moss_beds"]:
		moss = maxf(moss, _patch(p, c, n + fine))
	for c: Array in place["leaf_drifts"]:
		drift = maxf(drift, _patch(p, c, n + fine))
	moss *= smoothstep(half - 0.1, half + 0.3, d)
	drift *= smoothstep(half - 0.1, half + 0.5, d)
	var worn := smoothstep(half + 0.1, half - 0.3, d + fine * 0.25)
	var k := 0.0
	for layer: Array in [
		[moss, MOSS, place["moss_light"]],
		[drift, LEAVES, place["leaf_light"]],
		[worn, CLAY, place["path_light"]]
	]:
		var t: float = layer[0] * quiet
		col = col.lerp(layer[1], t)
		uv2.y = lerpf(uv2.y, layer[2], t)
		k = maxf(k, t)
	return [col, uv2, k]


func _patch(p: Vector2, c: Array, n: float) -> float:
	return smoothstep(1.0, 0.55, p.distance_to(Vector2(c[0], c[1])) / float(c[2]) + n * 0.5)


# --- what lies about --------------------------------------------------------


func _small_things(origin: Vector3) -> Mesh:
	var flags: SurfaceTool = kit.begin()
	var stones: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var roots: SurfaceTool = kit.begin()
	var sticks: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var glow: SurfaceTool = kit.begin()
	_lay_pattern(flags, origin)
	for c: Array in place["cushions"]:
		_cushions(stones, c, origin)
	for f: Array in place["root_fans"]:
		_root_fan(roots, f, origin)
	_drift_leaves(leaves, origin)
	_tufts(leaves, origin)
	_scrap_rags(cloth, origin)
	# The candles at the foot of the tree, on a slab black with tallow.
	var lamp: Array = place["tree_candles"]
	var at := _down(Vector2(lamp[0], lamp[1]), origin)
	for k in range(3):
		var xf: Transform3D = lay.facing(
			at + _spot(-0.45 + k * 0.45, 0.03, -0.08 * (k % 2)), BACK, 0.2
		)
		lay.block(flags, xf, Vector3(0.5, 0.16, 0.42), 0.3, 1.0)
	for k in range(9):
		var off := _spot(rng.randf_range(-0.6, 0.6), 0.1, rng.randf_range(-0.16, 0.16))
		if k > 4:  # the rest stand in the grass round it
			off = _spot(rng.randf_range(-1.3, 1.4), 0.0, rng.randf_range(-0.5, 0.45))
		_candle(flags, glow, at + off, rng.randf_range(0.07, 0.2))
	for p: Array in place["cups"]:
		wood.marks.cup(
			sticks, _down(Vector2(p[0], p[1]), origin) + Vector3.UP * 0.07, rng.randf() < 0.6
		)
	for p: Array in place["dropped_crutches"]:
		var foot := _down(Vector2(p[0], p[1]), origin) + Vector3.UP * 0.05
		var head := _down(Vector2(p[2], p[3]), origin) + Vector3.UP * 0.07
		_crutch(sticks, foot, head, (head - foot).cross(Vector3.UP))
	return kit.save(
		[
			[flags, _flag_mat()],
			[stones, kit.solid_mat("moss_cushion", CUSHION)],
			[leaves, kit.leaf_mat("raft_cards", 0.0, false, 0.5, 0.4)],
			[roots, kit.log_mat()],
			[sticks, kit.solid_mat("worn_wood", WORN_WOOD)],
			[cloth, kit.cloth_mat()],
			[glow, wood.marks._candle_mat()]
		],
		"well_litter"
	)


func _down(p: Vector2, origin: Vector3) -> Vector3:
	return b.w3(p.x, p.y, _ground(p.x, p.y)) - origin


func _lay_pattern(st: SurfaceTool, origin: Vector3) -> void:
	## Flat stones in the worn ring, a stride apart, a few robbed or sunk.
	var gone := 0.0
	var next := 0.0
	for i in range(ring.size() - 1):
		var a := ring[i]
		var c := ring[i + 1]
		gone += a.distance_to(c)
		if gone < next:
			continue
		next = gone + rng.randf_range(0.62, 0.9)
		var robbed := false
		for r: Array in place["pattern"]["robbed"]:
			robbed = robbed or a.distance_to(Vector2(r[0], r[1])) < float(r[2])
		if robbed or rng.randf() < 0.1 or b.field_at(b.sd_pool, a.x, a.y) < 0.9:
			continue
		var dir := (c - a).normalized()
		var p := a + dir.orthogonal() * rng.randf_range(-0.2, 0.2)
		_flat_stone(st, p, dir, rng.randf_range(0.3, 0.46), origin)
		if rng.randf() < 0.45:
			var side := dir.orthogonal() * (0.5 if rng.randf() < 0.5 else -0.5)
			_flat_stone(st, p + side + dir * 0.2, dir, rng.randf_range(0.14, 0.24), origin)


func _flat_stone(st: SurfaceTool, p: Vector2, dir: Vector2, r: float, origin: Vector3) -> void:
	var n := rng.randi_range(5, 8)
	var light := rng.randf_range(1.0, 1.3)
	var outer := []
	var inner := []
	for k in range(n):
		var a := TAU * (k + rng.randf_range(-0.28, 0.28)) / n
		var far := r * rng.randf_range(0.85, 1.12)
		var off := dir * cos(a) * far * 1.15 + dir.orthogonal() * sin(a) * far
		outer.append(_down(p + off, origin) + Vector3.UP * 0.018)
		inner.append(_down(p + off * 0.86, origin) + Vector3.UP * 0.045)
	var mid := _down(p, origin) + Vector3.UP * 0.05
	for k in range(n):
		var j := (k + 1) % n
		var edge: Vector3 = outer[k] + outer[j] - mid * 2.0
		lay.face(st, [mid, inner[k], inner[j], mid], Vector3.UP, 0.15, light)
		lay.face(st, [outer[k], outer[j], inner[j], inner[k]], Vector3.UP + edge, 0.5, light * 0.72)


func _cushions(st: SurfaceTool, c: Array, origin: Vector3) -> void:
	## Pillows of moss with a stone or two among them: [x, y, reach, how many].
	for k in range(int(c[3])):
		var at := _down(_about(c), origin)
		var r := rng.randf_range(0.1, 0.38)
		if k % 4 == 3:
			kit.rock(st, at, Vector3(r, r * 0.5, r * 0.8), 0.25, rng.randi(), 1.0, 8)
		else:
			var size := Vector3(r * 1.2, r * 0.38, r)
			kit.rock(st, at, size, 1.0, rng.randi(), rng.randf_range(0.8, 1.15), 9)


func _root_fan(st: SurfaceTool, f: Array, origin: Vector3) -> void:
	## Roots feeling their way out of the bank over the floor: [x, y, degrees, reach, count].
	for k in range(int(f[4])):
		var spread := (float(k) / maxf(float(f[4]) - 1.0, 1.0) - 0.5) * 1.7
		var a := deg_to_rad(f[2]) + spread + rng.randf_range(-0.12, 0.12)
		var long := float(f[3]) * rng.randf_range(0.6, 1.05)
		var r := rng.randf_range(0.06, 0.11)
		var p := Vector2(f[0], f[1]) + Vector2.from_angle(a + PI * 0.5) * spread * 0.5
		var pts := [_down(p - Vector2.from_angle(a) * 0.5, origin) + Vector3.UP * 0.06]
		var radii := [r * 1.25]
		for i in range(7):
			a += rng.randf_range(-0.42, 0.42)
			p += Vector2.from_angle(a) * long / 7.0
			var t := (i + 1) / 7.0
			# Mostly sunk: it shows as a back in the turf, and dives at its end.
			pts.append(_down(p, origin) + Vector3.UP * (r * 0.35 * (1.0 - t) - 0.02 * t))
			radii.append(r * lerpf(1.0, 0.25, t))
			if i == 2 or i == 4:
				var side := a + (0.8 if rng.randf() < 0.5 else -0.8)
				var q := p + Vector2.from_angle(side) * long * 0.22
				var tip := q + Vector2.from_angle(side - 0.4) * long * 0.18
				kit.tube(
					st,
					[pts[-1], _down(q, origin) + Vector3.UP * 0.01, _down(tip, origin)],
					[r * 0.6, r * 0.45, r * 0.15],
					{"moss": 0.35, "sides": 4, "shade": 1.8}
				)
		kit.tube(st, pts, radii, {"moss": 0.35, "moss_end": 0.1, "sides": 5, "shade": 1.8})


func _drift_leaves(st: SurfaceTool, origin: Vector3) -> void:
	## Oak leaves lying, thick against the rim and in the drifts, a few blown out over
	## the floor; almost none where the fight is.
	for k in range(int(place["fallen_leaves"])):
		var p := Vector2(rng.randf_range(67, 100), rng.randf_range(91, 119))
		var s: float = b.lerp_field(b.sd_walk, p.x, p.y)
		if s > 0.5 or b.lerp_field(b.sd_pool, p.x, p.y) < 0.9:
			continue
		var n := grain.get_noise_2d(p.x, p.y)
		var thick := 0.04 + smoothstep(-2.4, -0.3, s + n * 2.6)
		for c: Array in place["leaf_drifts"]:
			thick = maxf(thick, _patch(p, c, n))
		if _off_line(p, way) < 1.6 or _off_line(p, ring) < 0.6:
			thick *= 0.2
		if rng.randf() > thick:
			continue
		var along := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var size := rng.randf_range(0.4, 0.7)
		var look := {"cell": kit.OAK[k % 3] if k % 3 else kit.OAK_THIN, "w": size, "h": size}
		look["tint"] = (kit.RUSSET[rng.randi() % 4] as Color) * rng.randf_range(0.8, 1.25)
		look["normal"] = Vector3.UP
		var tilt := (along + Vector3.UP * rng.randf_range(0.0, 0.16)).normalized()
		kit.card(st, _down(p, origin) + Vector3.UP * 0.035, tilt, along.cross(Vector3.UP), look)


func _tufts(st: SurfaceTool, origin: Vector3) -> void:
	## Grass left standing along both edges of the ring, where no foot falls, and on the
	## moss beds.
	var spots: Array[Vector2] = []
	for i in range(ring.size() - 1):
		var dir := (ring[i + 1] - ring[i]).normalized().orthogonal()
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.5:
				spots.append(ring[i] + dir * side * rng.randf_range(0.7, 1.35))
	for c: Array in place["moss_beds"]:
		for k in range(int(float(c[2]) * 7.0)):
			spots.append(_about(c))
	for off: Array in [[2.0, -1.5], [3.4, -1.5], [2.7, -1.95], [3.5, -0.8]]:
		spots.append(Vector2(79.0 + off[0], 110.0 + off[1]))
	for p in spots:
		var wet: bool = b.lerp_field(b.sd_pool, p.x, p.y) < 0.9
		if wet or _off_line(p, way) < 1.5 or _off_line(p, ring) < 0.65:
			continue
		var at := _down(p, origin) + Vector3.DOWN * 0.03
		for k in range(3):
			var a := PI * k / 3.0 + rng.randf()
			var size := rng.randf_range(0.25, 0.46)
			var look := {"cell": kit.GRASS[k % 2], "w": size * 1.3, "h": size, "root": 0.5}
			look["tint"] = Color(0.24, 0.27, 0.13).lerp(Color(0.34, 0.31, 0.19), rng.randf())
			look["normal"] = Vector3.UP
			var up := (Vector3.UP + _jog(0.25)).normalized()
			kit.card(st, at, up, Vector3(cos(a), 0, sin(a)), look)


func _scrap_rags(st: SurfaceTool, origin: Vector3) -> void:
	## Rags the wind has had off the tree, flat on the turf: [x, y, reach, how many].
	for c: Array in place["blown_rags"]:
		for k in range(int(c[3])):
			var at := _down(_about(c), origin) + Vector3.UP * 0.035
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			var long := rng.randf_range(0.2, 0.42)
			var half := rng.randf_range(0.025, 0.045)
			var col: Color = (FADED + FRESH)[rng.randi() % 8] * 0.75
			for i: int in [0, 1, 2, 2, 1, 3, 2, 3, 4, 4, 3, 5]:  # two lengths, kinked
				var p := Vector3(i / 2 * long, 0.03 * (i / 2 % 2), half if i % 2 else -half)
				p.z += 0.06 * (i / 2 % 2)
				st.set_color(col)
				st.set_uv(Vector2.ZERO)
				st.set_normal(Vector3.UP)
				st.add_vertex(at + turn * p)


func _about(c: Array) -> Vector2:
	## Anywhere in the circle [x, y, radius].
	var off := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(c[2])
	return Vector2(c[0], c[1]) + off


# --- helpers ----------------------------------------------------------------


func _reseed(dice: int) -> void:
	rng.seed = dice
	kit.rng.seed = dice
	lay.rng.seed = dice


func _jog(far: float) -> Vector3:
	return (
		Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		* far
	)


func _set_stone(
	st: SurfaceTool,
	at: Vector3,
	out: Vector3,
	askew: float,
	size: Vector3,
	moss: float,
	light: float
) -> void:
	lay.block(st, lay.facing(at, out, askew), size, moss, light)


func _show(holder: Node, name: String, mesh: Mesh, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, name)

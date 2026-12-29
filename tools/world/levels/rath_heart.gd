extends "res://tools/world/levels/rath_hall.gd"
## The Queen's Rath's four great pieces (World & Levels tool, not shipped): the old
## kings' mound, the throne stair, her throne, and the Ember Heart in its cradle.
##
## References: the concept view docs/art/inspiration/2026-12-26-act4-queens-rath (a burst
## of long pale glass lit from its root, a smooth bronze ring, chains, a tall slatted
## throne); the inauguration mound and slab chair of the O'Neills at Tullaghoge, a grass
## dome with a stone kerb; the stepped approach between low cheek walls of late medieval
## halls. Original work.

const PILLAR := preload("res://tools/world/levels/hospice_stone.gd")
const FIELD := preload("res://tools/world/levels/field_kit.gd")
const STAR_GLASS := preload("res://assets/shaders/world/star_glass.gdshader")
## The binding ring: old bronze, dark until the ember lights it.
const RING := Color(0.1, 0.075, 0.045, 0.0)
const RING_EDGE := Color(0.23, 0.175, 0.095, 0.0)
const DAIS := Color(0.27, 0.255, 0.24, 0.0)
const OAK := Color(0.2, 0.13, 0.08, 0.0)
## A trace of the star's cold light: her Heart burns, the glass round it only answers.
const DIM_VEIN := Color(0.35, 1.0, 1.0, 1.0)
const TREAD := Color(0.35, 0.335, 0.3, 0.0)
const COPING := Color(0.33, 0.315, 0.28, 0.0)
const RISER := Color(0.085, 0.08, 0.08, 0.0)
const HEWN := Color(0.4, 0.39, 0.35, 0.25)
const EMBER_CORE := Color(1.0, 0.42, 0.13)
const MOUND_TURF: Array[Color] = [
	Color(0.4, 0.35, 0.21, 0.0), Color(0.31, 0.29, 0.17, 0.0), Color(0.48, 0.4, 0.26, 0.0)
]
## The stair's flight, in plan metres along the layout's path: tread by tread.
const TREAD_DEEP := 0.83
const STAIR_HALF := 2.35

# --- the kings' mound -----------------------------------------------------------


func _lm_kings_seat() -> void:
	## The mound the old kings were named on, older than the walls: a dome of winter
	## grass in a kerb of field boulders, their standing stones, their split chair.
	var own := RandomNumberGenerator.new()
	own.seed = 6171
	var profile := [
		[4.5, -0.5], [4.38, 0.05], [4.1, 0.42], [3.7, 0.75], [3.2, 0.99], [2.5, 1.14], [1.4, 1.2]
	]
	_dome(profile, 1.21, own)
	for k in range(27):
		var a := TAU * (k + own.randf_range(-0.15, 0.15)) / 27.0
		if absf(wrapf(a - PI * 0.25, -PI, PI)) < 0.27:
			continue  # the way up
		_boulder(Vector3(cos(a) * 4.45, 0.12, sin(a) * 4.45), own.randf_range(0.48, 0.62), a, own)
	var turn := Basis(Vector3.UP, PI * 0.25)
	for k in range(6):
		# Flat stones sunk in the turf, worn hollow, no two alike.
		var out := 4.75 - 0.5 * k
		var high := _dome_height(profile, out) if k > 0 else 0.0
		var skew := turn * Basis(Vector3.UP, own.randf_range(-0.2, 0.2))
		var at := turn * Vector3(own.randf_range(-0.12, 0.12), high - 0.2, out)
		var size := Vector3(own.randf_range(1.25, 1.7), 0.44, 0.56)
		KIT.box(st, Transform3D(skew, at), Vector3.ZERO, size, HEWN * own.randf_range(0.85, 1.1))
	for k in range(9):
		var a := TAU * k / 9.0 + PI * 0.25 + 0.35
		if absf(wrapf(a - PI * 0.25, -PI, PI)) < 0.5:
			a += 0.32 * signf(wrapf(a - PI * 0.25, -PI, PI))  # clear of the way up
		var p := Vector3(cos(a) * 2.95, 0.85, sin(a) * 2.95)
		var tall := 1.95 if p.x + p.z < 0.0 else 0.85
		_standing_stone(p, tall * own.randf_range(0.8, 1.2), a, own)
	var y := 1.12
	var seat := Transform3D(turn, Vector3(0, y, 0))
	_slab(seat, Vector3(0, 0.3, -0.3), Vector3(1.5, 0.66, 1.1), own)
	KIT.box(st, seat, Vector3(0, 0.27, 0.26), Vector3(1.2, 0.5, 0.03), RISER * 1.5)
	_slab(seat, Vector3(0, 1.05, -0.85), Vector3(1.45, 1.9, 0.3), own)
	for sx: float in [-0.7, 0.7]:
		_slab(seat, Vector3(sx, 0.72, -0.35), Vector3(0.24, 0.52, 1.0), own)
	for k in range(5):
		# Star-glass has split one arm from the seat.
		var out := seat.basis * Vector3(own.randf_range(0.1, 0.9), 1.0, own.randf_range(-0.4, 0.4))
		var l := own.randf_range(0.6, 1.2)
		var foot := seat * Vector3(0.78, 0.3, -0.75 + 0.22 * k)
		KIT.crystal(_glass(), foot, out, l, l * 0.13, GLASS_VEIN, k)
	_mound_grass(profile, own)


## A field boulder, rounded by the ice and sunk a third in the turf.
func _boulder(at: Vector3, r: float, yaw: float, own: RandomNumberGenerator) -> void:
	var turn := Basis(Vector3.UP, -yaw + own.randf_range(-0.25, 0.25))
	var tone := HEWN.lerp(STONE_DARK, own.randf_range(0.0, 0.7))
	tone.a = 0.25
	var sides := 8
	var rings: Array = []
	for q: Array in [[-0.5, 0.95], [0.1, 1.0], [0.52, 0.8], [0.76, 0.4]]:
		var ring: Array[Vector3] = []
		for k in range(sides):
			var a := TAU * k / sides
			var knock := float(q[1]) * own.randf_range(0.88, 1.08) * r
			ring.append(at + turn * Vector3(cos(a) * 0.8 * knock, q[0] * r, sin(a) * knock))
		rings.append(ring)
	for i in range(3):
		for k in range(sides):
			var n := (k + 1) % sides
			var lift := Vector3(0, (rings[i][k] as Vector3).y - 0.5 * r, 0)
			KIT.quad(
				st,
				rings[i][k],
				rings[i][n],
				rings[i + 1][n],
				rings[i + 1][k],
				tone,
				rings[i][k] - Vector3(at.x, 0, at.z) - lift
			)
	for k in range(1, sides - 1):
		KIT.tri(st, rings[3][0], rings[3][k], rings[3][k + 1], tone * 1.1, Vector3.UP)


func _dome_height(profile: Array, r: float) -> float:
	for i in range(profile.size() - 1):
		if r <= profile[i][0] and r >= profile[i + 1][0]:
			var t: float = (profile[i][0] - r) / (profile[i][0] - profile[i + 1][0])
			return lerpf(profile[i][1], profile[i + 1][1], t)
	return profile[-1][1] if r < profile[-1][0] else profile[0][1]


## A round of earth with smooth sides, `top` high in the middle.
func _dome(profile: Array, top: float, own: RandomNumberGenerator) -> void:
	var sides := 32
	var ring := func(i: int, k: int) -> Vector3:
		var a := TAU * (k % sides) / sides
		var lumpy := 1.0 + 0.035 * sin(a * 3.0 + 1.0) + 0.02 * sin(a * 7.0 + i)
		return Vector3(
			cos(a) * profile[i][0] * lumpy, profile[i][1], sin(a) * profile[i][0] * lumpy
		)
	var tones: Array[Color] = []
	for k in range((profile.size() + 1) * sides):
		var t := MOUND_TURF[own.randi() % 3]
		tones.append(MOUND_TURF[0].lerp(t, 0.6))
	var normal := func(i: int) -> Vector2:
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, profile.size() - 1)
		var run: float = profile[i0][0] - profile[i1][0]
		var rise: float = profile[i1][1] - profile[i0][1]
		return Vector2(rise, run).normalized()
	for i in range(profile.size() - 1):
		for k in range(sides):
			for c: Vector2i in [
				Vector2i(0, 0),
				Vector2i(0, 1),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(1, 0)
			]:
				var kk := (k + c.y) % sides
				var a := TAU * kk / sides
				var n: Vector2 = normal.call(i + c.x)
				st.set_normal(Vector3(cos(a) * n.x, n.y, sin(a) * n.x).normalized())
				st.set_color(tones[(i + c.x) * sides + kk])
				st.add_vertex(ring.call(i + c.x, kk))
	var last := profile.size() - 1
	for k in range(sides):
		for v: Vector3 in [Vector3(0, top, 0), ring.call(last, k), ring.call(last, k + 1)]:
			st.set_normal(Vector3.UP)
			st.set_color(MOUND_TURF[0])
			st.add_vertex(v)


func _mound_grass(profile: Array, own: RandomNumberGenerator) -> void:
	var field: RefCounted = FIELD.new(b, 6172)
	var straw: Array[Color] = [
		Color(0.36, 0.32, 0.2), Color(0.29, 0.27, 0.16), Color(0.23, 0.22, 0.13)
	]
	var sward: Mesh = field.call("grass", "mound_sward", straw, 46, Vector2(0.1, 0.26), 0.5, 0.8)
	var tussock: Mesh = field.call("grass", "mound_tussock", straw, 44, Vector2(0.3, 0.6), 0.2, 0.9)
	var low := []
	var tall := []
	for k in range(330):
		var a := own.randf() * TAU
		var r := sqrt(own.randf_range(0.02, 1.0)) * 4.3
		# Trodden bare on the way up and before the chair.
		if absf(wrapf(a - PI * 0.25, -PI, PI)) * r < (0.72 if r > 2.4 else 1.0):
			continue
		var at := Vector3(
			origin.x + cos(a) * r, g0 + _dome_height(profile, r) - 0.03, sin(a) * r - origin.y
		)
		var turn := Basis(Vector3.UP, own.randf_range(-0.6, 0.6)).scaled(
			Vector3.ONE * own.randf_range(0.7, 1.2)
		)
		(tall if own.randf() < 0.07 else low).append(Transform3D(turn, at))
	var props: Node = b.get("zroot").get_node("Props")
	b.call("_scatter", props, "KingsSward", sward, low, false)
	b.call("_scatter", props, "KingsTussock", tussock, tall, false)


## A rough pillar as the old people raised them: broad below, one shoulder broken.
func _standing_stone(at: Vector3, h: float, yaw: float, own: RandomNumberGenerator) -> void:
	var lean := Basis(Vector3.UP, -yaw) * Basis(Vector3.BACK, own.randf_range(-0.14, 0.14))
	var tone := HEWN.lerp(STONE_DARK, own.randf_range(0.0, 0.6))
	tone.a = 0.25
	var rings: Array = []
	var sides := 7
	for q: Array in [[-0.35, 1.05], [0.35, 1.0], [0.75, 0.84], [1.0, 0.45]]:
		var ring: Array[Vector3] = []
		for k in range(sides):
			var a := TAU * k / sides
			var knock := own.randf_range(0.86, 1.1) * float(q[1])
			var up: float = q[0] * h
			if q[0] == 1.0:
				up += h * 0.16 * cos(a - 0.6)  # the broken shoulder
			ring.append(at + lean * Vector3(cos(a) * 0.27 * knock, up, sin(a) * 0.42 * knock))
		rings.append(ring)
	for i in range(3):
		for k in range(sides):
			var n := (k + 1) % sides
			var mid: Vector3 = at + lean * Vector3(0, (rings[i][k] - at).y, 0)
			KIT.quad(
				st,
				rings[i][k],
				rings[i][n],
				rings[i + 1][n],
				rings[i + 1][k],
				tone,
				rings[i][k] - mid
			)
	for k in range(1, sides - 1):
		KIT.tri(st, rings[3][0], rings[3][k], rings[3][k + 1], tone * 1.1, Vector3.UP)


## A hewn slab: a box a little out of true, its top edge worn round.
func _slab(o: Transform3D, c: Vector3, s: Vector3, own: RandomNumberGenerator) -> void:
	var tilt := Basis(Vector3.BACK, own.randf_range(-0.03, 0.03))
	var xf := o * Transform3D(tilt, c)
	KIT.box(st, xf, Vector3(0, -0.04, 0), Vector3(s.x, s.y - 0.08, s.z), HEWN)
	KIT.box(
		st, xf, Vector3(0, s.y * 0.5 - 0.05, 0), Vector3(s.x - 0.1, 0.1, s.z - 0.08), HEWN * 1.15
	)


# --- the throne stair -----------------------------------------------------------


func _lm_throne_stair() -> void:
	## One flight of broad steps up the slope between low cheek walls, a lamp pillar at
	## each corner. The layout's path is steep only where the steps are.
	var own := RandomNumberGenerator.new()
	own.seed = 6173
	var flight: Array = b.z["rath"]["stair"]
	var foot := Vector2(flight[0][0], flight[0][1])
	var head := Vector2(flight[1][0], flight[1][1])
	var dir := (head - foot).normalized()
	var right := Vector2(dir.y, -dir.x)
	var turn := Basis(Vector3.UP, atan2(dir.y, dir.x))
	var n := roundi(foot.distance_to(head) / TREAD_DEEP)
	var deep := foot.distance_to(head) / n
	for k in range(-1, n + 1):
		var back := foot + dir * deep * (k + 1.0) - origin
		var front := foot + dir * deep * k - origin
		var mid := (front + back) * 0.5
		var z := -STAIR_HALF
		while z < STAIR_HALF - 0.05:
			var w := minf(own.randf_range(0.95, 1.75), STAIR_HALF - z)
			if STAIR_HALF - z - w < 0.45:
				w = STAIR_HALF - z
			# As high as the ground at its back edge, so no earth shows through the stone.
			var left := back + right * (z + 0.1)
			var edge := back + right * (z + w - 0.1)
			var top := maxf(gp(left.x, left.y).y, gp(edge.x, edge.y).y) + 0.012
			var o := Transform3D(turn, Vector3(mid.x, top, -mid.y))
			_step_stone(o, z, w, deep, own)
			z += w
	for side: float in [-1.0, 1.0]:
		_cheek(foot, dir, right * side * (STAIR_HALF + 0.34), n * deep, turn)
		for end: float in [-0.75, n + 0.75]:
			var p := foot + dir * deep * end + right * side * (STAIR_HALF + 0.6) - origin
			var h := clampf(_cap_ring(p.x, -p.y, 0.4), 1.3, 3.2)
			_lamp_pillar(gp(p.x, p.y), h, true)


## A low wall beside the steps under one sloped coping, laid in four long lengths.
func _cheek(foot: Vector2, dir: Vector2, off: Vector2, run: float, turn: Basis) -> void:
	var first := foot + off - origin
	var tops: Array[float] = []
	for k in range(5):
		var p := first + dir * run * k / 4.0
		tops.append(gp(p.x, p.y).y + clampf(_cap_ring(p.x, -p.y, 0.3), 0.3, 0.5))
	for k in range(4):
		var p := first + dir * run * (k + 0.5) / 4.0
		var o := Transform3D(turn, Vector3(p.x, 0, -p.y))
		var x := run / 8.0
		var low := minf(tops[k], tops[k + 1]) - 1.2
		KIT.column(st, o, -x, x, -0.25, 0.25, low, tops[k], tops[k + 1], ASHLAR, ASHLAR)
		KIT.column(
			st,
			o,
			0.012 - x,
			x - 0.012,
			-0.32,
			0.32,
			tops[k] - 0.02,
			tops[k] + 0.11,
			tops[k + 1] + 0.11,
			COPING,
			COPING
		)


func _walked_at(p: Vector2) -> float:
	return b.lerp_field(b.sd_walk, origin.x + p.x, origin.y + p.y)


## One stone of a step, its front edge toward -x: a dark riser under a pale worn nosing.
func _step_stone(
	o: Transform3D, z: float, w: float, deep: float, own: RandomNumberGenerator
) -> void:
	var tone := TREAD * own.randf_range(0.72, 1.0)
	tone.a = 0.0
	var drop := own.randf_range(-0.018, 0.0)
	var x0 := -deep * 0.5
	KIT.box(
		st, o, Vector3(0.03, -0.27 + drop, z + w * 0.5), Vector3(deep - 0.06, 0.4, w - 0.02), RISER
	)
	KIT.column(st, o, x0 + 0.07, x0 + deep, z + 0.012, z + w - 0.012, -0.09, drop, drop, tone, tone)
	var nose := tone * 1.5
	nose.a = 0.0
	KIT.column(
		st, o, x0 - 0.02, x0 + 0.08, z + 0.012, z + w - 0.012, -0.09, drop - 0.03, drop, nose, nose
	)


# --- the Ember Heart ------------------------------------------------------------


func _lm_ember_heart() -> void:
	var own := RandomNumberGenerator.new()
	own.seed = 6174
	var y := -0.05
	for s: Array in [[4.4, 0.31], [3.7, 0.27], [3.0, 0.27]]:
		PILLAR.step(st, y, s[0], s[1], own, DAIS)
		y += s[1]
	_dais_star(y)
	_throne(Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.22, y, 0.0)), own)
	var c := Vector3(0, HEART_H, 0)
	_burst(c, own)
	# The cradle that was meant to bind it: two rings on one axle, sprung and broken.
	var turn := Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, -0.35)
	_ring(Transform3D(turn, c), 2.8, 0.36, 1.35, TAU + 0.5, own)
	_ring(Transform3D(turn * Basis(Vector3.RIGHT, 1.2), c), 2.45, 0.24, -1.9, 3.55, own)
	for s: float in [-1.0, 1.0]:  # the axle's bosses
		var boss := Transform3D(turn * Basis(Vector3.BACK, -s * PI * 0.5), c + turn.x * s * 2.4)
		KIT.prism(st, boss, Vector3.ZERO, 0.2, 0.2, 0.62, 10, RING, RING_EDGE)
		KIT.prism(st, boss, Vector3(0, 0.62, 0), 0.27, 0.13, 0.14, 10, RING_EDGE, RING_EDGE)
	for q in [[-14.5, 6.6, -5.6], [-9.5, 7.6, -5.7], [9.5, 7.4, -5.7], [-14.6, 6.4, 1.0]]:
		var end := Vector3(q[0], q[1], q[2])
		_chain(c + (end - c).normalized() * 2.9, end)
	for k in range(34):
		# Star-glass rooted behind the dais, tallest at the back.
		var a := own.randf_range(PI * 1.02, PI * 1.98)
		var rr := own.randf_range(3.9, 5.8)
		var at := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		var l := own.randf_range(0.7, 2.7)
		KIT.crystal(_glass(), at, Vector3(cos(a) * 0.4, 1, sin(a) * 0.4), l, l * 0.13, DIM_VEIN, a)


## The star's core: long blades of glass thrown out from one ember, whose light runs up
## inside them. They part on the camera's side, where it broke, and show it burning.
func _burst(c: Vector3, own: RandomNumberGenerator) -> void:
	var shards := SurfaceTool.new()
	shards.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ember := SurfaceTool.new()
	ember.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wound := Vector3(1.0, 0.75, 1.0).normalized()
	var count := 84
	for k in range(count):
		# Evenly over the ball, then shaken.
		var up := 1.0 - 2.0 * (k + 0.5) / count
		var a := k * 2.39996
		var out := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		out = (out + Vector3(own.randfn(), own.randfn(), own.randfn()) * 0.09).normalized()
		var open := out.dot(wound)
		var l := own.randf_range(1.35, 2.35) * (1.12 if out.y > 0.2 else 0.86)
		if open > 0.86:
			continue
		if open > 0.55:
			l *= 0.5
		if out.y < -0.3:
			l = minf(l, 1.0)  # over her chair
		KIT.crystal(shards, c + out * 0.36, out, l, 0.13 + 0.075 * l, DIM_VEIN, k * 0.7)
	for k in range(40):
		var out := Vector3(own.randfn(), own.randfn(), own.randfn()).normalized()
		var l := own.randf_range(0.75, 1.35) * (0.6 if out.y < -0.3 else 1.0)
		KIT.crystal(ember, c + out * 0.12, out, l, own.randf_range(0.17, 0.27), VEIN, k)
	var mesh := ArrayMesh.new()
	shards.commit(mesh)
	mesh.surface_set_material(0, _heart_mat())
	_whiten(ember).commit(mesh)
	mesh.surface_set_material(1, _core_mat())
	b.save_res(mesh, "mesh_ember_heart_burst")
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(origin.x, g0, -origin.y)
	# Its own lamp stands before the wound; the dais must not lie in its shadow.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(b.get("zroot").get_node("Props"), node, "EmberHeart")


## crystal() writes pattern numbers into the vertex colours; the ember wants plain light.
func _whiten(piece: SurfaceTool) -> SurfaceTool:
	var arrays := piece.commit_to_arrays()
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in range(cols.size()):
		var tip := cols[i].b if cols[i].a > 0.25 else 1.0
		cols[i] = Color(1.0, 0.62, 0.24).lerp(EMBER_CORE * 0.7, tip)
	arrays[Mesh.ARRAY_COLOR] = cols
	var out := SurfaceTool.new()
	out.create_from_arrays(arrays)
	return out


func _heart_mat() -> Material:
	var m := ShaderMaterial.new()
	m.shader = STAR_GLASS
	m.set_shader_parameter("root_color", Color(1.0, 0.56, 0.28))
	m.set_shader_parameter("root_energy", 2.4)
	m.set_shader_parameter("glass_color", Color(0.12, 0.15, 0.23))
	m.set_shader_parameter("deep_color", Color(0.42, 0.55, 0.8))
	return b.save_res(m, "heart_glass")


func _core_mat() -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.7, 1.7, 1.7)
	return b.save_res(m, "heart_core")


## Gilt let into the top step: the eight-rayed star of her house.
func _dais_star(y: float) -> void:
	KIT.prism(st, Transform3D(), Vector3(0, y - 0.1, 0), 1.32, 1.3, 0.105, 24, ASHLAR, HEWN)
	for k in range(8):
		var out := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0))
		var wide := out.cross(Vector3.UP) * 0.15
		var far := 2.45 if k % 2 == 0 else 2.05
		KIT.tri(
			st,
			out * 0.9 + wide + Vector3(0, y + 0.02, 0),
			out * 0.9 - wide + Vector3(0, y + 0.02, 0),
			out * far + Vector3(0, y + 0.02, 0),
			GILT * 1.4,
			Vector3.UP
		)


## A bronze band from angle a0 to a1 round the local z axis: chamfered, collared where
## its lengths were joined, torn at both ends.
func _ring(
	xf: Transform3D, r: float, w: float, a0: float, a1: float, own: RandomNumberGenerator
) -> void:
	var t := w * 0.52
	var cut := w * 0.16
	var section: Array[Vector2] = [
		Vector2(t, w - cut), Vector2(t - cut, w), Vector2(cut - t, w), Vector2(-t, w - cut)
	]
	for i in range(4):
		section.append(-section[i])
	var n := int((a1 - a0) / 0.075)
	var at := func(k: int, i: int) -> Vector3:
		var a := lerpf(a0, a1, float(k) / n)
		# The torn ends spring outward and thin away.
		var end := clampf(1.0 - minf(k, n - k) * 0.075 / 0.3, 0.0, 1.0)
		var s := section[i] * 0.5 * (1.0 - 0.55 * end)
		var rr := r + s.x + 0.22 * end * end
		return xf * Vector3(cos(a) * rr, sin(a) * rr, s.y)
	for k in range(n):
		var a := lerpf(a0, a1, (k + 0.5) / n)
		var middle := xf * Vector3(cos(a) * r, sin(a) * r, 0)
		for i in range(8):
			var j := (i + 1) % 8
			var p: Vector3 = at.call(k, i)
			var q: Vector3 = at.call(k + 1, j)
			var tone := RING_EDGE if i % 2 == 0 else RING
			KIT.quad(st, p, at.call(k, j), q, at.call(k + 1, i), tone, (p + q) * 0.5 - middle)
	for k in range(int((a1 - a0) / 0.52)):
		var a := a0 + 0.45 + k * 0.52
		if a > a1 - 0.3:
			break
		var o := xf * Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a) * r, sin(a) * r, 0))
		KIT.box(st, o, Vector3.ZERO, Vector3(t * 1.28, w * 0.42, w * 1.18), RING)
		KIT.box(st, o, Vector3.ZERO, Vector3(t * 1.4, w * 0.12, w * 1.3), RING_EDGE)
	for a: float in [a0, a1]:  # what tore off with it
		var foot := xf * Vector3(cos(a) * (r + 0.2), sin(a) * (r + 0.2), 0)
		var on := xf.basis * Vector3(cos(a), sin(a), own.randf_range(-0.8, 0.8))
		KIT.beam(st, foot, foot + on * own.randf_range(0.2, 0.4), w * 0.24, RING)


## Her throne: a tall back of five slats under a gilt star, the seat's cloth the night
## blue of her banners, glass creeping over one arm.
func _throne(o: Transform3D, own: RandomNumberGenerator) -> void:
	KIT.box(st, o, Vector3(0, 0.09, 0.12), Vector3(1.9, 0.18, 1.75), ASHLAR)
	KIT.box(st, o, Vector3(0, 0.55, 0.0), Vector3(1.4, 0.16, 1.05), OAK)
	KIT.box(st, o, Vector3(0, 0.36, 0.42), Vector3(1.28, 0.26, 0.08), OAK)
	KIT.box(st, o, Vector3(0, 0.68, 0.06), Vector3(1.2, 0.13, 0.92), NIGHT_BLUE * 1.4)
	KIT.box(st, o, Vector3(0, 0.62, 0.54), Vector3(1.24, 0.05, 0.05), GILT)
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.74
		KIT.beam(st, o * Vector3(x, 0.1, -0.5), o * Vector3(x * 1.04, 2.75, -0.62), 0.19, OAK)
		KIT.box(st, o, Vector3(x * 1.03, 2.5, -0.6), Vector3(0.25, 0.07, 0.25), GILT)
		KIT.cone(st, o, Vector3(x * 1.04, 2.75, -0.62), 0.14, 0.62, 8, GILT)
		KIT.prism(st, o, Vector3(x, 0.1, 0.5), 0.1, 0.08, 1.0, 8, OAK, OAK)
		KIT.box(st, o, Vector3(x, 1.12, 0.0), Vector3(0.2, 0.09, 1.2), OAK)
		KIT.prism(st, o, Vector3(x, 1.12, 0.56), 0.12, 0.05, 0.16, 8, GILT, GILT)
	for k in range(5):
		var x := -0.48 + k * 0.24
		var tall := 2.62 + 0.28 * (1.0 - absf(x) / 0.48)
		KIT.beam(st, o * Vector3(x, 0.6, -0.52), o * Vector3(x, tall, -0.62), 0.13, OAK)
		KIT.cone(st, o, Vector3(x, tall, -0.62), 0.09, 0.24, 6, GILT)
	KIT.box(st, o, Vector3(0, 1.5, -0.55), Vector3(1.3, 0.1, 0.1), OAK)
	var star := o * Vector3(0, 2.1, -0.5)
	for k in range(8):
		var a := TAU * k / 8.0
		var out := o.basis * Vector3(sin(a), cos(a), 0)
		KIT.beam(st, star, star + out * (0.36 if k % 2 == 0 else 0.24), 0.055, GILT * 1.3)
	for k in range(7):
		var foot := o * Vector3(own.randf_range(0.55, 0.95), own.randf_range(0.2, 1.05), 0.2)
		var out := o.basis * Vector3(own.randf_range(0.0, 0.9), 1.0, own.randf_range(-0.6, 0.6))
		var l := own.randf_range(0.35, 0.95)
		KIT.crystal(_glass(), foot, out, l, l * 0.15, GLASS_VEIN, k)

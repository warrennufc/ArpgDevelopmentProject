extends "res://tools/world/levels/lair_works.gd"
## What stands on the Drowned Strand (World & Levels tool, not shipped): the second
## hulk, older ribs, the round tower, booley ruins and Ballywrack's gate. The opening
## (the exile galley, the camp, the cargo) is in strand_wreck.gd. Called by
## dress_strand.gd; ships, casks, walls and lanterns are shared with Ballywrack
## and the Wrack Mother's lair, so the act's three zones are one place.
## References: the starting-wreck, living-sea and Ballywrack concept packs in
## docs/art/inspiration/. Original work.

const WOOL := Color(0.43, 0.4, 0.33, 0.0)
const SALT_OAK := Color(0.4, 0.375, 0.33, 0.0)
const BARNACLE := Color(0.5, 0.49, 0.43, 0.0)
## The tower door looks south-east, at the camera (degrees, anticlockwise from east).
const DOOR := -45.0


func landmark(holder: Node, l: Dictionary) -> void:
	var id: String = l["id"]
	var x: float = l["pos"][0]
	var y: float = l["pos"][1]
	# Layout yaws are compass bearings of the bow; pieces turn from east.
	var yaw := 90.0 - float(l.get("yaw", 0.0))
	match String(l["kind"]):
		"galley_wreck":
			call("_galley", holder, id, x, y, yaw)
		"hulk":
			call("_hulk", holder, id, x, y, yaw)
		"campfire":
			begin(x, y)
			call("_camp")
			var camp := finish(holder, "LM_" + id, b.call("_cyl", 0.75, 0.6), _lift(0.3))
			call("_camp_solids", camp)
		"cargo_trail":
			begin(x, y)
			call("_cargo")
			finish(holder, "LM_" + id)
		"galley_ribs":
			_ribs(holder, id, x, y, l.get("solid", false))
		"round_tower":
			_round_tower(holder, id, x, y)
		"cairn":
			begin(x, y)
			_cairn()
			finish(holder, "LM_" + id, b.call("_cyl", 0.8, 1.4), _lift(0.7))
		"booley_ruin":
			begin(x, y)
			_booley()
			finish(holder, "LM_" + id, b.call("_cyl", 2.2, 1.0), _lift(0.5))
		"town_gate":
			_gate(holder, id, x, y)


## The yard's props; here a boulder and the burst sea chest are also solid.
func prop(holder: Node, p: Array, i: int) -> void:
	var lift := Transform3D(Basis(), Vector3(0, 0.5, 0))
	begin(p[1], p[2], null, p[3])
	match String(p[0]):
		"outcrop":
			_p_outcrop(p[4])
			finish(holder, "P%02d_outcrop" % i, b.call("_cyl", 0.9 * float(p[4]), 1.0), lift)
		"lost_yard":
			_p_lost_yard(p[4])
			var bar := CapsuleShape3D.new()
			bar.radius = 0.45
			bar.height = float(p[4]) + 0.8
			var along := Basis(Vector3.BACK, PI / 2.0)
			finish(holder, "P%02d_lost_yard" % i, bar, Transform3D(along, Vector3(0, 0.3, 0)))
		"sea_chest":
			call("_p_sea_chest")
			finish(holder, "P%02d_sea_chest" % i, b.call("_cyl", 0.6, 1.0), lift)
		_:
			super(holder, p, i)


## A waist-high field wall ("field_walls" in the layout); it splits a fight into
## lanes, and the layout's "obstacles" circles keep the navmesh off it.
func field_wall(holder: Node, w: Array, i: int) -> void:
	wall(holder, [w[0], w[1], w[2], w[3], 0.95], false, i)
	holder.get_child(-1).name = "Field_wall_%02d" % i


# --- pieces -------------------------------------------------------------------


## A round timber from a to b (mast, oar, log), shaded smooth round its girth.
func spar(a: Vector3, c: Vector3, r0: float, r1: float, col: Color, sides := 9) -> void:
	var fwd := (c - a).normalized()
	var s1 := fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := s1.cross(fwd).normalized()
	for k in range(sides):
		var d0 := s1 * cos(TAU * k / sides) + s2 * sin(TAU * k / sides)
		var d1 := s1 * cos(TAU * (k + 1) / sides) + s2 * sin(TAU * (k + 1) / sides)
		var tone := col * (0.88 + 0.2 * absf(sin(k * 2.7)))
		_smooth_quad([a + d0 * r0, a + d1 * r0, c + d1 * r1, c + d0 * r1], [d0, d1, d1, d0], tone)
		KIT.tri(st, c, c + d0 * r1, c + d1 * r1, col * 1.25, fwd)
		KIT.tri(st, a, a + d0 * r0, a + d1 * r0, col * 1.25, -fwd)


func _smooth_quad(p: Array, n: Array, col: Variant) -> void:
	var flat: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	# Godot's front faces wind clockwise as seen from the front.
	for q: int in [0, 2, 1, 0, 3, 2] if flat.dot(n[0]) > 0.0 else [0, 1, 2, 0, 2, 3]:
		st.set_normal(n[q])
		st.set_color(col[q] if col is Array else col)
		st.add_vertex(p[q])


## A bent timber through several points, thinning from w0 to w1.
func _bent(pts: Array, w0: float, w1: float, col: Color) -> void:
	for k in range(pts.size() - 1):
		var w := lerpf(w0, w1, float(k) / maxf(pts.size() - 2, 1.0))
		KIT.beam(st, pts[k], pts[k + 1], w, col * rng.randf_range(0.9, 1.1))


## A slack line between two points.
func _line(a: Vector3, c: Vector3, sag: float, w := 0.045) -> void:
	var prev := a
	for k in range(1, 11):
		var t := k / 10.0
		var p := a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		KIT.beam(st, prev, p, w, ROPE * 0.8)
		prev = p


## Rope flaked down on the sand: a few loose turns and a tail.
func _coil(x: float, z: float, r: float) -> void:
	var prev := on_ground(x + r, z, 0.05)
	for k in range(1, 40):
		var ang := k * 0.45
		var rr := r * (1.0 - 0.012 * k) + 0.04 * sin(k * 1.7)
		var p := on_ground(x + cos(ang) * rr, z + sin(ang) * rr, 0.05 + 0.0035 * k)
		KIT.beam(st, prev, p, 0.05, ROPE)
		prev = p
	KIT.beam(st, on_ground(x + r, z, 0.04), on_ground(x + r * 2.6, z + r * 0.7, 0.04), 0.05, ROPE)


## A yard the sea tore off some other ship, half sunk in the sand, rope still round it. It
## lies as a rail beside a crossing's foot: a hero who walks at the water slides along it
## onto the boards.
func _p_lost_yard(long: float) -> void:
	var half := long * 0.5
	var near := on_ground(-half, 0.0, 0.24)
	var far := on_ground(half, 0.0, 0.2)
	spar(near, far, 0.27, 0.33, GREY_OAK * 0.9, 11)
	for k in range(9):
		var at := near.lerp(far, 0.16 + 0.085 * k + 0.02 * sin(k * 2.3))
		var ring: float = lerpf(0.29, 0.34, 0.16 + 0.085 * k)
		for s in range(8):
			var a := PI * s / 8.0
			var c := PI * (s + 1) / 8.0
			KIT.beam(
				st,
				at + Vector3(0.02 * s, sin(a) * ring, cos(a) * ring),
				at + Vector3(0.02 * (s + 1), sin(c) * ring, cos(c) * ring),
				0.05,
				ROPE
			)
	_coil(half * 0.35, 0.75, 0.3)


# --- older bones ------------------------------------------


func _ribs(holder: Node, id: String, x: float, y: float, solid: bool) -> void:
	## An older boat again: her keel and what is left of the frames, sunk to the
	## turn of the bilge. "solid" ones stand on the floor as cover.
	begin(x, y, null, 130.0)
	var dim := Vector3(12.5, 3.9, 2.0)
	var sink := 1.15 if solid else 0.75
	var lie := Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(0, sink, 0))
	var frames := 13
	for k in range(frames):
		var e := lerpf(-0.86, 0.84, float(k) / (frames - 1))
		for side: float in [-1.0, 1.0]:
			var gone := rng.randf()
			if gone < 0.12:
				continue
			var top := rng.randf_range(0.55, 0.85) if gone < 0.4 else 1.0
			var pts := []
			for j in range(6):
				pts.append(lie * _skin_pt(dim, e, top * j / 5.0, side))
			if top == 1.0:
				# Futtocks run up past where the gunwale was.
				var rise := rng.randf_range(0.3, 1.0)
				pts.append(pts[5] + lie.basis * Vector3(0.1 * sin(k * 2.0), rise, side * 0.12))
			_bent(pts, 0.2, 0.1, SALT_OAK.lerp(OAK, rng.randf() * 0.7))
	KIT.beam(st, lie * Vector3(-6.3, -1.75, 0), lie * Vector3(6.0, -1.75, 0), 0.3, OAK)
	# A few strakes hold on low down, on the landward side.
	for k in range(4):
		var prev := Vector3.ZERO
		var from := rng.randf_range(-0.8, -0.2)
		for j in range(8):
			var p := lie * _skin_pt(dim, from + j * 0.13, 0.5 + 0.13 * k, -1.0, 1.05)
			if j > 0:
				KIT.beam(st, prev, p, 0.2, GREY_OAK * rng.randf_range(0.6, 0.95))
			prev = p
	var stem := []
	for k in range(7):
		var t := k / 6.0
		stem.append(lie * Vector3(6.0 + 0.9 * sin(t * 1.6), lerpf(-1.7, 2.3, t), 0))
	_bent(stem, 0.34, 0.2, SALT_OAK)
	for k in range(26):
		var p := on_ground(rng.randf_range(-6, 6), rng.randf_range(-1.7, 1.7), 0.04)
		KIT.rock(st, p, Vector3(0.24, 0.14, 0.2), [WRACK, BASALT, WRACK][k % 3], rng)
	var box: BoxShape3D = null
	if solid:
		box = BoxShape3D.new()
		box.size = Vector3(12.0, 2.4, 2.4)
	finish(holder, "LM_" + id, box, _lift(0.8))


# --- stone --------------------------------------------------------------------


func _round_tower(holder: Node, id: String, x: float, y: float) -> void:
	## A broken round tower of coursed rubble, tapering, its door a ladder's height
	## up with someone's fire behind it. Built in bands so the door is a real hole.
	begin(x, y)
	var around := 20
	var step := 360.0 / around
	var radius := func(h: float) -> float: return lerpf(2.75, 2.1, h / 15.0)
	# The dark heart of the wall; _face_tower lays the stones that are seen before it.
	var core := func(h: float) -> float: return float(radius.call(h)) - 0.13
	var dark := BLOCK * 0.36
	dark.a = 0.0
	# The broken head: the shaft was split by lightning, highest at the back.
	var crown := func(turn: float) -> float:
		var back := 0.5 - 0.5 * cos(deg_to_rad(turn))
		return 11.4 + 2.6 * back + 1.1 * sin(wrapf(turn, 0.0, 360.0) / step * 2.7)
	# It goes well into the knoll, or the fire inside shines out under it.
	var bands := [-1.8, 3.0, 5.0, 8.0, 11.0]
	for k in range(around):
		var mid := DOOR + k * step
		var a0 := mid - step * 0.5
		var a1 := mid + step * 0.5
		for j in range(bands.size() - 1):
			var lo: float = bands[j]
			var hi: float = bands[j + 1]
			var r := [core.call(lo), core.call(hi), 1.75]
			if j == 1 and k == 0:
				continue
			var faces := "oi"  # the far side is seen through the broken head
			if j == 1 and k == 1:
				faces += "r"
			elif j == 1 and k == around - 1:
				faces += "l"
			elif j == 0 and k == 0:
				faces += "t"
			_arc(a0, a1, r, lo, hi, dark, faces)
		var jag: float = crown.call(k * step)
		var beside := [crown.call((k - 1) * step), crown.call((k + 1) * step)]
		var sides := ("r" if beside[0] < jag else "") + ("l" if beside[1] < jag else "")
		_arc(a0, a1, [core.call(11.0), core.call(jag), 1.6], 11.0, jag, dark, "oit" + sides)
	var slits := [[7.2, 31.0], [9.4, -59.0], [8.8, 10.0]]
	var holes := [[0.0, 0.62, 2.85, 4.95], [0.0, 0.77, 4.95, 5.29]]
	for q: Array in slits:
		holes.append([q[1], 0.13, float(q[0]) - 0.45, float(q[0]) + 0.45])
	_face_tower(radius, crown, holes)
	KIT.prism(
		st, Transform3D(), Vector3(0, 2.9, 0), 1.8, 1.8, 0.1, 14, CORE, Color(0.05, 0.04, 0.035, 0)
	)
	var out := Vector3(cos(deg_to_rad(DOOR)), 0, -sin(deg_to_rad(DOOR)))
	var face := Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3.ZERO)
	# Dressed jambs, sill and lintel round the door.
	for s: float in [-1.0, 1.0]:
		for k in range(4):
			KIT.box(
				st,
				face,
				Vector3(s * (0.5 + 0.05 * (k % 2)), 3.25 + k * 0.5, 2.5),
				Vector3(0.24 + 0.1 * (k % 2), 0.47, 0.36),
				BLOCK * Color(1.15, 1.15, 1.1, 1)
			)
	KIT.box(
		st,
		face,
		Vector3(0, 5.12, 2.45),
		Vector3(1.55, 0.34, 0.45),
		BLOCK * Color(1.2, 1.2, 1.15, 1)
	)
	KIT.box(
		st, face, Vector3(0, 2.94, 2.6), Vector3(1.5, 0.18, 0.5), BLOCK * Color(1.1, 1.1, 1.05, 1)
	)
	for q: Array in slits:
		var a := deg_to_rad(DOOR + float(q[1]))
		var o := Vector3(cos(a), 0, -sin(a))
		var slit := Transform3D(Basis(Vector3.UP.cross(o), Vector3.UP, o), Vector3.ZERO)
		KIT.box(st, slit, Vector3(0, q[0], radius.call(q[0]) - 0.2), Vector3(0.3, 0.95, 0.22), DARK)
	# The ladder: two spars off a wreck and what rungs could be found.
	var foot := face * Vector3(0.0, 0.0, 4.1)
	foot.y = ground(foot.x, foot.z)
	var head := face * Vector3(0, 3.35, 2.75)
	var wide := face.basis * Vector3(0.27, 0, 0)
	for s: float in [-1.0, 1.0]:
		spar(foot + wide * s * 1.15, head + wide * s, 0.05, 0.04, SALT_OAK)
	for k in range(1, 9):
		if k == 6:
			continue
		var p := foot.lerp(head, k / 9.0)
		KIT.beam(st, p - wide * 1.2, p + wide * 1.2, 0.06, OAK * 1.4)
	# What has come down lies where it rolled, thickest under the split.
	for k in range(46):
		var a := rng.randf() * TAU
		var r := 2.7 + 2.6 * pow(rng.randf(), 1.6)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if p.normalized().dot(out) > 0.72:
			continue  # the way to the ladder is clear
		var big := rng.randf_range(0.13, 0.36)
		_fallen_stone(on_ground(p.x, p.z, 0.0), Vector3(big * 1.25, big * 0.65, big), BLOCK)
	finish(holder, "LM_" + id, b.call("_cyl", 2.8, 8.0), _lift(4.0))
	# coast_light.gd finds the fire by this mesh, then draws its own flames.
	begin(x, y)
	KIT.box(st, face, Vector3(0, 3.25, 1.75), Vector3(0.6, 0.4, 0.4), COAL)
	finish(holder, "LM_%s_fire" % id)


## A stone that has come off a ruin: coast_houses.gd draws the kind its walls are laid of.
func _fallen_stone(at: Vector3, size: Vector3, tone: Color) -> void:
	SHORE.stone(st, at, size, tone, rng, 3, 0.6)


## The stones before the tower's and the huts' dark hearts: coast_houses.gd lays them.
func _face_tower(_radius: Callable, _top: Callable, _holes: Array) -> void:
	pass


func _face_ring(_outer: float, _inner: float, _top: Callable) -> void:
	pass


func _cairn() -> void:
	## Flat beach stones, laid up by everyone who got this far.
	var y := 0.0
	var r := 0.95
	for layer in range(9):
		var n := maxi(1, int(r * 8.0))
		for k in range(n):
			var a := TAU * k / n + layer * 0.7
			var at := on_ground(0, 0) + Vector3(cos(a) * r * 0.72, y + 0.05, sin(a) * r * 0.72)
			var big := rng.randf_range(0.22, 0.36)
			var tone := BLOCK.lerp(BASALT, rng.randf() * 0.7)
			SHORE.stone(st, at, Vector3(big * 1.2, 0.13, big), tone, rng, 3, 0.5)
		y += 0.15
		r *= 0.82
	for k in range(7):
		var a := rng.randf() * TAU
		SHORE.stone(
			st, on_ground(cos(a) * 1.2, sin(a) * 1.2, 0.03), Vector3(0.2, 0.1, 0.17), BLOCK, rng
		)


func _booley() -> void:
	## A summer herd's hut with the roof long gone: a ring of rubble banked with
	## sod, broken down on one side, the door gap toward the camera.
	var around := 18
	var step := 360.0 / around
	var tops := []
	for k in range(around):
		tops.append(0.72 + 0.4 * sin(k * 0.9 + xf.origin.x) + 0.14 * sin(k * 2.9))
	var dark := BLOCK * 0.36
	dark.a = 0.0
	var height := func(turn: float) -> float:
		turn = wrapf(turn, 0.0, 360.0)
		if turn < 2.0 * step:
			return -9.0  # the way in
		var at := turn / step - 0.5
		var k := int(at) % around
		return lerpf(maxf(tops[k], 0.34), maxf(tops[(k + 1) % around], 0.34), at - int(at))
	_face_ring(2.3, 1.55, height)
	for k in range(around):
		if k in [0, 1]:
			continue
		var a0 := DOOR + 20.0 + (k - 1) * step
		var hi := maxf(tops[k], 0.34)
		var left: float = 0.0 if k == around - 1 else maxf(tops[k + 1], 0.34)
		var right: float = 0.0 if k == 2 else maxf(tops[k - 1], 0.34)
		var ends := ("r" if right < hi else "") + ("l" if left < hi else "")
		_arc(a0, a0 + step, [2.17, 2.0, 1.68], -0.4, hi - 0.04, dark, "oit" + ends)
		var a := deg_to_rad(a0 + step * 0.5)
		for q in range(2):
			var r := 1.66 + 0.4 * q
			_fallen_stone(
				Vector3(cos(a) * r, hi + 0.01, -sin(a) * r),
				Vector3(0.24, 0.09, 0.19),
				[Color(0.13, 0.15, 0.065, 0.0), BLOCK, BLOCK][rng.randi() % 3]
			)
		if hi < 0.75:
			for q in range(3):
				var r := rng.randf_range(2.3, 3.1)
				_fallen_stone(
					on_ground(cos(a) * r, -sin(a) * r, 0.0), Vector3(0.2, 0.11, 0.16), BLOCK
				)
	# Couples and wattles fallen in, and the hearthstone nobody has lit.
	spar(Vector3(-1.5, 0.75, 0.7), on_ground(1.1, -0.5, 0.1), 0.09, 0.07, SALT_OAK * 0.8)
	spar(Vector3(-1.1, 0.85, -1.2), on_ground(0.5, 1.0, 0.1), 0.08, 0.06, SALT_OAK * 0.7)
	for k in range(11):
		var p := on_ground(rng.randf_range(-1.1, 1.0), rng.randf_range(-1.0, 1.0), 0.08)
		var turn := rng.randf() * TAU
		KIT.beam(st, p, p + Vector3(cos(turn), 0.06, sin(turn)) * 0.7, 0.05, OAK * 1.3)
	KIT.box(
		st,
		Transform3D(Basis(Vector3.UP, 0.4), on_ground(0.1, 0.1, 0.04)),
		Vector3.ZERO,
		Vector3(0.8, 0.1, 0.6),
		BASALT
	)


func _gate(holder: Node, id: String, x: float, y: float) -> void:
	## Ballywrack's bawn wall and gate from outside, the same rubble, ship's stems
	## and lantern as the gate the hero comes out of in the town, with the first
	## cabin's thatch and lit window over the wall.
	begin(x, y, [x - 10.0, y - 10.0])
	for s: float in [-1.0, 1.0]:
		_gate_wall(s)
		_gate_pier(s * 2.1)
		stem_post(s * 1.25, 0.3, 3.2, s)
		# Leaves of hull plank, thrown back inside.
		for k in range(5):
			var at := on_ground(s * (1.35 + k * 0.1), -0.5 - k * 0.27, 0.06)
			KIT.beam(
				st,
				at,
				at + Vector3(0, 2.1 + 0.1 * sin(k * 2.3), 0),
				0.25,
				OAK.lerp(GREY_OAK, rng.randf())
			)
	for k in range(10):
		var turn := Transform3D(
			Basis(Vector3.UP, rng.randf() * 0.5),
			on_ground(rng.randf_range(-0.9, 0.9), rng.randf_range(-1.2, 2.4), 0.02)
		)
		KIT.box(st, turn, Vector3.ZERO, Vector3(0.75, 0.1, 0.5), BLOCK)
	KIT.beam(st, on_ground(1.3, 0.3, 2.45), on_ground(1.55, 1.15, 2.6), 0.09, OAK * 1.4)
	lantern(on_ground(1.55, 1.12, 2.55))
	var lamp_faces := fire
	fire = SurfaceTool.new()
	fire.begin(Mesh.PRIMITIVE_TRIANGLES)
	lit = false
	var box := BoxShape3D.new()
	box.size = Vector3(24.0, 3.0, 1.2)
	finish(holder, "LM_" + id, box, Transform3D(Basis(), Vector3(0, 1.0, -0.6)))
	# coast_light.gd hangs the gate's lamp and halo on this mesh.
	st = lamp_faces
	finish(holder, "LM_%s_lantern" % id)


## The wall and the piers either side of the gate: coast_walls.gd lays them.
func _gate_wall(_s: float) -> void:
	pass


func _gate_pier(_cx: float) -> void:
	pass

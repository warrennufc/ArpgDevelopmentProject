extends "res://tools/world/levels/strand_wreck.gd"
## What Ballywrack is made of, piece by piece (World & Levels tool, not shipped): drystone
## walls laid a stone at a time, flagged steps, and the boats, casks, carts and salved
## timber of the Drowned Strand's makers, for the town that lives off those wrecks. The
## houses and pitches are ballywrack_buildings.gd and ballywrack_yard.gd underneath.
## References: the Ballywrack concept pack (01: the drystone wall in the foreground; 02:
## the currachs keel up on the grass); Aran field walls; Rockfleet. Original work.

const SPLIT := preload("res://tools/world/levels/split_stone.gd")
## Flat beach slabs, dry side up and worn by feet.
const FLAG := Color(0.4, 0.375, 0.325, SHORE.WORN)
const RUST := Color(0.3, 0.17, 0.09, 0.0)
const FEATHER := Color(0.52, 0.52, 0.5, 0.0)
const SLATE_WING := Color(0.2, 0.22, 0.25, 0.0)


func landmark(holder: Node, l: Dictionary) -> void:
	town_landmark(holder, l)


func prop(holder: Node, p: Array, i: int) -> void:
	if p[0] != "outcrop":
		super(holder, p, i)
		return
	# Off the lanes, behind the edge walls: nobody can bump into these.
	begin(p[1], p[2], null, p[3])
	_p_outcrop(p[4])
	finish(holder, "P%02d_outcrop" % i)


# --- stone --------------------------------------------------------------------


## Bedrock breaking through the turf: the basalt of the cliff, lifted in tilted beds, split
## along its joints and broken off sheer on the side the frost has worked at. The pieces
## that came off lie at the foot of the break, all of it sunk in the sod.
func _p_outcrop(size: float) -> void:
	var beds := Basis(Vector3.BACK, rng.randf_range(0.12, 0.26))
	# The break looks at the camera, or nobody would ever see it.
	var to_camera := (xf.basis.inverse() * Vector3(1, 0, 1)).normalized()
	var broken := to_camera.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8))
	var along := Vector3.UP.cross(broken) * (1.0 if rng.randf() < 0.5 else -1.0)
	for k in range(3):
		var big: float = size * [0.66, 0.44, 0.34][k] * rng.randf_range(0.82, 1.08)
		var side: float = [0.0, 0.7, -0.64][k] * size * rng.randf_range(0.9, 1.1)
		var back: float = rng.randf_range(-0.25, 0.2) * size * minf(k, 1.0)
		var foot := along * side + broken * back
		var half := Vector3(rng.randf_range(0.95, 1.25), rng.randf_range(0.55, 0.85), 0.9) * big
		var at := on_ground(foot.x, foot.z, half.y * 0.12)
		var turn := beds * Basis(Vector3.UP, rng.randf_range(-0.35, 0.35))
		_crag(Transform3D(turn, at), half, broken, FIELD.lerp(BASALT, rng.randf_range(0.55, 0.85)))
	for k in range(int(6 + size * 5)):
		var off := broken * rng.randf_range(0.72, 1.25) + along * rng.randf_range(-0.95, 0.95)
		off *= size
		var plan := xf * off
		if float(b.road[b.idx(roundi(plan.x), roundi(-plan.z))]) > 0.02:
			continue  # people clear them off the way
		var big := rng.randf_range(0.08, 0.2) * (1.6 if rng.randf() < 0.25 else 1.0)
		var turn := Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), 1.0)
		var at := on_ground(off.x, off.z, big * 0.15)
		var half := Vector3(1.3, 0.6, 0.9) * big
		var tone := FIELD.lerp(BASALT, rng.randf()) * rng.randf_range(0.7, 0.95)
		var skin := func(p: Vector3, n: Vector3, _i: int) -> Color: return _crag_tone(tone, p, n)
		SPLIT.draw(st, Transform3D(turn, at), SPLIT.block(half, rng, 0.16, 4, 0.5), skin)


## One knob of bedrock: a bed or two of it, cut through by joints that have opened a hand
## wide, with `broken` (level, in the piece's own frame) the way its fresh face looks.
func _crag(at: Transform3D, half: Vector3, broken: Vector3, col: Color) -> void:
	var whole := SPLIT.block(half, rng, 0.13, 6, 0.42)
	var face := at.basis.inverse() * broken
	face = (face + Vector3(0, rng.randf_range(0.05, 0.25), 0)).normalized()
	var reach := absf(face.x) * half.x + absf(face.y) * half.y + absf(face.z) * half.z
	whole.append(Plane(face, reach * rng.randf_range(0.4, 0.55)))
	var fresh := whole.size() - 1
	# Joints: one along the bed, one or two across it.
	var lot: Array = [[whole, []]]
	var across := Vector3.UP.cross(face).normalized()
	var cuts: Array[Plane] = []
	for k in range(2 if half.x > 0.7 else 1):
		var turn := rng.randf_range(-0.7, 0.7)
		var n := across.rotated(Vector3.UP, turn) + Vector3(0, rng.randf_range(-0.3, 0.3), 0)
		cuts.append(Plane(n.normalized(), half.x * (rng.randf_range(-0.4, -0.1) + 0.5 * k)))
	var bed := (Vector3.UP + across * rng.randf_range(-0.35, 0.35)).normalized()
	cuts.append(Plane(bed, half.y * rng.randf_range(-0.05, 0.45)))
	for cut in cuts:
		var next := []
		for piece: Array in lot:
			if lot.size() > 1 and rng.randf() < 0.35:
				next.append(piece)  # this one held together
				continue
			for s: float in [1.0, -1.0]:
				var planes: Array[Plane] = (piece[0] as Array[Plane]).duplicate()
				var inside: Array = piece[1].duplicate()
				inside.append(planes.size())
				# No joint opens evenly: it is a wedge, wider at one end.
				var pry := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.035
				var gap := rng.randf_range(0.004, 0.022)
				planes.append(Plane((cut.normal * s + pry).normalized(), cut.d * s - gap))
				next.append([planes, inside])
		lot = next
	for piece: Array in lot:
		var planes: Array[Plane] = piece[0]
		var slip := broken * rng.randf_range(0.0, 0.07) + Vector3(0, rng.randf_range(-0.05, 0), 0)
		var shade := rng.randf_range(0.86, 1.1)
		var skin := func(p: Vector3, n: Vector3, i: int) -> Color:
			var tone := col * shade
			if i in piece[1]:
				tone = tone * 0.5
				tone.a = SHORE.WORN
				return tone
			return _crag_tone(tone, p, n, i == fresh)
		var lie := Transform3D(at.basis, at.origin + slip)
		SPLIT.draw(st, lie, SPLIT.weathered(planes, 0.05, rng), skin, 0.38)


## Weathered rock is pale with lichen above and stained with peat at its foot; where it
## has broken off lately it is still the blue-black of the cliff, streaked with rust.
func _crag_tone(col: Color, p: Vector3, nrm: Vector3, fresh := false) -> Color:
	var spot: float = b.noise2.get_noise_3d(p.x * 9.0, p.y * 9.0, p.z * 9.0)
	var low := p.y - ground(p.x, p.z)
	var tone := col * lerpf(0.66, 1.05, smoothstep(-0.2, 0.9, nrm.y))
	if fresh:
		tone = BASALT.lerp(col, 0.25) * (0.86 + 0.3 * spot)
		var run: float = b.noise2.get_noise_3d(p.x * 30.0, p.y * 5.0, p.z * 30.0)
		tone = tone.lerp(RUST, 0.4 * smoothstep(0.15, 0.4, run))
	else:
		tone = tone.lerp(
			SHORE.LICHEN, 0.42 * smoothstep(0.0, 0.35, spot) * smoothstep(0.0, 0.6, nrm.y)
		)
	tone = tone.lerp(SHORE.FOOT, 0.6 * smoothstep(0.22, 0.0, low))
	tone.a = SHORE.WORN
	return tone


## A flat stone of no particular shape, its rim knocked round by the sea.
func _slab(at: Transform3D, half: Vector2, thick: float, col: Color) -> void:
	var n := 10
	var rim := []
	for k in range(n):
		var a := TAU * (k + rng.randf_range(-0.22, 0.22)) / n
		var c := cos(a)
		var s := sin(a)
		var out := Vector2(
			signf(c) * pow(absf(c), 0.4) * half.x, signf(s) * pow(absf(s), 0.4) * half.y
		)
		rim.append(out * rng.randf_range(0.88, 1.04))
	var up := at.basis.y.normalized()
	var mid := at * Vector3(0, 0.006, 0)
	for k in range(n):
		var p: Vector2 = rim[k]
		var q: Vector2 = rim[(k + 1) % n]
		var brow0 := at * Vector3(p.x * 0.94, 0, p.y * 0.94)
		var brow1 := at * Vector3(q.x * 0.94, 0, q.y * 0.94)
		var edge0 := at * Vector3(p.x, -0.03, p.y)
		var edge1 := at * Vector3(q.x, -0.03, q.y)
		var out := (at.basis * Vector3(p.x + q.x, 0, p.y + q.y)).normalized()
		KIT.tri(st, mid, brow0, brow1, col, up)
		KIT.quad(st, brow0, brow1, edge1, edge0, col * Color(1.1, 1.1, 1.1, 1), out + up)
		var drop := Vector3(0, -thick, 0)
		KIT.quad(st, edge0, edge1, edge1 + drop, edge0 + drop, col * Color(0.6, 0.6, 0.6, 1), out)


func _flagstone(at: Transform3D, size: Vector3) -> void:
	var tone := FLAG * Color(1, 1, 1, 1) * rng.randf_range(0.75, 1.0)
	tone.a = SHORE.WORN
	at.origin.y += 0.03
	_slab(at, Vector2(size.x, size.z) * 0.52, 0.15, tone)


func _p_steps(length: float) -> void:
	## The way down: broad treads of beach slabs let into the slope, two to four across,
	## none the same. Feet have worn the middle pale, and shell grit fills between them.
	var x := -length * 0.5
	while x < length * 0.5:
		var tread := rng.randf_range(0.66, 0.95)
		var drift := 0.28 * sin(x * 0.55 + 1.0)
		var z0 := drift - 1.62 - rng.randf() * 0.3
		var z1 := drift + 1.62 + rng.randf() * 0.3
		var across := rng.randi_range(2, 4)
		var cuts := [z0]
		for k in range(1, across):
			cuts.append(lerpf(z0, z1, (k + rng.randf_range(-0.24, 0.24)) / across))
		cuts.append(z1)
		for k in range(across):
			var mid: float = (cuts[k] + cuts[k + 1]) * 0.5
			var half: float = (cuts[k + 1] - cuts[k]) * 0.5 + 0.02
			var tilt := Basis.from_euler(
				Vector3(
					rng.randf_range(-0.025, 0.025),
					rng.randf_range(-0.09, 0.09),
					rng.randf_range(-0.03, 0.03)
				)
			)
			var px := x + tread * 0.5 + rng.randf_range(-0.05, 0.05)
			var worn := 1.0 - 0.28 * smoothstep(0.5, 1.6, absf(mid - drift))
			var tone := FLAG.lerp(FIELD, rng.randf() * 0.6) * (worn * rng.randf_range(0.82, 1.1))
			tone.a = SHORE.WORN
			var lie := Transform3D(tilt, on_ground(px, mid, rng.randf_range(0.03, 0.065)))
			_slab(lie, Vector2(tread * 0.5 + 0.015, half), 0.22, tone)
		for s: float in [-1.0, 1.0]:
			if rng.randf() < 0.4:
				var big := rng.randf_range(0.13, 0.3)
				var at := on_ground(x, drift + s * rng.randf_range(2.05, 2.4), big * 0.1)
				SHORE.stone(st, at, Vector3(big * 1.2, big * 0.7, big), FIELD, rng, 3, 0.7)
		x += tread


## A drystone wall between two plan points, laid a stone at a time over a dark heart:
## long ones low, courses that wander with the ground, and gathered stones on edge
## along the top. Here and there the winter has had some of it down.
func wall(holder: Node, w: Array, wrack: bool, i: int) -> void:
	var a := Vector2(w[0], w[1])
	var c := Vector2(w[2], w[3])
	var tall: float = w[4]
	var mid := (a + c) * 0.5
	var len_m := a.distance_to(c)
	begin(mid.x, mid.y, null, rad_to_deg((c - a).angle()))
	var courses := maxi(3, roundi(tall / 0.235))
	var rise := tall / courses
	var top_at := func(x: float) -> float:
		var lost: float = b.noise2.get_noise_2d((mid.x + x) * 3.0, mid.y * 3.0) + 0.4
		return tall * (1.0 - 0.3 * smoothstep(0.35, 0.75, lost))
	var x := -len_m * 0.5
	while x < len_m * 0.5:  # the heart, so that no daylight shows between two stones
		var x1 := minf(x + 0.6, len_m * 0.5)
		var g := minf(ground(x, 0), ground(x1, 0))
		var h := minf(top_at.call(x), top_at.call(x1)) - 0.12
		var wide := 0.2
		KIT.column(
			st, Transform3D(), x, x1, -wide, wide, g - 0.3, g + h, g + h, BLOCK * 0.42, BLOCK * 0.42
		)
		x = x1
	for q in range(courses):
		x = -len_m * 0.5 - rng.randf() * 0.2
		while x < len_m * 0.5:
			var long := rng.randf_range(0.2, 0.42)
			if rng.randf() < 0.4:
				long *= 1.9
			long *= lerpf(1.15, 0.85, float(q) / courses)
			long = minf(long, len_m * 0.5 + 0.12 - x)  # the wall ends where its body does
			if long < 0.1:
				break
			var px := x + long * 0.5
			x += long + 0.012
			if (q + 0.6) * rise > float(top_at.call(px)):
				if rng.randf() < 0.3:  # and it lies at the foot
					var off := rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
					_gathered(on_ground(px, off, 0.04), rng.randf_range(0.12, 0.2))
				continue
			var fall := atan2(ground(px + 0.4, 0) - ground(px - 0.4, 0), 0.8)
			var lie := Basis(Vector3.BACK, fall + rng.randf_range(-0.12, 0.12))
			lie = lie * Basis(Vector3.UP, rng.randf_range(-0.05, 0.05))
			var deep := lerpf(0.66, 0.5, float(q) / courses) * rng.randf_range(0.93, 1.06)
			var size := Vector3(long, rise * rng.randf_range(0.8, 1.45), deep)
			var up := (q + 0.5) * rise + rng.randf_range(-0.055, 0.055)
			var at := on_ground(px, rng.randf_range(-0.02, 0.02), up)
			_laid(Transform3D(lie, at), size, _wall_tone(float(q) / courses))
	x = -len_m * 0.5 + 0.1
	while x < len_m * 0.5:
		var at := on_ground(x, rng.randf_range(-0.05, 0.05), float(top_at.call(x)) + 0.06)
		_gathered(at, rng.randf_range(0.13, 0.2), rng.randf_range(0.2, 0.29))
		x += rng.randf_range(0.2, 0.32)
	if wrack:
		_drying_wrack(len_m, top_at)
	var box := BoxShape3D.new()
	box.size = Vector3(len_m, tall + 1.2, 0.6)
	finish(holder, "Wall_%02d" % i, box, Transform3D(Basis(), Vector3(0, tall * 0.4, 0)))


func _wall_tone(up: float) -> Color:
	var tone := FIELD.lerp(BLOCK, rng.randf()) * rng.randf_range(0.66, 1.12)
	if rng.randf() < 0.16:
		tone = tone * Color(1.12, 0.97, 0.8)
	elif rng.randf() < 0.12:
		tone = tone.lerp(SHORE.LICHEN, 0.5)
	tone *= lerpf(0.78, 1.04, up)  # damp and green at the foot
	tone.a = SHORE.WORN
	return tone


## A walling stone: gathered, not cut, so no side is square and every corner is off it.
func _laid(at: Transform3D, size: Vector3, tone: Color) -> void:
	var planes := SPLIT.block(size * 0.5, rng, 0.12, 5, 0.36)
	var skin := func(_p: Vector3, n: Vector3, _i: int) -> Color:
		var lit := tone * lerpf(0.72, 1.12, smoothstep(-0.4, 0.9, n.y))
		lit.a = tone.a
		return lit
	SPLIT.draw(st, at, planes, skin, 0.0, 0.3)


## A stone picked off the field, `thin` along the wall and `deep` across it.
func _gathered(at: Vector3, thin: float, deep := 0.0) -> void:
	var r := Vector3(thin, thin * rng.randf_range(0.7, 1.0), deep if deep > 0.0 else thin * 0.9)
	SHORE.stone(st, at, r, FIELD.lerp(BLOCK, rng.randf() * 0.7), rng, 2, 0.6)


func _cope_stone(at: Vector3, half: Vector3) -> void:
	SHORE.stone(st, at, half, FIELD.lerp(BLOCK, 0.4), rng, 2, 0.6)


## Kelp slung over the cope to dry for the fields.
func _drying_wrack(len_m: float, top_at: Callable) -> void:
	for k in range(int(len_m * 9.0)):
		var x := rng.randf_range(-0.5, 0.5) * (len_m - 1.0)
		if b.noise2.get_noise_2d(x * 14.0, len_m * 9.0) < -0.12:
			continue
		var lean := rng.randf_range(-0.16, 0.16)
		var over := ground(x, 0) + float(top_at.call(x)) + 0.27
		var pts := []
		var lay := []
		for q: Array in [
			[-0.4, -rng.randf_range(0.25, 0.6)],
			[-0.33, -0.1],
			[0.0, 0.02],
			[0.33, -0.1],
			[0.41, -rng.randf_range(0.2, 0.4)],
			[0.44, -rng.randf_range(0.45, 0.85)]
		]:
			pts.append(Vector3(x + lean * float(q[0]) * 2.0, over + float(q[1]), q[0]))
			lay.append(Vector3(0, 1.0 - absf(q[0]) * 1.7, q[0] * 2.2).normalized())
		var tone := KELP_DARK.lerp(KELP, rng.randf()) * 1.05
		SHORE.strap(st, pts, rng.randf_range(0.07, 0.15), tone * 0.75, tone, lay)


# --- timber -------------------------------------------------------------------


func _wood_tone() -> Color:
	return WET_OAK.lerp(GREY_OAK, rng.randf_range(0.25, 1.0)) * rng.randf_range(0.8, 1.12)


func _p_timber_stack() -> void:
	## Wreck timber sorted for the saw: squared baulks below, planks above, laid on
	## bearers between posts, no two of a length.
	for x: float in [-0.95, 0.95]:
		round_wood([on_ground(x, -1.05, 0.09), on_ground(x, 1.05, 0.09)], [0.09, 0.08], WET_OAK, 7)
		for z: float in [-1.0, 1.0]:
			var foot := on_ground(x, z, -0.2)
			round_wood([foot, foot + Vector3(0, 1.45, z * 0.06)], [0.06, 0.05], _wood_tone(), 7)
	var h := 0.18
	for layer in range(5):
		var thick := 0.23 if layer < 2 else 0.075
		var z := -0.86 + rng.randf() * 0.1 + 0.05 * layer
		while z < 0.84 - 0.06 * layer:
			var wide := rng.randf_range(0.2, 0.3) if layer < 2 else rng.randf_range(0.17, 0.33)
			var at := on_ground(rng.randf_range(-0.22, 0.22), z + wide * 0.5, h + thick * 0.5)
			var half := Vector3(rng.randf_range(1.15, 1.95), 0, rng.randf_range(-0.05, 0.05))
			var tone := _wood_tone()
			var size := Vector2(wide * 0.94, thick * 0.94)
			sweep([at - half, at + half], Vector3.BACK, size, size, tone)
			if layer > 1 and rng.randf() < 0.3:
				var side := Vector3(0, 0, wide * 0.47)
				_tear(at + half - side, at + half + side, Vector3.RIGHT, Vector3.UP, 0.35, tone)
			z += wide + rng.randf_range(0.0, 0.05)
		h += thick + 0.012


func _p_wreck_ribs() -> void:
	## A length of somebody's ship dragged up for the saw: keel, bent frames, and the
	## few strakes they have not had off her yet.
	var keel := [on_ground(-2.5, 0, 0.14), on_ground(0, 0.03, 0.14), on_ground(2.6, 0, 0.16)]
	sweep(keel, Vector3.BACK, Vector2(0.2, 0.3), Vector2(0.2, 0.26), WET_OAK * 1.25)
	for k in range(6):
		var x := -2.0 + k * 0.78 + rng.randf_range(-0.05, 0.05)
		for s: float in [-1.0, 1.0]:
			var top := rng.randf_range(0.55, 1.0) if s > 0.0 else rng.randf_range(0.8, 1.0)
			var pts := []
			for j in range(9):
				var u := j / 8.0 * top
				var out := 1.3 * pow(sin(u * 1.45), 0.85)
				pts.append(on_ground(x + 0.12 * u, s * out, 0.24 + 1.75 * pow(u, 2.1)))
			var tone := WET_OAK * rng.randf_range(1.0, 1.6)
			sweep(pts, Vector3.RIGHT, Vector2(0.15, 0.16), Vector2(0.11, 0.1), tone)
			if top < 0.92:
				var way: Vector3 = (pts[8] - pts[7]).normalized()
				var wide := Vector3(0.055, 0, 0)
				_tear(pts[8] - wide, pts[8] + wide, way, Vector3(0, 0, s), 0.28, tone)
	for k in range(4):
		var u := 0.3 + 0.13 * k
		var z := 1.36 * pow(sin(u * 1.45), 0.85)
		var h := 0.3 + 1.75 * pow(u, 2.1)
		var from := on_ground(-2.3 + 0.1 * k, -z, h)
		var to := on_ground(2.0 - 0.75 * k + rng.randf_range(-0.2, 0.2), -z, h + 0.02)
		plank(from, to, 0.24, WET_OAK * rng.randf_range(1.1, 1.5), 0.9 + 0.25 * k, true)
	for k in range(3):
		var z := 1.5 + 0.28 * k
		var from := on_ground(-1.5 + 0.3 * k, z, 0.05)
		plank(from, on_ground(1.2 + 0.2 * k, z + 0.3, 0.06), 0.22, _wood_tone(), 0.0, k == 1)


func _p_oars() -> void:
	## Set up against a rail to keep their blades out of the wet.
	for x: float in [-0.8, 0.85]:
		round_wood(
			[on_ground(x, -0.16, -0.2), on_ground(x, -0.16, 2.02)], [0.06, 0.05], GREY_OAK, 7
		)
	round_wood([on_ground(-1.0, -0.13, 1.9), on_ground(1.05, -0.13, 1.88)], [0.04, 0.035], OAK, 7)
	for k in range(5):
		var x := -0.62 + k * 0.29 + rng.randf_range(-0.04, 0.04)
		oar(on_ground(x, 0.46), on_ground(x + rng.randf_range(-0.1, 0.14), -0.12, 2.25))


func _p_lantern_post() -> void:
	## A ship's rib set in a heap of stones, the lantern hung from its crook.
	var post := [on_ground(0, 0, -0.3), on_ground(0.02, 0, 1.3), on_ground(0.0, 0, 2.72)]
	sweep(post, Vector3.BACK, Vector2(0.15, 0.17), Vector2(0.12, 0.13), GREY_OAK)
	round_wood(
		[on_ground(-0.12, 0, 2.52), on_ground(0.3, 0, 2.63), on_ground(0.62, 0, 2.6)],
		[0.05, 0.045, 0.035],
		GREY_OAK * 0.9,
		7
	)
	round_wood([on_ground(0.03, 0, 2.05), on_ground(0.42, 0, 2.58)], [0.035, 0.03], OAK * 1.4, 6)
	for k in range(6):
		var a := k * 1.05 + rng.randf() * 0.3
		SHORE.stone(
			st,
			on_ground(cos(a) * 0.25, sin(a) * 0.25, 0.05),
			Vector3(0.17, 0.13, 0.14) * rng.randf_range(0.8, 1.15),
			FIELD,
			rng,
			2,
			0.5
		)
	lantern(on_ground(0.55, 0, 2.55))


func _lm_beacon_pile() -> void:
	## Everything that would burn, stood on end and lashed: silver driftwood, a broken
	## yard, somebody's planks, over a heart of kindling. Nobody has dared to light it.
	for k in range(11):
		var a := TAU * k / 11.0
		SHORE.stone(
			st,
			on_ground(cos(a) * 1.5, sin(a) * 1.5, 0.05),
			Vector3(0.27, 0.2, 0.24) * rng.randf_range(0.75, 1.2),
			FIELD,
			rng,
			3,
			0.5
		)
	SHORE.stone(st, on_ground(0, 0, 0.35), Vector3(0.75, 0.75, 0.75), WET_OAK * 0.5, rng, 4)
	for k in range(30):
		var a := TAU * (k * 0.382 + rng.randf_range(-0.03, 0.03))
		var r := 1.2 if k % 3 else 0.9
		var foot := on_ground(cos(a) * r, sin(a) * r, 0.0)
		var lean := rng.randf_range(-0.35, 0.35)
		var tall := rng.randf_range(1.75, 2.75)
		var tip := on_ground(-cos(a + lean) * 0.2, -sin(a + lean) * 0.2, tall)
		var bow := Vector3(cos(a), 0, sin(a)) * rng.randf_range(-0.04, 0.12)
		var tone := DRIFTWOOD.lerp(WET_OAK * 1.6, rng.randf() * 0.7) * rng.randf_range(0.75, 1.05)
		if k % 5 == 0:
			plank(foot, tip, rng.randf_range(0.17, 0.26), tone, 0.0, true)
			continue
		var thick := rng.randf_range(0.05, 0.095)
		round_wood(
			[foot, foot.lerp(tip, 0.5) + bow, tip], [thick, thick * 0.85, thick * 0.45], tone, 7
		)
	for h: float in [0.95, 1.05]:  # the lashing
		var ring := []
		var thick := []
		for k in range(19):
			var a := TAU * k / 18.0
			var r := lerpf(0.98, 0.42, h / 1.9)
			ring.append(on_ground(cos(a) * r, sin(a) * r, h + 0.03 * sin(a * 3.0)))
			thick.append(0.026)
		SHORE.tube(st, ring, thick, ROPE, 5)
	# Split billets stacked by, ready for it.
	for k in range(17):
		var row := 0 if k < 7 else (1 if k < 13 else 2)
		var x: float = -1.75 + (k - [0, 7, 13][row]) * 0.2 + row * 0.1
		var z := rng.randf_range(-0.06, 0.06)
		var from := on_ground(x, z - 2.2, 0.1 + row * 0.165)
		var to := on_ground(x, z - 1.36, 0.1 + row * 0.165)
		round_wood([from, to], [0.095, 0.088], _wood_tone() * 1.05, 6)


func stair_gate(holder: Node, id: String, x: float, y: float) -> void:
	## The way down to the dead lighthouse: ship's timbers stood on end across the path
	## and pegged to two spars, a gap to walk through, sharpened stakes facing whatever
	## comes up the stair, and a lantern each side.
	begin(x, y, [122.0, 100.4])
	for s: float in [-1.0, 1.0]:
		var u := 1.5
		while u < 4.35:
			var wide := rng.randf_range(0.24, 0.4)
			var tall := rng.randf_range(1.9, 2.95) * (1.0 if u < 2.6 else 0.88)
			var foot := on_ground(s * (u + wide * 0.5), rng.randf_range(-0.07, 0.07), -0.5)
			var tip := foot + Vector3(rng.randf_range(-0.09, 0.09), tall + 0.5, 0)
			var bend := Vector3(0, 0, rng.randf_range(-0.05, 0.05))
			var tone := _wood_tone()
			var size := Vector2(wide * 0.96, rng.randf_range(0.12, 0.2))
			sweep([foot, foot.lerp(tip, 0.55) + bend, tip], Vector3.RIGHT, size, size * 0.94, tone)
			var half := Vector3(wide * 0.44, 0, 0)
			_tear(tip - half, tip + half, Vector3.UP, Vector3.BACK, 0.3, tone)
			u += wide + 0.02
		for h: float in [0.65, 1.5]:
			var spar_a := on_ground(s * 1.3, 0.17, h + rng.randf_range(-0.05, 0.05))
			round_wood([spar_a, on_ground(s * 4.6, 0.17, h + 0.1)], [0.09, 0.07], PAYED * 1.7, 8)
			for k in range(4):  # rope turns where it is made fast
				var at := spar_a.lerp(on_ground(s * 4.6, 0.17, h + 0.1), 0.12 + 0.25 * k)
				for q in range(3):
					var ring := at + Vector3(0.035 * q, 0, 0)
					round_wood(
						[ring - Vector3(0.015, 0, 0), ring + Vector3(0.015, 0, 0)],
						[0.105, 0.105],
						ROPE,
						8
					)
		# Before it, sharpened stakes crossed over a log and lashed.
		var log_a := on_ground(s * 1.7, -1.15, 0.62)
		var log_b := on_ground(s * 4.7, -1.0, 0.6)
		round_wood([log_a, log_b], [0.1, 0.08], DRIFTWOOD * 0.8, 8)
		for k in range(8):
			var over := log_a.lerp(log_b, (k + 0.5) / 8.0 + rng.randf_range(-0.02, 0.02))
			var lean := (1.0 if k % 2 else -1.0) * rng.randf_range(0.6, 0.85)
			var way := Vector3(rng.randf_range(-0.14, 0.14), 0.85, lean)
			var tone := DRIFTWOOD * rng.randf_range(0.7, 1.1)
			round_wood(
				[over - way * 0.85, over + way * 0.8, over + way], [0.06, 0.05, 0.008], tone, 7
			)
			round_wood([over - way * 0.08, over + way * 0.1], [0.085, 0.085], ROPE, 7)
		round_wood(
			[on_ground(s * 1.55, 0.0, 2.5), on_ground(s * 1.55, 0.72, 2.76)], [0.05, 0.04], OAK, 6
		)
		lantern(on_ground(s * 1.55, 0.66, 2.74))
		for k in range(6):
			var at := on_ground(s * rng.randf_range(1.9, 4.6), rng.randf_range(0.35, 0.85), 0.06)
			var big := rng.randf_range(0.16, 0.34)
			SHORE.stone(st, at, Vector3(big * 1.2, big * 0.8, big), FIELD, rng, 3, 0.5)
	finish(holder, "LM_%s" % id)


# --- boats and birds ----------------------------------------------------------


## Greased hide over a cage of laths: every lath and bent rib shows through it, tar
## lies thick along the seams, and a tear has been patched with newer skin.
func _hide_tone(i: int, j: int, round_her: int) -> Color:
	var tone := TARRED.lerp(LATH * 0.5, 0.3) * (1.35 if j % 3 == 0 else 0.92)
	if i % 3 == 0:
		tone *= 1.28
	if i % 8 == 4:
		tone = TARRED * 0.5
	elif i in [12, 13, 14] and j in [5, 6, 7]:
		tone = LATH * 0.7
	tone *= 0.8 + 0.5 * smoothstep(0.5, 1.0, sin(PI * j / round_her))
	tone.a = 0.0
	return tone


func _p_currach() -> void:
	super()
	# Her square stern is boarded, not hide: four planks and a cleat across them.
	var lie := Transform3D(Basis(Vector3.BACK, 0.02), on_ground(0, 0, 0.2))
	var z := -0.52
	while z < 0.5:
		var tall := 0.62 * sqrt(1.0 - pow((z + 0.13) / 0.66, 2.0))
		var tone := LATH * rng.randf_range(0.55, 0.8)
		var foot := lie * Vector3(-2.93, 0.1, z + 0.13)
		sweep(
			[foot, foot + Vector3(0, tall * 0.55, 0), foot + Vector3(0, tall, 0)],
			Vector3.BACK,
			Vector2(0.25, 0.05),
			Vector2(0.24, 0.05),
			tone
		)
		z += 0.26
	var cleat := lie * Vector3(-2.98, 0.32, 0)
	var half := lie.basis * Vector3(0, 0, 0.48)
	KIT.beam(st, cleat - half, cleat + half, 0.07, LATH * 0.75)


func _currach_shell(at: Transform3D, length: float) -> void:
	## The strand's currach again, with her inside showing: laths over bent ribs.
	var long := 26
	var round_her := 16
	var grid := []
	for i in range(long + 1):
		var row := []
		for j in range(round_her + 1):
			row.append(at * _hide_at(float(i) / long, float(j) / round_her, length))
		grid.append(row)
	for i in range(long):
		var mid := at * Vector3(((i + 0.5) / long - 0.5) * length, 0.1, 0.0)
		for j in range(round_her):
			var quad := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			var out: Vector3 = (quad[0] + quad[2]) * 0.5 - mid
			KIT.quad(st, quad[0], quad[1], quad[2], quad[3], _hide_tone(i, j, round_her), out)
			var inner := LATH * (0.62 if i % 4 == 0 else (0.42 if j % 2 else 0.3))
			var into := -out.normalized() * 0.03
			KIT.quad(
				st, quad[0] + into, quad[1] + into, quad[2] + into, quad[3] + into, inner, -out
			)
	for j: int in [0, round_her]:
		for i in range(long):
			KIT.beam(st, grid[i][j], grid[i + 1][j], 0.07, LATH * rng.randf_range(0.85, 1.05))
	var heel: Vector3 = (grid[0][0] + grid[0][round_her]) * 0.5
	for j in range(round_her):
		KIT.tri(st, grid[0][j], grid[0][j + 1], heel, TARRED * 0.8, at.basis * Vector3.LEFT)


## Herring gulls after the scraps, one of them shouting about it.
func _p_gulls() -> void:
	for k in range(5):
		var a := k * 1.35 + rng.randf() * 0.8
		var far := rng.randf_range(0.5, 1.5)
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.15)
		_gull(Transform3D(turn, on_ground(cos(a) * far, sin(a) * far)), k)


func _gull(at: Transform3D, k: int) -> void:
	var soft := _soft()
	soft.set("frame", at)
	var breast := [
		Vector3(0, 0.17, 0.12),
		Vector3(0, 0.185, 0.02),
		Vector3(0, 0.215, -0.09),
		Vector3(0, 0.29, -0.14)
	]
	soft.call("_limb", breast, [0.045, 0.085, 0.075, 0.04], FEATHER, 9)
	var calling := k == 0
	var head := Vector3(0, 0.38, -0.19) if calling else Vector3(0, 0.345, -0.17)
	if k == 2:
		head = Vector3(0, 0.1, -0.24)  # it has found something
	soft.call("_limb", [Vector3(0, 0.27, -0.125), head], [0.046, 0.04], FEATHER, 8)
	var beak := head + Vector3(0, 0.05 if calling else -0.02, -0.085)
	soft.call("_limb", [head, beak], [0.022, 0.007], Color(0.5, 0.36, 0.08, 0), 5)
	for s: float in [-1.0, 1.0]:
		var wing := [
			Vector3(s * 0.062, 0.235, -0.08),
			Vector3(s * 0.08, 0.215, 0.05),
			Vector3(s * 0.03, 0.2, 0.2)
		]
		soft.call("_limb", wing, [0.03, 0.045, 0.02], SLATE_WING, 6)
		var tip := [wing[2], Vector3(s * 0.008, 0.195, 0.3)]
		soft.call("_limb", tip, [0.02, 0.005], TAR, 5)
		var leg := Vector3(s * 0.035, 0.13, 0.0)
		var foot := Vector3(s * 0.035, 0.005, 0.0)
		soft.call("_limb", [leg, foot], [0.01, 0.009], Color(0.42, 0.27, 0.2, 0), 4)

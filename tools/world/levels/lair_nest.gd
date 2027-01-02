extends "res://tools/world/levels/lair_fleet.gd"
## The Wrack Mother's own ground (World & Levels tool, not shipped): what she has
## grown out of and what she builds with. A cast claw as long as a boat, banks of
## wrack and ships' timber raked up round the breach, and the beacon's iron
## basket where it fell when she broke the tower. Called by dress_lair.gd.
## References: the lair concept packs (the raised claw, the nest). Original work.

const CLAW_TIP := Color(0.04, 0.034, 0.034, 0.0)
const RUST := Color(0.2, 0.1, 0.055, 0.0)
const SPAR := Color(0.36, 0.33, 0.28, 0.0)


## The strand's works sit between this file and lair_works.gd and know only their own
## landmarks, so the lair's go straight home.
func landmark(holder: Node, l: Dictionary) -> void:
	lair_landmark(holder, l)


## A tube through `line` with an oval section [across, up] at each point. `tone`
## gives each ring its colour.
func _limb(line: Array, girth: Array, tone: Array, sides := 22) -> void:
	# Three rings to a joint, eased, so the shell swells instead of kinking.
	var fine := []
	var wide := []
	var hue := []
	for i in range(line.size() - 1):
		for j in range(3 if i < line.size() - 2 else 4):
			var t := j / 3.0
			var before := maxi(i - 1, 0)
			var after := mini(i + 2, line.size() - 1)
			fine.append(line[i].cubic_interpolate(line[i + 1], line[before], line[after], t))
			wide.append(girth[i].lerp(girth[i + 1], smoothstep(0.0, 1.0, t)))
			hue.append(tone[i].lerp(tone[i + 1], t))
	line = fine
	girth = wide
	tone = hue
	var rings := []
	for i in range(line.size()):
		var fwd: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var across := fwd.cross(Vector3.UP).normalized()
		var up := across.cross(fwd).normalized()
		var ring := []
		for k in range(sides + 1):
			var a := TAU * k / sides
			var knob := 1.0 + 0.025 * sin(a * 3.0 + i * 0.6) + 0.018 * sin(a * 7.0 - i * 1.1)
			var out: Vector3 = (
				(across * cos(a) / girth[i].x + up * sin(a) / girth[i].y).normalized()
			)
			# Paler underneath, as a crab's shell is, and mottled over the back.
			var c: Color = hue_at(tone[i], a, i)
			ring.append(
				[line[i] + (across * cos(a) * girth[i].x + up * sin(a) * girth[i].y) * knob, out, c]
			)
		rings.append(ring)
	for i in range(line.size() - 1):
		for k in range(sides):
			SHORE.face(st, [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]])


func hue_at(tone: Color, a: float, i: int) -> Color:
	var c := tone * (1.0 + 0.16 * sin(a * 2.0 + i * 0.45) * sin(i * 0.8 + 1.0))
	c = c.lerp(SHELL_PALE, 0.4 * clampf(-sin(a), 0.0, 1.0))
	c.a = SHORE.WORN
	return c


func _l_claw(size: float) -> void:
	## A cast claw lying on its side: wrist, swollen palm, and two hooked fingers,
	## black at the tips, still half open.
	var skin := SHELL * 1.35
	var mid := SHELL.lerp(SHELL_PALE, 0.45)
	var lift := Vector3(0, 0.55, 0)
	var palm := [
		Vector3(-2.5, 0.0, 0.5),
		Vector3(-2.1, 0.05, 0.42),
		Vector3(-1.7, 0.05, 0.25),
		Vector3(-1.1, 0.12, 0.05),
		Vector3(-0.4, 0.16, 0.0),
		Vector3(0.25, 0.1, 0.05),
		Vector3(0.6, 0.02, 0.1)
	]
	var palm_girth := [
		Vector2(0.24, 0.2),
		Vector2(0.42, 0.34),
		Vector2(0.4, 0.32),
		Vector2(0.78, 0.56),
		Vector2(0.96, 0.66),
		Vector2(0.82, 0.54),
		Vector2(0.5, 0.34)
	]
	_grow(palm, palm_girth, [mid, skin, mid, skin, skin, skin, mid], lift, size)
	# The fixed finger, then the thumb that shut on it.
	var fixed := [
		Vector3(0.1, 0.02, 0.45),
		Vector3(0.8, 0.0, 0.72),
		Vector3(1.4, 0.0, 0.78),
		Vector3(1.95, 0.02, 0.62),
		Vector3(2.3, 0.05, 0.36)
	]
	var thumb := [
		Vector3(0.2, 0.12, -0.45),
		Vector3(0.7, 0.3, -0.78),
		Vector3(1.35, 0.42, -0.86),
		Vector3(1.95, 0.38, -0.62),
		Vector3(2.35, 0.26, -0.22)
	]
	var tones := [skin, skin, mid, CLAW_TIP * 1.6, CLAW_TIP]
	var thin := [
		Vector2(0.46, 0.42),
		Vector2(0.38, 0.36),
		Vector2(0.29, 0.28),
		Vector2(0.18, 0.18),
		Vector2(0.03, 0.03)
	]
	_grow(fixed, thin, tones, lift, size)
	_grow(thumb, thin, tones, lift, size)
	# Teeth along the bite, and barnacles where the sea has had it longest.
	for k in range(5):
		var f := 0.15 + 0.17 * k
		for finger: Array in [fixed, thumb]:
			var i := int(f * 4.0)
			var at: Vector3 = (finger[i] as Vector3).lerp(finger[i + 1], f * 4.0 - i)
			var inward := -signf(at.z) * Vector3(0, 0, 1)
			var root := at + lift + inward * lerpf(0.36, 0.14, f)
			SHORE.stone(
				st, (root - inward * 0.05) * size, Vector3.ONE * 0.09 * size, SHELL_PALE, rng, 2
			)
	for k in range(34):
		var a := rng.randf_range(0.2, PI - 0.2)
		var u := rng.randf()
		var i := 2 + int(u * 3.0)
		var g: Vector2 = palm_girth[i]
		var at: Vector3 = palm[i] + lift + Vector3(0, sin(a) * g.y, cos(a) * g.x) * 0.98
		var r := rng.randf_range(0.03, 0.07) * size
		KIT.cone(st, Transform3D(), at * size, r, r * 1.2, 6, SAIL * 1.15)
	for k in range(7):
		var x := rng.randf_range(-2.2, 2.0) * size
		_strap(on_ground(x, rng.randf_range(-1.3, 1.3) * size, 0.03), rng.randf_range(0.5, 1.0))


func _grow(line: Array, girth: Array, tone: Array, lift: Vector3, size: float) -> void:
	_limb(
		line.map(func(p: Vector3) -> Vector3: return (p + lift) * size),
		girth.map(func(g: Vector2) -> Vector2: return g * size),
		tone
	)


## One strap of wrack laid over the ground.
func _strap(p: Vector3, length: float) -> void:
	var a := rng.randf() * TAU
	var bend := rng.randf_range(-0.3, 0.3)
	var tone := KELP_DARK.lerp(KELP * 0.8, rng.randf())
	var pts := []
	for k in range(7):
		pts.append(p)
		a += bend
		var q := p + Vector3(cos(a), 0, sin(a)) * length * 0.19
		q.y = maxf(ground(q.x, q.z) + 0.03, p.y - rng.randf_range(0.0, 0.1))
		p = q
	SHORE.strap(st, pts, rng.randf_range(0.09, 0.17), tone * 0.7, tone)


func _l_nest_bank(size: float) -> void:
	## A bank she has raked together: weed over broken strakes and ribs, with
	## what was in the ships still showing. `size` is half its length; it runs
	## along local x and stands about hip high.
	var paints := [
		GREY_OAK, GREY_OAK, SPAR, OAK, Color(0.2, 0.1, 0.08, 0.0), Color(0.12, 0.14, 0.18, 0.0)
	]
	for k in range(int(size * 16.0)):
		var x := rng.randf_range(-1.0, 1.0)
		var body := sqrt(maxf(0.0, 1.0 - x * x))
		var z := rng.randf_range(-0.8, 0.8) * (0.4 + 0.6 * body)
		var high := 0.75 * body * (1.0 - absf(z)) + 0.05
		var r := Vector3(rng.randf_range(0.35, 0.65), rng.randf_range(0.12, 0.24), 0.36)
		var weed := WRACK.lerp(Color(0.15, 0.115, 0.055, 0.0), rng.randf()) * 0.8
		SHORE.stone(st, on_ground(x * size, z, high * rng.randf_range(0.3, 0.7)), r, weed, rng)
	for k in range(int(size * 9.0)):
		var x := rng.randf_range(-0.9, 0.9) * size
		var foot := on_ground(x, rng.randf_range(-0.4, 0.5), 0.2)
		var fan := (x / size) * 0.9 + rng.randf_range(-0.5, 0.5)
		var way := Vector3(sin(fan), rng.randf_range(0.15, 0.9), cos(fan) * 0.7).normalized()
		if rng.randf() < 0.4:
			way.z = -way.z
		var length := rng.randf_range(0.8, 2.1)
		var tone: Color = paints[rng.randi() % paints.size()]
		tone *= rng.randf_range(0.75, 1.15)
		KIT.beam(st, foot - way * 0.3, foot + way * length, rng.randf_range(0.09, 0.2), tone)
	for k in range(int(size * 17.0)):
		var x := rng.randf_range(-1.0, 1.0) * size
		_strap(on_ground(x, rng.randf_range(-0.9, 1.0), rng.randf_range(0.2, 0.8)), 1.2)
	for k in range(int(size * 1.6)):
		var x := rng.randf_range(-0.8, 0.8) * size
		_skull(on_ground(x, rng.randf_range(0.3, 0.9), rng.randf_range(0.2, 0.45)), 1.0)
	for k in range(int(size * 3.0)):
		# Ribs, longer than a man's: whales, or hers.
		var at := on_ground(rng.randf_range(-0.9, 0.9) * size, rng.randf_range(-0.6, 0.7), 0.25)
		var turn := rng.randf() * TAU
		var rib := [at]
		for j in range(6):
			var bend := 0.95 - 0.3 * j
			rib.append(rib[j] + Vector3(cos(turn) * 0.22, bend * 0.24, sin(turn) * 0.22))
		SHORE.tube(st, rib, [0.05, 0.048, 0.045, 0.04, 0.034, 0.026, 0.012], BONE, 6)


func _l_beacon_cage(size: float) -> void:
	## The tower's own fire basket: what is left of it, trodden flat on one side and torn
	## open on the other, with the dead coals spilled out of it. Half a cage, never a ring.
	var tilt := Basis.from_euler(Vector3(0.75, 0.35, 0.5))
	var base := on_ground(0.35 * size, -0.1 * size, 0.72 * size)
	var brown := Color(0.17, 0.12, 0.08, 0.0)
	var iron := func() -> Color: return brown.lerp(IRON * 1.5, rng.randf())
	var bars := 6
	var hoop := []
	for ring: Array in [[0.0, 0.5], [0.5, 0.85], [1.05, 1.0], [1.6, 0.92]]:
		var pts := []
		for k in range(bars + 1):
			var a := PI * (0.95 * k / bars + 0.55)
			var r: float = ring[1] * (1.0 - 0.28 * sin(k * 1.9 + ring[0] * 2.0))
			var p := Vector3(cos(a) * r, ring[0] - 0.12 * k * ring[0], sin(a) * r * 0.5)
			p += Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.05
			pts.append(base + tilt * (p * size))
		hoop.append(pts)
	for i in range(hoop.size()):
		for k in range(bars):
			# The hoops are broken off at different places.
			if k < [6, 5, 6, 3][i]:
				KIT.beam(
					st, hoop[i][k], hoop[i][k + 1], [0.2, 0.13, 0.2, 0.15][i] * size, iron.call()
				)
		for k in range(bars + 1):
			if i > 0 and not (k == 3 and i > 1) and not (k > 4 and i == 3):
				KIT.beam(st, hoop[i - 1][k], hoop[i][k], 0.1 * size, iron.call())
	for q: Array in [[0.5, 0.9, 1.0], [1.0, 0.5, 0.4], [-0.9, 1.0, 2.2]]:
		# Bars that sprang out, bent, lying in front.
		var at := on_ground(q[0] * size, q[1] * size, 0.07)
		var way := Vector3(cos(q[2]), 0.0, sin(q[2])) * 0.45 * size
		KIT.beam(st, at - way, at + Vector3(0, 0.1, 0), 0.09, iron.call())
		KIT.beam(st, at + Vector3(0, 0.1, 0), at + way.rotated(Vector3.UP, 0.5), 0.09, iron.call())
	for k in range(30):
		var far := sqrt(rng.randf()) * 0.9
		var a := rng.randf() * TAU
		var at := on_ground(
			(cos(a) * far * 1.3 + 0.2) * size, (sin(a) * far * 0.7 + 0.6) * size, 0.04
		)
		var r := rng.randf_range(0.07, 0.18)
		var ash := CHAR.lerp(Color(0.17, 0.16, 0.15, 0.0), pow(rng.randf(), 3.0))
		SHORE.stone(st, at, Vector3(r, r * 0.8, r), ash, rng)


## What she has laid (PROPOSED for Story): egg cases like a skate's, the mermaid's purses
## every child on this coast has picked up, but as long as a child. Horn pillows with a
## curled tendril at each corner, bedded in combed wrack; the split ones are empty.
func _l_egg_cases(size: float) -> void:
	for k in range(46):
		var a := rng.randf() * TAU
		var far := sqrt(rng.randf())
		var p := Vector2(cos(a) * 2.1, sin(a) * 1.35) * far * size
		var big := Vector3(rng.randf_range(0.3, 0.5), rng.randf_range(0.08, 0.16), 0.32) * size
		var weed := WRACK.lerp(Color(0.15, 0.115, 0.055, 0.0), rng.randf()) * 0.8
		SHORE.stone(st, on_ground(p.x, p.y, 0.16 * (1.0 - far)), big, weed, rng)
	for k in range(44):
		var a := rng.randf() * TAU
		var far := pow(rng.randf(), 0.25)
		var p := Vector2(cos(a) * 2.3, sin(a) * 1.5) * far * size
		_strap(on_ground(p.x, p.y, 0.06), rng.randf_range(0.7, 1.2))
	# [x, z, height, turn, tilt, length, split]
	for q: Array in [
		[-1.35, -0.45, 0.24, 0.45, 0.14, 1.3, false],
		[0.0, -0.75, 0.26, -0.2, 0.1, 1.35, false],
		[1.35, -0.35, 0.22, 0.75, -0.16, 1.25, true],
		[-0.7, 0.55, 0.2, -0.5, -0.12, 1.2, true],
		[0.75, 0.6, 0.2, 0.15, 0.1, 1.3, false],
		[0.05, -0.05, 0.5, 1.1, 0.2, 1.15, false],
	]:
		var turn := Basis(Vector3.UP, q[3]) * Basis(Vector3.BACK, q[4])
		turn = turn * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
		var at := Transform3D(
			turn.scaled(Vector3.ONE * float(q[5]) * size), on_ground(q[0], q[1], q[2])
		)
		_egg_case(at, q[6])


func _egg_case(at: Transform3D, split: bool) -> void:
	var horn := Color(0.055, 0.044, 0.024, 0.0)
	var thin := Color(0.35, 0.275, 0.135, 0.0)  # where the light gets through it
	var nu := 14
	var nv := 9
	for up: float in [1.0, -1.0]:
		var skin := []
		for i in range(nu + 1):
			var row := []
			for j in range(nv + 1):
				var u := lerpf(-1.0, 1.0, float(i) / nu)
				var v := lerpf(-1.0, 1.0, float(j) / nv)
				var wide := 0.27 + 0.05 * u * u * u * u
				var full := (1.0 - pow(absf(u), 3.0)) * (1.0 - v * v)
				if split and up > 0.0:
					full *= -0.35 + 1.2 * absf(v)  # fallen in along its seam
				var creased := 1.0 + 0.012 * sin(u * 23.0) * (1.0 - absf(v))
				var p := Vector3(u * 0.46, up * 0.15 * full * creased, v * wide)
				var n := Vector3(u * absf(u) * 0.9, up * 0.9, v * 1.1).normalized()
				var tone := horn.lerp(
					thin, 0.75 * clampf(full, 0.0, 1.0) * (0.92 + 0.08 * sin(u * 23.0))
				)
				if split and up > 0.0 and absf(v) < 0.2 and absf(u) < 0.75:
					tone = DARK
				row.append([at * p, (at.basis * n).normalized(), tone])
			skin.append(row)
		for i in range(nu):
			for j in range(nv):
				SHORE.face(st, [skin[i][j], skin[i + 1][j], skin[i + 1][j + 1], skin[i][j + 1]])
	var big := at.basis.x.length()
	for s: float in [-1.0, 1.0]:
		# Thick rims down both sides, drawn out at the corners into tendrils.
		var rim := []
		var girth := []
		for k in range(7):
			var u := lerpf(-1.0, 1.0, k / 6.0)
			rim.append(at * Vector3(u * 0.46, 0.0, s * (0.275 + 0.05 * u * u * u * u)))
			girth.append(0.022 * big)
		SHORE.tube(st, rim, girth, horn * 1.5, 6)
		for e: float in [-1.0, 1.0]:
			var p := Vector3(e * 0.46, 0.0, s * 0.32)
			var a := s * 0.25
			var curl := s * rng.randf_range(-0.15, 0.6)
			var pts := [at * p]
			var thick := [0.024 * big]
			for k in range(8):
				p += Vector3(e * cos(a), 0.12 - 0.03 * k, sin(a)) * 0.075
				a += curl * (0.4 + 0.12 * k)
				pts.append(at * p)
				thick.append(lerpf(0.022, 0.004, k / 7.0) * big)
			SHORE.tube(st, pts, thick, horn * 1.4, 5)


func _solids_egg_cases(node: Node3D) -> void:
	for x: float in [-0.9, 0.0, 0.9]:
		_solid(node, b.call("_cyl", 1.0, 1.0), Transform3D(Basis(), on_ground(x, 0.0, 0.5)))

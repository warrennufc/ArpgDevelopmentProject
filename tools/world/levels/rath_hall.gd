extends "res://tools/world/levels/rath_landmarks.gd"
## The throne hall and the Ember Heart (World & Levels tool, not shipped). The
## camera looks north-west, so the west and north walls still stand with their
## tall windows, and the east and south walls are the ones the star threw down.
## Matched to docs/art/inspiration/2026-12-26-act4-queens-rath. Original work.

const HALL_H := 11.5
const SLICE := 0.5
const SILL := 2.3
const HEAD := 8.6
const WINDOW_W := 2.2
## The Heart's middle above the hall floor: low enough to stay on screen while
## the hero fights in the south half of the hall.
const HEART_H := 4.5
const HEART_GLASS := Color(1.0, 0.0, 0.0, 1.0)


func _lm_great_hall() -> void:
	var r: Array = b.z["rath"]["hall"]
	var west := Transform3D(
		Basis(Vector3.UP, PI * 0.5), Vector3(r[0] - origin.x, 0, origin.y - r[1])
	)
	var north := Transform3D(Basis(), Vector3(r[0] - origin.x, 0, origin.y - r[3]))
	var length: float = r[3] - r[1]
	var width: float = r[2] - r[0]
	var door := 145.4 - float(r[1])
	_window_wall(west, length, [4.6, 11.4, 18.2, 32.2], door)
	_window_wall(north, width, [4.4, 10.4, 22.6, 28.6], -99.0)
	_stumps(Vector2(r[2] - origin.x, r[1] - origin.y), Vector2(r[2] - origin.x, r[3] - origin.y))
	_stumps(Vector2(r[0] - origin.x, r[1] - origin.y), Vector2(r[2] - origin.x, r[1] - origin.y))
	_hall_floor()
	_court()


## A dressed wall along local X from 0 to `length`, facing local +Z, with tall
## pointed windows you can see through. Its height obeys the camera rule.
func _window_wall(xf: Transform3D, length: float, windows: Array, door: float) -> void:
	var n := int(length / SLICE)
	for k in range(n):
		var x0 := k * SLICE
		var m := x0 + SLICE * 0.5
		var w := xf * Vector3(m, 0, -0.6)
		var cap: float = d.call("cap_at", origin.x + w.x, origin.y - w.z)
		var ragged := 0.7 * absf(sin(m * 1.9)) + 0.5 * absf(sin(m * 4.3 + 1.0))
		var h := maxf(minf(HALL_H, cap) - ragged, 0.8)
		var sill := -2.0
		var head := -2.0
		if absf(m - door) < 2.4:
			head = 3.6 + 1.5 * sqrt(1.0 - pow((m - door) / 2.4, 2.0))
		for c: float in windows:
			var u := absf(m - c) / (WINDOW_W * 0.5)
			if u < 1.0:
				sill = SILL
				# A two-centred head: steep shoulders meeting at a point.
				head = HEAD - 1.9 * pow(u, 1.6)
		if head > sill:
			if sill > 0.0:
				KIT.column(
					st,
					xf,
					x0,
					x0 + SLICE,
					-1.2,
					0.0,
					-1.5,
					minf(sill, h),
					minf(sill, h),
					ASHLAR,
					PAVING
				)
			if h > head + 0.4:
				KIT.column(st, xf, x0, x0 + SLICE, -1.2, 0.0, head, h, h, ASHLAR, STONE_DARK)
		else:
			KIT.column(st, xf, x0, x0 + SLICE, -1.2, 0.0, -1.5, h, h, ASHLAR, STONE_DARK)
	for c: float in windows:
		_tracery(xf, c)
	var bays: Array = windows.duplicate()
	for i in range(bays.size() - 1):
		var x: float = (bays[i] + bays[i + 1]) * 0.5
		if absf(x - door) > 3.2:
			_shaft(xf, x, i % 2 == 0)
	_shaft(xf, 0.9, false)
	_shaft(xf, length - 0.9, false)


## Mullion, transom and a few panes of dark glass still in their leads.
func _tracery(xf: Transform3D, c: float) -> void:
	var w := xf * Vector3(c, 0, -0.6)
	var cap: float = d.call("cap_at", origin.x + w.x, origin.y - w.z)
	if cap < HEAD + 0.6:
		return
	KIT.beam(st, xf * Vector3(c, SILL, -0.5), xf * Vector3(c, HEAD - 1.7, -0.5), 0.2, KERB)
	KIT.beam(st, xf * Vector3(c - 1.1, 5.0, -0.5), xf * Vector3(c + 1.1, 5.0, -0.5), 0.15, KERB)
	for s in [-1.0, 1.0]:
		var top := xf * Vector3(c + s * 0.62, HEAD - 1.0, -0.5)
		KIT.beam(st, xf * Vector3(c, HEAD - 1.8, -0.5), top, 0.16, KERB)
		var jamb := xf * Vector3(c + s * 1.16, (SILL + HEAD - 1.6) * 0.5, 0.05)
		KIT.box(
			st,
			Transform3D(xf.basis, jamb),
			Vector3.ZERO,
			Vector3(0.22, HEAD - SILL - 1.6, 0.16),
			KERB
		)
	KIT.box(st, xf, Vector3(c, SILL - 0.08, 0.12), Vector3(WINDOW_W + 0.6, 0.2, 0.4), KERB)
	for i in range(4):
		for j in range(8):
			if rng.randf() < 0.45 + 0.05 * j:
				continue
			var p := Vector3(c - 1.08 + i * 0.54, SILL + 0.05 + j * 0.62, -0.52)
			var tone := Color(0.08, 0.12, 0.25, 0.0) * rng.randf_range(0.6, 1.5)
			tone.a = 0.0
			KIT.quad(
				st,
				xf * p,
				xf * (p + Vector3(0.5, 0, 0)),
				xf * (p + Vector3(0.5, 0.58, 0)),
				xf * (p + Vector3(0, 0.58, 0)),
				tone,
				xf.basis.z
			)


## A clustered shaft against the wall, the first stones of its arch, a banner.
func _shaft(xf: Transform3D, x: float, banner: bool) -> void:
	var w := xf * Vector3(x, 0, 0.4)
	var cap: float = d.call("cap_at", origin.x + w.x, origin.y - w.z)
	var h := clampf(cap - 0.4, 1.0, 8.2)
	KIT.box(st, xf, Vector3(x, 0.15, 0.4), Vector3(1.3, 0.9, 1.1), ASHLAR)
	for q in [[0.0, 0.45, 0.3], [-0.38, 0.26, 0.18], [0.38, 0.26, 0.18]]:
		KIT.prism(st, xf, Vector3(x + q[0], 0.4, q[1]), q[2], q[2], h - 0.4, 10, ASHLAR, ASHLAR)
	if h < 7.5:
		return
	KIT.box(st, xf, Vector3(x, h, 0.4), Vector3(1.25, 0.35, 1.1), KERB)
	var from := Vector3(x, h + 0.2, 0.4)
	for k in range(3):
		var to := from + Vector3(0, 0.85 - 0.12 * k, 0.28 + 0.2 * k)
		KIT.beam(st, xf * from, xf * to, 0.7 - 0.05 * k, ASHLAR)
		from = to
	if banner:
		_banner_on(Transform3D(xf.basis, xf * Vector3(x, h - 0.5, 0.55)), 1.4, 5.0)


## A wall thrown down to its bottom courses, from plan offset a to e.
func _stumps(a: Vector2, e: Vector2) -> void:
	var n := int(a.distance_to(e) / 0.9)
	var dir := (e - a).normalized()
	var turn := Basis(Vector3.UP, atan2(dir.y, dir.x))
	for k in range(n):
		var p := a.lerp(e, (k + 0.5) / n)
		var s: float = b.lerp_field(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if s < 0.9:
			continue
		var cap: float = d.call("cap_at", origin.x + p.x, origin.y + p.y)
		var h := clampf(minf(cap, 0.7 + 0.9 * absf(sin(k * 0.7)) + 0.3 * rng.randf()), 0.35, 1.9)
		KIT.box(
			st,
			Transform3D(turn, gp(p.x, p.y, h * 0.5 - 0.5)),
			Vector3.ZERO,
			Vector3(0.88, h + 1.0, 1.2),
			ASHLAR
		)
		for j in range(2):
			var q := p + Vector2(-dir.y, dir.x) * rng.randf_range(-2.6, 2.6)
			if b.lerp_field(b.sd_walk, origin.x + q.x, origin.y + q.y) > 0.3:
				var r := rng.randf_range(0.2, 0.55)
				KIT.rubble(st, gp(q.x, q.y, 0.12), Vector3(r, r * 0.6, r * 0.8), ASHLAR, rng)


## Bronze let into the flags: rings and rays drawn to the dais.
func _hall_floor() -> void:
	var heart := Vector2.ZERO
	for l in b.z["landmarks"]:
		if l["kind"] == "ember_heart":
			heart = Vector2(l["pos"][0], l["pos"][1])
	for r in [6.0, 6.5, 13.5, 21.0]:
		var n := int(r * 7.0)
		for k in range(n):
			_inlay(heart, TAU * k / n, r, TAU * (k + 1) / n, r, 0.13)
	for k in range(17):
		var a := -PI * k / 16.0
		var r := 6.5
		while r < 30.0:
			_inlay(heart, a, r, a, r + 0.8, 0.09 if k % 2 else 0.15)
			r += 0.8


## Her court, on their knees along the walls and in the hall's corners.
func _court() -> void:
	var r: Array = b.z["rath"]["hall"]
	var heart := Vector2(125.0, 153.0)
	var y: float = r[1] + 2.0
	while y < r[3] - 1.2:
		var x: float = r[0] + 1.7
		while x < r[2] - 1.0:
			var p := Vector2(x, y) + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
			var s: float = b.lerp_field(b.sd_walk, p.x, p.y)
			if s > 0.55 and s < 4.0 and absf(p.y - 145.4) > 2.6 and rng.randf() > 0.18:
				_kneeler(gp(p.x - origin.x, p.y - origin.y), (heart - p).angle(), s > 1.4)
			x += 1.35
		y += 1.45


# --- the Ember Heart ----------------------------------------------------------


func _lm_ember_heart() -> void:
	var y := -0.2
	for s in [[4.4, 0.42], [3.8, 0.24], [3.2, 0.24], [2.6, 0.24]]:
		KIT.prism(st, Transform3D(), Vector3(0, y, 0), s[0], s[0] - 0.05, s[1], 26, ASHLAR, PAVING)
		y += s[1]
	_chair(Transform3D(Basis(Vector3.UP, 0.35), Vector3(-0.5, y, -0.7)))
	var c := Vector3(0, HEART_H, 0)
	# The ember itself, breathing behind plates of black glass.
	for k in range(26):
		var out := _dir()
		var heat := Color(1.0, rng.randf_range(0.3, 0.6), 0.1, 0.0)
		KIT.rubble(_fire(), c + out * 0.42, Vector3(0.44, 0.44, 0.44), heat, rng)
	var wound := Vector3(1.0, 0.45, 1.0).normalized()
	for k in range(64):
		var out := _dir()
		var open := out.dot(wound)
		if open > 0.72:
			continue
		var l := rng.randf_range(0.8, 2.1) * (1.25 if out.y > 0.3 else 0.9)
		if open > 0.3:
			l *= 0.55
		KIT.crystal(_glass(), c + out * 0.62, out, l, 0.2 + 0.1 * l, HEART_GLASS, k * 0.7)
	# The cradle that was meant to bind it: two bronze hoops, sprung and broken.
	var turn := Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, -0.35)
	_broken_hoop(Transform3D(turn, c), 2.75, 0.3, 0.5, 1.35)
	_broken_hoop(Transform3D(turn * Basis(Vector3.RIGHT, 1.2), c), 3.0, 0.2, 3.6, 4.3)
	for q in [[-14.5, 6.6, -5.6], [-9.5, 7.6, -5.7], [9.5, 7.4, -5.7], [-14.6, 6.4, 1.0]]:
		var end := Vector3(q[0], q[1], q[2])
		_chain(c + (end - c).normalized() * 2.9, end)
	for k in range(30):
		# Star-glass rooted behind the dais, tallest at the back.
		var a := rng.randf_range(PI * 1.02, PI * 1.98)
		var rr := rng.randf_range(3.4, 5.6)
		var at := Vector3(cos(a) * rr, 0.1, sin(a) * rr)
		var l := rng.randf_range(0.7, 2.6)
		KIT.crystal(_glass(), at, Vector3(cos(a) * 0.4, 1, sin(a) * 0.4), l, l * 0.14, VEIN, a)


func _dir() -> Vector3:
	var v := Vector3(rng.randfn(), rng.randfn(), rng.randfn())
	return v.normalized() if v.length() > 0.01 else Vector3.UP


func _broken_hoop(xf: Transform3D, r: float, w: float, gap0: float, gap1: float) -> void:
	for k in range(44):
		var a0 := TAU * k / 44.0
		var a1 := TAU * (k + 1) / 44.0
		if a0 > gap0 and a0 < gap1:
			continue
		var p := xf * Vector3(cos(a0) * r, sin(a0) * r, 0)
		KIT.beam(st, p, xf * Vector3(cos(a1) * r, sin(a1) * r, 0), w, BRASS if k % 11 else GILT)
		KIT.box(
			st,
			xf * Transform3D(Basis(Vector3.BACK, a0), Vector3.ZERO),
			Vector3(r, 0, w * 0.55),
			Vector3(w * 0.8, 0.08, 0.09),
			GILT
		)


func _chain(a: Vector3, e: Vector3) -> void:
	var n := int(a.distance_to(e) / 0.3)
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(e, t) - Vector3(0, 0.9 * sin(PI * t), 0)
		KIT.beam(st, prev, prev.lerp(p, 0.8), 0.15 if k % 2 else 0.09, IRON)
		prev = p


func _chair(o: Transform3D) -> void:
	KIT.box(st, o, Vector3(0, 0.5, 0), Vector3(1.4, 0.2, 1.0), TIMBER)
	KIT.box(st, o, Vector3(0, 0.63, 0.05), Vector3(1.2, 0.1, 0.9), NIGHT_BLUE)
	for sx in [-1.0, 1.0]:
		KIT.box(st, o, Vector3(sx * 0.7, 0.5, 0), Vector3(0.15, 1.0, 1.0), TIMBER)
		KIT.box(st, o, Vector3(sx * 0.7, 1.03, 0.02), Vector3(0.2, 0.08, 1.06), GILT)
		KIT.box(st, o, Vector3(sx * 0.7, 1.2, -0.5), Vector3(0.18, 2.4, 0.18), TIMBER)
		KIT.cone(st, o, Vector3(sx * 0.7, 2.4, -0.5), 0.15, 0.5, 6, GILT)
	for k in range(5):
		var x := -0.5 + k * 0.25
		KIT.box(st, o, Vector3(x, 1.3, -0.5), Vector3(0.17, 2.0 - absf(x), 0.08), TIMBER)

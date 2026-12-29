extends "res://tools/world/levels/rath_landmarks.gd"
## The throne hall (World & Levels tool, not shipped; the Heart is in rath_heart.gd). The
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


func _chain(a: Vector3, e: Vector3) -> void:
	var n := int(a.distance_to(e) / 0.3)
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(e, t) - Vector3(0, 0.9 * sin(PI * t), 0)
		KIT.beam(st, prev, prev.lerp(p, 0.8), 0.15 if k % 2 else 0.09, IRON)
		prev = p

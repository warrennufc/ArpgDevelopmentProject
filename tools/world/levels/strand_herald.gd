extends "res://tools/world/levels/lair_fleet.gd"
## The Wrack Herald's inlet on the Drowned Strand (World & Levels tool, not shipped): the
## drowned fleet's banner on a broken mast, an old galley's ribs standing out of the dune
## behind it like a hall with its roof off, and the fleet's stem posts and figureheads
## driven into the turf round the floor as the Herald's court. Called by dress_strand.gd.
## References: the lair concept packs (bare ribs, the Muster's figureheads and the
## admiral's three waves); the Ladby and Gokstad ships (frames, curled stems). Original work.

## Ground the dresser kept bare of plants before this piece moved here: [x, y, radius].
## It sows from one stream of dice, so these rounds stay, or every later plant moves.
const SOWN: Array[Vector3] = [Vector3(232, 138, 1.2), Vector3(220.8, 141, 1.5)]
## The middle of the fight, which the whole court looks at.
const FLOOR := Vector2(228.5, 144.0)
## Where the galley lies, the heading of her bow (degrees from east), and her size:
## half length, half beam, keel to rib heads.
const HALL := Vector2(217.2, 142.5)
const HALL_TURN := 2.0
const HALL_SIZE := Vector3(5.0, 2.3, 4.3)
## Frames the sea and the sun have bleached; they have to stand out from a dark hillside.
const SUNNED := Color(0.44, 0.41, 0.35, 0.0)
const CARVED := Color(0.3, 0.265, 0.215, 0.0)
const CLOTH := Color(0.06, 0.088, 0.135, 0.0)
const CLOTH_SIZE := Vector2(4.3, 4.9)
## Right across the picture, and straight out of it at the camera.
const ACROSS := Vector3(0.7071, 0.0, -0.7071)
const OUT := Vector3(0.7071, 0.0, 0.7071)
## Stem posts and figureheads: [x, y, kind, height]. Kinds: woman, horse, bird, curl.
const COURT: Array = [
	[217.7, 137.5, "curl", 3.2],
	[220.1, 136.3, "woman", 3.3, 0],
	[222.3, 137.9, "horse", 2.7],
	[224.0, 138.7, "eel", 2.5],
	[225.0, 152.0, "horse", 3.1],
	[227.6, 152.1, "woman", 3.4, 0],
	[230.2, 152.0, "eel", 2.9],
]
## Her crew's sweeps and shields, left standing: [x, y, height, lean].
const OARS: Array = [
	[216.9, 138.9, 3.7, 0.2],
	[218.6, 135.2, 3.4, -0.14],
	[226.2, 153.2, 3.3, -0.14],
	[229.1, 153.3, 3.7, 0.1],
]
const SHIELDS: Array = [[220.5, 138.1], [228.95, 151.6]]

## The curve of the galley's stem, along her and up, to where its head begins to curl.
const PROW_LINE: Array[Vector2] = [
	Vector2(3.7, 0.0),
	Vector2(4.5, 0.45),
	Vector2(5.1, 1.3),
	Vector2(5.45, 2.5),
	Vector2(5.6, 3.7),
	Vector2(5.6, 4.7),
]

var _whole: SurfaceTool
var _home := Transform3D.IDENTITY


## Everything at the inlet; `l` is the layout's banner, and the rest is set round it.
func herald(holder: Node, l: Dictionary) -> void:
	var at := Vector2(l["pos"][0], l["pos"][1])
	begin(HALL.x, HALL.y, null, HALL_TURN)
	_hall()
	_hall_solids(finish(holder, "Herald_hall"))
	_banner_mast(holder, String(l["id"]), at, float(l.get("block", 0.5)))
	_court(holder, "Herald_court_west", COURT.slice(0, 4), OARS.slice(0, 2), SHIELDS.slice(0, 1))
	_court(holder, "Herald_court_north", COURT.slice(4), OARS.slice(2), SHIELDS.slice(1))


# --- the hall -----------------------------------------------------------------


## She lies with her bow low on the floor and her stern under the dune.
func _hall_lie() -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, -0.13), Vector3(0.0, 0.25, 0.0))


## A point of her frames: `x` along her, `t` from the keel (0) up round the bilge to the
## rib's head (1), which leans in again over the hold.
func _rib_at(x: float, t: float, side: float, push := 1.0) -> Vector3:
	var e := x / HALL_SIZE.x
	var full := pow(maxf(1.0 - pow(absf(e), 2.4), 0.0), 0.6)
	var turn := t * deg_to_rad(122.0)
	var tall := HALL_SIZE.z * (1.0 + 0.16 * e * e)
	var up := tall * (1.0 - cos(turn)) / 1.53 + 0.5 * pow(absf(e), 3.0) * (1.0 - t)
	return _hall_lie() * Vector3(x, up, side * HALL_SIZE.y * full * push * pow(sin(turn), 0.72))


func _hall() -> void:
	# [x, how much of the far rib stands, how much of the near one]
	for q: Array in [
		[-3.9, 0.86, 0.8],
		[-2.6, 1.0, 1.0],
		[-1.3, 0.78, 1.0],
		[0.0, 1.0, 0.7],
		[1.25, 1.0, 1.0],
		[2.45, 0.9, 0.84],
		[3.6, 1.0, 1.0],
	]:
		for side: float in [-1.0, 1.0]:
			var top: float = q[1] if side < 0.0 else q[2]
			if top > 0.0:
				_rib(q[0], top, side)
	# One of the beams that carried her deck hangs by an end.
	var high := _rib_at(0.0, 0.72, -1.0, 0.98)
	var low := on_ground(1.3, 0.8, 0.15)
	sweep([high, low], Vector3.RIGHT, Vector2(0.24, 0.22), Vector2(0.22, 0.2), GREY_OAK * 0.9)
	_hall_strakes()
	# Keel, and the stem that carries on up out of it into a curled head.
	var keel := [-4.5, -2.2, 0.0, 2.2, 3.9].map(
		func(x: float) -> Vector3: return _hall_lie() * Vector3(x, 0.0, 0.0)
	)
	sweep(keel, Vector3.BACK, Vector2(0.34, 0.4), Vector2(0.34, 0.4), WET_OAK * 1.5)
	var stem := PROW_LINE.map(
		func(p: Vector2) -> Vector3: return _hall_lie() * Vector3(p.x, p.y, 0.0)
	)
	_curled(stem, Vector3.LEFT, 0.66, Vector2(0.36, 0.64), CARVED)
	_hall_floor()


func _rib(x: float, top: float, side: float) -> void:
	var pts := []
	var n := 11
	for k in range(n + 1):
		pts.append(_rib_at(x, top * k / n, side))
	var tone := SUNNED.lerp(GREY_OAK, 0.5 * dice(x, side)) * (1.0 if side < 0.0 else 0.82)
	var thin := lerpf(1.0, 0.6, top)
	sweep(pts, Vector3.RIGHT, Vector2(0.34, 0.36), Vector2(0.3, 0.3) * thin, tone)
	if top < 0.97:
		var way: Vector3 = (pts[n] - pts[n - 1]).normalized()
		var half := Vector3(0.14, 0, 0)
		_tear(pts[n] - half, pts[n] + half, way, Vector3(0, 0, side), 0.6, tone)


## What planking she has left: some low on the far side, so that the ribs stand against
## the hill and not against boards, and on the near side the forepart, up to her stem.
func _hall_strakes() -> void:
	# [side, place up the rib, from, to]
	for q: Array in [
		[-1.0, 0.3, -4.0, 4.9],
		[-1.0, 0.37, -3.8, 4.9],
		[-1.0, 0.44, -1.4, 4.9],
		[-1.0, 0.51, 0.3, 4.85],
		[1.0, 0.16, 0.2, 4.9],
		[1.0, 0.23, 0.9, 4.95],
		[1.0, 0.3, 1.5, 4.95],
		[1.0, 0.37, 1.1, 4.9],
		[1.0, 0.44, 2.5, 4.9],
		[1.0, 0.51, 2.3, 4.85],
		[1.0, 0.58, 3.0, 4.8],
		[1.0, 0.65, 3.4, 4.8],
	]:
		var side: float = q[0]
		var pts := []
		for k in range(13):
			pts.append(_rib_at(lerpf(q[2], q[3], k / 12.0), q[1], side, 1.07))
		var to_stem: bool = q[3] > 4.5
		if to_stem:
			pts.append(_prow_at(pts[12], side))
		var up := _rib_at(0.0, q[1] + 0.05, side) - _rib_at(0.0, q[1] - 0.05, side)
		var size := Vector2(0.4, 0.07)
		var tone := WET_OAK.lerp(GREY_OAK, 0.3 + 0.4 * dice(q[1], side)) * 1.15
		if q[1] > 0.5:
			tone = tone.lerp(MADDER, 0.6)
		sweep(pts, up, size, size, tone)
		var half := up.normalized() * size.x * 0.5
		for e: int in [0] if to_stem else [0, 12]:
			var way: Vector3 = (pts[e] - pts[1 if e == 0 else 11]).normalized()
			_tear(pts[e] - half, pts[e] + half, way, Vector3(0, 0, side), 0.5, tone)


## Where a strake that has come as far forward as `p` is let into the stem.
func _prow_at(p: Vector3, side: float) -> Vector3:
	var at := _hall_lie().affine_inverse() * p
	for k in range(1, PROW_LINE.size()):
		if PROW_LINE[k].y >= at.y:
			var t := clampf(inverse_lerp(PROW_LINE[k - 1].y, PROW_LINE[k].y, at.y), 0.0, 1.0)
			var x := lerpf(PROW_LINE[k - 1].x, PROW_LINE[k].x, t)
			return _hall_lie() * Vector3(maxf(x, at.x + 0.05), at.y, side * 0.17)
	return p


## Her hold: silt, ballast, weed and the few of her crew who never left it.
func _hall_floor() -> void:
	for k in range(26):
		var x := rng.randf_range(-3.6, 4.2)
		var big := rng.randf_range(0.16, 0.38)
		var at := on_ground(x, rng.randf_range(-1.3, 1.5), big * 0.2)
		SHORE.stone(st, at, Vector3(big * 1.2, big * 0.7, big), BOULDER * 1.3, rng, 3)
	for k in range(44):
		_ribbon(rng.randf_range(-3.0, 4.6), rng.randf_range(-1.6, 2.2), rng.randfn(0.2, 0.6), 0.12)
	for q: Vector2 in [Vector2(2.9, 1.0), Vector2(3.4, 0.5), Vector2(1.9, 1.4)]:
		_skull(on_ground(q.x, q.y, 0.2), 1.3)


## Solid right through, or a leap could land the hero inside her with no way out.
func _hall_solids(node: Node3D) -> void:
	var waist := BoxShape3D.new()
	waist.size = Vector3(7.7, 3.4, 4.2)
	_solid(node, waist, Transform3D(Basis(), Vector3(-1.15, 1.5, 0.0)))
	var bow := BoxShape3D.new()
	bow.size = Vector3(2.3, 3.0, 2.1)
	_solid(node, bow, Transform3D(Basis(), Vector3(3.85, 1.4, 0.0)))


# --- the banner ---------------------------------------------------------------


func _banner_mast(holder: Node, id: String, at: Vector2, block: float) -> void:
	begin(at.x, at.y)
	var head := Vector3(0.12, 6.7, 0.08)
	var foot := on_ground(0, 0, -0.5)
	round_wood([foot, foot.lerp(head, 0.5), head], [0.25, 0.22, 0.18], SUNNED * 0.8, 12)
	_snapped(head, (head - foot).normalized(), 0.17, 0.75)
	# The yard: whole on the side away from the fight, snapped short past the cloth on the
	# other, where the light hangs. It has slipped in its parrel and lies a little aslant.
	var mid := Vector3(0.1, 5.95, 0.08) + OUT * 0.3
	var tilt := (ACROSS + Vector3(0, 0.07, 0)).normalized()
	var left := mid - tilt * 3.0
	var right := mid + tilt * 2.75
	round_wood([left, mid, right], [0.09, 0.16, 0.13], SUNNED * 0.72, 10)
	_snapped(right, tilt, 0.12, 0.55)
	for k in range(5):
		var hoop := Vector3(0.1, 5.78 + 0.08 * k, 0.07) + OUT * 0.14
		_loop_round(hoop, Vector2(0.36, 0.36), 0.035)
	for q: Array in [[left, Vector3(-3.1, 0, 1.0)], [right, Vector3(1.0, 0, -2.6)]]:
		var hold := on_ground(q[1].x, q[1].z, 0.1)
		_line(q[0], hold, 0.15, 0.06)
		SHORE.stone(st, hold, Vector3(0.34, 0.26, 0.3), BOULDER * 1.3, rng, 3)
	_cloth(mid, tilt)
	# The mast is wedged in a cairn of ballast.
	for k in range(22):
		var a := TAU * k / 11.0 + 0.2
		var far := 0.5 if k >= 11 else 0.85
		var big := rng.randf_range(0.22, 0.38)
		var p := on_ground(cos(a) * far, sin(a) * far, 0.3 if k >= 11 else 0.06)
		SHORE.stone(st, p, Vector3(big * 1.15, big * 0.75, big), BOULDER * 1.35, rng, 3)
	var hook := right - tilt * 0.12
	var cage := hook - Vector3(0, 1.15, 0)
	_line(hook, cage + Vector3(0, 0.42, 0), 0.0, 0.05)
	_cage(cage)
	finish(holder, "LM_" + id, b.call("_cyl", maxf(block, 0.3), 3.0), _lift(1.5))
	# coast_light.gd finds the flame by this mesh, then draws its own.
	begin(at.x, at.y)
	KIT.box(st, Transform3D(), cage, Vector3(0.2, 0.3, 0.2), CORPSE)
	finish(holder, "LM_%s_light" % id)


## An iron fire cage, open enough that the flame is seen between its bars.
func _cage(at: Vector3) -> void:
	var tone := IRON * 1.5
	for q: Array in [[-0.38, 0.13], [-0.2, 0.27], [0.16, 0.27], [0.38, 0.1]]:
		_hoop(at + Vector3(0, q[0], 0), q[1], 0.026, tone)
	for k in range(6):
		var a := TAU * k / 6.0 + 0.3
		var bar := []
		for q: Vector2 in [
			Vector2(0.13, -0.38), Vector2(0.27, -0.2), Vector2(0.27, 0.16), Vector2(0.1, 0.38)
		]:
			bar.append(at + Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
		SHORE.tube(st, bar, [0.022, 0.022, 0.022, 0.022], tone, 4)


func _hoop(at: Vector3, r: float, thick: float, tone: Color) -> void:
	var pts := []
	var girth := []
	for k in range(13):
		pts.append(at + Vector3(cos(TAU * k / 12.0) * r, 0, sin(TAU * k / 12.0) * r))
		girth.append(thick)
	SHORE.tube(st, pts, girth, tone, 4)


## The fleet's cloth, laced to the yard and square to the camera. Heavy and sodden, it
## hangs in a few deep folds; the gales have had the hem out of it in tongues.
func _cloth(mid: Vector3, tilt: Vector3) -> void:
	var cols := 62
	var rows := 72
	var place := func(u: float, v: float) -> Vector3:
		var fold := 0.2 * sin(u * 13.0 + v * 1.6) + 0.08 * sin(u * 27.0 - v * 2.3)
		fold = fold * (0.25 + 0.75 * v) + 0.45 * v * v
		var drop := v * CLOTH_SIZE.y + 0.13 * absf(sin(u * PI * 7.0)) * (1.0 - v)
		var in_by := 1.0 - 0.05 * v
		var side := (u - 0.5) * CLOTH_SIZE.x * in_by
		return mid + tilt * side + Vector3(0, -0.14 - drop, 0) + OUT * (fold + 0.06)
	var skin := []
	for i in range(cols + 1):
		var row := []
		for j in range(rows + 1):
			var u := float(i) / cols
			var v := float(j) / rows
			var p: Vector3 = place.call(u, v)
			var du: Vector3 = place.call(u + 0.01, v) - place.call(u - 0.01, v)
			var dv: Vector3 = place.call(u, v + 0.01) - place.call(u, v - 0.01)
			var n := dv.cross(du).normalized()
			if n.dot(OUT) < 0.0:
				n = -n
			row.append([p, n, _dye(u, v)])
		skin.append(row)
	for i in range(cols):
		for j in range(rows):
			if _torn(float(i) / cols, float(j) / rows):
				continue
			var q := [skin[i][j], skin[i + 1][j], skin[i + 1][j + 1], skin[i][j + 1]]
			SHORE.face(st, q)
			SHORE.face(st, q.map(func(c: Array) -> Array: return [c[0], -c[1], c[2] * 0.6]))


func _torn(u: float, v: float) -> bool:
	# Tongues of cloth, longest at the lee side, with rents running up between them.
	var hem := 0.99 - 0.15 * absf(sin(u * 11.0 + 0.6)) - 0.05 * absf(sin(u * 29.0))
	hem -= 0.08 * smoothstep(0.45, 0.0, u)
	if v > hem:
		return true
	var edge := 0.012 + 0.03 * absf(sin(v * 17.0)) * v
	if u < edge or u > 1.0 - edge:
		return true
	for q: Vector3 in [Vector3(0.14, 0.45, 0.05), Vector3(0.87, 0.5, 0.05)]:
		var off := absf(u - q.x - 0.012 * sin(v * 31.0))
		if v > q.y and off < q.z * (v - q.y):
			return true
	return false


## Sea-dark, with the fleet's mark on it: a white oar broken in two over three waves. An
## invented mark; the waves are the ones on the Lord Admiral's own banner in the lair.
func _dye(u: float, v: float) -> Color:
	var wear: float = b.noise2.get_noise_2d(u * 90.0, v * 110.0)
	var tone := CLOTH * (1.05 + 0.35 * wear)
	tone *= 1.0 - 0.3 * smoothstep(0.55, 1.0, v)
	# A band of old red along the head and down both sides.
	if v < 0.035 or u < 0.055 or u > 0.945:
		tone = MADDER * (0.85 + 0.4 * wear)
	var white := BONE.lerp(CLOTH, clampf(0.08 + 0.55 * wear, 0.0, 0.5)) * 1.2
	tone = tone.lerp(white, _mark(Vector2((u - 0.5) * CLOTH_SIZE.x, v * CLOTH_SIZE.y)))
	tone.a = 0.0
	return tone


## How much of the mark covers `p`, 0 to 1, in metres from the middle of the cloth's head.
func _mark(p: Vector2) -> float:
	# Loom from the lower left, snapped; the blade has dropped out of line past the break.
	var loom := _on_line(p, Vector2(-1.35, 2.2), Vector2(-0.14, 1.2))
	var past := loom.y - (0.17 if loom.x < 0.12 else 0.1)
	# The blade is cut square across at its tip, and the break is a slant.
	var blade := _on_line(p, Vector2(0.2, 1.36), Vector2(1.4, 0.36))
	if blade.x > 0.0 and blade.x < 1.0:
		past = minf(past, blade.y - lerpf(0.1, 0.36, smoothstep(0.28, 0.5, blade.x)))
	for k in range(3):
		var off := absf(p.y - (2.62 + 0.37 * k + 0.11 * sin(p.x * 5.2 + k * 0.5))) - 0.085
		past = minf(past, maxf(off, absf(p.x) - 1.65 + 0.1 * k))
	return smoothstep(0.035, -0.035, past)


## How far along a to c the nearest point lies (0 to 1), and how far off it `p` is.
func _on_line(p: Vector2, a: Vector2, c: Vector2) -> Vector2:
	var t := clampf((p - a).dot(c - a) / (c - a).length_squared(), 0.0, 1.0)
	return Vector2(t, p.distance_to(a.lerp(c, t)))


# --- the court ----------------------------------------------------------------


## One side of the court as one mesh: every piece is drawn in its own frame and added.
func _court(holder: Node, id: String, posts: Array, oars: Array, shields: Array) -> void:
	begin(posts[1][0], posts[1][1])
	_home = xf
	_whole = st
	var solids := []  # [x, y, radius]
	for q: Array in posts:
		var at := Vector2(q[0], q[1])
		begin(at.x, at.y, null, rad_to_deg((FLOOR - at).angle()))
		if q[2] == "woman":
			# The lair's carver throws dice for her paint: load them (0 red, 2 white lead).
			var k := 1
			rng.seed = k
			while rng.randi() % 4 != q[4]:
				k += 1
				rng.seed = k
			rng.seed = k
			_l_figure_post(q[3])
		else:
			_stem_head(q[2], q[3])
		_gather()
		solids.append(Vector3(at.x, at.y, 0.35))
	for q: Array in oars:
		begin(q[0], q[1], [float(q[0]) + 1.0, float(q[1]) - 1.0])
		_stood_oar(q[2], q[3])
		_gather()
		solids.append(Vector3(q[0], q[1], 0.15))
	for q: Array in shields:
		begin(q[0], q[1], [float(q[0]) + 1.0, float(q[1]) - 0.7])
		_shield()
		_gather()
		solids.append(Vector3(q[0], q[1], 0.35))
	st = _whole
	xf = _home
	var node := finish(holder, id)
	for at: Vector3 in solids:
		var p := xf.affine_inverse() * w3(at.x, at.y, b.h_at(at.x, at.y) + 1.2)
		_solid(node, b.call("_cyl", at.z, 2.4), Transform3D(Basis(), p))


func _gather() -> void:
	_whole.append_from(st.commit(), 0, _home.affine_inverse() * xf)


## A stem post sawn off a ship and driven in to stand by itself, head toward the floor.
func _stem_head(kind: String, tall: float) -> void:
	var tone := CARVED * rng.randf_range(0.9, 1.15)
	var lean := rng.randf_range(-0.25, 0.25)
	var line := []
	for q: Vector2 in [
		Vector2(-0.5, -0.3), Vector2(-0.2, 0.25), Vector2(0.06, 0.55), Vector2(0.08, 0.84)
	]:
		line.append(on_ground(q.x * 1.3, 0, maxf(q.y, -0.1) * tall) + Vector3(0, 0, lean * q.y))
	var big := 0.55 + 0.17 * tall
	var thick := Vector2(0.28, 0.5)
	if kind == "curl":
		_curled(line, Vector3.LEFT, 0.44 * big, thick, tone)
	else:
		sweep(line, Vector3.BACK, thick, Vector2(0.28, 0.38) * big, tone)
		_ridge(line, Vector3.BACK, thick, Vector2(0.28, 0.38) * big)
		call("_" + kind, line[3], big, tone)
	# A band of old paint, and the stones that wedge it.
	var paint: Color = [MADDER, MADDER * 0.8, INDIGO * 1.4][rng.randi() % 3]
	var at: Vector3 = line[1].lerp(line[2], 0.45)
	var band := Vector2(0.36, 0.56)
	sweep([at, at.lerp(line[2], 0.5)], Vector3.BACK, band, band, paint)
	for k in range(6):
		var a := TAU * k / 6.0 + rng.randf() * 0.5
		var r := rng.randf_range(0.16, 0.34)
		var p := on_ground(cos(a) * 0.5 - 0.2, sin(a) * 0.45, r * 0.1)
		SHORE.stone(st, p, Vector3(r * 1.25, r * 0.75, r), BOULDER, rng, 3, 0.4)


## A raised band of carving down both flat sides of a timber, paler where hands and
## weather have been at it. It gives a plain post the light and dark of a carved one.
func _ridge(line: Array, side: Vector3, size: Vector2, size1: Vector2) -> void:
	var slim := Vector2(1.14, 0.42)
	sweep(line, side, size * slim, size1 * slim, SUNNED)


## A timber that ends in a scroll: `pts` runs up to where the curl begins, which then
## winds in on itself toward `ahead`, `r` across at its widest.
func _curled(pts: Array, ahead: Vector3, r: float, size: Vector2, tone: Color) -> void:
	var line := pts.duplicate()
	var eye: Vector3 = pts[-1] + ahead * r
	for k in range(1, 19):
		var a := PI - k * 0.5
		var far := r * (1.0 - 0.042 * k)
		line.append(eye + (ahead * cos(a) + Vector3.UP * sin(a)) * far)
	var side := ahead.cross(Vector3.UP)
	var last := Vector2(size.x * 0.8, r * 0.3)
	sweep(line, side, size, last, tone)
	_ridge(line, side, size, last)
	var boss := side * size.x * 0.62
	SHORE.tube(st, [eye - boss, eye + boss], [r * 0.26, r * 0.26], MADDER, 8)


## A sea-horse's head as a shipwright carves it: arched neck, deep cheek, long jaw, and a
## mane cut in teeth.
func _horse(at: Vector3, big: float, tone: Color) -> void:
	var p := func(x: float, y: float, z := 0.0) -> Vector3: return at + Vector3(x, y, z) * big
	var neck := Vector2(0.3, 0.44) * big
	sweep([at, p.call(0.0, 0.3), p.call(0.16, 0.56)], Vector3.BACK, neck, neck * 0.95, tone)
	# Cheek, then the muzzle out of it, then the jaw hung open under both.
	var cheek := Vector2(0.38, 0.5) * big
	var muzzle := Vector2(0.24, 0.24) * big
	sweep([p.call(0.02, 0.62), p.call(0.36, 0.44)], Vector3.BACK, cheek, cheek * 0.8, tone * 1.1)
	sweep(
		[p.call(0.34, 0.47), p.call(0.66, 0.3), p.call(0.98, 0.2)],
		Vector3.BACK,
		cheek * Vector2(0.75, 0.6),
		muzzle,
		tone * 1.1
	)
	sweep(
		[p.call(0.3, 0.2), p.call(0.72, -0.04)],
		Vector3.BACK,
		muzzle * Vector2(0.9, 0.7),
		muzzle * 0.5,
		tone * 0.9
	)
	for k in range(6):
		var root: Vector3 = p.call(0.0 - 0.05 * k, 0.72 - 0.25 * k)
		var tooth := Vector2(0.14, 0.24) * big
		var tip := root + Vector3(-0.34, 0.12, 0) * big
		sweep([root, tip], Vector3.BACK, tooth, tooth * 0.3, tone.lerp(MADDER, 0.5))
	for s: float in [-1.0, 1.0]:
		var ear := Vector2(0.1, 0.17) * big
		sweep(
			[p.call(0.04, 0.78, 0.13 * s), p.call(-0.1, 1.12, 0.17 * s)],
			Vector3.BACK,
			ear,
			ear * 0.3,
			tone
		)
		SHORE.stone(st, p.call(0.24, 0.6, 0.17 * s), Vector3.ONE * 0.08 * big, DARK, rng, 2)


## The great conger that other ships carried: a neck bent like a hook and a long mouth wide
## open on its teeth.
func _eel(at: Vector3, big: float, tone: Color) -> void:
	var p := func(x: float, y: float, z := 0.0) -> Vector3: return at + Vector3(x, y, z) * big
	var neck := Vector2(0.3, 0.42) * big
	sweep(
		[at, p.call(-0.04, 0.3), p.call(0.1, 0.56), p.call(0.34, 0.62)],
		Vector3.BACK,
		neck,
		neck * 1.1,
		tone
	)
	var upper := [p.call(0.3, 0.68), p.call(0.72, 0.76), p.call(1.12, 0.98), p.call(1.2, 1.14)]
	var lower := [p.call(0.28, 0.46), p.call(0.66, 0.28), p.call(0.98, 0.26)]
	sweep(upper, Vector3.BACK, Vector2(0.34, 0.3) * big, Vector2(0.14, 0.12) * big, tone * 1.1)
	sweep(lower, Vector3.BACK, Vector2(0.3, 0.2) * big, Vector2(0.14, 0.1) * big, tone * 0.95)
	sweep(
		[p.call(0.34, 0.56), p.call(0.8, 0.5)],
		Vector3.BACK,
		Vector2(0.18, 0.12) * big,
		Vector2(0.1, 0.05) * big,
		MADDER
	)
	for s: float in [-1.0, 1.0]:
		for k in range(4):
			var x := 0.56 + 0.15 * k
			var size := Vector2(0.06, 0.06) * big
			var gum: Vector3 = p.call(x, 0.64 + 0.09 * k, 0.1 * s)
			var tip := gum - Vector3(0, 0.17, 0) * big
			sweep([gum, tip], Vector3.BACK, size, size * 0.2, BONE)
		SHORE.stone(st, p.call(0.44, 0.76, 0.17 * s), Vector3.ONE * 0.08 * big, DARK, rng, 2)
	# A fin down its neck.
	for k in range(5):
		var root: Vector3 = p.call(0.16 - 0.1 * k, 0.78 - 0.24 * k)
		var tooth := Vector2(0.1, 0.26) * big
		var tip := root + Vector3(-0.28, 0.2, 0) * big
		sweep([root, tip], Vector3.BACK, tooth, tooth * 0.3, tone.lerp(INDIGO, 0.5))


## A sweep driven in by its handle, blade to the sky, its tip in her side's red.
func _stood_oar(tall: float, lean: float) -> void:
	var foot := on_ground(0, 0, -0.2)
	var way := Vector3(lean, 1.0, -0.08).normalized()
	var neck := foot + way * (tall - 1.1)
	var tone := SUNNED * 0.85
	round_wood([foot, neck], [0.06, 0.052], tone, 7)
	var thin := Vector2(0.12, 0.09)
	var wide := Vector2(0.36, 0.06)
	sweep([neck, neck + way * 0.35], Vector3.RIGHT, thin, wide, tone)
	sweep([neck + way * 0.35, neck + way * 0.95], Vector3.RIGHT, wide, wide, tone)
	sweep([neck + way * 0.95, neck + way * 1.3], Vector3.RIGHT, wide, wide * 0.8, MADDER * 1.2)


## A round limewood shield stood on its rim and leant back, its paint scoured and a piece
## split out of it.
func _shield() -> void:
	var r := 0.5
	var lie := Transform3D(Basis(Vector3.RIGHT, -0.3), on_ground(0, 0, r * 0.86))
	var out := lie.basis * Vector3.BACK
	var n := 24
	for k in range(4, n):
		var a := lie * (Vector3(cos(TAU * k / n), sin(TAU * k / n), 0) * r)
		var c := lie * (Vector3(cos(TAU * (k + 1) / n), sin(TAU * (k + 1) / n), 0) * r)
		var tone := MADDER.lerp(CARVED, 0.7 * dice(k / 3, 2.0)) * 1.2
		KIT.tri(st, lie.origin + out * 0.07, a, c, tone, out)
		KIT.tri(st, lie.origin - out * 0.02, a, c, GREY_OAK * 0.5, -out)
	var rim := []
	var girth := []
	for k in range(4, n + 1):
		rim.append(lie * (Vector3(cos(TAU * k / n), sin(TAU * k / n), 0) * r))
		girth.append(0.035)
	SHORE.tube(st, rim, girth, SUNNED * 0.9, 5)
	SHORE.stone(st, lie.origin + out * 0.08, Vector3.ONE * 0.13, IRON * 2.6, rng, 3)

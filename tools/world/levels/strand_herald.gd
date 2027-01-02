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
const HALL := Vector2(217.6, 142.8)
const HALL_TURN := 2.0
const HALL_SIZE := Vector3(5.0, 2.3, 4.3)
## Old paint on wet wood. Green rules here, so the reds have gone nearly to brown.
const RUSTED := Color(0.15, 0.078, 0.055, 0.0)
## Frames the sea and the sun have bleached; they have to stand out from a dark hillside.
const SUNNED := Color(0.44, 0.41, 0.35, 0.0)
const CARVED := Color(0.3, 0.265, 0.215, 0.0)
const CLOTH := Color(0.06, 0.088, 0.135, 0.0)
const CLOTH_SIZE := Vector2(5.4, 6.15)
## The mark on it was drawn on a cloth this many times smaller.
const MARK_SCALE := 1.255
const MARK_WHITE := Color(0.88, 0.87, 0.78, 0.0)
## Right across the picture, and straight out of it at the camera.
const ACROSS := Vector3(0.7071, 0.0, -0.7071)
const OUT := Vector3(0.7071, 0.0, 0.7071)
## Stem posts and figureheads in matched pairs, [x, y, kind, height]: eels either side of
## the banner, and along the north bank horses at the ends with the women between them. With
## the banner they make a half-ring; the camera's side and both lanes stay open.
const COURT: Array = [
	[219.2, 133.6, "eel", 2.9],
	[224.5, 138.9, "eel", 2.9],
	[225.0, 151.9, "horse", 3.0],
	[227.2, 152.5, "woman", 3.3, 2],
	[229.7, 152.5, "woman", 3.3, 2],
	[231.8, 152.2, "horse", 3.0],
]
## How much paler the salt has left what faces the sky: [by the banner's light, on the
## north bank, which has only the grey sky behind the dune].
const COURT_SALT := [1.35, 2.3]
## Her crew's sweeps and shields, left standing: [x, y, height, lean].
const OARS: Array = [[226.1, 153.7, 2.9, -0.12], [230.8, 153.7, 2.9, 0.12]]
const SHIELDS: Array = [[228.45, 151.9]]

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
var _salt := 1.0


## Everything at the inlet; `l` is the layout's banner, and the rest is set round it.
func herald(holder: Node, l: Dictionary) -> void:
	var at := Vector2(l["pos"][0], l["pos"][1])
	begin(HALL.x, HALL.y, null, HALL_TURN)
	_hall()
	_hall_solids(finish(holder, "Herald_hall"))
	_banner_mast(holder, String(l["id"]), at, float(l.get("block", 0.5)))
	_salt = COURT_SALT[0]
	_court(holder, "Herald_court_west", COURT.slice(0, 2), [], [])
	_salt = COURT_SALT[1]
	_court(holder, "Herald_court_north", COURT.slice(2), OARS, SHIELDS)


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
		[-1.4, 0.8, 0.0],
		[-0.5, 1.0, 0.0],
		[2.0, 0.9, 0.0],
		[3.55, 1.0, 0.5],
	]:
		for side: float in [-1.0, 1.0]:
			var top: float = q[1] if side < 0.0 else q[2]
			if top > 0.0:
				_rib(q[0], top, side)
	_hall_strakes()
	# Keel, and the stem that carries on up out of it into a curled head.
	var keel := [-4.5, -2.2, 0.0, 2.2, 3.9].map(
		func(x: float) -> Vector3: return _hall_lie() * Vector3(x, 0.0, 0.0)
	)
	sweep(keel, Vector3.BACK, Vector2(0.34, 0.4), Vector2(0.34, 0.4), WET_OAK * 1.5)
	var stem := PROW_LINE.map(
		func(p: Vector2) -> Vector3: return _hall_lie() * Vector3(p.x, p.y, 0.0)
	)
	_curled(stem, Vector3.LEFT, 0.66, Vector2(0.36, 0.64), CARVED * 0.8)
	_hall_floor()


func _rib(x: float, top: float, side: float) -> void:
	var pts := []
	var n := 11
	for k in range(n + 1):
		pts.append(_rib_at(x, top * k / n, side))
	var tone := SUNNED.lerp(GREY_OAK, 0.5 * dice(x, side)) * (0.72 if side < 0.0 else 0.6)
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
			tone = tone.lerp(RUSTED, 0.6)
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
	for k in range(12):
		var a := TAU * k / 12.0
		var big := rng.randf_range(0.3, 0.5)
		var at := on_ground(0.45 + cos(a) * 0.6, 2.9 + sin(a) * 0.6, big * 0.4)
		SHORE.stone(st, at, Vector3(big * 1.2, big, big), BOULDER * 1.2, rng, 3)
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
	# The heap behind the banner (_hall_floor) closes the gap between her and the cairn.
	var heap: Shape3D = b.call("_cyl", 1.0, 3.0)
	_solid(node, heap, Transform3D(Basis(), Vector3(0.45, 1.2, 2.9)))


# --- the banner ---------------------------------------------------------------


func _banner_mast(holder: Node, id: String, at: Vector2, block: float) -> void:
	begin(at.x, at.y)
	var head := Vector3(0.14, 8.15, 0.1)
	var foot := on_ground(0, 0, -0.5)
	round_wood([foot, foot.lerp(head, 0.5), head], [0.31, 0.27, 0.21], SUNNED * 0.8, 12)
	_snapped(head, (head - foot).normalized(), 0.2, 0.8)
	# The yard: whole on the side away from the fight, snapped short past the cloth on the
	# other, where the light hangs. It has slipped in its parrel and lies a little aslant.
	var mid := Vector3(0.12, 7.45, 0.09) + OUT * 0.34
	var tilt := (ACROSS + Vector3(0, 0.07, 0)).normalized()
	var left := mid - tilt * 3.3
	var right := mid + tilt * 3.5
	round_wood([left, mid, right], [0.11, 0.2, 0.16], SUNNED * 0.72, 10)
	_snapped(right, tilt, 0.15, 0.5)
	for k in range(5):
		var hoop := Vector3(0.12, 7.26 + 0.08 * k, 0.08) + OUT * 0.14
		_loop_round(hoop, Vector2(0.43, 0.43), 0.04)
	# One stay still holds it, away from the light.
	var hold := on_ground(-3.1, 1.0, 0.1)
	_line(left, hold, 0.15, 0.06)
	SHORE.stone(st, hold, Vector3(0.34, 0.26, 0.3), BOULDER * 1.3, rng, 3)
	_cloth(mid, tilt)
	# The mast is wedged in a cairn of ballast.
	for k in range(22):
		var a := TAU * k / 11.0 + 0.2
		var far := 0.5 if k >= 11 else 0.85
		var big := rng.randf_range(0.22, 0.38)
		var p := on_ground(cos(a) * far, sin(a) * far, 0.3 if k >= 11 else 0.06)
		SHORE.stone(st, p, Vector3(big * 1.15, big * 0.75, big), BOULDER * 1.35, rng, 3)
	var hook := right - tilt * 0.1
	var cage := hook - Vector3(0, 1.75, 0)
	_line(hook, cage + Vector3(0, 0.95, 0), 0.0, 0.07)
	_cage(cage)
	finish(holder, "LM_" + id, b.call("_cyl", maxf(block, 0.3), 3.0), _lift(1.5))
	# coast_light.gd finds the flame by this mesh, then draws its own.
	begin(at.x, at.y)
	KIT.box(st, Transform3D(), cage, Vector3(0.2, 0.3, 0.2), CORPSE)
	finish(holder, "LM_%s_light" % id)


## An iron cage as tall as a boy, open enough that the corpse-light in it is seen whole.
func _cage(at: Vector3) -> void:
	var tone := BRONZE_LIT * 1.5
	var ribs := [
		Vector2(0.24, -0.84),
		Vector2(0.62, -0.62),
		Vector2(0.7, 0.0),
		Vector2(0.55, 0.55),
		Vector2(0.12, 0.92)
	]
	# The pan it burns in hides the foot of the flame.
	var pan := at - Vector3(0, 0.84, 0)
	KIT.prism(st, Transform3D(), pan, 0.24, 0.58, 0.3, 14, tone * 0.7, tone * 0.4)
	for k: int in [0, 1, 3, 4]:  # none across the flame
		_hoop(at + Vector3(0, ribs[k].y, 0), ribs[k].x, 0.05, tone)
	for k in range(6):
		var a := TAU * k / 6.0 + 0.26
		var bar := ribs.map(
			func(q: Vector2) -> Vector3: return at + Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
		)
		SHORE.tube(st, bar, [0.04, 0.04, 0.04, 0.04, 0.04], tone, 4)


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
	var cols := 72
	var rows := 84
	var place := func(u: float, v: float) -> Vector3:
		var fold := _fold(u, v) * (0.35 + 0.65 * v) + 0.5 * v * v
		# Laced at six points, it sags between them, most where a lacing has gone.
		var sag := 0.2 + 0.3 * smoothstep(0.16, 0.0, absf(u - 0.27))
		var drop := v * CLOTH_SIZE.y + sag * absf(sin(u * PI * 6.0)) * pow(1.0 - v, 3.0)
		var in_by := 1.0 - 0.09 * v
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


## How far the cloth stands out of its own plane: a few heavy folds that wander as they fall.
func _fold(u: float, v: float) -> float:
	return 0.26 * sin(u * 15.0 + v * 2.6 + 0.9 * sin(v * 4.0)) + 0.09 * sin(u * 31.0 - v * 3.1)


func _torn(u: float, v: float) -> bool:
	# Tongues of cloth, longest at the lee side, with rents running up between them.
	var hem := 1.0 - 0.2 * absf(sin(u * 11.0 + 0.6)) - 0.07 * absf(sin(u * 29.0))
	hem -= 0.08 * smoothstep(0.45, 0.0, u)
	if v > hem:
		return true
	var edge := 0.01 + 0.05 * absf(sin(v * 13.0 + 7.0 * u)) * sqrt(v)
	if u < edge or u > 1.0 - edge:
		return true
	# Two holes worn through, one of them in the lowest wave.
	for q: Vector3 in [Vector3(0.3, 0.72, 0.03), Vector3(0.73, 0.5, 0.022)]:
		var d := Vector2(u - q.x, (v - q.y) * 0.6)
		if d.length() < q.z * (1.0 + 0.4 * sin(d.angle() * 3.0 + 1.0)):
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
		tone = RUSTED * (0.85 + 0.4 * wear)
	var white := MARK_WHITE.lerp(CLOTH, clampf(0.02 + 0.35 * wear, 0.0, 0.3))
	var at := Vector2((u - 0.5) * CLOTH_SIZE.x, v * CLOTH_SIZE.y) / MARK_SCALE
	var mark := _mark(at)
	tone = tone.lerp(white, mark)
	# What light there is lies on the crests; the hollows between them are nearly black.
	tone *= lerpf(lerpf(0.4, 0.68, mark), 1.15, smoothstep(-0.24, 0.16, _fold(u, v)))
	tone.a = 0.0
	return tone


## How much of the mark covers `p`, 0 to 1, in metres (of the smaller
## cloth) from the middle of its head.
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
	begin(posts[0][0], posts[0][1])
	_home = xf
	_whole = st
	var solids := []  # [x, y, radius]
	for q: Array in posts:
		var at := Vector2(q[0], q[1])
		begin(at.x, at.y, null, rad_to_deg((FLOOR - at).angle()))
		if q[2] == "woman":
			# The lair's carver throws dice for her paint: load them (0 red, 2 white).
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


## Add the piece just drawn to its court, weathered: pale salt on what faces the sky, dark
## under it, and the foot of it wet. At the game's distance that is what shows its shape.
func _gather() -> void:
	var arrays := st.commit().surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for k in range(colors.size()):
		var up := normals[k].y
		var wedge := is_equal_approx(snappedf(colors[k].a, 0.001), SHORE.WORN) and points[k].y < 0.7
		if wedge:
			continue  # the stones at its foot stay as dark as the ground
		var gain := lerpf(1.0, _salt, smoothstep(-0.1, 0.6, up))
		gain *= 1.0 + (_salt - 1.0) * 0.95 * maxf((xf.basis * normals[k]).dot(OUT), 0.0)
		gain *= lerpf(0.42, 1.0, smoothstep(-0.7, 0.05, up))
		gain *= lerpf(0.6, 1.0, smoothstep(0.1, 1.1, points[k].y))
		var tone := colors[k] * gain
		tone.a = colors[k].a
		colors[k] = tone
	arrays[Mesh.ARRAY_COLOR] = colors
	var worn := ArrayMesh.new()
	worn.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_whole.append_from(worn, 0, _home.affine_inverse() * xf)


## A stem post sawn off a ship and driven in to stand by itself, head toward the floor.
func _stem_head(kind: String, tall: float) -> void:
	var tone := CARVED * rng.randf_range(0.95, 1.1)
	var lean := 0.34 * (1.0 if rng.randf() < 0.5 else -1.0)
	var line := []
	for q: Vector2 in [
		Vector2(-0.5, -0.3),
		Vector2(-0.3, 0.16),
		Vector2(-0.06, 0.4),
		Vector2(0.06, 0.62),
		Vector2(0.06, 0.8)
	]:
		line.append(on_ground(q.x * 1.5, 0, maxf(q.y, -0.1) * tall) + Vector3(0, 0, lean * q.y))
	var big := 0.66 + 0.2 * tall
	_hewn_post(
		line,
		[
			Vector2(0.24, 0.36),
			Vector2(0.23, 0.34),
			Vector2(0.2, 0.28),
			Vector2(0.17, 0.22) * big,
			Vector2(0.16, 0.2) * big
		],
		tone
	)
	call("_" + kind, line[4], big, tone)
	# What is left of a painted band, and a shake the weather has opened down the grain.
	for k in range(3):
		var at: Vector3 = line[2].lerp(line[3], 0.1 + 0.34 * k)
		var up: Vector3 = (line[3] - line[2]).normalized()
		var band := Vector2(0.46, 0.64) * (1.0 - 0.06 * k)
		sweep([at, at + up * 0.09], Vector3.BACK, band, band, RUSTED if k != 1 else tone * 0.5)
	for s: float in [-1.0, 1.0]:
		var off := Vector3(0.04, 0, 0.215 * s)
		sweep(
			[line[1] + off, line[1].lerp(line[2], 0.8) + off * Vector3(1, 1, 0.9)],
			Vector3.RIGHT,
			Vector2(0.07, 0.05),
			Vector2(0.02, 0.03),
			DARK
		)
	for k in range(6):
		var a := TAU * k / 6.0 + rng.randf() * 0.5
		var r := rng.randf_range(0.16, 0.34)
		var p := on_ground(cos(a) * 0.5 - 0.3, sin(a) * 0.45, r * 0.1)
		SHORE.stone(st, p, Vector3(r * 1.25, r * 0.75, r), BOULDER, rng, 3, 0.4)


## A timber shaped with an adze: eight flat cuts round, `half` its half width and half
## depth at each point, no two rings quite true, and every cut its own plane of light.
func _hewn_post(pts: Array, half: Array, tone: Color) -> void:
	var rings := []
	var last := pts.size() - 1
	for k in range(pts.size()):
		var fwd: Vector3 = (pts[mini(k + 1, last)] - pts[maxi(k - 1, 0)]).normalized()
		var side := (Vector3.BACK - fwd * fwd.z).normalized()
		var over := side.cross(fwd)
		var ring := []
		for j in range(8):
			var a := TAU * (j + 0.5) / 8.0
			# Squarer than round, with a chip out of it here and there.
			var cut := 1.06 - (0.2 if rng.randf() < 0.14 else 0.0) + rng.randf_range(-0.04, 0.04)
			ring.append(pts[k] + (side * cos(a) * half[k].x + over * sin(a) * half[k].y) * cut)
		rings.append(ring)
	for k in range(last):
		var mid: Vector3 = (pts[k] + pts[k + 1]) * 0.5
		grain(pts[k + 1] - pts[k])
		for j in range(8):
			var q := [
				rings[k][j], rings[k][(j + 1) % 8], rings[k + 1][(j + 1) % 8], rings[k + 1][j]
			]
			var n := (q[2] - q[0] as Vector3).cross(q[3] - q[1]).normalized()
			if n.dot((q[0] + q[2]) * 0.5 - mid) < 0.0:
				n = -n
			var c := tone * rng.randf_range(0.88, 1.12)
			SHORE.face(st, q.map(func(p: Vector3) -> Array: return [p, n, c]))
	no_grain()
	for k: int in [0, last]:
		var out: Vector3 = (pts[0] - pts[1] if k == 0 else pts[last] - pts[last - 1]).normalized()
		for j in range(8):
			KIT.tri(st, pts[k], rings[k][j], rings[k][(j + 1) % 8], tone * 1.1, out)


## An eye cut deep: a black hollow as long as a hand, under a heavy brow that overhangs it.
func _socket(at: Vector3, s: float, big: float, tone: Color) -> void:
	for k in range(2):
		var size := Vector3(0.15 - 0.05 * k, 0.085, 0.05 + 0.03 * k) * big
		SHORE.stone(st, at + Vector3(0.05 * k, 0, 0) * big, size, DARK, rng, 3)
	var out := Vector3(0, 0, s * 0.05) * big
	_hewn_post(
		[
			at + Vector3(-0.2, 0.06, 0) * big,
			at + Vector3(0.02, 0.15, 0) * big + out,
			at + Vector3(0.26, 0.05, 0) * big
		],
		[Vector2(0.03, 0.03) * big, Vector2(0.075, 0.06) * big, Vector2(0.03, 0.03) * big],
		tone * 1.1
	)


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
	SHORE.tube(st, [eye - boss, eye + boss], [r * 0.26, r * 0.26], RUSTED, 8)


## A sea-horse's head as a shipwright carves it: arched neck, deep cheek, long tapering
## muzzle with the jaw hung open, and a hogged mane. The sea has had one ear.
func _horse(at: Vector3, big: float, tone: Color) -> void:
	var p := func(x: float, y: float, z := 0.0) -> Vector3: return at + Vector3(x, y, z) * big
	var half := func(x: float, y: float) -> Vector2: return Vector2(x, y) * big
	_hewn_post(
		[p.call(0, -0.05), p.call(-0.04, 0.3), p.call(0.08, 0.6), p.call(0.26, 0.66)],
		[half.call(0.16, 0.2), half.call(0.16, 0.24), half.call(0.17, 0.25), half.call(0.14, 0.2)],
		tone
	)
	_hewn_post(
		[
			p.call(0.06, 0.72),
			p.call(0.28, 0.58),
			p.call(0.55, 0.38),
			p.call(0.82, 0.2),
			p.call(0.98, 0.07)
		],
		[
			half.call(0.14, 0.15),
			half.call(0.2, 0.25),
			half.call(0.13, 0.16),
			half.call(0.12, 0.13),
			half.call(0.07, 0.07)
		],
		tone * 1.1
	)
	_hewn_post(
		[p.call(0.2, 0.34), p.call(0.42, 0.12), p.call(0.66, -0.1)],
		[half.call(0.13, 0.12), half.call(0.09, 0.07), half.call(0.05, 0.04)],
		tone * 0.85
	)
	_hewn_post(
		[p.call(0.3, 0.32), p.call(0.72, 0.05)],
		[half.call(0.08, 0.07), half.call(0.05, 0.03)],
		DARK
	)
	# The mane: one fin along the crest, notched, standing off the neck.
	for k in range(6):
		var t := k / 5.0
		var root: Vector3 = p.call(lerpf(0.04, -0.2, smoothstep(0.0, 0.6, t)), 0.84 - 0.78 * t)
		var tip := root + Vector3(-0.28 + 0.1 * t, 0.16 - 0.1 * t, 0) * big
		_hewn_post([root, tip], [half.call(0.06, 0.13), half.call(0.02, 0.05)], tone * 0.8)
	var lost := 1.0 if rng.randf() < 0.5 else -1.0
	for s: float in [-1.0, 1.0]:
		var tip: Vector3 = p.call(0.0, 1.16, 0.17 * s) if s != lost else p.call(0.06, 0.9, 0.12 * s)
		_hewn_post(
			[p.call(0.08, 0.78, 0.1 * s), tip], [half.call(0.06, 0.09), half.call(0.02, 0.02)], tone
		)
		_socket(p.call(0.3, 0.64, 0.17 * s), s, big, tone)
		SHORE.stone(st, p.call(0.84, 0.23, 0.1 * s), Vector3.ONE * 0.05 * big, DARK, rng, 2)


## The great conger that other ships carried: a thick neck bent like a hook, and a long
## mouth wide open on what teeth it has left.
func _eel(at: Vector3, big: float, tone: Color) -> void:
	var p := func(x: float, y: float, z := 0.0) -> Vector3: return at + Vector3(x, y, z) * big
	var half := func(x: float, y: float) -> Vector2: return Vector2(x, y) * big
	_hewn_post(
		[p.call(0, -0.05), p.call(-0.12, 0.24), p.call(-0.06, 0.54), p.call(0.16, 0.7)],
		[half.call(0.16, 0.2), half.call(0.17, 0.22), half.call(0.18, 0.23), half.call(0.19, 0.22)],
		tone
	)
	_hewn_post(
		[
			p.call(0.02, 0.74),
			p.call(0.3, 0.8),
			p.call(0.66, 0.8),
			p.call(0.98, 0.9),
			p.call(1.14, 1.04)
		],
		[
			half.call(0.17, 0.14),
			half.call(0.21, 0.17),
			half.call(0.15, 0.1),
			half.call(0.11, 0.07),
			half.call(0.05, 0.05)
		],
		tone * 1.1
	)
	_hewn_post(
		[p.call(0.1, 0.52), p.call(0.4, 0.36), p.call(0.7, 0.2), p.call(0.92, 0.22)],
		[half.call(0.17, 0.12), half.call(0.14, 0.09), half.call(0.1, 0.06), half.call(0.05, 0.05)],
		tone * 0.9
	)
	_hewn_post(
		[p.call(0.18, 0.62), p.call(0.62, 0.54)],
		[half.call(0.13, 0.13), half.call(0.03, 0.05)],
		DARK
	)
	for s: float in [-1.0, 1.0]:
		for k in range(4):
			if rng.randf() < 0.25:
				continue
			var t := k / 3.0
			var gum: Vector3 = p.call(lerpf(0.5, 0.98, t), lerpf(0.74, 0.86, t), 0.09 * s)
			var tip := gum + Vector3(-0.04, -0.2, 0) * big
			_hewn_post([gum, tip], [half.call(0.035, 0.035), half.call(0.008, 0.008)], BONE)
		_socket(p.call(0.3, 0.86, 0.19 * s), s, big, tone)
	# A fin down its neck.
	for k in range(5):
		var t := k / 4.0
		var root: Vector3 = p.call(lerpf(0.0, -0.28, smoothstep(0.0, 0.5, t)), 0.86 - 0.72 * t)
		var tip := root + Vector3(-0.3, 0.2 - 0.14 * t, 0) * big
		_hewn_post([root, tip], [half.call(0.04, 0.15), half.call(0.015, 0.03)], tone * 0.75)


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
	sweep([neck + way * 0.95, neck + way * 1.3], Vector3.RIGHT, wide, wide * 0.8, RUSTED * 1.3)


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
		var tone := RUSTED.lerp(CARVED, 0.7 * dice(k / 3, 2.0)) * 1.2
		KIT.tri(st, lie.origin + out * 0.07, a, c, tone, out)
		KIT.tri(st, lie.origin - out * 0.02, a, c, GREY_OAK * 0.5, -out)
	var rim := []
	var girth := []
	for k in range(4, n + 1):
		rim.append(lie * (Vector3(cos(TAU * k / n), sin(TAU * k / n), 0) * r))
		girth.append(0.035)
	SHORE.tube(st, rim, girth, SUNNED * 0.9, 5)
	SHORE.stone(st, lie.origin + out * 0.08, Vector3.ONE * 0.13, IRON * 2.6, rng, 3)

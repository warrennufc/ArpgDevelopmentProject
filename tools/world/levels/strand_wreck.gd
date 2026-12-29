extends "res://tools/world/levels/strand_timber.gd"
## Where the game opens (World & Levels tool, not shipped): the exile galley driven up
## the Drowned Strand, her mast and sail down across the sand, the first camp and what
## came ashore from her hold. Called by dress_strand.gd. Reference: the starting-wreck
## concept pack (01 the wreck, 02 the way inland). Original work.

const DIM := Vector3(17.0, 4.5, 2.25)
## Undyed wool that has been to sea, and the madder stripe the salt has all but had.
const SAILCLOTH := Color(0.36, 0.32, 0.25, 0.0)
const SAIL_STRIPE := Color(0.2, 0.07, 0.048, 0.0)
const DRIFTWOOD := Color(0.36, 0.335, 0.29, 0.0)
const MARRAM := Color(0.2, 0.21, 0.12, 0.0)

## Casks the falling sail caught on (local x and z).
const CAUGHT: Array[Vector3] = [Vector3(-2.6, 0, 4.0), Vector3(-0.9, 0, 3.7), Vector3(-3.3, 0, 4.9)]

# --- the exile galley ---------------------------------------------------------


func _galley(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	## 17 m, driven up the beach bow first and heeled off the wind. Her bow has opened
	## on the landward side, so the planks stand away from the stem and the frames show;
	## her mast is gone by the board and the sea still runs in and out of her stern.
	begin(x, y, null, yaw)
	var lie := _lie()
	timber = Color.WHITE
	_planking(lie, DIM, -1.0, 0.97, _breach, MADDER * 0.8)
	_frames(lie, DIM, -0.92, 0.9, 0.62, 0.22)
	_posts(lie)
	_rails(lie)
	_sprung_planks(lie)
	_inboard(lie)
	_steering_oar(lie)
	# Shrouds trailing over the side.
	for u: float in [-1.4, -0.4, 1.9]:
		var rail := lie * _skin_pt(DIM, u * 2.0 / DIM.x, 1.0, 1.0, 1.02)
		_line(rail, on_ground(u + 0.6, 3.1 + absf(u) * 0.3, 0.05), 0.12, 0.05)
	_wreckage()
	timber = Color.WHITE
	var box := BoxShape3D.new()
	box.size = Vector3(15.5, 2.6, 3.4)
	finish(holder, "LM_" + id, box, _lift(0.9))
	_mast_and_yard(holder, id, x, y, yaw)
	_sail(holder, id, x, y, yaw)


## How she lies: bow up the beach, heeled to seaward.
func _lie() -> Transform3D:
	return Transform3D(
		Basis(Vector3.BACK, deg_to_rad(5.0)) * Basis(Vector3.RIGHT, deg_to_rad(-12.0)),
		Vector3(0.0, 1.75, 0.0)
	)


## Where the sea has had her planks: `side` 1 is landward, `th` runs keel 0 to rail 1.
func _breach(side: float, th: float, e: float) -> bool:
	var u := e * DIM.x * 0.5
	var lane := dice(roundf(th * 20.0), side)
	if side < 0.0:
		return e > 0.93 - 0.1 * lane or (th > 0.72 and absf(u + 3.6 - lane) < 0.8)
	# The bow has burst: strake after strake ends short of the stem.
	if e > 0.84 - 0.24 * lane - 0.1 * th:
		return true
	# And a hole amidships where she came down on the reef.
	var hole := Vector2((u - 2.6) / (1.15 + 0.5 * lane), (th - 0.66) / 0.2).length()
	return hole < 1.0


func _posts(lie: Transform3D) -> void:
	var across := lie.basis * Vector3.BACK
	var keel := []
	for k in range(12):
		keel.append(lie * _skin_pt(DIM, lerpf(-0.97, 0.96, k / 11.0), 0.0, 1.0, 1.05))
	sweep(keel, across, Vector2(0.24, 0.3), Vector2(0.24, 0.3), PAYED * 1.5)
	# The stem rises out of the keel in one long curve and hooks in at its head.
	var stem := []
	for k in range(15):
		var t := k / 14.0
		var out := (
			7.75 + 1.75 * sin(minf(t * 1.75, 1.75)) - 1.0 * pow(maxf(t - 0.72, 0.0) / 0.28, 1.7)
		)
		stem.append(lie * Vector3(out, lerpf(-1.85, 4.55, pow(t, 0.92)), 0.0))
	sweep(stem, across, Vector2(0.25, 0.52), Vector2(0.15, 0.26), WET_OAK * 1.55)
	# Bands cut round her head, as on the grave slabs, and the forestay's iron ring.
	for k: int in [9, 10, 12]:
		var way: Vector3 = (stem[k + 1] - stem[k]).normalized()
		var size := Vector2(0.25, 0.4)
		sweep([stem[k], stem[k] + way * 0.09], across, size, size, WET_OAK * 2.1)
	var stern := []
	for k in range(9):
		var t := k / 8.0
		stern.append(lie * Vector3(-7.9 - 0.5 * sin(t * 1.6), lerpf(-1.75, 1.6, t), 0.0))
	sweep(stern, across, Vector2(0.24, 0.5), Vector2(0.2, 0.36), WET_OAK * 1.4)
	_line(stem[11], lie * Vector3(0.56, 1.25, 0.0), 0.75, 0.06)


## The gunwale, capped and grey with handling, broken where the strake under it is.
func _rails(lie: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		var run := []
		for k in range(61):
			var e := lerpf(-0.97, 0.94, k / 60.0)
			var out: bool = k == 60 or _breach(side, 0.95, e)
			if not out:
				run.append(lie * (_skin_pt(DIM, e, 1.0, side, 1.0) + Vector3(0, 0.03, 0)))
			elif run.size() > 2:
				var up := lie.basis * Vector3.UP
				sweep(run, up, Vector2(0.09, 0.17), Vector2(0.09, 0.17), GREY_OAK * 0.85)
				run = []
			else:
				run = []
	# Tholes where the oars worked, two to a bench.
	for k in range(7):
		var u := -5.7 + k * 1.75
		for side: float in [-1.0, 1.0]:
			for off: float in [0.32, 0.6]:
				var e := (u + off) * 2.0 / DIM.x
				if _breach(side, 0.95, e):
					continue
				var p := lie * _skin_pt(DIM, e, 1.0, side, 1.0)
				round_wood([p, p + lie.basis * Vector3(0, 0.24, 0)], [0.03, 0.022], TORN * 0.8, 5)


## Three strakes that let go of the stem but not of the frames, bowed out over the sand.
func _sprung_planks(lie: Transform3D) -> void:
	for q: Array in [[0.38, 2.3, 0.55], [0.6, 1.9, 0.95], [0.86, 2.6, 0.3]]:
		var from := 0.62
		var pts := []
		for k in range(8):
			var t := k / 7.0
			var e := from + t * float(q[1]) * 2.0 / DIM.x
			var p := _skin_pt(DIM, minf(e, 0.96), q[0], 1.0, 1.03)
			var away := pow(t, 1.8) * float(q[2])
			var at: Vector3 = lie * (p + Vector3(0, -away * 0.35, away + 0.05))
			at.y = maxf(at.y, ground(at.x, at.z) + 0.05)
			pts.append(at)
		var up := lie.basis * Vector3(0, 1, 0.25)
		var tone := WET_OAK * rng.randf_range(1.3, 1.7)
		sweep(pts, up, Vector2(0.24, 0.045), Vector2(0.22, 0.04), tone)
		var way: Vector3 = (pts[7] - pts[6]).normalized()
		var half := up.normalized() * 0.11
		_tear(pts[7] - half, pts[7] + half, way, lie.basis * Vector3.BACK, 0.5, tone)


func _inboard(lie: Transform3D) -> void:
	# A dark bilge, bottom boards half floated off over it.
	KIT.quad(
		st,
		lie * Vector3(-7.4, -1.62, -1.3),
		lie * Vector3(6.6, -1.62, -1.3),
		lie * Vector3(6.6, -1.62, 1.3),
		lie * Vector3(-7.4, -1.62, 1.3),
		DARK * 2.0,
		Vector3.UP
	)
	for k in range(9):
		var z := (k - 4) * 0.33
		for run: Array in [[-6.4, -2.2], [-1.9, 1.7], [2.0, 5.6]]:
			if rng.randf() < 0.22:
				continue
			var lift := -1.5 + 0.05 * absf(k - 4.0)
			var a := Vector3(run[0] + rng.randf_range(0.0, 0.7), lift + 0.02 * k, z)
			var c := Vector3(run[1] - rng.randf_range(0.0, 0.9), lift + rng.randf() * 0.1, z)
			var tone := WET_OAK * rng.randf_range(0.7, 1.15)
			plank(lie * a, lie * c, 0.27, tone, 0.0, rng.randf() < 0.3)
	# Rowing benches: two sprung and hanging, one snapped across.
	for k in range(7):
		var u := -5.7 + k * 1.75
		var half := absf(_skin_pt(DIM, u * 2.0 / DIM.x, 0.86, 1.0, 0.9).z)
		var drop := 0.75 if k in [2, 5] else 0.0
		var a := lie * Vector3(u, -0.42, -half)
		var c := lie * Vector3(u + drop * 0.25, -0.42 - drop, half)
		var tone := GREY_OAK * rng.randf_range(0.62, 0.95)
		if k == 4:
			plank(a, a.lerp(c, 0.42) - Vector3(0, 0.12, 0), 0.3, tone, 0.0, true)
			plank(c, c.lerp(a, 0.38) - Vector3(0, 0.22, 0), 0.3, tone, 0.0, true)
		else:
			sweep([a, c], lie.basis * Vector3.RIGHT, Vector2(0.3, 0.07), Vector2(0.3, 0.07), tone)
	# The mast broke a man's height above the thwarts and left her in splinters.
	var foot := lie * Vector3(0.5, -1.5, 0.0)
	var broke := lie * Vector3(0.56, 1.05, 0.0)
	round_wood([foot, broke], [0.23, 0.205], WET_OAK * 1.7, 12)
	_snapped(broke, broke - foot, 0.2, 0.85)
	# Casks and ballast that never left her.
	cask(lie * Vector3(-3.1, -1.4, 0.35), true, 0.5)
	cask(lie * Vector3(-4.2, -1.4, -0.3), true, 1.3)
	for k in range(30):
		var at := lie * Vector3(rng.randf_range(-5.5, 5.2), -1.45, rng.randf_range(-0.9, 0.9))
		SHORE.stone(st, at, Vector3(0.22, 0.15, 0.18), BOULDER * rng.randf_range(0.8, 1.6), rng)


## Her steering oar, still in its withy on the landward quarter, blade in the sand.
func _steering_oar(lie: Transform3D) -> void:
	var held := lie * _skin_pt(DIM, -0.8, 1.0, 1.0, 1.12)
	var foot := on_ground(held.x - 1.15, held.z + 0.95, 0.0)
	var way := (held - foot).normalized()
	round_wood([foot + way * 1.5, held, held + way * 1.15], [0.075, 0.07, 0.05], WET_OAK * 1.8, 8)
	var flat := way.cross(Vector3(0.3, 0, 1)).normalized()
	var blade := []
	for k in range(6):
		blade.append(foot + way * (1.75 - k * 0.4))
	sweep(blade, flat, Vector2(0.16, 0.075), Vector2(0.52, 0.045), WET_OAK * 1.6)
	var loop := []
	var thick := []
	for k in range(13):
		var ang := TAU * k / 12.0
		var out := flat * cos(ang) * 0.12 + way.cross(flat) * sin(ang) * 0.2
		loop.append(held + out + way * 0.03 * sin(k * 2.0))
		thick.append(0.028)
	SHORE.tube(st, loop, thick, WITHY, 5)


## What burst out of her: planks up the sand off the bow, and shingle washed in under her.
func _wreckage() -> void:
	for k in range(15):
		var u := rng.randf_range(3.6, 9.0)
		var z := rng.randf_range(2.4, 4.8)
		var turn := rng.randf_range(-0.8, 0.8)
		var way := Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(0.6, 1.5)
		var tone := WET_OAK.lerp(GREY_OAK * 0.8, rng.randf()) * rng.randf_range(1.0, 1.5)
		plank(
			on_ground(u - way.x, z - way.z, 0.04),
			on_ground(u + way.x, z + way.z, rng.randf_range(0.05, 0.26)),
			rng.randf_range(0.17, 0.27),
			tone,
			rng.randf_range(-0.25, 0.25),
			k % 3 != 0
		)
	for k in range(3):
		# A frame or two among them.
		var at := Vector2(rng.randf_range(5.0, 8.5), rng.randf_range(3.0, 5.0))
		var pts := []
		for j in range(6):
			var a := j / 5.0 * 1.3 + k
			pts.append(on_ground(at.x + cos(a) * 1.1, at.y + sin(a) * 1.1, 0.08))
		sweep(pts, Vector3.UP, Vector2(0.13, 0.13), Vector2(0.1, 0.1), WET_OAK * 1.3)
	for k in range(70):
		var u := rng.randf_range(-6.8, 6.4)
		var big := 0.06 + 0.22 * pow(rng.randf(), 2.4)
		var at := on_ground(u, 1.75 + absf(rng.randfn(0.0, 0.5)), -big * 0.1)
		var tone := BOULDER * rng.randf_range(0.6, 1.25)
		SHORE.stone(st, at, Vector3(big * 1.2, big * 0.7, big), tone, rng, 2 if big < 0.2 else 3)


## Mast and yard as they fell, down over the landward rail, and the casks the sail caught
## on. All solid. The sail is a prop of its own, so its cloth can be told from these.
func _mast_and_yard(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	begin(x, y, null, yaw)
	var lay := _fallen()
	var top: Vector3 = lay["top"]
	var tip: Vector3 = lay["tip"]
	var way := (tip - top).normalized()
	round_wood([top, top.lerp(tip, 0.5), tip], [0.205, 0.18, 0.125], WET_OAK * 1.75, 13)
	_snapped(top, -way, 0.2, 0.7)
	for t: float in [0.3, 0.62, 0.93]:
		var p := top.lerp(tip, t)
		var turn := Transform3D(Basis(Quaternion(Vector3.UP, way)), p)
		for k in range(4):
			var r := lerpf(0.215, 0.145, t)
			KIT.prism(st, turn, Vector3(0, k * 0.055, 0), r, r, 0.045, 11, ROPE * 0.7, ROPE)
	_line(tip, on_ground(5.4, 8.6, 0.04), 0.0)
	_coil(4.3, 9.0, 0.36)
	var box := BoxShape3D.new()
	box.size = Vector3(top.distance_to(tip), 0.4, 0.4)
	var axis := Basis(way, way.cross(Vector3.FORWARD).normalized(), Vector3.ZERO)
	axis.z = axis.x.cross(axis.y)
	var y0: Vector3 = lay["y0"]
	var y1: Vector3 = lay["y1"]
	round_wood([y0, y0.lerp(y1, 0.5), y1], [0.075, 0.1, 0.07], GREY_OAK * 0.95, 9)
	for k in range(13):
		var p := y0.lerp(y1, lerpf(0.06, 0.9, k / 12.0))
		var turn := Transform3D(Basis(Quaternion(Vector3.UP, (y1 - y0).normalized())), p)
		KIT.prism(st, turn, Vector3.ZERO, 0.125, 0.125, 0.05, 8, ROPE * 0.8, ROPE)
	_line(y1, on_ground(6.3, 5.3, 0.04), 0.12)
	for q: Vector3 in CAUGHT:
		cask(on_ground(q.x, q.z), true, q.x)
	var node := finish(holder, "LM_%s_mast" % id, box, Transform3D(axis, (top + tip) * 0.5))
	# The yard's end stands off the sand past the sail, at shin height.
	var end := BoxShape3D.new()
	end.size = Vector3(2.4, 0.9, 0.3)
	var out := y1 - y0
	_solid(node, end, Transform3D(Basis(Vector3.UP, -atan2(out.z, out.x)), y0.lerp(y1, 0.87)))


func _fallen() -> Dictionary:
	# The mast rests on the rail, and its torn butt hangs inboard of it.
	var tip := on_ground(2.9, 10.8, 0.14)
	var rail := _lie() * _skin_pt(DIM, 1.1 * 2.0 / DIM.x, 1.0, 1.0, 1.0) + Vector3(0, 0.26, 0)
	return {
		"top": rail + (rail - tip).normalized() * 0.95,
		"tip": tip,
		"y0": on_ground(-4.4, 5.6, 0.13),
		"y1": on_ground(4.9, 6.9, 0.62),
	}


## The square sail, still laced to its yard: it came down over the mast and the casks it
## had dragged out, sodden, and lies as it fell (cloth_drape.gd lets it fall).
func _sail(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	begin(x, y, null, yaw)
	var lay := _fallen()
	var y0: Vector3 = lay["y0"]
	var y1: Vector3 = lay["y1"]
	var noise: FastNoiseLite = b.noise2
	var a := y0.lerp(y1, 0.06)
	var c := y0.lerp(y1, 0.9)
	var sail: RefCounted = (DRAPE.new(
		72,
		54,
		Vector2(8.7, 4.7),
		func(u: float, v: float) -> Vector3:
			# It starts gathered along the yard and slung over toward her side.
			var p := a.lerp(c, u) + Vector3(0, 0.12, 0)
			var out := v * 3.75
			p += Vector3(-0.35 * v + 0.5 * v * sin(u * 5.0), 0, -out)
			p.y += 0.95 * sin(minf(v * 2.4, 1.0) * PI * 0.5)
			p.y += 0.7 * noise.get_noise_2d(u * 26.0, v * 13.0) * minf(v * 4.0, 1.0)
			return p
	))
	# Air and slack hold it up off the sand in long folds that run to the yard.
	sail.ground = func(px: float, pz: float) -> float:
		var drift := noise.get_noise_2d(px * 1.4, pz * 1.4) * 2.6
		var fold := 0.5 + 0.5 * sin(px * 4.3 + drift + pz * 0.5)
		var tall := 0.16 + 0.22 * noise.get_noise_2d(px * 2.0 + 40.0, pz * 1.2)
		return ground(px, pz) + maxf(tall, 0.03) * fold * fold
	sail.bars = [[y0, y1, 0.13], [lay["top"], lay["tip"], 0.24]]
	for q: Vector3 in CAUGHT:
		var on := on_ground(q.x, q.z, 0.31)
		var along := Basis(Vector3.UP, q.x) * Vector3.LEFT * 0.34
		sail.bars.append([on - along, on + along, 0.37])
	# Laced to the yard every third hand, and torn free along one stretch of it.
	for i in range(0, 73, 3):
		if i < 42 or i > 54:
			sail.pin(i, 0)
	sail.settle(200)
	sail.draw(st, _sail_dye, false)
	# Low, so he walks round a sodden sail and not through it.
	var box := BoxShape3D.new()
	box.size = Vector3(8.4, 0.9, 3.2)
	var mid := on_ground(-0.6, 4.6, 0.2)
	finish(holder, "LM_%s_sail" % id, box, Transform3D(Basis(Vector3.UP, -0.14), mid))


func _sail_dye(u: float, v: float, p: Vector3, crest: float) -> Color:
	var noise: FastNoiseLite = b.noise2
	var band := fposmod(u * 6.0 + 0.05 * noise.get_noise_2d(u * 50.0, v * 50.0), 1.0)
	var dyed := smoothstep(0.52, 0.55, band) * smoothstep(1.0, 0.97, band)
	# Salt, sun and one storm too many have been at the madder.
	var worn := 0.62 + 0.55 * noise.get_noise_2d(u * 30.0, v * 26.0)
	var c := SAILCLOTH.lerp(SAIL_STRIPE, dyed * clampf(worn, 0.3, 0.95))
	# Seams between the cloths it was sewn from.
	c *= 1.0 - 0.28 * smoothstep(0.06, 0.0, absf(fposmod(v * 5.0, 1.0) - 0.5))
	c *= clampf(0.84 + crest * 5.5, 0.4, 1.3)
	var up := p.y - ground(p.x, p.z)
	# Where it lies on the sand the sand has washed over it.
	var silt := (
		smoothstep(0.12, 0.03, up)
		* smoothstep(-0.35, 0.3, noise.get_noise_2d(p.x * 6.0, p.z * 6.0))
	)
	return c.lerp(Color(0.25, 0.225, 0.18, 0.0), 0.75 * silt)


# --- the second hulk ----------------------------------------------------------


## An older wreck, years down: planks gone in sheets, frames bare, her lee side furred
## with barnacles and hung with wrack. The flooded hold is a pool.
func _hulk(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	begin(x, y, null, yaw)
	xf.origin.y = float(b.lerp_field(b.floor_h, x, y))
	var dim := Vector3(18.0, 5.0, 2.7)
	var lie := Transform3D(
		Basis(Vector3.BACK, deg_to_rad(-3.0)) * Basis(Vector3.RIGHT, deg_to_rad(20.0)),
		Vector3(0.0, 1.55, 0.0)
	)
	timber = Color(1.0, 1.0, 0.8, 1.0)
	var gone := func(side: float, th: float, e: float) -> bool:
		# Amidships she is all but bare; her ends have held.
		return _rotted(dim, 0.05 if e < -0.2 else (0.42 if e < 0.35 else 0.1), side, th, e)
	_planking(lie, dim, -1.0, 1.0, gone, WRACK)
	_frames(lie, dim, -1.0, 1.0, 0.72, 0.35)
	_backbone(lie, dim, -1.0, 1.0)
	for u: float in [-5.2, -3.4, 3.8, 5.6]:
		var half := absf(_skin_pt(dim, u * 2.0 / dim.x, 0.9, 1.0, 0.95).z)
		KIT.beam(st, lie * Vector3(u, -0.3, -half), lie * Vector3(u, -0.35, half), 0.24, OAK * 1.2)
	var strakes := strakes_of(dim)
	for k in range(420):
		var e := rng.randf_range(-0.85, 0.85)
		var th := rng.randf_range(0.25, 0.9)
		var side := 1.0 if k % 3 else -1.0
		# In colonies, and only where there is a plank to sit on.
		var colony := float(b.noise2.get_noise_2d(e * 60.0, th * 22.0 + side * 40.0))
		if colony < 0.12 or gone.call(side, (floorf(th * strakes) + 0.5) / strakes, e):
			continue
		var r := rng.randf_range(0.025, 0.06)
		var tone := BARNACLE * rng.randf_range(0.4, 0.68)
		KIT.rock(st, lie * _skin_pt(dim, e, th, side, 1.02), Vector3(r, r * 0.8, r), tone, rng)
	for k in range(90):
		var e := rng.randf_range(-0.8, 0.8)
		var th := rng.randf_range(0.6, 0.98)
		var side := 1.0 if k % 2 else -1.0
		if gone.call(side, (floorf(th * strakes) + 0.5) / strakes, e):
			continue
		_wrack_on_her(lie, dim, Vector3(e, th, side))
	var box := BoxShape3D.new()
	box.size = Vector3(16.5, 2.6, 3.8)
	finish(holder, "LM_" + id, box, _lift(0.6))


## A strap of wrack lying down her planks from (e, th, side), wet and flat to them.
func _wrack_on_her(lie: Transform3D, dim: Vector3, from: Vector3) -> void:
	var wide := rng.randf_range(0.05, 0.1)
	var long := rng.randf_range(0.14, 0.34)
	var tone := WRACK * rng.randf_range(0.6, 1.3)
	var drift := rng.randf_range(-0.02, 0.02)
	var out := lie.basis * Vector3(0, 0.25, from.z).normalized()
	var last: Array = []
	for k in range(5):
		var t := k / 4.0
		var half := lie.basis * Vector3(wide * (1.0 - 0.6 * t), 0, 0)
		var at := lie * _skin_pt(dim, from.x + drift * t, from.y - long * t, from.z, 1.05)
		if not last.is_empty():
			KIT.quad(st, last[0], last[1], at + half, at - half, tone, out)
		last = [at - half, at + half]


# --- the camp and the cargo ---------------------------------------------------


func _camp() -> void:
	## Driftwood fire in a stone ring, a pot on a tripod, a log to sit on, a lean-to of
	## sail over two oars, an open sea chest, a keg and a rolled net.
	for k in range(13):
		var a := TAU * k / 13.0 + rng.randf_range(-0.08, 0.08)
		var big := rng.randf_range(0.8, 1.15)
		var tone := BOULDER.lerp(FIELD, rng.randf()) * 0.8
		var at := on_ground(cos(a) * 0.7, sin(a) * 0.7, 0.06)
		SHORE.stone(st, at, Vector3(0.2, 0.15, 0.16) * big, tone, rng, 3)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.0), 0.55, 0.5, 0.05, 11, CHAR, CHAR * 2.0)
	for k in range(6):
		var a := TAU * k / 6.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		round_wood(
			[out * 0.62 + Vector3(0, 0.06, 0), out * 0.05 + Vector3(0, 0.36, 0)],
			[0.075, 0.05],
			CHAR * 2.4
		)
	for k in range(3):
		var a := TAU * k / 3.0 + 0.5
		var foot := on_ground(cos(a) * 0.95, sin(a) * 0.95)
		var head := Vector3(-0.09 * cos(a), 1.68, -0.09 * sin(a))
		round_wood([foot, head], [0.035, 0.028], DRIFTWOOD * 0.8, 7)
	_line(Vector3(0, 1.6, 0), Vector3(0, 1.0, 0), 0.0, 0.03)
	KIT.prism(st, Transform3D(), Vector3(0, 0.62, 0), 0.13, 0.25, 0.14, 16, IRON, IRON)
	KIT.prism(st, Transform3D(), Vector3(0, 0.76, 0), 0.25, 0.21, 0.19, 16, IRON * 1.2, DARK)
	_drift_log(
		[
			Vector2(0.95, -1.75),
			Vector2(1.4, -1.0),
			Vector2(1.62, -0.1),
			Vector2(1.45, 0.8),
			Vector2(1.05, 1.5)
		]
	)
	_lean_to()
	_chest(on_ground(0.3, -2.1), 0.5)
	cask(on_ground(1.75, 2.0))
	_net_roll(on_ground(-0.6, 2.15, 0.17))
	_coil(0.7, 2.6, 0.26)


## What he walks round at the camp; the layout's "obstacles" keep the way out of it too.
func _camp_solids(node: Node3D) -> void:
	var tilt := BoxShape3D.new()
	tilt.size = Vector3(1.9, 1.7, 3.2)
	_solid(node, tilt, _lift(0.85).translated(Vector3(-2.85, 0, -0.1)))
	var chest := BoxShape3D.new()
	chest.size = Vector3(1.05, 1.0, 0.8)
	_solid(node, chest, Transform3D(Basis(Vector3.UP, 0.5), on_ground(0.3, -2.1, 0.5)))
	_solid(node, b.call("_cyl", 0.36, 0.9), _lift(0.45).translated(Vector3(1.75, 0, 2.0)))
	for p: Vector2 in [
		Vector2(1.05, -1.6), Vector2(1.45, -0.8), Vector2(1.6, 0.0), Vector2(1.4, 0.9)
	]:
		_solid(node, b.call("_cyl", 0.3, 0.7), _lift(0.35).translated(Vector3(p.x, 0, p.y)))


## A trunk the sea has had for years: smooth, silver, thick at the root and forked.
func _drift_log(way: Array) -> void:
	var pts := []
	var radii := []
	for k in range(17):
		var t := k / 16.0 * (way.size() - 1)
		var i := mini(int(t), way.size() - 2)
		var p: Vector2 = (way[i] as Vector2).cubic_interpolate(
			way[i + 1], way[maxi(i - 1, 0)], way[mini(i + 2, way.size() - 1)], t - i
		)
		var r := lerpf(0.21, 0.1, k / 16.0) * (1.0 + 0.1 * sin(k * 1.9))
		pts.append(on_ground(p.x, p.y, r * 0.8))
		radii.append(r)
	radii[0] = 0.27  # the root flare
	round_wood(pts, radii, DRIFTWOOD, 11)
	for q: Array in [[4, 0.55, 0.9], [9, 0.4, -0.5], [13, 0.5, 0.7]]:
		var at: Vector3 = pts[q[0]]
		var out := (pts[q[0] + 1] - pts[q[0]] as Vector3).normalized().rotated(Vector3.UP, q[2])
		var tip := at + (out + Vector3(0, 0.55, 0)).normalized() * float(q[1])
		round_wood([at, at.lerp(tip, 0.6), tip], [0.075, 0.05, 0.022], DRIFTWOOD * 1.05, 7)
	for k in range(9):
		# The root plate, worn down to stubs.
		var ang := TAU * k / 9.0
		var out := Vector3(cos(ang), 0.55 + sin(ang), -0.5) * rng.randf_range(0.14, 0.3)
		var mid: Vector3 = pts[0] + out * 0.5 + Vector3(0, 0, -0.07)
		round_wood([pts[0], mid, pts[0] + out], [0.13, 0.08, 0.02], DRIFTWOOD * 0.85, 6)


func _lean_to() -> void:
	var p0 := on_ground(-1.95, -1.6, 1.7)
	var p1 := on_ground(-2.05, 1.4, 1.62)
	for p: Vector3 in [p0, p1]:
		oar(on_ground(p.x + 0.12, p.z), p + Vector3(-0.04, 0.42, 0))
	round_wood(
		[p0 + Vector3(0.02, 0, -0.4), p1 + Vector3(0.02, 0, 0.4)], [0.045, 0.036], DRIFTWOOD, 8
	)
	var noise: FastNoiseLite = b.noise2
	var tilt: RefCounted = (DRAPE.new(
		40,
		30,
		Vector2(3.5, 2.75),
		func(u: float, v: float) -> Vector3:
			# It hangs a hand down in front of the ridge and runs back to the pegs.
			var ridge := p0.lerp(p1, lerpf(-0.07, 1.07, u)) + Vector3(0, 0.055, 0)
			if v < 0.1:
				return ridge + Vector3(0.05, -(0.1 - v) * 2.6, 0)
			var hem := on_ground(-3.75, lerpf(-1.85, 1.75, u), 0.05)
			var p := ridge.lerp(hem, (v - 0.1) / 0.9)
			return p + Vector3(0, 0.06 * noise.get_noise_2d(u * 30.0, v * 30.0), 0)
	))
	tilt.ground = ground
	tilt.bars = [[p0 + Vector3(0, 0, -0.5), p1 + Vector3(0, 0, 0.5), 0.05]]
	for i in range(0, 41, 4):
		tilt.pin(i, 3)
	for i: int in [0, 13, 27, 40]:
		tilt.pin(i, 30)
	tilt.settle(120)
	tilt.draw(st, _tilt_dye)
	for i: int in [0, 13, 27, 40]:
		var at: Vector3 = tilt.at(i, 30)
		SHORE.stone(st, at + Vector3(-0.1, 0.03, 0), Vector3(0.24, 0.17, 0.2), FIELD * 0.8, rng, 3)
	# Marram cut for a bed, and a cloak thrown back on it.
	for k in range(230):
		var foot := on_ground(rng.randf_range(-3.2, -2.05), rng.randf_range(-1.2, 1.0))
		var way := (
			Vector3.BACK.rotated(Vector3.UP, rng.randfn(0.0, 0.4)) * rng.randf_range(0.35, 0.65)
		)
		var up := rng.randf_range(0.02, 0.13)
		var pts := [
			foot + Vector3(0, up, 0),
			foot + way * 0.5 + Vector3(0, up + 0.05, 0),
			foot + way + Vector3(0, up, 0)
		]
		var tone := STRAW.lerp(MARRAM, rng.randf() * 0.6) * rng.randf_range(0.5, 0.95)
		SHORE.strap(st, pts, 0.035, tone, tone * 1.1)
	_bed_cloak()


func _bed_cloak() -> void:
	_thrown_cloak(Vector2(-2.55, -0.25))


func _tilt_dye(u: float, v: float, _p: Vector3, crest: float) -> Color:
	# Cut from the same sail: the stripe runs across it here.
	var band := fposmod(v * 2.6 + 0.3, 1.0)
	var dyed := smoothstep(0.6, 0.63, band) * smoothstep(1.0, 0.97, band)
	var noise: FastNoiseLite = b.noise2
	var c := SAILCLOTH.lerp(SAIL_STRIPE, dyed * 0.75)
	c *= 0.95 + 0.3 * noise.get_noise_2d(u * 24.0, v * 24.0)
	return c * clampf(0.92 + crest * 6.0, 0.55, 1.2)


func _thrown_cloak(mid: Vector2) -> void:
	var noise: FastNoiseLite = b.noise2
	var cloak: RefCounted = DRAPE.new(
		24,
		18,
		Vector2(1.5, 1.05),
		func(u: float, v: float) -> Vector3:
			var p := on_ground(mid.x + (v - 0.5) * 0.62, mid.y + (u - 0.5) * 0.95, 0.4)
			p.y += 0.25 * noise.get_noise_2d(u * 40.0, v * 40.0)
			return p
	)
	cloak.ground = func(px: float, pz: float) -> float: return ground(px, pz) + 0.13
	cloak.lift = 0.0
	cloak.settle(70)
	cloak.draw(
		st,
		func(_u: float, _v: float, _p: Vector3, crest: float) -> Color:
			return INDIGO.lerp(SAILCLOTH, 0.12) * clampf(1.1 + crest * 9.0, 0.5, 1.7)
	)


func oar(foot: Vector3, top: Vector3) -> void:
	## Planted blade up: a round loom, a narrow leaf of a blade.
	round_wood([foot, top], [0.036, 0.034], DRIFTWOOD * 0.85, 8)
	var up := (top - foot).normalized()
	var flat := Vector3(0.75, 0, 0.66).normalized()
	var a := top - up * 0.06
	var tone := DRIFTWOOD * 0.9
	sweep([a, a + up * 0.3], flat, Vector2(0.06, 0.055), Vector2(0.15, 0.04), tone)
	sweep([a + up * 0.3, a + up * 0.95], flat, Vector2(0.15, 0.04), Vector2(0.17, 0.028), tone)


## One the sea gave back, lying along the tideline as the last wave left it. Laid in short
## lengths, so it follows the sand and its soft shade runs under all of it.
func _lost_oar(at: Vector3, turn: float) -> void:
	var way := Vector3(cos(turn), 0, sin(turn))
	var across := Vector3(-way.z, 0, way.x)
	var loom := []
	var thick := []
	for k in range(10):
		var p := at + way * (k * 0.36 - 1.6)
		loom.append(on_ground(p.x, p.z, 0.14))
		thick.append(0.05 - 0.001 * k)
	round_wood(loom, thick, WET_OAK * 1.7, 8)
	var blade: Vector3 = loom[9]
	var neck := on_ground(blade.x + way.x * 0.35, blade.z + way.z * 0.35, 0.145)
	var tip := on_ground(blade.x + way.x * 1.05, blade.z + way.z * 1.05, 0.14)
	var tone := WET_OAK * 1.9
	sweep([blade, neck], across, Vector2(0.09, 0.07), Vector2(0.22, 0.05), tone)
	sweep([neck, neck.lerp(tip, 0.6)], across, Vector2(0.22, 0.05), Vector2(0.25, 0.04), tone)
	# Her side's colour, on the tips of all her oars.
	var red := MADDER * 0.75
	sweep([neck.lerp(tip, 0.6), tip], across, Vector2(0.25, 0.04), Vector2(0.21, 0.035), red)


func _chest(p: Vector3, turn: float) -> void:
	## Boarded oak under iron straps, its lid thrown back on its hinges.
	var t := Transform3D(Basis(Vector3.UP, turn), p)
	for row in range(3):
		var h := 0.12 + row * 0.18
		for side: Array in [
			[0, 0.29, 1.05, 0.05],
			[0, -0.29, 1.05, 0.05],
			[0.5, 0, 0.05, 0.53],
			[-0.5, 0, 0.05, 0.53]
		]:
			grain(t.basis * (Vector3.RIGHT if side[3] < 0.1 else Vector3.BACK))
			var tone := WET_OAK * rng.randf_range(1.25, 1.75)
			KIT.box(st, t, Vector3(side[0], h, side[1]), Vector3(side[2], 0.17, side[3]), tone)
	no_grain()
	KIT.box(st, t, Vector3(0, 0.3, 0), Vector3(0.95, 0.04, 0.52), SACKING * 0.5)
	SHORE.stone(st, t * Vector3(0.18, 0.36, 0.03), Vector3(0.26, 0.11, 0.2), MADDER * 0.8, rng, 4)
	SHORE.stone(st, t * Vector3(-0.25, 0.34, -0.02), Vector3(0.2, 0.09, 0.2), SACKING, rng, 4)
	var lid := t * Transform3D(Basis(Vector3.RIGHT, -1.85), Vector3(0, 0.6, -0.31))
	for k in range(3):
		grain(t.basis * Vector3.RIGHT)
		var tone := WET_OAK * rng.randf_range(1.3, 1.8)
		var z := 0.1 + k * 0.2
		var ends := [lid * Vector3(-0.55, 0.02, z), lid * Vector3(0.55, 0.02, z)]
		sweep(ends, lid.basis * Vector3.BACK, Vector2(0.19, 0.05), Vector2(0.19, 0.05), tone)
	no_grain()
	for sx: float in [-0.36, 0.36]:
		KIT.box(st, t, Vector3(sx, 0.3, 0.325), Vector3(0.07, 0.58, 0.02), IRON * 1.6)
		KIT.beam(st, lid * Vector3(sx, -0.0, 0.0), lid * Vector3(sx, -0.0, 0.62), 0.07, IRON * 1.6)
	KIT.box(st, t, Vector3(0, 0.47, 0.335), Vector3(0.13, 0.15, 0.03), IRON * 2.0)


## A drift net rolled on its pole, the loose end let out over the sand.
func _net_roll(p: Vector3) -> void:
	round_wood(
		[p - Vector3(0.95, 0, 0.14), p + Vector3(0.95, 0, 0.14)], [0.055, 0.05], DRIFTWOOD, 8
	)
	round_wood(
		[p - Vector3(0.68, 0, 0.1), p, p + Vector3(0.68, 0, 0.1)],
		[0.15, 0.18, 0.15],
		ROPE * 0.36,
		11
	)
	# Two sets of cords crossing: diamonds round the roll and out across the ground.
	var skin := func(u: float, v: float) -> Vector3:
		var x := u * 0.72
		if v < 1.0:
			var a := PI * (1.0 - v * 0.95)
			return p + Vector3(x, sin(a) * 0.19, -cos(a) * 0.19 + 0.14 * u)
		var out := 0.19 + (v - 1.0) * 0.6
		return on_ground(
			p.x + x * (1.0 + 0.3 * (v - 1.0)),
			p.z + out + 0.14 * u,
			0.03 + 0.03 * sin(u * 9.0 + v * 7.0)
		)
	for lean: float in [-1.0, 1.0]:
		for k in range(-9, 18):
			var pts := []
			var thick := []
			for j in range(15):
				var v := j / 14.0 * 2.5
				var u := -1.0 + k * 0.23 + lean * (v - 1.25) * 0.5
				if absf(u) > 1.0:
					continue
				pts.append(skin.call(u, v))
				thick.append(0.009)
			if pts.size() > 2:
				SHORE.tube(st, pts, thick, ROPE * 0.8, 3)
	for k in range(8):
		var at: Vector3 = skin.call(-0.95 + k * 0.27, 2.5)
		SHORE.stone(st, at + Vector3(0, 0.02, 0), Vector3(0.06, 0.045, 0.06), ROPE * 1.3, rng)


## Where a pack waits nothing may lie: it would hide them, or stick through them.
func _in_a_fight(at: Vector2) -> bool:
	for pack: Dictionary in b.z["packs"]:
		if at.distance_to(Vector2(pack["pos"][0], pack["pos"][1])) < float(pack["radius"]) + 2.4:
			return true
	return false


func _cargo() -> void:
	## What the sea carried out of her, thinning toward the surf. All of it is flat, broken
	## or sunk to its lid, since he walks over it: the solid heaps are props of their own.
	for k in range(17):
		var p := Vector2(rng.randf_range(-6.5, 6.0), rng.randf_range(-8.5, 5.0))
		var turn := rng.randf() * TAU
		var world := Vector2(xf.origin.x + p.x, -xf.origin.z - p.y)
		if (
			float(b.lerp_field(b.sd_pool, world.x, world.y)) < 0.3
			or d.call("taken", world.x, world.y)
			or _in_a_fight(world)
		):
			continue
		var at := on_ground(p.x, p.y)
		var way := Vector3(cos(turn), 0, sin(turn))
		match k % 6:
			0:
				# A cask the sand has all but swallowed: one side of it shows.
				cask(at - Vector3(0, 0.5, 0), true, turn)
			1:
				_stove_cask(at, turn)
			2:
				for j in range(4):
					var off := Vector3(way.x, 0, way.z).rotated(Vector3.UP, j * 1.7) * 0.4 * j
					var tone := WET_OAK.lerp(GREY_OAK, rng.randf()) * rng.randf_range(1.0, 1.6)
					var a := on_ground(
						at.x + off.x - way.x * 0.45, at.z + off.z - way.z * 0.45, 0.13
					)
					var c := on_ground(at.x + off.x + way.x * 0.4, at.z + off.z + way.z * 0.4, 0.14)
					plank(a, c, 0.2, tone, 0.0, j % 2 == 0)
			3:
				_lost_oar(at, rng.randf_range(0.35, 0.75))
			4:
				_coil(p.x, p.y, 0.3)
			_:
				crate(at - Vector3(0, 0.42, 0), Vector3(0.75, 0.55, 0.6), turn)

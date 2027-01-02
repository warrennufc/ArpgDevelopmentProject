extends "res://tools/world/levels/lair_gully.gd"
## The shore round the Wrack Mother's arena (World & Levels tool, not shipped): the nest
## wall she has raked up either side of the breach, and the great things caught in it (a
## galley's prow, a ship's stern windows, the legs she has cast). Called by dress_lair.gd.
## The walls' lines stand in the layout ("nest_walls"), which also keeps the way off them.
## Everything in a wall leans the way she raked it: butts low and far from the breach, tips
## high and toward it. References: an osprey's nest and a beaver's lodge (great timbers
## first, then less, then wrack to fill); the lair concept packs 01 to 03. Original work.

## The middle of her floor on the plan: the side of a wall that looks on it is the one seen.
const ARENA_MIDDLE := Vector2(199, 176)
const RIM_STEP := 0.25
## Timber years in the salt, the palest thing in the wall.
const NEST_PALE := Color(0.43, 0.4, 0.335, 0.0)
const PURSE := Color(0.5, 0.445, 0.3, 0.0)
const PURSE_DEEP := Color(0.25, 0.19, 0.1, 0.0)

## The wall being built: every RIM_STEP metres along it [foot, along, inward, high, half].
var _rim := []
var _rim_long := 0.0
## [from, to, highest] along it where a great thing is caught: timbers there stay under it.
## The fourth is how far the tips at the breach reach out.
var _rim_gap := [0.0, 0.0, 0.0, 1.0]

# --- the line of a wall -------------------------------------------------------


## Reads wall `n` of the layout: a smooth line through its points [x, y, high, half wide].
func _rim_read(n: int) -> void:
	var line: Array = b.z["lair"]["nest_walls"][n]
	_rim_gap = b.z["lair"]["nest_gaps"][n]
	var home := xf.affine_inverse()
	var fine := []
	for i in range(line.size() - 1):
		var q := []
		for k: int in [maxi(i - 1, 0), i, i + 1, mini(i + 2, line.size() - 1)]:
			q.append(Vector4(line[k][0], line[k][1], line[k][2], line[k][3]))
		for j in range(24):
			fine.append(_rim_between(q, j / 24.0))
	var end: Array = line[-1]
	fine.append(Vector4(end[0], end[1], end[2], end[3]))
	_rim = []
	var left := 0.0
	var even := [fine[0]]
	for i in range(fine.size() - 1):
		var a: Vector4 = fine[i]
		var c: Vector4 = fine[i + 1]
		var gap := Vector2(a.x, a.y).distance_to(Vector2(c.x, c.y))
		while left + RIM_STEP <= gap:
			left += RIM_STEP
			even.append(a.lerp(c, left / gap))
		left -= gap
	_rim_long = (even.size() - 1) * RIM_STEP
	for i in range(even.size()):
		var e: Vector4 = even[i]
		var fore: Vector4 = even[mini(i + 1, even.size() - 1)]
		var aft: Vector4 = even[maxi(i - 1, 0)]
		var way := home.basis * Vector3(fore.x - aft.x, 0, aft.y - fore.y).normalized()
		var side := way.cross(Vector3.UP)
		var to := home.basis * Vector3(ARENA_MIDDLE.x - e.x, 0, e.y - ARENA_MIDDLE.y)
		if side.dot(to) < 0.0:
			side = -side
		# It ends short both ways, in a slumped heap at the far end and upright at the breach.
		var s := i * RIM_STEP
		var grown := sqrt(clampf((_rim_long - s) / 1.3, 0.05, 1.0))
		grown *= lerpf(0.5, 1.0, smoothstep(0.8, 4.5, s)) * sqrt(clampf(s / 1.1, 0.02, 1.0))
		var foot := home * Vector3(e.x, 0, -e.y)
		foot = on_ground(foot.x, foot.z)
		_rim.append([foot, way, side, e.z * grown, e.w * lerpf(0.88, 1.0, grown)])


func _rim_between(q: Array, t: float) -> Vector4:
	return q[1].cubic_interpolate(q[2], q[0], q[3], t)


## The wall at `s` metres along it. Past either end it runs straight on.
func _rim_at(s: float) -> Array:
	var f := clampf(s, 0.0, _rim_long) / RIM_STEP
	var i := mini(int(f), _rim.size() - 2)
	var a: Array = _rim[i]
	var c: Array = _rim[i + 1]
	var t := f - i
	var out := []
	for k in range(5):
		out.append(lerp(a[k], c[k], t))
	out[0] += (out[1] as Vector3) * (s - clampf(s, 0.0, _rim_long))
	return out


## A place on the wall's skin and the way that skin faces: `v` runs 0 at the inner foot,
## 1 along the crest, 2 at the outer foot.
func _rim_pt(s: float, v: float, off := 0.0) -> Array:
	var q := _rim_at(s)
	var a := v * PI * 0.5
	var flat := signf(cos(a)) * pow(absf(cos(a)), 0.8)
	var up := signf(sin(a)) * pow(absf(sin(a)), 0.9)
	var out: Vector3 = (
		(q[2] as Vector3) * cos(a) / maxf(q[4], 0.2) + Vector3.UP * sin(a) / maxf(q[3], 0.2)
	)
	out = out.normalized()
	var p: Vector3 = q[0] + (q[2] as Vector3) * flat * float(q[4]) + Vector3.UP * up * float(q[3])
	return [p + out * off, out]


## Whether a timber lying from `s` to `s1` would cross the face of what is caught there.
func _rim_over_gap(s: float, s1: float) -> bool:
	return s1 > float(_rim_gap[0]) and s < float(_rim_gap[1])


## Wet and dark at the foot, bleached along the crest where the sky finds it.
func _rim_tone(col: Color, v: float) -> Color:
	var c := col * lerpf(0.42, 1.12, smoothstep(0.1, 1.0, v)) * rng.randf_range(0.82, 1.14)
	c.a = col.a
	return c


# --- the wall -----------------------------------------------------------------


## `size` is which wall of the layout's "nest_walls", counted from 1.
func _l_nest_wall(size: float) -> void:
	_rim_read(int(size) - 1)
	_rim_heap()
	_rim_boards()
	_rim_masts()
	_rim_crest()
	_rim_horn()
	_rim_slump()
	_rim_bones()
	_rim_weed()


## What fills it: a sodden bank of wrack, rotten wood and clods, every facet its own, that
## no light gets through.
func _rim_heap() -> void:
	var n := int(_rim_long / 0.55)
	var around := 12
	var noise: FastNoiseLite = b.noise2
	var rows := []
	for i in range(n + 1):
		var row := []
		for j in range(around + 1):
			var s := _rim_long * i / n + rng.randf_range(-0.14, 0.14)
			var v := lerpf(-0.08, 2.08, float(j) / around)
			if j > 0 and j < around:
				v += rng.randf_range(-0.05, 0.05)
			var lump := noise.get_noise_2d((s - v * 1.6) * 22.0, v * 30.0 + size_seed())
			var q := _rim_pt(s, v, -0.12 + 0.34 * lump + rng.randf_range(-0.2, 0.2))
			row.append([q[0], q[1], v])
		rows.append(row)
	var stuff := [KELP_DARK, KELP_DARK * 1.5, WRACK, WET_OAK, WET_OAK * 1.5, BOULDER * 0.6]
	for i in range(n):
		for j in range(around):
			var q := [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]]
			var tone := _rim_tone(stuff[rng.randi() % stuff.size()], q[0][2]) * 0.75
			for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var out: Vector3 = (tri[1][0] - tri[0][0]).cross(tri[2][0] - tri[0][0])
				out = out.normalized() * (1.0 if out.dot(tri[0][1]) > 0.0 else -1.0)
				KIT.tri(st, tri[0][0], tri[1][0], tri[2][0], tone, out)


func size_seed() -> float:
	return xf.origin.x * 3.0


## The great timbers: masts and yards laid slantwise up the face, each over the butt of the
## next, as the first sticks of a nest lie.
func _rim_masts() -> void:
	var s := 0.3
	while s < _rim_long - 2.5:
		var long := rng.randf_range(5.0, 8.6)
		var low := rng.randf_range(0.08, 0.34)
		var top := rng.randf_range(0.62, 1.02)
		var r := rng.randf_range(0.2, 0.37)
		if _rim_over_gap(s, s + long):
			if s < float(_rim_gap[0]) - 3.0:
				long = float(_rim_gap[0]) - s + 0.2
			else:
				low = rng.randf_range(0.0, 0.06)
				top = rng.randf_range(0.3, 0.8) * float(_rim_gap[2])
		var a: Vector3 = _rim_pt(s, low, -0.15)[0]
		var c: Vector3 = _rim_pt(minf(s + long, _rim_long + 0.5), top, 0.36)[0]
		_rim_spar(a, c, r, (low + top) * 0.5 + 0.25)
		if rng.randf() < 0.75:
			_rim_prop(s + rng.randf_range(-0.6, 1.2))
		s += rng.randf_range(2.0, 3.6)


## A timber thrown over the rest at 30 to 70 degrees to the run of the wall, its foot in
## the wrack and its head clear of the crest; a few lean over the back.
func _rim_prop(s: float) -> void:
	if _rim_over_gap(s - 2.5, s + 2.5) or s < 1.5:
		return
	var q := _rim_at(s)
	var here: Vector3 = xf * (q[0] as Vector3)
	for lamp: Array in b.z["lair"]["witch_lights"]:
		if Vector2(here.x - lamp[1], -here.z - lamp[2]).length() < 4.2:
			return  # nothing lies across a lamp
	var ds: float = float(q[3]) / tan(deg_to_rad(rng.randf_range(32.0, 68.0)))
	ds *= 1.0 if rng.randf() < 0.45 else -1.0
	var back := rng.randf() < 0.3
	var r := rng.randf_range(0.09, 0.3)
	var a: Vector3 = _rim_pt(s, 1.85 if back else 0.12, 0.05)[0]
	var c: Vector3 = _rim_pt(s + ds, rng.randf_range(0.85, 1.05), 0.3 + r)[0]
	c += (c - a).normalized() * rng.randf_range(0.1, 1.1)
	_rim_spar(a, c, r, 0.85)


## One mast: tapered, banded with old rope, its tip snapped.
func _rim_spar(a: Vector3, c: Vector3, r: float, v: float) -> void:
	var tone := _rim_tone(NEST_PALE.lerp(WET_OAK * 1.8, pow(rng.randf(), 1.6)), v)
	var way := (c - a).normalized()
	var long := a.distance_to(c)
	var bow := way.cross(Vector3.UP).normalized() * rng.randf_range(-0.05, 0.05) * long * 0.3
	var mid := a.lerp(c, 0.5) + bow
	round_wood([a - way * 0.5, mid, c], [r, r * 0.9, r * 0.68], tone, 9)
	_rim_snap(c, way, r * 0.66, rng.randf_range(0.35, 0.8))
	if rng.randf() < 0.55:
		var at := a.lerp(mid, rng.randf_range(0.3, 0.9))
		var turn := Transform3D(Basis(Quaternion(Vector3.UP, (mid - a).normalized())), at)
		for j in range(3):
			var wide := r + 0.03
			KIT.prism(st, turn, Vector3(0, j * 0.1, 0), wide, wide, 0.085, 9, ROPE * 0.6, ROPE)


## The stump of a broken spar, in fewer and coarser slivers than strand_timber.gd's: there
## are fifty of them in the two walls.
func _rim_snap(p: Vector3, way: Vector3, r: float, reach: float) -> void:
	var ahead := way.normalized()
	var turn := Basis(Quaternion(Vector3.UP, ahead))
	for k in range(6):
		var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / 6.0
		var out := turn * Vector3(cos(a), 0, sin(a))
		var foot := p + out * r * (0.72 if k % 3 else 0.3) - ahead * 0.12
		var tip := foot + ahead * reach * rng.randf_range(0.3, 1.0) + out * 0.03
		round_wood([foot, tip], [r * 0.42, 0.012], TORN * rng.randf_range(0.65, 1.05), 3)


## Strakes, futtocks and oars pushed in between. Each is straight, whatever the wall does,
## so its ends stand proud or dig in; one in three lies across the sweep.
func _rim_boards() -> void:
	var red := MADDER.lerp(GREY_OAK, 0.6)
	var paints := [NEST_PALE, SALT_OAK, GREY_OAK, WET_OAK * 1.5, WET_OAK * 2.0, GREY_OAK * 0.7, red]
	for k in range(int(_rim_long * 3.9)):
		var s := rng.randf_range(0.4, _rim_long - 0.5)
		var v := rng.randf_range(0.1, 1.55)
		var long := 1.0 + 3.4 * pow(rng.randf(), 1.5)
		var slant := rng.randf_range(2.0, 24.0)
		if rng.randf() < 0.34:
			slant = rng.randf_range(30.0, 70.0) * (1.0 if rng.randf() < 0.45 else -1.0)
			long *= 0.8
		if _rim_over_gap(s - long * 0.5, s + long * 0.5):
			# Under what is caught there the same weave goes on, pressed flat.
			v = rng.randf_range(0.0, 0.1) + 0.55 * float(_rim_gap[2])
			slant *= 0.3
		var q := _rim_pt(s, v, rng.randf_range(0.1, 0.38))
		var facing: Vector3 = q[1]
		var along: Vector3 = _rim_at(s)[1]
		along = (along - facing * along.dot(facing)).normalized()
		var over := facing.cross(along)
		if over.y < 0.0:
			over = -over
		var way := along.rotated(along.cross(over).normalized(), deg_to_rad(slant))
		way = (way + facing * rng.randf_range(-0.08, 0.14)).normalized()
		var side := facing.cross(way).normalized().rotated(way, rng.randf_range(-0.5, 0.5))
		var mid: Vector3 = q[0]
		var a := mid - way * long * 0.5
		var c := mid + way * long * 0.5
		var tone := _rim_tone(paints[rng.randi() % paints.size()], minf(v, 2.0 - v) + 0.1)
		if k % 9 == 0:
			_rim_oar(a, c, side, tone)
			continue
		var wide := 0.09 + 0.5 * pow(rng.randf(), 1.7)
		var size := Vector2(wide, 0.07)
		if k % 4 == 0:
			size = Vector2(wide, wide * 0.8) * 0.7
		var bow := facing * rng.randf_range(-0.03, 0.05) * long
		sweep([a, mid + bow, c], side, size, size * rng.randf_range(0.7, 1.0), tone)
		var half := side * size.x * 0.45
		_tear(c - half, c + half, way, facing, 0.5, tone)


func _rim_oar(a: Vector3, c: Vector3, side: Vector3, tone: Color) -> void:
	var way := (c - a).normalized()
	round_wood([a - way * 0.8, c], [0.06, 0.05], tone, 6)
	var neck := c + way * 0.35
	var tip := c + way * 1.3
	sweep([c, neck], side, Vector2(0.09, 0.08), Vector2(0.24, 0.05), tone)
	sweep([neck, tip], side, Vector2(0.24, 0.05), Vector2(0.27, 0.04), tone)


## The bleached spars that lie highest and give the wall its edge: a jackstraw line, each
## straight, thick and thin together, crossing the last.
func _rim_crest() -> void:
	var s := 1.6
	while s < _rim_long - 0.8:
		var long := rng.randf_range(2.2, 5.4)
		var aim := rng.randf_range(-0.3, 0.3)
		if not _rim_over_gap(s - long * 0.5, s + long * 0.5):
			var q := _rim_pt(s, rng.randf_range(0.78, 1.15), rng.randf_range(0.15, 0.4))
			var at := _rim_at(s)
			var way: Vector3 = at[1] + (at[2] as Vector3) * aim
			way = (way + Vector3.UP * rng.randf_range(-0.08, 0.4)).normalized()
			var r := 0.07 + 0.2 * pow(rng.randf(), 1.4)
			var a: Vector3 = q[0] - way * long * 0.45
			var c: Vector3 = q[0] + way * long * 0.55
			var tone := NEST_PALE.lerp(GREY_OAK, rng.randf() * 0.7) * rng.randf_range(0.8, 1.15)
			round_wood([a, q[0], c], [r, r * 0.95, r * 0.7], tone, 7)
			_rim_snap(c, way, r * 0.7, 0.5)
		s += rng.randf_range(0.5, 2.0)


## The far end has slid down: broken lengths, clods and weed spilled flat past the last of
## it, none above a man's knee.
func _rim_slump() -> void:
	var end := _rim_at(0.0)
	var way: Vector3 = end[1]
	var inward: Vector3 = end[2]
	var place := func(far: float, over: float) -> Vector3:
		var p: Vector3 = end[0] - way * far + inward * over
		return on_ground(p.x, p.z)
	for k in range(22):
		var far := rng.randf_range(-1.6, 1.0)
		var r := Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.2, 0.42), 0.42)
		var tone := [KELP_DARK * 1.3, WRACK, WET_OAK, BOULDER * 0.7][k % 4] as Color
		SHORE.stone(st, place.call(far, rng.randf_range(-1.3, 0.9)), r, tone, rng)
	for k in range(15):
		var p: Vector3 = place.call(rng.randf_range(-1.8, 0.9), rng.randf_range(-1.3, 0.7))
		# Fanned out the way it slid, so no two lie square across each other.
		var a := atan2(-way.z, -way.x) + rng.randf_range(-0.65, 0.65)
		var go := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.5, 1.5)
		var low := on_ground(p.x - go.x, p.z - go.z, 0.1)
		var high := on_ground(p.x + go.x, p.z + go.z, rng.randf_range(0.15, 0.5))
		var tone := (NEST_PALE if k % 3 else WET_OAK * 2.0) * rng.randf_range(0.55, 0.95)
		if k % 3 == 0:
			var r := rng.randf_range(0.1, 0.22)
			round_wood([low, high], [r, r * 0.8], tone, 7)
			_rim_snap(high, high - low, r * 0.8, 0.4)
		else:
			plank(low, high, rng.randf_range(0.14, 0.36), tone, rng.randf_range(-0.4, 0.4), true)
	for k in range(26):
		var p: Vector3 = place.call(rng.randf_range(-1.5, 1.3), rng.randf_range(-1.4, 1.0))
		_strap(p + Vector3.UP * rng.randf_range(0.05, 0.4), rng.randf_range(0.7, 1.3))


## At the breach the sweep runs out into the air: tips standing like a breaking wave's.
func _rim_horn() -> void:
	for k in range(13):
		var t := k / 12.0
		var s := _rim_long - rng.randf_range(0.9, 3.0)
		if _rim_over_gap(s, s):
			s = float(_rim_gap[1]) + 0.3
		var v := lerpf(0.3, 1.35, t) + rng.randf_range(-0.08, 0.08)
		var q := _rim_pt(s, v, -0.5)
		var ahead: Vector3 = _rim_at(s)[1]
		var inward: Vector3 = _rim_at(s)[2]
		var way := (ahead + Vector3.UP * lerpf(0.25, 0.95, sin(t * PI))).normalized()
		# They curl over toward her door, each as far as its own length lets it.
		var long := rng.randf_range(1.8, 4.0) * lerpf(0.75, 1.0, sin(t * PI)) * float(_rim_gap[3])
		var p: Vector3 = q[0]
		var pts := [p]
		for j in range(4):
			p += way * long * 0.25
			pts.append(p)
			way = (way + inward * rng.randf_range(0.1, 0.2) - Vector3.UP * 0.1).normalized()
		var col: Color = [NEST_PALE, WET_OAK * 2.1, GREY_OAK][k % 3]
		var tone := _rim_tone(col, 0.85)
		if k % 3 == 1:
			var size := Vector2(0.4, 0.1)
			var side: Vector3 = (q[1] as Vector3).cross(way).normalized()
			sweep(pts, side, size, size * 0.8, tone)
			_tear(p - side * 0.16, p + side * 0.16, way, q[1], 0.6, tone)
		else:
			var r := rng.randf_range(0.13, 0.27)
			round_wood(pts, [r, r, r * 0.92, r * 0.84, r * 0.7], tone, 8)
			_rim_snap(p, way, r * 0.7, 0.6)


## Ribs of whales and of ships' men, and what skulls have lodged in the pockets.
func _rim_bones() -> void:
	for k in range(int(_rim_long * 0.7)):
		var s := rng.randf_range(1.0, _rim_long - 0.5)
		var v := rng.randf_range(0.5, 0.95)
		var q := _rim_pt(s, v, -0.1)
		var way: Vector3 = _rim_at(s)[1]
		var big := rng.randf_range(0.8, 1.5)
		var p: Vector3 = q[0]
		var go: Vector3 = (q[1] * 0.8 + way * 0.5 + Vector3.UP * 0.5).normalized()
		var rib := [p]
		for j in range(7):
			p += go * 0.24 * big
			rib.append(p)
			go = (go + way * 0.3 - q[1] * 0.16 + Vector3.UP * 0.02).normalized()
		var girth := [0.07, 0.066, 0.06, 0.055, 0.047, 0.038, 0.027, 0.012]
		SHORE.tube(st, rib, girth.map(func(g: float) -> float: return g * big), BONE, 6)
	for k in range(int(_rim_long * 0.45)):
		_skull(_rim_pt(rng.randf_range(0.6, _rim_long), rng.randf_range(0.03, 0.4), 0.1)[0], 1.1)


## Wrack combed through it last, hanging from the crest the way the rake went.
func _rim_weed() -> void:
	for k in range(int(_rim_long * 1.05)):
		# In swathes, each dragged over the timbers in one pull.
		var s0 := rng.randf_range(0.2, _rim_long)
		var v0 := rng.randf_range(0.35, 0.86)
		if k % 3 == 0:
			v0 += 0.8  # over the back
		var tone0 := KELP_DARK.lerp(KELP, rng.randf())
		if k % 7 == 0:
			tone0 = KELP_PALE * 0.8
		var run := rng.randf_range(0.7, 1.9)
		var drop := rng.randf_range(0.3, 0.75)
		if _rim_over_gap(s0 - run, s0 + 0.6):
			if float(_rim_gap[2]) < 0.2:
				continue
			v0 = minf(v0, float(_rim_gap[2]))
		for i in range(11):
			var s := s0 + rng.randfn(0.0, 0.4)
			var v := v0 + rng.randfn(0.0, 0.07)
			var far := rng.randf_range(0.6, 1.1)
			var off := rng.randf_range(0.3, 0.5)
			var pts := []
			var lay := []
			for j in range(5):
				var t := j / 4.0
				var deep := maxf(v - drop * far * t * t, 0.02)
				var q := _rim_pt(s - run * far * t, deep, off - 0.16 * t + 0.04 * sin(t * 9.0 + i))
				pts.append(q[0])
				lay.append(q[1])
			var tone := _rim_tone(tone0, v)
			SHORE.strap(st, pts, rng.randf_range(0.16, 0.36), tone * 0.65, tone, lay)


## One box to every two metres or so, as wide as the wall's foot.
func _solids_nest_wall(node: Node3D) -> void:
	var n := ceili(_rim_long / 2.2)
	var long := _rim_long / n
	for k in range(n):
		var q := _rim_at((k + 0.5) * long)
		var way: Vector3 = q[1]
		var box := BoxShape3D.new()
		box.size = Vector3(long + 0.3, 2.0, float(q[4]) * 2.0)
		var turn := Basis(way, Vector3.UP, way.cross(Vector3.UP))
		_solid(node, box, Transform3D(turn, q[0] + Vector3(0, 0.9, 0)))


# --- a torn sail --------------------------------------------------------------


## A course torn off its yard and trodden over the wall. `size` counts like the wall's; the
## prop stands where the wall it lies on does, so it finds the same line.
func _l_nest_sail(size: float) -> void:
	_rim_read(int(size) - 1)
	var span: Array = b.z["lair"]["nest_sails"][int(size) - 1]
	var noise: FastNoiseLite = b.noise2
	var nu := 30
	var nv := 22
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / nu
		var v := lerpf(span[2], span[3], float(j) / nv)
		# It is caught at three places along the top, and sags in swags between them.
		var hang := absf(sin(u * PI * 3.0))
		var deep := float(j) / nv
		var s := lerpf(span[0], span[1], u) - deep * 0.9
		var fold := 0.17 * sin(u * 17.0 + 7.0 * noise.get_noise_2d(u * 30.0, deep * 14.0))
		fold *= 0.35 + 0.65 * deep
		var off := 0.62 + fold + 0.1 * noise.get_noise_2d(u * 30.0, deep * 25.0)
		return _rim_pt(s, v - 0.1 * hang * (1.0 - deep), off)[0]
	var skin := []
	for i in range(nu + 1):
		var row := []
		for j in range(nv + 1):
			var p: Vector3 = at.call(i, j)
			var du: Vector3 = at.call(mini(i + 1, nu), j) - at.call(maxi(i - 1, 0), j)
			var dv: Vector3 = at.call(i, mini(j + 1, nv)) - at.call(i, maxi(j - 1, 0))
			var n := du.cross(dv).normalized()
			var out: Vector3 = _rim_pt(lerpf(span[0], span[1], float(i) / nu), 0.7)[1]
			if n.dot(out) < 0.0:
				n = -n
			var tone := (
				_sail_dye(0.08 + 0.3 * float(i) / nu, float(j) / nv, p, 0.05 * (n.y - 0.3)) * 1.25
			)
			tone.a = 0.0
			row.append([p, n, tone])
		skin.append(row)
	for i in range(nu):
		for j in range(nv):
			var u := (i + 0.5) / nu
			var v := (j + 0.5) / nv
			var bite := 0.8 + 0.45 * noise.get_noise_2d(u * 60.0, 9.0)
			var hole := Vector2((u - 0.63) * 2.2, v - 0.48 - 0.5 * (u - 0.63)).length() < 0.13
			if v > bite or hole or minf(u, 1.0 - u) < 0.05 * absf(sin(v * 21.0)):
				continue
			SHORE.face(st, [skin[i][j], skin[i + 1][j], skin[i + 1][j + 1], skin[i][j + 1]])


# --- a galley's prow ----------------------------------------------------------


## The fore half of a galley, rammed bow-up through the wall. Local +x is the way she
## points; her after part is under the wrack.
func _l_nest_prow(size: float) -> void:
	var dim := Vector3(11.5, 3.1, 1.75) * size
	var lie := Transform3D(
		Basis(Vector3.BACK, 0.56) * Basis(Vector3.RIGHT, 0.34), Vector3(-1.5, 2.3, 0)
	)
	timber = Color(2.1, 2.1, 2.0, 1.0)
	bottom = PAYED * 1.9
	var gone := func(side: float, th: float, e: float) -> bool:
		# Torn off ragged where she broke, two boards stove in beside the stem.
		return e < 0.02 + 0.16 * dice(roundf(th * 24.0), side) or _rotted(dim, 0.07, side, th, e)
	_planking(lie, dim, -0.15, 0.985, gone, MADDER * 1.7)
	_frames(lie, dim, -0.1, 0.9, 0.62, 0.15)
	_lining(lie, dim, Vector2(0.0, 0.97), 0.9, DARK * 1.6, Vector3.UP)
	# Keel and stem in one sweep, the stem carried up into a curled head.
	var keel := []
	for j in range(7):
		keel.append(lie * _skin_pt(dim, lerpf(-0.1, 0.97, j / 6.0), 0.0, 1.0, 1.05))
	sweep(keel, lie.basis * Vector3.BACK, Vector2(0.22, 0.3), Vector2(0.2, 0.32), NEST_PALE * 0.6)
	var p := _skin_pt(dim, 0.97, 0.0, 1.0, 1.05)
	var stem := []
	var turn := 0.75
	for j in range(15):
		stem.append(lie * p)
		p += Vector3(cos(turn), sin(turn), 0) * (0.3 if j < 9 else 0.17) * size
		turn += 0.11 if j < 8 else 0.55
	var side := lie.basis * Vector3.BACK
	sweep(stem, side, Vector2(0.24, 0.42), Vector2(0.16, 0.17), NEST_PALE)
	# Gunwales, pale with handling, and the thwart her bow oars sat on.
	for s: float in [-1.0, 1.0]:
		var rail := []
		for j in range(9):
			var e := lerpf(0.16, 0.985, j / 8.0)
			rail.append(lie * (_skin_pt(dim, e, 1.0, s, 1.01) + Vector3(0, 0.06, 0)))
		sweep(rail, lie.basis * Vector3.UP, Vector2(0.13, 0.17), Vector2(0.13, 0.15), NEST_PALE)
	for e: float in [0.3, 0.52, 0.72]:
		var ends := [-1.0, 1.0].map(
			func(s: float) -> Vector3:
				return lie * (_skin_pt(dim, e, 1.0, s, 0.95) - Vector3(0, 0.28, 0))
		)
		sweep(ends, lie.basis * Vector3.RIGHT, Vector2(0.28, 0.07), Vector2(0.28, 0.07), SALT_OAK)
	timber = Color.WHITE
	bottom = PAYED
	_line(stem[7], on_ground(1.6, 2.1, 0.5), 0.3, 0.07)


# --- a ship's stern windows ---------------------------------------------------


## The stern of a great ship from her counter to her taffrail, flung against the wall on
## a slant: five lights with the glass gone, a gallery rail, and the iron crane that held
## her lantern, empty. Local +z is the way the windows look.
func _l_nest_stern(size: float) -> void:
	var lie := Transform3D(
		Basis(Vector3.BACK, -0.24) * Basis(Vector3.RIGHT, -0.34), Vector3(0, 0.85, 0)
	)
	var pale := NEST_PALE.lerp(WET_OAK, 0.3) * 0.68
	var red := MADDER.lerp(WET_OAK, 0.55) * 0.95
	lie.basis = lie.basis.scaled(Vector3.ONE * size)
	var half := func(y: float) -> float: return 2.35 - 0.16 * y  # she tumbles home
	var put := func(x: float, y: float, z: float) -> Vector3: return lie * Vector3(x, y, z)
	var right := (lie.basis * Vector3.RIGHT).normalized()
	var up := (lie.basis * Vector3.UP).normalized()
	var out := (lie.basis * Vector3.BACK).normalized()
	var board := func(a: Vector3, c: Vector3, side: Vector3, wide: float, thick: float, col: Color):
		var dim := Vector2(wide, thick) * size
		sweep([a, a.lerp(c, 0.5), c], side, dim, dim, col)
	# The black inside, behind everything.
	var back := [[-2.2, 0.2], [2.2, 0.2], [1.95, 2.65], [-1.95, 2.65]].map(
		func(q: Array) -> Vector3: return put.call(q[0], q[1], -0.22)
	)
	KIT.quad(st, back[0], back[1], back[2], back[3], DARK, out)
	# Counter and the boards over the lights.
	for k in range(8):
		var y := -0.55 + 0.24 * k if k < 6 else 2.28 + 0.24 * (k - 6)
		var w: float = half.call(y)
		var tone := (red if k in [3, 4] else WET_OAK * 1.5) * rng.randf_range(0.85, 1.15)
		var cut := 0.55 if k == 1 else 0.0
		board.call(put.call(-w, y, 0.0), put.call(w - cut, y, 0.0), up, 0.225, 0.07, tone)
	# Sill, head and the posts between the five lights.
	for y: float in [0.86, 2.12]:
		var w: float = half.call(y) + 0.1
		board.call(put.call(-w, y, 0.09), put.call(w, y, 0.09), up, 0.17, 0.24, pale * 1.08)
	for k in range(6):
		if k in [2, 4]:
			continue  # two of them are stove in
		var x := (k - 2.5) * 0.83
		var lean := 1.0 - 0.055 * 1.2
		var post := [put.call(x, 0.9, 0.08), put.call(x * lean, 2.1, 0.08)]
		board.call(post[0], post[1], right, 0.17, 0.18, pale)
	for k in range(5):
		var x := (k - 2.0) * 0.82
		# A round head to each light, and here and there a bar of its leads.
		var arch := []
		for j in range(7):
			var a := PI * j / 6.0
			arch.append(put.call(x - cos(a) * 0.35, 1.72 + sin(a) * 0.32, 0.05))
		if k in [1, 3, 4]:
			arch = arch.slice(0, 3)  # a stub of its head, and no more
		sweep(arch, out, Vector2(0.1, 0.09) * size, Vector2(0.1, 0.09) * size, pale * 0.9)
		if k == 0:
			board.call(put.call(x, 0.9, 0.0), put.call(x, 2.0, 0.0), right, 0.05, 0.05, pale * 0.7)
		if k in [0, 2]:
			var y := 1.36
			board.call(
				put.call(x - 0.4, y, 0.0), put.call(x + 0.4, y, 0.0), up, 0.05, 0.05, pale * 0.7
			)
	# The gallery: a rail on turned posts standing out below the lights.
	for k in range(13):
		if k in [3, 7, 8, 9, 11]:
			continue
		var x := (k - 6) * 0.37
		var line := [0.12, 0.25, 0.42, 0.6].map(
			func(y: float) -> Vector3: return put.call(x, y, 0.36)
		)
		round_wood(
			line,
			[0.05, 0.085, 0.045, 0.06].map(func(r: float) -> float: return r * size),
			pale * 0.95,
			6
		)
	board.call(put.call(-2.55, 0.06, 0.34), put.call(2.45, 0.06, 0.34), up, 0.14, 0.22, pale * 0.9)
	board.call(put.call(-2.55, 0.66, 0.36), put.call(0.75, 0.66, 0.36), up, 0.1, 0.2, pale)
	board.call(put.call(1.3, 0.62, 0.36), put.call(2.5, 0.68, 0.36), up, 0.1, 0.2, pale)
	# The quarter pieces up each side, and a taffrail bent like a drawn bow over the top.
	for s: float in [-1.0, 1.0]:
		var piece := []
		for j in range(6):
			var y := lerpf(-0.5, 2.7, j / 5.0)
			piece.append(put.call(s * (half.call(y) + 0.06), y, 0.1))
		sweep(piece, right, Vector2(0.26, 0.26) * size, Vector2(0.2, 0.24) * size, pale * 0.9)
	# It has snapped over the third light; the rest hangs off its own splinters.
	for q: Array in [[0.0, 0.24, pale], [-0.25, 0.3, red], [0.2, 0.11, pale * 0.7]]:
		var bow := []
		var hung := []
		for j in range(11):
			var t := j / 5.0 - 1.0
			var at := Vector2(t * 2.1, 2.72 + q[0] + 0.62 * (1.0 - t * t))
			if j <= 6:
				bow.append(put.call(at.x, at.y, 0.06 + 0.06 * q[0]))
			if j >= 7:
				var fall := Vector2(0.95, 3.15) + (at - Vector2(0.84, 3.25)).rotated(-0.5)
				hung.append(put.call(fall.x, fall.y - 0.55, 0.24 + 0.06 * q[0]))
		for part: Array in [bow, hung]:
			sweep(part, up, Vector2(q[1], 0.18) * size, Vector2(q[1], 0.18) * size, q[2])
		var way: Vector3 = (bow[6] - bow[5]).normalized()
		_tear(bow[6] - up * q[1] * 0.5, bow[6] + up * q[1] * 0.5, way, out, 0.55, WET_OAK * 1.6)
		way = (hung[0] - hung[1]).normalized()
		_tear(hung[0] - up * q[1] * 0.5, hung[0] + up * q[1] * 0.5, way, out, 0.4, WET_OAK * 1.6)
	for k in range(3):
		var x := (k - 2) * 0.7
		var top := 2.5 + 0.62 * (1.0 - x * x / 4.4)
		board.call(
			put.call(x, 2.4, -0.02), put.call(x, top, -0.02), right, 0.62, 0.05, WET_OAK * 1.4
		)
	# Her lantern's crane: a curled iron arm and the ring nothing hangs in.
	var arm := [[0.0, 3.3], [0.0, 3.85], [0.12, 4.2], [0.42, 4.36], [0.72, 4.24], [0.8, 4.0]]
	var iron := arm.map(func(q: Array) -> Vector3: return put.call(q[0], q[1], 0.15))
	SHORE.tube(st, iron, [0.08, 0.07, 0.065, 0.06, 0.05, 0.045], IRON * 2.6, 6)
	var ring := []
	for k in range(11):
		var a := TAU * k / 10.0
		ring.append(put.call(0.8 + cos(a) * 0.22, 3.78 + sin(a) * 0.22, 0.15))
	var girth := []
	girth.resize(11)
	girth.fill(0.04)
	SHORE.tube(st, ring, girth, IRON * 2.6, 5)
	_stern_buried(put, out)


## The wall has closed over her starboard third: spars, boards and a swathe of wrack.
func _stern_buried(put: Callable, out: Vector3) -> void:
	# [x and y of the foot, x and y of the head, thickness]
	for q: Array in [
		[2.9, -0.7, 0.75, 2.5, 0.17],
		[0.55, -0.75, 2.55, 2.0, 0.11],
		[3.0, 0.5, 1.0, 1.25, 0.22],
		[1.5, -0.6, 1.95, 3.1, 0.09],
		[-2.6, -0.75, 1.5, 0.05, 0.15],
	]:
		var a: Vector3 = put.call(q[0], q[1], 0.5)
		var c: Vector3 = put.call(q[2], q[3], 0.42)
		var tone := (GREY_OAK if q[4] > 0.12 else WET_OAK * 1.8) * rng.randf_range(0.7, 0.95)
		round_wood([a, a.lerp(c, 0.5), c], [q[4], q[4] * 0.95, q[4] * 0.75], tone, 7)
		_rim_snap(c, c - a, float(q[4]) * 0.75, 0.5)
	for k in range(34):
		var x := rng.randf_range(0.9, 2.7)
		var y := rng.randf_range(1.2, 3.0) - 0.25 * absf(x - 1.9)
		var long := rng.randf_range(0.8, 1.9)
		var pts := []
		for j in range(5):
			var t := j / 4.0
			pts.append(put.call(x + 0.3 * t * t, y - long * t, 0.52 + 0.1 * sin(t * 4.0 + k)))
		var tone := KELP_DARK.lerp(KELP, rng.randf() * 0.7)
		var lay := [out, out, out, out, out]
		SHORE.strap(st, pts, rng.randf_range(0.16, 0.34), tone * 0.65, tone, lay)


func _solids_nest_stern(node: Node3D) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(4.6, 2.4, 1.0)
	_solid(node, box, Transform3D(Basis(), on_ground(0, 0, 1.2)))


# --- her cast legs ------------------------------------------------------------


## Legs she drew herself out of when she last moulted, still hooked over the wall with
## their roots in the weave. `size` is how many; every second one has cracked through and
## lies open. Local +z is the way they step.
func _l_nest_legs(size: float) -> void:
	for k in range(int(size)):
		var x := (k - (size - 1.0) * 0.5) * 1.95
		_cast_leg(Vector3(x, 0, -0.5), [-0.35, 0.28][k % 2], [4.3, 3.7][k % 2], k % 2 == 1)


## One leg: a deep blade of an upper joint, a pinched knee, a ridged shin, and a long claw
## drawn out to a black point; or the shin snapped off hollow and the claw on the ground.
func _cast_leg(at: Vector3, splay: float, tall: float, cracked: bool) -> void:
	var fore := Vector3(sin(splay), 0, cos(splay))
	var side := Vector3(fore.z, 0, -fore.x)
	var spot := func(far: float, up: float) -> Vector3:
		return on_ground(at.x + fore.x * far, at.z + fore.z * far, up)
	var red := Color(0.27, 0.15, 0.1, 0.0) * 1.25
	var pale := SHELL_PALE * 1.15
	var knee: Vector3 = spot.call(0.75, tall)
	var upper := [
		spot.call(-1.5, tall * 0.42),
		spot.call(-0.75, tall * 0.74),
		spot.call(0.1, tall * 0.95),
		knee
	]
	_leg_shell(upper, [0.55, 0.72, 0.58, 0.2], [red, red, red * 1.1, pale])
	# The wrist: short, flared at its rim and lumped, set at an angle of its own.
	var wrist: Vector3 = spot.call(1.3, tall * 0.9) + side * 0.06
	_leg_shell(
		[knee, knee.lerp(wrist, 0.45) + Vector3.UP * 0.1, wrist],
		[0.27, 0.45, 0.19],
		[pale, red, pale]
	)
	var heel: Vector3 = spot.call(2.0, tall * 0.42) + side * 0.12
	var toe: Vector3 = spot.call(2.35, -0.12)
	var shin := [
		wrist, wrist.lerp(heel, 0.3) + fore * 0.16, wrist.lerp(heel, 0.7) + fore * 0.12, heel
	]
	if cracked:
		shin = shin.slice(0, 3)
		_leg_shell(shin, [0.24, 0.54, 0.42], [pale, red, red * 0.9])
		_cracked_end(shin[2], (shin[2] - shin[1] as Vector3).normalized(), 0.42, red)
		# What broke off it, lying where it fell.
		var lie := [
			spot.call(1.5, 0.2),
			spot.call(1.75, 0.26) + side * 0.5,
			spot.call(1.75, 0.16) + side * 1.1,
			spot.call(1.55, 0.05) + side * 1.6
		]
		_leg_shell(lie, [0.24, 0.24, 0.14, 0.015], [red, red * 0.7, CLAW_TIP * 2.0, CLAW_TIP])
	else:
		_leg_shell(shin, [0.24, 0.54, 0.36, 0.13], [pale, red, red * 0.9, pale])
		var claw := [heel, heel.lerp(toe, 0.3) + fore * 0.2, heel.lerp(toe, 0.7) + fore * 0.2, toe]
		_leg_shell(claw, [0.2, 0.2, 0.11, 0.012], [red, red * 0.6, CLAW_TIP * 2.0, CLAW_TIP])
	# Spines: a saw along the back of the upper joint, a sparser one down the shin.
	for q: Array in [[upper[1], upper[2], 5, 0.5], [shin[0], shin[2], 4, 0.42]]:
		for k in range(int(q[2])):
			var root: Vector3 = (q[0] as Vector3).lerp(q[1], (k + 0.3) / float(q[2]))
			var way := ((q[1] - q[0]) as Vector3).normalized()
			var out := side.cross(way).normalized()
			if out.dot(Vector3.UP + fore * 0.6) < 0.0:
				out = -out
			root += out * 0.3
			var tip := root + (out + way * 0.5) * float(q[3]) * rng.randf_range(0.7, 1.3)
			SHORE.tube(st, [root - out * 0.1, tip], [0.11, 0.008], pale, 4)
	# The weave has closed over the root of it.
	for k in range(14):
		var p: Vector3 = upper[0].lerp(upper[1], rng.randf_range(0.1, 1.0))
		var pts := []
		for j in range(5):
			var t := j / 4.0
			pts.append(
				p + side * (t - 0.4) * 1.3 + Vector3.UP * (0.5 - 1.5 * (t - 0.4) * (t - 0.4))
			)
		p = side * rng.randf_range(-0.4, 0.4)
		pts = pts.map(func(q: Vector3) -> Vector3: return q + p)
		var tone := KELP_DARK.lerp(KELP, rng.randf() * 0.7)
		SHORE.strap(st, pts, rng.randf_range(0.18, 0.34), tone * 0.65, tone)


## One joint of a cast leg through `line`: deeper than it is wide, keeled above and below
## and ridged down its flanks, each facet flat. `deep` is half its depth at each point.
func _leg_shell(line: Array, deep: Array, tone: Array) -> void:
	# Round the section: [across, up], the keels sharp and a ridge standing on each flank.
	var cut := [
		[0.0, 1.0],
		[0.34, 0.5],
		[0.3, 0.2],
		[0.52, -0.05],
		[0.3, -0.45],
		[0.0, -0.95],
		[-0.3, -0.45],
		[-0.52, -0.05],
		[-0.3, 0.2],
		[-0.34, 0.5],
	]
	var fine := []
	var last := line.size() - 1
	for i in range(last):
		for j in range(3 if i < last - 1 else 4):
			var t := j / 3.0
			var p: Vector3 = (line[i] as Vector3).cubic_interpolate(
				line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, last)], t
			)
			fine.append([p, lerpf(deep[i], deep[i + 1], t), tone[i].lerp(tone[i + 1], t)])
	var rings := []
	for i in range(fine.size()):
		var fwd: Vector3 = fine[mini(i + 1, fine.size() - 1)][0] - fine[maxi(i - 1, 0)][0]
		var across := fwd.cross(Vector3.UP).normalized()
		var up := across.cross(fwd).normalized()
		var d: float = fine[i][1] * (1.0 + 0.07 * sin(i * 2.3))
		rings.append(
			cut.map(func(q: Array) -> Vector3: return fine[i][0] + (across * q[0] + up * q[1]) * d)
		)
	for i in range(rings.size() - 1):
		for k in range(cut.size()):
			var k1 := (k + 1) % cut.size()
			var q := [rings[i][k], rings[i + 1][k], rings[i + 1][k1], rings[i][k1]]
			var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
			var out: Vector3 = mid - (fine[i][0] + fine[i + 1][0]) * 0.5
			var c: Color = fine[i][2].lerp(SHELL_PALE, 0.45 if k in [4, 5] else 0.0)
			c *= (
				(1.15 if k in [0, 9] else 0.82 if k in [1, 8] else 1.0) * rng.randf_range(0.88, 1.1)
			)
			c.a = SHORE.WORN
			KIT.quad(st, q[0], q[1], q[2], q[3], c, out)


## Where a leg has cracked through: shards of shell round a black hollow.
func _cracked_end(p: Vector3, way: Vector3, deep: float, tone: Color) -> void:
	var across := way.cross(Vector3.UP).normalized()
	var up := across.cross(way).normalized()
	for k in range(9):
		var a := TAU * k / 9.0
		var a1 := TAU * (k + 1) / 9.0
		var q := p + (across * cos(a) * 0.5 + up * sin(a)) * deep * 0.92
		var q1 := p + (across * cos(a1) * 0.5 + up * sin(a1)) * deep * 0.92
		var tip := q.lerp(q1, 0.5) + way * rng.randf_range(0.06, 0.42)
		var out := q.lerp(q1, 0.5) - p
		KIT.tri(st, q, q1, tip, tone * 1.2, out)
		KIT.tri(st, q, q1, tip, SHELL_PALE * 0.7, -out)
		KIT.tri(st, p, q, q1, DARK, way)


# --- her egg cases ------------------------------------------------------------


## A clutch laid in the lee of the wall: pale horn purses, long as a child, set on end
## against each other in a cup of wrack. `size` scales the clutch.
func _l_nest_clutch(size: float) -> void:
	for k in range(60):
		var a := rng.randf() * TAU
		var far := pow(rng.randf(), 0.4)
		_strap(on_ground(cos(a) * 1.5 * far * size, sin(a) * 0.95 * far * size, 0.1), 1.1)
	# [x, z, turn, how far stood up, length]
	for q: Array in [
		[-0.95, -0.3, 0.55, 1.0, 1.25],
		[-0.1, -0.5, -0.1, 1.2, 1.5],
		[0.85, -0.3, -0.5, 0.95, 1.3],
		[-0.5, 0.4, 0.9, 0.3, 1.15],
		[0.5, 0.45, -0.7, 0.35, 1.25],
	]:
		var turn := Basis(Vector3.UP, float(q[2])) * Basis(Vector3.RIGHT, -float(q[3]))
		turn = turn * Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2))
		var lift := lerpf(0.16, 0.5, sin(q[3])) * float(q[4])
		var at := on_ground(q[0] * size, q[1] * size, lift * size)
		_purse(Transform3D(turn.scaled(Vector3.ONE * float(q[4]) * size), at))


func _solids_nest_clutch(node: Node3D) -> void:
	for x: float in [-0.75, 0.0, 0.75]:
		_solid(node, b.call("_cyl", 0.95, 1.2), Transform3D(Basis(), on_ground(x, 0, 0.6)))


## One purse, flat in its own x-z plane and long in z: a ribbed pillow with four horns.
func _purse(at: Transform3D) -> void:
	var nu := 6
	var nv := 9
	for face_up: float in [1.0, -1.0]:
		var skin := []
		for i in range(nu + 1):
			var row := []
			for j in range(nv + 1):
				var u := lerpf(-1.0, 1.0, float(i) / nu)
				var v := lerpf(-1.0, 1.0, float(j) / nv)
				var full := (1.0 - u * u) * (1.0 - pow(absf(v), 4.0))
				var p := Vector3(u * (0.3 - 0.05 * v * v), face_up * 0.17 * full, v * 0.5)
				var n := Vector3(u * 1.2, face_up * 0.9, v * absf(v) * 0.9).normalized()
				var tone := PURSE_DEEP.lerp(PURSE, smoothstep(0.05, 0.5, full))
				tone = tone.lerp(PURSE_DEEP, 0.55 * exp(-pow((v + 0.1) * 3.5, 2.0)) * full)
				row.append([at * p, (at.basis * n).normalized(), tone])
			skin.append(row)
		for i in range(nu):
			for j in range(nv):
				SHORE.face(st, [skin[i][j], skin[i + 1][j], skin[i + 1][j + 1], skin[i][j + 1]])
	var big := at.basis.x.length()
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			var horn := [
				at * Vector3(s * 0.25, 0, e * 0.46),
				at * Vector3(s * 0.31, 0.02, e * 0.62),
				at * Vector3(s * 0.28, 0.06, e * 0.78),
				at * Vector3(s * 0.17, 0.1, e * 0.87)
			]
			var thick := [0.07, 0.055, 0.036, 0.01].map(func(r: float) -> float: return r * big)
			SHORE.tube(st, horn, thick, PURSE * 0.8, 5)

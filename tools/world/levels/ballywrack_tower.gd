extends "res://tools/world/levels/coast_houses.gd"
## The sea lord's tower house off Ballywrack's cliff (World & Levels tool, not shipped),
## laid a stone at a time like the cabins: rubble between dressed corner stones, stepped
## battlements with their coping, a slated roof inside the wall-walk, a corner turret with
## the watch fire. The hero only ever looks down on its head from the clifftop, so that is
## where the work is. References: Rockfleet and the Ballywrack concept pack (01, 02); the
## stepped merlons and wall-walks of Irish tower houses. Original work.

const HALF := Vector2(4.2, 4.7)
## Height of the wall-walk over the sea.
const TOP := 14.2
## Below this nobody on the clifftop can see the tower (test_act1_tower_house.gd), so the
## wall there is plain.
const LAID_FROM := 7.4
## How far the wall stands out at a height: a battered foot, then nearly upright.
const BATTER := [[0.6, 0.75], [3.2, 0.15], [LAID_FROM, 0.06], [TOP, 0.0]]
## Loops as [on the sea front?, how far along from the middle, height, lit].
const LOOPS := [
	[true, 1.2, 11.6, true],
	[true, -1.6, 8.6, false],
	[false, -1.4, 11.2, false],
	[false, 1.7, 8.8, true]
]
## The battlement: thickness, height of the breast wall, then each step of a merlon as
## [half its width, height].
const PARAPET := 0.46
const BREAST := 0.62
const MERLON := [[0.8, 1.15], [0.38, 1.72]]
const ROOF_IN := 1.1
const RIDGE := 2.3


func tower_house(holder: Node, id: String, x: float, y: float) -> void:
	begin(x, y, [x + 2.4, y - 9.0])
	xf.origin.y = 0.0
	_sea_rock(8.4, 2.4)
	_shaft()
	for front: bool in [true, false]:
		_lay_side(HALF, front, _shaft_stones(front))
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]:
		_quoins(corner)
	_openings()
	_machicolation()
	_battlements()
	_roof()
	_turret(Vector3(-HALF.x + 0.2, 0, -HALF.y + 0.2))
	_barred_bridge(HALF.x, HALF.y)
	var box := BoxShape3D.new()
	box.size = Vector3(HALF.x * 2.2, 15.0, HALF.y * 2.2)
	finish(holder, "LM_%s" % id, box, Transform3D(Basis(), Vector3(0, 7.5, 0)))


## Where the watch fire burns, in the zone.
func watch_fire(x: float, y: float) -> Vector3:
	begin(x, y, [x + 2.4, y - 9.0])
	xf.origin.y = 0.0
	return xf * Vector3(-4.0, 16.3, -4.5)


func _batter(y: float) -> float:
	for k in range(BATTER.size() - 1):
		if y <= BATTER[k + 1][0]:
			var t := inverse_lerp(BATTER[k][0], BATTER[k + 1][0], y)
			return lerpf(BATTER[k][1], BATTER[k + 1][1], clampf(t, 0.0, 1.0))
	return 0.0


## Lays one wall of a square `half` big round `mid`: the sea front (local +z) or the side
## that looks east along the cliff (+x). The camera sees no other.
func _lay_side(half: Vector2, front: bool, o: Dictionary, mid := Vector2.ZERO) -> void:
	var path := PackedVector2Array([Vector2(half.x, half.y), Vector2(half.x, -half.y)])
	if front:
		path = PackedVector2Array([Vector2(-half.x, half.y), Vector2(half.x, half.y)])
	for i in range(2):
		path[i] += mid
	_lay_along(path, o)


## Ashlar at the corners, rubble between: grey, a little cleaner than a cabin's.
func _tower_tone(up: float) -> Color:
	return _house_tone(lerpf(0.3, 0.9, up)) * 0.84


func _shaft_stones(front: bool) -> Dictionary:
	var middle := HALF.x if front else HALF.y
	var holes := []
	for q: Array in LOOPS:
		if q[0] == front:
			var u: float = middle + q[1]
			holes.append([u - 0.3, u + 0.3, q[2] - 0.8, q[2] + 0.84])
	return {
		"foot": LAID_FROM,
		"top": func(_u: float) -> float: return TOP,
		"lean": func(y: float) -> float: return -_batter(y),
		"holes": holes,
		"scale": 1.35,
		"longest": 0.95,
		"rough": 0.8,
		"tone": _tower_tone
	}


## The walls behind the stones, and the plain foot nobody sees.
func _shaft() -> void:
	for k in range(BATTER.size() - 1):
		var laid := k == BATTER.size() - 2
		var back := BACK if laid else 0.0
		var tone := Color(BLOCK * (0.36 if laid else 0.8), 0.0 if laid else BLOCK.a)
		var lifts := []
		for l: Array in [BATTER[k], BATTER[k + 1]]:
			lifts.append([float(l[0]), float(l[1]) - back])
		for f: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var out := Vector3(f.x, 0, f.y)
			var side := Vector3(-f.y, 0, f.x)
			var ext := HALF.x if f.x != 0.0 else HALF.y
			var wide := HALF.y if f.x != 0.0 else HALF.x
			var p := func(s: float, l: Array) -> Vector3:
				return out * (ext + l[1]) + side * s * (wide + l[1]) + Vector3(0, l[0], 0)
			KIT.quad(
				st,
				p.call(-1.0, lifts[0]),
				p.call(1.0, lifts[0]),
				p.call(1.0, lifts[1]),
				p.call(-1.0, lifts[1]),
				tone,
				out
			)


## Corner stones laid long and short by turns, up to the foot of the merlons.
func _quoins(corner: Vector2) -> void:
	var y := LAID_FROM
	var turn := rng.randi() % 2
	while y < TOP + BREAST - 0.1:
		var tall := minf(rng.randf_range(0.3, 0.42), TOP + BREAST - y)
		var half := Vector3(0.24, tall * 0.5 - 0.012, 0.42)
		if turn % 2 == 0:
			half = Vector3(0.42, half.y, 0.24)
		half *= Vector3(rng.randf_range(0.9, 1.12), 1.0, rng.randf_range(0.9, 1.12))
		var ext := _batter(y) + PROUD + 0.035
		var at := Vector3(
			corner.x * (HALF.x + ext - half.x), y + tall * 0.5, corner.y * (HALF.y + ext - half.z)
		)
		_dressed(Transform3D(Basis(), at), half)
		y += tall
		turn += 1


## Narrow loops in dressed surrounds; someone is awake behind two of them.
func _openings() -> void:
	for q: Array in LOOPS:
		var out := Vector3.BACK if q[0] else Vector3.RIGHT
		var side := Vector3.RIGHT if q[0] else Vector3.FORWARD
		var ext := (HALF.y if q[0] else HALF.x) + 0.02
		var f := Transform3D(Basis(side, Vector3.UP, out), out * ext + side * q[1])
		f.origin.y = q[2]
		for s: float in [-1.0, 1.0]:
			for k in range(3):
				var half := Vector3(0.1 + 0.07 * ((k + int(s > 0.0)) % 2), 0.225, 0.11)
				var at := Vector3(s * (0.15 + half.x), -0.45 + 0.46 * k, 0)
				_dressed(f * Transform3D(Basis(), at), half)
		_dressed(f * Transform3D(Basis(), Vector3(0, 0.79, 0.01)), Vector3(0.4, 0.1, 0.12))
		_dressed(f * Transform3D(Basis(), Vector3(0, -0.76, 0.03)), Vector3(0.38, 0.08, 0.15))
		KIT.box(
			glow() if q[3] else st,
			f,
			Vector3(0, 0, -0.06),
			Vector3(0.32, 1.4, 0.04),
			PANE_HOT if q[3] else DARK
		)


## A box on corbels over the door in the sea front, to drop stones from.
func _machicolation() -> void:
	var mid := Vector2(-0.4, HALF.y + 0.45)
	var half := Vector2(1.15, 0.45)
	var foot := TOP - 1.55
	var tall := TOP + BREAST - 0.1
	var at := Transform3D(Basis(), Vector3(mid.x, 0, mid.y))
	var dark := BLOCK * 0.36
	dark.a = 0.0
	KIT.box(
		st,
		at,
		Vector3(0, (foot + tall) * 0.5, -0.05),
		Vector3((half.x - BACK) * 2.0, tall - foot, (half.y - 0.08) * 2.0),
		dark
	)
	var o := {
		"foot": foot,
		"top": func(_u: float) -> float: return tall,
		"longest": 0.6,
		"rough": 0.8,
		"tone": _tower_tone
	}
	for front: bool in [true, false]:
		_lay_side(half, front, o, mid)
	for k in range(4):
		var x := lerpf(-half.x, half.x, (k + 0.5) / 4.0)
		var slab := Vector3(0.3, 0.05, half.y + 0.06)
		_dressed(at * Transform3D(Basis(), Vector3(x, tall + 0.04, 0)), slab)
	for e: float in [-0.95, -0.32, 0.32, 0.95]:
		for k in range(2):
			var stone := Vector3(0.13, 0.17, 0.2 + 0.2 * k)
			var out := Vector3(e, foot - 0.52 + 0.35 * k, -half.y + stone.z)
			_dressed(at * Transform3D(Basis(), out), stone)


## Irish battlements: a breast wall all round and merlons that step up in the middle, here
## and there with the top stones gone. Inside and out, and the coping the hero looks down on.
func _battlements() -> void:
	var dark := BLOCK * 0.36
	dark.a = 0.0
	for f: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var out := Vector3(f.x, 0, f.y)
		var side := Vector3(f.y, 0, -f.x)
		var ext := HALF.x if f.x != 0.0 else HALF.y
		var wide := HALF.y if f.x != 0.0 else HALF.x
		var at := Transform3D(Basis(side, Vector3.UP, out), out * ext + Vector3(0, TOP, 0))
		var steps := [[-wide, wide, 0.0, BREAST]]
		var holes := []
		var end := -wide
		for k in range(3):
			var u := lerpf(-wide, wide, (k + 0.5) / 3.0)
			var tiers := 1 if rng.randf() < 0.2 else 2
			var broad: float = MERLON[0][0]
			var slim: float = MERLON[1][0] if tiers == 2 else 0.0
			holes.append([end, u - broad, BREAST, 99.0])
			holes.append([u - broad, u - slim, MERLON[0][1], 99.0])
			holes.append([u + slim, u + broad, MERLON[0][1], 99.0])
			end = u + broad
			var under := BREAST
			for t in range(tiers):
				steps.append([u - MERLON[t][0], u + MERLON[t][0], under, MERLON[t][1]])
				under = MERLON[t][1]
		holes.append([end, wide, BREAST, 99.0])
		for s: Array in steps:
			KIT.column(
				st,
				at,
				s[0],
				s[1],
				0.1 - PARAPET,
				-0.1,
				s[2] - 0.1,
				s[3] - 0.04,
				s[3] - 0.04,
				dark,
				dark
			)
			_coping(at, s, steps)
			if float(s[2]) > 0.0:
				_merlon_end(at, s)
		_parapet_face(at, wide, holes, f.x + f.y > 0.0)


## The one face of a side of the battlement that the camera sees: the outer one in front, the
## inner one on the far sides.
func _parapet_face(at: Transform3D, wide: float, holes: Array, outer: bool) -> void:
	var z := 0.0 if outer else -PARAPET
	# Whoever walks the path has its outside on the right, and that is toward the camera.
	var ends := [Vector3(-wide, 0, z), Vector3(wide, 0, z)]
	var cuts := []
	for h: Array in holes:
		var span := [wide + float(h[0]), wide + float(h[1])]
		if not outer:
			span = [wide - float(h[1]), wide - float(h[0])]
		cuts.append([span[0], span[1], TOP + float(h[2]), h[3]])
	if not outer:
		ends.reverse()
	var path := PackedVector2Array()
	for p: Vector3 in ends:
		var q := at * p
		path.append(Vector2(q.x, q.z))
	var o := {
		"foot": TOP - (0.0 if outer else 0.05),
		"top": func(_u: float) -> float: return TOP + MERLON[1][1],
		"holes": cuts,
		"longest": 0.6,
		"rough": 0.8,
		"tone": _tower_tone
	}
	_lay_along(path, o)


## The end of a merlon's step that looks toward the camera: stones right through the wall.
func _merlon_end(at: Transform3D, s: Array) -> void:
	var way := at.basis.x
	var end := 1.0 if way.x + way.z > 0.0 else -1.0
	var u: float = s[1] if end > 0.0 else s[0]
	var y: float = s[2]
	while y < float(s[3]) - 0.05:
		var tall := rng.randf_range(0.24, 0.38)
		if float(s[3]) - y - tall < 0.16:
			tall = float(s[3]) - y
		var half := Vector3(rng.randf_range(0.11, 0.19), tall * 0.5 - 0.01, PARAPET * 0.5 + 0.045)
		var mid := Vector3(u - end * (half.x - 0.035), y + tall * 0.5, -PARAPET * 0.5)
		_dressed(at * Transform3D(Basis(), mid), half, _tower_tone(1.0))
		y += tall


## Flat stones along the top of a step, where no higher step stands on it.
func _coping(at: Transform3D, s: Array, steps: Array) -> void:
	var u: float = s[0]
	while u < float(s[1]) - 0.05:
		var long := minf(rng.randf_range(0.34, 0.62), float(s[1]) - u)
		if float(s[1]) - u - long < 0.16:
			long = float(s[1]) - u
		var mid := u + long * 0.5
		var free := true
		for other: Array in steps:
			if absf(float(other[2]) - float(s[3])) < 0.01:
				free = free and (mid < float(other[0]) - 0.1 or mid > float(other[1]) + 0.1)
		if free:
			var tip := Basis.from_euler(Vector3(rng.randfn() * 0.02, 0, rng.randfn() * 0.02))
			var half := Vector3(
				long * 0.5 - 0.012,
				rng.randf_range(0.04, 0.07),
				PARAPET * 0.5 + rng.randf_range(0.03, 0.1)
			)
			_dressed(at * Transform3D(tip, Vector3(mid, s[3] + 0.01, -PARAPET * 0.5)), half)
		u += long


## The wall-walk's flags, and inside them the slated roof with a chimney on each gable.
func _roof() -> void:
	var a := HALF.x
	var c := HALF.y
	KIT.quad(
		st,
		Vector3(-a, TOP, -c),
		Vector3(a, TOP, -c),
		Vector3(a, TOP, c),
		Vector3(-a, TOP, c),
		BLOCK * Color(0.8, 0.8, 0.8, 1),
		Vector3.UP
	)
	var x0 := a - ROOF_IN
	var z0 := c - ROOF_IN
	for s: float in [-1.0, 1.0]:
		KIT.quad(
			st,
			Vector3(s * x0, TOP + 0.1, -z0),
			Vector3(s * x0, TOP + 0.1, z0),
			Vector3(0, TOP + RIDGE, z0),
			Vector3(0, TOP + RIDGE, -z0),
			Color(SLATE * 0.4, 0.0),
			Vector3(s, 1.0, 0)
		)
		_slates(s, Vector2(x0, z0))
		_gable(s * z0, x0)
		_chimney(s * (z0 - 0.3))
	for k in range(13):  # ridge stones
		var z := lerpf(-z0 + 0.75, z0 - 0.75, (k + 0.5) / 13.0)
		var turn := Basis(Vector3.BACK, rng.randfn() * 0.05)
		var half := Vector3(0.17, 0.07, (z0 - 0.75) / 13.0 - 0.01)
		_dressed(Transform3D(turn, Vector3(0, TOP + RIDGE + 0.03, z)), half, DRESSED * 0.85)


## Heavy split slates, laid from the eaves up so that each row covers the heads of the last.
## They get smaller toward the ridge, and here and there one has slipped.
func _slates(s: float, half: Vector2) -> void:
	var slope := Vector2(half.x, RIDGE - 0.1)
	var long := slope.length()
	var fall := atan2(slope.y, slope.x)
	var up := 0.0
	while up < long - 0.1:
		var deep := lerpf(0.42, 0.27, up / long)
		var z := -half.y - rng.randf_range(0.0, 0.2)
		while z < half.y:
			var wide := rng.randf_range(0.26, 0.56)
			var z1 := minf(z + wide, half.y)
			var from := maxf(z, -half.y)
			z += wide
			if z1 - from < 0.08:
				continue
			var slip := rng.randf_range(-0.035, 0.035) - (0.12 if rng.randf() < 0.04 else 0.0)
			var on := up + deep * 0.5 + 0.06 + slip
			var at := Vector3(
				s * (half.x - cos(fall) * on), TOP + 0.13 + sin(fall) * on, (from + z1) * 0.5
			)
			var turn := Basis(Vector3.BACK, -s * (fall - 0.05))
			turn *= Basis(Vector3.UP, rng.randfn() * 0.025)
			var slate := Vector3(deep * 0.5 + 0.07, 0.026, (z1 - from) * 0.5 - 0.008)
			var tone := Color(SLATE * rng.randf_range(0.62, 1.12), 1.0)
			if rng.randf() < 0.12:
				tone *= Color(0.95, 1.0, 0.8)  # moss
			elif rng.randf() < 0.1:
				tone *= Color(1.25, 1.05, 0.85)
			_dressed(Transform3D(turn, at), slate, tone)
		up += deep


func _gable(z: float, x0: float) -> void:
	var dark := BLOCK * 0.36
	dark.a = 0.0
	KIT.tri(
		st,
		Vector3(-x0, TOP, z - signf(z) * 0.1),
		Vector3(x0, TOP, z - signf(z) * 0.1),
		Vector3(0, TOP + RIDGE, z - signf(z) * 0.1),
		dark,
		Vector3(0, 0, signf(z))
	)
	if z > 0.0:
		var o := {
			"foot": TOP,
			"top": func(u: float) -> float: return TOP - 0.1 + RIDGE * (1.0 - absf(u - x0) / x0),
			"longest": 0.6,
			"rough": 0.8,
			"tone": _tower_tone
		}
		_lay_along(PackedVector2Array([Vector2(-x0, z), Vector2(x0, z)]), o)
	# Barge stones up both slopes keep the wind from under the slates.
	var slope := Vector2(x0, RIDGE)
	for s: float in [-1.0, 1.0]:
		var n := 7
		for k in range(n):
			var t := (k + 0.5) / n
			var at := Vector3(s * x0 * (1.0 - t), TOP + 0.08 + RIDGE * t, z)
			var turn := Basis(Vector3.BACK, -s * atan2(slope.y, slope.x))
			_dressed(Transform3D(turn, at), Vector3(slope.length() * 0.5 / n - 0.01, 0.07, 0.2))


func _chimney(z: float) -> void:
	var half := Vector2(0.45, 0.35)
	var foot := TOP + RIDGE - 0.55
	var tall := TOP + RIDGE + 1.0
	var dark := BLOCK * 0.36
	dark.a = 0.0
	KIT.column(
		st, Transform3D(), -0.35, 0.35, z - 0.25, z + 0.25, foot - 0.5, tall, tall, dark, DARK
	)
	var o := {
		"foot": foot,
		"top": func(_u: float) -> float: return tall,
		"longest": 0.45,
		"rough": 0.8,
		"tone": _tower_tone
	}
	for front: bool in [true, false]:
		_lay_side(half, front, o, Vector2(0, z))
	for s: float in [-1.0, 1.0]:
		_dressed(Transform3D(Basis(), Vector3(s * 0.38, tall, z)), Vector3(0.13, 0.07, 0.44))
		_dressed(Transform3D(Basis(), Vector3(0, tall, z + s * 0.32)), Vector3(0.25, 0.07, 0.12))


## The corner turret on its corbels, and the iron basket the watch fire burns in.
func _turret(at: Vector3) -> void:
	const R := 1.35
	var dark := BLOCK * 0.36
	dark.a = 0.0
	var foot := TOP - 1.4
	var tall := TOP + 1.6
	KIT.prism(
		st, Transform3D(), at + Vector3(0, foot - 1.2, 0), 0.5, R, 1.2, 10, BLOCK * 0.8, BLOCK
	)
	KIT.prism(
		st, Transform3D(), at + Vector3(0, foot, 0), R - BACK, R - BACK, tall - foot, 14, dark, dark
	)
	var path := PackedVector2Array()
	for p: Vector2 in _ring(R, 28, DOOR + 180.0):
		path.append(p + Vector2(at.x, at.z))
	var o := {
		"foot": foot,
		"top": func(_u: float) -> float: return tall,
		"longest": 0.5,
		"rough": 0.3,
		"tone": _tower_tone
	}
	_lay_along(path, o)
	for k in range(14):
		var turn := Basis(Vector3.UP, TAU * k / 14.0)
		var half := Vector3(PI * R / 14.0 - 0.015, 0.06, 0.25)
		_dressed(Transform3D(turn, at + turn * Vector3(0, 0, R - 0.19) + Vector3(0, tall, 0)), half)
	for k in range(8):
		var o2 := Vector3.BACK.rotated(Vector3.UP, TAU * k / 8.0)
		KIT.beam(
			st,
			at + o2 * 0.32 + Vector3(0, tall, 0),
			at + o2 * 0.62 + Vector3(0, tall + 0.9, 0),
			0.06,
			IRON
		)
	for k in range(14):
		var coal := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		coal.y = tall + 0.35 + rng.randf() * 0.25
		KIT.rock(glow(), at + coal, Vector3(0.16, 0.12, 0.15), PANE, rng)


func _sea_rock(r: float, tall: float) -> void:
	var n := 0
	for ix in range(-11, 12):
		for iz in range(-11, 12):
			var p := Vector2(ix * 0.92 + (0.46 if iz % 2 else 0.0), iz * 0.8)
			var edge := r * (1.0 + 0.2 * sin(p.angle() * 3.0 + 1.0) + 0.1 * sin(p.angle() * 7.0))
			if p.length() > edge or (absf(p.x) < 3.4 and absf(p.y) < 3.9):
				continue
			var fall := 1.0 - p.length() / edge
			var h := lerpf(0.4, tall, clampf(fall * 2.4, 0.0, 1.0)) * rng.randf_range(0.65, 1.15)
			KIT.prism(
				st,
				Transform3D(Basis(Vector3.UP, rng.randf() * 0.2), Vector3(p.x, -2.0, p.y)),
				Vector3.ZERO,
				0.56,
				0.53,
				h + 2.0,
				6,
				BASALT * Color(1, 1, 1, 1),
				Color(0.24, 0.25, 0.22, 0.25)
			)
			n += 1


func _barred_bridge(_a: float, c: float) -> void:
	## A plank gangway from the cliff to the first-floor door, barred at this end.
	var y := 11.7
	var z0 := -c - 0.1
	var z1 := z0 - 3.4
	KIT.box(st, Transform3D(), Vector3(0.6, y + 1.1, -c - 0.02), Vector3(1.4, 2.2, 0.2), OAK)
	var n := 11
	for k in range(n):
		var z := lerpf(z0, z1, (k + 0.5) / n)
		if k == 6:
			continue
		KIT.box(
			st,
			Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), Vector3(0.6, y - 0.03, z)),
			Vector3.ZERO,
			Vector3(1.5, 0.07, 0.27),
			GREY_OAK * rng.randf_range(0.7, 1.05)
		)
	for s in [-0.1, 1.3]:
		KIT.beam(st, Vector3(s, y - 0.14, z0), Vector3(s, y - 0.14, z1 - 0.6), 0.14, TAR)
		KIT.beam(st, Vector3(s, y - 0.2, z1), Vector3(s, y + 1.15, z1), 0.12, OAK)
		KIT.beam(st, Vector3(s, y + 1.0, z0), Vector3(s, y + 0.86, (z0 + z1) * 0.5), 0.035, ROPE)
		KIT.beam(st, Vector3(s, y + 0.86, (z0 + z1) * 0.5), Vector3(s, y + 1.05, z1), 0.035, ROPE)
	for k in range(3):
		KIT.beam(
			st,
			Vector3(-0.5, y + 0.35 + k * 0.35, z1 - 0.1),
			Vector3(1.8, y + 0.55 + k * 0.28, z1 - 0.12),
			0.16,
			GREY_OAK
		)

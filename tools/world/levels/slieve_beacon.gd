extends RefCounted
## The court's works on the beacon knoll: the cold beacon tower, its fuel crib, the
## watch hut and the toll wall (World & Levels tool, not shipped), used by
## dress_slieve.gd. The stones, wood and cloth are slieve_beacon_laid.gd's.
## References: the cold-beacon concept pack, Moyry Castle, the drystone of the Mournes.
## Original work.

const LAID := preload("res://tools/world/levels/slieve_beacon_laid.gd")

## The tower: how high the shaft stands, and the top of its plinth, which is the door sill.
const TALL := 8.6
const SILL := 0.5
## How far round from the door the stones go: the camera never sees the rest.
const ROUND := 1.95
## Where the parapet has come down, in radians round from the door.
const GAP := Vector2(0.4, 1.0)
const DOOR_HALF := 0.72
const DOOR_TALL := 2.1

## Half the hut, to the middle of its walls.
const HUT := Vector2(2.6, 2.0)
## From the middle of the toll gate to the middle of a pier, and half a pier.
const PIER := 2.16
const PIER_HALF := 0.44

const DEAL := Color(0.25, 0.165, 0.115)
const DEAL_SPLIT := Color(0.5, 0.4, 0.28)
const SNOW := Color(0.7, 0.73, 0.79)

var b: Object  ## the zone builder (build_zone.gd)
var d: RefCounted  ## the dresser (dress_slieve.gd): its colours, materials and `sk`


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	d = dresser


func build(holder: Node, lm: Dictionary) -> bool:
	## True when this landmark is one of ours and now stands.
	var makers := {
		"beacon_tower": _tower,
		"fuel_crib": _fuel_crib,
		"watch_hut": _watch_hut,
		"toll_wall": _toll_wall
	}
	if not makers.has(lm["kind"]):
		return false
	(makers[lm["kind"]] as Callable).call(holder, String(lm["id"]), lm["pos"][0], lm["pos"][1])
	return true


# --- the beacon tower ---------------------------------------------------------


func _tower(holder: Node, id: String, x: float, y: float) -> void:
	## Squat battered drystone on a plinth of boulders, its barred door (local +z) to the
	## knoll; over it the court's black cloth, a parapet half thrown down and a fire basket
	## nobody has lit this winter.
	var knoll: Array = b.call("_clearing", "beacon_knoll")["center"]
	var yaw: float = d.call("_yaw_to", x, y, knoll[0], knoll[1])
	var p := LAID.new(b, d, id, d.call("_xf", x, y, yaw - 90.0, 0.06))
	_tower_heart(p)
	_plinth(p)
	_shaft(p)
	_doorway(p)
	_door_leaf(p)
	_roof(p)
	_parapet(p)
	_fallen(p)
	_cresset(p)
	_tower_cloth(p)
	var shape: CylinderShape3D = b.call("_cyl", 3.4, TALL)
	p.finish(holder, id, shape, Transform3D(Basis(), Vector3(0, TALL * 0.5, 0)))


## The face of the shaft `up` metres over the ground, metres from the tower's middle.
func _reach(up: float) -> float:
	return 2.74 + 0.36 * pow(1.0 - clampf((up - SILL) / 5.0, 0.0, 1.0), 1.7)


## A point of the tower: `a` radians round from the door, `up` metres high, `off` metres out.
func _round(a: float, up: float, off: float) -> Vector3:
	return Vector3(sin(a) * off, up, cos(a) * off)


func _tower_heart(p: LAID) -> void:
	## The dark middle that the joints show and that casts the tower's shadow, let in
	## behind the door.
	const SIDES := 40
	var lintel := SILL + DOOR_TALL
	var levels := [-0.4, SILL, SILL + 0.01, lintel, lintel + 0.01, 5.0, TALL]
	var inset := func(a: float, up: float) -> float:
		var door := absf(a) < 0.24 and up > SILL and up <= lintel
		return _reach(up) - (0.95 if door else 0.3)
	for i in range(SIDES):
		var a0 := TAU * i / SIDES - PI
		var a1 := TAU * (i + 1) / SIDES - PI
		for j in range(levels.size() - 1):
			var lo: float = levels[j]
			var hi: float = levels[j + 1]
			var mid := (a0 + a1) * 0.5
			var q := PackedVector3Array()
			for c: Vector2 in [Vector2(a0, lo), Vector2(a1, lo), Vector2(a1, hi), Vector2(a0, hi)]:
				q.append(_round(c.x, c.y, inset.call(c.x, c.y)))
			p.quad(p.heart, q, _round(mid, 0.1, 1.0).normalized(), LAID.DARK)


func _roof(p: LAID) -> void:
	## The watch's floor inside the parapet: wet flags, ash round the basket, and snow
	## blown up against the weather side.
	const SIDES := 28
	const RINGS := 9
	var at := func(i: int, j: int) -> Array:
		var a := TAU * i / SIDES
		var off := 2.75 * j / RINGS
		var q := _round(a, TALL + 0.06, off)
		var n: float = b.noise2.get_noise_2d(q.x * 16.0 + 50.0, q.z * 16.0)
		var deep := smoothstep(1.2, 2.5, off + n * 1.5 + 0.7 * sin(a + 2.6))
		q.y += 0.2 * deep + 0.03 * n
		var col: Color = (d.TOR_DARK as Color).lerp(d.CHAR, smoothstep(1.5, 0.5, off + n))
		return [q, Vector3.UP, col.lerp(Color(0.6, 0.63, 0.7), smoothstep(0.35, 0.5, deep))]
	for i in range(SIDES):
		for j in range(RINGS):
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			LAID.SHORE.face(p.heart, q)


func _plinth(p: LAID) -> void:
	## Boulders rolled together for a footing, with two steps let in before the door.
	var a := -ROUND
	while a < ROUND:
		var wide := p.rng.randf_range(0.5, 1.15)
		var mid := a + wide * 0.5 / 3.2
		a += wide / 3.2
		if absf(mid) < 0.3 + wide * 0.1:
			continue
		var tall := p.rng.randf_range(0.34, 0.6)
		var turn := Basis(Vector3.UP, mid + p.rng.randf_range(-0.06, 0.06))
		var at := Transform3D(turn, _round(mid, tall * 0.5 - 0.06, 2.98))
		var half := Vector3(wide * 0.52, tall * 0.5 + 0.06, 0.4)
		p.block(at, half, p.tone(0.12), p.rng.randf_range(0.35, 0.85), 0.34)
	for step: Array in [[0.0, 3.17, 1.02, 0.25], [0.27, 2.78, 0.86, 0.3]]:
		for side: float in [-1.0, 1.0]:
			var half := Vector3(float(step[2]) * 0.5, 0.15, step[3])
			var at := Vector3(side * half.x, float(step[0]) + 0.1, float(step[1]))
			var turn := Basis.from_euler(Vector3(0.03, side * 0.05, side * 0.02))
			p.block(Transform3D(turn, at), half, p.tone(0.5), 0.42, 0.12)


func _shaft(p: LAID) -> void:
	## The wall: long flat stones low, smaller higher up, two slits over the door.
	var at_door := ROUND * 3.0
	var hole := func(a: float, half: float, lo: float, hi: float) -> Array:
		return [at_door + a * 3.0 - half, at_door + a * 3.0 + half, lo - SILL, hi - SILL]
	var lintel := SILL + DOOR_TALL
	var place := func(m: Vector2) -> Transform3D:
		var up := m.y + SILL
		var a := (m.x - at_door) / 3.0
		var out := _reach(up) - 0.24 + p.rng.randf_range(-0.05, 0.05)
		var lean := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.1 * smoothstep(5.0, 1.0, up))
		return Transform3D(lean, _round(a, up, out))
	var tone := func(m: Vector2) -> Color:
		var up := m.y + SILL
		return _sooted(p, (m.x - at_door) / 3.0, up, p.tone(0.25 + up / 9.0) * 1.12)
	p.lay_face(
		at_door * 2.0,
		{
			"top": func(_x: float) -> float: return TALL - SILL,
			"big": 1.75,
			"deep": 0.52,
			"place": place,
			"tone": tone,
			"holes":
			[
				hole.call(0.0, DOOR_HALF + 0.34, SILL - 1.0, lintel),
				hole.call(0.0, 1.35, lintel, lintel + 0.46),
				hole.call(0.05, 0.13, 4.3, 5.35),
				hole.call(0.72, 0.12, 5.6, 6.5)
			]
		}
	)


## The soot old fires have left: it runs down from under the cresset in tongues, and
## licks up over the door's lintel. A ledge here and there keeps some snow (alpha).
func _sooted(p: LAID, a: float, up: float, col: Color) -> Color:
	var tongue := pow(0.5 + 0.5 * sin(a * 7.3 + 1.1) * cos(a * 1.9 + 0.3), 2.0)
	var top := smoothstep(TALL - 1.2 - 4.6 * tongue, TALL + 0.3, up)
	var over := smoothstep(5.2, 3.0, up) * smoothstep(2.8, 3.1, up)
	over *= smoothstep(0.42, 0.08, absf(a + 0.03))
	var out := col.lerp(Color(0.045, 0.04, 0.04), clampf(top * 0.92 + over * 0.75, 0.0, 0.9))
	out.a = 0.5 if p.rng.randf() < 0.16 else 0.0
	return out


func _doorway(p: LAID) -> void:
	## Upright jambs and one great lintel, snow lying along it.
	for side: float in [-1.0, 1.0]:
		var up := SILL
		for tall: float in [0.98, 0.42, 0.7]:
			var half := Vector3(0.2, tall * 0.5, 0.42)
			half.x *= 1.25 if tall < 0.5 else 1.0
			var at := Vector3(side * (DOOR_HALF + half.x), up + tall * 0.5, 2.8)
			var turn := Basis(Vector3.UP, side * 0.12 + p.rng.randf_range(-0.04, 0.04))
			p.block(Transform3D(turn, at), half, p.tone(0.8) * 1.08, 0.0, 0.14)
			up += tall
	var over := Vector3(0.03, SILL + DOOR_TALL + 0.24, 2.84)
	var turn := Basis(Vector3.BACK, -0.03)
	p.block(Transform3D(turn, over), Vector3(1.38, 0.25, 0.5), d.TOR * 1.15, 0.62, 0.2)
	var back := Transform3D(Basis(), over - Vector3(0, 0, 0.3))
	p.bar(p.heart, back, Vector3(2.5, 0.4, 0.8), LAID.DARK, LAID.DARK)


func _door_leaf(p: LAID) -> void:
	## The leaf, staved in at the top on one side, and the squared beam the court dropped
	## across it from outside.
	var wood := Color(0.235, 0.19, 0.15)
	var tops := [1.98, 1.9, 1.35, 0.95, 1.16, 1.86]
	for k in range(tops.size()):
		var wide := DOOR_HALF * 2.0 / tops.size()
		var tall: float = tops[k]
		var at := Vector3(-DOOR_HALF + wide * (k + 0.5), SILL + tall * 0.5, 2.5)
		at.z += p.rng.randf_range(-0.02, 0.02)
		var turn := Basis(Vector3.BACK, p.rng.randf_range(-0.015, 0.015))
		var col := wood * p.rng.randf_range(0.8, 1.25)
		p.timber(Transform3D(turn, at), Vector3(wide - 0.03, tall, 0.07), col, col)
		if tall < 1.5:  # the splinter left standing
			var tip := at + Vector3(0.03, tall * 0.5 + 0.1, 0)
			var lean := Basis(Vector3.BACK, 0.2)
			p.timber(Transform3D(lean, tip), Vector3(0.06, 0.34, 0.05), col * 1.3, col)
	for up: float in [0.38, 1.02]:
		var at := Transform3D(Basis(), Vector3(-0.08, SILL + up, 2.55))
		p.bar(p.iron, at, Vector3(1.24, 0.1, 0.03), d.IRON, d.IRON)
	var turn := Basis(Vector3.BACK, 0.07)
	var beam := Transform3D(turn, Vector3(0, SILL + 1.28, 3.32))
	p.timber(beam, Vector3(2.3, 0.2, 0.17), Color(0.33, 0.265, 0.2), d.ASH_WOOD)
	for q: Vector2 in [Vector2(-0.62, 0.8), Vector2(0.5, 0.55)]:
		var lying := beam.translated_local(Vector3(q.x, 0.11, 0))
		p.timber(lying, Vector3(q.y, 0.035, 0.12), SNOW * 0.85, SNOW * 0.85)
	for side: float in [-1.0, 1.0]:
		var hook := beam * Vector3(side * 0.94, 0, 0)
		p.bar(p.iron, Transform3D(turn, hook), Vector3(0.09, 0.27, 0.22), d.IRON, d.IRON)


func _parapet(p: LAID) -> void:
	## Corbels, a string course and a breast wall with wide gaps for the watch; on the
	## side toward the fuel a length of it has come down.
	for k in range(26):
		var a := TAU * k / 26.0
		var at := Transform3D(Basis(Vector3.UP, a), _round(a, TALL - 0.16, 2.86))
		p.block(at, Vector3(0.15, 0.17, 0.34), p.tone(0.7), 0.0, 0.3)
	for course in range(2):
		var a := p.rng.randf() * 0.3
		var end := a + TAU - 0.12
		while a < end:
			var wide := p.rng.randf_range(0.55, 1.05)
			var mid := wrapf(a + wide * 0.5 / 2.9, -PI, PI)
			a += wide / 2.9
			if course == 0 or mid < GAP.x or mid > GAP.y:
				_crown_stone(p, mid, 0.13 + 0.28 * course, Vector3(wide * 0.5, 0.14, 0.3))
	for k in range(9):
		var mid := wrapf(TAU * (k + 0.1) / 9.0, -PI, PI)
		if mid > GAP.x - 0.2 and mid < GAP.y + 0.2:
			continue
		var half := Vector3(0.52, 0.17, 0.27)
		if p.rng.randf() < 0.5:
			_crown_stone(p, mid, 0.72, half)
		else:
			_crown_stone(p, mid - 0.095, 0.72, half * Vector3(0.48, 1.0, 1.0))
			_crown_stone(p, mid + 0.095, 0.72, half * Vector3(0.48, 1.0, 1.0))
		if k % 4 != 3:  # a few have lost their caps
			_crown_stone(p, mid, 0.97, Vector3(0.57, 0.1, 0.33), 0.7)


func _crown_stone(p: LAID, a: float, up: float, half: Vector3, snow := 0.3) -> void:
	var turn := Basis(Vector3.UP, a + p.rng.randf_range(-0.05, 0.05))
	var col := _sooted(p, a, TALL - 0.5, p.tone(0.9)).lerp(d.TOR, 0.35) * 1.1
	p.block(Transform3D(turn, _round(a, TALL + up, 2.8)), half, col, snow, 0.25)


func _fallen(p: LAID) -> void:
	## What came down from the gap, lying on the plinth and against it, half drifted over.
	for k in range(11):
		var a := p.rng.randf_range(GAP.x + 0.05, GAP.y + 0.3)
		var on := k % 3 == 0
		var half := Vector3(0.36, 0.19, 0.25) * p.rng.randf_range(0.65, 1.15)
		var turn := (
			Basis(Vector3.UP, p.rng.randf() * TAU)
			* Basis(Vector3.BACK, p.rng.randf_range(-0.7, 0.7))
		)
		var at := _round(a, 0.56 if on else 0.14, 3.02 if on else 3.34)
		p.block(Transform3D(turn, at), half, p.tone(0.9) * 1.08, 0.55, 0.3)
	_drift(p, Vector2(-1.9, -0.5))
	_drift(p, Vector2(0.5, 1.6))


func _drift(p: LAID, span: Vector2) -> void:
	## Snow blown in against the foot, thin to nothing at either end.
	const PARTS := 16
	var rows := []
	for i in range(PARTS + 1):
		var t := float(i) / PARTS
		var a := lerpf(span.x, span.y, t)
		var fat := sin(t * PI) * (0.75 + 0.25 * sin(a * 9.0))
		var row := []
		for j in range(5):
			var s := j / 4.0
			var off := lerpf(2.9, 3.15 + 0.6 * fat, s)
			var q := _round(a, 0, off)
			var up := p.ground(q.x, q.z) + (0.36 * fat + 0.02) * (1.0 - s * s) - 0.03 * s
			var n := (_round(a, 0, 1.0) * (0.25 + s * 0.5) + Vector3.UP).normalized()
			var col := Color(0.6, 0.64, 0.72).lerp(SNOW, 1.0 - s * 0.6)
			row.append([Vector3(q.x, up, q.z), n, col])
		rows.append(row)
	for i in range(PARTS):
		for j in range(4):
			LAID.SHORE.face(
				p.heart, [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]]
			)


func _cresset(p: LAID) -> void:
	## The fire basket: straps and hoops on a tripod post, old charred billets under a
	## crust of snow, and the court's pennon at the back.
	var foot := Vector3(0, TALL + 0.1, 0)
	p.rod([foot, foot + Vector3(0, 1.3, 0)], 0.09, d.IRON, 6)
	for k in range(3):
		var a := TAU * k / 3.0 + 0.3
		p.rod([foot + _round(a, 0, 0.85), foot + _round(a, 0.95, 0.05)], 0.05, d.IRON)
	for hoop: Array in [[1.25, 0.42, 0.035], [1.6, 0.66, 0.035], [2.0, 0.86, 0.055]]:
		var ring := []
		for k in range(15):
			ring.append(foot + _round(TAU * k / 14.0, hoop[0], hoop[1]))
		p.rod(ring, hoop[2], d.IRON)
	for k in range(10):
		var a := TAU * k / 10.0
		var strap := [foot + _round(a, 1.22, 0.36), foot + _round(a, 1.6, 0.66)]
		strap.append(foot + _round(a, 2.0 + 0.12 * (k % 2), 0.87))
		p.rod(strap, 0.032, d.IRON)
	for k in range(9):
		var a := p.rng.randf() * TAU
		var way := _round(a, p.rng.randf_range(-0.1, 0.25), 1.0)
		var at := foot + Vector3(0, 1.5 + 0.035 * k, 0)
		p.pole([at - way * 0.5, at + way * 0.55], [0.085, 0.07], d.CHAR, 5)
	for k in range(6):  # old snow lodged among the billets
		var at := foot + _round(k * 1.05, 1.78 + 0.02 * k, 0.36 if k else 0.0)
		var half := Vector3(0.17, 0.05, 0.13) * p.rng.randf_range(0.7, 1.3)
		p.block(
			Transform3D(Basis(Vector3.UP, k * 2.0), at), half, Color(0.52, 0.55, 0.62), 0.0, 0.5
		)
	# Behind the basket as the camera looks, streaming along the wind.
	var post := foot + Vector3(1.5, 0, -1.3)
	p.pole([post, post + Vector3(0, 3.3, 0)], [0.05, 0.035], d.DARK_WOOD, 5)
	var wind := Vector3(0.94, 0, -0.34)
	var place := func(u: float, v: float) -> Vector3:
		var high := lerpf(0.78, 0.5, u)
		var fork := 0.5 * absf(v - 0.5) * smoothstep(0.6, 1.0, u)
		var at := post + Vector3(0, 3.2 - v * high - 0.34 * u * u, 0)
		at += wind * (u * 2.1 + fork) + Vector3(0.1, 0, 0.3) * sin(u * 7.0 + v) * u
		return at
	var dye := func(u: float, _v: float) -> Color:
		return Color(0.03, 0.03, 0.038) * (1.0 + 0.8 * sin(u * 7.0 + 1.0))
	p.sheet(Vector2i(10, 4), place, dye, p.eye)


func _tower_cloth(p: LAID) -> void:
	## PROPOSED for Story: the court hangs its black cloth on what it has put out.
	## It hangs from an iron rail beside the door, on the side the camera sees broadest.
	var a := _round(-1.1, 5.5, _reach(5.5) + 0.16)
	var c := _round(-0.47, 5.35, _reach(5.35) + 0.16)
	var out := _round(-0.785, 0.06, 1.0).normalized()
	a += out * 0.06
	c += out * 0.06
	var over := (c - a).normalized() * 0.16
	p.rod([a - over, c + over], 0.045, d.IRON, 5)
	p.black_cloth(a, c, 4.4, 0.3, out)


# --- the fuel crib ------------------------------------------------------------


func _fuel_crib(holder: Node, id: String, x: float, y: float) -> void:
	## The beacon's fuel, laid in before the winter and never touched: split bog-deal
	## stacked ends out between stakes under a torn hide, a rick of turf against it, and
	## the block it was split on. All of it stands on the ground the crib always took.
	var p := LAID.new(b, d, id, d.call("_xf", x, y, 15.0, 0.03))
	_deal_stack(p)
	_turf_rick(p)
	_hide(p)
	_chopping_block(p)
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.3, 2.0)
	p.finish(holder, id, box, Transform3D(Basis(), Vector3(0, 0.65, 0)))


func _deal_stack(p: LAID) -> void:
	p.bar(
		p.heart,
		Transform3D(Basis(), Vector3(0, 0.6, -0.4)),
		Vector3(1.5, 1.2, 1.0),
		LAID.DARK,
		LAID.DARK
	)
	var inward := Basis(Vector3.UP, PI * 0.5)
	for row in range(8):
		for k in range(9):
			var r := p.rng.randf_range(0.085, 0.118)
			var at := Vector3((k - 4) * 0.205 + 0.07 * (row % 2) - 0.035, 0.1 + row * 0.172, 0.24)
			at += Vector3(p.rng.randf_range(-0.02, 0.02), 0, p.rng.randf_range(-0.09, 0.09))
			var turn := inward * Basis(Vector3.UP, p.rng.randf_range(-0.05, 0.05))
			var bark := DEAL * p.rng.randf_range(0.8, 1.35)
			var split := DEAL_SPLIT.lerp(Color(0.34, 0.235, 0.16), p.rng.randf())
			p.billet(Transform3D(turn, at), 1.2, r, bark, split)
	for side: float in [-1.0, 1.0]:
		for z: float in [0.12, -0.75]:
			var foot := Vector3(side * 0.96, -0.1, z)
			p.pole([foot, foot + Vector3(side * 0.03, 1.72, 0)], [0.045, 0.035], d.DARK_WOOD, 5)


func _turf_rick(p: LAID) -> void:
	## Footed turf built up like a little wall, each row leaning on the last.
	for row in range(6):
		var count := 4 if row < 4 else 3
		for k in range(count):
			for deep in range(2):
				var at := Vector3(-0.83 + k * 0.27 + (row % 2) * 0.07, 0.08 + row * 0.145, 0)
				at.z = 0.82 - deep * 0.32 - row * 0.035
				var half := Vector3(0.14, 0.08, 0.19) * p.rng.randf_range(0.9, 1.08)
				var turn := Basis.from_euler(
					Vector3(-0.08, p.rng.randf_range(-0.16, 0.16), p.rng.randf_range(-0.2, 0.2))
				)
				var col: Color = d.SOD.lerp(d.PEAT, p.rng.randf() * 0.6) * 1.55
				var snow := 0.6 if row == 5 or (k == 3 and row == 3) else 0.0
				p.block(Transform3D(turn, at), half, col, snow, 0.25)


func _hide(p: LAID) -> void:
	## Hides thrown over the stack and held down with stones and a rope; the corner that
	## tore loose hangs off and shows the dry ends.
	var place := func(u: float, v: float) -> Vector3:
		var reach := 1.5 + 0.62 * smoothstep(0.75, 0.1, u) + 0.07 * sin(u * 23.0)
		var run := v * reach
		var flat := minf(run, 1.36)
		var z := -1.02 + flat + 0.05 * smoothstep(1.36, 1.6, run)
		var up := 1.5 + 0.1 * sin(u * PI) + 0.035 * sin(u * 17.0 + v * 5.0)
		up -= maxf(run - 1.32, 0.0) + 0.1 * smoothstep(0.2, 0.0, v)
		var out := minf(u * 2.6 - 0.62, 0.0)  # what hangs down over the western end
		z += 0.05 * sin(u * 19.0) * smoothstep(1.3, 1.9, run)
		if out < 0.0:
			up += out * (0.95 + 0.2 * sin(v * 15.0)) * 0.9
			return Vector3(-1.05 - 0.04 * sin(v * 21.0), up, z)
		return Vector3(-1.05 + (u - 0.238) * 2.8, up - 0.3 * smoothstep(0.95, 1.0, u), z)
	var dye := func(u: float, v: float) -> Color:
		var patch: float = b.noise2.get_noise_2d(u * 26.0, v * 17.0 + 9.0)
		var col := Color(0.25, 0.195, 0.145).lerp(Color(0.13, 0.1, 0.08), 0.5 + patch)
		var lying := smoothstep(0.0, 0.1, patch + 0.2 - 0.8 * absf(v - 0.36))
		return col.lerp(
			SNOW * 0.9, 0.9 * lying * smoothstep(0.8, 0.66, v) * smoothstep(0.2, 0.27, u)
		)
	p.sheet(Vector2i(26, 18), place, dye, Vector3(-0.1, 1.0, 0.5).normalized())
	for at: Vector3 in [
		Vector3(-0.72, 1.6, 0.12), Vector3(0.15, 1.68, 0.16), Vector3(0.8, 1.6, 0.1)
	]:
		var half := Vector3(0.17, 0.09, 0.13) * p.rng.randf_range(0.85, 1.25)
		p.block(Transform3D(Basis(Vector3.UP, p.rng.randf() * TAU), at), half, p.tone(0.8), 0.5)


func _chopping_block(p: LAID) -> void:
	## A round of the trunk with the axe left in it, billets and chips about its foot.
	var foot := Vector3(0.66, -0.05, 0.66)
	p.pole(
		[foot, foot + Vector3(0, 0.2, 0), foot + Vector3(0, 0.5, 0)], [0.33, 0.28, 0.27], DEAL, 9
	)
	var top := foot + Vector3(0, 0.5, 0)
	p.pole([top, top + Vector3(0, 0.02, 0)], [0.235, 0.235], DEAL_SPLIT * 0.95, 9)
	var haft := Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.62)
	var bite := top + Vector3(0.0, 0.07, 0.03)
	p.timber(
		Transform3D(haft, bite + haft * Vector3(0.36, 0, 0)),
		Vector3(0.78, 0.05, 0.045),
		d.ASH_WOOD,
		d.ASH_WOOD
	)
	p.bar(p.iron, Transform3D(haft, bite), Vector3(0.09, 0.3, 0.05), d.STEEL * 0.8, d.IRON)
	for q: Array in [[0.3, 0.94, 0.3], [0.12, 0.72, -0.5], [0.2, 0.5, 0.1]]:
		var turn := Basis(Vector3.UP, q[2])
		var at := Vector3(float(q[0]) - 0.1, 0.07, q[1])
		p.billet(Transform3D(turn, at), 0.42, 0.075, DEAL, DEAL_SPLIT)
	for k in range(9):
		var at := foot + _round(p.rng.randf() * TAU, 0.07, p.rng.randf_range(0.3, 0.42))
		at.x = minf(at.x, 0.97)
		at.z = minf(at.z, 0.97)
		var turn := Basis(Vector3.UP, p.rng.randf() * TAU)
		p.timber(Transform3D(turn, at), Vector3(0.12, 0.02, 0.05), DEAL_SPLIT, DEAL_SPLIT)


# --- the watch hut ------------------------------------------------------------


func _watch_hut(holder: Node, id: String, x: float, y: float) -> void:
	## The court's watch hut, burnt out and roofless. The camera looks in over its broken
	## south-east corner to the door in the west gable, where something looks back.
	var at := Transform3D(Basis(), d.w3(x, y, float(b.h_at(x - HUT.x, y)) - 0.05))
	var p := LAID.new(b, d, id, at)
	_hut_floor(p)
	_hut_walls(p)
	_hut_door(p)
	_hut_roof(p)
	var a := Vector3(-2.25, 1.72, HUT.y + 0.3)
	p.rod([a, a + Vector3(1.5, 0.05, 0)], 0.04, d.IRON, 5)
	p.black_cloth(a, a + Vector3(1.4, 0.04, 0), 1.35, 0.16, Vector3.BACK)
	var box := BoxShape3D.new()
	box.size = Vector3(HUT.x * 2.0 + 0.5, 2.0, HUT.y * 2.0 + 0.5)
	var node := p.finish(holder, id, box, Transform3D(Basis(), Vector3(0, 1.0, 0)))
	_hut_eyes(p, node, id)


func _hut_walls(p: LAID) -> void:
	## Each wall: [the middle of its start, turn, length, its height along it, holes].
	var ragged := func(v: float) -> float: return 0.1 * sin(v * 5.1) + 0.06 * sin(v * 11.0)
	var south := func(v: float) -> float:
		return lerpf(1.62, 0.5, smoothstep(2.3, 4.3, v)) + float(ragged.call(v))
	var east := func(v: float) -> float:
		return lerpf(0.45, 1.85, smoothstep(0.7, 2.9, v)) + float(ragged.call(v + 2.0))
	var north := func(v: float) -> float: return 1.9 + float(ragged.call(v + 1.0))
	var west := func(v: float) -> float:
		return minf(2.9 - absf(v - 2.0) * 0.5, 2.5 + 0.3 * sin(v * 6.0))
	var side := Basis(Vector3.UP, PI * 0.5)
	var corner := Vector3(-HUT.x, 0, -HUT.y)
	var door := [[1.5, 2.5, -1.0, 1.72], [1.1, 2.9, 1.72, 2.02]]
	for w: Array in [
		[corner, Basis(), HUT.x * 2.0, north, []],
		[Vector3(-HUT.x, 0, HUT.y), side, HUT.y * 2.0, west, door],
		[Vector3(HUT.x, 0, HUT.y), side, HUT.y * 2.0, east, []],
		[Vector3(-HUT.x - 0.2, 0, HUT.y), Basis(), HUT.x * 2.0 + 0.45, south, []]
	]:
		_hut_wall(p, w)


func _hut_wall(p: LAID, w: Array) -> void:
	var start: Vector3 = w[0]
	var turn: Basis = w[1]
	var tall: Callable = w[3]
	var spot := func(m: Vector2, off: float) -> Vector3:
		var at := start + turn * Vector3(m.x, 0, off)
		return at + Vector3(0, p.ground(at.x, at.z) + m.y, 0)
	var place := func(m: Vector2) -> Transform3D:
		var lean := turn * Basis(Vector3.UP, p.rng.randf_range(-0.05, 0.05))
		return Transform3D(lean, spot.call(m, p.rng.randf_range(-0.04, 0.04)))
	var tone := func(m: Vector2) -> Color:
		var top: float = tall.call(m.x)
		var burnt := smoothstep(0.4, 1.7, m.y) * (0.35 + 0.4 * sin(m.x * 2.3 + 0.7))
		var col := p.tone(0.2 + m.y * 0.5).lerp(d.CHAR, clampf(burnt, 0.0, 0.7))
		col.a = 0.6 if m.y > top - 0.22 else 0.0
		return col
	p.lay_face(
		w[2], {"top": tall, "big": 1.6, "deep": 0.5, "place": place, "tone": tone, "holes": w[4]}
	)
	var v := 0.2
	while v < float(w[2]) - 0.1:
		var high := minf(tall.call(v - 0.15), tall.call(v + 0.15)) - 0.12
		var low := -0.2
		for hole: Array in w[4]:
			if v > float(hole[0]) - 0.1 and v < float(hole[1]) + 0.1:
				low = hole[3]
		if high > low:
			var mid: Vector3 = spot.call(Vector2(v, (high + low) * 0.5), 0.0)
			p.bar(
				p.heart,
				Transform3D(turn, mid),
				Vector3(0.31, high - low, 0.32),
				LAID.DARK,
				LAID.DARK
			)
		v += 0.3


func _hut_floor(p: LAID) -> void:
	## Ash and wet char where the roof burnt, and the snow that has come in since, lying
	## along the north wall and in the lee of the corner.
	const N := Vector2i(16, 12)
	var at := func(i: int, j: int) -> Array:
		var x := lerpf(-HUT.x - 0.1, HUT.x, float(i) / N.x)
		var z := lerpf(-HUT.y, HUT.y, float(j) / N.y)
		var n: float = b.noise2.get_noise_2d(x * 21.0, z * 21.0)
		var deep := smoothstep(-0.9, -1.9, z + n * 0.9) * smoothstep(-2.4, -1.3, x)
		var up := p.ground(x, z) + 0.07 + 0.05 * n + 0.2 * deep
		var ash := Color(0.085, 0.077, 0.072).lerp(Color(0.2, 0.18, 0.165), 0.5 + n)
		var col := ash.lerp(SNOW, smoothstep(0.3, 0.5, deep))
		return [Vector3(x, up, z), Vector3(0, 1, 0.25 * deep).normalized(), col]
	for i in range(N.x):
		for j in range(N.y):
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			LAID.SHORE.face(p.heart, q)


func _hut_door(p: LAID) -> void:
	## The doorway through the west gable, black to its back, under its one long lintel.
	var g := p.ground(-HUT.x, 0.0)
	var back := Transform3D(Basis(), Vector3(-HUT.x - 0.2, g + 0.9, 0))
	p.bar(p.heart, back, Vector3(0.1, 1.9, 1.3), LAID.DARK * 0.4, LAID.DARK * 0.4)
	var turn := Basis(Vector3.UP, PI * 0.5)
	var lintel := Transform3D(turn, Vector3(-HUT.x + 0.03, g + 1.87, 0))
	p.block(lintel, Vector3(0.95, 0.15, 0.31), d.TOR * 1.05, 0.5, 0.2)
	for side: float in [-1.0, 1.0]:
		for k in range(3):
			var at := Vector3(-HUT.x + 0.03, g + 0.27 + k * 0.56, side * 0.58)
			p.block(Transform3D(turn, at), Vector3(0.13, 0.29, 0.29), p.tone(0.7), 0.0, 0.14)
	p.block(
		Transform3D(turn, Vector3(-HUT.x + 0.1, g + 0.02, 0)),
		Vector3(0.55, 0.08, 0.32),
		p.tone(0.9)
	)


func _hut_roof(p: LAID) -> void:
	## The ridge snapped and came down with its rafters; what is left is charcoal.
	var g := p.ground(0.0, 0.0)
	var up := Vector3(0, g, 0)
	var ash := Color(0.15, 0.14, 0.135)
	p.pole(
		[
			up + Vector3(-2.55, 2.62, 0.1),
			up + Vector3(-1.0, 1.72, 0.2),
			up + Vector3(0.45, 0.72, 0.35)
		],
		[0.13, 0.125, 0.06],
		d.CHAR * 1.2,
		7
	)
	p.pole(
		[
			up + Vector3(0.15, 0.16, 0.75),
			up + Vector3(1.4, 0.98, 0.3),
			up + Vector3(2.75, 1.86, -0.3)
		],
		[0.07, 0.125, 0.13],
		d.CHAR * 1.2,
		7
	)
	for q: Array in [
		[-1.75, -1.35, 0.5],
		[-0.85, -0.1, 0.95],
		[0.35, 0.05, 0.4],
		[1.05, 1.75, 0.9],
		[1.95, 1.6, 0.1]
	]:
		var head := up + Vector3(q[0], 2.02, -HUT.y - 0.1)
		var foot := up + Vector3(q[1], 0.14, q[2])
		var bend := head.lerp(foot, 0.55) - Vector3(0, 0.1, 0)
		p.pole([head, bend, foot], [0.075, 0.075, 0.04], d.CHAR.lerp(ash, p.rng.randf() * 0.5), 5)
	for k in range(7):  # laths and purlins lying where they fell
		var at := up + Vector3(p.rng.randf_range(-1.6, 1.6), 0.14, p.rng.randf_range(-0.6, 1.3))
		var way := _round(p.rng.randf() * TAU, p.rng.randf_range(0.0, 0.14), 0.55)
		p.pole([at - way, at + way], [0.05, 0.035], d.CHAR.lerp(ash, 0.4), 4)
	for k in range(9):  # the tumbled corner
		var at := Vector3(p.rng.randf_range(1.5, 2.6), 0, p.rng.randf_range(0.7, 1.95))
		at.y = p.ground(at.x, at.z) + 0.16
		var half := Vector3(0.26, 0.15, 0.2) * p.rng.randf_range(0.7, 1.2)
		var turn := Basis.from_euler(Vector3(p.rng.randfn() * 0.25, p.rng.randf() * TAU, 0.2))
		p.block(Transform3D(turn, at), half, p.tone(0.7), 0.6, 0.35)


func _hut_eyes(p: LAID, node: Node3D, id: String) -> void:
	var eyes := SurfaceTool.new()
	eyes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := p.ground(-HUT.x, 0.0)
	for dz: float in [-0.12, 0.12]:
		var at := Vector3(-HUT.x + 0.08, g + 1.32, dz)
		var tones := Color(0.35, 1.0, 0.3)
		b.call("_blob", eyes, at, Vector3(0.045, 0.027, 0.05), tones, 0.0, 0)
	var glow: Material = b.mat("court_eyes", Color(0.2, 0.9, 0.2), 1.0, Color(0.16, 1.0, 0.12), 1.7)
	var mi := MeshInstance3D.new()
	mi.mesh = b.call("_finish", eyes, glow, "mesh_%s_eyes" % id)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(node, mi, "SluaghEyes")


# --- the toll wall ------------------------------------------------------------


func _toll_wall(holder: Node, id: String, gx: float, gy: float) -> void:
	## The wall the court threw across the Gap to take toll at, from shoulder to shoulder:
	## uneven drystone that gives out at the cliffs, open only at the gate. The zone's edge
	## walls stop the hero, not this mesh.
	var p := LAID.new(b, d, id, Transform3D(Basis(), d.w3(gx, gy, float(b.h_at(gx, gy)))))
	for side: float in [-1.0, 1.0]:
		var far := 44.0 if side < 0.0 else 50.0
		var x := PIER + 0.3
		while x < far:
			var long := minf(p.rng.randf_range(5.5, 8.5), far - x)
			var from := x if side > 0.0 else -x - long
			_toll_length(p, from, long)
			x += long
	var lamp := Vector3(-2.8, 0, 0.1)
	lamp.y = p.ground(lamp.x, lamp.z) + 2.25
	_gate_pier(p, -PIER, lamp.y - 0.38)
	_gate_pier(p, PIER, p.ground(PIER, 0) + 2.55)
	_gate_leaf(p)
	_toll_chain(p)
	var node := p.finish(holder, id)
	_lantern(p, node, id, lamp)


## How far north or south of the gate's line the wall wanders.
func _wander(x: float) -> float:
	return -sin(x * 0.07) * 1.2


## How high the wall stands at x: the frost and the kerns have had some of it down.
func _toll_height(x: float) -> float:
	var n: float = b.noise.get_noise_2d(x * 4.0 + 60.0, 9.0)
	var down: float = smoothstep(0.1, 0.42, b.noise2.get_noise_2d(x * 2.2, 31.0))
	down *= smoothstep(3.2, 6.0, absf(x))
	var tall := 1.42 + 0.3 * n + 0.08 * sin(x * 3.7) - 0.8 * down
	# Low beside the western pier, where the lamp hangs over it.
	return lerpf(1.0, tall, smoothstep(-3.3, -4.3, x)) if x < 0.0 else tall


func _toll_length(p: LAID, from: float, long: float) -> void:
	## One length of it, built level as a mason does and stepped into the slope.
	var base := INF
	for i in range(13):
		base = minf(base, p.ground(from + long * i / 12.0, _wander(from + long * i / 12.0)))
	base -= 0.3
	var feet := []  # the ground, as holes the stones may not go into
	var cells := ceili(long / 0.4)
	for i in range(cells):
		var x := from + (i + 0.5) * long / cells
		feet.append([i * long / cells, (i + 1) * long / cells + 0.001, -9.0, _foot(p, x) - base])
	var top := func(u: float) -> float:
		var x := from + u
		return _foot(p, x) - base + (_toll_height(x) + 0.2 if _can_build(p, x) else -0.5)
	var place := func(m: Vector2) -> Transform3D:
		var x := from + m.x
		var bend := Basis(Vector3.UP, 0.084 * cos(x * 0.07) + p.rng.randf_range(-0.05, 0.05))
		var z := _wander(x) + p.rng.randf_range(-0.05, 0.05)
		return Transform3D(bend, Vector3(x, base + m.y, z))
	var tone := func(m: Vector2) -> Color:
		var up := base + m.y - _foot(p, from + m.x)
		var col := p.tone(up / 1.5)
		col.a = 0.55 if p.rng.randf() < 0.1 else 0.0
		return col
	var distant := absf(from + long * 0.5) > 20.0
	var o := {"top": top, "place": place, "tone": tone, "holes": feet, "deep": 0.66}
	o["big"] = 2.5 if distant else 1.7
	o["plain"] = func(_m: Vector2) -> bool: return distant
	p.lay_face(long, o)
	_toll_heart(p, from, long)
	_toll_cope(p, from, long, distant)


## The bottom of the wall at x, let a little into the ground.
func _foot(p: LAID, x: float) -> float:
	return p.ground(x, _wander(x)) - 0.2


## False where the shoulder is a cliff, where nobody could have laid it.
func _can_build(p: LAID, x: float) -> bool:
	return absf(_foot(p, x + 0.6) - _foot(p, x - 0.6)) / 1.2 < 1.5


func _toll_heart(p: LAID, from: float, long: float) -> void:
	var u := 0.0
	while u < long:
		var wide := minf(0.5, long - u)
		var x := from + u + wide * 0.5
		u += 0.5
		if not _can_build(p, x):
			continue
		var low := _foot(p, x) - 0.1
		var high := minf(
			_foot(p, x - 0.25) + _toll_height(x - 0.25), _foot(p, x + 0.25) + _toll_height(x + 0.25)
		)
		var at := Transform3D(Basis(), Vector3(x, (low + high) * 0.5, _wander(x)))
		p.bar(p.heart, at, Vector3(wide, high - low, 0.44), LAID.DARK, LAID.DARK)


func _toll_cope(p: LAID, from: float, long: float, distant: bool) -> void:
	## Stones on edge leaned together, flat ones among them, and wide places with none.
	var x := from
	var lean := p.rng.randf_range(0.25, 0.5) * (1.0 if p.rng.randf() < 0.5 else -1.0)
	while x < from + long - 0.05:
		var gone: float = b.noise2.get_noise_2d(x * 9.0, 77.0)
		var flat := p.rng.randf() < 0.34
		var half := Vector3(p.rng.randf_range(0.07, 0.17), p.rng.randf_range(0.11, 0.23), 0.0)
		if flat:
			half = Vector3(p.rng.randf_range(0.24, 0.48), p.rng.randf_range(0.06, 0.1), 0.0)
		half *= 1.35 if distant else 1.0
		half.z = p.rng.randf_range(0.2, 0.37)
		half.x = minf(half.x, maxf((from + long - x) * 0.5, 0.06))
		var mid := x + half.x
		x += half.x * 2.0 * p.rng.randf_range(0.92, 1.12)
		if gone > 0.16 or not _can_build(p, mid):
			continue
		var tip := p.rng.randf_range(-0.12, 0.12) if flat else lean + p.rng.randf_range(-0.2, 0.2)
		var turn := Basis(Vector3.UP, p.rng.randf_range(-0.3, 0.3)) * Basis(Vector3.BACK, tip)
		var up := _foot(p, mid) + 0.2 + _toll_height(mid) + half.y * 0.6
		var at := Vector3(mid, up, _wander(mid) + p.rng.randf_range(-0.07, 0.07))
		var snow := p.rng.randf_range(0.25, 0.7)
		p.block(Transform3D(turn, at), half, p.tone(0.95), snow, 0.15 if distant else 0.38)
	_spilled(p, from, long)


func _spilled(p: LAID, from: float, long: float) -> void:
	## What has come off it, on the camera's side, and only where nobody walks.
	for k in range(roundi(long * 0.9)):
		var x := from + p.rng.randf() * long
		var z := _wander(x) + p.rng.randf_range(0.5, 1.25)
		var half := Vector3(0.21, 0.13, 0.17) * p.rng.randf_range(0.6, 1.4)
		var turn := Basis.from_euler(Vector3(p.rng.randfn() * 0.25, p.rng.randf() * TAU, 0.0))
		var spot := p.xf * Vector3(x, 0, z)
		if absf(x) < 4.0 or _toll_height(x) > 1.35 or not _can_build(p, x):
			continue
		if b.lerp_field(b.sd_walk, spot.x, -spot.z) < 0.9:
			continue
		var at := Vector3(x, p.ground(x, z) + half.y * 0.5, z)
		p.block(Transform3D(turn, at), half, p.tone(0.8), 0.5)


func _gate_pier(p: LAID, x: float, top: float) -> void:
	## A pier of squared stones in uneven courses, one or two to a course, under a thick
	## cap; the eastern one has lost its upper courses and its cap hangs askew.
	var y := p.ground(x, 0) - 0.25
	var sound := x < 0.0
	p.bar(
		p.heart,
		Transform3D(Basis(), Vector3(x, (y + top) * 0.5, 0)),
		Vector3(PIER_HALF * 2.0 - 0.12, top - y, 0.86),
		LAID.DARK,
		LAID.DARK
	)
	while y < top - 0.05:
		var tall := minf(p.rng.randf_range(0.2, 0.42), top - y)
		if top - y - tall < 0.14:
			tall = top - y
		var cut := p.rng.randf_range(-0.16, 0.16)
		var parts := [[-PIER_HALF, PIER_HALF]]
		if p.rng.randf() < 0.55:
			parts = [[-PIER_HALF, cut], [cut, PIER_HALF]]
		for q: Array in parts:
			var half := Vector3((float(q[1]) - float(q[0])) * 0.5, tall * 0.5 + 0.004, 0.5)
			var at := Vector3(x + (float(q[0]) + float(q[1])) * 0.5, y + tall * 0.5, 0)
			at.z = p.rng.randf_range(-0.03, 0.03)
			var turn := Basis(Vector3.UP, p.rng.randf_range(-0.035, 0.035))
			_squared(p, Transform3D(turn, at), half, p.tone((y + 0.3) / 1.6) * 1.1)
		y += tall
	var cap := Transform3D(Basis(Vector3.UP, 0.05), Vector3(x, top + 0.09, 0))
	if not sound:
		var slid := Basis(Vector3.UP, 0.35) * Basis(Vector3.BACK, -0.16)
		cap = Transform3D(slid, Vector3(x + 0.24, top + 0.13, 0.06))
	p.block(cap, Vector3(0.55, 0.11, 0.62), d.TOR * 1.1, 0.75, 0.2)


## A pier's stone: dressed square, so that it beds close, with its corners worn off.
func _squared(p: LAID, at: Transform3D, half: Vector3, col: Color) -> void:
	p.laid(at, LAID.SPLIT.block(half + Vector3(0.012, 0.012, 0), p.rng, 0.022, 4, 0.13), col)


func _gate_leaf(p: LAID) -> void:
	## The gate's leaf, torn off and thrown flat on the road beyond the gap.
	var c := Vector3(-0.1, 0, -4.9)
	var along := Basis(Vector3.UP, 0.5)
	var spot := func(u: float, v: float) -> Vector3:
		var q := c + along * Vector3(u, 0, v)
		return Vector3(q.x, p.ground(q.x, q.z), q.z)
	var right: Vector3 = (spot.call(1.3, 0.0) - spot.call(-1.3, 0.0)).normalized()
	var up: Vector3 = (spot.call(0.0, 0.8) - spot.call(0.0, -0.8)).cross(right).normalized()
	var lie := Transform3D(Basis(right, up, right.cross(up)), spot.call(0.0, 0.0))
	var oak := Color(0.2, 0.15, 0.11)
	for k in range(7):
		var short := 0.9 if k == 2 else (0.35 if k == 5 else 0.0)
		var size := Vector3(2.75 - short, 0.05, 0.215)
		var turn := Basis(Vector3.UP, p.rng.randf_range(-0.015, 0.015))
		var at := Vector3(-short * 0.5, 0.045, (k - 3) * 0.24)
		var col := oak * p.rng.randf_range(0.75, 1.35)
		p.timber(lie * Transform3D(turn, at), size, col, d.ASH_WOOD)
	for u: float in [-1.05, 0.05, 1.05]:
		var at := lie * Transform3D(Basis(), Vector3(u, 0.095, 0))
		p.timber(at, Vector3(0.17, 0.05, 1.72), oak * 1.2, oak)
	for v: float in [-0.55, 0.55]:
		var at := lie * Transform3D(Basis(), Vector3(-0.55, 0.13, v))
		p.bar(p.iron, at, Vector3(1.6, 0.02, 0.09), d.IRON, d.IRON)


func _toll_chain(p: LAID) -> void:
	## PROPOSED for Story: the chain the court drew across for its toll. It still hangs
	## from its staple on the eastern pier and lies trampled across the road.
	var hang := Vector3(PIER - 0.3, p.ground(PIER, 0) + 1.25, 0.52)
	var line := [hang, hang + Vector3(-0.05, -0.6, 0.06)]
	for k in range(26):  # thrown down in slack loops, over to the other pier
		var t := k / 25.0
		var q := Vector2(lerpf(1.75, -1.35, t), 0.95 + 0.2 * t)
		q += Vector2(0.3 * cos(t * 17.0), 0.34 * sin(t * 17.0)) * smoothstep(0.0, 0.15, t)
		line.append(Vector3(q.x, p.ground(q.x, q.y) + 0.045, q.y))
	var ring := []
	for k in range(9):
		ring.append(hang + Vector3(sin(TAU * k / 8.0), cos(TAU * k / 8.0), 0.2) * 0.1)
	p.rod(ring, 0.03, d.IRON)
	var curve := Curve3D.new()
	for q: Vector3 in line:
		curve.add_point(q)
	var long := curve.get_baked_length()
	var at := 0.0
	var turned := false
	while at < long:
		var here := curve.sample_baked(at)
		var way := (curve.sample_baked(at + 0.1) - here).normalized()
		if way == Vector3.ZERO:
			break
		var side := way.cross(Vector3.UP if absf(way.y) < 0.8 else Vector3.BACK).normalized()
		var basis := Basis(way, side.cross(way), side)
		var size := Vector3(0.15, 0.03, 0.095) if turned else Vector3(0.13, 0.06, 0.03)
		p.bar(p.iron, Transform3D(basis, here), size, d.IRON * 0.8, d.IRON)
		turned = not turned
		at += 0.125


func _lantern(p: LAID, node: Node3D, id: String, at: Vector3) -> void:
	## Hung from an iron crook let into the western pier, where the layout has its light.
	## The pier is kept lower than the lamp, or it would hide it from the camera.
	var bracket := at + Vector3(0, 0.46, 0)
	var iron := LAID.new(b, d, id, p.xf)
	var crook := [at + Vector3(0.5, -0.45, -0.1), at + Vector3(0.5, 0.36, -0.1)]
	crook.append_array([at + Vector3(0.42, 0.56, -0.08), at + Vector3(0.24, 0.63, -0.04)])
	crook.append_array([at + Vector3(0.07, 0.58, 0), bracket])
	iron.rod(crook, 0.04, d.IRON, 6)
	iron.rod([bracket, at + Vector3(0, 0.24, 0)], 0.02, d.IRON)
	var roof := [at + Vector3(0, 0.15, 0), at + Vector3(0, 0.27, 0)]
	LAID.SHORE.tube(iron.iron, roof, [0.19, 0.04], d.IRON, 6)
	LAID.SHORE.tube(
		iron.iron, [at - Vector3(0, 0.2, 0), at - Vector3(0, 0.15, 0)], [0.15, 0.15], d.IRON, 6
	)
	for k in range(4):
		var out := _round(TAU * k / 4.0, 0.0, 0.14)
		iron.rod([at + out - Vector3(0, 0.17, 0), at + out + Vector3(0, 0.17, 0)], 0.016, d.IRON)
	p.extra(node, "Bracket", id, iron.iron, d.call("_metal"), false)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends := [at - Vector3(0, 0.15, 0), at + Vector3(0, 0.15, 0)]
	LAID.SHORE.tube(glass, ends, [0.105, 0.105], Color(0.55, 0.2, 0.05), 6)
	var glow: Material = b.mat("toll_lamp", Color.WHITE, 1.0, Color(1.0, 0.34, 0.05), 1.5)
	p.extra(node, "Lantern", id, glass, glow, false)

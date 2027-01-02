extends RefCounted
## Reed beds and marram tussocks of the Drowned Strand (World & Levels tool, not
## shipped). Common reed and bulrush stand in the water along the margins of the pools
## and channels, where the layout's "reed_beds" puts them, with open water between; big
## old marram tussocks break the dune edge beside the sandy tracks into clumps.
## The camera looks from the south-east, so nothing here is ever tall enough to hide
## ground the hero can walk on (`room`). It rolls its own dice: no other plant moves.
## Concept packs: drowned-strand-dunes 01, drowned-strand-living-sea 01. Original work.

const SHORE := preload("res://tools/world/levels/shore_kit.gd")

## A thing of height H hides the ground up to 1.41 H north-west of it.
const HIDES := 1.41
## Roots keep this far off walkable ground and off the crossings' decks.
const OFF_THE_WAY := 0.6
## Towards the right of the picture, and towards the camera, in world axes.
const ACROSS := Vector3(0.7071, 0, -0.7071)
const NEAR := Vector3(0.7071, 0, 0.7071)
## The way the wind off the sea lays everything.
const LEE := Vector3(0.93, 0, -0.36)

## How tall the reed meshes are made.
const FULL := 2.25

const FOOT := Color(0.022, 0.03, 0.028)
const STEM := Color(0.125, 0.12, 0.058)
const STRAW := Color(0.66, 0.54, 0.3)
const PLUME := Color(0.5, 0.38, 0.25)
const MACE := Color(0.06, 0.038, 0.026)
const MARRAM_DARK := Color(0.035, 0.045, 0.026)
const MARRAM_PALE := Color(0.56, 0.47, 0.26)

var b: Object
var d: Object
var rng := RandomNumberGenerator.new()


## Plants the beds, the old stakes among them and the tussocks. `dresser` is
## dress_strand.gd, which knows where the dunes, the rock and the props are.
func build(builder: Object, dresser: Object, holder: Node) -> void:
	b = builder
	d = dresser
	var beds: Dictionary = b.z["strand"].get("reed_beds", {})
	rng.seed = int(b.z["seed"]) + 660
	var lists := {
		"ReedStand": [], "ReedStandB": [], "ReedStray": [], "Bulrush": [], "MarramTussock": []
	}
	for stand: Array in beds.get("stands", []):
		_bed(lists, stand)
	_tussocks(lists["MarramTussock"])
	var meshes := {
		"ReedStand": _reed_mesh(1, 1.0),
		"ReedStandB": _reed_mesh(2, 0.5),
		"ReedStray": _stray_mesh(),
		"Bulrush": _bulrush_mesh(),
		"MarramTussock": _tussock_mesh(),
	}
	for k: String in lists:
		b.call("_scatter", holder, k, meshes[k], lists[k], false)
	var stakes := []
	for s: Array in beds.get("stakes", []):
		var turn := Basis(Vector3.UP, deg_to_rad(s[2]))
		stakes.append(Transform3D(turn, d.call("w3", s[0], s[1], _water_at(s[0], s[1]))))
	b.call("_scatter", holder, "DrownedStakes", _stakes_mesh(), stakes, false)
	for k: String in lists:
		print("strand reeds: %s %d x %d" % [k, lists[k].size(), meshes[k].get_faces().size() / 3])


## Metres from the nearest ground the hero can walk on, decks included; under 0 on it.
func off_the_way(x: float, y: float) -> float:
	var walk: float = b.lerp_field(b.sd_walk, x, y)
	var pool: float = b.lerp_field(b.sd_pool, x, y)
	var plank: float = b.lerp_field(b.sd_plank, x, y)
	return maxf(walk, minf(-pool, plank))


## How tall a thing at this place may be before it hides walkable ground.
func room(x: float, y: float) -> float:
	var far := 0.0
	while far < 6.0:
		if off_the_way(x - far * 0.7071, y + far * 0.7071) <= 0.1:
			break
		far += 0.2
	return far / HIDES


# --- where they stand -----------------------------------------------------------


## One bed: [x, y, half length, bend, heading, height, "reed" or "bulrush"]: a ragged
## crescent of up to seven leaning clumps with water between them, thick and tall at its
## start and thinning out along the heading. `bend` is how far its ends swing to the left
## of the heading, in metres. Stray stems stand between the clumps and past its thin end.
func _bed(lists: Dictionary, s: Array) -> void:
	var half: float = s[2]
	var count := clampi(roundi(half * 2.5), 2, 7)
	var kept := 0
	for k in range(count):
		# Closer together at the thick end.
		var t := pow((k + 0.5) / count, 1.45) * 2.0 - 1.0
		var p := _on_the_arc(s, t + rng.randf_range(-0.3, 0.3) / count)
		p += Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 0.3)
		var tall := float(s[5]) * lerpf(1.0, 0.58, (t + 1.0) * 0.5)
		tall *= [1.0, 0.66, 1.0, 0.56][k % 4] * rng.randf_range(0.92, 1.08)
		var kind := "ReedStand" if k % 2 == 0 else "ReedStandB"
		if s[6] == "bulrush" and k % 3 < 2:
			kind = "Bulrush"
		kept += 1 if _plant(lists[kind], p, tall) else 0
		if k * 2 > count:
			continue
		# At the thick end lesser clumps lean out of its sides; the thin end stands alone.
		var beside := ACROSS * rng.randf_range(0.45, 0.7) * (1.0 if k % 2 == 0 else -1.0)
		p += Vector2(beside.x, -beside.z)
		kind = "ReedStandB" if kind == "ReedStand" else "ReedStand"
		_plant(lists[kind], p, tall * rng.randf_range(0.5, 0.75))
		if k == 0 and count > 3:
			p -= Vector2(beside.x, -beside.z) * 2.0
			_plant(lists[kind], p, tall * rng.randf_range(0.7, 0.85))
	for k in range(count):
		var p := _on_the_arc(s, rng.randf_range(-0.9, 1.35))
		p += Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.25, 0.7)
		_plant(lists["ReedStray"], p, float(s[5]) * rng.randf_range(0.5, 0.95))
	if kept * 2 < count:
		print("  reed bed at %s, %s: only %d of %d clumps fit" % [s[0], s[1], kept, count])


func _on_the_arc(s: Array, t: float) -> Vector2:
	var along := Vector2.from_angle(deg_to_rad(s[4]))
	return (
		Vector2(s[0], s[1])
		+ along * t * float(s[2])
		+ along.rotated(PI * 0.5) * t * t * float(s[3])
	)


## Sets one clump, cut down to what the camera allows there; false where none may stand.
func _plant(list: Array, p: Vector2, tall: float) -> bool:
	var level := _water_at(p.x, p.y)
	# Drowned rock is as good as mud; rock that stands clear is not.
	if off_the_way(p.x, p.y) < OFF_THE_WAY + 0.25 or d.rock.top_at(p.x, p.y) > level + 0.25:
		return false
	var h := minf(tall, room(p.x, p.y))
	if h < 0.45:
		return false
	var wide := clampf(h / FULL * 1.15, 0.65, 1.15)
	var turn := Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
	turn = turn.scaled(Vector3(wide, h / FULL, wide))
	list.append(Transform3D(turn, d.call("w3", p.x, p.y, maxf(level, b.h_at(p.x, p.y) - 0.04))))
	return true


func _water_at(x: float, y: float) -> float:
	var level := -100.0
	var best := 1.5
	for pool: Dictionary in b.z["pools"]:
		for c: Array in pool["circles"]:
			var off := Vector2(x - c[0], y - c[1]).length() - float(c[2])
			if off < best:
				best = off
				level = pool["level"]
	return level


## Old tussocks on the dunes near the way: families of one big and two or three lesser,
## on ground that stands higher than what lies round it, never an even sprinkle.
func _tussocks(list: Array) -> void:
	rng.seed = int(b.z["seed"]) + 661
	var homes: Array[Vector2] = []
	for k in range(40000):
		var p := Vector2(
			rng.randf_range(b.bx0 + 2, b.bx1 - 2), rng.randf_range(b.by0 + 2, b.by1 - 2)
		)
		var fine := rng.randf_range(0.9, 1.15)
		var apart := rng.randf_range(4.2, 8.0)
		var walk: float = b.lerp_field(b.sd_walk, p.x, p.y)
		if walk < 1.0 or walk > 9.0 or not _dune(p) or room(p.x, p.y) < 0.95:
			continue
		if homes.any(func(o: Vector2) -> bool: return o.distance_to(p) < apart):
			continue
		var round_about := 0.0
		for q in range(6):
			var o := p + Vector2.from_angle(TAU * q / 6.0) * 2.5
			round_about += b.h_at(o.x, o.y) / 6.0
		if b.h_at(p.x, p.y) < round_about - 0.02:
			continue
		homes.append(p)
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(Vector2i(p * 10.0))
		_tussock(list, p, 1.65 * fine, dice)
		var turn := dice.randf() * TAU
		for m in range(dice.randi_range(1, 3)):
			turn += dice.randf_range(0.7, 2.0)
			var o := p + Vector2.from_angle(turn) * dice.randf_range(0.9, 1.7)
			if _dune(o):
				_tussock(list, o, dice.randf_range(0.8, 1.25), dice)


func _tussock(list: Array, p: Vector2, tall: float, dice: RandomNumberGenerator) -> void:
	var h := minf(tall, room(p.x, p.y))
	if h < 0.5 or off_the_way(p.x, p.y) < OFF_THE_WAY:
		return
	var turn := Basis(Vector3.UP, dice.randf_range(-0.35, 0.35))
	turn = turn.scaled(Vector3(tall * 1.25, h, tall * 1.25) / 1.24)
	list.append(Transform3D(turn, d.call("w3", p.x, p.y, b.h_at(p.x, p.y) - 0.04)))


func _dune(p: Vector2) -> bool:
	if d.call("_turfness", p.x, p.y) > 0.3 or d.call("taken", p.x, p.y) or d.rock.has(p.x, p.y):
		return false
	var wet := minf(b.lerp_field(b.sd_pool, p.x, p.y), b.lerp_field(b.sd_sea, p.x, p.y))
	return wet > 1.6 and not b.call("_near_marker", p.x, p.y, 1.5)


# --- what they are made of --------------------------------------------------------


## A ribbon through `pts` (root first), turned to the camera, dark at the foot. `tones`
## has one colour a point; `wide` is half its width at each.
func _ribbon(st: SurfaceTool, pts: Array, wide: Array, tones: Array, twist := 0.0) -> void:
	var side := ACROSS.rotated(Vector3.UP, twist)
	for i in range(pts.size() - 1):
		var quad := [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i, -1.0], [i + 1, 1.0], [i + 1, -1.0]]
		for k in range(3 if wide[i + 1] <= 0.0 else 6):
			var n: int = quad[k][0]
			var at: Vector3 = pts[n] + side * wide[n] * quad[k][1]
			var tone: Color = tones[n]
			# How freely it sways: nothing at the root.
			tone.a = clampf(pts[n].y, 0.0, 2.2) * 0.8
			st.set_normal(Vector3.UP)
			st.set_color(tone)
			st.add_vertex(at)


## A root somewhere in the clump, and how far it stands towards the camera (-1 to 1):
## stems at the back are darker, so a stand has a lit face and a deep inside.
func _root(spread: float) -> Array:
	var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spread
	return [Vector3(at.x, -0.3, at.y), Vector3(at.x, 0, at.y).dot(NEAR) / spread]


## One bold stem or strap, in three clear values: wet and nearly black at the foot, `tone`
## along its middle, `tip` at the top, so it reads as a stroke from the game camera.
func _stem(st: SurfaceTool, root: Vector3, top: Vector3, bow: Vector3, w: float, c: Array) -> void:
	var pts := []
	for t: float in [0.0, 0.3, 0.42, 0.74, 1.0]:
		# Upright at the foot, bent over towards the top.
		pts.append(root.lerp(top, t) + bow * (t * t - t))
	var dark := FOOT.lerp(c[0], 0.12)
	_ribbon(st, pts, [w * 0.9, w, w, w * 0.85, 0.0], [FOOT, dark, c[0], c[0].lerp(c[1], 0.5), c[1]])


## A plume: a narrow brown flag nodding to the lee.
func _plume(st: SurfaceTool, top: Vector3, lit: float) -> void:
	var nod := LEE * rng.randf_range(0.14, 0.24)
	var silk: Color = PLUME * lit
	_ribbon(
		st,
		[top - nod - Vector3(0, 0.34, 0), top - Vector3(0, 0.06, 0), top + nod],
		[0.02, 0.045, 0.0],
		[silk * 0.5, silk * 0.8, silk]
	)


## Common reed: a tight foot, and few bold stems fanning out of it to the lee, each its
## own length. Dim stems between the pale ones keep them apart. Seed heads are scarce.
## `bleached`: 1 for last year's straw, less for dark wet growth.
func _reed_mesh(n: int, bleached: float) -> Mesh:
	rng.seed = 670 + n
	var st: SurfaceTool = d.call("_piece")
	for k in range(30):
		var from := _root(0.32)
		var root: Vector3 = from[0]
		var fan := (k % 10) / 9.0 - 0.35
		var h: float = [1.95, 1.25, 1.6, 0.9, 1.75][k % 5] * rng.randf_range(0.9, 1.05)
		var top := root + Vector3(0, 0.3 + h, 0) + ACROSS * (fan * 0.5 + rng.randfn(0.0, 0.05)) * h
		top += NEAR * from[1] * 0.14 * h
		var bow := LEE * h * rng.randf_range(0.2, 0.45)
		var lit: float = bleached * ([1.0, 0.4, 0.85][k % 3])
		var tones := [STEM * lit, STEM.lerp(STRAW, 0.9) * lit]
		if k % 10 == 7:
			# Snapped over, its head hanging towards the water.
			var knee := root.lerp(top, 0.5)
			var head := knee + LEE * rng.randf_range(0.6, 0.9) - Vector3(0, 0.4, 0)
			_ribbon(
				st, [root, knee, head], [0.036, 0.032, 0.012], [FOOT, tones[0], STRAW * bleached]
			)
			continue
		_stem(st, root, top, bow, rng.randf_range(0.03, 0.042), tones)
		if k % 4 == 1:
			# A leaf streaming off it.
			var at := root.lerp(top, rng.randf_range(0.5, 0.7))
			var long := rng.randf_range(0.4, 0.6)
			var end := at + LEE * long * 0.7 + Vector3(0, long * 0.6, 0)
			_ribbon(st, [at, end], [0.035, 0.0], [tones[0], tones[1] * 0.8])
		if k % 10 == 0:
			_plume(st, top, bleached)
	return d.call("_grown", st, "mesh_reed_stand_%d" % n)


## Two or three single stems standing out in the water, one of them broken.
func _stray_mesh() -> Mesh:
	rng.seed = 690
	var st: SurfaceTool = d.call("_piece")
	for k in range(4):
		var root := ACROSS * (k * 0.24 - 0.4) + NEAR * rng.randfn(0.0, 0.16) - Vector3(0, 0.3, 0)
		var h: float = [1.5, 1.95, 1.05, 0.6][k]
		var top := root + Vector3(0, 0.3 + h, 0) + ACROSS * rng.randfn(0.1, 0.12) * h
		_stem(st, root, top, LEE * h * 0.3, 0.032, [STEM, STRAW * 0.9])
		if k == 1:
			_plume(st, top, 1.0)
		elif k == 3:
			_ribbon(
				st, [top, top + LEE * 0.55 - Vector3(0, 0.3, 0)], [0.03, 0.01], [STEM, STRAW * 0.8]
			)
	return d.call("_grown", st, "mesh_reed_stray")


## Bulrush: a few stiff broad straps out of one foot, and dark maces on bare stalks.
func _bulrush_mesh() -> Mesh:
	rng.seed = 680
	var st: SurfaceTool = d.call("_piece")
	for k in range(26):
		var from := _root(0.3)
		var root: Vector3 = from[0]
		var fan := (k % 9) / 8.0 - 0.4
		var h: float = [1.7, 1.1, 1.45, 0.8][k % 4] * rng.randf_range(0.9, 1.08)
		var top := root + Vector3(0, 0.3 + h, 0) + ACROSS * (fan * 0.55) * h
		top += NEAR * from[1] * 0.12 * h
		var lit: float = [1.0, 0.45, 0.8][k % 3]
		var tones := [Color(0.15, 0.155, 0.07) * lit, Color(0.5, 0.45, 0.22) * lit]
		_stem(st, root, top, LEE * h * rng.randf_range(0.12, 0.3), 0.042, tones)
	for k in range(3):
		var root: Vector3 = _root(0.15)[0]
		var h: float = [2.0, 1.6, 1.8][k]
		var top := root + LEE * h * 0.12 + ACROSS * (k * 0.2 - 0.16) * h + Vector3(0, 0.3 + h, 0)
		var low := root.lerp(top, 0.84)
		_ribbon(st, [root, low], [0.018, 0.018], [FOOT, STRAW * 0.8])
		for turn: float in [0.0, 1.57]:
			_ribbon(st, [low, top], [0.05, 0.05], [MACE, MACE * 1.5], turn)
		_ribbon(st, [top, top + Vector3(0, 0.14, 0)], [0.014, 0.0], [STRAW, PLUME])
	return d.call("_grown", st, "mesh_bulrush")


## An old marram tussock, 1.2 m: a sheaf of fine blades out of a dark heart, leaning to
## the lee and bleached there, still green where it faces the wind.
func _tussock_mesh() -> Mesh:
	rng.seed = 700
	var st: SurfaceTool = d.call("_piece")
	for k in range(100):
		var from := _root(0.45)
		var root: Vector3 = from[0]
		root.y = -0.06
		var out := Vector3(root.x, 0, root.z) / 0.45
		var h := rng.randf_range(0.55, 1.15) * (1.08 - 0.35 * out.length())
		var lean := out * h * rng.randf_range(0.15, 0.5) + LEE * h * rng.randf_range(0.25, 0.5)
		var face := smoothstep(-0.7, 0.9, out.dot(LEE) + rng.randf_range(-0.5, 0.5))
		var tone: Color = Color(0.15, 0.165, 0.08).lerp(MARRAM_PALE, face * 0.85)
		var mid := root + lean * 0.38 + Vector3(0, h * 0.56, 0)
		var tip := root + lean + Vector3(0, h, 0)
		_ribbon(
			st,
			[root, mid, tip],
			[0.026, 0.024, 0.0],
			[MARRAM_DARK, tone * 0.72, tone * 1.1],
			rng.randf_range(-0.6, 0.6)
		)
	return d.call("_grown", st, "mesh_marram_tussock")


## What is left of an older weir: a short row of stakes, rotted to points, each its own
## way off the upright.
func _stakes_mesh() -> Mesh:
	rng.seed = 710
	var st: SurfaceTool = d.call("_piece")
	for k in range(5):
		var root := Vector3((k - 2) * 0.62 + rng.randfn(0.0, 0.08), -0.9, rng.randfn(0.0, 0.1))
		var h: float = [0.95, 0.5, 1.15, 0.22, 0.7][k]
		var top := root + Vector3(rng.randfn(0.1, 0.14), 0.9 + h, rng.randfn(0.0, 0.12))
		var tone: Color = Color(0.19, 0.17, 0.14, 0) * rng.randf_range(0.8, 1.2)
		tone.a = 0.0
		SHORE.tube(st, [root, root.lerp(top, 0.85), top], [0.1, 0.085, 0.02], tone, 7)
	return d.call("_litter", st, "mesh_drowned_stakes")

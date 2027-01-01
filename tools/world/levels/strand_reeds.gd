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
## Reeds between the camera and the hero stay under this.
const KNEE := 0.66
## Towards the right of the picture, and towards the camera, in world axes.
const ACROSS := Vector3(0.7071, 0, -0.7071)
const NEAR := Vector3(0.7071, 0, 0.7071)
## The way the wind off the sea lays everything.
const LEE := Vector3(0.93, 0, -0.36)

const FOOT := Color(0.022, 0.03, 0.028)
const STEM := Color(0.12, 0.115, 0.055)
const STRAW := Color(0.56, 0.45, 0.24)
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
		"ReedStand": [], "ReedStandB": [], "Bulrush": [], "ReedLow": [], "MarramTussock": []
	}
	for stand: Array in beds.get("stands", []):
		_stand(lists, stand)
	_tussocks(lists["MarramTussock"])
	var meshes := {
		"ReedStand": _reed_mesh(1, 1.0),
		"ReedStandB": _reed_mesh(2, 0.5),
		"Bulrush": _bulrush_mesh(),
		"ReedLow": _low_mesh(),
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


## One stand: [x, y, half length, half width, heading, height, "reed" or "bulrush"].
## Tallest in its middle, ragged at its rim, with a few stragglers out in the water.
func _stand(lists: Dictionary, s: Array) -> void:
	var along := Vector2.from_angle(deg_to_rad(s[4]))
	var reach := Vector2(s[2], s[3])
	var tall: float = s[5]
	var kept := 0
	var tries := int(PI * reach.x * reach.y * 2.9) + 2
	var placed: Array[Vector2] = []
	for k in range(tries * 3):
		var out := sqrt(rng.randf()) * 1.2
		var q := Vector2.from_angle(rng.randf() * TAU) * out
		var size := rng.randf_range(0.72, 1.14)
		var yaw := rng.randf_range(-0.3, 0.3)
		var pick := rng.randf()
		var p := Vector2(s[0], s[1]) + along * q.x * reach.x + along.orthogonal() * q.y * reach.y
		if kept >= tries or placed.any(func(o: Vector2) -> bool: return o.distance_to(p) < 0.5):
			continue
		var gap := off_the_way(p.x, p.y)
		var level := _water_at(p.x, p.y)
		# Drowned rock is as good as mud; rock that stands clear is not.
		if gap < OFF_THE_WAY + 0.25 or d.rock.top_at(p.x, p.y) > level + 0.25:
			continue
		var h := tall * size * lerpf(1.0, 0.62, smoothstep(0.5, 1.1, out))
		# Bleached growth along the far side, dark growth before it: seen from the camera
		# the whole stand goes from a deep foot to a pale crown, one mass and not a rug.
		var back := (p - Vector2(s[0], s[1])).dot(Vector2(-0.7071, 0.7071)) / (0.6 * reach.length())
		h *= lerpf(0.88, 1.06, smoothstep(-1.0, 1.0, back))
		h = minf(h, room(p.x, p.y))
		var kind := "ReedStand" if pick < 0.06 + 0.9 * smoothstep(-0.5, 0.7, back) else "ReedStandB"
		if s[6] == "bulrush":
			kind = "Bulrush" if pick < 0.8 else "ReedStandB"
		if h < 1.05:
			# Too near the camera's side of the way for tall growth.
			kind = "ReedLow"
			h = minf(h, KNEE)
			if h < 0.3:
				continue
		placed.append(p)
		kept += 1
		var full: float = {"Bulrush": 2.0, "ReedLow": 0.62}.get(kind, 2.22)
		var wide := clampf(h / full, 0.8, 1.15)
		var turn := Basis(Vector3.UP, yaw).scaled(Vector3(wide, h / full, wide))
		var foot := maxf(level, b.h_at(p.x, p.y) - 0.04)
		lists[kind].append(Transform3D(turn, d.call("w3", p.x, p.y, foot)))
	if kept * 2 < tries:
		print("  reed stand at %s, %s: only %d of %d clumps fit" % [s[0], s[1], kept, tries])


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


## Short, broad, nearly black blades that close the foot, so the stand is one mass and
## not a sieve of sticks.
func _skirt(st: SurfaceTool, count: int, spread: float, tall: float, tone: Color) -> void:
	for k in range(count):
		var root: Vector3 = _root(spread)[0]
		var h := tall * rng.randf_range(0.6, 1.1)
		var tip := root + LEE * h * 0.3 + ACROSS * rng.randfn(0.0, 0.12) + Vector3(0, h + 0.3, 0)
		_ribbon(st, [root, tip], [0.085, 0.0], [FOOT, tone], rng.randf_range(-0.4, 0.4))


## Common reed, 2.2 m: bold stems bowed to the lee, pale ones among dark, long leaves
## streaming off them, thin brown plumes, and a few stems the gales have snapped over.
## `bleached`: 1 for last year's straw, less for dark wet growth.
func _reed_mesh(n: int, bleached: float) -> Mesh:
	rng.seed = 670 + n
	var st: SurfaceTool = d.call("_piece")
	_skirt(st, 16, 0.5, 0.95, STEM * 0.4)
	for k in range(32):
		var from := _root(0.5)
		var root: Vector3 = from[0]
		var lit: float = (0.8 + 0.3 * from[1]) * bleached
		# A few stand proud of the rest, so the crown ends in spikes and not in a hedge.
		var proud := k % 8 == 3
		var h := rng.randf_range(1.9, 2.05) if proud else rng.randf_range(0.95, 1.72)
		var bow := LEE * h * rng.randf_range(0.14, 0.3) + ACROSS * rng.randfn(0.0, 0.1)
		# Half the stems are bleached: these are the strokes that show from above.
		var pale := rng.randf_range(0.65, 1.0) if k % 4 < 2 else rng.randf_range(0.0, 0.25)
		var tone: Color = STEM.lerp(STRAW, pale) * lit
		var mid := root + bow * 0.3 + Vector3(0, 0.3 + h * 0.58, 0)
		var top := root + bow + Vector3(0, 0.3 + h, 0)
		if k % 8 == 7:
			# Snapped at the knee, its head hanging towards the water.
			var head := mid + LEE * rng.randf_range(0.6, 0.95) + ACROSS * rng.randfn(0.0, 0.25)
			head.y -= rng.randf_range(0.2, 0.6)
			_ribbon(st, [root, mid, head], [0.03, 0.028, 0.014], [FOOT, tone, STRAW * 0.8])
			continue
		_ribbon(st, [root, mid, top], [0.028, 0.028, 0.0], [FOOT, tone * 0.6, tone * 1.2])
		if k % 2 == 0:
			var at := mid.lerp(top, rng.randf_range(-0.3, 0.5))
			var way := (LEE + ACROSS * rng.randfn(0.0, 0.35)).normalized()
			var long := rng.randf_range(0.45, 0.75)
			var knee := at + way * long * 0.45 + Vector3(0, long * 0.5, 0)
			var end := at + way * long + Vector3(0, long * 0.45, 0)
			_ribbon(st, [at, knee, end], [0.018, 0.034, 0.0], [tone * 0.6, tone, tone * 1.2])
		if proud or k % 4 == 0:
			var nod := LEE * rng.randf_range(0.2, 0.3)
			var silk: Color = PLUME * rng.randf_range(0.8, 1.15) * lit
			_ribbon(
				st,
				[
					top - bow * 0.12 - Vector3(0, 0.14, 0),
					top + nod * 0.5 + Vector3(0, 0.12, 0),
					top + nod + Vector3(0, 0.16, 0)
				],
				[0.014, 0.034, 0.0],
				[silk * 0.7, silk, silk * 1.1]
			)
	return d.call("_grown", st, "mesh_reed_stand_%d" % n)


## Bulrush, 2 m: stiff broad straps in a fan, and dark maces on bare stalks.
func _bulrush_mesh() -> Mesh:
	rng.seed = 680
	var st: SurfaceTool = d.call("_piece")
	_skirt(st, 14, 0.45, 0.8, STEM * 0.5)
	for k in range(40):
		var from := _root(0.42)
		var root: Vector3 = from[0]
		var h := rng.randf_range(0.95, 1.75)
		var fan := ACROSS * rng.randfn(0.0, 0.16) + LEE * rng.randf_range(0.08, 0.26)
		var tone: Color = Color(0.1, 0.125, 0.06).lerp(STRAW, pow(rng.randf(), 2.0) * 0.8)
		tone *= 0.8 + 0.3 * from[1]
		var mid := root + fan * h * 0.35 + Vector3(0, 0.3 + h * 0.6, 0)
		var top := root + fan * h + Vector3(0, 0.3 + h, 0)
		if k % 9 == 8:
			top = mid + (LEE + ACROSS * rng.randfn(0.0, 0.3)) * h * 0.45 - Vector3(0, 0.25, 0)
		_ribbon(st, [root, mid, top], [0.03, 0.034, 0.0], [FOOT, tone * 0.8, tone * 1.25])
	for k in range(9):
		var root: Vector3 = _root(0.4)[0]
		var h := rng.randf_range(1.35, 1.85)
		var top := root + LEE * h * 0.13 + ACROSS * rng.randfn(0.0, 0.1) + Vector3(0, 0.3 + h, 0)
		var low := root.lerp(top, 0.83)
		_ribbon(st, [root, low], [0.014, 0.014], [FOOT, STRAW * 0.8])
		for turn: float in [0.0, 1.57]:
			_ribbon(st, [low, top], [0.042, 0.042], [MACE, MACE * 1.5], turn)
		_ribbon(st, [top, top + LEE * 0.03 + Vector3(0, 0.14, 0)], [0.012, 0.0], [STRAW, PLUME])
	return d.call("_grown", st, "mesh_bulrush")


## Young and broken growth for the camera's side of the way: under the knee.
func _low_mesh() -> Mesh:
	rng.seed = 690
	var st: SurfaceTool = d.call("_piece")
	_skirt(st, 10, 0.45, 0.3, STEM * 0.6)
	for k in range(26):
		var from := _root(0.5)
		var root: Vector3 = from[0]
		var h := rng.randf_range(0.25, 0.55)
		var tone: Color = STEM.lerp(STRAW, rng.randf()) * (0.9 + 0.2 * from[1])
		var top := root + LEE * h * 0.5 + ACROSS * rng.randfn(0.0, 0.12) + Vector3(0, 0.3 + h, 0)
		_ribbon(st, [root, top], [0.028, 0.0], [FOOT, tone * 1.2])
	return d.call("_grown", st, "mesh_reed_low")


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

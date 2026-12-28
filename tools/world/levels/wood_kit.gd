extends "res://tools/world/levels/wood_shapes.gd"
## Oakwood meshes for dress_oakwood.gd (World & Levels tool, not shipped):
## crooked mossy oaks grown branch by branch, holly, saplings, briars, bracken,
## ferns, grasses, windfall logs, stones and drowned snags. Leaves are cards from
## the code-drawn atlas (oakwood_textures.py); wood and stone share one shader. Shapes
## and materials come from wood_shapes.gd.
##
## Reference: concept pack 2026-12-20-act3-doirewood-arrival, views 02 (green
## trunks, thin russet crowns, bracken, black briars) and 03 (bleached snags).
## Original work.

## Atlas cells (column, row).
const OAK := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
const OAK_THIN := Vector2i(3, 0)
const HOLLY := [Vector2i(0, 1), Vector2i(1, 1)]
const IVY := Vector2i(2, 1)
const TWIGS := Vector2i(3, 1)
const BRACKEN := [Vector2i(0, 2), Vector2i(1, 2)]
const FERN := Vector2i(2, 2)
const BRAMBLE := Vector2i(3, 2)
const GRASS := [Vector2i(0, 3), Vector2i(1, 3)]
const RUSH := Vector2i(2, 3)
const COTTON := Vector2i(3, 3)

## Dead leaf browns and tired greens, kept dull on purpose: orange belongs to fire
## and embers alone (palette rule).
const RUSSET := [
	Color(0.33, 0.215, 0.16),
	Color(0.27, 0.17, 0.135),
	Color(0.37, 0.28, 0.2),
	Color(0.26, 0.2, 0.17)
]
const OLIVE := [
	Color(0.23, 0.245, 0.13),
	Color(0.17, 0.205, 0.125),
	Color(0.3, 0.28, 0.16),
	Color(0.32, 0.24, 0.16)
]

# --- trees ------------------------------------------------------------------

## Leaves of the black briar, from and to; a dresser may change them.
var bramble_from := Color(0.17, 0.1, 0.13)
var bramble_to := Color(0.33, 0.12, 0.1)
## Her flowers, heart and petals.
var bloom_heart := Color(1.0, 0.85, 1.0)
var bloom_petal := Color(0.5, 0.3, 0.85)


func oak(name: String, seed_i: int, tall: float, o: Dictionary) -> Mesh:
	## A crooked Atlantic sessile oak: a short leaning bole furred with moss, low
	## wandering limbs, fine twigs, a thin autumn crown.
	## o: tints, leaves (0..1), moss, ivy, and no_twigs for the copy that casts the
	## shade: its twigs are thinner than a pixel of the shadow map.
	rng.seed = seed_i
	var wood := begin()
	var leaves := begin()
	var girth := 0.05 * tall
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * tall * 0.07
	var pts := [Vector3(0, -0.5, 0)]
	var radii := [girth * 1.55]
	var n := 7
	var bole := tall * rng.randf_range(0.3, 0.38)
	for i in range(n):
		var t := (i + 0.35) / (n - 1.0)
		var wob := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * tall * 0.022
		pts.append(Vector3(0, bole * t, 0) + lean * t * t + wob * minf(1.0, i))
		radii.append(girth * (0.72 + 0.6 * exp(-t * 5.0)))
	var moss: float = o.get("moss", 0.8)
	tube(wood, pts, radii, {"moss": moss, "moss_end": moss * 0.8, "sides": 9})
	# Roots gripping the bank.
	for k in range(5):
		var a := TAU * k / 5.0 + rng.randf_range(-0.4, 0.4)
		var d := Vector3(cos(a), 0, sin(a))
		var reach := girth * rng.randf_range(3.0, 5.0)
		tube(
			wood,
			[
				d * girth * 0.5 + Vector3.UP * girth * 1.5,
				d * reach * 0.45,
				d * reach + Vector3.DOWN * 0.45
			],
			[girth * 0.5, girth * 0.36, girth * 0.12],
			{"moss": moss, "sides": 5}
		)
	var heart := Vector3(lean.x, tall * 0.5, lean.z)
	var crown := {"heart": heart, "tall": tall, "wood": wood, "cards": leaves}
	crown.merge(o)
	var limbs := rng.randi_range(4, 5)
	for li in range(limbs):
		var a := TAU * li / limbs + rng.randf_range(-0.45, 0.45)
		var at := rng.randi_range(n - 3, n)
		var up := rng.randf_range(0.45, 1.1)
		_limb(
			crown,
			pts[at],
			Vector3(cos(a), up, sin(a)).normalized(),
			tall * rng.randf_range(0.36, 0.52),
			float(radii[at]) * 0.62,
			2
		)
	_limb(
		crown,
		pts[n],
		Vector3(lean.x * 0.2, 1, lean.z * 0.2).normalized(),
		tall * 0.42,
		girth * 0.5,
		2
	)
	if o.get("ivy", 0.0) > 0.0:
		for k in range(int(46 * float(o["ivy"]))):
			var t := rng.randf_range(0.05, 1.0)
			var i := clampi(int(t * n), 0, n - 1)
			var p: Vector3 = (pts[i] as Vector3).lerp(pts[i + 1], rng.randf())
			var a := rng.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			card(
				leaves,
				p + out * float(radii[i]) * 1.05,
				(Vector3.UP * 0.5 + out * 0.6).normalized(),
				out.cross(Vector3.UP),
				{"cell": IVY, "w": 0.6, "h": 0.55, "tint": Color(0.16, 0.24, 0.13), "normal": out}
			)
	return save([[wood, bark()], [leaves, leaf_mat("oak_leaf_cards", 0.006, true)]], name)


func _limb(
	o: Dictionary, from: Vector3, dir: Vector3, length: float, r: float, depth: int, above := 0.0
) -> void:
	## One crooked limb: it wanders, lifts at the end, and throws smaller ones.
	var segs := 5 if depth == 2 else (4 if depth == 1 else 3)
	var pts := [from]
	var radii := [r]
	var d := dir
	var p := from
	for i in range(segs):
		d += (
			Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 0.9), rng.randf_range(-1, 1))
			* 0.38
		)
		d.y = maxf(d.y, -0.15)
		d = d.normalized()
		p += d * length / segs
		pts.append(p)
		radii.append(r * lerpf(1.0, 0.32, (i + 1.0) / segs))
	var rand := rng.randf()
	var top := above
	for q in pts:
		top = maxf(top, (q as Vector3).y)
	var moss: float = o.get("moss", 0.8) * [0.15, 0.45, 0.8][depth]
	if depth > 0 or not o.get("no_twigs", false):
		tube(
			o["wood"],
			pts,
			radii,
			{
				"moss": moss,
				"moss_end": moss * 0.5,
				"sides": [3, 4, 6][depth],
				"twig": 1.0 if depth < 2 else 0.0,
				"rand": rand,
				"top": top,
				"shade": 0.9
			}
		)
	if depth > 0:
		var kids := 4 if depth == 2 else 3
		for k in range(kids):
			var at := clampi(1 + k * segs / kids, 1, segs)
			var side := Vector3(
				rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.8), rng.randf_range(-1, 1)
			)
			_limb(
				o,
				pts[at],
				(d * 0.6 + side).normalized(),
				length * rng.randf_range(0.42, 0.62),
				float(radii[at]) * 0.62,
				depth - 1,
				top
			)
		return
	# Leaves stand along the twig; bare trees keep a few last ones.
	var tints: Array = o["tints"]
	var count := 0
	for k in range(3):
		if rng.randf() < float(o.get("leaves", 0.7)):
			count += 1
	for k in range(count):
		var q: Vector3 = pts[segs].lerp(pts[1], rng.randf() * 0.9)
		var up := (
			(d + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1), rng.randf_range(-1, 1)))
			. normalized()
		)
		var side := up.cross(
			Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		)
		var size := rng.randf_range(0.75, 1.15)
		var deep := clampf(q.distance_to(o["heart"]) / (float(o["tall"]) * 0.45), 0.45, 1.0)
		card(
			o["cards"],
			q - up * size * 0.15,
			up,
			side,
			{
				"cell": OAK[rng.randi_range(0, 2)] if rng.randf() < 0.75 else OAK_THIN,
				"w": size,
				"h": size,
				"tint": (tints[rng.randi_range(0, tints.size() - 1)] as Color) * deep,
				"heart": o["heart"],
				"rand": rand,
				"top": top
			}
		)


func snag(name: String, seed_i: int, tall: float) -> Mesh:
	## A drowned tree: bleached, barkless, leaning, its limbs like antlers.
	rng.seed = seed_i
	var wood := begin()
	var none := begin()
	var o := {"heart": Vector3.ZERO, "tall": tall, "wood": wood, "cards": none}
	o.merge({"tints": RUSSET, "leaves": 0.0, "moss": 0.0})
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * tall * 0.22
	var pts := []
	var radii := []
	for i in range(8):
		var t := i / 7.0
		var wob := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.16
		pts.append(Vector3(0, t * tall * 0.75 - 0.6, 0) + lean * t * t + wob * minf(1.0, i))
		radii.append(lerpf(0.3, 0.09, pow(t, 0.7)) * tall / 7.0)
	tube(wood, pts, radii, {"moss": 0.55, "moss_end": -0.6, "sides": 7})
	for k in range(rng.randi_range(3, 5)):
		var at := rng.randi_range(3, 7)
		var a := rng.randf() * TAU
		_limb(
			o,
			pts[at],
			Vector3(cos(a), 0.7, sin(a)).normalized(),
			tall * rng.randf_range(0.25, 0.42),
			float(radii[at]) * 0.6,
			1
		)
	var m := solid_mat(
		"snag_wood",
		{
			"cut": true,
			"dark_color": Color(0.2, 0.18, 0.17),
			"light_color": Color(0.6, 0.56, 0.52),
			"grain": Vector2(20.0, 1.2),
			"roughness": 0.8
		}
	)
	return save([[wood, m]], name)


func holly(name: String, seed_i: int, tall: float) -> Mesh:
	## Dark, glossy, dense: the wood's evergreen under-storey.
	rng.seed = seed_i
	var wood := begin()
	var leaves := begin()
	tube(
		wood,
		[Vector3(0, -0.3, 0), Vector3(0.1, tall * 0.4, 0), Vector3(0, tall * 0.8, 0.1)],
		[0.09, 0.06, 0.02],
		{"moss": 0.3, "sides": 5}
	)
	var heart := Vector3(0, tall * 0.4, 0)
	for k in range(int(34 * tall)):
		var t := pow(rng.randf(), 0.8)
		var a := rng.randf() * TAU
		var r := tall * 0.36 * (1.0 - t * 0.85) * rng.randf_range(0.6, 1.0)
		var out := Vector3(cos(a), 0, sin(a))
		var p := out * r + Vector3.UP * (0.15 + t * tall * 0.9)
		var tint := Color(0.1, 0.15, 0.12).lerp(Color(0.19, 0.235, 0.15), rng.randf())
		var inner := lerpf(0.55, 1.0, r / (tall * 0.36))
		card(
			leaves,
			p,
			(out + Vector3.UP * rng.randf_range(-0.2, 0.9)).normalized(),
			out.cross(Vector3.UP) + Vector3.UP * rng.randf_range(-0.5, 0.5),
			{
				"cell": HOLLY[k % 2],
				"w": rng.randf_range(0.5, 0.75),
				"h": rng.randf_range(0.5, 0.75),
				"tint": tint * inner,
				"heart": heart
			}
		)
	return save([[wood, bark()], [leaves, leaf_mat("holly_cards", 0.006, true, 0.45, 0.45)]], name)


func sapling(name: String, seed_i: int, tall: float, tints: Array) -> Mesh:
	## Hazel and young oak: several thin whippy stems from one root.
	rng.seed = seed_i
	var wood := begin()
	var leaves := begin()
	var heart := Vector3(0, tall * 0.35, 0)
	for k in range(rng.randi_range(4, 6)):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var h := tall * rng.randf_range(0.65, 1.0)
		var pts := []
		var rand := rng.randf()
		for i in range(6):
			var t := i / 5.0
			var wob := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.1 * t
			pts.append(out * (0.08 + h * 0.42 * t * t) + Vector3.UP * (h * t - 0.15) + wob)
		tube(
			wood,
			pts,
			[0.045, 0.038, 0.03, 0.022, 0.015, 0.006],
			{"moss": 0.5, "moss_end": 0.0, "sides": 4, "twig": 1.0, "rand": rand}
		)
		for j in range(6):
			var t := rng.randf_range(0.35, 1.0)
			var i := mini(int(t * 5.0), 4)
			var p: Vector3 = (pts[i] as Vector3).lerp(pts[i + 1], t * 5.0 - i)
			var up := (
				(out * rng.randf_range(-0.6, 1.2) + Vector3.UP * rng.randf_range(0.1, 1.0))
				. normalized()
			)
			var side := up.cross(Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1)))
			var size := rng.randf_range(0.5, 0.8)
			card(
				leaves,
				p,
				up,
				side,
				{
					"cell": OAK_THIN if j % 2 else OAK[1],
					"w": size,
					"h": size,
					"tint": tints[rng.randi_range(0, tints.size() - 1)],
					"heart": heart,
					"rand": rand
				}
			)
	return save([[wood, bark()], [leaves, leaf_mat("oak_leaf_cards", 0.006, true)]], name)


# --- undergrowth ------------------------------------------------------------


func fronds(name: String, seed_i: int, o: Dictionary) -> Mesh:
	## Bracken or fern: a crown of arching fronds. o: cells, tints, count, length,
	## rise (how upright), flat (share of fronds that have collapsed).
	rng.seed = seed_i
	var leaves := begin()
	var count: int = o["count"]
	for k in range(count):
		var a := TAU * k / count + rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(a), 0, sin(a))
		var length: float = o["length"] * rng.randf_range(0.7, 1.15)
		var rise: float = o["rise"] * rng.randf_range(0.6, 1.2)
		if rng.randf() < float(o.get("flat", 0.0)):
			rise *= 0.25
		var up := (out + Vector3.UP * rise).normalized()
		var cells: Array = o["cells"]
		var tints: Array = o["tints"]
		card(
			leaves,
			out * 0.04 + Vector3.DOWN * 0.04,
			up,
			out.cross(Vector3.UP) + Vector3.UP * rng.randf_range(-0.25, 0.25),
			{
				"cell": cells[k % cells.size()],
				"w": length * 0.62,
				"h": length,
				"tint": tints[rng.randi_range(0, tints.size() - 1)],
				"normal": (Vector3.UP + out * 0.45).normalized(),
				"droop": length * 0.45 * rise,
				"segs": 3,
				"root": 0.35
			}
		)
	return save([[leaves, leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]], name)


func grass(name: String, seed_i: int, o: Dictionary) -> Mesh:
	## A tussock of crossed blade cards. o: cells, tints, count, size, spread.
	rng.seed = seed_i
	var leaves := begin()
	var count: int = o["count"]
	for k in range(count):
		var a := PI * k / count + rng.randf_range(-0.3, 0.3)
		var side := Vector3(cos(a), 0, sin(a))
		var off := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * float(o["spread"])
		var size: float = o["size"] * rng.randf_range(0.75, 1.2)
		var lean := side.cross(Vector3.UP) * rng.randf_range(-0.35, 0.35)
		var cells: Array = o["cells"]
		var tints: Array = o["tints"]
		card(
			leaves,
			off + Vector3.DOWN * 0.05,
			(Vector3.UP + lean).normalized(),
			side,
			{
				"cell": cells[k % cells.size()],
				"w": size * float(o.get("wide", 1.1)),
				"h": size,
				"tint": tints[rng.randi_range(0, tints.size() - 1)],
				"normal": Vector3.UP,
				"root": 0.3
			}
		)
	return save([[leaves, leaf_mat("grass_cards", 0.05, false, 0.9, 0.12)]], name)


func raft(name: String, seed_i: int) -> Mesh:
	## Leaves lying flat on black water.
	rng.seed = seed_i
	var leaves := begin()
	for k in range(5):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		card(
			leaves,
			out * rng.randf() * 0.5 + Vector3.UP * 0.002 * k,
			out,
			out.cross(Vector3.UP),
			{
				"cell": OAK_THIN if k % 2 else OAK[1],
				"w": rng.randf_range(0.5, 0.8),
				"h": rng.randf_range(0.5, 0.8),
				"tint": (RUSSET + OLIVE)[rng.randi_range(0, 7)] * Color(0.65, 0.65, 0.7),
				"normal": Vector3.UP
			}
		)
	return save([[leaves, leaf_mat("raft_cards", 0.0, false, 0.5, 0.4)]], name)


func low_shrub(name: String, seed_i: int, cell: Vector2i, tints: Array, size: float) -> Mesh:
	## Bilberry, ivy and bramble leaf creeping over the bank.
	rng.seed = seed_i
	var leaves := begin()
	for k in range(11):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var r := sqrt(rng.randf()) * size
		card(
			leaves,
			out * r + Vector3.UP * rng.randf_range(-0.05, 0.12),
			(out * rng.randf_range(0.3, 1.2) + Vector3.UP * rng.randf_range(0.4, 1.0)).normalized(),
			out.cross(Vector3.UP),
			{
				"cell": cell,
				"w": rng.randf_range(0.45, 0.7),
				"h": rng.randf_range(0.4, 0.65),
				"tint": tints[rng.randi_range(0, tints.size() - 1)],
				"normal": (Vector3.UP + out * 0.4).normalized(),
				"root": 0.5
			}
		)
	return save([[leaves, leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]], name)


func briar(name: String, seed_i: int, canes: int, reach: float, blooms: bool) -> Mesh:
	## The Thorn Abbess's black briar: arching canes that root where they fall,
	## barbed, near leafless, with a violet bloom here and there.
	rng.seed = seed_i
	var wood := begin()
	var leaves := begin()
	var glow := begin()
	for k in range(canes):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var start := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * reach * 0.35
		cane(wood, leaves, glow if blooms else null, start, out, reach * rng.randf_range(0.6, 1.1))
	var parts := [[wood, thorn_mat()], [leaves, leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]]
	if blooms:
		parts.append([glow, bloom_mat()])
	return save(parts, name)


func cane(
	wood: SurfaceTool,
	leaves: SurfaceTool,
	glow: SurfaceTool,
	start: Vector3,
	out: Vector3,
	reach: float,
	thick := 0.035
) -> void:
	var pts := []
	var radii := []
	var h := reach * rng.randf_range(0.35, 0.7)
	var bend := out.cross(Vector3.UP) * rng.randf_range(-0.5, 0.5) * reach
	for i in range(8):
		var t := i / 7.0
		pts.append(
			(
				start
				+ out * reach * t
				+ bend * t * t
				+ (
					Vector3.UP
					* (4.0 * h * t * (1.0 - t) - 0.08 + rng.randf_range(-0.04, 0.04) * reach)
				)
			)
		)
		radii.append(thick * lerpf(1.0, 0.3, t))
	# A cane is two to four pixels wide on screen: three sides are plenty.
	tube(wood, pts, radii, {"moss": -0.4, "sides": 3 if thick < 0.05 else 5})
	for i in range(1, 7):
		for j in range(2):
			barb(wood, (pts[i] as Vector3).lerp(pts[i + 1], rng.randf()), thick)
		if rng.randf() < 0.45:
			var n := Vector3(rng.randf_range(-1, 1), 0.6, rng.randf_range(-1, 1)).normalized()
			card(
				leaves,
				pts[i],
				n,
				n.cross(Vector3(0.3, 0.2, 1)),
				{
					"cell": BRAMBLE,
					"w": 0.34,
					"h": 0.34,
					"tint": bramble_from.lerp(bramble_to, rng.randf()),
					"normal": Vector3.UP
				}
			)
		if glow != null and rng.randf() < 0.16:
			flower(glow, pts[i] as Vector3 + Vector3.UP * thick, rng.randf_range(0.05, 0.085))


func barb(st: SurfaceTool, at: Vector3, thick: float) -> void:
	## One hooked thorn: a single two-sided triangle, seen as a tick a few pixels long.
	var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1))
	out = out.normalized()
	var wide := out.cross(Vector3(0.31, 0.2, 0.93)).normalized() * thick * 0.6
	for p: Vector3 in [at - wide, at + wide, at + out * thick * 3.8]:
		st.set_color(Color(-0.4, 1.0, 0.0, 0.5))
		st.set_uv(Vector2(p.x + p.z, p.y))
		st.set_uv2(Vector2.ZERO)
		st.set_normal(out)
		st.add_vertex(p)


func thicket(name: String, seed_i: int, o: Dictionary) -> Array:
	## A heap of the Abbess's briar as the fixed camera sees it, in two meshes: the heap,
	## and a bare one that only casts its shade. Tall mother canes heave over a tangle
	## of thin ones. o: canes, mothers, reach, and what it carries: barbs, leaves (0..1),
	## blooms (how many), bloom_size. casts: false leaves out the second mesh.
	rng.seed = seed_i
	var wood := begin()
	var leaves := begin()
	var glow := begin()
	var shade := begin()
	var reach: float = o["reach"]
	var mothers: int = o["mothers"]
	var crowns := []
	for k in range(int(o["canes"])):
		var mother := k < mothers
		var a := TAU * k / mothers + rng.randf_range(-0.5, 0.5) if mother else rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var start := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * reach * 0.35
		var far := reach * (rng.randf_range(0.95, 1.25) if mother else rng.randf_range(0.5, 1.0))
		var rise := far * (rng.randf_range(0.6, 0.85) if mother else rng.randf_range(0.3, 0.6))
		var thick := rng.randf_range(0.05, 0.075) if mother else rng.randf_range(0.022, 0.034)
		var bend := out.cross(Vector3.UP) * rng.randf_range(-0.5, 0.5) * far
		var pts := []
		var radii := []
		var n := 9 if mother else 6
		for i in range(n):
			var t := i / (n - 1.0)
			var knock := rng.randf_range(-0.022, 0.022) * far
			var up := 4.0 * rise * t * (1.0 - t) - 0.08 + knock
			pts.append(start + out * far * t + bend * t * t + Vector3.UP * up)
			radii.append(thick * lerpf(1.0, 0.35, t))
		tube(wood, pts, radii, {"moss": -0.4, "sides": 4 if mother else 3})
		tube(shade, pts, radii, {"sides": 2})
		for i in range(1, n - 1):
			if bool(o.get("barbs", true)):
				barb(wood, (pts[i] as Vector3).lerp(pts[i + 1], rng.randf()), thick)
			if rng.randf() < float(o.get("leaves", 0.35)):
				var up := Vector3(rng.randf_range(-1, 1), 0.6, rng.randf_range(-1, 1)).normalized()
				var tint := bramble_from.lerp(bramble_to, rng.randf())
				var card_o := {"cell": BRAMBLE, "w": 0.4, "h": 0.4, "tint": tint}
				card_o["normal"] = Vector3.UP
				card(leaves, pts[i], up, up.cross(Vector3(0.3, 0.2, 1)), card_o)
		crowns.append((pts[n / 2] as Vector3) + Vector3.UP * thick)
	for k in range(int(o.get("blooms", 0))):
		# Two or three open together near the top of a cane, one of them large.
		var at: Vector3 = crowns[k * 2 % crowns.size()]
		var size: float = o.get("bloom_size", 1.0)
		flower(glow, at, rng.randf_range(0.13, 0.19) * size)
		for j in range(rng.randi_range(1, 2)):
			var off := Vector3(
				rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.1), rng.randf_range(-1, 1)
			)
			flower(glow, at + off * 0.28, rng.randf_range(0.07, 0.11) * size)
	var parts := [[wood, thorn_mat()], [leaves, leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]]
	if int(o.get("blooms", 0)) > 0:
		parts.append([glow, bloom_mat()])
	if not bool(o.get("casts", true)):
		return [save(parts, name), null]
	return [save(parts, name), save([[shade, thorn_mat()]], name + "_shade")]


func flower(st: SurfaceTool, c: Vector3, r: float) -> void:
	## Five cupped petals round a bright heart.
	var turn := rng.randf() * TAU
	for k in range(5):
		var a := turn + TAU * k / 5.0
		var out := Vector3(cos(a), 0.45, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * r * 0.55
		var tri := [
			c, c + out * r - side, c + out * r * 1.35, c, c + out * r * 1.35, c + out * r + side
		]
		for i in range(6):
			st.set_color(bloom_heart if i % 3 == 0 else bloom_petal)
			st.set_normal(Vector3.UP)
			st.add_vertex(tri[i])


func fallen_log(name: String, seed_i: int, length: float, r: float) -> Mesh:
	## Windfall: a rotting limb or bole, mossed on top, ferns in its lee.
	rng.seed = seed_i
	var wood := begin()
	var leaves := begin()
	var pts := []
	var radii := []
	for i in range(6):
		var t := i / 5.0
		pts.append(
			Vector3(
				(t - 0.5) * length,
				r * 0.55 + rng.randf_range(-0.05, 0.05),
				rng.randf_range(-1, 1) * r * 0.5
			)
		)
		radii.append(r * lerpf(1.0, 0.6, t) * rng.randf_range(0.92, 1.08))
	tube(wood, pts, radii, {"moss": 0.5, "sides": 9, "cap": true})
	for k in range(4):
		var i := rng.randi_range(1, 4)
		var a := rng.randf_range(0.2, PI - 0.2)
		var d := Vector3(rng.randf_range(0.1, 0.8), sin(a), cos(a)).normalized()
		var p: Vector3 = pts[i]
		var l := r * rng.randf_range(2.0, 4.5)
		tube(
			wood,
			[p, p + d * l * 0.6, p + d * l + Vector3(l * 0.25, 0.1, 0)],
			[r * 0.34, r * 0.22, r * 0.07],
			{"moss": 0.4, "sides": 5}
		)
	for k in range(9):
		var p: Vector3 = pts[rng.randi_range(0, 5)] as Vector3
		var side := 1.0 if k % 2 else -1.0
		var out := Vector3(rng.randf_range(-0.6, 0.6), 0, side).normalized()
		card(
			leaves,
			p * Vector3(1, 0, 1) + out * r * 0.8,
			(out + Vector3.UP * 0.9).normalized(),
			out.cross(Vector3.UP),
			{
				"cell": FERN,
				"w": 0.4,
				"h": 0.65,
				"tint": Color(0.2, 0.26, 0.13),
				"normal": Vector3.UP,
				"droop": 0.25,
				"segs": 3,
				"root": 0.35
			}
		)
	return save(
		[[wood, log_mat()], [leaves, leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]], name
	)


func boulder(name: String, seed_i: int, r: Vector3) -> Mesh:
	var st := begin()
	rock(st, Vector3(0, r.y * 0.35, 0), r, 0.36, seed_i, 1.0, 14, true)
	rock(st, Vector3(r.x * 0.9, r.y * 0.1, r.z * 0.4), r * 0.45, 0.3, seed_i + 1, 1.0, 14, true)
	return save([[st, boulder_mat()]], name)

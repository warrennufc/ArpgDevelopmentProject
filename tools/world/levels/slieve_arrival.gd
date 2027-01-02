extends RefCounted
## The march stones at the foot of the drove road and the gallowglass's grave on the
## booley green (World & Levels tool, not shipped), used by dress_slieve.gd. It also
## lets the drove road run on out of the picture behind the hero.
##
## References: the Slieve Morne packs in docs/art/inspiration (the road to the Gap, the
## grave cairn), the gallowglass kit pack, and the real West Highland and Irish grave
## slabs: a man cut in low relief in a sunk panel, long quilted coat, pointed bascinet,
## his axe beside him, and a galley on his neighbour's stone. Original work.
##
## Both landmarks are laid out as the fixed camera sees them: local x runs to the right of
## the picture, y up, z toward the camera.

const SPLIT := preload("res://tools/world/levels/split_stone.gd")
const CLOTH := preload("res://assets/shaders/world/folk_cloth.gdshader")

const SLAB := Color(0.49, 0.505, 0.54)
const SLAB_DARK := Color(0.2, 0.205, 0.225)
const CUT := Color(0.56, 0.575, 0.6)  ## the raised figure, rubbed pale by hands
const SUNK := Color(0.13, 0.135, 0.155)  ## the panel cut away round it, dark with lichen
const MADDER := Color(0.47, 0.085, 0.06)
const MADDER_OLD := Color(0.36, 0.12, 0.09)
const COURT := Color(0.022, 0.022, 0.03)
const IRON := Color(0.06, 0.06, 0.068)
const STEEL := Color(0.5, 0.53, 0.58)
const EDGE := Color(0.8, 0.84, 0.9)
const HAFT := Color(0.36, 0.25, 0.15)
const POLE := Color(0.13, 0.1, 0.085)
const SOIL := Color(0.17, 0.125, 0.085)
const LIME := Color(0.56, 0.55, 0.52)
const FEATHER := Color(0.018, 0.019, 0.026)
## How far the road runs on past its first point, in metres, and how near its middle the
## banks' grass may not grow.
const RUN_ON := 24.0

var b: Object  ## the zone builder (build_zone.gd)
var d: RefCounted  ## the dresser (dress_slieve.gd): its colours, materials and `sk`
var rng := RandomNumberGenerator.new()
var _carving := false  ## True while a mesh takes the normals we give it, not worked out ones


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	d = dresser
	if b.z["landmarks"].any(func(lm: Dictionary) -> bool: return lm["kind"] == "march_stones"):
		_run_the_road_on()


func build(holder: Node, lm: Dictionary) -> bool:
	## True when this landmark is one of ours and now stands.
	rng.seed = hash(String(lm["id"]))
	d.sk.rng.seed = hash(String(lm["id"]))
	match String(lm["kind"]):
		"march_stones":
			_march_stones(holder, lm)
		"grave_cairn":
			_grave(holder, lm)
		_:
			return false
	return true


# --- the road behind him --------------------------------------------------------


func _run_the_road_on() -> void:
	## The road is as long as the walk, so it ended in a round loop on the first screen.
	## Here it only looks as if it runs on through the bank, out of the picture: the walk, its edge
	## walls and the navmesh are made already, and stay as they are.
	var road: Array = b.z["paths"][0]["points"]
	var from := Vector2(road[0][0], road[0][1])
	var way := (from - Vector2(road[1][0], road[1][1])).normalized()
	var to := from + way * RUN_ON
	var half := float(road[0][3]) * 0.5
	var box := Rect2(from, Vector2.ZERO).expand(to).grow(half + 5.0)
	for y in range(maxi(int(box.position.y), b.by0), mini(int(box.end.y), b.by1) + 1):
		for x in range(maxi(int(box.position.x), b.bx0), mini(int(box.end.x), b.bx1) + 1):
			var i: int = b.idx(x, y)
			var off: Vector2 = b.seg_closest(Vector2(x, y), from, to)
			var s: float = b.sd_walk[i]
			# The bank is dug away for it, and slopes back up beside it.
			var dug := smoothstep(0.0, 1.0, s) * (1.0 - smoothstep(half, half + 4.0, off.x))
			b.height[i] = lerpf(b.height[i], minf(b.height[i], b.floor_h[i]), dug)
			if off.x >= half:
				continue
			b.road[i] = maxf(b.road[i], 1.0 - off.x / half)
			b.sd_walk[i] = minf(b.sd_walk[i], 0.35)  # no bank grass on it
	_paint_again(box)


func _paint_again(box: Rect2) -> void:
	## Takes up the new heights and the dresser's colours for them inside `box` (plan).
	for chunk: MeshInstance3D in b.zroot.get_node("Terrain").get_children():
		var at := chunk.mesh.get_aabb()
		if not Rect2(at.position.x, -at.end.z, at.size.x, at.size.z).intersects(box):
			continue
		var made := chunk.mesh.surface_get_arrays(0)
		var pts: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = made[Mesh.ARRAY_COLOR]
		var up: PackedVector3Array = made[Mesh.ARRAY_NORMAL]
		var worn: PackedVector2Array = made[Mesh.ARRAY_TEX_UV2]
		for k in range(pts.size()):
			var p := Vector2i(roundi(pts[k].x), roundi(-pts[k].z))
			if box.has_point(Vector2(p)):
				pts[k].y = b.h_at(p.x, p.y)
				var east: float = b.h_at(p.x + 1, p.y) - b.h_at(p.x - 1, p.y)
				var north: float = b.h_at(p.x, p.y + 1) - b.h_at(p.x, p.y - 1)
				up[k] = Vector3(-east, 2.0, north).normalized()
				cols[k] = d.terrain_color(b, p.x, p.y)
				worn[k] = d.terrain_uv2(b, p.x, p.y)
		made[Mesh.ARRAY_VERTEX] = pts
		made[Mesh.ARRAY_NORMAL] = up
		made[Mesh.ARRAY_COLOR] = cols
		made[Mesh.ARRAY_TEX_UV2] = worn
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
		mesh.surface_set_material(0, chunk.mesh.surface_get_material(0))
		chunk.mesh = b.save_res(mesh, String(chunk.name).replace("Chunk", "terrain"))


# --- the march stones -------------------------------------------------------------


func _march_stones(holder: Node, lm: Dictionary) -> void:
	## PROPOSED for Story: two granite slabs mark where the drove road enters the
	## gallowglass country, one cut with a gallowglass, one with the galley that brought
	## his people. Travellers tie madder rags on them and leave small cairns. The Black
	## Queen's court set a toll pole here; it has been thrown across the stones with its
	## dead lantern, and the court's black pennon still flies from it.
	var id := String(lm["id"])
	var at := _stand(float(lm["pos"][0]), float(lm["pos"][1]))
	var rough := _tool()
	var cut := _tool()
	var tall := _lean(Vector3(0, 1.45 + _foot(at, 0, 0), 0), 9.0, -6.5, -7.0)
	var low := _lean(Vector3(-2.15, 1.06 + _foot(at, -2.15, -0.35), -0.35), -6.0, 11.0, -6.0)
	var gate := Vector3(7.95, _foot(at, 7.95, 5.0), 5.0)
	_carving = true
	_slab(cut, tall, Vector3(0.96, 2.05, 0.26), 0.3)
	_gallowglass(cut, tall * Transform3D(Basis(), Vector3(0, -1.5, 0.26)))
	_slab(cut, low, Vector3(0.66, 1.55, 0.22), -0.25)
	_galley(cut, low * Transform3D(Basis(), Vector3(0, 0.34, 0.22)))
	var stub := _broken_slab(rough, cut, gate)
	_carving = false
	for q: Array in [
		[1.15, 0.55, 0.8],
		[0.62, 1.05, 0.55],
		[-1.25, 0.7, 1.0],
		[6.95, 5.3, 0.8],
		[7.35, 5.95, 0.6]
	]:
		_votive(rough, Vector3(q[0], _foot(at, q[0], q[1]), q[1]), q[2])
	# Behind both stones, so that it crosses neither carving.
	var butt := Vector3(-3.6, _foot(at, -3.6, -1.0), -1.0)
	_stone(rough, butt + Vector3(0.1, 0.24, 0.1), Vector3(0.5, 0.36, 0.42), 0.4)
	_stone(rough, butt + Vector3(0.5, 0.12, 0.5), Vector3(0.3, 0.2, 0.24), 0.4)
	var shape: Shape3D = b.call("_cyl", 0.95, 3.6)
	var up := Transform3D(Basis(), Vector3(0, 1.8 + _foot(at, 0, 0), 0))
	var mesh: ArrayMesh = b.call("_finish", rough, d.call("_stone"), "mesh_%s" % id)
	mesh = d.call("_keep", cut, d.call("_stone"), "mesh_%s" % id, mesh)
	var node: Node3D = b.call("_prop_body", holder, "LM_%s" % id, mesh, at, shape, up)
	_block(node, Vector3(-2.15, 1.3, -0.35), 0.85, 2.8)
	_block(node, butt + Vector3(0.1, 0.5, 0.1), 0.5, 1.2)
	_block(node, gate + Vector3(0, 0.6, 0), 0.8, 1.5)
	_toll_pole(node, id, butt)
	_bed(
		holder,
		node,
		id,
		[
			[0.0, 0.0, 0.96, 1.6],
			[-2.15, -0.35, 0.68, 1.6],
			[7.95, 5.0, 0.7, 1.0],
			[9.3, 5.3, 0.5, 0.8]
		]
	)
	var rags := _tool()
	_tie(rags, tall, 1.4, Vector2(0.95, 0.29), 0.3)
	_tie(rags, stub, 0.3, Vector2(0.67, 0.27), 0.2)
	_tie(rags, low, 1.08, Vector2(0.65, 0.25), 0.2)
	_part(node, rags, _wool(), "mesh_%s_bands" % id, "Bands")
	var fly := Vector3(0.97, 1.5, 0.25)
	_rags(node, id + "_a", tall * fly, [[1.9, 0.34, 0.1], [1.35, 0.26, 0.42], [0.95, 0.2, 0.85]])
	_rags(node, id + "_b", low * Vector3(0.66, 1.14, 0.24), [[0.95, 0.22, 0.3], [0.7, 0.17, 0.8]])
	_rags(node, id + "_c", stub * Vector3(0.62, 0.36, 0.24), [[1.25, 0.28, 0.2], [0.8, 0.2, 0.7]])


func _bed(holder: Node, node: Node3D, id: String, stones: Array) -> void:
	## Trodden soil banked up round the foot of each stone ([x, z, half width, how high], in the
	## landmark's own axes), higher on one side than the other, with grass grown over its
	## front edge. It wears the ground's own colours and shader, so it has no outline.
	var at := node.transform
	var st := _tool()
	var tufts := {"low": [], "moor": []}
	for q: Array in stones:
		var rows := []
		var side := rng.randf() * TAU
		for k in range(21):
			var a := TAU * k / 20.0
			var row := []
			var ragged: float = 0.5 + 0.5 * sin(a * 3.0 + side) + rng.randf_range(-0.2, 0.2)
			for ring: Array in [[-0.2, 0.3], [0.1, 0.27], [0.36, 0.12], [0.75, -0.04]]:
				var out: float = ring[0] * (1.0 + 0.45 * ragged)
				var p := Vector3(q[0] + cos(a) * (q[2] + out), 0, q[1] + sin(a) * (0.26 + out))
				var heaped: float = q[3] * (0.6 + 0.4 * ragged + 0.35 * cos(a - side))
				p.y = _foot(at, p.x, p.z) + (ring[1] * heaped if ring[1] > 0.0 else ring[1])
				row.append([p, 1.0 - smoothstep(0.0, 0.6, ring[0])])
			rows.append(row)
		rows[20] = rows[0]
		for k in range(20):
			for j in range(3):
				for c: Vector2i in [
					Vector2i(0, 0),
					Vector2i(1, 1),
					Vector2i(1, 0),
					Vector2i(0, 0),
					Vector2i(0, 1),
					Vector2i(1, 1)
				]:
					_soil(st, at, rows[k + c.x][j + c.y])
		for k in range(7):
			var x: float = q[0] + q[2] * (k / 3.0 - 1.0) * 1.08 + rng.randf_range(-0.1, 0.1)
			var z: float = q[1] + 0.5 + rng.randf_range(-0.08, 0.12)
			var foot := at * Vector3(x, _foot(at, x, z) + 0.13 * float(q[3]), z)
			var kind := "moor" if k in [0, 2, 5] else "low"
			var size := rng.randf_range(0.5, 0.62) if kind == "moor" else rng.randf_range(0.9, 1.3)
			tufts[kind].append(
				Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), foot)
			)
	var ground := b.zroot.get_node("Terrain").get_child(0) as MeshInstance3D
	var mi := _part(node, st, ground.mesh.surface_get_material(0), "mesh_%s_soil" % id, "Soil")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for kind: String in tufts:
		b.call("_scatter", holder, "MarchTufts_%s" % kind, d.plant_meshes[kind], tufts[kind], false)


func _soil(st: SurfaceTool, at: Transform3D, q: Array) -> void:
	var p := at * (q[0] as Vector3)
	var x := roundi(p.x)
	var y := roundi(-p.z)
	var c: Color = d.terrain_color(b, x, y)
	var wet := c.a
	c = c.lerp(SOIL, float(q[1]) * 0.75)
	c.a = lerpf(wet, 0.15, q[1])
	st.set_color(c)
	st.set_uv2(Vector2(0.0, 0.7 * float(q[1])))
	st.add_vertex(q[0])


func _broken_slab(rough: SurfaceTool, cut: SurfaceTool, at: Vector3) -> Transform3D:
	## The stone across the road: snapped off at the chest, its head lying in the grass.
	## Low, so nobody walking the road goes out of sight behind it.
	var stub := _lean(at + Vector3(0, 0.22, 0), 14.0, 11.0, -8.0)
	_slab(cut, stub, Vector3(0.68, 0.95, 0.24), 0.55)
	_stone(rough, at + Vector3(-0.75, 0.05, 0.35), Vector3(0.3, 0.2, 0.26), 0.3)
	var head := _lean(at + Vector3(1.35, -0.06, 0.3), 25.0, 9.0, -62.0)
	_slab(cut, head, Vector3(0.6, 0.5, 0.24), 0.5)
	return stub


func _slab(st: SurfaceTool, at: Transform3D, half: Vector3, peak: float) -> void:
	## One hewn granite slab: a true face toward local +z to carve on, rough sides, and a
	## head struck to a slant with its point at `peak` of the half width.
	var planes: Array[Plane] = SPLIT.block(half, rng, 0.03, 0, 0.0)
	planes[5] = Plane(Vector3.BACK, half.z)
	var tip := Vector3(half.x * peak, half.y, 0)
	for side: float in [-1.0, 1.0]:
		var n := Vector3(side * rng.randf_range(0.5, 0.62), 1.0, 0.0).normalized()
		planes.append(Plane(n, n.dot(tip)))
		var chip := Vector3(side, rng.randf_range(-0.3, 0.3), 0.55).normalized()
		planes.append(Plane(chip, chip.dot(Vector3(half.x * side, 0, half.z)) - 0.05))
	planes = SPLIT.weathered(planes, 0.05, rng)
	var nz: FastNoiseLite = b.noise2
	var foot := (at * Vector3(0, -half.y, 0)).y + 0.3
	var tone := func(p: Vector3, n: Vector3, _i: int) -> Color:
		var patch := nz.get_noise_3dv(p * 9.0) * 0.5 + 0.5
		var c := SLAB_DARK.lerp(SLAB, clampf(0.45 + patch * 0.6, 0.0, 1.0))
		c *= lerpf(0.5, 1.0, smoothstep(0.0, 0.9, p.y - foot)) * (1.0 + 0.2 * maxf(n.y, 0.0))
		c.a = 0.45
		return c
	SPLIT.draw(st, at, planes, tone, 0.24, 0.12)


func _gallowglass(st: SurfaceTool, at: Transform3D) -> void:
	## A man cut in low relief, 2.45 m tall, his feet at the origin of `at`. Few, big
	## shapes: at the game camera he is a hundred pixels high.
	_sunk_panel(st, at * Vector3(0, 1.25, 0), at.basis, Vector2(0.78, 1.32))
	var him := at * Transform3D(Basis(), Vector3(-0.2, 0, 0.0))
	for s: float in [-1.0, 1.0]:
		var leg := [[0.05, 0.0], [0.27, 0.0], [0.24, 0.5], [0.08, 0.5]]
		_plate(st, him, _mirror(leg, s), 0.07, CUT * 0.85)
	var coat := [[-0.47, 0.4], [0.47, 0.4], [0.29, 1.2], [0.4, 1.72], [0.3, 1.84]]
	coat.append_array([[-0.3, 1.84], [-0.4, 1.72], [-0.29, 1.2]])
	_plate(st, him, coat, 0.11, CUT)
	# The quilting of his coat: dark furrows fanning out to the hem.
	for k in range(5):
		var u := (k - 2.0) / 2.0
		var low := Vector2(u * 0.36, 0.44)
		var high := Vector2(u * 0.2, 1.14)
		_plate(st, him, _stroke(low, high, 0.022), 0.118, SUNK * 1.1)
	_plate(st, him, [[-0.3, 1.14], [0.3, 1.14], [0.3, 1.26], [-0.3, 1.26]], 0.14, SLAB_DARK * 1.1)
	# The mail tippet on his shoulders, and the pointed helm with its dark face.
	_plate(
		st, him, [[-0.37, 1.62], [0.37, 1.62], [0.19, 2.02], [-0.19, 2.02]], 0.14, SLAB_DARK * 1.7
	)
	var helm := [[-0.2, 1.9], [0.2, 1.9], [0.21, 2.12], [0.12, 2.36], [0.0, 2.55]]
	helm.append_array([[-0.12, 2.36], [-0.21, 2.12]])
	_plate(st, him, helm, 0.17, CUT * 1.06)
	_plate(st, him, [[-0.1, 1.9], [0.1, 1.9], [0.12, 2.06], [0, 2.14], [-0.12, 2.06]], 0.176, SUNK)
	# His sword hangs at one side, the sparth stands at the other, in his fist.
	_plate(st, him, _stroke(Vector2(-0.18, 1.24), Vector2(-0.54, 0.12), 0.055), 0.15, CUT * 0.95)
	_plate(st, him, _stroke(Vector2(-0.3, 1.18), Vector2(-0.02, 1.27), 0.035), 0.16, CUT)
	_plate(st, him, _stroke(Vector2(0.5, 0.05), Vector2(0.5, 2.3), 0.035), 0.1, CUT * 0.95)
	_plate(st, him, _stroke(Vector2(0.34, 1.66), Vector2(0.5, 1.36), 0.075), 0.15, CUT)
	var blade := _sparth_outline(0.95).map(
		func(q: Array) -> Array: return [q[0] + 0.5, q[1] + 1.98]
	)
	_plate(st, him, blade, 0.13, CUT * 1.08)


func _galley(st: SurfaceTool, at: Transform3D) -> void:
	## The birlinn of the old grave slabs: high stem and stern, one mast, a square sail.
	_sunk_panel(st, at * Vector3(0, 0.04, 0), at.basis, Vector2(0.54, 0.62))
	var hull := [[-0.46, 0.44], [-0.4, 0.0], [-0.24, -0.3], [0.24, -0.3], [0.4, 0.0]]
	hull.append_array([[0.46, 0.44], [0.32, 0.04], [0.2, -0.14], [-0.2, -0.14], [-0.32, 0.04]])
	_plate(st, at, hull, 0.08, CUT)
	_plate(st, at, _stroke(Vector2(0, -0.18), Vector2(0, 0.62), 0.032), 0.06, CUT)
	_plate(st, at, [[-0.19, 0.06], [0.19, 0.06], [0.19, 0.44], [-0.19, 0.44]], 0.09, CUT)
	_plate(st, at, _stroke(Vector2(-0.24, 0.47), Vector2(0.24, 0.47), 0.032), 0.11, CUT * 1.05)


func _sunk_panel(st: SurfaceTool, mid: Vector3, turn: Basis, half: Vector2) -> void:
	## The ground cut away round a figure, and the band left standing as its frame.
	var at := Transform3D(turn, mid)
	var flat := [
		[-half.x, -half.y],
		[half.x, -half.y],
		[half.x, half.y],
		[0, half.y + 0.1],
		[-half.x, half.y]
	]
	_plate(st, at, flat, 0.012, SUNK)
	for k in range(flat.size()):
		var p := Vector2(flat[k][0], flat[k][1])
		var q := Vector2(flat[(k + 1) % 5][0], flat[(k + 1) % 5][1])
		_plate(st, at, _stroke(p, q, 0.045), 0.06, SLAB * 1.02)


func _votive(st: SurfaceTool, foot: Vector3, size: float) -> void:
	## Flat stones set one on another by people passing, for luck on the road.
	var y := 0.0
	var wide := 0.36 * size
	for k in range(6):
		var tall := wide * rng.randf_range(0.34, 0.5)
		var slip := Vector3(rng.randfn(), 0, rng.randfn()) * 0.03 * size
		_stone(
			st, foot + slip + Vector3(0, y + tall * 0.5, 0), Vector3(wide, tall, wide * 0.8), 0.2
		)
		y += tall * 0.95
		wide *= rng.randf_range(0.72, 0.84)


func _toll_pole(node: Node3D, id: String, butt: Vector3) -> void:
	## The court's toll pole: limewashed bands on black wood, thrown over the stones.
	var st := _tool()
	var tip := Vector3(2.15, 4.75, -1.35)
	var rows := 9
	for k in range(rows):
		var p := butt.lerp(tip, float(k) / rows)
		var q := butt.lerp(tip, float(k + 1) / rows)
		var c := LIME if k % 2 == 1 else POLE
		b.call("_tube", st, [p, q], [0.105 - 0.004 * k, 0.101 - 0.004 * k], c, c, 7)
	var hook := butt.lerp(tip, 0.93)
	_lantern(st, hook + Vector3(0.0, -0.1, 0.1))
	_part(node, st, d.call("_wood"), "mesh_%s_pole" % id, "TollPole")
	var fly := tip + Vector3(0, -0.12, 0)
	var cs := _tool()
	_streamer(cs, Vector3(0, 0.35, 0), [2.1, 0.72, 0.3], COURT, COURT * 1.6, true)
	_cloth(node, cs, fly + Vector3(0, -0.5, 0), "mesh_%s_pennon" % id, "Pennon")


func _lantern(st: SurfaceTool, hook: Vector3) -> void:
	## A caged lantern with nothing burning in it: dull horn panes behind iron bars.
	var tilt := Basis(Vector3.BACK, 0.16)
	var at := Transform3D(tilt, hook + Vector3(0.05, -0.62, 0))
	b.call("_tube", st, [hook, at * Vector3(0, 0.34, 0)], [0.018, 0.018], IRON, IRON, 4)
	d.call("_box", st, at, Vector3(0.27, 0.42, 0.27), Color(0.24, 0.29, 0.33))
	for y: float in [-0.24, 0.24]:
		d.call("_box", st, at.translated_local(Vector3(0, y, 0)), Vector3(0.4, 0.07, 0.4), IRON)
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			if x == 0.0 and z == 0.0:
				continue
			var bar := at.translated_local(Vector3(x * 0.16, 0, z * 0.16))
			d.call("_box", st, bar, Vector3(0.035, 0.46, 0.035), IRON)
	var roof := [at * Vector3(0, 0.26, 0), at * Vector3(0, 0.42, 0)]
	b.call("_tube", st, roof, [0.24, 0.03], IRON, IRON, 6)


# --- the gallowglass's grave ------------------------------------------------------


func _grave(holder: Node, lm: Dictionary) -> void:
	## The grave on the booley green (packs 01, 02): a long bed of laid slabs with the
	## cairn heaped at its head, his sparth standing in the stones, half as big again as
	## life so that it reads, his colours tied under the blade, bascinet and targe on the
	## slabs, and the ravens that have come to like the place.
	var id := String(lm["id"])
	var at := _stand(float(lm["pos"][0]), float(lm["pos"][1]))
	var rough := _tool()
	var cut := _tool()
	_kerb(cut)
	for q: Array in [[-0.82, 0.44, 7.0], [-0.3, 0.55, -5.0]]:
		var lid := Transform3D(
			Basis(Vector3.UP, deg_to_rad(q[2])) * Basis(Vector3.BACK, 0.07), Vector3(q[0], q[1], 0)
		)
		_laid(cut, lid, Vector3(0.36, 0.08, 0.6))
	d.call(
		"_box",
		rough,
		Transform3D(Basis(), Vector3(-0.1, 0.18, 0)),
		Vector3(2.0, 0.42, 1.0),
		SLAB_DARK * 0.5
	)
	_heap(rough, Vector3(0.45, 0.1, -0.02))
	var mesh: ArrayMesh = b.call("_finish", rough, d.call("_stone"), "mesh_%s" % id)
	mesh = d.call("_keep", cut, d.call("_stone"), "mesh_%s" % id, mesh)
	var shape: Shape3D = b.call("_cyl", 1.25, 1.4)
	var up := Transform3D(Basis(), Vector3(0, 0.7, 0))
	var node: Node3D = b.call("_prop_body", holder, "LM_%s" % id, mesh, at, shape, up)
	var foot := Vector3(0.28, 0.5, 0.0)
	var top := Vector3(1.02, 3.68, -0.15)
	var gear := _tool()
	_sparth(gear, foot, top)
	_bascinet(gear, Transform3D(Basis(Vector3.BACK, 0.22), Vector3(-0.8, 0.54, 0.16)))
	_targe(
		gear,
		Transform3D(
			Basis(Vector3.BACK, 0.45) * Basis(Vector3.RIGHT, -1.2), Vector3(-0.12, 0.84, 0.3)
		)
	)
	_part(node, gear, _steel(), "mesh_%s_sparth" % id, "Sparth")
	var birds := _tool()
	_raven(birds, Transform3D(Basis(Vector3.UP, PI), top + Vector3(0, 0.02, 0)), false)
	_raven(
		birds,
		Transform3D(Basis(Vector3.UP, 0.25).scaled(Vector3.ONE * 0.74), Vector3(1.02, 0.86, 0.36)),
		true
	)
	_part(
		node,
		birds,
		b.call("mat", "arrival_feather", Color.WHITE, 0.6),
		"mesh_%s_ravens" % id,
		"Ravens"
	)
	var tie := foot.lerp(top, 0.6)
	var knot := _tool()
	b.call(
		"_tube",
		knot,
		[tie - Vector3(0.02, 0.14, 0), tie + Vector3(0.02, 0.14, 0)],
		[0.1, 0.09],
		MADDER,
		MADDER,
		7
	)
	_part(node, knot, _wool(), "mesh_%s_knot" % id, "Bands")
	_rags(node, id, tie + Vector3(0.05, 0.06, 0.04), [[1.85, 0.62, 0.34], [0.9, 0.26, 0.95]])


func _kerb(st: SurfaceTool) -> void:
	## Uneven slabs on edge down both sides of the bed, and one at his feet.
	for side: float in [1.0, -1.0]:
		var x := -1.12
		while x < 0.95:
			var wide := rng.randf_range(0.42, 0.62)
			var tall := rng.randf_range(0.26, 0.54)
			var lean := (
				Basis(Vector3.RIGHT, -0.14 * side) * Basis(Vector3.BACK, rng.randfn() * 0.09)
			)
			_laid(
				st,
				Transform3D(lean, Vector3(x + wide * 0.5, tall * 0.5 - 0.08, 0.57 * side)),
				Vector3(wide * 0.49, tall * 0.62, 0.09)
			)
			x += wide
	_laid(
		st,
		Transform3D(Basis(Vector3.BACK, 0.12), Vector3(-1.17, 0.18, 0)),
		Vector3(0.09, 0.34, 0.5)
	)


func _laid(st: SurfaceTool, at: Transform3D, half: Vector3) -> void:
	var planes := SPLIT.weathered(SPLIT.block(half, rng, 0.07, 2, 0.25), 0.03, rng)
	var tint := rng.randf_range(0.78, 1.08)
	var tone := func(p: Vector3, _n: Vector3, _i: int) -> Color:
		var c := SLAB * (tint * lerpf(0.5, 1.0, smoothstep(0.0, 0.45, p.y)))
		c.a = 0.5
		return c
	SPLIT.draw(st, at, planes, tone)


func _heap(st: SurfaceTool, at: Vector3) -> void:
	## The cairn at his head: big field stones low, small ones thrown on top.
	var y := 0.0
	while y < 1.2:
		var t := y / 1.2
		var size := lerpf(0.33, 0.2, t)
		var out := Vector2(0.76, 0.58) * (1.0 - t * 0.82)
		var n := maxi(2, int(TAU * out.x / (size * 1.5)))
		var turn := rng.randf() * TAU
		for k in range(n):
			var a := turn + TAU * (k + rng.randf_range(-0.2, 0.2)) / n
			var g := size * rng.randf_range(0.75, 1.2)
			_stone(
				st,
				at + Vector3(cos(a) * out.x, y + g * 0.3, sin(a) * out.y),
				Vector3(g, g * 0.62, g * 0.8),
				lerpf(0.25, 0.6, t)
			)
		y += size * 0.66
	for k in range(9):
		# What has rolled down over the kerb at the front.
		var g := rng.randf_range(0.14, 0.3)
		var x := rng.randf_range(-0.35, 0.6)
		_stone(
			st,
			at + Vector3(x, g * 0.25 - 0.08, 0.62 + rng.randf() * 0.12),
			Vector3(g, g * 0.65, g * 0.8),
			0.2
		)


func _sparth(st: SurfaceTool, foot: Vector3, top: Vector3) -> void:
	## His long axe, blade to the left of the picture, where the cloth does not fly.
	b.call("_tube", st, [foot, top], [0.06, 0.05], HAFT, HAFT * 1.15, 7)
	var head := foot.lerp(top, 0.84)
	var turn := Basis(Vector3.BACK, -atan2(top.x - foot.x, top.y - foot.y))
	var at := Transform3D(turn, head)
	var blade := _sparth_outline(1.5).map(func(q: Array) -> Array: return [-q[0], q[1]])
	blade.reverse()
	_plate(st, at, blade, 0.035, STEEL)
	# The ground edge: a bright rim down the long curve of it.
	var curve := []
	for q: Array in _sparth_outline(1.5).slice(3, 9):
		curve.append([-q[0], q[1]])
	for k in range(curve.size() - 1):
		var p := Vector2(curve[k][0], curve[k][1])
		var q := Vector2(curve[k + 1][0], curve[k + 1][1])
		_plate(st, at, _stroke(p * Vector2(0.95, 0.97), q * Vector2(0.95, 0.97), 0.035), 0.05, EDGE)
	b.call(
		"_tube",
		st,
		[at * Vector3(0, -0.24, 0), at * Vector3(0, 0.26, 0)],
		[0.09, 0.085],
		IRON * 2.0,
		IRON * 2.0,
		7
	)


func _sparth_outline(size: float) -> Array:
	## The blade in the plane of the picture, its socket at the origin, edge to the right:
	## a long curve whose upper horn sweeps up past the haft's end.
	var out := []
	for q: Array in [
		[0.0, -0.1],
		[0.17, -0.15],
		[0.27, -0.25],
		[0.33, -0.4],
		[0.45, -0.22],
		[0.5, 0.0],
		[0.48, 0.2],
		[0.4, 0.38],
		[0.26, 0.54],
		[0.24, 0.3],
		[0.15, 0.14],
		[0.0, 0.1]
	]:
		out.append([q[0] * size, q[1] * size])
	return out


func _bascinet(st: SurfaceTool, at: Transform3D) -> void:
	## His pointed helmet, set down on the slab in its curtain of mail.
	var rows := [
		[0.0, 0.33, IRON * 3.0],
		[0.1, 0.27, IRON * 3.6],
		[0.17, 0.235, IRON * 3.6],
		[0.18, 0.225, STEEL],
		[0.34, 0.22, STEEL],
		[0.47, 0.165, STEEL * 1.1],
		[0.58, 0.085, STEEL * 1.15],
		[0.68, 0.008, EDGE]
	]
	for k in range(rows.size() - 1):
		var p := at * Vector3(0, rows[k][0], 0)
		var q := at * Vector3(0, rows[k + 1][0], 0)
		b.call("_tube", st, [p, q], [rows[k][1], rows[k + 1][1]], rows[k][2], rows[k + 1][2], 12)
	var face := [[-0.12, 0.17], [0.12, 0.17], [0.13, 0.31], [0.0, 0.37], [-0.13, 0.31]]
	_plate(st, at * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.04, 0, 0.19)), face, 0.05, COURT)


func _targe(st: SurfaceTool, at: Transform3D) -> void:
	## His round targe leaning on the slabs: iron rim, faded madder hide, a steel boss.
	_plate(st, at, _ring(0.47, 18), 0.05, IRON * 2.2)
	_plate(st, at, _ring(0.4, 18), 0.07, MADDER_OLD * 1.1)
	_plate(st, at, _ring(0.27, 16), 0.085, IRON * 1.4)
	_plate(st, at, _ring(0.235, 16), 0.1, MADDER)
	_plate(st, at, _ring(0.15, 10), 0.13, STEEL)
	_plate(st, at, _ring(0.07, 8), 0.18, EDGE)


func _raven(st: SurfaceTool, at: Transform3D, wings_up: bool) -> void:
	## A raven side on, 0.75 m from bill to tail: heavy bill, shaggy throat, flat crown,
	## long wedge tail. It faces local +x.
	var body := [[-0.26, 0.17, 0.05], [-0.14, 0.2, 0.1], [0.02, 0.25, 0.135], [0.13, 0.33, 0.11]]
	body.append_array([[0.19, 0.42, 0.082], [0.24, 0.47, 0.084], [0.3, 0.475, 0.055]])
	var pts := body.map(func(q: Array) -> Vector3: return at * Vector3(q[0], q[1], 0))
	var fat := body.map(func(q: Array) -> float: return q[2])
	b.call("_tube", st, pts, fat, FEATHER, FEATHER * 1.3, 8)
	var bill := [
		at * Vector3(0.29, 0.475, 0), at * Vector3(0.39, 0.465, 0), at * Vector3(0.45, 0.43, 0)
	]
	b.call("_tube", st, bill, [0.045, 0.034, 0.005], IRON, IRON, 5)
	var tail := [[-0.2, 0.25], [-0.2, 0.11], [-0.5, 0.0], [-0.58, 0.04], [-0.52, 0.1]]
	_plate(st, at * Transform3D(Basis(), Vector3(0, 0, -0.03)), tail, 0.06, FEATHER)
	for s: float in [-1.0, 1.0]:
		var leg := [at * Vector3(0.0, 0.16, 0.05 * s), at * Vector3(0.03, -0.02, 0.06 * s)]
		b.call("_tube", st, leg, [0.022, 0.016], IRON, IRON, 4)
		if wings_up:
			# Half open and swept back, the long feathers parted at the tips.
			var wing := [[0.1, 0.0], [0.02, 0.28], [-0.2, 0.56], [-0.42, 0.6], [-0.34, 0.46]]
			wing.append_array(
				[[-0.54, 0.46], [-0.42, 0.33], [-0.58, 0.28], [-0.36, 0.14], [-0.1, -0.04]]
			)
			var turn := Basis(Vector3.RIGHT, 0.5 * s) * Basis(Vector3.BACK, 0.12 + 0.2 * s)
			_plate(
				st, at * Transform3D(turn, Vector3(0, 0.28, 0.07 * s)), wing, 0.02, FEATHER * 1.5
			)
		else:
			var wing := [[0.12, 0.36], [0.05, 0.19], [-0.2, 0.1], [-0.43, 0.06], [-0.2, 0.29]]
			_plate(
				st, at * Transform3D(Basis(), Vector3(0, 0, 0.1 * s)), wing, 0.03 * s, FEATHER * 1.5
			)


# --- cloth --------------------------------------------------------------------


func _rags(node: Node3D, id: String, knot: Vector3, strips: Array) -> void:
	## Torn strips flying to the right from one knot, each [length, width, how far it
	## hangs]: one mesh, held at the knot and moving more toward its ends.
	var st := _tool()
	for k in range(strips.size()):
		var c := MADDER if k % 2 == 0 else MADDER_OLD
		_streamer(st, Vector3(0, 0.5 - 0.07 * k, 0.03 * k), strips[k], c, MADDER_OLD, false)
	_cloth(node, st, knot - Vector3(0, 0.5, 0), "mesh_%s_rags" % id, "Rags_%s" % id)


func _streamer(
	st: SurfaceTool, from: Vector3, s: Array, c: Color, old: Color, forked: bool
) -> void:
	## A strip of wool standing out in the wind from the left end at `from`: [length,
	## width, sag]. Folds run down it and deepen toward a torn or forked end. Vertex alpha
	## holds it there for folk_cloth.gdshader.
	var long: float = s[0]
	var beat := rng.randf() * TAU
	var nu := 20
	var nv := 6
	var skin := []
	for i in range(nu + 1):
		var row := []
		for j in range(nv + 1):
			var v := float(j) / nv
			var tear := 0.3 * (1.0 - absf(v - 0.5) * 2.0) if forked else 0.16 * rng.randf()
			var u := float(i) / nu * (1.0 - (tear if i > nu * 0.6 else tear * 0.5))
			var gather := lerpf(0.35, 1.0, smoothstep(0.0, 0.3, u))
			var taper := lerpf(1.0, 0.62, u)
			var wave := sin(u * 8.5 + beat + v * 1.1)
			var at := from + Vector3(long * u * (1.0 - float(s[2]) * 0.35), 0, 0)
			at.y += (0.5 - v) * float(s[1]) * gather * taper - float(s[2]) * long * u * u
			at.y += 0.07 * wave * u * long
			at.z += (
				(0.17 * sin(u * 10.0 + beat + 1.0 + v * 2.0)) * smoothstep(0.0, 0.5, u) * long * 0.6
			)
			var tone := c.lerp(old, 0.5 * u + 0.3 * rng.randf())
			tone *= 0.78 + 0.42 * (0.5 + 0.5 * cos(u * 10.0 + beat + 1.0 + v * 2.0))
			tone.a = _held(at.y, u)
			row.append([at, tone])
		skin.append(row)
	for i in range(nu):
		for j in range(nv):
			for q: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1)
			]:
				st.set_color(skin[i + q.x][j + q.y][1])
				st.add_vertex(skin[i + q.x][j + q.y][0])


func _held(y: float, loose: float) -> float:
	## Vertex alpha that lets folk_cloth.gdshader move a point at height `y` by `loose`.
	if y < 0.05 or loose <= 0.0:
		return 1.0 if loose <= 0.0 else 0.0
	return 1.0 - minf(0.02 + (y - 0.02) / lerpf(1.0, 0.25, loose), 2.0) * 0.5


func _tie(st: SurfaceTool, at: Transform3D, y: float, half: Vector2, wide: float) -> void:
	## A band of cloth wound round a slab and knotted at its right-hand edge.
	var rows := []
	for k in range(25):
		var a := TAU * k / 24.0
		# Square with round corners: the slab is flat under it.
		var q := Vector2(cos(a), sin(a))
		q /= maxf(absf(q.x), absf(q.y))
		q = q.limit_length(1.25) * half
		var slip := 0.05 * sin(a * 3.0 + y * 9.0) + 0.1 * q.x
		var tall := wide * (0.5 + 0.12 * sin(a * 5.0))
		var row := []
		for j in range(4):
			var v := j / 3.0
			var puff := 1.0 + (0.05 if j in [1, 2] else 0.0)
			row.append(at * Vector3(q.x * puff, y + slip + (v * 2.0 - 1.0) * tall, q.y * puff))
		rows.append(row)
	for k in range(24):
		for j in range(3):
			var c := MADDER.lerp(MADDER_OLD, rng.randf() * 0.8) * (0.7 if j == 1 else 1.05)
			c.a = 1.0
			st.set_color(c)
			for v: Vector3 in [
				rows[k][j],
				rows[k + 1][j],
				rows[k + 1][j + 1],
				rows[k][j],
				rows[k + 1][j + 1],
				rows[k][j + 1]
			]:
				st.add_vertex(v)


# --- shared pieces ----------------------------------------------------------------


func _stand(x: float, y: float) -> Transform3D:
	## Squared up to the camera, on the ground at a plan point.
	return Transform3D(Basis(Vector3.UP, PI * 0.25), d.w3(x, y, float(b.h_at(x, y))))


func _foot(at: Transform3D, x: float, z: float) -> float:
	## Height of the ground at a landmark's own (x, z), over its origin.
	var p := at * Vector3(x, 0, z)
	return float(b.h_at(p.x, -p.z)) - at.origin.y


func _lean(at: Vector3, yaw: float, roll: float, back: float) -> Transform3D:
	## Degrees: turned to the left, leaning to the left, leaning away from the camera.
	var turn := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, deg_to_rad(roll))
	return Transform3D(turn * Basis(Vector3.RIGHT, deg_to_rad(back)), at)


func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _stone(st: SurfaceTool, at: Vector3, half: Vector3, snow: float) -> void:
	var turn := Basis(
		Vector3(rng.randfn(), 0, rng.randfn()).normalized(), rng.randf_range(-0.2, 0.2)
	)
	var c := SLAB.lerp(SLAB_DARK, rng.randf() * 0.7)
	var how := {"level": 1, "cuts": 6, "edge": 18.0, "snow": snow}
	d.sk.stone(
		st, Transform3D(turn * Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), at), half, c, how
	)


func _plate(st: SurfaceTool, at: Transform3D, shape: Array, proud: float, col: Color) -> void:
	## A flat shape standing `proud` of the plane z = 0 of `at`, its points [x, y] counter-
	## clockwise. Its sides are painted as the sky lights them, so low relief reads.
	var line := PackedVector2Array()
	for q: Array in shape:
		line.append(Vector2(q[0], q[1]))
	if Geometry2D.is_polygon_clockwise(line):
		line.reverse()
	var c := Color(col.r, col.g, col.b, 1.0)
	var ids := Geometry2D.triangulate_polygon(line)
	st.set_smooth_group(0 if _carving else -1)
	for i in range(0, ids.size(), 3):
		var tri := [line[ids[i]], line[ids[i + 1]], line[ids[i + 2]]]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]) > 0.0:
			tri.reverse()
		for p: Vector2 in tri:
			_point(st, at, Vector3(p.x, p.y, proud), Vector3.BACK, c)
	for k in range(line.size()):
		var p := line[k]
		var q := line[(k + 1) % line.size()]
		var out := Vector2(q.y - p.y, p.x - q.x).normalized()
		var n := Vector3(out.x, out.y, 0.4).normalized()
		var side := c * (0.42 + 0.75 * maxf(out.y, 0.0))
		side.a = 1.0
		for v: Vector3 in [
			Vector3(p.x, p.y, 0),
			Vector3(q.x, q.y, proud),
			Vector3(q.x, q.y, 0),
			Vector3(p.x, p.y, 0),
			Vector3(p.x, p.y, proud),
			Vector3(q.x, q.y, proud)
		]:
			_point(st, at, v, n, side)
	st.set_smooth_group(0)


func _point(st: SurfaceTool, at: Transform3D, p: Vector3, n: Vector3, c: Color) -> void:
	if _carving:
		st.set_normal((at.basis * n).normalized())
	st.set_color(c)
	st.add_vertex(at * p)


func _stroke(from: Vector2, to: Vector2, half: float) -> Array:
	var s := (to - from).normalized().orthogonal() * half
	return [from - s, to - s, to + s, from + s].map(func(p: Vector2) -> Array: return [p.x, p.y])


func _ring(r: float, n: int) -> Array:
	return range(n).map(func(k: int) -> Array: return [cos(TAU * k / n) * r, sin(TAU * k / n) * r])


func _mirror(shape: Array, side: float) -> Array:
	return shape.map(func(q: Array) -> Array: return [q[0] * side, q[1]])


func _block(node: Node3D, at: Vector3, r: float, tall: float) -> void:
	## One more thing to walk round on the same body.
	var shape := CollisionShape3D.new()
	shape.shape = b.call("_cyl", r, tall)
	shape.position = at
	b.add(node, shape, "Shape%d" % node.get_child_count())


func _part(
	node: Node3D, st: SurfaceTool, m: Material, mesh: String, name: String
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.call("_finish", st, m, mesh)
	b.add(node, mi, name)
	return mi


func _cloth(node: Node3D, st: SurfaceTool, at: Vector3, mesh: String, name: String) -> void:
	var mi := _part(node, st, _wool(), mesh, name)
	mi.position = at


func _wool() -> Material:
	if not b.mats.has("arrival_wool"):
		var m := ShaderMaterial.new()
		m.resource_name = "arrival_wool"
		m.shader = CLOTH
		m.set_shader_parameter("flight", 0.2)
		b.mats["arrival_wool"] = m
	return b.mats["arrival_wool"]


func _steel() -> Material:
	var m: StandardMaterial3D = b.call("mat", "arrival_steel", Color.WHITE, 0.55)
	m.metallic = 0.15
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

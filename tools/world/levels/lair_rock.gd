extends RefCounted
## The rock of the Wrack Mother's lair (World & Levels tool, not shipped): one
## honeycomb of basalt columns, instanced. Low broken columns shelve up from the
## walkable floor and down into the sea, and the organ-pipe cliff stands behind
## them. The floor shader (basalt_shelf.gdshader) draws the same honeycomb, so
## paving and columns are one rock. Reference: the lair concept pack (Fair Head,
## the Causeway coast). Original work.

const COLUMN_SHADER := preload("res://assets/shaders/world/basalt_column.gdshader")
const HEX_PITCH := 0.92
const CLIFF_PITCH := 1.12
## Column meshes hang from their top face, this long.
const SHORT := 3.0
const TALL := 19.0
## Basalt breaks in blocks of a few columns, about this far across, metres.
const BLOCK_SIZE := 3.3
## Share of the blocks beside the route that have fallen out, leaving a cove.
const COVES := 0.2
const KIT := preload("res://tools/world/levels/city_kit.gd")
const BOULDER := Color(0.27, 0.27, 0.265, 0.25)

var b: Object
var rng := RandomNumberGenerator.new()


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func build(builder: Object, holder: Node) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 40
	var m := ShaderMaterial.new()
	m.shader = COLUMN_SHADER
	b.save_res(m, "basalt_column_material")
	var short_col := _column("mesh_column_short", HEX_PITCH, SHORT, m)
	var tall_col := _column("mesh_column_tall", CLIFF_PITCH, TALL, m)
	var shelf := _shelf()
	var cliff := _cliff()
	b.call("_scatter", holder, "ShelfColumns", short_col, shelf, true)
	b.call("_scatter", holder, "CliffColumns", tall_col, cliff, true)
	_boulders(holder)
	print("basalt: %d shelf columns, %d cliff columns" % [shelf.size(), cliff.size()])


## One six-sided column with a chipped rim, its top face at the origin.
func _column(id: String, pitch: float, length: float, m: Material) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := pitch / sqrt(3.0)
	var rings := [[r * 0.93, 0.0], [r * 1.0, -0.07], [r * 1.0, -length]]
	for k in range(6):
		# Flat sides face the neighbours along x, as in the shader.
		var a0 := TAU * (k + 0.5) / 6.0
		var a1 := TAU * (k + 1.5) / 6.0
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var cap := [Vector3.ZERO, d0 * rings[0][0], d1 * rings[0][0]]
		_face(st, cap, Vector3.UP, Vector3.UP, 1.0, [0.0, 1.0, 1.0])
		var out := (d0 + d1).normalized()
		for j in range(2):
			var up0 := Vector3(0, rings[j][1], 0)
			var up1 := Vector3(0, rings[j + 1][1], 0)
			var quad := [
				d0 * rings[j][0] + up0,
				d1 * rings[j][0] + up0,
				d1 * rings[j + 1][0] + up1,
				d0 * rings[j + 1][0] + up1
			]
			var n := (out + Vector3.UP * (0.6 if j == 0 else 0.0)).normalized()
			_face(st, [quad[0], quad[1], quad[2]], out, n, 0.0, [0.0, 1.0, 1.0])
			_face(st, [quad[0], quad[2], quad[3]], out, n, 0.0, [0.0, 1.0, 0.0])
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	return b.save_res(mesh, id)


## `across` runs 0 to 1 from the cap's middle to its rim, or from one arris of a
## side to the next, so the shader can wear the edges.
func _face(
	st: SurfaceTool, v: Array, outward: Vector3, n: Vector3, cap: float, across: Array
) -> void:
	# Godot's front faces wind clockwise as seen from the front.
	var order := [0, 1, 2]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(outward) > 0.0:
		order = [0, 2, 1]
	for k: int in order:
		st.set_color(Color(cap, 0, 0))
		st.set_uv(Vector2(across[k], 0.0))
		st.set_normal(n)
		st.add_vertex(v[k])


## The block of columns a cell belongs to, as [centre, id 0..1, second id 0..1].
## Blocks tile the plan unevenly, so ledges run in broken lines and not in rows.
func _block(p: Vector2, size := BLOCK_SIZE) -> Array:
	var home := Vector2i((p / size).floor())
	var best := [Vector2.ZERO, 0.0, 0.0]
	var near := 1e9
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := home + Vector2i(dx, dy)
			var h0 := _hash(cell, 1)
			var h1 := _hash(cell, 2)
			var c := (Vector2(cell) + Vector2(0.15 + 0.7 * h0, 0.15 + 0.7 * h1)) * size
			var d := p.distance_squared_to(c)
			if d < near:
				near = d
				best = [c, _hash(cell, 3), _hash(cell, 4)]
	return best


func _hash(cell: Vector2i, salt: int) -> float:
	return float(posmod(hash(Vector3i(cell.x, cell.y, salt)), 10007)) / 10007.0


## Every honeycomb cell centre inside the bounds, as plan points.
func _cells(pitch: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var row_h := pitch * sqrt(3.0) * 0.5
	for j in range(floori(-float(b.by1) / row_h), ceili(-float(b.by0) / row_h)):
		var shift := 0.5 if j % 2 != 0 else 0.0
		for i in range(floori(b.bx0 / pitch), ceili(b.bx1 / pitch)):
			var p := Vector2((i + shift) * pitch, -j * row_h)  # world z runs south
			if p.x > b.bx0 + 1 and p.x < b.bx1 - 1 and p.y > b.by0 + 1 and p.y < b.by1 - 1:
				out.append(p)
	return out


func _at(p: Vector2, top: float, lean: float, wide := 1.0) -> Transform3D:
	var basis := Basis.from_euler(
		Vector3(rng.randf_range(-lean, lean), 0.0, rng.randf_range(-lean, lean))
	)
	return Transform3D(basis.scaled_local(Vector3(wide, 1.0, wide)), w3(p.x, p.y, top))


func _shelf() -> Array:
	## Broken rock beside the route, in ledges a few columns across. Toward the
	## camera they stay under the line of sight to the floor behind them; behind
	## the route they climb. Here and there a block has gone and left a cove.
	var out := []
	for p in _cells(HEX_PITCH):
		var walk: float = b.lerp_field(b.sd_walk, p.x, p.y)
		var sea: float = b.lerp_field(b.sd_sea, p.x, p.y)
		var pool: float = b.lerp_field(b.sd_pool, p.x, p.y)
		var cliff: float = b.lerp_field(b.sd_cliff, p.x, p.y)
		if walk < 0.5 or walk > 19.0 or cliff < 0.6 or sea < -5.0:
			continue
		var ground: float = b.h_at(p.x, p.y)
		if _on_wreck(p):
			if sea < 2.0:  # the bow lies on broken rock down to the surf
				out.append(_at(p, ground + rng.randf_range(0.0, 0.14), 0.05))
			continue
		if pool < 0.5 and sea > 1.0:
			continue  # tide pools and the gully keep their water
		var block := _block(p)
		var c: Vector2 = block[0]
		if _is_cove(c, block[1]) and sea > 4.0:
			continue
		var group: float = b.noise.get_noise_2d(c.x * 3.4 + 50.0, c.y * 3.4) * 0.5 + 0.5
		var step := snappedf(group * 2.4 + float(block[2]) * 0.9, 0.42)
		step += rng.randf_range(-0.035, 0.05)
		if rng.randf() < 0.13:
			step -= rng.randf_range(0.2, 0.6)  # snapped off below its neighbours
		if sea < 0.8:
			# Down into the surf: fewer and lower the further out they stand.
			if ground < -0.5 and rng.randf() > smoothstep(-5.5, -1.4, sea) * 0.95 + 0.05:
				continue
			if ground < -0.5 and sea < -1.6 and float(block[1]) < 0.34:
				continue  # the sea has taken whole blocks and stands in the gaps
			var stand := lerpf(0.75, -0.2, clampf(-sea / 4.0, 0.0, 1.0))
			# Where the bank still stands high it is faced with rock, never bare.
			var top := stand * (step * 1.3 - 0.25)
			if ground > -0.5:
				top = maxf(top, _highest(p) + 0.03)
			out.append(_lean(_at(p, top, 0.05), block, 0.16))
			continue
		var floor_y: float = b.lerp_field(b.floor_h, p.x, p.y)
		var clear: float = b.call("_view_clearance", p.x, p.y)
		var most := floor_y + 0.22 + maxf(clear - 0.8, 0.0) * 0.5
		var rise := smoothstep(0.4, 5.0, walk) * step * 1.15
		if clear > 90.0:
			rise += smoothstep(1.0, 6.0, walk) * 1.1 * group
		var high := minf(floor_y + 0.12 + rise, most)
		out.append(_lean(_at(p, maxf(high, ground + 0.03), 0.02), block, 0.13))
	return out


## Tips a column with the rest of its block, so each ledge takes the light its own
## way and the shelf never reads as one laid floor.
func _lean(at: Transform3D, block: Array, most: float) -> Transform3D:
	var way := float(block[2]) * TAU
	var tip := Basis(Vector3(cos(way), 0.0, sin(way)), most * (float(block[1]) - 0.2))
	return Transform3D(tip * at.basis, at.origin)


func _is_cove(c: Vector2, id: float) -> bool:
	return id < COVES and float(b.lerp_field(b.sd_walk, c.x, c.y)) > 1.0


## What fell out of the coves: a few big blocks each, bedded in shingle.
func _boulders(holder: Node) -> void:
	var meshes: Array[Mesh] = [_boulder_mesh(1), _boulder_mesh(2), _boulder_mesh(3)]
	var lists := [[], [], []]
	for k in range(26000):
		var p := Vector2(
			rng.randf_range(b.bx0 + 1, b.bx1 - 1), rng.randf_range(b.by0 + 1, b.by1 - 1)
		)
		var walk: float = b.lerp_field(b.sd_walk, p.x, p.y)
		if walk < 1.0 or walk > 17.0 or float(b.lerp_field(b.sd_sea, p.x, p.y)) < 4.0:
			continue
		if float(b.lerp_field(b.sd_pool, p.x, p.y)) < 0.8 or _on_wreck(p):
			continue
		if float(b.lerp_field(b.sd_cliff, p.x, p.y)) < 0.8:
			continue
		var block := _block(p)
		if not _is_cove(block[0], block[1]) or b.call("_near_marker", p.x, p.y, 1.6):
			continue
		var clear: float = b.call("_view_clearance", p.x, p.y)
		var size := rng.randf_range(0.3, 1.0) * clampf(0.35 + clear * 0.2, 0.4, 1.0)
		lists[k % 3].append(b.call("_ground_xf", p.x, p.y, size, rng.randf() * TAU, 0.08))
	for i in range(3):
		b.call("_scatter", holder, "Boulders%d" % i, meshes[i], lists[i], true)


func _boulder_mesh(n: int) -> Mesh:
	## One great block, split, with its splinters round it.
	b.rng.seed = 940 + n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	KIT.rock(st, Vector3(0, 0.34, 0), Vector3(0.95, 0.62, 0.7), BOULDER, b.rng)
	KIT.rock(st, Vector3(0.75, 0.2, 0.5), Vector3(0.5, 0.42, 0.42), BOULDER * 0.9, b.rng)
	for k in range(5):
		var a: float = b.rng.randf() * TAU
		var r: float = b.rng.randf_range(0.12, 0.3)
		var at := Vector3(cos(a) * 1.15, r * 0.4, sin(a) * 1.05)
		KIT.rock(st, at, Vector3(r * 1.2, r * 0.8, r), BOULDER * 1.1, b.rng)
	var mesh := st.commit()
	mesh.surface_set_material(0, b.dresser.clachan_mat())
	return b.save_res(mesh, "mesh_boulder_%d" % n)


func _on_wreck(p: Vector2) -> bool:
	for c in b.z["lair"]["wreck_beds"]:
		if p.distance_to(Vector2(c[0], c[1])) < float(c[2]) + 0.4:
			return true
	return false


func _cliff() -> Array:
	## Ranks of organ pipes: the front ones snapped off short, the back ones
	## carrying the clifftop, with slipped bays so the face never runs even.
	var out := []
	var cave := _cave()
	var top_h := float(b.z["cliff"]["height"])
	for p in _cells(CLIFF_PITCH):
		var d: float = b.lerp_field(b.sd_cliff, p.x, p.y)
		if d < -5.0 or d > 2.6 or float(b.lerp_field(b.sd_walk, p.x, p.y)) < 1.2:
			continue
		if float(b.lerp_field(b.sd_sea, p.x, p.y)) < -2.0:
			continue
		if cave.x < 1e8 and p.distance_to(cave) < 3.3 and d > -2.0:
			continue
		var block := _block(p, 4.6)
		var c: Vector2 = block[0]
		var bay: float = b.noise.get_noise_2d(c.x * 1.5 + 11.0, c.y * 1.5) * 1.9
		var own := rng.randf()
		var back := clampf((1.6 + bay * 1.5 - d) / 3.6, 0.0, 1.0)
		var worn := lerpf(0.55 + 0.4 * float(block[1]) + 0.08 * own, 1.0, back * back)
		var top := lerpf(0.9, top_h, pow(back, 1.35)) * worn
		if d > 1.3 and own < 0.4:
			continue
		# The slope behind the pipes never shows bare between them.
		top = maxf(top, _highest(p) + 0.05)
		out.append(_at(p, top, 0.022, rng.randf_range(0.97, 1.03)))
	return out


## The highest ground under one column, so a steep slope never pokes out above it.
func _highest(p: Vector2) -> float:
	var most := -99.0
	for q: Vector2 in [
		Vector2.ZERO, Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)
	]:
		most = maxf(most, float(b.h_at(p.x + q.x, p.y + q.y)))
	return most


func _cave() -> Vector2:
	for lm in b.z["landmarks"]:
		if lm["kind"] == "sea_cave":
			return Vector2(lm["pos"][0], lm["pos"][1])
	return Vector2(1e9, 1e9)

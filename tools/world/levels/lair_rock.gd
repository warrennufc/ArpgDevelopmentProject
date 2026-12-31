extends RefCounted
## The rock of the Wrack Mother's lair (World & Levels tool, not shipped): uneven
## basalt columns that fit each other (basalt_field.gd). Low broken ones shelve up
## from the walkable floor and down into the sea, and the organ-pipe cliff stands
## behind them. The floor shader (basalt_shelf.gdshader) reads the same field from a
## small picture of where each column stands, so paving and columns are one rock.
## Ballywrack and the Drowned Strand raise their rock with the same steps.
## Reference: the lair concept pack (Fair Head, the Causeway coast). Original work.

const COLUMN_SHADER := preload("res://assets/shaders/world/basalt_column.gdshader")
const FIELD := preload("res://tools/world/levels/basalt_field.gd")
## Metres between columns, about.
const SHELF_PITCH := 0.92
const CLIFF_PITCH := 1.12
## How unlike in width the columns of a cliff are (basalt_field.gd). The shelf's stay
## even: the floor shader draws the same cells and knows nothing of this.
const UNEVEN := 1.2
## Basalt breaks in blocks of a few columns, about this far across, metres.
const BLOCK_SIZE := 3.3
## Share of the blocks beside the route that have fallen out, leaving a cove.
const COVES := 0.2
const KIT := preload("res://tools/world/levels/city_kit.gd")
const SHORE_KIT := preload("res://tools/world/levels/shore_kit.gd")
const BOULDER := Color(0.165, 0.165, 0.16, 0.0)

var b: Object
var rng := RandomNumberGenerator.new()
## Every square metre of the plan that rock stands on, and how high its top is.
var cells := {}


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func build(builder: Object, holder: Node) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 40
	var m := ShaderMaterial.new()
	m.shader = COLUMN_SHADER
	b.save_res(m, "basalt_column_material")
	var solid := _merged(m)
	var shelf: Object = FIELD.new(SHELF_PITCH)
	_shelf(shelf)
	_raise(shelf, holder, solid, "BasaltRock_Shelf")
	var cliff: Object = FIELD.new(CLIFF_PITCH, UNEVEN)
	_cliff(cliff)
	_raise(cliff, holder, solid, "BasaltRock_Cliff")
	_pave(shelf)
	_boulders(holder)
	print("basalt: %d shelf columns, %d cliff columns" % [shelf.count, cliff.count])


## The column material for rock merged into one mesh.
func _merged(m: ShaderMaterial) -> ShaderMaterial:
	var solid := m.duplicate() as ShaderMaterial
	solid.set_shader_parameter("merged", true)
	return b.save_res(solid, "basalt_rock_material")


## Every column of the field inside the zone, as [plan point, grid cell].
func _columns(field: Object) -> Array:
	return field.columns(Vector2(b.bx0 + 1, b.by0 + 1), Vector2(b.bx1 - 1, b.by1 - 1))


## Hands the finished field over to the scene, one mesh per chunk.
func _raise(field: Object, holder: Node, m: Material, id := "BasaltRock") -> void:
	field.finish(
		m,
		func(mesh: Mesh, key: String) -> void:
			var rock := MeshInstance3D.new()
			rock.mesh = b.save_res(mesh, "%s_%s" % [id.replace("Rock", "").to_snake_case(), key])
			b.add(holder, rock, "%s_%s" % [id, key])
	)


## One column, tipped and broken off the way the rest of its block is. Returns how high
## its top came out.
func _stand(field: Object, p: Vector2, cell: Vector2i, top: float, block := []) -> float:
	if block.is_empty():
		block = _block(p)
	if _drop(p) > 0.25:  # or the slope shows through its top
		for q: Vector2 in field.outline(cell):
			top = maxf(top, float(b.h_at(p.x + q.x, p.y - q.y)) + 0.04)
	var foot := top - 0.4
	for q: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		foot = minf(foot, float(b.h_at(p.x + q.x, p.y + q.y)) - 0.25)
	if minf(b.lerp_field(b.sd_pool, p.x, p.y), b.lerp_field(b.sd_sea, p.x, p.y)) < 2.0:
		foot = minf(foot, -0.8)  # never short of the water it stands in
	var slant := Vector2.from_angle(float(block[2]) * TAU) * 0.13 * float(block[1])
	slant += Vector2(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.07, 0.07))
	var lean := Vector2.from_angle(float(block[1]) * 40.0) * 0.045 * float(block[2])
	field.add(cell, top, foot, slant, lean * minf(top - foot, 6.0))
	for q: Vector2 in field.outline(cell):
		cells[Vector2i((p + Vector2(q.x, -q.y) * 0.8).round())] = top
	cells[Vector2i(p.round())] = top
	return top


## True where rock stands, so nothing is planted through it.
func has(x: float, y: float) -> bool:
	return cells.has(Vector2i(Vector2(x, y).round()))


## How high the rock stands here, or far below everything where there is none.
func top_at(x: float, y: float) -> float:
	return cells.get(Vector2i(Vector2(x, y).round()), -1000.0)


## How steeply the ground falls here, metres a metre.
func _drop(p: Vector2) -> float:
	var hx: float = b.h_at(p.x + 1, p.y) - b.h_at(p.x - 1, p.y)
	var hy: float = b.h_at(p.x, p.y + 1) - b.h_at(p.x, p.y - 1)
	return Vector2(hx, hy).length() * 0.5


## Gives the floor shader the field: one texel per column, how far it stands off the
## even grid as a share of the pitch (9 where a column is left out).
func _pave(field: Object) -> void:
	var from := Vector2i(floori(b.bx0 / field.pitch) - 4, floori(-b.by1 / field.row_h) - 4)
	var to := Vector2i(ceili(b.bx1 / field.pitch) + 4, ceili(-b.by0 / field.row_h) + 4)
	var image := Image.create(to.x - from.x, to.y - from.y, false, Image.FORMAT_RGH)
	for j in range(from.y, to.y):
		for i in range(from.x, to.x):
			var at: Vector2 = field.point(i, j)
			var off := Vector2(9, 9)
			if at != FIELD.NONE:
				off = at / field.pitch - Vector2(i + (0.5 if posmod(j, 2) == 1 else 0.0), 0.0)
				off.y -= j * field.row_h / field.pitch
			image.set_pixel(i - from.x, j - from.y, Color(off.x, off.y, 0))
	var floor_m := load("%s/terrain_material.res" % b.out_dir) as ShaderMaterial
	floor_m.set_shader_parameter("columns", ImageTexture.create_from_image(image))
	floor_m.set_shader_parameter("columns_from", from)
	floor_m.set_shader_parameter("pitch", field.pitch)
	b.save_res(floor_m, "terrain_material")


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


func _shelf(field: Object) -> void:
	## Broken rock beside the route, in ledges a few columns across. Toward the
	## camera they stay under the line of sight to the floor behind them; behind
	## the route they climb. Here and there a block has gone and left a cove.
	for column: Array in _columns(field):
		var p: Vector2 = column[0]
		var walk: float = b.lerp_field(b.sd_walk, p.x, p.y)
		var sea: float = b.lerp_field(b.sd_sea, p.x, p.y)
		var pool: float = b.lerp_field(b.sd_pool, p.x, p.y)
		var cliff: float = b.lerp_field(b.sd_cliff, p.x, p.y)
		if pool < 0.9 and sea > 1.0 and _is_gully_side(p):
			# The gully is cut in the same rock: ledges down its sides.
			_stand(field, p, column[1], float(b.h_at(p.x, p.y)) + rng.randf_range(0.0, 0.12))
			continue
		if walk < 0.5 or walk > 19.0 or cliff < 0.6 or sea < -5.0:
			continue
		var ground: float = b.h_at(p.x, p.y)
		if _on_wreck(p):
			if sea < 2.0:  # the bow lies on broken rock down to the surf
				_stand(field, p, column[1], ground + rng.randf_range(0.0, 0.14))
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
			_stand(field, p, column[1], top, block)
			continue
		var floor_y: float = b.lerp_field(b.floor_h, p.x, p.y)
		var clear: float = b.call("_view_clearance", p.x, p.y)
		var most := floor_y + 0.22 + maxf(clear - 0.8, 0.0) * 0.5
		var rise := smoothstep(0.4, 5.0, walk) * step * 1.15
		if clear > 90.0:
			rise += smoothstep(1.0, 6.0, walk) * 1.1 * group
		var high := minf(floor_y + 0.12 + rise, most)
		_stand(field, p, column[1], maxf(high, ground + 0.03), block)


## A steep bank of a channel, clear of any crossing's deck.
func _is_gully_side(p: Vector2) -> bool:
	return _drop(p) > 0.4 and float(b.lerp_field(b.sd_plank, p.x, p.y)) > 0.5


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
	## Blocks the sea has fallen on for a few hundred years: corners gone, a hollow or
	## two, the small ones rolled in round the great one.
	b.rng.seed = 940 + n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	SHORE_KIT.stone(st, Vector3(0, 0.26, 0), Vector3(0.95, 0.62, 0.72), BOULDER, b.rng, 6, 0.22)
	SHORE_KIT.stone(st, Vector3(0.85, 0.14, 0.5), Vector3(0.5, 0.4, 0.42), BOULDER, b.rng, 4, 0.15)
	for k in range(7):
		var a: float = b.rng.randf() * TAU
		var r: float = b.rng.randf_range(0.1, 0.27)
		var at := Vector3(cos(a) * 1.25, r * 0.25, sin(a) * 1.1)
		SHORE_KIT.stone(st, at, Vector3(r * 1.2, r * 0.8, r), BOULDER * 1.1, b.rng, 3)
	var mesh := st.commit()
	mesh.surface_set_material(0, b.dresser.clachan_mat())
	return b.save_res(mesh, "mesh_boulder_%d" % n)


func _on_wreck(p: Vector2) -> bool:
	for c in b.z["lair"]["wreck_beds"]:
		if p.distance_to(Vector2(c[0], c[1])) < float(c[2]) + 0.4:
			return true
	return false


func _cliff(field: Object) -> void:
	## Ranks of organ pipes: the front ones snapped off short, the back ones
	## carrying the clifftop, with slipped bays so the face never runs even.
	var cave := _cave()
	var top_h := float(b.z["cliff"]["height"])
	for column: Array in _columns(field):
		var p: Vector2 = column[0]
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
		_stand(field, p, column[1], top, block)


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

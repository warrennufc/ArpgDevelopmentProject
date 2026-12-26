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
		_face(st, [Vector3.ZERO, d0 * rings[0][0], d1 * rings[0][0]], Vector3.UP, Vector3.UP, 1.0)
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
			_face(st, [quad[0], quad[1], quad[2]], out, n, 0.0)
			_face(st, [quad[0], quad[2], quad[3]], out, n, 0.0)
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	return b.save_res(mesh, id)


func _face(st: SurfaceTool, v: Array, outward: Vector3, n: Vector3, cap: float) -> void:
	# Godot's front faces wind clockwise as seen from the front.
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(outward) > 0.0:
		v = [v[0], v[2], v[1]]
	for p: Vector3 in v:
		st.set_color(Color(cap, 0, 0))
		st.set_normal(n)
		st.add_vertex(p)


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
	## Broken columns beside the route. Toward the camera they stay under the
	## line of sight to the floor behind them; behind the route they climb.
	var out := []
	for p in _cells(HEX_PITCH):
		var walk: float = b.lerp_field(b.sd_walk, p.x, p.y)
		var sea: float = b.lerp_field(b.sd_sea, p.x, p.y)
		var pool: float = b.lerp_field(b.sd_pool, p.x, p.y)
		var cliff: float = b.lerp_field(b.sd_cliff, p.x, p.y)
		if walk < 0.5 or walk > 19.0 or cliff < 0.6 or sea < -5.0:
			continue
		if _on_wreck(p):
			continue
		if pool < 0.5 and sea > 1.0:
			continue  # tide pools and the gully keep their water
		var ground: float = b.h_at(p.x, p.y)
		# Stacks break in groups: broad steps, then a little of each one's own.
		var group: float = b.noise.get_noise_2d(p.x * 3.4 + 50.0, p.y * 3.4) * 0.5 + 0.5
		var step := snappedf(group * 2.6, 0.34) + rng.randf_range(-0.09, 0.14)
		if sea < 0.8:
			# Down into the surf: fewer and lower the further out they stand.
			if rng.randf() > smoothstep(-5.5, -0.4, sea) * 0.85 + 0.05:
				continue
			out.append(_at(p, lerpf(0.75, -0.25, clampf(-sea / 4.0, 0.0, 1.0)) * step, 0.05))
			continue
		var floor_y: float = b.lerp_field(b.floor_h, p.x, p.y)
		var clear: float = b.call("_view_clearance", p.x, p.y)
		var most := floor_y + 0.22 + maxf(clear - 0.8, 0.0) * 0.5
		var rise := smoothstep(0.4, 5.0, walk) * step * 1.15
		if clear > 90.0:
			rise += smoothstep(1.0, 6.0, walk) * 0.9 * group
		var top := minf(floor_y + 0.12 + rise, most)
		out.append(_at(p, maxf(top, ground + 0.03), 0.03))
	return out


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
		var bay: float = b.noise.get_noise_2d(p.x * 1.5 + 11.0, p.y * 1.5) * 1.6
		var own := rng.randf()
		var back := clampf((1.6 + bay * 1.5 - d) / 3.6, 0.0, 1.0)
		var top := lerpf(0.9, top_h, pow(back, 1.35)) * lerpf(0.72 + 0.3 * own, 1.0, back * back)
		if d > 1.3 and own < 0.4:
			continue
		if d < -2.4:
			top = maxf(top, float(b.h_at(p.x, p.y)) + 0.05)
		out.append(_at(p, top, 0.022, rng.randf_range(0.97, 1.03)))
	return out


func _cave() -> Vector2:
	for lm in b.z["landmarks"]:
		if lm["kind"] == "sea_cave":
			return Vector2(lm["pos"][0], lm["pos"][1])
	return Vector2(1e9, 1e9)

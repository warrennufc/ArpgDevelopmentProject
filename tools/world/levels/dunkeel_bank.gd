extends "res://tools/world/levels/dunkeel_piece.gd"
## The far bank before Dunkeel (World & Levels tool, not shipped): what grows where the
## road comes off the mountain, and in odd corners of the ledge.
## References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.


func build(holder: Node, trees: Array) -> void:
	d.set("kit", (d.get("KIT") as GDScript).new(b))
	_growth(holder)
	_trees(holder, trees)


## Dead moor grass standing through the snow on the far bank and in odd corners
## of the ledge: thin bent blades that take the light like the ground does.
func _growth(holder: Node) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 41
	for k in range(30):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.3
		var root := Vector3(cos(a) * r, -0.05, sin(a) * r)
		var tall := rng.randf_range(0.35, 0.8)
		var tip := (
			root + Vector3(0.3 * tall, tall, 0.12 * tall) + Vector3(cos(a), 0, sin(a)) * tall * 0.3
		)
		var side := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.014, 0.026)
		var tone := Color(0.24, 0.17, 0.085).lerp(Color(0.42, 0.33, 0.18), rng.randf())
		# Both faces drawn, both lit from above: a flipped normal turns grass black.
		var foot := [root - side, root + side, tip]
		for k2 in [0, 1, 2, 0, 2, 1]:
			st.set_normal(Vector3.UP)
			st.set_color(tone if k2 == 2 else tone * 0.55)
			st.add_vertex(foot[k2])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.metallic_specular = 0.1
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	b.save_res(mesh, "mesh_dead_grass")
	var spots: Array = []
	for k in range(5200):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var walk: float = b.field_at(b.sd_walk, x, y)
		if walk < 0.6 or walk > 22.0 or float(b.field_at(b.sd_sea, x, y)) < 1.0:
			continue
		var at: Vector2 = d.call("to_ledge", x, y)
		var bank := at.y > 26.0
		if not bank and (at.y < 4.0 or rng.randf() > 0.25):
			continue
		if float(b.noise.get_noise_2d(x * 2.4, y * 2.4)) < (0.02 if bank else 0.12):
			continue
		spots.append(
			b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.15), rng.randf() * 0.7, 0.03)
		)
	b.call("_scatter", holder, "DeadGrass", mesh, spots, false)


## Winter trees on the far bank, where the road comes off the mountain.
func _trees(holder: Node, trees: Array) -> void:
	var tall := {"pine": 9.5, "birch": 7.0, "thorn": 3.2, "rowan": 5.0}
	var made := {}
	rng.seed = 43
	for t in trees:
		var kind: String = t[0]
		if not made.has(kind):
			made[kind] = [d.call("_tree_mesh", kind, 420 + made.size(), tall[kind]), []]
		made[kind][1].append(
			b.call("_ground_xf", t[1], t[2], rng.randf_range(0.8, 1.15), rng.randf() * TAU, 0.2)
		)
	for kind: String in made:
		var pair: Array = made[kind][0]
		b.call("_scatter", holder, kind.capitalize(), pair[0], made[kind][1], true)
		b.call("_scatter", holder, kind.capitalize() + "Crown", pair[1], made[kind][1], false)

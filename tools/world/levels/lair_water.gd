extends "res://tools/world/levels/coast_water.gd"
## The sea round the Wrack Mother's lair (World & Levels tool, not shipped): the
## Act 1 sea and channels, no sand and so no swash film, and the ankle-deep tide
## the hero wades through in the gully, the arena and the flooded vault. Drawn
## surfaces only. Original work.


func build_sea(builder: Object) -> void:
	b = builder
	var holder: Node = b.add(b.zroot, Node3D.new(), "Sea")
	var lvl := float(b.z["sea"]["level"])
	_build_open_sea(holder, lvl)
	_build_apron(holder, lvl)
	for pl in b.z["pools"]:
		_build_channel(holder, pl)
	_build_shallows(holder, lvl)
	_build_mist(holder, lvl)


func _material(id: String, level: float, channel: bool, film: bool) -> ShaderMaterial:
	var m := super(id, level, channel, film)
	if channel:
		# Rock pools and the gully: a thin scum line, not surf.
		m.set_shader_parameter("foam_color", Color(0.27, 0.3, 0.31))
		b.save_res(m, id)
	return m


func _land_mist_at(x: float, y: float) -> Vector2:
	# Thin over the flooded ground, so the arena floor and its water stay clear.
	return super(x, y) * Vector2(0.45, 1.0)


func _build_shallows(holder: Node, lvl: float) -> void:
	## Still water over every low floor, on the terrain's 0.5 m grid. The shader
	## fades it by its depth, so bars of rock stand out of it with a clean edge.
	var m := _material("shallows_material", lvl, true, false)
	m.set_shader_parameter("shallow_color", Color(0.12, 0.15, 0.15))
	m.set_shader_parameter("reflect_strength", 0.95)
	m.set_shader_parameter("sky_color", Color(0.52, 0.6, 0.68))
	# No scum line: it is darker than the shell it lies on, and read as smears.
	m.set_shader_parameter("still", 1.0)
	b.save_res(m, "shallows_material")
	var chunks := {}
	var step := 0.5
	for yi in range(b.by0 * 2, b.by1 * 2):
		for xi in range(b.bx0 * 2, b.bx1 * 2):
			var o := Vector2(xi, yi) * step
			var mid := o + Vector2(0.25, 0.25)
			if float(b.lerp_field(b.sd_walk, mid.x, mid.y)) > 4.0:
				continue
			if float(b.lerp_field(b.sd_pool, mid.x, mid.y)) < 1.2:
				continue  # the sea's own mesh ends 1.5 m inside the shoreline
			if _ground(mid.x, mid.y) > lvl + 0.12:
				continue
			var st := _tool(chunks, o.x, o.y)
			for q: Vector2 in QUAD:
				var v := o + q * step
				var depth := lvl - _ground(v.x, v.y)
				st.set_color(Color(1, 0, 1))
				st.set_uv(Vector2(clampf(-0.12 - depth * 14.0, -3.0, 0.4), 0.0))
				st.set_uv2(v)
				st.set_normal(Vector3.UP)
				st.add_vertex(w3(v.x, v.y, lvl + 0.01))
	_commit(chunks, holder, m, "Shallows")

extends RefCounted
## Open sea and channel water for the Act 1 coast (World & Levels tool, not
## shipped). Called by dress_coast.gd while build_zone.gd builds the zone.
## Original work.

const SEA_SHADER := "res://assets/shaders/world/sea_water.gdshader"
const CHUNK := 40

var b: Object


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func shader() -> Shader:
	return load(SEA_SHADER) as Shader


func build_sea(builder: Object) -> void:
	## One water grid per 40 m chunk over the sea inside the bounds, plus a wide
	## skirt out to the horizon so the camera never sees the end of the world.
	b = builder
	var holder: Node = b.add(b.zroot, Node3D.new(), "Sea")
	var m := ShaderMaterial.new()
	m.shader = load(SEA_SHADER) as Shader
	m.set_shader_parameter("swell_height", 0.16)
	b.save_res(m, "sea_material")
	var lvl := float(b.z["sea"]["level"])
	var step := 2.0
	var chunks := {}
	var y := float(b.by0)
	while y < b.by1:
		var x := float(b.bx0)
		while x < b.bx1:
			var cx := x + step * 0.5
			var cy := y + step * 0.5
			var sd: float = b.field_at(b.sd_sea, cx, cy)
			if sd < 2.5:
				var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
				if not chunks.has(key):
					var nst := SurfaceTool.new()
					nst.begin(Mesh.PRIMITIVE_TRIANGLES)
					chunks[key] = nst
				var st: SurfaceTool = chunks[key]
				var q := [
					Vector2(x, y),
					Vector2(x + step, y),
					Vector2(x + step, y + step),
					Vector2(x, y + step)
				]
				for k in [0, 2, 1, 0, 3, 2]:
					var v: Vector2 = q[k]
					var sdv: float = b.field_at(b.sd_sea, v.x, v.y)
					st.set_color(Color(clampf(1.0 - (-sdv) / 14.0, 0.0, 1.0), 0, 0))
					st.set_normal(Vector3.UP)
					st.add_vertex(w3(v.x, v.y, lvl))
			x += step
		y += step
	for key in chunks:
		var st: SurfaceTool = chunks[key]
		st.index()
		var mesh := st.commit()
		mesh.surface_set_material(0, m)
		b.save_res(mesh, "sea_%d_%d" % [key.x, key.y])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add(holder, mi, "Sea_%d_%d" % [key.x, key.y])
	# Skirt: four big quads round the bounds, open water (shore mask 0).
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := 500.0
	var x0 := float(b.bx0)
	var y0 := float(b.by0)
	var x1 := float(b.bx1)
	var y1 := float(b.by1)
	var rects := [
		Rect2(x0 - far, y0 - far, far, (y1 - y0) + far * 2.0),
		Rect2(x0, y1, (x1 - x0) * 0.6, far),
		Rect2(x0, y0 - far, (x1 - x0) * 0.3, far),
	]
	for r in rects:
		var rc: Rect2 = r
		var q := [
			rc.position,
			rc.position + Vector2(rc.size.x, 0),
			rc.position + rc.size,
			rc.position + Vector2(0, rc.size.y)
		]
		for k in [0, 2, 1, 0, 3, 2]:
			var v: Vector2 = q[k]
			st2.set_color(Color(0, 0, 0))
			st2.set_normal(Vector3.UP)
			st2.add_vertex(w3(v.x, v.y, lvl - 0.05))
	var skirt := st2.commit()
	skirt.surface_set_material(0, m)
	b.save_res(skirt, "sea_skirt")
	var smi := MeshInstance3D.new()
	smi.mesh = skirt
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, smi, "Skirt")

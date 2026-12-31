extends RefCounted
## Open sea, channel water, the swash film on the sand and the sea mist for the
## Act 1 coast (World & Levels tool, not shipped). Called by dress_coast.gd while
## build_zone.gd builds the zone. Drawn surfaces only: layout, collision and
## navmesh are not touched. Original work.

const SEA_SHADER := "res://assets/shaders/world/sea_water.gdshader"
const MIST_SHADER := "res://assets/shaders/world/coast_mist.gdshader"
const CHUNK := 40
## How thick the ground mist lies on dry land; the water has 1.
const LAND_MIST := 0.22
## Draw order of the see-through layers, back to front (rain and smoke are 0).
const PRIORITY := {"sea": -12, "sea_film": -11, "channel": -10, "channel_film": -9, "mist": -4}
const QUAD := [
	Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)
]

var b: Object


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func shader() -> Shader:
	return load(SEA_SHADER) as Shader


func build_sea(builder: Object) -> void:
	b = builder
	var holder: Node = b.add(b.zroot, Node3D.new(), "Sea")
	var lvl := float(b.z["sea"]["level"])
	_build_open_sea(holder, lvl)
	_build_apron(holder, lvl)
	_build_sea_film(holder, lvl)
	for pl in b.z["pools"]:
		_build_channel(holder, pl)
	_build_mist(holder, lvl)


func _material(name: String, level: float, channel: bool, film: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("level", level)
	m.set_shader_parameter("channel", channel)
	m.set_shader_parameter("film", film)
	var kind := "channel" if channel else "sea"
	m.render_priority = PRIORITY[kind + "_film" if film else kind]
	b.save_res(m, name)
	return m


## An inland pool ("reeds" in the layout) has no tide to whip its rim into foam.
func _calm(pl: Dictionary, m: ShaderMaterial) -> ShaderMaterial:
	if pl.get("reeds", false):
		m.set_shader_parameter("still", 1.0)
		b.save_res(m, m.resource_path.get_file().get_basename())
	# "weir" names the crossing whose stakes the tide pours through, falling to the left
	# of the way over it: white water, and the pale ground a hero on the deck stands out on.
	for t: Dictionary in b.z["togher"]:
		if t["name"] == pl.get("weir", ""):
			var line := Vector4(t["from"][0], -t["from"][1], t["to"][0], -t["to"][1])
			m.set_shader_parameter("weir", line)
			b.save_res(m, m.resource_path.get_file().get_basename())
	return m


func _sea_d(x: float, y: float) -> float:
	return float(b.lerp_field(b.sd_sea, x, y))


func _ground(x: float, y: float) -> float:
	## Height on the terrain mesh itself: 1 m quads split from (0, 0) to (1, 1).
	var xi := clampf(floorf(x), b.bx0, b.bx1 - 1)
	var yi := clampf(floorf(y), b.by0, b.by1 - 1)
	var fx := clampf(x - xi, 0.0, 1.0)
	var fy := clampf(y - yi, 0.0, 1.0)
	var h00: float = b.h_at(xi, yi)
	var h10: float = b.h_at(xi + 1.0, yi)
	var h01: float = b.h_at(xi, yi + 1.0)
	var h11: float = b.h_at(xi + 1.0, yi + 1.0)
	if fx > fy:
		return h00 + (h10 - h00) * fx + (h11 - h10) * fy
	return h00 + (h01 - h00) * fy + (h11 - h01) * fx


func _tool(chunks: Dictionary, x: float, y: float) -> SurfaceTool:
	var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
	if not chunks.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		chunks[key] = st
	return chunks[key]


func _commit(chunks: Dictionary, holder: Node, m: Material, prefix: String) -> void:
	for key: Vector2i in chunks:
		var st: SurfaceTool = chunks[key]
		st.index()
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, m)
		b.save_res(mesh, "%s_%d_%d" % [prefix.to_lower(), key.x, key.y])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add(holder, mi, "%s_%d_%d" % [prefix, key.x, key.y])


# --- the sea ------------------------------------------------------------------


func _build_open_sea(holder: Node, lvl: float) -> void:
	## A 1 m water grid (fine enough for the breakers to lift it) in 40 m chunks,
	## plus a wide skirt so the camera never sees the end of the world.
	var m := _material("sea_material", lvl, false, false)
	var chunks := {}
	for y in range(b.by0, b.by1):
		for x in range(b.bx0, b.bx1):
			if _sea_d(x + 0.5, y + 0.5) > 1.5:
				continue
			var st := _tool(chunks, x, y)
			for q: Vector2 in QUAD:
				var v := q + Vector2(x, y)
				st.set_uv(Vector2(_sea_d(v.x, v.y), 0.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(w3(v.x, v.y, lvl))
	_commit(chunks, holder, m, "Sea")
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := 500.0
	var x0 := float(b.bx0)
	var y0 := float(b.by0)
	var x1 := float(b.bx1)
	var y1 := float(b.by1)
	var rects: Array[Rect2] = [
		Rect2(x0 - far, y0 - far, far, (y1 - y0) + far * 2.0),
		Rect2(x1, y0 - far, far, (y1 - y0) + far * 2.0),
		Rect2(x0, y1, x1 - x0, far),
		Rect2(x0, y0 - far, x1 - x0, far),
	]
	for rc in rects:
		for q: Vector2 in QUAD:
			var v := rc.position + rc.size * q
			st2.set_uv(Vector2(-60.0, 0.0))
			st2.set_normal(Vector3.UP)
			st2.add_vertex(w3(v.x, v.y, lvl - 0.05))
	var skirt := st2.commit()
	skirt.surface_set_material(0, m)
	b.save_res(skirt, "sea_skirt")
	var smi := MeshInstance3D.new()
	smi.mesh = skirt
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, smi, "Skirt")


func _build_apron(holder: Node, lvl: float) -> void:
	## Carries the ground on past the zone's bounds wherever its rim is land, so a
	## camera near the rim sees more dune and never the end of the world.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reach := 50.0
	var x0: int = b.bx0
	var y0: int = b.by0
	var x1: int = b.bx1
	var y1: int = b.by1
	# Each side: first corner, step along it (terrain on its left), length, way out.
	var sides := [
		[Vector2(x0, y0), Vector2(1, 0), x1 - x0, Vector2(0, -1)],
		[Vector2(x1, y0), Vector2(0, 1), y1 - y0, Vector2(1, 0)],
		[Vector2(x1, y1), Vector2(-1, 0), x1 - x0, Vector2(0, 1)],
		[Vector2(x0, y1), Vector2(0, -1), y1 - y0, Vector2(-1, 0)],
	]
	for side: Array in sides:
		var along: Vector2 = side[1]
		var out: Vector2 = side[3]
		var count: int = side[2]
		for k in range(count):
			var a: Vector2 = side[0] + along * k
			var c := a + along
			if minf(b.h_at(a.x, a.y), b.h_at(c.x, c.y)) < lvl:
				continue
			# Corners fan out so two neighbouring sides meet.
			var fan_a := along * (-reach if k == 0 else 0.0)
			var fan_c := along * (reach if k == count - 1 else 0.0)
			var rim := [a, a + out * reach + fan_a, c + out * reach + fan_c, c]
			for i: int in [0, 2, 1, 0, 3, 2]:
				var v: Vector2 = rim[i]
				var foot := a if i < 2 else c
				st.set_color(b.dresser.terrain_color(b, int(foot.x), int(foot.y)))
				st.set_normal(Vector3.UP)
				st.add_vertex(w3(v.x, v.y, b.h_at(foot.x, foot.y)))
	st.index()
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(0, load("%s/terrain_material.res" % b.out_dir))
	b.save_res(mesh, "land_apron")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, "LandApron")


func _build_sea_film(holder: Node, lvl: float) -> void:
	## A skin over the beach, on the terrain's own triangles, that carries the
	## swash and the wet sheen. COLOR.b lets it climb: 1 on low flat sand, 0 on
	## dune faces.
	var m := _material("sea_film_material", lvl, false, true)
	var chunks := {}
	for y in range(b.by0, b.by1):
		for x in range(b.bx0, b.bx1):
			var d := _sea_d(x + 0.5, y + 0.5)
			if d < -2.5 or d > 11.0:
				continue
			var st := _tool(chunks, x, y)
			for q: Vector2 in QUAD:
				var v := q + Vector2(x, y)
				var h: float = b.h_at(v.x, v.y)
				var climb := 1.0 - smoothstep(0.55, 1.0, _sill(v) - lvl)
				st.set_color(Color(0, 0, climb))
				st.set_uv(Vector2(_sea_d(v.x, v.y), 0.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(w3(v.x, v.y, h + 0.02))
	_commit(chunks, holder, m, "SeaFilm")


func _sill(p: Vector2) -> float:
	## The highest ground between a point and the sea: what the swash must top.
	var top: float = b.h_at(p.x, p.y)
	for k in range(24):
		var d := _sea_d(p.x, p.y)
		if d < -0.5:
			break
		var down := Vector2(
			_sea_d(p.x - 0.5, p.y) - _sea_d(p.x + 0.5, p.y),
			_sea_d(p.x, p.y - 0.5) - _sea_d(p.x, p.y + 0.5)
		)
		if down.length() < 0.01:
			break
		p += down.normalized() * 0.5
		top = maxf(top, b.h_at(p.x, p.y))
	return top


# --- the channels -------------------------------------------------------------


func _stream(circles: Array, p: Vector2) -> Vector3:
	## The channel as one smooth ribbon through its circles, not their scalloped
	## union: signed distance to its edge, metres along it, metres across it.
	var best := Vector3(1e9, 0, 0)
	var run := 0.0
	if circles.size() == 1:
		var off1 := p - Vector2(circles[0][0], circles[0][1])
		return Vector3(off1.length() - float(circles[0][2]), off1.x, off1.y)
	for k in range(circles.size() - 1):
		var a := Vector2(circles[k][0], circles[k][1])
		var c := Vector2(circles[k + 1][0], circles[k + 1][1])
		var ab := c - a
		var u := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var off := p - (a + ab * u)
		var d := off.length() - lerpf(circles[k][2], circles[k + 1][2], u)
		if d < best.x:
			best = Vector3(d, run + ab.length() * u, ab.normalized().cross(off))
		run += ab.length()
	return best


func _open(circles: Array, p: Vector2, lvl: float) -> float:
	## 1 where the ground runs down to the channel without a bank between, so no
	## scrap of water shows in a hollow behind the bank.
	var here := _ground(p.x, p.y)
	var top := here
	var d := _stream(circles, p).x
	for k in range(12):
		var away := Vector2(
			_stream(circles, p + Vector2(0.3, 0)).x - _stream(circles, p - Vector2(0.3, 0)).x,
			_stream(circles, p + Vector2(0, 0.3)).x - _stream(circles, p - Vector2(0, 0.3)).x
		)
		if away.length() < 0.01 or d < -1.5:
			break
		p -= away.normalized() * 0.4
		d -= 0.4
		top = maxf(top, _ground(p.x, p.y))
	var lip := top - maxf(here, lvl)
	return (1.0 - smoothstep(0.45, 0.8, top - lvl)) * (1.0 - smoothstep(0.05, 0.2, lip))


func _build_channel(holder: Node, pl: Dictionary) -> void:
	## Replaces the shared builder's pool mesh: the same water, with smooth shore
	## distances and stream coordinates, and a film over the ragged bank foot.
	var node := b.zroot.get_node_or_null("Water/Pool_%s" % pl["name"]) as MeshInstance3D
	if node == null:
		return
	var lvl: float = b.pool_water_y(pl)
	var circles: Array = pl["circles"]
	var box := Rect2(circles[0][0], circles[0][1], 0, 0)
	for c: Array in circles:
		var r: float = c[2] + 3.0
		box = box.merge(Rect2(c[0] - r, c[1] - r, r * 2.0, r * 2.0))
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	var film := SurfaceTool.new()
	film.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 0.5
	for yi in range(floori(box.position.y) * 2, ceili(box.end.y) * 2):
		for xi in range(floori(box.position.x) * 2, ceili(box.end.x) * 2):
			var o := Vector2(xi, yi) * step
			var mid := _stream(circles, o + Vector2(0.25, 0.25))
			if mid.x > 2.2:
				continue
			var dry := _ground(o.x + 0.25, o.y + 0.25) > lvl - 0.5
			for q: Vector2 in QUAD:
				var v := o + q * step
				var s := _stream(circles, v)
				# The mouth fades out over the sea, which lies a little lower.
				var fade := smoothstep(-4.0, -0.5, _sea_d(v.x, v.y))
				var ground := _ground(v.x, v.y)
				var open := _open(circles, v, lvl)
				if ground < lvl:
					fade *= open
				for st: SurfaceTool in [water, film]:
					if st == film and not dry:
						continue
					st.set_color(Color(fade, 0, open))
					st.set_uv(Vector2(s.x, 0.0))
					st.set_uv2(Vector2(s.y, s.z))
					st.set_normal(Vector3.UP)
					var h := lvl if st == water else ground + 0.02
					st.add_vertex(w3(v.x, v.y, h))
	water.index()
	var mesh := water.commit()
	if mesh.get_surface_count() == 0:
		return
	mesh.surface_set_material(
		0, _calm(pl, _material("water_%s_material" % pl["name"], lvl, true, false))
	)
	b.save_res(mesh, "water_%s" % pl["name"])
	node.mesh = mesh
	film.index()
	var fmesh := film.commit()
	if fmesh.get_surface_count() == 0:
		return
	fmesh.surface_set_material(
		0, _calm(pl, _material("film_%s_material" % pl["name"], lvl, true, true))
	)
	b.save_res(fmesh, "film_%s" % pl["name"])
	var mi := MeshInstance3D.new()
	mi.mesh = fmesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, "Film_%s" % pl["name"])


# --- mist ---------------------------------------------------------------------


func _build_mist(holder: Node, lvl: float) -> void:
	## Two drifting sheets of low mist over the sea and the channels, thinning a
	## few metres inland, and one thin sheet over level walked land. They fade
	## where they meet the ground, so no edge shows.
	var m := ShaderMaterial.new()
	m.shader = load(MIST_SHADER) as Shader
	m.render_priority = PRIORITY["mist"]
	b.save_res(m, "mist_sheet_material")
	var chunks := {}
	var step := 2
	for layer in range(3):
		var land := layer == 2
		for y in range(b.by0, b.by1, step):
			for x in range(b.bx0, b.bx1, step):
				var c := _mist_at(x + 1.0, y + 1.0, lvl)
				if land:
					c = _land_mist_at(x + 1.0, y + 1.0)
				if c.x <= 0.0:
					continue
				var st := _tool(chunks, x, y)
				for q: Vector2 in QUAD:
					var v := q * step + Vector2(x, y)
					var a := _land_mist_at(v.x, v.y) if land else _mist_at(v.x, v.y, lvl)
					st.set_color(Color(a.x, 0.5 if land else float(layer), 0))
					st.set_normal(Vector3.UP)
					st.add_vertex(w3(v.x, v.y, a.y + (0.9 if land else 0.9 + layer * 0.7)))
	_commit(chunks, holder, m, "MistSheet")


func _land_mist_at(x: float, y: float) -> Vector2:
	## Thin ground mist on level walked land only: on a bank the sheet would fold
	## and show its facets. Water has its own sheets.
	var lo := 1e9
	var hi := -1e9
	for o: Vector2 in [
		Vector2(-3, -3), Vector2(3, -3), Vector2(3, 3), Vector2(-3, 3), Vector2.ZERO
	]:
		var h := _ground(x + o.x, y + o.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	var a := 1.0 - smoothstep(0.35, 0.9, hi - lo)
	a *= 1.0 - smoothstep(-1.0, 3.0, float(b.lerp_field(b.sd_walk, x, y)))
	a *= (
		smoothstep(2.0, 8.0, _sea_d(x, y))
		* smoothstep(1.5, 5.0, float(b.lerp_field(b.sd_pool, x, y)))
	)
	return Vector2(a * LAND_MIST, _ground(x, y))


func _mist_at(x: float, y: float, sea_level: float) -> Vector2:
	## How thick the mist lies here (0 to 1) and the water level it lies on.
	var sea := 1.0 - smoothstep(-3.0, 9.0, _sea_d(x, y))
	var out := Vector2(sea, sea_level)
	for pl in b.z["pools"]:
		var d := _stream(pl["circles"], Vector2(x, y)).x
		var a := (1.0 - smoothstep(-2.0, 5.0, d)) * 0.6
		if a > out.x:
			out = Vector2(a, lerpf(b.pool_water_y(pl), sea_level, sea))
	return Vector2(out.x * _clear_of_hulls(x, y), out.y)


func _clear_of_hulls(x: float, y: float) -> float:
	## A sheet that crosses an open hull is cut off by her planks and reads as milk
	## standing in the boat, so it thins away over the galley.
	var clear := 1.0
	for lm in b.z.get("landmarks", []):
		if String(lm["kind"]) == "galley_wreck":
			var off := Vector2(x - lm["pos"][0], y - lm["pos"][1])
			off = off.rotated(-deg_to_rad(90.0 - float(lm["yaw"])))
			clear *= smoothstep(0.9, 1.5, Vector2(off.x / 9.0, off.y / 3.2).length())
	return clear

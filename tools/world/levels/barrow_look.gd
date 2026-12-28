extends RefCounted
## What fills Barrowdeep's floors and edges (World & Levels tool, not shipped):
## the cairn's rounded stones, limestone pavement that fits like broken ice,
## flowstone down the cave walls, rimstone pools, roosts, duckboards over the wet
## ground and the things the hold and the Lamplighters left lying. Called by
## dress_barrow.gd; its data is the layout's "cave" object.
##
## References: the Barrowdeep concept pack (PR 129), the Burren (clints and
## grikes), Dunmore Cave and Aillwee (flowstone, rimstone, roosts). Original work.

const LIMESTONE := Color(0.4, 0.4, 0.385)
const LIMESTONE_DARK := Color(0.23, 0.23, 0.235)
const CALCITE := Color(0.46, 0.41, 0.33)
const OAK := Color(0.27, 0.24, 0.2)
const DARK_OAK := Color(0.13, 0.11, 0.095)
const STRAW := Color(0.4, 0.33, 0.2)
const IRON := Color(0.17, 0.15, 0.145)
const CLAY_POT := Color(0.33, 0.22, 0.16)
const GUANO := Color(0.075, 0.06, 0.05)
## Navmesh hole round each solid kind of litter (the layout script reads the same).
const SOLID := {"cask": 0.42, "jars": 0.55, "crates": 0.75}

var d: Object  # the dresser
var b: Object
var bk: RefCounted
var rng := RandomNumberGenerator.new()


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b
	bk = dresser.bk


func _ground(x: float, y: float) -> Vector3:
	return d.w3(x, y, float(b.h_at(x, y)))


func _tube(st: SurfaceTool, pts: Array, radii: Array, col: Color, sides := 6) -> void:
	b.call("_tube", st, pts, radii, col * 0.8, col, sides)


func boulder(
	st: SurfaceTool, c: Vector3, r: Vector3, col: Color, top := Color.BLACK, sides := 8
) -> void:
	## A worn stone: a sphere cut by a few planes, so it has broad rubbed faces and
	## soft edges instead of the corners of a quarried block.
	var planes := []
	for k in range(7):
		var a := rng.randf() * TAU
		var up := rng.randf_range(-0.4, 1.0)
		var flat := sqrt(maxf(1.0 - up * up, 0.0))
		planes.append([Vector3(cos(a) * flat, up, sin(a) * flat), rng.randf_range(0.58, 0.88)])
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	var rows := []
	for i in range(5):
		var lat := lerpf(-0.7, PI * 0.5, i / 4.0)
		var row := []
		for j in range(sides + 1):
			var a := TAU * (j % sides) / sides
			var v := Vector3(cos(lat) * cos(a), sin(lat), cos(lat) * sin(a))
			for p in planes:
				var over := v.dot(p[0]) - float(p[1])
				if over > 0.0:
					v -= (p[0] as Vector3) * over
			row.append(v)
		rows.append(row)
	st.set_smooth_group(0)
	for i in range(4):
		for j in range(sides):
			for q in [[i, j], [i + 1, j + 1], [i + 1, j], [i, j], [i, j + 1], [i + 1, j + 1]]:
				var v: Vector3 = rows[q[0]][q[1]]
				var shade := 0.6 + 0.45 * smoothstep(-0.6, 0.7, v.y)
				var f := col * Color(shade, shade, shade)
				if top != Color.BLACK:
					f = f.lerp(top, smoothstep(0.55, 0.85, v.y))
				st.set_color(f)
				st.add_vertex(c + turn * (v * r))


# --- the spur -----------------------------------------------------------------


func split_stone(
	st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, top: Color, shade: SurfaceTool
) -> void:
	## A field-gathered slab, broken, never rolled: an uneven five- to seven-sided
	## outline, one waist and a smaller slanted top. 23 to 33 triangles, flat shaded.
	## `shade` gets its waist alone, which casts the same shadow for a tenth of that.
	var n := rng.randi_range(5, 7)
	var rows := [[], [], []]
	var slant := Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
	var off := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
	for k in range(n):
		var a := TAU * (k + rng.randf_range(-0.28, 0.28)) / n
		var v := Vector2(cos(a), sin(a)) * rng.randf_range(0.42, 0.56)
		var t := v * rng.randf_range(0.62, 0.86) + off
		rows[0].append(xf * (Vector3(v.x * 0.72, -0.5, v.y * 0.72) * size))
		rows[1].append(xf * (Vector3(v.x, rng.randf_range(-0.05, 0.12), v.y) * size))
		rows[2].append(xf * (Vector3(t.x, 0.46 + t.dot(slant), t.y) * size))
	st.set_smooth_group(-1)
	for k in range(n):
		var k2 := (k + 1) % n
		for r in range(2):
			var dark := (0.42 if r == 0 else 0.8) * rng.randf_range(0.8, 1.2)
			st.set_color(col * Color(dark, dark, dark))
			for v in [
				rows[r][k],
				rows[r][k2],
				rows[r + 1][k2],
				rows[r][k],
				rows[r + 1][k2],
				rows[r + 1][k]
			]:
				st.add_vertex(v)
	st.set_color(top)
	for k in range(1, n - 1):
		for v in [rows[2][0], rows[2][k], rows[2][k + 1]]:
			st.add_vertex(v)
		for v in [rows[1][0], rows[1][k], rows[1][k + 1]]:
			shade.add_vertex(v)


func cairn_stones(holder: Node) -> void:
	## The great cairn's skin: angular split stones tipped every way they were thrown,
	## dark between, lichen and old snow on the faces that look up (packs 01 and 02).
	var meshes := []
	var shades := []
	var plain: StandardMaterial3D = b.mat("cairn_shade", Color.BLACK)
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in range(4):
		var st: SurfaceTool = d._tool()
		var shade: SurfaceTool = d._tool()
		rng.seed = 3500 + k
		for j in range(7):
			var a := TAU * j / 6.0 + rng.randf() * 0.7
			var out := 0.0 if j == 0 else rng.randf_range(0.42, 0.72)
			var size := Vector3(0.95, 0.42, 0.58) * rng.randf_range(0.55, 1.15)
			var tip := Basis.from_euler(
				Vector3(rng.randfn() * 0.38, rng.randf() * TAU, rng.randfn() * 0.38)
			)
			var tone := LIMESTONE_DARK.lerp(LIMESTONE, pow(rng.randf(), 1.3)) * 0.95
			var face := tone.lerp(Color(0.47, 0.47, 0.42), rng.randf_range(0.25, 0.8))
			var at := Vector3(cos(a) * out, rng.randf_range(0.0, 0.16), sin(a) * out)
			split_stone(st, Transform3D(tip, at), size, tone, face, shade)
		meshes.append(b.call("_finish", st, d._dry_rock(), "mesh_cairn_stones_%d" % k))
		shades.append(b.call("_finish", shade, plain, "mesh_cairn_shade_%d" % k))
	var xs := [[], [], [], []]
	rng.seed = 3510
	for m in b.z["mounds"]:
		var r := float(m[2])
		for k in range(int(PI * r * r * 1.75)):
			var a := rng.randf() * TAU
			var out := sqrt(rng.randf()) * (r + 0.4)
			var x: float = m[0] + cos(a) * out
			var y: float = m[1] + sin(a) * out
			if float(b.lerp_field(b.sd_walk, x, y)) < 0.75:
				continue
			var t: Transform3D = b.call(
				"_ground_xf", x, y, rng.randf_range(0.75, 1.3), rng.randf() * TAU, 0.05
			)
			xs[rng.randi_range(0, 3)].append(t)
	for k in range(4):
		b.call("_scatter", holder, "CairnStones%d" % k, meshes[k], xs[k], false)
		b.call("_scatter", holder, "CairnShade%d" % k, shades[k], xs[k], true)
	for n in holder.get_children():
		if String(n.name).begins_with("CairnShade"):
			(n as GeometryInstance3D).cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			)


func pavement(holder: Node) -> void:
	## Clints: every slab is the ground nearest one point, cut back a hand from its
	## neighbours, so the joints meet and wander the way split bedrock does.
	var tiles := {}
	rng.seed = 3610
	var count := 0
	for e in b.z["pavement"]:
		var c := Vector2(e[0], e[1])
		var reach := Vector2(e[2], e[3])
		var turn := 0.35
		var cell := Vector2(1.75, 1.15)
		var n := int(ceil(reach.x * 1.4 / cell.y))
		var seeds := {}
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var jit := Vector2(rng.randf_range(-0.42, 0.42), rng.randf_range(-0.4, 0.4))
				var at := (Vector2(i + 0.5 * (j % 2), j) + jit) * cell
				seeds[Vector2i(i, j)] = c + at.rotated(turn)
		for key in seeds:
			var p: Vector2 = seeds[key]
			var q := (p - c) / reach
			var patch: float = b.noise.get_noise_2d(p.x * 1.9, p.y * 1.9 + 200.0)
			if q.length() > 1.0 + patch * 0.6 or patch < -0.12:
				continue
			if float(b.lerp_field(b.road, p.x, p.y)) > 0.5 or d._near_landmark(p.x, p.y, 0.7):
				continue
			var poly := _cell_of(key, seeds, rng.randf_range(0.03, 0.09))
			if poly.size() < 3:
				continue
			var tile := Vector2i((p / 20.0).floor())
			if not tiles.has(tile):
				tiles[tile] = d._tool()
			_clint(tiles[tile], p, poly)
			count += 1
	for tile in tiles:
		var id := "pavement_%d_%d" % [tile.x, tile.y]
		d._part(holder, tiles[tile], d._dry_rock(), id, id.capitalize().replace(" ", "_"))
	print("pavement: %d clints" % count)


func _cell_of(key: Vector2i, seeds: Dictionary, grike: float) -> PackedVector2Array:
	var p: Vector2 = seeds[key]
	var poly := PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)])
	for j in range(-2, 3):
		for i in range(-2, 3):
			var other: Variant = seeds.get(key + Vector2i(i, j))
			if other == null or (i == 0 and j == 0):
				continue
			var to: Vector2 = (other as Vector2) - p
			var normal := to.normalized()
			poly = _cut(poly, normal, to.length() * 0.5 - grike)
	return poly


func _cut(poly: PackedVector2Array, normal: Vector2, reach: float) -> PackedVector2Array:
	## The part of a convex outline within `reach` of the origin along `normal`.
	var out := PackedVector2Array()
	for k in range(poly.size()):
		var a := poly[k]
		var c := poly[(k + 1) % poly.size()]
		var da := a.dot(normal) - reach
		var dc := c.dot(normal) - reach
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and dc > 0.0) or (da > 0.0 and dc < 0.0):
			out.append(a.lerp(c, da / (da - dc)))
	return out


func _clint(st: SurfaceTool, p: Vector2, poly: PackedVector2Array) -> void:
	var tone := LIMESTONE.lerp(LIMESTONE_DARK, rng.randf_range(0.1, 0.75))
	var lichen := tone.lerp(Color(0.44, 0.45, 0.38), rng.randf_range(0.0, 0.5))
	var tilt := Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05))
	var top := rng.randf_range(0.03, 0.15)
	# Rain rounds the corners: halve each one before raising the slab.
	var ring := PackedVector2Array()
	for k in range(poly.size()):
		var a := poly[k]
		var c := poly[(k + 1) % poly.size()]
		var round_off := rng.randf_range(0.12, 0.26)
		ring.append(a.lerp(c, round_off))
		ring.append(a.lerp(c, 1.0 - round_off))
	var rows := []
	for q in [[1.0, -0.3, 0.42], [1.0, top - 0.07, 0.75], [0.93, top - 0.015, 1.05]]:
		var row := []
		for v in ring:
			var at := p + v * float(q[0])
			var h: float = float(b.h_at(at.x, at.y)) + float(q[1]) + v.dot(tilt)
			row.append([d.w3(at.x, at.y, h), tone * float(q[2])])
		rows.append(row)
	st.set_smooth_group(0)
	var hub: Vector3 = d.w3(p.x, p.y, float(b.h_at(p.x, p.y)) + top + 0.01)
	for k in range(ring.size()):
		var k2 := (k + 1) % ring.size()
		for r in range(2):
			var lo: Array = rows[r]
			var hi: Array = rows[r + 1]
			for v in [lo[k], lo[k2], hi[k2], lo[k], hi[k2], hi[k]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
		for v in [rows[2][k], rows[2][k2], [hub, lichen]]:
			st.set_color(v[1])
			st.add_vertex(v[0])


func hill_edge(holder: Node) -> void:
	## Where the turf runs out against the cut rock: a broken lip of slabs and
	## fieldstones, so the ground never ends in a saw-toothed line.
	var meshes := []
	for k in range(3):
		var st: SurfaceTool = d._tool()
		rng.seed = 3800 + k
		for j in range(4):
			var a := TAU * j / 4.0 + rng.randf()
			var size := Vector3(0.5, 0.22, 0.38) * rng.randf_range(0.6, 1.4)
			var tone := LIMESTONE_DARK.lerp(LIMESTONE, rng.randf() * 0.5) * 0.8
			boulder(st, Vector3(cos(a), 0.08, sin(a)) * rng.randf_range(0.1, 0.6), size, tone)
		meshes.append(b.call("_finish", st, d._dry_rock(), "mesh_hill_edge_%d" % k))
	var xs := [[], [], []]
	rng.seed = 3810
	for k in range(60000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var over: float = b.rock_over(x, y)
		var s: float = b.lerp_field(b.sd_walk, x, y)
		if over < 0.12 or over > 0.85 or s < 0.9 or s > 16.0:
			continue
		if rng.randf() < 0.45:
			var size := rng.randf_range(0.6, 1.25)
			if float(b.call("_view_clearance", x, y)) < 4.0:
				size = minf(size, 0.7)
			xs[rng.randi_range(0, 2)].append(
				b.call("_ground_xf", x, y, size, rng.randf() * TAU, 0.04)
			)
	for k in range(3):
		b.call("_scatter", holder, "HillEdge%d" % k, meshes[k], xs[k], true)


# --- the caves ----------------------------------------------------------------


func flowstone(holder: Node) -> void:
	## Pale stone that has run down the far walls for ten thousand years: fluted
	## bosses that spread into an apron at the foot (Aillwee, Dunmore).
	rng.seed = 3820
	var tiles := {}
	var count := 0
	for chain in bk.wall_chains(0.15):
		var since := 6.0
		var next := 8.0
		for p in chain:
			since += bk.WALL_STEP
			if since < next or p.y < 186.0:
				continue
			var out: Vector2 = bk.outward(p)
			var tall: float = bk.wall_top(p, out)
			if tall < 3.4 or d._near_landmark(p.x, p.y, 2.0) or d._off_walked(p.x, p.y) < 2.2:
				continue
			since = 0.0
			next = rng.randf_range(7.0, 15.0)
			var tile := Vector2i((p / 40.0).floor())
			if not tiles.has(tile):
				tiles[tile] = d._tool()
			_cascade(
				tiles[tile], p, out, rng.randf_range(1.1, 2.4), tall * rng.randf_range(0.65, 0.95)
			)
			count += 1
	for tile in tiles:
		var id := "flowstone_%d_%d" % [tile.x, tile.y]
		d._part(holder, tiles[tile], d._cave_rock(), id, id.capitalize().replace(" ", "_"))
	print("flowstone: %d cascades" % count)


func _cascade(st: SurfaceTool, p: Vector2, out: Vector2, w: float, tall: float) -> void:
	var side := Vector2(-out.y, out.x)
	var foot := p - out * 0.5
	var base: float = float(b.h_at(foot.x, foot.y)) - 0.12
	var phase := rng.randf() * TAU
	var flutes := rng.randi_range(7, 11)
	var rows := []
	for i in range(13):
		var t := i / 12.0
		# An apron, then a body that steps in over each older flow.
		var spread := lerpf(1.0, 0.42, pow(t, 0.65)) + 0.28 * pow(1.0 - t, 6.0)
		spread += 0.05 * sin(t * tall * 4.2 + phase)
		var row := []
		for j in range(19):
			var a := lerpf(-1.75, 1.75, j / 18.0)
			var flute := 0.09 * sin(a * flutes + phase + 0.6 * sin(t * 5.0))
			var r := spread + flute * smoothstep(0.0, 0.25, t)
			var q := p + out * (0.75 - cos(a) * r * 1.15) + side * sin(a) * r * w * 0.5
			var wet := 0.62 + 0.38 * smoothstep(-0.06, 0.06, flute)
			var tone := CALCITE.lerp(LIMESTONE, 0.25 + 0.3 * sin(phase * 7.0))
			var up := lerpf(0.72, 1.0, smoothstep(0.0, 0.3, t)) * (1.0 - 0.6 * pow(t, 5.0))
			var k := wet * up
			row.append([d.w3(q.x, q.y, base + t * tall), tone * Color(k, k, k)])
		rows.append(row)
	# Close the top against the wall, or it reads as an open flask from above.
	var crown := p + out * 0.75
	var last := []
	for j in range(19):
		last.append([d.w3(crown.x, crown.y, base + tall + 0.12), LIMESTONE_DARK * 0.4])
	rows.append(last)
	st.set_smooth_group(0)
	for i in range(13):
		for j in range(18):
			var quad := [
				rows[i][j],
				rows[i + 1][j + 1],
				rows[i + 1][j],
				rows[i][j],
				rows[i][j + 1],
				rows[i + 1][j + 1]
			]
			for v in quad:
				st.set_color(v[1])
				st.add_vertex(v[0])


func gours(holder: Node) -> void:
	## Rimstone: a crust of calcite holding pans of still water behind thin shared
	## lips. The highest lip is a hand high: low enough to walk over.
	var stone: SurfaceTool = d._tool()
	var water: SurfaceTool = d._tool()
	rng.seed = 3830
	for g in b.z["cave"]["gours"]:
		var c := Vector2(g[0], g[1])
		var reach := float(g[2])
		var cell := reach * 0.62
		var seeds := {}
		for j in range(-3, 4):
			for i in range(-3, 4):
				var jit := Vector2(rng.randf_range(-0.38, 0.38), rng.randf_range(-0.38, 0.38))
				seeds[Vector2i(i, j)] = c + (Vector2(i + 0.5 * absi(j % 2), j) + jit) * cell
		for key in seeds:
			var p: Vector2 = seeds[key]
			if p.distance_to(c) > reach or float(b.lerp_field(b.sd_walk, p.x, p.y)) > -0.3:
				continue
			var poly := _cell_of(key, seeds, 0.0)
			var level: float = b.h_at(p.x, p.y)
			for v in poly:
				level = maxf(level, float(b.h_at(p.x + v.x * 0.8, p.y + v.y * 0.8)))
			_pan(stone, water, p, poly, level + 0.045)
	d._part(holder, stone, d._cave_rock(), "gour_lips", "GourLips")
	var pans: MeshInstance3D = d._part(holder, water, _pan_water(), "gour_water", "GourWater")
	pans.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pan_water() -> Material:
	## Still water a hand deep over pale stone: the bed shows through at the lip and
	## the lamp lies on it. As black as the lake it read as a hole (QA on PR 198).
	if b.mats.has("barrow_pan_water"):
		return b.mats["barrow_pan_water"]
	var m := ShaderMaterial.new()
	m.resource_name = "barrow_pan_water"
	m.shader = load("res://assets/shaders/world/moor_water.gdshader") as Shader
	m.set_shader_parameter("deep_color", Color(0.085, 0.14, 0.15))
	m.set_shader_parameter("shallow_color", Color(0.5, 0.47, 0.36))
	m.set_shader_parameter("sky_sheen", Color(0.2, 0.3, 0.38))
	m.set_shader_parameter("sheen_strength", 0.07)
	m.set_shader_parameter("ripple_strength", 0.05)
	m.set_shader_parameter("water_roughness", 0.24)
	b.mats["barrow_pan_water"] = m
	return m


func _pan(
	stone: SurfaceTool, water: SurfaceTool, p: Vector2, poly: PackedVector2Array, level: float
) -> void:
	# A closed curve through the cell's sides: rimstone has no corners.
	var ring := PackedVector2Array()
	var n := poly.size()
	for k in range(n):
		var a := (poly[k] + poly[(k + 1) % n]) * 0.5
		var c := (poly[(k + 1) % n] + poly[(k + 2) % n]) * 0.5
		for i in range(6):
			var t := i / 6.0
			var on := a.lerp(poly[(k + 1) % n], t).lerp(poly[(k + 1) % n].lerp(c, t), t)
			ring.append(on * (1.0 + 0.035 * sin(k * 2.1 + i * 1.7)))
	var rows := []
	# Spread foot, outer face, lip, inner face, waterline: [scale, rise, shade].
	for q in [[1.3, -0.2, 0.42], [1.07, -0.03, 0.8], [0.96, 0.0, 1.15], [0.88, -0.03, 0.5]]:
		var row := []
		for v in ring:
			var at := p + v * float(q[0])
			var grain: float = 0.8 + 0.4 * float(b.noise2.get_noise_2d(at.x * 9.0, at.y * 9.0))
			var h := level + float(q[1])
			if q[0] > 1.2:
				h = minf(h, float(b.h_at(at.x, at.y)) - 0.02)
			row.append([d.w3(at.x, at.y, h), CALCITE * float(q[2]) * grain])
		rows.append(row)
	stone.set_smooth_group(0)
	var hub: Vector3 = d.w3(p.x, p.y, level - 0.02)
	for k in range(ring.size()):
		var k2 := (k + 1) % ring.size()
		for r in range(3):
			for v in [
				rows[r][k],
				rows[r][k2],
				rows[r + 1][k2],
				rows[r][k],
				rows[r + 1][k2],
				rows[r + 1][k]
			]:
				stone.set_color(v[1])
				stone.add_vertex(v[0])
		# Clear over pale calcite: COLOR.r is how shallow it is, 1 at the lip.
		var a: Vector3 = rows[2][k][0]
		var c: Vector3 = rows[2][k2][0]
		for q in [[c, 1.0], [a, 1.0], [hub, 0.0]]:
			water.set_color(Color(q[1], 0.0, 0.0))
			water.add_vertex(Vector3(q[0].x, level - 0.02, q[0].z))


func roosts(holder: Node) -> void:
	## Under every bat roost: a low black heap, white streaks, small bones.
	var heap: SurfaceTool = d._tool()
	var bone: SurfaceTool = d._tool()
	rng.seed = 3840
	for g in b.z["cave"]["roosts"]:
		var r := float(g[2])
		for k in range(int(r * 9.0)):
			var a := rng.randf() * TAU
			var out := sqrt(rng.randf()) * r
			var size := (
				Vector3(0.55, 0.1 + 0.12 * (1.0 - out / r), 0.45) * rng.randf_range(0.6, 1.2)
			)
			if d._off_walked(g[0] + cos(a) * out, g[1] + sin(a) * out) < 1.7:
				continue  # kicked aside
			var at := _ground(g[0] + cos(a) * out, g[1] + sin(a) * out)
			var streak := Color(0.42, 0.4, 0.35) if rng.randf() < 0.3 else GUANO * 1.7
			boulder(heap, at, size, GUANO, streak, 9)
		for k in range(int(r * 12.0)):
			var a := rng.randf() * TAU
			var out := sqrt(rng.randf()) * r * 1.25
			var at := _ground(g[0] + cos(a) * out, g[1] + sin(a) * out) + Vector3(0, 0.13, 0)
			var along := Vector3(cos(a * 3.0), 0.1, sin(a * 3.0)) * rng.randf_range(0.07, 0.16)
			_tube(bone, [at - along, at + along], [0.018, 0.014], Color(0.5, 0.46, 0.38), 4)
	d._part(holder, heap, b.mat("barrow_guano", Color.WHITE, 0.95), "roost_heaps", "RoostHeaps")
	d._part(holder, bone, b.mat("barrow_bone", Color.WHITE, 0.85), "roost_bones", "RoostBones")


func boards(holder: Node) -> void:
	## Split-oak duckboards the hold laid over the wet ground. They also show the
	## player the way on: every run follows the route.
	var st: SurfaceTool = d._tool()
	rng.seed = 3850
	for g in b.z["cave"]["boards"]:
		var a := Vector2(g[0], g[1])
		var c := Vector2(g[2], g[3])
		var along := (c - a).normalized()
		var side := Vector2(-along.y, along.x)
		var yaw := atan2(along.y, along.x)
		var gone := 0.0
		var t := 0.0
		while t < a.distance_to(c):
			var w := rng.randf_range(0.2, 0.3)
			t += w + rng.randf_range(0.02, 0.07)
			gone -= w
			if gone > 0.0:
				continue
			if rng.randf() < 0.05:
				gone = rng.randf_range(0.3, 0.9)  # rotted through
			var p := a + along * t + side * (0.35 * sin(t * 0.4) + rng.randf_range(-0.06, 0.06))
			var tip := Basis.from_euler(
				Vector3(rng.randf_range(-0.03, 0.03), yaw + rng.randf_range(-0.05, 0.05), 0.0)
			)
			var at := _ground(p.x, p.y) + Vector3(0, 0.07, 0)
			# Bleached and scuffed: the hero must not sink into them.
			var tone := (OAK * 1.75).lerp(DARK_OAK, rng.randf() * 0.35)
			var size := Vector3(w, 0.06, rng.randf_range(1.35, 1.7))
			d._box(st, Transform3D(tip, at), size, tone)
	d._part(holder, st, d._wood(), "duckboards", "Duckboards")


func litter(holder: Node) -> void:
	var i := 0
	for g in b.z["cave"]["litter"]:
		rng.seed = 3900 + i
		bk.rng.seed = 3900 + i
		var kind := String(g[0])
		var st: SurfaceTool = d._tool()
		call("_%s" % kind, st)
		var m: Material = d._wood()
		if kind == "jars":
			m = b.mat("barrow_pot", Color.WHITE, 0.6)
		elif kind in ["chain", "pot"]:
			m = b.mat("barrow_rust", Color.WHITE, 0.9)
		d._put(
			holder,
			"litter_%02d_%s" % [i, kind],
			st,
			m,
			d._xf(g[1], g[2], g[3]),
			SOLID.get(kind, 0.0),
			1.0
		)
		i += 1


func _cask(st: SurfaceTool) -> void:
	_stave_cask(st, Transform3D.IDENTITY)


func _stave_cask(st: SurfaceTool, xf: Transform3D) -> void:
	var pts := []
	for q in [0.0, 0.02, 0.25, 0.5, 0.75, 0.96, 0.98]:
		pts.append(xf * Vector3(0, q, 0))
	_tube(st, pts, [0.02, 0.3, 0.37, 0.39, 0.37, 0.3, 0.02], OAK, 12)
	for h in [0.12, 0.32, 0.68, 0.88]:
		var r := 0.3 + 0.095 * sin(PI * h)
		var hoop := [xf * Vector3(0, h - 0.03, 0), xf * Vector3(0, h + 0.03, 0)]
		_tube(st, hoop, [r + 0.012, r + 0.012], IRON, 12)


func _jars(st: SurfaceTool) -> void:
	## The Lamplighters' oil: tall crocks, one down in its own spill.
	for k in range(4):
		var a := TAU * k / 4.0 + 0.3
		var foot := Vector3(cos(a), 0, sin(a)) * 0.34
		var s := rng.randf_range(0.8, 1.1)
		var turn := Basis(Vector3(0, 0, 1), 1.45) if k == 3 else Basis()
		var lift := Vector3(0.45, 0.17, 0.2) if k == 3 else Vector3.ZERO
		var pts := []
		for h in [0.0, 0.03, 0.22, 0.42, 0.52, 0.57, 0.6]:
			pts.append(foot + lift + turn * Vector3(0, h * s, 0))
		_tube(
			st,
			pts,
			[0.02, 0.12, 0.2, 0.17, 0.09, 0.12, 0.03],
			CLAY_POT * rng.randf_range(0.7, 1.1),
			10
		)
	b.call(
		"_blob",
		st,
		Vector3(1.0, 0.012, 0.35),
		Vector3(0.6, 0.012, 0.4),
		Color(0.03, 0.025, 0.02),
		0.5,
		1
	)


func _crates(st: SurfaceTool) -> void:
	for q in [
		[0.0, 0.0, 0.0, 0.2, 0.62], [0.68, 0.0, 0.15, -0.3, 0.52], [0.1, 0.62, 0.05, 0.6, 0.45]
	]:
		var s: float = q[4]
		var xf := Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], float(q[1]) + s * 0.5, q[2]))
		d._box(st, xf, Vector3(s, s, s) * 0.92, DARK_OAK)
		for e in [-1.0, 1.0]:
			for k in range(3):
				var at := Vector3(0, (k - 1) * s * 0.33, e * s * 0.48)
				d._box(st, xf * Transform3D(Basis(), at), Vector3(s, s * 0.29, 0.04), OAK)
				var turned := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(at.z, at.y, 0))
				d._box(st, xf * turned, Vector3(s, s * 0.29, 0.04), OAK * 0.9)
		for k in range(3):
			var lid := Transform3D(Basis(), Vector3(0, s * 0.49, (k - 1) * s * 0.33))
			d._box(st, xf * lid, Vector3(s, 0.04, s * 0.3), OAK * rng.randf_range(0.9, 1.25))


func _pallet(st: SurfaceTool) -> void:
	## A sleeping place: trodden straw, a rolled brat for a pillow.
	for k in range(130):
		var at := Vector3(rng.randf_range(-0.95, 0.95), 0.04, rng.randf_range(-0.45, 0.45))
		at.y += 0.1 * rng.randf() * (1.0 - absf(at.z))
		var a := rng.randf_range(-0.9, 0.9)
		var half := (
			Vector3(cos(a), rng.randf_range(-0.08, 0.08), sin(a)) * rng.randf_range(0.12, 0.3)
		)
		_tube(st, [at - half, at + half], [0.016, 0.01], STRAW * rng.randf_range(0.5, 1.1), 3)
	b.call("_blob", st, Vector3(0, 0.03, 0), Vector3(0.95, 0.09, 0.46), STRAW * 0.45, 0.4, 1)
	var roll := [Vector3(-0.78, 0.16, -0.35), Vector3(-0.8, 0.18, 0), Vector3(-0.76, 0.16, 0.36)]
	_tube(st, roll, [0.11, 0.14, 0.1], Color(0.25, 0.16, 0.13), 8)


func _targes(st: SurfaceTool) -> void:
	## Round shields dropped where their bearers were turned.
	for q in [[0.0, 0.06, 0.0, 0.12], [0.75, 0.05, 0.5, -0.1], [-0.4, 0.09, 0.62, 0.28]]:
		var tip := Transform3D(Basis(Vector3(1, 0, 0), q[3]), Vector3(q[0], q[1], q[2]))
		var pts := []
		for h in [-0.02, 0.0, 0.03, 0.05, 0.1]:
			pts.append(tip * Vector3(0, h, 0))
		var face := OAK.lerp(Color(0.32, 0.12, 0.09), rng.randf() * 0.7)
		_tube(st, pts, [0.05, 0.36, 0.34, 0.1, 0.02], face, 14)
		var ring := []
		var girth := []
		for k in range(15):
			var a := TAU * k / 14.0
			ring.append(tip * Vector3(cos(a) * 0.35, 0.02, sin(a) * 0.35))
			girth.append(0.022)
		_tube(st, ring, girth, IRON * 1.3, 4)


func _pot(st: SurfaceTool) -> void:
	## A cauldron off its hook, and the stones of a cooking fire long cold.
	var tip := Transform3D(Basis(Vector3(0, 0, 1), 0.5), Vector3(0.2, 0.2, 0))
	var pts := []
	for h in [-0.18, -0.12, 0.04, 0.18, 0.22]:
		pts.append(tip * Vector3(0, h, 0))
	_tube(st, pts, [0.05, 0.2, 0.27, 0.2, 0.23], IRON, 12)
	for k in range(8):
		var a := TAU * k / 8.0
		var at := Vector3(cos(a) * 0.62 - 0.3, 0.06, sin(a) * 0.62)
		boulder(st, at, Vector3(0.17, 0.12, 0.14), LIMESTONE_DARK * 0.8)


func _chain(st: SurfaceTool) -> void:
	## A coil of lamp chain, its end trailed across the floor.
	var prev := Vector3(0.5, 0.05, 0)
	for k in range(64):
		var a := k * 0.34
		var r := 0.5 - 0.003 * k
		var at := Vector3(cos(a) * r, 0.05 + 0.0035 * k, sin(a) * r)
		if k > 48:
			var t := (k - 48) * 0.11
			at = Vector3(0.36 + t, 0.05, 0.3 * sin(t * 2.4))
		if k != 49:
			_tube(st, [prev, prev.lerp(at, 0.5), at], [0.018, 0.034, 0.018], IRON * 1.5, 4)
		prev = at

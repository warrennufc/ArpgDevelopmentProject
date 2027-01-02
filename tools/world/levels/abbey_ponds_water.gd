extends "res://tools/world/levels/abbey_ponds_kit.gd"
## The water of the stew ponds and what lives and floats on it (World & Levels tool, not
## shipped): reed beds, lily drifts, dead alders, mist, a light under the surface. Laid
## out in layouts/abbey_ponds.py.
##
## References: reed-choked fish ponds at dusk; alder carr drowned by a raised dam; the
## black pools of Doirewood (oakwood_bog.gd) for mist as a flat torn sheet. Original work.

const POND_BLADE := preload("res://assets/shaders/world/turf_blade.gdshader")
const POND_MIST := preload("res://assets/shaders/world/coast_mist.gdshader")
const PAD := Color(0.14, 0.155, 0.085, 0.0)
const ALDER := Color(0.3, 0.285, 0.27, 0.0)
const PAD_RUST := Color(0.25, 0.145, 0.085, 0.0)

var ponds: Dictionary


func water(holder: Node, place: Dictionary) -> void:
	ponds = place
	_still_water()
	_reeds(holder)
	_lilies_and_wrack(holder)
	_alders(holder)
	_mist_sheets(holder)
	_light_below(holder)


func _wet(x: float, y: float) -> float:
	return b.lerp_field(b.sd_pool, x, y)


func _still_water() -> void:
	## These two ponds get a copy of the zone's water of their own: clearer, with long calm
	## lanes of the last light, less weed and none of it bright.
	var m := (
		(load(b.out_dir + "/water_material.res") as ShaderMaterial).duplicate() as ShaderMaterial
	)
	m.set_shader_parameter("deep_color", Color(0.022, 0.03, 0.04))
	m.set_shader_parameter("weed_color", Color(0.2, 0.215, 0.12))
	m.set_shader_parameter("weed_cover", 0.3)
	m.set_shader_parameter("weed_rim", 0.13)
	m.set_shader_parameter("sheen_strength", 0.07)
	m.set_shader_parameter("mirror_strength", 1.0)
	m.set_shader_parameter("mirror_reach", 11.0)
	m.set_shader_parameter("rain", 0.55)
	m.set_shader_parameter("gleam", 0.34)
	m.set_shader_parameter("gleam_from", 0.5)
	m.set_shader_parameter("gleam_color", Color(0.5, 0.45, 0.62))
	b.save_res(m, "pond_water_material")
	for side: String in ["west", "east"]:
		for n in b.zroot.find_children(
			"Pool_" + String(ponds[side]), "MeshInstance3D", true, false
		):
			var mesh := (n as MeshInstance3D).mesh
			mesh.surface_set_material(0, m)
			b.save_res(mesh, "water_%s" % ponds[side])


# --- reeds ------------------------------------------------------------------------


func _reed_mesh() -> Mesh:
	rng.seed = 7701
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foot := Color(0.07, 0.066, 0.045)
	var tips := [
		Color(0.27, 0.25, 0.15),
		Color(0.21, 0.215, 0.125),
		Color(0.15, 0.175, 0.1),
		Color(0.35, 0.31, 0.21)
	]
	for k in range(22):
		var a := rng.randf() * TAU
		var away := Vector3(cos(a), 0, sin(a))
		var at := away * sqrt(rng.randf()) * 0.34
		var tall := rng.randf_range(0.55, 1.0)
		var fall := rng.randf_range(0.04, 0.34)
		var wide := Vector3(1, 0, -1).normalized().rotated(Vector3.UP, rng.randfn(0, 0.5)) * 0.022
		var mid := at + away * fall * 0.3 + Vector3.UP * tall * 0.6
		var tip := at + away * fall + Vector3.UP * (tall - fall * 0.5)
		var tone: Color = tips[rng.randi_range(0, 3)]
		var half := foot.lerp(tone, 0.7)
		for v: Array in [
			[at - wide, foot, 0.0],
			[at + wide, foot, 0.0],
			[mid + wide, half, 0.4],
			[at - wide, foot, 0.0],
			[mid + wide, half, 0.4],
			[mid - wide, half, 0.4],
			[mid - wide, half, 0.4],
			[mid + wide, half, 0.4],
			[tip, tone, 1.0]
		]:
			_reed_point(out, v[0], v[1], v[2])
		if k % 9 == 0:  # a bulrush head
			var brown := Color(0.06, 0.042, 0.032)
			var low := at + Vector3.UP * tall * 0.9
			var top := low + Vector3.UP * 0.2
			var w := wide * 1.5
			for v: Vector3 in [low - w, low + w, top + w, low - w, top + w, top - w]:
				_reed_point(out, v, brown, 0.7)
	var mesh := out.commit()
	var m := ShaderMaterial.new()
	m.shader = POND_BLADE
	m.set_shader_parameter("sway", 0.05)
	b.save_res(m, "pond_reed_material")
	mesh.surface_set_material(0, m)
	return b.save_res(mesh, "pond_reeds")


func _reed_point(out: SurfaceTool, at: Vector3, c: Color, sway: float) -> void:
	out.set_color(Color(c.r, c.g, c.b, sway * sway))
	out.set_normal(Vector3.UP)
	out.add_vertex(at)


func _reeds(holder: Node) -> void:
	var mesh := _reed_mesh()
	var lists := {"West": [], "East": []}
	rng.seed = 7702
	for q: Array in ponds["reeds"]:
		for k in range(int(q[4])):
			var off := Vector2(rng.randfn(0, 0.5), rng.randfn(0, 0.5)).limit_length(1.0)
			var x := float(q[0]) + off.x * float(q[2])
			var y := float(q[1]) + off.y * float(q[3])
			if _wet(x, y) > 0.1:
				continue
			# Tallest in the heart of the bed.
			var tall := float(q[5]) * (1.15 - 0.5 * off.length()) * rng.randf_range(0.6, 1.3)
			var size := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, tall, 1.0))
			var at: Vector3 = b.w3(x, y, level - 0.06)
			lists["West" if x < 151.0 else "East"].append(Transform3D(size, at))
	for side: String in lists:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = lists[side].size()
		for i in range(lists[side].size()):
			mm.set_instance_transform(i, lists[side][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add(holder, mmi, "Ponds_Reeds" + side)


# --- what floats --------------------------------------------------------------------


func _lilies_and_wrack(holder: Node) -> void:
	float_at(151.7, 199.0, 0.0)
	rng.seed = 7703
	for q: Array in ponds["lilies"]:
		for k in range(int(q[4])):
			var off := Vector2(rng.randfn(0, 0.55), rng.randfn(0, 0.55))
			var x := float(q[0]) + off.x * float(q[2])
			var y := float(q[1]) + off.y * float(q[3])
			if _wet(x, y) > -0.35:
				continue
			var at := Vector3(x - 151.7, 0.016 + 0.004 * (k % 4), 199.0 - y)
			_lily_pad(at, rng.randf_range(0.13, 0.33) * (1.15 - 0.25 * off.length()))
			if k % 7 == 3:
				_lily_bud(at + Vector3(0.16, 0, 0.1))
	for q: Array in ponds["floating"]:
		var yaw := Basis(Vector3.UP, deg_to_rad(q[3]))
		var t := Transform3D(yaw, Vector3(float(q[1]) - 151.7, 0.0, 199.0 - float(q[2])))
		call("_afloat_" + String(q[0]), t)
	close(holder, "Floating", false)


func _lily_pad(at: Vector3, r: float) -> void:
	var turn := rng.randf() * TAU
	var tone := vary(PAD.lerp(PAD_RUST, pow(rng.randf(), 2.5)), 0.2)
	var lift := rng.randf() * 0.05 if rng.randf() < 0.3 else 0.0
	for k in range(10):  # the last sector is the notch
		var a := turn + TAU * k / 11.0
		var c := turn + TAU * (k + 1) / 11.0
		var p := at + Vector3(cos(a), 0, sin(a)) * r + Vector3(0, lift * absf(cos(a)), 0)
		var q := at + Vector3(cos(c), 0, sin(c)) * r + Vector3(0, lift * absf(cos(c)), 0)
		KIT.tri(st, at, p, q, dim(tone, 0.88 + 0.24 * float(k % 2)), Vector3.UP)


func _lily_bud(at: Vector3) -> void:
	var petal := Color(0.5, 0.45, 0.5, 0.0)
	for ring: Array in [[7, 0.13, 0.05], [5, 0.08, 0.11]]:
		for k in range(int(ring[0])):
			var a := TAU * k / float(ring[0])
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a)) * 0.035
			var tip := at + out * float(ring[1]) + Vector3(0, float(ring[2]), 0)
			var mid := at + out * 0.05 + Vector3(0, 0.03, 0)
			KIT.tri(st, mid - side, mid + side, tip, petal, Vector3.UP)


func _afloat_door(t: Transform3D) -> void:
	## A cell's door, ledges up, low in the water at one end.
	t = t * Transform3D(Basis(Vector3.BACK, 0.05) * Basis(Vector3.RIGHT, 0.04), Vector3(0, 0.05, 0))
	for k in range(5):
		var long := 1.9 - 0.18 * float(k == 4)
		var c := Vector3(0, 0, -0.4 + k * 0.2)
		box(t, c, Vector3(long, 0.07, 0.185), vary(dim(SILVERED, 0.9), 0.16))
	for x: float in [-0.62, 0.62]:
		box(t, Vector3(x, 0.06, 0), Vector3(0.16, 0.06, 0.92), dim(SILVERED, 0.7))
	box(t, Vector3(0.1, 0.06, 0.3), Vector3(0.2, 0.05, 0.14), IRON)


func _afloat_stool(t: Transform3D) -> void:
	## A prayer stool on its back: kneeler, sloped desk, a little cross cut in its front.
	t = t * Transform3D(Basis(Vector3.RIGHT, -1.15) * Basis(Vector3.BACK, 0.2), Vector3(0, 0.12, 0))
	var wood := dim(SILVERED, 0.95)
	for x: float in [-0.34, 0.34]:
		box(t, Vector3(x, 0.45, 0.0), Vector3(0.07, 0.95, 0.36), vary(wood, 0.1))
		box(t, Vector3(x, 0.05, 0.38), Vector3(0.07, 0.14, 0.5), vary(wood, 0.1))
	box(t, Vector3(0, 0.46, -0.1), Vector3(0.64, 0.8, 0.05), dim(wood, 0.72))
	var slope := t * Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0, 0.95, 0.05))
	box(slope, Vector3.ZERO, Vector3(0.84, 0.06, 0.5), dim(wood, 1.12))
	box(t, Vector3(0, 0.14, 0.42), Vector3(0.78, 0.07, 0.42), Color(0.24, 0.1, 0.12, 0.0))
	box(t, Vector3(0, 0.52, -0.06), Vector3(0.06, 0.4, 0.04), dim(wood, 1.3))
	box(t, Vector3(0, 0.6, -0.06), Vector3(0.24, 0.06, 0.04), dim(wood, 1.3))


func _afloat_veil(t: Transform3D) -> void:
	## A drowned sister's veil, spread on the water where it came off her.
	const NX := 24
	const NZ := 14
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / NX
		var v := float(j) / NZ * 2.0 - 1.0
		# Gathered at the band, then fanned out and torn at the hem.
		var wide := (
			lerpf(0.2, 1.05, smoothstep(0.02, 0.6, u)) * (1.0 - 0.3 * smoothstep(0.7, 1.0, u))
		)
		wide *= 1.0 + 0.16 * sin(u * 11.0 + v * 2.0)
		var hem := 0.24 * sin(v * 6.3 + 0.5) + 0.12 * sin(v * 15.0)
		var x := (u - 0.45) * 2.6 + hem * smoothstep(0.55, 1.0, u) - 0.35 * v * v * u
		var z := v * wide + 0.34 * sin(u * 3.6)
		var gone := maxf(smoothstep(0.72, 1.0, absf(v)), smoothstep(0.86, 1.0, u))
		var fold := 0.05 + 0.035 * sin(v * 7.0 + 3.0 * u * u + 1.0) + 0.02 * sin(u * 9.0 - v * 4.0)
		return Vector3(x, fold - 0.12 * gone, z)
	for i in range(NX):
		for j in range(NZ):
			var p := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			var cols := [[i, 0], [i + 1, 1], [i + 1, 2], [i, 3]].map(
				func(q: Array) -> Color:
					# Sodden and dark where it dips, the crests of its folds still linen;
					# its head end is the black band that held it.
					var high: float = (p[q[1]] as Vector3).y
					var tone := Color(0.1, 0.095, 0.13).lerp(
						Color(0.4, 0.375, 0.39), smoothstep(-0.04, 0.11, high)
					)
					tone = tone if int(q[0]) > 2 else Color(0.05, 0.045, 0.06)
					tone.a = 0.0
					return tone
			)
			blended_quad(p.map(func(q: Vector3) -> Vector3: return t * q), cols, Vector3.UP)


# --- trees, mist, light ---------------------------------------------------------------


func _alders(holder: Node) -> void:
	float_at(151.7, 199.0, 0.0)
	rng.seed = 7711
	for q: Array in ponds["alders"]:
		var foot := Vector3(float(q[0]) - 151.7, -0.4, 199.0 - float(q[1]))
		var turn := deg_to_rad(q[3])
		var dir := Vector3(0.2 * cos(turn), 1.0, 0.2 * sin(turn))
		_alder_limb(foot, dir, float(q[2]) * 0.5, 0.05 * sqrt(float(q[2])) + 0.05, 4)
	close(holder, "Alders")


## One length of dead wood, bent in its middle; it throws smaller ones from its end.
func _alder_limb(from: Vector3, dir: Vector3, long: float, r: float, depth: int) -> void:
	dir = dir.normalized()
	var at := from
	var bark := vary(ALDER, 0.16)
	for k in range(2):
		var bent := (dir + Vector3(rng.randfn(0, 0.14), 0.0, rng.randfn(0, 0.14))).normalized()
		var next := at + bent * long * 0.5
		var side := bent.cross(Vector3(0.3, 0.1, 1.0)).normalized()
		var t := Transform3D(Basis(side, bent, side.cross(bent)), at)
		var r0 := r * (1.0 - 0.2 * k)
		KIT.prism(st, t, Vector3.ZERO, r0, r0 * 0.8, long * 0.52, 5, bark, bark)
		if depth < 4 and depth > 0 and k == 0:
			var spur := (bent + side * (1.2 if rng.randf() < 0.5 else -1.2)).normalized()
			_alder_limb(next, spur, long * 0.45, r * 0.4, 0)
		at = next
	if depth == 0:
		return
	var a := rng.randf() * TAU
	for k in range(2 if depth < 4 else 3):
		a += TAU / (2.0 if depth < 4 else 3.0) + rng.randfn(0, 0.35)
		var fork := dir * 0.9 + Vector3(cos(a), 0.15, sin(a)) * rng.randf_range(0.5, 0.95)
		_alder_limb(at, fork, long * rng.randf_range(0.55, 0.78), r * 0.58, depth - 1)


func _mist_sheets(holder: Node) -> void:
	## Two torn sheets lying on the water, thickest in its middle, none on the causeway.
	var m := ShaderMaterial.new()
	m.shader = POND_MIST
	m.set_shader_parameter("mist_color", Color(0.36, 0.34, 0.5))
	m.set_shader_parameter("thickness", 0.62)
	m.render_priority = 2  # over the water, which is see-through too
	b.save_res(m, "pond_mist_material")
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for upper: float in [0.0, 1.0]:
		for x in range(133, 171):
			for y in range(185, 213):
				var q := [
					Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)
				]
				if q.all(func(p: Vector2) -> bool: return _wet(p.x, p.y) > -0.2):
					continue
				for k: int in [0, 2, 1, 0, 3, 2]:
					var p: Vector2 = q[k]
					var thick := smoothstep(-0.2, -2.6, _wet(p.x, p.y))
					out.set_color(Color(thick, upper, 0.0))
					out.set_normal(Vector3.UP)
					out.add_vertex(b.w3(p.x, p.y, level + 0.22 + 0.35 * upper))
	out.index()
	var mesh := out.commit()
	mesh.surface_set_material(0, m)
	_unshaded(holder, mesh, "Mist")


func _unshaded(holder: Node, mesh: Mesh, id: String) -> void:
	b.save_res(mesh, "mesh_ponds_%s" % id.to_lower())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, "Ponds_" + id)


func _light_below(holder: Node) -> void:
	## Her light burns on under the water of two cells: a pool of violet on the surface.
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.render_priority = 1
	b.save_res(m, "pond_light_material")
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in ponds["light_below"]:
		var c: Vector3 = b.w3(q[0], q[1], level + 0.03)
		var turn := Basis(Vector3.UP, deg_to_rad(q[4]))
		var rings := [[0.0, 1.0], [0.3, 0.62], [0.62, 0.2], [1.0, 0.0]]
		for r in range(3):
			for k in range(28):
				for v: Array in [
					[r, k], [r + 1, k], [r + 1, k + 1], [r, k], [r + 1, k + 1], [r, k + 1]
				]:
					var a := TAU * float(v[1]) / 28.0
					var lobe := 1.0 + 0.13 * sin(a * 3.0 + q[0]) + 0.08 * sin(a * 7.0)
					var far := float(rings[v[0]][0]) * lobe
					var at := Vector3(cos(a) * far * q[2], 0, sin(a) * far * q[3])
					out.set_color(Color(0.34, 0.16, 0.9, float(rings[v[0]][1]) * float(q[5])))
					out.add_vertex(c + turn * at)
	var mesh := out.commit()
	mesh.surface_set_material(0, m)
	_unshaded(holder, mesh, "LightBelow")

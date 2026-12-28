extends "res://tools/world/levels/dunkeel_piece.gd"
## The mountain crack Dunkeel is wedged in (World & Levels tool, not shipped):
## the cliff behind the town, the gorge wall under it, the river, boulders and
## the broken brink of the far bank. Laid along the ledge: u runs along it, v out
## from it toward the camera (tools/world/levels/layouts/act2_dunkeel.py).
## Original work.

## Metres of cliff per mesh, so the camera only draws the stretch it sees.
const REACH := 26.0
const STEP_U := 0.6
const STEP_H := 0.45
## Sizes of the stones along the ledge's lip.
const LIP_BIG := 0.8
const LIP_SMALL := 0.4

var cliff: Array[Vector2] = []
var lip: Array[Vector2] = []
var far_lip: Array[Vector2] = []
var _joint := FastNoiseLite.new()


func _init(dresser: Object) -> void:
	super(dresser)
	_joint.seed = int(b.z["seed"]) + 31
	_joint.frequency = 0.1
	var data: Dictionary = b.z["dunkeel"]
	for q in [["cliff", cliff], ["lip", lip], ["far_lip", far_lip]]:
		for p in data[q[0]]:
			(q[1] as Array[Vector2]).append(d.to_ledge(p[0], p[1]))


static func along(line: Array[Vector2], u: float) -> float:
	for k in range(line.size() - 1):
		if u <= line[k + 1].x:
			var t := clampf((u - line[k].x) / maxf(line[k + 1].x - line[k].x, 0.01), 0.0, 1.0)
			return lerpf(line[k].y, line[k + 1].y, t)
	return line[line.size() - 1].y


static func _hash(k: int, salt: int) -> float:
	return fposmod(sin(k * 127.1 + salt * 311.7) * 43758.5453, 1.0)


## How far a joint-bounded block of granite stands out at (u, h): tall ribs a few
## metres wide, each stepping back at its own ledges.
func _relief(u: float, h: float, salt: int) -> float:
	var warp := _joint.get_noise_2d(u * 0.6, h * 0.5 + salt * 50.0) * 2.4
	var s := (u + warp) / 3.3
	var k := floori(s)
	var f := s - k
	# Beds dip along the face and wander, so no ledge is level or ruled.
	var dip := (
		h + (f - 0.5) * 1.5 * (_hash(k, salt + 7) - 0.35) + _joint.get_noise_2d(u * 3.0, 90.0) * 0.8
	)
	var here := _block(k, dip, salt)
	var next := _block(k + 1, h, salt)
	var out := lerpf(here, next, smoothstep(0.86, 1.0, f))
	return out + _joint.get_noise_2d(u * 2.2, h * 2.6 + salt * 9.0) * 0.55


func _block(k: int, h: float, salt: int) -> float:
	var out := _hash(k, salt) * 1.5
	var ledge0 := 2.6 + _hash(k, salt + 1) * 4.0
	var ledge1 := ledge0 + 3.0 + _hash(k, salt + 2) * 4.0
	# Some ledges are a clean step, some a broken slope.
	out -= (
		(0.3 + 1.0 * _hash(k, salt + 3))
		* smoothstep(0.0, 0.3 + 1.6 * _hash(k, salt + 5), h - ledge0)
	)
	out -= (
		(0.4 + 1.1 * _hash(k, salt + 4))
		* smoothstep(0.0, 0.3 + 1.6 * _hash(k, salt + 6), h - ledge1)
	)
	return out


## A rock face as one lofted sheet from u0 to u1. `at` gives the point for (u,
## row). Normals sit between smooth and faceted, so blocks keep their edges.
func _loft(
	holder: Node,
	id: String,
	u0: float,
	u1: float,
	rows: int,
	at: Callable,
	hole: Callable,
	down := false
) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := int(ceil((u1 - u0) / STEP_U)) + 1
	var pts := []
	for j in range(rows):
		var row := []
		# Two columns more at each end, so neighbouring sheets are lit as one.
		for i in range(-2, cols + 2):
			row.append(at.call(u0 + (u1 - u0) * float(i) / (cols - 1), j))
		pts.append(row)
	for j in range(rows - 1):
		for i in range(cols - 1):
			var u := lerpf(u0, u1, (i + 0.5) / (cols - 1))
			if hole.is_valid() and hole.call(u, j):
				continue
			var c := i + 2
			var v := [pts[j][c], pts[j][c + 1], pts[j + 1][c + 1], pts[j + 1][c]]
			var tone := ROCK * Color(1, 1, 1, 1)
			var k := 0.9 + 0.2 * _joint.get_noise_2d(u * 1.4, j * 0.8 + 70.0)
			tone = Color(tone.r * k, tone.g * k, tone.b * k, tone.a)
			# Rows run up the cliff but down the gorge, so its faces wind the other way.
			var winding := [[0, 1, 2], [0, 2, 3]] if down else [[0, 2, 1], [0, 3, 2]]
			for q in winding:
				var face: Vector3 = (v[q[1]] - v[q[0]]).cross(v[q[2]] - v[q[0]]) * -1.0
				if face.length_squared() < 1e-8:
					continue
				face = face.normalized()
				for n in q:
					var ii: int = c + (1 if n in [1, 2] else 0)
					var jj: int = j + (1 if n in [2, 3] else 0)
					var du: Vector3 = pts[jj][ii + 1] - pts[jj][ii - 1]
					var dh: Vector3 = pts[mini(jj + 1, rows - 1)][ii] - pts[maxi(jj - 1, 0)][ii]
					var smooth := du.cross(dh).normalized()
					if smooth.dot(face) < 0.0:
						smooth = -smooth
					# How much the rounded shape looks up, for the snow: read over a
					# wider span than one face, or it is cut along the triangles.
					var wu: Vector3 = pts[jj][ii + 2] - pts[jj][ii - 2]
					var wh: Vector3 = pts[mini(jj + 2, rows - 1)][ii] - pts[maxi(jj - 2, 0)][ii]
					st.set_uv(Vector2(2.0 + absf(wu.cross(wh).normalized().y), 0.0))
					st.set_normal(smooth.lerp(face, 0.45).normalized())
					st.set_color(tone)
					st.add_vertex(v[n])
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("stone_mat"))
	b.save_res(mesh, "mesh_%s" % id.to_lower())
	b.call("_prop_body", holder, id, mesh, Transform3D.IDENTITY)


func build(holder: Node) -> void:
	var door: Vector2 = d.to_ledge_of("adit")
	var u := -34.0
	var part := 0
	while u < 126.0:
		var to := minf(u + REACH, 126.0)
		_loft(
			holder,
			"Cliff_%02d" % part,
			u,
			to,
			34,
			_cliff_at,
			func(x: float, j: int) -> bool: return absf(x - door.x) < 2.4 and j * STEP_H < 3.9
		)
		_loft(holder, "GorgeWall_%02d" % part, u, to, 27, _gorge_at, Callable(), true)
		u = to
		part += 1
	_river(holder)
	_boulders(holder)
	_brink(holder)
	_dwellings(holder)


func _cliff_at(u: float, j: int) -> Vector3:
	var h := j * STEP_H
	var foot := along(cliff, u)
	var v := foot - 0.6 - 0.13 * h + _relief(u, h, 3)
	# Nothing leans over the lane at head height.
	v = minf(v, foot + 0.5 + maxf(0.0, h - 5.0) * 0.1)
	var door: Vector2 = d.to_ledge_of("adit")
	v = lerpf(v, foot - 0.4 - 0.05 * h, 1.0 - smoothstep(3.0, 5.0, absf(u - door.x)))
	var p: Vector2 = d.from_ledge(u, v)
	var g: float = d.ledge_height(u)
	return w3(p.x, p.y, g - 0.7 + h)


func _gorge_at(u: float, j: int) -> Vector3:
	var edge := along(lip, u)
	var top: float = d.ledge_height(u)
	# Under the bridge's town end the rim keeps below the planks.
	var under := 1.1 * smoothstep(2.6, 2.0, absf(u - d.to_ledge_of("gatehouse").x))
	if j == 0:
		var q: Vector2 = d.from_ledge(u, edge - 1.5)
		return w3(q.x, q.y, float(b.h_at(q.x, q.y)) + 0.04 - under)
	var h := top + 0.12 - (j - 1) * STEP_H
	var down := top - h
	var v := (
		edge
		+ 1.0
		+ 0.16 * down
		+ maxf(_relief(u, 8.0 - down, 17), -0.5) * smoothstep(0.0, 1.5, down)
	)
	var p: Vector2 = d.from_ledge(u, v)
	if j == 1:
		h = top + 0.34 + _joint.get_noise_2d(u * 3.0, 5.0) * 0.3 - under
	return w3(p.x, p.y, h)


func _river(holder: Node) -> void:
	var rst := SurfaceTool.new()
	rst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var level := float(b.z["sea"]["level"]) + 0.3
	var at := func(u: float, t: float) -> Vector3:
		var v := lerpf(along(lip, u) + 1.0, along(far_lip, u) + 0.5, t)
		var p: Vector2 = d.from_ledge(u, v)
		return w3(p.x, p.y, level)
	var u := -40.0
	while u < 132.0:
		for q in [[0, 0.0], [0, 1.0], [3, 1.0], [0, 0.0], [3, 1.0], [3, 0.0]]:
			rst.set_normal(Vector3.UP)
			rst.set_uv(Vector2(u + q[0], q[1]))
			rst.add_vertex(at.call(u + q[0], q[1]))
		u += 3.0
	rst.generate_tangents()
	var mesh := rst.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/gorge_river.gdshader")
	b.save_res(m, "gorge_river_material")
	mesh.surface_set_material(0, m)
	b.save_res(mesh, "mesh_river")
	var node: Node3D = b.call("_prop_body", holder, "River", mesh, Transform3D.IDENTITY)
	(node.get_node("Mesh") as MeshInstance3D).cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)


func _boulders(holder: Node) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 77
	for k in range(150):
		var u := rng.randf_range(-30.0, 120.0)
		var t := rng.randf()
		# More of them against the walls than midstream.
		t = t * 0.25 if k % 3 else rng.randf_range(0.2, 0.9)
		var v := lerpf(along(lip, u) + 2.0, along(far_lip, u) - 1.0, t)
		var p: Vector2 = d.from_ledge(u, v)
		var s := rng.randf_range(0.5, 1.7)
		boulder(w3(p.x, p.y, 0.2), Vector3(s * 1.3, s * 0.9, s * 1.1), vary(ROCK))
	xf = Transform3D.IDENTITY
	lit = false
	finish(holder, "Boulders")


## Rock along the far bank's edge and at the cliff's foot, so nothing ends in a
## ruled line.
func _brink(holder: Node) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 78
	var spots := []
	var u := -34.0
	while u < 60.0:
		if absf(u - 11.0) > 2.6:
			spots.append([u, along(far_lip, u) + rng.randf_range(-0.6, 0.7), 1.0])
		u += rng.randf_range(0.8, 1.5)
	u = -30.0
	while u < 122.0:
		var door: Vector2 = d.to_ledge_of("adit")
		if absf(u - door.x) > 3.4:
			spots.append([u, along(cliff, u) + rng.randf_range(0.2, 0.9), 0.62])
		u += rng.randf_range(0.7, 1.9)
	u = -20.0
	while u < 118.0:
		# Stones along the lip, outside the parapet; the bridge and wheel keep clear.
		# They lie in falls with bare rim between, one big stone among small ones: an even
		# row looks placed.
		var fall := _joint.get_noise_2d(u * 1.7, 140.0)
		if fall > -0.04 and absf(u - 11.0) > 7.6 and absf(u - 70.4) > 4.4:
			var big := rng.randf() < 0.22
			spots.append(
				[u, along(lip, u) + rng.randf_range(0.0, 1.0), LIP_BIG if big else LIP_SMALL]
			)
			u += 0.6 if big else 0.0
		u += rng.randf_range(0.35, 1.5)
	for q in spots:
		var p: Vector2 = d.from_ledge(q[0], q[1])
		if float(b.field_at(b.sd_walk, p.x, p.y)) < 0.9:
			continue
		var s: float = rng.randf_range(0.5, 1.15) * float(q[2])
		var h: float = b.h_at(p.x, p.y)
		if float(q[2]) in [LIP_BIG, LIP_SMALL]:
			# On the snow of the brow, which climbs from the ledge to the rim
			# (_gorge_at), and clear of it: a slope through a stone cuts it in shards.
			var t := (float(q[1]) - along(lip, q[0]) + 1.5) / 2.5
			var inner: Vector2 = d.from_ledge(q[0], along(lip, q[0]) - 1.5)
			var brow := lerpf(b.h_at(inner.x, inner.y), d.ledge_height(q[0]) + 0.34, t)
			h = maxf(h, brow) + 0.3 * s + 0.06
		boulder(
			w3(p.x, p.y, h + 0.05),
			Vector3(s * 1.3, s * 0.85, s * 1.1),
			vary(ROCK * Color(1.15, 1.15, 1.15, 1))
		)
	xf = Transform3D.IDENTITY
	lit = false
	finish(holder, "BrinkRocks")


## Rooms cut into the cliff above the roofs: a shuttered slit, a plank gallery on
## struts, a ladder. People have wedged themselves in wherever there was a hole.
func _dwellings(holder: Node) -> void:
	var i := 0
	for q in b.z["dunkeel"]["dwellings"]:
		var u: float = q[0]
		var j := int(float(q[1]) / STEP_H)
		var at := _cliff_at(u, j)
		for k in range(-3, 4):
			var near := _cliff_at(u + k * 0.5, j + 2)
			if (near - at).dot(Vector3(0.7071, 0, 0.7071)) > 0.0:
				at += Vector3(0.7071, 0, 0.7071) * (near - at).dot(Vector3(0.7071, 0, 0.7071))
		begin_out([at.x, -at.z], at.y)
		KIT.column(st, Transform3D(), -1.7, 1.7, -2.5, 0.05, -0.1, 2.3, 2.1, RUBBLE, BLOCK)
		pierced(
			-1.7,
			1.7,
			-0.1,
			2.1,
			0.08,
			RUBBLE,
			[
				[-1.1, -0.3, [[0.0, 1.75, "cold_door" if q[2] == 0 else "door"]]],
				[0.5, 1.3, [[0.8, 1.5, "slit" if q[2] else "shut"]]],
			]
		)
		box(Vector3(0, -0.12, 0.6), Vector3(4.0, 0.12, 1.3), GREY_OAK)
		for x in [-1.8, 0.0, 1.8]:
			KIT.beam(st, Vector3(x, -0.2, 1.1), Vector3(x, -1.7, -0.1), 0.15, OAK)
			KIT.beam(st, Vector3(x, -0.1, 1.2), Vector3(x, 0.9, 1.2), 0.09, OAK)
		KIT.beam(st, Vector3(-1.95, 0.88, 1.2), Vector3(1.95, 0.88, 1.2), 0.08, GREY_OAK)
		snow_roll(Vector3(-1.95, 0.95, 1.2), Vector3(1.95, 0.95, 1.2), 0.1)
		icicles(Vector3(-1.9, -0.2, 1.22), Vector3(1.9, -0.2, 1.22), 5.0, 0.7)
		for s in [-0.25, 0.25]:
			KIT.beam(st, Vector3(2.1 + s, -5.0, 1.0), Vector3(2.1 + s, 0.6, 0.75), 0.07, GREY_OAK)
		for k in range(12):
			var y := -4.7 + k * 0.42
			KIT.beam(st, Vector3(1.85, y, 0.98), Vector3(2.35, y, 0.98), 0.05, GREY_OAK)
		finish(holder, "Dwelling_%d" % i)
		i += 1

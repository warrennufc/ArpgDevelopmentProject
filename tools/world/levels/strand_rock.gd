extends "res://tools/world/levels/lair_rock.gd"
## Basalt on the Drowned Strand (World & Levels tool, not shipped): the reef at
## the tideline, the banks of the cliff path and wherever a channel has cut the
## headland down to rock. Uneven columns (basalt_field.gd) broken in steps with turf
## between, so the climb to Ballywrack reads as a cliff and not a dune.
## Reference: docs/art/inspiration/reference/act1-drowned-strand.md
## (columnar dolerite). Original work.

const FIELD := preload("res://tools/world/levels/basalt_field.gd")
const PITCH := 0.92
## How far off a landmark's centre its rock reaches, and how high it stands.
const OUTCROPS := {"basalt_reef": [8.0, 1.5], "basalt_cliff": [13.0, 5.5]}

var cells := {}


func build(builder: Object, holder: Node) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 40
	var m := ShaderMaterial.new()
	m.shader = COLUMN_SHADER
	# Paler than the lair: here the rock stands right behind the fights.
	m.set_shader_parameter("rock_color", Color(0.47, 0.47, 0.455))
	m.set_shader_parameter("warm_color", Color(0.5, 0.45, 0.375))
	m.set_shader_parameter("cap_value", 0.8)
	b.save_res(m, "basalt_column_material")
	var solid := m.duplicate() as ShaderMaterial
	solid.set_shader_parameter("merged", true)
	b.save_res(solid, "basalt_rock_material")
	var field: Object = FIELD.new(PITCH)
	for column: Array in field.columns(
		Vector2(b.bx0 + 1, b.by0 + 1), Vector2(b.bx1 - 1, b.by1 - 1)
	):
		var p: Vector2 = column[0]
		if _under_a_wreck(p):
			continue
		var top := _top_at(p)
		if top > -900.0:
			_stand(field, p, column[1], top)
	field.finish(
		solid,
		func(mesh: Mesh, key: String) -> void:
			var rock := MeshInstance3D.new()
			rock.mesh = b.save_res(mesh, "basalt_" + key)
			b.add(holder, rock, "BasaltRock_" + key)
	)
	_talus(holder, m)
	print("strand basalt: %d columns in %d pieces" % [field.count, field.pieces.size()])


## One column, tipped and broken off the way the rest of its block is.
func _stand(field: Object, p: Vector2, cell: Vector2i, top: float) -> void:
	var foot := top - 0.4
	for q: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		foot = minf(foot, float(b.h_at(p.x + q.x, p.y + q.y)) - 0.25)
	if minf(b.lerp_field(b.sd_pool, p.x, p.y), b.lerp_field(b.sd_sea, p.x, p.y)) < 2.0:
		foot = minf(foot, -0.8)  # never short of the water it stands in
	var block := _block(p)
	var slant := Vector2.from_angle(float(block[2]) * TAU) * 0.13 * float(block[1])
	slant += Vector2(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.07, 0.07))
	var lean := Vector2.from_angle(float(block[1]) * 40.0) * 0.045 * float(block[2])
	field.add(cell, top, foot, slant, lean * (top - foot))
	for q: Vector2 in field.outline(cell):
		cells[Vector2i((p + Vector2(q.x, -q.y) * 0.8).round())] = true
	cells[Vector2i(p.round())] = true


## Old wrecks lie on sand: no rock comes up through their ribs.
func _under_a_wreck(p: Vector2) -> bool:
	for lm in b.z["landmarks"]:
		if lm["kind"] in ["galley_ribs", "hulk"]:
			if p.distance_to(Vector2(lm["pos"][0], lm["pos"][1])) < 6.0:
				return true
	return false


## What has fallen from the faces: broken drums lying along their feet.
func _talus(holder: Node, m: Material) -> void:
	var field: Object = FIELD.new(0.68)
	var drums: Array[Mesh] = []
	for column: Array in field.columns(Vector2(3, 3), Vector2(5, 5)):
		if drums.size() < 4:
			var st: SurfaceTool = field.drum(column[1], 0.45 + 0.12 * drums.size())
			st.set_material(m)
			drums.append(b.save_res(st.commit(), "mesh_basalt_drum_%d" % drums.size()))
	var fallen := [[], [], [], []]
	for k in range(60000):
		var p := Vector2(
			rng.randf_range(b.bx0 + 1, b.bx1 - 1), rng.randf_range(b.by0 + 1, b.by1 - 1)
		)
		var walk: float = b.lerp_field(b.sd_walk, p.x, p.y)
		if walk < -1.1 or walk > 2.5 or has(p.x, p.y) or rng.randf() > 0.4:
			continue
		var foot := false
		for q: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			foot = foot or has(p.x + q.x, p.y + q.y)
		if not foot or b.call("_near_marker", p.x, p.y, 1.0):
			continue
		var lie := Basis.from_euler(
			Vector3(rng.randf_range(-1.7, 1.7), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		)
		var size := rng.randf_range(0.35, 1.0)
		fallen[k % 4].append(
			Transform3D(
				lie.scaled(Vector3.ONE * size), w3(p.x, p.y, b.h_at(p.x, p.y) + 0.16 * size)
			)
		)
	for i in range(4):
		b.call("_scatter", holder, "BasaltDrums_%d" % i, drums[i], fallen[i], true)


## True where rock stands, so nothing is planted through it.
func has(x: float, y: float) -> bool:
	return cells.has(Vector2i(Vector2(x, y).round()))


func _top_at(p: Vector2) -> float:
	const NONE := -1000.0
	var walk: float = b.lerp_field(b.sd_walk, p.x, p.y)
	var plank: float = b.lerp_field(b.sd_plank, p.x, p.y)
	if walk < 0.35 or walk > 24.0 or plank < 1.6:
		# Where the floor breaks off into a channel, and under the ends of a
		# crossing, the edge is rock too, set flush.
		var brink := walk > -0.7 and walk <= 24.0 and plank > 0.3 and _fall(p) > 0.4
		brink = brink and float(b.lerp_field(b.sd_pool, p.x, p.y)) < 3.0
		return float(b.h_at(p.x, p.y)) + 0.05 if brink else NONE
	var ground: float = b.h_at(p.x, p.y)
	var sea: float = b.lerp_field(b.sd_pool, p.x, p.y)
	var broad: float = b.noise.get_noise_2d(p.x * 2.2 + 70.0, p.y * 2.2) * 0.5 + 0.5
	# Whole blocks stand or have dropped together, so the ledges run in broken lines.
	var block := _block(p)
	var c: Vector2 = block[0]
	var step: float = (b.noise.get_noise_2d(c.x * 5.0, c.y * 5.0 + 9.0) * 0.5 + 0.5) * 1.3
	step = snappedf(step + 0.75 * float(block[2]), 0.36) + rng.randf_range(-0.05, 0.09)
	var clear: float = b.call("_view_clearance", p.x, p.y)
	# Never above the line of sight from the camera to the floor behind.
	var most: float = (
		float(b.lerp_field(b.floor_h, p.x, p.y)) + 0.25 + maxf(clear - 1.0, 0.0) * 0.55
	)
	var reef := _outcrop_at(p, broad, step)
	if reef > 0.0:
		return clampf(maxf(ground, -0.3) + reef, ground + 0.1, maxf(most, ground + 0.12))
	var cliff := _cliff_path_at(p)
	if sea < 5.0:
		# Channel sides cut through the headland show the rock they are cut in.
		if _fall(p) < (0.3 if p.x > 125.0 else 0.8 - 0.5 * broad):
			return NONE
		return lerpf(ground, _highest(p), 0.8) + 0.12 + 0.35 * step + 0.45 * minf(_fall(p), 2.0)
	# The face beside the path, then broken steps climbing away from it.
	var face := smoothstep(4.2, 1.2, walk)
	var hold := broad + face * 0.3 + cliff * 0.12 - 0.68
	if hold < 0.0 or cliff <= 0.0:
		return NONE
	var brow := maxf(ground, float(b.h_at(p.x, p.y)))
	var away := _outward(p)
	brow = maxf(brow, float(b.h_at(p.x + away.x * 1.7, p.y + away.y * 1.7)))
	var top := lerpf(ground, brow, 0.75 * face) + 0.1 + 0.55 * step * cliff
	if clear > 12.0:
		top += (
			3.4
			* smoothstep(0.42, 0.72, broad)
			* smoothstep(0.4, 2.6, walk)
			* smoothstep(0.0, 0.2, hold)
		)
	if rng.randf() < 0.16:
		top -= rng.randf_range(0.4, 1.3)  # snapped off short, or slid
	return clampf(top, ground + 0.08, maxf(most, ground + 0.12))


## How far a named outcrop (reef, cliff) stands out of the ground here, or 0.
func _outcrop_at(p: Vector2, broad: float, step: float) -> float:
	for lm in b.z["landmarks"]:
		if not OUTCROPS.has(lm["kind"]):
			continue
		var reach: Array = OUTCROPS[lm["kind"]]
		var off := p.distance_to(Vector2(lm["pos"][0], lm["pos"][1])) / float(reach[0])
		var fall := 1.0 - off - (broad - 0.5) * 0.7
		if fall > 0.0:
			return 0.15 + float(reach[1]) * smoothstep(0.0, 0.8, fall) * (0.45 + 0.4 * step)
	return 0.0


func _cliff_path_at(p: Vector2) -> float:
	## 1 beside the climb, 0 more than 13 m from it.
	var near := 1e9
	for path in b.z["paths"]:
		if not path["name"] in ["cliff_path"]:
			continue
		var pts: Array = path["points"]
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var c := Vector2(pts[i + 1][0], pts[i + 1][1])
			near = minf(near, b.seg_closest(p, a, c).x)
	return 1.0 - smoothstep(6.0, 13.0, near)


func _outward(p: Vector2) -> Vector2:
	var dx: float = b.lerp_field(b.sd_walk, p.x + 1, p.y) - b.lerp_field(b.sd_walk, p.x - 1, p.y)
	var dy: float = b.lerp_field(b.sd_walk, p.x, p.y + 1) - b.lerp_field(b.sd_walk, p.x, p.y - 1)
	return Vector2(dx, dy).normalized()


func _fall(p: Vector2) -> float:
	var hx: float = b.h_at(p.x + 1, p.y) - b.h_at(p.x - 1, p.y)
	var hy: float = b.h_at(p.x, p.y + 1) - b.h_at(p.x, p.y - 1)
	return Vector2(hx, hy).length() * 0.5

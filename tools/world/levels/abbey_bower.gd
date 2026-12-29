extends RefCounted
## What the Thorn Abbess has grown (World & Levels tool, not shipped): her great
## blossoms, the petals they drop, the roots that heave the beacon keepers' yard, and
## the crowned bloom she sits before at the foot of the dead tower. The canes are in
## dress_abbey.gd, which owns the dice, the kit and the lamps' list used here.
## Concept view: docs/art/inspiration/2026-12-26-act3-thorn-abbey. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
## Kicked aside where feet go: the share of petals left lying on the worn way.
const ON_THE_WAY := 0.3
## Fallen petals: middle x, y, half widths, how many drifts, petals in each.
const DRIFTS := [
	[97.0, 233.0, 19.0, 15.0, 100, 9],
	[116.0, 129.0, 17.0, 16.0, 62, 7],
	[116.0, 100.0, 20.0, 6.0, 16, 6],
	[138.0, 224.0, 14.0, 7.0, 20, 6],
	[103.0, 68.0, 20.0, 13.0, 14, 5]
]
const WATER := 0.74

var d: Object
var b: Object
var kit: Object
var rng: RandomNumberGenerator


func _init(dresser: Object) -> void:
	d = dresser
	b = d.b
	kit = d.kit
	rng = d.rng


# --- blossoms ------------------------------------------------------------------------


## A bramble flower as big as a shield: five broad crumpled petals, five smaller ones
## inside them, round a heart that burns (abbess_petal.gdshader). `parts` are
## dress_abbey.gd's four surfaces: wood, leaves, hearts, petals.
func great_bloom(parts: Array, at: Vector3, facing: Vector3, r: float) -> void:
	var up := facing.normalized()
	var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var fwd := side.cross(up)
	var turn := rng.randf() * TAU
	for k in range(10):
		var inner := k >= 5
		var a := turn + TAU * (k + (0.5 if inner else 0.0)) / 5.0 + rng.randf_range(-0.1, 0.1)
		var out := side * cos(a) + fwd * sin(a)
		var size := r * (0.55 if inner else 1.0) * rng.randf_range(0.88, 1.1)
		var cup := rng.randf_range(0.45, 0.7) if inner else rng.randf_range(0.1, 0.36)
		var from := at + up * r * (0.05 if inner else 0.014 * (k % 2))
		petal(parts[3], from, [out, up], size, cup, 7 if r < 0.5 else 11)
	var threads := 14 if r < 1.4 else 30
	for k in range(threads):
		var a := TAU * k / threads + rng.randf_range(-0.1, 0.1)
		var out := side * cos(a) + fwd * sin(a)
		var tip := at + (out * rng.randf_range(0.1, 0.27) + up * rng.randf_range(0.2, 0.36)) * r
		if r > 0.6:
			var foot := at + out * r * 0.05
			var mid := foot.lerp(tip, 0.6) + up * r * 0.06
			kit.tube(parts[0], [foot, mid, tip], [r * 0.012, r * 0.008, r * 0.006], {"sides": 3})
		kit.flower(parts[2], tip, r * 0.032)


## One petal lying out from `at` along axes[0], its face to axes[1].
func petal(st: SurfaceTool, at: Vector3, axes: Array, r: float, cup: float, n: int) -> void:
	var out: Vector3 = axes[0]
	var up: Vector3 = axes[1]
	var wide := up.cross(out)
	var tone := Color(rng.randf(), 0, 0)
	var wave := rng.randf() * TAU
	var grid := []
	for j in range(n + 1):
		var v := float(j) / n
		var row := []
		for i in range(n + 1):
			var u := 2.0 * i / n - 1.0
			# Narrow at the claw, widest past the middle, a round, notched and frilled rim.
			var half := 0.6 * pow(sin(PI * (0.08 + 0.66 * v)), 1.15)
			var notch := 0.17 * exp(-u * u * 22.0) + 0.24 * u * u
			var y := v * (1.0 - notch * v * v + 0.035 * sin(u * 11.0 + wave) * v * v)
			var lift := cup * v * v + 0.16 * u * u * v
			lift += 0.075 * v * v * sin(u * 8.0 + wave + v * 3.0)
			lift -= 0.3 * smoothstep(0.62, 1.0, v) + 0.05 * exp(-u * u * 40.0)
			row.append(at + (out * y + wide * u * half + up * lift) * r)
		grid.append(row)
	_sheet(st, grid, up, tone)


func _sheet(st: SurfaceTool, grid: Array, up: Vector3, tone: Color) -> void:
	## A curved leaf of points, shaded smooth, UV from claw to rim.
	var n := grid.size() - 1
	var m: int = (grid[0] as Array).size() - 1
	var normal := func(j: int, i: int) -> Vector3:
		var along: Vector3 = grid[mini(j + 1, n)][i] - grid[maxi(j - 1, 0)][i]
		var across: Vector3 = grid[j][mini(i + 1, m)] - grid[j][maxi(i - 1, 0)]
		var face := along.cross(across)
		if face.length() < 1e-7:
			return up
		return face.normalized() * (1.0 if face.dot(up) > 0.0 else -1.0)
	for j in range(n):
		for i in range(m):
			for q in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				st.set_color(tone)
				st.set_uv(Vector2(float(i + q[1]) / m, float(j + q[0]) / n))
				st.set_normal(normal.call(j + q[0], i + q[1]))
				st.add_vertex(grid[j + q[0]][i + q[1]])


# --- fallen petals ---------------------------------------------------------------------


func fallen_petals(holder: Node) -> void:
	## They come down one by one and the wind sweeps them together: against stones and
	## roots, along the walls, on the black water. Few lie where people walk.
	for s in range(DRIFTS.size()):
		rng.seed = 1820 + s
		var q: Array = DRIFTS[s]
		var foot: Vector3 = b.w3(q[0], q[1], 0.0)
		var st: SurfaceTool = kit.begin()
		var fell := 0
		for k in range(int(q[4])):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf())
			var mid := Vector2(q[0] + cos(a) * r * q[2], q[1] + sin(a) * r * q[3])
			var swept := Vector2.from_angle(0.5 + rng.randfn(0.0, 0.25))
			var heap := rng.randf_range(0.35, 1.0)
			for j in range(int(q[5] * rng.randf_range(0.4, 1.7))):
				var off := swept * rng.randfn(0.0, 1.0) + swept.orthogonal() * rng.randfn(0.0, 0.3)
				if _fallen(st, mid + off * heap, foot):
					fell += 1
		var mesh: Mesh = kit.save([[st, _fallen_mat()]], "petals_%d" % s)
		var id := "Petals_%d" % s
		b.call("_prop_body", holder, id, mesh, Transform3D(Basis(), foot))
		var drawn := holder.get_node(id + "/Mesh") as MeshInstance3D
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		print("petals %d: %d" % [s, fell])


func _fallen(st: SurfaceTool, p: Vector2, foot: Vector3) -> bool:
	var afloat: bool = not d._dry(p.x, p.y, -0.5)
	if not afloat:
		if d._floor_sd(p.x, p.y) > 0.8 or not d._dry(p.x, p.y, 0.3):
			return false
		if rng.randf() < (1.0 - ON_THE_WAY) * smoothstep(0.1, 0.5, d._worn(p.x, p.y)):
			return false
	var level: float = WATER if afloat else float(b.h_at(p.x, p.y)) + 0.025
	var size := 0.1 + 0.2 * pow(rng.randf(), 2.2)
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	turn = turn * Basis(Vector3.RIGHT, rng.randfn(0.0, 0.0 if afloat else 0.16))
	var at: Vector3 = b.w3(p.x, p.y, level) - foot
	# A shallow boat of a petal: claw at one end, a notch at the other, sides curled up.
	var curl := rng.randf_range(0.12, 0.5)
	var twist := rng.randf_range(-0.12, 0.12)
	var grid := []
	for j in range(5):
		var v := j / 4.0
		var row := []
		for i in range(5):
			var u := i * 0.5 - 1.0
			var half := 0.62 * pow(sin(PI * (0.07 + 0.68 * v)), 1.1)
			var y := v * (1.0 - (0.2 * u * u + 0.13 * exp(-u * u * 20.0)) * v)
			var lift := curl * u * u * half + 0.22 * curl * v * v + twist * u * v
			row.append(at + turn * (Vector3(u * half, maxf(lift, 0.0), y - 0.5) * size * 1.5))
		grid.append(row)
	_sheet(st, grid, Vector3.UP, Color(rng.randf(), 0, 0))
	return true


func _fallen_mat() -> Material:
	## The same petals gone out: no light in them, bruised brown at the rim.
	if not d._mats.has("fallen_petal"):
		var m: ShaderMaterial = d._shader_mat("fallen_petal_material", "abbess_petal")
		m.set_shader_parameter("pale", Color(0.66, 0.54, 0.68))
		m.set_shader_parameter("deep", Color(0.4, 0.24, 0.44))
		m.set_shader_parameter("energy", 0.1)
		d._mats["fallen_petal"] = b.save_res(m, "fallen_petal_material")
	return d._mats["fallen_petal"]


# --- roots and the seat --------------------------------------------------------------------


func roots(parts: Array, foot: Vector3, r: float) -> void:
	## Out of the tower's foot and across the fighting ground, sunk to their backs in
	## it: nothing to trip a hero, but every one leads the eye to her.
	for k in range(13):
		var a := deg_to_rad(-62.0 + 19.0 * k + rng.randf_range(-6.0, 6.0))
		var long := rng.randf_range(8.0, 17.0)
		var line := _root_line(foot, [a, r - 0.3, long, rng.randf_range(0.22, 0.4)])
		kit.tube(parts[0], line[0], line[1], {"moss": -0.4, "sides": 7})
		# It splits as it goes, and each fork dives under in its turn.
		for j in range(3):
			var i := rng.randi_range(5, 17)
			var from: Vector3 = line[0][i]
			var out := Vector2(from.x, from.z)
			var way := out.angle() + (0.75 if j % 2 else -0.75) * rng.randf_range(0.6, 1.1)
			var thick: float = float(line[1][i]) * 0.62
			var fork := _root_line(foot, [way, 0.0, rng.randf_range(1.6, 4.2), thick], out)
			kit.tube(parts[0], fork[0], fork[1], {"moss": -0.4, "sides": 5})
		for i in range(4, 19):
			var at: Vector3 = line[0][i]
			var size: float = line[1][i]
			if rng.randf() < 0.55 and size > 0.12:
				var n := Vector3(rng.randf_range(-1, 1), 0.9, rng.randf_range(-1, 1)).normalized()
				var tip := at + n * (size + rng.randf_range(0.12, 0.26))
				kit.tube(parts[0], [at, tip], [size * 0.4, 0.004], {"moss": -0.4, "sides": 4})
			if rng.randf() < 0.22:
				kit.flower(parts[2], at + Vector3(0, size, 0), rng.randf_range(0.05, 0.09))


func _root_line(foot: Vector3, q: Array, start := Vector2.ZERO) -> Array:
	## q: heading, metres out where it starts, length, thickness. Points and radii.
	var wave := rng.randf() * TAU
	var pts := []
	var radii := []
	var n := 22
	for i in range(n):
		var u := i / (n - 1.0)
		var way: float = q[0] + 0.34 * sin(u * 5.0 + wave) * u
		var flat := start + Vector2.from_angle(way) * (float(q[1]) + float(q[2]) * u)
		var ground: float = b.h_at(foot.x + flat.x, -(foot.z + flat.y)) - foot.y
		var size: float = (
			float(q[3]) * (1.0 - 0.72 * pow(u, 0.8)) * (1.0 + 0.12 * sin(u * 31.0 + wave))
		)
		var y := ground + size * 0.2 - 0.3 * size * maxf(sin(u * 17.0 + wave), 0.0)
		y += 0.5 * smoothstep(0.14, 0.0, u) * (1.0 if start == Vector2.ZERO else 0.0)
		# Under the fight they are only ridges in the ground, nothing to step over.
		var clear := _off_the_fight(foot.x + flat.x, -(foot.z + flat.y))
		size = lerpf(minf(size, 0.09), size, clear)
		# In the middle of it they are gone under: a hero on a black root is lost against it.
		y -= 0.3 * smoothstep(0.3, 0.08, clear)
		# The end goes into the earth, it does not stop on top of it.
		pts.append(Vector3(flat.x, y - (size + 0.1) * smoothstep(0.82, 1.0, u), flat.y))
		radii.append(size)
	return [pts, radii]


func _off_the_fight(x: float, y: float) -> float:
	## 0 on the ground the Abbess is fought on, 1 at the paving round the tower's foot.
	for c in b.z["clearings"]:
		if c["name"] == b.z["boss_arena"]["clearing"]:
			var out := Vector2(x - c["center"][0], y - c["center"][1])
			return smoothstep(0.42, 0.7, (out / Vector2(c["radii"][0], c["radii"][1])).length())
	return 1.0


func heaved_flags(holder: Node, foot: Vector3, r: float) -> void:
	## The keepers' yard where the roots came up under it: flags tipped on edge along
	## the tower's foot, between her roots, off the fighting ground.
	rng.seed = 1733
	var stone: SurfaceTool = kit.begin()
	for k in range(34):
		var a := deg_to_rad(rng.randf_range(-75.0, 185.0))
		var out := r + 0.75 + absf(rng.randfn(0.0, 0.8))
		var at := Vector3(cos(a) * out, 0, sin(a) * out)
		at.y = b.h_at(foot.x + at.x, -(foot.z + at.z)) - foot.y + 0.05
		var lean := clampf(1.2 - (out - r) * 0.6, 0.05, 0.42) * rng.randf_range(0.2, 1.0)
		var turn := Basis(Vector3.UP, -a + rng.randf_range(-0.5, 0.5))
		turn = turn * Basis(Vector3.BACK, lean)
		var size := Vector3(rng.randf_range(0.5, 0.95), 0.11, rng.randf_range(0.4, 0.66))
		var tone := Color(0.19, 0.183, 0.185, 0.25) * rng.randf_range(0.75, 1.15)
		tone.a = 0.25
		KIT.box(stone, Transform3D(turn, at), Vector3(0, size.y * 0.3, 0), size, tone)
	var parts := [[stone, d.stone_mat(false)]]
	b.call(
		"_prop_body",
		holder,
		"HeavedFlags",
		kit.save(parts, "heaved_flags"),
		Transform3D(Basis(), foot)
	)


func crown(holder: Node, foot: Vector3, seat: Dictionary) -> void:
	## The bloom that opened behind her when she took root: as wide as a cart is long,
	## held up on her thickest canes. The Abbess herself is not here (PLACEHOLDER, #187).
	kit.rng.seed = 1741
	rng.seed = 1742
	var parts: Array = d._thorn_parts()
	var at := Vector3(seat["pos"][0], 0, -float(seat["pos"][1])) - foot
	var ground: float = b.h_at(seat["pos"][0], seat["pos"][1]) - foot.y
	var r: float = seat["r"]
	at.y = ground + float(seat["height"])
	var face := Vector3(seat["face"][0], seat["face"][1], -float(seat["face"][2])).normalized()
	var across := Vector3.UP.cross(face).normalized()
	great_bloom(parts, at, face, r)
	# Canes rise from both sides, cross behind the flower and arch over its head.
	for k in range(11):
		var s := 1.0 if k % 2 else -1.0
		var wide := rng.randf_range(0.5, 1.15) * r
		var peak := rng.randf_range(0.75, 1.3) * r
		var pts := []
		for i in range(15):
			var t := i / 14.0
			var x := (
				s * wide * cos(t * PI * rng.randf_range(0.86, 0.9)) * (1.0 + 0.25 * sin(t * PI))
			)
			var y := lerpf(ground - 0.4, at.y, smoothstep(0.0, 0.5, t)) + peak * sin(t * PI * 0.8)
			pts.append(
				(
					Vector3(at.x, 0, at.z)
					+ across * x
					- face * (0.35 + 0.25 * sin(t * 7.0 + k))
					+ Vector3(0, y - peak * 0.25 * (1.0 - t), 0)
				)
			)
		d._thorn(parts[0], parts[1], parts[2], pts, rng.randf_range(0.07, 0.19))
	for k in range(6):
		var a := lerpf(-0.35, PI + 0.35, k / 5.0) + rng.randf_range(-0.12, 0.12)
		var p := at + (across * cos(a) + Vector3.UP * sin(a)) * r * rng.randf_range(1.0, 1.2)
		great_bloom(parts, p, face + (p - at) * 0.16, rng.randf_range(0.34, 0.6))
	d.sources.append(["crown", foot + at + face * 1.4])
	d._save_thorn(holder, parts, "Briar_crown", foot)


func thorn_feet(holder: Node, feet: Array) -> void:
	## Where the canes come down on ground the hero could reach they are as solid as they
	## look (QA on PR 345: he could stand inside them).
	for i in range(feet.size()):
		var q: Array = feet[i]
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(q[0], b.h_at(q[0], q[1]) + 1.0, -float(q[1]))
		b.add(holder, body, "ThornFoot_%d" % i)
		var shape := CollisionShape3D.new()
		var trunk := CylinderShape3D.new()
		trunk.radius = q[2]
		trunk.height = 3.0
		shape.shape = trunk
		b.add(body, shape, "Shape")

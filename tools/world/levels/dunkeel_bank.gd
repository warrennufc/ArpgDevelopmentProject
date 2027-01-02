extends "res://tools/world/levels/dunkeel_piece.gd"
## The far bank before Dunkeel (World & Levels tool, not shipped): what grows where the
## road comes off the mountain, the snow the wind has laid round it, and dead grass in odd
## corners of the ledge.
## References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

const PINE := preload("res://tools/world/levels/dunkeel_pine.gd")
const SPLIT := preload("res://tools/world/levels/split_stone.gd")
## Metres between the points of the drifts' mesh.
const CELL := 0.5
## How high each kind stands.
const TALL := {
	"pine": 9.5, "pine_mid": 6.4, "pine_young": 3.6, "birch": 7.0, "thorn": 3.2, "rowan": 5.0
}
## Boulders on the bank: u, v, metres across.
const STONES := [
	[17.9, 41.2, 1.5],
	[18.9, 40.2, 0.8],
	[6.2, 39.6, 1.3],
	[5.3, 40.4, 0.7],
	[23.6, 47.9, 1.8],
	[24.9, 48.8, 0.9],
	[9.4, 52.0, 1.3],
	[-1.6, 47.6, 1.7],
	[0.0, 48.2, 0.8],
	[26.4, 39.6, 1.2],
	[19.6, 35.6, 0.9],
	[-5.0, 38.0, 1.5],
	[2.4, 33.2, 1.1],
	[31.0, 45.4, 1.6],
	[25.6, 57.0, 1.5]
]
## Beds of grass that are wanted where they are: u, v.
const BEDS := [
	[16.6, 35.2],
	[20.2, 49.0],
	[21.8, 41.4],
	[7.6, 47.4],
	[24.4, 53.6],
	[7.2, 36.4],
	[17.2, 42.2],
	[14.4, 58.6],
	[27.0, 60.4],
	[11.4, 60.6]
]
## The road on past the entrance, as dress_dunkeel.gd draws it.
const ROAD_ON := [[17.0, 52.0], [21.0, 58.0], [23.0, 66.0], [22.0, 80.0]]

var grow := PINE.new()
var _mat: ShaderMaterial
var _piles := []  # what the snow banks up against: [u, v, radius, height]


func build(holder: Node, trees: Array) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/world/hold_growth.gdshader")
	b.save_res(_mat, "hold_growth_material")
	_trees(holder, trees)
	_stones(holder)
	_growth(holder)
	_drifts(holder)


# --- trees --------------------------------------------------------------------


## Pines in groups, big over small, with bare birch and thorn between.
func _trees(holder: Node, trees: Array) -> void:
	var spots := {}
	rng.seed = 43
	for t in trees:
		var kind: String = t[0]
		if kind in ["pine", "pine_mid"]:  # two of each, so that no group repeats
			kind += "_a" if rng.randf() < 0.5 else "_b"
		if not spots.has(kind):
			spots[kind] = []
		var s := rng.randf_range(0.86, 1.1)
		var yaw := rng.randf() * TAU
		if not kind.begins_with("pine"):  # their twigs are flat
			yaw = (yaw - PI) * 0.16
		spots[kind].append(b.call("_ground_xf", t[1], t[2], s, yaw, 0.05))
		var at: Vector2 = d.call("to_ledge", t[1], t[2])
		var foot: float = {"pine": 0.75, "pine_mid": 0.6}.get(t[0], 0.42)
		_piles.append([at.x, at.y, foot, foot * 0.62])
	for kind: String in spots:
		b.call("_scatter", holder, kind.to_pascal_case(), _tree(kind), spots[kind], true)


func _tree(kind: String) -> Mesh:
	var tall: float = TALL[kind.trim_suffix("_a").trim_suffix("_b")]
	grow.start(hash("dunkeel " + kind))
	match kind:
		"pine_a":
			grow.pine(tall, 6, 2.7, 6, 0.48)
		"pine_b":
			grow.pine(tall * 0.92, 6, 2.7, 6, 0.36)
		"pine_mid_a":
			grow.pine(tall, 6, 2.0, 5, 0.2)
		"pine_mid_b":
			grow.pine(tall * 0.85, 5, 2.1, 5, 0.26)
		"pine_young":
			grow.pine(tall, 4, 1.4, 5, 0.1)
		_:
			grow.bare_tree(kind, tall)
	return b.save_res(grow.done(_mat), "mesh_" + kind)


func _stones(holder: Node) -> void:
	var o: Vector2 = d.call("from_ledge", 11.0, 40.0)
	begin_out([o.x, o.y], 0.0)
	for q: Array in STONES:
		var p: Vector2 = d.call("from_ledge", q[0], q[1])
		var r: float = q[2] * 0.5
		var half := Vector3(r * 1.3, r * rng.randf_range(0.75, 1.0), r)
		var rock: Array[Plane] = SPLIT.weathered(
			SPLIT.block(half, rng, 0.2, 5, 0.45), r * 0.14, rng
		)
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.25)
		var c := xf.affine_inverse() * w3(p.x, p.y, float(b.h_at(p.x, p.y)) + r * 0.45)
		var tone := vary(Color(0.34, 0.32, 0.33, 0.25), 0.12)
		SPLIT.draw(
			st,
			Transform3D(turn, c),
			rock,
			func(_p: Vector3, _n: Vector3, _i: int) -> Color: return tone
		)
		_piles.append([q[0], q[1], r * 1.15, r * 0.3])
	finish(holder, "BankStones")


# --- grass --------------------------------------------------------------------


## Dead moor grass and bracken standing through the snow: thick beds on the far bank, a
## tussock here and there in odd corners of the ledge.
func _growth(holder: Node) -> void:
	grow.start(41)
	grow.tussock(28, 1.3)
	var grass: Mesh = b.save_res(grow.done(_mat), "mesh_dead_grass")
	grow.start(42)
	grow.bracken(7, 1.05)
	var fern: Mesh = b.save_res(grow.done(_mat), "mesh_dead_bracken")
	var grass_at := []
	var fern_at := []
	rng.seed = 45
	# Beds: some at the feet of trees and stones, some out in the open.
	var beds := []
	for q: Array in _piles:
		if rng.randf() < 0.6:
			var by := (
				(float(q[2]) + rng.randf_range(0.4, 1.2)) * (-1.0 if rng.randf() < 0.5 else 1.0)
			)
			beds.append([q[0] + by, q[1] + rng.randf_range(-1.2, 0.3)])
	beds.append_array(BEDS)
	for k in range(22):
		beds.append([rng.randf_range(-12.0, 38.0), rng.randf_range(32.0, 62.0)])
	for bed: Array in beds:
		var ferny := rng.randf() < 0.16
		var wide := rng.randf_range(0.7, 1.7)
		for k in range(int(wide * rng.randf_range(8.5, 14.0))):
			var off := Vector2(rng.randfn() * 1.25, rng.randfn() * 0.6) * wide * 0.5
			var s := rng.randf_range(0.85, 1.25) * clampf(1.15 - off.length() * 0.3, 0.45, 1.1)
			var p: Vector2 = d.call("from_ledge", bed[0] + off.x, bed[1] + off.y)
			if not _off_the_road(p, s * 1.1):
				continue
			if _before_a_stone(bed[0] + off.x, bed[1] + off.y):
				continue
			var lift := maxf(_drift(p.x, p.y), 0.0) - 0.12
			var at: Transform3D = b.call("_ground_xf", p.x, p.y, s, rng.randf_range(-0.5, 0.5), 0.0)
			at.origin.y += lift
			(fern_at if ferny != (rng.randf() < 0.1) else grass_at).append(at)
	rng.seed = 41
	for k in range(5200):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var walk: float = b.field_at(b.sd_walk, x, y)
		if walk < 0.6 or walk > 22.0 or float(b.field_at(b.sd_sea, x, y)) < 1.0:
			continue
		var at: Vector2 = d.call("to_ledge", x, y)
		if at.y > 26.0 or at.y < 4.0 or rng.randf() > 0.25:
			continue
		if float(b.noise.get_noise_2d(x * 2.4, y * 2.4)) < 0.12:
			continue
		grass_at.append(
			b.call("_ground_xf", x, y, rng.randf_range(0.45, 0.8), rng.randf_range(-0.5, 0.5), 0.1)
		)
	b.call("_scatter", holder, "DeadGrass", grass, grass_at, false)
	b.call("_scatter", holder, "DeadBracken", fern, fern_at, false)


## Room for a tuft `tall` metres high: beside the road, and not before it on the camera's
## side, where it would stand over the hero's feet.
func _off_the_road(p: Vector2, tall: float) -> bool:
	if _walk(p.x, p.y) < 0.55 or float(b.lerp_field(b.sd_sea, p.x, p.y)) < 0.9:
		return false
	var up := p - (d.OUT as Vector2) * tall * 1.2
	return _walk(up.x, up.y) > 0.1


## Whether a tuft would stand before a boulder's or the cairn's face.
func _before_a_stone(u: float, v: float) -> bool:
	for q: Array in STONES + [[14.4, 37.0, 1.8]]:
		if absf(u - q[0]) < float(q[2]) * 0.65 + 0.45 and v > q[1] - 0.2 and v < q[1] + 2.4:
			return true
	return false


# --- drifts -------------------------------------------------------------------


## Metres to the road, on past the entrance too.
func _walk(x: float, y: float) -> float:
	var walk: float = b.lerp_field(b.sd_walk, x, y)
	var at: Vector2 = d.call("to_ledge", x, y)
	for k in range(ROAD_ON.size() - 1):
		var p := Vector2(ROAD_ON[k][0], ROAD_ON[k][1])
		var q := Vector2(ROAD_ON[k + 1][0], ROAD_ON[k + 1][1])
		walk = minf(walk, at.distance_to(Geometry2D.get_closest_point_to_segment(at, p, q)) - 2.3)
	return walk


## How deep the blown snow lies on the ground at a plan point; below zero: none. The wind
## comes from screen left, along the ledge.
func _drift(x: float, y: float) -> float:
	var walk := _walk(x, y)
	var sea: float = b.lerp_field(b.sd_sea, x, y)
	if walk < 0.1 or sea < 0.2:
		return -0.06
	var at: Vector2 = d.call("to_ledge", x, y)
	var n1: float = b.noise.get_noise_2d(at.x * 1.1, at.y * 2.2 + 300.0)
	var n2: float = b.noise.get_noise_2d(at.x * 2.0 + 70.0, at.y * 4.6)
	var deep := 0.65 * smoothstep(-0.1, 0.5, n1)
	# Blown ridges: a long back to the wind, a short lee, in patches.
	var wave := fposmod(at.x * 0.3 + at.y * 0.12 + n1 * 1.5 + n2 * 0.5, 1.0)
	var ridge := wave / 0.74 if wave < 0.74 else (1.0 - wave) / 0.26
	deep += 0.42 * ridge * ridge * (3.0 - 2.0 * ridge) * smoothstep(-0.12, 0.3, n2 + n1 * 0.6)
	# What the carts and the wind have pushed up beside the road.
	deep += 0.26 * smoothstep(0.3, 1.0, walk) * smoothstep(2.6, 1.0, walk) * (0.7 + n2 * 1.4)
	for q: Array in _piles:
		var du: float = at.x - float(q[0])
		var dv: float = at.y - float(q[1])
		var r: float = q[2]
		if absf(dv) > r * 3.5 or du < -r * 4.0 or du > r * 9.0:
			continue
		# A scoop where the wind hits it, a bank behind that tapers away.
		var run := du / (r * 5.0) if du > 0.0 else -du / (r * 1.6)
		var body := exp(-run * run * 2.2 - dv * dv / (r * r * 1.7))
		deep = maxf(deep, deep * 0.5 + float(q[3]) * 1.5 * body)
	return deep * smoothstep(0.25, 1.5, walk) * smoothstep(0.4, 1.8, sea) - 0.05


func _drifts(holder: Node) -> void:
	# The road cairn and the lamp post gather snow as well.
	_piles.append([14.5, 37.0, 0.8, 0.08])
	_piles.append([13.5, 31.6, 0.35, 0.25])
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	surf.set_color(Color(1, 0, 0, 0))  # all snow, see hold_ground.gdshader
	surf.set_uv2(Vector2.ZERO)
	var size := Vector2i(int(52.0 / CELL), int(36.0 / CELL))
	var deep := PackedFloat32Array()
	var top := PackedVector3Array()
	for j in range(size.y + 1):
		for i in range(size.x + 1):
			var p: Vector2 = d.call("from_ledge", -14.0 + i * CELL, 28.0 + j * CELL)
			var h := _drift(p.x, p.y)
			deep.append(h)
			top.append(w3(p.x, p.y, float(b.h_at(p.x, p.y)) + h))
	var row := size.x + 1
	var normals := PackedVector3Array()
	for j in range(size.y + 1):
		for i in range(row):
			var along := top[j * row + mini(i + 1, size.x)] - top[j * row + maxi(i - 1, 0)]
			var out := top[mini(j + 1, size.y) * row + i] - top[maxi(j - 1, 0) * row + i]
			var n := out.cross(along)
			n = (n if n.y > 0.0 else -n).normalized()
			if n.y < 0.87:  # or hold_ground.gdshader takes it for the brink and bares the rock
				n = Vector3(n.x, 0, n.z).normalized() * 0.493 + Vector3.UP * 0.87
			normals.append(n)
	for j in range(size.y):
		for i in range(size.x):
			var k := j * row + i
			var four := [k, k + 1, k + row + 1, k + row]
			if four.all(func(c: int) -> bool: return deep[c] <= 0.0):
				continue
			for c: int in [0, 1, 2, 0, 2, 3]:
				surf.set_normal(normals[four[c]])
				surf.add_vertex(top[four[c]])
	var mesh := surf.commit()
	mesh.surface_set_material(0, load("%s/terrain_material.res" % b.out_dir))
	b.save_res(mesh, "mesh_drifts")
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, node, "Drifts")

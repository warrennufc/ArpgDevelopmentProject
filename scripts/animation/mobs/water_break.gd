class_name WaterBreak
extends Node3D
## A folklore body bursting into seawater: a torn sheet of water leaps up round
## it and falls, drops and kelp fly out, and a dark pool with a rim of foam stays.
##
## Everything is a plain function of time since the burst, so it looks the
## same at any frame rate and comes to a dead stop.

const DROPS := 260
const KELP := 26
const DROP_COLOR := Color(0.10, 0.19, 0.20)
const FOAM_COLOR := Color(0.62, 0.71, 0.69)
const KELP_COLORS: Array[Color] = [
	Color(0.17, 0.18, 0.08), Color(0.12, 0.15, 0.07), Color(0.19, 0.19, 0.11)
]
## Half length and half width of the pool, before its edge wanders.
const POOL_SIZE := Vector2(1.55, 1.2)
## Seconds the leaping sheet lasts.
const SHEET_TIME := 0.62
const STILL_AFTER := 1.6

var _drops: MultiMeshInstance3D
var _kelp: MultiMeshInstance3D
var _pool: MeshInstance3D
var _sheet: MeshInstance3D
var _starts := PackedVector3Array()
var _throws := PackedVector3Array()
## Where the ground lies under each strand of kelp when it lands.
var _beds := PackedFloat32Array()
var _time: float = -1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false
	var drop := SphereMesh.new()
	drop.radius = 0.022
	drop.height = 0.06
	drop.radial_segments = 6
	drop.rings = 3
	_drops = _make_many(drop, DROPS, 0.15)
	_kelp = _make_many(_kelp_mesh(), KELP, 0.4)
	for i in DROPS:
		_drops.multimesh.set_instance_color(i, FOAM_COLOR if i % 3 == 0 else DROP_COLOR)
	for i in KELP:
		_kelp.multimesh.set_instance_color(i, KELP_COLORS[i % KELP_COLORS.size()])
	_pool = _make_part(PlaneMesh.new(), preload("res://scripts/animation/mobs/water_pool.gdshader"))
	_sheet = _make_part(_sheet_mesh(), preload("res://scripts/animation/mobs/water_sheet.gdshader"))


## Bursts out of a body lying along two ends. ground gives the height of the
## ground under a point, for pool and kelp to lie on; without it, it is flat.
func burst(from: Vector3, to: Vector3, ground_height: float, ground := Callable()) -> void:
	_time = 0.0
	global_position = Vector3((from.x + to.x) * 0.5, ground_height, (from.z + to.z) * 0.5)
	var along := (to - from) * 0.5
	along.y = 0.0
	# The pool and the sheet lie along the body.
	var turn := atan2(-along.z, along.x)
	_pool.rotation.y = turn
	_sheet.rotation.y = turn
	_pool.mesh = _pool_mesh(ground)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	_starts.clear()
	_throws.clear()
	_beds.clear()
	for i in DROPS + KELP:
		var out := Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU)
		var spot := along * dice.randf_range(-1.1, 1.1) + out * dice.randf_range(0.0, 0.3)
		spot.y = dice.randf_range(0.1, 0.55)
		_starts.append(spot)
		var fast := 1.0 if i < DROPS else 0.55
		out *= dice.randf_range(0.4, 2.1) * fast
		out.y = dice.randf_range(1.2, 4.2) * fast
		_throws.append(out)
		if i >= DROPS:
			_beds.append(_bed_of(spot, out, ground))
	visible = true
	advance(0.0)


## Takes the water away, ready for another burst.
func clear() -> void:
	_time = -1.0
	visible = false


func is_still() -> bool:
	return _time >= STILL_AFTER


func advance(delta: float) -> void:
	if _time < 0.0 or is_still():
		return
	_time = minf(_time + delta, STILL_AFTER)
	for i in DROPS:
		_drops.multimesh.set_instance_transform(i, _drop_place(i))
	for i in KELP:
		_kelp.multimesh.set_instance_transform(i, _kelp_place(i))
	_pool.set_instance_shader_parameter(&"spread", 1.0 - exp(-_time * 4.0))
	_pool.set_instance_shader_parameter(&"calm", _time / STILL_AFTER)
	_sheet.visible = _time < SHEET_TIME
	_sheet.set_instance_shader_parameter(&"age", _time / SHEET_TIME)


func _drop_place(i: int) -> Transform3D:
	var at := _starts[i] + _throws[i] * _time
	at.y -= 5.5 * _time * _time
	if at.y < 0.02:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO)
	var run := _throws[i] + Vector3.DOWN * (11.0 * _time)
	var size := 0.5 + 1.3 * pow(fposmod(i * 0.618, 1.0), 2.0)
	if i % 3 == 0:
		size *= 0.55
	var look := ProceduralCreature.aim(Vector3.ZERO, run, Vector3(0.31, 0.2, 0.9)).basis
	return Transform3D(look * Basis.from_scale(Vector3(size * 0.8, size * 1.8, size * 0.8)), at)


func _kelp_place(i: int) -> Transform3D:
	var n := DROPS + i
	# Time this strand hits the ground, then it lies there.
	var lands := _lands(_starts[n], _throws[n])
	var t := minf(_time, lands)
	var at := _starts[n] + _throws[n] * t
	at.y = maxf(at.y - 5.5 * t * t, 0.0) + _beds[i] * t / lands + 0.03 + 0.004 * (i % 6)
	var air := 1.0 - t / lands
	var turn := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, air * (2.0 + i % 3))
	return Transform3D(turn.scaled_local(Vector3.ONE * (0.8 + 0.09 * (i % 7))), at)


static func _lands(start: Vector3, throw: Vector3) -> float:
	return (throw.y + sqrt(throw.y * throw.y + 22.0 * start.y)) / 11.0


func _bed_of(start: Vector3, throw: Vector3, ground: Callable) -> float:
	var at := start + throw * _lands(start, throw)
	return _ground_under(Vector3(at.x, 0.0, at.z), ground)


## Height of the ground under a place in this node, from the node up.
func _ground_under(at: Vector3, ground: Callable) -> float:
	if not ground.is_valid():
		return 0.0
	# A pool does not climb steps and rocks.
	return clampf(ground.call(global_position + at) - global_position.y, -0.3, 0.3)


## The sheet of water on the ground, laid over its rise and fall.
func _pool_mesh(ground: Callable) -> ArrayMesh:
	var flat := PlaneMesh.new()
	flat.size = POOL_SIZE * 2.5
	flat.subdivide_width = 13
	flat.subdivide_depth = 9
	var arrays := flat.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y = 0.02 + _ground_under(_pool.basis * points[i], ground)
	arrays[Mesh.ARRAY_VERTEX] = points
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


func _make_many(mesh: Mesh, count: int, rough: float) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = count
	many.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 5, 10))
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = rough
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = skin
	add_child(node)
	return node


## A wavy ribbon, flat on the ground.
static func _kelp_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	tool.set_normal(Vector3.UP)
	for i in 11:
		var t := i / 10.0
		var bend := sin(t * 7.0) * 0.09
		var wide := 0.055 * sin(PI * (0.12 + 0.88 * t)) + 0.008
		tool.add_vertex(Vector3(bend - wide, 0.0, t * 0.8 - 0.4))
		tool.add_vertex(Vector3(bend + wide, 0.0, t * 0.8 - 0.4))
	return tool.commit()


func _make_part(mesh: Mesh, shader: Shader) -> MeshInstance3D:
	var skin := ShaderMaterial.new()
	skin.shader = shader
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 1.0
	add_child(node)
	return node


## A ring standing round the body: u runs round it, v from the ground to the lip.
static func _sheet_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 122
	var up := 4
	for i in around + 1:
		for k in up + 1:
			var a := TAU * i / around
			tool.set_uv(Vector2(float(i) / around, float(k) / up))
			tool.set_normal(Vector3(cos(a), 0.3, sin(a)).normalized())
			tool.add_vertex(Vector3(cos(a), float(k) / up, sin(a)))
	for i in around:
		for k in up:
			var at := i * (up + 1) + k
			for corner: int in [0, up + 1, 1, 1, up + 1, up + 2]:
				tool.add_index(at + corner)
	return tool.commit()

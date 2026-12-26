class_name WaterBreak
extends Node3D
## PLACEHOLDER effect: a folklore body bursting into seawater and kelp.
##
## Everything is a plain function of time since the burst, so it looks the
## same at any frame rate and comes to a dead stop. Art and VFX replace it.

const DROPS := 260
const KELP := 26
const DROP_COLOR := Color(0.14, 0.27, 0.29)
const KELP_COLOR := Color(0.2, 0.23, 0.09)
const POOL_COLOR := Color(0.1, 0.2, 0.21, 0.8)
const STILL_AFTER := 1.6

var _drops: MultiMeshInstance3D
var _kelp: MultiMeshInstance3D
var _pool: MeshInstance3D
var _starts := PackedVector3Array()
var _throws := PackedVector3Array()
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
	_drops = _make_many(drop, DROPS, DROP_COLOR, 0.15)
	_kelp = _make_many(_kelp_mesh(), KELP, KELP_COLOR, 0.4)
	_pool = MeshInstance3D.new()
	_pool.mesh = _pool_mesh()
	var wet := StandardMaterial3D.new()
	wet.albedo_color = POOL_COLOR
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.08
	_pool.material_override = wet
	add_child(_pool)


## Bursts out of a body lying along two ends.
func burst(from: Vector3, to: Vector3, ground_height: float) -> void:
	_time = 0.0
	global_position = Vector3((from.x + to.x) * 0.5, ground_height, (from.z + to.z) * 0.5)
	var along := (to - from) * 0.5
	along.y = 0.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	_starts.clear()
	_throws.clear()
	for i in DROPS + KELP:
		var out := Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU)
		var spot := along * dice.randf_range(-1.1, 1.1) + out * dice.randf_range(0.0, 0.3)
		spot.y = dice.randf_range(0.1, 0.55)
		_starts.append(spot)
		var fast := 1.0 if i < DROPS else 0.55
		out *= dice.randf_range(0.4, 2.1) * fast
		out.y = dice.randf_range(1.2, 4.2) * fast
		_throws.append(out)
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
	var spread := 1.0 - exp(-_time * 4.0)
	_pool.scale = Vector3(0.35 + spread * 0.95, 1.0, 0.35 + spread * 0.95)


func _drop_place(i: int) -> Transform3D:
	var at := _starts[i] + _throws[i] * _time
	at.y -= 5.5 * _time * _time
	if at.y < 0.02:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO)
	var run := _throws[i] + Vector3.DOWN * (11.0 * _time)
	var size := 0.5 + 1.3 * pow(fposmod(i * 0.618, 1.0), 2.0)
	var look := ProceduralCreature.aim(Vector3.ZERO, run, Vector3(0.31, 0.2, 0.9)).basis
	return Transform3D(look * Basis.from_scale(Vector3(size, size * 1.5, size)), at)


func _kelp_place(i: int) -> Transform3D:
	var n := DROPS + i
	# Time this strand hits the ground, then it lies there.
	var up := _throws[n].y
	var lands := (up + sqrt(up * up + 22.0 * _starts[n].y)) / 11.0
	var t := minf(_time, lands)
	var at := _starts[n] + _throws[n] * t
	at.y = maxf(at.y - 5.5 * t * t, 0.02 + 0.004 * (i % 6))
	var air := 1.0 - t / lands
	var turn := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, air * (2.0 + i % 3))
	return Transform3D(turn.scaled_local(Vector3.ONE * (0.8 + 0.09 * (i % 7))), at)


func _make_many(mesh: Mesh, count: int, color: Color, rough: float) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = count
	many.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 5, 10))
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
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


## A lobed puddle rather than a perfect disc.
static func _pool_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for i in 48:
		for k: int in [-1, i, i + 1]:
			if k < 0:
				tool.add_vertex(Vector3(0.0, 0.012, 0.0))
				continue
			var a := TAU * k / 48.0
			var r := 1.35 + 0.16 * sin(a * 3.0 + 0.6) + 0.1 * sin(a * 5.0) + 0.05 * sin(a * 11.0)
			tool.add_vertex(Vector3(cos(a) * r, 0.012, sin(a) * r * 0.85))
	return tool.commit()

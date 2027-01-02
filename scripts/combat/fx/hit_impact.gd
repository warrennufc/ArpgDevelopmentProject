class_name HitImpact
extends MultiMeshInstance3D
## The flash where a heavy blow bites: a slash and spikes along the blow, at full
## size within three frames and gone in a seventh of a second (spec 0008).
##
## One mesh for all of them, from a fixed pool, so a blow makes no node. Between
## blows nothing is drawn.

const SHADER := preload("res://scripts/combat/fx/hit_impact.gdshader")
## More than the seven one swing reaches. The oldest gives way.
const POOL := 16

## How long each is, in metres.
var metres_of := PackedFloat32Array()

var _life: float = HitTable.block(&"impact")["seconds"]
## Seconds each has been alight.
var _ages := PackedFloat32Array()
## What the shader is told of each: its way (x, z), its age from 0 to 1, its own number.
var _told := PackedColorArray()
var _next := 0


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# They may be anywhere in the zone, so there is no box worth culling by.
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	# Over the spray, and under the red rings, which start at 0.
	paint.render_priority = -1
	paint.set_shader_parameter(&"grown", HitTable.block(&"impact")["grow_seconds"] / _life)
	var quad := QuadMesh.new()
	# The struck point is 0.3 of the way along it, as the shader has it.
	quad.center_offset = Vector3(0.2, 0.0, 0.0)
	quad.material = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = POOL
	_ages.resize(POOL)
	metres_of.resize(POOL)
	_told.resize(POOL)
	clear()


func clear() -> void:
	_ages.fill(INF)
	multimesh.visible_instance_count = 0


## Lights one at a struck point, metres long, along the blow. It is drawn nearer metres
## closer to the camera: enough to leave the struck body, and no more, so that it stays
## behind a hero who strikes away from the camera.
func flash(at: Vector3, way: Vector3, metres: float, nearer: float) -> void:
	if metres <= 0.0:
		return
	_ages[_next] = 0.0
	metres_of[_next] = metres
	_told[_next] = Color(way.x, way.z, 0.0, randf())
	var place := Transform3D(Basis.from_scale(Vector3(metres, nearer, metres)), at)
	multimesh.set_instance_transform(_next, place)
	multimesh.set_instance_custom_data(_next, _told[_next])
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next + 1)
	_next = (_next + 1) % POOL


## How many are alight.
func alight() -> int:
	var count := 0
	for age in _ages:
		count += int(age < _life)
	return count


func _process(delta: float) -> void:
	if multimesh.visible_instance_count == 0:
		return
	if alight() == 0:
		clear()
		_next = 0
		return
	# Drawn as old as it is now, so the first frame shows its start.
	for i in multimesh.visible_instance_count:
		_told[i].b = minf(_ages[i] / _life, 1.0)
		multimesh.set_instance_custom_data(i, _told[i])
		_ages[i] += delta

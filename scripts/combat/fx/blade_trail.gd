class_name BladeTrail
extends MeshInstance3D
## The glowing crescent a fast blade leaves in the air (blade_trail.gdshader). It follows
## the blade itself, so what is seen is where the blow went. Feed it with follow() once
## a drawn frame.

const SHADER := preload("res://assets/shaders/blade_trail.gdshader")

## Seconds a streak stays, and its strength where it is newest.
@export var lasts := 0.2
@export var strength := 1.0
## Extra points laid on a curve between two frames, so a fast sweep is round.
@export var between := 5

var _mesh := ImmediateMesh.new()
## Each point: outer end, inner end, age in seconds.
var _outer := PackedVector3Array()
var _inner := PackedVector3Array()
var _ages := PackedFloat32Array()
## How strong the streak was made at each point, 0 to 1.
var _made := PackedFloat32Array()


func _ready() -> void:
	mesh = _mesh
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	material_override = paint


func clear() -> void:
	_outer.clear()
	_inner.clear()
	_ages.clear()
	_made.clear()
	_mesh.clear_surfaces()


## Moves on by one drawn frame. The blade's two ends join the streak as strongly as it
## cuts now, 0 (not at all) to 1.
func follow(delta: float, cuts: float, outer: Vector3, inner: Vector3) -> void:
	for i in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > lasts:
		_ages.remove_at(0)
		_made.remove_at(0)
		_outer.remove_at(0)
		_inner.remove_at(0)
	if cuts > 0.0:
		_outer.append(outer)
		_inner.append(inner)
		_ages.append(0.0)
		_made.append(cuts)
	_draw()


func _draw() -> void:
	_mesh.clear_surfaces()
	var last := _ages.size() - 1
	if last < 1:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in last:
		for step in between + int(i == last - 1):
			var t := float(step) / between
			var fresh := 1.0 - lerpf(_ages[i], _ages[i + 1], t) / lasts
			fresh = clampf(fresh, 0.0, 1.0)
			_mesh.surface_set_color(Color(1, 1, 1, lerpf(_made[i], _made[i + 1], t) * strength))
			_mesh.surface_set_uv(Vector2(1.0, fresh))
			_mesh.surface_add_vertex(_curve(_outer, i, t))
			_mesh.surface_set_uv(Vector2(0.0, fresh))
			_mesh.surface_add_vertex(_curve(_inner, i, t))
	_mesh.surface_end()


static func _curve(points: PackedVector3Array, i: int, t: float) -> Vector3:
	var before := points[maxi(i - 1, 0)]
	var after := points[mini(i + 2, points.size() - 1)]
	return points[i].cubic_interpolate(points[i + 1], before, after, t)

class_name AttackRing
extends Node3D
## Red ground warning of a heavy blow: the full outline from the first frame and
## a fill that grows to meet it on the tick the blow lands.

const COLOUR := Color(0.878, 0.208, 0.169)

var _outline := MeshInstance3D.new()
var _fill := MeshInstance3D.new()
var _total := 1.0
var _left := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ring := TorusMesh.new()
	ring.rings = 64
	ring.ring_segments = 8
	_outline.mesh = ring
	_outline.scale.y = 0.15
	_outline.material_override = _flat(0.9)
	var disc := CylinderMesh.new()
	disc.height = 0.01
	disc.radial_segments = 48
	_fill.mesh = disc
	_fill.material_override = _flat(0.45)
	for part in [_outline, _fill]:
		part.add_to_group(&"no_flash")
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	hide()


func warn(at: Vector3, radius: float, seconds: float) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.02)
	var ring := _outline.mesh as TorusMesh
	ring.outer_radius = radius
	ring.inner_radius = radius - 0.07
	var disc := _fill.mesh as CylinderMesh
	disc.top_radius = radius
	disc.bottom_radius = radius
	_total = maxf(seconds, 0.001)
	_left = seconds
	_grow()
	show()


func _process(delta: float) -> void:
	if visible:
		_left = maxf(_left - delta, 0.0)
		_grow()


func _grow() -> void:
	var share := maxf(1.0 - _left / _total, 0.001)
	_fill.scale = Vector3(share, 1.0, share)


static func _flat(alpha: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(COLOUR, alpha)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return paint

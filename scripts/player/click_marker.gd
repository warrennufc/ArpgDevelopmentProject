class_name ClickMarker
extends Node3D
## PLACEHOLDER (issue #69): plain ground disc shown where the player clicked
## to move (Spec 0001).
##
## It shrinks and fades over [member lifetime] seconds, then frees itself.
## Art will replace the disc with a proper decal later.

## Seconds before the marker disappears.
@export var lifetime: float = 0.4
## Disc radius in metres at spawn.
@export var radius: float = 0.35
@export var color := Color(0.95, 0.75, 0.35, 0.8)

var _age := 0.0
var _material := StandardMaterial3D.new()


func _ready() -> void:
	# It never moves and shrinks in _process, so physics interpolation would
	# only show the shrink a tick late (and slide it in from the origin).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.01
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.mesh = disc
	mesh.material_override = _material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _process(delta: float) -> void:
	_age += delta
	var t := progress(_age, lifetime)
	scale = Vector3.ONE * (1.0 - 0.5 * t)
	_material.albedo_color.a = color.a * (1.0 - t)
	if t >= 1.0:
		queue_free()


## Fraction of the marker's life used up, from 0 to 1.
static func progress(age: float, total: float) -> float:
	if total <= 0.0:
		return 1.0
	return clampf(age / total, 0.0, 1.0)

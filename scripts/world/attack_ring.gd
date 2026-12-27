class_name AttackRing
extends Node3D
## Red ground warning of a blow: the full outline from the first frame and a fill
## that grows to meet it on the tick the blow lands. The red line's outer edge is
## the edge of the blow. A thin dark edge on both sides of the line keeps it
## readable on red, fire-lit ground (#235).

## A normal mob's ring is lighter than a heavy one, so that a bruiser's still
## stands out among a pack's (spec 0007).
enum Style { NORMAL, HEAVY }

const COLOUR := Color(0.878, 0.208, 0.169)
## Metres the line is wide, and how strong the line and the fill are.
const LOOKS := {
	Style.NORMAL: {"line_width": 0.04, "line": 0.75, "fill": 0.10},
	Style.HEAVY: {"line_width": 0.07, "line": 0.9, "fill": 0.45},
}
const EDGE_COLOUR := Color(0.02, 0.015, 0.015)
const EDGE_WIDTH := 0.03
const EDGE_STRENGTH := 0.7

var _line := _add_part(_torus())
var _outer_edge := _add_part(_torus())
var _inner_edge := _add_part(_torus())
var _fill := _add_part(_disc())
var _total := 1.0
var _left := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_paint(_outer_edge, EDGE_COLOUR, EDGE_STRENGTH)
	_paint(_inner_edge, EDGE_COLOUR, EDGE_STRENGTH)
	# See-through parts in one place have no order of their own: the fill goes
	# under the edges, and the red line over everything.
	_outer_edge.material_override.render_priority = 1
	_inner_edge.material_override.render_priority = 1
	_line.material_override.render_priority = 2
	hide()


func warn(at: Vector3, radius: float, seconds: float, style := Style.HEAVY) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.02)
	var look: Dictionary = LOOKS[style]
	var inside: float = radius - look["line_width"]
	_band(_line, inside, radius)
	_band(_outer_edge, radius, radius + EDGE_WIDTH)
	_band(_inner_edge, inside - EDGE_WIDTH, inside)
	_paint(_line, COLOUR, look["line"])
	_paint(_fill, COLOUR, look["fill"])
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


func _add_part(mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _flat(1.0)
	part.add_to_group(&"no_flash")
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


static func _torus() -> TorusMesh:
	var ring := TorusMesh.new()
	ring.rings = 64
	ring.ring_segments = 8
	return ring


static func _disc() -> CylinderMesh:
	var disc := CylinderMesh.new()
	disc.height = 0.01
	disc.radial_segments = 48
	return disc


static func _band(part: MeshInstance3D, inner: float, outer: float) -> void:
	var ring := part.mesh as TorusMesh
	# In this order the two never meet, which the mesh refuses.
	if outer > ring.inner_radius + 0.001:
		ring.outer_radius = outer
		ring.inner_radius = inner
	else:
		ring.inner_radius = inner
		ring.outer_radius = outer
	# As good as flat on the ground.
	part.scale.y = 0.15


static func _paint(part: MeshInstance3D, colour: Color, strength: float) -> void:
	(part.material_override as StandardMaterial3D).albedo_color = Color(colour, strength)


static func _flat(alpha: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(COLOUR, alpha)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return paint

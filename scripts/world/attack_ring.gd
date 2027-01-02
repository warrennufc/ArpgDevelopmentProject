class_name AttackRing
extends MeshInstance3D
## Red ground warning of a blow: the full outline from the first frame and a fill
## that grows to meet it on the tick the blow lands. The red line's outer edge is
## the edge of the blow. A thin dark edge on both sides of the line keeps it
## readable on red, fire-lit ground (#235, #396).
##
## It lies over the ground like a cloth, so that no part of it is lost in a slope
## (#267). It takes the ground's heights once, when the warning starts, because the
## circle never moves after that. Seen from above it is always the exact circle.

## A normal mob's ring has a thinner, fainter line and a dark fill, so that a
## bruiser's, with its bright one, still stands out among a pack's (spec 0007).
enum Style { NORMAL, HEAVY }

const SHADER := preload("res://assets/shaders/attack_ring.gdshader")
const COLOUR := Color(0.878, 0.208, 0.169)
const DARK_RED := Color(0.45, 0.03, 0.03)
## Metres the line is wide, and how strong the line and the fill are. A bright fill
## is a big blow, a dark one a small blow: light red is lost on fire-lit ground (#396).
const LOOKS := {
	Style.NORMAL: {"line_width": 0.04, "line": 0.75, "fill": 0.45, "fill_colour": DARK_RED},
	Style.HEAVY: {"line_width": 0.07, "line": 0.9, "fill": 0.45, "fill_colour": COLOUR},
}
const EDGE_COLOUR := Color(0.02, 0.015, 0.015)
const EDGE_WIDTH := 0.04
const EDGE_STRENGTH := 0.95

## Every ring, for what must stay out of its way on the screen ([LootLabels]).
const GROUP := &"attack_rings"
const WORLD := 1
## Metres it floats above the ground.
const LIFT := 0.03
## Metres of mesh past the outer edge, for that edge's soft pixel.
const MARGIN := 0.02
## The most metres between two measured heights: along the line, and in the fill.
const LINE_STEP := 0.1
const FILL_STEP := 0.25
## Ground steeper than anyone can stand on, or further up or down from the point
## before it than a 45 degree slope plus a stair, is a wall, a cliff or a ledge.
## The cloth runs on level there instead of climbing it or hanging down it.
const STEEPEST := 50.0
const STAIR := 0.15
## Metres in which the ground under the mob's feet is looked for. A round body rests
## above a slope: the crab's feet are 0.37 m off the ground at 45 degrees.
const FEET_REACH := 1.0

static var _level_enough := cos(deg_to_rad(STEEPEST))
static var _known_ways := {}
static var _known_corners := {}

## The fill, the dark edges and the line, painted in that order on the one mesh.
## Being passes of their own, every ring's line lies over every other ring's fill.
var _passes: Array[ShaderMaterial] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D
var _middle := Vector3.ZERO
## The edge of the blow in metres, and the last two rings of the cloth, on both sides of it.
var _radius := 0.0
var _line_width := 0.0
var _inside := PackedVector3Array()
var _past := PackedVector3Array()
var _total := 1.0
var _left := 0.0


func _init() -> void:
	mesh = ArrayMesh.new()
	for part in 3:
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		paint.render_priority = part
		paint.set_shader_parameter(&"part", part)
		if part:
			_passes[part - 1].next_pass = paint
		_passes.append(paint)
	_set_paint(&"line_colour", COLOUR)
	_set_paint(&"edge_colour", EDGE_COLOUR)
	_set_paint(&"edge_width", EDGE_WIDTH)
	_set_paint(&"edge_strength", EDGE_STRENGTH)
	material_override = _passes[0]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(&"no_flash")
	add_to_group(GROUP)
	_ray.collision_mask = WORLD


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()


## Warns of a blow round [param at], from a mob with its feet at [param feet]. Call
## it in a physics tick: it asks the physics world where the ground is.
func warn(feet: Vector3, at: Vector3, radius: float, seconds: float, style := Style.HEAVY) -> void:
	_radius = radius
	_space = get_world_3d().direct_space_state
	_middle = _walk(_ground(feet, feet.y, FEET_REACH), at)
	global_transform = Transform3D(Basis.IDENTITY, _middle)
	var look: Dictionary = LOOKS[style]
	_set_paint(&"radius", radius)
	_line_width = look["line_width"]
	_set_paint(&"line_width", _line_width)
	_set_paint(&"line_strength", look["line"])
	_set_paint(&"fill_strength", look["fill"])
	_set_paint(&"fill_colour", look["fill_colour"])
	_lay(radius, radius - look["line_width"] - EDGE_WIDTH)
	_total = maxf(seconds, 0.001)
	_left = seconds
	_grow()
	show()


## The middle of the red line as it lies on the ground, as a closed line in the world. Empty
## while nothing is warned of.
func line() -> PackedVector3Array:
	var points := PackedVector3Array()
	if not is_visible_in_tree() or _past.is_empty():
		return points
	var inner := Vector2(_inside[0].x, _inside[0].z).length()
	var outer := Vector2(_past[0].x, _past[0].z).length()
	var share := (_radius - _line_width / 2.0 - inner) / (outer - inner)
	for i in _past.size() + 1:
		var at := i % _past.size()
		points.append(_middle + Vector3.UP * LIFT + _inside[at].lerp(_past[at], share))
	return points


func line_width() -> float:
	return _line_width


func _process(delta: float) -> void:
	if visible:
		_left = maxf(_left - delta, 0.0)
		_grow()


func _grow() -> void:
	_set_paint(&"share", 1.0 - _left / _total)


func _set_paint(parameter: StringName, value: Variant) -> void:
	for paint in _passes:
		paint.set_shader_parameter(parameter, value)


## Builds the cloth: rings of points round the middle, each at the ground's height.
## The line and its edges lie between the last two rings, [param inside] and just
## past [param radius].
func _lay(radius: float, inside: float) -> void:
	var spokes := ceili(TAU * radius / LINE_STEP / 8.0) * 8
	var fills := maxi(ceili(inside / FILL_STEP), 1)
	var points := PackedVector3Array([Vector3.UP * LIFT])
	var last := PackedVector3Array()
	last.resize(spokes)
	last.fill(Vector3.ZERO)
	var last_out := 0.0
	var from_middle := PackedVector2Array([Vector2.ZERO])
	var ways := _ways(spokes)
	for ring in fills + 1:
		var out := inside * (ring + 1) / fills if ring < fills else radius + EDGE_WIDTH + MARGIN
		_inside = last
		last = _ring_points(out, ways, last, out - last_out + STAIR, ring >= fills - 1)
		last_out = out
		points.append_array(Transform3D(Basis.IDENTITY, Vector3.UP * LIFT) * last)
		var outs := PackedVector2Array()
		outs.resize(spokes)
		outs.fill(Vector2(out, 0.0))
		from_middle.append_array(outs)
	_past = last
	_space = null
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_TEX_UV] = from_middle
	parts[Mesh.ARRAY_INDEX] = _corners(spokes, fills + 1)
	var cloth := mesh as ArrayMesh
	cloth.clear_surfaces()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)


## The ground at [param to], found by feeling the way there from [param from].
func _walk(from: Vector3, to: Vector3) -> Vector3:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var steps := maxi(ceili(way.length() / FILL_STEP), 1)
	var here := from
	for i in steps:
		here = _ground(from + way * (i + 1) / steps, here.y, way.length() / steps + STAIR)
	return here


## One ring of points, each no more than [param climb] above or below its neighbour
## in the [param last] ring. Under the line every point is measured; in the fill
## only as many as [constant FILL_STEP] asks for, with the rest in between.
func _ring_points(
	out: float, ways: PackedVector3Array, last: PackedVector3Array, climb: float, exact: bool
) -> PackedVector3Array:
	var spokes := ways.size()
	var skip := 1
	while not exact and skip < 8 and TAU * out / spokes * skip * 2 <= FILL_STEP:
		skip *= 2
	var ring := PackedVector3Array()
	ring.resize(spokes)
	for i in range(0, spokes, skip):
		var level := last[i].y + _middle.y
		ring[i] = _ground(_middle + ways[i] * out, level, climb) - _middle
	if skip == 1:
		return ring
	for i in spokes:
		if i % skip:
			var before := i - i % skip
			var point := ways[i] * out
			var after := ring[(before + skip) % spokes].y
			point.y = lerpf(ring[before].y, after, float(i % skip) / skip)
			ring[i] = point
	return ring


## The ground over or under [param place], no more than [param climb] from
## [param level]. Where there is none to stand on, it stays at that level.
func _ground(place: Vector3, level: float, climb: float) -> Vector3:
	_ray.from = Vector3(place.x, level + climb, place.z)
	_ray.to = Vector3(place.x, level - climb, place.z)
	var ground := _space.intersect_ray(_ray)
	if ground and ground["normal"].y >= _level_enough:
		return ground["position"]
	return Vector3(place.x, level, place.z)


## The direction of every spoke, kept for the next ring of the same size.
static func _ways(spokes: int) -> PackedVector3Array:
	if not _known_ways.has(spokes):
		var ways := PackedVector3Array()
		for i in spokes:
			ways.append(Vector3.RIGHT.rotated(Vector3.UP, i * TAU / spokes))
		_known_ways[spokes] = ways
	return _known_ways[spokes]


## Which points make the triangles, kept for the next ring of the same size.
static func _corners(spokes: int, rings: int) -> PackedInt32Array:
	var key := Vector2i(spokes, rings)
	if not _known_corners.has(key):
		var corners := PackedInt32Array()
		for i in rings * spokes:
			var next := i + 1 if (i + 1) % spokes else i + 1 - spokes
			var a := 1 + i
			var b := 1 + next
			if i < spokes:
				corners.append_array([0, a, b])
			else:
				corners.append_array([a - spokes, a, b, a - spokes, b, b - spokes])
		_known_corners[key] = corners
	return _known_corners[key]

class_name ChartView
extends Control
## Shows a [ZoneChart] with the hero in the middle and the top of the screen at the top,
## used small in the corner and large over the fight.

const SHADER := preload("res://assets/shaders/ui_chart.gdshader")
const FOE := Color("d9604a")
const INK := Color("c9a25e")
const HERO := Color("fff1cf")

@export var pixels_a_metre := 4.0
## Shows the names of townsfolk beside their marks.
var names := false
var chart: ZoneChart
var hero := Vector2.ZERO
var hero_yaw := 0.0
## Camera yaw in radians: the map is turned as the world is seen.
var turned := PI / 4.0
var foes: PackedVector2Array = []

var _ground := MeshInstance2D.new()
var _edges := MeshInstance2D.new()
var _marks := Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	for part: MeshInstance2D in [_ground, _edges]:
		part.material = ShaderMaterial.new()
		(part.material as ShaderMaterial).shader = SHADER
		add_child(part)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


func show_chart(what: ZoneChart, ground: Color, edge: Color) -> void:
	chart = what
	visible = chart != null
	if chart == null:
		return
	_ground.mesh = chart.ground
	_edges.mesh = chart.edges
	for part: Array in [[_ground, ground, 0.45], [_edges, edge, 0.0]]:
		var look := (part[0] as MeshInstance2D).material as ShaderMaterial
		look.set_shader_parameter(&"seen", chart.seen)
		var box := chart.bounds
		look.set_shader_parameter(
			&"bounds", Vector4(box.position.x, box.position.y, box.size.x, box.size.y)
		)
		look.set_shader_parameter(&"ink", part[1])
		look.set_shader_parameter(&"grain", part[2])


func follow(at: Vector3, yaw: float, mobs: Array) -> void:
	hero = Vector2(at.x, at.z)
	hero_yaw = yaw
	foes.clear()
	for mob: Node3D in mobs:
		foes.append(Vector2(mob.global_position.x, mob.global_position.z))
	var view := to_screen()
	_ground.transform = view
	_edges.transform = view
	_marks.queue_redraw()


## From plan metres to this control's pixels.
func to_screen() -> Transform2D:
	var turn := Transform2D(turned, Vector2.ONE * pixels_a_metre, 0.0, Vector2.ZERO)
	return Transform2D(turn.x, turn.y, size / 2.0 - turn.basis_xform(hero))


func _draw_marks() -> void:
	if chart == null:
		return
	var view := to_screen()
	for mark in chart.marks:
		if chart.is_seen(mark["at"]):
			_draw_mark(view * (mark["at"] as Vector2), mark["kind"], mark["name"])
	for foe in foes:
		if chart.is_seen(foe):
			_marks.draw_circle(view * foe, 4.2, Color(0, 0, 0, 0.7), true, -1, true)
			_marks.draw_circle(view * foe, 3.0, FOE, true, -1, true)
	# The player's front is -Z.
	var way := (turned_way(hero_yaw)).normalized()
	var side := way.orthogonal()
	var at := size / 2.0
	var arrow := PackedVector2Array(
		[at + way * 11.0, at - way * 7.0 + side * 7.0, at - way * 3.0, at - way * 7.0 - side * 7.0]
	)
	_marks.draw_colored_polygon(arrow, HERO)
	arrow.append(arrow[0])
	_marks.draw_polyline(arrow, Color(0.1, 0.07, 0.04), 1.5, true)


func turned_way(yaw: float) -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw)).rotated(turned)


func _draw_mark(at: Vector2, kind: String, name: String) -> void:
	match kind:
		"waypoint":
			# A beacon stone: what M's world lights its roads with.
			_diamond(at, 11.0, Color("161210"), Color("8fc3e6"))
			_diamond(at, 5.0, Color("cfe9fb"), Color("cfe9fb"))
		"way_on", "way_back":
			var color := UiLook.BRIGHT if kind == "way_on" else UiLook.QUIET
			_marks.draw_arc(at + Vector2(0, 3), 8.0, PI, TAU, 16, Color(0, 0, 0, 0.8), 6.0, true)
			_marks.draw_arc(at + Vector2(0, 3), 8.0, PI, TAU, 16, color, 2.5, true)
			for side: float in [-8.0, 8.0]:
				_marks.draw_line(at + Vector2(side, 3), at + Vector2(side, 10), color, 2.5, true)
		"service":
			_diamond(at, 6.0, Color("161210"), INK)
			if names and name != "":
				UiLook.write(_marks, at + Vector2(0, 24), name, 17, UiLook.TEXT, null, 6)


func _diamond(at: Vector2, half: float, fill: Color, line: Color) -> void:
	var points := PackedVector2Array(
		[at - Vector2(0, half), at + Vector2(half, 0), at + Vector2(0, half), at - Vector2(half, 0)]
	)
	_marks.draw_colored_polygon(points, fill)
	points.append(points[0])
	_marks.draw_polyline(points, line, 2.0, true)

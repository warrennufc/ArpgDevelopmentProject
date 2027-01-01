class_name Minimap
extends Control
## The small map in the top right corner, with the zone's name over it.

const SIDE := 236.0
const EDGE := 15.0
const GROUND := Color(0.46, 0.385, 0.29, 0.96)
const LINE := Color(0.85, 0.69, 0.42, 1.0)

var view := ChartView.new()

var _zone := UiLook.world_label("", 22, UiLook.BRIGHT, true)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(SIDE, SIDE + 38)
	_zone.size = Vector2(SIDE + 160, 30)
	_zone.position = Vector2(-160, 0)
	_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_zone)
	view.position = Vector2(EDGE, 38 + EDGE)
	view.size = Vector2.ONE * (SIDE - EDGE * 2)
	view.pixels_a_metre = 4.2
	view.show_behind_parent = true
	add_child(view)


func show_zone(name: String, chart: ZoneChart) -> void:
	_zone.text = name
	view.show_chart(chart, GROUND, LINE)


func _draw() -> void:
	UiLook.draw_frame(self, "map_frame", Rect2(0, 38, SIDE, SIDE), 32.0, 27.0)


## The dark ground goes under the map, which itself goes under the frame.
func _ready() -> void:
	var under := ColorRect.new()
	under.color = Color(0.03, 0.027, 0.025, 0.86)
	under.position = view.position - Vector2.ONE * 3
	under.size = view.size + Vector2.ONE * 6
	under.show_behind_parent = true
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)
	move_child(under, 0)

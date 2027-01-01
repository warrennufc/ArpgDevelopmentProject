class_name UiPanel
extends Control
## The ground every window lies on: near-black, a little lighter at the top, in the
## bronze-cornered frame. Stops the mouse, so a click on a window is never a swing.

const CUT := 96.0
@export var corner := 64.0
## Share of the world that shows through.
var solid := 0.96


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var inside := Rect2(Vector2.ZERO, size).grow(-corner * 0.12)
	var top := Color(0.075, 0.064, 0.055, solid)
	var bottom := Color(0.032, 0.028, 0.026, solid)
	draw_polygon(
		[
			inside.position,
			Vector2(inside.end.x, inside.position.y),
			inside.end,
			Vector2(inside.position.x, inside.end.y)
		],
		[top, top, bottom, bottom]
	)
	UiLook.draw_frame(self, "panel", Rect2(Vector2.ZERO, size), CUT, corner)

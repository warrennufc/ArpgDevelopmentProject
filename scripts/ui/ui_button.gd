class_name UiButton
extends Button
## A small bronze-edged button. Lights when pointed at, sinks when pressed.


static func make(words: String, action: Callable, wide := 120.0) -> UiButton:
	var button := UiButton.new()
	button.text = words
	button.pressed.connect(action)
	button.custom_minimum_size = Vector2(wide, 38)
	button.size = button.custom_minimum_size
	return button


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_font_override("font", UiLook.text_font(600))
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", UiLook.TEXT)
	add_theme_color_override("font_hover_color", UiLook.BRIGHT)
	add_theme_color_override("font_pressed_color", UiLook.BRONZE)
	show_behind_parent = false
	# The plate goes under the words.
	var plate := Plate.new()
	plate.button = self
	plate.show_behind_parent = true
	add_child(plate)


class Plate:
	extends Control
	var button: Button

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var tint := Color.WHITE
		if button.button_pressed:
			tint = Color(0.7, 0.7, 0.7)
		elif button.is_hovered():
			tint = Color(1.5, 1.45, 1.35)
		UiLook.draw_frame(self, "button", Rect2(Vector2.ZERO, size), 40.0, 17.0, tint)

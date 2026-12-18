extends CanvasLayer
## Temporary on-screen readout for the prototype: controls and survival needs.
## Replace with the real HUD once the Gameplay department builds it.

var _label: Label
var _player: Player


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(16, 16)
	_label.add_theme_font_size_override("font_size", 18)
	add_child(_label)
	_player = get_tree().get_first_node_in_group("player") as Player


func _process(_delta: float) -> void:
	var lines := PackedStringArray(
		[
			"WASD / arrows: move   Shift: sprint   Left click: move to cursor   Wheel: zoom",
		]
	)
	if _player and _player.needs:
		lines.append("Hunger %d   Thirst %d" % [_player.needs.hunger, _player.needs.thirst])
	_label.text = "\n".join(lines)

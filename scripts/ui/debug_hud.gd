class_name DebugHud
extends CanvasLayer
## Temporary on-screen readout for the prototype: controls and life.
## Replace with the real HUD once the Gameplay department builds it.

var _label: Label
var _player: Player


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(16, 16)
	_label.add_theme_font_size_override("font_size", 18)
	add_child(_label)
	_player = get_tree().get_first_node_in_group("player") as Player


## The controls line for the active scheme; both schemes are first-class.
static func controls_hint(scheme: Player.ControlScheme) -> String:
	if scheme == Player.ControlScheme.CLICK_TO_MOVE:
		return "Left click or hold: walk to the cursor, or attack the enemy under it"
	return "WASD / arrows: move (hero faces the cursor). Left click or hold: attack"


static func dodge_hint(dodge: DodgeData, cooldown_share: float) -> String:
	var state := "ready"
	if cooldown_share > 0.0:
		state = "%.1f s" % (cooldown_share * dodge.cooldown)
	return "Space: %s (%s)" % [dodge.display_name, state]


func _process(_delta: float) -> void:
	var scheme := _player.control_scheme if _player else Player.ControlScheme.WASD_MOUSE_AIM
	var lines := PackedStringArray([controls_hint(scheme)])
	if _player:
		lines.append(dodge_hint(_player.dodge_data, _player.dodge.cooldown_share()))
	if _player and _player.health:
		lines.append("Life %d / %d" % [_player.health.life, _player.health.max_life])
	var breath := _player.get_node_or_null("BreathEmitter") as BreathEmitter if _player else null
	if breath and breath.current_profile():
		var climate := breath.current_profile()
		lines.append(
			(
				"Climate (hidden): %s, %.0f C, breath %d%%, %.0f breaths/min"
				% [
					climate.display_name,
					climate.temperature_c,
					roundi(breath.visibility * 100.0),
					breath.cycle.rate_bpm()
				]
			)
		)
	_label.text = "\n".join(lines)

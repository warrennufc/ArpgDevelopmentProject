class_name DebugHud
extends CanvasLayer
## Numbers for testing, hidden until F3: controls, life, the dodge and the hidden climate.
## What a player sees is in [GameHud].

## Seconds the dodge line shows that a press came too early (spec 0006, rule 9).
const REFUSED_SECONDS := 0.35

var _label: Label
var _refused_left := 0.0
var _player: Player


func _ready() -> void:
	visible = false
	_label = Label.new()
	_label.position = Vector2(16, 16)
	_label.add_theme_font_size_override("font_size", 18)
	add_child(_label)
	_player = get_tree().get_first_node_in_group("player") as Player
	if _player:
		_player.dodge.refused.connect(func() -> void: _refused_left = REFUSED_SECONDS)


## The controls line for the active scheme; both schemes are first-class.
static func controls_hint(scheme: Player.ControlScheme) -> String:
	if scheme == Player.ControlScheme.CLICK_TO_MOVE:
		return "Left click or hold: walk to the cursor, or attack the enemy under it"
	return "WASD / arrows: move (hero faces the cursor). Left click or hold: attack"


static func dodge_hint(dodge: DodgeData, cooldown_share: float, refused := false) -> String:
	var state := "ready"
	if cooldown_share > 0.0:
		state = "%.1f s" % (cooldown_share * dodge.cooldown)
		if refused:
			state = "NOT READY, " + state
	return "Space: %s (%s)" % [dodge.display_name, state]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F3:
		visible = not visible


func _process(delta: float) -> void:
	_refused_left -= delta
	if not visible:
		return
	var scheme := _player.control_scheme if _player else Player.ControlScheme.WASD_MOUSE_AIM
	var lines := PackedStringArray([controls_hint(scheme)])
	if _player:
		var share := _player.dodge.cooldown_share()
		lines.append(dodge_hint(_player.dodge_data, share, _refused_left > 0.0))
	if _player and _player.health:
		lines.append("Life %d / %d" % [_player.health.life, _player.health.max_life])
	if get_tree().has_group(SandboxControls.GROUP):
		lines.append(SandboxControls.HINT)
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

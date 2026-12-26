class_name AnimationPlayerClipSource
extends ClipSource
## ClipSource for an AnimationPlayer. It lists the current clip only: during a
## cross-fade the clip being faded in is the one heard.

## Slack when the player moves on render frames, which do not line up with
## physics ticks: a jump shorter than this many seconds is not seen as a seek.
const IDLE_SLACK := 0.15

var player: AnimationPlayer

var _clip: StringName = &""
var _animation: Animation
var _position := 0.0
var _speed := 0.0
var _finished: StringName = &""
var _started_over := false
var _restarted := false


func _init(animation_player: AnimationPlayer) -> void:
	player = animation_player
	player.animation_finished.connect(_on_finished)
	player.animation_started.connect(_on_started)


func update() -> void:
	_restarted = _started_over
	_started_over = false
	if player.is_playing():
		if player.current_animation != _clip:
			_clip = player.current_animation
			_animation = player.get_animation(_clip)
		_position = player.current_animation_position
		_speed = player.get_playing_speed()
	else:
		# The position cannot be read after stop(), so a clip that ran out is
		# known from its signal and a paused one keeps its last position.
		var ran_out := _finished != &"" and _finished == player.assigned_animation
		if ran_out and _finished != _clip:
			# Begun and ended inside this tick, so at least this fast.
			_clip = _finished
			_animation = player.get_animation(_clip)
			_position = _animation.length
			_speed = _animation.length * Engine.physics_ticks_per_second
		else:
			if ran_out:
				_position = 0.0 if _speed < 0.0 else _animation.length
			_speed = 0.0
	_finished = &""


func count() -> int:
	return 0 if _animation == null else 1


func clip_name(_index: int) -> StringName:
	return _clip


func animation(_index: int) -> Animation:
	return _animation


func position(_index: int) -> float:
	return _position


func speed(_index: int) -> float:
	return _speed


func restarted(_index: int) -> bool:
	return _restarted


func slack(delta: float) -> float:
	if player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
		return IDLE_SLACK
	return super(delta)


## Also called when a paused clip resumes or a playing one is asked for again;
## only a clip back at its first moment has started over.
func _on_started(_name: StringName) -> void:
	var start := player.current_animation_length if player.get_playing_speed() < 0.0 else 0.0
	_started_over = is_equal_approx(player.current_animation_position, start)


func _on_finished(clip: StringName) -> void:
	_finished = clip

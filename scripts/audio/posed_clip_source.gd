class_name PosedClipSource
extends ClipSource
## ClipSource for a body posed by code instead of an AnimationPlayer, such as
## HeroAnimator. Call show_clip() every physics tick a clip is on, before the
## bridge runs; a tick without a call means no clip is playing.

var _clip: StringName = &""
var _animation: Animation
var _position := 0.0
var _speed := 1.0
var _shown := false
var _listed := false


## at is in seconds into the clip, speed in clip seconds per game second.
func show_clip(clip: StringName, animation: Animation, at: float, speed: float = 1.0) -> void:
	_clip = clip
	_animation = animation
	_position = at
	_speed = speed
	_shown = true


func update() -> void:
	_listed = _shown
	_shown = false


func count() -> int:
	return 1 if _listed else 0


func clip_name(_index: int) -> StringName:
	return _clip


func animation(_index: int) -> Animation:
	return _animation


func position(_index: int) -> float:
	return _position


func speed(_index: int) -> float:
	return _speed

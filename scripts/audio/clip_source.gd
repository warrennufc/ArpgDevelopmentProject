class_name ClipSource
extends RefCounted
## What AnimationSoundBridge needs to know about the clips playing right now.
##
## One entry per playing clip; the bridge asks once per physics tick, after the
## animation has moved. A paused clip stays listed with speed 0. The base class
## plays nothing. An AnimationTree source lists each blended clip once, with
## its blend weight; for a one-shot that should be heard from its first frame,
## report the weight it is heading for.


## Reads the state for this tick. Called first, exactly once per tick.
func update() -> void:
	pass


func count() -> int:
	return 0


func clip_name(_index: int) -> StringName:
	return &""


func animation(_index: int) -> Animation:
	return null


## Seconds into the clip.
func position(_index: int) -> float:
	return 0.0


## Clip seconds per game second; negative plays backwards, 0 is paused.
func speed(_index: int) -> float:
	return 0.0


## True on the tick after the clip was started over, even if it had only just
## begun, so its first markers fire again.
func restarted(_index: int) -> bool:
	return false


## Blend weight. Only the heaviest clip is heard.
func weight(_index: int) -> float:
	return 1.0


## Game seconds a clip may run ahead of the tick before the jump counts as a
## seek.
func slack(delta: float) -> float:
	return delta * 0.25

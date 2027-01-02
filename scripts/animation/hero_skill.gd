class_name HeroSkill
extends RefCounted
## A clip that has the hero's whole body for a while, as a dodge or a swing does. Each
## skill is a class of its own that says where its clip is and what it asks of the
## hips and the feet; HeroAnimator plays them all the same way.

## The clip it is playing.
var clip: ClipLibrary.Clip


## How far the clip is, 0 to just under 1.
func phase() -> float:
	return 0.0


## Sets the goals of the hips for one tick (see HeroHips).
func aim_hips(_hips: HeroHips, _delta: float) -> void:
	pass


## Plants, moves or steps one foot for one tick. path_yaw is the heading a foot in the
## air is laid on.
func plan_foot(_side: int, _feet: HeroFeet, _path_yaw: float, _delta: float) -> void:
	pass

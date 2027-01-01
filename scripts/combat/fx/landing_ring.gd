class_name LandingRing
extends AttackRing
## The ground answering a Leap's landing: a front of dust that is out at the edge of the
## push within three frames, and cracks that stay for a while (landing_ring.gdshader). It
## lies over the ground as the red warnings do, so it reads on a slope too.

const DUST_SHADER := preload("res://assets/shaders/landing_ring.gdshader")
## Seconds until the front is at its full reach, and until its dust has gone.
const OUT := 0.05
const GONE := 0.3
## Seconds the cracks take to close at the end.
const CLOSING := 0.6


func _init() -> void:
	super()
	var paint := ShaderMaterial.new()
	paint.shader = DUST_SHADER
	_passes.assign([paint])
	material_override = paint


## Shows a landing at [param feet] that pushes as far as [param radius], with cracks to
## [param cracked] metres for [param seconds]. Call it in a physics tick.
func land(feet: Vector3, radius: float, cracked: float, seconds: float) -> void:
	_set_paint(&"cracked", cracked)
	_set_paint(&"seed", randf() * 50.0)
	warn(feet, feet, radius, seconds)


## How far out the front is this long after the landing, as a share of its reach.
static func front_at(age: float) -> float:
	return lerpf(0.35, 1.0, clampf(age / OUT, 0.0, 1.0))


func _grow() -> void:
	var age := _total - _left
	_set_paint(&"front", front_at(age))
	_set_paint(&"front_left", 1.0 - smoothstep(OUT, GONE, age))
	_set_paint(&"cracks_left", clampf(_left / CLOSING, 0.0, 1.0))
	if _left <= 0.0:
		hide()

class_name BlinkFlare
extends Node3D
## One end of a Blink: a cold flash that closes to an upright line as he goes, or opens
## from one as he comes, with a light and sparks (spec 0008).
##
## Made once with the hero and lit again for every Blink, so that a Blink makes no node
## and the renderer has built what it needs before the first one.

const SECONDS := 0.15
## As tall as he is.
const HEIGHT := 2.6
const LINE := Vector3(0.1, 1.1, 1.0)
const WIDE := Vector3(0.5, 0.85, 1.0)
const LIGHT := 4.0

## Row of the table's events: what this end looks like.
var row: Dictionary

var _opens := false
var _cold: Color
var _glow: MeshInstance3D
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _tween: Tween


func _init(kind: StringName) -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	row = HitTable.event(kind)
	_opens = kind == &"blink_in"
	_cold = Color(row["flash_color"] as String)


func _ready() -> void:
	_glow = FxFactory.glow(self, global_position, Color(_cold, 0.0), HEIGHT)
	_paint().billboard_keep_scale = true
	_light = FxFactory.light(self, global_position, _cold, 0.0, 6.0)
	var sparks := {
		"amount": int(row["particles"]),
		"size": 0.1,
		"box": Vector3(0.25, 0.8, 0.25),
		"speed_min": 1.0,
		"speed_max": 3.5,
		"gravity": Vector3.ZERO,
		"damping": 4.0,
		"lifetime": 0.35,
		"kept": true,
	}
	_sparks = FxFactory.particles(self, global_position, _cold, sparks)
	_sparks.emitting = false
	_rest()


func light_up(at: Vector3) -> void:
	global_position = at
	_glow.visible = true
	_light.visible = true
	_glow.scale = LINE if _opens else WIDE
	_paint().albedo_color = Color(_cold.lightened(0.4), 0.8)
	_light.light_energy = LIGHT
	_sparks.restart()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_glow, "scale", WIDE if _opens else LINE, SECONDS * 0.6)
	_tween.tween_property(_paint(), "albedo_color", Color(_cold, 0.0), SECONDS).set_ease(
		Tween.EASE_IN
	)
	_tween.tween_property(_light, "light_energy", 0.0, SECONDS * 1.5).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(_rest)


func is_lit() -> bool:
	return _light.visible


func _rest() -> void:
	_glow.visible = false
	_light.visible = false


func _paint() -> StandardMaterial3D:
	return (_glow.mesh as QuadMesh).material as StandardMaterial3D

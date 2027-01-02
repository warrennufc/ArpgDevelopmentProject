class_name LifeVessel
extends Control
## The hero's life as blood in a bronze ring brooch. What a blow takes stays pale for a
## moment, so its size can be read; a Mana Barrier lies round it as a ring of light.

const SHADER := preload("res://assets/shaders/ui_life_vessel.gdshader")
## Of the ring's own picture: the whole side and the opening's width.
const OPENING := 476.0 / 640.0
## Seconds the pale part waits, and how fast it then drains (shares a second).
const TRAIL_WAIT := 0.35
const TRAIL_SPEED := 0.55
## Under this share the blood beats slowly. LowLifeMuffle does the same for the ears.
const LOW := 0.3

var share := 1.0
var trail := 1.0
var barrier := 0.0

var _life := 1.0
var _most := 1.0
var _wait := 0.0
var _seconds := 0.0
var _liquid := ColorRect.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = SHADER
	_liquid.material = look
	_liquid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_liquid.show_behind_parent = true
	add_child(_liquid)


func show_life(life: float, most: float, barrier_share := 0.0) -> void:
	var now := clampf(life / maxf(most, 1.0), 0.0, 1.0)
	if now < share:
		_wait = TRAIL_WAIT
	share = now
	trail = maxf(trail, share)
	barrier = clampf(barrier_share, 0.0, 1.0)
	_life = life
	_most = most
	queue_redraw()


func _process(delta: float) -> void:
	_seconds += delta
	_wait -= delta
	if _wait <= 0.0:
		trail = next_trail(trail, share, delta)
	var side := size.x * OPENING * 1.02
	_liquid.size = Vector2(side, side)
	_liquid.position = (size - _liquid.size) / 2.0
	var look := _liquid.material as ShaderMaterial
	look.set_shader_parameter(&"share", share)
	look.set_shader_parameter(&"trail", trail)
	look.set_shader_parameter(&"barrier", barrier)
	look.set_shader_parameter(&"seconds", _seconds)
	look.set_shader_parameter(&"low", clampf((LOW - share) / LOW, 0.0, 1.0) if share > 0.0 else 0.0)


static func next_trail(now: float, target: float, delta: float) -> float:
	return move_toward(now, target, TRAIL_SPEED * delta) if now > target else target


func _draw() -> void:
	draw_texture_rect(UiLook.frame("vessel"), Rect2(Vector2.ZERO, size), false)
	var middle := size / 2.0
	var big := roundi(size.x * 0.17)
	UiLook.write(
		self, middle + Vector2(0, big * 0.3), str(ceili(_life)), big, UiLook.BRIGHT, null, 8
	)
	UiLook.write(
		self,
		middle + Vector2(0, big * 1.05),
		"of %d" % roundi(_most),
		roundi(big * 0.58),
		UiLook.TEXT,
		UiLook.text_font(600),
		6
	)

class_name HurtFlash
extends CanvasLayer
## Red edges of the screen for a moment when a hit gets through to the hero
## (spec 0002). The middle of the screen stays clear.

@export var seconds: float = 0.15
@export var strength: float = 0.55

var _rect := ColorRect.new()
var _left := 0.0


func _ready() -> void:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 off = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.7, 1.05, length(off * off));
	COLOR = vec4(0.62, 0.05, 0.03, edge * strength);
}"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	_rect.material = paint
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.hide()
	add_child(_rect)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.vitals.hurt.connect(func(_amount: float, _from: Vector3) -> void: flash())


func flash() -> void:
	_left = seconds


func _process(delta: float) -> void:
	_rect.visible = _left > 0.0
	if _rect.visible:
		var share := _left / seconds
		(_rect.material as ShaderMaterial).set_shader_parameter("strength", strength * share)
	_left -= delta

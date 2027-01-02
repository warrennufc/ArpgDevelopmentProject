class_name PaintedPicture
extends CanvasLayer
## Paints the finished picture of a zone over once more, under the HUD: one strong
## colour for each zone, light round the hero and dark edges, and ground that reads as
## brushwork (docs/art/painted-picture.md; the shader says how).
##
## The camera rig carries one. It takes the look of the zone it finds in the scene,
## by the zone's "zone_id", from data/art/zone_pictures.json.

const LOOKS := "res://data/art/zone_pictures.json"
const SHADER := preload("res://assets/shaders/painted_picture.gdshader")
const SANDBOX := "sandbox"
## Under everything else that is laid over the picture.
const UNDER_ALL := -10
const MIDDLE := Vector3.UP * 0.95
## Names in the look file and in the shader, where they differ.
const PAINTS := {"dark": &"dark_paint", "mid": &"mid_paint", "light": &"light_paint"}
## The curve, given to the shader: what it bends its contrast round, and its contrast.
const PIVOT := 0.34
const CONTRAST := 1.35
## Display level of a lit hero, where his own light's share is worked out.
const HERO_LEVEL := 0.42

## Off shows the plain picture, to compare (F2 in the test menu).
static var on := true:
	set(to):
		on = to
		for picture: PaintedPicture in _all:
			picture._show()
static var _all: Array[PaintedPicture] = []

## Whom the light gathers round.
var hero: Node3D
var look := {}

var _rect := ColorRect.new()
var _paint := ShaderMaterial.new()


func _init() -> void:
	layer = UNDER_ALL
	process_priority = 90  # after the hero and the camera have moved
	_paint.shader = SHADER
	_rect.material = _paint
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


func _enter_tree() -> void:
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


func _ready() -> void:
	wear(look_of(zone_in(get_tree().root)))


## Takes on a look: an entry of data/art/zone_pictures.json.
func wear(new_look: Dictionary) -> void:
	look = new_look
	for key: String in look:
		if key in PAINTS:
			_paint.set_shader_parameter(PAINTS[key], Color(look[key] as String))
		else:
			_paint.set_shader_parameter(key, look[key])
	_paint.set_shader_parameter(&"contrast", CONTRAST)
	_paint.set_shader_parameter(&"pivot", PIVOT)
	_show()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if hero == null or not is_instance_valid(hero) or camera == null or not _rect.visible:
		return
	var at := hero.get_global_transform_interpolated().origin + MIDDLE
	_paint.set_shader_parameter(
		&"hero", camera.unproject_position(at) / get_viewport().get_visible_rect().size
	)


func _show() -> void:
	_rect.visible = on and not look.is_empty()
	if hero is Player and (hero as Player).model:
		var light := (hero as Player).model.light
		light.seen_through = gain(look) if _rect.visible else 1.0
		light.always_lit = _rect.visible


static func looks() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LOOKS))


## The look of a zone; one that has none yet gets the sandbox's.
static func look_of(zone: String) -> Dictionary:
	var all := looks()
	return all.get(zone, all[SANDBOX])


## The "zone_id" of the zone under [param root], or "" outside the zones.
static func zone_in(root: Node) -> String:
	for scene in root.get_children():
		if scene.has_meta("zone_id"):
			return scene.get_meta("zone_id")
		for child in scene.get_children():
			if child.has_meta("zone_id"):
				return child.get_meta("zone_id")
	return ""


## How light (display level) the picture comes out where it was [param level], near the hero.
static func level_after(level: float, a_look: Dictionary) -> float:
	var lit := clampf(level * float(a_look.get("exposure", 1.0)), 0.0, 1.0)
	return pow(lit / PIVOT, CONTRAST) * PIVOT


## How much more (or less) a little extra light on the hero shows through this look.
static func gain(a_look: Dictionary) -> float:
	var step := 0.02
	return (
		(
			_linear(level_after(HERO_LEVEL + step, a_look))
			- _linear(level_after(HERO_LEVEL - step, a_look))
		)
		/ (_linear(HERO_LEVEL + step) - _linear(HERO_LEVEL - step))
	)


static func _linear(level: float) -> float:
	return Color(level, level, level).srgb_to_linear().r

class_name LevelFlare
extends OmniLight3D
## The ember in his chest flares as he gains a level (spec 0010, rule 16): light for 0.6 s,
## and nothing else. Several levels on one tick flare once.
##
## PLACEHOLDER (#477): a plain light and a soft glow, until Art gives the ember its own look.

const SECONDS := 0.6
## Share of it in which the light comes up.
const RISE := 0.15
const EMBER := Color("ff8a2c")
## Low enough that a red ring round his feet still reads as red.
const STRENGTH := 2.0
const REACH := 3.0
const CHEST := Vector3(0, 1.3, 0)
const GLOW := 1.1

var _age := 0.0
var _glow := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()


static func on(hero: Player) -> LevelFlare:
	var flare := LevelFlare.new()
	hero.add_child(flare)
	return flare


func _ready() -> void:
	position = CHEST
	light_color = EMBER
	omni_range = REACH
	shadow_enabled = false
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(0.5, 0.0)
	fade.gradient = Gradient.new()
	fade.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	_paint.albedo_texture = fade
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_paint.no_depth_test = true
	_paint.render_priority = -1
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * GLOW
	_glow.mesh = sheet
	_glow.material_override = _paint
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	_shine()


func _process(delta: float) -> void:
	_age += delta
	if _age >= SECONDS:
		queue_free()
	else:
		_shine()


func _shine() -> void:
	var share := _age / SECONDS
	var bright := minf(share / RISE, 1.0) * (1.0 - smoothstep(RISE, 1.0, share))
	light_energy = STRENGTH * bright
	_paint.albedo_color = Color(EMBER, 0.75 * bright)

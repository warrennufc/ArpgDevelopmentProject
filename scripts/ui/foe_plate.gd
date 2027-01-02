class_name FoePlate
extends Control
## The enemy under the cursor, or the one being hit, at the top of the screen: name, life
## and, for anything above a plain enemy, its rank in its rank's colour.

const BAR := Vector2(560, 52)
## The trough inside the frame, as shares of the frame's picture (1040 x 96).
const TROUGH := Rect2(47.0 / 1040.0, 31.0 / 96.0, 946.0 / 1040.0, 34.0 / 96.0)
## Seconds it stays after the enemy is no longer pointed at or struck.
const LINGER := 1.6
const FADE := 0.25
const RANKS := {"magic": 1, "rare": 2, "elite": 2, "boss": 3}

var _foe: Node3D
var _left := 0.0
var _name := ""
var _share := 1.0
var _trail := 1.0
var _rank := "normal"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(BAR.x, BAR.y + 40)
	custom_minimum_size = size
	modulate.a = 0.0


func look_at_foe(foe: Node3D) -> void:
	if foe == null or not is_instance_valid(foe):
		return
	if foe != _foe:
		_foe = foe
		_name = name_of(foe)
		_rank = str(foe.get_meta(&"rank", "normal"))
		_share = share_of(foe)
		_trail = _share
	_left = LINGER


## Its given name, or what its scene is called until Story has named it.
static func name_of(foe: Node) -> String:
	if foe.has_meta(&"display_name"):
		return foe.get_meta(&"display_name")
	var file := foe.scene_file_path.get_file().get_basename()
	var words := file if file != "" else String(foe.name).rstrip("0123456789")
	return words.trim_suffix("_mob").capitalize()


static func share_of(foe: Node) -> float:
	var health := foe.get_node_or_null("Health") as Health
	return health.life / maxf(health.max_life, 1.0) if health else 1.0


func _process(delta: float) -> void:
	_left -= delta
	if is_instance_valid(_foe) and not _foe.is_queued_for_deletion():
		_share = share_of(_foe)
		if _share <= 0.0:
			_left = minf(_left, 0.6)
	elif _foe != null:
		_foe = null
		_share = 0.0
		_left = minf(_left, 0.3)
	_trail = LifeVessel.next_trail(_trail, _share, delta)
	modulate.a = move_toward(modulate.a, 1.0 if _left > 0.0 else 0.0, delta / FADE)
	visible = modulate.a > 0.0
	queue_redraw()


func _draw() -> void:
	var color: Color = UiLook.RARITY[RANKS.get(_rank, 0)]
	var wide := UiLook.TITLE_FONT.get_string_size(_name, 0, -1, 23).x + 90.0
	var fade := PackedColorArray(
		[Color(0, 0, 0, 0), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0)]
	)
	# A soft shade behind the name, so that it reads over snow and fire alike.
	for side: float in [-1.0, 1.0]:
		var end := size.x / 2.0 + side * wide / 2.0
		draw_polygon(
			[Vector2(end, 2), Vector2(size.x / 2, 2), Vector2(size.x / 2, 32), Vector2(end, 32)],
			PackedColorArray([fade[0], fade[1], fade[2], fade[3]])
		)
	UiLook.write(self, Vector2(size.x / 2, 25), _name, 23, color, UiLook.TITLE_FONT, 6)
	var bar := Rect2(Vector2(0, 36), BAR)
	var trough := Rect2(bar.position + TROUGH.position * BAR, TROUGH.size * BAR)
	draw_rect(trough, UiLook.HOLLOW)
	draw_rect(Rect2(trough.position, trough.size * Vector2(_trail, 1)), Color("a8785c"))
	var full := Rect2(trough.position, trough.size * Vector2(_share, 1))
	draw_rect(full, Color("8c1a13"))
	draw_rect(Rect2(full.position, full.size * Vector2(1, 0.3)), Color("b23a28"))
	draw_texture_rect(UiLook.frame("foe_plate"), bar, false)

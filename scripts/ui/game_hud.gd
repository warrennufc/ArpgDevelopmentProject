class_name GameHud
extends CanvasLayer
## Everything between the player and the game: the fight screen, and the windows over it
## (docs/design/specs/0013-the-interface.md). Watches the hero in group "player" and
## changes nothing about him but one flag: whether a click was meant for the interface.

const ARMS := "res://data/world/levels/%s.json"
## Seconds the zone's name stands when he comes in, and the first keys are shown.
const TITLE_SECONDS := 4.0
const HINT_SECONDS := 14.0
const NOTICE_SECONDS := 2.2
const KEYS_HINT := (
	"I  hero and bag      K  skills      Tab  map" + "      F1  test menu      F2  old or new look"
)
## Nearer than this an enemy shows on the map, in metres.
const FOES_WITHIN := 30.0
const EDGE := 22.0

var bar := ActionBar.new()
var foe_plate := FoePlate.new()
var minimap := Minimap.new()
var overlay := ChartView.new()
var hero_window := HeroWindow.new()
var skill_window := SkillWindow.new()
var sheet: HeroSheet

var _root := Control.new()
var _player: Player
var _chart: ZoneChart
var _scheme := -1
var _dodge: DodgeData
var _title := Control.new()
var _title_left := 0.0
var _hint := UiLook.world_label(KEYS_HINT, 19, UiLook.TEXT)
var _hint_left := HINT_SECONDS
var _notice := UiLook.world_label("", 22, UiLook.BRIGHT)
var _notice_left := 0.0


func _init() -> void:
	layer = 5
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_add_overlay()
	for part: Control in [bar, foe_plate, minimap, _title, _hint, _notice]:
		_root.add_child(part)
	for window: UiPanel in [hero_window, skill_window]:
		window.visible = false
		_root.add_child(window)
		window.connect(&"said", say)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	_root.resized.connect(_lay_out)
	_lay_out()
	if _player == null:
		return
	_player.dodge.refused.connect(bar.dodge.refuse)
	_player.attack.hit_landed.connect(
		func(event: Dictionary) -> void: foe_plate.look_at_foe(event.get("target"))
	)
	ItemCell.load_pictures()
	Wardrobe.load_models(_player.model.body)
	for loot: GroundLoot in get_tree().get_nodes_in_group(GroundLoot.GROUP):
		loot.said.connect(say)
	hero_window.thrown_out.connect(_put_on_the_ground)
	_show_class()
	_open_chart.call_deferred()


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.mouse_on_interface = false


func _process(delta: float) -> void:
	_fade(_hint, _hint_left, 1.0)
	_fade(_notice, _notice_left, 0.5)
	_fade(_title, _title_left, 1.0)
	_hint_left -= delta
	_notice_left -= delta
	_title_left -= delta
	if not is_instance_valid(_player):
		return
	if _player.dodge_data != _dodge:
		_show_class()
	if _player.control_scheme != _scheme:
		_scheme = _player.control_scheme
		bar.show_scheme(_player.control_scheme)
		skill_window.show_scheme(_player.control_scheme)
	if _player.health:
		bar.vessel.show_life(_player.health.life, _player.health.max_life)
	var cooling := _player.dodge.cooldown_share()
	bar.dodge.show_cooldown(cooling, cooling * _player.dodge_data.cooldown)
	if get_viewport().gui_get_hovered_control() == null and MeleeAim.is_alive(_player.hovered):
		foe_plate.look_at_foe(_player.hovered)
	_follow_hero()


## Settles on the press who a click belongs to, before the hero reads it: what begins on
## a window stays there, however far the mouse is dragged. Only the left button fights and
## walks, so the wheel or a right click in the middle of a drag changes nothing.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed and is_instance_valid(_player):
		_player.mouse_on_interface = get_viewport().gui_get_hovered_control() != null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_I:
			toggle(hero_window)
		KEY_K:
			toggle(skill_window)
		KEY_TAB, KEY_M:
			var open := not overlay.visible and _chart != null
			close_windows()
			overlay.visible = open
		KEY_ESCAPE:
			close_windows()
		_:
			_press_skill(OS.get_keycode_string(key.physical_keycode))


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		_press_skill("right")


## One window at a time: each takes the middle or the right of the screen.
func toggle(window: UiPanel) -> void:
	var open := not window.visible
	close_windows()
	window.visible = open
	minimap.visible = not open
	bar.visible = not skill_window.visible
	_hint_left = 0.0
	_title_left = 0.0
	_lay_out()


func close_windows() -> void:
	hero_window.visible = false
	skill_window.visible = false
	overlay.visible = false
	minimap.visible = true
	bar.visible = true
	_lay_out()


## A short line over the skill bar: why something did not happen.
func say(words: String) -> void:
	_notice.text = words
	_notice_left = NOTICE_SECONDS


func _put_on_the_ground(bag_place: int) -> void:
	if is_instance_valid(_player.loot):
		_player.loot.put_down(sheet.drop_from_bag(bag_place))


## PLACEHOLDER (#474): no skill can be cast yet, so a press says so and lights the slot's edge.
func _press_skill(key: String) -> void:
	var place: int = ActionBar.KEYS[maxi(_scheme, 0)].find(key)
	if place < 0 or sheet == null or skill_window.put_pointed_on_bar(place):
		return
	var id := sheet.skills.bar[place]
	if id == &"":
		return
	bar.skills[place].refuse()
	say("%s is not in the game yet" % sheet.skills.skills[id]["name"])


func _show_class() -> void:
	_dodge = _player.dodge_data
	if sheet != null:
		sheet.changed.disconnect(_on_sheet_changed)
		sheet.skills.changed.disconnect(_on_sheet_changed)
	sheet = HeroSheet.of(HeroSheet.class_of(_dodge))
	sheet.changed.connect(_on_sheet_changed)
	sheet.skills.changed.connect(_on_sheet_changed)
	hero_window.show_sheet(sheet)
	skill_window.show_book(sheet.skills)
	_on_sheet_changed()


func _on_sheet_changed() -> void:
	bar.show_sheet(sheet)
	if is_instance_valid(_player) and _player.model:
		Wardrobe.dress(_player.model.gear, sheet)


func _open_chart() -> void:
	var scene := _player.get_parent()
	var zone := (scene as ZoneWalk).zone_path if scene is ZoneWalk else ""
	var words := names_of(zone)
	_chart = ZoneChart.of(scene, zone if zone != "" else scene.scene_file_path)
	minimap.show_zone(words[1], _chart)
	overlay.show_chart(_chart, Color(0.56, 0.47, 0.35, 0.42), Color(0.94, 0.78, 0.5, 0.82))
	overlay.visible = false
	_show_title(words)


## The act and the name of a zone scene, as [act, name].
static func names_of(zone_path: String) -> Array[String]:
	if zone_path == "":
		return ["", "Fighting ground"]
	var file := zone_path.get_base_dir().get_file() + "/" + zone_path.get_file().get_basename()
	var name := file.get_file().capitalize()
	if FileAccess.file_exists(ARMS % file):
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ARMS % file))
		name = layout.get("display_name", name)
	return [file.get_base_dir().capitalize(), name]


func _follow_hero() -> void:
	if _chart == null:
		return
	var at := _player.get_global_transform_interpolated().origin
	_chart.see_from(Vector2(at.x, at.z))
	var near := MeleeAim.living(get_tree()).filter(
		func(mob: Node3D) -> bool: return mob.global_position.distance_to(at) < FOES_WITHIN
	)
	for view: ChartView in [minimap.view, overlay]:
		if view.is_visible_in_tree():
			view.turned = deg_to_rad(_player.camera_yaw_degrees)
			view.follow(at, _player.rotation.y, near)


func _add_overlay() -> void:
	overlay.visible = false
	overlay.names = true
	overlay.pixels_a_metre = 7.5
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(overlay)


func _show_title(words: Array[String]) -> void:
	for old in _title.get_children():
		old.free()
	_title.size = Vector2(900, 130)
	var act := UiLook.world_label(words[0], 22, UiLook.QUIET.lightened(0.2), true)
	var name := UiLook.world_label(words[1], 52, UiLook.BRIGHT, true)
	var rule := TextureRect.new()
	rule.texture = UiLook.frame("rule")
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Array in [[act, 0.0, 30.0], [name, 24.0, 70.0]]:
		part[0].position.y = part[1]
		part[0].size = Vector2(900, part[2])
		part[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title.add_child(part[0])
	rule.position = Vector2(200, 92)
	rule.size = Vector2(500, 40)
	_title.add_child(rule)
	_title_left = TITLE_SECONDS
	_lay_out()


static func _fade(part: Control, left: float, over: float) -> void:
	part.modulate.a = clampf(left / over, 0.0, 1.0)
	part.visible = left > 0.0


func _lay_out() -> void:
	var room := _root.size
	bar.position = Vector2((room.x - bar.size.x) / 2.0 - 30.0, room.y - bar.size.y - 6.0)
	# The bag takes the right side, so the enemy's life moves over what is still seen.
	var seen := room.x - (HeroWindow.SIZE.x + EDGE if hero_window.visible else 0.0)
	foe_plate.position = Vector2((seen - foe_plate.size.x) / 2.0, 26)
	minimap.position = Vector2(room.x - Minimap.SIDE - EDGE, 14)
	hero_window.position = Vector2(
		room.x - HeroWindow.SIZE.x - EDGE, (room.y - HeroWindow.SIZE.y) / 2.0
	)
	skill_window.position = (room - SkillWindow.SIZE) / 2.0
	_title.position = Vector2((room.x - _title.size.x) / 2.0, room.y * 0.17)
	_hint.position = Vector2(EDGE, room.y - 44)
	_notice.size = Vector2(900, 34)
	_notice.position = Vector2((room.x - 900) / 2.0, room.y - bar.size.y - 64)

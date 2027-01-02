extends "res://tests/test_case.gd"
## The fight screen and its windows (spec 0013).

const MAIN := "res://scenes/main/main.tscn"

var _main: Node
var _hud: GameHud
var _player: Player
var _mouse := Vector2.ZERO


func before_each() -> void:
	HeroSheet._sheets.clear()
	_main = (load_once(MAIN) as PackedScene).instantiate()
	tree.root.add_child(_main)
	_hud = _main.get_node("GameHud")
	_player = _main.get_node("Player")
	await tree.process_frame
	await tree.process_frame


func after_each() -> void:
	Input.action_release("attack_primary")
	_main.free()
	HeroSheet._sheets.clear()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	_hud._unhandled_key_input(event)


func test_keys_open_one_window_at_a_time() -> void:
	_key(KEY_I)
	assert_true(_hud.hero_window.visible)
	_key(KEY_K)
	assert_true(_hud.skill_window.visible)
	assert_false(_hud.hero_window.visible)
	_key(KEY_ESCAPE)
	assert_false(_hud.skill_window.visible)
	assert_true(_hud.minimap.visible and _hud.bar.visible)
	_key(KEY_K)
	_key(KEY_TAB)
	assert_true(_hud.overlay.visible)
	assert_false(_hud.skill_window.visible, "the map takes its turn too")
	assert_false(tree.paused, "the fight goes on")


## The press begins on the bag and ends over the world. Real events, so the line of
## [method GameHud._input] that settles whose it is has to be there.
func test_a_press_that_began_on_a_window_never_becomes_a_swing() -> void:
	_key(KEY_I)
	_player.control_scheme = Player.ControlScheme.WASD_MOUSE_AIM
	var on_bag := _middle(_hud.hero_window.bag_cells[39])
	var on_world := Vector2(700, 500)
	await _move(on_bag)
	await _button(on_bag, MOUSE_BUTTON_LEFT, true)
	assert_false(_player.attack.swing.is_busy(), "the press was for the window")
	await _move(on_world, MOUSE_BUTTON_MASK_LEFT)
	for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_RIGHT]:
		await _button(on_world, button, true)
		await _button(on_world, button, false)
		assert_false(_player.attack.swing.is_busy(), "button %d changes nothing" % button)
	await _button(on_world, MOUSE_BUTTON_LEFT, false)
	await _button(on_world, MOUSE_BUTTON_LEFT, true)
	assert_true(_player.attack.swing.is_busy(), "this one is for the fight")


func test_a_point_is_spent_by_a_click_and_not_by_a_drag() -> void:
	_key(KEY_K)
	var book := _hud.sheet.skills
	var node: SkillNode = _hud.skill_window.nodes[&"headlong"]
	var place: Control = _hud.skill_window._bar[1]
	await _move(_middle(node))
	await _button(_middle(node), MOUSE_BUTTON_LEFT, true)
	assert_eq(book.points_left(), 3, "nothing yet on the press")
	for step in 4:
		await _move(_middle(node).lerp(_middle(place), (step + 1) / 4.0), MOUSE_BUTTON_MASK_LEFT)
	await _button(_middle(place), MOUSE_BUTTON_LEFT, false)
	assert_eq(book.points_left(), 3, "a drag costs nothing")
	assert_eq(book.bar[1], &"headlong", "and puts the skill on the bar")
	await _move(_middle(node))
	await _button(_middle(node), MOUSE_BUTTON_LEFT, true)
	await _button(_middle(node), MOUSE_BUTTON_LEFT, false)
	assert_eq(book.points_left(), 2, "a click spends one")
	await _button(_middle(node), MOUSE_BUTTON_RIGHT, true)
	assert_eq(book.bar[0], &"headlong", "a right click puts it on the right button's slot")


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _move(at: Vector2, held := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = held
	event.relative = tree.root.get_final_transform() * at - _mouse
	await _send(event, at)


func _button(at: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	await _send(event, at)


## As the mouse would send it, in the window's own pixels.
func _send(event: InputEventMouse, at: Vector2) -> void:
	_mouse = tree.root.get_final_transform() * at
	event.position = _mouse
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	for i in 3:
		await tree.physics_frame
	await tree.process_frame


func test_nothing_on_the_fight_screen_catches_the_mouse() -> void:
	for control: Control in _hud.find_children("*", "Control", true, false):
		if control.is_visible_in_tree():
			assert_eq(control.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s" % control.get_path())


func test_the_bar_follows_class_and_controls() -> void:
	assert_eq(_hud.sheet.hero_class, "warrior")
	assert_eq(_hud.bar.skills[2].key, "E")
	_player.control_scheme = Player.ControlScheme.CLICK_TO_MOVE
	_player.dodge_data = SandboxControls.DODGES[2]
	await tree.process_frame
	assert_eq(_hud.bar.skills[2].key, "W")
	assert_eq(_hud.sheet.hero_class, "mage")


func test_life_on_screen_is_his_life() -> void:
	_player.health.take_damage(40.0)
	_hud._process(0.0)
	assert_almost_eq(_hud.bar.vessel.share, _player.health.life / _player.health.max_life, 0.001)
	assert_true(_hud.bar.vessel.trail > _hud.bar.vessel.share, "what the blow took still shows")


func test_what_he_puts_on_shows_on_him() -> void:
	assert_false(_player.model.gear.is_wearing(WornGear.Slot.CHEST))
	assert_eq(_hud.sheet.wear_from_bag(0), "")
	assert_true(_player.model.gear.is_wearing(WornGear.Slot.CHEST))
	_hud.sheet.take_off("chest")
	assert_false(_player.model.gear.is_wearing(WornGear.Slot.CHEST))


func test_dragging_goes_only_where_it_fits() -> void:
	var window := _hud.hero_window
	var hauberk := window.sheet.bag[0] as GearItem
	window._on_swapped(window.bag_cells[0], window.worn_cells["head"])
	assert_eq(window.sheet.bag[0], hauberk, "a hauberk is no helm")
	window._on_swapped(window.bag_cells[0], window.worn_cells["chest"])
	assert_eq(window.sheet.worn["chest"], hauberk)
	window._on_swapped(window.worn_cells["chest"], window.bag_cells[39])
	assert_eq(window.sheet.bag[39], hauberk)
	assert_eq(window.sheet.worn["chest"], null)


func test_the_enemy_plate_names_and_measures() -> void:
	var foe := MeleeAim.living(tree)[0]
	_hud.foe_plate.look_at_foe(foe)
	assert_true(FoePlate.name_of(foe) != "")
	assert_almost_eq(FoePlate.share_of(foe), 1.0, 0.001)


func test_an_enemy_that_is_gone_leaves_the_plate_in_peace() -> void:
	var foe := MeleeAim.living(tree)[0]
	_hud.foe_plate.look_at_foe(foe)
	_player.hovered = foe
	foe.free()
	_hud._process(0.1)
	_hud.foe_plate._process(0.1)
	_hud.foe_plate.look_at_foe(null)
	_player.hovered = null
	for i in 20:
		_hud.foe_plate._process(0.1)
	assert_false(_hud.foe_plate.visible, "it fades")


func test_the_bag_does_not_cover_the_enemy_plate() -> void:
	_key(KEY_I)
	assert_false(_hud.foe_plate.get_rect().intersects(_hud.hero_window.get_rect()))


func test_a_sweep_covers_its_share() -> void:
	var square := Rect2(0, 0, 100, 100)
	for share: float in [0.25, 0.5, 0.9]:
		var points := SkillSlot.sweep(square, share)
		var area := 0.0
		for i in points.size():
			area += points[i].cross(points[(i + 1) % points.size()]) / 2.0
		assert_almost_eq(absf(area) / 10000.0, share, 0.06)


func test_numbers_read_well() -> void:
	assert_eq(UiLook.thousands(1286), "1,286")
	assert_eq(UiLook.thousands(12), "12")
	assert_eq(UiLook.thousands(1234567), "1,234,567")


func test_zone_names_come_from_the_zone() -> void:
	assert_eq(
		GameHud.names_of("res://scenes/zones/act2/ember_mines.tscn"), ["Act 2", "The Ember Mines"]
	)
	for zone in TestMenu.ZONES:
		assert_true(GameHud.names_of(TestMenu.zone_scene(zone))[1] != "", zone)

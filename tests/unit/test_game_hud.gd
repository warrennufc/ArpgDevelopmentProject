extends "res://tests/test_case.gd"
## The fight screen and its windows (spec 0013).

const MAIN := "res://scenes/main/main.tscn"

var _main: Node
var _hud: GameHud
var _player: Player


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
	_key(KEY_TAB)
	assert_true(_hud.overlay.visible)
	assert_false(tree.paused, "the fight goes on")


func test_a_click_on_a_window_is_not_a_swing() -> void:
	_player.mouse_on_interface = true
	Input.action_press("attack_primary")
	for i in 4:
		await tree.physics_frame
	assert_false(_player.attack.swing.is_busy(), "the click was for the window")
	Input.action_release("attack_primary")
	await tree.physics_frame
	_player.mouse_on_interface = false
	Input.action_press("attack_primary")
	for i in 4:
		await tree.physics_frame
	assert_true(_player.attack.swing.is_busy(), "this one is for the fight")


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

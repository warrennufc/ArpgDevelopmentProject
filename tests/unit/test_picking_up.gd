extends "res://tests/unit/loot_case.gd"
## Getting things off the ground and into the bag (spec 0010, rules 8 to 12), in both
## control schemes. Loot never eats an attack.


func test_gold_comes_by_itself_from_two_metres() -> void:
	for scheme in SCHEMES:
		await open(scheme)
		var purse := sheet.gold
		lay(null, Vector3(2.1, 0, 0), 9)
		await stage.ticks(3)
		assert_eq(sheet.gold, purse, "2.1 m is too far")
		lay(null, Vector3(0, 0, 1.9), 14)
		await stage.ticks(1)
		assert_eq(sheet.gold, purse + 14, "1.9 m is not")
		assert_eq(loot.labels.gold_shown(), 14)
		lay(null, Vector3(0, 0, 1.5), 6)
		await stage.ticks(1)
		assert_eq(loot.labels.gold_shown(), 20, "two piles at once are one number")
		await stage.seconds(1.2)
		loot.labels.lay_out(0.0)
		assert_eq(loot.labels.gold_shown(), 0)


func test_f_takes_what_is_within_two_metres() -> void:
	for scheme in SCHEMES:
		await open(scheme)
		lay(item(), Vector3(2.1, 0, 0))
		await stage.tap(&"pick_up")
		await stage.ticks(2)
		assert_eq(in_bag(), 0, "2.1 m is too far")
		var far := lay(item(), Vector3(0, 0, 1.9))
		var near := lay(item(), Vector3(0, 0, -1.2))
		stage.tap(&"pick_up")
		await stage.ticks(1)
		assert_eq(in_bag(), 1, "on the tick of the press")
		assert_false(near in loot.drops, "the nearest first")
		assert_true(far in loot.drops, "one press, one item")
		assert_eq(sheet.bag[0], near.item)
		await stage.ticks(2)
		await stage.tap(&"pick_up")
		assert_eq(in_bag(), 2)


func test_f_held_takes_ten_in_a_second() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			await open(scheme, hz)
			for i in 10:
				lay(item(), Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 10.0) * 1.3)
			Input.action_press(&"pick_up")
			await stage.ticks(int(hz * 0.45))
			assert_eq(in_bag(), 5, "%d Hz: one every 0.1 s, not all at once" % hz)
			await stage.ticks(int(hz * 0.55) + 2)
			assert_eq(in_bag(), 10, "%d Hz" % hz)


func test_f_leaves_hidden_items_unless_alt_is_held() -> void:
	await open()
	sheet.level = 25
	lay(item(COMMON, &"plate_head_b1", 5), Vector3(1, 0, 0))
	await stage.tap(&"pick_up")
	await stage.ticks(1)
	assert_eq(in_bag(), 0)
	hold_key(KEY_ALT)
	await stage.tap(&"pick_up")
	assert_eq(in_bag(), 1)


## The same second of running, swinging or dodging with and without F: every place on the
## way and the tick of the blow have to be the same.
func test_f_stops_neither_a_run_nor_a_swing_nor_a_dodge() -> void:
	for scheme in SCHEMES:
		for doing: String in ["run", "swing", "dodge"]:
			var plain := await _second_of(doing, scheme, false)
			var looting := await _second_of(doing, scheme, true)
			assert_eq(looting["way"], plain["way"], "%s: the same path" % doing)
			assert_eq(looting["blows"], plain["blows"], "%s: the same contact" % doing)
			assert_eq(plain["taken"], 0)
			assert_true(looting["taken"] > 0, "%s: and he did take some" % doing)


func _second_of(doing: String, scheme: Player.ControlScheme, with_f: bool) -> Dictionary:
	await open(scheme)
	for i in 12:
		lay(item(), Vector3(1.5, 0, -i * 0.6))
	var mob := stand(Vector3(0, 0, -2)) if doing == "swing" else null
	stage.aim_at(Vector3(0, 0, -2) if mob else Vector3(0, 0, -6))
	await stage.ticks(2)
	var blows: Array[int] = []
	var way := PackedVector3Array()
	hero.attack.swing.contact.connect(func(_aim: Vector3) -> void: blows.append(way.size()))
	if with_f:
		Input.action_press(&"pick_up")
	match doing:
		"run" when scheme == WASD:
			Input.action_press(&"move_up")
		"dodge":
			Input.action_press(&"dodge")
		_:
			stage.mouse(true)
	for i in 110:
		await stage.ticks(1)
		way.append(hero.global_position)
	if doing == "swing":
		assert_true(blows.size() > 0, "he struck")
	return {"way": way, "blows": blows, "taken": in_bag()}


func test_an_enemy_near_the_label_is_attacked() -> void:
	for scheme in SCHEMES:
		await open(scheme)
		var drop := lay(item(), Vector3(1.5, 0, 0))
		await point_at(drop)
		var cursor: Vector3 = hero._cursor_ground_point()
		var mob := stand(cursor + Vector3(0.8 + 0.4, 0, 0))
		await stage.ticks(2)
		stage.mouse(true)
		await stage.ticks(1)
		assert_eq(hero.attack.target, mob, "scheme %d: it is for the enemy" % scheme)
		stage.mouse(false)
		await stage.ticks(1)
		assert_true(drop in loot.drops, "the label took no click")
		assert_true(hero.attack.swing.is_busy(), "he strikes")


func test_shift_and_click_always_attacks() -> void:
	for scheme in SCHEMES:
		await open(scheme)
		var drop := lay(item(), Vector3(1.5, 0, 0))
		await point_at(drop)
		hold_key(KEY_SHIFT)
		await click()
		await stage.ticks(1)
		assert_true(hero.attack.swing.is_busy(), "scheme %d: he swings" % scheme)
		assert_true(drop in loot.drops, "and it still lies there")
		_key(KEY_SHIFT, false)


func test_a_held_attack_takes_no_labels() -> void:
	for scheme in SCHEMES:
		await open(scheme)
		var mob := stand(Vector3(0, 0, -2))
		stage.aim_at(mob.global_position)
		await stage.ticks(2)
		stage.mouse(true)
		await stage.ticks(5)
		assert_true(hero.attack.swing.is_busy())
		for i in 5:
			var drop := lay(item(), Vector3(1.5, 0, 0.3 * i))
			await point_at(drop)
			await stage.ticks(4)
		assert_eq(loot.drops.size(), 5, "scheme %d" % scheme)


func test_held_after_a_label_the_button_does_nothing_more() -> void:
	for scheme in SCHEMES:
		await open(scheme)
		var drop := lay(item(), Vector3(0.9, 0, 0))
		await point_at(drop)
		stage.mouse(true)
		await stage.ticks(1)
		assert_eq(in_bag(), 1, "taken on the press")
		stage.aim_at(Vector3(5, 0, 5))
		var at := hero.global_position
		await stage.ticks(40)
		assert_false(hero.attack.swing.is_busy(), "scheme %d: no swing" % scheme)
		assert_almost_eq(hero.global_position, at, 0.01, "scheme %d: no walk" % scheme)
		stage.mouse(false)
		await stage.ticks(1)
		stage.mouse(true)
		await stage.ticks(2)
		assert_true(
			hero.attack.swing.is_busy() or hero.has_move_target(), "the next press counts again"
		)


func test_with_wasd_a_label_is_taken_near_and_swung_at_far() -> void:
	await open(WASD)
	var near := lay(item(), Vector3(1.9, 0, 0))
	await point_at(near)
	await click()
	assert_false(near in loot.drops, "1.9 m")
	assert_false(hero.attack.swing.is_busy())
	var far := lay(item(), Vector3(5, 0, 0))
	await point_at(far)
	await click()
	await stage.ticks(1)
	assert_true(far in loot.drops, "5 m")
	assert_true(hero.attack.swing.is_busy())


func test_a_click_walks_there_and_takes_it_at_one_metre() -> void:
	for hz in TICK_RATES:
		await open(CLICK, hz)
		var drop := lay(item(), Vector3(5, 0, 0))
		await point_at(drop)
		await click()
		assert_true(hero.has_move_target())
		var ticks := 0
		while drop in loot.drops and ticks < hz * 3:
			assert_true(loot._metres(drop) > 0.99)
			await stage.ticks(1)
			ticks += 1
		assert_eq(in_bag(), 1, "%d Hz" % hz)
		assert_almost_eq(loot._metres(drop), 1.0, 0.12, "%d Hz" % hz)
		assert_false(hero.has_move_target(), "and stands")


func test_any_other_order_leaves_it() -> void:
	for order: String in ["ground", "dodge", "enemy", "death"]:
		await open(CLICK)
		var drop := lay(item(), Vector3(6, 0, 0))
		await point_at(drop)
		await click()
		await stage.ticks(10)
		assert_eq(loot._walks_for, drop)
		match order:
			"ground":
				# Past the item, so that he comes right by it.
				stage.aim_at(Vector3(12, 0, 0))
				await click()
			"dodge":
				stage.aim_at(Vector3(0, 0, 9))
				await stage.tap(&"dodge")
				await stage.seconds(1.0)
				# Even if the dodge should bring him right up to it.
				hero.global_position = drop.spot + Vector3(0.5, 0, 0)
			"enemy":
				stage.aim_at(stand(Vector3(8, 0, 0)).global_position)
				await stage.ticks(1)
				await click()
			"death":
				hero.take_hit(99999.0, Vector3.ZERO)
		await stage.seconds(1.6)
		assert_true(drop in loot.drops, order)
		assert_eq(in_bag(), 0, order)


func test_a_full_bag_says_so_once_a_press() -> void:
	for scheme in SCHEMES:
		await open(scheme)
		sheet.bag.fill(item())
		assert_eq(sheet.bag.size(), 40)
		var drop := lay(item(), Vector3(0.9, 0, 0))
		Input.action_press(&"pick_up")
		await stage.ticks(1)
		var hopped := drop._hop_left > 0.0
		await stage.seconds(0.5)
		Input.action_release(&"pick_up")
		assert_eq(told, ["Bag full"], "held for half a second")
		assert_true(hopped, "it hops")
		assert_true(drop in loot.drops, "the 41st stays")
		await stage.ticks(1)
		await stage.tap(&"pick_up")
		assert_eq(told.size(), 2, "a new press says it again")
		await point_at(drop)
		await click()
		assert_eq(told.size(), 3, "a click too")
		assert_false(hero.attack.swing.is_busy())


func test_what_he_put_down_waits_until_he_has_gone_away() -> void:
	await open()
	sheet.add_to_bag(item(RARE))
	var drop := loot.put_down(sheet.drop_from_bag(0))
	await stage.seconds(0.4)
	var out := MeleeChaser.planar_distance(drop.spot, hero.global_position)
	assert_true(out >= 0.79 and out <= 1.61, "it lands like any other")
	await stage.tap(&"pick_up")
	assert_eq(in_bag(), 0, "not straight back")
	hero.global_position = drop.spot + Vector3(2.9, 0, 0)
	await stage.ticks(2)
	hero.global_position = drop.spot + Vector3(1, 0, 0)
	await stage.ticks(2)
	await stage.tap(&"pick_up")
	assert_eq(in_bag(), 0, "2.9 m was not away")
	hero.global_position = drop.spot + Vector3(3.1, 0, 0)
	await stage.ticks(2)
	hero.global_position = drop.spot + Vector3(1, 0, 0)
	await stage.ticks(2)
	await stage.tap(&"pick_up")
	assert_eq(in_bag(), 1)


func test_ctrl_and_click_drops_it_out_of_the_bag() -> void:
	HeroSheet._sheets.clear()
	var main: Node = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	var hud := main.get_node("GameHud") as GameHud
	var ground := main.get_node("GroundLoot") as GroundLoot
	hud.toggle(hud.hero_window)
	var hauberk := hud.sheet.bag[0] as GearItem
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	hud.hero_window.bag_cells[0]._gui_input(event)
	assert_eq(hud.sheet.bag[0], hauberk, "a plain click leaves it")
	event.ctrl_pressed = true
	hud.hero_window.bag_cells[0]._gui_input(event)
	assert_eq(hud.sheet.bag[0], null)
	assert_eq(ground.drops.size(), 1)
	assert_eq(ground.drops[0].item, hauberk)
	ground.said.emit("Bag full")
	assert_eq(hud._notice.text, "Bag full")
	main.free()

extends "res://tests/unit/click_way_case.gd"
## Clicked enemies behind walls, and enemies in the way, which are not on the map
## (spec 0001, "Click to move finds its way", rules 5 and 6).


func test_he_walks_round_a_corner_to_a_clicked_enemy_and_strikes() -> void:
	for hz in TICK_RATES:
		await open_field(hz, [box(-4, -2.5, 2.5, -2), box(2, -2, 2.5, 3)])
		var dummy := stage.spawn(DUMMY, Vector3(4.5, 0, -4))
		await stage.ticks(2)
		var full := life(dummy)
		await click(dummy.position)
		stage.aim_at(Vector3(-6, 0, 6))
		await stage.seconds(3.0)
		assert_almost_eq(full - life(dummy), stage.player.attack.data.damage, 0.01, "one blow")


func test_an_enemy_off_the_map_is_walked_up_to() -> void:
	# In a niche the map leaves out, deeper than his reach from its edge.
	var niche: Array[PackedVector2Array] = [
		box(4, -1, 9, -0.6), box(4, 0.6, 9, 1), box(8.6, -0.6, 9, 0.6)
	]
	for hz in TICK_RATES:
		await open_field(hz, niche)
		var dummy := stage.spawn(DUMMY, Vector3(7, 0, 0))
		await stage.ticks(2)
		var full := life(dummy)
		await click(dummy.position)
		await stage.seconds(2.5)
		assert_true(life(dummy) < full, "%d Hz: stands at %s" % [hz, stage.player.position])


func test_he_never_strikes_through_a_wall() -> void:
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, [box(-3, -1.2, 3, -0.9)])
		var dummy := stage.spawn(DUMMY, Vector3(0, 0, -2.1))
		await stage.ticks(2)
		assert_true(player.attack.in_reach(dummy), "the test needs him in reach")
		var blind := [0]
		player.attack.swing.started.connect(
			func(_aim: Vector3) -> void:
				blind[0] += 0 if MeleeChaser.no_wall_between(player, dummy) else 1
		)
		var full := life(dummy)
		stage.aim_at(dummy.position)
		stage.mouse(true)
		await stage.seconds(0.5)
		assert_true(player.current_speed() > 3.0, "%d Hz: he walks round" % hz)
		await stage.seconds(2.0)
		assert_eq(blind[0], 0, "%d Hz: no swing until he sees it" % hz)
		assert_true(life(dummy) < full, "%d Hz: then he strikes" % hz)


func test_a_closed_row_of_enemies_stops_him() -> void:
	# A lane three metres wide.
	var lane: Array[PackedVector2Array] = [box(-2, -12, -1.5, 12), box(1.5, -12, 2, 12)]
	var goal := Vector3(0, 0, -9)
	for hz in TICK_RATES:
		for held: bool in [false, true]:
			var player: Player = await open_field(hz, lane)
			var label := "%d Hz, held %s: " % [hz, held]
			var row: Array[Node3D] = []
			for x: float in [-1.0, 0.0, 1.0]:
				row.append(stage.spawn(DUMMY, Vector3(x, 0, -3)))
			await stage.ticks(2)
			await click(goal)
			if held:
				stage.mouse(true)
			# Half a second to get there, and the one second he may take to see it.
			await stage.seconds(1.6)
			var at := player.global_position
			assert_almost_eq(player.current_speed(), 0.0, 0.001, label + "stands")
			assert_false(player.has_move_target(), label + "ready for the next order")
			await stage.seconds(0.5)
			assert_almost_eq(player.global_position, at, 0.001, label + "and stays")
			row[1].free()
			if not held:
				await click(goal)
			await stage.seconds(2.0)
			assert_true(gap(goal) < 0.25, label + "then goes on")


func test_an_enemy_he_can_not_get_to_is_given_up() -> void:
	var pen: Array[PackedVector2Array] = [
		box(3, -3, 9, -2.6), box(3, 2.6, 9, 3), box(3, -2.6, 3.4, 2.6), box(8.6, -2.6, 9, 2.6)
	]
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, pen)
		var dummy := stage.spawn(DUMMY, Vector3(6, 0, 0))
		await stage.ticks(2)
		var full := life(dummy)
		await click(dummy.position)
		await stage.seconds(2.0)
		assert_eq(life(dummy), full, "%d Hz: no blow through the wall" % hz)
		assert_almost_eq(player.current_speed(), 0.0, 0.001, "%d Hz: he stands" % hz)
		assert_true(player.is_idle(), "%d Hz: ready for the next order" % hz)


func test_a_tap_on_an_enemy_counts_after_a_walk_he_gave_up() -> void:
	var lane: Array[PackedVector2Array] = [box(-2, -12, -1.5, 12), box(1.5, -12, 2, 12)]
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, lane)
		var row: Array[Node3D] = []
		for x: float in [-1.0, 0.0, 1.0]:
			row.append(stage.spawn(DUMMY, Vector3(x, 0, -3)))
		await stage.ticks(2)
		await click(Vector3(0, 0, -9))
		await stage.seconds(1.6)
		assert_true(player._path.gave_up, "the test needs a walk given up")
		assert_true(player.attack.in_reach(row[1]), "and an enemy in reach")
		var full := life(row[1])
		stage.aim_at(row[1].position)
		# Down and up again before the next tick.
		stage.mouse(true)
		stage.mouse(false)
		await stage.seconds(1.0)
		assert_true(life(row[1]) < full, "%d Hz: the tap brings no blow" % hz)

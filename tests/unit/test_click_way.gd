extends "res://tests/unit/click_way_case.gd"
## Click to move goes round walls (spec 0001, "Click to move finds its way", #138).

## The hero starts in the crook of an L: one arm ahead of him, one to his right.
const BEHIND_L := Vector3(4, 0, -4)
## The most that may pass between two asks of the map.
const TENTH := 0.1


func _l_wall() -> Array[PackedVector2Array]:
	return [box(-4, -2.5, 2.5, -2), box(2, -2, 2.5, 3)]


## A ravine with a bridge far to the left, as in the spec's worked example.
func _ravine() -> Array[PackedVector2Array]:
	return [box(-10, -5, 14, -3)]


func test_he_walks_round_an_l_shaped_wall_without_stopping() -> void:
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, _l_wall())
		var label := "%d Hz: " % hz
		var yaw := player.rotation.y
		await click(BEHIND_L)
		assert_true(player.current_speed() > 0.0, label + "sets off on the tick of the click")
		# The shorter way leads round the lower end of the arm at his right.
		var corner := Player.facing_yaw(Vector3(2, 0, 3.5))
		var before := absf(angle_difference(yaw, corner))
		var after := absf(angle_difference(player.rotation.y, corner))
		assert_true(after < before, label + "and turns to the first corner on it")
		var slowest := INF
		for i in 5 * hz:
			await stage.ticks(1)
			if not player.has_move_target():
				break
			if i > hz / 3 and gap(BEHIND_L) > 0.6:
				slowest = minf(slowest, player.current_speed())
		assert_true(gap(BEHIND_L) < 0.25, label + "ends %.2f m off" % gap(BEHIND_L))
		assert_true(slowest > 3.5, label + "slows to %.1f m/s on the way" % slowest)


func test_he_never_turns_back_at_corners_a_metre_apart() -> void:
	# A blunt pillar whose corners follow each other faster than he looks at the map.
	var pillar := PackedVector2Array()
	for i in 8:
		pillar.append(Vector2(3, 0) + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * 1.3)
	var goal := Vector3(7.5, 0, 0.2)
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, [pillar])
		var label := "%d Hz: " % hz
		player.stats.set_bonus(&"test", 0.5)
		await click(goal)
		var left := INF
		var top := 0.0
		for i in 3 * hz:
			await stage.ticks(1)
			if not player.has_move_target():
				break
			var now := player._path.left()
			assert_true(now < left + 0.001, label + "turns back at %s" % player.global_position)
			left = now
			var speed := player.current_speed()
			if now > 0.8:
				assert_true(speed > top * 0.85, label + "brakes to %.1f m/s" % speed)
			top = maxf(top, speed)
		assert_true(top > 8.5, label + "gets up to speed")
		assert_true(gap(goal) < 0.25, label + "arrives")


func test_a_held_button_sweeps_across_a_post_without_a_stutter() -> void:
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, [box(3, -0.6, 4.2, 0.6)])
		var label := "%d Hz: " % hz
		stage.mouse(true)
		var ways: Array[Vector2] = []
		for i in int(2.0 * hz):
			# Eight metres ahead of him, from one side of the post to the other.
			var ahead := Vector3(8, 0, lerpf(-4, 4, i / (2.0 * hz)))
			stage.aim_at(Vector3(player.global_position.x, 0, 0) + ahead)
			await stage.ticks(1)
			ways.append(flat(player.velocity))
			if i > hz / 3:
				assert_true(ways[-1].length() > 3.0, label + "stops after %d ticks" % i)
			var past := i - int(TENTH * hz)
			if past > 0:
				var bend := absf(rad_to_deg(ways[past].angle_to(ways[-1])))
				assert_true(bend <= 90.0, label + "swings by %.0f degrees" % bend)
		assert_true(player.global_position.x > 6.0, label + "and gets past the post")


func test_a_held_button_steers_on_open_ground_as_without_a_map() -> void:
	for hz in TICK_RATES:
		var tracks: Array = []
		for mapped: bool in [true, false]:
			var player: Player = await open_field(hz, [], mapped)
			player.rotation.y = 0.0
			var track := PackedVector3Array()
			stage.mouse(true)
			for i in 2 * hz:
				var turn := 4.0 * i / hz
				var ahead := Vector3(cos(turn), 0, sin(turn)) * 5.0
				stage.aim_at(ahead)
				await stage.ticks(1)
				track.append(flat3(player.global_position) + Vector3.UP * player.rotation.y)
			stage.mouse(false)
			tracks.append(track)
		for i in tracks[0].size():
			if tracks[0][i].distance_to(tracks[1][i]) > 0.0001:
				fail("%d Hz: leaves the straight line on tick %d" % [hz, i])
				break
		assert_eq(tracks[0].size(), 2 * hz)


func test_a_held_button_never_runs_off_to_a_far_bridge() -> void:
	var over := Vector3(0, 0, -7)
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, _ravine())
		var label := "%d Hz: " % hz
		stage.aim_at(over)
		stage.mouse(true)
		await stage.seconds(2.5)
		assert_true(gap(Vector3(0, 0, -2.5)) < 0.8, label + "waits at the edge")
		var at := player.global_position
		await stage.seconds(1.0)
		assert_almost_eq(player.global_position, at, 0.001, label + "and stands there")
		assert_almost_eq(player.current_speed(), 0.0, 0.001)
		stage.mouse(false)
		await stage.seconds(0.3)
		assert_almost_eq(player.global_position, at, 0.001, label + "letting go changes nothing")
		stage.mouse(true)
		await stage.seconds(0.1)
		stage.mouse(false)
		await stage.seconds(6.0)
		assert_true(gap(over) < 0.25, label + "a click takes him over the bridge")


func test_he_stops_dead_just_behind_a_corner() -> void:
	var goal := Vector3(2.9, 0, 2.6)
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, _l_wall())
		await click(goal)
		await stage.seconds(2.5)
		assert_true(gap(goal) < 0.25, "%d Hz: %.2f m off" % [hz, gap(goal)])
		assert_false(player.has_move_target())
		var at := player.global_position
		for i in 30:
			await stage.ticks(1)
			assert_almost_eq(player.global_position, at, 0.0001, "%d Hz: trembles" % hz)


func test_off_the_map_he_walks_out_on_the_tick_of_the_click() -> void:
	# A nook the map leaves out, with its mouth away from the click.
	var nook: Array[PackedVector2Array] = [
		box(-2, -1, 2, -0.6), box(-2, 0.6, 2, 1), box(1.2, -0.6, 2, 0.6)
	]
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, nook)
		await click(Vector3(6, 0, 0))
		assert_true(player.current_speed() > 0.0, "%d Hz: sets off" % hz)
		await stage.seconds(3.5)
		assert_true(gap(Vector3(6, 0, 0)) < 0.25, "%d Hz: stuck at %s" % [hz, player.position])


func test_a_click_he_can_not_get_to_ends_at_the_nearest_point() -> void:
	# A yard with no gate.
	var yard: Array[PackedVector2Array] = [
		box(3, -3, 9, -2.6), box(3, 2.6, 9, 3), box(3, -2.6, 3.4, 2.6), box(8.6, -2.6, 9, 2.6)
	]
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, yard)
		await click(Vector3(5, 0, 0))
		var end := player.get_move_target()
		assert_true(end.x < 3.0, "%d Hz: he is sent to %s" % [hz, end])
		var markers := stage.find_children("*", "ClickMarker", true, false)
		assert_almost_eq(flat(markers[0].global_position), flat(end), 0.01, "the marker shows it")
		await stage.seconds(1.5)
		assert_true(gap(end) < 0.25, "%d Hz: he goes there" % hz)
		var at := player.global_position
		# Deeper in the yard, with the same nearest point: he only turns to it.
		var deeper := Vector3(5.3, 0, at.z)
		player.rotation.y = Player.facing_yaw(Vector3.BACK)
		await click(deeper)
		var short_end := player._path.end()
		assert_true(flat(short_end - deeper).length() > 2.0, "the test needs ground out of reach")
		assert_true(flat(short_end - at).length() < 0.2, "and its end at his feet: %s" % short_end)
		await stage.seconds(0.4)
		assert_almost_eq(player.global_position, at, 0.001, "%d Hz: and stays there" % hz)
		var off := absf(angle_difference(player.rotation.y, Player.facing_yaw(Vector3.RIGHT)))
		assert_true(off < 0.05, "%d Hz: and faces the click" % hz)


func test_a_click_at_his_feet_only_turns_him() -> void:
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, [])
		var at := player.global_position
		await click(at + Vector3(0.15, 0, 0))
		await stage.seconds(0.4)
		assert_almost_eq(player.global_position, at, 0.001, "%d Hz: stays" % hz)
		var to := absf(angle_difference(player.rotation.y, Player.facing_yaw(Vector3.RIGHT)))
		assert_true(to < 0.05, "%d Hz: and faces it" % hz)


func test_what_clears_a_destination_clears_the_way() -> void:
	var player: Player = await open_field(120, _l_wall())
	for how: StringName in [&"move_down", &"dodge"]:
		await click(BEHIND_L)
		await stage.ticks(5)
		assert_true(player.has_move_target())
		await stage.tap(how)
		assert_false(player.has_move_target(), "%s forgets it" % how)
		assert_eq(player._path._way.size(), 0, "%s forgets the way" % how)
		await stage.seconds(1.0)
		assert_almost_eq(player.current_speed(), 0.0, 0.001, "%s: he stays" % how)


func flat3(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

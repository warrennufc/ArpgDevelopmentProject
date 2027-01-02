extends "res://tests/test_case.gd"
## Which way a staggered hero faces (#493). The stagger's feet stand on the ground, so his heading
## is the one he had at the blow until he has his body back. Any key gives it back on its own tick.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 144]
const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const CLICK := Player.ControlScheme.CLICK_TO_MOVE
## Seconds a stagger lasts, and how long he then has to come round to the cursor.
const STAGGER := 0.95
const COME_ROUND := 0.3

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_he_keeps_his_heading_while_the_cursor_goes_round_him() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(WASD, hz)
		var heading := player.rotation.y
		player.take_hit(5.0, Vector3(0, 0, -3), true)
		var most := 0.0
		for i in floori((STAGGER - 0.05) * hz):
			_aim(heading + TAU * i / (STAGGER * hz))
			await stage.ticks(1)
			most = maxf(most, _off(player, heading))
		assert_true(player.model.reactions.is_full_body(), "%d Hz: still staggering" % hz)
		assert_true(most < 0.1, "%d Hz: turned %.1f degrees in the stagger" % [hz, most])


func test_a_second_blow_finds_him_on_the_same_heading_and_holds_it_on() -> void:
	var player: Player = await _open(WASD, 60)
	var heading := player.rotation.y
	player.take_hit(5.0, Vector3(0, 0, -3), true)
	_aim(heading + 2.0)
	await stage.seconds(0.6)
	player.take_hit(5.0, Vector3(3, 0, 0), true)
	await stage.seconds(STAGGER - 0.1)
	assert_true(player.model.reactions.is_full_body(), "the second stagger runs its own length")
	assert_true(_off(player, heading) < 0.1, "turned %.1f degrees" % _off(player, heading))


func test_any_key_turns_him_on_its_own_tick() -> void:
	for hz in TICK_RATES:
		for action: StringName in [&"move_up", &"attack_primary", &"dodge"]:
			var player: Player = await _open(WASD, hz)
			var heading := player.rotation.y
			player.take_hit(5.0, Vector3(0, 0, -3), true)
			_aim(heading + 2.0)
			await stage.seconds(0.3)
			_aim(heading + 2.0)  # the blow has moved him
			assert_true(_off(player, heading) < 0.1, "%s at %d Hz: held so far" % [action, hz])
			Input.action_press(action)
			await stage.ticks(1)
			var turned := _off(player, heading)
			# A walk turns him by the usual share of the way; a swing and a dodge go all the way.
			var due := rad_to_deg(2.0) * (1.0 - exp(-player.turn_speed / hz))
			if action != &"move_up":
				due = rad_to_deg(2.0)
			if action == &"dodge":
				assert_false(player.dodge.backward, "leaps at the cursor face first")
			assert_almost_eq(turned, due, 1.0, "%s at %d Hz, same tick" % [action, hz])


func test_he_comes_round_to_the_cursor_when_it_is_over() -> void:
	for hz in TICK_RATES:
		for away: float in [0.6, 3.0]:
			var player: Player = await _open(WASD, hz)
			var heading := player.rotation.y
			player.take_hit(5.0, Vector3(0, 0, -3), true)
			_aim(heading + away)
			# The widest turn in a tick is the one an unhurt hero makes as the cursor jumps.
			var most := 1.0 - exp(-player.turn_speed / hz)
			var last := player.rotation.y
			var step := 0.0
			for i in ceili((STAGGER + COME_ROUND) * hz):
				_aim(heading + away)
				await stage.ticks(1)
				step = maxf(step, absf(wrapf(player.rotation.y - last, -PI, PI)))
				last = player.rotation.y
			var left := _off(player, heading + away)
			assert_true(left < 2.0, "%d Hz: %.1f degrees short of the cursor" % [hz, left])
			assert_true(step <= away * most + 0.01, "%d Hz: %.2f rad in a tick" % [hz, step])


func test_a_flinch_leaves_him_free_to_turn() -> void:
	var player: Player = await _open(WASD, 60)
	var heading := player.rotation.y
	player.take_hit(1.0, Vector3(0, 0, -3))
	assert_eq(player.model.reactions.current_kind(), &"flinch")
	_aim(heading + 2.0)
	await stage.ticks(1)
	assert_true(_off(player, heading) > 20.0, "turned %.1f degrees" % _off(player, heading))


func test_click_to_move_holds_too_and_a_click_ends_it() -> void:
	var player: Player = await _open(CLICK, 60)
	player.set_move_target(Vector3(0, 0, -3))
	await stage.seconds(1.2)
	var heading := player.rotation.y
	player.take_hit(5.0, player.global_position + Vector3(3, 0, 0), true)
	_aim(heading + 2.0)
	await stage.seconds(0.4)
	assert_true(player.model.reactions.is_full_body(), "staggers")
	assert_true(_off(player, heading) < 0.1, "turned %.1f degrees" % _off(player, heading))
	stage.mouse(true)
	await stage.ticks(1)
	assert_true(_off(player, heading) > 20.0, "turned %.1f degrees" % _off(player, heading))


func _open(scheme: Player.ControlScheme, hz: int) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	stage.aim_at(Vector3(0, 0, -8))
	await stage.settle()
	return stage.player


## Puts the cursor 5 m from him, where he would have to face with this rotation.y.
func _aim(yaw: float) -> void:
	stage.aim_at(stage.player.global_position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 5.0)


## Degrees between his heading and this one.
func _off(player: Player, yaw: float) -> float:
	return absf(rad_to_deg(wrapf(player.rotation.y - yaw, -PI, PI)))

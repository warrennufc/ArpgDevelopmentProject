extends "res://tests/test_case.gd"
## Fighting with the real player scene: swings in both control schemes, hits
## taken, death and coming back (specs 0002 and 0003), at 60 and 120 Hz.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const CLICK := Player.ControlScheme.CLICK_TO_MOVE
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(scheme: Player.ControlScheme, hz := 120) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	stage.aim_at(Vector3(8, 0, 0))
	await stage.settle()
	return stage.player


func _life(mob: Node) -> float:
	return (mob.get_node("Health") as Health).life


func test_swing_starts_on_the_press_and_lands_on_the_contact_tick() -> void:
	for hz in TICK_RATES:
		for scheme: Player.ControlScheme in [WASD, CLICK]:
			var player: Player = await _open(scheme, hz)
			var label := "%d Hz, scheme %d" % [hz, scheme]
			var dummy := stage.spawn(DUMMY, Vector3(2, 0, 0))
			stage.aim_at(dummy.position)
			await stage.ticks(2)
			var full := _life(dummy)
			stage.mouse(true)
			await stage.ticks(1)
			stage.mouse(false)
			assert_true(player.attack.is_winding_up(), label + ": answers on the same tick")
			var contact := PlayerDodge.tick_of(player.attack.data.windup, hz)
			await stage.ticks(contact - 2)
			assert_eq(_life(dummy), full, label + ": not before the contact tick")
			await stage.ticks(1)
			assert_true(_life(dummy) < full, label + ": lands on the contact tick")
			await stage.seconds(1.2)
			var hurt := full - _life(dummy)
			assert_almost_eq(hurt, player.attack.data.damage, 0.01, label + ": one click, one blow")


func test_hero_stands_still_through_the_wind_up_and_walks_after() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(WASD, hz)
		await stage.tap(&"attack_primary")
		Input.action_press(&"move_up")
		await stage.seconds(0.2)
		assert_eq(player.current_speed(), 0.0, "%d Hz: rooted in the wind-up" % hz)
		await stage.seconds(0.25)
		assert_true(player.current_speed() > 0.0, "%d Hz: moving ends the recovery" % hz)


func test_clicking_a_far_enemy_walks_into_reach_and_strikes() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(CLICK, hz)
		var dummy := stage.spawn(DUMMY, Vector3(6, 0, 0))
		stage.aim_at(dummy.position)
		await stage.ticks(2)
		stage.mouse(true)
		await stage.ticks(1)
		stage.mouse(false)
		stage.aim_at(Vector3(0, 0, 9))
		await stage.seconds(1.8)
		assert_true(_life(dummy) < 1.0 or player.global_position.x > 2.5, "%d Hz: walked" % hz)
		assert_true(
			_life(dummy) < (dummy.get_node("Health") as Health).max_life, "%d Hz: struck" % hz
		)
		assert_true(player.global_position.x < 5.5, "%d Hz: stopped in reach" % hz)
		assert_false(player.has_move_target(), "%d Hz: and stands" % hz)


func test_holding_on_after_a_kill_does_not_walk_onto_the_body() -> void:
	var player: Player = await _open(CLICK)
	var crab := stage.spawn("res://scenes/world/mobs/shellback_crab_mob.tscn", Vector3(2.4, 0, 0))
	crab.health.life = 1.0
	stage.aim_at(crab.position)
	await stage.ticks(2)
	stage.mouse(true)
	await stage.seconds(0.5)
	assert_false(crab.health.is_alive(), "dies to one blow")
	var at := player.global_position
	await stage.seconds(0.6)
	assert_almost_eq(player.global_position, at, 0.02, "held button, no walk")
	stage.mouse(false)
	await stage.ticks(2)
	stage.mouse(true)
	await stage.seconds(0.3)
	assert_true(player.global_position.distance_to(at) > 0.3, "a new click walks again")


func test_holding_keeps_swinging_at_the_full_cadence() -> void:
	for scheme: Player.ControlScheme in [WASD, CLICK]:
		var player: Player = await _open(scheme)
		var dummy := stage.spawn(DUMMY, Vector3(2, 0, 0))
		stage.aim_at(dummy.position)
		await stage.ticks(2)
		var starts: Array[int] = []
		player.attack.swing.started.connect(
			func(_aim: Vector3) -> void: starts.append(Engine.get_physics_frames())
		)
		stage.mouse(true)
		await stage.seconds(2.0)
		assert_eq(starts.size(), 3, "scheme %d swings" % scheme)
		if starts.size() == 3:
			var gap := player.attack.data.total_time() * 120.0
			assert_almost_eq(starts[1] - starts[0], gap, 1.01, "scheme %d cadence" % scheme)


func test_one_swing_strikes_everyone_in_the_arc_and_no_one_behind() -> void:
	await _open(WASD)
	var left := stage.spawn(DUMMY, Vector3(1.6, 0, -1.2))
	var right := stage.spawn(DUMMY, Vector3(1.6, 0, 1.2))
	var behind := stage.spawn(DUMMY, Vector3(-1.6, 0, 0))
	await stage.ticks(2)
	await stage.tap(&"attack_primary")
	await stage.seconds(0.5)
	var full := (left.get_node("Health") as Health).max_life
	assert_true(_life(left) < full, "left")
	assert_true(_life(right) < full, "right")
	assert_eq(_life(behind), full, "behind")


func test_heavy_blow_staggers_only_an_idle_hero_and_any_press_ends_it() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(WASD, hz)
		player.take_hit(5.0, Vector3(3, 0, 0), true)
		await stage.ticks(3)
		assert_true(player.model.reactions.is_full_body(), "%d Hz: staggers" % hz)
		Input.action_press(&"move_up")
		await stage.ticks(1)
		assert_true(player.current_speed() > 0.0, "%d Hz: never loses control" % hz)
		assert_false(player.model.reactions.is_full_body(), "%d Hz: stagger gone" % hz)
		await stage.ticks(5)
		player.take_hit(5.0, Vector3(3, 0, 0), true)
		await stage.ticks(2)
		assert_false(player.model.reactions.is_full_body(), "%d Hz: only a flinch" % hz)


func test_light_hits_in_a_row_show_one_flinch() -> void:
	var player: Player = await _open(WASD)
	var shown := [0]
	player.model.reactions.reaction_started.connect(
		func(_clip: StringName, _kind: StringName) -> void: shown[0] += 1
	)
	for i in 5:
		player.take_hit(1.0, Vector3(3, 0, 0))
		await stage.seconds(0.1)
	assert_eq(shown[0], 1, "flinches in half a second")
	await stage.seconds(0.4)
	player.take_hit(1.0, Vector3(3, 0, 0))
	await stage.ticks(3)
	assert_eq(shown[0], 2, "and one more after the gap")


func test_death_ignores_input_then_stands_up_at_the_start() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(CLICK, hz)
		var start := player.global_position
		player.set_move_target(Vector3(5, 0, 0))
		await stage.seconds(0.6)
		player.vitals.respawn_delay = 0.5
		player.take_hit(99999.0, Vector3(8, 0, 0))
		assert_true(player.vitals.is_down())
		await stage.seconds(0.2)
		var fell := player.global_position
		await stage.tap(&"dodge")
		stage.mouse(true)
		await stage.ticks(5)
		stage.mouse(false)
		assert_false(player.dodge.is_running(), "%d Hz: the dead don't dodge" % hz)
		assert_almost_eq(player.global_position, fell, 0.05, "%d Hz: or walk" % hz)
		await stage.seconds(0.4)
		assert_false(player.vitals.is_down(), "%d Hz: alive again" % hz)
		assert_almost_eq(player.global_position, start, 0.05, "%d Hz: at the start" % hz)
		assert_eq(player.health.life, player.health.max_life)


func test_falling_out_of_the_world_brings_the_hero_back() -> void:
	var player: Player = await _open(WASD)
	var start := player.global_position
	player.global_position.y = start.y - 20.0
	await stage.ticks(2)
	assert_almost_eq(player.global_position, start, 0.1)

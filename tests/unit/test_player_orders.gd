extends "res://tests/test_case.gd"
## What becomes of a press around a dodge or a death (spec 0003), in both
## control schemes and at 60 and 120 Hz. From QA's review of PR 191.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const SCHEMES: Array[Player.ControlScheme] = [
	Player.ControlScheme.WASD_MOUSE_AIM, Player.ControlScheme.CLICK_TO_MOVE
]
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const LEAP := preload("res://data/dodges/warrior_leap.tres")
const DASH := preload("res://data/dodges/ranger_dash.tres")

var stage: CombatStage
var starts: Array[int] = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


## A hero with one dummy at a place, the cursor on it, and every swing noted.
func _open(scheme: Player.ControlScheme, hz: int, dummy_at: Vector3) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	stage.spawn(DUMMY, dummy_at)
	stage.aim_at(dummy_at)
	await stage.settle()
	starts = []
	stage.player.attack.swing.started.connect(
		func(_aim: Vector3) -> void: starts.append(Engine.get_physics_frames())
	)
	return stage.player


func _click() -> void:
	stage.mouse(true)
	await stage.ticks(1)
	stage.mouse(false)


func _die_and_rise(player: Player) -> void:
	player.vitals.respawn_delay = 0.2
	player.take_hit(99999.0, Vector3(9, 0, 0))
	await stage.seconds(0.3)
	assert_false(player.vitals.is_down(), "alive again")


func test_a_clicked_enemy_is_forgotten_in_death() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.CLICK_TO_MOVE, hz, Vector3(8, 0, 0))
		var start := player.global_position
		await _click()
		await stage.seconds(0.5)
		assert_true(player.global_position.x > 1.0, "%d Hz: on the way" % hz)
		await _die_and_rise(player)
		await stage.seconds(1.0)
		assert_almost_eq(player.global_position, start, 0.05, "%d Hz: stays" % hz)
		assert_eq(starts.size(), 0, "%d Hz: no swing" % hz)


func test_a_press_buffered_before_death_never_swings() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			var player: Player = await _open(scheme, hz, Vector3(2, 0, 0))
			await _click()
			await stage.seconds(0.6)
			await _click()
			assert_true(player.attack.swing.has_buffered_press(), "the press waits")
			await _die_and_rise(player)
			await stage.seconds(0.5)
			assert_eq(starts.size(), 1, "%d Hz, scheme %d" % [hz, scheme])


func test_attack_on_the_dodges_tick_is_dropped() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			var player: Player = await _open(scheme, hz, Vector3(6, 0, 0))
			player.dodge_data = DASH
			Input.action_press(&"dodge")
			await _click()
			Input.action_release(&"dodge")
			assert_true(player.dodge.is_running(), "the dodge wins")
			await stage.seconds(1.0)
			var label := "%d Hz, scheme %d" % [hz, scheme]
			assert_eq(starts.size(), 0, label)
			assert_almost_eq(player.global_position.x, DASH.distance, 0.05, label + ": stands")


func test_click_late_in_a_dodge_swings_the_tick_control_returns() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			var player: Player = await _open(scheme, hz, Vector3(6, 0, 0))
			player.dodge_data = DASH
			# A swing the dodge throws away must not hold back the next one.
			await _click()
			player.attack.swing.reset()
			player.attack.swing.press(Vector3.RIGHT)
			await stage.ticks(hz / 10)
			player.clear_move_target()
			starts = []
			await stage.tap(&"dodge")
			var pressed := Engine.get_physics_frames()
			await stage.seconds(0.15)
			await _click()
			await stage.seconds(0.4)
			var label := "%d Hz, scheme %d" % [hz, scheme]
			assert_eq(starts.size(), 1, label)
			if starts.size() == 1:
				var back := PlayerDodge.tick_of(player.dodge.control_returns(), hz)
				assert_eq(starts[0] - pressed + 1, back, label + ": swing's tick")


func test_click_too_early_in_a_dodge_is_let_go() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			var player: Player = await _open(scheme, hz, Vector3(6, 0, 0))
			player.dodge_data = LEAP
			await stage.tap(&"dodge")
			await stage.seconds(0.13)
			await _click()
			await stage.seconds(1.2)
			assert_eq(starts.size(), 0, "%d Hz, scheme %d: 0.5 s early" % [hz, scheme])


func test_click_on_a_far_enemy_late_in_a_dodge_walks_there_and_strikes() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.CLICK_TO_MOVE, hz, Vector3(10, 0, 0))
		player.dodge_data = DASH
		await stage.tap(&"dodge")
		await stage.seconds(0.2)
		await _click()
		await stage.seconds(1.5)
		assert_eq(starts.size(), 1, "%d Hz: one click, one swing" % hz)
		assert_true(player.global_position.x > 7.0, "%d Hz: walked up first" % hz)


func test_dodge_pressed_on_the_tick_of_a_blow_wins() -> void:
	for hz in TICK_RATES:
		var ticks_to_blow := 0
		for dodges: bool in [false, true]:
			await CombatStage.close(stage)
			stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
			var player := stage.player
			player.dodge_data = DASH
			await stage.settle()
			var crab := stage.spawn(CRAB, Vector3(2.0, 0, 0)) as CreatureMob
			# Nothing but the order in the tick may decide: he stays in the ring.
			for i in 5 * hz:
				if crab.brain.state == ChaserBrain.State.WINDUP:
					break
				await stage.ticks(1)
			var life := player.health.life
			if dodges:
				await stage.ticks(ticks_to_blow - 1)
				assert_eq(player.health.life, life, "%d Hz: not hit yet" % hz)
				await stage.tap(&"dodge")
				assert_eq(player.health.life, life, "%d Hz: safe on that tick" % hz)
			else:
				while player.health.life >= life and ticks_to_blow < 3 * hz:
					await stage.ticks(1)
					ticks_to_blow += 1
				assert_true(player.health.life < life, "%d Hz: the blow lands" % hz)

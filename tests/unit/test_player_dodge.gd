extends "res://tests/test_case.gd"
## The three dodges on Space in the real player scene (issue #17), in both
## control schemes and at 60 and 120 ticks a second.

const TICK_RATES: Array[int] = [60, 120]
const SCHEMES: Array[Player.ControlScheme] = [
	Player.ControlScheme.WASD_MOUSE_AIM, Player.ControlScheme.CLICK_TO_MOVE
]
const LEAP := preload("res://data/dodges/warrior_leap.tres")
const DASH := preload("res://data/dodges/ranger_dash.tres")
const BLINK := preload("res://data/dodges/mage_blink.tres")
## Tick on which control is back, counting the press as 1 (Design, issue #17).
const CONTROL_TICKS := {
	60: {&"leap": 38, &"dash": 21, &"blink": 16}, 120: {&"leap": 76, &"dash": 41, &"blink": 32}
}

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(scheme: Player.ControlScheme, hz: int, data: DodgeData) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	stage.player.dodge_data = data
	stage.aim_at(Vector3(8, 0, 0))
	await stage.settle()
	return stage.player


func test_every_dodge_goes_its_distance_and_gives_control_back_on_time() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			for data: DodgeData in [LEAP, DASH, BLINK]:
				var player: Player = await _open(scheme, hz, data)
				var label := "%s, %d Hz, scheme %d" % [data.kind, hz, scheme]
				var from := player.global_position
				Input.action_press(&"dodge")
				await stage.ticks(1)
				assert_true(player.dodge.is_running(), label + ": starts on the press's tick")
				var ran := 1
				while player.dodge.is_running() and ran < 200:
					await stage.ticks(1)
					ran += 1
				assert_eq(ran, CONTROL_TICKS[hz][data.kind], label + " control tick")
				var gone := player.global_position - from
				assert_almost_eq(gone.x, data.distance, 0.02, label + " distance")
				assert_almost_eq(gone.z, 0.0, 0.02, label + " straight")


func test_input_held_through_a_dodge_moves_on_the_tick_control_returns() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz, DASH)
		Input.action_press(&"dodge")
		await stage.ticks(1)
		Input.action_press(&"move_up")
		await stage.ticks(CONTROL_TICKS[hz][&"dash"] - 2)
		assert_eq(player.current_speed(), 0.0, "%d Hz: still dashing" % hz)
		await stage.ticks(1)
		assert_true(player.current_speed() > 0.0, "%d Hz: walks at once" % hz)


func test_keys_steer_the_dodge_and_the_cursor_does_without_them() -> void:
	var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, 120, DASH)
	Input.action_press(&"move_up")
	await stage.tap(&"dodge")
	var up := IsometricCamera.screen_to_world_direction(Vector2.UP, player.camera_yaw_degrees)
	assert_almost_eq(player.dodge.direction(), up.normalized(), 0.01)
	player = await _open(Player.ControlScheme.CLICK_TO_MOVE, 120, DASH)
	player.set_move_target(Vector3(0, 0, 9))
	await stage.ticks(10)
	stage.aim_at(player.global_position + Vector3(-6, 0, 0))
	await stage.tap(&"dodge")
	assert_almost_eq(player.dodge.direction(), Vector3.LEFT, 0.01)
	assert_false(player.has_move_target(), "a dodge forgets the clicked destination")


func test_dodge_cools_down_for_three_seconds_from_the_press() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz, DASH)
		var count := [0]
		player.dodged.connect(func(_data: DodgeData) -> void: count[0] += 1)
		await stage.tap(&"dodge")
		await stage.ticks(3 * hz - 2)
		await stage.tap(&"dodge")
		assert_eq(count[0], 1, "%d Hz: a tick early" % hz)
		await stage.ticks(1)
		await stage.tap(&"dodge")
		assert_eq(count[0], 2, "%d Hz: ready after 3 s" % hz)


func test_dash_and_blink_cannot_be_hit_and_leap_takes_half() -> void:
	for hz in TICK_RATES:
		for want: Array in [[DASH, 0.25, 0.0], [BLINK, 1.0 / 6.0, 0.0]]:
			var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz, want[0])
			var label := "%s %d Hz" % [want[0].kind, hz]
			await stage.tap(&"dodge")
			assert_false(player.take_hit(5.0, Vector3.ZERO), label + ": safe on the first tick")
			var last := PlayerDodge.tick_of(want[1], hz)
			await stage.ticks(last - 2)
			assert_false(player.take_hit(5.0, Vector3.ZERO), label + ": safe on the last tick")
			await stage.ticks(1)
			assert_true(player.take_hit(5.0, Vector3.ZERO), label + ": open again")
		var leaper: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz, LEAP)
		await stage.tap(&"dodge")
		await stage.ticks(hz / 4)
		var life := leaper.health.life
		leaper.take_hit(10.0, Vector3.ZERO)
		assert_almost_eq(life - leaper.health.life, 5.0, 0.01, "%d Hz: half in the air" % hz)


## Required by Design on #17: no drawn frame between where he was and is.
func test_blink_is_never_drawn_on_the_way() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.CLICK_TO_MOVE, hz, BLINK)
		var from := player.global_position.x
		Input.action_press(&"dodge")
		var frames := 0
		for i in 200:
			await tree.process_frame
			var x := player.get_global_transform_interpolated().origin.x - from
			var at_an_end := absf(x) < 0.01 or absf(x - BLINK.distance) < 0.03
			assert_true(at_an_end, "%d Hz: drawn %.2f m along" % [hz, x])
			frames += 1
			if frames > 5 and not player.dodge.is_running():
				break
		assert_almost_eq(player.global_position.x - from, BLINK.distance, 0.03)


func test_a_dodge_breaks_off_a_swing_before_it_lands() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz, DASH)
		var dummy := stage.spawn("res://scenes/world/mobs/training_dummy.tscn", Vector3(1.5, 0, 0))
		await stage.tap(&"attack_primary")
		assert_true(player.attack.is_winding_up(), "%d Hz: swing starts at once" % hz)
		await stage.ticks(hz / 10)
		await stage.tap(&"dodge")
		await stage.seconds(0.6)
		var health := dummy.get_node("Health") as Health
		assert_eq(health.life, health.max_life, "%d Hz: the blow never landed" % hz)
		assert_true(player.global_position.x > 4.5, "%d Hz: dashes through enemies" % hz)


func test_leap_rocks_but_does_not_shove_a_chaser_that_is_winding_up() -> void:
	for hz in TICK_RATES:
		await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz, LEAP)
		var chaser := (
			stage.spawn("res://scenes/world/mobs/melee_chaser.tscn", Vector3(6.2, 0, 0))
			as MeleeChaser
		)
		chaser.move_speed = 0.0
		await stage.tap(&"dodge")
		var most_in_a_tick := 0.0
		var last := chaser.figure.basis.y
		for i in hz:
			await stage.ticks(1)
			if chaser.brain.windup_share() < chaser.figure.swing_from:
				if chaser.brain.state == ChaserBrain.State.WINDUP:
					most_in_a_tick = maxf(most_in_a_tick, chaser.figure.basis.y.angle_to(last))
			last = chaser.figure.basis.y
		assert_almost_eq(chaser.global_position.x, 6.2, 0.01, "%d Hz: stands firm" % hz)
		# Leaning back on its own takes it about a degree a tick.
		assert_true(most_in_a_tick > deg_to_rad(10.0), "%d Hz: rocks" % hz)


func test_leap_lands_with_a_shove() -> void:
	var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, 120, LEAP)
	var chaser := (
		stage.spawn("res://scenes/world/mobs/melee_chaser.tscn", Vector3(6.2, 0, 0)) as MeleeChaser
	)
	chaser.move_speed = 0.0
	# Too short of reach to be winding up when the hero lands: that holds firm.
	chaser.brain.attack_range = 0.5
	await stage.tap(&"dodge")
	await stage.seconds(0.9)
	assert_almost_eq(player.global_position.x, 5.0, 0.3)
	assert_true(chaser.global_position.x > 6.9, "pushed to %.2f" % chaser.global_position.x)
	assert_eq(chaser.health.life, chaser.health.max_life, "a dodge deals no damage")

extends "res://tests/test_case.gd"
## The three dodges on Space in the real player scene (issue #17), in both
## control schemes and at 60 and 120 ticks a second.

const FREE_CLOCK := true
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


func test_a_dodge_away_from_the_cursor_keeps_facing_it() -> void:
	# Click to move dodges toward the cursor, so there he always faces his way.
	for data: DodgeData in [LEAP, DASH, BLINK]:
		var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, 120, data)
		var left := IsometricCamera.screen_to_world_direction(
			Vector2.LEFT, player.camera_yaw_degrees
		)
		stage.aim_at(player.global_position - left * 8.0)
		await stage.ticks(40)
		Input.action_press(&"move_left")
		await stage.tap(&"dodge")
		var backs_off := data.kind != &"blink"
		assert_eq(player.dodge.backward, backs_off, "%s goes backward" % data.kind)
		assert_almost_eq(player.dodge.direction(), left.normalized(), 0.01)
		while player.dodge.is_running():
			var faces := -player.global_basis.z.dot(-left.normalized())
			assert_true((faces > 0.99) == backs_off, "%s faces %.2f" % [data.kind, faces])
			await stage.ticks(1)
		Input.action_release(&"move_left")


func test_a_press_just_before_the_dodge_is_ready_is_kept() -> void:
	# Spec 0006, rule 9: ready on tick 181 or 361. 0.3 s early fires, a tick more
	# is refused, once.
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			for early: int in [0, 1, hz * 3 / 10, hz * 3 / 10 + 1]:
				var player: Player = await _open(scheme, hz, DASH)
				var label := "%d Hz, scheme %d, %d ticks early" % [hz, scheme, early]
				var count := {"dodged": 0, "refused": 0}
				player.dodged.connect(func(_data: DodgeData) -> void: count.dodged += 1)
				player.dodge.refused.connect(func() -> void: count.refused += 1)
				await stage.tap(&"dodge")
				await stage.ticks(3 * hz - 1 - early)
				await stage.tap(&"dodge")
				stage.aim_at(player.global_position + Vector3(0, 0, 9))
				await stage.ticks(maxi(early - 1, 0))
				assert_eq(count.dodged, 2 if early == 0 else 1, label + ": not before it is ready")
				await stage.ticks(1)
				var kept := early <= hz * 3 / 10
				assert_eq(count.dodged, 2 if kept else 1, label + ": on the tick it is ready")
				assert_eq(count.refused, 0 if kept else 1, label + ": says not ready")
				if kept and early > 0:
					var way := player.dodge.direction()
					assert_almost_eq(way, Vector3.BACK, 0.01, label + ": aimed as it fires")


func test_a_kept_dodge_lets_swings_start_and_then_cancels_them() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz, DASH)
		await stage.tap(&"dodge")
		await stage.ticks(3 * hz - 1 - hz / 5)
		await stage.tap(&"dodge")
		await stage.tap(&"attack_primary")
		assert_true(player.attack.is_winding_up(), "%d Hz: the swing starts meanwhile" % hz)
		await stage.ticks(hz / 5)
		assert_true(player.dodge.is_running(), "%d Hz: the dodge still comes" % hz)
		assert_false(player.attack.swing.is_busy(), "%d Hz: and cancels the swing" % hz)


func test_losing_the_window_forgets_a_kept_dodge() -> void:
	var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, 120, DASH)
	await stage.tap(&"dodge")
	await stage.ticks(340)
	await stage.tap(&"dodge")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await stage.ticks(60)
	assert_true(player.dodge.is_ready() and not player.dodge.is_running())


func test_the_readout_answers_a_press_that_came_too_early() -> void:
	assert_eq(DebugHud.dodge_hint(DASH, 0.5, true), "Space: Dash (NOT READY, 1.5 s)")
	assert_eq(DebugHud.dodge_hint(DASH, 0.5), "Space: Dash (1.5 s)")


func test_death_forgets_a_kept_dodge() -> void:
	var player: Player = await _open(Player.ControlScheme.WASD_MOUSE_AIM, 120, DASH)
	var count := [0]
	player.dodged.connect(func(_data: DodgeData) -> void: count[0] += 1)
	await stage.tap(&"dodge")
	await stage.ticks(340)
	await stage.tap(&"dodge")
	player.take_hit(INF, Vector3.ZERO)
	player.vitals.respawn()
	await stage.ticks(60)
	assert_eq(count[0], 1)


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

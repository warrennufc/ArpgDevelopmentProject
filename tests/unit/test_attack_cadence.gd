extends "res://tests/unit/basic_attack_case.gd"
## Moving never makes the hero attack faster (PROPOSED, spec 0002, #230). First the
## rule on its own, then the real player on real ticks in both control schemes.

## What the attack button does in a fight.
enum Press { HELD, PRESSED_AGAIN, CLICKED_FAST }

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const SCHEMES: Array[Player.ControlScheme] = [
	Player.ControlScheme.WASD_MOUSE_AIM, Player.ControlScheme.CLICK_TO_MOVE
]
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
const DASH := preload("res://data/dodges/ranger_dash.tres")
const FIGHT_SECONDS := 20.0

var stage: CombatStage
var starts: Array[int] = []
var contacts: Array[int] = []
## True when the hero moved on every tick that read a tapped movement key.
var walked_every_tap := true


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_move_leaves_the_next_attack_on_its_tick() -> void:
	# For each class, attack speed and tick rate: cut every recovery short on
	# its first tick, and the swings come exactly when they would have anyway.
	for hz in TICK_RATES:
		for id: StringName in ATTACKS:
			for speed: float in [1.0, 1.37]:
				var still := _starts_in_five_seconds(id, hz, speed, false)
				var moved := _starts_in_five_seconds(id, hz, speed, true)
				assert_true(still.size() > 5)
				assert_eq(moved, still, "%s at %d Hz, speed %.2f" % [id, hz, speed])


func test_a_press_after_a_move_waits_inside_the_buffer_window() -> void:
	# The axe's first legal tick is 51 at 60 Hz, as if he had stood still.
	for pressed_before: int in [33, 34, 50, 51, 52]:
		before_each()
		var attack := _attack(&"warrior_axe_basic")
		attack.press(Vector3.FORWARD)
		_run(attack, 25)
		attack.request_move(true)
		_run(attack, pressed_before - 26)
		assert_true(attack.may_move(), "his feet are free")
		attack.press(Vector3.LEFT)
		_run(attack, 60)
		var expected := -1 if pressed_before == 33 else maxi(51, pressed_before)
		assert_eq(
			_frame_of("start", 1), expected, "pressed before %d: %s" % [pressed_before, events]
		)


func test_the_wait_only_roots_him_on_the_tick_it_ends() -> void:
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 30)
	attack.request_move(true)
	_run(attack, 10)
	attack.press(Vector3.LEFT)
	for tick in range(41, 51):
		assert_true(attack.may_move(DELTA), "walks on tick %d" % tick)
		_run(attack, 1)
	assert_false(attack.may_move(DELTA), "attack beats move on tick 51")
	_run(attack, 1)
	assert_eq(_frame_of("start", 1), 51)


func test_a_dodge_or_a_reset_clears_the_wait() -> void:
	for clear: StringName in [&"request_dodge", &"reset"]:
		before_each()
		var attack := _attack(&"warrior_axe_basic")
		attack.press(Vector3.FORWARD)
		_run(attack, 25)
		attack.request_move(true)
		assert_true(attack.is_waiting())
		attack.call(clear)
		assert_false(attack.is_waiting(), clear)
		_run(attack, 1)
		attack.press(Vector3.LEFT)
		_run(attack, 1)
		assert_eq(_frame_of("start", 1), 27, "%s: %s" % [clear, events])


func test_tapping_a_key_while_holding_attack_never_adds_a_swing() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			await _fight(scheme, hz, false)
			var still := starts.duplicate()
			var still_contacts := contacts.duplicate()
			await _fight(scheme, hz, true)
			var label := "%d Hz, scheme %d" % [hz, scheme]
			print("  %s: %d swings still, %d tapping" % [label, still.size(), starts.size()])
			assert_true(still.size() > 20, label)
			assert_eq(starts, still, label + ": the same swings")
			assert_eq(contacts, still_contacts, label + ": the same hits")
			assert_true(walked_every_tap, label + ": he walks on the tick of the tap")


func test_pressing_again_after_a_step_never_adds_a_swing() -> void:
	# The exploit in #230: 144 axe swings a minute instead of 72. He lets go as the
	# blow lands, taps a movement key and presses again on the next tick. The second
	# way is a new press every sixth of a second.
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			await _fight(scheme, hz, false)
			var held := starts.duplicate()
			for button: Press in [Press.PRESSED_AGAIN, Press.CLICKED_FAST]:
				await _fight(scheme, hz, true, button)
				var label := "%d Hz, scheme %d, %s" % [hz, scheme, Press.find_key(button)]
				print("  %s: %d swings, %d held" % [label, starts.size(), held.size()])
				assert_true(starts.size() > 20, label + ": he does swing")
				assert_true(starts.size() <= held.size(), label)
				for i in mini(starts.size(), held.size()):
					assert_true(
						starts[i] >= held[i], "%s: swing %d comes too soon" % [label, i + 1]
					)


func test_a_held_attack_starts_the_tick_a_dodge_gives_control_back() -> void:
	for hz in TICK_RATES:
		for scheme in SCHEMES:
			# The Dash ends in reach of the dummy, so both schemes may swing at once.
			var player: Player = await _open(scheme, hz, Vector3(1.8, 0, 0))
			player.dodge_data = DASH
			stage.mouse(true)
			await stage.seconds(0.45)
			assert_eq(contacts.size(), 1)
			var beyond := Vector3(player.global_position.x + DASH.distance + 1.8, 0, 0)
			MeleeAim.living(tree)[0].global_position = beyond
			await stage.tap(&"dodge")
			var pressed := Engine.get_physics_frames()
			await stage.seconds(0.6)
			var label := "%d Hz, scheme %d" % [hz, scheme]
			var back := PlayerDodge.tick_of(player.dodge.control_returns(), hz)
			assert_true(starts.size() > 1, label)
			if starts.size() > 1:
				assert_eq(starts[1] - pressed + 1, back, label)


func test_a_click_he_walked_for_still_swings_when_he_arrives_early() -> void:
	# Two enemies a short walk apart: he strikes one, clicks the other and
	# reaches it before the next swing may start, by more than the buffer.
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.CLICK_TO_MOVE, hz, Vector3(2, 0, 0))
		var other := Vector3(-2.7, 0, 0)
		stage.spawn(DUMMY, other)
		await stage.ticks(2)
		await _click()
		await stage.seconds(0.4)
		assert_eq(contacts.size(), 1, "%d Hz" % hz)
		stage.aim_at(other)
		await stage.ticks(1)
		await _click()
		assert_true(player.has_move_target(), "%d Hz: he sets off at once" % hz)
		await stage.seconds(0.08)
		assert_true(player.attack.in_reach(player.attack.target), "%d Hz: already there" % hz)
		await stage.seconds(1.5)
		assert_eq(starts.size(), 2, "%d Hz: one click, one swing" % hz)
		assert_eq(starts[1] - starts[0], ceili(player.attack.data.total_time() * hz - 0.001) - 1)


func test_a_click_he_walked_for_waits_for_an_enemy_that_steps_away() -> void:
	for hz in TICK_RATES:
		var player: Player = await _open(Player.ControlScheme.CLICK_TO_MOVE, hz, Vector3(2, 0, 0))
		var other := stage.spawn(DUMMY, Vector3(-2.7, 0, 0))
		await stage.ticks(2)
		await _click()
		await stage.seconds(0.4)
		stage.aim_at(other.global_position)
		await stage.ticks(1)
		await _click()
		await stage.seconds(0.3)
		assert_eq(starts.size(), 1, "%d Hz: he waits beside it" % hz)
		other.global_position = Vector3(-6, 0, 0)
		await stage.seconds(0.3)
		assert_eq(starts.size(), 1, "%d Hz: no swing at empty air" % hz)
		await stage.seconds(1.5)
		assert_eq(starts.size(), 2, "%d Hz: he follows and strikes" % hz)
		assert_true(player.attack.in_reach(other), "%d Hz" % hz)


func test_letting_go_of_the_button_lets_go_of_the_enemy() -> void:
	# Held through a swing, then released while he walks after the enemy, or while
	# he stands beside it and the next swing is not ready yet.
	for hz in TICK_RATES:
		for chases: bool in [true, false]:
			var player: Player = await _open(
				Player.ControlScheme.CLICK_TO_MOVE, hz, Vector3(1.8, 0, 0)
			)
			var enemy := MeleeAim.living(tree)[0]
			stage.mouse(true)
			await stage.seconds(0.42)
			if chases:
				enemy.global_position = Vector3(7, 0, 0)
				await stage.seconds(0.2)
				assert_true(player.velocity.length() > 1.0, "he goes after it")
			else:
				await stage.tap(&"move_up")
				assert_true(player.attack.swing.is_waiting())
			stage.mouse(false)
			await stage.ticks(2)
			var label := "%d Hz, chases %s" % [hz, chases]
			assert_true(player.attack.target == null, label)
			await stage.seconds(0.2)
			var stood := player.global_position
			enemy.global_position = Vector3(9, 0, 0)
			await stage.seconds(1.0)
			assert_almost_eq(player.global_position, stood, 0.05, label + ": stays")
			assert_eq(starts.size(), 1, label)


## Ticks on which attacks start while the button is held down.
func _starts_in_five_seconds(id: StringName, hz: int, speed: float, moves: bool) -> Array[int]:
	before_each()
	var attack := _attack(id)
	attack.attack_speed = speed
	attack.press(Vector3.FORWARD)
	for i in 5 * hz:
		if moves and attack.phase == BasicAttack.Phase.RECOVERY:
			assert_true(attack.request_move(true), "a move always frees his feet")
		_run(attack, 1, true, 1.0 / hz)
	var found: Array[int] = []
	for event in events:
		if event.begins_with("start@"):
			found.append(int(event.get_slice("@", 1)))
	return found


## A hero with one dummy at a place, the cursor on it, and every swing noted.
func _open(scheme: Player.ControlScheme, hz: int, dummy_at: Vector3) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	stage.spawn(DUMMY, dummy_at)
	stage.aim_at(dummy_at)
	await stage.settle()
	starts = []
	contacts = []
	var swing := stage.player.attack.swing
	swing.started.connect(func(_a: Vector3) -> void: starts.append(Engine.get_physics_frames()))
	swing.contact.connect(func(_a: Vector3) -> void: contacts.append(Engine.get_physics_frames()))
	return stage.player


func _click() -> void:
	stage.mouse(true)
	await stage.ticks(1)
	stage.mouse(false)


## Twenty seconds on a dummy that can't be moved or killed. Swing and hit ticks
## are counted from the first swing. taps presses a movement key for one tick
## after every contact, back and forth so he stays in reach.
func _fight(scheme: Player.ControlScheme, hz: int, taps: bool, button := Press.HELD) -> void:
	var player := await _open(scheme, hz, Vector3(1.8, 0, 0))
	stage.hurry(16)
	walked_every_tap = true
	var keys: Array[StringName] = [&"move_up", &"move_down"]
	var seen := 0
	stage.mouse(true)
	for tick in int(FIGHT_SECONDS * hz):
		var tapped := taps and contacts.size() > seen
		if button == Press.CLICKED_FAST:
			stage.mouse(tick % (hz / 6) == 0)
		elif button == Press.PRESSED_AGAIN and starts.size() > 0:
			stage.mouse(not tapped)
		if tapped:
			Input.action_press(keys[seen % 2])
			seen += 1
		await stage.ticks(1)
		if tapped:
			walked_every_tap = walked_every_tap and player.wish_velocity != Vector3.ZERO
			Input.action_release(keys[(seen - 1) % 2])
	var first := starts[0]
	for i in starts.size():
		starts[i] -= first
	for i in contacts.size():
		contacts[i] -= first
